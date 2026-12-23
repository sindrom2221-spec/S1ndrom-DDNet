import { useEffect, useRef, useState } from 'react';
import { Clapperboard, PenSquare, Power, Settings, SlidersHorizontal, Trash2 } from 'lucide-react';
import { ddnetKeyNameFromCode, KeyBindsMap, S1ndromConfig } from '../config/s1ndromConfig';

type PreviewMode = 'after' | 'compare' | 'before';
type HzTabId = 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7;

const HZ_TABS_LOCALIZED: { id: HzTabId; label: string }[] = [
  { id: 0, label: 'Прицел' },
  { id: 1, label: 'Фриз' },
  { id: 2, label: 'TAS' },
  { id: 3, label: 'Разное' },
  { id: 4, label: 'Визуалы' },
  { id: 5, label: 'Fly Helper' },
  { id: 6, label: 'Дамми' },
  { id: 7, label: 'Тема' },
];

interface GlobalFestivePalette {
  id: 0 | 1 | 2 | 3;
  name: string;
  primary: string;
  accent: string;
  idle: string;
  hover: string;
  topbar: string;
}

const GLOBAL_PALETTES: GlobalFestivePalette[] = [
  {
    id: 0,
    name: 'Рубин и золото',
    primary: '#d12b44',
    accent: '#ffd66b',
    idle: '#12263b',
    hover: '#243850',
    topbar: '#0d1d30',
  },
  {
    id: 1,
    name: 'Северный лёд',
    primary: '#248fd6',
    accent: '#7ee8ff',
    idle: '#0d2438',
    hover: '#183d5c',
    topbar: '#071a2b',
  },
  {
    id: 2,
    name: 'Хвойный изумруд',
    primary: '#109e6e',
    accent: '#ffd66b',
    idle: '#0d2924',
    hover: '#17453a',
    topbar: '#071c19',
  },
  {
    id: 3,
    name: 'Аметист',
    primary: '#7d52e6',
    accent: '#ebb3ff',
    idle: '#1b1533',
    hover: '#2f2454',
    topbar: '#120e24',
  },
];

// Exact pixel bounds measured from public/assets/aistudio/image_a9150be9.png (978 x 690)
// x: 37..797 (w=761), y: 69..689 (h=621)
const SCREEN_W = 978;
const SCREEN_H = 690;
const PANEL_RECT = {
  left: '3.78%',
  top: '10.00%',
  width: '77.81%',
  height: '90.00%',
};

// Measured DDNet top navigation tabs (x in 978px image, y=15..44)
const TOP_NAV_TABS: { label: string; x1: number; x2: number }[] = [
  { label: 'Игра', x1: 12, x2: 118 },
  { label: 'Игроки', x1: 123, x2: 234 },
  { label: 'Информация', x1: 239, x2: 389 },
  { label: 'Браузер', x1: 394, x2: 502 },
  { label: 'Тень', x1: 508, x2: 604 },
  { label: 'Голосование', x1: 609, x2: 750 },
];

// Measured DDNet right settings sidebar buttons (x=822..973, y centers spaced ~44.3px)
const RIGHT_SIDEBAR_BUTTONS: { label: string; y1: number; y2: number; active?: boolean }[] = [
  { label: 'Язык', y1: 118, y2: 150 },
  { label: 'Основное', y1: 162, y2: 194 },
  { label: 'Игрок', y1: 206, y2: 238 },
  { label: 'Тии', y1: 250, y2: 282 },
  { label: 'Отображение', y1: 295, y2: 327 },
  { label: 'Управление', y1: 339, y2: 371 },
  { label: 'Графика', y1: 383, y2: 415 },
  { label: 'Звук', y1: 427, y2: 459 },
  { label: 'DDNet', y1: 471, y2: 503 },
  { label: 'HZ', y1: 515, y2: 548, active: true },
  { label: 'Текстуры', y1: 560, y2: 592 },
  { label: 'Авторы', y1: 604, y2: 636 },
];

function getDaysUntilNewYear(): number {
  const now = new Date();
  const nextYear = new Date(now.getFullYear() + 1, 0, 1);
  return Math.max(0, Math.ceil((nextYear.getTime() - now.getTime()) / 86400000));
}

interface SparkleParticle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  birth: number;
  size: number;
  color: string;
}

