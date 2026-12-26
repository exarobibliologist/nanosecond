#!/bin/bash

# ==============================================================================
# CATEGORY: System & Info
# USAGE: refont
# DESCRIPTION: Forces a full system fontconfig cache rebuild (fc-cache -frv).
# ==============================================================================
refont() {
    sudo fc-cache -frv
}
