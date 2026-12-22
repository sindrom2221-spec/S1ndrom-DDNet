import { useState } from 'react';
import {
  Crosshair,
  ShieldAlert,
  Play,
  Square,
  Circle,
  Sliders,
  Sparkles,
  Wind,
  Users,
  Zap,
  RotateCcw,
} from 'lucide-react';
import { KeyBindsMap, S1ndromConfig } from '../config/s1ndromConfig';
import { TasStatus } from './SandboxCanvas';
import { BindRow, ColorRow, SliderRow, SwitchRow } from './Controls';

interface SettingsPanelProps {
  config: S1ndromConfig;
  binds: KeyBindsMap;
  tasStatus: TasStatus;
  onUpdate: <K extends keyof S1ndromConfig>(key: K, value: S1ndromConfig[K]) => void;
  onBind: (index: number, key: string | null) => void;
  onResetAimPractice: () => void;
  onTriggerFreezeFx: () => void;
  onToggleHoldFreeze: () => void;
  onTasRecord: () => void;
  onTasPlay: () => void;
  onTasStop: () => void;
  onTriggerDummyHammer: () => void;
}

const HZ_TABS = [
  { id: 'aim', label: 'Aim', icon: Crosshair },
  { id: 'avoid', label: 'Avoid', icon: ShieldAlert },
  { id: 'tas', label: 'TAS', icon: Circle },
  { id: 'misc', label: 'Misc', icon: Sliders },
  { id: 'visuals', label: 'Visuals', icon: Sparkles },
  { id: 'fly', label: 'Fly Helper', icon: Wind },
  { id: 'dummy', label: 'Dummy', icon: Users },
] as const;

type HzTabId = (typeof HZ_TABS)[number]['id'];

const VISUAL_SUBTABS = [
  'Outline',
  'Halo',
  'Tracers',
  'Players',
  'Tiles',
  'Freeze FX',
  'Hook FX',
] as const;

