#!/usr/bin/env bash
#
# Debian 系（Ubuntu、Debian 等）：用 apt
# 由 bootstrap.sh 引入，不要单独运行

# shellcheck source=lib/linux-common.sh
source "${ROOT_DIR}/lib/linux-common.sh"

pkg_installed() {
    [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null)" == *"install ok installed"* ]]
}

pkg_install() {
    $SUDO apt-get update -qq && $SUDO apt-get install -y "$@"
}

# 官方文档的装法：添加 GitHub CLI 的 apt 源再安装
install_gh_debian() {
    local out
    (type -p wget >/dev/null || ($SUDO apt-get update && $SUDO apt-get install -y wget)) \
        && $SUDO mkdir -p -m 755 /etc/apt/keyrings \
        && out="$(mktemp)" && wget -nv -O"$out" https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        && $SUDO tee /etc/apt/keyrings/githubcli-archive-keyring.gpg <"$out" >/dev/null \
        && $SUDO chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
        && $SUDO mkdir -p -m 755 /etc/apt/sources.list.d \
        && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null \
        && $SUDO apt-get update \
        && $SUDO apt-get install -y gh
}

platform_install_packages() {
    linux_install_packages "${ROOT_DIR}/packages/debian.txt"

    if command_exists gh; then
        log_info "已安装，跳过: gh"
        mark_skipped "gh"
    else
        install_with "gh" install_gh_debian
    fi

    linux_install_extras
}

platform_next_steps() {
    echo "  Tailscale 登录:  sudo tailscale up"
    echo "  新装 codex 或 jj 后找不到命令：重新登录一次 shell，让 ~/.local/bin 进入 PATH"
}
