#!/usr/bin/env node
// 把 docs/bd_design.md v0.7 的 §9、§10、§11（亡者行军 BD + 装备系统）发布为飞书评审表。
//
// 用法：
//   node tools/feishu/publish_bd.mjs --dry              # 只打印各页行数，不发布（表已存在时仍需 --force 通过保护）
//   node tools/feishu/publish_bd.mjs --force            # 更新已有表格（先读线上「你的意见」并按 id/名称带回）
//   node tools/feishu/publish_bd.mjs --force --verify   # 从飞书 API 读回并逐格核对
//   node tools/feishu/publish_bd.mjs                    # 首次在知识库新建表格并写入
//
// 凭据：FEISHU_APP_ID / FEISHU_APP_SECRET（环境变量或仓库根 .env），依赖 Node 18+ 内置 fetch。

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { setTimeout as sleep } from "node:timers/promises";

const BASE = "https://open.feishu.cn/open-apis";
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..", "..");
const DATA_PATH = path.join(ROOT, "data", "characters.json");
const META_PATH = path.join(ROOT, "docs", ".feishu_bd.json");
const WIKI_SPACE = "7567229295170519043";
const PARENT_NODE = "LcxKwS8DkiFSeEkE22lcEiJ5nMe";
const TITLE = "AutoChess · BD 评审表（亡者行军）";
const ST = "原型已测，未进游戏";
const ST_DESIGN = "仅设计，未测";
const ST_SUGGEST = "建议，待确认";
const ST_DATA = "已进本地数据，未提交";
const ST_UNCHANGED = "未改动";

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
	if (j.code !== 0) throw new Error(`token: code=${j.code} msg=${j.msg}`);
	return j.tenant_access_token;
}

async function call(t, method, pathname, body) {
	const res = await fetch(BASE + pathname, {
		method,
		headers: { "Content-Type": "application/json; charset=utf-8", Authorization: `Bearer ${t}` },
		body: body ? JSON.stringify(body) : undefined,
	});
	const j = await res.json();
	if (j.code !== 0) {
		const err = new Error(`${pathname}: code=${j.code} msg=${j.msg}`);
		err.code = j.code;
		err.msg = j.msg;
		throw err;
	}
	return j.data;
}

function colLetter(n) {
	let s = "";
	let x = n;
	while (x > 0) {
		const m = (x - 1) % 26;
		s = String.fromCharCode(65 + m) + s;
		x = Math.floor((x - 1) / 26);
	}
	return s;
}

function padRows(rows) {
	const width = Math.max(...rows.map((r) => r.length), 1);
	return rows.map((r) => {
		const out = r.map((v) => (v === null || v === undefined ? "" : String(v)));
		while (out.length < width) out.push("");
		return out;
	});
}

function loadCharacters() {
	const list = JSON.parse(fs.readFileSync(DATA_PATH, "utf8"));
	const map = new Map();
	for (const c of list) map.set(c.id, c);
	return map;
}

function buildRoleRows(chars) {
	const rows = [[
		"id", "名称", "价格", "稀有度", "种族", "职业", "生命", "攻击", "防御", "射程",
		"定位", "技能名", "技能效果", "可搭配的装备", "可混搭的流派", "实现状态", "你的意见",
	]];
	// 名称、价格、稀有度、职业以 docs/bd_design.md §9.1、§10 为准；
	// 史莱姆与幼体的属性用 §9.1 v0.7 追加表写死，其余角色的生命/攻击/防御/射程取自 data/characters.json
	const specs = [
		{ id: "CH_010", name: "骷髅兵", cost: "10", rarity: "普通", cls: "战士", role: "生产", skill: "拾骨", effect: "阵亡时额外给 1 魂火；复生后攻击 +40%", equip: "葬仪铃、冥灯、殉葬王冠", mix: "—" },
		{ id: "CH_038", name: "史莱姆幼体", cost: "10", rarity: "普通", cls: "守卫", role: "生产", skill: "溅液", effect: "阵亡时对相邻敌人造成 20 伤害", equip: "继承母体全部装备", mix: "—", fixed: { race: "亡灵", hp: "70", atk: "10", def: "3", range: "1" } },
		{ id: "CH_017", name: "守陵骷髅", cost: "20", rarity: "优秀", cls: "守卫", role: "保护", skill: "殉守", effect: "阵亡时给相邻友军 30 护盾", equip: "裂骨杖", mix: "守誓 + 亡者行军" },
		{ id: "CH_012", name: "腐化史莱姆", cost: "30", rarity: "卓越", cls: "守卫", role: "生产", skill: "分裂", effect: "生命归零时分裂成 2 只史莱姆幼体", equip: "裂骨杖、冥灯、殉葬王冠", mix: "守誓 + 亡者行军", fixed: { race: "亡灵", hp: "150", atk: "14", def: "6", range: "1" } },
		{ id: "CH_021", name: "幽魂盾卫", cost: "30", rarity: "卓越", cls: "守卫", role: "放大", skill: "迎魂", effect: "每有友军复生，对方得 35 护盾，自己得 15 护盾", equip: "裹尸布", mix: "守誓 + 亡者行军" },
		{ id: "CH_027", name: "唤骨法师", cost: "50", rarity: "英雄", cls: "法师", role: "放大", skill: "唤骨", effect: "60 法力：让 1 名彻底倒下的友军以 30% 生命复生；没有目标时造成 2 倍攻击伤害", equip: "—", mix: "—" },
		{ id: "CH_028", name: "怨灵刺客", cost: "50", rarity: "英雄", cls: "刺客", role: "收割", skill: "怨念", effect: "每有友军阵亡，攻击 +12%（最多 10 次）", equip: "收魂镰、噬魂矛", mix: "—" },
		{ id: "CH_036", name: "冥火术士", cost: "100", rarity: "传说", cls: "术士", role: "收割", skill: "冥火", effect: "60 法力：消耗全部魂火，每点向随机敌人射出 1 发 0.9 倍攻击的冥火", equip: "魂匣", mix: "亡者行军 + 血契" },
	];
	for (const s of specs) {
		let base;
		if (s.fixed) {
			base = s.fixed;
		} else {
			const c = chars.get(s.id);
			if (!c) throw new Error(`data/characters.json 缺少角色 ${s.id}`);
			base = { race: String(c.race), hp: String(c.hp), atk: String(c.atk), def: String(c.def), range: String(c.range) };
		}
		rows.push([
			s.id, s.name, s.cost, s.rarity, base.race, s.cls,
			base.hp, base.atk, base.def, base.range,
			s.role, s.skill, s.effect, s.equip, s.mix, ST, "",
		]);
	}
	return rows;
}