function FestiveCanvasOverlayV3({
  width,
  height,
  sparkleTrigger,
}: {
  width: number;
  height: number;
  sparkleTrigger: { seq: number; xPct: number; yPct: number } | null;
}) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const sparklesRef = useRef<SparkleParticle[]>([]);

  useEffect(() => {
    if (!sparkleTrigger) return;
    const now = performance.now() / 1000;
    const cx = sparkleTrigger.xPct * width;
    const cy = sparkleTrigger.yPct * height;
    const palette = ['#ffd56b', '#f2f9ff', '#7fd6ff'];
    for (let i = 0; i < 10; i++) {
      const a = (Math.PI * 2 * i) / 10 + (now % 0.5);
      const sp = 36 + (i % 3) * 24;
      sparklesRef.current.push({
        x: cx,
        y: cy,
        vx: Math.cos(a) * sp,
        vy: Math.sin(a) * sp - 18,
        birth: now,
        size: 2.6 + (i % 2) * 1.6,
        color: palette[i % 3],
      });
    }
    if (sparklesRef.current.length > 60) {
      sparklesRef.current = sparklesRef.current.slice(-60);
    }
  }, [sparkleTrigger, width, height]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    let rafId = 0;
    const start = performance.now();

    const drawSoftGlow = (
      cx: number,
      cy: number,
      rx: number,
      ry: number,
      r: number,
      g: number,
      b: number,
      alpha: number
    ) => {
      ctx.save();
      ctx.translate(cx, cy);
      ctx.scale(1, ry / Math.max(1, rx));
      const grad = ctx.createRadialGradient(0, 0, 0, 0, 0, rx);
      grad.addColorStop(0, `rgba(${r},${g},${b},${alpha})`);
      grad.addColorStop(0.52, `rgba(${r},${g},${b},${alpha * 0.42})`);
      grad.addColorStop(1, `rgba(${r},${g},${b},0)`);
      ctx.fillStyle = grad;
      ctx.beginPath();
      ctx.arc(0, 0, rx, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    };

    const drawStar4 = (cx: number, cy: number, rad: number, color: string) => {
      ctx.save();
      ctx.strokeStyle = color;
      ctx.lineWidth = 1.3;
      ctx.beginPath();
      ctx.moveTo(cx - rad, cy);
      ctx.lineTo(cx + rad, cy);
      ctx.moveTo(cx, cy - rad);
      ctx.lineTo(cx, cy + rad);
      const d = rad * 0.44;
      ctx.moveTo(cx - d, cy - d);
      ctx.lineTo(cx + d, cy + d);
      ctx.moveTo(cx + d, cy - d);
      ctx.lineTo(cx - d, cy + d);
      ctx.stroke();
      ctx.restore();
    };

    const drawBow = (cx: number, cy: number) => {
      ctx.fillStyle = 'rgba(219, 41, 64, 0.96)';
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(cx - 11, cy - 5.8);
      ctx.lineTo(cx - 12, cy + 3.2);
      ctx.lineTo(cx - 2, cy + 1.6);
      ctx.closePath();
      ctx.fill();

      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(cx + 11, cy - 5.8);
      ctx.lineTo(cx + 12, cy + 3.2);
      ctx.lineTo(cx + 2, cy + 1.6);
      ctx.closePath();
      ctx.fill();

      ctx.beginPath();
      ctx.moveTo(cx - 1, cy + 1);
      ctx.lineTo(cx - 7, cy + 11);
      ctx.lineTo(cx - 3.4, cy + 10);
      ctx.lineTo(cx, cy + 2.3);
      ctx.closePath();
      ctx.fill();

      ctx.beginPath();
      ctx.moveTo(cx + 1, cy + 1);
      ctx.lineTo(cx + 7, cy + 11);
      ctx.lineTo(cx + 3.4, cy + 10);
      ctx.lineTo(cx, cy + 2.3);
      ctx.closePath();
      ctx.fill();

      ctx.fillStyle = '#ffd56b';
      ctx.beginPath();
      ctx.arc(cx, cy, 2.7, 0, Math.PI * 2);
      ctx.fill();
    };

    const drawBauble = (
      ax: number,
      ay: number,
      cordLen: number,
      rad: number,
      sway: number,
      rgb: [number, number, number],
      hex: string
    ) => {
      const bx = ax + sway;
      const by = ay + cordLen + rad;
      ctx.strokeStyle = 'rgba(255,213,107,0.84)';
      ctx.lineWidth = 1.25;
      ctx.beginPath();
      ctx.moveTo(ax, ay);
      ctx.lineTo(bx, by - rad - 1.5);
      ctx.stroke();

      drawSoftGlow(bx, by, rad * 2.3, rad * 2.3, rgb[0], rgb[1], rgb[2], 0.25);

      ctx.fillStyle = '#ffd56b';
      ctx.fillRect(bx - 2.8, by - rad - 2.5, 5.6, 3.4);

      ctx.fillStyle = hex;
      ctx.beginPath();
      ctx.arc(bx, by, rad, 0, Math.PI * 2);
      ctx.fill();

      ctx.strokeStyle = 'rgba(255,213,107,0.72)';
      ctx.lineWidth = 1.1;
      ctx.beginPath();
      ctx.moveTo(bx - rad * 0.88, by);
      ctx.lineTo(bx + rad * 0.88, by);
      ctx.stroke();

      ctx.fillStyle = 'rgba(255,255,255,0.8)';
      ctx.beginPath();
      ctx.arc(bx - rad * 0.34, by - rad * 0.34, rad * 0.26, 0, Math.PI * 2);
      ctx.fill();
    };

    const drawMiniTree = (
      bx: number,
      by: number,
      scale: number,
      t: number,
      withGifts: boolean
    ) => {
      const sway = Math.sin(t * 1.1) * 1.6 * scale;
      drawSoftGlow(bx, by - 50 * scale, 62 * scale, 64 * scale, 16, 185, 129, 0.17);

      ctx.fillStyle = '#52301c';
      ctx.fillRect(bx - 5 * scale, by - 12 * scale, 10 * scale, 13 * scale);

      for (let tier = 0; tier < 3; tier++) {
        const hw = (36 - tier * 8.4) * scale;
        const yBot = by - (10 + tier * 23) * scale;
        const yTop = yBot - (34 - tier * 2) * scale;
        const tipX = bx + sway * (0.4 + tier * 0.3);

        ctx.fillStyle = tier === 2 ? '#1d724e' : '#0d3828';
        ctx.beginPath();
        ctx.moveTo(tipX, yTop);
        ctx.lineTo(bx - hw, yBot);
        ctx.lineTo(bx + hw, yBot);
        ctx.closePath();
        ctx.fill();

        ctx.fillStyle = 'rgba(242,250,255,0.82)';
        ctx.beginPath();
        ctx.moveTo(tipX, yTop + 2 * scale);
        ctx.lineTo(bx - hw, yBot);
        ctx.lineTo(bx - hw * 0.54, yBot - 4.2 * scale);
        ctx.closePath();
        ctx.fill();

        ctx.beginPath();
        ctx.moveTo(tipX, yTop + 2 * scale);
        ctx.lineTo(bx + hw, yBot);
        ctx.lineTo(bx + hw * 0.54, yBot - 4.2 * scale);
        ctx.closePath();
        ctx.fill();
      }

      ctx.strokeStyle = 'rgba(255,213,107,0.68)';
      ctx.lineWidth = 1.45;
      ctx.beginPath();
      ctx.moveTo(bx - 21 * scale, by - 26 * scale);
      ctx.lineTo(bx + 22 * scale, by - 35 * scale);
      ctx.moveTo(bx - 15 * scale, by - 49 * scale);
      ctx.lineTo(bx + 16 * scale, by - 56 * scale);
      ctx.stroke();

      const orns: [number, number, [number, number, number], string][] = [
        [bx - 12 * scale, by - 25 * scale, [255, 76, 94], '#ff4c5e'],
        [bx + 11 * scale, by - 21 * scale, [255, 213, 107], '#ffd56b'],
        [bx - 8 * scale, by - 43 * scale, [127, 214, 255], '#7fd6ff'],
        [bx + 9 * scale, by - 47 * scale, [255, 76, 94], '#ff4c5e'],
        [bx + sway * 0.6, by - 64 * scale, [255, 213, 107], '#ffd56b'],
      ];
      orns.forEach(([ox, oy, rgb, hex], i) => {
        const pulse = 0.55 + 0.45 * (0.5 + 0.5 * Math.sin(t * 2.6 + i * 1.3));
        drawSoftGlow(ox, oy, 6.2 * scale, 6.2 * scale, rgb[0], rgb[1], rgb[2], 0.36 * pulse);
        ctx.globalAlpha = 0.96 * pulse;
        ctx.fillStyle = hex;
        ctx.beginPath();
        ctx.arc(ox, oy, 2.75 * scale, 0, Math.PI * 2);
        ctx.fill();
        ctx.globalAlpha = 1;
      });

      const sx = bx + sway;
      const sy = by - 91 * scale;
      const sPulse = 0.72 + 0.28 * Math.sin(t * 3.1);
      drawSoftGlow(sx, sy, 13 * scale, 13 * scale, 255, 213, 107, 0.42 * sPulse);
      drawStar4(sx, sy, 7 * scale, `rgba(255,213,107,${sPulse})`);

      if (withGifts) {
        // 3 wrapped gifts with gold ribbons
        ctx.fillStyle = '#db2940';
        ctx.fillRect(bx - 28 * scale, by - 12 * scale, 14.5 * scale, 12 * scale);
        ctx.fillStyle = '#10b981';
        ctx.fillRect(bx + 12 * scale, by - 11 * scale, 13 * scale, 11 * scale);
        ctx.fillStyle = '#3b82f6';
        ctx.fillRect(bx - 10 * scale, by - 9.5 * scale, 11 * scale, 9.5 * scale);
        ctx.fillStyle = '#ffd56b';
        ctx.fillRect(bx - 21.8 * scale, by - 12 * scale, 2.2 * scale, 12 * scale);
        ctx.fillRect(bx + 17.5 * scale, by - 11 * scale, 2.1 * scale, 11 * scale);
        ctx.fillRect(bx - 5.5 * scale, by - 9.5 * scale, 1.9 * scale, 9.5 * scale);
      }
    };

    const drawCozyCabin = (bxRight: number, by: number, scale: number, t: number) => {
      const cw = 52 * scale;
      const ch = 28 * scale;
      const x = bxRight - cw;
      const y = by - ch;

      // Chimney + rising smoke puffs
      const cx = x + cw * 0.68;
      const cy = y - 16 * scale;
      ctx.fillStyle = '#473029';
      ctx.fillRect(cx, cy, 7.5 * scale, 13 * scale);
      for (let i = 0; i < 4; i++) {
        const phase = (t * 0.52 + i * 0.25) % 1;
        const px =
          cx +
          3.8 * scale +
          Math.sin(t * 1.3 + i) * 5.5 * phase +
          phase * 11 * scale;
        const py = cy - phase * 30 * scale;
        const rad = (3.2 + phase * 6) * scale;
        ctx.fillStyle = `rgba(225,240,255,${(1 - phase) * 0.24})`;
        ctx.beginPath();
        ctx.arc(px, py, rad, 0, Math.PI * 2);
        ctx.fill();
      }

      // Log wall body
      ctx.fillStyle = '#38241b';
      ctx.beginPath();
      ctx.roundRect(x, y, cw, ch, 2);
      ctx.fill();

      // Pitched roof + snow layer
      ctx.fillStyle = '#291a14';
      ctx.beginPath();
      ctx.moveTo(x + cw * 0.5, y - 19 * scale);
      ctx.lineTo(x - 6.5 * scale, y + 2 * scale);
      ctx.lineTo(x + cw + 6.5 * scale, y + 2 * scale);
      ctx.closePath();
      ctx.fill();

      ctx.fillStyle = 'rgba(240,249,255,0.92)';
      ctx.beginPath();
      ctx.moveTo(x + cw * 0.5, y - 20 * scale);
      ctx.lineTo(x - 7.5 * scale, y + 1.5 * scale);
      ctx.lineTo(x + cw + 7.5 * scale, y + 1.5 * scale);
      ctx.lineTo(x + cw * 0.5, y - 13 * scale);
      ctx.closePath();
      ctx.fill();

      // Flickering warm amber window
      const flicker = 0.84 + 0.16 * Math.sin(t * 5.2) * Math.cos(t * 3.1);
      const wx = x + cw * 0.2;
      const wy = y + 9 * scale;
      const ww = 13 * scale;
      const wh = 10.5 * scale;
      drawSoftGlow(wx + ww * 0.5, wy + wh * 0.5, 24 * scale, 18 * scale, 255, 199, 82, 0.36 * flicker);
      ctx.fillStyle = `rgba(255,205,94,${flicker})`;
      ctx.beginPath();
      ctx.roundRect(wx, wy, ww, wh, 1.5);
      ctx.fill();
      // Window cross muntin
      ctx.strokeStyle = '#5b3923';
      ctx.lineWidth = 1.1;
      ctx.beginPath();
      ctx.moveTo(wx + ww * 0.5, wy);
      ctx.lineTo(wx + ww * 0.5, wy + wh);
      ctx.moveTo(wx, wy + wh * 0.5);
      ctx.lineTo(wx + ww, wy + wh * 0.5);
      ctx.stroke();

      // Wooden door
      ctx.fillStyle = '#5c331e';
      ctx.fillRect(x + cw * 0.62, y + 11 * scale, 10.5 * scale, 17 * scale);
    };

    const render = () => {
      const t = (performance.now() - start) / 1000;
      const nowAbs = performance.now() / 1000;
      const W = width;
      const H = height;
      ctx.clearRect(0, 0, W, H);

      const r = 8;
      ctx.save();
      ctx.beginPath();
      ctx.roundRect(0, 0, W, H, r);
      ctx.clip();

      ctx.fillStyle = 'rgba(6, 15, 27, 0.91)';
      ctx.fillRect(0, 0, W, H);

      // 1. Soft aurora ribbons
      const shift = Math.sin(t * 0.42) * 30;
      drawSoftGlow(W * 0.25 + shift, H * 0.15, W * 0.38, H * 0.24, 16, 185, 129, 0.2);
      drawSoftGlow(W * 0.75 - shift, H * 0.20, W * 0.40, H * 0.27, 76, 148, 250, 0.18);
      drawSoftGlow(W * 0.52, H * 0.58, W * 0.44, H * 0.32, 255, 214, 107, 0.085);

      // 2. Shooting star comet every 6.5s
      const cycle = t % 6.5;
      if (cycle < 1.15) {
        const u = cycle / 1.15;
        const alpha = (u < 0.2 ? u / 0.2 : 1 - (u - 0.2) / 0.8) * 0.88;
        const hx = W * (0.14 + 0.64 * u);
        const hy = 46 + H * 0.19 * u;
        const grad = ctx.createLinearGradient(hx - 74, hy - 26, hx, hy);
        grad.addColorStop(0, 'rgba(235,248,255,0)');
        grad.addColorStop(1, `rgba(255,248,220,${alpha})`);
        ctx.strokeStyle = grad;
        ctx.lineWidth = 2.1;
        ctx.beginPath();
        ctx.moveTo(hx - 74, hy - 26);
        ctx.lineTo(hx, hy);
        ctx.stroke();
        drawSoftGlow(hx, hy, 12, 12, 255, 213, 107, alpha * 0.6);
        drawStar4(hx, hy, 4.6, `rgba(255,250,230,${alpha})`);
      }

      // 3. Two-depth rolling snow hills
      ctx.fillStyle = 'rgba(15, 38, 61, 0.65)';
      ctx.beginPath();
      ctx.moveTo(0, H);
      for (let i = 0; i <= 42; i++) {
        const u = i / 42;
        const hh = Math.max(8, 28 + 14 * Math.sin(u * 3.8 + 0.2) + 5 * Math.cos(u * 8.2));
        ctx.lineTo(u * W, H - hh);
      }
      ctx.lineTo(W, H);
      ctx.closePath();
      ctx.fill();

      ctx.fillStyle = 'rgba(28, 62, 92, 0.72)';
      ctx.beginPath();
      ctx.moveTo(0, H);
      for (let i = 0; i <= 42; i++) {
        const u = i / 42;
        const hh = Math.max(6, 15 + 9 * Math.sin(u * 4.8 + 1.8));
        ctx.lineTo(u * W, H - hh);
      }
      ctx.lineTo(W, H);
      ctx.closePath();
      ctx.fill();

      // 4. Cozy winter scene: hero tree under Дамми + cabin + companion pine
      drawMiniTree(84, H - 17, 1.38, t, true);
      drawCozyCabin(W - 22, H - 14, 1.05, t);
      drawMiniTree(W - 96, H - 17, 0.74, t + 1.1, false);

      // 5. Two-depth wind-reactive parallax snowfall + twinkling ice stars
      const wind = Math.sin(t * 0.35) * 16;
      for (let i = 0; i < 48; i++) {
        const seed = i * 19.37;
        const near = i % 3 === 0;
        const speed = (near ? 22 : 11) + (i % 4) * 4.5;
        const innerH = Math.max(40, H - 28);
        const yNorm = (t * speed + seed * 27) % innerH;
        const xBase = (seed * 83) % Math.max(40, W - 20);
        const x = Math.max(
          9,
          Math.min(
            W - 9,
            10 + xBase + wind * (near ? 1 : 0.45) + Math.sin(t * 0.95 + seed) * 10
          )
        );
        const y = 18 + yNorm;
        const alpha = near ? 0.5 : 0.25;
        if (i % 8 === 0) {
          const twinkle = 0.55 + 0.45 * Math.sin(t * 2.4 + seed);
          drawStar4(x, y, near ? 3.5 : 2.2, `rgba(242,250,255,${alpha * twinkle})`);
        } else {
          ctx.fillStyle = `rgba(235,247,255,${alpha})`;
          ctx.beginPath();
          ctx.arc(x, y, near ? 2.1 : 1.1, 0, Math.PI * 2);
          ctx.fill();
        }
      }

      // 6. Lush pine garland + red holly berries
      const swags = 3;
      const inset = 8;
      const gw = W - inset * 2;
      const segW = gw / swags;
      const wirePt = (tGlobal: number): [number, number] => {
        const seg = Math.min(swags - 1, Math.floor(tGlobal * swags));
        const lt = tGlobal * swags - seg;
        const x0 = inset + seg * segW;
        const x2 = x0 + segW;
        const cx = (x0 + x2) * 0.5;
        const topY = 8;
        const cy = topY + 28;
        const inv = 1 - lt;
        return [
          inv * inv * x0 + 2 * inv * lt * cx + lt * lt * x2,
          inv * inv * topY + 2 * inv * lt * cy + lt * lt * topY,
        ];
      };

      const needleSteps = 70;
      for (let i = 0; i < needleSteps; i++) {
        const [ax, ay] = wirePt(i / needleSteps);
        const [bx, by] = wirePt((i + 1) / needleSteps);
        ctx.strokeStyle = '#0d3828';
        ctx.lineWidth = 4.6;
        ctx.beginPath();
        ctx.moveTo(ax, ay + 1.5);
        ctx.lineTo(bx, by + 1.5);
        ctx.stroke();

        ctx.strokeStyle = i % 2 === 0 ? '#1d724e' : '#0d3828';
        ctx.lineWidth = 1.65;
        const fan = i % 2 === 0 ? 7.0 : 5.4;
        ctx.beginPath();
        ctx.moveTo(ax, ay + 1.5);
        ctx.lineTo(ax - 3.8, ay + 1.5 + fan);
        ctx.moveTo(ax, ay + 1.5);
        ctx.lineTo(ax + 3.8, ay + 0.3 + fan);
        ctx.stroke();
      }

      // Red holly berry clusters
      for (let i = 0; i < 6; i++) {
        const [bx, by] = wirePt((i + 0.5) / 6);
        ctx.fillStyle = '#db2940';
        ctx.beginPath();
        ctx.arc(bx - 2.6, by + 2.5, 2.0, 0, Math.PI * 2);
        ctx.arc(bx + 2.6, by + 2.5, 2.0, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#ff4c5e';
        ctx.beginPath();
        ctx.arc(bx, by + 0.2, 2.0, 0, Math.PI * 2);
        ctx.fill();
      }

      // 7. Crystal icicles tucked beneath snow ledge
      for (let i = 0; i < 13; i++) {
        const ix = 18 + ((i + 0.5) / 13) * (W - 36);
        const ih = 8 + ((i * 7 + 3) % 5) * 3.4;
        const iw = 2.4 + (i % 2) * 1.1;
        ctx.fillStyle = 'rgba(173, 230, 255, 0.46)';
        ctx.beginPath();
        ctx.moveTo(ix - iw, 8);
        ctx.lineTo(ix + iw, 8);
        ctx.lineTo(ix, 8 + ih);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = 'rgba(245, 252, 255, 0.65)';
        ctx.beginPath();
        ctx.moveTo(ix - iw * 0.35, 8);
        ctx.lineTo(ix, 8);
        ctx.lineTo(ix, 8 + ih * 0.72);
        ctx.closePath();
        ctx.fill();
      }

      // 8. Seamless snow drift cap
      ctx.fillStyle = 'rgba(242, 250, 255, 0.94)';
      ctx.beginPath();
      ctx.moveTo(0, 0);
      for (let i = 0; i <= 60; i++) {
        const u = i / 60;
        const d = 7.5 + 2.8 * Math.sin(u * 21) + 1.5 * Math.cos(u * 9);
        ctx.lineTo(u * W, d);
      }
      ctx.lineTo(W, 0);
      ctx.closePath();
      ctx.fill();

      // 9. Chasing soft multi-layer fairy bulbs
      const palette: [number, number, number][] = [
        [255, 76, 94],
        [255, 213, 107],
        [16, 185, 129],
        [127, 214, 255],
      ];
      for (let i = 0; i < 17; i++) {
        const [px, py] = wirePt((i + 0.5) / 17);
        const rgb = palette[i % 4];
        const phase = t * 2.8 - i * 0.55;
        const twinkle = 0.5 + 0.5 * (0.5 + 0.5 * Math.sin(phase));
        const by = py + 7;
        drawSoftGlow(px, by, 18, 18, rgb[0], rgb[1], rgb[2], 0.45 * twinkle);
        ctx.fillStyle = `rgba(${rgb[0]},${rgb[1]},${rgb[2]},${0.97 * twinkle})`;
        ctx.beginPath();
        ctx.arc(px, by, 4.2, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = `rgba(255,255,255,${0.9 * twinkle})`;
        ctx.beginPath();
        ctx.arc(px - 1.2, by - 1.2, 1.15, 0, Math.PI * 2);
        ctx.fill();
      }

      // 10. Velvet bows at swag peaks
      const [b1x, b1y] = wirePt(1 / 3);
      const [b2x, b2y] = wirePt(2 / 3);
      drawBow(b1x, b1y + 1.5);
      drawBow(b2x, b2y + 1.5);

      // 11. Three swaying baubles cleanly above the header
      const sway = Math.sin(t * 1.45) * 2.4;
      drawBauble(20, 9, 17, 7.0, sway, [255, 76, 94], '#ff4c5e');
      drawBauble(W - 20, 9, 17, 7.0, -sway, [255, 213, 107], '#ffd56b');
      drawBauble(W - 46, 11, 11, 5.4, sway * 0.8, [16, 185, 129], '#10b981');

      // 12. Delicate golden filigree bottom corners
      ctx.strokeStyle = 'rgba(255,213,107,0.65)';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.moveTo(9, H - 9);
      ctx.lineTo(36, H - 9);
      ctx.moveTo(9, H - 9);
      ctx.lineTo(9, H - 36);
      ctx.moveTo(W - 9, H - 9);
      ctx.lineTo(W - 36, H - 9);
      ctx.moveTo(W - 9, H - 9);
      ctx.lineTo(W - 9, H - 36);
      ctx.stroke();

      ctx.fillStyle = 'rgba(255,213,107,0.85)';
      ctx.beginPath();
      ctx.arc(10.5, H - 10.5, 2.3, 0, Math.PI * 2);
      ctx.arc(W - 10.5, H - 10.5, 2.3, 0, Math.PI * 2);
      ctx.fill();

      // 13. Click sparkle bursts
      sparklesRef.current = sparklesRef.current.filter((s) => {
        const age = nowAbs - s.birth;
        if (age < 0 || age > 0.6) return false;
        const p = age / 0.6;
        const a = (1 - p) * (1 - p);
        const sx = s.x + s.vx * age;
        const sy = s.y + s.vy * age + 42 * age * age;
        ctx.globalAlpha = a;
        drawStar4(sx, sy, s.size * (1 + 0.5 * (1 - p)), s.color);
        ctx.globalAlpha = 1;
        return true;
      });

      ctx.restore();

      ctx.strokeStyle = 'rgba(255,217,115,0.32)';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.roundRect(0.75, 0.75, W - 1.5, H - 1.5, r);
      ctx.stroke();

      rafId = requestAnimationFrame(render);
    };

    rafId = requestAnimationFrame(render);
    return () => cancelAnimationFrame(rafId);
  }, [width, height]);

  return (
    <canvas
      ref={canvasRef}
      width={width}
      height={height}
      className="pointer-events-none absolute inset-0 h-full w-full"
    />
  );
}

const TAB_ACCENTS: Record<HzTabId, string> = {
  0: '#ff4c6b', // Aim — ruby crimson
  1: '#57c7ff', // Avoid — frost cyan
  2: '#ffd66b', // TAS — royal gold
  3: '#1fd496', // Misc — emerald mint
  4: '#a68cfa', // Visuals — aurora violet
  5: '#80d6ff', // Fly Helper — ice blue
  6: '#ff8a5c', // Dummy — candy coral
  7: '#ffd66b', // Theme — global festive gold (overridden by active palette)
};

function hexToRgba(hex: string, alpha: number): string {
  const clean = hex.replace('#', '');
  const r = parseInt(clean.slice(0, 2), 16);
  const g = parseInt(clean.slice(2, 4), 16);
  const b = parseInt(clean.slice(4, 6), 16);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

function tabActiveFill(hex: string): string {
  const clean = hex.replace('#', '');
  const r = Math.round(parseInt(clean.slice(0, 2), 16) * 0.42 + 15);
  const g = Math.round(parseInt(clean.slice(2, 4), 16) * 0.28 + 13);
  const b = Math.round(parseInt(clean.slice(4, 6), 16) * 0.34 + 20);
  return `rgba(${r}, ${g}, ${b}, 0.94)`;
}

function FestivePillToggle({
  checked,
  label,
  card = true,
  compact = false,
  onToggle,
}: {
  checked: boolean;
  label: string;
  card?: boolean;
  compact?: boolean;
  onToggle: (e: React.MouseEvent<HTMLButtonElement>) => void;
}) {
  return (
    <button
      type="button"
      onClick={onToggle}
      className={`festive-btn group flex ${
        compact ? 'h-[24px]' : 'h-[28px]'
      } w-full items-center gap-[9px] rounded-[5px] px-[6px] text-left cursor-pointer ${
        card
          ? 'bg-[#0e233a]/48 hover:bg-[#1b3f61]/62'
          : 'hover:bg-white/[0.06]'
      }`}
    >
      <span
        className={`relative flex h-[16px] w-[30px] shrink-0 items-center rounded-full border transition-all duration-200 ${
          checked
            ? 'border-[#52eab4]/60 bg-[#10b981] shadow-[0_0_10px_rgba(16,185,129,0.52)]'
            : 'border-[#9ec7f2]/25 bg-[#081524]/92'
        }`}
      >
        <span
          className={`h-[11px] w-[11px] rounded-full transition-transform duration-200 ${
            checked
              ? 'translate-x-[15px] bg-[#fffdf5] ring-1 ring-[#ffd56b]/70 shadow-sm'
              : 'translate-x-[2px] bg-[#b8cfe5]/90'
          }`}
        />
      </span>
      <span className="truncate text-[12.6px] leading-none text-white/95">
        {label}
      </span>
    </button>
  );
}

function DdnetNativeBindRow({
  index,
  label,
  boundKey,
  compact = false,
  festive,
  onBind,
}: {
  index: number;
  label: string;
  boundKey?: string;
  compact?: boolean;
  festive: boolean;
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

  return (
    <div
      className={`flex ${
        compact ? 'h-[25px]' : 'h-[28px]'
      } items-center justify-between gap-3 rounded-[6px] pr-[3px] ${
        festive
          ? 'border border-[#bae0ff]/10 bg-[#0e233a]/48 pl-[9px]'
          : 'pl-[2px]'
      }`}
    >
      <span className="w-[46%] truncate text-[12px] leading-none text-white/92">
        {label}
      </span>
      <div className="flex flex-1 items-center gap-1">
        <button
          type="button"
          onClick={() => setListening((v) => !v)}
          className={`flex ${
            compact ? 'h-[19px]' : 'h-[21px]'
          } flex-1 items-center justify-center rounded-[4px] font-mono text-[11px] font-medium whitespace-nowrap transition-colors cursor-pointer ${
            listening
              ? 'festive-listening border border-[#ffd56b] bg-[#8f5e0c]/90 text-[#fffbe6]'
              : festive
              ? 'border border-[#bae0ff]/20 bg-[#0b1f33]/80 text-[#eef6ff] hover:border-[#ffd56b]/55 hover:bg-[#143352]/90'
              : 'bg-[#9aa0a6]/88 text-[#111]'
          }`}
        >
          {listening
            ? 'Клавиша…'
            : boundKey
            ? boundKey.toUpperCase()
            : '—'}
        </button>
        <button
          type="button"
          onClick={() => onBind(index, null)}
          title="Очистить бинд"
          aria-label={`Очистить бинд: ${label}`}
          className={`flex ${
            compact ? 'h-[19px] w-[21px]' : 'h-[21px] w-[23px]'
          } shrink-0 items-center justify-center rounded-[4px] transition-colors cursor-pointer ${
            festive
              ? 'border border-[#bae0ff]/18 bg-[#0b1f33]/80 text-[#b9d6ef] hover:border-[#ff4d5e]/60 hover:bg-[#5c1620]/80 hover:text-white'
              : 'bg-white/92 text-[#222] hover:bg-white'
          }`}
        >
          <Trash2 className="h-3 w-3" />
        </button>
      </div>
    </div>
  );
}

function SectionTitle({
  title,
  kicker,
  accent,
  festive,
}: {
  title: string;
  kicker?: string;
  accent: string;
  festive: boolean;
}) {
  return (
    <div className="mt-[4px] flex shrink-0 flex-col">
      <div className="flex h-[25px] items-center justify-between gap-2">
        <span
          className="truncate text-[14px] font-semibold leading-none tracking-tight"
          style={{ color: festive ? accent : '#ffffff' }}
        >
          {title}
        </span>
        {festive && kicker && (
          <span className="shrink-0 text-[10.5px] font-medium text-[#9ec0de]/85">
            {kicker}
          </span>
        )}
      </div>
      {festive && (
        <div
          className="mb-[4px] h-[1px] w-full"
          style={{ backgroundColor: hexToRgba(accent, 0.24) }}
        />
      )}
    </div>
  );
}

function NoteCard({
  text,
  festive,
}: {
  text: string;
  festive: boolean;
}) {
  if (!festive) {
    return (
      <p className="mt-1 text-[12px] leading-snug text-white/85">{text}</p>
    );
  }
  return (
    <div className="mt-[4px] mb-[2px] flex min-h-[38px] items-center rounded-[6px] border border-[#bae0ff]/12 bg-[#0a1a2c]/65 px-[11px] py-[7px]">
      <p className="text-[11.5px] leading-[1.42] text-[#cfe5fb]/92">{text}</p>
    </div>
  );
}

function SliderRow({
  label,
  value,
  min,
  max,
  unit,
  accent,
  festive,
  onChange,
}: {
  label: string;
  value: number;
  min: number;
  max: number;
  unit: string;
  accent: string;
  festive: boolean;
  onChange: (val: number) => void;
}) {
  const pct = max > min ? ((value - min) / (max - min)) * 100 : 0;
  return (
    <div
      className={`flex h-[30px] items-center gap-3 rounded-[6px] pr-[6px] ${
        festive
          ? 'border border-[#bae0ff]/10 bg-[#0e233a]/48 pl-[10px]'
          : 'pl-[2px]'
      }`}
    >
      <span className="w-[178px] shrink-0 truncate text-[12px] leading-none text-white/92">
        {label}
      </span>
      <div className="relative flex h-[20px] flex-1 items-center rounded-[5px] bg-[#05101d]/90">
        {festive ? (
          <>
            <div
              className="pointer-events-none absolute bottom-0 left-0 top-0 overflow-hidden rounded-[5px]"
              style={{
                width: `${Math.max(5, pct)}%`,
                backgroundColor: hexToRgba(accent, 0.88),
              }}
            >
              <div className="h-[42%] w-full rounded-t-[4px] bg-white/20" />
            </div>
            <span
              className="pointer-events-none absolute top-1/2 z-10 h-[12px] w-[12px] -translate-x-1/2 -translate-y-1/2 rounded-full border-2 bg-[#f0f9ff]"
              style={{
                left: `${Math.max(3, Math.min(97, pct))}%`,
                borderColor: accent,
                boxShadow: `0 0 8px ${hexToRgba(accent, 0.72)}`,
              }}
            />
          </>
        ) : (
          <div
            className="pointer-events-none absolute bottom-0 left-0 top-0 rounded-[5px] bg-white/35"
            style={{ width: `${pct}%` }}
          />
        )}
        <input
          type="range"
          min={min}
          max={max}
          value={value}
          onChange={(e) => onChange(Number(e.target.value))}
          aria-label={label}
          className="absolute inset-0 z-20 h-full w-full cursor-pointer opacity-0"
        />
        <span className="pointer-events-none absolute right-2 top-1/2 z-10 -translate-y-1/2 font-mono text-[10.5px] font-semibold tabular-nums text-white drop-shadow-[0_1px_2px_rgba(0,0,0,0.95)]">
          {value}
          {unit}
        </span>
      </div>
    </div>
  );
}

function InGameV3Panel({
  config,
  binds,
  onUpdate,
  onBind,
}: {
  config: S1ndromConfig;
  binds: KeyBindsMap;
  onUpdate: <K extends keyof S1ndromConfig>(k: K, v: S1ndromConfig[K]) => void;
  onBind: (index: number, key: string | null) => void;
}) {
  const [tab, setTab] = useState<HzTabId>(7);
  const festive = config.cl_hz_festive;
  const globalPal = GLOBAL_PALETTES[config.cl_hz_festive_palette] ?? GLOBAL_PALETTES[0];
  const panelRef = useRef<HTMLDivElement | null>(null);
  const [sparkle, setSparkle] = useState<{
    seq: number;
    xPct: number;
    yPct: number;
  } | null>(null);
  const seqRef = useRef(0);
  const daysLeft = getDaysUntilNewYear();
  const accent = tab === 7 ? globalPal.accent : TAB_ACCENTS[tab];

  const triggerSparkle = (e: React.MouseEvent<HTMLElement>) => {
    const rect = panelRef.current?.getBoundingClientRect();
    if (!rect || rect.width <= 0 || rect.height <= 0) return;
    setSparkle({
      seq: ++seqRef.current,
      xPct: (e.clientX - rect.left) / rect.width,
      yPct: (e.clientY - rect.top) / rect.height,
    });
  };

  const keyOf = (idx: number) => binds[idx] ?? '';

  return (
    <div
      ref={panelRef}
      className="relative h-full w-full select-none overflow-hidden rounded-[8px]"
    >
      {festive ? (
        <FestiveCanvasOverlayV3 width={761} height={621} sparkleTrigger={sparkle} />
      ) : (
        <div className="absolute inset-0 rounded-[8px] bg-[#000000]/72" />
      )}

      <div
        className={`relative z-10 flex h-full w-full flex-col px-[16px] pb-[14px] ${
          festive ? 'pt-[42px]' : 'pt-[14px]'
        }`}
      >
        {/* Header: HZ + quiet unboxed countdown + Festive toggle */}
        <div className="flex h-[32px] shrink-0 items-center justify-between gap-3">
          <div className="flex min-w-0 items-center gap-2">
            <span
              className={`text-[19px] font-bold leading-none tracking-tight ${
                festive ? 'text-[#ffd56b]' : 'text-white'
              }`}
            >
              HZ
            </span>
            {festive && (
              <>
                <span aria-hidden="true" className="text-[#bae0ff]/35">
                  ·
                </span>
                <span className="truncate text-[11.5px] font-medium tabular-nums text-[#d6ebff]/88">
                  {daysLeft > 0 ? `До Нового года: ${daysLeft} дн.` : 'С Новым годом!'}
                </span>
              </>
            )}
          </div>
          <div className="shrink-0">
            <FestivePillToggle
              checked={festive}
              label="Новогодняя тема"
              card={false}
              onToggle={(e) => {
                triggerSparkle(e);
                onUpdate('cl_hz_festive', !config.cl_hz_festive);
              }}
            />
          </div>
        </div>

        {festive && (
          <div
            className="mb-[9px] mt-[2px] h-[1px] w-full transition-colors duration-200"
            style={{ backgroundColor: hexToRgba(accent, 0.28) }}
          />
        )}

        <div className="flex min-h-0 flex-1 gap-[14px]">
          {/* Sidebar */}
          <div className="flex w-[124px] shrink-0 flex-col gap-[5px]">
            {HZ_TABS_LOCALIZED.map((item) => {
              const active = tab === item.id;
              const tabCol = item.id === 7 ? globalPal.primary : TAB_ACCENTS[item.id];
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={(e) => {
                    triggerSparkle(e);
                    setTab(item.id);
                  }}
                  style={
                    festive && active
                      ? {
                          backgroundColor: tabActiveFill(tabCol),
                          borderColor: hexToRgba(tabCol, 0.85),
                          boxShadow: `0 0 14px ${hexToRgba(tabCol, 0.36)}`,
                        }
                      : undefined
                  }
                  className={`relative flex h-[32px] items-center justify-center rounded-[6px] px-2.5 text-[12px] leading-none whitespace-nowrap transition-all cursor-pointer ${
                    festive
                      ? active
                        ? 'festive-btn festive-btn-active border font-semibold text-[#fffaf0]'
                        : 'festive-btn border border-[#9ac8f2]/14 bg-[#0c2036]/74 font-medium text-[#d8ebfc]/90 hover:-translate-y-[1px] hover:bg-[#173858]/86'
                      : active
                      ? 'bg-[#666]/85 font-medium text-white'
                      : 'bg-[#222]/65 text-white/80 hover:bg-[#333]/80'
                  }`}
                >
                  {festive && active && (
                    <span className="pointer-events-none absolute -top-[1.5px] left-[16px] right-[16px] h-[3px] rounded-full bg-[#eff8ff]/90 shadow-[0_0_4px_rgba(255,255,255,0.45)]" />
                  )}
                  <span className="truncate">{item.label}</span>
                </button>
              );
            })}
          </div>

          {/* Content area */}
          <div className="flex min-w-0 flex-1 flex-col gap-[3.5px] overflow-y-auto pr-1">
            {tab === 0 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Хук-аим"
                  kicker="Прицеливание"
                />
                <FestivePillToggle
                  checked={config.cl_hook_aim}
                  label="Включить хук-аим"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hook_aim', !config.cl_hook_aim);
                  }}
                />
                <FestivePillToggle
                  checked={config.cl_hook_aim_show_fov}
                  label="Показывать FOV"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hook_aim_show_fov', !config.cl_hook_aim_show_fov);
                  }}
                />
                <SliderRow
                  festive={festive}
                  accent={accent}
                  label="Угол FOV"
                  value={config.cl_hook_aim_fov}
                  min={5}
                  max={180}
                  unit="°"
                  onChange={(v) => onUpdate('cl_hook_aim_fov', v)}
                />
                <DdnetNativeBindRow
                  index={0}
                  festive={festive}
                  label="Бинд хук-аима"
                  boundKey={keyOf(0)}
                  onBind={onBind}
                />
                <DdnetNativeBindRow
                  index={1}
                  festive={festive}
                  label="Бинд отображения FOV"
                  boundKey={keyOf(1)}
                  onBind={onBind}
                />
                <NoteCard
                  festive={festive}
                  text="FOV — визуальный сектор. Хук-аим проверяет линию видимости и корректирует прицел только при удержании хука."
                />
              </>
            )}

            {tab === 1 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Избегать фриза"
                  kicker="Защита"
                />
                <FestivePillToggle
                  checked={config.cl_avoid_freeze}
                  label="Включить Avoid Freeze"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_avoid_freeze', !config.cl_avoid_freeze);
                  }}
                />
                <DdnetNativeBindRow
                  index={3}
                  festive={festive}
                  label="Бинд Avoid Freeze"
                  boundKey={keyOf(3)}
                  onBind={onBind}
                />
                <SliderRow
                  festive={festive}
                  accent={accent}
                  label="Окно реакции"
                  value={config.cl_hz_avoid_lookahead}
                  min={1}
                  max={20}
                  unit=" тик."
                  onChange={(v) => onUpdate('cl_hz_avoid_lookahead', v)}
                />
                <NoteCard
                  festive={festive}
                  text="Предиктор использует локальную физику DDNet. Телепорты, импульсы и правки сервера могут влиять на результат."
                />
              </>
            )}

            {tab === 2 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="TAS — тестовый режим"
                  kicker="Локально"
                />
                <FestivePillToggle
                  checked={config.cl_hz_test_mode}
                  label="Включить приватный тестовый режим"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hz_test_mode', !config.cl_hz_test_mode);
                  }}
                />
                <DdnetNativeBindRow
                  index={8}
                  festive={festive}
                  label="Бинд тестового режима"
                  boundKey={keyOf(8)}
                  onBind={onBind}
                />
                <NoteCard
                  festive={festive}
                  text="Используй только на своём или разрешённом тестовом сервере."
                />
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Управление TAS"
                  kicker="Запись и повтор"
                />
                <DdnetNativeBindRow
                  index={9}
                  festive={festive}
                  label="Начать запись"
                  boundKey={keyOf(9)}
                  onBind={onBind}
                />
                <DdnetNativeBindRow
                  index={10}
                  festive={festive}
                  label="Воспроизвести запись"
                  boundKey={keyOf(10)}
                  onBind={onBind}
                />
                <DdnetNativeBindRow
                  index={11}
                  festive={festive}
                  label="Остановить TAS"
                  boundKey={keyOf(11)}
                  onBind={onBind}
                />
                <NoteCard
                  festive={festive}
                  text="Запись хранит до 60 секунд ввода в памяти. Команды: hz_tas_record, hz_tas_play, hz_tas_stop."
                />
              </>
            )}

            {tab === 3 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Перемещение"
                  kicker="Помощники"
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_auto_aled}
                  label="Auto Aled"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_auto_aled', !config.cl_auto_aled);
                  }}
                />
                <DdnetNativeBindRow
                  index={4}
                  compact
                  festive={festive}
                  label="Бинд Auto Aled"
                  boundKey={keyOf(4)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_pixel_walk}
                  label="PixelWalk"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_pixel_walk', !config.cl_pixel_walk);
                  }}
                />
                <DdnetNativeBindRow
                  index={2}
                  compact
                  festive={festive}
                  label="Бинд PixelWalk"
                  boundKey={keyOf(2)}
                  onBind={onBind}
                />
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Предпросмотр траектории"
                  kicker="Линии"
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_trajectory}
                  label="Путь бега и прыжка"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hz_trajectory', !config.cl_hz_trajectory);
                  }}
                />
                <DdnetNativeBindRow
                  index={6}
                  compact
                  festive={festive}
                  label="Бинд траектории движения"
                  boundKey={keyOf(6)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_grenade_trajectory}
                  label="Траектория гранаты"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_hz_grenade_trajectory',
                      !config.cl_hz_grenade_trajectory
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={7}
                  compact
                  festive={festive}
                  label="Бинд траектории гранаты"
                  boundKey={keyOf(7)}
                  onBind={onBind}
                />
                <NoteCard
                  festive={festive}
                  text="Null Movement, Balancebot и Auto Pseudofly не реализованы в этой сборке."
                />
              </>
            )}

            {tab === 4 && (
              <div className="flex flex-col gap-[2px]">
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Визуалы"
                  kicker="Оверлей"
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_s1ndrom_visual_outline}
                  label="Неоновая обводка игроков"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_s1ndrom_visual_outline',
                      !config.cl_s1ndrom_visual_outline
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={12}
                  compact
                  festive={festive}
                  label="Бинд обводки"
                  boundKey={keyOf(12)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_s1ndrom_visual_halo}
                  label="Пульсирующее свечение"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_s1ndrom_visual_halo',
                      !config.cl_s1ndrom_visual_halo
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={13}
                  compact
                  festive={festive}
                  label="Бинд свечения"
                  boundKey={keyOf(13)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_s1ndrom_visual_tracers}
                  label="Линии-трейсеры"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_s1ndrom_visual_tracers',
                      !config.cl_s1ndrom_visual_tracers
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={14}
                  compact
                  festive={festive}
                  label="Бинд трейсеров"
                  boundKey={keyOf(14)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_s1ndrom_visual_freeze_tiles}
                  label="Обводка тайлов freeze"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_s1ndrom_visual_freeze_tiles',
                      !config.cl_s1ndrom_visual_freeze_tiles
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={15}
                  compact
                  festive={festive}
                  label="Бинд тайлов freeze"
                  boundKey={keyOf(15)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_s1ndrom_visual_deep_freeze_tiles}
                  label="Обводка deep freeze"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_s1ndrom_visual_deep_freeze_tiles',
                      !config.cl_s1ndrom_visual_deep_freeze_tiles
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={16}
                  compact
                  festive={festive}
                  label="Бинд deep freeze"
                  boundKey={keyOf(16)}
                  onBind={onBind}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_s1ndrom_visual_teleport_tiles}
                  label="Обводка телепортов"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_s1ndrom_visual_teleport_tiles',
                      !config.cl_s1ndrom_visual_teleport_tiles
                    );
                  }}
                />
                <DdnetNativeBindRow
                  index={17}
                  compact
                  festive={festive}
                  label="Бинд телепортов"
                  boundKey={keyOf(17)}
                  onBind={onBind}
                />
              </div>
            )}

            {tab === 5 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Fly Helper"
                  kicker="Только визуал"
                />
                {festive ? (
                  <div className="flex min-h-[104px] items-center gap-[16px] rounded-[8px] border border-[#bae0ff]/14 bg-[#0a1a2c]/65 px-[20px] py-[16px]">
                    <div
                      className="relative flex h-[44px] w-[44px] shrink-0 items-center justify-center rounded-full"
                      style={{
                        backgroundColor: hexToRgba(accent, 0.16),
                        boxShadow: `0 0 24px ${hexToRgba(accent, 0.24)}`,
                      }}
                    >
                      <svg viewBox="0 0 32 32" className="h-[26px] w-[26px]">
                        <path
                          d="M16 1L19.4 12.6L31 16L19.4 19.4L16 31L12.6 19.4L1 16L12.6 12.6Z"
                          fill={accent}
                        />
                        <path
                          d="M16 8L17.9 14.1L24 16L17.9 17.9L16 24L14.1 17.9L8 16L14.1 14.1Z"
                          fill="#f0f9ff"
                        />
                      </svg>
                    </div>
                    <div className="flex min-w-0 flex-col gap-[4px]">
                      <span className="text-[13.5px] font-semibold leading-tight text-[#ffd56b]">
                        Только предпросмотр траектории
                      </span>
                      <p className="text-[11.5px] leading-[1.45] text-[#cfe5fb]/92">
                        Автоматизация Fly Helper не включена. Линия траектории
                        носит только визуальный характер и не отправляет ввод.
                      </p>
                    </div>
                  </div>
                ) : (
                  <NoteCard
                    festive={false}
                    text="Автоматизация Fly Helper не включена. Линия траектории носит только визуальный характер и не отправляет ввод."
                  />
                )}
              </>
            )}

            {tab === 6 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Дамми"
                  kicker="Молоток"
                />
                <SliderRow
                  festive={festive}
                  accent={accent}
                  label="Интервал молотка дамми"
                  value={config.cl_s1ndrom_dummy_hammer_interval}
                  min={1}
                  max={25}
                  unit=" тик."
                  onChange={(v) =>
                    onUpdate('cl_s1ndrom_dummy_hammer_interval', v)
                  }
                />
                <DdnetNativeBindRow
                  index={5}
                  festive={festive}
                  label="Бинд быстрого молотка"
                  boundKey={keyOf(5)}
                  onBind={onBind}
                />
                <NoteCard
                  festive={festive}
                  text="Клавиша работает вручную; сервер сам ограничивает задержку ударов молотком."
                />
              </>
            )}

            {tab === 7 && (
              <>
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Новогодняя тема для DDNet"
                  kicker="Все меню"
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_festive}
                  label="Новогодний фон и гирлянда HZ"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hz_festive', !config.cl_hz_festive);
                  }}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_festive_global}
                  label="Тема для всего DDNet (все кнопки)"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_hz_festive_global',
                      !config.cl_hz_festive_global
                    );
                  }}
                />
                <SectionTitle
                  festive={festive}
                  accent={accent}
                  title="Палитра оформления"
                  kicker="4 стиля"
                />
                <div className="grid grid-cols-2 gap-[6px] py-[2px]">
                  {GLOBAL_PALETTES.map((pal) => {
                    const selected = config.cl_hz_festive_palette === pal.id;
                    return (
                      <button
                        key={pal.id}
                        type="button"
                        onClick={(e) => {
                          triggerSparkle(e);
                          onUpdate('cl_hz_festive_palette', pal.id);
                        }}
                        style={
                          festive
                            ? {
                                backgroundColor: selected
                                  ? hexToRgba(pal.primary, 0.58)
                                  : hexToRgba(pal.idle, 0.9),
                                borderColor: selected
                                  ? hexToRgba(pal.accent, 0.92)
                                  : 'rgba(158, 199, 242, 0.18)',
                                boxShadow: selected
                                  ? `0 0 12px ${hexToRgba(pal.primary, 0.4)}`
                                  : undefined,
                              }
                            : undefined
                        }
                        className={`festive-btn flex h-[32px] items-center gap-[8px] rounded-[6px] border px-[9px] text-left transition-all cursor-pointer ${
                          !festive
                            ? selected
                              ? 'border-white/70 bg-white/20 text-white'
                              : 'border-white/15 bg-white/5 text-white/80 hover:bg-white/10'
                            : selected
                            ? 'font-semibold text-[#fffaf0]'
                            : 'font-medium text-[#e0effc]/92 hover:brightness-115'
                        }`}
                      >
                        <span
                          className="h-[11px] w-[11px] shrink-0 rounded-full border-[1.5px]"
                          style={{
                            backgroundColor: pal.primary,
                            borderColor: pal.accent,
                          }}
                        />
                        <span className="truncate text-[11.5px] leading-none">
                          {pal.name}
                        </span>
                      </button>
                    );
                  })}
                </div>
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_festive_topbar}
                  label="Верхнее и боковое меню DDNet"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate(
                      'cl_hz_festive_topbar',
                      !config.cl_hz_festive_topbar
                    );
                  }}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_festive_snow}
                  label="Снежные шапки на активных кнопках"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hz_festive_snow', !config.cl_hz_festive_snow);
                  }}
                />
                <FestivePillToggle
                  compact
                  checked={config.cl_hz_festive_glow}
                  label="Светящиеся рамки и блики"
                  onToggle={(e) => {
                    triggerSparkle(e);
                    onUpdate('cl_hz_festive_glow', !config.cl_hz_festive_glow);
                  }}
                />
                <SliderRow
                  festive={festive}
                  accent={globalPal.accent}
                  label="Насыщенность цвета"
                  value={config.cl_hz_festive_intensity}
                  min={30}
                  max={100}
                  unit="%"
                  onChange={(v) => onUpdate('cl_hz_festive_intensity', v)}
                />
                <NoteCard
                  festive={festive}
                  text="Меняет стиль кнопок, вкладок, чекбоксов и панелей в настройках, браузере и паузе DDNet."
                />
              </>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

