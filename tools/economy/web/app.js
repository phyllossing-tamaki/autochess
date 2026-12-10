const $ = (id) => document.getElementById(id);
const RARITY = ["普通", "优秀", "卓越", "英雄", "传说", "神话"];
const COLORS = {
  level: "#e0b15c",
  econ: "#6fb3d2",
  balanced: "#7fd18b",
  reroll: "#c58ad8",
};
const POLICY_NAMES = {
  level: "冲级",
  econ: "经济",
  balanced: "平衡",
  reroll: "刷新",
};

let cfgPayload = null;
let poolRows = [];
let lastResult = null;

function setStatus(text, kind = "") {
  const el = $("status");
  el.textContent = text;
  el.className = "status " + kind;
}

function fmt(n, digits = 0) {
  if (n === null || n === undefined || Number.isNaN(n)) return "—";
  return Number(n).toFixed(digits);
}

function pct(n) {
  if (n === null || n === undefined) return "—";
  return (n * 100).toFixed(1) + "%";
}

function el(tag, cls, text) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text !== undefined) e.textContent = text;
  return e;
}

async function loadConfig() {
  setStatus("加载数据…");
  const res = await fetch("/api/config");
  if (!res.ok) throw new Error(await res.text());
  cfgPayload = await res.json();
  fillForm(cfgPayload.config, true);
  renderPool(cfgPayload.pool_rows);
  setStatus("就绪");
}

function fillForm(cfg, resetPool = false) {
  $("start_gold").value = cfg.start_gold;
  $("start_insurance").value = cfg.start_insurance;
  $("base_income").value = cfg.base_income;
  $("refresh_cost").value = cfg.refresh_cost;
  $("xp_cost").value = cfg.xp_cost;
  $("xp_per_buy").value = cfg.xp_per_buy;
  $("xp_per_node").value = cfg.xp_per_node;
  $("event_gold").value = cfg.event_gold;
  $("clear_board_value").value = cfg.clear_board_value;
  $("interest_per").value = cfg.interest_per;
  $("interest_step").value = cfg.interest_step;
  $("interest_cap").value = cfg.interest_cap;
  renderPrices(cfg.rarity_cost || {});
  const wr = cfg.win_rates || [0.85, 0.80, 0.75];
  $("wr1").value = Math.round(wr[0] * 100);
  $("wr2").value = Math.round(wr[1] * 100);
  $("wr3").value = Math.round(wr[2] * 100);
  renderLevels(cfg.level_xp || {});
  if (resetPool && cfgPayload) renderPool(cfgPayload.pool_rows);
}

function renderPrices(rarityCost) {
  const box = $("prices");
  box.innerHTML = "";
  for (const r of RARITY) {
    const label = el("label", "", r);
    const input = document.createElement("input");
    input.type = "number";
    input.min = "0";
    input.step = "50";
    input.dataset.rarity = r;
    input.value = rarityCost[r] ?? 0;
    label.appendChild(input);
    box.appendChild(label);
  }
}

function renderLevels(levelXp) {
  const box = $("levels");
  box.innerHTML = "";
  for (let lv = 1; lv <= 5; lv++) {
    const label = el("label", "", `Lv${lv}→${lv + 1}`);
    const input = document.createElement("input");
    input.type = "number";
    input.min = "0";
    input.dataset.level = String(lv);
    input.value = levelXp[String(lv)] ?? levelXp[lv] ?? 0;
    label.appendChild(input);
    box.appendChild(label);
  }
}

