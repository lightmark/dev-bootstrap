#!/usr/bin/env bash
#
# 开发环境 bootstrap：安装必需工具，并写入 ~/.tmux.conf 和 ~/.vimrc
#
# 用法: ./bootstrap.sh --role local|vps [选项]
#
# 结构：本文件只负责解析参数、识别平台、调度模块。
# 各平台的装法在 lib/ 下：macos.sh、debian.sh、fedora.sh，共用的在 common.sh 和 linux-common.sh。

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIGS_DIR="${ROOT_DIR}/configs"

ALL_MODULES="packages,tmux,vim"
ALL_PLATFORMS="macos debian fedora"

ROLE=""
ONLY_MODULES=""
SKIP_MODULES=""
PLATFORM=""
# 在 lib/macos.sh 使用
# shellcheck disable=SC2034
TAILSCALE_MODE=""

# shellcheck source=lib/common.sh
source "${ROOT_DIR}/lib/common.sh"

show_help() {
    cat <<'EOF'
开发环境 bootstrap

用法:
    ./bootstrap.sh --role local|vps [选项]

选项:
    --role local|vps         必填。local 是你自己的电脑，vps 是远程服务器
    --yes, -y                跳过确认提示
    --dry-run                只显示会做什么，不做任何改动
    --only MODULE[,...]      只运行指定模块
    --skip MODULE[,...]      跳过指定模块
    --tailscale MODE         macOS 上 Tailscale 的安装方式：cask | formula | skip
    --help, -h               显示本帮助

模块:
    packages                 安装工具（macOS 用 Homebrew，Debian 系用 apt，Fedora 用 dnf）
    tmux                     写入 ~/.tmux.conf
    vim                      写入 ~/.vimrc

环境变量:
    BOOTSTRAP_PLATFORM       强制指定平台 macos | debian | fedora（主要给 make check 用）

示例:
    ./bootstrap.sh --role local --dry-run
    ./bootstrap.sh --role vps --yes
    ./bootstrap.sh --role local --only tmux
    ./bootstrap.sh --role local --tailscale cask
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --role)
                [[ $# -ge 2 ]] || { log_error "--role 需要参数"; exit 1; }
                ROLE="$2"
                shift 2
                ;;
            --yes|-y)
                AUTO_YES=true
                shift
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --only)
                [[ $# -ge 2 ]] || { log_error "--only 需要参数"; exit 1; }
                ONLY_MODULES="$2"
                shift 2
                ;;
            --skip)
                [[ $# -ge 2 ]] || { log_error "--skip 需要参数"; exit 1; }
                SKIP_MODULES="$2"
                shift 2
                ;;
            --tailscale)
                [[ $# -ge 2 ]] || { log_error "--tailscale 需要参数"; exit 1; }
                # shellcheck disable=SC2034
                TAILSCALE_MODE="$2"
                shift 2
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                show_help
                exit 1
                ;;
        esac
    done

    if [[ -z "$ROLE" ]]; then
        log_error "必须显式指定 --role local 或 --role vps"
        exit 1
    fi
    if [[ "$ROLE" != "local" && "$ROLE" != "vps" ]]; then
        log_error "无效的 role: ${ROLE}（只能是 local 或 vps）"
        exit 1
    fi
}

# 校验模块名是否都在 ALL_MODULES 里
validate_modules() {
    local list="$1" module
    local IFS=','
    for module in $list; do
        [[ -z "$module" ]] && continue
        case ",${ALL_MODULES}," in
            *",${module},"*) ;;
            *) log_error "未知模块: ${module}（可用: ${ALL_MODULES}）"; exit 1 ;;
        esac
    done
}

# 按 --only 和 --skip 算出要运行的模块，用逗号分隔输出
determine_modules() {
    local modules="${ONLY_MODULES:-$ALL_MODULES}" module result=""
    local IFS=','
    for module in $modules; do
        [[ -z "$module" ]] && continue
        case ",${SKIP_MODULES}," in
            *",${module},"*) continue ;;
        esac
        result="${result:+${result},}${module}"
    done
    echo "$result"
}

