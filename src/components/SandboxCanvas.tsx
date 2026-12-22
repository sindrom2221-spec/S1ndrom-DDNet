import { useEffect, useImperativeHandle, useRef, forwardRef } from 'react';
import { S1ndromConfig } from '../config/s1ndromConfig';
import {
  SandboxMap,
  TILE_SIZE,
  TileType,
  createSandboxMap,
  getTileAt,
  isFreezeTile,
} from '../game/mapData';
import { TeeEntity, Vec2, renderSandbox } from '../game/renderer';

export interface TasStatus {
  state: 'idle' | 'recording' | 'playing';
  frames: number;
  playIndex: number;
  maxFrames: number;
}

export interface SandboxHandle {
  triggerFreezeFx: () => void;
  toggleDummyFreeze: () => void;
  resetArena: () => void;
  tasRecord: () => void;
  tasPlay: () => void;
  tasStop: () => void;
  triggerDummyHammer: () => void;
}

interface SandboxCanvasProps {
  config: S1ndromConfig;
  onTasStatusChange: (status: TasStatus) => void;
  onToast: (msg: string) => void;
}

interface TasFrame {
  dir: number;
  jump: boolean;
  hook: boolean;
  aimX: number;
  aimY: number;
}

const TICK_RATE = 50; // DDNet native tick rate: 50 Hz
const DT = 1 / TICK_RATE;
const GRAVITY = 900;
const MOVE_ACCEL_GROUND = 2400;
const MOVE_ACCEL_AIR = 1550;
const MAX_SPEED_X = 330;
const JUMP_VY = -425;
const TEE_RADIUS = 14;
const HOOK_MAX_LEN = 380;
const HOOK_PULL_ACCEL = 1900;
const MAX_TAS_FRAMES = 3000; // 60 seconds @ 50Hz

function isSolidAt(map: SandboxMap, x: number, y: number): boolean {
  return getTileAt(map, x, y) === TileType.SOLID;
}

function hasLineOfSight(map: SandboxMap, a: Vec2, b: Vec2): boolean {
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  const dist = Math.hypot(dx, dy);
  const steps = Math.max(1, Math.ceil(dist / 10));
  for (let i = 1; i < steps; i++) {
    const t = i / steps;
    if (isSolidAt(map, a.x + dx * t, a.y + dy * t)) return false;
  }
  return true;
}

function intersectSolid(
  map: SandboxMap,
  from: Vec2,
  to: Vec2
): Vec2 | null {
  const dx = to.x - from.x;
  const dy = to.y - from.y;
  const dist = Math.hypot(dx, dy);
  const steps = Math.max(1, Math.ceil(dist / 6));
  for (let i = 1; i <= steps; i++) {
    const t = i / steps;
    const x = from.x + dx * t;
    const y = from.y + dy * t;
    if (isSolidAt(map, x, y)) {
      return { x, y };
    }
  }
  return null;
}

function moveWithCollisions(
  map: SandboxMap,
  tee: { x: number; y: number; vx: number; vy: number },
  dt: number
): boolean {
  let grounded = false;

  // Horizontal
  const nextX = tee.x + tee.vx * dt;
  const dirX = Math.sign(tee.vx);
  const checkX = nextX + dirX * TEE_RADIUS;
  if (
    dirX !== 0 &&
    (isSolidAt(map, checkX, tee.y - TEE_RADIUS + 4) ||
      isSolidAt(map, checkX, tee.y + TEE_RADIUS - 4))
  ) {
    tee.vx = 0;
  } else {
    tee.x = nextX;
  }

  // Vertical
  const nextY = tee.y + tee.vy * dt;
  const dirY = Math.sign(tee.vy);
  const checkY = nextY + dirY * TEE_RADIUS;
  if (
    dirY !== 0 &&
    (isSolidAt(map, tee.x - TEE_RADIUS + 4, checkY) ||
      isSolidAt(map, tee.x + TEE_RADIUS - 4, checkY))
  ) {
    if (dirY > 0) grounded = true;
    tee.vy = 0;
  } else {
    tee.y = nextY;
  }

  return grounded;
}

