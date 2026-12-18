#!/usr/bin/env node
/* 项目现状 v2（2026-12-18 数据补齐 + 规则更新后）· 抽卡 / 经济 / 阵容 / 羁绊 模拟
 *
 * 运行：node tools/sim/analysis/playtest_project_v2.js  （Node 24，无依赖，固定种子）
 * 读取：../data_project.js（35 棋、6 稀有度、7 级、15 羁绊档位）与 ../../../data/characters.json（仅用于基础属性均值，不硬编码卡池/概率）
 *
 * 规则（2026-12-18 已实装，对齐 scripts/run/run_state.gd / scripts/data/economy.gd / scripts/scenes/battle_960.gd）：
 *   - 起始 Lv1 + 50 金；人口 = 等级；备战席 8；商店 5 格；
 *   - 每节点：先按当前金算利息（每 100 +10，上限 50）→ +100 金 + 20 XP → 免费开 1 家新店（旧店未售出退回牌池）→ 玩家行动；
 *   - 买经验 50 金 / 50 XP；升级经验 200/400/800/1600/2800（Lv6 后 xpToNext=0，Lv7 只能事件/彩蛋）；手动刷新 25 金；
 *   - 卡池：副本上限 普通20/优秀15/卓越12/英雄9/传说9/神话9（总池 494）；按等级概率选档 → 该档有货的棋按副本余量加权抽 1 并扣 1；
 *     档位无货先向下再向上回落；全池空则少槽；刷新/换店时未售出店卡退回牌池；
 *   - 三合一；3★ 成型时该棋剩余副本清零（不再刷出）；出售退款 1★100% / 2★290% / 3★890%（round），并按 1/3/9 退回牌池；
 *   - 羁绊：15 条（8 种族 + 7 职业），统一 2/3/4 档；只数棋盘上不同 id；效果占位为全体友军攻/防/生/伤害%。
 *
 * 主场景：36 节点（12×3 层）；同批跑到 48 节点，在 12/24/36/48 取快照做敏感度。
 * 5 个策略（定义见 STRATEGIES），每策略 RUNS=1000 局；另做专项目标实验（追星、退池、羁绊单追、枚举、what-if）。
 *
 * 注意（2026-12-18 方案 A）：人口改为 level + 3（初始 Lv1 4 人口；Lv6=9、Lv7 彩蛋=10）；
 * 本脚本 autoPlace 的 cap 仍按 st.level（方案 A 前的历史基线），重跑前需改为 st.level + 3。
 *
 * 注意（2026-12-18 晚）：data_project.js 已更新为 37 棋、独立神话、档位混合（人类/战士 2/4/6、守卫 3/5/7、
 * 兽人 1/2/3/4/5、法师/刺客 2/3/4/5、其余 2/3/4）。本脚本的羁绊评估/档位逻辑仍按旧 2/3/4 档位硬编码，
 * 仅展示历史基线；重跑羁绊/阵容分析（C/D 部分）前需先按 cfg.synList[i].tiers 数据驱动适配。
 */

"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

// ---------------------------------------------------------------------------
// 0. 数据读取与派生
// ---------------------------------------------------------------------------
const DATA_PATH = path.join(__dirname, "..", "data_project.js");
const CHAR_PATH = path.join(__dirname, "..", "..", "..", "data", "characters.json");
const sandbox = { window: {} };
vm.runInNewContext(fs.readFileSync(DATA_PATH, "utf8"), sandbox, { filename: "data_project.js" });
const D = sandbox.window.SIM_DATA_PROJECT;
const RAW_CH = D.champions;
const RAW_N = RAW_CH.length;
const RAW_STATS = JSON.parse(fs.readFileSync(CHAR_PATH, "utf8"));
const AVG_STAT = { hp: 0, atk: 0, def: 0 };
for (const c of RAW_STATS) {
	AVG_STAT.hp += Number(c.hp) || 0;
	AVG_STAT.atk += Number(c.atk) || 0;
	AVG_STAT.def += Number(c.def) || 0;
}
AVG_STAT.hp /= RAW_STATS.length;
AVG_STAT.atk /= RAW_STATS.length;
AVG_STAT.def /= RAW_STATS.length;

const SEED_BASE = 0x20261218;
const RUNS = 1000;
const MAIN_H = 36;
const MAX_NODE = 48;
const CHECKPOINTS = [12, 24, 36, 48];
const SHOPS_PER_LEVEL = 20000;
const CHASE_TRIALS = 400;
const SYNERGY_TRIALS = 400;
const WHATIF_RUNS = 300;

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

function parseEffect(str) {
	const m = String(str || "").match(/(攻击|防御|伤害|生命)\s*\+?\s*([0-9.]+)\s*(%?)/);
	if (!m) return { stat: "atk", value: 0, pct: false };
	const statMap = { 攻击: "atk", 防御: "def", 伤害: "dmg", 生命: "hp" };
	return { stat: statMap[m[1]], value: parseFloat(m[2]), pct: m[3] === "%" };
}

// 构造配置（可 override 用于 what-if）
function buildConfig(overrides) {
	overrides = overrides || {};
	const extras = overrides.extraChamps || [];
	const champs = [];
	RAW_CH.forEach((c) => {
		champs.push({ id: c.id, name: c.name, tier: c.tier, price: c.price, origin: c.origin, class: c.class });
	});
	extras.forEach((e, k) => {
		champs.push({
			id: "EX_" + k, name: e.name || "extra" + k, tier: e.tier, price: e.price,
			origin: e.origin || "", class: e.class || "",
		});
	});
	const n = champs.length;
	const tierChamps = Array.from({ length: 7 }, () => []);
	const tierOf = new Array(n);
	const priceOf = new Array(n);
	const originOf = new Array(n);
	const classOf = new Array(n);
	const copiesOf = new Array(n);
	const copiesByCost = (overrides.copiesByCost || D.rules.copiesByCost).slice();
	const copiesScale = overrides.copiesScale || 1;
	champs.forEach((c, i) => {
		tierChamps[c.tier].push(i);
		tierOf[i] = c.tier;
		priceOf[i] = c.price;
		originOf[i] = c.origin;
		classOf[i] = c.class;
		copiesOf[i] = Math.max(1, Math.round(copiesByCost[c.tier - 1] * copiesScale));
	});
	const levelsSrc = overrides.levels || D.levels;
	const levels = levelsSrc.map((l, i) => ({
		level: l.level,
		xpToNext: overrides.xpToNext ? overrides.xpToNext[i] : l.xpToNext,
		odds: l.odds.slice(),
	}));
	const rules = {
		shopSlots: D.rules.shopSlots,
		refreshCost: D.rules.refreshCost,
		xpCost: D.rules.xpCost,
		xpGain: D.rules.xpGain,
		startGold: D.rules.startGold,
		startLevel: D.rules.startLevel,
		benchSlots: D.rules.benchSlots,
		sellMult: D.rules.sellMult.slice(),
		roundGold: D.rules.round.gold,
		roundXp: D.rules.round.xp,
		interest: Object.assign({}, D.rules.round.interest),
		freeShop: D.rules.round.freeShop !== false,
		maxNormalLevel: overrides.maxNormalLevel != null ? overrides.maxNormalLevel : 6,
	};
	if (overrides.refreshCost != null) rules.refreshCost = overrides.refreshCost;
	if (overrides.xpCost != null) rules.xpCost = overrides.xpCost;
	if (overrides.xpGain != null) rules.xpGain = overrides.xpGain;
	if (overrides.roundGold != null) rules.roundGold = overrides.roundGold;
	if (overrides.roundXp != null) rules.roundXp = overrides.roundXp;
	if (overrides.benchSlots != null) rules.benchSlots = overrides.benchSlots;
	if (overrides.sellMult != null) rules.sellMult = overrides.sellMult.slice();
	if (overrides.interestPer != null) rules.interest.per = overrides.interestPer;
	if (overrides.interestCap != null) rules.interest.cap = overrides.interestCap;
	if (overrides.interestStep != null) rules.interest.step = overrides.interestStep;
	if (overrides.startGold != null) rules.startGold = overrides.startGold;
	if (overrides.freeShop != null) rules.freeShop = overrides.freeShop;

	// 15 条羁绊（D.origins + D.classes 已按 synergies.json 填好 tiers/effects）
	const synList = [];
	const originKeyToSyn = {};
	const classKeyToSyn = {};
	(D.origins || []).forEach((o) => {
		const idx = synList.length;
		originKeyToSyn[o.id] = idx;
		const vals = (o.effects || []).map((s) => parseEffect(s).value);
		const p = parseEffect((o.effects || [])[0]);
		synList.push({
			idx, kind: "race", key: o.id, name: o.name, tiers: (o.tiers || [2, 3, 4]).slice(),
			effects: (o.effects || []).slice(), vals, stat: p.stat, pct: p.pct, members: [],
		});
	});
	(D.classes || []).forEach((c) => {
		const idx = synList.length;
		classKeyToSyn[c.id] = idx;
		const vals = (c.effects || []).map((s) => parseEffect(s).value);
		const p = parseEffect((c.effects || [])[0]);
		synList.push({
			idx, kind: "class", key: c.id, name: c.name, tiers: (c.tiers || [2, 3, 4]).slice(),
			effects: (c.effects || []).slice(), vals, stat: p.stat, pct: p.pct, members: [],
		});
	});
	const synOfChamp = Array.from({ length: n }, () => []);
	for (let i = 0; i < n; i++) {
		const oi = originKeyToSyn[originOf[i]];
		const ci = classKeyToSyn[classOf[i]];
		if (oi != null) { synList[oi].members.push(i); synOfChamp[i].push(oi); }
		if (ci != null) { synList[ci].members.push(i); synOfChamp[i].push(ci); }
	}
	for (const s of synList) s.slack = s.members.length - 4;

	const initialPoolByTier = new Array(7).fill(0);
	let initialPool = 0;
	for (let i = 0; i < n; i++) { initialPoolByTier[tierOf[i]] += copiesOf[i]; initialPool += copiesOf[i]; }

	return {
		key: overrides.key || "base",
		champs, n, tierChamps, tierOf, priceOf, originOf, classOf, copiesOf,
		initialPoolByTier, initialPool, levels, rules,
		synList, originKeyToSyn, classKeyToSyn, synOfChamp,
		origins: D.origins || [], classes: D.classes || [],
	};
}

const CFG = buildConfig({});

// ---------------------------------------------------------------------------
// 1. 输出格式化
// ---------------------------------------------------------------------------
const log = [];
function out(s) { log.push(s); console.log(s); }
function dispLen(s) {
	let n = 0;
	for (const ch of String(s)) {
		const c = ch.codePointAt(0);
		n += c >= 0x1100 && (c <= 0x115f || (c >= 0x2e80 && c <= 0xa4cf) || (c >= 0xac00 && c <= 0xd7a3) || (c >= 0xf900 && c <= 0xfaff) || (c >= 0xfe30 && c <= 0xfe4f) || (c >= 0xff00 && c <= 0xff60) || (c >= 0xffe0 && c <= 0xffe6)) ? 2 : 1;
	}
	return n;
}
function padR(s, w) { s = String(s); return s + " ".repeat(Math.max(0, w - dispLen(s))); }
function padL(s, w) { s = String(s); return " ".repeat(Math.max(0, w - dispLen(s))) + s; }
function table(cols, rows) {
	const heads = cols.map((c) => (c.right ? padL(c.h, c.w) : padR(c.h, c.w)));
	const lines = [heads.join(" | "), cols.map((c) => "-".repeat(c.w)).join("-+-")];
	for (const r of rows) lines.push(r.map((v, i) => (cols[i].right ? padL(v, cols[i].w) : padR(v, cols[i].w))).join(" | "));
	return lines.join("\n");
}
function pct(x, d) { return (100 * x).toFixed(d == null ? 1 : d) + "%"; }
function f1(x) { return Number.isFinite(x) ? x.toFixed(1) : "-"; }
function f2(x) { return Number.isFinite(x) ? x.toFixed(2) : "-"; }
function f0(x) { return Number.isFinite(x) ? String(Math.round(x)) : "-"; }
function mean(a) { if (!a || !a.length) return NaN; let s = 0; for (const x of a) s += x; return s / a.length; }
function sum(a, f) { let s = 0; for (const x of a) s += f ? f(x) : x; return s; }
function quantile(a, q) {
	if (!a || !a.length) return NaN;
	const b = a.slice().sort((x, y) => x - y);
	const pos = (b.length - 1) * q;
	const lo = Math.floor(pos), hi = Math.ceil(pos);
	return b[lo] + (b[hi] - b[lo]) * (pos - lo);
}
function fraction(arr, pred) { let c = 0; for (const x of arr) if (pred(x)) c++; return arr.length ? c / arr.length : NaN; }
function ci95(p, n) { return 1.96 * Math.sqrt(Math.max(0, p * (1 - p)) / n); }

// ---------------------------------------------------------------------------
// 2. 引擎（有限卡池、加权抽取、刷新/退回、三合一、3★清零、出售退池）
// ---------------------------------------------------------------------------
const COPY_MULT = [0, 1, 3, 9];

