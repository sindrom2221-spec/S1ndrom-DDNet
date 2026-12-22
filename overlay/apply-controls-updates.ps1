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
$firstDirection = $controls.IndexOf($directionStart, [StringComparison]::Ordinal)
$lastDirection = $controls.IndexOf($directionEnd, [StringComparison]::Ordinal)
if($firstDirection -lt 0 -or $lastDirection -lt $firstDirection) {
    throw "Could not find the left/right direction statements in SnapInput."
}
if($controls.IndexOf($directionStart, $firstDirection + $directionStart.Length, [StringComparison]::Ordinal) -ge 0) {
    throw "Found more than one left/right direction block in SnapInput."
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
					if(Penetration >= CCharacterCore::PhysicalSize() * 0.5f)
						return Tick;
				}
			}
'@
$sampleEnd = $sampleReturn + "return Tick;".Length
$controls = $controls.Remove($sampleStart, $sampleEnd - $sampleStart).Insert($sampleStart, $sampleLogic.TrimEnd())


# The HZ enhancement adds a configurable warning window and reacts to the first predicted freeze-tile entry.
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
namespace
{
void DrawS1ndromWideLines(IGraphics *pGraphics, const std::vector<IGraphics::CLineItem> &vLines, float CameraZoom, float WidthPixels, const ColorRGBA &Color)
{
	if(!pGraphics || vLines.empty() || WidthPixels <= 0.0f)
		return;

	static std::vector<IGraphics::CFreeformItem> vQuads;
	vQuads.clear();
	if(vQuads.capacity() < vLines.size())
		vQuads.reserve(vLines.size());
	const float HalfWidth = WidthPixels * std::max(0.1f, CameraZoom) * 0.5f;
	for(const auto &Line : vLines)
	{
		const vec2 Start(Line.m_X0, Line.m_Y0);
		const vec2 End(Line.m_X1, Line.m_Y1);
		const vec2 Delta = End - Start;
		const float SegmentLength = length(Delta);
		if(SegmentLength < 0.01f)
			continue;

		const vec2 Perpendicular(Delta.y, -Delta.x);
		const vec2 Offset = Perpendicular * (HalfWidth / SegmentLength);
		vQuads.emplace_back(End - Offset, End + Offset, Start - Offset, Start + Offset);
	}
	if(vQuads.empty())
		return;

	pGraphics->TextureClear();
	pGraphics->QuadsBegin();
	pGraphics->SetColor(Color);
	pGraphics->QuadsDrawFreeform(vQuads.data(), (int)vQuads.size());
	pGraphics->QuadsEnd();
	pGraphics->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
}
}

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

	const float HalfAngle = std::clamp((float)g_Config.m_ClHookAimFov, 5.0f, 180.0f) * pi / 360.0f;
	const ColorRGBA FovColor[6] = {
		ColorRGBA(0.05f, 0.95f, 1.0f, 1.0f), // Cyan
		ColorRGBA(0.96f, 0.25f, 0.39f, 1.0f), // Ruby
		ColorRGBA(1.0f, 0.66f, 0.12f, 1.0f), // Amber
		ColorRGBA(0.72f, 0.42f, 1.0f, 1.0f), // Violet
		ColorRGBA(0.12f, 0.88f, 0.55f, 1.0f), // Emerald
		ColorRGBA(0.78f, 0.91f, 1.0f, 1.0f), // Ice
	};
	const ColorRGBA FovAccent = FovColor[std::clamp(g_Config.m_ClHookAimFovTheme, 0, 5)];
	const float FovThickness = std::clamp((float)g_Config.m_ClHookAimFovThickness, 1.0f, 8.0f);
	const float FovFillOpacity = std::clamp((float)g_Config.m_ClHookAimFovFill, 0.0f, 35.0f) / 100.0f;
	const float HookReach = std::max(32.0f, static_cast<float>(GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy])->m_HookLength));
	const float CameraZoom = std::max(0.1f, GameClient()->m_Camera.m_Zoom);
	constexpr int ArcSegments = 64;
	auto DirectionAt = [&](float Angle) {
		const float CosAngle = std::cos(Angle);
		const float SinAngle = std::sin(Angle);
		return vec2(Aim.x * CosAngle - Aim.y * SinAngle, Aim.x * SinAngle + Aim.y * CosAngle);
	};

	static std::vector<IGraphics::CLineItem> vLines;
	static std::vector<IGraphics::CFreeformItem> vSectorFill;
	vLines.clear();
	vSectorFill.clear();
	if(vLines.capacity() < ArcSegments + 2)
		vLines.reserve(ArcSegments + 2);
	if(vSectorFill.capacity() < ArcSegments)
		vSectorFill.reserve(ArcSegments);
	const vec2 FirstArcPoint = Origin + DirectionAt(-HalfAngle) * HookReach;
	for(int i = 0; i < ArcSegments; ++i)
	{
		const float AngleA = -HalfAngle + 2.0f * HalfAngle * i / ArcSegments;
		const float AngleB = -HalfAngle + 2.0f * HalfAngle * (i + 1) / ArcSegments;
		const vec2 PointA = Origin + DirectionAt(AngleA) * HookReach;
		const vec2 PointB = Origin + DirectionAt(AngleB) * HookReach;
		vSectorFill.emplace_back(Origin, PointA, PointB, PointB);
		vLines.emplace_back(PointA, PointB);
	}
	vLines.emplace_back(Origin, FirstArcPoint);
	vLines.emplace_back(Origin, Origin + DirectionAt(HalfAngle) * HookReach);
	static std::vector<IGraphics::CLineItem> vCenterLine;
	vCenterLine.clear();
	vCenterLine.emplace_back(Origin, Origin + Aim * HookReach);

	if(FovFillOpacity > 0.0f)
	{
		Graphics()->TextureClear();
		Graphics()->QuadsBegin();
		Graphics()->SetColor(ColorRGBA(FovAccent.r, FovAccent.g, FovAccent.b, FovFillOpacity));
		Graphics()->QuadsDrawFreeform(vSectorFill.data(), (int)vSectorFill.size());
		Graphics()->QuadsEnd();
	}
	const float FovOutlineWidth = FovThickness + 3.0f;
	DrawS1ndromWideLines(Graphics(), vLines, CameraZoom, FovOutlineWidth, ColorRGBA(0.0f, 0.02f, 0.04f, 1.0f));
	DrawS1ndromWideLines(Graphics(), vLines, CameraZoom, FovThickness, FovAccent);
	if(g_Config.m_ClHookAimFovCenter != 0)
	{
		DrawS1ndromWideLines(Graphics(), vCenterLine, CameraZoom, FovThickness + 2.0f, ColorRGBA(0.0f, 0.02f, 0.04f, 1.0f));
		DrawS1ndromWideLines(Graphics(), vCenterLine, CameraZoom, std::max(1.0f, FovThickness * 0.72f), ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
	}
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
	Ui()->DoToolTip(&g_Config.m_ClHookAimShowFov, &Row, Localize("Bright sector with an arc; its range equals the current hook reach"));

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
Write-Host "PixelWalk is one movement step per key-down; HZ Avoid Freeze uses predicted tile entry and a configurable warning window."
Write-Host "The W bind is applied only when the user presses the menu button."
