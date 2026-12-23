import { useEffect, useState } from 'react';
import { S1NDROM_BINDS, ddnetKeyNameFromCode } from '../config/s1ndromConfig';

/** DDNet DoButton_MenuTab dressed in festive New Year glass, shimmer & warm glow */
export function DdnetTabButton({
  label,
  active,
  onClick,
  corners = 'all',
  className = '',
  style,
}: {
  label: string;
  active: boolean;
  onClick: () => void;
  corners?: 'all' | 'left' | 'right' | 'none' | 'top';
  className?: string;
  style?: React.CSSProperties;
}) {
  const radiusClass =
    corners === 'all'
      ? 'rounded-[6px]'
      : corners === 'left'
        ? 'rounded-l-[6px]'
        : corners === 'right'
          ? 'rounded-r-[6px]'
          : corners === 'top'
            ? 'rounded-t-[6px]'
            : 'rounded-none';

  return (
    <button
      type="button"
      onClick={onClick}
      aria-pressed={active}
      style={style}
      className={`festive-btn flex items-center justify-center whitespace-nowrap border px-2 font-medium select-none cursor-pointer ${radiusClass} ${
        active
          ? 'festive-btn-active border-[#ffd56b]/55 bg-gradient-to-b from-[#d93044]/90 to-[#8f1c2b]/90 text-[#fff8e6]'
          : 'border-[#bae0ff]/14 bg-[#0b1f33]/58 text-[#dbeeff]/90 hover:border-[#ffd56b]/40 hover:bg-[#13324d]/72 hover:text-white'
      } ${className}`}
    >
      {label}
    </button>
  );
}

/** DDNet DoButton_CheckBox with festive emerald/gold pop animation */
export function DdnetCheckBox({
  label,
  checked,
  onChange,
  height = 28,
}: {
  label: string;
  checked: boolean;
  onChange: (val: boolean) => void;
  height?: number;
}) {
  return (
    <button
      type="button"
      onClick={() => onChange(!checked)}
      role="checkbox"
      aria-checked={checked}
      style={{ height }}
      className="festive-btn group flex w-full items-center gap-[8px] rounded-[5px] border border-transparent px-1.5 text-left text-[13px] text-[#edf6ff] cursor-pointer select-none hover:border-[#ffd56b]/25 hover:bg-white/[0.06]"
    >
      <span
        className={`flex h-[17px] w-[17px] shrink-0 items-center justify-center rounded-[4px] border transition-all duration-200 ${
          checked
            ? 'border-[#ffd56b]/85 bg-gradient-to-br from-[#10b981] to-[#047857] shadow-[0_0_10px_rgba(16,185,129,0.5)]'
            : 'border-[#bae0ff]/40 bg-[#05121f]/65 group-hover:border-[#ffd56b]/70'
        }`}
      >
        {checked && (
          <svg
            viewBox="0 0 12 12"
            className="festive-check-pop h-[10px] w-[10px]"
            aria-hidden="true"
          >
            <path
              d="M2.2 2.2L9.8 9.8M9.8 2.2L2.2 9.8"
              stroke="#fffdf2"
              strokeWidth="2"
              strokeLinecap="round"
            />
          </svg>
        )}
      </span>
      <span className="truncate">{label}</span>
    </button>
  );
}

