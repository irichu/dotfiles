#!/usr/bin/env bash

###################################################
# init
###################################################

readonly DEBUG=${DEBUG:-false}

if [ "$DEBUG" = true ]; then
  echo 'DEBUG mode started.'
  set -ue
else
  set +ue
fi

set -o pipefail

export LC_ALL=C

ARCH="$(uname -m)"
readonly ARCH

# Some upstream GitHub releases (e.g. neovim, lazygit) name their Linux ARM64
# assets "arm64" instead of the "aarch64" reported by `uname -m`.
case "$ARCH" in
aarch64)
  ARCH_GH="arm64"
  ;;
*)
  ARCH_GH="$ARCH"
  ;;
esac
readonly ARCH_GH

AUTO_YES=false
EXPLICIT_YES=false
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
  -y | --yes)
    AUTO_YES=true
    EXPLICIT_YES=true
    shift
    ;;
  *)
    POSITIONAL+=("$1")
    shift
    ;;
  esac
done

set -- "${POSITIONAL[@]}"

#GITHUB_ACTIONS=1
#readonly GITHUB_ACTIONS

#--------------------------------------------------
# path
#--------------------------------------------------

SCRIPT_DIR=$(
  cd "$(dirname "${BASH_SOURCE:-$0}")"
  pwd
)

# Support running the repository copy directly as well as the installed
# launcher copied into ~/.local/bin.
if [ -f "$SCRIPT_DIR/../../install.sh" ] && [ -d "$SCRIPT_DIR/../../config" ]; then
  SCRIPT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
fi

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$CONFIG_HOME"

CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
CACHE_DIR="$CACHE_HOME/dotfiles"
mkdir -p "$CACHE_DIR"

STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_DIR="$STATE_HOME/dotfiles"
mkdir -p "$STATE_DIR"

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
DATA_DIR="$DATA_HOME/dotfiles-main"
ZSH_COMPLETIONS_DIR="$DATA_HOME/zsh/completions"
ZSH_HISTORY_FILE="$STATE_HOME/zsh/history"
mkdir -p "$DATA_DIR"
#echo $HOME/.{cache,config,local/state}/dotfiles | read cache_dir config_dir state_dir
#printf "%s\n" $HOME/.{cache,config,local/state}/dotfiles | xargs -I{} sh -c "mkdir -p $1" && echo "$1"' sh {}

if [ "$SCRIPT_DIR" = "$HOME/.local/bin" ] || [ "$SCRIPT_DIR" = "/data/data/com.termux/files/usr/bin" ]; then
  SCRIPT_DIR="$DATA_DIR"
  cd "$SCRIPT_DIR"
fi

#echo $SCRIPT_DIR
#exit 0

#--------------------------------------------------
# theme
#--------------------------------------------------
# available themes
themes=(
  "developer"
  "developer-textcolored"
  "developer-colorful"
  "developer-mono"
  "dark-turquoise"
  "dark-turquoise-textcolored"
  "dark-turquoise-colorful"
  "dark-turquoise-mono"
  "dark-orange"
  "dark-orange-textcolored"
  "dark-orange-colorful"
  "dark-orange-mono"
  "dark-skyblue"
  "dark-skyblue-textcolored"
  "dark-skyblue-colorful"
  "dark-skyblue-mono"
  "random"
)

#--------------------------------------------------
# logger
#--------------------------------------------------

#COLOR_BLACK='\033[0;30m'
COLOR_RED='\033[0;31m'
COLOR_GREEN='\033[0;32m'
COLOR_YELLOW='\033[1;33m'
COLOR_BLUE='\033[0;34m'
COLOR_PURPLE='\033[0;35m'
COLOR_CYAN='\033[0;36m'
COLOR_WHITE='\033[1;37m'
COLOR_NONE='\033[0m'

#COLOR_DARKGRAY='\033[1;30m'
#COLOR_LIGHTRED='\033[1;31m'
#COLOR_LIGHTGREEN='\033[1;32m'
#COLOR_BROWNORANGE='\033[0;33m'
#COLOR_LIGHTBLUE='\033[1;34m'
#COLOR_LIGHTPURPLE='\033[1;35m'
#COLOR_LIGHTCYAN='\033[1;36m'
#COLOR_LIGHTGRAY='\033[0;37m'

COLOR_DEBUG=$COLOR_PURPLE
COLOR_INFO=$COLOR_BLUE
COLOR_NOTICE=$COLOR_CYAN
COLOR_WARNING=$COLOR_YELLOW
COLOR_ERROR=$COLOR_RED
COLOR_SUCCESS=$COLOR_GREEN

log_color() {
  LOG_LEVEL="$1"
  shift

  LOG_COLOR=$COLOR_WHITE
  case $LOG_LEVEL in
  DEBUG)
    LOG_COLOR=$COLOR_DEBUG
    ;;
  INFO)
    LOG_COLOR=$COLOR_INFO
    ;;
  NOTICE)
    LOG_COLOR=$COLOR_NOTICE
    ;;
  WARNING)
    LOG_COLOR=$COLOR_WARNING
    ;;
  ERROR)
    LOG_COLOR=$COLOR_ERROR
    ;;
  SUCCESS)
    LOG_COLOR=$COLOR_SUCCESS
    ;;
  esac

  local OPT=""
  local OPTS
  local OPTIND=1
  while getopts ":c:n:" OPTS; do
    # echo "$OPTS"
    case "$OPTS" in
    n)
      OPT=-n
      ;;
    c)
      case "$OPTARG" in
      c)
        LOG_COLOR=$COLOR_NOTICE
        ;;
      g)
        LOG_COLOR=$COLOR_SUCCESS
        ;;
      n)
        LOG_COLOR=$COLOR_NONE
        ;;
      w)
        LOG_COLOR=$COLOR_WHITE
        ;;
      esac
      ;;
    *)
      true
      ;;
    esac
  done

  shift $((OPTIND - 1))

  echo -e ${OPT:-} "$LOG_COLOR""$*""$COLOR_NONE"
  #echo "$@"

  $DEBUG && echo "[$(log_date_str)][$LOG_LEVEL]" "$@" >>"$STATE_DIR/debug.log"
  [ "$LOG_LEVEL" = 'ERROR' ] && echo "[$(log_date_str)][$LOG_LEVEL]" "$@" >>"$STATE_DIR/errors.log"

  return 0
}

debug() {
  $DEBUG && log_color DEBUG "$1"
  return 0
}

info() {
  log_color INFO "$1" "${2:-}" "${3:-}"
}

notice() {
  log_color NOTICE "$1" "${2:-}"
}

warning() {
  log_color WARNING "$1" "${2:-}"
}

error() {
  log_color ERROR "$1" "${2:-}"
}

success() {
  log_color SUCCESS "$1" "${2:-}"
}

log() {
  LOG_LEVEL="$1"
  shift

  local OPTS
  if getopts ":n:" OPTS; then
    OPTS=-$OPTS
    shift
  else
    OPTS=""
  fi

  case "$LOG_LEVEL" in
  DEBUG)
    debug $OPTS "$@"
    ;;
  INFO)
    info $OPTS "$@"
    ;;
  NOTICE)
    notice $OPTS "$@"
    ;;
  WARNING)
    warning $OPTS "$@"
    ;;
  ERROR)
    error $OPTS "$@"
    ;;
  SUCCESS)
    success $OPTS "$@"
    ;;
  esac

  return 0
}

now_str() {
  date +'%Y%m%d-%H%M%S'
}

log_date_str() {
  date +'%Y-%m-%d %H:%M:%S.%3N'
}

echo_descriptions() {
  data_path="$1"

  #tail -n +2 "$data_path" | sort -t'	' -k1,1 | while IFS='	' read -r key value; do
  tail -n +2 "$data_path" | while IFS='	' read -r key value; do
    info -ny -cc "  $(printf "%-${2:-13}s" "$key")"
    info -cn " $value"
  done

  return 0
}

echo_allcommand_usage() {

  info -ny -cg "Usage: "
  info -cc "dots <Command> [arguments]"

  info -cg "Commands: "
  echo_descriptions "$SCRIPT_DIR"/assets/tsv/main-commands.tsv 5

  # list command
  info ""
  info -ny -cg "Show package list: "
  info -cc "dots list(alias:ls) <Command>"
  #echo_descriptions "$SCRIPT_DIR"/assets/package-managers.tsv

  return 0
}

echo_each_command_usage() {

  info ''
  info -ny -cg 'Individual installation: '
  info -cc 'dots install <Package>'

  echo_descriptions "$SCRIPT_DIR"/assets/tsv/install-packages.tsv

  info ''
  info -ny -cg 'Individual set up: '
  info -cc 'dots setup <Setup>'

  echo_descriptions "$SCRIPT_DIR"/assets/tsv/setup-packages.tsv

  info ''
  info -ny -cg 'Update packages through installed package managers: '
  info -cc 'dots packages update'

  info ''
  info -ny -cg 'Apply managed configuration: '
  info -cc 'dots apply [core|editor|desktop|extra|termux|APP|all]'
  info -ny -cg 'Rollback the latest configuration transaction: '
  info -cc 'dots rollback [latest|TRANSACTION_ID]'
  info -ny -cg 'Validate the installation: '
  info -cc 'dots doctor'
  info -ny -cg 'Update dotfiles: '
  info -cc 'dots self-update [--version TAG|--channel main]'

  info ''
  info -ny -cg 'Get starship theme: '
  info -cc 'dots starship'
  info -ny -cg 'Set starship theme: '
  info -cc 'dots set-starship {default|simple}'

  info ''
  info -ny -cg 'Get opacity: '
  info -cc 'dots opacity'
  info -ny -cg 'Set opacity: '
  info -cc 'dots set-opacity [0.0-1.0]'

  info ''
  info -ny -cg 'Get tmux theme: '
  info -cc 'dots tmux-theme'
  info -ny -cg 'Set tmux theme: '
  info -cc 'dots set-tmux-theme <NUMBER|NAME>'

  # show theme list
  i=1
  for theme in "${themes[@]}"; do
    if ((i < 10)); then
      formatted_index="[$i]"
    else
      printf -v formatted_index "[%2d]" "$i"
    fi
    info -cc "$(printf "%6s" "$formatted_index") $theme"
    ((i++))
  done

  info ''
  info -ny -cg 'Generate zsh completion: '
  info -cc 'dots completion'
  info -ny -cg 'Generate package completions: '
  info -cc 'dots completions'

  info ''
  info -ny -cg 'Test on Docker: '
  info -cc 'dots docker test {ubuntu|ubuntu-22.04|arch|fedora}'

  info ''
  info -ny -cg 'Clean up dotfiles cache: '
  info -cc 'dots clean [cache|backup|config|all]'

  info -ny -cc '  clean         '
  info -cn 'remove cache contents only'
  info -ny -cc '  clean backup  '
  info -cn 'explain retained transaction backups'
  info -ny -cc '  clean config  '
  info -cn 'explain retained legacy config backups'
  info -ny -cc '  clean all     '
  info -cn 'remove cache while retaining recovery data'

  return 0
}

