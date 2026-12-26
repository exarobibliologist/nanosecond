#!/bin/bash
# ==============================================================================
# nanosecond - Truecolor & ANSI-256 Terminal Color Library
#
# Functions:
#   color [args...]      Normal weight (supports: reset | ANSI | HEX | FG BG | R G B | R G B BR BG BB)
#   bold [args...]       Bold weight (same argument formats)
#   dim [args...]        Dim/faint weight
#   italic [args...]     Italic style
#   underline [args...]  Underlined style
#   creset               Reset all SGR attributes (\e[0m) without shadowing /usr/bin/reset!
# ==============================================================================

_ansi_style() {
    local prefix="$1"
    shift

    if [[ $# -eq 1 && "$1" == "reset" ]]; then
        printf '\e[0m'
        return 0
    fi

    # 1. RGB Foreground + Background (6 args)
    if [[ $# -eq 6 ]]; then
        printf '\e[%s38;2;%s;%s;%sm\e[48;2;%s;%s;%sm' "$prefix" "$1" "$2" "$3" "$4" "$5" "$6"
        return 0
    fi

    # 2. RGB Foreground only (3 args)
    if [[ $# -eq 3 ]]; then
        printf '\e[%s38;2;%s;%s;%sm' "$prefix" "$1" "$2" "$3"
        return 0
    fi

    # 3. Hex or ANSI-256 Foreground + Background (2 args)
    if [[ $# -eq 2 ]]; then
        local fg="${1//#/}"
        local bg="${2//#/}"

        if [[ "$fg" =~ ^[0-9a-fA-F]{6}$ && "$bg" =~ ^[0-9a-fA-F]{6}$ ]]; then
            printf '\e[%s38;2;%d;%d;%dm\e[48;2;%d;%d;%dm' "$prefix" \
                "0x${fg:0:2}" "0x${fg:2:2}" "0x${fg:4:2}" \
                "0x${bg:0:2}" "0x${bg:2:2}" "0x${bg:4:2}"
            return 0
        fi

        if [[ "$fg" =~ ^[0-9]+$ ]] && (( fg >= 0 && fg <= 255 )) && \
           [[ "$bg" =~ ^[0-9]+$ ]] && (( bg >= 0 && bg <= 255 )); then
            printf '\e[%s38;5;%sm\e[48;5;%sm' "$prefix" "$fg" "$bg"
            return 0
        fi
    fi

    # 4. Hex or ANSI-256 Foreground only (1 arg)
    if [[ $# -eq 1 ]]; then
        local val="${1//#/}"

        if [[ "$val" =~ ^[0-9a-fA-F]{6}$ ]]; then
            printf '\e[%s38;2;%d;%d;%dm' "$prefix" "0x${val:0:2}" "0x${val:2:2}" "0x${val:4:2}"
            return 0
        fi

        if [[ "$val" =~ ^[0-9]+$ ]] && (( val >= 0 && val <= 255 )); then
            printf '\e[%s38;5;%sm' "$prefix" "$val"
            return 0
        fi
    fi

    return 1
}

color()     { _ansi_style ""   "$@"; }
bold()      { _ansi_style "1;" "$@"; }
dim()       { _ansi_style "2;" "$@"; }
italic()    { _ansi_style "3;" "$@"; }
underline() { _ansi_style "4;" "$@"; }
creset()    { printf '\e[0m'; }
