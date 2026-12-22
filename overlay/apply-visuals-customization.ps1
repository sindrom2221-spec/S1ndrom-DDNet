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

# Independent saved colors, opacity and stroke width for each effect, plus
# dedicated on/off color overrides for Dummy, friends and marked foes.
$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_INT(ClS1ndromVisualStyle, cl_s1ndrom_visual_style, 0, 0, 2, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Neon palette: 0 cyan, 1 purple, 2 pink")'
$configExtra = @'
MACRO_CONFIG_COL(ClS1ndromVisualOutlineColor, cl_s1ndrom_visual_outline_color, 8781702, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Neon outline color")
MACRO_CONFIG_INT(ClS1ndromVisualOutlineOpacity, cl_s1ndrom_visual_outline_opacity, 100, 0, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Neon outline opacity")
MACRO_CONFIG_INT(ClS1ndromVisualOutlineThickness, cl_s1ndrom_visual_outline_thickness, 4, 1, 12, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Neon outline thickness in game pixels")
MACRO_CONFIG_COL(ClS1ndromVisualHaloColor, cl_s1ndrom_visual_halo_color, 12910492, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Pulsing halo color")
MACRO_CONFIG_INT(ClS1ndromVisualHaloOpacity, cl_s1ndrom_visual_halo_opacity, 100, 0, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Pulsing halo opacity")
MACRO_CONFIG_INT(ClS1ndromVisualHaloThickness, cl_s1ndrom_visual_halo_thickness, 4, 1, 12, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Pulsing halo thickness in game pixels")
MACRO_CONFIG_COL(ClS1ndromVisualTracerColor, cl_s1ndrom_visual_tracer_color, 15466403, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Tracer line color")
MACRO_CONFIG_INT(ClS1ndromVisualTracerOpacity, cl_s1ndrom_visual_tracer_opacity, 100, 0, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Tracer line opacity")
MACRO_CONFIG_INT(ClS1ndromVisualTracerThickness, cl_s1ndrom_visual_tracer_thickness, 3, 1, 12, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Tracer line thickness in game pixels")
MACRO_CONFIG_INT(ClS1ndromVisualHighlightDummy, cl_s1ndrom_visual_highlight_dummy, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Use a dedicated color for Dummy")
MACRO_CONFIG_COL(ClS1ndromVisualDummyColor, cl_s1ndrom_visual_dummy_color, 12779423, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Dedicated Dummy visual color")
MACRO_CONFIG_INT(ClS1ndromVisualHighlightFriends, cl_s1ndrom_visual_highlight_friends, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Use a dedicated color for friends")
MACRO_CONFIG_COL(ClS1ndromVisualFriendsColor, cl_s1ndrom_visual_friends_color, 6815631, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Dedicated friends visual color")
MACRO_CONFIG_INT(ClS1ndromVisualHighlightFoes, cl_s1ndrom_visual_highlight_foes, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Use a dedicated color for marked foes")
MACRO_CONFIG_COL(ClS1ndromVisualFoesColor, cl_s1ndrom_visual_foes_color, 16580495, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Dedicated marked foes visual color")
'@
if(-not $config.Contains("ClS1ndromVisualOutlineOpacity")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + $configExtra.TrimEnd()) "existing S1ndrom palette config anchor"
    Write-Utf8 $ConfigPath $config
}

# The accent geometry is rendered with filled quads instead of 1px LinesDraw.
# This makes width and alpha actually visible on different resolutions.
$players = Read-Utf8 $PlayersCpp
if(-not $players.Contains("#include <algorithm>")) {
    $players = Replace-Once $players "#include <base/math.h>" ("#include <base/math.h>" + $NL + "#include <algorithm>") "players algorithm include"
}
if(-not $players.Contains("#include <cmath>")) {
    $players = Replace-Once $players "#include <base/math.h>" ("#include <base/math.h>" + $NL + "#include <cmath>") "players cmath include"
}
$visualStartMarker = "// S1ndrom neon visuals: accents are drawn only for players already rendered by DDNet."
$visualStart = $players.IndexOf($visualStartMarker, [StringComparison]::Ordinal)
if($visualStart -lt 0) {
    throw "Could not find the current S1ndrom visual renderer."
}
$visualEndMarker = $Tab + $Tab + "Graphics()->SetColor(1.0f, 1.0f, 1.0f, 1.0f);" + $NL + $Tab + "}"
$visualEnd = $players.IndexOf($visualEndMarker, $visualStart, [StringComparison]::Ordinal)
if($visualEnd -lt 0) {
    throw "Could not find the end of the current S1ndrom visual renderer."
}
$visualEnd += $visualEndMarker.Length

$newVisuals = @'
// S1ndrom neon visuals: configurable thick strokes, opacity and per-player colors.
// This only decorates characters that the ordinary DDNet renderer already shows.
	if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers)
	{
		const int LocalId = GameClient()->m_Snap.m_LocalClientId;
		const int DummyId = GameClient()->m_aLocalIds[!g_Config.m_ClDummy];
		const vec2 LocalPos = LocalId >= 0 ? GameClient()->m_aClients[LocalId].m_RenderPos : vec2(0.0f, 0.0f);
		const float Tick = (float)Client()->GameTick(g_Config.m_ClDummy);
		const float Pulse = 0.82f + 0.18f * (0.5f + 0.5f * std::sin(Tick * 0.16f));

		const ColorRGBA OutlineBase = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualOutlineColor));
		const ColorRGBA HaloBase = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualHaloColor));
		const ColorRGBA TracerBase = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualTracerColor));
		const ColorRGBA DummyColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualDummyColor));
		const ColorRGBA FriendsColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFriendsColor));
		const ColorRGBA FoesColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFoesColor));

		const float OutlineAlpha = std::clamp(g_Config.m_ClS1ndromVisualOutlineOpacity / 100.0f, 0.0f, 1.0f);
		const float HaloAlpha = std::clamp(g_Config.m_ClS1ndromVisualHaloOpacity / 100.0f, 0.0f, 1.0f);
		const float TracerAlpha = std::clamp(g_Config.m_ClS1ndromVisualTracerOpacity / 100.0f, 0.0f, 1.0f);
		const float OutlineWidth = (float)g_Config.m_ClS1ndromVisualOutlineThickness;
		const float HaloWidth = (float)g_Config.m_ClS1ndromVisualHaloThickness;
		const float TracerWidth = (float)g_Config.m_ClS1ndromVisualTracerThickness;

		auto DrawThickSegments = [&](const IGraphics::CLineItem *pLines, int NumLines, float Width, const ColorRGBA &Color) {
			if(Width <= 0.0f || Color.a <= 0.0f || NumLines <= 0)
				return;

			static std::vector<IGraphics::CFreeformItem> vQuads;
			vQuads.clear();
			if(vQuads.capacity() < (size_t)NumLines)
				vQuads.reserve((size_t)NumLines);
			for(int Line = 0; Line < NumLines; ++Line)
			{
				const vec2 Start(pLines[Line].m_X0, pLines[Line].m_Y0);
				const vec2 End(pLines[Line].m_X1, pLines[Line].m_Y1);
				const vec2 Delta = End - Start;
				const float Len = length(Delta);
				if(Len < 0.001f)
					continue;

				const vec2 Perp(-Delta.y / Len * Width * 0.5f, Delta.x / Len * Width * 0.5f);
				const vec2 P0 = End - Perp;
				const vec2 P1 = End + Perp;
				const vec2 P2 = Start - Perp;
				const vec2 P3 = Start + Perp;
				vQuads.emplace_back(P0.x, P0.y, P1.x, P1.y, P2.x, P2.y, P3.x, P3.y);
			}

			if(vQuads.empty())
				return;
			Graphics()->QuadsBegin();
			Graphics()->SetColor(Color.r, Color.g, Color.b, Color.a);
			Graphics()->QuadsDrawFreeform(vQuads.data(), vQuads.size());
			Graphics()->QuadsEnd();
		};

		Graphics()->TextureClear();
		for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)
		{
			if(ClientId == LocalId || !IsPlayerInfoAvailable(ClientId))
				continue;

			const auto &PlayerData = GameClient()->m_aClients[ClientId];
			const vec2 Pos = PlayerData.m_RenderPos;
			if(!ScreenRect.Inside(Pos))
				continue;

			// Class colors override effect colors only when their own switch is enabled.
			auto ResolvePlayerColor = [&](const ColorRGBA &Base) {
				if(ClientId == DummyId && g_Config.m_ClS1ndromVisualHighlightDummy)
					return DummyColor;
				if(PlayerData.m_Foe && g_Config.m_ClS1ndromVisualHighlightFoes)
					return FoesColor;
				if(PlayerData.m_Friend && g_Config.m_ClS1ndromVisualHighlightFriends)
					return FriendsColor;
				return Base;
			};

			if(g_Config.m_ClS1ndromVisualTracers && LocalId >= 0 && TracerAlpha > 0.0f)
			{
				const ColorRGBA Color = ResolvePlayerColor(TracerBase);
				const IGraphics::CLineItem Tracer(LocalPos, Pos);
				DrawThickSegments(&Tracer, 1, TracerWidth + 7.0f, Color.WithAlpha(TracerAlpha * 0.16f));
				DrawThickSegments(&Tracer, 1, TracerWidth + 3.0f, Color.WithAlpha(TracerAlpha * 0.34f));
				DrawThickSegments(&Tracer, 1, TracerWidth, Color.WithAlpha(TracerAlpha));
			}

			if(g_Config.m_ClS1ndromVisualHalo && HaloAlpha > 0.0f)
			{
				const ColorRGBA Color = ResolvePlayerColor(HaloBase);
				constexpr int Segments = 48;
				for(int Layer = 0; Layer < 3; ++Layer)
				{
					IGraphics::CLineItem Ring[Segments];
					const float Radius = 33.0f + (2 - Layer) * 2.5f;
					for(int Segment = 0; Segment < Segments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)Segments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)Segments;
						const vec2 From = Pos + vec2(std::cos(AngleA), std::sin(AngleA)) * Radius * Pulse;
						const vec2 To = Pos + vec2(std::cos(AngleB), std::sin(AngleB)) * Radius * Pulse;
						Ring[Segment] = IGraphics::CLineItem(From, To);
					}
					const float LayerScale = Layer == 2 ? 1.0f : (Layer == 1 ? 0.38f : 0.18f);
					const float Width = HaloWidth + (2 - Layer) * 3.0f;
					DrawThickSegments(Ring, Segments, Width, Color.WithAlpha(HaloAlpha * LayerScale));
				}
			}

			if(g_Config.m_ClS1ndromVisualOutline && OutlineAlpha > 0.0f)
			{
				const ColorRGBA Color = ResolvePlayerColor(OutlineBase);
				const float HalfWidth = 29.0f;
				const float HalfHeight = 36.0f;
				const float Cut = 9.0f;
				const vec2 Points[8] = {
					Pos + vec2(-HalfWidth + Cut, -HalfHeight),
					Pos + vec2(HalfWidth - Cut, -HalfHeight),
					Pos + vec2(HalfWidth, -HalfHeight + Cut),
					Pos + vec2(HalfWidth, HalfHeight - Cut),
					Pos + vec2(HalfWidth - Cut, HalfHeight),
					Pos + vec2(-HalfWidth + Cut, HalfHeight),
					Pos + vec2(-HalfWidth, HalfHeight - Cut),
					Pos + vec2(-HalfWidth, -HalfHeight + Cut)};
				IGraphics::CLineItem Box[8];
				for(int Corner = 0; Corner < 8; ++Corner)
					Box[Corner] = IGraphics::CLineItem(Points[Corner], Points[(Corner + 1) % 8]);

				DrawThickSegments(Box, 8, OutlineWidth + 8.0f, Color.WithAlpha(OutlineAlpha * 0.15f));
				DrawThickSegments(Box, 8, OutlineWidth + 4.0f, Color.WithAlpha(OutlineAlpha * 0.32f));
				DrawThickSegments(Box, 8, OutlineWidth, Color.WithAlpha(OutlineAlpha));
			}
		}
		Graphics()->SetColor(1.0f, 1.0f, 1.0f, 1.0f);
	}
