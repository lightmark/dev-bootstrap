# dev-bootstrap

在新机器上安装必需工具，并写入 tmux 和 vim 配置。支持 macOS（Homebrew）、Ubuntu 和 Debian（apt）、Fedora（dnf）。除了 `~/.tmux.conf` 和 `~/.vimrc`，脚本不会修改任何配置文件，也不会碰 shell 启动文件。

## 用法

```bash
./bootstrap.sh --role local|vps [选项]
```

先用 `--dry-run` 看看会做什么：

```bash
./bootstrap.sh --role local --dry-run
./bootstrap.sh --role local            # 自己的电脑
./bootstrap.sh --role vps              # 服务器
```

## 参数

| 参数 | 说明 |
|---|---|
| `--role local\|vps` | 必填，不会自动探测。`local` 装完后会多提示 Ghostty 相关的手动步骤 |
| `--dry-run` | 只显示会做什么，不做任何改动 |
| `--yes`, `-y` | 跳过确认提示 |
| `--only MODULE[,...]` | 只运行指定模块 |
| `--skip MODULE[,...]` | 跳过指定模块 |
| `--tailscale cask\|formula\|skip` | 仅 macOS：Tailscale 的安装方式，见下 |

模块：`packages`（安装工具）、`tmux`（写 `~/.tmux.conf`）、`vim`（写 `~/.vimrc`）。

已安装的工具会跳过；写配置文件前，如果目标已存在且内容不同，会先备份到 `~/.bootstrap-backups/日期_时间/`。

## 装了什么

| 工具 | macOS | Ubuntu / Debian | Fedora |
|---|---|---|---|
| git、tmux、ripgrep、jq、mosh、shellcheck | Homebrew | apt | dnf |
| vim | Homebrew | apt | dnf（包名 `vim-enhanced`） |
| gh | Homebrew | GitHub 官方 apt 源 | dnf（Fedora 社区维护的包） |
| jj | Homebrew | GitHub Releases 预编译包，放到 `/usr/local/bin` | 同左 |
| Codex CLI | `brew install --cask codex` | 官方安装脚本 | 同左 |
| Tailscale | 没装时询问：图形应用、命令行或跳过 | 官方安装脚本 | 同左 |
| 编译工具、curl、ca-certificates | 不需要 | build-essential、curl、ca-certificates | gcc、gcc-c++、make、curl、ca-certificates |

说明：

- 判断“已安装”看命令是否存在。macOS 自带的 git、jq 因此会跳过。
- macOS 自带的 vim 没有 `osc52` 包，所以只有 Homebrew 的 vim 才算已安装。
- Tailscale 用 `--yes` 但没传 `--tailscale` 时会跳过并提示，不会替你选。
- Linux 上 Codex 的官方安装脚本默认会往 shell 启动文件写 PATH。脚本会让它跳过这一步，所以新装后 `~/.local/bin` 可能要重新登录才进入 PATH。
- Fedora 上 jj 的官方装法是第三方 COPR 源，这里统一用预编译包，不引入第三方源。
- Rocky、Alma 等 RHEL 衍生版、Arch 等其他系统不支持，脚本会明确报错。

## 仓库结构

```
bootstrap.sh              解析参数、识别平台、调度模块
lib/common.sh             各平台共用：日志、dry-run、备份、写配置
lib/linux-common.sh       Linux 共用：jj、Codex、Tailscale 的装法
lib/macos.sh              macOS（Homebrew）
lib/debian.sh             Ubuntu、Debian（apt）
lib/fedora.sh             Fedora（dnf）
Brewfile                  macOS 的包清单
packages/debian.txt       apt 包清单
packages/fedora.txt       dnf 包清单
configs/.tmux.conf        写入 ~/.tmux.conf
configs/vimrc             写入 ~/.vimrc
Makefile                  make check
```

## 如何加一个新工具

- **系统包管理器里有的**：在每个平台的清单里加一行，包名按各系统的叫法。
  - macOS：`Brewfile` 加一行 `brew "名字"`。
  - Ubuntu 和 Debian：`packages/debian.txt` 加一行。
  - Fedora：`packages/fedora.txt` 加一行。
  - 如果包名和命令名不同，在 `lib/common.sh` 的 `cmd_for_pkg` 里加一条对应，脚本才能判断“已安装”。
- **需要官方脚本或下载安装的**：在 `lib/linux-common.sh` 里加一个 `install_XXX_linux` 函数，再把工具名加进 `linux_install_extras` 的循环。macOS 上的特殊装法写在 `lib/macos.sh`。
- **新增一个发行版**：加 `lib/新发行版.sh`，定义 `pkg_installed`、`pkg_install`、`platform_install_packages`、`platform_next_steps`，在 `bootstrap.sh` 的 `ALL_PLATFORMS` 和 `detect_platform` 里登记，再加一份 `packages/新发行版.txt`。
- 改完运行 `make check`。

