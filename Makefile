.PHONY: check

# 检查脚本和配置：shellcheck、三个平台的 dry-run、tmux 和 vim 配置能否加载
check:
	shellcheck -x bootstrap.sh lib/*.sh
	@for p in macos debian fedora; do \
		echo "dry-run: $$p"; \
		BOOTSTRAP_PLATFORM=$$p ./bootstrap.sh --role local --dry-run >/dev/null || exit 1; \
	done
	tmux -L bootstrap-check -f configs/.tmux.conf new-session -d && tmux -L bootstrap-check kill-server
	@h=$$(mktemp -d); HOME=$$h vim -u configs/vimrc -es -c qa!; rc=$$?; rm -rf $$h; exit $$rc
	@echo "全部检查通过"
