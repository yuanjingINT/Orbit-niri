#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -f "$out"/*.h "$out"/*.c; rmdir "$out"' EXIT
proto=$(pkg-config --variable=pkgdatadir wayland-protocols)
generate() {
    wayland-scanner client-header "$1" "$out/$2.h"
    wayland-scanner private-code "$1" "$out/$2.c"
}
generate layer-shell.xml layer
generate "$proto/stable/viewporter/viewporter.xml" viewport
generate "$proto/stable/xdg-shell/xdg-shell.xml" xdg
cc -std=c11 -O2 -Wall -Wextra -Werror -fstack-protector-strong -I"$out" -o orbit-wall orbit-wall.c "$out"/*.c $(pkg-config --cflags --libs wayland-client libpng)
