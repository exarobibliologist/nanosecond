#!/bin/bash

# ==============================================================================
# CATEGORY: Disk & Hardware
# USAGE: unlockdrive [partition]
# DESCRIPTION: Repairs dirty/hibernated NTFS removable partitions via ntfsfix -d with interactive NTFS picker and optional remount.
# ==============================================================================
unlockdrive() {
    local device="${1:-}"

    InstallPackageIfNotExist ntfs-3g || return 1

    if [[ -z "$device" ]]; then
        local -a ntfs_parts=()
        local line
        while IFS= read -r line; do
            [[ -n "$line" ]] && ntfs_parts+=("$line")
        done < <(lsblk -lnpo NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT 2>/dev/null \
                 | awk '$3 ~ /^ntfs/ { printf "%s | %s | %s | %s\n", $1, $2, ($4 ? $4 : "(no label)"), ($5 ? $5 : "unmounted") }')

        if (( ${#ntfs_parts[@]} > 0 )); then
            echo -e "$(bold 51)Detected NTFS partitions:$(creset)"
            local PS3="Select NTFS partition to unlock: "
            select choice in "${ntfs_parts[@]}" "Enter device path manually" "Cancel"; do
                [[ "$choice" == "Cancel" ]] && return 0
                if [[ "$choice" == "Enter device path manually" ]]; then
                    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT
                    read -r -p "Enter partition (e.g., /dev/sdb1 or sdb1): " device
                    break
                elif [[ -n "$choice" ]]; then
                    device="${choice%% |*}"
                    break
                fi
            done
        else
            echo "No NTFS partitions auto-detected. All block devices:"
            lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT
            echo ""
            read -r -p "Enter partition to unlock (e.g., /dev/sdb1 or sdb1): " device
        fi
    fi

    if [[ -z "$device" ]]; then
        echo "Error: No device specified."
        return 1
    fi

    [[ "$device" != /dev/* ]] && device="/dev/$device"

    if [[ ! -b "$device" ]]; then
        echo -e "$(color 196)Error: '$device' is not a valid block device.$(creset)"
        return 1
    fi

    # Unmount cleanly if mounted
    if findmnt -n "$device" &>/dev/null; then
        echo "Unmounting $device..."
        sudo umount "$device" || return 1
    fi

    echo -e "Unlocking $(bold 51)$device$(creset)..."
    sudo ntfsfix -d "$device" || return 1

    if command -v udisksctl &>/dev/null; then
        local remount
        read -r -p "Remount $device now? (Y/n): " remount
        if [[ ! "$remount" =~ ^[Nn]$ ]]; then
            udisksctl mount -b "$device"
        fi
    fi
}
