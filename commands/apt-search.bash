#!/bin/bash

# ==============================================================================
# CATEGORY: Package Management
# USAGE: apt-search <search_term>
# DESCRIPTION: Searches Debian packages using both aptitude and apt-cache with paging.
# ==============================================================================
apt-search() {
    if [[ -z "$1" ]]; then
        echo "Usage: apt-search <search_term>"
        return 1
    fi

    if command -v aptitude &>/dev/null; then
        echo -e "\n$(bold 51)--- Aptitude Search Results ---$(creset)"
        aptitude search "$1" | less -R -F -X
        pressanykey
    fi

    echo -e "\n$(bold 51)--- Apt-Cache Search Results ---$(creset)"
    apt-cache search "$1" | less -R -F -X
}

# ==============================================================================
# CATEGORY: Package Management
# USAGE: apt-show <package_name>
# DESCRIPTION: Deep diagnostic view of a package (versions, policy, dependencies, reverse deps).
# ==============================================================================
apt-show() {
    if [[ -z "$1" ]]; then
        echo "Usage: apt-show <package>"
        return 1
    fi

    echo -e "\n$(bold 51)--- Install Policy (Suites & Pins) ---$(creset)"
    apt-cache policy "$1"
    pressanykey

    echo -e "\n$(bold 51)--- Package Info & Versions ---$(creset)"
    apt-cache showpkg "$1" | less -R -F -X
    pressanykey

    echo -e "\n$(bold 51)--- Forward Dependencies ---$(creset)"
    apt-cache depends "$1" | less -R -F -X
    pressanykey

    echo -e "\n$(bold 51)--- Reverse Dependencies ---$(creset)"
    apt-cache rdepends "$1" | less -R -F -X
}

complete -F _custom_apt_complete apt-show apt-search