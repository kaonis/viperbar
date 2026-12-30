#!/usr/bin/env bash
# For the isolated CI container only. Run the packaged binary as nobody with
# synthetic sysfs paths. No USB nodes are mounted into this fixture.
set -euo pipefail
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
chmod 755 "$sandbox"
cp "$1" "$sandbox/viper-battery"
mkdir -p "$sandbox/proc/self"
ln -s /viper-battery "$sandbox/proc/self/exe" # Swift locates its runtime through /proc.

check() {
    local rc=0
    chroot --userspec=65534:65534 "$sandbox" /viper-battery --json \
        > "$sandbox/out" 2> "$sandbox/err" || rc=$?
    test "$rc" = "$1" && test ! -s "$sandbox/out" && grep -q "$2" "$sandbox/err" || {
        cat "$sandbox/err" >&2
        echo "Expected exit $1 with '$2', got $rc" >&2
        exit 1
    }
}

check 2 Connect
usb="$sandbox/sys/devices/usb1/1-1"
iface="$usb/1-1:1.3"
node="$iface/0003:1532:00E6.0001/hidraw/hidraw6"
mkdir -p "$node" "$sandbox/sys/class/hidraw" "$sandbox/dev"
echo 1532 > "$usb/idVendor"
echo 00e6 > "$usb/idProduct"
echo 00 > "$iface/bInterfaceNumber"
echo 241:6 > "$node/dev"
ln -s "${node#"$sandbox"}" "$sandbox/sys/class/hidraw/hidraw6"
touch "$sandbox/dev/hidraw6"
check 2 Connect
echo 03 > "$iface/bInterfaceNumber"
check 1 'access denied'
chown 65534:65534 "$sandbox/dev/hidraw6"
check 1 unavailable
echo 00e7 > "$usb/idProduct"
check 2 Connect
test ! -s "$sandbox/dev/hidraw6"
echo "Verified static CLI discovery and permission errors"
