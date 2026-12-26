#!/bin/bash

# ==============================================================================
# CATEGORY: Package Management
# USAGE: debinstall <file1.deb> [file2.deb ...]
# DESCRIPTION: Installs local .deb packages directly via apt so dependencies resolve before unpacking.
# ==============================================================================
debinstall() {
    if (( $# == 0 )); then
        echo "Usage: debinstall <file1.deb> [file2.deb ...]"
        return 1
    fi

    local -a resolved=()
    local f abs
    for f in "$@"; do
        if [[ ! -f "$f" ]]; then
            echo -e "$(color 196)Error: File not found: $f$(creset)"
            return 1
        fi
        abs="$(realpath "$f")"
        resolved+=("$abs")
    done

    sudo apt install "${resolved[@]}"
}

complete -f -X '!*.deb' debinstall