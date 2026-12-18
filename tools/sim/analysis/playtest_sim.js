#!/usr/bin/env node
/* 6 起源 x 6 职业 · 35 棋 框架 —— 离线可复现规则仿真
 *
 * 运行：node tools/sim/analysis/playtest_sim.js
 * 数据：读取 ../data.js（不修改任何既有文件）
 * 规则：等价复刻 tools/sim/app.js 的抽卡（等级概率 + 副本牌池）、商店 5 格/刷新 2 金、
 *       买经验 4 金/4XP、三合一升星（1★→2★→3★ 级联）、出售全额返还金币并退回同数量牌池。
 *       （app.js 没有回合收入模型；本脚本的预算假设见下方 BUDGET 说明与报告正文。）
 *
 * 随机性：mulberry32；所有实验固定种子 = (0x20261218 ^ fnv1a(实验 key)) >>> 0。
 *         每个概率实验默认 TRIALS = 2000 次（满足 >=2000 的要求），可复现。
 */

"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

// ---------------------------------------------------------------------------
// 0. 读数据
// ---------------------------------------------------------------------------
const DATA_PATH = path.join(__dirname, "..", "data.js");
const sandbox = { window: {} };
vm.runInNewContext(fs.readFileSync(DATA_PATH, "utf8"), sandbox, { filename: "data.js" });
const D = sandbox.window.SIM_DATA;
const CH = D.champions;
const NC = CH.length;
const RULES = D.rules;
const LEVELS = D.levels;
const ORIGINS = D.origins;
const CLASSES = D.classes;
const ORIGIN_BY_ID = Object.fromEntries(ORIGINS.map((o) => [o.id, o]));
const CLASS_BY_ID = Object.fromEntries(CLASSES.map((c) => [c.id, c]));
const COST_OF = Int8Array.from(CH, (c) => c.cost);
const ORIGIN_OF = CH.map((c) => c.origin);
const CLASS_OF = CH.map((c) => c.class);
const COST_CHAMPS = [[], [], [], [], [], []]; // index 1..5
CH.forEach((c, i) => COST_CHAMPS[c.cost].push(i));
const ID_INDEX = new Map(CH.map((c, i) => [c.id, i]));
const NEW_COPIES = RULES.copiesByCost.slice(); // [20,15,12,9,9]
const OLD_COPIES = [14, 12, 10, 9, 9]; // 报告中对比用旧池（399 张）

const SEED_BASE = 0x20261218;
const TRIALS = 2000;
const START_LEVEL = RULES.startLevel;
const START_GOLD = RULES.startGold;

// ---------------------------------------------------------------------------
// 1. 随机数 / 仿真引擎（忠实复刻 app.js）
// ---------------------------------------------------------------------------
function fnv1a(str) {
  let h = 0x811c9dc5;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return h >>> 0;
}

