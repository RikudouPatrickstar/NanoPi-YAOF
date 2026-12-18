# NanoPi-YAOF

基于 [QiuSimons/YAOF](https://github.com/QiuSimons/YAOF) 的 NanoPi R2S / R4S 精简固件构建项目。

本项目沿用 YAOF 的项目结构（`profiles/`、`scripts/`、`files/`、`.github/workflows/`），
但不在仓库中保存上游源码。GitHub Actions 工作流会在构建时拉取上游 YAOF 代码，
覆盖本项目的精简配置（`profiles/packages.*` 与 `zzz-default-settings`），然后调用上游构建脚本组装固件。

> 本项目仅用于学习与个人使用，请勿用于商业用途。

## 与上游 YAOF 的差异

- 仅针对 **NanoPi R2S** 与 **NanoPi R4S** 编译，不构建 X86、R2C、R3S。
- 移除以下组件（已从本项目 `profiles/packages.common` 中删除对应软件包及中文翻译）：
  - HomeProxy
  - Honk / dae
  - WireGuard（含 `qrencode` 二维码依赖）
  - ZeroTier
  - DDNS
  - UPnP
  - 3cat
  - AirConnect（`luci-app-airconnect`）
  - 文件管理（`luci-app-filemanager`）
- 保留 YAOF 的其余特性：
  - Nikki（基于 mihomo 的透明代理）
  - FlowCone（基于 eBPF 的 FullCone NAT）
  - SQM（CAKE / FQ_Codel）
  - NATMap-T、Bandix、AP-Modem、ARP 绑定
  - Samba4 文件共享、网络唤醒（WOL）、xfrpc 内网穿透
  - 分区扩容、USB 网络共享（RNDIS / CDC-Ether / usbmuxd）
  - BBR / zram、PWM 风扇驱动
  - 默认集成 `vim-fuller`、`dos2unix`、`htop`、`tree`、`unzip`
- 固件文件名前缀改为 `NanoPi-YAOF`，便于与上游 YAOF 固件区分。
- 固件默认管理地址为 `192.168.24.1`，默认关闭 IPv6。

## 硬件支持

| 设备型号 | 架构 Target/Subtarget | 官方 Profile 名 | 固件输出标识 |
| :--- | :--- | :--- | :--- |
| **NanoPi R2S** | `rockchip/armv8` | `friendlyarm_nanopi-r2s` | `NanoPi-YAOF-nanopi-r2s-...` |
| **NanoPi R4S** | `rockchip/armv8` | `friendlyarm_nanopi-r4s` | `NanoPi-YAOF-nanopi-r4s-...` |

## 工作原理

1. `R2S-OpenWrt` / `R4S-OpenWrt` 工作流手动触发或在本项目配置变更时运行。
2. `OpenWrt-Matrix` 解析 OpenWrt 版本，并生成 R2S / R4S 构建矩阵。
3. `scripts/prepare-yaof.sh` 克隆指定引用的上游 YAOF 到 `upstream/yaof/`。
4. 用本项目的 `profiles/` 与 `files/` 覆盖上游副本；软件包清单直接在本项目维护，
   首次开机默认设置使用本项目的 `files/etc/uci-defaults/zzz-default-settings`。
5. 动态修改上游 `scripts/build.sh` 中的固件文件名前缀为 `NanoPi-YAOF-`。
6. `scripts/build.sh` 校验设备型号后调用上游 ImageBuilder 构建脚本组装固件。
7. 固件上传到 Actions Artifact；手动触发或打标签时同步发布到 GitHub Releases。

本项目直接维护 `profiles/packages.*` 与 `files/etc/uci-defaults/zzz-default-settings`，
不需要额外的组件移除配置；上游仅提供构建脚本、ImageBuilder 配置与 OpenWrt-Add 软件源。

## 项目结构

```text
.
├── .github/workflows/
│   ├── R2S-OpenWrt.yml       # R2S 构建入口
│   ├── R4S-OpenWrt.yml       # R4S 构建入口
│   ├── OpenWrt-Matrix.yml    # 通用版本解析、构建矩阵与构建流程
│   ├── Clean-Cache.yml       # 清理旧 ImageBuilder 缓存
│   └── Cleaning.yml          # 每周定期清理 Release / Artifact / 工作流记录
├── config/
│   └── upstream.env          # 上游仓库地址、默认引用等配置
├── files/
│   └── etc/uci-defaults/zzz-default-settings  # 首次开机默认设置
├── profiles/
│   ├── packages.common       # 通用精简软件包清单
│   └── packages.rockchip     # Rockchip 平台软件包清单
├── scripts/
│   ├── prepare-yaof.sh       # 拉取上游 YAOF 并执行动态替换
│   ├── build.sh              # 本项目构建入口，调用上游构建脚本
│   └── clean-cache.cjs       # 缓存清理逻辑
└── README.md
```

## 使用方法

### 在 GitHub Actions 中构建

1. 将本项目推送到 GitHub 仓库，并确保工作流具备写权限：
   `Settings -> Actions -> General -> Workflow permissions` 选择 `Read and write permissions`。
2. 在 `Actions` 页面选择 `R2S-OpenWrt` 或 `R4S-OpenWrt`，点击 `Run workflow`。
3. 可按需填写：
   - `version`：OpenWrt 版本或系列，例如 `25.12`、`24.10`、`25.12.6` 或 `latest`。
   - `yaof_ref`：上游 YAOF 分支、标签或提交，默认 `25.12`；填 `latest` 表示上游默认分支。
4. 构建完成后，在对应工作流的 Artifact 中下载固件；手动触发时还会创建
   形如 `NanoPi-YAOF-R2S-25.12.6-2026-12-18` 的 Release 标签。
5. 向 `profiles/`、`files/`、`scripts/`、`config/` 或工作流文件提交改动时，
   R2S 与 R4S 工作流会自动运行。

### 本地构建

本地需要安装 `git`、`curl`、`tar`、`zstd`、`make`、`gawk`、`rsync` 以及 ImageBuilder 所需依赖。

```bash
# 1. 拉取上游 YAOF 并动态替换（可指定分支、标签或提交）
bash scripts/prepare-yaof.sh 25.12

# 2. 构建 R2S 固件
bash scripts/build.sh rockchip armv8 friendlyarm_nanopi-r2s packages.rockchip 25.12.6

# 3. 构建 R4S 固件
bash scripts/build.sh rockchip armv8 friendlyarm_nanopi-r4s packages.rockchip 25.12.6
```

构建产物位于 `upstream/yaof/artifact/`，ImageBuilder 压缩包缓存在 `.cache/imagebuilder/`。

## 自定义说明

- **增删软件包**：直接编辑 `profiles/packages.common` 或 `profiles/packages.rockchip`。
- **恢复被移除的组件**：参照上游 YAOF 的软件包清单，把对应软件包行加入 `profiles/`，
  并按需调整 `files/` 下的默认配置。
- **移除其他组件**：直接从 `profiles/packages.*` 中删除对应软件包行即可。
- **调整上游来源**：修改 `config/upstream.env` 中的 `YAOF_REPO` 与 `YAOF_REF`，
  或在触发工作流时通过 `yaof_ref` 指定。建议固定到具体标签以保证构建可复现。
- **修改默认配置**：编辑 `files/etc/uci-defaults/zzz-default-settings`。

## 缓存与清理

- ImageBuilder 缓存键包含运行环境、Target/Subtarget 与完整 OpenWrt 版本，
  R2S 与 R4S 共用 `rockchip/armv8` 缓存。
- 每轮构建结束后，`Clean-Cache.yml` 按 Git ref 与平台仅保留最近创建的一份缓存。
- 每周一北京时间 09:01 的 `Cleaning` 工作流会清理超过 3 天的 Artifact、工作流记录，
  并仅保留最近 20 份 Release。也可在 Actions 页面手动运行。

## 注意事项

- 本项目依赖上游 YAOF 的 ImageBuilder 构建脚本与 OpenWrt-Add 软件源；若上游结构发生较大调整，
  可能需要同步更新 `scripts/prepare-yaof.sh` 中的动态替换逻辑。
- 上游工作流默认会拉取 OpenWrt-Add 的预编译 APK，构建过程需要访问 GitHub 与
  `downloads.openwrt.org`。
- 本项目遵循 GNU GPLv3 许可证，详见 `LICENSE`。

## 致谢

- [QiuSimons/YAOF](https://github.com/QiuSimons/YAOF)
- [QiuSimons/OpenWrt-Add](https://github.com/QiuSimons/OpenWrt-Add)
- [OpenWrt](https://github.com/openwrt/openwrt)
- [RikudouPatrickstar/NanoPi-OpenWrt](https://github.com/RikudouPatrickstar/NanoPi-OpenWrt)
