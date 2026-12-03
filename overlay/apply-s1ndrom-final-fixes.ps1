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

if(-not $controlsHeader.Contains("friend class CGameClient;")) {
    $controlsHeader = Replace-Once $controlsHeader ($Tab + "friend class CPlayers;") ($Tab + "friend class CPlayers;" + $NL + $Tab + "friend class CGameClient;") "CGameClient access for late world rendering"
    Write-Utf8 $ControlsHeaderPath $controlsHeader
}
$players = Read-Utf8 $PlayersCpp
$playerFovCall = $Tab + "GameClient()->m_Controls.RenderS1ndromFov();"
if($players.Contains($playerFovCall)) {
    $players = Replace-Once $players $playerFovCall "" "remove early player-layer FOV call"
    Write-Utf8 $PlayersCpp $players
}

# Draw the overlays from CPlayers::OnRender, while the world camera projection
# is active and after all Tee sprites have been drawn. GameClient::OnRender runs
# after component rendering and may no longer have a world-space projection.
$controlsHeader = Read-Utf8 $ControlsHeaderPath
$publicAnchor = ([string][char]9) + "void ResetInput(int Dummy);"
$publicMethods = ([string][char]9) + "void RenderS1ndromTrajectory();"
if(-not $controlsHeader.Contains("void RenderS1ndromTrajectory();")) {
    $controlsHeader = Replace-Once $controlsHeader $publicAnchor ($publicAnchor + $NL + $publicMethods) "public S1ndrom render declarations"
    Write-Utf8 $ControlsHeaderPath $controlsHeader
}

$players = Read-Utf8 $PlayersCpp
$playersRenderMarker = @'
	if(RenderLastId != -1 && IsPlayerInfoAvailable(RenderLastId))
	{
		const CGameClient::CClientData *pClientData = &GameClient()->m_aClients[RenderLastId];
		RenderHookCollLine(ScreenRect, &pClientData->m_RenderPrev, &pClientData->m_RenderCur, RenderLastId);
		RenderPlayer(ScreenRect, &pClientData->m_RenderPrev, &pClientData->m_RenderCur, &aRenderInfo[RenderLastId], RenderLastId);
	}
}
'@
$playersRenderReplacement = @'
	if(RenderLastId != -1 && IsPlayerInfoAvailable(RenderLastId))
	{
		const CGameClient::CClientData *pClientData = &GameClient()->m_aClients[RenderLastId];
		RenderHookCollLine(ScreenRect, &pClientData->m_RenderPrev, &pClientData->m_RenderCur, RenderLastId);
		RenderPlayer(ScreenRect, &pClientData->m_RenderPrev, &pClientData->m_RenderCur, &aRenderInfo[RenderLastId], RenderLastId);
	}

	// The S1ndrom overlays are drawn after the complete world component pass below.
}
'@
if(-not $players.Contains("m_Controls.RenderS1ndromTrajectory();")) {
    $players = Replace-Once $players $playersRenderMarker $playersRenderReplacement "world-space S1ndrom overlays after player rendering"
    Write-Utf8 $PlayersCpp $players
}
# PixelWalk key-down direction is already tracked by the pointer-aware TClient input handler.
$controls = Read-Utf8 $ControlsCpp
if(-not $controls.Contains("m_aS1ndromPixelWalkQueuedDirection[Dummy] =")) {
    throw "TClient PixelWalk input interception is missing."
}

# Avoid Freeze should give the stop/reverse path two simulation ticks to react,
# while still waiting for the tee centre to reach the requested half-tile depth.
$controls = Read-Utf8 $ControlsCpp

