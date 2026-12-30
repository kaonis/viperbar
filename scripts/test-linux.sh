#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Linux ]] || { echo "Run on Linux." >&2; exit 1; }
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

swift test
clang -std=gnu11 -Wall -Wextra -Werror -I Sources/USBTransport/include \
    Sources/USBTransport/HIDRaw.c Tests/USBTransportTests/HIDRawTests.c \
    -Wl,--wrap=ioctl -o "$stage/hidraw-test"
"$stage/hidraw-test"
echo "Verified hidraw requests and descriptor handling"
