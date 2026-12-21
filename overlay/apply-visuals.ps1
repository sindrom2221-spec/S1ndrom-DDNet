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
    [IO.File]::WriteAllText($Path.Replace($CRLF, $NL), $Text.Replace($CRLF, $NL), [Text.UTF8Encoding]::new($false))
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

# Persist the neon visual settings in the normal DDNet client config.
$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_INT(ClS1ndromDummyHammerInterval, cl_s1ndrom_dummy_hammer_interval, 1, 1, 25, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Game ticks between automatic dummy hammer inputs; 1 is fastest")'
$configVisuals = @'
MACRO_CONFIG_INT(ClS1ndromVisualOutline, cl_s1ndrom_visual_outline, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Draw neon outlines around visible players")
MACRO_CONFIG_INT(ClS1ndromVisualHalo, cl_s1ndrom_visual_halo, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Draw pulsing neon halos around visible players")
MACRO_CONFIG_INT(ClS1ndromVisualTracers, cl_s1ndrom_visual_tracers, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Draw tracer lines from the local tee to visible players")
MACRO_CONFIG_INT(ClS1ndromVisualIntensity, cl_s1ndrom_visual_intensity, 3, 1, 5, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Neon visual effect intensity")
MACRO_CONFIG_INT(ClS1ndromVisualStyle, cl_s1ndrom_visual_style, 0, 0, 2, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Neon palette: 0 cyan, 1 purple, 2 pink")
'@
if(-not $config.Contains("ClS1ndromVisualOutline")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + $configVisuals.TrimEnd()) "Dummy hammer config anchor"
    Write-Utf8 $ConfigPath $config
}

# Render only on-screen players that the normal DDNet player renderer is already drawing.
# This adds cosmetic world-space accents; it does not search for players behind walls.
$players = Read-Utf8 $PlayersCpp
if(-not $players.Contains("#include <cmath>")) {
    $players = Replace-Once $players "#include <base/math.h>" ("#include <base/math.h>" + $NL + "#include <cmath>") "players math include"
}
$renderEndMarker = $NL + "}" + $NL + $NL + "void CPlayers::CreateNinjaTeeRenderInfo()"
if(-not $players.Contains("S1ndrom neon visuals")) {
    $renderEnd = $players.IndexOf($renderEndMarker, [StringComparison]::Ordinal)
    if($renderEnd -lt 0 -or $players.IndexOf($renderEndMarker, $renderEnd + $renderEndMarker.Length, [StringComparison]::Ordinal) -ge 0) {
        throw "Could not uniquely locate the end of CPlayers::OnRender."
    }
    $visualRender = @'

	// S1ndrom neon visuals: accents are drawn only for players already rendered by DDNet.
	if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers)
	{
		const int LocalId = GameClient()->m_Snap.m_LocalClientId;
		const int DummyId = GameClient()->m_aLocalIds[!g_Config.m_ClDummy];
		const vec2 LocalPos = LocalId >= 0 ? GameClient()->m_aClients[LocalId].m_RenderPos : vec2(0.0f, 0.0f);
		const float Tick = (float)Client()->GameTick(g_Config.m_ClDummy);
		const float Pulse = 0.65f + 0.35f * (0.5f + 0.5f * std::sin(Tick * 0.16f));
		const float Intensity = 0.35f + 0.16f * (float)(g_Config.m_ClS1ndromVisualIntensity - 1);

		Graphics()->TextureClear();
		for(int ClientId = 0; ClientId < MAX_CLIENTS; ++ClientId)
		{
			if(ClientId == LocalId || !IsPlayerInfoAvailable(ClientId))
				continue;

			const auto &PlayerData = GameClient()->m_aClients[ClientId];
			const vec2 Pos = PlayerData.m_RenderPos;
			if(!ScreenRect.Inside(Pos))
				continue;

			float Red = 0.08f;
			float Green = 0.90f;
			float Blue = 1.0f;
			if(g_Config.m_ClS1ndromVisualStyle == 1)
			{
				Red = 0.68f;
				Green = 0.24f;
				Blue = 1.0f;
			}
			else if(g_Config.m_ClS1ndromVisualStyle == 2)
			{
				Red = 1.0f;
				Green = 0.20f;
				Blue = 0.52f;
			}

			if(ClientId == DummyId)
			{
				Red = 0.72f;
				Green = 0.34f;
				Blue = 1.0f;
			}
			else if(PlayerData.m_Foe)
			{
				Red = 1.0f;
				Green = 0.18f;
				Blue = 0.22f;
			}
			else if(PlayerData.m_Friend)
			{
				Red = 0.10f;
				Green = 1.0f;
				Blue = 0.62f;
			}

			if(g_Config.m_ClS1ndromVisualTracers && LocalId >= 0)
			{
				IGraphics::CLineItem Tracer(LocalPos, Pos);
				Graphics()->LinesBegin();
				Graphics()->SetColor(Red, Green, Blue, 0.28f * Intensity * Pulse);
				Graphics()->LinesDraw(&Tracer, 1);
				Graphics()->LinesEnd();
			}

			if(g_Config.m_ClS1ndromVisualHalo)
			{
				constexpr int Segments = 32;
				for(int Layer = 0; Layer < 3; ++Layer)
				{
					IGraphics::CLineItem Ring[Segments];
					const float Radius = 31.0f + Layer * 3.0f;
					for(int Segment = 0; Segment < Segments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)Segments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)Segments;
						const vec2 From = Pos + vec2(std::cos(AngleA), std::sin(AngleA)) * Radius;
						const vec2 To = Pos + vec2(std::cos(AngleB), std::sin(AngleB)) * Radius;
						Ring[Segment] = IGraphics::CLineItem(From, To);
					}
					const float Alpha = (0.18f - 0.035f * Layer) * Intensity * Pulse;
					Graphics()->LinesBegin();
					Graphics()->SetColor(Red, Green, Blue, Alpha);
					Graphics()->LinesDraw(Ring, Segments);
					Graphics()->LinesEnd();
				}
			}

			if(g_Config.m_ClS1ndromVisualOutline)
			{
				for(int Layer = 2; Layer >= 0; --Layer)
				{
					const float HalfWidth = 27.0f + Layer * 2.0f;
					const float HalfHeight = 34.0f + Layer * 2.0f;
					const float Cut = 8.0f;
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

					const float Alpha = (Layer == 0 ? 0.56f : (Layer == 1 ? 0.24f : 0.10f)) * Intensity * Pulse;
					Graphics()->LinesBegin();
					Graphics()->SetColor(Red, Green, Blue, Alpha);
					Graphics()->LinesDraw(Box, 8);
					Graphics()->LinesEnd();
				}
			}
		}
		Graphics()->SetColor(1.0f, 1.0f, 1.0f, 1.0f);
	}
'@
    $players = $players.Insert($renderEnd, $visualRender)
    Write-Utf8 $PlayersCpp $players
}

# Add the fourth tab without replacing any of the existing Aim, Movement or Assist settings.
$ui = Read-Utf8 $SettingsCpp
$ui = Replace-Once $ui "static CButtonContainer s_aTabs[3];" "static CButtonContainer s_aTabs[4];" "S1ndrom tab button array"

$tabsOld = @'
	MainView.HSplitTop(30.0f, &TabRow, &MainView);
	TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[0], Localize("Aim"), s_SelectedTab == 0, &TabButton, IGraphics::CORNER_L))
		s_SelectedTab = 0;
	TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[1], Localize("Movement"), s_SelectedTab == 1, &TabButton, IGraphics::CORNER_NONE))
		s_SelectedTab = 1;
	if(DoButton_MenuTab(&s_aTabs[2], Localize("Assist"), s_SelectedTab == 2, &TabRow, IGraphics::CORNER_R))
		s_SelectedTab = 2;
