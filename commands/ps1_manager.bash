#!/bin/bash

# ==============================================================================
# CATEGORY: Terminal Aesthetics
# USAGE: ps1 [select|create|edit|random|lint|list|preview <name>]
# DESCRIPTION: Unified PS1 theme manager (searchable selector, guided creator, editor, linter, randomizer).
# ==============================================================================

_ps1_dirs() {
    echo "$NANOSECOND_DIR/ps1_themes"
    echo "$NANOSECOND_CONFIG_DIR/ps1_themes"
}

# Collect all .ps1 theme files (user overrides in ~/.config/nanosecond/ps1_themes take precedence by name)
_ps1_collect_themes() {
    local -n _out_arr=$1
    local filter="${2:-}"
    local -A by_name=()
    local -a names=()
    local dir f name

    for dir in "$NANOSECOND_DIR/ps1_themes" "$NANOSECOND_CONFIG_DIR/ps1_themes"; do
        [[ -d "$dir" ]] || continue
        for f in "$dir"/*.ps1; do
            [[ -e "$f" ]] || continue
            name=$(basename "$f" .ps1)
            if [[ -n "$filter" ]] && [[ "${name,,}" != *"${filter,,}"* ]]; then
                continue
            fi
            if [[ -z "${by_name[$name]:-}" ]]; then
                names+=("$name")
            fi
            by_name["$name"]="$f"
        done
    done

    _out_arr=()
    if (( ${#names[@]} > 0 )); then
        local sorted_name
        while IFS= read -r sorted_name; do
            _out_arr+=("${by_name[$sorted_name]}")
        done < <(printf '%s\n' "${names[@]}" | sort -f)
    fi
}

_ps1_active_name() {
    local active="$HOME/.active_ps1"
    if [[ -L "$active" ]]; then
        basename "$(readlink -f "$active")" .ps1
    elif [[ -f "$active" ]]; then
        echo "(custom inline)"
    else
        echo "(none)"
    fi
}

# Safely load ~/.active_ps1, protecting against legacy themes calling $(reset)
_ps1_load_active() {
    local active="$HOME/.active_ps1"
    [[ -f "$active" ]] || return 0
    if grep -q '\$(reset)' "$active" 2>/dev/null; then
        echo -e "$(color 3)Notice: ~/.active_ps1 uses legacy \$(reset). Loading safely with creset (run 'ps1 select' to refresh).$(creset)" >&2
        local patched
        patched=$(sed 's/\$(reset)/$(creset)/g' "$active")
        eval "$patched"
    else
        # shellcheck disable=SC1090
        source "$active"
    fi
}

# Lint a single PS1 string or .ps1 file for unbalanced \[...\] and legacy $(reset)
_ps1_lint_file() {
    local file="$1"
    local text
    text=$(<"$file")
    local issues=()

    if grep -q '\$(reset)' <<< "$text"; then
        issues+=("uses legacy \$(reset) instead of \$(creset)")
    fi

    local ps1_line
    ps1_line=$(grep -E '^[[:space:]]*(export[[:space:]]+)?PS1=' "$file" | head -n 1)
    if [[ -z "$ps1_line" ]]; then
        issues+=("missing PS1= assignment")
    else
        local opens closes
        opens=$(grep -o '\\\[' <<< "$ps1_line" | wc -l)
        closes=$(grep -o '\\\]' <<< "$ps1_line" | wc -l)
        if (( opens != closes )); then
            issues+=("unbalanced escapes: \\[ ($opens) != \\] ($closes)")
        fi
        # Check for $(...) color calls outside \[...\]
        local stripped
        stripped=$(python3 -c '
import re, sys
s = sys.argv[1]
s = re.sub(r"\\\[\\?\$\([^)]+\)\\\]", "", s)
print("UNBRACKETED" if "$(" in s else "")
' "$ps1_line" 2>/dev/null)
        if [[ "$stripped" == "UNBRACKETED" ]]; then
            issues+=("contains \$(...) command substitution outside \\[...\\]")
        fi
    fi

    if (( ${#issues[@]} > 0 )); then
        printf '%s: %s\n' "$(basename "$file")" "$(IFS='; '; echo "${issues[*]}")"
        return 1
    fi
    return 0
}

ps1_lint() {
    local -a themes=()
    _ps1_collect_themes themes

    echo -e "$(bold 51)=== PS1 Theme Linter (${#themes[@]} themes) ===$(creset)"
    if (( ${#themes[@]} == 0 )); then
        echo -e "$(color 3)No themes found.$(creset)"
        return 0
    fi

    python3 - "${themes[@]}" <<'PY'
import os, re, sys

bad = 0
for path in sys.argv[1:]:
    with open(path, encoding="utf-8", errors="replace") as f:
        text = f.read()
    issues = []
    if "$(reset)" in text:
        issues.append("uses legacy $(reset) instead of $(creset)")
    ps1_line = ""
    for line in text.splitlines():
        if re.match(r"^\s*(export\s+)?PS1=", line):
            ps1_line = line
            break
    if not ps1_line:
        issues.append("missing PS1= assignment")
    else:
        opens = ps1_line.count(r"\[")
        closes = ps1_line.count(r"\]")
        if opens != closes:
            issues.append(f"unbalanced escapes: \\[ ({opens}) != \\] ({closes})")
        stripped = re.sub(r"\\\[\\?\$\([^)]+\)\\\]", "", ps1_line)
        if "$(" in stripped:
            issues.append("contains $(...) command substitution outside \\[...\\]")
    if issues:
        print(f"  \033[38;5;196mFAIL\033[0m {os.path.basename(path)}: {'; '.join(issues)}")
        bad += 1

if bad == 0:
    print(f"\033[38;5;46mAll {len(sys.argv) - 1} themes passed!\033[0m")
    sys.exit(0)
else:
    print(f"\n\033[38;5;196m{bad} theme(s) have issues.\033[0m")
    sys.exit(1)
PY
}

ps1_random() {
    local -a themes=()
    _ps1_collect_themes themes "${1:-}"
    if (( ${#themes[@]} == 0 )); then
        echo -e "$(color 196)No matching themes found.$(creset)"
        return 1
    fi

    local picked="${themes[RANDOM % ${#themes[@]}]}"
    local name
    name=$(basename "$picked" .ps1)
    ln -sf "$picked" "$HOME/.active_ps1"
    # shellcheck disable=SC1090
    source "$picked"
    echo -e "$(color 46)Random theme applied:$(creset) $(bold 51)$name$(creset)"
}

ps1_preview() {
    local target="$1"
    local -a themes=()
    _ps1_collect_themes themes "$target"
    if (( ${#themes[@]} == 0 )); then
        echo -e "$(color 196)Theme '$target' not found.$(creset)"
        return 1
    fi
    local theme="${themes[0]}"
    local name
    name=$(basename "$theme" .ps1)
    echo -e "$(bold 51)$name$(creset) $(color 8)($theme)$(creset)"
    (
        # shellcheck disable=SC1090
        source "$theme"
        CURRENT_STARDATE="SD 61400.123456789"
        NS_GIT_STATUS=" git:(main*)"
        NS_EXIT_BADGE="✓"
        NS_CMD_TIME=" ⏱ 3s"
        NS_CONTEXT="[SSH]"
        printf '%s\n' "${PS1@P}"
    )
}

ps1_select() {
    local active_theme="$HOME/.active_ps1"
    local filter="${1:-}"
    local -a themes=()
    _ps1_collect_themes themes "$filter"

    if (( ${#themes[@]} == 0 )); then
        echo -e "$(color 196)No themes found${filter:+ matching '$filter'}.$(creset)"
        return 1
    fi

    local page_size=10
    local current_page=0
    local active_name
    active_name=$(_ps1_active_name)

    while true; do
        local total_themes=${#themes[@]}
        local total_pages=$(( (total_themes + page_size - 1) / page_size ))
        (( current_page >= total_pages )) && current_page=0

        clear 2>/dev/null || true
        echo -e "$(bold 51)=== Terminal Theme Selector (Page $((current_page + 1)) of $total_pages | $total_themes themes${filter:+ | filter: $filter}) ===$(creset)"
        echo -e "$(color 8)Active: $active_name$(creset)\n"

        local start_idx=$(( current_page * page_size ))
        local end_idx=$(( start_idx + page_size ))
        (( end_idx > total_themes )) && end_idx=$total_themes

        local i theme theme_name display_num marker preview
        for (( i = start_idx; i < end_idx; i++ )); do
            theme="${themes[$i]}"
            theme_name=$(basename "$theme" .ps1)
            display_num=$((i + 1))
            marker=""
            [[ "$theme_name" == "$active_name" ]] && marker=" $(bold 46)★ ACTIVE$(creset)"
            [[ "$theme" == "$NANOSECOND_CONFIG_DIR"* ]] && marker+=" $(color 3)[custom]$(creset)"

            preview=$( (
                # shellcheck disable=SC1090
                source "$theme"
                CURRENT_STARDATE="SD 61400.500000000"
                NS_GIT_STATUS=" git:(main*)"
                NS_EXIT_BADGE="✓"
                NS_CMD_TIME=""
                NS_CONTEXT=""
                printf '%s' "${PS1@P}"
            ) )

            echo -e "${display_num}) $(bold 255)${theme_name}$(creset)${marker}"
            printf '%s\n\n' "$preview"
        done

        local prompt_text="Select ($((start_idx + 1))-$end_idx)"
        (( total_pages > 1 )) && prompt_text+=", [N]ext, [P]rev"
        prompt_text+=", /search, [R]andom"
        command -v fzf &>/dev/null && prompt_text+=", [F]zf"
        prompt_text+=", or 0 to exit: "

        local choice
        read -r -p "$prompt_text" choice

        if [[ "${choice,,}" == "n" ]]; then
            (( current_page + 1 < total_pages )) && ((current_page++))
        elif [[ "${choice,,}" == "p" ]]; then
            (( current_page > 0 )) && ((current_page--))
        elif [[ "$choice" == /* ]]; then
            filter="${choice#/}"
            _ps1_collect_themes themes "$filter"
            current_page=0
            if (( ${#themes[@]} == 0 )); then
                echo -e "$(color 3)No themes matched '$filter'. Clearing filter.$(creset)"
                filter=""
                _ps1_collect_themes themes
                sleep 1
            fi
        elif [[ "${choice,,}" == "r" ]]; then
            ps1_random "$filter"
            break
        elif [[ "${choice,,}" == "f" ]] && command -v fzf &>/dev/null; then
            local picked_name
            picked_name=$(printf '%s\n' "${themes[@]}" | xargs -n1 basename -s .ps1 | \
                fzf --prompt="PS1 Theme > " --height=60% --reverse \
                    --preview="bash -c 'source \"$NANOSECOND_DIR/lib/colorize.bash\"; f=\"$NANOSECOND_CONFIG_DIR/ps1_themes/{}.ps1\"; [ -f \"\$f\" ] || f=\"$NANOSECOND_DIR/ps1_themes/{}.ps1\"; source \"\$f\"; CURRENT_STARDATE=\"SD 61400.500000000\"; NS_GIT_STATUS=\" git:(main*)\"; NS_EXIT_BADGE=\"✓\"; printf \"%s\n\" \"\${PS1@P}\"'")
            if [[ -n "$picked_name" ]]; then
                local sel="$NANOSECOND_CONFIG_DIR/ps1_themes/${picked_name}.ps1"
                [[ -f "$sel" ]] || sel="$NANOSECOND_DIR/ps1_themes/${picked_name}.ps1"
                ln -sf "$sel" "$active_theme"
                # shellcheck disable=SC1090
                source "$sel"
                echo -e "\n$(color 46)Applied theme '$picked_name'.$(creset)"
                break
            fi
        elif [[ "$choice" == "0" || -z "$choice" ]]; then
            echo "Exited without changes."
            break
        elif [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= total_themes )); then
            local selected_theme="${themes[$((choice - 1))]}"
            theme_name=$(basename "$selected_theme" .ps1)
            ln -sf "$selected_theme" "$active_theme"
            # shellcheck disable=SC1090
            source "$selected_theme"
            echo -e "\n$(color 46)Success! Theme '$theme_name' applied.$(creset)"
            break
        else
            echo -e "\n$(color 3)Invalid choice.$(creset)"
            sleep 1
        fi
    done
}

ps1_create() {
    echo -e "\n$(bold 51)=== Interactive PS1 Creator (v2) ===$(creset)"
    echo "Build your prompt section by section with live previews and dynamic tokens."
    echo -e "$(color 8)Tip: Run 'swatch' in another tab to explore colors & Unicode glyphs!$(creset)"

    local -a segments=()
    local final_ps1=""

    while true; do
        local section_num=$(( ${#segments[@]} + 1 ))
        echo -e "\n$(bold 3)--- Section $section_num ---$(creset)"

        # Quick border preset helper
        echo -e "$(color 8)Border presets: 1) [ ]   2) ( )   3) < >   4) [[ ]]   5) ⟨ ⟩   6) None   7) Custom$(creset)"
        local b_choice b_start="" b_end=""
        read -e -r -p "Border preset [6]: " b_choice
        case "${b_choice:-6}" in
            1) b_start="[";  b_end="]" ;;
            2) b_start="(";  b_end=")" ;;
            3) b_start="<";  b_end=">" ;;
            4) b_start="[["; b_end="]]" ;;
            5) b_start="⟨";  b_end="⟩" ;;
            6) b_start="";   b_end="" ;;
            *)
                read -e -r -p "Beginning border: " b_start
                read -e -r -p "Ending border   : " b_end
                ;;
        esac

        # Quick info token helper (supports dynamic PROMPT_COMMAND tokens!)
        echo -e "$(color 8)Info presets:   1) \\u@\\h   2) \\w (full dir)   3) \\W (short dir)   4) \\t (time)"
        echo -e "                5) \\\$NS_GIT_STATUS   6) \\\$CURRENT_STARDATE   7) \\\$NS_EXIT_BADGE"
        echo -e "                8) \\\$NS_CMD_TIME     9) \\\$NS_CONTEXT        10) Custom$(creset)"
        local i_choice s_info=""
        read -e -r -p "Section info preset or custom string [1]: " i_choice
        case "${i_choice:-1}" in
            1) s_info='\u@\h' ;;
            2) s_info='\w' ;;
            3) s_info='\W' ;;
            4) s_info='\t' ;;
            5) s_info='\$NS_GIT_STATUS' ;;
            6) s_info='\$CURRENT_STARDATE' ;;
            7) s_info='\$NS_EXIT_BADGE' ;;
            8) s_info='\$NS_CMD_TIME' ;;
            9) s_info='\$NS_CONTEXT' ;;
            10) read -e -r -p "Custom info string: " s_info ;;
            *) s_info="$i_choice" ;;
        esac

        local s_color="" color_block="" reset_block=""
        while true; do
            read -e -r -p "Section style (e.g., 'bold 51', 'color FF00FF', 'color 255 255 255 0 60 120', or blank): " s_color
            [[ -z "$s_color" ]] && break
            local -a color_args=()
            read -r -a color_args <<< "$s_color"
            if [[ "${color_args[0]}" =~ ^(color|bold|dim|italic|underline)$ ]] && "${color_args[@]}" >/dev/null 2>&1; then
                # Live swatch confirmation
                printf "  Swatch: %s Sample Text %s\n" "$("${color_args[@]}")" "$(creset)"
                # Source-time evaluation \[$(color ...)\] avoids spawning subshells on every Enter press!
                color_block="\[\$(${s_color})\]"
                # Convert escaped \$ to unescaped $ for static color calls (fast!)
                color_block="\[$(printf '$')(${s_color})\]"
                if [[ "${#color_args[@]}" -eq 3 || "${#color_args[@]}" -eq 7 ]]; then
                    reset_block="\[$(printf '$')(creset)\]"
                fi
                break
            else
                echo -e "$(color 196)Invalid color expression. Use 'color', 'bold', 'dim', 'italic', or 'underline' + ANSI/Hex/RGB.$(creset)"
            fi
        done

        local segment="${color_block}${b_start}${s_info}${b_end}${reset_block}"
        segments+=("$segment")

        # Rebuild final_ps1 from segments
        final_ps1=""
        local seg
        for seg in "${segments[@]}"; do
            if [[ -n "$final_ps1" ]]; then
                final_ps1="${final_ps1} ${seg}"
            else
                final_ps1="${seg}"
            fi
        done

        # Live Preview & Edit Loop
        while true; do
            local preview_raw="${final_ps1}\[$(printf '$')(creset)\] "
            printf "\n%sCurrent Code:%s %s\n" "$(color 8)" "$(creset)" "$preview_raw"
            printf "%sLive Preview:%s\n" "$(color 8)" "$(creset)"
            (
                eval "PS1=\"${preview_raw}\""
                CURRENT_STARDATE="SD 61400.500000000"
                NS_GIT_STATUS=" git:(main*)"
                NS_EXIT_BADGE="✓"
                NS_CMD_TIME=" ⏱ 3s"
                NS_CONTEXT="[SSH]"
                printf '%s\n' "${PS1@P}"
            )

            echo ""
            local action_choice
            read -e -r -p "[A]dd section, [E]dit raw code, [U]ndo last section, or [F]inish? [A]: " action_choice
            case "${action_choice,,}" in
                e|edit)
                    echo -e "\n$(color 3)Make your changes and press Enter:$(creset)"
                    read -e -r -p "> " -i "$final_ps1" final_ps1
                    segments=("$final_ps1")
                    ;;
                u|undo)
                    if (( ${#segments[@]} > 0 )); then
                        unset 'segments[${#segments[@]}-1]'
                        segments=("${segments[@]}")
                        final_ps1=""
                        for seg in "${segments[@]}"; do
                            final_ps1="${final_ps1:+${final_ps1} }${seg}"
                        done
                        echo -e "$(color 3)Undid last section.$(creset)"
                    fi
                    ;;
                f|finish)
                    break 2
                    ;;
                ""|a|add)
                    break
                    ;;
            esac
        done
    done

    final_ps1="${final_ps1}\[$(printf '$')(creset)\] "

    printf "\n%s=== Final PS1 Theme ===%s\n" "$(bold 46)" "$(creset)"
    printf "%sCode:%s    export PS1=\"%s\"\n" "$(color 8)" "$(creset)" "$final_ps1"
    printf "%sPreview:%s\n" "$(color 8)" "$(creset)"
    (
        eval "PS1=\"${final_ps1}\""
        CURRENT_STARDATE="SD 61400.500000000"
        NS_GIT_STATUS=" git:(main*)"
        NS_EXIT_BADGE="✓"
        NS_CMD_TIME=" ⏱ 3s"
        NS_CONTEXT=""
        printf '%s\n\n' "${PS1@P}"
    )

    local active_theme="$HOME/.active_ps1"
    local file_saved=false
    local file_path=""
    local save_choice

    read -e -r -p "Save this theme? (Y/n): " save_choice
    if [[ ! "$save_choice" =~ ^[Nn] ]]; then
        local theme_name
        read -e -r -p "Theme name (e.g., my_custom_theme): " theme_name
        theme_name="${theme_name//[^a-zA-Z0-9_-]/_}"
        [[ -z "$theme_name" ]] && theme_name="custom_$(date +%Y%m%d_%H%M%S)"

        # Default to user config dir so custom themes never dirty the git repo
        local save_loc theme_dir="$NANOSECOND_CONFIG_DIR/ps1_themes"
        read -e -r -p "Save in [U]ser config (~/.config/nanosecond) or [R]epo (ps1_themes)? [U]: " save_loc
        [[ "${save_loc,,}" == "r" ]] && theme_dir="$NANOSECOND_DIR/ps1_themes"

        mkdir -p "$theme_dir"
        file_path="${theme_dir}/${theme_name}.ps1"
        printf 'export PS1="%s"\n' "$final_ps1" > "$file_path"

        local lint_msg
        if ! lint_msg=$(_ps1_lint_file "$file_path"); then
            echo -e "$(color 3)Lint warning: $lint_msg$(creset)"
        else
            echo -e "$(color 46)Lint passed & saved to $file_path$(creset)\n"
        fi
        file_saved=true
    fi

    local apply_choice
    read -e -r -p "Apply this theme to your current session right now? (Y/n): " apply_choice
    if [[ ! "$apply_choice" =~ ^[Nn] ]]; then
        if [[ "$file_saved" == true ]]; then
            ln -sf "$file_path" "$active_theme"
        else
            printf 'export PS1="%s"\n' "$final_ps1" > "$active_theme"
        fi
        # shellcheck disable=SC1090
        source "$active_theme"
        echo -e "$(color 46)Theme applied and set as active!$(creset)"
    fi
}

ps1_edit() {
    local filter="${1:-}"
    local active_theme="$HOME/.active_ps1"
    local -a themes=()
    _ps1_collect_themes themes "$filter"

    if (( ${#themes[@]} == 0 )); then
        echo -e "\n$(color 196)No themes found${filter:+ matching '$filter'}.$(creset)"
        return 1
    fi

    local selected_file=""
    if (( ${#themes[@]} == 1 )) && [[ -n "$filter" ]]; then
        selected_file="${themes[0]}"
    else
        echo -e "\n$(bold 51)=== Interactive PS1 Editor ===$(creset)"
        echo "Select a theme to edit:"
        local i theme_name tag
        for i in "${!themes[@]}"; do
            theme_name=$(basename "${themes[$i]}" .ps1)
            tag=""
            [[ "${themes[$i]}" == "$NANOSECOND_CONFIG_DIR"* ]] && tag=" $(color 3)[custom]$(creset)"
            printf "  %2d) %s%b\n" "$((i + 1))" "$theme_name" "$tag"
        done

        echo ""
        local choice
        read -e -r -p "Enter theme number (or 0 to cancel): " choice
        if [[ "$choice" == "0" || ! "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#themes[@]} )); then
            echo "Exited without changes."
            return 0
        fi
        selected_file="${themes[$((choice - 1))]}"
    fi

    local theme_name
    theme_name=$(basename "$selected_file" .ps1)
    local raw_line
    raw_line=$(grep -E '^[[:space:]]*(export[[:space:]]+)?PS1=' "$selected_file" | head -n 1)

    if [[ -z "$raw_line" ]]; then
        echo -e "\n$(color 196)Error: Could not find a PS1 declaration in $theme_name$(creset)"
        return 1
    fi

    # Extract content cleanly between the outer quotes
    local current_ps1="${raw_line#*\"}"
    current_ps1="${current_ps1%\"*}"
    echo -e "\n$(color 46)Loaded: $theme_name$(creset) $(color 8)($selected_file)$(creset)"

    while true; do
        printf "\n%sCurrent Code:%s %s\n" "$(color 8)" "$(creset)" "$current_ps1"
        printf "%sLive Preview:%s\n" "$(color 8)" "$(creset)"
        (
            eval "PS1=\"${current_ps1}\""
            CURRENT_STARDATE="SD 61400.500000000"
            NS_GIT_STATUS=" git:(main*)"
            NS_EXIT_BADGE="✓"
            NS_CMD_TIME=" ⏱ 3s"
            NS_CONTEXT=""
            printf '%s\n' "${PS1@P}"
        )

        echo ""
        local edit_choice
        read -e -r -p "Edit this code? (Y/n): " edit_choice
        [[ "$edit_choice" =~ ^[Nn] ]] && break

        echo -e "\n$(color 3)Make your changes and press Enter:$(creset)"
        read -e -r -p "> " -i "$current_ps1" current_ps1
    done

    printf "\n%s=== Final Edited Theme ===%s\n" "$(bold 46)" "$(creset)"
    printf "%sCode:%s    export PS1=\"%s\"\n" "$(color 8)" "$(creset)" "$current_ps1"

    local save_mode target_path="" file_saved=false
    read -e -r -p "Save as [U]ser override (~/.config/nanosecond), [N]ew name, [O]verwrite original, or [S]kip? [U]: " save_mode
    case "${save_mode,,}" in
        ""|u)
            mkdir -p "$NANOSECOND_CONFIG_DIR/ps1_themes"
            target_path="$NANOSECOND_CONFIG_DIR/ps1_themes/${theme_name}.ps1"
            ;;
        n)
            local new_name
            read -e -r -p "New theme name: " new_name
            new_name="${new_name//[^a-zA-Z0-9_-]/_}"
            [[ -z "$new_name" ]] && new_name="${theme_name}_custom"
            mkdir -p "$NANOSECOND_CONFIG_DIR/ps1_themes"
            target_path="$NANOSECOND_CONFIG_DIR/ps1_themes/${new_name}.ps1"
            ;;
        o)
            target_path="$selected_file"
            ;;
        *)
            target_path=""
            ;;
    esac

    if [[ -n "$target_path" ]]; then
        printf 'export PS1="%s"\n' "$current_ps1" > "$target_path"
        local lint_msg
        if ! lint_msg=$(_ps1_lint_file "$target_path"); then
            echo -e "$(color 3)Lint warning: $lint_msg$(creset)"
        else
            echo -e "$(color 46)Lint passed & saved to $target_path$(creset)\n"
        fi
        file_saved=true
    fi

    local apply_choice
    read -e -r -p "Apply this theme right now? (Y/n): " apply_choice
    if [[ ! "$apply_choice" =~ ^[Nn] ]]; then
        if [[ "$file_saved" == true ]]; then
            ln -sf "$target_path" "$active_theme"
        else
            printf 'export PS1="%s"\n' "$current_ps1" > "$active_theme"
        fi
        # shellcheck disable=SC1090
        source "$active_theme"
        echo -e "$(color 46)Theme applied and set as active!$(creset)"
    fi
}

ps1() {
    local sub="${1:-select}"
    shift 2>/dev/null || true

    case "$sub" in
        select|pick)  ps1_select "$@" ;;
        create|new)   ps1_create "$@" ;;
        edit)         ps1_edit "$@" ;;
        random|rand)  ps1_random "$@" ;;
        lint|check)   ps1_lint "$@" ;;
        preview)      ps1_preview "$@" ;;
        list|ls)
            local -a themes=()
            _ps1_collect_themes themes "${1:-}"
            local active_name
            active_name=$(_ps1_active_name)
            local f n mark
            for f in "${themes[@]}"; do
                n=$(basename "$f" .ps1)
                mark="  "
                [[ "$n" == "$active_name" ]] && mark="* "
                echo "${mark}${n}"
            done
            ;;
        current)
            echo "Active PS1 theme: $(_ps1_active_name)"
            ;;
        -h|--help|help)
            cat <<EOF
Usage: ps1 <subcommand> [args]

Subcommands:
  select [filter]   Browse & preview all PS1 themes (with /search, fzf, random)
  create            Guided interactive PS1 theme creator with dynamic tokens
  edit [filter]     Edit an existing theme (supports Save As user override)
  random [filter]   Apply a random theme (optionally matching a keyword)
  preview <name>    Preview a theme without applying it
  lint              Validate all themes for balanced \\[...\\] escapes
  list [filter]     List all available theme names
  current           Show the currently active theme name
EOF
            ;;
        *)
            echo "Unknown ps1 subcommand: $sub (try 'ps1 --help')"
            return 1
            ;;
    esac
}
