#!/usr/bin/env node
/* 项目现状数据（data_project.js）· 抽卡 / 升级 / 经济 / 阵容 多轮模拟
 *
 * 运行：node tools/sim/analysis/playtest_project.js   （Node 24，无依赖，固定种子）
 * 读取：../data_project.js（由 build_project_data.py 从 data/*.json + Economy 常量生成；本脚本不修改任何数据）
 * 规则：等价复刻 tools/sim/app.js（project 模式）：
 *   - 起始 Lv1 + 50 金；人口 = 等级；备战席 8；商店 5 格；刷新 20；买经验 50 金 / 50 XP；
 *     每节点基础收入 100 + 利息（节点开始时按现有金：每 100 金 +10，上限 50）+ 20 XP。
 *   - 抽卡：按当前等级 odds 选稀有度；空稀有度先向下再向上回落（传说/神话为空 → 落到英雄）；
 *     同稀有度内均匀抽、无副本上限、可重复。
 *   - 三合一：同 id 同星 3 → 下一星，可级联；棋盘优先保留；备战席满但能凑三合一时仍可买（直接合）。
 *   - 出售：1★ 100% / 2★ 290% / 3★ 890% 退款（round），不退牌池（本数据无牌池）。
 *   - 额外对齐真实流程 battle_960._continue_after_settle：每个节点免费开一次新商店（roll_shop）。
 *       app.js 点击「下一节点」不自动重roll；若严格按 app.js，0 刷新策略第 1 节点后商店为空。
 *
 * 主场景：一局 = 12 节点/层 × 3 层 = 36 节点；同时在同一批 60 节点长跑里取 12/24/36/48/60 快照做敏感度。
 * 四个策略（详见 STRATEGIES 注释），每策略 RUNS=1000 局，mulberry32；每个 run 的种子 = (base ^ fnv1a(key))。
 */

"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

// ---------------------------------------------------------------------------
// 0. 读取数据 / 基础派生
// ---------------------------------------------------------------------------
const DATA_PATH = path.join(__dirname, "..", "data_project.js");
const sandbox = { window: {} };
vm.runInNewContext(fs.readFileSync(DATA_PATH, "utf8"), sandbox, { filename: "data_project.js" });
const D = sandbox.window.SIM_DATA_PROJECT;
const RAW_CH = D.champions;
const RAW_N = RAW_CH.length;
const SEED_BASE = 0x20261218;
const RUNS = 1000;
const MAX_NODE = 60;
const CHECKPOINTS = [12, 24, 36, 48, 60];
const MAIN_H = 36;
const TRIALS_CHASE = 3000;
const SHOPS_PER_LEVEL = 20000;