function renderPool(rows) {
  poolRows = rows.map((r) => ({ ...r }));
  const tbody = $("poolTable").querySelector("tbody");
  tbody.innerHTML = "";
  for (const row of poolRows) {
    const tr = document.createElement("tr");
    const id = el("td", "", row.id);
    const name = el("td", "", row.name || "");
    const rarityTd = document.createElement("td");
    const sel = document.createElement("select");
    sel.dataset.id = row.id;
    const blank = document.createElement("option");
    blank.value = "";
    blank.textContent = "—";
    sel.appendChild(blank);
    for (const r of RARITY) {
      const o = document.createElement("option");
      o.value = r;
      o.textContent = r;
      sel.appendChild(o);
    }
    sel.value = row.rarity || "";
    rarityTd.appendChild(sel);
    const copiesTd = document.createElement("td");
    const copies = document.createElement("input");
    copies.type = "number";
    copies.min = "0";
    copies.dataset.id = row.id;
    copies.placeholder = row.suggested ? String(row.suggested) : "";
    copies.value = row.copies > 0 ? row.copies : "";
    copiesTd.appendChild(copies);
    tr.append(id, name, rarityTd, copiesTd);
    tbody.appendChild(tr);
  }
  updatePoolCount();
}

function updatePoolCount() {
  const n = poolRows.filter((r) => r.rarity).length;
  $("poolCount").textContent = `${n} / ${poolRows.length} 已定稀有度`;
}

function syncPoolFromTable() {
  for (const row of poolRows) {
    const sel = document.querySelector(`.pool select[data-id="${row.id}"]`);
    const inp = document.querySelector(`.pool input[data-id="${row.id}"]`);
    if (sel) row.rarity = sel.value;
    if (inp) row.copies = inp.value === "" ? 0 : Number(inp.value);
  }
  updatePoolCount();
}

function readForm() {
  syncPoolFromTable();
  const policies = [...document.querySelectorAll("#policies input:checked")].map((x) => x.value);
  if (policies.length === 0) throw new Error("至少选一个策略");
  const levelXp = {};
  document.querySelectorAll("#levels input").forEach((x) => {
    levelXp[x.dataset.level] = Number(x.value);
  });
  const rarityCost = {};
  document.querySelectorAll("#prices input").forEach((x) => {
    rarityCost[x.dataset.rarity] = Number(x.value);
  });
  return {
    runs: Number($("runs").value),
    seed: Number($("seed").value),
    policies,
    overrides: {
      start_gold: Number($("start_gold").value),
      start_insurance: Number($("start_insurance").value),
      base_income: Number($("base_income").value),
      refresh_cost: Number($("refresh_cost").value),
      xp_cost: Number($("xp_cost").value),
      xp_per_buy: Number($("xp_per_buy").value),
      xp_per_node: Number($("xp_per_node").value),
      event_gold: Number($("event_gold").value),
      clear_board_value: Number($("clear_board_value").value),
      interest_per: Number($("interest_per").value),
      interest_step: Number($("interest_step").value),
      interest_cap: Number($("interest_cap").value),
      win_rates: [
        Number($("wr1").value) / 100,
        Number($("wr2").value) / 100,
        Number($("wr3").value) / 100,
      ],
      level_xp: levelXp,
      rarity_cost: rarityCost,
    },
    pool: poolRows.map((r) => ({
      id: r.id,
      name: r.name,
      rarity: r.rarity,
      copies: r.copies || 0,
    })),
  };
}

function renderPolicies() {
  const box = $("policies");
  box.innerHTML = "";
  for (const p of ["level", "econ", "balanced", "reroll"]) {
    const label = el("label");
    const cb = document.createElement("input");
    cb.type = "checkbox";
    cb.value = p;
    cb.checked = true;
    label.append(cb, document.createTextNode(POLICY_NAMES[p]));
    box.appendChild(label);
  }
}

async function runSim() {
  let body;
  try {
    body = readForm();
  } catch (e) {
    setStatus(e.message, "err");
    return;
  }
  const btn = $("run");
  btn.disabled = true;
  setStatus(`模拟 ${body.runs} 局 × ${body.policies.length} 策略…`);
  const t0 = performance.now();
  try {
    const res = await fetch("/api/simulate", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || "模拟失败");
    lastResult = data;
    renderResult(data);
    const ms = Math.round(performance.now() - t0);
    setStatus(`完成：${data.runs} 局 × ${data.policies.length} 策略 · ${data.unit_count} 个单位 · ${ms} ms`, "ok");
  } catch (e) {
    setStatus("错误：" + e.message, "err");
  } finally {
    btn.disabled = false;
  }
}

