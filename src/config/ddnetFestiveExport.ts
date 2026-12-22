/**
 * Generates real DDNet 20.3 C++ (menus_settings_hz.cpp) + PowerShell overlay script
 * + GitHub Actions workflow snippet so the festive New Year HZ theme compiles
 * inside sindrom2221-spec/S1ndrom-DDNet.
 */

export const DDNET_FESTIVE_CPP = `/* HZ settings — New Year Winter Edition v5 for DDNet 20.3 (S1ndrom overlay).
 * Uses only verified native DDNet graphics/UI APIs (IGraphics, CUIRect, ColorRGBA).
 * Toggleable via cl_hz_festive (HZ panel) and cl_hz_festive_global (ALL DDNet menus).
 *
 * v5 highlights:
 * - NEW 8th "Theme" tab under "Dummy" to configure the global New Year theme for ALL DDNet buttons, tabs & checkboxes
 * - 4 selectable festive palettes (Ruby & Gold, Ice Aurora, Emerald Pine, Violet Frost)
 * - Snow caps, glowing borders, top bar / sidebar toggle & intensity slider
 * - Signature accent color + badge for every tab, wider 138px sidebar, frosted notes, compact Visuals & Fly Helper card
 */
#include "menus.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <ctime>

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
const ColorRGBA s_BgMidnight(0.024f, 0.059f, 0.106f, 0.90f);
const ColorRGBA s_TabIdle(0.047f, 0.125f, 0.212f, 0.72f);
const ColorRGBA s_TabHover(0.090f, 0.220f, 0.345f, 0.86f);
const ColorRGBA s_TabActive(0.82f, 0.17f, 0.27f, 0.95f);
const ColorRGBA s_RowBg(0.055f, 0.137f, 0.227f, 0.44f);
const ColorRGBA s_RowHover(0.105f, 0.245f, 0.380f, 0.58f);
const ColorRGBA s_Gold(1.0f, 0.835f, 0.42f, 1.0f);
const ColorRGBA s_Emerald(0.063f, 0.725f, 0.506f, 1.0f);
const ColorRGBA s_Crimson(0.86f, 0.16f, 0.25f, 1.0f);
const ColorRGBA s_Red(1.0f, 0.30f, 0.37f, 1.0f);
const ColorRGBA s_Ice(0.50f, 0.84f, 1.0f, 1.0f);
const ColorRGBA s_Snow(0.94f, 0.975f, 1.0f, 0.95f);
const ColorRGBA s_PineDark(0.051f, 0.220f, 0.157f, 0.96f);
const ColorRGBA s_PineLight(0.114f, 0.447f, 0.302f, 0.94f);
const ColorRGBA s_WarmWindow(1.0f, 0.78f, 0.32f, 1.0f);
const ColorRGBA s_NoteBg(0.039f, 0.102f, 0.173f, 0.62f);

// Signature festive accent color per HZ tab (Aim, Avoid, TAS, Misc, Visuals, Fly Helper, Dummy, Theme)
const ColorRGBA s_aTabAccents[8] = {
	ColorRGBA(1.0f, 0.30f, 0.42f, 1.0f),  // Aim — ruby crimson
	ColorRGBA(0.34f, 0.78f, 1.0f, 1.0f),  // Avoid — frost cyan
	ColorRGBA(1.0f, 0.84f, 0.42f, 1.0f),  // TAS — royal gold
	ColorRGBA(0.12f, 0.83f, 0.59f, 1.0f), // Misc — emerald mint
	ColorRGBA(0.65f, 0.55f, 0.98f, 1.0f), // Visuals — aurora violet
	ColorRGBA(0.50f, 0.84f, 1.0f, 1.0f),  // Fly Helper — ice blue
	ColorRGBA(1.0f, 0.54f, 0.36f, 1.0f),  // Dummy — candy coral
	ColorRGBA(1.0f, 0.84f, 0.42f, 1.0f),  // Theme — global festive gold (overridden by selected palette)
};

struct SFestiveGlobalPalette
{
	const char *m_pName;
	ColorRGBA m_Primary;
	ColorRGBA m_Accent;
	ColorRGBA m_Idle;
	ColorRGBA m_Hover;
};

const SFestiveGlobalPalette s_aGlobalPalettes[4] = {
	{"Ruby & Gold", ColorRGBA(0.82f, 0.17f, 0.27f, 1.0f), ColorRGBA(1.00f, 0.84f, 0.42f, 1.0f), ColorRGBA(0.07f, 0.15f, 0.23f, 0.90f), ColorRGBA(0.14f, 0.22f, 0.31f, 0.94f)},
	{"Ice Aurora", ColorRGBA(0.14f, 0.56f, 0.84f, 1.0f), ColorRGBA(0.49f, 0.91f, 1.00f, 1.0f), ColorRGBA(0.05f, 0.14f, 0.22f, 0.90f), ColorRGBA(0.09f, 0.24f, 0.36f, 0.94f)},
	{"Emerald Pine", ColorRGBA(0.06f, 0.62f, 0.43f, 1.0f), ColorRGBA(1.00f, 0.84f, 0.42f, 1.0f), ColorRGBA(0.05f, 0.16f, 0.14f, 0.90f), ColorRGBA(0.09f, 0.27f, 0.23f, 0.94f)},
	{"Violet Frost", ColorRGBA(0.49f, 0.32f, 0.90f, 1.0f), ColorRGBA(0.92f, 0.70f, 1.00f, 1.0f), ColorRGBA(0.11f, 0.08f, 0.20f, 0.90f), ColorRGBA(0.18f, 0.14f, 0.33f, 0.94f)},
};

struct SSparkle
{
	vec2 m_Pos;
	vec2 m_Vel;
	float m_Birth;
	float m_Size;
	int m_ColorIdx;
	bool m_Active;
};
constexpr int MAX_SPARKLES = 48;
SSparkle s_aSparkles[MAX_SPARKLES] = {};
int s_NextSparkle = 0;

void SpawnSparkleBurst(vec2 Center, double Now)
{
	for(int i = 0; i < 8; ++i)
	{
		const float Angle = (2.0f * pi * i) / 8.0f + (float)std::fmod(Now * 3.7, 0.6);
		const float Speed = 28.0f + (float)(i % 3) * 18.0f;
		SSparkle &S = s_aSparkles[s_NextSparkle];
		s_NextSparkle = (s_NextSparkle + 1) % MAX_SPARKLES;
		S.m_Pos = Center;
		S.m_Vel = vec2(std::cos(Angle) * Speed, std::sin(Angle) * Speed - 12.0f);
		S.m_Birth = (float)Now;
		S.m_Size = 2.2f + (float)(i % 2) * 1.4f;
		S.m_ColorIdx = i % 3;
		S.m_Active = true;
	}
}

int DaysUntilNewYear()
{
	const std::time_t Raw = std::time(nullptr);
	if(Raw <= 0)
		return 0;
	const long long z = (long long)(Raw / 86400) + 719468;
	const long long era = (z >= 0 ? z : z - 146096) / 146097;
	const unsigned doe = (unsigned)(z - era * 146097);
	const unsigned yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
	const int y = (int)yoe + (int)era * 400;
	const unsigned doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
	const bool Leap = (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0);
	const int TotalDays = Leap ? 366 : 365;
	return std::max(0, TotalDays - (int)doy);
}

void EmitEllipseTriangles(IGraphics *pGfx, vec2 Center, float Rx, float Ry, const ColorRGBA &Color, int Segments)
{
	if(Color.a <= 0.001f || Rx <= 0.0f || Ry <= 0.0f)
		return;
	pGfx->SetColor(Color);
	for(int i = 0; i < Segments; ++i)
	{
		const float A0 = (2.0f * pi * i) / Segments;
		const float A1 = (2.0f * pi * (i + 1)) / Segments;
		const vec2 P1(Center.x + std::cos(A0) * Rx, Center.y + std::sin(A0) * Ry);
		const vec2 P2(Center.x + std::cos(A1) * Rx, Center.y + std::sin(A1) * Ry);
		const IGraphics::CFreeformItem Tri(Center, P1, P2, P2);
		pGfx->QuadsDrawFreeform(&Tri, 1);
	}
}

void DrawCircle(IGraphics *pGfx, vec2 Center, float Radius, const ColorRGBA &Color, int Segments = 14)
{
	if(Color.a <= 0.001f || Radius <= 0.0f)
		return;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	EmitEllipseTriangles(pGfx, Center, Radius, Radius, Color, Segments);
	pGfx->QuadsEnd();
}

void DrawSoftGlow(IGraphics *pGfx, vec2 Center, float Rx, float Ry, const ColorRGBA &Color, int Layers = 12, int Segments = 20)
{
	if(Color.a <= 0.001f || Rx <= 0.0f || Ry <= 0.0f || Layers <= 0)
		return;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	const float StepAlpha = Color.a / (float)Layers;
	for(int i = 0; i < Layers; ++i)
	{
		const float T = 1.0f - (float)i / (float)Layers;
		const float Factor = 0.20f + 0.80f * T;
		EmitEllipseTriangles(pGfx, Center, Rx * Factor, Ry * Factor, Color.WithAlpha(StepAlpha * (0.65f + 0.7f * (1.0f - T))), Segments);
	}
	pGfx->QuadsEnd();
}

void DrawStar4(IGraphics *pGfx, vec2 Center, float Radius, const ColorRGBA &Color)
{
	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(Color);
	const IGraphics::CLineItem aCross[4] = {
		IGraphics::CLineItem(Center.x - Radius, Center.y, Center.x + Radius, Center.y),
		IGraphics::CLineItem(Center.x, Center.y - Radius, Center.x, Center.y + Radius),
		IGraphics::CLineItem(Center.x - Radius * 0.44f, Center.y - Radius * 0.44f, Center.x + Radius * 0.44f, Center.y + Radius * 0.44f),
		IGraphics::CLineItem(Center.x + Radius * 0.44f, Center.y - Radius * 0.44f, Center.x - Radius * 0.44f, Center.y + Radius * 0.44f)};
	pGfx->LinesDraw(aCross, 4);
	pGfx->LinesEnd();
}

void DrawSparkles(IGraphics *pGfx, double Now)
{
	const ColorRGBA aCols[3] = {s_Gold, s_Snow, s_Ice};
	for(int i = 0; i < MAX_SPARKLES; ++i)
	{
		SSparkle &S = s_aSparkles[i];
		if(!S.m_Active)
			continue;
		const float Age = (float)Now - S.m_Birth;
		if(Age < 0.0f || Age > 0.58f)
		{
			S.m_Active = false;
			continue;
		}
		const float T = Age / 0.58f;
		const float Alpha = (1.0f - T) * (1.0f - T);
		const vec2 P = S.m_Pos + S.m_Vel * Age + vec2(0.0f, 36.0f * Age * Age);
		DrawStar4(pGfx, P, S.m_Size * (1.0f + 0.5f * (1.0f - T)), aCols[S.m_ColorIdx].WithAlpha(Alpha));
	}
}

void DrawFestiveShimmer(IGraphics *pGfx, const CUIRect &Rect, double Time, float Alpha)
{
	if(Alpha <= 0.0f)
		return;
	const float Sweep = std::fmod((float)Time * 1.15f, 2.0f) - 0.5f;
	const float BarW = Rect.w * 0.26f;
	const float X0 = Rect.x + Sweep * Rect.w;
	const float ClampedX0 = std::max(Rect.x, X0);
	const float ClampedX1 = std::min(Rect.x + Rect.w, X0 + BarW);
	if(ClampedX1 <= ClampedX0)
		return;
	CUIRect Band = {ClampedX0, Rect.y, ClampedX1 - ClampedX0, Rect.h};
	Band.Draw(ColorRGBA(1.0f, 0.94f, 0.72f, Alpha), IGraphics::CORNER_ALL, 4.0f);
}

void DrawFestiveToggle(IGraphics *pGfx, CUi *pUi, int *pValue, const char *pLabel, CUIRect Row, double Now, bool WithRowCard = true)
{
	const bool Hovered = pUi->MouseInside(&Row);
	if(WithRowCard)
	{
		Row.Draw(Hovered ? s_RowHover : s_RowBg, IGraphics::CORNER_ALL, 5.0f);
		if(Hovered)
			DrawFestiveShimmer(pGfx, Row, Now, 0.08f);
	}
	else if(Hovered)
	{
		Row.Draw(ColorRGBA(1.0f, 1.0f, 1.0f, 0.06f), IGraphics::CORNER_ALL, 5.0f);
	}

	const float TrackW = 30.0f;
	const float TrackH = 16.0f;
	CUIRect Track = {Row.x + 6.0f, Row.y + (Row.h - TrackH) * 0.5f, TrackW, TrackH};
	if(*pValue)
	{
		DrawSoftGlow(pGfx, vec2(Track.x + Track.w * 0.5f, Track.y + Track.h * 0.5f), 20.0f, 13.0f, s_Emerald.WithAlpha(0.24f), 5, 12);
		Track.Draw(ColorRGBA(0.32f, 0.92f, 0.70f, 0.55f), IGraphics::CORNER_ALL, TrackH * 0.5f);
		CUIRect Inner = Track;
		Inner.Margin(1.0f, &Inner);
		Inner.Draw(s_Emerald, IGraphics::CORNER_ALL, (TrackH - 2.0f) * 0.5f);
	}
	else
	{
		Track.Draw(ColorRGBA(0.62f, 0.78f, 0.95f, 0.24f), IGraphics::CORNER_ALL, TrackH * 0.5f);
		CUIRect Inner = Track;
		Inner.Margin(1.0f, &Inner);
		Inner.Draw(ColorRGBA(0.03f, 0.08f, 0.14f, 0.90f), IGraphics::CORNER_ALL, (TrackH - 2.0f) * 0.5f);
	}

	const float KnobX = *pValue ? (Track.x + Track.w - 8.0f) : (Track.x + 8.0f);
	const vec2 Knob(KnobX, Track.y + Track.h * 0.5f);
	DrawCircle(pGfx, Knob, 6.2f, *pValue ? s_Gold.WithAlpha(0.55f) : ColorRGBA(0.75f, 0.85f, 0.95f, 0.22f), 12);
	DrawCircle(pGfx, Knob, 5.2f, *pValue ? ColorRGBA(1.0f, 0.99f, 0.95f, 1.0f) : ColorRGBA(0.72f, 0.81f, 0.90f, 0.92f), 12);

	if(pUi->DoButtonLogic(pValue, *pValue, &Row, BUTTONFLAG_LEFT))
	{
		*pValue ^= 1;
		SpawnSparkleBurst(Knob, Now);
	}

	CUIRect TextRect = {Track.x + Track.w + 9.0f, Row.y, std::max(0.0f, Row.w - (Track.w + 18.0f)), Row.h};
	pUi->DoLabel(&TextRect, Localize(pLabel), 12.8f, TEXTALIGN_ML);
}

void DrawVelvetBow(IGraphics *pGfx, vec2 Center)
{
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	pGfx->SetColor(s_Crimson);
	const IGraphics::CFreeformItem LeftLoop(Center, Center + vec2(-10.0f, -5.2f), Center + vec2(-11.0f, 3.0f), Center + vec2(-2.0f, 1.5f));
	const IGraphics::CFreeformItem RightLoop(Center, Center + vec2(10.0f, -5.2f), Center + vec2(11.0f, 3.0f), Center + vec2(2.0f, 1.5f));
	const IGraphics::CFreeformItem LeftTail(Center + vec2(-1.0f, 1.0f), Center + vec2(-6.4f, 10.0f), Center + vec2(-3.2f, 9.2f), Center + vec2(0.0f, 2.2f));
	const IGraphics::CFreeformItem RightTail(Center + vec2(1.0f, 1.0f), Center + vec2(6.4f, 10.0f), Center + vec2(3.2f, 9.2f), Center + vec2(0.0f, 2.2f));
	pGfx->QuadsDrawFreeform(&LeftLoop, 1);
	pGfx->QuadsDrawFreeform(&RightLoop, 1);
	pGfx->QuadsDrawFreeform(&LeftTail, 1);
	pGfx->QuadsDrawFreeform(&RightTail, 1);
	pGfx->QuadsEnd();
	DrawCircle(pGfx, Center, 2.5f, s_Gold, 10);
}

void DrawBauble(IGraphics *pGfx, vec2 Anchor, float CordLen, float Radius, float Sway, const ColorRGBA &Color)
{
	const vec2 Ball(Anchor.x + Sway, Anchor.y + CordLen + Radius);
	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(s_Gold.WithAlpha(0.80f));
	const IGraphics::CLineItem StringLine(Anchor, vec2(Ball.x, Ball.y - Radius - 1.5f));
	pGfx->LinesDraw(&StringLine, 1);
	pGfx->LinesEnd();

	DrawSoftGlow(pGfx, Ball, Radius * 2.2f, Radius * 2.2f, Color.WithAlpha(0.18f), 5, 14);
	CUIRect Cap = {Ball.x - 2.6f, Ball.y - Radius - 2.2f, 5.2f, 3.2f};
	Cap.Draw(s_Gold, IGraphics::CORNER_ALL, 1.0f);
	DrawCircle(pGfx, Ball, Radius, Color.WithAlpha(0.96f), 16);
	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(s_Gold.WithAlpha(0.68f));
	const IGraphics::CLineItem Band(Ball.x - Radius * 0.88f, Ball.y, Ball.x + Radius * 0.88f, Ball.y);
	pGfx->LinesDraw(&Band, 1);
	pGfx->LinesEnd();
	DrawCircle(pGfx, Ball + vec2(-Radius * 0.34f, -Radius * 0.34f), Radius * 0.25f, ColorRGBA(1.0f, 1.0f, 1.0f, 0.78f), 8);
}

void DrawMiniChristmasTree(IGraphics *pGfx, vec2 BaseCenter, float Scale, double Time, bool WithGifts)
{
	const float Sway = std::sin((float)Time * 1.1f) * 1.5f * Scale;
	DrawSoftGlow(pGfx, BaseCenter + vec2(0.0f, -48.0f * Scale), 58.0f * Scale, 60.0f * Scale, s_Emerald.WithAlpha(0.14f), 8, 16);

	CUIRect Trunk = {BaseCenter.x - 5.0f * Scale, BaseCenter.y - 12.0f * Scale, 10.0f * Scale, 13.0f * Scale};
	Trunk.Draw(ColorRGBA(0.32f, 0.19f, 0.11f, 0.96f), IGraphics::CORNER_ALL, 1.5f);

	pGfx->TextureClear();
	pGfx->QuadsBegin();
	for(int Tier = 0; Tier < 3; ++Tier)
	{
		const float HalfW = (35.0f - Tier * 8.2f) * Scale;
		const float YBot = BaseCenter.y - (10.0f + Tier * 22.0f) * Scale;
		const float YTop = YBot - (33.0f - Tier * 2.0f) * Scale;
		const float TipX = BaseCenter.x + Sway * (0.4f + Tier * 0.3f);

		pGfx->SetColor(Tier == 2 ? s_PineLight : s_PineDark);
		const IGraphics::CFreeformItem Tri(vec2(TipX, YTop), vec2(BaseCenter.x - HalfW, YBot), vec2(BaseCenter.x + HalfW, YBot), vec2(TipX, YTop));
		pGfx->QuadsDrawFreeform(&Tri, 1);

		pGfx->SetColor(s_Snow.WithAlpha(0.80f));
		const IGraphics::CFreeformItem SnowL(vec2(TipX, YTop + 2.0f * Scale), vec2(BaseCenter.x - HalfW, YBot), vec2(BaseCenter.x - HalfW * 0.54f, YBot - 4.0f * Scale), vec2(TipX, YTop + 2.0f * Scale));
		const IGraphics::CFreeformItem SnowR(vec2(TipX, YTop + 2.0f * Scale), vec2(BaseCenter.x + HalfW, YBot), vec2(BaseCenter.x + HalfW * 0.54f, YBot - 4.0f * Scale), vec2(TipX, YTop + 2.0f * Scale));
		pGfx->QuadsDrawFreeform(&SnowL, 1);
		pGfx->QuadsDrawFreeform(&SnowR, 1);
	}
	pGfx->QuadsEnd();

	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(s_Gold.WithAlpha(0.62f));
	const IGraphics::CLineItem aTinsel[2] = {
		IGraphics::CLineItem(BaseCenter.x - 20.0f * Scale, BaseCenter.y - 26.0f * Scale, BaseCenter.x + 21.0f * Scale, BaseCenter.y - 34.0f * Scale),
		IGraphics::CLineItem(BaseCenter.x - 14.0f * Scale, BaseCenter.y - 48.0f * Scale, BaseCenter.x + 15.0f * Scale, BaseCenter.y - 54.0f * Scale)};
	pGfx->LinesDraw(aTinsel, 2);
	pGfx->LinesEnd();

	const vec2 aOrns[5] = {
		BaseCenter + vec2(-12.0f * Scale, -24.0f * Scale),
		BaseCenter + vec2(11.0f * Scale, -20.0f * Scale),
		BaseCenter + vec2(-8.0f * Scale, -42.0f * Scale),
		BaseCenter + vec2(9.0f * Scale, -46.0f * Scale),
		BaseCenter + vec2(0.0f + Sway * 0.6f, -62.0f * Scale)};
	const ColorRGBA aColors[5] = {s_Red, s_Gold, s_Ice, s_Red, s_Gold};
	for(int i = 0; i < 5; ++i)
	{
		const float Pulse = 0.55f + 0.45f * (0.5f + 0.5f * std::sin((float)Time * 2.6f + (float)i * 1.3f));
		DrawSoftGlow(pGfx, aOrns[i], 5.8f * Scale, 5.8f * Scale, aColors[i].WithAlpha(0.30f * Pulse), 4, 10);
		DrawCircle(pGfx, aOrns[i], 2.6f * Scale, aColors[i].WithAlpha(0.95f * Pulse), 10);
	}

	const vec2 StarPos(BaseCenter.x + Sway, BaseCenter.y - 88.0f * Scale);
	const float StarPulse = 0.72f + 0.28f * std::sin((float)Time * 3.1f);
	DrawSoftGlow(pGfx, StarPos, 11.5f * Scale, 11.5f * Scale, s_Gold.WithAlpha(0.36f * StarPulse), 6, 12);
	DrawStar4(pGfx, StarPos, 6.4f * Scale, s_Gold.WithAlpha(StarPulse));

	if(WithGifts)
	{
		CUIRect Gift1 = {BaseCenter.x - 27.0f * Scale, BaseCenter.y - 11.0f * Scale, 14.0f * Scale, 12.0f * Scale};
		CUIRect Gift2 = {BaseCenter.x + 11.0f * Scale, BaseCenter.y - 10.0f * Scale, 13.0f * Scale, 11.0f * Scale};
		CUIRect Gift3 = {BaseCenter.x - 10.0f * Scale, BaseCenter.y - 8.0f * Scale, 11.0f * Scale, 9.0f * Scale};
		Gift1.Draw(s_Crimson, IGraphics::CORNER_ALL, 2.0f);
		Gift2.Draw(s_Emerald, IGraphics::CORNER_ALL, 2.0f);
		Gift3.Draw(ColorRGBA(0.24f, 0.56f, 0.92f, 0.95f), IGraphics::CORNER_ALL, 2.0f);
		CUIRect Rib1 = {Gift1.x + Gift1.w * 0.42f, Gift1.y, Gift1.w * 0.16f, Gift1.h};
		CUIRect Rib2 = {Gift2.x + Gift2.w * 0.42f, Gift2.y, Gift2.w * 0.16f, Gift2.h};
		CUIRect Rib3 = {Gift3.x + Gift3.w * 0.42f, Gift3.y, Gift3.w * 0.16f, Gift3.h};
		Rib1.Draw(s_Gold, 0, 0.0f);
		Rib2.Draw(s_Gold, 0, 0.0f);
		Rib3.Draw(s_Gold, 0, 0.0f);
	}
}

void DrawCozyCabin(IGraphics *pGfx, vec2 BaseRight, float Scale, double Time)
{
	// Tiny cozy winter cabin perched on the bottom-right snow bank
	const float CW = 48.0f * Scale;
	const float CH = 26.0f * Scale;
	CUIRect Body = {BaseRight.x - CW, BaseRight.y - CH, CW, CH};
	// Chimney + rising smoke puffs
	CUIRect Chimney = {Body.x + CW * 0.68f, Body.y - 16.0f * Scale, 7.0f * Scale, 12.0f * Scale};
	Chimney.Draw(ColorRGBA(0.28f, 0.19f, 0.16f, 0.92f), IGraphics::CORNER_ALL, 1.0f);
	for(int i = 0; i < 4; ++i)
	{
		const float Phase = std::fmod((float)Time * 0.55f + (float)i * 0.25f, 1.0f);
		const vec2 PuffPos(Chimney.x + 3.5f * Scale + std::sin((float)Time * 1.3f + (float)i) * 5.0f * Phase + Phase * 10.0f * Scale, Chimney.y - Phase * 28.0f * Scale);
		const float Rad = (3.0f + Phase * 5.5f) * Scale;
		DrawCircle(pGfx, PuffPos, Rad, ColorRGBA(0.88f, 0.94f, 1.0f, (1.0f - Phase) * 0.22f), 10);
	}

	Body.Draw(ColorRGBA(0.22f, 0.14f, 0.11f, 0.94f), IGraphics::CORNER_ALL, 2.0f);

	// Pitched snow-covered roof
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	pGfx->SetColor(ColorRGBA(0.16f, 0.10f, 0.08f, 0.96f));
	const IGraphics::CFreeformItem Roof(vec2(Body.x + CW * 0.5f, Body.y - 17.0f * Scale), vec2(Body.x - 6.0f * Scale, Body.y + 2.0f * Scale), vec2(Body.x + CW + 6.0f * Scale, Body.y + 2.0f * Scale), vec2(Body.x + CW * 0.5f, Body.y - 17.0f * Scale));
	pGfx->QuadsDrawFreeform(&Roof, 1);
	pGfx->SetColor(s_Snow.WithAlpha(0.88f));
	const IGraphics::CFreeformItem SnowRoof(vec2(Body.x + CW * 0.5f, Body.y - 18.0f * Scale), vec2(Body.x - 7.0f * Scale, Body.y + 1.0f * Scale), vec2(Body.x + CW + 7.0f * Scale, Body.y + 1.0f * Scale), vec2(Body.x + CW * 0.5f, Body.y - 18.0f * Scale));
	pGfx->QuadsDrawFreeform(&SnowRoof, 1);
	pGfx->QuadsEnd();

	// Flickering warm amber window
	const float Flicker = 0.82f + 0.18f * std::sin((float)Time * 5.2f) * std::cos((float)Time * 3.1f);
	CUIRect Win = {Body.x + CW * 0.22f, Body.y + 8.0f * Scale, 12.0f * Scale, 10.0f * Scale};
	DrawSoftGlow(pGfx, vec2(Win.x + Win.w * 0.5f, Win.y + Win.h * 0.5f), 20.0f * Scale, 16.0f * Scale, s_WarmWindow.WithAlpha(0.28f * Flicker), 6, 12);
	Win.Draw(s_WarmWindow.WithAlpha(Flicker), IGraphics::CORNER_ALL, 1.5f);
	// Door
	CUIRect Door = {Body.x + CW * 0.60f, Body.y + 10.0f * Scale, 10.0f * Scale, 16.0f * Scale};
	Door.Draw(ColorRGBA(0.36f, 0.20f, 0.12f, 0.96f), IGraphics::CORNER_ALL, 1.0f);
}

void DrawFestiveSnowAndGarland(IGraphics *pGfx, const CUIRect &Bounds, double Time)
{
	// 1. Soft horizontal aurora ribbons
	const float Shift = std::sin((float)Time * 0.42f) * 28.0f;
	DrawSoftGlow(pGfx, vec2(Bounds.x + Bounds.w * 0.26f + Shift, Bounds.y + Bounds.h * 0.15f), Bounds.w * 0.36f, Bounds.h * 0.22f, ColorRGBA(0.06f, 0.72f, 0.51f, 0.14f), 14, 22);
	DrawSoftGlow(pGfx, vec2(Bounds.x + Bounds.w * 0.74f - Shift, Bounds.y + Bounds.h * 0.20f), Bounds.w * 0.38f, Bounds.h * 0.25f, ColorRGBA(0.30f, 0.58f, 0.98f, 0.13f), 14, 22);
	DrawSoftGlow(pGfx, vec2(Bounds.x + Bounds.w * 0.52f, Bounds.y + Bounds.h * 0.58f), Bounds.w * 0.42f, Bounds.h * 0.30f, ColorRGBA(1.0f, 0.84f, 0.42f, 0.06f), 12, 20);

	// 2. Periodic diagonal shooting star comet across the upper aurora sky
	const float Cycle = std::fmod((float)Time, 6.5f);
	if(Cycle < 1.15f)
	{
		const float U = Cycle / 1.15f;
		const float Alpha = (U < 0.2f ? U / 0.2f : 1.0f - (U - 0.2f) / 0.8f) * 0.82f;
		const vec2 Head(Bounds.x + Bounds.w * (0.15f + 0.62f * U), Bounds.y + 38.0f + Bounds.h * 0.18f * U);
		const vec2 Tail = Head - vec2(58.0f, 20.0f);
		pGfx->TextureClear();
		pGfx->LinesBegin();
		pGfx->SetColor(ColorRGBA(0.92f, 0.97f, 1.0f, Alpha));
		const IGraphics::CLineItem Streak(Tail, Head);
		pGfx->LinesDraw(&Streak, 1);
		pGfx->LinesEnd();
		DrawSoftGlow(pGfx, Head, 10.0f, 10.0f, s_Gold.WithAlpha(Alpha * 0.55f), 4, 10);
		DrawStar4(pGfx, Head, 4.0f, ColorRGBA(1.0f, 0.98f, 0.90f, Alpha));
	}

	// 3. Two-depth rolling snowy horizon hills along the bottom
	constexpr int HillSegs = 32;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	pGfx->SetColor(ColorRGBA(0.06f, 0.15f, 0.24f, 0.62f));
	for(int i = 0; i < HillSegs; ++i)
	{
		const float T0 = (float)i / HillSegs;
		const float T1 = (float)(i + 1) / HillSegs;
		const float X0 = Bounds.x + 2.0f + T0 * (Bounds.w - 4.0f);
		const float X1 = Bounds.x + 2.0f + T1 * (Bounds.w - 4.0f);
		const float H0 = std::max(8.0f, 24.0f + 13.0f * std::sin(T0 * 3.8f + 0.2f) + 5.0f * std::cos(T0 * 8.2f));
		const float H1 = std::max(8.0f, 24.0f + 13.0f * std::sin(T1 * 3.8f + 0.2f) + 5.0f * std::cos(T1 * 8.2f));
		const float YB = Bounds.y + Bounds.h - 2.0f;
		const IGraphics::CFreeformItem Strip(vec2(X0, YB - H0), vec2(X1, YB - H1), vec2(X1, YB), vec2(X0, YB));
		pGfx->QuadsDrawFreeform(&Strip, 1);
	}
	pGfx->SetColor(ColorRGBA(0.11f, 0.24f, 0.36f, 0.72f));
	for(int i = 0; i < HillSegs; ++i)
	{
		const float T0 = (float)i / HillSegs;
		const float T1 = (float)(i + 1) / HillSegs;
		const float X0 = Bounds.x + 2.0f + T0 * (Bounds.w - 4.0f);
		const float X1 = Bounds.x + 2.0f + T1 * (Bounds.w - 4.0f);
		const float H0 = std::max(5.0f, 13.0f + 8.0f * std::sin(T0 * 4.8f + 1.8f));
		const float H1 = std::max(5.0f, 13.0f + 8.0f * std::sin(T1 * 4.8f + 1.8f));
		const float YB = Bounds.y + Bounds.h - 2.0f;
		const IGraphics::CFreeformItem Strip(vec2(X0, YB - H0), vec2(X1, YB - H1), vec2(X1, YB), vec2(X0, YB));
		pGfx->QuadsDrawFreeform(&Strip, 1);
	}
	pGfx->QuadsEnd();

	// 4. Cozy winter scene: hero tree under sidebar + glowing cabin & pine on right hill
	if(Bounds.h >= 340.0f)
	{
		DrawMiniChristmasTree(pGfx, vec2(Bounds.x + 68.0f, Bounds.y + Bounds.h - 14.0f), 0.96f, Time, true);
		DrawCozyCabin(pGfx, vec2(Bounds.x + Bounds.w - 22.0f, Bounds.y + Bounds.h - 12.0f), 0.78f, Time);
		DrawMiniChristmasTree(pGfx, vec2(Bounds.x + Bounds.w - 76.0f, Bounds.y + Bounds.h - 14.0f), 0.56f, Time + 1.1, false);
	}

	// 5. Two-depth parallax wind-reactive snowfall + twinkling 4-point ice stars
	constexpr int NumFlakes = 48;
	const float Wind = std::sin((float)Time * 0.35f) * 14.0f;
	for(int i = 0; i < NumFlakes; ++i)
	{
		const float Seed = (float)i * 19.37f;
		const bool Near = (i % 3 == 0);
		const float Speed = (Near ? 22.0f : 11.0f) + (float)(i % 4) * 4.5f;
		const float InnerH = std::max(40.0f, Bounds.h - 28.0f);
		const float YNorm = std::fmod((float)(Time * Speed) + Seed * 27.0f, InnerH);
		const float XBase = std::fmod(Seed * 83.0f, std::max(40.0f, Bounds.w - 20.0f));
		const float X = Bounds.x + std::clamp(10.0f + XBase + Wind * (Near ? 1.0f : 0.45f) + std::sin((float)Time * 0.95f + Seed) * 10.0f, 9.0f, Bounds.w - 9.0f);
		const float Y = Bounds.y + 18.0f + YNorm;
		const float Alpha = Near ? 0.48f : 0.24f;
		if(i % 8 == 0)
		{
			const float Twinkle = 0.55f + 0.45f * std::sin((float)Time * 2.4f + Seed);
			DrawStar4(pGfx, vec2(X, Y), Near ? 3.2f : 2.1f, ColorRGBA(0.95f, 0.98f, 1.0f, Alpha * Twinkle));
		}
		else
		{
			DrawCircle(pGfx, vec2(X, Y), Near ? 1.9f : 1.05f, ColorRGBA(0.92f, 0.97f, 1.0f, Alpha), 8);
		}
	}

	// 6. Lush evergreen pine garland with fanning twigs & red holly berries
	constexpr int Swags = 3;
	const float Inset = 8.0f;
	const float GW = Bounds.w - Inset * 2.0f;
	const float SegW = GW / Swags;
	auto WirePt = [&](float TGlobal) {
		const int Seg = std::min(Swags - 1, (int)(TGlobal * Swags));
		const float LT = TGlobal * Swags - Seg;
		const float X0 = Bounds.x + Inset + Seg * SegW;
		const float X2 = X0 + SegW;
		const float CX = (X0 + X2) * 0.5f;
		const float TopY = Bounds.y + 7.0f;
		const float CY = TopY + 23.0f;
		const float Inv = 1.0f - LT;
		return vec2(
			Inv * Inv * X0 + 2.0f * Inv * LT * CX + LT * LT * X2,
			Inv * Inv * TopY + 2.0f * Inv * LT * CY + LT * LT * TopY);
	};

	pGfx->TextureClear();
	pGfx->LinesBegin();
	constexpr int NeedleSteps = 58;
	for(int i = 0; i < NeedleSteps; ++i)
	{
		const vec2 A = WirePt((float)i / NeedleSteps);
		const vec2 B = WirePt((float)(i + 1) / NeedleSteps);
		pGfx->SetColor(s_PineDark);
		const IGraphics::CLineItem aWire[3] = {
			IGraphics::CLineItem(A, B),
			IGraphics::CLineItem(A + vec2(0.0f, 1.5f), B + vec2(0.0f, 1.5f)),
			IGraphics::CLineItem(A + vec2(0.0f, 3.0f), B + vec2(0.0f, 3.0f))};
		pGfx->LinesDraw(aWire, 3);
		pGfx->SetColor(i % 2 == 0 ? s_PineLight : s_PineDark);
		const float Fan = (i % 2 == 0 ? 5.6f : 4.4f);
		const IGraphics::CLineItem aTwigs[2] = {
			IGraphics::CLineItem(A, A + vec2(-3.2f, Fan)),
			IGraphics::CLineItem(A, A + vec2(3.2f, Fan - 1.2f))};
		pGfx->LinesDraw(aTwigs, 2);
	}
	pGfx->LinesEnd();

	// Little red holly berry clusters along the garland
	for(int i = 0; i < 6; ++i)
	{
		const vec2 BP = WirePt(((float)i + 0.5f) / 6.0f) + vec2(0.0f, 2.0f);
		DrawCircle(pGfx, BP + vec2(-2.2f, 0.0f), 1.6f, s_Crimson, 8);
		DrawCircle(pGfx, BP + vec2(2.2f, 0.0f), 1.6f, s_Crimson, 8);
		DrawCircle(pGfx, BP + vec2(0.0f, -2.0f), 1.6f, s_Red, 8);
	}

	// 7. Crystal icicles tucked beneath snow ledge
	constexpr int Icicles = 13;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	for(int i = 0; i < Icicles; ++i)
	{
		const float IX = Bounds.x + 18.0f + ((float)i + 0.5f) / Icicles * (Bounds.w - 36.0f);
		const float IH = 7.0f + (float)((i * 7 + 3) % 5) * 2.8f;
		const float IW = 2.0f + (float)(i % 2) * 0.9f;
		pGfx->SetColor(ColorRGBA(0.68f, 0.90f, 1.0f, 0.44f));
		const IGraphics::CFreeformItem Body(vec2(IX - IW, Bounds.y + 7.0f), vec2(IX + IW, Bounds.y + 7.0f), vec2(IX, Bounds.y + 7.0f + IH), vec2(IX, Bounds.y + 7.0f + IH));
		pGfx->QuadsDrawFreeform(&Body, 1);
		pGfx->SetColor(ColorRGBA(0.95f, 0.99f, 1.0f, 0.60f));
		const IGraphics::CFreeformItem Shine(vec2(IX - IW * 0.35f, Bounds.y + 7.0f), vec2(IX, Bounds.y + 7.0f), vec2(IX, Bounds.y + 7.0f + IH * 0.72f), vec2(IX, Bounds.y + 7.0f + IH * 0.72f));
		pGfx->QuadsDrawFreeform(&Shine, 1);
	}
	pGfx->QuadsEnd();

	// 8. Continuous seamless snow drift cap along top edge
	constexpr int SnowSegs = 44;
	pGfx->TextureClear();
	pGfx->QuadsBegin();
	pGfx->SetColor(s_Snow.WithAlpha(0.93f));
	for(int i = 0; i < SnowSegs; ++i)
	{
		const float T0 = (float)i / SnowSegs;
		const float T1 = (float)(i + 1) / SnowSegs;
		const float X0 = Bounds.x + 6.0f + T0 * (Bounds.w - 12.0f);
		const float X1 = Bounds.x + 6.0f + T1 * (Bounds.w - 12.0f);
		const float D0 = 6.5f + 2.4f * std::sin(T0 * 21.0f) + 1.2f * std::cos(T0 * 9.0f);
		const float D1 = 6.5f + 2.4f * std::sin(T1 * 21.0f) + 1.2f * std::cos(T1 * 9.0f);
		const IGraphics::CFreeformItem Cap(vec2(X0, Bounds.y + 0.5f), vec2(X1, Bounds.y + 0.5f), vec2(X1, Bounds.y + D1), vec2(X0, Bounds.y + D0));
		pGfx->QuadsDrawFreeform(&Cap, 1);
	}
	pGfx->QuadsEnd();

	// 9. Chasing soft multi-layer fairy lights
	constexpr int Bulbs = 17;
	const ColorRGBA aPalette[4] = {s_Red, s_Gold, s_Emerald, s_Ice};
	for(int i = 0; i < Bulbs; ++i)
	{
		const vec2 Pt = WirePt(((float)i + 0.5f) / Bulbs);
		const ColorRGBA Base = aPalette[i % 4];
		const float Phase = (float)Time * 2.8f - (float)i * 0.55f;
		const float Twinkle = 0.50f + 0.50f * (0.5f + 0.5f * std::sin(Phase));
		const vec2 BulbPos = Pt + vec2(0.0f, 6.0f);
		DrawSoftGlow(pGfx, BulbPos, 14.0f, 14.0f, Base.WithAlpha(0.36f * Twinkle), 7, 14);
		DrawCircle(pGfx, BulbPos, 3.7f, Base.WithAlpha(0.96f * Twinkle), 10);
		DrawCircle(pGfx, BulbPos + vec2(-1.0f, -1.0f), 1.0f, ColorRGBA(1.0f, 1.0f, 1.0f, 0.90f * Twinkle), 6);
	}

	// 10. Velvet bows at inner swag peaks
	DrawVelvetBow(pGfx, WirePt(1.0f / 3.0f) + vec2(0.0f, 1.5f));
	DrawVelvetBow(pGfx, WirePt(2.0f / 3.0f) + vec2(0.0f, 1.5f));

	// 11. Three hanging corner baubles cleanly above the header row
	const float Sway = std::sin((float)Time * 1.45f) * 2.2f;
	DrawBauble(pGfx, vec2(Bounds.x + 18.0f, Bounds.y + 8.0f), 17.0f, 6.2f, Sway, s_Red);
	DrawBauble(pGfx, vec2(Bounds.x + Bounds.w - 18.0f, Bounds.y + 8.0f), 17.0f, 6.2f, -Sway, s_Gold);
	DrawBauble(pGfx, vec2(Bounds.x + Bounds.w - 40.0f, Bounds.y + 10.0f), 11.0f, 4.8f, Sway * 0.8f, s_Emerald);

	// 12. Delicate golden filigree corners at bottom-left & bottom-right
	pGfx->TextureClear();
	pGfx->LinesBegin();
	pGfx->SetColor(s_Gold.WithAlpha(0.62f));
	const float BLx = Bounds.x + 8.0f, BLy = Bounds.y + Bounds.h - 8.0f;
	const float BRx = Bounds.x + Bounds.w - 8.0f, BRy = Bounds.y + Bounds.h - 8.0f;
	const IGraphics::CLineItem aCorners[4] = {
		IGraphics::CLineItem(BLx, BLy, BLx + 24.0f, BLy),
		IGraphics::CLineItem(BLx, BLy, BLx, BLy - 24.0f),
		IGraphics::CLineItem(BRx, BRy, BRx - 24.0f, BRy),
		IGraphics::CLineItem(BRx, BRy, BRx, BRy - 24.0f)};
	pGfx->LinesDraw(aCorners, 4);
	pGfx->LinesEnd();
	DrawCircle(pGfx, vec2(BLx + 1.5f, BLy - 1.5f), 2.1f, s_Gold.WithAlpha(0.82f), 8);
	DrawCircle(pGfx, vec2(BRx - 1.5f, BRy - 1.5f), 2.1f, s_Gold.WithAlpha(0.82f), 8);
}
} // namespace

void CMenus::RenderSettingsHZ(CUIRect MainView)
{
	static int s_SelectedTab = 0;
	static CButtonContainer s_aTabs[8];
	static CButtonContainer s_aPaletteBtns[4];
	static const char *apTabs[] = {"Aim", "Avoid", "TAS", "Misc", "Visuals", "Fly Helper", "Dummy", "Theme"};

	const bool Festive = g_Config.m_ClHzFestive != 0;
	const int PaletteIdx = std::clamp(g_Config.m_ClHzFestivePalette, 0, 3);
	const SFestiveGlobalPalette &GlobalPal = s_aGlobalPalettes[PaletteIdx];
	const double Now = Client()->LocalTime();

	if(Festive)
	{
		MainView.Draw(ColorRGBA(1.0f, 0.85f, 0.45f, 0.28f), IGraphics::CORNER_ALL, 9.0f);
		MainView.Margin(1.0f, &MainView);
		MainView.Draw(s_BgMidnight, IGraphics::CORNER_ALL, 8.0f);
		DrawFestiveSnowAndGarland(Graphics(), MainView, Now);
		MainView.Margin(14.0f, &MainView);
		MainView.HSplitTop(28.0f, nullptr, &MainView);
	}

	CUIRect Row, Sidebar, Content, Tab, Label, Control;
	MainView.HSplitTop(32.0f, &Row, &MainView);
	{
		CUIRect TitleRect, ToggleRect;
		Row.VSplitRight(156.0f, &TitleRect, &ToggleRect);
		if(Festive)
		{
			DrawStar4(Graphics(), vec2(TitleRect.x + 8.0f, TitleRect.y + TitleRect.h * 0.5f), 5.2f, s_Gold.WithAlpha(0.92f));
			TitleRect.VSplitLeft(19.0f, nullptr, &TitleRect);
			CUIRect HzText, BadgeRect;
			TitleRect.VSplitLeft(34.0f, &HzText, &BadgeRect);
			TextRender()->TextColor(s_Gold);
			Ui()->DoLabel(&HzText, Localize("HZ"), 20.0f, TEXTALIGN_ML);
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);

			// Live New Year countdown pill badge
			CUIRect Pill = {BadgeRect.x + 6.0f, BadgeRect.y + 6.0f, 128.0f, 20.0f};
			Pill.Draw(ColorRGBA(0.75f, 0.16f, 0.26f, 0.36f), IGraphics::CORNER_ALL, 10.0f);
			CUIRect PillIn = Pill;
			PillIn.Margin(1.0f, &PillIn);
			PillIn.Draw(ColorRGBA(0.06f, 0.15f, 0.25f, 0.80f), IGraphics::CORNER_ALL, 9.0f);
			char aBuf[48];
			const int Days = DaysUntilNewYear();
			if(Days > 0)
				std::snprintf(aBuf, sizeof(aBuf), "NEW YEAR: %dd", Days);
			else
				std::snprintf(aBuf, sizeof(aBuf), "HAPPY NEW YEAR!");
			TextRender()->TextColor(s_Gold.WithAlpha(0.95f));
			Ui()->DoLabel(&Pill, aBuf, 10.5f, TEXTALIGN_MC);
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);

			DrawFestiveToggle(Graphics(), Ui(), &g_Config.m_ClHzFestive, "Festive theme", ToggleRect, Now, false);
		}
		else
		{
			Ui()->DoLabel(&TitleRect, Localize("HZ"), 20.0f, TEXTALIGN_ML);
			if(DoButton_CheckBox(&g_Config.m_ClHzFestive, Localize("Festive theme"), g_Config.m_ClHzFestive, &ToggleRect))
				g_Config.m_ClHzFestive ^= 1;
		}
	}

	const ColorRGBA Accent = (s_SelectedTab == 7) ? GlobalPal.m_Accent : s_aTabAccents[std::clamp(s_SelectedTab, 0, 7)];

	if(Festive)
	{
		CUIRect Divider;
		MainView.HSplitTop(1.0f, &Divider, &MainView);
		Divider.Draw(Accent.WithAlpha(0.30f), 0, 0.0f);
	}

	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.VSplitLeft(138.0f, &Sidebar, &Content);
	Content.VSplitLeft(16.0f, nullptr, &Content);
	Content.HSplitTop(2.0f, nullptr, &Content);

	for(int i = 0; i < 8; ++i)
	{
		Sidebar.HSplitTop(33.0f, &Tab, &Sidebar);
		if(Festive)
		{
			const bool Active = s_SelectedTab == i;
			const bool Hovered = Ui()->MouseInside(&Tab);
			const ColorRGBA TabCol = (i == 7) ? GlobalPal.m_Primary : s_aTabAccents[i];
			if(Hovered && !Active)
				Tab.y -= 1.0f;
			if(Active)
			{
				DrawSoftGlow(Graphics(), vec2(Tab.x + Tab.w * 0.5f, Tab.y + Tab.h * 0.5f), Tab.w * 0.56f, Tab.h * 0.85f, TabCol.WithAlpha(0.24f), 6, 14);
				Tab.Draw(TabCol.WithAlpha(0.82f), IGraphics::CORNER_ALL, 7.0f);
				CUIRect Inner = Tab;
				Inner.Margin(1.0f, &Inner);
				Inner.Draw(ColorRGBA(TabCol.r * 0.42f + 0.06f, TabCol.g * 0.28f + 0.05f, TabCol.b * 0.34f + 0.08f, 0.94f), IGraphics::CORNER_ALL, 6.0f);
				CUIRect Bar = {Tab.x + 3.0f, Tab.y + 8.0f, 3.0f, Tab.h - 16.0f};
				Bar.Draw(TabCol, IGraphics::CORNER_ALL, 1.5f);
				// Delicate snow puff resting on top of the active tab
				CUIRect Puff = {Tab.x + 14.0f, Tab.y - 2.0f, Tab.w - 28.0f, 3.5f};
				Puff.Draw(s_Snow.WithAlpha(0.88f), IGraphics::CORNER_ALL, 1.8f);
			}
			else
			{
				Tab.Draw(Hovered ? s_TabHover : s_TabIdle, IGraphics::CORNER_ALL, 6.0f);
				if(Hovered)
				{
					CUIRect Hint = {Tab.x + 3.0f, Tab.y + 10.0f, 2.5f, Tab.h - 20.0f};
					Hint.Draw(TabCol.WithAlpha(0.65f), IGraphics::CORNER_ALL, 1.2f);
				}
			}
			if(Hovered || Active)
				DrawFestiveShimmer(Graphics(), Tab, Now, Hovered ? 0.16f : 0.07f);
			if(Ui()->DoButtonLogic(&s_aTabs[i], Active, &Tab, BUTTONFLAG_LEFT))
			{
				s_SelectedTab = i;
				SpawnSparkleBurst(vec2(Tab.x + Tab.w * 0.5f, Tab.y + Tab.h * 0.5f), Now);
			}
			CUIRect LabelRect = Tab;
			LabelRect.VSplitLeft(8.0f, nullptr, &LabelRect);
			LabelRect.VSplitRight(6.0f, &LabelRect, nullptr);
			TextRender()->TextColor(Active ? ColorRGBA(1.0f, 0.98f, 0.93f, 1.0f) : ColorRGBA(0.88f, 0.94f, 1.0f, 0.92f));
			Ui()->DoLabel(&LabelRect, Localize(apTabs[i]), 12.6f, TEXTALIGN_MC);
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
		}
		else
		{
			if(DoButton_MenuTab(&s_aTabs[i], Localize(apTabs[i]), s_SelectedTab == i, &Tab, IGraphics::CORNER_ALL))
				s_SelectedTab = i;
		}
		Sidebar.HSplitTop(5.0f, nullptr, &Sidebar);
	}

	const bool Compact = (s_SelectedTab == 4);
	const float CheckH = Compact ? 24.0f : 28.0f;
	const float CheckGap = Compact ? 2.0f : 3.0f;

	auto Check = [&](int *pValue, const char *pLabel) {
		Content.HSplitTop(CheckH, &Row, &Content);
		if(Festive)
		{
			DrawFestiveToggle(Graphics(), Ui(), pValue, pLabel, Row, Now, true);
			Content.HSplitTop(CheckGap, nullptr, &Content);
		}
		else
		{
			if(DoButton_CheckBox(pValue, Localize(pLabel), *pValue, &Row))
				*pValue ^= 1;
		}
	};

	auto Note = [&](const char *pText, float Height = 42.0f) {
		Content.HSplitTop(3.0f, nullptr, &Content);
		Content.HSplitTop(Height, &Row, &Content);
		if(Festive)
		{
			Row.Draw(s_NoteBg, IGraphics::CORNER_ALL, 6.0f);
			CUIRect Bar = {Row.x, Row.y + 6.0f, 3.0f, std::max(4.0f, Row.h - 12.0f)};
			Bar.Draw(Accent.WithAlpha(0.75f), IGraphics::CORNER_ALL, 1.5f);
			CUIRect Inner = Row;
			Inner.VSplitLeft(12.0f, nullptr, &Inner);
			Inner.VSplitRight(10.0f, &Inner, nullptr);
			Inner.HMargin(6.0f, &Inner);
			TextRender()->TextColor(ColorRGBA(0.84f, 0.92f, 1.0f, 0.90f));
			Ui()->DoLabel(&Inner, Localize(pText), 11.4f, TEXTALIGN_ML);
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
		}
		else
		{
			Ui()->DoLabel(&Row, Localize(pText), 12.2f, TEXTALIGN_TL);
		}
		Content.HSplitTop(4.0f, nullptr, &Content);
	};

	auto Section = [&](const char *pText, const char *pBadge) {
		Content.HSplitTop(27.0f, &Row, &Content);
		if(Festive)
		{
			CUIRect Bar = {Row.x, Row.y + 5.0f, 3.5f, Row.h - 10.0f};
			Bar.Draw(Accent, IGraphics::CORNER_ALL, 1.5f);
			Row.VSplitLeft(10.0f, nullptr, &Row);
			CUIRect TitleR, BadgeR;
			Row.VSplitRight(88.0f, &TitleR, &BadgeR);
			TextRender()->TextColor(Accent);
			Ui()->DoLabel(&TitleR, Localize(pText), 14.5f, TEXTALIGN_ML);
			if(pBadge && pBadge[0])
			{
				CUIRect Pill = {BadgeR.x, BadgeR.y + 5.0f, BadgeR.w, 17.0f};
				Pill.Draw(Accent.WithAlpha(0.22f), IGraphics::CORNER_ALL, 8.5f);
				CUIRect PillIn = Pill;
				PillIn.Margin(1.0f, &PillIn);
				PillIn.Draw(ColorRGBA(0.05f, 0.12f, 0.21f, 0.85f), IGraphics::CORNER_ALL, 7.5f);
				TextRender()->TextColor(Accent.WithAlpha(0.95f));
				Ui()->DoLabel(&Pill, pBadge, 9.8f, TEXTALIGN_MC);
			}
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
			CUIRect Rule;
			Content.HSplitTop(1.0f, &Rule, &Content);
			Rule.Draw(Accent.WithAlpha(0.20f), 0, 0.0f);
			Content.HSplitTop(4.0f, nullptr, &Content);
		}
		else
		{
			Ui()->DoLabel(&Row, Localize(pText), 15.0f, TEXTALIGN_ML);
		}
	};

	auto Bind = [&](int Index, const char *pLabel, const char *pCommand) {
		if(Festive)
		{
			const float BH = Compact ? 24.0f : 26.0f;
			CUIRect Back = {Content.x - 6.0f, Content.y, Content.w + 6.0f, BH};
			Back.Draw(s_RowBg, IGraphics::CORNER_ALL, 5.0f);
			CUIRect Edge = {Back.x, Back.y + 5.0f, 2.5f, std::max(4.0f, BH - 10.0f)};
			Edge.Draw(Accent.WithAlpha(0.68f), IGraphics::CORNER_ALL, 1.2f);
		}
		RenderSettingsS1ndromBind(Content, Index, pLabel, pCommand);
		if(Festive)
			Content.HSplitTop(Compact ? 1.0f : 3.0f, nullptr, &Content);
	};

	auto FestiveSlider = [&](int *pValue, const char *pLabel, int Min, int Max, const char *pUnit) {
		Content.HSplitTop(30.0f, &Row, &Content);
		if(Festive)
			Row.Draw(s_RowBg, IGraphics::CORNER_ALL, 5.0f);
		Row.VSplitLeft(192.0f, &Label, &Control);
		if(Festive)
		{
			Label.VSplitLeft(10.0f, nullptr, &Label);
			Control.VSplitRight(6.0f, &Control, nullptr);
		}
		Ui()->DoLabel(&Label, Localize(pLabel), 12.6f, TEXTALIGN_ML);
		if(Festive)
		{
			const float Pct = Max > Min ? std::clamp((float)(*pValue - Min) / (float)(Max - Min), 0.0f, 1.0f) : 0.0f;
			CUIRect Track = Control;
			Track.HMargin(5.0f, &Track);
			Track.Draw(ColorRGBA(0.02f, 0.06f, 0.11f, 0.88f), IGraphics::CORNER_ALL, 5.0f);
			CUIRect Fill = Track;
			Fill.w = std::max(10.0f, Track.w * Pct);
			Fill.Draw(Accent.WithAlpha(0.88f), IGraphics::CORNER_ALL, 5.0f);
			CUIRect TopGlint = Fill;
			TopGlint.h = Fill.h * 0.40f;
			TopGlint.Draw(ColorRGBA(1.0f, 1.0f, 1.0f, 0.22f), IGraphics::CORNER_ALL, 4.0f);
			DrawFestiveShimmer(Graphics(), Fill, Now, 0.22f);
			const vec2 Thumb(Fill.x + Fill.w - 4.0f, Track.y + Track.h * 0.5f);
			DrawCircle(Graphics(), Thumb, 6.2f, Accent, 12);
			DrawCircle(Graphics(), Thumb, 4.0f, s_Snow, 10);
		}
		Ui()->DoScrollbarOption(pValue, pValue, &Control, "", Min, Max,
			&CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, pUnit);
		if(Festive)
			Content.HSplitTop(3.0f, nullptr, &Content);
	};

	switch(s_SelectedTab)
	{
	case 0:
		Section("Hook Aim", "AIM");
		Check(&g_Config.m_ClHookAim, "Enable Hook Aim");
		Check(&g_Config.m_ClHookAimShowFov, "Show FOV");
		FestiveSlider(&g_Config.m_ClHookAimFov, "FOV angle", 5, 180, "°");
		Bind(0, "Hook Aim bind", "toggle cl_hook_aim");
		Bind(1, "FOV display bind", "toggle cl_hook_aim_show_fov");
		Note("The FOV is a visual overlay. Hook Aim still checks line of sight and only adjusts aim while hook is held.", 46.0f);
		break;
	case 1:
		Section("Avoid Freeze", "FREEZE");
		Check(&g_Config.m_ClAvoidFreeze, "Avoid Freeze");
		Bind(3, "Avoid Freeze bind", "toggle cl_avoid_freeze");
		FestiveSlider(&g_Config.m_ClHzAvoidLookahead, "Reaction window", 1, 8, Localize("ticks"));
		Note("The predictor uses local DDNet physics. Teleports, impulses and server corrections can change the result.", 46.0f);
		break;
	case 2:
		Section("TAS — test mode", "TEST");
		Check(&g_Config.m_ClHzTestMode, "Enable private test mode");
		Bind(8, "Test mode bind", "toggle cl_hz_test_mode");
		Note("Use only on your own or an authorized test server. This switch cannot verify server ownership.", 38.0f);
		Section("TAS controls", "REC / PLAY");
		Bind(9, "Start recording", "hz_tas_record");
		Bind(10, "Play recording", "hz_tas_play");
		Bind(11, "Stop TAS", "hz_tas_stop");
		Note("Recording holds up to 60 seconds of input in memory. Commands: hz_tas_record, hz_tas_play, hz_tas_stop.", 40.0f);
		break;
	case 3:
		Section("Movement", "MOVEMENT");
		Check(&g_Config.m_ClAutoAled, "Auto Aled");
		Bind(4, "Auto Aled bind", "toggle cl_auto_aled");
		Check(&g_Config.m_ClPixelWalk, "PixelWalk");
		Bind(2, "PixelWalk bind", "toggle cl_pixel_walk");
		Section("Trajectory preview", "PREVIEW");
		Check(&g_Config.m_ClHzTrajectory, "Show run and jump path");
		Bind(6, "Movement path bind", "toggle cl_hz_trajectory");
		Check(&g_Config.m_ClHzGrenadeTrajectory, "Show grenade path");
		Bind(7, "Grenade path bind", "toggle cl_hz_grenade_trajectory");
		Note("Null Movement, Balancebot and Auto Pseudofly are not implemented in this build.", 38.0f);
		break;
	case 4:
		Section("Visuals", "OVERLAY");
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
		Section("Fly Helper", "VISUAL ONLY");
		if(Festive)
		{
			CUIRect Card;
			Content.HSplitTop(112.0f, &Card, &Content);
			Card.Draw(s_NoteBg, IGraphics::CORNER_ALL, 8.0f);
			CUIRect Edge = {Card.x, Card.y + 10.0f, 3.0f, Card.h - 20.0f};
			Edge.Draw(Accent, IGraphics::CORNER_ALL, 1.5f);
			const vec2 Emblem(Card.x + 50.0f, Card.y + Card.h * 0.5f);
			DrawSoftGlow(Graphics(), Emblem, 32.0f, 32.0f, Accent.WithAlpha(0.20f), 6, 14);
			DrawCircle(Graphics(), Emblem, 22.0f, Accent.WithAlpha(0.16f), 16);
			DrawStar4(Graphics(), Emblem, 14.0f, Accent);
			DrawStar4(Graphics(), Emblem, 7.0f, s_Snow);
			CUIRect TextCol = {Card.x + 92.0f, Card.y + 18.0f, std::max(40.0f, Card.w - 108.0f), Card.h - 36.0f};
			CUIRect Head, Body;
			TextCol.HSplitTop(24.0f, &Head, &Body);
			TextRender()->TextColor(s_Gold);
			Ui()->DoLabel(&Head, Localize("Trajectory preview only"), 14.0f, TEXTALIGN_ML);
			TextRender()->TextColor(ColorRGBA(0.84f, 0.92f, 1.0f, 0.90f));
			Ui()->DoLabel(&Body, Localize("Fly Helper automation is not implemented. The trajectory preview is visual only and does not generate movement input."), 11.8f, TEXTALIGN_TL);
			TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
		}
		else
		{
			Note("Fly Helper automation is not implemented. The trajectory preview is visual only and does not generate movement input.", 48.0f);
		}
		break;
	case 6:
		Section("Dummy", "HAMMER");
		FestiveSlider(&g_Config.m_ClS1ndromDummyHammerInterval, "Dummy hammer interval", 1, 25, Localize("ticks"));
		Bind(5, "Dummy fast hammer bind", "+toggle cl_dummy_hammer 1 0");
		Note("The assigned key is manual; the game server still enforces its hammer hit cooldown.", 44.0f);
		break;
	case 7:
		Section("Global DDNet theme", "ALL MENUS");
		Check(&g_Config.m_ClHzFestive, "Festive HZ background & garland");
		Check(&g_Config.m_ClHzFestiveGlobal, "Apply New Year theme to ALL DDNet");
		Section("Theme style", "PALETTE");
		for(int RowIdx = 0; RowIdx < 2; ++RowIdx)
		{
			CUIRect PalRow, LeftCard, RightCard;
			Content.HSplitTop(34.0f, &PalRow, &Content);
			PalRow.VSplitMid(&LeftCard, &RightCard, 8.0f);
			CUIRect aCards[2] = {LeftCard, RightCard};
			for(int ColIdx = 0; ColIdx < 2; ++ColIdx)
			{
				const int p = RowIdx * 2 + ColIdx;
				const SFestiveGlobalPalette &Pal = s_aGlobalPalettes[p];
				const bool Selected = (PaletteIdx == p);
				CUIRect Card = aCards[ColIdx];
				const bool Hovered = Ui()->MouseInside(&Card);
				if(Festive)
				{
					if(Selected)
					{
						DrawSoftGlow(Graphics(), vec2(Card.x + Card.w * 0.5f, Card.y + Card.h * 0.5f), Card.w * 0.54f, Card.h * 0.85f, Pal.m_Primary.WithAlpha(0.24f), 5, 12);
						Card.Draw(Pal.m_Accent.WithAlpha(0.90f), IGraphics::CORNER_ALL, 6.0f);
					}
					else
					{
						Card.Draw(Hovered ? Pal.m_Accent.WithAlpha(0.45f) : ColorRGBA(0.62f, 0.78f, 0.95f, 0.16f), IGraphics::CORNER_ALL, 6.0f);
					}
					CUIRect Inner = Card;
					Inner.Margin(1.0f, &Inner);
					Inner.Draw(Selected ? Pal.m_Primary.WithAlpha(0.65f) : (Hovered ? Pal.m_Hover : Pal.m_Idle), IGraphics::CORNER_ALL, 5.0f);
					if(Selected || Hovered)
						DrawFestiveShimmer(Graphics(), Inner, Now, Selected ? 0.10f : 0.08f);
					DrawCircle(Graphics(), vec2(Card.x + 15.0f, Card.y + Card.h * 0.5f), 6.2f, Pal.m_Accent.WithAlpha(0.92f), 12);
					DrawCircle(Graphics(), vec2(Card.x + 15.0f, Card.y + Card.h * 0.5f), 4.6f, Pal.m_Primary, 12);
					CUIRect NameR = Card;
					NameR.VSplitLeft(28.0f, nullptr, &NameR);
					NameR.VSplitRight(8.0f, &NameR, nullptr);
					TextRender()->TextColor(Selected ? ColorRGBA(1.0f, 0.98f, 0.93f, 1.0f) : ColorRGBA(0.88f, 0.94f, 1.0f, 0.92f));
					Ui()->DoLabel(&NameR, Localize(Pal.m_pName), 12.2f, TEXTALIGN_ML);
					TextRender()->TextColor(1.0f, 1.0f, 1.0f, 1.0f);
				}
				else
				{
					if(DoButton_MenuTab(&s_aPaletteBtns[p], Localize(Pal.m_pName), Selected, &Card, IGraphics::CORNER_ALL))
						g_Config.m_ClHzFestivePalette = p;
				}
				if(Festive && Ui()->DoButtonLogic(&s_aPaletteBtns[p], Selected, &Card, BUTTONFLAG_LEFT))
				{
					g_Config.m_ClHzFestivePalette = p;
					SpawnSparkleBurst(vec2(Card.x + Card.w * 0.5f, Card.y + Card.h * 0.5f), Now);
				}
			}
			Content.HSplitTop(5.0f, nullptr, &Content);
		}
		Check(&g_Config.m_ClHzFestiveTopbar, "Top bar & settings sidebar");
		Check(&g_Config.m_ClHzFestiveSnow, "Snow caps on active buttons");
		Check(&g_Config.m_ClHzFestiveGlow, "Glowing borders & hover shimmer");
		FestiveSlider(&g_Config.m_ClHzFestiveIntensity, "Color intensity", 30, 100, "%");
		Note("Themes all DDNet buttons, tabs, checkboxes and navigation bars across Settings, Browser and In-Game menus.", 42.0f);
		break;
	}

	if(Festive)
		DrawSparkles(Graphics(), Now);
}
`;

