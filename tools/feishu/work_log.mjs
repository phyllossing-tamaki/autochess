#!/usr/bin/env node
// 飞书「工作日志」追加工具（wiki -> docx）。
// 用法：
//   node tools/feishu/work_log.mjs inspect
//   node tools/feishu/work_log.mjs append --date 2026-12-01 --commit abc1234 --summary "..." --body "..."
//
// 凭据：仓库根 .env 的 FEISHU_APP_ID / FEISHU_APP_SECRET。

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const BASE = "https://open.feishu.cn/open-apis";
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..", "..");
const WIKI_NODE = "D8UNwjAzIiTRBpkOsHMcINMznEP";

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
	if (!APP_ID || !APP_SECRET) throw new Error("缺少 FEISHU_APP_ID / FEISHU_APP_SECRET");
	const res = await fetch(BASE + "/auth/v3/tenant_access_token/internal", {
		method: "POST",
		headers: { "Content-Type": "application/json; charset=utf-8" },
		body: JSON.stringify({ app_id: APP_ID, app_secret: APP_SECRET }),
	});
	const j = await res.json();
	if (j.code !== 0) throw new Error(`token: ${j.code} ${j.msg}`);
	return j.tenant_access_token;
}

async function call(t, method, pathname, body, query) {
	const url = new URL(BASE + pathname);
	if (query) for (const [k, v] of Object.entries(query)) url.searchParams.set(k, v);
	const res = await fetch(url, {
		method,
		headers: { "Content-Type": "application/json; charset=utf-8", Authorization: `Bearer ${t}` },
		body: body ? JSON.stringify(body) : undefined,
	});
	const j = await res.json();
	if (j.code !== 0) throw new Error(`${pathname}: ${j.code} ${j.msg}`);
	return j.data;
}

async function resolveDoc(t) {
	const data = await call(t, "GET", "/wiki/v2/spaces/get_node", null, { token: WIKI_NODE });
	const node = data.node;
	if (!node) throw new Error("wiki node 为空");
	return { docId: node.obj_token, title: node.title, objType: node.obj_type };
}

function blockText(block) {
	const payload = block[Object.keys(block).find((k) => k !== "block_id" && k !== "block_type" && k !== "parent_id" && k !== "children" && k !== "comment_ids")];
	if (!payload || !payload.elements) return "";
	return payload.elements.map((e) => e.text_run?.content || "").join("");
}

async function inspect(t) {
	const { docId, title, objType } = await resolveDoc(t);
	console.log(`title=${title} type=${objType}`);
	const data = await call(t, "GET", `/docx/v1/documents/${docId}/blocks`, null, { page_size: 500 });
	const items = data.items || [];
	console.log(`blocks=${items.length}`);
	for (let i = 0; i < items.length; i++) {
		const b = items[i];
		const kids = (b.children || []).length;
		const preview = blockText(b).replace(/\s+/g, " ").slice(0, 80);
		console.log(`${i}\t${b.block_type}\t${b.block_id}\tkids=${kids}\t${preview}`);
	}
}

async function append(t, opts) {
	const { docId } = await resolveDoc(t);
	const data = await call(t, "GET", `/docx/v1/documents/${docId}/blocks`, null, { page_size: 500 });
	const items = data.items || [];
	const root = items.find((b) => b.block_type === 1) || items[0];
	const index = (root.children || []).length;
	const body = opts["body-file"] ? fs.readFileSync(opts["body-file"], "utf8") : opts.body;
	if (!body) throw new Error("缺少 --body 或 --body-file");

	const children = [
		{
			block_type: 4,
			heading2: {
				elements: [{ text_run: { content: `${opts.date} 工作日志` } }],
				style: {},
			},
		},
	];
	for (const raw of String(body).split(/\r?\n/)) {
		const line = raw.trim();
		if (!line) continue;
		if (line.startsWith("- ")) {
			children.push({
				block_type: 12,
				bullet: {
					elements: [{ text_run: { content: line.slice(2) } }],
					style: {},
				},
			});
		} else {
			children.push({
				block_type: 2,
				text: {
					elements: [{ text_run: { content: line } }],
					style: {},
				},
			});
		}
	}
	children.push({
		block_type: 2,
		text: {
			elements: [{ text_run: { content: `相关提交：${opts.commit} ${opts.summary}` } }],
			style: {},
		},
	});
	const res = await call(t, "POST", `/docx/v1/documents/${docId}/blocks/${root.block_id}/children`, {
		children,
		index,
	});
	console.log(`appended ${children.length} blocks at index ${index}; document=${docId}`);
	return res;
}

function parseArgs(argv) {
	const opts = {};
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		if (a.startsWith("--")) {
			const k = a.slice(2);
			const v = argv[i + 1] && !argv[i + 1].startsWith("--") ? argv[++i] : "true";
			opts[k] = v;
		}
	}
	return opts;
}

async function main() {
	const [cmd, ...rest] = process.argv.slice(2);
	const t = await token();
	if (cmd === "inspect") {
		await inspect(t);
	} else if (cmd === "append") {
		const opts = parseArgs(rest);
		for (const k of ["date", "commit", "summary"]) {
			if (!opts[k]) throw new Error(`缺少 --${k}`);
		}
		if (!opts.body && !opts["body-file"]) throw new Error("缺少 --body 或 --body-file");
		await append(t, opts);
	} else {
		console.log("用法: node tools/feishu/work_log.mjs <inspect|append> ...");
		process.exitCode = 1;
	}
}

main().catch((e) => {
	console.error("ERROR:", e.message);
	process.exitCode = 1;
});
