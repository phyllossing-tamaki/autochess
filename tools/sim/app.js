/* 阵容 / 抽卡模拟器 —— 单文件逻辑（无依赖）
 * 数据集：?data=project → window.SIM_DATA_PROJECT（tools/sim/data_project.js，由 build_project_data.py 生成）
 *         默认 → window.SIM_DATA（tools/sim/data.js，6×6 框架）
 * 规则：三合一升星（同 id 同星 ×3 → 下一星；备战席+棋盘混排、优先保留棋盘）；
 *      同 character_id 只计 1 次羁绊（匹配 docs/synergy_rules.md）；
 *      牌池：copiesByCost 数组 = 有限副本（框架 20/15/12/9/9）；null = 无副本上限（项目现状，按稀有度均匀抽 + 空稀有度向下回落）
 *      出售：默认 3^(星-1) 倍价并退回牌池；rules.sellMult 给出时按倍率（项目 1.0 / 2.9 / 8.9，不退牌池）
 */
(function () {
  "use strict";

  const DS_RAW = new URLSearchParams(location.search).get("data");
  const DS = DS_RAW === "project" ? "project" : (DS_RAW === "trial" ? "trial" : "framework");
  const D = DS === "project" ? window.SIM_DATA_PROJECT : (DS === "trial" ? window.SIM_DATA_PROJECT_TRIAL : window.SIM_DATA);
  const CH = D.champions.map((c) => Object.assign({}, c, {
    tier: c.tier != null ? c.tier : c.cost,
    price: c.price != null ? c.price : c.cost,
  }));
  const byId = Object.fromEntries(CH.map((c) => [c.id, c]));
  const originById = Object.fromEntries(D.origins.map((o) => [o.id, o]));
  const classById = Object.fromEntries(D.classes.map((c) => [c.id, c]));
  const TIERS = (D.tiers && D.tiers.length)
    ? D.tiers
    : Array.from({ length: D.levels[0].odds.length }, (_, i) => ({ name: (i + 1) + "费", price: i + 1 }));
  const COLS = 8, ROWS = 4, BENCH_N = D.rules.benchSlots || 9, SHOP_N = D.rules.shopSlots;
  const FINITE = Array.isArray(D.rules.copiesByCost);   // 有限副本池？
  const ROUND = D.rules.round || null;                  // 项目：每节点收入/利息/XP
  const POP_OFFSET = Number(D.rules.popOffset != null ? D.rules.popOffset : 0); // 项目方案 A：人口 = 等级 + 3
  function popCap() { return Math.max(1, S.level + POP_OFFSET); }

  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s == null ? "" : s).replace(/[&<>"]/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[ch]));

  let S = null;
  let toastTimer = null;

  // ---------- state ----------
  function totalPool() { return CH.reduce((a, c) => a + D.rules.copiesByCost[c.tier - 1], 0); }

  // 升星规则：1★=1 张，2★=3 张，3★=9 张
  function copiesOf(star) { return Math.pow(3, star - 1); }

  function freshState() {
    const pool = FINITE ? Object.fromEntries(CH.map((c) => [c.id, D.rules.copiesByCost[c.tier - 1]])) : null;
    S = {
      gold: D.rules.startGold,
      level: D.rules.startLevel,
      xp: 0,
      unlimited: false,
      board: new Array(COLS * ROWS).fill(null),
      bench: new Array(BENCH_N).fill(null),
      shop: new Array(SHOP_N).fill(null),
      pool,
      selected: null,
    };
    rollShop(false);
  }

  // 找出某 id、某星的全部位置（棋盘优先，其次备战席）
  function findSpots(id, star) {
    const spots = [];
    for (let i = 0; i < S.board.length; i++) {
      const u = S.board[i];
      if (u && u.id === id && u.star === star) spots.push({ zone: "board", i });
    }
    for (let i = 0; i < S.bench.length; i++) {
      const u = S.bench[i];
      if (u && u.id === id && u.star === star) spots.push({ zone: "bench", i });
    }
    return spots;
  }

  // 三合一：同 id 同星 ≥3 只 → 下一星（保留优先棋盘位），可连锁（3×2★ → 3★）
  function resolveMerges() {
    const merged = [];
    let changed = true;
    while (changed) {
      changed = false;
      for (const c of CH) {
        for (let star = 1; star <= 2; star++) {
          const spots = findSpots(c.id, star);
          while (spots.length >= 3) {
            const keep = spots.shift();
            const drop1 = spots.shift();
            const drop2 = spots.shift();
            for (const sp of [drop1, drop2]) {
              const arr = sp.zone === "bench" ? S.bench : S.board;
              arr[sp.i] = null;
            }
            const keepArr = keep.zone === "bench" ? S.bench : S.board;
            keepArr[keep.i].star = star + 1;
            merged.push({ id: c.id, star: star + 1 });
            changed = true;
          }
        }
      }
    }
    if (S.selected) {
      const arr = S.selected.zone === "board" ? S.board : S.bench;
      if (!arr[S.selected.index]) S.selected = null;
    }
    return merged;
  }

  // ---------- 抽卡 ----------
  function weightedIndex(odds) {
    const r = Math.random() * 100;
    let acc = 0;
    for (let i = 0; i < odds.length; i++) { acc += odds[i]; if (r < acc) return i; }
    return odds.length - 1;
  }

  function drawChampion() {
    const odds = D.levels[S.level - 1].odds;
    if (!FINITE) {
      // 项目现状：按稀有度均匀抽，允许重复；空稀有度先向下回落，再向上（对齐 RunState._candidates_for）
      const tier = weightedIndex(odds) + 1;
      let list = CH.filter((c) => c.tier === tier);
      for (let k = tier - 1; k >= 1 && !list.length; k--) list = CH.filter((c) => c.tier === k);
      for (let k = tier + 1; k <= TIERS.length && !list.length; k++) list = CH.filter((c) => c.tier === k);
      if (!list.length) return null;
      return list[Math.floor(Math.random() * list.length)].id;
    }
    for (let t = 0; t < 24; t++) {
      const tier = weightedIndex(odds) + 1;
      const list = CH.filter((c) => c.tier === tier && S.pool[c.id] > 0);
      if (!list.length) continue;
      let total = list.reduce((a, c) => a + S.pool[c.id], 0);
      let r = Math.random() * total;
      for (const c of list) {
        r -= S.pool[c.id];
        if (r <= 0) { S.pool[c.id] -= 1; return c.id; }
      }
    }
    const avail = CH.filter((c) => S.pool[c.id] > 0);
    if (!avail.length) return null;
    const c = avail[Math.floor(Math.random() * avail.length)];
    S.pool[c.id] -= 1;
    return c.id;
  }

  function rollShop(returnOld) {
    if (FINITE && returnOld) {
      S.shop.forEach((o) => { if (o && !o.sold) S.pool[o.id] += 1; });
    }
    S.shop = new Array(SHOP_N).fill(null);
    for (let i = 0; i < SHOP_N; i++) {
      const id = drawChampion();
      if (id) S.shop[i] = { id, sold: false };
    }
  }

  function refreshShop() {
    if (S.gold < D.rules.refreshCost) return toast("金币不足");
    S.gold -= D.rules.refreshCost;
    rollShop(true);
    renderAll();
  }

  function buySlot(i) {
    const o = S.shop[i];
    if (!o || o.sold) return;
    const c = byId[o.id];
    if (S.gold < c.price) return toast("金币不足");
    const bi = S.bench.findIndex((x) => !x);
    let spots = null;
    if (bi < 0) {
      // 备战席满：只有「能凑出三合一」时才允许买
      spots = findSpots(o.id, 1);
      if (spots.length < 2) return toast("备战席已满");
    }
    S.gold -= c.price;
    let directMerged = false;
    if (bi >= 0) {
      S.bench[bi] = { id: o.id, star: 1 };
    } else {
      // 满席直合：新买的视为第三张 → 保留 1 个 1★ 升 2★，移除另 1 个 1★
      const keep = spots[0];
      const drop = spots[1];
      const dropArr = drop.zone === "bench" ? S.bench : S.board;
      dropArr[drop.i] = null;
      const keepArr = keep.zone === "bench" ? S.bench : S.board;
      keepArr[keep.i].star = 2;
      directMerged = true;
    }
    o.sold = true;
    S.selected = null;
    const merged = resolveMerges();
    if (merged.length) {
      const best = merged[merged.length - 1];
      toast(`三合一：${c.name} → ${"★".repeat(best.star)}`);
    } else if (directMerged) {
      toast(`三合一：${c.name} → ★★`);
    } else {
      toast(`买入 ${c.name}（${c.price} 金）`);
    }
    renderAll();
  }

  // ---------- 经济 ----------
  function buyXp() {
    if (S.gold < D.rules.xpCost) return toast("金币不足");
    if (S.level >= D.levels.length) return toast("已满级");
    const need = D.levels[S.level - 1].xpToNext;
    if (!need || need <= 0) return toast("已是常规最高等级（彩蛋等级请用等级下拉）");
    S.gold -= D.rules.xpCost;
    gainXp(D.rules.xpGain);
    renderAll();
  }

  function gainXp(n) {
    if (S.level >= D.levels.length) { S.xp = 0; return; }
    S.xp += n;
    let leveled = false;
    while (S.level < D.levels.length) {
      const need = D.levels[S.level - 1].xpToNext;
      if (!need || need <= 0 || S.xp < need) break;
      S.xp -= need; S.level += 1; leveled = true;
    }
    if (S.level >= D.levels.length) S.xp = 0;
    if (leveled) toast(`升到 ${S.level} 级`);
  }

  function setLevel(v) {
    S.level = Math.max(1, Math.min(D.levels.length, v));
    S.xp = 0;
    renderAll();
  }

  // 顶部按钮：框架 = +50 金（调试）；项目 = 下一节点（基础 100 + 利息 + 20 XP）
  function onRoundBtn() {
    if (!ROUND) { S.gold += 50; renderAll(); return; }
    let interest = 0;
    if (ROUND.interest) {
      interest = Math.min(ROUND.interest.cap, Math.floor(S.gold / ROUND.interest.per) * ROUND.interest.step);
    }
    S.gold += ROUND.gold + interest;
    let xpMsg = "";
    if (ROUND.xp) { gainXp(ROUND.xp); xpMsg = ` · +${ROUND.xp} XP`; }
    let shopMsg = "";
    if (ROUND.freeShop) { rollShop(true); shopMsg = " · 免费开店"; }
    toast(`节点结算：+${ROUND.gold}${interest ? " +" + interest + " 利息" : ""}${xpMsg}${shopMsg}`);
    renderAll();
  }

  // ---------- 选择 / 移动 / 出售 ----------
  function boardUnits() { return S.board.filter(Boolean); }
  function boardCount() { return boardUnits().length; }

  function moveSelectedTo(destZone, destIndex) {
    const sel = S.selected;
    if (!sel) return false;
    const srcArr = sel.zone === "board" ? S.board : S.bench;
    const dstArr = destZone === "board" ? S.board : S.bench;
    const moving = srcArr[sel.index];
    if (!moving) { S.selected = null; return false; }
    const target = dstArr[destIndex] || null;
    if (destZone === "board" && sel.zone === "bench" && !target) {
      if (!S.unlimited && boardCount() >= popCap()) { toast(`人口已满（${boardCount()}/${popCap()}）`); return false; }
    }
    if (sel.zone === destZone && sel.index === destIndex) { S.selected = null; return true; }
    dstArr[destIndex] = moving;
    srcArr[sel.index] = target;
    S.selected = { zone: destZone, index: destIndex };
    return true;
  }

  function onBenchClick(i) {
    const u = S.bench[i];
    if (S.selected) {
      if (S.selected.zone === "bench" && S.selected.index === i) { S.selected = null; renderAll(); return; }
      moveSelectedTo("bench", i);
      renderAll(); return;
    }
    if (u) { S.selected = { zone: "bench", index: i }; renderAll(); }
  }

  function onBoardClick(i) {
    const u = S.board[i];
    if (S.selected) {
      if (S.selected.zone === "board" && S.selected.index === i) { S.selected = null; renderAll(); return; }
      moveSelectedTo("board", i);
      renderAll(); return;
    }
    if (u) { S.selected = { zone: "board", index: i }; renderAll(); }
  }

  function sellUnit(zone, idx) {
    const arr = zone === "bench" ? S.bench : S.board;
    const u = arr[idx];
    if (!u) return;
    const c = byId[u.id];
    const mult = (D.rules.sellMult && D.rules.sellMult[u.star - 1] != null) ? D.rules.sellMult[u.star - 1] : copiesOf(u.star);
    const refund = Math.round(c.price * mult);
    arr[idx] = null;
    if (FINITE) S.pool[u.id] += copiesOf(u.star);
    S.gold += refund;
    if (S.selected && S.selected.zone === zone && S.selected.index === idx) S.selected = null;
    toast(`出售 ${"★".repeat(u.star)} ${c.name} +${refund} 金` + (FINITE ? `（返 ${copiesOf(u.star)} 张）` : ""));
    renderAll();
  }

  // ---------- 渲染 ----------
  function toast(msg) {
    const t = $("toast");
    t.textContent = msg;
    t.classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => t.classList.remove("show"), 1400);
  }

  function unitEl(c, selected, star) {
    const st = star || 1;
    const el = document.createElement("div");
    el.className = `unit c${c.tier}${selected ? " sel" : ""}${st > 1 ? " s" + st : ""}`;
    el.innerHTML = `<span class="ustar s${st}">${"★".repeat(st)}</span><span class="ucost">${c.price}</span>
      <div class="uname">${esc(c.name)}</div>
      <div class="utags">${esc(originById[c.origin].name)}·${esc(classById[c.class].name)}</div>`;
    el.addEventListener("mouseenter", () => highlightSyn(c.origin, c.class, true));
    el.addEventListener("mouseleave", () => highlightSyn(c.origin, c.class, false));
    return el;
  }

  function highlightSyn(originId, classId, on) {
    document.querySelectorAll(`.syn[data-syn="origin:${originId}"], .syn[data-syn="class:${classId}"]`)
      .forEach((el) => el.classList.toggle("hl", on));
  }

  function renderStats() {
    $("stGold").textContent = S.gold;
    $("stLvl").textContent = S.level;
    const pop = boardCount();
    $("stPop").textContent = S.unlimited ? `${pop}/∞` : `${pop}/${popCap()}`;
    const lv = D.levels[S.level - 1];
    $("stXp").textContent = (lv.xpToNext > 0) ? `${S.xp}/${lv.xpToNext}` : (S.level >= D.levels.length ? "MAX" : "彩蛋级");
    $("levelSel").value = String(S.level);
    $("unlim").checked = S.unlimited;
    $("odds").innerHTML = lv.odds.map((p, i) => `<span class="od c${i + 1}${p ? "" : " zero"}">${esc(TIERS[i] ? TIERS[i].name : (i + 1))} ${p}%</span>`).join("");
    if (FINITE) {
      $("poolInfo").textContent = `· 牌池 ${Object.values(S.pool).reduce((a, b) => a + b, 0)}/${totalPool()}`;
    } else {
      $("poolInfo").textContent = `· ${D.rules.poolLabel || "无副本上限"}`;
    }
    if (S.selected) {
      const arr = S.selected.zone === "board" ? S.board : S.bench;
      const u = arr[S.selected.index];
      if (u) {
        const c = byId[u.id];
        $("selHint").textContent = `已选 ${c.name}（${originById[c.origin].name}·${classById[c.class].name}）→ 点目标格移动/交换，再点取消`;
      } else {
        $("selHint").textContent = "";
      }
    } else {
      $("selHint").textContent = "";
    }
  }

  function renderBoard() {
    const box = $("board");
    box.innerHTML = "";
    for (let i = 0; i < S.board.length; i++) {
      const u = S.board[i];
      const cell = document.createElement("div");
      cell.className = "cell";
      if (u) {
        const c = byId[u.id];
        const selected = S.selected && S.selected.zone === "board" && S.selected.index === i;
        cell.appendChild(unitEl(c, selected, u.star));
      }
      cell.addEventListener("click", () => onBoardClick(i));
      cell.addEventListener("contextmenu", (e) => { e.preventDefault(); sellUnit("board", i); });
      box.appendChild(cell);
    }
  }

  function renderBench() {
    const box = $("bench");
    box.innerHTML = "";
    box.style.gridTemplateColumns = `repeat(${BENCH_N}, 1fr)`;
    for (let i = 0; i < S.bench.length; i++) {
      const u = S.bench[i];
      const slot = document.createElement("div");
      slot.className = "bslot";
      if (u) {
        const c = byId[u.id];
        const selected = S.selected && S.selected.zone === "bench" && S.selected.index === i;
        slot.appendChild(unitEl(c, selected, u.star));
      }
      slot.addEventListener("click", () => onBenchClick(i));
      slot.addEventListener("contextmenu", (e) => { e.preventDefault(); sellUnit("bench", i); });
      box.appendChild(slot);
    }
  }

  function renderShop() {
    const box = $("shop");
    box.innerHTML = "";
    S.shop.forEach((o, i) => {
      const card = document.createElement("div");
      if (!o) {
        card.className = "shopCard empty";
        card.textContent = "—";
        box.appendChild(card);
        return;
      }
      const c = byId[o.id];
      card.className = `shopCard c${c.tier}${o.sold ? " sold" : ""}`;
      if (!o.sold && S.gold < c.price) card.classList.add("cant");
      card.innerHTML = `
        <div class="scTop"><span class="scName">${esc(c.name)}</span><span class="scCost">${c.price} 金</span></div>
        <div class="scTags"><span class="tag o">${esc(originById[c.origin].name)}</span><span class="tag k">${esc(classById[c.class].name)}</span></div>
        <div class="scFoot">${o.sold ? "已购买" : "点击购买"}</div>`;
      if (!o.sold) card.addEventListener("click", () => buySlot(i));
      box.appendChild(card);
    });
  }

  function synergyInfo() {
    const ids = [...new Set(boardUnits().map((u) => u.id))];
    const build = (defs, prop) => defs.map((def) => {
      const count = ids.filter((id) => byId[id][prop] === def.id).length;
      let active = -1;
      const tiers = def.tiers || [];
      tiers.forEach((t, i) => { if (count >= t) active = i; });
      const next = active + 1 < tiers.length ? active + 1 : -1;
      return { def, count, active, next };
    });
    return { origins: build(D.origins, "origin"), classes: build(D.classes, "class") };
  }

  function renderSynergies() {
    const info = synergyInfo();
    const anyTiers = [...D.origins, ...D.classes].some((d) => d.tiers && d.tiers.length);
    const activeCount = (l) => l.filter((x) => x.active >= 0).length;
    if (anyTiers) {
      $("synSum").textContent = `已激活 ${activeCount(info.origins) + activeCount(info.classes)} / ${D.origins.length + D.classes.length}`;
    } else {
      const present = [...info.origins, ...info.classes].filter((x) => x.count > 0).length;
      $("synSum").textContent = `档位待填 · 已上阵 ${present} 个羁绊（共 ${D.origins.length + D.classes.length} 条）`;
    }
    const onScore = (x) => ((x.def.tiers && x.def.tiers.length) ? Number(x.active >= 0) : Number(x.count > 0));
    const cmp = (a, b) => (onScore(b) - onScore(a)) || (b.count - a.count) || a.def.name.localeCompare(b.def.name, "zh");
    const row = (x, kind) => {
      const def = x.def, count = x.count, active = x.active, next = x.next;
      const tiers = def.tiers || [];
      const hasTiers = tiers.length > 0;
      const on = hasTiers ? active >= 0 : count > 0;
      const tiersHtml = hasTiers
        ? tiers.map((t, i) => `<span class="tp${i === active ? " hit" : (i < active ? " past" : "")}">${t}</span>`).join("")
        : "";
      let eff;
      if (hasTiers) {
        eff = on ? def.effects[active] : (count === 0 ? "未上阵" : `未激活 · 再上 ${tiers[0] - count} 名`);
      } else {
        eff = count === 0 ? "未上阵" : `${count} 名（档位/效果未定义）`;
      }
      const nxt = (hasTiers && on) ? (next >= 0 ? `下一档 ${tiers[next]}：还差 ${tiers[next] - count} 名` : "已满档") : "";
      const ph = def.placeholder ? `<i class="ph-tag">占位</i>` : "";
      return `<div class="syn${on ? " on" : ""}" data-syn="${kind}:${def.id}">
        <div class="sh"><span class="sname">${esc(def.name)}${ph}</span>${tiersHtml ? `<span class="tiers">${tiersHtml}</span>` : ""}<span class="cnt">${count}</span></div>
        <div class="seff">${esc(eff)}</div>
        ${nxt ? `<div class="snext">${esc(nxt)}</div>` : ""}
      </div>`;
    };
    $("synergies").innerHTML =
      `<div class="sgTitle">${DS !== "framework" ? "种族（起源）" : "起源"}</div>` + info.origins.sort(cmp).map((x) => row(x, "origin")).join("") +
      `<div class="sgTitle">${DS !== "framework" ? "职业" : "职业"}</div>` + info.classes.sort(cmp).map((x) => row(x, "class")).join("");
  }

  function renderMatrix() {
    let html = `<table><thead><tr><th></th>${D.classes.map((k) => `<th>${esc(k.name)}${(k.tiers && k.tiers.length) ? `<small>${k.tiers.join("/")}</small>` : ""}</th>`).join("")}</tr></thead><tbody>`;
    for (const o of D.origins) {
      html += `<tr><th>${esc(o.name)}${o.placeholder ? ' <i class="ph-tag">占位</i>' : ""}${(o.tiers && o.tiers.length) ? `<small>${o.tiers.join("/")}</small>` : ""}</th>`;
      for (const k of D.classes) {
        const n = CH.filter((c) => c.origin === o.id && c.class === k.id).length;
        html += `<td class="${n === 0 ? "z" : (n >= 2 ? "two" : "")}">${n}</td>`;
      }
      html += `</tr>`;
    }
    html += `</tbody></table>`;
    $("matrix").innerHTML = html;
  }

  function renderAll() {
    renderStats();
    renderBoard();
    renderBench();
    renderShop();
    renderSynergies();
    renderMatrix();
  }

  // ---------- 角色羁绊表编辑器（项目现状） ----------
  const EDITOR_ENABLED = DS === "project";
  let ORIG = null;

  function snapshotData() {
    return {
      chars: Object.fromEntries(CH.map((c) => [c.id, { name: c.name, origin: c.origin, class: c.class }])),
      defs: Object.fromEntries([...D.origins, ...D.classes].map((d) => [
        d.id, { tiers: (d.tiers || []).slice(), effects: (d.effects || []).slice() },
      ])),
    };
  }
  function ensureOrig() { if (!ORIG) ORIG = snapshotData(); }
  function originName(c) { return (originById[c.origin] || {}).name || c.origin; }
  function className(c) { return (classById[c.class] || {}).name || c.class; }
  function defById(kind, id) { return (kind === "origin" ? originById : classById)[id]; }
  function membersOfDef(kind, defId) {
    return CH.filter((c) => (kind === "origin" ? c.origin : c.class) === defId).length;
  }
  function isCharChanged(c) {
    const o = ORIG && ORIG.chars[c.id];
    return !!o && (c.name !== o.name || c.origin !== o.origin || c.class !== o.class);
  }
  function isDefChanged(def) {
    const o = ORIG && ORIG.defs[def.id];
    if (!o) return false;
    return JSON.stringify(o.tiers) !== JSON.stringify(def.tiers || [])
      || JSON.stringify(o.effects) !== JSON.stringify(def.effects || []);
  }
  function editorDefs() {
    const list = [];
    D.origins.forEach((d) => {
      const has = (ORIG && ORIG.defs[d.id] && ORIG.defs[d.id].tiers.length) || (d.tiers && d.tiers.length);
      if (has) list.push({ def: d, kind: "origin" });
    });
    D.classes.forEach((d) => {
      const has = (ORIG && ORIG.defs[d.id] && ORIG.defs[d.id].tiers.length) || (d.tiers && d.tiers.length);
      if (has) list.push({ def: d, kind: "class" });
    });
    return list;
  }

  function renderCharTable() {
    const wrap = $("charTable");
    if (!wrap) return;
    let html = `<table class="ed-table"><thead><tr><th>id</th><th>名称</th><th>稀有度</th><th>价格</th><th>起源</th><th>职业</th></tr></thead><tbody>`;
    for (const c of CH) {
      const tierName = (TIERS[c.tier - 1] || {}).name || c.tier;
      html += `<tr data-cid="${esc(c.id)}">
        <td class="id">${esc(c.id)}</td>
        <td><input class="name-in" type="text" value="${esc(c.name)}"></td>
        <td class="num">${esc(tierName)}</td>
        <td class="num">${c.price}</td>
        <td><select class="origin-sel">${D.origins.map((o) => `<option value="${esc(o.id)}"${o.id === c.origin ? " selected" : ""}>${esc(o.name)}</option>`).join("")}</select></td>
        <td><select class="class-sel">${D.classes.map((k) => `<option value="${esc(k.id)}"${k.id === c.class ? " selected" : ""}>${esc(k.name)}</option>`).join("")}</select></td>
      </tr>`;
    }
    html += "</tbody></table>";
    wrap.innerHTML = html;
    wrap.querySelectorAll("tr[data-cid]").forEach((tr) => {
      const c = byId[tr.dataset.cid];
      const nameIn = tr.querySelector(".name-in");
      const originSel = tr.querySelector(".origin-sel");
      const classSel = tr.querySelector(".class-sel");
      const refresh = () => {
        tr.classList.toggle("changed", isCharChanged(c));
        renderAll();
        updateSynCounts();
        updateEditorSummary();
      };
      nameIn.addEventListener("input", () => { c.name = nameIn.value; refresh(); });
      originSel.addEventListener("change", () => { c.origin = originSel.value; refresh(); });
      classSel.addEventListener("change", () => { c.class = classSel.value; refresh(); });
      tr.classList.toggle("changed", isCharChanged(c));
    });
  }

  function applySynRow(tr) {
    const def = defById(tr.dataset.kind, tr.dataset.did);
    if (!def) return;
    const tiers = [];
    const effects = [];
    tr.querySelectorAll(".tier-cell").forEach((cell) => {
      const cnt = Number.parseInt(cell.querySelector(".cnt-in").value, 10);
      if (Number.isFinite(cnt) && cnt > 0) {
        tiers.push(cnt);
        effects.push(cell.querySelector(".eff-in").value);
      }
    });
    def.tiers = tiers;
    def.effects = effects;
    tr.classList.toggle("changed", isDefChanged(def));
    renderAll();
    updateSynCounts();
    updateEditorSummary();
  }

  function renderSynTable() {
    const wrap = $("synTable");
    if (!wrap) return;
    const tierHeads = [1, 2, 3, 4, 5].map((n) => `<th>${n} 档（人数 / 效果）</th>`).join("");
    let html = `<table class="ed-table"><thead><tr><th>羁绊</th><th>类别</th><th>成员</th>${tierHeads}</tr></thead><tbody>`;
    for (const { def, kind } of editorDefs()) {
      const tiers = def.tiers || [];
      const effects = def.effects || [];
      html += `<tr data-did="${esc(def.id)}" data-kind="${kind}">
        <td>${esc(def.name)}</td><td class="ed-kind">${kind === "origin" ? "起源" : "职业"}</td><td class="ed-members">0</td>
        ${[0, 1, 2, 3, 4].map((i) => `<td class="tier-cell" data-slot="${i}">
          <div class="tc-row"><input class="cnt-in" type="number" min="0" max="99" value="${tiers[i] != null ? tiers[i] : ""}" placeholder="—"></div>
          <input class="eff-in" type="text" value="${esc(effects[i] != null ? effects[i] : "")}" placeholder="效果文本">
        </td>`).join("")}
      </tr>`;
    }
    html += "</tbody></table>";
    wrap.innerHTML = html;
    wrap.querySelectorAll("tr[data-did]").forEach((tr) => {
      tr.addEventListener("input", (e) => {
        if (e.target.classList.contains("cnt-in") || e.target.classList.contains("eff-in")) applySynRow(tr);
      });
      tr.addEventListener("change", (e) => {
        if (e.target.classList.contains("cnt-in")) applySynRow(tr);
      });
      tr.classList.toggle("changed", isDefChanged(defById(tr.dataset.kind, tr.dataset.did)));
    });
  }

  function updateSynCounts() {
    const warn = [];
    document.querySelectorAll("#synTable tr[data-did]").forEach((tr) => {
      const kind = tr.dataset.kind;
      const def = defById(kind, tr.dataset.did);
      if (!def) return;
      const count = membersOfDef(kind, def.id);
      const mEl = tr.querySelector(".ed-members");
      if (mEl) mEl.textContent = String(count);
      const maxNeed = (def.tiers || []).length ? def.tiers[def.tiers.length - 1] : 0;
      tr.classList.toggle("warn-row", maxNeed > count);
      if (maxNeed > count) warn.push(`${def.name}${maxNeed}>${count}`);
      tr.querySelectorAll(".tier-cell").forEach((cell) => {
        const cnt = Number.parseInt(cell.querySelector(".cnt-in").value, 10);
        cell.classList.toggle("bad", Number.isFinite(cnt) && cnt > count);
      });
      tr.classList.toggle("changed", isDefChanged(def));
    });
    return warn;
  }

  function updateEditorSummary() {
    const box = $("editorSummary");
    if (!box) return;
    const warn = updateSynCounts();
    const changedC = CH.filter(isCharChanged).length;
    const changedS = editorDefs().filter((x) => isDefChanged(x.def)).length;
    const originChips = D.origins.map((o) => `${esc(o.name)}${membersOfDef("origin", o.id)}`)
      .map((t) => `<span class="ed-chip">${t}</span>`).join("");
    const classChips = D.classes.map((k) => `${esc(k.name)}${membersOfDef("class", k.id)}`)
      .map((t) => `<span class="ed-chip">${t}</span>`).join("");
    const warnChip = warn.length ? `<span class="ed-chip warn">⚠ 顶档人数 &gt; 成员数：${esc(warn.join(" / "))}</span>` : `<span class="ed-chip ok">档位人数均可达</span>`;
    box.innerHTML = `<span class="ed-chip">角色改动 ${changedC}</span><span class="ed-chip">羁绊改动 ${changedS}</span>${warnChip}`
      + `<span class="ed-chip">起源：${originChips.replace(/<span class="ed-chip">/g, "").replace(/<\/span>/g, " / ").replace(/ \/ $/, "")}</span>`
      + `<span class="ed-chip">职业：${classChips.replace(/<span class="ed-chip">/g, "").replace(/<\/span>/g, " / ").replace(/ \/ $/, "")}</span>`;
  }

  function renderEditor() {
    ensureOrig();
    renderCharTable();
    renderSynTable();
    updateEditorSummary();
    const cc = $("charCount");
    if (cc) cc.textContent = `${CH.length} 名角色`;
  }

  function restoreOriginal() {
    if (!ORIG) return;
    for (const c of CH) {
      const o = ORIG.chars[c.id];
      if (!o) continue;
      c.name = o.name; c.origin = o.origin; c.class = o.class;
    }
    for (const { def } of editorDefs()) {
      const o = ORIG.defs[def.id];
      if (!o) continue;
      def.tiers = o.tiers.slice();
      def.effects = o.effects.slice();
    }
    for (const d of [...D.origins, ...D.classes]) {
      const o = ORIG.defs[d.id];
      if (o) { d.tiers = o.tiers.slice(); d.effects = o.effects.slice(); }
    }
  }

  function openEditor() {
    if (!EDITOR_ENABLED) return;
    ensureOrig();
    $("editorDrawer").classList.remove("hidden");
    $("editorMask").classList.remove("hidden");
    renderEditor();
  }
  function closeEditor() {
    const d = $("editorDrawer");
    if (d) d.classList.add("hidden");
    const m = $("editorMask");
    if (m) m.classList.add("hidden");
  }
  function resetEditor() {
    restoreOriginal();
    renderAll();
    renderEditor();
    toast("已重置为当前数据文件内容");
  }

  function buildPatch() {
    ensureOrig();
    const characters = [];
    for (const c of CH) {
      if (!isCharChanged(c)) continue;
      characters.push({ id: c.id, name_zh: c.name, race: originName(c), class: className(c) });
    }
    const synergies = [];
    for (const { def, kind } of editorDefs()) {
      if (!isDefChanged(def)) continue;
      synergies.push({
        name: def.name,
        category: kind === "origin" ? "种族" : "职业",
        tiers: (def.tiers || []).slice(),
        effects: (def.effects || []).slice(),
      });
    }
    return { characters, synergies };
  }

  function downloadPatch() {
    const patch = buildPatch();
    if (!patch.characters.length && !patch.synergies.length) { toast("没有修改"); return; }
    const blob = new Blob([JSON.stringify(patch, null, 2) + "\n"], { type: "application/json" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = "roster_patch.json";
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 1500);
    toast(`已下载 roster_patch.json（角色 ${patch.characters.length} / 羁绊 ${patch.synergies.length}）`);
  }

  async function savePatch() {
    const patch = buildPatch();
    if (!patch.characters.length && !patch.synergies.length) { toast("没有修改"); return; }
    try {
      const res = await fetch("/api/save_roster", {
        method: "POST",
        headers: { "Content-Type": "application/json; charset=utf-8" },
        body: JSON.stringify(patch),
      });
      if (!res.ok) throw new Error("HTTP " + res.status);
      const j = await res.json();
      if (!j.ok) throw new Error(j.error || "save failed");
      ORIG = snapshotData();
      renderEditor();
      toast(`已保存并重生成 data_project.js（角色 ${j.changed_characters} / 羁绊 ${j.changed_synergies}）`);
    } catch (e) {
      toast("直接保存失败：请运行 python tools/sim/edit_server.py 后打开 http://127.0.0.1:8765/?data=project；或先「下载补丁 JSON」");
    }
  }

  function initEditor() {
    const btn = $("btnEditor");
    if (!btn) return;
    if (!EDITOR_ENABLED) { btn.classList.add("hidden"); return; }
    ensureOrig();
    btn.addEventListener("click", openEditor);
    const close = $("btnEditorClose");
    if (close) close.addEventListener("click", closeEditor);
    const mask = $("editorMask");
    if (mask) mask.addEventListener("click", closeEditor);
    const reset = $("btnEditorReset");
    if (reset) reset.addEventListener("click", resetEditor);
    const exp = $("btnEditorExport");
    if (exp) exp.addEventListener("click", downloadPatch);
    const save = $("btnEditorSave");
    if (save) save.addEventListener("click", savePatch);
    document.addEventListener("keydown", (e) => { if (e.key === "Escape") closeEditor(); });
  }

  // ---------- 阵容预设（项目现状） ----------
  const PRESETS = Array.isArray(window.SIM_LINEUP_PRESETS) ? window.SIM_LINEUP_PRESETS : [];
  function applyPreset(presetId) {
    const p = PRESETS.find((x) => x.id === presetId);
    if (!p) return false;
    const ids = (p.units || []).filter((id) => byId[id]);
    if (!ids.length) { toast("预设内角色 id 在当前数据中不存在"); return false; }
    // 清空棋盘/备战席并摆上预设（1★），不改金币
    S.board = new Array(COLS * ROWS).fill(null);
    S.bench = new Array(BENCH_N).fill(null);
    S.selected = null;
    ids.forEach((id, i) => { if (i < S.board.length) S.board[i] = { id, star: 1 }; });
    const need = ids.length;
    const maxLv = D.levels.length;
    const needLv = Math.max(D.rules.startLevel || 1, need - POP_OFFSET);
    S.level = Math.min(maxLv, needLv);
    S.xp = 0;
    S.unlimited = false;
    const lsel = $("levelSel");
    if (lsel) lsel.value = String(S.level);
    const chk = $("unlim");
    if (chk) chk.checked = false;
    renderAll();
    toast(`已载入预设：${p.name}（${need} 人口，Lv${S.level} / 人口上限 ${popCap()}${need > popCap() ? "，超过人口上限" : ""}）`);
    return true;
  }
  function initPresets() {
    const wrap = $("presetWrap");
    const sel = $("presetSel");
    if (!wrap || !sel) return;
    if (!EDITOR_ENABLED) { wrap.classList.add("hidden"); return; }
    sel.innerHTML = `<option value="">选择预设…</option>` + PRESETS.map((p) =>
      `<option value="${esc(p.id)}">${esc(p.name)}（${(p.units || []).length} 人）</option>`).join("");
    sel.addEventListener("change", () => {
      const id = sel.value;
      if (!id) return;
      applyPreset(id);
      sel.value = "";
    });
  }

  // ---------- boot ----------
  function init() {
    const meta = D.meta || {};
    if ($("badge")) $("badge").textContent = meta.name || (DS === "project" ? "项目现状" : (DS === "trial" ? "试调版备份（2026-12-19）" : "框架 6×6"));
    document.title = "阵容 / 抽卡模拟器 · " + (meta.name || (DS === "project" ? "项目现状" : (DS === "trial" ? "试调版备份（2026-12-19）" : "6×6 框架")));

    const sel = $("levelSel");
    sel.innerHTML = D.levels.map((l) => `<option value="${l.level}">${l.level} 级</option>`).join("");
    sel.addEventListener("change", () => setLevel(Number(sel.value)));

    const dsel = $("datasetSel");
    if (dsel) {
      dsel.value = DS;
      dsel.addEventListener("change", () => {
        location.search = dsel.value === "framework" ? "" : "?data=" + encodeURIComponent(dsel.value);
      });
    }
    if ($("benchCap")) $("benchCap").textContent = `${BENCH_N} 格`;
    if ($("boardHint")) $("boardHint").textContent = POP_OFFSET > 0
      ? `8×4 · 人口 = 等级 + ${POP_OFFSET}（Lv1 初始 ${1 + POP_OFFSET} 人口）`
      : `8×4 · 上阵上限 = 等级`;
    if ($("matrixInfo")) $("matrixInfo").textContent = `${D.origins.length} × ${D.classes.length} = ${D.origins.length * D.classes.length} 格`;

    const rb = $("btnRound");
    if (rb) {
      rb.textContent = ROUND
        ? `下一节点 +${ROUND.gold} 金${ROUND.xp ? " / +" + ROUND.xp + " XP" : ""}`
        : "+50 金";
      rb.title = ROUND ? "基础收入 + 利息（每 100 金 +10，上限 50）+ 自动经验" : "调试用";
      rb.addEventListener("click", onRoundBtn);
    }
    $("unlim").addEventListener("change", (e) => { S.unlimited = e.target.checked; renderAll(); });
    $("btnReset").addEventListener("click", () => { freshState(); renderAll(); });
    $("btnRefresh").addEventListener("click", refreshShop);
    $("btnXp").addEventListener("click", buyXp);

    const xpBtn = $("btnXp");
    if (xpBtn) xpBtn.textContent = `买经验 ✦ ${D.rules.xpCost}金 / ${D.rules.xpGain}XP`;
    const rfBtn = $("btnRefresh");
    if (rfBtn) rfBtn.textContent = `刷新 ⟳ ${D.rules.refreshCost}金`;

    initEditor();
    initPresets();
    freshState();
    renderAll();
  }

  // 调试/自动化钩子（控制台可见当前状态；供后续统计/单测用）
  window.__SIM__ = {
    get state() { return S; },
    render: renderAll,
    merges: resolveMerges,
    fresh: freshState,
    dataset: DS,
    openEditor,
    closeEditor,
    buildPatch,
    renderEditor,
    applyPreset,
    presets: PRESETS,
    popCap,
  };

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init);
  else init();
})();
