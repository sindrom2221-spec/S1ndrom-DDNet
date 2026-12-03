$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$ControlsCpp = Join-Path $Root "src/game/client/components/controls.cpp"
$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$GameClientCpp = Join-Path $Root "src/game/client/gameclient.cpp"
$SettingsCpp = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$NL = [Environment]::NewLine

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
}
function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    $First = $Text.IndexOf($Old, [StringComparison]::Ordinal)
    if($First -lt 0 -or $Text.IndexOf($Old, $First + $Old.Length, [StringComparison]::Ordinal) -ge 0) {
        throw "Expected exactly one occurrence of '$Label'."
    }
    return $Text.Remove($First, $Old.Length).Insert($First, $New)
}

# New hammer interval: 1 means request a dummy hammer input every game tick.
$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_INT(ClPixelWalk, cl_pixel_walk, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Only apply horizontal movement every other game tick for fine control")'
if(-not $config.Contains("ClS1ndromDummyHammerInterval")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + 'MACRO_CONFIG_INT(ClS1ndromDummyHammerInterval, cl_s1ndrom_dummy_hammer_interval, 1, 1, 25, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Game ticks between automatic dummy hammer inputs; 1 is fastest")') "PixelWalk config anchor"
    Write-Utf8 $ConfigPath $config
}

