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
$configAnchor = 'MACRO_CONFIG_COL(ClS1ndromVisualTeleportTilesColor, cl_s1ndrom_visual_teleport_tiles_color, 15466403, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Teleport tile outline color")'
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
$oldGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles)"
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
	else if(!S1ndromLocalFrozen)
		s_S1ndromFreezeLightningStart = -1.0;
	s_S1ndromWasLocalFrozen = S1ndromLocalFrozen;
'@
$detectAnchor = $Tab + "ScreenRect.Expand(PlayerBorderBuffer);"
$players = Replace-Once $players $detectAnchor ($detectAnchor + $NL + $freezeDetection.TrimEnd()) "ScreenRect expansion in CPlayers::OnRender"

$lightningRender = @'
// S1ndrom freeze-entry lightning: a short bolt, bright core and expanding impact ring.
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
					const vec2 BoltPoints[7] = {
						Pos + vec2(-7.0f, -138.0f),
						Pos + vec2(5.0f, -116.0f),
						Pos + vec2(-9.0f, -94.0f),
						Pos + vec2(12.0f, -72.0f),
						Pos + vec2(-4.0f, -51.0f),
						Pos + vec2(8.0f, -30.0f),
						Pos + vec2(1.0f, -14.0f)};
					IGraphics::CLineItem Lightning[9];
					for(int Segment = 0; Segment < 6; ++Segment)
						Lightning[Segment] = IGraphics::CLineItem(BoltPoints[Segment], BoltPoints[Segment + 1]);
					Lightning[6] = IGraphics::CLineItem(BoltPoints[2], BoltPoints[2] + vec2(-25.0f, 9.0f));
					Lightning[7] = IGraphics::CLineItem(BoltPoints[4], BoltPoints[4] + vec2(22.0f, 8.0f));
					Lightning[8] = IGraphics::CLineItem(BoltPoints[5], BoltPoints[5] + vec2(-17.0f, 7.0f));

					DrawThickSegments(Lightning, 9, 15.0f, BoltColor.WithAlpha(Strength * Fade * 0.20f));
					DrawThickSegments(Lightning, 9, 7.0f, BoltColor.WithAlpha(Strength * Fade * 0.52f));
					DrawThickSegments(Lightning, 9, 3.0f, ColorRGBA(1.0f, 1.0f, 1.0f, Strength * Fade));

					constexpr int ImpactSegments = 32;
					IGraphics::CLineItem ImpactRing[ImpactSegments];
					const float Radius = 10.0f + Progress * 28.0f;
					for(int Segment = 0; Segment < ImpactSegments; ++Segment)
					{
						const float AngleA = 2.0f * pi * (float)Segment / (float)ImpactSegments;
						const float AngleB = 2.0f * pi * (float)(Segment + 1) / (float)ImpactSegments;
						const vec2 From = Pos + vec2(std::cos(AngleA), std::sin(AngleA)) * Radius;
						const vec2 To = Pos + vec2(std::cos(AngleB), std::sin(AngleB)) * Radius;
						ImpactRing[Segment] = IGraphics::CLineItem(From, To);
					}
					DrawThickSegments(ImpactRing, ImpactSegments, 3.0f, BoltColor.WithAlpha(Strength * Fade * 0.72f));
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

# Add a dedicated Freeze FX sub-page to the existing Visuals tabs.
$ui = Read-Utf8 $SettingsCpp
$ui = Replace-Once $ui "static CButtonContainer s_aVisualTabs[5];" "static CButtonContainer s_aVisualTabs[6];" "Visuals tab button array"
$ui = Replace-Once $ui "static CButtonContainer s_aVisualColorPickers[9];" "static CButtonContainer s_aVisualColorPickers[10];" "Visuals color picker array"

$oldTabs = @'
		MainView.HSplitTop(28.0f, &TabRow, &MainView);
		TabRow.VSplitLeft(TabRow.w / 5.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[0], Localize("Outline"), s_VisualsSubTab == 0, &TabButton, IGraphics::CORNER_L))
			s_VisualsSubTab = 0;
		TabRow.VSplitLeft(TabRow.w / 4.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[1], Localize("Halo"), s_VisualsSubTab == 1, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 1;
		TabRow.VSplitLeft(TabRow.w / 3.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[2], Localize("Tracers"), s_VisualsSubTab == 2, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 2;
		TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Players"), s_VisualsSubTab == 3, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 3;
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tiles"), s_VisualsSubTab == 4, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 4;
'@
$newTabs = @'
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
$ui = Replace-Once $ui $oldTabs $newTabs "five Visuals sub-tabs"

$oldTileBranch = @'
		else
		{
			Ui()->DoLabel_AutoLineSize(Localize("Each tile type has its own switch and editable outline color."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeTiles, "Freeze outline", "Outline normal freeze and live-freeze tiles");
			DrawVisualColor(6, "Freeze color", &g_Config.m_ClS1ndromVisualFreezeTilesColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Deep freeze outline", "Outline deep-freeze tiles");
			DrawVisualColor(7, "Deep freeze color", &g_Config.m_ClS1ndromVisualDeepFreezeTilesColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualTeleportTiles, "Teleport outline", "Outline teleport entrances, exits and checkpoints");
			DrawVisualColor(8, "Teleport color", &g_Config.m_ClS1ndromVisualTeleportTilesColor, ColorRGBA(1.0f, 0.70f, 0.08f, 1.0f));
		}
'@
$newTileAndFreezeBranches = @'
		else if(s_VisualsSubTab == 4)
		{
			Ui()->DoLabel_AutoLineSize(Localize("Each tile type has its own switch and editable outline color."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeTiles, "Freeze outline", "Outline normal freeze and live-freeze tiles");
			DrawVisualColor(6, "Freeze color", &g_Config.m_ClS1ndromVisualFreezeTilesColor, ColorRGBA(0.05f, 0.88f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Deep freeze outline", "Outline deep-freeze tiles");
			DrawVisualColor(7, "Deep freeze color", &g_Config.m_ClS1ndromVisualDeepFreezeTilesColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualTeleportTiles, "Teleport outline", "Outline teleport entrances, exits and checkpoints");
			DrawVisualColor(8, "Teleport color", &g_Config.m_ClS1ndromVisualTeleportTilesColor, ColorRGBA(1.0f, 0.70f, 0.08f, 1.0f));
		}
		else
		{
			Ui()->DoLabel_AutoLineSize(Localize("A lightning bolt appears when your local tee enters freeze."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualFreezeLightning, "Lightning on freeze", "Show a short lightning strike when your tee becomes frozen");
			DrawVisualColor(9, "Lightning color", &g_Config.m_ClS1ndromVisualFreezeLightningColor, ColorRGBA(1.0f, 0.82f, 0.12f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromVisualFreezeLightningIntensity, "Lightning brightness", 10, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromVisualFreezeLightningDuration, "Lightning duration", 150, 1200, "ms");
		}
'@
$ui = Replace-Once $ui $oldTileBranch $newTileAndFreezeBranches "Tiles Visuals page"
Write-Utf8 $SettingsCpp $ui

Write-Host "Added a local freeze-entry lightning strike with a bright core and expanding impact ring."
Write-Host "Added a Freeze FX page with independent enable, color, brightness and duration settings."
