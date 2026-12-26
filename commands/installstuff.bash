#!/bin/bash

# ==============================================================================
# CATEGORY: Package Management
# USAGE: installstuff [--profile NAME] [--list-profiles] [--list-categories] [--dry-run] [--no-check]
# DESCRIPTION: Multi-select TUI & profile-based batch software installer for Debian.
# ==============================================================================

_installstuff_load_catalog() {
    local catalog_file="$NANOSECOND_DIR/packages/catalog.conf"
    if [[ ! -r "$catalog_file" ]]; then
        echo -e "$(color 196)Error: Catalog not found at $catalog_file$(creset)" >&2
        return 1
    fi

    _NS_CAT_ORDER=()
    unset _NS_CAT_PKGS
    declare -gA _NS_CAT_PKGS=()

    local line cat pkgs
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        [[ "$line" != *"|"* ]] && continue
        cat="${line%%|*}"
        pkgs="${line#*|}"
        # Trim whitespace
        cat="$(echo "$cat" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        pkgs="$(echo "$pkgs" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        [[ -z "$cat" ]] && continue
        _NS_CAT_ORDER+=("$cat")
        _NS_CAT_PKGS["$cat"]="$pkgs"
    done < "$catalog_file"
}

_installstuff_run_special() {
    local special="$1"
    local dry_run="$2"
    local -a dry_flag=()
    [[ "$dry_run" == true ]] && dry_flag=(--dry-run)

    echo -e "\n$(bold 51)=== Running Special Setup: $special ===$(creset)"
    case "$special" in
        "FlatPak")
            [[ "$dry_run" == false ]] && sudo apt update
            InstallPackageIfNotExist "${dry_flag[@]}" flatpak gnome-software-plugin-flatpak
            if [[ "$dry_run" == true ]]; then
                echo "[DRY-RUN] flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo"
            else
                flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
            fi
            ;;
        "Snap Store")
            [[ "$dry_run" == false ]] && sudo apt update
            InstallPackageIfNotExist "${dry_flag[@]}" snapd
            if [[ "$dry_run" == true ]]; then
                echo "[DRY-RUN] sudo snap install snapd"
            else
                sudo snap install snapd
            fi
            ;;
        "Python Setup")
            # Uses Debian's python3-pil instead of pip --break-system-packages!
            InstallPackageIfNotExist "${dry_flag[@]}" python3 python3-pip python3-venv python3-tk python3-pil
            ;;
        "Steam")
            if [[ "$dry_run" == true ]]; then
                echo "[DRY-RUN] sudo dpkg --add-architecture i386 && sudo apt update"
            else
                sudo dpkg --add-architecture i386
                sudo apt update
            fi
            InstallPackageIfNotExist --aptitude "${dry_flag[@]}" steam-installer
            InstallPackageIfNotExist "${dry_flag[@]}" mesa-vulkan-drivers libglx-mesa0:i386 mesa-vulkan-drivers:i386 libgl1-mesa-dri:i386
            ;;
        "WINE")
            if [[ "$dry_run" == true ]]; then
                echo "[DRY-RUN] sudo dpkg --add-architecture i386 && sudo apt update"
            else
                sudo dpkg --add-architecture i386
                sudo apt update
            fi
            InstallPackageIfNotExist --aptitude "${dry_flag[@]}" wine wine32 wine64 libwine libwine:i386 fonts-wine
            ;;
        *)
            echo -e "$(color 3)Unknown special target: $special$(creset)"
            return 1
            ;;
    esac
}

