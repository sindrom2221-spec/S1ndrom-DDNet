$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ControlsCpp = Join-Path $Root "src/game/client/components/controls.cpp"
$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$PlayersCpp = Join-Path $Root "src/game/client/components/players.cpp"
$GameClientCpp = Join-Path $Root "src/game/client/gameclient.cpp"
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

# Draw the FOV and trajectory after foreground map layers so they cannot be
# covered by foreground tiles. Suppress them while menus or chat are open.
$controls = Read-Utf8 $ControlsCpp
$FovCall = $Tab + "RenderS1ndromFov();"
if($controls.Contains($FovCall)) {
    $controls = Replace-Once $controls $FovCall "" "early FOV render call"
    Write-Utf8 $ControlsCpp $controls
}
$controlsHeader = Read-Utf8 $ControlsHeaderPath
if(-not $controlsHeader.Contains("friend class CGameClient;")) {
	if($controlsHeader.Contains("friend class CPlayers;")) {
		$controlsHeader = Replace-Once $controlsHeader ("friend class CPlayers;" + $NL) ("friend class CPlayers;" + $NL + $Tab + "friend class CGameClient;" + $NL) "CGameClient access for late world overlays"
	} else {
    $headerAnchor = "class CControls : public CComponent" + $NL + "{"
	$headerReplacement = $headerAnchor + $NL + $Tab + "friend class CGameClient;"
	$controlsHeader = Replace-Once $controlsHeader $headerAnchor $headerReplacement "CGameClient access for late world overlays"
	}
    Write-Utf8 $ControlsHeaderPath $controlsHeader
}
$players = Read-Utf8 $PlayersCpp
	$playersWithoutEarlyOverlay = [regex]::Replace($players, '(?m)^[ \t]*GameClient\(\)->m_Controls\.RenderS1ndrom(?:Fov|Trajectory)\(\);\r?\n', '')
	if($playersWithoutEarlyOverlay -cne $players) {
		$players = $playersWithoutEarlyOverlay
    Write-Utf8 $PlayersCpp $players
}

$gameClient = Read-Utf8 $GameClientCpp
if(-not $gameClient.Contains("m_Controls.RenderS1ndromFov();")) {
	$renderStart = $gameClient.IndexOf("void CGameClient::OnRender()", [StringComparison]::Ordinal)
	$oldRenderLoop = "for(auto &pComponent : m_vpAll)" + $NL + $Tab + $Tab + "pComponent->OnRender();"
	$renderLoopIndex = if($renderStart -ge 0) { $gameClient.IndexOf($oldRenderLoop, $renderStart, [StringComparison]::Ordinal) } else { -1 }
	if($renderLoopIndex -lt 0) { throw "Could not find CGameClient::OnRender component loop for late HZ overlays." }
	$newRenderLoop = "for(auto &pComponent : m_vpAll)" + $NL +
		$Tab + $Tab + "{" + $NL +
		$Tab + $Tab + $Tab + "pComponent->OnRender();" + $NL +
		$Tab + $Tab + $Tab + "if(pComponent == &m_MapLayersForeground && !m_Menus.IsActive() && !m_Chat.IsActive())" + $NL +
		$Tab + $Tab + $Tab + "{" + $NL +
		$Tab + $Tab + $Tab + $Tab + "m_Controls.RenderS1ndromFov();" + $NL +
		$Tab + $Tab + $Tab + $Tab + "m_Controls.RenderS1ndromTrajectory();" + $NL +
		$Tab + $Tab + $Tab + "}" + $NL +
		$Tab + $Tab + "}"
	$gameClient = $gameClient.Remove($renderLoopIndex, $oldRenderLoop.Length).Insert($renderLoopIndex, $newRenderLoop)
	Write-Utf8 $GameClientCpp $gameClient
}

