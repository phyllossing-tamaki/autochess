// @ts-check
// A top-down cliffside courtyard, composed from pixelcore primitives (no sprite sheets, no textures).
// Ground, paving, wall, arch, trees, crates, banners and braziers are painted as SHAPE x FORM x MATERIAL
// surfaces; the key light, three torch point lights, contact occlusion and a baked cast are computed.
import {
  createApp, setFrame, withUrlEnv, mergeEnv, bakeScene, layerStack, Z, OCC_CAST, zToByte,
  buildPalette, registerPalette, hexToLinear, keyLight, hash1, valueNoise,
  shapeRect, shapeEllipse, shapePoly, shapeBlob, shapeLobes, shapeProfile, shapeCurve,
  shapeOp, shapeEdge, shapeInset, shapeFill, shapeFn, shapeHas,
  formFlat, formPlane, formRound, formRelief, formBevel, formRidged,
  patternOf, patternSum, paintSurface, bakeOcclusion, bakeCast,
} from './engine/pixelcore.js';
import { STONE, GRASS, WOOD, SAND, RED, TEAL, METAL, FLAME, SKY, SPEC, TORCH } from './palette-spec.mjs';

const W = 960, H = 540;
const S = setFrame(W, H), px = S.px;
const FLOOR = 0.556, PAVE = 0.508, PATH = 0.495;
const ZWALL = 0.472, ZTOP = 0.469, ZGATE = 0.467, ZRING = 0.464;
const ZBANNER = 0.457, ZCOL = 0.462;
const ZTREE = 0.452, ZTRUNK = 0.462, ZPROP = 0.468, ZTORCH = 0.454;
const ZTUFT = 0.502;

registerPalette('courtyard', buildPalette(SPEC));

// ---- depth + haze ------------------------------------------------------------------------------
const STACK = layerStack({
  planes: [{ name: 'bg', z: 0.9, parallax: 0.25 }],
  near: 1,
  haze: { color: 0x46525c, near: 0.22 },
});

// ---- light -------------------------------------------------------------------------------------
const KEY = keyLight({ azimuth: 122, elevation: 46, color: [1.0, 0.90, 0.76], intensity: 1.68,
  caster: S.len(130), throw: 1.2 });
const ENV = withUrlEnv(STACK.apply(mergeEnv({
  palette: 'courtyard',
  ambient: { near: [0.16, 0.145, 0.14], far: [0.20, 0.21, 0.24] },
  gi: { sky: [0.11, 0.13, 0.17], skyBelow: 0.2, emissiveGain: 2.2 },
  rim: { plane: true, width: 2, color: [1.0, 0.90, 0.72], gain: 1.0 },
  bloom: { threshold: 1.05, intensity: 1.15, radius: S.len(7), halo: 0, quant: 0.05,
    glow: { gain: 1.0, radius: S.len(5), window: S.len(7) } },
  lights: { wobble: 0.12, dither: 0.02 },
  grade: { dither: 0.04, ditherFar: 0 },
  occlusion: { fill: 1.0, key: 0.8 },
  toe: [0.02, 0.02, 0.03, 5], emissiveGain: 0.5, litClamp: 0.8,
}, KEY)));
ENV.sun.shadowLength = S.len(150);
ENV.sun.cast = { ...ENV.sun.cast, enabled: true, dist: S.len(170), floor: 0.28 };

const TORCH_COLOR = hexToLinear(0xffa055);
/** @type {{x:number,y:number,base:number}[]} three braziers: two flank the arch, one guards the near gate */
const BRAZIERS = [
  { x: 318, base: 208 },
  { x: 642, base: 208 },
  { x: 480, base: 500 },
];
const LIGHTS = BRAZIERS.map((b, i) => ({
  name: `torch${i + 1}`, x: b.x, y: b.base - 62, radius: S.px(120), color: TORCH_COLOR,
  intensity: 0.5, kind: 'point', important: true,
}));

// ---- materials ---------------------------------------------------------------------------------
/** @param {number[]} ramp @param {number} body @param {string} kind @param {number|number[]} cell @param {number} seed
 *  @param {Record<string, any>} [more] @returns {any} */
const mat = (ramp, body, kind, cell, seed, more) => ({
  ramp, body, seed,
  pattern: kind === 'none' ? null : patternOf(kind, { cell, seed }),
  wear: 0.3, occ: OCC_CAST, ...more,
});
const floorMat = (seed) => ({
  ramp: STONE, body: 3, seed, vary: 0.3,
  pattern: patternSum(
    patternOf('courses', { cell: [px(30), px(22)], jitter: 0.58, tall: 0.34, relief: 2, seed }),
    patternOf('grain', { cell: [px(17), px(11)], align: 'rows', seed: seed + 5 }),
    patternOf('marks', { cell: [px(56), px(46)], amount: 0.05, seed: seed + 2 })),
  wear: 0.24, occ: 255,
});

// ---- small painters ----------------------------------------------------------------------------
/** @param {any} pb @param {number} x @param {number} y @param {number} w @param {number} h @param {number} depth
 *  @param {number} seed @param {number} body */
function crate(pb, x, y, w, h, depth, seed, body = 2) {
  const ex = depth, ey = Math.round(depth * 0.62);
  const wood = (step, sd) => mat(WOOD, step, 'boards', [px(30), px(5)], sd, { wear: 0.4, occ: OCC_CAST });
  const top = shapePoly([x, y, x + w, y, x + w + ex, y - ey, x + ex, y - ey]);
  const side = shapePoly([x + w, y, x + w + ex, y - ey, x + w + ex, y + h - ey, x + w, y + h]);
  paintSurface(pb, shapeRect(x, y, w, h), formBevel(shapeRect(x, y, w, h), { width: 3, profile: 'bevel' }), wood(body, seed), { z: ZPROP });
  paintSurface(pb, top, formPlane({ origin: [x, y], axes: [1, 0, ex / Math.max(1, depth), -ey / Math.max(1, depth)], normal: [0, -0.9] }), wood(body + 1, seed + 3), { z: ZPROP - 0.002 });
  paintSurface(pb, side, formPlane({ origin: [x + w, y], axes: [ex / 12, -ey / 12, 0, 1], normal: [0.8, 0] }), wood(body - 1, seed + 5), { z: ZPROP - 0.002 });
  // iron straps, 2 px, nearer than the boards
  pb.brush({ z: ZPROP - 0.008, occ: OCC_CAST });
  pb.hline(x + 3, x + w - 4, y + 5, METAL[1]); pb.hline(x + 3, x + w - 4, y + h - 7, METAL[1]);
  pb.brush({ z: ZPROP - 0.008, occ: OCC_CAST });
  pb.vline(x + 4, y + 2, y + h - 2, METAL[1]);
  pb.put(x + w + 1, y - 2, SKY);
}

