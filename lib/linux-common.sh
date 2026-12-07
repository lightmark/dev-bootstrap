#!/usr/bin/env bash
#
# Linux 各发行版共用的安装逻辑
# 使用前，发行版文件（debian.sh、fedora.sh）必须先定义：
#   pkg_installed PKG     包是否已装
#   pkg_install PKG...    用系统包管理器安装
# 由 debian.sh、fedora.sh 引入，不要单独运行

# 按包清单安装缺少的包；$1 是清单文件
linux_install_packages() {
    local list="$1" pkg cmd to_install=""

    while IFS= read -r pkg; do
        cmd="$(cmd_for_pkg "$pkg")"
        if pkg_installed "$pkg" || { [[ -n "$cmd" ]] && command_exists "$cmd"; }; then
            log_info "已安装，跳过: ${pkg}"
            mark_skipped "$pkg"
        else
            to_install="${to_install} ${pkg}"
        fi
    done < <(read_package_list "$list")

    [[ -n "$to_install" ]] || return 0

    if [[ "$DRY_RUN" == "true" ]]; then
        log_dry "用系统包管理器安装:${to_install}"
        return 0
    fi

    log_info "安装:${to_install}"
    # shellcheck disable=SC2086
    if pkg_install $to_install; then
        for pkg in $to_install; do mark_installed "$pkg"; done
    else
        for pkg in $to_install; do mark_failed "$pkg"; done
    fi
}

# 官方文档的装法：Tailscale 官方安装脚本（支持 apt 和 dnf）
install_tailscale_linux() {
    curl -fsSL https://tailscale.com/install.sh | sh
}

# 官方文档的装法：Codex 官方安装脚本
# 该脚本在 ~/.local/bin 不在 PATH 里时会往 shell 启动文件写 PATH，
# 所以先把它放进本次运行的 PATH，让脚本跳过这一步
install_codex_linux() {
    mkdir -p "${HOME}/.local/bin" \
        && PATH="${HOME}/.local/bin:${PATH}" CODEX_NON_INTERACTIVE="$AUTO_YES" \
            bash -c 'curl -fsSL https://chatgpt.com/codex/install.sh | sh'
}

# 官方文档的装法：从 GitHub Releases 下载预编译的 musl 版本
# Fedora 的官方装法是第三方 COPR 源，这里统一用预编译包，不引入第三方源
install_jj_linux() {
    local arch tag url tmp bin rc

    case "$(uname -m)" in
        x86_64) arch="x86_64" ;;
        aarch64|arm64) arch="aarch64" ;;
        *) log_error "jj 不支持的架构: $(uname -m)"; return 1 ;;
    esac

    tag="$(curl -fsSL https://api.github.com/repos/jj-vcs/jj/releases/latest \
        | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -1)"
    [[ -n "$tag" ]] || { log_error "查不到 jj 的最新版本"; return 1; }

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

# 不在发行版默认源里、或官方推荐用自己装法的工具
linux_install_extras() {
    local tool fn
    for tool in tailscale codex jj; do
        if command_exists "$tool"; then
            log_info "已安装，跳过: ${tool}"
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
