import { useState } from 'react';
import { Check, Copy, Download, Package, X } from 'lucide-react';
import {
  DDNET_FESTIVE_BAT,
  DDNET_FESTIVE_CPP,
  DDNET_FESTIVE_PS1,
  DDNET_WORKFLOW_SNIPPET,
} from '../config/ddnetFestiveExport';

type ExportTab = 'cpp' | 'ps1' | 'bat' | 'yml' | 'data';

const FESTIVE_TEXTURE_PAIRS: Array<{
  name: string;
  size: string;
  note: string;
  before: string;
  after: string;
}> = [
  {
    name: 'gui_logo.png',
    size: '1024×293',
    note: 'Шапки Санты, градиент золото→рубин и лёд',
    before: '/assets/aistudio/gui_logo_14ba8f17.png',
    after: '/ddnet-festive-data/gui_logo.png',
  },
  {
    name: 'game.png',
    size: '1024×512',
    note: 'Молот-карамель, изумрудный дробовик, рубин-гранатомёт',
    before: '/assets/aistudio/game_f6ac9ec9.png',
    after: '/ddnet-festive-data/game.png',
  },
  {
    name: 'hud.png',
    size: '512×512',
    note: 'Рубиновые, золотые и морозные акценты HUD',
    before: '/assets/aistudio/hud_f0934059.png',
    after: '/ddnet-festive-data/hud.png',
  },
  {
    name: 'particles.png',
    size: '512×512',
    note: 'Праздничные частицы и снежное сияние',
    before: '/assets/aistudio/particles_50f6332b.png',
    after: '/ddnet-festive-data/particles.png',
  },
  {
    name: 'gui_cursor.png',
    size: '64×64',
    note: 'Золото→рубин градиент и искра',
    before: '/assets/aistudio/gui_cursor_e05122e7.png',
    after: '/ddnet-festive-data/gui_cursor.png',
  },
  {
    name: 'arrow.png',
    size: '48×50',
    note: 'Новогодняя стрелка указателя',
    before: '/assets/aistudio/arrow_d279b393.png',
    after: '/ddnet-festive-data/arrow.png',
  },
  {
    name: 'strong_weak.png',
    size: '192×64',
    note: 'Зимний индикатор хука strong/weak',
    before: '/assets/aistudio/strong_weak_7a759346.png',
    after: '/ddnet-festive-data/strong_weak.png',
  },
  {
    name: 'race_flag.png',
    size: '64×64',
    note: 'Праздничный финишный флаг',
    before: '/assets/aistudio/race_flag_204ef80a.png',
    after: '/ddnet-festive-data/race_flag.png',
  },
  {
    name: 'emoticons.png',
    size: '512×512',
    note: 'Холодный тон, розовые сердца и ледяная слеза',
    before: '/assets/aistudio/emoticons_cdfc600b.png',
    after: '/ddnet-festive-data/emoticons.png',
  },
  {
    name: 'deadtee.png',
    size: '64×64',
    note: 'Зимний оттенок значка смерти',
    before: '/assets/aistudio/deadtee_87801069.png',
    after: '/ddnet-festive-data/deadtee.png',
  },
  {
    name: 'gui_icons.png',
    size: '384×64',
    note: 'Рубиновые кресты и сердце в меню',
    before: '/assets/aistudio/gui_icons_4ed5e91f.png',
    after: '/ddnet-festive-data/gui_icons.png',
  },
  {
    name: 'gui_buttons.png',
    size: '384×128',
    note: 'Морозно-голубые кольца кнопок',
    before: '/assets/aistudio/gui_buttons_660d5008.png',
    after: '/ddnet-festive-data/gui_buttons.png',
  },
  {
    name: 'extras.png',
    size: '512×512',
    note: 'Дополнительные эффекты в зимней палитре',
    before: '/assets/aistudio/extras_f47a8a09.png',
    after: '/ddnet-festive-data/extras.png',
  },
  {
    name: 'blob.png',
    size: '512×512',
    note: 'Ледяная мягкая маска свечения',
    before: '/assets/aistudio/blob_42e44d6d.png',
    after: '/ddnet-festive-data/blob.png',
  },
  {
    name: 'background_noise.png',
    size: '128×128',
    note: 'Глубокий зимний оттенок текстуры фона',
    before: '/assets/aistudio/background_noise_9b0dbf5d.png',
    after: '/ddnet-festive-data/background_noise.png',
  },
];

const FESTIVE_CONFIG_FILES = [
  { name: 'touch_controls.json', note: 'цвета 0c203668 / d12b4498' },
  { name: 'autoexec_server.cfg', note: 'новогоднее sv_welcome' },
  { name: 'debug_font.png', note: 'сохранён чётким (256×256)' },
  { name: 'storage.cfg', note: 'без изменений' },
  { name: 'config_directory.bat', note: 'без изменений' },
  { name: 'license.txt', note: 'без изменений' },
  { name: 'wordlist.txt', note: 'без изменений' },
];

