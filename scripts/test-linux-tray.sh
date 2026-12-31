#!/usr/bin/env bash
# Run only in an isolated Linux test environment with no physical USB nodes.
set -euo pipefail
cd "$(dirname "$0")/.."
binary="${1:-$PWD/.build/linux-tray/ViperBar}"
stage=$(mktemp -d)
compositor=
cleanup() {
    if [[ -n "$compositor" ]]; then
        kill "$compositor" 2>/dev/null || true
        wait "$compositor" || true
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
export HOME="$stage" XDG_RUNTIME_DIR="$stage" XDG_CONFIG_HOME="$stage/config"
unset DISPLAY WAYLAND_DISPLAY QT_QPA_PLATFORM
test -x "$binary"
"$binary" --version
"$binary" --help > "$stage/usage"
grep -q 'Usage: ViperBar' "$stage/usage"
rc=0
"$binary" --unknown > "$stage/out" 2> "$stage/err" || rc=$?
test "$rc" = 64 && test ! -s "$stage/out" && grep -q 'Usage:' "$stage/err" || exit 1
rc=0
"$binary" > "$stage/out" 2> "$stage/err" || rc=$?
test "$rc" = 1 && test ! -s "$stage/out" && grep -q 'desktop session' "$stage/err" || exit 1

export QT_QPA_PLATFORM=xcb
xvfb-run -a dbus-run-session -- ctest --test-dir .build/linux-tray/shell --no-tests=error --output-on-failure
host=(env VIPERBAR_PRIVATE_BUS=1 python3 Tests/LinuxShellTests/tray_host.py "$binary")
echo 'Testing the X11 system tray'
xvfb-run -a dbus-run-session -- "${host[@]}"

# Exercise the same Swift controller and Qt shell with a simulated mouse.
# The fixture has its own package and output. The release has no test switches.
fixture="$stage/fixture"
mkdir "$fixture"
cp -R Package.swift Sources Tests "$fixture/"
cp Tests/USBTransportTests/SimulatedHID.c "$fixture/Sources/USBTransport/HIDRaw.c"
cat > "$fixture/Sources/ViperCore/Fixture.swift" <<'SWIFT'
import FoundationEssentials
extension LinuxUSB {
    init() throws(ReadError) {
        try self.init(directory: URL(fileURLWithPath: "hidraw-fixture"))
    }
}
SWIFT
export VIPERBAR_LINUX_SHELL="$PWD/.build/linux-tray/shell/libViperBarLinuxShell.a"
flags=(--package-path "$fixture" -c release --static-swift-stdlib --disable-local-rpath)
swift build "${flags[@]}" --product ViperBar
simulated="$(swift build "${flags[@]}" --show-bin-path)/ViperBar"
unset VIPERBAR_LINUX_SHELL
xvfb-run -a dbus-run-session -- env VIPERBAR_PRIVATE_BUS=1 python3 Tests/LinuxShellTests/tray_host.py \
    "$simulated" --simulate-usb

echo 'Testing the Wayland system tray'
weston --backend=headless --socket=wayland-viperbar --width=1280 --height=800 \
    --renderer=pixman --idle-time=0 --no-config --log="$stage/weston.log" &
compositor=$!
for _ in {1..100}; do
    [[ -S "$stage/wayland-viperbar" ]] && break
    sleep .05
done
[[ -S "$stage/wayland-viperbar" ]] || { cat "$stage/weston.log" >&2; exit 1; }
export WAYLAND_DISPLAY="$stage/wayland-viperbar" QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland
export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
dbus-run-session -- "${host[@]}"
