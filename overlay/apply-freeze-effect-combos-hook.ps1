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

# Every freeze-entry effect has its own persistent switch and color.
$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_INT(ClS1ndromVisualFreezeLightningDuration, cl_s1ndrom_visual_freeze_lightning_duration, 550, 150, 1200, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze-entry lightning duration in milliseconds")'
$configExtra = @'
MACRO_CONFIG_INT(ClS1ndromVisualFreezeShards, cl_s1ndrom_visual_freeze_shards, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show ice shards when entering freeze")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeShardsColor, cl_s1ndrom_visual_freeze_shards_color, 10223871, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze ice shards color")
MACRO_CONFIG_INT(ClS1ndromVisualFreezeCracks, cl_s1ndrom_visual_freeze_cracks, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show ice cracks under the tee when entering freeze")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeCracksColor, cl_s1ndrom_visual_freeze_cracks_color, 8058879, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze ground cracks color")
MACRO_CONFIG_INT(ClS1ndromVisualFreezeAura, cl_s1ndrom_visual_freeze_aura, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show electric aura while frozen")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeAuraColor, cl_s1ndrom_visual_freeze_aura_color, 16763904, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze electric aura color")
MACRO_CONFIG_INT(ClS1ndromVisualFreezeShell, cl_s1ndrom_visual_freeze_shell, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show a crystal shell while frozen")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeShellColor, cl_s1ndrom_visual_freeze_shell_color, 10223871, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze crystal shell color")
MACRO_CONFIG_INT(ClS1ndromVisualFreezeWave, cl_s1ndrom_visual_freeze_wave, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show an expanding ice ring when entering freeze")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeWaveColor, cl_s1ndrom_visual_freeze_wave_color, 16763904, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze ice wave color")
MACRO_CONFIG_INT(ClS1ndromHookFxStyle, cl_s1ndrom_hook_fx_style, 0, 0, 2, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Custom hook style: 0 classic, 1 lightning, 2 vine")
MACRO_CONFIG_COL(ClS1ndromHookFxColor, cl_s1ndrom_hook_fx_color, 8781702, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Custom hook chain color")
MACRO_CONFIG_INT(ClS1ndromHookFxThickness, cl_s1ndrom_hook_fx_thickness, 4, 1, 12, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Custom hook chain thickness")
MACRO_CONFIG_INT(ClS1ndromHookFxOpacity, cl_s1ndrom_hook_fx_opacity, 100, 10, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Custom hook chain opacity")
'@
if(-not $config.Contains("ClS1ndromVisualFreezeShardsColor")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + $configExtra.TrimEnd()) "freeze lightning duration config anchor"
    Write-Utf8 $ConfigPath $config
}

# Include every independently selectable effect in the visual renderer guard.
$players = Read-Utf8 $PlayersCpp
$oldGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles || g_Config.m_ClS1ndromVisualFreezeLightning)"
$newGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles || g_Config.m_ClS1ndromVisualFreezeLightning || g_Config.m_ClS1ndromVisualFreezeShards || g_Config.m_ClS1ndromVisualFreezeCracks || g_Config.m_ClS1ndromVisualFreezeAura || g_Config.m_ClS1ndromVisualFreezeShell || g_Config.m_ClS1ndromVisualFreezeWave)"
$players = Replace-Once $players $oldGuard $newGuard "visual guard with freeze lightning"

# Independent animation layers. Transient effects use the same local freeze-entry
# timestamp as the lightning bolt; aura and shell exist only while locally frozen.
$freezeEffects = @'
// S1ndrom independent freeze effects with animated, irregular geometry.
		const double FreezeFxAge = s_S1ndromFreezeLightningStart >= 0.0 ? Client()->LocalTime() - s_S1ndromFreezeLightningStart : -1.0;
		const float FreezeFxDuration = std::max(g_Config.m_ClS1ndromVisualFreezeLightningDuration / 1000.0f, 0.15f);
		const bool FreezeFxEntryActive = S1ndromLocalClientId >= 0 && FreezeFxAge >= 0.0 && FreezeFxAge <= FreezeFxDuration;
		if(FreezeFxEntryActive)
		{
			const vec2 FreezeFxPos = GameClient()->m_aClients[S1ndromLocalClientId].m_RenderPos;
			if(ScreenRect.Inside(FreezeFxPos))
			{
				const float FreezeFxProgress = std::clamp((float)(FreezeFxAge / FreezeFxDuration), 0.0f, 1.0f);
				const float FreezeFxFade = 1.0f - FreezeFxProgress;

				if(g_Config.m_ClS1ndromVisualFreezeShards)
				{
					const ColorRGBA ShardColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeShardsColor));
					constexpr int ShardCount = 8;
					IGraphics::CLineItem Shards[ShardCount * 3];
					for(int Shard = 0; Shard < ShardCount; ++Shard)
					{
						const float Angle = 2.0f * pi * (float)Shard / (float)ShardCount + 0.17f * std::sin(FreezeFxAge * 19.0f + Shard * 2.4f);
						const vec2 Direction(std::cos(Angle), std::sin(Angle));
						const vec2 Side(-Direction.y, Direction.x);
						const float Travel = FreezeFxProgress * (18.0f + (float)((Shard * 7) % 5) * 7.0f);
						const float Drop = FreezeFxProgress * FreezeFxProgress * (12.0f + (float)(Shard % 3) * 8.0f);
						const vec2 Center = FreezeFxPos + Direction * (10.0f + Travel) + vec2(0.0f, Drop);
						const float Rotation = FreezeFxProgress * (Shard % 2 == 0 ? 2.4f : -2.0f);
						const vec2 Axis = Direction * std::cos(Rotation) + Side * std::sin(Rotation);
						const vec2 Normal(-Axis.y, Axis.x);
						const float Length = 7.0f + (float)(Shard % 4) * 3.0f;
						const float Width = 3.0f + (float)(Shard % 3);
						const vec2 Tip = Center + Axis * Length;
						const vec2 Left = Center - Axis * (Length * 0.48f) + Normal * Width;
						const vec2 Right = Center - Axis * (Length * 0.48f) - Normal * Width;
						Shards[Shard * 3] = IGraphics::CLineItem(Tip, Left);
						Shards[Shard * 3 + 1] = IGraphics::CLineItem(Left, Right);
						Shards[Shard * 3 + 2] = IGraphics::CLineItem(Right, Tip);
					}
					DrawThickSegments(Shards, ShardCount * 3, 7.0f, ShardColor.WithAlpha(FreezeFxFade * 0.16f));
					DrawThickSegments(Shards, ShardCount * 3, 2.6f, ShardColor.WithAlpha(FreezeFxFade * 0.94f));
				}

				if(g_Config.m_ClS1ndromVisualFreezeCracks)
				{
					const ColorRGBA CrackColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeCracksColor));
					std::vector<IGraphics::CLineItem> CrackLines;
					CrackLines.reserve(40);
					const vec2 Ground = FreezeFxPos + vec2(0.0f, 29.0f);
					const float Spread = 0.35f + FreezeFxProgress * 0.65f;
					for(int Arm = 0; Arm < 7; ++Arm)
					{
						const float Angle = 2.0f * pi * (float)Arm / 7.0f + 0.08f * std::sin(FreezeFxAge * 12.0f + Arm);
						const vec2 Direction(std::cos(Angle), std::sin(Angle) * 0.54f);
						const vec2 Side(-Direction.y, Direction.x);
						const float Reach = (21.0f + (float)((Arm * 5) % 4) * 6.0f) * Spread;
						const vec2 P0 = Ground;
						const vec2 P1 = Ground + Direction * (Reach * 0.34f) + Side * (3.0f + (Arm % 3) * 1.7f) * Spread;
						const vec2 P2 = Ground + Direction * (Reach * 0.70f) - Side * (4.0f + (Arm % 2) * 2.2f) * Spread;
						const vec2 P3 = Ground + Direction * Reach + Side * (2.0f + (Arm % 4)) * Spread;
						CrackLines.emplace_back(P0, P1);
						CrackLines.emplace_back(P1, P2);
						CrackLines.emplace_back(P2, P3);
						if(Arm % 2 == 0)
						{
							const vec2 BranchTip = P1 + Side * (10.0f + (Arm % 3) * 3.0f) * Spread + Direction * (5.0f * Spread);
							const vec2 BranchEnd = BranchTip + Direction * (7.0f * Spread) - Side * (3.0f * Spread);
							CrackLines.emplace_back(P1, BranchTip);
							CrackLines.emplace_back(BranchTip, BranchEnd);
						}
					}
					DrawThickSegments(CrackLines.data(), (int)CrackLines.size(), 6.0f, CrackColor.WithAlpha(FreezeFxFade * 0.14f));
					DrawThickSegments(CrackLines.data(), (int)CrackLines.size(), 2.2f, CrackColor.WithAlpha(FreezeFxFade * 0.88f));
				}

				if(g_Config.m_ClS1ndromVisualFreezeWave)
				{
					const ColorRGBA WaveColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeWaveColor));
					constexpr int WaveSegments = 56;
					IGraphics::CLineItem Wave[WaveSegments];
					IGraphics::CLineItem WaveTrail[WaveSegments];
					const vec2 WaveCenter = FreezeFxPos + vec2(0.0f, 27.0f);
					const float RadiusX = 12.0f + FreezeFxProgress * 92.0f;
					const float RadiusY = 3.0f + FreezeFxProgress * 17.0f;
					for(int Segment = 0; Segment < WaveSegments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)WaveSegments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)WaveSegments;
						const float RoughA = 1.0f + 0.035f * std::sin(AngleA * 5.0f + 1.2f);
						const float RoughB = 1.0f + 0.035f * std::sin(AngleB * 5.0f + 1.2f);
						const vec2 From = WaveCenter + vec2(std::cos(AngleA) * RadiusX * RoughA, std::sin(AngleA) * RadiusY * RoughA);
						const vec2 To = WaveCenter + vec2(std::cos(AngleB) * RadiusX * RoughB, std::sin(AngleB) * RadiusY * RoughB);
						Wave[Segment] = IGraphics::CLineItem(From, To);
						const vec2 TrailFrom = WaveCenter + vec2(std::cos(AngleA) * (RadiusX - 11.0f), std::sin(AngleA) * (RadiusY * 0.72f));
						const vec2 TrailTo = WaveCenter + vec2(std::cos(AngleB) * (RadiusX - 11.0f), std::sin(AngleB) * (RadiusY * 0.72f));
						WaveTrail[Segment] = IGraphics::CLineItem(TrailFrom, TrailTo);
					}
					DrawThickSegments(Wave, WaveSegments, 9.0f, WaveColor.WithAlpha(FreezeFxFade * 0.11f));
					DrawThickSegments(Wave, WaveSegments, 3.0f, WaveColor.WithAlpha(FreezeFxFade * 0.84f));
					DrawThickSegments(WaveTrail, WaveSegments, 1.6f, WaveColor.WithAlpha(FreezeFxFade * 0.38f));
				}
			}
		}

		if(S1ndromLocalFrozen && S1ndromLocalClientId >= 0)
		{
			const vec2 FrozenFxPos = GameClient()->m_aClients[S1ndromLocalClientId].m_RenderPos;
			if(ScreenRect.Inside(FrozenFxPos))
			{
				const float FrozenPhase = (float)Client()->LocalTime();
				if(g_Config.m_ClS1ndromVisualFreezeAura)
				{
					const ColorRGBA AuraColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeAuraColor));
					IGraphics::CLineItem Aura[64];
					int AuraCount = 0;
					for(int Arc = 0; Arc < 6; ++Arc)
					{
						const float ArcStart = 2.0f * pi * (float)Arc / 6.0f;
						for(int Segment = 0; Segment < 6; ++Segment)
						{
							const float T0 = (float)Segment / 6.0f;
							const float T1 = (float)(Segment + 1) / 6.0f;
							const float AngleA = ArcStart + T0 * (2.0f * pi / 6.0f) * 0.74f;
							const float AngleB = ArcStart + T1 * (2.0f * pi / 6.0f) * 0.74f;
							const float RadiusA = 43.0f + 3.8f * std::sin(FrozenPhase * 7.0f + AngleA * 5.0f) + 1.8f * std::sin(FrozenPhase * 17.0f + Arc);
							const float RadiusB = 43.0f + 3.8f * std::sin(FrozenPhase * 7.0f + AngleB * 5.0f) + 1.8f * std::sin(FrozenPhase * 17.0f + Arc);
							const vec2 From = FrozenFxPos + vec2(std::cos(AngleA) * RadiusA, std::sin(AngleA) * RadiusA * 0.86f);
							const vec2 To = FrozenFxPos + vec2(std::cos(AngleB) * RadiusB, std::sin(AngleB) * RadiusB * 0.86f);
							Aura[AuraCount++] = IGraphics::CLineItem(From, To);
						}
						const float BranchAngle = ArcStart + (2.0f * pi / 6.0f) * 0.39f;
						const float BranchRadius = 45.0f + 2.0f * std::sin(FrozenPhase * 14.0f + Arc);
						const vec2 BranchRoot = FrozenFxPos + vec2(std::cos(BranchAngle), std::sin(BranchAngle) * 0.86f) * BranchRadius;
						const vec2 BranchMid = BranchRoot + vec2(std::cos(BranchAngle + 0.8f), std::sin(BranchAngle + 0.8f)) * 7.0f;
						const vec2 BranchTip = BranchMid + vec2(std::cos(BranchAngle - 0.9f), std::sin(BranchAngle - 0.9f)) * 6.0f;
						Aura[AuraCount++] = IGraphics::CLineItem(BranchRoot, BranchMid);
						Aura[AuraCount++] = IGraphics::CLineItem(BranchMid, BranchTip);
					}
					const float Flicker = 0.72f + 0.28f * std::sin(FrozenPhase * 28.0f);
					DrawThickSegments(Aura, AuraCount, 9.0f, AuraColor.WithAlpha(0.12f * Flicker));
					DrawThickSegments(Aura, AuraCount, 2.6f, AuraColor.WithAlpha(0.86f * Flicker));
				}

				if(g_Config.m_ClS1ndromVisualFreezeShell)
				{
					const ColorRGBA ShellColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeShellColor));
					const float Breath = 1.0f + 0.018f * std::sin(FrozenPhase * 2.6f);
					const vec2 P[8] = {
						FrozenFxPos + vec2(-18.0f, -44.0f) * Breath,
						FrozenFxPos + vec2(15.0f, -43.0f) * Breath,
						FrozenFxPos + vec2(31.0f, -18.0f) * Breath,
						FrozenFxPos + vec2(28.0f, 22.0f) * Breath,
						FrozenFxPos + vec2(11.0f, 43.0f) * Breath,
						FrozenFxPos + vec2(-15.0f, 41.0f) * Breath,
						FrozenFxPos + vec2(-30.0f, 19.0f) * Breath,
						FrozenFxPos + vec2(-32.0f, -20.0f) * Breath};
					IGraphics::CLineItem Shell[16];
					int ShellCount = 0;
					for(int Corner = 0; Corner < 8; ++Corner)
						Shell[ShellCount++] = IGraphics::CLineItem(P[Corner], P[(Corner + 1) % 8]);
					Shell[ShellCount++] = IGraphics::CLineItem(P[0], P[4]);
					Shell[ShellCount++] = IGraphics::CLineItem(P[2], P[6]);
					Shell[ShellCount++] = IGraphics::CLineItem(P[1], P[5]);
					Shell[ShellCount++] = IGraphics::CLineItem(P[3], P[7]);
					Shell[ShellCount++] = IGraphics::CLineItem(P[1], FrozenFxPos + vec2(0.0f, -2.0f));
					Shell[ShellCount++] = IGraphics::CLineItem(P[5], FrozenFxPos + vec2(0.0f, -2.0f));
					Shell[ShellCount++] = IGraphics::CLineItem(P[3], FrozenFxPos + vec2(0.0f, -2.0f));
					Shell[ShellCount++] = IGraphics::CLineItem(P[7], FrozenFxPos + vec2(0.0f, -2.0f));
					const float ShellShimmer = 0.72f + 0.28f * std::sin(FrozenPhase * 3.8f);
					DrawThickSegments(Shell, ShellCount, 7.0f, ShellColor.WithAlpha(0.12f * ShellShimmer));
					DrawThickSegments(Shell, ShellCount, 1.9f, ShellColor.WithAlpha(0.82f * ShellShimmer));
				}
			}
		}