function makeMetrics(cfg) {
	return {
		curNode: 0,
		firstLevelNode: [null, 0, null, null, null, null, null, null, null, null],
		first3StarNode: [null, null, null, null, null, null, null], // by tier
		first3StarAnyNode: null,
		firstClearNode: null,
		everOwnedFlag: new Uint8Array(cfg.n),
		everSeenFlag: new Uint8Array(cfg.n),
		everOwnedCount: 0,
		everSeenCount: 0,
		firstOwnedNode: new Array(cfg.n).fill(null),
		firstOwned12Node: null,
		firstOwned24Node: null,
		firstOwned35Node: null,
		firstSeen12Node: null,
		firstSeen24Node: null,
		firstSeen35Node: null,
		firstSeenNode: new Array(cfg.n).fill(null),
		interestTotal: 0,
		interestCapNodes: 0,
		interestZeroNodes: 0,
		goldGe500Nodes: 0,
		spentXp: 0,
		spentCard: 0,
		spentRefresh: 0,
		refundTotal: 0,
		refundByStar: [0, 0, 0, 0],
		soldCount: 0,
		soldByStar: [0, 0, 0, 0],
		paidRefresh: 0,
		freeRolls: 0,
		shopRolls: 0,
		purchases: 0,
		dupPurchases: 0,
		purchaseGold: 0,
		purchaseByTier: new Array(7).fill(0),
		purchaseGoldByTier: new Array(7).fill(0),
		boughtById: new Array(cfg.n).fill(0),
		pulls: 0,
		pullsByTier: new Array(7).fill(0),
		nominalByTier: new Array(7).fill(0),
		pullsById: new Array(cfg.n).fill(0),
		fallbackPulls: 0,
		fallbackDown: 0,
		fallbackUp: 0,
		emptySlotDrops: 0,
		shopOpenSlots: 0,
		shopOpenCantAfford: 0,
		shopDistinctSum: 0,
		shopDupShops: 0,
		shopTwoOrFewer: 0,
		shopHeroSlots: 0,
		shopLMSlots: 0,
		shopAllOwnedShops: 0,
		shopZeroCardShops: 0,
		shopEmptySlotShops: 0,
		blocked: 0,
		reserveSkips: 0,
		forcedSell: 0,
		merges2: 0,
		merges3: 0,
		star3ByTier: new Array(7).fill(0),
		benchFullNodes: 0,
		benchOccupancySum: 0,
		boardFillSum: 0,
		boardCapSum: 0,
		peakBench: 0,
		peakUnits: 0,
		xpBought: 0,
		clearLoss: 0,
		clearEvents: 0,
		clearedFlag: new Uint8Array(cfg.n),
		tierEmptyNodeCount: 0,
		planRace: null,
		planClass: null,
		planRaceName: null,
		planClassName: null,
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
function ownDistinctIds(st) {
	const s = new Set();
	for (const u of st.board) s.add(u.id);
	for (const u of st.bench) s.add(u.id);
	return s;
}
function ownDistinctKeyCount(st, cfg, key) {
	const s = new Set();
	for (const u of st.board) { if (cfg.originOf[u.id] === key || cfg.classOf[u.id] === key) s.add(u.id); }
	for (const u of st.bench) { if (cfg.originOf[u.id] === key || cfg.classOf[u.id] === key) s.add(u.id); }
	// 只数指定 key 对应的族/职
	let c = 0;
	for (const id of s) { if (cfg.originOf[id] === key || cfg.classOf[id] === key) c++; }
	// 上面条件把同 key 的族/职都算进来了；这里其实 key 本身只可能属于族或职之一，返回不同 id 数
	return c;
}
function distinctCountByOriginClass(st, cfg, isOrigin, key) {
	const s = new Set();
	for (const u of st.board) { if ((isOrigin ? cfg.originOf[u.id] : cfg.classOf[u.id]) === key) s.add(u.id); }
	for (const u of st.bench) { if ((isOrigin ? cfg.originOf[u.id] : cfg.classOf[u.id]) === key) s.add(u.id); }
	return s.size;
}
function distinctCountByOriginClassOnBoard(st, cfg, isOrigin, key) {
	const s = new Set();
	for (const u of st.board) { if ((isOrigin ? cfg.originOf[u.id] : cfg.classOf[u.id]) === key) s.add(u.id); }
	return s.size;
}
function canDirectMerge(st, id) { return countStar(st, id, 1) >= 2; }

function evalCounts(cfg, counts) {
	let entries = 0, points = 0, t1 = 0, t2 = 0, t3 = 0;
	let atk = 0, def = 0, dmg = 0, hp = 0;
	for (let s = 0; s < cfg.synList.length; s++) {
		const c = counts[s];
		if (c < 2) continue;
		const tierIdx = c >= 4 ? 2 : c >= 3 ? 1 : 0;
		const tierLevel = tierIdx + 1;
		entries++;
		points += tierLevel;
		if (tierLevel === 1) t1++; else if (tierLevel === 2) t2++; else t3++;
		const syn = cfg.synList[s];
		const val = syn.vals[tierIdx] || 0;
		if (syn.stat === "atk") atk += val;
		else if (syn.stat === "def") def += val;
		else if (syn.stat === "dmg") dmg += val;
		else if (syn.stat === "hp") hp += val;
	}
	return { entries, points, t1, t2, t3, buffs: { atk, def, dmg, hp } };
}
function evalUnits(cfg, units) {
	const counts = new Array(cfg.synList.length).fill(0);
	const seen = new Set();
	for (const u of units) {
		if (seen.has(u.id)) continue;
		seen.add(u.id);
		for (const s of cfg.synOfChamp[u.id]) counts[s]++;
	}
	return evalCounts(cfg, counts);
}
function evalBoard(st, cfg) {
	const counts = new Array(cfg.synList.length).fill(0);
	const seen = new Set();
	for (const u of st.board) {
		if (seen.has(u.id)) continue;
		seen.add(u.id);
		for (const s of cfg.synOfChamp[u.id]) counts[s]++;
	}
	const ev = evalCounts(cfg, counts);
	// 标注激活条目
	ev.active = [];
	for (let s = 0; s < cfg.synList.length; s++) {
		const c = counts[s];
		if (c >= 2) ev.active.push({ s, tier: c >= 4 ? 3 : c >= 3 ? 2 : 1, name: cfg.synList[s].name });
	}
	return ev;
}
function synergyTierOfCount(c) { return c >= 4 ? 3 : c >= 3 ? 2 : c >= 2 ? 1 : 0; }

function autoPlace(st, cfg, m, mode) {
	const cap = Math.min(st.level, cfg.n);
	const all = st.board.concat(st.bench);
	if (all.length <= cap) { st.board = all; st.bench = []; return; }
	if (mode !== "synergy") {
		const sorted = all.slice().sort((a, b) => (b.star - a.star) || (cfg.priceOf[b.id] - cfg.priceOf[a.id]) || (a.id - b.id));
		st.board = sorted.slice(0, cap);
		st.bench = sorted.slice(cap);
		return;
	}
	// 贪心：先最大化羁绊档位总点数（tier 1/2/3），再比星级/价格
	const chosen = [];
	const rem = all.slice();
	while (chosen.length < cap && rem.length > 0) {
		let bestI = 0, bestScore = -Infinity;
		for (let i = 0; i < rem.length; i++) {
			chosen.push(rem[i]);
			const ev = evalUnits(cfg, chosen);
			chosen.pop();
			const u = rem[i];
			const score = ev.points * 1e9 + ev.entries * 1e6 + u.star * 1e4 + cfg.priceOf[u.id] * 10 + (cfg.n - u.id);
			if (score > bestScore) { bestScore = score; bestI = i; }
		}
		chosen.push(rem.splice(bestI, 1)[0]);
	}
	st.board = chosen;
	st.bench = rem;
}

function clearPoolFor3Star(st, cfg, m, id) {
	const rem = st.pool[id];
	if (rem > 0) {
		st.pool[id] = 0;
		if (m) {
			m.clearLoss += rem;
			m.clearEvents++;
		}
	}
	if (m) {
		m.clearedFlag[id] = 1;
		if (m.firstClearNode == null) m.firstClearNode = m.curNode;
	}
}

function resolveMerges(st, cfg, m) {
	let changed = true;
	while (changed) {
		changed = false;
		for (let id = 0; id < cfg.n; id++) {
			for (let star = 1; star <= 2; star++) {
				for (;;) {
					const ms = findUnits(st, id, star);
					if (ms.length < 3) break;
					const keep = ms[0], d1 = ms[1], d2 = ms[2];
					keep.star = star + 1;
					st.board = st.board.filter((u) => u !== d1 && u !== d2);
					st.bench = st.bench.filter((u) => u !== d1 && u !== d2);
					if (m) {
						if (star === 1) m.merges2++;
						else {
							m.merges3++;
							const t = cfg.tierOf[id];
							m.star3ByTier[t]++;
							if (m.first3StarNode[t] == null) m.first3StarNode[t] = m.curNode;
							if (m.first3StarAnyNode == null) m.first3StarAnyNode = m.curNode;
						}
					}
					if (star === 2) clearPoolFor3Star(st, cfg, m, id);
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
	if (st.level >= cfg.rules.maxNormalLevel) return false;
	const need = cfg.levels[st.level - 1].xpToNext;
	if (!need || need <= 0) return false;
	if (st.gold < cfg.rules.xpCost) return false;
	st.gold -= cfg.rules.xpCost;
	if (m) { m.spentXp += cfg.rules.xpCost; m.xpBought++; }
	gainXp(st, cfg.rules.xpGain, cfg, m);
	return true;
}

function pickRarity(odds, rng) {
	const total = odds.reduce((a, b) => a + (b > 0 ? b : 0), 0);
	if (total <= 0) return 1;
	const r = rng() * total;
	let acc = 0;
	for (let i = 0; i < odds.length; i++) {
		acc += odds[i] > 0 ? odds[i] : 0;
		if (r < acc) return i + 1;
	}
	return odds.length;
}

function candidatesForTier(cfg, st, tier) {
	const res = [];
	for (const id of cfg.tierChamps[tier]) if (st.pool[id] > 0) res.push(id);
	return res;
}

function drawSlot(st, rng, cfg, m) {
	const odds = cfg.levels[st.level - 1].odds;
	const reqTier = pickRarity(odds, rng);
	let tier = reqTier;
	let list = candidatesForTier(cfg, st, tier);
	let fallbackDir = 0;
	if (list.length === 0) {
		for (let k = tier - 1; k >= 1; k--) {
			list = candidatesForTier(cfg, st, k);
			if (list.length > 0) { tier = k; fallbackDir = -1; break; }
		}
		if (list.length === 0) {
			for (let k = reqTier + 1; k <= 6; k++) {
				list = candidatesForTier(cfg, st, k);
				if (list.length > 0) { tier = k; fallbackDir = 1; break; }
			}
		}
	}
	if (list.length === 0) {
		if (m) m.emptySlotDrops++;
		return -1;
	}
	let total = 0;
	for (const id of list) total += st.pool[id];
	let r = rng() * total;
	let pick = list[list.length - 1];
	let acc = 0;
	for (const id of list) {
		acc += st.pool[id];
		if (r < acc) { pick = id; break; }
	}
	st.pool[pick] -= 1;
	if (m) {
		m.pulls++;
		m.pullsByTier[tier]++;
		m.nominalByTier[reqTier]++;
		m.pullsById[pick]++;
		if (!m.everSeenFlag[pick]) {
			m.everSeenFlag[pick] = 1;
			m.everSeenCount++;
			if (m.firstSeenNode[pick] == null) m.firstSeenNode[pick] = m.curNode;
			if (m.everSeenCount === 12 && m.firstSeen12Node == null) m.firstSeen12Node = m.curNode;
			if (m.everSeenCount === 24 && m.firstSeen24Node == null) m.firstSeen24Node = m.curNode;
			if (m.everSeenCount === 35 && m.firstSeen35Node == null) m.firstSeen35Node = m.curNode;
		}
		if (tier !== reqTier) {
			m.fallbackPulls++;
			if (fallbackDir < 0) m.fallbackDown++; else m.fallbackUp++;
		}
	}
	return pick;
}

function rollShop(st, rng, cfg, m, isPaid) {
	// 旧店未售出退回牌池（已售 sold 的不退）
	for (const c of st.shop) {
		if (c && !c.sold && c.id >= 0) st.pool[c.id] += 1;
	}
	st.shop = [];
	const n = cfg.rules.shopSlots;
	const ids = [];
	for (let i = 0; i < n; i++) {
		const id = drawSlot(st, rng, cfg, m);
		if (id >= 0) {
			st.shop.push({ id, sold: false });
			ids.push(id);
		}
	}
	if (m) {
		m.shopRolls++;
		if (isPaid) m.paidRefresh++; else m.freeRolls++;
		if (ids.length === 0) m.shopZeroCardShops++;
		if (ids.length < n) m.shopEmptySlotShops++;
		const uniq = new Set(ids);
		m.shopDistinctSum += uniq.size;
		if (uniq.size < ids.length) m.shopDupShops++;
		if (uniq.size <= 2) m.shopTwoOrFewer++;
		let hasNew = false;
		for (const id of ids) {
			m.shopOpenSlots++;
			if (st.gold < cfg.priceOf[id]) m.shopOpenCantAfford++;
			if (!m.everOwnedFlag[id]) hasNew = true;
			if (cfg.tierOf[id] === 4) m.shopHeroSlots++;
			if (cfg.tierOf[id] >= 5) m.shopLMSlots++;
		}
		if (ids.length > 0 && !hasNew) m.shopAllOwnedShops++;
	}
}

function sellBenchUnit(st, benchIdx, cfg, m, reason) {
	const u = st.bench.splice(benchIdx, 1)[0];
	const price = cfg.priceOf[u.id];
	const refund = Math.round(price * cfg.rules.sellMult[u.star - 1]);
	st.gold += refund;
	// 出售退回牌池：1★/2★/3★ = 1/3/9
	st.pool[u.id] += COPY_MULT[u.star];
	if (m) {
		m.soldCount++;
		m.soldByStar[u.star]++;
		m.refundTotal += refund;
		m.refundByStar[u.star] += refund;
		if (reason === "forced") m.forcedSell++;
	}
	return refund;
}

function trySellSingleton(st, cfg, m, excludeId, opts) {
	let bestIdx = -1, bestPrice = Infinity, bestOffPlan = 2;
	const plan = m && m.planRace != null ? { race: m.planRace, cls: m.planClass } : null;
	for (let i = 0; i < st.bench.length; i++) {
		const u = st.bench[i];
		if (u.star !== 1) continue;
		if (u.id === excludeId) continue;
		if (countStar(st, u.id, 1) !== 1) continue; // 只卖孤张 1★
		const p = cfg.priceOf[u.id];
		let off = 0;
		if (plan) off = (cfg.originOf[u.id] === plan.race || cfg.classOf[u.id] === plan.cls) ? 1 : 0;
		// 优先卖非计划内孤张；其次卖最便宜的
		if (off < bestOffPlan || (off === bestOffPlan && p < bestPrice)) {
			bestOffPlan = off; bestPrice = p; bestIdx = i;
		}
	}
	if (bestIdx < 0) return false;
	sellBenchUnit(st, bestIdx, cfg, m, "forced");
	return true;
}

function buySlot(st, slotIdx, cfg, m, opts) {
	const card = st.shop[slotIdx];
	if (!card || card.sold || card.id < 0) return false;
	const id = card.id;
	const price = cfg.priceOf[id];
	const reserve = opts.reserve || 0;
	if (st.gold < price || st.gold - price < reserve) {
		if (m && st.gold >= price && reserve > 0) m.reserveSkips++;
		return false;
	}
	if (st.bench.length >= cfg.rules.benchSlots) {
		if (canDirectMerge(st, id)) {
			// 允许直接三合一（2 张 1★ + 新买 1 张）
		} else if (opts.allowSell && trySellSingleton(st, cfg, m, id, opts)) {
			if (st.bench.length >= cfg.rules.benchSlots) { if (m) m.blocked++; return false; }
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
		if (!m.everOwnedFlag[id]) {
			m.everOwnedFlag[id] = 1;
			m.everOwnedCount++;
			if (m.firstOwnedNode[id] == null) m.firstOwnedNode[id] = m.curNode;
			if (m.everOwnedCount === 12 && m.firstOwned12Node == null) m.firstOwned12Node = m.curNode;
			if (m.everOwnedCount === 24 && m.firstOwned24Node == null) m.firstOwned24Node = m.curNode;
			if (m.everOwnedCount === 35 && m.firstOwned35Node == null) m.firstOwned35Node = m.curNode;
		}
	}
	resolveMerges(st, cfg, m);
	autoPlace(st, cfg, m, "power");
	return true;
}

function buyFromShop(st, cfg, m, opts) {
	const slots = [];
	for (let i = 0; i < st.shop.length; i++) {
		const c = st.shop[i];
		if (c && !c.sold && c.id >= 0) slots.push({ i, id: c.id, score: 0 });
	}
	if (opts.priorityFn) {
		for (const s of slots) s.score = opts.priorityFn(st, s.id, cfg);
	}
	slots.sort((a, b) => (b.score - a.score) || (a.i - b.i));
	const minScore = opts.minScore == null ? -Infinity : opts.minScore;
	for (const s of slots) {
		if (s.score < minScore) continue;
		buySlot(st, s.i, cfg, m, opts);
	}
}

function spendRefresh(st, rng, cfg, m) {
	if (st.gold < cfg.rules.refreshCost) return false;
	st.gold -= cfg.rules.refreshCost;
	if (m) m.spentRefresh += cfg.rules.refreshCost;
	rollShop(st, rng, cfg, m, true);
	return true;
}

function buyXpTo(st, cfg, m, targetLevel, reserve) {
	const target = Math.min(targetLevel, cfg.rules.maxNormalLevel);
	let guard = 0;
	while (st.level < target && guard++ < 100) {
		if (st.gold - cfg.rules.xpCost < (reserve || 0)) break;
		if (!spendXp(st, cfg, m)) break;
	}
}

// 牌池会计守恒 + 金币会计守恒自检
function verifyInvariants(st, cfg, m, tag) {
	let poolSum = 0;
	for (let i = 0; i < cfg.n; i++) poolSum += st.pool[i];
	let shopUnsold = 0;
	for (const c of st.shop) if (c && !c.sold && c.id >= 0) shopUnsold++;
	let held = 0;
	for (const u of st.board) held += COPY_MULT[u.star];
	for (const u of st.bench) held += COPY_MULT[u.star];
	const total = poolSum + shopUnsold + held + m.clearLoss;
	if (total !== cfg.initialPool) {
		throw new Error("pool conservation mismatch " + tag + " total=" + total + " initial=" + cfg.initialPool +
			" pool=" + poolSum + " shop=" + shopUnsold + " held=" + held + " loss=" + m.clearLoss);
	}
	const goldLhs = cfg.rules.startGold + m.curNode * cfg.rules.roundGold + m.interestTotal + m.refundTotal - m.spentXp - m.spentCard - m.spentRefresh;
	if (goldLhs !== st.gold) {
		throw new Error("gold accounting mismatch " + tag + " lhs=" + goldLhs + " gold=" + st.gold);
	}
}

// ---------------------------------------------------------------------------
// 3. 策略
// ---------------------------------------------------------------------------
function scoreBalanced(st, id, cfg) {
	const owned = ownUnitCount(st, id);
	let s = 0;
	if (owned === 0) s += 40;
	else if (countStar(st, id, 1) === 2) s += 60;
	else if (countStar(st, id, 1) === 1) s += 25;
	else s += 10;
	const race = cfg.originOf[id], cls = cfg.classOf[id];
	if (owned === 0) {
		const rc = distinctCountByOriginClass(st, cfg, true, race);
		const cc = distinctCountByOriginClass(st, cfg, false, cls);
		if (rc === 1) s += 30; else if (rc === 2) s += 40; else if (rc === 3) s += 50;
		if (cc === 1) s += 30; else if (cc === 2) s += 40; else if (cc === 3) s += 50;
	}
	s += cfg.priceOf[id] * 0.2;
	return s;
}
function scoreTargetPlan(st, id, cfg, plan, mode) {
	const owned = ownUnitCount(st, id);
	const isRace = cfg.originOf[id] === plan.race;
	const isClass = cfg.classOf[id] === plan.cls;
	let s = 0;
	if (mode === "slowD") {
		if (isRace || isClass) {
			if (owned === 0) s += 100 + (isRace && isClass ? 30 : 0);
			else if (countStar(st, id, 1) === 2) s += 95;
			else if (countStar(st, id, 1) === 1) s += 70;
			else s += 45;
			if (isRace && isClass) s += 10;
		} else {
			// 非目标：只买已有同 id 的重复（凑 2★/3★）或可立即三合一的
			if (countStar(st, id, 1) === 2) s += 55;
			else if (owned > 0) s += 20;
			else s += 0;
		}
	} else {
		// synergy 策略：目标种族/职业优先；也收能立刻与已有卡凑 2 档的卡
		if (isRace || isClass) {
			if (owned === 0) s += 95 + (isRace && isClass ? 30 : 0);
			else if (countStar(st, id, 1) === 2) s += 90;
			else if (countStar(st, id, 1) === 1) s += 60;
			else s += 35;
		} else {
			const rc = distinctCountByOriginClass(st, cfg, true, cfg.originOf[id]);
			const cc = distinctCountByOriginClass(st, cfg, false, cfg.classOf[id]);
			if (owned === 0 && (rc === 1 || cc === 1)) s += 28;
			else if (owned > 0) s += 18;
			else s += 0;
		}
	}
	s += cfg.priceOf[id] * 0.05;
	return s;
}

const STRATEGIES = [
	{
		name: "buy_only",
		label: "只买卡(不买经验/不刷新/不卖)",
		placeMode: "power",
		act(st, rng, cfg, m, node) {
			buyFromShop(st, cfg, m, { reserve: 0, allowSell: false, place: "power" });
		},
	},
	{
		name: "balanced",
		label: "均衡(留50金/目标等级/2刷/优先新卡凑羁绊)",
		placeMode: "power",
		act(st, rng, cfg, m, node) {
			const target = Math.min(cfg.rules.maxNormalLevel, 1 + Math.floor(node / 12));
			buyXpTo(st, cfg, m, target, 50);
			const opts = { reserve: 50, allowSell: true, place: "power", priorityFn: scoreBalanced };
			buyFromShop(st, cfg, m, opts);
			for (let r = 0; r < 2; r++) {
				if (st.gold - cfg.rules.refreshCost < 50) break;
				spendRefresh(st, rng, cfg, m);
				buyFromShop(st, cfg, m, opts);
			}
			buyXpTo(st, cfg, m, target, 50);
		},
	},
	{
		name: "rush",
		label: "速升(优先买经验到满级/余额买卡/不刷新)",
		placeMode: "power",
		act(st, rng, cfg, m, node) {
			buyXpTo(st, cfg, m, cfg.rules.maxNormalLevel, 0);
			buyFromShop(st, cfg, m, { reserve: 0, allowSell: true, place: "power" });
		},
	},
	{
		name: "slowD",
		label: "慢D(不买经验/目标种族+职业/刷新追2★3★)",
		placeMode: "synergy",
		init(st, cfg, m, rng) {
			const oi = Math.min(cfg.origins.length - 1, Math.floor(rng() * cfg.origins.length));
			const ci = Math.min(cfg.classes.length - 1, Math.floor(rng() * cfg.classes.length));
			m.planRace = cfg.origins[oi].id;
			m.planRaceName = cfg.origins[oi].name;
			m.planClass = cfg.classes[ci].id;
			m.planClassName = cfg.classes[ci].name;
		},
		act(st, rng, cfg, m, node) {
			const plan = { race: m.planRace, cls: m.planClass };
			const priorityFn = (s, id, c) => scoreTargetPlan(s, id, c, plan, "slowD");
			const opts = { reserve: 0, allowSell: true, place: "power", priorityFn, minScore: 15 };
			let guard = 0;
			for (;;) {
				buyFromShop(st, cfg, m, opts);
				if (st.gold < cfg.rules.refreshCost || guard++ > 400) break;
				spendRefresh(st, rng, cfg, m);
			}
			buyFromShop(st, cfg, m, opts);
		},
	},
	{
		name: "synergy",
		label: "羁绊组队(均衡经济/目标种族+职业/3刷/冲2-4档)",
		placeMode: "synergy",
		init(st, cfg, m, rng) {
			const oi = Math.min(cfg.origins.length - 1, Math.floor(rng() * cfg.origins.length));
			const ci = Math.min(cfg.classes.length - 1, Math.floor(rng() * cfg.classes.length));
			m.planRace = cfg.origins[oi].id;
			m.planRaceName = cfg.origins[oi].name;
			m.planClass = cfg.classes[ci].id;
			m.planClassName = cfg.classes[ci].name;
		},
		act(st, rng, cfg, m, node) {
			const plan = { race: m.planRace, cls: m.planClass };
			const target = Math.min(cfg.rules.maxNormalLevel, 1 + Math.floor(node / 8));
			buyXpTo(st, cfg, m, target, 0);
			const priorityFn = (s, id, c) => scoreTargetPlan(s, id, c, plan, "synergy");
			const opts = { reserve: 50, allowSell: true, place: "power", priorityFn, minScore: 15 };
			buyFromShop(st, cfg, m, opts);
			for (let r = 0; r < 3; r++) {
				if (st.gold - cfg.rules.refreshCost < 50) break;
				spendRefresh(st, rng, cfg, m);
				buyFromShop(st, cfg, m, opts);
			}
			buyXpTo(st, cfg, m, target, 0);
		},
	},
];
const STRAT_BY_NAME = Object.fromEntries(STRATEGIES.map((s) => [s.name, s]));

// ---------------------------------------------------------------------------
// 4. 主模拟 / 快照
// ---------------------------------------------------------------------------
function makeSnapshot(st, m, node, cfg) {
	const syn = evalBoard(st, cfg);
	let clearedCount = 0;
	for (let i = 0; i < cfg.n; i++) if (m.clearedFlag[i]) clearedCount++;
	const poolRemByTier = new Array(7).fill(0);
	const poolRemById = new Array(cfg.n).fill(0);
	let poolRemTotal = 0, poolZeroCount = 0, poolZeroNotCleared = 0;
	for (let i = 0; i < cfg.n; i++) {
		const r = st.pool[i];
		poolRemById[i] = r;
		poolRemByTier[cfg.tierOf[i]] += r;
		poolRemTotal += r;
		if (r === 0) {
			poolZeroCount++;
			if (!m.clearedFlag[i]) poolZeroNotCleared++;
		}
	}
	let tierEmptyCount = 0;
	for (let t = 1; t <= 6; t++) if (cfg.initialPoolByTier[t] > 0 && poolRemByTier[t] === 0) tierEmptyCount++;
	let shopUnsold = 0;
	for (const c of st.shop) if (c && !c.sold && c.id >= 0) shopUnsold++;
	let heldCopies = 0;
	let star2 = 0, star3 = 0;
	for (const u of st.board) { heldCopies += COPY_MULT[u.star]; if (u.star === 2) star2++; else if (u.star === 3) star3++; }
	for (const u of st.bench) { heldCopies += COPY_MULT[u.star]; if (u.star === 2) star2++; else if (u.star === 3) star3++; }
	const curDistinct = ownDistinctIds(st).size;
	let planRaceTier = 0, planClassTier = 0;
	if (m.planRace) {
		planRaceTier = synergyTierOfCount(distinctCountByOriginClassOnBoard(st, cfg, true, m.planRace));
		planClassTier = synergyTierOfCount(distinctCountByOriginClassOnBoard(st, cfg, false, m.planClass));
	}
	return {
		node, level: st.level, xp: st.xp, gold: st.gold,
		boardCount: st.board.length, benchCount: st.bench.length, units: st.board.length + st.bench.length,
		curDistinct, everOwnedCount: m.everOwnedCount, everSeenCount: m.everSeenCount,
		firstOwned12Node: m.firstOwned12Node, firstOwned24Node: m.firstOwned24Node, firstOwned35Node: m.firstOwned35Node,
		firstSeen12Node: m.firstSeen12Node, firstSeen24Node: m.firstSeen24Node, firstSeen35Node: m.firstSeen35Node,
		firstLevelNode: m.firstLevelNode.slice(),
		first3StarNode: m.first3StarNode.slice(),
		first3StarAnyNode: m.first3StarAnyNode,
		firstClearNode: m.firstClearNode,
		star3ByTier: m.star3ByTier.slice(),
		star2, star3,
		interestTotal: m.interestTotal, interestCapNodes: m.interestCapNodes, interestZeroNodes: m.interestZeroNodes,
		goldGe500Nodes: m.goldGe500Nodes,
		spentXp: m.spentXp, spentCard: m.spentCard, spentRefresh: m.spentRefresh,
		refundTotal: m.refundTotal, refundByStar: m.refundByStar.slice(),
		soldCount: m.soldCount, soldByStar: m.soldByStar.slice(),
		paidRefresh: m.paidRefresh, freeRolls: m.freeRolls, shopRolls: m.shopRolls,
		purchases: m.purchases, dupPurchases: m.dupPurchases, purchaseGold: m.purchaseGold,
		purchaseByTier: m.purchaseByTier.slice(), purchaseGoldByTier: m.purchaseGoldByTier.slice(),
		boughtById: m.boughtById.slice(),
		pulls: m.pulls, pullsByTier: m.pullsByTier.slice(), nominalByTier: m.nominalByTier.slice(),
		pullsById: m.pullsById.slice(),
		fallbackPulls: m.fallbackPulls, fallbackDown: m.fallbackDown, fallbackUp: m.fallbackUp,
		emptySlotDrops: m.emptySlotDrops,
		shopOpenSlots: m.shopOpenSlots, shopOpenCantAfford: m.shopOpenCantAfford,
		shopDistinctSum: m.shopDistinctSum, shopDupShops: m.shopDupShops, shopTwoOrFewer: m.shopTwoOrFewer,
		shopHeroSlots: m.shopHeroSlots, shopLMSlots: m.shopLMSlots,
		shopAllOwnedShops: m.shopAllOwnedShops, shopZeroCardShops: m.shopZeroCardShops, shopEmptySlotShops: m.shopEmptySlotShops,
		blocked: m.blocked, reserveSkips: m.reserveSkips, forcedSell: m.forcedSell,
		merges2: m.merges2, merges3: m.merges3,
		benchFullNodes: m.benchFullNodes, benchOccupancySum: m.benchOccupancySum,
		boardFillSum: m.boardFillSum, boardCapSum: m.boardCapSum,
		peakBench: m.peakBench, peakUnits: m.peakUnits, xpBought: m.xpBought,
		clearLoss: m.clearLoss, clearEvents: m.clearEvents, clearedCount,
		poolRemByTier, poolRemById, poolRemTotal, poolZeroCount, poolZeroNotCleared, tierEmptyCount,
		clearedById: Array.from(m.clearedFlag),
		shopUnsold, heldCopies,
		synEntries: syn.entries, synPoints: syn.points, synT1: syn.t1, synT2: syn.t2, synT3: syn.t3,
		synBuffs: syn.buffs,
		planRaceTier, planClassTier,
		incomeBase: node * cfg.rules.roundGold,
		initialPool: cfg.initialPool,
	};
}

function simulateRun(strategy, runIdx, cfg, maxNode, seedKey) {
	const rng = rngFor((seedKey || strategy.name) + "|run|" + runIdx);
	const m = makeMetrics(cfg);
	const st = {
		gold: cfg.rules.startGold, level: cfg.rules.startLevel, xp: 0,
		board: [], bench: [], shop: [],
		pool: Int32Array.from(cfg.copiesOf),
	};
	m.firstLevelNode[1] = 0;
	if (strategy.init) strategy.init(st, cfg, m, rng);
	const snaps = {};
	for (let node = 1; node <= maxNode; node++) {
		m.curNode = node;
		// 节点开始：按当前金算利息 → +收入 → +XP
		const intr = cfg.rules.interest;
		const interest = Math.min(intr.cap, Math.floor(st.gold / intr.per) * intr.step);
		st.gold += cfg.rules.roundGold + interest;
		m.interestTotal += interest;
		if (interest >= intr.cap) m.interestCapNodes++;
		if (interest === 0) m.interestZeroNodes++;
		if (st.gold >= 500) m.goldGe500Nodes++;
		gainXp(st, cfg.rules.roundXp, cfg, m);
		autoPlace(st, cfg, m, "power");
		if (cfg.rules.freeShop) rollShop(st, rng, cfg, m, false);
		strategy.act(st, rng, cfg, m, node);
		// 节点末把棋盘排成策略希望的最佳阵容
		autoPlace(st, cfg, m, strategy.placeMode || "power");
		// 自检（每节点一次，含全部会计恒等式）
		verifyInvariants(st, cfg, m, strategy.name + "#" + runIdx + "@n" + node);
		// 节点末占用统计
		if (st.bench.length >= cfg.rules.benchSlots) m.benchFullNodes++;
		m.benchOccupancySum += st.bench.length;
		m.boardFillSum += st.board.length;
		m.boardCapSum += st.level;
		if (st.bench.length > m.peakBench) m.peakBench = st.bench.length;
		const units = st.board.length + st.bench.length;
		if (units > m.peakUnits) m.peakUnits = units;
		// 空稀有度节点计数
		let tierEmpty = 0;
		for (let t = 1; t <= 6; t++) {
			let sumT = 0;
			for (const id of cfg.tierChamps[t]) sumT += st.pool[id];
			if (cfg.initialPoolByTier[t] > 0 && sumT === 0) tierEmpty++;
		}
		if (tierEmpty > 0) m.tierEmptyNodeCount++;
		if (CHECKPOINTS.includes(node)) snaps[node] = makeSnapshot(st, m, node, cfg);
	}
	return { snaps, final: { gold: st.gold, level: st.level, xp: st.xp }, m };
}

// ---------------------------------------------------------------------------
// 5. 主模拟运行：5 策略 × 1000 局 × 48 节点
// ---------------------------------------------------------------------------
out("=".repeat(118));
out("项目现状 v2（2026-12-18 补齐 35 棋 / 15 羁绊 / 有限池 494 / 刷新 25 / 出售退池）· 5 策略 × " + RUNS + " 局 × " + MAX_NODE + " 节点");
out("固定种子 base=0x" + SEED_BASE.toString(16) + "；主场景 36 节点（12×3 层），12/24/36/48 快照；规则与 run_state.gd / battle_960.gd 对齐");
out("=".repeat(118));

const t0 = Date.now();
const RESULTS = {};
let invariantChecks = 0;
for (const strat of STRATEGIES) {
	const snapsByNode = {};
	CHECKPOINTS.forEach((h) => { snapsByNode[h] = []; });
	let checksPerRun = 0;
	for (let r = 0; r < RUNS; r++) {
		const res = simulateRun(strat, r, CFG, MAX_NODE);
		CHECKPOINTS.forEach((h) => snapsByNode[h].push(res.snaps[h]));
		if (r === 0) checksPerRun = MAX_NODE;
	}
	invariantChecks += checksPerRun * RUNS;
	RESULTS[strat.name] = { strat, snapsByNode };
}
out("主模拟耗时 " + ((Date.now() - t0) / 1000).toFixed(1) + "s；牌池/金币守恒自检通过 " + invariantChecks + " 次（每局每节点 1 次，0 失败）");

// ---------------------------------------------------------------------------
// PART 0. 数据与概率 / 店铺多样性
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(118));
out("PART 0. 数据基线、卡池构成、概率与店铺多样性");
out("=".repeat(118));

out("\n[0.1] 35 棋 / 6 稀有度 / 卡池副本构成（总池 " + CFG.initialPool + "）");
{
	const rows = [];
	for (let t = 1; t <= 6; t++) {
		const n = CFG.tierChamps[t].length;
		const c = CFG.copiesOf[CFG.tierChamps[t][0]];
		rows.push([
			D.tiers[t - 1].name, n, D.tiers[t - 1].price, c, n * c,
			f1(3 * D.tiers[t - 1].price) + " / " + f1(9 * D.tiers[t - 1].price),
		]);
	}
	out(table([
		{ h: "稀有度", w: 6 }, { h: "张数", w: 4, right: true }, { h: "价格", w: 4, right: true },
		{ h: "每张副本", w: 8, right: true }, { h: "小计", w: 4, right: true }, { h: "3★ 裸卡价", w: 16 },
	], rows));
	out("合计初始副本 = " + CFG.initialPool + "（普通10×20=200、优秀8×15=120、卓越7×12=84、英雄5×9=45、传说3×9=27、神话2×9=18）");
}

out("\n[0.2] 等级概率表（名义=有效，6 档全有卡后不再回落；xpToNext=0 的等级不能靠 XP 到达）");
{
	const rows = [];
	for (let L = 1; L <= 7; L++) {
		const lv = CFG.levels[L - 1];
		rows.push([
			"Lv" + L, lv.xpToNext || "0(不可达)", lv.odds.join(" / "),
			[1, 2, 3, 4, 5, 6].map((t) => CFG.tierChamps[t].length).join("/"),
			lv.odds.map((p, i) => p > 0 && CFG.tierChamps[i + 1].length > 0 ? f2(p / CFG.tierChamps[i + 1].length) + "%" : "-").join(" "),
		]);
	}
	out(table([
		{ h: "等级", w: 4 }, { h: "xpToNext", w: 9, right: true }, { h: "名义概率 普/优/卓/英/传/神 %", w: 26 },
		{ h: "各档张数", w: 12 }, { h: "档内单棋单格%", w: 36 },
	], rows));
}

// 店铺多样性（满池、独立抽；每级 SHOPS_PER_LEVEL 店）
function simShopStats(cfg, level, nShops, key) {
	const rng = rngFor(key);
	const odds = cfg.levels[level - 1].odds;
	let distinctSum = 0, sameIdShops = 0, dupIdShops = 0, twoOrFewer = 0, heroSlots = 0, lmSlots = 0, noHero = 0;
	let maxTierShareSum = 0;
	const tierCounts = new Array(7).fill(0);
	for (let s = 0; s < nShops; s++) {
		const ids = [], tiers = [];
		for (let i = 0; i < 5; i++) {
			const t = pickRarity(odds, rng);
			const list = cfg.tierChamps[t];
			const id = list[Math.floor(rng() * list.length)];
			ids.push(id); tiers.push(t);
			tierCounts[t]++;
			if (t === 4) heroSlots++;
			if (t >= 5) lmSlots++;
		}
		const set = new Set(ids);
		distinctSum += set.size;
		if (set.size === 1) sameIdShops++;
		if (set.size < 5) dupIdShops++;
		if (set.size <= 2) twoOrFewer++;
		if (!tiers.includes(4)) noHero++;
		const mx = Math.max(...tiers);
		maxTierShareSum += tiers.filter((t) => t === mx).length / 5;
	}
	return {
		avgDistinct: distinctSum / nShops, pSameId: sameIdShops / nShops, pDupId: dupIdShops / nShops,
		pTwoOrFewer: twoOrFewer / nShops, pNoHero: noHero / nShops,
		avgHeroSlots: heroSlots / nShops, avgLMSlots: lmSlots / nShops,
		avgTopTierShare: maxTierShareSum / nShops,
		tierPct: tierCounts.map((v) => v / (nShops * 5)),
	};
}
const SHOP_STATS = {};
out("\n[0.3] 店铺多样性（满池独立抽，每级 " + SHOPS_PER_LEVEL + " 店；括号为旧 12 棋报告的 Lv6/Lv7 对照）");
{
	const rows = [];
	for (let L = 1; L <= 7; L++) {
		const s = simShopStats(CFG, L, SHOPS_PER_LEVEL, "shopstat_v2|L" + L);
		SHOP_STATS[L] = s;
		rows.push([
			"Lv" + L, f2(s.avgDistinct), f1(s.avgHeroSlots), f1(s.avgLMSlots),
			pct(s.pSameId), pct(s.pTwoOrFewer), pct(s.pDupId), pct(s.pNoHero),
		]);
	}
	out(table([
		{ h: "等级", w: 4 }, { h: "平均不同id", w: 9, right: true }, { h: "英雄张/店", w: 8, right: true },
		{ h: "传+神张/店", w: 9, right: true }, { h: "全店同一id", w: 9, right: true }, { h: "≤2种id", w: 7, right: true },
		{ h: "店内有重复id", w: 10, right: true }, { h: "无英雄店", w: 8, right: true },
	], rows));
	out("旧版对照：Lv6 平均不同 id 3.35、英雄 3.00 张/店、≤2 种 id 14.2%、重复店 92.9%；Lv7 2.89 / 3.75 / 31.1% / 98.4%。");
	out("新版 Lv6：不同 id " + f2(SHOP_STATS[6].avgDistinct) + "、英雄 " + f1(SHOP_STATS[6].avgHeroSlots) + " 张/店、≤2 种 " + pct(SHOP_STATS[6].pTwoOrFewer) + "、重复店 " + pct(SHOP_STATS[6].pDupId) + "。");
}

// ---------------------------------------------------------------------------
// PART A/B. 主模拟经济、等级、席位、收集、3★、牌池
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(118));
out("PART A. 经济 / 利息 / 等级 / 席位 / 收集 / 3★（主场景 36 节点；旧版数字见 docs/sim_project_playtest_analysis.md）");
out("=".repeat(118));

out("\n[A1] 36 节点经济总表（每策略 1000 局均值；末金括号 p10–p90）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const arr = RESULTS[strat.name].snapsByNode[36];
		const income = mean(arr.map((s) => s.incomeBase + s.interestTotal + s.refundTotal));
		const interest = mean(arr.map((s) => s.interestTotal));
		const spendCard = mean(arr.map((s) => s.spentCard));
		const refund = mean(arr.map((s) => s.refundTotal));
		const spendXp = mean(arr.map((s) => s.spentXp));
		const spendRef = mean(arr.map((s) => s.spentRefresh));
		const fin = arr.map((s) => s.gold);
		const capPct = sum(arr, (s) => s.interestCapNodes) / (36 * arr.length);
		const zeroPct = sum(arr, (s) => s.interestZeroNodes) / (36 * arr.length);
		const totalAvail = 50 + 3600 + interest;
		rows.push([
			strat.name, f1(income), f1(interest), f1(spendCard), f1(refund), f1(spendXp), f1(spendRef),
			f1(mean(fin)) + ` (${f1(quantile(fin, 0.1))}–${f1(quantile(fin, 0.9))})`,
			f1((mean(fin) - 50) / 36), pct(capPct), pct(zeroPct),
			f1((spendCard + spendXp + spendRef - refund)),
			pct((spendCard + spendXp + spendRef - refund) / totalAvail),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "总流入(含退款)", w: 8, right: true }, { h: "其中利息", w: 6, right: true },
		{ h: "买卡(毛)", w: 7, right: true }, { h: "退款", w: 6, right: true }, { h: "买XP", w: 5, right: true },
		{ h: "刷新费", w: 5, right: true }, { h: "末金", w: 17, right: true },
		{ h: "净攒/节点", w: 6, right: true }, { h: "利息顶满", w: 6, right: true }, { h: "零利息", w: 5, right: true },
		{ h: "净花费", w: 6, right: true }, { h: "花费率", w: 6, right: true },
	], rows));
	out("旧版对照（36 节点）：只买卡末金 4896/利息顶满 82.4%；均衡末金 2356/顶满 66.5%/刷新费 1389；速升末金 0/买XP 3650；慢D刷新 154.6 次/3093 金(85.9%收入)/末金 5。");
}

out("\n[A2] 末金分位与付费刷新（36 节点）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const arr = RESULTS[strat.name].snapsByNode[36];
		const golds = arr.map((s) => s.gold);
		const pr = mean(arr.map((s) => s.paidRefresh));
		const sr = mean(arr.map((s) => s.spentRefresh));
		const interest = mean(arr.map((s) => s.interestTotal));
		rows.push([
			strat.name, f1(quantile(golds, 0.1)), f1(quantile(golds, 0.5)), f1(quantile(golds, 0.9)),
			f1(pr), f2(pr / 36), f1(sr), pct(sr / (3600 + interest)),
			f1(mean(arr.map((s) => s.goldGe500Nodes))),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "末金p10", w: 7, right: true }, { h: "末金p50", w: 7, right: true }, { h: "末金p90", w: 7, right: true },
		{ h: "付费刷新累计", w: 9, right: true }, { h: "刷新/节点", w: 7, right: true }, { h: "刷新费", w: 6, right: true },
		{ h: "刷新费/总收入", w: 9, right: true }, { h: "金≥500节点数", w: 9, right: true },
	], rows));
}

out("\n[A3] 等级进度（36/48 节点；首达节点均值与到达率）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const s36 = RESULTS[strat.name].snapsByNode[36];
		const s48 = RESULTS[strat.name].snapsByNode[48];
		const parts = [];
		for (let L = 2; L <= 6; L++) {
			const nodes = [];
			for (const s of s48) if (s.firstLevelNode[L] != null) nodes.push(s.firstLevelNode[L]);
			const r36 = fraction(s36, (s) => s.firstLevelNode[L] != null);
			const r48 = fraction(s48, (s) => s.firstLevelNode[L] != null);
			if (r48 > 0) parts.push(`Lv${L}:${f1(mean(nodes))}(${pct(r36, 0)}@36/${pct(r48, 0)}@48)`);
			else parts.push(`Lv${L}:未到达`);
		}
		rows.push([
			strat.name, f2(mean(s36.map((s) => s.level))), f2(mean(s48.map((s) => s.level))),
			f1(mean(s36.map((s) => s.spentXp))), f1(mean(s48.map((s) => s.spentXp))), parts.join(" | "),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "36均级", w: 5, right: true }, { h: "48均级", w: 5, right: true },
		{ h: "36买XP金", w: 7, right: true }, { h: "48买XP金", w: 7, right: true }, { h: "首达等级节点(均值; @36/@48到达率)", w: 88 },
	], rows));
	const dist = [];
	for (const strat of STRATEGIES) {
		for (const h of [12, 24, 36, 48]) {
			const arr = RESULTS[strat.name].snapsByNode[h];
			dist.push([
				strat.name, h, f2(mean(arr.map((s) => s.level))),
				pct(fraction(arr, (s) => s.level >= 3), 0), pct(fraction(arr, (s) => s.level >= 4), 0),
				pct(fraction(arr, (s) => s.level >= 5), 0), pct(fraction(arr, (s) => s.level >= 6), 0),
			]);
		}
	}
	out("\n[A3b] 各快照到达率 P(Lv≥k)");
	out(table([
		{ h: "策略", w: 8 }, { h: "节点", w: 4, right: true }, { h: "均级", w: 4, right: true },
		{ h: "≥Lv3", w: 6, right: true }, { h: "≥Lv4", w: 6, right: true }, { h: "≥Lv5", w: 6, right: true }, { h: "≥Lv6", w: 6, right: true },
	], dist));
	out("旧版：不买经验 36 节点 Lv3（节点 30 到 Lv3）；均衡 36 节点 Lv4（Lv5 在节点 49）；速升 Lv6 节点 48；Lv7 所有策略 0%。");
}

