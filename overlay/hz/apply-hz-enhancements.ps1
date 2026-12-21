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
	@{ Name = "ClHzAvoidLookahead"; Line = 'MACRO_CONFIG_INT(ClHzAvoidLookahead, cl_hz_avoid_lookahead, 3, 1, 8, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Ticks of warning before Avoid Freeze changes horizontal input")' },
	@{ Name = "ClHzTrajectory"; Line = 'MACRO_CONFIG_INT(ClHzTrajectory, cl_hz_trajectory, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show predicted local run and jump trajectory")' },
	@{ Name = "ClHzGrenadeTrajectory"; Line = 'MACRO_CONFIG_INT(ClHzGrenadeTrajectory, cl_hz_grenade_trajectory, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show predicted grenade trajectory")' }
)
foreach($Setting in $NewSettings) {
	if($Config.Contains($Setting.Name)) {
		if($Setting.Name -eq "ClHzTestMode") {
			$TestModeLine = '(?m)^MACRO_CONFIG_INT\(ClHzTestMode,[^\r\n]*'
			$Config = [regex]::Replace($Config, $TestModeLine, $Setting.Line, 1)
		}
	} else {
		$Config = Replace-Once $Config $Anchor ($Setting.Line + $NL + $Anchor) "HZ setting $($Setting.Name)"
	}
}
Write-Utf8 $ConfigPath $Config

# TAS state is session-only; playback is never hidden and requires an explicit test-mode switch.
$HeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$Header = Read-Utf8 $HeaderPath
if(-not $Header.Contains("m_vHzTasFrames")) {
	$Header = Replace-Once $Header "#include <game/client/component.h>" ("#include <game/client/component.h>" + $NL + $NL + "#include <vector>") "controls vector include"
	$StateAnchor = "bool m_aS1ndromPixelWalkStepPending[NUM_DUMMIES]{};"
	$State = @'
bool m_aS1ndromPixelWalkStepPending[NUM_DUMMIES]{};
	std::vector<CNetObj_PlayerInput> m_vHzTasFrames;
	bool m_HzTasRecording{};
	bool m_HzTasPlayback{};
	int m_HzTasNextFrame{};
	int m_HzTasLastRecordTick{-1};
	int m_HzTasLastPlaybackTick{-1};
'@
	$Header = Replace-Once $Header $StateAnchor $State "TAS session state"
	$CallbackAnchor = "static void ConTpDummyToCursor(IConsole::IResult *pResult, void *pUserData);"
	$CallbackDecls = @'
static void ConTpDummyToCursor(IConsole::IResult *pResult, void *pUserData);
	static void ConHzTasRecord(IConsole::IResult *pResult, void *pUserData);
	static void ConHzTasPlay(IConsole::IResult *pResult, void *pUserData);
	static void ConHzTasStop(IConsole::IResult *pResult, void *pUserData);
'@
	$Header = Replace-Once $Header $CallbackAnchor $CallbackDecls "TAS callback declarations"
	$RenderAnchor = "void RenderS1ndromFov();"
	$Header = Replace-Once $Header $RenderAnchor ($RenderAnchor + $NL + [char]9 + "void RenderS1ndromTrajectory();") "trajectory renderer declaration"
	Write-Utf8 $HeaderPath $Header
}

