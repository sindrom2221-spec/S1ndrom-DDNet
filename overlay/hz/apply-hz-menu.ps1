$ErrorActionPreference = "Stop"
$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$NL = [Environment]::NewLine
function Read-Utf8([string]$Path) { [IO.File]::ReadAllText($Path) }
function Write-Utf8([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false)) }

$MenusCpp = Join-Path $Root "src/game/client/components/menus_settings.cpp"
$menu = Read-Utf8 $MenusCpp
$label = 'Localize("DDNet Aim"),'
if(([regex]::Matches($menu, [regex]::Escape($label))).Count -ne 1) { throw "Expected one DDNet Aim tab label." }
$menu = $menu.Replace($label, $label + $NL + "`t`t`t`tLocalize(`"HZ`"),")
$fallback = 'else if(g_Config.m_UiSettingsPage == SETTINGS_AIM)' + $NL + '{' + $NL + '    RenderSettingsAim(MainView);' + $NL + '}' + $NL
if(([regex]::Matches($menu, [regex]::Escape($fallback))).Count -ne 1) { throw "Expected DDNet Aim settings route." }
$menu = $menu.Replace($fallback, $fallback + 'else if(g_Config.m_UiSettingsPage == SETTINGS_HZ)' + $NL + '{' + $NL + '    RenderSettingsHZ(MainView);' + $NL + '}' + $NL)
Write-Utf8 $MenusCpp $menu

$MenusH = Join-Path $Root "src/game/client/components/menus.h"
$header = Read-Utf8 $MenusH
$decl = 'void RenderSettingsAim(CUIRect MainView);'
$enum = 'SETTINGS_AIM,'
if(([regex]::Matches($header, [regex]::Escape($decl))).Count -ne 1 -or ([regex]::Matches($header, '(?m)^\s*SETTINGS_AIM,\s*$')).Count -ne 1) { throw "Expected unique DDNet Aim renderer and enum entries." }
$header = $header.Replace($decl, $decl + $NL + "`tvoid RenderSettingsHZ(CUIRect MainView);")
$header = [regex]::Replace($header, '(?m)^(\s*)SETTINGS_AIM,\s*$', ('$1SETTINGS_AIM,' + $NL + '$1SETTINGS_HZ,'), 1)
$hzDecl = 'void RenderSettingsHZ(CUIRect MainView);'
$bindDecl = 'void RenderSettingsS1ndromBind(CUIRect &MainView, int Index, const char *pLabel, const char *pCommand);'
if(([regex]::Matches($header, [regex]::Escape($hzDecl))).Count -ne 1 -or $header.Contains($bindDecl)) { throw "Expected one HZ renderer declaration and no shared bind helper declaration." }
$header = $header.Replace($hzDecl, $hzDecl + $NL + "    " + $bindDecl)
Write-Utf8 $MenusH $header

$ConfigH = Join-Path $Root "src/engine/shared/config_variables.h"
$config = Read-Utf8 $ConfigH
$pattern = 'MACRO_CONFIG_INT\(UiSettingsPage,\s*ui_settings_page,\s*0,\s*0,\s*(\d+),'
if(([regex]::Matches($config, $pattern)).Count -ne 1 -or [int]([regex]::Match($config, $pattern).Groups[1].Value) -ne 12) { throw "Expected UiSettingsPage maximum 12 before HZ." }
$config = [regex]::Replace($config, $pattern, { param($m) $m.Value.Replace(', 12,', ', 13,') }, 1)
Write-Utf8 $ConfigH $config

$Components = Join-Path $Root "src/game/client/components"
Copy-Item (Join-Path $env:GITHUB_WORKSPACE "overlay/hz/menus_settings_hz.cpp") (Join-Path $Components "menus_settings_hz.cpp") -Force
$CMakePath = Join-Path $Root "CMakeLists.txt"
$cmake = Read-Utf8 $CMakePath
$anchor = "    components/menus_settings.cpp"
if(([regex]::Matches($cmake, [regex]::Escape($anchor))).Count -ne 1 -or $cmake.Contains("components/menus_settings_hz.cpp")) { throw "Expected one settings source anchor and no existing HZ source." }
$cmake = $cmake.Replace($anchor, $anchor + $NL + "    components/menus_settings_hz.cpp")
Write-Utf8 $CMakePath $cmake
Write-Host "Added HZ settings page and seven MRX-style tabs; all controls reference existing client config."
