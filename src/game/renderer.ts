import { S1ndromConfig, hexToRgba } from '../config/s1ndromConfig';
import { EdgeSegment, SandboxMap, TILE_SIZE, TileType } from './mapData';

export type TeeRole = 'local' | 'dummy' | 'friend' | 'foe';

export interface Vec2 {
  x: number;
  y: number;
}

export interface TeeEntity {
  id: number;
  name: string;
  role: TeeRole;
  x: number;
  y: number;
  vx: number;
  vy: number;
  aimX: number;
  aimY: number;
  bodyColor: string;
  feetColor: string;
  frozen: boolean;
  freezeTimer: number;
  deepFrozen: boolean;
  hookActive: boolean;
  hookPos: Vec2;
  hookTargetId: number | null;
  aledExitWindow: number; // > 0 when teammate recently exited freeze wall
  aledWallX: number;
  aledWallY: number;
  hammerPulse: number;
}

export interface RenderContextState {
  map: SandboxMap;
  tees: TeeEntity[];
  localTee: TeeEntity;
  time: number;
  tick: number;
  freezeFxStart: number;
  avoidTriggered: boolean;
  avoidHitPos: Vec2 | null;
  trajectoryPoints: Vec2[];
  grenadePoints: Vec2[];
  aimTargetId: number | null;
  tasState: 'idle' | 'recording' | 'playing';
  tasFramesCount: number;
  tasPlayIndex: number;
  cursorWorld: Vec2;
  config: S1ndromConfig;
  grenadeExplosions: Array<{ x: number; y: number; start: number }>;
  pixelWalkFlash: number;
}

const PI = Math.PI;
const LASER_REACH = 430; // Compact scaled laser reach for sandbox visibility

function strokeSegments(
  ctx: CanvasRenderingContext2D,
  segs: EdgeSegment[],
  width: number,
  color: string
): void {
  if (segs.length === 0 || width <= 0) return;
  ctx.beginPath();
  for (let i = 0; i < segs.length; i++) {
    const s = segs[i];
    ctx.moveTo(s.x0, s.y0);
    ctx.lineTo(s.x1, s.y1);
  }
  ctx.lineWidth = width;
  ctx.strokeStyle = color;
  ctx.lineCap = 'butt';
  ctx.lineJoin = 'round';
  ctx.stroke();
}

function drawTeeBody(
  ctx: CanvasRenderingContext2D,
  tee: TeeEntity,
  time: number
): void {
  const r = 14; // DDNet PhysicalSize = 28 -> radius 14
  ctx.save();
  ctx.translate(tee.x, tee.y);

  // Subtle shadow
  ctx.beginPath();
  ctx.arc(0, 2, r + 1, 0, PI * 2);
  ctx.fillStyle = 'rgba(0,0,0,0.45)';
  ctx.fill();

  // Animated feet
  const stride = Math.min(1, Math.abs(tee.vx) / 220);
  const footSwing = Math.sin(time * 14 + tee.id) * 6 * stride;
  ctx.fillStyle = tee.frozen ? '#7cc4fa' : tee.feetColor;
  ctx.beginPath();
  ctx.ellipse(-7 + footSwing, r - 2, 7.5, 4.5, 0, 0, PI * 2);
  ctx.ellipse(7 - footSwing, r - 2, 7.5, 4.5, 0, 0, PI * 2);
  ctx.fill();
  ctx.strokeStyle = 'rgba(0,0,0,0.65)';
  ctx.lineWidth = 1.6;
  ctx.stroke();

  // Main tee sphere body
  const grad = ctx.createRadialGradient(-4, -5, 2, 0, 0, r + 1);
  if (tee.frozen) {
    grad.addColorStop(0, '#c8f0ff');
    grad.addColorStop(0.65, '#4aa3e8');
    grad.addColorStop(1, '#1c4d82');
  } else {
    grad.addColorStop(0, '#ffffff55');
    grad.addColorStop(0.3, tee.bodyColor);
    grad.addColorStop(1, tee.bodyColor);
  }
  ctx.beginPath();
  ctx.arc(0, 0, r, 0, PI * 2);
  ctx.fillStyle = tee.frozen ? grad : tee.bodyColor;
  ctx.fill();
  // Specular highlight
  ctx.beginPath();
  ctx.arc(0, 0, r, 0, PI * 2);
  ctx.fillStyle = grad;
  ctx.fill();
  ctx.lineWidth = 2;
  ctx.strokeStyle = tee.frozen ? '#9be8ff' : '#0b0d14';
  ctx.stroke();

  // Eyes pointing toward aim vector
  const aimLen = Math.hypot(tee.aimX, tee.aimY) || 1;
  const ax = tee.aimX / aimLen;
  const ay = tee.aimY / aimLen;
  const eyeCenterX = ax * 5.2;
  const eyeCenterY = ay * 4.2 - 1.5;

  const drawEye = (ox: number, oy: number) => {
    ctx.beginPath();
    ctx.ellipse(eyeCenterX + ox, eyeCenterY + oy, 2.7, 3.6, 0, 0, PI * 2);
    ctx.fillStyle = '#090a10';
    ctx.fill();
    ctx.beginPath();
    ctx.arc(eyeCenterX + ox + ax * 0.7, eyeCenterY + oy + ay * 0.7, 0.9, 0, PI * 2);
    ctx.fillStyle = tee.frozen ? '#9be8ff' : '#ffffff';
    ctx.fill();
  };

  drawEye(-3.6, 0);
  drawEye(3.6, 0);

  // Frozen X-overlay glaze
  if (tee.frozen) {
    ctx.beginPath();
    ctx.arc(0, 0, r, 0, PI * 2);
    ctx.fillStyle = tee.deepFrozen
      ? 'rgba(130, 50, 255, 0.28)'
      : 'rgba(80, 205, 255, 0.22)';
    ctx.fill();
  }

  // Hammer strike ring visual for Auto Aled / Dummy Hammer
  if (tee.hammerPulse > 0) {
    const p = 1 - tee.hammerPulse;
    ctx.beginPath();
    ctx.arc(ax * 18, ay * 18, 12 + p * 34, 0, PI * 2);
    ctx.strokeStyle = `rgba(255, 220, 90, ${tee.hammerPulse * 0.9})`;
    ctx.lineWidth = 3 * tee.hammerPulse;
    ctx.stroke();
  }

  // Name tag
  ctx.font = '600 10px Inter, system-ui, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'bottom';
  ctx.fillStyle = 'rgba(0,0,0,0.65)';
  ctx.fillText(tee.name, 0, -r - 12);
  ctx.fillStyle =
    tee.role === 'local'
      ? '#f0f0fa'
      : tee.role === 'dummy'
        ? '#d4a6ff'
        : tee.role === 'friend'
          ? '#6effb0'
          : '#ff7078';
  ctx.fillText(tee.name, 0, -r - 13);

  // Auto Aled exit window indicator
  if (tee.aledExitWindow > 0) {
    ctx.font = '700 9px ui-monospace, monospace';
    ctx.fillStyle = '#ffd11f';
    ctx.fillText('ALED WINDOW', 0, r + 18);
  }

  ctx.restore();
}