# Draw the FOV from the live mouse aim vector and use hook reach (not laser reach).
$fovStartMarker = "void CControls::RenderS1ndromFov()"
$fovEndMarker = "void CControls::RenderS1ndromTrajectory()"
$fovStart = $controls.IndexOf($fovStartMarker, [StringComparison]::Ordinal)
$fovEnd = $controls.IndexOf($fovEndMarker, $fovStart, [StringComparison]::Ordinal)
if($fovStart -lt 0 -or $fovEnd -lt $fovStart) {
    throw "Could not locate S1ndrom FOV function for correction."
}
$newFov = @'
void CControls::RenderS1ndromFov()
{
	if(!g_Config.m_ClHookAimShowFov ||
		(Client()->State() != IClient::STATE_ONLINE && Client()->State() != IClient::STATE_DEMOPLAYBACK) ||
		!GameClient()->m_Snap.m_pLocalCharacter || GameClient()->m_Snap.m_SpecInfo.m_Active)
		return;

	const int Dummy = g_Config.m_ClDummy;
	const vec2 Origin = GameClient()->m_LocalCharacterPos;
	vec2 Aim = m_aMousePos[Dummy];
	if(length(Aim) < 0.001f)
		Aim = vec2(1.0f, 0.0f);
	Aim = normalize(Aim);

	const float HalfAngle = std::clamp((float)g_Config.m_ClHookAimFov, 5.0f, 180.0f) * pi / 360.0f;
	const float HookReach = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy])->m_HookLength;
	constexpr int ArcSegments = 48;
	auto DirectionAt = [&](float Angle) {
		const float CosAngle = std::cos(Angle);
		const float SinAngle = std::sin(Angle);
		return vec2(Aim.x * CosAngle - Aim.y * SinAngle, Aim.x * SinAngle + Aim.y * CosAngle);
	};

	IGraphics::CLineItem Lines[ArcSegments + 2];
	Lines[0] = IGraphics::CLineItem(Origin, Origin + DirectionAt(-HalfAngle) * HookReach);
	Lines[1] = IGraphics::CLineItem(Origin, Origin + DirectionAt(HalfAngle) * HookReach);
	for(int i = 0; i < ArcSegments; ++i)
	{
		const float AngleA = -HalfAngle + 2.0f * HalfAngle * i / ArcSegments;
		const float AngleB = -HalfAngle + 2.0f * HalfAngle * (i + 1) / ArcSegments;
		Lines[2 + i] = IGraphics::CLineItem(Origin + DirectionAt(AngleA) * HookReach, Origin + DirectionAt(AngleB) * HookReach);
	}

	Graphics()->LinesBegin();
	Graphics()->SetColor(ColorRGBA(0.05f, 0.95f, 1.0f, 1.0f));
	Graphics()->LinesDraw(Lines, ArcSegments + 2);
	IGraphics::CLineItem CenterLine(Origin, Origin + Aim * HookReach);
	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 0.95f));
	Graphics()->LinesDraw(&CenterLine, 1);
	Graphics()->LinesEnd();
	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
}

'@
$controls = $controls.Remove($fovStart, $fovEnd - $fovStart).Insert($fovStart, $newFov.TrimEnd() + $NL + $NL)
$controls = Replace-Once $controls "if(CurrentHit >= 0 && CurrentHit <= 1)" "if(CurrentHit >= 0 && CurrentHit <= 8)" "Avoid Freeze full prediction reaction window"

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
			"toggle cl_avoid_freeze 0 1",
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
		DrawCheckBox(&g_Config.m_ClAvoidFreeze, "Avoid Freeze", "Predicts entry and stops or reverses before the tee centre reaches 15 px into a 32 px freeze tile");
		DrawBind(3, "Avoid Freeze key", "toggle cl_avoid_freeze 0 1");
		DrawCheckBox(&g_Config.m_ClS1ndromShowTrajectory, "Show trajectory", "Draw predicted horizontal movement in cyan and falling path in orange");
		DrawSlider(&g_Config.m_ClS1ndromTrajectoryTicks, "Trajectory length", 8, 80, Localize("ticks"));
		DrawCheckBox(&g_Config.m_ClS1ndromHotkeys, "Active hotkeys window", "Show enabled S1ndrom features in a small draggable window; drag its title bar to move it");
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

// Enable the FOV by default on startup. The settings checkbox can still disable it for this session.


# Draw overlays after every world component so no map/player layer can cover them.
$gameClient = Read-Utf8 $GameClientCpp
$gameRenderAnchor = @'
	// render all systems
	for(auto &pComponent : m_vpAll)
		pComponent->OnRender();
'@
$gameRenderReplacement = @'
	// render all systems
	for(auto &pComponent : m_vpAll)
		pComponent->OnRender();

	// The world camera mapping is still active here; render S1ndrom overlays last.
	m_Controls.RenderS1ndromFov();
	m_Controls.RenderS1ndromTrajectory();
