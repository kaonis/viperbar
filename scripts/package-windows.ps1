# Package only release products and their recursive runtime imports.
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/.."
# Embed VERSIONINFO before signing. Both executable products share this resource.
$work = New-Item -ItemType Directory -Force -Path ".build/version-$([guid]::NewGuid())"
$source = Get-Content Sources/ViperCore/Version.swift -Raw
if ($source -notmatch 'static let current = "((\d+\.\d+\.\d+)(?:-beta\.(\d+))?)"') {
    throw 'Missing Windows version'
}
$version = $Matches[1]
$fileVersion = $Matches[2] + '.' + [int]$Matches[3]
$template = Get-Content packaging/windows/ViperBar.rc.in -Raw
$template.Replace('@NUMBERS@', $fileVersion.Replace('.', ',')).Replace('@FILE_VERSION@', $fileVersion).Replace(
    '@VERSION@', $version) | Set-Content "$work/ViperBar.rc" -Encoding ascii
llvm-rc /no-preprocess /FO "$work/ViperBar.res" "$work/ViperBar.rc"
if ($LASTEXITCODE) { throw 'Could not compile Windows version metadata' }
swift build -c release -Xlinker "$work/ViperBar.res"
if ($LASTEXITCODE) { throw 'Release build failed' }
$bin = swift build -c release --show-bin-path
$target = swift -print-target-info | ConvertFrom-Json
$arch = switch ($target.target.arch) { x86_64 { 'x64' } aarch64 { 'arm64' } default { throw 'Unexpected CPU' } }
$name = "ViperBar-windows-$arch-preview"
$stage = New-Item -ItemType Directory -Path ".build/stage-$([guid]::NewGuid())"
$dist = New-Item -ItemType Directory -Force -Path "dist/windows-$arch"
$runtime = $target.paths.runtimeLibraryPaths | Where-Object { $_ -match '[\\/]Runtimes[\\/]' } | Select-Object -First 1
if (!$runtime -or !(Test-Path "$runtime/swiftCore.dll")) { throw 'Install the Swift runtime with the toolchain' }

function Copy-ViperBinary($source) {
    $file = Split-Path -Leaf $source
    if (Test-Path "$stage/$file") { return }
    Copy-Item -LiteralPath $source -Destination $stage
    $headers = llvm-objdump -p $source
    if ($LASTEXITCODE) { throw "Cannot inspect $file" }
    if ($file -eq 'ViperBar.exe' -and !($headers -match 'Subsystem\s+00000002')) { throw 'Expected GUI subsystem' }
    foreach ($line in $headers) {
        if ($line -match '^\s+DLL Name: ([\w.-]+\.dll)\s*$') {
            $dll = $Matches[1]
            if (Test-Path "$runtime/$dll") {
                Copy-ViperBinary "$runtime/$dll"
            } elseif ($dll -notmatch '^(api-ms-|ext-ms-)' -and !(Test-Path "$env:SystemRoot/System32/$dll")) {
                throw "Missing $dll imported by $file"
            }
        }
    }
}

Copy-ViperBinary "$bin/ViperBar.exe"
Copy-ViperBinary "$bin/viper-battery.exe"
Copy-Item LICENSE,NOTICE,docs/windows.md,docs/windows-panel.png $stage
git rev-parse HEAD | Set-Content "$stage/REVISION" -Encoding ascii
if ($LASTEXITCODE) { throw 'Missing source revision' }
git archive --format=zip --prefix=ViperBar/ -o "$stage/ViperBar-source.zip" (Get-Content "$stage/REVISION")
if ($LASTEXITCODE) { throw 'Could not archive source' }

function Copy-SwiftNotice($project, $file, $digest) {
    $url = "https://raw.githubusercontent.com/swiftlang/$project/swift-6.4.4-RELEASE/$file"
    $out = "$stage/$project-$file"
    Invoke-WebRequest $url -OutFile $out -MaximumRetryCount 3
    if ((Get-FileHash $out).Hash -ne $digest) { throw "Unexpected notice for $project" }
}
Copy-SwiftNotice swift LICENSE.txt 770AF8291F708538D8FF885A0BBC4E045CD700531741C4F99528D435C14D7F55
Copy-SwiftNotice swift-foundation LICENSE.md 2245A990B635558BE210FB3EB4F8A6F7A49AEBC0FEFBF5859146A65DDC7DDCF3
Copy-SwiftNotice swift-foundation NOTICE.txt C2E757911B86A76230099804831D8D847A865E88B5912171627492A7A49F0456
Copy-SwiftNotice swift-corelibs-libdispatch LICENSE 0CA84095D1DE77CAD1A866EBBAD28F8DB98A0826C6055D92B0608C5BAA1643E2
$zip = "$dist/$name.zip"
Compress-Archive -Path "$stage/*" -DestinationPath $zip -Force
"$((Get-FileHash $zip).Hash.ToLowerInvariant())  $name.zip" | Set-Content "$dist/SHA256SUMS" -Encoding ascii
Get-Content "$dist/SHA256SUMS"
& "$PSScriptRoot/build-installer.ps1" -Arch $arch -Payload $stage -Destination $dist
