#!/bin/bash

# ==============================================================================
# CATEGORY: Shortcuts & Aliases
# USAGE: make_it_so  (plus system, nav, disk, and safety aliases)
# DESCRIPTION: Core quality-of-life aliases and working sudo-last-command helper.
# ==============================================================================

# --- SYSTEM & NETWORK DIAGNOSTICS ---
alias speedtest='speedtest-cli --secure'
alias ports='ss -tulnp'
alias mem='free -m -h'

# --- DIRECTORY NAVIGATION ---
alias ls='ls --color=auto'
alias dir='dir --color=auto'
alias vdir='vdir --color=auto'
alias .1='cd ..'
alias .2='cd ../..'
alias .3='cd ../../..'

# --- FILE SYSTEM & DISK MANAGEMENT ---
alias dus='du -shc * 2>/dev/null | sort -hr'
alias disks='lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,MODEL'
alias mkdir='mkdir -pv'
alias path='printf "%s\n" "${PATH//:/$'\''\n'\''}"'

# --- SAFETY NETS (Interactive Prompts) ---
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'

# --- TEXT & CALCULATION FORMATTING ---
# --color=auto keeps colors on screen without injecting ANSI codes into pipes!
alias grep='grep --color=auto'
alias bc='bc -l'

# --- FUN QOL STUFF ---
# Fixed: alias make_it_so='sudo !!' didn't expand !! in Bash because history
# expansion happens before alias expansion. A function using `fc -ln -1` works!
make_it_so() {
    local last_cmd
    last_cmd=$(fc -ln -1 | sed 's/^[[:space:]]*//')
    if [[ -z "$last_cmd" || "$last_cmd" == "make_it_so" ]]; then
        echo "No previous command to re-run with sudo."
        return 1
    fi
    echo -e "$(color 3)Running as root:$(creset) sudo $last_cmd"
    eval "sudo $last_cmd"
}