echo_completion_message() {

  info ""
  info "To reflect zsh settings immediately,"
  info "relogin shell or run the following command:"
  info ""

  success "  exec -l \$(which zsh)"

  info ""
  success "If you like this repository even a little bit, please star it on GitHub!"
  success "https://github.com/irichu/dotfiles"
  info ""

  return 0
}

###################################################
# utils
###################################################

cmd_exists() {
  command -v "$1" &>/dev/null
}

check_command() {
  if ! cmd_exists "$1"; then
    error "$1 command not found."
    exit 1
  fi
  return 0
}

# Install apt packages from a newline-separated file (comments with # and empty lines allowed).
# Usage: install_apt_packages_from_file /path/to/file [do_update]
# do_update: true (default) to run apt-get update before install; set to false to skip update.
install_apt_packages_from_file() {
  local pkg_file="${1:-}"
  local do_update="${2:-true}"

  if [ -z "$pkg_file" ] || [ ! -f "$pkg_file" ]; then
    error "Package file not found: $pkg_file"
    return 1
  fi

  local available=()
  local missing=()
  local line pkg

  while IFS= read -r line || [ -n "$line" ]; do
    # strip comments and trim
    pkg="${line%%#*}"
    pkg="$(echo "$pkg" | tr -d '\r' | xargs || true)"
    [ -z "$pkg" ] && continue

    # Use apt-cache policy to detect installable candidate (skip purely virtual / no-candidate packages)
    candidate=$(apt-cache policy "$pkg" 2>/dev/null | awk '/Candidate:/ {print $2}' | tr -d '"')
    if [ -n "$candidate" ] && [ "$candidate" != "(none)" ]; then
      available+=("$pkg")
    else
      missing+=("$pkg")
    fi
  done < "$pkg_file"

  if [ "${#available[@]}" -gt 0 ]; then
    info "Installing apt packages from $pkg_file: ${available[*]}"
    if [ "$do_update" = true ]; then
      dots_apt_get update || return $?
    fi
    dots_apt_get install -y "${available[@]}" || return $?
  else
    info "No available apt packages found in $pkg_file"
  fi

  if [ "${#missing[@]}" -gt 0 ]; then
    warning "Skipped missing packages from $pkg_file: ${missing[*]}"
  fi

  return 0
}

# for subshell
get_github_latest_version() {

  if [ -z "$1" ]; then
    error "Repository name is required."
    return 1
  fi

  user_regex='[a-zA-Z0-9]([a-zA-Z0-9]?|[\-]?([a-zA-Z0-9])){0,38}'
  repos_regex='[a-zA-Z0-9\-\_]{2,255}'

  if echo "$1" | grep -E "^$user_regex/$repos_regex$" &>/dev/null; then
    # 認証なしAPIでは同一IPアドレスからのリクエスト数に制限がある
    #LATEST_VERSION=$(curl -s "https://api.github.com/repos/$1/releases/latest" | grep -oP '"tag_name": "v?\K[^"]+')  # https://perldoc.perl.org/perlre#%5CK
    #echo "$LATEST_VERSION"
    # リダイレクトURLを取得してバージョン番号を抽出
    LATEST_VERSION=$(curl -w "%{redirect_url}" -s -o /dev/null "https://github.com/$1/releases/latest" | grep -oP '\d+\.\d+\.\d+$')
    echo "$LATEST_VERSION"
  else
    error "Invalid repository name: $1"
    return 1
  fi

  return 0
}

