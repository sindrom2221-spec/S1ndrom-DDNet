import { useEffect, useState } from 'react';
import { X } from 'lucide-react';
import { S1NDROM_BINDS, ddnetKeyNameFromCode, hexToDdnetHsla } from '../config/s1ndromConfig';

interface SwitchRowProps {
  label: string;
  description?: string;
  checked: boolean;
  onChange: (val: boolean) => void;
}

export function SwitchRow({ label, description, checked, onChange }: SwitchRowProps) {
  return (
    <button
      type="button"
      onClick={() => onChange(!checked)}
      className="group flex w-full items-center justify-between gap-3 rounded-lg bg-[#161824]/70 px-3 py-2 text-left transition-colors hover:bg-[#1c1f2f]"
    >
      <div className="min-w-0 flex-1">
        <div className="text-[12.5px] font-medium text-[#f0f0fa]">{label}</div>
        {description && (
          <div className="mt-0.5 text-[10.5px] leading-snug text-[#8b90a6]">{description}</div>
        )}
      </div>
      <div
        className={`relative h-5 w-9 shrink-0 rounded-full transition-colors ${
          checked ? 'bg-[#7a38f2]' : 'bg-[#2a2d3d]'
        }`}
      >
        <div
          className={`absolute top-0.5 h-4 w-4 rounded-full bg-white shadow transition-transform ${
            checked ? 'translate-x-4' : 'translate-x-0.5'
          }`}
        />
      </div>
    </button>
  );
}

interface SliderRowProps {
  label: string;
  value: number;
  min: number;
  max: number;
  unit?: string;
  onChange: (val: number) => void;
}

export function SliderRow({ label, value, min, max, unit = '', onChange }: SliderRowProps) {
  return (
    <div className="rounded-lg bg-[#161824]/50 px-3 py-2">
      <div className="mb-1.5 flex items-center justify-between gap-2 text-[12px]">
        <span className="text-[#d6d8e6]">{label}</span>
        <span className="font-mono text-[11px] text-[#b48eff]">
          {value}
          {unit}
        </span>
      </div>
      <input
        type="range"
        min={min}
        max={max}
        value={value}
        onChange={(e) => onChange(Number(e.target.value))}
        className="h-1.5 w-full cursor-pointer appearance-none rounded-full bg-[#2a2d3d]"
      />
    </div>
  );
}

interface ColorRowProps {
  label: string;
  value: string;
  onChange: (hex: string) => void;
}

export function ColorRow({ label, value, onChange }: ColorRowProps) {
  const hslaInt = hexToDdnetHsla(value);
  return (
    <div className="flex items-center justify-between gap-2 rounded-lg bg-[#161824]/50 px-3 py-1.5">
      <div className="min-w-0">
        <div className="truncate text-[12px] text-[#d6d8e6]">{label}</div>
        <div className="font-mono text-[9.5px] text-[#787d94]">
          {value.toUpperCase()} · HSLA {hslaInt}
        </div>
      </div>
      <label className="relative h-6 w-10 shrink-0 cursor-pointer overflow-hidden rounded border border-white/15">
        <input
          type="color"
          value={value}
          onChange={(e) => onChange(e.target.value)}
          className="absolute -inset-2 h-10 w-14 cursor-pointer border-0 bg-transparent p-0"
        />
        <div className="h-full w-full" style={{ backgroundColor: value }} />
      </label>
    </div>
  );
}

interface BindRowProps {
  bindIndex: number;
  currentKey?: string;
  onBind: (index: number, key: string | null) => void;
}

export function BindRow({ bindIndex, currentKey, onBind }: BindRowProps) {
  const [listening, setListening] = useState(false);
  const def = S1NDROM_BINDS[bindIndex];

  useEffect(() => {
    if (!listening) return;
    const onKey = (e: KeyboardEvent) => {
      e.preventDefault();
      e.stopPropagation();
      if (e.key === 'Escape') {
        setListening(false);
        return;
      }
      const keyName = ddnetKeyNameFromCode(e.code);
      if (!keyName) return;
      onBind(bindIndex, keyName);
      setListening(false);
    };
    window.addEventListener('keydown', onKey, true);
    return () => window.removeEventListener('keydown', onKey, true);
  }, [listening, bindIndex, onBind]);

  if (!def) return null;

  return (
    <div className="flex items-center justify-between gap-2 rounded-lg bg-[#161824]/45 px-3 py-1.5">
      <div className="min-w-0 flex-1">
        <div className="truncate text-[11.5px] text-[#d6d8e6]">{def.label}</div>
        <div className="truncate font-mono text-[9.5px] text-[#70758c]">{def.command}</div>
      </div>
      <div className="flex items-center gap-1">
        <button
          type="button"
          onClick={() => setListening((v) => !v)}
          className={`min-w-[54px] rounded border px-2 py-1 font-mono text-[10.5px] uppercase transition-colors ${
            listening
              ? 'border-[#0de0ff] bg-[#0de0ff]/15 text-[#0de0ff]'
              : currentKey
                ? 'border-[#7a38f2]/50 bg-[#7a38f2]/20 text-[#e4d4ff] hover:bg-[#7a38f2]/30'
                : 'border-white/10 bg-[#202333] text-[#8b90a6] hover:bg-[#292d40]'
          }`}
        >
          {listening ? 'KEY…' : currentKey || 'NONE'}
        </button>
        {currentKey && (
          <button
            type="button"
            onClick={() => onBind(bindIndex, null)}
            title="Clear bind"
            className="flex h-6 w-6 items-center justify-center rounded bg-[#202333] text-[#8b90a6] hover:bg-[#3a2230] hover:text-[#ff6b81]"
          >
            <X className="h-3 w-3" />
          </button>
        )}
      </div>
    </div>
  );
}
