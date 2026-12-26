#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: renamer
# DESCRIPTION: Launches the Python interactive batch file renamer (super_renamer.py).
# ==============================================================================
renamer() {
    python3 "$NANOSECOND_DIR/Python/super_renamer.py" "$@"
}
