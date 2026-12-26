#!/bin/bash

# ==============================================================================
# CATEGORY: Media
# USAGE: encoder [--crf N] <input_video> [output_video]   OR   encoder [--crf N] <file1> <file2> ...
# DESCRIPTION: Transcodes video(s) cleanly to H.264/AAC MP4 with quoted paths and configurable CRF quality.
# ==============================================================================
encoder() {
    local crf=24
    local audio_bitrate="192k"

    while [[ "${1:-}" == --* ]]; do
        case "$1" in
            --crf) crf="${2:-24}"; shift 2 ;;
            --ab)  audio_bitrate="${2:-192k}"; shift 2 ;;
            --help)
                echo "Usage: encoder [--crf 24] [--ab 192k] <input> [output.mp4]"
                echo "       encoder [--crf 24] <file1> <file2> ...   (batch converts each to <name>.encoded.mp4)"
                return 0
                ;;
            *) echo "Unknown option: $1"; return 1 ;;
        esac
    done

    if (( $# == 0 )); then
        echo "Usage: encoder [--crf 24] <input_file> [output_file]"
        return 1
    fi

    InstallPackageIfNotExist ffmpeg || return 1

    # Two-argument explicit input -> output mode (if $2 does not already exist as an input batch file)
    if (( $# == 2 )) && [[ ! -f "$2" ]]; then
        if [[ ! -f "$1" ]]; then
            echo -e "$(color 196)Error: Input file not found: $1$(creset)"
            return 1
        fi
        ffmpeg -i "$1" -c:v libx264 -crf "$crf" -preset medium -c:a aac -b:a "$audio_bitrate" -ac 2 -movflags +faststart "$2"
        return $?
    fi

    # Batch mode
    local src out
    for src in "$@"; do
        if [[ ! -f "$src" ]]; then
            echo -e "$(color 3)Skipping missing file: $src$(creset)"
            continue
        fi
        out="${src%.*}.encoded.mp4"
        echo -e "$(bold 51)Encoding:$(creset) $src -> $out (CRF $crf)"
        ffmpeg -i "$src" -c:v libx264 -crf "$crf" -preset medium -c:a aac -b:a "$audio_bitrate" -ac 2 -movflags +faststart "$out"
    done
}