out("\n[A4] 店铺实际多样性 / 抽卡回落 / 刷新与「刷不出」代理指标（36 节点累计）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const arr = RESULTS[strat.name].snapsByNode[36];
		const rolls = sum(arr, (s) => s.shopRolls);
		const slots = sum(arr, (s) => s.pulls);
		const pulls = sum(arr, (s) => s.pulls);
		const heroPct = sum(arr, (s) => s.shopHeroSlots) / Math.max(1, slots);
		const lmPct = sum(arr, (s) => s.shopLMSlots) / Math.max(1, slots);
		const distinct = sum(arr, (s) => s.shopDistinctSum) / Math.max(1, rolls);
		const dup = sum(arr, (s) => s.shopDupShops) / Math.max(1, rolls);
		const two = sum(arr, (s) => s.shopTwoOrFewer) / Math.max(1, rolls);
		const allOwned = sum(arr, (s) => s.shopAllOwnedShops) / Math.max(1, rolls);
		const zeroShop = sum(arr, (s) => s.shopZeroCardShops) / Math.max(1, rolls);
		const emptyShop = sum(arr, (s) => s.shopEmptySlotShops) / Math.max(1, rolls);
		const fallback = sum(arr, (s) => s.fallbackPulls) / Math.max(1, pulls);
		const emptyDrops = sum(arr, (s) => s.emptySlotDrops) / Math.max(1, rolls * 5);
		const unsold = sum(arr, (s) => s.shopEmptySlotShops); // noop
		rows.push([
			strat.name, f0(rolls / arr.length), f2(distinct), pct(heroPct), pct(lmPct), pct(dup), pct(two),
			pct(allOwned), pct(zeroShop), pct(emptyShop), pct(fallback, 2), pct(emptyDrops, 2),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "36内店数", w: 6, right: true }, { h: "不同id/店", w: 6, right: true },
		{ h: "英雄槽%", w: 6, right: true }, { h: "传+神%", w: 6, right: true }, { h: "有重复店%", w: 7, right: true },
		{ h: "≤2种店%", w: 6, right: true }, { h: "全已拥有店%", w: 8, right: true }, { h: "空店%", w: 5, right: true },
		{ h: "少槽店%", w: 6, right: true }, { h: "档位回落抽%", w: 7, right: true }, { h: "全池空丢槽%", w: 8, right: true },
	], rows));
	out("旧版 Lv6 满池店：不同 id 3.35 / 英雄 60% / 重复店 92.9% / ≤2 种 14.2%。新版满池 Lv6：" + f2(SHOP_STATS[6].avgDistinct) + " / " + pct(SHOP_STATS[6].avgHeroSlots / 5) + " / " + pct(SHOP_STATS[6].pDupId) + " / " + pct(SHOP_STATS[6].pTwoOrFewer) + "。");
	out("「档位回落抽%」= 按等级抽到某稀有度但该档已无副本而回落别的档的次数占比；「全池空丢槽%」= 因所有档都无货导致少槽的槽位占比。");
}

