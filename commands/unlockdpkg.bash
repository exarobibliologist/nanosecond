#!/bin/bash

# ==============================================================================
# CATEGORY: Package Management
# USAGE: unlockdpkg
# DESCRIPTION: Safely inspects active APT/dpkg locks, clears stale locks, and runs dpkg --configure -a.
# ==============================================================================
unlockdpkg() {
    local -a lock_files=(
        /var/lib/dpkg/lock-frontend
        /var/lib/dpkg/lock
        /var/lib/apt/lists/lock
        /var/cache/apt/archives/lock
    )

    echo -e "$(bold 51)Checking APT/dpkg lock files...$(creset)"
    local active_holders=""
    local lf
    for lf in "${lock_files[@]}"; do
        [[ -e "$lf" ]] || continue
        if command -v fuser &>/dev/null; then
            local pids
            pids=$(sudo fuser "$lf" 2>/dev/null)
            if [[ -n "$pids" ]]; then
                active_holders+="$lf -> PID(s): $pids"$'\n'
            fi
        elif command -v lsof &>/dev/null; then
            local info
            info=$(sudo lsof -t "$lf" 2>/dev/null)
            if [[ -n "$info" ]]; then
                active_holders+="$lf -> PID(s): $info"$'\n'
            fi
        fi
    done

    if [[ -n "$active_holders" ]]; then
        echo -e "\n$(bold 196)WARNING: Active process(es) are currently holding APT/dpkg locks!$(creset)"
        echo -e "$(color 3)$active_holders$(creset)"
        echo "Removing locks while apt or unattended-upgrades is writing can corrupt dpkg."
        ps -fp $(echo "$active_holders" | grep -oE '[0-9]+' | sort -u | tr '\n' ',') 2>/dev/null || true
        echo ""
        local confirm
        read -r -p "Force-remove locks anyway? (type FORCE to confirm): " confirm
        if [[ "$confirm" != "FORCE" ]]; then
            echo "Aborted cleanly. Wait for the active process to finish and try again."
            return 1
        fi
    fi

    for lf in "${lock_files[@]}"; do
        if [[ -e "$lf" ]]; then
            sudo rm -fv "$lf"
        fi
    done

    echo -e "\n$(color 51)Recovering any half-configured packages...$(creset)"
    sudo dpkg --configure -a
    echo -e "$(color 46)dpkg lock recovery complete.$(creset)"
}
