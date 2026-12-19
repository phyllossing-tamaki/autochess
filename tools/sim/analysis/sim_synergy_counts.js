#!/usr/bin/env node
/*
 * 羁绊 / 角色数量模拟（只看角色、羁绊人数与档位，不看数值效果）
 * 规则对齐 tools/sim/app.js（?data=project），读 tools/sim/data_project.js。
 *
 * 跑法：node tools/sim/analysis/sim_synergy_counts.js
 * 输出：
 *   0. 结构静态统计（成员/档位/slack/顶档最低等级/最省组合价格/矩阵）
 *   1. 强制成型：每羁绊 300 局 × 2 策略（最低等级 / 按稀有度冲等级），48 节点
 *   2. 自然贪心：300 局，48 节点，看自然上手时谁被选、谁被冷落
 * 结论记录见 docs/synergy_roster_sim_findings.md
 */
"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.join(__dirname, "..", "..", "..");
const sb = { window: {} };
vm.runInNewContext(fs.readFileSync(path.join(ROOT, "tools/sim/data_project.js"), "utf8"), sb, { filename: "data_project.js" });
const D = sb.window.SIM_DATA_PROJECT;
const CH = D.champions; // {id,name,tier,price,origin,class}
const byId = Object.fromEntries(CH.map((c) => [c.id, c]));
const originById = Object.fromEntries(D.origins.map((o) => [o.id, o]));
const classById = Object.fromEntries(D.classes.map((c) => [c.id, c]));
const RULES = D.rules;
const LEVELS = D.levels;
const POOL_BY_TIER = RULES.copiesByCost;
const BY_TIER = {};
for (const c of CH) (BY_TIER[c.tier] = BY_TIER[c.tier] || []).push(c);
const TIER_NAME = { 1: "普通", 2: "优秀", 3: "卓越", 4: "英雄", 5: "传说", 6: "神话" };

const DEFS = [];
for (const o of D.origins) DEFS.push({ kind: "origin", def: o });
for (const k of D.classes) DEFS.push({ kind: "class", def: k });
const SYNERGY_DEFS = DEFS.filter((x) => x.def.tiers && x.def.tiers.length);
for (const x of DEFS) x.members = CH.filter((c) => (x.kind === "origin" ? c.origin : c.class) === x.def.id).map((c) => c.id);

