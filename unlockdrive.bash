#!/bin/bash

unlockdrive() {
    local device="$1"

    # List drives and partitions first so you can spot the target easily
    echo "Connected storage devices:"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT
    echo ""

    # Prompt interactively if no argument was passed
    if [[ -z "$device" ]]; then
        read -rp "Enter the partition to unlock (e.g., /dev/sdb1 or sdb1): " device
    fi

    # Stop if input is empty
    if [[ -z "$device" ]]; then
        echo "Error: No device specified."
        return 1
    fi

    # Automatically prepend /dev/ if you only type something like sdb1
    if [[ "$device" != /dev/* ]]; then
        device="/dev/$device"
    fi

    # Verify the target is a valid block device
    if [[ ! -b "$device" ]]; then
        echo "Error: '$device' is not a valid block device."
        return 1
    fi

    # Unmount first if the OS partially mounted it
    if grep -qs "^$device " /proc/mounts; then
        echo "Unmounting $device..."
        sudo umount "$device" || return 1
    fi

    echo "Unlocking $device..."
    sudo ntfsfix -d "$device"
}