## 检查

```bash
make check
```

会依次运行：shellcheck、macOS 和 Debian 和 Fedora 三个平台的 dry-run（用环境变量 `BOOTSTRAP_PLATFORM` 强制指定平台）、tmux 配置能否加载、vim 配置能否加载。dry-run 只能检查流程，不会真正执行 apt 或 dnf，所以 Linux 的实际安装还需要在真机上验证。

## tmux 键位速查

前缀键是默认的 `Ctrl-b`。

| 键 | 作用 |
|---|---|
| `Alt-h/j/k/l` | 免前缀切到左/下/上/右的格 |
| `前缀 \|` / `前缀 -` | 左右 / 上下分格，沿用当前目录 |
| `前缀 c` | 新窗口，沿用当前目录 |
| `前缀 r` | 重新加载 `~/.tmux.conf` |
| `前缀 S` | 切换同步输入（开启时状态栏显示红色 SYNC，所有格同时收到按键） |
| `前缀 [` | 进入复制模式 |
| 复制模式 `v` / `Ctrl-v` / `y` | 开始选择 / 矩形选择 / 复制并退出 |
| `前缀 d` | 脱离会话 |
| `前缀 z` | 放大或还原当前格 |
| `前缀 x` | 关闭当前格（会确认） |
| `前缀 Space` | 切换布局 |
| `前缀 s` / `前缀 w` | 会话列表 / 窗口列表 |
| `前缀 T` | 修改格标题（tmux 3.8+） |

查看会话：终端里运行 `tmux ls`。

格内滚动条需要 tmux 3.8+，旧版本自动跳过。复制内容通过 OSC 52 传到本地剪贴板，SSH 到 VPS 后也能用。

## vim

`configs/vimrc` 不依赖任何插件，只用 vim 自带的包（comment、hlyank、nohlsearch、editorconfig、matchit）。vim 9.1.1984 及以上还会启用 `osc52`，让 `y` 复制的内容经终端传到本地剪贴板；更旧的 vim 会静默跳过。

## 装完后需要你手动做的事

1. **GitHub 登录**：`gh auth login`。想在 VPS 上不放 SSH key，就选 HTTPS，再运行 `gh auth setup-git`。
2. **Tailscale 登录**：
   - macOS cask：打开 Tailscale 应用并登录。
   - macOS formula：`sudo brew services start tailscale && sudo tailscale up`。
   - Linux：`sudo tailscale up`。
3. **Codex 登录**：运行 `codex`，按提示登录。
4. **Ghostty 把 Option 当 Alt**（只在 Mac 上）：否则 `Alt-h/j/k/l` 会打出特殊字符。编辑 `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`，加一行（已经有就不用重复加），然后在 Ghostty 里按 `Cmd-Shift-,` 重新加载配置：

   ```
   macos-option-as-alt = true
   ```

   取值可以是 `true`、`false`、`left`、`right`。想保留右 Option 输入特殊字符，用 `left`。
5. **把 Ghostty 的终端描述推到 VPS**（在 Mac 上运行，`YOUR-SERVER` 换成你的服务器）。否则 VPS 上可能报 `missing or unsuitable terminal: xterm-ghostty`：

   ```bash
   infocmp -x xterm-ghostty | ssh YOUR-SERVER -- tic -x -
   ```

6. **SSH agent 转发**（可选，需要从 VPS 访问用 SSH key 的主机时）：在 Mac 的 `~/.ssh/config` 里给这台 VPS 加 `ForwardAgent yes`。key 不会离开你的 Mac。注意：agent 转发期间，VPS 上的 root 可以借用你的 key；tmux 重新 attach 后，已打开的格里 `SSH_AUTH_SOCK` 可能是旧路径。

## 验证复制能传到本地剪贴板

1. 在本机或 SSH 到 VPS，打开 tmux。
2. 输入或打印一段文字，按 `Ctrl-b [` 进入复制模式。
3. 用 `v` 开始选择，移动光标选中文字，按 `y`。
4. 切到本机其他应用（备忘录、浏览器地址栏等），按 `Cmd-V`。能粘贴出刚才的文字就说明可用。
5. vim 里同样试一次：输入一行字，按 `Esc` 再按 `yy`，然后粘贴。

没有粘贴出来时：确认用的是 Ghostty，并且 `clipboard-write` 没有被设成 `deny`（默认是 `allow`）。通过 mosh 连接时能否传递 OSC 52 我没能从官方文档确认，请实测。
