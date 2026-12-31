#!/usr/bin/env bash
# Create the standalone CLI and optionally a matching desktop bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 0 || ( $# == 1 && "$1" == --desktop ) ]] || { echo "Usage: $0 [--desktop]" >&2; exit 64; }
arch=$(uname -m)
case "$(uname -s)/$arch" in
    Linux/x86_64|Linux/aarch64) ;;
    *) echo "Use a native Linux x86_64 or aarch64 builder." >&2; exit 1 ;;
esac
sdk="$arch-swift-linux-musl"
flags=(--swift-sdk "$sdk" -c release)
swift build "${flags[@]}" --product viper-battery
bin="$(swift build "${flags[@]}" --show-bin-path)/viper-battery"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

name="viper-battery-linux-$arch-preview"
out="$PWD/dist/linux-$arch"
mkdir -p "$stage/$name" "$stage/check" "$out"
strip --strip-all "$bin" -o "$stage/$name/viper-battery"
cp LICENSE NOTICE packaging/linux/{70-viperbar.rules,musl-COPYRIGHT} "$stage/$name/"
# CI mounts a checkout owned by the host inside an isolated build container.
git -c safe.directory="$PWD" archive --format=zip --prefix=ViperBar/ -o "$stage/$name/ViperBar-source.zip" HEAD
cp docs/linux.md "$stage/$name/README.md"
cp docs/{tray-linux,settings-linux}.png "$stage/$name/"
swift_root=$(dirname "$(dirname "$(readlink -f "$(command -v swift)")")")
cp "$swift_root/share/swift/LICENSE.txt" "$stage/$name/Swift-LICENSE.txt"
printf '%s\n' "${GITHUB_SHA:-local}" > "$stage/$name/REVISION"

tar -czf "$out/$name.tar.gz" -C "$stage" "$name"
(
    cd "$out"
    sha256sum "$name.tar.gz" > SHA256SUMS
    sha256sum -c SHA256SUMS
)
tar -xzf "$out/$name.tar.gz" -C "$stage/check"
test -s "$stage/check/$name/ViperBar-source.zip"
grep -q 'GPL-3.0-only' "$stage/check/$name/NOTICE"
cli="$stage/check/$name/viper-battery"
test -x "$cli"
readelf -l -d "$cli" > "$stage/elf"
if grep -Eq 'INTERP|NEEDED' "$stage/elf"; then
    echo "The preview must run without a dynamic loader or shared libraries." >&2
    exit 1
fi
version=$(awk -F'"' '/static let linuxPreview/ {print $2}' Sources/ViperCore/Version.swift)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+-preview\.[0-9]+$ ]]
test "$("$cli" --version)" = "viper-battery $version"
# Let the CLI finish before matching. An early grep -q exit can cause SIGPIPE under pipefail.
"$cli" --help > "$stage/help"
grep -q 'Usage: viper-battery' "$stage/help"
grep -q 'wireless receiver' "$stage/help"
check_failure() {
    local expected="$1" message="$2" rc=0
    shift 2
    "$cli" "$@" > "$stage/stdout" 2> "$stage/stderr" || rc=$?
    test "$rc" = "$expected"
    test ! -s "$stage/stdout"
    grep -q "$message" "$stage/stderr"
}
check_failure 64 Usage --bad-option
if [[ "${CI:-}" == true ]]; then
    # Only the isolated CI builder is known to have no hardware.
    check_failure 2 Connect --json
    check_failure 2 Connect
    if [[ "$EUID" == 0 ]]; then
        bash Tests/USBTransportTests/static-cli.sh "$cli"
    fi
fi
echo "Verified $out/$name.tar.gz"

if [[ "${1:-}" == --desktop ]]; then
    flags=()
    if [[ "${CI:-}" == true ]]; then flags+=(--tests); fi
    ./scripts/build-linux-tray.sh "${flags[@]}"
    desktop="ViperBar-linux-$arch-preview"
    bundle="$stage/$desktop"
    dest="$PWD/dist/linux-tray-$arch"
    mkdir -p "$bundle" "$dest"
    cp -R "$stage/$name/." "$bundle/"
    cp .build/linux-tray/{ViperBar,ViperBar.png} "$bundle/"
    tar -czf "$dest/$desktop.tar.gz" -C "$stage" "$desktop"
    (
        cd "$dest"
        sha256sum "$desktop.tar.gz" > SHA256SUMS
        sha256sum -c SHA256SUMS
    )
    tar -xzf "$dest/$desktop.tar.gz" -C "$stage/check"
    extracted="$stage/check/$desktop"
    test -x "$extracted/ViperBar"
    test -s "$extracted/ViperBar.png"
    cmp "$extracted/viper-battery" "$cli"
    cmp "$extracted/ViperBar-source.zip" "$stage/check/$name/ViperBar-source.zip"
    test "$("$extracted/ViperBar" --version)" = "ViperBar $version"
    if [[ "${CI:-}" == true ]]; then ./scripts/test-linux-tray.sh "$extracted/ViperBar"; fi
    echo "Verified $dest/$desktop.tar.gz"
fi
