# -*- coding: utf-8 -*-
## 羁绊计算：只统计棋盘上的「不同角色 ID」，备战席不参与；2★/3★ 不改变 ID。
## 纯逻辑，不碰 UI/战斗；效果执行交给后续 EffectResolver。
class_name SynergyCalculator
extends RefCounted

## 棋盘单位 -> {unique_ids, race: {trait: {count, ids}}, class: {...}}
## character_rows 由调用方传入（通常 DataLoader.table("characters")），保证纯逻辑可测。
static func count_traits(board_units: Array, character_rows: Array) -> Dictionary:
	var rows: Array = character_rows
	var by_id := {}
	for row: Dictionary in rows:
		var rid := str(row.get("id", ""))
		if rid != "":
			by_id[rid] = row

	var seen := {}
	var traits := {"race": {}, "class": {}}
	for unit: Variant in board_units:
		var id := _unit_id(unit)
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		var row: Dictionary = by_id.get(id, {})
		for key: String in ["race", "class"]:
			var name := str(row.get(key, "")).strip_edges()
			if name == "":
				continue
			var bucket: Dictionary = traits[key]
			if not bucket.has(name):
				bucket[name] = {"count": 0, "ids": []}
			bucket[name]["count"] += 1
			bucket[name]["ids"].append(id)
	return {"unique_ids": seen.keys(), "race": traits["race"], "class": traits["class"]}


## 命中档位的羁绊：[{id, name_zh, category, count, tier, effect_id, effect_text}]
## synergy_rows / character_rows 由调用方传入，保证纯逻辑可测。
static func active(board_units: Array, synergy_rows: Array, character_rows: Array) -> Array:
	var counts := count_traits(board_units, character_rows)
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
		return str(unit.get("id", ""))
	return str(unit.get("id"))
