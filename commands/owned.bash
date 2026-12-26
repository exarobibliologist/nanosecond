#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: owned <file_or_directory>
# DESCRIPTION: Interactively takes ownership (chown) or applies validated octal permissions (chmod) with a cheat table.
# ==============================================================================
owned() {
    if [[ -z "${1:-}" || ! -e "$1" ]]; then
        echo -e "$(color 196)Please provide a valid file or directory: owned <path>$(creset)"
        return 1
    fi

    local target="$1"
    local PS3="Choose an action for '$target': "

    select ownchoice in "Own the file/directory" "Change Access Permissions" "Exit"; do
        case "$ownchoice" in
            "Own the file/directory")
                echo -e "Target = $(bold 51)$target$(creset)\nPress Ctrl+C to abort if this is incorrect."
                pressanykey
                sudo chown -R "$iamme:$iamme" "$target"
                echo -e "$(color 46)Ownership of '$target' transferred to $iamme.$(creset)"
                return 0
                ;;
            "Change Access Permissions")
                echo -e "$(color 8)-------------------------------------------------------------------------------------------------$(creset)"
                echo -e "$(color 8)|$(creset)       Owner                   $(color 8)|$(creset)       Group                   $(color 8)|$(creset)       Others                  $(color 8)|$(creset)"
                echo -e "$(color 8)|$(creset)$(color 1)(R)$(creset)ead, $(color 2)(W)$(creset)rite, $(color 3)(E)$(creset)xecute     $(color 8)|$(creset)$(color 1)(R)$(creset)ead, $(color 2)(W)$(creset)rite, $(color 3)(E)$(creset)xecute     $(color 8)|$(creset)$(color 1)(R)$(creset)ead, $(color 2)(W)$(creset)rite, $(color 3)(E)$(creset)xecute     $(color 8)|$(creset)"
                echo -e "$(color 8)-------------------------------------------------------------------------------------------------$(creset)"
                echo
                echo -e "$(color 1)0$(color 2)0$(color 3)0$(creset) = 0 (Completely locked)\n$(color 1)0$(color 2)0$(color 3)1$(creset) = 1 (Execute only)\n$(color 1)0$(color 2)1$(color 3)0$(creset) = 2 (Write only)\n$(color 1)0$(color 2)1$(color 3)1$(creset) = 3 (Write and execute)\n$(color 1)1$(color 2)0$(color 3)0$(creset) = 4 (Read only)\n$(color 1)1$(color 2)0$(color 3)1$(creset) = 5 (Read and execute)\n$(color 1)1$(color 2)1$(color 3)0$(creset) = 6 (Read and write)\n$(color 1)1$(color 2)1$(color 3)1$(creset) = 7 (Full access)"
                echo
                local permnum
                read -r -p "Enter permissions number desired (e.g., 755): " permnum
                if [[ ! "$permnum" =~ ^[0-7]{3,4}$ ]]; then
                    echo -e "$(color 196)Invalid input! Permissions must be 3 or 4 octal digits (0-7).$(creset)"
                    return 1
                fi
                pressanykey
                sudo chmod -R "$permnum" "$target"
                echo -e "$(color 46)Permissions of '$target' changed to $permnum.$(creset)"
                return 0
                ;;
            "Exit")
                return 0
                ;;
            *)
                echo -e "$(color 3)Invalid selection.$(creset)"
                ;;
        esac
    done
}