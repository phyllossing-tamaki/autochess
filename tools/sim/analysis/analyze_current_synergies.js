#!/usr/bin/env node
/* 当前项目数据：起源/职业羁绊分配合理性 + 阵容组合枚举分析。
 * 运行：node tools/sim/analysis/analyze_current_synergies.js [输出文件]
 * 只读 data/*.json，不修改任何数据。
 */
"use strict";
const fs = require("fs");
const path = require("path");
const ROOT = path.resolve(__dirname, "..", "..", "..");
const DATA = path.join(ROOT, "data");
const chars = JSON.parse(fs.readFileSync(path.join(DATA, "characters.json"), "utf8"));
const syns = JSON.parse(fs.readFileSync(path.join(DATA, "synergies.json"), "utf8"));
const effects = JSON.parse(fs.readFileSync(path.join(DATA, "effects.json"), "utf8"));
const effById = Object.fromEntries(effects.map((e) => [e.id, e]));
const ARMOR_K = 10;
const AVG = { atk: 0, hp: 0, def: 0 };
for (const c of chars) { AVG.atk += c.atk; AVG.hp += c.hp; AVG.def += c.def; }
AVG.atk /= chars.length; AVG.hp /= chars.length; AVG.def /= chars.length;

const OUT = [];
function out(s) { OUT.push(s); }

// trait defs (origins = category 种族; classes = 职业; independent classes handled as no-tier)
const traits = [];
for (const s of syns) {
  const tiers = [];
  for (let i = 1; i <= 5; i++) {
    const cnt = Number(s[`tier${i}_count`]);
    if (Number.isFinite(cnt) && cnt > 0) {
      const eid = s[`tier${i}_effect_id`];
      const e = eid ? effById[eid] : null;
      tiers.push({
        count: cnt, effect_id: eid || "", text: s[`tier${i}_effect`] || "",
        stat: e ? e.stat : "", op: e ? e.op : "", value: e ? Number(e.value) : 0,
      });
    }
  }
  const kind = s.category === "职业" ? "class" : "origin";
  const members = chars.filter((c) => (kind === "origin" ? c.race : c.class) === s.name_zh);
  traits.push({ id: s.id, name: s.name_zh, kind, tiers, members: members.map((c) => c.id), independent: (s.tags || "").includes("独立") });
}
const traitByNameKind = Object.fromEntries(traits.map((t) => [`${t.kind}:${t.name}`, t]));
// champion contributions: origin trait id + class trait id (class 独立 has none)
const classNames = new Set(traits.filter((t) => t.kind === "class").map((t) => t.name));
const originNames = new Set(traits.filter((t) => t.kind === "origin" && !t.independent).map((t) => t.name));
const PC = chars.map((c, idx) => ({
  idx, id: c.id, name: c.name_zh, race: c.race, cls: c.class, rarity: c.rarity, cost: c.cost,
  hp: c.hp, atk: c.atk, def: c.def, range: c.range,
  origin: originNames.has(c.race) ? traitByNameKind[`origin:${c.race}`].id : null,
  class: classNames.has(c.class) ? traitByNameKind[`class:${c.class}`].id : null,
}));
const traitIdx = Object.fromEntries(traits.map((t, i) => [t.id, i]));
const TRAIT_N = traits.length;
const championTraitIdx = PC.map((c) => [c.origin, c.class].filter((x) => x != null).map((x) => traitIdx[x]));

