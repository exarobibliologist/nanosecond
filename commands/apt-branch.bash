#!/bin/bash

# ==============================================================================
# CATEGORY: Hybrid Debian
# USAGE: apt-branch <package> [suite]  |  apt-branch --list  |  apt-branch --unpin <package>
# DESCRIPTION: Compares package versions across Debian suites, runs a FrankenDebian blast-radius check, and manages per-package pins.
# ==============================================================================

_apt_branch_list_pins() {
    echo -e "$(bold 51)=== Active nanosecond Per-Package Pins (/etc/apt/preferences.d/pin-*) ===$(creset)"
    local found=false f pkg pin prio
    for f in /etc/apt/preferences.d/pin-*; do
        [[ -f "$f" ]] || continue
        found=true
        pkg=$(awk '/^Package:/ {print $2; exit}' "$f")
        pin=$(awk '/^Pin:/ {$1=""; sub(/^ /,""); print; exit}' "$f")
        prio=$(awk '/^Pin-Priority:/ {print $2; exit}' "$f")
        printf "  %-28s %-34s priority=%s  (%s)\n" "$pkg" "$pin" "$prio" "$(basename "$f")"
    done
    if [[ "$found" == false ]]; then
        echo -e "  $(color 8)(No per-package pins created yet)$(creset)"
    fi
}

_apt_branch_unpin() {
    local pkg="$1"
    if [[ -z "$pkg" ]]; then
        echo "Usage: apt-branch --unpin <package>"
        return 1
    fi
    local safe_name="${pkg//[^a-zA-Z0-9._+-]/_}"
    local pin_file="/etc/apt/preferences.d/pin-${safe_name}"
    if [[ ! -f "$pin_file" ]]; then
        echo -e "$(color 3)No pin file found at $pin_file$(creset)"
        return 1
    fi
    sudo rm -v "$pin_file"
    echo -e "$(color 46)Removed pin for '$pkg'. Future upgrades will follow default sourcestopper priorities.$(creset)"
}

apt-branch() {
    case "${1:-}" in
        ""|-h|--help)
            cat <<EOF
Usage:
  apt-branch <package> [suite]   Inspect versions across suites, simulate blast radius, & optionally install/pin
  apt-branch --list              List all managed per-package pins (/etc/apt/preferences.d/pin-*)
  apt-branch --unpin <package>   Remove a managed per-package pin

Suites typically available with nanosecond:
  stable | stable-backports | testing | unstable | experimental
EOF
            return 0
            ;;
        --list|-l)
            _apt_branch_list_pins
            return 0
            ;;
        --unpin|-u)
            _apt_branch_unpin "${2:-}"
            return $?
            ;;
    esac

    local pkg="$1"
    local chosen_suite="${2:-}"

    local policy_out
    policy_out=$(apt-cache policy "$pkg" 2>/dev/null)
    if [[ -z "$policy_out" ]] || grep -q "Unable to locate package" <<< "$policy_out"; then
        echo -e "$(color 196)Package '$pkg' not found in APT cache.$(creset)"
        return 1
    fi

    echo -e "\n$(bold 51)=== Cross-Suite Policy for '$pkg' ===$(creset)"
    # Colorized suite table parsed from apt-cache policy
    python3 - "$pkg" <<< "$policy_out" <<'PY'
import re, sys

pkg = sys.argv[1]
lines = sys.stdin.read().splitlines()
installed = candidate = "(none)"
versions = []
cur_ver = None
cur_mark = ""

for line in lines:
    if line.strip().startswith("Installed:"):
        installed = line.split(":", 1)[1].strip()
    elif line.strip().startswith("Candidate:"):
        candidate = line.split(":", 1)[1].strip()
    elif re.match(r"^\s{2,5}(\*\*\*\s+)?\S+\s+\d+", line):
        m = re.match(r"^\s*(\*\*\*)?\s*(\S+)\s+(\d+)", line)
        if m:
            cur_mark = "★" if m.group(1) else " "
            cur_ver = (cur_mark, m.group(2), m.group(3), [])
            versions.append(cur_ver)
    elif cur_ver is not None and re.match(r"^\s+\d+\s+", line):
        parts = line.strip().split(None, 2)
        if len(parts) >= 3:
            cur_ver[3].append((parts[0], parts[2]))

