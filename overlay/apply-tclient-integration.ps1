$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$NL = [string][char]10
$CRLF = [string][char]13 + $NL

# Some pinned TClient base revisions do not contain the optional native TClient tab.
# Keep the existing standalone S1ndrom page on those revisions instead of partially
# rewriting the settings menu and then failing on a missing source file.
$TClientMenuPath = Join-Path $Root "src/game/client/components/tclient/menus_tclient.cpp"
if(-not (Test-Path $TClientMenuPath)) {
    Write-Host "Pinned base has no native TClient menu source; preserving the standalone S1ndrom page."
    return
}

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace($CRLF, $NL)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace($CRLF, $NL), [Text.UTF8Encoding]::new($false))
}
function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    $Text = $Text.Replace($CRLF, $NL)
    $Old = $Old.Replace($CRLF, $NL)
    $New = $New.Replace($CRLF, $NL)
    $First = $Text.IndexOf($Old, [StringComparison]::Ordinal)
    if($First -lt 0 -or $Text.IndexOf($Old, $First + $Old.Length, [StringComparison]::Ordinal) -ge 0) {
        throw "Expected exactly one occurrence of '$Label'."
    }
    return $Text.Remove($First, $Old.Length).Insert($First, $New)
}

# The patch was authored against upstream DDNet. TClient already has a few
# newer/relocated includes and private declarations, so apply those hunks here.
$ControlsCppPath = Join-Path $Root "src/game/client/components/controls.cpp"
$ControlsCpp = Read-Utf8 $ControlsCppPath
if(-not $ControlsCpp.Contains("#include <game/mapitems.h>")) {
    $ControlsCpp = Replace-Once $ControlsCpp "#include <game/collision.h>" ("#include <game/collision.h>" + $NL + "#include <game/mapitems.h>") "controls mapitems include"
}
if(-not $ControlsCpp.Contains("#include <cmath>")) {
    $ControlsCpp = Replace-Once $ControlsCpp "#include <algorithm>" ("#include <algorithm>" + $NL + "#include <cmath>") "controls cmath include"
}
Write-Utf8 $ControlsCppPath $ControlsCpp

$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$ControlsHeader = Read-Utf8 $ControlsHeaderPath
$Declarations = @'
	void ApplyS1ndromAimingAndAled(int Dummy);
	void ApplyS1ndromMovementAssist(int Dummy);
	int GetS1ndromFirstFreezeTick(int ClientId, const CNetObj_PlayerInput &Input, int Ticks) const;
	int GetS1ndromFreezeTileIndex(int ClientId, vec2 Pos) const;
	bool IsS1ndromFreezeTileBetween(int ClientId, int FreezeTileIndex, vec2 From, vec2 To) const;
	void UpdateS1ndromAledFreezePass(int ClientId, int Dummy);
	void ResetS1ndromAledTracking(int ClientId);
	void RenderS1ndromFov();
	void RenderS1ndromTrajectory();
'@
if(-not $ControlsHeader.Contains("void ApplyS1ndromAimingAndAled(int Dummy);")) {
    $anchor = "static void ConKeyInputNextPrevWeapon(IConsole::IResult *pResult, void *pUserData);"
    $ControlsHeader = Replace-Once $ControlsHeader $anchor ($anchor + $NL + $Declarations.TrimEnd()) "TClient S1ndrom private declarations"
    Write-Utf8 $ControlsHeaderPath $ControlsHeader
}

# One top-level TClient tab only. Profiles, Configs, and S1ndrom become nested
# TClient pages; stock DDNet settings remain untouched.
$MenusHeaderPath = Join-Path $Root "src/game/client/components/menus.h"
$MenusHeader = Read-Utf8 $MenusHeaderPath
$MenusHeader = [regex]::Replace($MenusHeader, '(?m)^[ \t]*SETTINGS_(?:S1NDROM|PROFILES|CONFIGS),[^\r\n]*\r?\n', '')
if(-not $MenusHeader.Contains("void RenderSettingsS1ndrom(CUIRect MainView);")) {
    $anchor = "void RenderSettingsTClientConfigs(CUIRect MainView);"
    $MenusHeader = Replace-Once $MenusHeader $anchor ($anchor + $NL + "	void RenderSettingsS1ndrom(CUIRect MainView);") "S1ndrom nested renderer declaration"
}
Write-Utf8 $MenusHeaderPath $MenusHeader

$MenusSettingsPath = Join-Path $Root "src/game/client/components/menus_settings.cpp"
$MenusSettings = Read-Utf8 $MenusSettingsPath
$MenusSettings = [regex]::Replace($MenusSettings, '(?m)^[ \t]*(?:TCLocalize|Localize)\("(?:S1ndrom|Profiles|Configs)"\),?[ \t]*(?://[^\r\n]*)?\r?\n', '')
$MenusSettings = [regex]::Replace(
    $MenusSettings,
    '(?s)\r?\n[ \t]*else if\(g_Config\.m_UiSettingsPage == SETTINGS_(?:S1NDROM|PROFILES|CONFIGS)\)[ \t]*(?://[^\r\n]*)?\r?\n[ \t]*\{.*?\r?\n[ \t]*\}',
    ''
)
Write-Utf8 $MenusSettingsPath $MenusSettings

