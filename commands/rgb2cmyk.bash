#!/bin/bash

# ==============================================================================
# CATEGORY: Terminal Aesthetics
# USAGE: colorconv <HEX | R G B>   (also: rgb2cmyk [R G B])
# DESCRIPTION: Converts colors between RGB, Hex, CMYK, and nearest ANSI-256 with a live truecolor swatch.
# ==============================================================================
colorconv() {
    local r g b

    if [[ $# -eq 1 ]]; then
        local hex="${1//#/}"
        if [[ "$hex" =~ ^[0-9a-fA-F]{6}$ ]]; then
            r=$((16#${hex:0:2}))
            g=$((16#${hex:2:2}))
            b=$((16#${hex:4:2}))
        else
            echo "Usage: colorconv <#RRGGBB | R G B>"
            return 1
        fi
    elif [[ $# -eq 3 ]]; then
        r="$1"; g="$2"; b="$3"
    else
        read -r -p "Input Red   (0-255): " r
        read -r -p "Input Green (0-255): " g
        read -r -p "Input Blue  (0-255): " b
    fi

    if ! [[ "$r" =~ ^[0-9]+$ && "$g" =~ ^[0-9]+$ && "$b" =~ ^[0-9]+$ ]] \
       || (( r > 255 || g > 255 || b > 255 )); then
        echo -e "$(color 196)Error: R, G, and B must be integers between 0 and 255.$(creset)"
        return 1
    fi

    # Pure Python calculation avoids bc integer-division bugs and (0,0,0) divide-by-zero
    python3 - "$r" "$g" "$b" <<'PY'
import sys

r, g, b = map(int, sys.argv[1:4])
rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
k = 1.0 - max(rf, gf, bf)
if k >= 1.0:
    c = m = y = 0.0
else:
    c = (1.0 - rf - k) / (1.0 - k)
    m = (1.0 - gf - k) / (1.0 - k)
    y = (1.0 - bf - k) / (1.0 - k)

def snap(v):
    if v < 48: return 0
    if v < 115: return 1
    if v < 155: return 2
    if v < 195: return 3
    if v < 235: return 4
    return 5

ansi256 = 16 + 36 * snap(r) + 6 * snap(g) + snap(b)
hex_str = f"#{r:02X}{g:02X}{b:02X}"
swatch = f"\033[48;2;{r};{g};{b}m        \033[0m"
fg_sample = f"\033[38;2;{r};{g};{b}mSample Text\033[0m"

print(f"Swatch   : {swatch}  {fg_sample}")
print(f"RGB      : {r}, {g}, {b}")
print(f"Hex      : {hex_str}")
print(f"CMYK     : C={c*100:.1f}%  M={m*100:.1f}%  Y={y*100:.1f}%  K={k*100:.1f}%  ({c:.4f}, {m:.4f}, {y:.4f}, {k:.4f})")
print(f"ANSI-256 : {ansi256}")
print(f"PS1 Call : color {hex_str.lstrip('#')}  |  color {r} {g} {b}  |  color {ansi256}")
PY
}

# Backward-compatible alias/wrapper
rgb2cmyk() {
    colorconv "$@"
}
