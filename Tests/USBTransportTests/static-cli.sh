#!/usr/bin/env bash
# In the isolated CI container, run the packaged CLI and then a test-only CLI
# as nobody against synthetic sysfs paths. No USB nodes enter the sandbox.
set -euo pipefail
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
sandbox="$stage/root"
mkdir -m 755 "$sandbox"
cp "$1" "$sandbox/viper-battery"
mkdir -p "$sandbox/proc/self"
ln -s /viper-battery "$sandbox/proc/self/exe" # Swift locates its runtime through /proc.

check() {
    local expected=$1 message=$2 rc=0 output=err empty=out
    shift 2
    if [[ "$expected" == 0 ]]; then output=out; empty=err; fi
    chroot --userspec=65534:65534 "$sandbox" /viper-battery "$@" \
        > "$sandbox/out" 2> "$sandbox/err" || rc=$?
    if [[ "$rc" != "$expected" || -s "$sandbox/$empty" ]] || ! grep -Fq "$message" "$sandbox/$output"; then
        cat "$sandbox/out" "$sandbox/err" >&2
        echo "Expected exit $expected with '$message', got $rc" >&2
        exit 1
    fi
}

# Without /proc/self/maps the static Swift runtime can lose even argv[0].
# Never interpret missing arguments as a request to read the mouse.
cmdline="$sandbox/proc/self/cmdline"
check 64 'command line' --help
printf '/viper-battery\0--help' > "$cmdline"
check 64 'command line' --help
printf '%s\0' /viper-battery --help > "$cmdline"
check 0 Usage --help
printf '%s\0' /viper-battery --version > "$cmdline"
check 0 'viper-battery ' --version
printf '%s\0' /viper-battery --json '' > "$cmdline"
check 64 Usage --json ''
printf '%s\0' /viper-battery > "$cmdline"
check 2 Connect
printf '%s\0' /viper-battery --json > "$cmdline"
check 2 Connect --json

add_endpoint() {
    local n=$1 usb="$sandbox/sys/devices/usb1/1-$1"
    local iface="$usb/1-$n:1.3"
    local node="$iface/0003:1532:00E$n.0001/hidraw/hidraw$n"
    mkdir -p "$node" "$sandbox/sys/class/hidraw" "$sandbox/dev"
    echo 1532 > "$usb/idVendor"
    echo "00e$n" > "$usb/idProduct"
    echo 03 > "$iface/bInterfaceNumber"
    echo "241:$n" > "$node/dev"
    ln -sfn "${node#"$sandbox"}" "$sandbox/sys/class/hidraw/hidraw$n"
    touch "$sandbox/dev/hidraw$n"
}

add_endpoint 6
usb="$sandbox/sys/devices/usb1/1-6"
iface="$usb/1-6:1.3"
echo 00 > "$iface/bInterfaceNumber"
check 2 Connect --json
echo 03 > "$iface/bInterfaceNumber"
check 1 'access denied' --json
chown 65534:65534 "$sandbox/dev/hidraw6"
check 1 unavailable --json
echo 00e7 > "$usb/idProduct"
check 2 Connect --json
test ! -s "$sandbox/dev/hidraw6"
echo "Verified static CLI arguments, discovery and permission errors"

# Exercise successful reads in an isolated build. Never put simulated hardware
# in the distributed CLI or modify the checkout used to package it.
fixture="$stage/fixture"
mkdir "$fixture"
cp -R Package.swift Sources Tests "$fixture/"
cp Tests/USBTransportTests/SimulatedHID.c "$fixture/Sources/USBTransport/HIDRaw.c"
flags=(--package-path "$fixture" --swift-sdk "$(uname -m)-swift-linux-musl" -c release)
swift build "${flags[@]}" --product viper-battery
cp "$(swift build "${flags[@]}" --show-bin-path)/viper-battery" "$sandbox/viper-battery"

add_endpoint 6
wireless='{"charging":false,"connection":"wireless","percent":39,"rawLevel":100}'
wired='{"charging":true,"connection":"wired","percent":39,"rawLevel":100}'
check_json() {
    VIPER_FIXTURE="$1" check 0 "$2" --json
    printf '%s\n' "$2" | cmp - "$sandbox/out"
}

check_json wireless "$wireless"
check_json retry "$wireless"
check_json partial '{"charging":null,"connection":"wireless","percent":39,"rawLevel":100}'
VIPER_FIXTURE=unplug check 1 unavailable --json
VIPER_FIXTURE=asleep check 1 'Wake the mouse' --json
VIPER_FIXTURE=short check 1 'Unexpected battery response' --json
VIPER_FIXTURE=corrupt check 1 'Unexpected battery response' --json
add_endpoint 5
check_json both "$wired"
check_json deny-cable "$wireless"
rm "$sandbox/sys/class/hidraw/hidraw6"
check_json cable "$wired"
rm "$sandbox/sys/class/hidraw/hidraw5"
check 2 Connect --json
add_endpoint 6
check_json reconnected "$wireless"
printf '%s\0' /viper-battery > "$cmdline"
check 0 '39%  (100/255)  Not charging  ·  wireless'
printf '%s\0' /viper-battery --help > "$cmdline"
VIPER_FIXTURE=no-usb check 0 Usage --help
printf '%s\0' /viper-battery --unknown > "$cmdline"
VIPER_FIXTURE=no-usb check 64 Usage --unknown
rm "$cmdline"
VIPER_FIXTURE=no-usb check 64 'command line' --help
echo "Verified simulated USB switching, JSON output, charging and error handling"
