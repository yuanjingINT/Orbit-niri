#!/usr/bin/env bash
# Miniri 一键安装引导脚本（curl | bash 入口）
# 用法: curl -fsSL <raw-url>/bootstrap.sh | bash
# 逻辑: 优先 GitHub，失败回退 GitLab 镜像；拉仓库快照后执行 install.sh
set -euo pipefail

GH="https://github.com/yuanjingINT/miniri"
GL="https://git.tuxai.org/personal/miniri"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

fetch() {  # fetch <repo-base-url>
    curl -fsSL --connect-timeout 8 "$1/archive/refs/heads/main.tar.gz" -o "$TMP/pkg.tar.gz"
}

echo "[Miniri] 正在获取安装包..."
if fetch "$GH"; then
    echo "[Miniri] 源: GitHub"
elif fetch "$GL"; then
    echo "[Miniri] 源: GitLab 镜像"
else
    echo "[Miniri] ✘ GitHub 与 GitLab 镜像都拉取失败" >&2; exit 1
fi

tar -xzf "$TMP/pkg.tar.gz" -C "$TMP"
root="$(find "$TMP" -maxdepth 2 -name install.sh | head -1)"
[ -n "$root" ] || { echo "[Miniri] ✘ 包内找不到 install.sh" >&2; exit 1; }
exec bash "$root" "$@"
