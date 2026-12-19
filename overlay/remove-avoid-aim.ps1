$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$NL = [string][char]10
$CRLF = [string][char]13 + $NL
$Tab = [string][char]9

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace($CRLF, $NL)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace($CRLF, $NL), [Text.UTF8Encoding]::new($false))
}
function Remove-RangeBetween([string]$Text, [string]$StartMarker, [string]$EndMarker, [string]$Label) {
    $Start = $Text.IndexOf($StartMarker, [StringComparison]::Ordinal)
    if($Start -lt 0 -or $Text.IndexOf($StartMarker, $Start + $StartMarker.Length, [StringComparison]::Ordinal) -ge 0) {
        throw "Expected exactly one start marker for $Label."
    }
    $End = $Text.IndexOf($EndMarker, $Start + $StartMarker.Length, [StringComparison]::Ordinal)
    if($End -lt 0) {
        throw "Could not locate end marker for $Label."
    }
    $LineStart = $Text.LastIndexOf($NL, $Start) + $NL.Length
    return $Text.Remove($LineStart, $End - $LineStart)
}

# Remove the Avoid Freeze prediction implementation and its call. Keep the
# freeze-tile helpers used independently by Auto Aled.
$ControlsPath = Join-Path $Root "src/game/client/components/controls.cpp"
$Controls = Read-Utf8 $ControlsPath
$Controls = Remove-RangeBetween $Controls "int CControls::GetS1ndromFirstFreezeTick" "void CControls::ApplyS1ndromAimingAndAled" "Avoid Freeze prediction helpers"
$Controls = $Controls.Replace($Tab + $Tab + "ApplyS1ndromMovementAssist(g_Config.m_ClDummy);" + $NL, "")
if($Controls.Contains("ApplyS1ndromMovementAssist(") -or $Controls.Contains("GetS1ndromFirstFreezeTick(")) {
    throw "Avoid Freeze implementation references remain in controls.cpp."
}

# Remove Hook Aim's input-correction block, but retain Auto Aled's separate
# hammer-targeting routine.
$Controls = Remove-RangeBetween $Controls "// Hook aim is an assist" "if(!g_Config.m_ClAutoAled)" "Hook Aim input correction"

# Remove the Hook Aim FOV renderer; keep the independent trajectory renderer.
$Controls = Remove-RangeBetween $Controls "void CControls::RenderS1ndromFov()" "void CControls::RenderS1ndromTrajectory()" "Hook Aim FOV renderer"

# Remove Hook Aim state that was added by the optional assist overlay.
$Controls = [regex]::Replace($Controls, '(?m)^[ \t]*(?:int m_S1ndromHookAimTarget = -1;|vec2 m_S1ndromHookAimOutput = vec2\(0\.0f, 0\.0f\);|vec2 m_S1ndromHookAimManual = vec2\(0\.0f, 0\.0f\);|m_S1ndromHookAimTarget = -1;|m_S1ndromHookAimOutput = vec2\(0\.0f, 0\.0f\);|m_S1ndromHookAimManual = vec2\(0\.0f, 0\.0f\);)\r?\n', '')
Write-Utf8 $ControlsPath $Controls

# Remove the now-unused private declarations and any leftover FOV call sites.
$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$ControlsHeader = Read-Utf8 $ControlsHeaderPath
$ControlsHeader = [regex]::Replace($ControlsHeader, '(?m)^[ \t]*(?:void ApplyS1ndromMovementAssist\(int Dummy\);|int GetS1ndromFirstFreezeTick\(int ClientId, const CNetObj_PlayerInput &Input, int Ticks\) const;|void RenderS1ndromFov\(\);|int m_S1ndromHookAimTarget = -1;|vec2 m_S1ndromHookAimOutput = vec2\(0\.0f, 0\.0f\);|vec2 m_S1ndromHookAimManual = vec2\(0\.0f, 0\.0f\);)\r?\n', '')
Write-Utf8 $ControlsHeaderPath $ControlsHeader

