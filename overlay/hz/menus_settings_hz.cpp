/* HZ settings page: tabs for existing client options only. */
#include "menus.h"
#include <engine/graphics.h>
#include <engine/shared/config.h>
#include <game/client/gameclient.h>
#include <game/client/ui.h>
#include <game/localization.h>

void CMenus::RenderSettingsHZ(CUIRect MainView)
{
	static int s_SelectedTab = 0;
	static CButtonContainer s_aTabs[7];
	static const char *apTabs[] = {"Aimbot", "Avoid", "TAS", "Misc", "Visuals", "Fly Helper", "Dummy"};
	CUIRect Row, Sidebar, Content, Tab, Label, Control;
	MainView.HSplitTop(34.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("HZ"), 20.0f, TEXTALIGN_ML);
	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.VSplitLeft(112.0f, &Sidebar, &Content);
	Content.HSplitTop(10.0f, nullptr, &Content);
	for(int i = 0; i < 7; ++i)
	{
		Sidebar.HSplitTop(34.0f, &Tab, &Sidebar);
		if(DoButton_MenuTab(&s_aTabs[i], Localize(apTabs[i]), s_SelectedTab == i, &Tab, IGraphics::CORNER_ALL))
			s_SelectedTab = i;
		Sidebar.HSplitTop(4.0f, nullptr, &Sidebar);
	}
	auto Check = [&](int *pValue, const char *pLabel) {
		Content.HSplitTop(28.0f, &Row, &Content);
		if(DoButton_CheckBox(pValue, Localize(pLabel), *pValue, &Row))
			*pValue ^= 1;
	};
	auto Note = [&](const char *pText) {
		Content.HSplitTop(52.0f, &Row, &Content);
		Ui()->DoLabel(&Row, Localize(pText), 13.0f, TEXTALIGN_TL);
	};
	switch(s_SelectedTab)
	{
	case 0:
		Check(&g_Config.m_ClHookAim, "Hook Aim");
		Check(&g_Config.m_ClHookAimShowFov, "Show Hook Aim FOV");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("FOV angle"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(
			&g_Config.m_ClHookAimFov, &g_Config.m_ClHookAimFov, &Control, "",
			5, 180, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "°");
		RenderSettingsS1ndromBind(Content, 0, "Hook Aim key", "toggle cl_hook_aim");
		RenderSettingsS1ndromBind(Content, 1, "Show FOV key", "toggle cl_hook_aim_show_fov");
		Note("Hook Aim adjusts direction only while the hook key is held.");
		break;
	case 1:
		Check(&g_Config.m_ClAvoidFreeze, "Avoid Freeze");
		RenderSettingsS1ndromBind(Content, 3, "Avoid Freeze key", "toggle cl_avoid_freeze");
		break;
	case 2: Note("TAS controls are not present in this build."); break;
	case 3:
		Check(&g_Config.m_ClAutoAled, "Auto Aled");
		RenderSettingsS1ndromBind(Content, 4, "Auto Aled key", "toggle cl_auto_aled");
		Content.HSplitTop(8.0f, nullptr, &Content);
		Check(&g_Config.m_ClPixelWalk, "PixelWalk");
		RenderSettingsS1ndromBind(Content, 2, "PixelWalk key", "toggle cl_pixel_walk");
		Note("Null Movement, Balancebot and Auto Pseudofly are not implemented.");
		break;
	case 4:
		Check(&g_Config.m_ClS1ndromVisualOutline, "Neon player outlines");
		Check(&g_Config.m_ClS1ndromVisualHalo, "Pulsing halo");
		Check(&g_Config.m_ClS1ndromVisualTracers, "Tracer lines");
		Check(&g_Config.m_ClS1ndromVisualFreezeTiles, "Freeze tile outlines");
		Check(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Deep freeze tile outlines");
		Check(&g_Config.m_ClS1ndromVisualTeleportTiles, "Teleport tile outlines");
		break;
	case 5: Note("Fly Helper controls are not present in this build."); break;
	case 6:
		Content.HSplitTop(32.0f, &Row, &Content);
		Ui()->DoScrollbarOption(
			&g_Config.m_ClS1ndromDummyHammerInterval, &g_Config.m_ClS1ndromDummyHammerInterval,
			&Row, Localize("Dummy hammer interval"), 1, 25, &CUi::ms_LinearScrollbarScale,
			CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
		RenderSettingsS1ndromBind(Content, 5, "Dummy fast hammer key", "+toggle cl_dummy_hammer 1 0");
		Note("A separate Dummy Aled feature is not implemented.");
		Note("The manual hammer bind is shared with S1ndrom settings.");
		break;
	}
}
