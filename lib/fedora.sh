#!/usr/bin/env bash
#
# Fedora: uses dnf
# Sourced by bootstrap.sh; do not run directly

# shellcheck source=lib/linux-common.sh
source "${ROOT_DIR}/lib/linux-common.sh"

pkg_installed() {
    rpm -q "$1" >/dev/null 2>&1
}

pkg_install() {
    $SUDO dnf install -y "$@"
}

# gh is in Fedora's own repos and is listed in packages/fedora.txt
platform_install_packages() {
    linux_install_packages "${ROOT_DIR}/packages/fedora.txt"
    linux_install_extras
}

platform_next_steps() {
    echo "  Tailscale login:  sudo tailscale up"
    echo "  If codex or jj is not found after install: log in to a new shell so ~/.local/bin is on PATH"
}