function createInitialTees(): TeeEntity[] {
  return [
    {
      id: 0,
      name: 'S1ndrom',
      role: 'local',
      x: 10.5 * TILE_SIZE,
      y: 18.8 * TILE_SIZE,
      vx: 0,
      vy: 0,
      aimX: 1,
      aimY: -0.25,
      bodyColor: '#5b6cf9',
      feetColor: '#2c3470',
      frozen: false,
      freezeTimer: 0,
      deepFrozen: false,
      hookActive: false,
      hookPos: { x: 0, y: 0 },
      hookTargetId: null,
      aledExitWindow: 0,
      aledWallX: 0,
      aledWallY: 0,
      hammerPulse: 0,
    },
    {
      id: 1,
      name: 'Dummy',
      role: 'dummy',
      x: 12.6 * TILE_SIZE,
      y: 10.4 * TILE_SIZE,
      vx: 0,
      vy: 0,
      aimX: -1,
      aimY: 0.2,
      bodyColor: '#8f5cf6',
      feetColor: '#48288a',
      frozen: false,
      freezeTimer: 0,
      deepFrozen: false,
      hookActive: false,
      hookPos: { x: 0, y: 0 },
      hookTargetId: null,
      aledExitWindow: 0,
      aledWallX: 0,
      aledWallY: 0,
      hammerPulse: 0,
    },
    {
      id: 2,
      name: 'Teammate',
      role: 'friend',
      x: 18.2 * TILE_SIZE,
      y: 16 * TILE_SIZE,
      vx: 0,
      vy: 0,
      aimX: 1,
      aimY: 0,
      bodyColor: '#22c55e',
      feetColor: '#166534',
      frozen: false,
      freezeTimer: 0,
      deepFrozen: false,
      hookActive: false,
      hookPos: { x: 0, y: 0 },
      hookTargetId: null,
      aledExitWindow: 0,
      aledWallX: 0,
      aledWallY: 0,
      hammerPulse: 0,
    },
    {
      id: 3,
      name: 'Marked Foe',
      role: 'foe',
      x: 31.2 * TILE_SIZE,
      y: 19.4 * TILE_SIZE,
      vx: 0,
      vy: 0,
      aimX: -1,
      aimY: -0.1,
      bodyColor: '#ef4444',
      feetColor: '#7f1d1d',
      frozen: false,
      freezeTimer: 0,
      deepFrozen: false,
      hookActive: false,
      hookPos: { x: 0, y: 0 },
      hookTargetId: null,
      aledExitWindow: 0,
      aledWallX: 0,
      aledWallY: 0,
      hammerPulse: 0,
    },
  ];
}

