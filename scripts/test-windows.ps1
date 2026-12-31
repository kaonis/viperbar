# PowerShell 7. The test binary lives in its own package and cannot enter dist.
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/.."
swift test
if ($LASTEXITCODE) { throw 'Swift tests failed' }
clang -I Sources/WindowsHID/include Tests/USBTransportTests/WindowsHIDTests.c Sources/WindowsHID/Sample.c -o .build/hid-test.exe
if ($LASTEXITCODE) { throw 'Could not compile HID tests' }
& .build/hid-test.exe
if ($LASTEXITCODE) { throw 'HID tests failed' }

clang -I Sources/WindowsShell/include -c Sources/WindowsShell/Icon.c -o .build/shell-test-icon.obj
if ($LASTEXITCODE) { throw 'Could not compile shell icon' }
clang++ -std=c++17 -I Sources/WindowsShell/include Tests/WindowsShellTests/PanelTests.cpp `
    Sources/WindowsShell/Glyph.cpp .build/shell-test-icon.obj -o .build/shell-test.exe `
    -lgdi32 -luser32 -ladvapi32 -lcomctl32 -ldwmapi -lgdiplus
if ($LASTEXITCODE) { throw 'Could not compile shell tests' }
& .build/shell-test.exe
if ($LASTEXITCODE) { throw "Panel test failed ($LASTEXITCODE)" }
Write-Output 'Verified packaged and standalone panel controls and link routing.'

$fixture = Join-Path ([IO.Path]::GetTempPath()) "viper-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $fixture | Out-Null
try {
    Copy-Item Package.swift,Sources,Tests $fixture -Recurse
    Copy-Item Tests/USBTransportTests/SimulatedWindows.c "$fixture/Sources/WindowsHID/WindowsHID.c" -Force
    swift build --package-path $fixture -c release --product viper-battery
    if ($LASTEXITCODE) { throw 'Fixture build failed' }
    $bin = swift build --package-path $fixture -c release --show-bin-path
    function Test-ViperCLI($scenario, $code, $expected, $arguments = @('--json')) {
        $info = [Diagnostics.ProcessStartInfo]::new("$bin/viper-battery.exe")
        $info.Environment['VIPER_FIXTURE'] = $scenario
        $info.RedirectStandardOutput = $info.RedirectStandardError = $true
        $info.StandardOutputEncoding = $info.StandardErrorEncoding = [Text.Encoding]::UTF8
        $info.CreateNoWindow = $true
        foreach ($arg in $arguments) { $info.ArgumentList.Add($arg) }
        $proc = [Diagnostics.Process]::Start($info)
        if (!$proc.WaitForExit(6500)) { $proc.Kill(); throw "Unbounded CLI in $scenario" }
        $stdout = $proc.StandardOutput.ReadToEnd()
        $stderr = $proc.StandardError.ReadToEnd()
        if ($code) { $message = $stderr; $other = $stdout } else { $message = $stdout; $other = $stderr }
        if ($proc.ExitCode -ne $code -or $other.Length -or !$message.Contains($expected) -or
            ($expected.StartsWith('{') -and $message.TrimEnd() -cne $expected)) {
            throw "$scenario expected $code and '$expected', got $($proc.ExitCode) '$stdout' '$stderr'"
        }
        $proc.Dispose()
    }
    foreach ($arg in '--help','-h') { Test-ViperCLI no-usb 0 'Usage:' @($arg) }
    Test-ViperCLI no-usb 0 'viper-battery ' @('--version')
    Test-ViperCLI no-usb 64 'Usage:' @('--unknown')
    Test-ViperCLI no-usb 64 'Usage:' @('--json','')
    Test-ViperCLI none 2 'Connect'
    Test-ViperCLI denied 1 'access denied'
    Test-ViperCLI busy 1 'busy'
    Test-ViperCLI asleep 1 'Wake the mouse'
    foreach ($case in 'short','corrupt','numbered') { Test-ViperCLI $case 1 'Unexpected' }
    foreach ($case in 'unplug','timeout') { Test-ViperCLI $case 1 'unavailable' }
    foreach ($case in 'wireless','retry','fallback') {
        Test-ViperCLI $case 0 '{"charging":false,"connection":"wireless","percent":39,"rawLevel":100}'
    }
    Test-ViperCLI both 0 '{"charging":true,"connection":"wired","percent":39,"rawLevel":100}'
    Test-ViperCLI partial 0 '{"charging":null,"connection":"wireless","percent":39,"rawLevel":100}'
    Test-ViperCLI wireless 0 'Razer Viper V4 Pro  39%  (100/255)  Not charging  ·  wireless' @()
    Write-Output 'Verified simulated CLI output, discovery bypass, timeout and wired fallback.'
} finally {
    $root = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    $path = (Resolve-Path -LiteralPath $fixture).Path
    if ([IO.Path]::GetRelativePath($root, $path) -match '^viper-[0-9a-f-]{36}$') {
        Remove-Item -LiteralPath $path -Force -Recurse
    }
}
