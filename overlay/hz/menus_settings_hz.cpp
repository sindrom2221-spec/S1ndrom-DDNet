/* HZ settings: grouped controls, training visuals, and private-server TAS. */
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
	static const char *apTabs[] = {"Aim", "Avoid", "TAS", "Misc", "Visuals", "Fly Helper", "Dummy"};
	CUIRect Row, Sidebar, Content, Tab, Label, Control;
	MainView.HSplitTop(34.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("HZ"), 20.0f, TEXTALIGN_ML);
	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.VSplitLeft(118.0f, &Sidebar, &Content);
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
		Content.HSplitTop(48.0f, &Row, &Content);
		Ui()->DoLabel(&Row, Localize(pText), 13.0f, TEXTALIGN_TL);
	};
	auto Section = [&](const char *pText) {
		Content.HSplitTop(30.0f, &Row, &Content);
		Ui()->DoLabel(&Row, Localize(pText), 15.0f, TEXTALIGN_ML);
	};
	auto Bind = [&](int Index, const char *pLabel, const char *pCommand) {
		RenderSettingsS1ndromBind(Content, Index, pLabel, pCommand);
	};
	switch(s_SelectedTab)
	{
	case 0:
		Section("Hook Aim");
		Check(&g_Config.m_ClHookAim, "Enable Hook Aim");
		Check(&g_Config.m_ClHookAimShowFov, "Show FOV");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("FOV angle"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimFov, &g_Config.m_ClHookAimFov, &Control, "",
			5, 180, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "°");
		Bind(0, "Hook Aim bind", "toggle cl_hook_aim");
		Bind(1, "FOV display bind", "toggle cl_hook_aim_show_fov");
		Note("The FOV is a visual overlay. Hook Aim still checks line of sight and only adjusts aim while hook is held.");
		break;
	case 1:
		Section("Avoid Freeze");
		Check(&g_Config.m_ClAvoidFreeze, "Avoid Freeze");
		Bind(3, "Avoid Freeze bind", "toggle cl_avoid_freeze");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Reaction window"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzAvoidLookahead, &g_Config.m_ClHzAvoidLookahead, &Control, "",
			1, 8, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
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
		Content.HSplitTop(32.0f, &Row, &Content);
		Ui()->DoScrollbarOption(&g_Config.m_ClS1ndromDummyHammerInterval, &g_Config.m_ClS1ndromDummyHammerInterval,
			&Row, Localize("Dummy hammer interval"), 1, 25, &CUi::ms_LinearScrollbarScale,
			CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
		Bind(5, "Dummy fast hammer bind", "+toggle cl_dummy_hammer 1 0");
		Note("The assigned key is manual; the game server still enforces its hammer hit cooldown.");
		break;
	}
}
