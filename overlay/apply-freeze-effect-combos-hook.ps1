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
// S1ndrom independently selectable freeze effects.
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
					IGraphics::CLineItem Shards[18];
					for(int Shard = 0; Shard < 6; ++Shard)
					{
						const float Angle = (2.0f * pi * (float)Shard / 6.0f) - pi / 2.0f;
						const vec2 Direction = vec2(std::cos(Angle), std::sin(Angle));
						const vec2 Side(-Direction.y, Direction.x);
						const float Travel = FreezeFxProgress * (25.0f + (float)(Shard % 3) * 7.0f);
						const vec2 Center = FreezeFxPos + Direction * (24.0f + Travel);
						const vec2 Tip = Center + Direction * (9.0f + (float)(Shard % 2) * 4.0f);
						const vec2 Left = Center - Direction * 5.0f + Side * 4.5f;
						const vec2 Right = Center - Direction * 5.0f - Side * 4.5f;
						Shards[Shard * 3] = IGraphics::CLineItem(Tip, Left);
						Shards[Shard * 3 + 1] = IGraphics::CLineItem(Left, Right);
						Shards[Shard * 3 + 2] = IGraphics::CLineItem(Right, Tip);
					}
					DrawThickSegments(Shards, 18, 5.0f, ShardColor.WithAlpha(FreezeFxFade * 0.22f));
					DrawThickSegments(Shards, 18, 2.2f, ShardColor.WithAlpha(FreezeFxFade * 0.92f));
				}

				if(g_Config.m_ClS1ndromVisualFreezeCracks)
				{
					const ColorRGBA CrackColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeCracksColor));
					const vec2 Ground = FreezeFxPos + vec2(0.0f, 29.0f);
					IGraphics::CLineItem Cracks[18] = {
						IGraphics::CLineItem(Ground + vec2(-5.0f, 0.0f), Ground + vec2(-18.0f, 5.0f)),
						IGraphics::CLineItem(Ground + vec2(-18.0f, 5.0f), Ground + vec2(-31.0f, 2.0f)),
						IGraphics::CLineItem(Ground + vec2(-18.0f, 5.0f), Ground + vec2(-25.0f, 15.0f)),
						IGraphics::CLineItem(Ground + vec2(5.0f, 0.0f), Ground + vec2(18.0f, 5.0f)),
						IGraphics::CLineItem(Ground + vec2(18.0f, 5.0f), Ground + vec2(31.0f, 2.0f)),
						IGraphics::CLineItem(Ground + vec2(18.0f, 5.0f), Ground + vec2(25.0f, 15.0f)),
						IGraphics::CLineItem(Ground + vec2(0.0f, 1.0f), Ground + vec2(-2.0f, 12.0f)),
						IGraphics::CLineItem(Ground + vec2(-2.0f, 12.0f), Ground + vec2(-10.0f, 19.0f)),
						IGraphics::CLineItem(Ground + vec2(0.0f, 1.0f), Ground + vec2(3.0f, 11.0f)),
						IGraphics::CLineItem(Ground + vec2(3.0f, 11.0f), Ground + vec2(12.0f, 18.0f)),
						IGraphics::CLineItem(Ground + vec2(-31.0f, 2.0f), Ground + vec2(-38.0f, 7.0f)),
						IGraphics::CLineItem(Ground + vec2(31.0f, 2.0f), Ground + vec2(38.0f, 7.0f)),
						IGraphics::CLineItem(Ground + vec2(-25.0f, 15.0f), Ground + vec2(-34.0f, 18.0f)),
						IGraphics::CLineItem(Ground + vec2(25.0f, 15.0f), Ground + vec2(34.0f, 18.0f)),
						IGraphics::CLineItem(Ground + vec2(-10.0f, 19.0f), Ground + vec2(-15.0f, 26.0f)),
						IGraphics::CLineItem(Ground + vec2(12.0f, 18.0f), Ground + vec2(17.0f, 25.0f)),
						IGraphics::CLineItem(Ground + vec2(-5.0f, 0.0f), Ground + vec2(-12.0f, -3.0f)),
						IGraphics::CLineItem(Ground + vec2(5.0f, 0.0f), Ground + vec2(12.0f, -3.0f))};
					DrawThickSegments(Cracks, 18, 5.0f, CrackColor.WithAlpha(FreezeFxFade * 0.20f));
					DrawThickSegments(Cracks, 18, 2.0f, CrackColor.WithAlpha(FreezeFxFade * 0.92f));
				}

				if(g_Config.m_ClS1ndromVisualFreezeWave)
				{
					const ColorRGBA WaveColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeWaveColor));
					constexpr int WaveSegments = 48;
					IGraphics::CLineItem Wave[WaveSegments];
					const float Radius = 10.0f + FreezeFxProgress * 78.0f;
					for(int Segment = 0; Segment < WaveSegments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)WaveSegments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)WaveSegments;
						const vec2 From = FreezeFxPos + vec2(std::cos(AngleA), std::sin(AngleA)) * Radius;
						const vec2 To = FreezeFxPos + vec2(std::cos(AngleB), std::sin(AngleB)) * Radius;
						Wave[Segment] = IGraphics::CLineItem(From, To);
					}
					DrawThickSegments(Wave, WaveSegments, 7.0f, WaveColor.WithAlpha(FreezeFxFade * 0.16f));
					DrawThickSegments(Wave, WaveSegments, 2.5f, WaveColor.WithAlpha(FreezeFxFade * 0.88f));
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
					constexpr int AuraSegments = 48;
					IGraphics::CLineItem Aura[AuraSegments];
					for(int Segment = 0; Segment < AuraSegments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)AuraSegments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)AuraSegments;
						const float RadiusA = 43.0f + 3.0f * std::sin(FrozenPhase * 8.0f + Segment * 1.7f);
						const float RadiusB = 43.0f + 3.0f * std::sin(FrozenPhase * 8.0f + (Segment + 1) * 1.7f);
						const vec2 From = FrozenFxPos + vec2(std::cos(AngleA), std::sin(AngleA)) * RadiusA;
						const vec2 To = FrozenFxPos + vec2(std::cos(AngleB), std::sin(AngleB)) * RadiusB;
						Aura[Segment] = IGraphics::CLineItem(From, To);
					}
					DrawThickSegments(Aura, AuraSegments, 8.0f, AuraColor.WithAlpha(0.16f));
					DrawThickSegments(Aura, AuraSegments, 2.5f, AuraColor.WithAlpha(0.82f));
				}

				if(g_Config.m_ClS1ndromVisualFreezeShell)
				{
					const ColorRGBA ShellColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeShellColor));
					const vec2 P[8] = {
						FrozenFxPos + vec2(-17.0f, -42.0f),
						FrozenFxPos + vec2(17.0f, -42.0f),
						FrozenFxPos + vec2(31.0f, -19.0f),
						FrozenFxPos + vec2(29.0f, 21.0f),
						FrozenFxPos + vec2(13.0f, 42.0f),
						FrozenFxPos + vec2(-13.0f, 42.0f),
						FrozenFxPos + vec2(-29.0f, 21.0f),
						FrozenFxPos + vec2(-31.0f, -19.0f)};
					IGraphics::CLineItem Shell[12];
					for(int Corner = 0; Corner < 8; ++Corner)
						Shell[Corner] = IGraphics::CLineItem(P[Corner], P[(Corner + 1) % 8]);
					Shell[8] = IGraphics::CLineItem(P[0], P[4]);
					Shell[9] = IGraphics::CLineItem(P[2], P[6]);
					Shell[10] = IGraphics::CLineItem(P[1], P[5]);
					Shell[11] = IGraphics::CLineItem(P[3], P[7]);
					DrawThickSegments(Shell, 12, 6.0f, ShellColor.WithAlpha(0.15f));
					DrawThickSegments(Shell, 12, 1.8f, ShellColor.WithAlpha(0.80f));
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
	// render chain (classic DDNet chain or a custom S1ndrom visual)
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

		const int HookSteps = std::clamp((int)(d / 18.0f), 3, 240);
		std::vector<vec2> vHookPoints;
		std::vector<IGraphics::CLineItem> vHookMain;
		std::vector<IGraphics::CLineItem> vHookDetails;
		vHookPoints.reserve(HookSteps + 1);
		vHookMain.reserve(HookSteps);
		vHookDetails.reserve(HookSteps / 2 + 8);

		for(int Step = 0; Step <= HookSteps; ++Step)
		{
			const float T = (float)Step / (float)HookSteps;
			float Offset = 0.0f;
			if(g_Config.m_ClS1ndromHookFxStyle == 1 && Step > 0 && Step < HookSteps)
			{
				const float Sign = (Step % 2 == 0) ? -1.0f : 1.0f;
				Offset = Sign * (5.0f + 2.5f * std::sin(HookPhase * 34.0f + Step * 2.1f));
			}
			else if(g_Config.m_ClS1ndromHookFxStyle == 2)
			{
				Offset = std::sin(T * 14.0f + HookPhase * 2.4f) * 8.0f * std::sin(pi * T);
			}
			vHookPoints.emplace_back(HookPos + Dir * (d * T) + Perp * Offset);
			if(Step > 0)
				vHookMain.emplace_back(vHookPoints[Step - 1], vHookPoints[Step]);
		}

		if(g_Config.m_ClS1ndromHookFxStyle == 1)
		{
			for(int Step = 3; Step < HookSteps; Step += 4)
			{
				const float Side = (Step % 2 == 0) ? 1.0f : -1.0f;
				const vec2 From = vHookPoints[Step];
				const vec2 To = From + Perp * (Side * (8.0f + (Step % 3) * 2.0f)) + Dir * 5.0f;
				vHookDetails.emplace_back(From, To);
			}
			DrawHookSegments(vHookMain, HookWidth + 8.0f, HookColor.WithAlpha(HookAlpha * 0.18f));
			DrawHookSegments(vHookMain, HookWidth + 3.0f, HookColor.WithAlpha(HookAlpha * 0.48f));
			DrawHookSegments(vHookDetails, 2.0f, HookColor.WithAlpha(HookAlpha * 0.78f));
			DrawHookSegments(vHookMain, HookWidth, HookColor.WithAlpha(HookAlpha));
			DrawHookSegments(vHookMain, std::max(1.0f, HookWidth * 0.38f), ColorRGBA(0.86f, 0.97f, 1.0f, HookAlpha * 0.95f));
		}
		else
		{
			for(int Step = 4; Step < HookSteps - 2; Step += 6)
			{
				const float Side = (Step / 6 % 2 == 0) ? 1.0f : -1.0f;
				const vec2 Center = vHookPoints[Step];
				const vec2 LeafBase = Center + Perp * (Side * 2.0f);
				const vec2 LeafTip = Center + Perp * (Side * (12.0f + (Step % 3) * 2.0f)) + Dir * 5.0f;
				const vec2 LeafBack = Center + Perp * (Side * 5.0f) - Dir * 3.0f;
				vHookDetails.emplace_back(LeafBase, LeafTip);
				vHookDetails.emplace_back(LeafTip, LeafBack);
				vHookDetails.emplace_back(LeafBack, LeafBase);
				const vec2 Tendril = Center + Dir * 5.0f - Perp * (Side * 4.0f);
				vHookDetails.emplace_back(Center, Tendril);
			}
			DrawHookSegments(vHookMain, HookWidth + 7.0f, HookColor.WithAlpha(HookAlpha * 0.15f));
			DrawHookSegments(vHookMain, HookWidth + 2.0f, HookColor.WithAlpha(HookAlpha * 0.36f));
			DrawHookSegments(vHookDetails, std::max(1.0f, HookWidth * 0.55f), ColorRGBA(0.50f, 1.0f, 0.38f, HookAlpha * 0.92f));
			DrawHookSegments(vHookMain, HookWidth, HookColor.WithAlpha(HookAlpha));
		}
	}
