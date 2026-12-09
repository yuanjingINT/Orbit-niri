#!/usr/bin/env bash
# 把 cliphist 的某条 id 放回剪贴板（自动识别图片 mime）
set -uo pipefail
id="${1:?用法: clip-copy-id.sh <id>}"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
printf '%s' "$id" | cliphist decode >"$tmp" 2>/dev/null || exit 1
mime="$(file -b --mime-type "$tmp" 2>/dev/null || echo text/plain)"
case "$mime" in
  image/*) wl-copy --type "$mime" <"$tmp" ;;
  *)       wl-copy <"$tmp" ;;
esac