$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$Config = Read-Utf8 $ConfigPath
$ConfigMatches = [regex]::Matches($Config, 'MACRO_CONFIG_INT\(UiSettingsPage,\s*ui_settings_page,\s*0,\s*0,\s*\d+,')
if($ConfigMatches.Count -ne 1) { throw "Expected exactly one UiSettingsPage config entry." }
$ConfigPattern = '(MACRO_CONFIG_INT\(UiSettingsPage,\s*ui_settings_page,\s*0,\s*0,)\s*\d+(,)'
$Config = [regex]::Replace($Config, $ConfigPattern, {
    param($Match)
    return $Match.Groups[1].Value + "11" + $Match.Groups[2].Value
}, 1)
Write-Utf8 $ConfigPath $Config

# Add the existing S1ndrom page as one of the native TClient sub-tabs.
$TClientMenuPath = Join-Path $Root "src/game/client/components/tclient/menus_tclient.cpp"
$TClientMenu = Read-Utf8 $TClientMenuPath
$OldEnum = @'
enum
{
	TCLIENT_TAB_SETTINGS = 0,
	TCLIENT_TAB_BINDWHEEL,
	TCLIENT_TAB_WARLIST,
	TCLIENT_TAB_BINDCHAT,
	TCLIENT_TAB_STATUSBAR,
	TCLIENT_TAB_INFO,
	NUMBER_OF_TCLIENT_TABS
};
'@
$NewEnum = @'
enum
{
	TCLIENT_TAB_SETTINGS = 0,
	TCLIENT_TAB_BINDWHEEL,
	TCLIENT_TAB_WARLIST,
	TCLIENT_TAB_BINDCHAT,
	TCLIENT_TAB_STATUSBAR,
	TCLIENT_TAB_PROFILES,
	TCLIENT_TAB_CONFIGS,
	TCLIENT_TAB_S1NDROM,
	TCLIENT_TAB_INFO,
	NUMBER_OF_TCLIENT_TABS
};
'@
if(-not $TClientMenu.Contains("TCLIENT_TAB_S1NDROM")) {
    $TClientMenu = Replace-Once $TClientMenu $OldEnum $NewEnum "TClient nested tab enum"
}
if(-not $TClientMenu.Contains('TCLocalize("S1ndrom")')) {
    $NamesPattern = '(?s)(void CMenus::RenderSettingsTClient\(CUIRect MainView\).*?const char \*apTabNames\[\]\s*=\s*)\{.*?\};'
    $NamesMatches = [regex]::Matches($TClientMenu, $NamesPattern)
    if($NamesMatches.Count -ne 1) { throw "Expected one TClient main page-name array; found $($NamesMatches.Count)." }
    $NewNamesBody = @'
{
		TCLocalize("Settings"),
		TCLocalize("Bind Wheel"),
		TCLocalize("War List"),
		TCLocalize("Chat Binds"),
		TCLocalize("Status Bar"),
		TCLocalize("Profiles"),
		TCLocalize("Configs"),
		TCLocalize("S1ndrom"),
		TCLocalize("Info")};
'@
    $TClientMenu = [regex]::Replace($TClientMenu, $NamesPattern, {
        param($m)
        return $m.Groups[1].Value + $NewNamesBody.TrimStart()
    }, 1)
}
$OldRender = @'
	if(s_CurCustomTab == TCLIENT_TAB_STATUSBAR)
		RenderSettingsTClientStatusBar(MainView);
	if(s_CurCustomTab == TCLIENT_TAB_INFO)
		RenderSettingsTClientInfo(MainView);
'@
$NewRender = @'
	if(s_CurCustomTab == TCLIENT_TAB_STATUSBAR)
		RenderSettingsTClientStatusBar(MainView);
	if(s_CurCustomTab == TCLIENT_TAB_PROFILES)
		RenderSettingsTClientProfiles(MainView);
	if(s_CurCustomTab == TCLIENT_TAB_CONFIGS)
		RenderSettingsTClientConfigs(MainView);
	if(s_CurCustomTab == TCLIENT_TAB_S1NDROM)
		RenderSettingsS1ndrom(MainView);
	if(s_CurCustomTab == TCLIENT_TAB_INFO)
		RenderSettingsTClientInfo(MainView);
'@
if(-not $TClientMenu.Contains("RenderSettingsS1ndrom(MainView);")) {
    $TClientMenu = Replace-Once $TClientMenu $OldRender $NewRender "TClient nested page renderers"
}
Write-Utf8 $TClientMenuPath $TClientMenu

# Fail closed on unexpected patch rejects. These three hunks are intentionally
# repaired above because TClient already carries their newer equivalents.
$ExpectedRejects = @(
    (Join-Path $Root "src/engine/shared/config_variables.h.rej"),
    (Join-Path $Root "src/game/client/components/controls.cpp.rej"),
    (Join-Path $Root "src/game/client/components/controls.h.rej")
)
$ActualRejects = @(Get-ChildItem -Path $Root -Filter "*.rej" -Recurse -File -ErrorAction SilentlyContinue)
foreach($Reject in $ActualRejects) {
    if($ExpectedRejects -notcontains $Reject.FullName) {
        throw "Unexpected rejected patch hunk: $($Reject.FullName)"
    }
}
foreach($Path in $ExpectedRejects) {
    if(Test-Path $Path) { Remove-Item $Path -Force }
}

Write-Host "Integrated S1ndrom, Profiles and Configs under the single native TClient settings tab."
Write-Host "Removed standalone S1ndrom, Profiles, Configs and DDNet Aim top-level entries."