'@
if(-not $gameClient.Contains("m_Controls.RenderS1ndromTrajectory();")) {
    $gameClient = Replace-Once $gameClient $gameRenderAnchor $gameRenderReplacement "late world-space S1ndrom overlay pass"
}
$hotkeysRenderCode = @'
	// S1ndrom active hotkeys overlay. Only enabled features are listed.
	if(g_Config.m_ClS1ndromHotkeys &&
		(Client()->State() == IClient::STATE_ONLINE || Client()->State() == IClient::STATE_DEMOPLAYBACK) &&
		!m_Menus.IsActive())
	{
		const bool ShowAvoid = g_Config.m_ClAvoidFreeze != 0;
		const bool ShowAim = g_Config.m_ClHookAim != 0;
		const bool ShowPixelWalk = g_Config.m_ClPixelWalk != 0;
		const bool ShowAutoAled = g_Config.m_ClAutoAled != 0;
		const int ActiveCount = (int)ShowAvoid + (int)ShowAim + (int)ShowPixelWalk + (int)ShowAutoAled;
		if(ActiveCount > 0)
		{
			const float ScreenW = Graphics()->ScreenWidth();
			const float ScreenH = Graphics()->ScreenHeight();
			const float Width = 184.0f;
			const float HeaderH = 27.0f;
			const float RowH = 22.0f;
			const float Height = HeaderH + ActiveCount * RowH + 5.0f;
			float X = std::clamp((float)g_Config.m_ClS1ndromHotkeysX, 0.0f, std::max(0.0f, ScreenW - Width));
			float Y = std::clamp((float)g_Config.m_ClS1ndromHotkeysY, 0.0f, std::max(0.0f, ScreenH - Height));
			static bool s_Dragging = false;
			static float s_DragOffsetX = 0.0f;
			static float s_DragOffsetY = 0.0f;
			const float MouseX = Ui()->MouseX();
			const float MouseY = Ui()->MouseY();
			if(Ui()->MouseButtonClicked(0) && MouseX >= X && MouseX <= X + Width && MouseY >= Y && MouseY <= Y + HeaderH)
			{
				s_Dragging = true;
				s_DragOffsetX = MouseX - X;
				s_DragOffsetY = MouseY - Y;
			}
			if(!Ui()->MouseButton(0))
				s_Dragging = false;
			if(s_Dragging)
			{
				X = std::clamp(MouseX - s_DragOffsetX, 0.0f, std::max(0.0f, ScreenW - Width));
				Y = std::clamp(MouseY - s_DragOffsetY, 0.0f, std::max(0.0f, ScreenH - Height));
				g_Config.m_ClS1ndromHotkeysX = (int)X;
				g_Config.m_ClS1ndromHotkeysY = (int)Y;
			}

			Graphics()->MapScreen({0.0f, 0.0f, ScreenW, ScreenH});
			Graphics()->DrawRect(X, Y, Width, Height, ColorRGBA(0.025f, 0.035f, 0.055f, 0.90f), IGraphics::CORNER_ALL, 5.0f);
			Graphics()->DrawRect(X, Y, Width, HeaderH, ColorRGBA(0.04f, 0.38f, 0.48f, 0.98f), IGraphics::CORNER_T, 5.0f);
			TextRender()->TextColor(ColorRGBA(0.92f, 0.98f, 1.0f, 1.0f));
			TextRender()->Text(X + 9.0f, Y + 6.0f, 14.0f, "ACTIVE HOTKEYS");
			float TextY = Y + HeaderH + 4.0f;
			auto DrawActiveRow = [&](bool Active, const char *pLabel) {
				if(!Active)
					return;
				Graphics()->DrawRect(X + 7.0f, TextY + 2.0f, 5.0f, 12.0f, ColorRGBA(0.05f, 0.92f, 0.72f, 1.0f), IGraphics::CORNER_ALL, 2.0f);
				TextRender()->Text(X + 19.0f, TextY, 13.0f, pLabel);
				TextY += RowH;
			};
			DrawActiveRow(ShowAvoid, "Avoid Freeze");
			DrawActiveRow(ShowAim, "Hook Aim");
			DrawActiveRow(ShowPixelWalk, "PixelWalk");
			DrawActiveRow(ShowAutoAled, "Auto Aled");
			TextRender()->TextColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
		}
	}
'@
$hotkeysAnchor = $Tab + "// clear all events/input for this frame"
if(-not $gameClient.Contains("S1ndrom active hotkeys overlay")) {
    $gameClient = Replace-Once $gameClient $hotkeysAnchor ($hotkeysRenderCode.TrimEnd() + $NL + $hotkeysAnchor) "active hotkeys overlay render"
}
Write-Utf8 $GameClientCpp $gameClient

Write-Host "Applied S1ndrom render, movement, Auto Aled and tabbed key-binding fixes."
