# EasyTier Manager (`et`) · 跨平台官方核心安装与组网控制台

<p>
  <strong>100% 自主托管脚本 · 100% 拉取官方 <a href="https://github.com/EasyTier/EasyTier/releases">EasyTier/EasyTier</a> 发行版 · 中英双语交互控制台</strong><br/>
  <strong>Self-Hosted Manager · Direct Official <a href="https://github.com/EasyTier/EasyTier/releases">EasyTier/EasyTier</a> Releases · Bilingual (中文 / English) TUI</strong>
</p>

[中文说明](#-中文说明) · [English Guide](#-english-guide)

---

## 🇨🇳 中文说明

### 项目定位与安全性

- **完全自主独立**：仓库 [`jimzeng99-cyber/WG`](https://github.com/jimzeng99-cyber/WG) 内置完整的 `easytier.sh` 控制台与 `install-et-shortcut.sh` 引导器，**不依赖任何第三方个人脚本仓库**。
- **100% 官方核心源**：所有二进制安装包直接取自 EasyTier 官方仓库 [`EasyTier/EasyTier` Releases](https://github.com/EasyTier/EasyTier/releases)，并强制通过**官方 `SHA256SUMS` 签名比对 + ZIP 归档完整性双重校验**后才会安装。
- **全网络环境自适应**：默认走 **GitHub 官方源直连**；仅当国内机器直连超时受阻时自动轮询加速通道兜底（也可在菜单 `[8]` 或环境变量 `GITHUB_PROXY` 指定自有镜像）。
- **深度兼容 EasyTier v2.7.2+ 与现有节点配置**：
  - 自动识别现有 `/etc/easytier/config.toml` 或 `/etc/easytier/easytier.toml` 配置，无缝接管运行中节点；
  - 原生适配 v2.7.x 严格 TOML 配置校验（`enable_kcp_proxy`、`enable_quic_proxy`、`relay_network_whitelist`），升级时自动清理重复的 `[::]:11010` 监听项并执行 `--check-config` 预检。
- **现代化中英双语控制台**：实时仪表盘展示系统架构、核心版本、服务状态灯、开机自启与当前组网 IP，支持在菜单内按 **`L`** 键一键切换 **中文 ⇄ English** 并自动记忆。
- **跨平台免 `jq` 依赖**：原生支持 **Debian / Ubuntu / CentOS / Rocky / Arch / Alpine / macOS (Bash 3.2+) / FreeBSD** 全架构。

### 一键安装

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/WG/main/install-et-shortcut.sh | sudo bash
```

安装 `et` 的同时**一键安装或平滑升级至官方最新 EasyTier（如 v2.7.2）**：

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/WG/main/install-et-shortcut.sh | sudo ET_VERSION=v2.7.2 bash -s -- --upgrade
```

若服务器直连 `raw.githubusercontent.com` 受阻，可前置加速地址：

```bash
curl -fsSL https://gh-proxy.com/https://raw.githubusercontent.com/jimzeng99-cyber/WG/main/install-et-shortcut.sh | sudo bash
```

### 控制台预览与快捷命令

```text
╭─────────────────────────────────────────────────────────────────
│  EasyTier Manager v2.1.0 · 官方核心组网控制台   [中文 ⇄ EN [L]]
├─────────────────────────────────────────────────────────────────
│  系统平台 : linux (x86_64)    核心版本 : 2.7.2-2d5d1c9e-20261223
│  服务状态 : ● 运行中          开机自启 : 已开启
│  当前组网 : ml4497 (DHCP)     (/etc/easytier/config.toml)
╰─────────────────────────────────────────────────────────────────
```

日常命令行快捷操作：

| 命令 | 说明 |
| --- | --- |
| `et` | 打开可视化双语交互控制台（按 `L` 一键切换中/英文） |
| `et upgrade` / `et install [--version v2.7.2]` | 直接安装或升级官方最新 EasyTier 核心 |
| `et start` / `et stop` / `et restart` | 启动 / 停止 / 重启 EasyTier 系统服务 |
| `et enable` / `et disable` | 开启 / 关闭开机自启 |
| `et status` | 查看系统守护进程运行状态 |
| `et peers` / `et routes` / `et node` | 查询已连接对等节点、路由表与本机节点状态（亦支持单数 `et peer` / `et route` 及 `-v` / `-o json`） |
| `et config [show\|edit\|path\|check]` | 查看内容、调用编辑器修改、打印路径或校验配置 |
| `et logs [-f]` | 查看服务运行日志（加 `-f` 实时跟随输出） |
| `et proxy [<URL>\|--clear]` | 设置或清除 GitHub 下载加速镜像前缀 |
| `et self-update` | 在线更新 `et` 管理脚本自身 |
| `et uninstall [--yes]` | 停止服务并彻底清理二进制、配置文件及快捷命令 |
| `et lang <en\|zh>` | 切换并保存界面语言（英文 / 中文） |

---

## 🌐 English Guide

### Highlights

- **100% Self-Contained & Official Upstream**: Hosted cleanly in [`jimzeng99-cyber/WG`](https://github.com/jimzeng99-cyber/WG) with zero reliance on third-party script repos. Core binaries are fetched straight from official [`EasyTier/EasyTier` Releases](https://github.com/EasyTier/EasyTier/releases) and verified against official **`SHA256SUMS`** digests before installation.
- **Direct-First with Smart Fallback**: Connects directly to GitHub by default and automatically fails over to fallback mirrors when GitHub is throttled or blocked (customizable via menu `[8]` or `GITHUB_PROXY`).
- **Full EasyTier v2.7.2+ Compatibility**: Seamlessly adopts existing `/etc/easytier/config.toml` or `easytier.toml`, auto-migrates legacy v2.6 keys, deduplicates `[::]:11010` listeners on Linux, and validates configs with `easytier-core --check-config` before restarting.
- **Bilingual Modern TUI (`中文 ⇄ English`)**: Live dashboard displaying OS/arch, core version, running & auto-boot indicators, and active network/IP. Press **`L`** anytime in the menu or run `sudo et lang en` to switch languages persistently.

### Quick Start (English UI)

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/WG/main/install-et-shortcut.sh | sudo ET_LANG=en bash
```

Install `et` and immediately install/upgrade EasyTier Core in one step:

```bash
curl -fsSL https://raw.githubusercontent.com/jimzeng99-cyber/WG/main/install-et-shortcut.sh | sudo ET_LANG=en bash -s -- --upgrade
```

### CLI Subcommands

| Command | Description |
| --- | --- |
| `sudo et` | Launch interactive bilingual console (`[L]` toggles Chinese/English) |
| `et peer` / `et node` / `et route` | Direct pass-through to `easytier-cli` (supports `-v`, `-o json`, `stun`, `stats`, etc.) |
| `sudo et upgrade` | Install or upgrade official EasyTier Core (`ET_VERSION=v2.7.2` optional) |
| `sudo et status` | Check system service status (`systemd` / `OpenRC` / `launchd` / `rc.d`) |
| `sudo et restart` | Validate config compatibility & restart service |
| `sudo et log` | Tail live service logs (`-n` for recent lines without follow) |
| `sudo et self-update` | Update `et` manager script from `jimzeng99-cyber/WG` |
| `sudo et lang <en\|zh>` | Persist preferred UI language (`en` or `zh`) |

---

## License

MIT License © 2026 jimzeng99-cyber
