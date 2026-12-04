$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
}
function Set-Default([string]$Text, [string]$Name, [string]$Value) {
    $Pattern = "(?m)^(MACRO_CONFIG_INT\($Name,\s*[^,]+,\s*)\d+(\s*,)"
    $Regex = [regex]::new($Pattern)
    $Matches = $Regex.Matches($Text)
    if($Matches.Count -ne 1) {
        throw "Expected one default declaration for $Name; found $($Matches.Count)."
    }
    return $Regex.Replace($Text, ('${1}' + $Value + '${2}'), 1)
}

# Enable smooth interpolation for remote-player corrections and tune built-in
# camera zoom/spectator transitions. Dynamic camera itself remains opt-in.
$config = Read-Utf8 $ConfigPath
$config = Set-Default $config "ClAntiPingSmooth" "1"
$config = Set-Default $config "ClDyncamSmoothness" "35"
$config = Set-Default $config "ClSmoothSpectatingTime" "450"
$config = Set-Default $config "ClSmoothZoomTime" "350"
Write-Utf8 $ConfigPath $config

Write-Host "Enabled smooth remote-player correction, smoother camera zoom/spectator transitions and render-time cosmetic animation."
Write-Host "Dynamic camera remains disabled unless the user enables it."