out("\n[A5] 备战席 / 阻塞 / 操作负担（节点 36；括号=12/24/48）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const a = RESULTS[strat.name].snapsByNode;
		const s = a[36];
		const benchOcc = (h) => f1(mean(a[h].map((x) => x.benchOccupancySum)) / h);
		const fullPct = (h) => pct(mean(a[h].map((x) => x.benchFullNodes)) / h);
		rows.push([
			strat.name, f1(mean(s.map((x) => x.purchases))), pct(mean(s.map((x) => x.dupPurchases)) / Math.max(1, mean(s.map((x) => x.purchases)))),
			f1(mean(s.map((x) => x.forcedSell))), f1(mean(s.map((x) => x.blocked))),
			f1(mean(s.map((x) => x.merges2))), f1(mean(s.map((x) => x.merges3))),
			`${benchOcc(36)} (${benchOcc(12)}/${benchOcc(24)}/${benchOcc(48)})`,
			`${fullPct(36)} (${fullPct(12)}/${fullPct(24)}/${fullPct(48)})`,
			f1(mean(s.map((x) => x.peakBench))), f1(mean(s.map((x) => x.units))),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "购买", w: 5, right: true }, { h: "重复购买率", w: 7, right: true },
		{ h: "被迫卖1★", w: 7, right: true }, { h: "满席阻塞", w: 6, right: true },
		{ h: "2★合成", w: 6, right: true }, { h: "3★合成", w: 5, right: true },
		{ h: "备战均占用36(12/24/48)", w: 18, right: true }, { h: "满席节点%36(12/24/48)", w: 22, right: true },
		{ h: "备战峰值", w: 6, right: true }, { h: "36单位数", w: 6, right: true },
	], rows));
	out("旧版 36 节点：只买卡满席 99%/阻塞 157.6；均衡满席 89.7%/卖 395.3/阻塞 87.1；慢D满席 92.1%/卖 646.0/阻塞 118.5。");
}