export const DDNET_FESTIVE_PS1 = `$ErrorActionPreference = "Stop"

$Base = if ($env:GITHUB_WORKSPACE) { $env:GITHUB_WORKSPACE } else { Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
$Root = Join-Path $Base "ddnet-source"
if(-not (Test-Path $Root)) {
	throw "ddnet-source folder not found at: $Root"
}
$ConfigPath = Join-Path $Root "src/engine/shared/config_variables.h"
$NL = [string][char]10

$Config = [IO.File]::ReadAllText($ConfigPath).Replace("\`r\`n", $NL)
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
Write-Host "[OK] Installed menus_settings_hz.cpp (New Year v5 with Theme tab)."

# Global DDNet button/tab/checkbox theming inside src/game/client/components/menus.cpp
$MenusPath = Join-Path $Root "src/game/client/components/menus.cpp"
if(Test-Path $MenusPath) {
	$Menus = [IO.File]::ReadAllText($MenusPath).Replace("\`r\`n", $NL)
	$Marker = "S1NDROM_FESTIVE_GLOBAL_V5"
	if(-not $Menus.Contains($Marker)) {
		$HelperCode = @'
// S1NDROM_FESTIVE_GLOBAL_V5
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
		$MenusAnchor = '#include "menus.h"'
		$MIdx = $Menus.IndexOf($MenusAnchor, [StringComparison]::Ordinal)
		if($MIdx -ge 0) {
			$InsertAt = $MIdx + $MenusAnchor.Length
			$Menus = $Menus.Insert($InsertAt, $NL + $HelperCode + $NL)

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
			$Menus = Patch-FunctionDrawCall $Menus 'int\s+CMenus::DoButton_Menu\s*\(' $DrawPattern 'if(g_Config.m_ClHzFestiveGlobal != 0) S1DrawGlobalButtonBg(*pRect, __CORNERS__, __ROUND__, Ui()->MouseInside(pRect), Checked != 0, false); else __ORIG__' 'DoButton_Menu'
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
			$Menus = Patch-FunctionDrawCall $Menus 'int\s+CMenus::DoButton_CheckBox_Common\s*\(' 'Box\.Draw\([^;]+\);' 'if(g_Config.m_ClHzFestiveGlobal != 0) S1DrawGlobalButtonBg(Box, IGraphics::CORNER_ALL, 3.0f, Ui()->MouseInside(&Box), false, false); else __ORIG__' 'DoButton_CheckBox_Common'

			[IO.File]::WriteAllText($MenusPath, $Menus, [Text.UTF8Encoding]::new($false))
		} else {
			Write-Host "[WARN] Could not locate #include ""menus.h"" in menus.cpp — global theme hook skipped."
		}
	} else {
		Write-Host "[SKIP] Global New Year theme already present in menus.cpp."
	}
}
# Copy festive DDNet data/ textures and configs if present
$DataSrc = Join-Path $PSScriptRoot "data"
if(-not (Test-Path $DataSrc)) {
	$DataSrc = Join-Path $Base "overlay/hz/data"
}
$DataDst = Join-Path $Root "data"
if((Test-Path $DataSrc) -and (Test-Path $DataDst)) {
	$DataFiles = Get-ChildItem -Path $DataSrc -File | Where-Object { $_.Extension -ne ".zip" }
	foreach($F in $DataFiles) {
		Copy-Item $F.FullName (Join-Path $DataDst $F.Name) -Force
	}
	Write-Host "[OK] Copied $($DataFiles.Count) festive DDNet data/ files into ddnet-source/data."
} else {
	Write-Host "[SKIP] No overlay/hz/data folder found — unpack s1ndrom-ddnet-festive-pack.zip there to bundle festive textures."
}
Write-Host "Applied New Year festive HZ theme v5 (cl_hz_festive + cl_hz_festive_global)."
`;

