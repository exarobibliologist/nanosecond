#!/bin/bash

# ==============================================================================
# CATEGORY: File Management
# USAGE: extract [-f|--flat] <archive1> [archive2 ...]
# DESCRIPTION: Extracts almost any archive format with automatic tarbomb protection (wraps multi-root archives into a subfolder).
# ==============================================================================

_extract_strip_ext() {
    local base
    base=$(basename "$1")
    case "$base" in
        *.tar.bz2)  echo "${base%.tar.bz2}" ;;
        *.tar.gz)   echo "${base%.tar.gz}" ;;
        *.tar.xz)   echo "${base%.tar.xz}" ;;
        *.tar.lz)   echo "${base%.tar.lz}" ;;
        *.tar.lzma) echo "${base%.tar.lzma}" ;;
        *.tar.zst)  echo "${base%.tar.zst}" ;;
        *.tar.zstd) echo "${base%.tar.zstd}" ;;
        *)          echo "${base%.*}" ;;
    esac
}

# Returns 0 if archive has >1 top-level entries (tarbomb risk), 1 if cleanly wrapped
_extract_needs_subdir() {
    local archive="$1"
    local top_count=0

    case "$archive" in
        *.tar.bz2|*.tbz2|*.tar.gz|*.tgz|*.tar.xz|*.tar.lz|*.tar.lzma|*.tar.zst|*.tar.zstd|*.tar)
            top_count=$(tar -tf "$archive" 2>/dev/null | sed 's|^\./||' | awk -F/ 'NF && $1 != "" {print $1}' | sort -u | wc -l)
            ;;
        *.zip)
            if command -v unzip &>/dev/null; then
                top_count=$(unzip -Z1 "$archive" 2>/dev/null | awk -F/ 'NF && $1 != "" {print $1}' | sort -u | wc -l)
            fi
            ;;
        *)
            return 1
            ;;
    esac

    (( top_count > 1 ))
}

extract() {
    local flat_mode=false
    while [[ "${1:-}" == -* ]]; do
        case "$1" in
            -f|--flat) flat_mode=true; shift ;;
            -h|--help)
                echo "Usage: extract [-f|--flat] <archive1> [archive2 ...]"
                echo "  -f, --flat   Disable tarbomb protection and extract directly into current directory"
                return 0
                ;;
            --) shift; break ;;
            *) break ;;
        esac
    done

    if (( $# == 0 )); then
        echo "Proper Usage: extract [-f|--flat] <FILE>..."
        return 1
    fi

    local archive dest
    for archive in "$@"; do
        if [[ ! -f "$archive" ]]; then
            echo -e "$(color 196)'$archive' is not a valid file$(creset)"
            continue
        fi

        dest="."
        if [[ "$flat_mode" == false ]] && _extract_needs_subdir "$archive"; then
            dest="$(_extract_strip_ext "$archive")"
            mkdir -p "$dest"
            echo -e "$(color 3)Tarbomb shield: extracting multiple root entries into './$dest/'$(creset)"
        fi

        case "$archive" in
            *.tar.bz2|*.tbz2)     tar xjf "$archive" -C "$dest"               ;;
            *.tar.gz|*.tgz)       tar xzf "$archive" -C "$dest"               ;;
            *.tar.xz)             tar xJf "$archive" -C "$dest"               ;;
            *.tar.lz)
                InstallPackageIfNotExist lzip
                tar --lzip -xf "$archive" -C "$dest"                          ;;
            *.tar.lzma)           tar --lzma -xf "$archive" -C "$dest"        ;;
            *.tar.zst|*.tar.zstd)
                InstallPackageIfNotExist zstd
                tar -I zstd -xf "$archive" -C "$dest"                         ;;
            *.tar)                tar xf "$archive" -C "$dest"                ;;
            *.zip)
                InstallPackageIfNotExist unzip
                unzip "$archive" -d "$dest"                                   ;;
            *.bz2)                bunzip2 -k "$archive"                       ;;
            *.rar)
                InstallPackageIfNotExist unrar-free
                unrar x "$archive"                                            ;;
            *.gz)                 gunzip -k "$archive"                        ;;
            *.xz)                 unxz -k "$archive"                          ;;
            *.lz)
                InstallPackageIfNotExist lzip
                lzip -dk "$archive"                                           ;;
            *.zst|*.zstd)
                InstallPackageIfNotExist zstd
                zstd -d "$archive"                                            ;;
            *.Z)                  uncompress "$archive"                       ;;
            *.7z|*.iso|*.cab)
                InstallPackageIfNotExist p7zip-full
                7z x "$archive"                                               ;;
            *.deb)                ar x "$archive"                             ;;
            *.rpm)                rpm2cpio "$archive" | cpio -idmv            ;;
            *)
                echo -e "$(color 3)Cannot determine the archival type$(creset) of '$archive'. Skipping."
                ;;
        esac
    done
}

