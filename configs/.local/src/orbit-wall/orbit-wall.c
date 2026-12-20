// Static PNG wallpaper. One immutable pixel pool shared by every output.
// A 1x1 black backdrop and an aspect-fit subsurface scale via wp_viewporter.
#define _GNU_SOURCE
#include <wayland-client.h>
#include <png.h>
#include <sys/mman.h>
#include <unistd.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include "layer.h"
#include "viewport.h"

static struct wl_display *display;
static struct wl_compositor *comp;
static struct wl_subcompositor *sub;
static struct wl_shm *shm;
static struct wp_viewporter *vp;
static struct zwlr_layer_shell_v1 *shell;
static struct wl_shm_pool *pool;
static int iw, ih;
struct screen {
    struct screen *next;
    uint32_t id;
    struct wl_output *output;
    struct wl_surface *base, *picture;
    struct wl_subsurface *child;
    struct zwlr_layer_surface_v1 *layer;
    struct wp_viewport *base_view, *pic_view;
    struct wl_buffer *black, *image;
};
static struct screen *screens;

static int read_image(const char *path) {
    png_image png = {.version = PNG_IMAGE_VERSION};
    if (!png_image_begin_read_from_file(&png, path)) return -1;
    if (!png.width || !png.height || png.width > 16384 || png.height > 16384) {
        png_image_free(&png);
        return -1;
    }
    iw=png.width; ih=png.height;
    png.format=PNG_FORMAT_BGRA;
    size_t len=4+PNG_IMAGE_SIZE(png);
    int fd=memfd_create("orbit-pixels", MFD_CLOEXEC);
    if (fd<0 || ftruncate(fd,len)<0) return -1;
    unsigned char *data=mmap(NULL,len,PROT_WRITE|PROT_READ,MAP_SHARED,fd,0);
    if (data==MAP_FAILED) return -1;
    int ok=png_image_finish_read(&png,NULL,data+4,0,NULL);
    png_image_free(&png);
    munmap(data,len);
    if (ok) pool=wl_shm_create_pool(shm,fd,(int)len);
    close(fd);
    return pool ? 0 : -1;
}

static void configure(void *data, struct zwlr_layer_surface_v1 *layer,
                      uint32_t serial, uint32_t w, uint32_t h) {
    struct screen *s=data;
    zwlr_layer_surface_v1_ack_configure(layer,serial);
    if (!w || !h) return;
    int pw=w, ph=h;
    if ((int64_t)w*ih > (int64_t)h*iw) pw=((int64_t)h*iw+ih/2)/ih;
    else ph=((int64_t)w*ih+iw/2)/iw;
    if (pw<1 || ph<1) return;
    wp_viewport_set_destination(s->base_view,w,h);
    wp_viewport_set_destination(s->pic_view,pw,ph);
    wl_subsurface_set_position(s->child,((int)w-pw)/2,((int)h-ph)/2);
    wl_surface_attach(s->picture,s->image,0,0);
    wl_surface_damage(s->picture,0,0,INT32_MAX,INT32_MAX);
    wl_surface_commit(s->picture);
    wl_surface_attach(s->base,s->black,0,0);
    wl_surface_damage(s->base,0,0,INT32_MAX,INT32_MAX);
    wl_surface_commit(s->base);
    fprintf(stderr,"screen %u: %ux%u fit %dx%d\n",s->id,w,h,pw,ph);
}
static void remove_screen(void *unused, struct wl_registry *reg, uint32_t id) {
    (void)unused; (void)reg;
    struct screen **link=&screens;
    while (*link && (*link)->id!=id) link=&(*link)->next;
    if (!*link) return;
    struct screen *s=*link;
    *link=s->next;
    if (s->layer) {
        zwlr_layer_surface_v1_destroy(s->layer);
        wl_subsurface_destroy(s->child);
        wp_viewport_destroy(s->pic_view);
        wp_viewport_destroy(s->base_view);
        wl_surface_destroy(s->picture);
        wl_surface_destroy(s->base);
        wl_buffer_destroy(s->black);
        wl_buffer_destroy(s->image);
    }
    if (wl_output_get_version(s->output)>=3) wl_output_release(s->output);
    else wl_output_destroy(s->output);
    free(s);
}
static void closed(void *data, struct zwlr_layer_surface_v1 *layer) {
    (void)layer;
    remove_screen(NULL,NULL,((struct screen *)data)->id);
}
static const struct zwlr_layer_surface_v1_listener events={configure,closed};
static void setup(struct screen *s) {
    s->base=wl_compositor_create_surface(comp);
    s->picture=wl_compositor_create_surface(comp);
    s->layer=zwlr_layer_shell_v1_get_layer_surface(shell,s->base,s->output,
              ZWLR_LAYER_SHELL_V1_LAYER_BACKGROUND,"wallpaper");
    s->child=wl_subcompositor_get_subsurface(sub,s->picture,s->base);
    s->base_view=wp_viewporter_get_viewport(vp,s->base);
    s->pic_view=wp_viewporter_get_viewport(vp,s->picture);
    s->black=wl_shm_pool_create_buffer(pool,0,1,1,4,WL_SHM_FORMAT_XRGB8888);
    s->image=wl_shm_pool_create_buffer(pool,4,iw,ih,iw*4,WL_SHM_FORMAT_XRGB8888);
    struct wl_region *empty=wl_compositor_create_region(comp);
    wl_surface_set_input_region(s->picture,empty);
    wl_surface_set_input_region(s->base,empty);
    wl_region_destroy(empty);
    zwlr_layer_surface_v1_set_anchor(s->layer,15); // All four edges
    zwlr_layer_surface_v1_set_exclusive_zone(s->layer,-1);
    zwlr_layer_surface_v1_set_size(s->layer,0,0);
    zwlr_layer_surface_v1_add_listener(s->layer,&events,s);
    wl_surface_commit(s->base);
}
static void add(void *data,struct wl_registry *reg,uint32_t id,const char *type,uint32_t v) {
    (void)data;
#define BIND(var,iface) if (!strcmp(type,iface##_interface.name)) {var=wl_registry_bind(reg,id,&iface##_interface,1);return;}
    BIND(comp,wl_compositor)
    BIND(sub,wl_subcompositor)
    BIND(shm,wl_shm)
    BIND(vp,wp_viewporter)
    BIND(shell,zwlr_layer_shell_v1)
    if (strcmp(type,"wl_output")) return;
    struct screen *s=calloc(1,sizeof(*s));
    if (!s) exit(1);
    s->id=id;
    s->output=wl_registry_bind(reg,id,&wl_output_interface,v<3?v:3);
    s->next=screens;
    screens=s;
    if (pool) setup(s);
}
int main(int argc, char **argv) {
    if (argc!=2 || !(display=wl_display_connect(NULL))) return 1;
    struct wl_registry *reg=wl_display_get_registry(display);
    static const struct wl_registry_listener registry_events={add,remove_screen};
    wl_registry_add_listener(reg,&registry_events,NULL);
    if (wl_display_roundtrip(display)<0) return 1;
    if (!comp || !sub || !shm || !vp || !shell || read_image(argv[1])) {
        wl_display_disconnect(display);
        execl("/usr/bin/swaybg","swaybg","-c","000000","-i",argv[1],"-m","fit",(char*)NULL);
        return 1;
    }
    for (struct screen *s=screens;s;s=s->next) setup(s);
    while (wl_display_dispatch(display)>=0) {}
    return 1;
}
