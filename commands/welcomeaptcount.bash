#!/bin/bash

# ==============================================================================
# CATEGORY: System & Info
# USAGE: welcomeaptcount [--refresh]
# DESCRIPTION: Shows available APT upgrades instantly via cached post-invoke hook.
# ==============================================================================
welcomeaptcount() {
    local cache_file="/var/cache/nanosecond-apt-count"
    local user_cache="${XDG_CACHE_HOME:-$HOME/.cache}/nanosecond-apt-count"
    local aptcount=""

    if [[ "${1:-}" != "--refresh" ]]; then
        if [[ -r "$cache_file" ]]; then
            aptcount=$(tr -dc '0-9' < "$cache_file")
        elif [[ -r "$user_cache" ]] && find "$user_cache" -mmin -60 -print -quit 2>/dev/null | grep -q .; then
            aptcount=$(tr -dc '0-9' < "$user_cache")
        fi
    fi

    # Fallback when the post-invoke hook hasn't populated the cache yet
    if [[ -z "$aptcount" ]]; then
        if command -v apt &>/dev/null; then
            aptcount=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l | tr -dc '0-9')
            mkdir -p "$(dirname "$user_cache")" 2>/dev/null
            printf '%s\n' "${aptcount:-0}" > "$user_cache" 2>/dev/null
        else
            return 0
        fi
    fi

    aptcount="${aptcount:-0}"

    if (( aptcount == 0 )); then
        echo -e "$(color 3)There are no known upgrades available for your system.$(creset)"
    elif (( aptcount == 1 )); then
        echo -e "There is $(bold 11)1 known upgrade$(creset) available for your system.\nType $(color 14)rebash$(creset) to begin the update/upgrade process."
    else
        echo -e "There are $(bold 9)$aptcount known upgrades$(creset) available for your system.\nType $(color 14)rebash$(creset) to begin the update/upgrade process."
    fi
}