/** DDNet Ui()->DoScrollbarOption with animated candy-cane & gold shimmer bar */
export function DdnetScrollbarOption({
  label,
  value,
  min,
  max,
  unit = '',
  onChange,
  labelWidth = 190,
  height = 30,
}: {
  label: string;
  value: number;
  min: number;
  max: number;
  unit?: string;
  onChange: (val: number) => void;
  labelWidth?: number;
  height?: number;
}) {
  const pct = max > min ? ((value - min) / (max - min)) * 100 : 0;

  return (
    <div style={{ height }} className="flex w-full items-center px-1.5">
      {label ? (
        <div
          style={{ width: labelWidth - 6 }}
          className="shrink-0 truncate pr-2 text-[13px] text-[#edf6ff]"
        >
          {label}
        </div>
      ) : null}
      <div className="relative flex h-[21px] flex-1 items-center overflow-hidden rounded-[5px] border border-[#bae0ff]/28 bg-[#05121f]/65 shadow-inner transition-colors hover:border-[#ffd56b]/55">
        <div
          className="festive-slider-fill pointer-events-none absolute top-[1px] bottom-[1px] left-[1px] rounded-[4px] transition-all duration-150"
          style={{ width: `calc(${pct}% - 2px)` }}
        />
        <input
          type="range"
          aria-label={label || 'DDNet setting'}
          aria-valuetext={`${value}${unit}`}
          min={min}
          max={max}
          value={value}
          onChange={(e) => onChange(Number(e.target.value))}
          className="relative z-10 h-full w-full cursor-pointer opacity-0"
        />
        <span className="pointer-events-none absolute inset-0 flex items-center justify-center font-mono text-[11.5px] font-semibold tabular-nums text-[#fffef5] drop-shadow-[0_1px_2px_rgba(0,0,0,0.95)]">
          {value}
          {unit}
        </span>
      </div>
    </div>
  );
}

/** DDNet CKeyBinder::DoKeyReader with festive hover shimmer & warm golden listening glow */
export function DdnetBindRow({
  index,
  label,
  currentKey,
  onBind,
}: {
  index: number;
  label: string;
  currentKey?: string;
  onBind: (index: number, key: string | null) => void;
}) {
  const [listening, setListening] = useState(false);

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
      onBind(index, keyName);
      setListening(false);
    };
    window.addEventListener('keydown', onKey, true);
    return () => window.removeEventListener('keydown', onKey, true);
  }, [listening, index, onBind]);

  const cmd = S1NDROM_BINDS[index]?.command ?? '';

  return (
    <div className="flex h-[29px] w-full items-center px-1.5" title={cmd}>
      <div className="w-[184px] shrink-0 truncate pr-2 text-[12.5px] text-[#edf6ff]">{label}</div>
      <div className="flex flex-1 items-center gap-[4px] px-[2px]">
        <button
          type="button"
          onClick={() => setListening((v) => !v)}
          className={`festive-btn flex h-[22px] flex-1 items-center justify-center rounded-[4px] border font-mono text-[11px] font-medium cursor-pointer select-none whitespace-nowrap ${
            listening
              ? 'festive-listening border-[#ffd56b] bg-[#a36e15]/80 text-[#fffbe6]'
              : 'border-[#bae0ff]/24 bg-[#05121f]/65 text-[#f0f7ff] hover:border-[#ffd56b]/60 hover:bg-[#102d47]/70'
          }`}
        >
          {listening ? 'Нажми клавишу…' : currentKey ? currentKey.toUpperCase() : '—'}
        </button>
        <button
          type="button"
          onClick={() => onBind(index, null)}
          title="Очистить бинд"
          aria-label={`Очистить бинд: ${label}`}
          className="festive-btn flex h-[22px] w-[24px] shrink-0 items-center justify-center rounded-[4px] border border-[#bae0ff]/22 bg-[#05121f]/55 text-[13px] leading-none text-[#dbeeff]/80 hover:border-[#ff4d5e]/60 hover:bg-[#5c1620]/70 hover:text-white cursor-pointer"
        >
          ×
        </button>
      </div>
    </div>
  );
}

/** DDNet DoLine_ColorPicker with frosted festive frame */
export function DdnetColorPicker({
  label,
  value,
  onChange,
}: {
  label: string;
  value: string;
  onChange: (hex: string) => void;
}) {
  return (
    <div className="my-[2px] flex h-[26px] w-full items-center justify-between px-1.5">
      <span className="truncate text-[13px] text-[#edf6ff]">{label}</span>
      <label className="festive-btn relative h-[20px] w-[58px] shrink-0 cursor-pointer overflow-hidden rounded-[4px] border border-[#ffd56b]/55 shadow-sm">
        <input
          type="color"
          value={value}
          onChange={(e) => onChange(e.target.value)}
          className="absolute -inset-2 h-10 w-20 cursor-pointer border-0 bg-transparent p-0"
        />
        <span className="block h-full w-full" style={{ backgroundColor: value }} />
      </label>
    </div>
  );
}
