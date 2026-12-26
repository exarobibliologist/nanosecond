#!/bin/bash

# ==============================================================================
# CATEGORY: System & Info
# USAGE: welcomeontime
# DESCRIPTION: Displays system uptime cleanly formatted with color reset.
# ==============================================================================
welcomeontime() {
    local ontime
    if uptime -p &>/dev/null; then
        ontime=$(uptime -p | sed 's/^up //')
    else
        ontime=$(uptime | sed 's/^[^u]*up  *\([^,]*\),.*/\1/')
    fi

    echo -e "$(bold 2)Uptime =$(creset)$(color 8) $ontime$(creset)"
}