# Function to install the 'gum' utility, which is used for interactive shell scripts.
install_gum() {
  info "Start: ${FUNCNAME[0]}"

  if is_gum_available; then
    info "gum already installed."

    if [ ! -f "$ZSH_COMPLETIONS_DIR/_gum" ]; then
      info "Install zsh completions."
      mkdir -p "$ZSH_COMPLETIONS_DIR"
      gum completion zsh >"$ZSH_COMPLETIONS_DIR/_gum"
    fi

    return 0
  fi

  if cmd_exists apt; then
    if [ -n "${TERMUX_VERSION:-}" ]; then
      # termux
      pkg install gum -y
    else
      # ubuntu debian
      sudo mkdir -p /etc/apt/keyrings
      curl -fsSL https://repo.charm.sh/apt/gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/charm.gpg
      echo "deb [signed-by=/etc/apt/keyrings/charm.gpg] https://repo.charm.sh/apt/ * *" | sudo tee /etc/apt/sources.list.d/charm.list
      dots_apt_get update && dots_apt_get install gum -y || return $?
    fi

  elif cmd_exists dnf; then
    # fedora
    echo '[charm]
    name=Charm
    baseurl=https://repo.charm.sh/yum/
    enabled=1
    gpgcheck=1
    gpgkey=https://repo.charm.sh/yum/gpg.key' | sudo tee /etc/yum.repos.d/charm.repo >/dev/null

    sudo rpm --import https://repo.charm.sh/yum/gpg.key

    sudo dnf install gum

  elif cmd_exists pacman; then
    # arch
    sudo pacman -S gum --noconfirm
  fi

  # zsh completions
  if is_gum_available; then
    info "gum installation completed."

    info "Install zsh completions."

    mkdir -p "$ZSH_COMPLETIONS_DIR"
    gum completion zsh >"$ZSH_COMPLETIONS_DIR/_gum"

    info "Installed zsh completions."
  else
    error "gum installation failed."
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

is_gum_available() {
  [[ "${TERMUX_VERSION:-}" != *googleplay* ]] && command -v gum &>/dev/null
}

remove_zcompdump() {
  info "Start: ${FUNCNAME[0]}"

  ZCOMPDUMP_FILE="$CACHE_HOME/zsh/.zcompdump"
  if [ -f "$ZCOMPDUMP_FILE" ]; then
    rm "$ZCOMPDUMP_FILE"
    info "removed .zcompdump file"
  else
    info "no .zcompdump file found."
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

###################################################
# shells
###################################################
#--------------------------------------------------
# bash
#--------------------------------------------------

# setup_bash() {
#   info "Start: ${FUNCNAME[0]}"
#
#   cp "$HOME"/.bashrc{,.bk}
#   cp "$HOME"/.bash_aliases{,.bk}
#   cp "$SCRIPT_DIR"/config/bash/.bashrc "$HOME"
#   cp "$SCRIPT_DIR"/config/bash/.bash_aliases "$HOME"
#
#   [ -f /bin/bash ] && bash_path=/bin/bash
#
#   if grep "$bash_path" /etc/shells && [ "$SHELL" = "$bash_path" ]; then
#     CURRENT_USER=$(id -u -n)
#     sudo chsh "$CURRENT_USER" -s "$bash_path"
#     info "changed to bash"
#   fi
#
#   info "End: ${FUNCNAME[0]}"
#   return 0
# }

#--------------------------------------------------
# zsh
#--------------------------------------------------

setup_zsh() {
  info "Start: ${FUNCNAME[0]}"

  info 'sudo required'
  info "echo 'ZDOTDIR=\$HOME/.config/zsh' > /etc/zshenv"
  sudo sh -c "echo 'ZDOTDIR=\$HOME/.config/zsh' > /etc/zshenv"
  [ -f /etc/zsh/zshenv ] && ! grep 'ZDOTDIR=' /etc/zsh/zshenv &>/dev/null && sudo sh -c "echo 'ZDOTDIR=\$HOME/.config/zsh' >> /etc/zsh/zshenv"

  # config
  set_config zsh
  mkdir -p "$ZSH_COMPLETIONS_DIR" "$(dirname "$ZSH_HISTORY_FILE")"

  # zsh-completions
  zcpath="$DATA_HOME/zsh-completions"
  [ ! -d "$zcpath" ] && git clone https://github.com/zsh-users/zsh-completions.git "$zcpath"

  # shell environment
  [ -f /bin/zsh ] && zsh_path=/bin/zsh

  if cmd_exists brew; then
    zsh_path="$(brew --prefix)/bin/zsh"
  fi

  if ! grep "$zsh_path" /etc/shells &>/dev/null; then
    echo "$zsh_path" | sudo tee -a /etc/shells
  fi

  echo "zsh_path: $zsh_path"
  CURRENT_USER=$(id -u -n)

  # check if zsh is already set as the default shell
  if [ "$SHELL" = "$zsh_path" ]; then
    info "Already set to zsh"
    return 0
  fi

  # macOS
  if [ "$(uname)" == "Darwin" ] && [ "$SHELL" = /bin/zsh ]; then
    info "Already set to zsh (macOS default)"
    return 0
  fi

  info "Change shell to zsh"
  sudo chsh "$CURRENT_USER" -s "$zsh_path"

  info "End: ${FUNCNAME[0]}"
  return 0
}

###################################################
# installation
###################################################

#--------------------------------------------------
# Visual Studio Code
#--------------------------------------------------

install_vscode() {
  info "Start: ${FUNCNAME[0]}"

  # check already installed
  if cmd_exists code; then
    info -cn "Visual Studio Code already installed."
    info "End: ${FUNCNAME[0]}"
    return 0
  fi

  # install
  bash "$SCRIPT_DIR"/assets/scripts/desktop/install-vscode.sh || return $?
  bash "$SCRIPT_DIR"/config/Code/User/apply.sh || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Google Chrome
#--------------------------------------------------

install_chrome() {
  info "Start: ${FUNCNAME[0]}"

  # check already installed
  if cmd_exists google-chrome; then
    info -cn "google-chrome already installed."
    info "End: ${FUNCNAME[0]}"
    return 0
  fi

  # install
  bash "$SCRIPT_DIR"/assets/scripts/desktop/install-chrome.sh || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# CopyQ
#--------------------------------------------------

install_copyq() {
  info "Start: ${FUNCNAME[0]}"

  # check already installed
  if cmd_exists copyq; then
    info "copyq already installed."
    return 0
  fi

  # install
  if cmd_exists apt; then
    sudo add-apt-repository --yes ppa:hluk/copyq
    dots_apt_get update || return $?
    dots_apt_get install copyq -y || return $?
  elif cmd_exists dnf; then
    sudo dnf install copyq -y
  elif cmd_exists pacman; then
    sudo pacman -S copyq --noconfirm
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# starship.rs
#--------------------------------------------------

install_or_update_starship() {
  info "Start: ${FUNCNAME[0]}"

  mkdir -p "$HOME/.local/bin"
  curl -sS https://starship.rs/install.sh | sh -s -- -b "$HOME/.local/bin" -y

  set_config starship

  "$HOME"/.local/bin/starship preset nerd-font-symbols --force -o "$CONFIG_HOME"/starship/nerd.toml

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# fzf
#--------------------------------------------------

install_fzf_via_git() {
  info "Start: ${FUNCNAME[0]}"

  [ ! -d ~/.fzf ] && git clone --depth=1 https://github.com/junegunn/fzf.git ~/.fzf
  (yes || true) | ~/.fzf/install

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# nvm
#--------------------------------------------------

# install_nvm() {
#   info "Start: ${FUNCNAME[0]}"
#
#   local LATEST_VERSION
#   LATEST_VERSION=$(get_github_latest_version 'nvm-sh/nvm') &&
#     curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v${LATEST_VERSION}/install.sh | bash
#
#   install_node_by_nvm
#
#   info "End: ${FUNCNAME[0]}"
#   return 0
# }

# install_node_by_nvm() {
#   info "Start: ${FUNCNAME[0]}"
#
#   XDG_CONFIG_HOME="$CONFIG_HOME"
#   if [ -d "$HOME/.nvm" ]; then
#     export NVM_DIR="$HOME/.nvm"
#     [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh" # This loads nvm
#   fi
#   if [ -d "$HOME/.config/nvm" ]; then
#     export NVM_DIR="$HOME/.config/nvm"
#     [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh" # This loads nvm
#   fi
#
#   if [ -s "${HOMEBREW_PREFIX-}/opt/nvm/nvm.sh" ]; then
#     export NVM_DIR="$HOME/.config/nvm"
#     mkdir -p "$NVM_DIR"
#     \. "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" # This loads nvm
#   fi
#
#   nvm -v
#   nvm install --lts --latest-npm
#
#   info "End: ${FUNCNAME[0]}"
#   return 0
# }

#--------------------------------------------------
# FNM
#--------------------------------------------------

install_fnm() {
  info "Start: ${FUNCNAME[0]}"

  curl -fsSL https://fnm.vercel.app/install | bash
  install_node_by_fnm

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_node_by_fnm() {
  info "Start: ${FUNCNAME[0]}"

  # fnm
  FNM_PATH="$DATA_HOME/fnm"
  if [ -d "$FNM_PATH" ]; then
    export PATH="$DATA_HOME/fnm:$PATH"
    eval "$(fnm env)"
  fi

  mkdir -p "$ZSH_COMPLETIONS_DIR"
  fnm completions --shell zsh >"$ZSH_COMPLETIONS_DIR/_fnm"

  fnm --version
  fnm install --lts

  install_npm_global_packages

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# npm global packages
#--------------------------------------------------

install_npm_global_packages() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists npm; then
    # tree-sitter-cli uses an install script to download its platform binary.
    # Limit npm's approval to this reviewed package instead of allowing all
    # global install scripts.
    npm install -g --allow-scripts=tree-sitter-cli tree-sitter-cli || return $?
    if ! cmd_exists tree-sitter; then
      error 'tree-sitter-cli was installed, but the tree-sitter command was not found.'
      return 1
    fi
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Zed editor
#--------------------------------------------------

install_zed() {
  info "Start: ${FUNCNAME[0]}"

  if [ "$(uname)" == "Linux" ]; then
    curl -f https://zed.dev/install.sh | sh || return $?
    if ! cmd_exists zed; then
      error 'Zed installation completed without providing the zed command.'
      return 1
    fi
  fi

  set_config zed

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# HackGen font
#--------------------------------------------------

install_hackgen() {
  info "Start: ${FUNCNAME[0]}"

  local LATEST_VERSION
  LATEST_VERSION=$(get_github_latest_version 'yuru7/HackGen')
  if [ -z "$LATEST_VERSION" ]; then
    error 'yuru7/HackGen latest version not found'
    return 1
  fi
  debug "$LATEST_VERSION"

  [ ! -f "$CACHE_DIR/HackGen_NF_v${LATEST_VERSION}.zip" ] &&
    curl -Lo "$CACHE_DIR/HackGen_NF_v${LATEST_VERSION}.zip" "https://github.com/yuru7/HackGen/releases/download/v${LATEST_VERSION}/HackGen_NF_v${LATEST_VERSION}.zip"

  unzip -o "$CACHE_DIR/HackGen_NF_v${LATEST_VERSION}.zip" -d "$CACHE_DIR"

  [ ! -d "$CACHE_DIR/HackGen_NF" ] &&
    mv "$CACHE_DIR/HackGen_NF_v${LATEST_VERSION}" "$CACHE_DIR/HackGen_NF"

  [ ! -d "$DATA_HOME"/fonts/HackGen_NF ] &&
    mv "$CACHE_DIR/HackGen_NF" "$DATA_HOME"/fonts/

  if [ "${TERMUX_VERSION:-0}" = 0 ]; then
    if ! cmd_exists fc-cache; then
      error 'fc-cache command not found. Please install fontconfig.'
      return 1
    fi

    info -ny 'Updating the HackGen font cache...'
    if ! fc-cache -f "$DATA_HOME/fonts"; then
      error 'Failed to update the user font cache for HackGen.'
      return 1
    fi
    success 'succeeded!'
  else
    [ -f "$DATA_HOME"/fonts/HackGen35ConsoleNF-Regular.ttf ] && cp -f "$DATA_HOME"/fonts/HackGen35ConsoleNF-Regular.ttf ~/.termux/font.ttf
    [ -f "$DATA_HOME"/fonts/HackGen_NF/HackGen35ConsoleNF-Regular.ttf ] && cp -f "$DATA_HOME"/fonts/HackGen_NF/HackGen35ConsoleNF-Regular.ttf ~/.termux/font.ttf
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# M PLUS 2 font
#--------------------------------------------------

install_mplus2() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR"/assets/scripts/desktop/install-mplus2-font.sh || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Google Chrome font settings
#--------------------------------------------------

set_chrome_fonts() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR"/assets/scripts/desktop/set-chrome-fonts.sh "${1:-}" || true

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# terminator
#--------------------------------------------------

# setup_terminator() {
#   info "Start: ${FUNCNAME[0]}"
#
#   cp -r "$SCRIPT_DIR"/config/terminator "$CONFIG_HOME"
#
#   info "End: ${FUNCNAME[0]}"
#   return 0
# }

#--------------------------------------------------
# apt-get
#--------------------------------------------------

install_apt_package() {
  info "Start: ${FUNCNAME[0]}"

  local DPKG_ARCH
  DPKG_ARCH="$(dpkg --print-architecture)"

  dots_apt_get update || return $?
  install_apt_packages_from_file "$SCRIPT_DIR/assets/txt/apt-basic-packages.txt"

  # Get the current Ubuntu version
  ubuntu_version=$(lsb_release -r | awk '{print $2}')

  # Check if the version is 24.04 or higher
  if [[ "$(echo -e "$ubuntu_version\n24.04" | sort -V | head -n 1)" == "24.04" ]]; then
    info "Ubuntu is 24.04 or higher."
    install_apt_packages_from_file "$SCRIPT_DIR/assets/txt/apt-packages-latest.txt"
  else
    info "Ubuntu is lower than 24.04."
    install_apt_packages_from_file "$SCRIPT_DIR/assets/txt/apt-packages.txt"
    install_apt_packages_from_file "$SCRIPT_DIR/assets/txt/apt-packages-ubuntu2204.txt"
  fi

  # .local install
  mkdir -p ~/.local/bin
  [ ! -f ~/.local/bin/bat ] && ln -s /usr/bin/batcat ~/.local/bin/bat
  [ ! -f ~/.local/bin/fd ] && ln -s /usr/bin/fdfind ~/.local/bin/fd

  # dust (debian_revisionが -1 とは限らないが決め打ち。NGならsnapかbrewで)
  if ! cmd_exists snap && ! cmd_exists dust; then
    notice 'snap command not found. Install dust by deb file.'
    local LATEST_VERSION
    LATEST_VERSION=$(get_github_latest_version 'bootandy/dust')
    case "$DPKG_ARCH" in
    amd64)
      ([ ! -f "$CACHE_DIR/du-dust_${LATEST_VERSION}-1_amd64.deb" ] &&
        wget -P "$CACHE_DIR" "https://github.com/bootandy/dust/releases/download/v${LATEST_VERSION}/du-dust_${LATEST_VERSION}-1_amd64.deb") || error "dust.deb not found"
      dots_apt_get install -y "$CACHE_DIR/du-dust_${LATEST_VERSION}-1_amd64.deb" || return $?
      ;;
    arm64)
      # dust does not publish an arm64 .deb; install the prebuilt tarball instead.
      local DUST_TARBALL="dust-v${LATEST_VERSION}-aarch64-unknown-linux-gnu.tar.gz"
      ([ ! -f "$CACHE_DIR/$DUST_TARBALL" ] &&
        wget -P "$CACHE_DIR" "https://github.com/bootandy/dust/releases/download/v${LATEST_VERSION}/${DUST_TARBALL}") || error "dust tarball not found"
      tar -xzf "$CACHE_DIR/$DUST_TARBALL" -C "$CACHE_DIR"
      sudo install "$CACHE_DIR/dust-v${LATEST_VERSION}-aarch64-unknown-linux-gnu/dust" /usr/local/bin/dust
      ;;
    *)
      warning "No prebuilt dust package for architecture $DPKG_ARCH. Skipping dust installation."
      ;;
    esac
  fi

  # fastfetch
  if ! cmd_exists fastfetch; then
    info 'install fastfetch'
    sudo add-apt-repository --yes ppa:zhangsongcui3371/fastfetch
    dots_apt_get update || return $?
    dots_apt_get install -y fastfetch || return $?
  fi

  # pre Ubuntu 22.04
  # eza
  if ! cmd_exists eza; then
    info 'install eza'
    sudo mkdir -p /etc/apt/keyrings
    wget -qO- https://raw.githubusercontent.com/eza-community/eza/main/deb.asc | sudo gpg --dearmor -o /etc/apt/keyrings/gierens.gpg --yes
    echo "deb [signed-by=/etc/apt/keyrings/gierens.gpg] http://deb.gierens.de stable main" | sudo tee /etc/apt/sources.list.d/gierens.list
    sudo chmod 644 /etc/apt/keyrings/gierens.gpg /etc/apt/sources.list.d/gierens.list
    dots_apt_get update || return $?
    dots_apt_get install -y eza || return $?
  fi

  # git-delta
  if ! cmd_exists delta; then
    info 'install git-delta'
    local LATEST_VERSION
    LATEST_VERSION=$(get_github_latest_version 'dandavison/delta')
    [ ! -f "$CACHE_DIR/git-delta_${LATEST_VERSION}_${DPKG_ARCH}.deb" ] &&
      curl -Lo "$CACHE_DIR/git-delta_${LATEST_VERSION}_${DPKG_ARCH}.deb" "https://github.com/dandavison/delta/releases/latest/download/git-delta_${LATEST_VERSION}_${DPKG_ARCH}.deb"
    dots_apt_get install -y "$CACHE_DIR/git-delta_${LATEST_VERSION}_${DPKG_ARCH}.deb" || return $?
  fi

  # bottom
  if ! cmd_exists bottom; then
    info 'install bottom'
    local LATEST_VERSION
    LATEST_VERSION=$(get_github_latest_version 'ClementTsang/bottom')
    [ ! -f "$CACHE_DIR/bottom_${LATEST_VERSION}-1_${DPKG_ARCH}.deb" ] &&
      curl -Lo "$CACHE_DIR/bottom_${LATEST_VERSION}-1_${DPKG_ARCH}.deb" "https://github.com/ClementTsang/bottom/releases/download/${LATEST_VERSION}/bottom_${LATEST_VERSION}-1_${DPKG_ARCH}.deb"
    dots_apt_get install -y "$CACHE_DIR/bottom_${LATEST_VERSION}-1_${DPKG_ARCH}.deb" || return $?
  fi

  # set config
  apps=(
    bat
    eza
    fastfetch
    ripgrep
  )

  for app in "${apps[@]}"; do
    set_config "$app"
  done

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# brew
#--------------------------------------------------

install_homebrew() {
  info "Start: ${FUNCNAME[0]}"

  # install requirements
  # https://docs.brew.sh/Homebrew-on-Linux#requirements
  if cmd_exists apt; then
    dots_apt_get update || return $?
    dots_apt_get install -y build-essential procps curl file git || return $?
  elif cmd_exists dnf; then
    # Explicit packages work with both DNF4 and DNF5 and do not depend on
    # package-group metadata being available in minimal Fedora containers.
    sudo dnf install -y gcc gcc-c++ make procps-ng curl file git
    sudo dnf install -y wget util-linux-user # for chsh
  elif cmd_exists pacman; then
    sudo pacman -S base-devel procps-ng curl file git --noconfirm
  fi

  if ! cmd_exists brew; then
    export PATH="/home/linuxbrew/.linuxbrew/bin:$PATH"
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi

  # Linux
  if [ "$(uname)" == "Linux" ]; then
    brew_bin=/home/linuxbrew/.linuxbrew/bin/brew
    test -f $brew_bin && eval "$($brew_bin shellenv)"
    # test -r ~/.bashrc && ! grep 'eval "\$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' ~/.bashrc &>/dev/null && (
    #   echo
    #   echo "eval \"\$($(brew --prefix)/bin/brew shellenv)\""
    # ) >>~/.bashrc
  fi

  # macOS
  if [ "$(uname)" == "Darwin" ]; then
    brew_bin=/opt/homebrew/bin/brew
    test -f $brew_bin && eval "$($brew_bin shellenv)"
  fi

  cd "$SCRIPT_DIR"

  if [ -z "${GITHUB_ACTIONS:-}" ]; then
    # install all
    brew bundle
  else
    # testing
    brew bundle --file=assets/ci/Brewfile
  fi

  # setup apps
  hb_bp="$(brew --prefix)"

  # fzf set up
  if [ -f "$hb_bp"/bin/fzf ]; then
    "$hb_bp"/opt/fzf/install --key-bindings --completion --no-update-rc --no-fish
  else
    install_fzf_via_git
  fi

  # macOS
  if [ "$(uname)" == "Darwin" ]; then
    apps=(
      alacritty
      ghostty
    )

    for app in "${apps[@]}"; do
      set_config "$app"
    done
  fi

  # setup config
  apps=(
    bat
    eza
    fastfetch
    lazygit
    ripgrep
    starship
    yazi
  )

  for app in "${apps[@]}"; do
    set_config "$app"
  done

  starship preset nerd-font-symbols --force -o "$CONFIG_HOME"/starship/nerd.toml

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# snap
#--------------------------------------------------

setup_terminal_package_configs() {
  local apps=(
    alacritty
    ghostty
    lazygit
  )
  local app

  for app in "${apps[@]}"; do
    if cmd_exists "$app"; then
      set_config "$app"
    fi
  done
}

install_snap_package() {
  info "Start: ${FUNCNAME[0]}"

  if ! cmd_exists snap; then
    error 'snap command not found.'
    return 1
  fi

  # snap package list
  snappy_packages="$SCRIPT_DIR"/assets/txt/snap-packages.txt

  if [ "${1:-}" = "--ubuntu-desktop" ]; then
    info "Installing snap packages for Ubuntu Desktop."
    snappy_packages="$SCRIPT_DIR"/assets/txt/snap-desktop-packages.txt
  fi

  # install --classic packages
  awk '!/^#/ && / --classic$/ { sub(/ --classic$/, ""); print }' "$snappy_packages" |
    xargs -r -d '\n' -I{} sudo snap install {} --classic

  # install snap packages
  awk '!/^#/ && !/ --classic$/' "$snappy_packages" |
    xargs -r -d '\n' -n1 sudo snap install

  # The Ubuntu Desktop-only list contains terminal emulators but not bottom.
  if snap list bottom >/dev/null 2>&1; then
    sudo snap connect bottom:mount-observe
    sudo snap connect bottom:hardware-observe
    sudo snap connect bottom:system-observe
    sudo snap connect bottom:process-control
  fi

  # install latest stable rustc and cargo
  if cmd_exists /snap/bin/rustup; then
    /snap/bin/rustup default stable
    #rustup update stable
  fi

  setup_terminal_package_configs

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_desktop_cli_snap() {
  local package="$1"
  local -a options=()
  [ "${2:-}" != --classic ] || options+=(--classic)
  if ! snap list "$package" >/dev/null 2>&1; then
    sudo snap install "$package" "${options[@]}" || return $?
  fi
  if [ "$package" = zellij ]; then
    setup_zellij || return $?
  fi
}

# Run in the caller so each package contributes to the shared batch result.
install_ubuntu_desktop_cli() {
  local package option
  while read -r package option; do
    case "$package" in '' | \#*) continue ;; esac
    run_batch_step "snap $package" install_desktop_cli_snap "$package" "$option"
  done <"$SCRIPT_DIR/assets/txt/snap-desktop-cli-packages.txt"
}

install_ghostty_ubuntu_desktop() {
  info "Start: ${FUNCNAME[0]}"

  case "$(ubuntu_desktop_ghostty_method)" in
  apt)
    local terminal_packages=()
    mapfile -t terminal_packages < <(ubuntu_desktop_apt_terminal_packages)
    info "Installing Alacritty and Ghostty from the official Ubuntu packages."
    dots_apt_get install -y "${terminal_packages[@]}" || return $?
    ;;
  snap)
    info "Installing Alacritty and Ghostty from Snap on Ubuntu releases older than 26.04."
    install_snap_package --ubuntu-desktop || return $?
    ;;
  esac

  setup_terminal_package_configs || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# flatpak
#--------------------------------------------------

install_flatpak() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR/assets/scripts/desktop/flatpak/install-flatpak.sh" || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_flatpak_gimp() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR/assets/scripts/desktop/flatpak/install-gimp.sh" || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_flatpak_pinta() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR/assets/scripts/desktop/flatpak/install-pinta.sh" || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_flatpak_thunderbird() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR/assets/scripts/desktop/flatpak/install-thunderbird.sh" || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_snap_zoom() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR/assets/scripts/desktop/install-zoom.sh" || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# gnome-desktop (interactive setup)
#--------------------------------------------------

setup_desktop_interactive() {
  info "Start: ${FUNCNAME[0]}"

  # set gnome desktop
  "$SCRIPT_DIR"/assets/scripts/desktop/set-gnome-desktop-setup.sh || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# gnome-desktop
#--------------------------------------------------

install_desktop_apt_packages() {
  install_apt_packages_from_file "$SCRIPT_DIR/assets/txt/apt-desktop-packages.txt"
}

install_desktop_entries() {
  "$SCRIPT_DIR"/assets/scripts/desktop/entry/install-desktop-files.sh
}

finalize_gnome_desktop() {
  "$SCRIPT_DIR"/assets/scripts/desktop/set-gnome-desktop-finalize.sh
}

setup_desktop_appearance() {
  set_config gtk-3.0 || return $?
  "$SCRIPT_DIR"/assets/scripts/desktop/set-gnome-desktop-appearance.sh
}

setup_chrome_desktop_fonts() {
  if pgrep -x chrome >/dev/null 2>&1; then
    sudo pkill -x chrome
  fi
  sleep 1
  set_chrome_fonts 'M PLUS 2'
}

# Retained as an internal compatibility wrapper. Ubuntu Desktop runs these as
# separate batch steps so one failed application cannot hide or stop the rest.
setup_desktop() {
  info "Start: ${FUNCNAME[0]}"

  install_desktop_apt_packages || return $?

  # Install Mozc
  install_mozc || return $?

  # Google Chrome
  install_chrome || return $?

  # Visual Studio Code
  install_vscode || return $?

  # LocalSend
  install_localsend || return $?

  # Obsidian
  install_obsidian || return $?

  # RustDesk
  install_rustdesk || return $?

  # Signal
  install_signal || return $?

  # Ulauncher
  install_ulauncher || return $?

  # Zed editor
  install_zed || return $?

  # interactive setup
  # setup_desktop_interactive

  install_desktop_entries || return $?
  finalize_gnome_desktop || return $?
  setup_desktop_appearance || return $?
  install_mplus2 || return $?
  setup_chrome_desktop_fonts || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# rustdesk
#--------------------------------------------------

install_rustdesk() {
  info "Start: ${FUNCNAME[0]}"

  local LATEST_VERSION
  LATEST_VERSION=$(get_github_latest_version 'rustdesk/rustdesk')
  wget -O "$CACHE_DIR/rustdesk-${LATEST_VERSION}-${ARCH}.deb" "https://github.com/rustdesk/rustdesk/releases/download/${LATEST_VERSION}/rustdesk-${LATEST_VERSION}-${ARCH}.deb" || return $?
  dots_apt_get install -y "$CACHE_DIR/rustdesk-${LATEST_VERSION}-${ARCH}.deb" || return $?

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# rustup
#--------------------------------------------------

install_rustup() {
  info "Start: ${FUNCNAME[0]}"

  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  source "$HOME/.cargo/env"
  rustup default stable

  #install_cargo_packages
  info "rustup installation completed."
  info ""
  info "To install typst, execute: "
  info "  cargo install --locked typst-cli"
  info ""
  info "To install yazi, execute: "
  info "  cargo install --locked yazi-fm yazi-cli"
  info ""

  # zsh completions
  mkdir -p "$ZSH_COMPLETIONS_DIR"
  if cmd_exists rustup; then
    # rustup
    rustup completions zsh >"$ZSH_COMPLETIONS_DIR/_rustup"

    # cargo
    rustup completions zsh cargo >"$ZSH_COMPLETIONS_DIR/_cargo"
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_cargo_packages() {
  info "Start: ${FUNCNAME[0]}"

  # cargo install
  if cmd_exists cargo-binstall; then
    info "cargo-binstall already installed."
  else
    info "install cargo-binstall"
    cargo install cargo-binstall --locked
  fi

  # dependencies
  if cmd_exists apt; then
    # for alacritty
    dots_apt_get install -y pkg-config libfreetype6-dev libfontconfig1-dev || return $?

    # for gitui
    dots_apt_get install -y cmake || return $?
  fi

  if [ "${1:-}" = "--binstall" ]; then
    info "Using cargo binstall to install packages. This may take some time.+"

    export CARGO_BINSTALL_TELEMETRY=false

    # Alacritty
    cargo binstall alacritty --no-confirm

    # bat
    cargo binstall bat --no-confirm

    # eza
    cargo binstall eza --no-confirm

    # fd
    cargo binstall fd-find --no-confirm

    # gitui
    cargo binstall gitui --no-confirm

    # jj
    cargo binstall --strategies crate-meta-data jj-cli --no-confirm

    # ripgrep
    cargo binstall ripgrep --no-confirm

    # starship
    cargo binstall starship --no-confirm

    # tokei
    cargo binstall tokei --no-confirm

    # typst
    cargo binstall typst-cli --no-confirm

    # yazi
    cargo binstall yazi-fm yazi-cli --no-confirm
  else
    # Alacritty
    cargo install --locked alacritty

    # bat
    cargo install --locked bat

    # eza
    cargo install --locked eza

    # fd
    cargo install --locked fd-find

    # gitui
    cargo install gitui --locked

    # jj
    cargo install --locked --bin jj jj-cli

    # ripgrep
    cargo install --locked ripgrep

    # starship
    cargo install --locked starship

    # tokei
    cargo install --locked tokei

    # typst
    cargo install --locked typst-cli

    # yazi
    cargo install --force yazi-build
  fi

  setup_jj

  # config
  apps=(
    alacritty
    yazi
  )

  for app in "${apps[@]}"; do
    set_config "$app"
  done

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# neovim
#--------------------------------------------------

build_install_neovim() {
  info "Start: ${FUNCNAME[0]}"

  # neovim
  install_neovim_release || return 1

  mkdir -p "$CONFIG_HOME"/nvim/lua/config/
  mkdir -p "$CONFIG_HOME"/nvim/lua/plugins/

  # a


  # lazygit
  local LATEST_VERSION
  LAZYGIT_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" | grep -Po '"tag_name": "v\K[^"]*')
  curl -Lo lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LAZYGIT_VERSION}_linux_${ARCH_GH}.tar.gz"
  tar xf lazygit.tar.gz lazygit
  sudo install lazygit /usr/local/bin
  rm lazygit lazygit.tar.gz

  # lazygit config
  set_config lazygit

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# lazygit
#--------------------------------------------------

build_install_lazygit() {
  info "Start: ${FUNCNAME[0]}"

  # lazygit
  local LATEST_VERSION
  LAZYGIT_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" | grep -Po '"tag_name": "v\K[^"]*')
  curl -Lo lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LAZYGIT_VERSION}_linux_${ARCH_GH}.tar.gz"
  tar xf lazygit.tar.gz lazygit
  sudo install lazygit /usr/local/bin
  rm lazygit lazygit.tar.gz

  # config
  set_config lazygit

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# LazyVim
#--------------------------------------------------

install_lazyvim() {
  info "Start: ${FUNCNAME[0]}"

  # required
  date_str=$(now_str)
  [ -d "$CONFIG_HOME"/nvim ] &&
    mv "$CONFIG_HOME"/nvim{,.bak"$date_str"}

  # optional but recommended
  [ -d ~/.local/share/nvim ] &&
    mv ~/.local/share/nvim{,.bak"$date_str"}
  [ -d ~/.local/state/nvim ] &&
    mv ~/.local/state/nvim{,.bak"$date_str"}
  [ -d ~/.cache/nvim ] &&
    mv ~/.cache/nvim{,.bak"$date_str"}

  git clone https://github.com/LazyVim/starter "$CONFIG_HOME/nvim"

  rm -rf "$CONFIG_HOME/nvim/.git"

  cp "$SCRIPT_DIR"/config/nvim/lua/config/*.lua "$CONFIG_HOME/nvim/lua/config/"
  cp "$SCRIPT_DIR"/config/nvim/lua/plugins/*.lua "$CONFIG_HOME/nvim/lua/plugins/"
  cp "$SCRIPT_DIR"/config/nvim/lazy-lock.json "$CONFIG_HOME/nvim/"
  cp "$SCRIPT_DIR"/config/nvim/lazyvim.json "$CONFIG_HOME/nvim/"

  #nvim +q

  # lazy
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' 's/\blazy\s*=\s*true\s*,/lazy = false,/' "$CONFIG_HOME/nvim/lua/plugins/colorscheme.lua"
  else
    sed -i 's/\blazy\s*=\s*true\s*,/lazy = false,/' "$CONFIG_HOME/nvim/lua/plugins/colorscheme.lua"
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Mise
#--------------------------------------------------

install_mise() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists apt; then
    dots_apt_get update -y && dots_apt_get install -y gpg sudo wget curl || return $?
    sudo install -dm 755 /etc/apt/keyrings
    wget -qO - https://mise.jdx.dev/gpg-key.pub | gpg --dearmor | sudo tee /etc/apt/keyrings/mise-archive-keyring.gpg 1>/dev/null
    echo "deb [signed-by=/etc/apt/keyrings/mise-archive-keyring.gpg arch=$(dpkg --print-architecture)] https://mise.jdx.dev/deb stable main" | sudo tee /etc/apt/sources.list.d/mise.list
    dots_apt_get update || return $?
    dots_apt_get install -y mise || return $?
  else
    curl https://mise.run | sh
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Mozc
#--------------------------------------------------

install_mozc() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists apt; then
    dots_apt_get install -y ibus-mozc mozc-utils-gui || return $?

    info 'To enable Mozc, add input-source in Settings > Keyboard (Or Region & Language) > Input Sources'
    info 'and select "Japanese (Mozc)".'
    info 'Then, restart ibus with "ibus restart" command.'

    info 'US配列などJIS配列以外のキーボードを使っている場合は、再起動後、GUI設定(Mozc Setup)のキーマップ設定から Hankaku/Zenkaku キー・コマンドの部分を Ctrl+Space などに置換または追加するのがおすすめです'
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# docker
#--------------------------------------------------

install_docker() {
  info "Start: ${FUNCNAME[0]}"

  # check docker command
  if cmd_exists docker; then
    info "docker already installed."
    return 0
  fi

  if cmd_exists apt; then
    if [ -n "${TERMUX_VERSION:-}" ]; then
      # termux
      echo "termux not supported."
    else
      # ubuntu debian
      dots_apt_get update || return $?
      dots_apt_get install ca-certificates curl gnupg || return $?

      sudo install -m 0755 -d /etc/apt/keyrings
      sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
      sudo chmod a+r /etc/apt/keyrings/docker.asc

      # Add the repository to apt sources:
      echo \
        "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
        $(. /etc/os-release && echo "$VERSION_CODENAME") stable" |
        sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
      dots_apt_get update || return $?

      # add docker group
      if ! getent group docker >/dev/null; then
        sudo groupadd docker
      fi

      CURRENT_USER=$(id -u -n)
      sudo usermod -aG docker "$CURRENT_USER"

      # install docker
      dots_apt_get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin || return $?
      sudo systemctl enable docker
      sudo systemctl start docker
    fi
  elif cmd_exists dnf; then
    # fedora

    #sudo dnf remove docker \
    #  docker-client \
    #  docker-client-latest \
    #  docker-common \
    #  docker-latest \
    #  docker-latest-logrotate \
    #  docker-logrotate \
    #  docker-selinux \
    #  docker-engine-selinux \
    #  docker-engine

    # add docker group
    if ! getent group docker >/dev/null; then
      sudo groupadd docker
    fi

    CURRENT_USER=$(id -u -n)
    sudo usermod -aG docker "$CURRENT_USER"

    sudo dnf -y install dnf-plugins-core

    #sudo dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo
    sudo dnf config-manager addrepo --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo

    sudo dnf -y install docker-ce docker-ce-cli containerd.io docker-compose-plugin
    sudo systemctl enable docker
    sudo systemctl start docker
  elif cmd_exists pacman; then
    # arch

    # add docker group
    if ! getent group docker >/dev/null; then
      sudo groupadd docker
    fi

    CURRENT_USER=$(id -u -n)

    sudo usermod -aG docker "$CURRENT_USER"
    sudo pacman -S docker docker-compose --noconfirm
    sudo systemctl enable docker
    sudo systemctl start docker
  fi

  # print version
  if cmd_exists docker; then
    info 'docker --version'
    docker --version

    info 'docker compose version'
    docker compose version
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# lazydocker
#--------------------------------------------------

install_lazdocker() {
  info "Start: ${FUNCNAME[0]}"

  curl https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh | bash

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# localsend
#--------------------------------------------------

install_localsend() {
  info "Start: ${FUNCNAME[0]}"

  # check localsend command
  if cmd_exists localsend_app; then
    info "LocalSend already installed."
    return 0
  fi

  if cmd_exists apt; then
    # Install Localsend
    bash "$SCRIPT_DIR"/assets/scripts/desktop/install-localsend.sh || return $?
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Obsidian
#--------------------------------------------------

install_obsidian() {
  info "Start: ${FUNCNAME[0]}"

  # check obsidian command
  if cmd_exists obsidian; then
    info "Obsidian already installed."
    return 0
  fi

  if cmd_exists apt; then
    bash "$SCRIPT_DIR"/assets/scripts/desktop/install-obsidian.sh || return $?
  else
    error 'APT is required to install Obsidian on this platform.'
    return 1
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Signal Desktop
#--------------------------------------------------

install_signal() {
  info "Start: ${FUNCNAME[0]}"

  # check signal-desktop command
  if cmd_exists signal-desktop; then
    info "Signal Desktop already installed."
    return 0
  fi

  if cmd_exists apt; then
    # Install Signal Desktop
    bash "$SCRIPT_DIR"/assets/scripts/desktop/install-signal-desktop.sh || return $?
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Ulauncher
#--------------------------------------------------

install_ulauncher() {
  info "Start: ${FUNCNAME[0]}"

  # check ulauncher command
  if cmd_exists ulauncher; then
    info "Ulauncher already installed."
    return 0
  fi

  if cmd_exists apt; then
    # Install Ulauncher
    bash "$SCRIPT_DIR"/assets/scripts/desktop/install-ulauncher.sh || return $?
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# waydroid
#--------------------------------------------------

install_waydroid() {
  info "Start: ${FUNCNAME[0]}"

  # check waydroid command
  if cmd_exists waydroid; then
    info "waydroid already installed."
    return 0
  fi

  if cmd_exists apt; then
    # Install pre-requisites
    dots_apt_get install curl ca-certificates -y || return $?

    # Add the Waydroid repository and install
    curl -s https://repo.waydro.id | sudo bash

    # Install Waydroid
    dots_apt_get install waydroid -y || return $?
  elif cmd_exists dnf; then
    sudo dnf install waydroid -y
    return 0
  elif cmd_exists pacman; then
    info "See https://wiki.archlinux.org/title/Waydroid"
  fi

  # enable and start the Waydroid service
  sudo systemctl enable --now waydroid-container

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# claude code
#--------------------------------------------------

install_claude_code() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists claude-code; then
    info "claude-code already installed."
    return 0
  fi

  curl -fsSL https://claude.ai/install.sh | bash

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# devbox
#--------------------------------------------------

install_devbox() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists devbox; then
    info "devbox already installed."
    return 0
  fi

  curl -fsSL https://get.jetify.com/devbox | bash

  if cmd_exists devbox; then
    mkdir -p "$ZSH_COMPLETIONS_DIR"
    devbox completion zsh >"$ZSH_COMPLETIONS_DIR/_devbox"
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

install_devbox_packages() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists devbox; then
    mkdir -p "$DATA_HOME/devbox/global/default"
    cp "$SCRIPT_DIR"/assets/devbox/global/* "$DATA_HOME/devbox/global/default/"
    devbox global install
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# Nix
#--------------------------------------------------

install_nix() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists nix; then
    info "Nix already installed."
    return 0
  fi

  if command -v systemctl >/dev/null 2>&1 &&
    [ "$(ps -p 1 -o comm=)" = "systemd" ]; then
    echo "Installing Nix (multi-user)..."
    sh <(curl -L https://nixos.org/nix/install) --daemon --yes
  else
    echo "Installing Nix (single-user)..."
    sh <(curl -L https://nixos.org/nix/install) --no-daemon --yes
  fi

  if cmd_exists nix; then
    /bin/true
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# uv
#--------------------------------------------------

install_uv() {
  info "Start: ${FUNCNAME[0]}"

  if cmd_exists uv; then
    info "Uv is already installed."
    return 0
  fi

  curl -LsSf https://astral.sh/uv/install.sh | sh

  info "End: ${FUNCNAME[0]}"
  return 0
}

###################################################
# settings
###################################################
#--------------------------------------------------
# backup
#--------------------------------------------------

backup_dir() {
  date_str=$(now_str)

  if [ -e "$1" ]; then
    info "Dir $1 already exists."

    if [ -L "$1" ]; then
      info "Unlink ... "
      unlink "$1"

      return 0
    fi

    info "Rename ... "

    mv "$1"{,.bak"$date_str"}

    info "Renamed to $1.bk$date_str"

    return 0
  fi

  return 0
}

backup_dotfiles() {
  info "Start: ${FUNCNAME[0]}"

  date_str=$(now_str)
  backup_path="$DATA_DIR/backup/$date_str"

  mkdir -p "$backup_path"

  [ -f ~/.bashrc ] && cp ~/.bashrc "$backup_path"
  [ -f ~/.bash_aliases ] && cp ~/.bash_aliases "$backup_path"
  cp -Lr "$CONFIG_HOME"/* "$backup_path"

  info -cn "copied to $backup_path"

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# git
#--------------------------------------------------

setup_git() {
  info "Start: ${FUNCNAME[0]}"

  info "setup git config"

  check_command git

  #cp -r "$SCRIPT_DIR"/config/git "$CONFIG_HOME"
  git_user_name="$(git config user.name || true)"
  git_user_email="$(git config user.email || true)"

  # config
  set_config git

  if [ -z "${GITHUB_ACTIONS:-}" ]; then
    #current_name=$(git config user.name)
    #current_email=$(git config user.email)

    #read -rp "git user.name [$current_name]:" name
    #read -rp "git user.email [$current_email]:" email

    #git config -f ~/.config/git/config user.name "${name:-$current_name}"
    #git config -f ~/.config/git/config user.email "${email:-$current_email}"

    if [ -n "$git_user_name" ]; then
      git config -f ~/.config/git/config user.name "$git_user_name"
    fi

    if [ -n "$git_user_email" ]; then
      git config -f ~/.config/git/config user.email "$git_user_email"
    fi
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# jj
#--------------------------------------------------

setup_jj() {
  info "Start: ${FUNCNAME[0]}"

  info "setup jj config"

  if cmd_exists jj; then
    mkdir -p "$ZSH_COMPLETIONS_DIR"
    jj util completion zsh >"$ZSH_COMPLETIONS_DIR/_jj"
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}
#--------------------------------------------------
# termux
#--------------------------------------------------

setup_termux() {
  info "Start: ${FUNCNAME[0]}"

  "$SCRIPT_DIR"/assets/scripts/setup-termux.sh

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# tmux
#--------------------------------------------------

setup_tmux() {
  info "Start: ${FUNCNAME[0]}"

  # config
  set_config tmux

  # tmux plugin
  TMUX_CONF="$CONFIG_HOME/tmux/conf/plugin.tmux"
  PLUGIN_LINE='set -g @plugin "Morantron/tmux-fingers"'

  if [ "$ARCH" != "x86_64" ]; then
    # commentout
    sed -i.bak "s|^\($PLUGIN_LINE\)|# \1|" "$TMUX_CONF"
  else
    # uncomment
    sed -i.bak "s|^# \(.*$PLUGIN_LINE.*\)|\1|" "$TMUX_CONF"
  fi

  info "End: ${FUNCNAME[0]}"
  return 0
}

#--------------------------------------------------
# zellij
#--------------------------------------------------

setup_zellij() {
  info "Start: ${FUNCNAME[0]}"

  if ! cmd_exists zellij; then
    error 'zellij command not found.'
    return 1
  fi

  # completions
  mkdir -p "$ZSH_COMPLETIONS_DIR"
  zellij setup --generate-completion zsh >"$ZSH_COMPLETIONS_DIR/_zellij"

  # config
  set_config zellij

  info "End: ${FUNCNAME[0]}"
  return 0
}

echo_list() {
  package_manager="${1:-none}"

  local package_managers=("--apt" "--brew" "--flatpak" "--pkg" "--snap")
  if printf '%s\n' "${package_managers[@]}" | grep -qx -- "$package_manager"; then
    # option found
    :
  else
    if is_gum_available; then
      package_manager=$(gum choose -- "${package_managers[@]}")
    else
      echo_allcommand_usage
      exit 1
    fi
  fi

  case "$package_manager" in
  apt | --apt)
    info '# Basic packages'
    sort "$SCRIPT_DIR"/assets/txt/apt-basic-packages.txt | xargs -i echo '- {}'

    info ""
    info '# Packages'
    sort "$SCRIPT_DIR"/assets/txt/apt-packages.txt | xargs -i echo '- {}'
    ;;
  brew | --brew)
    info '# Homebrew packages'
    grep -v ^# "$SCRIPT_DIR"/Brewfile | grep -o "\".*\"" | sort | xargs -I{} -n1 echo '- {}'
    ;;
  flatpak | --flatpak)
    info '# Flatpak applications'
    sort "$SCRIPT_DIR"/assets/txt/flatpak-packages.txt | xargs -I{} -n1 echo '- {}'
    ;;
  snap | --snap)
    info '# Snap packages'
    sort "$SCRIPT_DIR"/assets/txt/snap-packages.txt | xargs -i echo '- {}'
    ;;
  pkg | --pkg)
    info '# Termux pkg packages'
    sort "$SCRIPT_DIR"/assets/txt/pkg-packages.txt | xargs -i echo '- {}'
    ;;
  *)
    error 'No list found. Usage: dots list {--apt|--brew|--flatpak|--pkg|--snap}'
    ;;
  esac

  return 0
}

#--------------------------------------------------
# completion
#--------------------------------------------------

generate_completion() {
  cat "$SCRIPT_DIR/assets/scripts/completions/compdef_dots.zsh"
  exit 0
}

generate_package_completions() {
  info "Start: ${FUNCNAME[0]}"

  bash "$SCRIPT_DIR/assets/scripts/completions/generate-zsh-completions.sh"

  info "End: ${FUNCNAME[0]}"
  return 0
}

###################################################
# dev
###################################################

update_packages() {
  info "Start updating packages"

  bash "$SCRIPT_DIR/assets/scripts/update-packages.sh"

  info "End updating packages"
  return 0
}

#--------------------------------------------------
# Docker
#--------------------------------------------------

docker_test() {
  info "Start docker testing"

  distribution="${1:-}"

  if [ ! -f ./Dockerfile ] || [ ! -d assets ]; then
    info 'Dockerfile not found'
    cd "$SCRIPT_DIR"

    info "cd $SCRIPT_DIR"
  fi

  if [ -z "$distribution" ]; then
    if is_gum_available; then
      distribution=$(gum choose ubuntu ubuntu-22.04 arch fedora)
    else
      info "No distribution found."
      exit 1
    fi
  fi

  bash "$SCRIPT_DIR/assets/scripts/docker-test.sh" "$distribution"

  info "End docker testing"
  return 0
}

#--------------------------------------------------
# THEME
#--------------------------------------------------

get_theme() {
  # get theme
  CONFIG_FILE="$CONFIG_HOME/tmux/script/config.sh"

  # check if config file exists
  if [[ ! -f "$CONFIG_FILE" ]]; then
    error "Error: Config file '$CONFIG_FILE' not found." >&2
    exit 1
  fi

  # get theme value
  theme=$(grep -E '^THEME=' "$CONFIG_FILE" | grep -oE '".*"' || true)

  # check if theme value exists
  if [[ -z "$theme" ]]; then
    error "Error: 'THEME=' not found or has no value in '$CONFIG_FILE'." >&2
    exit 1
  fi

  echo "$theme" | tr -d '"'

  return 0
}

set_theme() {
  value="${1:-}"

  current_theme=$(get_theme)
  info -ny -cb "Current theme: "
  info -cn "$current_theme"

  # check if value is a number
  if [[ "$1" =~ ^[1-9][0-9]*$ ]]; then
    index=$(($1 - 1)) # 1-based → 0-based index

    # check if index is in themes
    if ((index >= 0 && index < ${#themes[@]})); then
      value="${themes[index]}"
      info -ny -cb "Selected theme: "
      info -cn "$value\n"
    else
      error "Error: Invalid theme number." >&2
      return 1
    fi
  fi

  # set a random theme
  #if [[ ${value:-} == "random" ]]; then
  #  # shuf -i 0-15 -n 1
  #  n=$(((RANDOM + RANDOM + RANDOM) % 16))
  #  value="${themes[$n]}"
  #fi

  # check if value is in themes
  if printf '%s\n' "${themes[@]}" | grep -qx -- "$value"; then
    info "$value found."
  else
    if is_gum_available; then
      value=$(gum choose "${themes[@]}")
    else
      # error message
      error "Theme \"$value\" does not exist."

      info "Available themes:"
      i=1
      for theme in "${themes[@]}"; do
        if ((i < 10)); then
          formatted_index="[$i]"
        else
          printf -v formatted_index "[%2d]" "$i"
        fi
        info -cn "$(printf "%6s" "$formatted_index") $theme"
        ((i++))
      done

      exit 1
    fi
  fi

  # set theme
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i "" -e "s/^THEME=.*/THEME=\"${value}\"/" "$CONFIG_HOME/tmux/script/config.sh"
  else
    sed -i "s/^THEME=.*/THEME=\"${value}\"/" "$CONFIG_HOME/tmux/script/config.sh"
  fi

  success -ny "Theme set to "
  info -ny -cn "$value"
  success " successfully.\n"

  # source tmux config
  if tmux has-session 2>/dev/null; then
    info "tmux is running"
    info "source tmux config..."

    if is_gum_available; then
      gum spin -- tmux source-file "$CONFIG_HOME"/tmux/tmux.conf
    else
      tmux source-file "$CONFIG_HOME"/tmux/tmux.conf
    fi

    success "done!"
  else
    info "tmux is NOT running. done."
  fi

  exit 0
}

#--------------------------------------------------
# LANG
#--------------------------------------------------
ZSH_ENV_CONFIG_FILE="$HOME/.config/zsh/rc/02-env.zsh"

set_lang() {
  info -ny -cb "Current LANG: "
  info -cn "$LANG"

  local mode=1
  local new_lang=""

  case "${1:-}" in
  en_US | en_US.UTF-8 | en)
    mode=1
    ;;
  ja_JP | ja_JP.UTF-8 | ja)
    mode=2
    ;;
  C)
    mode=0
    ;;
  *)
    if is_gum_available; then
      value=$(gum choose "en_US.UTF-8" "ja_JP.UTF-8" "C") # TODO: locale -a
      case "${value:-}" in
      "en_US.UTF-8")
        mode=1
        ;;
      "ja_JP.UTF-8")
        mode=2
        ;;
      "C")
        mode=0
        ;;
      esac
    else
      echo "Usage: dots set-lang {en|ja|C}"
      exit 1
    fi
    ;;
  esac

  case "$mode" in
  0)
    new_lang="C"
    ;;
  1)
    # en_US.UTF-8 | en_US.utf8
    new_lang=$(locale -a | rg -i "en_US.UTF-?8" | head -n 1 | sed 's/\(en_US\)\.utf8/\1.UTF-8/I')
    ;;
  2)
    # ja_JP.UTF-8 | ja_JP.utf8
    new_lang=$(locale -a | rg -i "ja_JP.UTF-?8" | head -n 1 | sed 's/\(ja_JP\)\.utf8/\1.UTF-8/I')
    ;;
  *)
    error "Invalid mode: $mode (expected 0, 1, or 2)"
    return 1
    ;;
  esac

  info -ny -cb "Selected LANG: "
  info -cn "$new_lang\n"

  # locale not found
  if [[ -z "$new_lang" ]]; then
    error "No matching locale found for mode $mode."
    return 1
  fi

  # check if config file exists
  if [[ ! -f "$ZSH_ENV_CONFIG_FILE" ]]; then
    error "Config file not found: $ZSH_ENV_CONFIG_FILE"
    return 1
  fi

  # set LANG
  sed -i "s|^export LANG=[^#]*|export LANG=$new_lang|" "$ZSH_ENV_CONFIG_FILE"
  echo "Updated LANG in $ZSH_ENV_CONFIG_FILE to \"$new_lang\""
}

#--------------------------------------------------
# Starship
#--------------------------------------------------

get_starship() {
  # get starship theme
  CONFIG_FILE="$CONFIG_HOME/starship/config.toml"

  # check if config file exists
  if [[ ! -f "$CONFIG_FILE" ]]; then
    error "Error: Config file '$CONFIG_FILE' not found." >&2
    exit 1
  fi

  # get theme value
  theme=multiline
  if [ -L "$CONFIG_FILE" ]; then
    theme=$(readlink "$CONFIG_FILE" | grep -E -o "oneline")
    theme=${theme:-multiline}
  fi

  case "$theme" in
  oneline)
    newname=simple
    ;;
  multiline)
    newname=default
    ;;
  *)
    error "Error: config file was not found or has no value in '$CONFIG_FILE'." >&2
    exit 1
    ;;
  esac

  echo "$newname" | tr -d '"'

  return 0
}

set_starship() {
  value="${1:-}"
  newname="multiline"
  exit_code=0

  current_theme=$(get_starship) || exit_code=$?
  info -ny -cb "Current theme: "
  info -cn "$current_theme"

  starship_config_dir="$CONFIG_HOME/starship/"
  cd "$starship_config_dir"

  case "$value" in
  simple)
    newname=oneline
    ;;
  default)
    newname=multiline
    ;;
  *)
    if is_gum_available; then
      _value=$(gum choose simple default)
      if [[ "$_value" == "simple" ]]; then
        newname=oneline
      elif [[ "$_value" == "default" ]]; then
        newname=multiline
      else
        error "Invalid value: $_value"
        return 1
      fi
    else
      echo "Usage: dots set-starship {simple|default}"
      exit 1
    fi
    ;;
  esac

  if [ -z "$newname" ]; then
    echo "Usage: dots set-starship {simple|default}"
    exit 1
  fi

  ln -sf "$newname.toml" "$starship_config_dir/config.toml" || {
    error "Failed to create symlink for starship config."
    exit 1
  }

  info -ny -cb "Changed to theme: "
  info -cn "$value"

  exit $exit_code
}