'@

$playerLoopAnchor = $Tab + $Tab + "for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)"
$loopPosition = $players.IndexOf($playerLoopAnchor, [StringComparison]::Ordinal)
if($loopPosition -lt 0 -or $players.IndexOf($playerLoopAnchor, $loopPosition + $playerLoopAnchor.Length, [StringComparison]::Ordinal) -ge 0) {
    throw "Expected exactly one S1ndrom visual player loop for the freeze effect insertion."
}
$players = $players.Insert($loopPosition, $freezeEffects.TrimEnd() + $NL + $NL)

# Add a custom hook chain renderer. The original sprite head and hand poses stay
# intact; only the chain between the tee and hook head changes appearance.
if(-not $players.Contains("#include <vector>")) {
    $players = Replace-Once $players "#include <cmath>" ("#include <cmath>" + $NL + "#include <vector>") "players cmath include"
}
$oldHookChain = @'
	// render chain
	++QuadOffset;
	static IGraphics::SRenderSpriteInfo s_aHookChainRenderInfo[1024];
	int HookChainCount = 0;
	for(float f = 24; f < d && HookChainCount < 1024; f += 24, ++HookChainCount)
	{
		vec2 p = HookPos + Dir * f;
		s_aHookChainRenderInfo[HookChainCount].m_Pos[0] = p.x;
		s_aHookChainRenderInfo[HookChainCount].m_Pos[1] = p.y;
		s_aHookChainRenderInfo[HookChainCount].m_Scale = 1;
		s_aHookChainRenderInfo[HookChainCount].m_Rotation = angle(Dir) + pi;
	}
	Graphics()->TextureSet(GameClient()->m_GameSkin.m_SpriteHookChain);
	Graphics()->RenderQuadContainerAsSpriteMultiple(m_WeaponEmoteQuadContainerIndex, QuadOffset, HookChainCount, s_aHookChainRenderInfo);
