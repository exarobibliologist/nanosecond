#!/bin/bash

# ==============================================================================
# CATEGORY: Toolkit & Sync
# USAGE: nanodoctor
# DESCRIPTION: Audits nanosecond dependencies, APT pinning drift, PS1 theme validity, and git update status.
# ==============================================================================
nanodoctor() {
    echo -e "$(bold 51)================================================================$(creset)"
    echo -e "$(bold 51)            nanosecond :: Toolkit Doctor & Self-Check           $(creset)"
    echo -e "$(bold 51)================================================================$(creset)\n"

    echo -e "$(bold 255)Toolkit Dir :$(creset) $NANOSECOND_DIR"
    echo -e "$(bold 255)Config Dir  :$(creset) $NANOSECOND_CONFIG_DIR"

    # 1. Dependency Check
    echo -e "\n$(bold 51)--- Tool Dependencies ---$(creset)"
    local -a core_tools=(bash python3 jq awk git curl apt dpkg lsblk findmnt)
    local -a opt_tools=(aptitude fzf whiptail bc figlet pv parted ntfsfix smartctl feh ffmpeg lame zstd)
    local t missing_core=() missing_opt=()

    for t in "${core_tools[@]}"; do
        if command -v "$t" &>/dev/null; then
            printf "  $(color 46)✓$(creset) %-14s (core)\n" "$t"
        else
            printf "  $(color 196)✗$(creset) %-14s (core - MISSING)\n" "$t"
            missing_core+=("$t")
        fi
    done

    for t in "${opt_tools[@]}"; do
        if command -v "$t" &>/dev/null; then
            printf "  $(color 46)✓$(creset) %-14s (optional)\n" "$t"
        else
            printf "  $(color 3)○$(creset) %-14s (optional - not installed)\n" "$t"
            missing_opt+=("$t")
        fi
    done

    # 2. Check /usr/bin/reset isn't shadowed
    echo -e "\n$(bold 51)--- Shell Environment Hygiene ---$(creset)"
    if [[ "$(type -t reset 2>/dev/null)" == "function" ]]; then
        echo -e "  $(color 196)✗$(creset) 'reset' is shadowed by a shell function!"
    else
        echo -e "  $(color 46)✓$(creset) '/usr/bin/reset' is unshadowed (using creset for ANSI colors)"
    fi

    # 3. Check APT pinning drift
    echo -e "\n$(bold 51)--- APT Pinning & Cache Hook Status ---$(creset)"
    if [[ -f /etc/apt/preferences.d/sourcestopper ]]; then
        if diff -q "$NANOSECOND_DIR/sources/sourcestopper" /etc/apt/preferences.d/sourcestopper &>/dev/null; then
            echo -e "  $(color 46)✓$(creset) /etc/apt/preferences.d/sourcestopper matches repo"
        else
            echo -e "  $(color 3)!$(creset) /etc/apt/preferences.d/sourcestopper differs from repo (run diff to inspect)"
        fi
    else
        echo -e "  $(color 8)○$(creset) /etc/apt/preferences.d/sourcestopper not installed (shell-only mode)"
    fi

    if [[ -f /etc/apt/apt.conf.d/99nanosecond-update-count ]]; then
        echo -e "  $(color 46)✓$(creset) Fast APT update-count cache hook installed"
    else
        echo -e "  $(color 8)○$(creset) Fast APT cache hook not installed (using 60-min user cache fallback)"
    fi

    # 4. PS1 Theme Linter
    echo ""
    if type -t ps1_lint &>/dev/null; then
        ps1_lint
    fi

    # 5. Git Status
    echo -e "\n$(bold 51)--- Git Repository Status ---$(creset)"
    if git -C "$NANOSECOND_DIR" rev-parse --is-inside-work-tree &>/dev/null; then
        local branch dirty
        branch=$(git -C "$NANOSECOND_DIR" symbolic-ref --short HEAD 2>/dev/null || echo "detached")
        dirty=$(git -C "$NANOSECOND_DIR" status --porcelain 2>/dev/null | wc -l)
        echo -e "  Branch: $(bold 51)$branch$(creset) | Uncommitted changes: $dirty"
    fi

    if (( ${#missing_core[@]} > 0 )); then
        echo -e "\n$(color 196)Action needed: Install missing core tools: ${missing_core[*]}$(creset)"
        return 1
    fi
    return 0
}

# ==============================================================================
# CATEGORY: Toolkit & Sync
# USAGE: nanosync
# DESCRIPTION: Pulls the latest nanosecond updates from git and reloads your Bash session cleanly.
# ==============================================================================
nanosync() {
    echo -e "$(bold 51)Syncing nanosecond in $NANOSECOND_DIR...$(creset)"
    if [[ -n "$(git -C "$NANOSECOND_DIR" status --porcelain 2>/dev/null)" ]]; then
        echo -e "$(color 3)Warning: You have uncommitted local changes in $NANOSECOND_DIR.$(creset)"
        git -C "$NANOSECOND_DIR" status -s
        local proceed
        read -r -p "Run 'git pull --rebase --autostash'? (y/N): " proceed
        [[ ! "$proceed" =~ ^[Yy]$ ]] && { echo "Aborted."; return 1; }
        git -C "$NANOSECOND_DIR" pull --rebase --autostash || return 1
    else
        git -C "$NANOSECOND_DIR" pull --ff-only || return 1
    fi

    echo -e "$(color 46)Reloading nanosecond...$(creset)"
    # shellcheck disable=SC1091
    source "$NANOSECOND_DIR/bashrc"
}

# ==============================================================================
# CATEGORY: Toolkit & Sync
# USAGE: nanodeploy <user@host> [--with-apt]
# DESCRIPTION: Clones or updates nanosecond on a remote Debian machine over SSH in one command.
# ==============================================================================
nanodeploy() {
    local host="${1:-}"
    local with_apt=false
    [[ "${2:-}" == "--with-apt" ]] && with_apt=true

    if [[ -z "$host" ]]; then
        echo "Usage: nanodeploy <user@host> [--with-apt]"
        echo "  Default installs shell toolkit only (--no-apt) so remote /etc/apt is untouched unless --with-apt is passed."
        return 1
    fi

    local repo_url
    repo_url=$(git -C "$NANOSECOND_DIR" remote get-url origin 2>/dev/null || echo "https://github.com/exarobibliologist/nanosecond.git")
    local install_flag="--no-apt"
    [[ "$with_apt" == true ]] && install_flag=""

    echo -e "$(bold 51)Deploying nanosecond to $host (repo: $repo_url, flags: ${install_flag:-full APT})...$(creset)"
    ssh "$host" "
        set -e
        mkdir -p ~/GIT
        if [ -d ~/GIT/nanosecond/.git ]; then
            git -C ~/GIT/nanosecond pull --ff-only
        else
            git clone '$repo_url' ~/GIT/nanosecond
        fi
        bash ~/GIT/nanosecond/installbash.bash $install_flag
    "
}
