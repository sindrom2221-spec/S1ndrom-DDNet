# S1ndrom — TClient 10.9 + S1ndrom

Частный overlay для **TClient 10.9** с сохранением штатного меню и функций TClient, дополненный функциями S1ndrom и автоматической сборкой Windows x64.

## Возможности

- **Auto Aled** — отслеживает проход товарища через одну freeze/live-freeze клетку и допускает автоматический удар только сразу после выхода. Использует короткое окно около 200 мс, проверяет, что Tee уже снаружи, находится рядом с точкой выхода, остаётся в радиусе молота, а та же клетка всё ещё находится между атакующим и целью. Повторный вход во фриз сбрасывает предыдущую отметку.
- **Avoid Freeze** — использует прогноз до 24 тиков только для обнаружения опасности заранее, но меняет горизонтальное направление лишь когда рассчитанный вход в опасную клетку ожидается в ближайшие 2 тика. Поэтому он не должен тормозить за 1–2 клетки до границы; при неизвестных тайлах не вмешивается. Для обычного freeze сохраняется порог проникновения около 15 px. Это локальный предиктор, а не гарантия обхода любой геометрии.
- **Movement/Fall trajectory** — показывает физический прогноз движения локального Tee до 80 тиков: горизонтальный ход/подъём отмечен бирюзовым, падение — оранжевым, рассчитанная точка приземления — зелёным маркером. Длина линии настраивается в разделе S1ndrom → Movement.
- **PixelWalk** — чередует горизонтальные тики движения и паузы, чтобы точнее позиционироваться. Прыжок и крюк эта функция не блокирует.
- **Hook Aim** — прогнозирует движение видимых целей, удерживает выбранную цель при близких оценках и плавно корректирует направление только пока игрок сам держит кнопку крюка. Есть настройки силы коррекции и упреждения; сам крюк не нажимает.
- **MRX-style FOV** — настраиваемый сектор из двух линий с длиной, соответствующей LaserReach.
- **VISUALS** — отдельные подстраницы Outline, Halo, Tracers, Players, Tiles, Freeze FX и Hook FX. В Freeze FX можно независимо включать и комбинировать молнию, ледяные осколки, трещины под ногами, электрическую ауру, кристаллическую оболочку и ледяную волну; у каждого эффекта свой сохраняемый цвет. В Hook FX доступны классический крюк, молния и лоза с настройками цвета, толщины и прозрачности. Freeze, deep freeze и teleport отмечаются отдельными цветными полосами по внешнему контуру связанных зон — без рамок вокруг каждой клетки.
- Отдельная вкладка настроек **S1ndrom**.

Настройки сохранены в конфиге клиента: `cl_auto_aled`, `cl_avoid_freeze`, `cl_avoid_freeze_horizon`, `cl_pixel_walk`, `cl_hook_aim`, `cl_hook_aim_show_fov`, `cl_hook_aim_fov`, `cl_hook_aim_strength`, `cl_hook_aim_prediction`, `cl_s1ndrom_visual_outline`, `cl_s1ndrom_visual_halo`, `cl_s1ndrom_visual_tracers`, `cl_s1ndrom_visual_outline_color`, `cl_s1ndrom_visual_outline_opacity`, `cl_s1ndrom_visual_outline_thickness`, `cl_s1ndrom_visual_halo_color`, `cl_s1ndrom_visual_halo_opacity`, `cl_s1ndrom_visual_halo_thickness`, `cl_s1ndrom_visual_tracer_color`, `cl_s1ndrom_visual_tracer_opacity`, `cl_s1ndrom_visual_tracer_thickness`, `cl_s1ndrom_visual_highlight_dummy`, `cl_s1ndrom_visual_dummy_color`, `cl_s1ndrom_visual_highlight_friends`, `cl_s1ndrom_visual_friends_color`, `cl_s1ndrom_visual_highlight_foes`, `cl_s1ndrom_visual_foes_color`, `cl_s1ndrom_visual_freeze_tiles`, `cl_s1ndrom_visual_freeze_tiles_color`, `cl_s1ndrom_visual_deep_freeze_tiles`, `cl_s1ndrom_visual_deep_freeze_tiles_color`, `cl_s1ndrom_visual_teleport_tiles`, `cl_s1ndrom_visual_teleport_tiles_color`, `cl_s1ndrom_visual_freeze_lightning`, `cl_s1ndrom_visual_freeze_lightning_color`, `cl_s1ndrom_visual_freeze_lightning_intensity`, `cl_s1ndrom_visual_freeze_lightning_duration`, `cl_s1ndrom_visual_freeze_shards`, `cl_s1ndrom_visual_freeze_shards_color`, `cl_s1ndrom_visual_freeze_cracks`, `cl_s1ndrom_visual_freeze_cracks_color`, `cl_s1ndrom_visual_freeze_aura`, `cl_s1ndrom_visual_freeze_aura_color`, `cl_s1ndrom_visual_freeze_shell`, `cl_s1ndrom_visual_freeze_shell_color`, `cl_s1ndrom_visual_freeze_wave`, `cl_s1ndrom_visual_freeze_wave_color`, `cl_s1ndrom_hook_fx_style`, `cl_s1ndrom_hook_fx_color`, `cl_s1ndrom_hook_fx_thickness`, `cl_s1ndrom_hook_fx_opacity`.

## Сборка Windows x64

Каждое изменение `patch/**`, overlay или workflow запускает GitHub Actions **Build S1ndrom Windows x64**. Сборка:
1. Загружает точную базовую ревизию TClient: `087d4ae5ab7266f3afc4fe6d46a579eff83234f6`.
2. Проверяет SHA-256 и применяет S1ndrom patch.
3. Собирает клиент и Windows x64 package.
4. Публикует `S1ndrom-DDNet-Windows-x64` как Actions artifact на 14 дней.

## Ограничения и проверка

Auto Aled, Avoid Freeze и Hook Aim опираются на клиентское предсказание и локальные данные карты. Серверные коррекции, пинг и нестандартная геометрия могут влиять на поведение. Auto Aled рассчитан на один однозначно пересекаемый freeze tile; сложные цепочки нескольких клеток не считаются подтверждённым выходом. Avoid Freeze не гарантирует безопасность при резких отбрасываниях, крюке, других силах или когда безопасной альтернативы движению нет. PixelWalk меняет частоту горизонтального ввода и может ощущаться иначе в воздухе и на земле.

Успешная компиляция подтверждает сборку, но не заменяет проверку поведения в матче. Рекомендуется сначала проверить режимы на тестовой карте.