'@
$players = $players.Remove($visualStart, $visualEnd - $visualStart).Insert($visualStart, $newVisuals.TrimEnd())
Write-Utf8 $PlayersCpp $players

# Expand the Visuals page into four manageable sub-pages instead of one crowded list.
$ui = Read-Utf8 $SettingsCpp
if(-not $ui.Contains("s_aVisualColorPickers[6]")) {
    $ui = Replace-Once $ui "static CButtonContainer s_aTabs[4];" ("static CButtonContainer s_aTabs[4];" + $NL + $Tab + "static int s_VisualsSubTab = 0;" + $NL + $Tab + "static CButtonContainer s_aVisualTabs[4];" + $NL + $Tab + "static CButtonContainer s_aVisualColorPickers[6];") "S1ndrom Visuals sub-page state"
}

$oldVisualPage = @'
	else
	{
		DrawCheckBox(&g_Config.m_ClS1ndromVisualOutline, "Neon player outlines", "Draw bright neon frames around players already visible in the game world");
		DrawCheckBox(&g_Config.m_ClS1ndromVisualHalo, "Pulsing halo", "Draw animated neon rings around visible players");
		DrawCheckBox(&g_Config.m_ClS1ndromVisualTracers, "Tracer lines", "Draw colored lines from your tee to visible players");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawSlider(&g_Config.m_ClS1ndromVisualIntensity, "Glow intensity", 1, 5, "x");
		DrawSlider(&g_Config.m_ClS1ndromVisualStyle, "Neon palette (0 cyan / 1 purple / 2 pink)", 0, 2, "");
		MainView.HSplitTop(10.0f, nullptr, &MainView);
		MainView.HSplitTop(22.0f, &Row, &MainView);
		Ui()->DoLabel(&Row, Localize("Dummy: violet | Friends: green | Foes: red"), 12.0f, TEXTALIGN_ML);
	}
