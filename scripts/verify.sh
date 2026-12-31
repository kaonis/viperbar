#!/bin/bash
# Test the deliverables after extraction, including permissions and signatures.
set -euo pipefail
cd "$(dirname "$0")/../dist"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
shasum -a 256 -c SHA256SUMS
ditto -x -k ViperBar-universal.zip "$stage"
ditto -x -k viper-battery-universal.zip "$stage"
cd "$stage"
app=ViperBar.app
cli=./viper-battery
plist="$app/Contents/Info.plist"
for target in "$app" "$cli"; do
    codesign --verify --all-architectures --strict "$target"
done
for binary in "$app/Contents/MacOS/ViperBar" "$cli"; do
    test -x "$binary"
    lipo -archs "$binary"
    lipo "$binary" -verify_arch arm64
    lipo "$binary" -verify_arch x86_64
    if otool -L "$binary" | grep -Eq '/(opt/homebrew|usr/local|Users)/'; then
        echo "Non-system dependency in $binary" >&2
        exit 1
    fi
done
test -s "$app/Contents/Resources/ViperBar.icns"
for file in LICENSE NOTICE ViperBar-source.zip; do
    test -s "$file"
    cmp "$file" "$app/Contents/Resources/$file"
done
grep -q 'GPL-3.0-only' NOTICE
unzip -tq ViperBar-source.zip 'ViperBar/scripts/build.sh' 'ViperBar/Sources/ViperBar/App.swift'
test "$(plutil -extract LSUIElement raw "$plist")" = true
version=$(plutil -extract CFBundleShortVersionString raw "$plist")
test "$("$cli" --version)" = "viper-battery $version"
"$cli" --help
status=0
"$cli" --bad-option >/dev/null 2>&1 || status=$?
test "$status" = 64
if [[ "${CI:-}" == true ]]; then
    # GitHub-hosted macOS runners have no physical Viper attached.
    status=0
    "$cli" --json > output 2> error || status=$?
    test "$status" = 2 && test ! -s output && grep -q 'Connect' error || exit 1
fi
echo "Verified both $version archives"