function relDefMult(defAdd) {
  const taken0 = 1 - AVG.def / (AVG.def + ARMOR_K);
  const taken1 = 1 - (AVG.def + defAdd) / (AVG.def + defAdd + ARMOR_K);
  return taken0 / taken1;
}
function totalsForCounts(counts) {
  let atk = 0, def = 0, hp = 0, amp = 0;
  const active = [];
  for (let i = 0; i < TRAIT_N; i++) {
    const t = traits[i], c = counts[i];
    if (!t.tiers.length) continue;
    let hit = null;
    for (const tr of t.tiers) if (c >= tr.count) hit = tr;
    if (!hit) continue;
    active.push({ id: t.id, name: t.name, kind: t.kind, count: c, tierCount: hit.count, tierIndex: t.tiers.indexOf(hit) + 1, text: hit.text });
    if (hit.stat === "atk" && hit.op === "add") atk += hit.value;
    else if (hit.stat === "def" && hit.op === "add") def += hit.value;
    else if (hit.stat === "hp" && hit.op === "add") hp += hit.value;
    else if (hit.stat === "amp" && hit.op === "mul_pct") amp += hit.value;
  }
  const dmgMult = ((AVG.atk + atk) / AVG.atk) * (1 + amp / 100);
  const defMult = relDefMult(def);
  const ehpMult = ((AVG.hp + hp) / AVG.hp) * defMult;
  const score = dmgMult * ehpMult - 1; // 相对裸平均单位的综合提升
  return { counts, atk, def, hp, amp, dmgMult, defMult, ehpMult, score, active };
}
function evaluateIds(ids) {
  const counts = new Array(TRAIT_N).fill(0);
  const seen = new Set();
  let cost = 0;
  const units = [];
  for (const id of ids) {
    if (seen.has(id)) continue;
    seen.add(id);
    const ci = PC.findIndex((c) => c.id === id);
    if (ci < 0) continue;
    cost += PC[ci].cost;
    units.push(PC[ci]);
    for (const ti of championTraitIdx[ci]) counts[ti]++;
  }
  const t = totalsForCounts(counts);
  return Object.assign(t, { ids: [...seen], units, cost, pop: [...seen].length });
}
function pct(x, d = 1) { return (100 * x).toFixed(d) + "%"; }

// ---------- 1. trait overview ----------
out("# 当前数据羁绊/阵容分析输出\n");
out(`平均基础属性：hp ${AVG.hp.toFixed(1)} / atk ${AVG.atk.toFixed(1)} / def ${AVG.def.toFixed(1)}；护甲公式减伤 = def/(def+10)（ARMOR_K=10）。`);
out("综合分 = 全队伤害倍率 × 全队有效生命倍率 - 1（仅按 ally_all 占位效果估算，不含技能/射程/站位/星级）。\n");
out("## 1. 羁绊总览（按成员数/档位/成本/顶档价值）\n");
out("| id | 羁绊 | 类别 | 成员 | 人数 | 档位 | 全成员1★总价 | 各档最低成本 | 顶档(效果/估值) | 顶档层级要求 | slack(成员-顶档) |");
out("|---|---|---|---:|---:|---|---:|---|---|---|---:|");
function tierCost(members, count) {
  return members.map((id) => PC.find((c) => c.id === id).cost).sort((a, b) => a - b).slice(0, count).reduce((a, b) => a + b, 0);
}
function effectValueText(tr) {
  if (!tr.stat) return tr.text;
  let rel = "";
  if (tr.stat === "atk" && tr.op === "add") rel = `≈攻击+${(tr.value / AVG.atk * 100).toFixed(1)}%`;
  else if (tr.stat === "hp" && tr.op === "add") rel = `≈生命+${(tr.value / AVG.hp * 100).toFixed(1)}%`;
  else if (tr.stat === "def" && tr.op === "add") rel = `≈有效生命+${((relDefMult(tr.value) - 1) * 100).toFixed(1)}%`;
  else if (tr.stat === "amp" && tr.op === "mul_pct") rel = `≈伤害+${tr.value}%`;
  return `${tr.text}（${rel}）`;
}
for (const t of traits) {
  const allCost = t.members.reduce((a, id) => a + PC.find((c) => c.id === id).cost, 0);
  const tiersStr = t.tiers.map((x) => x.count).join("/");
  const costs = t.tiers.map((x) => `${x.count}人:${tierCost(t.members, x.count)}`).join(" / ");
  const top = t.tiers[t.tiers.length - 1];
  const slack = t.members.length - top.count;
  out(`| ${t.id} | ${t.name}${t.independent ? "(独立)" : ""} | ${t.kind === "origin" ? "起源" : "职业"} | ${t.members.length} | ${t.members.length} | ${tiersStr} | ${allCost} | ${costs} | ${top ? effectValueText(top) : "-"} | Lv${top ? top.count : "-"} | ${slack} |`);
}

