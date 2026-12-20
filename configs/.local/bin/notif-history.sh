#!/bin/sh
# 只在内存中处理通知，兼容 JSON 数组和 D-Bus 的包装格式。
set -eu
items=$(makoctl history -j | jq -c '
    def field: (if type == "object" then .data else . end) // "" | tostring;
    (if type == "array" then . else .data[0] end) // [] |
    map({app: (.app_name|field), title: (.summary|field), body: (.body|field)})')
count=$(printf '%s' "$items" | jq length)
if [ "${1:-}" = --count ]; then echo "$count"; exit 0; fi
labels=$(printf '%s' "$items" | jq -r '
    .[] | "\(.app)  \(.title[0:40])  \(.body[0:60])" | gsub("[\r\n\t]"; " ")')
if [ "${1:-}" = --list ]; then printf '%s\n' "$labels"; exit 0; fi
if [ "$count" = 0 ]; then exec notify-send -t 2000 '最近通知' '暂无通知'; fi
index=$(printf '%s\n' "$labels" | fuzzel --dmenu --index --prompt '最近通知  ' --lines 10) || exit 0
case "$index" in ''|*[!0-9]*) exit 0 ;; esac
field() { printf '%s' "$items" | jq -r --argjson i "$index" --arg k "$1" '.[$i][$k]'; }
exec notify-send -t 8000 -a "$(field app)" -- "$(field title)" "$(field body)"
