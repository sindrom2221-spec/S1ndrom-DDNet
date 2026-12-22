import { useState } from 'react';
import { Check, Copy, Download, X } from 'lucide-react';
import {
  DDNET_FESTIVE_CPP,
  DDNET_FESTIVE_PS1,
  DDNET_WORKFLOW_SNIPPET,
} from '../config/ddnetFestiveExport';

type ExportTab = 'cpp' | 'ps1' | 'yml';

export function DdnetExportModal({ onClose }: { onClose: () => void }) {
  const [tab, setTab] = useState<ExportTab>('cpp');
  const [copied, setCopied] = useState(false);

  const files: Record<ExportTab, { filename: string; path: string; content: string }> = {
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
    yml: {
      filename: 'build-s1ndrom-windows.yml',
      path: '.github/workflows/build-s1ndrom-windows.yml (добавь после шага Add HZ trajectory preview...)',
      content: DDNET_WORKFLOW_SNIPPET,
    },
  };

  const active = files[tab];

  const handleCopy = async () => {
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
      <div className="flex max-h-[86vh] w-full max-w-3xl flex-col overflow-hidden rounded-xl border border-[#ffd56b]/35 bg-[#081523] shadow-2xl">
        <div className="flex items-center justify-between border-b border-[#bae0ff]/15 px-4 py-3">
          <div>
            <h2 className="text-[14.5px] font-bold text-[#fff7e0]">
              Новогодний патч для настоящего DDNet 20.3
            </h2>
            <p className="text-[11.5px] text-[#b9d6ef]">
              Нативный C++-код под <code className="font-mono text-[#ffd56b]">S1ndrom-DDNet</code>{' '}
              — положи 2 файла в репо, добавь шаг в Actions и запусти сборку Windows x64.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="festive-btn rounded-lg p-1.5 text-[#b9d6ef] hover:text-white cursor-pointer"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="flex gap-1.5 border-b border-[#bae0ff]/12 bg-[#06111c] px-4 py-2">
          {(
            [
              ['cpp', '1. menus_settings_hz_festive.cpp'],
              ['ps1', '2. apply-hz-festive.ps1'],
              ['yml', '3. Шаг в workflow'],
            ] as const
          ).map(([id, label]) => (
            <button
              key={id}
              type="button"
              onClick={() => {
                setTab(id);
                setCopied(false);
              }}
              className={`festive-btn rounded-md border px-2.5 py-1 text-[11.5px] cursor-pointer ${
                tab === id
                  ? 'festive-btn-active border-[#ffd56b]/60 bg-[#b92436]/90 text-[#fff8e6]'
                  : 'border-[#bae0ff]/20 bg-[#0b1f33]/70 text-[#cfe4f7]'
              }`}
            >
              {label}
            </button>
          ))}
        </div>

        <div className="border-b border-[#bae0ff]/10 bg-[#05101a] px-4 py-1.5 font-mono text-[11px] text-[#ffd56b]/90">
          Путь: {active.path}
        </div>

        <pre className="flex-1 overflow-auto bg-[#040c14] p-4 font-mono text-[11.5px] leading-relaxed text-[#d9ecff]">
          {active.content}
        </pre>

        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-[#bae0ff]/15 px-4 py-3">
          <span className="text-[11px] text-[#9ebbd4]">
            Переменная в консоли DDNet: <code className="font-mono text-[#ffd56b]">cl_hz_festive 1</code>{' '}
            (или 0 чтобы выключить)
          </span>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={handleCopy}
              className="festive-btn flex items-center gap-1.5 rounded-lg border border-[#bae0ff]/25 bg-[#0e263d] px-3 py-1.5 text-[12px] font-medium text-white cursor-pointer"
            >
              {copied ? (
                <Check className="h-3.5 w-3.5 text-[#34d399]" />
              ) : (
                <Copy className="h-3.5 w-3.5" />
              )}
              {copied ? 'Скопировано' : 'Копировать'}
            </button>
            {tab !== 'yml' && (
              <button
                type="button"
                onClick={() => handleDownload(active.filename, active.content)}
                className="festive-btn festive-btn-active flex items-center gap-1.5 rounded-lg border border-[#ffd56b]/60 bg-[#b92436] px-3 py-1.5 text-[12px] font-semibold text-[#fff7e0] cursor-pointer"
              >
                <Download className="h-3.5 w-3.5" />
                Скачать {active.filename}
              </button>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
