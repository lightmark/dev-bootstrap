#!/usr/bin/env bash
#
# Install logic shared by all Linux distributions
# Before use, the distro file (debian.sh, fedora.sh) must define:
#   pkg_installed PKG     whether a package is installed
#   pkg_install PKG...    install packages with the system package manager
# Sourced by debian.sh and fedora.sh; do not run directly

# Install the packages from a package list that are missing; $1 is the list file
linux_install_packages() {
    local list="$1" pkg cmd to_install=""

    while IFS= read -r pkg; do
        cmd="$(cmd_for_pkg "$pkg")"
        if pkg_installed "$pkg" || { [[ -n "$cmd" ]] && command_exists "$cmd"; }; then
            log_info "Already installed, skipping: ${pkg}"
            mark_skipped "$pkg"
        else
            to_install="${to_install} ${pkg}"
        fi
    done < <(read_package_list "$list")

    [[ -n "$to_install" ]] || return 0

    if [[ "$DRY_RUN" == "true" ]]; then
        log_dry "Install with the system package manager:${to_install}"
        return 0
    fi

    log_info "Installing:${to_install}"
    # shellcheck disable=SC2086
    if pkg_install $to_install; then
        for pkg in $to_install; do mark_installed "$pkg"; done
    else
        for pkg in $to_install; do mark_failed "$pkg"; done
    fi
}

# Official install method: Tailscale's install script (supports apt and dnf)
install_tailscale_linux() {
    curl -fsSL https://tailscale.com/install.sh | sh
}

# Official install method: Codex's install script.
# By default the script writes PATH into a shell startup file when ~/.local/bin is not
# already on PATH, so we put it on PATH for this run only, which makes the script skip that step
install_codex_linux() {
    mkdir -p "${HOME}/.local/bin" \
        && PATH="${HOME}/.local/bin:${PATH}" CODEX_NON_INTERACTIVE="$AUTO_YES" \
            bash -c 'curl -fsSL https://chatgpt.com/codex/install.sh | sh'
}

# Official install method: download the prebuilt musl binary from GitHub Releases.
# On Fedora the documented method is a third-party COPR repo; we use the prebuilt
# binary everywhere instead to avoid adding a third-party repo
install_jj_linux() {
    local arch tag url tmp bin rc

    case "$(uname -m)" in
        x86_64) arch="x86_64" ;;
        aarch64|arm64) arch="aarch64" ;;
        *) log_error "Unsupported architecture for jj: $(uname -m)"; return 1 ;;
    esac

    tag="$(curl -fsSL https://api.github.com/repos/jj-vcs/jj/releases/latest \
        | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -1)"
    [[ -n "$tag" ]] || { log_error "Could not look up the latest jj release"; return 1; }

    url="https://github.com/jj-vcs/jj/releases/download/${tag}/jj-${tag}-${arch}-unknown-linux-musl.tar.gz"
    tmp="$(mktemp -d)"
    mkdir -p "${tmp}/dl" "${tmp}/out" \
        && curl -fsSL "$url" -o "${tmp}/dl/jj.tar.gz" \
        && tar -xzf "${tmp}/dl/jj.tar.gz" -C "${tmp}/out" \
        && bin="$(find "${tmp}/out" -type f -name jj | head -1)" \
        && [[ -n "$bin" ]] \
        && $SUDO install -m 0755 "$bin" /usr/local/bin/jj
    rc=$?
    rm -rf "$tmp"
    return "$rc"
}

# Tools that are not in the distro's default repos, or whose official method is their own installer
linux_install_extras() {
    local tool fn
    for tool in tailscale codex jj; do
        if command_exists "$tool"; then
            log_info "Already installed, skipping: ${tool}"
            mark_skipped "$tool"
            continue
        fi
        case "$tool" in
            tailscale) fn="install_tailscale_linux" ;;
            codex) fn="install_codex_linux" ;;
            jj) fn="install_jj_linux" ;;
        esac
        install_with "$tool" "$fn"
    done
}
