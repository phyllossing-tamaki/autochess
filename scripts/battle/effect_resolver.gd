# -*- coding: utf-8 -*-
## 效果运行时：把 effects 表的 stat/op/value + duration 应用到 BattleUnit。
## 只做战斗内数值/伤害/治疗/DOT；召唤/抽牌/商店/元游戏触发留给后续 handler。
## 纯逻辑：effect_rows 由调用方传入（通常 DataLoader.table("effects")），方便单测。
class_name EffectResolver
extends RefCounted

var _effects: Dictionary = {}
## 原始属性快照：BattleUnit -> {max_hp, atk, defense, amp_mult, atk_speed}
var _base: Dictionary = {}
## 持续 modifier：{unit, source, effect_id, stat, op, value, stacks, max_stack,
##                  remaining, duration_unit, stack_mode}
var _mods: Array = []
## DOT：{unit, source, effect_id, amount, remaining, duration_unit}
var _dots: Array = []
## 触发型效果：{effect_id, source, owner, ctx, trigger, charges}
var _attached: Array = []


func _init(effect_rows: Array = []) -> void:
	set_effects(effect_rows)


func set_effects(rows: Array) -> void:
	_effects.clear()
	for row: Dictionary in rows:
		var id := str(row.get("id", ""))
		if id != "":
			_effects[id] = row


## 应用一个或多个 effect_id（A|B）。ctx: {units, owner, target, side}
## 返回每个 effect 的执行结果，便于 UI/测试排查。
func apply(effect_id: String, source: String, ctx: Dictionary) -> Array:
	var results: Array = []
	for token: String in effect_id.split("|"):
		var id := token.strip_edges()
		if id == "":
			continue
		var row: Dictionary = _effects.get(id, {})
		if row.is_empty():
			results.append({"ok": false, "reason": "missing effect", "effect_id": id})
			continue
		var targets := EffectResolver.resolve_targets(row, ctx)
		if targets.is_empty():
			results.append({"ok": false, "reason": "no target", "effect_id": id})
			continue
		var owner: Variant = ctx.get("owner", null)
		var owner_unit: BattleUnit = null
		if owner is BattleUnit:
			owner_unit = owner as BattleUnit
		for target: BattleUnit in targets:
			results.append(_apply_row(row, source, target, owner_unit))
	return results


## 取 effects 行（不存在返回空字典）。
func effect_row(effect_id: String) -> Dictionary:
	return _effects.get(effect_id.strip_edges(), {})


## 把已解析好的 effects 行应用到指定目标（格位光环去重后批量应用用）。
func apply_row(row: Dictionary, source: String, targets: Array, owner: BattleUnit = null) -> Array:
	var results: Array = []
	var id := str(row.get("id", ""))
	if row.is_empty():
		for _t: Variant in targets:
			results.append({"ok": false, "reason": "missing effect", "effect_id": id})
		return results
	for target: BattleUnit in targets:
		if target == null:
			continue
		results.append(_apply_row(row, source, target, owner))
	return results


## 挂一个触发型效果（on_attack / on_cast / on_hurt / on_damage_dealt …）。
## charges = -1 表示无限次；否则每触发一次减 1，归零移除。
func attach(effect_id: String, source: String, owner: BattleUnit, ctx: Dictionary, charges: int = -1) -> void:
	for token: String in effect_id.split("|"):
		var id := token.strip_edges()
		if id == "":
			continue
		var row: Dictionary = _effects.get(id, {})
		if row.is_empty():
			continue
		_attached.append({
			"effect_id": id,
			"source": source,
			"owner": owner,
			"ctx": ctx.duplicate(true),
			"trigger": str(row.get("trigger", "passive")),
			"charges": charges,
		})


## 触发事件：on_attack / on_cast / on_hurt / on_damage_dealt / battle_start …
## event ctx 里的 units/target 会覆盖 attach 时的同名字段；owner 始终用 attach 的 owner。
func fire(event: String, ctx: Dictionary) -> Array:
	var results: Array = []
	for i in range(_attached.size() - 1, -1, -1):
		var a: Dictionary = _attached[i]
		if str(a["trigger"]) != event:
			continue
		if int(a["charges"]) == 0:
			_attached.remove_at(i)
			continue
		var merged: Dictionary = (a["ctx"] as Dictionary).duplicate(true)
		for key: String in ["units", "target", "side"]:
			if ctx.has(key):
				merged[key] = ctx[key]
		merged["owner"] = a["owner"]
		results.append_array(apply(str(a["effect_id"]), str(a["source"]), merged))
		if int(a["charges"]) > 0:
			a["charges"] = int(a["charges"]) - 1
			if int(a["charges"]) <= 0:
				_attached.remove_at(i)
	return results


