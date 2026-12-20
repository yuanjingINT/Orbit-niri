#!/bin/sh
if command -v cliphist-tui >/dev/null; then
    exec foot --app-id cliphist-tui -e cliphist-tui
fi
item=$(cliphist list | fuzzel --dmenu --prompt '剪贴板 › ') || exit 0
[ -n "$item" ] && printf '%s\n' "$item" | cliphist decode | wl-copy
