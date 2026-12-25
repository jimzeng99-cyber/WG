#!/usr/bin/env bash

# ==============================================================================
# EasyTier Manager · Cross-Platform Official Mesh Installer & Bilingual Console
# Repository : https://github.com/jimzeng99-cyber/WG
# Upstream   : https://github.com/EasyTier/EasyTier (100% Official Releases)
# Platforms  : Debian / Ubuntu / CentOS / Rocky / Arch / Alpine / macOS / FreeBSD
# Shell      : Compatible with Bash 3.2+ (macOS native) & Linux Bash 4/5
# ==============================================================================

# --- Repository & Official Upstream Configuration ---
MANAGER_VERSION="2.1.0"
EASYTIER_REPO="EasyTier/EasyTier"
INSTALLER_REPO="jimzeng99-cyber/WG"
SELF_SCRIPT_RAW_URL="${SCRIPT_URL:-https://raw.githubusercontent.com/${INSTALLER_REPO}/main/easytier.sh}"

# Automatic fallback mirrors ONLY when direct GitHub connection fails/throttles.
# All archives are verified against official SHA256SUMS + ZIP test before install.
GITHUB_PROXIES=(
    "https://gh-proxy.com"
    "https://ghproxy.net"
    "https://mirror.ghproxy.com"
)

# --- ANSI Theme Palette ---
BOLD="\033[1m"
DIM="\033[2m"
GREEN="\033[1;32m"
RED="\033[1;31m"
YELLOW="\033[1;33m"
BLUE="\033[1;34m"
CYAN="\033[1;36m"
WHITE="\033[1;37m"
NC="\033[0m"

# --- Paths & State Files ---
INSTALL_DIR="/usr/local/bin"
SCRIPT_INSTALL_DIR="/usr/local/sbin"
PERMANENT_SCRIPT_PATH="${SCRIPT_INSTALL_DIR}/easytier.sh"
LANG_PREF_FILE="${SCRIPT_INSTALL_DIR}/.easytier_et_lang"
PROXY_PREF_FILE="${SCRIPT_INSTALL_DIR}/.easytier_et_proxy"
CONFIG_DIR="/etc/easytier"
CONFIG_FILE="${CONFIG_DIR}/easytier.toml"
CORE_BINARY_NAME="easytier-core"
CLI_BINARY_NAME="easytier-cli"
SHORTCUT_ET="${INSTALL_DIR}/et"
SHORTCUT_ET_UPPER="${INSTALL_DIR}/ET"

# --- Platform State (Initialized in init_platform) ---
OS_TYPE=""
SERVICE_FILE=""
SERVICE_LABEL="com.easytier.core"
SERVICE_NAME="easytier"
LOG_FILE="/var/log/easytier.log"
UI_LANG="zh"

GITHUB_API_LATEST="https://api.github.com/repos/${EASYTIER_REPO}/releases/latest"
GITHUB_WEB_LATEST="https://github.com/${EASYTIER_REPO}/releases/latest"

# ==============================================================================
# Bilingual & UI Presentation Helpers
# ==============================================================================

init_preferences() {
    local lang_val="${ET_LANG:-}"
    if [ -z "$lang_val" ] && [ -f "$LANG_PREF_FILE" ]; then
        IFS= read -r lang_val < "$LANG_PREF_FILE" 2>/dev/null || true
    fi
    case "$lang_val" in
        en|EN|en_*|EN_*) UI_LANG="en" ;;
        zh|ZH|zh_*|ZH_*) UI_LANG="zh" ;;
        *) UI_LANG="zh" ;;
    esac

    if [ -z "${GITHUB_PROXY:-}" ] && [ -f "$PROXY_PREF_FILE" ]; then
        local saved_proxy=""
        IFS= read -r saved_proxy < "$PROXY_PREF_FILE" 2>/dev/null || true
        if [ -n "$saved_proxy" ]; then
            GITHUB_PROXY="$saved_proxy"
        fi
    fi
}

save_lang() {
    local new_lang="$1"
    UI_LANG="$new_lang"
    mkdir -p "$SCRIPT_INSTALL_DIR" 2>/dev/null || true
    printf '%s\n' "$UI_LANG" > "$LANG_PREF_FILE" 2>/dev/null || true
}

toggle_lang() {
    if [ "$UI_LANG" = "zh" ]; then
        save_lang "en"
        msg_ok "Language switched to English."
    else
        save_lang "zh"
        msg_ok "界面语言已切换为中文。"
    fi
}

t() {
    if [ "$UI_LANG" = "en" ]; then
        printf '%s' "$2"
    else
        printf '%s' "$1"
    fi
}

hr_line() {
    printf "${DIM}──────────────────────────────────────────────────────────────────${NC}\n"
}

section_title() {
    local title="$1"
    printf "\n${CYAN}╭─────────────────────────────────────────────────────────────────${NC}\n"
    printf "${CYAN}│${NC}  ${BOLD}%s${NC}\n" "$title"
    printf "${CYAN}╰─────────────────────────────────────────────────────────────────${NC}\n"
}

msg_info() { printf "  ${BLUE}[INFO]${NC} %b\n" "$*"; }
msg_ok()   { printf "  ${GREEN}[ OK ]${NC} %b\n" "$*"; }
msg_warn() { printf "  ${YELLOW}[WARN]${NC} %b\n" "$*"; }
msg_err()  { printf "  ${RED}[ERR ]${NC} %b\n" "$*" >&2; }
msg_step() { printf "\n  ${CYAN}▸ %b${NC}\n" "$*"; }

# ==============================================================================
# System, Binary & Config Path Discovery
# ==============================================================================

cleanup_elevated_script() {
    if [ -n "${EASYTIER_ELEVATED_SCRIPT:-}" ] && [ -f "${EASYTIER_ELEVATED_SCRIPT}" ]; then
        rm -f "${EASYTIER_ELEVATED_SCRIPT}"
    fi
}

to_lower() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