# 识别平台：macos | debian | fedora | unsupported
detect_platform() {
    local id="" id_like=""

    if [[ -n "${BOOTSTRAP_PLATFORM:-}" ]]; then
        echo "$BOOTSTRAP_PLATFORM"
        return
    fi

    case "$(uname -s)" in
        Darwin) echo "macos"; return ;;
        Linux) ;;
        *) echo "unsupported"; return ;;
    esac

    if [[ -f /etc/os-release ]]; then
        # shellcheck disable=SC1091
        id="$(. /etc/os-release && echo "${ID:-}")"
        # shellcheck disable=SC1091
        id_like="$(. /etc/os-release && echo "${ID_LIKE:-}")"
    fi

    # Fedora 只认 ID=fedora；Rocky、Alma 这类衍生版缺少 ripgrep、mosh 等包，不在支持范围内
    case "$id" in
        fedora) echo "fedora"; return ;;
        ubuntu|debian) echo "debian"; return ;;
    esac
    case " ${id_like} " in
        *" debian "*|*" ubuntu "*) echo "debian" ;;
        *) echo "unsupported" ;;
    esac
}

module_packages() {
    log_info "安装工具（平台: ${PLATFORM}）..."
    platform_install_packages
}

module_tmux() {
    log_info "配置 tmux..."
    install_config "${CONFIGS_DIR}/.tmux.conf" "${HOME}/.tmux.conf"
}

module_vim() {
    log_info "配置 vim..."
    install_config "${CONFIGS_DIR}/vimrc" "${HOME}/.vimrc"
}

print_next_steps() {
    local modules="$1"

    echo
    echo -e "${BOLD}装完后需要你手动做的事：${NC}"
    case ",${modules}," in
        *",packages,"*)
            echo "  GitHub 登录:     gh auth login"
            platform_next_steps
            echo "  Codex 登录:      运行 codex，按提示登录"
            ;;
    esac
    case ",${modules}," in
        *",tmux,"*)
            echo "  已经运行的 tmux 不会自动应用新配置：在 tmux 里按 Ctrl-b r 重新加载"
            ;;
    esac
    if [[ "$ROLE" == "local" ]]; then
        echo "  Ghostty:         在配置文件里加一行 macos-option-as-alt = true（见 README）"
        echo "  推终端描述到 VPS: infocmp -x xterm-ghostty | ssh YOUR-SERVER -- tic -x -"
    fi
}

main() {
    parse_args "$@"
    validate_modules "$ONLY_MODULES"
    validate_modules "$SKIP_MODULES"

    local modules module reply
    modules="$(determine_modules)"

    echo -e "${BOLD}=== 开发环境 bootstrap ===${NC}"
    log_info "role: ${ROLE}"
    log_info "模块: ${modules:-（无）}"
    [[ "$DRY_RUN" == "true" ]] && log_info "dry-run 模式：不会做任何改动"

    if [[ -z "$modules" ]]; then
        log_warn "没有要运行的模块"
        exit 0
    fi

    # 只有 packages 模块依赖平台
    case ",${modules}," in
        *",packages,"*)
            PLATFORM="$(detect_platform)"
            case " ${ALL_PLATFORMS} " in
                *" ${PLATFORM} "*) ;;
                *) log_error "不支持的系统（支持: macOS、Ubuntu/Debian、Fedora）"; exit 1 ;;
            esac
            log_info "平台: ${PLATFORM}"
            # shellcheck disable=SC1090
            source "${ROOT_DIR}/lib/${PLATFORM}.sh"
            ;;
    esac

    if [[ "$AUTO_YES" == "false" && "$DRY_RUN" == "false" ]]; then
        echo
        read -r -p "继续？[y/N]: " -n 1 reply
        echo
        if [[ ! "$reply" =~ ^[Yy]$ ]]; then
            log_info "已取消"
            exit 0
        fi
    fi

    local IFS=','
    for module in $modules; do
        echo
        case "$module" in
            packages) module_packages || true ;;
            tmux) module_tmux || true ;;
            vim) module_vim || true ;;
        esac
    done
    unset IFS

    echo
    echo -e "${BOLD}=== 汇总 ===${NC}"
    [[ -n "$INSTALLED" ]] && log_info "已安装或写入:${INSTALLED}"
    [[ -n "$SKIPPED" ]] && log_info "已跳过:${SKIPPED}"
    [[ -n "$FAILED" ]] && log_error "失败:${FAILED}"
    if [[ -d "$BACKUP_DIR" ]]; then
        log_info "备份在: ${BACKUP_DIR}"
    fi

    print_next_steps "$modules"

    [[ -z "$FAILED" ]]
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