## 形状目标（ally_shape / enemy_shape）相对来源格影响的格子。
## 形状参数在 effects.params（如 {"shape":"adj4","include_self":false}）；
## 朝向按来源 side：side=0 朝 +x（玩家），side=1 朝 -x（敌方镜像）。
## 角色仍占 1 格；Boss 等 footprint 只影响“被覆盖目标”的判定，不影响来源锚点。
static func influence_cells(
	row: Dictionary,
	owner: BattleUnit,
	bounds: Rect2i = Rect2i(0, 0, 8, 4)
) -> Array[Vector2i]:
	if owner == null:
		return []
	var target_name := str(row.get("target", ""))
	if target_name != "ally_shape" and target_name != "enemy_shape":
		return []
	var params := InfluenceShapes.parse_params(row)
	var shape_name := str(params.get("shape", ""))
	if shape_name == "":
		return []
	return InfluenceShapes.cells(
		shape_name, Vector2i(owner.x, owner.y), bounds, owner.side,
		bool(params.get("include_self", false))
	)


## 按 target 字段解析作用对象；单目标优先用 ctx.target。
## ctx: {units, owner, target, side, bounds}；形状目标需要 owner。
static func resolve_targets(row: Dictionary, ctx: Dictionary) -> Array:
	var units: Array = ctx.get("units", [])
	var owner: BattleUnit = ctx.get("owner", null)
	var target: BattleUnit = ctx.get("target", null)
	var side := int(ctx.get("side", owner.side if owner != null else 0))
	var target_name := str(row.get("target", "self"))
	if target_name == "ally_shape" or target_name == "enemy_shape":
		if owner == null:
			return []
		var bounds := InfluenceShapes.DEFAULT_BOUNDS
		if ctx.has("bounds") and typeof(ctx["bounds"]) == TYPE_RECT2I:
			bounds = ctx["bounds"]
		var cells := influence_cells(row, owner, bounds)
		if cells.is_empty():
			return []
		var want_side: int = owner.side if target_name == "ally_shape" else 1 - owner.side
		var hit := _shape_units(units, want_side, cells)
		return hit if target_name == "ally_shape" else _hittable(hit)
	match target_name:
		"self":
			if owner != null:
				return [owner]
			return [target] if target != null else []
		"ally_single":
			if target != null and target.side == side:
				return [target]
			return _pick(units, side, "hp")
		"ally_all":
			return _side_units(units, side)
		"enemy_single":
			if target != null and target.side != side:
				return [target]
			return _pick(_hittable(units), 1 - side, "hp")
		"enemy_all":
			return _hittable(_side_units(units, 1 - side))
		"lowest_hp_ally":
			return _pick(units, side, "hp")
		"highest_atk_enemy":
			return _pick(_hittable(units), 1 - side, "atk")
		"all":
			return units.duplicate()
	return []


## 去掉跳在空中、打不到的。
static func _hittable(units: Array) -> Array:
	return units.filter(func(u: BattleUnit) -> bool: return u != null and u.can_be_hit())


static func _side_units(units: Array, side: int) -> Array:
	var out: Array = []
	for u: BattleUnit in units:
		if u != null and u.side == side and u.is_alive():
			out.append(u)
	return out


## 形状格命中：目标单位任一占位格落在影响格内即命中（footprint 2×2 支持，单位去重）。
static func _shape_units(units: Array, side: int, cells: Array) -> Array:
	var out: Array = []
	for u: BattleUnit in units:
		if u == null or u.side != side or not u.is_alive():
			continue
		var rect := u.cell_rect()
		for c: Vector2i in cells:
			if rect.has_point(c):
				out.append(u)
				break
	return out


