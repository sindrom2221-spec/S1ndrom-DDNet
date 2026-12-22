export interface S1ndromConfig {
  // Aim / Hook Aim
  cl_hook_aim: boolean;
  cl_hook_aim_show_fov: boolean;
  cl_hook_aim_fov: number; // 5..180 deg

  // Avoid Freeze
  cl_avoid_freeze: boolean;
  cl_hz_avoid_lookahead: number; // 1..20 ticks

  // Movement & Assists
  cl_pixel_walk: boolean;
  cl_auto_aled: boolean;
  cl_s1ndrom_dummy_hammer_interval: number; // 1..25 ticks

  // Trajectories & Test Mode
  cl_hz_trajectory: boolean;
  cl_hz_grenade_trajectory: boolean;
  cl_hz_test_mode: boolean; // session-only, resets on reload

  // Global New Year Festive Theme (HZ -> Theme tab)
  cl_hz_festive: boolean;
  cl_hz_festive_global: boolean;
  cl_hz_festive_palette: 0 | 1 | 2 | 3; // 0 Ruby & Gold, 1 Ice Aurora, 2 Emerald Pine, 3 Violet Frost
  cl_hz_festive_snow: boolean;
  cl_hz_festive_topbar: boolean;
  cl_hz_festive_glow: boolean;
  cl_hz_festive_intensity: number; // 30..100 %

  // Player Visuals — Outline
  cl_s1ndrom_visual_outline: boolean;
  cl_s1ndrom_visual_outline_color: string;
  cl_s1ndrom_visual_outline_opacity: number; // 0..100
  cl_s1ndrom_visual_outline_thickness: number; // 1..12 px

  // Player Visuals — Halo
  cl_s1ndrom_visual_halo: boolean;
  cl_s1ndrom_visual_halo_color: string;
  cl_s1ndrom_visual_halo_opacity: number; // 0..100
  cl_s1ndrom_visual_halo_thickness: number; // 1..12 px

  // Player Visuals — Tracers
  cl_s1ndrom_visual_tracers: boolean;
  cl_s1ndrom_visual_tracer_color: string;
  cl_s1ndrom_visual_tracer_opacity: number; // 0..100
  cl_s1ndrom_visual_tracer_thickness: number; // 1..12 px

  // Player Category Overrides
  cl_s1ndrom_visual_highlight_dummy: boolean;
  cl_s1ndrom_visual_dummy_color: string;
  cl_s1ndrom_visual_highlight_friends: boolean;
  cl_s1ndrom_visual_friends_color: string;
  cl_s1ndrom_visual_highlight_foes: boolean;
  cl_s1ndrom_visual_foes_color: string;

  // Map Tile Outer-Edge Stripes
  cl_s1ndrom_visual_freeze_tiles: boolean;
  cl_s1ndrom_visual_freeze_tiles_color: string;
  cl_s1ndrom_visual_deep_freeze_tiles: boolean;
  cl_s1ndrom_visual_deep_freeze_tiles_color: string;
  cl_s1ndrom_visual_teleport_tiles: boolean;
  cl_s1ndrom_visual_teleport_tiles_color: string;

  // Freeze FX (independently combinable)
  cl_s1ndrom_visual_freeze_lightning: boolean;
  cl_s1ndrom_visual_freeze_lightning_color: string;
  cl_s1ndrom_visual_freeze_lightning_intensity: number; // 10..100
  cl_s1ndrom_visual_freeze_lightning_duration: number; // 150..1200 ms

  cl_s1ndrom_visual_freeze_shards: boolean;
  cl_s1ndrom_visual_freeze_shards_color: string;
  cl_s1ndrom_visual_freeze_cracks: boolean;
  cl_s1ndrom_visual_freeze_cracks_color: string;
  cl_s1ndrom_visual_freeze_aura: boolean;
  cl_s1ndrom_visual_freeze_aura_color: string;
  cl_s1ndrom_visual_freeze_shell: boolean;
  cl_s1ndrom_visual_freeze_shell_color: string;
  cl_s1ndrom_visual_freeze_wave: boolean;
  cl_s1ndrom_visual_freeze_wave_color: string;

  // Hook FX
  cl_s1ndrom_hook_fx_style: 0 | 1 | 2; // 0 classic, 1 lightning, 2 vine
  cl_s1ndrom_hook_fx_color: string;
  cl_s1ndrom_hook_fx_thickness: number; // 1..12 px
  cl_s1ndrom_hook_fx_opacity: number; // 10..100 %

  // Legacy DDNet Aim practice panel (menus_settings_aim.cpp)
  cl_aim_practice_enabled: boolean;
  cl_aim_practice_bots: boolean;
  cl_aim_practice_smooth: number; // 0..100
  cl_aim_practice_fov: number; // 30..500
  cl_aim_practice_target_priority: 0 | 1; // 0 nearest, 1 nearest to cursor
  cl_aim_practice_target_lock: boolean;
  cl_aim_practice_show_fov: boolean;
  cl_aim_practice_show_target: boolean;
  cl_aim_practice_crosshair: boolean;
}

