/* Local DDNet Aim practice settings UI. */
#include "menus.h"

#include <base/color.h>

#include <engine/graphics.h>
#include <engine/shared/config.h>
#include <engine/textrender.h>

#include <game/client/ui.h>
#include <game/localization.h>

namespace
{
const ColorRGBA s_PanelColor(0.055f, 0.060f, 0.085f, 0.98f);
const ColorRGBA s_PanelInnerColor(0.075f, 0.080f, 0.115f, 1.0f);
const ColorRGBA s_AccentColor(0.48f, 0.22f, 0.95f, 1.0f);
const ColorRGBA s_AccentHoverColor(0.58f, 0.34f, 1.0f, 1.0f);
const ColorRGBA s_TextColor(0.94f, 0.94f, 0.98f, 1.0f);
const ColorRGBA s_MutedTextColor(0.61f, 0.63f, 0.71f, 1.0f);
const ColorRGBA s_TrackColor(0.18f, 0.19f, 0.25f, 1.0f);
} // namespace

void CMenus::RenderSettingsAim(CUIRect MainView)
{
	static int s_CurrentTab = 0;
	static CButtonContainer s_aSubTabs[4];
	static CButtonContainer s_PriorityNearest;
	static CButtonContainer s_PriorityCursor;
	static CButtonContainer s_ResetButton;

	MainView.Draw(s_PanelColor, IGraphics::CORNER_ALL, 12.0f);
	MainView.Margin(14.0f, &MainView);

	CUIRect Header, Body;
	MainView.HSplitTop(44.0f, &Header, &Body);
	CUIRect HeaderTitle, HeaderVersion;
	Header.VSplitLeft(210.0f, &HeaderTitle, &HeaderVersion);
	Ui()->DoLabel(&HeaderTitle, "DDNet Aim", 25.0f, TEXTALIGN_ML);
	Ui()->DoLabel(&HeaderVersion, "v0.1  |  LOCAL PRACTICE", 10.0f, TEXTALIGN_ML);
	Body.HSplitTop(8.0f, nullptr, &Body);

	CUIRect Sidebar, Content;
	Body.VSplitLeft(142.0f, &Sidebar, &Content);
	CUIRect SidebarGap;
	Content.VSplitLeft(10.0f, &SidebarGap, &Content);
	Content.Draw(s_PanelInnerColor, IGraphics::CORNER_ALL, 8.0f);
	Content.Margin(16.0f, &Content);

	const char *apTabs[] = {"AIM", "VISUALS", "MISC", "INFO"};
	for(int i = 0; i < 4; ++i)
	{
		CUIRect Tab;
		Sidebar.HSplitTop(35.0f, &Tab, &Sidebar);
		if(i > 0)
			Sidebar.HSplitTop(5.0f, nullptr, &Sidebar);

		const bool Active = s_CurrentTab == i;
		Tab.Draw(Active ? s_AccentColor : ColorRGBA(0.10f, 0.11f, 0.16f, 0.85f), IGraphics::CORNER_ALL, 6.0f);
		if(Ui()->DoButtonLogic(&s_aSubTabs[i], Active, &Tab, BUTTONFLAG_LEFT))
			s_CurrentTab = i;
		Ui()->DoLabel(&Tab, apTabs[i], 13.0f, TEXTALIGN_MC);
	}

	CUIRect Brand;
	Sidebar.HSplitBottom(72.0f, nullptr, &Brand);
	Ui()->DoLabel(&Brand, "DDNet Aim", 14.0f, TEXTALIGN_MC);

	auto DrawSectionTitle = [&](const char *pTitle, const char *pDescription) {
		CUIRect Title, Description;
		Content.HSplitTop(27.0f, &Title, &Content);
		Ui()->DoLabel(&Title, pTitle, 18.0f, TEXTALIGN_ML);
		Content.HSplitTop(20.0f, &Description, &Content);
		TextRender()->TextColor(s_MutedTextColor);
		Ui()->DoLabel(&Description, pDescription, 10.0f, TEXTALIGN_ML);
		TextRender()->TextColor(s_TextColor);
		Content.HSplitTop(10.0f, nullptr, &Content);
	};

	auto DrawSwitch = [&](const void *pId, const char *pLabel, const char *pDescription, int *pValue) {
		CUIRect Row, Label, Description, Switch, Inner, Knob, Dummy;
		Content.HSplitTop(38.0f, &Row, &Content);
		Content.HSplitTop(4.0f, nullptr, &Content);
		Row.VSplitRight(48.0f, &Label, &Switch);
		Label.HSplitTop(20.0f, &Label, &Description);
		Ui()->DoLabel(&Label, pLabel, 13.0f, TEXTALIGN_ML);
		TextRender()->TextColor(s_MutedTextColor);
		Ui()->DoLabel(&Description, pDescription, 9.0f, TEXTALIGN_ML);
		TextRender()->TextColor(s_TextColor);

		if(Ui()->DoButtonLogic(pId, *pValue, &Switch, BUTTONFLAG_LEFT))
			*pValue = !*pValue;

		Switch.Draw(*pValue ? s_AccentColor : s_TrackColor, IGraphics::CORNER_ALL, 10.0f);
		Switch.Margin(3.0f, &Inner);
		if(*pValue)
			Inner.VSplitRight(Inner.h, &Dummy, &Knob);
		else
			Inner.VSplitLeft(Inner.h, &Knob, &Dummy);
		Knob.Draw(ColorRGBA(0.96f, 0.96f, 1.0f, 1.0f), IGraphics::CORNER_ALL, 8.0f);
	};

	if(s_CurrentTab == 0)
	{
		DrawSectionTitle("AIM TRAINING", "Practice assistance settings. These values are saved in your client config.");
		DrawSwitch(&g_Config.m_ClAimPracticeEnabled, "Enable training guide", "Show local practice guidance", &g_Config.m_ClAimPracticeEnabled);
		DrawSwitch(&g_Config.m_ClAimPracticeBots, "Practice bots only", "Keep training target selection restricted to bots", &g_Config.m_ClAimPracticeBots);

		CUIRect SliderRow;
		Content.HSplitTop(33.0f, &SliderRow, &Content);
		Ui()->DoScrollbarOption(&g_Config.m_ClAimPracticeSmooth, &g_Config.m_ClAimPracticeSmooth, &SliderRow, Localize("Smoothness"), 0, 100, &CUi::ms_LinearScrollbarScale, 0u, "%");
		Content.HSplitTop(3.0f, nullptr, &Content);
		Content.HSplitTop(33.0f, &SliderRow, &Content);
		Ui()->DoScrollbarOption(&g_Config.m_ClAimPracticeFov, &g_Config.m_ClAimPracticeFov, &SliderRow, Localize("FOV radius"), 30, 500);

		CUIRect PriorityLabel, PriorityRow, LeftButton, RightButton;
		Content.HSplitTop(24.0f, &PriorityLabel, &Content);
		Ui()->DoLabel(&PriorityLabel, "Target priority", 13.0f, TEXTALIGN_ML);
		Content.HSplitTop(31.0f, &PriorityRow, &Content);
		PriorityRow.VSplitMid(&LeftButton, &RightButton, 6.0f);
		if(DoButton_Menu(&s_PriorityNearest, "Nearest", g_Config.m_ClAimPracticeTargetPriority == 0, &LeftButton, BUTTONFLAG_LEFT, nullptr, IGraphics::CORNER_ALL, 6.0f, 0.0f, g_Config.m_ClAimPracticeTargetPriority == 0 ? s_AccentColor : s_TrackColor))
			g_Config.m_ClAimPracticeTargetPriority = 0;
		if(DoButton_Menu(&s_PriorityCursor, "Nearest to cursor", g_Config.m_ClAimPracticeTargetPriority == 1, &RightButton, BUTTONFLAG_LEFT, nullptr, IGraphics::CORNER_ALL, 6.0f, 0.0f, g_Config.m_ClAimPracticeTargetPriority == 1 ? s_AccentColor : s_TrackColor))
			g_Config.m_ClAimPracticeTargetPriority = 1;
		Content.HSplitTop(8.0f, nullptr, &Content);
		DrawSwitch(&g_Config.m_ClAimPracticeTargetLock, "Target lock marker", "Visual lock indicator for practice targets", &g_Config.m_ClAimPracticeTargetLock);
	}
	else if(s_CurrentTab == 1)
	{
		DrawSectionTitle("VISUALS", "Choose which practice indicators are displayed.");
		DrawSwitch(&g_Config.m_ClAimPracticeShowFov, "FOV circle", "Draw the configured search radius", &g_Config.m_ClAimPracticeShowFov);
		DrawSwitch(&g_Config.m_ClAimPracticeShowTarget, "Target marker", "Show a marker on the selected practice target", &g_Config.m_ClAimPracticeShowTarget);
		DrawSwitch(&g_Config.m_ClAimPracticeCrosshair, "Enhanced crosshair", "Use the training crosshair style", &g_Config.m_ClAimPracticeCrosshair);
	}
	else if(s_CurrentTab == 2)
	{
		DrawSectionTitle("MISC", "Local client preferences.");
		CUIRect ResetRow;
		Content.HSplitTop(34.0f, &ResetRow, &Content);
		if(DoButton_Menu(&s_ResetButton, "Reset settings", 0, &ResetRow, BUTTONFLAG_LEFT, nullptr, IGraphics::CORNER_ALL, 6.0f, 0.0f, s_TrackColor))
		{
			g_Config.m_ClAimPracticeEnabled = 0;
			g_Config.m_ClAimPracticeBots = 1;
			g_Config.m_ClAimPracticeSmooth = 70;
			g_Config.m_ClAimPracticeFov = 200;
			g_Config.m_ClAimPracticeTargetPriority = 0;
			g_Config.m_ClAimPracticeTargetLock = 0;
			g_Config.m_ClAimPracticeShowFov = 1;
			g_Config.m_ClAimPracticeShowTarget = 1;
			g_Config.m_ClAimPracticeCrosshair = 1;
		}
	}
	else
	{
		DrawSectionTitle("INFORMATION", "DDNet Aim is an experimental local practice interface.");
		CUIRect Info;
		Content.HSplitTop(54.0f, &Info, &Content);
		Ui()->DoLabel(&Info, "This first stage adds the menu and saved settings only. It does not move your aim or automate input.", 12.0f, TEXTALIGN_TL);
		Content.HSplitTop(12.0f, nullptr, &Content);
		Content.HSplitTop(54.0f, &Info, &Content);
		TextRender()->TextColor(s_AccentHoverColor);
		Ui()->DoLabel(&Info, "Any future target guidance will be limited to a local practice server and practice bots.", 12.0f, TEXTALIGN_TL);
		TextRender()->TextColor(s_TextColor);
	}
}