resolve_path() {
    local target="$1"
    if command -v realpath >/dev/null 2>&1; then
        realpath "$target" 2>/dev/null && return 0
    fi
    if [ -L "$target" ]; then
        local link_target
        link_target=$(readlink "$target" 2>/dev/null || true)
        if [[ "$link_target" == /* ]]; then
            printf '%s\n' "$link_target"
            return 0
        elif [ -n "$link_target" ]; then
            (cd "$(dirname "$target")" && cd "$(dirname "$link_target")" && printf '%s/%s\n' "$(pwd -P)" "$(basename "$link_target")") && return 0
        fi
    fi
    (cd "$(dirname "$target")" 2>/dev/null && printf '%s/%s\n' "$(pwd -P)" "$(basename "$target")")
}

init_platform() {
    case "$(uname -s 2>/dev/null || true)" in
        Linux)
            if [ -f /etc/alpine-release ]; then
                OS_TYPE="alpine"
                SERVICE_FILE="/etc/init.d/${SERVICE_NAME}"
            else
                OS_TYPE="linux"
                SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"
            fi
            ;;
        Darwin)
            OS_TYPE="macos"
            if [ -f "/Library/LaunchDaemons/io.easytier.core.plist" ] && [ ! -f "/Library/LaunchDaemons/com.easytier.core.plist" ]; then
                SERVICE_LABEL="io.easytier.core"
            fi
            SERVICE_FILE="/Library/LaunchDaemons/${SERVICE_LABEL}.plist"
            ;;
        FreeBSD)
            OS_TYPE="freebsd"
            SERVICE_FILE="/usr/local/etc/rc.d/${SERVICE_NAME}"
            ;;
        *)
            msg_err "$(t "不支持的操作系统: $(uname -s)" "Unsupported operating system: $(uname -s)")"
            exit 1
            ;;
    esac

    # Seamlessly detect existing config file location (/etc/easytier/config.toml or easytier.toml or macOS /usr/local/etc/easytier/config.toml)
    if [ -f "${CONFIG_DIR}/config.toml" ] && [ ! -f "${CONFIG_DIR}/easytier.toml" ]; then
        CONFIG_FILE="${CONFIG_DIR}/config.toml"
    elif [ "$OS_TYPE" = "macos" ] && [ -f "/usr/local/etc/easytier/config.toml" ] && [ ! -f "${CONFIG_DIR}/easytier.toml" ]; then
        CONFIG_DIR="/usr/local/etc/easytier"
        CONFIG_FILE="${CONFIG_DIR}/config.toml"
    elif [ -f "$SERVICE_FILE" ] && grep -q '/etc/easytier/config.toml' "$SERVICE_FILE" 2>/dev/null; then
        CONFIG_FILE="/etc/easytier/config.toml"
    fi
}

ensure_root() {
    if [ "$(id -u)" -eq 0 ]; then
        trap cleanup_elevated_script EXIT
        return 0
    fi

    local script_path="$0"
    local resolved_script=""

    if [ -f "$script_path" ] && [ -r "$script_path" ]; then
        resolved_script=$(resolve_path "$script_path")
        msg_warn "$(t "检测到当前非 root 权限，正在通过 sudo 提权运行..." "Non-root session detected, elevating via sudo...")"
        exec sudo env ET_LANG="${ET_LANG:-}" GITHUB_PROXY="${GITHUB_PROXY:-}" EASYTIER_ORIGIN_SCRIPT="${resolved_script:-$script_path}" bash "${resolved_script:-$script_path}" "$@"
    fi

    if [ -r "$script_path" ]; then
        local temp_script
        temp_script=$(mktemp "${TMPDIR:-/tmp}/easytier.XXXXXX.sh") || exit 1
        cat "$script_path" > "$temp_script" || {
            msg_err "$(t "无法创建临时提权脚本。" "Failed to create temporary elevation script.")"
            rm -f "$temp_script"
            exit 1
        }
        chmod 700 "$temp_script"
        msg_warn "$(t "检测到当前非 root 权限，正在通过 sudo 重新运行..." "Non-root session detected, re-running via sudo...")"
        exec sudo env ET_LANG="${ET_LANG:-}" GITHUB_PROXY="${GITHUB_PROXY:-}" EASYTIER_ELEVATED_SCRIPT="$temp_script" bash "$temp_script" "$@"
    fi

    msg_err "$(t "此脚本必须以 root 或 sudo 权限运行。" "This script must be run as root or with sudo.")"
    msg_info "$(t "请使用" "Run with"): curl -fsSL ${SELF_SCRIPT_RAW_URL} | sudo bash"
    exit 1
}

check_dependencies() {
    local missing_deps=()
    local cmd
    for cmd in curl unzip; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing_deps+=("$cmd")
        elif [[ "$OS_TYPE" == "alpine" ]] && "$cmd" --help 2>&1 | grep -qi "BusyBox"; then
            missing_deps+=("$cmd")
        fi
    done

    if [ ${#missing_deps[@]} -gt 0 ]; then
        msg_warn "$(t "检测到缺失或需升级的基础依赖: ${missing_deps[*]}" "Missing or BusyBox dependencies detected: ${missing_deps[*]}")"
        if [[ "$OS_TYPE" == "linux" || "$OS_TYPE" == "alpine" ]]; then
            local choice="y"
            read -r -p "  $(t "是否自动安装依赖? [Y/n]: " "Install dependencies automatically? [Y/n]: ")" choice || true
            choice="${choice:-y}"
            if [[ "$choice" != "y" && "$choice" != "Y" ]]; then
                msg_err "$(t "操作已取消。" "Operation cancelled.")"
                exit 1
            fi
            if [[ "$OS_TYPE" == "linux" ]]; then
                if command -v apt-get >/dev/null 2>&1; then
                    apt-get update && apt-get install -y "${missing_deps[@]}" ca-certificates
                elif command -v dnf >/dev/null 2>&1; then
                    dnf install -y "${missing_deps[@]}" ca-certificates
                elif command -v yum >/dev/null 2>&1; then
                    yum install -y "${missing_deps[@]}" ca-certificates
                elif command -v pacman >/dev/null 2>&1; then
                    pacman -Sy --noconfirm "${missing_deps[@]}" ca-certificates
                else
                    msg_err "$(t "无法识别包管理器，请手动安装: ${missing_deps[*]}" "Unknown package manager. Please install manually: ${missing_deps[*]}")"
                    exit 1
                fi
            elif [[ "$OS_TYPE" == "alpine" ]]; then
                apk update && apk add --no-cache "${missing_deps[@]}" ca-certificates
            fi
        elif [[ "$OS_TYPE" == "macos" ]]; then
            msg_warn "$(t "请先使用 Homebrew 安装: brew install ${missing_deps[*]}" "Please install via Homebrew: brew install ${missing_deps[*]}")"
            exit 1
        elif [[ "$OS_TYPE" == "freebsd" ]]; then
            pkg install -y "${missing_deps[@]}" ca_root_nss
        fi

        for cmd in "${missing_deps[@]}"; do
            if ! command -v "$cmd" >/dev/null 2>&1; then
                msg_err "$(t "依赖 '$cmd' 安装失败，请手动安装后重试。" "Failed to install '$cmd'. Please install it manually.")"
                exit 1
            fi
        done
    fi
}

get_arch() {
    local machine
    machine="$(uname -m 2>/dev/null || true)"
    case "$machine" in
        x86_64|amd64)   echo "x86_64" ;;
        aarch64|arm64)  echo "aarch64" ;;
        armv7l|armv7)
            if [ -e /lib/ld-linux-armhf.so.3 ] || [ -e /usr/lib/arm-linux-gnueabihf ] || grep -qE "vfp|neon|eabihf" /proc/cpuinfo 2>/dev/null; then
                echo "armv7hf"
            else
                echo "armv7"
            fi
            ;;
        armv6l|armhf)   echo "armhf" ;;
        arm|armv5*)     echo "arm" ;;
        mips)           echo "mips" ;;
        mipsel|mipsle)  echo "mipsel" ;;
        riscv64)        echo "riscv64" ;;
        loongarch64)    echo "loongarch64" ;;
        ppc64le)        echo "ppc64le" ;;
        *)              return 1 ;;
    esac
}

get_os_asset_prefix() {
    local arch="$1"
    case "$OS_TYPE" in
        macos)   echo "easytier-macos-${arch}" ;;
        freebsd) echo "easytier-freebsd-13.2-${arch}" ;;
        *)       echo "easytier-linux-${arch}" ;;
    esac
}

find_core_bin() {
    if [ -x "${INSTALL_DIR}/${CORE_BINARY_NAME}" ]; then
        printf '%s' "${INSTALL_DIR}/${CORE_BINARY_NAME}"
        return 0
    elif [ -x "/opt/easytier/bin/${CORE_BINARY_NAME}" ]; then
        printf '%s' "/opt/easytier/bin/${CORE_BINARY_NAME}"
        return 0
    elif command -v "$CORE_BINARY_NAME" >/dev/null 2>&1; then
        command -v "$CORE_BINARY_NAME"
        return 0
    fi
    return 1
}

find_cli_bin() {
    if [ -x "${INSTALL_DIR}/${CLI_BINARY_NAME}" ]; then
        printf '%s' "${INSTALL_DIR}/${CLI_BINARY_NAME}"
        return 0
    elif [ -x "/opt/easytier/bin/${CLI_BINARY_NAME}" ]; then
        printf '%s' "/opt/easytier/bin/${CLI_BINARY_NAME}"
        return 0
    elif command -v "$CLI_BINARY_NAME" >/dev/null 2>&1; then
        command -v "$CLI_BINARY_NAME"
        return 0
    fi
    return 1
}

run_easytier_cli() {
    local cli_bin=""
    if ! cli_bin=$(find_cli_bin); then
        msg_err "$(t "未检测到 easytier-cli，请先运行 'sudo et upgrade' 安装核心程序。" "easytier-cli not found. Run 'sudo et upgrade' first.")"
        return 1
    fi

    # Automatically hoist easytier-cli top-level options (-v, --no-trunc, -o, -p) so `et peer -v` works naturally
    local global_opts=()
    local sub_args=()
    while [ "$#" -gt 0 ]; do
        case "$1" in
            -v|--verbose|--no-trunc)
                global_opts+=("$1")
                shift
                ;;
            -o|--output|-p|--rpc-portal)
                if [ "$#" -ge 2 ]; then
                    global_opts+=("$1" "$2")
                    shift 2
                else
                    sub_args+=("$1")
                    shift
                fi
                ;;
            *)
                sub_args+=("$1")
                shift
                ;;
        esac
    done

    "$cli_bin" ${global_opts[@]+"${global_opts[@]}"} ${sub_args[@]+"${sub_args[@]}"}
}

get_installed_version() {
    local core_bin=""
    if core_bin=$(find_core_bin); then
        local raw_ver
        raw_ver=$("$core_bin" --version 2>/dev/null | head -n 1 | awk '{print $2}')
        if [ -n "$raw_ver" ]; then
            printf '%s\n' "$raw_ver"
            return 0
        fi
    fi
    return 1
}

get_network_summary() {
    if [ ! -f "$CONFIG_FILE" ] || [ ! -r "$CONFIG_FILE" ]; then
        t "未配置" "Unconfigured"
        return 0
    fi
    local net_name ipv4_val dhcp_val
    net_name=$(sed -n 's/^[[:space:]]*network_name[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG_FILE" | head -n 1)
    ipv4_val=$(sed -n 's/^[[:space:]]*ipv4[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG_FILE" | head -n 1)
    dhcp_val=$(sed -n 's/^[[:space:]]*dhcp[[:space:]]*=[[:space:]]*\([a-zA-Z0-9]*\).*/\1/p' "$CONFIG_FILE" | head -n 1)

    if [ -z "$net_name" ] && [ -z "$ipv4_val" ]; then
        t "未配置" "Unconfigured"
        return 0
    fi

    local ip_label="$ipv4_val"
    if [ -z "$ip_label" ]; then
        if [ "$dhcp_val" = "true" ]; then
            ip_label="DHCP"
        else
            ip_label="$(t "仅转发/无IP" "Relay/No-IP")"
        fi
    fi

    if [ -n "$net_name" ]; then
        printf '%s (%s)' "$net_name" "$ip_label"
    else
        printf '%s' "$ip_label"
    fi
}

check_installed() {
    if ! find_core_bin >/dev/null 2>&1; then
        msg_warn "$(t "EasyTier 尚未安装，请先选择 [1] 安装核心程序。" "EasyTier is not installed yet. Please select [1] first.")"
        return 1
    fi
    return 0
}

compute_sha256() {
    local file="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$file" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$file" | awk '{print $1}'
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 "$file" | awk '{print $NF}'
    else
        return 1
    fi
}

fetch_latest_version() {
    local tag=""
    local effective_url=""

    # 1. Official GitHub 302 redirect (zero API rate-limit usage, no jq needed)
    effective_url=$(curl -fsSLI --connect-timeout 6 -m 12 -o /dev/null -w '%{url_effective}' "$GITHUB_WEB_LATEST" 2>/dev/null || true)
    if [[ "$effective_url" == *"/releases/tag/"* ]]; then
        tag="${effective_url##*/releases/tag/}"
        tag="${tag%%\?*}"
        tag="${tag%%/*}"
    fi
    if [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ ]]; then
        printf '%s\n' "$tag"
        return 0
    fi

    # 2. Official GitHub API fallback
    local api_resp=""
    api_resp=$(curl -fsSL --connect-timeout 6 -m 12 "$GITHUB_API_LATEST" 2>/dev/null || true)
    if [ -n "$api_resp" ]; then
        tag=$(printf '%s\n' "$api_resp" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
        if [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ ]]; then
            printf '%s\n' "$tag"
            return 0
        fi
    fi

    # 3. Mirror redirect probe fallback
    local proxy clean_proxy
    for proxy in "${GITHUB_PROXY:-}" "${GITHUB_PROXIES[@]}"; do
        clean_proxy="${proxy%/}"
        [ -z "$clean_proxy" ] && continue
        effective_url=$(curl -fsSLI --connect-timeout 6 -m 15 -o /dev/null -w '%{url_effective}' "${clean_proxy}/${GITHUB_WEB_LATEST}" 2>/dev/null || true)
        if [[ "$effective_url" == *"/releases/tag/"* ]]; then
            tag="${effective_url##*/releases/tag/}"
            tag="${tag%%\?*}"
            tag="${tag%%/*}"
            if [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ ]]; then
                printf '%s\n' "$tag"
                return 0
            fi
        fi
    done

    return 1
}