function buildPages() {
	const chars = loadCharacters();
	const pages = [];

	pages.push({
		title: "01 总览",
		widths: [220, 620, 150, 180],
		rows: [
			["项目", "内容", "实现状态", "你的意见"],
			["一句话玩法", "让该死的先死，把每次阵亡变成魂火，再由核心收割。", ST, ""],
			["关键词·复生", "阵亡 3 秒后以 50% 生命回到战场，生命上限减半，可以被治疗（未测）。每场次数由羁绊和装备决定。", ST, ""],
			["关键词·魂火", "每有 1 名友军阵亡，队伍得 1 点，每场清零。", ST, ""],
			["关键词·阵亡效果", "写明“阵亡时”的技能和装备效果。", ST, ""],
			["分裂规则·不算阵亡", "分裂不算阵亡：不给魂火，不触发阵亡效果，母体不进入复生，也不能被唤骨。", ST, ""],
			["分裂规则·幼体", "2 只幼体各自继承母体的星级和全部装备，各自可以复生 1 次，倒下时都算阵亡。", ST, ""],
			["分裂规则·人口与结算", "幼体不占人口，不改变羁绊人数。战斗结束后恢复成 1 只史莱姆，装备不会变多。", ST, ""],
			["打法 1·冥火爆发", "骷髅兵、幼体快速送死攒魂火，冥火术士带魂匣一次清场。", ST, ""],
			["打法 2·怨灵独走", "怨灵刺客带收魂镰和噬魂矛，不依赖冥火术士也能收割。", ST, ""],
			["打法 3·史莱姆自爆", "史莱姆带裂骨杖、冥灯，分裂后两只幼体各带一份，连续爆炸。", ST, ""],
			["打法 4·跨种族", "亡灵转给圣骑士，5 名亡灵就能开 6 档。", ST, ""],
			["原型说明", "临时脚本，不在项目里。对手是现有阵容并提高血攻，没有角色技能；装备统一按攻击 +5 计算；治疗技能还不存在，“可以被治疗”没有测到。只能比较内部强弱，不能当真实胜率。", ST, ""],
			["原型结果·档位", "档位（6 人口，对手 1.3 倍）：2 档 50% → 4 档 65% → 6 档 75%。", ST, ""],
			["原型结果·分裂", "分裂（6 人口，对手 1.5 倍）：不分裂 36% → 分裂且幼体可复生 49%。", ST, ""],
			["原型结果·收割装备", "收割装备（6 人口、没有冥火术士，对手 1.6 倍，怨灵刺客携带）：3 件白板 49%；换 1 件收魂镰 54%；换 1 件噬魂矛 64%。", ST, ""],
			["原型结果·裂骨杖", "裂骨杖（同上，史莱姆携带）：3 件白板 49%；换 1 件 57%；3 件 76%。", ST, ""],
			["原型结果·亡灵转", "亡灵转（5 亡灵 + 圣骑士，对手 1.6 倍）：3 件白板 25%；换 1 件亡灵转 56%，其中升到 6 档贡献约 10 个百分点。偏强，靠“每队 1 件”和事件来源限制。", ST, ""],
			["原型结果·神话提案·说明", "神话提案（7 人口，对手 1.9 倍，基准白板 27%，骷髅兵携带）：", ST, ""],
			["原型结果·神话提案·施法时触发阵亡效果", "施法时触发阵亡效果：单独带没有提升（47% → 47%，冥火术士携带）；配魂匣、裂骨杖也只从 51% 到 58%。", ST, ""],
			["原型结果·神话提案·直接杀死 1 名敌人", "阵亡时直接杀死 1 名敌人：每次触发 79%，史莱姆携带 91%，再加冥灯 99%，过强；限每场 1 次为 45%。", ST, ""],
			["原型结果·神话提案·30% 最大生命伤害（采用）", "阵亡时造成 30% 最大生命伤害：40%；史莱姆携带并加冥灯 77%。采用。", ST, ""],
			["已知问题", "弱点：高血量辅助阵容和刺客阵容。4 人口凑 4 亡灵仍有 99%，但总价从 60 涨到 70 金，超过起始 50 金，且史莱姆在 1 级商店概率只有 5% 档；等对手有技能后再看。", ST, ""],
			["代码缺口（§10.7）", "复生、魂火计数、战斗中生成单位（分裂）、is_over() 计入等待复生和待分裂的单位、阵亡/复生触发、两个主动技能、装备穿戴与属性、转职对羁绊计数的影响。原型已验证规则可行，尚未写进项目。", ST, ""],
		],
	});

	pages.push({
		title: "02 羁绊",
		widths: [240, 600, 150, 180],
		rows: [
			["档位", "效果", "实现状态", "你的意见"],
			["2 亡灵", "亡灵每场可复生 1 次", ST, ""],
			["4 亡灵", "每有友军阵亡，存活的亡灵攻击 +6%（最多 10 次）", ST, ""],
			["6 亡灵", "全队都能复生；复生只需 1.5 秒，且生命上限不减半", ST, ""],
			["§9.4 方案·2/4/6（采用，8 名成员）", "自然玩法上场占比 19.2%；主动追约第 9 节点能到 6 人；顶档留 2 人余量", ST, ""],
			["§9.4 方案·3/5/7", "自然玩法上场占比掉到 2.8%，玩家很难自己走进这套", ST, ""],
			["§9.4 方案·2/4/6/8", "8 人要到第 29 节点左右，占满全部人口，没有混搭空间；6 档已经覆盖全队，8 档没有新内容可给", ST, ""],
			["§9.4 结论", "采用 2/4/6；其余种族、职业的档位不改。", ST, ""],
		],
	});

	pages.push({
		title: "03 角色",
		widths: [84, 108, 56, 68, 56, 56, 56, 56, 56, 56, 64, 88, 320, 180, 150, 132, 160],
		rows: buildRoleRows(chars),
	});

	pages.push({
		title: "04 装备",
		widths: [88, 112, 68, 140, 280, 380, 130, 200, 132, 160],
		rows: [
			["id", "名称", "稀有度", "锻造自", "获得方式", "效果", "推荐携带者", "原型结果", "实现状态", "你的意见"],
			["EQP_013", "收魂镰", "优质", "铁剑", "锻造：1 件铁剑 + 40 金，三选一", "每有友军阵亡，攻击 +7%（最多 10 次）", "怨灵刺客", "白板 49% → 装备 54%", ST, ""],
			["EQP_014", "魂匣", "优质", "水晶球", "锻造：1 件水晶球 + 40 金，三选一", "开战时 +1 魂火，携带者阵亡时再 +1", "冥火术士", "—", ST, ""],
			["EQP_015", "裹尸布", "优质", "小圆盾", "锻造：1 件小圆盾 + 40 金，三选一", "携带者复生时生命 +30%，并得 40 护盾", "幽魂盾卫", "—", ST, ""],
			["EQP_016", "葬仪铃", "优质", "草鞋", "锻造：1 件草鞋 + 40 金，三选一", "携带者复生时，全队攻速 +8%", "骷髅兵", "—", ST, ""],
			["EQP_017", "噬魂矛", "优质", "长矛", "锻造：1 件长矛 + 40 金，三选一", "攻击时消耗 1 魂火，追加 40% 攻击的伤害；魂火为 0 时无效", "怨灵刺客", "白板 49% → 装备 64%", ST, ""],
			["EQP_018", "裂骨杖", "优质", "法杖", "锻造：1 件法杖 + 40 金，三选一", "携带者阵亡时，对 2 格内所有敌人造成自身最大生命 25% 的伤害", "腐化史莱姆、守陵骷髅", "白板 49% → 装备 57%（1 件）/ 76%（3 件）", ST, ""],
			["EQP_037", "冥灯", "传说", "魂匣 + 裹尸布", "锻造：2 件指定优质（魂匣 + 裹尸布）+ 80 金", "携带者多 1 次复生，每次复生 +2 魂火", "骷髅兵、腐化史莱姆", "—", ST, ""],
			["EQP_041", "殉葬王冠", "神话", "任意传说 + 深渊核心", "锻造：1 件任意传说 + 1 个深渊核心 + 120 金，三选一", "携带者阵亡时，随机 1 名敌人失去 30% 最大生命（对 Boss 为 10%）", "腐化史莱姆、骷髅兵", "白板 27% → 装备 40%（史莱姆携带并加冥灯 77%）", ST, ""],
			["EQP_042", "亡灵转", "传说", "不可锻造，事件获得", "事件获得（转职装备：不进锻造池，只从事件、精英和 Boss 获得）", "携带者获得亡灵羁绊；每有角色阵亡（敌我都算），携带者最大生命 +5%（最多 10 次）", "圣骑士等非亡灵核心", "白板 25% → 装备 56%", ST, ""],
			["—", "规则·锻造属性", "—", "—", "—", "优质装备保留原料的属性；传说保留两件原料的属性。", "—", "—", ST, ""],
			["—", "规则·转职装备", "特殊传说", "—", "不进锻造池，只从事件、精英和 Boss 获得", "携带者获得该羁绊的效果和 1 点羁绊计数，原羁绊保留；占 1 个装备槽；本来就有该羁绊的角色不能装；同一种转职每队最多 1 件；每件附 1 条额外效果。", "—", "—", ST, ""],
		],
	});

	pages.push({
		title: "05 遗物事件条款",
		widths: [110, 90, 110, 430, 190, 132, 160],
		rows: [
			["类型", "id", "名称", "选项/效果", "代价", "实现状态", "你的意见"],
			["遗物", "REL_001", "白骨王座", "每场开战 +3 魂火", "—", ST, ""],
			["遗物", "REL_002", "守墓人提灯", "每场首名阵亡的友军立刻复生，非亡灵也有效", "—", ST_DESIGN, ""],
			["事件（交易）", "EVT_002", "亡灵契约", "① 付 60 金，得亡灵转", "付 60 金", ST_DESIGN, ""],
			["事件（交易）", "EVT_002", "亡灵契约", "② 付 40 金，得魂匣", "付 40 金", ST_DESIGN, ""],
			["事件（交易）", "EVT_002", "亡灵契约", "③ 离开", "—", ST_DESIGN, ""],
			["事件（风险）", "EVT_003", "献祭祭坛", "① 献祭 1 名角色，得白骨王座", "献祭 1 名角色", ST_DESIGN, ""],
			["事件（风险）", "EVT_003", "献祭祭坛", "② 失去 1 份保单，得冥灯", "失去 1 份保单", ST_DESIGN, ""],
			["事件（风险）", "EVT_003", "献祭祭坛", "③ 离开", "—", ST_DESIGN, ""],
			["事件（招募）", "EVT_004", "无主墓园", "① 免费招 1 名 30 金以下的亡灵，下一场敌人攻击 +10%", "下一场敌人攻击 +10%", ST_DESIGN, ""],
			["事件（招募）", "EVT_004", "无主墓园", "② 付 25 金，得 1 件随机基础装备", "付 25 金", ST_DESIGN, ""],
			["事件（招募）", "EVT_004", "无主墓园", "③ 离开", "—", ST_DESIGN, ""],
			["条款", "—", "人寿险", "队友阵亡时 +5 金，每场最多 30 金", "—", ST_DESIGN, ""],
		],
	});

	pages.push({
		title: "06 配合关系",
		widths: [190, 240, 190, 480, 132, 160],
		rows: [
			["触发源", "产出", "谁受益", "说明", "实现状态", "你的意见"],
			["骷髅兵阵亡", "额外 +1 魂火", "冥火术士", "拾骨：阵亡时额外给 1 魂火；冥火（60 法力）消耗全部魂火，每点向随机敌人射出 1 发 0.9 倍攻击的冥火。", ST, ""],
			["任意友军阵亡", "+1 魂火", "冥火术士", "魂火：每有 1 名友军阵亡，队伍得 1 点，每场清零；冥火（60 法力）消耗全部魂火。", ST, ""],
			["魂匣（开战 / 携带者阵亡）", "开战 +1 魂火；携带者阵亡再 +1", "冥火术士", "魂匣：开战时 +1 魂火，携带者阵亡时再 +1；§10.3 适合冥火术士。", ST, ""],
			["白骨王座", "每场开战 +3 魂火", "冥火术士", "遗物 REL_001：每场开战 +3 魂火。", ST, ""],
			["冥灯携带者复生", "每次复生 +2 魂火", "冥火术士", "冥灯：携带者多 1 次复生，每次复生 +2 魂火。", ST, ""],
			["友军阵亡", "攻击 +12%（最多 10 次）", "怨灵刺客", "怨念：每有友军阵亡，攻击 +12%（最多 10 次）。", ST, ""],
			["友军阵亡", "攻击 +7%（最多 10 次）", "怨灵刺客（收魂镰）", "收魂镰：每有友军阵亡，攻击 +7%（最多 10 次）；§10.3 适合怨灵刺客。", ST, ""],
			["友军阵亡", "攻击 +6%（最多 10 次）", "存活的亡灵（4 亡灵档）", "4 亡灵：每有友军阵亡，存活的亡灵攻击 +6%（最多 10 次）。", ST, ""],
			["任意友军复生", "对方得 35 护盾，自己得 15 护盾", "对方、幽魂盾卫", "迎魂：每有友军复生，对方得 35 护盾，自己得 15 护盾。", ST, ""],
			["骷髅兵复生", "全队攻速 +8%", "全队", "葬仪铃：携带者复生时，全队攻速 +8%；§10.3 适合骷髅兵。", ST, ""],
			["幽魂盾卫复生", "生命 +30%，并得 40 护盾", "幽魂盾卫", "裹尸布：携带者复生时生命 +30%，并得 40 护盾；§10.3 适合幽魂盾卫。", ST, ""],
			["守墓人提灯", "每场首名阵亡的友军立刻复生", "非亡灵核心", "遗物 REL_002：每场首名阵亡的友军立刻复生，非亡灵也有效；§10.5 跨种族：提灯让关键角色也能复生。", ST_DESIGN, ""],
			["携带者攻击时（有魂火）", "消耗 1 魂火，追加 40% 攻击的伤害", "怨灵刺客（噬魂矛）", "噬魂矛：攻击时消耗 1 魂火，追加 40% 攻击的伤害；魂火为 0 时无效；§10.3 适合怨灵刺客。", ST, ""],
			["腐化史莱姆生命归零（带裂骨杖）", "分裂成 2 只史莱姆幼体，各带一份裂骨杖；幼体倒下时触发裂骨杖", "2 格内所有敌人", "分裂：生命归零时分裂成 2 只史莱姆幼体；幼体继承全部装备，各自可以复生 1 次，倒下时都算阵亡；裂骨杖：携带者阵亡时，对 2 格内所有敌人造成自身最大生命 25% 的伤害；§10.5 史莱姆自爆。", ST, ""],
			["腐化史莱姆生命归零（带冥灯）", "分裂成 2 只史莱姆幼体，各带一份冥灯；各自多 1 次复生，每次复生 +2 魂火", "2 只史莱姆幼体 / 冥火术士", "冥灯：携带者多 1 次复生，每次复生 +2 魂火；2 只幼体各自继承母体的星级和全部装备；§10.5 史莱姆自爆：史莱姆带裂骨杖、冥灯，分裂后两只幼体各带一份，连续爆炸。", ST, ""],
			["殉葬王冠携带者阵亡", "随机 1 名敌人失去 30% 最大生命（对 Boss 为 10%）", "敌方 / 携带者（腐化史莱姆、骷髅兵）", "殉葬王冠：携带者阵亡时，随机 1 名敌人失去 30% 最大生命（对 Boss 为 10%）；§10.3 适合腐化史莱姆、骷髅兵；§10.6 神话提案采用。", ST, ""],
			["亡灵转携带者（每有角色阵亡，敌我都算）", "携带者最大生命 +5%（最多 10 次）；获得亡灵羁绊与 1 点羁绊计数", "圣骑士等非亡灵核心", "亡灵转：携带者获得亡灵羁绊；每有角色阵亡（敌我都算），携带者最大生命 +5%（最多 10 次）；§10.5 跨种族：亡灵转给圣骑士，5 名亡灵就能开 6 档。", ST, ""],
		],
	});

	pages.push({
		title: "07 羁绊重排",
		widths: [90, 150, 140, 250, 150, 330, 150, 160],
		rows: [
			["类别", "id / 羁绊", "项目 / 成员", "原", "新", "说明", "实现状态", "你的意见"],
			// 第 07 页的“原”列与“实现状态”沿用线上手工修正版（“名称｜种族·职业｜稀有度 / 价格”）
			["角色改动", "CH_004", "盗贼", "盗贼｜兽人·刺客｜优秀 / 20", "盗贼", "种族：兽人；职业：刺客；稀有度 / 价格：普通 / 10", ST_DATA, ""],
			["角色改动", "CH_008", "术士", "术士｜恶魔·术士｜英雄 / 50", "术士", "种族：恶魔；职业：术士；稀有度 / 价格：优秀 / 20", ST_DATA, ""],
			["角色改动", "CH_013", "剑士", "剑士｜人类·战士｜优秀 / 20", "符文剑士", "种族：矮人；职业：战士；稀有度 / 价格：优秀 / 20", ST_DATA, ""],
			["角色改动", "CH_014", "精灵射手", "精灵射手｜精灵·游侠｜卓越 / 30", "角鹰射手", "种族：野兽；职业：游侠；稀有度 / 价格：卓越 / 30", ST_DATA, ""],
			["角色改动", "CH_017", "骷髅守卫", "骷髅守卫｜亡灵·守卫｜普通 / 10", "守陵骷髅", "种族：亡灵；职业：守卫；稀有度 / 价格：优秀 / 20", ST_DATA, ""],
			["角色改动", "CH_026", "恶魔巫师", "恶魔巫师｜恶魔·法师｜英雄 / 50", "恶魔巫师", "种族：恶魔；职业：法师；稀有度 / 价格：卓越 / 30", ST_DATA, ""],
			["角色改动", "CH_031", "影豹刺客", "影豹刺客｜野兽·刺客｜传说 / 100", "影豹刺客", "种族：野兽；职业：刺客；稀有度 / 价格：英雄 / 50", ST_DATA, ""],
			["角色改动", "CH_032", "元素法师", "元素法师｜元素·法师｜传说 / 100", "焰狱法师", "种族：恶魔；职业：法师；稀有度 / 价格：传说 / 100", ST_DATA, ""],
			["角色改动", "CH_033", "元素术士", "元素术士｜元素·术士｜传说 / 100", "深渊术士", "种族：恶魔；职业：术士；稀有度 / 价格：英雄 / 50", ST_DATA, ""],
			["角色改动", "CH_027", "唤骨法师改名", "骷髅法师｜亡灵·法师｜英雄 / 50", "唤骨法师", "只改名", ST_DATA, ""],
			["角色改动", "CH_012", "腐化史莱姆", "腐化史莱姆｜亡灵·守卫｜普通 / 10", "腐化史莱姆", "种族：亡灵；职业：守卫；稀有度 / 价格：卓越 / 30；生命 / 攻击 / 防御 / 攻速 / 射程：150 / 14 / 6 / 12 / 1（原 130 / 10 / 6 / 14 / 1）", ST_DATA, ""],
			["角色改动", "CH_038", "史莱姆幼体（新增）", "—（新增）", "史莱姆幼体", "种族：亡灵；职业：守卫；稀有度 / 价格：普通 / 10；生命 / 攻击 / 防御 / 攻速 / 射程：70 / 10 / 3 / 12 / 1", ST_DATA, ""],
			["汇总", "稀有度分布", "—", "—", "普通 8 / 优秀 8 / 卓越 9 / 英雄 7 / 传说 4 / 神话 2，共 38", "未列出的不动", ST_DATA, ""],
			["档位", "人类", "成员 5", "2/4/6", "2/4", "", ST_DATA, ""],
			["档位", "精灵", "成员 5", "2/4/6", "2/4", "", ST_DATA, ""],
			["档位", "兽人", "成员 5", "1/2/3/4/5", "2/4", "", ST_DATA, ""],
			["档位", "矮人", "成员 4", "2/3", "2/3", "", ST_DATA, ""],
			["档位", "恶魔", "成员 5", "1/2/3", "2/4", "", ST_DATA, ""],
			["档位", "亡灵", "成员 8", "3/5/7", "2/4/6", "", ST_DATA, ""],
			["档位", "野兽", "成员 4", "2/3", "2/3", "", ST_DATA, ""],
			["档位", "元素", "成员 0", "2", "删除", "去掉元素种族：已确认", ST_DATA, ""],
			["档位", "守卫", "成员 7", "2/3/4", "2/4", "", ST_DATA, ""],
			["档位", "战士、刺客", "成员 6", "2/3/4", "2/4", "", ST_DATA, ""],
			["档位", "法师", "成员 5", "2/3/4", "2/4", "", ST_DATA, ""],
			["档位", "游侠、术士、辅助", "成员 4", "2/3/4", "2/3", "", ST_DATA, ""],
			["不动", "元素圣灵、大贤者", "独立羁绊", "—", "不动", "两条独立羁绊不动", ST_UNCHANGED, ""],
			["确认", "元素（种族）", "去掉元素种族", "§8 待确认", "已确认", "去掉元素种族：已确认", ST_DATA, ""],
		],
	});

	pages.push({
		title: "08 装备系统",
		widths: [170, 260, 660, 150, 180],
		rows: [
			["模块", "项目 / 方案", "内容 / 说明", "实现状态", "你的意见"],
			["§11.1 方案对比", "两两合成（云顶之弈式）", "不采用。6 种原料只有 21 种组合，装不下 8 个流派；每局掉落少，容易卡一件散件；还要背配方", ST_SUGGEST, ""],
			["§11.1 方案对比", "随机升档（原“锻造处”）", "只保留为事件。不能指望它凑 BD", ST_SUGGEST, ""],
			["§11.1 方案对比", "单件升级三选一", "采用。每件基础装备都有用，玩家靠选择定方向", ST_SUGGEST, ""],
			["§11.1 方案对比", "结论", "单件升级、三选一，不做两两合成；不引入锻造石：现在金币本来就花不完，锻造直接收金币，少一种货币。", ST_SUGGEST, ""],
			["§11.2 四个档位", "基础（6 件）", "内容：纯属性；怎么得到：商店、战斗掉落、事件；限制：可重复携带", ST_SUGGEST, ""],
			["§11.2 四个档位", "优质", "内容：基础属性 + 1 个效果；怎么得到：1 件基础 + 40 金，三选一；限制：可重复携带，效果按各自上限叠加", ST_SUGGEST, ""],
			["§11.2 四个档位", "传说", "内容：两件原料的属性 + 改变玩法的效果；怎么得到：2 件指定优质 + 80 金；限制：每名角色最多 1 件", ST_SUGGEST, ""],
			["§11.2 四个档位", "神话", "内容：流派的终极效果；怎么得到：1 件任意传说 + 1 个深渊核心 + 120 金，三选一；限制：每队最多 1 件", ST_SUGGEST, ""],
			["§11.2 四个档位", "转职装备", "特殊的传说，不进锻造池，只从事件、精英和 Boss 获得。", ST_SUGGEST, ""],
			["§11.3 三选一规则", "固定归属", "每件优质装备固定属于一种基础装备，例如铁剑只能出收魂镰这一类。", ST_SUGGEST, ""],
			["§11.3 三选一规则", "候选 3 件", "候选 3 件中，至少 1 件匹配当前已激活的羁绊，至少 1 件是通用装备。", ST_SUGGEST, ""],
			["§11.3 三选一规则", "刷新候选", "刷新候选 10 金；同一件基础装备的候选会保留，不能靠反复打开界面刷新。", ST_SUGGEST, ""],
			["§11.3 三选一规则", "传说配方", "传说配方固定并直接显示在装备说明里：集齐一件就提示还差哪件。", ST_SUGGEST, ""],
			["§11.4 锻造地点", "优质", "准备阶段随时可以锻造优质。", ST_SUGGEST, ""],
			["§11.4 锻造地点", "传说和神话", "传说和神话只能在休息处或锻造事件里做。休息处的“锻造”选项：本次锻造半价。", ST_SUGGEST, ""],
			["§11.4 锻造地点", "深渊核心", "由第 12、24 节点的 Boss 掉落，每局最多 2 个。", ST_SUGGEST, ""],
			["§11.4 锻造地点", "换人与出售", "装备在战斗之间可以自由换人；出售返还一半投入。", ST_SUGGEST, ""],
			["§11.5 价格（占位）", "基础 / 优质 / 传说", "基础 20 金。做一件优质共 60 金，一件传说共 200 金。", ST_SUGGEST, ""],
			["§11.5 价格（占位）", "核心造价示例", "3 名核心各 3 件优质共 540 金，约为全程基础收入 3600 金的 15%。", ST_SUGGEST, ""],
			["§11.6 基础装备属性（建议）", "铁剑", "攻击 +5（不变）", ST_SUGGEST, ""],
			["§11.6 基础装备属性（建议）", "长矛", "攻击 +3，攻速 +5%（与铁剑区分）", ST_SUGGEST, ""],
			["§11.6 基础装备属性（建议）", "小圆盾", "防御 +3，生命 +40", ST_SUGGEST, ""],
			["§11.6 基础装备属性（建议）", "水晶球", "初始法力 +20（原“法强”在战斗里没有对应属性）", ST_SUGGEST, ""],
			["§11.6 基础装备属性（建议）", "法杖", "技能伤害 +15%（同上）", ST_SUGGEST, ""],
			["§11.6 基础装备属性（建议）", "草鞋", "攻速 +10%（原“移速”作用太小）", ST_SUGGEST, ""],
			["§11.7 总数", "基础", "6", ST_SUGGEST, ""],
			["§11.7 总数", "通用优质（含收魂镰、裂骨杖这类多个流派能用的）", "6", ST_SUGGEST, ""],
			["§11.7 总数", "流派专属优质（8 个流派 × 4）", "32", ST_SUGGEST, ""],
			["§11.7 总数", "流派传说（8 × 1）", "8", ST_SUGGEST, ""],
			["§11.7 总数", "转职（7 个种族）", "7", ST_SUGGEST, ""],
			["§11.7 总数", "神话", "4", ST_SUGGEST, ""],
			["§11.7 总数", "合计", "63", ST_SUGGEST, ""],
			["§11.7 总数", "说明", "比原计划 42 件多 21 件。装备只需要一张 32px 图标，主要成本在效果和测试；若要压缩，先把专属优质从 4 减到 3（合计 55）。", ST_SUGGEST, ""],
		],
	});

	return pages;
}

