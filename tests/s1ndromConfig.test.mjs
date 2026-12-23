import test from 'node:test';
import assert from 'node:assert/strict';
import {
  DEFAULT_CONFIG,
  ddnetKeyNameFromCode,
  generateAutoexecCfg,
  hexToDdnetHsla,
  hexToRgba,
  loadBinds,
  normalizeDdnetKeyName,
  sanitizeBinds,
  sanitizeConfig,
} from '../src/config/s1ndromConfig.ts';

function installMemoryStorage(initial = {}) {
  const values = new Map(Object.entries(initial));
  globalThis.localStorage = {
    getItem(key) { return values.has(key) ? values.get(key) : null; },
    setItem(key, value) { values.set(key, String(value)); },
    removeItem(key) { values.delete(key); },
    clear() { values.clear(); },
  };
}

test('config sanitizer clamps numeric settings, validates colors and resets session mode', () => {
  const result = sanitizeConfig({
    cl_hook_aim_fov: 999,
    cl_hz_avoid_lookahead: -4,
    cl_s1ndrom_visual_outline_color: 'not-a-color',
    cl_s1ndrom_visual_halo_color: '#AABBCC',
    cl_hz_test_mode: true,
    cl_pixel_walk: 'yes',
  });

  assert.equal(result.cl_hook_aim_fov, 180);
  assert.equal(result.cl_hz_avoid_lookahead, 1);
  assert.equal(result.cl_s1ndrom_visual_outline_color, DEFAULT_CONFIG.cl_s1ndrom_visual_outline_color);
  assert.equal(result.cl_s1ndrom_visual_halo_color, '#aabbcc');
  assert.equal(result.cl_hz_test_mode, false);
  assert.equal(result.cl_pixel_walk, DEFAULT_CONFIG.cl_pixel_walk);
});

test('saved partial bind maps preserve deliberately cleared defaults', () => {
  installMemoryStorage({ s1ndrom_ddnet_binds_v1: JSON.stringify({ 2: 'p' }) });
  assert.deepEqual(loadBinds(), { 2: 'p' });
});

test('bind sanitizer rejects command injection, unknown slots and duplicate keys', () => {
  const result = sanitizeBinds({ 2: 'p', 3: 'p', 4: 'x"; quit', 500: 'q' });
  assert.deepEqual(result, { 2: 'p' });
});

test('browser physical key codes map to DDNet key names', () => {
  assert.equal(ddnetKeyNameFromCode('KeyQ'), 'q');
  assert.equal(ddnetKeyNameFromCode('ArrowLeft'), 'left');
  assert.equal(ddnetKeyNameFromCode('Space'), 'space');
  assert.equal(ddnetKeyNameFromCode('Enter'), 'return');
  assert.equal(ddnetKeyNameFromCode('Quote'), 'apostrophe');
  assert.equal(ddnetKeyNameFromCode('Unidentified'), null);
  assert.equal(normalizeDdnetKeyName('ArrowUp'), 'up');
});

test('autoexec export includes all Aim settings and only safe key names', () => {
  const output = generateAutoexecCfg(
    { ...DEFAULT_CONFIG, cl_aim_practice_enabled: true, cl_aim_practice_smooth: 35 },
    { 2: 'a"; quit', 3: 'v' },
  );

  assert.match(output, /cl_aim_practice_enabled 1/);
  assert.match(output, /cl_aim_practice_smooth 35/);
  assert.match(output, /cl_aim_practice_crosshair 1/);
  assert.match(output, /bind v "toggle cl_avoid_freeze"/);
  assert.doesNotMatch(output, /quit/);
});

test('invalid color helpers return finite, valid CSS/config output', () => {
  assert.equal(hexToDdnetHsla('bad'), hexToDdnetHsla('#000000'));
  assert.equal(hexToRgba('#zzzzzz', Number.NaN), 'rgba(0, 0, 0, 1)');
});
