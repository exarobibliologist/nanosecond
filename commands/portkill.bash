#!/bin/bash

# ==============================================================================
# CATEGORY: Network
# USAGE: portkill [port_or_process_filter]
# DESCRIPTION: Lists active listening TCP/UDP ports via ss -tulnp, filters by port/name, and safely kills a chosen listener.
# ==============================================================================
portkill() {
    local filter="${1:-}"

    if ! command -v ss &>/dev/null; then
        echo -e "$(color 196)Error: 'ss' (iproute2) not found.$(creset)"
        return 1
    fi

    local raw_list
    raw_list=$(ss -tulnp 2>/dev/null | tail -n +2)
    if [[ -n "$filter" ]]; then
        raw_list=$(grep -i -- "$filter" <<< "$raw_list" || true)
    fi

    if [[ -z "$raw_list" ]]; then
        echo -e "$(color 3)No listening sockets matched${filter:+ '$filter'}.$(creset)"
        echo -e "$(color 8)(Tip: Some root-owned sockets require 'sudo ss -tulnp' to reveal PIDs.)$(creset)"
        return 0
    fi

    echo -e "$(bold 51)=== Listening Sockets${filter:+ (filter: $filter)} ===$(creset)\n"
    local -a rows=()
    local -a pids=()
    local line proto local_addr proc_info pid idx=0

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        proto=$(awk '{print $1}' <<< "$line")
        local_addr=$(awk '{print $5}' <<< "$line")
        proc_info=$(grep -oE 'users:\(\(.*\)\)' <<< "$line" || echo "(pid hidden - run with sudo)")
        pid=$(grep -oE 'pid=[0-9]+' <<< "$proc_info" | head -n1 | cut -d= -f2)
        ((idx++))
        rows+=("$line")
        pids+=("${pid:-}")
        printf "  %2d) %-5s %-28s PID=%-7s %s\n" "$idx" "$proto" "$local_addr" "${pid:-?}" "$proc_info"
    done <<< "$raw_list"

    echo ""
    local pick
    read -r -p "Enter row number to terminate (or Enter/0 to exit without killing): " pick
    [[ -z "$pick" || "$pick" == "0" ]] && return 0

    if ! [[ "$pick" =~ ^[0-9]+$ ]] || (( pick < 1 || pick > ${#pids[@]} )); then
        echo "Invalid selection."
        return 1
    fi

    local target_pid="${pids[$((pick - 1))]}"
    if [[ -z "$target_pid" ]]; then
        echo -e "$(color 3)PID is hidden because it belongs to another user/root. Retry with: sudo ss -tulnp$(creset)"
        return 1
    fi

    echo -e "\n$(color 3)Target process details:$(creset)"
    ps -fp "$target_pid" 2>/dev/null || true

    local sig_choice
    read -r -p "Send [T]erm (graceful SIGTERM), [K]ill (force SIGKILL), or [C]ancel? [C]: " sig_choice
    case "${sig_choice,,}" in
        t|term)
            kill -15 "$target_pid" 2>/dev/null || sudo kill -15 "$target_pid"
            echo -e "$(color 46)Sent SIGTERM to PID $target_pid.$(creset)"
            ;;
        k|kill)
            kill -9 "$target_pid" 2>/dev/null || sudo kill -9 "$target_pid"
            echo -e "$(color 46)Sent SIGKILL to PID $target_pid.$(creset)"
            ;;
        *)
            echo "Cancelled."
            ;;
    esac
}
