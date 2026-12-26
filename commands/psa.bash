#!/bin/bash

# ==============================================================================
# CATEGORY: System & Info
# USAGE: psa <search_term>
# DESCRIPTION: Searches running processes cleanly with full command lines and without matching its own grep.
# ==============================================================================
psa() {
    if [[ -z "${1:-}" ]]; then
        echo "Usage: psa <search_term>"
        return 1
    fi

    if command -v pgrep &>/dev/null; then
        pgrep -a -i -f "$1" | grep -v "^$$ "
    else
        local first="${1:0:1}"
        local rest="${1:1}"
        ps -ef | grep -i "[${first}]${rest}"
    fi
}

_psa_completions() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    local procs
    procs=$(ps -A -o comm= | sort -u)
    mapfile -t COMPREPLY < <(compgen -W "$procs" -- "$cur")
}

complete -F _psa_completions psa