/** @param {any} pb @param {number} cx @param {number} cy @param {number} rx @param {number} ry @param {number} seed @param {number} body */
function tree(pb, cx, cy, rx, ry, seed, body) {
  // trunk and roots first, the crown overlaps them (only when the foot is in the frame)
  const baseY = cy + ry * 0.58;
  if (cx > 34 && cx < W - 34) {
    const trunk = shapeProfile(cx, baseY - px(26), px(30), (t) => px(2) + px(3) * t, { lean: (t) => px(2) * (1 - t) });
    paintSurface(pb, trunk, formRound({ of: 'cylinder', box: [trunk.x, trunk.y, trunk.w, trunk.h], tilt: [0.7, -0.5] }),
      mat(WOOD, 1, 'boards', [px(8), px(4)], seed, { wear: 0.3, occ: OCC_CAST }), { z: ZTRUNK });
    for (let i = 0; i < 4; i++) {
      const a = -0.6 + i * 0.42, rx2 = Math.cos(a) * px(13), ry2 = Math.sin(a) * px(5) + px(3);
      const root = shapeCurve([[cx, baseY - px(2)], [cx + rx2 * 0.5, baseY + ry2 * 0.5], [cx + rx2, baseY + ry2]], { width: 3 });
      paintSurface(pb, root, formFlat(), mat(WOOD, 1, 'none', 8, seed + i, { wear: 0, occ: OCC_CAST }), { z: ZTRUNK });
    }
  }
  // crown: two blobs, broken at three scales
  let crown = shapeOp(
    shapeBlob(cx, cy, rx, ry, { amp: 0.19, lobes: 9, seed }),
    shapeBlob(cx + rx * 0.34, cy + ry * 0.2, rx * 0.66, ry * 0.58, { amp: 0.22, lobes: 7, seed: seed + 3 }), 'or');
  crown = shapeEdge(crown, { kind: 'scallop', amp: px(7), cell: px(13), seed: seed + 7 });
  const leaf = (sd, b) => ({
    ramp: GRASS, body: b, seed: sd, vary: 0.14,
    pattern: patternSum(patternOf('clumps', { cell: [px(24), px(19)], gap: 0.1, seed: sd }),
      patternOf('marks', { cell: [px(50), px(40)], amount: 0.03, seed: sd + 4 })),
    wear: 0.18, occ: OCC_CAST,
  });
  paintSurface(pb, crown, formRelief({ shape: crown, round: px(30), bumps: [[0.018, 9], [0.05, 4]], seed }),
    leaf(seed + 11, body), { z: ZTREE });
  // a sun-side clump: a second, smaller leaf mass, not a painted highlight
  const top = shapeBlob(cx - rx * 0.22, cy - ry * 0.28, rx * 0.52, ry * 0.42, { amp: 0.26, lobes: 6, seed: seed + 21 });
  paintSurface(pb, shapeEdge(top, { kind: 'scallop', amp: px(5), cell: px(10), seed: seed + 23 }),
    formRelief({ shape: top, round: px(18), bumps: [[0.03, 6], [0.07, 3]], seed }), leaf(seed + 25, body + 1), { z: ZTREE - 0.006 });
  // two or three leaf clumps break the crown's outline and catch the upper-left key
  for (let i = 0; i < 3; i++) {
    const a = Math.PI * (1.05 + i * 0.34), rr = 0.42 + 0.12 * hash1(i + seed, 3);
    const lx = cx + Math.cos(a) * rx * rr, ly = cy + Math.sin(a) * ry * rr;
    const lump = shapeBlob(lx, ly, rx * 0.3, ry * 0.26, { amp: 0.3, lobes: 6, seed: seed + 31 + i });
    paintSurface(pb, shapeEdge(lump, { kind: 'scallop', amp: px(4), cell: px(8), seed }), formRound({ of: 'dome', box: [lump.x, lump.y, lump.w, lump.h], tilt: [0.9, -0.5] }),
      leaf(seed + 37 + i, body + 1), { z: ZTREE - 0.008 - i * 0.001 });
  }
}

/** @param {any} pb @param {number} x @param {number} base @param {number} seed */
function brazier(pb, x, base, seed) {
  // stone plinth
  const plinth = shapeEdge(shapeEllipse(x, base + 2, px(19), px(8)), { kind: 'wobble', amp: 2, cell: 9, seed });
  paintSurface(pb, plinth, formBevel(plinth, { width: 3, profile: 'chamfer' }),
    mat(STONE, 3, 'courses', [px(18), px(6)], seed, { wear: 0.4, occ: OCC_CAST }), { z: ZTORCH });
  // three iron legs
  pb.brush({ z: ZTORCH - 0.002, occ: OCC_CAST });
  for (const dx of [-9, 0, 9]) pb.line(x + dx, base - 2, x + dx * 1.5, base - 25, METAL[1], 2);
  // bowl: a flaring cone, its rim, coals
  const bowl = shapeProfile(x, base - 47, px(21), (t) => px(16) - px(7) * t);
  paintSurface(pb, bowl, formRound({ of: 'cone', box: [bowl.x, bowl.y, bowl.w, bowl.h], tilt: [0.7, -0.5] }),
    mat(METAL, 1, 'none', 8, seed, { wear: 0.2, occ: OCC_CAST }), { z: ZTORCH - 0.004 });
  const rim = shapeEllipse(x, base - 47, px(18), px(6));
  paintSurface(pb, rim, formBevel(rim, { width: 2, profile: 'round' }),
    mat(METAL, 1, 'none', 8, seed, { wear: 0.15, occ: OCC_CAST }), { z: ZTORCH - 0.012 });
  pb.brush({ z: ZTORCH - 0.014, occ: 0 });
  pb.put(x - px(11), base - 48, SKY); pb.put(x - px(10), base - 49, SKY); pb.put(x + px(12), base - 47, SKY);
  const coals = shapeEllipse(x, base - 46, px(13), px(4));
  paintSurface(pb, coals, formFlat(),
    { ramp: FLAME, body: 1, emis: 55, occ: OCC_CAST, seed, pattern: patternOf('clumps', { cell: [px(6), px(4)], gap: 0.2, seed }) }, { z: ZTORCH - 0.016 });
  // flame: a tapered body, narrow at the tip; the core alone carries the emission, bloom does the glow
  const outer = shapeEdge(shapeProfile(x, base - 80, px(34), (t) => px(3) + px(8) * t, { lean: (t) => px(2) * Math.sin(t * 3) }),
    { kind: 'wobble', amp: 2, cell: 5, seed: seed + 10 });
  paintSurface(pb, outer, formRound({ of: 'cone', box: [outer.x, outer.y, outer.w, outer.h], tilt: [0.6, -0.6] }),
    { ramp: FLAME, body: 1, emis: 30, occ: 0, seed }, { z: ZTORCH - 0.02 });
  const mid = shapeProfile(x, base - 77, px(27), (t) => px(2) + px(5) * t, { lean: (t) => px(1.2) * Math.sin(t * 3) });
  paintSurface(pb, mid, formRound({ of: 'cone', box: [mid.x, mid.y, mid.w, mid.h], tilt: [0.6, -0.6] }),
    { ramp: FLAME, body: 2, emis: 66, occ: 0, seed }, { z: ZTORCH - 0.024 });
  const core = shapeProfile(x, base - 72, px(17), (t) => px(1) + px(2.6) * t, { lean: (t) => px(1.2) * Math.sin(t * 3) });
  paintSurface(pb, core, formRound({ of: 'cone', box: [core.x, core.y, core.w, core.h], tilt: [0.6, -0.6] }),
    { ramp: FLAME, body: 3, emis: 104, occ: 0, seed }, { z: ZTORCH - 0.026 });
}