if(-not $config.Contains("ClS1ndromShowTrajectory")) {
    $trajectoryAnchor = 'MACRO_CONFIG_INT(ClS1ndromDummyHammerInterval, cl_s1ndrom_dummy_hammer_interval, 1, 1, 25, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Game ticks between automatic dummy hammer inputs; 1 is fastest")'
    $trajectorySettings = @'
MACRO_CONFIG_INT(ClS1ndromShowTrajectory, cl_s1ndrom_show_trajectory, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show local movement and fall trajectory")
MACRO_CONFIG_INT(ClS1ndromTrajectoryTicks, cl_s1ndrom_trajectory_ticks, 36, 8, 80, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Number of local movement prediction ticks to draw")
'@
    $config = Replace-Once $config $trajectoryAnchor ($trajectoryAnchor + $NL + $trajectorySettings.TrimEnd()) "trajectory config anchor"
    Write-Utf8 $ConfigPath $config
}

# PixelWalk now emits a one-tick movement pulse for each key-down event.
$controlsHeaderText = Read-Utf8 $ControlsHeaderPath
$pixelHeaderAnchor = ([string][char]9 + "bool m_aS1ndromPixelWalkSuppress[NUM_DUMMIES]{};")
$pixelHeaderAddition = @'
	int m_aS1ndromPixelWalkPulseTick[NUM_DUMMIES]{-1, -1};
	int m_aS1ndromPixelWalkPulseDirection[NUM_DUMMIES]{};
	int m_aS1ndromPixelWalkQueuedDirection[NUM_DUMMIES]{};
	bool m_aS1ndromPixelWalkStepPending[NUM_DUMMIES]{};
'@
if(-not $controlsHeaderText.Contains("m_aS1ndromPixelWalkPulseTick")) {
    $controlsHeaderText = Replace-Once $controlsHeaderText $pixelHeaderAnchor ($pixelHeaderAnchor + $NL + $pixelHeaderAddition.TrimEnd()) "PixelWalk header state"
    Write-Utf8 $ControlsHeaderPath $controlsHeaderText
}

$controls = Read-Utf8 $ControlsCpp
# GitHub Windows runners can check out C++ files with CRLF while here-strings use LF.
# Normalize before applying the multi-line Avoid Freeze transformation blocks.
$controls = $controls.Replace("`r`n", "`n")

# Clear step state on reset.
$resetAnchor = "m_aS1ndromPixelWalkLastTick[Dummy] = -1;"
$resetAddition = @'
	m_aS1ndromPixelWalkPulseTick[Dummy] = -1;
	m_aS1ndromPixelWalkPulseDirection[Dummy] = 0;
	m_aS1ndromPixelWalkQueuedDirection[Dummy] = 0;
	m_aS1ndromPixelWalkStepPending[Dummy] = false;
'@
if(-not $controls.Contains("m_aS1ndromPixelWalkStepPending[Dummy] = false;")) {
    $controls = Replace-Once $controls $resetAnchor ($resetAnchor + $NL + $resetAddition.TrimEnd()) "PixelWalk ResetInput state"
}

# Intercept only left/right key events while PixelWalk is enabled; one key-down queues one step.
$inputAnchor = @'
	const int Stroke = pResult->GetInteger(0);
	*pState->m_apVariables[g_Config.m_ClDummy] = Stroke;

	if(Stroke != 0 && pState->m_IsMouseAction && g_Config.m_ClSubTickAiming && pState->m_pControls->GameClient()->m_Binds.m_HandlingNewBind)
'@
$inputReplacement = @'
	const int Stroke = pResult->GetInteger(0);
	const int Dummy = g_Config.m_ClDummy;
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

	if(Stroke != 0 && pState->m_IsMouseAction && g_Config.m_ClSubTickAiming && pState->m_pControls->GameClient()->m_Binds.m_HandlingNewBind)
'@
if(-not $controls.Contains("m_aS1ndromPixelWalkQueuedDirection[Dummy] =")) {
    $controls = Replace-Once $controls $inputAnchor $inputReplacement "ConKeyInputState movement interception"
}

# Replace ordinary held-direction assignment with ordinary movement or one-tick pulses.
$directionStart = "if(m_aInputDirectionLeft[g_Config.m_ClDummy] && !m_aInputDirectionRight[g_Config.m_ClDummy])"
$directionEnd = "m_aInputData[g_Config.m_ClDummy].m_Direction = 1;"
# The same left/right test also appears in the movement-assist implementation.
# Restrict this edit to SnapInput so the earlier helper is never modified.
$snapInputStart = $controls.IndexOf("int CControls::SnapInput(", [StringComparison]::Ordinal)
if($snapInputStart -lt 0) {
    throw "Could not find the SnapInput function."
}
$snapInputEnd = $controls.IndexOf("void CControls::OnRender()", $snapInputStart, [StringComparison]::Ordinal)
if($snapInputEnd -lt $snapInputStart) {
    throw "Could not find the end of SnapInput."
}
$firstDirection = $controls.IndexOf($directionStart, $snapInputStart, [StringComparison]::Ordinal)
$lastDirection = $controls.IndexOf($directionEnd, $firstDirection, [StringComparison]::Ordinal)
if($firstDirection -lt 0 -or $firstDirection -ge $snapInputEnd -or $lastDirection -lt $firstDirection -or $lastDirection -ge $snapInputEnd) {
    throw "Could not find the left/right direction statements inside SnapInput."
}
if($controls.IndexOf($directionStart, $firstDirection + $directionStart.Length, [StringComparison]::Ordinal) -lt $snapInputEnd) {
    throw "Found more than one left/right direction block inside SnapInput."
}
$directionLogic = @'
		const int Dummy = g_Config.m_ClDummy;
		m_aInputData[Dummy].m_Direction = 0;
		if(!g_Config.m_ClPixelWalk)
		{
			if(m_aInputDirectionLeft[Dummy] && !m_aInputDirectionRight[Dummy])
				m_aInputData[Dummy].m_Direction = -1;
			if(!m_aInputDirectionLeft[Dummy] && m_aInputDirectionRight[Dummy])
				m_aInputData[Dummy].m_Direction = 1;
			m_aS1ndromPixelWalkPulseTick[Dummy] = -1;
			m_aS1ndromPixelWalkPulseDirection[Dummy] = 0;
			m_aS1ndromPixelWalkStepPending[Dummy] = false;
		}
		else
		{
			const int CurrentTick = Client()->GameTick(Dummy);
			if(m_aS1ndromPixelWalkPulseTick[Dummy] != CurrentTick)
			{
				m_aS1ndromPixelWalkPulseTick[Dummy] = -1;
				m_aS1ndromPixelWalkPulseDirection[Dummy] = 0;
				if(m_aS1ndromPixelWalkStepPending[Dummy])
				{
					m_aS1ndromPixelWalkPulseTick[Dummy] = CurrentTick;
					m_aS1ndromPixelWalkPulseDirection[Dummy] = m_aS1ndromPixelWalkQueuedDirection[Dummy];
					m_aS1ndromPixelWalkStepPending[Dummy] = false;
				}
			}
			if(m_aS1ndromPixelWalkPulseTick[Dummy] == CurrentTick)
				m_aInputData[Dummy].m_Direction = m_aS1ndromPixelWalkPulseDirection[Dummy];
		}
'@
$endAfter = $lastDirection + $directionEnd.Length
$controls = $controls.Remove($firstDirection, $endAfter - $firstDirection).Insert($firstDirection, $directionLogic.TrimEnd())


# Avoid Freeze: predict the moment the center of the Tee has penetrated about half a tile.
$sampleCondition = "if(GetS1ndromFreezeTileIndex(ClientId, SamplePos) >= 0)"
$sampleStart = $controls.IndexOf($sampleCondition, [StringComparison]::Ordinal)
$sampleReturn = $controls.IndexOf("return Tick;", $sampleStart, [StringComparison]::Ordinal)
if($sampleStart -lt 0 -or $sampleReturn -lt 0) {
    throw "Could not find the current freeze-tile sample check."
}
if($controls.IndexOf($sampleCondition, $sampleStart + $sampleCondition.Length, [StringComparison]::Ordinal) -ge 0) {
    throw "Found more than one freeze-tile sample check."
}
$sampleLogic = @'
			const int FreezeTileIndex = GetS1ndromFreezeTileIndex(ClientId, SamplePos);
			if(FreezeTileIndex >= 0)
			{
				const int MapWidth = Collision()->GetWidth();
				if(MapWidth > 0)
				{
					const int TileX = FreezeTileIndex % MapWidth;
					const int TileY = FreezeTileIndex / MapWidth;
					const float LocalX = SamplePos.x - TileX * 32.0f;
					const float LocalY = SamplePos.y - TileY * 32.0f;
					const vec2 Movement = SimulatedCore.m_Pos - PreviousPos;
					const float Penetration = std::abs(Movement.x) >= std::abs(Movement.y) ?
						(Movement.x >= 0.0f ? LocalX : 32.0f - LocalX) :
						(Movement.y >= 0.0f ? LocalY : 32.0f - LocalY);
					if(Penetration >= 15.0f)
						return Tick;
				}
			}
'@

$sampleEnd = $sampleReturn + "return Tick;".Length
$controls = $controls.Remove($sampleStart, $sampleEnd - $sampleStart).Insert($sampleStart, $sampleLogic.TrimEnd())

# Avoid Freeze must also activate while falling with neutral horizontal input.
$controls = Replace-Once $controls "g_Config.m_ClAvoidFreeze && HasLocalCharacter && Input.m_Direction != 0 &&" "g_Config.m_ClAvoidFreeze && HasLocalCharacter &&" "Avoid Freeze neutral-input prediction"
# Continue correcting a shallow freeze-tile entry; stopping at the first pixel inside
# the tile prevents the requested sub-half-tile penetration allowance.
$controls = Replace-Once $controls "GetS1ndromFreezeTileIndex(LocalId, GameClient()->m_PredictedChar.m_Pos) < 0)" "true)" "Avoid Freeze shallow-entry continuation"

$avoidChoiceOld = @'
			const int OriginalDirection = Input.m_Direction;
			CNetObj_PlayerInput StopInput = Input;
			StopInput.m_Direction = 0;
			const int StopHit = GetS1ndromFirstFreezeTick(LocalId, StopInput, PredictionTicks);
			if(StopHit < 0)
			{
				Input.m_Direction = 0;
			}
			else
			{
				CNetObj_PlayerInput ReverseInput = Input;
				ReverseInput.m_Direction = -OriginalDirection;
				const int ReverseHit = GetS1ndromFirstFreezeTick(LocalId, ReverseInput, PredictionTicks);
				if(ReverseHit < 0 || ReverseHit > StopHit)
					Input.m_Direction = -OriginalDirection;
				else
					Input.m_Direction = 0;
			}
'@
$avoidChoiceNew = @'
			const int OriginalDirection = Input.m_Direction;
			CNetObj_PlayerInput StopInput = Input;
			StopInput.m_Direction = 0;
			const int StopHit = GetS1ndromFirstFreezeTick(LocalId, StopInput, PredictionTicks);
			if(StopHit < 0)
			{
				Input.m_Direction = 0;
			}
			else if(OriginalDirection != 0)
			{
				CNetObj_PlayerInput ReverseInput = Input;
				ReverseInput.m_Direction = -OriginalDirection;
				const int ReverseHit = GetS1ndromFirstFreezeTick(LocalId, ReverseInput, PredictionTicks);
				if(ReverseHit < 0 || ReverseHit > StopHit)
					Input.m_Direction = -OriginalDirection;
				else
					Input.m_Direction = 0;
			}
			else
			{
				CNetObj_PlayerInput LeftInput = Input;
				CNetObj_PlayerInput RightInput = Input;
				LeftInput.m_Direction = -1;
				RightInput.m_Direction = 1;
				const int LeftHit = GetS1ndromFirstFreezeTick(LocalId, LeftInput, PredictionTicks);
				const int RightHit = GetS1ndromFirstFreezeTick(LocalId, RightInput, PredictionTicks);
				if(LeftHit < 0 && RightHit < 0)
					Input.m_Direction = GameClient()->m_PredictedChar.m_Vel.x >= 0.0f ? -1 : 1;
				else if(LeftHit < 0)
					Input.m_Direction = -1;
				else if(RightHit < 0)
					Input.m_Direction = 1;
				else
					Input.m_Direction = LeftHit > RightHit ? -1 : 1;
			}
'@
# The pinned TClient patch already contains the stop/reverse escape decision.
# Apply the extended airborne branch only when the exact original block is present;
# otherwise validate the existing decision block and leave it intact.
if($controls.Contains($avoidChoiceOld)) {
    $controls = Replace-Once $controls $avoidChoiceOld $avoidChoiceNew "Avoid Freeze stop/reverse/airborne escape choice"
}
elseif(-not ($controls.Contains("const int StopHit = GetS1ndromFirstFreezeTick(LocalId, StopInput, PredictionTicks);") -and
    $controls.Contains("const int ReverseHit = GetS1ndromFirstFreezeTick(LocalId, ReverseInput, PredictionTicks);"))) {
    throw "Could not validate the existing Avoid Freeze stop/reverse decision block."
}


# Do not brake 8 ticks ahead. Act only when the half-tile penetration threshold is one tick away.
$controls = Replace-Once $controls "if(CurrentHit >= 0)" "if(CurrentHit >= 0 && CurrentHit <= 1)" "Avoid Freeze braking horizon"

# Remove the old held-key PixelWalk throttling; pulse generation now happens in SnapInput.
$oldPixelMarker = "// PixelWalk: when a direction is held"
$oldPixelStart = $controls.IndexOf($oldPixelMarker, [StringComparison]::Ordinal)
if($oldPixelStart -ge 0)
{
    $lineStart = $controls.LastIndexOf([string][char]10, $oldPixelStart) + 1
    $functionEnd = $controls.IndexOf(([string][char]10 + "}"), $oldPixelStart, [StringComparison]::Ordinal)
    if($functionEnd -lt 0) {
        throw "Could not find the end of ApplyS1ndromMovementAssist while removing the old PixelWalk block."
    }
    $controls = $controls.Remove($lineStart, $functionEnd - $lineStart)
}


# Give Auto Aled more tolerance for prediction/correction drift while keeping a short exit window.
$controls = Replace-Once $controls "if(TravelDistance > 96.0f)" "if(TravelDistance > 160.0f)" "Auto Aled fast crossing distance limit"
$controls = Replace-Once $controls "Client()->GameTickSpeed() / 5" "Client()->GameTickSpeed() / 3" "Auto Aled fresh exit window"
$controls = Replace-Once $controls "CCharacterCore::PhysicalSize() * 1.75f)" "CCharacterCore::PhysicalSize() * 2.25f)" "Auto Aled exit position tolerance"

# Replace the barely visible two-ray FOV with a bright MRX-like sector: laser-length rays, arc and center ray.
$fovStartMarker = "void CControls::RenderS1ndromFov()"
$fovEndMarker = "int CControls::SnapInput("
$fovStart = $controls.IndexOf($fovStartMarker, [StringComparison]::Ordinal)
$fovEnd = $controls.IndexOf($fovEndMarker, $fovStart, [StringComparison]::Ordinal)
if($fovStart -lt 0 -or $fovEnd -lt $fovStart) {
    throw "Could not find RenderS1ndromFov function boundaries."
}
if($controls.IndexOf($fovStartMarker, $fovStart + $fovStartMarker.Length, [StringComparison]::Ordinal) -ge 0) {
    throw "Found more than one RenderS1ndromFov definition."
}
$newFov = @'
void CControls::RenderS1ndromFov()
{
	if(!g_Config.m_ClHookAimShowFov || (Client()->State() != IClient::STATE_ONLINE && Client()->State() != IClient::STATE_DEMOPLAYBACK) || !GameClient()->m_Snap.m_pLocalCharacter || GameClient()->m_Snap.m_SpecInfo.m_Active)
		return;

	const int Dummy = g_Config.m_ClDummy;
	const vec2 Origin = GameClient()->m_LocalCharacterPos;
	vec2 Aim = m_aTargetPos[Dummy] - Origin;
	if(length(Aim) < 0.001f)
		Aim = m_aMousePos[Dummy];
	if(length(Aim) < 0.001f)
		Aim = vec2(1.0f, 0.0f);
	Aim = normalize(Aim);

	const float HalfAngle = (float)g_Config.m_ClHookAimFov * pi / 360.0f;
	const float LaserReach = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy])->m_LaserReach;
	constexpr int ArcSegments = 40;
	auto DirectionAt = [&](float Angle) {
		const float CosAngle = std::cos(Angle);
		const float SinAngle = std::sin(Angle);
		return vec2(Aim.x * CosAngle - Aim.y * SinAngle, Aim.x * SinAngle + Aim.y * CosAngle);
	};

	const vec2 LeftDir = DirectionAt(-HalfAngle);
	const vec2 RightDir = DirectionAt(HalfAngle);
	IGraphics::CLineItem Lines[ArcSegments + 2];
	Lines[0] = IGraphics::CLineItem(Origin, Origin + LeftDir * LaserReach);
	Lines[1] = IGraphics::CLineItem(Origin, Origin + RightDir * LaserReach);
	for(int i = 0; i < ArcSegments; ++i)
	{
		const float AngleA = -HalfAngle + 2.0f * HalfAngle * i / ArcSegments;
		const float AngleB = -HalfAngle + 2.0f * HalfAngle * (i + 1) / ArcSegments;
		Lines[2 + i] = IGraphics::CLineItem(Origin + DirectionAt(AngleA) * LaserReach, Origin + DirectionAt(AngleB) * LaserReach);
	}

	Graphics()->LinesBegin();
	Graphics()->SetColor(ColorRGBA(0.05f, 0.95f, 1.0f, 1.0f));
	Graphics()->LinesDraw(Lines, ArcSegments + 2);
	Graphics()->LinesEnd();

	IGraphics::CLineItem CenterLine(Origin, Origin + Aim * LaserReach);
	Graphics()->LinesBegin();
	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 0.95f));
	Graphics()->LinesDraw(&CenterLine, 1);
	Graphics()->LinesEnd();

	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
}

