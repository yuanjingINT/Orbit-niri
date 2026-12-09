# Miniri

niri 极简桌面 rice · 一键安装器（风格参照 Nyxuri）

## 一键安装

```sh
tar -xzf miniri-installer.tar.gz
cd miniri
./install.sh          # 交互模式：每步确认
./install.sh --yes    # 全自动
./install.sh --no-deps  # 只部署配置，不装包
```

## 安装器做什么

1. **依赖检查** — niri / waybar / fastfetch / kitty / swaybg / fuzzel / nvim /
   quickshell / fcitx5 / Nerd Font，缺啥问你要不要 pacman 装；
   水杉输入法（msime-bin，AUR）单独确认
2. **备份** — 已有配置打包到 ~/.config/miniri-backup-<时间戳>.tar.gz
3. **部署** — .config / .local / .miyu 全部就位
4. **构建** — arch3d 缺二进制时现场编译；kskbl 可选 cargo 编译
5. **收尾** — fcitx5 环境变量（可选 sudo）、niri validate 校验

## 装完之后

- 壁纸：编辑 ~/.config/niri/config.kdl 搜 `TODO(使用者)`
- 重启 niri 生效
- Super+B 状态栏开关 / Super+A 剪贴板

## 目录

```
miniri/
├── install.sh        # 一键安装器
├── configs/          # 已清洗的 rice（无个人路径/密钥）
│   ├── .config/{niri,waybar,fastfetch,quickshell,kitty,zmuse,fcitx5,...}
│   ├── .local/{bin,src}
│   ├── .miyu/
│   ├── kskbl-rust/
│   └── etc-environment.d/
└── README.md
```

## 一键安装（curl | bash）

```sh
# GitHub（推荐）
curl -fsSL https://raw.githubusercontent.com/yuanjingINT/miniri/main/bootstrap.sh | bash

# GitLab 镜像
curl -fsSL https://git.tuxai.org/personal/miniri/-/raw/main/bootstrap.sh | bash
```

引导脚本自动优先 GitHub，拉不动时回退 GitLab 镜像。