function DdnetGlobalFestiveChrome({ config }: { config: S1ndromConfig }) {
  if (!config.cl_hz_festive_global || !config.cl_hz_festive_topbar) return null;
  const pal = GLOBAL_PALETTES[config.cl_hz_festive_palette] ?? GLOBAL_PALETTES[0];
  const k = Math.max(0.3, Math.min(1, config.cl_hz_festive_intensity / 100));
  const pctX = (x: number) => `${(x / SCREEN_W) * 100}%`;
  const pctY = (y: number) => `${(y / SCREEN_H) * 100}%`;
  const pctW = (w: number) => `${(w / SCREEN_W) * 100}%`;
  const pctH = (h: number) => `${(h / SCREEN_H) * 100}%`;

  const idleBorder = config.cl_hz_festive_glow
    ? hexToRgba(pal.primary, 0.34 * k)
    : 'transparent';
  const activeBorder = config.cl_hz_festive_glow
    ? hexToRgba(pal.accent, 0.9 * k)
    : hexToRgba(pal.primary, 0.65);

  const rightIcons = [
    { Icon: Clapperboard, x1: 766, x2: 816, active: false },
    { Icon: PenSquare, x1: 820, x2: 869, active: false },
    { Icon: Settings, x1: 874, x2: 924, active: true },
    { Icon: Power, x1: 928, x2: 974, active: false },
  ];

  return (
    <div className="pointer-events-none absolute inset-0 select-none">
      {/* Top navigation bar festive backdrop */}
      <div
        className="absolute left-0 right-0"
        style={{
          top: pctY(12),
          height: pctH(34),
          background: `linear-gradient(180deg, ${hexToRgba(pal.topbar, 0.97)} 0%, ${hexToRgba(pal.idle, 0.96)} 100%)`,
          borderBottom: `1px solid ${hexToRgba(pal.accent, 0.34 * k)}`,
          boxShadow: config.cl_hz_festive_glow
            ? `0 4px 18px ${hexToRgba(pal.primary, 0.28 * k)}`
            : undefined,
        }}
      />

      {/* Top navigation tabs: Игра, Игроки, Информация, Браузер, Тень, Голосование */}
      {TOP_NAV_TABS.map((t) => (
        <div
          key={t.label}
          className="absolute flex items-center justify-center overflow-hidden whitespace-nowrap rounded-[5px] border px-1 font-medium text-[#eef6ff]"
          style={{
            left: pctX(t.x1),
            top: pctY(15),
            width: pctW(t.x2 - t.x1),
            height: pctH(28),
            fontSize: 'clamp(9px, 1.05vw, 13px)',
            backgroundColor: hexToRgba(pal.idle, 0.97),
            borderColor: idleBorder,
          }}
        >
          {t.label}
        </div>
      ))}

      {/* Top-right icon buttons (Demo, Editor, active Settings gear, Quit) */}
      {rightIcons.map(({ Icon, x1, x2, active }, idx) => (
        <div
          key={idx}
          className="absolute flex items-center justify-center rounded-[5px] border"
          style={{
            left: pctX(x1),
            top: pctY(15),
            width: pctW(x2 - x1),
            height: pctH(28),
            backgroundColor: active
              ? hexToRgba(pal.primary, 0.65 + 0.33 * k)
              : hexToRgba(pal.idle, 0.97),
            borderColor: active ? activeBorder : idleBorder,
            boxShadow:
              active && config.cl_hz_festive_glow
                ? `0 0 12px ${hexToRgba(pal.primary, 0.58 * k)}`
                : undefined,
          }}
        >
          {active && config.cl_hz_festive_snow && (
            <span className="absolute -top-[1.5px] left-[20%] right-[20%] h-[2.5px] rounded-full bg-[#f2f9ff]/94" />
          )}
          <Icon
            className="h-[58%] w-[58%]"
            style={{ color: active ? '#fffaf0' : '#dcebff' }}
          />
        </div>
      ))}

      {/* Right settings sidebar container subtle frosted backing */}
      <div
        className="absolute rounded-[8px] border"
        style={{
          left: pctX(817),
          top: pctY(108),
          width: pctW(160),
          height: pctH(538),
          backgroundColor: hexToRgba(pal.topbar, 0.88),
          borderColor: hexToRgba(pal.accent, 0.22 * k),
        }}
      />

      {/* All 12 right settings sidebar buttons */}
      {RIGHT_SIDEBAR_BUTTONS.map((btn) => (
        <div
          key={btn.label}
          className="absolute flex items-center justify-center overflow-hidden whitespace-nowrap rounded-[6px] border px-1 font-medium leading-none"
          style={{
            left: pctX(822),
            top: pctY(btn.y1),
            width: pctW(151),
            height: pctH(btn.y2 - btn.y1),
            fontSize: 'clamp(9px, 1.1vw, 13.5px)',
            color: btn.active ? '#fffaf0' : '#e8f3ff',
            background: btn.active
              ? `linear-gradient(180deg, ${hexToRgba(pal.primary, 0.72 + 0.26 * k)} 0%, ${hexToRgba(pal.primary, 0.58 + 0.34 * k)} 100%)`
              : `linear-gradient(180deg, ${hexToRgba(pal.hover, 0.96)} 0%, ${hexToRgba(pal.idle, 0.98)} 100%)`,
            borderColor: btn.active ? activeBorder : idleBorder,
            boxShadow:
              btn.active && config.cl_hz_festive_glow
                ? `0 0 14px ${hexToRgba(pal.primary, 0.55 * k)}`
                : undefined,
          }}
        >
          {btn.active && config.cl_hz_festive_snow && (
            <span className="absolute -top-[2px] left-[12%] right-[12%] h-[3px] rounded-full bg-[#f2f9ff]/94 shadow-[0_0_4px_rgba(255,255,255,0.55)]" />
          )}
          {btn.label}
        </div>
      ))}
    </div>
  );
}

