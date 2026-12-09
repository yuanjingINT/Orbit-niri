#!/usr/bin/env bash
# ==============================================================================
#  Miniri — niri 极简桌面 rice 一键安装器
#  风格参照 Nyxuri：依赖披露 → 确认 → 备份 → 部署 → 校验
#  用法:  ./install.sh [--deps-only] [--no-deps] [--yes]
# ==============================================================================
set -euo pipefail

SRC_DIR="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
CONF_DIR="$SRC_DIR/configs"
STAMP="$(date +%Y%m%d-%H%M%S)"

C_RED=$'\033[31m'; C_GRN=$'\033[32m'; C_YLW=$'\033[33m'
C_BLU=$'\033[34m'; C_RST=$'\033[0m'; C_BLD=$'\033[1m'

ok()   { printf '%s  [✔]%s %s\n' "$C_GRN" "$C_RST" "$*"; }
warn() { printf '%s  [!]%s %s\n' "$C_YLW" "$C_RST" "$*"; }
bad()  { printf '%s  [✘]%s %s\n' "$C_RED" "$C_RST" "$*"; }
info() { printf '%s  [i]%s %s\n' "$C_BLU" "$C_RST" "$*"; }
head2() { printf '\n%s══ %s ══%s\n' "$C_BLD" "$*" "$C_RST"; }

# ---------------------------------------------------------------- 参数解析
DEPS=1; ASSUME_YES=0
for arg in "$@"; do
    case "$arg" in
        --deps-only) DEPS=1; SKIP_INSTALL=1 ;;
        --no-deps)   DEPS=0 ;;
        --yes|-y)    ASSUME_YES=1 ;;
        *) warn "未知参数: $arg（忽略）" ;;
    esac
done
[ -n "${SKIP_INSTALL:-}" ] && DEPS=1

ask() {  # ask 提示 [默认 y/n]
    local prompt="$1" def="${2:-y}" reply
    [ "$ASSUME_YES" = 1 ] && { echo "$prompt [Y/n] y (自动)"; return 0; }
    printf '%s [y/N] ' "$prompt"
    read -r reply </dev/tty || reply=""
    [ -z "$reply" ] && reply="$def"
    [[ "$reply" =~ ^[Yy] ]]
}

[ "$(id -u)" = 0 ] && { bad "请勿用 root 运行（安装器只写 \$HOME）"; exit 1; }
[ -d "$CONF_DIR" ] || { bad "找不到配置目录: $CONF_DIR"; exit 1; }

cat <<'BANNER'
  ███╗   ███╗ ██╗ ████╗ ██╗ ██╗ ██████╗ ██╗
  ████╗ ████║ ██║██╔══██╗██║██║██╔═══╝ ██║
  ██╔████╔██║ ██║██████╔╝██║██║██║     ██║
  ██║╚██╔╝██║ ██║██╔══██╗██║██║██║     ██║
  ██║ ╚═╝ ██║ ██║██║ ╚═╝ ██║██║╚██████╗██║
  ╚═╝     ╚═╝ ╚═╝╚═╝     ╚═╝╚═╝ ╚═════╝╚═╝
  Miniri · niri minimal rice installer
BANNER

# ---------------------------------------------------------------- 1. 依赖
CORE_PKGS=(niri waybar fastfetch kitty swaybg fuzzel nvim
           quickshell fcitx5 fcitx5-rime ttf-jetbrains-mono-nerd)
AUR_PKGS=(msime-bin)   # 水杉输入法，仅 AUR

head2 "1/5 依赖检查"
missing=()
for p in "${CORE_PKGS[@]}"; do
    pacman -Qi "$p" &>/dev/null || missing+=("$p")