export const DEFAULT_CONFIG: S1ndromConfig = {
  cl_hook_aim: true,
  cl_hook_aim_show_fov: true,
  cl_hook_aim_fov: 48,

  cl_avoid_freeze: true,
  cl_hz_avoid_lookahead: 3,

  cl_pixel_walk: false,
  cl_auto_aled: true,
  cl_s1ndrom_dummy_hammer_interval: 1,

  cl_hz_trajectory: true,
  cl_hz_grenade_trajectory: true,
  cl_hz_test_mode: false,

  cl_hz_festive: true,
  cl_hz_festive_global: true,
  cl_hz_festive_palette: 0,
  cl_hz_festive_snow: true,
  cl_hz_festive_topbar: true,
  cl_hz_festive_glow: true,
  cl_hz_festive_intensity: 85,

  // Exact defaults from apply-visuals-customization.ps1 ColorRGBA values
  cl_s1ndrom_visual_outline: true,
  cl_s1ndrom_visual_outline_color: '#0de0ff',
  cl_s1ndrom_visual_outline_opacity: 100,
  cl_s1ndrom_visual_outline_thickness: 4,

  cl_s1ndrom_visual_halo: true,
  cl_s1ndrom_visual_halo_color: '#b338ff',
  cl_s1ndrom_visual_halo_opacity: 100,
  cl_s1ndrom_visual_halo_thickness: 4,

  cl_s1ndrom_visual_tracers: false,
  cl_s1ndrom_visual_tracer_color: '#ff479e',
  cl_s1ndrom_visual_tracer_opacity: 100,
  cl_s1ndrom_visual_tracer_thickness: 3,

  cl_s1ndrom_visual_highlight_dummy: true,
  cl_s1ndrom_visual_dummy_color: '#ab40ff',
  cl_s1ndrom_visual_highlight_friends: true,
  cl_s1ndrom_visual_friends_color: '#1fff80',
  cl_s1ndrom_visual_highlight_foes: true,
  cl_s1ndrom_visual_foes_color: '#ff1f2e',

  // Exact defaults from apply-map-tile-highlights.ps1
  cl_s1ndrom_visual_freeze_tiles: true,
  cl_s1ndrom_visual_freeze_tiles_color: '#0de0ff',
  cl_s1ndrom_visual_deep_freeze_tiles: true,
  cl_s1ndrom_visual_deep_freeze_tiles_color: '#b338ff',
  cl_s1ndrom_visual_teleport_tiles: true,
  cl_s1ndrom_visual_teleport_tiles_color: '#ffb314',

  // Exact defaults from apply-freeze-lightning.ps1 and apply-freeze-effect-combos-hook.ps1
  cl_s1ndrom_visual_freeze_lightning: true,
  cl_s1ndrom_visual_freeze_lightning_color: '#ffd11f',
  cl_s1ndrom_visual_freeze_lightning_intensity: 100,
  cl_s1ndrom_visual_freeze_lightning_duration: 550,

  cl_s1ndrom_visual_freeze_shards: true,
  cl_s1ndrom_visual_freeze_shards_color: '#57b8ff',
  cl_s1ndrom_visual_freeze_cracks: true,
  cl_s1ndrom_visual_freeze_cracks_color: '#2e7aeb',
  cl_s1ndrom_visual_freeze_aura: false,
  cl_s1ndrom_visual_freeze_aura_color: '#ffc71f',
  cl_s1ndrom_visual_freeze_shell: false,
  cl_s1ndrom_visual_freeze_shell_color: '#5ce0ff',
  cl_s1ndrom_visual_freeze_wave: true,
  cl_s1ndrom_visual_freeze_wave_color: '#ffb31a',

  // Hook FX
  cl_s1ndrom_hook_fx_style: 1,
  cl_s1ndrom_hook_fx_color: '#0de0ff',
  cl_s1ndrom_hook_fx_thickness: 4,
  cl_s1ndrom_hook_fx_opacity: 100,

  // DDNet Aim local practice defaults
  cl_aim_practice_enabled: false,
  cl_aim_practice_bots: true,
  cl_aim_practice_smooth: 70,
  cl_aim_practice_fov: 200,
  cl_aim_practice_target_priority: 0,
  cl_aim_practice_target_lock: false,
  cl_aim_practice_show_fov: true,
  cl_aim_practice_show_target: true,
  cl_aim_practice_crosshair: true,
};