#--------------------------------------------------
# Color.opacity
#--------------------------------------------------

get_opacity() {
  # get alacritty config
  ARACRITTY_CONFIG_FILE="$CONFIG_HOME/alacritty/window-opacity.toml"

  # check if config file exists
  if [[ ! -f "$ARACRITTY_CONFIG_FILE" ]]; then
    error "Error: Config file '$ARACRITTY_CONFIG_FILE' not found." >&2
    exit 1
  fi

  alacritty_opacity=$(grep -E '^\s*opacity\s*=' "$ARACRITTY_CONFIG_FILE" | sed -E 's/^\s*opacity\s*=\s*([0-9.]+)/\1/')
  if [[ -z "$alacritty_opacity" ]]; then
    error "Error: 'opacity' not found or has no value in '$ARACRITTY_CONFIG_FILE'." >&2
    exit 1
  fi

  echo "$alacritty_opacity"

  return 0
}

set_opacity() {
  # info "Start: ${FUNCNAME[0]}"

  # Parameter: new opacity value
  local NEW_OPACITY="${1:-}"

  # TTY config file paths
  local ARACRITTY_CONFIG_FILE="$CONFIG_HOME/alacritty/window-opacity.toml"
  local GHOSTTY_CONFIG_FILE="$CONFIG_HOME/ghostty/opacity.conf"

  # Current opacity
  local CURRENT_OPACITY
  CURRENT_OPACITY=$(get_opacity)
  info -ny -cb "Current opacity: "
  info -cn "$CURRENT_OPACITY"
  echo ""

  # validate opacity value
  if [[ "$NEW_OPACITY" =~ ^0(\.[0-0]*[0-9][0-9]*)?$|^1(\.0*)?$ ]]; then
    success "Valid opacity: $NEW_OPACITY"
  else
    if [[ -n "$NEW_OPACITY" ]]; then
      error "Error: Invalid opacity value '$NEW_OPACITY'. Must be between 0.0 and 1.0." >&2
      exit 1
    fi

    # opacity の候補（0.00 ~ 1.00）
    choices=$(
      printf "opacity = %s\n" "$CURRENT_OPACITY"
      seq 1.0 -0.05 0.00 | awk '{ printf "opacity = %.2f\n", $1 }'
    )

    # fzf で選択
    selected_line=$(printf "%s\n" "$choices" | fzf \
      --prompt="Select opacity: " \
      --layout=reverse \
      --border \
      --height=40% \
      --preview="echo '{} will be set as opacity';
echo '[window]\n{}' > \"$ARACRITTY_CONFIG_FILE\";
echo '# background\nbackground-{}' > \"$GHOSTTY_CONFIG_FILE\";" \
      --preview-window=right:50%)

    # 値だけ取り出す
    NEW_OPACITY=$(echo "$selected_line" | awk -F'=' '{print $2}' | xargs)

    # チェック
    if [[ -z "$NEW_OPACITY" ]]; then
      echo "❌ No opacity selected."
      echo "[window]
opacity = ${CURRENT_OPACITY:-0.60}" >"$ARACRITTY_CONFIG_FILE"
      echo "# background
background-opacity = ${CURRENT_OPACITY:-0.60}" >"$GHOSTTY_CONFIG_FILE"
      exit 1
    fi
  fi

  # OSごとの sed 書き換え（バックアップなし）
  if [[ "$(uname)" == "Darwin" ]]; then
    sed -i '' "s/^\s*opacity\s*=\s*[0-9.]\+/opacity = $NEW_OPACITY/" "$ARACRITTY_CONFIG_FILE"
    sed -i '' "s/^\s*background-opacity\s*=\s*[0-9.]\+/background-opacity = $NEW_OPACITY/" "$GHOSTTY_CONFIG_FILE"
  else
    sed -i "s/^\s*opacity\s*=\s*[0-9.]\+/opacity = $NEW_OPACITY/" "$ARACRITTY_CONFIG_FILE"
    sed -i "s/^\s*background-opacity\s*=\s*[0-9.]\+/background-opacity = $NEW_OPACITY/" "$GHOSTTY_CONFIG_FILE"
  fi

  success "✅ opacity set to $NEW_OPACITY in $ARACRITTY_CONFIG_FILE, $GHOSTTY_CONFIG_FILE"
  info "Restart or reload (Ctrl + Shift + R) ghostty to apply the new opacity."

  # info "End: ${FUNCNAME[0]}"

  return 0
}

