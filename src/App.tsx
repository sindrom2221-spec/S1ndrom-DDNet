import { useCallback, useRef, useState } from 'react';
import {
  DEFAULT_CONFIG,
  KeyBindsMap,
  S1ndromConfig,
  loadBinds,
  loadConfig,
  saveBinds,
  saveConfig,
} from './config/s1ndromConfig';
import { DdnetTabButton } from './components/DdnetWidgets';
import { MenusSettingsHz } from './components/MenusSettingsHz';
import { MenusSettingsS1ndrom } from './components/MenusSettingsS1ndrom';
import { MenusSettingsAim } from './components/MenusSettingsAim';
import {
  AuroraBackdrop,
  CornerChristmasTree,
  CursorFlake,
  CursorFlakeTrail,
  FairyGarland,
  GoldenWindowCorners,
  HangingBauble,
  SnowfallCanvas,
  SparkleBurst,
  SparkleLayer,
  Starfield,
  WindowSnowCap,
  WinterSkyline,
} from './components/FestiveDecor';
import { DdnetExportModal } from './components/DdnetExportModal';
import { DdnetGamePreview } from './components/DdnetGamePreview';

const DDNET_SETTINGS_TABS = [
  'Language',
  'General',
  'Player',
  'Tee',
  'Appearance',
  'Controls',
  'Graphics',
  'Sound',
  'DDNet',
  'Assets',
  'HZ',
] as const;

type OverlayFileView = 'ingame' | 'hz' | 's1ndrom' | 'aim';