out("\n[A6] 收集速度 12→35（36 节点图鉴数、首达 12/24/35 张的节点与到达率；48 节点对照）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const arr36 = RESULTS[strat.name].snapsByNode[36];
		const arr48 = RESULTS[strat.name].snapsByNode[48];
		const reach36 = fraction(arr36, (s) => s.everOwnedCount >= 12);
		const reach24 = fraction(arr36, (s) => s.everOwnedCount >= 24);
		const reach35 = fraction(arr36, (s) => s.everOwnedCount >= 35);
		const nodes12 = arr36.filter((s) => s.firstOwned12Node != null).map((s) => s.firstOwned12Node);
		const nodes24 = arr48.filter((s) => s.firstOwned24Node != null).map((s) => s.firstOwned24Node);
		const nodes35 = arr48.filter((s) => s.firstOwned35Node != null).map((s) => s.firstOwned35Node);
		rows.push([
			strat.name, f2(mean(arr36.map((s) => s.everOwnedCount))), f2(mean(arr48.map((s) => s.everOwnedCount))),
			pct(reach36, 1), pct(reach24, 1), pct(reach35, 1),
			nodes12.length ? f1(mean(nodes12)) : "-", nodes24.length ? f1(mean(nodes24)) + `(${pct(arr48.filter((s) => s.firstOwned24Node != null).length / arr48.length, 0)})` : "-",
			nodes35.length ? f1(mean(nodes35)) + `(${pct(arr48.filter((s) => s.firstOwned35Node != null).length / arr48.length, 0)})` : "-",
			f1(mean(arr36.map((s) => s.everSeenCount))), f2(mean(arr36.map((s) => s.curDistinct))),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "36图鉴/35", w: 8, right: true }, { h: "48图鉴/35", w: 8, right: true },
		{ h: "36达12", w: 6, right: true }, { h: "36达24", w: 6, right: true }, { h: "36达35", w: 6, right: true },
		{ h: "首达12节点", w: 7, right: true }, { h: "首达24节点(率)", w: 12, right: true }, { h: "首达35节点(率)", w: 12, right: true },
		{ h: "36见过/35", w: 8, right: true }, { h: "36当前不同id", w: 8, right: true },
	], rows));
	out("旧版 12 棋：均衡 26 节点集齐 12（36 节点 99.9%），慢D 32 节点（99.4%），只买卡 8.39/12。新版 35 棋下「见全 35」在 36 节点内几乎不可达，见上方 seen 数与 48 节点图鉴。");
}

out("\n[A7] 3★ 产出（36/48 节点；按档分布与首张 3★ 节点）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		for (const h of [36, 48]) {
			const arr = RESULTS[strat.name].snapsByNode[h];
			const s3 = arr.map((s) => s.star3);
			const byT = [1, 2, 3, 4, 5, 6].map((t) => f1(mean(arr.map((s) => s.star3ByTier[t]))));
			const firsts = [];
			for (let t = 1; t <= 6; t++) {
				const ns = arr.filter((s) => s.first3StarNode[t] != null).map((s) => s.first3StarNode[t]);
				if (ns.length) firsts.push(`t${t}:${f1(mean(ns))}(${pct(ns.length / arr.length, 0)})`);
			}
			rows.push([
				strat.name, h, f2(mean(s3)), f1(quantile(s3, 0.5)), f1(mean(arr.map((s) => s.star2))),
				byT.join("/"), firsts.join(" ") || "-",
			]);
		}
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "节点", w: 4, right: true }, { h: "3★均数", w: 6, right: true }, { h: "3★中位", w: 6, right: true },
		{ h: "2★均数", w: 6, right: true }, { h: "3★按档 普/优/卓/英/传/神", w: 22, right: true },
		{ h: "首张3★节点(到达率)", w: 46 },
	], rows));
	out("旧版 36 节点：均衡 0.72 个 3★（0.4/0.3/0/0），慢D 0.62（0.4/0.2/0/0）；新版见上表。");
}

out("\n[B1] 有限卡池（494）消耗 / 清零 / 买空（36/48 节点，每策略 1000 局均值）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		for (const h of [36, 48]) {
			const arr = RESULTS[strat.name].snapsByNode[h];
			const rem = [1, 2, 3, 4, 5, 6].map((t) => f1(mean(arr.map((s) => s.poolRemByTier[t])))).join("/");
			const pctRem = [1, 2, 3, 4, 5, 6].map((t) => pct(mean(arr.map((s) => s.poolRemByTier[t])) / CFG.initialPoolByTier[t], 0)).join("/");
			rows.push([
				strat.name, h, f1(mean(arr.map((s) => s.poolRemTotal))),
				f1(mean(arr.map((s) => 494 - s.poolRemTotal))),
				rem, f2(mean(arr.map((s) => s.poolZeroCount))),
				f2(mean(arr.map((s) => s.clearedCount))),
				f1(mean(arr.map((s) => s.clearLoss))),
				pct(fraction(arr, (s) => s.poolZeroCount > 0), 0),
				f1(mean(arr.map((s) => s.tierEmptyCount))),
				pctRem,
			]);
		}
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "节点", w: 4, right: true }, { h: "池余量", w: 6, right: true },
		{ h: "已离池", w: 6, right: true }, { h: "各档余量 普/优/卓/英/传/神", w: 22, right: true },
		{ h: "池空id数", w: 6, right: true }, { h: "3★清零id", w: 6, right: true }, { h: "清零损耗", w: 6, right: true },
		{ h: "有池空id局%", w: 7, right: true }, { h: "空档数", w: 5, right: true }, { h: "各档余量%", w: 18, right: true },
	], rows));
	out("「已离池」= 494 − 池余量（含玩家持有副本 1/3/9 + 商店未售出 + 3★清零损耗）；「清零损耗」= 3★ 成型时被清零的该棋剩余副本（普通最多11、优秀6、卓越3、英雄/传/神0）。");
}

out("\n[B1b] 哪些棋先被清零/抽干（36 节点；跨局累计概率：被 3★ 清零 / 池余量为 0）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const arr = RESULTS[strat.name].snapsByNode[36];
		const clearCnt = new Array(35).fill(0);
		const zeroCnt = new Array(35).fill(0);
		const boughtSum = new Array(35).fill(0);
		for (const s of arr) {
			for (let i = 0; i < 35; i++) {
				if (s.clearedById[i]) clearCnt[i]++;
				if (s.poolRemById[i] === 0) zeroCnt[i]++;
				boughtSum[i] += s.boughtById[i];
			}
		}
		const top = [...Array(35).keys()].map((i) => ({ i, c: clearCnt[i] / arr.length, z: zeroCnt[i] / arr.length, b: boughtSum[i] / arr.length }))
			.filter((x) => x.c > 0 || x.z > 0).sort((a, b) => (b.z - a.z) || (b.b - a.b)).slice(0, 6);
		rows.push([
			strat.name,
			top.length ? top.map((x) => `${RAW_CH[x.i].name}(3★清零${pct(x.c, 0)}/池0${pct(x.z, 0)}/买${f1(x.b)})`).join(" ") : "无",
		]);
	}
	out(table([{ h: "策略", w: 8 }, { h: "被清零/抽干最多的棋（跨局出现率；买=均买入张数）", w: 106 }], rows));
}

// ---------------------------------------------------------------------------
// PART B2. 追 2★/3★ 期望成本（有限池 + 刷新 25 + 每节点免费 1 店 + 100 金/节点）
// ---------------------------------------------------------------------------
function simulateChase(cfg, tier, level, k, trials, key) {
	const rng = rngFor(key);
	const targetIds = cfg.tierChamps[tier];
	// 用固定第 0 个棋子作目标；同档内各棋对称
	const target = targetIds[0];
	const price = cfg.priceOf[target];
	let sumGold = 0, sumNodes = 0, sumRef = 0, sumShops = 0, success = 0;
	const maxNodes = 400;
	for (let tr = 0; tr < trials; tr++) {
		const pool = Int32Array.from(cfg.copiesOf);
		let gold = 0, owned = 0, node = 0, paidRef = 0, shops = 0, spent = 0;
		const doRoll = () => {
			const cards = [];
			const odds = cfg.levels[level - 1].odds;
			for (let i = 0; i < cfg.rules.shopSlots; i++) {
				const req = pickRarity(odds, rng);
				let list = [];
				let t = req;
				for (const id of cfg.tierChamps[t]) if (pool[id] > 0) list.push(id);
				if (!list.length) {
					for (let kk = t - 1; kk >= 1 && !list.length; kk--) for (const id of cfg.tierChamps[kk]) if (pool[id] > 0) list.push(id);
					if (!list.length) for (let kk = t + 1; kk <= 6 && !list.length; kk++) for (const id of cfg.tierChamps[kk]) if (pool[id] > 0) list.push(id);
				}
				if (!list.length) continue;
				let total = 0; for (const id of list) total += pool[id];
				let r = rng() * total, acc = 0, pick = list[list.length - 1];
				for (const id of list) { acc += pool[id]; if (r < acc) { pick = id; break; } }
				pool[pick] -= 1;
				cards.push({ id: pick, sold: false });
			}
			shops++;
			for (const c of cards) {
				if (c.id === target && owned < k && gold >= price) {
					c.sold = true; gold -= price; spent += price; owned++;
				}
			}
			// 退回未售出
			for (const c of cards) if (!c.sold) pool[c.id] += 1;
		};
		for (node = 1; node <= maxNodes && owned < k; node++) {
			gold += cfg.rules.roundGold; // 每节点 100 金预算（忽略利息/经验/其他买卡）
			doRoll(); // 每节点免费 1 店
			while (owned < k && gold - cfg.rules.refreshCost >= price) {
				gold -= cfg.rules.refreshCost; spent += cfg.rules.refreshCost; paidRef++;
				doRoll();
			}
		}
		if (owned >= k) {
			success++;
			sumGold += spent;
			sumNodes += node - 1;
			sumRef += paidRef;
			sumShops += shops;
		}
	}
	return {
		trials, successRate: success / trials,
		meanGold: success ? sumGold / success : NaN,
		meanNodes: success ? sumNodes / success : NaN,
		meanRef: success ? sumRef / success : NaN,
		meanShops: success ? sumShops / success : NaN,
	};
}

out("\n" + "=".repeat(118));
out("PART B2. 追 2★(3张) / 3★(9张) 期望成本（有限池 494；固定等级；100金/节点预算；每节点免费1店；刷新25）");
out("=".repeat(118));

const CHASE_3 = {};
const CHASE_2 = {};
{
	const rows3 = [];
	for (let tier = 1; tier <= 6; tier++) {
		const cells = [];
		for (let L = 1; L <= 7; L++) {
			const odds = CFG.levels[L - 1].odds;
			if (odds[tier - 1] <= 0) { cells.push("-"); CHASE_3[tier + "|" + L] = null; continue; }
			const r = simulateChase(CFG, tier, L, 9, CHASE_TRIALS, `chase3|t${tier}|L${L}`);
			CHASE_3[tier + "|" + L] = r;
			cells.push(`${f0(r.meanGold)}/${f1(r.meanNodes)}`);
		}
		rows3.push([`${D.tiers[tier - 1].name} ${D.tiers[tier - 1].price}金 (${CFG.tierChamps[tier].length}张)`, ...cells]);
	}
	out("\n[B2a] 追 1 张 3★（9 张）期望「总金币 / 所需节点」；- = 该等级该档概率为 0");
	out("      总金币 = 9×卡价 + 25×付费刷新（不含买经验/升级；免费店 1 次/节点已计入节点数）；每格 " + CHASE_TRIALS + " 次 MC");
	out(table([
		{ h: "目标卡", w: 20 }, ...[1, 2, 3, 4, 5, 6, 7].map((L) => ({ h: "Lv" + L, w: 11, right: true })),
	], rows3));
	const rows2 = [];
	for (let tier = 1; tier <= 6; tier++) {
		const cells = [];
		for (let L = 1; L <= 7; L++) {
			const odds = CFG.levels[L - 1].odds;
			if (odds[tier - 1] <= 0) { cells.push("-"); CHASE_2[tier + "|" + L] = null; continue; }
			const r = simulateChase(CFG, tier, L, 3, CHASE_TRIALS, `chase2|t${tier}|L${L}`);
			CHASE_2[tier + "|" + L] = r;
			cells.push(`${f0(r.meanGold)}/${f1(r.meanNodes)}`);
		}
		rows2.push([`${D.tiers[tier - 1].name} ${D.tiers[tier - 1].price}金`, ...cells]);
	}
	out("\n[B2b] 追 1 张 2★（3 张）期望「总金币 / 所需节点」");
	out(table([
		{ h: "目标卡", w: 20 }, ...[1, 2, 3, 4, 5, 6, 7].map((L) => ({ h: "Lv" + L, w: 11, right: true })),
	], rows2));
	out("旧版（12 棋无上限、刷新20、不计免费店）3★：普通 Lv1 335 / 优秀 Lv1 600 / 卓越 Lv3 438 / 英雄 Lv6 558 金；");
	out("新版对应（36 节点内可达成级）：普通 Lv1 " + f0(CHASE_3["1|1"].meanGold) + " 金/" + f1(CHASE_3["1|1"].meanNodes) + " 节点；优秀 Lv1 " + f0(CHASE_3["2|1"].meanGold) + "/" + f1(CHASE_3["2|1"].meanNodes) +
		"；卓越 Lv3 " + f0(CHASE_3["3|3"].meanGold) + "/" + f1(CHASE_3["3|3"].meanNodes) + "；英雄 Lv3 " + f0(CHASE_3["4|3"].meanGold) + "/" + f1(CHASE_3["4|3"].meanNodes) +
		"；英雄 Lv6 " + f0(CHASE_3["4|6"].meanGold) + "/" + f1(CHASE_3["4|6"].meanNodes) + "；传说 Lv5 " + f0(CHASE_3["5|5"].meanGold) + "；神话 Lv6 " + f0(CHASE_3["6|6"].meanGold) + "。");
}

// 3★ 清零 / 出售退池恢复 / 买空同费效果
out("\n[B2c] 3★ 清零与出售退池：该棋之后还能刷出多少（固定 Lv6 示例 + 通用公式）");
{
	const rows = [];
	for (let tier = 1; tier <= 6; tier++) {
		const N = CFG.tierChamps[tier].length;
		const c = CFG.copiesOf[CFG.tierChamps[tier][0]];
		const price = D.tiers[tier - 1].price;
		const clearLoss = Math.max(0, c - 9);
		// 卖 3★ 后该棋池内 9 张；同档其他 N-1 张仍满
		const poolTotalAfterSell = (N - 1) * c + 9;
		const beforeShare = 1 / N;
		const afterSellShare = 9 / poolTotalAfterSell;
		const effL6 = CFG.levels[5].odds[tier - 1] / 100;
		const qBefore = effL6 / N;
		const qAfter = effL6 * afterSellShare;
		const appear20After = 1 - Math.pow(1 - qAfter, 100);
		rows.push([
			D.tiers[tier - 1].name, N, c, price, clearLoss,
			pct(beforeShare), pct(afterSellShare), pct(afterSellShare / beforeShare, 0),
			pct(qAfter, 2), pct(appear20After, 1),
		]);
	}
	out(table([
		{ h: "稀有度", w: 6 }, { h: "档内张数", w: 5, right: true }, { h: "每张副本", w: 5, right: true }, { h: "价格", w: 4, right: true },
		{ h: "3★清零损耗", w: 8, right: true }, { h: "初始目标占该档%", w: 10, right: true },
		{ h: "卖3★后占该档%", w: 9, right: true }, { h: "恢复至初始%", w: 8, right: true },
		{ h: "Lv6单格q(卖后)", w: 9, right: true }, { h: "20店至少见1张%", w: 10, right: true },
	], rows));
	out("要点：①3★ 当刻清零剩余副本 → 该棋在池内为 0，之后任何刷新都不再出现（单机自己也不再刷到；多人等于锁死同行）。");
	out("      ②卖 3★ 退 9 张：英雄/传说/神话（初始 9 张）完全恢复到初始可抽率；卓越恢复至初始 78%、优秀 63%、普通 48%（普通永久损失 11 张：清零损耗）。");
	out("      ③卖 2★ 退 3 张：3 张全部回池，且不清零，池内恢复为初始 −0（若只买过这 3 张）→ 与未买前完全一样。");
	out("      ④3★ 成型后若继续保留，同档其它棋的相对概率会变高（少了一个竞争者）；但自己再也刷不到该棋。");
}

