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

# Saved switches and independent editable colors for the three map tile groups.
$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_COL(ClS1ndromVisualFoesColor, cl_s1ndrom_visual_foes_color, 16580495, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Dedicated marked foes visual color")'
$configExtra = @'
MACRO_CONFIG_INT(ClS1ndromVisualFreezeTiles, cl_s1ndrom_visual_freeze_tiles, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Outline freeze and live-freeze map tiles")
MACRO_CONFIG_COL(ClS1ndromVisualFreezeTilesColor, cl_s1ndrom_visual_freeze_tiles_color, 8781702, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze zone edge stripe color")
MACRO_CONFIG_INT(ClS1ndromVisualDeepFreezeTiles, cl_s1ndrom_visual_deep_freeze_tiles, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Outline deep-freeze map tiles")
MACRO_CONFIG_COL(ClS1ndromVisualDeepFreezeTilesColor, cl_s1ndrom_visual_deep_freeze_tiles_color, 12910492, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Deep-freeze zone edge stripe color")
MACRO_CONFIG_INT(ClS1ndromVisualTeleportTiles, cl_s1ndrom_visual_teleport_tiles, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Outline teleport map tiles")
MACRO_CONFIG_COL(ClS1ndromVisualTeleportTilesColor, cl_s1ndrom_visual_teleport_tiles_color, 15466403, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Teleport zone edge stripe color")
'@
if(-not $config.Contains("ClS1ndromVisualFreezeTilesColor")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + $configExtra.TrimEnd()) "S1ndrom player color config anchor"
    Write-Utf8 $ConfigPath $config
}

# Include map-tile switches in the renderer guard so the feature works even
# when all player-only neon effects are disabled.
$players = Read-Utf8 $PlayersCpp
$oldGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromTeeAura)"
$newGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromTeeAura || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles)"
$players = Replace-Once $players $oldGuard $newGuard "S1ndrom visual renderer guard"

$tileRender = @'
// S1ndrom map-zone edge stripes. Only the OUTER boundary of a contiguous
// freeze/deep-freeze/teleport region is drawn; individual tile grids are omitted.
		const CCollision *pCollision = GameClient()->Collision();
		if(pCollision->GameLayer())
		{
			const int MapWidth = pCollision->GetWidth();
			const int MapHeight = pCollision->GetHeight();
			const CTeleTile *pTeleLayer = pCollision->TeleLayer();

			const int MinTileX = std::max(0, (int)std::floor(ScreenRect.m_TopLeft.x / 32.0f));
			const int MaxTileX = std::min(MapWidth - 1, (int)std::floor(ScreenRect.m_BottomRight.x / 32.0f));
			const int MinTileY = std::max(0, (int)std::floor(ScreenRect.m_TopLeft.y / 32.0f));
			const int MaxTileY = std::min(MapHeight - 1, (int)std::floor(ScreenRect.m_BottomRight.y / 32.0f));

			std::vector<IGraphics::CLineItem> vFreezeEdges;
			std::vector<IGraphics::CLineItem> vDeepFreezeEdges;
			std::vector<IGraphics::CLineItem> vTeleportEdges;

			auto IsInsideMap = [MapWidth, MapHeight](int TileX, int TileY) {
				return TileX >= 0 && TileY >= 0 && TileX < MapWidth && TileY < MapHeight;
			};
			auto IsFreezeAt = [&](int TileX, int TileY) {
				if(!IsInsideMap(TileX, TileY))
					return false;
				const int Index = TileY * MapWidth + TileX;
				const int GameTile = pCollision->GetTileIndex(Index);
				const int FrontTile = pCollision->GetFrontTileIndex(Index);
				return GameTile == TILE_FREEZE || GameTile == TILE_LFREEZE || FrontTile == TILE_FREEZE || FrontTile == TILE_LFREEZE;
			};
			auto IsDeepFreezeAt = [&](int TileX, int TileY) {
				if(!IsInsideMap(TileX, TileY))
					return false;
				const int Index = TileY * MapWidth + TileX;
				return pCollision->GetTileIndex(Index) == TILE_DFREEZE || pCollision->GetFrontTileIndex(Index) == TILE_DFREEZE;
			};
			auto IsTeleportAt = [&](int TileX, int TileY) {
				if(!IsInsideMap(TileX, TileY) || !pTeleLayer)
					return false;
				const int TeleType = pTeleLayer[TileY * MapWidth + TileX].m_Type;
				return TeleType == TILE_TELEIN ||
					TeleType == TILE_TELEOUT ||
					TeleType == TILE_TELEINEVIL ||
					TeleType == TILE_TELEINWEAPON ||
					TeleType == TILE_TELEINHOOK ||
					TeleType == TILE_TELECHECK ||
					TeleType == TILE_TELECHECKOUT ||
					TeleType == TILE_TELECHECKIN ||
					TeleType == TILE_TELECHECKINEVIL;
			};
			auto AddExposedEdges = [](std::vector<IGraphics::CLineItem> &vEdges, int TileX, int TileY, bool Top, bool Right, bool Bottom, bool Left) {
				const float X0 = TileX * 32.0f;
				const float Y0 = TileY * 32.0f;
				const float X1 = (TileX + 1) * 32.0f;
				const float Y1 = (TileY + 1) * 32.0f;
				const float Overlap = 1.6f;
				if(Top)
					vEdges.emplace_back(vec2(X0 - Overlap, Y0), vec2(X1 + Overlap, Y0));
				if(Right)
					vEdges.emplace_back(vec2(X1, Y0 - Overlap), vec2(X1, Y1 + Overlap));
				if(Bottom)
					vEdges.emplace_back(vec2(X1 + Overlap, Y1), vec2(X0 - Overlap, Y1));
				if(Left)
					vEdges.emplace_back(vec2(X0, Y1 + Overlap), vec2(X0, Y0 - Overlap));
			};

			for(int TileY = MinTileY; TileY <= MaxTileY; ++TileY)
			{
				for(int TileX = MinTileX; TileX <= MaxTileX; ++TileX)
				{
					if(g_Config.m_ClS1ndromVisualFreezeTiles && IsFreezeAt(TileX, TileY))
					{
						AddExposedEdges(vFreezeEdges, TileX, TileY,
							!IsFreezeAt(TileX, TileY - 1),
							!IsFreezeAt(TileX + 1, TileY),
							!IsFreezeAt(TileX, TileY + 1),
							!IsFreezeAt(TileX - 1, TileY));
					}
					if(g_Config.m_ClS1ndromVisualDeepFreezeTiles && IsDeepFreezeAt(TileX, TileY))
					{
						AddExposedEdges(vDeepFreezeEdges, TileX, TileY,
							!IsDeepFreezeAt(TileX, TileY - 1),
							!IsDeepFreezeAt(TileX + 1, TileY),
							!IsDeepFreezeAt(TileX, TileY + 1),
							!IsDeepFreezeAt(TileX - 1, TileY));
					}
					if(g_Config.m_ClS1ndromVisualTeleportTiles && IsTeleportAt(TileX, TileY))
					{
						AddExposedEdges(vTeleportEdges, TileX, TileY,
							!IsTeleportAt(TileX, TileY - 1),
							!IsTeleportAt(TileX + 1, TileY),
							!IsTeleportAt(TileX, TileY + 1),
							!IsTeleportAt(TileX - 1, TileY));
					}
				}
			}

			const ColorRGBA FreezeTileColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeTilesColor));
			const ColorRGBA DeepFreezeTileColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualDeepFreezeTilesColor));
			const ColorRGBA TeleportTileColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualTeleportTilesColor));
			DrawThickSegments(vFreezeEdges.data(), (int)vFreezeEdges.size(), 8.0f, FreezeTileColor.WithAlpha(0.20f));
			DrawThickSegments(vFreezeEdges.data(), (int)vFreezeEdges.size(), 4.0f, FreezeTileColor.WithAlpha(0.96f));
			DrawThickSegments(vDeepFreezeEdges.data(), (int)vDeepFreezeEdges.size(), 8.0f, DeepFreezeTileColor.WithAlpha(0.20f));
			DrawThickSegments(vDeepFreezeEdges.data(), (int)vDeepFreezeEdges.size(), 4.0f, DeepFreezeTileColor.WithAlpha(0.96f));
			DrawThickSegments(vTeleportEdges.data(), (int)vTeleportEdges.size(), 8.0f, TeleportTileColor.WithAlpha(0.20f));
			DrawThickSegments(vTeleportEdges.data(), (int)vTeleportEdges.size(), 4.0f, TeleportTileColor.WithAlpha(0.96f));
		}
