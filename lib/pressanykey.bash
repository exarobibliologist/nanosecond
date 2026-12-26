#!/bin/bash

pressanykey() {
    # Skip gracefully in non-interactive/piped contexts
    [[ ! -t 0 ]] && return 0

    local oldstty
    oldstty=$(stty -g)

    trap 'stty "$oldstty"; echo -e "\nAborted."; trap - SIGINT; return 1' SIGINT

    stty -icanon -echo min 0 time 0

    local -a arr=(
        "$(color 1)- - - - - - - - - - $(color 2)PRESS ANY KEY$(color 1) - - - - - - - - - -$(creset)"
        "$(color 2)/ / / / / / / / / / $(color 3)PRESS ANY KEY$(color 2) \\ \\ \\ \\ \\ \\ \\ \\ \\ \\$(creset)"
        "$(color 3)| | | | | | | | | | $(color 4)PRESS ANY KEY$(color 3) | | | | | | | | | |$(creset)"
        "$(color 4)\\ \\ \\ \\ \\ \\ \\ \\ \\ \\ $(color 1)PRESS ANY KEY$(color 4) / / / / / / / / / /$(creset)"
    )

    local c
    while :; do
        for c in "${arr[@]}"; do
            echo -en "\r $c "
            if read -r -t 0.1 -n 1; then
                stty "$oldstty"
                trap - SIGINT
                echo -e "\n"
                return 0
            fi
        done
    done
}