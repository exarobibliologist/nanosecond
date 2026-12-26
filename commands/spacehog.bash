#!/bin/bash

# ==============================================================================
# CATEGORY: Disk & Hardware
# USAGE: spacehog [--scan]
# DESCRIPTION: Audits and interactively cleans common Debian space hogs (APT cache, journald, autoremove, Flatpak, thumbnails, >100MB files).
# ==============================================================================
spacehog() {
    local scan_only=false
    [[ "${1:-}" == "--scan" || "${1:-}" == "-s" ]] && scan_only=true

    echo -e "$(bold 51)================================================================$(creset)"
    echo -e "$(bold 51)            nanosecond :: Debian Space Hog Sweeper              $(creset)"
    echo -e "$(bold 51)================================================================$(creset)\n"

    local apt_sz journal_sz thumb_sz cache_sz
    apt_sz=$(du -sh /var/cache/apt/archives 2>/dev/null | awk '{print $1}')
    journal_sz=$(journalctl --disk-usage 2>/dev/null | grep -oE '[0-9.]+[KMGT]?B?' | head -n 1)
    thumb_sz=$(du -sh "$HOME/.cache/thumbnails" 2>/dev/null | awk '{print $1}')
    cache_sz=$(du -sh "$HOME/.cache" 2>/dev/null | awk '{print $1}')

    printf "  %-30s : %s\n" "APT archive cache" "${apt_sz:-0B}"
    printf "  %-30s : %s\n" "Systemd journald logs" "${journal_sz:-N/A}"
    printf "  %-30s : %s\n" "User thumbnails (~/.cache)" "${thumb_sz:-0B}"
    printf "  %-30s : %s\n" "Total ~/.cache" "${cache_sz:-0B}"

    echo -e "\n$(bold 51)--- Top 10 Largest Files in \$HOME (>100MB) ---$(creset)"
    local big_files
    big_files=$(find "$HOME" -xdev -type f -size +100M -printf '%s\t%p\n' 2>/dev/null | sort -rn | head -n 10)
    if [[ -n "$big_files" ]]; then
        awk -F'\t' '{ printf "  %7.1f MB  %s\n", $1/1048576, $2 }' <<< "$big_files"
    else
        echo -e "  $(color 46)None found (>100MB).$(creset)"
    fi

    [[ "$scan_only" == true ]] && return 0

    echo ""
    local PS3="Select a cleanup action: "
    select act in \
        "Clean APT cache (apt clean & autoclean)" \
        "Autoremove unused packages & old kernels" \
        "Vacuum journald logs (keep last 7 days)" \
        "Clear thumbnail cache (~/.cache/thumbnails)" \
        "Remove unused Flatpak runtimes" \
        "Run ALL safe cleanups above" \
        "Exit"; do
        case "$act" in
            "Clean APT cache"*)
                sudo apt autoclean && sudo apt clean
                ;;
            "Autoremove unused"*)
                sudo apt autoremove --purge
                ;;
            "Vacuum journald"*)
                sudo journalctl --vacuum-time=7d
                ;;
            "Clear thumbnail"*)
                rm -rf "${HOME:?}/.cache/thumbnails"/*
                echo -e "$(color 46)Thumbnails cleared.$(creset)"
                ;;
            "Remove unused Flatpak"*)
                if command -v flatpak &>/dev/null; then
                    flatpak uninstall --unused
                else
                    echo "Flatpak is not installed."
                fi
                ;;
            "Run ALL safe"*)
                sudo apt autoclean && sudo apt clean
                sudo apt autoremove --purge
                command -v journalctl &>/dev/null && sudo journalctl --vacuum-time=7d
                rm -rf "${HOME:?}/.cache/thumbnails"/*
                command -v flatpak &>/dev/null && flatpak uninstall --unused
                echo -e "$(color 46)All safe cleanups finished!$(creset)"
                return 0
                ;;
            "Exit")
                return 0
                ;;
        esac
    done
}