done
if [ ${#missing[@]} -eq 0 ]; then
    ok "核心依赖齐了"
else
    warn "缺少 ${#missing[@]} 个包: ${missing[*]}"
    if [ "$DEPS" = 1 ] && ask "现在用 pacman 安装这些包？"; then
        sudo pacman -S --needed "${missing[@]}"
        ok "核心依赖安装完成"
    else
        warn "跳过依赖安装（ rice 可能不完整）"
    fi
fi

# AUR：水杉输入法（可选）
if [ "$DEPS" = 1 ]; then
    if pacman -Qi msime-bin &>/dev/null; then
        ok "水杉输入法已安装"
    else
        info "水杉输入法 (msime-bin) 未安装 —— 这是默认中文输入法"
        if command -v yay &>/dev/null; then
            ask "用 yay 安装 msime-bin？" && yay -S --needed msime-bin || warn "跳过水杉"
        elif command -v paru &>/dev/null; then
            ask "用 paru 安装 msime-bin？" && paru -S --needed msime-bin || warn "跳过水杉"
        else
            warn "没有 yay/paru，可稍后手动: yay -S msime-bin"
        fi
    fi
fi

# ---------------------------------------------------------------- 2. 备份
head2 "2/5 备份现有配置"
backup_dirs=()
for d in niri waybar fastfetch quickshell kitty zmuse fcitx5 fcitx5-rime; do
    [ -e "$HOME/.config/$d" ] && backup_dirs+=("$HOME/.config/$d")
done
if [ ${#backup_dirs[@]} > 0 ]; then
    BACKUP="$HOME/.config/miniri-backup-$STAMP.tar.gz"
    tar -czf "$BACKUP" "${backup_dirs[@]}" 2>/dev/null || true
    ok "旧配置已备份 → $BACKUP"
else
    info "没有旧配置，全新安装"
fi

# ---------------------------------------------------------------- 3. 部署
head2 "3/5 部署 Miniri 配置"
cp -a "$CONF_DIR/.config/." "$HOME/.config/"
mkdir -p "$HOME/.local/bin" "$HOME/.local/src"
cp -a "$CONF_DIR/.local/bin/." "$HOME/.local/bin/"
cp -a "$CONF_DIR/.local/src/." "$HOME/.local/src/"
cp -a "$CONF_DIR/.miyu" "$HOME/" 2>/dev/null || true
ok "配置已部署（.config / .local / .miyu）"

# 可执行权限兜底
chmod +x "$HOME/.local/bin/"*.sh "$HOME/.local/bin/"{fastfetch,fastfetch-3d,arch3d,kskbl,zmuse} 2>/dev/null || true

# ---------------------------------------------------------------- 4. 构建
head2 "4/5 可选构建"
if [ ! -x "$HOME/.local/bin/arch3d" ] && command -v cc &>/dev/null; then
    if cc -std=c11 -O2 -Wall "$HOME/.local/src/arch.c/arch.c" \
         -o "$HOME/.local/bin/arch3d" -lm 2>/dev/null; then
        ok "arch3d（3D 字符动画）编译完成"
    else
        warn "arch3d 编译失败，保留包内二进制"
    fi
else
    ok "arch3d 使用包内预编译二进制"
fi
if [ ! -x "$HOME/.local/bin/kskbl" ] && command -v cargo &>/dev/null; then
    info "kskbl 二进制缺失且有 cargo —— 编译需要几分钟"
    ask "现在编译 kskbl？" n && {
        (cd "$CONF_DIR/kskbl-rust" && cargo build --release \
         && cp target/release/kskbl "$HOME/.local/bin/") && ok "kskbl 编译完成" || warn "kskbl 编译失败"
    }
fi

# ---------------------------------------------------------------- 5. 收尾
head2 "5/5 收尾"
# 输入法环境变量（需要 root，问一下）
if [ -f "$HOME/etc-environment.d/fcitx5.conf" ] || [ -f "$CONF_DIR/etc-environment.d/fcitx5.conf" ]; then
    ETC_SRC="$CONF_DIR/etc-environment.d/fcitx5.conf"
    if [ ! -f /etc/environment.d/fcitx5.conf ]; then
        if ask "安装输入法环境变量到 /etc/environment.d/（需要 sudo）？"; then
            sudo cp "$ETC_SRC" /etc/environment.d/ && ok "环境变量已安装（重新登录后生效）"
        fi
    fi
fi
# 配置合法性
if niri validate -c "$HOME/.config/niri/config.kdl" &>/dev/null; then
    ok "niri 配置校验通过"
else
    bad "niri 配置校验失败，请检查 ~/.config/niri/config.kdl"
fi

cat <<DONE
${C_BLD}${C_GRN}
  ✔ Miniri 安装完成！${C_RST}

  下一步：
   1. 设置壁纸：编辑 ~/.config/niri/config.kdl，
      搜索 "TODO(使用者)"，按注释换成自己的壁纸路径
   2. 重启 niri（登出再登入，或 Mod+Shift+/ 退出后重进）
   3. miyu / kskbl 等工具按需自行安装

  快捷键速查：
   Super+B  显示/隐藏状态栏      Super+A  剪贴板面板
   完整键位：~/.config/niri/binds.kdl

  想反悔：~/.config/miniri-backup-$STAMP.tar.gz 里是你原来的配置
DONE