'@
$newHookChain = @'
	// render chain: classic DDNet sprites, animated lightning, or a twisting vine.
	++QuadOffset;
	if(g_Config.m_ClS1ndromHookFxStyle == 0)
	{
		static IGraphics::SRenderSpriteInfo s_aHookChainRenderInfo[1024];
		int HookChainCount = 0;
		for(float f = 24; f < d && HookChainCount < 1024; f += 24, ++HookChainCount)
		{
			vec2 p = HookPos + Dir * f;
			s_aHookChainRenderInfo[HookChainCount].m_Pos[0] = p.x;
			s_aHookChainRenderInfo[HookChainCount].m_Pos[1] = p.y;
			s_aHookChainRenderInfo[HookChainCount].m_Scale = 1;
			s_aHookChainRenderInfo[HookChainCount].m_Rotation = angle(Dir) + pi;
		}
		Graphics()->TextureSet(GameClient()->m_GameSkin.m_SpriteHookChain);
		Graphics()->RenderQuadContainerAsSpriteMultiple(m_WeaponEmoteQuadContainerIndex, QuadOffset, HookChainCount, s_aHookChainRenderInfo);
	}
	else if(d > 1.0f)
	{
		const float HookAlpha = std::clamp(g_Config.m_ClS1ndromHookFxOpacity / 100.0f, 0.1f, 1.0f) * Alpha;
		const float HookWidth = (float)g_Config.m_ClS1ndromHookFxThickness;
		const ColorRGBA HookColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromHookFxColor));
		const vec2 Perp(-Dir.y, Dir.x);
		const float HookPhase = (float)Client()->LocalTime();

		auto DrawHookSegments = [&](const std::vector<IGraphics::CLineItem> &vLines, float Width, const ColorRGBA &Color) {
			if(vLines.empty() || Width <= 0.0f || Color.a <= 0.0f)
				return;
			std::vector<IGraphics::CFreeformItem> vQuads;
			vQuads.reserve(vLines.size());
			for(const auto &Line : vLines)
			{
				const vec2 Start(Line.m_X0, Line.m_Y0);
				const vec2 End(Line.m_X1, Line.m_Y1);
				const vec2 Delta = End - Start;
				const float Len = length(Delta);
				if(Len < 0.001f)
					continue;
				const vec2 Offset(-Delta.y / Len * Width * 0.5f, Delta.x / Len * Width * 0.5f);
				vQuads.emplace_back(End - Offset, End + Offset, Start - Offset, Start + Offset);
			}
			if(vQuads.empty())
				return;
			Graphics()->TextureClear();
			Graphics()->QuadsBegin();
			Graphics()->SetColor(Color.r, Color.g, Color.b, Color.a);
			Graphics()->QuadsDrawFreeform(vQuads.data(), (int)vQuads.size());
			Graphics()->QuadsEnd();
		};

		const int HookSteps = std::clamp((int)(d / 14.0f), 4, 280);
		std::vector<vec2> vHookPoints;
		std::vector<vec2> vVineSecondPoints;
		std::vector<IGraphics::CLineItem> vHookMain;
		std::vector<IGraphics::CLineItem> vVineSecond;
		std::vector<IGraphics::CLineItem> vHookDetails;
		vHookPoints.reserve(HookSteps + 1);
		vVineSecondPoints.reserve(HookSteps + 1);
		vHookMain.reserve(HookSteps);
		vVineSecond.reserve(HookSteps);
		vHookDetails.reserve(HookSteps / 2 + 12);

		for(int Step = 0; Step <= HookSteps; ++Step)
		{
			const float T = (float)Step / (float)HookSteps;
			const float Envelope = std::sin(pi * T);
			float Offset = 0.0f;
			float SecondOffset = 0.0f;
			if(g_Config.m_ClS1ndromHookFxStyle == 1)
			{
				const float Jagged =
					std::sin(HookPhase * 29.0f + Step * 2.8f) * 5.0f +
					std::sin(HookPhase * 13.0f - Step * 4.5f) * 3.0f;
				const float Alternating = (Step % 2 == 0 ? -1.0f : 1.0f) * (4.0f + 2.0f * std::sin(HookPhase * 37.0f + Step));
				Offset = Envelope * (Jagged + Alternating);
			}
			else if(g_Config.m_ClS1ndromHookFxStyle == 2)
			{
				Offset = Envelope * (std::sin(T * 8.5f + HookPhase * 2.0f) * 8.0f + std::sin(T * 16.0f - HookPhase * 1.4f) * 2.5f);
				SecondOffset = Envelope * (std::sin(T * 8.5f + HookPhase * 2.0f + pi) * 8.0f + std::sin(T * 15.0f + HookPhase * 1.7f) * 2.5f);
			}

			const vec2 Base = HookPos + Dir * (d * T);
			vHookPoints.emplace_back(Base + Perp * Offset);
			if(g_Config.m_ClS1ndromHookFxStyle == 2)
				vVineSecondPoints.emplace_back(Base + Perp * (SecondOffset + 3.5f));
			if(Step > 0)
			{
				vHookMain.emplace_back(vHookPoints[Step - 1], vHookPoints[Step]);
				if(g_Config.m_ClS1ndromHookFxStyle == 2)
					vVineSecond.emplace_back(vVineSecondPoints[Step - 1], vVineSecondPoints[Step]);
			}
		}

		if(g_Config.m_ClS1ndromHookFxStyle == 1)
		{
			for(int Step = 3; Step < HookSteps - 2; Step += 5)
			{
				const float Side = (Step % 2 == 0) ? 1.0f : -1.0f;
				const vec2 From = vHookPoints[Step];
				const vec2 Fork = From + Perp * (Side * (7.0f + 3.0f * std::sin(HookPhase * 19.0f + Step))) + Dir * 4.0f;
				const vec2 Tip = Fork + Perp * (Side * (6.0f + 2.0f * std::sin(HookPhase * 31.0f + Step))) + Dir * 7.0f;
				vHookDetails.emplace_back(From, Fork);
				vHookDetails.emplace_back(Fork, Tip);
			}
			DrawHookSegments(vHookMain, HookWidth + 13.0f, HookColor.WithAlpha(HookAlpha * 0.12f));
			DrawHookSegments(vHookMain, HookWidth + 6.0f, HookColor.WithAlpha(HookAlpha * 0.26f));
			DrawHookSegments(vHookDetails, 3.2f, HookColor.WithAlpha(HookAlpha * 0.74f));
			DrawHookSegments(vHookMain, HookWidth, HookColor.WithAlpha(HookAlpha));
			DrawHookSegments(vHookMain, std::max(1.0f, HookWidth * 0.34f), ColorRGBA(0.90f, 0.98f, 1.0f, HookAlpha * 0.96f));
		}
		else
		{
			for(int Step = 4; Step < HookSteps - 3; Step += 5)
			{
				const float Side = (Step / 5 % 2 == 0) ? 1.0f : -1.0f;
				const vec2 Center = vHookPoints[Step];
				const vec2 LeafRoot = Center + Perp * (Side * 2.0f);
				const vec2 LeafTip = Center + Perp * (Side * (13.0f + (Step % 4) * 1.4f)) + Dir * 5.0f;
				const vec2 LeafBack = Center + Perp * (Side * 5.0f) + Dir * 2.5f;
				vHookDetails.emplace_back(LeafRoot, LeafTip);
				vHookDetails.emplace_back(LeafTip, LeafBack);
				vHookDetails.emplace_back(LeafBack, LeafRoot);
				vHookDetails.emplace_back(Center, Center - Perp * (Side * 5.0f) - Dir * 3.0f);
			}
			const ColorRGBA LeafColor(0.44f, 0.94f, 0.34f, HookAlpha * 0.90f);
			DrawHookSegments(vHookMain, HookWidth + 9.0f, HookColor.WithAlpha(HookAlpha * 0.10f));
			DrawHookSegments(vVineSecond, HookWidth + 3.0f, HookColor.WithAlpha(HookAlpha * 0.20f));
			DrawHookSegments(vHookMain, HookWidth, HookColor.WithAlpha(HookAlpha));
			DrawHookSegments(vVineSecond, std::max(1.2f, HookWidth * 0.62f), HookColor.WithAlpha(HookAlpha * 0.82f));
			DrawHookSegments(vHookDetails, std::max(1.2f, HookWidth * 0.58f), LeafColor);
		}
	}
