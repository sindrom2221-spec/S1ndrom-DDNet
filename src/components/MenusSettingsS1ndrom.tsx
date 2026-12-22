import { useState } from 'react';
import { KeyBindsMap, S1ndromConfig } from '../config/s1ndromConfig';
import {
  DdnetBindRow,
  DdnetCheckBox,
  DdnetColorPicker,
  DdnetScrollbarOption,
  DdnetTabButton,
} from './DdnetWidgets';

/** Exact 1:1 port of CMenus::RenderSettingsS1ndrom (after all overlay/*.ps1 patches) */
export function MenusSettingsS1ndrom({
  config,
  binds,
  onUpdate,
  onBind,
}: {
  config: S1ndromConfig;
  binds: KeyBindsMap;
  onUpdate: <K extends keyof S1ndromConfig>(key: K, value: S1ndromConfig[K]) => void;
  onBind: (index: number, key: string | null) => void;
}) {
  const [selectedTab, setSelectedTab] = useState(3);
  const [visualsSubTab, setVisualsSubTab] = useState(0);
  const [freezeFxSubTab, setFreezeFxSubTab] = useState(0);

  const mainTabs = ['Aim', 'Movement', 'Assist', 'VISUALS'];
  const visualTabs = ['Outline', 'Halo', 'Tracers', 'Players', 'Tiles', 'Freeze FX', 'Hook FX'];

  return (
    <div className="flex h-full w-full flex-col overflow-y-auto">
      <div className="flex h-[32px] shrink-0 items-center text-[20px] text-white">S1ndrom</div>
      <div className="h-[8px] shrink-0" />

      <div className="grid h-[30px] shrink-0 grid-cols-4">
        {mainTabs.map((t, i) => (
          <DdnetTabButton
            key={t}
            label={t}
            active={selectedTab === i}
            onClick={() => setSelectedTab(i)}
            corners={i === 0 ? 'left' : i === 3 ? 'right' : 'none'}
            className="text-[13px]"
          />
        ))}
      </div>
      <div className="h-[12px] shrink-0" />

      {selectedTab === 0 && (
        <div className="space-y-[3px]">
          <DdnetCheckBox
            label="Enable Hook Aim"
            checked={config.cl_hook_aim}
            onChange={(v) => onUpdate('cl_hook_aim', v)}
            height={27}
          />
          <DdnetCheckBox
            label="Show FOV sector"
            checked={config.cl_hook_aim_show_fov}
            onChange={(v) => onUpdate('cl_hook_aim_show_fov', v)}
            height={27}
          />
          <DdnetScrollbarOption
            label="FOV angle"
            value={config.cl_hook_aim_fov}
            min={5}
            max={180}
            unit="°"
            onChange={(v) => onUpdate('cl_hook_aim_fov', v)}
            height={28}
          />
          <DdnetBindRow index={0} label="Hook Aim key" currentKey={binds[0]} onBind={onBind} />
          <DdnetBindRow index={1} label="Show FOV key" currentKey={binds[1]} onBind={onBind} />
        </div>
      )}

      {selectedTab === 1 && (
        <div className="space-y-[3px]">
          <DdnetCheckBox
            label="PixelWalk"
            checked={config.cl_pixel_walk}
            onChange={(v) => onUpdate('cl_pixel_walk', v)}
            height={27}
          />
          <DdnetBindRow index={2} label="PixelWalk key" currentKey={binds[2]} onBind={onBind} />
          <div className="h-[8px]" />
          <DdnetCheckBox
            label="Avoid Freeze"
            checked={config.cl_avoid_freeze}
            onChange={(v) => onUpdate('cl_avoid_freeze', v)}
            height={27}
          />
          <DdnetBindRow index={3} label="Avoid Freeze key" currentKey={binds[3]} onBind={onBind} />
        </div>
      )}

      {selectedTab === 2 && (
        <div className="space-y-[3px]">
          <DdnetCheckBox
            label="Auto Aled"
            checked={config.cl_auto_aled}
            onChange={(v) => onUpdate('cl_auto_aled', v)}
            height={27}
          />
          <DdnetBindRow index={4} label="Auto Aled key" currentKey={binds[4]} onBind={onBind} />
          <div className="h-[8px]" />
          <DdnetScrollbarOption
            label="Dummy hammer interval"
            value={config.cl_s1ndrom_dummy_hammer_interval}
            min={1}
            max={25}
            unit="ticks"
            onChange={(v) => onUpdate('cl_s1ndrom_dummy_hammer_interval', v)}
            height={28}
          />
          <DdnetBindRow
            index={5}
            label="Dummy fast hammer key"
            currentKey={binds[5]}
            onBind={onBind}
          />
        </div>
      )}

      {selectedTab === 3 && (
        <div className="space-y-[4px]">
          <div className="grid h-[28px] grid-cols-7">
            {visualTabs.map((t, i) => (
              <DdnetTabButton
                key={t}
                label={t}
                active={visualsSubTab === i}
                onClick={() => setVisualsSubTab(i)}
                corners={i === 0 ? 'left' : i === 6 ? 'right' : 'none'}
                className="text-[12px]"
              />
            ))}
          </div>

          <div className="pt-[6px]">
            {visualsSubTab === 0 && (
              <>
                <DdnetCheckBox
                  label="Enable Neon Outlines"
                  checked={config.cl_s1ndrom_visual_outline}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_outline', v)}
                />
                <DdnetColorPicker
                  label="Outline color"
                  value={config.cl_s1ndrom_visual_outline_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_outline_color', v)}
                />
                <DdnetScrollbarOption
                  label="Outline opacity"
                  value={config.cl_s1ndrom_visual_outline_opacity}
                  min={0}
                  max={100}
                  unit="%"
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_outline_opacity', v)}
                />
                <DdnetScrollbarOption
                  label="Outline thickness"
                  value={config.cl_s1ndrom_visual_outline_thickness}
                  min={1}
                  max={12}
                  unit="px"
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_outline_thickness', v)}
                />
              </>
            )}

            {visualsSubTab === 1 && (
              <>
                <DdnetCheckBox
                  label="Enable Pulsing Halo"
                  checked={config.cl_s1ndrom_visual_halo}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_halo', v)}
                />
                <DdnetColorPicker
                  label="Halo color"
                  value={config.cl_s1ndrom_visual_halo_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_halo_color', v)}
                />
                <DdnetScrollbarOption
                  label="Halo opacity"
                  value={config.cl_s1ndrom_visual_halo_opacity}
                  min={0}
                  max={100}
                  unit="%"
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_halo_opacity', v)}
                />
                <DdnetScrollbarOption
                  label="Halo thickness"
                  value={config.cl_s1ndrom_visual_halo_thickness}
                  min={1}
                  max={12}
                  unit="px"
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_halo_thickness', v)}
                />
              </>
            )}

            {visualsSubTab === 2 && (
              <>
                <DdnetCheckBox
                  label="Enable Tracer Lines"
                  checked={config.cl_s1ndrom_visual_tracers}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_tracers', v)}
                />
                <DdnetColorPicker
                  label="Tracer color"
                  value={config.cl_s1ndrom_visual_tracer_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_tracer_color', v)}
                />
                <DdnetScrollbarOption
                  label="Tracer opacity"
                  value={config.cl_s1ndrom_visual_tracer_opacity}
                  min={0}
                  max={100}
                  unit="%"
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_tracer_opacity', v)}
                />
                <DdnetScrollbarOption
                  label="Tracer thickness"
                  value={config.cl_s1ndrom_visual_tracer_thickness}
                  min={1}
                  max={12}
                  unit="px"
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_tracer_thickness', v)}
                />
              </>
            )}

            {visualsSubTab === 3 && (
              <>
                <div className="mb-[4px] text-[12px] text-white/85">
                  Dedicated player colors override the individual effect colors.
                </div>
                <DdnetCheckBox
                  label="Highlight Dummy"
                  checked={config.cl_s1ndrom_visual_highlight_dummy}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_highlight_dummy', v)}
                />
                <DdnetColorPicker
                  label="Dummy color"
                  value={config.cl_s1ndrom_visual_dummy_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_dummy_color', v)}
                />
                <DdnetCheckBox
                  label="Highlight Friends"
                  checked={config.cl_s1ndrom_visual_highlight_friends}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_highlight_friends', v)}
                />
                <DdnetColorPicker
                  label="Friends color"
                  value={config.cl_s1ndrom_visual_friends_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_friends_color', v)}
                />
                <DdnetCheckBox
                  label="Highlight Marked Enemies"
                  checked={config.cl_s1ndrom_visual_highlight_foes}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_highlight_foes', v)}
                />
                <DdnetColorPicker
                  label="Marked enemies color"
                  value={config.cl_s1ndrom_visual_foes_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_foes_color', v)}
                />
              </>
            )}

            {visualsSubTab === 4 && (
              <>
                <div className="mb-[4px] text-[12px] text-white/85">
                  Each zone type has its own switch and editable edge-stripe color.
                </div>
                <DdnetCheckBox
                  label="Freeze edge stripe"
                  checked={config.cl_s1ndrom_visual_freeze_tiles}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_tiles', v)}
                />
                <DdnetColorPicker
                  label="Freeze stripe color"
                  value={config.cl_s1ndrom_visual_freeze_tiles_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_tiles_color', v)}
                />
                <DdnetCheckBox
                  label="Deep freeze edge stripe"
                  checked={config.cl_s1ndrom_visual_deep_freeze_tiles}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_deep_freeze_tiles', v)}
                />
                <DdnetColorPicker
                  label="Deep freeze stripe color"
                  value={config.cl_s1ndrom_visual_deep_freeze_tiles_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_deep_freeze_tiles_color', v)}
                />
                <DdnetCheckBox
                  label="Teleport edge stripe"
                  checked={config.cl_s1ndrom_visual_teleport_tiles}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_teleport_tiles', v)}
                />
                <DdnetColorPicker
                  label="Teleport stripe color"
                  value={config.cl_s1ndrom_visual_teleport_tiles_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_visual_teleport_tiles_color', v)}
                />
              </>
            )}

            {visualsSubTab === 5 && (
              <>
                <div className="mb-[6px] grid h-[26px] grid-cols-2">
                  <DdnetTabButton
                    label="Effects"
                    active={freezeFxSubTab === 0}
                    onClick={() => setFreezeFxSubTab(0)}
                    corners="left"
                    className="text-[12px]"
                  />
                  <DdnetTabButton
                    label="Colors"
                    active={freezeFxSubTab === 1}
                    onClick={() => setFreezeFxSubTab(1)}
                    corners="right"
                    className="text-[12px]"
                  />
                </div>
                {freezeFxSubTab === 0 ? (
                  <>
                    <div className="mb-[4px] text-[12px] text-white/85">
                      Every effect is independent. Enable any combination you like.
                    </div>
                    <DdnetCheckBox
                      label="Lightning strike"
                      checked={config.cl_s1ndrom_visual_freeze_lightning}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_lightning', v)}
                    />
                    <DdnetCheckBox
                      label="Ice shards"
                      checked={config.cl_s1ndrom_visual_freeze_shards}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shards', v)}
                    />
                    <DdnetCheckBox
                      label="Ground cracks"
                      checked={config.cl_s1ndrom_visual_freeze_cracks}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_cracks', v)}
                    />
                    <DdnetCheckBox
                      label="Electric aura"
                      checked={config.cl_s1ndrom_visual_freeze_aura}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_aura', v)}
                    />
                    <DdnetCheckBox
                      label="Crystal shell"
                      checked={config.cl_s1ndrom_visual_freeze_shell}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shell', v)}
                    />
                    <DdnetCheckBox
                      label="Ice wave"
                      checked={config.cl_s1ndrom_visual_freeze_wave}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_wave', v)}
                    />
                    <DdnetScrollbarOption
                      label="Lightning brightness"
                      value={config.cl_s1ndrom_visual_freeze_lightning_intensity}
                      min={10}
                      max={100}
                      unit="%"
                      onChange={(v) =>
                        onUpdate('cl_s1ndrom_visual_freeze_lightning_intensity', v)
                      }
                    />
                    <DdnetScrollbarOption
                      label="Entry effect duration"
                      value={config.cl_s1ndrom_visual_freeze_lightning_duration}
                      min={150}
                      max={1200}
                      unit="ms"
                      onChange={(v) =>
                        onUpdate('cl_s1ndrom_visual_freeze_lightning_duration', v)
                      }
                    />
                  </>
                ) : (
                  <>
                    <div className="mb-[4px] text-[12px] text-white/85">
                      Each effect has its own saved color.
                    </div>
                    <DdnetColorPicker
                      label="Lightning color"
                      value={config.cl_s1ndrom_visual_freeze_lightning_color}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_lightning_color', v)}
                    />
                    <DdnetColorPicker
                      label="Ice shards color"
                      value={config.cl_s1ndrom_visual_freeze_shards_color}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shards_color', v)}
                    />
                    <DdnetColorPicker
                      label="Ground cracks color"
                      value={config.cl_s1ndrom_visual_freeze_cracks_color}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_cracks_color', v)}
                    />
                    <DdnetColorPicker
                      label="Electric aura color"
                      value={config.cl_s1ndrom_visual_freeze_aura_color}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_aura_color', v)}
                    />
                    <DdnetColorPicker
                      label="Crystal shell color"
                      value={config.cl_s1ndrom_visual_freeze_shell_color}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shell_color', v)}
                    />
                    <DdnetColorPicker
                      label="Ice wave color"
                      value={config.cl_s1ndrom_visual_freeze_wave_color}
                      onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_wave_color', v)}
                    />
                  </>
                )}
              </>
            )}

            {visualsSubTab === 6 && (
              <>
                <div className="mb-[4px] text-[12px] text-white/85">
                  Choose one hook chain style. The hook head and gameplay physics stay unchanged.
                </div>
                <div className="mb-[6px] grid h-[28px] grid-cols-3">
                  {(['Classic', 'Lightning', 'Vine'] as const).map((name, i) => (
                    <DdnetTabButton
                      key={name}
                      label={name}
                      active={config.cl_s1ndrom_hook_fx_style === i}
                      onClick={() => onUpdate('cl_s1ndrom_hook_fx_style', i as 0 | 1 | 2)}
                      corners={i === 0 ? 'left' : i === 2 ? 'right' : 'none'}
                      className="text-[12px]"
                    />
                  ))}
                </div>
                <DdnetColorPicker
                  label="Hook color"
                  value={config.cl_s1ndrom_hook_fx_color}
                  onChange={(v) => onUpdate('cl_s1ndrom_hook_fx_color', v)}
                />
                <DdnetScrollbarOption
                  label="Hook thickness"
                  value={config.cl_s1ndrom_hook_fx_thickness}
                  min={1}
                  max={12}
                  unit="px"
                  onChange={(v) => onUpdate('cl_s1ndrom_hook_fx_thickness', v)}
                />
                <DdnetScrollbarOption
                  label="Hook opacity"
                  value={config.cl_s1ndrom_hook_fx_opacity}
                  min={10}
                  max={100}
                  unit="%"
                  onChange={(v) => onUpdate('cl_s1ndrom_hook_fx_opacity', v)}
                />
              </>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
