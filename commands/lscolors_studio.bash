#!/bin/bash

# ==============================================================================
# CATEGORY: Terminal Aesthetics
# USAGE: lscolors_studio [preview|select|edit|reset]
# DESCRIPTION: Truecolor LS_COLORS visual swatch viewer, extension editor, and paired PS1 theme palette switcher.
# ==============================================================================
lscolors_studio() {
    local sub="${1:-preview}"
    local active_link="$HOME/.active_lscolors"
    local user_dir="$NANOSECOND_CONFIG_DIR/lscolors"
    mkdir -p "$user_dir"

    case "$sub" in
        preview|show)
            echo -e "$(bold 51)=== Active LS_COLORS Visual Swatch ===$(creset)\n"
            python3 - "${LS_COLORS:-}" <<'PY'
import sys

raw = sys.argv[1]
if not raw:
    print("LS_COLORS is currently empty.")
    sys.exit(0)

labels = {
    "di": "Directory", "fi": "Normal file", "ln": "Symlink", "pi": "Pipe",
    "so": "Socket", "bd": "Block dev", "cd": "Char dev", "ex": "Executable",
    "su": "Setuid", "sg": "Setgid", "tw": "Sticky+OW", "ow": "Other-writable",
}

entries = [e for e in raw.split(":") if "=" in e]
cols = 3
for i in range(0, len(entries), cols):
    row = []
    for item in entries[i:i+cols]:
        k, v = item.split("=", 1)
        desc = labels.get(k, k)
        sample = f"\033[{v}m {k:<10} \033[0m"
        row.append(f"{sample} {desc:<13}")
    print("  " + "   ".join(row))
PY
            ;;

        select|palette)
            local -a palettes=("$NANOSECOND_DIR/LSCOLORS")
            local f
            for f in "$NANOSECOND_DIR/lscolors_themes"/*.lscolors "$user_dir"/*.lscolors; do
                [[ -r "$f" ]] && palettes+=("$f")
            done

            echo -e "$(bold 51)=== LS_COLORS Palette Selector ===$(creset)\n"
            local i name
            for i in "${!palettes[@]}"; do
                name=$(basename "${palettes[$i]}" .lscolors)
                printf "  %2d) %s\n" "$((i + 1))" "$name"
            done
            echo ""
            local pick
            read -r -p "Select palette number (or 0 to cancel): " pick
            if [[ "$pick" =~ ^[0-9]+$ ]] && (( pick >= 1 && pick <= ${#palettes[@]} )); then
                local chosen="${palettes[$((pick - 1))]}"
                ln -sf "$chosen" "$active_link"
                # shellcheck disable=SC1090
                source "$chosen"
                echo -e "$(color 46)Applied LS_COLORS palette: $(basename "$chosen" .lscolors)$(creset)"
                lscolors_studio preview
            else
                echo "Cancelled."
            fi
            ;;

        edit|add)
            echo -e "$(bold 51)=== Add / Override an LS_COLORS Extension ===$(creset)"
            local ext fg_hex bg_hex
            read -r -p "Extension or key (e.g., *.rs, *.json, di): " ext
            [[ -z "$ext" ]] && return 0
            read -r -p "Foreground hex (e.g., FF5500): " fg_hex
            read -r -p "Optional Background hex (leave blank for none): " bg_hex

            fg_hex="${fg_hex//#/}"
            bg_hex="${bg_hex//#/}"
            if [[ ! "$fg_hex" =~ ^[0-9a-fA-F]{6}$ ]]; then
                echo -e "$(color 196)Invalid foreground hex!$(creset)"
                return 1
            fi

            local sgr="38;2;$((16#${fg_hex:0:2}));$((16#${fg_hex:2:2}));$((16#${fg_hex:4:2}))"
            if [[ -n "$bg_hex" ]]; then
                if [[ ! "$bg_hex" =~ ^[0-9a-fA-F]{6}$ ]]; then
                    echo -e "$(color 196)Invalid background hex!$(creset)"
                    return 1
                fi
                sgr+=";48;2;$((16#${bg_hex:0:2}));$((16#${bg_hex:2:2}));$((16#${bg_hex:4:2}))"
            fi

            printf "Preview: \033[%sm %s \033[0m\n" "$sgr" "$ext"

            local custom_file="$user_dir/custom.lscolors"
            if [[ ! -f "$custom_file" ]]; then
                echo "# User custom LS_COLORS overrides (extends base nanosecond LSCOLORS)" > "$custom_file"
                echo '. "$NANOSECOND_DIR/LSCOLORS"' >> "$custom_file"
            fi
            printf 'export LS_COLORS="${LS_COLORS}:%s=%s"\n' "$ext" "$sgr" >> "$custom_file"
            ln -sf "$custom_file" "$active_link"
            # shellcheck disable=SC1090
            source "$custom_file"
            echo -e "$(color 46)Saved override to $custom_file and applied live!$(creset)"
            ;;

        reset)
            rm -f "$active_link"
            # shellcheck disable=SC1091
            source "$NANOSECOND_DIR/LSCOLORS"
            echo -e "$(color 46)Restored default nanosecond LSCOLORS.$(creset)"
            ;;

        -h|--help|help)
            cat <<EOF
Usage: lscolors_studio <subcommand>

Subcommands:
  preview   Render every active LS_COLORS entry in live truecolor swatches
  select    Switch between default LSCOLORS and paired palettes (cyberpunk, lcars, deus_ex)
  edit      Interactively add or override an extension's truecolor hex style
  reset     Restore default nanosecond LSCOLORS
EOF
            ;;
        *)
            echo "Unknown subcommand: $sub (try 'lscolors_studio --help')"
            return 1
            ;;
    esac
}
