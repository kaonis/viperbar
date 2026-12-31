# Run on a fresh Windows runner without installing Swift. No mouse required.
param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
$arch = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
$name = "ViperBar-windows-$arch-preview.zip"
$zip = Join-Path $Directory $name
$setup = (Resolve-Path "$Directory/ViperBar-Setup-$arch-preview.exe").Path
if ((Get-Content "$Directory/SHA256SUMS" -Raw).Trim() -ne "$((Get-FileHash $zip).Hash)  $name") {
    throw 'Archive checksum mismatch'
}
$bin = Join-Path ([IO.Path]::GetTempPath()) "ViperBar test $([guid]::NewGuid())"
Expand-Archive -LiteralPath $zip -DestinationPath $bin
if ($env:GITHUB_SHA -and (Get-Content "$bin/REVISION") -ne $env:GITHUB_SHA) { throw 'Wrong revision' }
if (!(Test-Path "$bin/swiftCore.dll")) { throw 'Swift runtime missing' }
if (!(Select-String -Quiet -SimpleMatch 'GPL-3.0-only' "$bin/NOTICE")) { throw 'Missing license notice' }
$archive = [IO.Compression.ZipFile]::OpenRead("$bin/ViperBar-source.zip")
try {
    foreach ($file in 'LICENSE','NOTICE','Package.swift','Sources/WindowsShell/Panel.cpp','scripts/package-windows.ps1') {
        if (!$archive.GetEntry("ViperBar/$file")) { throw "Missing source file $file" }
    }
} finally { $archive.Dispose() }
if ($env:GITHUB_ACTIONS -eq 'true') {
    & "$PSScriptRoot/package-store.ps1" -Trial -Directory $Directory -Arch $arch
}
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class ViperTest {
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string cls,string title);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr GetProp(IntPtr hwnd,string name);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd,StringBuilder text,int max);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern uint RegisterWindowMessage(string name);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hwnd,uint msg,IntPtr wp,IntPtr lp);
    [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr hwnd,int id);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
}
"@
function Get-TrayReads { [ViperTest]::GetProp($window, 'ViperBar.Reads').ToInt64() }
function Get-TrayText {
    $text = [Text.StringBuilder]::new(256)
    [void][ViperTest]::GetWindowText($window, $text, 256)
    $text.ToString()
}
function Send-TrayEvent($message, $value = 0) {
    if (![ViperTest]::PostMessage($window, $message, $value, 0)) { throw 'Could not deliver test event' }
}
function Wait-ViperPanel([string]$title) {
    for ($i = 0; $i -lt 80; $i++) {
        $panel = [ViperTest]::FindWindow('ViperBar.Panel', [NullString]::Value)
        if ($panel -eq [IntPtr]::Zero) {
            if (!$title) { return }
        } elseif ($title -and [ViperTest]::IsWindowVisible($panel)) {
            $processId = [uint32]0
            [void][ViperTest]::GetWindowThreadProcessId($panel, [ref]$processId)
            if ($processId -ne $tray.Id) { throw 'Unexpected panel process' }
            $text = [Text.StringBuilder]::new(300)
            [void][ViperTest]::GetWindowText($panel, $text, 300)
            if ($text.ToString().StartsWith($title)) { return $panel }
        }
        Start-Sleep -Milliseconds 50
    }
    throw "Panel did not reach expected state '$title'"
}
function Test-ViperPanel {
    $reads = Get-TrayReads
    $homeTitle = (Get-TrayText).Split("`n")[0]
    foreach ($event in 'Escape','Second click','Deactivate') {
        Start-Sleep -Milliseconds 250  # Ignore the prior dismissal's double-click interval.
        $select = switch ($event) {
            'Escape' { 0x10401 } # NIN_KEYSELECT
            'Deactivate' { 0x1007B } # WM_CONTEXTMENU
            default { 0x10400 } # NIN_SELECT
        }
        $point = (300 -shl 16) + 400
        if (![ViperTest]::PostMessage($window, 0x8001, $point, $select)) { throw 'Tray click failed' }
        $panel = Wait-ViperPanel $homeTitle
        switch ($event) {
            'Escape' {
                foreach ($id in 10,7) {
                    $button = [ViperTest]::GetDlgItem($panel, $id)
                    if (!$button.ToInt64()) { throw "Missing button $id" }
                    [void][ViperTest]::PostMessage($button, 0xF5, 0, 0) # BM_CLICK
                    $expected = if ($id -eq 10) { 'ViperBar settings' } else { 'About ViperBar' }
                    $null = Wait-ViperPanel $expected
                    if ($id -eq 7) {
                        foreach ($link in 12,13,14) {
                            if (![ViperTest]::IsWindowVisible([ViperTest]::GetDlgItem($panel, $link))) {
                                throw "Missing About link $link"
                            }
                        }
                    }
                    [void][ViperTest]::PostMessage($panel, 0x100, 8, 0) # Backspace
                    $null = Wait-ViperPanel $homeTitle
                }
                [void][ViperTest]::PostMessage($panel, 0x100, 27, 0)
            }
            'Second click' { [void][ViperTest]::PostMessage($window, 0x8001, $point, $select) }
            'Deactivate' { [void][ViperTest]::PostMessage($panel, 6, 0, 0) } # WA_INACTIVE
        }
        Wait-ViperPanel ''
    }
    if ((Get-TrayReads) -ne $reads) { throw 'Opening the panel triggered a read' }
    Write-Output 'Verified both tray buttons, cached panel, Settings, About links, Backspace, Escape, second click and deactivation.'
}
if ([ViperTest]::FindWindow('ViperBar.Tray', [NullString]::Value) -ne [IntPtr]::Zero) {
    throw 'Exit the existing tray app before verification'
}
$path = $env:PATH
Push-Location $bin
try {
    $env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"
    $help = & ./viper-battery.exe --help
    if ($LASTEXITCODE -or !($help -match 'Usage:')) { throw 'Packaged help failed' }
    $output = & ./viper-battery.exe --json 2> error.txt
    if ($LASTEXITCODE -ne 2 -or $output -or !(Get-Content error.txt -Raw).Contains('Connect')) {
        throw 'Expected no hardware, exit 2 and empty stdout'
    }
    $version = & ./viper-battery.exe --version
    if ($LASTEXITCODE -or !($version -match '^viper-battery ')) { throw 'Packaged version failed' }
    & "$PSScriptRoot/test-signing-inputs.ps1" -Payload $bin -Installer $setup -Version ($version -replace '^viper-battery ', '')
    $tray = Start-Process ./ViperBar.exe -WindowStyle Hidden -PassThru
    for ($i = 0; $i -lt 50; $i++) {
        $window = [ViperTest]::FindWindow('ViperBar.Tray', [NullString]::Value)
        if ($window -ne [IntPtr]::Zero -and (Get-TrayText).Contains('Connect')) { break }
        Start-Sleep -Milliseconds 200
    }
    $owner = [uint32]0
    [void][ViperTest]::GetWindowThreadProcessId($window, [ref]$owner)
    if ($owner -ne $tray.Id -or (Get-TrayReads) -ne 1 -or !(Get-TrayText).Contains('Connect')) {
        throw 'Tray did not settle to disconnected'
    }
    $second = Start-Process ./ViperBar.exe -WindowStyle Hidden -PassThru
    if (!$second.WaitForExit(3000) -or $second.ExitCode) { throw 'Second instance did not exit' }
    Test-ViperPanel
    Send-TrayEvent ([ViperTest]::RegisterWindowMessage('TaskbarCreated'))
    Send-TrayEvent 0x218 4    # PBT_APMSUSPEND
    Send-TrayEvent 0x2B1 7   # WTS_SESSION_LOCK
    Send-TrayEvent 0x218 18   # PBT_APMRESUMEAUTOMATIC
    Start-Sleep -Milliseconds 1500
    if ((Get-TrayReads) -ne 1) { throw 'Read while locked' }
    Send-TrayEvent 0x2B1 8   # WTS_SESSION_UNLOCK
    Start-Sleep -Seconds 3
    if ((Get-TrayReads) -ne 2 -or !(Get-TrayText).Contains('Connect')) { throw 'Resume check failed' }
    Send-TrayEvent 0x10
    if (!$tray.WaitForExit(4000) -or $tray.ExitCode) { throw 'Exit failed' }
    Write-Output "Verified $arch CLI, tray, offline state, second launch and simulated power/session events."
} finally {
    if ($tray -and !$tray.HasExited) { $tray.Kill() }
    $env:PATH = $path
    Pop-Location
}