'@
$players = Replace-Once $players $oldHookChain $newHookChain "standard DDNet hook chain renderer"
Write-Utf8 $PlayersCpp $players

# Extend the actual six-page layout produced by the preceding Visuals patches:
# Outline, Halo, Tracers, Players, Tee Aura, Tiles. Add Freeze FX and Hook FX.
$ui = Read-Utf8 $SettingsCpp
$ui = Replace-Once $ui "static CButtonContainer s_aVisualTabs[6];" ("static CButtonContainer s_aVisualTabs[8];" + $NL + $Tab + "static int s_FreezeFxSubTab = 0;" + $NL + $Tab + "static CButtonContainer s_aFreezeFxTabs[2];" + $NL + $Tab + "static CButtonContainer s_aHookFxStyles[3];") "six existing Visuals sub-tabs"
$ui = Replace-Once $ui "static CButtonContainer s_aVisualColorPickers[10];" "static CButtonContainer s_aVisualColorPickers[16];" "ten existing Visuals color pickers"

$oldTabs = @'
		MainView.HSplitTop(28.0f, &TabRow, &MainView);
		TabRow.VSplitLeft(TabRow.w / 6.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[0], Localize("Outline"), s_VisualsSubTab == 0, &TabButton, IGraphics::CORNER_L))
			s_VisualsSubTab = 0;
		TabRow.VSplitLeft(TabRow.w / 5.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[1], Localize("Halo"), s_VisualsSubTab == 1, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 1;
		TabRow.VSplitLeft(TabRow.w / 4.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[2], Localize("Tracers"), s_VisualsSubTab == 2, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 2;
		TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Players"), s_VisualsSubTab == 3, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 3;
		TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tee Aura"), s_VisualsSubTab == 4, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 4;
		if(DoButton_MenuTab(&s_aVisualTabs[5], Localize("Tiles"), s_VisualsSubTab == 5, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 5;
'@
$newTabs = @'
		MainView.HSplitTop(28.0f, &TabRow, &MainView);
		TabRow.VSplitLeft(TabRow.w / 8.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[0], Localize("Outline"), s_VisualsSubTab == 0, &TabButton, IGraphics::CORNER_L))
			s_VisualsSubTab = 0;
		TabRow.VSplitLeft(TabRow.w / 7.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[1], Localize("Halo"), s_VisualsSubTab == 1, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 1;
		TabRow.VSplitLeft(TabRow.w / 6.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[2], Localize("Tracers"), s_VisualsSubTab == 2, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 2;
		TabRow.VSplitLeft(TabRow.w / 5.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Players"), s_VisualsSubTab == 3, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 3;
		TabRow.VSplitLeft(TabRow.w / 4.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tee Aura"), s_VisualsSubTab == 4, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 4;
		TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[5], Localize("Tiles"), s_VisualsSubTab == 5, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 5;
		TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[6], Localize("Freeze FX"), s_VisualsSubTab == 6, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 6;
		if(DoButton_MenuTab(&s_aVisualTabs[7], Localize("Hook FX"), s_VisualsSubTab == 7, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 7;
'@
$ui = Replace-Once $ui $oldTabs $newTabs "six current Visuals page tabs"

$oldTilesPage = @'
		else
		{
			Ui()->DoLabel_AutoLineSize(Localize("Each zone type has its own switch and editable edge-stripe color."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeTiles, "Freeze edge stripe", "Mark only the outer boundary of connected freeze and live-freeze zones");
			DrawVisualColor(7, "Freeze stripe color", &g_Config.m_ClS1ndromVisualFreezeTilesColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Deep freeze edge stripe", "Mark only the outer boundary of connected deep-freeze zones");
			DrawVisualColor(8, "Deep freeze stripe color", &g_Config.m_ClS1ndromVisualDeepFreezeTilesColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualTeleportTiles, "Teleport edge stripe", "Mark only the outer boundary of connected teleport zones");
			DrawVisualColor(9, "Teleport stripe color", &g_Config.m_ClS1ndromVisualTeleportTilesColor, ColorRGBA(1.0f, 0.70f, 0.08f, 1.0f));
		}
'@
$newTilesAndFxPages = @'
		else if(s_VisualsSubTab == 5)
		{
			Ui()->DoLabel_AutoLineSize(Localize("Each zone type has its own switch and editable edge-stripe color."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeTiles, "Freeze edge stripe", "Mark only the outer boundary of connected freeze and live-freeze zones");
			DrawVisualColor(7, "Freeze stripe color", &g_Config.m_ClS1ndromVisualFreezeTilesColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Deep freeze edge stripe", "Mark only the outer boundary of connected deep-freeze zones");
			DrawVisualColor(8, "Deep freeze stripe color", &g_Config.m_ClS1ndromVisualDeepFreezeTilesColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualTeleportTiles, "Teleport edge stripe", "Mark only the outer boundary of connected teleport zones");
			DrawVisualColor(9, "Teleport stripe color", &g_Config.m_ClS1ndromVisualTeleportTilesColor, ColorRGBA(1.0f, 0.70f, 0.08f, 1.0f));
		}
		else if(s_VisualsSubTab == 6)
		{
			MainView.HSplitTop(26.0f, &TabRow, &MainView);
			TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
			if(DoButton_MenuTab(&s_aFreezeFxTabs[0], Localize("Effects"), s_FreezeFxSubTab == 0, &TabButton, IGraphics::CORNER_L))
				s_FreezeFxSubTab = 0;
			if(DoButton_MenuTab(&s_aFreezeFxTabs[1], Localize("Colors"), s_FreezeFxSubTab == 1, &TabRow, IGraphics::CORNER_R))
				s_FreezeFxSubTab = 1;

			if(s_FreezeFxSubTab == 0)
			{
				Ui()->DoLabel_AutoLineSize(Localize("Every effect is independent. Enable any combination you like."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
				DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeLightning, "Lightning strike", "A lightning bolt hits your tee when freeze starts");
				DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeShards, "Ice shards", "Ice fragments burst outward on freeze entry");
				DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeCracks, "Ground cracks", "Cracks spread across the floor beneath your tee");
				DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeAura, "Electric aura", "Animated electrical arcs surround your tee while frozen");
				DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeShell, "Crystal shell", "A faceted ice outline surrounds your tee while frozen");
				DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeWave, "Ice wave", "An expanding ring pulses outward on freeze entry");
				DrawSlider(&g_Config.m_ClS1ndromVisualFreezeLightningIntensity, "Lightning brightness", 10, 100, "%");
				DrawSlider(&g_Config.m_ClS1ndromVisualFreezeLightningDuration, "Entry effect duration", 150, 1200, "ms");
			}
			else
			{
				Ui()->DoLabel_AutoLineSize(Localize("Each effect has its own saved color."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
				DrawVisualColor(9, "Lightning color", &g_Config.m_ClS1ndromVisualFreezeLightningColor, ColorRGBA(1.0f, 0.82f, 0.12f, 1.0f));
				DrawVisualColor(10, "Ice shards color", &g_Config.m_ClS1ndromVisualFreezeShardsColor, ColorRGBA(0.34f, 0.72f, 1.0f, 1.0f));
				DrawVisualColor(11, "Ground cracks color", &g_Config.m_ClS1ndromVisualFreezeCracksColor, ColorRGBA(0.18f, 0.48f, 0.92f, 1.0f));
				DrawVisualColor(12, "Electric aura color", &g_Config.m_ClS1ndromVisualFreezeAuraColor, ColorRGBA(1.0f, 0.78f, 0.12f, 1.0f));
				DrawVisualColor(13, "Crystal shell color", &g_Config.m_ClS1ndromVisualFreezeShellColor, ColorRGBA(0.36f, 0.88f, 1.0f, 1.0f));
				DrawVisualColor(14, "Ice wave color", &g_Config.m_ClS1ndromVisualFreezeWaveColor, ColorRGBA(1.0f, 0.70f, 0.10f, 1.0f));
			}
		}
		else
		{
			Ui()->DoLabel_AutoLineSize(Localize("Choose one hook chain style. The hook head and gameplay physics stay unchanged."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			MainView.HSplitTop(28.0f, &TabRow, &MainView);
			TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
			if(DoButton_MenuTab(&s_aHookFxStyles[0], Localize("Classic"), g_Config.m_ClS1ndromHookFxStyle == 0, &TabButton, IGraphics::CORNER_L))
				g_Config.m_ClS1ndromHookFxStyle = 0;
			TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
			if(DoButton_MenuTab(&s_aHookFxStyles[1], Localize("Lightning"), g_Config.m_ClS1ndromHookFxStyle == 1, &TabButton, IGraphics::CORNER_NONE))
				g_Config.m_ClS1ndromHookFxStyle = 1;
			if(DoButton_MenuTab(&s_aHookFxStyles[2], Localize("Vine"), g_Config.m_ClS1ndromHookFxStyle == 2, &TabRow, IGraphics::CORNER_R))
				g_Config.m_ClS1ndromHookFxStyle = 2;
			DrawVisualColor(15, "Hook color", &g_Config.m_ClS1ndromHookFxColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromHookFxThickness, "Hook thickness", 1, 12, "px");
			DrawSlider(&g_Config.m_ClS1ndromHookFxOpacity, "Hook opacity", 10, 100, "%");
		}
'@
$ui = Replace-Once $ui $oldTilesPage $newTilesAndFxPages "Tiles page before Freeze FX and Hook FX"


Write-Host "Added independent toggles and colors for lightning, ice shards, ground cracks, electric aura, crystal shell and ice wave."
Write-Host "Added custom hook chain styles: classic, lightning and vine, with editable color, thickness and opacity."