## mode=hp 取最低血；mode=atk 取最高攻。没有存活单位返回空。
static func _pick(units: Array, side: int, mode: String) -> Array:
	var best: BattleUnit = null
	var best_v := 1e30 if mode == "hp" else -1.0
	for u: BattleUnit in units:
		if u == null or u.side != side or not u.is_alive():
			continue
		var v := float(u.hp) if mode == "hp" else float(u.atk)
		if (mode == "hp" and v < best_v) or (mode == "atk" and v > best_v):
			best = u
			best_v = v
	return [best] if best != null else []


## 解析 params（兼容字符串 JSON 与测试里直接传 Dictionary）。
func _parse_params(row: Dictionary) -> Dictionary:
	var raw: Variant = row.get("params", "")
	if raw == null:
		return {}
	if raw is Dictionary:
		return raw
	var text := str(raw).strip_edges()
	if text == "":
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


func _pct(v: Variant, fallback: float = 100.0) -> float:
	if v == null or str(v).strip_edges() == "":
		return fallback
	return maxf(0.0, float(v))


func _apply_row(row: Dictionary, source: String, target: BattleUnit, owner: BattleUnit = null) -> Dictionary:
	var kind := str(row.get("kind", ""))
	var id := str(row.get("id", ""))
	var params := _parse_params(row)
	var handler := str(params.get("handler", "")).strip_edges()
	match kind:
		"buff", "debuff":
			return _add_modifier(row, source, target)
		"damage":
			var dmg := maxi(0, int(float(row.get("value", 0))))
			var dmg_basis_shield := 0
			if handler == "shield_scaled_damage":
				var dmg_basis: BattleUnit = owner if owner != null else target
				dmg_basis_shield = maxi(0, dmg_basis.shield)
				dmg = maxi(0, int(round(float(dmg_basis_shield) * _pct(params.get("pct", 100)) / 100.0)))
			var before_shield := target.shield
			var dealt := target.take_damage(dmg)
			return {
				"ok": true, "kind": kind, "effect_id": id, "target": target,
				"amount": dealt, "absorbed": mini(before_shield, dmg), "raw": dmg,
				"basis_shield": dmg_basis_shield,
			}
		"heal":
			var heal := maxi(0, int(float(row.get("value", 0))))
			var heal_basis_shield := 0
			if handler == "shield_scaled_heal":
				var heal_basis: BattleUnit = owner if owner != null else target
				heal_basis_shield = maxi(0, heal_basis.shield)
				heal = maxi(0, int(round(float(heal_basis_shield) * _pct(params.get("pct", 100)) / 100.0)))
			var before_hp := target.hp
			target.hp = mini(target.max_hp, target.hp + heal)
			return {
				"ok": true, "kind": kind, "effect_id": id, "target": target,
				"amount": target.hp - before_hp, "requested": heal, "basis_shield": heal_basis_shield,
			}
		"shield":
			var times := maxi(1, int(params.get("times", 1)))
			var amount := maxi(0, int(float(row.get("value", 0))))
			var added := amount * times
			target.shield += added
			return {"ok": true, "kind": kind, "effect_id": id, "target": target, "amount": added, "times": times}
		"dot":
			return _add_dot(row, source, target)
		_:
			return {"ok": false, "kind": kind, "effect_id": id, "reason": "unhandled kind"}


func _add_modifier(row: Dictionary, source: String, unit: BattleUnit) -> Dictionary:
	var stat := str(row.get("stat", ""))
	var op := str(row.get("op", "add"))
	if stat == "":
		return {"ok": false, "effect_id": str(row.get("id", "")), "reason": "missing stat"}
	_snapshot(unit)
	var mod_params := _parse_params(row)
	var condition := str(mod_params.get("condition", "")).strip_edges()

	var stack_mode := str(row.get("stack_mode", "none"))
	var max_stack := maxi(1, int(row.get("max_stack", 1)))
	var existing := -1
	for i in _mods.size():
		var m: Dictionary = _mods[i]
		if (m["unit"] == unit and m["source"] == source and m["effect_id"] == str(row.get("id", ""))
				and m["stat"] == stat and str(m.get("condition", "")) == condition):
			existing = i
			break

	var duration := int(row.get("duration", 0))
	var remaining := -1 if duration < 0 else duration
	var unit_kind := str(row.get("duration_unit", "tick"))
	if unit_kind == "":
		unit_kind = "tick"

	if existing >= 0 and stack_mode != "none":
		var m: Dictionary = _mods[existing]
		if stack_mode == "refresh":
			m["remaining"] = remaining
			m["duration_unit"] = unit_kind
		else: # stack
			m["stacks"] = mini(max_stack, int(m["stacks"]) + 1)
			m["remaining"] = remaining
			m["duration_unit"] = unit_kind
		_recompute(unit)
		return {"ok": true, "effect_id": str(row.get("id", "")), "stack": int(m["stacks"])}

	if existing >= 0:
		_mods.remove_at(existing)

	_mods.append({
		"unit": unit,
		"source": source,
		"effect_id": str(row.get("id", "")),
		"stat": stat,
		"op": op,
		"value": float(row.get("value", 0)),
		"stacks": 1,
		"max_stack": max_stack,
		"remaining": remaining,
		"duration_unit": unit_kind,
		"stack_mode": stack_mode,
		"condition": condition,
	})
	_recompute(unit)
	return {"ok": true, "effect_id": str(row.get("id", "")), "stack": 1}


