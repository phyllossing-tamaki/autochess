# -*- coding: utf-8 -*-
## 羁绊计算：只统计棋盘上的「不同角色 ID」，备战席不参与；2★/3★ 不改变 ID。
## 纯逻辑，不碰 UI/战斗；特殊：种族转/职业转（装备 grant_trait）、遗物联军名册在这里识别。
class_name SynergyCalculator
extends RefCounted

const TRANSFORM_UNDEAD_ID := "EQP_042"
const UNDEAD_RACE := "亡灵"
const HUMAN_RACE := "人族"
const RELIC_HUMAN_BOOK := "REL_003"

## 棋盘单位 -> {unique_ids, race: {trait: {count, ids}}, class: {...}}
## character_rows 由调用方传入（通常 DataLoader.table("characters")），保证纯逻辑可测。
## relics 可选：含 REL_003（联军名册）时人族人数 +1，不提供特长（不写进 ids）。
static func count_traits(board_units: Array, character_rows: Array, relics: Array = []) -> Dictionary:
	var rows: Array = character_rows
	var by_id := {}
	for row: Dictionary in rows:
		var rid := str(row.get("id", ""))
		if rid != "":
			by_id[rid] = row

	var seen := {}
	var order: Array[String] = []
	var grants := {}
	for unit: Variant in board_units:
		var id := _unit_id(unit)
		if id == "":
			continue
		if not seen.has(id):
			seen[id] = true
			order.append(id)
		for token: String in _unit_grant_traits(unit):
			if not grants.has(id):
				grants[id] = {}
			(grants[id] as Dictionary)[token] = true
	var traits := {"race": {}, "class": {}}
	for id: String in order:
		var row: Dictionary = by_id.get(id, {})
		for key: String in ["race", "class"]:
			var name := str(row.get(key, "")).strip_edges()
			if name == "":
				continue
			_add_trait(traits[key], name, id)
		if grants.has(id):
			for token: String in (grants[id] as Dictionary).keys():
				var parts := token.split(":", true, 1)
				if parts.size() != 2:
					continue
				var cat := parts[0].strip_edges()
				var tname := parts[1].strip_edges()
				if (cat != "race" and cat != "class") or tname == "":
					continue
				var natural := str(row.get(cat, "")).strip_edges()
				if natural != tname:
					_add_trait(traits[cat], tname, id)
	if relics.has(RELIC_HUMAN_BOOK):
		if not (traits["race"] as Dictionary).has(HUMAN_RACE):
			traits["race"][HUMAN_RACE] = {"count": 1, "ids": []}
		else:
			traits["race"][HUMAN_RACE]["count"] = int(traits["race"][HUMAN_RACE]["count"]) + 1
	return {"unique_ids": order, "race": traits["race"], "class": traits["class"]}


static func _add_trait(bucket_in: Dictionary, trait_name: String, id: String) -> void:
	if not bucket_in.has(trait_name):
		bucket_in[trait_name] = {"count": 0, "ids": []}
	var bucket: Dictionary = bucket_in[trait_name]
	if not (bucket["ids"] as Array).has(id):
		bucket["count"] = int(bucket["count"]) + 1
		(bucket["ids"] as Array).append(id)


static func _unit_equips(unit: Variant) -> Array:
	var out: Array = []
	if unit == null:
		return out
	if unit is BattleUnit:
		return (unit as BattleUnit).equips
	if unit is Dictionary:
		var raw: Variant = (unit as Dictionary).get("equips", [])
		if raw is Array:
			return raw as Array
	return out


static func _unit_grant_traits(unit: Variant) -> Array:
	var out: Array = []
	for raw_eq: Variant in _unit_equips(unit):
		var eqp_id := str(raw_eq).strip_edges()
		if eqp_id == "":
			continue
		var token := _equip_grant_trait(eqp_id)
		if token != "" and not out.has(token):
			out.append(token)
		# 兼容旧常量（数据未挂 grant_trait 时）
		if eqp_id == TRANSFORM_UNDEAD_ID and not out.has("race:" + UNDEAD_RACE):
			out.append("race:" + UNDEAD_RACE)
	return out


static func _equip_grant_trait(eqp_id: String) -> String:
	var row: Variant = RuleData.index("equipment").get(eqp_id, {})
	if row is Dictionary:
		return str((row as Dictionary).get("grant_trait", "")).strip_edges()
	return ""


static func _unit_has_equip(unit: Variant, eqp_id: String) -> bool:
	return _unit_equips(unit).has(eqp_id)


static func unit_has_trait(unit: Variant, category_key: String, trait_name: String, character_rows: Array) -> bool:
	if unit == null:
		return false
	var id := _unit_id(unit)
	var row: Dictionary = {}
	for r: Dictionary in character_rows:
		if str(r.get("id", "")) == id:
			row = r
			break
	if str(row.get(category_key, "")).strip_edges() == trait_name:
		return true
	var want := category_key + ":" + trait_name
	return _unit_grant_traits(unit).has(want)


static func trait_bucket(board_units: Array, character_rows: Array, category_key: String, trait_name: String, relics: Array = []) -> Dictionary:
	var counts := count_traits(board_units, character_rows, relics)
	var bucket: Dictionary = counts.get(category_key, {})
	return bucket.get(trait_name, {"count": 0, "ids": []})


## 命中档位的羁绊：[{id, name_zh, category, count, tier, effect_id, effect_text}]
## synergy_rows / character_rows 由调用方传入，保证纯逻辑可测。
static func active(board_units: Array, synergy_rows: Array, character_rows: Array, relics: Array = []) -> Array:
	var counts := count_traits(board_units, character_rows, relics)
	var rows: Array = synergy_rows
	var out: Array = []
	for row: Dictionary in rows:
		var name := str(row.get("name_zh", "")).strip_edges()
		if name == "":
			continue
		var cat_raw := str(row.get("category", "")).strip_edges()
		var cat_enum := DataEnums.category(cat_raw)
		var key := ""
		if cat_enum == DataEnums.Category.RACE:
			key = "race"
		elif cat_enum == DataEnums.Category.CLASS:
			key = "class"
		else:
			continue
		var bucket: Dictionary = counts[key]
		var count := int((bucket.get(name, {}) as Dictionary).get("count", 0))
		var tier := 0
		var effect_id := ""
		var effect_text := ""
		# 档位数按数据驱动：支持 1~5 档（tier1_count ~ tier5_count），缺省/空串视为无该档。
		for i in range(1, 6):
			var need := int(row.get("tier%d_count" % i, 0))
			var eid := str(row.get("tier%d_effect_id" % i, "")).strip_edges()
			if need > 0 and count >= need:
				tier = i
				effect_id = eid
				effect_text = str(row.get("tier%d_effect" % i, ""))
		if tier <= 0:
			continue
		out.append({
			"id": str(row.get("id", "")),
			"name_zh": name,
			"category": cat_raw,
			"count": count,
			"tier": tier,
			"effect_id": effect_id,
			"effect_text": effect_text,
		})
	return out


static func _unit_id(unit: Variant) -> String:
	if unit == null:
		return ""
	if unit is Dictionary:
		return str((unit as Dictionary).get("id", ""))
	return str(unit.get("id"))
