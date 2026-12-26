#!/bin/bash

# ==============================================================================
# CATEGORY: System & Info
# USAGE: welcome
# DESCRIPTION: Displays the personalized terminal greeting, APT update count, and uptime.
# ==============================================================================
welcome() {
    local username="${USER:-$(whoami)}"
    welcome1 "$username"
    welcomeaptcount
    welcomeontime
    echo
}
