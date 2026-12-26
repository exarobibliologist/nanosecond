#!/bin/bash

# ==============================================================================
# CATEGORY: Terminal Aesthetics
# USAGE: swatch [256 | glyphs | test <FG> [BG]]
# DESCRIPTION: Truecolor & ANSI-256 palette explorer, contrast readability tester (with ps1_create syntax), and Unicode glyph checker.
# ==============================================================================
swatch() {
    local sub="${1:-256}"
    shift 2>/dev/null || true

    case "$sub" in
        256|colors)
            echo -e "$(bold 51)=== ANSI 256-Color Chart ===$(creset)\n"
            local i
            echo "Standard (0-15):"
            for (( i = 0; i < 16; i++ )); do
                printf "\e[48;5;%dm %3d \e[0m" "$i" "$i"
                (( i == 7 || i == 15 )) && echo
            done
            echo -e "\n216-Color Cube (16-231):"
            for (( i = 16; i < 232; i++ )); do
                printf "\e[48;5;%dm %3d \e[0m" "$i" "$i"
                (( (i - 15) % 12 == 0 )) && echo
            done
            echo -e "\nGrayscale Ramp (232-255):"
            for (( i = 232; i < 256; i++ )); do
                printf "\e[48;5;%dm %3d \e[0m" "$i" "$i"
                (( (i - 231) % 12 == 0 )) && echo
            done
            echo -e "\n$(color 8)Tip: Test any pair with 'swatch test FF00FF 1A1A2E' or view symbols with 'swatch glyphs'.$(creset)"
            ;;

        glyphs|symbols)
            echo -e "$(bold 51)=== Terminal Font Glyph & Symbol Showcase ===$(creset)"
            echo -e "$(color 8)Copy any symbol that renders cleanly on your system into ps1_create!$(creset)\n"
            cat <<'EOF'
  Box Drawing : ┌ ─ ┐ │ └ ┘ ├ ┤ ┬ ┴ ┼ ╔ ═ ╗ ║ ╚ ╝ ╓ ╟ ╙ ╌ ╍ ╭ ╮ ╰ ╯
  Arrows/Chev : ❯ ❮ » « › ‹ → ← ↑ ↓ ⇒ ⇐ ➔ ➜ ➤ ▸ ▹ ▴ ▾
  Powerline   :            
  Status/Ops  : ✓ ✔ ✗ ✘ ★ ☆ ⚡ ⏱ ⚠ ☢ ☣ ⚙ ⌘ ⌥  λ ∆ Ω ∞ ≈ ≠ ≤ ≥
  Brackets    : [ ] ( ) { } < > ⟨ ⟩ « » ⟦ ⟧ ⟪ ⟫ 【 】
  Blocks/Bars : ░ ▒ ▓ █ ▄ ▀ ▌ ▐ ▁ ▂ ▃ ▄ ▅ ▆ ▇
EOF
            ;;

        test|contrast)
            local fg="${1:-}"
            local bg="${2:-000000}"
            if [[ -z "$fg" ]]; then
                echo "Usage: swatch test <FG_HEX> [BG_HEX]"
                echo "Example: swatch test 00F5FF 140A28"
                return 1
            fi
            python3 - "$fg" "$bg" <<'PY'
import sys

def parse_hex(h):
    h = h.lstrip("#")
    if len(h) != 6:
        raise ValueError(f"Expected 6-char hex, got '{h}'")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)

def rel_lum(r, g, b):
    def chan(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * chan(r) + 0.7152 * chan(g) + 0.0722 * chan(b)

try:
    fr, fg, fb = parse_hex(sys.argv[1])
    br, bg, bb = parse_hex(sys.argv[2])
except ValueError as e:
    print(f"Error: {e}")
    sys.exit(1)

l1, l2 = sorted([rel_lum(fr, fg, fb), rel_lum(br, bg, bb)], reverse=True)
ratio = (l1 + 0.05) / (l2 + 0.05)
grade = "\033[1;32mAAA (Excellent)\033[0m" if ratio >= 7 else \
        "\033[32mAA (Good)\033[0m" if ratio >= 4.5 else \
        "\033[33mAA Large (Borderline)\033[0m" if ratio >= 3 else \
        "\033[1;31mLOW CONTRAST\033[0m"

fg_hex = f"{fr:02X}{fg:02X}{fb:02X}"
bg_hex = f"{br:02X}{bg:02X}{bb:02X}"

print(f"\n  Normal : \033[38;2;{fr};{fg};{fb};48;2;{br};{bg};{bb}m  user@debian:~/nanosecond ❯ ls -la  \033[0m")
print(f"  Bold   : \033[1;38;2;{fr};{fg};{fb};48;2;{br};{bg};{bb}m  user@debian:~/nanosecond ❯ ls -la  \033[0m")
print(f"\n  WCAG Contrast : {ratio:.2f}:1  ({grade})")
print(f"  ps1_create    : color {fg_hex} {bg_hex}   |   bold {fg_hex} {bg_hex}")
print(f"  RGB args      : color {fr} {fg} {fb} {br} {bg} {bb}\n")
PY
            ;;

        -h|--help|help)
            cat <<EOF
Usage: swatch <subcommand>

Subcommands:
  256                  Display full ANSI 256-color chart
  glyphs               Preview box-drawing, Powerline, arrow, & icon glyphs supported by your font
  test <FG> [BG]       Test Hex FG/BG contrast ratio and print copy-paste syntax for ps1_create
EOF
            ;;
        *)
            echo "Unknown subcommand: $sub (try 'swatch --help')"
            return 1
            ;;
    esac
}