/** @param {any} pb @param {number} x0 @param {number} y0 @param {number} w @param {number} h @param {number[]} ramp @param {number} body @param {number} seed */
function banner(pb, x0, y0, w, h, ramp, body, seed) {
  // rod
  pb.brush({ z: ZBANNER - 0.006, occ: OCC_CAST });
  pb.hline(x0 - 3, x0 + w + 3, y0, WOOD[2]); pb.put(x0 - 4, y0, METAL[1]); pb.put(x0 + w + 4, y0, METAL[1]);
  // cloth: swallowtail bottom, a fold every few px
  const cloth = shapeOp(shapeRect(x0, y0 + 2, w, h),
    shapePoly([x0, y0 + 2 + h, x0 + w / 2, y0 + h - px(14), x0 + w, y0 + 2 + h]), 'sub');
  const ragged = shapeEdge(cloth, { kind: 'scallop', amp: 3, cell: 8, seed });
  paintSurface(pb, ragged, formRidged(formFlat({ origin: [x0, y0] }), { along: 'v', period: px(7), profile: 'round', depth: 3 }),
    { ramp, body, seed, pattern: patternOf('streaks', { along: 'v', cell: [px(9), px(20)], amount: 0.1, seed: seed + 2 }),
      wear: 0.16, occ: OCC_CAST }, { z: ZBANNER });
  // a dark stitched border, a hem, and an emblem
  const inner = shapeInset(ragged, 1);
  pb.brush({ z: ZBANNER - 0.004, occ: OCC_CAST });
  for (let y = ragged.y; y < ragged.y + ragged.h; y++) for (let x = ragged.x; x < ragged.x + ragged.w; x++) {
    if (shapeHas(ragged, x, y) && !shapeHas(inner, x, y)) pb.put(x, y, ramp[0]);
  }
  pb.hline(x0 + 2, x0 + w - 3, y0 + 4, ramp[3]);
  pb.hline(x0 + 2, x0 + w - 3, y0 + 5, ramp[1]);
  const ecx = x0 + w / 2, ecy = y0 + h * 0.42, er = px(7);
  pb.poly([[ecx, ecy - er], [ecx + er, ecy], [ecx, ecy + er], [ecx - er, ecy]], SAND[2]);
  pb.poly([[ecx, ecy - er + 3], [ecx + er - 3, ecy], [ecx, ecy + er - 3], [ecx - er + 3, ecy]], ramp[0]);
}

/** @param {any} pb @param {number} x @param {number} y @param {number} n @param {number} seed */
function tuft(pb, x, y, n, seed) {
  pb.brush({ z: ZTUFT, occ: 0 });
  for (let i = 0; i < n; i++) {
    const h = 3 + Math.round(hash1(i + seed, 3) * 6);
    const dx = Math.round((hash1(i + seed, 7) - 0.5) * 7);
    const c = hash1(i + seed, 9) < 0.5 ? GRASS[4] : GRASS[5];
    pb.line(x + dx, y, x + dx + Math.round((hash1(i + seed, 11) - 0.5) * 5), y - h, c, 1);
    pb.put(x + dx, y - 1, GRASS[2]);
  }
}

/** @param {any} pb @param {number} cx @param {number} cy @param {number} r @param {number} n @param {number[]} flower @param {number} seed */
function flowerPatch(pb, cx, cy, r, n, flower, seed, z = ZTUFT) {
  pb.brush({ z, occ: 0 });
  for (let i = 0; i < n; i++) {
    const a = hash1(i + seed, 1) * Math.PI * 2, rr = Math.sqrt(hash1(i + seed, 2)) * r;
    const x = Math.round(cx + Math.cos(a) * rr), y = Math.round(cy + Math.sin(a) * rr * 0.6);
    pb.put(x, y + 1, GRASS[3]);
    pb.put(x - 1, y, flower[1]);
    pb.put(x + 1, y, flower[1]);
    pb.put(x, y, flower[2]);
    pb.put(x, y - 1, flower[3]);
    if (hash1(i + seed, 4) < 0.45) pb.put(x, y - 2, flower[3]);
  }
}

/** @param {any} pb @param {number} cx @param {number} cy @param {number} r @param {number} seed @param {number} body */
function rock(pb, cx, cy, r, seed, body) {
  let s = shapeBlob(cx, cy, r, r * 0.72, { amp: 0.26, lobes: 6, seed });
  s = shapeEdge(s, { kind: 'chip', amp: 3, cell: 7, share: 0.45, seed: seed + 2 });
  paintSurface(pb, s, formRelief({ shape: s, round: px(9), bumps: [[0.09, 3], [0.2, 1.2]], seed }),
    mat(STONE, body, 'grain', [px(16), px(10)], seed, { wear: 0.3, occ: OCC_CAST }), { z: 0.490 });
}

