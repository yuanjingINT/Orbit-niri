#!/bin/sh
# 执行电源动作（由电源菜单调用）
case "$1" in
  poweroff)  systemctl poweroff ;;
  reboot)    systemctl reboot ;;
  screenoff) niri msg action power-off-monitors ;;
  lock)      swaylock -f ;;
  lockoff)   swaylock -f & sleep 0.5; niri msg action power-off-monitors ;;
  logout)    niri msg action quit ;;
esac