'@
$tabsNew = @'
	MainView.HSplitTop(30.0f, &TabRow, &MainView);
	TabRow.VSplitLeft(TabRow.w / 4.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[0], Localize("Aim"), s_SelectedTab == 0, &TabButton, IGraphics::CORNER_L))
		s_SelectedTab = 0;
	TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[1], Localize("Movement"), s_SelectedTab == 1, &TabButton, IGraphics::CORNER_NONE))
		s_SelectedTab = 1;
	TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
	if(DoButton_MenuTab(&s_aTabs[2], Localize("Assist"), s_SelectedTab == 2, &TabButton, IGraphics::CORNER_NONE))
		s_SelectedTab = 2;
	if(DoButton_MenuTab(&s_aTabs[3], Localize("VISUALS"), s_SelectedTab == 3, &TabRow, IGraphics::CORNER_R))
		s_SelectedTab = 3;
'@
$ui = Replace-Once $ui $tabsOld $tabsNew "S1ndrom tab row"

$assistPrefixOld = $Tab + "else" + $NL + $Tab + "{" + $NL + $Tab + $Tab + "DrawCheckBox(&g_Config.m_ClAutoAled,"
$assistPrefixNew = $Tab + "else if(s_SelectedTab == 2)" + $NL + $Tab + "{" + $NL + $Tab + $Tab + "DrawCheckBox(&g_Config.m_ClAutoAled,"
$ui = Replace-Once $ui $assistPrefixOld $assistPrefixNew "Assist tab branch"

$assistEndOld = @'
		DrawBind(5, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
	}
}
'@
$assistEndNew = @'
		DrawBind(5, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
	}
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
}
'@
$ui = Replace-Once $ui $assistEndOld $assistEndNew "Assist tab end"
Write-Utf8 $SettingsCpp $ui

Write-Host "Added S1ndrom VISUALS tab, neon outlines, pulsing halos, tracers, intensity and palette settings."