function loadMeta() {
	if (!fs.existsSync(META_PATH)) return {};
	try {
		return JSON.parse(fs.readFileSync(META_PATH, "utf8"));
	} catch {
		return {};
	}
}

function saveMeta(meta) {
	fs.writeFileSync(META_PATH, JSON.stringify(meta, null, 2) + "\n", "utf8");
}

function baseTitle(title) {
	return String(title).replace(/^\d+\s*/, "").trim();
}

function opinionKeyCandidates(title, header, row) {
	const t = baseTitle(title);
	const h = header.map((v) => cellText(v).trim());
	const cell = (name) => {
		const i = h.indexOf(name);
		return i >= 0 ? cellText(row[i]).trim() : "";
	};
	let key;
	if (t === "总览") {
		key = `总览|${cell("项目")}`;
	} else if (t === "羁绊") {
		key = `羁绊|${cell("档位")}`;
	} else if (t === "角色") {
		key = `角色|${cell("id")}`;
	} else if (t === "装备") {
		key = `装备|${cell("id")}`;
	} else if (t === "遗物事件条款") {
		const eff = cell("选项/效果");
		const mark = (eff.match(/^[①②③④⑤⑥⑦⑧⑨⑩]/) || [""])[0];
		key = `遗物事件条款|${cell("类型")}|${cell("id")}|${cell("名称")}|${mark}`;
	} else if (t === "配合关系") {
		key = `配合关系|${cell("触发源")}|${cell("产出")}|${cell("谁受益")}`;
	} else if (t === "羁绊重排") {
		key = `羁绊重排|${cell("类别")}|${cell("id / 羁绊")}`;
	} else if (t === "装备系统") {
		key = `装备系统|${cell("模块")}|${cell("项目 / 方案")}`;
	} else {
		key = `${t}|${cell(h[0] || "")}`;
	}
	// 统一旧词“再起”为“复生”；打法序号变化时按后缀匹配（如 打法 3·跨种族 → 打法 4·跨种族）
	key = key.replaceAll("再起", "复生").replace(/(总览\|打法) \d+·/g, "$1·");
	const list = [key];
	if (t === "总览" && key === "总览|原型结果·收割装备") list.push("总览|原型结果·装备");
	if (t === "总览" && key === "总览|关键词·复生") list.push("总览|关键词·再起");
	if (t === "羁绊重排") {
		const cat = cell("类别");
		const name = cell("id / 羁绊");
		if (cat === "档位" && (name === "守卫" || name === "战士、刺客")) {
			list.push("羁绊重排|档位|守卫、战士、刺客");
		}
	}
	return list;
}