// ---------------------------------------------------------------- util
function makeRng(seed) {
	let a = seed >>> 0;
	return function () {
		a |= 0; a = (a + 0x6d2b79f5) | 0;
		let t = Math.imul(a ^ (a >>> 15), 1 | a);
		t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}
function pct(x) { return (x * 100).toFixed(1) + "%"; }
function avg(arr) { return arr.reduce((a, b) => a + b, 0) / (arr.length || 1); }
function median(arr) {
	const s = arr.slice().sort((a, b) => a - b);
	if (!s.length) return null;
	const m = Math.floor(s.length / 2);
	return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
}
function round1(x) { return Math.round(x * 10) / 10; }
function pad(s, n) { s = String(s); let w = 0; for (const ch of s) w += /[\u4e00-\u9fff]/.test(ch) ? 2 : 1; return s + " ".repeat(Math.max(0, n - w)); }

// ---------------------------------------------------------------- state
function popCapOf(g) { return Math.max(1, g.level + RULES.popOffset); }
function copiesOf(star) { return Math.pow(3, star - 1); }
function owned1(g, id) { return (g.owned[id] && g.owned[id][1]) || 0; }
function ownedCopiesOf(g, id) {
	const o = g.owned[id]; if (!o) return 0;
	return (o[1] || 0) + 3 * (o[2] || 0) + 9 * (o[3] || 0);
}
function ownedStarObjs(g, id) {
	const o = g.owned[id]; if (!o) return 0;
	return (o[1] || 0) + (o[2] || 0) + (o[3] || 0);
}
function totalUnitObjs(g) {
	let n = 0;
	for (const id in g.owned) { const o = g.owned[id]; n += (o[1] || 0) + (o[2] || 0) + (o[3] || 0); }
	return n;
}
function distinctOwned(g) {
	const out = [];
	for (const id in g.owned) if (ownedStarObjs(g, id) > 0) out.push(id);
	return out;
}
function addUnit(g, id) {
	if (!g.owned[id]) g.owned[id] = { 1: 0, 2: 0, 3: 0 };
	const o = g.owned[id];
	o[1]++;
	while (o[1] >= 3) { o[1] -= 3; o[2]++; }
	while (o[2] >= 3) { o[2] -= 3; o[3]++; }
}

function newGame(rng) {
	const g = { rng, gold: RULES.startGold, level: RULES.startLevel, xp: 0, pool: {}, shop: [], owned: {}, node: 1 };
	for (const c of CH) g.pool[c.id] = POOL_BY_TIER[c.tier - 1];
	rollShop(g, false);
	return g;
}

function drawChampion(g) {
	const odds = LEVELS[g.level - 1].odds;
	const n = odds.length;
	for (let attempt = 0; attempt < 24; attempt++) {
		const r = g.rng() * 100;
		let acc = 0, tierIdx = n - 1;
		for (let i = 0; i < n; i++) { acc += odds[i]; if (r < acc) { tierIdx = i; break; } }
		const tier = tierIdx + 1;
		const all = BY_TIER[tier] || [];
		let total = 0;
		for (const c of all) if (g.pool[c.id] > 0) total += g.pool[c.id];
		if (!total) continue;
		let pick = g.rng() * total;
		for (const c of all) {
			const w = g.pool[c.id];
			if (w <= 0) continue;
			pick -= w;
			if (pick <= 0) { g.pool[c.id]--; return c.id; }
		}
	}
	const avail = CH.filter((c) => g.pool[c.id] > 0);
	if (!avail.length) return null;
	const c = avail[Math.floor(g.rng() * avail.length)];
	g.pool[c.id]--;
	return c.id;
}

function rollShop(g, returnOld) {
	if (returnOld) for (const o of g.shop) if (o && !o.sold) g.pool[o.id]++;
	g.shop = [];
	for (let i = 0; i < RULES.shopSlots; i++) {
		const id = drawChampion(g);
		if (id) g.shop.push({ id, sold: false });
	}
}

function xpNeed(g) { const lv = LEVELS[g.level - 1]; return lv ? lv.xpToNext : 0; }
function gainXp(g, n) {
	if (g.level >= LEVELS.length) { g.xp = 0; return; }
	g.xp += n;
	while (g.level < LEVELS.length) {
		const need = xpNeed(g);
		if (!need || need <= 0 || g.xp < need) break;
		g.xp -= need; g.level++;
	}
	if (g.level >= LEVELS.length) g.xp = 0;
}
function buyXp(g) {
	if (g.gold < RULES.xpCost) return false;
	if (g.level >= LEVELS.length) return false;
	if (!xpNeed(g)) return false;
	g.gold -= RULES.xpCost;
	gainXp(g, RULES.xpGain);
	return true;
}

function refreshShop(g) {
	if (g.gold < RULES.refreshCost) return false;
	g.gold -= RULES.refreshCost;
	rollShop(g, true);
	return true;
}

function canAddUnitObject(g, id) {
	if (totalUnitObjs(g) < popCapOf(g) + RULES.benchSlots) return true;
	return owned1(g, id) >= 2; // 备战席满时只允许能直接三合一的购买
}
function buyFromShop(g, slotIdx) {
	const o = g.shop[slotIdx];
	if (!o || o.sold) return false;
	const c = byId[o.id];
	if (g.gold < c.price) return false;
	if (!canAddUnitObject(g, o.id)) return false;
	g.gold -= c.price;
	o.sold = true;
	addUnit(g, o.id);
	return true;
}

function sellOneUnit(g, id, star) {
	const o = g.owned[id];
	if (!o || !(o[star] > 0)) return false;
	o[star]--;
	const c = byId[id];
	const mult = (RULES.sellMult && RULES.sellMult[star - 1] != null) ? RULES.sellMult[star - 1] : copiesOf(star);
	g.gold += Math.round(c.price * mult);
	g.pool[id] = (g.pool[id] || 0) + copiesOf(star);
	return true;
}

function nextNode(g) {
	const R = RULES.round;
	let interest = 0;
	if (R.interest) interest = Math.min(R.interest.cap, Math.floor(g.gold / R.interest.per) * R.interest.step);
	g.gold += R.gold + interest;
	if (R.xp) gainXp(g, R.xp);
	if (R.freeShop) rollShop(g, true);
	g.node++;
	return interest;
}

// ---------------------------------------------------------------- synergy helpers
function countFor(ids, x) {
	let n = 0;
	for (const id of ids) {
		const c = byId[id];
		if ((x.kind === "origin" ? c.origin : c.class) === x.def.id) n++;
	}
	return n;
}
function tierIndexFor(count, tiers) {
	let idx = -1;
	tiers.forEach((t, i) => { if (count >= t) idx = i; });
	return idx;
}
function activeSynergies(ids) {
	const out = [];
	for (const x of SYNERGY_DEFS) {
		const count = countFor(ids, x);
		const idx = tierIndexFor(count, x.def.tiers);
		if (idx >= 0) out.push({ name: x.def.name, kind: x.kind, count, tier: x.def.tiers[idx], idx, maxIdx: x.def.tiers.length - 1 });
	}
	return out;
}

// ---------------------------------------------------------------- forced synergy
function targetMembers(x) { return x.members; }

function chaseLevelForRarity(rarity) {
	// 在不超过 Lv6 的常规等级里，找该稀有度达到“可追”概率的最低等级
	const wantMin = { 4: 15, 5: 8, 6: 2 }[rarity] || 0;
	let firstAny = -1, firstGood = -1;
	for (let lv = 1; lv <= Math.min(6, LEVELS.length); lv++) {
		const p = LEVELS[lv - 1].odds[rarity - 1] || 0;
		if (p > 0 && firstAny < 0) firstAny = lv;
		if (wantMin > 0 && p >= wantMin && firstGood < 0) firstGood = lv;
	}
	return firstGood > 0 ? firstGood : firstAny;
}

function playForced(x, seed, policy) {
	const rng = makeRng(seed);
	const g = newGame(rng);
	const members = x.members;
	const memberSet = new Set(members);
	const tiers = x.def.tiers;
	const topTier = tiers[tiers.length - 1];
	const neededLevel = Math.max(1, topTier - RULES.popOffset);
	const maxRarity = Math.max(...members.map((id) => byId[id].tier));
	// 顶档“最省组合”需要的最高稀有度（按价格升序取 top 个；成员数==顶档人数时即全员）
	const chosenTop = members.map((id) => byId[id]).sort((a, b) => a.price - b.price).slice(0, topTier);
	const needRarity = Math.max(...chosenTop.map((c) => c.tier));
	let desiredLevel = neededLevel;
	if (policy.chase) {
		const chaseLv = chaseLevelForRarity(needRarity);
		if (chaseLv > 0) desiredLevel = Math.max(desiredLevel, chaseLv);
	}
	desiredLevel = Math.min(desiredLevel, 6); // Lv7 彩蛋不可通过正常 XP 到达

	const reached = new Array(tiers.length).fill(null);
	const snaps = {};
	const records = [];

	const buyTargets = () => {
		for (let i = 0; i < g.shop.length; i++) {
			const o = g.shop[i];
			if (!o || o.sold) continue;
			if (!memberSet.has(o.id)) continue;
			if (ownedStarObjs(g, o.id) > 0) continue; // 只追每个目标 1 只，不买升星复制品
			buyFromShop(g, i);
		}
	};
	const missingIds = () => members.filter((id) => ownedStarObjs(g, id) === 0);

	for (let node = 1; node <= policy.nodes; node++) {
		g.node = node;
		buyTargets();

		// 升人口（必需等级）：允许吃掉利息储备
		while (g.level < neededLevel && g.gold >= RULES.xpCost) buyXp(g);
		// 冲更高等级（传说/神话）：保留 50 金利息
		while (g.level < desiredLevel && g.gold - policy.reserve >= RULES.xpCost) buyXp(g);

		let rolls = 0;
		while (rolls < policy.maxRollsPerNode) {
			const miss = missingIds();
			if (!miss.length) break;
			const keep = Math.max(policy.reserve, ...miss.map((id) => byId[id].price));
			if (g.gold - keep < RULES.refreshCost) break;
			refreshShop(g);
			rolls++;
			buyTargets();
		}

		const have = members.filter((id) => ownedStarObjs(g, id) > 0).length;
		const fielded = Math.min(have, popCapOf(g));
		tiers.forEach((t, i) => { if (reached[i] === null && fielded >= t) reached[i] = node; });
		if (policy.snapNodes.includes(node)) {
			snaps[node] = { level: g.level, gold: g.gold, have, fielded, missing: missingIds(), rolls };
		}
		if (node < policy.nodes) nextNode(g);
	}
	return { reached, snaps, tiers, neededLevel, maxRarity };
}

// ---------------------------------------------------------------- natural greedy
// 棋盘评分：已激活档位优先，其次下一档进度、已上阵羁绊数量
function boardScore(ids) {
	let score = 0;
	for (const x of SYNERGY_DEFS) {
		const cnt = countFor(ids, x);
		const tiers = x.def.tiers;
		const idx = tierIndexFor(cnt, tiers);
		if (idx >= 0) score += 10000 * (idx + 1);
		if (cnt > 0) score += 200; // 有成员就有羁绊面板
		score += cnt * 5;
		for (let i = 0; i < tiers.length; i++) {
			if (cnt < tiers[i]) { score += (tiers[i] - cnt) === 1 ? 120 : 0; break; }
		}
	}
	// 稀有度微调
	for (const id of ids) score += byId[id].tier * 0.1;
	return score;
}
function chooseBoard(g) {
	const ids = distinctOwned(g);
	const cap = popCapOf(g);
	if (ids.length <= cap) return ids.slice();
	// 贪心加入
	let board = [];
	const pool = ids.slice();
	let best = boardScore(board);
	while (board.length < cap && pool.length) {
		let bi = -1, bs = -Infinity;
		for (let i = 0; i < pool.length; i++) {
			const test = board.concat(pool[i]);
			const s = boardScore(test);
			if (s > bs) { bs = s; bi = i; }
		}
		board.push(pool.splice(bi, 1)[0]);
		best = bs;
	}
	// 局部交换
	let improved = true, guard = 0;
	while (improved && guard++ < 40) {
		improved = false;
		for (let bi = 0; bi < board.length && !improved; bi++) {
			for (let pi = 0; pi < pool.length; pi++) {
				const trial = board.slice();
				trial[bi] = pool[pi];
				const s = boardScore(trial);
				if (s > best + 1e-6) {
					const old = board[bi];
					board[bi] = pool[pi];
					pool[pi] = old;
					best = s;
					improved = true;
					break;
				}
			}
		}
	}
	return board;
}

function playNatural(seed, policy) {
	const rng = makeRng(seed);
	const g = newGame(rng);
	const snaps = {};
	const fieldHistory = [];
	let totalFielded = 0, totalOwned = 0, totalGold = 0, maxLevel = 0, reachedLv6 = false;

	function sellWorstForSpace() {
		const board = chooseBoard(g);
		const onBoard = new Set(board);
		// 找备战席里的 1★ 单张、且不在棋盘上的角色
		const cands = [];
		for (const id of distinctOwned(g)) {
			if (onBoard.has(id)) continue;
			const o = g.owned[id];
			if (o[1] === 1) {
				let share = 0;
				const c = byId[id];
				for (const other of distinctOwned(g)) {
					if (other === id) continue;
					const oc = byId[other];
					if (oc.origin === c.origin || oc.class === c.class) share++;
				}
				cands.push({ id, share });
			}
		}
		if (!cands.length) return false;
		cands.sort((a, b) => a.share - b.share);
		return sellOneUnit(g, cands[0].id, 1);
	}

	function buyPhase() {
		let bought = true;
		let guard = 0;
		while (bought && guard++ < 10) {
			bought = false;
			const board = chooseBoard(g);
			const boardSet = new Set(board);
			const owned = distinctOwned(g);
			for (let i = 0; i < g.shop.length; i++) {
				const o = g.shop[i];
				if (!o || o.sold) continue;
				const c = byId[o.id];
				if (g.gold < c.price) continue;
				const haveCopy = ownedCopiesOf(g, o.id) > 0;
				// 购买判断
				let want = false;
				if (haveCopy) want = true; // 追对子/升星
				else if (g.node <= 5 && owned.length < 7) want = true; // 前期先拿
				else {
					// 与已拥有角色共享起源或职业
					for (const id of owned) {
						const oc = byId[id];
						if (oc.origin === c.origin || oc.class === c.class) { want = true; break; }
					}
				}
				if (!want) continue;
				if (!canAddUnitObject(g, o.id)) {
					if (!sellWorstForSpace()) continue;
				}
				if (buyFromShop(g, i)) { bought = true; owned.push(o.id); }
			}
		}
	}

	for (let node = 1; node <= policy.nodes; node++) {
		g.node = node;
		buyPhase();
		// 升级：保留 50 金，有 100 金就买经验
		while (g.level < 6 && g.gold >= 100) { if (!buyXp(g)) break; buyPhase(); }
		// 有余钱刷新
		let rolls = 0;
		while (g.level >= 2 && g.gold >= 125 && rolls < 6) {
			refreshShop(g);
			rolls++;
			buyPhase();
		}
		const board = chooseBoard(g);
		totalFielded += board.length;
		totalOwned += distinctOwned(g).length;
		totalGold += g.gold;
		for (const id of board) fieldHistory.push(id);
		if (g.level > maxLevel) maxLevel = g.level;
		if (g.level >= 6) reachedLv6 = true;
		if (policy.snapNodes.includes(node)) {
			const act = activeSynergies(board);
			snaps[node] = {
				level: g.level, gold: g.gold, pop: popCapOf(g),
				board: board.slice(),
				unique: board.length,
				active: act,
				activeCount: act.length,
				topTierCount: act.filter((a) => a.idx === a.maxIdx).length,
				originPresent: new Set(board.map((id) => byId[id].origin)).size,
				classPresent: new Set(board.map((id) => byId[id].class)).size,
				owned: distinctOwned(g).length,
			};
		}
		if (node < policy.nodes) nextNode(g);
	}
	return { snaps, fieldHistory, totalFielded, totalOwned, totalGold, maxLevel, reachedLv6 };
}

// ---------------------------------------------------------------- 0. 结构统计
function structuralReport() {
	console.log("================ 0. 结构静态统计 ================");
	console.log(`角色 ${CH.length}，起源定义 ${D.origins.length}，职业定义 ${D.classes.length}，常规档位羁绊 ${SYNERGY_DEFS.length} 条`);
	console.log("\n[起源] 成员数 / 成员上限档位 / slack / 顶档等级需求 / 顶档总价 / 稀有度分布");
	for (const x of DEFS.filter((y) => y.kind === "origin")) {
		const members = x.members.map((id) => byId[id]);
		const tiers = x.def.tiers || [];
		const rar = members.map((c) => c.tier).sort((a, b) => a - b).map((t) => TIER_NAME[t]).join(",");
		const top = tiers[tiers.length - 1] || 0;
		const lvNeed = Math.max(1, top - RULES.popOffset);
		const price = members.reduce((a, c) => a + c.price, 0);
		console.log(`${pad(x.def.name, 10)} n=${members.length} tiers=${tiers.join("/") || "-"} slack=${members.length - top} lv=${lvNeed} cost=${price} [${rar}]`);
	}
	console.log("\n[职业] 成员数 / 档位 / slack / 顶档等级需求 / 顶档总价 / 稀有度分布");
	for (const x of DEFS.filter((y) => y.kind === "class")) {
		const members = x.members.map((id) => byId[id]);
		const tiers = x.def.tiers || [];
		const rar = members.map((c) => c.tier).sort((a, b) => a - b).map((t) => TIER_NAME[t]).join(",");
		const top = tiers[tiers.length - 1] || 0;
		const lvNeed = Math.max(1, top - RULES.popOffset);
		const price = members.reduce((a, c) => a + c.price, 0);
		console.log(`${pad(x.def.name, 10)} n=${members.length} tiers=${tiers.join("/") || "-"} slack=${members.length - top} lv=${lvNeed} cost=${price} [${rar}]`);
	}
	console.log("\n[列/行 稀有度分布]");
	const tally = {};
	for (const c of CH) tally[TIER_NAME[c.tier]] = (tally[TIER_NAME[c.tier]] || 0) + 1;
	console.log(tally);

	// 矩阵
	const origins = D.origins, classes = D.classes;
	const grid = {};
	for (const c of CH) { const k = c.origin + "|" + c.class; (grid[k] = grid[k] || []).push(c.name); }
	let nonempty = 0, singles = 0, multi = 0;
	const multiCells = [];
	for (const o of origins) for (const k of classes) {
		const n = (grid[o.id + "|" + k.id] || []).length;
		if (n) { nonempty++; if (n === 1) singles++; else { multi++; multiCells.push(`${o.name}×${k.name}=${n}(${(grid[o.id + "|" + k.id] || []).join("/")})`); } }
	}
	console.log(`\n[矩阵] ${origins.length}×${classes.length}=${origins.length * classes.length} 格；非空 ${nonempty}，单格 ${singles}，多格 ${multi}`);
	console.log("多格：" + multiCells.join("；"));
	const emptyCells = origins.length * classes.length - nonempty;
	console.log(`空格 ${emptyCells}（${pct(emptyCells / (origins.length * classes.length))}）`);

	// 理论“可用人数”与人口
	const pops = LEVELS.map((l) => `Lv${l.level}=${l.level + RULES.popOffset}`);
	console.log("\n人口上限：" + pops.join(" "));
	console.log("羁绊顶档人数 -> 最低等级：" + [...new Set(SYNERGY_DEFS.map((x) => Math.max(...x.def.tiers)))].sort((a, b) => a - b).map((t) => `${t}人=Lv${Math.max(1, t - RULES.popOffset)}`).join(" "));
	// 带 legend 的羁绊
	console.log("\n顶档成员稀有度要求（>=英雄 / 传说 / 神话）：");
	for (const x of SYNERGY_DEFS) {
		const members = x.members.map((id) => byId[id]);
		const top = Math.max(...x.def.tiers);
		// 顶档所需最少高稀有度数量：若成员数==顶档人数则需要全部，否则可选最便宜的 top 个
		const sorted = members.slice().sort((a, b) => a.tier - b.tier);
		const chosen = sorted.slice(0, top);
		const hi = chosen.filter((c) => c.tier >= 4).length;
		const leg = chosen.filter((c) => c.tier >= 5).length;
		const myth = chosen.filter((c) => c.tier >= 6).length;
		const cost = chosen.reduce((a, c) => a + c.price, 0);
		console.log(`${pad(x.def.name, 10)} 顶${top}人 最省组合价格=${cost} 英雄+${hi} 传说+${leg} 神话+${myth}  ${chosen.map((c) => c.name + "(" + TIER_NAME[c.tier] + ")").join("/")}`);
	}
}

// ---------------------------------------------------------------- main
const N_RUNS = 300;
const N_NATURAL = 300;
const policyBase = { nodes: 48, snapNodes: [12, 24, 36, 48], reserve: 50, maxRollsPerNode: 40, chase: false };
const policyChase = Object.assign({}, policyBase, { chase: true });

structuralReport();

console.log("\n================ 1. 强制成型（每羁绊 " + N_RUNS + " 局，48 节点） ================");
console.log("策略：只买目标羁绊各 1 只；升到能吃顶档的人口（并视情况冲 Lv5/6）；保留 50 金利息，多余刷新；看到目标前保留足够金币。");
const targets = SYNERGY_DEFS;
for (const [pname, policy] of [["最低等级", policyBase], ["冲等级", policyChase]]) {
	console.log(`\n---- 策略：${pname} ----`);
	console.log(pad("羁绊", 10) + pad("成员", 5) + pad("档位", 8) + "Lv需求 顶档@24   顶档@36   顶档@48   中位达成节点  各档达成@36");
	const rows = [];
	for (let ti = 0; ti < targets.length; ti++) {
		const x = targets[ti];
		const tiers = x.def.tiers;
		const res = [];
		for (let r = 0; r < N_RUNS; r++) {
			const seed = (0x51a7e5 + ti * 100003 + r * 7919 + (pname === "冲等级" ? 555555 : 0)) >>> 0;
			res.push(playForced(x, seed, policy));
		}
		const rate = (node, tierIdx) => {
			let c = 0;
			for (const rr of res) if (rr.snaps[node] && rr.snaps[node].fielded >= tiers[tierIdx]) c++;
			return c / res.length;
		};
		const topIdx = tiers.length - 1;
		const reachTop = res.map((rr) => rr.reached[topIdx]).filter((v) => v !== null);
		const perTier = tiers.map((t, i) => `${t}人:${pct(rate(36, i))}`).join(" ");
		const row = {
			name: x.def.name,
			n: x.members.length,
			tiers: tiers.join("/"),
			lvNeed: Math.max(1, Math.max(...tiers) - RULES.popOffset),
			r24: rate(24, topIdx), r36: rate(36, topIdx), r48: rate(48, topIdx),
			med: median(reachTop), perTier,
			avgLevel36: avg(res.map((rr) => rr.snaps[36] ? rr.snaps[36].level : 0)),
			avgLevel48: avg(res.map((rr) => rr.snaps[48] ? rr.snaps[48].level : 0)),
			avgGold36: avg(res.map((rr) => rr.snaps[36] ? rr.snaps[36].gold : 0)),
			topIdx
		};
		rows.push(row);
		console.log(pad(row.name, 10) + pad(row.n, 5) + pad(row.tiers, 8) + pad("Lv" + row.lvNeed, 6) +
			pad(pct(row.r24), 9) + pad(pct(row.r36), 9) + pad(pct(row.r48), 9) + pad(row.med == null ? "-" : row.med, 12) + row.perTier);
	}
	console.log("平均等级@36: " + rows.map((r) => `${r.name}=Lv${round1(r.avgLevel36)}`).join(" "));
	console.log("平均等级@48: " + rows.map((r) => `${r.name}=Lv${round1(r.avgLevel48)}`).join(" "));
}

console.log("\n================ 2. 自然贪心（" + N_NATURAL + " 局） ================");
const naturalPolicy = { nodes: 48, snapNodes: [12, 24, 36, 48] };
const naturalRes = [];
for (let r = 0; r < N_NATURAL; r++) naturalRes.push(playNatural((0x9e3779b9 + r * 2654435761) >>> 0, naturalPolicy));
for (const node of [12, 24, 36, 48]) {
	const snaps = naturalRes.map((r) => r.snaps[node]).filter(Boolean);
	const dist = (key) => {
		const m = {};
		for (const s of snaps) { const k = s[key]; m[k] = (m[k] || 0) + 1; }
		return Object.entries(m).sort((a, b) => Number(a[0]) - Number(b[0])).map(([k, v]) => `${k}:${v}`).join(" ");
	};
	console.log(`\n-- 节点 ${node}（${snaps.length} 局）--`);
	console.log(`等级分布 ${dist("level")}`);
	console.log(`场上人数分布 ${dist("unique")}；已激活羁绊数均值 ${round1(avg(snaps.map((s) => s.activeCount)))}，分布 ${dist("activeCount")}；含顶档羁绊数均值 ${round1(avg(snaps.map((s) => s.topTierCount)))}`);
	console.log(`场上起源种类均值 ${round1(avg(snaps.map((s) => s.originPresent)))}，职业种类均值 ${round1(avg(snaps.map((s) => s.classPresent)))}`);
	// 各羁绊出现率 / 顶档率
	const per = {};
	for (const x of SYNERGY_DEFS) per[x.def.name] = { active: 0, top: 0, counts: [] };
	for (const s of snaps) {
		for (const a of s.active) {
			const p = per[a.name];
			if (p) { p.active++; if (a.idx === a.maxIdx) p.top++; p.counts.push(a.count); }
		}
	}
	console.log("各羁绊激活率(至少1档)/顶档率:");
	const line = [];
	for (const x of SYNERGY_DEFS) {
		const p = per[x.def.name];
		if (p.active || p.top) line.push(`${x.def.name} ${pct(p.active / snaps.length)}/${pct(p.top / snaps.length)}`);
	}
	console.log(line.join(" | "));
}
// 角色上场率
const fieldCount = {};
for (const r of naturalRes) for (const id of r.fieldHistory) fieldCount[id] = (fieldCount[id] || 0) + 1;
const totalFieldEvents = naturalRes.reduce((a, r) => a + r.fieldHistory.length, 0);
const charRank = CH.map((c) => ({ name: c.name, id: c.id, tier: c.tier, price: c.price, origin: originById[c.origin].name, cls: classById[c.class].name, n: fieldCount[c.id] || 0, share: (fieldCount[c.id] || 0) / totalFieldEvents }))
	.sort((a, b) => b.n - a.n);
console.log("\n角色上场频次（自然贪心 48 节点，按次数排序）：");
for (const c of charRank) console.log(`${pad(c.id, 8)}${pad(c.name, 10)} ${pad(TIER_NAME[c.tier], 4)} ${pad(c.price + "金", 6)} ${pad(c.origin + "·" + c.cls, 12)} ${pct(c.share)}`);

const originShare = {}, classShare = {};
for (const c of charRank) {
	originShare[c.origin] = (originShare[c.origin] || 0) + c.share;
	classShare[c.cls] = (classShare[c.cls] || 0) + c.share;
}
console.log("\n起源上场占比: " + Object.entries(originShare).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} ${pct(v)}`).join(" | "));
console.log("职业上场占比: " + Object.entries(classShare).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} ${pct(v)}`).join(" | "));
console.log(`自然贪心最高等级：${naturalRes.every((r) => r.maxLevel <= 5) ? "全部 ≤ Lv5" : "有达到 Lv6"}（达到 Lv6 的局数 ${naturalRes.filter((r) => r.reachedLv6).length}/${naturalRes.length}）`);

// 每局最终（节点36）场上羁绊组合样例
console.log("\n节点36 示例 10 局：");
for (let i = 0; i < Math.min(10, naturalRes.length); i++) {
	const s = naturalRes[i].snaps[36];
	if (!s) continue;
	console.log(`#${i + 1} Lv${s.level} 人口${s.pop} 上阵:${s.board.map((id) => byId[id].name).join(",")} => ${s.active.map((a) => a.name + a.tier).join(",")}`);
}
