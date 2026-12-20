#!/bin/sh
# 音量/亮度/设备的短提示（Dux/Windows/macOS 那种浮层），走 mako 的 osd 锚点。
#   osd.sh volume up|down|mute
#   osd.sh brightness up|down
#   osd.sh device <标题> [正文]
set -u

APP=osd
TIMEOUT=1500

MARK="${XDG_STATE_HOME:-$HOME/.local/state}/osd-active"

notify() {
    date +%s%3N > "$MARK" 2>/dev/null || true
    # $1 标题  $2 正文  $3 进度 0-100（可空）  $4 图标名（可空）
    set -- "$1" "${2:-}" "${3:-}" "${4:-}"
    if [ -n "$3" ]; then
        if [ -n "$4" ]; then
            notify-send -a "$APP" -i "$4" -t "$TIMEOUT" \
                -h "int:value:$3" -h "string:x-canonical-private-synchronous:osd" "$1" "$2"
        else
            notify-send -a "$APP" -t "$TIMEOUT" \
                -h "int:value:$3" -h "string:x-canonical-private-synchronous:osd" "$1" "$2"
        fi
    else
        if [ -n "$4" ]; then
            notify-send -a "$APP" -i "$4" -t "$TIMEOUT" \
                -h "string:x-canonical-private-synchronous:osd" "$1" "$2"
        else
            notify-send -a "$APP" -t "$TIMEOUT" \
                -h "string:x-canonical-private-synchronous:osd" "$1" "$2"
        fi
    fi
}

vol_percent() {
    wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{printf "%d", $2 * 100}'
}
vol_muted() { wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | grep -q MUTED; }
sink_name() {
    wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null |
        sed -n 's/.*node.description = "\(.*\)"/\1/p' | head -1
}

case "${1:-}" in
    volume)
        case "${2:-}" in
            up)   wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ -l 1.0 ;;
            down) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;;
            mute) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
        esac
        pct=$(vol_percent)
        if vol_muted; then
            notify "音量 已静音" "$(sink_name)" "$pct" "audio-volume-muted"
        else
            case "$pct" in
                [0-9]|[1-9][0-9]|100) icon="audio-volume-low" ;;
                [3-6]*) icon="audio-volume-medium" ;;
                *) icon="audio-volume-high" ;;
            esac
            notify "音量 ${pct}%" "$(sink_name)" "$pct" "$icon"
        fi
        ;;
    brightness)
        case "${2:-}" in
            up)   brightnessctl -q set 5%+ ;;
            down) brightnessctl -q set 5%- ;;
        esac
        pct=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%')
        notify "亮度 ${pct}%" "" "$pct" "display-brightness-high"
        ;;
    device)
        notify "${2:-新设备}" "${3:-}" "" "audio-card"
        ;;
    *)
        echo "用法: $0 volume up|down|mute | brightness up|down | device <标题> [正文]" >&2
        exit 1
        ;;
esac