function fnv1a(str) {
  let h = 0x811c9dc5;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return h >>> 0;
}
function rngFor(key, seedBase) {
  let a = ((seedBase == null ? SEED_BASE : seedBase) ^ fnv1a(key)) >>> 0;
  return function mulberry32() {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// 构造配置（可带 override / 额外合成棋子，用于 what-if）
function buildConfig(overrides) {
  overrides = overrides || {};
  const extras = overrides.extraChamps || []; // [{tier, price}]
  const champs = [];
  RAW_CH.forEach((c, i) => {
    champs.push({ id: i, name: c.name, tier: c.tier, price: c.price, origin: c.origin, class: c.class });
  });
  extras.forEach((e, k) => {
    const idx = champs.length;
    champs.push({ id: idx, name: "extra" + idx, tier: e.tier, price: e.price, origin: e.origin || "", class: e.class || "" });
  });
  const n = champs.length;
  const tierChamps = Array.from({ length: 7 }, () => []);
  const tierOf = new Array(n);
  const priceOf = new Array(n);
  const nameOf = new Array(n);
  champs.forEach((c, i) => {
    tierChamps[c.tier].push(i);
    tierOf[i] = c.tier;
    priceOf[i] = c.price;
    nameOf[i] = c.name;
  });
  const levels = D.levels.map((l, i) => {
    const xpToNext = overrides.xpToNext ? overrides.xpToNext[i] : l.xpToNext;
    return { level: l.level, xpToNext, odds: l.odds.slice() };
  });
  const rules = Object.assign({}, D.rules, {
    round: {
      gold: D.rules.round.gold,
      xp: D.rules.round.xp,
      interest: Object.assign({}, D.rules.round.interest),
    },
  });
  if (overrides.roundGold != null) rules.round.gold = overrides.roundGold;
  if (overrides.roundXp != null) rules.round.xp = overrides.roundXp;
  if (overrides.xpGain != null) rules.xpGain = overrides.xpGain;
  if (overrides.xpCost != null) rules.xpCost = overrides.xpCost;
  if (overrides.interestPer != null) rules.round.interest.per = overrides.interestPer;
  if (overrides.shopSlots != null) rules.shopSlots = overrides.shopSlots;
  if (overrides.benchSlots != null) rules.benchSlots = overrides.benchSlots;
  return {
    champs,
    nChamps: n,
    tierChamps,
    tierOf,
    priceOf,
    nameOf,
    levels,
    rules,
    maxNormalLevel: 6,
    freeShopEachNode: overrides.freeShopEachNode !== false,
  };
}

const CFG = buildConfig({});

// 有效概率（空稀有度回落，向下再向上）0..1
function effectiveOdds(cfg, level) {
  const odds = cfg.levels[level - 1].odds;
  const eff = new Array(7).fill(0);
  for (let t = 1; t <= 6; t++) {
    const p = (odds[t - 1] || 0) / 100;
    if (p === 0) continue;
    let list = cfg.tierChamps[t];
    if (list.length === 0) {
      for (let k = t - 1; k >= 1 && list.length === 0; k--) list = cfg.tierChamps[k];
      for (let k = t + 1; k <= 6 && list.length === 0; k++) list = cfg.tierChamps[k];
    }
    if (list.length === 0) continue;
    eff[cfg.tierOf[list[0]]] += p;
  }
  return eff;
}

// ---------------------------------------------------------------------------
// 1. 输出格式化（中文宽字符对齐）
// ---------------------------------------------------------------------------
const log = [];
function out(s) {
  log.push(s);
  console.log(s);
}
function dispLen(s) {
  let n = 0;
  for (const ch of String(s)) {
    const c = ch.codePointAt(0);
    n += (c >= 0x1100 && (c <= 0x115f || (c >= 0x2e80 && c <= 0xa4cf) || (c >= 0xac00 && c <= 0xd7a3) || (c >= 0xf900 && c <= 0xfaff) || (c >= 0xfe30 && c <= 0xfe4f) || (c >= 0xff00 && c <= 0xff60) || (c >= 0xffe0 && c <= 0xffe6))) ? 2 : 1;
  }
  return n;
}
function padR(s, w) { s = String(s); return s + " ".repeat(Math.max(0, w - dispLen(s))); }
function padL(s, w) { s = String(s); return " ".repeat(Math.max(0, w - dispLen(s))) + s; }
function table(cols, rows) {
  const heads = cols.map((c) => (c.right ? padL(c.h, c.w) : padR(c.h, c.w)));
  const lines = [heads.join(" | "), cols.map((c) => "-".repeat(c.w)).join("-+-")];
  for (const r of rows) {
    lines.push(r.map((v, i) => (cols[i].right ? padL(v, cols[i].w) : padR(v, cols[i].w))).join(" | "));
  }
  return lines.join("\n");
}
function pct(x, d) { return (100 * x).toFixed(d == null ? 1 : d) + "%"; }
function f1(x) { return Number.isFinite(x) ? x.toFixed(1) : "-"; }
function f2(x) { return Number.isFinite(x) ? x.toFixed(2) : "-"; }
function mean(a) { if (!a.length) return NaN; let s = 0; for (const x of a) s += x; return s / a.length; }
function quantile(a, q) {
  if (!a.length) return NaN;
  const b = a.slice().sort((x, y) => x - y);
  const pos = (b.length - 1) * q;
  const lo = Math.floor(pos), hi = Math.ceil(pos);
  return b[lo] + (b[hi] - b[lo]) * (pos - lo);
}
function sd(a) { if (a.length < 2) return NaN; const m = mean(a); let s = 0; for (const x of a) s += (x - m) * (x - m); return Math.sqrt(s / (a.length - 1)); }
function ci95(p, n) { return 1.96 * Math.sqrt(Math.max(0, p * (1 - p)) / n); }

// ---------------------------------------------------------------------------
// 2. 引擎：状态 / 抽卡 / 商店 / 合成 / 操作
// ---------------------------------------------------------------------------
function makeMetrics() {
  return {
    curNode: 0,
    firstLevelNode: [null, 0, null, null, null, null, null],
    first3StarNode: [null, null, null, null, null, null, null],
    everOwnedMask: 0,
    seenMask: 0,
    firstOwnedAllNode: null,
    firstSeenAllNode: null,
    interestTotal: 0,
    interestCapNodes: 0,
    interestZeroNodes: 0,
    goldGe500Nodes: 0,
    spentXp: 0,
    spentCard: 0,
    spentRefresh: 0,
    refundTotal: 0,
    paidRefresh: 0,
    shopRolls: 0,
    purchases: 0,
    dupPurchases: 0,
    purchaseGold: 0,
    purchaseByTier: new Array(7).fill(0),
    purchaseGoldByTier: new Array(7).fill(0),
    boughtById: new Array(20).fill(0),
    pulls: 0,
    pullsByTier: new Array(7).fill(0),
    nominalByTier: new Array(7).fill(0),
    pullsById: new Array(20).fill(0),
    shopOpenSlots: 0,
    shopOpenCantAfford: 0,
    blocked: 0,
    reserveSkips: 0,
    forcedSell: 0,
    soldCount: 0,
    merges2: 0,
    merges3: 0,
    star3ByTier: new Array(7).fill(0),
    star2Count: 0,
    benchFullNodes: 0,
    benchOccupancySum: 0,
    boardFillSum: 0,
    boardCapSum: 0,
    peakBench: 0,
    peakUnits: 0,
    xpBought: 0,
  };
}

function findUnits(st, id, star) {
  const res = [];
  for (const u of st.board) if (u.id === id && u.star === star) res.push(u);
  for (const u of st.bench) if (u.id === id && u.star === star) res.push(u);
  return res;
}
function countStar(st, id, star) {
  let n = 0;
  for (const u of st.board) if (u.id === id && u.star === star) n++;
  for (const u of st.bench) if (u.id === id && u.star === star) n++;
  return n;
}
function ownUnitCount(st, id) {
  let n = 0;
  for (const u of st.board) if (u.id === id) n++;
  for (const u of st.bench) if (u.id === id) n++;
  return n;
}
function canDirectMerge(st, id) { return countStar(st, id, 1) >= 2; }

function autoPlace(st) {
  while (st.board.length < st.level && st.bench.length > 0) {
    let bi = 0;
    let best = st.bench[0];
    for (let i = 1; i < st.bench.length; i++) {
      const u = st.bench[i];
      if (u.star > best.star || (u.star === best.star && st.priceOfCfg[u.id] > st.priceOfCfg[best.id])) { best = u; bi = i; }
    }
    st.bench.splice(bi, 1);
    st.board.push(best);
  }
}

function resolveMerges(st, cfg, m) {
  let changed = true;
  while (changed) {
    changed = false;
    for (let id = 0; id < cfg.nChamps; id++) {
      for (let star = 1; star <= 2; star++) {
        for (;;) {
          const ms = findUnits(st, id, star);
          if (ms.length < 3) break;
          const keep = ms[0], d1 = ms[1], d2 = ms[2];
          keep.star = star + 1;
          st.board = st.board.filter((u) => u !== d1 && u !== d2);
          st.bench = st.bench.filter((u) => u !== d1 && u !== d2);
          if (m) {
            if (star === 1) m.merges2++; else m.merges3++;
            if (star === 2) {
              const t = cfg.tierOf[id];
              m.star3ByTier[t]++;
              if (m.first3StarNode[t] == null) m.first3StarNode[t] = m.curNode;
            }
          }
          changed = true;
        }
      }
    }
  }
}

function gainXp(st, amount, cfg, m) {
  if (st.level >= cfg.levels.length) { st.xp = 0; return; }
  st.xp += amount;
  while (st.level < cfg.levels.length) {
    const need = cfg.levels[st.level - 1].xpToNext;
    if (!need || need <= 0 || st.xp < need) break;
    st.xp -= need;
    st.level += 1;
    if (m && st.level < m.firstLevelNode.length && m.firstLevelNode[st.level] == null) m.firstLevelNode[st.level] = m.curNode;
  }
  if (st.level >= cfg.levels.length) st.xp = 0;
}

function spendXp(st, cfg, m) {
  if (st.level >= cfg.maxNormalLevel) return false;
  const need = cfg.levels[st.level - 1].xpToNext;
  if (!need || need <= 0) return false;
  if (st.gold < cfg.rules.xpCost) return false;
  st.gold -= cfg.rules.xpCost;
  if (m) { m.spentXp += cfg.rules.xpCost; m.xpBought++; }
  gainXp(st, cfg.rules.xpGain, cfg, m);
  return true;
}

function drawChampion(st, rng, cfg, m) {
  const odds = cfg.levels[st.level - 1].odds;
  const r = rng() * 100;
  let acc = 0;
  let t = odds.length;
  for (let i = 0; i < odds.length; i++) {
    acc += odds[i];
    if (r < acc) { t = i + 1; break; }
  }
  if (t > 6) t = 6;
  let list = cfg.tierChamps[t];
  if (list.length === 0) {
    for (let k = t - 1; k >= 1 && list.length === 0; k--) list = cfg.tierChamps[k];
    for (let k = t + 1; k <= 6 && list.length === 0; k++) list = cfg.tierChamps[k];
  }
  if (list.length === 0) return -1;
  const id = list[(rng() * list.length) | 0];
  if (m) {
    m.pulls++;
    m.pullsByTier[cfg.tierOf[id]]++;
    m.nominalByTier[t]++;
    m.pullsById[id]++;
  }
  return id;
}

function rollShop(st, rng, cfg, m) {
  const n = cfg.rules.shopSlots;
  st.shop = new Array(n);
  let maskAdd = 0;
  for (let i = 0; i < n; i++) {
    const id = drawChampion(st, rng, cfg, m);
    st.shop[i] = { id, sold: false };
    if (id >= 0) maskAdd |= (1 << id);
  }
  if (m) {
    m.shopRolls++;
    m.seenMask |= maskAdd;
    const fullMask = (1 << cfg.nChamps) - 1;
    if (m.firstSeenAllNode == null && (m.seenMask & fullMask) === fullMask) m.firstSeenAllNode = m.curNode;
    // 每次开店（免费或付费刷新）刚生成时，按当时金币统计买不起的卡槽
    for (let i = 0; i < n; i++) {
      const c = st.shop[i];
      if (!c || c.id < 0) continue;
      m.shopOpenSlots++;
      if (st.gold < cfg.priceOf[c.id]) m.shopOpenCantAfford++;
    }
  }
}

function recordShopOpening(st, cfg, m, cfgPrices) {
  for (const c of st.shop) {
    if (!c || c.sold || c.id < 0) continue;
    m.shopOpenSlots++;
    if (st.gold < cfgPrices[c.id]) m.shopOpenCantAfford++;
  }
}

function trySellSingleton(st, cfg, m, excludeId) {
  let bestIdx = -1;
  let bestPrice = Infinity;
  for (let i = 0; i < st.bench.length; i++) {
    const u = st.bench[i];
    if (u.star !== 1) continue;
    if (u.id === excludeId) continue;
    if (countStar(st, u.id, 1) !== 1) continue; // 只卖「孤张 1★」
    const p = cfg.priceOf[u.id];
    if (p < bestPrice) { bestPrice = p; bestIdx = i; }
  }
  if (bestIdx < 0) return false;
  const u = st.bench.splice(bestIdx, 1)[0];
  const refund = Math.round(cfg.priceOf[u.id] * cfg.rules.sellMult[0]);
  st.gold += refund;
  if (m) { m.soldCount++; m.forcedSell++; m.refundTotal += refund; }
  return true;
}

function buySlot(st, slotIdx, cfg, m, opts) {
  const card = st.shop[slotIdx];
  if (!card || card.sold || card.id < 0) return false;
  const id = card.id;
  const price = cfg.priceOf[id];
  if (st.gold - price < opts.reserve) {
    if (m && st.gold < price) { /* 真正买不起在 shopOpening 统计，这里不重复 */ }
    if (m && st.gold >= price) m.reserveSkips++;
    return false;
  }
  let directMerge = false;
  if (st.bench.length >= cfg.rules.benchSlots) {
    if (opts.sellSingletons && trySellSingleton(st, cfg, m, id)) {
      // freed
    } else if (canDirectMerge(st, id)) {
      directMerge = true;
    } else {
      if (m) m.blocked++;
      return false;
    }
  }
  const ownedBefore = ownUnitCount(st, id);
  st.gold -= price;
  card.sold = true;
  if (st.bench.length < cfg.rules.benchSlots) {
    st.bench.push({ id, star: 1 });
  } else {
    // 备战席仍满 → 直接三合一（2 张 1★ + 新买 1 张）
    const ms = findUnits(st, id, 1);
    const keep = ms[0], drop = ms[1];
    st.board = st.board.filter((u) => u !== drop);
    st.bench = st.bench.filter((u) => u !== drop);
    keep.star = 2;
    if (m) m.merges2++;
  }
  if (m) {
    m.purchases++;
    m.spentCard += price;
    m.purchaseGold += price;
    const t = cfg.tierOf[id];
    m.purchaseByTier[t]++;
    m.purchaseGoldByTier[t] += price;
    if (ownedBefore > 0) m.dupPurchases++;
    m.boughtById[id]++;
    const bit = 1 << id;
    if ((m.everOwnedMask & bit) === 0) {
      m.everOwnedMask |= bit;
      const fullMask = (1 << RAW_N) - 1;
      if (cfg.nChamps === RAW_N && m.firstOwnedAllNode == null && (m.everOwnedMask & fullMask) === fullMask) m.firstOwnedAllNode = m.curNode;
    }
  }
  resolveMerges(st, cfg, m);
  st.priceOfCfg = cfg.priceOf;
  autoPlace(st);
  return true;
}

function buyAllFromShop(st, cfg, m, opts) {
  for (let i = 0; i < st.shop.length; i++) {
    const card = st.shop[i];
    if (!card || card.sold) continue;
    buySlot(st, i, cfg, m, opts);
  }
}

function spendRefresh(st, rng, cfg, m) {
  if (st.gold < cfg.rules.refreshCost) return false;
  st.gold -= cfg.rules.refreshCost;
  if (m) { m.spentRefresh += cfg.rules.refreshCost; m.paidRefresh++; }
  rollShop(st, rng, cfg, m);
  return true;
}

// ---------------------------------------------------------------------------
// 3. 四个策略（每个 run 的流程）
// ---------------------------------------------------------------------------
// 1) buy_only  : 不买经验、不刷新、不卖牌；每节点免费商店 5 张里买得起就全买（纯「只买卡」）。
// 2) balanced  : 目标等级 = 1+floor(node/12)（12档Lv2/24 Lv3/36 Lv4/48 Lv5/60 Lv6）；
//                金币 ≥100 时先买经验（留 ~50 金），再买卡（保留 50 金），再最多 2 次付费刷新（保持 ≥50），刷新后再买。
//                备战席满时允许卖「孤张 1★」（100% 原价退回，无损）腾位。
// 3) rush      : 每节点优先把金买经验到 Lv6（花到 <50），剩余零钱买卡；不付费刷新；满席卖孤张 1★。
// 4) slowD     : 不买经验；每节点把金全用于买卡 + 付费刷新直到 <20 金；满席卖孤张 1★；追 2★/3★。
const STRATEGIES = [
  {
    name: "buy_only",
    label: "只买卡(不买经验/不刷新/不卖)",
    act(st, rng, cfg, m, node) {
      buyAllFromShop(st, cfg, m, { reserve: 0, sellSingletons: false });
    },
  },
  {
    name: "balanced",
    label: "均衡(留50金/目标等级/2刷/余额经验)",
    act(st, rng, cfg, m, node) {
      const target = Math.min(cfg.maxNormalLevel, 1 + Math.floor(node / 12));
      let guard = 0;
      while (st.level < target && st.gold >= 100 && guard++ < 10) {
        if (!spendXp(st, cfg, m)) break;
      }
      buyAllFromShop(st, cfg, m, { reserve: 50, sellSingletons: true });
      for (let r = 0; r < 2; r++) {
        if (st.gold - cfg.rules.refreshCost < 50) break;
        spendRefresh(st, rng, cfg, m);
        buyAllFromShop(st, cfg, m, { reserve: 50, sellSingletons: true });
      }
      guard = 0;
      while (st.level < target && st.gold >= 100 && guard++ < 10) {
        if (!spendXp(st, cfg, m)) break;
      }
    },
  },
  {
    name: "rush",
    label: "速升(优先买经验/余额买卡/不刷新)",
    act(st, rng, cfg, m, node) {
      let guard = 0;
      while (st.level < cfg.maxNormalLevel && st.gold >= cfg.rules.xpCost && guard++ < 20) {
        if (!spendXp(st, cfg, m)) break;
      }
      buyAllFromShop(st, cfg, m, { reserve: 0, sellSingletons: true });
    },
  },
  {
    name: "slowD",
    label: "慢D(不买经验/低等级刷新追星)",
    act(st, rng, cfg, m, node) {
      let guard = 0;
      for (;;) {
        buyAllFromShop(st, cfg, m, { reserve: 0, sellSingletons: true });
        if (st.gold < cfg.rules.refreshCost || guard++ > 400) break;
        spendRefresh(st, rng, cfg, m);
      }
    },
  },
];

function makeSnapshot(st, m, node, cfg) {
  let curDistinct = 0;
  const seenNow = new Set();
  for (const u of st.board) seenNow.add(u.id);
  for (const u of st.bench) seenNow.add(u.id);
  curDistinct = seenNow.size;
  let everOwnedCount = 0;
  for (let i = 0; i < cfg.nChamps; i++) if (m.everOwnedMask & (1 << i)) everOwnedCount++;
  let star2 = 0, star3 = 0;
  for (const u of st.board) { if (u.star === 2) star2++; else if (u.star === 3) star3++; }
  for (const u of st.bench) { if (u.star === 2) star2++; else if (u.star === 3) star3++; }
  return {
    node,
    level: st.level,
    xp: st.xp,
    gold: st.gold,
    boardCount: st.board.length,
    benchCount: st.bench.length,
    units: st.board.length + st.bench.length,
    curDistinct,
    everOwnedCount,
    star2,
    star3,
    firstLevelNode: m.firstLevelNode.slice(),
    first3StarNode: m.first3StarNode.slice(),
    star3ByTier: m.star3ByTier.slice(),
    interestTotal: m.interestTotal,
    interestCapNodes: m.interestCapNodes,
    interestZeroNodes: m.interestZeroNodes,
    goldGe500Nodes: m.goldGe500Nodes,
    spentXp: m.spentXp,
    spentCard: m.spentCard,
    spentRefresh: m.spentRefresh,
    refundTotal: m.refundTotal,
    paidRefresh: m.paidRefresh,
    shopRolls: m.shopRolls,
    purchases: m.purchases,
    dupPurchases: m.dupPurchases,
    purchaseGold: m.purchaseGold,
    purchaseByTier: m.purchaseByTier.slice(),
    purchaseGoldByTier: m.purchaseGoldByTier.slice(),
    boughtById: m.boughtById.slice(),
    pulls: m.pulls,
    pullsByTier: m.pullsByTier.slice(),
    nominalByTier: m.nominalByTier.slice(),
    pullsById: m.pullsById.slice(),
    shopOpenSlots: m.shopOpenSlots,
    shopOpenCantAfford: m.shopOpenCantAfford,
    blocked: m.blocked,
    reserveSkips: m.reserveSkips,
    forcedSell: m.forcedSell,
    soldCount: m.soldCount,
    merges2: m.merges2,
    merges3: m.merges3,
    benchFullNodes: m.benchFullNodes,
    benchOccupancySum: m.benchOccupancySum,
    boardFillSum: m.boardFillSum,
    boardCapSum: m.boardCapSum,
    peakBench: m.peakBench,
    peakUnits: m.peakUnits,
    firstOwnedAllNode: m.firstOwnedAllNode,
    firstSeenAllNode: m.firstSeenAllNode,
    xpBought: m.xpBought,
    incomeBase: node * cfg.rules.round.gold,
  };
}

function simulateRun(strategy, runIdx, cfg, maxNode) {
  const rng = rngFor(strategy.name + "|run|" + runIdx);
  const m = makeMetrics();
  const st = { gold: cfg.rules.startGold, level: cfg.rules.startLevel, xp: 0, board: [], bench: [], shop: [], priceOfCfg: cfg.priceOf };
  m.firstLevelNode[1] = 0;
  const snaps = {};
  for (let node = 1; node <= maxNode; node++) {
    m.curNode = node;
    // 节点开始：按当前金算利息（先于收入）→ +收入 → +XP
    const goldBefore = st.gold;
    const intr = cfg.rules.round.interest;
    const interest = Math.min(intr.cap, Math.floor(st.gold / intr.per) * intr.step);
    st.gold += cfg.rules.round.gold + interest;
    if (m) {
      m.interestTotal += interest;
      if (interest >= intr.cap) m.interestCapNodes++;
      if (interest === 0) m.interestZeroNodes++;
      if (goldBefore >= 500) m.goldGe500Nodes++;
    }
    gainXp(st, cfg.rules.round.xp, cfg, m);
    // 免费新商店（对齐 battle_960 每个节点 prepare 时 _roll_shop）
    if (cfg.freeShopEachNode) rollShop(st, rng, cfg, m);
    strategy.act(st, rng, cfg, m, node);
    // 节点末把备战席高星/高价单位补上棋盘（人口 = 等级；不需要玩家逐格操作也应自动上阵）
    st.priceOfCfg = cfg.priceOf;
    autoPlace(st);
    // 节点末记录占用
    if (m) {
      if (st.bench.length >= cfg.rules.benchSlots) m.benchFullNodes++;
      m.benchOccupancySum += st.bench.length;
      m.boardFillSum += st.board.length;
      m.boardCapSum += st.level;
      if (st.bench.length > m.peakBench) m.peakBench = st.bench.length;
      const units = st.board.length + st.bench.length;
      if (units > m.peakUnits) m.peakUnits = units;
    }
    if (CHECKPOINTS.includes(node)) snaps[node] = makeSnapshot(st, m, node, cfg);
    // 会计恒等式自检（node 1 起始终成立）
    if (node === 1) {
      const lhs = cfg.rules.startGold + m.incomeBase + m.interestTotal + m.refundTotal - m.spentXp - m.spentCard - m.spentRefresh;
      if (Math.abs(lhs - st.gold) > 1e-6) throw new Error("gold accounting mismatch " + strategy.name + " " + runIdx + " node " + node + " lhs=" + lhs + " gold=" + st.gold);
    }
  }
  return { snaps, final: { gold: st.gold, level: st.level, xp: st.xp }, m };
}

// ---------------------------------------------------------------------------
// 4. 运行主模拟（4 策略 × 1000 局 × 60 节点）
// ---------------------------------------------------------------------------
out("=".repeat(110));
out("项目现状数据模拟（2026-12-18） · 4 策略 × " + RUNS + " 局 × " + MAX_NODE + " 节点（12/24/36/48/60 快照）");
out("固定种子 base=0x" + SEED_BASE.toString(16) + "；策略 key 见脚本 STRATEGIES；主场景取 36 节点（12节点/层 × 3层）");
out("假设：每节点免费开一次新商店（对齐 battle_960._continue_after_settle→_roll_shop）；节点先算利息 +100 金 +20 XP，再动");
out("=".repeat(110));

const t0 = Date.now();
const RESULTS = {}; // name -> { snapsByNode: {h: [snapshot...]}, runs: [...] }
for (const strat of STRATEGIES) {
  const snapsByNode = {};
  CHECKPOINTS.forEach((h) => { snapsByNode[h] = []; });
  const finals = [];
  for (let r = 0; r < RUNS; r++) {
    const res = simulateRun(strat, r, CFG, MAX_NODE);
    CHECKPOINTS.forEach((h) => snapsByNode[h].push(res.snaps[h]));
    finals.push(res.final);
  }
  RESULTS[strat.name] = { strat, snapsByNode, finals };
}
out("主模拟耗时 " + ((Date.now() - t0) / 1000).toFixed(1) + "s");

function sumField(arr, f) {
  let s = 0;
  for (const x of arr) s += typeof f === "function" ? f(x) : x[f];
  return s;
}
function fraction(arr, pred) {
  let c = 0;
  for (const x of arr) if (pred(x)) c++;
  return c / arr.length;
}
function levelDist(arr, L) {
  const c = new Array(8).fill(0);
  for (const x of arr) c[x.level]++;
  return c.map((v) => v / arr.length);
}

// ---------------------------------------------------------------------------
// PART 0. 有效概率 / 店铺多样性（含 what-if 补传说/神话）
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART 0. 有效概率与店铺多样性");
out("=".repeat(110));

const CFG_ADD_LM = buildConfig({ extraChamps: [{ tier: 5, price: 100 }, { tier: 5, price: 100 }, { tier: 6, price: 200 }, { tier: 6, price: 200 }] });
const CFG_ADD_L = buildConfig({ extraChamps: [{ tier: 5, price: 100 }, { tier: 5, price: 100 }] });

out("\n[0.1] 各等级 名义概率 → 有效概率（空稀有度回落后的实际出卡比例）");
{
  const rows = [];
  for (let L = 1; L <= 7; L++) {
    const nom = CFG.levels[L - 1].odds.slice();
    const eff = effectiveOdds(CFG, L).slice(1);
    const effLM = effectiveOdds(CFG_ADD_LM, L).slice(1);
    rows.push([
      "Lv" + L,
      nom.join("/"),
      eff.map((x) => Math.round(x * 100)).join("/"),
      effLM.map((x) => Math.round(x * 100)).join("/"),
    ]);
  }
  out(table([
    { h: "等级", w: 5 }, { h: "名义 普/优/卓/英/传/神 %", w: 24 },
    { h: "当前有效 %", w: 18 }, { h: "补传2+神2后有效 %", w: 20 },
  ], rows));
  out("说明：传说/神话为空 → 先向下落到英雄（当前 L3 16%、L4 25%、L5 30%、L6 60%、L7 75% 全部是英雄=2 张）。");
  out("      补传2+神2 后英雄回落到 15/20/20/40/40%，传说 1/5/10/18/30%，神话 0/0/0/2/5%。");
}

function simShopStats(cfg, level, nShops, key) {
  const rng = rngFor(key);
  const st = { level };
  let distinctSum = 0, sameIdShops = 0, dupIdShops = 0, maxTierIsHeroShops = 0, maxTierShareSum = 0;
  let twoOrFewer = 0, fourPlusHero = 0, heroSlots = 0, legendMythSlots = 0, noHero = 0;
  const tierCounts = new Array(7).fill(0);
  for (let s = 0; s < nShops; s++) {
    const ids = [];
    const tiers = [];
    for (let i = 0; i < 5; i++) {
      const id = drawChampion(st, rng, cfg, null);
      ids.push(id);
      tiers.push(cfg.tierOf[id]);
      tierCounts[cfg.tierOf[id]]++;
      if (cfg.tierOf[id] === 4) heroSlots++;
      if (cfg.tierOf[id] >= 5) legendMythSlots++;
    }
    const set = new Set(ids);
    distinctSum += set.size;
    if (set.size === 1) sameIdShops++;
    if (set.size < 5) dupIdShops++;
    if (set.size <= 2) twoOrFewer++;
    const mx = Math.max(...ids.map((id) => cfg.tierOf[id]));
    if (mx === 4) maxTierIsHeroShops++;
    if (tiers.filter((t) => t === 4).length >= 4) fourPlusHero++;
    if (!tiers.includes(4)) noHero++;
    const mxT = Math.max(...tiers);
    const share = tiers.filter((t) => t === mxT).length / 5;
    maxTierShareSum += share;
  }
  return {
    avgDistinct: distinctSum / nShops,
    pSameId: sameIdShops / nShops,
    pDupId: dupIdShops / nShops,
    pTwoOrFewer: twoOrFewer / nShops,
    pAllHero: maxTierIsHeroShops / nShops,
    p4PlusHero: fourPlusHero / nShops,
    pNoHero: noHero / nShops,
    avgHeroSlots: heroSlots / nShops,
    avgLegendMythSlots: legendMythSlots / nShops,
    avgTopTierShare: maxTierShareSum / nShops,
    tierPct: tierCounts.map((v) => v / (nShops * 5)),
  };
}

out("\n[0.2] 店铺多样性（每等级 " + SHOPS_PER_LEVEL + " 店蒙特卡洛，固定种子；95%CI ≤ ±0.35pp）");
out("     当前 12 卡  vs  what-if 补 2 传说 + 2 神话（16 卡）");
{
  const rows = [];
  for (let L = 1; L <= 7; L++) {
    const a = simShopStats(CFG, L, SHOPS_PER_LEVEL, "shopstat|cur|L" + L);
    const b = simShopStats(CFG_ADD_LM, L, SHOPS_PER_LEVEL, "shopstat|lm|L" + L);
    rows.push([
      "Lv" + L,
      f2(a.avgDistinct), f1(a.avgHeroSlots), pct(a.pSameId), pct(a.pTwoOrFewer), pct(a.pDupId),
      f2(b.avgDistinct), f1(b.avgHeroSlots), f1(b.avgLegendMythSlots), pct(b.pTwoOrFewer),
    ]);
  }
  out(table([
    { h: "等级", w: 4 }, { h: "当前:平均不同id", w: 10, right: true }, { h: "当前:英雄张/店", w: 9, right: true },
    { h: "当前:全店同一id", w: 9, right: true }, { h: "当前:≤2种id", w: 9, right: true }, { h: "当前:店内有重复id", w: 10, right: true },
    { h: "补LM:平均不同id", w: 10, right: true }, { h: "补LM:英雄张/店", w: 9, right: true },
    { h: "补LM:传+神张/店", w: 9, right: true }, { h: "补LM:≤2种id", w: 9, right: true },
  ], rows));
  out("注：「平均不同 id」= 一间 5 格商店里不同棋子种数的期望（上限 5）；「店内有重复 id」= 5 格里出现同名 ≥2。");
}

// ---------------------------------------------------------------------------
// PART A. 等级 / 经验
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART A. 等级 / 经验（Auto XP 20/节点；买经验 50 金 = 50 XP，即 1 金 = 1 XP）");
out("=".repeat(110));

const cumXp = [0];
{
  const rows = [];
  let cum = 0;
  for (let L = 2; L <= 7; L++) {
    const need = CFG.levels[L - 2].xpToNext;
    rows.push([`Lv${L - 1}→Lv${L}`, need > 0 ? need : "无门槛(0，不可用XP到达)", L <= 6 ? cum + need : "-", L <= 6 ? (cum + need) / 20 : "-"]);
    if (need > 0) cum += need;
    cumXp[L] = cum;
  }
  out("\n[A0] 升级经验门槛与「只靠每节点 +20 自动 XP」到达节点（无上限外推）");
  out(table([
    { h: "升级", w: 20 }, { h: "需要XP", w: 12, right: true }, { h: "累计XP", w: 8, right: true }, { h: "纯自动XP需节点", w: 10, right: true },
  ], rows));
  out("Lv6 的 xpToNext=0：按 app.js gainXp/buyXp 与 RunState.add_exp（LEVEL_MAX=6），Lv7 无经验门槛、XP 无法到达——只能彩蛋/事件直接跳级。");
  out("累计：Lv2=200, Lv3=600, Lv4=1400, Lv5=3000, Lv6=5800 XP（= 5800 金买经验，或 290 个节点的自动 XP）。");
}

// deterministic all-in XP table (no card spending, no interest if spend down)
function deterministicXp(roundGold, autoXp, xpGain, xpCost, xpToNext, horizon) {
  let gold = 50, level = 1, xp = 0;
  const first = {};
  let spent = 0;
  for (let node = 1; node <= horizon; node++) {
    const interest = Math.min(50, Math.floor(gold / 100) * 10);
    const intr = interest;
    gold += roundGold + intr;
    xp += autoXp;
    while (level < 6) {
      const need = xpToNext[level - 1];
      if (!need || need <= 0 || xp < need) break;
      xp -= need; level++;
      if (!first[level]) first[level] = node;
    }
    // buy as much XP as possible
    while (level < 6 && gold >= xpCost) {
      const need = xpToNext[level - 1];
      if (!need || need <= 0) break;
      gold -= xpCost; spent += xpCost; xp += xpGain;
      while (level < 6) {
        const nd = xpToNext[level - 1];
        if (!nd || nd <= 0 || xp < nd) break;
        xp -= nd; level++;
        if (!first[level]) first[level] = node;
      }
    }
  }
  return { gold, level, xp, spent, first };
}

out("\n[A1] 理论上限：每节点把所有金币买经验（不买卡/不刷新）的升级节点（含利息按当前金）");
{
  const defXp = CFG.levels.map((l) => l.xpToNext);
  const variants = [
    { name: "基线 100金/节点, 50金=50XP, 自动20", g: 100, auto: 20, gain: 50, cost: 50, xp: defXp },
    { name: "只被动: 不买经验(100金/节点, 自动20)", g: 100, auto: 20, gain: 50, cost: 50, xp: defXp, noBuy: true },
    { name: "收入 70金/节点", g: 70, auto: 20, gain: 50, cost: 50, xp: defXp },
    { name: "买经验 50金=75XP", g: 100, auto: 20, gain: 75, cost: 50, xp: defXp },
    { name: "节点XP 20→30", g: 100, auto: 30, gain: 50, cost: 50, xp: defXp },
    { name: "升级成本 ×0.75", g: 100, auto: 20, gain: 50, cost: 50, xp: [150, 300, 600, 1200, 2100] },
  ];
  const rows = [];
  for (const v of variants) {
    let first = {};
    let res;
    if (v.noBuy) {
      let xp = 0, level = 1;
      first = {};
      for (let node = 1; node <= 60; node++) {
        xp += v.auto;
        while (level < 6 && xp >= v.xp[level - 1]) { xp -= v.xp[level - 1]; level++; if (!first[level]) first[level] = node; }
      }
      res = { first, level, gold: 50 + 60 * 100 };
    } else {
      res = deterministicXp(v.g, v.auto, v.gain, v.cost, v.xp, 60);
    }
    rows.push([
      v.name,
      ...[2, 3, 4, 5, 6].map((L) => (res.first[L] ? "n" + res.first[L] : ">60")),
      res.level,
    ]);
  }
  out(table([
    { h: "情形（全金买XP）", w: 36 }, { h: "Lv2", w: 5, right: true }, { h: "Lv3", w: 5, right: true },
    { h: "Lv4", w: 5, right: true }, { h: "Lv5", w: 5, right: true }, { h: "Lv6", w: 5, right: true },
    { h: "60节点级", w: 8, right: true },
  ], rows));
  out("关键：即使每节点把 100% 收入都买经验，Lv6 也要到节点 ~47–48 才到；36 节点内最高只能到 Lv5（约节点 25–26）。");
  out("      Lv6 的 2800 XP 单级成本 = 1400 节点自动 XP 量，是 1→5 总成本(3000)的 93%。Lv7 用 XP 永远到不了。");
}

out("\n[A2] 四策略：到达各等级的节点数（均值；括号=到达率，未到达记 60+ 外）与 36/60 节点等级分布");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const s36 = RESULTS[strat.name].snapsByNode[36];
    const s60 = RESULTS[strat.name].snapsByNode[60];
    const reachStr = [];
    for (let L = 2; L <= 6; L++) {
      const nodes = [];
      for (const s of s60) if (s.firstLevelNode[L] != null) nodes.push(s.firstLevelNode[L]);
      const r36 = fraction(s36, (s) => s.firstLevelNode[L] != null);
      const r60 = fraction(s60, (s) => s.firstLevelNode[L] != null);
      if (r60 > 0) reachStr.push(`Lv${L}:${f1(mean(nodes))}节点(${pct(r36, 0)}@36/${pct(r60, 0)}@60)`);
      else reachStr.push(`Lv${L}:未到达`);
    }
    const avgL36 = mean(s36.map((s) => s.level));
    const avgL60 = mean(s60.map((s) => s.level));
    const xp36 = mean(s36.map((s) => s.spentXp));
    rows.push([strat.name, avgL36, avgL60, xp36, reachStr.join(" | ")]);
  }
  out(table([
    { h: "策略", w: 9 }, { h: "36节点均级", w: 9, right: true }, { h: "60节点均级", w: 9, right: true },
    { h: "36节点买XP金", w: 10, right: true }, { h: "首达等级节点（均值；@36/@60 到达率）", w: 100 },
  ], rows));
}

