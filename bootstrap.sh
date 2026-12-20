#!/usr/bin/env bash
# 从同一个 GitHub 快照运行安装器，参数原样传递。
set -euo pipefail
for cmd in curl tar mktemp; do
    command -v "$cmd" >/dev/null || { echo "缺少 $cmd" >&2; exit 1; }
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 12 \
    https://codeload.github.com/yuanjingINT/miniri/tar.gz/refs/heads/main \
    -o "$tmp/miniri.tar.gz"
tar -xzf "$tmp/miniri.tar.gz" -C "$tmp" --no-same-owner
bash "$tmp/miniri-main/install.sh" "$@"