export function DdnetGamePreview({
  config,
  binds,
  onUpdate,
  onBind,
}: {
  config: S1ndromConfig;
  binds: KeyBindsMap;
  onUpdate: <K extends keyof S1ndromConfig>(k: K, v: S1ndromConfig[K]) => void;
  onBind: (index: number, key: string | null) => void;
}) {
  const [mode, setMode] = useState<PreviewMode>('after');
  const [split, setSplit] = useState(50);

  return (
    <div className="flex h-full w-full flex-col items-center justify-center gap-2">
      <div className="flex flex-wrap items-center justify-center gap-1 rounded-lg border border-[#ffd56b]/24 bg-[#061321]/82 p-1 backdrop-blur-md">
        {(
          [
            ['after', 'После · Новогодняя тема'],
            ['compare', 'Сравнить До / После'],
            ['before', 'До · Оригинал'],
          ] as const
        ).map(([id, label]) => (
          <button
            key={id}
            type="button"
            onClick={() => setMode(id)}
            className={`festive-btn whitespace-nowrap shrink-0 rounded-md border px-3 py-1 text-[11.5px] font-medium cursor-pointer ${
              mode === id
                ? 'festive-btn-active border-[#ffd56b]/60 bg-[#b92436]/92 text-[#fff8e6]'
                : 'border-transparent bg-transparent text-[#cfe4f7] hover:bg-[#0e263d]/70 hover:text-white'
            }`}
          >
            {label}
          </button>
        ))}
      </div>

      <div className="relative aspect-[978/690] w-full max-w-[920px] max-h-[calc(100vh-165px)] overflow-hidden rounded-xl border border-[#ffd56b]/38 bg-[#040c14] shadow-[0_26px_70px_rgba(0,0,0,0.78)]">
        <img
          src="/assets/aistudio/image_a9150be9.png"
          alt="Реальный скриншот HZ вкладки в DDNet"
          referrerPolicy="no-referrer"
          draggable={false}
          className="h-full w-full select-none object-fill"
        />

        {mode !== 'before' && (
          <div
            className="absolute inset-0"
            style={
              mode === 'compare'
                ? { clipPath: `inset(0 0 0 ${split}%)` }
                : undefined
            }
          >
            <DdnetGlobalFestiveChrome config={config} />
            <div
              className="absolute"
              style={{
                left: PANEL_RECT.left,
                top: PANEL_RECT.top,
                width: PANEL_RECT.width,
                height: PANEL_RECT.height,
              }}
            >
              <InGameV3Panel
                config={config}
                binds={binds}
                onUpdate={onUpdate}
                onBind={onBind}
              />
            </div>
          </div>
        )}

        {mode === 'compare' && (
          <>
            <div
              className="pointer-events-none absolute bottom-0 top-0 z-30 w-[2px] bg-[#ffd56b] shadow-[0_0_12px_rgba(255,213,107,0.9)]"
              style={{ left: `${split}%` }}
            >
              <div className="absolute left-1/2 top-1/2 flex h-8 w-8 -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full border-2 border-[#ffd56b] bg-[#081523] text-[#ffd56b] shadow-lg">
                <SlidersHorizontal className="h-3.5 w-3.5" />
              </div>
            </div>
            <div className="pointer-events-none absolute left-3 top-2.5 z-30 rounded bg-black/75 px-2 py-0.5 text-[11px] font-semibold text-white/95">
              До
            </div>
            <div className="pointer-events-none absolute right-3 top-2.5 z-30 rounded bg-[#b92436]/92 px-2 py-0.5 text-[11px] font-semibold text-[#fff7e0]">
              После
            </div>
            <input
              type="range"
              min={2}
              max={98}
              value={split}
              onChange={(e) => setSplit(Number(e.target.value))}
              aria-label="Сравнение До и После"
              className="absolute inset-0 z-40 h-full w-full cursor-ew-resize opacity-0"
            />
          </>
        )}
      </div>
    </div>
  );
}