print(f"  Installed : \033[1;36m{installed}\033[0m")
print(f"  Candidate : \033[1;32m{candidate}\033[0m\n")
print(f"  {'':2} {'VERSION':<30} {'PIN':>5}  {'SOURCE / SUITE'}")
print("  " + "-" * 76)
for mark, ver, prio, srcs in versions:
    src_str = ", ".join(s for _, s in srcs) or "local / dpkg status"
    clr = "\033[32m" if "stable" in src_str and "backports" not in src_str else \
          "\033[36m" if "backports" in src_str else \
          "\033[33m" if "testing" in src_str else \
          "\033[35m" if "unstable" in src_str or "sid" in src_str else \
          "\033[31m" if "experimental" in src_str else "\033[37m"
    print(f"  {mark}  {clr}{ver:<30}\033[0m {prio:>5}  {src_str}")
PY

    if [[ -z "$chosen_suite" ]]; then
        echo ""
        local PS3="Select suite to simulate & evaluate (or Exit): "
        select s in "stable" "stable-backports" "testing" "unstable" "experimental" "Exit"; do
            [[ "$s" == "Exit" || -z "$s" ]] && return 0
            chosen_suite="$s"
            break
        done
    fi

    echo -e "\n$(bold 3)=== FrankenDebian Blast-Radius Simulation (-t $chosen_suite) ===$(creset)"
    local sim_out
    if ! sim_out=$(apt-get -s -t "$chosen_suite" install "$pkg" 2>&1); then
        echo -e "$(color 196)Simulation failed for '$pkg' from '$chosen_suite':$(creset)"
        echo "$sim_out"
        return 1
    fi

    local inst_count remv_count
    inst_count=$(grep -c '^Inst ' <<< "$sim_out" || true)
    remv_count=$(grep -c '^Remv ' <<< "$sim_out" || true)

    echo -e "  Packages to install/upgrade : $(bold 51)$inst_count$(creset)"
    echo -e "  Packages to REMOVE          : $(bold 196)$remv_count$(creset)"

    # Danger check: core system libraries or package removals!
    local core_hits
    core_hits=$(grep -E '^Inst (libc6|libc-bin|libstdc\+\+6|systemd|dpkg|apt|gcc-[0-9]+-base|init|linux-image)' <<< "$sim_out" || true)

    if [[ -n "$core_hits" || "$remv_count" -gt 0 ]]; then
        echo -e "\n$(bold 196)!!! HIGH FRANKENDEBIAN RISK DETECTED !!!$(creset)"
        [[ -n "$core_hits" ]] && echo -e "$(color 196)Would upgrade critical core packages:$(creset)\n$core_hits"
        (( remv_count > 0 )) && echo -e "$(color 196)Would REMOVE existing packages:$(creset)\n$(grep '^Remv ' <<< "$sim_out")"
        echo -e "$(color 3)Recommendation: Check 'stable-backports' or Flatpak before pulling this from '$chosen_suite'.$(creset)"
    else
        echo -e "$(color 46)Clean blast radius: no core glibc/systemd upgrades and zero package removals.$(creset)"
    fi

    echo -e "\n$(color 8)Detailed actions (first 25 lines):$(creset)"
    grep -E '^(Inst|Remv|Conf) ' <<< "$sim_out" | head -n 25

    echo ""
    local action
    read -r -p "Action: [I]nstall one-shot, [P]in & install (tracks $chosen_suite), or [C]ancel? [C]: " action
    case "${action,,}" in
        i)
            sudo apt install -t "$chosen_suite" "$pkg"
            ;;
        p)
            local safe_name="${pkg//[^a-zA-Z0-9._+-]/_}"
            local pin_file="/etc/apt/preferences.d/pin-${safe_name}"
            local origin="Debian"
            [[ "$chosen_suite" == *backports* ]] && origin="Debian Backports"
            echo -e "Writing scoped pin to $(bold 51)$pin_file$(creset)..."
            sudo tee "$pin_file" >/dev/null <<EOF
# Managed by nanosecond apt-branch ($(date +%Y-%m-%d))
Package: ${pkg}
Pin: release o=${origin},a=${chosen_suite}
Pin-Priority: 950
EOF
            sudo apt install -t "$chosen_suite" "$pkg"
            echo -e "$(color 46)Pinned '$pkg' to '$chosen_suite' (priority 950). Unpin anytime with: apt-branch --unpin $pkg$(creset)"
            ;;
        *)
            echo "Cancelled. No changes made."
            ;;
    esac
}

complete -F _custom_apt_complete apt-branch
