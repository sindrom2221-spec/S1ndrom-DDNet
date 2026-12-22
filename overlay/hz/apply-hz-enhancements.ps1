$ErrorActionPreference = "Stop"
$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$NL = [Environment]::NewLine
function Read-Utf8([string]$Path) { [IO.File]::ReadAllText($Path).Replace("`r`n", "`n") }
function Write-Utf8([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text.Replace("`r`n", "`n"), [Text.UTF8Encoding]::new($false)) }
function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
	$Old = $Old.Replace("`r`n", "`n")
	$New = $New.Replace("`r`n", "`n")
	$First = $Text.IndexOf($Old, [StringComparison]::Ordinal)
	if($First -lt 0 -or $Text.IndexOf($Old, $First + $Old.Length, [StringComparison]::Ordinal) -ge 0) { throw "Expected exactly one occurrence of '$Label'." }
	return $Text.Remove($First, $Old.Length).Insert($First, $New)
}

# Persistent HZ controls.
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$Config = Read-Utf8 $ConfigPath
$Anchor = "MACRO_CONFIG_INT(ClHookAim,"
$NewSettings = @(
	@{ Name = "ClHzTestMode"; Line = 'MACRO_CONFIG_INT(ClHzTestMode, cl_hz_test_mode, 0, 0, 1, CFGFLAG_CLIENT, "Enable TAS only in an authorized private test environment")' },
	@{ Name = "ClHzAvoidLookahead"; Line = 'MACRO_CONFIG_INT(ClHzAvoidLookahead, cl_hz_avoid_lookahead, 4, 1, 20, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Ticks of warning before Avoid Freeze changes horizontal input")' },
	@{ Name = "ClHzTrajectory"; Line = 'MACRO_CONFIG_INT(ClHzTrajectory, cl_hz_trajectory, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show predicted local run and jump trajectory")' },
	@{ Name = "ClHzTrajectoryTicks"; Line = 'MACRO_CONFIG_INT(ClHzTrajectoryTicks, cl_hz_trajectory_ticks, 75, 16, 150, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Number of predicted character movement ticks to draw")' },
	@{ Name = "ClHzGrenadeTrajectory"; Line = 'MACRO_CONFIG_INT(ClHzGrenadeTrajectory, cl_hz_grenade_trajectory, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show predicted grenade trajectory")' },
	@{ Name = "ClHzTrajectoryWidth"; Line = 'MACRO_CONFIG_INT(ClHzTrajectoryWidth, cl_hz_trajectory_width, 3, 1, 8, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Width of HZ trajectory lines in pixels")' },
	@{ Name = "ClHzShotgunLaser"; Line = 'MACRO_CONFIG_INT(ClHzShotgunLaser, cl_hz_shotgun_laser, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show predicted ricocheting shotgun laser in DDNet mode")' },
	@{ Name = "ClHookAimFovTheme"; Line = 'MACRO_CONFIG_INT(ClHookAimFovTheme, cl_hook_aim_fov_theme, 0, 0, 3, CFGFLAG_CLIENT | CFGFLAG_SAVE, "FOV sector color theme: cyan, winter, amber, violet")' },
	@{ Name = "ClHzPvpPractice"; Line = 'MACRO_CONFIG_INT(ClHzPvpPractice, cl_hz_pvp_practice, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show manual PvP practice visual aids")' },
	@{ Name = "ClHzPvpDistance"; Line = 'MACRO_CONFIG_INT(ClHzPvpDistance, cl_hz_pvp_distance, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show distance to nearest other player in PvP practice")' },
	@{ Name = "ClHzPvpHookLine"; Line = 'MACRO_CONFIG_INT(ClHzPvpHookLine, cl_hz_pvp_hook_line, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show manual hook direction and reach in PvP practice")' },
	@{ Name = "ClHzPvpAntiHook"; Line = 'MACRO_CONFIG_INT(ClHzPvpAntiHook, cl_hz_pvp_antihook, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Automatically dodge incoming enemy hooks in PvP practice")' }
)
foreach($Setting in $NewSettings) {
	if($Config.Contains($Setting.Name)) {
		$SettingLine = '(?m)^MACRO_CONFIG_INT\(' + [regex]::Escape($Setting.Name) + ',[^\r\n]*'
		$Config = [regex]::Replace($Config, $SettingLine, $Setting.Line, 1)
	} else {
		$Config = Replace-Once $Config $Anchor ($Setting.Line + $NL + $Anchor) "HZ setting $($Setting.Name)"
	}
}
Write-Utf8 $ConfigPath $Config

# TAS state is session-only; playback is never hidden and requires an explicit test-mode switch.
$HeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$Header = Read-Utf8 $HeaderPath

if(-not $Header.Contains("#include <vector>")) {
	$Header = Replace-Once $Header "#include <game/client/component.h>" ("#include <game/client/component.h>" + $NL + $NL + "#include <vector>") "controls vector include"
}

$BaseStateEntries = @(
	@{ Name = "m_vHzTasFrames"; Anchor = "bool m_aS1ndromPixelWalkStepPending[NUM_DUMMIES]{};"; Line = "`tstd::vector<CNetObj_PlayerInput> m_vHzTasFrames;" },
	@{ Name = "m_HzTasRecording"; Anchor = "std::vector<CNetObj_PlayerInput> m_vHzTasFrames;"; Line = "`tbool m_HzTasRecording{};" },
	@{ Name = "m_HzTasPlayback"; Anchor = "bool m_HzTasRecording{};"; Line = "`tbool m_HzTasPlayback{};" },
	@{ Name = "m_HzTasNextFrame"; Anchor = "bool m_HzTasPlayback{};"; Line = "`tint m_HzTasNextFrame{};" },
	@{ Name = "m_HzTasLastRecordTick"; Anchor = "int m_HzTasNextFrame{};"; Line = "`tint m_HzTasLastRecordTick{-1};" },
	@{ Name = "m_HzTasLastPlaybackTick"; Anchor = "int m_HzTasLastRecordTick{-1};"; Line = "`tint m_HzTasLastPlaybackTick{-1};" }
)
foreach($Entry in $BaseStateEntries) {
	if(-not $Header.Contains($Entry.Name)) {
		$Header = Replace-Once $Header $Entry.Anchor ($Entry.Anchor + $NL + $Entry.Line) "base TAS state $($Entry.Name)"
	}
}