export default function App() {
  const [config, setConfig] = useState<S1ndromConfig>(() => loadConfig());
  const [binds, setBinds] = useState<KeyBindsMap>(() => loadBinds());
  const [view, setView] = useState<OverlayFileView>('ingame');
  const [festiveOn, setFestiveOn] = useState(true);
  const [showExport, setShowExport] = useState(false);
  const [bursts, setBursts] = useState<SparkleBurst[]>([]);
  const [cursorFlakes, setCursorFlakes] = useState<CursorFlake[]>([]);
  const burstIdRef = useRef(0);
  const flakeIdRef = useRef(0);
  const lastFlakeTimeRef = useRef(0);

  const handleGlobalClick = useCallback(
    (e: React.MouseEvent<HTMLDivElement>) => {
      if (!festiveOn) return;
      const target = e.target as HTMLElement;
      if (!target.closest('button, label')) return;
      const id = ++burstIdRef.current;
      const burst: SparkleBurst = { id, x: e.clientX, y: e.clientY };
      setBursts((prev) => [...prev.slice(-6), burst]);
      window.setTimeout(() => {
        setBursts((prev) => prev.filter((item) => item.id !== id));
      }, 650);
    },
    [festiveOn]
  );

  const handlePointerMove = useCallback(
    (e: React.PointerEvent<HTMLDivElement>) => {
      if (!festiveOn) return;
      const now = performance.now();
      if (now - lastFlakeTimeRef.current < 85) return;
      lastFlakeTimeRef.current = now;
      const id = ++flakeIdRef.current;
      const flake: CursorFlake = { id, x: e.clientX, y: e.clientY };
      setCursorFlakes((prev) => [...prev.slice(-10), flake]);
      window.setTimeout(() => {
        setCursorFlakes((prev) => prev.filter((item) => item.id !== id));
      }, 700);
    },
    [festiveOn]
  );

  const updateConfig = useCallback(
    <K extends keyof S1ndromConfig>(key: K, value: S1ndromConfig[K]) => {
      setConfig((prev) => {
        const next = { ...prev, [key]: value };
        saveConfig(next);
        return next;
      });
    },
    []
  );

  const handleBind = useCallback((index: number, key: string | null) => {
    setBinds((prev) => {
      const next = { ...prev };
      if (key === null) delete next[index];
      else next[index] = key;
      saveBinds(next);
      return next;
    });
  }, []);

  const handleResetAim = useCallback(() => {
    setConfig((prev) => {
      const next: S1ndromConfig = {
        ...prev,
        cl_aim_practice_enabled: DEFAULT_CONFIG.cl_aim_practice_enabled,
        cl_aim_practice_bots: DEFAULT_CONFIG.cl_aim_practice_bots,
        cl_aim_practice_smooth: DEFAULT_CONFIG.cl_aim_practice_smooth,
        cl_aim_practice_fov: DEFAULT_CONFIG.cl_aim_practice_fov,
        cl_aim_practice_target_priority: DEFAULT_CONFIG.cl_aim_practice_target_priority,
        cl_aim_practice_target_lock: DEFAULT_CONFIG.cl_aim_practice_target_lock,
        cl_aim_practice_show_fov: DEFAULT_CONFIG.cl_aim_practice_show_fov,
        cl_aim_practice_show_target: DEFAULT_CONFIG.cl_aim_practice_show_target,
        cl_aim_practice_crosshair: DEFAULT_CONFIG.cl_aim_practice_crosshair,
      };
      saveConfig(next);
      return next;
    });
  }, []);

  return (
    <div
      onClick={handleGlobalClick}
      onPointerMove={handlePointerMove}
      className="relative flex h-screen w-screen flex-col items-center justify-center overflow-hidden p-4 pt-14"
      style={{
        background:
          'radial-gradient(ellipse at 50% 14%, #15314b 0%, #0b1e33 48%, #050f1c 100%)',
      }}
    >
      {festiveOn && (
        <>
          <AuroraBackdrop />
          <Starfield />
          <WinterSkyline />
          <SnowfallCanvas />
          {/* Top viewport draped garland with velvet red bows */}
          <div className="pointer-events-none fixed left-0 right-0 top-0 z-20 h-[66px]">
            <FairyGarland bulbs={24} swags={4} height={64} className="h-full w-full" />
          </div>
          {/* Multi-layered hanging baubles */}
          <HangingBauble color="#e11d48" stringLen={82} offsetClass="left-8" size={34} delay="0.1s" />
          <HangingBauble color="#eab308" stringLen={138} offsetClass="left-20" size={26} delay="0.9s" />
          <HangingBauble color="#10b981" stringLen={102} offsetClass="right-20" size={28} delay="0.5s" />
          <HangingBauble color="#e11d48" stringLen={74} offsetClass="right-8" size={36} delay="1.4s" />
          {/* Decorated corner Christmas trees with gifts */}
          <CornerChristmasTree side="left" />
          <CornerChristmasTree side="right" />
          <CursorFlakeTrail flakes={cursorFlakes} />
          <SparkleLayer bursts={bursts} />
        </>
      )}

      {/* Main DDNet Preview Stage */}
      {view === 'ingame' ? (
        <div className="relative z-10 flex w-full max-w-[960px] flex-1 min-h-0 flex-col items-center justify-center">
          <DdnetGamePreview
            config={config}
            binds={binds}
            onUpdate={updateConfig}
          />
        </div>
      ) : (
        <div className="relative z-10 flex h-[560px] max-h-[calc(100vh-128px)] w-full max-w-[820px] flex-col">
          {festiveOn && (
            <>
              <WindowSnowCap />
              <div className="pointer-events-none absolute -top-[20px] left-2 right-2 z-30 h-[32px]">
                <FairyGarland
                  bulbs={18}
                  swags={3}
                  height={38}
                  compact
                  className="h-full w-full"
                />
              </div>
              <GoldenWindowCorners />
            </>
          )}

          {/* DDNet top Settings tab bar */}
          <div className="relative z-20 flex h-[28px] shrink-0 items-stretch gap-[2px]">
            {DDNET_SETTINGS_TABS.map((tab) => {
              const isActive = tab === 'HZ' && view === 'hz';
              return (
                <DdnetTabButton
                  key={tab}
                  label={tab}
                  active={isActive}
                  corners="top"
                  onClick={() => {
                    if (tab === 'HZ') setView('hz');
                  }}
                  className="flex-1 text-[11.5px]"
                />
              );
            })}
          </div>

          {/* Frosted midnight DDNet MainView container */}
          <div
            className={`relative flex-1 min-h-0 overflow-hidden rounded-b-[10px] border border-t-0 transition-shadow ${
              view === 'aim'
                ? 'border-[#ffd56b]/40 bg-transparent p-0'
                : 'border-[#ffd56b]/28 bg-[#071423]/76 p-[14px] backdrop-blur-md'
            }`}
            style={{
              boxShadow:
                '0 28px 72px rgba(0, 0, 0, 0.72), 0 0 46px rgba(255, 213, 107, 0.14), inset 0 1px 0 rgba(255, 240, 195, 0.12)',
            }}
          >
            {view === 'hz' && (
              <MenusSettingsHz
                config={config}
                binds={binds}
                onUpdate={updateConfig}
                onBind={handleBind}
              />
            )}
            {view === 's1ndrom' && (
              <MenusSettingsS1ndrom
                config={config}
                binds={binds}
                onUpdate={updateConfig}
                onBind={handleBind}
              />
            )}
            {view === 'aim' && (
              <MenusSettingsAim
                config={config}
                onUpdate={updateConfig}
                onReset={handleResetAim}
              />
            )}
          </div>
        </div>
      )}

      {/* Bottom festive switcher + DDNet patch exporter */}
      <div className="relative z-20 mt-3 flex flex-wrap items-center justify-center gap-2 text-[11.5px]">
        <button
          type="button"
          onClick={() => setView('ingame')}
          className={`festive-btn rounded-md border px-3 py-1.5 font-semibold cursor-pointer ${
            view === 'ingame'
              ? 'festive-btn-active border-[#ffd56b]/65 bg-[#b92436]/90 text-[#fff7e0]'
              : 'border-[#bae0ff]/22 bg-[#0b1f33]/72 text-[#d8ecff] hover:border-[#ffd56b]/48'
          }`}
        >
          Превью в DDNet (скрин)
        </button>
        <button
          type="button"
          onClick={() => setView('hz')}
          className={`festive-btn rounded-md border px-3 py-1.5 cursor-pointer ${
            view === 'hz'
              ? 'festive-btn-active border-[#ffd56b]/65 bg-[#b92436]/90 text-[#fff7e0]'
              : 'border-[#bae0ff]/22 bg-[#0b1f33]/72 text-[#d8ecff] hover:border-[#ffd56b]/48'
          }`}
        >
          menus_settings_hz.cpp
        </button>
        <button
          type="button"
          onClick={() => setView('s1ndrom')}
          className={`festive-btn rounded-md border px-3 py-1.5 cursor-pointer ${
            view === 's1ndrom'
              ? 'festive-btn-active border-[#ffd56b]/65 bg-[#b92436]/90 text-[#fff7e0]'
              : 'border-[#bae0ff]/22 bg-[#0b1f33]/72 text-[#d8ecff] hover:border-[#ffd56b]/48'
          }`}
        >
          menus_settings_s1ndrom.cpp
        </button>
        <button
          type="button"
          onClick={() => setView('aim')}
          className={`festive-btn rounded-md border px-3 py-1.5 cursor-pointer ${
            view === 'aim'
              ? 'festive-btn-active border-[#ffd56b]/65 bg-[#b92436]/90 text-[#fff7e0]'
              : 'border-[#bae0ff]/22 bg-[#0b1f33]/72 text-[#d8ecff] hover:border-[#ffd56b]/48'
          }`}
        >
          menus_settings_aim.cpp
        </button>
        <button
          type="button"
          onClick={() => setFestiveOn((v) => !v)}
          className="festive-btn rounded-md border border-[#ffd56b]/40 bg-[#114231]/80 px-3 py-1.5 text-[#e6ffef] hover:border-[#ffd56b]/75 cursor-pointer"
        >
          {festiveOn ? 'Украшения: вкл' : 'Украшения: выкл'}
        </button>
        <button
          type="button"
          onClick={() => setShowExport(true)}
          className="festive-btn festive-btn-active rounded-md border border-[#ffd56b]/70 bg-gradient-to-b from-[#d99a1e]/95 to-[#9c6609]/95 px-3 py-1.5 font-semibold text-[#fff9e8] hover:brightness-110 cursor-pointer"
        >
          Патч для DDNet (.cpp / .ps1)
        </button>
      </div>

      {showExport && <DdnetExportModal onClose={() => setShowExport(false)} />}
    </div>
  );
}
