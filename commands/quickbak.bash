#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: quickbak <path>  |  quickbak --list <path>  |  quickbak --diff <path>  |  quickbak --restore <path>
# DESCRIPTION: Creates instant timestamped .bak snapshots (auto-using sudo for /etc files) with one-command diff & rollback.
# ==============================================================================
quickbak() {
    local mode="backup"
    case "${1:-}" in
        --list|-l)    mode="list"; shift ;;
        --diff|-d)    mode="diff"; shift ;;
        --restore|-r) mode="restore"; shift ;;
        -h|--help|"")
            cat <<EOF
Usage:
  quickbak <path>            Create a timestamped backup (<path>.bak.YYYYMMDD-HHMMSS)
  quickbak --list <path>     List all timestamped backups for <path>
  quickbak --diff <path>     Diff <path> against its most recent backup
  quickbak --restore <path>  Restore <path> from its most recent backup (with confirmation)
EOF
            return 0
            ;;
    esac

    local target="$1"
    if [[ -z "$target" ]]; then
        echo "Error: Target path required."
        return 1
    fi
    target="${target%/}"

    local parent_dir
    parent_dir=$(dirname "$target")
    local use_sudo=""
    [[ ! -w "$parent_dir" ]] && use_sudo="sudo"

    case "$mode" in
        backup)
            if [[ ! -e "$target" ]]; then
                echo -e "$(color 196)Error: '$target' does not exist.$(creset)"
                return 1
            fi
            local stamp bak_path
            stamp=$(date +%Y%m%d-%H%M%S)
            bak_path="${target}.bak.${stamp}"
            # Avoid collision if called twice in the same second
            local n=1
            while [[ -e "$bak_path" ]]; do
                bak_path="${target}.bak.${stamp}.${n}"
                ((n++))
            done

            $use_sudo cp -a "$target" "$bak_path" || return 1
            echo -e "$(color 46)Backup created:$(creset) $bak_path"
            ;;

        list)
            local -a baks=()
            local f
            for f in "${target}".bak.*; do
                [[ -e "$f" ]] && baks+=("$f")
            done
            if (( ${#baks[@]} == 0 )); then
                echo -e "$(color 3)No backups found for '$target'.$(creset)"
                return 0
            fi
            echo -e "$(bold 51)Backups for $target:$(creset)"
            ls -lh -d "${baks[@]}"
            ;;

        diff)
            local latest
            latest=$(ls -1d "${target}".bak.* 2>/dev/null | sort | tail -n 1)
            if [[ -z "$latest" ]]; then
                echo -e "$(color 3)No backups found for '$target'.$(creset)"
                return 1
            fi
            echo -e "$(bold 51)Diff: $latest  ->  $target$(creset)"
            diff -u --color=auto "$latest" "$target" || true
            ;;

        restore)
            local latest
            latest=$(ls -1d "${target}".bak.* 2>/dev/null | sort | tail -n 1)
            if [[ -z "$latest" ]]; then
                echo -e "$(color 3)No backups found for '$target'.$(creset)"
                return 1
            fi
            echo -e "Latest backup: $(bold 51)$latest$(creset)"
            local confirm
            read -r -p "Restore '$latest' -> '$target'? (y/N): " confirm
            if [[ "$confirm" =~ ^[Yy]$ ]]; then
                if [[ -d "$latest" ]]; then
                    $use_sudo rm -rf "$target"
                fi
                $use_sudo cp -a "$latest" "$target" || return 1
                echo -e "$(color 46)Restored '$target' from '$latest'.$(creset)"
            else
                echo "Cancelled."
            fi
            ;;
    esac
}
