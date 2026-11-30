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
MACRO_CONFIG_COL(ClS1ndromVisualFreezeTilesColor, cl_s1ndrom_visual_freeze_tiles_color, 8781702, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Freeze tile outline color")
MACRO_CONFIG_INT(ClS1ndromVisualDeepFreezeTiles, cl_s1ndrom_visual_deep_freeze_tiles, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Outline deep-freeze map tiles")
MACRO_CONFIG_COL(ClS1ndromVisualDeepFreezeTilesColor, cl_s1ndrom_visual_deep_freeze_tiles_color, 12910492, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Deep-freeze tile outline color")
MACRO_CONFIG_INT(ClS1ndromVisualTeleportTiles, cl_s1ndrom_visual_teleport_tiles, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Outline teleport map tiles")
MACRO_CONFIG_COL(ClS1ndromVisualTeleportTilesColor, cl_s1ndrom_visual_teleport_tiles_color, 15466403, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Teleport tile outline color")
'@
if(-not $config.Contains("ClS1ndromVisualFreezeTilesColor")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + $configExtra.TrimEnd()) "S1ndrom player color config anchor"
    Write-Utf8 $ConfigPath $config
}

# Include map-tile switches in the renderer guard so the feature works even
# when all player-only neon effects are disabled.
$players = Read-Utf8 $PlayersCpp
$oldGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers)"
$newGuard = "if(g_Config.m_ClS1ndromVisualOutline || g_Config.m_ClS1ndromVisualHalo || g_Config.m_ClS1ndromVisualTracers || g_Config.m_ClS1ndromVisualFreezeTiles || g_Config.m_ClS1ndromVisualDeepFreezeTiles || g_Config.m_ClS1ndromVisualTeleportTiles)"
$players = Replace-Once $players $oldGuard $newGuard "S1ndrom visual renderer guard"

$tileRender = @'
// S1ndrom map tile outlines. Drawn in world coordinates, below the tees.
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

			std::vector<IGraphics::CLineItem> vFreezeTileLines;
			std::vector<IGraphics::CLineItem> vDeepFreezeTileLines;
			std::vector<IGraphics::CLineItem> vTeleportTileLines;

			auto AddTileOutline = [](std::vector<IGraphics::CLineItem> &vLines, int TileX, int TileY) {
				const float Left = TileX * 32.0f + 1.5f;
				const float Top = TileY * 32.0f + 1.5f;
				const float Right = (TileX + 1) * 32.0f - 1.5f;
				const float Bottom = (TileY + 1) * 32.0f - 1.5f;
				const vec2 TopLeft(Left, Top);
				const vec2 TopRight(Right, Top);
				const vec2 BottomRight(Right, Bottom);
				const vec2 BottomLeft(Left, Bottom);
				vLines.emplace_back(TopLeft, TopRight);
				vLines.emplace_back(TopRight, BottomRight);
				vLines.emplace_back(BottomRight, BottomLeft);
				vLines.emplace_back(BottomLeft, TopLeft);
			};

			for(int TileY = MinTileY; TileY <= MaxTileY; ++TileY)
			{
				for(int TileX = MinTileX; TileX <= MaxTileX; ++TileX)
				{
					const int Index = TileY * MapWidth + TileX;
					const int GameTile = pCollision->GetTileIndex(Index);
					const int FrontTile = pCollision->GetFrontTileIndex(Index);

					if(g_Config.m_ClS1ndromVisualFreezeTiles &&
						(GameTile == TILE_FREEZE || GameTile == TILE_LFREEZE || FrontTile == TILE_FREEZE || FrontTile == TILE_LFREEZE))
						AddTileOutline(vFreezeTileLines, TileX, TileY);

					if(g_Config.m_ClS1ndromVisualDeepFreezeTiles &&
						(GameTile == TILE_DFREEZE || FrontTile == TILE_DFREEZE))
						AddTileOutline(vDeepFreezeTileLines, TileX, TileY);

					if(g_Config.m_ClS1ndromVisualTeleportTiles && pTeleLayer)
					{
						const int TeleType = pTeleLayer[Index].m_Type;
						const bool IsTeleportTile =
							TeleType == TILE_TELEIN ||
							TeleType == TILE_TELEOUT ||
							TeleType == TILE_TELEINEVIL ||
							TeleType == TILE_TELEINWEAPON ||
							TeleType == TILE_TELEINHOOK ||
							TeleType == TILE_TELECHECK ||
							TeleType == TILE_TELECHECKOUT ||
							TeleType == TILE_TELECHECKIN ||
							TeleType == TILE_TELECHECKINEVIL;
						if(IsTeleportTile)
							AddTileOutline(vTeleportTileLines, TileX, TileY);
					}
				}
			}

			const ColorRGBA FreezeTileColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualFreezeTilesColor));
			const ColorRGBA DeepFreezeTileColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualDeepFreezeTilesColor));
			const ColorRGBA TeleportTileColor = color_cast<ColorRGBA>(ColorHSLA(g_Config.m_ClS1ndromVisualTeleportTilesColor));
			DrawThickSegments(vFreezeTileLines.data(), (int)vFreezeTileLines.size(), 3.0f, FreezeTileColor.WithAlpha(0.96f));
			DrawThickSegments(vDeepFreezeTileLines.data(), (int)vDeepFreezeTileLines.size(), 3.0f, DeepFreezeTileColor.WithAlpha(0.96f));
			DrawThickSegments(vTeleportTileLines.data(), (int)vTeleportTileLines.size(), 3.0f, TeleportTileColor.WithAlpha(0.96f));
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
$ui = Replace-Once $ui "static CButtonContainer s_aVisualTabs[4];" "static CButtonContainer s_aVisualTabs[5];" "Visuals sub-tab array"
$ui = Replace-Once $ui "static CButtonContainer s_aVisualColorPickers[6];" "static CButtonContainer s_aVisualColorPickers[9];" "Visuals color-picker array"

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
		if(DoButton_MenuTab(&s_aVisualTabs[3], Localize("Player colors"), s_VisualsSubTab == 3, &TabRow, IGraphics::CORNER_R))
			s_VisualsSubTab = 3;
'@
$newTabs = @'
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
$ui = Replace-Once $ui $oldTabs $newTabs "four Visuals sub-tabs"

$oldPlayerPage = @'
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
$ui = Replace-Once $ui $oldPlayerPage $newPlayerAndTilePages "Player colors Visuals page"
Write-Utf8 $SettingsCpp $ui

Write-Host "Added configurable outlines for freeze, deep-freeze and teleport map tiles."
Write-Host "Added a dedicated Tiles page with separate switches and color pickers."
