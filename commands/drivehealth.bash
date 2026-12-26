#!/bin/bash

# ==============================================================================
# CATEGORY: Disk & Hardware
# USAGE: drivehealth [test <device>]
# DESCRIPTION: SMART & NVMe disk health dashboard (temp, SMART status, power-on hours, wear/sectors) with short self-test trigger.
# ==============================================================================
drivehealth() {
    InstallPackageIfNotExist smartmontools || return 1

    if [[ "${1:-}" == "test" ]]; then
        local dev="${2:-}"
        if [[ -z "$dev" ]]; then
            echo "Usage: drivehealth test </dev/sdX|/dev/nvme0n1>"
            return 1
        fi
        [[ "$dev" != /dev/* ]] && dev="/dev/$dev"
        echo -e "$(bold 51)Starting SMART short self-test on $dev...$(creset)"
        sudo smartctl -t short "$dev"
        echo -e "$(color 8)Check results in ~2 minutes with: sudo smartctl -l selftest $dev$(creset)"
        return $?
    fi

    echo -e "$(bold 51)============================================================================$(creset)"
    echo -e "$(bold 51)                 nanosecond :: SMART & Storage Health                       $(creset)"
    echo -e "$(bold 51)============================================================================$(creset)\n"

    printf "  %-14s %-8s %-22s %-8s %-6s %-8s %s\n" "DEVICE" "SIZE" "MODEL" "HEALTH" "TEMP" "HOURS" "WEAR / ERRORS"
    printf "  %s\n" "--------------------------------------------------------------------------------"

    local dev size model
    while read -r dev size model; do
        [[ -z "$dev" ]] && continue
        model="${model:-Unknown}"
        local smart_json health="N/A" temp="-" hours="-" extra="-"
        smart_json=$(sudo smartctl -j -H -A "$dev" 2>/dev/null || true)

        if [[ -n "$smart_json" ]] && command -v jq &>/dev/null; then
            local passed
            passed=$(jq -r '.smart_status.passed // "null"' <<< "$smart_json" 2>/dev/null)
            case "$passed" in
                true)  health="$(color 46)PASS$(creset)" ;;
                false) health="$(bold 196)FAIL!$(creset)" ;;
                *)     health="$(color 8)N/A$(creset)" ;;
            esac

            local t_val h_val
            t_val=$(jq -r '.temperature.current // empty' <<< "$smart_json" 2>/dev/null)
            [[ -n "$t_val" ]] && temp="${t_val}C"

            h_val=$(jq -r '.power_on_time.hours // empty' <<< "$smart_json" 2>/dev/null)
            [[ -n "$h_val" ]] && hours="${h_val}h"

            local nvme_wear realloc pending
            nvme_wear=$(jq -r '.nvme_smart_health_information_log.percentage_used // empty' <<< "$smart_json" 2>/dev/null)
            if [[ -n "$nvme_wear" ]]; then
                extra="NVMe wear: ${nvme_wear}%"
            else
                realloc=$(jq -r '.ata_smart_attributes.table[]? | select(.id == 5) | .raw.value' <<< "$smart_json" 2>/dev/null | head -n1)
                pending=$(jq -r '.ata_smart_attributes.table[]? | select(.id == 197) | .raw.value' <<< "$smart_json" 2>/dev/null | head -n1)
                [[ -n "$realloc" || -n "$pending" ]] && extra="Realloc:${realloc:-0} Pend:${pending:-0}"
            fi
        fi

        printf "  %-14s %-8s %-22.22s %-17b %-6s %-8s %s\n" "$dev" "$size" "$model" "$health" "$temp" "$hours" "$extra"
    done < <(lsblk -dpno NAME,SIZE,MODEL,TYPE 2>/dev/null | awk '$NF=="disk" { $NF=""; print }')

    echo -e "\n$(bold 51)--- Mounted Filesystem Free Space ---$(creset)"
    df -h -x tmpfs -x devtmpfs -x squashfs 2>/dev/null | sed 's/^/  /'
    echo -e "\n$(color 8)Tip: Trigger a 2-minute hardware check with 'drivehealth test /dev/sda'.$(creset)"
}
