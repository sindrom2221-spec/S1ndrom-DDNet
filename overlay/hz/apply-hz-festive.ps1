$ErrorActionPreference = "Stop"

$Base = if ($env:GITHUB_WORKSPACE) { $env:GITHUB_WORKSPACE } else { Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
$Root = Join-Path $Base "ddnet-source"
if(-not (Test-Path $Root)) {
	throw "ddnet-source folder not found at: $Root"
}
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$NL = [string][char]10

$Config = [IO.File]::ReadAllText($ConfigPath).Replace("`r`n", $NL)
$Anchor = "MACRO_CONFIG_INT(ClHzGrenadeTrajectory,"
$Idx = $Config.IndexOf($Anchor, [StringComparison]::Ordinal)
if($Idx -lt 0) {
	throw "Could not find ClHzGrenadeTrajectory anchor in config_variables.h"
}
$ConfigVars = @(
	@{ Name = "ClHzFestive"; Line = 'MACRO_CONFIG_INT(ClHzFestive, cl_hz_festive, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Enable festive New Year garlands, snow and animations in the HZ tab")' },
	@{ Name = "ClHzFestiveGlobal"; Line = 'MACRO_CONFIG_INT(ClHzFestiveGlobal, cl_hz_festive_global, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Apply festive New Year theme to all DDNet buttons, tabs and checkboxes")' },
	@{ Name = "ClHzFestivePalette"; Line = 'MACRO_CONFIG_INT(ClHzFestivePalette, cl_hz_festive_palette, 0, 0, 3, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Global festive theme palette (0=Ruby Gold, 1=Ice Aurora, 2=Emerald Pine, 3=Violet Frost)")' },
	@{ Name = "ClHzFestiveSnow"; Line = 'MACRO_CONFIG_INT(ClHzFestiveSnow, cl_hz_festive_snow, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show snow caps on active DDNet buttons and tabs")' },
	@{ Name = "ClHzFestiveTopbar"; Line = 'MACRO_CONFIG_INT(ClHzFestiveTopbar, cl_hz_festive_topbar, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Apply festive theme to DDNet top navigation bar and settings sidebar")' },
	@{ Name = "ClHzFestiveGlow"; Line = 'MACRO_CONFIG_INT(ClHzFestiveGlow, cl_hz_festive_glow, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Show festive glowing borders and hover highlights on DDNet buttons")' },
	@{ Name = "ClHzFestiveIntensity"; Line = 'MACRO_CONFIG_INT(ClHzFestiveIntensity, cl_hz_festive_intensity, 85, 30, 100, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Global festive theme color intensity percentage")' }
)
$ConfigChanged = $false
foreach($Var in $ConfigVars) {
	if(-not $Config.Contains($Var.Name)) {
		$Idx = $Config.IndexOf($Anchor, [StringComparison]::Ordinal)
		$Config = $Config.Insert($Idx, $Var.Line + $NL)
		$ConfigChanged = $true
		Write-Host "[OK] Added config var $($Var.Name)"
	}
}
if($ConfigChanged) {
	[IO.File]::WriteAllText($ConfigPath, $Config, [Text.UTF8Encoding]::new($false))
}

$CppSrc = Join-Path $PSScriptRoot "menus_settings_hz_festive.cpp"
if(-not (Test-Path $CppSrc)) {
	$CppSrc = Join-Path $Base "overlay/hz/menus_settings_hz_festive.cpp"
}
Copy-Item $CppSrc (Join-Path $Root "src/game/client/components/menus_settings_hz.cpp") -Force
Write-Host "[OK] Installed HZ New Year v7 with interactive garland, clickable bulbs and Kolobok repair animation."

# Global DDNet button/tab/checkbox theming inside src/game/client/components/menus.cpp
$MenusPath = Join-Path $Root "src/game/client/components/menus.cpp"
if(Test-Path $MenusPath) {
	$Menus = [IO.File]::ReadAllText($MenusPath).Replace("`r`n", $NL)
	$Marker = "S1NDROM_FESTIVE_GLOBAL_V6"
	if(-not $Menus.Contains($Marker)) {
		$HelperCode = @'
// S1NDROM_FESTIVE_GLOBAL_V6
namespace
{
struct SS1GlobalPal
{
	ColorRGBA m_Primary;
	ColorRGBA m_Accent;
	ColorRGBA m_Idle;
	ColorRGBA m_Hover;
};
const SS1GlobalPal s_aS1GlobalPal[4] = {
	{ColorRGBA(0.82f, 0.17f, 0.27f, 1.0f), ColorRGBA(1.00f, 0.84f, 0.42f, 1.0f), ColorRGBA(0.07f, 0.15f, 0.23f, 0.88f), ColorRGBA(0.14f, 0.22f, 0.31f, 0.94f)},
	{ColorRGBA(0.14f, 0.56f, 0.84f, 1.0f), ColorRGBA(0.49f, 0.91f, 1.00f, 1.0f), ColorRGBA(0.05f, 0.14f, 0.22f, 0.88f), ColorRGBA(0.09f, 0.24f, 0.36f, 0.94f)},
	{ColorRGBA(0.06f, 0.62f, 0.43f, 1.0f), ColorRGBA(1.00f, 0.84f, 0.42f, 1.0f), ColorRGBA(0.05f, 0.16f, 0.14f, 0.88f), ColorRGBA(0.09f, 0.27f, 0.23f, 0.94f)},
	{ColorRGBA(0.49f, 0.32f, 0.90f, 1.0f), ColorRGBA(0.92f, 0.70f, 1.00f, 1.0f), ColorRGBA(0.11f, 0.08f, 0.20f, 0.88f), ColorRGBA(0.18f, 0.14f, 0.33f, 0.94f)},
};
static inline void S1DrawGlobalButtonBg(CUIRect Rect, int Corners, float Rounding, bool Hovered, bool Active, bool IsTab)
{
	const int Idx = (g_Config.m_ClHzFestivePalette >= 0 && g_Config.m_ClHzFestivePalette <= 3) ? g_Config.m_ClHzFestivePalette : 0;
	const SS1GlobalPal &P = s_aS1GlobalPal[Idx];
	const float K = ((float)((g_Config.m_ClHzFestiveIntensity < 30 ? 30 : (g_Config.m_ClHzFestiveIntensity > 100 ? 100 : g_Config.m_ClHzFestiveIntensity)))) / 100.0f;
	const ColorRGBA Border = Active ? P.m_Accent.WithAlpha(0.86f * K) : (Hovered ? P.m_Accent.WithAlpha(0.46f * K) : P.m_Primary.WithAlpha(0.26f * K));
	const ColorRGBA Fill = Active ? P.m_Primary.WithAlpha((IsTab ? 0.92f : 0.88f) * (0.45f + 0.55f * K)) : (Hovered ? P.m_Hover.WithAlpha(0.92f) : P.m_Idle.WithAlpha(IsTab ? 0.80f : 0.86f));
	if(g_Config.m_ClHzFestiveGlow != 0)
	{
		Rect.Draw(Border, Corners, Rounding);
		CUIRect Inner = Rect;
		Inner.Margin(1.0f, &Inner);
		Inner.Draw(Fill, Corners, Rounding > 1.0f ? Rounding - 1.0f : 0.0f);
	}
	else
	{
		Rect.Draw(Fill, Corners, Rounding);
	}
	if(Active && g_Config.m_ClHzFestiveSnow != 0 && Rect.w >= 28.0f)
	{
		const float Pad = Rect.w > 60.0f ? 10.0f : 5.0f;
		CUIRect Snow = {Rect.x + Pad, Rect.y, Rect.w - Pad * 2.0f, 2.8f};
		Snow.Draw(ColorRGBA(0.94f, 0.975f, 1.0f, 0.86f), IGraphics::CORNER_ALL, 1.4f);
	}
}
} // namespace
'@
		$FirstAnchorIdx = -1
		foreach($FnSig in @('int\s+CMenus::DoButton_Menu\s*\(', 'int\s+CMenus::DoButton_MenuTab\s*\(', 'int\s+CMenus::DoButton_CheckBox_Common\s*\(')) {
			$FnMatch = [regex]::Match($Menus, $FnSig)
			if($FnMatch.Success -and ($FirstAnchorIdx -lt 0 -or $FnMatch.Index -lt $FirstAnchorIdx)) {
				$FirstAnchorIdx = $FnMatch.Index
			}
		}
		if($FirstAnchorIdx -ge 0) {
			$Menus = $Menus.Insert($FirstAnchorIdx, $HelperCode + $NL + $NL)

			function Patch-FunctionDrawCall([string]$Src, [string]$SignaturePattern, [string]$DrawRegex, [string]$Replacement, [string]$Label) {
				$Match = [regex]::Match($Src, $SignaturePattern)
				if(-not $Match.Success) {
					Write-Host "[WARN] Anchor not found for $Label — skipped safely."
					return $Src
				}
				$BraceOpen = $Src.IndexOf('{', $Match.Index)
				if($BraceOpen -lt 0) { return $Src }
				$Depth = 0
				$BraceClose = -1
				for($i = $BraceOpen; $i -lt $Src.Length; $i++) {
					$ch = $Src[$i]
					if($ch -eq '{') { $Depth++ }
					elseif($ch -eq '}') {
						$Depth--
						if($Depth -eq 0) { $BraceClose = $i; break }
					}
				}
				if($BraceClose -lt 0) { return $Src }
				$Body = $Src.Substring($BraceOpen, $BraceClose - $BraceOpen + 1)
				$DrawMatch = [regex]::Match($Body, $DrawRegex)
				if(-not $DrawMatch.Success) {
					Write-Host "[WARN] Draw call not found inside $Label — skipped safely."
					return $Src
				}
				$Orig = $DrawMatch.Value
				$CornersArg = if($DrawMatch.Groups['corners'].Success) { $DrawMatch.Groups['corners'].Value.Trim() } else { 'IGraphics::CORNER_ALL' }
				$RoundingArg = if($DrawMatch.Groups['round'].Success) { $DrawMatch.Groups['round'].Value.Trim() } else { '4.0f' }
				$Patched = $Replacement.Replace('__ORIG__', $Orig).Replace('__CORNERS__', $CornersArg).Replace('__ROUND__', $RoundingArg)
				$NewBody = $Body.Substring(0, $DrawMatch.Index) + $Patched + $Body.Substring($DrawMatch.Index + $DrawMatch.Length)
				Write-Host "[OK] Patched $Label for global New Year theme."
				return $Src.Substring(0, $BraceOpen) + $NewBody + $Src.Substring($BraceClose + 1)
			}

			$DrawPattern = 'pRect->Draw\([^;]+,\s*(?<corners>IGraphics::CORNER_[A-Z_|\s]+|Corners),\s*(?<round>[^),;]+)\);'
			$Menus = Patch-FunctionDrawCall $Menus 'int\s+CMenus::DoButton_Menu\s*\(' $DrawPattern '{ if(g_Config.m_ClHzFestiveGlobal != 0) { S1DrawGlobalButtonBg(*pRect, __CORNERS__, __ROUND__, Ui()->MouseInside(pRect), Checked != 0, false); } else { __ORIG__ } }' 'DoButton_Menu'
			$TabSignatureIndex = $Menus.IndexOf("int CMenus::DoButton_MenuTab(", [StringComparison]::Ordinal)
if($TabSignatureIndex -lt 0) {
	throw "Could not locate CMenus::DoButton_MenuTab in menus.cpp"
}
$TabBraceOpen = $Menus.IndexOf('{', $TabSignatureIndex)
$TabDepth = 0
$TabBraceClose = -1
for($i = $TabBraceOpen; $i -lt $Menus.Length; $i++) {
	$ch = $Menus[$i]
	if($ch -eq '{') { $TabDepth++ }
	elseif($ch -eq '}') {
		$TabDepth--
		if($TabDepth -eq 0) { $TabBraceClose = $i; break }
	}
}
if($TabBraceClose -lt 0) {
	throw "Could not find closing brace for CMenus::DoButton_MenuTab"
}
$TabBody = $Menus.Substring($TabBraceOpen, $TabBraceClose - $TabBraceOpen + 1)
$TabAnchor = "if(Checked)"
if(-not $TabBody.Contains($TabAnchor)) {
	throw "Could not locate active tab drawing branch in DoButton_MenuTab"
}
$TabReplacement = "if(g_Config.m_ClHzFestiveGlobal != 0 && g_Config.m_ClHzFestiveTopbar != 0) { S1DrawGlobalButtonBg(Rect, Corners, EdgeRounding, MouseInside, Checked != 0, true); } else if(Checked)"
$TabBody = $TabBody.Replace($TabAnchor, $TabReplacement)
$Menus = $Menus.Substring(0, $TabBraceOpen) + $TabBody + $Menus.Substring($TabBraceClose + 1)
Write-Host "[OK] Patched DoButton_MenuTab for global New Year theme."
			$Menus = Patch-FunctionDrawCall $Menus 'int\s+CMenus::DoButton_CheckBox_Common\s*\(' 'Box\.Draw\([^;]+\);' '{ if(g_Config.m_ClHzFestiveGlobal != 0) { S1DrawGlobalButtonBg(Box, IGraphics::CORNER_ALL, 3.0f, Ui()->MouseInside(&Box), false, false); } else { __ORIG__ } }' 'DoButton_CheckBox_Common'

			[IO.File]::WriteAllText($MenusPath, $Menus, [Text.UTF8Encoding]::new($false))
		} else {
			Write-Host "[WARN] Could not locate DoButton_Menu/DoButton_MenuTab/DoButton_CheckBox_Common in menus.cpp — global theme hook skipped."
		}
	} else {
		Write-Host "[SKIP] Global New Year theme already present in menus.cpp."
	}
}
# Copy the complete festive DDNet data overlay, including nested texture folders.
$DataSrc = Join-Path $PSScriptRoot "data"
if(-not (Test-Path $DataSrc)) {
	$DataSrc = Join-Path $Base "overlay/hz/data"
}
$DataDst = Join-Path $Root "data"
$SkipNames = @("config_directory.bat", "license.txt", "storage.cfg")
if((Test-Path $DataSrc) -and (Test-Path $DataDst)) {
	$DataFiles = Get-ChildItem -Path $DataSrc -Recurse -File | Where-Object {
		$_.Extension -ne ".zip" -and ($SkipNames -notcontains $_.Name)
	}
	foreach($F in $DataFiles) {
		$RelativePath = [IO.Path]::GetRelativePath($DataSrc, $F.FullName)
		$Target = Join-Path $DataDst $RelativePath
		$TargetDirectory = Split-Path -Parent $Target
		if(-not (Test-Path $TargetDirectory)) {
			New-Item -ItemType Directory -Path $TargetDirectory -Force | Out-Null
		}
		Copy-Item $F.FullName $Target -Force
	}
	Write-Host "Copied $($DataFiles.Count) festive DDNet data/ files recursively into ddnet-source/data."
} else {
	Write-Host "[SKIP] No overlay/hz/data folder found — unpack the festive data pack there to bundle textures."
}
Write-Host "Applied New Year festive HZ theme v6 (cl_hz_festive + cl_hz_festive_global)."
