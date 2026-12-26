#!/bin/bash

# ==============================================================================
# CATEGORY: Network
# USAGE: networkinfo
# DESCRIPTION: Interactive modern networking menu (routes, interfaces, listening ports, DNS, public IP, MTR).
# ==============================================================================
networkinfo() {
    clear 2>/dev/null || true
    echo -e "$(bold 51)=== nanosecond :: networkinfo ===$(creset)\n"

    local PS3="Select a diagnostic view: "
    select webchoice in \
        "Interfaces & IPs (Brief)" \
        "Interfaces & MACs (Detailed)" \
        "Routing Table" \
        "Listening Ports (TCP/UDP)" \
        "Public IP & DNS Resolvers" \
        "MTR Report (25 cycles)" \
        "MTR Continuous" \
        "Exit"; do
        case "$webchoice" in
            "Interfaces & IPs (Brief)")
                ip -c -br addr show
                return 0
                ;;
            "Interfaces & MACs (Detailed)")
                ip -c addr show
                return 0
                ;;
            "Routing Table")
                ip -c route show
                return 0
                ;;
            "Listening Ports (TCP/UDP)")
                ss -tulnp
                return 0
                ;;
            "Public IP & DNS Resolvers")
                echo -e "$(bold 51)Public IP:$(creset) $(curl -fsS --max-time 4 https://ifconfig.me 2>/dev/null || echo 'unavailable')"
                echo -e "\n$(bold 51)DNS Resolvers (/etc/resolv.conf):$(creset)"
                grep -E '^(nameserver|search)' /etc/resolv.conf 2>/dev/null
                return 0
                ;;
            "MTR Report (25 cycles)")
                InstallPackageIfNotExist mtr || return 1
                local host
                read -r -p "Target host [1.1.1.1]: " host
                mtr --curses -r -c 25 -o "SRDL BA JM" "${host:-1.1.1.1}"
                return 0
                ;;
            "MTR Continuous")
                InstallPackageIfNotExist mtr || return 1
                local host
                read -r -p "Target host [1.1.1.1]: " host
                mtr --curses -o "SRDL BA JM" "${host:-1.1.1.1}"
                return 0
                ;;
            "Exit")
                return 0
                ;;
            *)
                echo "Invalid selection."
                ;;
        esac
    done
}