$StateEntries = @(
	@{ Name = "m_vHzTasFrames"; Anchor = "bool m_HzTasPlayback{};"; Line = "`tstd::vector<CNetObj_PlayerInput> m_vHzTasFrames;" },
	@{ Name = "m_HzTasRecording"; Anchor = "bool m_HzTasPlayback{};"; Line = "`tbool m_HzTasRecording{};" },
	@{ Name = "m_HzTasPaused"; Anchor = "bool m_HzTasPlayback{};"; Line = "`tbool m_HzTasPaused{};" },
	@{ Name = "m_HzTasStepRequested"; Anchor = "bool m_HzTasPaused{};"; Line = "`tbool m_HzTasStepRequested{};" },
	@{ Name = "m_HzTasReleaseFireNextTick"; Anchor = "bool m_HzTasStepRequested{};"; Line = "`tbool m_HzTasReleaseFireNextTick{};" },
	@{ Name = "m_HzTasStartPending"; Anchor = "bool m_HzTasReleaseFireNextTick{};"; Line = "`tbool m_HzTasStartPending{};" },
	@{ Name = "m_HzTasOutputValid"; Anchor = "bool m_HzTasStartPending{};"; Line = "`tbool m_HzTasOutputValid{};" },
	@{ Name = "m_HzTasOutputTick"; Anchor = "int m_HzTasNextFrame{};"; Line = "`tint m_HzTasOutputTick{-1};" },
	@{ Name = "m_HzTasCurrentInput"; Anchor = "int m_HzTasOutputTick{-1};"; Line = "`tCNetObj_PlayerInput m_HzTasCurrentInput{};" },
	@{ Name = "m_HzTasPlaybackFireCounter"; Anchor = "CNetObj_PlayerInput m_HzTasCurrentInput{};"; Line = "`tint m_HzTasPlaybackFireCounter{};" },
	@{ Name = "m_HzTasPlaybackFireParity"; Anchor = "int m_HzTasPlaybackFireCounter{};"; Line = "`tint m_HzTasPlaybackFireParity{};" },
	@{ Name = "m_HzTasPlaybackNextWeapon"; Anchor = "int m_HzTasPlaybackFireParity{};"; Line = "`tint m_HzTasPlaybackNextWeapon{};" },
	@{ Name = "m_HzTasPlaybackPrevWeapon"; Anchor = "int m_HzTasPlaybackNextWeapon{};"; Line = "`tint m_HzTasPlaybackPrevWeapon{};" },
	@{ Name = "m_HzTasLastRecordedNextWeapon"; Anchor = "int m_HzTasPlaybackPrevWeapon{};"; Line = "`tint m_HzTasLastRecordedNextWeapon{};" },
	@{ Name = "m_HzTasLastRecordedPrevWeapon"; Anchor = "int m_HzTasLastRecordedNextWeapon{};"; Line = "`tint m_HzTasLastRecordedPrevWeapon{};" }
)
foreach($Entry in $StateEntries) {
	if(-not $Header.Contains($Entry.Name)) {
		$Header = Replace-Once $Header $Entry.Anchor ($Entry.Anchor + $NL + $Entry.Line) "TAS state $($Entry.Name)"
	}
}

$CallbackDecls = @(
	@{ Name = "ConHzTasRecord"; Anchor = "static void ConTpDummyToCursor(IConsole::IResult *pResult, void *pUserData);"; Line = "`tstatic void ConHzTasRecord(IConsole::IResult *pResult, void *pUserData);" },
	@{ Name = "ConHzTasPlay"; Anchor = "static void ConHzTasRecord(IConsole::IResult *pResult, void *pUserData);"; Line = "`tstatic void ConHzTasPlay(IConsole::IResult *pResult, void *pUserData);" },
	@{ Name = "ConHzTasPause"; Anchor = "static void ConHzTasPlay(IConsole::IResult *pResult, void *pUserData);"; Line = "`tstatic void ConHzTasPause(IConsole::IResult *pResult, void *pUserData);" },
	@{ Name = "ConHzTasStep"; Anchor = "static void ConHzTasPause(IConsole::IResult *pResult, void *pUserData);"; Line = "`tstatic void ConHzTasStep(IConsole::IResult *pResult, void *pUserData);" },
	@{ Name = "ConHzTasStop"; Anchor = "static void ConHzTasStep(IConsole::IResult *pResult, void *pUserData);"; Line = "`tstatic void ConHzTasStop(IConsole::IResult *pResult, void *pUserData);" }
)
foreach($Entry in $CallbackDecls) {
	if(-not $Header.Contains($Entry.Name)) {
		$Header = Replace-Once $Header $Entry.Anchor ($Entry.Anchor + $NL + $Entry.Line) "TAS callback declaration $($Entry.Name)"
	}
}
if(-not $Header.Contains("void RenderS1ndromTrajectory();")) {
	$RenderAnchor = "void RenderS1ndromFov();"
	$Header = Replace-Once $Header $RenderAnchor ($RenderAnchor + $NL + [char]9 + "void RenderS1ndromTrajectory();") "trajectory renderer declaration"
}
Write-Utf8 $HeaderPath $Header

$ControlsPath = Join-Path $Root "src/game/client/components/controls.cpp"
$Controls = Read-Utf8 $ControlsPath
if(-not $Controls.Contains("#include <base/str.h>")) {
	$Controls = Replace-Once $Controls "#include <base/mem.h>" ("#include <base/mem.h>" + $NL + "#include <base/str.h>") "PvP training text formatting include"
}
if(-not $Controls.Contains("#include <cmath>")) {
	$Controls = Replace-Once $Controls "#include <algorithm>" ("#include <algorithm>" + $NL + "#include <cmath>") "AntiHook math include"
}
if(-not $Controls.Contains("#include <engine/textrender.h>")) {
	$Controls = Replace-Once $Controls "#include <engine/shared/config.h>" ("#include <engine/shared/config.h>" + $NL + "#include <engine/textrender.h>") "PvP training text rendering include"
}
if(-not $Controls.Contains("#include <game/gamecore.h>")) {
	$Controls = Replace-Once $Controls "#include <game/collision.h>" ("#include <game/collision.h>" + $NL + "#include <game/gamecore.h>") "game core include"
}
if(-not $Controls.Contains("#include <game/mapitems.h>")) {
	$Controls = Replace-Once $Controls "#include <game/collision.h>" ("#include <game/collision.h>" + $NL + "#include <game/mapitems.h>") "map tile constants include"
}

# Freeze tiles must be detected on first predicted center entry. The old radius-depth gate reacted after the tee was already well inside the tile.
$FreezeBlockPattern = '(?s)\s+const int MapWidth = Collision\(\)->GetWidth\(\);\s+if\(MapWidth > 0\)\s+\{\s+const int TileX = FreezeTileIndex % MapWidth;.*?if\(Penetration >= CCharacterCore::PhysicalSize\(\) \* 0\.5f\)\s+return Tick;\s+\}\s+\}'
if([regex]::IsMatch($Controls, $FreezeBlockPattern)) {
	$Controls = [regex]::Replace($Controls, $FreezeBlockPattern, "`n`t`t`t`treturn Tick;`n`t`t`t}", 1)
}
$AvoidOld = "if(CurrentHit >= 0 && CurrentHit <= 2)"
$AvoidNew = "if(CurrentHit >= 0 && CurrentHit <= g_Config.m_ClHzAvoidLookahead)"
if($Controls.Contains($AvoidOld)) {
	$Controls = Replace-Once $Controls $AvoidOld $AvoidNew "configurable Avoid reaction window"
} elseif(-not $Controls.Contains($AvoidNew)) {
	throw "Could not find the Avoid Freeze reaction window."
}
$AvoidPredictionOld = "constexpr int PredictionTicks = 8; // 160 ms at DDNet's 50 tick/s"
$AvoidPredictionNew = "constexpr int PredictionTicks = 20; // configurable response window, 400 ms at 50 tick/s"
if($Controls.Contains($AvoidPredictionOld)) {
	$Controls = Replace-Once $Controls $AvoidPredictionOld $AvoidPredictionNew "extended Avoid prediction horizon"
} elseif(-not $Controls.Contains($AvoidPredictionNew)) {
	throw "Could not find the Avoid Freeze simulation horizon."
}

# Replace legacy TAS registrations and callbacks with the bounded, session-only implementation.
$TasRegistrationPattern = '(?m)^[\t ]*Console\(\)->Register\("hz_tas_[^"]+",[^\r\n]*\r?\n'
$Controls = [regex]::Replace($Controls, $TasRegistrationPattern, "")
$TasCallbackPattern = '(?s)void CControls::ConHzTasRecord\(.*?(?=int CControls::SnapInput\()'
$TasCallbackMatches = [regex]::Matches($Controls, $TasCallbackPattern)
if($TasCallbackMatches.Count -gt 1) { throw "Found multiple HZ TAS callback blocks." }
if($TasCallbackMatches.Count -eq 1) {
	$Controls = [regex]::Replace($Controls, $TasCallbackPattern, "", 1)
}

