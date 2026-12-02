$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$Path = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"

if(-not (Test-Path $Path)) {
    throw "The generated S1ndrom settings source was not found."
}

$Source = [IO.File]::ReadAllText($Path)
$Pattern = '(?m)^[ \t]*Ui\(\)->DoToolTip\([^;\r\n]*\);[ \t]*(?:\r?\n|$)'
$Count = [regex]::Matches($Source, $Pattern).Count
if($Count -eq 0) {
    throw "Expected to find the tooltip calls added by the S1ndrom overlay."
}

$Updated = [regex]::Replace($Source, $Pattern, "")
[IO.File]::WriteAllText($Path, $Updated, [Text.UTF8Encoding]::new($false))
Write-Host "Removed $Count tooltip calls that are not available in the pinned TClient UI API."
