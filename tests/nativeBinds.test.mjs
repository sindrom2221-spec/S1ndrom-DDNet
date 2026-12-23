import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const hzMenu = readFileSync(new URL('../overlay/hz/menus_settings_hz_festive.cpp', import.meta.url), 'utf8');
const hzBaseMenu = readFileSync(new URL('../overlay/hz/menus_settings_hz.cpp', import.meta.url), 'utf8');
const hzInstaller = readFileSync(new URL('../overlay/hz/apply-hz-festive.ps1', import.meta.url), 'utf8');
const bindScript = readFileSync(new URL('../overlay/apply-s1ndrom-final-fixes.ps1', import.meta.url), 'utf8');
const studioConfig = readFileSync(new URL('../src/config/s1ndromConfig.ts', import.meta.url), 'utf8');

test('every in-game HZ bind has a unique in-range native reader slot', () => {
  const calls = [...hzMenu.matchAll(/\bBind\((\d+),\s*"([^"]+)",\s*"([^"]+)"\);/g)];
  assert.ok(calls.length >= 20, 'expected the full HZ bind list');
  const indices = calls.map(([, index]) => Number(index));
  assert.ok(indices.every((index) => Number.isInteger(index) && index >= 6 && index <= 30));
  assert.deepEqual([...indices].sort((a, b) => a - b), Array.from({ length: 25 }, (_, i) => i + 6));
  assert.match(hzInstaller, /menus_settings_hz_festive[.]cpp/);
  const baseMenuCalls = [...hzBaseMenu.matchAll(/\\bBind\\((\\d+),\\s*"([^"]+)",\\s*"([^"]+)"\\);/g)];
  const festiveMapping = new Map(calls.map(([, index, , command]) => [command, Number(index)]));
  const baseMapping = new Map(baseMenuCalls.map(([, index, , command]) => [command, Number(index)]));
  assert.deepEqual(festiveMapping, baseMapping, 'festive and standard HZ menus must use identical bind slots');
  assert.equal(new Set(indices).size, indices.length, 'HZ reader slots must not overlap');
  const baseCalls = [...bindScript.matchAll(/DrawBind\((\d+),\s*"[^"]+",\s*"([^"]+)"\);/g)];
  const baseIndices = baseCalls.map(([, index]) => Number(index));
  assert.equal(baseCalls.length, 6, 'expected six S1ndrom main-menu bind rows');
  assert.ok(baseIndices.every((index) => !indices.includes(index)), 'main-menu and HZ reader slots must not collide');
  const commands = calls.map(([, , , command]) => command);
  assert.equal(new Set(commands).size, commands.length, 'each HZ row must own a unique command');
});

test('native bind handler removes stale duplicates and saves assignments', () => {
  assert.match(bindScript, /auto ClearCommandBinds = \[&\]\(const CBindSlot &Keep\)/);
  assert.match(bindScript, /ClearCommandBinds\(EMPTY_BIND_SLOT\)/);
  assert.match(bindScript, /ClearCommandBinds\(Result\.m_Bind\)/);
  assert.match(bindScript, /ConfigManager\(\)->Save\(\)/);
  assert.match(bindScript, /Привязка установлена и сохранена/);
});

test('studio exposes the same command set as the native HZ screen', () => {
  const studioCommands = [...studioConfig.matchAll(/command: '([^']+)'/g)].map(([, command]) => command);
  for (const command of studioCommands) {
    assert.ok(hzMenu.includes(`"${command}"`), `missing native HZ command: ${command}`);
  }
});
