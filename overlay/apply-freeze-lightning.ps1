$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$PlayersCpp = Join-Path $Root "src/game/client/components/players.cpp"
$SettingsCpp = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$NL = [string][char]10
$CRLF = [string][char]13 + $NL
$Tab = [string][char]9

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

# Saved local freeze-entry effect settings.
$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_COL(ClS1ndromVisualTeleportTilesColor, cl_s1ndrom_visual_teleport_tiles_color, 15466403, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Teleport zone edge stripe color")'
$configExtra = @'
MACRO_CONFIG_INT(ClS1ndromVisualFreezeLightning, cl_s1ndrom_visual_freeze_lightning, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show a lightning strike when the local tee enters freeze")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeLightningColor, cl_s1ndrom_visual_freeze_lightning_color, 16763904, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze-entry lightning color")
MACRO_CONFIG_INT(ClS1ndromVisualFreezeLightningIntensity, cl_s1ndrom_visual_freeze_lightning_intensity, 100, 10, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze-entry lightning brightness")
MACRO_CONFIG_INT(ClS1ndromVisualFreezeLightningDuration, cl_s1ndrom_visual_freeze_lightning_duration, 550, 150, 1200, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze-entry lightning duration in milliseconds")
'@
if(-not $config.Contains("ClS1ndromVisualFreezeLightningColor")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + $configExtra.TrimEnd()) "teleport tile color config anchor"
    Write-Utf8 $ConfigPath $config
}

$players = Read-Utf8 $PlayersCpp
# The effect is a visual reaction to the local character's transition into
# regular/live freeze. It is not a player scanner and does not reveal hidden tees.
$oldGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromTeeAura || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles)"
$newGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles || g_Config.m_ClS1ndromVisualFreezeLightning)"
$players = Replace-Once $players $oldGuard $newGuard "S1ndrom visual renderer guard with map tile effects"

$freezeDetection = @'
// Detect the local tee entering freeze, then play the effect once.
	static bool s_S1ndromWasLocalFrozen = false;
	static double s_S1ndromFreezeLightningStart = -1.0;
	const int S1ndromLocalClientId = GameClient()->m_Snap.m_LocalClientId;
	bool S1ndromLocalFrozen = false;
	if(S1ndromLocalClientId >= 0 && IsPlayerInfoAvailable(S1ndromLocalClientId))
	{
		const auto &LocalCharacter = GameClient()->m_aClients[S1ndromLocalClientId].m_Predicted;
		S1ndromLocalFrozen = LocalCharacter.m_FreezeEnd != 0 || LocalCharacter.m_LiveFrozen;
	}
	const double S1ndromNow = Client()->LocalTime();
	if(S1ndromLocalFrozen && !s_S1ndromWasLocalFrozen)
		s_S1ndromFreezeLightningStart = S1ndromNow;
	s_S1ndromWasLocalFrozen = S1ndromLocalFrozen;
'@
$detectAnchor = $Tab + "ScreenRect.Expand(PlayerBorderBuffer);"
$players = Replace-Once $players $detectAnchor ($detectAnchor + $NL + $freezeDetection.TrimEnd()) "ScreenRect expansion in CPlayers::OnRender"