'@
$players = Replace-Once $players $oldHookChain $newHookChain "standard DDNet hook chain renderer"
Write-Utf8 $PlayersCpp $players

# Expand Visuals with a Freeze FX effects/colors subpage and a Hook FX page.
$ui = Read-Utf8 $SettingsCpp
$ui = Replace-Once $ui "static CButtonContainer s_aVisualTabs[6];" ("static CButtonContainer s_aVisualTabs[7];" + $NL + $Tab + "static int s_FreezeFxSubTab = 0;" + $NL + $Tab + "static CButtonContainer s_aFreezeFxTabs[2];") "six Visuals sub-tabs"
$ui = Replace-Once $ui "static CButtonContainer s_aVisualColorPickers[10];" "static CButtonContainer s_aVisualColorPickers[16];" "ten Visuals color pickers"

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
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tiles"), s_VisualsSubTab == 4, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 4;
		if(DoButton_MenuTab(&s_aVisualTabs[5], Localize("Freeze FX"), s_VisualsSubTab == 5, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 5;
'@
$newTabs = @'
		MainView.HSplitTop(28.0f, &TabRow, &MainView);
		TabRow.VSplitLeft(TabRow.w / 7.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[0], Localize("Outline"), s_VisualsSubTab == 0, &TabButton, IGraphics::CORNER_L))
			s_VisualsSubTab = 0;
		TabRow.VSplitLeft(TabRow.w / 6.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[1], Localize("Halo"), s_VisualsSubTab == 1, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 1;
		TabRow.VSplitLeft(TabRow.w / 5.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[2], Localize("Tracers"), s_VisualsSubTab == 2, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 2;
		TabRow.VSplitLeft(TabRow.w / 4.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Players"), s_VisualsSubTab == 3, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 3;
		TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tiles"), s_VisualsSubTab == 4, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 4;
		TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[5], Localize("Freeze FX"), s_VisualsSubTab == 5, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 5;
		if(DoButton_MenuTab(&s_aVisualTabs[6], Localize("Hook FX"), s_VisualsSubTab == 6, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 6;
'@
$ui = Replace-Once $ui $oldTabs $newTabs "six Visuals page tabs"

$oldFreezePage = @'
		else
		{
			Ui()->DoLabel_AutoLineSize(Localize("A lightning bolt appears when your local tee enters freeze."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeLightning, "Lightning on freeze", "Show a short lightning strike when your tee becomes frozen");
			DrawVisualColor(9, "Lightning color", &g_Config.m_ClS1ndromVisualFreezeLightningColor, ColorRGBA(1.0f, 0.82f, 0.12f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromVisualFreezeLightningIntensity, "Lightning brightness", 10, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromVisualFreezeLightningDuration, "Lightning duration", 150, 1200, "ms");
		}
'@
$newFreezeAndHookPages = @'
		else if(s_VisualsSubTab == 5)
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
			Ui()->DoLabel_AutoLineSize(Localize("Replace the classic chain with a custom visual. The hook head and hook physics stay unchanged."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawSlider(&g_Config.m_ClS1ndromHookFxStyle, "Hook style (0 classic / 1 lightning / 2 vine)", 0, 2, "");
			DrawVisualColor(15, "Hook color", &g_Config.m_ClS1ndromHookFxColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromHookFxThickness, "Hook thickness", 1, 12, "px");
			DrawSlider(&g_Config.m_ClS1ndromHookFxOpacity, "Hook opacity", 10, 100, "%");
		}
'@
$ui = Replace-Once $ui $oldFreezePage $newFreezeAndHookPages "single Freeze FX page"
Write-Utf8 $SettingsCpp $ui

Write-Host "Added independent toggles and colors for lightning, ice shards, ground cracks, electric aura, crystal shell and ice wave."
Write-Host "Added custom hook chain styles: classic, lightning and vine, with editable color, thickness and opacity."
