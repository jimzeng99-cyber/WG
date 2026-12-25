#!/usr/bin/env bash
set -Eeuo pipefail

# ==============================================================================
# EasyTier Manager (et) — One-Command Shortcut Bootstrapper
# Repository : https://github.com/jimzeng99-cyber/easytier-installer
# Upstream   : https://github.com/EasyTier/EasyTier (100% Official Releases)
# ==============================================================================

SCRIPT_URL="${SCRIPT_URL:-https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/easytier.sh}"
INSTALL_DIR="${INSTALL_DIR:-/usr/local/sbin}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
SCRIPT_PATH="${SCRIPT_PATH:-$INSTALL_DIR/easytier.sh}"
LANG_PREF_FILE="${INSTALL_DIR}/.easytier_et_lang"
TMP_FILE=""
UI_LANG="zh"

GITHUB_PROXIES=(
  "https://gh-proxy.com"
  "https://ghproxy.net"
  "https://mirror.ghproxy.com"
)

BOLD="\033[1m"
DIM="\033[2m"
GREEN="\033[1;32m"
RED="\033[1;31m"
YELLOW="\033[1;33m"
BLUE="\033[1;34m"
CYAN="\033[1;36m"
WHITE="\033[1;37m"
NC="\033[0m"

cleanup() {
  if [ -n "${TMP_FILE:-}" ] && [ -f "${TMP_FILE:-}" ]; then
    rm -f "$TMP_FILE"
  fi
}
trap cleanup EXIT

init_lang() {
  local lang_val="${ET_LANG:-}"
  if [ -z "$lang_val" ] && [ -f "$LANG_PREF_FILE" ]; then
    IFS= read -r lang_val < "$LANG_PREF_FILE" 2>/dev/null || true
  fi
  case "$lang_val" in
    en|EN|en_*|EN_*) UI_LANG="en" ;;
    *) UI_LANG="zh" ;;
  esac
}

t() {
  if [ "$UI_LANG" = "en" ]; then
    printf '%s' "$2"
  else
    printf '%s' "$1"
  fi
}

log_info() { printf "  ${BLUE}[INFO]${NC} %b\n" "$*"; }
log_ok()   { printf "  ${GREEN}[ OK ]${NC} %b\n" "$*"; }
log_warn() { printf "  ${YELLOW}[WARN]${NC} %b\n" "$*"; }

die() {
  printf "  ${RED}[ERR ]${NC} %b\n" "$*" >&2
  exit 1
}

need_root() {
  if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    die "$(t "请以 root 或 sudo 权限运行，例如: sudo bash ${0:-install-et-shortcut.sh}" "Please run as root or with sudo, e.g.: sudo bash ${0:-install-et-shortcut.sh}")"
  fi
}

detect_os() {
  case "$(uname -s 2>/dev/null || true)" in
    Linux)   OS_NAME="linux" ;;
    Darwin)  OS_NAME="macos" ;;
    FreeBSD) OS_NAME="freebsd" ;;
    *)       OS_NAME="unknown" ;;
  esac
}

fetch_url() {
  local url="$1"
  local target="$2"

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --connect-timeout 8 -m 30 "$url" -o "$target"
  elif command -v wget >/dev/null 2>&1; then
    wget -q --timeout=20 -O "$target" "$url"
  else
    die "$(t "需要安装 curl 或 wget" "curl or wget is required")"
  fi
}

is_valid_shell_script() {
  local file="$1"
  [ -s "$file" ] || return 1
  sed -i.bak 's/\r$//' "$file" 2>/dev/null || sed -i 's/\r$//' "$file"
  rm -f "${file}.bak"

  local first_line=""
  IFS= read -r first_line < "$file" || return 1
  case "$first_line" in
    '#!'*) ;;
    *) return 1 ;;
  esac

  bash -n "$file" >/dev/null 2>&1 || return 1
  return 0
}

download_menu_script() {
  local target="$1"

  if [ -z "${FORCE_REMOTE:-}" ] && [ -f "${0:-}" ]; then
    local script_dir
    script_dir="$(cd "$(dirname "$0")" 2>/dev/null && pwd || true)"
    if [ -n "$script_dir" ] && [ -f "${script_dir}/easytier.sh" ] && [ "$SCRIPT_URL" = "https://raw.githubusercontent.com/jimzeng99-cyber/easytier-installer/main/easytier.sh" ]; then
      cp "${script_dir}/easytier.sh" "$target"
      if is_valid_shell_script "$target"; then
        log_ok "$(t "已加载同目录本地脚本: ${script_dir}/easytier.sh" "Loaded local script: ${script_dir}/easytier.sh")"
        return 0
      fi
    fi
  fi

  local custom_proxy="${GITHUB_PROXY:-}"
  custom_proxy="${custom_proxy%/}"

  local candidates=()
  if [ -n "$custom_proxy" ]; then
    candidates+=("${custom_proxy}/${SCRIPT_URL}")
  fi
  candidates+=("$SCRIPT_URL")

  local proxy clean_proxy
  for proxy in "${GITHUB_PROXIES[@]}"; do
    clean_proxy="${proxy%/}"
    [ -z "$clean_proxy" ] && continue
    [ "$clean_proxy" = "$custom_proxy" ] && continue
    candidates+=("${clean_proxy}/${SCRIPT_URL}")
  done

  local candidate
  for candidate in "${candidates[@]}"; do
    log_info "$(t "拉取脚本源" "Fetching"): ${CYAN}${candidate}${NC}"
    rm -f "$target"
    if fetch_url "$candidate" "$target" && is_valid_shell_script "$target"; then
      log_ok "$(t "脚本下载与语法完整性校验通过" "Download and syntax verification passed")"
      return 0
    fi
    log_warn "$(t "当前源不可用，正在自动切换备用通道..." "Source unavailable, switching fallback channel...")"
  done

  die "$(t "所有通道均无法获取有效的 easytier.sh，请检查网络连接" "Failed to download a valid easytier.sh from all sources")"
}