# Use an explicit direction stored with the +left/+right callbacks. This avoids
# relying on pointer identity to decide which direction a tap should produce.
$controls = Read-Utf8 $ControlsCpp
$stateOld = @'
struct CInputState
{
	CControls *m_pControls;
	int *m_apVariables[NUM_DUMMIES];
	bool m_IsMouseAction;
};
'@
$stateNew = @'
struct CInputState
{
	CControls *m_pControls;
	int *m_apVariables[NUM_DUMMIES];
	bool m_IsMouseAction;
	int m_PixelWalkDirection = 0;
};
'@
if(-not $controls.Contains("int m_PixelWalkDirection = 0;")) {
    $controls = Replace-Once $controls $stateOld $stateNew "CInputState direction field"
}
$controls = Replace-Once $controls "static CInputState s_State = {this, {&m_aInputDirectionLeft[0], &m_aInputDirectionLeft[1]}, false};" "static CInputState s_State = {this, {&m_aInputDirectionLeft[0], &m_aInputDirectionLeft[1]}, false, -1};" "left movement callback"
$controls = Replace-Once $controls "static CInputState s_State = {this, {&m_aInputDirectionRight[0], &m_aInputDirectionRight[1]}, false};" "static CInputState s_State = {this, {&m_aInputDirectionRight[0], &m_aInputDirectionRight[1]}, false, 1};" "right movement callback"
$inputOld = @'
	const int Stroke = pResult->GetInteger(0);
	*pState->m_apVariables[g_Config.m_ClDummy] = Stroke;

	if(Stroke != 0 && pState->m_IsMouseAction && g_Config.m_ClSubTickAiming && pState->m_pControls->GameClient()->m_Binds.m_HandlingNewBind)
'@
$inputNew = @'
	const int Stroke = pResult->GetInteger(0);
	const int Dummy = g_Config.m_ClDummy;
	if(g_Config.m_ClPixelWalk && pState->m_PixelWalkDirection != 0)
	{
		*pState->m_apVariables[Dummy] = 0;
		if(Stroke != 0)
		{
			pState->m_pControls->m_aS1ndromPixelWalkQueuedDirection[Dummy] = pState->m_PixelWalkDirection;
			pState->m_pControls->m_aS1ndromPixelWalkStepPending[Dummy] = true;
		}
		return;
	}
	*pState->m_apVariables[Dummy] = Stroke;

	if(Stroke != 0 && pState->m_IsMouseAction && g_Config.m_ClSubTickAiming && pState->m_pControls->GameClient()->m_Binds.m_HandlingNewBind)
'@
$controls = Replace-Once $controls $inputOld $inputNew "PixelWalk key event handler"
Write-Utf8 $ControlsCpp $controls


# The HZ enhancement below the settings overlay extends this default reaction window
# and checks the first predicted freeze-tile entry before the tee reaches the tile.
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

#include <engine/config.h>
#include <engine/graphics.h>
#include <engine/shared/config.h>

#include <game/client/components/binds.h>
#include <game/client/components/key_binder.h>
#include <game/client/gameclient.h>
#include <game/client/ui.h>
#include <game/localization.h>

