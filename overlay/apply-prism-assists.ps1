$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$NL = [string][char]10
$CRLF = [string][char]13 + $NL

function Read-Utf8([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace($CRLF, $NL)
}
function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path.Replace("\", "/"), $Text.Replace($CRLF, $NL), [Text.UTF8Encoding]::new($false))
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

# Add bounded prediction settings without changing the existing S1ndrom option names.
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$Config = Read-Utf8 $ConfigPath
$AvoidAnchor = 'MACRO_CONFIG_INT(ClAvoidFreeze, cl_avoid_freeze, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Predict movement and brake before entering freeze tiles")'
if(-not $Config.Contains("ClAvoidFreezeHorizon")) {
    $Config = Replace-Once $Config $AvoidAnchor ($AvoidAnchor + $NL + 'MACRO_CONFIG_INT(ClAvoidFreezeHorizon, cl_avoid_freeze_horizon, 12, 4, 24, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Number of future ticks checked by Avoid Freeze")') "Avoid Freeze config anchor"
}
$HookFovAnchor = 'MACRO_CONFIG_INT(ClHookAimFov, cl_hook_aim_fov, 40, 5, 180, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Angle of the S1ndrom aim sector in degrees")'
$HookSettings = @'
MACRO_CONFIG_INT(ClHookAimStrength, cl_hook_aim_strength, 35, 1, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Strength of Hook Assist aim correction")
MACRO_CONFIG_INT(ClHookAimPrediction, cl_hook_aim_prediction, 3, 0, 12, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Target movement prediction lead in ticks")
'@
if(-not $Config.Contains("ClHookAimStrength")) {
    $Config = Replace-Once $Config $HookFovAnchor ($HookFovAnchor + $NL + $HookSettings.TrimEnd()) "Hook Assist settings anchor"
}
Write-Utf8 $ConfigPath $Config

$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$Header = Read-Utf8 $ControlsHeaderPath
$StateAnchor = '	bool m_aS1ndromPixelWalkSuppress[NUM_DUMMIES]{};'
$StateAddition = @'
	int m_S1ndromHookAimTarget = -1;
	vec2 m_S1ndromHookAimOutput = vec2(0.0f, 0.0f);
	vec2 m_S1ndromHookAimManual = vec2(0.0f, 0.0f);
	bool m_aS1ndromAvoidHookOwned[NUM_DUMMIES]{};
	int m_aS1ndromAvoidHookTicks[NUM_DUMMIES]{};
	vec2 m_aS1ndromAvoidHookPoint[NUM_DUMMIES]{};
'@
if(-not $Header.Contains("m_S1ndromHookAimTarget")) {
    $Header = Replace-Once $Header $StateAnchor ($StateAnchor + $NL + $StateAddition.TrimEnd()) "S1ndrom Assist state anchor"
    Write-Utf8 $ControlsHeaderPath $Header
}

$ControlsPath = Join-Path $Root "src/game/client/components/controls.cpp"
$Controls = Read-Utf8 $ControlsPath

# Clear state on input reset; do not allow an owned hook to survive a client reset.
if(-not $Controls.Contains("m_aS1ndromAvoidHookOwned[Dummy] = false;")) {
    $ResetAnchor = '	m_aS1ndromPixelWalkSuppress[Dummy] = false;'
    $ResetAddition = @'
	m_S1ndromHookAimTarget = -1;
	m_S1ndromHookAimOutput = vec2(0.0f, 0.0f);
	m_S1ndromHookAimManual = vec2(0.0f, 0.0f);
	m_aS1ndromAvoidHookOwned[Dummy] = false;
	m_aS1ndromAvoidHookTicks[Dummy] = 0;
	m_aS1ndromAvoidHookPoint[Dummy] = vec2(0.0f, 0.0f);
'@
    $Controls = Replace-Once $Controls $ResetAnchor ($ResetAnchor + $NL + $ResetAddition.TrimEnd()) "S1ndrom reset state"
}

# Replace the basic one-step target snap with prediction, target retention and bounded smoothing.
$HookMarker = "// Hook aim is an assist"
$HookStart = $Controls.IndexOf($HookMarker, [StringComparison]::Ordinal)
$HookEnd = $Controls.IndexOf("if(!g_Config.m_ClAutoAled)", $HookStart, [StringComparison]::Ordinal)
if($HookStart -lt 0 -or $HookEnd -lt $HookStart) {
    throw "Could not locate the existing Hook Aim block."
}
$HookStart = $Controls.LastIndexOf($NL, $HookStart) + $NL.Length
$HookCode = @'
	// Hook Assist only adjusts an outgoing hook that the player is already holding.
	if(g_Config.m_ClHookAim && Input.m_Hook)
	{
		vec2 ManualAim((float)Input.m_TargetX, (float)Input.m_TargetY);
		if(length(ManualAim) < 0.001f)
			ManualAim = vec2(1.0f, 0.0f);

		const float HookRange = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy])->m_HookLength;
		const float FovRadians = std::clamp((float)g_Config.m_ClHookAimFov, 5.0f, 180.0f) * pi / 180.0f;
		const float LeadTicks = (float)std::clamp(g_Config.m_ClHookAimPrediction, 0, 12);
		const float Strength = std::clamp((float)g_Config.m_ClHookAimStrength / 100.0f, 0.0f, 1.0f);

		int BestTarget = -1;
		float BestScore = 1000000.0f;
		float PreviousScore = 1000000.0f;
		vec2 BestPosition(0.0f, 0.0f);
		vec2 PreviousPosition(0.0f, 0.0f);
		const vec2 ManualDirection = normalize(ManualAim);

		for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)
		{
			if(ClientId == LocalId || !GameClient()->m_aClients[ClientId].m_Active ||
				!GameClient()->m_Teams.CanKeepHook(LocalId, ClientId))
				continue;

			const auto &Target = GameClient()->m_aClients[ClientId].m_Predicted;
			const vec2 PredictedPosition = Target.m_Pos + Target.m_Vel * LeadTicks;
			const vec2 Delta = PredictedPosition - LocalPos;
			const float TargetDistance = length(Delta);
			if(TargetDistance < 1.0f || TargetDistance > HookRange)
				continue;

			const vec2 Direction = Delta / TargetDistance;
			const float Dot = std::clamp(dot(ManualDirection, Direction), -1.0f, 1.0f);
			const float Angle = std::acos(Dot);
			if(Angle > FovRadians * 0.5f)
				continue;

			vec2 CollisionPosition;
			vec2 BeforeCollisionPosition;
			if(Collision()->IntersectLine(LocalPos, PredictedPosition, &CollisionPosition, &BeforeCollisionPosition) != 0)
				continue;

			const float Score = Angle * 500.0f + TargetDistance * 0.01f;
			if(Score < BestScore)
			{
				BestScore = Score;
				BestTarget = ClientId;
				BestPosition = PredictedPosition;
			}
			if(ClientId == m_S1ndromHookAimTarget)
			{
				PreviousScore = Score;
				PreviousPosition = PredictedPosition;
			}
		}

		// Keep the previous eligible target while its score remains competitive.
		if(m_S1ndromHookAimTarget >= 0 && PreviousScore < 1000000.0f &&
			BestTarget >= 0 && PreviousScore <= BestScore / 0.82f)
		{
			BestTarget = m_S1ndromHookAimTarget;
			BestPosition = PreviousPosition;
		}

		if(BestTarget >= 0)
		{
			const bool SameTarget = BestTarget == m_S1ndromHookAimTarget;
			const vec2 BaseAim = SameTarget ?
				m_S1ndromHookAimOutput + ManualAim - m_S1ndromHookAimManual : ManualAim;
			const vec2 DesiredAim = BestPosition - LocalPos;
			const float CurrentAngle = std::atan2(BaseAim.y, BaseAim.x);
			const float DesiredAngle = std::atan2(DesiredAim.y, DesiredAim.x);
			const float AngleDelta = std::atan2(std::sin(DesiredAngle - CurrentAngle), std::cos(DesiredAngle - CurrentAngle));
			const float MaxStep = FovRadians * 0.25f;
			const float Step = std::clamp(AngleDelta * Strength, -MaxStep, MaxStep);
			const float Magnitude = length(BaseAim) + (length(DesiredAim) - length(BaseAim)) * Strength;
			const vec2 CorrectedAim(std::cos(CurrentAngle + Step) * Magnitude, std::sin(CurrentAngle + Step) * Magnitude);

			m_S1ndromHookAimTarget = BestTarget;
			m_S1ndromHookAimOutput = CorrectedAim;
			m_S1ndromHookAimManual = ManualAim;
			Input.m_TargetX = round_to_int(CorrectedAim.x);
			Input.m_TargetY = round_to_int(CorrectedAim.y);
			if(Input.m_TargetX == 0 && Input.m_TargetY == 0)
				Input.m_TargetX = 1;
		}
		else
		{
			m_S1ndromHookAimTarget = -1;
			m_S1ndromHookAimOutput = ManualAim;
			m_S1ndromHookAimManual = ManualAim;
		}
	}
	else
	{
		m_S1ndromHookAimTarget = -1;
		m_S1ndromHookAimOutput = vec2(0.0f, 0.0f);
		m_S1ndromHookAimManual = vec2(0.0f, 0.0f);
	}

'@
$Controls = $Controls.Substring(0, $HookStart) + $HookCode.TrimEnd() + $NL + $NL + $Controls.Substring($HookEnd)

# Replace the stop/reverse-only Avoid Freeze block with bounded candidate prediction.
$AvoidMarker = "if(g_Config.m_ClAvoidFreeze && HasLocalCharacter &&"
$AvoidStart = $Controls.IndexOf($AvoidMarker, [StringComparison]::Ordinal)
# The Avoid Freeze helper ends immediately before SnapInput. Keep the helper's
# closing brace explicit instead of relying on the PixelWalk block as a sentinel.
$PixelMarker = "int CControls::SnapInput("
$AvoidEnd = $Controls.IndexOf($PixelMarker, $AvoidStart, [StringComparison]::Ordinal)
if($AvoidStart -lt 0 -or $AvoidEnd -lt $AvoidStart) {
    Write-Host "Avoid marker position: $AvoidStart; PixelWalk marker position: $AvoidEnd"
    $DebugLines = $Controls -split "`n"
    for($i = 0; $i -lt $DebugLines.Length; $i++) {
        if($DebugLines[$i].Contains("ClAvoidFreeze") -or $DebugLines[$i].Contains("PixelWalk") -or $DebugLines[$i].Contains("S1ndromMovementAssist")) {
            Write-Host ("CONTROLS {0}: {1}" -f ($i + 1), $DebugLines[$i])
        }
    }
    throw "Could not locate the existing Avoid Freeze block."
}
$AvoidStart = $Controls.LastIndexOf($NL, $AvoidStart) + $NL.Length
$AvoidCode = @'
	if(g_Config.m_ClAvoidFreeze && HasLocalCharacter &&
		!GameClient()->m_PredictedChar.m_Super && !GameClient()->m_PredictedChar.m_Invincible &&
		!GameClient()->m_PredictedChar.m_IsInFreeze &&
		!GameClient()->m_aClients[LocalId].m_DeepFrozen && !GameClient()->m_aClients[LocalId].m_LiveFrozen &&
		GameClient()->m_PredictedChar.m_FreezeEnd <= 0)
	{
		struct SPredictedPath
		{
			int m_Direction = 0;
			bool m_Jump = false;
			bool m_Hook = false;
			bool m_Safe = false;
			bool m_Unknown = false;
			bool m_HookAttached = false;
			int m_FirstHazard = -1;
			float m_Progress = 0.0f;
			vec2 m_HazardPosition = vec2(0.0f, 0.0f);
			vec2 m_EndPosition = vec2(0.0f, 0.0f);
			vec2 m_EndVelocity = vec2(0.0f, 0.0f);
			vec2 m_HookPoint = vec2(0.0f, 0.0f);
		};

		const int PredictionTicks = std::clamp(g_Config.m_ClAvoidFreezeHorizon, 4, 24);
		const vec2 StartPosition = GameClient()->m_PredictedChar.m_Pos;
		const vec2 StartVelocity = GameClient()->m_PredictedChar.m_Vel;
		const bool PhysicalHookPressed = Input.m_Hook != 0;
		if(PhysicalHookPressed)
		{
			m_aS1ndromAvoidHookOwned[Dummy] = false;
			m_aS1ndromAvoidHookTicks[Dummy] = 0;
		}
		int TravelDirection = Input.m_Direction;
		if(TravelDirection == 0 && std::abs(StartVelocity.x) > 1.0f)
			TravelDirection = StartVelocity.x > 0.0f ? 1 : -1;
		if(TravelDirection == 0)
			TravelDirection = StartVelocity.x < 0.0f ? -1 : 1;

		auto PredictPath = [&](int Direction, bool Jump, bool UseHook, vec2 HookPoint) {
			SPredictedPath Path;
			Path.m_Direction = Direction;
			Path.m_Jump = Jump;
			Path.m_Hook = UseHook;
			Path.m_HookPoint = HookPoint;

			CCharacterCore SimulatedCore = GameClient()->m_PredictedChar;
			CWorldCore SimulatedWorld = GameClient()->m_PredictedWorld.m_Core;
			CTeamsCore SimulatedTeams = GameClient()->m_PredictedWorld.m_Teams;
			SimulatedWorld.m_apCharacters[LocalId] = &SimulatedCore;
			SimulatedWorld.m_pPrng = nullptr;
			SimulatedCore.SetCoreWorld(&SimulatedWorld, Collision(), &SimulatedTeams);
			SimulatedCore.SetAntiPingInterfereCallback([](int, bool) {});

			for(int Tick = 1; Tick <= PredictionTicks; ++Tick)
			{
				CNetObj_PlayerInput SimulatedInput = Input;
				SimulatedInput.m_Direction = Direction;
				SimulatedInput.m_Jump = Input.m_Jump || (Jump && Tick == 1) ? 1 : 0;
				if(UseHook && Tick <= 6)
				{
					SimulatedInput.m_Hook = 1;
					const vec2 HookAim = HookPoint - SimulatedCore.m_Pos;
					SimulatedInput.m_TargetX = round_to_int(HookAim.x);
					SimulatedInput.m_TargetY = round_to_int(HookAim.y);
				}
				else if(UseHook)
				{
					SimulatedInput.m_Hook = 0;
				}
				SimulatedCore.m_Input = SimulatedInput;

				const vec2 PreviousPosition = SimulatedCore.m_Pos;
				SimulatedCore.Tick(true, false);
				SimulatedCore.Move();
				SimulatedCore.Quantize();

				if(UseHook && SimulatedCore.m_HookState == HOOK_GRABBED && SimulatedCore.HookedPlayer() == -1)
					Path.m_HookAttached = true;

				const float TravelDistance = distance(PreviousPosition, SimulatedCore.m_Pos);
				const int Samples = std::max(1, (int)std::ceil(TravelDistance / 4.0f));
				for(int Sample = 1; Sample <= Samples; ++Sample)
				{
					const vec2 SamplePosition = PreviousPosition + (SimulatedCore.m_Pos - PreviousPosition) * (Sample / (float)Samples);
					const int MapIndex = Collision()->GetPureMapIndex(SamplePosition);
					if(MapIndex < 0)
					{
						Path.m_Unknown = true;
						break;
					}

					const int GameTile = Collision()->GetTileIndex(MapIndex);
					const int FrontTile = Collision()->GetFrontTileIndex(MapIndex);
					if(GameTile == TILE_DEATH || FrontTile == TILE_DEATH ||
						GameTile == TILE_DFREEZE || FrontTile == TILE_DFREEZE)
					{
						Path.m_FirstHazard = Tick;
						Path.m_HazardPosition = SamplePosition;
						break;
					}

					if(Collision()->IsTeleport(MapIndex) || Collision()->IsEvilTeleport(MapIndex) ||
						Collision()->IsSpeedup(MapIndex) || Collision()->IsTune(MapIndex))
					{
						Path.m_Unknown = true;
						break;
					}

					const int FreezeIndex = GetS1ndromFreezeTileIndex(LocalId, SamplePosition);
					if(FreezeIndex >= 0)
					{
						const int MapWidth = Collision()->GetWidth();
						if(MapWidth > 0)
						{
							const int TileX = FreezeIndex % MapWidth;
							const int TileY = FreezeIndex / MapWidth;
							const float LocalX = SamplePosition.x - TileX * 32.0f;
							const float LocalY = SamplePosition.y - TileY * 32.0f;
							const vec2 Movement = SimulatedCore.m_Pos - PreviousPosition;
							const float Penetration = std::abs(Movement.x) >= std::abs(Movement.y) ?
								(Movement.x >= 0.0f ? LocalX : 32.0f - LocalX) :
								(Movement.y >= 0.0f ? LocalY : 32.0f - LocalY);
							if(Penetration >= 15.0f)
							{
								Path.m_FirstHazard = Tick;
								Path.m_HazardPosition = SamplePosition;
								break;
							}
						}
					}

					const float CornerRadius = CCharacterCore::PhysicalSize() / 3.0f;
					for(float OffsetX : {-CornerRadius, CornerRadius})
					{
						for(float OffsetY : {-CornerRadius, CornerRadius})
						{
							const int CornerIndex = Collision()->GetPureMapIndex(SamplePosition + vec2(OffsetX, OffsetY));
							if(CornerIndex >= 0 &&
								(Collision()->GetTileIndex(CornerIndex) == TILE_DEATH ||
								 Collision()->GetFrontTileIndex(CornerIndex) == TILE_DEATH))
							{
								Path.m_FirstHazard = Tick;
								Path.m_HazardPosition = SamplePosition;
								break;
							}
						}
						if(Path.m_FirstHazard >= 0)
							break;
					}
					if(Path.m_FirstHazard >= 0 || Path.m_Unknown)
						break;
				}

				if(Path.m_FirstHazard >= 0 || Path.m_Unknown)
					break;
			}

			Path.m_EndPosition = SimulatedCore.m_Pos;
			Path.m_EndVelocity = SimulatedCore.m_Vel;
			Path.m_Safe = Path.m_FirstHazard < 0 && !Path.m_Unknown;
			Path.m_Progress = TravelDirection != 0 ?
				(Path.m_EndPosition.x - StartPosition.x) * TravelDirection :
				-Path.m_EndVelocity.y;
			return Path;
		};

		const SPredictedPath BasePath = PredictPath(Input.m_Direction, Input.m_Jump != 0, false, vec2(0.0f, 0.0f));
		if(!BasePath.m_Safe && !BasePath.m_Unknown)
		{
			const float ImpactProgress = TravelDirection != 0 ?
				(BasePath.m_HazardPosition.x - StartPosition.x) * TravelDirection : 0.0f;
			const int OriginalDirection = Input.m_Direction;
			const bool OriginalJump = Input.m_Jump != 0;
			SPredictedPath BestPath;
			bool HasSafePath = false;
			bool BestPreservesRoute = false;
			int BestCost = 1000000;

			auto ConsiderPath = [&](const SPredictedPath &Candidate) {
				if(!Candidate.m_Safe || (Candidate.m_Hook && !Candidate.m_HookAttached))
					return;

				const bool PreservesRoute = TravelDirection != 0 &&
					Candidate.m_Direction * TravelDirection >= 0 &&
					Candidate.m_Progress > ImpactProgress + 4.0f &&
					Candidate.m_EndVelocity.x * TravelDirection >= -0.5f;
				const int Cost = (Candidate.m_Direction == OriginalDirection ? 0 :
					Candidate.m_Direction == 0 ? 3 :
					Candidate.m_Direction == -OriginalDirection ? 5 : 4) +
					(Candidate.m_Jump != OriginalJump ? 1 : 0) + (Candidate.m_Hook ? 2 : 0);

				if(!HasSafePath || (PreservesRoute && !BestPreservesRoute) ||
					(PreservesRoute == BestPreservesRoute &&
						(Candidate.m_Progress > BestPath.m_Progress + 16.0f ||
						 (std::abs(Candidate.m_Progress - BestPath.m_Progress) <= 16.0f && Cost < BestCost))))
				{
					BestPath = Candidate;
					BestCost = Cost;
					BestPreservesRoute = PreservesRoute;
					HasSafePath = true;
				}
			};

			for(int Direction : {-1, 0, 1})
			{
				for(int JumpChoice = 0; JumpChoice <= (OriginalJump ? 0 : 1); ++JumpChoice)
				{
					const bool Jump = OriginalJump || JumpChoice != 0;
					ConsiderPath(PredictPath(Direction, Jump, false, vec2(0.0f, 0.0f)));
				}
			}

			// Only search for an automatic recovery hook if ordinary movement and jump candidates fail.
			if(!HasSafePath && !PhysicalHookPressed && !m_aS1ndromAvoidHookOwned[Dummy])
			{
				const float HookLength = GameClient()->GetTuning(GameClient()->m_aLocalTuneZone[Dummy])->m_HookLength;
				const float Angles[] = {0.0f, -pi / 6.0f, pi / 6.0f, -pi / 3.0f, pi / 3.0f,
					-pi / 2.0f, pi / 2.0f, -2.0f * pi / 3.0f, 2.0f * pi / 3.0f, pi};
				vec2 HookPoints[6]{};
				int HookPointCount = 0;

				for(float Angle : Angles)
				{
					if(HookPointCount >= 6)
						break;
					const vec2 Ray(std::cos(Angle) * TravelDirection, std::sin(Angle));
					vec2 HitPosition;
					vec2 BeforeHitPosition;
					int TeleNumber = 0;
					const int Tile = Collision()->IntersectLineTeleHook(StartPosition,
						StartPosition + Ray * HookLength, &HitPosition, &BeforeHitPosition, &TeleNumber);
					if(Tile != TILE_SOLID || TeleNumber != 0 || distance(StartPosition, HitPosition) < 48.0f)
						continue;

					bool Duplicate = false;
					for(int i = 0; i < HookPointCount; ++i)
						if(distance(HookPoints[i], HitPosition) < 20.0f)
							Duplicate = true;
					if(Duplicate)
						continue;

					HookPoints[HookPointCount++] = HitPosition;
				}

				for(int i = 0; i < HookPointCount; ++i)
				{
					SPredictedPath Candidate = PredictPath(OriginalDirection, OriginalJump, true, HookPoints[i]);
					if(Candidate.m_HookAttached)
						ConsiderPath(Candidate);
				}
			}

			if(HasSafePath)
			{
				Input.m_Direction = BestPath.m_Direction;
				if(!OriginalJump && BestPath.m_Jump)
					Input.m_Jump = 1;
				if(BestPath.m_Hook)
				{
					Input.m_Hook = 1;
					const vec2 HookAim = BestPath.m_HookPoint - StartPosition;
					Input.m_TargetX = round_to_int(HookAim.x);
					Input.m_TargetY = round_to_int(HookAim.y);
					m_aS1ndromAvoidHookOwned[Dummy] = true;
					m_aS1ndromAvoidHookTicks[Dummy] = 5;
					m_aS1ndromAvoidHookPoint[Dummy] = BestPath.m_HookPoint;
				}
			}
			else
			{
				// No safe action was found; choose the option that delays impact most.
				SPredictedPath BestDelay;
				bool HasDelay = false;
				int DelayCost = 1000000;
				for(int Direction : {-1, 0, 1})
				{
					const SPredictedPath Candidate = PredictPath(Direction, OriginalJump, false, vec2(0.0f, 0.0f));
					if(Candidate.m_Unknown)
						continue;
					const int Cost = Direction == OriginalDirection ? 0 : Direction == 0 ? 3 : 5;
					const int CandidateTick = Candidate.m_FirstHazard < 0 ? PredictionTicks + 1 : Candidate.m_FirstHazard;
					const int BestTick = !HasDelay ? -1 : (BestDelay.m_FirstHazard < 0 ? PredictionTicks + 1 : BestDelay.m_FirstHazard);
					if(!HasDelay || CandidateTick > BestTick || (CandidateTick == BestTick && Cost < DelayCost))
					{
						BestDelay = Candidate;
						DelayCost = Cost;
						HasDelay = true;
					}
				}
				if(HasDelay)
					Input.m_Direction = BestDelay.m_Direction;
			}
		}

		// An Avoid Freeze hook has exclusive ownership for a short bounded pulse.
		// Physical hook input always wins and cancels any synthetic ownership.
		if(PhysicalHookPressed)
		{
			m_aS1ndromAvoidHookOwned[Dummy] = false;
			m_aS1ndromAvoidHookTicks[Dummy] = 0;
		}
		else if(m_aS1ndromAvoidHookOwned[Dummy])
		{
			if(m_aS1ndromAvoidHookTicks[Dummy] > 0)
			{
				Input.m_Hook = 1;
				const vec2 HookAim = m_aS1ndromAvoidHookPoint[Dummy] - GameClient()->m_PredictedChar.m_Pos;
				Input.m_TargetX = round_to_int(HookAim.x);
				Input.m_TargetY = round_to_int(HookAim.y);
				--m_aS1ndromAvoidHookTicks[Dummy];
			}
			else
			{
				Input.m_Hook = 0;
				m_aS1ndromAvoidHookOwned[Dummy] = false;
				m_aS1ndromAvoidHookPoint[Dummy] = vec2(0.0f, 0.0f);
			}
		}
	}
	else
	{
		m_aS1ndromAvoidHookOwned[Dummy] = false;
		m_aS1ndromAvoidHookTicks[Dummy] = 0;
		m_aS1ndromAvoidHookPoint[Dummy] = vec2(0.0f, 0.0f);
	}
'@
$Controls = $Controls.Substring(0, $AvoidStart) + $AvoidCode.TrimEnd() + $NL + "}" + $NL + $NL + $Controls.Substring($AvoidEnd)
Write-Utf8 $ControlsPath $Controls

# Expose the new controls in the existing S1ndrom settings page.
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$Settings = Read-Utf8 $SettingsPath
$HammerAnchor = @'
	MainView.HSplitTop(26.0f, &Row, &MainView);
	Row.VSplitLeft(180.0f, &Label, &Control);
	Ui()->DoLabel(&Label, Localize("Dummy hammer interval"), 14.0f, TEXTALIGN_ML);
'@
$AssistSettings = @'
	if(g_Config.m_ClAvoidFreeze)
	{
		MainView.HSplitTop(26.0f, &Row, &MainView);
		Row.VSplitLeft(180.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Avoid horizon"), 14.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClAvoidFreezeHorizon, &g_Config.m_ClAvoidFreezeHorizon, &Control, "", 4, 24, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
	}

	if(g_Config.m_ClHookAim)
	{
		MainView.HSplitTop(26.0f, &Row, &MainView);
		Row.VSplitLeft(180.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Hook Assist strength"), 14.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimStrength, &g_Config.m_ClHookAimStrength, &Control, "", 1, 100, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "%");

		MainView.HSplitTop(26.0f, &Row, &MainView);
		Row.VSplitLeft(180.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Hook target lead"), 14.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimPrediction, &g_Config.m_ClHookAimPrediction, &Control, "", 0, 12, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
	}

'@
if(-not $Settings.Contains("Hook Assist strength")) {
    $HookFovUiAnchor = 'DrawSlider(&g_Config.m_ClHookAimFov, "FOV angle", 5, 180, "°");'
    $AvoidBindUiAnchor = 'DrawBind(3, "Avoid Freeze key", "toggle cl_avoid_freeze");'
    if($Settings.Contains($HookFovUiAnchor) -and $Settings.Contains($AvoidBindUiAnchor)) {
        $HookUiAddition = @'
		DrawSlider(&g_Config.m_ClHookAimStrength, "Hook Assist strength", 1, 100, "%");
		DrawSlider(&g_Config.m_ClHookAimPrediction, "Hook target lead", 0, 12, Localize("ticks"));
'@
        $AvoidUiAddition = @'
		DrawSlider(&g_Config.m_ClAvoidFreezeHorizon, "Avoid horizon", 4, 24, Localize("ticks"));
'@
        $Settings = Replace-Once $Settings $HookFovUiAnchor ($HookFovUiAnchor + $NL + $HookUiAddition.TrimEnd()) "Hook Assist Aim tab controls"
        $Settings = Replace-Once $Settings $AvoidBindUiAnchor ($AvoidBindUiAnchor + $NL + $AvoidUiAddition.TrimEnd()) "Avoid Freeze Movement tab controls"
    }
    elseif($Settings.Contains($HammerAnchor)) {
        $Settings = Replace-Once $Settings $HammerAnchor ($AssistSettings + $HammerAnchor) "S1ndrom Assist UI anchor"
    }
    else {
        throw "Could not locate a supported S1ndrom settings layout for Assist controls."
    }
    Write-Utf8 $SettingsPath $Settings
}

Write-Host "Installed the bounded multi-candidate Avoid Freeze predictor and smoothed predictive Hook Assist."
Write-Host "Avoid Freeze evaluates movement/jump options first and only searches a short wall-hook recovery when needed."
Write-Host "Hook Assist only adjusts aim while the physical Hook button is held; it never initiates a hook."