if(-not $Controls.Contains('"hz_tas_record"')) {
	$ConsoleAnchor = 'Console()->Register("tp_to_cursor", "", CFGFLAG_CLIENT, ConTpToCursor, this, "Practice: teleport yourself to your cursor");'
	$TasRegistration = @'
Console()->Register("hz_tas_record", "", CFGFLAG_CLIENT, ConHzTasRecord, this, "Записать до 60 секунд ввода в режиме тестирования");
	Console()->Register("hz_tas_play", "", CFGFLAG_CLIENT, ConHzTasPlay, this, "Воспроизвести сохранённую запись в режиме тестирования");
	Console()->Register("hz_tas_pause", "", CFGFLAG_CLIENT, ConHzTasPause, this, "Поставить TAS на паузу или продолжить запись/воспроизведение");
	Console()->Register("hz_tas_step", "", CFGFLAG_CLIENT, ConHzTasStep, this, "Отправить один кадр записи, пока TAS на паузе");
	Console()->Register("hz_tas_stop", "", CFGFLAG_CLIENT, ConHzTasStop, this, "Остановить запись или воспроизведение TAS");
'@
	$Controls = Replace-Once $Controls $ConsoleAnchor ($TasRegistration + $NL + [char]9 + $ConsoleAnchor) "TAS command registration"
	$TasCallbacks = @'
void CControls::ConHzTasRecord(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	if(!g_Config.m_ClHzTestMode || pSelf->Client()->State() != IClient::STATE_ONLINE || !pSelf->GameClient()->m_Snap.m_pLocalCharacter)
	{
		pSelf->GameClient()->Echo("Сначала включите режим тестирования на разрешённом сервере");
		return;
	}
	pSelf->m_vHzTasFrames.clear();
	pSelf->m_HzTasPlayback = false;
	pSelf->m_HzTasPaused = false;
	pSelf->m_HzTasStepRequested = false;
	pSelf->m_HzTasOutputValid = false;
	pSelf->m_HzTasReleaseFireNextTick = false;
	pSelf->m_HzTasStartPending = false;
	pSelf->m_HzTasNextFrame = 0;
	pSelf->m_vHzTasFrames.reserve((size_t)std::max(1, pSelf->Client()->GameTickSpeed()) * 60);
	pSelf->m_HzTasRecording = true;
	pSelf->m_HzTasLastRecordTick = -1;
		pSelf->GameClient()->Echo("Запись TAS началась (не более 60 секунд)");
}

void CControls::ConHzTasPlay(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	if(!g_Config.m_ClHzTestMode ||
		pSelf->Client()->State() != IClient::STATE_ONLINE ||
		!pSelf->GameClient()->m_Snap.m_pLocalCharacter || pSelf->m_vHzTasFrames.empty())
	{
		pSelf->GameClient()->Echo("Сначала включите режим тестирования и запишите TAS");
		return;
	}
	pSelf->m_HzTasRecording = false;
	pSelf->m_HzTasPlayback = true;
	pSelf->m_HzTasPaused = false;
	pSelf->m_HzTasStepRequested = false;
	pSelf->m_HzTasOutputValid = false;
	pSelf->m_HzTasReleaseFireNextTick = false;
	pSelf->m_HzTasStartPending = false;
	pSelf->m_HzTasNextFrame = 0;
	pSelf->m_HzTasOutputTick = -1;
	const int Dummy = g_Config.m_ClDummy;
	pSelf->m_HzTasPlaybackFireCounter = pSelf->m_aLastData[Dummy].m_Fire;
	pSelf->m_HzTasStartPending = (pSelf->m_HzTasPlaybackFireCounter & 1) != 0;
	if(pSelf->m_HzTasStartPending)
		++pSelf->m_HzTasPlaybackFireCounter;
	pSelf->m_HzTasPlaybackFireCounter &= INPUT_STATE_MASK;
	pSelf->m_HzTasPlaybackFireParity = 0;
	pSelf->m_HzTasPlaybackNextWeapon = pSelf->m_aLastData[Dummy].m_NextWeapon;
	pSelf->m_HzTasPlaybackPrevWeapon = pSelf->m_aLastData[Dummy].m_PrevWeapon;
	pSelf->m_HzTasLastRecordedNextWeapon = pSelf->m_vHzTasFrames.front().m_NextWeapon;
	pSelf->m_HzTasLastRecordedPrevWeapon = pSelf->m_vHzTasFrames.front().m_PrevWeapon;
	pSelf->m_HzTasLastPlaybackTick = -1;
		pSelf->GameClient()->Echo("Воспроизведение TAS началось");
}

void CControls::ConHzTasPause(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	if(!pSelf->m_HzTasRecording && !pSelf->m_HzTasPlayback)
	{
		pSelf->GameClient()->Echo("Сначала начните запись или воспроизведение TAS");
		return;
	}
	pSelf->m_HzTasPaused = !pSelf->m_HzTasPaused;
	pSelf->m_HzTasStepRequested = false;
	pSelf->GameClient()->Echo(pSelf->m_HzTasPaused ? "TAS на паузе" : "Воспроизведение TAS продолжено");
}

void CControls::ConHzTasStep(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	if(!pSelf->m_HzTasPlayback || !pSelf->m_HzTasPaused)
	{
		pSelf->GameClient()->Echo("Поставьте TAS на паузу перед шагом на один кадр");
		return;
	}
	pSelf->m_HzTasStepRequested = true;
}

void CControls::ConHzTasStop(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	const bool WasPlayback = pSelf->m_HzTasPlayback;
	pSelf->m_HzTasRecording = false;
	pSelf->m_HzTasPlayback = false;
	pSelf->m_HzTasPaused = false;
	pSelf->m_HzTasStepRequested = false;
	pSelf->m_HzTasOutputValid = false;
	pSelf->m_HzTasReleaseFireNextTick = false;
	pSelf->m_HzTasStartPending = false;
	const int Dummy = g_Config.m_ClDummy;
	if(WasPlayback && (pSelf->m_aLastData[Dummy].m_Fire & 1))
	{
		pSelf->m_aInputData[Dummy].m_Fire = (pSelf->m_aLastData[Dummy].m_Fire + 1) & INPUT_STATE_MASK;
		pSelf->m_HzTasPlaybackFireParity = 0;
	}
	pSelf->GameClient()->Echo("TAS остановлен");
}

'@
	$SnapAnchor = "int CControls::SnapInput(int *pData)"
	$Controls = Replace-Once $Controls $SnapAnchor ($TasCallbacks + $NL + $SnapAnchor) "TAS command implementations"
}

$ResetBodyMatch = [regex]::Match($Controls, '(?s)void CControls::OnReset\(\)\s*\{.*?\n\}')
if(-not $ResetBodyMatch.Success) { throw "Could not find CControls::OnReset body for TAS shutdown." }
$ResetBody = $ResetBodyMatch.Value
$ResetBody = [regex]::Replace($ResetBody, '(?m)^[\t ]*(?:m_HzTas\w+|g_Config\.m_ClHzTestMode)\s*=\s*[^;]+;\r?\n', "")
$ResetLines = @'
	m_HzTasRecording = false;
	m_HzTasPlayback = false;
	m_HzTasPaused = false;
	m_HzTasStepRequested = false;
	m_HzTasReleaseFireNextTick = false;
	m_HzTasStartPending = false;
	m_HzTasOutputValid = false;
	m_HzTasNextFrame = 0;
	m_HzTasOutputTick = -1;
	g_Config.m_ClHzTestMode = 0;
