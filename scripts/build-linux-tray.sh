#!/usr/bin/env bash
# Build the native shell separately so building the CLI never requires Qt.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Linux ]] || { echo "Run on Linux." >&2; exit 1; }
tests=OFF
case "${1:-}" in
    --tests) tests=ON ;;
    "") ;;
    *) echo "Usage: $0 [--tests]" >&2; exit 64 ;;
esac
out="$PWD/.build/linux-tray"
export CXX="${CXX:-clang++}"
cmake -S Sources/LinuxShell -B "$out/shell" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING="$tests"
cmake --build "$out/shell" --parallel "${CMAKE_BUILD_PARALLEL_LEVEL:-3}"
export VIPERBAR_LINUX_SHELL="$out/shell/libViperBarLinuxShell.a"

# SwiftPM does not track changes to the archive supplied to the linker. Use
# a clean scratch directory so a C++-only change always reaches the executable.
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
flags=(--scratch-path "$scratch" --static-swift-stdlib --disable-local-rpath -c release)
swift build "${flags[@]}" --product ViperBar
binary="$(swift build "${flags[@]}" --show-bin-path)/ViperBar"
strip --strip-all "$binary" -o "$out/ViperBar"
cp docs/icon.png "$out/ViperBar.png"
readelf -d "$out/ViperBar" > "$scratch/elf"
if grep -E 'NEEDED.*(libswift|libFoundation)|RPATH|RUNPATH' "$scratch/elf"; then
    echo "Unexpected Swift runtime dependency or library search path." >&2
    exit 1
fi
echo "Built $out/ViperBar"
