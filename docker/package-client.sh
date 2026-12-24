#!/usr/bin/env bash
# Portions copyright (c) 2026 OpenShores
# Adapted from https://github.com/Open-Shores/OpenShoresMain (063e763). See LICENSE.
#
# Packs a finished client build.
# Usage: package-client.sh BUILD_FOLDER OUTPUT_FOLDER
set -euo pipefail

build=$1 output=$2
source=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
name=hazeron-linux-x64
game=$output/$name
rm -rf "$game"
mkdir -p "$game"

cp "$source/LICENSE" "$build/bin/GD" "$build/bin/sfx.har" "$game/"
cp -r "$build/bin/tex" "$build/bin/Blueprints" "$game/"
for program in AuSceneClient AuChatClient AuMailClient; do
    install -s "$build/bin/$program" "$game/"
done
for library in "$build"/lib/libAu*.so.7; do
    cp -L "$library" "$game/"
done
# The original start scripts. They find the libraries in their own folder.
install "$source/ausceneclient/ShoresOfHazeron" "$source/auchatclient/HazeronCommander" \
    "$source/aumailclient/HazeronMail" "$game/"
tar -C "$output" --owner=0 --group=0 -czf "$output/$name.tar.gz" "$name"
rm -rf "$game"