out("\n[B2e] 追 3★ 时的「刷不出」频率：同一等级下首张 vs 第 9 张（最后一张）的单店出现率（满池其余未动）");
{
	const rep = [
		{ tier: 1, L: 1 }, { tier: 2, L: 2 }, { tier: 3, L: 3 },
		{ tier: 4, L: 6 }, { tier: 5, L: 6 }, { tier: 6, L: 6 },
	];
	const rows = [];
	for (const r of rep) {
		const N = CFG.tierChamps[r.tier].length;
		const c = CFG.copiesOf[CFG.tierChamps[r.tier][0]];
		const eff = CFG.levels[r.L - 1].odds[r.tier - 1] / 100;
		if (eff <= 0) { rows.push([D.tiers[r.tier - 1].name, "Lv" + r.L, "-", "-", "-", "-", "-"]); continue; }
		const q0 = eff / N;
		const p0 = 1 - Math.pow(1 - q0, 5);
		const rem = Math.max(1, c - 8);
		const total8 = N * c - 8;
		const q8 = eff * rem / total8;
		const p8 = 1 - Math.pow(1 - q8, 5);
		rows.push([
			D.tiers[r.tier - 1].name, "Lv" + r.L, pct(p0, 1), pct(q8, 2), pct(p8, 1),
			f1(p0 / p8) + "×", f1(1 / p8), pct(1 - Math.pow(1 - p8, 10), 0),
		]);
	}
	out(table([
		{ h: "稀有度", w: 6 }, { h: "代表等级", w: 8 }, { h: "首张 单店≥1张%", w: 10, right: true },
		{ h: "第9张 单格q%", w: 8, right: true }, { h: "第9张 单店≥1张%", w: 10, right: true },
		{ h: "首/末倍率", w: 6, right: true }, { h: "第9张 均需店数", w: 8, right: true }, { h: "10店内见第9张%", w: 9, right: true },
	], rows));
	out("要点：群体「稀有度空档回落/整店少槽」在单机 36 节点为 0%（池很大）；真正的「刷不出」发生在定向追最后几张——9 张档（英雄/传/神）第 9 张单店出现率仅约 5.3%（平均 ~19 店才见 1 张），是首张的 1/6.4；普通档因有 20 张，首/末差距小（30.4%→20.0%）。");
}

out("\n[B2d] 「买空同费其他棋以提高目标出现率」的效果量级（初始满池，目标剩余 c_target 张）");
{
	const rowsBuy = [];
	for (let tier = 1; tier <= 6; tier++) {
		const N = CFG.tierChamps[tier].length;
		const c = CFG.copiesOf[CFG.tierChamps[tier][0]];
		const price = D.tiers[tier - 1].price;
		// 手段 A：把 1 张别的同档棋做到 3★（花 9×price，占 1 格，离池 c 张）
		const costOne3 = 9 * price;
		const multOne3 = N / (N - 1);
		// 手段 B：买 1 张别的同档棋的 1★（花 price，占 1 格，离池 1 张）
		const multOne1 = (N * c) / (N * c - 1);
		// 手段 C：买空同档其他全部 N-1 张的 3★（成本 (N-1)×9×price，占 N-1 格）
		const costAll = (N - 1) * 9 * price;
		// 手段 D：把除目标外其他副本的 25% 买掉/清掉（成本按卡价估算，需占格）
		const mult25 = 1 / (1 - 0.25);
		rowsBuy.push([
			D.tiers[tier - 1].name, N, c, price,
			`${pct(1 / N, 1)}→${pct(1 / (N - 1), 1)} (×${f2(multOne3)})`, f0(costOne3),
			`×${f2(multOne1)}`, f0(price),
			`→100% (×${N})`, f0(costAll),
			`×${f2(mult25)}`,
		]);
	}
	out(table([
		{ h: "稀有度", w: 6 }, { h: "档内张数", w: 5, right: true }, { h: "每张副本", w: 5, right: true }, { h: "价格", w: 4, right: true },
		{ h: "3★清掉1个其他棋后目标占比", w: 20, right: true }, { h: "成本金", w: 5, right: true },
		{ h: "买1张其他1★后倍率", w: 8, right: true }, { h: "成本", w: 4, right: true },
		{ h: "清空其他N-1个后", w: 11, right: true }, { h: "总成本", w: 6, right: true },
		{ h: "买掉/清掉其他25%副本", w: 10, right: true },
	], rowsBuy));
	out("结论：有限池下「买空同费其他棋」确实提高目标占比，但在单机 36 节点内不划算——");
	out("  · 买 1 张其他 1★ 只 +" + f1((6 * 9 / (6 * 9 - 1) - 1) * 100) + "%（英雄档 45→44）；3★ 清掉 1 个其他英雄要 450 金 + 1 格才 +25%（20%→25%）；清掉 3 个要 1350 金且占 3 格，才到 50%（还要求你先把 3 个其他英雄各刷 9 张）。");
	out("  · 普通档 3★ 清 1 个只要 90 金（清掉 20 张里剩余 11 张也一起删），目标占比 +11%（10%→11.1%）；清 4 个 360 金 → 16.7%（+67%），是唯一「便宜到可能有人顺手做」的档，但普通卡本身 3★ 裸价已 90 金且占用 4 格。");
	out("  · 多人局：同行互卡/互清的影响会远大于单机；单机上它更像「顺手 3★ 的副产品」，不是独立有效策略。");
}

// ---------------------------------------------------------------------------
// PART C. 羁绊 / 35 棋阵容
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(118));
out("PART C. 15 羁绊（2/3/4 档）与 35 棋阵容体验");
out("=".repeat(118));

// 静态：每羁绊成员、slack、最便宜 k 成员成本、解锁等级
function cheapestKMembers(cfg, syn, k) {
	const ms = syn.members.slice().sort((a, b) => (cfg.priceOf[a] - cfg.priceOf[b]) || (cfg.tierOf[a] - cfg.tierOf[b]) || (a - b));
	const chosen = ms.slice(0, k);
	return { chosen, cost: chosen.reduce((s, id) => s + cfg.priceOf[id], 0), maxTier: Math.max(...chosen.map((id) => cfg.tierOf[id])) };
}
function unlockLevelForTier(maxTier) {
	// 概率表：Lv1 可出 1-3 档；Lv3 起 4-5 档；6 档(神话)只在 Lv6 2%
	if (maxTier >= 6) return 6;
	if (maxTier >= 4) return 3;
	return 1;
}
function requiredLevelForTier(k, maxTier) {
	// 要有 k 个不同成员上阵才能激活 k 档 → 等级(人口)至少 k；同时要能抽到最高稀有度成员
	return Math.max(k, unlockLevelForTier(maxTier));
}
function targetLevelForChase(k, maxTier) {
	const drawLv = maxTier >= 6 ? 6 : maxTier >= 5 ? 5 : maxTier >= 4 ? 3 : 1;
	return Math.max(k, drawLv);
}
function effOdds(cfg, level) { return cfg.levels[level - 1].odds; }

out("\n[C1] 15 条羁绊总表：成员数 / 顶档 slack / 最便宜 2/3/4 档成本与解锁等级 / 占位效果");
{
	const rows = [];
	for (const syn of CFG.synList) {
		const c2 = cheapestKMembers(CFG, syn, 2), c3 = cheapestKMembers(CFG, syn, 3), c4 = cheapestKMembers(CFG, syn, 4);
		const names = syn.members.map((i) => RAW_CH[i].name).join("、");
		const effectStr = [0, 1, 2].map((ti) => `${syn.tiers[ti] || "-"}档:${syn.vals[ti] ?? "-"}${syn.pct ? "%" : ""}`).join(" ");
		rows.push([
			syn.kind === "race" ? "种族" : "职业", syn.name, syn.members.length, syn.slack,
			`${c2.cost}(Lv${requiredLevelForTier(2, c2.maxTier)})`, `${c3.cost}(Lv${requiredLevelForTier(3, c3.maxTier)})`,
			`${c4.cost}(Lv${requiredLevelForTier(4, c4.maxTier)})`, effectStr, names,
		]);
	}
	out(table([
		{ h: "类", w: 4 }, { h: "羁绊", w: 5 }, { h: "人数", w: 4, right: true }, { h: "slack", w: 5, right: true },
		{ h: "2档最低金(级)", w: 11, right: true }, { h: "3档最低金(级)", w: 11, right: true }, { h: "4档最低金(级)", w: 11, right: true },
		{ h: "效果 2/3/4档", w: 17 }, { h: "成员", w: 45 },
	], rows));
	out("注：最便宜 k 档成本 = 该羁绊成员中价格最低 k 张的卡价之和（不含刷新/经验）；括号内需 Lv = max(上阵 k 人, 抽到最高稀有度所需等级)：2/3/4 档至少要 Lv2/Lv3/Lv4；含英雄/传说要 Lv3/Lv5；6 档神话只在 Lv6 有 2% 概率（36 节点不可达）。");
}

// 单追羁绊模拟
function simulateSynergyChase(cfg, synIdx, k, runs, key) {
	const syn = cfg.synList[synIdx];
	const pick = cheapestKMembers(cfg, syn, k);
	const targetIds = pick.chosen;
	const targetSet = new Set(targetIds);
	const maxTier = pick.maxTier;
	const targetLevel = targetLevelForChase(k, maxTier);
	const rng = rngFor(key);
	let success36 = 0, success12 = 0, success24 = 0, sumDoneNode = 0, sumSpend = 0, sumSpendAll = 0;
	// 固定随机种子逐局
	for (let run = 0; run < runs; run++) {
		const r = rng;
		const pool = Int32Array.from(cfg.copiesOf);
		let gold = cfg.rules.startGold, level = 1, xp = 0, node = 0;
		const owned = new Set();
		let spentXp = 0, spentCard = 0, spentRefresh = 0;
		const rollSimple = () => {
			const cards = [];
			const odds = cfg.levels[level - 1].odds;
			for (let i = 0; i < cfg.rules.shopSlots; i++) {
				const req = pickRarity(odds, r);
				let list = []; let t = req;
				for (const id of cfg.tierChamps[t]) if (pool[id] > 0) list.push(id);
				if (!list.length) {
					for (let kk = t - 1; kk >= 1 && !list.length; kk--) for (const id of cfg.tierChamps[kk]) if (pool[id] > 0) list.push(id);
					if (!list.length) for (let kk = t + 1; kk <= 6 && !list.length; kk++) for (const id of cfg.tierChamps[kk]) if (pool[id] > 0) list.push(id);
				}
				if (!list.length) continue;
				let total = 0; for (const id of list) total += pool[id];
				let rv = r() * total, acc = 0, pickId = list[list.length - 1];
				for (const id of list) { acc += pool[id]; if (rv < acc) { pickId = id; break; } }
				pool[pickId] -= 1;
				cards.push({ id: pickId, sold: false });
			}
			return cards;
		};
		const buyFromCards = (cards) => {
			for (const c of cards) {
				if (c.sold) continue;
				if (targetSet.has(c.id) && !owned.has(c.id) && owned.size < k && gold >= cfg.priceOf[c.id]) {
					gold -= cfg.priceOf[c.id]; spentCard += cfg.priceOf[c.id];
					c.sold = true; owned.add(c.id);
				}
			}
		};
		const returnUnsold = (cards) => { for (const c of cards) if (!c.sold) pool[c.id] += 1; };
		let doneNode = null;
		for (node = 1; node <= 36 && owned.size < k; node++) {
			const interest = Math.min(cfg.rules.interest.cap, Math.floor(gold / cfg.rules.interest.per) * cfg.rules.interest.step);
			gold += cfg.rules.roundGold + interest;
			xp += cfg.rules.roundXp;
			const gain = (amt) => {
				xp += amt;
				while (level < 6) {
					const need = cfg.levels[level - 1].xpToNext;
					if (!need || xp < need) break;
					xp -= need; level++;
				}
			};
			gain(0);
			// 先升到目标等级
			let guard = 0;
			while (level < targetLevel && gold >= cfg.rules.xpCost && guard++ < 200) {
				gold -= cfg.rules.xpCost; spentXp += cfg.rules.xpCost;
				gain(cfg.rules.xpGain);
			}
			let cards = rollSimple();
			buyFromCards(cards);
			// 刷新：保留最短缺目标卡价，保证刷到能买
			const missingMinPrice = () => {
				let mn = Infinity;
				for (const id of targetIds) if (!owned.has(id)) mn = Math.min(mn, cfg.priceOf[id]);
				return mn;
			};
			guard = 0;
			while (owned.size < k && level >= targetLevel && gold - cfg.rules.refreshCost >= missingMinPrice() && guard++ < 2000) {
				returnUnsold(cards);
				gold -= cfg.rules.refreshCost; spentRefresh += cfg.rules.refreshCost;
				cards = rollSimple();
				buyFromCards(cards);
			}
			returnUnsold(cards);
			if (owned.size >= k) { doneNode = node; break; }
		}
		if (doneNode != null) {
			success36++;
			if (doneNode <= 12) success12++;
			if (doneNode <= 24) success24++;
			sumDoneNode += doneNode;
			sumSpend += spentXp + spentCard + spentRefresh;
		}
		sumSpendAll += spentXp + spentCard + spentRefresh;
	}
	return {
		k, targetIds, costStatic: pick.cost, maxTier, unlockLevel: requiredLevelForTier(k, maxTier), targetLevel,
		p12: success12 / runs, p24: success24 / runs, p36: success36 / runs,
		meanNode: success36 ? sumDoneNode / success36 : NaN,
		meanSpend: success36 ? sumSpend / success36 : NaN,
	};
}

out("\n[C2] 单追某羁绊：36 节点内达成 2/3/4 档的概率（每格 " + SYNERGY_TRIALS + " 局；按最便宜 k 成员、目标等级策略）");
out("     策略：只买该羁绊最便宜的 k 个成员（不买其他卡）；先买经验升到目标级 max(k, 抽卡解锁级)（2档→Lv2、3档→Lv3、4档→Lv4；含英雄→Lv3、含传说→Lv5、含神话→Lv6）；升级期间不付费刷新，达到目标级后才刷新找齐（保留最短缺卡价）。");
{
	const SY_CHASE = {};
	const rows = [];
	for (let si = 0; si < CFG.synList.length; si++) {
		const syn = CFG.synList[si];
		const r2 = simulateSynergyChase(CFG, si, 2, SYNERGY_TRIALS, `synchase|${si}|2`);
		const r3 = simulateSynergyChase(CFG, si, 3, SYNERGY_TRIALS, `synchase|${si}|3`);
		const r4 = simulateSynergyChase(CFG, si, 4, SYNERGY_TRIALS, `synchase|${si}|4`);
		SY_CHASE[si] = [r2, r3, r4];
		const cell = (r) => `${pct(r.p36, 0)} (${f1(r.meanNode)}n/${f0(r.meanSpend)}g, T${r.targetLevel})`;
		rows.push([
			syn.kind === "race" ? "种族" : "职业", syn.name, syn.members.length, syn.slack,
			`${r2.costStatic}/${r3.costStatic}/${r4.costStatic}g`, cell(r2), cell(r3), cell(r4),
		]);
	}
	out(table([
		{ h: "类", w: 4 }, { h: "羁绊", w: 5 }, { h: "人数", w: 4, right: true }, { h: "slack", w: 5, right: true },
		{ h: "2/3/4档裸卡金", w: 10, right: true }, { h: "2档达成率(均节点/花费,目标级)", w: 20, right: true },
		{ h: "3档", w: 20, right: true }, { h: "4档", w: 20, right: true },
	], rows));
	out("注：概率为 36 节点内单追该羁绊（只买该羁绊最便宜 k 成员）的达成率；括号 = 达成局均节点 / 均总花费(T目标等级)。目标级 6 的组合在 36 节点内到不了 Lv6（全金买 XP 要节点 48）→ 0%。");
	out("12 节点达成率示例：" + CFG.synList.slice(0, 3).map((s, i) => `${s.name}2档${pct(SY_CHASE[i][0].p12, 0)}`).join(" / "));
	out("24 节点达成率示例：" + CFG.synList.slice(0, 3).map((s, i) => `${s.name}2档${pct(SY_CHASE[i][0].p24, 0)}`).join(" / "));
}

