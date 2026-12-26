#!/bin/bash

# ==============================================================================
# CATEGORY: Media
# USAGE: lamer <file1.wav|flac> [file2 ...]
# DESCRIPTION: Batch-converts WAV/FLAC files to high-bitrate MP3 while preserving metadata/ID3 tags.
# ==============================================================================
lamer() {
    if (( $# == 0 )); then
        echo "Usage: lamer <audio1.wav|flac> [audio2 ...]"
        return 1
    fi

    local src out
    for src in "$@"; do
        if [[ ! -f "$src" ]]; then
            echo -e "$(color 196)'$src' is not a valid input file.$(creset)"
            continue
        fi

        out="${src%.*}.mp3"

        case "${src,,}" in
            *.wav)
                if command -v ffmpeg &>/dev/null; then
                    ffmpeg -i "$src" -codec:a libmp3lame -b:a 256k -map_metadata 0 "$out"
                else
                    InstallPackageIfNotExist lame || return 1
                    lame -h -b 256 "$src" "$out"
                fi
                ;;
            *.flac)
                if command -v ffmpeg &>/dev/null; then
                    # Preserves all Vorbis/FLAC tags and embedded cover art as ID3v2!
                    ffmpeg -i "$src" -codec:a libmp3lame -b:a 320k -map_metadata 0 -id3v2_version 3 "$out"
                else
                    InstallPackageIfNotExist flac lame || return 1
                    flac -cd "$src" | lame -b 320 - "$out"
                fi
                ;;
            *)
                echo -e "$(color 3)Unsupported file type: '$src' (supported: .wav, .flac)$(creset)"
                ;;
        esac
    done
}
