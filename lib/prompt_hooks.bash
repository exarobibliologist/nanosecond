#!/bin/bash
# ==============================================================================
# nanosecond - Lazy Dynamic PROMPT_COMMAND Engine
#
# Exposes dynamic variables that any PS1 theme can embed (escaped as \$VAR):
#   $NS_GIT_STATUS     -> e.g. " git:(main*)" when inside a git repository
#   $NS_EXIT_BADGE     -> green "✓" on exit 0, red "✗ <code>" on non-zero exit
#   $NS_LAST_EXIT      -> numeric exit status of last command
#   $NS_CMD_TIME       -> e.g. " ⏱ 14s" if last command took >= 2 seconds
#   $NS_CONTEXT        -> e.g. "[SSH][venv:env]" for SSH / root / container / venv
#   $CURRENT_STARDATE  -> live Modified Julian Stardate (via juliantime-stardate)
#
# Performance: Expensive tokens (git, stardate, context) are ONLY computed when
# the currently active $PS1 actually references them!
# ==============================================================================

_NS_CMD_START=""
_NS_IN_PROMPT=1

_ns_preexec_timer() {
    # Ignore commands executed inside PROMPT_COMMAND itself
    if (( _NS_IN_PROMPT == 0 )) && [[ -z "$_NS_CMD_START" ]]; then
        _NS_CMD_START=$SECONDS
    fi
}

_ns_update_git_status() {
    NS_GIT_STATUS=""
    local branch
    branch=$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null) || return 0
    local dirty=""
    if [[ -n "$(git status --porcelain --ignore-submodules=dirty 2>/dev/null | head -n 1)" ]]; then
        dirty="*"
    fi
    NS_GIT_STATUS=" git:(${branch}${dirty})"
}

_ns_update_context() {
    local ctx=""
    [[ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ]] && ctx+="[SSH]"
    (( EUID == 0 )) && ctx+="[ROOT]"
    [[ -n "${VIRTUAL_ENV:-}" ]] && ctx+="(venv:$(basename "$VIRTUAL_ENV"))"
    [[ -f /.dockerenv || -f /run/.containerenv ]] && ctx+="[CTR]"
    NS_CONTEXT="$ctx"
}

_ns_prompt_command() {
    # MUST be first: capture previous command's exit status before anything runs
    NS_LAST_EXIT=$?
    _NS_IN_PROMPT=1

    # 1. Exit badge (pure Bash, zero forks)
    if (( NS_LAST_EXIT == 0 )); then
        NS_EXIT_BADGE="✓"
    else
        NS_EXIT_BADGE="✗ ${NS_LAST_EXIT}"
    fi

    # 2. Command execution timer (only populated when command took >= 2s)
    NS_CMD_TIME=""
    if [[ -n "$_NS_CMD_START" ]]; then
        local elapsed=$(( SECONDS - _NS_CMD_START ))
        if (( elapsed >= 2 )); then
            if (( elapsed >= 60 )); then
                NS_CMD_TIME=" ⏱ $((elapsed / 60))m$((elapsed % 60))s"
            else
                NS_CMD_TIME=" ⏱ ${elapsed}s"
            fi
        fi
    fi
    _NS_CMD_START=""

    # 3. Lazy tokens: only compute what the active PS1 actually references
    if [[ "${PS1:-}" == *"CURRENT_STARDATE"* ]] && type -t juliantime-stardate &>/dev/null; then
        juliantime-stardate
    fi

    if [[ "${PS1:-}" == *"NS_GIT_STATUS"* ]]; then
        _ns_update_git_status
    fi

    if [[ "${PS1:-}" == *"NS_CONTEXT"* ]]; then
        _ns_update_context
    fi

    _NS_IN_PROMPT=0
}

_ns_init_prompt_hooks() {
    # Wire DEBUG trap for command timing only if PS1 uses NS_CMD_TIME or user opts in
    trap '_ns_preexec_timer' DEBUG

    # Idempotently attach _ns_prompt_command without clobbering existing PROMPT_COMMAND
    if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then
        local item found=false
        for item in "${PROMPT_COMMAND[@]}"; do
            [[ "$item" == "_ns_prompt_command" ]] && found=true
        done
        [[ "$found" == false ]] && PROMPT_COMMAND=("_ns_prompt_command" "${PROMPT_COMMAND[@]}")
    else
        case ";${PROMPT_COMMAND:-};" in
            *";_ns_prompt_command;"*) ;;
            ";;") PROMPT_COMMAND="_ns_prompt_command" ;;
            *)    PROMPT_COMMAND="_ns_prompt_command;${PROMPT_COMMAND}" ;;
        esac
    fi
}
