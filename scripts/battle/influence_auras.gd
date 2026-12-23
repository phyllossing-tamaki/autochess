# -*- coding: utf-8 -*-
## 角色格位光环（布阵锁定型）：
## - 准备阶段用 preview / preview_at 预览（UI 高亮 + 说明）；
## - 开战时 apply_board 按棋盘站位结算一次（overlay modifiers，走 EffectResolver）；
## - 战斗中单位移动不改变已生效目标；来源死亡(on_unit_died)时 remove_source 移除其光环；
## - 不递归；同一 effect_id 对同一目标只生效一次（同角色多份不叠，不同 effect_id 可叠）；
## - 1★/2★/3★ 不改变形状（形状只由 effects.params 决定）；默认仅我方 ally_shape，预留 enemy_shape。
class_name InfluenceAuras
extends RefCounted

const DEFAULT_BOUNDS := Rect2i(0, 0, 8, 4)

var _resolver: EffectResolver
## 已生效来源：来源 BattleUnit -> source 字符串（"aura:CH_xxx@x,y"）
var _sources: Dictionary = {}
## 本次生效明细：[{unit, source, effect_id, targets}]
var _entries: Array = []


func _init(resolver: EffectResolver) -> void:
	_resolver = resolver


# ---------------------------------------------------------------------------
# 纯静态查询（预览 / 测试）
# ---------------------------------------------------------------------------

## 把 characters 行数组转 id -> row 字典。
static func character_rows_index(character_rows: Array) -> Dictionary:
	var idx := {}
	for row: Dictionary in character_rows:
		var id := str(row.get("id", ""))
		if id != "":
			idx[id] = row
	return idx


## 取角色行上的 aura_effect_id；characters 可传 Array 或 id->row 字典。
static func aura_effect_of(character_rows: Variant, char_id: String) -> String:
	if char_id == "":
		return ""
	var row: Dictionary = {}
	if character_rows is Dictionary:
		row = (character_rows as Dictionary).get(char_id, {})
	elif character_rows is Array:
		for r: Dictionary in character_rows:
			if str(r.get("id", "")) == char_id:
				row = r
				break
	return str(row.get("aura_effect_id", "")).strip_edges()


## 预览某单位当前站位的光环：{owner, owner_id, aura_effect_id, cells, targets, entries, text}
## owner 可以是正式单位，也可以是 preview_at 构造的临时单位。
static func preview(
	owner: BattleUnit,
	units: Array,
	effects_rows: Array,
	character_rows: Variant,
	bounds: Rect2i = DEFAULT_BOUNDS
) -> Dictionary:
	if owner == null:
		return {}
	var aura_id := aura_effect_of(character_rows, owner.id)
	if aura_id == "":
		return {}
	var effects := {}
	for row: Dictionary in effects_rows:
		var eid := str(row.get("id", ""))
		if eid != "":
			effects[eid] = row
	var cells: Array[Vector2i] = []
	var seen_cells := {}
	var targets: Array[BattleUnit] = []
	var entries: Array = []
	var descs := PackedStringArray()
	for token: String in aura_id.split("|"):
		var id := token.strip_edges()
		if id == "":
			continue
		var row: Dictionary = effects.get(id, {})
		if row.is_empty():
			continue
		var target_name := str(row.get("target", ""))
		if target_name != "ally_shape" and target_name != "enemy_shape":
			continue
		var shape_cells := EffectResolver.influence_cells(row, owner, bounds)
		for c: Vector2i in shape_cells:
			if not seen_cells.has(c):
				seen_cells[c] = true
				cells.append(c)
		var ctx := {"units": units, "owner": owner, "bounds": bounds}
		var hit_targets := EffectResolver.resolve_targets(row, ctx)
		for t: BattleUnit in hit_targets:
			if not targets.has(t):
				targets.append(t)
		var params := InfluenceShapes.parse_params(row)
		var shape_name := str(params.get("shape", ""))
		var desc := str(row.get("desc_zh", "")).strip_edges()
		if desc == "":
			desc = str(row.get("name_zh", id)).strip_edges()
		descs.append(desc)
		entries.append({
			"effect_id": id,
			"row": row,
			"shape": shape_name,
			"shape_label": InfluenceShapes.display_name(shape_name),
			"include_self": bool(params.get("include_self", false)),
			"target": target_name,
			"cells": shape_cells,
			"targets": hit_targets,
			"desc": desc,
		})
	if entries.is_empty():
		return {}
	return {
		"owner": owner,
		"owner_id": owner.id,
		"aura_effect_id": aura_id,
		"cells": cells,
		"targets": targets,
		"entries": entries,
		"text": " / ".join(descs),
	}