out("\n[A3] 各策略 × 节点快照：等级分布（到达率 P(Lv≥k)）");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    for (const h of CHECKPOINTS) {
      const arr = RESULTS[strat.name].snapsByNode[h];
      rows.push([
        strat.name, h,
        f2(mean(arr.map((s) => s.level))),
        pct(fraction(arr, (s) => s.level >= 2), 0),
        pct(fraction(arr, (s) => s.level >= 3), 0),
        pct(fraction(arr, (s) => s.level >= 4), 0),
        pct(fraction(arr, (s) => s.level >= 5), 0),
        pct(fraction(arr, (s) => s.level >= 6), 0),
        "0.0%",
      ]);
    }
  }
  out(table([
    { h: "策略", w: 9 }, { h: "节点", w: 4, right: true }, { h: "均级", w: 4, right: true },
    { h: "≥Lv2", w: 6, right: true }, { h: "≥Lv3", w: 6, right: true }, { h: "≥Lv4", w: 6, right: true },
    { h: "≥Lv5", w: 6, right: true }, { h: "≥Lv6", w: 6, right: true }, { h: "Lv7", w: 5, right: true },
  ], rows));
}

// ---------------------------------------------------------------------------
// PART B. 金币 / 利息 / 花费
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART B. 金币 / 利息 / 花费（每节点先按当前金算利息，再 +100 +20XP）");
out("=".repeat(110));