'@
$ResetAnchor = "m_LastSendTime = 0;"
$ResetBody = Replace-Once $ResetBody $ResetAnchor ($ResetAnchor + $NL + $ResetLines.TrimEnd()) "TAS reset state"
$Controls = Replace-Once $Controls $ResetBodyMatch.Value $ResetBody "CControls::OnReset TAS cleanup"

# Capture once per game tick and replay movement/action fields. Current player flags remain owned by DDNet.
$AssistOld = @'
		// S1ndrom assists are applied after ordinary input collection so they never
		// interfere with keyboard/mouse event bookkeeping.
		ApplyS1ndromAimingAndAled(g_Config.m_ClDummy);
		ApplyS1ndromMovementAssist(g_Config.m_ClDummy);
'@
$AssistNew = @'
		// TAS output is cached per game tick so repeated SnapInput calls cannot leak manual input.
		const int HzTasTick = Client()->GameTick(Dummy);
		CNetObj_PlayerInput &HzTasInput = m_aInputData[Dummy];
		if(!g_Config.m_ClHzTestMode)
		{
			if(m_HzTasPlayback && m_HzTasPlaybackFireParity != 0)
				m_HzTasReleaseFireNextTick = true;
			m_HzTasRecording = false;
			m_HzTasPlayback = false;
			m_HzTasPaused = false;
			m_HzTasStepRequested = false;
			m_HzTasStartPending = false;
			m_HzTasOutputValid = false;
		}

		if(m_HzTasPlayback && g_Config.m_ClHzTestMode && HzTasTick != m_HzTasLastPlaybackTick)
		{
			m_HzTasLastPlaybackTick = HzTasTick;
			m_HzTasOutputTick = HzTasTick;
			if(m_HzTasStartPending)
			{
				m_HzTasCurrentInput = HzTasInput;
				m_HzTasCurrentInput.m_Direction = 0;
				m_HzTasCurrentInput.m_Jump = 0;
				m_HzTasCurrentInput.m_Hook = 0;
				m_HzTasCurrentInput.m_Fire = m_HzTasPlaybackFireCounter & INPUT_STATE_MASK;
				m_HzTasCurrentInput.m_WantedWeapon = 0;
				m_HzTasCurrentInput.m_NextWeapon = m_HzTasPlaybackNextWeapon;
				m_HzTasCurrentInput.m_PrevWeapon = m_HzTasPlaybackPrevWeapon;
				m_HzTasStartPending = false;
				m_HzTasOutputValid = true;
			}
			else if(m_HzTasPaused && !m_HzTasStepRequested)
			{
				m_HzTasCurrentInput = HzTasInput;
				m_HzTasCurrentInput.m_Direction = 0;
				m_HzTasCurrentInput.m_Jump = 0;
				m_HzTasCurrentInput.m_Hook = 0;
				if(m_HzTasPlaybackFireParity != 0)
				{
					++m_HzTasPlaybackFireCounter;
					m_HzTasPlaybackFireParity = 0;
				}
				m_HzTasCurrentInput.m_Fire = m_HzTasPlaybackFireCounter & INPUT_STATE_MASK;
				m_HzTasCurrentInput.m_WantedWeapon = 0;
				m_HzTasCurrentInput.m_NextWeapon = m_HzTasPlaybackNextWeapon;
				m_HzTasCurrentInput.m_PrevWeapon = m_HzTasPlaybackPrevWeapon;
				m_HzTasOutputValid = true;
			}
			else if(m_HzTasNextFrame < (int)m_vHzTasFrames.size())
			{
				const CNetObj_PlayerInput &Frame = m_vHzTasFrames[m_HzTasNextFrame++];
				m_HzTasCurrentInput = Frame;
				const int FireParity = Frame.m_Fire & 1;
				if(FireParity != m_HzTasPlaybackFireParity)
				{
					++m_HzTasPlaybackFireCounter;
					m_HzTasPlaybackFireParity = FireParity;
				}
				m_HzTasCurrentInput.m_Fire = m_HzTasPlaybackFireCounter & INPUT_STATE_MASK;
				m_HzTasPlaybackNextWeapon += Frame.m_NextWeapon - m_HzTasLastRecordedNextWeapon;
				m_HzTasPlaybackPrevWeapon += Frame.m_PrevWeapon - m_HzTasLastRecordedPrevWeapon;
				m_HzTasLastRecordedNextWeapon = Frame.m_NextWeapon;
				m_HzTasLastRecordedPrevWeapon = Frame.m_PrevWeapon;
				m_HzTasCurrentInput.m_NextWeapon = m_HzTasPlaybackNextWeapon;
				m_HzTasCurrentInput.m_PrevWeapon = m_HzTasPlaybackPrevWeapon;
				m_HzTasOutputValid = true;
				if(m_HzTasPaused)
					m_HzTasStepRequested = false;
			}
			else
			{
				m_HzTasPlayback = false;
				m_HzTasPaused = false;
				m_HzTasOutputValid = false;
				m_HzTasReleaseFireNextTick = m_HzTasPlaybackFireParity != 0;
				GameClient()->Echo("Воспроизведение TAS завершено");
			}
		}

		if(m_HzTasOutputValid && m_HzTasOutputTick == HzTasTick)
		{
			HzTasInput.m_Direction = m_HzTasCurrentInput.m_Direction;
			HzTasInput.m_Jump = m_HzTasCurrentInput.m_Jump;
			HzTasInput.m_Hook = m_HzTasCurrentInput.m_Hook;
			HzTasInput.m_Fire = m_HzTasCurrentInput.m_Fire;
			HzTasInput.m_WantedWeapon = m_HzTasCurrentInput.m_WantedWeapon;
			HzTasInput.m_NextWeapon = m_HzTasCurrentInput.m_NextWeapon;
			HzTasInput.m_PrevWeapon = m_HzTasCurrentInput.m_PrevWeapon;
			HzTasInput.m_TargetX = m_HzTasCurrentInput.m_TargetX;
			HzTasInput.m_TargetY = m_HzTasCurrentInput.m_TargetY;
		}
		else
		{
			// Existing manual controls and assists stay active outside TAS playback.
			ApplyS1ndromAimingAndAled(Dummy);
			ApplyS1ndromMovementAssist(Dummy);
			if(m_HzTasReleaseFireNextTick)
			{
				if(m_aLastData[Dummy].m_Fire & 1)
					HzTasInput.m_Fire = (m_aLastData[Dummy].m_Fire + 1) & INPUT_STATE_MASK;
				m_HzTasPlaybackFireCounter = HzTasInput.m_Fire;
				m_HzTasPlaybackFireParity = 0;
				m_HzTasReleaseFireNextTick = false;
			}
			if(m_HzTasRecording && g_Config.m_ClHzTestMode && !m_HzTasPaused && HzTasTick != m_HzTasLastRecordTick)
			{
				m_HzTasLastRecordTick = HzTasTick;
				m_vHzTasFrames.push_back(HzTasInput);
				const size_t MaxFrames = (size_t)std::max(1, Client()->GameTickSpeed()) * 60;
				if(m_vHzTasFrames.size() >= MaxFrames)
				{
					m_HzTasRecording = false;
					GameClient()->Echo("Запись TAS достигла предела в 60 секунд");
				}
			}
		}
