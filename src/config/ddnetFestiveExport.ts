/**
 * Generates real DDNet 20.3 C++ (menus_settings_hz.cpp) + PowerShell overlay script
 * + GitHub Actions workflow snippet so the festive New Year HZ theme compiles
 * inside sindrom2221-spec/S1ndrom-DDNet.
 */

export const DDNET_FESTIVE_CPP = `/* HZ settings — New Year festive edition for DDNet 20.3 (S1ndrom overlay).
 * Uses only native DDNet graphics/UI APIs (IGraphics, CUIRect, CTextCursor, ColorRGBA).
 * Toggleable via config variable: cl_hz_festive (0/1).
 */
#include "menus.h"

#include <algorithm>
#include <cmath>

#include <base/color.h>
#include <base/math.h>

#include <engine/graphics.h>
#include <engine/shared/config.h>
#include <engine/textrender.h>

#include <game/client/gameclient.h>
#include <game/client/ui.h>
#include <game/localization.h>

namespace
{
const ColorRGBA s_BgMidnight(0.031f, 0.082f, 0.137f, 0.82f);
const ColorRGBA s_BorderFrost(0.73f, 0.88f, 1.0f, 0.24f);
const ColorRGBA s_TabIdle(0.043f, 0.122f, 0.20f, 0.62f);
const ColorRGBA s_TabActiveTop(0.85f, 0.19f, 0.27f, 0.92f);
const ColorRGBA s_Gold(1.0f, 0.835f, 0.42f, 1.0f);
const ColorRGBA s_Emerald(0.063f, 0.725f, 0.506f, 1.0f);
const ColorRGBA s_Red(1.0f, 0.30f, 0.37f, 1.0f);
const ColorRGBA s_Ice(0.49f, 0.83f, 0.99f, 1.0f);
const ColorRGBA s_Snow(0.93f, 0.97f, 1.0f, 0.92f);
const ColorRGBA s_Pine(0.086f, 0.353f, 0.247f, 0.85f);

void DrawFestiveCircle(IGraphics *pGfx, vec2 Center, float Radius, const ColorRGBA &Color, int Segments = 14)
{
	if(Color.a <= 0.0f || Radius <= 0.0f)
		return;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	pGfx->SetColor(Color);
	for(int i = 0; i < Segments; ++i)
	{
		const float A0 = (2.0f * pi * i) / Segments;
		const float A1 = (2.0f * pi * (i + 1)) / Segments;
		const vec2 P1 = Center + vec2(std::cos(A0), std::sin(A0)) * Radius;
		const vec2 P2 = Center + vec2(std::cos(A1), std::sin(A1)) * Radius;
		const IGraphics::CFreeformItem Tri(Center, P1, P2, P2);
		pGfx->QuadsDrawFreeform(&Tri, 1);
	}
	pGfx->QuadsEnd();
}

void DrawFestiveSnowAndGarland(IGraphics *pGfx, const CUIRect &Bounds, double Time)
{
	// 0. Soft aurora borealis glow ribbons behind the menu
	const float AuroraShift = std::sin((float)Time * 0.45f) * 28.0f;
	DrawFestiveCircle(pGfx, vec2(Bounds.x + Bounds.w * 0.30f + AuroraShift, Bounds.y + Bounds.h * 0.14f), 115.0f, ColorRGBA(0.06f, 0.72f, 0.51f, 0.08f), 20);
	DrawFestiveCircle(pGfx, vec2(Bounds.x + Bounds.w * 0.72f - AuroraShift, Bounds.y + Bounds.h * 0.18f), 108.0f, ColorRGBA(0.35f, 0.65f, 0.98f, 0.07f), 20);
	DrawFestiveCircle(pGfx, vec2(Bounds.x + Bounds.w * 0.52f, Bounds.y + Bounds.h * 0.50f), 140.0f, ColorRGBA(1.0f, 0.84f, 0.42f, 0.045f), 20);

	// 1. Gentle drifting snow inside the HZ settings pane
	constexpr int NumFlakes = 38;
	for(int i = 0; i < NumFlakes; ++i)
	{
		const float Seed = (float)i * 19.37f;
		const float Speed = 16.0f + (float)(i % 5) * 9.0f;
		const float YNorm = std::fmod((float)(Time * Speed) + Seed * 27.0f, Bounds.h + 12.0f);
		const float XBase = std::fmod(Seed * 83.0f, Bounds.w);
		const float X = Bounds.x + std::clamp(XBase + std::sin((float)Time * 1.1f + Seed) * 14.0f, 4.0f, Bounds.w - 4.0f);
		const float Y = Bounds.y + YNorm - 6.0f;
		const float Radius = 1.1f + (float)(i % 3) * 0.65f;
		const float Alpha = 0.22f + (float)(i % 4) * 0.14f;
		DrawFestiveCircle(pGfx, vec2(X, Y), Radius, ColorRGBA(0.92f, 0.97f, 1.0f, Alpha), 8);
	}

	// 2. Crystal icicles hanging beneath the snow cap
	constexpr int Icicles = 11;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	pGfx->SetColor(ColorRGBA(0.75f, 0.92f, 1.0f, 0.55f));
	for(int i = 0; i < Icicles; ++i)
	{
		const float IX = Bounds.x + ((float)i + 0.5f) / Icicles * Bounds.w;
		const float IH = 9.0f + (float)((i * 7) % 4) * 4.0f;
		const IGraphics::CFreeformItem Tri(
			vec2(IX - 3.0f, Bounds.y + 4.0f),
			vec2(IX + 3.0f, Bounds.y + 4.0f),
			vec2(IX, Bounds.y + 4.0f + IH),
			vec2(IX, Bounds.y + 4.0f + IH));
		pGfx->QuadsDrawFreeform(&Tri, 1);
	}
	pGfx->QuadsEnd();

	// 3. Snow cap along top edge
	constexpr int SnowSegs = 24;
	for(int i = 0; i < SnowSegs; ++i)
	{
		const float T = ((float)i + 0.5f) / SnowSegs;
		const float X = Bounds.x + T * Bounds.w;
		const float Bump = 5.0f + 2.5f * std::sin(T * 18.0f);
		DrawFestiveCircle(pGfx, vec2(X, Bounds.y + 1.5f), Bump, s_Snow.WithAlpha(0.78f), 10);
	}

	// 4. Draped evergreen & twinkling fairy-light garland across the top
	constexpr int Bulbs = 16;
	constexpr int Swags = 3;
	const float SegW = Bounds.w / Swags;
	auto WirePt = [&](float TGlobal) {
		const int Seg = std::min(Swags - 1, (int)(TGlobal * Swags));
		const float LT = TGlobal * Swags - Seg;
		const float X0 = Bounds.x + Seg * SegW;
		const float X2 = X0 + SegW;
		const float CX = (X0 + X2) * 0.5f;
		const float TopY = Bounds.y + 3.0f;
		const float CY = TopY + 26.0f;
		const float Inv = 1.0f - LT;
		return vec2(
			Inv * Inv * X0 + 2.0f * Inv * LT * CX + LT * LT * X2,
			Inv * Inv * TopY + 2.0f * Inv * LT * CY + LT * LT * TopY);
	};

	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(s_Pine);
	for(int i = 0; i < 42; ++i)
	{
		const vec2 A = WirePt((float)i / 42.0f);
		const vec2 B = WirePt((float)(i + 1) / 42.0f);
		const IGraphics::CLineItem Seg(A, B);
		pGfx->LinesDraw(&Seg, 1);
	}
	pGfx->LinesEnd();

	const ColorRGBA aPalette[4] = {s_Red, s_Gold, s_Emerald, s_Ice};
	for(int i = 0; i < Bulbs; ++i)
	{
		const vec2 Pt = WirePt(((float)i + 0.5f) / Bulbs);
		const ColorRGBA Base = aPalette[i % 4];
		const float Phase = (float)Time * (2.2f + (i % 3) * 0.45f) + (float)i * 0.9f;
		const float Twinkle = 0.48f + 0.52f * (0.5f + 0.5f * std::sin(Phase));
		const vec2 BulbPos = Pt + vec2(0.0f, 5.5f);

		DrawFestiveCircle(pGfx, BulbPos, 11.5f, Base.WithAlpha(0.18f * Twinkle), 12);
		DrawFestiveCircle(pGfx, BulbPos, 6.4f, Base.WithAlpha(0.30f * Twinkle), 12);
		DrawFestiveCircle(pGfx, BulbPos, 3.8f, Base.WithAlpha(0.95f * Twinkle), 10);
		DrawFestiveCircle(pGfx, BulbPos + vec2(-1.0f, -1.0f), 1.0f, ColorRGBA(1.0f, 1.0f, 1.0f, 0.85f * Twinkle), 6);
	}

	// 5. Swaying corner baubles on both sides
	const float Sway = std::sin((float)Time * 1.4f) * 3.0f;
	const vec2 LeftBauble(Bounds.x + 28.0f + Sway, Bounds.y + 42.0f);
	const vec2 RightBauble(Bounds.x + Bounds.w - 28.0f - Sway, Bounds.y + 48.0f);
	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(s_Gold.WithAlpha(0.7f));
	const IGraphics::CLineItem Strings[2] = {
		IGraphics::CLineItem(Bounds.x + 28.0f, Bounds.y + 4.0f, LeftBauble.x, LeftBauble.y - 8.0f),
		IGraphics::CLineItem(Bounds.x + Bounds.w - 28.0f, Bounds.y + 4.0f, RightBauble.x, RightBauble.y - 7.0f)};
	pGfx->LinesDraw(Strings, 2);
	pGfx->LinesEnd();
	DrawFestiveCircle(pGfx, LeftBauble, 9.0f, s_Red.WithAlpha(0.9f), 14);
	DrawFestiveCircle(pGfx, LeftBauble + vec2(-3.0f, -3.0f), 2.2f, ColorRGBA(1.0f, 1.0f, 1.0f, 0.7f), 8);
	DrawFestiveCircle(pGfx, RightBauble, 8.0f, s_Gold.WithAlpha(0.9f), 14);
	DrawFestiveCircle(pGfx, RightBauble + vec2(-2.2f, -2.2f), 1.8f, ColorRGBA(1.0f, 1.0f, 1.0f, 0.75f), 8);
}

void DrawFestiveShimmer(IGraphics *pGfx, const CUIRect &Rect, double Time, float Alpha)
{
	if(Alpha <= 0.0f)
		return;
	const float Sweep = std::fmod((float)Time * 1.15f, 1.8f) - 0.4f;
	const float BarW = Rect.w * 0.28f;
	const float X0 = Rect.x + Sweep * Rect.w;
	const float ClampedX0 = std::max(Rect.x, X0);
	const float ClampedX1 = std::min(Rect.x + Rect.w, X0 + BarW);
	if(ClampedX1 <= ClampedX0)
		return;
	CUIRect Band = {ClampedX0, Rect.y, ClampedX1 - ClampedX0, Rect.h};
	Band.Draw(ColorRGBA(1.0f, 0.94f, 0.72f, Alpha), IGraphics::CORNER_ALL, 4.0f);
}
} // namespace

void CMenus::RenderSettingsHZ(CUIRect MainView)
{
	static int s_SelectedTab = 0;
	static CButtonContainer s_aTabs[7];
	static const char *apTabs[] = {"Aim", "Avoid", "TAS", "Misc", "Visuals", "Fly Helper", "Dummy"};

	const bool Festive = g_Config.m_ClHzFestive != 0;
	const double Now = Client()->LocalTime();

	if(Festive)
	{
		// Frosted midnight winter container
		MainView.Draw(s_BgMidnight, IGraphics::CORNER_ALL, 8.0f);
		DrawFestiveSnowAndGarland(Graphics(), MainView, Now);
		MainView.Margin(12.0f, &MainView);
		MainView.HSplitTop(16.0f, nullptr, &MainView); // space under garland
	}

	CUIRect Row, Sidebar, Content, Tab, Label, Control;
	MainView.HSplitTop(34.0f, &Row, &MainView);
	if(Festive)
	{
		CUIRect TitleRect, ToggleRect;
		Row.VSplitRight(148.0f, &TitleRect, &ToggleRect);
		TextRender()->TextColor(s_Gold);
		Ui()->DoLabel(&TitleRect, Localize("HZ"), 20.0f, TEXTALIGN_ML);
		TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
		if(DoButton_CheckBox(&g_Config.m_ClHzFestive, Localize("Festive theme"), g_Config.m_ClHzFestive, &ToggleRect))
			g_Config.m_ClHzFestive ^= 1;
	}
	else
	{
		CUIRect TitleRect, ToggleRect;
		Row.VSplitRight(148.0f, &TitleRect, &ToggleRect);
		Ui()->DoLabel(&TitleRect, Localize("HZ"), 20.0f, TEXTALIGN_ML);
		if(DoButton_CheckBox(&g_Config.m_ClHzFestive, Localize("Festive theme"), g_Config.m_ClHzFestive, &ToggleRect))
			g_Config.m_ClHzFestive ^= 1;
	}

	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.VSplitLeft(118.0f, &Sidebar, &Content);
	Content.VSplitLeft(14.0f, nullptr, &Content);
	Content.HSplitTop(10.0f, nullptr, &Content);

	for(int i = 0; i < 7; ++i)
	{
		Sidebar.HSplitTop(34.0f, &Tab, &Sidebar);
		if(Festive)
		{
			const bool Active = s_SelectedTab == i;
			const bool Hovered = Ui()->MouseInside(&Tab);
			if(Hovered && !Active)
				Tab.y -= 1.0f; // subtle hover lift
			const ColorRGBA Bg = Active ? s_TabActiveTop : (Hovered ? ColorRGBA(0.08f, 0.21f, 0.32f, 0.78f) : s_TabIdle);
			Tab.Draw(Bg, IGraphics::CORNER_ALL, 6.0f);
			if(Active)
			{
				CUIRect Rim = Tab;
				Rim.Margin(1.0f, &Rim);
				Rim.Draw(ColorRGBA(1.0f, 0.835f, 0.42f, 0.14f), IGraphics::CORNER_ALL, 5.0f);
			}
			if(Hovered || Active)
				DrawFestiveShimmer(Graphics(), Tab, Now, Hovered ? 0.14f : 0.06f);
			if(Ui()->DoButtonLogic(&s_aTabs[i], Active, &Tab, BUTTONFLAG_LEFT))
				s_SelectedTab = i;
			TextRender()->TextColor(Active ? ColorRGBA(1.0f, 0.97f, 0.90f, 1.0f) : ColorRGBA(0.88f, 0.94f, 1.0f, 0.92f));
			Ui()->DoLabel(&Tab, Localize(apTabs[i]), 13.0f, TEXTALIGN_MC);
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
		}
		else
		{
			if(DoButton_MenuTab(&s_aTabs[i], Localize(apTabs[i]), s_SelectedTab == i, &Tab, IGraphics::CORNER_ALL))
				s_SelectedTab = i;
		}
		Sidebar.HSplitTop(4.0f, nullptr, &Sidebar);
	}

	auto Check = [&](int *pValue, const char *pLabel) {
		Content.HSplitTop(28.0f, &Row, &Content);
		if(Festive)
		{
			const bool Hovered = Ui()->MouseInside(&Row);
			if(Hovered)
				Row.Draw(ColorRGBA(1.0f, 1.0f, 1.0f, 0.06f), IGraphics::CORNER_ALL, 4.0f);
			CUIRect Box, TextRect;
			Row.VSplitLeft(22.0f, &Box, &TextRect);
			Box.Margin(5.0f, &Box);
			Box.Draw(*pValue ? s_Emerald : ColorRGBA(0.02f, 0.07f, 0.12f, 0.7f), IGraphics::CORNER_ALL, 3.0f);
			if(*pValue)
			{
				Graphics()->TextureClear();
				Graphics()->LinesBegin();
				Graphics()->SetColor(1.0f, 0.99f, 0.94f, 1.0f);
				const IGraphics::CLineItem XLines[2] = {
					IGraphics::CLineItem(Box.x + 2.5f, Box.y + 2.5f, Box.x + Box.w - 2.5f, Box.y + Box.h - 2.5f),
					IGraphics::CLineItem(Box.x + Box.w - 2.5f, Box.y + 2.5f, Box.x + 2.5f, Box.y + Box.h - 2.5f)};
				Graphics()->LinesDraw(XLines, 2);
				Graphics()->LinesEnd();
			}
			if(Ui()->DoButtonLogic(pValue, *pValue, &Row, BUTTONFLAG_LEFT))
				*pValue ^= 1;
			Ui()->DoLabel(&TextRect, Localize(pLabel), 13.0f, TEXTALIGN_ML);
		}
		else
		{
			if(DoButton_CheckBox(pValue, Localize(pLabel), *pValue, &Row))
				*pValue ^= 1;
		}
	};

	auto Note = [&](const char *pText) {
		Content.HSplitTop(48.0f, &Row, &Content);
		TextRender()->TextColor(Festive ? ColorRGBA(0.84f, 0.92f, 1.0f, 0.88f) : ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
		Ui()->DoLabel(&Row, Localize(pText), 13.0f, TEXTALIGN_TL);
		TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
	};

	auto Section = [&](const char *pText) {
		Content.HSplitTop(30.0f, &Row, &Content);
		TextRender()->TextColor(Festive ? s_Gold : ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
		Ui()->DoLabel(&Row, Localize(pText), 15.0f, TEXTALIGN_ML);
		TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
	};

	auto Bind = [&](int Index, const char *pLabel, const char *pCommand) {
		RenderSettingsS1ndromBind(Content, Index, pLabel, pCommand);
	};

	auto FestiveSlider = [&](int *pValue, const char *pLabel, int Min, int Max, const char *pUnit) {
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize(pLabel), 13.0f, TEXTALIGN_ML);
		if(Festive)
		{
			const float Pct = Max > Min ? std::clamp((float)(*pValue - Min) / (float)(Max - Min), 0.0f, 1.0f) : 0.0f;
			CUIRect Track = Control;
			Track.HMargin(4.0f, &Track);
			Track.Draw(ColorRGBA(0.02f, 0.07f, 0.12f, 0.72f), IGraphics::CORNER_ALL, 4.0f);
			CUIRect Fill = Track;
			Fill.w = std::max(6.0f, Track.w * Pct);
			Fill.Draw(s_TabActiveTop, IGraphics::CORNER_ALL, 4.0f);
			DrawFestiveShimmer(Graphics(), Fill, Now, 0.18f);
		}
		Ui()->DoScrollbarOption(pValue, pValue, &Control, "", Min, Max,
			&CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, pUnit);
	};

	switch(s_SelectedTab)
	{
	case 0:
		Section("Hook Aim");
		Check(&g_Config.m_ClHookAim, "Enable Hook Aim");
		Check(&g_Config.m_ClHookAimShowFov, "Show FOV");
		FestiveSlider(&g_Config.m_ClHookAimFov, "FOV angle", 5, 180, "°");
		Bind(0, "Hook Aim bind", "toggle cl_hook_aim");
		Bind(1, "FOV display bind", "toggle cl_hook_aim_show_fov");
		Note("The FOV is a visual overlay. Hook Aim still checks line of sight and only adjusts aim while hook is held.");
		break;
	case 1:
		Section("Avoid Freeze");
		Check(&g_Config.m_ClAvoidFreeze, "Avoid Freeze");
		Bind(3, "Avoid Freeze bind", "toggle cl_avoid_freeze");
		FestiveSlider(&g_Config.m_ClHzAvoidLookahead, "Reaction window", 1, 8, Localize("ticks"));
		Note("The predictor uses local DDNet physics. Teleports, impulses and server corrections can change the result.");
		break;
	case 2:
		Section("TAS — test mode");
		Check(&g_Config.m_ClHzTestMode, "Enable private test mode");
		Bind(8, "Test mode bind", "toggle cl_hz_test_mode");
		Note("Use only on your own or an authorized test server. This switch cannot verify server ownership.");
		Section("TAS controls");
		Bind(9, "Start recording", "hz_tas_record");
		Bind(10, "Play recording", "hz_tas_play");
		Bind(11, "Stop TAS", "hz_tas_stop");
		Note("Recording holds up to 60 seconds of input in memory. Commands: hz_tas_record, hz_tas_play, hz_tas_stop.");
		break;
	case 3:
		Section("Movement");
		Check(&g_Config.m_ClAutoAled, "Auto Aled");
		Bind(4, "Auto Aled bind", "toggle cl_auto_aled");
		Check(&g_Config.m_ClPixelWalk, "PixelWalk");
		Bind(2, "PixelWalk bind", "toggle cl_pixel_walk");
		Section("Trajectory preview");
		Check(&g_Config.m_ClHzTrajectory, "Show run and jump path");
		Bind(6, "Movement path bind", "toggle cl_hz_trajectory");
		Check(&g_Config.m_ClHzGrenadeTrajectory, "Show grenade path");
		Bind(7, "Grenade path bind", "toggle cl_hz_grenade_trajectory");
		Note("Null Movement, Balancebot and Auto Pseudofly are not implemented in this build.");
		break;
	case 4:
		Section("Visuals");
		Check(&g_Config.m_ClS1ndromVisualOutline, "Neon player outlines");
		Bind(12, "Outline bind", "toggle cl_s1ndrom_visual_outline");
		Check(&g_Config.m_ClS1ndromVisualHalo, "Pulsing halo");
		Bind(13, "Halo bind", "toggle cl_s1ndrom_visual_halo");
		Check(&g_Config.m_ClS1ndromVisualTracers, "Tracer lines");
		Bind(14, "Tracer bind", "toggle cl_s1ndrom_visual_tracers");
		Check(&g_Config.m_ClS1ndromVisualFreezeTiles, "Freeze tile outlines");
		Bind(15, "Freeze tile bind", "toggle cl_s1ndrom_visual_freeze_tiles");
		Check(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Deep freeze tile outlines");
		Bind(16, "Deep freeze bind", "toggle cl_s1ndrom_visual_deep_freeze_tiles");
		Check(&g_Config.m_ClS1ndromVisualTeleportTiles, "Teleport tile outlines");
		Bind(17, "Teleport bind", "toggle cl_s1ndrom_visual_teleport_tiles");
		break;
	case 5:
		Section("Fly Helper");
		Note("Fly Helper automation is not implemented. The trajectory preview is visual only and does not generate movement input.");
		break;
	case 6:
		Section("Dummy");
		FestiveSlider(&g_Config.m_ClS1ndromDummyHammerInterval, "Dummy hammer interval", 1, 25, Localize("ticks"));
		Bind(5, "Dummy fast hammer bind", "+toggle cl_dummy_hammer 1 0");
		Note("The assigned key is manual; the game server still enforces its hammer hit cooldown.");
		break;
	}
}
`;

