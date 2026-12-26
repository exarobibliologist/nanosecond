#!/bin/bash

# ==============================================================================
# CATEGORY: Text & Notes
# USAGE: grimoire [search_term]  |  grimoire --list  |  grimoire add
# DESCRIPTION: Interactive terminal spellbook reader, fuzzy searcher, command copier, and entry writer for your Grimoire.
# ==============================================================================
grimoire() {
    local grim_file="$NANOSECOND_DIR/Grimoire"
    if [[ ! -r "$grim_file" ]]; then
        echo -e "$(color 196)Grimoire not found at $grim_file$(creset)"
        return 1
    fi

    # Subcommand: add a new spell with automatic FIGlet header
    if [[ "${1:-}" == "add" ]]; then
        local title body cmd
        echo -e "$(bold 51)=== Add New Entry to Grimoire ===$(creset)"
        read -r -p "Entry Title (short phrase): " title
        [[ -z "$title" ]] && { echo "Cancelled."; return 0; }

        echo "Enter description lines (type a single '.' on its own line to finish):"
        local desc="" line
        while IFS= read -r line; do
            [[ "$line" == "." ]] && break
            desc+="$line"$'\n'
        done

        read -r -p "Primary command (optional, stored as '#\t<cmd>'): " cmd

        {
            echo ""
            if command -v figlet &>/dev/null; then
                figlet -f standard -w 2000 "$title" | sed 's/^/###/'
            else
                echo "### $title"
            fi
            echo "<!-- title: $title -->"
            echo ""
            printf '%s' "$desc"
            [[ -n "$cmd" ]] && printf '#\t%s\n' "$cmd"
            echo ""
        } >> "$grim_file"

        echo -e "$(color 46)Added '$title' to $grim_file!$(creset)"
        return 0
    fi

    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
        cat <<EOF
Usage:
  grimoire                Browse all Grimoire entries interactively (fzf or numbered menu)
  grimoire <query>        Search all entries (prose + commands) matching <query>
  grimoire --list [query] Print compact table of indexed Grimoire entries
  grimoire add            Append a new spell to Grimoire with a FIGlet header
EOF
        return 0
    fi

    local list_only=false
    if [[ "${1:-}" == "--list" || "${1:-}" == "-l" ]]; then
        list_only=true
        shift
    fi
    local query="$*"

    # Parse Grimoire into structured entries using Python (handles ASCII-art headers gracefully)
    local index_output
    index_output=$(python3 - "$grim_file" "$query" <<'PY'
import re, sys

path = sys.argv[1]
query = sys.argv[2].lower() if len(sys.argv) > 2 else ""

with open(path, encoding="utf-8", errors="replace") as f:
    lines = f.read().splitlines()

entries = []
i = 0
n = len(lines)
while i < n:
    if lines[i].startswith("###") or lines[i].startswith("## "):
        start = i
        lvl = 3 if lines[i].startswith("###") else 2
        prefix = "#" * lvl
        while i < n and lines[i].startswith(prefix):
            i += 1
        body_start = i
        while i < n and not (lines[i].startswith("###") or lines[i].startswith("## ")):
            i += 1
        end = i

        block = lines[start:end]
        body = lines[body_start:end]
        # Extract readable summary from explicit tag or first prose/command line
        title = ""
        for b in body:
            m = re.match(r"<!--\s*title:\s*(.+?)\s*-->", b.strip())
            if m:
                title = m.group(1)
                break
        if not title:
            for b in body:
                s = b.strip()
                if s and not s.startswith("###") and not s.startswith("##"):
                    title = re.sub(r"^#\s*", "", s)[:78]
                    break
        if not title:
            title = f"(Section at line {start + 1})"

        full_text = "\n".join(block).lower()
        if not query or query in full_text:
            entries.append((start + 1, end, title))
    else:
        i += 1

for idx, (s, e, t) in enumerate(entries, 1):
    print(f"{idx}\t{s}\t{e}\t{t}")
PY
)

    if [[ -z "$index_output" ]]; then
        echo -e "$(color 3)No Grimoire entries matched '$query'.$(creset)"
        return 0
    fi

    if [[ "$list_only" == true ]]; then
        echo -e "$(bold 51)=== Grimoire Index${query:+ (filter: $query)} ===$(creset)"
        awk -F'\t' '{ printf "  %3d) [L%-4s] %s\n", $1, $2, $4 }' <<< "$index_output"
        return 0
    fi

    local selected_line=""
    local match_count
    match_count=$(wc -l <<< "$index_output")

    if (( match_count == 1 )); then
        selected_line="$index_output"
    elif command -v fzf &>/dev/null && [[ -t 0 && -t 1 ]]; then
        selected_line=$(fzf --delimiter=$'\t' --with-nth=1,4 --prompt="Grimoire > " --height=70% --reverse \
            --preview="sed -n '{2},{3}p' '$grim_file'" <<< "$index_output")
    else
        echo -e "$(bold 51)=== Grimoire Spells ($match_count matches) ===$(creset)"
        awk -F'\t' '{ printf "  %3d) %s\n", $1, $4 }' <<< "$index_output" | head -n 40
        (( match_count > 40 )) && echo -e "$(color 8)  ... showing first 40 of $match_count matches; pass a more specific query to narrow down.$(creset)"
        local pick
        read -r -p "Select entry number (or 0 to exit): " pick
        [[ -z "$pick" || "$pick" == "0" ]] && return 0
        selected_line=$(awk -F'\t' -v p="$pick" '$1 == p {print; exit}' <<< "$index_output")
    fi

    [[ -z "$selected_line" ]] && return 0

    local s_line e_line
    s_line=$(cut -f2 <<< "$selected_line")
    e_line=$(cut -f3 <<< "$selected_line")

    # Colorized render: ASCII art in cyan, `#\t` commands in bright green, prose normal
    sed -n "${s_line},${e_line}p" "$grim_file" | awk '
        /^###/        { printf "\033[1;36m%s\033[0m\n", $0; next }
        /^##/         { printf "\033[1;33m%s\033[0m\n", $0; next }
        /^#\t/        { printf "\033[1;32m%s\033[0m\n", $0; next }
        /^<!--.*-->$/ { next }
        { print }
    ' | less -R -F -X
}
