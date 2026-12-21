$ErrorActionPreference = "Stop"
$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$ControlsPath = Join-Path $Root "src/game/client/components/controls.cpp"
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$NL = [Environment]::NewLine
function Read-Utf8([string]$Path) { return [IO.File]::ReadAllText($Path) }
function Write-Utf8([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false)) }
function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    $First = $Text.IndexOf($Old, [StringComparison]::Ordinal)
    if($First -lt 0 -or $Text.IndexOf($Old, $First + $Old.Length, [StringComparison]::Ordinal) -ge 0) { throw "Expected exactly one occurrence of '$Label'." }
    return $Text.Remove($First, $Old.Length).Insert($First, $New)
}
$config = Read-Utf8 $ConfigPath
if(-not $config.Contains("ClS1ndromGoresMode")) {
    $anchor = 'MACRO_CONFIG_INT(ClS1ndromDummyHammerInterval, cl_s1ndrom_dummy_hammer_interval, 1, 1, 25, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Game ticks between automatic dummy hammer inputs; 1 is fastest")'
    $addition = @'
MACRO_CONFIG_INT(ClS1ndromGoresMode, cl_s1ndrom_gores_mode, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Enable BestClient-style Gores weapon handling")
MACRO_CONFIG_INT(ClS1ndromGoresModeDisableIfWeapons, cl_s1ndrom_gores_mode_disable_weapons, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Disable Gores mode while holding shotgun, grenade or laser")
'@
    $config = Replace-Once $config $anchor ($anchor + $NL + $addition.TrimEnd()) "S1ndrom dummy hammer config anchor"
    Write-Utf8 $ConfigPath $config
}
$controls = Read-Utf8 $ControlsPath
$snapStart = $controls.IndexOf("int CControls::SnapInput(int *pData)", [StringComparison]::Ordinal)
if($snapStart -lt 0) { throw "Could not find CControls::SnapInput." }
$snapBody = $controls.IndexOf("{", $snapStart, [StringComparison]::Ordinal)
$snapAnchor = $controls.IndexOf("// update player state", $snapBody, [StringComparison]::Ordinal)
if($snapBody -lt 0 -or $snapAnchor -lt 0) { throw "Could not find the SnapInput update anchor." }
$snapBlock = $controls.Substring($snapBody, $snapAnchor - $snapBody)
if(-not $snapBlock.Contains("m_ClS1ndromGoresMode")) {
    $goresUpdate = @'
	if(g_Config.m_ClS1ndromGoresMode && GameClient()->m_Snap.m_pLocalCharacter)
	{
		const int CurWeapon = GameClient()->m_Snap.m_pLocalCharacter->m_Weapon;
		const bool HeavyWeapon = CurWeapon == WEAPON_GRENADE || CurWeapon == WEAPON_LASER || CurWeapon == WEAPON_SHOTGUN;
		if(!(g_Config.m_ClS1ndromGoresModeDisableIfWeapons && HeavyWeapon) && CurWeapon == WEAPON_HAMMER)
			m_aInputData[g_Config.m_ClDummy].m_WantedWeapon = WEAPON_GUN + 1;
	}

'@
    $controls = $controls.Insert($snapBody + 1, $goresUpdate)
}
$counterStart = $controls.IndexOf("void CControls::ConKeyInputCounter(", [StringComparison]::Ordinal)
$counterEnd = $controls.IndexOf("struct CInputSet", $counterStart, [StringComparison]::Ordinal)
if($counterStart -lt 0 -or $counterEnd -lt 0) { throw "Could not isolate ConKeyInputCounter." }
$counter = $controls.Substring($counterStart, $counterEnd - $counterStart)
if(-not $counter.Contains("m_ClS1ndromGoresMode")) {
    $anchor = "	*pVariable &= INPUT_STATE_MASK;"
    $replacement = @'
	*pVariable &= INPUT_STATE_MASK;
	if(pVariable == &pState->m_pControls->m_aInputData[g_Config.m_ClDummy].m_Fire && g_Config.m_ClS1ndromGoresMode)
	{
		const auto *pLocalCharacter = pState->m_pControls->GameClient()->m_Snap.m_pLocalCharacter;
		const bool HeavyWeapon = pLocalCharacter &&
			(pLocalCharacter->m_Weapon == WEAPON_GRENADE || pLocalCharacter->m_Weapon == WEAPON_LASER || pLocalCharacter->m_Weapon == WEAPON_SHOTGUN);
		if(!(g_Config.m_ClS1ndromGoresModeDisableIfWeapons && HeavyWeapon))
		{
			const bool Pressed = pResult->GetInteger(0) != 0;
			int *pPrevWeapon = &pState->m_pControls->m_aInputData[g_Config.m_ClDummy].m_PrevWeapon;
			if(((*pPrevWeapon) & 1) != Pressed)
				(*pPrevWeapon)++;
			*pPrevWeapon &= INPUT_STATE_MASK;
			pState->m_pControls->m_aInputData[g_Config.m_ClDummy].m_WantedWeapon = 0;
		}
	}
'@
    $counter = Replace-Once $counter $anchor $replacement.TrimEnd() "fire input Gores hook"
    $controls = $controls.Remove($counterStart, $counterEnd - $counterStart).Insert($counterStart, $counter)
}
Write-Utf8 $ControlsPath $controls
$settings = Read-Utf8 $SettingsPath
if(-not $settings.Contains("m_ClS1ndromGoresMode")) {
    $anchor = @'
		DrawBind(1, "Auto Aled key", "toggle cl_auto_aled");
'@
    $addition = @'
		DrawBind(4, "Auto Aled key", "toggle cl_auto_aled");
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawCheckBox(&g_Config.m_ClS1ndromGoresMode, "Gores Mode", "Automatically switches from hammer to gun and applies Gores-style fire weapon handling");
		DrawCheckBox(&g_Config.m_ClS1ndromGoresModeDisableIfWeapons, "Disable with heavy weapons", "Temporarily pauses Gores Mode while holding shotgun, grenade or laser");
'@
    $settings = Replace-Once $settings $anchor $addition.TrimEnd() "final S1ndrom Assist Auto Aled bind"
    Write-Utf8 $SettingsPath $settings
}
Write-Host "Added configurable BestClient-style Gores Mode to S1ndrom."