// 枚举所有 pop 人阵容（同 id 只计 1 次羁绊；35 个棋子视为不同可选卡）
function enumerateLineups(cfg, pop) {
	const n = cfg.n;
	const synLen = cfg.synList.length;
	const counts = new Int32Array(synLen);
	const synOf = cfg.synOfChamp;
	// 归一化价值（用全棋平均属性做近似；仅用于比较占位数值量级）
	const worthTable = cfg.synList.map((s) => s.tiers.map((_, ti) => {
		const v = s.vals[ti] || 0;
		if (s.stat === "atk") return v / AVG_STAT.atk;
		if (s.stat === "def") return v / AVG_STAT.def;
		if (s.stat === "hp") return v / AVG_STAT.hp;
		return v / 100;
	}));
	const tierWorth = (s, c) => {
		if (c < 2) return 0;
		const ti = c >= 4 ? 2 : c >= 3 ? 1 : 0;
		return worthTable[s][ti] || 0;
	};
	let total = 0;
	const histEntries = new Array(9).fill(0);
	const histPoints = new Array(11).fill(0);
	let sumEntries = 0, sumPoints = 0, zero = 0, maxEntries = 0, maxPoints = 0, maxTier3 = 0;
	let bestEntriesEx = null, bestPointsEx = null, bestScoreEx = null, bestScore = -Infinity;
	let maxScore = -Infinity;
	let runsWithTier3 = 0;
	let entriesAtLeast = new Array(9).fill(0);
	let sumScore = 0;
	const chosen = [];
	function rec(start, depth, curEntries, curPoints, curScore) {
		if (depth === pop) {
			total++;
			histEntries[Math.min(8, curEntries)]++;
			histPoints[Math.min(10, curPoints)]++;
			sumEntries += curEntries;
			sumPoints += curPoints;
			sumScore += curScore;
			if (curEntries === 0) zero++;
			if (curEntries > maxEntries) {
				maxEntries = curEntries;
				bestEntriesEx = chosen.slice();
			}
			if (curPoints > maxPoints) {
				maxPoints = curPoints;
				bestPointsEx = chosen.slice();
			}
			if (curScore > maxScore) {
				maxScore = curScore;
				bestScoreEx = chosen.slice();
			}
			return;
		}
		const remainingNeed = pop - depth;
		for (let i = start; i <= n - remainingNeed; i++) {
			const ss = synOf[i];
			let de = 0, dp = 0, ds = 0;
			// 记录旧状态并更新
			const oldC0 = counts[ss[0]];
			const oldE0 = oldC0 >= 2 ? 1 : 0, oldP0 = oldC0 >= 2 ? (oldC0 >= 4 ? 3 : oldC0 >= 3 ? 2 : 1) : 0;
			const oldW0 = tierWorth(ss[0], oldC0);
			counts[ss[0]] = oldC0 + 1;
			const newC0 = oldC0 + 1;
			const newE0 = newC0 >= 2 ? 1 : 0, newP0 = newC0 >= 2 ? (newC0 >= 4 ? 3 : newC0 >= 3 ? 2 : 1) : 0;
			const newW0 = tierWorth(ss[0], newC0);
			de += newE0 - oldE0; dp += newP0 - oldP0; ds += newW0 - oldW0;
			let oldC1 = 0, oldE1 = 0, oldP1 = 0, oldW1 = 0, newE1 = 0, newP1 = 0, newW1 = 0;
			if (ss.length > 1) {
				const s1 = ss[1];
				oldC1 = counts[s1];
				oldE1 = oldC1 >= 2 ? 1 : 0; oldP1 = oldC1 >= 2 ? (oldC1 >= 4 ? 3 : oldC1 >= 3 ? 2 : 1) : 0;
				oldW1 = tierWorth(s1, oldC1);
				counts[s1] = oldC1 + 1;
				const newC1 = oldC1 + 1;
				newE1 = newC1 >= 2 ? 1 : 0; newP1 = newC1 >= 2 ? (newC1 >= 4 ? 3 : newC1 >= 3 ? 2 : 1) : 0;
				newW1 = tierWorth(s1, newC1);
				de += newE1 - oldE1; dp += newP1 - oldP1; ds += newW1 - oldW1;
			}
			chosen.push(i);
			rec(i + 1, depth + 1, curEntries + de, curPoints + dp, curScore + ds);
			chosen.pop();
			counts[ss[0]] = oldC0;
			if (ss.length > 1) counts[ss[1]] = oldC1;
		}
	}
	rec(0, 0, 0, 0, 0);
	const pctAtLeast = (k) => {
		let c = 0;
		for (let e = k; e <= 8; e++) c += histEntries[e];
		return total ? c / total : 0;
	};
	return {
		pop, total, avgEntries: sumEntries / total, avgPoints: sumPoints / total, avgScore: sumScore / total,
		pZero: zero / total, maxEntries, maxPoints, maxScore,
		bestEntriesNames: bestEntriesEx ? bestEntriesEx.map((i) => RAW_CH[i].name).join("+") : "",
		bestPointsNames: bestPointsEx ? bestPointsEx.map((i) => RAW_CH[i].name).join("+") : "",
		bestScoreNames: bestScoreEx ? bestScoreEx.map((i) => RAW_CH[i].name).join("+") : "",
		pAtLeast1: pctAtLeast(1), pAtLeast2: pctAtLeast(2), pAtLeast3: pctAtLeast(3), pAtLeast4: pctAtLeast(4),
		histEntries, histPoints,
	};
}

out("\n[C3] 35 棋任选 pop 人上阵（同 id 只计 1 次羁绊；精确枚举）：激活条数 / 档位点数");
out("     档位点数 = 每条激活羁绊的档位计分（2 档=1、3 档=2、4 档=3）；「平均分」=按全棋平均属性归一化的占位增益近似");
{
	const ENUM = {};
	const rows = [];
	for (const pop of [2, 3, 4, 5, 6, 7, 8]) {
		const e = enumerateLineups(CFG, pop);
		ENUM[pop] = e;
		rows.push([
			"pop=" + pop, e.total, f2(e.avgEntries), f1(e.avgPoints), pct(e.pZero, 1), pct(e.pAtLeast2, 1),
			e.maxEntries, e.maxPoints, f2(e.avgScore), f2(e.maxScore),
		]);
	}
	out(table([
		{ h: "人口", w: 6 }, { h: "组合数", w: 9, right: true }, { h: "均激活条数", w: 8, right: true }, { h: "均档位点", w: 6, right: true },
		{ h: "0激活%", w: 6, right: true }, { h: "≥2条%", w: 6, right: true }, { h: "最多条数", w: 6, right: true },
		{ h: "最多档点", w: 6, right: true }, { h: "均归一化分", w: 7, right: true }, { h: "最高归一化分", w: 8, right: true },
	], rows));
	for (const pop of [6, 7, 8]) {
		const e = ENUM[pop];
		out(`pop=${pop}：最多激活条数示例：${e.bestEntriesNames}；最多档点示例：${e.bestPointsNames}；最高归一化分示例：${e.bestScoreNames}`);
		out(`        激活条数分布：` + e.histEntries.map((c, i) => `${i}条:${pct(c / e.total, 1)}`).filter((x) => !x.endsWith("0.0%")).join(" "));
		out(`        档位点分布：` + e.histPoints.map((c, i) => `${i}点:${pct(c / e.total, 1)}`).filter((x) => !x.endsWith("0.0%")).join(" "));
	}
}

out("\n[C4] 纯种族 / 纯职业阵容（上全部成员，取到 6 人口；看是否「一条线明显最优」）与 4 档数值归一化");
{
	const rows = [];
	for (let si = 0; si < CFG.synList.length; si++) {
		const syn = CFG.synList[si];
		const pop = Math.min(6, syn.members.length);
		const units = syn.members.slice(0, pop).map((id) => ({ id }));
		const ev = evalUnits(CFG, units);
		const activeStr = ev.active ? "" : "";
		// 重新算激活列表
		const counts = new Array(CFG.synList.length).fill(0);
		for (const id of syn.members.slice(0, pop)) for (const s of CFG.synOfChamp[id]) counts[s]++;
		const acts = [];
		for (let s = 0; s < CFG.synList.length; s++) {
			const c = counts[s];
			if (c >= 2) acts.push(`${CFG.synList[s].name}${c >= 4 ? 4 : c >= 3 ? 3 : 2}档`);
		}
		const v4 = syn.vals[2] || 0;
		const rel = syn.stat === "atk" ? v4 / AVG_STAT.atk : syn.stat === "def" ? v4 / AVG_STAT.def : syn.stat === "hp" ? v4 / AVG_STAT.hp : v4 / 100;
		rows.push([
			syn.kind === "race" ? "种族" : "职业", syn.name, syn.members.length, pop,
			acts.join("+") || "-", ev.entries, ev.points,
			`${syn.stat} +${v4}${syn.pct ? "%" : ""}`,
			pct(rel, 0),
		]);
	}
	out(table([
		{ h: "类", w: 4 }, { h: "羁绊", w: 5 }, { h: "人数", w: 4, right: true }, { h: "上阵", w: 4, right: true },
		{ h: "纯线激活", w: 20 }, { h: "条数", w: 4, right: true }, { h: "档点", w: 4, right: true },
		{ h: "4档效果", w: 11 }, { h: "约合相对增益", w: 8, right: true },
	], rows));
	out("全棋平均基础属性：hp " + f1(AVG_STAT.hp) + " / atk " + f1(AVG_STAT.atk) + " / def " + f1(AVG_STAT.def) + "（来自 data/characters.json，仅作占位数值量级比较，非战斗模拟）。");
	out("同类型严格支配：攻击 刺客+13 > 亡灵+12 > 人类/战士+10；防御 矮人+10 > 守卫+9 > 兽人+7；伤害% 恶魔+18% > 法师+16% > 精灵+14% > 术士+13% > 游侠+10%；生命 野兽+140 > 辅助+120 > 元素+100。");
	out("所有效果都是「全体友军」：一条 2 档只要 2 个成员就能给全队加属性，且上阵名额本来就是战力。因此「纯一条线堆满 4 档」并非天然最优——见 C3 枚举的「最高分」与 C5 实际策略。");
	out("说明：8 人口在当前规则里不可达（基础最高 Lv6=6 人口，Lv7 仅彩蛋且 36 节点 0%）；pop7/8 仅作为容量上限参考。");
}

out("\n[C5] 主模拟阵容实际体验（36 节点；按策略的棋盘羁绊条数/档位分布）");
{
	const rows = [];
	for (const strat of STRATEGIES) {
		const arr = RESULTS[strat.name].snapsByNode[36];
		const b = mean(arr.map((s) => s.boardCount));
		const e = mean(arr.map((s) => s.synEntries));
		const p = mean(arr.map((s) => s.synPoints));
		const t1 = mean(arr.map((s) => s.synT1)), t2 = mean(arr.map((s) => s.synT2)), t3 = mean(arr.map((s) => s.synT3));
		const has2 = fraction(arr, (s) => s.synEntries >= 2);
		const has4 = fraction(arr, (s) => s.synEntries >= 4);
		const tier3Run = fraction(arr, (s) => s.synT3 >= 1);
		const planTier4 = fraction(arr, (s) => s.planRaceTier >= 3 || s.planClassTier >= 3);
		rows.push([
			strat.name, f1(b), f2(e), f1(p), f1(t1), f1(t2), f1(t3),
			pct(has2, 0), pct(has4, 0), pct(tier3Run, 0), pct(planTier4, 0),
		]);
	}
	out(table([
		{ h: "策略", w: 8 }, { h: "棋盘人数", w: 5, right: true }, { h: "激活条目", w: 5, right: true },
		{ h: "档位点", w: 4, right: true }, { h: "2档条", w: 4, right: true }, { h: "3档条", w: 4, right: true }, { h: "4档条", w: 4, right: true },
		{ h: "≥2条%", w: 5, right: true }, { h: "≥4条%", w: 5, right: true }, { h: "有4档%", w: 5, right: true },
		{ h: "目标上阵到4档%", w: 8, right: true },
	], rows));
	out("「激活条目」= 棋盘上 ≥2 人的羁绊条数（种族+职业合计，各 1 条）；「档位点」= 每条按实际档位 1/2/3 计；「目标上阵到4档%」只对 slowD/synergy 有目标种族+职业（棋盘上实际 4 人同族/同职；其余为 0%）。");
}

// ---------------------------------------------------------------------------
// PART D. 玩家体验评估 + what-if 调参
// ---------------------------------------------------------------------------
out("\n" + "=".repeat(118));
out("PART D. 剩余问题量化与 what-if 调参");
out("=".repeat(118));

// What-if 主表：若干变体 × 代表策略
function runVariant(cfg, stratNames, runs, maxNode, stratMap) {
	const res = {};
	for (const sn of stratNames) {
		const strat = (stratMap || STRAT_BY_NAME)[sn];
		const arr = [];
		for (let r = 0; r < runs; r++) {
			const outRun = simulateRun(strat, r, cfg, maxNode);
			arr.push(outRun.snaps[36] || outRun.snaps[maxNode] || makeSnapshot({ gold: outRun.final.gold, level: outRun.final.level, xp: outRun.final.xp, board: [], bench: [], shop: [], pool: Int32Array.from(cfg.copiesOf) }, outRun.m, maxNode, cfg));
		}
		res[sn] = arr;
	}
	return res;
}

out("\n[D1] What-if 经济/卡池/席位/退款（36 节点，每变体 " + WHATIF_RUNS + " 局；与基线同策略同种子对照）");
{
	const variants = [
		{ key: "base", label: "基线(刷新25/收入100/池494/席8/退100%)", ov: {}, strats: ["balanced", "slowD", "synergy"] },
		{ key: "refresh20", label: "刷新 25→20", ov: { refreshCost: 20 }, strats: ["balanced", "slowD", "synergy"] },
		{ key: "refresh30", label: "刷新 25→30", ov: { refreshCost: 30 }, strats: ["balanced", "slowD", "synergy"] },
		{ key: "income70", label: "收入 100→70", ov: { roundGold: 70 }, strats: ["balanced", "slowD", "synergy"] },
		{ key: "xp75", label: "买经验 50金→75XP", ov: { xpGain: 75 }, strats: ["balanced", "slowD", "synergy", "rush"] },
		{ key: "income70_xp75", label: "收入70 + 买经验75XP", ov: { roundGold: 70, xpGain: 75 }, strats: ["balanced", "slowD", "synergy", "rush"] },
		{ key: "bench10", label: "备战席 8→10", ov: { benchSlots: 10 }, strats: ["buy_only", "balanced", "slowD"] },
		{ key: "sell85", label: "1★出售退款 100%→85%", ov: { sellMult: [0.85, 2.9, 8.9] }, strats: ["balanced", "slowD", "synergy"] },
		{ key: "pool15x", label: "副本 ×1.5（总池 742）", ov: { copiesScale: 1.5 }, strats: ["slowD", "synergy"] },
		{ key: "pool05x", label: "副本 ×0.5（总池 247）", ov: { copiesScale: 0.5 }, strats: ["slowD", "synergy"] },
	];
	const rows = [];
	for (const v of variants) {
		const cfg = buildConfig(Object.assign({ key: v.key }, v.ov));
		const res = runVariant(cfg, v.strats, WHATIF_RUNS, 36);
		for (const sn of v.strats) {
			const arr = res[sn];
			const lvl = mean(arr.map((s) => s.level));
			const lv6 = fraction(arr, (s) => s.level >= 6);
			const gold = mean(arr.map((s) => s.gold));
			const xp = mean(arr.map((s) => s.spentXp));
			const ref = mean(arr.map((s) => s.paidRefresh));
			const s3 = mean(arr.map((s) => s.star3));
			const coll = mean(arr.map((s) => s.everOwnedCount));
			const blocked = mean(arr.map((s) => s.blocked));
			const sold = mean(arr.map((s) => s.forcedSell));
			const poolZero = mean(arr.map((s) => s.poolZeroCount));
			const clearLoss = mean(arr.map((s) => s.clearLoss));
			const refund = mean(arr.map((s) => s.refundTotal));
			const entries = mean(arr.map((s) => s.synEntries));
			const p0 = mean(arr.map((s) => s.poolZeroCount));
			rows.push([
				v.label, sn, f2(lvl), pct(lv6, 0), f1(xp), f1(gold), f1(ref), f1(s3), f2(coll), f1(blocked), f1(sold), f2(p0), f1(clearLoss), f1(refund), f2(entries),
			]);
		}
	}
	out(table([
		{ h: "变体", w: 30 }, { h: "策略", w: 8 }, { h: "均级", w: 4, right: true }, { h: "≥Lv6", w: 5, right: true },
		{ h: "买XP", w: 5, right: true }, { h: "末金", w: 5, right: true }, { h: "刷新次数", w: 6, right: true },
		{ h: "3★数", w: 5, right: true }, { h: "图鉴/35", w: 5, right: true }, { h: "阻塞", w: 5, right: true },
		{ h: "卖1★", w: 5, right: true }, { h: "池空id", w: 5, right: true }, { h: "清零损耗", w: 6, right: true },
		{ h: "退款", w: 5, right: true }, { h: "激活条", w: 5, right: true },
	], rows));
	out("说明：what-if 300 局/策略，固定同种子；「池空id」= 36 节点末池内余量为 0 的棋种数；「激活条」= 棋盘上 ≥2 人羁绊条数。");
}

