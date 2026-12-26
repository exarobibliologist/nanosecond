#!/bin/bash

# ==============================================================================
# CATEGORY: Hybrid Debian
# USAGE: apt-snapshot [create [label] | list | diff [snapA] [snapB] | show <snap>]
# DESCRIPTION: Snapshots exact installed package versions & /etc/apt configs before risky upgrades and diffs state changes.
# ==============================================================================
apt-snapshot() {
    local snap_root="$NANOSECOND_CONFIG_DIR/apt-snapshots"
    mkdir -p "$snap_root"

    local sub="${1:-list}"
    shift 2>/dev/null || true

    case "$sub" in
        create|new|save)
            local label="${1:-manual}"
            label="${label//[^a-zA-Z0-9._-]/_}"
            local snap_id
            snap_id="$(date +%Y%m%d-%H%M%S)_${label}"
            local snap_dir="$snap_root/$snap_id"
            mkdir -p "$snap_dir"

            echo -e "$(bold 51)Creating APT snapshot: $snap_id$(creset)"
            dpkg-query -W -f='${Package}=${Version}\n' 2>/dev/null | sort > "$snap_dir/packages.versions"
            apt-mark showmanual 2>/dev/null | sort > "$snap_dir/packages.manual"
            if [[ -d /etc/apt ]]; then
                tar czf "$snap_dir/etc-apt.tar.gz" -C /etc apt/sources.list apt/sources.list.d apt/preferences.d 2>/dev/null || true
            fi

            local count
            count=$(wc -l < "$snap_dir/packages.versions")
            echo -e "$(color 46)Snapshot saved to $snap_dir ($count packages recorded).$(creset)"

            # Optional integration with Timeshift if installed
            if command -v timeshift &>/dev/null && [[ -t 0 ]]; then
                local ts_choice
                read -r -p "Timeshift detected! Also create a filesystem snapshot? (y/N): " ts_choice
                if [[ "$ts_choice" =~ ^[Yy]$ ]]; then
                    sudo timeshift --create --comments "nanosecond apt-snapshot: $label"
                fi
            fi
            ;;

        list|ls)
            echo -e "$(bold 51)=== APT Snapshots ($snap_root) ===$(creset)"
            local -a snaps=()
            local d
            for d in "$snap_root"/*; do
                [[ -d "$d" ]] && snaps+=("$d")
            done
            if (( ${#snaps[@]} == 0 )); then
                echo -e "  $(color 8)(No snapshots yet. Run 'apt-snapshot create before-upgrade')$(creset)"
                return 0
            fi
            for d in "${snaps[@]}"; do
                local n c
                n=$(basename "$d")
                c=$(wc -l < "$d/packages.versions" 2>/dev/null || echo 0)
                printf "  %-34s (%s packages)\n" "$n" "$c"
            done
            ;;

        diff)
            local -a snaps=()
            local d
            for d in "$snap_root"/*; do
                [[ -d "$d" ]] && snaps+=("$d")
            done
            if (( ${#snaps[@]} == 0 )); then
                echo -e "$(color 3)No snapshots exist to compare against.$(creset)"
                return 1
            fi

            local snap_a="${1:-}"
            local snap_b="${2:-}"
            local file_a="" file_b="" tmp_now=""

            if [[ -z "$snap_a" ]]; then
                # Compare latest snapshot against LIVE current system!
                file_a="${snaps[${#snaps[@]}-1]}/packages.versions"
                snap_a="$(basename "${snaps[${#snaps[@]}-1]}")"
            else
                file_a="$snap_root/$snap_a/packages.versions"
            fi

            if [[ ! -f "$file_a" ]]; then
                echo -e "$(color 196)Snapshot not found: $snap_a$(creset)"
                return 1
            fi

            if [[ -z "$snap_b" ]]; then
                snap_b="LIVE SYSTEM"
                tmp_now=$(mktemp)
                dpkg-query -W -f='${Package}=${Version}\n' 2>/dev/null | sort > "$tmp_now"
                file_b="$tmp_now"
            else
                file_b="$snap_root/$snap_b/packages.versions"
                if [[ ! -f "$file_b" ]]; then
                    echo -e "$(color 196)Snapshot not found: $snap_b$(creset)"
                    return 1
                fi
            fi

            echo -e "$(bold 51)=== Package Diff: $snap_a  ->  $snap_b ===$(creset)"
            python3 - "$file_a" "$file_b" <<'PY'
import sys

def load(path):
    d = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if "=" in line:
                k, v = line.split("=", 1)
                d[k] = v
    return d

a = load(sys.argv[1])
b = load(sys.argv[2])

added = sorted(set(b) - set(a))
removed = sorted(set(a) - set(b))
changed = sorted(k for k in (set(a) & set(b)) if a[k] != b[k])

if not (added or removed or changed):
    print("  \033[32mNo package differences!\033[0m")
    sys.exit(0)

if added:
    print(f"\n  \033[1;32m+ Added ({len(added)}):\033[0m")
    for k in added:
        print(f"    + {k} ({b[k]})")

if removed:
    print(f"\n  \033[1;31m- Removed ({len(removed)}):\033[0m")
    for k in removed:
        print(f"    - {k} ({a[k]})")

if changed:
    print(f"\n  \033[1;33m~ Version Changed ({len(changed)}):\033[0m")
    for k in changed:
        print(f"    ~ {k}: {a[k]}  ->  {b[k]}")
PY
            [[ -n "$tmp_now" ]] && rm -f "$tmp_now"
            ;;

        show)
            local name="${1:-}"
            local target="$snap_root/$name/packages.versions"
            if [[ -z "$name" || ! -f "$target" ]]; then
                echo "Usage: apt-snapshot show <snapshot_name>"
                return 1
            fi
            less -F -X "$target"
            ;;

        -h|--help|help)
            cat <<EOF
Usage: apt-snapshot <subcommand> [args]

Subcommands:
  create [label]        Snapshot exact dpkg package versions & /etc/apt configs
  list                  List all saved snapshots
  diff [snapA] [snapB]  Compare latest snapshot vs LIVE system (or two snapshots)
  show <snapshot>       View recorded package versions in a snapshot
EOF
            ;;
        *)
            echo "Unknown subcommand: $sub (try 'apt-snapshot --help')"
            return 1
            ;;
    esac
}