function renderResult(data) {
  renderCards(data);
  renderSummary(data);
  const band = $("showBand").checked;
  drawGold($("goldChart"), data.curves, band);
  drawSeries($("survivalChart"), data.curves, "survival", "存活率", (v) => (v * 100).toFixed(0) + "%");
  drawSeries($("levelChart"), data.curves, "level_mean", "等级", (v) => v.toFixed(0));
  drawBoard($("boardChart"), data.curves);
}

function renderCards(data) {
  const rows = data.summary;
  const best = rows.reduce((a, b) => (a.clear_rate >= b.clear_rate ? a : b));
  const box = $("cards");
  box.innerHTML = "";
  const cards = [
    [`最高通关率 · ${POLICY_NAMES[best.policy] || best.policy}`, pct(best.clear_rate), "small"],
    [`通关场值 · ${POLICY_NAMES[best.policy] || best.policy}`, fmt(best.avg_board_value_clear), ""],
    [`通关单位数 · ${POLICY_NAMES[best.policy] || best.policy}`, fmt(best.avg_board_units_clear, 1), ""],
    [`平均花费 · ${POLICY_NAMES[best.policy] || best.policy}`, fmt(best.avg_gold_spent), ""],
  ];
  for (const [k, v, cls] of cards) {
    const card = el("div", "card");
    card.appendChild(el("div", "k", k));
    card.appendChild(el("div", "v " + cls, v));
    box.appendChild(card);
  }
}

function renderSummary(data) {
  const table = $("summaryTable");
  table.innerHTML = "";
  const thead = document.createElement("thead");
  const tr = document.createElement("tr");
  for (const [label, cls] of [
    ["策略", ""], ["存活率", "num"], ["通关率", "num"], ["已获取", "num"], ["卖卡", "num"], ["花费", "num"],
    ["平均金币", "num"], ["通关局金币", "num"], ["等级", "num"], ["损失", "num"],
    ["场值(存活)", "num"], ["通关场值", "num"], ["通关单位", "num"],
  ]) {
    const th = el("th", cls, label);
    tr.appendChild(th);
  }
  thead.appendChild(tr);
  table.appendChild(thead);
  const tbody = document.createElement("tbody");
  for (const r of data.summary) {
    const row = document.createElement("tr");
    const cells = [
      [POLICY_NAMES[r.policy] || r.policy, ""],
      [pct(r.survival), "num"],
      [pct(r.clear_rate), "num"],
      [fmt(r.avg_gold_earned), "num"],
      [fmt(r.avg_sell_income), "num"],
      [fmt(r.avg_gold_spent), "num"],
      [fmt(r.avg_final_gold), "num"],
      [fmt(r.avg_final_gold_surv), "num"],
      [fmt(r.avg_level, 2), "num"],
      [fmt(r.avg_losses, 2), "num"],
      [fmt(r.avg_board_value_surv), "num"],
      [fmt(r.avg_board_value_clear), "num"],
      [fmt(r.avg_board_units_clear, 1), "num"],
    ];
    for (const [text, cls] of cells) {
      const td = el("td", cls, text);
      if (cls === "" && text === (POLICY_NAMES[r.policy] || r.policy)) {
        td.style.color = COLORS[r.policy] || "#fff";
      }
      row.appendChild(td);
    }
    tbody.appendChild(row);
  }
  table.appendChild(tbody);
}

// ---------- charts ----------
function prepCanvas(canvas, h) {
  const dpr = window.devicePixelRatio || 1;
  const w = Math.max(200, canvas.clientWidth || 600);
  canvas.width = Math.round(w * dpr);
  canvas.height = Math.round(h * dpr);
  canvas.style.height = h + "px";
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w, h };
}