// ---------- 2. exact enumeration for pop 4,5,6 ----------
function enumerateTop(pop, topN = 12) {
  const res = [];
  const counts = new Array(TRAIT_N).fill(0);
  const chosen = [];
  function evalCurrent() {
    const t = totalsForCounts(counts);
    // cost quickly
    let cost = 0;
    for (const ci of chosen) cost += PC[ci].cost;
    res.push({ score: t.score, totals: t, ids: chosen.map((i) => PC[i].id), cost, pop });
    // keep res bounded? append & sort periodically
    if (res.length > 50000) { res.sort((a, b) => b.score - a.score); res.length = topN * 20; }
  }
  function dfs(start, depth) {
    if (depth === pop) { evalCurrent(); return; }
    const remain = pop - depth;
    for (let i = start; i <= chars.length - remain; i++) {
      chosen.push(i);
      for (const ti of championTraitIdx[i]) counts[ti]++;
      dfs(i + 1, depth + 1);
      for (const ti of championTraitIdx[i]) counts[ti]--;
      chosen.pop();
    }
  }
  dfs(0, 0);
  res.sort((a, b) => b.score - a.score || a.cost - b.cost);
  // dedup by signature of active traits? keep topN
  return res.slice(0, topN);
}

function fmtLineup(r) {
  const tt = r.totals || r;
  const act = tt.active.map((a) => `${a.name}${a.count}(${a.tierIndex}档:${a.tierCount})`).join(" + ");
  return `[pop${r.pop} cost${r.cost}] score=${pct(r.score)} atk+${tt.atk} def+${tt.def} hp+${tt.hp} amp+${tt.amp}% | ${act} | ${r.ids.map((id) => { const c = PC.find((x) => x.id === id); return `${id} ${c.name}(${c.race}/${c.cls},${c.rarity},${c.cost})`; }).join(", ")}`;
}

out("\n## 2. 按 pop 穷举最优阵容（仅按占位 ally_all 数值综合分，不含战斗模拟）\n");
const BEST = {};
for (const pop of [4, 5, 6]) {
  const top = enumerateTop(pop, 12);
  BEST[pop] = top;
  out(`\n### pop ${pop} Top 12（${pop} 个不同角色；37 选 ${pop} 穷举）`);
  top.forEach((r, i) => out(`${String(i + 1).padStart(2)}. ${fmtLineup(r)}`));
}

// pure origin / class best lineups for each trait (take cheapest members up to pop, or all if <= pop)
out("\n## 3. 纯起源/纯职业阵容（按全成员或最便宜成员，pop 4/5/6/7）\n");
for (const t of traits) {
  if (t.independent) continue;
  for (const pop of [4, 5, 6, 7]) {
    if (t.members.length < Math.min(pop, t.tiers[t.tiers.length - 1].count)) continue;
    const sorted = t.members.slice().sort((a, b) => PC.find((c) => c.id === a).cost - PC.find((c) => c.id === b).cost);
    const use = (t.members.length <= pop) ? sorted : sorted.slice(0, pop);
    if (use.length !== pop) continue;
    const r = evaluateIds(use);
    // top tier achieved?
    const own = t.tiers.filter((x) => r.counts[traitIdx[t.id]] >= x.count).pop();
    out(`- ${t.kind === "origin" ? "起源" : "职业"}·${t.name} pop${pop}: ownTier=${own ? `${own.count}人(${own.text})` : "无"} | score=${pct(r.score)} | ${fmtLineup(r)}`);
  }
}