# ==============================================================================
# CATEGORY: File Management
# USAGE: compress <archive_name> <file_or_folder...>
# DESCRIPTION: Compresses files/folders into tar.gz, tar.xz, tar.zst, zip, 7z, rar, or single-file formats.
# ==============================================================================
compress() {
    if (( $# < 2 )); then
        echo -e "$(color 3)Proper Usage: compress <ARCHIVE_NAME> <FILE/FOLDER>...$(creset)"
        return 1
    fi

    local archive="$1"
    shift

    case "$archive" in
        *.tar.bz2|*.tbz2)   tar cjf "$archive" "$@"               ;;
        *.tar.gz|*.tgz)     tar czf "$archive" "$@"               ;;
        *.tar.xz)           tar cJf "$archive" "$@"               ;;
        *.tar.lz)
            InstallPackageIfNotExist lzip
            tar --lzip -cf "$archive" "$@"                        ;;
        *.tar.lzma)         tar --lzma -cf "$archive" "$@"        ;;
        *.tar.zst|*.tar.zstd)
            InstallPackageIfNotExist zstd
            tar -I zstd -cf "$archive" "$@"                       ;;
        *.tar)              tar cf "$archive" "$@"                ;;
        *.zip)
            InstallPackageIfNotExist zip
            zip -r "$archive" "$@"                                ;;
        *.7z)
            InstallPackageIfNotExist p7zip-full
            7z a "$archive" "$@"                                  ;;
        *.rar)
            InstallPackageIfNotExist rar
            rar a "$archive" "$@"                                 ;;
        *.gz)
            (( $# > 1 )) && echo -e "$(color 3)Warning: .gz only supports single files. Compressing '$1' only.$(creset)"
            gzip -c "$1" > "$archive"                             ;;
        *.bz2)
            (( $# > 1 )) && echo -e "$(color 3)Warning: .bz2 only supports single files. Compressing '$1' only.$(creset)"
            bzip2 -c "$1" > "$archive"                            ;;
        *.xz)
            (( $# > 1 )) && echo -e "$(color 3)Warning: .xz only supports single files. Compressing '$1' only.$(creset)"
            xz -c "$1" > "$archive"                               ;;
        *.lz)
            InstallPackageIfNotExist lzip
            (( $# > 1 )) && echo -e "$(color 3)Warning: .lz only supports single files. Compressing '$1' only.$(creset)"
            lzip -c "$1" > "$archive"                             ;;
        *.zst|*.zstd)
            InstallPackageIfNotExist zstd
            (( $# > 1 )) && echo -e "$(color 3)Warning: .zst only supports single files. Compressing '$1' only.$(creset)"
            zstd -c "$1" > "$archive"                             ;;
        *)
            echo -e "$(color 3)Cannot determine the archival type$(creset) of '$archive'. Aborting."
            return 1
            ;;
    esac

    if [[ $? -eq 0 ]]; then
        echo -e "$(color 46)Successfully created '$archive'!$(creset)"
    else
        echo -e "$(color 196)Failed to create '$archive'.$(creset)"
        return 1
    fi
}