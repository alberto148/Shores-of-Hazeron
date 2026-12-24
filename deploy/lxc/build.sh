#!/usr/bin/env bash
# Builds this checkout for deploy.sh and dev-servers.sh, and puts the programs in build/stage/out.
# ccache shares compiled files between git worktrees.
set -euo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
export CCACHE_BASEDIR=$repo CCACHE_NOHASHDIR=1

cmake -S "$repo" -B "$repo/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER_LAUNCHER=ccache
cmake --build "$repo/build" --target servers AuLoginTest

out=$repo/build/stage/out
rm -rf "$out"
mkdir -p "$out/lib"
cp -r "$repo/build/bin" "$out/bin"
cp -a "$repo"/build/lib/*.so* "$out/lib/"