async function readExistingState(t, ssToken) {
	const opinions = new Map();
	const oldStats = new Map();
	const q = await call(t, "GET", `/sheets/v3/spreadsheets/${ssToken}/sheets/query`);
	for (const s of q.sheets || []) {
		const d = await call(t, "GET", `/sheets/v2/spreadsheets/${ssToken}/values/${s.sheet_id}!A1:Z500`);
		const raw = (d.valueRange && d.valueRange.values) || [];
		let maxRow = 0;
		let maxCol = 0;
		for (let r = 0; r < raw.length; r++) {
			const row = raw[r] || [];
			for (let c = 0; c < row.length; c++) {
				if (cellText(row[c]).trim() !== "") {
					if (r + 1 > maxRow) maxRow = r + 1;
					if (c + 1 > maxCol) maxCol = c + 1;
				}
			}
		}
		oldStats.set(s.title, { maxRow, maxCol });
		if (maxRow === 0) continue;
		const header = (raw[0] || []).map((v) => cellText(v).trim());
		const opCol = header.indexOf("你的意见");
		if (opCol < 0) continue;
		for (let r = 1; r < maxRow; r++) {
			const row = (raw[r] || []).map((v) => cellText(v));
			const opinion = cellText((raw[r] || [])[opCol]).trim();
			if (!opinion) continue;
			const key = opinionKeyCandidates(s.title, header, row)[0];
			opinions.set(key, opinion);
		}
	}
	return { opinions, oldStats };
}

