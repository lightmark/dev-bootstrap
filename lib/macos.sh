#!/usr/bin/env bash
#
# macOS: uses Homebrew; the package list is in Brewfile
# Sourced by bootstrap.sh; do not run directly

# Whether a Brewfile package is already installed (judged by whether its command exists)
mac_pkg_installed() {
    local pkg="$1" cmd
    # The vim bundled with macOS has no osc52 package, so only Homebrew's vim counts as installed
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
        log_info "Already installed, skipping: tailscale"
        mark_skipped "tailscale"
        return 0
    fi

    if [[ -z "$choice" ]]; then
        if [[ "$DRY_RUN" == "true" || "$AUTO_YES" == "true" || ! -t 0 ]]; then
            log_warn "Tailscale is not installed and no install method was given, skipping. Use --tailscale cask|formula|skip"
            mark_skipped "tailscale(not chosen)"
            return 0
        fi
        echo
        echo "Tailscale can be installed two ways:"
        echo "  c) cask    GUI app (menu bar icon, easiest to log in)"
        echo "  f) formula command-line version (you start tailscaled yourself with sudo)"
        echo "  s) skip    do not install for now"
        read -r -p "Choose [c/f/s]: " -n 1 reply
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
            log_info "Skipping Tailscale"
            mark_skipped "tailscale(skipped by choice)"
            ;;
    esac
}

platform_install_packages() {
    local filtered line kind pkg to_install=""

    if ! command_exists brew; then
        log_error "Homebrew not found. Install it from https://brew.sh and run again"
        mark_failed "homebrew"
        return 1
    fi

    # Pick the entries not yet installed out of the Brewfile into a temp file, then hand it to brew bundle
    filtered="$(mktemp)"
    while IFS= read -r line; do
        if [[ "$line" =~ ^(brew|cask)[[:space:]]+\"([^\"]+)\" ]]; then
            kind="${BASH_REMATCH[1]}"
            pkg="${BASH_REMATCH[2]}"
            if mac_pkg_installed "$pkg"; then
                log_info "Already installed, skipping: ${pkg}"
                mark_skipped "$pkg"
            else
                echo "${kind} \"${pkg}\"" >>"$filtered"
                to_install="${to_install} ${pkg}"
            fi
        fi
    done <"${ROOT_DIR}/Brewfile"

    if [[ -z "$to_install" ]]; then
        log_info "Everything in the Brewfile is already installed"
    elif [[ "$DRY_RUN" == "true" ]]; then
        log_dry "brew bundle --no-upgrade, will install:${to_install}"
    elif brew bundle --no-upgrade --file="$filtered"; then
        for pkg in $to_install; do mark_installed "$pkg"; done
    else
        for pkg in $to_install; do mark_failed "$pkg"; done
    fi
    rm -f "$filtered"

    install_tailscale_macos
}

platform_next_steps() {
    echo "  Tailscale login:  open the Tailscale app and sign in (formula: sudo brew services start tailscale && sudo tailscale up)"
}