test_self() {
  info "Start: ${FUNCNAME[0]}"

  get_github_latest_version 'ClementTsang/bottom'
  get_github_latest_version 'dandavison/delta'
  get_github_latest_version 'bootandy/dust'
  get_github_latest_version 'yuru7/HackGen'
  get_github_latest_version 'rustdesk/rustdesk'

  info "End: ${FUNCNAME[0]}"
  return 0
}

# Safety, configuration transaction, and lifecycle modules intentionally load
# after the legacy function definitions so they can provide the current
# implementations while the remaining installer functions are migrated in
# smaller, reviewable pieces.
# shellcheck source=assets/scripts/lib/core.sh
source "$SCRIPT_DIR/assets/scripts/lib/core.sh"
# shellcheck source=assets/scripts/lib/config.sh
source "$SCRIPT_DIR/assets/scripts/lib/config.sh"
# shellcheck source=assets/scripts/lib/lifecycle.sh
source "$SCRIPT_DIR/assets/scripts/lib/lifecycle.sh"
# shellcheck source=assets/scripts/lib/batch.sh
source "$SCRIPT_DIR/assets/scripts/lib/batch.sh"
# shellcheck source=assets/scripts/lib/neovim.sh
source "$SCRIPT_DIR/assets/scripts/lib/neovim.sh"
# shellcheck source=assets/scripts/lib/desktop-inhibit.sh
source "$SCRIPT_DIR/assets/scripts/lib/desktop-inhibit.sh"
# shellcheck source=assets/scripts/lib/apt.sh
source "$SCRIPT_DIR/assets/scripts/lib/apt.sh"
# shellcheck source=assets/scripts/lib/rustdesk.sh
source "$SCRIPT_DIR/assets/scripts/lib/rustdesk.sh"

