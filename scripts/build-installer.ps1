# Package the same files as the portable ZIP. The compiler stays in .build.
param(
    [Parameter(Mandatory)][ValidateSet('x64','arm64')][string]$Arch,
    [Parameter(Mandatory)][string]$Payload,
    [Parameter(Mandatory)][string]$Destination
)
$ErrorActionPreference = 'Stop'
$payloadPath = (Resolve-Path -LiteralPath $Payload).Path
$out = (Resolve-Path -LiteralPath $Destination).Path
$work = New-Item -ItemType Directory -Path "$PSScriptRoot/../.build/setup-$([guid]::NewGuid())"
$revision = (Get-Content "$payloadPath/REVISION" -Raw).Trim()
if ($revision -notmatch '^[a-f0-9]{40}$') { throw 'Invalid revision' }
$versionText = & "$payloadPath/viper-battery.exe" --version
if ($LASTEXITCODE -or $versionText -notmatch '^viper-battery ((\d+\.\d+\.\d+)(?:-beta\.(\d+))?)$') {
    throw 'Windows version unavailable'
}
$version = $Matches[1]
$fileVersion = $Matches[2] + '.' + [int]$Matches[3]

$archive = "$PSScriptRoot/../.build/nsis-3.13.zip"
$digest = 'ba63dffc4410ee89193e1cb5a41989991bd77c61068da17e3156d136b7b0b3d8'
if (!(Test-Path -LiteralPath $archive)) {
    $url = 'https://downloads.sourceforge.net/project/nsis/NSIS%203/3.13/nsis-3.13.zip'
    curl.exe --proto '=https' --fail --location --retry 3 $url -o "$work/compiler.zip"
    if ($LASTEXITCODE -or (Get-FileHash "$work/compiler.zip").Hash -ne $digest) { throw 'NSIS download failed' }
    Copy-Item "$work/compiler.zip" $archive
}
if ((Get-FileHash $archive).Hash -ne $digest) { throw 'NSIS checksum mismatch' }
Expand-Archive -LiteralPath $archive -DestinationPath $work

# NSIS uses ICO for shortcuts and a portrait BMP in the wizard.
Add-Type -AssemblyName System.Drawing
$icon = [Drawing.Image]::FromFile((Resolve-Path "$PSScriptRoot/../docs/icon.png").Path)
$panel = [Drawing.Bitmap]::new(328, 628)
$graphics = [Drawing.Graphics]::FromImage($panel)
try {
    $graphics.Clear([Drawing.Color]::FromArgb(20, 43, 48))
    $graphics.DrawImageUnscaled($icon, 36, 186)
    $panel.Save("$work/wizard.bmp", [Drawing.Imaging.ImageFormat]::Bmp)
    $png = [IO.File]::ReadAllBytes((Resolve-Path "$PSScriptRoot/../docs/icon.png").Path)
    if ($icon.Width -ne 256 -or $icon.Height -ne 256) { throw 'Expected a 256px icon' }
    # One 256px, 32-bit PNG entry at offset 22.
    $header = [byte[]](0,0,1,0,1,0,0,0,0,0,1,0,32,0)
    [IO.File]::WriteAllBytes("$work/ViperBar.ico", $header + [BitConverter]::GetBytes($png.Length) +
        [BitConverter]::GetBytes([int]22) + $png)
} finally {
    $graphics.Dispose()
    $panel.Dispose()
    $icon.Dispose()
}

# Delete only files that this exact build installed. Runtime imports differ by CPU.
$files = Get-ChildItem -LiteralPath $payloadPath -File
$files | ForEach-Object {
    if ($_.Name -notmatch '^[a-zA-Z0-9_.-]+$') { throw 'Unexpected payload file name' }
    'Delete "$INSTDIR\' + $_.Name + '"'
} | Set-Content "$work/remove-payload.nsh" -Encoding ascii
$size = [Math]::Ceiling(($files | Measure-Object Length -Sum).Sum / 1KB) + 150
$name = "ViperBar-Setup-$Arch-preview.exe"
& "$work/nsis-3.13/Bin/makensis.exe" /V2 /WX "/DARCH=$Arch" "/DPAYLOAD=$payloadPath" "/DWORK=$work" `
    "/DVERSION=$version" "/DFILEVERSION=$fileVersion" "/DREV=$($revision.Substring(0,7))" `
    "/DSIZE_KB=$size" "/DOUTPUT=$out/$name" `
    "$PSScriptRoot/../packaging/windows/ViperBar.nsi"
if ($LASTEXITCODE) { throw 'Installer build failed' }
"$((Get-FileHash "$out/$name").Hash.ToLowerInvariant())  $name" | Set-Content "$out/SETUP-SHA256SUMS" -Encoding ascii
Get-Content "$out/SETUP-SHA256SUMS"
