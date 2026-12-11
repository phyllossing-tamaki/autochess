#!/usr/bin/env node
// 检查飞书 12 张数据表第 1 行英文 key 是否与 data/<table>.json 的字段一致。
// 用法：node tools/feishu/check_headers.mjs
// 退出码：0 全部一致；1 有缺列/多列或读取失败。

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const BASE = "https://open.feishu.cn/open-apis";
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..", "..");

// 与 tools/feishu/export.mjs 的 TABLES 保持一致。
const TABLES = [
	{ name: "effects", node: "XE6Zw0SojicEIlkCPYLca6TKnbg" },
	{ name: "equipment", node: "QqZ9wGQCUiLOcwknfXhcg0AunTb" },
	{ name: "items", node: "MdDVwELRhi11hgkGmPacMACBndf" },
	{ name: "relics", node: "EIUSw1vPOi3rKvkraNEcW9OHn9c" },
	{ name: "synergies", node: "XdCVw3iY2iJglCkbCCyc9IAQn4b" },
	{ name: "skills", node: "U8jUwYlB2ijBAhkFSxscNBbKnrf" },
	{ name: "blessings", node: "KPlwwgjQcil54JkzEjncd8drnJb" },
	{ name: "occupations", node: "MrSiw6CnmiIgd3k1xIxcw1mjnEe" },
	{ name: "events", node: "DytDwqxUSiFSxvk2x1TcDQ2qneh" },
	{ name: "characters", node: "PebAwqrUliKNcLkralpckJkvnzh" },
	{ name: "monsters", node: "Bqe7wJXkiixVKCkfSGQc2g95nqg" },
	{ name: "probabilities", node: "S7WKw1cr0i5Hv6ksRPncBK2LnHr" },
];

function loadEnv(file) {
	const out = {};
	if (!fs.existsSync(file)) return out;
	for (const line of fs.readFileSync(file, "utf8").split(/\r?\n/)) {
		const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
		if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, "");
	}
	return out;
}

const env = loadEnv(path.join(ROOT, ".env"));
const APP_ID = process.env.FEISHU_APP_ID || env.FEISHU_APP_ID;
const APP_SECRET = process.env.FEISHU_APP_SECRET || env.FEISHU_APP_SECRET;

async function token() {
	const res = await fetch(BASE + "/auth/v3/tenant_access_token/internal", {
		method: "POST",
		headers: { "Content-Type": "application/json; charset=utf-8" },
		body: JSON.stringify({ app_id: APP_ID, app_secret: APP_SECRET }),
	});
	const j = await res.json();
	if (j.code !== 0) throw new Error(`token: ${j.code} ${j.msg}`);
	return j.tenant_access_token;
}

async function api(t, pathname, query = {}) {
	const url = new URL(BASE + pathname);
	for (const [k, v] of Object.entries(query)) url.searchParams.set(k, v);
	const res = await fetch(url, { headers: { Authorization: `Bearer ${t}` } });
	const j = await res.json();
	if (j.code !== 0) throw new Error(`${pathname}: ${j.code} ${j.msg}`);
	return j.data;
}

async function main() {
	const t = await token();
	let bad = 0;
	for (const table of TABLES) {
		const node = await api(t, "/wiki/v2/spaces/get_node", { token: table.node });
		if (node.node.obj_type !== "sheet") {
			console.log(`✗ ${table.name}: 节点不是 sheet（${node.node.obj_type}）`);
			bad++;
			continue;
		}
		const ss = node.node.obj_token;
		const meta = await api(t, `/sheets/v3/spreadsheets/${ss}/sheets/query`);
		const sid = meta.sheets[0].sheet_id;
		const data = await api(t, `/sheets/v2/spreadsheets/${ss}/values/${sid}!A1:Z1`);
		const feishu = (data.valueRange.values?.[0] || []).map((x) => String(x ?? "").trim()).filter(Boolean);
		const localPath = path.join(ROOT, "data", `${table.name}.json`);
		const localRows = JSON.parse(fs.readFileSync(localPath, "utf8"));
		const local = localRows.length ? Object.keys(localRows[0]) : [];
		const missingLocal = feishu.filter((k) => !local.includes(k));
		const missingFeishu = local.filter((k) => !feishu.includes(k));
		if (missingLocal.length || missingFeishu.length) {
			bad++;
			console.log(`✗ ${table.name}`);
			if (missingLocal.length) console.log(`   飞书有、本地缺: ${missingLocal.join(", ")}`);
			if (missingFeishu.length) console.log(`   本地有、飞书缺: ${missingFeishu.join(", ")}`);
		} else {
			console.log(`✓ ${table.name}（${feishu.length} 列）`);
		}
	}
	if (bad) {
		console.log(`表头检查失败：${bad} 张表不一致`);
		process.exitCode = 1;
	} else {
		console.log("表头检查通过：12 张表全部一致");
	}
}

main().catch((e) => {
	console.error("ERROR:", e.message);
	process.exitCode = 1;
});
