# Check only ViperBar-owned executables. This does not create or verify signatures.
param(
    [Parameter(Mandatory)][string]$Payload,
    [Parameter(Mandatory)][string]$Installer,
    [Parameter(Mandatory)][string]$Version
)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^(\d+\.\d+\.\d+)(?:-beta\.(\d+))?$') { throw 'Invalid version' }
$fileVersion = $Matches[1] + '.' + [int]$Matches[2]
$inputs = @{
    'programs' = @{ 'ViperBar.exe' = "$Payload/ViperBar.exe"; 'viper-battery.exe' = "$Payload/viper-battery.exe" }
    'setup' = @{ 'ViperBar-Setup.exe' = $Installer }
}
foreach ($phase in $inputs.Keys) {
    $expected = $inputs[$phase]
    [xml]$config = Get-Content "$PSScriptRoot/../packaging/windows/signpath/$phase.xml" -Raw
    $root = $config.DocumentElement
    $rules = @($root.'zip-file'.ChildNodes)
    if ($root.NamespaceURI -ne 'http://signpath.io/artifact-configuration/v1' -or
        $root.parameters.parameter.name -cne 'version' -or $root.parameters.parameter.required -cne 'true' -or
        (Compare-Object @($expected.Keys) @($rules.path) -CaseSensitive)) {
        throw "Unexpected SignPath inputs for $phase"
    }
    foreach ($rule in $rules) {
        $name = $rule.path
        if ($rule.LocalName -ne 'pe-file' -or $rule.'product-name' -cne 'ViperBar' -or
            $rule.'product-version' -cne '${version}' -or $rule.ChildNodes.Count -ne 1 -or
            $rule.FirstChild.LocalName -ne 'authenticode-sign') {
            throw "Unexpected signing rule for $name"
        }
        $info = (Get-Item -LiteralPath $expected[$name]).VersionInfo
        if ($info.ProductName -cne $rule.'product-name' -or $info.ProductVersion -cne $Version -or
            $info.FileVersion -cne $fileVersion) {
            throw "Incorrect product name or version on $name"
        }
    }
}
Write-Output "Verified signing input names and version metadata for ViperBar $Version."
