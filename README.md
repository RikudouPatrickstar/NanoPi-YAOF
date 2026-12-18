# NanoPi-YAOF

基于 [QiuSimons/YAOF](https://github.com/QiuSimons/YAOF) 的 NanoPi R2S / R4S 精简固件项目。

本项目采用与 YAOF 相同的项目结构（`profiles/`、`scripts/`、`files/`、`.github/workflows/`），
在 GitHub Actions 工作流中拉取上游 YAOF 代码，覆盖本项目的精简配置，并对上游软件包清单进行动态替换，
最终只保留 NanoPi R2S / R4S 所需的组件。

## 与上游 YAOF 的差异

- 仅编译 NanoPi R2S / R4S，不构建 X86、R2C、R3S。
- 移除以下组件：
  - HomeProxy
  - Honk / dae
  - WireGuard
  - ZeroTier
  - DDNS
  - UPnP
  - 3cat
- 保留 YAOF 的 Nikki、FlowCone、SQM、NATMap-T、Bandix、AP-Modem、ARP 绑定、
  AirConnect、文件管理、分区扩容、USB 网络共享、BBR 等特性。
- 固件文件名前缀改为 `NanoPi-YAOF`，便于与上游固件区分。

> 本项目仅用于学习与个人使用，请勿用于商业用途。

## 工作原理

1. GitHub Actions 先解析 OpenWrt 版本并生成 R2S / R4S 构建矩阵。
2. `scripts/prepare-yaof.sh` 克隆指定引用（分支、标签或提交）的上游 YAOF。
3. 将本项目的 `profiles/` 与 `files/` 覆盖到上游副本。
4. 按 `config/removed-components.txt` 中的规则过滤上游软件包清单，移除指定组件。
5. 动态修改上游构建脚本中的固件文件名前缀。
6. 调用上游 `scripts/build.sh`，使用 OpenWrt ImageBuilder 组装固件。
7. 上传固件到 Actions Artifact，并在手动触发或打标签时发布到 GitHub Releases。

详细说明、目录结构、构建方法和自定义方式将在后续提交中补充。