## 落点预览（拖动商店/备战席/棋盘单位时）：在 cell 放一个 char_id 的临时我方单位。
static func preview_at(
	cell: Vector2i,
	char_id: String,
	units: Array,
	effects_rows: Array,
	character_rows: Variant,
	bounds: Rect2i = DEFAULT_BOUNDS,
	exclude_unit: BattleUnit = null
) -> Dictionary:
	if aura_effect_of(character_rows, char_id) == "":
		return {}
	var fake := BattleUnit.new(char_id, 0)
	fake.x = cell.x
	fake.y = cell.y
	fake.max_hp = 1
	fake.hp = 1
	var candidates: Array = []
	for u: Variant in units:
		if u == null or u == exclude_unit:
			continue
		candidates.append(u)
	candidates.append(fake)
	return preview(fake, candidates, effects_rows, character_rows, bounds)


# ---------------------------------------------------------------------------
# 运行时（开战结算 / 来源死亡移除）
# ---------------------------------------------------------------------------

## 开战按当前棋盘结算全部角色光环。返回 {sources, entries}。
## 注意：调用方须保证 _resolver 已加载 effects 表且此前光环已清空/重建。
func apply_board(
	units: Array,
	character_rows: Variant,
	bounds: Rect2i = DEFAULT_BOUNDS
) -> Dictionary:
	remove_all()
	if _resolver == null:
		return {"sources": 0, "entries": []}
	var chars: Variant = character_rows
	if character_rows is Array:
		chars = character_rows_index(character_rows as Array)
	var applied := {}
	for unit: BattleUnit in units:
		if unit == null or not unit.is_alive():
			continue
		var aura_id := aura_effect_of(chars, unit.id)
		if aura_id == "":
			continue
		var source := "aura:%s@%d,%d" % [unit.id, unit.x, unit.y]
		var applied_any := false
		for token: String in aura_id.split("|"):
			var id := token.strip_edges()
			if id == "":
				continue
			var row := _resolver.effect_row(id)
			if row.is_empty():
				continue
			var target_name := str(row.get("target", ""))
			if target_name != "ally_shape" and target_name != "enemy_shape":
				continue
			var targets := EffectResolver.resolve_targets(row, {
				"units": units, "owner": unit, "bounds": bounds,
			})
			var filtered: Array = []
			for t: BattleUnit in targets:
				var key := "%s|%d" % [id, t.get_instance_id()]
				if applied.has(key):
					continue
				applied[key] = true
				filtered.append(t)
			if filtered.is_empty():
				continue
			_resolver.apply_row(row, source, filtered)
			applied_any = true
			_entries.append({
				"unit": unit, "source": source, "effect_id": id, "targets": filtered,
			})
		if applied_any:
			_sources[unit] = source
	return {"sources": _sources.size(), "entries": _entries.duplicate()}


## 来源单位死亡：移除它的全部光环 modifier（战斗内不重算其他来源）。
func on_unit_died(unit: BattleUnit) -> bool:
	if unit == null or not _sources.has(unit):
		return false
	var source := str(_sources[unit])
	_sources.erase(unit)
	if _resolver != null:
		_resolver.remove_source(source)
	return true


func has_aura(unit: BattleUnit) -> bool:
	return unit != null and _sources.has(unit)


func source_of(unit: BattleUnit) -> String:
	return str(_sources.get(unit, ""))


func active_sources() -> Array:
	return _sources.values()


func applied_entries() -> Array:
	return _entries.duplicate()


## 移除全部光环（战斗结束 / 重置）。
func remove_all() -> void:
	if _resolver != null:
		for unit: BattleUnit in _sources.keys():
			_resolver.remove_source(str(_sources[unit]))
	_sources.clear()
	_entries.clear()
