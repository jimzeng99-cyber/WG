# EasyTier Manager (`et`) · 跨平台官方核心安装与组网控制台

<p>
  <strong>100% 自主托管脚本 · 100% 拉取官方 <a href="https://github.com/EasyTier/EasyTier/releases">EasyTier/EasyTier</a> 发行版 · 中英双语交互控制台</strong><br/>
  <strong>Self-Hosted Manager · Direct Official <a href="https://github.com/EasyTier/EasyTier/releases">EasyTier/EasyTier</a> Releases · Bilingual (中文 / English) TUI</strong>
</p>

[中文说明](#-中文说明) · [English Guide](#-english-guide)

---

## 🇨🇳 中文说明

### 项目定位与安全性

- **完全自主独立**：仓库内置完整的 `easytier.sh` 控制台与 `install-et-shortcut.sh` 引导器，**不依赖任何第三方个人脚本仓库**。
- **100% 官方核心源**：所有二进制安装包直接取自 EasyTier 官方仓库 [`EasyTier/EasyTier` Releases](https://github.com/EasyTier/EasyTier/releases)，并强制通过**官方 `SHA256SUMS` 签名比对 + ZIP 归档完整性双重校验**后才会安装。
- **全网络环境自适应**：默认走 **GitHub 官方源直连**；仅当国内机器直连超时受阻时自动轮询加速通道兜底（支持通过 `GITHUB_PROXY` 指定自有镜像）。
- **深度兼容 EasyTier v2.7.2+**：
  - 原生适配 v2.7.x 严格 TOML 配置校验（`enable_kcp_proxy`、`enable_quic_proxy`、`relay_network_whitelist`）；
  - 从 2.6.x 升级时**自动备份并迁移旧配置废弃字段**、**自动清理重复的 `[::]:11010` 监听项**（消除 Linux `os error 98` 刷屏），经 `easytier-core --check-config` 预检通过后平滑重启服务。
- **现代化中英双语控制台**：实时状态仪表盘（系统架构 / 核心版本 / 服务运行灯 / 当前组网与虚拟 IP），支持在菜单内按 **`L`** 一键切换 **中文 ⇄ English** 并自动记忆。
- **跨平台免 `jq` 依赖**：原生支持 **Debian / Ubuntu / CentOS / Rocky / Arch / Alpine / macOS (Bash 3.2+) / FreeBSD**，覆盖 `x86_64`、`aarch64`、`armv7hf`、`armv7`、`armhf`、`mips`、`mipsel`、`riscv64`、`loongarch64`、`ppc64le` 全架构。

### 一键安装

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/install-et-shortcut.sh | sudo bash
```

安装 `et` 的同时**一键安装或平滑升级至官方最新 EasyTier（如 v2.7.2）**：

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/install-et-shortcut.sh | sudo ET_VERSION=v2.7.2 bash -s -- --upgrade
```

若服务器直连 `raw.githubusercontent.com` 受阻，可前置加速地址：

```bash
curl -fsSL https://gh-proxy.com/https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/install-et-shortcut.sh | sudo bash
```

### 控制台预览与快捷命令

```text
╭─────────────────────────────────────────────────────────────────
│  EasyTier Manager · 跨平台官方核心组网控制台   [中文 ⇄ EN [L]]
├─────────────────────────────────────────────────────────────────
│  系统平台 : linux (x86_64)    核心版本 : v2.7.2
│  服务状态 : ● 运行中          组网节点 : my-mesh (10.126.126.1)
╰─────────────────────────────────────────────────────────────────
```

日常命令行快捷操作：

```bash
sudo et               # 打开可视化交互控制台（按 L 一键切换中/英文）
sudo et upgrade       # 直接安装或升级官方最新 EasyTier 核心
sudo et status        # 查看服务运行状态
sudo et restart       # 平滑重启服务（含自动配置兼容检查）
sudo et peer          # 查看组网对端节点与路由表
sudo et log           # 实时跟踪运行日志
sudo et self-update   # 在线更新 et 管理脚本自身
sudo et lang en       # 切换为英文界面（sudo et lang zh 切回中文）
```

---

## 🌐 English Guide

### Highlights

- **100% Self-Contained & Official Upstream**: Both `easytier.sh` and `install-et-shortcut.sh` live directly in this repository with zero reliance on third-party script repos. Core binaries are fetched straight from official [`EasyTier/EasyTier` Releases](https://github.com/EasyTier/EasyTier/releases) and verified against official **`SHA256SUMS`** digests before installation.
- **Direct-First with Smart Fallback**: Connects directly to GitHub by default and automatically fails over to fallback mirrors when GitHub is throttled or blocked (customizable via `GITHUB_PROXY`).
- **Full EasyTier v2.7.2+ Compatibility**: Generates strict-schema-compliant TOML configs, automatically migrates legacy v2.6 keys (`enable_kcp_proxy`, `enable_quic_proxy`, `relay_network_whitelist`), deduplicates `[::]:11010` listeners on Linux, and runs `easytier-core --check-config` pre-flight validation prior to service restart.
- **Bilingual Modern TUI (`中文 ⇄ English`)**: Live dashboard displaying OS/arch, installed version, service status indicator, and active network/IP. Press **`L`** anytime in the menu or run `sudo et lang en` to switch languages persistently.
- **Zero `jq` Dependency**: Works out-of-the-box on Debian, Ubuntu, RHEL/Rocky, Arch, Alpine, macOS (native Bash 3.2+), and FreeBSD.

### Quick Start (English UI)

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/install-et-shortcut.sh | sudo ET_LANG=en bash
```

Install `et` and immediately install/upgrade EasyTier Core in one step:

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/install-et-shortcut.sh | sudo ET_LANG=en bash -s -- --upgrade
```

### CLI Subcommands

| Command | Description |
| --- | --- |
| `sudo et` | Launch interactive management console (`[L]` toggles Chinese/English) |
| `sudo et upgrade` | Install or upgrade official EasyTier Core (`ET_VERSION=v2.7.2` optional) |
| `sudo et status` | Check system service status (`systemd` / `OpenRC` / `launchd` / `rc.d`) |
| `sudo et restart` | Validate config compatibility & restart service |
| `sudo et peer` | Inspect connected mesh peers and virtual route table |
| `sudo et log` | Tail live service logs |
| `sudo et self-update` | Update `et` manager script from this repository |
| `sudo et lang <en\|zh>` | Persist preferred UI language (`en` or `zh`) |

### Environment Variables

| Variable | Purpose | Example |
| --- | --- | --- |
| `ET_LANG` | Set UI language (`zh` or `en`) | `ET_LANG=en` |
| `ET_VERSION` | Pin specific EasyTier release tag | `ET_VERSION=v2.7.2` |
| `GITHUB_PROXY` | Custom preferred GitHub mirror prefix | `GITHUB_PROXY=https://gh-proxy.com` |
| `SCRIPT_URL` | Custom raw URL for `easytier.sh` | `SCRIPT_URL=https://example.com/easytier.sh` |

---

## License

MIT License © 2026 jimzeng99-cyber
