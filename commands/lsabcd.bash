#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: lsa|lsb|lsc|lsd [path...]
# DESCRIPTION: Four specialized ls views: alphabetical/extension (lsa), size (lsb), newest (lsc), dirs-only (lsd).
# ==============================================================================

# lsa: Alphabetical / Extension view (columns, hidden files, dirs first)
lsa() {
    ls -hCAgGuX --group-directories-first --color=auto "$@"
}

# lsb: Big view (largest files at top)
lsb() {
    ls -lhSgG --color=auto "$@"
}

# lsc: Chronological view (newest modified at top)
lsc() {
    ls -lhtgG --color=auto "$@"
}

# lsd: Directory-only view (accepts optional target directory)
lsd() {
    local target="${1:-.}"
    if [[ "$target" == "." ]]; then
        ls -d -hCA --color=auto ./*/ 2>/dev/null
    else
        ls -d -hCA --color=auto "${target%/}"/*/ 2>/dev/null
    fi
}