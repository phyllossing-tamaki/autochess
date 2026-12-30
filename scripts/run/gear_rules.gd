# -*- coding: utf-8 -*-
## 装备获取规则（纯静态，不存状态）：档位、配对、流派排序、三选一抽取。
class_name GearRules
extends RefCounted

const PROTO_ID := "EQP_077"
const SCHOOLS: Array[String] = ["战帮", "亡灵", "守誓", "血契", "狩猎", "奥术", "箭雨", "符文"]

## 羁绊名 -> 流派；未列出的没有流派。
const SYNERGY_SCHOOL := {
	"兽人": "战帮",
	"亡灵": "亡灵",
	"人族": "守誓",
	"守卫": "守誓",
	"恶魔": "血契",
	"术士": "血契",
	"野兽": "狩猎",
	"刺客": "狩猎",
	"法师": "奥术",
	"精灵": "箭雨",
	"游侠": "箭雨",
	"矮人": "符文",
	"战士": "符文",
	"重甲": "符文",
}


static func _row(id: String) -> Dictionary:
	var row: Variant = RuleData.index("equipment").get(id, {})
	return row if row is Dictionary else {}


static func school_of(id: String) -> String:
	return str(_row(id).get("school", "")).strip_edges()


## 流派内部名 -> 玩家看得懂的羁绊名（从 SYNERGY_SCHOOL 反查，按表顺序用 / 连接）。
static func school_label(school: String) -> String:
	if school == "":
		return ""
	var parts: Array[String] = []
	for raw_syn: Variant in SYNERGY_SCHOOL.keys():
		var syn := str(raw_syn)
		if str(SYNERGY_SCHOOL[raw_syn]) == school:
			parts.append(syn)
	return "/".join(parts) if not parts.is_empty() else school


## basic / proto / quality / legend / transform / mythic / ""
static func tier_of(id: String) -> String:
	var row := _row(id)
	if row.is_empty():
		return ""
	if id == PROTO_ID:
		return "proto"
	if str(row.get("grant_trait", "")).strip_edges() != "":
		return "transform"
	match str(row.get("rarity", "")).strip_edges():
		"基础":
			return "basic"
		"优质":
			return "quality"
		"传说":
			return "legend"
		"神话":
			return "mythic"
	return ""


static func basics() -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in RuleData.table("equipment"):
		if not (raw is Dictionary):
			continue
		var id := str((raw as Dictionary).get("id", "")).strip_edges()
		if id != "" and tier_of(id) == "basic":
			out.append(id)
	return out


static func qualities_of_base(base_id: String) -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in RuleData.table("equipment"):
		if not (raw is Dictionary):
			continue
		var row: Dictionary = raw
		var id := str(row.get("id", "")).strip_edges()
		if id == "" or tier_of(id) != "quality":
			continue
		if str(row.get("forge_from", "")).strip_edges() == base_id:
			out.append(id)
	return out


static func legends_of_school(school: String) -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in RuleData.table("equipment"):
		if not (raw is Dictionary):
			continue
		var row: Dictionary = raw
		var id := str(row.get("id", "")).strip_edges()
		if id == "" or tier_of(id) != "legend":
			continue
		if str(row.get("school", "")).strip_edges() == school:
			out.append(id)
	return out


static func transforms_of_base(base_id: String) -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in RuleData.table("equipment"):
		if not (raw is Dictionary):
			continue
		var row: Dictionary = raw
		var id := str(row.get("id", "")).strip_edges()
		if id == "" or tier_of(id) != "transform":
			continue
		if str(row.get("fuse_base", "")).strip_edges() == base_id:
			out.append(id)
	return out


static func crowns() -> Array[String]:
	return all_of("mythic")


static func all_of(tier: String) -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in RuleData.table("equipment"):
		if not (raw is Dictionary):
			continue
		var id := str((raw as Dictionary).get("id", "")).strip_edges()
		if id != "" and tier_of(id) == tier:
			out.append(id)
	return out


static func pair_kind(a: String, b: String) -> String:
	var ta := tier_of(a)
	var tb := tier_of(b)
	if ta == "" or tb == "":
		return ""
	if ta == "basic" and tb == "basic":
		return "quality"
	if ta == "quality" and tb == "quality":
		return "legend"
	if (ta == "proto" and tb == "basic") or (ta == "basic" and tb == "proto"):
		return "transform"
	return ""


static func pair_reason(a: String, b: String) -> String:
	var ta := tier_of(a)
	var tb := tier_of(b)
	if ta == "transform" or tb == "transform":
		return "转职不能当材料"
	if ta == "mythic" or tb == "mythic":
		return "王冠已经是最高档"
	if ta == "legend" or tb == "legend":
		return "传说要配深渊核心做王冠"
	if ta == "proto" or tb == "proto":
		return "转职原型要配 1 件基础装备"
	return "要放 2 件同档的装备"


static func pair_pool(a: String, b: String) -> Array[String]:
	var out: Array[String] = []
	var kind := pair_kind(a, b)
	if kind == "quality":
		var ids := {}
		for id: String in qualities_of_base(a):
			ids[id] = true
		for id: String in qualities_of_base(b):
			ids[id] = true
		for id: String in all_of("quality"):
			if ids.has(id):
				out.append(id)
	elif kind == "legend":
		var ids := {}
		for id: String in legends_of_school(school_of(a)):
			ids[id] = true
		for id: String in legends_of_school(school_of(b)):
			ids[id] = true
		for id: String in all_of("legend"):
			if ids.has(id):
				out.append(id)
	elif kind == "transform":
		var basic_id := b if tier_of(a) == "proto" else a
		out = transforms_of_base(basic_id)
	return out