'@
if($Controls.Contains("// TAS playback is visible and test-mode gated.")) {
	$LegacyStart = $Controls.IndexOf("// TAS playback is visible and test-mode gated.", [StringComparison]::Ordinal)
	$LegacyLineStart = $Controls.LastIndexOf("`n", $LegacyStart, [StringComparison]::Ordinal) + 1
	$LegacyEnd = $Controls.IndexOf("// check if we need to send input", $LegacyStart, [StringComparison]::Ordinal)
	if($LegacyStart -lt 0 -or $LegacyEnd -lt $LegacyStart) { throw "Could not find the legacy TAS input block boundaries." }
	$Controls = $Controls.Remove($LegacyLineStart, $LegacyEnd - $LegacyLineStart).Insert($LegacyLineStart, $AssistNew)
} elseif($Controls.Contains($AssistOld)) {
	$Controls = Replace-Once $Controls $AssistOld $AssistNew "TAS input capture and playback"
} elseif(-not $Controls.Contains("TAS output is cached per game tick")) {
	$AssistPairPattern = '(?m)^([ \t]*)ApplyS1ndromAimingAndAled\(g_Config\.m_ClDummy\);\r?\n\1ApplyS1ndromMovementAssist\(g_Config\.m_ClDummy\);'
	$AssistPairMatches = [regex]::Matches($Controls, $AssistPairPattern)
	if($AssistPairMatches.Count -ne 1) { throw "Could not find one TAS input insertion point after S1ndrom assists." }
	$AssistIndent = $AssistPairMatches[0].Groups[1].Value
	$AssistNewAtIndent = [regex]::Replace($AssistNew, '(?m)^\t\t', $AssistIndent)
	$Controls = Replace-Once $Controls $AssistPairMatches[0].Value $AssistNewAtIndent "TAS input capture and playback"
}

# PvP AntiHook evaluates multiple incoming hooks and simulates safe local movement choices.
if(-not $Controls.Contains("// S1ndrom PvP AntiHook")) {
	$AntiHookCode = @'
		// S1ndrom PvP AntiHook: predict several incoming hooks and choose the safest
		// movement using the same character-core collision simulation as the trajectory preview.
		if(g_Config.m_ClHzPvpAntiHook && GameClient()->m_Snap.m_pLocalCharacter &&
			!GameClient()->m_Snap.m_SpecInfo.m_Active)
		{
			constexpr int LookaheadTicks = 8;
			constexpr float HookMaxDistance = 560.0f;
			constexpr float ThreatDistance = CCharacterCore::PhysicalSize() + 34.0f;
			const int LocalId = GameClient()->m_Snap.m_LocalClientId;
			if(LocalId >= 0 && LocalId < MAX_CLIENTS)
			{
				struct CHookPath
				{
					vec2 m_aPosition[LookaheadTicks + 1];
					int m_LastTick;
				};
				CHookPath aHookPaths[MAX_CLIENTS]{};
				int HookCount = 0;
				const vec2 LocalPos = GameClient()->m_PredictedChar.m_Pos;

				// Build a short, collision-limited path for every active flying hook.
				for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)
				{
					if(ClientId == LocalId || !GameClient()->m_Snap.m_aCharacters[ClientId].m_Active)
						continue;

					const CNetObj_Character &Prev = GameClient()->m_Snap.m_aCharacters[ClientId].m_Prev;
					const CNetObj_Character &Cur = GameClient()->m_Snap.m_aCharacters[ClientId].m_Cur;
					if(Cur.m_HookState != HOOK_FLYING)
						continue;

					const vec2 EnemyPos((float)Cur.m_X, (float)Cur.m_Y);
					const vec2 HookPos((float)Cur.m_HookX, (float)Cur.m_HookY);
					if(distance(HookPos, LocalPos) > HookMaxDistance)
						continue;

					const vec2 PreviousHookPos((float)Prev.m_HookX, (float)Prev.m_HookY);
					vec2 HookVelocity = Prev.m_HookState == HOOK_FLYING ? HookPos - PreviousHookPos : HookPos - EnemyPos;
					if(length(HookVelocity) < 1.0f)
						HookVelocity = HookPos - EnemyPos;
					if(length(HookVelocity) < 1.0f)
						continue;

					const vec2 HookDirection = normalize(HookVelocity);
					const float HookSpeed = std::clamp(length(HookVelocity), 32.0f, 100.0f);
					CHookPath &Path = aHookPaths[HookCount];
					Path.m_aPosition[0] = HookPos;
					Path.m_LastTick = 0;
					float Travelled = distance(EnemyPos, HookPos);
					vec2 PreviousPosition = HookPos;

					for(int Tick = 1; Tick <= LookaheadTicks; ++Tick)
					{
						const vec2 NextPosition = PreviousPosition + HookDirection * HookSpeed;
						if(Travelled + HookSpeed > 440.0f)
							break;

						vec2 CollisionPos, BeforeCollisionPos;
						if(Collision()->IntersectLineTeleHook(PreviousPosition, NextPosition, &CollisionPos, &BeforeCollisionPos) != 0)
							break;

						Path.m_aPosition[Tick] = NextPosition;
						Path.m_LastTick = Tick;
						PreviousPosition = NextPosition;
						Travelled += HookSpeed;
					}
					if(Path.m_LastTick > 0)
						++HookCount;
				}

				if(HookCount > 0)
				{
					const CNetObj_PlayerInput OriginalInput = m_aInputData[Dummy];
					auto EvaluateDodge = [&](int Direction, int Jump) {
						CCharacterCore SimulatedCore = GameClient()->m_PredictedChar;
						CWorldCore SimulatedWorld = GameClient()->m_PredictedWorld.m_Core;
						CTeamsCore SimulatedTeams = GameClient()->m_PredictedWorld.m_Teams;
						SimulatedWorld.m_apCharacters[LocalId] = &SimulatedCore;
						SimulatedWorld.m_pPrng = nullptr;
						SimulatedCore.SetCoreWorld(&SimulatedWorld, Collision(), &SimulatedTeams);
						SimulatedCore.SetAntiPingInterfereCallback([](int, bool) {});
						CNetObj_PlayerInput CandidateInput = OriginalInput;
						CandidateInput.m_Direction = Direction;
						CandidateInput.m_Jump = Jump;
						SimulatedCore.m_Input = CandidateInput;

						float MinimumClearance = 1000000.0f;
						for(int Tick = 1; Tick <= LookaheadTicks; ++Tick)
						{
							SimulatedCore.Tick(true, false);
							SimulatedCore.Move();
							for(int Hook = 0; Hook < HookCount; ++Hook)
							{
								if(Tick > aHookPaths[Hook].m_LastTick)
									continue;
								const float Clearance = distance(SimulatedCore.m_Pos, aHookPaths[Hook].m_aPosition[Tick]);
								MinimumClearance = std::min(MinimumClearance, Clearance);
							}
						}
						return MinimumClearance;
					};

					const float CurrentClearance = EvaluateDodge(OriginalInput.m_Direction, OriginalInput.m_Jump);
					if(CurrentClearance < ThreatDistance)
					{
						float BestScore = CurrentClearance;
						int BestDirection = OriginalInput.m_Direction;
						int BestJump = OriginalInput.m_Jump;
						const int aDirections[] = {-1, 0, 1};
						const int aJumps[] = {0, 1};

						for(const int Direction : aDirections)
						{
							for(const int Jump : aJumps)
							{
								if(Direction == OriginalInput.m_Direction && Jump == OriginalInput.m_Jump)
									continue;

								float Score = EvaluateDodge(Direction, Jump);
								// Prefer keeping the player's requested input when two routes are similarly safe.
								if(Direction != OriginalInput.m_Direction)
									Score -= 2.0f;
								if(Jump != OriginalInput.m_Jump)
									Score -= 1.0f;

								if(Score > BestScore)
								{
									BestScore = Score;
									BestDirection = Direction;
									BestJump = Jump;
								}
							}
						}

						if(BestDirection != OriginalInput.m_Direction || BestJump != OriginalInput.m_Jump)
						{
							m_aInputData[Dummy].m_Direction = BestDirection;
							m_aInputData[Dummy].m_Jump = BestJump;
						}
					}
				}
			}
		}
		// S1ndrom PvP AntiHook: dodge when a flying enemy hook is on a collision course.
		if(g_Config.m_ClHzPvpAntiHook && GameClient()->m_Snap.m_pLocalCharacter &&
			!GameClient()->m_Snap.m_SpecInfo.m_Active)
		{
			const int LocalId = GameClient()->m_Snap.m_LocalClientId;
			if(LocalId >= 0 && LocalId < MAX_CLIENTS)
			{
				const vec2 LocalPos = GameClient()->m_PredictedChar.m_Pos;
				float NearestAlong = 260.0f;
				vec2 ThreatDirection(0.0f, 0.0f);
				float ThreatSide = 0.0f;
				bool ThreatFound = false;
				for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)
				{
					if(ClientId == LocalId || !GameClient()->m_Snap.m_aCharacters[ClientId].m_Active)
						continue;
					const CNetObj_Character &Prev = GameClient()->m_Snap.m_aCharacters[ClientId].m_Prev;
					const CNetObj_Character &Cur = GameClient()->m_Snap.m_aCharacters[ClientId].m_Cur;
					if(Cur.m_HookState != HOOK_FLYING)
						continue;

					const vec2 EnemyPos((float)Cur.m_X, (float)Cur.m_Y);
					const vec2 HookPos((float)Cur.m_HookX, (float)Cur.m_HookY);
					const vec2 PreviousHookPos((float)Prev.m_HookX, (float)Prev.m_HookY);
					vec2 HookVelocity = Prev.m_HookState == HOOK_FLYING ? HookPos - PreviousHookPos : HookPos - EnemyPos;
					if(length(HookVelocity) < 1.0f)
						HookVelocity = HookPos - EnemyPos;
					if(length(HookVelocity) < 1.0f)
						continue;

					const vec2 HookDirection = normalize(HookVelocity);
					const vec2 ToLocal = LocalPos - HookPos;
					const float Along = dot(ToLocal, HookDirection);
					if(Along < -8.0f || Along > 260.0f || Along >= NearestAlong)
						continue;

					const float Side = HookDirection.x * ToLocal.y - HookDirection.y * ToLocal.x;
				if(std::abs(Side) > CCharacterCore::PhysicalSize() + 14.0f)
						continue;

					vec2 CollisionPos, BeforeCollisionPos;
					if(Collision()->IntersectLineTeleHook(HookPos, LocalPos, &CollisionPos, &BeforeCollisionPos) != 0 &&
						distance(BeforeCollisionPos, LocalPos) > CCharacterCore::PhysicalSize())
						continue;

					NearestAlong = Along;
					ThreatDirection = HookDirection;
					ThreatSide = Side;
					ThreatFound = true;
				}
				if(ThreatFound)
				{
					if(std::abs(ThreatDirection.y) > 0.30f)
					{
						const int DodgeDirection = std::abs(ThreatSide) < 1.0f ?
							(ThreatDirection.y > 0.0f ? -1 : 1) :
							(ThreatDirection.y * ThreatSide < 0.0f ? 1 : -1);
						m_aInputData[Dummy].m_Direction = DodgeDirection;
					}
					else
					{
						m_aInputData[Dummy].m_Jump = 1;
					}
				}
			}
		}
