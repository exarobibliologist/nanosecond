#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: mkcd <directory>
# DESCRIPTION: Creates a directory (including parent paths) and immediately cd's into it.
# ==============================================================================
mkcd() {
    if [[ -z "${1:-}" ]]; then
        echo "Usage: mkcd <directory>"
        return 1
    fi
    mkdir -p "$1" && cd "$1" || return 1
}