$GameClientPath = Join-Path $Root "src/game/client/gameclient.cpp"
$GameClient = Read-Utf8 $GameClientPath
$GameClient = [regex]::Replace($GameClient, '(?m)^[ \t]*m_Controls\.RenderS1ndromFov\(\);\r?\n', '')
$GameClient = [regex]::Replace($GameClient, '(?m)^[ \t]*const bool ShowAvoid = g_Config\.m_ClAvoidFreeze != 0;\r?\n[ \t]*const bool ShowAim = g_Config\.m_ClHookAim != 0;\r?\n', '')
$ActiveCountPattern = '(?m)^([ \t]*)const int ActiveCount = [^\r\n]*(?:ShowAvoid|ShowAim)[^\r\n]*;'
$ActiveCountMatches = [regex]::Matches($GameClient, $ActiveCountPattern)
if($ActiveCountMatches.Count -ne 1) {
    throw "Expected exactly one active-hotkeys count containing the removed Aim/Avoid entries; found $($ActiveCountMatches.Count)."
}
$GameClient = [regex]::Replace($GameClient, $ActiveCountPattern, ('${1}const int ActiveCount = (int)ShowPixelWalk + (int)ShowAutoAled + (int)ShowAutoHammer;' + $NL))
if(-not $GameClient.Contains("const int ActiveCount = (int)ShowPixelWalk + (int)ShowAutoAled + (int)ShowAutoHammer;")) {
    throw "Active hotkeys count replacement failed."
}
$GameClient = [regex]::Replace($GameClient, '(?m)^[ \t]*DrawActiveRow\(Show(?:Avoid|Aim), "[^"]+"\);\r?\n', '')
Write-Utf8 $GameClientPath $GameClient

# The old 3-tab page is replaced by a compact 2-tab page with no Aim or Avoid
# controls. PixelWalk, trajectory, hotkeys, Auto Aled and Dummy fast hammer stay.
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$Settings = @'
/* S1ndrom client settings. */
#include "menus.h"

#include <base/str.h>

#include <engine/graphics.h>
#include <engine/shared/config.h>

#include <game/client/components/binds.h>
#include <game/client/components/key_binder.h>
#include <game/client/gameclient.h>
#include <game/client/ui.h>
#include <game/localization.h>

