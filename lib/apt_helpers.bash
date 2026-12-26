#!/bin/bash
# ==============================================================================
# nanosecond - Shared APT / DPKG Helpers
# ==============================================================================

# Usage: InstallPackageIfNotExist [--aptitude] [--dry-run] [-y] <pkg1> [pkg2 ...]
# Backward compatible with: InstallPackageIfNotExist <pkg> "aptitude"
InstallPackageIfNotExist() {
    local installer="apt"
    local dry_run=false
    local assume_yes=false
    local -a requested=()

    # Backward-compatible 2-arg form: InstallPackageIfNotExist "steam-installer" "aptitude"
    if [[ $# -eq 2 && ( "$2" == "aptitude" || "$2" == "apt" ) ]]; then
        requested=("$1")
        installer="$2"
    else
        while [[ $# -gt 0 ]]; do
            case "$1" in
                --aptitude) installer="aptitude"; shift ;;
                --apt)      installer="apt"; shift ;;
                --dry-run)  dry_run=true; shift ;;
                -y|--yes)   assume_yes=true; shift ;;
                --)         shift; requested+=("$@"); break ;;
                -*)         echo "InstallPackageIfNotExist: unknown option '$1'" >&2; return 1 ;;
                *)          requested+=("$1"); shift ;;
            esac
        done
    fi

    if (( ${#requested[@]} == 0 )); then
        echo "Usage: InstallPackageIfNotExist [--aptitude] [--dry-run] [-y] <pkg1> [pkg2 ...]"
        return 1
    fi

    # Build a fast lookup map of currently installed packages in one dpkg-query call
    local -A installed_map=()
    local p
    while IFS= read -r p; do
        [[ -n "$p" ]] && installed_map["$p"]=1
    done < <(dpkg-query -W -f='${Status}\t${Package}\t${Package}:${Architecture}\n' 2>/dev/null \
             | awk -F'\t' '$1 == "install ok installed" { print $2; print $3 }')

    local -a candidates=()
    local -a to_install=()
    local -a already_installed=()
    local -a unavailable=()

    for p in "${requested[@]}"; do
        if [[ -n "${installed_map[$p]:-}" ]]; then
            already_installed+=("$p")
        else
            candidates+=("$p")
        fi
    done

    if (( ${#candidates[@]} > 0 )); then
        local -A avail_map=()
        local cur_pkg="" line
        while IFS= read -r line; do
            if [[ "$line" =~ ^([^[:space:]:]+(:[a-z0-9]+)?):$ ]]; then
                cur_pkg="${BASH_REMATCH[1]}"
            elif [[ -n "$cur_pkg" && "$line" =~ Candidate:[[:space:]]*(.+)$ ]]; then
                local cand="${BASH_REMATCH[1]}"
                [[ "$cand" != "(none)" && -n "$cand" ]] && avail_map["$cur_pkg"]=1
                cur_pkg=""
            fi
        done < <(LANG=C apt-cache policy "${candidates[@]}" 2>/dev/null)

        for p in "${candidates[@]}"; do
            if [[ -n "${avail_map[$p]:-}" ]]; then
                to_install+=("$p")
            else
                unavailable+=("$p")
            fi
        done
    fi

    if (( ${#already_installed[@]} > 0 )); then
        echo -e "$(color 8)Already installed (${#already_installed[@]}): ${already_installed[*]}$(creset)"
    fi

    if (( ${#unavailable[@]} > 0 )); then
        echo -e "$(color 3)Warning: Skipping unavailable package(s): ${unavailable[*]}$(creset)"
    fi

    if (( ${#to_install[@]} == 0 )); then
        echo -e "$(color 46)Nothing new to install.$(creset)"
        return 0
    fi

    echo -e "Installing (${#to_install[@]}): $(bold 51)${to_install[*]}$(creset)"

    if [[ "$dry_run" == true ]]; then
        echo -e "$(color 3)[DRY-RUN] Would run: sudo $installer install ${to_install[*]}$(creset)"
        return 0
    fi

    if [[ "$installer" == "aptitude" ]]; then
        if ! command -v aptitude &>/dev/null; then
            sudo apt install -y aptitude || return 1
        fi
        if [[ "$assume_yes" == true ]]; then
            sudo aptitude install -y -Pr "${to_install[@]}"
        else
            sudo aptitude install -Pr "${to_install[@]}"
        fi
    else
        if [[ "$assume_yes" == true ]]; then
            sudo apt install -y "${to_install[@]}"
        else
            sudo apt install "${to_install[@]}"
        fi
    fi
}

# View colorized dpkg history across current and rotated logs
# Usage: view_dpkg_log [installed|upgrade|remove|purge|all] [limit]
view_dpkg_log() {
    local action="${1:-all}"
    local limit="${2:-100}"
    local pattern=""

    case "$action" in
        install|installed) pattern=' status installed ' ;;
        upgrade|upgraded)  pattern=' upgrade ' ;;
        remove|removed)    pattern=' (remove|purge) ' ;;
        purge|purged)      pattern=' purge ' ;;
        all)               pattern=' (status installed|upgrade|remove|purge) ' ;;
        *)
            echo "Usage: view_dpkg_log [installed|upgrade|remove|purge|all] [limit]"
            return 1
            ;;
    esac

    local -a log_files=()
    local f
    for f in /var/log/dpkg.log /var/log/dpkg.log.1 /var/log/dpkg.log.*.gz; do
        [[ -r "$f" ]] && log_files+=("$f")
    done

    if (( ${#log_files[@]} == 0 )); then
        echo -e "$(color 196)No readable /var/log/dpkg.log* files found.$(creset)"
        return 1
    fi

    {
        for f in "${log_files[@]}"; do
            if [[ "$f" == *.gz ]]; then
                zgrep -E "$pattern" "$f" 2>/dev/null
            else
                grep -E "$pattern" "$f" 2>/dev/null
            fi
        done
    } | sort -r | head -n "$limit" | awk '
        {
            date = $1 " " $2
            if ($3 == "status" && $4 == "installed") {
                printf "\033[38;5;244m%s\033[0m  \033[1;32mINSTALL\033[0m  %-35s %s\n", date, $5, $6
            } else if ($3 == "upgrade") {
                printf "\033[38;5;244m%s\033[0m  \033[1;33mUPGRADE\033[0m  %-35s %s -> %s\n", date, $4, $5, $6
            } else if ($3 == "remove" || $3 == "purge") {
                printf "\033[38;5;244m%s\033[0m  \033[1;31m%-7s\033[0m  %-35s %s\n", date, toupper($3), $4, $5
            }
        }
    ' | less -R -F -X
}

# Tab-completion helpers for APT commands
_custom_apt_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    mapfile -t COMPREPLY < <(apt-cache pkgnames "$cur" 2>/dev/null)
}

_installed_apt_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    mapfile -t COMPREPLY < <(dpkg-query -W -f='${Package}\n' "${cur}*" 2>/dev/null)
}

complete -F _custom_apt_complete InstallPackageIfNotExist
