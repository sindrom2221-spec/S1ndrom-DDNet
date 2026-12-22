import { useEffect, useRef } from 'react';

const BULB_PALETTE = [
  { color: '#ff4d5e', glow: 'rgba(255, 77, 94, 0.78)' },
  { color: '#ffd56b', glow: 'rgba(255, 213, 107, 0.8)' },
  { color: '#34d399', glow: 'rgba(52, 211, 153, 0.74)' },
  { color: '#7dd3fc', glow: 'rgba(125, 211, 252, 0.76)' },
];

/** Undulating Northern Lights (Aurora Borealis) across the winter sky */
export function AuroraBackdrop() {
  return (
    <div aria-hidden="true" className="pointer-events-none fixed inset-0 z-0 overflow-hidden">
      <div
        className="aurora-wave-1 absolute -top-[18%] left-[5%] h-[58vh] w-[90vw] rounded-full blur-3xl"
        style={{
          background:
            'radial-gradient(ellipse at 50% 50%, rgba(16,185,129,0.28) 0%, rgba(56,189,248,0.16) 45%, transparent 72%)',
        }}
      />
      <div
        className="aurora-wave-2 absolute -top-[10%] right-[2%] h-[48vh] w-[78vw] rounded-full blur-3xl"
        style={{
          background:
            'radial-gradient(ellipse at 50% 50%, rgba(139,92,246,0.22) 0%, rgba(45,212,191,0.15) 48%, transparent 72%)',
        }}
      />
      <div
        className="absolute left-1/2 top-1/2 h-[580px] w-[980px] -translate-x-1/2 -translate-y-1/2 rounded-full opacity-45 blur-3xl"
        style={{
          background:
            'radial-gradient(circle, rgba(255,213,107,0.20) 0%, rgba(225,29,72,0.12) 48%, transparent 76%)',
        }}
      />
    </div>
  );
}

/** Delicate twinkling 4-point winter starfield */
const STARS = [
  { x: 6, y: 12, s: 12, d: '0.1s' },
  { x: 14, y: 26, s: 8, d: '1.2s' },
  { x: 22, y: 9, s: 10, d: '0.5s' },
  { x: 34, y: 18, s: 7, d: '1.9s' },
  { x: 46, y: 8, s: 11, d: '0.8s' },
  { x: 58, y: 15, s: 9, d: '2.1s' },
  { x: 70, y: 10, s: 13, d: '0.4s' },
  { x: 82, y: 22, s: 8, d: '1.6s' },
  { x: 92, y: 13, s: 11, d: '0.9s' },
  { x: 11, y: 44, s: 7, d: '2.4s' },
  { x: 89, y: 42, s: 9, d: '1.4s' },
  { x: 4, y: 60, s: 8, d: '0.3s' },
  { x: 95, y: 58, s: 7, d: '1.8s' },
];

export function Starfield() {
  return (
    <div aria-hidden="true" className="pointer-events-none fixed inset-0 z-0 overflow-hidden">
      {STARS.map((st, idx) => (
        <svg
          key={idx}
          viewBox="0 0 24 24"
          className="festive-star fixed"
          style={{
            left: `${st.x}%`,
            top: `${st.y}%`,
            width: st.s,
            height: st.s,
            animationDelay: st.d,
          }}
        >
          <path
            d="M12 1 L14.5 9.5 L23 12 L14.5 14.5 L12 23 L9.5 14.5 L1 12 L9.5 9.5 Z"
            fill={idx % 3 === 0 ? '#ffe8a3' : '#e6f4ff'}
          />
        </svg>
      ))}
    </div>
  );
}

