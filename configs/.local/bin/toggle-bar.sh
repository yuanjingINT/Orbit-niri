#!/bin/sh
# 显示/隐藏 waybar 状态栏（Super+B）
if pgrep -x waybar >/dev/null 2>&1; then
    pkill -x waybar
else
    setsid waybar >/dev/null 2>&1 &
fi