# Package the verified portable files as MSIX. No installation or signing.
[CmdletBinding(DefaultParameterSetName='Store')]
param(
    [Parameter(Mandatory)][string]$Directory,
    [Parameter(Mandatory)][ValidateSet('x64','arm64')][string]$Arch,
    [Parameter(Mandatory, ParameterSetName='Trial')][switch]$Trial,
    [Parameter(Mandatory, ParameterSetName='Store')][string]$IdentityName,
    [Parameter(Mandatory, ParameterSetName='Store')][string]$Publisher,
    [Parameter(Mandatory, ParameterSetName='Store')][string]$PublisherDisplayName,
    [Parameter(Mandatory, ParameterSetName='Store')][version]$Version
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$zipName = "ViperBar-windows-$Arch-preview.zip"
$zip = (Resolve-Path "$Directory/$zipName").Path
if ((Get-Content "$Directory/SHA256SUMS" -Raw).Trim() -ne "$((Get-FileHash $zip).Hash)  $zipName") {
    throw 'Archive checksum mismatch'
}
$work = New-Item -ItemType Directory -Force -Path "$root/.build/msix-$([guid]::NewGuid())"
$payload = "$work/payload"
Expand-Archive -LiteralPath $zip -DestinationPath $payload
$revision = (Get-Content "$payload/REVISION" -Raw).Trim()
if ($revision -ne (git -C $root rev-parse HEAD) -or $LASTEXITCODE) { throw 'Check out the exact payload revision' }
foreach ($required in 'ViperBar-source.zip','LICENSE','NOTICE','swiftCore.dll') {
    if (!(Test-Path -LiteralPath "$payload/$required" -PathType Leaf)) { throw "Missing $required" }
}
foreach ($name in 'ViperBar.exe','viper-battery.exe') {
    $pe = [IO.File]::ReadAllBytes("$payload/$name")
    $machine = [BitConverter]::ToUInt16($pe, [BitConverter]::ToInt32($pe, 0x3c) + 4)
    if (($Arch -eq 'x64' -and $machine -ne 0x8664) -or ($Arch -eq 'arm64' -and $machine -ne 0xAA64)) {
        throw "Unexpected CPU for $name"
    }
}

[xml]$manifest = Get-Content "$root/packaging/windows/store/AppxManifest.xml" -Raw
$identity = $manifest.Package.Identity
$identity.ProcessorArchitecture = $Arch
if ($Trial) {
    $destination = "$work/trial"
} else {
    if ($Version.Major -lt 1 -or $Version.Revision -ne 0 -or $Publisher -notmatch '^CN=' -or
        $IdentityName -eq $identity.GetAttribute('Name') -or $Publisher -eq $identity.Publisher -or
        $PublisherDisplayName -eq $manifest.Package.Properties.PublisherDisplayName) {
        throw 'Provide a real Partner Center identity and a four-part Store version ending in .0'
    }
    $identity.SetAttribute('Name', $IdentityName)
    $identity.Publisher = $Publisher
    $identity.Version = $Version.ToString()
    $manifest.Package.Properties.PublisherDisplayName = $PublisherDisplayName
    $destination = "$root/dist/store-$($identity.Version)"
}
$manifest.Save("$payload/AppxManifest.xml")
$null = New-Item -ItemType Directory -Path "$payload/Assets"
Add-Type -AssemblyName System.Drawing
$icon = [Drawing.Image]::FromFile("$root/docs/icon.png")
try {
    foreach ($size in 44,50,150) {
        $logo = if ($size -eq 50) { 'StoreLogo' } else { "Square$($size)x$($size)Logo" }
        $bitmap = [Drawing.Bitmap]::new($size,$size)
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.DrawImage($icon,0,0,$size,$size)
            $bitmap.Save("$payload/Assets/$logo.png", [Drawing.Imaging.ImageFormat]::Png)
        } finally { $graphics.Dispose(); $bitmap.Dispose() }
    }
} finally { $icon.Dispose() }

$hostArch = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
$sdk = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots').KitsRoot10
foreach ($cpu in $hostArch,'x86') {
    $tool = Get-ChildItem "$sdk/bin/10.*/$cpu/makeappx.exe" -ErrorAction SilentlyContinue |
        Sort-Object { [version]$_.Directory.Parent.Name } -Descending | Select-Object -First 1
    if ($tool) { break }
}
if (!$tool) { throw 'Install Windows SDK packaging tools' }
& $tool.FullName pack /d $payload /p "$work/package.msix" /h SHA256 *> "$work/pack.log"
if ($LASTEXITCODE) { Get-Content "$work/pack.log"; throw 'MSIX packing failed' }
& $tool.FullName unpack /p "$work/package.msix" /d "$work/check" *> "$work/unpack.log"
if ($LASTEXITCODE) { throw 'MSIX unpacking failed' }
[xml]$checked = Get-Content "$work/check/AppxManifest.xml" -Raw
$actual = $checked.Package.Identity
if ($actual.ProcessorArchitecture -cne $Arch -or (!$Trial -and (
    $actual.GetAttribute('Name') -cne $IdentityName -or $actual.Publisher -cne $Publisher -or
    $actual.Version -cne $Version.ToString() -or
    $checked.Package.Properties.PublisherDisplayName -cne $PublisherDisplayName))) {
    throw 'MSIX manifest does not match the requested identity'
}
foreach ($file in Get-ChildItem $payload -Recurse -File) {
    $relative = [IO.Path]::GetRelativePath($payload, $file.FullName)
    if ((Get-FileHash $file.FullName).Hash -ne (Get-FileHash "$work/check/$relative").Hash) {
        throw "MSIX payload mismatch for $relative"
    }
}
$null = New-Item -ItemType Directory -Force -Path $destination
$output = "$destination/ViperBar-$Arch-$($identity.Version).msix"
Copy-Item "$work/package.msix" $output
Write-Output "Verified unsigned MSIX $output"