export const DDNET_FESTIVE_PS1 = `$ErrorActionPreference = "Stop"

$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$NL = [string][char]10

$Config = [IO.File]::ReadAllText($ConfigPath).Replace("\`r\`n", $NL)
if(-not $Config.Contains("ClHzFestive")) {
	$Anchor = "MACRO_CONFIG_INT(ClHzGrenadeTrajectory,"
	$Idx = $Config.IndexOf($Anchor, [StringComparison]::Ordinal)
	if($Idx -lt 0) {
		throw "Could not find ClHzGrenadeTrajectory anchor in config_variables.h"
	}
	$Line = 'MACRO_CONFIG_INT(ClHzFestive, cl_hz_festive, 1, 0, 1, CFGFLAG_CLIENT | CFGFLAG_SAVE, "Enable festive New Year garlands, snow and animations in the HZ tab")'
	$Config = $Config.Insert($Idx, $Line + $NL)
	[IO.File]::WriteAllText($ConfigPath, $Config, [Text.UTF8Encoding]::new($false))
}

Copy-Item (Join-Path $env:GITHUB_WORKSPACE "overlay/hz/menus_settings_hz_festive.cpp") (Join-Path $Root "src/game/client/components/menus_settings_hz.cpp") -Force
Write-Host "Applied New Year festive HZ theme (cl_hz_festive)."
`;

export const DDNET_WORKFLOW_SNIPPET = `      - name: Apply festive New Year HZ UI theme
        shell: pwsh
        run: |
          & "$env:GITHUB_WORKSPACE/overlay/hz/apply-hz-festive.ps1"`;