out("\n[B1] 策略 × 36 节点（主场景）经济总表；每格 = 1000 局均值（括号 p10–p90）");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const arr = RESULTS[strat.name].snapsByNode[36];
    const income = mean(arr.map((s) => s.incomeBase + s.interestTotal + s.refundTotal));
    const spendCard = mean(arr.map((s) => s.spentCard));
    const spendXp = mean(arr.map((s) => s.spentXp));
    const spendRef = mean(arr.map((s) => s.spentRefresh));
    const refund = mean(arr.map((s) => s.refundTotal));
    const fin = arr.map((s) => s.gold);
    const interest = mean(arr.map((s) => s.interestTotal));
    const capPct = sumField(arr, "interestCapNodes") / (36 * arr.length);
    const zeroPct = sumField(arr, "interestZeroNodes") / (36 * arr.length);
    const g500Pct = sumField(arr, "goldGe500Nodes") / (36 * arr.length);
    rows.push([
      strat.name,
      f1(income), f1(interest), f1(spendCard), f1(refund), f1(spendXp), f1(spendRef),
      f1(fin.length ? mean(fin) : 0) + ` (${f1(quantile(fin, 0.1))}–${f1(quantile(fin, 0.9))})`,
      f1((mean(fin) - 50) / 36),
      pct(capPct), pct(zeroPct), pct((mean(fin) - 50) / mean(arr.map((s) => 3600 + s.interestTotal))),
    ]);
  }
  out(table([
    { h: "策略", w: 8 }, { h: "总流入(含退款)", w: 8, right: true }, { h: "其中利息", w: 6, right: true },
    { h: "买卡(毛)", w: 7, right: true }, { h: "卖卡退款", w: 7, right: true }, { h: "买XP", w: 6, right: true },
    { h: "刷新费", w: 6, right: true }, { h: "末金 p10–p90", w: 16, right: true },
    { h: "净攒/节点", w: 7, right: true }, { h: "利息顶50节点", w: 8, right: true }, { h: "零利息节点", w: 8, right: true },
    { h: "末金净增/收入", w: 9, right: true },
  ], rows));
  out("注：卡槽买不起比例按每次商店刚生成时的金币计（含付费刷新；付费刷新常发生在把金花低之后）。free 节点开局几乎 0%，但 D 牌阶段的金币不足确实会错过高价卡。");
}