export function SettingsPanel({
  config,
  binds,
  tasStatus,
  onUpdate,
  onBind,
  onResetAimPractice,
  onTriggerFreezeFx,
  onToggleHoldFreeze,
  onTasRecord,
  onTasPlay,
  onTasStop,
  onTriggerDummyHammer,
}: SettingsPanelProps) {
  const [menuMode, setMenuMode] = useState<'hz' | 'aim_ui'>('hz');
  const [hzTab, setHzTab] = useState<HzTabId>('visuals');
  const [visualSubTab, setVisualSubTab] = useState(5); // Start on Freeze FX for instant wow
  const [freezeFxSubTab, setFreezeFxSubTab] = useState(0); // 0 Effects, 1 Colors
  const [aimUiTab, setAimUiTab] = useState(0); // 0 AIM, 1 VISUALS, 2 MISC, 3 INFO

  if (menuMode === 'aim_ui') {
    return (
      <div className="flex h-full flex-col bg-[#0e0f16]">
        <div className="flex items-center justify-between border-b border-white/8 px-4 py-3">
          <div>
            <div className="text-[15px] font-bold tracking-tight text-[#f0f0fa]">DDNet Aim</div>
            <div className="font-mono text-[9.5px] uppercase tracking-wider text-[#9c9fb5]">
              v0.1 · Local Practice
            </div>
          </div>
          <button
            type="button"
            onClick={() => setMenuMode('hz')}
            className="rounded-md border border-white/10 bg-[#181a27] px-2.5 py-1 text-[11px] font-medium text-[#d6d8e6] hover:bg-[#23263a]"
          >
            Back to HZ
          </button>
        </div>

        <div className="flex flex-1 min-h-0">
          <div className="flex w-24 shrink-0 flex-col gap-1 border-r border-white/8 p-2">
            {['AIM', 'VISUALS', 'MISC', 'INFO'].map((label, i) => (
              <button
                key={label}
                type="button"
                onClick={() => setAimUiTab(i)}
                className={`rounded-md px-2 py-2 text-[11px] font-semibold transition-colors ${
                  aimUiTab === i
                    ? 'bg-[#7a38f2] text-white'
                    : 'bg-[#151722] text-[#9b9fb5] hover:bg-[#1e2130]'
                }`}
              >
                {label}
              </button>
            ))}
          </div>

          <div className="flex-1 space-y-2.5 overflow-y-auto bg-[#13141d] p-3.5">
            {aimUiTab === 0 && (
              <>
                <div>
                  <div className="text-[13px] font-semibold text-white">AIM TRAINING</div>
                  <div className="text-[10.5px] text-[#8b90a6]">
                    Local practice assistance settings saved in browser storage.
                  </div>
                </div>
                <SwitchRow
                  label="Enable training guide"
                  description="Show local practice guidance"
                  checked={config.cl_aim_practice_enabled}
                  onChange={(v) => onUpdate('cl_aim_practice_enabled', v)}
                />
                <SwitchRow
                  label="Practice bots only"
                  description="Restrict target selection to sandbox bots"
                  checked={config.cl_aim_practice_bots}
                  onChange={(v) => onUpdate('cl_aim_practice_bots', v)}
                />
                <SliderRow
                  label="Smoothness"
                  value={config.cl_aim_practice_smooth}
                  min={0}
                  max={100}
                  unit="%"
                  onChange={(v) => onUpdate('cl_aim_practice_smooth', v)}
                />
                <SliderRow
                  label="FOV radius"
                  value={config.cl_aim_practice_fov}
                  min={30}
                  max={500}
                  unit="px"
                  onChange={(v) => onUpdate('cl_aim_practice_fov', v)}
                />
                <div className="pt-1">
                  <div className="mb-1.5 text-[11.5px] text-[#d6d8e6]">Target priority</div>
                  <div className="grid grid-cols-2 gap-1.5">
                    <button
                      type="button"
                      onClick={() => onUpdate('cl_aim_practice_target_priority', 0)}
                      className={`rounded-md py-1.5 text-[11px] font-medium ${
                        config.cl_aim_practice_target_priority === 0
                          ? 'bg-[#7a38f2] text-white'
                          : 'bg-[#2a2d3d] text-[#b6bacf]'
                      }`}
                    >
                      Nearest
                    </button>
                    <button
                      type="button"
                      onClick={() => onUpdate('cl_aim_practice_target_priority', 1)}
                      className={`rounded-md py-1.5 text-[11px] font-medium ${
                        config.cl_aim_practice_target_priority === 1
                          ? 'bg-[#7a38f2] text-white'
                          : 'bg-[#2a2d3d] text-[#b6bacf]'
                      }`}
                    >
                      Nearest to cursor
                    </button>
                  </div>
                </div>
                <SwitchRow
                  label="Target lock marker"
                  description="Visual lock indicator for practice targets"
                  checked={config.cl_aim_practice_target_lock}
                  onChange={(v) => onUpdate('cl_aim_practice_target_lock', v)}
                />
              </>
            )}

            {aimUiTab === 1 && (
              <>
                <div>
                  <div className="text-[13px] font-semibold text-white">VISUALS</div>
                  <div className="text-[10.5px] text-[#8b90a6]">
                    Choose which practice indicators are displayed.
                  </div>
                </div>
                <SwitchRow
                  label="FOV circle"
                  description="Draw the configured search radius"
                  checked={config.cl_aim_practice_show_fov}
                  onChange={(v) => onUpdate('cl_aim_practice_show_fov', v)}
                />
                <SwitchRow
                  label="Target marker"
                  description="Show a marker on the selected practice target"
                  checked={config.cl_aim_practice_show_target}
                  onChange={(v) => onUpdate('cl_aim_practice_show_target', v)}
                />
                <SwitchRow
                  label="Enhanced crosshair"
                  description="Use the violet training crosshair style"
                  checked={config.cl_aim_practice_crosshair}
                  onChange={(v) => onUpdate('cl_aim_practice_crosshair', v)}
                />
              </>
            )}

            {aimUiTab === 2 && (
              <>
                <div>
                  <div className="text-[13px] font-semibold text-white">MISC</div>
                  <div className="text-[10.5px] text-[#8b90a6]">Local client preferences.</div>
                </div>
                <button
                  type="button"
                  onClick={onResetAimPractice}
                  className="flex w-full items-center justify-center gap-2 rounded-lg bg-[#2a2d3d] py-2 text-[12px] font-medium text-white hover:bg-[#383c52]"
                >
                  <RotateCcw className="h-3.5 w-3.5" />
                  Reset DDNet Aim settings
                </button>
              </>
            )}

            {aimUiTab === 3 && (
              <div className="space-y-3">
                <div>
                  <div className="text-[13px] font-semibold text-white">INFORMATION</div>
                  <div className="text-[10.5px] text-[#8b90a6]">
                    DDNet Aim is an experimental local practice interface.
                  </div>
                </div>
                <p className="rounded-lg bg-[#181a28] p-3 text-[11.5px] leading-relaxed text-[#cfd2e3]">
                  This menu replicates the repository&apos;s standalone{' '}
                  <code className="font-mono text-[#b48eff]">menus_settings_aim.cpp</code> panel. It
                  draws visual guidance locally inside the offline sandbox only.
                </p>
                <p className="rounded-lg border border-[#7a38f2]/35 bg-[#7a38f2]/10 p-3 text-[11.5px] leading-relaxed text-[#d9c4ff]">
                  All target guidance runs inside this local browser practice arena with simulated
                  bots.
                </p>
              </div>
            )}
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="flex h-full flex-col bg-[#0e0f16]">
      {/* Panel header */}
      <div className="flex items-center justify-between border-b border-white/8 px-4 py-3">
        <div>
          <div className="text-[15px] font-bold tracking-tight text-white">HZ Settings</div>
          <div className="font-mono text-[9.5px] uppercase tracking-wider text-[#8b90a6]">
            S1ndrom · DDNet 20.3 Overlay
          </div>
        </div>
        <button
          type="button"
          onClick={() => setMenuMode('aim_ui')}
          className="rounded-md border border-[#7a38f2]/40 bg-[#7a38f2]/15 px-2.5 py-1 text-[10.5px] font-medium text-[#d8c4ff] hover:bg-[#7a38f2]/25"
        >
          DDNet Aim UI
        </button>
      </div>

      {/* Main split: HZ sidebar + content */}
      <div className="flex flex-1 min-h-0">
        <div className="flex w-[98px] shrink-0 flex-col gap-1 border-r border-white/8 bg-[#0c0d14] p-2">
          {HZ_TABS.map(({ id, label, icon: Icon }) => {
            const active = hzTab === id;
            return (
              <button
                key={id}
                type="button"
                onClick={() => setHzTab(id)}
                className={`flex items-center gap-1.5 rounded-md px-2 py-2 text-left text-[11px] font-medium transition-colors ${
                  active
                    ? 'bg-[#7a38f2] text-white shadow-sm shadow-[#7a38f2]/40'
                    : 'text-[#9b9fb5] hover:bg-[#191b28] hover:text-[#e6e8f5]'
                }`}
              >
                <Icon className="h-3.5 w-3.5 shrink-0" />
                <span className="truncate">{label}</span>
              </button>
            );
          })}
        </div>

        <div className="flex-1 space-y-2.5 overflow-y-auto bg-[#13141d] p-3">
          {hzTab === 'aim' && (
            <>
              <div className="text-[13px] font-semibold text-white">Hook Aim</div>
              <SwitchRow
                label="Enable Hook Aim"
                description="Adjusts hook direction toward an unobstructed teammate while hook is held"
                checked={config.cl_hook_aim}
                onChange={(v) => onUpdate('cl_hook_aim', v)}
              />
              <SwitchRow
                label="Show FOV sector"
                description="MRX-style cyan sector with laser-reach length"
                checked={config.cl_hook_aim_show_fov}
                onChange={(v) => onUpdate('cl_hook_aim_show_fov', v)}
              />
              <SliderRow
                label="FOV angle"
                value={config.cl_hook_aim_fov}
                min={5}
                max={180}
                unit="°"
                onChange={(v) => onUpdate('cl_hook_aim_fov', v)}
              />
              <div className="space-y-1.5 pt-1">
                <BindRow bindIndex={0} currentKey={binds[0]} onBind={onBind} />
                <BindRow bindIndex={1} currentKey={binds[1]} onBind={onBind} />
              </div>
              <p className="rounded-lg bg-[#161824] p-2.5 text-[10.5px] leading-relaxed text-[#8b90a6]">
                The FOV is a visual overlay. Hook Aim checks line of sight and never selects targets
                behind solid blocks.
              </p>
            </>
          )}

          {hzTab === 'avoid' && (
            <>
              <div className="text-[13px] font-semibold text-white">Avoid Freeze</div>
              <SwitchRow
                label="Avoid Freeze"
                description="Predicts upcoming freeze entry and reverses horizontal input"
                checked={config.cl_avoid_freeze}
                onChange={(v) => onUpdate('cl_avoid_freeze', v)}
              />
              <SliderRow
                label="Reaction window"
                value={config.cl_hz_avoid_lookahead}
                min={1}
                max={20}
                unit=" ticks"
                onChange={(v) => onUpdate('cl_hz_avoid_lookahead', v)}
              />
              <BindRow bindIndex={3} currentKey={binds[3]} onBind={onBind} />
              <p className="rounded-lg bg-[#161824] p-2.5 text-[10.5px] leading-relaxed text-[#8b90a6]">
                Simulates up to 20 ticks forward using local physics. Walk onto the left ledge freeze
                strip to see the yellow/red predicted hit dot trigger.
              </p>
            </>
          )}

          {hzTab === 'tas' && (
            <>
              <div className="text-[13px] font-semibold text-white">TAS — test mode</div>
              <SwitchRow
                label="Enable private test mode"
                description="Session-only toggle; resets on reload (cl_hz_test_mode)"
                checked={config.cl_hz_test_mode}
                onChange={(v) => onUpdate('cl_hz_test_mode', v)}
              />
              <BindRow bindIndex={8} currentKey={binds[8]} onBind={onBind} />

              <div className="rounded-lg border border-white/8 bg-[#161824] p-2.5">
                <div className="mb-2 flex items-center justify-between text-[11px]">
                  <span className="font-mono uppercase text-[#9b9fb5]">
                    {tasStatus.state === 'recording'
                      ? 'Recording…'
                      : tasStatus.state === 'playing'
                        ? 'Playing…'
                        : 'Ready'}
                  </span>
                  <span className="font-mono text-[#0de0ff]">
                    {tasStatus.state === 'playing'
                      ? `${tasStatus.playIndex} / ${tasStatus.frames}`
                      : `${tasStatus.frames} / ${tasStatus.maxFrames} ticks`}
                  </span>
                </div>
                <div className="grid grid-cols-3 gap-1.5">
                  <button
                    type="button"
                    onClick={onTasRecord}
                    className="flex items-center justify-center gap-1 rounded bg-[#3b1c26] py-1.5 text-[11px] font-medium text-[#ff8fa3] hover:bg-[#522432]"
                  >
                    <Circle className="h-3 w-3 fill-current" />
                    Rec
                  </button>
                  <button
                    type="button"
                    onClick={onTasPlay}
                    className="flex items-center justify-center gap-1 rounded bg-[#18382b] py-1.5 text-[11px] font-medium text-[#6effb0] hover:bg-[#224f3c]"
                  >
                    <Play className="h-3 w-3 fill-current" />
                    Play
                  </button>
                  <button
                    type="button"
                    onClick={onTasStop}
                    className="flex items-center justify-center gap-1 rounded bg-[#252838] py-1.5 text-[11px] font-medium text-[#d6d8e6] hover:bg-[#32364c]"
                  >
                    <Square className="h-3 w-3 fill-current" />
                    Stop
                  </button>
                </div>
              </div>

              <div className="space-y-1.5">
                <BindRow bindIndex={9} currentKey={binds[9]} onBind={onBind} />
                <BindRow bindIndex={10} currentKey={binds[10]} onBind={onBind} />
                <BindRow bindIndex={11} currentKey={binds[11]} onBind={onBind} />
              </div>
              <p className="rounded-lg bg-[#161824] p-2.5 text-[10.5px] leading-relaxed text-[#8b90a6]">
                Records up to 60 seconds (3,000 ticks @ 50Hz) of sandbox input in memory.
              </p>
            </>
          )}

          {hzTab === 'misc' && (
            <>
              <div className="text-[13px] font-semibold text-white">Movement</div>
              <SwitchRow
                label="Auto Aled"
                description="Tracks teammate exiting the freeze wall and pulses hammer in range"
                checked={config.cl_auto_aled}
                onChange={(v) => onUpdate('cl_auto_aled', v)}
              />
              <BindRow bindIndex={4} currentKey={binds[4]} onBind={onBind} />
              <SwitchRow
                label="PixelWalk"
                description="One left/right tap queues exactly one 1-tick step"
                checked={config.cl_pixel_walk}
                onChange={(v) => onUpdate('cl_pixel_walk', v)}
              />
              <BindRow bindIndex={2} currentKey={binds[2]} onBind={onBind} />

              <div className="pt-1 text-[13px] font-semibold text-white">Trajectory preview</div>
              <SwitchRow
                label="Show run and jump path"
                description="Simulated 32-tick movement path (cl_hz_trajectory)"
                checked={config.cl_hz_trajectory}
                onChange={(v) => onUpdate('cl_hz_trajectory', v)}
              />
              <BindRow bindIndex={6} currentKey={binds[6]} onBind={onBind} />
              <SwitchRow
                label="Show grenade path"
                description="Collision-limited parabolic arc (cl_hz_grenade_trajectory)"
                checked={config.cl_hz_grenade_trajectory}
                onChange={(v) => onUpdate('cl_hz_grenade_trajectory', v)}
              />
              <BindRow bindIndex={7} currentKey={binds[7]} onBind={onBind} />
              <p className="rounded-lg bg-[#161824] p-2.5 text-[10.5px] leading-relaxed text-[#8b90a6]">
                Null Movement, Balancebot, and Auto Pseudofly are not implemented in this DDNet
                build.
              </p>
            </>
          )}

          {hzTab === 'visuals' && (
            <>
              {/* 7 Visuals sub-tabs from apply-freeze-effect-combos-hook.ps1 */}
              <div className="grid grid-cols-4 gap-1 rounded-lg bg-[#0d0e16] p-1">
                {VISUAL_SUBTABS.map((name, idx) => (
                  <button
                    key={name}
                    type="button"
                    onClick={() => setVisualSubTab(idx)}
                    className={`rounded px-1.5 py-1 text-[10.5px] font-medium transition-colors ${
                      visualSubTab === idx
                        ? 'bg-[#7a38f2] text-white'
                        : 'text-[#9296ac] hover:bg-[#1a1d2b] hover:text-white'
                    }`}
                  >
                    {name}
                  </button>
                ))}
              </div>

              {visualSubTab === 0 && (
                <div className="space-y-2">
                  <SwitchRow
                    label="Enable Neon Outlines"
                    description="Chamfered 8-point frames around visible players"
                    checked={config.cl_s1ndrom_visual_outline}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_outline', v)}
                  />
                  <ColorRow
                    label="Outline color"
                    value={config.cl_s1ndrom_visual_outline_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_outline_color', v)}
                  />
                  <SliderRow
                    label="Outline opacity"
                    value={config.cl_s1ndrom_visual_outline_opacity}
                    min={0}
                    max={100}
                    unit="%"
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_outline_opacity', v)}
                  />
                  <SliderRow
                    label="Outline thickness"
                    value={config.cl_s1ndrom_visual_outline_thickness}
                    min={1}
                    max={12}
                    unit="px"
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_outline_thickness', v)}
                  />
                  <BindRow bindIndex={12} currentKey={binds[12]} onBind={onBind} />
                </div>
              )}

              {visualSubTab === 1 && (
                <div className="space-y-2">
                  <SwitchRow
                    label="Enable Pulsing Halo"
                    description="48-segment animated neon rings around visible players"
                    checked={config.cl_s1ndrom_visual_halo}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_halo', v)}
                  />
                  <ColorRow
                    label="Halo color"
                    value={config.cl_s1ndrom_visual_halo_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_halo_color', v)}
                  />
                  <SliderRow
                    label="Halo opacity"
                    value={config.cl_s1ndrom_visual_halo_opacity}
                    min={0}
                    max={100}
                    unit="%"
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_halo_opacity', v)}
                  />
                  <SliderRow
                    label="Halo thickness"
                    value={config.cl_s1ndrom_visual_halo_thickness}
                    min={1}
                    max={12}
                    unit="px"
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_halo_thickness', v)}
                  />
                  <BindRow bindIndex={13} currentKey={binds[13]} onBind={onBind} />
                </div>
              )}

              {visualSubTab === 2 && (
                <div className="space-y-2">
                  <SwitchRow
                    label="Enable Tracer Lines"
                    description="Layered glow lines from your tee to visible players"
                    checked={config.cl_s1ndrom_visual_tracers}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_tracers', v)}
                  />
                  <ColorRow
                    label="Tracer color"
                    value={config.cl_s1ndrom_visual_tracer_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_tracer_color', v)}
                  />
                  <SliderRow
                    label="Tracer opacity"
                    value={config.cl_s1ndrom_visual_tracer_opacity}
                    min={0}
                    max={100}
                    unit="%"
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_tracer_opacity', v)}
                  />
                  <SliderRow
                    label="Tracer thickness"
                    value={config.cl_s1ndrom_visual_tracer_thickness}
                    min={1}
                    max={12}
                    unit="px"
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_tracer_thickness', v)}
                  />
                  <BindRow bindIndex={14} currentKey={binds[14]} onBind={onBind} />
                </div>
              )}

              {visualSubTab === 3 && (
                <div className="space-y-2">
                  <p className="text-[10.5px] text-[#8b90a6]">
                    Dedicated player colors override the individual effect colors.
                  </p>
                  <SwitchRow
                    label="Highlight Dummy"
                    checked={config.cl_s1ndrom_visual_highlight_dummy}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_highlight_dummy', v)}
                  />
                  <ColorRow
                    label="Dummy color"
                    value={config.cl_s1ndrom_visual_dummy_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_dummy_color', v)}
                  />
                  <SwitchRow
                    label="Highlight Friends"
                    checked={config.cl_s1ndrom_visual_highlight_friends}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_highlight_friends', v)}
                  />
                  <ColorRow
                    label="Friends color"
                    value={config.cl_s1ndrom_visual_friends_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_friends_color', v)}
                  />
                  <SwitchRow
                    label="Highlight Marked Enemies"
                    checked={config.cl_s1ndrom_visual_highlight_foes}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_highlight_foes', v)}
                  />
                  <ColorRow
                    label="Marked enemies color"
                    value={config.cl_s1ndrom_visual_foes_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_foes_color', v)}
                  />
                </div>
              )}

              {visualSubTab === 4 && (
                <div className="space-y-2">
                  <p className="text-[10.5px] text-[#8b90a6]">
                    Only the outer contour of connected zones is drawn — no internal tile grids.
                  </p>
                  <SwitchRow
                    label="Freeze edge stripe"
                    checked={config.cl_s1ndrom_visual_freeze_tiles}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_tiles', v)}
                  />
                  <ColorRow
                    label="Freeze stripe color"
                    value={config.cl_s1ndrom_visual_freeze_tiles_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_tiles_color', v)}
                  />
                  <BindRow bindIndex={15} currentKey={binds[15]} onBind={onBind} />

                  <SwitchRow
                    label="Deep freeze edge stripe"
                    checked={config.cl_s1ndrom_visual_deep_freeze_tiles}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_deep_freeze_tiles', v)}
                  />
                  <ColorRow
                    label="Deep freeze stripe color"
                    value={config.cl_s1ndrom_visual_deep_freeze_tiles_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_deep_freeze_tiles_color', v)}
                  />
                  <BindRow bindIndex={16} currentKey={binds[16]} onBind={onBind} />

                  <SwitchRow
                    label="Teleport edge stripe"
                    checked={config.cl_s1ndrom_visual_teleport_tiles}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_teleport_tiles', v)}
                  />
                  <ColorRow
                    label="Teleport stripe color"
                    value={config.cl_s1ndrom_visual_teleport_tiles_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_visual_teleport_tiles_color', v)}
                  />
                  <BindRow bindIndex={17} currentKey={binds[17]} onBind={onBind} />
                </div>
              )}

              {visualSubTab === 5 && (
                <div className="space-y-2">
                  {/* Live FX preview triggers */}
                  <div className="grid grid-cols-2 gap-1.5">
                    <button
                      type="button"
                      onClick={onTriggerFreezeFx}
                      className="flex items-center justify-center gap-1.5 rounded-lg bg-[#7a38f2] py-2 text-[11.5px] font-semibold text-white hover:bg-[#8c4eff]"
                    >
                      <Zap className="h-3.5 w-3.5" />
                      Trigger Freeze FX
                    </button>
                    <button
                      type="button"
                      onClick={onToggleHoldFreeze}
                      className="rounded-lg border border-white/10 bg-[#1e2130] py-2 text-[11px] font-medium text-[#d6d8e6] hover:bg-[#2a2e42]"
                    >
                      Toggle Frozen State
                    </button>
                  </div>

                  {/* Effects / Colors sub-tabs */}
                  <div className="grid grid-cols-2 gap-1 rounded-lg bg-[#0d0e16] p-1">
                    {['Effects', 'Colors'].map((t, idx) => (
                      <button
                        key={t}
                        type="button"
                        onClick={() => setFreezeFxSubTab(idx)}
                        className={`rounded py-1 text-[11px] font-medium ${
                          freezeFxSubTab === idx
                            ? 'bg-[#2a2d42] text-white'
                            : 'text-[#8b90a6] hover:text-white'
                        }`}
                      >
                        {t}
                      </button>
                    ))}
                  </div>

                  {freezeFxSubTab === 0 ? (
                    <div className="space-y-1.5">
                      <SwitchRow
                        label="Lightning strike"
                        description="Branching bolt hits your tee when freeze starts"
                        checked={config.cl_s1ndrom_visual_freeze_lightning}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_lightning', v)}
                      />
                      <SwitchRow
                        label="Ice shards"
                        description="Fragments burst outward on freeze entry"
                        checked={config.cl_s1ndrom_visual_freeze_shards}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shards', v)}
                      />
                      <SwitchRow
                        label="Ground cracks"
                        description="Cracks spread beneath your tee"
                        checked={config.cl_s1ndrom_visual_freeze_cracks}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_cracks', v)}
                      />
                      <SwitchRow
                        label="Electric aura"
                        description="Animated arcs surround your tee while frozen"
                        checked={config.cl_s1ndrom_visual_freeze_aura}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_aura', v)}
                      />
                      <SwitchRow
                        label="Crystal shell"
                        description="Faceted ice wireframe while frozen"
                        checked={config.cl_s1ndrom_visual_freeze_shell}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shell', v)}
                      />
                      <SwitchRow
                        label="Ice wave"
                        description="Expanding ellipse pulses outward on entry"
                        checked={config.cl_s1ndrom_visual_freeze_wave}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_wave', v)}
                      />
                      <SliderRow
                        label="Lightning brightness"
                        value={config.cl_s1ndrom_visual_freeze_lightning_intensity}
                        min={10}
                        max={100}
                        unit="%"
                        onChange={(v) =>
                          onUpdate('cl_s1ndrom_visual_freeze_lightning_intensity', v)
                        }
                      />
                      <SliderRow
                        label="Entry effect duration"
                        value={config.cl_s1ndrom_visual_freeze_lightning_duration}
                        min={150}
                        max={1200}
                        unit="ms"
                        onChange={(v) =>
                          onUpdate('cl_s1ndrom_visual_freeze_lightning_duration', v)
                        }
                      />
                    </div>
                  ) : (
                    <div className="space-y-1.5">
                      <ColorRow
                        label="Lightning color"
                        value={config.cl_s1ndrom_visual_freeze_lightning_color}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_lightning_color', v)}
                      />
                      <ColorRow
                        label="Ice shards color"
                        value={config.cl_s1ndrom_visual_freeze_shards_color}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shards_color', v)}
                      />
                      <ColorRow
                        label="Ground cracks color"
                        value={config.cl_s1ndrom_visual_freeze_cracks_color}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_cracks_color', v)}
                      />
                      <ColorRow
                        label="Electric aura color"
                        value={config.cl_s1ndrom_visual_freeze_aura_color}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_aura_color', v)}
                      />
                      <ColorRow
                        label="Crystal shell color"
                        value={config.cl_s1ndrom_visual_freeze_shell_color}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_shell_color', v)}
                      />
                      <ColorRow
                        label="Ice wave color"
                        value={config.cl_s1ndrom_visual_freeze_wave_color}
                        onChange={(v) => onUpdate('cl_s1ndrom_visual_freeze_wave_color', v)}
                      />
                    </div>
                  )}
                </div>
              )}

              {visualSubTab === 6 && (
                <div className="space-y-2">
                  <p className="text-[10.5px] text-[#8b90a6]">
                    Watch the Dummy hook the ceiling in real time, or hold Shift / Right-Click.
                  </p>
                  <div className="grid grid-cols-3 gap-1 rounded-lg bg-[#0d0e16] p-1">
                    {(['Classic', 'Lightning', 'Vine'] as const).map((styleName, idx) => (
                      <button
                        key={styleName}
                        type="button"
                        onClick={() => onUpdate('cl_s1ndrom_hook_fx_style', idx as 0 | 1 | 2)}
                        className={`rounded py-1.5 text-[11px] font-medium ${
                          config.cl_s1ndrom_hook_fx_style === idx
                            ? 'bg-[#7a38f2] text-white'
                            : 'text-[#8b90a6] hover:text-white'
                        }`}
                      >
                        {styleName}
                      </button>
                    ))}
                  </div>
                  <ColorRow
                    label="Hook color"
                    value={config.cl_s1ndrom_hook_fx_color}
                    onChange={(v) => onUpdate('cl_s1ndrom_hook_fx_color', v)}
                  />
                  <SliderRow
                    label="Hook thickness"
                    value={config.cl_s1ndrom_hook_fx_thickness}
                    min={1}
                    max={12}
                    unit="px"
                    onChange={(v) => onUpdate('cl_s1ndrom_hook_fx_thickness', v)}
                  />
                  <SliderRow
                    label="Hook opacity"
                    value={config.cl_s1ndrom_hook_fx_opacity}
                    min={10}
                    max={100}
                    unit="%"
                    onChange={(v) => onUpdate('cl_s1ndrom_hook_fx_opacity', v)}
                  />
                </div>
              )}
            </>
          )}

          {hzTab === 'fly' && (
            <div className="space-y-2.5">
              <div className="text-[13px] font-semibold text-white">Fly Helper</div>
              <p className="rounded-lg bg-[#161824] p-3 text-[11.5px] leading-relaxed text-[#9fa4ba]">
                Fly Helper automation is not implemented in S1ndrom DDNet 20.3. The trajectory
                preview in the Misc tab is visual only and does not generate movement input.
              </p>
            </div>
          )}

          {hzTab === 'dummy' && (
            <div className="space-y-2.5">
              <div className="text-[13px] font-semibold text-white">Dummy</div>
              <SliderRow
                label="Dummy hammer interval"
                value={config.cl_s1ndrom_dummy_hammer_interval}
                min={1}
                max={25}
                unit=" ticks"
                onChange={(v) => onUpdate('cl_s1ndrom_dummy_hammer_interval', v)}
              />
              <button
                type="button"
                onClick={onTriggerDummyHammer}
                className="w-full rounded-lg border border-white/10 bg-[#1e2130] py-2 text-[11.5px] font-medium text-[#e4e6f2] hover:bg-[#292d42]"
              >
                Pulse Dummy Hammer
              </button>
              <BindRow bindIndex={5} currentKey={binds[5]} onBind={onBind} />
              <p className="rounded-lg bg-[#161824] p-2.5 text-[10.5px] leading-relaxed text-[#8b90a6]">
                The assigned key is manual; the DDNet server still enforces its hammer hit cooldown.
              </p>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