'@
	$Controls = Replace-Once $Controls "ApplyS1ndromMovementAssist(Dummy);" ("ApplyS1ndromMovementAssist(Dummy);" + $NL + $AntiHookCode.TrimEnd()) "PvP AntiHook input assist"
}

# Draw a local predicted Tee path and a collision-limited grenade arc. These render only; neither changes input.
$Trajectory = @'
void CControls::RenderS1ndromTrajectory()
{
	if((Client()->State() != IClient::STATE_ONLINE && Client()->State() != IClient::STATE_DEMOPLAYBACK) ||
		!GameClient()->m_Snap.m_pLocalCharacter || GameClient()->m_Snap.m_SpecInfo.m_Active)
		return;

	const int Dummy = g_Config.m_ClDummy;
	const int LocalId = GameClient()->m_Snap.m_LocalClientId;
	const vec2 Origin = GameClient()->m_PredictedChar.m_Pos;
	const float CameraZoom = std::max(0.1f, GameClient()->m_Camera.m_Zoom);
	if(g_Config.m_ClHzTrajectory && LocalId >= 0 && LocalId < MAX_CLIENTS)
	{
		static std::vector<IGraphics::CLineItem> vLines;
		static vec2 s_PredictedEnd(0.0f, 0.0f);
		const int TrajectoryTicks = std::clamp(g_Config.m_ClHzTrajectoryTicks, 16, 150);
		const int CurrentTick = Client()->GameTick(Dummy);
		const CNetObj_PlayerInput &CurrentInput = m_aInputData[Dummy];
		static int s_LastTrajectoryTick = -1;
		static int s_LastTrajectoryDummy = -1;
		static int s_LastTrajectoryLength = -1;
		static CNetObj_PlayerInput s_LastTrajectoryInput{};
		static vec2 s_LastTrajectoryOrigin;
		const bool InputChanged = CurrentInput.m_Direction != s_LastTrajectoryInput.m_Direction ||
			CurrentInput.m_Jump != s_LastTrajectoryInput.m_Jump || CurrentInput.m_Hook != s_LastTrajectoryInput.m_Hook ||
			CurrentInput.m_TargetX != s_LastTrajectoryInput.m_TargetX || CurrentInput.m_TargetY != s_LastTrajectoryInput.m_TargetY;
		const bool RebuildTrajectory = CurrentTick != s_LastTrajectoryTick || Dummy != s_LastTrajectoryDummy ||
			TrajectoryTicks != s_LastTrajectoryLength || InputChanged || distance(Origin, s_LastTrajectoryOrigin) > 0.01f;
		if(RebuildTrajectory)
		{
			CCharacterCore SimulatedCore = GameClient()->m_PredictedChar;
			CWorldCore SimulatedWorld = GameClient()->m_PredictedWorld.m_Core;
			CTeamsCore SimulatedTeams = GameClient()->m_PredictedWorld.m_Teams;
			SimulatedWorld.m_apCharacters[LocalId] = &SimulatedCore;
			SimulatedWorld.m_pPrng = nullptr;
			SimulatedCore.SetCoreWorld(&SimulatedWorld, Collision(), &SimulatedTeams);
			SimulatedCore.SetAntiPingInterfereCallback([](int, bool) {});
			CNetObj_PlayerInput SimInput = CurrentInput;
			SimInput.m_Fire = 0;
			SimInput.m_WantedWeapon = 0;
			SimInput.m_NextWeapon = 0;
			SimInput.m_PrevWeapon = 0;
			SimulatedCore.m_Input = SimInput;
			vLines.clear();
			vLines.reserve(TrajectoryTicks);
			for(int Tick = 0; Tick < TrajectoryTicks; ++Tick)
			{
				const vec2 Previous = SimulatedCore.m_Pos;
				SimulatedCore.Tick(true, false);
				SimulatedCore.Move();
				vLines.emplace_back(Previous, SimulatedCore.m_Pos);
			}
			s_PredictedEnd = SimulatedCore.m_Pos;
			s_LastTrajectoryTick = CurrentTick;
			s_LastTrajectoryDummy = Dummy;
			s_LastTrajectoryLength = TrajectoryTicks;
			s_LastTrajectoryInput = CurrentInput;
			s_LastTrajectoryOrigin = Origin;
		}
		if(!vLines.empty())
		{
			DrawS1ndromWideLines(Graphics(), vLines, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth + 4.0f, ColorRGBA(0.0f, 0.02f, 0.04f, 1.0f));
			DrawS1ndromWideLines(Graphics(), vLines, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth, ColorRGBA(0.25f, 0.95f, 0.65f, 1.0f));
		}
		const float MarkerSize = 5.0f * CameraZoom;
		std::vector<IGraphics::CLineItem> vEndMarker{
			IGraphics::CLineItem(s_PredictedEnd + vec2(-MarkerSize, -MarkerSize), s_PredictedEnd + vec2(MarkerSize, MarkerSize)),
			IGraphics::CLineItem(s_PredictedEnd + vec2(-MarkerSize, MarkerSize), s_PredictedEnd + vec2(MarkerSize, -MarkerSize))};
		DrawS1ndromWideLines(Graphics(), vEndMarker, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth + 4.0f, ColorRGBA(0.0f, 0.02f, 0.04f, 1.0f));
		DrawS1ndromWideLines(Graphics(), vEndMarker, CameraZoom, 2.5f, ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
	}

	if(g_Config.m_ClHzShotgunLaser && GameClient()->m_PredictedChar.m_ActiveWeapon == WEAPON_SHOTGUN && GameClient()->m_GameInfo.m_PredictDDRace)
	{
		const CTuningParams *pTuning = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy]);
		vec2 Direction(m_aInputData[Dummy].m_TargetX, m_aInputData[Dummy].m_TargetY);
		if(length(Direction) > 0.001f)
		{
			Direction = normalize(Direction);
			vec2 From = Origin;
			float Energy = pTuning->m_LaserReach;
			static std::vector<IGraphics::CLineItem> vShotgunLaser;
			vShotgunLaser.clear();
			for(int Bounce = 0; Bounce <= pTuning->m_LaserBounceNum && Energy > 0.0f; ++Bounce)
			{
				const vec2 To = From + Direction * Energy;
				vec2 CollisionPos, BeforeCollisionPos;
				int TeleNumber = 0;
				const int Hit = Collision()->IntersectLineTeleWeapon(From, To, &CollisionPos, &BeforeCollisionPos, &TeleNumber);
				if(TeleNumber != 0)
				{
					vShotgunLaser.emplace_back(From, BeforeCollisionPos);
					break; // The server chooses the weapon-teleport exit.
				}
				if(Hit == 0)
				{
					vShotgunLaser.emplace_back(From, To);
					break;
				}
				vShotgunLaser.emplace_back(From, BeforeCollisionPos);
				vec2 BouncePos = BeforeCollisionPos;
				vec2 BounceDir = Direction * 4.0f;
				Collision()->MovePoint(&BouncePos, &BounceDir, 1.0f, nullptr);
				const float Travelled = distance(From, BouncePos);
				Energy -= Travelled + pTuning->m_LaserBounceCost;
				From = BouncePos;
				Direction = normalize(BounceDir);
			}
			DrawS1ndromWideLines(Graphics(), vShotgunLaser, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth + 4.0f, ColorRGBA(0.05f, 0.01f, 0.04f, 1.0f));
			DrawS1ndromWideLines(Graphics(), vShotgunLaser, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth, ColorRGBA(1.0f, 0.25f, 0.28f, 1.0f));
		}
	}

	if(g_Config.m_ClHzGrenadeTrajectory && GameClient()->m_PredictedChar.m_ActiveWeapon == WEAPON_GRENADE)
	{
		vec2 Direction(m_aInputData[Dummy].m_TargetX, m_aInputData[Dummy].m_TargetY);
		if(length(Direction) > 0.001f)
		{
			Direction = normalize(Direction);
			const CTuningParams *pTuning = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy]);
			const vec2 Start = Origin + Direction * (CCharacterCore::PhysicalSize() * 0.75f);
			vec2 Previous = Start;
			vec2 EndPos = Start;
			static std::vector<IGraphics::CLineItem> vLines;
			vLines.clear();
			static std::vector<IGraphics::CLineItem> vImpactMarker;
			vImpactMarker.clear();
			vLines.reserve(150);
			const float TickSpeed = (float)Client()->GameTickSpeed();
			for(int Tick = 1; Tick <= 150; ++Tick)
			{
				const float Time = Tick / TickSpeed;
				const vec2 Position = CalcPos(Start, Direction, pTuning->m_GrenadeCurvature, pTuning->m_GrenadeSpeed, Time);
				vec2 CollisionPos;
				vec2 BeforeCollisionPos;
				if(Collision()->IntersectLine(Previous, Position, &CollisionPos, &BeforeCollisionPos) != 0)
				{
					vLines.emplace_back(Previous, CollisionPos);
					EndPos = CollisionPos;
					const float MarkerSize = 5.0f * CameraZoom;
					vImpactMarker.emplace_back(CollisionPos + vec2(-MarkerSize, -MarkerSize), CollisionPos + vec2(MarkerSize, MarkerSize));
					vImpactMarker.emplace_back(CollisionPos + vec2(-MarkerSize, MarkerSize), CollisionPos + vec2(MarkerSize, -MarkerSize));
					break;
				}
				vLines.emplace_back(Previous, Position);
				Previous = Position;
				EndPos = Position;
			}
			if(!vLines.empty())
			{
				DrawS1ndromWideLines(Graphics(), vLines, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth + 4.0f, ColorRGBA(0.05f, 0.01f, 0.04f, 1.0f));
				DrawS1ndromWideLines(Graphics(), vLines, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth, ColorRGBA(0.55f, 0.55f, 1.0f, 1.0f));
				if(!vImpactMarker.empty())
				{
					DrawS1ndromWideLines(Graphics(), vImpactMarker, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth + 4.0f, ColorRGBA(0.05f, 0.01f, 0.04f, 1.0f));
					DrawS1ndromWideLines(Graphics(), vImpactMarker, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth, ColorRGBA(1.0f, 1.0f, 0.90f, 1.0f));
				}
				else
				{
					const float MarkerSize = 5.0f * CameraZoom;
					std::vector<IGraphics::CLineItem> vEndMarker{
						IGraphics::CLineItem(EndPos + vec2(-MarkerSize, -MarkerSize), EndPos + vec2(MarkerSize, MarkerSize)),
						IGraphics::CLineItem(EndPos + vec2(-MarkerSize, MarkerSize), EndPos + vec2(MarkerSize, -MarkerSize))};
					DrawS1ndromWideLines(Graphics(), vEndMarker, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth + 4.0f, ColorRGBA(0.05f, 0.01f, 0.04f, 1.0f));
					DrawS1ndromWideLines(Graphics(), vEndMarker, CameraZoom, (float)g_Config.m_ClHzTrajectoryWidth, ColorRGBA(1.0f, 1.0f, 0.90f, 1.0f));
				}
			}
		}
	}

	if(g_Config.m_ClHzPvpPractice && LocalId >= 0 && LocalId < MAX_CLIENTS)
	{
		if(g_Config.m_ClHzPvpHookLine)
		{
			vec2 Aim(m_aInputData[Dummy].m_TargetX, m_aInputData[Dummy].m_TargetY);
			if(length(Aim) > 0.001f)
			{
				Aim = normalize(Aim);
				const float HookLength = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy])->m_HookLength;
				vec2 HookEnd = Origin + Aim * HookLength;
				vec2 CollisionPos, BeforeCollisionPos;
				if(Collision()->IntersectLineTeleHook(Origin, HookEnd, &CollisionPos, &BeforeCollisionPos) != 0)
					HookEnd = BeforeCollisionPos;
				std::vector<IGraphics::CLineItem> vHookPracticeLine{IGraphics::CLineItem(Origin, HookEnd)};
				DrawS1ndromWideLines(Graphics(), vHookPracticeLine, CameraZoom, 5.0f, ColorRGBA(0.02f, 0.06f, 0.04f, 0.85f));
				DrawS1ndromWideLines(Graphics(), vHookPracticeLine, CameraZoom, 2.0f, ColorRGBA(0.88f, 0.90f, 0.74f, 0.88f));
			}
		}

		if(g_Config.m_ClHzPvpDistance)
		{
			float NearestDistance = 1000000000.0f;
			vec2 NearestPosition;
			for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)
			{
				if(ClientId == LocalId || !GameClient()->m_Snap.m_aCharacters[ClientId].m_Active)
					continue;
				const CNetObj_Character &Character = GameClient()->m_Snap.m_aCharacters[ClientId].m_Cur;
				const vec2 Position((float)Character.m_X, (float)Character.m_Y);
				const float Distance = distance(Origin, Position);
				if(Distance < NearestDistance)
				{
					NearestDistance = Distance;
					NearestPosition = Position;
				}
			}
			if(NearestDistance < 1000000000.0f)
			{
				char aDistance[48];
				str_format(aDistance, sizeof(aDistance), "Дистанция: %d", round_to_int(NearestDistance));
				const ColorRGBA OldTextColor = TextRender()->GetTextColor();
				const ColorRGBA OldOutlineColor = TextRender()->GetTextOutlineColor();
				TextRender()->TextColor(ColorRGBA(1.0f, 0.92f, 0.72f, 0.95f));
				TextRender()->TextOutlineColor(ColorRGBA(0.02f, 0.04f, 0.03f, 0.9f));
				TextRender()->Text(NearestPosition.x - 24.0f, NearestPosition.y - 48.0f, 12.0f, aDistance);
				TextRender()->TextColor(OldTextColor);
				TextRender()->TextOutlineColor(OldOutlineColor);
			}
		}
	}
	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
}