// ---------- 4. per-slot efficiency of cheap thresholds ----------
out("\n## 4. 关键小档位/组合性价比（人数/成本/价值）\n");
for (const t of traits) {
  if (t.independent) continue;
  for (const tr of t.tiers) {
    const members = t.members.map((id) => PC.find((c) => c.id === id)).sort((a, b) => a.cost - b.cost);
    const pick = members.slice(0, tr.count);
    const cost = pick.reduce((a, c) => a + c.cost, 0);
    const tmp = evaluateIds(pick.map((c) => c.id));
    out(`- ${t.name} ${tr.count}人档：最低 ${cost} 金（${pick.map((c) => `${c.id}${c.name}${c.cost}`).join("+")}）→ ${tr.text}；该批棋自身还会附带：${tmp.active.map((a) => `${a.name}${a.count}(${a.tierIndex}档)`).join(", ") || "无"}；综合分 ${pct(tmp.score)}`);
  }
}

// ---------- 5. count combos / empty synergy coverage ----------
out("\n## 5. 覆盖统计\n");
const origin8 = traits.filter((t) => t.kind === "origin" && !t.independent);
const class7 = traits.filter((t) => t.kind === "class");
out(`- 常规起源 8 个；职业 7 个；独立神话起源 2 个；共 ${traits.length} 条有档位羁绊 + 独立 class 标签（无档位）。`);
out(`- 起源成员数分布：${origin8.map((t) => `${t.name}${t.members.length}`).join(" / ")}`);
out(`- 职业成员数分布：${class7.map((t) => `${t.name}${t.members.length}`).join(" / ")}`);
const cellCounts = {};
for (const c of PC) {
  if (!originNames.has(c.race) || !classNames.has(c.cls)) continue;
  const k = `${c.race}×${c.cls}`;
  cellCounts[k] = (cellCounts[k] || 0) + 1;
}
const multi = Object.entries(cellCounts).filter(([, v]) => v >= 2).sort((a, b) => b[1] - a[1]);
out(`- 非空起源×职业格 ${Object.keys(cellCounts).length} 格（普通 8×7=56 格中）；其中 ≥2 人的重叠格：${multi.map(([k, v]) => `${k}(${v})`).join("、")}`);
out(`- 3 人重叠格（同起源同职业 3 人）：${Object.entries(cellCounts).filter(([, v]) => v === 3).map(([k]) => k).join("、") || "无"}`);
out(`- 顶档人数=成员数（slack 0）的起源：${origin8.filter((t) => t.members.length === t.tiers[t.tiers.length - 1].count).map((t) => `${t.name}${t.tiers[t.tiers.length - 1].count}`).join("、")}`);
out(`- 当前常规等级上限 Lv6：需要 7 人的起源顶档仅 ${origin8.filter((t) => t.tiers[t.tiers.length - 1].count > 6).map((t) => `${t.name}(${t.tiers[t.tiers.length - 1].count})`).join("、") || "无"}。`);

out("\n## 6. 阵容预设（tools/sim/presets.js）\n");
try {
  const vm = require("vm");
  const sb = { window: {} };
  vm.runInNewContext(fs.readFileSync(path.join(__dirname, "..", "presets.js"), "utf8"), sb);
  const presets = sb.window.SIM_LINEUP_PRESETS || [];
  for (const p of presets) {
    const r = evaluateIds(p.units || []);
    const act = r.active.map((a) => `${a.name}${a.count}(${a.tierIndex}档/${a.tierCount}人:${a.text})`).join(" + ");
    out(`- **${p.name}** [${(p.tags || []).join("/")}] pop${r.pop} cost${r.cost} | 综合分 ${pct(r.score)} | 攻+${r.atk} 防+${r.def} 血+${r.hp} 伤害+${r.amp}%`);
    out(`  - 羁绊：${act || "无"}`);
    out(`  - 单位：${r.units.map((u) => `${u.id}${u.name}(${u.race}/${u.cls},${u.rarity},${u.cost})`).join("、")}`);
    out(`  - 备注：${p.note || ""}`);
  }
} catch (e) {
  out("- 读取 presets.js 失败：" + e.message);
}

const text = OUT.join("\n") + "\n";
const outPath = process.argv[2] || path.join(__dirname, "..", "..", "..", "docs", "current_synergy_allocation_analysis.txt");
fs.writeFileSync(outPath, text, "utf8");
console.log("written", outPath, "lines", OUT.length);
