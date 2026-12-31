#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(awk -F'"' '/static let current/ {print $2}' Sources/ViperCore/Version.swift)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
out="$PWD/dist"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# Separate builds keep both slices independent of the host CPU and Xcode paths.
bins=()
for cpu in arm64 x86_64; do
    flags=(--build-system native -c release --triple "$cpu-apple-macosx13.0" --disable-local-rpath)
    swift build "${flags[@]}"
    bins+=("$(swift build "${flags[@]}" --show-bin-path)")
done
app="$stage/ViperBar.app"
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS" "$stage/ViperBar.iconset" "$stage/cli" "$out"
sed "s/>VERSION</>$version</g" Resources/Info.plist > "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
swift scripts/icon.swift "$stage/ViperBar.iconset"
iconutil -c icns "$stage/ViperBar.iconset" -o "$resources/ViperBar.icns"
git archive --format=zip --prefix=ViperBar/ -o "$stage/cli/ViperBar-source.zip" HEAD
cp LICENSE NOTICE "$stage/cli/"
cp LICENSE NOTICE "$stage/cli/ViperBar-source.zip" "$resources/"
universal() {
    local name="$1" binary="$2"
    lipo -create "${bins[0]}/$name" "${bins[1]}/$name" -output "$binary"
    lipo "$binary" -verify_arch arm64
    lipo "$binary" -verify_arch x86_64
    strip -x "$binary"
}
universal ViperBar "$app/Contents/MacOS/ViperBar"
universal viper-battery "$stage/cli/viper-battery"
for target in "$app" "$stage/cli/viper-battery"; do
    codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime --timestamp=none "$target"
    codesign --verify --strict --all-architectures "$target"
done

rm -rf "$out/ViperBar.app"
ditto "$app" "$out/ViperBar.app"
cp "$stage/cli/viper-battery" "$out/"
ditto -c -k --keepParent --norsrc "$app" "$out/ViperBar-universal.zip"
ditto -c -k --norsrc "$stage/cli" "$out/viper-battery-universal.zip"
(cd "$out" && shasum -a 256 ViperBar-universal.zip viper-battery-universal.zip > SHA256SUMS)
echo "ViperBar $version packaged in $out"
