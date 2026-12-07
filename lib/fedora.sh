#!/usr/bin/env bash
#
# Fedora：用 dnf
# 由 bootstrap.sh 引入，不要单独运行

# shellcheck source=lib/linux-common.sh
source "${ROOT_DIR}/lib/linux-common.sh"

pkg_installed() {
    rpm -q "$1" >/dev/null 2>&1
}

pkg_install() {
    $SUDO dnf install -y "$@"
}

# gh 在 Fedora 的官方仓库里，已写在 packages/fedora.txt
platform_install_packages() {
    linux_install_packages "${ROOT_DIR}/packages/fedora.txt"
    linux_install_extras
}

platform_next_steps() {
    echo "  Tailscale 登录:  sudo tailscale up"
    echo "  新装 codex 或 jj 后找不到命令：重新登录一次 shell，让 ~/.local/bin 进入 PATH"
}
