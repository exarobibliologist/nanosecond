#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: catgrapple [-w|--window] <FILE> <SEARCH_TERM>
# DESCRIPTION: Finds every matching line in a file and opens each match directly at its line number in $EDITOR.
# ==============================================================================
_grapple_open_editor() {
    local use_window="$1"
    local line="$2"
    local file="$3"
    local editor="${EDITOR:-nano}"

    if [[ "$use_window" == true && -n "${DISPLAY:-}" ]] && command -v terminator &>/dev/null; then
        terminator -x "$editor" "+$line" "$file"
    else
        "$editor" "+$line" "$file"
    fi
}

catgrapple() {
    local use_window=false
    if [[ "${1:-}" == "-w" || "${1:-}" == "--window" ]]; then
        use_window=true
        shift
    fi

    local file="${1:-}"
    local search_term="${*:2}"

    if [[ -z "$file" || -z "$search_term" ]]; then
        echo "Usage: catgrapple [-w|--window] <FILE> <SEARCH_TERM>"
        return 1
    fi

    if [[ ! -f "$file" ]]; then
        echo -e "$(color 196)Error: File '$file' not found.$(creset)"
        return 1
    fi

    local lines
    lines=$(grep -niF --color=never "$search_term" "$file" | cut -d: -f1)

    if [[ -z "$lines" ]]; then
        echo "No matches found for '$search_term'."
        return 0
    fi

    local i
    for i in $lines; do
        echo -e "Opening match in $(bold 51)$file$(creset) at line $(bold 46)$i$(creset)..."
        _grapple_open_editor "$use_window" "$i" "$file"
        read -r -p "Press Enter for next match (or Ctrl+C to stop)..." < /dev/tty
    done
}

# ==============================================================================
# CATEGORY: File Management
# USAGE: dirgrapple [-w|--window] <DIRECTORY> <SEARCH_TERM>
# DESCRIPTION: Recursively searches a directory and opens each matching line in $EDITOR.
# ==============================================================================
dirgrapple() {
    local use_window=false
    if [[ "${1:-}" == "-w" || "${1:-}" == "--window" ]]; then
        use_window=true
        shift
    fi

    local dir="${1:-}"
    local search_term="${*:2}"

    if [[ -z "$dir" || -z "$search_term" ]]; then
        echo "Usage: dirgrapple [-w|--window] <DIRECTORY> <SEARCH_TERM>"
        return 1
    fi

    if [[ ! -d "$dir" ]]; then
        echo -e "$(color 196)Error: Directory '$dir' not found.$(creset)"
        return 1
    fi

    local matching_files
    matching_files=$(grep -rlFI --color=never "$search_term" "$dir")

    if [[ -z "$matching_files" ]]; then
        echo "No matches found for '$search_term' in '$dir'."
        return 0
    fi

    local file lines i
    while IFS= read -r file; do
        lines=$(grep -niF --color=never "$search_term" "$file" | cut -d: -f1)
        for i in $lines; do
            echo -e "Opening match in $(bold 51)$file$(creset) at line $(bold 46)$i$(creset)..."
            _grapple_open_editor "$use_window" "$i" "$file"
            read -r -p "Press Enter for next match (or Ctrl+C to stop)..." < /dev/tty
        done
    done <<< "$matching_files"
}