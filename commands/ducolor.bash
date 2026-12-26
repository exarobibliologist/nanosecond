#!/bin/bash

# ==============================================================================
# CATEGORY: Disk & Hardware
# USAGE: ducolor [directory]
# DESCRIPTION: Displays a color-scaled horizontal bar chart of disk usage inside a directory (auto-fits terminal width).
# ==============================================================================
ducolor() {
    local target="${1:-.}"
    if [[ ! -d "$target" ]]; then
        echo -e "$(color 196)Error: '$target' is not a directory.$(creset)"
        return 1
    fi

    local cols="${COLUMNS:-$(tput cols 2>/dev/null || echo 80)}"
    local bar_max=$(( cols - 38 ))
    (( bar_max < 10 )) && bar_max=10

    du -x --max-depth=1 "$target" 2>/dev/null | \
        sort -rn | \
        awk -F'\t' -v maxw="$bar_max" '
            NR == 1 { total = $1; next }
            total > 0 {
                pct = ($1 / total) * 100
                len = int(($1 / total) * maxw + 0.5)
                if (len < 1 && $1 > 0) len = 1
                # Color gradient: green <25%, yellow <60%, red >=60%
                clr = (pct >= 60) ? "\033[1;31m" : (pct >= 25) ? "\033[1;33m" : "\033[1;32m"
                bar = ""
                for (i = 0; i < len; i++) bar = bar "▇"
                # Human-readable size (du reports KiB)
                kb = $1
                if (kb >= 1048576)      h = sprintf("%6.1fG", kb / 1048576)
                else if (kb >= 1024)    h = sprintf("%6.1fM", kb / 1024)
                else                    h = sprintf("%6dK", kb)
                name = $2
                sub(/.*\//, "", name)
                printf " %5.1f%%  %s  %s%-*s\033[0m  %s\n", pct, h, clr, maxw, bar, name
            }
        ' | tac
}