/** Smooth 60fps winter snowfall canvas with soft crystal bokeh flakes */
export function SnowfallCanvas() {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;

    interface Flake {
      x: number;
      y: number;
      r: number;
      vy: number;
      drift: number;
      phase: number;
      alpha: number;
      isStar: boolean;
    }

    let width = window.innerWidth;
    let height = window.innerHeight;
    let rafId = 0;
    let flakes: Flake[] = [];

    const seed = () => {
      const count = Math.min(180, Math.max(80, Math.floor((width * height) / 8600)));
      flakes = Array.from({ length: count }, (_, i) => ({
        x: Math.random() * width,
        y: Math.random() * height,
        r: 0.9 + Math.random() * 3.1,
        vy: 16 + Math.random() * 48,
        drift: 10 + Math.random() * 24,
        phase: Math.random() * Math.PI * 2,
        alpha: 0.25 + Math.random() * 0.65,
        isStar: i % 9 === 0,
      }));
    };

    const resize = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      width = window.innerWidth;
      height = window.innerHeight;
      canvas.width = Math.floor(width * dpr);
      canvas.height = Math.floor(height * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      seed();
    };

    resize();
    window.addEventListener('resize', resize);

    let last = performance.now();
    const tick = (now: number) => {
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      const t = now / 1000;

      ctx.clearRect(0, 0, width, height);
      for (let i = 0; i < flakes.length; i++) {
        const f = flakes[i];
        f.y += f.vy * dt;
        f.x += Math.sin(t * 0.85 + f.phase) * f.drift * dt;
        if (f.y > height + 10) {
          f.y = -10;
          f.x = Math.random() * width;
        }
        if (f.x > width + 10) f.x = -10;
        if (f.x < -10) f.x = width + 10;

        if (f.isStar) {
          ctx.save();
          ctx.translate(f.x, f.y);
          ctx.rotate(t * 0.7 + f.phase);
          ctx.strokeStyle = `rgba(220, 244, 255, ${f.alpha})`;
          ctx.lineWidth = 1;
          const arm = f.r * 1.9;
          ctx.beginPath();
          ctx.moveTo(-arm, 0);
          ctx.lineTo(arm, 0);
          ctx.moveTo(0, -arm);
          ctx.lineTo(0, arm);
          ctx.moveTo(-arm * 0.65, -arm * 0.65);
          ctx.lineTo(arm * 0.65, arm * 0.65);
          ctx.moveTo(arm * 0.65, -arm * 0.65);
          ctx.lineTo(-arm * 0.65, arm * 0.65);
          ctx.stroke();
          ctx.restore();
        } else {
          ctx.beginPath();
          ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
          ctx.fillStyle = `rgba(235, 247, 255, ${f.alpha})`;
          ctx.fill();
        }
      }
      rafId = requestAnimationFrame(tick);
    };

    rafId = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(rafId);
      window.removeEventListener('resize', resize);
    };
  }, []);

  return (
    <canvas
      ref={canvasRef}
      aria-hidden="true"
      className="pointer-events-none fixed inset-0 z-0 h-full w-full"
    />
  );
}