'@
$TrajectoryStart = $Controls.IndexOf("void CControls::RenderS1ndromTrajectory()", [StringComparison]::Ordinal)
$TrajectoryEnd = $Controls.IndexOf("int CControls::SnapInput(int *pData)", [StringComparison]::Ordinal)
if($TrajectoryEnd -lt 0) { throw "Could not find the SnapInput boundary for the trajectory renderer." }
if($TrajectoryStart -ge 0) {
	if($Controls.IndexOf("void CControls::RenderS1ndromTrajectory()", $TrajectoryStart + 1, [StringComparison]::Ordinal) -ge 0) {
		throw "Found multiple trajectory renderer definitions."
	}
	if($TrajectoryStart -gt $TrajectoryEnd) { throw "The trajectory renderer appears after SnapInput unexpectedly." }
	$Controls = $Controls.Remove($TrajectoryStart, $TrajectoryEnd - $TrajectoryStart).Insert($TrajectoryStart, $Trajectory)
} else {
	$RenderAnchor = "int CControls::SnapInput(int *pData)"
	$Controls = Replace-Once $Controls $RenderAnchor ($Trajectory + $NL + $RenderAnchor) "trajectory renderer implementation"
}
Write-Utf8 $ControlsPath $Controls

$PlayersPath = Join-Path $Root "src/game/client/components/players.cpp"
$Players = Read-Utf8 $PlayersPath
	$PlayersWithoutEarlyTrajectory = [regex]::Replace($Players, '(?m)^[ \t]*GameClient\(\)->m_Controls\.RenderS1ndromTrajectory\(\);\r?\n', '')
	if($PlayersWithoutEarlyTrajectory -cne $Players) {
		$Players = $PlayersWithoutEarlyTrajectory
	Write-Utf8 $PlayersPath $Players
}
$GameClientCpp = Join-Path $Root "src/game/client/gameclient.cpp"
$GameClient = Read-Utf8 $GameClientCpp
if(-not $GameClient.Contains("m_Controls.RenderS1ndromTrajectory();")) {
	$FovCall = [char]9 + [char]9 + [char]9 + [char]9 + "m_Controls.RenderS1ndromFov();"
	$TrajectoryCall = $FovCall + $NL + [char]9 + [char]9 + [char]9 + [char]9 + "m_Controls.RenderS1ndromTrajectory();"
	$GameClient = Replace-Once $GameClient $FovCall $TrajectoryCall "late trajectory render call after map foreground"
	Write-Utf8 $GameClientCpp $GameClient
}

