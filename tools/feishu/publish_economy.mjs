#!/usr/bin/env node
// 经济数值表 → 飞书表格 / 本地 Markdown。
//
// 用法：
//   node tools/feishu/publish_economy.mjs --md          # 只生成 docs/economy_values_table.md
//   node tools/feishu/publish_economy.mjs --dry          # 打印行数，不发布
//   node tools/feishu/publish_economy.mjs                # 新建飞书表格并写入
//   node tools/feishu/publish_economy.mjs --token=<ss>   # 覆盖更新已有表格
//   node tools/feishu/publish_economy.mjs --wiki         # 额外挂到 autochess wiki 空间
//
// 真源：docs/economy_table.json
// 凭据：FEISHU_APP_ID / FEISHU_APP_SECRET（环境变量或仓库根 .env）

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const BASE = "https://open.feishu.cn/open-apis";
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..", "..");
const DATA_PATH = path.join(ROOT, "docs", "economy_table.json");
const MD_PATH = path.join(ROOT, "docs", "economy_values_table.md");
const META_PATH = path.join(ROOT, "docs", ".feishu_economy.json");
const WIKI_SPACE = "7567229295170519043";
const FOLDER_TOKEN = "nodcnKrRmeIdE8sDJ4rYHlCRSjh";
const MAX_COLS = 26;
const DEFAULT_SS = "P6ZHsz7krhS7W2tHnkZczvxvn9b";

function parseEnv(file) {
	const out = {};
	if (!fs.existsSync(file)) return out;
	for (const line of fs.readFileSync(file, "utf8").split(/\r?\n/)) {
		const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
		if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, "");
	}
	return out;
}

const env = parseEnv(path.join(ROOT, ".env"));
const APP_ID = process.env.FEISHU_APP_ID || env.FEISHU_APP_ID;
const APP_SECRET = process.env.FEISHU_APP_SECRET || env.FEISHU_APP_SECRET;

async function token() {
	if (!APP_ID || !APP_SECRET) throw new Error("缺少 FEISHU_APP_ID / FEISHU_APP_SECRET（检查 .env）");
	const res = await fetch(BASE + "/auth/v3/tenant_access_token/internal", {
		method: "POST",
		headers: { "Content-Type": "application/json; charset=utf-8" },
		body: JSON.stringify({ app_id: APP_ID, app_secret: APP_SECRET }),
	});
	const j = await res.json();
	if (j.code !== 0) throw new Error(`token: ${j.code} ${j.msg}`);
	return j.tenant_access_token;
}

async function call(t, method, pathname, body) {
	const res = await fetch(BASE + pathname, {
		method,
		headers: { "Content-Type": "application/json; charset=utf-8", Authorization: `Bearer ${t}` },
		body: body ? JSON.stringify(body) : undefined,
	});
	const j = await res.json();
	if (j.code !== 0) throw new Error(`${pathname}: ${j.code} ${j.msg}`);
	return j.data;
}

function loadData() {
	return JSON.parse(fs.readFileSync(DATA_PATH, "utf8"));
}

function padRows(rows) {
	const width = Math.max(...rows.map((r) => r.length), 1);
	return rows.map((r) => {
		const out = r.slice();
		while (out.length < width) out.push("");
		return out;
	});
}

function mdCell(v) {
	return String(v ?? "").replace(/\|/g, "\\|").replace(/\n/g, "<br>");
}

function writeMarkdown(data) {
	const meta = loadMeta();
	const lines = [];
	lines.push(`# ${data.title}`);
	lines.push("");
	lines.push("> 本地快照：`docs/economy_table.json`（从飞书表同步）；本文件由 `node tools/feishu/publish_economy.mjs --md` 生成。");
	lines.push("> **定版以飞书表为准；当前为 2026-12-10 定版值。**");
	lines.push("> 定版值空 = 未定；填好后同步到 `scripts/data/economy.gd` / 飞书子表。");
	lines.push("> 当前值 = 代码现状；建议值 = 起点示例，不是策划定稿。");
	if (meta.url) lines.push(`> 飞书表格：${meta.url}`);
	lines.push("");
	for (const sheet of data.sheets) {
		lines.push(`## ${sheet.name}`);
		lines.push("");
		const rows = padRows(sheet.rows);
		lines.push(`| ${rows[0].map(mdCell).join(" | ")} |`);
		lines.push(`| ${rows[0].map(() => "---").join(" | ")} |`);
		for (let i = 1; i < rows.length; i++) {
			lines.push(`| ${rows[i].map(mdCell).join(" | ")} |`);
		}
		lines.push("");
	}
	fs.writeFileSync(MD_PATH, lines.join("\n"), "utf8");
	console.log(`已生成 ${path.relative(ROOT, MD_PATH)}（${data.sheets.length} 个工作表）`);
}

