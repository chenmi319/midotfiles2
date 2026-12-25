### --- 1. P10k 即时提示 -----------------------------------------------------
# 必须位于文件最顶部；需要控制台输入的代码（密码提示等）放在此块之前
typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

### --- 2. 环境变量与 PATH ---------------------------------------------------
# PATH 去重（首次出现优先）
export BUN_INSTALL="$HOME/.bun"
path=(
  "$HOME/bin"
  "$HOME/.local/bin"
  /usr/local/bin
  /usr/local/sbin
  /opt/homebrew/opt/libpq/bin
  "$HOME/.opencode/bin"
  "$BUN_INSTALL/bin"
  $path
)
path=("${(@u)path}")

export LANG=en_US.UTF-8
# LC_ALL 强制覆盖所有 locale 分类，会使 LC_* 单项设置无效；
# 仅在需要确保所有分类一致时使用，否则只设 LANG 即可
# export LC_ALL=en_US.UTF-8
export EDITOR=vim
[[ -f ~/.secrets/context7_api_key ]] && export CONTEXT7_API_KEY="$(<~/.secrets/context7_api_key)"
[[ -f ~/.secrets/sentry_access_token ]] && export SENTRY_ACCESS_TOKEN="$(<~/.secrets/sentry_access_token)"
export SENTRY_URL=https://sentry.apply7.cn
[[ -f ~/.secrets/exa_api_key ]] && export EXA_API_KEY="$(<~/.secrets/exa_api_key)"
[[ -f ~/.secrets/tavily_api_key ]] && export TAVILY_API_KEY="$(<~/.secrets/tavily_api_key)"
export VISUAL="$EDITOR"
export LESS="-F -i -j4 -M -R -w -z-4 --mouse"

# Homebrew 镜像（清华 TUNA）
export HOMEBREW_API_DOMAIN="${HOMEBREW_API_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api}"
export HOMEBREW_BOTTLE_DOMAIN="${HOMEBREW_BOTTLE_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles}"

### --- 3. Oh-My-Zsh 配置 ---------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"

# 自动更新：提醒模式，每 14 天检查一次
zstyle ':omz:update' mode reminder
zstyle ':omz:update' frequency 14

# 补全等待时显示红点
COMPLETION_WAITING_DOTS="true"

# nvm 插件：遇到 .nvmrc 自动切换版本
zstyle ':omz:plugins:nvm' autoload yes
zstyle ':omz:plugins:nvm' silent-autoload yes

# z 插件：智能大小写、显示目标路径、列表中用 ~ 缩写、排除目录
ZSHZ_CASE=smart
ZSHZ_ECHO=1
ZSHZ_TILDE=1
ZSHZ_EXCLUDE_DIRS=(/tmp /private/tmp)

plugins=(
  aliases
  colored-man-pages
  command-not-found
  encode64
  safe-paste
  tmux
  z
  git
  redis-cli
  nvm
  zsh-autosuggestions
  fast-syntax-highlighting
  history-substring-search
)

### --- 4. 补全系统 ----------------------------------------------------------
fpath+=${ZSH_CUSTOM:-${ZSH:-~/.oh-my-zsh}/custom}/plugins/zsh-completions/src
fpath=($HOME/.docker/completions $fpath)

# 可调参数
ZCOMP_CACHE_TTL_DAYS=${ZCOMP_CACHE_TTL_DAYS:-14}
ZCOMP_CACHE_CLEAN_INTERVAL_SECS=${ZCOMP_CACHE_CLEAN_INTERVAL_SECS:-86400}

zmodload zsh/datetime

