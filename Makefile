.PHONY: check

# Check scripts and configs: shellcheck, a dry-run on every platform, and a load test of the tmux and vim configs
check:
	shellcheck -x bootstrap.sh lib/*.sh
	@for p in macos debian fedora; do \
		echo "dry-run: $$p"; \
		BOOTSTRAP_PLATFORM=$$p ./bootstrap.sh --role local --dry-run >/dev/null || exit 1; \
	done
	tmux -L bootstrap-check -f configs/.tmux.conf new-session -d && tmux -L bootstrap-check kill-server
	@h=$$(mktemp -d); HOME=$$h vim -u configs/vimrc -es -c qa!; rc=$$?; rm -rf $$h; exit $$rc
	@echo "all checks passed"