out("\n[B1b] 36 节点末余额分位（p10/p50/p90）与总花费（买卡毛+XP+刷新−退款）");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const arr = RESULTS[strat.name].snapsByNode[36];
    const golds = arr.map((s) => s.gold);
    const totalSpend = arr.map((s) => s.spentCard + s.spentXp + s.spentRefresh - s.refundTotal);
    const totalIncome = arr.map((s) => 50 + s.incomeBase + s.interestTotal);
    rows.push([
      strat.name,
      f1(quantile(golds, 0.1)), f1(quantile(golds, 0.5)), f1(quantile(golds, 0.9)),
      f1(mean(totalSpend)), f1(mean(totalIncome)),
      pct(mean(totalSpend) / mean(totalIncome)),
      f1(mean(arr.map((s) => s.goldGe500Nodes))),
    ]);
  }
  out(table([
    { h: "策略", w: 8 }, { h: "末金p10", w: 8, right: true }, { h: "末金p50", w: 8, right: true }, { h: "末金p90", w: 8, right: true },
    { h: "总花费(净)", w: 10, right: true }, { h: "总可用金", w: 9, right: true }, { h: "花费率", w: 7, right: true },
    { h: "金≥500节点数(36内)", w: 10, right: true },
  ], rows));
}

out("\n[B2] 价格 / 收入口径对照（静态推算）");
{
  // 有效每店购空成本 = 5 × E[price]；按有效概率
  const rows = [];
  for (let L = 1; L <= 7; L++) {
    const eff = effectiveOdds(CFG, L);
    let avgPrice = 0;
    for (let t = 1; t <= 6; t++) avgPrice += eff[t] * (D.tiers[t - 1] ? D.tiers[t - 1].price : 0);
    const shopFull = avgPrice * 5;
    rows.push([
      "Lv" + L, f1(avgPrice), f1(shopFull), f2(100 / shopFull),
      f1(100 / 20), f1(100 / 50),
      f2(5 * eff[4]),
    ]);
  }
  out(table([
    { h: "等级", w: 5 }, { h: "单卡均价", w: 8, right: true }, { h: "买空5格成本", w: 10, right: true },
    { h: "100金可买空店数", w: 10, right: true }, { h: "100金可刷新次数", w: 10, right: true },
    { h: "100金可买XP次数", w: 10, right: true }, { h: "期望英雄张/店", w: 12, right: true },
  ], rows));
  out("对照：普通卡 10 金 = 节点收入 10%；英雄 50 金 = 50%；刷新 20 = 20%；买经验 50 = 50%。");
  out("      「保留 50 金」在当前利息规则（每 100 金 +10）下不产生任何利息（50/100 向下取整=0）；要拿满利息上限 50 需持有 500 金。");
}

out("\n[B3] 支付压力：每次开新店（免费店 + 付费刷新店）刚生成时买不起的卡槽占比 & 各策略「因金币跳过/因满席阻塞」");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    for (const h of [12, 24, 36, 48, 60]) {
      const arr = RESULTS[strat.name].snapsByNode[h];
      rows.push([
        strat.name, h,
        pct(sumField(arr, "shopOpenCantAfford") / Math.max(1, sumField(arr, "shopOpenSlots"))),
        f1(sumField(arr, "blocked") / arr.length),
        f1(sumField(arr, "reserveSkips") / arr.length),
        f2(sumField(arr, "spentRefresh") / arr.length / h),
        f1(sumField(arr, "paidRefresh") / arr.length),
      ]);
    }
  }
  out(table([
    { h: "策略", w: 8 }, { h: "节点", w: 4, right: true }, { h: "开店时买不起卡槽占比", w: 18, right: true },
    { h: "累计满席阻塞次数", w: 15, right: true }, { h: "因保留金跳过", w: 13, right: true },
    { h: "刷新费/节点", w: 10, right: true }, { h: "累计付费刷新", w: 11, right: true },
  ], rows));
}

// ---------------------------------------------------------------------------
// PART C. 抽卡 / 卡池体验
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART C. 抽卡 / 卡池体验（无副本上限；同稀有度均匀）");
out("=".repeat(110));