function applyRetainedOpinions(pages, opinions) {
	if (!opinions || opinions.size === 0) return 0;
	let carried = 0;
	const used = new Set();
	for (const page of pages) {
		const header = page.rows[0].map((v) => String(v));
		const opCol = header.indexOf("你的意见");
		if (opCol < 0) continue;
		for (let r = 1; r < page.rows.length; r++) {
			const cands = opinionKeyCandidates(page.title, header, page.rows[r]);
			for (const k of cands) {
				const v = opinions.get(k);
				if (v && v.trim() !== "") {
					page.rows[r][opCol] = v;
					carried++;
					used.add(k);
					break;
				}
			}
		}
	}
	for (const [k, v] of opinions) {
		if (!used.has(k) && v.trim() !== "") console.warn(`[提示] 旧意见未匹配到新行：${k} = ${v}`);
	}
	return carried;
}

async function clearRange(t, ssToken, sheetId, r1, r2, c1, c2) {
	if (r1 > r2 || c1 > c2) return;
	const empty = Array.from({ length: r2 - r1 + 1 }, () => Array.from({ length: c2 - c1 + 1 }, () => ""));
	const range = `${sheetId}!${colLetter(c1)}${r1}:${colLetter(c2)}${r2}`;
	await call(t, "PUT", `/sheets/v2/spreadsheets/${ssToken}/values`, {
		valueRange: { range, values: empty },
	});
}

async function clearResidualRows(t, ssToken, sheetId, oldStat, newRows) {
	if (!oldStat) return;
	const newRowCount = newRows.length;
	const newColCount = newRows[0].length;
	const oldMaxRow = oldStat.maxRow || 0;
	const oldMaxCol = oldStat.maxCol || 0;
	if (oldMaxRow > newRowCount) {
		await clearRange(t, ssToken, sheetId, newRowCount + 1, oldMaxRow, 1, Math.max(oldMaxCol, 1));
	}
	if (oldMaxCol > newColCount) {
		const lastRow = Math.max(oldMaxRow, newRowCount);
		await clearRange(t, ssToken, sheetId, 1, lastRow, newColCount + 1, oldMaxCol);
	}
}

async function ensureSheets(t, ssToken, names) {
	const q = await call(t, "GET", `/sheets/v3/spreadsheets/${ssToken}/sheets/query`);
	const sheets = q.sheets || [];
	const ids = {};
	for (const s of sheets) ids[s.title] = s.sheet_id;

	// 新建的表格默认带一个空白工作表：直接改名成第一页，避免多出空白页
	const first = names[0];
	if (!ids[first]) {
		const untracked = sheets.find((s) => !names.includes(s.title));
		if (untracked) {
			await call(t, "POST", `/sheets/v2/spreadsheets/${ssToken}/sheets_batch_update`, {
				requests: [{ updateSheet: { properties: { sheetId: untracked.sheet_id, title: first, index: 0 } } }],
			});
			ids[first] = untracked.sheet_id;
		}
	}

	for (let i = 0; i < names.length; i++) {
		const name = names[i];
		if (ids[name]) continue;
		const add = await call(t, "POST", `/sheets/v2/spreadsheets/${ssToken}/sheets_batch_update`, {
			requests: [{ addSheet: { properties: { title: name, index: i } } }],
		});
		const replies = add.replies || [];
		const props = replies[0] && replies[0].addSheet && replies[0].addSheet.properties;
		const sheetId = props && (props.sheetId || props.sheet_id);
		if (!sheetId) throw new Error(`新增工作表失败：${name}`);
		ids[name] = sheetId;
	}
	return ids;
}

