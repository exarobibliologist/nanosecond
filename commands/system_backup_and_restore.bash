#!/bin/bash

# ==============================================================================
# CATEGORY: Package Management
# USAGE: system_backup_and_restore [backup_dir_or_packages_file]
# DESCRIPTION: Backs up & restores Debian packages, APT sources/pins, Flatpaks, and active PS1 theme.
# ==============================================================================
system_backup_and_restore() {
    local target="${1:-./nanosecond-backup}"

    echo -e "$(bold 51)=== Debian System Backup & Restore ===$(creset)"
    echo -e "Target: $(color 51)$target$(creset)\n"

    local PS3="Choose an action: "
    select packagelist in "Full Backup Bundle" "Restore from Backup" "Legacy Packages-Only Backup" "Exit"; do
        case "$packagelist" in
            "Full Backup Bundle")
                if ! command -v apt-mark &>/dev/null; then
                    echo -e "$(color 196)Error: apt-mark not found. Ensure you are on Debian.$(creset)"
                    return 1
                fi

                mkdir -p "$target/apt"
                echo "1/4 Backing up manually installed APT packages..."
                apt-mark showmanual | sort > "$target/packages.txt"
                dpkg --print-foreign-architectures > "$target/foreign-arches.txt" 2>/dev/null

                echo "2/4 Backing up /etc/apt sources & preferences..."
                [[ -f /etc/apt/sources.list ]] && cp /etc/apt/sources.list "$target/apt/"
                [[ -d /etc/apt/sources.list.d ]] && cp -r /etc/apt/sources.list.d "$target/apt/" 2>/dev/null || true
                [[ -d /etc/apt/preferences.d ]] && cp -r /etc/apt/preferences.d "$target/apt/" 2>/dev/null || true

                echo "3/4 Backing up Flatpak applications (if installed)..."
                if command -v flatpak &>/dev/null; then
                    flatpak list --app --columns=application 2>/dev/null | sort > "$target/flatpaks.txt"
                fi

                echo "4/4 Backing up active PS1 & LS_COLORS selection..."
                [[ -e "$HOME/.active_ps1" ]] && cp -L "$HOME/.active_ps1" "$target/active_ps1.ps1" 2>/dev/null || true
                [[ -e "$HOME/.active_lscolors" ]] && cp -L "$HOME/.active_lscolors" "$target/active_lscolors" 2>/dev/null || true

                local pkg_count
                pkg_count=$(wc -l < "$target/packages.txt")
                echo -e "\n$(color 46)Full backup saved to $target/ ($pkg_count manual packages).$(creset)"
                return 0
                ;;

            "Legacy Packages-Only Backup")
                local pkg_file="$target"
                [[ -d "$target" ]] && pkg_file="$target/packages.txt"
                apt-mark showmanual | sort > "$pkg_file"
                echo -e "$(color 46)Saved manual package list to $pkg_file.$(creset)"
                return 0
                ;;

            "Restore from Backup")
                local pkg_file="$target"
                local bundle_dir=""
                if [[ -d "$target" ]]; then
                    bundle_dir="$target"
                    pkg_file="$target/packages.txt"
                fi

                if [[ ! -f "$pkg_file" ]]; then
                    echo -e "$(color 196)Error: $pkg_file not found.$(creset)"
                    return 1
                fi

                # Enable foreign architectures (e.g., i386) if present
                if [[ -n "$bundle_dir" && -s "$bundle_dir/foreign-arches.txt" ]]; then
                    local arch
                    while IFS= read -r arch; do
                        [[ -n "$arch" ]] && sudo dpkg --add-architecture "$arch"
                    done < "$bundle_dir/foreign-arches.txt"
                    sudo apt update
                elif grep -q ":i386" "$pkg_file"; then
                    echo -e "$(color 3)Detected i386 packages. Enabling i386 architecture...$(creset)"
                    sudo dpkg --add-architecture i386
                    sudo apt update
                fi

                echo "Filtering packages against current APT cache so removed/renamed packages won't abort restore..."
                local -a valid_pkgs=()
                local -a skipped_pkgs=()
                local pkg
                while IFS= read -r pkg; do
                    [[ -z "$pkg" || "$pkg" =~ ^# ]] && continue
                    if apt-cache show "$pkg" &>/dev/null; then
                        valid_pkgs+=("$pkg")
                    else
                        skipped_pkgs+=("$pkg")
                    fi
                done < "$pkg_file"

                if (( ${#skipped_pkgs[@]} > 0 )); then
                    local skip_log="${bundle_dir:-.}/skipped-packages.txt"
                    printf '%s\n' "${skipped_pkgs[@]}" > "$skip_log"
                    echo -e "$(color 3)Skipped ${#skipped_pkgs[@]} unavailable package(s) -> logged to $skip_log$(creset)"
                fi

                if (( ${#valid_pkgs[@]} > 0 )); then
                    echo -e "Restoring $(bold 51)${#valid_pkgs[@]}$(creset) APT packages..."
                    sudo apt install -y "${valid_pkgs[@]}"
                fi

                # Optionally restore Flatpaks if present
                if [[ -n "$bundle_dir" && -s "$bundle_dir/flatpaks.txt" ]] && command -v flatpak &>/dev/null; then
                    local fp_confirm
                    read -r -p "Also restore Flatpak apps from $bundle_dir/flatpaks.txt? (y/N): " fp_confirm
                    if [[ "$fp_confirm" =~ ^[Yy]$ ]]; then
                        mapfile -t _fp_apps < "$bundle_dir/flatpaks.txt"
                        flatpak install -y flathub "${_fp_apps[@]}"
                    fi
                fi

                echo -e "$(color 46)Restore complete!$(creset)"
                return 0
                ;;

            "Exit")
                return 0
                ;;
            *)
                echo -e "$(color 3)Invalid selection.$(creset)"
                ;;
        esac
    done
}