# The shared HZ/S1ndrom key reader must cover every toggle and TAS command.
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$Settings = Read-Utf8 $SettingsPath
if(-not $Settings.Contains("static CButtonContainer s_aBindReaders[32];") -or -not $Settings.Contains("if(Index < 0 || Index >= 32)")) {
	throw "Expected the live-synchronized HZ bind helper to support 32 slots."
}

# Apply the prepared HZ page after updating its shared key reader.
Copy-Item (Join-Path $env:GITHUB_WORKSPACE "overlay/hz/menus_settings_hz.cpp") (Join-Path $Root "src/game/client/components/menus_settings_hz.cpp") -Force

# Hide the legacy tabs while preserving their enum values, implementation files, and saved configuration.
$MenusSettingsPath = Join-Path $Root "src/game/client/components/menus_settings.cpp"
$MenusSettings = Read-Utf8 $MenusSettingsPath
if(-not $MenusSettings.Contains("g_Config.m_UiSettingsPage = SETTINGS_HZ; // route hidden legacy tabs")) {
	$TabArrayAnchor = "const char *apTabs[SETTINGS_LENGTH] = {"
	$HiddenPageGuard = @'
if(g_Config.m_UiSettingsPage == SETTINGS_S1NDROM || g_Config.m_UiSettingsPage == SETTINGS_AIM)
	g_Config.m_UiSettingsPage = SETTINGS_HZ; // route hidden legacy tabs
'@
	$MenusSettings = Replace-Once $MenusSettings $TabArrayAnchor ($HiddenPageGuard + $NL + $TabArrayAnchor) "route legacy selected pages to HZ"
	$MenusSettings = Replace-Once $MenusSettings 'Localize("S1ndrom"),' '"",' "hide S1ndrom settings tab label"
	$MenusSettings = Replace-Once $MenusSettings 'Localize("DDNet Aim"),' '"",' "hide DDNet Aim settings tab label"
	$LoopAnchor = "for(int i = 0; i < SETTINGS_LENGTH; i++)`n`t{"
	$LoopReplacement = @'
for(int i = 0; i < SETTINGS_LENGTH; i++)
	{
		if(i == SETTINGS_S1NDROM || i == SETTINGS_AIM)
			continue;
'@
	$MenusSettings = Replace-Once $MenusSettings $LoopAnchor $LoopReplacement "omit legacy tab buttons"
	Write-Utf8 $MenusSettingsPath $MenusSettings
}
Write-Host "Added HZ training tools and hid the legacy S1ndrom and DDNet Aim navigation tabs without removing their settings or configuration."
