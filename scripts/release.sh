#!/bin/bash

set -eo pipefail

project_root=$(pwd)
if [ ! -f "$project_root/Cargo.toml" ] || [ ! -f "$project_root/scripts/musl-cross-build.sh" ]; then
    echo "Please run this script at project root (the directory containing Cargo.toml)" >&2
    exit 1
fi

for folder in dist/*; do
    if [ ! -d "$folder" ]; then
        echo "Skipping $folder as it is not a directory"
        continue
    fi
    arch=$(basename "$folder")
    tar -cvf - -C "$folder" . -C "$project_root" LICENSE | zstd -19 > "dist/rqotdd-$arch.tar.zst"
done