## 激活羁绊按流派人数之和排序；没有时按已有优质件数排序；都没有返回空。
static func school_order(active_synergies: Array, owned_ids: Array) -> Array[String]:
	var scores := {}
	var mapped_active := false
	for raw: Variant in active_synergies:
		var syn := ""
		var count := 1
		if raw is Dictionary:
			var d: Dictionary = raw
			syn = str(d.get("name_zh", d.get("name", ""))).strip_edges()
			count = int(d.get("count", 1))
		else:
			syn = str(raw).strip_edges()
		if syn == "":
			continue
		var school := str(SYNERGY_SCHOOL.get(syn, ""))
		if school == "":
			continue
		mapped_active = true
		scores[school] = int(scores.get(school, 0)) + maxi(0, count)
	var has_score := false
	for v: Variant in scores.values():
		if int(v) > 0:
			has_score = true
			break
	if not mapped_active or not has_score:
		scores.clear()
		for raw_id: Variant in owned_ids:
			var id := str(raw_id).strip_edges()
			if tier_of(id) != "quality":
				continue
			var school := school_of(id)
			if school == "":
				continue
			scores[school] = int(scores.get(school, 0)) + 1
	var out: Array[String] = []
	for school: String in SCHOOLS:
		if int(scores.get(school, 0)) > 0:
			out.append(school)
	out.sort_custom(func(x: String, y: String) -> bool:
		var sx := int(scores.get(x, 0))
		var sy := int(scores.get(y, 0))
		if sx != sy:
			return sx > sy
		return SCHOOLS.find(x) < SCHOOLS.find(y)
	)
	return out


## 把最对得上流派顺序的那一件挪到第 1 张，其余顺序不变。
static func _match_first(ids: Array[String], order: Array) -> Array[String]:
	var out := ids.duplicate()
	for raw_school: Variant in order:
		for id: String in ids:
			if school_of(id) == str(raw_school):
				out.erase(id)
				out.push_front(id)
				return out
	return out


## 池子 <=3 时全部返回且不消耗随机数，只把对得上的挪到第 1 张；否则第 1 张按流派顺序对得上，再补材料代表，再补齐 3 张。
## 这件装备能参与合成的上一档装备（按表里/品类顺序，无则空）。
static func builds_into(id: String) -> Array[String]:
	var out: Array[String] = []
	match tier_of(id):
		"basic":
			out.append_array(qualities_of_base(id))
			out.append_array(transforms_of_base(id))
		"proto":
			out = all_of("transform")
		"quality":
			out = legends_of_school(school_of(id))
		"legend":
			out = crowns()
	return out


## 只看材料（背包 + 核心）是否够做这件装备，不看金币。
static func can_make_now(id: String, inventory: Array, cores: int) -> bool:
	var tier := tier_of(id)
	if tier == "quality":
		var base := str(_row(id).get("forge_from", "")).strip_edges()
		if base == "":
			return false
		var total_basic := 0
		var has_base := false
		for raw: Variant in inventory:
			var eid := str(raw)
			if tier_of(eid) == "basic":
				total_basic += 1
				if eid == base:
					has_base = true
		return total_basic >= 2 and has_base
	if tier == "legend":
		var school := school_of(id)
		var total_quality := 0
		var has_school := false
		for raw: Variant in inventory:
			var eid := str(raw)
			if tier_of(eid) == "quality":
				total_quality += 1
				if school_of(eid) == school:
					has_school = true
		return total_quality >= 2 and has_school
	if tier == "transform":
		var base := str(_row(id).get("fuse_base", "")).strip_edges()
		if base == "":
			return false
		var has_proto := false
		var has_base := false
		for raw: Variant in inventory:
			var eid := str(raw)
			if eid == PROTO_ID:
				has_proto = true
			if eid == base:
				has_base = true
		return has_proto and has_base
	if tier == "mythic":
		if cores < 1:
			return false
		for raw: Variant in inventory:
			if tier_of(str(raw)) == "legend":
				return true
		return false
	return false


static func pick_three(pool: Array, material_pools: Array, order: Array, rng: RandomNumberGenerator) -> Array[String]:
	var uniq: Array[String] = []
	for raw: Variant in pool:
		var id := str(raw)
		if id != "" and not uniq.has(id):
			uniq.append(id)
	if uniq.size() <= 3:
		return _match_first(uniq, order)
	var picked: Array[String] = []
	for raw_school: Variant in order:
		var school := str(raw_school).strip_edges()
		if school == "":
			continue
		var candidates: Array[String] = []
		for id: String in uniq:
			if school_of(id) == school:
				candidates.append(id)
		if not candidates.is_empty():
			picked.append(candidates[rng.randi_range(0, candidates.size() - 1)])
			break
	if picked.is_empty():
		picked.append(uniq[rng.randi_range(0, uniq.size() - 1)])
	for raw_mp: Variant in material_pools:
		if picked.size() >= 3:
			break
		if not (raw_mp is Array):
			continue
		var mp: Array = raw_mp
		var represented := false
		for raw_id: Variant in mp:
			if picked.has(str(raw_id)):
				represented = true
				break
		if represented:
			continue
		var available: Array[String] = []
		for raw_id: Variant in mp:
			var id := str(raw_id)
			if uniq.has(id) and not picked.has(id) and not available.has(id):
				available.append(id)
		if not available.is_empty():
			picked.append(available[rng.randi_range(0, available.size() - 1)])
	while picked.size() < 3:
		var remaining: Array[String] = []
		for id: String in uniq:
			if not picked.has(id):
				remaining.append(id)
		if remaining.is_empty():
			break
		picked.append(remaining[rng.randi_range(0, remaining.size() - 1)])
	return picked
