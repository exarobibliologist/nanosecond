#!/bin/bash

# ==============================================================================
# CATEGORY: Disk & Hardware
# USAGE: makeusb
# DESCRIPTION: Interactive USB manager: format (FAT32/exFAT/EXT4/NTFS, MBR/GPT, label), write+verify ISO, or backup USB to .img.zst.
# ==============================================================================
makeusb() {
    echo -e "$(bold 51)=== nanosecond :: makeusb ===$(creset)"
    echo "What would you like to do?"

    local -a options=(
        "Format USB"
        "Copy ISO to USB (with optional SHA256 verify)"
        "Backup USB to Compressed Image (.img.zst)"
        "Exit"
    )

    local PS3="Please select an option: "
    select action in "${options[@]}"; do
        [[ "$action" == "Exit" ]] && return 0

        if [[ "$action" == "Format USB" || "$action" == "Copy ISO to USB"* || "$action" == "Backup USB"* ]]; then
            local -a usb_drives=()
            _ns_list_usb_drives usb_drives

            if (( ${#usb_drives[@]} == 0 )); then
                echo -e "\n$(color 196)No non-root USB drives detected! Please plug one in and try again.$(creset)"
                return 1
            fi

            echo -e "\n$(color 3)Select the target USB drive (root OS disk is automatically excluded):$(creset)"
            local PS3="Target USB: "
            local target=""
            select usb_choice in "${usb_drives[@]}" "Cancel"; do
                [[ "$usb_choice" == "Cancel" ]] && return 0
                if [[ -n "$usb_choice" ]]; then
                    target="${usb_choice%% |*}"
                    break
                else
                    echo "Invalid selection."
                fi
            done

            # ==========================================
            # MODULE 1: FORMAT USB
            # ==========================================
            if [[ "$action" == "Format USB" ]]; then
                echo -e "\nSelect File System format:"
                local PS3="Format: "
                select fs in \
                    "exFAT (Best cross-platform, >4GB files)" \
                    "FAT32 (Universal legacy compatibility, 4GB file limit)" \
                    "EXT4 (Linux native)" \
                    "NTFS (Windows native)" \
                    "Cancel"; do
                    [[ "$fs" == "Cancel" ]] && return 0
                    [[ -z "$fs" ]] && { echo "Invalid selection."; continue; }

                    echo -e "\nSelect Partition Table:"
                    local ptable="msdos"
                    local PS3="Table: "
                    select pt in "MBR / msdos (Max compatibility)" "GPT (Modern UEFI / >2TB drives)"; do
                        [[ "$pt" == GPT* ]] && ptable="gpt"
                        [[ -n "$pt" ]] && break
                    done

                    local vol_label=""
                    read -r -p "Optional Volume Label (leave blank for default): " vol_label

                    echo -e "\n$(bold 196)WARNING: ALL DATA ON $target ($usb_choice) WILL BE ERASED!$(creset)"
                    echo "Format: $fs | Table: $ptable | Label: ${vol_label:-<none>}"
                    local confirm
                    read -r -p "Type YES to confirm: " confirm
                    if [[ "$confirm" != "YES" ]]; then echo "Aborted."; return 1; fi

                    InstallPackageIfNotExist parted || return 1
                    case "$fs" in
                        exFAT*) InstallPackageIfNotExist exfatprogs || return 1 ;;
                        FAT32*) InstallPackageIfNotExist dosfstools || return 1 ;;
                        NTFS*)  InstallPackageIfNotExist ntfs-3g || return 1 ;;
                    esac

                    echo "Unmounting child partitions of $target..."
                    _ns_unmount_children "$target" || return 1

                    echo "Wiping filesystem signatures..."
                    sudo wipefs -a "$target" || return 1

                    echo "Creating $ptable partition table..."
                    sudo parted -s "$target" mklabel "$ptable" || return 1

                    local part
                    part=$(_ns_partition_path "$target" 1)

                    case "$fs" in
                        exFAT*)
                            sudo parted -s "$target" mkpart primary 1MiB 100%
                            sudo partprobe "$target" && sudo udevadm settle
                            if [[ -n "$vol_label" ]]; then
                                sudo mkfs.exfat -n "${vol_label:0:15}" "$part"
                            else
                                sudo mkfs.exfat "$part"
                            fi
                            ;;
                        FAT32*)
                            sudo parted -s "$target" mkpart primary fat32 1MiB 100%
                            sudo partprobe "$target" && sudo udevadm settle
                            if [[ -n "$vol_label" ]]; then
                                sudo mkfs.vfat -F 32 -n "${vol_label:0:11}" "$part"
                            else
                                sudo mkfs.vfat -F 32 "$part"
                            fi
                            ;;
                        EXT4*)
                            sudo parted -s "$target" mkpart primary ext4 1MiB 100%
                            sudo partprobe "$target" && sudo udevadm settle
                            if [[ -n "$vol_label" ]]; then
                                sudo mkfs.ext4 -F -L "${vol_label:0:16}" "$part"
                            else
                                sudo mkfs.ext4 -F "$part"
                            fi
                            ;;
                        NTFS*)
                            sudo parted -s "$target" mkpart primary ntfs 1MiB 100%
                            sudo partprobe "$target" && sudo udevadm settle
                            if [[ -n "$vol_label" ]]; then
                                sudo mkfs.ntfs -f -L "${vol_label:0:32}" "$part"
                            else
                                sudo mkfs.ntfs -f "$part"
                            fi
                            ;;
                    esac

                    sync
                    echo -e "\n$(color 46)Format complete! $part is ready to use.$(creset)\n"
                    return 0
                done

            # ==========================================
            # MODULE 2: COPY ISO TO USB
            # ==========================================
            elif [[ "$action" == "Copy ISO to USB"* ]]; then
                echo -e "\n$(color 3)Enter the path to the ISO file (Tab-completion enabled):$(creset)"
                local iso_file
                read -e -r -p "> " iso_file
                iso_file="${iso_file%"${iso_file##*[![:space:]]}"}"

                if [[ ! -f "$iso_file" ]]; then
                    echo -e "$(color 196)File not found: $iso_file$(creset)"
                    return 1
                fi

                echo -e "\n$(bold 196)WARNING: ALL DATA ON $target ($usb_choice) WILL BE OVERWRITTEN BY:$(creset)"
                echo "  $iso_file ($(du -h "$iso_file" | awk '{print $1}'))"
                local confirm
                read -r -p "Type YES to confirm: " confirm
                if [[ "$confirm" != "YES" ]]; then echo "Aborted."; return 1; fi

                InstallPackageIfNotExist pv || return 1

                echo "Unmounting child partitions of $target..."
                _ns_unmount_children "$target" || return 1

                echo "Wiping filesystem signatures..."
                sudo wipefs -a "$target" || return 1

                echo -e "Writing ISO to $target...\n"
                pv "$iso_file" | sudo dd of="$target" bs=4M oflag=sync status=none
                sync

                local verify_choice
                read -r -p "Verify written USB against ISO SHA256 checksum? (Y/n): " verify_choice
                if [[ ! "$verify_choice" =~ ^[Nn]$ ]]; then
                    local iso_size iso_sha usb_sha
                    iso_size=$(stat -c%s "$iso_file")
                    echo "Computing ISO SHA256..."
                    iso_sha=$(sha256sum "$iso_file" | awk '{print $1}')
                    echo "Reading back $iso_size bytes from $target..."
                    usb_sha=$(sudo head -c "$iso_size" "$target" | pv -s "$iso_size" | sha256sum | awk '{print $1}')
                    if [[ "$iso_sha" == "$usb_sha" ]]; then
                        echo -e "$(color 46)SHA256 VERIFIED MATCH! ($iso_sha)$(creset)"
                    else
                        echo -e "$(bold 196)SHA256 MISMATCH!$(creset)\n  ISO: $iso_sha\n  USB: $usb_sha"
                        return 1
                    fi
                fi

                if command -v udisksctl &>/dev/null; then
                    local eject_choice
                    read -r -p "Safely power off $target now? (Y/n): " eject_choice
                    [[ ! "$eject_choice" =~ ^[Nn]$ ]] && udisksctl power-off -b "$target"
                fi

                echo -e "\n$(color 46)ISO successfully written to $target!$(creset)\n"
                return 0

            # ==========================================
            # MODULE 3: BACKUP USB TO .img.zst
            # ==========================================
            elif [[ "$action" == "Backup USB"* ]]; then
                local default_out="./usb-backup-$(basename "$target")-$(date +%Y%m%d-%H%M%S).img.zst"
                local out_file
                read -e -r -p "Output image path [$default_out]: " out_file
                out_file="${out_file:-$default_out}"

                InstallPackageIfNotExist pv zstd || return 1
                echo "Unmounting child partitions of $target for a consistent snapshot..."
                _ns_unmount_children "$target" || return 1

                local dev_bytes
                dev_bytes=$(lsblk -bno SIZE "$target" | head -n 1)
                echo -e "Imaging $target -> $(color 51)$out_file$(creset)..."
                sudo dd if="$target" bs=4M status=none | pv -s "$dev_bytes" | zstd -T0 -o "$out_file"
                echo -e "\n$(color 46)Backup complete: $out_file ($(du -h "$out_file" | awk '{print $1}'))$(creset)"
                return 0
            fi
        else
            echo "Invalid selection."
        fi
    done
}