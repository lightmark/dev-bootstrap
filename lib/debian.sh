#!/usr/bin/env bash
#
# Debian family (Ubuntu, Debian, ...): uses apt
# Sourced by bootstrap.sh; do not run directly

# shellcheck source=lib/linux-common.sh
source "${ROOT_DIR}/lib/linux-common.sh"

pkg_installed() {
    [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null)" == *"install ok installed"* ]]
}

pkg_install() {
    $SUDO apt-get update -qq && $SUDO apt-get install -y "$@"
}

# Official install method: add the GitHub CLI apt repo, then install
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
        log_info "Already installed, skipping: gh"
        mark_skipped "gh"
    else
        install_with "gh" install_gh_debian
    fi

    linux_install_extras
}

platform_next_steps() {
    echo "  Tailscale login:  sudo tailscale up"
    echo "  If codex or jj is not found after install: log in to a new shell so ~/.local/bin is on PATH"
}