export const SandboxCanvas = forwardRef<SandboxHandle, SandboxCanvasProps>(
  ({ config, onTasStatusChange, onToast }, ref) => {
    const canvasRef = useRef<HTMLCanvasElement | null>(null);
    const configRef = useRef<S1ndromConfig>(config);
    configRef.current = config;

    const mapRef = useRef<SandboxMap>(createSandboxMap());
    const teesRef = useRef<TeeEntity[]>(createInitialTees());
    const keysRef = useRef({ left: false, right: false, jump: false, hook: false });
    const pixelWalkQueuedDirRef = useRef(0);
    const pixelWalkPendingRef = useRef(false);
    const pixelWalkFlashRef = useRef(0);
    const cursorWorldRef = useRef<Vec2>({ x: 18 * TILE_SIZE, y: 12 * TILE_SIZE });
    const transformRef = useRef({ scale: 1, offsetX: 0, offsetY: 0 });
    const freezeFxStartRef = useRef<number>(-1);
    const explosionsRef = useRef<Array<{ x: number; y: number; start: number }>>([]);
    const dummyHammerCounterRef = useRef(0);
    const wasLocalFrozenRef = useRef(false);
    const teleCooldownRef = useRef(0);
    const friendWasInFreezeRef = useRef(false);
    const timeRef = useRef(0);
    const tickRef = useRef(0);

    // TAS session memory
    const tasStateRef = useRef<'idle' | 'recording' | 'playing'>('idle');
    const tasFramesRef = useRef<TasFrame[]>([]);
    const tasPlayIdxRef = useRef(0);

    const emitTas = () => {
      onTasStatusChange({
        state: tasStateRef.current,
        frames: tasFramesRef.current.length,
        playIndex: tasPlayIdxRef.current,
        maxFrames: MAX_TAS_FRAMES,
      });
    };

    useImperativeHandle(ref, () => ({
      triggerFreezeFx: () => {
        const local = teesRef.current[0];
        local.frozen = true;
        local.freezeTimer = Math.max(
          configRef.current.cl_s1ndrom_visual_freeze_lightning_duration / 1000 + 0.35,
          1.2
        );
        freezeFxStartRef.current = timeRef.current;
        onToast('Freeze FX combo triggered');
      },
      toggleDummyFreeze: () => {
        const local = teesRef.current[0];
        local.frozen = !local.frozen;
        local.freezeTimer = local.frozen ? 99 : 0;
        if (local.frozen) freezeFxStartRef.current = timeRef.current;
        onToast(local.frozen ? 'Local tee held frozen (aura/shell preview)' : 'Local tee unfrozen');
      },
      resetArena: () => {
        teesRef.current = createInitialTees();
        freezeFxStartRef.current = -1;
        explosionsRef.current = [];
        tasStateRef.current = 'idle';
        tasPlayIdxRef.current = 0;
        emitTas();
        onToast('Arena reset');
      },
      tasRecord: () => {
        if (!configRef.current.cl_hz_test_mode) {
          onToast('Enable HZ test mode first to record TAS');
          return;
        }
        tasFramesRef.current = [];
        tasPlayIdxRef.current = 0;
        tasStateRef.current = 'recording';
        emitTas();
        onToast('HZ TAS recording started (max 60s)');
      },
      tasPlay: () => {
        if (!configRef.current.cl_hz_test_mode || tasFramesRef.current.length === 0) {
          onToast('Enable test mode and record a TAS first');
          return;
        }
        tasPlayIdxRef.current = 0;
        tasStateRef.current = 'playing';
        emitTas();
        onToast('HZ TAS playback started');
      },
      tasStop: () => {
        tasStateRef.current = 'idle';
        emitTas();
        onToast('HZ TAS stopped');
      },
      triggerDummyHammer: () => {
        const dummy = teesRef.current[1];
        dummy.hammerPulse = 1;
      },
    }));

    useEffect(() => {
      const handleKeyDown = (e: KeyboardEvent) => {
        const tag = (e.target as HTMLElement | null)?.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
        const code = e.code;

        if (code === 'KeyA' || code === 'ArrowLeft') {
          if (configRef.current.cl_pixel_walk && !e.repeat) {
            pixelWalkQueuedDirRef.current = -1;
            pixelWalkPendingRef.current = true;
            pixelWalkFlashRef.current = 1;
          }
          keysRef.current.left = true;
        } else if (code === 'KeyD' || code === 'ArrowRight') {
          if (configRef.current.cl_pixel_walk && !e.repeat) {
            pixelWalkQueuedDirRef.current = 1;
            pixelWalkPendingRef.current = true;
            pixelWalkFlashRef.current = 1;
          }
          keysRef.current.right = true;
        } else if (code === 'KeyW' || code === 'Space' || code === 'ArrowUp') {
          if (code === 'Space') e.preventDefault();
          keysRef.current.jump = true;
        } else if (code === 'ShiftLeft' || code === 'ShiftRight') {
          keysRef.current.hook = true;
        }
      };

      const handleKeyUp = (e: KeyboardEvent) => {
        const code = e.code;
        if (code === 'KeyA' || code === 'ArrowLeft') keysRef.current.left = false;
        else if (code === 'KeyD' || code === 'ArrowRight') keysRef.current.right = false;
        else if (code === 'KeyW' || code === 'Space' || code === 'ArrowUp')
          keysRef.current.jump = false;
        else if (code === 'ShiftLeft' || code === 'ShiftRight')
          keysRef.current.hook = false;
      };

      window.addEventListener('keydown', handleKeyDown);
      window.addEventListener('keyup', handleKeyUp);
      return () => {
        window.removeEventListener('keydown', handleKeyDown);
        window.removeEventListener('keyup', handleKeyUp);
      };
    }, []);

    useEffect(() => {
      const canvas = canvasRef.current;
      if (!canvas) return;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;

      let rafId = 0;
      let lastTime = performance.now();
      let accumulator = 0;
      let lastTasEmit = 0;

      const resize = () => {
        const parent = canvas.parentElement;
        if (!parent) return;
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        const w = parent.clientWidth;
        const h = parent.clientHeight;
        canvas.width = Math.max(1, Math.floor(w * dpr));
        canvas.height = Math.max(1, Math.floor(h * dpr));
        canvas.style.width = `${w}px`;
        canvas.style.height = `${h}px`;
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      };

      resize();
      window.addEventListener('resize', resize);
      const ro = new ResizeObserver(resize);
      if (canvas.parentElement) ro.observe(canvas.parentElement);

      const updateAim = () => {
        const local = teesRef.current[0];
        local.aimX = cursorWorldRef.current.x - local.x;
        local.aimY = cursorWorldRef.current.y - local.y;
      };

      const stepPhysics = () => {
        const cfg = configRef.current;
        const map = mapRef.current;
        const tees = teesRef.current;
        const local = tees[0];
        const dummy = tees[1];
        const friend = tees[2];
        const foe = tees[3];

        tickRef.current += 1;
        timeRef.current += DT;
        if (teleCooldownRef.current > 0) teleCooldownRef.current -= DT;
        if (pixelWalkFlashRef.current > 0) {
          pixelWalkFlashRef.current = Math.max(0, pixelWalkFlashRef.current - DT * 2.4);
        }

        // Disable TAS if test mode was switched off
        if (!cfg.cl_hz_test_mode && tasStateRef.current !== 'idle') {
          tasStateRef.current = 'idle';
          emitTas();
        }

        // Determine raw input (either manual or TAS playback)
        let dir = 0;
        let jump = keysRef.current.jump;
        let hook = keysRef.current.hook;
        let aimX = local.aimX;
        let aimY = local.aimY;

        if (tasStateRef.current === 'playing' && cfg.cl_hz_test_mode) {
          if (tasPlayIdxRef.current < tasFramesRef.current.length) {
            const f = tasFramesRef.current[tasPlayIdxRef.current++];
            dir = f.dir;
            jump = f.jump;
            hook = f.hook;
            aimX = f.aimX;
            aimY = f.aimY;
            local.aimX = aimX;
            local.aimY = aimY;
          } else {
            tasStateRef.current = 'idle';
            emitTas();
            onToast('HZ TAS playback finished');
          }
        } else {
          if (cfg.cl_pixel_walk) {
            // Single-tick movement pulse per key-down
            if (pixelWalkPendingRef.current) {
              dir = pixelWalkQueuedDirRef.current;
              pixelWalkPendingRef.current = false;
            } else {
              dir = 0;
            }
          } else {
            if (keysRef.current.left && !keysRef.current.right) dir = -1;
            else if (keysRef.current.right && !keysRef.current.left) dir = 1;
          }
          updateAim();
          aimX = local.aimX;
          aimY = local.aimY;
        }

        // Avoid Freeze lookahead predictor (1..20 ticks ahead)
        let avoidTriggered = false;
        let avoidHitPos: Vec2 | null = null;
        if (!local.frozen && (Math.abs(local.vx) > 5 || dir !== 0 || Math.abs(local.vy) > 5)) {
          const sim = { x: local.x, y: local.y, vx: local.vx, vy: local.vy };
          for (let t = 1; t <= 20; t++) {
            sim.vx += dir * MOVE_ACCEL_AIR * DT * 0.6;
            sim.vx *= 0.92;
            sim.vy += GRAVITY * DT;
            moveWithCollisions(map, sim, DT);
            if (isFreezeTile(getTileAt(map, sim.x, sim.y))) {
              avoidHitPos = { x: sim.x, y: sim.y };
              if (cfg.cl_avoid_freeze && t <= cfg.cl_hz_avoid_lookahead) {
                avoidTriggered = true;
                dir = sim.vx > 0 ? -1 : sim.vx < 0 ? 1 : -dir;
              }
              break;
            }
          }
        }

        // Record TAS frame if active
        if (tasStateRef.current === 'recording' && cfg.cl_hz_test_mode) {
          tasFramesRef.current.push({ dir, jump, hook, aimX, aimY });
          if (tasFramesRef.current.length >= MAX_TAS_FRAMES) {
            tasStateRef.current = 'idle';
            emitTas();
            onToast('HZ TAS recording reached the 60 second limit');
          }
        }

        // Hook Aim target selection (requires line of sight & inside FOV sector)
        let bestAimId: number | null = null;
        const aimLen = Math.hypot(local.aimX, local.aimY) || 1;
        const nAimX = local.aimX / aimLen;
        const nAimY = local.aimY / aimLen;
        const halfFovRad = (cfg.cl_hook_aim_fov * Math.PI) / 360;
        let bestScore = Infinity;

        for (let i = 1; i < tees.length; i++) {
          const target = tees[i];
          const dx = target.x - local.x;
          const dy = target.y - local.y;
          const dist = Math.hypot(dx, dy);
          if (dist < 10 || dist > 430) continue;
          const cosAng = Math.max(-1, Math.min(1, (dx * nAimX + dy * nAimY) / dist));
          const ang = Math.acos(cosAng);
          if (ang <= halfFovRad && hasLineOfSight(map, local, target)) {
            const score = cfg.cl_aim_practice_target_priority === 0 ? dist : ang;
            if (score < bestScore) {
              bestScore = score;
              bestAimId = target.id;
            }
          }
        }

        // Apply local hook physics
        if (hook && !local.frozen) {
          if (!local.hookActive) {
            let dirX = nAimX;
            let dirY = nAimY;
            if (cfg.cl_hook_aim && bestAimId !== null) {
              const t = tees.find((e) => e.id === bestAimId);
              if (t) {
                const d = Math.hypot(t.x - local.x, t.y - local.y) || 1;
                dirX = (t.x - local.x) / d;
                dirY = (t.y - local.y) / d;
              }
            }
            const end = { x: local.x + dirX * HOOK_MAX_LEN, y: local.y + dirY * HOOK_MAX_LEN };
            const hit = intersectSolid(map, local, end);
            if (hit) {
              local.hookActive = true;
              local.hookPos = hit;
            } else {
              // Hook briefly displays toward aim end even in open air so users can inspect Hook FX easily
              local.hookActive = true;
              local.hookPos = {
                x: local.x + dirX * 260,
                y: local.y + dirY * 260,
              };
            }
          } else {
            // Pull only if attached to a solid wall
            if (isSolidAt(map, local.hookPos.x, local.hookPos.y)) {
              const dx = local.hookPos.x - local.x;
              const dy = local.hookPos.y - local.y;
              const d = Math.hypot(dx, dy) || 1;
              if (d > 40) {
                local.vx += (dx / d) * HOOK_PULL_ACCEL * DT;
                local.vy += (dy / d) * HOOK_PULL_ACCEL * DT;
              }
            }
          }
        } else {
          local.hookActive = false;
        }

        // Check ground & apply local movement
        const onGround =
          isSolidAt(map, local.x - TEE_RADIUS + 4, local.y + TEE_RADIUS + 2) ||
          isSolidAt(map, local.x + TEE_RADIUS - 4, local.y + TEE_RADIUS + 2);

        if (!local.frozen) {
          const accel = onGround ? MOVE_ACCEL_GROUND : MOVE_ACCEL_AIR;
          if (dir !== 0) {
            local.vx += dir * accel * DT;
            local.vx = Math.max(-MAX_SPEED_X, Math.min(MAX_SPEED_X, local.vx));
          } else {
            local.vx *= onGround ? 0.72 : 0.94;
            if (Math.abs(local.vx) < 2) local.vx = 0;
          }
          if (jump && onGround) {
            local.vy = JUMP_VY;
          }
        } else {
          local.vx *= 0.85;
          local.freezeTimer -= DT;
          if (local.freezeTimer <= 0 && !isFreezeTile(getTileAt(map, local.x, local.y))) {
            local.frozen = false;
            local.deepFrozen = false;
          }
        }

        local.vy += GRAVITY * DT;
        moveWithCollisions(map, local, DT);

        // Tile triggers on local tee
        const tileNow = getTileAt(map, local.x, local.y);
        if (isFreezeTile(tileNow)) {
          local.frozen = true;
          local.deepFrozen = tileNow === TileType.DEEP_FREEZE;
          local.freezeTimer = Math.max(local.freezeTimer, 1.1);
        } else if (tileNow === TileType.TELEPORT_IN && teleCooldownRef.current <= 0) {
          local.x = map.teleOutCenter.x;
          local.y = map.teleOutCenter.y;
          local.vx = 120;
          local.vy = -120;
          teleCooldownRef.current = 0.8;
          onToast('Teleported to TP OUT');
        }

        // Trigger Freeze FX on transition into freeze
        if (local.frozen && !wasLocalFrozenRef.current) {
          freezeFxStartRef.current = timeRef.current;
        }
        wasLocalFrozenRef.current = local.frozen;

        // Animate Dummy (hooks ceiling periodically so users ALWAYS see Hook FX live!)
        const t = timeRef.current;
        dummy.x = 12.6 * TILE_SIZE + Math.sin(t * 1.1) * 48;
        dummy.y = 10.4 * TILE_SIZE + Math.cos(t * 2.2) * 4;
        dummy.vx = Math.cos(t * 1.1) * 52;
        dummy.aimX = Math.cos(t * 0.7);
        dummy.aimY = Math.sin(t * 0.7);
        // Periodic live showcase hook to ceiling
        dummy.hookActive = Math.sin(t * 0.9) > -0.25;
        dummy.hookPos = { x: 16.5 * TILE_SIZE, y: 2.9 * TILE_SIZE };
        if (dummy.hammerPulse > 0) dummy.hammerPulse = Math.max(0, dummy.hammerPulse - DT * 3.5);
        dummyHammerCounterRef.current += 1;
        if (dummyHammerCounterRef.current >= Math.max(1, cfg.cl_s1ndrom_dummy_hammer_interval) * 20) {
          dummyHammerCounterRef.current = 0;
        }

        // Animate Teammate patrolling back & forth across the Freeze wall (Auto Aled demo)
        const friendTargetX = 20 * TILE_SIZE + Math.sin(t * 0.95) * 110;
        friend.vx = (friendTargetX - friend.x) / DT;
        friend.x = friendTargetX;
        friend.y = 15.6 * TILE_SIZE + Math.sin(t * 2.5) * 12;
        friend.aimX = friend.vx >= 0 ? 1 : -1;
        friend.aimY = -0.15;
        const friendInFreeze = isFreezeTile(getTileAt(map, friend.x, friend.y));
        friend.frozen = friendInFreeze;
        if (friendWasInFreezeRef.current && !friendInFreeze) {
          // Teammate just exited the freeze wall -> 333ms Auto Aled window
          friend.aledExitWindow = 0.45;
          if (cfg.cl_auto_aled && Math.hypot(friend.x - local.x, friend.y - local.y) < 180) {
            local.hammerPulse = 1;
          }
        }
        if (friend.aledExitWindow > 0) friend.aledExitWindow = Math.max(0, friend.aledExitWindow - DT);
        friendWasInFreezeRef.current = friendInFreeze;

        // Animate Marked Foe patrolling right platform
        foe.x = 31.2 * TILE_SIZE + Math.sin(t * 0.8 + 1.5) * 58;
        foe.vx = Math.cos(t * 0.8 + 1.5) * 46;
        foe.y = 19.4 * TILE_SIZE;
        foe.aimX = local.x - foe.x;
        foe.aimY = local.y - foe.y;
        foe.hookActive = Math.sin(t * 0.8 + 2.0) > 0.35;
        foe.hookPos = { x: 29.5 * TILE_SIZE, y: 11.9 * TILE_SIZE };

        if (local.hammerPulse > 0) local.hammerPulse = Math.max(0, local.hammerPulse - DT * 3.5);

        // Clean old grenade explosions
        explosionsRef.current = explosionsRef.current.filter((e) => timeRef.current - e.start < 0.5);

        // Compute HZ Movement Trajectory Preview (32 ticks ahead)
        const trajectoryPoints: Vec2[] = [];
        if (cfg.cl_hz_trajectory) {
          const sim = { x: local.x, y: local.y, vx: local.vx, vy: local.vy };
          trajectoryPoints.push({ x: sim.x, y: sim.y });
          for (let i = 0; i < 32; i++) {
            const simOnGround =
              isSolidAt(map, sim.x - TEE_RADIUS + 4, sim.y + TEE_RADIUS + 2) ||
              isSolidAt(map, sim.x + TEE_RADIUS - 4, sim.y + TEE_RADIUS + 2);
            const acc = simOnGround ? MOVE_ACCEL_GROUND : MOVE_ACCEL_AIR;
            if (dir !== 0) {
              sim.vx += dir * acc * DT;
              sim.vx = Math.max(-MAX_SPEED_X, Math.min(MAX_SPEED_X, sim.vx));
            } else {
              sim.vx *= simOnGround ? 0.72 : 0.94;
            }
            sim.vy += GRAVITY * DT;
            moveWithCollisions(map, sim, DT);
            trajectoryPoints.push({ x: sim.x, y: sim.y });
          }
        }

        // Compute HZ Grenade Parabolic Trajectory Preview (collision-limited)
        const grenadePoints: Vec2[] = [];
        if (cfg.cl_hz_grenade_trajectory) {
          const dLen = Math.hypot(local.aimX, local.aimY) || 1;
          const gdx = local.aimX / dLen;
          const gdy = local.aimY / dLen;
          const speed = 720;
          const grav = 640;
          let prev = { x: local.x + gdx * 21, y: local.y + gdy * 21 };
          grenadePoints.push(prev);
          for (let step = 1; step <= 75; step++) {
            const st = step * 0.025;
            const next = {
              x: local.x + gdx * 21 + gdx * speed * st,
              y: local.y + gdy * 21 + gdy * speed * st + 0.5 * grav * st * st,
            };
            const hit = intersectSolid(map, prev, next);
            if (hit) {
              grenadePoints.push(hit);
              break;
            }
            grenadePoints.push(next);
            prev = next;
          }
        }

        // Throttle TAS frame count UI updates to ~10 Hz
        if (tasStateRef.current !== 'idle' && timeRef.current - lastTasEmit > 0.1) {
          lastTasEmit = timeRef.current;
          emitTas();
        }

        return { avoidTriggered, avoidHitPos, trajectoryPoints, grenadePoints, bestAimId };
      };

      let lastPreview = {
        avoidTriggered: false,
        avoidHitPos: null as Vec2 | null,
        trajectoryPoints: [] as Vec2[],
        grenadePoints: [] as Vec2[],
        bestAimId: null as number | null,
      };

      const frame = (now: number) => {
        const dt = Math.min(0.05, (now - lastTime) / 1000);
        lastTime = now;
        accumulator += dt;

        while (accumulator >= DT) {
          lastPreview = stepPhysics();
          accumulator -= DT;
        }

        const w = canvas.clientWidth;
        const h = canvas.clientHeight;
        transformRef.current = renderSandbox(ctx, w, h, {
          map: mapRef.current,
          tees: teesRef.current,
          localTee: teesRef.current[0],
          time: timeRef.current,
          tick: tickRef.current,
          freezeFxStart: freezeFxStartRef.current,
          avoidTriggered: lastPreview.avoidTriggered,
          avoidHitPos: lastPreview.avoidHitPos,
          trajectoryPoints: lastPreview.trajectoryPoints,
          grenadePoints: lastPreview.grenadePoints,
          aimTargetId: lastPreview.bestAimId,
          tasState: tasStateRef.current,
          tasFramesCount: tasFramesRef.current.length,
          tasPlayIndex: tasPlayIdxRef.current,
          cursorWorld: cursorWorldRef.current,
          config: configRef.current,
          grenadeExplosions: explosionsRef.current,
          pixelWalkFlash: pixelWalkFlashRef.current,
        });

        rafId = requestAnimationFrame(frame);
      };

      rafId = requestAnimationFrame(frame);

      return () => {
        cancelAnimationFrame(rafId);
        window.removeEventListener('resize', resize);
        ro.disconnect();
      };
    }, [onTasStatusChange, onToast]);

    const toWorld = (clientX: number, clientY: number): Vec2 => {
      const rect = canvasRef.current?.getBoundingClientRect();
      if (!rect) return { x: 0, y: 0 };
      const { scale, offsetX, offsetY } = transformRef.current;
      return {
        x: (clientX - rect.left - offsetX) / (scale || 1),
        y: (clientY - rect.top - offsetY) / (scale || 1),
      };
    };

    const handlePointerMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
      cursorWorldRef.current = toWorld(e.clientX, e.clientY);
    };

    const handlePointerDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
      cursorWorldRef.current = toWorld(e.clientX, e.clientY);
      if (e.button === 2) {
        keysRef.current.hook = true;
      } else if (e.button === 0) {
        // Fire visual grenade explosion at trajectory impact or hammer pulse nearby
        const local = teesRef.current[0];
        const aimLen = Math.hypot(local.aimX, local.aimY) || 1;
        const gdx = local.aimX / aimLen;
        const gdy = local.aimY / aimLen;
        const speed = 720;
        const grav = 640;
        let prev = { x: local.x + gdx * 21, y: local.y + gdy * 21 };
        let impact = prev;
        for (let step = 1; step <= 75; step++) {
          const st = step * 0.025;
          const next = {
            x: local.x + gdx * 21 + gdx * speed * st,
            y: local.y + gdy * 21 + gdy * speed * st + 0.5 * grav * st * st,
          };
          const hit = intersectSolid(mapRef.current, prev, next);
          if (hit) {
            impact = hit;
            break;
          }
          impact = next;
          prev = next;
        }
        explosionsRef.current.push({ x: impact.x, y: impact.y, start: timeRef.current });
        local.hammerPulse = 1;
      }
    };

    const handlePointerUp = (e: React.PointerEvent<HTMLCanvasElement>) => {
      if (e.button === 2) {
        keysRef.current.hook = false;
      }
    };

    return (
      <canvas
        ref={canvasRef}
        onPointerMove={handlePointerMove}
        onPointerDown={handlePointerDown}
        onPointerUp={handlePointerUp}
        onContextMenu={(e) => e.preventDefault()}
        className="block h-full w-full cursor-crosshair select-none touch-none"
      />
    );
  }
);

SandboxCanvas.displayName = 'SandboxCanvas';
