#!/bin/bash
# ==============================================================================
# nanosecond - Safe USB & Block Device Helpers
# ==============================================================================

# Return the base disk device hosting '/' (e.g., /dev/nvme0n1 or /dev/sda)
_ns_root_disk() {
    local src pkname
    src=$(findmnt -n -o SOURCE / 2>/dev/null) || return 1
    pkname=$(lsblk -no PKNAME "$src" 2>/dev/null | head -n 1)
    if [[ -n "$pkname" ]]; then
        # Handle stacked devices (e.g., LUKS/LVM) by climbing until top disk
        local parent="$pkname" next
        while next=$(lsblk -no PKNAME "/dev/$parent" 2>/dev/null | head -n 1) && [[ -n "$next" ]]; do
            parent="$next"
        done
        echo "/dev/$parent"
    else
        echo "$src"
    fi
}

# Parse lsblk JSON (or raw lsblk lines) into safe "DEV | SIZE | MODEL" entries for USB drives,
# explicitly excluding the root OS disk! Accepts optional JSON input via $2 for unit testing.
_ns_list_usb_drives() {
    local -n _out_usb=$1
    local json_input="${2:-}"
    local root_disk="${3:-$(_ns_root_disk 2>/dev/null)}"
    _out_usb=()

    if [[ -z "$json_input" ]] && command -v lsblk &>/dev/null; then
        json_input=$(lsblk -J -d -p -o NAME,TRAN,SIZE,MODEL,TYPE 2>/dev/null || true)
    fi

    if [[ -n "$json_input" ]] && command -v jq &>/dev/null; then
        local line
        while IFS= read -r line; do
            [[ -n "$line" ]] && _out_usb+=("$line")
        done < <(jq -r --arg root "$root_disk" '
            .blockdevices[]?
            | select(.tran == "usb" and .type == "disk" and .name != $root)
            | "\(.name) | \(.size // "?") | \((.model // "USB Drive") | gsub("^\\s+|\\s+$"; ""))"
        ' <<< "$json_input" 2>/dev/null)
        return 0
    fi

    # Fallback without jq: put MODEL last so spaces in model names never shift TRAN!
    local dev tran size model
    while read -r dev tran size model; do
        [[ "$tran" == "usb" && "$dev" != "$root_disk" ]] || continue
        model="${model:-USB Drive}"
        _out_usb+=("$dev | $size | $model")
    done < <(lsblk -dpno NAME,TRAN,SIZE,MODEL 2>/dev/null)
}

# Build correct partition path (/dev/sdb + 1 -> /dev/sdb1; /dev/mmcblk0 + 1 -> /dev/mmcblk0p1)
_ns_partition_path() {
    local dev="$1"
    local num="${2:-1}"
    if [[ "$dev" =~ [0-9]$ ]]; then
        echo "${dev}p${num}"
    else
        echo "${dev}${num}"
    fi
}

# Safely unmount only mounted child partitions of a target disk (never globs like /dev/sdb*)
_ns_unmount_children() {
    local dev="$1"
    local part
    while IFS= read -r part; do
        [[ -z "$part" || "$part" == "$dev" ]] && continue
        if findmnt -n "$part" &>/dev/null; then
            echo "  Unmounting $part..."
            sudo umount "$part" || return 1
        fi
    done < <(lsblk -lnpo NAME "$dev" 2>/dev/null)
    return 0
}
