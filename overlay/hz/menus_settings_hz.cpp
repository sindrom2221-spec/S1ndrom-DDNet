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
	static CButtonContainer s_aTabs[8];
	static const char *apTabs[] = {"Прицел", "Защита от фриза", "TAS", "Движение", "Внешний вид", "Траектории", "Дамми", "ПВП-тренировка"};
	static const char *apTabNumbers[] = {"01", "02", "03", "04", "05", "06", "07", "08"};
	static const char *apTabHints[] = {"Крюк и сектор обзора", "Прогноз опасных клеток", "Запись и повтор ввода", "Движение и позиционирование", "Эффекты игроков и карты", "Прыжки и оружие", "Настройки второго персонажа", "Подсказки для ручной тренировки"};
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
		ColorRGBA(0.98f, 0.70f, 0.24f, 1.0f),
		ColorRGBA(0.95f, 0.90f, 0.72f, 1.0f)};
	const ColorRGBA Accent = s_aTabAccent[s_SelectedTab];
	CUIRect Row, Header, HeaderBrand, HeaderText, HeaderTitle, HeaderHint, HeaderStatus, HeaderLeft, GarlandSlots, HeaderRight, BulbSlot, Bulb;
	CUIRect Sidebar, NavHeader, Content, PanelHeader, PanelAccent, PanelText, PanelTitle, PanelHint, PanelStatus;
	CUIRect Tab, Rail, NumberBadge, TabText, Label, Control, Divider;
	MainView.HSplitTop(52.0f, &Header, &MainView);
	Header.Draw(ColorRGBA(0.045f, 0.080f, 0.068f, 0.98f), IGraphics::CORNER_ALL, 8.0f);
	Header.VSplitLeft(18.0f, &HeaderLeft, &GarlandSlots);
	GarlandSlots.VSplitRight(18.0f, &GarlandSlots, &HeaderRight);
	for(int i = 0; i < 14; ++i)
	{
		GarlandSlots.VSplitLeft(GarlandSlots.w / (14 - i), &BulbSlot, &GarlandSlots);
		const int SagStep = i < 7 ? i : 13 - i;
		const float Sag = (float)SagStep * 0.3f;
		CUIRect GarlandTop, GarlandSegment, BulbColumn, BulbHang, BulbSocket;
		BulbSlot.HSplitTop(3.0f + Sag, &GarlandTop, nullptr);
		GarlandTop.HSplitBottom(1.0f, nullptr, &GarlandSegment);
		GarlandSegment.Draw(ColorRGBA(0.22f, 0.48f, 0.34f, 0.88f), IGraphics::CORNER_NONE, 0.0f);
		BulbSlot.VSplitLeft((BulbSlot.w - 4.0f) * 0.5f, nullptr, &BulbColumn);
		BulbColumn.VSplitLeft(4.0f, &BulbColumn, nullptr);
		BulbColumn.HSplitTop(3.0f + Sag, nullptr, &BulbHang);
		BulbHang.HSplitTop(1.0f, &BulbSocket, &BulbHang);
		BulbSocket.Draw(ColorRGBA(0.52f, 0.42f, 0.23f, 0.85f), IGraphics::CORNER_NONE, 0.0f);
		BulbHang.HSplitTop(3.0f, &Bulb, nullptr);
		Bulb.Draw(s_aGarlandLights[i % 4], IGraphics::CORNER_ALL, 1.5f);
	}
	Header.Margin(10.0f, &HeaderText);
	HeaderText.VSplitLeft(38.0f, &HeaderBrand, &HeaderText);
	HeaderBrand.Draw(ColorRGBA(Accent.r, Accent.g, Accent.b, 0.16f), IGraphics::CORNER_ALL, 6.0f);
	Ui()->DoLabel(&HeaderBrand, "HZ", 16.0f, TEXTALIGN_MC);
	HeaderText.VSplitRight(76.0f, &HeaderText, &HeaderStatus);
	HeaderStatus.Draw(ColorRGBA(Accent.r, Accent.g, Accent.b, 0.12f), IGraphics::CORNER_ALL, 6.0f);
	Ui()->DoLabel(&HeaderStatus, Localize("8 РАЗДЕЛОВ"), 9.5f, TEXTALIGN_MC);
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
	for(int i = 0; i < 8; ++i)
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
		Section("Наведение крюка");
		Check(&g_Config.m_ClHookAim, "Включить наведение крюка");
		Check(&g_Config.m_ClHookAimShowFov, "Показывать сектор обзора");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Угол сектора"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimFov, &g_Config.m_ClHookAimFov, &Control, "",
			5, 180, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "°");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Тема FOV (0–3)"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHookAimFovTheme, &g_Config.m_ClHookAimFovTheme, &Control, "", 0, 3, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, "");
		Note("Цвета FOV: 0 — голубой, 1 — новогодний, 2 — янтарный, 3 — фиолетовый.");
		Bind(0, "Клавиша наведения крюка", "toggle cl_hook_aim");
		Bind(1, "Клавиша сектора обзора", "toggle cl_hook_aim_show_fov");
		Note("Яркий сектор рисуется поверх карты. Наведение проверяет препятствия и действует только при удержании кнопки крюка.");
		break;
	case 1:
		Section("Защита от фриза");
		Check(&g_Config.m_ClAvoidFreeze, "Включить защиту от фриза");
		Bind(3, "Клавиша защиты от фриза", "toggle cl_avoid_freeze");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Запас реакции"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzAvoidLookahead, &g_Config.m_ClHzAvoidLookahead, &Control, "",
			1, 20, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("тиков"));
		Note("Прогноз сравнивает движение, остановку и разворот до 20 тиков вперёд. Телепорты и коррекции сервера могут изменить результат.");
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
		Section("Помощники движения");
		Check(&g_Config.m_ClAutoAled, "Автоудар молотом");
		Bind(4, "Клавиша автоудара", "toggle cl_auto_aled");
		Check(&g_Config.m_ClPixelWalk, "Точное движение по пикселям");
		Bind(2, "Клавиша точного движения", "toggle cl_pixel_walk");
		Note("Автоудар отправляет команду молота; применяйте его только там, где правила сервера это разрешают.");
		Section("Встречные нажатия");
		Note("DDNet сам отменяет движение, если одновременно удерживаются клавиши влево и вправо.");
		break;
	case 4:
		Section("Внешний вид");
		Check(&g_Config.m_ClS1ndromVisualOutline, "Контуры игроков");
		Bind(12, "Клавиша контуров", "toggle cl_s1ndrom_visual_outline");
		Check(&g_Config.m_ClS1ndromVisualHalo, "Пульсирующее свечение");
		Bind(13, "Клавиша свечения", "toggle cl_s1ndrom_visual_halo");
		Check(&g_Config.m_ClS1ndromVisualTracers, "Следы игроков");
		Bind(14, "Клавиша следов", "toggle cl_s1ndrom_visual_tracers");
		Check(&g_Config.m_ClS1ndromVisualFreezeTiles, "Подсветка фриза");
		Bind(15, "Клавиша подсветки фриза", "toggle cl_s1ndrom_visual_freeze_tiles");
		Check(&g_Config.m_ClS1ndromVisualDeepFreezeTiles, "Подсветка глубокого фриза");
		Bind(16, "Клавиша глубокого фриза", "toggle cl_s1ndrom_visual_deep_freeze_tiles");
		Check(&g_Config.m_ClS1ndromVisualTeleportTiles, "Подсветка телепортов");
		Bind(17, "Клавиша подсветки телепортов", "toggle cl_s1ndrom_visual_teleport_tiles");
		break;
	case 5:
		Section("Траектория движения");
		Check(&g_Config.m_ClHzTrajectory, "Показывать путь бега и прыжка");
		Bind(6, "Клавиша траектории движения", "toggle cl_hz_trajectory");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Длина прогноза движения"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzTrajectoryTicks, &g_Config.m_ClHzTrajectoryTicks, &Control, "",
			16, 150, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("тиков"));
		Check(&g_Config.m_ClHzGrenadeTrajectory, "Показывать путь гранаты");
		Bind(7, "Клавиша траектории гранаты", "toggle cl_hz_grenade_trajectory");
		Check(&g_Config.m_ClHzShotgunLaser, "Показывать рикошеты лазера дробовика (DDNet)");
		Content.HSplitTop(30.0f, &Row, &Content);
		Row.VSplitLeft(190.0f, &Label, &Control);
		Ui()->DoLabel(&Label, Localize("Толщина траекторий"), 13.0f, TEXTALIGN_ML);
		Ui()->DoScrollbarOption(&g_Config.m_ClHzTrajectoryWidth, &g_Config.m_ClHzTrajectoryWidth, &Control, "", 1, 8, &CUi::ms_LinearScrollbarScale, CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("пикс."));
		Note("Линии используют локальную физику и коллизии карты, не меняют ввод и не гарантируют результат на сервере.");
		break;
	case 6:
		Section("Дамми");
		Content.HSplitTop(32.0f, &Row, &Content);
		Ui()->DoScrollbarOption(&g_Config.m_ClS1ndromDummyHammerInterval, &g_Config.m_ClS1ndromDummyHammerInterval,
			&Row, Localize("Интервал удара молота дамми"), 1, 25, &CUi::ms_LinearScrollbarScale,
			CUi::SCROLLBAR_OPTION_NOCLAMPVALUE, Localize("тиков"));
		Bind(5, "Клавиша быстрого молота дамми", "+toggle cl_dummy_hammer 1 0");
		Note("Назначенная клавиша работает вручную; сервер сохраняет задержку между ударами молота.");
		break;
	case 7:
		Section("Ручная ПВП-тренировка");
		Check(&g_Config.m_ClHzPvpPractice, "Включить тренировочные подсказки");
		Check(&g_Config.m_ClHzPvpDistance, "Показывать расстояние до ближайшего игрока");
		Check(&g_Config.m_ClHzPvpHookLine, "Показывать направление и дальность крюка");
		Note("Тренировка только показывает дистанцию и направление крюка; прицел и ввод остаются ручными.");
		break;
	}
}