// ---- scene bake --------------------------------------------------------------------------------
/** @param {number} seed */
function bake(seed) {
  const baked = bakeScene({
    seed, view: [W, H], layers: STACK.layers,
    stages: [
      {
        // the woods beyond the wall: a dark crown band on its own plane (rigid, hazed)
        name: 'bg', paint(ctx) {
          const B = ctx.layers.bg;
          const tone = (i) => STACK.tone('bg', GRASS[i], 0.62);
          const bgRamp = [tone(1), tone(2), tone(3), tone(4)];
          // the far wood: one calm band with a softly broken lower edge, then three big crowns.
          const band = shapeFn(0, 0, B.w, B.h, (x, y) => {
            const bottom = B.h * (0.15 + 0.055 * valueNoise(x * 0.006, 0.5, seed));
            return y < bottom ? 1 : 0;
          });
          paintSurface(B, shapeEdge(band, { kind: 'scallop', amp: px(9), cell: px(20), seed }), formRelief({ shape: band, round: px(26), bumps: [[0.015, 7], [0.04, 3]], seed }),
            { ramp: bgRamp, body: 2, pattern: patternOf('clumps', { cell: [px(46), px(36)], gap: 0.12, seed }), wear: 0.08, vary: 0.08, occ: 0, seed }, { z: 0.9 });
          for (const [cx, cyy, rx, ry, body, sd] of [[0.14, 0.10, 0.22, 0.15, 1, 2], [0.44, 0.08, 0.2, 0.14, 1, 5], [0.74, 0.11, 0.23, 0.16, 1, 8], [0.95, 0.06, 0.18, 0.12, 2, 12]]) {
            const c = shapeBlob(B.w * cx, B.h * cyy, B.w * rx, B.h * ry, { amp: 0.22, lobes: 8, seed: seed + sd });
            paintSurface(B, shapeEdge(c, { kind: 'scallop', amp: px(6), cell: px(12), seed }), formRelief({ shape: c, round: px(24), bumps: [[0.025, 7], [0.06, 3]], seed }),
              { ramp: bgRamp, body, pattern: patternOf('clumps', { cell: [px(30), px(24)], gap: 0.1, seed }), wear: 0.1, vary: 0.1, occ: 0, seed }, { z: 0.896 });
          }
        },
      },
      {
        name: 'surface', paint(ctx) {
          const P = ctx.layers.surface;

          // 1. grass ground (a backdrop plane behind everything that stands on it)
          const groundShape = shapeEdge(shapeRect(-10, -10, W + 20, H + 20), { kind: 'wobble', amp: 1, cell: 20, seed });
          paintSurface(P, groundShape, formRelief({ shape: groundShape, round: px(28), bumps: [[0.022, 11], [0.055, 4]], seed: seed + 1 }), {
            ramp: GRASS, body: 5, seed: seed + 1, vary: 0.08,
            pattern: patternSum(patternOf('grain', { cell: [px(34), px(22)], align: 'rows', seed: seed + 2 }),
              patternOf('marks', { cell: [px(66), px(52)], amount: 0.05, seed: seed + 3 })),
            wear: 0.12, occ: 255,
          }, { z: FLOOR });
          // grass crown light: a few broad calm patches of the lighter step (material, not painted sunlight)
          for (let i = 0; i < 5; i++) {
            const cx = W * (0.05 + 0.2 * i) + (hash1(i, seed) - 0.5) * px(40), cy = H * (0.3 + 0.45 * hash1(i + 9, seed));
            const patch = shapeBlob(cx, cy, px(76), px(44), { amp: 0.25, lobes: 7, seed: seed + i });
            paintSurface(P, patch, formRelief({ shape: patch, round: px(26), bumps: [[0.018, 6]], seed }), {
              ramp: GRASS, body: 4, pattern: patternOf('clumps', { cell: [px(24), px(20)], gap: 0.12, seed: seed + i + 4 }), wear: 0.12, vary: 0.08, occ: 255,
            }, { z: FLOOR - 0.001 });
          }

          // 2. dirt ways outside the paving
          const side = shapeEdge(shapeRect(-10, 300, 190, 58), { kind: 'wobble', amp: 7, cell: 22, seed: seed + 6 });
          const side2 = shapeEdge(shapeRect(780, 286, 190, 54), { kind: 'wobble', amp: 7, cell: 22, seed: seed + 7 });
          for (const s of [side, side2]) paintSurface(P, s, formRelief({ shape: s, round: px(22), bumps: [[0.025, 5], [0.07, 2]], seed }),
            { ramp: SAND, body: 2, vary: 0.2, pattern: patternSum(patternOf('grain', { cell: [px(24), px(15)], align: 'rows', seed: seed + 8 }), patternOf('marks', { cell: [px(30), px(26)], amount: 0.08, seed })), wear: 0.24, occ: 255 }, { z: PATH + 0.002 });

          // 3. the paved court: an irregular slab with a dressed border
          let court = shapeRect(142, 152, 676, 360);
          court = shapeOp(court, shapeEllipse(142, 152, px(80), px(52)), 'sub');
          court = shapeOp(court, shapeEllipse(818, 152, px(80), px(52)), 'sub');
          court = shapeEdge(court, { kind: 'chip', amp: 9, cell: 25, share: 0.42, seed: seed + 9 });
          court = shapeEdge(court, { kind: 'wobble', amp: 3, cell: 13, seed: seed + 10 });
          paintSurface(P, court, formPlane({ origin: [480, 340], pitch: 25, yaw: 9 }),
            floorMat(seed + 12), { z: PAVE });
          const border = shapeOp(court, shapeInset(court, px(14)), 'sub');
          paintSurface(P, border, formRelief({ shape: border, round: px(12), bumps: [[0.05, 3]], seed }),
            { ramp: STONE, body: 3, seed: seed + 13, vary: 0.2, pattern: patternOf('courses', { cell: [px(34), px(20)], jitter: 0.52, relief: 1, seed: seed + 14 }), wear: 0.4, occ: 255 }, { z: PAVE - 0.002 });

          // 4. the worn way through the court, from the arch to the near gate
          const way = shapeFn(0, 0, W, H, (x, y) => {
            if (y < 152) return 0;
            const t = (y - 152) / (H - 152);
            const cx = 480 - t * 6 + Math.sin(t * 3.1) * 14;
            const half = 22 + t * 70 + (hash1((y / 9) | 0, seed + 15) - 0.5) * 10;
            const wob = (hash1((x / 11) | 0, (y / 13) | 0) - 0.5) * 10;
            return Math.abs(x - cx) < half + wob ? 1 : 0;
          });
          const wayB = shapeEdge(shapeOp(way, shapeRect(400, 470, 160, 70), 'or'), { kind: 'wobble', amp: 5, cell: 17, seed: seed + 16 });
          paintSurface(P, wayB, formRelief({ shape: wayB, round: px(24), bumps: [[0.02, 6], [0.055, 2]], seed }),
            { ramp: SAND, body: 2, seed: seed + 17, vary: 0.22, pattern: patternSum(patternOf('grain', { cell: [px(22), px(14)], align: 'rows', seed }), patternOf('marks', { cell: [px(34), px(26)], amount: 0.08, seed })), wear: 0.26, occ: 255 }, { z: PATH });

          // stepping stones left in the worn way: the old paving showing through the dirt
          for (let i = 0; i < 9; i++) {
            const y = 196 + i * 36 + (hash1(i + 401, seed) - 0.5) * 11;
            const t = (y - 152) / 388;
            const cx = 480 - t * 6 + Math.sin(t * 3.1) * 14 + (hash1(i + 403, seed) - 0.5) * 34;
            const w = px(13) + hash1(i + 405, seed) * px(12), h = px(8) + hash1(i + 407, seed) * px(6);
            let stone = shapeBlob(cx, y, w, h, { amp: 0.28, lobes: 5, seed: seed + 409 + i });
            stone = shapeEdge(stone, { kind: 'chip', amp: 2, cell: 6, share: 0.4, seed: seed + i });
            paintSurface(P, stone, formPlane({ origin: [480, 340], pitch: 25, yaw: 9 }), {
              ramp: STONE, body: 3, seed: seed + i, vary: 0.2,
              pattern: patternOf('courses', { cell: [px(30), px(22)], jitter: 0.52, relief: 1, seed: seed + 12 }), wear: 0.35, occ: 255,
            }, { z: PATH - 0.004 });
          }

          // 5. cracks and moss on the paving
          for (let i = 0; i < 7; i++) {
            const x0 = 180 + hash1(i + 31, seed) * 560, y0 = 190 + hash1(i + 33, seed) * 300;
            const pts = [];
            for (let k = 0; k < 7; k++) pts.push(x0 + k * px(6) + (hash1(k + i, seed) - 0.5) * 6, y0 + k * (hash1(k + i + 4, seed) - 0.35) * px(9));
            const crack = shapeCurve(pts, { width: 1, tension: 0 });
            paintSurface(P, crack, formFlat(), { ramp: STONE, body: 0, wear: 0, occ: 255, seed }, { z: PAVE - 0.004 });
          }
          for (let i = 0; i < 5; i++) {
            const cx = 170 + hash1(i + 51, seed) * 600, cy = 175 + hash1(i + 53, seed) * 310;
            if (hash1(i + 55, seed) < 0.5) continue;
            const moss = shapeBlob(cx, cy, px(24), px(13), { amp: 0.3, lobes: 7, seed: seed + i });
            paintSurface(P, shapeEdge(moss, { kind: 'scallop', amp: 3, cell: 7, seed }), formRelief({ shape: moss, round: px(10), bumps: [[0.06, 2]], seed }),
              { ramp: GRASS, body: 2, pattern: patternOf('clumps', { cell: [px(8), px(7)], gap: 0.12, seed }), wear: 0.2, occ: 255 }, { z: PAVE - 0.003 });
          }

          // four broken slabs: a dark gap with moss and grass pushing through, so the grid is not a pattern
          for (const [hx, hy, hr, sd] of [[242, 246, 22, 1], [726, 258, 19, 2], [298, 420, 17, 3], [662, 416, 20, 4]]) {
            const hole = shapeEdge(shapeBlob(hx, hy, px(hr), px(hr * 0.62), { amp: 0.3, lobes: 6, seed: seed + sd + 701 }), { kind: 'chip', amp: 3, cell: 7, share: 0.4, seed });
            paintSurface(P, hole, formFlat(), { ramp: STONE, body: 1, wear: 0.3, occ: 255, seed }, { z: PAVE - 0.001 });
            const filled = shapeInset(hole, 2);
            paintSurface(P, filled, formFlat(), {
              ramp: SAND, body: 1, seed: seed + sd + 702, pattern: patternOf('grain', { cell: [px(8), px(6)], seed }), wear: 0.3, occ: 255,
            }, { z: PAVE - 0.0025 });
            for (let k = 0; k < 3; k++) tuft(P, hx + (hash1(k + sd, seed) - 0.5) * hr * 1.4, hy + (hash1(k + sd + 3, seed) - 0.4) * hr * 0.7, 2 + Math.round(hash1(k + sd + 6, seed) * 2), seed + sd + 710 + k);
          }

          // a worn compass medallion in the paving: a sunk ring and four arms, so the field has a centre
          const ringO = shapeEllipse(480, 348, px(84), px(84)), ringI = shapeEllipse(480, 348, px(76), px(76));
          let ringS = shapeOp(ringO, ringI, 'sub');
          ringS = shapeEdge(ringS, { kind: 'chip', amp: 3, cell: 14, share: 0.55, seed: seed + 83 });
          for (let i = 0; i < 5; i++) {
            const a = i * 1.37 + 0.4, rr = px(80);
            ringS = shapeOp(ringS, shapeBlob(480 + Math.cos(a) * rr, 348 + Math.sin(a) * rr, px(8), px(6), { amp: 0.3, lobes: 4, seed: seed + i }), 'sub');
          }
          paintSurface(P, ringS, formBevel(ringS, { width: 1, profile: 'groove' }), {
            ramp: STONE, body: 2, seed: seed + 81, pattern: patternOf('courses', { cell: [px(26), px(15)], jitter: 0.4, relief: 1, seed: seed + 82 }), wear: 0.55, occ: 255,
          }, { z: PAVE - 0.004 });
          const hub = shapeOp(shapeEllipse(480, 348, px(16), px(16)), shapeEllipse(480, 348, px(11), px(11)), 'sub');
          paintSurface(P, hub, formBevel(hub, { width: 1, profile: 'groove' }), { ramp: STONE, body: 2, wear: 0.45, occ: 255, seed }, { z: PAVE - 0.005 });
          P.brush({ z: PAVE - 0.006, occ: 255 });
          for (let i = 0; i < 4; i++) {
            const a = i * Math.PI / 4;
            const x0 = Math.round(480 + Math.cos(a) * px(18)), y0 = Math.round(348 + Math.sin(a) * px(18));
            const x1 = Math.round(480 + Math.cos(a) * px(72)), y1 = Math.round(348 + Math.sin(a) * px(72));
            P.line(x0, y0, x1, y1, STONE[2], 1);
          }

          // 6. the ruined wall and its gatehouse
          const archInner = shapeOp(shapeRect(480 - px(46), 118, px(92), 54), shapeEllipse(480, 118, px(46), px(46)), 'or');
          let wall = shapeRect(198, 72, 564, 98);
          wall = shapeEdge(wall, { kind: 'chip', amp: 11, cell: 30, share: 0.5, seed: seed + 61 });
          wall = shapeOp(wall, shapeRect(198, 72, px(34), px(60)), 'sub');
          wall = shapeOp(wall, shapeRect(728, 72, px(34), px(58)), 'sub');
          wall = shapeOp(wall, archInner, 'sub');
          paintSurface(P, wall, formFlat({ origin: [198, 72] }), {
            ramp: STONE, body: 4, seed: seed + 62, vary: 0.3,
            pattern: patternSum(patternOf('courses', { cell: [px(30), px(13)], jitter: 0.5, tall: 0.28, seed: seed + 63 }),
              patternOf('grain', { cell: [px(15), px(9)], align: 'rows', seed: seed + 65 }),
              patternOf('marks', { cell: [px(40), px(34)], amount: 0.07, seed: seed + 64 })),
            wear: 0.38, occ: OCC_CAST,
          }, { z: ZWALL });
          // the gate block, a little taller and forward
          let gate = shapeRect(392, 54, 176, 116);
          gate = shapeEdge(gate, { kind: 'chip', amp: 8, cell: 22, share: 0.35, seed: seed + 65 });
          gate = shapeOp(gate, archInner, 'sub');
          paintSurface(P, gate, formFlat({ origin: [392, 54] }), {
            ramp: STONE, body: 4, seed: seed + 66, vary: 0.3,
            pattern: patternSum(patternOf('courses', { cell: [px(26), px(12)], jitter: 0.45, seed: seed + 67 }),
              patternOf('grain', { cell: [px(13), px(8)], align: 'rows', seed: seed + 69 }),
              patternOf('marks', { cell: [px(34), px(28)], amount: 0.07, seed: seed + 68 })),
            wear: 0.36, occ: OCC_CAST,
          }, { z: ZGATE });
          // top surfaces, seen from above: one light value each, pattern foreshortened
          const wtop = shapeEdge(shapeRect(198, 72, 564, px(11)), { kind: 'chip', amp: 2, cell: 17, share: 0.5, seed: seed + 69 });
          paintSurface(P, wtop, formPlane({ origin: [198, 72], pitch: 64 }),
            { ramp: STONE, body: 4, seed: seed + 69, vary: 0.2, pattern: patternOf('courses', { cell: [px(34), px(12)], jitter: 0.5, relief: 1, seed: seed + 69 }), wear: 0.3, occ: OCC_CAST }, { z: ZTOP });
          const gtop = shapeEdge(shapeRect(392, 54, 176, px(12)), { kind: 'chip', amp: 2, cell: 15, share: 0.45, seed: seed + 70 });
          paintSurface(P, gtop, formPlane({ origin: [392, 54], pitch: 62 }),
            { ramp: STONE, body: 4, seed: seed + 70, vary: 0.2, pattern: patternOf('courses', { cell: [px(26), px(11)], jitter: 0.4, relief: 1, seed: seed + 70 }), wear: 0.28, occ: OCC_CAST }, { z: ZTOP - 0.002 });
          // a dark corbel line under each top slab
          P.brush({ z: ZTOP - 0.02, occ: OCC_CAST });
          P.hline(198, 762, 72 + px(10) + 1, STONE[1]);
          P.hline(392, 568, 54 + px(11) + 1, STONE[1]);

          // 7. the arch: dark passage, then a ring of voussoirs with normals that turn round the curve
          paintSurface(P, archInner, formFlat({ origin: [434, 72] }), {
            ramp: STONE, body: 1, seed: seed + 71, pattern: patternOf('courses', { cell: [px(22), px(9)], seed: seed + 72 }), wear: 0.2, occ: 0,
          }, { z: ZGATE - 0.004 });
          // the passage floor, visible under the arch: a lit strip that carries the eye through the gate
          const passFloor = shapeOp(shapePoly([452, 172, 460, 150, 500, 150, 508, 172]), archInner, 'and');
          paintSurface(P, passFloor, formPlane({ origin: [460, 150], pitch: 58 }), {
            ramp: STONE, body: 2, seed: seed + 76, pattern: patternOf('courses', { cell: [px(22), px(9)], seed: seed + 77 }), wear: 0.3, occ: 0,
          }, { z: ZGATE - 0.006 });
          // three shallow treads, wider as they come forward, and the jambs
          P.brush({ z: ZGATE - 0.011, occ: 0 });
          for (const [yy, x0, x1] of [[156, 463, 497], [163, 459, 501], [170, 454, 506]]) P.hline(x0, x1, yy, yy === 156 ? STONE[2] : STONE[1]);
          P.rect(438, 132, 2, 40, STONE[1]); P.rect(520, 132, 2, 40, STONE[1]);
          const outerArch = shapeOp(shapeRect(480 - px(61), 118, px(122), 55), shapeEllipse(480, 118, px(61), px(61)), 'or');
          const ring = shapeOp(outerArch, archInner, 'sub');
          paintSurface(P, ring, formFlat({ origin: [480, 118] }), {
            ramp: STONE, body: 5, seed: seed + 73, pattern: patternOf('grain', { cell: [px(14), px(9)], align: 'rows', seed: seed + 74 }), wear: 0.3, occ: OCC_CAST,
          }, { z: ZRING });
          // radial normals + a little depth relief: the ring reads as a rounded moulding in the light view
          for (let y = ring.y; y < ring.y + ring.h; y++) for (let x = ring.x; x < ring.x + ring.w; x++) {
            if (!shapeHas(ring, x, y)) continue;
            const a = Math.atan2(y - 118, x - 480);
            P.setNormal(x, y, Math.cos(a) * 0.62, Math.sin(a) * 0.62);
            const rr = Math.hypot(x - 480, y - 118);
            const t = Math.min(1, Math.abs(rr - px(53)) / px(9));
            P.aux[(y * P.w + x) * 4] = zToByte(ZRING) - 2 + Math.round(t * 3);
          }
          // voussoir joints and the keystone
          P.brush({ z: ZRING - 0.012, occ: OCC_CAST });
          for (let i = 0; i <= 8; i++) {
            const a = Math.PI - (i / 8) * Math.PI;
            const r0 = px(47), r1 = px(60);
            P.line(Math.round(480 + Math.cos(a) * r0), Math.round(118 + Math.sin(a) * r0),
              Math.round(480 + Math.cos(a) * r1), Math.round(118 + Math.sin(a) * r1), STONE[2], 2);
          }
          const key = shapePoly([480 - px(8), 118 - px(60), 480 + px(8), 118 - px(60), 480 + px(10), 118 - px(46), 480 - px(10), 118 - px(46)]);
          paintSurface(P, key, formBevel(key, { width: 2, profile: 'chamfer' }),
            { ramp: STONE, body: 5, seed: seed + 75, pattern: patternOf('grain', { cell: [px(8), px(6)], seed }), wear: 0.35, occ: OCC_CAST }, { z: ZRING - 0.014 });

          // 8. two broken columns flanking the gate
          for (const [cx, base, hh, brk, sd] of [[186, 380, 112, 1, 81], [800, 392, 100, 0, 85]]) {
            const top = base - hh;
            const plinth = shapeRect(cx - px(17), base - px(11), px(34), px(14));
            paintSurface(P, plinth, formBevel(plinth, { width: 3, profile: 'chamfer' }), mat(STONE, 3, 'courses', [px(20), px(7)], seed + sd, { wear: 0.4, occ: OCC_CAST }), { z: ZCOL - 0.004 });
            const shaft = shapeProfile(cx, top + px(8), hh - px(17), (t) => px(9) + px(2) * t);
            const s = shapeEdge(shaft, { kind: 'wobble', amp: 1, cell: 14, seed: seed + sd });
            paintSurface(P, s, formRound({ of: 'cylinder', box: [s.x, s.y, s.w, s.h], bands: 4, cut: [0.18, 0.55, 0.8], tilt: [0.9, 0.3, -0.4, -0.9] }),
              mat(STONE, 3, 'streaks', [px(5), px(24)], seed + sd + 1, { wear: 0.45, occ: OCC_CAST, pattern: patternSum(patternOf('streaks', { along: 'v', cell: [px(5), px(24)], amount: 0.32, seed: seed + sd + 1 }), patternOf('grain', { cell: [px(12), px(8)], align: 'cols', seed })) }), { z: ZCOL });
            const cap = shapeRect(cx - px(16), top + px(2), px(32), px(8));
            paintSurface(P, cap, formBevel(cap, { width: 2, profile: 'chamfer' }),
              mat(STONE, 4, 'courses', [px(22), px(8)], seed + sd + 2, { wear: 0.3, occ: OCC_CAST }), { z: ZCOL - 0.01 });
            if (brk) { // a jagged broken top on the left shaft
              const bite = shapePoly([cx - px(12), top + px(10), cx - px(3), top + px(2), cx + px(4), top + px(12), cx + px(12), top + px(4), cx + px(12), top + px(14), cx - px(12), top + px(14)]);
              paintSurface(P, bite, formFlat(), { ramp: STONE, body: 2, wear: 0, occ: OCC_CAST, seed }, { z: ZCOL - 0.02 });
            }
          }

          // two broken stumps in the court, framing the near gate
          for (const [cx, base, hh, sd] of [[382, 476, 94, 1], [578, 478, 84, 2]]) {
            const plinth = shapeEdge(shapeRect(cx - px(16), base - px(9), px(32), px(12)), { kind: 'wobble', amp: 2, cell: 8, seed: seed + sd });
            paintSurface(P, plinth, formBevel(plinth, { width: 3, profile: 'chamfer' }), mat(STONE, 3, 'courses', [px(18), px(7)], seed + sd, { wear: 0.4, occ: OCC_CAST }), { z: ZCOL - 0.006 });
            const shaft = shapeProfile(cx, base - hh, hh - px(7), (t) => px(6) + px(2) * t);
            const topCut = shapePoly([cx - px(8), base - hh + px(5), cx - px(2), base - hh, cx + px(3), base - hh + px(6), cx + px(7), base - hh + px(2), cx + px(8), base - hh + px(7), cx + px(8), base - hh + px(9), cx - px(8), base - hh + px(9)]);
            paintSurface(P, shapeOp(shaft, topCut, 'sub'), formRound({ of: 'cylinder', box: [shaft.x, shaft.y, shaft.w, shaft.h], bands: 4, cut: [0.2, 0.56, 0.82], tilt: [0.85, 0.25, -0.4, -0.8] }),
              mat(STONE, 3, 'streaks', [px(5), px(22)], seed + sd + 2, { wear: 0.45, occ: OCC_CAST, pattern: patternOf('streaks', { along: 'v', cell: [px(5), px(22)], amount: 0.3, seed: seed + sd + 2 }) }), { z: ZCOL });
            paintSurface(P, topCut, formFlat(), { ramp: STONE, body: 3, wear: 0.3, occ: OCC_CAST, seed }, { z: ZCOL - 0.008 });
          }

          // 9. banners on the gate front
          banner(P, 348, 92, px(40), px(70), RED, 2, seed + 91);
          banner(P, 574, 92, px(40), px(70), TEAL, 2, seed + 95);

          // 10. trees, bushes, rubble, crates, braziers
          const TREES = [
            [18, 52, 118, 88, 2], [948, 44, 124, 86, 2], [-18, 330, 86, 126, 3],
            [978, 344, 90, 128, 2], [44, 556, 130, 96, 3], [918, 552, 122, 92, 2],
            [246, 122, 40, 30, 3], [716, 126, 42, 32, 2],
          ];
          TREES.forEach(([cx, cy, rx, ry, body], i) => tree(P, cx, cy, rx, ry, seed + 100 + i * 7, body));
          // two low bushes at the wall feet
          for (const [cx, cy, rr, sd] of [[286, 176, 22, 171], [680, 180, 26, 175]]) {
            let b = shapeBlob(cx, cy, rr, rr * 0.56, { amp: 0.24, lobes: 6, seed: seed + sd });
            b = shapeEdge(b, { kind: 'scallop', amp: 3, cell: 6, seed });
            paintSurface(P, b, formRelief({ shape: b, round: px(10), bumps: [[0.06, 2]], seed }),
              { ramp: GRASS, body: 3, pattern: patternOf('clumps', { cell: [px(10), px(8)], gap: 0.1, seed }), wear: 0.2, occ: OCC_CAST }, { z: ZTREE + 0.004 });
          }
          // rubble along the wall and court edges
          const ROCKS = [
            [240, 166, 13, 4], [286, 158, 9, 3], [702, 164, 12, 3], [742, 158, 8, 4],
            [166, 250, 11, 3], [180, 380, 14, 3], [796, 246, 10, 4], [812, 424, 12, 3],
            [352, 470, 9, 3], [604, 486, 10, 3], [258, 200, 7, 3], [690, 214, 8, 3],
            [420, 184, 7, 4], [538, 188, 6, 3],
          ];
          for (const [x, y, r, b] of ROCKS) rock(P, x, y, r, seed + x + y, b);
          // three fallen drums of a column, bottom right
          for (const [x, y, w, h, sd] of [[646, 436, 58, 20, 1], [590, 456, 44, 17, 2], [700, 462, 34, 15, 3]]) {
            const d = shapeEllipse(x, y, w / 2, h / 2);
            paintSurface(P, shapeEdge(d, { kind: 'chip', amp: 2, cell: 6, share: 0.4, seed: seed + sd }), formRound({ of: 'cylinderX', box: [d.x, d.y, d.w, d.h] }),
              mat(STONE, 3, 'courses', [px(18), px(6)], seed + sd + 30, { wear: 0.45, occ: OCC_CAST }), { z: 0.486 });
          }
          // crates
          crate(P, 208, 300, 48, 42, 13, seed + 121, 3);
          crate(P, 716, 330, 52, 46, 14, seed + 125, 3);
          crate(P, 656, 428, 30, 26, 9, seed + 129, 2);
          // braziers
          BRAZIERS.forEach((b, i) => brazier(P, b.x, b.base, seed + 141 + i * 9));

          // two low flower beds at the near corners of the court
          const WHITE = [GRASS[3], STONE[5], STONE[4], FLAME[3]];
          const PINK = [GRASS[3], RED[2], RED[3], FLAME[2]];
          const BEDS = [[196, 462, 74, 42, 1], [694, 470, 70, 38, 2]];
          for (const [bx, by, bw, bh, sd] of BEDS) {
            let rim = shapeEdge(shapeRect(bx, by, bw, bh), { kind: 'chip', amp: 3, cell: 9, share: 0.3, seed: seed + sd + 601 });
            paintSurface(P, rim, formBevel(rim, { width: 4, profile: 'chamfer' }),
              { ramp: STONE, body: 4, seed: seed + sd, pattern: patternOf('courses', { cell: [px(18), px(10)], jitter: 0.4, seed }), wear: 0.35, occ: OCC_CAST }, { z: 0.500 });
            const soil = shapeInset(rim, 4);
            paintSurface(P, soil, formRelief({ shape: soil, round: px(10), bumps: [[0.06, 3]], seed }),
              { ramp: GRASS, body: 4, seed: seed + sd + 1, pattern: patternOf('clumps', { cell: [px(14), px(11)], gap: 0.12, seed }), wear: 0.15, occ: 0 }, { z: 0.499 });
            flowerPatch(P, bx + bw / 2, by + bh / 2, Math.min(bw, bh) * 0.44, 30, sd === 1 ? WHITE : PINK, seed + sd + 603, 0.497);
          }

          // 11. tufts, flowers, pebbles
          for (let i = 0; i < 46; i++) {
            const x = 130 + hash1(i + 201, seed) * 700;
            const y = 160 + hash1(i + 203, seed) * 340;
            const edge = Math.min(x - 142, 818 - x, y - 152, 512 - y);
            if (edge > 34 && hash1(i + 205, seed) < 0.72) continue;
            tuft(P, x, y, 3 + Math.round(hash1(i + 207, seed) * 4), seed + i);
          }
          for (let i = 0; i < 32; i++) {
            const x = hash1(i + 221, seed) * W, y = 40 + hash1(i + 223, seed) * 470;
            if (x > 160 && x < 800 && y > 170 && y < 500 && hash1(i + 225, seed) < 0.8) continue;
            tuft(P, x, y, 4 + Math.round(hash1(i + 227, seed) * 3), seed + i + 40);
          }
          flowerPatch(P, 232, 232, px(30), 26, PINK, seed + 241);
          flowerPatch(P, 726, 236, px(26), 22, PINK, seed + 243);
          flowerPatch(P, 300, 148, px(24), 18, WHITE, seed + 245);
          flowerPatch(P, 660, 150, px(26), 20, WHITE, seed + 247);
          flowerPatch(P, 104, 430, px(34), 30, PINK, seed + 249);
          flowerPatch(P, 862, 438, px(32), 28, WHITE, seed + 251);
          flowerPatch(P, 148, 528, px(30), 24, WHITE, seed + 253);
          flowerPatch(P, 776, 526, px(28), 22, PINK, seed + 255);
          for (let i = 0; i < 50; i++) {
            const x = 170 + hash1(i + 261, seed) * 620, y = 180 + hash1(i + 263, seed) * 320;
            if (hash1(i + 265, seed) < 0.5) continue;
            pb_pebble(P, x, y, seed + i);
          }
          // fallen leaves and weeds in the joints: small marks that follow the paving, not a field of speckle
          for (let i = 0; i < 26; i++) {
            const x = 170 + hash1(i + 281, seed) * 620, y = 180 + hash1(i + 283, seed) * 320;
            P.brush({ z: PAVE - 0.007, occ: 255 });
            if (hash1(i + 285, seed) < 0.45) { // a leaf
              const c = hash1(i + 287, seed) < 0.5 ? SAND[3] : RED[1];
              P.put(x, y, c); P.put(x + 1, y, c); P.put(x + 1, y + 1, SAND[1]);
            } else { // a weed
              tuft(P, x, y, 2 + Math.round(hash1(i + 289, seed) * 2), seed + i + 70);
            }
          }

          // 12. contact shade, then the baked cast of everything standing on the paving
          bakeOcclusion(P, { reach: px(4), levels: 3 });
          bakeCast(P, {
            dir: ENV.sun.dir, length: S.len(95), perByte: 5, gap: 8, spread: 0.1, soft: 2, levels: 3, strength: 0.75,
            zMin: zToByte(0.43), zMax: zToByte(0.58),
          });
        },
      },
      {
        // framing leaves in front of the camera: two or three unlit tones, broken edge
        name: 'fore', paint(ctx) {
          const N = ctx.layers.fore;
          N.brush({ mat: { unlit: true }, z: 0.14, occ: 0 });
          for (const [cx, cy, rx, ry, tone, sd] of [
            [40, 548, 150, 76, 1, 1], [-10, 470, 96, 92, 2, 3], [112, 566, 92, 56, 3, 6],
            [922, 548, 154, 78, 1, 8], [978, 462, 92, 88, 2, 10], [844, 570, 88, 52, 3, 12],
          ]) {
            const s = shapeEdge(shapeLobes(cx, cy, rx, ry, { n: 9, r: [0.28, 0.5], seed: sd }), { kind: 'scallop', amp: px(7), cell: px(11), seed: sd });
            shapeFill(N, s, GRASS[tone]);
          }
        },
      },
    ],
  });
  return baked;
}

/** @param {any} P @param {number} x @param {number} y @param {number} seed */
function pb_pebble(P, x, y, seed) {
  P.brush({ z: PAVE - 0.006, occ: 255 });
  const c = hash1(seed, 2) < 0.5 ? SAND[3] : SAND[2];
  P.put(x, y, c);
  P.put(x + 1, y, c);
  if (hash1(seed, 4) < 0.5) P.put(x, y + 1, SAND[1]);
}

// ---- page --------------------------------------------------------------------------------------
/** @param {any} app */
const scene = (app) => ({
  camera: { x: 0, y: 0 },
  enter() {
    const baked = bake(app.seed);
    app.renderer.setEnvironment(ENV);
    app.renderer.preloadPalette('courtyard');
    app.setLayers(baked);
  },
  render(r) { for (const l of LIGHTS) r.addLight(l); },
  inspect: () => ({ warnings: [], lamps: LIGHTS.length, shapes: 14 }),
  boxes: () => [],
});

const canvas = /** @type {HTMLCanvasElement} */ (document.getElementById('view'));
const app = await createApp({
  canvas, width: W, height: H, seed: 7,
  rendererOptions: { depth: STACK.depth },
  scenes: { main: scene }, initial: 'main',
});
app.start();
