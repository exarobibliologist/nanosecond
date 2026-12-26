#!/bin/bash

# ==============================================================================
# CATEGORY: Fun & Games
# USAGE: zangmath [--curses]
# DESCRIPTION: Zangband XP/sacrifice calculator (CLI prompt or curses TUI with --curses).
# ==============================================================================
zangmath() {
    if [[ "${1:-}" == "--curses" ]]; then
        python3 "$NANOSECOND_DIR/Python/zangmath-curses.py"
        return $?
    fi

    local xp gimme factor calc1 calc2 calc3 smallest
    echo -e "What's the Current XP?\n"
    read -r xp

    local -A zangmenu=(
        ["BOOKS/BONES"]=100000
        ["EVERBURNING/PHIAL/STAR"]=50000
        ["RODS/STAFF/WAND/JEWELERY"]=12500
        ["WEAPONS/ARMOR"]=10000
        ["OIL FLASKS/TORCHES/LANTERNS"]=7500
        ["SCROLLS"]=5000
        ["FOOD/POTIONS"]=1000
        ["MONEY"]=1
    )

    local PS3="Select an option: "
    select key in "${!zangmenu[@]}" "QUIT"; do
        if [[ "$key" == "QUIT" || -z "$key" ]]; then
            echo "Exiting."
            return 0
        elif [[ -n "${zangmenu[$key]:-}" ]]; then
            read -r -p "How many are you converting? " gimme
            factor=${zangmenu[$key]}
            calc1=$(echo "scale=9; e(l($gimme * $factor) / 15)" | bc -l)
            calc2=$(echo "$xp + ($gimme * $factor)" | bc -l)
            calc3=$(echo "scale=9; $xp * e(l($gimme * $factor) / 15)" | bc -l)
            smallest=$(printf "%s\n" "$calc2" "$calc3" | sort -n | head -1)
            clear 2>/dev/null || true
            echo -e "$calc1"
            echo -e "\nLowest Value = $smallest"
            return 0
        else
            echo "Invalid selection. Please choose again."
        fi
    done
}
