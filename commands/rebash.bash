#!/bin/bash

# ==============================================================================
# CATEGORY: Package Management
# USAGE: rebash
# DESCRIPTION: Interactive Debian maintenance hub (reload shell, APT update/upgrade/purge/history/keyrings/preferences).
# ==============================================================================
rebash() {
    clear 2>/dev/null || true
    echo -e "$(bold 51)=== nanosecond :: rebash ===$(creset)"
    echo -e "$(color 3)Tip: Run Update BEFORE Upgrade.$(creset)\n"

    local PS3="Select a main menu option: "
    select rebashchoice in "Reset BASH" "Update Menu" "Upgrade/Remove/Purge Menu" "Maintenance Menu" "Exit"; do
        case "$rebashchoice" in
            "Reset BASH")
                clear 2>/dev/null || true
                # shellcheck disable=SC1090
                source ~/.bashrc || return 1
                return 0
                ;;
            "Update Menu")
                local PS3="Select an Update option: "
                select updatechoice in "Update Sources" "NetSelect Best Source" "Back"; do
                    case "$updatechoice" in
                        "Update Sources")
                            sudo apt update || return 1
                            return 0
                            ;;
                        "NetSelect Best Source")
                            InstallPackageIfNotExist netselect-apt || return 1
                            local out_dir="$NANOSECOND_CONFIG_DIR/netselect"
                            mkdir -p "$out_dir"
                            echo "Benchmarking fastest Debian mirrors into $out_dir/sources.list..."
                            # Run inside a subshell so the user's current working directory never changes
                            (
                                cd "$out_dir" || exit 1
                                rm -f sources.list
                                sudo netselect-apt -sn
                            )
                            echo -e "$(color 46)Generated candidate mirror list at $out_dir/sources.list$(creset)"
                            return 0
                            ;;
                        "Back")
                            break
                            ;;
                    esac
                done
                PS3="Select a main menu option: "
                ;;
            "Upgrade/Remove/Purge Menu")
                local PS3="Select an Upgrade option: "
                select upgradechoice in "List Upgrades" "List Upgrades with Detail" "Run Safe-Upgrade" "Run Full-Upgrade" "Purge a Package" "Back"; do
                    case "$upgradechoice" in
                        "List Upgrades")
                            apt list --upgradable 2>/dev/null | tail -n +2 | cut -d/ -f1 | sort | column
                            return 0
                            ;;
                        "List Upgrades with Detail")
                            apt list --upgradable 2>/dev/null | tail -n +2
                            return 0
                            ;;
                        "Run Safe-Upgrade")
                            sudo apt upgrade || return 1
                            return 0
                            ;;
                        "Run Full-Upgrade")
                            sudo apt full-upgrade || return 1
                            return 0
                            ;;
                        "Purge a Package")
                            local pkg_to_purge=""
                            if command -v fzf &>/dev/null; then
                                pkg_to_purge=$(dpkg-query -W -f='${Package}\n' 2>/dev/null | sort | \
                                    fzf --prompt="Package to purge > " --height=50% --reverse \
                                        --preview='apt-cache show {} 2>/dev/null | head -n 25')
                            else
                                read -r -p "Enter exact package name (or partial filter) to purge: " pkg_to_purge
                                if [[ -n "$pkg_to_purge" ]] && ! dpkg-query -W -f='${Status}' "$pkg_to_purge" 2>/dev/null | grep -q "install ok installed"; then
                                    echo -e "\nMatching installed packages:"
                                    dpkg-query -W -f='${Package}\n' "*${pkg_to_purge}*" 2>/dev/null | sort | column
                                    read -r -p "Confirm exact package name: " pkg_to_purge
                                fi
                            fi

                            if [[ -n "$pkg_to_purge" ]]; then
                                echo -e "\n$(color 3)--- Dry-Run Simulation ---$(creset)"
                                apt-get -s purge "$pkg_to_purge" | grep -E '^(Remv|Purg|Inst|The following)'
                                echo ""
                                local confirm
                                read -r -p "Proceed with purging '$pkg_to_purge'? (y/N): " confirm
                                if [[ "$confirm" =~ ^[Yy]$ ]]; then
                                    sudo apt purge "$pkg_to_purge"
                                    sudo apt autoremove --purge
                                else
                                    echo "Aborted."
                                fi
                            fi
                            return 0
                            ;;
                        "Back")
                            break
                            ;;
                    esac
                done
                PS3="Select a main menu option: "
                ;;
            "Maintenance Menu")
                local PS3="Select a Maintenance option: "
                select maintchoice in "Autoremove Unrequired" "Clean Package Cache" "APT History" "Edit APT Preferences" "Edit Sources" "Install Build Dependencies" "Add Modern APT Keyring" "Back"; do
                    case "$maintchoice" in
                        "Autoremove Unrequired")
                            sudo apt autoremove --purge || return 1
                            return 0
                            ;;
                        "Clean Package Cache")
                            echo -e "\n--- Clearing Outdated Local Packages ---"
                            sudo apt autoclean
                            echo -e "\n--- Clearing Downloaded Package Cache ---"
                            sudo apt clean
                            return 0
                            ;;
                        "APT History")
                            local PS3="View History of: "
                            select history_choice in "Installed Programs" "Upgraded Programs" "Removed Programs" "All Recent Activity" "Back"; do
                                case "$history_choice" in
                                    "Installed Programs")  view_dpkg_log "installed"; return 0 ;;
                                    "Upgraded Programs")   view_dpkg_log "upgrade"; return 0 ;;
                                    "Removed Programs")    view_dpkg_log "remove"; return 0 ;;
                                    "All Recent Activity") view_dpkg_log "all"; return 0 ;;
                                    "Back")                break ;;
                                esac
                            done
                            PS3="Select a Maintenance option: "
                            ;;
                        "Edit APT Preferences")
                            echo -e "$(color 3)Tweaking APT Preferences affects pinning across suites. Be careful!$(creset)"
                            local -a pref_files=()
                            local pf
                            for pf in /etc/apt/preferences.d/* /etc/apt/preferences; do
                                [[ -f "$pf" ]] && pref_files+=("$pf")
                            done
                            if (( ${#pref_files[@]} == 0 )); then
                                pref_files=("/etc/apt/preferences.d/sourcestopper")
                            fi
                            local PS3="Choose preferences file to edit: "
                            select pf in "${pref_files[@]}" "Back"; do
                                [[ "$pf" == "Back" ]] && break
                                if [[ -n "$pf" ]]; then
                                    sudo "${EDITOR:-nano}" "$pf"
                                    return 0
                                fi
                            done
                            PS3="Select a Maintenance option: "
                            ;;
                        "Edit Sources")
                            echo -e "$(color 3)Tweaking APT sources can lead to system instability. Be careful!$(creset)"
                            local -a src_files=()
                            local sf
                            for sf in /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
                                [[ -f "$sf" ]] && src_files+=("$sf")
                            done
                            local PS3="Choose sources file to edit: "
                            select sf in "${src_files[@]}" "Back"; do
                                [[ "$sf" == "Back" ]] && break
                                if [[ -n "$sf" ]]; then
                                    sudo "${EDITOR:-nano}" "$sf"
                                    return 0
                                fi
                            done
                            PS3="Select a Maintenance option: "
                            ;;
                        "Install Build Dependencies")
                            InstallPackageIfNotExist --aptitude debhelper devscripts build-essential
                            return 0
                            ;;
                        "Add Modern APT Keyring")
                            echo -e "$(bold 51)Modern Debian Keyring Import (/etc/apt/keyrings/)$(creset)"
                            echo -e "$(color 8)(Replaces deprecated/removed apt-key for Debian 12/13+)$(creset)\n"
                            local key_name key_url key_id keyserver keyring_path
                            read -r -p "Short name for keyring (e.g., docker, signal): " key_name
                            key_name="${key_name//[^a-zA-Z0-9._-]/}"
                            if [[ -z "$key_name" ]]; then
                                echo "Invalid keyring name."
                                return 1
                            fi
                            keyring_path="/etc/apt/keyrings/${key_name}.gpg"
                            sudo mkdir -p /etc/apt/keyrings

                            local PS3="Import source: "
                            select key_choice in "Keyfile URL (.asc / .gpg)" "Keyserver + Key ID" "Back"; do
                                case "$key_choice" in
                                    "Keyfile URL (.asc / .gpg)")
                                        read -r -p "Enter URL to keyfile: " key_url
                                        if curl -fsSL "$key_url" | sudo gpg --dearmor --yes -o "$keyring_path"; then
                                            sudo chmod 644 "$keyring_path"
                                            echo -e "\n$(color 46)Saved keyring to $keyring_path$(creset)"
                                            echo -e "Use in sources.list:  $(color 51)deb [signed-by=$keyring_path] https://...$(creset)"
                                            echo -e "Use in DEB822:        $(color 51)Signed-By: $keyring_path$(creset)"
                                        else
                                            echo -e "$(color 196)Failed to import key from $key_url$(creset)"
                                        fi
                                        return 0
                                        ;;
                                    "Keyserver + Key ID")
                                        read -r -p "Enter Key ID / Fingerprint: " key_id
                                        read -r -p "Enter keyserver [keyserver.ubuntu.com]: " keyserver
                                        keyserver="${keyserver:-keyserver.ubuntu.com}"
                                        local tmp_gnupg
                                        tmp_gnupg="$(mktemp -d)"
                                        if gpg --homedir "$tmp_gnupg" --keyserver "hkp://${keyserver}" --recv-keys "$key_id" \
                                           && gpg --homedir "$tmp_gnupg" --export "$key_id" | sudo tee "$keyring_path" >/dev/null; then
                                            sudo chmod 644 "$keyring_path"
                                            echo -e "\n$(color 46)Saved keyring to $keyring_path$(creset)"
                                            echo -e "Use in sources.list:  $(color 51)deb [signed-by=$keyring_path] https://...$(creset)"
                                        else
                                            echo -e "$(color 196)Failed to fetch key '$key_id' from '$keyserver'.$(creset)"
                                        fi
                                        rm -rf "$tmp_gnupg"
                                        return 0
                                        ;;
                                    "Back")
                                        break
                                        ;;
                                esac
                            done
                            PS3="Select a Maintenance option: "
                            ;;
                        "Back")
                            break
                            ;;
                    esac
                done
                PS3="Select a main menu option: "
                ;;
            "Exit")
                echo "Exiting rebash."
                return 0
                ;;
            *)
                echo "Invalid choice. Please pick a number from the list."
                ;;
        esac
    done
}