ensure_shell_profile_alias() {
  local user_name user_home profile alias_line

  user_name="${SUDO_USER:-}"
  if [ -z "$user_name" ] || [ "$user_name" = "root" ]; then
    user_home="${HOME:-/root}"
  else
    user_home="$(eval "printf '%s' ~$user_name")"
  fi

  [ -d "$user_home" ] || return 0

  if [ -f "$user_home/.zshrc" ] || [ "${OS_NAME:-}" = "macos" ]; then
    profile="$user_home/.zshrc"
  else
    profile="$user_home/.bashrc"
  fi

  alias_line="alias et='sudo $BIN_DIR/et'"

  if [ "$(id -u)" -eq 0 ] && [ "$user_home" != "/root" ]; then
    touch "$profile"
    if ! grep -Fq "$alias_line" "$profile" 2>/dev/null; then
      printf '\n%s\n' "$alias_line" >> "$profile"
      if [ -n "$user_name" ]; then
        local user_group
        user_group="$(id -gn "$user_name" 2>/dev/null || true)"
        if [ -n "$user_group" ]; then
          chown "${user_name}:${user_group}" "$profile" 2>/dev/null || chown "$user_name" "$profile" 2>/dev/null || true
        else
          chown "$user_name" "$profile" 2>/dev/null || true
        fi
      fi
      log_ok "$(t "已写入用户快捷别名: ${profile}" "Added shell alias to: ${profile}")"
    fi
  fi
}

main() {
  init_lang
  need_root
  detect_os

  printf "\n${CYAN}╭─────────────────────────────────────────────────────────────────${NC}\n"
  printf "${CYAN}│${NC}  ${BOLD}${WHITE}EasyTier Manager Installer${NC} · %s\n" \
    "$(t "et 跨平台控制台安装向导" "et Cross-Platform Console Bootstrapper")"
  printf "${CYAN}╰─────────────────────────────────────────────────────────────────${NC}\n"

  log_info "$(t "当前系统环境" "Detected System"): ${CYAN}${OS_NAME} ($(uname -m 2>/dev/null || echo unknown))${NC}"

  mkdir -p "$INSTALL_DIR" "$BIN_DIR"

  if [ -n "${ET_LANG:-}" ]; then
    printf '%s\n' "$UI_LANG" > "$LANG_PREF_FILE" 2>/dev/null || true
  fi

  TMP_FILE="$(mktemp "${TMPDIR:-/tmp}/install-et.XXXXXX")"

  download_menu_script "$TMP_FILE"

  install -m 0755 "$TMP_FILE" "$SCRIPT_PATH"
  ln -sfn "$SCRIPT_PATH" "$BIN_DIR/et"
  ln -sfn "$SCRIPT_PATH" "$BIN_DIR/ET"

  ensure_shell_profile_alias

  log_ok "$(t "已安装主程序" "Installed Script"): ${WHITE}${SCRIPT_PATH}${NC}"
  log_ok "$(t "已创建快捷方式" "Created Shortcuts"): ${GREEN}${BIN_DIR}/et${NC}, ${GREEN}${BIN_DIR}/ET${NC}"

  if [ "${1:-}" = "--upgrade" ] || [ "${1:-}" = "--install-core" ]; then
    printf "\n"
    ET_LANG="$UI_LANG" ET_VERSION="${ET_VERSION:-}" bash "$SCRIPT_PATH" upgrade
    return 0
  fi

  printf "\n${CYAN}╭─────────────────────────────────────────────────────────────────${NC}\n"
  printf "${CYAN}│${NC}  ${GREEN}✓ %s${NC}\n" "$(t "安装完成！常用命令：" "Installation complete! Quick commands:")"
  printf "${CYAN}│${NC}    ${WHITE}sudo et${NC}            ${DIM}# %s${NC}\n" "$(t "打开可视化交互控制台（支持按 L 切换中/英文）" "Open interactive console (press L for 中文/EN)")"
  printf "${CYAN}│${NC}    ${WHITE}sudo et upgrade${NC}    ${DIM}# %s${NC}\n" "$(t "一键安装 / 升级至官方最新 EasyTier" "Install or upgrade official EasyTier core")"
  printf "${CYAN}│${NC}    ${WHITE}sudo et lang en${NC}    ${DIM}# %s${NC}\n" "$(t "切换为英文界面 (zh 切回中文)" "Switch UI to English (or 'zh' for Chinese)")"
  printf "${CYAN}╰─────────────────────────────────────────────────────────────────${NC}\n"
}

main "$@"
