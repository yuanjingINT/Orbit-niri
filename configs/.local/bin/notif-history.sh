#!/bin/sh
# 最近通知：列 mako 的历史，选中一条就重新弹出。
#   notif-history.sh            fuzzel 列表（点 waybar 铃铛调用）
#   notif-history.sh --list     纯文本打印，调试用
#   notif-history.sh --count    历史条数（waybar 显示用）
set -eu

STATE=${XDG_STATE_HOME:-$HOME/.local/state}
JSON="$STATE/notif-history.json"
TMP="$STATE/notif-history.tsv"
mkdir -p "$STATE"

makoctl history -j > "$JSON" 2>/dev/null || echo '[]' > "$JSON"

python3 - "$JSON" "$TMP" <<'PY'
import json, sys
src, dst = sys.argv[1], sys.argv[2]
items = json.load(open(src))
rows = []
for i, n in enumerate(items):
    app = (n.get("app_name") or "").strip()
    summary = (n.get("summary") or "").strip().replace("\n", " ")
    body = (n.get("body") or "").strip().replace("\n", " ")
    if len(summary) > 40:
        summary = summary[:40] + "…"
    if len(body) > 60:
        body = body[:60] + "…"
    label = "%d. %s｜%s" % (i + 1, app or "通知", summary)
    if body:
        label += "  · " + body
    rows.append("%s\t%s\t%s\t%s" % (label, n.get("summary", ""), n.get("body", ""), app))
open(dst, "w").write("\n".join(rows) + ("\n" if rows else ""))
PY

count=$(grep -c . "$TMP" 2>/dev/null || echo 0)

case "${1:-}" in
    --count) [ "$count" -gt 0 ] && printf '%s' "$count"; exit 0 ;;
    --list)  cut -f1 "$TMP"; exit 0 ;;
esac

if [ "$count" -eq 0 ]; then
    notify-send -t 2000 "最近通知" "历史是空的" 2>/dev/null || true
    exit 0
fi

choice=$(cut -f1 "$TMP" | fuzzel --dmenu --prompt "最近通知  " --lines 10 2>/dev/null) || exit 0
[ -n "$choice" ] || exit 0

idx=$(printf '%s' "$choice" | sed 's/^\([0-9]\+\)\..*/\1/')
line=$(sed -n "${idx}p" "$TMP")
summary=$(printf '%s' "$line" | cut -f2)
body=$(printf '%s' "$line" | cut -f3)
app=$(printf '%s' "$line" | cut -f4)

notify-send -t 8000 -a "${app:-最近通知}" "$summary" "$body" 2>/dev/null || true