function drawHookChain(
  ctx: CanvasRenderingContext2D,
  from: Vec2,
  to: Vec2,
  time: number,
  cfg: S1ndromConfig
): void {
  const dx = to.x - from.x;
  const dy = to.y - from.y;
  const d = Math.hypot(dx, dy);
  if (d < 4) return;

  const dirX = dx / d;
  const dirY = dy / d;
  const perpX = -dirY;
  const perpY = dirX;
  const style = cfg.cl_s1ndrom_hook_fx_style;
  const hookAlpha = Math.max(0.1, Math.min(1, cfg.cl_s1ndrom_hook_fx_opacity / 100));
  const hookWidth = cfg.cl_s1ndrom_hook_fx_thickness;
  const hookColor = cfg.cl_s1ndrom_hook_fx_color;

  if (style === 0) {
    // Classic DDNet link chain
    ctx.save();
    for (let f = 14; f < d - 6; f += 18) {
      const px = from.x + dirX * f;
      const py = from.y + dirY * f;
      ctx.save();
      ctx.translate(px, py);
      ctx.rotate(Math.atan2(dirY, dirX));
      ctx.strokeStyle = 'rgba(200, 212, 232, 0.9)';
      ctx.lineWidth = 2.6;
      ctx.beginPath();
      ctx.roundRect(-6, -3, 12, 6, 3);
      ctx.stroke();
      ctx.restore();
    }
    ctx.restore();
  } else if (style === 1) {
    // Exact port of S1ndrom Lightning Hook Chain (apply-freeze-effect-combos-hook.ps1)
    const steps = Math.max(4, Math.min(280, Math.floor(d / 14)));
    const pts: Vec2[] = [];
    const mainSegs: EdgeSegment[] = [];
    const detailSegs: EdgeSegment[] = [];

    for (let step = 0; step <= steps; step++) {
      const t = step / steps;
      const env = Math.sin(PI * t);
      const jagged =
        Math.sin(time * 29 + step * 2.8) * 5 + Math.sin(time * 13 - step * 4.5) * 3;
      const alt =
        (step % 2 === 0 ? -1 : 1) * (4 + 2 * Math.sin(time * 37 + step));
      const offset = env * (jagged + alt);
      const p: Vec2 = {
        x: from.x + dirX * (d * t) + perpX * offset,
        y: from.y + dirY * (d * t) + perpY * offset,
      };
      pts.push(p);
      if (step > 0) {
        mainSegs.push({ x0: pts[step - 1].x, y0: pts[step - 1].y, x1: p.x, y1: p.y });
      }
    }

    for (let step = 3; step < steps - 2; step += 5) {
      const side = step % 2 === 0 ? 1 : -1;
      const pFrom = pts[step];
      const fLen = side * (7 + 3 * Math.sin(time * 19 + step));
      const fork: Vec2 = {
        x: pFrom.x + perpX * fLen + dirX * 4,
        y: pFrom.y + perpY * fLen + dirY * 4,
      };
      const tLen = side * (6 + 2 * Math.sin(time * 31 + step));
      const tip: Vec2 = {
        x: fork.x + perpX * tLen + dirX * 7,
        y: fork.y + perpY * tLen + dirY * 7,
      };
      detailSegs.push({ x0: pFrom.x, y0: pFrom.y, x1: fork.x, y1: fork.y });
      detailSegs.push({ x0: fork.x, y0: fork.y, x1: tip.x, y1: tip.y });
    }

    strokeSegments(ctx, mainSegs, hookWidth + 13, hexToRgba(hookColor, hookAlpha * 0.12));
    strokeSegments(ctx, mainSegs, hookWidth + 6, hexToRgba(hookColor, hookAlpha * 0.26));
    strokeSegments(ctx, detailSegs, 3.2, hexToRgba(hookColor, hookAlpha * 0.74));
    strokeSegments(ctx, mainSegs, hookWidth, hexToRgba(hookColor, hookAlpha));
    strokeSegments(
      ctx,
      mainSegs,
      Math.max(1, hookWidth * 0.34),
      `rgba(230, 250, 255, ${hookAlpha * 0.96})`
    );
  } else {
    // Exact port of S1ndrom Twisting Vine Hook Chain (apply-freeze-effect-combos-hook.ps1)
    const steps = Math.max(4, Math.min(280, Math.floor(d / 14)));
    const pts1: Vec2[] = [];
    const pts2: Vec2[] = [];
    const mainSegs: EdgeSegment[] = [];
    const secondSegs: EdgeSegment[] = [];
    const leaves: EdgeSegment[] = [];

    for (let step = 0; step <= steps; step++) {
      const t = step / steps;
      const env = Math.sin(PI * t);
      const off1 =
        env *
        (Math.sin(t * 8.5 + time * 2) * 8 + Math.sin(t * 16 - time * 1.4) * 2.5);
      const off2 =
        env *
        (Math.sin(t * 8.5 + time * 2 + PI) * 8 +
          Math.sin(t * 15 + time * 1.7) * 2.5);

      const bx = from.x + dirX * (d * t);
      const by = from.y + dirY * (d * t);
      pts1.push({ x: bx + perpX * off1, y: by + perpY * off1 });
      pts2.push({
        x: bx + perpX * (off2 + 3.5),
        y: by + perpY * (off2 + 3.5),
      });

      if (step > 0) {
        mainSegs.push({ x0: pts1[step - 1].x, y0: pts1[step - 1].y, x1: pts1[step].x, y1: pts1[step].y });
        secondSegs.push({ x0: pts2[step - 1].x, y0: pts2[step - 1].y, x1: pts2[step].x, y1: pts2[step].y });
      }
    }

    for (let step = 4; step < steps - 3; step += 5) {
      const side = Math.floor(step / 5) % 2 === 0 ? 1 : -1;
      const c = pts1[step];
      const lr: Vec2 = { x: c.x + perpX * (side * 2), y: c.y + perpY * (side * 2) };
      const ltLen = side * (13 + (step % 4) * 1.4);
      const lt: Vec2 = {
        x: c.x + perpX * ltLen + dirX * 5,
        y: c.y + perpY * ltLen + dirY * 5,
      };
      const lb: Vec2 = {
        x: c.x + perpX * (side * 5) + dirX * 2.5,
        y: c.y + perpY * (side * 5) + dirY * 2.5,
      };
      leaves.push({ x0: lr.x, y0: lr.y, x1: lt.x, y1: lt.y });
      leaves.push({ x0: lt.x, y0: lt.y, x1: lb.x, y1: lb.y });
      leaves.push({ x0: lb.x, y0: lb.y, x1: lr.x, y1: lr.y });
      leaves.push({
        x0: c.x,
        y0: c.y,
        x1: c.x - perpX * (side * 5) - dirX * 3,
        y1: c.y - perpY * (side * 5) - dirY * 3,
      });
    }

    strokeSegments(ctx, mainSegs, hookWidth + 9, hexToRgba(hookColor, hookAlpha * 0.1));
    strokeSegments(ctx, secondSegs, hookWidth + 3, hexToRgba(hookColor, hookAlpha * 0.2));
    strokeSegments(ctx, mainSegs, hookWidth, hexToRgba(hookColor, hookAlpha));
    strokeSegments(
      ctx,
      secondSegs,
      Math.max(1.2, hookWidth * 0.62),
      hexToRgba(hookColor, hookAlpha * 0.82)
    );
    strokeSegments(
      ctx,
      leaves,
      Math.max(1.2, hookWidth * 0.58),
      `rgba(112, 240, 87, ${hookAlpha * 0.9})`
    );
  }

  // Hook head claw
  ctx.save();
  ctx.translate(to.x, to.y);
  ctx.rotate(Math.atan2(dirY, dirX));
  ctx.fillStyle = style === 0 ? '#e2e8f0' : hookColor;
  ctx.beginPath();
  ctx.moveTo(8, 0);
  ctx.lineTo(-4, -5);
  ctx.lineTo(-2, 0);
  ctx.lineTo(-4, 5);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}

