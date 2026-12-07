#!/usr/bin/env bash
#
# 各平台共用的函数：日志、dry-run、备份、写配置文件、包清单读取
# 由 bootstrap.sh 引入，不要单独运行

# 下面的变量由 bootstrap.sh 和 lib/ 下的平台文件使用，shellcheck 看不到动态引入的文件
# shellcheck disable=SC2034
DRY_RUN=false
# shellcheck disable=SC2034
AUTO_YES=false
BACKUP_DIR="${HOME}/.bootstrap-backups/$(date +%Y%m%d_%H%M%S)"

# 结果记录（用字符串而不是数组，兼容 macOS 自带的 bash 3.2）
INSTALLED=""
SKIPPED=""
FAILED=""

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
# shellcheck disable=SC2034
BOLD='\033[1m'
NC='\033[0m'

# 以 sudo 运行；已经是 root 时直接运行
# shellcheck disable=SC2034
SUDO=""
# shellcheck disable=SC2034
if [[ "$(id -u)" -ne 0 ]]; then
    SUDO="sudo"
fi

log_info() { echo -e "${GREEN}[INFO]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }
log_dry() { echo -e "${YELLOW}[DRY-RUN]${NC} $*"; }

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

mark_installed() { INSTALLED="${INSTALLED} $1"; }
mark_skipped() { SKIPPED="${SKIPPED} $1"; }
mark_failed() { FAILED="${FAILED} $1"; }

# 读取包清单：忽略空行和 # 开头的注释
read_package_list() {
    grep -v -E '^[[:space:]]*(#|$)' "$1"
}

# 包名对应的命令名，用来判断“已经装过”；没有对应命令的包返回空
cmd_for_pkg() {
    case "$1" in
        ripgrep) echo "rg" ;;
        vim-enhanced) echo "vim" ;;
        ShellCheck) echo "shellcheck" ;;
        gcc-c++) echo "g++" ;;
        build-essential|ca-certificates) echo "" ;;
        *) echo "$1" ;;
    esac
}

# 写入配置文件前备份：目标已存在且内容不同时，复制到 ~/.bootstrap-backups/日期时间/
install_config() {
    local src="$1" dest="$2" name
    name="$(basename "$dest")"

    if [[ ! -f "$src" ]]; then
        log_error "找不到配置文件: ${src}"
        mark_failed "$name"
        return 1
    fi

    if [[ -e "$dest" ]] && cmp -s "$src" "$dest"; then
        log_info "${dest} 已是最新，跳过"
        mark_skipped "$name"
        return 0
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ -e "$dest" || -L "$dest" ]]; then
            log_dry "备份 ${dest} -> ${BACKUP_DIR}/${name}"
        fi
        log_dry "写入 ${dest}（来自 ${src}）"
        return 0
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
        mkdir -p "$BACKUP_DIR"
        cp -pP "$dest" "${BACKUP_DIR}/${name}"
        log_info "已备份 ${dest} -> ${BACKUP_DIR}/${name}"
        # 旧版 bootstrap 会把它做成指向仓库的软链接，先删掉再写普通文件
        [[ -L "$dest" ]] && rm -f "$dest"
    fi

    cp "$src" "$dest"
    log_info "已写入 ${dest}"
    mark_installed "$name"
}

# 用指定的函数安装一个工具，并记录结果；dry-run 时只打印
# 函数在 if 条件里运行，set -e 不生效，所以函数内部要自己用 && 或 || return 检查每一步
install_with() {
    local name="$1" fn="$2"
    if [[ "$DRY_RUN" == "true" ]]; then
        log_dry "安装 ${name}（${fn}）"
        return 0
    fi
    log_info "安装: ${name}"
    if "$fn"; then
        mark_installed "$name"
    else
        log_error "安装失败: ${name}"
        mark_failed "$name"
    fi
}
