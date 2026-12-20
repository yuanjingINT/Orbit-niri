#!/usr/bin/env bash
# 从同一个 GitHub 快照运行安装器，参数原样传递。
set -euo pipefail
for cmd in curl tar mktemp; do
    command -v "$cmd" >/dev/null || { echo "缺少 $cmd" >&2; exit 1; }
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/source"
archive="$tmp/source.tar.gz"
download() {
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 12 --max-time 75 \
        "https://codeload.github.com/yuanjingINT/$1/tar.gz/refs/heads/main" -o "$archive"
}
# Keep a short transition path for the same repository under its former name.
download Orbit-niri || download miniri
tar -xzf "$archive" -C "$tmp/source" --no-same-owner --strip-components=1
test -f "$tmp/source/install.sh"
bash "$tmp/source/install.sh" "$@"
