# -*- coding: utf-8 -*-
## 遗物获取（纯静态，不存状态）：3 选 1 怎么抽、对不对得上阵容。
## relics.json 来自飞书、没有“需要什么”的字段，条件先写在这里。设计：docs/event_relic_clause_design.md 第 7 节。
class_name RunRelics
extends RefCounted

## 遗物要真的起作用需要什么：traits 全部满足，或有 equips / skills 里的任意一个。
## why 接在“你现在”后面。没列出的遗物谁都能用。
const NEEDS := {
	"REL_001": {"fits": ["亡灵"], "skills": [UndeadRules.SKILL_HELLFIRE], "equips": [EquipRules.SPEAR_ID],
		"why": "没有冥火术士或噬魂矛"},
	"REL_003": {"fits": ["人族"], "traits": {"人族": 1}, "why": "没有人族"},
	"REL_004": {"fits": ["守卫"], "traits": {"守卫": 4}, "why": "不到 4 名守卫"},
	"REL_007": {"fits": ["恶魔"], "traits": {"恶魔": 1}, "why": "没有恶魔"},
	"REL_008": {"fits": ["兽人"], "traits": {"兽人": 1}, "why": "没有兽人"},
	"REL_009": {"fits": ["兽人", "亡灵"], "traits": {"兽人": 2, "亡灵": 2}, "why": "不到 2 名兽人和 2 名亡灵"},
	"REL_010": {"fits": ["刺客"], "traits": {"刺客": 2}, "equips": [HuntRules.HUNT_BOOTS_ID],
		"skills": [HuntRules.SKILL_POUNCE, HuntRules.SKILL_NIGHTMARE], "why": "不到 2 名刺客"},
	"REL_011": {"fits": ["法师"], "traits": {"法师": 1}, "why": "没有法师"},
	"REL_012": {"fits": ["游侠"], "traits": {"游侠": 2}, "equips": [ArrowRules.CROWN_ID], "why": "不到 2 名游侠"},
	"REL_013": {"fits": ["矮人"], "traits": {"矮人": 4}, "equips": [RuneRules.CROWN_ID], "why": "不到 4 名矮人"},
}
## 没有图标前，格子里写的 1 个字。
const ICON_CHARS := {
	"REL_001": "骨", "REL_002": "灯", "REL_003": "册", "REL_004": "徽", "REL_005": "血",
	"REL_006": "杯", "REL_007": "月", "REL_008": "图", "REL_009": "坑", "REL_010": "盘",
	"REL_011": "漏", "REL_012": "箭", "REL_013": "砧",
}


static func row(id: String) -> Dictionary:
	return RuleData.index("relics").get(id, {})


## 做好了的遗物（表里还有空行，不能抽到）。
static func ready_ids() -> Array[String]:
	var out: Array[String] = []
	for relic: Dictionary in RuleData.table("relics"):
		if str(relic.get("name_zh", "")).strip_edges() != "":
			out.append(str(relic.get("id", "")))
	return out


static func icon_char(id: String) -> String:
	return str(ICON_CHARS.get(id, str(row(id).get("name_zh", "？")).left(1)))


## 相关羁绊；空 = 谁都能用。
static func fits(id: String) -> Array:
	return (NEEDS.get(id, {}) as Dictionary).get("fits", [])


## 空串 = 用得上，否则返回原因。units 是场上角色，equips 是已有的全部装备。
static func unusable_reason(id: String, units: Array, equips: Array) -> String:
	if not NEEDS.has(id):
		return ""
	var need: Dictionary = NEEDS[id]
	var traits: Dictionary = need.get("traits", {})
	if not traits.is_empty():
		var counts := SynergyCalculator.count_traits(units, RuleData.table("characters"))
		var enough := true
		for k: String in traits:
			if RunClauses.trait_count(counts, k) < int(traits[k]):
				enough = false
		if enough:
			return ""
	for e: String in need.get("equips", []):
		if equips.has(e):
			return ""
	var skills: Array = need.get("skills", [])
	if not skills.is_empty():
		var chars := RuleData.index("characters")
		for u: Variant in units:
			var char_row: Dictionary = chars.get(str(u.get("id")), {})
			if skills.has(str(char_row.get("skill_id", ""))):
				return ""
	return str(need["why"])


## 3 选 1：不出已有的；第 1 张优先挑有要求且满足的，其次谁都能用的。
static func pick_three(units: Array, equips: Array, owned: Array, rng: RandomNumberGenerator) -> Array[String]:
	var pool: Array[String] = []
	var matched: Array[String] = []
	var anyone: Array[String] = []
	for id: String in ready_ids():
		if owned.has(id):
			continue
		pool.append(id)
		if not NEEDS.has(id):
			anyone.append(id)
		elif unusable_reason(id, units, equips) == "":
			matched.append(id)
	return draw_three(pool, matched if not matched.is_empty() else anyone, rng)


## 第 1 张从 first 里抽（空就从整池抽），其余从剩下的里抽，不重复。
static func draw_three(pool: Array[String], first: Array[String], rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	var left := pool.duplicate()
	if not first.is_empty():
		var id := first[rng.randi_range(0, first.size() - 1)]
		out.append(id)
		left.erase(id)
	while out.size() < 3 and not left.is_empty():
		out.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return out
