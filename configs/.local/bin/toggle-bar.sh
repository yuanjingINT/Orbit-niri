#!/bin/sh
# Super+B. Limit the toggle to this user's Waybar.
if ! pkill -u "$(id -u)" -x waybar; then
    MALLOC_ARENA_MAX=2 setsid waybar </dev/null >/dev/null 2>&1 &
fi
