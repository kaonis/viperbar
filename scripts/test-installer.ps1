# This test installs and removes two copies in succession on a fresh CI runner.
param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'Run this test on a disposable Actions runner' }
$arch = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
$name = "ViperBar-Setup-$arch-preview.exe"
$setup = (Resolve-Path "$Directory/$name").Path
if ((Get-Content "$Directory/SETUP-SHA256SUMS" -Raw).Trim() -ne "$((Get-FileHash $setup).Hash)  $name") {
    throw 'Installer checksum mismatch'
}
$root = "$env:LOCALAPPDATA\Programs\ViperBar"
$app = "$root\ViperBar.exe"
$link = Join-Path ([Environment]::GetFolderPath('Programs')) 'ViperBar.lnk'
$registration = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ViperBar'
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
function Get-ViperStartup {
    if (Test-Path $run) { (Get-Item $run).GetValue('ViperBar') }
}
function Invoke-ViperSetup($file, $options, $expected = 0) {
    $process = Start-Process $file -ArgumentList $options -WindowStyle Hidden -PassThru -Wait
    if ($process.ExitCode -ne $expected) { throw "Expected $expected from setup, got $($process.ExitCode)" }
}
function Assert-EmptyInstall {
    if ((Test-Path $root) -or (Test-Path $link) -or (Test-Path $registration) -or (Get-ViperStartup)) {
        throw 'Found a ViperBar installation, shortcut or startup entry'
    }
}

$portable = Join-Path $env:RUNNER_TEMP "portable-$([guid]::NewGuid())"
Expand-Archive "$Directory/ViperBar-windows-$arch-preview.zip" $portable
foreach ($optIn in $false, $true) {
    Assert-EmptyInstall
    $options = if ($optIn) { '/S /STARTUP' } else { '/S' }
    Invoke-ViperSetup $setup $options
    $info = Get-ItemProperty $registration
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
    if ($info.InstallLocation -ne $root -or $info.UninstallString -ne ('"' + $root + '\Uninstall.exe"') -or
        $shortcut.TargetPath -ne $app -or !(Test-Path "$root/ViperBar.ico")) { throw 'Invalid installation' }
    foreach ($file in (Get-ChildItem $portable -File)) {
        if ((Get-FileHash $file.FullName).Hash -ne (Get-FileHash "$root/$($file.Name)").Hash) {
            throw "Installer differs from the portable build for $($file.Name)"
        }
    }
    if ($optIn) {
        if ((Get-ViperStartup) -ne ('"' + $app + '"')) { throw 'Incorrect sign-in command' }
    } elseif (Get-ViperStartup) { throw 'Sign-in enabled by default' }
    $version = & "$root/viper-battery.exe" --version
    if ($LASTEXITCODE -or !$info.DisplayVersion -or $version -ne "viper-battery $($info.DisplayVersion)" -or
        (Get-Item $setup).VersionInfo.ProductVersion -ne $info.DisplayVersion) {
        throw 'Setup, installed app and CLI versions must agree'
    }
    Invoke-ViperSetup $setup '/S' 4  # An existing installation must be left alone.
    if ($optIn) { Set-Content "$root/user-note.txt" 'keep' }
    Invoke-ViperSetup "$root/Uninstall.exe" '/S'
    if ($optIn) {
        if ((Get-Content "$root/user-note.txt") -ne 'keep') { throw 'Removed unrelated content' }
        Remove-Item -LiteralPath "$root/user-note.txt"
        [IO.Directory]::Delete($root, $false)  # Only succeeds if empty.
    }
    Assert-EmptyInstall
}
Write-Output "Verified $arch install, byte equality, Start menu, startup opt-in and uninstall."
