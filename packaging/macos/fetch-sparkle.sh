#!/bin/bash
set -euo pipefail

destination=${1:?Supply an empty destination directory}
version=2.10.1
digest=1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27
cache="$HOME/Library/Caches/io.github.artemmorozow.holod"
archive="$cache/Sparkle-$version.tar.xz"
mkdir -p "$cache"
mkdir "$destination"

verify() {
    [[ $(shasum -a 256 "$1" | cut -d ' ' -f 1) == "$digest" ]]
}
if [[ ! -f "$archive" ]] || ! verify "$archive"; then
    download=$(mktemp "$cache/.sparkle.XXXXXX")
    trap 'rm -f -- "$download"' EXIT
    curl --fail --location --silent --show-error --retry 3 \
        "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" -o "$download"
    verify "$download" || { echo 'Sparkle checksum mismatch.' >&2; exit 1; }
    mv -f "$download" "$archive"
fi
tar -xf "$archive" -C "$destination"