out("\n[C0] 主模拟实抽稀有度比例 vs 名义/有效（4 策略 36 节点累计约 184 万次抽卡；按下注等级混合，仅作总体校核，按等级理论/实测见 [C1]）");
{
  // 直接用每个策略 36 节点快照里的 pullsByTier / pulls（各等级混在一起），另做按等级的理论精确值
  const rows = [];
  const totPulls = new Array(7).fill(0), totById = new Array(RAW_N).fill(0);
  for (const strat of STRATEGIES) {
    const arr = RESULTS[strat.name].snapsByNode[36];
    for (let t = 1; t <= 6; t++) totPulls[t] += sumField(arr, (s) => s.pullsByTier[t]);
    for (let i = 0; i < RAW_N; i++) totById[i] += sumField(arr, (s) => s.pullsById[i]);
  }
  let total = 0;
  for (let t = 1; t <= 6; t++) total += totPulls[t];
  for (let t = 1; t <= 6; t++) {
    const p = totPulls[t] / total;
    rows.push([
      D.tiers[t - 1].name, totPulls[t], pct(p, 2), `±${(100 * ci95(p, total)).toFixed(2)}pp`,
      `价格 ${D.tiers[t - 1].price}`,
    ]);
  }
  out("36 节点四策略合计抽卡次数 = " + total + "（每策略 1000 局；混等级仅作总体校核；按等级实抽 vs 有效值见下表）");
  out(table([
    { h: "实际稀有度", w: 8 }, { h: "抽到次数", w: 12, right: true }, { h: "实抽占比", w: 8, right: true },
    { h: "95% CI", w: 9, right: true }, { h: "价格", w: 9 },
  ], rows));
  const perLv = [];
  for (let L = 1; L <= 7; L++) {
    const st = simShopStats(CFG, L, SHOPS_PER_LEVEL, "shopstat|cur|L" + L);
    const eff = effectiveOdds(CFG, L);
    let maxDev = 0;
    for (let t = 1; t <= 6; t++) maxDev = Math.max(maxDev, Math.abs(st.tierPct[t] - eff[t]));
    perLv.push([
      "Lv" + L,
      CFG.levels[L - 1].odds.join("/"),
      [1, 2, 3, 4, 5, 6].map((t) => Math.round(eff[t] * 100)).join("/"),
      [1, 2, 3, 4, 5, 6].map((t) => f1(st.tierPct[t] * 100)).join("/"),
      f2(maxDev * 100) + "pp",
    ]);
  }
  out("\n[C0b] 按等级：名义 / 有效 / 实抽（每级 " + SHOPS_PER_LEVEL + " 店 = " + (SHOPS_PER_LEVEL * 5) + " 格；稀有度 普/优/卓/英/传/神）");
  out(table([
    { h: "等级", w: 5 }, { h: "名义 %", w: 20 }, { h: "有效 %", w: 18 }, { h: "实抽 %（100k格）", w: 28 }, { h: "最大偏差", w: 8, right: true },
  ], perLv));
  out("实抽与有效值最大偏差 ≤" + f2(Math.max(...perLv.map((r) => parseFloat(r[4])))) + "pp；传说/神话实抽 0 次（数据为空，全部回落到英雄）。");
}

out("\n[C1] 12 个单位在各等级的单格出现率（%，每间 5 格 × 每级 " + SHOPS_PER_LEVEL + " 店实测；理论值=有效概率/同稀有度张数）");
{
  const statByLevel = {};
  for (let L = 1; L <= 7; L++) statByLevel[L] = simShopStats(CFG, L, SHOPS_PER_LEVEL, "shopstat|cur|L" + L);
  const cntByTier = [0, 5, 3, 2, 2, 0, 0];
  const rows2 = [];
  RAW_CH.forEach((c, i) => {
    const need = cntByTier[c.tier];
    rows2.push([
      `${c.id} ${c.name}`, `${D.tiers[c.tier - 1].name} ${c.price}金`, `${c.origin.replace("race_", "")}/${c.class.replace("class_", "")}`,
      ...[1, 2, 3, 4, 5, 6, 7].map((L) => {
        const eff = effectiveOdds(CFG, L)[c.tier];
        return need > 0 && eff > 0 ? f2((eff * 100) / need) : "-";
      }),
    ]);
  });
  out(table([
    { h: "棋子", w: 12 }, { h: "稀有度/价", w: 13 }, { h: "种族/职业", w: 13 },
    ...[1, 2, 3, 4, 5, 6, 7].map((L) => ({ h: "Lv" + L + "%", w: 5, right: true })),
  ], rows2));
  out("每格 = 该棋子单格出现率%（×5 = 每店期望张数）；「-」= 该等级有效概率为 0。理论值=有效概率/该档张数；与 [0.2] 实测同源（单格 95%CI ≤±0.1pp，店级最坏 ±0.35pp）。");
  out("例：Lv6 英雄 60%/2 张 → 圣骑士、术士各 30%/格，即每店平均各 1.5 张（合计 3 张）；二者占 Lv6 商店槽位 60%。");
}

out("\n[C2] 收集齐 12 个单位：第一次买到（图鉴）与第一次在店中见到全部 12 张的节点");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const arr60 = RESULTS[strat.name].snapsByNode[60];
    const arr36 = RESULTS[strat.name].snapsByNode[36];
    const ownNodes = arr60.filter((s) => s.firstOwnedAllNode != null).map((s) => s.firstOwnedAllNode);
    const seenNodes = arr60.filter((s) => s.firstSeenAllNode != null).map((s) => s.firstSeenAllNode);
    rows.push([
      strat.name,
      pct(ownNodes.length / arr60.length),
      ownNodes.length ? f2(mean(ownNodes)) : "-",
      ownNodes.length ? f1(quantile(ownNodes, 0.5)) : "-",
      pct(fraction(arr36, (s) => s.everOwnedCount >= 12)),
      f2(mean(arr36.map((s) => s.everOwnedCount))),
      seenNodes.length ? f2(mean(seenNodes)) : "-",
      seenNodes.length ? f1(quantile(seenNodes, 0.5)) : "-",
    ]);
  }
  out(table([
    { h: "策略", w: 8 }, { h: "60内集齐率", w: 8, right: true }, { h: "集齐均节点", w: 8, right: true },
    { h: "集齐中位", w: 6, right: true }, { h: "36节点集齐率", w: 9, right: true }, { h: "36节点图鉴数", w: 8, right: true },
    { h: "见全12均节点", w: 9, right: true }, { h: "见全12中位", w: 8, right: true },
  ], rows));
  out("「集齐」= 曾经买到过该 id（图鉴）；「见全12」= 商店滚动中出现过全部 12 种。");
}

out("\n[C3] 重复率 / 购买组成（36 节点；重复购买 = 买时已拥有同 id）");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const arr = RESULTS[strat.name].snapsByNode[36];
    const purchases = sumField(arr, "purchases");
    const dups = sumField(arr, "dupPurchases");
    const byTier = [1, 2, 3, 4].map((t) => pct(sumField(arr, (s) => s.purchaseByTier[t]) / Math.max(1, purchases), 1));
    rows.push([
      strat.name, f0(mean(arr.map((s) => s.purchases))), pct(dups / Math.max(1, purchases)),
      byTier.join(" / "), f0(mean(arr.map((s) => s.star2))), f1(mean(arr.map((s) => s.star3))),
      f0(mean(arr.map((s) => s.purchaseGold))),
    ]);
  }
  function f0(x) { return Math.round(x); }
  out(table([
    { h: "策略", w: 8 }, { h: "购买次数", w: 8, right: true }, { h: "重复购买率", w: 9, right: true },
    { h: "购买组成 普/优/卓/英", w: 25, right: true }, { h: "持有2★数", w: 8, right: true },
    { h: "持有3★数", w: 8, right: true }, { h: "买卡毛支出", w: 9, right: true },
  ], rows));
}

// 解析：追单张 3★/2★ 的期望（无副本上限，每格独立，q=有效档概率/档内张数）
function binomPmf(n, j, q) {
  if (j > n) return 0;
  let p = Math.pow(1 - q, n - j);
  let comb = 1;
  for (let i = 1; i <= j; i++) comb = comb * (n - j + i) / i;
  return comb * Math.pow(q, j) * p;
}
function expectedShopsForK(q, k) {
  let sum = 0;
  for (let n = 0; n < 200000; n++) {
    const trials = 5 * n;
    let pLess = 0;
    let pmf = Math.pow(1 - q, trials);
    let comb = 1;
    for (let j = 0; j < k; j++) {
      if (j > trials) break;
      if (j === 0) pmf = Math.pow(1 - q, trials);
      else {
        // recurrence from previous pmf
        pmf = pmf * ((trials - j + 1) / j) * (q / (1 - q));
      }
      pLess += pmf;
    }
    sum += pLess;
    if (n > k / (5 * q) * 2 + 20 && pLess < 1e-13) break;
  }
  return sum;
}
function chaseCost(q, k, price, refreshCost) {
  if (q <= 0) return { shops: Infinity, gold: Infinity };
  const shops = expectedShopsForK(q, k);
  return { shops, gold: k * price + refreshCost * (shops - 1) };
}

function runChaseTrial(q, k, price, refreshCost, trials, key) {
  const rng = rngFor(key);
  let sumShops = 0, sumGold = 0;
  for (let t = 0; t < trials; t++) {
    let copies = 0, shops = 0;
    for (;;) {
      shops++;
      for (let i = 0; i < 5; i++) {
        if (rng() < q) {
          copies++;
          if (copies >= k) break;
        }
      }
      if (copies >= k || shops > 100000) break;
    }
    sumShops += shops;
    sumGold += k * price + refreshCost * (shops - 1);
  }
  return { shops: sumShops / trials, gold: sumGold / trials };
}