# ==============================================================================
# TOML Configuration & v2.7+ Compatibility Engine
# ==============================================================================

set_toml_value() {
    local key="$1"
    local val="$2"
    local file="$3"
    local section="${4:-}"
    local tmp_file
    tmp_file=$(mktemp) || return 1

    ET_KEY="$key" ET_VAL="$val" ET_SEC="$section" awk '
        BEGIN {
            key = ENVIRON["ET_KEY"]
            val = ENVIRON["ET_VAL"]
            target_sec = ENVIRON["ET_SEC"]
            cur_sec = ""
            replaced = 0
        }
        /^[[:space:]]*\[/ {
            if (replaced == 0 && target_sec != "" && cur_sec == target_sec) {
                print key " = " val
                replaced = 1
            }
            line = $0
            sub(/^[[:space:]]*\[+/, "", line)
            sub(/\]+[[:space:]]*$/, "", line)
            cur_sec = line
        }
        {
            if (replaced == 0 && $0 ~ "^[[:space:]]*#*[[:space:]]*" key "[[:space:]]*=") {
                if (target_sec == "" || cur_sec == target_sec) {
                    print key " = " val
                    replaced = 1
                    next
                }
            }
            print $0
        }
        END {
            if (replaced == 0) {
                if (target_sec == "") {
                    print key " = " val
                } else if (cur_sec == target_sec) {
                    print key " = " val
                } else {
                    print ""
                    print "[" target_sec "]"
                    print key " = " val
                }
            }
        }
    ' "$file" > "$tmp_file" && mv "$tmp_file" "$file"
}

set_flag_value() {
    set_toml_value "$1" "$2" "$3" "flags"
}

# Auto-migrate deprecated v2.6 keys & duplicate [::]:11010 listeners that cause v2.7.2 errors/warnings
migrate_legacy_config() {
    local file="$1"
    [ -f "$file" ] || return 0

    local need_migrate=0
    if grep -Eq '^[[:space:]]*(foreign_network_whitelist|enableKcp_Proxy|enableQuic_Proxy)[[:space:]]*=' "$file"; then
        need_migrate=1
    fi
    if grep -q '0\.0\.0\.0:11010' "$file" && grep -Eq '(tcp|udp)://\[::\]:11010' "$file"; then
        need_migrate=1
    fi

    if [ "$need_migrate" -eq 1 ]; then
        local backup_file="${file}.bak.$(date +%Y%m%d%H%M%S)"
        cp -p "$file" "$backup_file" 2>/dev/null || cp "$file" "$backup_file"
        local tmp_file
        tmp_file=$(mktemp) || return 1
        sed -E \
            -e 's/^([[:space:]]*)foreign_network_whitelist([[:space:]]*=)/\1relay_network_whitelist\2/' \
            -e 's/^([[:space:]]*)enableKcp_Proxy([[:space:]]*=)/\1enable_kcp_proxy\2/' \
            -e 's/^([[:space:]]*)enableQuic_Proxy([[:space:]]*=)/\1enable_quic_proxy\2/' \
            -e '/^[[:space:]]*"(tcp|udp):\/\/\[::\]:11010",?[[:space:]]*$/d' \
            -e 's/,[[:space:]]*"(tcp|udp):\/\/\[::\]:11010"//g' \
            -e 's/"(tcp|udp):\/\/\[::\]:11010",[[:space:]]*//g' \
            "$file" > "$tmp_file" && mv "$tmp_file" "$file"
        msg_ok "$(t "已自动升级旧版配置并清理重复监听项（备份: ${backup_file}）" "Migrated legacy config & deduplicated listeners (backup: ${backup_file})")"
    fi
}

validate_config_with_core() {
    local file="$1"
    [ -f "$file" ] || return 0
    local core_bin=""
    core_bin=$(find_core_bin) || return 0

    if "$core_bin" --help 2>&1 | grep -q -- "--check-config"; then
        local check_out=""
        if ! check_out=$("$core_bin" -c "$file" --check-config 2>&1); then
            msg_warn "$(t "配置文件预检未通过，详情如下:" "Configuration pre-check failed:")"
            printf '%s\n' "$check_out"
            return 1
        fi
    fi
    return 0
}

remove_section_blocks_from_config() {
    local header="$1"
    local tmp_file
    tmp_file=$(mktemp) || return 1
    ET_HDR="$header" awk '
        BEGIN { hdr = ENVIRON["ET_HDR"]; skip = 0 }
        $0 == hdr { skip = 1; next }
        /^[[:space:]]*\[/ && skip { skip = 0 }
        !skip { print }
    ' "$CONFIG_FILE" > "$tmp_file" && mv "$tmp_file" "$CONFIG_FILE"
}

remove_proxy_networks_from_config() {
    remove_section_blocks_from_config "[[proxy_network]]"
}

append_proxy_network_entry() {
    local spec="$1"
    local cidr="${spec%%->*}"
    local mapped_cidr=""

    if [[ "$spec" == *"->"* ]]; then
        mapped_cidr="${spec#*->}"
    fi

    [ -z "$cidr" ] && return 0

    {
        echo ""
        echo "[[proxy_network]]"
        echo "cidr = \"${cidr}\""
        if [ -n "$mapped_cidr" ]; then
            echo "mapped_cidr = \"${mapped_cidr}\""
        fi
    } >> "$CONFIG_FILE"
}

prompt_subnet_proxy_settings() {
    PROXY_NETWORK_SPECS=""
    PROXY_FORWARD_BY_SYSTEM="false"

    msg_step "$(t "子网代理配置（可选）" "Subnet Proxy Settings (Optional)")"
    printf "  ${DIM}%s${NC}\n" "$(t "示例: 192.168.1.0/24  |  多网段用空格/逗号分隔  |  映射: 192.168.1.0/24->10.1.1.0/24" "Example: 192.168.1.0/24  |  Multiple: space/comma  |  NAT map: 192.168.1.0/24->10.1.1.0/24")"
    local proxy_networks=""
    read -r -p "  $(t "代理子网 CIDR（直接回车跳过）: " "Subnet CIDRs (Enter to skip): ")" proxy_networks || true

    proxy_networks=$(printf '%s' "$proxy_networks" | sed 's/[[:space:]]*->[[:space:]]*/->/g')
    proxy_networks="${proxy_networks//,/ }"
    proxy_networks="${proxy_networks//，/ }"
    proxy_networks="${proxy_networks//;/ }"
    proxy_networks="${proxy_networks//；/ }"

    local spec
    for spec in $proxy_networks; do
        PROXY_NETWORK_SPECS="${PROXY_NETWORK_SPECS} ${spec}"
    done

    if [ -n "$PROXY_NETWORK_SPECS" ]; then
        local forward_choice="n"
        read -r -p "  $(t "启用系统内核转发并禁用内置 NAT? [y/N]: " "Forward via OS kernel & disable built-in NAT? [y/N]: ")" forward_choice || true
        if [[ "$forward_choice" == "y" || "$forward_choice" == "Y" ]]; then
            PROXY_FORWARD_BY_SYSTEM="true"
        fi
    fi
}

apply_subnet_proxy_settings() {
    remove_proxy_networks_from_config
    set_flag_value "proxy_forward_by_system" "$PROXY_FORWARD_BY_SYSTEM" "$CONFIG_FILE"

    local spec
    for spec in $PROXY_NETWORK_SPECS; do
        append_proxy_network_entry "$spec"
    done
}

# ==============================================================================
# Cross-Platform System Service Management
# ==============================================================================

get_active_core_bin_path() {
    if [ -L "${INSTALL_DIR}/${CORE_BINARY_NAME}" ]; then
        local target
        target=$(resolve_path "${INSTALL_DIR}/${CORE_BINARY_NAME}")
        if [ -x "$target" ]; then
            printf '%s' "$target"
            return 0
        fi
    fi
    printf '%s' "${INSTALL_DIR}/${CORE_BINARY_NAME}"
}

create_service_file() {
    local exec_core
    exec_core="$(get_active_core_bin_path)"

    if [[ "$OS_TYPE" == "macos" ]]; then
        touch "$LOG_FILE"
        chown root:wheel "$LOG_FILE" 2>/dev/null || true
        chmod 644 "$LOG_FILE"
    elif [[ "$OS_TYPE" == "alpine" || "$OS_TYPE" == "freebsd" ]]; then
        touch "$LOG_FILE"
        chown root:wheel "$LOG_FILE" 2>/dev/null || chown root:root "$LOG_FILE" 2>/dev/null || true
        chmod 644 "$LOG_FILE"
    fi

    if [[ "$OS_TYPE" == "linux" ]]; then
        cat > "${SERVICE_FILE}" << EOL
[Unit]
Description=EasyTier Mesh Network Service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
ExecStart=${exec_core} -c ${CONFIG_FILE}
Restart=always
RestartSec=5s
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOL
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        cat > "${SERVICE_FILE}" << EOL
#!/sbin/openrc-run
description="EasyTier Service with Supervisor"
supervisor=supervise-daemon
command="${exec_core}"
command_args="-c ${CONFIG_FILE}"
command_user="root"
pidfile="/var/run/${SERVICE_NAME}.pid"
output_log="${LOG_FILE}"
error_log="${LOG_FILE}"
depend() {
	need net
	after net
}
EOL
        chmod +x "${SERVICE_FILE}"
    elif [[ "$OS_TYPE" == "macos" ]]; then
        cat > "${SERVICE_FILE}" << EOL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${SERVICE_LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${exec_core}</string>
        <string>-c</string>
        <string>${CONFIG_FILE}</string>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key>
        <string>/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
        <key>HOME</key>
        <string>/var/root</string>
    </dict>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>${LOG_FILE}</string>
    <key>StandardErrorPath</key>
    <string>${LOG_FILE}</string>
</dict>
</plist>
EOL
        chown root:wheel "${SERVICE_FILE}" 2>/dev/null || true
        chmod 644 "${SERVICE_FILE}"
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        mkdir -p "$(dirname "${SERVICE_FILE}")"
        cat > "${SERVICE_FILE}" << EOL
#!/bin/sh
# PROVIDE: easytier
# REQUIRE: NETWORKING
# KEYWORD: shutdown
. /etc/rc.subr
name="${SERVICE_NAME}"
rcvar="${SERVICE_NAME}_enable"
pidfile="/var/run/\${name}.pid"
command="/usr/sbin/daemon"
command_args="-f -r -P \${pidfile} -o ${LOG_FILE} ${exec_core} -c ${CONFIG_FILE}"
load_rc_config \$name
run_rc_command "\$1"
EOL
        chmod +x "${SERVICE_FILE}"
    fi
    msg_ok "$(t "服务单元已同步: ${SERVICE_FILE}" "Service unit synced: ${SERVICE_FILE}")"
}

is_service_running() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl is-active --quiet "${SERVICE_NAME}" 2>/dev/null
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-service "${SERVICE_NAME}" status >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "macos" ]]; then
        launchctl list 2>/dev/null | grep -q "${SERVICE_LABEL}" && pgrep -x "${CORE_BINARY_NAME}" >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        service "${SERVICE_NAME}" status >/dev/null 2>&1
    else
        pgrep -x "${CORE_BINARY_NAME}" >/dev/null 2>&1
    fi
}