'@

$visualStartMarker = "// S1ndrom neon visuals: configurable thick strokes, opacity and per-player colors."
$visualStart = $players.IndexOf($visualStartMarker, [StringComparison]::Ordinal)
if($visualStart -lt 0) {
    throw "Could not find the current S1ndrom visual renderer."
}
$renderAnchor = $Tab + $Tab + "Graphics()->TextureClear();"
$renderPosition = $players.IndexOf($renderAnchor, $visualStart, [StringComparison]::Ordinal)
if($renderPosition -lt 0) {
    throw "Could not find the S1ndrom render insertion point."
}
$insertPosition = $players.IndexOf($NL, $renderPosition, [StringComparison]::Ordinal)
if($insertPosition -lt 0) {
    throw "Could not find the end of the S1ndrom render insertion line."
}
$players = $players.Insert($insertPosition + $NL.Length, $tileRender.TrimEnd() + $NL)
Write-Utf8 $PlayersCpp $players

# Add a dedicated fifth Visuals sub-page for the three map tile categories.
$ui = Read-Utf8 $SettingsCpp
if($ui.Contains("static CButtonContainer s_aVisualTabs[5];")) {
    $ui = Replace-Once $ui "static CButtonContainer s_aVisualTabs[5];" "static CButtonContainer s_aVisualTabs[6];" "Visuals sub-tab array with Tee Aura"
} elseif($ui.Contains("static CButtonContainer s_aVisualTabs[4];")) {
    $ui = Replace-Once $ui "static CButtonContainer s_aVisualTabs[4];" "static CButtonContainer s_aVisualTabs[5];" "Visuals sub-tab array"
} else { throw "Could not find the expected Visuals sub-tab array." }