export const DDNET_FESTIVE_BAT = `@echo off
setlocal
echo === S1ndrom DDNet Festive Builder ===
if not exist "%~dp0ddnet-source\\CMakeLists.txt" (
  echo [!] Folder ddnet-source not found next to this script.
  echo     Clone DDNet 20.3 into "%~dp0ddnet-source" or use GitHub Actions.
  pause
  exit /b 1
)

echo [1/2] Applying festive HZ patch...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0overlay\\hz\\apply-hz-festive.ps1"
if errorlevel 1 (
  echo [!] Patch failed.
  pause
  exit /b 1
)

echo [2/2] Building DDNet.exe (Release)...
cmake -S "%~dp0ddnet-source" -B "%~dp0build-festive" -DCLIENT=ON -DSERVER=OFF
if errorlevel 1 (
  echo [!] CMake configure failed. Make sure Visual Studio Build Tools and CMake are installed.
  pause
  exit /b 1
)
cmake --build "%~dp0build-festive" --config Release --target DDNet
if errorlevel 1 (
  echo [!] Build failed.
  pause
  exit /b 1
)

echo [OK] Done! Your DDNet.exe is inside "%~dp0build-festive\\Release".
pause
`;

export const DDNET_WORKFLOW_SNIPPET = `      - name: Apply festive New Year HZ UI theme
        shell: pwsh
        run: |
          & "$env:GITHUB_WORKSPACE/overlay/hz/apply-hz-festive.ps1"`;