void CMenus::RenderSettingsS1ndrom(CUIRect MainView)
{
	static int s_SelectedTab = 0;
	static CButtonContainer s_aTabs[2];
	static CButtonContainer s_aBindReaders[3];
	static CButtonContainer s_aBindClear[3];
	static CBindSlot s_aBinds[3] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
	static bool s_BindsInitialized = false;

	CUIRect Row, Label, Control, TabRow, TabButton;

	if(!s_BindsInitialized)
	{
		const char *apCommands[3] = {
			"toggle cl_pixel_walk",
			"toggle cl_auto_aled",
			"+toggle cl_dummy_hammer 1 0"};
		for(int i = 0; i < 3; ++i)
		{
			bool Found = false;
			for(int Modifier = 0; Modifier < KeyModifier::COMBINATION_COUNT && !Found; ++Modifier)
			{
				for(int Key = KEY_FIRST; Key < KEY_LAST; ++Key)
				{
					const char *pBoundCommand = GameClient()->m_Binds.Get(Key, Modifier);
					if(pBoundCommand && str_comp(pBoundCommand, apCommands[i]) == 0)
					{
						s_aBinds[i] = CBindSlot(Key, Modifier);
						Found = true;
						break;
					}
				}
			}
		}
		s_BindsInitialized = true;
	}

	auto DrawCheckBox = [&](int *pValue, const char *pLabel, const char *pTooltip) {
		MainView.HSplitTop(27.0f, &Row, &MainView);
		if(DoButton_CheckBox(pValue, Localize(pLabel), *pValue, &Row))
			*pValue ^= 1;
		Ui()->DoToolTip(pValue, &Row, Localize(pTooltip));
		MainView.HSplitTop(3.0f, nullptr, &MainView);
	};

	auto DrawSlider = [&](int *pValue, const char *pLabel, int Minimum, int Maximum, const char *pUnit) {
		MainView.HSplitTop(28.0f, &Row, &MainView);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize(pLabel), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(pValue, pValue, &Control, "", Minimum, Maximum,
			&CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, pUnit);
	};

	auto DrawBind = [&](int Index, const char *pLabel, const char *pCommand) {
		MainView.HSplitTop(29.0f, &Row, &MainView);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize(pLabel), 13.0f, TEXTALIGN_ML);
		Control.VMargin(2.0f, &Control);
		const CKeyBinder::CKeyReaderResult Result = GameClient()->m_KeyBinder.DoKeyReader(
			&s_aBindReaders[Index], &s_aBindClear[Index], &Control, s_aBinds[Index], false);
		if(!Result.m_Aborted && Result.m_Bind != s_aBinds[Index])
		{
			if(s_aBinds[Index].m_Key != KEY_UNKNOWN)
				GameClient()->m_Binds.Bind(s_aBinds[Index].m_Key, "", false, s_aBinds[Index].m_ModifierMask);
			if(Result.m_Bind.m_Key != KEY_UNKNOWN)
				GameClient()->m_Binds.Bind(Result.m_Bind.m_Key, pCommand, false, Result.m_Bind.m_ModifierMask);
			s_aBinds[Index] = Result.m_Bind;
		}
	};

	MainView.HSplitTop(32.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("S1ndrom"), 20.0f, TEXTALIGN_ML);
	MainView.HSplitTop(8.0f, nullptr, &MainView);

	MainView.HSplitTop(30.0f, &TabRow, &MainView);
	TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[0], Localize("Movement"), s_SelectedTab == 0, &TabButton, IGraphics::CORNER_L))
		s_SelectedTab = 0;
	if(DoButton_MenuTab(&s_aTabs[1], Localize("Assist"), s_SelectedTab == 1, &TabRow, IGraphics::CORNER_R))
		s_SelectedTab = 1;
	MainView.HSplitTop(12.0f, nullptr, &MainView);

	if(s_SelectedTab == 0)
	{
		DrawCheckBox(&g_Config.m_ClPixelWalk, "PixelWalk", "One key tap queues one short horizontal movement step");
		DrawBind(0, "PixelWalk key", "toggle cl_pixel_walk");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawCheckBox(&g_Config.m_ClS1ndromShowTrajectory, "Show trajectory", "Draw predicted horizontal movement in cyan and falling path in orange");
		DrawSlider(&g_Config.m_ClS1ndromTrajectoryTicks, "Trajectory length", 8, 80, Localize("ticks"));
		DrawCheckBox(&g_Config.m_ClS1ndromHotkeys, "Active hotkeys window", "Show enabled S1ndrom features in a small draggable window; drag its title bar to move it");
	}
	else
	{
		DrawCheckBox(&g_Config.m_ClAutoAled, "Auto Aled", "Tracks a teammate crossing a freeze wall and attempts a hammer hit when the target is in range");
		DrawBind(1, "Auto Aled key", "toggle cl_auto_aled");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawSlider(&g_Config.m_ClS1ndromDummyHammerInterval, "Dummy hammer interval", 1, 25, Localize("ticks"));
		DrawBind(2, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
		Ui()->DoToolTip(&s_aBindReaders[2], &MainView, Localize("Hold the assigned key to make Dummy hammer. The game's server still limits actual hit cooldown."));
	}
}
'@
Write-Utf8 $SettingsPath $Settings

# Remove all obsolete config declarations, including the extra horizon/strength
# options added by the previous overlay steps.
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$Config = Read-Utf8 $ConfigPath
$BeforeConfig = $Config
$Config = [regex]::Replace($Config, '(?m)^[ \t]*MACRO_CONFIG_INT\((?:ClAvoidFreeze|ClHookAim)[A-Za-z0-9_]*,[^\r\n]*\r?\n', '')
if($Config -eq $BeforeConfig) {
    throw "Expected to remove Avoid Freeze and Hook Aim config declarations."
}
Write-Utf8 $ConfigPath $Config

# Fail closed if any removed feature identifiers remain in compiled sources.
$Forbidden = 'ClAvoidFreeze|ClHookAim|cl_avoid_freeze|cl_hook_aim|RenderS1ndromFov|ApplyS1ndromMovementAssist|GetS1ndromFirstFreezeTick|m_S1ndromHookAim'
$Remaining = @(Get-ChildItem -Path (Join-Path $Root "src") -Recurse -File -Include "*.cpp", "*.h" |
    Select-String -Pattern $Forbidden)