# Batch installation modes automatically accept their internal prompts. Ubuntu
# Desktop handles its initial notice separately unless --yes was explicit.
# Other commands, including `dots apply`, continue to require confirmation.
enable_batch_install_auto_yes "$@"

###################################################
# main
###################################################

if [ $# -le 0 ]; then
  info -cw "No parameter found."
  echo_allcommand_usage
  echo_each_command_usage
  exit 1
fi

case "$1" in
#--------------------------------------------------
# batch installation
#--------------------------------------------------
i | install)
  package_manager="${2:-}"

  if [ $# -le 1 ]; then
    if is_gum_available; then
      package_managers=("--apt" "--brew" "--flatpak" "--pkg" "--snap" "cancel")
      package_manager=$(gum choose --header="Please select a package manager for batch installation" -- "${package_managers[@]}")

      if [ "$package_manager" = "cancel" ]; then
        info "Canceled."
        exit 0
      fi
    else
      echo_allcommand_usage
      exit 1
    fi
  fi

  case "$package_manager" in
  --apt)
    reset_batch_results
    info "Start installation with apt"
    run_batch_step "check apt" check_command apt
    run_batch_plan \
      install_apt_package install_gum setup_zsh install_fnm \
      build_install_neovim install_lazyvim install_or_update_starship \
      install_fzf_via_git setup_tmux install_hackgen install_rustup \
      setup_git remove_zcompdump echo_completion_message
    info "End installation with apt"
    finish_batch_install
    ;;
  --brew)
    reset_batch_results
    info "Start installation with homebrew"
    run_batch_step install_homebrew install_homebrew
    run_batch_environment_step "refresh Homebrew environment" refresh_homebrew_environment
    run_batch_plan \
      setup_zsh install_node_by_fnm install_lazyvim setup_tmux setup_zellij \
      install_hackgen setup_git setup_jj remove_zcompdump echo_completion_message
    info "End installation with homebrew"
    finish_batch_install
    ;;
  --snap)
    reset_batch_results
    info "Start installation with apt and snap"
    run_batch_step "check apt" check_command apt
    run_batch_step "check snap" check_command snap
    run_batch_plan \
      install_apt_package install_snap_package setup_zsh install_fnm \
      install_lazyvim install_or_update_starship install_fzf_via_git \
      setup_tmux install_hackgen setup_git remove_zcompdump echo_completion_message
    info "End installation with apt and snap"
    finish_batch_install
    ;;
  --flatpak)
    reset_batch_results
    info "Start installation with Flatpak"
    run_batch_dependent_plan install_flatpak \
      install_flatpak_gimp install_flatpak_pinta \
      install_flatpak_thunderbird
    info "End installation with Flatpak"
    finish_batch_install
    ;;
  --pkg)
    reset_batch_results
    run_batch_plan setup_termux remove_zcompdump
    finish_batch_install
    ;;
  --ubuntu-desktop)
    reset_batch_results
    run_batch_step "check apt" check_command apt
    run_batch_step "check snap" check_command snap

    show_ubuntu_desktop_install_notice
    if confirm_unless_explicit_yes "Proceed with Ubuntu Desktop installation?"; then
      info "Starting installation for Ubuntu Desktop..."
    else
      exit 1
    fi

    start_desktop_inhibit

    # interactive desktop setup
    run_batch_step setup_desktop_interactive setup_desktop_interactive

    run_batch_step install_apt_package install_apt_package
    run_batch_step install_ubuntu_desktop_terminals install_ghostty_ubuntu_desktop
    run_batch_dependent_plan install_flatpak \
      install_flatpak_gimp install_flatpak_pinta \
      install_flatpak_thunderbird
    run_batch_step install_snap_zoom install_snap_zoom
    run_batch_step setup_zsh setup_zsh
    #install_claude_code
    run_batch_step install_fnm install_fnm
    install_ubuntu_desktop_cli
    run_batch_dependent_plan build_install_neovim install_lazyvim
    run_batch_plan \
      install_or_update_starship install_fzf_via_git \
      setup_tmux install_hackgen install_rustup
    run_batch_plan setup_git remove_zcompdump

    # Desktop applications and finalization are intentionally separate so a
    # failure is reported without preventing the remaining installations.
    run_batch_plan \
      install_desktop_apt_packages install_mozc install_chrome install_vscode \
      install_localsend install_obsidian install_rustdesk install_signal \
      install_ulauncher install_zed install_desktop_entries \
      finalize_gnome_desktop setup_desktop_appearance install_mplus2 \
      setup_chrome_desktop_fonts

    run_batch_step echo_completion_message echo_completion_message
    info "End installation for Ubuntu Desktop..."
    stop_desktop_inhibit
    finish_batch_install
    ;;
  #--------------------------------------------------
  # individual installation
  #--------------------------------------------------
  apt-packages)
    install_apt_package
    ;;
  cargo-packages)
    install_cargo_packages "${3:-}"
    ;;
  code)
    install_vscode
    ;;
  chrome)
    install_chrome
    ;;
  claude-code)
    install_claude_code
    ;;
  copyq)
    install_copyq
    ;;
  devbox)
    install_devbox
    ;;
  docker)
    install_docker
    ;;
  fnm)
    install_fnm
    ;;
  flatpak)
    install_flatpak
    ;;
  fzf)
    install_fzf_via_git
    ;;
  gum)
    install_gum
    ;;
  gimp)
    install_flatpak_gimp
    ;;
  hackgen)
    install_hackgen
    ;;
  lazydocker)
    install_lazdocker
    ;;
  lazygit)
    build_install_lazygit
    ;;
  lazyvim)
    install_lazyvim
    ;;
  localsend)
    install_localsend
    ;;
  mise)
    install_mise
    ;;
  mozc)
    install_mozc
    ;;
  mplus2)
    install_mplus2
    ;;
  neovim)
    build_install_neovim || exit 1
    install_lazyvim
    ;;
  nix)
    install_nix
    ;;
  # nvm)
  #   install_nvm
  #   ;;
  obsidian)
    install_obsidian
    ;;
  pinta)
    install_flatpak_pinta
    ;;
  rustdesk)
    install_rustdesk
    ;;
  rustdesk-server)
    install_rustdesk_server "${@:3}" || exit $?
    ;;
  rustup)
    install_rustup
    ;;
  signal)
    install_signal
    ;;
  snap-packages)
    install_snap_package
    ;;
  starship)
    install_or_update_starship
    ;;
  thunderbird)
    install_flatpak_thunderbird
    ;;
  ulauncher)
    install_ulauncher
    ;;
  uv)
    install_uv
    ;;
  waydroid)
    install_waydroid
    ;;
  zed)
    install_zed
    ;;
  zoom)
    install_snap_zoom || exit $?
    ;;
  *)
    echo_allcommand_usage
    exit 1
    ;;
  esac
  ;;

