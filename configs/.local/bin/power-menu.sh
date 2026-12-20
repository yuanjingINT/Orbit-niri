#!/bin/sh
# Super+X 电源菜单（fuzzel，选中即执行）
choice=$(printf '%s\n' \
  '关机' \
  '重启' \
  '熄屏' \
  '锁屏' \
  '锁屏并熄屏' \
  '退出登录' \
  | fuzzel --dmenu --prompt '电源 › ' --lines 6 --width 30) || exit 0
case "$choice" in
  关机)       exec "$HOME/.local/bin/power-run.sh" poweroff ;;
  重启)       exec "$HOME/.local/bin/power-run.sh" reboot ;;
  熄屏)       exec "$HOME/.local/bin/power-run.sh" screenoff ;;
  锁屏)       exec "$HOME/.local/bin/power-run.sh" lock ;;
  锁屏并熄屏) exec "$HOME/.local/bin/power-run.sh" lockoff ;;
  退出登录)   exec "$HOME/.local/bin/power-run.sh" logout ;;
esac