_installstuff_execute_categories() {
    local dry_run="$1"
    shift
    local -a chosen=("$@")
    local -a batched_pkgs=()
    local -a specials=()
    local item pkg

    for item in "${chosen[@]}"; do
        if [[ -n "${_NS_CAT_PKGS[$item]:-}" ]]; then
            # Word-split intentionally on space-separated package tokens from catalog.conf
            read -r -a _split_pkgs <<< "${_NS_CAT_PKGS[$item]}"
            for pkg in "${_split_pkgs[@]}"; do
                batched_pkgs+=("$pkg")
            done
        else
            specials+=("$item")
        fi
    done

    # Deduplicate batched packages while preserving order
    if (( ${#batched_pkgs[@]} > 0 )); then
        local -A seen=()
        local -a unique_pkgs=()
        for pkg in "${batched_pkgs[@]}"; do
            if [[ -z "${seen[$pkg]:-}" ]]; then
                seen["$pkg"]=1
                unique_pkgs+=("$pkg")
            fi
        done

        echo -e "\n$(bold 46)=== Installing ${#unique_pkgs[@]} Batched Packages ===$(creset)"
        if [[ "$dry_run" == true ]]; then
            InstallPackageIfNotExist --dry-run "${unique_pkgs[@]}"
        else
            InstallPackageIfNotExist "${unique_pkgs[@]}"
        fi
    fi

    for item in "${specials[@]}"; do
        _installstuff_run_special "$item" "$dry_run"
    done
}

_installstuff_show_sources() {
    local src_file="/etc/apt/sources.list"
    [[ -f /etc/apt/sources.list.d/debian-nanosecond.sources ]] && src_file="/etc/apt/sources.list.d/debian-nanosecond.sources"
    [[ ! -r "$src_file" ]] && return 0

    echo -e "Reviewing $(bold 51)$src_file$(creset). $(color 196)If anything looks off, press Ctrl+C to abort!$(creset)\n"
    GREP_COLORS='mt=38;2;255;255;255;48;2;0;70;180' grep -E --color=always 'main|contrib|non-free|non-free-firmware|$' "$src_file" | \
    GREP_COLORS='mt=38;2;0;0;0;48;2;255;80;80' grep -E --color=always 'stable-backports|stable-updates|stable-security|stable|testing-updates|testing|unstable|experimental|$'
    pressanykey
}

KeepInstallingMoreStuff() {
    local dry_run="${1:-false}"
    _installstuff_load_catalog || return 1

    local -a special_items=("FlatPak" "Python Setup" "Snap Store" "Steam" "WINE")
    local -a selected_categories=()

    # Prefer whiptail multi-select checklist (ships on every Debian install)
    if command -v whiptail &>/dev/null && [[ -t 0 && -t 1 ]]; then
        local -a checklist_args=()
        local cat count
        for cat in "${_NS_CAT_ORDER[@]}"; do
            read -r -a _tmp <<< "${_NS_CAT_PKGS[$cat]}"
            count=${#_tmp[@]}
            checklist_args+=("$cat" "$count packages (${_tmp[0]}${count:+...})" "OFF")
        done
        for cat in "${special_items[@]}"; do
            checklist_args+=("$cat" "Custom setup wizard" "OFF")
        done

        local raw_sel
        raw_sel=$(whiptail --title "nanosecond :: installstuff" \
            --checklist "Space to toggle categories, Enter to batch-install all selected:" \
            24 78 15 \
            "${checklist_args[@]}" \
            3>&1 1>&2 2>&3) || {
            echo "Cancelled."
            return 0
        }

        # Parse quoted items returned by whiptail
        eval "selected_categories=($raw_sel)"
        if (( ${#selected_categories[@]} == 0 )); then
            echo "No categories selected."
            return 0
        fi
        _installstuff_execute_categories "$dry_run" "${selected_categories[@]}"
        return $?
    fi

    # Pure-Bash fallback menu supporting space-separated multi-select (e.g., "1 4 7")
    local -a all_items=("${_NS_CAT_ORDER[@]}" "${special_items[@]}")
    while true; do
        clear 2>/dev/null || true
        echo -e "$(bold 51)=== nanosecond :: installstuff ===$(creset)\n"
        local i label extra
        for i in "${!all_items[@]}"; do
            label="${all_items[$i]}"
            if [[ -n "${_NS_CAT_PKGS[$label]:-}" ]]; then
                read -r -a _tmp <<< "${_NS_CAT_PKGS[$label]}"
                extra="$(color 8)(${#_tmp[@]} pkgs: ${_tmp[*]:0:4}...)$(creset)"
            else
                extra="$(color 3)(Custom setup)$(creset)"
            fi
            printf "  %2d) %-20s %b\n" "$((i + 1))" "$label" "$extra"
        done
        echo -e "\nEnter one or more numbers separated by spaces (e.g., '1 5 15'), or 0 to exit:"
        local input
        read -r -p "> " input
        [[ -z "$input" || "$input" == "0" ]] && return 0

        selected_categories=()
        local tok
        for tok in $input; do
            if [[ "$tok" =~ ^[0-9]+$ ]] && (( tok >= 1 && tok <= ${#all_items[@]} )); then
                selected_categories+=("${all_items[$((tok - 1))]}")
            else
                echo -e "$(color 3)Ignoring invalid selection: $tok$(creset)"
            fi
        done

        if (( ${#selected_categories[@]} > 0 )); then
            _installstuff_execute_categories "$dry_run" "${selected_categories[@]}"
            pressanykey
        fi
    done
}

installstuff() {
    local profile=""
    local dry_run=false
    local skip_check=false
    local profiles_dir="$NANOSECOND_DIR/packages/profiles"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --profile|-p)
                profile="${2:-}"
                shift 2
                ;;
            --list-profiles)
                echo -e "$(bold 51)Available installstuff profiles:$(creset)"
                local pf pname pdesc
                for pf in "$profiles_dir"/*.profile; do
                    [[ -r "$pf" ]] || continue
                    pname=$(basename "$pf" .profile)
                    pdesc=$(grep -m1 '^#' "$pf" | sed 's/^#[[:space:]]*//')
                    printf "  %-14s %s\n" "$pname" "$pdesc"
                done
                return 0
                ;;
            --list-categories)
                _installstuff_load_catalog || return 1
                echo -e "$(bold 51)Available catalog categories:$(creset)"
                local cat
                for cat in "${_NS_CAT_ORDER[@]}"; do
                    printf "  %-20s : %s\n" "$cat" "${_NS_CAT_PKGS[$cat]}"
                done
                return 0
                ;;
            --dry-run)
                dry_run=true
                shift
                ;;
            --no-check)
                skip_check=true
                shift
                ;;
            -h|--help)
                cat <<EOF
Usage: installstuff [OPTIONS]

Options:
  -p, --profile NAME   Install all categories in a named profile (minimal, laptop, workstation, server)
  --list-profiles      List available machine profiles
  --list-categories    List all categories and packages in packages/catalog.conf
  --dry-run            Preview what would be installed without running apt
  --no-check           Skip sources.list review and core tool pre-install
  -h, --help           Show this help
EOF
                return 0
                ;;
            *)
                echo "Unknown option: $1 (try 'installstuff --help')"
                return 1
                ;;
        esac
    done

    _installstuff_load_catalog || return 1

    # Profile mode: zero-touch provisioning
    if [[ -n "$profile" ]]; then
        local pfile="$profiles_dir/${profile}.profile"
        if [[ ! -r "$pfile" ]]; then
            echo -e "$(color 196)Profile '$profile' not found. Run 'installstuff --list-profiles'.$(creset)"
            return 1
        fi
        local -a prof_cats=()
        local pline
        while IFS= read -r pline || [[ -n "$pline" ]]; do
            [[ -z "$pline" || "$pline" =~ ^[[:space:]]*# ]] && continue
            prof_cats+=("$pline")
        done < "$pfile"

        echo -e "$(bold 46)Applying profile: $profile${dry_run:+ (DRY-RUN)}$(creset)"
        echo -e "Categories: $(color 51)${prof_cats[*]}$(creset)"
        _installstuff_execute_categories "$dry_run" "${prof_cats[@]}"
        return $?
    fi

    # Interactive mode
    if [[ "$skip_check" == false ]]; then
        echo -e "$(bold 51)Checking core baseline packages...$(creset)"
        read -r -a _core_pkgs <<< "${_NS_CAT_PKGS[Core Tools]:-aptitude curl inxi wget fzf whiptail jq}"
        if [[ "$dry_run" == true ]]; then
            InstallPackageIfNotExist --dry-run "${_core_pkgs[@]}"
        else
            InstallPackageIfNotExist -y "${_core_pkgs[@]}"
        fi
        _installstuff_show_sources
    fi

    KeepInstallingMoreStuff "$dry_run"
}