function chartFrame(ctx, w, h, yMax, yLabel, xLabel, nodes) {
  const m = { l: 44, r: 14, t: 16, b: 28 };
  const pw = w - m.l - m.r;
  const ph = h - m.t - m.b;
  ctx.clearRect(0, 0, w, h);
  ctx.fillStyle = "#0b1118";
  ctx.fillRect(0, 0, w, h);

  const maxY = Math.max(1, yMax || 1);
  const x = (i) => m.l + (nodes.length <= 1 ? 0 : (i / (nodes.length - 1)) * pw);
  const y = (v) => m.t + ph - Math.max(0, Math.min(1, v / maxY)) * ph;

  ctx.strokeStyle = "#1e2a37";
  ctx.lineWidth = 1;
  ctx.font = "10px Consolas, monospace";
  ctx.fillStyle = "#6f7e8f";
  for (let i = 0; i <= 4; i++) {
    const yy = m.t + (ph / 4) * i;
    ctx.beginPath();
    ctx.moveTo(m.l, yy);
    ctx.lineTo(m.l + pw, yy);
    ctx.stroke();
    const val = maxY * (1 - i / 4);
    ctx.fillText(yLabel(val), 4, yy + 3);
  }
  for (let i = 0; i < nodes.length; i += 6) {
    const xx = x(i);
    ctx.beginPath();
    ctx.moveTo(xx, m.t);
    ctx.lineTo(xx, m.t + ph);
    ctx.stroke();
    ctx.fillText(String(nodes[i]), xx - 5, h - 8);
  }
  ctx.fillStyle = "#8a9aab";
  ctx.fillText(xLabel, m.l + pw - 36, h - 8);
  return { x, y, m, pw, ph, maxY };
}

function drawLine(ctx, nodes, values, frame, color, width = 2) {
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.beginPath();
  let started = false;
  values.forEach((v, i) => {
    if (v === null || v === undefined) {
      started = false;
      return;
    }
    const px = frame.x(i);
    const py = frame.y(v);
    if (!started) {
      ctx.moveTo(px, py);
      started = true;
    } else {
      ctx.lineTo(px, py);
    }
  });
  ctx.stroke();
}

