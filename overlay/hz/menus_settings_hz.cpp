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
	static const char *apTabs[] = {"Прицел", "Фриз", "TAS", "Движение", "Эффекты", "Траектории", "Дамми"};
	static const char *apTabNumbers[] = {"01", "02", "03", "04", "05", "06", "07"};
	static const char *apTabHints[] = {"Крюк и сектор FOV", "Прогноз фриза", "Запись и повтор", "Управление движением", "Эффекты игроков", "Прыжки и оружие", "Настройки дамми"};
	static const ColorRGBA s_aGarlandLights[] = {
		ColorRGBA(0.88f, 0.28f, 0.30f, 0.92f),
		ColorRGBA(0.96f, 0.72f, 0.34f, 0.92f),
		ColorRGBA(0.95f, 0.90f, 0.72f, 0.92f),
		ColorRGBA(0.30f, 0.70f, 0.48f, 0.92f)};
	static const ColorRGBA s_aTabAccent[] = {
		ColorRGBA(0.92f, 0.22f, 0.27f, 1.0f),
		ColorRGBA(0.18f, 0.72f, 0.48f, 1.0f),
		ColorRGBA(0.98f, 0.70f, 0.24f, 1.0f),
		ColorRGBA(0.18f, 0.72f, 0.48f, 1.0f),
		ColorRGBA(0.92f, 0.22f, 0.27f, 1.0f),
		ColorRGBA(0.30f, 0.68f, 0.95f, 1.0f),
		ColorRGBA(0.98f, 0.70f, 0.24f, 1.0f)};
	const ColorRGBA Accent = s_aTabAccent[s_SelectedTab];
	CUIRect Row, Header, HeaderBrand, HeaderText, HeaderTitle, HeaderHint, HeaderStatus, HeaderLeft, GarlandSlots, HeaderRight, GarlandWireBase, Wire, BulbSlot, Bulb, BulbTop;
	CUIRect Sidebar, NavHeader, Content, PanelHeader, PanelAccent, PanelText, PanelTitle, PanelHint, PanelStatus;
	CUIRect Tab, Rail, NumberBadge, TabText, Label, Control, Divider;
	MainView.HSplitTop(52.0f, &Header, &MainView);
	Header.Draw(ColorRGBA(0.045f, 0.080f, 0.068f, 0.98f), IGraphics::CORNER_ALL, 8.0f);
	Header.HSplitTop(6.0f, &BulbTop, nullptr);
	BulbTop.HSplitBottom(1.0f, &GarlandWireBase, &Wire);
	GarlandWireBase.Margin(18.0f, &Wire);
	Wire.Draw(ColorRGBA(0.22f, 0.48f, 0.34f, 0.85f), IGraphics::CORNER_ALL, 0.5f);
	Header.VSplitLeft(18.0f, &HeaderLeft, &GarlandSlots);
	GarlandSlots.VSplitRight(18.0f, &GarlandSlots, &HeaderRight);
	for(int i = 0; i < 14; ++i)
	{
		GarlandSlots.VSplitLeft(GarlandSlots.w / (14 - i), &BulbSlot, &GarlandSlots);
		BulbSlot.VSplitLeft((BulbSlot.w - 5.0f) * 0.5f, nullptr, &Bulb);
		Bulb.VSplitLeft(5.0f, &Bulb, nullptr);
		Bulb.HSplitTop(3.0f, nullptr, &BulbTop);
		BulbTop.HSplitTop(5.0f, &Bulb, nullptr);
		Bulb.Draw(s_aGarlandLights[i % 4], IGraphics::CORNER_ALL, 2.5f);
	}
	Header.Margin(10.0f, &HeaderText);
	HeaderText.VSplitLeft(38.0f, &HeaderBrand, &HeaderText);
	HeaderBrand.Draw(ColorRGBA(Accent.r, Accent.g, Accent.b, 0.16f), IGraphics::CORNER_ALL, 6.0f);
	Ui()->DoLabel(&HeaderBrand, "HZ", 16.0f, TEXTALIGN_MC);
	HeaderText.VSplitRight(76.0f, &HeaderText, &HeaderStatus);
	HeaderStatus.Draw(ColorRGBA(Accent.r, Accent.g, Accent.b, 0.12f), IGraphics::CORNER_ALL, 6.0f);
	Ui()->DoLabel(&HeaderStatus, Localize("7 РАЗДЕЛОВ"), 9.5f, TEXTALIGN_MC);
	HeaderText.Margin(10.0f, &HeaderText);
	HeaderText.HSplitTop(19.0f, &HeaderTitle, &HeaderHint);
	Ui()->DoLabel(&HeaderTitle, Localize("HZ — ЗИМНИЙ РЕЖИМ"), 15.0f, TEXTALIGN_ML);
	Ui()->DoLabel(&HeaderHint, Localize("Движение, визуальные настройки и тренировка"), 10.0f, TEXTALIGN_ML);
	MainView.HSplitTop(8.0f, nullptr, &MainView);
	MainView.VSplitLeft(178.0f, &Sidebar, &Content);
	Sidebar.Draw(ColorRGBA(0.045f, 0.080f, 0.068f, 0.96f), IGraphics::CORNER_ALL, 8.0f);
	Sidebar.Margin(8.0f, &Sidebar);
	Sidebar.HSplitTop(22.0f, &NavHeader, &Sidebar);
	Ui()->DoLabel(&NavHeader, Localize("РАЗДЕЛЫ"), 10.0f, TEXTALIGN_ML);
	for(int i = 0; i < 7; ++i)
	{
		Sidebar.HSplitTop(42.0f, &Tab, &Sidebar);
		const bool Active = s_SelectedTab == i;
		const bool Clicked = Ui()->DoButtonLogic(&s_aTabs[i], Active, &Tab, BUTTONFLAG_LEFT);
		const bool Hovered = Ui()->HotItem() == &s_aTabs[i];
		if(Active)
			Tab.Draw(ColorRGBA(0.12f, 0.19f, 0.15f, 1.0f), IGraphics::CORNER_ALL, 6.0f);
		else if(Hovered)
			Tab.Draw(ColorRGBA(0.085f, 0.14f, 0.11f, 1.0f), IGraphics::CORNER_ALL, 6.0f);
		else
			Tab.Draw(ColorRGBA(0.065f, 0.105f, 0.088f, 0.92f), IGraphics::CORNER_ALL, 6.0f);
		Tab.VSplitLeft(3.0f, &Rail, &TabText);
		Rail.Draw(Active ? Accent : ColorRGBA(0.20f, 0.31f, 0.25f, 0.72f), IGraphics::CORNER_ALL, 1.5f);
		TabText.Margin(6.0f, &TabText);
		TabText.VSplitLeft(26.0f, &NumberBadge, &TabText);
		NumberBadge.Draw(Active ? ColorRGBA(Accent.r, Accent.g, Accent.b, 0.22f) : ColorRGBA(0.10f, 0.15f, 0.12f, 1.0f), IGraphics::CORNER_ALL, 4.0f);
		Ui()->DoLabel(&NumberBadge, apTabNumbers[i], 10.0f, TEXTALIGN_MC);
		TabText.Margin(8.0f, &TabText);
		Ui()->DoLabel(&TabText, Localize(apTabs[i]), 12.5f, TEXTALIGN_ML);
		if(Clicked)
			s_SelectedTab = i;
		Sidebar.HSplitTop(5.0f, nullptr, &Sidebar);
	}
	Content.Draw(ColorRGBA(0.060f, 0.088f, 0.076f, 0.97f), IGraphics::CORNER_ALL, 8.0f);
	Content.Margin(12.0f, &Content);
	Content.HSplitTop(52.0f, &PanelHeader, &Content);
	PanelHeader.Draw(ColorRGBA(0.082f, 0.12f, 0.096f, 0.98f), IGraphics::CORNER_ALL, 6.0f);
	PanelHeader.VSplitLeft(4.0f, &PanelAccent, &PanelText);
	PanelAccent.Draw(Accent, IGraphics::CORNER_ALL, 2.0f);
	PanelText.Margin(9.0f, &PanelText);
	PanelText.VSplitRight(70.0f, &PanelText, &PanelStatus);
	PanelStatus.Draw(ColorRGBA(Accent.r, Accent.g, Accent.b, 0.14f), IGraphics::CORNER_ALL, 5.0f);
	Ui()->DoLabel(&PanelStatus, Localize("ОТКРЫТО"), 9.0f, TEXTALIGN_MC);
	PanelText.HSplitTop(21.0f, &PanelTitle, &PanelHint);
	Ui()->DoLabel(&PanelTitle, Localize(apTabs[s_SelectedTab]), 15.0f, TEXTALIGN_ML);
	Ui()->DoLabel(&PanelHint, Localize(apTabHints[s_SelectedTab]), 10.0f, TEXTALIGN_ML);
	Content.HSplitTop(8.0f, nullptr, &Content);
	auto Check = [&](int *pValue, const char *pLabel) {
		Content.HSplitTop(28.0f, &Row, &Content);
		if(DoButton_CheckBox(pValue, Localize(pLabel), *pValue, &Row))
			*pValue ^= 1;
	};
	auto Note = [&](const char *pText) {
		Content.HSplitTop(48.0f, &Row, &Content);
		Row.Draw(ColorRGBA(0.10f, 0.13f, 0.16f, 0.95f), IGraphics::CORNER_ALL, 5.0f);
		Row.VSplitLeft(3.0f, &Rail, &Row);
		Rail.Draw(Accent, IGraphics::CORNER_ALL, 1.5f);
		Row.Margin(9.0f, &Row);
		Ui()->DoLabel(&Row, Localize(pText), 11.5f, TEXTALIGN_ML);
		Content.HSplitTop(5.0f, nullptr, &Content);
	};
	auto Section = [&](const char *pText) {
		Content.HSplitTop(32.0f, &Row, &Content);
		Ui()->DoLabel(&Row, Localize(pText), 16.0f, TEXTALIGN_ML);
		Row.HSplitBottom(1.0f, nullptr, &Divider);
		Divider.Draw(ColorRGBA(Accent.r, Accent.g, Accent.b, 0.48f), IGraphics::CORNER_NONE, 0.0f);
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
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Тема FOV (0–3)"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimFovTheme, &g_Config.m_ClHookAimFovTheme, &Control, "", 0, 3, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "");
		Note("Цвета FOV: 0 — голубой, 1 — новогодний, 2 — янтарный, 3 — фиолетовый.");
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
		Section("TAS — режим тестирования");
		Check(&g_Config.m_ClHzTestMode, "Включить режим тестирования");
		Bind(8, "Клавиша режима тестирования", "toggle cl_hz_test_mode");
		Note(g_Config.m_ClHzTestMode ? "РЕЖИМ ТЕСТИРОВАНИЯ ВКЛЮЧЁН: используйте только на сервере, где администратор разрешил это." : "Режим тестирования выключен. Для воспроизведения TAS его нужно включить вручную на разрешённом сервере.");
		Section("Управление TAS");
		Bind(9, "Начать запись", "hz_tas_record");
		Bind(10, "Воспроизвести запись", "hz_tas_play");
		Bind(11, "Остановить TAS", "hz_tas_stop");
		Bind(18, "Пауза / продолжить", "hz_tas_pause");
		Bind(19, "Шаг на один кадр", "hz_tas_step");
		Note("Запись хранится в памяти до 60 секунд. Пауза останавливает отправку ввода, шаг отправляет следующий кадр.");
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
		Check(&g_Config.m_ClHzShotgunLaser, "Показывать рикошеты лазера дробовика (DDNet)");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Толщина траекторий"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzTrajectoryWidth, &g_Config.m_ClHzTrajectoryWidth, &Control, "", 1, 8, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("пикс."));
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
