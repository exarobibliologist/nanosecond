# ==============================================================================
# nanosecond - Custom Debian Hybrid Shell Toolkit
# ==============================================================================

# Source global definitions
if [ -f /etc/bash.bashrc ]; then
    # shellcheck disable=SC1091
    . /etc/bash.bashrc
fi

# If not running interactively, don't do anything
case $- in
    *i*) ;;
    *) return ;;
esac

# Dynamically resolve the nanosecond repository root (no hardcoded ~/GIT paths)
export NANOSECOND_DIR
NANOSECOND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export NANOSECOND_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nanosecond"
mkdir -p "$NANOSECOND_CONFIG_DIR/ps1_themes" "$NANOSECOND_CONFIG_DIR/lscolors" 2>/dev/null

# History settings
HISTCONTROL=ignoredups:ignorespace
shopt -s histappend
HISTSIZE=5000
HISTFILESIZE=10000
export HISTTIMEFORMAT="%d/%m/%y %T "

# Defaults
iamme="${USER:-$(whoami)}"
export iamme

# Check window size after each command and update LINES and COLUMNS
shopt -s checkwinsize

# Make less more friendly for non-text input files
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

# Color prompt capability detection
case "$TERM" in
    xterm-color|*-256color|*-direct|alacritty|kitty|foot|wezterm|tmux*|screen*)
        color_prompt=yes
        ;;
esac

force_color_prompt=yes
if [ -n "$force_color_prompt" ]; then
    if [ -x /usr/bin/tput ] && tput setaf 1 >&/dev/null; then
        color_prompt=yes
    else
        color_prompt=
    fi
fi

# ==============================================================================
# Modular Auto-Loader
#   1. lib/*.bash      -> Core helpers (colors, UI prompts, APT/USB/PS1 hooks)
#   2. commands/*.bash -> Interactive commands and aliases
# ==============================================================================
for _ns_file in "$NANOSECOND_DIR"/lib/*.bash; do
    [ -r "$_ns_file" ] && . "$_ns_file"
done

for _ns_file in "$NANOSECOND_DIR"/commands/*.bash; do
    [ -r "$_ns_file" ] && . "$_ns_file"
done
unset _ns_file

# Load LS_COLORS after color library (supports user-selected palette override)
if [ -f "$HOME/.active_lscolors" ]; then
    . "$HOME/.active_lscolors"
elif [ -r "$NANOSECOND_DIR/LSCOLORS" ]; then
    . "$NANOSECOND_DIR/LSCOLORS"
fi

# Load active PS1 theme (safely guarding against legacy $(reset) calls)
if type -t _ps1_load_active &>/dev/null; then
    _ps1_load_active
fi

# Register lazy dynamic PROMPT_COMMAND hooks (stardate, git, exit badge, timer)
if type -t _ns_init_prompt_hooks &>/dev/null; then
    _ns_init_prompt_hooks
fi

# Desktop notification helper for long-running commands: sleep 10; alert
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history|tail -n1|sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

# Load user-specific aliases if present
if [ -f ~/.bash_aliases ]; then
    . ~/.bash_aliases
fi

# Terminal Greeting (skip when NANOSECOND_QUIET=1, e.g., automated checks)
if [ "${NANOSECOND_QUIET:-0}" != "1" ] && type -t welcome &>/dev/null; then
    welcome
fi
