#!/bin/bash

# ==============================================================================
# CATEGORY: Text & Notes
# USAGE: fighead [--title|--sub] [-o FILE] [--clip] <text>   (also: title_figlet, subhead_figlet)
# DESCRIPTION: Generates commented FIGlet ASCII section banners (prints to stdout by default, optional file/clipboard output).
# ==============================================================================
fighead() {
    local font="big"
    local prefix="####"
    local out_file=""
    local copy_clip=false

    while [[ "${1:-}" == -* ]]; do
        case "$1" in
            --title|-t) font="big";      prefix="####"; shift ;;
            --sub|-s)   font="standard"; prefix="##";   shift ;;
            --section)  font="big";      prefix="##";   shift ;;
            --font|-f)  font="${2:-standard}"; shift 2 ;;
            --prefix|-p) prefix="${2:-##}"; shift 2 ;;
            -o|--output) out_file="${2:-}"; shift 2 ;;
            --clip|-c)  copy_clip=true; shift ;;
            -h|--help)
                echo "Usage: fighead [--title|--sub|--section] [--font NAME] [--prefix STR] [-o FILE] [--clip] <text>"
                return 0
                ;;
            *) echo "Unknown option: $1"; return 1 ;;
        esac
    done

    local text="$*"
    if [[ -z "$text" ]]; then
        echo "Usage: fighead [--title|--sub] [-o FILE] [--clip] <text>"
        return 1
    fi

    InstallPackageIfNotExist figlet || return 1

    local rendered
    rendered=$(figlet -f "$font" -w 2000 "$text" | sed "s/^/${prefix}/")

    if [[ -n "$out_file" ]]; then
        printf '%s\n' "$rendered" > "$out_file"
        echo -e "$(color 46)Figlet banner written to $out_file$(creset)"
    else
        printf '%s\n' "$rendered"
    fi

    if [[ "$copy_clip" == true ]]; then
        if command -v wl-copy &>/dev/null; then
            printf '%s\n' "$rendered" | wl-copy
            echo -e "$(color 8)(Copied to Wayland clipboard)$(creset)" >&2
        elif command -v xclip &>/dev/null; then
            printf '%s\n' "$rendered" | xclip -selection clipboard
            echo -e "$(color 8)(Copied to X11 clipboard)$(creset)" >&2
        else
            echo -e "$(color 3)Clipboard tool (wl-copy/xclip) not installed.$(creset)" >&2
        fi
    fi
}

# Backward-compatible wrappers (now print to stdout unless -o is passed)
title_figlet() {
    fighead --title "$@"
}

subhead_figlet() {
    fighead --sub "$@"
}