if($ui.Contains("static CButtonContainer s_aVisualColorPickers[7];")) {
    $ui = Replace-Once $ui "static CButtonContainer s_aVisualColorPickers[7];" "static CButtonContainer s_aVisualColorPickers[10];" "Visuals color-picker array with Tee Aura"
} elseif($ui.Contains("static CButtonContainer s_aVisualColorPickers[6];")) {
    $ui = Replace-Once $ui "static CButtonContainer s_aVisualColorPickers[6];" "static CButtonContainer s_aVisualColorPickers[9];" "Visuals color-picker array"
} else { throw "Could not find the expected Visuals color-picker array." }

$oldTabs = @'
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
		TabRow.VSplitLeft(TabRow.w / 2.0f, &TabButton, &TabRow);
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Player colors"), s_VisualsSubTab == 3, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 3;
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tee Aura"), s_VisualsSubTab == 4, &TabRow, IGraphics::CORNER_R))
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
		if(DoButton_MenuTab(&s_aVisualTabs[4], Localize("Tee Aura"), s_VisualsSubTab == 4, &TabButton, IGraphics::CORNER_NONE))
			s_VisualsSubTab = 4;
		if(DoButton_MenuTab(&s_aVisualTabs[5], Localize("Tiles"), s_VisualsSubTab == 5, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 5;
'@
$ui = Replace-Once $ui $oldTabs $newTabs "five Visuals sub-tabs including Tee Aura"

$oldPlayerPage = @'
		else if(s_VisualsSubTab == 3)
		{
			Ui()->DoLabel_AutoLineSize(Localize("Dedicated player colors override the individual effect colors."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightDummy, "Highlight Dummy", "Use a dedicated color for your connected Dummy");
			DrawVisualColor(3, "Dummy color", &g_Config.m_ClS1ndromVisualDummyColor, ColorRGBA(0.67f, 0.25f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightFriends, "Highlight Friends", "Use a dedicated color for players in your friends list");
			DrawVisualColor(4, "Friends color", &g_Config.m_ClS1ndromVisualFriendsColor, ColorRGBA(0.12f, 1.0f, 0.50f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightFoes, "Highlight Marked Enemies", "Use a dedicated color for players in your foes list");
			DrawVisualColor(5, "Marked enemies color", &g_Config.m_ClS1ndromVisualFoesColor, ColorRGBA(1.0f, 0.12f, 0.18f, 1.0f));
		}
		else
		{
			DrawCheckBox(&g_Config.m_ClS1ndromTeeAura, "Enable Tee Aura", "Draw a cosmetic animated aura around your own tee");
			DrawVisualColor(6, "Aura color", &g_Config.m_ClS1ndromTeeAuraColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromTeeAuraStyle, "Aura style (0 rings / 1 orbit / 2 starburst)", 0, 2, "");
			DrawSlider(&g_Config.m_ClS1ndromTeeAuraOpacity, "Aura opacity", 0, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromTeeAuraSize, "Aura size", 60, 160, "%");
		}
'@

$newPlayerAndTilePages = @'
		else if(s_VisualsSubTab == 3)
		{
			Ui()->DoLabel_AutoLineSize(Localize("Dedicated player colors override the individual effect colors."), 12.0f, TEXTALIGN_ML, &MainView, 18.0f);
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightDummy, "Highlight Dummy", "Use a dedicated color for your connected Dummy");
			DrawVisualColor(3, "Dummy color", &g_Config.m_ClS1ndromVisualDummyColor, ColorRGBA(0.67f, 0.25f, 1.0f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightFriends, "Highlight Friends", "Use a dedicated color for players in your friends list");
			DrawVisualColor(4, "Friends color", &g_Config.m_ClS1ndromVisualFriendsColor, ColorRGBA(0.12f, 1.0f, 0.50f, 1.0f));
			DrawCheckBox(&g_Config.m_ClS1ndromVisualHighlightFoes, "Highlight Marked Enemies", "Use a dedicated color for players in your foes list");
			DrawVisualColor(5, "Marked enemies color", &g_Config.m_ClS1ndromVisualFoesColor, ColorRGBA(1.0f, 0.12f, 0.18f, 1.0f));
		}
		else if(s_VisualsSubTab == 4)
		{
			DrawCheckBox(&g_Config.m_ClS1ndromTeeAura, "Enable Tee Aura", "Draw a cosmetic animated aura around your own tee");
			DrawVisualColor(6, "Aura color", &g_Config.m_ClS1ndromTeeAuraColor, ColorRGBA(0.70f, 0.22f, 1.0f, 1.0f));
			DrawSlider(&g_Config.m_ClS1ndromTeeAuraStyle, "Aura style (0 rings / 1 orbit / 2 starburst)", 0, 2, "");
			DrawSlider(&g_Config.m_ClS1ndromTeeAuraOpacity, "Aura opacity", 0, 100, "%");
			DrawSlider(&g_Config.m_ClS1ndromTeeAuraSize, "Aura size", 60, 160, "%");
		}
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
$ui = Replace-Once $ui $oldPlayerPage $newPlayerAndTilePages "Player colors and Tee Aura Visuals pages"
Write-Utf8 $SettingsCpp $ui

Write-Host "Added clean outer-edge stripes for connected freeze, deep-freeze and teleport zones; internal tile grids are not drawn."
Write-Host "Added a dedicated Tiles page with separate switches and color pickers for each zone-edge stripe."