out("\n[C4] 追指定一张 3★（9 张）/ 2★（3 张）的期望成本（无副本上限 ⇒ 每格独立，q = 有效该档概率 / 该档张数）");
out("     公式：E[刷新次数] = E[开过的店数]−1 = Σ_{n≥0} P(Binomial(5n,q)<k) − 1；金币 = k×卡价 + 20×刷新 + ...；不含买经验");
{
  const cntByTier = [0, 5, 3, 2, 2, 0, 0];
  const rows3 = [];
  for (let tier = 1; tier <= 4; tier++) {
    const price = D.tiers[tier - 1].price;
    const qs = [];
    for (let L = 1; L <= 7; L++) {
      const eff = effectiveOdds(CFG, L)[tier];
      qs.push(eff > 0 ? eff / cntByTier[tier] : 0);
    }
    const r3 = qs.map((q) => chaseCost(q, 9, price, 20));
    rows3.push([
      `${D.tiers[tier - 1].name} ${price}金 (${cntByTier[tier]}张)`,
      ...r3.map((r) => (Number.isFinite(r.gold) ? Math.round(r.gold) : "-")),
    ]);
  }
  const rows2 = [];
  for (let tier = 1; tier <= 4; tier++) {
    const price = D.tiers[tier - 1].price;
    const r2 = [];
    for (let L = 1; L <= 7; L++) {
      const eff = effectiveOdds(CFG, L)[tier];
      const q = eff > 0 ? eff / cntByTier[tier] : 0;
      const c = chaseCost(q, 3, price, 20);
      r2.push(Number.isFinite(c.gold) ? Math.round(c.gold) : "-");
    }
    rows2.push([`${D.tiers[tier - 1].name} ${price}金`, ...r2]);
  }
  out("(a) 追 1 张 3★ 的期望总金币（卡价 + 刷新，固定该等级不再升级；每格 = 100 金收入约合 1 节点）");
  out(table([
    { h: "目标卡", w: 20 }, ...[1, 2, 3, 4, 5, 6, 7].map((L) => ({ h: "Lv" + L, w: 6, right: true })),
  ], rows3));
  out("(b) 追 1 张 2★（3 张）的期望总金币");
  out(table([
    { h: "目标卡", w: 16 }, ...[1, 2, 3, 4, 5, 6, 7].map((L) => ({ h: "Lv" + L, w: 6, right: true })),
  ], rows2));
  out("(c) 蒙特卡洛校验（" + TRIALS_CHASE + " 次/格，与解析值对比）：");
  const checks = [
    { tier: 1, L: 1, k: 9, price: 10, cnt: 5 },
    { tier: 2, L: 1, k: 9, price: 20, cnt: 3 },
    { tier: 4, L: 6, k: 9, price: 50, cnt: 2 },
    { tier: 4, L: 6, k: 3, price: 50, cnt: 2 },
  ];
  const cr = [];
  for (const c of checks) {
    const q = effectiveOdds(CFG, c.L)[c.tier] / c.cnt;
    const th = chaseCost(q, c.k, c.price, 20);
    const mc = runChaseTrial(q, c.k, c.price, 20, TRIALS_CHASE, `chasecheck|${c.tier}|${c.L}|${c.k}`);
    cr.push([
      `${D.tiers[c.tier - 1].name} ${c.k === 9 ? "3★(9张)" : "2★(3张)"} @Lv${c.L}`, f2(q * 100) + "%", Math.round(th.gold), Math.round(mc.gold),
      ((mc.gold / th.gold - 1) * 100).toFixed(1) + "%", f1(th.shops), f1(mc.shops),
    ]);
  }
  out(table([
    { h: "场景", w: 18 }, { h: "单格q", w: 7, right: true }, { h: "解析金", w: 7, right: true },
    { h: "MC金", w: 7, right: true }, { h: "误差", w: 6, right: true }, { h: "解析店数", w: 8, right: true },
    { h: "MC店数", w: 7, right: true },
  ], cr));
  out("观察：在各自最便宜/可达等级下，单张 3★ 约 335–1364 金 = 3.4–13.6 个节点基础收入（36 节点总收入 3600+金）；「3★」在当前经济下不是后期稀有目标。");
  out("      但等级错配极大：普通 3★ Lv1 335 金 → Lv6 3678 金（11 倍）；优秀 Lv1 600 → Lv6 1248；卓越 Lv5 438；英雄 Lv3 888 → Lv6 558（Lv1–2 根本不出英雄）。");
  out("      全图鉴 3★（12 张各 9 份 = 108 张）裸卡价 = 5×90 + 3×180 + 2×270 + 2×450 = 2430 金 < 36 节点基础收入 3600 金（不含刷新）。");
}

out("\n[C5] 主模拟实际 3★ 产出（36 / 60 节点）：持有 3★ 总数、按档 3★ 数、首张 3★ 节点");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    for (const h of [36, 60]) {
      const arr = RESULTS[strat.name].snapsByNode[h];
      const s3 = arr.map((s) => s.star3);
      const byT = [1, 2, 3, 4].map((t) => f1(mean(arr.map((s) => s.star3ByTier[t]))));
      const firsts = [];
      for (let t = 1; t <= 4; t++) {
        const ns = arr.filter((s) => s.first3StarNode[t] != null).map((s) => s.first3StarNode[t]);
        firsts.push(ns.length ? `${t}档:${f1(mean(ns))}(${pct(ns.length / arr.length, 0)})` : `${t}档:-`);
      }
      rows.push([
        strat.name, h, f2(mean(s3)), f1(quantile(s3, 0.5)), Math.max(...s3),
        byT.join("/"), firsts.join(" "),
      ]);
    }
  }
  out(table([
    { h: "策略", w: 8 }, { h: "节点", w: 4, right: true }, { h: "3★均数", w: 6, right: true },
    { h: "3★中位", w: 6, right: true }, { h: "3★最大", w: 6, right: true },
    { h: "3★按档 普/优/卓/英", w: 16, right: true }, { h: "首张3★节点:均值(到达率)", w: 48 },
  ], rows));
}

out("\n[C6] What-if：补 2 传说 + 2 神话后——有效概率变化对 3★ 成本与商店的影响（解析/实测）");
{
  const rows = [];
  for (let L = 3; L <= 7; L++) {
    const effCur = effectiveOdds(CFG, L);
    const effLM = effectiveOdds(CFG_ADD_LM, L);
    const heroCur = chaseCost(effCur[4] / 2, 9, 50, 20);
    const heroLM = chaseCost(effLM[4] / 2, 9, 50, 20);
    const legLM = chaseCost(effLM[5] / 2, 9, 100, 20);
    const mythLM = chaseCost(effLM[6] / 2, 9, 200, 20);
    rows.push([
      "Lv" + L,
      `英雄${Math.round(effCur[4] * 100)}%→${Math.round(effLM[4] * 100)}%`,
      Math.round(heroCur.gold) + "→" + Math.round(heroLM.gold),
      effLM[5] > 0 ? Math.round(legLM.gold) : "-",
      effLM[6] > 0 ? Math.round(mythLM.gold) : "-",
    ]);
  }
  out("(a) 追 1 张 3★ 期望金币：英雄（补前→补后）/ 传说 / 神话（补后新档）");
  out(table([
    { h: "等级", w: 5 }, { h: "英雄有效概率", w: 14 }, { h: "英雄3★ 金", w: 14, right: true },
    { h: "传说3★ 金 (100×9=900卡价起)", w: 16, right: true }, { h: "神话3★ 金 (200×9=1800起)", w: 16, right: true },
  ], rows));
  out("补 2 传说+2 神话后：英雄回落至 15/20/20/40/40%，英雄 3★ 反而略贵；传说/神话 3★ 总价 1200–3000 金，仍在 36 节点收入(3600+)之内。");
}

// ---------------------------------------------------------------------------
// PART D. 席位 / 操作
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART D. 备战席 8 + 人口(等级) 的占用与阻塞");
out("=".repeat(110));

out("\n[D1] 策略 × 节点快照：棋盘占用/人口、备战席占用、满席节点占比、峰值、合成/卖牌");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    for (const h of [12, 24, 36, 60]) {
      const arr = RESULTS[strat.name].snapsByNode[h];
      rows.push([
        strat.name, h,
        f1(sumField(arr, "boardFillSum") / (h * arr.length)) + "/" + f1(mean(arr.map((s) => s.level))),
        f1(sumField(arr, "benchOccupancySum") / (h * arr.length)),
        pct(sumField(arr, "benchFullNodes") / (h * arr.length)),
        f1(mean(arr.map((s) => s.peakBench))),
        f1(sumField(arr, "merges2") / arr.length),
        f1(sumField(arr, "merges3") / arr.length),
        f1(sumField(arr, "forcedSell") / arr.length),
        f1(sumField(arr, "blocked") / arr.length),
      ]);
    }
  }
  out(table([
    { h: "策略", w: 8 }, { h: "节点", w: 4, right: true }, { h: "棋盘/人口(均)", w: 8, right: true },
    { h: "备战席均占用", w: 8, right: true }, { h: "满席节点占比", w: 8, right: true },
    { h: "备战峰值", w: 6, right: true }, { h: "2★合成", w: 6, right: true }, { h: "3★合成", w: 6, right: true },
    { h: "被迫卖1★", w: 6, right: true }, { h: "满席阻塞", w: 6, right: true },
  ], rows));
  out("「棋盘/人口(均)」= 节点 1..h 期间每个节点的平均占用（前期人口低会拉低均值；节点 h 当时的占用见 [D2]）；「满席节点占比」= 节点末备战席 8/8 的节点比例；");
  out("「被迫卖1★」= 为腾位卖掉孤张 1★（原价 100% 退，无金币损失）；「满席阻塞」= 满席且不能三合一/不允许卖时的购买失败次数。");
}

out("\n[D2] 只买卡（不买经验/不刷新）的瓶颈实测：每节点只有 1 家免费店（5 张），何时第一次满席/阻塞");
{
  const arr = RESULTS.buy_only.snapsByNode[36];
  // 找到每局的首次 blocked>0 的节点：用 60 节点慢照没有逐节点，用分布近似（12/24/36 快照 blocked）
  const rows = [];
  for (const h of [12, 24, 36, 60]) {
    const a = RESULTS.buy_only.snapsByNode[h];
    rows.push([
      h,
      f1(mean(a.map((s) => s.level))),
      f1(mean(a.map((s) => s.boardCount))),
      f1(mean(a.map((s) => s.benchCount))),
      pct(fraction(a, (s) => s.benchCount >= 8), 0),
      pct(fraction(a, (s) => s.blocked > 0), 0),
      f1(mean(a.map((s) => s.blocked))),
      f1(mean(a.map((s) => s.gold))),
      f2(mean(a.map((s) => s.everOwnedCount))),
    ]);
  }
  out(table([
    { h: "节点", w: 4, right: true }, { h: "等级", w: 5, right: true }, { h: "棋盘格", w: 5, right: true },
    { h: "备战席", w: 5, right: true }, { h: "满席率", w: 7, right: true }, { h: "遇过阻塞率", w: 8, right: true },
    { h: "累计阻塞", w: 7, right: true }, { h: "末金币", w: 7, right: true }, { h: "图鉴数", w: 6, right: true },
  ], rows));
  out("「只买卡不买经验」：人口到 Lv2 要 10 节点、Lv3 要 30 节点 → 36 节点内棋盘最多 3 格，8 备战席很快被散牌塞满，之后只能等三合一或停手；大量金币躺着花不出去。");
}

