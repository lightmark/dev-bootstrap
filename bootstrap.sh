#!/usr/bin/env bash
#
# Dev environment bootstrap: install required tools and write ~/.tmux.conf and ~/.vimrc
#
# Usage: ./bootstrap.sh --role local|vps [options]
#
# This file only parses arguments, detects the platform and dispatches modules.
# Per-platform install logic lives in lib/ (macos.sh, debian.sh, fedora.sh);
# shared helpers are in common.sh and linux-common.sh.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIGS_DIR="${ROOT_DIR}/configs"

ALL_MODULES="packages,tmux,vim"
ALL_PLATFORMS="macos debian fedora"

ROLE=""
ONLY_MODULES=""
SKIP_MODULES=""
PLATFORM=""
# Used by lib/macos.sh
# shellcheck disable=SC2034
TAILSCALE_MODE=""

# shellcheck source=lib/common.sh
source "${ROOT_DIR}/lib/common.sh"

show_help() {
    cat <<'HELP'
Dev environment bootstrap

Usage:
    ./bootstrap.sh --role local|vps [options]

Options:
    --role local|vps         Required. local is your own computer, vps is a remote server
    --yes, -y                Skip confirmation prompts
    --dry-run                Show what would be done without changing anything
    --only MODULE[,...]      Run only the given modules
    --skip MODULE[,...]      Skip the given modules
    --tailscale MODE         Tailscale install method on macOS: cask | formula | skip
    --help, -h               Show this help

Modules:
    packages                 Install tools (Homebrew on macOS, apt on Debian family, dnf on Fedora)
    tmux                     Write ~/.tmux.conf
    vim                      Write ~/.vimrc

Environment:
    BOOTSTRAP_PLATFORM       Force the platform: macos | debian | fedora (mainly for make check)

Examples:
    ./bootstrap.sh --role local --dry-run
    ./bootstrap.sh --role vps --yes
    ./bootstrap.sh --role local --only tmux
    ./bootstrap.sh --role local --tailscale cask
HELP
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --role)
                [[ $# -ge 2 ]] || { log_error "--role needs a value"; exit 1; }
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
                [[ $# -ge 2 ]] || { log_error "--only needs a value"; exit 1; }
                ONLY_MODULES="$2"
                shift 2
                ;;
            --skip)
                [[ $# -ge 2 ]] || { log_error "--skip needs a value"; exit 1; }
                SKIP_MODULES="$2"
                shift 2
                ;;
            --tailscale)
                [[ $# -ge 2 ]] || { log_error "--tailscale needs a value"; exit 1; }
                # shellcheck disable=SC2034
                TAILSCALE_MODE="$2"
                shift 2
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done

    if [[ -z "$ROLE" ]]; then
        log_error "You must pass --role local or --role vps explicitly"
        exit 1
    fi
    if [[ "$ROLE" != "local" && "$ROLE" != "vps" ]]; then
        log_error "Invalid role: ${ROLE} (must be local or vps)"
        exit 1
    fi
}

# Check that every module name is in ALL_MODULES
validate_modules() {
    local list="$1" module
    local IFS=','
    for module in $list; do
        [[ -z "$module" ]] && continue
        case ",${ALL_MODULES}," in
            *",${module},"*) ;;
            *) log_error "Unknown module: ${module} (available: ${ALL_MODULES})"; exit 1 ;;
        esac
    done
}

# Work out which modules to run from --only and --skip, printed comma-separated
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

# Detect the platform: macos | debian | fedora | unsupported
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

    # Fedora matches ID=fedora only; derivatives such as Rocky and Alma lack packages
    # like ripgrep and mosh without extra repos, so they are not supported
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
    log_info "Installing tools (platform: ${PLATFORM})..."
    platform_install_packages
}

module_tmux() {
    log_info "Configuring tmux..."
    install_config "${CONFIGS_DIR}/.tmux.conf" "${HOME}/.tmux.conf"
}

module_vim() {
    log_info "Configuring vim..."
    install_config "${CONFIGS_DIR}/vimrc" "${HOME}/.vimrc"
}

print_next_steps() {
    local modules="$1"

    echo
    echo -e "${BOLD}Manual steps after install:${NC}"
    case ",${modules}," in
        *",packages,"*)
            echo "  GitHub login:     gh auth login"
            platform_next_steps
            echo "  Codex login:      run codex and follow the prompts"
            ;;
    esac
    case ",${modules}," in
        *",tmux,"*)
            echo "  A running tmux does not pick up the new config: press Ctrl-b r inside tmux to reload"
            ;;
    esac
    if [[ "$ROLE" == "local" ]]; then
        echo "  Ghostty:          add macos-option-as-alt = true to its config (see README)"
        echo "  Push terminfo to a VPS:  infocmp -x xterm-ghostty | ssh YOUR-SERVER -- tic -x -"
    fi
}

main() {
    parse_args "$@"
    validate_modules "$ONLY_MODULES"
    validate_modules "$SKIP_MODULES"

    local modules module reply
    modules="$(determine_modules)"

    echo -e "${BOLD}=== Dev environment bootstrap ===${NC}"
    log_info "role: ${ROLE}"
    log_info "modules: ${modules:-(none)}"
    [[ "$DRY_RUN" == "true" ]] && log_info "dry-run mode: nothing will be changed"

    if [[ -z "$modules" ]]; then
        log_warn "No modules to run"
        exit 0
    fi

    # Only the packages module depends on the platform
    case ",${modules}," in
        *",packages,"*)
            PLATFORM="$(detect_platform)"
            case " ${ALL_PLATFORMS} " in
                *" ${PLATFORM} "*) ;;
                *) log_error "Unsupported system (supported: macOS, Ubuntu/Debian, Fedora)"; exit 1 ;;
            esac
            log_info "platform: ${PLATFORM}"
            # shellcheck disable=SC1090
            source "${ROOT_DIR}/lib/${PLATFORM}.sh"
            ;;
    esac

    if [[ "$AUTO_YES" == "false" && "$DRY_RUN" == "false" ]]; then
        echo
        read -r -p "Continue? [y/N]: " -n 1 reply
        echo
        if [[ ! "$reply" =~ ^[Yy]$ ]]; then
            log_info "Cancelled"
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
    echo -e "${BOLD}=== Summary ===${NC}"
    [[ -n "$INSTALLED" ]] && log_info "Installed or written:${INSTALLED}"
    [[ -n "$SKIPPED" ]] && log_info "Skipped:${SKIPPED}"
    [[ -n "$FAILED" ]] && log_error "Failed:${FAILED}"
    if [[ -d "$BACKUP_DIR" ]]; then
        log_info "Backups are in: ${BACKUP_DIR}"
    fi

    print_next_steps "$modules"

    [[ -z "$FAILED" ]]
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