export interface BindDefinition {
  index: number;
  label: string;
  command: string;
}

// Exact 18 bindable commands from menus_settings_s1ndrom.cpp / menus_settings_hz.cpp
export const S1NDROM_BINDS: BindDefinition[] = [
  { index: 0, label: 'Hook Aim bind', command: 'toggle cl_hook_aim' },
  { index: 1, label: 'FOV display bind', command: 'toggle cl_hook_aim_show_fov' },
  { index: 2, label: 'PixelWalk bind', command: 'toggle cl_pixel_walk' },
  { index: 3, label: 'Avoid Freeze bind', command: 'toggle cl_avoid_freeze' },
  { index: 4, label: 'Auto Aled bind', command: 'toggle cl_auto_aled' },
  { index: 5, label: 'Dummy fast hammer bind', command: '+toggle cl_dummy_hammer 1 0' },
  { index: 6, label: 'Movement path bind', command: 'toggle cl_hz_trajectory' },
  { index: 7, label: 'Grenade path bind', command: 'toggle cl_hz_grenade_trajectory' },
  { index: 8, label: 'Test mode bind', command: 'toggle cl_hz_test_mode' },
  { index: 9, label: 'Start recording', command: 'hz_tas_record' },
  { index: 10, label: 'Play recording', command: 'hz_tas_play' },
  { index: 11, label: 'Stop TAS', command: 'hz_tas_stop' },
  { index: 12, label: 'Outline bind', command: 'toggle cl_s1ndrom_visual_outline' },
  { index: 13, label: 'Halo bind', command: 'toggle cl_s1ndrom_visual_halo' },
  { index: 14, label: 'Tracer bind', command: 'toggle cl_s1ndrom_visual_tracers' },
  { index: 15, label: 'Freeze tile bind', command: 'toggle cl_s1ndrom_visual_freeze_tiles' },
  { index: 16, label: 'Deep freeze bind', command: 'toggle cl_s1ndrom_visual_deep_freeze_tiles' },
  { index: 17, label: 'Teleport bind', command: 'toggle cl_s1ndrom_visual_teleport_tiles' },
];

export type KeyBindsMap = Record<number, string>;

export const DEFAULT_BINDS: KeyBindsMap = {
  2: 'p',
  3: 'v',
  6: 't',
  7: 'g',
  9: 'r',
  10: 'f',
  11: 'x',
  14: 'l',
};

const STORAGE_CONFIG_KEY = 's1ndrom_ddnet_config_v1';
const STORAGE_BINDS_KEY = 's1ndrom_ddnet_binds_v1';

export function loadConfig(): S1ndromConfig {
  try {
    const raw = localStorage.getItem(STORAGE_CONFIG_KEY);
    if (!raw) return { ...DEFAULT_CONFIG };
    const parsed = JSON.parse(raw) as Partial<S1ndromConfig>;
    // Match DDNet repo behavior: cl_hz_test_mode always resets on reload
    return { ...DEFAULT_CONFIG, ...parsed, cl_hz_test_mode: false };
  } catch {
    return { ...DEFAULT_CONFIG };
  }
}

export function saveConfig(cfg: S1ndromConfig): void {
  try {
    const toSave = { ...cfg, cl_hz_test_mode: false };
    localStorage.setItem(STORAGE_CONFIG_KEY, JSON.stringify(toSave));
  } catch {
    // ignore storage errors
  }
}

export function loadBinds(): KeyBindsMap {
  try {
    const raw = localStorage.getItem(STORAGE_BINDS_KEY);
    if (!raw) return { ...DEFAULT_BINDS };
    return { ...DEFAULT_BINDS, ...(JSON.parse(raw) as KeyBindsMap) };
  } catch {
    return { ...DEFAULT_BINDS };
  }
}

export function saveBinds(binds: KeyBindsMap): void {
  try {
    localStorage.setItem(STORAGE_BINDS_KEY, JSON.stringify(binds));
  } catch {
    // ignore storage errors
  }
}

