#!/bin/bash

# ==============================================================================
# CATEGORY: Disk & Hardware
# USAGE: forcefsck
# DESCRIPTION: Detects root disk type (NVMe/SATA/SSD/HDD) and filesystem, then schedules a real next-boot fsck.
# ==============================================================================
forcefsck() {
    local root_src root_fstype is_rotational
    root_src=$(findmnt -n -o SOURCE /)
    root_fstype=$(findmnt -n -o FSTYPE /)
    is_rotational=$(lsblk -ndo ROTA "$root_src" 2>/dev/null | head -n 1)

    echo -e "$(bold 3)--- HARDWARE & FILESYSTEM PRE-CHECK ---$(creset)"
    echo -e "Root device     : $(bold 51)$root_src$(creset)"
    echo -e "Filesystem type : $(bold 51)$root_fstype$(creset)"
    if [[ "$is_rotational" == "0" ]]; then
        echo -e "Storage medium  : $(bold 46)SSD / NVMe detected$(creset) (fsck will be fast)"
    elif [[ "$is_rotational" == "1" ]]; then
        echo -e "Storage medium  : $(bold 39)Spinning HDD detected$(creset) (scan may take several minutes)"
    else
        echo -e "Storage medium  : $(color 8)Virtual / unknown rotational flag$(creset)"
    fi

    # Guard against filesystems that do NOT use traditional e2fsck on boot
    case "$root_fstype" in
        btrfs)
            echo -e "\n$(color 3)Root filesystem is Btrfs — traditional boot fsck is a no-op on Btrfs.$(creset)"
            echo "Use 'sudo btrfs scrub start /' for online integrity checks instead."
            return 1
            ;;
        xfs)
            echo -e "\n$(color 3)Root filesystem is XFS — boot fsck is a no-op on XFS.$(creset)"
            echo "Boot a live USB and run 'xfs_repair' if repair is needed."
            return 1
            ;;
    esac

    echo -e "\n$(bold 196)CRITICAL: SYSTEM WILL REBOOT IMMEDIATELY TO RUN FILESYSTEM CHECK.$(creset)"
    local confirm
    read -r -p "Continue? (y/N): " confirm
    [[ ! "$confirm" =~ ^[Yy]$ ]] && { echo "Aborted."; return 1; }

    if [[ "$root_fstype" =~ ^ext[234]$ ]] && command -v tune2fs &>/dev/null; then
        echo "Scheduling ext filesystem check via tune2fs (-c 1) on $root_src..."
        sudo tune2fs -c 1 "$root_src" || return 1
        echo -e "$(color 8)Note: After reboot, reset max-mount-count back to default with 'sudo tune2fs -c -1 $root_src'.$(creset)"
    else
        echo "Falling back to /forcefsck marker..."
        sudo touch /forcefsck
    fi

    echo "Rebooting now..."
    sudo systemctl reboot
}