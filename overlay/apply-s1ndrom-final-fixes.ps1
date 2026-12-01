$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ControlsCpp = Join-Path $Root "src/game/client/components/controls.cpp"
$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$PlayersCpp = Join-Path $Root "src/game/client/components/players.cpp"
$SettingsCpp = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$NL = [string][char]10
$CRLF = [string][char]13 + $NL
$Tab = [string][char]9

function Read-Utf8([string]$Path) {
    $Text = [IO.File]::ReadAllText($Path)
    return $Text.Replace($CRLF, $NL)
}
function Write-Utf8([string]$Path, [string]$Text) {
    $Text = $Text.Replace($CRLF, $NL)
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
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

# FOV must be drawn after the world and player sprites, not from CControls::OnRender.
$controls = Read-Utf8 $ControlsCpp
$FovCall = $Tab + "RenderS1ndromFov();"
if($controls.Contains($FovCall)) {
    $controls = Replace-Once $controls $FovCall "" "early FOV render call"
    Write-Utf8 $ControlsCpp $controls
}
$controlsHeader = Read-Utf8 $ControlsHeaderPath
if(-not $controlsHeader.Contains("friend class CPlayers;")) {
    $headerAnchor = "class CControls : public CComponent" + $NL + "{"
    $headerReplacement = $headerAnchor + $NL + $Tab + "friend class CPlayers;"
    $controlsHeader = Replace-Once $controlsHeader $headerAnchor $headerReplacement "CControls access for world-layer FOV drawing"
    Write-Utf8 $ControlsHeaderPath $controlsHeader
}
$players = Read-Utf8 $PlayersCpp
if(-not $players.Contains("m_Controls.RenderS1ndromFov();")) {
    $marker = "void CPlayers::CreateNinjaTeeRenderInfo()"
    $markerIndex = $players.IndexOf($marker, [StringComparison]::Ordinal)
    if($markerIndex -lt 0) { throw "Could not find CPlayers::OnRender end marker." }
    $closeBrace = $players.LastIndexOf("}", $markerIndex)
    if($closeBrace -lt 0) { throw "Could not find CPlayers::OnRender closing brace." }
    $players = $players.Insert($closeBrace, $Tab + "GameClient()->m_Controls.RenderS1ndromFov();" + $NL)
    Write-Utf8 $PlayersCpp $players
}

# Use an explicit direction stored with the +left/+right callbacks. This avoids
# relying on pointer identity to decide which direction a tap should produce.
$controls = Read-Utf8 $ControlsCpp
$statePattern = '(?s)struct CInputState\s*\{(?<body>.*?)\};'
$stateMatch = [regex]::Match($controls, $statePattern)
if(-not $stateMatch.Success) { throw "Could not locate CInputState in controls.cpp." }
$stateBody = $stateMatch.Groups["body"].Value.TrimEnd()
if(-not $stateBody.Contains("m_PixelWalkDirection")) {
    $stateBody += $NL + $Tab + "int m_PixelWalkDirection = 0;"
}
$stateNew = "struct CInputState" + $NL + "{" + $NL + $stateBody + $NL + "};"
$controls = $controls.Remove($stateMatch.Index, $stateMatch.Length).Insert($stateMatch.Index, $stateNew)

$leftPattern = 'static CInputState s_State = \{this,\s*\{&m_aInputDirectionLeft\[0\],\s*&m_aInputDirectionLeft\[1\]\}(?:,\s*false)?\};'
$rightPattern = 'static CInputState s_State = \{this,\s*\{&m_aInputDirectionRight\[0\],\s*&m_aInputDirectionRight\[1\]\}(?:,\s*false)?\};'
if([regex]::Matches($controls, $leftPattern).Count -ne 1 -or [regex]::Matches($controls, $rightPattern).Count -ne 1) {
    throw "Could not uniquely locate PixelWalk left/right key callbacks."
}
$controls = [regex]::Replace($controls, $leftPattern, 'static CInputState s_State = {this, {&m_aInputDirectionLeft[0], &m_aInputDirectionLeft[1]}, -1};', 1)
$controls = [regex]::Replace($controls, $rightPattern, 'static CInputState s_State = {this, {&m_aInputDirectionRight[0], &m_aInputDirectionRight[1]}, 1};', 1)

$inputOld = @'
	int *pVariable = pState->m_apVariables[Dummy];
	CControls *pControls = pState->m_pControls;
	if(g_Config.m_ClPixelWalk &&
		(pVariable == &pControls->m_aInputDirectionLeft[Dummy] || pVariable == &pControls->m_aInputDirectionRight[Dummy]))
	{
		if(Stroke != 0)
		{
			pControls->m_aS1ndromPixelWalkQueuedDirection[Dummy] =
				pVariable == &pControls->m_aInputDirectionLeft[Dummy] ? -1 : 1;
			pControls->m_aS1ndromPixelWalkStepPending[Dummy] = true;
		}
		*pVariable = 0;
		return;
	}
	*pVariable = Stroke;
'@
$inputNew = @'
	int *pVariable = pState->m_apVariables[Dummy];
	if(g_Config.m_ClPixelWalk && pState->m_PixelWalkDirection != 0)
	{
		*pVariable = 0;
		if(Stroke != 0)
		{
			pState->m_pControls->m_aS1ndromPixelWalkQueuedDirection[Dummy] = pState->m_PixelWalkDirection;
			pState->m_pControls->m_aS1ndromPixelWalkStepPending[Dummy] = true;
		}
		return;
	}
	*pVariable = Stroke;
'@
$controls = Replace-Once $controls $inputOld $inputNew "PixelWalk direction handling"
Write-Utf8 $ControlsCpp $controls


# Avoid Freeze should give the stop/reverse path two simulation ticks to react,
# while still waiting for the tee centre to reach the requested half-tile depth.
$controls = Read-Utf8 $ControlsCpp
$controls = Replace-Once $controls "if(CurrentHit >= 0 && CurrentHit <= 1)" "if(CurrentHit >= 0 && CurrentHit <= 2)" "Avoid Freeze reaction window"

# Let a continuous wall of neighbouring freeze cells count as one passage.
$tileOld = @'
			else if(FreezeTileIndex != m_aS1ndromAledFreezeTileIndex[ClientId])
			{
				m_aS1ndromAledMultipleFreezeTiles[ClientId] = true;
			}
'@
$tileNew = @'
			else if(FreezeTileIndex != m_aS1ndromAledFreezeTileIndex[ClientId])
			{
				// Adjacent cells are one continuous freeze wall; remember the last cell
				// crossed so the final hammer line can still pass through that wall.
				m_aS1ndromAledFreezeTileIndex[ClientId] = FreezeTileIndex;
			}
'@
if($controls.Contains("m_aS1ndromAledMultipleFreezeTiles[ClientId] = true;")) {
    $controls = Replace-Once $controls $tileOld $tileNew "adjacent freeze wall tracking"
}

# Auto Aled can select the hammer itself instead of refusing when another weapon is selected.
$weaponGateOld = @'
	if(GameClient()->m_Snap.m_pLocalCharacter->m_Weapon != WEAPON_HAMMER || GameClient()->m_aClients[LocalId].m_HammerHitDisabled)
	{
		m_S1ndromAledTarget = -1;
		m_S1ndromAledNextAttemptTick = 0;
		return;
	}
'@
$weaponGateNew = @'
	if(GameClient()->m_aClients[LocalId].m_HammerHitDisabled)
	{
		m_S1ndromAledTarget = -1;
		m_S1ndromAledNextAttemptTick = 0;
		return;
	}
'@
$controls = Replace-Once $controls $weaponGateOld $weaponGateNew "Auto Aled hammer availability gate"
$bestTargetOld = @'
	if(BestTarget < 0)
	{
		m_S1ndromAledTarget = -1;
		m_S1ndromAledNextAttemptTick = 0;
		return;
	}

	const vec2 TargetPos = GameClient()->m_aClients[BestTarget].m_Predicted.m_Pos;
'@
$bestTargetNew = @'
	if(BestTarget < 0)
	{
		m_S1ndromAledTarget = -1;
		m_S1ndromAledNextAttemptTick = 0;
		return;
	}

	if(GameClient()->m_Snap.m_pLocalCharacter->m_Weapon != WEAPON_HAMMER)
	{
		Input.m_WantedWeapon = WEAPON_HAMMER + 1;
		m_S1ndromAledTarget = BestTarget;
		m_S1ndromAledNextAttemptTick = 0;
		return;
	}

	const vec2 TargetPos = GameClient()->m_aClients[BestTarget].m_Predicted.m_Pos;
'@
$controls = Replace-Once $controls $bestTargetOld $bestTargetNew "Auto Aled automatic hammer selection"
Write-Utf8 $ControlsCpp $controls

# Tabbed S1ndrom UI with the native DDNet key-capture widget for every bind.
$ui = @'
/* S1ndrom client settings. */
#include "menus.h"

#include <base/color.h>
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
	static CButtonContainer s_aTabs[3];
	static CButtonContainer s_aBindReaders[6];
	static CButtonContainer s_aBindClear[6];
	static CBindSlot s_aBinds[6] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
	static bool s_BindsInitialized = false;

	CUIRect Row, Label, Control, TabRow, TabButton;

	if(!s_BindsInitialized)
	{
		const char *apCommands[6] = {
			"toggle cl_hook_aim",
			"toggle cl_hook_aim_show_fov",
			"toggle cl_pixel_walk",
			"toggle cl_avoid_freeze",
			"toggle cl_auto_aled",
			"+toggle cl_dummy_hammer 1 0"};
		for(int i = 0; i < 6; ++i)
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
	TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[0], Localize("Aim"), s_SelectedTab == 0, &TabButton, IGraphics::CORNER_L))
		s_SelectedTab = 0;
	TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[1], Localize("Movement"), s_SelectedTab == 1, &TabButton, IGraphics::CORNER_NONE))
		s_SelectedTab = 1;
	if(DoButton_MenuTab(&s_aTabs[2], Localize("Assist"), s_SelectedTab == 2, &TabRow, IGraphics::CORNER_R))
		s_SelectedTab = 2;
	MainView.HSplitTop(12.0f, nullptr, &MainView);

	if(s_SelectedTab == 0)
	{
		DrawCheckBox(&g_Config.m_ClHookAim, "Enable Hook Aim", "Adjusts hook aim toward an eligible teammate while the hook key is held");
		DrawCheckBox(&g_Config.m_ClHookAimShowFov, "Show FOV sector", "Draw the FOV sector over the game world");
		DrawSlider(&g_Config.m_ClHookAimFov, "FOV angle", 5, 180, "°");
		DrawBind(0, "Hook Aim key", "toggle cl_hook_aim");
		DrawBind(1, "Show FOV key", "toggle cl_hook_aim_show_fov");
	}
	else if(s_SelectedTab == 1)
	{
		DrawCheckBox(&g_Config.m_ClPixelWalk, "PixelWalk", "One key tap queues one short horizontal movement step");
		DrawBind(2, "PixelWalk key", "toggle cl_pixel_walk");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawCheckBox(&g_Config.m_ClAvoidFreeze, "Avoid Freeze", "Predicts freeze-tile entry and stops or reverses before the tee is halfway into it");
		DrawBind(3, "Avoid Freeze key", "toggle cl_avoid_freeze");
	}
	else
	{
		DrawCheckBox(&g_Config.m_ClAutoAled, "Auto Aled", "Tracks a teammate crossing a freeze wall and attempts a hammer hit when the target is in range");
		DrawBind(4, "Auto Aled key", "toggle cl_auto_aled");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawSlider(&g_Config.m_ClS1ndromDummyHammerInterval, "Dummy hammer interval", 1, 25, Localize("ticks"));
		DrawBind(5, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
		Ui()->DoToolTip(&s_aBindReaders[5], &MainView, Localize("Hold the assigned key to make Dummy hammer. The game's server still limits actual hit cooldown."));
	}
}
'@
Write-Utf8 $SettingsCpp $ui

Write-Host "Applied S1ndrom render, movement, Auto Aled and tabbed key-binding fixes."