if($Remaining.Count -gt 0) {
    $Remaining | ForEach-Object { Write-Host ("REMAINS: {0}:{1}: {2}" -f $_.Path, $_.LineNumber, $_.Line) }
    throw "Avoid Freeze or Hook Aim references remain in compiled source."
}

Write-Host "Removed Avoid Freeze and Hook Aim/FOV from the compiled client."
Write-Host "Kept Auto Aled, PixelWalk, trajectory, active hotkeys, visuals and Dummy hammer."
) {
    throw "Active hotkeys count replacement did not leave a standalone C++ statement."
}
$GameClient = [regex]::Replace($GameClient, '(?m)^[ \t]*DrawActiveRow\(Show(?:Avoid|Aim), "[^"]+"\);\r?\n', '')
Write-Utf8 $GameClientPath $GameClient

# The old 3-tab page is replaced by a compact 2-tab page with no Aim or Avoid
# controls. PixelWalk, trajectory, hotkeys, Auto Aled and Dummy fast hammer stay.
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$Settings = @'
/* S1ndrom client settings. */
#include "menus.h"

#include <base/str.h>

#include <engine/graphics.h>
#include <engine/shared/config.h>

#include <game/client/components/binds.h>
#include <game/client/components/key_binder.h>
#include <game/client/gameclient.h>
#include <game/client/ui.h>
#include <game/localization.h>

void CMenus::RenderSettingsS1ndrom(CUIRect MainView)
{
	static int s_SelectedTab = 0;
	static CButtonContainer s_aTabs[2];
	static CButtonContainer s_aBindReaders[3];
	static CButtonContainer s_aBindClear[3];
	static CBindSlot s_aBinds[3] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
	static bool s_BindsInitialized = false;

	CUIRect Row, Label, Control, TabRow, TabButton;

	if(!s_BindsInitialized)
	{
		const char *apCommands[3] = {
			"toggle cl_pixel_walk",
			"toggle cl_auto_aled",
			"+toggle cl_dummy_hammer 1 0"};
		for(int i = 0; i < 3; ++i)
		{
			bool Found = false;
			for(int Modifier = 0; Modifier < KeyModifier::COMBINATION_COUNT && !Found; ++Modifier)
			{
				for(int Key = KEY_FIRST; Key < KEY_LAST; ++Key)
				{
					const char *pBoundCommand = GameClient()->m_Binds.Get(Key, Modifier);
					if(pBoundCommand && str_comp(pBoundCommand, apCommands[i]) == 0)
					{
						s_aBinds[i] = CBindSlot(Key, Modifier);
						Found = true;
						break;
					}
				}
			}
		}
		s_BindsInitialized = true;
	}

	auto DrawCheckBox = [&](int *pValue, const char *pLabel, const char *pTooltip) {
		MainView.HSplitTop(27.0f, &Row, &MainView);
		if(DoButton_CheckBox(pValue, Localize(pLabel), *pValue, &Row))
			*pValue ^= 1;
		Ui()->DoToolTip(pValue, &Row, Localize(pTooltip));
		MainView.HSplitTop(3.0f, nullptr, &MainView);
	};

	auto DrawSlider = [&](int *pValue, const char *pLabel, int Minimum, int Maximum, const char *pUnit) {
		MainView.HSplitTop(28.0f, &Row, &MainView);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize(pLabel), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(pValue, pValue, &Control, "", Minimum, Maximum,
			&CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, pUnit);
	};

	auto DrawBind = [&](int Index, const char *pLabel, const char *pCommand) {
		MainView.HSplitTop(29.0f, &Row, &MainView);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize(pLabel), 13.0f, TEXTALIGN_ML);
		Control.VMargin(2.0f, &Control);
		const CKeyBinder::CKeyReaderResult Result = GameClient()->m_KeyBinder.DoKeyReader(
			&s_aBindReaders[Index], &s_aBindClear[Index], &Control, s_aBinds[Index], false);
		if(!Result.m_Aborted && Result.m_Bind != s_aBinds[Index])
		{
			if(s_aBinds[Index].m_Key != KEY_UNKNOWN)
				GameClient()->m_Binds.Bind(s_aBinds[Index].m_Key, "", false, s_aBinds[Index].m_ModifierMask);
			if(Result.m_Bind.m_Key != KEY_UNKNOWN)
				GameClient()->m_Binds.Bind(Result.m_Bind.m_Key, pCommand, false, Result.m_Bind.m_ModifierMask);
			s_aBinds[Index] = Result.m_Bind;
		}
	};

	MainView.HSplitTop(32.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("S1ndrom"), 20.0f, TEXTALIGN_ML);
	MainView.HSplitTop(8.0f, nullptr, &MainView);

	MainView.HSplitTop(30.0f, &TabRow, &MainView);
	TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[0], Localize("Movement"), s_SelectedTab == 0, &TabButton, IGraphics::CORNER_L))
		s_SelectedTab = 0;
	if(DoButton_MenuTab(&s_aTabs[1], Localize("Assist"), s_SelectedTab == 1, &TabRow, IGraphics::CORNER_R))
		s_SelectedTab = 1;
	MainView.HSplitTop(12.0f, nullptr, &MainView);

	if(s_SelectedTab == 0)
	{
		DrawCheckBox(&g_Config.m_ClPixelWalk, "PixelWalk", "One key tap queues one short horizontal movement step");
		DrawBind(0, "PixelWalk key", "toggle cl_pixel_walk");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawCheckBox(&g_Config.m_ClS1ndromShowTrajectory, "Show trajectory", "Draw predicted horizontal movement in cyan and falling path in orange");
		DrawSlider(&g_Config.m_ClS1ndromTrajectoryTicks, "Trajectory length", 8, 80, Localize("ticks"));
		DrawCheckBox(&g_Config.m_ClS1ndromHotkeys, "Active hotkeys window", "Show enabled S1ndrom features in a small draggable window; drag its title bar to move it");
	}
	else
	{
		DrawCheckBox(&g_Config.m_ClAutoAled, "Auto Aled", "Tracks a teammate crossing a freeze wall and attempts a hammer hit when the target is in range");
		DrawBind(1, "Auto Aled key", "toggle cl_auto_aled");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawSlider(&g_Config.m_ClS1ndromDummyHammerInterval, "Dummy hammer interval", 1, 25, Localize("ticks"));
		DrawBind(2, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
		Ui()->DoToolTip(&s_aBindReaders[2], &MainView, Localize("Hold the assigned key to make Dummy hammer. The game's server still limits actual hit cooldown."));
	}
}
'@
Write-Utf8 $SettingsPath $Settings

