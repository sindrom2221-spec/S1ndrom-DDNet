import { useState } from 'react';
import { KeyBindsMap, S1ndromConfig } from '../config/s1ndromConfig';
import {
  DdnetBindRow,
  DdnetCheckBox,
  DdnetScrollbarOption,
  DdnetTabButton,
} from './DdnetWidgets';

const HZ_TABS = ['Aim', 'Avoid', 'TAS', 'Misc', 'Visuals', 'Fly Helper', 'Dummy'] as const;

/** Exact 1:1 port of overlay/hz/menus_settings_hz.cpp -> CMenus::RenderSettingsHZ */
export function MenusSettingsHz({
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
  const [selectedTab, setSelectedTab] = useState(0);

  const Section = ({ text }: { text: string }) => (
    <div className="flex h-[30px] items-center text-[15px] text-white">{text}</div>
  );

  const Note = ({ text }: { text: string }) => (
    <div className="min-h-[48px] pt-[2px] text-[13px] leading-[1.35] text-white/95">{text}</div>
  );

  return (
    <div className="flex h-full w-full flex-col">
      {/* MainView.HSplitTop(34.0f, &Row, &MainView); Ui()->DoLabel(&Row, Localize("HZ"), 20.0f, TEXTALIGN_ML); */}
      <div className="flex h-[34px] shrink-0 items-center text-[20px] font-normal text-white">
        HZ
      </div>
      {/* MainView.HSplitTop(8.0f, nullptr, &MainView); */}
      <div className="h-[8px] shrink-0" />

      {/* MainView.VSplitLeft(118.0f, &Sidebar, &Content); */}
      <div className="flex flex-1 min-h-0">
        <div className="flex w-[118px] shrink-0 flex-col gap-[4px]">
          {HZ_TABS.map((name, i) => (
            <DdnetTabButton
              key={name}
              label={name}
              active={selectedTab === i}
              onClick={() => setSelectedTab(i)}
              className="h-[34px] w-full text-[13px]"
            />
          ))}
        </div>

        {/* Content.HSplitTop(10.0f, nullptr, &Content); */}
        <div className="flex-1 overflow-y-auto pl-[16px] pt-[10px]">
          {selectedTab === 0 && (
            <div>
              <Section text="Hook Aim" />
              <DdnetCheckBox
                label="Enable Hook Aim"
                checked={config.cl_hook_aim}
                onChange={(v) => onUpdate('cl_hook_aim', v)}
              />
              <DdnetCheckBox
                label="Show FOV"
                checked={config.cl_hook_aim_show_fov}
                onChange={(v) => onUpdate('cl_hook_aim_show_fov', v)}
              />
              <DdnetScrollbarOption
                label="FOV angle"
                value={config.cl_hook_aim_fov}
                min={5}
                max={180}
                unit="°"
                onChange={(v) => onUpdate('cl_hook_aim_fov', v)}
              />
              <DdnetBindRow
                index={0}
                label="Hook Aim bind"
                currentKey={binds[0]}
                onBind={onBind}
              />
              <DdnetBindRow
                index={1}
                label="FOV display bind"
                currentKey={binds[1]}
                onBind={onBind}
              />
              <Note text="The FOV is a visual overlay. Hook Aim still checks line of sight and only adjusts aim while hook is held." />
            </div>
          )}

          {selectedTab === 1 && (
            <div>
              <Section text="Avoid Freeze" />
              <DdnetCheckBox
                label="Avoid Freeze"
                checked={config.cl_avoid_freeze}
                onChange={(v) => onUpdate('cl_avoid_freeze', v)}
              />
              <DdnetBindRow
                index={3}
                label="Avoid Freeze bind"
                currentKey={binds[3]}
                onBind={onBind}
              />
              <DdnetScrollbarOption
                label="Reaction window"
                value={config.cl_hz_avoid_lookahead}
                min={1}
                max={20}
                unit="ticks"
                onChange={(v) => onUpdate('cl_hz_avoid_lookahead', v)}
              />
              <Note text="The predictor uses local DDNet physics. Teleports, impulses and server corrections can change the result." />
            </div>
          )}

          {selectedTab === 2 && (
            <div>
              <Section text="TAS — test mode" />
              <DdnetCheckBox
                label="Enable private test mode"
                checked={config.cl_hz_test_mode}
                onChange={(v) => onUpdate('cl_hz_test_mode', v)}
              />
              <DdnetBindRow
                index={8}
                label="Test mode bind"
                currentKey={binds[8]}
                onBind={onBind}
              />
              <Note text="Use only on your own or an authorized test server. This switch cannot verify server ownership." />
              <Section text="TAS controls" />
              <DdnetBindRow
                index={9}
                label="Start recording"
                currentKey={binds[9]}
                onBind={onBind}
              />
              <DdnetBindRow
                index={10}
                label="Play recording"
                currentKey={binds[10]}
                onBind={onBind}
              />
              <DdnetBindRow
                index={11}
                label="Stop TAS"
                currentKey={binds[11]}
                onBind={onBind}
              />
              <Note text="Recording holds up to 60 seconds of input in memory. Commands: hz_tas_record, hz_tas_play, hz_tas_stop." />
            </div>
          )}

          {selectedTab === 3 && (
            <div>
              <Section text="Movement" />
              <DdnetCheckBox
                label="Auto Aled"
                checked={config.cl_auto_aled}
                onChange={(v) => onUpdate('cl_auto_aled', v)}
              />
              <DdnetBindRow
                index={4}
                label="Auto Aled bind"
                currentKey={binds[4]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="PixelWalk"
                checked={config.cl_pixel_walk}
                onChange={(v) => onUpdate('cl_pixel_walk', v)}
              />
              <DdnetBindRow
                index={2}
                label="PixelWalk bind"
                currentKey={binds[2]}
                onBind={onBind}
              />
              <Section text="Trajectory preview" />
              <DdnetCheckBox
                label="Show run and jump path"
                checked={config.cl_hz_trajectory}
                onChange={(v) => onUpdate('cl_hz_trajectory', v)}
              />
              <DdnetBindRow
                index={6}
                label="Movement path bind"
                currentKey={binds[6]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="Show grenade path"
                checked={config.cl_hz_grenade_trajectory}
                onChange={(v) => onUpdate('cl_hz_grenade_trajectory', v)}
              />
              <DdnetBindRow
                index={7}
                label="Grenade path bind"
                currentKey={binds[7]}
                onBind={onBind}
              />
              <Note text="Null Movement, Balancebot and Auto Pseudofly are not implemented in this build." />
            </div>
          )}

          {selectedTab === 4 && (
            <div>
              <Section text="Visuals" />
              <DdnetCheckBox
                label="Neon player outlines"
                checked={config.cl_s1ndrom_visual_outline}
                onChange={(v) => onUpdate('cl_s1ndrom_visual_outline', v)}
              />
              <DdnetBindRow
                index={12}
                label="Outline bind"
                currentKey={binds[12]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="Pulsing halo"
                checked={config.cl_s1ndrom_visual_halo}
                onChange={(v) => onUpdate('cl_s1ndrom_visual_halo', v)}
              />
              <DdnetBindRow
                index={13}
                label="Halo bind"
                currentKey={binds[13]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="Tracer lines"
                checked={config.cl_s1ndrom_visual_tracers}
                onChange={(v) => onUpdate('cl_s1ndrom_visual_tracers', v)}
              />
              <DdnetBindRow
                index={14}
                label="Tracer bind"
                currentKey={binds[14]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="Freeze tile outlines"
                checked={config.cl_s1ndrom_visual_freeze_tiles}
                onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_tiles', v)}
              />
              <DdnetBindRow
                index={15}
                label="Freeze tile bind"
                currentKey={binds[15]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="Deep freeze tile outlines"
                checked={config.cl_s1ndrom_visual_deep_freeze_tiles}
                onChange={(v) => onUpdate('cl_s1ndrom_visual_deep_freeze_tiles', v)}
              />
              <DdnetBindRow
                index={16}
                label="Deep freeze bind"
                currentKey={binds[16]}
                onBind={onBind}
              />
              <DdnetCheckBox
                label="Teleport tile outlines"
                checked={config.cl_s1ndrom_visual_teleport_tiles}
                onChange={(v) => onUpdate('cl_s1ndrom_visual_teleport_tiles', v)}
              />
              <DdnetBindRow
                index={17}
                label="Teleport bind"
                currentKey={binds[17]}
                onBind={onBind}
              />
            </div>
          )}

          {selectedTab === 5 && (
            <div>
              <Section text="Fly Helper" />
              <Note text="Fly Helper automation is not implemented. The trajectory preview is visual only and does not generate movement input." />
            </div>
          )}

          {selectedTab === 6 && (
            <div>
              <Section text="Dummy" />
              <DdnetScrollbarOption
                label="Dummy hammer interval"
                value={config.cl_s1ndrom_dummy_hammer_interval}
                min={1}
                max={25}
                unit="ticks"
                onChange={(v) => onUpdate('cl_s1ndrom_dummy_hammer_interval', v)}
                height={32}
              />
              <DdnetBindRow
                index={5}
                label="Dummy fast hammer bind"
                currentKey={binds[5]}
                onBind={onBind}
              />
              <Note text="The assigned key is manual; the game server still enforces its hammer hit cooldown." />
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