#--------------------------------------------------
# binary installation
#--------------------------------------------------
bi | binstall)

  case "${2:-}" in
  cargo-packages)
    install_cargo_packages --binstall
    ;;
  *)
    echo_allcommand_usage
    exit 1
    ;;
  esac

  ;;

#--------------------------------------------------
# setup
#--------------------------------------------------
setup)
  if [ $# -le 1 ]; then
    echo_allcommand_usage
    exit 1
  fi

  case "$2" in
  chrome-fonts)
    set_chrome_fonts "${3:-}"
    ;;
  rustdesk-client)
    setup_rustdesk_client "${@:3}" || exit $?
    ;;
  desktop)
    setup_desktop
    ;;
  git)
    setup_git
    ;;
  jj)
    setup_jj
    ;;
  tmux)
    setup_tmux
    ;;
  zellij)
    setup_zellij
    ;;
  zsh)
    setup_zsh
    ;;
    # terminator)
    #   setup_terminator
    #   ;;
  *)
    echo_allcommand_usage
    exit 1
    ;;
  esac
  ;;

test)
  test_self
  ;;

#--------------------------------------------------
# update all
#--------------------------------------------------
up | update | upgrade)
  warning "'dots $1' is deprecated; use 'dots packages update'."
  update_packages
  ;;

