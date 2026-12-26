#!/bin/bash

# ==============================================================================
# CATEGORY: Media
# USAGE: wallchange [directory]
# DESCRIPTION: Picks a random desktop wallpaper from your wallpapers folder via fbsetbg or feh.
# ==============================================================================
wallchange() {
    local dir="${1:-$HOME/Wallpapers - Faves}"
    if [[ ! -d "$dir" ]]; then
        echo -e "$(color 196)Wallpaper directory not found: $dir$(creset)"
        return 1
    fi
    if command -v fbsetbg &>/dev/null; then
        fbsetbg -f -u feh -r "$dir"
    elif command -v feh &>/dev/null; then
        feh --bg-fill --randomize "$dir"
    else
        echo -e "$(color 196)Neither fbsetbg nor feh is installed.$(creset)"
        return 1
    fi
}