func _add_dot(row: Dictionary, source: String, unit: BattleUnit) -> Dictionary:
	var amount := maxi(0, int(float(row.get("value", 0))))
	var duration := int(row.get("duration", 0))
	var remaining := -1 if duration < 0 else duration
	var unit_kind := str(row.get("duration_unit", "tick"))
	if unit_kind == "":
		unit_kind = "tick"
	_dots.append({
		"unit": unit,
		"source": source,
		"effect_id": str(row.get("id", "")),
		"amount": amount,
		"remaining": remaining,
		"duration_unit": unit_kind,
	})
	return {"ok": true, "kind": "dot", "effect_id": str(row.get("id", "")), "amount": amount}


func _snapshot(unit: BattleUnit) -> void:
	if _base.has(unit):
		return
	_base[unit] = {
		"max_hp": unit.max_hp,
		"atk": unit.atk,
		"defense": unit.defense,
		"amp_mult": unit.amp_mult,
		"atk_speed": unit.atk_speed,
		"mana_regen": unit.mana_regen,
	}


## 调整单位的基础属性（改的是 _base，避免被下一次 _recompute 覆盖）。
## delta 支持：{"atk": +n, "max_hp": +n, "atk_speed_mult": x, "defense": +n}。
## 先快照，再改 _base，再重算。
func adjust_base(unit: BattleUnit, delta: Dictionary) -> void:
	if unit == null:
		return
	_snapshot(unit)
	var b: Dictionary = _base.get(unit, {})
	if b.is_empty():
		return
	if delta.has("atk"):
		b["atk"] = float(b["atk"]) + float(delta["atk"])
	if delta.has("max_hp"):
		b["max_hp"] = float(b["max_hp"]) + float(delta["max_hp"])
	if delta.has("defense"):
		b["defense"] = float(b["defense"]) + float(delta["defense"])
	if delta.has("atk_speed_mult"):
		b["atk_speed"] = float(b["atk_speed"]) * float(delta["atk_speed_mult"])
	if delta.has("mana_regen"):
		b["mana_regen"] = float(b.get("mana_regen", 0.0)) + float(delta["mana_regen"])
	_recompute(unit)


## 从 base 重算；会按 max_hp 变化同步当前 hp（死者保持 hp=0，不会被加成活人）。
func _recompute(unit: BattleUnit) -> void:
	var b: Dictionary = _base.get(unit, {})
	if b.is_empty():
		return
	var max_hp := int(b["max_hp"])
	var atk := int(b["atk"])
	var defense := int(b["defense"])
	var amp := float(b["amp_mult"])
	var speed := float(b["atk_speed"])
	var mana_regen := float(b.get("mana_regen", 0.0))
	for m: Dictionary in _mods:
		if m["unit"] != unit:
			continue
		var cond := str(m.get("condition", ""))
		if cond == "has_shield" and unit.shield <= 0:
			continue
		var v := float(m["value"]) * int(m["stacks"])
		match str(m["stat"]):
			"atk":
				atk = _apply_int(atk, str(m["op"]), v)
			"def":
				defense = _apply_int(defense, str(m["op"]), v)
			"hp":
				max_hp = _apply_int(max_hp, str(m["op"]), v)
			"amp":
				amp = _apply_float(amp, str(m["op"]), v)
			"atk_speed":
				speed = _apply_float(speed, str(m["op"]), v)
			"mana_regen":
				mana_regen = _apply_float(mana_regen, str(m["op"]), v)
	var was_dead := unit.hp <= 0
	var old_max := unit.max_hp
	unit.max_hp = maxi(1, max_hp)
	unit.atk = maxi(0, atk)
	unit.defense = maxi(0, defense)
	unit.amp_mult = maxf(0.0, amp)
	unit.atk_speed = maxf(0.1, speed)
	unit.mana_regen = maxf(0.0, mana_regen)
	if was_dead:
		unit.hp = 0
	else:
		unit.hp = clampi(unit.hp + (unit.max_hp - old_max), 0, unit.max_hp)