function drawFreezeFx(
  ctx: CanvasRenderingContext2D,
  state: RenderContextState
): void {
  const { localTee, time, freezeFxStart, config: cfg } = state;
  const age = freezeFxStart >= 0 ? time - freezeFxStart : -1;
  const duration = Math.max(cfg.cl_s1ndrom_visual_freeze_lightning_duration / 1000, 0.15);
  const entryActive = age >= 0 && age <= duration;

  if (entryActive) {
    const progress = Math.max(0, Math.min(1, age / duration));
    const fade = 1 - progress;
    const pos = localTee;

    // 1. Lightning Strike (apply-freeze-lightning.ps1)
    if (cfg.cl_s1ndrom_visual_freeze_lightning) {
      const strength = Math.max(0.1, Math.min(1, cfg.cl_s1ndrom_visual_freeze_lightning_intensity / 100));
      const color = cfg.cl_s1ndrom_visual_freeze_lightning_color;
      const mainSegs = 10;
      const mainPts: Vec2[] = [];
      const boltLines: EdgeSegment[] = [];

      for (let s = 0; s <= mainSegs; s++) {
        const t = s / mainSegs;
        const env = Math.sin(PI * t);
        const drift =
          Math.sin(age * 31 + s * 2.71) * 10 * env +
          Math.sin(age * 17 - s * 4.13) * 4.5 * env;
        mainPts.push({ x: pos.x + drift, y: pos.y - 164 + 150 * t });
        if (s > 0) {
          boltLines.push({
            x0: mainPts[s - 1].x,
            y0: mainPts[s - 1].y,
            x1: mainPts[s].x,
            y1: mainPts[s].y,
          });
        }
      }

      for (let b = 2; b <= 8; b += 2) {
        const side = b % 4 === 0 ? -1 : 1;
        const root = mainPts[b];
        const fork: Vec2 = {
          x: root.x + side * (12 + 3 * Math.sin(age * 29 + b)),
          y: root.y - 3,
        };
        const tip: Vec2 = {
          x: fork.x + side * (13 + 4 * Math.sin(age * 23 + b * 2)),
          y: fork.y + 11,
        };
        boltLines.push({ x0: root.x, y0: root.y, x1: fork.x, y1: fork.y });
        boltLines.push({ x0: fork.x, y0: fork.y, x1: tip.x, y1: tip.y });
        if (b === 4 || b === 8) {
          boltLines.push({
            x0: fork.x,
            y0: fork.y,
            x1: fork.x - side * 7,
            y1: fork.y + 4,
          });
        }
      }

      strokeSegments(ctx, boltLines, 24, hexToRgba(color, strength * fade * 0.1));
      strokeSegments(ctx, boltLines, 12, hexToRgba(color, strength * fade * 0.27));
      strokeSegments(ctx, boltLines, 5, hexToRgba(color, strength * fade * 0.94));
      strokeSegments(ctx, boltLines, 1.8, `rgba(240, 252, 255, ${strength * fade})`);

      // Impact ring & sparks
      const impact: Vec2 = { x: pos.x, y: pos.y + 23 };
      const rx = 9 + progress * 54;
      const ry = 3 + progress * 13;
      const ringSegs: EdgeSegment[] = [];
      const count = 48;
      for (let i = 0; i < count; i++) {
        const a0 = (2 * PI * i) / count;
        const a1 = (2 * PI * (i + 1)) / count;
        ringSegs.push({
          x0: impact.x + Math.cos(a0) * rx,
          y0: impact.y + Math.sin(a0) * ry,
          x1: impact.x + Math.cos(a1) * rx,
          y1: impact.y + Math.sin(a1) * ry,
        });
      }
      const sparks: EdgeSegment[] = [];
      for (let sp = 0; sp < 8; sp++) {
        const a = (2 * PI * sp) / 8 + 0.18 * Math.sin(age * 24 + sp);
        const dx = Math.cos(a);
        const dy = Math.sin(a) * 0.38;
        const f: Vec2 = { x: impact.x + dx * rx * 0.55, y: impact.y + dy * rx * 0.55 };
        const tLen = rx * (0.72 + 0.12 * Math.sin(age * 35 + sp));
        const t: Vec2 = { x: impact.x + dx * tLen, y: impact.y + dy * tLen };
        sparks.push({ x0: f.x, y0: f.y, x1: t.x, y1: t.y });
        sparks.push({
          x0: t.x,
          y0: t.y,
          x1: t.x - dy * (4 + (sp % 3)),
          y1: t.y + dx * (4 + (sp % 3)),
        });
      }
      strokeSegments(ctx, ringSegs, 9, hexToRgba(color, strength * fade * 0.12));
      strokeSegments(ctx, ringSegs, 3, hexToRgba(color, strength * fade * 0.86));
      strokeSegments(ctx, sparks, 2.4, `rgba(232, 250, 255, ${strength * fade * 0.92})`);
    }

    // 2. Ice Shards
    if (cfg.cl_s1ndrom_visual_freeze_shards) {
      const color = cfg.cl_s1ndrom_visual_freeze_shards_color;
      const shards: EdgeSegment[] = [];
      for (let s = 0; s < 8; s++) {
        const ang = (2 * PI * s) / 8 + 0.17 * Math.sin(age * 19 + s * 2.4);
        const dx = Math.cos(ang);
        const dy = Math.sin(ang);
        const sx = -dy;
        const sy = dx;
        const travel = progress * (18 + ((s * 7) % 5) * 7);
        const drop = progress * progress * (12 + (s % 3) * 8);
        const cx = pos.x + dx * (10 + travel);
        const cy = pos.y + dy * (10 + travel) + drop;
        const rot = progress * (s % 2 === 0 ? 2.4 : -2.0);
        const ax = dx * Math.cos(rot) + sx * Math.sin(rot);
        const ay = dy * Math.cos(rot) + sy * Math.sin(rot);
        const nx = -ay;
        const ny = ax;
        const len = 7 + (s % 4) * 3;
        const w = 3 + (s % 3);
        const tip = { x: cx + ax * len, y: cy + ay * len };
        const left = { x: cx - ax * len * 0.48 + nx * w, y: cy - ay * len * 0.48 + ny * w };
        const right = { x: cx - ax * len * 0.48 - nx * w, y: cy - ay * len * 0.48 - ny * w };
        shards.push({ x0: tip.x, y0: tip.y, x1: left.x, y1: left.y });
        shards.push({ x0: left.x, y0: left.y, x1: right.x, y1: right.y });
        shards.push({ x0: right.x, y0: right.y, x1: tip.x, y1: tip.y });
      }
      strokeSegments(ctx, shards, 7, hexToRgba(color, fade * 0.16));
      strokeSegments(ctx, shards, 2.6, hexToRgba(color, fade * 0.94));
    }

    // 3. Ground Cracks
    if (cfg.cl_s1ndrom_visual_freeze_cracks) {
      const color = cfg.cl_s1ndrom_visual_freeze_cracks_color;
      const cracks: EdgeSegment[] = [];
      const gx = pos.x;
      const gy = pos.y + 29;
      const spread = 0.35 + progress * 0.65;
      for (let arm = 0; arm < 7; arm++) {
        const ang = (2 * PI * arm) / 7 + 0.08 * Math.sin(age * 12 + arm);
        const dx = Math.cos(ang);
        const dy = Math.sin(ang) * 0.54;
        const sx = -dy;
        const sy = dx;
        const reach = (21 + ((arm * 5) % 4) * 6) * spread;
        const p0 = { x: gx, y: gy };
        const p1 = { x: gx + dx * reach * 0.34 + sx * (3 + (arm % 3) * 1.7) * spread, y: gy + dy * reach * 0.34 + sy * (3 + (arm % 3) * 1.7) * spread };
        const p2 = { x: gx + dx * reach * 0.7 - sx * (4 + (arm % 2) * 2.2) * spread, y: gy + dy * reach * 0.7 - sy * (4 + (arm % 2) * 2.2) * spread };
        const p3 = { x: gx + dx * reach + sx * (2 + (arm % 4)) * spread, y: gy + dy * reach + sy * (2 + (arm % 4)) * spread };
        cracks.push({ x0: p0.x, y0: p0.y, x1: p1.x, y1: p1.y });
        cracks.push({ x0: p1.x, y0: p1.y, x1: p2.x, y1: p2.y });
        cracks.push({ x0: p2.x, y0: p2.y, x1: p3.x, y1: p3.y });
        if (arm % 2 === 0) {
          const bt = { x: p1.x + sx * (10 + (arm % 3) * 3) * spread + dx * 5 * spread, y: p1.y + sy * (10 + (arm % 3) * 3) * spread + dy * 5 * spread };
          const be = { x: bt.x + dx * 7 * spread - sx * 3 * spread, y: bt.y + dy * 7 * spread - sy * 3 * spread };
          cracks.push({ x0: p1.x, y0: p1.y, x1: bt.x, y1: bt.y });
          cracks.push({ x0: bt.x, y0: bt.y, x1: be.x, y1: be.y });
        }
      }
      strokeSegments(ctx, cracks, 6, hexToRgba(color, fade * 0.14));
      strokeSegments(ctx, cracks, 2.2, hexToRgba(color, fade * 0.88));
    }

    // 4. Ice Wave
    if (cfg.cl_s1ndrom_visual_freeze_wave) {
      const color = cfg.cl_s1ndrom_visual_freeze_wave_color;
      const segs: EdgeSegment[] = [];
      const trail: EdgeSegment[] = [];
      const cx = pos.x;
      const cy = pos.y + 27;
      const rx = 12 + progress * 92;
      const ry = 3 + progress * 17;
      const count = 56;
      for (let i = 0; i < count; i++) {
        const a0 = (2 * PI * i) / count;
        const a1 = (2 * PI * (i + 1)) / count;
        const r0 = 1 + 0.035 * Math.sin(a0 * 5 + 1.2);
        const r1 = 1 + 0.035 * Math.sin(a1 * 5 + 1.2);
        segs.push({
          x0: cx + Math.cos(a0) * rx * r0,
          y0: cy + Math.sin(a0) * ry * r0,
          x1: cx + Math.cos(a1) * rx * r1,
          y1: cy + Math.sin(a1) * ry * r1,
        });
        trail.push({
          x0: cx + Math.cos(a0) * (rx - 11),
          y0: cy + Math.sin(a0) * ry * 0.72,
          x1: cx + Math.cos(a1) * (rx - 11),
          y1: cy + Math.sin(a1) * ry * 0.72,
        });
      }
      strokeSegments(ctx, segs, 9, hexToRgba(color, fade * 0.11));
      strokeSegments(ctx, segs, 3, hexToRgba(color, fade * 0.84));
      strokeSegments(ctx, trail, 1.6, hexToRgba(color, fade * 0.38));
    }
  }

  // Persistent while-frozen FX (also briefly visible during entry preview so users can tweak them live!)
  if (localTee.frozen || entryActive) {
    const pos = localTee;

    // 5. Electric Aura
    if (cfg.cl_s1ndrom_visual_freeze_aura) {
      const color = cfg.cl_s1ndrom_visual_freeze_aura_color;
      const aura: EdgeSegment[] = [];
      for (let arc = 0; arc < 6; arc++) {
        const arcStart = (2 * PI * arc) / 6;
        for (let seg = 0; seg < 6; seg++) {
          const t0 = seg / 6;
          const t1 = (seg + 1) / 6;
          const a0 = arcStart + t0 * (PI / 3) * 0.74;
          const a1 = arcStart + t1 * (PI / 3) * 0.74;
          const r0 = 36 + 3.8 * Math.sin(time * 7 + a0 * 5) + 1.8 * Math.sin(time * 17 + arc);
          const r1 = 36 + 3.8 * Math.sin(time * 7 + a1 * 5) + 1.8 * Math.sin(time * 17 + arc);
          aura.push({
            x0: pos.x + Math.cos(a0) * r0,
            y0: pos.y + Math.sin(a0) * r0 * 0.86,
            x1: pos.x + Math.cos(a1) * r1,
            y1: pos.y + Math.sin(a1) * r1 * 0.86,
          });
        }
        const ba = arcStart + (PI / 3) * 0.39;
        const br = 38 + 2 * Math.sin(time * 14 + arc);
        const root = { x: pos.x + Math.cos(ba) * br, y: pos.y + Math.sin(ba) * br * 0.86 };
        const mid = { x: root.x + Math.cos(ba + 0.8) * 7, y: root.y + Math.sin(ba + 0.8) * 7 };
        const tip = { x: mid.x + Math.cos(ba - 0.9) * 6, y: mid.y + Math.sin(ba - 0.9) * 6 };
        aura.push({ x0: root.x, y0: root.y, x1: mid.x, y1: mid.y });
        aura.push({ x0: mid.x, y0: mid.y, x1: tip.x, y1: tip.y });
      }
      const flicker = 0.72 + 0.28 * Math.sin(time * 28);
      strokeSegments(ctx, aura, 9, hexToRgba(color, 0.12 * flicker));
      strokeSegments(ctx, aura, 2.6, hexToRgba(color, 0.86 * flicker));
    }

    // 6. Crystal Shell
    if (cfg.cl_s1ndrom_visual_freeze_shell) {
      const color = cfg.cl_s1ndrom_visual_freeze_shell_color;
      const b = 1 + 0.018 * Math.sin(time * 2.6);
      const pts: Vec2[] = [
        { x: pos.x - 16 * b, y: pos.y - 38 * b },
        { x: pos.x + 13 * b, y: pos.y - 37 * b },
        { x: pos.x + 27 * b, y: pos.y - 16 * b },
        { x: pos.x + 24 * b, y: pos.y + 19 * b },
        { x: pos.x + 10 * b, y: pos.y + 37 * b },
        { x: pos.x - 13 * b, y: pos.y + 35 * b },
        { x: pos.x - 26 * b, y: pos.y + 17 * b },
        { x: pos.x - 28 * b, y: pos.y - 17 * b },
      ];
      const shell: EdgeSegment[] = [];
      for (let i = 0; i < 8; i++) {
        shell.push({ x0: pts[i].x, y0: pts[i].y, x1: pts[(i + 1) % 8].x, y1: pts[(i + 1) % 8].y });
      }
      const center = { x: pos.x, y: pos.y - 2 };
      shell.push({ x0: pts[0].x, y0: pts[0].y, x1: pts[4].x, y1: pts[4].y });
      shell.push({ x0: pts[2].x, y0: pts[2].y, x1: pts[6].x, y1: pts[6].y });
      shell.push({ x0: pts[1].x, y0: pts[1].y, x1: pts[5].x, y1: pts[5].y });
      shell.push({ x0: pts[3].x, y0: pts[3].y, x1: pts[7].x, y1: pts[7].y });
      shell.push({ x0: pts[1].x, y0: pts[1].y, x1: center.x, y1: center.y });
      shell.push({ x0: pts[5].x, y0: pts[5].y, x1: center.x, y1: center.y });
      shell.push({ x0: pts[3].x, y0: pts[3].y, x1: center.x, y1: center.y });
      shell.push({ x0: pts[7].x, y0: pts[7].y, x1: center.x, y1: center.y });

      const shimmer = 0.72 + 0.28 * Math.sin(time * 3.8);
      strokeSegments(ctx, shell, 7, hexToRgba(color, 0.12 * shimmer));
      strokeSegments(ctx, shell, 1.9, hexToRgba(color, 0.82 * shimmer));
    }
  }
}