$ControlsPath = Join-Path $Root "src/game/client/components/controls.cpp"
$Controls = Read-Utf8 $ControlsPath
if(-not $Controls.Contains("#include <game/gamecore.h>")) {
	$Controls = Replace-Once $Controls "#include <game/collision.h>" ("#include <game/collision.h>" + $NL + "#include <game/gamecore.h>") "game core include"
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

# Make HZ TAS commands explicit, bounded to one minute, and disabled unless the user enables private test mode.
if(-not $Controls.Contains('"hz_tas_record"')) {
	$ConsoleAnchor = 'Console()->Register("tp_to_cursor", "", CFGFLAG_CLIENT, ConTpToCursor, this, "Practice: teleport yourself to your cursor");'
	$TasRegistration = @'
Console()->Register("hz_tas_record", "", CFGFLAG_CLIENT, ConHzTasRecord, this, "Record up to 60 seconds of inputs in private test mode");
	Console()->Register("hz_tas_play", "", CFGFLAG_CLIENT, ConHzTasPlay, this, "Replay the current input recording in private test mode");
	Console()->Register("hz_tas_stop", "", CFGFLAG_CLIENT, ConHzTasStop, this, "Stop TAS recording or playback");
'@
	$Controls = Replace-Once $Controls $ConsoleAnchor ($TasRegistration + $NL + [char]9 + $ConsoleAnchor) "TAS command registration"
	$TasCallbacks = @'
void CControls::ConHzTasRecord(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	if(!g_Config.m_ClHzTestMode || pSelf->Client()->State() != IClient::STATE_ONLINE || !pSelf->GameClient()->m_Snap.m_pLocalCharacter)
	{
		pSelf->GameClient()->Echo(Localize("Enable HZ test mode on an authorized private test server first"));
		return;
	}
	pSelf->m_vHzTasFrames.clear();
	pSelf->m_HzTasPlayback = false;
	pSelf->m_HzTasRecording = true;
	pSelf->m_HzTasLastRecordTick = -1;
	pSelf->GameClient()->Echo(Localize("HZ TAS recording started (maximum 60 seconds)"));
}

void CControls::ConHzTasPlay(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	if(!g_Config.m_ClHzTestMode ||
		pSelf->Client()->State() != IClient::STATE_ONLINE ||
		!pSelf->GameClient()->m_Snap.m_pLocalCharacter || pSelf->m_vHzTasFrames.empty())
	{
		pSelf->GameClient()->Echo(Localize("Enable private test mode and record a TAS first"));
		return;
	}
	pSelf->m_HzTasRecording = false;
	pSelf->m_HzTasPlayback = true;
	pSelf->m_HzTasNextFrame = 0;
	pSelf->m_HzTasLastPlaybackTick = -1;
	pSelf->GameClient()->Echo(Localize("HZ TAS playback started"));
}

void CControls::ConHzTasStop(IConsole::IResult *pResult, void *pUserData)
{
	(void)pResult;
	CControls *pSelf = (CControls *)pUserData;
	pSelf->m_HzTasRecording = false;
	pSelf->m_HzTasPlayback = false;
	pSelf->GameClient()->Echo(Localize("HZ TAS stopped"));
}

'@
	$SnapAnchor = "int CControls::SnapInput(int *pData)"
	$Controls = Replace-Once $Controls $SnapAnchor ($TasCallbacks + $NL + $SnapAnchor) "TAS command implementations"
}

$OnResetPattern = '(?s)(void CControls::OnReset\(\)\s*\{.*?m_LastSendTime = 0;)(\s*\})'
	$ResetBody = [regex]::Match($Controls, '(?s)void CControls::OnReset\(\)\s*\{.*?\n\}')
	if(-not $ResetBody.Success) { throw "Could not find CControls::OnReset body for TAS shutdown." }
if(-not $ResetBody.Value.Contains("g_Config.m_ClHzTestMode = 0;")) {
	$OnResetMatch = [regex]::Matches($Controls, $OnResetPattern)
	if($OnResetMatch.Count -ne 1) { throw "Expected one CControls::OnReset body for TAS shutdown." }
	$ResetLines = @'
	m_HzTasRecording = false;
	m_HzTasPlayback = false;
	m_HzTasNextFrame = 0;
	g_Config.m_ClHzTestMode = 0;
'@
	$Controls = [regex]::Replace($Controls, $OnResetPattern, { param($m) $m.Groups[1].Value + $NL + $ResetLines + $m.Groups[2].Value }, 1)
}

# Capture once per game tick and replay movement/action fields. Current player flags remain owned by DDNet.
$AssistOld = @'
		// S1ndrom assists are applied after ordinary input collection so they never
		// interfere with keyboard/mouse event bookkeeping.
		ApplyS1ndromAimingAndAled(g_Config.m_ClDummy);
		ApplyS1ndromMovementAssist(g_Config.m_ClDummy);
'@
$AssistNew = @'
		// TAS playback is visible and test-mode gated. It replaces only this client's input fields.
		const int HzTasTick = Client()->GameTick(g_Config.m_ClDummy);
		if(!g_Config.m_ClHzTestMode)
		{
			m_HzTasRecording = false;
			m_HzTasPlayback = false;
		}
		if(m_HzTasPlayback && g_Config.m_ClHzTestMode)
		{
			if(HzTasTick != m_HzTasLastPlaybackTick)
			{
				m_HzTasLastPlaybackTick = HzTasTick;
				if(m_HzTasNextFrame < (int)m_vHzTasFrames.size())
				{
					const CNetObj_PlayerInput &Frame = m_vHzTasFrames[m_HzTasNextFrame++];
					m_aInputData[g_Config.m_ClDummy].m_Direction = Frame.m_Direction;
					m_aInputData[g_Config.m_ClDummy].m_Jump = Frame.m_Jump;
					m_aInputData[g_Config.m_ClDummy].m_Hook = Frame.m_Hook;
					m_aInputData[g_Config.m_ClDummy].m_Fire = Frame.m_Fire;
					m_aInputData[g_Config.m_ClDummy].m_WantedWeapon = Frame.m_WantedWeapon;
					m_aInputData[g_Config.m_ClDummy].m_NextWeapon = Frame.m_NextWeapon;
					m_aInputData[g_Config.m_ClDummy].m_PrevWeapon = Frame.m_PrevWeapon;
					m_aInputData[g_Config.m_ClDummy].m_TargetX = Frame.m_TargetX;
					m_aInputData[g_Config.m_ClDummy].m_TargetY = Frame.m_TargetY;
				}
				else
					m_HzTasPlayback = false;
			}
		}
		else
		{
			// Existing manual controls and assists stay active outside TAS playback.
			ApplyS1ndromAimingAndAled(g_Config.m_ClDummy);
			ApplyS1ndromMovementAssist(g_Config.m_ClDummy);
		}
		if(m_HzTasRecording && g_Config.m_ClHzTestMode && HzTasTick != m_HzTasLastRecordTick)
		{
			m_HzTasLastRecordTick = HzTasTick;
			m_vHzTasFrames.push_back(m_aInputData[g_Config.m_ClDummy]);
			if(m_vHzTasFrames.size() >= 3000)
			{
				m_HzTasRecording = false;
				GameClient()->Echo(Localize("HZ TAS recording reached the 60 second limit"));
			}
		}
'@
if($Controls.Contains($AssistOld)) {
	$Controls = Replace-Once $Controls $AssistOld $AssistNew "TAS input capture and playback"
} elseif(-not $Controls.Contains("TAS playback is visible and test-mode gated")) {
	$AssistPairPattern = '(?m)^([ \t]*)ApplyS1ndromAimingAndAled\(g_Config\.m_ClDummy\);\r?\n\1ApplyS1ndromMovementAssist\(g_Config\.m_ClDummy\);'
	$AssistPairMatches = [regex]::Matches($Controls, $AssistPairPattern)
	if($AssistPairMatches.Count -ne 1) { throw "Could not find one TAS input insertion point after S1ndrom assists." }
	$AssistIndent = $AssistPairMatches[0].Groups[1].Value
	$AssistNewAtIndent = [regex]::Replace($AssistNew, '(?m)^\t\t', $AssistIndent)
	$Controls = Replace-Once $Controls $AssistPairMatches[0].Value $AssistNewAtIndent "TAS input capture and playback"
}

# Draw a local predicted Tee path and a collision-limited grenade arc. These render only; neither changes input.
if(-not $Controls.Contains("void CControls::RenderS1ndromTrajectory()")) {
	$Trajectory = @'
void CControls::RenderS1ndromTrajectory()
{
	if((Client()->State() != IClient::STATE_ONLINE && Client()->State() != IClient::STATE_DEMOPLAYBACK) ||
		!GameClient()->m_Snap.m_pLocalCharacter || GameClient()->m_Snap.m_SpecInfo.m_Active)
		return;

	const int Dummy = g_Config.m_ClDummy;
	const int LocalId = GameClient()->m_Snap.m_LocalClientId;
	const vec2 Origin = GameClient()->m_PredictedChar.m_Pos;
	if(g_Config.m_ClHzTrajectory && LocalId >= 0 && LocalId < MAX_CLIENTS)
	{
		CCharacterCore SimulatedCore = GameClient()->m_PredictedChar;
		CWorldCore SimulatedWorld = GameClient()->m_PredictedWorld.m_Core;
		CTeamsCore SimulatedTeams = GameClient()->m_PredictedWorld.m_Teams;
		SimulatedWorld.m_apCharacters[LocalId] = &SimulatedCore;
		SimulatedWorld.m_pPrng = nullptr;
		SimulatedCore.SetCoreWorld(&SimulatedWorld, Collision(), &SimulatedTeams);
		SimulatedCore.SetAntiPingInterfereCallback([](int, bool) {});
		CNetObj_PlayerInput SimInput = m_aInputData[Dummy];
		SimInput.m_Fire = 0;
		SimInput.m_WantedWeapon = 0;
		SimInput.m_NextWeapon = 0;
		SimInput.m_PrevWeapon = 0;
		SimulatedCore.m_Input = SimInput;
		static std::vector<IGraphics::CLineItem> vLines;
		vLines.clear();
		vLines.reserve(32);
		for(int Tick = 0; Tick < 32; ++Tick)
		{
			const vec2 Previous = SimulatedCore.m_Pos;
			SimulatedCore.Tick(true, false);
			SimulatedCore.Move();
			if(distance(Previous, SimulatedCore.m_Pos) > 0.05f)
				vLines.emplace_back(Previous, SimulatedCore.m_Pos);
		}
		if(!vLines.empty())
		{
			Graphics()->LinesBegin();
			Graphics()->SetColor(ColorRGBA(0.12f, 0.95f, 0.78f, 0.82f));
			Graphics()->LinesDraw(vLines.data(), vLines.size());
			Graphics()->LinesEnd();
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
			static std::vector<IGraphics::CLineItem> vLines;
			vLines.clear();
			vLines.reserve(75);
			const float TickSpeed = (float)Client()->GameTickSpeed();
			for(int Tick = 1; Tick <= 75; ++Tick)
			{
				const float Time = Tick / TickSpeed;
				const vec2 Position = CalcPos(Start, Direction, pTuning->m_GrenadeCurvature, pTuning->m_GrenadeSpeed, Time);
				vec2 CollisionPos;
				vec2 BeforeCollisionPos;
				if(Collision()->IntersectLine(Previous, Position, &CollisionPos, &BeforeCollisionPos) != 0)
				{
					vLines.emplace_back(Previous, CollisionPos);
					break;
				}
				vLines.emplace_back(Previous, Position);
				Previous = Position;
			}
			if(!vLines.empty())
			{
				Graphics()->LinesBegin();
				Graphics()->SetColor(ColorRGBA(1.0f, 0.72f, 0.20f, 0.9f));
				Graphics()->LinesDraw(vLines.data(), vLines.size());
				Graphics()->LinesEnd();
			}
		}
	}
	Graphics()->SetColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
}

'@
	$RenderAnchor = "int CControls::SnapInput(int *pData)"
	$Controls = Replace-Once $Controls $RenderAnchor ($Trajectory + $NL + $RenderAnchor) "trajectory renderer implementation"
}
Write-Utf8 $ControlsPath $Controls

$PlayersPath = Join-Path $Root "src/game/client/components/players.cpp"
$Players = Read-Utf8 $PlayersPath
if(-not $Players.Contains("m_Controls.RenderS1ndromTrajectory();")) {
	$Players = Replace-Once $Players "GameClient()->m_Controls.RenderS1ndromFov();" ("GameClient()->m_Controls.RenderS1ndromFov();" + $NL + [char]9 + "GameClient()->m_Controls.RenderS1ndromTrajectory();") "trajectory render call"
	Write-Utf8 $PlayersPath $Players
}

# Support older generated S1ndrom menus and the expanded bind helper in this overlay branch.
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$Settings = Read-Utf8 $SettingsPath
if($Settings.Contains("static CButtonContainer s_aBindReaders[6];")) {
	$Settings = Replace-Once $Settings "static CButtonContainer s_aBindReaders[6];" "static CButtonContainer s_aBindReaders[18];" "bind reader capacity"
	$Settings = Replace-Once $Settings "static CButtonContainer s_aBindClear[6];" "static CButtonContainer s_aBindClear[18];" "bind clear capacity"
	$Settings = Replace-Once $Settings @'
	static CBindSlot s_aBinds[6] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
'@ @'
	static CBindSlot s_aBinds[18] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
'@ "bind slot capacity"
	$Settings = Replace-Once $Settings "const char *apCommands[6] = {" "const char *apCommands[18] = {" "bind command capacity"
	$Settings = Replace-Once $Settings @'
			"toggle cl_auto_aled",
			"+toggle cl_dummy_hammer 1 0"};
		for(int i = 0; i < 6; ++i)
'@ @'
			"toggle cl_auto_aled",
			"+toggle cl_dummy_hammer 1 0",
			"toggle cl_hz_trajectory",
			"toggle cl_hz_grenade_trajectory",
			"toggle cl_hz_test_mode",
			"hz_tas_record",
			"hz_tas_play",
			"hz_tas_stop",
			"toggle cl_s1ndrom_visual_outline",
			"toggle cl_s1ndrom_visual_halo",
			"toggle cl_s1ndrom_visual_tracers",
			"toggle cl_s1ndrom_visual_freeze_tiles",
			"toggle cl_s1ndrom_visual_deep_freeze_tiles",
			"toggle cl_s1ndrom_visual_teleport_tiles"};
		for(int i = 0; i < 18; ++i)
'@ "HZ bind command list"
	$Settings = Replace-Once $Settings "if(Index < 0 || Index >= 6)" "if(Index < 0 || Index >= 18)" "bind index limit"
	Write-Utf8 $SettingsPath $Settings
} elseif(-not $Settings.Contains('const char *apCommands[18]')) {
	throw "Expected the HZ bind helper to support 18 commands."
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