self-update)
  self_update "${@:2}"
  ;;

packages)
  case "${2:-}" in
  update) update_packages ;;
  *) error "Usage: dots packages update"; exit 2 ;;
  esac
  ;;

#--------------------------------------------------
# docker
#--------------------------------------------------
docker)
  if [ $# -le 1 ]; then
    echo_allcommand_usage
    exit 1
  fi

  case "${2:-}" in
  test)
    check_command docker

    docker_test "${3:-}"
    #exit 0
    ;;
  *)
    echo_allcommand_usage
    exit 1
    ;;
  esac
  ;;

#--------------------------------------------------
# clean
#--------------------------------------------------
clean)
  if [ $# -le 1 ]; then
    clean cache
    exit 0
  fi

  case "${2:-}" in
  backup | config | all)
    clean "${2:-}"
    exit 0
    ;;
  *)
    echo_allcommand_usage
    exit 1
    ;;
  esac
  ;;

apply)
  apply_settings "${@:2}"
  ;;
doctor)
  dots_doctor
  ;;
rollback)
  rollback_transaction "${2:-latest}"
  ;;
uninstall)
  uninstall_dotfiles
  ;;
# bash)
#   setup_bash
#   ;;
backup)
  backup_dotfiles
  ;;
ls | list)
  echo_list "${2:-}"
  ;;
help | -h | --help)
  echo_allcommand_usage
  echo_each_command_usage
  exit 0
  ;;
version | -v | --version)
  VERSION=$(cat "$SCRIPT_DIR"/assets/txt/version.txt)
  echo "dotfiles version: $VERSION"
  echo "MIT License (c) 2025–2026 irichu"
  exit 0
  ;;
tmux-theme)
  if [ -z "${2:-}" ]; then
    get_theme
  else
    set_theme "${2:-}"
  fi
  exit 0
  ;;
set-tmux-theme)
  set_theme "${2:-}"
  ;;
set-lang)
  set_lang "${2:-}"
  ;;
starship)
  if [ -z "${2:-}" ]; then
    get_starship
  else
    set_starship "${2:-}"
  fi
  exit 0
  ;;
set-starship)
  set_starship "${2:-}"
  ;;
opacity)
  if [ -z "${2:-}" ]; then
    get_opacity
  else
    set_opacity "${2:-}"
  fi
  exit 0
  ;;
set-opacity)
  set_opacity "${2:-}"
  exit 0
  ;;
completion)
  generate_completion
  ;;
completions)
  generate_package_completions
  ;;
*)
  info -cw "No parameter found."
  echo_allcommand_usage
  echo_each_command_usage
  exit 2
  ;;
esac

success "completed!"