async function writeGrid(t, ssToken, sheetId, rows) {
	const padded = padRows(rows);
	const lastCol = colLetter(padded[0].length);
	await call(t, "PUT", `/sheets/v2/spreadsheets/${ssToken}/values`, {
		valueRange: {
			range: `${sheetId}!A1:${lastCol}${padded.length}`,
			values: padded,
		},
	});
}

async function freezeHeader(t, ssToken, sheetId) {
	await call(t, "POST", `/sheets/v2/spreadsheets/${ssToken}/sheets_batch_update`, {
		requests: [{ updateSheet: { properties: { sheetId, frozenRowCount: 1, frozenColCount: 0 } } }],
	});
}

async function applyBaseStyles(t, ssToken, sheetId, rows) {
	const width = rows[0].length;
	const lastCol = colLetter(width);
	const lastRow = rows.length;
	const border = { borderType: "FULL_BORDER", borderColor: "#D0D7DE" };
	await call(t, "PUT", `/sheets/v2/spreadsheets/${ssToken}/styles_batch_update`, {
		data: [
			{
				ranges: [`${sheetId}!A1:${lastCol}${lastRow}`],
				style: { ...border, vAlign: 0 },
			},
			{
				ranges: [`${sheetId}!A1:${lastCol}1`],
				style: { ...border, font: { bold: true }, backColor: "#DDEBF7", hAlign: 1, vAlign: 1 },
			},
		],
	});
}

async function applyWordWrap(t, ssToken, sheetId, rows) {
	const width = rows[0].length;
	const cells = Array.from({ length: rows.length }, () =>
		Array.from({ length: width }, () => ({ cell_styles: { word_wrap: "auto-wrap" } })),
	);
	const range = `A1:${colLetter(width)}${rows.length}`;
	const input = { excel_id: ssToken, sheet_id: sheetId, range, cells };
	await call(t, "POST", `/sheet_ai/v2/spreadsheets/${ssToken}/tools/invoke_write`, {
		tool_name: "set_cell_range",
		input: JSON.stringify(input),
	});
}

async function setColumnWidths(t, ssToken, sheetId, widths) {
	for (let i = 0; i < widths.length; i++) {
		await call(t, "PUT", `/sheets/v2/spreadsheets/${ssToken}/dimension_range`, {
			dimension: { sheetId, majorDimension: "COLUMNS", startIndex: i + 1, endIndex: i + 1 },
			dimensionProperties: { fixedSize: widths[i] },
		});
	}
}

function textWidthPx(text) {
	let px = 0;
	for (const ch of String(text ?? "")) {
		const code = ch.codePointAt(0);
		px += code > 0x2e80 ? 15 : 8;
	}
	return px;
}

function estimateLines(text, widthPx) {
	const cap = Math.max(widthPx - 16, 24);
	let lines = 0;
	for (const seg of String(text ?? "").split("\n")) {
		lines += Math.max(1, Math.ceil(textWidthPx(seg) / cap));
	}
	return Math.max(1, lines);
}

function calcRowHeight(row, widths, isHeader) {
	if (isHeader) return 34;
	let lines = 1;
	for (let c = 0; c < row.length; c++) {
		lines = Math.max(lines, estimateLines(row[c], widths[c] || 100));
	}
	return Math.min(240, Math.max(28, lines * 18 + 8));
}

async function setRowHeights(t, ssToken, sheetId, rows, widths) {
	const heights = rows.map((r, i) => calcRowHeight(r, widths, i === 0));
	let start = 0;
	while (start < heights.length) {
		let end = start;
		while (end + 1 < heights.length && heights[end + 1] === heights[start]) end++;
		await call(t, "PUT", `/sheets/v2/spreadsheets/${ssToken}/dimension_range`, {
			dimension: { sheetId, majorDimension: "ROWS", startIndex: start + 1, endIndex: end + 1 },
			dimensionProperties: { fixedSize: heights[start] },
		});
		start = end + 1;
	}
}

function cellText(v) {
	if (v === null || v === undefined) return "";
	if (Array.isArray(v)) return v.map((e) => (e && e.text) || "").join("");
	if (typeof v === "object") return v.text ?? "";
	return String(v);
}

async function fetchSheetRaw(t, ssToken, sheetId) {
	const range = `${sheetId}!A1:Z500`;
	const d = await call(t, "GET", `/sheets/v2/spreadsheets/${ssToken}/values/${range}`);
	return (d.valueRange && d.valueRange.values) || [];
}