/** Draped evergreen-and-fairy-light garland with red velvet bows at swag peaks */
export function FairyGarland({
  bulbs = 22,
  height = 60,
  swags = 4,
  className = '',
  compact = false,
}: {
  bulbs?: number;
  height?: number;
  swags?: number;
  className?: string;
  compact?: boolean;
}) {
  const width = 1000;
  const sag = compact ? 18 : 28;
  const topY = compact ? 4 : 6;
  const segW = width / swags;

  let wirePath = `M 0 ${topY}`;
  const getWirePoint = (tGlobal: number) => {
    const segIdx = Math.min(swags - 1, Math.floor(tGlobal * swags));
    const localT = tGlobal * swags - segIdx;
    const x0 = segIdx * segW;
    const x2 = x0 + segW;
    const cx = (x0 + x2) / 2;
    const cy = topY + sag * 2;
    const x =
      (1 - localT) * (1 - localT) * x0 + 2 * (1 - localT) * localT * cx + localT * localT * x2;
    const y =
      (1 - localT) * (1 - localT) * topY +
      2 * (1 - localT) * localT * cy +
      localT * localT * topY;
    return { x, y };
  };

  for (let i = 0; i < swags; i++) {
    const x0 = i * segW;
    const x2 = x0 + segW;
    wirePath += ` Q ${(x0 + x2) / 2} ${topY + sag * 2} ${x2} ${topY}`;
  }

  const bulbList = Array.from({ length: bulbs }, (_, i) => {
    const t = (i + 0.5) / bulbs;
    const pt = getWirePoint(t);
    const pal = BULB_PALETTE[i % BULB_PALETTE.length];
    const animClass =
      i % 3 === 0 ? 'festive-bulb-a' : i % 3 === 1 ? 'festive-bulb-b' : 'festive-bulb-c';
    const delay = `${((i * 0.25) % 1.9).toFixed(2)}s`;
    return { ...pt, ...pal, animClass, delay, idx: i };
  });

  const pineTufts = Array.from({ length: compact ? 26 : 44 }, (_, i) => {
    const t = (i + 0.2) / (compact ? 26 : 44);
    const pt = getWirePoint(t);
    return { ...pt, key: i, angle: (i % 2 === 0 ? -1 : 1) * (16 + (i % 5) * 6) };
  });

  const bows = Array.from({ length: swags - 1 }, (_, i) => (i + 1) * segW);

  return (
    <svg
      viewBox={`0 0 ${width} ${height}`}
      preserveAspectRatio="none"
      aria-hidden="true"
      className={`pointer-events-none select-none overflow-visible ${className}`}
    >
      <defs>
        {BULB_PALETTE.map((p, idx) => (
          <radialGradient key={idx} id={`bulb-glow-${compact ? 'c' : 'w'}-${idx}`}>
            <stop offset="0%" stopColor={p.color} stopOpacity="0.92" />
            <stop offset="38%" stopColor={p.color} stopOpacity="0.34" />
            <stop offset="100%" stopColor={p.color} stopOpacity="0" />
          </radialGradient>
        ))}
      </defs>

      {/* Pine garland needles (two shades for lush fullness) */}
      <g opacity={compact ? 0.72 : 0.9}>
        {pineTufts.map((t) => (
          <g key={t.key} transform={`rotate(${t.angle * 0.14} ${t.x} ${t.y})`}>
            <path
              d={`M ${t.x - 12} ${t.y + 5} Q ${t.x} ${t.y - 4} ${t.x + 12} ${t.y + 5}`}
              fill="none"
              stroke="#0e4a33"
              strokeWidth={compact ? 6.5 : 10}
              strokeLinecap="round"
            />
            <path
              d={`M ${t.x - 9} ${t.y + 3} Q ${t.x} ${t.y - 3} ${t.x + 9} ${t.y + 3}`}
              fill="none"
              stroke="#1c7a52"
              strokeWidth={compact ? 2.5 : 3.8}
              strokeLinecap="round"
            />
          </g>
        ))}
      </g>

      {/* Wire */}
      <path d={wirePath} fill="none" stroke="#153226" strokeWidth={compact ? 2.5 : 3.5} />

      {/* Hanging fairy bulbs */}
      {bulbList.map((b) => {
        const glowR = compact ? 16 : 24;
        const bulbR = compact ? 4.4 : 6.4;
        return (
          <g key={b.idx} className={b.animClass} style={{ animationDelay: b.delay }}>
            <rect
              x={b.x - (compact ? 2.1 : 2.8)}
              y={b.y}
              width={compact ? 4.2 : 5.6}
              height={compact ? 4.2 : 5.6}
              rx={1}
              fill="#263238"
              stroke="#78909c"
              strokeWidth="0.6"
            />
            <circle
              cx={b.x}
              cy={b.y + (compact ? 8 : 11)}
              r={glowR}
              fill={`url(#bulb-glow-${compact ? 'c' : 'w'}-${b.idx % BULB_PALETTE.length})`}
            />
            <ellipse
              cx={b.x}
              cy={b.y + (compact ? 8 : 11)}
              rx={bulbR * 0.78}
              ry={bulbR}
              fill={b.color}
            />
            <ellipse
              cx={b.x - bulbR * 0.25}
              cy={b.y + (compact ? 6.5 : 9)}
              rx={bulbR * 0.22}
              ry={bulbR * 0.36}
              fill="#ffffff"
              opacity="0.82"
            />
          </g>
        );
      })}

      {/* Velvet crimson bows at each swag peak */}
      {bows.map((bx, idx) => (
        <g key={idx} transform={`translate(${bx}, ${topY + (compact ? 3 : 6)})`}>
          <path
            d={`M0 0 L-${compact ? 7 : 10} ${compact ? 12 : 18} L-${compact ? 3 : 5} ${compact ? 10 : 15} L0 3`}
            fill="#b91c34"
          />
          <path
            d={`M0 0 L${compact ? 7 : 10} ${compact ? 12 : 18} L${compact ? 3 : 5} ${compact ? 10 : 15} L0 3`}
            fill="#9f1239"
          />
          <ellipse cx={compact ? -8 : -11} cy="0" rx={compact ? 8 : 11} ry={compact ? 4.5 : 6} fill="#e11d48" />
          <ellipse cx={compact ? 8 : 11} cy="0" rx={compact ? 8 : 11} ry={compact ? 4.5 : 6} fill="#e11d48" />
          <circle cx="0" cy="0" r={compact ? 3.2 : 4.5} fill="#ffd56b" />
        </g>
      ))}
    </svg>
  );
}