$lightningRender = @'
// S1ndrom realistic freeze-entry lightning: animated branching discharge,
// layered glow, bright core, ground impact ring and short sparks.
		if(g_Config.m_ClS1ndromVisualFreezeLightning && S1ndromLocalClientId >= 0 && s_S1ndromFreezeLightningStart >= 0.0)
		{
			const float Duration = g_Config.m_ClS1ndromVisualFreezeLightningDuration / 1000.0f;
			const float Age = (float)(Client()->LocalTime() - s_S1ndromFreezeLightningStart);
			if(Duration > 0.0f && Age >= 0.0f && Age <= Duration)
			{
				const vec2 Pos = GameClient()->m_aClients[S1ndromLocalClientId].m_RenderPos;
				if(ScreenRect.Inside(Pos))
				{
					const float Progress = std::clamp(Age / Duration, 0.0f, 1.0f);
					const float Fade = 1.0f - Progress;
					const float Strength = std::clamp(g_Config.m_ClS1ndromVisualFreezeLightningIntensity / 100.0f, 0.1f, 1.0f);
					const ColorRGBA BoltColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeLightningColor));

					constexpr int MainSegments = 10;
					vec2 MainPoints[MainSegments + 1];
					IGraphics::CLineItem Lightning[32];
					int LightningCount = 0;
					for(int Segment = 0; Segment <= MainSegments; ++Segment)
					{
						const float T = (float)Segment / (float)MainSegments;
						const float Envelope = std::sin(pi * T);
						const float Drift =
							std::sin(Age * 31.0f + Segment * 2.71f) * 10.0f * Envelope +
							std::sin(Age * 17.0f - Segment * 4.13f) * 4.5f * Envelope;
						MainPoints[Segment] = Pos + vec2(Drift, -164.0f + 150.0f * T);
						if(Segment > 0)
							Lightning[LightningCount++] = IGraphics::CLineItem(MainPoints[Segment - 1], MainPoints[Segment]);
					}

					for(int Branch = 2; Branch <= 8; Branch += 2)
					{
						const float Side = (Branch % 4 == 0) ? -1.0f : 1.0f;
						const vec2 Root = MainPoints[Branch];
						const vec2 Fork = Root + vec2(Side * (12.0f + 3.0f * std::sin(Age * 29.0f + Branch)), -3.0f);
						const vec2 Tip = Fork + vec2(Side * (13.0f + 4.0f * std::sin(Age * 23.0f + Branch * 2.0f)), 11.0f);
						Lightning[LightningCount++] = IGraphics::CLineItem(Root, Fork);
						Lightning[LightningCount++] = IGraphics::CLineItem(Fork, Tip);
						if(Branch == 4 || Branch == 8)
						{
							const vec2 TinyFork = Fork + vec2(-Side * 7.0f, 4.0f);
							Lightning[LightningCount++] = IGraphics::CLineItem(Fork, TinyFork);
						}
					}

					DrawThickSegments(Lightning, LightningCount, 24.0f, BoltColor.WithAlpha(Strength * Fade * 0.10f));
					DrawThickSegments(Lightning, LightningCount, 12.0f, BoltColor.WithAlpha(Strength * Fade * 0.27f));
					DrawThickSegments(Lightning, LightningCount, 5.0f, BoltColor.WithAlpha(Strength * Fade * 0.94f));
					DrawThickSegments(Lightning, LightningCount, 1.8f, ColorRGBA(0.94f, 0.99f, 1.0f, Strength * Fade));

					constexpr int ImpactSegments = 48;
					IGraphics::CLineItem ImpactRing[ImpactSegments];
					IGraphics::CLineItem ImpactSparks[16];
					const vec2 Impact = Pos + vec2(0.0f, 23.0f);
					const float RadiusX = 9.0f + Progress * 54.0f;
					const float RadiusY = 3.0f + Progress * 13.0f;
					for(int Segment = 0; Segment < ImpactSegments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)ImpactSegments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)ImpactSegments;
						const vec2 From = Impact + vec2(std::cos(AngleA) * RadiusX, std::sin(AngleA) * RadiusY);
						const vec2 To = Impact + vec2(std::cos(AngleB) * RadiusX, std::sin(AngleB) * RadiusY);
						ImpactRing[Segment] = IGraphics::CLineItem(From, To);
					}
					for(int Spark = 0; Spark < 8; ++Spark)
					{
						const float Angle = 2.0f * pi * (float)Spark / 8.0f + 0.18f * std::sin(Age * 24.0f + Spark);
						const vec2 Direction(std::cos(Angle), std::sin(Angle) * 0.38f);
						const vec2 From = Impact + Direction * (RadiusX * 0.55f);
						const vec2 To = Impact + Direction * (RadiusX * (0.72f + 0.12f * std::sin(Age * 35.0f + Spark)));
						ImpactSparks[Spark * 2] = IGraphics::CLineItem(From, To);
						ImpactSparks[Spark * 2 + 1] = IGraphics::CLineItem(To, To + vec2(-Direction.y, Direction.x) * (4.0f + Spark % 3));
					}
					DrawThickSegments(ImpactRing, ImpactSegments, 9.0f, BoltColor.WithAlpha(Strength * Fade * 0.12f));
					DrawThickSegments(ImpactRing, ImpactSegments, 3.0f, BoltColor.WithAlpha(Strength * Fade * 0.86f));
					DrawThickSegments(ImpactSparks, 16, 2.4f, ColorRGBA(0.91f, 0.98f, 1.0f, Strength * Fade * 0.92f));
				}
			}
		}
'@

$playerLoopAnchor = $Tab + $Tab + "for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)"
$loopPosition = $players.IndexOf($playerLoopAnchor, [StringComparison]::Ordinal)
if($loopPosition -lt 0 -or $players.IndexOf($playerLoopAnchor, $loopPosition + $playerLoopAnchor.Length, [StringComparison]::Ordinal) -ge 0) {
    throw "Expected exactly one S1ndrom player-render loop for the lightning insertion."
}
$players = $players.Insert($loopPosition, $lightningRender.TrimEnd() + $NL + $NL)
Write-Utf8 $PlayersCpp $players

# The lightning settings are registered as saved client config variables above.
# Keep this patch independent from the evolving Visuals tab layout; the effect
# can be toggled and tuned through the standard client config console.
Write-Host "Added configurable local freeze-entry lightning with brightness, color and duration settings."