out("\n[D2] What-if 经验曲线：Lv6/Lv7 与神话可达性（36/48 节点；rush 全金买 XP，其他为对照）");
{
	const variants = [
		{ key: "base", label: "基线 50金=50XP / 升级 200/400/800/1600/2800", ov: {} },
		{ key: "xp75", label: "买经验 50金=75XP", ov: { xpGain: 75 } },
		{ key: "cost75", label: "升级成本 ×0.75 (150/300/600/1200/2100)", ov: { xpToNext: [150, 300, 600, 1200, 2100] } },
		{ key: "xp75_income70", label: "收入70 + 买经验75XP", ov: { roundGold: 70, xpGain: 75 } },
		{ key: "xp100_income70", label: "收入70 + 买经验100XP", ov: { roundGold: 70, xpGain: 100 } },
		{ key: "xp75_income80", label: "收入80 + 买经验75XP", ov: { roundGold: 80, xpGain: 75 } },
		{ key: "combo70_75_075", label: "收入70 + 75XP + 升级成本×0.75", ov: { roundGold: 70, xpGain: 75, xpToNext: [150, 300, 600, 1200, 2100] } },
		{ key: "combo70_100_075", label: "收入70 + 100XP + 升级成本×0.75", ov: { roundGold: 70, xpGain: 100, xpToNext: [150, 300, 600, 1200, 2100] } },
	];
	const rows = [];
	for (const v of variants) {
		const cfg = buildConfig(Object.assign({ key: v.key }, v.ov));
		for (const sn of ["rush", "balanced", "synergy"]) {
			const arr = [];
			for (let r = 0; r < 200; r++) {
				const rr = simulateRun(STRAT_BY_NAME[sn], r, cfg, 48);
				arr.push(rr.snaps[36], rr.snaps[48]);
			}
			const a36 = arr.filter((_, i) => i % 2 === 0), a48 = arr.filter((_, i) => i % 2 === 1);
			const first6 = arr.map((s) => s.firstLevelNode[6]).filter((x) => x != null);
			const lv6 = fraction(a36, (s) => s.level >= 6);
			const lv7 = fraction(a48, (s) => s.level >= 7);
			const mythSeen = mean(a36.map((s) => s.pullsByTier[6]));
			const legSeen = mean(a36.map((s) => s.pullsByTier[5]));
			rows.push([
				v.label, sn, f2(mean(a36.map((s) => s.level))), pct(lv6, 0), first6.length ? f1(mean(first6)) : ">48",
				pct(fraction(a48, (s) => s.level >= 6), 0), f1(mean(a36.map((s) => s.spentXp))), f1(mean(a36.map((s) => s.gold))),
				f1(legSeen), f1(mythSeen),
			]);
		}
	}
	out(table([
		{ h: "变体", w: 34 }, { h: "策略", w: 8 }, { h: "36均级", w: 5, right: true }, { h: "36≥Lv6", w: 5, right: true },
		{ h: "首达Lv6节点", w: 7, right: true }, { h: "48≥Lv6", w: 5, right: true }, { h: "买XP", w: 5, right: true },
		{ h: "36末金", w: 5, right: true }, { h: "36传抽", w: 5, right: true }, { h: "36神抽", w: 5, right: true },
	], rows));
	out("关键：基线 36 节点内没有任何买卡策略能到 Lv6（rush 到节点 48 才到），因此神话 2%（仅 Lv6+ 有概率）与 Lv7 概率表在 36 节点内完全不可见；传说的 10%/18% 高概率也在 Lv5/Lv6 才出现。");
}

// 加第 5 成员 what-if（slack=0 的 6 种族 + 3 职业）
out("\n[D3] What-if 给 slack=0 的 4 人羁绊各加 1 名低费（优秀 20 金）成员：静态成本与 4 档达成率变化");
{
	// 6 个新占位：覆盖 6 个 4 人种族；职业自然分到 游侠/术士/辅助 各 +2
	const extras = [
		{ tier: 2, price: 20, origin: "race_精灵", class: "class_游侠", name: "新精灵游侠" },
		{ tier: 2, price: 20, origin: "race_矮人", class: "class_术士", name: "新矮人术士" },
		{ tier: 2, price: 20, origin: "race_恶魔", class: "class_辅助", name: "新恶魔辅助" },
		{ tier: 2, price: 20, origin: "race_亡灵", class: "class_游侠", name: "新亡灵游侠" },
		{ tier: 2, price: 20, origin: "race_野兽", class: "class_术士", name: "新野兽术士" },
		{ tier: 2, price: 20, origin: "race_元素", class: "class_辅助", name: "新元素辅助" },
	];
	const CFG_ADD5 = buildConfig({ key: "add5", extraChamps: extras });
	const targetSynNames = ["精灵", "矮人", "恶魔", "亡灵", "野兽", "元素", "游侠", "术士", "辅助"];
	const rows = [];
	for (const nm of targetSynNames) {
		const si0 = CFG.synList.findIndex((s) => s.name === nm);
		const si1 = CFG_ADD5.synList.findIndex((s) => s.name === nm);
		const c0 = cheapestKMembers(CFG, CFG.synList[si0], 4);
		const c1 = cheapestKMembers(CFG_ADD5, CFG_ADD5.synList[si1], 4);
		const r0 = simulateSynergyChase(CFG, si0, 4, SYNERGY_TRIALS, `add5base|${nm}`);
		const r1 = simulateSynergyChase(CFG_ADD5, si1, 4, SYNERGY_TRIALS, `add5new|${nm}`);
		rows.push([
			nm, CFG.synList[si0].members.length, CFG_ADD5.synList[si1].members.length,
			`${c0.cost}(Lv${requiredLevelForTier(4, c0.maxTier)})`, `${c1.cost}(Lv${requiredLevelForTier(4, c1.maxTier)})`,
			pct(r0.p36, 0), f1(r0.meanNode), pct(r1.p36, 0), f1(r1.meanNode), f0(r1.meanSpend),
		]);
	}
	out(table([
		{ h: "羁绊", w: 6 }, { h: "原人数", w: 4, right: true }, { h: "加后", w: 4, right: true },
		{ h: "原4档最低金(需Lv)", w: 13, right: true }, { h: "加后4档最低金(需Lv)", w: 13, right: true },
		{ h: "原4档达成率", w: 8, right: true }, { h: "原均节点", w: 6, right: true },
		{ h: "加后达成率", w: 8, right: true }, { h: "加后均节点", w: 7, right: true }, { h: "均花费", w: 6, right: true },
	], rows));
	out("说明：占位新增 6 张优秀 20 金（每个 4 人种族 +1；游侠/术士/辅助各 +2，slack 变 1–2）。4 档达成率按同 C2 单追策略（400 局；需 Lv4+）。核心收益：元素/术士/辅助 4 档从「必须 Lv6 神话（36节点 0%）」变成 Lv4 可达；野兽 4 档不再强制传奇；低费组合平均达成节点/花费明显下降。");
}

out("\n[D4] 9 级方案评估（37 棋 / 6 稀有度 / 17 羁绊；基线=6 常规级+7 彩蛋，其余=普通 1~9 级）");
{
	// 累计 XP / 节点时间表（自动 20 XP/节点；半买=每节点约 50 XP 买经验=70；全金买 2 次=120；75XP/次=170）
	const CURVES = [
		{ key: "base", label: "基线 200/400/800/1600/2800 (Lv6 满)", xp: [200, 400, 800, 1600, 2800, 0, 0], maxLv: 6 },
		{ key: "A", label: "9A 延伸 200/400/800/1600/2800/4000/5600/7600", xp: [200, 400, 800, 1600, 2800, 4000, 5600, 7600], maxLv: 9 },
		{ key: "B", label: "9B 线性 150/300/500/750/1000/1250/1500/1750", xp: [150, 300, 500, 750, 1000, 1250, 1500, 1750], maxLv: 9 },
		{ key: "C", label: "9C 紧凑 100/200/400/600/800/1000/1200/1400", xp: [100, 200, 400, 600, 800, 1000, 1200, 1400], maxLv: 9 },
	];
	const xpRows = [];
	for (const cv of CURVES) {
		let cum = 0;
		for (let lv = 2; lv <= 9; lv++) {
			if (lv > cv.maxLv) { xpRows.push([cv.label, "Lv" + lv, "-", "-", "-", "-", "-"]); continue; }
			cum += cv.xp[lv - 2];
			xpRows.push([
				cv.label, "Lv" + lv, f0(cum),
				(cum / 20).toFixed(1), (cum / 70).toFixed(1), (cum / 120).toFixed(1), (cum / 170).toFixed(1),
			]);
		}
	}
	out(table([
		{ h: "曲线", w: 46 }, { h: "目标", w: 4 }, { h: "累计XP", w: 6, right: true },
		{ h: "自动20/节点", w: 9, right: true }, { h: "半买70/节点", w: 9, right: true },
		{ h: "全金120/节点", w: 10, right: true }, { h: "75XP→170/节点", w: 11, right: true },
	], xpRows));
	out("说明：节点数=累计XP/每节点XP（未计起始/超节点）；基线 Lv7 为彩蛋级，不靠 XP 到达。");

	const ODDS_NEW = {
		5: [10, 20, 40, 20, 10, 0],
		6: [5, 10, 25, 40, 18, 2],
		7: [1, 5, 19, 40, 30, 5],
		8: [0, 3, 12, 35, 40, 10],
		9: [0, 0, 5, 25, 50, 20],
	};
	function levelsFor9(xp8, flatOdds) {
		const out = [];
		for (let lv = 1; lv <= 9; lv++) {
			const base = D.levels[lv - 1];
			out.push({
				level: lv,
				xpToNext: lv <= 8 ? xp8[lv - 1] : 0,
				odds: (lv <= 7 ? base.odds : (flatOdds ? ODDS_NEW[7] : ODDS_NEW[lv])).slice(),
			});
		}
		return out;
	}
	const LEVELER = {
		name: "leveler",
		label: "均衡升级(目标1+节点/6, 留50金, 1刷)",
		placeMode: "power",
		act(st, rng, cfg, m, node) {
			const target = Math.min(cfg.rules.maxNormalLevel, 1 + Math.floor(node / 6));
			buyXpTo(st, cfg, m, target, 50);
			const opts = { reserve: 50, allowSell: true, place: "power", priorityFn: scoreBalanced };
			buyFromShop(st, cfg, m, opts);
			if (st.gold - cfg.rules.refreshCost >= 50) {
				spendRefresh(st, rng, cfg, m);
				buyFromShop(st, cfg, m, opts);
			}
			buyXpTo(st, cfg, m, target, 50);
		},
	};
	const E_STRATS = Object.assign({}, STRAT_BY_NAME, { leveler: LEVELER });
	const XP9 = {
		nineA: [200, 400, 800, 1600, 2800, 4000, 5600, 7600],
		nineB: [150, 300, 500, 750, 1000, 1250, 1500, 1750],
		nineC: [100, 200, 400, 600, 800, 1000, 1200, 1400],
		nineC75: [100, 200, 400, 600, 800, 1000, 1200, 1400],
		nineB_flat: [150, 300, 500, 750, 1000, 1250, 1500, 1750],
	};
	const E_VARIANTS = [
		{ key: "base", label: "基线(6常规+7彩蛋)", ov: { maxNormalLevel: 6 } },
		{ key: "nineA", label: "9A 延伸曲线(4000/5600/7600)", ov: { maxNormalLevel: 9 } },
		{ key: "nineB", label: "9B 线性(150..1750, 和 7200)", ov: { maxNormalLevel: 9 } },
		{ key: "nineC", label: "9C 紧凑(100..1400, 和 5700)", ov: { maxNormalLevel: 9 } },
		{ key: "nineC75", label: "9C + 买经验 50金=75XP", ov: { maxNormalLevel: 9, xpGain: 75 } },
		{ key: "nineB_flat", label: "9B + L8/L9 沿用 L7 概率(对照)", ov: { maxNormalLevel: 9 } },
	];
	for (const v of E_VARIANTS) {
		if (XP9[v.key]) {
			v.ov.levels = levelsFor9(XP9[v.key], v.key === "nineB_flat");
		}
	}
	const RUNS_E = 150;
	const rows = [];
	for (const v of E_VARIANTS) {
		const cfg = buildConfig(Object.assign({ key: v.key, maxNormalLevel: 9 }, v.ov));
		if (v.key === "base") cfg.rules.maxNormalLevel = 6;
		for (const sn of ["rush", "leveler", "balanced", "synergy"]) {
			const arr = [];
			for (let r = 0; r < RUNS_E; r++) arr.push(simulateRun(E_STRATS[sn], r, cfg, 48));
			const s36 = arr.map((r) => r.snaps[36]);
			const s48 = arr.map((r) => r.snaps[48]);
			const first = (lv) => {
				const xs = arr.map((r) => r.snaps[36].firstLevelNode[lv]).filter((x) => x != null);
				// firstLevelNode 在 36 快照里是截至 36 的节点；48 可达后再查 final? 用 48 快照的同字段（若快照在 36 冻结则不可靠）
				const xs48 = arr.map((r) => r.snaps[48].firstLevelNode[lv]).filter((x) => x != null);
				return xs48.length ? xs48.reduce((a, b) => a + b, 0) / xs48.length : NaN;
			};
			const firstReach = (lv) => {
				const xs = arr.map((r) => r.snaps[48].firstLevelNode[lv]).filter((x) => x != null && x <= 48);
				return xs.length ? `${f1(mean(xs))}(${pct(xs.length / arr.length, 0)})` : ">48";
			};
			rows.push([
				v.label, sn, f2(mean(s36.map((s) => s.level))), pct(fraction(s36, (s) => s.level >= 6), 0),
				pct(fraction(s36, (s) => s.level >= 7), 0), pct(fraction(s36, (s) => s.level >= 9), 0),
				firstReach(7), firstReach(9),
				f0(mean(s36.map((s) => s.gold))), f0(mean(s36.map((s) => s.spentXp))),
				f1(mean(s36.map((s) => s.pullsByTier[5]))), f1(mean(s36.map((s) => s.pullsByTier[6]))),
				f1(mean(s36.map((s) => s.purchaseByTier[6]))),
				f1(mean(s36.map((s) => s.synEntries))), f2(mean(s48.map((s) => s.level))),
				pct(fraction(s48, (s) => s.level >= 9), 0), f1(mean(s48.map((s) => s.pullsByTier[6]))),
			]);
		}
	}
	out(table([
		{ h: "方案", w: 34 }, { h: "策略", w: 8 }, { h: "36均级", w: 5, right: true }, { h: "≥Lv6", w: 5, right: true },
		{ h: "≥Lv7", w: 5, right: true }, { h: "≥Lv9", w: 5, right: true }, { h: "首Lv7节点(达%)", w: 11, right: true },
		{ h: "首Lv9节点(达%)", w: 11, right: true }, { h: "36末金", w: 5, right: true }, { h: "36买XP", w: 6, right: true },
		{ h: "36传抽", w: 5, right: true }, { h: "36神抽", w: 5, right: true }, { h: "36神买", w: 5, right: true },
		{ h: "36激活条", w: 5, right: true }, { h: "48均级", w: 5, right: true }, { h: "48≥Lv9", w: 5, right: true },
		{ h: "48神抽", w: 5, right: true },
	], rows));
	out("说明：" + RUNS_E + " 局/策略；前 6 行基线=6 常规+7 彩蛋；9A/9B/9C 等均把 Lv7/8/9 当普通等级（新概率 L8 0/3/12/35/40/10、L9 0/0/5/25/50/20）；「神抽」= 商店抽到神话张数（不是买到），「神买」= 买到神话张数。");
}

out("\n[DONE] 总耗时 " + ((Date.now() - t0) / 1000).toFixed(1) + "s；种子 base=0x" + SEED_BASE.toString(16) + "，RUNS=" + RUNS + "/策略，what-if " + WHATIF_RUNS + " 局，商店 " + SHOPS_PER_LEVEL + " 店/级，追星 " + CHASE_TRIALS + " 次/格，羁绊单追 " + SYNERGY_TRIALS + " 局/格。");
out("复现：node tools/sim/analysis/playtest_project_v2.js");
