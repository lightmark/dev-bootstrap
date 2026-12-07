#!/usr/bin/env bash
#
# macOS：用 Homebrew，包清单在 Brewfile
# 由 bootstrap.sh 引入，不要单独运行

# 判断 Brewfile 里的包是否已安装（按命令是否存在）
mac_pkg_installed() {
    local pkg="$1" cmd
    # macOS 自带的 vim 没有 osc52 包，所以要求 Homebrew 版的 vim
    if [[ "$pkg" == "vim" ]]; then
        [[ "$(command -v vim 2>/dev/null)" == "$(brew --prefix)/bin/vim" ]]
        return
    fi
    cmd="$(cmd_for_pkg "$pkg")"
    command_exists "$cmd"
}

install_tailscale_macos() {
    local choice="$TAILSCALE_MODE" reply

    if command_exists tailscale || [[ -d /Applications/Tailscale.app ]]; then
        log_info "已安装，跳过: tailscale"
        mark_skipped "tailscale"
        return 0
    fi

    if [[ -z "$choice" ]]; then
        if [[ "$DRY_RUN" == "true" || "$AUTO_YES" == "true" || ! -t 0 ]]; then
            log_warn "Tailscale 未安装，且没有指定安装方式，先跳过。用 --tailscale cask|formula|skip 指定"
            mark_skipped "tailscale(未选择)"
            return 0
        fi
        echo
        echo "Tailscale 有两种装法："
        echo "  c) cask    图形应用（菜单栏图标，登录最方便）"
        echo "  f) formula 命令行版（需要自己用 sudo 启动 tailscaled）"
        echo "  s) skip    先不装"
        read -r -p "请选择 [c/f/s]: " -n 1 reply
        echo
        case "$reply" in
            c|C) choice="cask" ;;
            f|F) choice="formula" ;;
            *) choice="skip" ;;
        esac
    fi

    case "$choice" in
        cask)
            if [[ "$DRY_RUN" == "true" ]]; then
                log_dry "brew install --cask tailscale-app"
            elif brew install --cask tailscale-app; then
                mark_installed "tailscale(cask)"
            else
                mark_failed "tailscale"
            fi
            ;;
        formula)
            if [[ "$DRY_RUN" == "true" ]]; then
                log_dry "brew install tailscale"
            elif brew install tailscale; then
                mark_installed "tailscale(formula)"
            else
                mark_failed "tailscale"
            fi
            ;;
        *)
            log_info "跳过 Tailscale"
            mark_skipped "tailscale(已选择跳过)"
            ;;
    esac
}

platform_install_packages() {
    local filtered line kind pkg to_install=""

    if ! command_exists brew; then
        log_error "未找到 Homebrew，请先按 https://brew.sh 安装后再运行"
        mark_failed "homebrew"
        return 1
    fi

    # 从 Brewfile 里挑出还没装的条目，写到临时文件再交给 brew bundle
    filtered="$(mktemp)"
    while IFS= read -r line; do
        if [[ "$line" =~ ^(brew|cask)[[:space:]]+\"([^\"]+)\" ]]; then
            kind="${BASH_REMATCH[1]}"
            pkg="${BASH_REMATCH[2]}"
            if mac_pkg_installed "$pkg"; then
                log_info "已安装，跳过: ${pkg}"
                mark_skipped "$pkg"
            else
                echo "${kind} \"${pkg}\"" >>"$filtered"
                to_install="${to_install} ${pkg}"
            fi
        fi
    done <"${ROOT_DIR}/Brewfile"

    if [[ -z "$to_install" ]]; then
        log_info "Brewfile 里的包都已安装"
    elif [[ "$DRY_RUN" == "true" ]]; then
        log_dry "brew bundle --no-upgrade，将安装:${to_install}"
    elif brew bundle --no-upgrade --file="$filtered"; then
        for pkg in $to_install; do mark_installed "$pkg"; done
    else
        for pkg in $to_install; do mark_failed "$pkg"; done
    fi
    rm -f "$filtered"

    install_tailscale_macos
}

platform_next_steps() {
    echo "  Tailscale 登录:  打开 Tailscale 应用并登录（formula 版: sudo brew services start tailscale && sudo tailscale up）"
}
