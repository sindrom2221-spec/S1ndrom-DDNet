$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$ControlsHeaderPath = Join-Path $Root "src/game/client/components/controls.h"
$ControlsPath = Join-Path $Root "src/game/client/components/controls.cpp"
$SettingsPath = Join-Path $Root "src/game/client/components/menus_settings_s1ndrom.cpp"
$GameClientPath = Join-Path $Root "src/game/client/gameclient.cpp"
$NL = [string][char]10
$Tab = [string][char]9
$CRLF = [string][char]13 + $NL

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

$config = Read-Utf8 $ConfigPath
$configAnchor = 'MACRO_CONFIG_INT(ClS1ndromHotkeysY, cl_s1ndrom_hotkeys_y, 110, 0, 10000, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Active hotkeys window vertical position")'
if(-not $config.Contains("ClS1ndromAutoHammer")) {
    $config = Replace-Once $config $configAnchor ($configAnchor + $NL + 'MACRO_CONFIG_INT(ClS1ndromAutoHammer, cl_s1ndrom_auto_hammer, 0, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Switch from Gun to Hammer for one click, then return to Gun")') "Auto Hammer config anchor"
    Write-Utf8 $ConfigPath $config
}

$header = Read-Utf8 $ControlsHeaderPath
$stateAnchor = $Tab + "bool m_aS1ndromPixelWalkStepPending[NUM_DUMMIES]{};"
$stateAddition = @'
	int m_aS1ndromAutoHammerState[NUM_DUMMIES]{};
	int m_aS1ndromAutoHammerAttackTick[NUM_DUMMIES]{};
	bool m_aS1ndromAutoHammerWasFireDown[NUM_DUMMIES]{};
'@
if(-not $header.Contains("m_aS1ndromAutoHammerState")) {
    $header = Replace-Once $header $stateAnchor ($stateAnchor + $NL + $stateAddition.TrimEnd()) "Auto Hammer state anchor"
    Write-Utf8 $ControlsHeaderPath $header
}

$controls = Read-Utf8 $ControlsPath
$inputAnchor = $Tab + $Tab + "// check if we need to send input"
$autoHammerCode = @'
		// S1ndrom Auto Hammer: convert a Gun click into one Hammer swing, then restore Gun.
		const int AutoHammerDummy = g_Config.m_ClDummy;
		CNetObj_PlayerInput &AutoHammerInput = m_aInputData[AutoHammerDummy];
		const CNetObj_Character *pAutoHammerCharacter = GameClient()->m_Snap.m_pLocalCharacter;
		const bool AutoHammerFireDown = (AutoHammerInput.m_Fire & 1) != 0;
		const bool AutoHammerFirePressed = AutoHammerFireDown && !m_aS1ndromAutoHammerWasFireDown[AutoHammerDummy];
		m_aS1ndromAutoHammerWasFireDown[AutoHammerDummy] = AutoHammerFireDown;
		int &AutoHammerState = m_aS1ndromAutoHammerState[AutoHammerDummy];
		const bool AutoHammerCanRun = g_Config.m_ClS1ndromAutoHammer &&
			Client()->State() == IClient::STATE_ONLINE && pAutoHammerCharacter &&
			!GameClient()->m_Snap.m_SpecInfo.m_Active &&
			!GameClient()->m_Menus.IsActive() && !GameClient()->m_Chat.IsActive();

		if(!AutoHammerCanRun)
		{
			if(AutoHammerState != 0)
			{
				if(AutoHammerInput.m_Fire & 1)
					AutoHammerInput.m_Fire++;
				if(pAutoHammerCharacter && pAutoHammerCharacter->m_Weapon == WEAPON_HAMMER)
					AutoHammerInput.m_WantedWeapon = WEAPON_GUN + 1;
			}
			AutoHammerState = 0;
		}
		else
		{
			switch(AutoHammerState)
			{
			case 0:
				if(AutoHammerFirePressed && pAutoHammerCharacter->m_Weapon == WEAPON_GUN)
				{
					if(AutoHammerInput.m_Fire & 1)
						AutoHammerInput.m_Fire++;
					AutoHammerInput.m_WantedWeapon = WEAPON_HAMMER + 1;
					AutoHammerState = 1;
				}
				break;
			case 1:
				AutoHammerInput.m_WantedWeapon = WEAPON_HAMMER + 1;
				if(pAutoHammerCharacter->m_Weapon == WEAPON_HAMMER)
				{
					m_aS1ndromAutoHammerAttackTick[AutoHammerDummy] = pAutoHammerCharacter->m_AttackTick;
					if((AutoHammerInput.m_Fire & 1) == 0)
						AutoHammerInput.m_Fire++;
					AutoHammerState = 2;
				}
				break;
			case 2:
				// Keep the Hammer fire input active until the server confirms the swing.
				if(pAutoHammerCharacter->m_AttackTick != m_aS1ndromAutoHammerAttackTick[AutoHammerDummy])
				{
					if(AutoHammerInput.m_Fire & 1)
						AutoHammerInput.m_Fire++;
					AutoHammerInput.m_WantedWeapon = WEAPON_GUN + 1;
					AutoHammerState = 3;
				}
				else if((AutoHammerInput.m_Fire & 1) == 0)
					AutoHammerInput.m_Fire++;
				break;
			case 3:
				AutoHammerInput.m_WantedWeapon = WEAPON_GUN + 1;
				if(pAutoHammerCharacter->m_Weapon == WEAPON_GUN)
				{
					AutoHammerInput.m_WantedWeapon = 0;
					AutoHammerState = 0;
				}
				break;
			default:
				AutoHammerState = 0;
				break;
			}
		}

