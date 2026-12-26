#!/bin/bash

# ==============================================================================
# CATEGORY: Hybrid Debian
# USAGE: apt-audit [--verbose]
# DESCRIPTION: Hybrid Debian health dashboard: package counts by suite, held packages, residual configs, broken deps, and reboot status.
# ==============================================================================
apt-audit() {
    local verbose=false
    [[ "${1:-}" == "--verbose" || "${1:-}" == "-v" ]] && verbose=true

    echo -e "$(bold 51)================================================================$(creset)"
    echo -e "$(bold 51)          nanosecond :: Hybrid Debian Health Audit              $(creset)"
    echo -e "$(bold 51)================================================================$(creset)\n"

    # 1. OS & Kernel / Reboot Status
    local os_pretty running_k newest_k
    os_pretty=$(grep -m1 '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '"')
    running_k=$(uname -r)
    newest_k=$(ls -1 /boot/vmlinuz-* 2>/dev/null | sed 's|.*/vmlinuz-||' | sort -V | tail -n 1)

    echo -e "$(bold 255)System:$(creset) ${os_pretty:-Unknown Linux}"
    echo -e "$(bold 255)Running Kernel:$(creset) $running_k"
    if [[ -f /var/run/reboot-required ]] || { [[ -n "$newest_k" && "$newest_k" != "$running_k" ]]; }; then
        echo -e "$(bold 196)Reboot Status : REBOOT RECOMMENDED$(creset) (installed kernel: ${newest_k:-flag present})"
    else
        echo -e "$(color 46)Reboot Status : Up to date (no kernel mismatch or reboot flag)$(creset)"
    fi

    # 2. Installed packages breakdown (avoid redundant apt-mark cache reloads)
    local total_pkgs manual_pkgs auto_pkgs
    total_pkgs=$(dpkg-query -W -f='${Status}\n' 2>/dev/null | grep -c '^install ok installed$' || echo 0)
    manual_pkgs=$(apt-mark showmanual 2>/dev/null | wc -l || echo 0)
    auto_pkgs=$(( total_pkgs - manual_pkgs ))
    (( auto_pkgs < 0 )) && auto_pkgs=0
    echo -e "\n$(bold 51)--- Package Inventory ---$(creset)"
    printf "  Total installed : %s  (Manual: %s | Auto: %s)\n" "$total_pkgs" "$manual_pkgs" "$auto_pkgs"

    # 3. Suite breakdown (uses apt-show-versions if available, else apt-cache policy fast summary)
    echo -e "\n$(bold 51)--- Installed Packages by Suite / Origin ---$(creset)"
    if command -v apt-show-versions &>/dev/null; then
        apt-show-versions 2>/dev/null | awk '
            {
                if ($0 ~ /No available version in archive/) { suites["local/obsolete"]++ }
                else if (match($1, /\/([^ ]+)/, m))        { suites[m[1]]++ }
                else if (match($2, /\/([^ ]+)/, m))        { suites[m[1]]++ }
                else                                       { suites["other"]++ }
            }
            END {
                for (s in suites) printf "  %-24s : %d\n", s, suites[s]
            }
        ' | sort -t: -k2 -rn
    else
        echo -e "  $(color 8)Tip: Install 'apt-show-versions' for exact per-suite breakdown across all packages.$(creset)"
        # Lightweight check of configured suites from apt-cache policy
        apt-cache policy 2>/dev/null | awk '
            /^[[:space:]]+[0-9]+ / { prio = $1; url = $2 }
            /release / {
                if (match($0, /a=([^,]+)/, m)) {
                    key = m[1] " (pin " prio ")"
                    seen[key] = 1
                }
            }
            END {
                for (k in seen) printf "  Configured suite: %s\n", k
            }
        ' | sort
    fi

    # 4. Held packages (fast dpkg-query lookup instead of reloading apt cache)
    echo -e "\n$(bold 51)--- Held Packages ---$(creset)"
    local holds
    holds=$(dpkg-query -W -f='${Status}\t${Package}\n' 2>/dev/null | awk -F'\t' '$1 ~ /^hold / {print $2}')
    if [[ -n "$holds" ]]; then
        echo -e "$(color 3)$holds$(creset)"
    else
        echo -e "  $(color 46)None$(creset)"
    fi

    # 5. Residual config files (rc state)
    echo -e "\n$(bold 51)--- Residual Removed Package Configs (dpkg rc) ---$(creset)"
    local rc_pkgs rc_count
    rc_pkgs=$(dpkg-query -W -f='${Status}\t${Package}\n' 2>/dev/null | awk -F'\t' '$1 == "deinstall ok config-files" {print $2}')
    rc_count=$(grep -c . <<< "$rc_pkgs" || true)
    if (( rc_count > 0 )); then
        echo -e "  $(color 3)$rc_count leftover config package(s) found.$(creset)"
        if [[ "$verbose" == true ]]; then
            echo "$rc_pkgs" | sed 's/^/    /'
        else
            echo -e "  $(color 8)Run 'apt-audit --verbose' to list, or purge with: sudo apt purge \$(dpkg -l | awk '/^rc/{print \$2}')$(creset)"
        fi
    else
        echo -e "  $(color 46)Clean (0 residual configs)$(creset)"
    fi

    # 6. Broken / half-configured packages
    echo -e "\n$(bold 51)--- Dependency & DPKG Integrity ---$(creset)"
    local audit_out
    audit_out=$(dpkg --audit 2>/dev/null)
    if [[ -n "$audit_out" ]]; then
        echo -e "$(bold 196)Issues detected by dpkg --audit:$(creset)\n$audit_out"
    else
        echo -e "  $(color 46)dpkg database healthy (0 half-installed/broken packages)$(creset)"
    fi

    # 7. Active custom pins
    echo ""
    if type -t _apt_branch_list_pins &>/dev/null; then
        _apt_branch_list_pins
    fi
}
