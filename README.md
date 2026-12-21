# S1ndrom — DDNet client

Частный репозиторий overlay для **DDNet 20.3** и автоматической сборки Windows x64.

## Возможности

- **Auto Aled** — отслеживает проход товарища через одну freeze/live-freeze клетку и допускает автоматический удар только сразу после выхода. Использует короткое окно около 200 мс, проверяет, что Tee уже снаружи, находится рядом с точкой выхода, остаётся в радиусе молота, а та же клетка всё ещё находится между атакующим и целью. Повторный вход во фриз сбрасывает предыдущую отметку.
- **Avoid Freeze** — локально симулирует до 8 следующих тиков движения и при прогнозе входа во фриз пробует остановиться или развернуться. Это защитный предиктор, а не полноценный поиск маршрута и не гарантия обхода любой геометрии.
- **PixelWalk** — чередует горизонтальные тики движения и паузы, чтобы точнее позиционироваться. Прыжок и крюк эта функция не блокирует.
- **Hook Aim** — корректирует направление только пока игрок держит кнопку крюка; сам крюк не нажимает.
- **MRX-style FOV** — настраиваемый сектор из двух линий с длиной, соответствующей LaserReach.
- **VISUALS** — отдельные подстраницы Outline, Halo, Tracers, Players, Tiles, Freeze FX и Hook FX. В Freeze FX можно независимо включать и комбинировать молнию, ледяные осколки, трещины под ногами, электрическую ауру, кристаллическую оболочку и ледяную волну; у каждого эффекта свой сохраняемый цвет. В Hook FX доступны классический крюк, молния и лоза с настройками цвета, толщины и прозрачности. Freeze, deep freeze и teleport отмечаются отдельными цветными полосами по внешнему контуру связанных зон — без рамок вокруг каждой клетки.
- Отдельная вкладка настроек **S1ndrom** и вкладка **HZ** с разделами Aimbot, Avoid, TAS, Misc, Visuals, Fly Helper и Dummy. HZ связывает существующие Hook Aim, Avoid Freeze, Auto Aled, PixelWalk и визуальные переключатели. Угол Hook Aim, ручные бинды и интервал удара Dummy доступны в HZ и S1ndrom; изменения биндов синхронизированы между страницами. TAS и Fly Helper пока служат разделами интерфейса без новых функций. Null Movement, Balancebot и Auto Pseudofly в этой сборке не реализованы.

Настройки сохранены в конфиге клиента: `cl_auto_aled`, `cl_avoid_freeze`, `cl_pixel_walk`, `cl_hook_aim`, `cl_hook_aim_show_fov`, `cl_hook_aim_fov`, `cl_s1ndrom_visual_outline`, `cl_s1ndrom_visual_halo`, `cl_s1ndrom_visual_tracers`, `cl_s1ndrom_visual_outline_color`, `cl_s1ndrom_visual_outline_opacity`, `cl_s1ndrom_visual_outline_thickness`, `cl_s1ndrom_visual_halo_color`, `cl_s1ndrom_visual_halo_opacity`, `cl_s1ndrom_visual_halo_thickness`, `cl_s1ndrom_visual_tracer_color`, `cl_s1ndrom_visual_tracer_opacity`, `cl_s1ndrom_visual_tracer_thickness`, `cl_s1ndrom_visual_highlight_dummy`, `cl_s1ndrom_visual_dummy_color`, `cl_s1ndrom_visual_highlight_friends`, `cl_s1ndrom_visual_friends_color`, `cl_s1ndrom_visual_highlight_foes`, `cl_s1ndrom_visual_foes_color`, `cl_s1ndrom_visual_freeze_tiles`, `cl_s1ndrom_visual_freeze_tiles_color`, `cl_s1ndrom_visual_deep_freeze_tiles`, `cl_s1ndrom_visual_deep_freeze_tiles_color`, `cl_s1ndrom_visual_teleport_tiles`, `cl_s1ndrom_visual_teleport_tiles_color`, `cl_s1ndrom_visual_freeze_lightning`, `cl_s1ndrom_visual_freeze_lightning_color`, `cl_s1ndrom_visual_freeze_lightning_intensity`, `cl_s1ndrom_visual_freeze_lightning_duration`, `cl_s1ndrom_visual_freeze_shards`, `cl_s1ndrom_visual_freeze_shards_color`, `cl_s1ndrom_visual_freeze_cracks`, `cl_s1ndrom_visual_freeze_cracks_color`, `cl_s1ndrom_visual_freeze_aura`, `cl_s1ndrom_visual_freeze_aura_color`, `cl_s1ndrom_visual_freeze_shell`, `cl_s1ndrom_visual_freeze_shell_color`, `cl_s1ndrom_visual_freeze_wave`, `cl_s1ndrom_visual_freeze_wave_color`, `cl_s1ndrom_hook_fx_style`, `cl_s1ndrom_hook_fx_color`, `cl_s1ndrom_hook_fx_thickness`, `cl_s1ndrom_hook_fx_opacity`.

## Сборка Windows x64

Каждое изменение `patch/**`, overlay или workflow запускает GitHub Actions **Build S1ndrom Windows x64**. Сборка:
1. Загружает точную базовую ревизию DDNet: `64eab7b4184873933d8e9e0e460a85b03d41e261`.
2. Проверяет SHA-256 и применяет S1ndrom patch.
3. Собирает клиент и Windows x64 package.
4. Публикует `S1ndrom-DDNet-Windows-x64` как Actions artifact на 14 дней.

## Ограничения и проверка

Auto Aled, Avoid Freeze и Hook Aim опираются на клиентское предсказание и локальные данные карты. Серверные коррекции, пинг и нестандартная геометрия могут влиять на поведение. Auto Aled рассчитан на один однозначно пересекаемый freeze tile; сложные цепочки нескольких клеток не считаются подтверждённым выходом. Avoid Freeze не гарантирует безопасность при резких отбрасываниях, крюке, других силах или когда безопасной альтернативы движению нет. PixelWalk меняет частоту горизонтального ввода и может ощущаться иначе в воздухе и на земле.

Успешная компиляция подтверждает сборку, но не заменяет проверку поведения в матче. Рекомендуется сначала проверить режимы на тестовой карте.