is_service_enabled() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl is-enabled --quiet "${SERVICE_NAME}" 2>/dev/null
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-update show default 2>/dev/null | grep -q "[[:space:]]${SERVICE_NAME}[[:space:]]"
    elif [[ "$OS_TYPE" == "macos" ]]; then
        [ -f "${SERVICE_FILE}" ]
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        sysrc -n "${SERVICE_NAME}_enable" 2>/dev/null | grep -qi 'yes'
    else
        return 1
    fi
}

reload_service_daemon() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl daemon-reload
    fi
}

start_service() {
    migrate_legacy_config "$CONFIG_FILE" || true
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl start "${SERVICE_NAME}"
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-service "${SERVICE_NAME}" start
    elif [[ "$OS_TYPE" == "macos" ]]; then
        launchctl bootstrap system "${SERVICE_FILE}" >/dev/null 2>&1 || launchctl load -w "${SERVICE_FILE}" >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        service "${SERVICE_NAME}" start
    fi
}

stop_service() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl stop "${SERVICE_NAME}"
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-service "${SERVICE_NAME}" stop
    elif [[ "$OS_TYPE" == "macos" ]]; then
        launchctl bootout system "${SERVICE_FILE}" >/dev/null 2>&1 || launchctl unload "${SERVICE_FILE}" >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        service "${SERVICE_NAME}" stop
    fi
}

restart_service() {
    migrate_legacy_config "$CONFIG_FILE" || true
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl restart "${SERVICE_NAME}"
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-service "${SERVICE_NAME}" restart
    elif [[ "$OS_TYPE" == "macos" ]]; then
        stop_service
        sleep 1
        start_service
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        service "${SERVICE_NAME}" restart
    fi
}

enable_service() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl enable "${SERVICE_NAME}" >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-update add "${SERVICE_NAME}" default >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "macos" ]]; then
        start_service
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        sysrc "${SERVICE_NAME}_enable=YES" >/dev/null 2>&1 || true
    fi
    msg_ok "$(t "已开启开机自启。" "Auto-start on boot enabled.")"
}

disable_service() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl disable "${SERVICE_NAME}" >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-update del "${SERVICE_NAME}" default >/dev/null 2>&1
    elif [[ "$OS_TYPE" == "macos" ]]; then
        stop_service
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        sysrc "${SERVICE_NAME}_enable=NO" >/dev/null 2>&1 || true
    fi
    msg_warn "$(t "已关闭开机自启。" "Auto-start on boot disabled.")"
}

status_service() {
    if [[ "$OS_TYPE" == "linux" ]]; then
        systemctl status "${SERVICE_NAME}" --no-pager -l
    elif [[ "$OS_TYPE" == "alpine" ]]; then
        rc-service "${SERVICE_NAME}" status
    elif [[ "$OS_TYPE" == "macos" ]]; then
        if is_service_running; then
            msg_ok "$(t "EasyTier 服务 (${SERVICE_LABEL}) 正在运行" "EasyTier service (${SERVICE_LABEL}) is running")"
            ps aux | grep "[${CORE_BINARY_NAME:0:1}]${CORE_BINARY_NAME:1}" || true
        else
            msg_warn "$(t "EasyTier 服务 (${SERVICE_LABEL}) 当前已停止" "EasyTier service (${SERVICE_LABEL}) is stopped")"
        fi
    elif [[ "$OS_TYPE" == "freebsd" ]]; then
        service "${SERVICE_NAME}" status
    fi
}

