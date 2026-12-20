#!/usr/bin/env bash
# 测试只使用临时 HOME，不调用真实的 sudo。
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/test home" XDG_CONFIG_HOME="$tmp/test home/.config"
export PATH="$tmp/bin:$PATH"
mkdir -p "$HOME" "$tmp/bin"
printf '#!/bin/sh\nexit 99\n' >"$tmp/bin/sudo"
chmod +x "$tmp/bin/sudo"

./install.sh --dry-run --no-deps --sddm >"$tmp/preview"
[[ -z $(ls -A "$HOME") ]]
if ./install.sh --deps-only --no-deps >/dev/null 2>&1; then exit 1; fi

run() { ./install.sh --yes --no-deps >"$tmp/log"; }
run
[[ -x "$HOME/.local/bin/toggle-bar.sh" && -x "$HOME/.config/waybar/orbit/notifications" ]]
[[ ! -e "$HOME/.config/kitty" && ! -e "$HOME/.local/state/miniri" ]]
cmp configs/.config/niri/config.kdl "$HOME/.config/niri/config.kdl"
cmp configs/Pictures/Wallpapers/orbit-silver.png "$HOME/Pictures/Wallpapers/orbit-silver.png"
run
grep -q '共 0 项' "$tmp/log"

target="$HOME/.config/foot/foot.ini"
echo '# old' >"$target"
echo untouched >"$HOME/.config/foot/local.ini"
run
cmp "$target" configs/.config/foot/foot.ini
[[ $(cat "$HOME/.config/foot/local.ini") = untouched ]]
backups=("$HOME"/.local/state/miniri/*)
[[ ${#backups[@]} = 1 ]]
cp -a "${backups[0]}/." "$HOME/"
grep -qx '# old' "$target"

ln -s "$target" "$HOME/.config/test-link"
mv -T "$HOME/.config/test-link" "$HOME/.config/starship.toml"
if run 2>/dev/null; then exit 1; fi
grep -qx '# old' "$target"

export HOME="$tmp/fallback" XDG_CONFIG_HOME="$tmp/fallback/.config"
mkdir "$HOME"
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/pkg-config"
chmod +x "$tmp/bin/pkg-config"
run
[[ ! -e "$HOME/.local/bin/orbit-wall" ]]
grep -q 'exec swaybg' "$HOME/.config/niri/config.kdl"
echo '安装、重复运行、备份恢复、链接保护和壁纸回退测试通过'
