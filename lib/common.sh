#!/usr/bin/env bash
#
# Helpers shared by all platforms: logging, dry-run, backups, writing config files, package lists
# Sourced by bootstrap.sh; do not run directly

# The variables below are used by bootstrap.sh and the platform files under lib/,
# which the linter cannot follow because they are sourced dynamically
# shellcheck disable=SC2034
DRY_RUN=false
# shellcheck disable=SC2034
AUTO_YES=false
BACKUP_DIR="${HOME}/.bootstrap-backups/$(date +%Y%m%d_%H%M%S)"

# Result tracking (plain strings rather than arrays, for macOS's bash 3.2)
INSTALLED=""
SKIPPED=""
FAILED=""

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
# shellcheck disable=SC2034
BOLD='\033[1m'
NC='\033[0m'

# Run privileged commands through sudo, or directly when already root
# shellcheck disable=SC2034
SUDO=""
# shellcheck disable=SC2034
if [[ "$(id -u)" -ne 0 ]]; then
    SUDO="sudo"
fi

log_info() { echo -e "${GREEN}[INFO]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }
log_dry() { echo -e "${YELLOW}[DRY-RUN]${NC} $*"; }

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

mark_installed() { INSTALLED="${INSTALLED} $1"; }
mark_skipped() { SKIPPED="${SKIPPED} $1"; }
mark_failed() { FAILED="${FAILED} $1"; }

# Read a package list, ignoring blank lines and lines starting with #
read_package_list() {
    grep -v -E '^[[:space:]]*(#|$)' "$1"
}

# Command name for a package, used to tell whether it is already installed;
# packages without a command return an empty string
cmd_for_pkg() {
    case "$1" in
        ripgrep) echo "rg" ;;
        vim-enhanced) echo "vim" ;;
        ShellCheck) echo "shellcheck" ;;
        gcc-c++) echo "g++" ;;
        build-essential|ca-certificates) echo "" ;;
        *) echo "$1" ;;
    esac
}

# Write a config file. If the target exists with different content, back it up to
# ~/.bootstrap-backups/<timestamp>/ first
install_config() {
    local src="$1" dest="$2" name
    name="$(basename "$dest")"

    if [[ ! -f "$src" ]]; then
        log_error "Config file not found: ${src}"
        mark_failed "$name"
        return 1
    fi

    if [[ -e "$dest" ]] && cmp -s "$src" "$dest"; then
        log_info "${dest} is already up to date, skipping"
        mark_skipped "$name"
        return 0
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ -e "$dest" || -L "$dest" ]]; then
            log_dry "Back up ${dest} -> ${BACKUP_DIR}/${name}"
        fi
        log_dry "Write ${dest} (from ${src})"
        return 0
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
        mkdir -p "$BACKUP_DIR"
        cp -pP "$dest" "${BACKUP_DIR}/${name}"
        log_info "Backed up ${dest} -> ${BACKUP_DIR}/${name}"
        # Older versions of this script symlinked it into the repo; remove the link and write a regular file
        [[ -L "$dest" ]] && rm -f "$dest"
    fi

    cp "$src" "$dest"
    log_info "Wrote ${dest}"
    mark_installed "$name"
}

# Install one tool with the given function and record the result; only print in dry-run mode.
# The function runs inside an if, where set -e is off, so it must check each step itself with && or || return
install_with() {
    local name="$1" fn="$2"
    if [[ "$DRY_RUN" == "true" ]]; then
        log_dry "Install ${name} (${fn})"
        return 0
    fi
    log_info "Installing: ${name}"
    if "$fn"; then
        mark_installed "$name"
    else
        log_error "Install failed: ${name}"
        mark_failed "$name"
    fi
}