void CControls::RenderS1ndromTrajectory()
{
	if(!g_Config.m_ClS1ndromShowTrajectory ||
		(Client()->State() != IClient::STATE_ONLINE && Client()->State() != IClient::STATE_DEMOPLAYBACK) ||
		!GameClient()->m_Snap.m_pLocalCharacter || GameClient()->m_Snap.m_SpecInfo.m_Active)
		return;

	const int Dummy = g_Config.m_ClDummy;
	const int LocalId = GameClient()->m_Snap.m_LocalClientId;
	if(LocalId < 0 || LocalId >= MAX_CLIENTS)
		return;

	CCharacterCore SimulatedCore = GameClient()->m_PredictedChar;
	CWorldCore SimulatedWorld = GameClient()->m_PredictedWorld.m_Core;
	CTeamsCore SimulatedTeams = GameClient()->m_PredictedWorld.m_Teams;
	SimulatedWorld.m_apCharacters[LocalId] = &SimulatedCore;
	SimulatedWorld.m_pPrng = nullptr;
	SimulatedCore.SetCoreWorld(&SimulatedWorld, Collision(), &SimulatedTeams);
	SimulatedCore.SetAntiPingInterfereCallback([](int, bool) {});
	SimulatedCore.m_Input = m_aInputData[Dummy];
	SimulatedCore.m_Input.m_Hook = 0;
	SimulatedCore.m_HookState = HOOK_IDLE;
	SimulatedCore.SetHookedPlayer(-1);

	IGraphics::CLineItem aMovementLines[80];
	IGraphics::CLineItem aFallLines[80];
	int MovementCount = 0;
	int FallCount = 0;
	bool Landed = false;
	vec2 LastPos = SimulatedCore.m_Pos;
	const int PredictionTicks = g_Config.m_ClS1ndromTrajectoryTicks;

	for(int Tick = 0; Tick < PredictionTicks; ++Tick)
	{
		const vec2 PreviousPos = SimulatedCore.m_Pos;
		SimulatedCore.Tick(true, false);
		SimulatedCore.Move();
		SimulatedCore.Quantize();

		const vec2 CurrentPos = SimulatedCore.m_Pos;
		if(distance(PreviousPos, CurrentPos) > 0.1f)
		{
			if(SimulatedCore.m_Vel.y > 0.1f)
				aFallLines[FallCount++] = IGraphics::CLineItem(PreviousPos, CurrentPos);
			else
				aMovementLines[MovementCount++] = IGraphics::CLineItem(PreviousPos, CurrentPos);
		}

		LastPos = CurrentPos;
		if(Collision()->IsOnGround(CurrentPos, CCharacterCore::PhysicalSize()) && SimulatedCore.m_Vel.y >= 0.0f)
		{
			Landed = true;
			break;
		}
	}

	Graphics()->LinesBegin();
	if(MovementCount > 0)
	{
		Graphics()->SetColor(ColorRGBA(0.05f, 0.92f, 1.0f, 1.0f));
		Graphics()->LinesDraw(aMovementLines, MovementCount);
	}
	if(FallCount > 0)
	{
		Graphics()->SetColor(ColorRGBA(1.0f, 0.48f, 0.08f, 1.0f));
		Graphics()->LinesDraw(aFallLines, FallCount);
	}
	if(Landed)
	{
		IGraphics::CLineItem LandingMarker[2] = {
			IGraphics::CLineItem(LastPos + vec2(-6.0f, 0.0f), LastPos + vec2(6.0f, 0.0f)),
			IGraphics::CLineItem(LastPos + vec2(0.0f, -6.0f), LastPos + vec2(0.0f, 6.0f))};
		Graphics()->SetColor(ColorRGBA(0.35f, 1.0f, 0.35f, 1.0f));
		Graphics()->LinesDraw(LandingMarker, 2);
	}
	Graphics()->LinesEnd();
	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
}