'@

$newVisualPage = @'
	else
	{
		MainView.HSplitTop(28.0f, &TabRow, &MainView);
		TabRow.VSplitLeft(TabRow.w / 4.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[0], Localize("Outline"), s_VisualsSubTab == 0, &TabButton, IGraphics::CORNER_L))
			s_VisualsSubTab = 0;
		TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[1], Localize("Halo"), s_VisualsSubTab == 1, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 1;
		TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[2], Localize("Tracers"), s_VisualsSubTab == 2, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 2;
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Player colors"), s_VisualsSubTab == 3, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 3;

		auto DrawVisualColor = [&](int Index, const char *pLabel, unsigned int *pColor, ColorRGBA DefaultColor) {
			DoLine_ColorPicker(&s_aVisualColorPickers[Index], 25.0f, 13.0f, 5.0f, &MainView,
				Localize(pLabel), pColor, DefaultColor, false, nullptr, false);
		};

		if(s_VisualsSubTab == 0)
		{
			DrawCheckBox(&g_Config.m_ClS1ndromVisualOutline, "Enable Neon Outlines", "Draw bright neon outlines around players already visible in the game world");
			DrawVisualColor(0, "Outline color", &g_Config.m_ClS1ndromVisualOutlineColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromVisualOutlineOpacity, "Outline opacity", 0, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromVisualOutlineThickness, "Outline thickness", 1, 12, "px");
		}
		else if(s_VisualsSubTab == 1)
		{
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHalo, "Enable Pulsing Halo", "Draw animated neon rings around players already visible in the game world");
			DrawVisualColor(1, "Halo color", &g_Config.m_ClS1ndromVisualHaloColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromVisualHaloOpacity, "Halo opacity", 0, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromVisualHaloThickness, "Halo thickness", 1, 12, "px");
		}
		else if(s_VisualsSubTab == 2)
		{
			DrawCheckBox(&g_Config.m_ClS1ndromVisualTracers, "Enable Tracer Lines", "Draw lines from your tee to players already visible in the game world");
			DrawVisualColor(2, "Tracer color", &g_Config.m_ClS1ndromVisualTracerColor, ColorRGBA(1.0f, 0.28f, 0.62f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromVisualTracerOpacity, "Tracer opacity", 0, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromVisualTracerThickness, "Tracer thickness", 1, 12, "px");
		}
		else
		{
			Ui()->DoLabel_AutoLineSize(Localize("Dedicated player colors override the individual effect colors."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightDummy, "Highlight Dummy", "Use a dedicated color for your connected Dummy");
			DrawVisualColor(3, "Dummy color", &g_Config.m_ClS1ndromVisualDummyColor, ColorRGBA(0.67f, 0.25f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightFriends, "Highlight Friends", "Use a dedicated color for players in your friends list");
			DrawVisualColor(4, "Friends color", &g_Config.m_ClS1ndromVisualFriendsColor, ColorRGBA(0.12f, 1.0f, 0.50f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightFoes, "Highlight Marked Enemies", "Use a dedicated color for players in your foes list");
			DrawVisualColor(5, "Marked enemies color", &g_Config.m_ClS1ndromVisualFoesColor, ColorRGBA(1.0f, 0.12f, 0.18f, 1.0f));
		}
	}
'@
$ui = Replace-Once $ui $oldVisualPage $newVisualPage "old S1ndrom Visuals page"
Write-Utf8 $SettingsCpp $ui

Write-Host "Added independent color, opacity and thickness controls for Outline, Halo and Tracers."
Write-Host "Added working Dummy, Friends and Marked Enemies toggles with dedicated editable colors."