/** Lush snow cap with shimmering crystal icicles along the DDNet window top */
export function WindowSnowCap() {
  const icicles = [
    { x: 42, h: 14, w: 6 },
    { x: 96, h: 22, w: 7 },
    { x: 162, h: 12, w: 5 },
    { x: 244, h: 26, w: 8 },
    { x: 328, h: 15, w: 6 },
    { x: 410, h: 20, w: 7 },
    { x: 505, h: 13, w: 5 },
    { x: 586, h: 25, w: 8 },
    { x: 672, h: 14, w: 6 },
    { x: 742, h: 21, w: 7 },
    { x: 792, h: 13, w: 5 },
  ];

  return (
    <svg
      viewBox="0 0 820 38"
      preserveAspectRatio="none"
      aria-hidden="true"
      className="pointer-events-none absolute -top-[10px] left-0 right-0 z-20 h-[34px] w-full overflow-visible"
    >
      <defs>
        <linearGradient id="icicle-grad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#e8f6ff" stopOpacity="0.92" />
          <stop offset="65%" stopColor="#9bd7ff" stopOpacity="0.58" />
          <stop offset="100%" stopColor="#ffffff" stopOpacity="0.18" />
        </linearGradient>
      </defs>

      {/* Hanging crystal icicles */}
      {icicles.map((ic, i) => (
        <polygon
          key={i}
          points={`${ic.x - ic.w / 2},10 ${ic.x + ic.w / 2},10 ${ic.x},${10 + ic.h}`}
          fill="url(#icicle-grad)"
          className="icicle-glint"
          style={{ animationDelay: `${(i * 0.35).toFixed(2)}s` }}
        />
      ))}

      {/* Snow drift cap */}
      <path
        d="M 0 12 C 28 3, 55 15, 92 9 C 128 3, 165 17, 210 10 C 258 2, 298 15, 344 9 C 392 3, 428 16, 476 10 C 524 2, 568 17, 616 9 C 660 2, 704 16, 750 9 C 782 4, 804 8, 820 12 L 820 0 L 0 0 Z"
        fill="#f2f9ff"
        opacity="0.95"
      />
      <path
        d="M 0 13 C 40 7, 85 18, 130 11 C 185 5, 240 19, 295 11 C 350 4, 405 18, 465 11 C 525 4, 580 18, 640 11 C 700 4, 760 16, 820 12 L 820 6 L 0 6 Z"
        fill="#c4e4ff"
        opacity="0.58"
      />
    </svg>
  );
}

/** Fine gold filigree corner flourishes around the DDNet window */
export function GoldenWindowCorners() {
  const cornerSvg = (pos: string, rot: number) => (
    <svg
      key={pos}
      viewBox="0 0 28 28"
      aria-hidden="true"
      className={`pointer-events-none absolute z-30 h-6 w-6 ${pos}`}
      style={{ transform: `rotate(${rot}deg)` }}
    >
      <path
        d="M2 22 L2 6 Q2 2 6 2 L22 2"
        fill="none"
        stroke="#ffd56b"
        strokeWidth="1.8"
        strokeLinecap="round"
        opacity="0.85"
      />
      <circle cx="4" cy="4" r="2" fill="#ffe9a6" />
    </svg>
  );

  return (
    <>
      {cornerSvg('-bottom-[3px] -left-[3px]', -90)}
      {cornerSvg('-bottom-[3px] -right-[3px]', 180)}
    </>
  );
}