void CMenus::RenderSettingsS1ndromBind(CUIRect &MainView, int Index, const char *pLabel, const char *pCommand)
{
	static CButtonContainer s_aBindReaders[32];
	static CButtonContainer s_aBindClear[32];
	static CBindSlot s_aBinds[32] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
	if(Index < 0 || Index >= 32)
		return;

	auto FindCommandBind = [&](const char *pCommandToFind) {
		for(int Modifier = 0; Modifier < KeyModifier::COMBINATION_COUNT; ++Modifier)
		{
			for(int Key = KEY_FIRST; Key < KEY_LAST; ++Key)
			{
				const char *pBoundCommand = GameClient()->m_Binds.Get(Key, Modifier);
				if(pBoundCommand && str_comp(pBoundCommand, pCommandToFind) == 0)
					return CBindSlot(Key, Modifier);
			}
		}
		return EMPTY_BIND_SLOT;
	};

	// Re-read live binds so config reloads and console changes are reflected in the UI.
	// Do not disturb the slot while the key reader is waiting for input.
	if(!GameClient()->m_KeyBinder.HasPendingKeyReader())
		s_aBinds[Index] = FindCommandBind(pCommand);

	CUIRect Row, Label, Control;
	MainView.HSplitTop(29.0f, &Row, &MainView);
	Row.VSplitLeft(190.0f, &Label, &Control);
	Ui()->DoLabel(&Label, Localize(pLabel), 13.0f, TEXTALIGN_ML);
	Control.VMargin(2.0f, &Control);
	const CKeyBinder::CKeyReaderResult Result = GameClient()->m_KeyBinder.DoKeyReader(
		&s_aBindReaders[Index], &s_aBindClear[Index], &Control, s_aBinds[Index], false);
	if(!Result.m_Aborted && Result.m_Bind != s_aBinds[Index])
	{
		// One UI row represents one command binding. Remove every stale copy of
		// this command (including leftovers from older S1ndrom/HZ slot layouts)
		// before applying the new slot. Keep the newly selected slot if present.
		auto ClearCommandBinds = [&](const CBindSlot &Keep) {
			for(int Modifier = 0; Modifier < KeyModifier::COMBINATION_COUNT; ++Modifier)
			{
				for(int Key = KEY_FIRST; Key < KEY_LAST; ++Key)
				{
					const CBindSlot Candidate(Key, Modifier);
					if(Candidate == Keep)
						continue;
					const char *pBoundCommand = GameClient()->m_Binds.Get(Candidate);
					if(pBoundCommand[0] != '\0' && str_comp(pBoundCommand, pCommand) == 0)
						GameClient()->m_Binds.Bind(Key, "", false, Modifier);
				}
			}
		};

		if(Result.m_Bind.m_Key == KEY_UNKNOWN)
		{
			ClearCommandBinds(EMPTY_BIND_SLOT);
			s_aBinds[Index] = EMPTY_BIND_SLOT;
			if(!GameClient()->ConfigManager()->Save())
				GameClient()->Echo("Привязки очищены, но не удалось сохранить конфиг");
			else
				GameClient()->Echo("Привязка удалена");
		}
		else if(Result.m_Bind.m_Key >= KEY_FIRST && Result.m_Bind.m_Key < KEY_LAST &&
			Result.m_Bind.m_ModifierMask >= KeyModifier::NONE &&
			Result.m_Bind.m_ModifierMask < KeyModifier::COMBINATION_COUNT)
		{
			ClearCommandBinds(Result.m_Bind);
			GameClient()->m_Binds.Bind(Result.m_Bind.m_Key, pCommand, false, Result.m_Bind.m_ModifierMask);
			s_aBinds[Index] = Result.m_Bind;

			const char *pActualCommand = GameClient()->m_Binds.Get(Result.m_Bind);
			if(str_comp(pActualCommand, pCommand) != 0)
			{
				GameClient()->Echo("Ошибка: DDNet не сохранил привязку клавиши");
			}
			else if(!GameClient()->ConfigManager()->Save())
			{
				GameClient()->Echo("Привязка работает до закрытия игры, но не удалось сохранить конфиг");
			}
			else
			{
				char aKeyName[64];
				char aMessage[128];
				GameClient()->m_Binds.GetKeyBindName(Result.m_Bind.m_Key, Result.m_Bind.m_ModifierMask, aKeyName, sizeof(aKeyName));
				str_format(aMessage, sizeof(aMessage), "Привязка установлена и сохранена: %s", aKeyName);
				GameClient()->Echo(aMessage);
			}
		}
		else
		{
			GameClient()->Echo("Ошибка: DDNet вернул некорректную клавишу для привязки");
		}
	}
	if(Index == 5 || Index == 11)
		Ui()->DoToolTip(&s_aBindReaders[Index], &MainView, Localize("Hold the assigned key to make Dummy hammer. The game's server still limits actual hit cooldown."));
	else
		Ui()->DoToolTip(&s_aBindReaders[Index], &MainView, Localize("A key can run one command at a time; assigning this key replaces its previous command."));
}

void CMenus::RenderSettingsS1ndrom(CUIRect MainView)
{
	static int s_SelectedTab = 0;
	static CButtonContainer s_aTabs[3];
	CUIRect Row, Label, Control, TabRow, TabButton;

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
		RenderSettingsS1ndromBind(MainView, Index, pLabel, pCommand);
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
	}
}
'@
Write-Utf8 $SettingsCpp $ui

Write-Host "Applied S1ndrom render, movement, Auto Aled and tabbed key-binding fixes."