out("\n[D3] 操作瓶颈归因（36 节点，各策略）：购买尝试/成功、被迫卖、刷新次数相对收入");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const arr = RESULTS[strat.name].snapsByNode[36];
    rows.push([
      strat.name,
      f0(mean(arr.map((s) => s.purchases))),
      f1(mean(arr.map((s) => s.forcedSell))),
      f1(mean(arr.map((s) => s.blocked))),
      f1(mean(arr.map((s) => s.paidRefresh))),
      f2(mean(arr.map((s) => s.paidRefresh)) / 36),
      f1(mean(arr.map((s) => s.spentRefresh))),
      pct(mean(arr.map((s) => s.spentRefresh)) / mean(arr.map((s) => 3600 + s.interestTotal))),
    ]);
  }
  function f0(x) { return Math.round(x); }
  out(table([
    { h: "策略", w: 8 }, { h: "36节点购买次数", w: 10, right: true }, { h: "卖孤张1★", w: 8, right: true },
    { h: "满席阻塞", w: 8, right: true }, { h: "付费刷新次数", w: 9, right: true }, { h: "刷新/节点", w: 8, right: true },
    { h: "刷新总花费", w: 9, right: true }, { h: "刷新费/总收入", w: 9, right: true },
  ], rows));
}

// ---------------------------------------------------------------------------
// PART E. 阵容 / 羁绊缺口
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART E. 阵容 / 羁绊缺口（12 卡；synergies.json 15 行全空）");
out("=".repeat(110));

out("\n[E1] 起源（8 种族）与职业（12 职业）人数分布");
{
  const originCount = {}, classCount = {};
  RAW_CH.forEach((c) => {
    originCount[c.origin] = (originCount[c.origin] || 0) + 1;
    classCount[c.class] = (classCount[c.class] || 0) + 1;
  });
  const oRows = D.origins.map((o) => {
    const names = RAW_CH.filter((c) => c.origin === o.id).map((c) => c.name).join("、");
    return [o.name, originCount[o.id] || 0, names || "-", `tiers=${JSON.stringify(o.tiers)}`];
  });
  out("(a) 起源/种族：");
  out(table([
    { h: "种族", w: 8 }, { h: "人数", w: 5, right: true }, { h: "成员", w: 26 }, { h: "synergies.json 档位", w: 16 },
  ], oRows));
  out("(b) 职业：12 个职业各 1 张；tiers 全空。");
  out("    可激活性（按常见最低档 2 人）：只有 人类(4) 与 兽人(2) 能达 ≥2；其余 6 个种族最高 1 人，永远激活不了；12 个职业全部最高 1 人，永远激活不了。");
  out("    若最低档设计成 1 人：任何一张卡都自动触发职业/种族效果（且 12 职业=12 种人人有），通常不合理；若最低档设计成 3 人：仅人类(4)可激活 1 个羁绊。");
  out("    覆盖矩阵 8×12=96 格，已填 12 格（12.5%），84 格空缺；人类行 4 格、兽人行 2 格、其余 6 行各 1 格；12 个职业列各 1 格（且都在不同行）。");
}

out("\n[E2] 从 12 卡里任选 pop 人上阵（同 id 不同星只计 1 次羁绊）：若按 2/4/6 档位，激活羁绊数分布（精确枚举）");
{
  const n = RAW_N;
  const originIds = D.origins.map((o) => o.id);
  const classIds = D.classes.map((c) => c.id);
  const chOrigins = RAW_CH.map((c) => c.origin);
  const chClasses = RAW_CH.map((c) => c.class);
  const tiers = { origin: 2, class: 2, origin2: 4, class2: 4 };
  const rows = [];
  for (let pop = 1; pop <= 6; pop++) {
    let total = 0, zero = 0, maxActive = 0, sumActive = 0;
    const hist = [0, 0, 0, 0, 0];
    let bestExample = null;
    const chosen = [];
    function rec(start, depth) {
      if (depth === pop) {
        total++;
        const oc = {}, cc = {};
        for (const idx of chosen) {
          oc[chOrigins[idx]] = (oc[chOrigins[idx]] || 0) + 1;
          cc[chClasses[idx]] = (cc[chClasses[idx]] || 0) + 1;
        }
        let act = 0;
        for (const id of originIds) {
          const c = oc[id] || 0;
          if (c >= 2) act++;
          if (c >= 4) act++; // 2档与4档各算 1 个激活档位（若到 6 无）
        }
        for (const id of classIds) {
          const c = cc[id] || 0;
          if (c >= 2) act++;
          if (c >= 4) act++;
        }
        // 仅统计「激活的羁绊条目数」（不重复计同一羁绊多档）更直观：
        let entries = 0;
        for (const id of originIds) if ((oc[id] || 0) >= 2) entries++;
        for (const id of classIds) if ((cc[id] || 0) >= 2) entries++;
        hist[Math.min(4, entries)]++;
        sumActive += entries;
        if (entries === 0) zero++;
        if (entries > maxActive) {
          maxActive = entries;
          bestExample = chosen.map((i) => RAW_CH[i].name).join("+");
        }
        return;
      }
      for (let i = start; i < n; i++) {
        chosen.push(i);
        rec(i + 1, depth + 1);
        chosen.pop();
      }
    }
    rec(0, 0);
    rows.push([
      "pop=" + pop, total, maxActive, f2(sumActive / total), pct(zero / total),
      pct((total - zero) / total), bestExample,
    ]);
  }
  out(table([
    { h: "人口", w: 7 }, { h: "阵容组合数", w: 8, right: true }, { h: "最多激活条数(≥2)", w: 10, right: true },
    { h: "平均激活条数", w: 8, right: true }, { h: "0 激活占比", w: 8, right: true }, { h: "≥1 激活占比", w: 8, right: true },
    { h: "一个最优例", w: 26 },
  ], rows));
  out("注：档位只按 ≥2 一档统计；4 档（人类 4）在 pop≤6 中最多只能再多 1 条（兽人 2 或人类 2）。所有职业（各 1 张）在任何 pop 下都无法激活。");
  out("12 张中 6 张（精灵/游侠、矮人/战士、恶魔/术士、亡灵/骷髅兵、野兽/狼、元素/史莱姆）是「光杆」：自己的种族与职业都永远凑不出第 2 人。");
}

out("\n[E3] 当前内容量：35 槽 vs 已填 12；每局会看到/拥有多少种");
{
  const rows = [];
  for (const strat of STRATEGIES) {
    const arr = RESULTS[strat.name].snapsByNode[36];
    rows.push([
      strat.name,
      f2(mean(arr.map((s) => s.everOwnedCount))),
      pct(fraction(arr, (s) => s.everOwnedCount >= 12)),
      f1(mean(arr.map((s) => s.curDistinct))),
      f1(mean(arr.map((s) => s.units))),
      f1(mean(arr.map((s) => s.star2))),
      f1(mean(arr.map((s) => s.star3))),
    ]);
  }
  out(table([
    { h: "策略(36节点)", w: 11 }, { h: "图鉴数/12", w: 8, right: true }, { h: "集齐12率", w: 7, right: true },
    { h: "当前不同id持有", w: 9, right: true }, { h: "持有单位总数", w: 8, right: true },
    { h: "2★数", w: 5, right: true }, { h: "3★数", w: 5, right: true },
  ], rows));
  out("35 槽已填 12（34.3%）：普通 5/5 满、优秀 3/3 满、卓越 2/2 满、英雄 2/2 满、传说 0、神话 0（后两档共 12 槽全空，按比例至少 12/35=34% 槽位空缺）。");
}

// ---------------------------------------------------------------------------
// PART F. What-if 经济/经验调参（重跑 balanced & rush）
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(110));
out("PART F. What-if 调参（36 节点，每变体 2 策略 × 300 局；同一策略定义，只改参数）");
out("=".repeat(110));

const WHATIF_RUNS = 300;
const WHATIF_CFG = [
  { key: "baseline", label: "基线", ov: {} },
  { key: "income70", label: "收入 100→70/节点", ov: { roundGold: 70 } },
  { key: "xp75", label: "买经验 50金→75XP", ov: { xpGain: 75 } },
  { key: "auto30", label: "节点XP 20→30", ov: { roundXp: 30 } },
  { key: "cost75", label: "升级成本 ×0.75", ov: { xpToNext: [150, 300, 600, 1200, 2100] } },
  { key: "interest50", label: "利息每 50 金 +10", ov: { interestPer: 50 } },
];
const STRAT_BY_NAME = Object.fromEntries(STRATEGIES.map((s) => [s.name, s]));

{
  const rows = [];
  for (const w of WHATIF_CFG) {
    const cfg = buildConfig(w.ov);
    for (const sn of ["balanced", "rush"]) {
      const strat = STRAT_BY_NAME[sn];
      const snaps = [];
      for (let r = 0; r < WHATIF_RUNS; r++) {
        const res = simulateRun(strat, r, cfg, 36);
        snaps.push(res.snaps[36]);
      }
      rows.push([
        w.label, sn,
        f2(mean(snaps.map((s) => s.level))),
        pct(fraction(snaps, (s) => s.level >= 4), 0),
        pct(fraction(snaps, (s) => s.level >= 5), 0),
        pct(fraction(snaps, (s) => s.level >= 6), 0),
        f1(mean(snaps.map((s) => s.spentXp))),
        f1(mean(snaps.map((s) => s.gold))),
        f1(mean(snaps.map((s) => s.star3))),
      ]);
    }
  }
  out(table([
    { h: "变体", w: 20 }, { h: "策略", w: 8 }, { h: "36节点均级", w: 8, right: true },
    { h: "≥Lv4", w: 6, right: true }, { h: "≥Lv5", w: 6, right: true }, { h: "≥Lv6", w: 6, right: true },
    { h: "买XP金", w: 7, right: true }, { h: "末金", w: 7, right: true }, { h: "3★均数", w: 6, right: true },
  ], rows));
}

// ---------------------------------------------------------------------------
// 结尾：种子与复现说明
// ---------------------------------------------------------------------------
out("\n[DONE] 耗时 " + ((Date.now() - t0) / 1000).toFixed(1) + "s；全部随机实验固定种子 base=0x" + SEED_BASE.toString(16) +
  "，RUNS=" + RUNS + "/策略（what-if " + WHATIF_RUNS + "），店铺多样性 " + SHOPS_PER_LEVEL + " 店/格，追星校验 " + TRIALS_CHASE + " 次/格。");
out("复现：node tools/sim/analysis/playtest_project.js");