'@
$controls = $controls.Remove($fovStart, $fovEnd - $fovStart).Insert($fovStart, $newFov)

Write-Utf8 $ControlsCpp $controls

# Fast dummy hammer input is configurable. The server still enforces its real hammer hit cooldown.
$gameClient = Read-Utf8 $GameClientCpp
$oldHammerRate = @'
		if(m_DummyFire % 25 != 0)
'@
$newHammerRate = @'
		const int DummyHammerInterval = g_Config.m_ClS1ndromDummyHammerInterval > 0 ? g_Config.m_ClS1ndromDummyHammerInterval : 1;
		if(m_DummyFire % DummyHammerInterval != 0)
'@
$gameClient = Replace-Once $gameClient $oldHammerRate $newHammerRate "Dummy hammer interval"
Write-Utf8 $GameClientCpp $gameClient

# S1ndrom settings: bind instructions and a button that binds W only after the user clicks it.
$ui = @'
/* S1ndrom client settings. */
#include "menus.h"

#include <base/color.h>

#include <engine/console.h>
#include <engine/graphics.h>
#include <engine/shared/config.h>

#include <game/client/ui.h>
#include <game/localization.h>

void CMenus::RenderSettingsS1ndrom(CUIRect MainView)
{
	static CButtonContainer s_BindDummyHammerW;
	CUIRect Row, Label, Control;

	MainView.HSplitTop(32.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("S1ndrom"), 20.0f, TEXTALIGN_ML);

	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.HSplitTop(26.0f, &Row, &MainView);
	if(DoButton_CheckBox(&g_Config.m_ClAutoAled, Localize("Auto Aled"), g_Config.m_ClAutoAled, &Row))
		g_Config.m_ClAutoAled ^= 1;
	Ui()->DoToolTip(&g_Config.m_ClAutoAled, &Row, Localize("Hammer a teammate only after a detected freeze-tile exit and while they remain within hammer range"));

	MainView.HSplitTop(26.0f, &Row, &MainView);
	if(DoButton_CheckBox(&g_Config.m_ClAvoidFreeze, Localize("Avoid Freeze"), g_Config.m_ClAvoidFreeze, &Row))
		g_Config.m_ClAvoidFreeze ^= 1;
	Ui()->DoToolTip(&g_Config.m_ClAvoidFreeze, &Row, Localize("Stops or reverses only when the Tee is about to be roughly halfway into a freeze tile"));

	MainView.HSplitTop(26.0f, &Row, &MainView);
	if(DoButton_CheckBox(&g_Config.m_ClPixelWalk, Localize("PixelWalk"), g_Config.m_ClPixelWalk, &Row))
		g_Config.m_ClPixelWalk ^= 1;
	Ui()->DoToolTip(&g_Config.m_ClPixelWalk, &Row, Localize("With PixelWalk enabled, one tap on a left or right movement key makes one short movement step"));

	MainView.HSplitTop(26.0f, &Row, &MainView);
	if(DoButton_CheckBox(&g_Config.m_ClHookAim, Localize("Enable Hook Aim"), g_Config.m_ClHookAim, &Row))
		g_Config.m_ClHookAim ^= 1;
	Ui()->DoToolTip(&g_Config.m_ClHookAim, &Row, Localize("Adjusts aim toward a visible teammate inside the sector only while hook is held"));

	MainView.HSplitTop(26.0f, &Row, &MainView);
	if(DoButton_CheckBox(&g_Config.m_ClHookAimShowFov, Localize("Show FOV sector"), g_Config.m_ClHookAimShowFov, &Row))
		g_Config.m_ClHookAimShowFov ^= 1;
	Ui()->DoToolTip(&g_Config.m_ClHookAimShowFov, &Row, Localize("Bright sector with an arc; its range equals the current laser reach"));

	if(g_Config.m_ClHookAimShowFov || g_Config.m_ClHookAim)
	{
		MainView.HSplitTop(26.0f, &Row, &MainView);
		Row.VSplitLeft(180.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("FOV angle"), 14.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimFov, &g_Config.m_ClHookAimFov, &Control, "", 5, 180, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "°");
	}

	MainView.HSplitTop(26.0f, &Row, &MainView);
	Row.VSplitLeft(180.0f, &Label, &Control);
	Ui()->DoLabel(&Label, Localize("Dummy hammer interval"), 14.0f, TEXTALIGN_ML);
	Ui()->DoScrollbarOption(&g_Config.m_ClS1ndromDummyHammerInterval, &g_Config.m_ClS1ndromDummyHammerInterval, &Control, "", 1, 25, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));

	MainView.HSplitTop(27.0f, &Row, &MainView);
	if(DoButton_Menu(&s_BindDummyHammerW, Localize("Bind W to fast Dummy hammer"), 0, &Row, BUTTONFLAG_LEFT, nullptr, IGraphics::CORNER_ALL, 4.0f, 0.0f, ColorRGBA(0.08f, 0.46f, 0.60f, 1.0f)))
		Console()->ExecuteLine("bind w +toggle cl_dummy_hammer 1 0", IConsole::CLIENT_ID_UNSPECIFIED);
	Ui()->DoToolTip(&s_BindDummyHammerW, &Row, Localize("This replaces the current W binding. Hold W to make Dummy hammer; release W to stop."));

	MainView.HSplitTop(42.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("Any key binds (replace <key> with a key name):"), 12.0f, TEXTALIGN_ML);
	MainView.HSplitTop(34.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, "bind <key> toggle cl_avoid_freeze", 12.0f, TEXTALIGN_ML);
	MainView.HSplitTop(26.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, "bind <key> toggle cl_pixel_walk", 12.0f, TEXTALIGN_ML);
}
'@
Write-Utf8 $SettingsCpp $ui

Write-Host "Applied S1ndrom movement, FOV, bind and Dummy hammer updates."
Write-Host "PixelWalk is now one step per key-down; Avoid Freeze waits for half-tile penetration and the final tick."
Write-Host "The W bind is applied only when the user presses the menu button."
