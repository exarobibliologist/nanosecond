#!/bin/bash

# ==============================================================================
# CATEGORY: System & Info
# USAGE: toplag [lines]
# DESCRIPTION: Displays top memory/CPU-hungry processes neatly formatted in columns.
# ==============================================================================
toplag() {
    local count="${1:-20}"
    ps -eo rss,cputime,vsz,comm,pid --sort=-rss,-cputime,-vsz,+comm,+pid | column -t | expand | head -n "$count"
}
