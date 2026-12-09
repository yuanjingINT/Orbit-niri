#!/bin/sh
# kitty 新窗口先显示 fastfetch，再进入交互 shell。
# 只影响 kitty：其他终端仍直接跑 fish。
mkdir -p "$HOME/.local/state"; echo "$(date "+%F %T") 启动" >> "$HOME/.local/state/kitty-shell.log"
[ -t 1 ] && command -v fastfetch >/dev/null 2>&1 && fastfetch 2>/dev/null
exec fish