/** Convert #rrggbb hex color into DDNet packed HSLA integer (24-bit H<<16 | S<<8 | L). */
export function hexToDdnetHsla(hex: string): number {
  const clean = hex.replace('#', '');
  const r = parseInt(clean.slice(0, 2), 16) / 255;
  const g = parseInt(clean.slice(2, 4), 16) / 255;
  const b = parseInt(clean.slice(4, 6), 16) / 255;

  const max = Math.max(r, g, b);
  const min = Math.min(r, g, b);
  let h = 0;
  let s = 0;
  const l = (max + min) / 2;

  if (max !== min) {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    switch (max) {
      case r:
        h = (g - b) / d + (g < b ? 6 : 0);
        break;
      case g:
        h = (b - r) / d + 2;
        break;
      case b:
        h = (r - g) / d + 4;
        break;
    }
    h /= 6;
  }

  const hi = Math.round(h * 255) & 0xff;
  const si = Math.round(s * 255) & 0xff;
  const li = Math.round(l * 255) & 0xff;
  return (hi << 16) | (si << 8) | li;
}

export function hexToRgba(hex: string, alpha: number): string {
  const clean = hex.replace('#', '');
  const r = parseInt(clean.slice(0, 2), 16) || 0;
  const g = parseInt(clean.slice(2, 4), 16) || 0;
  const b = parseInt(clean.slice(4, 6), 16) || 0;
  return `rgba(${r}, ${g}, ${b}, ${Math.max(0, Math.min(1, alpha))})`;
}