/** Hanging glass bauble ornament */
export function HangingBauble({
  color,
  stringLen,
  offsetClass,
  size = 32,
  delay = '0s',
}: {
  color: string;
  stringLen: number;
  offsetClass: string;
  size?: number;
  delay?: string;
}) {
  return (
    <div
      aria-hidden="true"
      className={`festive-garland-sway pointer-events-none fixed top-0 z-10 hidden flex-col items-center lg:flex ${offsetClass}`}
      style={{ animationDelay: delay }}
    >
      <div
        className="w-[1px] bg-gradient-to-b from-[#ffd56b]/55 to-[#ffd56b]"
        style={{ height: stringLen }}
      />
      <div className="h-[6px] w-[10px] rounded-t-[2px] border border-[#ffe6a3]/80 bg-gradient-to-b from-[#f0c75e] to-[#9b6c16]" />
      <div
        className="relative rounded-full shadow-xl"
        style={{
          width: size,
          height: size,
          background: `radial-gradient(circle at 30% 26%, #ffffffcc 0%, ${color} 44%, #150912 100%)`,
          boxShadow: `0 0 22px ${color}66`,
        }}
      >
        <div
          className="absolute rounded-full bg-white/75 blur-[0.5px]"
          style={{ left: size * 0.22, top: size * 0.2, width: size * 0.24, height: size * 0.24 }}
        />
        <div
          className="absolute inset-x-1 top-1/2 h-[2px] -translate-y-1/2 opacity-55"
          style={{
            background: 'linear-gradient(90deg, transparent, #ffe8a3, transparent)',
          }}
        />
      </div>
    </div>
  );
}

/** Soft snowy hills & silhouette pine forest along the bottom horizon */
export function WinterSkyline() {
  return (
    <svg
      viewBox="0 0 1440 160"
      preserveAspectRatio="none"
      aria-hidden="true"
      className="pointer-events-none fixed bottom-0 left-0 right-0 z-0 h-[120px] w-full"
    >
      <path
        d="M0 108 Q240 62 490 96 T990 88 T1440 102 L1440 160 L0 160 Z"
        fill="#0d253a"
        opacity="0.72"
      />
      <path
        d="M0 124 Q300 90 620 118 T1220 110 T1440 120 L1440 160 L0 160 Z"
        fill="#16354e"
        opacity="0.88"
      />
      <path
        d="M0 132 Q360 112 720 128 T1440 124 L1440 160 L0 160 Z"
        fill="#d7ecff"
        opacity="0.12"
      />
    </svg>
  );
}

