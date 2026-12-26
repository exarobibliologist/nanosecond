#!/bin/bash
# ==============================================================================
# USAGE: bash installbash.bash [--no-apt] [--deb822] [--dry-run]
#
# DESCRIPTION:
#   Idempotently installs the nanosecond toolkit for the current user:
#     - Links this repository's bashrc into ~/.bashrc (without duplicates)
#     - Installs custom nano syntax highlighting under ~/.nanorc (upgrade-safe)
#     - Optionally configures hybrid Debian APT sources, sourcestopper pinning,
#       and the fast APT update-count cache hook (skip with --no-apt)
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DO_APT=true
USE_DEB822=false
DRY_RUN=false

usage() {
    cat <<EOF
Usage: bash installbash.bash [OPTIONS]

Options:
  --no-apt     Install shell toolkit & nano config only (do NOT touch /etc/apt)
  --deb822     Use modern DEB822 /etc/apt/sources.list.d/debian.sources format
  --dry-run    Print planned actions without making any changes
  -h, --help   Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-apt)  DO_APT=false; shift ;;
        --deb822)  USE_DEB822=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1"; usage; exit 1 ;;
    esac
done

run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY-RUN] $*"
    else
        "$@"
    fi
}

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
SOURCE_LINE="source \"$SCRIPT_DIR/bashrc\""

echo "=== nanosecond Installer ==="
echo "Repository : $SCRIPT_DIR"
echo "APT Setup  : $DO_APT (DEB822: $USE_DEB822)"
echo "Dry Run    : $DRY_RUN"
echo ""

# 1. Back up and idempotently wire ~/.bashrc
if [[ -f "$HOME/.bashrc" ]]; then
    if [[ ! -f "$HOME/.bashrc.nanosecond.bkup" ]]; then
        echo "Backing up ~/.bashrc -> ~/.bashrc.nanosecond.bkup"
        run_cmd cp "$HOME/.bashrc" "$HOME/.bashrc.nanosecond.bkup"
    fi
else
    run_cmd touch "$HOME/.bashrc"
fi

if grep -Fq "$SCRIPT_DIR/bashrc" "$HOME/.bashrc" 2>/dev/null; then
    echo "~/.bashrc already sources $SCRIPT_DIR/bashrc (skipping)."
else
    echo "Appending source hook to ~/.bashrc..."
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY-RUN] append: $SOURCE_LINE -> ~/.bashrc"
    else
        {
            echo ""
            echo "# nanosecond custom shell toolkit"
            echo "$SOURCE_LINE"
        } >> "$HOME/.bashrc"
    fi
fi

# 2. Install custom nano syntax safely in user config (survives apt nano upgrades!)
NANO_USER_DIR="$HOME/.config/nanosecond"
run_cmd mkdir -p "$NANO_USER_DIR"
run_cmd cp "$SCRIPT_DIR/default.nanorc" "$NANO_USER_DIR/default.nanorc"

NANO_INCLUDE="include \"$NANO_USER_DIR/default.nanorc\""
if [[ -f "$HOME/.nanorc" ]] && grep -Fq "$NANO_USER_DIR/default.nanorc" "$HOME/.nanorc" 2>/dev/null; then
    echo "~/.nanorc already includes nanosecond default.nanorc (skipping)."
else
    echo "Adding upgrade-safe nano syntax include to ~/.nanorc..."
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY-RUN] append: $NANO_INCLUDE -> ~/.nanorc"
    else
        echo "$NANO_INCLUDE" >> "$HOME/.nanorc"
    fi
fi

# 2.5 Initialize default PS1 theme on fresh installs (only if none is active yet)
if [[ ! -e "$HOME/.active_ps1" && -f "$SCRIPT_DIR/ps1_themes/_default.ps1" ]]; then
    echo "Setting initial PS1 theme -> ps1_themes/_default.ps1 (change anytime with 'ps1 select')..."
    run_cmd ln -sf "$SCRIPT_DIR/ps1_themes/_default.ps1" "$HOME/.active_ps1"
fi

# 3. Hybrid Debian APT configuration (optional so users can test safely with --no-apt)
if [[ "$DO_APT" == true ]]; then
    if [[ -r /etc/os-release ]] && ! grep -qiE '^ID=debian' /etc/os-release; then
        echo "WARNING: This machine does not appear to be pure Debian (/etc/os-release)."
        echo "Refusing to modify /etc/apt automatically! Re-run with --no-apt for shell-only install."
        exit 1
    fi

    echo ""
    echo "Configuring hybrid Debian APT sources and pinning..."

    # Ensure ca-certificates exists BEFORE switching sources to https:// (important on minimal netinst!)
    if [[ ! -f /etc/ssl/certs/ca-certificates.crt ]]; then
        echo "Installing ca-certificates so HTTPS Debian mirrors work cleanly..."
        run_cmd sudo apt update
        run_cmd sudo apt install -y ca-certificates
    fi

    if [[ -f /etc/apt/sources.list ]]; then
        echo "Backing up /etc/apt/sources.list -> /etc/apt/sources.list.bkup.$TIMESTAMP"
        run_cmd sudo cp /etc/apt/sources.list "/etc/apt/sources.list.bkup.$TIMESTAMP"
    fi

    if [[ "$USE_DEB822" == true ]]; then
        echo "Installing DEB822 /etc/apt/sources.list.d/debian-nanosecond.sources..."
        run_cmd sudo cp "$SCRIPT_DIR/sources/debian.sources" /etc/apt/sources.list.d/debian-nanosecond.sources
        if [[ -f /etc/apt/sources.list ]]; then
            echo "Disabling legacy /etc/apt/sources.list -> /etc/apt/sources.list.disabled.$TIMESTAMP"
            run_cmd sudo mv /etc/apt/sources.list "/etc/apt/sources.list.disabled.$TIMESTAMP"
        fi
        if [[ -f /etc/apt/sources.list.d/debian.sources ]]; then
            echo "Disabling pre-existing /etc/apt/sources.list.d/debian.sources -> .disabled.$TIMESTAMP"
            run_cmd sudo mv /etc/apt/sources.list.d/debian.sources "/etc/apt/sources.list.d/debian.sources.disabled.$TIMESTAMP"
        fi
    else
        echo "Installing /etc/apt/sources.list..."
        run_cmd sudo cp "$SCRIPT_DIR/sources/sources.list" /etc/apt/sources.list
        if [[ -f /etc/apt/sources.list.d/debian.sources ]]; then
            echo "Disabling pre-existing /etc/apt/sources.list.d/debian.sources to avoid duplicate target warnings..."
            run_cmd sudo mv /etc/apt/sources.list.d/debian.sources "/etc/apt/sources.list.d/debian.sources.disabled.$TIMESTAMP"
        fi
    fi

    echo "Installing /etc/apt/preferences.d/sourcestopper..."
    run_cmd sudo mkdir -p /etc/apt/preferences.d /etc/apt/apt.conf.d
    run_cmd sudo cp "$SCRIPT_DIR/sources/sourcestopper" /etc/apt/preferences.d/sourcestopper

    echo "Installing fast APT update-count cache hook..."
    run_cmd sudo cp "$SCRIPT_DIR/sources/99nanosecond-update-count" /etc/apt/apt.conf.d/99nanosecond-update-count

    echo "Updating APT package cache..."
    run_cmd sudo apt update
else
    echo ""
    echo "Skipped /etc/apt modifications (--no-apt). Your system sources are untouched."
fi

echo ""
echo "Done! Open a new terminal or run: source ~/.bashrc"
echo "Tip: Run 'nanodoctor' to verify dependencies and health, or 'ns-help' to browse all commands."