const FESTIVE_PACK_URL = '/ddnet-festive-data/s1ndrom-ddnet-festive-pack.zip';

export function DdnetExportModal({ onClose }: { onClose: () => void }) {
  const [tab, setTab] = useState<ExportTab>('cpp');
  const [copied, setCopied] = useState(false);

  const files: Record<Exclude<ExportTab, 'data'>, { filename: string; path: string; content: string }> = {
    cpp: {
      filename: 'menus_settings_hz_festive.cpp',
      path: 'overlay/hz/menus_settings_hz_festive.cpp',
      content: DDNET_FESTIVE_CPP,
    },
    ps1: {
      filename: 'apply-hz-festive.ps1',
      path: 'overlay/hz/apply-hz-festive.ps1',
      content: DDNET_FESTIVE_PS1,
    },
    bat: {
      filename: 'build-ddnet-festive.bat',
      path: 'build-ddnet-festive.bat (в корне репо рядом с ddnet-source и overlay)',
      content: DDNET_FESTIVE_BAT,
    },
    yml: {
      filename: 'build-s1ndrom-windows.yml',
      path: '.github/workflows/build-s1ndrom-windows.yml (добавь после шага Add HZ trajectory preview...)',
      content: DDNET_WORKFLOW_SNIPPET,
    },
  };

  const active = tab === 'data' ? null : files[tab];

  const handleCopy = async () => {
    if (!active) return;
    try {
      await navigator.clipboard.writeText(active.content);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      // ignore clipboard errors
    }
  };

  const handleDownload = (filename: string, content: string) => {
    const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
      <div className="flex max-h-[86vh] w-full max-w-4xl flex-col overflow-hidden rounded-xl border border-[#ffd56b]/35 bg-[#081523] shadow-2xl">
        <div className="flex items-center justify-between gap-4 border-b border-[#bae0ff]/14 px-5 py-3.5">
          <div className="min-w-0">
            <h2 className="text-[15.5px] font-semibold tracking-tight text-[#fff7e0]">
              Новогодний патч для DDNet 20.3
            </h2>
            <p className="mt-0.5 text-[12px] text-[#b9d6ef]">
              Файлы под <code className="font-mono text-[#ffd56b]">S1ndrom-DDNet</code> и праздничные текстуры{' '}
              <code className="font-mono text-[#ffd56b]">data/</code> с точным сохранением размеров атласов.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Закрыть окно экспорта"
            className="festive-btn shrink-0 rounded-lg border border-[#bae0ff]/15 bg-[#0d2238]/60 p-1.5 text-[#b9d6ef] hover:text-white cursor-pointer"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="flex flex-wrap gap-1.5 border-b border-[#bae0ff]/12 bg-[#06111c] px-5 py-2.5">
          {(
            [
              ['cpp', '1. Код меню (.cpp)'],
              ['ps1', '2. Скрипт (.ps1)'],
              ['bat', '3. Сборка (.bat)'],
              ['yml', '4. Workflow (.yml)'],
              ['data', '5. Текстуры (data/)'],
            ] as const
          ).map(([id, label]) => (
            <button
              key={id}
              type="button"
              onClick={() => {
                setTab(id);
                setCopied(false);
              }}
              className={`festive-btn whitespace-nowrap shrink-0 rounded-md border px-3 py-1.5 text-[11.5px] font-medium cursor-pointer ${
                tab === id
                  ? 'festive-btn-active border-[#ffd56b]/60 bg-[#b92436]/92 text-[#fff8e6]'
                  : 'border-[#bae0ff]/18 bg-[#0b1f33]/72 text-[#cfe4f7] hover:border-[#ffd56b]/40'
              }`}
            >
              {label}
            </button>
          ))}
        </div>

        <div className="border-b border-[#bae0ff]/10 bg-[#05101a] px-5 py-2 font-mono text-[11px] text-[#ffd56b]/90">
          {active
            ? `Путь: ${active.path}`
            : 'Распакуй папку data/ из ZIP в overlay/hz/data/ (для GitHub Actions) или прямо в папку DDNet/data/'}
        </div>

        {active ? (
          <pre className="flex-1 overflow-auto bg-[#040c14] p-5 font-mono text-[11.5px] leading-relaxed text-[#d9ecff]">
            {active.content}
          </pre>
        ) : (
          <div className="flex-1 overflow-auto bg-[#040c14] p-5">
            <div className="mb-4 flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[#ffd56b]/25 bg-[#0a1d30]/90 px-4 py-3">
              <div className="flex items-center gap-2.5">
                <Package className="h-4 w-4 shrink-0 text-[#ffd56b]" />
                <div className="text-[12px] text-[#e4f1fd]">
                  <span className="font-semibold text-[#fff7e0] tabular-nums">22 файла</span> в архиве{' '}
                  <code className="font-mono text-[#ffd56b]">s1ndrom-ddnet-festive-pack.zip</code>{' '}
                  <span className="text-[#9bb7d1]">· внутри папка</span>{' '}
                  <code className="font-mono text-[#7dd3fc]">data/</code>
                </div>
              </div>
              <a
                href={FESTIVE_PACK_URL}
                download="s1ndrom-ddnet-festive-pack.zip"
                className="festive-btn festive-btn-active inline-flex whitespace-nowrap shrink-0 items-center gap-1.5 rounded-md border border-[#ffd56b]/60 bg-[#b92436] px-3 py-1.5 text-[11.5px] font-semibold text-[#fff7e0]"
              >
                <Download className="h-3.5 w-3.5" />
                Скачать архив
              </a>
            </div>

            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
              {FESTIVE_TEXTURE_PAIRS.map((item) => (
                <div
                  key={item.name}
                  className="overflow-hidden rounded-lg border border-[#bae0ff]/14 bg-[#081626]"
                >
                  <div className="flex items-center justify-between border-b border-[#bae0ff]/10 px-3 py-1.5">
                    <span className="truncate font-mono text-[11px] font-semibold text-[#fff7e0]">
                      {item.name}
                    </span>
                    <span className="shrink-0 font-mono text-[10px] tabular-nums text-[#7dd3fc]/85">
                      {item.size}
                    </span>
                  </div>
                  <div className="grid grid-cols-2 gap-px bg-[#bae0ff]/10">
                    <div className="flex flex-col items-center bg-[#0c1d30] p-2">
                      <span className="mb-1 text-[10px] font-medium text-[#9bb7d1]">До</span>
                      <img
                        src={item.before}
                        alt={`${item.name} до`}
                        referrerPolicy="no-referrer"
                        className="h-16 w-full object-contain"
                      />
                    </div>
                    <div className="flex flex-col items-center bg-[#10263d] p-2">
                      <span className="mb-1 text-[10px] font-medium text-[#ffd56b]">После</span>
                      <img
                        src={item.after}
                        alt={`${item.name} после`}
                        referrerPolicy="no-referrer"
                        className="h-16 w-full object-contain"
                      />
                    </div>
                  </div>
                  <div className="px-3 py-2 text-[11px] leading-snug text-[#b9d6ef]">{item.note}</div>
                </div>
              ))}
            </div>

            <div className="mt-4 rounded-lg border border-[#bae0ff]/14 bg-[#071524] p-3.5">
              <div className="mb-2 text-[12px] font-semibold text-[#fff7e0]">
                Остальные файлы в архиве data/
              </div>
              <div className="flex flex-wrap gap-x-3 gap-y-1.5 text-[11px] text-[#b9d6ef]">
                {FESTIVE_CONFIG_FILES.map((file) => (
                  <div key={file.name} className="flex items-center gap-1">
                    <code className="font-mono text-[#ffd56b]">{file.name}</code>
                    <span className="text-[#9bb7d1]">— {file.note}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}

        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-[#bae0ff]/14 px-5 py-3">
          <span className="text-[11.5px] text-[#9ebbd4]">
            В консоли DDNet:{' '}
            <code className="font-mono text-[#ffd56b]">cl_hz_festive 1</code>
            <span className="mx-1.5 text-[#5b7a96]">·</span>
            <code className="font-mono text-[#ffd56b]">cl_hz_festive_global 1</code>
          </span>
          <div className="flex items-center gap-2">
            {active ? (
              <>
                <button
                  type="button"
                  onClick={handleCopy}
                  className="festive-btn whitespace-nowrap shrink-0 flex items-center gap-1.5 rounded-lg border border-[#bae0ff]/24 bg-[#0e263d] px-3 py-1.5 text-[12px] font-medium text-white cursor-pointer"
                >
                  {copied ? (
                    <Check className="h-3.5 w-3.5 text-[#34d399]" />
                  ) : (
                    <Copy className="h-3.5 w-3.5" />
                  )}
                  {copied ? 'Скопировано' : 'Копировать'}
                </button>
                <button
                  type="button"
                  onClick={() => handleDownload(active.filename, active.content)}
                  className="festive-btn festive-btn-active whitespace-nowrap shrink-0 flex items-center gap-1.5 rounded-lg border border-[#ffd56b]/60 bg-[#b92436] px-3.5 py-1.5 text-[12px] font-semibold text-[#fff7e0] cursor-pointer"
                >
                  <Download className="h-3.5 w-3.5" />
                  Скачать {active.filename}
                </button>
              </>
            ) : (
              <a
                href={FESTIVE_PACK_URL}
                download="s1ndrom-ddnet-festive-pack.zip"
                className="festive-btn festive-btn-active whitespace-nowrap shrink-0 flex items-center gap-1.5 rounded-lg border border-[#ffd56b]/60 bg-[#b92436] px-3.5 py-1.5 text-[12px] font-semibold text-[#fff7e0]"
              >
                <Download className="h-3.5 w-3.5" />
                Скачать s1ndrom-ddnet-festive-pack.zip
              </a>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