/** Decorated glowing Christmas tree with gifts for left/right bottom corners */
export function CornerChristmasTree({ side }: { side: 'left' | 'right' }) {
  return (
    <svg
      viewBox="0 0 130 190"
      aria-hidden="true"
      className={`festive-tree-sway pointer-events-none fixed bottom-0 z-10 hidden h-[190px] w-[130px] xl:block ${
        side === 'left' ? 'left-4' : 'right-4'
      }`}
    >
      {/* Ground snow drift */}
      <ellipse cx="65" cy="182" rx="58" ry="12" fill="#e6f4ff" opacity="0.24" />
      {/* Trunk */}
      <rect x="57" y="150" width="16" height="28" rx="3" fill="#4b2d1b" />
      {/* Tree tiers */}
      <polygon points="65,78 16,154 114,154" fill="#0d4f36" />
      <polygon points="65,50 24,116 106,116" fill="#116645" />
      <polygon points="65,24 34,80 96,80" fill="#188156" />
      {/* Snow dusting tips */}
      <path d="M36 79 Q65 70 94 79" fill="none" stroke="#e8f6ff" strokeWidth="3.5" strokeLinecap="round" opacity="0.72" />
      <path d="M26 115 Q65 103 104 115" fill="none" stroke="#e8f6ff" strokeWidth="3.8" strokeLinecap="round" opacity="0.68" />
      <path d="M18 153 Q65 138 112 153" fill="none" stroke="#e8f6ff" strokeWidth="4" strokeLinecap="round" opacity="0.62" />
      {/* Tinsel garland */}
      <path d="M44 66 Q65 77 86 66" fill="none" stroke="#ffd56b" strokeWidth="1.8" opacity="0.82" />
      <path d="M32 102 Q65 117 98 102" fill="none" stroke="#ffd56b" strokeWidth="2" opacity="0.82" />
      <path d="M22 138 Q65 156 108 138" fill="none" stroke="#ffd56b" strokeWidth="2.2" opacity="0.82" />
      {/* Twinkling ornaments */}
      {[
        { x: 56, y: 66, c: '#ff4d5e', cls: 'festive-bulb-a' },
        { x: 75, y: 62, c: '#ffd56b', cls: 'festive-bulb-b' },
        { x: 46, y: 98, c: '#7dd3fc', cls: 'festive-bulb-c' },
        { x: 66, y: 94, c: '#ff4d5e', cls: 'festive-bulb-a' },
        { x: 85, y: 100, c: '#34d399', cls: 'festive-bulb-b' },
        { x: 38, y: 135, c: '#ffd56b', cls: 'festive-bulb-c' },
        { x: 60, y: 130, c: '#7dd3fc', cls: 'festive-bulb-a' },
        { x: 82, y: 136, c: '#ff4d5e', cls: 'festive-bulb-b' },
        { x: 96, y: 142, c: '#ffd56b', cls: 'festive-bulb-c' },
      ].map((o, i) => (
        <circle
          key={i}
          cx={o.x}
          cy={o.y}
          r="4.2"
          fill={o.c}
          className={o.cls}
          style={{ animationDelay: `${(i * 0.28).toFixed(2)}s` }}
        />
      ))}
      {/* Glowing topper star */}
      <circle cx="65" cy="20" r="16" fill="#ffd56b" opacity="0.24" className="festive-star" />
      <path
        d="M65 8 L68.5 17 L78 17.5 L70.5 23.5 L73 33 L65 27.5 L57 33 L59.5 23.5 L52 17.5 L61.5 17 Z"
        fill="#ffe07d"
        className="festive-star"
      />
      {/* Gifts under the tree */}
      <g>
        <rect x="26" y="158" width="24" height="22" rx="2" fill="#be123c" />
        <rect x="36" y="158" width="4" height="22" fill="#ffd56b" />
        <rect x="26" y="167" width="24" height="4" fill="#ffd56b" />
      </g>
      <g>
        <rect x="82" y="162" width="22" height="18" rx="2" fill="#047857" />
        <rect x="91" y="162" width="4" height="18" fill="#ffd56b" />
        <rect x="82" y="169" width="22" height="3.5" fill="#ffd56b" />
      </g>
    </svg>
  );
}

/** Tiny golden sparkle burst on click */
export interface SparkleBurst {
  id: number;
  x: number;
  y: number;
}

export function SparkleLayer({ bursts }: { bursts: SparkleBurst[] }) {
  return (
    <div aria-hidden="true" className="pointer-events-none fixed inset-0 z-50 overflow-hidden">
      {bursts.map((b) =>
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map((i) => {
          const angle = (Math.PI * 2 * i) / 10 + (b.id % 5) * 0.2;
          const dist = 22 + (i % 3) * 14;
          const dx = `${Math.cos(angle) * dist}px`;
          const dy = `${Math.sin(angle) * dist}px`;
          const color = BULB_PALETTE[(i + b.id) % BULB_PALETTE.length].color;
          return (
            <span
              key={`${b.id}-${i}`}
              className="festive-sparkle fixed block rounded-full"
              style={
                {
                  left: b.x,
                  top: b.y,
                  width: i % 2 === 0 ? 5.5 : 4,
                  height: i % 2 === 0 ? 5.5 : 4,
                  backgroundColor: color,
                  boxShadow: `0 0 10px ${color}`,
                  '--dx': dx,
                  '--dy': dy,
                } as React.CSSProperties
              }
            />
          );
        })
      )}
    </div>
  );
}

/** Gentle drifting snowflake trail behind pointer */
export interface CursorFlake {
  id: number;
  x: number;
  y: number;
}

export function CursorFlakeTrail({ flakes }: { flakes: CursorFlake[] }) {
  return (
    <div aria-hidden="true" className="pointer-events-none fixed inset-0 z-40 overflow-hidden">
      {flakes.map((f) => (
        <span
          key={f.id}
          className="cursor-flake fixed text-[11px] text-[#e6f5ff]"
          style={{
            left: f.x,
            top: f.y,
            textShadow: '0 0 6px rgba(125,211,252,0.85)',
          }}
        >
          ❄
        </span>
      ))}
    </div>
  );
}