async function verify(t, ssToken, pages) {
	const q = await call(t, "GET", `/sheets/v3/spreadsheets/${ssToken}/sheets/query`);
	const byTitle = new Map((q.sheets || []).map((s) => [s.title, s]));
	let failed = 0;
	let totalDataRows = 0;
	for (const page of pages) {
		const sheet = byTitle.get(page.title);
		if (!sheet) {
			console.error(`[核对失败] 缺少工作表：${page.title}`);
			failed++;
			continue;
		}
		const expected = padRows(page.rows);
		const actualRaw = await fetchSheetRaw(t, ssToken, sheet.sheet_id);
		let pageErrors = 0;
		for (let r = 0; r < expected.length; r++) {
			const actualRow = actualRaw[r] || [];
			for (let c = 0; c < expected[r].length; c++) {
				const want = String(expected[r][c] ?? "");
				const got = cellText(actualRow[c]);
				if (want !== got) {
					if (pageErrors < 8) {
						console.error(`[核对失败] ${page.title} ${colLetter(c + 1)}${r + 1} 期望=${JSON.stringify(want)} 实际=${JSON.stringify(got)}`);
					}
					pageErrors++;
				}
			}
		}
		// 扫描预期范围之外的任何非空单元格，确认没有旧内容残留行/列
		for (let r = 0; r < actualRaw.length; r++) {
			const row = actualRaw[r] || [];
			for (let c = 0; c < row.length; c++) {
				const got = cellText(row[c]);
				if (got.trim() === "") continue;
				const within = r < expected.length && c < expected[r].length;
				if (!within) {
					if (pageErrors < 12) {
						console.error(`[核对失败] ${page.title} 残留内容 ${colLetter(c + 1)}${r + 1}=${JSON.stringify(got)}`);
					}
					pageErrors++;
				}
			}
		}
		totalDataRows += expected.length - 1;
		console.log(`${page.title}: ${expected.length - 1} 行数据（共 ${expected.length} 行含表头），单元格${pageErrors ? `差异/残留 ${pageErrors} 处` : "全部一致且无残留"}`);
		failed += pageErrors;
	}

	// 关键内容核对：逐项检查 v0.7 文档里的硬约束
	const checks = [];
	const findPage = (title) => pages.find((p) => p.title === title);
	const allHeadersOk = pages.every((p) => {
		const h = p.rows[0];
		return h[h.length - 2] === "实现状态" && h[h.length - 1] === "你的意见";
	});
	checks.push(["每页末两列为 实现状态 / 你的意见", allHeadersOk]);
	checks.push(["全部内容已无“再起”字样", pages.every((p) => p.rows.every((r) => r.every((c) => !String(c).includes("再起"))))]);
	checks.push(["全部内容使用“复生”", pages.some((p) => p.title === "01 总览" && p.rows.some((r) => r.join("|").includes("复生")))]);

	const o = findPage("01 总览");
	const oMap = new Map(o.rows.slice(1).map((r) => [r[0], r[1]]));
	checks.push(["01 四种打法", ["打法 1·冥火爆发", "打法 2·怨灵独走", "打法 3·史莱姆自爆", "打法 4·跨种族"].every((k) => oMap.has(k))]);
	checks.push(["01 三个关键词", ["关键词·复生", "关键词·魂火", "关键词·阵亡效果"].every((k) => oMap.has(k))]);
	checks.push(["01 分裂规则 3 行", [...oMap.keys()].filter((k) => k.startsWith("分裂规则·")).length === 3]);
	checks.push(["01 v0.7 原型结果逐条", ["原型结果·档位", "原型结果·分裂", "原型结果·收割装备", "原型结果·裂骨杖", "原型结果·亡灵转"].every((k) => oMap.has(k)) && [...oMap.keys()].filter((k) => k.startsWith("原型结果·神话提案·")).length >= 4]);
	checks.push(["01 注明“可以被治疗”未测", (oMap.get("关键词·复生") || "").includes("可以被治疗（未测）") && (oMap.get("原型说明") || "").includes("没有测到")]);

	const o2Keys = findPage("02 羁绊").rows.slice(1).map((r) => r[0]);
	checks.push(["02 含 §9.4 三种方案与结论", o2Keys.filter((k) => k.includes("§9.4") && k.includes("方案")).length === 3 && o2Keys.includes("§9.4 结论")]);

	const roleRows = findPage("03 角色").rows.slice(1);
	checks.push(["03 角色 8 人含幼体", roleRows.length === 8 && roleRows.map((r) => r[0]).join(",") === "CH_010,CH_038,CH_017,CH_012,CH_021,CH_027,CH_028,CH_036"]);
	checks.push(["03 角色 价格", roleRows.map((r) => r[2]).join(",") === "10,10,20,30,30,50,50,100"]);
	const slime = roleRows.find((r) => r[0] === "CH_012");
	const larva = roleRows.find((r) => r[0] === "CH_038");
	checks.push(["03 史莱姆与幼体属性用 v0.7 追加表", !!slime && slime[6] === "150" && slime[7] === "14" && slime[8] === "6" && slime[9] === "1" && !!larva && larva[6] === "70" && larva[7] === "10" && larva[8] === "3" && larva[9] === "1"]);

	const eqPage = findPage("04 装备");
	const eqHeader = eqPage.rows[0].map(String);
	const eqRows = eqPage.rows.slice(1);
	const eqIdRows = eqRows.filter((r) => String(r[0]).startsWith("EQP_"));
	checks.push(["04 装备 9 件", eqIdRows.length === 9]);
	checks.push(["04 列名 获得方式 / 原型结果", eqHeader.includes("获得方式") && eqHeader.includes("原型结果") && !eqHeader.includes("原型胜率")]);
	checks.push(["04 原型结果带白板基准", eqIdRows.find((r) => r[0] === "EQP_013")?.[7] === "白板 49% → 装备 54%" && eqIdRows.find((r) => r[0] === "EQP_042")?.[7] === "白板 25% → 装备 56%"]);
	checks.push(["04 转职通用规则单独行", eqRows.some((r) => r[1] === "规则·转职装备" && String(r[5]).includes("同一种转职每队最多 1 件"))]);

	const relicRows = findPage("05 遗物事件条款").rows.slice(1);
	checks.push(["05 亡灵契约①付60金得亡灵转", relicRows.some((r) => r[1] === "EVT_002" && r[3] === "① 付 60 金，得亡灵转" && r[4] === "付 60 金")]);
	checks.push(["05 事件选项逐行", relicRows.filter((r) => r[0].startsWith("事件")).length === 9]);
	checks.push(["05 守墓人提灯/人寿险仅设计", relicRows.find((r) => r[1] === "REL_002")?.[5] === ST_DESIGN && relicRows.find((r) => r[2] === "人寿险")?.[5] === ST_DESIGN]);

	const comboRows = findPage("06 配合关系").rows.slice(1);
	const comboTxt = comboRows.map((r) => r.join("|")).join("\n");
	checks.push(["06 含 骷髅兵阵亡→魂火→冥火术士", comboRows.some((r) => r[0] === "骷髅兵阵亡" && r[1].includes("魂火") && r[2] === "冥火术士")]);
	checks.push([
		"06 补全 噬魂矛/裂骨杖+分裂/冥灯+史莱姆/殉葬王冠/亡灵转",
		["噬魂矛", "裂骨杖", "冥灯", "殉葬王冠", "亡灵转"].every((k) => comboTxt.includes(k))
			&& comboRows.some((r) => r[0].includes("腐化史莱姆") && r[1].includes("裂骨杖"))
			&& comboRows.some((r) => r[0].includes("腐化史莱姆") && r[1].includes("冥灯")),
	]);

	const reRows = findPage("07 羁绊重排").rows.slice(1);
	const findRe = (id) => reRows.find((r) => r[1] === id);
	checks.push(["07 手工“原”列保留", findRe("CH_004")?.[3] === "盗贼｜兽人·刺客｜优秀 / 20" && findRe("CH_012")?.[3] === "腐化史莱姆｜亡灵·守卫｜普通 / 10" && findRe("CH_038")?.[3] === "—（新增）"]);
	checks.push(["07 手工状态保留", reRows.filter((r) => r[6] === ST_DATA).length === 26 && reRows.find((r) => r[0] === "不动")?.[6] === ST_UNCHANGED]);
	checks.push(["07 新增两行角色改动", !!findRe("CH_012") && !!findRe("CH_038")]);
	checks.push(["07 新档位表行", reRows.some((r) => r[0] === "档位" && r[1] === "守卫" && r[2] === "成员 7" && r[4] === "2/4") && reRows.some((r) => r[0] === "档位" && r[1] === "战士、刺客" && r[2] === "成员 6" && r[4] === "2/4") && reRows.some((r) => r[0] === "档位" && r[1] === "亡灵" && r[2] === "成员 8") && !reRows.some((r) => r[1] === "守卫、战士、刺客")]);
	checks.push(["07 标注 去掉元素种族：已确认", reRows.some((r) => r.join("|").includes("去掉元素种族：已确认"))]);

	const sysPage = findPage("08 装备系统");
	const sysRows = sysPage.rows.slice(1);
	checks.push(["08 实现状态统一 建议，待确认", sysRows.length > 0 && sysRows.every((r) => r[3] === ST_SUGGEST)]);
	checks.push(["08 含方案/四档/三选一/锻造/价格/基础属性/总数", ["§11.1 方案对比", "§11.2 四个档位", "§11.3 三选一规则", "§11.4 锻造地点", "§11.5 价格（占位）", "§11.6 基础装备属性（建议）", "§11.7 总数"].every((k) => sysRows.some((r) => r[0] === k))]);
	checks.push(["08 四档与合计 63", ["基础（6 件）", "优质", "传说", "神话"].every((k) => sysRows.some((r) => r[1] === k)) && sysRows.some((r) => r[1] === "合计" && r[2] === "63")]);

	let keyFailed = 0;
	for (const [name, ok] of checks) {
		if (!ok) console.error(`关键核对失败：${name}`);
		keyFailed += ok ? 0 : 1;
	}
	const total = failed + keyFailed;
	if (total) throw new Error(`核对未通过：${total} 处问题`);
	console.log(`核对通过：${pages.length} 页，${totalDataRows} 行数据，全部单元格与关键数值一致，无残留。`);
}

async function moveDocsToWiki(t, ssToken) {
	// 备用路径：把刚在应用云空间建好的这一张表移到指定知识库父节点下
	const moved = await call(t, "POST", `/wiki/v2/spaces/${WIKI_SPACE}/nodes/move_docs_to_wiki`, {
		parent_wiki_token: PARENT_NODE,
		obj_type: "sheet",
		obj_token: ssToken,
	});
	if (moved.wiki_token) return moved.wiki_token;
	if (moved.applied) {
		const err = new Error("move_docs_to_wiki 提交了迁入申请，等待管理员审批");
		err.code = "applied";
		err.msg = "waiting approval";
		throw err;
	}
	if (!moved.task_id) throw new Error("move_docs_to_wiki 未返回 wiki_token 或 task_id");
	const taskId = moved.task_id;
	console.log(`移入知识库为异步任务：task_id=${taskId}`);
	for (let i = 0; i < 60; i++) {
		const res = await call(t, "GET", `/wiki/v2/tasks/${encodeURIComponent(taskId)}?task_type=move`);
		const task = res.task || res;
		const results = task.move_result || res.move_result || [];
		const failed = results.find((r) => Number(r.status) < 0);
		if (failed) {
			const err = new Error(`move task ${taskId} status=${failed.status} status_msg=${failed.status_msg || ""}`);
			err.code = failed.status;
			err.msg = failed.status_msg || "move failed";
			throw err;
		}
		const done = results.find((r) => Number(r.status) === 0 && r.node && (r.node.node_token || r.node.nodeToken));
		if (done) return done.node.node_token || done.node.nodeToken;
		const node = task.node || res.node;
		if (node && (node.node_token || node.nodeToken)) return node.node_token || node.nodeToken;
		await sleep(2000);
	}
	const err = new Error(`查询移动任务超时：task_id=${taskId}`);
	err.code = "timeout";
	err.msg = "move task timeout";
	throw err;
}