export function renderSandbox(
  ctx: CanvasRenderingContext2D,
  width: number,
  height: number,
  state: RenderContextState
): { scale: number; offsetX: number; offsetY: number } {
  const { map, tees, localTee, time, tick, config: cfg } = state;
  const worldW = map.cols * TILE_SIZE;
  const worldH = map.rows * TILE_SIZE;

  // Deep dark atmospheric backdrop
  ctx.fillStyle = '#090a10';
  ctx.fillRect(0, 0, width, height);

  // Compute crisp letterbox-free contain scale
  const scale = Math.min(width / worldW, height / worldH);
  const offsetX = (width - worldW * scale) * 0.5;
  const offsetY = (height - worldH * scale) * 0.5;

  ctx.save();
  ctx.translate(offsetX, offsetY);
  ctx.scale(scale, scale);

  // Subtle DDNet sky gradient inside arena
  const bg = ctx.createLinearGradient(0, 0, 0, worldH);
  bg.addColorStop(0, '#0f121e');
  bg.addColorStop(0.6, '#131626');
  bg.addColorStop(1, '#0b0d17');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, worldW, worldH);

  // Subtle background grid (32px tile grid)
  ctx.strokeStyle = 'rgba(255, 255, 255, 0.028)';
  ctx.lineWidth = 1;
  ctx.beginPath();
  for (let x = 0; x <= worldW; x += TILE_SIZE) {
    ctx.moveTo(x, 0);
    ctx.lineTo(x, worldH);
  }
  for (let y = 0; y <= worldH; y += TILE_SIZE) {
    ctx.moveTo(0, y);
    ctx.lineTo(worldW, y);
  }
  ctx.stroke();

  // Draw map tiles (fills only, NO individual tile borders inside connected regions)
  for (let r = 0; r < map.rows; r++) {
    for (let c = 0; c < map.cols; c++) {
      const tile = map.tiles[r * map.cols + c] as TileType;
      if (tile === TileType.EMPTY) continue;
      const x = c * TILE_SIZE;
      const y = r * TILE_SIZE;

      if (tile === TileType.SOLID) {
        ctx.fillStyle = '#202437';
        ctx.fillRect(x, y, TILE_SIZE, TILE_SIZE);
        ctx.fillStyle = 'rgba(255,255,255,0.035)';
        ctx.fillRect(x + 2, y + 2, TILE_SIZE - 4, 4);
        ctx.fillStyle = 'rgba(0,0,0,0.22)';
        ctx.fillRect(x, y + TILE_SIZE - 3, TILE_SIZE, 3);
      } else if (tile === TileType.FREEZE) {
        ctx.fillStyle = 'rgba(14, 108, 168, 0.30)';
        ctx.fillRect(x, y, TILE_SIZE, TILE_SIZE);
        // Subtle frost sheen
        ctx.fillStyle = 'rgba(145, 228, 255, 0.08)';
        ctx.beginPath();
        ctx.moveTo(x + 4, y + TILE_SIZE - 4);
        ctx.lineTo(x + TILE_SIZE - 4, y + 4);
        ctx.lineTo(x + TILE_SIZE - 4, y + 10);
        ctx.lineTo(x + 10, y + TILE_SIZE - 4);
        ctx.closePath();
        ctx.fill();
      } else if (tile === TileType.DEEP_FREEZE) {
        ctx.fillStyle = 'rgba(116, 42, 186, 0.32)';
        ctx.fillRect(x, y, TILE_SIZE, TILE_SIZE);
        ctx.fillStyle = 'rgba(216, 150, 255, 0.1)';
        ctx.fillRect(x + 6, y + 6, TILE_SIZE - 12, TILE_SIZE - 12);
      } else if (tile === TileType.TELEPORT_IN) {
        ctx.fillStyle = 'rgba(255, 179, 20, 0.24)';
        ctx.fillRect(x, y, TILE_SIZE, TILE_SIZE);
      } else if (tile === TileType.TELEPORT_OUT) {
        ctx.fillStyle = 'rgba(255, 179, 20, 0.12)';
        ctx.fillRect(x, y, TILE_SIZE, TILE_SIZE);
      }
    }
  }

  // Subtle zone labels
  ctx.font = '700 9px ui-monospace, monospace';
  ctx.textAlign = 'center';
  ctx.fillStyle = 'rgba(140, 225, 255, 0.65)';
  ctx.fillText('FREEZE PIT', 22 * TILE_SIZE, 23.6 * TILE_SIZE);
  ctx.fillText('ALED WALL', 20 * TILE_SIZE, 12.6 * TILE_SIZE);
  ctx.fillStyle = 'rgba(215, 150, 255, 0.72)';
  ctx.fillText('DEEP FREEZE', 37.5 * TILE_SIZE, 18.2 * TILE_SIZE);
  ctx.fillStyle = 'rgba(255, 195, 70, 0.8)';
  ctx.fillText('TP IN', map.teleInCenter.x, map.teleInCenter.y + 3);
  ctx.fillText('TP OUT', map.teleOutCenter.x, map.teleOutCenter.y + 3);

  // S1ndrom outer-edge boundary stripes (exact port of apply-map-tile-highlights.ps1)
  if (cfg.cl_s1ndrom_visual_freeze_tiles) {
    const col = cfg.cl_s1ndrom_visual_freeze_tiles_color;
    strokeSegments(ctx, map.freezeEdges, 8, hexToRgba(col, 0.2));
    strokeSegments(ctx, map.freezeEdges, 4, hexToRgba(col, 0.96));
  }
  if (cfg.cl_s1ndrom_visual_deep_freeze_tiles) {
    const col = cfg.cl_s1ndrom_visual_deep_freeze_tiles_color;
    strokeSegments(ctx, map.deepFreezeEdges, 8, hexToRgba(col, 0.2));
    strokeSegments(ctx, map.deepFreezeEdges, 4, hexToRgba(col, 0.96));
  }
  if (cfg.cl_s1ndrom_visual_teleport_tiles) {
    const col = cfg.cl_s1ndrom_visual_teleport_tiles_color;
    strokeSegments(ctx, map.teleportEdges, 8, hexToRgba(col, 0.2));
    strokeSegments(ctx, map.teleportEdges, 4, hexToRgba(col, 0.96));
  }

  // HZ Run & Jump Trajectory Preview
  if (cfg.cl_hz_trajectory && state.trajectoryPoints.length > 1) {
    ctx.beginPath();
    ctx.moveTo(state.trajectoryPoints[0].x, state.trajectoryPoints[0].y);
    for (let i = 1; i < state.trajectoryPoints.length; i++) {
      ctx.lineTo(state.trajectoryPoints[i].x, state.trajectoryPoints[i].y);
    }
    ctx.strokeStyle = 'rgba(30, 242, 199, 0.85)';
    ctx.lineWidth = 2.5;
    ctx.stroke();

    // If Avoid Freeze detected a future freeze tile entry, mark the predicted hit point
    if (state.avoidHitPos && cfg.cl_avoid_freeze) {
      ctx.beginPath();
      ctx.arc(state.avoidHitPos.x, state.avoidHitPos.y, 6, 0, PI * 2);
      ctx.fillStyle = state.avoidTriggered
        ? 'rgba(255, 65, 90, 0.92)'
        : 'rgba(255, 195, 45, 0.75)';
      ctx.fill();
    }
  }

  // HZ Grenade Parabolic Trajectory Preview
  if (cfg.cl_hz_grenade_trajectory && state.grenadePoints.length > 1) {
    ctx.save();
    ctx.setLineDash([7, 5]);
    ctx.beginPath();
    ctx.moveTo(state.grenadePoints[0].x, state.grenadePoints[0].y);
    for (let i = 1; i < state.grenadePoints.length; i++) {
      ctx.lineTo(state.grenadePoints[i].x, state.grenadePoints[i].y);
    }
    ctx.strokeStyle = 'rgba(255, 184, 51, 0.92)';
    ctx.lineWidth = 2.4;
    ctx.stroke();
    ctx.restore();

    const last = state.grenadePoints[state.grenadePoints.length - 1];
    ctx.beginPath();
    ctx.arc(last.x, last.y, 5, 0, PI * 2);
    ctx.strokeStyle = 'rgba(255, 184, 51, 0.95)';
    ctx.lineWidth = 2;
    ctx.stroke();
  }

  // Grenade explosion rings
  for (const exp of state.grenadeExplosions) {
    const age = time - exp.start;
    if (age < 0 || age > 0.45) continue;
    const p = age / 0.45;
    ctx.beginPath();
    ctx.arc(exp.x, exp.y, 12 + p * 68, 0, PI * 2);
    ctx.fillStyle = `rgba(255, 160, 40, ${(1 - p) * 0.28})`;
    ctx.fill();
    ctx.strokeStyle = `rgba(255, 215, 110, ${(1 - p) * 0.88})`;
    ctx.lineWidth = 3 * (1 - p);
    ctx.stroke();
  }

  // Hooks (drawn under tees)
  for (const tee of tees) {
    if (tee.hookActive) {
      drawHookChain(ctx, tee, tee.hookPos, time, cfg);
    }
  }

  // Tees
  for (const tee of tees) {
    drawTeeBody(ctx, tee, time);
  }

  // S1ndrom Player Neon Visuals (exact port of apply-visuals-customization.ps1)
  const pulse = 0.82 + 0.18 * (0.5 + 0.5 * Math.sin(tick * 0.16));
  const outlineAlpha = Math.max(0, Math.min(1, cfg.cl_s1ndrom_visual_outline_opacity / 100));
  const haloAlpha = Math.max(0, Math.min(1, cfg.cl_s1ndrom_visual_halo_opacity / 100));
  const tracerAlpha = Math.max(0, Math.min(1, cfg.cl_s1ndrom_visual_tracer_opacity / 100));

  const resolvePlayerColor = (tee: TeeEntity, baseHex: string): string => {
    if (tee.role === 'dummy' && cfg.cl_s1ndrom_visual_highlight_dummy) {
      return cfg.cl_s1ndrom_visual_dummy_color;
    }
    if (tee.role === 'foe' && cfg.cl_s1ndrom_visual_highlight_foes) {
      return cfg.cl_s1ndrom_visual_foes_color;
    }
    if (tee.role === 'friend' && cfg.cl_s1ndrom_visual_highlight_friends) {
      return cfg.cl_s1ndrom_visual_friends_color;
    }
    return baseHex;
  };

  for (const tee of tees) {
    if (tee.role === 'local') continue;

    // Tracers
    if (cfg.cl_s1ndrom_visual_tracers && tracerAlpha > 0) {
      const col = resolvePlayerColor(tee, cfg.cl_s1ndrom_visual_tracer_color);
      const w = cfg.cl_s1ndrom_visual_tracer_thickness;
      const seg: EdgeSegment[] = [{ x0: localTee.x, y0: localTee.y, x1: tee.x, y1: tee.y }];
      strokeSegments(ctx, seg, w + 7, hexToRgba(col, tracerAlpha * 0.16));
      strokeSegments(ctx, seg, w + 3, hexToRgba(col, tracerAlpha * 0.34));
      strokeSegments(ctx, seg, w, hexToRgba(col, tracerAlpha));
    }

    // Pulsing Halo (48 segments, 3 layers)
    if (cfg.cl_s1ndrom_visual_halo && haloAlpha > 0) {
      const col = resolvePlayerColor(tee, cfg.cl_s1ndrom_visual_halo_color);
      const w = cfg.cl_s1ndrom_visual_halo_thickness;
      const count = 48;
      for (let layer = 0; layer < 3; layer++) {
        const radius = (25 + (2 - layer) * 2.5) * pulse;
        const ring: EdgeSegment[] = [];
        for (let i = 0; i < count; i++) {
          const a0 = (2 * PI * i) / count;
          const a1 = (2 * PI * (i + 1)) / count;
          ring.push({
            x0: tee.x + Math.cos(a0) * radius,
            y0: tee.y + Math.sin(a0) * radius,
            x1: tee.x + Math.cos(a1) * radius,
            y1: tee.y + Math.sin(a1) * radius,
          });
        }
        const layerScale = layer === 2 ? 1 : layer === 1 ? 0.38 : 0.18;
        strokeSegments(
          ctx,
          ring,
          w + (2 - layer) * 2.5,
          hexToRgba(col, haloAlpha * layerScale)
        );
      }
    }

    // Chamfered 8-point Neon Outline
    if (cfg.cl_s1ndrom_visual_outline && outlineAlpha > 0) {
      const col = resolvePlayerColor(tee, cfg.cl_s1ndrom_visual_outline_color);
      const w = cfg.cl_s1ndrom_visual_outline_thickness;
      const hw = 22;
      const hh = 27;
      const cut = 7;
      const pts: Vec2[] = [
        { x: tee.x - hw + cut, y: tee.y - hh },
        { x: tee.x + hw - cut, y: tee.y - hh },
        { x: tee.x + hw, y: tee.y - hh + cut },
        { x: tee.x + hw, y: tee.y + hh - cut },
        { x: tee.x + hw - cut, y: tee.y + hh },
        { x: tee.x - hw + cut, y: tee.y + hh },
        { x: tee.x - hw, y: tee.y + hh - cut },
        { x: tee.x - hw, y: tee.y - hh + cut },
      ];
      const box: EdgeSegment[] = [];
      for (let i = 0; i < 8; i++) {
        box.push({ x0: pts[i].x, y0: pts[i].y, x1: pts[(i + 1) % 8].x, y1: pts[(i + 1) % 8].y });
      }
      strokeSegments(ctx, box, w + 7, hexToRgba(col, outlineAlpha * 0.15));
      strokeSegments(ctx, box, w + 3.5, hexToRgba(col, outlineAlpha * 0.32));
      strokeSegments(ctx, box, w, hexToRgba(col, outlineAlpha));
    }

    // DDNet Aim Target Marker / Lock Indicator
    if (
      state.aimTargetId === tee.id &&
      (cfg.cl_hook_aim || (cfg.cl_aim_practice_enabled && cfg.cl_aim_practice_show_target))
    ) {
      ctx.save();
      ctx.translate(tee.x, tee.y);
      ctx.strokeStyle = cfg.cl_aim_practice_target_lock ? '#ff3b5c' : '#0de0ff';
      ctx.lineWidth = 2;
      const s = 30;
      ctx.beginPath();
      ctx.moveTo(-s, -s + 10);
      ctx.lineTo(-s, -s);
      ctx.lineTo(-s + 10, -s);
      ctx.moveTo(s - 10, -s);
      ctx.lineTo(s, -s);
      ctx.lineTo(s, -s + 10);
      ctx.moveTo(s, s - 10);
      ctx.lineTo(s, s);
      ctx.lineTo(s - 10, s);
      ctx.moveTo(-s + 10, s);
      ctx.lineTo(-s, s);
      ctx.lineTo(-s, s - 10);
      ctx.stroke();
      ctx.restore();
    }
  }

  // Freeze FX on local tee
  drawFreezeFx(ctx, state);

  // MRX-style FOV Sector (port of RenderS1ndromFov in apply-controls-updates.ps1)
  if (cfg.cl_hook_aim_show_fov) {
    const aimLen = Math.hypot(localTee.aimX, localTee.aimY) || 1;
    const ax = localTee.aimX / aimLen;
    const ay = localTee.aimY / aimLen;
    const baseAngle = Math.atan2(ay, ax);
    const halfAngle = (cfg.cl_hook_aim_fov * PI) / 360;

    // Subtle tinted wedge fill
    ctx.beginPath();
    ctx.moveTo(localTee.x, localTee.y);
    ctx.arc(localTee.x, localTee.y, LASER_REACH, baseAngle - halfAngle, baseAngle + halfAngle);
    ctx.closePath();
    ctx.fillStyle = 'rgba(13, 242, 255, 0.045)';
    ctx.fill();

    // Bright cyan rays & arc
    const leftX = localTee.x + Math.cos(baseAngle - halfAngle) * LASER_REACH;
    const leftY = localTee.y + Math.sin(baseAngle - halfAngle) * LASER_REACH;
    const rightX = localTee.x + Math.cos(baseAngle + halfAngle) * LASER_REACH;
    const rightY = localTee.y + Math.sin(baseAngle + halfAngle) * LASER_REACH;
    ctx.beginPath();
    ctx.moveTo(localTee.x, localTee.y);
    ctx.lineTo(leftX, leftY);
    ctx.moveTo(localTee.x, localTee.y);
    ctx.lineTo(rightX, rightY);
    ctx.strokeStyle = 'rgba(13, 242, 255, 0.92)';
    ctx.lineWidth = 1.8;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(localTee.x, localTee.y, LASER_REACH, baseAngle - halfAngle, baseAngle + halfAngle);
    ctx.strokeStyle = 'rgba(13, 242, 255, 0.72)';
    ctx.lineWidth = 1.5;
    ctx.stroke();

    // White center aim line
    ctx.beginPath();
    ctx.moveTo(localTee.x, localTee.y);
    ctx.lineTo(localTee.x + ax * LASER_REACH, localTee.y + ay * LASER_REACH);
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.65)';
    ctx.lineWidth = 1.2;
    ctx.stroke();
  }

  // DDNet Aim practice circle (if enabled from the Aim Practice view)
  if (cfg.cl_aim_practice_enabled && cfg.cl_aim_practice_show_fov) {
    ctx.beginPath();
    ctx.arc(localTee.x, localTee.y, cfg.cl_aim_practice_fov * 0.7, 0, PI * 2);
    ctx.strokeStyle = 'rgba(122, 56, 242, 0.55)';
    ctx.setLineDash([4, 4]);
    ctx.lineWidth = 1.5;
    ctx.stroke();
    ctx.setLineDash([]);
  }

  // Crosshair at cursor
  const cx = state.cursorWorld.x;
  const cy = state.cursorWorld.y;
  ctx.save();
  ctx.translate(cx, cy);
  if (cfg.cl_aim_practice_enabled && cfg.cl_aim_practice_crosshair) {
    ctx.strokeStyle = '#7a38f2';
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    ctx.arc(0, 0, 8, 0, PI * 2);
    ctx.moveTo(-13, 0);
    ctx.lineTo(-5, 0);
    ctx.moveTo(5, 0);
    ctx.lineTo(13, 0);
    ctx.moveTo(0, -13);
    ctx.lineTo(0, -5);
    ctx.moveTo(0, 5);
    ctx.lineTo(0, 13);
    ctx.stroke();
  } else {
    ctx.strokeStyle = 'rgba(240, 240, 250, 0.7)';
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.moveTo(-7, 0);
    ctx.lineTo(7, 0);
    ctx.moveTo(0, -7);
    ctx.lineTo(0, 7);
    ctx.stroke();
  }
  ctx.restore();

  // Subtle world-space PixelWalk pulse badge
  if (state.pixelWalkFlash > 0) {
    ctx.save();
    ctx.font = '700 10px ui-monospace, monospace';
    ctx.textAlign = 'center';
    ctx.fillStyle = `rgba(13, 224, 255, ${state.pixelWalkFlash})`;
    ctx.fillText('1-TICK STEP', localTee.x, localTee.y - 36);
    ctx.restore();
  }

  ctx.restore();
  return { scale, offsetX, offsetY };
}
