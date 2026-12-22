export const TILE_SIZE = 32;
export const MAP_COLS = 44;
export const MAP_ROWS = 26;
export const WORLD_WIDTH = MAP_COLS * TILE_SIZE;
export const WORLD_HEIGHT = MAP_ROWS * TILE_SIZE;

export const enum TileType {
  EMPTY = 0,
  SOLID = 1,
  FREEZE = 2,
  DEEP_FREEZE = 3,
  TELEPORT_IN = 4,
  TELEPORT_OUT = 5,
}

export interface EdgeSegment {
  x0: number;
  y0: number;
  x1: number;
  y1: number;
}

export interface SandboxMap {
  cols: number;
  rows: number;
  tiles: Uint8Array;
  freezeEdges: EdgeSegment[];
  deepFreezeEdges: EdgeSegment[];
  teleportEdges: EdgeSegment[];
  teleInCenter: { x: number; y: number };
  teleOutCenter: { x: number; y: number };
}

function setRect(
  tiles: Uint8Array,
  x: number,
  y: number,
  w: number,
  h: number,
  type: TileType
): void {
  for (let row = y; row < y + h; row++) {
    for (let col = x; col < x + w; col++) {
      if (col >= 0 && col < MAP_COLS && row >= 0 && row < MAP_ROWS) {
        tiles[row * MAP_COLS + col] = type;
      }
    }
  }
}

/**
 * Port of S1ndrom's contiguous outer-edge boundary stripe algorithm
 * from overlay/apply-map-tile-highlights.ps1.
 * Only exposed outer edges are emitted (with 1.6px corner overlap).
 */
function buildOuterEdges(
  tiles: Uint8Array,
  predicate: (t: TileType) => boolean
): EdgeSegment[] {
  const edges: EdgeSegment[] = [];
  const overlap = 1.6;

  const matches = (c: number, r: number): boolean => {
    if (c < 0 || r < 0 || c >= MAP_COLS || r >= MAP_ROWS) return false;
    return predicate(tiles[r * MAP_COLS + c] as TileType);
  };

  for (let r = 0; r < MAP_ROWS; r++) {
    for (let c = 0; c < MAP_COLS; c++) {
      if (!matches(c, r)) continue;
      const x0 = c * TILE_SIZE;
      const y0 = r * TILE_SIZE;
      const x1 = (c + 1) * TILE_SIZE;
      const y1 = (r + 1) * TILE_SIZE;

      if (!matches(c, r - 1)) {
        edges.push({ x0: x0 - overlap, y0, x1: x1 + overlap, y1: y0 });
      }
      if (!matches(c + 1, r)) {
        edges.push({ x0: x1, y0: y0 - overlap, x1, y1: y1 + overlap });
      }
      if (!matches(c, r + 1)) {
        edges.push({ x0: x1 + overlap, y0: y1, x1: x0 - overlap, y1 });
      }
      if (!matches(c - 1, r)) {
        edges.push({ x0, y0: y1 + overlap, x1: x0, y1: y0 - overlap });
      }
    }
  }

  return edges;
}

export function createSandboxMap(): SandboxMap {
  const tiles = new Uint8Array(MAP_COLS * MAP_ROWS);

  // Outer perimeter solid walls
  setRect(tiles, 0, 0, MAP_COLS, 1, TileType.SOLID);
  setRect(tiles, 0, MAP_ROWS - 1, MAP_COLS, 1, TileType.SOLID);
  setRect(tiles, 0, 0, 1, MAP_ROWS, TileType.SOLID);
  setRect(tiles, MAP_COLS - 1, 0, 1, MAP_ROWS, TileType.SOLID);

  // Main training floor & platforms
  setRect(tiles, 1, 20, 14, 5, TileType.SOLID);
  setRect(tiles, 29, 20, 14, 5, TileType.SOLID);

  // Floating hookable platforms
  setRect(tiles, 10, 11, 6, 2, TileType.SOLID);
  setRect(tiles, 27, 10, 7, 2, TileType.SOLID);
  setRect(tiles, 19, 6, 6, 2, TileType.SOLID);

  // Hook ceiling block for vine/lightning hook showcase
  setRect(tiles, 13, 1, 18, 2, TileType.SOLID);

  // Contiguous Freeze L-shape pit in the middle-bottom
  setRect(tiles, 15, 22, 14, 3, TileType.FREEZE);
  setRect(tiles, 15, 20, 3, 2, TileType.FREEZE);
  setRect(tiles, 26, 20, 3, 2, TileType.FREEZE);

  // Elevated Freeze wall for Auto Aled crossing demo
  setRect(tiles, 19, 13, 2, 5, TileType.FREEZE);
  setRect(tiles, 21, 15, 2, 2, TileType.FREEZE);

  // Small surface Freeze strip on left platform (easy to test Avoid Freeze!)
  setRect(tiles, 3, 19, 3, 1, TileType.FREEZE);

  // Contiguous Deep Freeze cluster
  setRect(tiles, 35, 16, 5, 4, TileType.DEEP_FREEZE);
  setRect(tiles, 37, 14, 3, 2, TileType.DEEP_FREEZE);
  // Solid ledge beneath deep freeze for framing
  setRect(tiles, 34, 20, 7, 1, TileType.SOLID);

  // Teleport In & Out zones
  setRect(tiles, 3, 12, 2, 3, TileType.TELEPORT_IN);
  setRect(tiles, 30, 6, 2, 3, TileType.TELEPORT_OUT);

  return {
    cols: MAP_COLS,
    rows: MAP_ROWS,
    tiles,
    freezeEdges: buildOuterEdges(tiles, (t) => t === TileType.FREEZE),
    deepFreezeEdges: buildOuterEdges(tiles, (t) => t === TileType.DEEP_FREEZE),
    teleportEdges: buildOuterEdges(
      tiles,
      (t) => t === TileType.TELEPORT_IN || t === TileType.TELEPORT_OUT
    ),
    teleInCenter: { x: 4 * TILE_SIZE, y: 13.5 * TILE_SIZE },
    teleOutCenter: { x: 31 * TILE_SIZE, y: 7.5 * TILE_SIZE },
  };
}

export function getTileAt(map: SandboxMap, worldX: number, worldY: number): TileType {
  const c = Math.floor(worldX / TILE_SIZE);
  const r = Math.floor(worldY / TILE_SIZE);
  if (c < 0 || r < 0 || c >= map.cols || r >= map.rows) return TileType.SOLID;
  return map.tiles[r * map.cols + c] as TileType;
}

export function isFreezeTile(tile: TileType): boolean {
  return tile === TileType.FREEZE || tile === TileType.DEEP_FREEZE;
}
