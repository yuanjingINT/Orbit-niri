#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'HELP'
用法  ./install.sh [选项]
  --dry-run      仅显示安装计划，不写入文件或安装软件
  --no-deps      跳过 pacman，使用已有软件
  --deps-only    只安装依赖，保留桌面配置
  --sddm         同时安装 Orbit 登录主题，不启用或重启服务
  -y, --yes      跳过安装确认
  -h, --help     查看帮助
HELP
}
die() { printf '错误  %s\n' "$*" >&2; exit 1; }
warn() { printf '提示  %s\n' "$*" >&2; }

deps=1 only=0 dry=0 yes=0 sddm=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry=1 ;;
        --no-deps) deps=0 ;;
        --deps-only) only=1 ;;
        --sddm) sddm=1 ;;
        -y|--yes) yes=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "不支持的参数 $arg，使用 --help 查看帮助" ;;
    esac
done
(( deps || !only )) || die '--no-deps 和 --deps-only 不能同时使用'
(( EUID != 0 || dry )) || die '请使用普通用户运行，需要系统权限时会调用 sudo'
[[ $HOME = /* && $HOME != / && -d $HOME ]] || die '请检查 HOME 目录'
root=$(cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd)
src="$root/configs"

# 只部署当前桌面的文件，保留用户其他配置和输入法。
files=(
    .config/niri/cursor-shake.kdl
    .config/waybar/{config,style.css}
    .config/waybar/orbit/{notifications,bell.svg,clipboard.svg,planet.svg,rec.svg,shot.svg}
    .config/waybar/scripts/{power-screenshot,screenshot,select-network-tui}.sh
    .config/{foot/foot.ini,fish/conf.d/miniri.fish,starship.toml,xdg-terminals.list}
    .config/{fuzzel/fuzzel.ini,fuzzel/colors.ini,mako/config,autostart/nm-applet.desktop}
    .local/bin/{toggle-bar,clipboard-ui,power-menu,power-run,notif-history,osd}.sh
    .local/bin/shorin-screenrec
    Pictures/Wallpapers/orbit-silver.png
    .config/niri/config.kdl
)
packages=(niri waybar foot fish starship btop fuzzel mako swaylock swaybg
          wl-clipboard cliphist jq libnotify playerctl brightnessctl wireplumber
          grim slurp satty wf-recorder xdg-user-dirs xdg-terminal-exec
          networkmanager network-manager-applet pavucontrol
          ttf-jetbrains-mono-nerd noto-fonts-cjk adwaita-fonts)
if (( sddm )); then packages+=(sddm xorg-server qt6-svg); fi

printf '\nMiniri  ·  Orbit\n\n'
missing=()
if (( deps )); then
    command -v pacman >/dev/null || die '自动安装依赖需要 pacman，其他发行版请使用 --no-deps'
    if report=$(pacman -T "${packages[@]}"); then
        :
    else
        [[ $? = 127 && -n $report ]] || die '无法检查软件包依赖'
        mapfile -t missing <<< "$report"
    fi
    if (( ${#missing[@]} )); then
        printf '待安装的软件包  %s\n' "${missing[*]}"
    else
        echo '软件包已齐全'
    fi
else
    echo '已跳过软件包安装'
fi

check_target() {
    local dst="$HOME/$1" parent
    [[ ! -L $dst && ( ! -e $dst || -f $dst ) ]] || die "目标是链接或特殊文件，请先处理 $dst"
    parent=$(dirname -- "$dst")
    while [[ $parent != "$HOME" && $parent != / ]]; do
        [[ ! -L $parent && ( ! -e $parent || -d $parent ) ]] || die "无法安全写入 $parent"
        parent=$(dirname -- "$parent")
    done
}

if (( !only )); then
    printf '目标目录  %s\n' "$HOME"
    for path in "${files[@]}"; do
        [[ -f "$src/$path" ]] || die "安装包缺少 $path"
        check_target "$path"
        if [[ ! -e "$HOME/$path" ]]; then
            printf '  新增  %s\n' "$path"
        elif ! cmp -s "$src/$path" "$HOME/$path" || [[ -x "$src/$path" && ! -x "$HOME/$path" ]]; then
            printf '  备份并更新  %s\n' "$path"
        fi
    done
    check_target .local/bin/orbit-wall
    echo '尝试在本机编译 orbit-wall，未安装编译工具时可使用 swaybg'
    if (( sddm )); then
        echo '使用 sudo 安装 /usr/share/sddm/themes/orbit 和 /etc/sddm.conf.d/99-orbit.conf'
    fi
fi
if (( dry )); then echo '预览结束，未执行安装'; exit 0; fi
if (( !yes )); then
    read -r -p '按此计划继续？[y/N] ' answer </dev/tty || die '无法读取确认，可用 --yes 自动安装'
    [[ $answer =~ ^[yY]([eE][sS])?$ ]] || { echo '已取消'; exit 0; }
fi
if (( ${#missing[@]} )); then
    opts=(--needed)
    if (( yes )); then opts+=(--noconfirm); fi
    sudo pacman -S "${opts[@]}" "${missing[@]}"
fi
if (( only )); then echo '依赖检查完成'; exit 0; fi

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
# 先校验，再写入。--no-deps 允许只准备配置。
if command -v niri >/dev/null; then
    niri validate -c "$src/.config/niri/config.kdl"
else
    warn '未找到 niri，跳过配置校验'
fi
if command -v foot >/dev/null; then foot -C -c "$src/.config/foot/foot.ini"; fi
if command -v jq >/dev/null; then jq -e 'type == "object"' "$src/.config/waybar/config" >/dev/null; fi
if command -v fish >/dev/null; then fish -n "$src/.config/fish/conf.d/miniri.fish"; fi

wall="$src/.local/src/orbit-wall"
if command -v cc >/dev/null && command -v wayland-scanner >/dev/null &&
   command -v pkg-config >/dev/null && pkg-config --exists wayland-client wayland-protocols libpng; then
    cp "$wall"/{build.sh,orbit-wall.c,layer-shell.xml} "$tmp/"
    if sh "$tmp/build.sh"; then
        files+=(.local/bin/orbit-wall)
    else
        warn '壁纸程序编译失败，保留已有程序或使用 swaybg'
    fi
else
    warn '未检测到完整编译环境，保留已有程序或使用 swaybg'
fi

backup=''
changed=()
for path in "${files[@]}"; do
    from="$src/$path"
    if [[ $path = .local/bin/orbit-wall ]]; then from="$tmp/orbit-wall"; fi
    dest="$HOME/$path"
    if cmp -s "$from" "$dest" && [[ ! -x $from || -x $dest ]]; then continue; fi
    if [[ -f $dest ]]; then
        if [[ -z $backup ]]; then
            mkdir -p "$HOME/.local/state/miniri"
            backup=$(mktemp -d "$HOME/.local/state/miniri/$(date +%Y%m%d-%H%M%S).XXXXXX")
            printf '备份目录  %s\n' "$backup"
        fi
        mkdir -p "$backup/$(dirname -- "$path")"
        cp -a -- "$dest" "$backup/$path"
    fi
    changed+=("$path")
    mode=644
    if [[ -x $from ]]; then mode=755; fi
    install -D -m "$mode" "$from" "$tmp/stage/$path"
done

# 同目录重命名，避免 Niri 读取到未写完的配置。
for path in "${changed[@]}"; do
    dest="$HOME/$path"
    mkdir -p "$(dirname -- "$dest")"
    pending=$(mktemp -- "$dest.miniri.XXXXXX")
    cp --preserve=mode "$tmp/stage/$path" "$pending"
    mv -fT -- "$pending" "$dest"
done
printf '用户文件更新完成，共 %d 项\n' "${#changed[@]}"

if (( sddm )); then
    for name in Main.qml planet.svg metadata.desktop 99-orbit.conf; do
        from="$root/sddm/orbit/$name"
        dest="/usr/share/sddm/themes/orbit/$name"
        if [[ $name = 99-orbit.conf ]]; then
            from="$root/sddm/$name"
            dest="/etc/sddm.conf.d/$name"
        fi
        if ! cmp -s "$from" "$dest"; then
            sudo install -D --backup=numbered -m 644 "$from" "$dest"
        fi
    done
    echo 'SDDM 主题已部署，未修改服务启用状态'
fi
echo '下次登录 Niri 后全部生效。Super+B 状态栏 · Super+T 终端 · Super+M btop'
