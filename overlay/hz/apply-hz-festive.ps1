$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$NL = [string][char]10

$Config = [IO.File]::ReadAllText($ConfigPath).Replace("`r`n", $NL)
if(-not $Config.Contains("ClHzFestive")) {
	$Anchor = "MACRO_CONFIG_INT(ClHzGrenadeTrajectory,"
	$Idx = $Config.IndexOf($Anchor, [StringComparison]::Ordinal)
	if($Idx -lt 0) {
		throw "Could not find ClHzGrenadeTrajectory anchor in config_variables.h"
	}
	$Line = 'MACRO_CONFIG_INT(ClHzFestive, cl_hz_festive, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Enable festive New Year garlands, snow and animations in the HZ tab")'
	$Config = $Config.Insert($Idx, $Line + $NL)
	[IO.File]::WriteAllText($ConfigPath, $Config, [Text.UTF8Encoding]::new($false))
}

Copy-Item (Join-Path $env:GITHUB_WORKSPACE "overlay/hz/menus_settings_hz_festive.cpp") (Join-Path $Root "src/game/client/components/menus_settings_hz.cpp") -Force
Write-Host "Applied New Year festive HZ theme (cl_hz_festive)."