# Remove all obsolete config declarations, including the extra horizon/strength
# options added by the previous overlay steps.
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$Config = Read-Utf8 $ConfigPath
$BeforeConfig = $Config
$Config = [regex]::Replace($Config, '(?m)^[ \t]*MACRO_CONFIG_INT\((?:ClAvoidFreeze|ClHookAim)[A-Za-z0-9_]*,[^\r\n]*\r?\n', '')
if($Config -eq $BeforeConfig) {
    throw "Expected to remove Avoid Freeze and Hook Aim config declarations."
}
Write-Utf8 $ConfigPath $Config

# Fail closed if any removed feature identifiers remain in compiled sources.
$Forbidden = 'ClAvoidFreeze|ClHookAim|cl_avoid_freeze|cl_hook_aim|RenderS1ndromFov|ApplyS1ndromMovementAssist|GetS1ndromFirstFreezeTick|m_S1ndromHookAim'
$Remaining = @(Get-ChildItem -Path (Join-Path $Root "src") -Recurse -File -Include "*.cpp", "*.h" |
    Select-String -Pattern $Forbidden)
if($Remaining.Count -gt 0) {
    $Remaining | ForEach-Object { Write-Host ("REMAINS: {0}:{1}: {2}" -f $_.Path, $_.LineNumber, $_.Line) }
    throw "Avoid Freeze or Hook Aim references remain in compiled source."
}

Write-Host "Removed Avoid Freeze and Hook Aim/FOV from the compiled client."
Write-Host "Kept Auto Aled, PixelWalk, trajectory, active hotkeys, visuals and Dummy hammer."