# 清理只在固定目录中执行；拒绝跟随被替换的缓存目录软链接。
_zcompcache_clean() (
  local dir="$HOME/.zcompcache" now=$EPOCHSECONDS last=0
  if [[ "$HOME" != /* || "$HOME" == / || -L "$dir" ]]; then
    print -u2 -r -- "拒绝清理不安全的缓存目录：$dir"
    return 1
  fi
  mkdir -p "$dir" && builtin cd -q -P -- "$dir" || return 1
  [[ "$PWD" == "${HOME:A}/.zcompcache" && ! -L .last_clean ]] || return 1

  if [[ $1 != manual ]]; then
    [[ -f .last_clean ]] && read -r last < .last_clean
    [[ $last == <-> ]] || last=0
    (( now - last < ZCOMP_CACHE_CLEAN_INTERVAL_SECS )) && return 0
  fi

  # 超过 60 分钟的锁视为残留；手动清理也遵守同一把锁。
  if [[ -e .clean.lock ]]; then
    command find .clean.lock -mmin +60 -delete || return 1
  fi
  mkdir .clean.lock || return 1
  trap 'rmdir .clean.lock' EXIT
  if [[ $1 == manual ]]; then
    command find . -mindepth 1 ! -path './.clean.lock' -delete || return 1
  else
    command find . -type f ! -name .last_clean -mtime +$ZCOMP_CACHE_TTL_DAYS -delete || return 1
    command find . -mindepth 1 -type d ! -path './.clean.lock' -empty -delete || return 1
  fi
  print -r -- "$now" >| .last_clean
)
_zcompcache_clean 2>/dev/null &!

zcompcache-clear() {
  _zcompcache_clean manual || { print -u2 'zcompcache: 清理失败'; return 1; }
  print 'zcompcache cleared.'
}

### --- 5. 加载 Oh-My-Zsh ---------------------------------------------------
source "$ZSH/oh-my-zsh.sh"
# nvm replaces the active Node prefix in PATH; PATH uniqueness keeps stale prefixes first.
typeset +U path PATH

### --- 6. Zsh 选项与历史记录 ------------------------------------------------
# 放在 source oh-my-zsh.sh 之后，覆盖 OMZ 默认的 share_history 等设置
HISTSIZE=200000
SAVEHIST=200000
HISTFILE=~/.zsh_history
setopt APPEND_HISTORY INC_APPEND_HISTORY_TIME EXTENDED_HISTORY
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS HIST_VERIFY
setopt HIST_FIND_NO_DUPS HIST_EXPIRE_DUPS_FIRST
# 关闭 OMZ 的 share_history（与 INC_APPEND_HISTORY_TIME 互斥）
# INC_APPEND_HISTORY_TIME: 命令执行完立即写入历史文件（带耗时），上箭头只看本 shell
# 跨终端历史同步：新开 shell 时自动加载完整历史文件
unsetopt SHARE_HISTORY

unsetopt auto_name_dirs

# 覆盖 OMZ lib/completion.zsh 的默认值
# Ctrl+W 分词：去掉下划线，使其与连字符一样作为分隔符（OMZ 会重置为空）
WORDCHARS='*?[]~=&;!#$%^(){}<>'
# 补全缓存统一到 ~/.zcompcache（OMZ 默认指向 ~/.oh-my-zsh/cache）
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$HOME/.zcompcache"

### --- 7. 工具初始化 --------------------------------------------------------
if [[ -x "$HOME/.local/bin/micromamba" ]]; then
  export MAMBA_EXE="$HOME/.local/bin/micromamba"
  export MAMBA_ROOT_PREFIX="$HOME/micromamba"
  if __mamba_setup=$("$MAMBA_EXE" shell hook --shell zsh --root-prefix "$MAMBA_ROOT_PREFIX"); then
    eval "$__mamba_setup"
  else
    alias micromamba="$MAMBA_EXE"
  fi
  unset __mamba_setup
  if ! whence conda >/dev/null; then
    alias conda=micromamba
  fi
fi

# goenv
(( $+commands[goenv] )) && eval "$(goenv init -)"

# uv / cargo 环境
[ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# kubectl 补全（缓存；kubectl 更新时自动重新生成）
if (( $+commands[kubectl] )); then
  _kubectl_comp="${XDG_CACHE_HOME:-$HOME/.cache}/kubectl_completion.zsh"
  if [[ ! -f "$_kubectl_comp" || "$commands[kubectl]" -nt "$_kubectl_comp" ]]; then
    mkdir -p "${_kubectl_comp:h}" 2>/dev/null
    _kubectl_tmp="$_kubectl_comp.tmp.$$"
    if kubectl completion zsh >| "$_kubectl_tmp" 2>/dev/null && [[ -s "$_kubectl_tmp" ]]; then
      mv -f "$_kubectl_tmp" "$_kubectl_comp"
    else
      rm -f "$_kubectl_tmp"
    fi
  fi
  [[ -f "$_kubectl_comp" ]] && source "$_kubectl_comp"
  unset _kubectl_comp _kubectl_tmp
fi

# aliyun CLI 补全
(( $+commands[aliyun] )) && complete -o nospace -F "$commands[aliyun]" aliyun

### --- 8. 函数定义 ----------------------------------------------------------
autoload -Uz add-zsh-hook

# 修复终端鼠标状态（p10k 初始化后通过 precmd 钩子运行）
fix_mouse() {
  printf '\e[?1000l\e[?1002l\e[?1006l\e[?1003l\e[?2004l' >/dev/tty
}

# tmux session 恢复后 $PWD 可能被 resolve 为物理路径（tmux-resurrect 从 OS 读 cwd）
# 检查 $HOME 下一级软链接，如果 $PWD 在其物理目标下，cd 回软链接路径
() {
  local link target suffix
  for link in $HOME/*(N@); do
    target=${link:A}
    if [[ "$PWD" == "$target"* ]]; then
      suffix="${PWD#$target}"
      builtin cd "$link$suffix" 2>/dev/null
      return
    fi
  done
}

# tmux 中同步 $PWD 到 pane 变量（保留软链接路径，供 new-window/split-window 使用）
if [[ -n "$TMUX" && -n "$TMUX_PANE" ]]; then
  _tmux_sync_pwd() { tmux set-option -p -t "$TMUX_PANE" @pane_pwd "$PWD"; }
  add-zsh-hook chpwd _tmux_sync_pwd
  add-zsh-hook precmd _tmux_sync_pwd
fi

# tmux 中同步 SSH agent 环境变量
fixssh() {
  local sock

  [[ -n "$TMUX" ]] || return 0
  [[ -n "$TMUX_PANE" ]] || return 1
  sock=$(tmux show-environment -t "$TMUX_PANE" SSH_AUTH_SOCK) || return 1
  sock=${sock#SSH_AUTH_SOCK=}
  [[ -S "$sock" ]] || {
    printf 'fixssh: agent socket 不存在：%s\n' "$sock" >&2
    return 1
  }

  export SSH_AUTH_SOCK="$sock"
}

# Docker 运行辅助：交互环境用 -it，管道/脚本用 -i
_dockrun() {
  local tty_args=()
  if [ -t 0 ] && [ -t 1 ]; then
    tty_args=(-it)
  else
    tty_args=(-i)
  fi
  docker run --rm "${tty_args[@]}" "$@"
}

# MySQL 5.7 客户端（EOL 2023-10；仅用作客户端连接远程库）
mysql57() { _dockrun mysql:5.7 env LANG=C.UTF-8 mysql -A "$@"; }

# Postgres 客户端（不同版本）
psql13() { _dockrun postgres:13 psql "$@"; }
psql11() { _dockrun postgres:11 psql "$@"; }
psql10() { _dockrun postgres:10 psql "$@"; }

# Redis CLI（通过 Docker 运行）
redis-cli() { _dockrun redis:alpine redis-cli "$@"; }

# 符号链接辅助：已存在且正确则跳过，否则备份后创建
try_link() {
  if [ "$#" -ne 2 ]; then
    echo "Usage: try_link <source> <target>" >&2
    return 1
  fi

  if [ ! -e "$1" ] && [ ! -L "$1" ]; then
    echo "try_link: source does not exist: $1" >&2
    return 1
  fi

  mkdir -p "$(dirname "$2")" || return 1

  if [ -L "$2" ] && [ "$(readlink "$2")" = "$1" ]; then
    return 0
  fi

  local backup="" suffix=0 prefix
  if [ -e "$2" ] || [ -L "$2" ]; then
    prefix="$2.bak.$(date +%Y%m%d%H%M%S)" || return 1
    backup="$prefix"
    while [ -e "$backup" ] || [ -L "$backup" ]; do
      suffix=$((suffix + 1))
      backup="$prefix.$suffix"
    done
    mv -n "$2" "$backup" || return 1
    if [ -e "$2" ] || [ -L "$2" ]; then
      echo "try_link: target not moved: $2" >&2
      return 1
    fi
  fi

  if ! ln -s "$1" "$2"; then
    if [ -n "$backup" ]; then
      printf '备份位置：%s\n确认目标不存在后恢复：mv -n %q %q\n' "$backup" "$backup" "$2" >&2
    fi
    return 1
  fi
}

# 更新 dotfiles 仓库
update_mi_dot_files() {
  git -C ~/.midotfiles2 pull --ff-only
}

# 仅用于可信目录：source 项目激活脚本会执行其中的代码。
_uv_select_env() {
  local mode="$1" dir="$PWD" target="$HOME/.venv" marker problem
  # tmux/子 shell 会继承变量和 PATH，但不继承 deactivate；先清理伪激活状态。
  if [[ -n "$VIRTUAL_ENV" && -z "$CONDA_PREFIX" ]] && (( ! $+functions[deactivate] )); then
    local -a inherited_bins=("$VIRTUAL_ENV/bin")
    path=("${(@)path:|inherited_bins}")
    unset VIRTUAL_ENV VIRTUAL_ENV_PROMPT _UV_AUTO_VENV
  fi
  local replaceable=0
  if [[ -n "$VIRTUAL_ENV" && -z "$CONDA_PREFIX" &&
        ( "$VIRTUAL_ENV" == "$_UV_AUTO_VENV" || "${VIRTUAL_ENV:A}" == "${target:A}" ) ]]; then
    # 默认环境即使手动激活也应让位于项目。
    replaceable=1
  else
    unset _UV_AUTO_VENV
  fi
  # shortcut: 直接 source 同一路径无法与自动激活区分；需手动固定时使用 uvs/uvsb。

  while true; do
    if [[ "$mode" == current || -e "$dir/.venv" || -L "$dir/.venv" ]]; then
      target="$dir/.venv"
      break
    fi
    # 项目尚未创建环境时不能越界，否则依赖可能误装到父级或默认环境。
    for marker in pyproject.toml uv.lock uv.toml; do
      if [[ -e "$dir/$marker" || -L "$dir/$marker" ]]; then
        problem="检测到 $dir/$marker，但同层没有 .venv；已停止查找，请先创建项目环境"
        break 2
      fi
    done
    [[ "$dir" == / ]] && break
    dir=${dir:h}
  done

  if [[ -z "$problem" && ( ! -f "$target/bin/activate" || ! -r "$target/bin/activate" ) ]]; then
    problem="激活文件不存在或不可读：$target/bin/activate"
  fi
  if [[ -n "$problem" ]]; then
    if [[ "$mode" == auto && $replaceable == 1 ]]; then
      deactivate || return 1
      unset _UV_AUTO_VENV
    fi
    print -u2 -r -- "uvsb: $problem。勿直接安装依赖。"
    if [[ -n "$VIRTUAL_ENV" || -n "$CONDA_PREFIX" ]]; then
      print -u2 -r -- "uvsb: 当前手动或 Conda/mamba 环境仍然激活，请先退出并创建项目环境。"
    fi
    return 1
  fi
  # 其他手动环境不归 hook 管理，但仍须先检查项目边界并警告。
  if [[ "$mode" == auto && $replaceable == 0 && ( -n "$VIRTUAL_ENV" || -n "$CONDA_PREFIX" ) ]]; then
    return 0
  fi
  if [[ -n "$VIRTUAL_ENV" && "${VIRTUAL_ENV:A}" == "${target:A}" ]]; then
    [[ "$mode" == auto ]] || unset _UV_AUTO_VENV
    return 0
  fi

  if ! source "$target/bin/activate"; then
    print -u2 -r -- "uvsb: 激活失败：$target（环境可能已部分修改，请检查后重新激活）"
    return 1
  fi
  if [[ -z "$VIRTUAL_ENV" || "${VIRTUAL_ENV:A}" != "${target:A}" ]]; then
    print -u2 -r -- "uvsb: 激活脚本未设置预期的 VIRTUAL_ENV：$target"
    return 1
  fi
  if [[ "$mode" == auto ]]; then
    typeset -g _UV_AUTO_VENV="$VIRTUAL_ENV"
  else
    unset _UV_AUTO_VENV
  fi
  return 0
}

# 清除旧别名，允许在已有 shell 中重新加载函数定义。
(( $+aliases[uvsb] )) && unalias uvsb
(( $+aliases[uvs] )) && unalias uvs
function uvs() { _uv_select_env current; }
function uvsb() { _uv_select_env manual; }
load-uv-venv() { _uv_select_env auto; }
add-zsh-hook chpwd load-uv-venv
load-uv-venv

# 代理开关
proxy() {
  export https_proxy=http://127.0.0.1:7890
  export http_proxy=http://127.0.0.1:7890
  export all_proxy=socks5://127.0.0.1:7890
}
unproxy() { unset http_proxy https_proxy all_proxy; }

# OpenCode 包装（强制中文 locale）
oc()  { LANG=zh_CN.UTF-8 LC_CTYPE=zh_CN.UTF-8 command opencode "$@"; }
occ() { LANG=zh_CN.UTF-8 LC_CTYPE=zh_CN.UTF-8 command opencode "$@" --continue; }

### --- 9. 别名 --------------------------------------------------------------
alias genpass='openssl rand -base64 24 | cut -c1-16'
(( $+aliases[tmuxid] )) && unalias tmuxid
function tmuxid() {
  local id
  [[ -n "$TMUX_PANE" ]] || { print -u2 'tmuxid: 当前不在 tmux 窗格中'; return 1; }
  id=$(tmux display-message -p -t "$TMUX_PANE" '#{session_name}:#{window_index}.#{pane_index}') || return $?
  [[ -n "$id" ]] || return 1
  if [[ -t 1 ]]; then
    print -r -- "$id"
  else
    print -rn -- "$id"
  fi
}
# tmux 会隐藏终端名称，让 Pi 的 Powerline 状态栏误用 ASCII 图标
export POWERLINE_NERD_FONTS=1

# Pi：当前 Node 环境 / 指定 Node 24
alias pic='pi --continue'
alias pir='pi --resume'
alias pis='pi --session'
alias pi24='nvm exec 24 pi'
alias pi24c='nvm exec 24 pi --continue'
alias pi24r='nvm exec 24 pi --resume'
alias pi24s='nvm exec 24 pi --session'
# Claude Code：默认走 Pro 订阅（OAuth，月费封顶）
alias claude='claude --verbose'
# 显式使用 API key 按量计费（惰性读取，不全局导出污染环境）
claude-api() {
  local key_file=~/.secrets/claude_api_key
  if [[ ! -r "$key_file" ]]; then
    echo "claude-api: $key_file 不存在或不可读" >&2
    return 1
  fi

  ANTHROPIC_API_KEY="$(<"$key_file")" command claude --verbose "$@"
}

claude-cpa() {
  local key_file=~/.secrets/cpa_api_key
  local base_url=http://localhost:8317
  local model=gpt-5.6-sol
  if [[ ! -r "$key_file" ]]; then
    echo "claude-cpa: $key_file 不存在或不可读" >&2
    return 1
  fi
  command env \
    ANTHROPIC_BASE_URL="$base_url" \
    ANTHROPIC_AUTH_TOKEN="$(<"$key_file")" \
    ANTHROPIC_MODEL="$model" \
    ANTHROPIC_DEFAULT_SONNET_MODEL="$model" \
    ANTHROPIC_DEFAULT_OPUS_MODEL="$model" \
    ANTHROPIC_DEFAULT_HAIKU_MODEL="$model" \
    claude --verbose "$@"
}

claude-mimo() {
  local key_file=~/.secrets/xiaomimino_tpken_plan_api_key
  local base_url=https://token-plan-cn.xiaomimimo.com/anthropic
  local model='mimo-v2.5-pro[1m]'
  if [[ ! -r "$key_file" ]]; then
    echo "claude-mimo: $key_file 不存在或不可读" >&2
    return 1
  fi
  command env \
    ANTHROPIC_BASE_URL="$base_url" \
    ANTHROPIC_AUTH_TOKEN="$(<"$key_file")" \
    ANTHROPIC_MODEL="$model" \
    ANTHROPIC_DEFAULT_SONNET_MODEL="$model" \
    ANTHROPIC_DEFAULT_OPUS_MODEL="$model" \
    ANTHROPIC_DEFAULT_HAIKU_MODEL="$model" \
    claude --verbose "$@"
}

claude-anyrouter() {
  local key_file=~/.secrets/anyrouter_api_key
  local base_url=https://anyrouter.top
  # local base_url=https://a-ocnfniawgw.cn-shanghai.fcapp.run
  local default_model='claude-fable-5[1m]'
  local haiku_model='claude-haiku-4-5-20251001'
  local sonnet_model='claude-sonnet-4-5-20250929[1m]'
  local opus_model='claude-opus-4-8[1m]'
  if [[ ! -r "$key_file" ]]; then
    echo "claude-anyrouter: $key_file 不存在或不可读" >&2
    return 1
  fi
  command env \
    ANTHROPIC_BASE_URL="$base_url" \
    ANTHROPIC_AUTH_TOKEN="$(<"$key_file")" \
    API_TIMEOUT_MS=600000 \
    ANTHROPIC_MODEL="$default_model" \
    ANTHROPIC_DEFAULT_HAIKU_MODEL="$haiku_model" \
    ANTHROPIC_DEFAULT_SONNET_MODEL="$sonnet_model" \
    ANTHROPIC_DEFAULT_OPUS_MODEL="$opus_model" \
    claude --verbose "$@"
}

# 腾讯 Token Plan：默认模型 sonnet；可选传入 custom model；/model 中 opus=最新 opus，haiku=deepseek flash
claude-tencent() {
  local key_file=~/.secrets/tencent_tokenplan_api_key
  local base_url=https://tokenhub.tencentmaas.com
  local model="${TENCENT_CUSTOM_MODEL:-}"
  local model_name="${TENCENT_CUSTOM_MODEL_NAME:-}"
  local active_model=sonnet
  local -a custom_model_env=()
  if [[ ! -r "$key_file" ]]; then
    echo "claude-tencent: $key_file 不存在或不可读" >&2
    return 1
  fi

  if [[ -n "$model" ]]; then
    active_model="$model"
    custom_model_env=(
      ANTHROPIC_CUSTOM_MODEL_OPTION="$model"
      ANTHROPIC_CUSTOM_MODEL_OPTION_NAME="${model_name:-$model}"
    )
  fi

  command env \
    ANTHROPIC_BASE_URL="$base_url" \
    ANTHROPIC_AUTH_TOKEN="$(<"$key_file")" \
    API_TIMEOUT_MS=600000 \
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 \
    ANTHROPIC_MODEL="$active_model" \
    ANTHROPIC_DEFAULT_SONNET_MODEL='custom-model-a2[1m]' \
    ANTHROPIC_DEFAULT_SONNET_MODEL_NAME='sonnet-4.6[1m]' \
    ANTHROPIC_DEFAULT_OPUS_MODEL='custom-model-a1[1m]' \
    ANTHROPIC_DEFAULT_OPUS_MODEL_NAME='opus-4.7[1m]' \
    ANTHROPIC_DEFAULT_HAIKU_MODEL='deepseek-v4-flash[1m]' \
    ANTHROPIC_DEFAULT_HAIKU_MODEL_NAME='deepseek-v4-flash[1m]' \
    "${custom_model_env[@]}" \
    claude --verbose "$@"
}

claude-tencent-gpt54() {
  TENCENT_CUSTOM_MODEL='custom-model-b1-standard[1m]' TENCENT_CUSTOM_MODEL_NAME='gpt-5.4[1m]' claude-tencent "$@"
}

claude-tencent-sonnet46() {
  TENCENT_CUSTOM_MODEL='custom-model-a2[1m]' TENCENT_CUSTOM_MODEL_NAME='sonnet-4.6[1m]' claude-tencent "$@"
}

claude-tencent-opus46() {
  TENCENT_CUSTOM_MODEL='custom-model-a3[1m]' TENCENT_CUSTOM_MODEL_NAME='opus-4.6[1m]' claude-tencent "$@"
}

claude-tencent-opus47() {
  TENCENT_CUSTOM_MODEL='custom-model-a1[1m]' TENCENT_CUSTOM_MODEL_NAME='opus-4.7[1m]' claude-tencent "$@"
}

claude-tencent-deepseek-v4-flash() {
  TENCENT_CUSTOM_MODEL='deepseek-v4-flash[1m]' TENCENT_CUSTOM_MODEL_NAME='deepseek-v4-flash[1m]' claude-tencent "$@"
}

claude-tencent-deepseek-v4-pro() {
  TENCENT_CUSTOM_MODEL='deepseek-v4-pro[1m]' TENCENT_CUSTOM_MODEL_NAME='deepseek-v4-pro[1m]' claude-tencent "$@"
}

### --- 10. Kubernetes 与 Helm -----------------------------------------------
# KUBECONFIG：自动聚合 ~/.kube 下的配置文件
typeset -gaU KUBEFILES
KUBEFILES=(
  "$HOME/.kube/"chenmi-*(N-.)
  "$HOME/.kube/"*eks*(N-.)
  "$HOME/.kube/"*rancher*.yaml(N-.)
  "$HOME/.kube/"*mixbio*.yaml(N-.)
  "$HOME/.kube/"*mycluster(N-.)
)
KUBEFILES=("${(@)KUBEFILES:#*(\~|.bak|.bak.*|.old|.orig|.backup|.tmp|.swp)}")
if (( ${#KUBEFILES} )); then
  export KUBECONFIG="${(j.:.)KUBEFILES}"
fi

# kubectl 上下文快捷别名
alias kube_prod_ro='kubectl --kubeconfig ~/.kube/chenmi-kube-pro-dev-ro --context=prod'
alias kube_prod='kubectl --context=prod'
alias kube_prod_eks='kubectl --context=eks'
alias kube_prod_nx='kubectl --context=prod-nx'
alias kube_ali_dev='kubectl --context=ali-dev'
alias kube_ali_dev_ask='kubectl --context=ali-dev-ask'
alias kube_ali_dev_worker='kubectl --context=ali-dev-worker'
alias kube_ali_prod='kubectl --context=ali-prod'
alias kube_ali_prod_worker='kubectl --context=ali-prod-worker'
alias kube_mixbio_dev='kubectl --context=mixbio-dev'
alias kube_rancher_rke='kubectl --context=rancher-rke'
alias kube_mixbio_rancher='kubectl --context=mixbio-rancher-local'
alias kube_mixbio='kubectl --context=mixbio'
alias kube_mixbio_prod='kubectl --context=mixbio-prod'
alias kube_azure='kubectl --context=azure-dev1'
alias kube_ali_applyai='kubectl --context=ali-applyai'
# 需要在 /etc/hosts 添加 `127.0.0.1 host.docker.internal`
alias kube_mycluster='kubectl --context=k3d-mycluster'

# 命名空间创建脚本
alias create_ns_prod='python3 ./main.py prod'
alias create_ns_prod_nx='python3 ./main.py nx-prod'
alias create_ns_ali_dev='python3 ./main.py ali-dev'
alias create_ns_ali_dev_ask='python3 ./main.py ali-dev-ask'
alias create_ns_ali_dev_worker='python3 ./main.py ali-dev-worker'
alias create_ns_ali_prod='python3 ./main.py ali-prod'
alias create_ns_ali_prod_worker='python3 ./main.py ali-prod-worker'
alias create_ns_mixbio_prod='python3 ./main_n.py mixbio-prod'

# K8s 权限创建脚本
alias new-k8s-permission_prod='python3 ./main.py prod'
alias new-k8s-permission_ali_dev='python3 ./main.py ali-dev'
alias new-k8s-permission_ali_dev_ask='python3 ./main.py ali-dev-ask'
alias new-k8s-permission_ali_dev_worker='python3 ./main.py ali-dev-worker'
alias new-k8s-permission_ali_prod='python3 ./main.py ali-prod'
alias new-k8s-permission_ali_prod_worker='python3 ./main.py ali-prod-worker'
alias new-k8s-permission_mixbio_dev='python3 ./main.py mixbio-dev'
alias new-k8s-permission_mixbio_prod='python3 ./main_n.py mixbio-prod'

# Helm 上下文快捷别名
alias helm_ali_dev='helm_2_16_3 --kube-context=ali-dev'
alias helm3_ali_dev='helm3 --kube-context=ali-dev'
alias helm_ali_dev_ask='helm_2_16_12 --kube-context=ali-dev-ask'
alias helm3_ali_dev_ask='helm3 --kube-context=ali-dev-ask'
alias helm_ali_dev_worker='helm_2_16_12 --kube-context=ali-dev-worker'
alias helm_ali_prod='helm_2_16_3 --kube-context=ali-prod'
alias helm3_ali_prod='helm3 --kube-context=ali-prod'
alias helm_ali_prod_worker='helm_2_16_12 --kube-context=ali-prod-worker'
alias helm3_ali_prod_worker='helm3 --kube-context=ali-prod-worker'
alias helm_dev='helm_2_9_1 --kube-context=ningxia-dev'
alias helm3_dev='helm3 --kube-context=ningxia-dev'
alias helm_prod='helm_2_9_1 --kube-context=prod'
alias helm_prod_nx='helm_2_9_1 --kube-context=prod-nx'
alias helm_mixbio_dev='helm_2_16_3 --kube-context=mixbio-dev'
alias helm_mixbio_prod='helm_2_16_3 --kube-context=mixbio-prod'
alias helm_azure='helm3 --kube-context=azure-dev1'
alias helm_ali_applyai='helm3 --kube-context=ali-applyai'
alias helm_mycluster='helm3 --kube-context=k3d-mycluster'

# Velero 上下文快捷别名
alias velero_prod='velero --kubecontext=prod'
alias velero_prod_nx='velero --kubecontext=prod-nx'

# Kops 上下文快捷别名
alias bjprod-kops1-15='AWS_REGION=cn-north-1 KOPS_STATE_STORE=s3://alo7-kops/prod kops1.15'
alias mykops1-16='AWS_REGION=cn-northwest-1 KOPS_STATE_STORE=s3://kops-bach-test kops1.16'
alias nxprod-kops1-15='AWS_REGION=cn-northwest-1 KOPS_STATE_STORE=s3://alo7-kops-zhy/prod kops1.15'

### --- 11. P10k 主题加载 ----------------------------------------------------
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# 修复终端鼠标状态（必须在 p10k 初始化之后）
add-zsh-hook precmd fix_mouse
# Re-apply .nvmrc after prompt hooks that may refresh PATH.
add-zsh-hook precmd load-nvmrc
# 若经常重复 source ~/.zshrc，可改用幂等版：
# add-zsh-hook -d precmd fix_mouse 2>/dev/null
# add-zsh-hook precmd fix_mouse

# The next line updates PATH for the Google Cloud SDK.
if [ -f "$HOME/Downloads/google-cloud-sdk/path.zsh.inc" ]; then . "$HOME/Downloads/google-cloud-sdk/path.zsh.inc"; fi

# The next line enables shell command completion for gcloud.
if [ -f "$HOME/Downloads/google-cloud-sdk/completion.zsh.inc" ]; then . "$HOME/Downloads/google-cloud-sdk/completion.zsh.inc"; fi