export function generateAutoexecCfg(cfg: S1ndromConfig, binds: KeyBindsMap): string {
  const b = (v: boolean) => (v ? 1 : 0);
  const lines: string[] = [
    '# S1ndrom DDNet 20.3 Configuration (exported from S1ndrom DDNet Studio)',
    '# Note: cl_hz_test_mode is session-only and intentionally omitted from persistent save.',
    '',
    '# HZ Aim & Movement',
    `cl_hook_aim ${b(cfg.cl_hook_aim)}`,
    `cl_hook_aim_show_fov ${b(cfg.cl_hook_aim_show_fov)}`,
    `cl_hook_aim_fov ${cfg.cl_hook_aim_fov}`,
    `cl_avoid_freeze ${b(cfg.cl_avoid_freeze)}`,
    `cl_hz_avoid_lookahead ${cfg.cl_hz_avoid_lookahead}`,
    `cl_pixel_walk ${b(cfg.cl_pixel_walk)}`,
    `cl_auto_aled ${b(cfg.cl_auto_aled)}`,
    `cl_s1ndrom_dummy_hammer_interval ${cfg.cl_s1ndrom_dummy_hammer_interval}`,
    `cl_hz_trajectory ${b(cfg.cl_hz_trajectory)}`,
    `cl_hz_grenade_trajectory ${b(cfg.cl_hz_grenade_trajectory)}`,
    '',
    '# HZ Global New Year Theme',
    `cl_hz_festive ${b(cfg.cl_hz_festive)}`,
    `cl_hz_festive_global ${b(cfg.cl_hz_festive_global)}`,
    `cl_hz_festive_palette ${cfg.cl_hz_festive_palette}`,
    `cl_hz_festive_snow ${b(cfg.cl_hz_festive_snow)}`,
    `cl_hz_festive_topbar ${b(cfg.cl_hz_festive_topbar)}`,
    `cl_hz_festive_glow ${b(cfg.cl_hz_festive_glow)}`,
    `cl_hz_festive_intensity ${cfg.cl_hz_festive_intensity}`,
    '',
    '# Visuals — Outline / Halo / Tracers',
    `cl_s1ndrom_visual_outline ${b(cfg.cl_s1ndrom_visual_outline)}`,
    `cl_s1ndrom_visual_outline_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_outline_color)}`,
    `cl_s1ndrom_visual_outline_opacity ${cfg.cl_s1ndrom_visual_outline_opacity}`,
    `cl_s1ndrom_visual_outline_thickness ${cfg.cl_s1ndrom_visual_outline_thickness}`,
    `cl_s1ndrom_visual_halo ${b(cfg.cl_s1ndrom_visual_halo)}`,
    `cl_s1ndrom_visual_halo_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_halo_color)}`,
    `cl_s1ndrom_visual_halo_opacity ${cfg.cl_s1ndrom_visual_halo_opacity}`,
    `cl_s1ndrom_visual_halo_thickness ${cfg.cl_s1ndrom_visual_halo_thickness}`,
    `cl_s1ndrom_visual_tracers ${b(cfg.cl_s1ndrom_visual_tracers)}`,
    `cl_s1ndrom_visual_tracer_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_tracer_color)}`,
    `cl_s1ndrom_visual_tracer_opacity ${cfg.cl_s1ndrom_visual_tracer_opacity}`,
    `cl_s1ndrom_visual_tracer_thickness ${cfg.cl_s1ndrom_visual_tracer_thickness}`,
    '',
    '# Visuals — Player Category Colors',
    `cl_s1ndrom_visual_highlight_dummy ${b(cfg.cl_s1ndrom_visual_highlight_dummy)}`,
    `cl_s1ndrom_visual_dummy_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_dummy_color)}`,
    `cl_s1ndrom_visual_highlight_friends ${b(cfg.cl_s1ndrom_visual_highlight_friends)}`,
    `cl_s1ndrom_visual_friends_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_friends_color)}`,
    `cl_s1ndrom_visual_highlight_foes ${b(cfg.cl_s1ndrom_visual_highlight_foes)}`,
    `cl_s1ndrom_visual_foes_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_foes_color)}`,
    '',
    '# Visuals — Map Tile Edge Stripes',
    `cl_s1ndrom_visual_freeze_tiles ${b(cfg.cl_s1ndrom_visual_freeze_tiles)}`,
    `cl_s1ndrom_visual_freeze_tiles_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_tiles_color)}`,
    `cl_s1ndrom_visual_deep_freeze_tiles ${b(cfg.cl_s1ndrom_visual_deep_freeze_tiles)}`,
    `cl_s1ndrom_visual_deep_freeze_tiles_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_deep_freeze_tiles_color)}`,
    `cl_s1ndrom_visual_teleport_tiles ${b(cfg.cl_s1ndrom_visual_teleport_tiles)}`,
    `cl_s1ndrom_visual_teleport_tiles_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_teleport_tiles_color)}`,
    '',
    '# Visuals — Freeze FX',
    `cl_s1ndrom_visual_freeze_lightning ${b(cfg.cl_s1ndrom_visual_freeze_lightning)}`,
    `cl_s1ndrom_visual_freeze_lightning_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_lightning_color)}`,
    `cl_s1ndrom_visual_freeze_lightning_intensity ${cfg.cl_s1ndrom_visual_freeze_lightning_intensity}`,
    `cl_s1ndrom_visual_freeze_lightning_duration ${cfg.cl_s1ndrom_visual_freeze_lightning_duration}`,
    `cl_s1ndrom_visual_freeze_shards ${b(cfg.cl_s1ndrom_visual_freeze_shards)}`,
    `cl_s1ndrom_visual_freeze_shards_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_shards_color)}`,
    `cl_s1ndrom_visual_freeze_cracks ${b(cfg.cl_s1ndrom_visual_freeze_cracks)}`,
    `cl_s1ndrom_visual_freeze_cracks_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_cracks_color)}`,
    `cl_s1ndrom_visual_freeze_aura ${b(cfg.cl_s1ndrom_visual_freeze_aura)}`,
    `cl_s1ndrom_visual_freeze_aura_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_aura_color)}`,
    `cl_s1ndrom_visual_freeze_shell ${b(cfg.cl_s1ndrom_visual_freeze_shell)}`,
    `cl_s1ndrom_visual_freeze_shell_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_shell_color)}`,
    `cl_s1ndrom_visual_freeze_wave ${b(cfg.cl_s1ndrom_visual_freeze_wave)}`,
    `cl_s1ndrom_visual_freeze_wave_color ${hexToDdnetHsla(cfg.cl_s1ndrom_visual_freeze_wave_color)}`,
    '',
    '# Visuals — Hook FX',
    `cl_s1ndrom_hook_fx_style ${cfg.cl_s1ndrom_hook_fx_style}`,
    `cl_s1ndrom_hook_fx_color ${hexToDdnetHsla(cfg.cl_s1ndrom_hook_fx_color)}`,
    `cl_s1ndrom_hook_fx_thickness ${cfg.cl_s1ndrom_hook_fx_thickness}`,
    `cl_s1ndrom_hook_fx_opacity ${cfg.cl_s1ndrom_hook_fx_opacity}`,
    '',
    '# Keybinds',
  ];

  for (const def of S1NDROM_BINDS) {
    const key = binds[def.index];
    if (key) {
      lines.push(`bind ${key.toLowerCase()} "${def.command}"`);
    }
  }

  return lines.join('\n');
}
