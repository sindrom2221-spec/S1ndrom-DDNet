$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$Components = Join-Path $Root "src/game/client/components"
$MenusCpp = Join-Path $Components "menus_settings.cpp"
$MenusH = Join-Path $Components "menus.h"
$ConfigH = Join-Path $Root "src/engine/shared/config_variables.h"
$NL = [Environment]::NewLine

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
}

# Add the old DDNet Aim practice panel as a separate settings tab beside S1ndrom.
$menu = Read-Utf8 $MenusCpp
$tabPattern = '(?m)^([ \t]*)(?:Localize\("S1ndrom"\)|"S1ndrom"),?[ \t]*$'
$tabMatches = [regex]::Matches($menu, $tabPattern)
if ($tabMatches.Count -ne 1) {
    throw "Expected exactly one S1ndrom tab label in menus_settings.cpp, found $($tabMatches.Count)."
}
$menu = [regex]::Replace($menu, $tabPattern, {
    param($m)
    $indent = $m.Groups[1].Value
    return $indent + 'Localize("S1ndrom"),' + $NL + $indent + 'Localize("DDNet Aim")'
}, 1)

$routePattern = '(?s)(else\s+if\s*\(\s*g_Config\.m_UiSettingsPage\s*==\s*SETTINGS_S1NDROM\s*\)\s*\{\s*RenderSettingsS1ndrom\s*\(\s*MainView\s*\)\s*;\s*\})'
$routeMatches = [regex]::Matches($menu, $routePattern)
if ($routeMatches.Count -ne 1) {
    throw "Expected exactly one S1ndrom settings route in menus_settings.cpp, found $($routeMatches.Count)."
}
$menu = [regex]::Replace($menu, $routePattern, {
    param($m)
    $block = $m.Groups[1].Value
    $addition = 'else if(g_Config.m_UiSettingsPage == SETTINGS_AIM)' + $NL + '{' + $NL + '    RenderSettingsAim(MainView);' + $NL + '}'
    return $block + $NL + $addition
}, 1)
Write-Utf8 $MenusCpp $menu

# Declare the panel renderer and the new settings page.
$menusH = Read-Utf8 $MenusH
$declPattern = '(?m)^([ \t]*)void RenderSettingsS1ndrom\(CUIRect MainView\);[ \t]*$'
if ([regex]::Matches($menusH, $declPattern).Count -ne 1) {
    throw "Could not find unique RenderSettingsS1ndrom declaration in menus.h."
}
$menusH = [regex]::Replace($menusH, $declPattern, {
    param($m)
    $i = $m.Groups[1].Value
    return $m.Value + $NL + $i + "void RenderSettingsAim(CUIRect MainView);"
}, 1)

$enumPattern = '(?m)^([ \t]*)SETTINGS_S1NDROM,[ \t]*$'
if ([regex]::Matches($menusH, $enumPattern).Count -ne 1) {
    throw "Could not find unique SETTINGS_S1NDROM enum entry in menus.h."
}
$menusH = [regex]::Replace($menusH, $enumPattern, {
    param($m)
    $i = $m.Groups[1].Value
    return $m.Value + $NL + $i + "SETTINGS_AIM,"
}, 1)
Write-Utf8 $MenusH $menusH

# Add the saved settings used by the imported DDNet Aim UI.
$config = Read-Utf8 $ConfigH
if ($config.Contains("ClAimPracticeEnabled")) {
    throw "Aim practice config variables already exist; refusing to add duplicates."
}
$anchor = 'MACRO_CONFIG_INT(ClSubTickAiming,'
if (-not $config.Contains($anchor)) {
    throw "Could not find ClSubTickAiming insertion point in config_variables.h."
}
$aimSettings = @'
 // Legacy DDNet Aim panel (local practice UI only).
MACRO_CONFIG_INT(ClAimPracticeEnabled, cl_aim_practice_enabled, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Enable the local aim-training guide")
MACRO_CONFIG_INT(ClAimPracticeBots, cl_aim_practice_bots, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Limit aim-training targets to practice bots")
MACRO_CONFIG_INT(ClAimPracticeSmooth, cl_aim_practice_smooth, 70, 0, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Aim-training guide smoothness setting")
MACRO_CONFIG_INT(ClAimPracticeFov, cl_aim_practice_fov, 200, 30, 500, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Aim-training guide field-of-view radius")
MACRO_CONFIG_INT(ClAimPracticeTargetPriority, cl_aim_practice_target_priority, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Aim-training guide target priority (0 = nearest, 1 = nearest to cursor)")
MACRO_CONFIG_INT(ClAimPracticeTargetLock, cl_aim_practice_target_lock, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Enable target-lock indicator in local aim training")
MACRO_CONFIG_INT(ClAimPracticeShowFov, cl_aim_practice_show_fov, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show the aim-training field-of-view circle")
MACRO_CONFIG_INT(ClAimPracticeShowTarget, cl_aim_practice_show_target, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show the selected practice target marker")
MACRO_CONFIG_INT(ClAimPracticeCrosshair, cl_aim_practice_crosshair, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show the enhanced practice crosshair")
'@
$aimSettings = $aimSettings.Trim() + $NL
$config = $config.Replace($anchor, $aimSettings + $anchor)

$pagePattern = 'MACRO_CONFIG_INT\(UiSettingsPage,\s*ui_settings_page,\s*0,\s*0,\s*(\d+),'
$pageMatches = [regex]::Matches($config, $pagePattern)
if ($pageMatches.Count -ne 1) {
    throw "Expected one UiSettingsPage config entry, found $($pageMatches.Count)."
}
$currentMax = [int]$pageMatches[0].Groups[1].Value
if ($currentMax -ne 11) {
    throw "Expected S1ndrom UiSettingsPage max 11 before adding DDNet Aim, got $currentMax."
}
$config = [regex]::Replace($config, $pagePattern, {
    param($m)
    return $m.Value.Replace(", 11,", ", 12,")
}, 1)
Write-Utf8 $ConfigH $config

# CMake uses a recursive source glob, so the copied .cpp is included automatically.
$source = Join-Path $env:GITHUB_WORKSPACE "overlay/ddnet-aim/menus_settings_aim.cpp"
if (-not (Test-Path $source)) {
    throw "Imported menus_settings_aim.cpp is missing from overlay."
}
Copy-Item $source (Join-Path $Components "menus_settings_aim.cpp") -Force

Write-Host "Merged DDNet Aim's legacy practice-settings panel into S1ndrom."
Write-Host "Added tab SETTINGS_AIM, renderer declaration, nine saved UI settings and source file."
Write-Host "Note: the imported DDNet Aim panel is visual/configuration-only; it does not implement automated aiming."