function rngFor(key) {
  const seed = (SEED_BASE ^ fnv1a(key)) >>> 0;
  let a = seed;
  return function mulberry32() {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function makeSim(copies, level, gold, oddsRows) {
  const pool = new Int32Array(NC);
  for (let i = 0; i < NC; i++) pool[i] = copies[COST_OF[i] - 1];
  return {
    pool,
    gold,
    level,
    xp: 0,
    oddsRows: oddsRows || LEVELS,
    shop: new Int8Array(RULES.shopSlots).fill(-1),
    c1: new Int8Array(NC),
    c2: new Int8Array(NC),
    c3: new Int8Array(NC),
  };
}

function drawChampion(st, rng) {
  const odds = st.oddsRows[st.level - 1].odds;
  for (let t = 0; t < 24; t++) {
    const r0 = rng() * 100;
    let acc = 0;
    let ci = odds.length - 1;
    for (let k = 0; k < odds.length; k++) {
      acc += odds[k];
      if (r0 < acc) { ci = k; break; }
    }
    const list = COST_CHAMPS[ci + 1];
    let total = 0;
    for (let j = 0; j < list.length; j++) if (st.pool[list[j]] > 0) total += st.pool[list[j]];
    if (total <= 0) continue;
    let r = rng() * total;
    let chosen = -1;
    for (let j = 0; j < list.length; j++) {
      const id = list[j];
      const p = st.pool[id];
      if (p > 0) {
        r -= p;
        if (r <= 0) { chosen = id; break; }
      }
    }
    if (chosen < 0) {
      for (let j = list.length - 1; j >= 0; j--) if (st.pool[list[j]] > 0) { chosen = list[j]; break; }
    }
    st.pool[chosen] -= 1;
    return chosen;
  }
  // app.js 的兜底：剩余牌里均匀随机
  let avail = 0;
  for (let i = 0; i < NC; i++) if (st.pool[i] > 0) avail++;
  if (avail === 0) return -1;
  let pick = Math.floor(rng() * avail);
  for (let i = 0; i < NC; i++) {
    if (st.pool[i] > 0) {
      if (pick === 0) { st.pool[i] -= 1; return i; }
      pick--;
    }
  }
  return -1;
}

// returnOld=true 时把未售出（shop[i] >= 0）的牌退回牌池；已购格为 -2 不退回
function rollShop(st, rng, returnOld) {
  if (returnOld) {
    for (let i = 0; i < st.shop.length; i++) {
      const id = st.shop[i];
      if (id >= 0) st.pool[id] += 1;
    }
  }
  for (let i = 0; i < st.shop.length; i++) st.shop[i] = drawChampion(st, rng);
}

function addHeld(st, id) {
  st.c1[id] += 1;
  if (st.c1[id] >= 3) {
    st.c1[id] -= 3;
    st.c2[id] += 1;
    if (st.c2[id] >= 3) {
      st.c2[id] -= 3;
      st.c3[id] += 1;
    }
  }
}

function heldCards(st, id) {
  return st.c1[id] + 3 * st.c2[id] + 9 * st.c3[id];
}

function heldLockedValue(st, excludeId) {
  let v = 0;
  for (let i = 0; i < NC; i++) {
    if (i === excludeId) continue;
    const n = heldCards(st, i);
    if (n) v += n * COST_OF[i];
  }
  return v;
}

function gainXp(st, n) {
  if (st.level >= LEVELS.length) { st.xp = 0; return; }
  st.xp += n;
  while (st.level < LEVELS.length) {
    const need = LEVELS[st.level - 1].xpToNext;
    if (st.xp < need) break;
    st.xp -= need;
    st.level += 1;
  }
  if (st.level >= LEVELS.length) st.xp = 0;
}

function buyXp(st) {
  if (st.gold < RULES.xpCost || st.level >= LEVELS.length) return false;
  st.gold -= RULES.xpCost;
  gainXp(st, RULES.xpGain);
  return true;
}

// 从开局 Lv3 (0 XP) 买经验升到 targetLevel 的金币花费（含 4XP 粒度取整的实际行为）
function xpCostFromStart(targetLevel) {
  const st = makeSim(NEW_COPIES, START_LEVEL, 0);
  let cost = 0;
  let guard = 0;
  while (st.level < targetLevel) {
    st.gold = RULES.xpCost;
    if (!buyXp(st)) throw new Error("xp");
    cost += RULES.xpCost;
    if (++guard > 200) throw new Error("xp loop");
  }
  return cost;
}

// 一条实验：单追一个羁绊到 need 个不同 id
// 策略（贪心）：每间商店先买「尚未拥有且买得起」的目标牌各 1 张；未集齐且金币 >= 刷新费就刷新（2 金）；
//              金币 < 2 或集齐即停。初始商店免费生成（与 app 开局 fresh 一致），不计刷新费。
function runLineupTrial(copies, level, budget, targetMask, need, rng, oddsRows) {
  const st = makeSim(copies, level, budget, oddsRows);
  rollShop(st, rng, false);
  const owned = new Uint8Array(NC);
  let have = 0;
  let paidRefresh = 0;
  for (;;) {
    for (let i = 0; i < st.shop.length; i++) {
      const id = st.shop[i];
      if (id >= 0 && targetMask[id] === 1 && owned[id] === 0 && st.gold >= COST_OF[id]) {
        st.gold -= COST_OF[id];
        st.shop[i] = -2;
        owned[id] = 1;
        have++;
        if (have >= need) break;
      }
    }
    if (have >= need) return { success: true, paidRefresh, spent: budget - st.gold };
    if (st.gold < RULES.refreshCost) return { success: false, paidRefresh, spent: budget - st.gold };
    st.gold -= RULES.refreshCost;
    paidRefresh++;
    rollShop(st, rng, true);
  }
}

// 单追某一张牌到 3★（9 张）。otherMask 可选：同时买空其他同费棋（占用资金，最后可原价卖回）。
function runThreeStarTrial(copies, level, budget, targetId, otherMask, rng, oddsRows) {
  const st = makeSim(copies, level, budget, oddsRows);
  rollShop(st, rng, false);
  let paidRefresh = 0;
  for (;;) {
    for (let i = 0; i < st.shop.length; i++) {
      const id = st.shop[i];
      if (id < 0) continue;
      const isTarget = id === targetId;
      const isOther = otherMask !== null && otherMask[id] === 1;
      if (!isTarget && !isOther) continue;
      const c = COST_OF[id];
      if (st.gold < c) continue;
      st.gold -= c;
      st.shop[i] = -2;
      addHeld(st, id);
      if (st.c3[targetId] >= 1) break;
    }
    if (st.c3[targetId] >= 1) {
      return {
        success: true,
        paidRefresh,
        spent: budget - st.gold,
        locked: heldLockedValue(st, targetId),
        heldTarget: heldCards(st, targetId),
      };
    }
    if (st.gold < RULES.refreshCost) {
      return {
        success: false,
        paidRefresh,
        spent: budget - st.gold,
        locked: heldLockedValue(st, targetId),
        heldTarget: heldCards(st, targetId),
      };
    }
    st.gold -= RULES.refreshCost;
    paidRefresh++;
    rollShop(st, rng, true);
  }
}

function maskOf(indices) {
  const m = new Uint8Array(NC);
  for (const i of indices) m[i] = 1;
  return m;
}

function pct(x) { return (100 * x).toFixed(1) + "%"; }
function f1(x) { return x.toFixed(1); }
function f2(x) { return x.toFixed(2); }
function pad(s, n) { s = String(s); return s + " ".repeat(Math.max(0, n - s.length)); }
function padL(s, n) { s = String(s); return " ".repeat(Math.max(0, n - s.length)) + s; }
function table(cols, rows) {
  // cols: [{h, w, right}] rows: array of arrays of strings
  const heads = cols.map((c) => (c.right ? padL(c.h, c.w) : pad(c.h, c.w)));
  const sep = cols.map((c) => "-".repeat(c.w)).join(" | ");
  const lines = [heads.join(" | "), sep];
  for (const r of rows) {
    lines.push(r.map((v, i) => (cols[i].right ? padL(v, cols[i].w) : pad(v, cols[i].w))).join(" | "));
  }
  return lines.join("\n");
}

const EN_ORIGIN = {
  origin_kingdom: "Kingdom",
  origin_forest: "Forest",
  origin_abyss: "Abyss",
  origin_nomad: "Nomad",
  origin_mech: "Mech",
  origin_astral: "Astral",
};
const EN_CLASS = {
  class_guard: "Guard",
  class_warrior: "Warrior",
  class_ranger: "Ranger",
  class_mage: "Mage",
  class_assassin: "Assassin",
  class_support: "Support",
};

const ALL_SYN = [
  ...ORIGINS.map((o) => ({ def: o, kind: "origin" })),
  ...CLASSES.map((c) => ({ def: c, kind: "class" })),
];

function membersOf(kind, id) {
  return CH.map((c, i) => i).filter((i) => (kind === "origin" ? ORIGIN_OF[i] : CLASS_OF[i]) === id);
}

const log = [];
function out(s) { log.push(s); console.log(s); }

// ===========================================================================
// PART A：羁绊档位可达性 / 结构（确定性 / 精确枚举）
// ===========================================================================
out("=".repeat(100));
out("PART A. SYNERGY STRUCTURE (exact / enumerative)");
out("=".repeat(100));

out("\n[A0] XP cost to level from Lv3 (4 gold / 4 XP, 4-XP granularity, app.js rule)");
{
  const rows = [];
  for (let L = 3; L <= 9; L++) {
    const cost = xpCostFromStart(L);
    let needXp = 0;
    for (let l = 3; l < L; l++) needXp += LEVELS[l - 1].xpToNext;
    rows.push([`Lv${L}`, needXp, cost, LEVELS[L - 1].odds.join("/")]);
  }
  out(table([
    { h: "Level", w: 6 }, { h: "cumXP", w: 6, right: true }, { h: "goldToLevel", w: 12, right: true },
    { h: "odds 1..5", w: 18 },
  ], rows));
}

out("\n[A1] Per-synergy structure: count, slack=count-topTier, cost distribution, tier gates (min 5-cost/4-cost used), pure-lineup side synergies");
{
  const rows = [];
  for (const { def, kind } of ALL_SYN) {
    const ids = membersOf(kind, def.id);
    const costs = ids.map((i) => COST_OF[i]).sort((a, b) => a - b);
    const dist = [1, 2, 3, 4, 5].map((c) => costs.filter((x) => x === c).length).join("/");
    const top = def.tiers[def.tiers.length - 1];
    const slack = ids.length - top;
    const gates = def.tiers.map((t) => {
      const pick = costs.slice(0, t);
      const n4 = pick.filter((x) => x === 4).length;
      const n5 = pick.filter((x) => x === 5).length;
      return `${t}:4x${n4}/5x${n5}`;
    }).join(" ");
    const minLevels = def.tiers.map((t) => `t${t}->Lv${Math.max(START_LEVEL, t)}`).join(" ");
    // pure lineup side-synergy: full top tier + best subset at each tier
    const fullIds = ids;
    const sideSummary = [];
    for (const t of def.tiers) {
      // enumerate subsets of size t; compute active side synergies (other axis)
      let bestScore = 0;
      let bestText = "none";
      const idxs = ids;
      const comb = [];
      const otherDefs = kind === "origin" ? CLASSES : ORIGINS;
      const otherProp = kind === "origin" ? CLASS_OF : ORIGIN_OF;
      function rec(start, depth) {
        if (depth === t) {
          const parts = [];
          let score = 0;
          for (const od of otherDefs) {
            const cnt = comb.filter((ci) => otherProp[ci] === od.id).length;
            let act = 0;
            for (const tt of od.tiers) if (cnt >= tt) act = tt;
            if (act > 0) { score += act; parts.push(`${EN_ORIGIN[od.id] || EN_CLASS[od.id]}=${act}`); }
          }
          if (score > bestScore) { bestScore = score; bestText = parts.join(","); }
          return;
        }
        for (let k = start; k < idxs.length; k++) {
          comb.push(idxs[k]);
          rec(k + 1, depth + 1);
          comb.pop();
        }
      }
      rec(0, 0);
      sideSummary.push(`t${t}:${bestText}`);
    }
    rows.push([
      `${kind === "origin" ? "O" : "C"}:${EN_ORIGIN[def.id] || EN_CLASS[def.id]}`,
      def.tiers.join("/"),
      ids.length,
      slack,
      dist,
      gates,
      minLevels.replace(/t\d+->/g, ""),
      sideSummary.join(" "),
    ]);
  }
  out(table([
    { h: "Synergy", w: 12 }, { h: "tiers", w: 11 }, { h: "cnt", w: 4, right: true }, { h: "slack", w: 5, right: true },
    { h: "1/2/3/4/5", w: 11 }, { h: "tier gates min(4c/5c)", w: 39 }, { h: "minLv", w: 20 }, { h: "pure side", w: 30 },
  ], rows));
}

out("\n[A1b] Champs by synergy (detailed)");
for (const { def, kind } of ALL_SYN) {
  const ids = membersOf(kind, def.id);
  const list = ids.map((i) => `${CH[i].name}(${COST_OF[i]}f,${EN_ORIGIN[ORIGIN_OF[i]]}/${EN_CLASS[CLASS_OF[i]]})`).join(", ");
  out(`- ${EN_ORIGIN[def.id] || EN_CLASS[def.id]} [${def.tiers.join("/")}]: ${list}`);
}

// 6x6 occupancy grid
const N_GRID = {};
for (const o of ORIGINS) {
  N_GRID[o.id] = {};
  for (const k of CLASSES) {
    N_GRID[o.id][k.id] = CH.filter((c) => c.origin === o.id && c.class === k.id).length;
  }
}
out("\n[A2] 6x6 occupancy n(O,C) (champs per cell; empty cells / double cells)");
{
  const rows = ORIGINS.map((o) => [EN_ORIGIN[o.id], ...CLASSES.map((k) => N_GRID[o.id][k.id])]);
  out(table([{ h: "O\\C", w: 9 }, ...CLASSES.map((k) => ({ h: EN_CLASS[k.id], w: 8, right: true }))], rows));
  const empty = [], dbl = [];
  for (const o of ORIGINS) for (const k of CLASSES) {
    const n = N_GRID[o.id][k.id];
    if (n === 0) empty.push(`${EN_ORIGIN[o.id]}x${EN_CLASS[k.id]}`);
    if (n >= 2) dbl.push(`${EN_ORIGIN[o.id]}x${EN_CLASS[k.id]}=${n}`);
  }
  out(`empty cells: ${empty.join(", ")} ; double cells: ${dbl.join(", ")}`);
}

// min units for (origin tier, class tier)
function minUnitsForPair(oId, kId, oTier, cTier) {
  const n = N_GRID[oId][kId];
  return oTier + cTier - Math.min(n, oTier, cTier);
}

out("\n[A3] Min units required for (origin tier, class tier) pair: minPop = oTier + cTier - min(n(O,C), oTier, cTier)");
{
  const oTiers = [];
  for (const o of ORIGINS) for (const t of o.tiers) oTiers.push({ o, t });
  const cTiers = [];
  for (const k of CLASSES) for (const t of k.tiers) cTiers.push({ k, t });
  out("(a) full matrix: rows=origin tier (18), cols=class tier (16); value=min units; '*'=impossible at Lv9 (pop max 9)");
  const cols = [{ h: "O-tier", w: 12 }];
  for (const { k, t } of cTiers) cols.push({ h: `${EN_CLASS[k.id].slice(0, 3)}${t}`, w: 4, right: true });
  const rows = [];
  for (const { o, t: ot } of oTiers) {
    const r = [`${EN_ORIGIN[o.id].slice(0, 4)}${ot}`];
    for (const { k, t: ct } of cTiers) {
      const m = minUnitsForPair(o.id, k.id, ot, ct);
      r.push(m > 9 ? `${m}*` : String(m));
    }
    rows.push(r);
  }
  out(table(cols, rows));

  out("\n(b) top-tier x top-tier 6x6 matrix (min units; '*'= >9 impossible)");
  const cols2 = [{ h: "O\\C", w: 9 }];
  for (const k of CLASSES) {
    const top = k.tiers[k.tiers.length - 1];
    cols2.push({ h: `${EN_CLASS[k.id]}(${top})`, w: 9, right: true });
  }
  const rows2 = ORIGINS.map((o) => {
    const ot = o.tiers[o.tiers.length - 1];
    return [`${EN_ORIGIN[o.id]}(${ot})`, ...CLASSES.map((k) => {
      const ct = k.tiers[k.tiers.length - 1];
      const m = minUnitsForPair(o.id, k.id, ot, ct);
      return m > 9 ? `${m}*` : String(m);
    })];
  });
  out(table(cols2, rows2));

  out("\n(c) feasibility by level cap (pop = level): count of (origin tier, class tier) pairs feasible");
  {
    const lvRows = [];
    let prevTop = 0;
    for (let L = 3; L <= 9; L++) {
      let cnt = 0, cntTop = 0;
      const newlyTop = [];
      for (const { o, t: ot } of oTiers) for (const { k, t: ct } of cTiers) {
        const m = minUnitsForPair(o.id, k.id, ot, ct);
        if (m <= L) cnt++;
      }
      for (const o of ORIGINS) for (const k of CLASSES) {
        const ot = o.tiers[o.tiers.length - 1], ct = k.tiers[k.tiers.length - 1];
        if (minUnitsForPair(o.id, k.id, ot, ct) <= L) cntTop++;
      }
      lvRows.push([`Lv${L}`, cnt, `${cnt}/288`, `${cntTop}/36`]);
    }
    out(table([{ h: "Level", w: 6 }, { h: "pairs<=cap", w: 11, right: true }, { h: "of", w: 8 }, { h: "top x top", w: 10 }], lvRows));
  }

  out("\n(d) pairs impossible at Lv9 (min units > 9):");
  {
    const imp = [];
    for (const { o, t: ot } of oTiers) for (const { k, t: ct } of cTiers) {
      const m = minUnitsForPair(o.id, k.id, ot, ct);
      if (m > 9) imp.push(`${EN_ORIGIN[o.id]}${ot} + ${EN_CLASS[k.id]}${ct} = ${m}`);
    }
    out(`count=${imp.length}`);
    out(imp.join("; "));
  }
  out("\n(e) top-tier pairs that fit ONLY at Lv8/Lv9 (min units = 8 or 9):");
  {
    const arr = [];
    for (const o of ORIGINS) for (const k of CLASSES) {
      const ot = o.tiers[o.tiers.length - 1], ct = k.tiers[k.tiers.length - 1];
      const m = minUnitsForPair(o.id, k.id, ot, ct);
      if (m === 8 || m === 9) arr.push(`${EN_ORIGIN[o.id]}${ot}+${EN_CLASS[k.id]}${ct}=${m}`);
    }
    out(arr.join("; "));
  }
}

out("\n[A4] 5-cost coverage & shop odds by level (odds% x slots = expected cards per shop of that cost)");
{
  const five = CH.map((c, i) => ({ c, i })).filter((x) => x.c.cost === 5);
  out(`5-cost champs (${five.length}): ` + five.map((x) => `${x.c.name}(${EN_ORIGIN[x.c.origin]}/${EN_CLASS[x.c.class]})`).join(", "));
  out(`5-cost pool copies: ${five.length} types x ${RULES.copiesByCost[4]} = ${five.length * RULES.copiesByCost[4]}`);
  const rows = [];
  for (let L = 1; L <= 9; L++) {
    const odds = LEVELS[L - 1].odds;
    const perShop = odds.map((p) => (p * RULES.shopSlots / 100).toFixed(2));
    rows.push([`Lv${L}`, odds.join("/"), perShop.join("/")]);
  }
  out(table([{ h: "Level", w: 6 }, { h: "odds 1..5", w: 20 }, { h: "E cards/shop by cost", w: 30 }], rows));
  out("5-cost classes: Assassin(Kingdom), Mage(Forest), Support(Abyss); origins: Kingdom, Forest, Abyss.");
  out("Origins with ZERO 5-cost: Nomad, Mech, Astral. Classes with ZERO 5-cost: Guard, Warrior, Ranger.");
}

// ===========================================================================
// PART B：卡池 / 抽卡 / 达线难度（蒙特卡洛，固定种子，TRIALS=2000）
// ===========================================================================
out("\n" + "=".repeat(100));
out(`PART B. POOL / DRAW / COMPLETION SIMULATION (TRIALS=${TRIALS} per scenario, mulberry32, seed base 0x${SEED_BASE.toString(16)})`);
out("Budget assumption: total gold available from fresh Lv3 (start 50 + injected extra), spent on refresh(2)/cards/XP.");
out("Lineup policy: greedy buy 1 copy of each unowned target; refresh while gold>=2; stop when owned>=tier or gold<2.");
out("Fixed-level mode: level = max(3, tier) from the start, no XP spent. With-XP mode: pay xpCostFromStart(L0) from budget first.");
out("=".repeat(100));

const XP_COST = {};
for (let L = 3; L <= 9; L++) XP_COST[L] = xpCostFromStart(L);
out(`XP cost from Lv3: ` + [4, 5, 6, 7, 8, 9].map((L) => `Lv${L}=${XP_COST[L]}`).join(", "));

// ---- B1: single synergy to each tier ----
const B1_ROWS = [];
const B1_MAX_BUDGET = 4000; // unbounded expectation cap
const B1_BUDGETS = [100, 200, 300];

function lineupMaskAndNeed(kind, def, t) {
  const ids = membersOf(kind, def.id);
  // choose mask of all members (target pool = whole synergy); need = t
  return { mask: maskOf(ids), need: t, ids };
}

for (const { def, kind } of ALL_SYN) {
  const synName = `${kind === "origin" ? "O:" : "C:"}${EN_ORIGIN[def.id] || EN_CLASS[def.id]}`;
  for (const t of def.tiers) {
    const L0 = Math.max(START_LEVEL, t);
    const { mask, need, ids } = lineupMaskAndNeed(kind, def, t);
    const key = `B1|${synName}|t${t}`;

    // unbounded (fixed level) expectation
    const rngU = rngFor(key + "|unbounded");
    let succ = 0, sumRef = 0, sumSpent = 0;
    for (let k = 0; k < TRIALS; k++) {
      const r = runLineupTrial(NEW_COPIES, L0, B1_MAX_BUDGET, mask, need, rngU);
      if (r.success) { succ++; sumRef += r.paidRefresh; sumSpent += r.spent; }
    }
    const expRef = succ ? sumRef / succ : NaN;
    const expGold = succ ? sumSpent / succ : NaN;
    const unboundedSucc = succ / TRIALS;

    const probsFixed = [];
    const probsXp = [];
    for (const B of B1_BUDGETS) {
      // fixed level
      const rngF = rngFor(`${key}|fixed|B${B}`);
      let sF = 0;
      for (let k = 0; k < TRIALS; k++) if (runLineupTrial(NEW_COPIES, L0, B, mask, need, rngF).success) sF++;
      probsFixed.push(sF / TRIALS);
      // with XP
      const xpCost = XP_COST[L0] || 0;
      const startGold = B - xpCost;
      if (startGold < 0) { probsXp.push(0); continue; }
      const rngX = rngFor(`${key}|xp|B${B}`);
      let sX = 0;
      for (let k = 0; k < TRIALS; k++) if (runLineupTrial(NEW_COPIES, L0, startGold, mask, need, rngX).success) sX++;
      probsXp.push(sX / TRIALS);
    }
    const purchaseSum = ids.slice().sort((a, b) => COST_OF[a] - COST_OF[b]).slice(0, t).reduce((a, i) => a + COST_OF[i], 0);
    B1_ROWS.push({
      synName, kind, synId: def.id, t, L0, xpCost: XP_COST[L0] || 0, expRef, expGold, purchaseSum,
      probsFixed, probsXp, unboundedSucc,
    });
  }
}

out("\n[B1] Single-synergy completion: fixed level L0=max(3,tier), greedy refresh; E[refresh]/E[gold] unbounded; P(success) at total budget 100/200/300");
{
  const cols = [
    { h: "Synergy", w: 12 }, { h: "tier", w: 4, right: true }, { h: "L0", w: 3, right: true }, { h: "xpCost", w: 6, right: true },
    { h: "E[refr]", w: 8, right: true }, { h: "E[gold]noXP", w: 11, right: true },
    { h: "P100fix", w: 7, right: true }, { h: "P200fix", w: 7, right: true }, { h: "P300fix", w: 7, right: true },
    { h: "P100xp", w: 7, right: true }, { h: "P200xp", w: 7, right: true }, { h: "P300xp", w: 7, right: true },
  ];
  const rows = B1_ROWS.map((r) => [
    r.synName, r.t, r.L0, r.xpCost, f1(r.expRef), f1(r.expGold),
    pct(r.probsFixed[0]), pct(r.probsFixed[1]), pct(r.probsFixed[2]),
    pct(r.probsXp[0]), pct(r.probsXp[1]), pct(r.probsXp[2]),
  ]);
  out(table(cols, rows));
}

out("\n[B1-rank] Top-tier completion difficulty ranking (hardest first; primary = E[total gold] incl. XP from Lv3; P columns at total budget 100/200/300)");
{
  const tops = ALL_SYN.map(({ def }) => {
    const t = def.tiers[def.tiers.length - 1];
    return B1_ROWS.find((x) => x.synId === def.id && x.t === t);
  });
  const ranked = tops.slice().sort((a, b) => (b.expGold + b.xpCost) - (a.expGold + a.xpCost));
  const rows = ranked.map((r, idx) => [
    idx + 1, r.synName, `t${r.t}`, r.L0, r.xpCost, f1(r.expRef), f1(r.expGold), f1(r.expGold + r.xpCost),
    pct(r.probsXp[0]), pct(r.probsXp[1]), pct(r.probsXp[2]),
    pct(r.probsFixed[0]), pct(r.probsFixed[2]),
  ]);
  out(table([
    { h: "#", w: 2, right: true }, { h: "Synergy", w: 12 }, { h: "top", w: 4 }, { h: "L0", w: 3, right: true },
    { h: "xp", w: 4, right: true }, { h: "E[refr]", w: 8, right: true }, { h: "E[gold]", w: 8, right: true },
    { h: "E[gold+xp]", w: 10, right: true },
    { h: "P100x", w: 6, right: true }, { h: "P200x", w: 6, right: true }, { h: "P300x", w: 6, right: true },
    { h: "P100f", w: 6, right: true }, { h: "P300f", w: 6, right: true },
  ], rows));
}

out("\n[B1b] Top-tier completion E[gold] (fixed level, no XP) by roll level (only levels >= top tier; '-'=cannot field)");
{
  const cols = [{ h: "Synergy", w: 12 }, { h: "top", w: 4, right: true },
    ...[3, 4, 5, 6, 7, 8, 9].map((L) => ({ h: `Lv${L}`, w: 6, right: true }))];
  const rows = [];
  for (const { def, kind } of ALL_SYN) {
    const t = def.tiers[def.tiers.length - 1];
    const { mask, need } = lineupMaskAndNeed(kind, def, t);
    const synName = `${kind === "origin" ? "O:" : "C:"}${EN_ORIGIN[def.id] || EN_CLASS[def.id]}`;
    const r = [synName, `t${t}`];
    for (let L = 3; L <= 9; L++) {
      if (L < t) { r.push("-"); continue; }
      const key = `B1b|${synName}|t${t}|L${L}`;
      const rng = rngFor(key);
      let succ = 0, sumSpent = 0;
      for (let k = 0; k < TRIALS; k++) {
        const res = runLineupTrial(NEW_COPIES, L, 4000, mask, need, rng);
        if (res.success) { succ++; sumSpent += res.spent; }
      }
      r.push(f1(sumSpent / succ));
    }
    rows.push(r);
  }
  out(table(cols, rows));
}

// ---- B2: 3-star chase ----
out("\n[B2] 3-star chase (own 9 copies of ONE specific champion). Fixed-level mode, no XP. E[refresh]/E[gold] unbounded; P at budget.");
const COST_TARGETS = {
  1: { level: 3, id: ID_INDEX.get("SIM_001") },
  2: { level: 4, id: ID_INDEX.get("SIM_003") },
  3: { level: 5, id: ID_INDEX.get("SIM_004") },
  4: { level: 8, id: ID_INDEX.get("SIM_005") },
  5: { level: 9, id: ID_INDEX.get("SIM_006") },
};
const B2 = {};
{
  const budgets = [150, 300, 500];
  const rows = [];
  for (const cost of [1, 2, 3, 4, 5]) {
    const { level, id } = COST_TARGETS[cost];
    const key = `B2|cost${cost}|L${level}`;
    const rngU = rngFor(key + "|unbounded");
    let succ = 0, sumRef = 0, sumSpent = 0;
    for (let k = 0; k < TRIALS; k++) {
      const r = runThreeStarTrial(NEW_COPIES, level, 6000, id, null, rngU);
      if (r.success) { succ++; sumRef += r.paidRefresh; sumSpent += r.spent; }
    }
    const expRef = sumRef / succ, expGold = sumSpent / succ;
    const probsFixed = [], probsXp = [];
    for (const B of budgets) {
      const rngF = rngFor(`${key}|fixed|B${B}`);
      let sF = 0;
      for (let k = 0; k < TRIALS; k++) if (runThreeStarTrial(NEW_COPIES, level, B, id, null, rngF).success) sF++;
      probsFixed.push(sF / TRIALS);
      const xp = XP_COST[level];
      if (B - xp < 0) { probsXp.push(0); continue; }
      const rngX = rngFor(`${key}|xp|B${B}`);
      let sX = 0;
      for (let k = 0; k < TRIALS; k++) if (runThreeStarTrial(NEW_COPIES, level, B - xp, id, null, rngX).success) sX++;
      probsXp.push(sX / TRIALS);
    }
    // 2-star (3 copies) expectation for context
    let sumRef2 = 0, sumSpent2 = 0, succ2 = 0;
    const rng2 = rngFor(key + "|twoStar");
    for (let k = 0; k < TRIALS; k++) {
      // buy until 3 copies: reuse trial with early stop by budget hack -> separate small helper
      const r2 = runTwoStarTrial(NEW_COPIES, level, 2000, id, rng2);
      if (r2.success) { succ2++; sumRef2 += r2.paidRefresh; sumSpent2 += r2.spent; }
    }
    B2[cost] = { level, id, expRef, expGold, probsFixed, probsXp, budgets, twoStarRef: sumRef2 / succ2, twoStarGold: sumSpent2 / succ2 };
    rows.push([
      `${cost}f`, level, RULES.copiesByCost[cost - 1], XP_COST[level] || 0,
      f1(expRef), f1(expGold), f1(sumRef2 / succ2), f1(sumSpent2 / succ2),
      pct(probsFixed[0]), pct(probsFixed[1]), pct(probsFixed[2]),
      pct(probsXp[0]), pct(probsXp[1]), pct(probsXp[2]),
    ]);
  }
  out("(a) recommended chase levels: 1f Lv3, 2f Lv4, 3f Lv5, 4f Lv8, 5f Lv9; budgets 150/300/500 total gold");
  out(table([
    { h: "cost", w: 4 }, { h: "L", w: 2, right: true }, { h: "cp", w: 3, right: true }, { h: "xp", w: 3, right: true },
    { h: "E3[refr]", w: 8, right: true }, { h: "E3[gold]", w: 8, right: true },
    { h: "E2[refr]", w: 8, right: true }, { h: "E2[gold]", w: 8, right: true },
    { h: "P150f", w: 6, right: true }, { h: "P300f", w: 6, right: true }, { h: "P500f", w: 6, right: true },
    { h: "P150x", w: 6, right: true }, { h: "P300x", w: 6, right: true }, { h: "P500x", w: 6, right: true },
  ], rows));

  // matrix cost x level: P(3-star within budget 300, fixed level) and E[gold] unbounded
  out("\n(b) P(3-star | total budget 300, fixed level) by cost x level:");
  const matRowsP = [];
  const matRowsE = [];
  for (const cost of [1, 2, 3, 4, 5]) {
    const id = COST_TARGETS[cost].id;
    const rp = [`${cost}f`];
    const re = [`${cost}f`];
    for (let L = 3; L <= 9; L++) {
      if (LEVELS[L - 1].odds[cost - 1] === 0) { rp.push("-"); re.push("-"); continue; }
      const key = `B2M|cost${cost}|L${L}`;
      const rngP = rngFor(key + "|P300");
      let s = 0;
      for (let k = 0; k < TRIALS; k++) if (runThreeStarTrial(NEW_COPIES, L, 300, id, null, rngP).success) s++;
      rp.push(pct(s / TRIALS));
      const rngE = rngFor(key + "|E");
      let se = 0, sref = 0, sg = 0;
      for (let k = 0; k < TRIALS; k++) {
        const r = runThreeStarTrial(NEW_COPIES, L, 6000, id, null, rngE);
        if (r.success) { se++; sref += r.paidRefresh; sg += r.spent; }
      }
      re.push(f1(sg / se));
    }
    matRowsP.push(rp);
    matRowsE.push(re);
  }
  const lvCols = [{ h: "cost", w: 4 }, ...[3, 4, 5, 6, 7, 8, 9].map((L) => ({ h: `Lv${L}`, w: 8, right: true }))];
  out(table(lvCols, matRowsP));
  out("\n(c) E[gold] to 3-star (unbounded, fixed level) by cost x level:");
  out(table(lvCols, matRowsE));
}

function runTwoStarTrial(copies, level, budget, targetId, rng) {
  const st = makeSim(copies, level, budget);
  rollShop(st, rng, false);
  let paidRefresh = 0;
  for (;;) {
    for (let i = 0; i < st.shop.length; i++) {
      if (st.shop[i] === targetId && st.gold >= COST_OF[targetId]) {
        st.gold -= COST_OF[targetId];
        st.shop[i] = -2;
        addHeld(st, targetId);
        if (st.c2[targetId] >= 1 || st.c3[targetId] >= 1) break;
      }
    }
    if (st.c2[targetId] >= 1 || st.c3[targetId] >= 1) return { success: true, paidRefresh, spent: budget - st.gold };
    if (st.gold < RULES.refreshCost) return { success: false, paidRefresh, spent: budget - st.gold };
    st.gold -= RULES.refreshCost;
    paidRefresh++;
    rollShop(st, rng, true);
  }
}

// ---- B3: pool thinning / buyout ----
out("\n[B3] Pool thinning sensitivity: target rate multiplier from holding n cards out of its cost bucket (k=0)");
out("multiplier = P/(P-n), P = N_champs_of_cost * copies");
{
  const rows = [];
  for (let cost = 1; cost <= 5; cost++) {
    const N = COST_CHAMPS[cost].length;
    const Pn = N * NEW_COPIES[cost - 1];
    const Po = N * OLD_COPIES[cost - 1];
    const mult = (P, n) => (P / (P - n)).toFixed(3);
    rows.push([
      `${cost}f`, N, NEW_COPIES[cost - 1], OLD_COPIES[cost - 1], Pn, Po,
      mult(Pn, 9), mult(Po, 9), mult(Pn, 18), mult(Po, 18), mult(Pn, 27), mult(Po, 27),
    ]);
  }
  out(table([
    { h: "cost", w: 4 }, { h: "N", w: 2, right: true }, { h: "cpNew", w: 5, right: true }, { h: "cpOld", w: 5, right: true },
    { h: "poolNew", w: 7, right: true }, { h: "poolOld", w: 7, right: true },
    { h: "n9New", w: 6, right: true }, { h: "n9Old", w: 6, right: true },
    { h: "n18New", w: 6, right: true }, { h: "n18Old", w: 6, right: true },
    { h: "n27New", w: 6, right: true }, { h: "n27Old", w: 6, right: true },
  ], rows));
}

out("\n[B3b] Buyout simulation: chase target 3-star while also buying out 1 or 2 OTHER champs of the same cost");
out("(buyout cards are held (merged) until target hits 3-star; report net gold = refresh + 9 target copies; locked = gold tied in other cards at completion)");
{
  const scenarios = [
    { name: "1f 3* @Lv3", cost: 1, level: 3, target: COST_TARGETS[1].id },
    { name: "3f 3* @Lv5", cost: 3, level: 5, target: COST_TARGETS[3].id },
    { name: "4f 3* @Lv8", cost: 4, level: 8, target: COST_TARGETS[4].id },
    { name: "5f 3* @Lv9", cost: 5, level: 9, target: COST_TARGETS[5].id },
  ];
  const rows = [];
  for (const sc of scenarios) {
    const others = COST_CHAMPS[sc.cost].filter((i) => i !== sc.target);
    for (const [label, copiesTag, copies] of [["new20/15/12/9/9", "new", NEW_COPIES], ["old14/12/10/9/9", "old", OLD_COPIES]]) {
      // only show old for cost<=3 (4f/5f copies identical 9)
      if (copiesTag === "old" && sc.cost >= 4) continue;
      for (const nBuy of [0, 1, 2]) {
        const mask = nBuy === 0 ? null : maskOf(others.slice(0, nBuy));
        const key = `B3|${sc.name}|${copiesTag}|buy${nBuy}`;
        const rngU = rngFor(key + "|U");
        let succ = 0, sumRef = 0, sumLocked = 0, sumSt = 0;
        for (let k = 0; k < TRIALS; k++) {
          const r = runThreeStarTrial(copies, sc.level, 8000, sc.target, mask, rngU);
          if (r.success) { succ++; sumRef += r.paidRefresh; sumLocked += r.locked; sumSt += r.spent; }
        }
        const netGold = 2 * (sumRef / succ) + 9 * sc.cost;
        // P success at budget 300 fixed-level
        const rngP = rngFor(key + "|P300");
        let sP = 0;
        for (let k = 0; k < TRIALS; k++) if (runThreeStarTrial(copies, sc.level, 300, sc.target, mask, rngP).success) sP++;
        rows.push([
          sc.name, copiesTag, nBuy, f1(sumRef / succ), f1(netGold), f1(sumLocked / succ), pct(sP / TRIALS),
        ]);
      }
    }
  }
  out(table([
    { h: "Scenario", w: 13 }, { h: "pool", w: 5 }, { h: "buyOthers", w: 9, right: true },
    { h: "E[refr]", w: 8, right: true }, { h: "E[netGold]", w: 10, right: true },
    { h: "E[locked]", w: 9, right: true }, { h: "P300", w: 6, right: true },
  ], rows));
}

// ---- B4: old pool sensitivity ----
out("\n[B4] Old pool (14/12/10/9/9 = 399 cards) sensitivity");
{
  // 3-star new vs old at recommended levels
  const rows = [];
  for (const cost of [1, 2, 3]) {
    const { level, id } = COST_TARGETS[cost];
    for (const [tag, copies] of [["new 20/15/12", NEW_COPIES], ["old 14/12/10", OLD_COPIES]]) {
      const key = `B4|3star|cost${cost}|${tag}`;
      const rng = rngFor(key + "|U");
      let succ = 0, sumRef = 0;
      for (let k = 0; k < TRIALS; k++) {
        const r = runThreeStarTrial(copies, level, 6000, id, null, rng);
        if (r.success) { succ++; sumRef += r.paidRefresh; }
      }
      const rngP = rngFor(key + "|P200");
      let s200 = 0;
      for (let k = 0; k < TRIALS; k++) if (runThreeStarTrial(copies, level, 200, id, null, rngP).success) s200++;
      rows.push([`${cost}f 3* @Lv${level}`, tag, f1(sumRef / succ), f1(2 * (sumRef / succ) + 9 * cost), `P200=${pct(s200 / TRIALS)}`]);
    }
  }
  // lineup top-tier: new vs old, unbounded E[gold] at fixed level L0
  for (const { def, kind } of ALL_SYN) {
    const t = def.tiers[def.tiers.length - 1];
    const L0 = Math.max(START_LEVEL, t);
    const { mask, need } = lineupMaskAndNeed(kind, def, t);
    const synName = `${kind === "origin" ? "O:" : "C:"}${EN_ORIGIN[def.id] || EN_CLASS[def.id]}`;
    const vals = [];
    for (const [tag, copies] of [["new", NEW_COPIES], ["old", OLD_COPIES]]) {
      const rng = rngFor(`B4|lineup|${synName}|t${t}|${tag}`);
      let succ = 0, sumSpent = 0;
      for (let k = 0; k < TRIALS; k++) {
        const r = runLineupTrial(copies, L0, 4000, mask, need, rng);
        if (r.success) { succ++; sumSpent += r.spent; }
      }
      vals.push(sumSpent / succ);
    }
    const dd = ((vals[1] / vals[0]) - 1) * 100;
    rows.push([`${synName} t${t} E[gold]`, "new vs old", "-", `${f1(vals[0])} vs ${f1(vals[1])}`, `old ${dd >= 0 ? "+" : ""}${dd.toFixed(1)}%`]);
  }
  out(table([
    { h: "Case", w: 22 }, { h: "pool", w: 12 }, { h: "E[refr]", w: 8, right: true },
    { h: "E[gold] new vs old", w: 18, right: true }, { h: "delta / P200", w: 13, right: true },
  ], rows));
}

// ---- B5: what-if recommendations quantified ----
out("\n[B5] What-if sensitivity (same engine, same TRIALS, fixed seeds)");
out("(a) Lower top tier by 1 (slack=1): current top vs proposed newTop; E[gold] fixed-level unbounded; P100x = total budget 100 incl. XP from Lv3");
{
  const cases = [
    { kind: "origin", id: "origin_kingdom", newT: 5 },
    { kind: "origin", id: "origin_forest", newT: 5 },
    { kind: "origin", id: "origin_abyss", newT: 6 },
    { kind: "class", id: "class_guard", newT: 5 },
    { kind: "class", id: "class_warrior", newT: 5 },
    { kind: "class", id: "class_ranger", newT: 5 },
    { kind: "class", id: "class_mage", newT: 5 },
  ];
  const rows = [];
  for (const cs of cases) {
    const def = cs.kind === "origin" ? ORIGIN_BY_ID[cs.id] : CLASS_BY_ID[cs.id];
    const tCur = def.tiers[def.tiers.length - 1];
    const ids = membersOf(cs.kind, cs.id);
    const mask = maskOf(ids);
    const synName = `${cs.kind === "origin" ? "O:" : "C:"}${EN_ORIGIN[cs.id] || EN_CLASS[cs.id]}`;
    const curRow = B1_ROWS.find((r) => r.synId === cs.id && r.t === tCur);
    // new top
    const Lnew = Math.max(START_LEVEL, cs.newT);
    const xpNew = XP_COST[Lnew] || 0;
    const rngE = rngFor(`B5a|${synName}|t${cs.newT}|E`);
    let succ = 0, sumSpent = 0;
    for (let k = 0; k < TRIALS; k++) {
      const r = runLineupTrial(NEW_COPIES, Lnew, 4000, mask, cs.newT, rngE);
      if (r.success) { succ++; sumSpent += r.spent; }
    }
    const egNew = sumSpent / succ;
    // P100x new
    const startGold = 100 - xpNew;
    const rngP = rngFor(`B5a|${synName}|t${cs.newT}|P100`);
    let sP = 0;
    for (let k = 0; k < TRIALS; k++) {
      if (runLineupTrial(NEW_COPIES, Lnew, startGold, mask, cs.newT, rngP).success) sP++;
    }
    rows.push([
      synName, `t${tCur}@Lv${Math.max(START_LEVEL, tCur)}`, f1(curRow.expGold + curRow.xpCost), pct(curRow.probsXp[0]),
      `t${cs.newT}@Lv${Lnew}`, f1(egNew + xpNew), pct(sP / TRIALS),
    ]);
  }
  out(table([
    { h: "Synergy", w: 12 }, { h: "current top", w: 12 }, { h: "cur E[tot]", w: 10, right: true }, { h: "cur P100x", w: 9, right: true },
    { h: "proposed", w: 10 }, { h: "new E[tot]", w: 10, right: true }, { h: "new P100x", w: 9, right: true },
  ], rows));
}

out("\n(b) Odds tweak (flatten extremes): Lv4 35/35/25/5/0 -> 35/35/20/10/0 ; Lv9 5/10/15/30/40 -> 15/15/20/30/20");
{
  const TWEAK = LEVELS.map((l) => ({ ...l, odds: l.odds.slice() }));
  TWEAK[3].odds = [35, 35, 20, 10, 0];
  TWEAK[8].odds = [15, 15, 20, 30, 20];
  const rows = [];
  // lineup cases
  const cases = [
    { kind: "class", id: "class_assassin", t: 4, L: 4 },
    { kind: "class", id: "class_support", t: 4, L: 4 },
    { kind: "class", id: "class_guard", t: 6, L: 9 },
    { kind: "class", id: "class_warrior", t: 6, L: 9 },
    { kind: "class", id: "class_ranger", t: 6, L: 9 },
    { kind: "class", id: "class_mage", t: 6, L: 9 },
  ];
  for (const cs of cases) {
    const def = cs.kind === "origin" ? ORIGIN_BY_ID[cs.id] : CLASS_BY_ID[cs.id];
    const ids = membersOf(cs.kind, cs.id);
    const mask = maskOf(ids);
    const synName = `${cs.kind === "origin" ? "O:" : "C:"}${EN_ORIGIN[cs.id] || EN_CLASS[cs.id]}`;
    const vals = [];
    for (const [tag, oddsRows] of [["cur", null], ["tweak", TWEAK]]) {
      const rng = rngFor(`B5b|${synName}|L${cs.L}|${tag}`);
      let succ = 0, sumSpent = 0;
      for (let k = 0; k < TRIALS; k++) {
        const r = runLineupTrial(NEW_COPIES, cs.L, 4000, mask, cs.t, rng, oddsRows);
        if (r.success) { succ++; sumSpent += r.spent; }
      }
      vals.push(sumSpent / succ);
    }
    rows.push([`${synName} t${cs.t} @Lv${cs.L}`, f1(vals[0]), f1(vals[1]), `${(((vals[1] / vals[0]) - 1) * 100 >= 0 ? "+" : "")}${(((vals[1] / vals[0]) - 1) * 100).toFixed(1)}%`]);
  }
  // 5f 3-star at Lv9
  for (const [tag, oddsRows] of [["cur", null], ["tweak", TWEAK]]) {
    const rng = rngFor(`B5b|5f3star|${tag}`);
    let succ = 0, sumRef = 0;
    for (let k = 0; k < TRIALS; k++) {
      const r = runThreeStarTrial(NEW_COPIES, 9, 6000, COST_TARGETS[5].id, null, rng, oddsRows);
      if (r.success) { succ++; sumRef += r.paidRefresh; }
    }
    rows.push([`5f 3-star @Lv9 (${tag})`, f1(2 * (sumRef / succ) + 45), "-", "-"]);
  }
  out(table([
    { h: "Case", w: 20 }, { h: "current E[gold]", w: 14, right: true }, { h: "tweaked E[gold]", w: 15, right: true }, { h: "delta", w: 8, right: true },
  ], rows));
}

out("\n(c) Analytic projection if 5-cost types 3 -> 6 (each 9 copies; 5-cost pool 27 -> 54; same 5-slot shop):");
out("  specific 5-cost 2-star: E[4-cost-bucket formula] ; 3-star at Lv8 (20% odds, 1.0 slot/shop) / Lv9 (40%, 2.0 slots/shop)");
out("  E[slots] for 9 copies from 54-pool = sum_{k=0..8}(54-k)/(9-k) = 136.33 slots");
out(`  => E[gold] 3-star 5f @Lv9 = 136.33/2.0*2 + 45 = ${(136.33 / 2.0 * 2 + 45).toFixed(1)} ; @Lv8 = ${(136.33 / 1.0 * 2 + 45).toFixed(1)}`);
out("  (current 3-type 27-pool: E[gold] 3-star 5f @Lv9 = 102.0 simulated)");

out("\nDONE. (all experiments deterministic for fixed seed base 0x" + SEED_BASE.toString(16) + " and TRIALS=" + TRIALS + ")");
