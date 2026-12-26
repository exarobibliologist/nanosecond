#!/bin/bash

# ==============================================================================
# CATEGORY: Media
# USAGE: slideshower [directory]
# DESCRIPTION: Starts a fullscreen recursive randomized image slideshow using feh.
# ==============================================================================
slideshower() {
    local target_dir="${1:-.}"
    InstallPackageIfNotExist feh || return 1
    feh --geometry +0+0 --recursive --randomize --auto-zoom --fullscreen --draw-filename --draw-tinted "$target_dir"
}
