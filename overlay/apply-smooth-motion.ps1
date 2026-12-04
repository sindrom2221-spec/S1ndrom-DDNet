$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$PlayersCpp = Join-Path $Root "src/game/client/components/players.cpp"

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
}
function Set-Default([string]$Text, [string]$Name, [string]$Value) {
    $Pattern = "(?m)^(MACRO_CONFIG_INT\($Name,\s*[^,]+,\s*)\d+(\s*,)"
    $Matches = [regex]::Matches($Text, $Pattern)
    if($Matches.Count -ne 1) {
        throw "Expected one default declaration for $Name; found $($Matches.Count)."
    }
    return [regex]::Replace($Text, $Pattern, ('$1' + $Value + '$2'), 1)
}

# Enable smooth interpolation for remote-player corrections and tune built-in
# camera zoom/spectator transitions. Dynamic camera itself remains opt-in.
$config = Read-Utf8 $ConfigPath
$config = Set-Default $config "ClAntiPingSmooth" "1"
$config = Set-Default $config "ClDyncamSmoothness" "35"
$config = Set-Default $config "ClSmoothSpectatingTime" "450"
$config = Set-Default $config "ClSmoothZoomTime" "350"
Write-Utf8 $ConfigPath $config

# Drive cosmetic pulse/aura animation from the render clock rather than the
# 50 Hz game tick so it does not visibly step between frames.
$players = Read-Utf8 $PlayersCpp
$oldTick = "const float Tick = (float)Client()->GameTick(g_Config.m_ClDummy);"
$newTick = "const float Tick = Client()->LocalTime() * 50.0f;"
if($players.Contains($oldTick)) {
    $players = $players.Replace($oldTick, $newTick)
    Write-Utf8 $PlayersCpp $players
} elseif(-not $players.Contains($newTick)) {
    throw "Could not find the S1ndrom visual animation clock."
}

Write-Host "Enabled smooth remote-player correction, smoother camera zoom/spectator transitions, and render-time cosmetic animation."
Write-Host "Dynamic camera remains disabled unless the user enables it."