'@
if(-not $controls.Contains("S1ndrom Auto Hammer: convert a Gun click")) {
    $controls = Replace-Once $controls $inputAnchor ($autoHammerCode.TrimEnd() + $NL + $inputAnchor) "SnapInput Auto Hammer insertion point"
    Write-Utf8 $ControlsPath $controls
}

$ui = Read-Utf8 $SettingsPath
if(-not $ui.Contains("Auto Hammer key")) {
    $ui = Replace-Once $ui "static CButtonContainer s_aBindReaders[6];" "static CButtonContainer s_aBindReaders[7];" "bind reader array"
    $ui = Replace-Once $ui "static CButtonContainer s_aBindClear[6];" "static CButtonContainer s_aBindClear[7];" "bind clear array"
    $oldBinds = @'
	static CBindSlot s_aBinds[6] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT};
'@
    $newBinds = @'
	static CBindSlot s_aBinds[7] = {
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT, EMPTY_BIND_SLOT, EMPTY_BIND_SLOT,
		EMPTY_BIND_SLOT};
'@
    $ui = Replace-Once $ui $oldBinds $newBinds "bind slot array"
    $ui = Replace-Once $ui "const char *apCommands[6] = {" "const char *apCommands[7] = {" "bind command array"
    $oldCommand = $Tab + $Tab + '"+toggle cl_dummy_hammer 1 0"};'
    $newCommand = $Tab + $Tab + '"+toggle cl_dummy_hammer 1 0",' + $NL + $Tab + $Tab + '"toggle cl_s1ndrom_auto_hammer 0 1"' + $NL + $Tab + $Tab + '};'
    $ui = Replace-Once $ui $oldCommand $newCommand "bind command list"
    $ui = Replace-Once $ui "for(int i = 0; i < 6; ++i)" "for(int i = 0; i < 7; ++i)" "bind initialization loop"
    $bindUiAnchor = @'
		DrawBind(5, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
		Ui()->DoToolTip(&s_aBindReaders[5], &MainView, Localize("Hold the assigned key to make Dummy hammer. The game's server still limits actual hit cooldown."));
'@
    $bindUiAddition = @'
		DrawBind(5, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
		Ui()->DoToolTip(&s_aBindReaders[5], &MainView, Localize("Hold the assigned key to make Dummy hammer. The game's server still limits actual hit cooldown."));
		MainView.HSplitTop(8.0f, nullptr, &MainView);
		DrawCheckBox(&g_Config.m_ClS1ndromAutoHammer, "Auto Hammer", "When firing with Gun, switch to Hammer for one swing and automatically return to Gun");
		DrawBind(6, "Auto Hammer key", "toggle cl_s1ndrom_auto_hammer 0 1");
'@
    $ui = Replace-Once $ui $bindUiAnchor $bindUiAddition "Auto Hammer settings UI"
    Write-Utf8 $SettingsPath $ui
}

$gameClient = Read-Utf8 $GameClientPath
if(-not $gameClient.Contains("ShowAutoHammer")) {
    $gameClient = Replace-Once $gameClient "const bool ShowAutoAled = g_Config.m_ClAutoAled != 0;" ("const bool ShowAutoAled = g_Config.m_ClAutoAled != 0;" + $NL + $Tab + $Tab + "const bool ShowAutoHammer = g_Config.m_ClS1ndromAutoHammer != 0;") "active hotkeys Auto Hammer state"
    $gameClient = Replace-Once $gameClient "const int ActiveCount = (int)ShowAvoid + (int)ShowAim + (int)ShowPixelWalk + (int)ShowAutoAled;" "const int ActiveCount = (int)ShowAvoid + (int)ShowAim + (int)ShowPixelWalk + (int)ShowAutoAled + (int)ShowAutoHammer;" "active hotkeys row count"
    $gameClient = Replace-Once $gameClient 'DrawActiveRow(ShowAutoAled, "Auto Aled");' ('DrawActiveRow(ShowAutoAled, "Auto Aled");' + $NL + $Tab + $Tab + $Tab + 'DrawActiveRow(ShowAutoHammer, "Auto Hammer");') "active hotkeys Auto Hammer row"
    Write-Utf8 $GameClientPath $gameClient
}

Write-Host "Installed toggleable Auto Hammer: one Gun click, one Hammer swing, automatic return to Gun."