async function listWikiChildren(t) {
	const items = [];
	let pageToken = "";
	do {
		const qs = new URLSearchParams({ parent_node_token: PARENT_NODE, page_size: "50" });
		if (pageToken) qs.set("page_token", pageToken);
		const data = await call(t, "GET", `/wiki/v2/spaces/${WIKI_SPACE}/nodes?${qs.toString()}`);
		items.push(...(data.items || []));
		pageToken = data.has_more ? (data.page_token || "") : "";
	} while (pageToken);
	return items;
}

async function verifyWikiChild(t, ssToken, nodeToken) {
	const items = await listWikiChildren(t);
	const hit = items.find((n) => (nodeToken && n.node_token === nodeToken) || n.obj_token === ssToken);
	if (!hit) throw new Error(`知识库父节点 ${PARENT_NODE} 下未找到新表（title=${TITLE}）`);
	console.log(`知识库父节点子节点确认：${hit.title}（node_token=${hit.node_token}，obj_token=${hit.obj_token}）`);
	console.log(`父节点子节点：${items.map((n) => n.title).join(" / ")}`);
	return hit;
}

async function main() {
	// 表里有策划手填的「你的意见」，重写会清空；第 07 页也在线上手工修正过。
	if (fs.existsSync(path.join(ROOT, "docs", ".feishu_bd.json")) && !process.argv.includes("--force")) {
		console.error("评审表已存在，重跑会覆盖「你的意见」；确认要覆盖请加 --force");
		process.exitCode = 1;
		return;
	}
	const args = process.argv.slice(2);
	const dry = args.includes("--dry");
	const verifyOnly = args.includes("--verify");
	const pages = buildPages();

	if (dry) {
		for (const page of pages) console.log(`${page.title}: ${page.rows.length - 1} 行数据 × ${Math.max(...page.rows.map((r) => r.length))} 列`);
		return;
	}

	const t = await token();
	const meta = loadMeta();
	if (verifyOnly) {
		if (!meta.ssToken) throw new Error("缺少 docs/.feishu_bd.json（ssToken），无法读回核对");
		await verify(t, meta.ssToken, pages);
		if (meta.nodeToken) {
			await verifyWikiChild(t, meta.ssToken, meta.nodeToken);
		} else {
			console.warn("表格尚未移入知识库（meta 中没有 nodeToken），跳过父节点子节点确认");
		}
		return;
	}

	let ssToken = meta.ssToken;
	const isExistingTable = Boolean(ssToken);
	let sheetUrl = meta.sheetUrl || (ssToken ? `https://my.feishu.cn/sheets/${ssToken}` : "");
	let nodeToken = meta.nodeToken || "";
	let moveError = null;
	let directError = null;
	let oldStats = new Map();

	if (!ssToken) {
		try {
			// 首选：直接在知识库指定父节点下新建电子表格
			const created = await call(t, "POST", `/wiki/v2/spaces/${WIKI_SPACE}/nodes`, {
				obj_type: "sheet",
				parent_node_token: PARENT_NODE,
				node_type: "origin",
				title: TITLE,
			});
			const node = created.node || {};
			ssToken = node.obj_token;
			if (!ssToken) throw new Error("知识库创建节点成功但未返回 obj_token");
			nodeToken = node.node_token || "";
			sheetUrl = `https://my.feishu.cn/sheets/${ssToken}`;
			const wikiUrl = nodeToken ? `https://my.feishu.cn/wiki/${nodeToken}` : sheetUrl;
			saveMeta({ ssToken, url: wikiUrl, wikiUrl, sheetUrl, nodeToken });
			console.log(`已在知识库新建表格：${wikiUrl}`);
		} catch (e) {
			directError = e;
			console.warn(`知识库直接新建失败：code=${e.code ?? "?"} msg=${e.msg ?? e.message}`);
			// 备用：先在应用云空间新建这一张表，再尝试移入知识库
			const created = await call(t, "POST", "/sheets/v3/spreadsheets", { title: TITLE });
			const sheet = created.spreadsheet || {};
			ssToken = sheet.spreadsheet_token;
			if (!ssToken) throw new Error("应用云空间新建表格未返回 spreadsheet_token");
			sheetUrl = sheet.url || `https://my.feishu.cn/sheets/${ssToken}`;
			saveMeta({ ssToken, url: sheetUrl, wikiUrl: "", sheetUrl, nodeToken: "" });
			console.log(`已在应用云空间新建表格：${sheetUrl}`);
		}
	} else {
		console.log(`更新已有表格：${ssToken}`);
	}

	// 没有 wiki 节点 token 时（首次失败后，或上次移动失败后重跑），尝试把这一张表移到父节点下
	if (!nodeToken && ssToken) {
		try {
			nodeToken = await moveDocsToWiki(t, ssToken);
			const wikiUrl = `https://my.feishu.cn/wiki/${nodeToken}`;
			saveMeta({ ssToken, url: wikiUrl, wikiUrl, sheetUrl, nodeToken });
			console.log(`已移入知识库父节点：${wikiUrl}`);
		} catch (e) {
			moveError = e;
			console.warn(`移入知识库失败：code=${e.code ?? "?"} msg=${e.msg ?? e.message}`);
			if (directError) {
				console.warn(`直接新建失败码：${directError.code ?? "?"}；移动失败码：${e.code ?? "?"}；云空间表格保留：${sheetUrl}`);
			} else {
				console.warn(`移动失败码：${e.code ?? "?"}；云空间表格保留：${sheetUrl}`);
			}
		}
	}

	// 覆盖前先读线上现存数据：保留「你的意见」里非空意见（按行 id/名称对应），并记录旧行范围用于清理残留
	if (isExistingTable) {
		const existing = await readExistingState(t, ssToken);
		oldStats = existing.oldStats;
		const carried = applyRetainedOpinions(pages, existing.opinions);
		console.log(`已读取线上「你的意见」：非空 ${existing.opinions.size} 条，按 id/名称带回 ${carried} 条`);
	}

	const ids = await ensureSheets(t, ssToken, pages.map((p) => p.title));
	for (const page of pages) {
		const sheetId = ids[page.title];
		await writeGrid(t, ssToken, sheetId, page.rows);
		await clearResidualRows(t, ssToken, sheetId, oldStats.get(page.title), page.rows);
		await freezeHeader(t, ssToken, sheetId);
		await applyBaseStyles(t, ssToken, sheetId, page.rows);
		try {
			await applyWordWrap(t, ssToken, sheetId, page.rows);
		} catch (e) {
			console.warn(`自动换行设置失败（${page.title}）：${e.message}`);
		}
		await setColumnWidths(t, ssToken, sheetId, page.widths);
		await setRowHeights(t, ssToken, sheetId, page.rows, page.widths);
		console.log(`写入 ${page.title}：${page.rows.length - 1} 行数据 + 表头，已冻结首行并设置样式`);
	}

	if (nodeToken) {
		await verifyWikiChild(t, ssToken, nodeToken);
		const latest = loadMeta();
		console.log(`完成：${latest.wikiUrl || latest.url || ssToken}`);
	} else if (moveError) {
		console.log(`完成（未移入知识库）：${sheetUrl}`);
		process.exitCode = 2;
	} else {
		const latest = loadMeta();
		console.log(`完成：${latest.wikiUrl || latest.url || ssToken}`);
	}
}

main().catch((e) => {
	console.error("ERROR:", e.message);
	process.exitCode = 1;
});