## 护盾等动态条件变化后重算所有已快照单位的 modifier（has_shield 等）。
func refresh_conditions() -> void:
	for u: Variant in _base.keys():
		if u is BattleUnit:
			_recompute(u as BattleUnit)


func _apply_int(base: int, op: String, v: float) -> int:
	match op:
		"add": return int(round(float(base) + v))
		"mul_flat": return int(round(float(base) * v))
		"mul_pct": return int(round(float(base) * (1.0 + v / 100.0)))
		"set": return int(round(v))
	return base


func _apply_float(base: float, op: String, v: float) -> float:
	match op:
		"add": return base + v
		"mul_flat": return base * v
		"mul_pct": return base * (1.0 + v / 100.0)
		"set": return v
	return base


## 战斗 tick：tick 时长递减 + DOT 结算。
func tick() -> void:
	var dirty := {}
	for i in range(_mods.size() - 1, -1, -1):
		var m: Dictionary = _mods[i]
		if m["duration_unit"] != "tick" or int(m["remaining"]) < 0:
			continue
		m["remaining"] = int(m["remaining"]) - 1
		if int(m["remaining"]) <= 0:
			dirty[m["unit"]] = true
			_mods.remove_at(i)
	for i in range(_dots.size() - 1, -1, -1):
		var d: Dictionary = _dots[i]
		if d["duration_unit"] == "tick":
			var u: BattleUnit = d["unit"]
			if u != null and u.is_alive():
				u.hp = maxi(0, u.hp - int(d["amount"]))
				if u.hp <= 0:
					u.state = BattleUnit.State.DEAD
			if int(d["remaining"]) >= 0:
				d["remaining"] = int(d["remaining"]) - 1
				if int(d["remaining"]) <= 0:
					_dots.remove_at(i)
	for u: BattleUnit in dirty.keys():
		_recompute(u)


## 局内回合：round 时长递减。
func on_round() -> void:
	_expire_unit("round")


## 战斗结束：清掉 battle 时长。
func on_battle_end() -> void:
	_expire_unit("battle")


func _expire_unit(unit_kind: String) -> void:
	var dirty := {}
	for i in range(_mods.size() - 1, -1, -1):
		var m: Dictionary = _mods[i]
		if m["duration_unit"] != unit_kind:
			continue
		dirty[m["unit"]] = true
		_mods.remove_at(i)
	for i in range(_dots.size() - 1, -1, -1):
		if _dots[i]["duration_unit"] == unit_kind:
			_dots.remove_at(i)
	for u: BattleUnit in dirty.keys():
		_recompute(u)


## 移除某个来源（羁绊/装备/遗物）的全部效果。
func remove_source(source: String) -> void:
	var dirty := {}
	for i in range(_mods.size() - 1, -1, -1):
		if _mods[i]["source"] == source:
			dirty[_mods[i]["unit"]] = true
			_mods.remove_at(i)
	for i in range(_dots.size() - 1, -1, -1):
		if _dots[i]["source"] == source:
			_dots.remove_at(i)
	for i in range(_attached.size() - 1, -1, -1):
		if _attached[i]["source"] == source:
			_attached.remove_at(i)
	for u: BattleUnit in dirty.keys():
		_recompute(u)


func clear() -> void:
	_mods.clear()
	_dots.clear()
	_attached.clear()
	for u: BattleUnit in _base.keys():
		_recompute(u)
	_base.clear()


func modifier_count() -> int:
	return _mods.size()