async function ensureSheets(t, ssToken, names) {
	const q = await call(t, "GET", `/sheets/v3/spreadsheets/${ssToken}/sheets/query`);
	const ids = {};
	for (const s of q.sheets) ids[s.title] = s.sheet_id;

	// 新建的表格通常带一个默认工作表；把它改名成第一张，避免多出空白页。
	const first = names[0];
	if (!ids[first] && q.sheets.length === 1 && !q.sheets[0].title.startsWith("经济")) {
		try {
			await call(t, "POST", `/sheets/v2/spreadsheets/${ssToken}/sheets_batch_update`, {
				requests: [{ updateSheet: { properties: { sheetId: q.sheets[0].sheet_id, title: first } } }],
			});
			ids[first] = q.sheets[0].sheet_id;
		} catch (e) {
			console.warn(`默认工作表改名失败（忽略）：${e.message}`);
		}
	}

	for (let i = 0; i < names.length; i++) {
		const name = names[i];
		if (ids[name]) continue;
		const add = await call(t, "POST", `/sheets/v2/spreadsheets/${ssToken}/sheets_batch_update`, {
			requests: [{ addSheet: { properties: { title: name, index: i } } }],
		});
		ids[name] = add.replies[0].addSheet.properties.sheetId;
	}
	return ids;
}

async function ensureTenantEditable(t, ssToken) {
	try {
		await call(t, "PATCH", `/drive/v1/permissions/${ssToken}/public?type=sheet`, {
			link_share_entity: "tenant_editable",
		});
		console.log("已设置链接权限：tenant_editable（组织内可编辑）");
	} catch (e) {
		console.warn(`设置链接权限失败（可手动改）：${e.message}`);
	}
}

async function writeGrid(t, ssToken, sheetId, rows) {
	const padded = padRows(rows);
	await call(t, "PUT", `/sheets/v2/spreadsheets/${ssToken}/values`, {
		valueRange: {
			range: `${sheetId}!A1:${String.fromCharCode(65 + Math.min(padded[0].length, MAX_COLS) - 1)}${padded.length}`,
			values: padded,
		},
	});
}


function loadMeta() {
	if (!fs.existsSync(META_PATH)) return {};
	try { return JSON.parse(fs.readFileSync(META_PATH, "utf8")); } catch { return {}; }
}

function cellText(v) {
	if (v === null || v === undefined) return "";
	if (Array.isArray(v)) return v.map((e) => (e && e.text) || "").join("");
	if (typeof v === "object") return v.text ?? "";
	return v;
}

async function fetchAllSheets(t, ssToken) {
	const meta = await call(t, "GET", `/sheets/v3/spreadsheets/${ssToken}/sheets/query`);
	const sheets = [];
	for (const s of meta.sheets) {
		const d = await call(t, "GET", `/sheets/v2/spreadsheets/${ssToken}/values/${s.sheet_id}!A1:Z200`);
		const rows = [];
		for (const raw of (d.valueRange && d.valueRange.values) || []) {
			const row = raw.map(cellText);
			while (row.length && (row[row.length - 1] === "" || row[row.length - 1] === null)) row.pop();
			if (row.some((c) => String(c).trim() !== "")) rows.push(row);
		}
		sheets.push({ name: s.title, rows });
	}
	return {
		title: "AutoChess · 经济数值表（定版）",
		source: `https://my.feishu.cn/sheets/${ssToken}`,
		updated: new Date().toISOString().slice(0, 10),
		sheets,
	};
}

