#!/bin/bash

# ==============================================================================
# CATEGORY: Security & Utilities
# USAGE: passwords
# DESCRIPTION: Interactive menu launching Password Maker and deterministic Password Chart generators.
# ==============================================================================
passwords() {
    echo -e "$(bold 51)Which password utility would you like to run?$(creset)\n"
    local -a options=("Password Maker" "Password Chart" "Exit")
    local PS3="Please select an option: "

    select choice in "${options[@]}"; do
        case "$choice" in
            "Password Maker")
                python3 "$NANOSECOND_DIR/Python/password_maker.py"
                return 0
                ;;
            "Password Chart")
                python3 "$NANOSECOND_DIR/Python/passwordchart-nano.py"
                return 0
                ;;
            "Exit")
                return 0
                ;;
            *)
                echo "Invalid selection, please try again."
                ;;
        esac
    done
}