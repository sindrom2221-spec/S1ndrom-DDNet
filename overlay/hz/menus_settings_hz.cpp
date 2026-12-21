/* HZ settings: grouped controls, training visuals, and private-server TAS. */
#include "menus.h"

#include <base/color.h>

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
	CUIRect Row, Sidebar, Content, Tab, Label, Control, Divider;
	MainView.HSplitTop(34.0f, &Row, &MainView);
	Ui()->DoLabel(&Row, Localize("HZ  |  Training and visual tools"), 20.0f, TEXTALIGN_ML);
	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.VSplitLeft(118.0f, &Sidebar, &Content);
	Content.HSplitTop(10.0f, nullptr, &Content);
	Content.Draw(ColorRGBA(0.10f, 0.13f, 0.16f, 0.82f), IGraphics::CORNER_ALL, 8.0f);
	Content.Margin(12.0f, &Content);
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
		Row.Draw(ColorRGBA(0.15f, 0.20f, 0.22f, 0.85f), IGraphics::CORNER_ALL, 5.0f);
		Row.Margin(8.0f, &Row);
		Ui()->DoLabel(&Row, Localize(pText), 12.0f, TEXTALIGN_ML);
		Content.HSplitTop(5.0f, nullptr, &Content);
	};
	auto Section = [&](const char *pText) {
		Content.HSplitTop(32.0f, &Row, &Content);
		Ui()->DoLabel(&Row, Localize(pText), 15.0f, TEXTALIGN_ML);
		Row.HSplitBottom(1.0f, nullptr, &Divider);
		Divider.Draw(ColorRGBA(0.10f, 0.75f, 0.80f, 0.65f), IGraphics::CORNER_NONE, 0.0f);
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
		Note("Bright FOV sector is drawn over the map after foreground layers. Hook Aim checks line of sight and only adjusts aim while hook is held.");
		break;
	case 1:
		Section("Avoid Freeze");
		Check(&g_Config.m_ClAvoidFreeze, "Avoid Freeze");
		Bind(3, "Avoid Freeze bind", "toggle cl_avoid_freeze");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Reaction window"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzAvoidLookahead, &g_Config.m_ClHzAvoidLookahead, &Control, "",
			1, 12, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
		Note("Use Avoid only where server rules allow movement assistance. Local physics cannot predict teleports or server corrections.");
		break;
	case 2:
		Section("TAS — test mode");
		Check(&g_Config.m_ClHzTestMode, "Enable private test mode");
		Bind(8, "Test mode bind", "toggle cl_hz_test_mode");
		Note(g_Config.m_ClHzTestMode ? "TEST MODE ACTIVE: use only on a server where the administrator has authorized it." : "Test mode is off. TAS input playback requires explicit activation on an authorized test server.");
		Section("TAS controls");
		Bind(9, "Start recording", "hz_tas_record");
		Bind(10, "Play recording", "hz_tas_play");
		Bind(11, "Stop TAS", "hz_tas_stop");
		Bind(18, "Pause / resume", "hz_tas_pause");
		Bind(19, "Single frame step", "hz_tas_step");
		Note("Records up to 60 seconds in memory. Pause stops playback input; one step sends the next recorded frame.");
		break;
	case 3:
		Section("Movement assists");
		Check(&g_Config.m_ClAutoAled, "Auto Aled");
		Bind(4, "Auto Aled bind", "toggle cl_auto_aled");
		Check(&g_Config.m_ClPixelWalk, "PixelWalk");
		Bind(2, "PixelWalk bind", "toggle cl_pixel_walk");
		Note("Auto Aled sends hammer input. Use it only where the server rules allow automated assists.");
		Section("Null Movement");
		Note("DDNet already cancels left and right when both are held; no extra movement input is needed.");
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
		Section("Movement trajectory");
		Check(&g_Config.m_ClHzTrajectory, "Show run and jump path");
		Bind(6, "Movement path bind", "toggle cl_hz_trajectory");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Movement preview length"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzTrajectoryTicks, &g_Config.m_ClHzTrajectoryTicks, &Control, "",
			16, 150, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("ticks"));
		Check(&g_Config.m_ClHzGrenadeTrajectory, "Show grenade path");
		Bind(7, "Grenade path bind", "toggle cl_hz_grenade_trajectory");
		Note("Run, jump and grenade paths are shown by default. Uses local DDNet physics and map collision; it never presses movement keys.");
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