function drawBand(ctx, nodes, low, high, frame, color) {
  let started = false;
  const pts = [];
  for (let i = 0; i < nodes.length; i++) {
    if (low[i] === null || high[i] === null) {
      started = false;
      continue;
    }
    if (!started) {
      pts.push([frame.x(i), frame.y(high[i])]);
      started = true;
    } else {
      pts.push([frame.x(i), frame.y(high[i])]);
    }
  }
  // 简化：上下两条折线分别画，半透明填充用分段多边形
  ctx.save();
  ctx.globalAlpha = 0.10;
  ctx.fillStyle = color;
  const valid = [];
  for (let i = 0; i < nodes.length; i++) {
    if (low[i] !== null && high[i] !== null) valid.push(i);
  }
  if (valid.length > 1) {
    ctx.beginPath();
    valid.forEach((i, k) => {
      const px = frame.x(i), py = frame.y(high[i]);
      if (k === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
    });
    for (let k = valid.length - 1; k >= 0; k--) {
      const i = valid[k];
      ctx.lineTo(frame.x(i), frame.y(low[i]));
    }
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

function legend(canvas, policies) {
  let div = canvas.nextElementSibling;
  if (!div || !div.classList.contains("legend")) {
    div = document.createElement("div");
    div.className = "legend";
    canvas.parentNode.insertBefore(div, canvas.nextSibling);
  }
  div.innerHTML = "";
  for (const p of policies) {
    const span = document.createElement("span");
    const i = document.createElement("i");
    i.style.background = COLORS[p] || "#fff";
    span.append(i, document.createTextNode(POLICY_NAMES[p] || p));
    div.appendChild(span);
  }
}

function drawGold(canvas, curves, showBand) {
  const nodes = curves.nodes;
  const policies = Object.keys(curves.policies);
  let max = 0;
  for (const p of policies) {
    const d = curves.policies[p];
    for (const v of d.gold_p90) if (v !== null && v > max) max = v;
    for (const v of d.gold_mean) if (v !== null && v > max) max = v;
  }
  max = Math.ceil(max / 100) * 100 || 100;
  const { ctx, w, h } = prepCanvas(canvas, 280);
  const frame = chartFrame(ctx, w, h, max, (v) => String(Math.round(v)), "节点", nodes);
  if (showBand) {
    for (const p of policies) {
      const d = curves.policies[p];
      drawBand(ctx, nodes, d.gold_p10, d.gold_p90, frame, COLORS[p]);
    }
  }
  for (const p of policies) {
    drawLine(ctx, nodes, curves.policies[p].gold_mean, frame, COLORS[p], 2);
  }
  legend(canvas, policies);
}

function drawBoard(canvas, curves) {
  const nodes = curves.nodes;
  const policies = Object.keys(curves.policies);
  const gate = Number(curves.clear_board_value || 0);
  let max = gate;
  for (const p of policies) {
    const d = curves.policies[p];
    for (const v of d.board_p90 || []) if (v !== null && v > max) max = v;
    for (const v of d.board_mean || []) if (v !== null && v > max) max = v;
  }
  max = Math.ceil((max || 1) / 100) * 100;
  const { ctx, w, h } = prepCanvas(canvas, 280);
  const frame = chartFrame(ctx, w, h, max, (v) => String(Math.round(v)), "节点", nodes);
  for (const p of policies) {
    const d = curves.policies[p];
    if (d.board_p10 && d.board_p90) {
      drawBand(ctx, nodes, d.board_p10, d.board_p90, frame, COLORS[p]);
    }
  }
  for (const p of policies) {
    drawLine(ctx, nodes, curves.policies[p].board_mean, frame, COLORS[p], 2);
  }
  if (gate > 0) {
    const y = frame.y(gate);
    ctx.save();
    ctx.strokeStyle = "#d9534f";
    ctx.lineWidth = 1.2;
    ctx.setLineDash([6, 4]);
    ctx.beginPath();
    ctx.moveTo(frame.m.l, y);
    ctx.lineTo(frame.m.l + frame.pw, y);
    ctx.stroke();
    ctx.restore();
    ctx.fillStyle = "#d9534f";
    ctx.fillText("通关 " + gate, frame.m.l + 4, y - 4);
  }
  legend(canvas, policies);
}

function drawSeries(canvas, curves, field, title, yFmt) {
  const nodes = curves.nodes;
  const policies = Object.keys(curves.policies);
  let max = 0;
  for (const p of policies) {
    for (const v of curves.policies[p][field]) if (v !== null && v > max) max = v;
  }
  if (field === "survival") max = 1;
  const { ctx, w, h } = prepCanvas(canvas, 220);
  const frame = chartFrame(ctx, w, h, max, yFmt, "节点", nodes);
  for (const p of policies) {
    drawLine(ctx, nodes, curves.policies[p][field], frame, COLORS[p], 2);
  }
  legend(canvas, policies);
}

// ---------- presets ----------
function applyPreset(name) {
  if (!cfgPayload) return;
  const c = cfgPayload.config;
  if (name === "reset") {
    fillForm(c, true);
    return;
  }
  fillForm(c, false);
  if (name === "ins5") $("start_insurance").value = 5;
  if (name === "ins6") $("start_insurance").value = 6;
  if (name === "old") {
    $("wr1").value = 70;
    $("wr2").value = 60;
    $("wr3").value = 50;
  }
}

window.addEventListener("DOMContentLoaded", async () => {
  renderPolicies();
  document.querySelectorAll("[data-preset]").forEach((b) => {
    b.addEventListener("click", () => applyPreset(b.dataset.preset));
  });
  $("run").addEventListener("click", runSim);
  $("reset").addEventListener("click", () => applyPreset("reset"));
  $("showBand").addEventListener("change", () => {
    if (lastResult) drawGold($("goldChart"), lastResult.curves, $("showBand").checked);
  });
  window.addEventListener("resize", () => {
    if (lastResult) renderResult(lastResult);
  });
  try {
    await loadConfig();
    await runSim();
  } catch (e) {
    setStatus("加载失败：" + e.message, "err");
  }
});
