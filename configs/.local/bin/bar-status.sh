#!/bin/sh
# quickshell 状态栏数据源：每行的顺序固定
# 1 音量% 2 静音 3 电池% 4 电池状态 5 网络 6 焦点窗口标题
vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
volp=$(printf '%s' "$vol" | awk '{printf "%d", $2*100}')
case "$vol" in *MUTED*) muted=1 ;; *) muted=0 ;; esac
bat=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null)
bst=$(cat /sys/class/power_supply/BAT0/status 2>/dev/null)
net=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | awk -F: '$1=="yes"{print $2; exit}')
[ -z "$net" ] && net=$(nmcli -t -f device,state dev 2>/dev/null | awk -F: '$2=="connected"{print "有线"; exit}')
[ -z "$net" ] && net="离线"
title=$(niri msg --json focused-window 2>/dev/null | jq -r '.title // ""' 2>/dev/null)
printf '%s\n%s\n%s\n%s\n%s\n%s\n' "${volp:-0}" "$muted" "${bat:-}" "$bst" "$net" "$title"