log_service() {
    local mode="${1:--f}"
    if [ "$mode" = "-f" ]; then
        msg_info "$(t "按 Ctrl+C 退出实时日志..." "Press Ctrl+C to stop following logs...")"
        if [[ "$OS_TYPE" == "linux" ]]; then
            journalctl -u "${SERVICE_NAME}" -n 60 -f --no-pager
        elif [ -f "${LOG_FILE}" ]; then
            msg_info "$(t "日志文件" "Log file"): ${LOG_FILE}"
            tail -n 60 -f "${LOG_FILE}"
        elif [ -d "/var/log/easytier" ]; then
            tail -n 60 -f /var/log/easytier/*.log
        else
            msg_warn "$(t "日志文件尚不存在: ${LOG_FILE}" "Log file does not exist yet: ${LOG_FILE}")"
        fi
    else
        if [[ "$OS_TYPE" == "linux" ]]; then
            journalctl -u "${SERVICE_NAME}" -n 60 --no-pager
        elif [ -f "${LOG_FILE}" ]; then
            tail -n 60 "${LOG_FILE}"
        elif [ -d "/var/log/easytier" ]; then
            tail -n 60 /var/log/easytier/*.log
        else
            msg_warn "$(t "日志文件尚不存在: ${LOG_FILE}" "Log file does not exist yet: ${LOG_FILE}")"
        fi
    fi
}

# ==============================================================================
# Multi-Channel Resilient Downloader (Official Direct + Mirror Fallback + SHA256)
# ==============================================================================

download_with_fallback() {
    local raw_url="$1"
    local output_file="$2"
    local validate_zip="${3:-false}"
    local expected_sha256="${4:-}"

    local candidates=()
    local custom_proxy="${GITHUB_PROXY:-}"
    custom_proxy="${custom_proxy%/}"

    if [ -n "$custom_proxy" ]; then
        candidates+=("${custom_proxy}/${raw_url}")
        candidates+=("${raw_url}")
    else
        candidates+=("${raw_url}")
    fi

    local proxy clean_proxy
    for proxy in "${GITHUB_PROXIES[@]}"; do
        clean_proxy="${proxy%/}"
        [ -z "$clean_proxy" ] && continue
        [ "$clean_proxy" = "$custom_proxy" ] && continue
        candidates+=("${clean_proxy}/${raw_url}")
    done

    local candidate_url label
    for candidate_url in "${candidates[@]}"; do
        if [ "$candidate_url" = "$raw_url" ]; then
            label="$(t "GitHub 官方源直连" "GitHub Official Direct")"
        else
            label="$(t "加速镜像" "Mirror") (${candidate_url%%/https://*})"
        fi

        msg_info "$(t "尝试通道" "Trying"): ${CYAN}${label}${NC}"
        rm -f "$output_file"

        if curl -fL --connect-timeout 10 --speed-limit 10240 --speed-time 20 --retry 1 --progress-bar -o "$output_file" "$candidate_url"; then
            if [ ! -s "$output_file" ]; then
                msg_warn "$(t "下载内容为空，切换下一通道..." "Empty response, trying next channel...")"
                continue
            fi

            if [ "$validate_zip" = "true" ]; then
                if ! unzip -tq "$output_file" >/dev/null 2>&1; then
                    msg_warn "$(t "ZIP 归档完整性测试未通过，切换下一通道..." "Invalid ZIP archive, trying next channel...")"
                    continue
                fi
            fi

            if [ -n "$expected_sha256" ]; then
                local actual_sha256=""
                if actual_sha256=$(compute_sha256 "$output_file"); then
                    local norm_actual norm_expected
                    norm_actual=$(to_lower "$actual_sha256")
                    norm_expected=$(to_lower "$expected_sha256")
                    if [ "$norm_actual" != "$norm_expected" ]; then
                        msg_warn "$(t "SHA256 签名不匹配，已拒绝该文件并切换下一通道..." "SHA256 mismatch, rejecting file and trying next channel...")"
                        continue
                    fi
                    msg_ok "$(t "官方 SHA256 签名校验一致 (${actual_sha256:0:16}...)" "Official SHA256 verified (${actual_sha256:0:16}...)")"
                fi
            fi

            msg_ok "${label} $(t "下载完成" "download succeeded")"
            return 0
        else
            msg_warn "${label} $(t "连接超时或不可达，自动切换下一通道..." "unreachable or timed out, switching channel...")"
        fi
    done

    rm -f "$output_file"
    return 1
}

fetch_expected_sha256() {
    local version="$1"
    local filename="$2"
    local sha_url="https://github.com/${EASYTIER_REPO}/releases/download/${version}/SHA256SUMS"
    local content=""

    content=$(curl -fsSL --connect-timeout 5 -m 10 "$sha_url" 2>/dev/null || true)
    if [ -z "$content" ]; then
        local proxy clean_proxy
        for proxy in "${GITHUB_PROXY:-}" "${GITHUB_PROXIES[@]}"; do
            clean_proxy="${proxy%/}"
            [ -z "$clean_proxy" ] && continue
            content=$(curl -fsSL --connect-timeout 5 -m 10 "${clean_proxy}/${sha_url}" 2>/dev/null || true)
            [ -n "$content" ] && break
        done
    fi

    if [ -n "$content" ]; then
        printf '%s\n' "$content" | awk -v fn="$filename" '$2 == fn || $2 == ("*" fn) { print $1; exit }'
    fi
}

# ==============================================================================
# Permanent Shortcut Management (et / ET)
# ==============================================================================

create_shortcut() {
    local source_script="${EASYTIER_ORIGIN_SCRIPT:-}"
    if [ -z "$source_script" ] || [ ! -f "$source_script" ]; then
        if [ -f "$0" ]; then
            source_script="$0"
        fi
    fi

    mkdir -p "$SCRIPT_INSTALL_DIR" "$INSTALL_DIR"

    if [ -n "$source_script" ] && [ -f "$source_script" ]; then
        local resolved_src
        resolved_src=$(resolve_path "$source_script")
        if [ "$resolved_src" != "$PERMANENT_SCRIPT_PATH" ]; then
            install -m 0755 "$source_script" "$PERMANENT_SCRIPT_PATH"
        else
            chmod 0755 "$PERMANENT_SCRIPT_PATH"
        fi
    elif [ ! -f "$PERMANENT_SCRIPT_PATH" ]; then
        local tmp_self
        tmp_self=$(mktemp "${TMPDIR:-/tmp}/easytier-shortcut.XXXXXX.sh") || return 0
        if download_with_fallback "$SELF_SCRIPT_RAW_URL" "$tmp_self" "false" "" >/dev/null 2>&1; then
            sed -i.bak 's/\r$//' "$tmp_self" 2>/dev/null || sed -i 's/\r$//' "$tmp_self"
            rm -f "${tmp_self}.bak"
            local first_line=""
            IFS= read -r first_line < "$tmp_self" || true
            if [[ "$first_line" == '#!'* ]]; then
                install -m 0755 "$tmp_self" "$PERMANENT_SCRIPT_PATH"
            fi
        fi
        rm -f "$tmp_self"
        [ -f "$PERMANENT_SCRIPT_PATH" ] || return 0
    fi

    ln -sfn "$PERMANENT_SCRIPT_PATH" "$SHORTCUT_ET"
    ln -sfn "$PERMANENT_SCRIPT_PATH" "$SHORTCUT_ET_UPPER"
    msg_ok "$(t "全局快捷指令已就绪: et / ET -> ${PERMANENT_SCRIPT_PATH}" "Global shortcuts ready: et / ET -> ${PERMANENT_SCRIPT_PATH}")"
}

remove_shortcut() {
    rm -f "$SHORTCUT_ET" "$SHORTCUT_ET_UPPER" "$PERMANENT_SCRIPT_PATH" "${SCRIPT_INSTALL_DIR}/easytier-manager.sh" "$LANG_PREF_FILE" "$PROXY_PREF_FILE" 2>/dev/null || true
}

# ==============================================================================
# Core Workflows
# ==============================================================================

install_easytier() {
    section_title "$(t "安装 / 更新 EasyTier 官方核心" "Install / Upgrade Official EasyTier Core")"

    local arch
    if ! arch=$(get_arch); then
        msg_err "$(t "当前硬件架构 ($(uname -m)) 暂不受支持。" "Unsupported CPU architecture: $(uname -m)")"
        return 1
    fi

    local current_ver=""
    current_ver=$(get_installed_version || true)
    if [ -n "$current_ver" ]; then
        msg_info "$(t "当前已装版本" "Installed Version"): ${CYAN}${current_ver}${NC}"
    else
        msg_info "$(t "当前已装版本" "Installed Version"): ${YELLOW}$(t "未安装" "Not Installed")${NC}"
    fi

    msg_step "$(t "步骤 1/3 · 查询 EasyTier 官方最新正式版" "Step 1/3 · Checking latest official EasyTier release")"
    local latest_version=""
    latest_version=$(fetch_latest_version || true)

    local target_version="${ET_VERSION:-}"
    if [ -z "$target_version" ]; then
        local input_ver=""
        if [ -n "$latest_version" ]; then
            msg_ok "$(t "官方最新正式版" "Latest Official Release"): ${GREEN}${latest_version}${NC}"
            read -r -p "  $(t "输入目标版本号 [回车默认 ${latest_version}]: " "Target version [Enter for ${latest_version}]: ")" input_ver || true
            target_version="${input_ver:-$latest_version}"
        else
            msg_warn "$(t "自动查询版本受阻，可手动输入目标版本号。" "Could not auto-detect latest tag; enter version manually.")"
            read -r -p "  $(t "输入目标版本号 [回车默认 v2.7.2]: " "Target version [Enter for v2.7.2]: ")" input_ver || true
            target_version="${input_ver:-v2.7.2}"
        fi
    fi

    if [[ "$target_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]]; then
        target_version="v${target_version}"
    fi

    local asset_prefix
    asset_prefix=$(get_os_asset_prefix "$arch")
    local actual_filename="${asset_prefix}-${target_version}.zip"
    local download_url="https://github.com/${EASYTIER_REPO}/releases/download/${target_version}/${actual_filename}"

    msg_info "$(t "目标构建包" "Release Asset"): ${CYAN}${actual_filename}${NC} (${OS_TYPE}/${arch})"

    msg_step "$(t "步骤 2/3 · 拉取官方 SHA256SUMS 并下载安装包" "Step 2/3 · Fetching SHA256SUMS & downloading package")"
    local expected_sha256=""
    expected_sha256=$(fetch_expected_sha256 "$target_version" "$actual_filename" || true)

    local work_dir
    work_dir=$(mktemp -d "${TMPDIR:-/tmp}/easytier-install.XXXXXX") || {
        msg_err "$(t "无法创建临时目录。" "Failed to create temporary working directory.")"
        return 1
    }
    local temp_zip="${work_dir}/${actual_filename}"

    if ! download_with_fallback "$download_url" "$temp_zip" "true" "$expected_sha256"; then
        msg_err "$(t "所有下载通道均失败，请检查网络或确认版本号 (${target_version}) 是否存在。" "All download channels failed. Check network or verify tag (${target_version}).")"
        rm -rf "$work_dir"
        return 1
    fi

    msg_step "$(t "步骤 3/3 · 解压并原子替换核心二进制" "Step 3/3 · Extracting & installing binaries")"
    local extract_dir="${work_dir}/extracted"
    mkdir -p "$extract_dir"
    if ! unzip -oq "$temp_zip" -d "$extract_dir"; then
        msg_err "$(t "解压安装包失败!" "Failed to extract ZIP archive!")"
        rm -rf "$work_dir"
        return 1
    fi

    local extracted_core extracted_cli
    extracted_core=$(find "$extract_dir" -type f -name "$CORE_BINARY_NAME" | head -n 1)
    extracted_cli=$(find "$extract_dir" -type f -name "$CLI_BINARY_NAME" | head -n 1)

    if [ -z "$extracted_core" ] || [ -z "$extracted_cli" ]; then
        msg_err "$(t "压缩包内未找到 ${CORE_BINARY_NAME} 或 ${CLI_BINARY_NAME}。" "Binaries not found inside archive.")"
        rm -rf "$work_dir"
        return 1
    fi

    mkdir -p "$INSTALL_DIR"
    # If /opt/easytier/bin exists from an earlier install, update it too so symlinks or direct paths stay in sync
    if [ -d "/opt/easytier/bin" ]; then
        install -m 0755 "$extracted_core" "/opt/easytier/bin/${CORE_BINARY_NAME}"
        install -m 0755 "$extracted_cli" "/opt/easytier/bin/${CLI_BINARY_NAME}"
        ln -sfn "/opt/easytier/bin/${CORE_BINARY_NAME}" "${INSTALL_DIR}/${CORE_BINARY_NAME}"
        ln -sfn "/opt/easytier/bin/${CLI_BINARY_NAME}" "${INSTALL_DIR}/${CLI_BINARY_NAME}"
    else
        rm -f "${INSTALL_DIR}/${CORE_BINARY_NAME}" "${INSTALL_DIR}/${CLI_BINARY_NAME}"
        install -m 0755 "$extracted_core" "${INSTALL_DIR}/${CORE_BINARY_NAME}"
        install -m 0755 "$extracted_cli" "${INSTALL_DIR}/${CLI_BINARY_NAME}"
    fi

    if [[ "$OS_TYPE" == "macos" ]] && command -v xattr >/dev/null 2>&1; then
        xattr -dr com.apple.quarantine "${INSTALL_DIR}/${CORE_BINARY_NAME}" "${INSTALL_DIR}/${CLI_BINARY_NAME}" 2>/dev/null || true
    fi

    rm -rf "$work_dir"

    local new_ver=""
    new_ver=$(get_installed_version || echo "$target_version")
    echo ""
    msg_ok "${BOLD}EasyTier ${new_ver} $(t "安装 / 升级成功！" "installed / upgraded successfully!")${NC}"

    create_shortcut

    if [ -f "$CONFIG_FILE" ]; then
        migrate_legacy_config "$CONFIG_FILE"
        validate_config_with_core "$CONFIG_FILE" || true
    fi

    if [ -f "$SERVICE_FILE" ]; then
        msg_info "$(t "检测到现有系统服务，正在同步服务单元并平滑重启..." "Existing service detected; refreshing unit & restarting...")"
        create_service_file
        reload_service_daemon
        restart_service
        sleep 1
        status_service
    fi
}

edit_config_interactive() {
    section_title "$(t "编辑组网配置文件" "Edit Configuration File") (${CONFIG_FILE})"
    mkdir -p "$CONFIG_DIR"
    if [ ! -f "$CONFIG_FILE" ]; then
        create_default_config || return 1
    fi

    local editor="${EDITOR:-}"
    if [ -z "$editor" ]; then
        if command -v nano >/dev/null 2>&1; then
            editor="nano"
        else
            editor="vi"
        fi
    fi

    "$editor" "$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE" 2>/dev/null || true
    migrate_legacy_config "$CONFIG_FILE" || true

    if validate_config_with_core "$CONFIG_FILE"; then
        msg_ok "$(t "配置文件语法与字段校验通过。" "Configuration syntax & schema validated.")"
        if is_service_running; then
            local restart_ans="y"
            read -r -p "  $(t "是否立即重启服务以应用修改? [Y/n]: " "Restart service now to apply changes? [Y/n]: ")" restart_ans || true
            restart_ans="${restart_ans:-y}"
            if [[ "$restart_ans" == "y" || "$restart_ans" == "Y" ]]; then
                restart_service
                msg_ok "$(t "服务已重启。" "Service restarted.")"
            fi
        fi
    fi
}

configure_mirror_proxy() {
    section_title "$(t "设置 GitHub 下载加速镜像" "Configure GitHub Download Mirror")"
    msg_info "$(t "当前优先镜像" "Preferred Mirror"): ${CYAN}${GITHUB_PROXY:-$(t "未指定（默认官方直连 + 自动故障回退）" "None (Official Direct + Auto Fallback)")}${NC}"
    printf "  ${DIM}%s${NC}\n" "$(t "示例: https://gh-proxy.com  |  输入 clear 恢复默认自动策略" "Example: https://gh-proxy.com  |  Type 'clear' for default auto mode")"

    local input_proxy=""
    read -r -p "  $(t "镜像地址前缀（直接回车保持不变）: " "Mirror URL prefix (Enter to keep current): ")" input_proxy || return 0
    if [ -z "$input_proxy" ]; then
        return 0
    elif [ "$input_proxy" = "clear" ] || [ "$input_proxy" = "none" ]; then
        GITHUB_PROXY=""
        rm -f "$PROXY_PREF_FILE" 2>/dev/null || true
        msg_ok "$(t "已恢复默认策略（GitHub 官方直连优先 + 自动镜像兜底）。" "Restored default mode (GitHub Direct first + Auto Fallback).")"
    else
        GITHUB_PROXY="${input_proxy%/}"
        mkdir -p "$SCRIPT_INSTALL_DIR" 2>/dev/null || true
        printf '%s\n' "$GITHUB_PROXY" > "$PROXY_PREF_FILE"
        msg_ok "$(t "已保存优先加速镜像: ${GITHUB_PROXY}" "Saved preferred mirror: ${GITHUB_PROXY}")"
    fi
}

update_self_script() {
    local reload_mode="${1:-}"
    section_title "$(t "更新 et 管理脚本自身" "Self-Update et Manager Script")"
    local tmp_script
    tmp_script=$(mktemp "${TMPDIR:-/tmp}/easytier-self.XXXXXX.sh") || return 1

    if ! download_with_fallback "$SELF_SCRIPT_RAW_URL" "$tmp_script" "false" ""; then
        msg_err "$(t "无法下载最新管理脚本。" "Failed to download latest manager script.")"
        rm -f "$tmp_script"
        return 1
    fi

    sed -i.bak 's/\r$//' "$tmp_script" 2>/dev/null || sed -i 's/\r$//' "$tmp_script"
    rm -f "${tmp_script}.bak"

    local first_line=""
    IFS= read -r first_line < "$tmp_script" || true
    if [[ "$first_line" != '#!'* ]] || ! bash -n "$tmp_script" 2>/dev/null; then
        msg_err "$(t "脚本语法校验未通过，已安全中止覆盖。" "Script validation failed; update aborted safely.")"
        rm -f "$tmp_script"
        return 1
    fi

    mkdir -p "$SCRIPT_INSTALL_DIR" "$INSTALL_DIR"
    install -m 0755 "$tmp_script" "$PERMANENT_SCRIPT_PATH"
    rm -f "$tmp_script"
    ln -sfn "$PERMANENT_SCRIPT_PATH" "$SHORTCUT_ET"
    ln -sfn "$PERMANENT_SCRIPT_PATH" "$SHORTCUT_ET_UPPER"

    if [ "$reload_mode" = "--reload-menu" ]; then
        msg_ok "$(t "et 管理脚本已更新至最新版，正在重新加载控制台..." "et script updated to latest version; reloading console...")"
        sleep 1
        exec bash "$PERMANENT_SCRIPT_PATH"
    else
        msg_ok "$(t "et 管理脚本已更新至最新版。" "et manager script updated to latest version.")"
    fi
}

create_default_config() {
    mkdir -p "$CONFIG_DIR"
    cat > "$CONFIG_FILE" << 'EOF'
ipv4 = ""
dhcp = false
listeners = [
    "udp://0.0.0.0:11010",
    "tcp://0.0.0.0:11010",
    "wg://0.0.0.0:11011",
    "ws://0.0.0.0:11011/",
    "wss://0.0.0.0:11012/",
]

[network_identity]
network_name = ""
network_secret = ""

[flags]
default_protocol = "udp"
dev_name = ""
enable_encryption = true
enable_ipv6 = true
mtu = 1380
latency_first = true
enable_exit_node = false
proxy_forward_by_system = false
no_tun = false
use_smoltcp = false
relay_network_whitelist = "*"
disable_p2p = false
relay_all_peer_rpc = false
disable_udp_hole_punching = false
enable_kcp_proxy = true
enable_quic_proxy = true
EOF
    if [ $? -eq 0 ]; then
        chmod 600 "$CONFIG_FILE" 2>/dev/null || true
        msg_ok "$(t "已生成标准配置文件: ${CONFIG_FILE}" "Generated configuration file: ${CONFIG_FILE}")"
        return 0
    else
        msg_err "$(t "创建配置文件失败!" "Failed to create configuration file!")"
        return 1
    fi
}

escape_toml_basic_string() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    printf '%s' "$s"
}

deploy_new_network() {
    check_installed || return 1
    section_title "$(t "部署新网络（创始服务端节点）" "Deploy New Mesh Network (Seed / Server Node)")"

    local network_name="" network_secret="" virtual_ip=""
    read -r -p "  $(t "网络名称 (network_name): " "Network Name (network_name): ")" network_name || return 1
    read -r -p "  $(t "网络密钥 (network_secret): " "Network Secret (network_secret): ")" network_secret || return 1
    read -r -p "  $(t "节点虚拟 IPv4（如 10.126.126.1，回车启用 DHCP）: " "Virtual IPv4 (e.g. 10.126.126.1, Enter for DHCP): ")" virtual_ip || true
    prompt_subnet_proxy_settings

    create_default_config || return 1

    local esc_name esc_secret esc_ip
    esc_name=$(escape_toml_basic_string "$network_name")
    esc_secret=$(escape_toml_basic_string "$network_secret")
    esc_ip=$(escape_toml_basic_string "$virtual_ip")

    set_toml_value "network_name" "\"${esc_name}\"" "$CONFIG_FILE" "network_identity"
    set_toml_value "network_secret" "\"${esc_secret}\"" "$CONFIG_FILE" "network_identity"

    if [ -z "$virtual_ip" ]; then
        msg_info "$(t "未指定静态 IP，已启用 DHCP 自动分配。" "No static IP specified; DHCP enabled.")"
        set_toml_value "dhcp" "true" "$CONFIG_FILE"
        set_toml_value "ipv4" "\"\"" "$CONFIG_FILE"
    else
        msg_ok "$(t "静态虚拟 IPv4 已设为: ${virtual_ip}" "Static virtual IPv4 set to: ${virtual_ip}")"
        set_toml_value "dhcp" "false" "$CONFIG_FILE"
        set_toml_value "ipv4" "\"${esc_ip}\"" "$CONFIG_FILE"
    fi

    apply_subnet_proxy_settings
    validate_config_with_core "$CONFIG_FILE" || return 1

    create_service_file
    reload_service_daemon

    msg_info "$(t "正在设置开机自启并启动服务..." "Enabling auto-start and launching service...")"
    enable_service
    restart_service
    msg_ok "${BOLD}$(t "新网络部署完成，服务已启动！" "New network deployed and service started!")${NC}"

    sleep 2
    status_service
}

join_existing_network() {
    check_installed || return 1
    section_title "$(t "加入现有 EasyTier 组网网络" "Join Existing EasyTier Mesh Network")"

    local network_name="" network_secret="" virtual_ip="" peer_addresses=""
    read -r -p "  $(t "网络名称 (network_name): " "Network Name (network_name): ")" network_name || return 1
    read -r -p "  $(t "网络密钥 (network_secret): " "Network Secret (network_secret): ")" network_secret || return 1
    read -r -p "  $(t "本机虚拟 IPv4（留空回车启用 DHCP）: " "Node Virtual IPv4 (Enter for DHCP): ")" virtual_ip || true
    printf "  ${DIM}%s${NC}\n" "$(t "支持多个对端地址（空格或逗号分隔），留空默认使用官方公共节点 tcp://public.easytier.top:11010" "Multiple peers supported (space/comma separated); Enter for official public node tcp://public.easytier.top:11010")"
    read -r -p "  $(t "对端节点地址 (peer URI): " "Peer URI(s): ")" peer_addresses || true
    prompt_subnet_proxy_settings

    if [ -z "$peer_addresses" ]; then
        peer_addresses="tcp://public.easytier.top:11010"
        msg_info "$(t "使用默认公共对端节点: ${peer_addresses}" "Using default public peer: ${peer_addresses}")"
    fi

    create_default_config || return 1

    local esc_name esc_secret esc_ip
    esc_name=$(escape_toml_basic_string "$network_name")
    esc_secret=$(escape_toml_basic_string "$network_secret")
    esc_ip=$(escape_toml_basic_string "$virtual_ip")

    set_toml_value "network_name" "\"${esc_name}\"" "$CONFIG_FILE" "network_identity"
    set_toml_value "network_secret" "\"${esc_secret}\"" "$CONFIG_FILE" "network_identity"

    if [ -z "$virtual_ip" ]; then
        msg_info "$(t "未指定静态 IP，已启用 DHCP 自动分配。" "No static IP specified; DHCP enabled.")"
        set_toml_value "dhcp" "true" "$CONFIG_FILE"
        set_toml_value "ipv4" "\"\"" "$CONFIG_FILE"
    else
        msg_ok "$(t "静态虚拟 IPv4 已设为: ${virtual_ip}" "Static virtual IPv4 set to: ${virtual_ip}")"
        set_toml_value "dhcp" "false" "$CONFIG_FILE"
        set_toml_value "ipv4" "\"${esc_ip}\"" "$CONFIG_FILE"
    fi

    peer_addresses="${peer_addresses//,/ }"
    peer_addresses="${peer_addresses//，/ }"
    peer_addresses="${peer_addresses//;/ }"
    peer_addresses="${peer_addresses//；/ }"

    local peer_uri esc_peer
    for peer_uri in $peer_addresses; do
        [ -z "$peer_uri" ] && continue
        esc_peer=$(escape_toml_basic_string "$peer_uri")
        {
            echo ""
            echo "[[peer]]"
            echo "uri = \"${esc_peer}\""
        } >> "$CONFIG_FILE"
    done

    apply_subnet_proxy_settings
    validate_config_with_core "$CONFIG_FILE" || return 1

    create_service_file
    reload_service_daemon

    msg_info "$(t "正在设置开机自启并启动服务..." "Enabling auto-start and launching service...")"
    enable_service
    restart_service
    msg_ok "${BOLD}$(t "已加入组网网络，服务正在运行！" "Joined mesh network and service is running!")${NC}"

    sleep 2
    status_service
}

configure_subnet_proxy() {
    check_installed || return 1
    section_title "$(t "配置子网代理与网段映射" "Configure Subnet Proxy & CIDR Mapping")"

    if [ ! -f "$CONFIG_FILE" ]; then
        msg_warn "$(t "配置文件不存在，请先选择 [2] 或 [3] 初始化网络。" "Config file missing. Please run [2] or [3] first.")"
        return 1
    fi

    migrate_legacy_config "$CONFIG_FILE"
    prompt_subnet_proxy_settings
    apply_subnet_proxy_settings
    validate_config_with_core "$CONFIG_FILE" || return 1

    msg_ok "$(t "子网代理配置已保存。" "Subnet proxy settings saved.")"
    if [ -n "$PROXY_NETWORK_SPECS" ]; then
        msg_info "$(t "当前生效代理网段:" "Active proxy subnets:")"
        local spec
        for spec in $PROXY_NETWORK_SPECS; do
            printf "    • %s\n" "$spec"
        done
    else
        msg_info "$(t "已清空全部子网代理条目。" "Cleared all subnet proxy entries.")"
    fi

    local restart_choice="y"
    read -r -p "  $(t "是否立即重启服务使配置生效? [Y/n]: " "Restart EasyTier service now to apply? [Y/n]: ")" restart_choice || true
    restart_choice="${restart_choice:-y}"
    if [[ "$restart_choice" == "y" || "$restart_choice" == "Y" ]]; then
        restart_service
        msg_ok "$(t "服务已重启。" "Service restarted.")"
    fi
}

manage_service() {
    check_installed || return 1
    section_title "$(t "EasyTier 服务控制中心" "EasyTier Service Control")"

    printf "    ${CYAN}[1]${NC} %s\n" "$(t "启动服务 (Start)" "Start Service")"
    printf "    ${CYAN}[2]${NC} %s\n" "$(t "停止服务 (Stop)" "Stop Service")"
    printf "    ${CYAN}[3]${NC} %s\n" "$(t "重启服务 (Restart)" "Restart Service")"
    printf "    ${CYAN}[4]${NC} %s\n" "$(t "查看运行状态 (Status)" "Service Status")"
    printf "    ${CYAN}[5]${NC} %s\n" "$(t "开启开机自启 (Enable)" "Enable Auto-Start on Boot")"
    printf "    ${CYAN}[6]${NC} %s\n" "$(t "关闭开机自启 (Disable)" "Disable Auto-Start on Boot")"
    printf "    ${CYAN}[7]${NC} %s\n" "$(t "实时跟踪日志 (Logs)" "Follow Live Logs")"
    printf "    ${DIM}[0]${NC} %s\n" "$(t "返回主菜单 (Back)" "Back to Main Menu")"
    hr_line

    local sub_choice=""
    read -r -p "  $(t "请选择操作 [0-7]: " "Select action [0-7]: ")" sub_choice || return 0
    echo ""
    case "$sub_choice" in
        1) start_service && msg_ok "$(t "服务已启动。" "Service started.")" ;;
        2) stop_service && msg_ok "$(t "服务已停止。" "Service stopped.")" ;;
        3) restart_service && msg_ok "$(t "服务已重启。" "Service restarted.")" ;;
        4) status_service ;;
        5) enable_service ;;
        6) disable_service ;;
        7) log_service ;;
        0|"") return 0 ;;
        *) msg_err "$(t "无效选项。" "Invalid selection.")" ;;
    esac
}

uninstall_easytier() {
    local skip_confirm="${1:-}"
    section_title "$(t "卸载 EasyTier" "Uninstall EasyTier")"

    if [ "$skip_confirm" != "--yes" ] && [ "$skip_confirm" != "-y" ]; then
        local confirm="n"
        read -r -p "  $(t "警告：将停止服务并删除核心程序与配置文件，确认卸载? [y/N]: " "WARNING: Stop service and delete binaries & config? [y/N]: ")" confirm || return 0
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            msg_info "$(t "已取消卸载。" "Uninstall cancelled.")"
            return 0
        fi
    fi

    msg_info "$(t "正在停止并移除系统服务..." "Stopping and disabling service...")"
    stop_service >/dev/null 2>&1 || true
    disable_service >/dev/null 2>&1 || true

    rm -f "${SERVICE_FILE}" "/Library/LaunchDaemons/io.easytier.core.plist" "${INSTALL_DIR}/${CORE_BINARY_NAME}" "${INSTALL_DIR}/${CLI_BINARY_NAME}"
    rm -rf "${CONFIG_DIR}" "/opt/easytier" "/var/log/easytier"

    if [ "$skip_confirm" = "--yes" ] || [ "$skip_confirm" = "-y" ]; then
        remove_shortcut
    else
        local rm_et="n"
        read -r -p "  $(t "是否同时移除 et / ET 管理命令? [y/N]: " "Also remove et / ET shortcut & manager script? [y/N]: ")" rm_et || true
        if [[ "$rm_et" == "y" || "$rm_et" == "Y" ]]; then
            remove_shortcut
        fi
    fi

    reload_service_daemon
    if [[ "$OS_TYPE" == "macos" || "$OS_TYPE" == "alpine" || "$OS_TYPE" == "freebsd" ]]; then
        rm -f "$LOG_FILE"
    fi
    msg_ok "$(t "EasyTier 卸载完成。" "EasyTier uninstalled cleanly.")"
}

# ==============================================================================
# Dashboard Header & Interactive Console
# ==============================================================================

render_dashboard() {
    local ver_raw ver_badge svc_badge boot_badge net_summary lang_badge
    if ver_raw=$(get_installed_version); then
        ver_badge="${GREEN}${ver_raw}${NC}"
    else
        ver_badge="${YELLOW}$(t "未安装" "Not Installed")${NC}"
    fi

    if is_service_running; then
        svc_badge="${GREEN}● $(t "运行中" "Running")${NC}"
    else
        svc_badge="${YELLOW}○ $(t "未运行" "Stopped")${NC}"
    fi

    if is_service_enabled; then
        boot_badge="${GREEN}$(t "已开启" "Enabled")${NC}"
    else
        boot_badge="${DIM}$(t "未开启" "Disabled")${NC}"
    fi

    net_summary=$(get_network_summary)
    if [ "$UI_LANG" = "en" ]; then
        lang_badge="EN ⇄ 中文 [L]"
    else
        lang_badge="中文 ⇄ EN [L]"
    fi

    printf "${CYAN}╭─────────────────────────────────────────────────────────────────${NC}\n"
    printf "${CYAN}│${NC}  ${BOLD}${WHITE}EasyTier Manager${NC} ${DIM}v%s${NC} · %s   ${CYAN}[%s]${NC}\n" \
        "$MANAGER_VERSION" "$(t "官方核心组网控制台" "Official P2P Mesh Console")" "$lang_badge"
    printf "${CYAN}├─────────────────────────────────────────────────────────────────${NC}\n"
    printf "${CYAN}│${NC}  %s : ${CYAN}%s${NC}    %s : %b\n" \
        "$(t "系统平台" "Platform")" "${OS_TYPE} ($(uname -m))" \
        "$(t "核心版本" "Core Ver")" "$ver_badge"
    printf "${CYAN}│${NC}  %s : %b    %s : %b\n" \
        "$(t "服务状态" "Service ")" "$svc_badge" \
        "$(t "开机自启" "AutoBoot")" "$boot_badge"
    printf "${CYAN}│${NC}  %s : ${WHITE}%s${NC}    ${DIM}(%s)${NC}\n" \
        "$(t "当前组网" "Network ")" "$net_summary" "$CONFIG_FILE"
    printf "${CYAN}╰─────────────────────────────────────────────────────────────────${NC}\n"
}

print_cli_help() {
    cat << EOF
EasyTier Manager (et v${MANAGER_VERSION}) — https://github.com/${INSTALLER_REPO}

$(t "控制台与服务命令" "Console & Service Commands"):
  et / et menu             $(t "打开中英双语交互式控制台" "Open bilingual interactive console")
  et upgrade [--version X] $(t "安装或升级至官方最新 EasyTier" "Install or upgrade official EasyTier core")
  et status                $(t "查看系统服务运行状态" "Show EasyTier service status")
  et start | stop | restart $(t "启动 / 停止 / 平滑重启服务" "Start / stop / restart service")
  et enable | disable      $(t "开启 / 关闭开机自启" "Enable / disable boot auto-start")
  et log [-f]              $(t "查看最近日志（加 -f 实时跟踪）" "Show recent logs (-f to follow live)")
  et config [show|edit|path|check] $(t "查看 / 编辑 / 校验配置文件" "View / edit / validate config file")
  et self-update           $(t "在线更新 et 管理脚本自身" "Update et manager script itself")
  et lang <zh|en>          $(t "切换并保存界面语言 (中文 / English)" "Switch and save UI language (zh / en)")
  et version               $(t "查看管理器与核心版本" "Show manager and core versions")

$(t "组网实时查询命令 (直通 easytier-cli，支持附加参数如 -v / -o json)" "Mesh Inspection Commands (forwarded to easytier-cli)"):
  et peer                  $(t "查看对端节点连接列表" "Show connected mesh peers")
  et node                  $(t "查看本机节点运行信息与虚拟 IP" "Inspect local node status & virtual IP")
  et route                 $(t "查看虚拟网路由表" "Show virtual mesh route table")
  et stun                  $(t "执行 NAT 类型与 STUN 探测" "Run NAT / STUN test")
  et stats                 $(t "查看流量与运行统计指标" "Show traffic & runtime statistics")
  et vpn-portal | dns | acl | port-forward | connector | peer-center
  et cli <args...>         $(t "透传任意 easytier-cli 原生子命令" "Pass arbitrary args to easytier-cli")

Environment Variables / 环境变量:
  ET_VERSION=v2.7.2        $(t "指定安装目标版本" "Pin target EasyTier release tag")
  ET_LANG=zh|en            $(t "指定界面语言" "Override UI language")
  GITHUB_PROXY=https://... $(t "自定义优先 GitHub 下载镜像前缀" "Custom GitHub mirror prefix")
EOF
}

main() {
    init_preferences
    init_platform

    local subcmd="${1:-}"

    # Read-only & direct easytier-cli pass-through commands (instant, no root or curl check needed)
    case "$subcmd" in
        -h|--help|help)
            print_cli_help
            exit 0
            ;;
        -v|--version|version)
            printf "easytier-manager : v%s\n" "$MANAGER_VERSION"
            printf "easytier-core    : %s\n" "$(get_installed_version || t "未安装" "not installed")"
            exit 0
            ;;
        peer|peers)
            shift
            run_easytier_cli peer "$@"
            exit $?
            ;;
        route|routes)
            shift
            run_easytier_cli route "$@"
            exit $?
            ;;
        node|stun|stats|connector|mapped-listener|peer-center|vpn-portal|dns|acl|port-forward|whitelist|logger|credential)
            shift
            run_easytier_cli "$subcmd" "$@"
            exit $?
            ;;
        cli)
            shift
            run_easytier_cli "$@"
            exit $?
            ;;
    esac

    ensure_root "$@"

    if [ ! -t 0 ] && [ -e /dev/tty ]; then
        exec </dev/tty 2>/dev/null || true
    fi

    case "$subcmd" in
        ""|menu)
            check_dependencies
            ;;
        install|update|upgrade)
            shift
            while [ "$#" -gt 0 ]; do
                case "$1" in
                    --version|-v)
                        [ "$#" -ge 2 ] && ET_VERSION="$2" && shift 2 || shift
                        ;;
                    v[0-9]*|[0-9]*)
                        ET_VERSION="$1"
                        shift
                        ;;
                    *)
                        shift
                        ;;
                esac
            done
            check_dependencies
            install_easytier
            exit $?
            ;;
        status)
            status_service
            exit $?
            ;;
        start)
            start_service && msg_ok "$(t "服务已启动。" "Service started.")"
            exit $?
            ;;
        stop)
            stop_service && msg_ok "$(t "服务已停止。" "Service stopped.")"
            exit $?
            ;;
        restart)
            restart_service && msg_ok "$(t "服务已重启。" "Service restarted.")"
            exit $?
            ;;
        enable)
            enable_service
            exit $?
            ;;
        disable)
            disable_service
            exit $?
            ;;
        log|logs)
            shift
            if [ "${1:-}" = "-f" ] || [ "${1:-}" = "--follow" ]; then
                log_service "-f"
            else
                log_service "--recent"
            fi
            exit $?
            ;;
        config)
            case "${2:-show}" in
                path)
                    printf '%s\n' "$CONFIG_FILE"
                    ;;
                edit)
                    edit_config_interactive
                    ;;
                check)
                    if validate_config_with_core "$CONFIG_FILE"; then
                        msg_ok "$(t "配置文件校验通过: ${CONFIG_FILE}" "Configuration valid: ${CONFIG_FILE}")"
                    else
                        exit 1
                    fi
                    ;;
                show|*)
                    if [ -f "$CONFIG_FILE" ]; then
                        cat "$CONFIG_FILE"
                    else
                        msg_warn "$(t "配置文件不存在: ${CONFIG_FILE}" "Configuration file not found: ${CONFIG_FILE}")"
                        exit 1
                    fi
                    ;;
            esac
            exit 0
            ;;
        proxy)
            if [ -n "${2:-}" ]; then
                if [ "$2" = "clear" ] || [ "$2" = "--clear" ] || [ "$2" = "none" ]; then
                    GITHUB_PROXY=""
                    rm -f "$PROXY_PREF_FILE" 2>/dev/null || true
                    msg_ok "$(t "已清除镜像设置，恢复官方直连优先。" "Mirror cleared; restored GitHub Direct first.")"
                else
                    GITHUB_PROXY="${2%/}"
                    mkdir -p "$SCRIPT_INSTALL_DIR" 2>/dev/null || true
                    printf '%s\n' "$GITHUB_PROXY" > "$PROXY_PREF_FILE"
                    msg_ok "$(t "已设置优先镜像: ${GITHUB_PROXY}" "Preferred mirror set to: ${GITHUB_PROXY}")"
                fi
            else
                configure_mirror_proxy
            fi
            exit 0
            ;;
        self-update)
            check_dependencies
            update_self_script
            exit $?
            ;;
        uninstall|remove)
            shift
            uninstall_easytier "${1:-}"
            exit $?
            ;;
        lang)
            case "${2:-}" in
                en|EN) save_lang "en"; msg_ok "Language saved as English." ;;
                zh|ZH) save_lang "zh"; msg_ok "界面语言已保存为中文。" ;;
                *) toggle_lang ;;
            esac
            exit 0
            ;;
        *)
            msg_err "$(t "未知子命令: ${subcmd}（运行 'et help' 查看全部支持的命令）" "Unknown command: ${subcmd} (run 'et help' for usage)")"
            exit 1
            ;;
    esac

    while true; do
        clear 2>/dev/null || true
        render_dashboard

        printf "\n  ${BOLD}${BLUE}%s${NC}\n" "$(t "安装与组网" "Deployment & Mesh")"
        printf "    ${CYAN}[1]${NC}  %s\n" "$(t "安装 / 更新 EasyTier 官方核心 (v2.7.2+)" "Install / Upgrade Official EasyTier Core (v2.7.2+)")"
        printf "    ${CYAN}[2]${NC}  %s\n" "$(t "部署新网络（创始服务节点）" "Deploy New Mesh Network (Server / Seed Node)")"
        printf "    ${CYAN}[3]${NC}  %s\n" "$(t "加入现有 EasyTier 组网网络" "Join Existing EasyTier Mesh Network")"

        printf "\n  ${BOLD}${BLUE}%s${NC}\n" "$(t "配置与运维" "Configuration & Operations")"
        printf "    ${CYAN}[4]${NC}  %s\n" "$(t "配置子网代理与网段映射" "Configure Subnet Proxy & CIDR Mapping")"
        printf "    ${CYAN}[5]${NC}  %s\n" "$(t "服务控制与日志中心 (启动/停止/自启/日志)" "Service Control & Live Logs")"
        printf "    ${CYAN}[6]${NC}  %s\n" "$(t "查看 / 在线编辑配置文件" "View / Edit TOML Configuration")"
        printf "    ${CYAN}[7]${NC}  %s\n" "$(t "查看本机、对端节点与路由表" "Inspect Node, Mesh Peers & Route Table")"

        printf "\n  ${BOLD}${BLUE}%s${NC}\n" "$(t "系统与维护" "System & Maintenance")"
        printf "    ${CYAN}[8]${NC}  %s\n" "$(t "设置 GitHub 下载加速镜像" "Configure GitHub Download Mirror")"
        printf "    ${CYAN}[9]${NC}  %s\n" "$(t "在线更新 et 管理脚本自身" "Self-Update et Manager Script")"
        printf "    ${CYAN}[10]${NC} %s\n" "$(t "彻底卸载 EasyTier" "Uninstall EasyTier")"
        printf "    ${CYAN}[L]${NC}  %s\n" "$(t "Switch to English Interface (切换英文)" "切换为中文界面 (Switch to Chinese)")"
        printf "    ${DIM}[0]${NC}  %s\n" "$(t "退出控制台" "Exit Console")"
        hr_line

        local choice=""
        if ! read -r -p "  $(t "请输入选项 [0-10 / L]: " "Select option [0-10 / L]: ")" choice; then
            echo ""
            exit 0
        fi

        echo ""

        case "$choice" in
            1) install_easytier ;;
            2) deploy_new_network ;;
            3) join_existing_network ;;
            4) configure_subnet_proxy ;;
            5) manage_service ;;
            6)
                section_title "$(t "当前配置文件内容" "Current Configuration File") (${CONFIG_FILE})"
                if [ -f "$CONFIG_FILE" ]; then
                    cat "$CONFIG_FILE"
                else
                    msg_warn "$(t "配置文件尚不存在: ${CONFIG_FILE}" "Configuration file not found: ${CONFIG_FILE}")"
                fi
                echo ""
                local edit_ans="n"
                read -r -p "  $(t "是否调用编辑器修改此配置? [y/N]: " "Open in text editor to modify? [y/N]: ")" edit_ans || true
                if [[ "$edit_ans" == "y" || "$edit_ans" == "Y" ]]; then
                    edit_config_interactive
                fi
                ;;
            7)
                if check_installed; then
                    section_title "$(t "本机节点状态 (Node)" "Local Node Info")"
                    run_easytier_cli node 2>/dev/null || true
                    section_title "$(t "对端节点连接状态 (Peers)" "Mesh Peers")"
                    run_easytier_cli peer
                    section_title "$(t "虚拟网路由表 (Routes)" "Mesh Routes")"
                    run_easytier_cli route 2>/dev/null || true
                fi
                ;;
            8) configure_mirror_proxy ;;
            9) update_self_script --reload-menu ;;
            10) uninstall_easytier ;;
            l|L)
                toggle_lang
                continue
                ;;
            0|q|Q)
                exit 0
                ;;
            *)
                msg_err "$(t "无效输入，请输入 0-10 或 L。" "Invalid input. Please enter 0-10 or L.")"
                ;;
        esac
        printf "\n  ${DIM}%s${NC}" "$(t "按任意键返回主菜单..." "Press any key to return to main menu...")"
        read -n 1 -s -r || exit 0
    done
}

if [ "${EASYTIER_TEST_MODE:-0}" != "1" ]; then
    main "$@"
fi