function writeDataJson(data) {
	const lines = [];
	lines.push("{");
	lines.push(`  "title": ${JSON.stringify(data.title)},`);
	if (data.source) lines.push(`  "source": ${JSON.stringify(data.source)},`);
	if (data.updated) lines.push(`  "updated": ${JSON.stringify(data.updated)},`);
	lines.push('  "sheets": [');
	data.sheets.forEach((sheet, si) => {
		lines.push("    {");
		lines.push(`      "name": ${JSON.stringify(sheet.name)},`);
		lines.push('      "rows": [');
		sheet.rows.forEach((row, ri) => {
			lines.push(`        [${row.map((c) => JSON.stringify(c)).join(", ")}]${ri === sheet.rows.length - 1 ? "" : ","}`);
		});
		lines.push("      ]");
		lines.push(`    }${si === data.sheets.length - 1 ? "" : ","}`);
	});
	lines.push("  ]");
	lines.push("}");
	fs.writeFileSync(DATA_PATH, lines.join("\n") + "\n", "utf8");
}

async function main() {
	const args = process.argv.slice(2);
	const dry = args.includes("--dry");
	const withWiki = args.includes("--wiki");
	const mdOnly = args.includes("--md");
	const pull = args.includes("--pull");
	const tokenArg = args.find((a) => a.startsWith("--token="));
	const updateToken = tokenArg ? tokenArg.slice("--token=".length) : null;

	if (pull) {
		const t = await token();
		const meta = loadMeta();
		const ssToken = updateToken || meta.ssToken || DEFAULT_SS;
		const data = await fetchAllSheets(t, ssToken);
		writeDataJson(data);
		fs.writeFileSync(META_PATH, JSON.stringify({ ssToken, url: `https://my.feishu.cn/sheets/${ssToken}`, wikiUrl: meta.wikiUrl || "" }, null, 2), "utf8");
		writeMarkdown(data);
		console.log(`已从飞书拉取：${data.sheets.length} 个工作表 -> docs/economy_table.json`);
		return;
	}

	const data = loadData();

	if (mdOnly) {
		writeMarkdown(data);
		return;
	}

	for (const sheet of data.sheets) {
		console.log(`${sheet.name}: ${sheet.rows.length} 行 × ${Math.max(...sheet.rows.map((r) => r.length))} 列`);
	}
	if (dry) return;

	const t = await token();
	let meta = {};
	if (fs.existsSync(META_PATH)) {
		try { meta = JSON.parse(fs.readFileSync(META_PATH, "utf8")); } catch { /* ignore */ }
	}

	let ssToken = updateToken || meta.ssToken;
	let url = meta.url || "";
	if (!ssToken) {
		const created = await call(t, "POST", "/sheets/v3/spreadsheets", {
			title: data.title,
			folder_token: FOLDER_TOKEN,
		});
		ssToken = created.spreadsheet.spreadsheet_token;
		url = created.spreadsheet.url || "";
		console.log(`新建表格：${url}`);
	} else {
		console.log(`更新表格：${ssToken}`);
	}

	await ensureTenantEditable(t, ssToken);
	const ids = await ensureSheets(t, ssToken, data.sheets.map((s) => s.name));
	for (const sheet of data.sheets) {
		await writeGrid(t, ssToken, ids[sheet.name], sheet.rows);
		console.log(`写入 ${sheet.name}（${sheet.rows.length} 行）`);
	}

	let wikiUrl = meta.wikiUrl || "";
	if (withWiki) {
		try {
			const node = await call(t, "POST", `/wiki/v2/spaces/${WIKI_SPACE}/nodes`, {
				obj_type: "sheet",
				node_type: "origin",
				obj_token: ssToken,
			});
			const nodeToken = node.node && node.node.node_token;
			if (nodeToken) wikiUrl = `https://my.feishu.cn/wiki/${nodeToken}`;
			console.log(`已挂到 wiki：${wikiUrl || "ok"}`);
		} catch (e) {
			console.warn(`挂 wiki 失败（表格本身已创建）：${e.message}`);
			console.warn("如需挂到知识库：在 wiki 空间设置里把应用加为可编辑成员，或手动把表格拖进 wiki。");
		}
	}

	fs.writeFileSync(META_PATH, JSON.stringify({ ssToken, url, wikiUrl }, null, 2), "utf8");
	writeMarkdown(data);
	console.log(`完成：${wikiUrl || url || ssToken}`);
}

main().catch((e) => {
	console.error("ERROR:", e.message);
	process.exitCode = 1;
});
