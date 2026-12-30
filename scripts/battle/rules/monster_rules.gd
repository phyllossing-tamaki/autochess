class_name MonsterRules
extends BattleRule
## 怪物技能（MSK_）。数值全部来自 data/monster_skills.json 的 params，带 _tick 的按 0.1 秒算。
## 圈地技能：出手时锁定格子（areas）→ 倒数 → 结算；界面画红格子读的也是 areas，看到的就是打到的。

const TICKS_PER_SECOND := 10.0
## 圈地落下后，格子再亮几个 tick。
const BURST_TICKS := 2
## 召唤出来的都是骸骨卫兵。
const CALLED_ID := "MON_004"

const SKILL_PARAMS := {
	"MSK_CALL": ["count", "hp_pct", "atk_pct", "max"],
	"MSK_LEAP": ["at_tick"],
	"MSK_HIDE": ["cut_pct"],
	"MSK_ACID": ["radius", "mult_pct", "def_down"],
	"MSK_SPORE": ["delay_tick", "radius", "mult_pct"],
	"MSK_STONE": ["line_pct", "shield_pct"],
	"MSK_BEAM": ["delay_tick", "mult_pct"],
	"MSK_MUTE": ["mult_pct", "mana"],
	"MSK_FIRE": ["mult_pct"],
	"MSK_LORD": ["count", "hp_pct", "atk_pct", "max"],
	"MSK_PACK": ["aura_pct", "kill_pct"],
	"MSK_TIDE": ["delay_tick", "radius", "mult_pct", "acid_radius", "acid_mult_pct", "def_down"],
	"MSK_QUAKE": ["delay_tick", "radius", "mult_pct", "stun_tick"],
	"MSK_RAIN": ["delay_tick", "count", "radius", "mult_pct"],
}

## 还没落下的圈：[{caster, cells: {格: true}, from, at, mult_pct, stun}]
var areas: Array[Dictionary] = []
## 刚落下的圈，只给界面用：[{cells, until}]
var bursts: Array[Dictionary] = []

var _stun_until: Dictionary = {}
var _stone_used: Dictionary = {}
var _called: Dictionary = {}


func on_battle_start(sim: BattleSim) -> void:
	areas.clear()
	bursts.clear()
	_stun_until.clear()
	_stone_used.clear()
	_called.clear()
	for u: BattleUnit in sim.units:
		if u.skill_id != "MSK_PACK" or not u.is_alive():
			continue
		for ally: BattleUnit in sim.units:
			if ally.side == u.side and ally != u:
				_add_atk(sim, ally, roundi(ally.atk * _pct(u, "aura_pct")))


func on_tick(sim: BattleSim) -> void:
	bursts = bursts.filter(func(burst: Dictionary) -> bool: return sim.tick < int(burst["until"]))
	for area: Dictionary in areas.duplicate():
		var caster: BattleUnit = area["caster"]
		if not caster.is_alive():
			areas.erase(area)
		elif sim.tick >= int(area["at"]):
			areas.erase(area)
			_land(sim, area)
	for u: BattleUnit in sim.units.duplicate():
		if u.skill_id == "MSK_LEAP" and u.is_alive() and sim.tick == _num(u, "at_tick"):
			_leap(sim, u)


func blocks_action(sim: BattleSim, u: BattleUnit) -> bool:
	return sim.tick < stun_until(u)


func modify_damage(_sim: BattleSim, _src: Variant, target: BattleUnit, amount: int) -> int:
	if target.skill_id == "MSK_HIDE" and amount > 0:
		return maxi(1, roundi(amount * (1.0 - _pct(target, "cut_pct"))))
	return amount


func after_damage(_sim: BattleSim, _src: BattleUnit, target: BattleUnit, _actual_loss: int) -> void:
	if target.skill_id != "MSK_STONE" or not target.is_alive() or _stone_used.has(target):
		return
	if target.hp < target.max_hp * _pct(target, "line_pct"):
		_stone_used[target] = true
		target.shield += roundi(target.max_hp * _pct(target, "shield_pct"))


func on_death(sim: BattleSim, u: BattleUnit, src: Variant) -> void:
	match u.skill_id:
		"MSK_ACID":
			_acid(sim, u, _num(u, "radius"), _num(u, "mult_pct"))
		"MSK_TIDE":
			_acid(sim, u, _num(u, "acid_radius"), _num(u, "acid_mult_pct"))
	if src is BattleUnit:
		var killer := src as BattleUnit
		if killer.skill_id == "MSK_PACK" and killer.is_alive() and killer.side != u.side:
			_add_atk(sim, killer, roundi(killer.start_atk * _pct(killer, "kill_pct")))


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if not SKILL_PARAMS.has(u.skill_id):
		return false
	var foes := _foes_by_distance(sim, u)
	if foes.is_empty():
		return true
	var nearest: BattleUnit = foes[0]
	match u.skill_id:
		"MSK_SPORE":
			_mark(sim, u, [_around(nearest, _num(u, "radius"))])
		"MSK_BEAM":
			_mark(sim, u, [Rect2i(sim.bounds.position.x, nearest.y, sim.bounds.size.x, nearest.footprint)])
		"MSK_TIDE", "MSK_QUAKE":
			_mark(sim, u, [_around(u, _num(u, "radius"))])
		"MSK_RAIN":
			var rects: Array[Rect2i] = []
			for i in mini(_num(u, "count"), foes.size()):
				var pick: BattleUnit = foes.pop_at(sim.rng.randi_range(0, foes.size() - 1))
				rects.append(_around(pick, _num(u, "radius")))
			_mark(sim, u, rects)
		"MSK_FIRE":
			sim.deal_skill_damage(u, nearest, _hit_amount(u, _num(u, "mult_pct")))
		"MSK_MUTE":
			var target := nearest
			for foe: BattleUnit in foes:
				if foe.max_mana > 0 and (target.max_mana <= 0 or foe.mana > target.mana):
					target = foe
			target.mana = maxi(0, target.mana - _num(u, "mana"))
			sim.deal_skill_damage(u, target, _hit_amount(u, _num(u, "mult_pct")))
		"MSK_CALL", "MSK_LORD":
			_call_dead(sim, u)
	return true


# ---------------------------------------------------------------------------
# 给界面看
# ---------------------------------------------------------------------------

## 马上要挨打的格子 -> 倒数走了多少（0～1）；同一格有几个圈时取最快落下的。
func danger_cells(tick: int) -> Dictionary:
	var out: Dictionary = {}
	for area: Dictionary in areas:
		if not (area["caster"] as BattleUnit).is_alive():
			continue
		var span := maxf(1.0, int(area["at"]) - int(area["from"]))
		var progress := clampf((tick - int(area["from"])) / span, 0.0, 1.0)
		for cell: Vector2i in area["cells"]:
			out[cell] = maxf(progress, float(out.get(cell, 0.0)))
	return out


## 刚落下的格子。
func burst_cells() -> Dictionary:
	var out: Dictionary = {}
	for burst: Dictionary in bursts:
		out.merge(burst["cells"])
	return out


## 眩晕到第几个 tick；没有眩晕返回 -1。
func stun_until(u: BattleUnit) -> int:
	return int(_stun_until.get(u, -1))


# ---------------------------------------------------------------------------
# 圈地
# ---------------------------------------------------------------------------

func _around(u: BattleUnit, radius: int) -> Rect2i:
	return u.cell_rect().grow(radius)


func _cells_in(sim: BattleSim, rects: Array) -> Dictionary:
	var cells: Dictionary = {}
	for rect: Rect2i in rects:
		var r := rect.intersection(sim.bounds)
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				cells[Vector2i(x, y)] = true
	return cells


func _mark(sim: BattleSim, u: BattleUnit, rects: Array) -> void:
	areas.append({
		"caster": u, "cells": _cells_in(sim, rects),
		"from": sim.tick, "at": sim.tick + _num(u, "delay_tick"),
		"mult_pct": _num(u, "mult_pct"), "stun": _num(u, "stun_tick"),
	})


func _land(sim: BattleSim, area: Dictionary) -> void:
	var caster: BattleUnit = area["caster"]
	bursts.append({"cells": area["cells"], "until": sim.tick + BURST_TICKS})
	for foe: BattleUnit in _foes_in(sim, caster, area["cells"]):
		sim.deal_skill_damage(caster, foe, _hit_amount(caster, int(area["mult_pct"])))
		if int(area["stun"]) > 0 and foe.is_alive():
			_stun_until[foe] = maxi(stun_until(foe), sim.tick + int(area["stun"]))
			sim._emit("on_stun", {"units": sim.units, "owner": caster, "unit": foe, "target": foe})


func _foes_in(sim: BattleSim, u: BattleUnit, cells: Dictionary) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for foe: BattleUnit in _foes_by_distance(sim, u):
		for cell: Vector2i in cells:
			if foe.cell_rect().has_point(cell):
				out.append(foe)
				break
	return out


## 不走 deal_skill_damage：可能正好死在对方的技能暴击里，会把那次的倍率带进来。
func _acid(sim: BattleSim, u: BattleUnit, radius: int, mult_pct: int) -> void:
	var cells := _cells_in(sim, [_around(u, radius)])
	bursts.append({"cells": cells, "until": sim.tick + BURST_TICKS})
	for foe: BattleUnit in _foes_in(sim, u, cells):
		var down := mini(foe.defense, _num(u, "def_down"))
		if down > 0:
			if sim.resolver != null:
				sim.resolver.adjust_base(foe, {"defense": -down})
			else:
				foe.defense -= down
		sim.deal_damage(u, foe, _hit_amount(u, mult_pct))


# ---------------------------------------------------------------------------
# 其他技能
# ---------------------------------------------------------------------------

func _leap(sim: BattleSim, u: BattleUnit) -> void:
	var foes := _foes_by_distance(sim, u)
	if foes.is_empty():
		return
	var target: BattleUnit = foes[-1]
	u.lock_target = target
	if u.distance_to(target) <= 1:
		return
	var cell := sim._nearest_free_cell(u, Vector2i(target.x, target.y))
	if cell.x < 0 or cell == Vector2i(u.x, u.y):
		return
	u.x = cell.x
	u.y = cell.y
	u.jump_seq += 1
	for r: BattleRule in sim.rules.duplicate():
		r.on_move(sim, u)


## 召满以后不再攒法力，免得一直空放。
func _call_dead(sim: BattleSim, u: BattleUnit) -> void:
	var cap := _num(u, "max")
	for i in _num(u, "count"):
		if int(_called.get(u, 0)) >= cap:
			break
		_called[u] = int(_called.get(u, 0)) + 1
		var dead := BattleUnit.from_row(RuleData.index("monsters").get(CALLED_ID, {}), u.side, u.x, u.y)
		dead.max_hp = maxi(1, roundi(u.max_hp * _pct(u, "hp_pct")))
		dead.hp = dead.max_hp
		dead.atk = maxi(1, roundi(u.atk * _pct(u, "atk_pct")))
		dead.summoned = true
		sim.queue_spawn(dead, u)
	if int(_called.get(u, 0)) >= cap:
		u.no_mana_gain = true


# ---------------------------------------------------------------------------
# 小工具
# ---------------------------------------------------------------------------

static func skill_row(id: String) -> Dictionary:
	return RuleData.index("monster_skills").get(id, {})


func _num(u: BattleUnit, key: String) -> int:
	return int((skill_row(u.skill_id).get("params", {}) as Dictionary).get(key, 0))


func _pct(u: BattleUnit, key: String) -> float:
	return _num(u, key) / 100.0


func _hit_amount(u: BattleUnit, mult_pct: int) -> int:
	return maxi(1, roundi(u.atk * mult_pct / 100.0))


func _add_atk(sim: BattleSim, u: BattleUnit, amount: int) -> void:
	if amount <= 0:
		return
	if sim.resolver != null:
		sim.resolver.adjust_base(u, {"atk": amount})
	else:
		u.atk += amount


## 由近到远；同距离按血少、再按上场顺序，保证每次结果一样。
func _foes_by_distance(sim: BattleSim, u: BattleUnit) -> Array[BattleUnit]:
	var order: Dictionary = {}
	var out: Array[BattleUnit] = []
	for o: BattleUnit in sim.units:
		if o.side != u.side and o.is_alive():
			order[o] = out.size()
			out.append(o)
	out.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		var da := u.distance_to(a)
		var db := u.distance_to(b)
		if da != db:
			return da < db
		if a.hp != b.hp:
			return a.hp < b.hp
		return int(order[a]) < int(order[b])
	)
	return out


# ---------------------------------------------------------------------------
# 数据校验（validate_data.gd 与单测共用）
# ---------------------------------------------------------------------------

static func check_data(skills: Array) -> Array[String]:
	var errors: Array[String] = []
	var seen: Dictionary = {}
	for row: Dictionary in skills:
		var id := str(row.get("id", ""))
		seen[id] = true
		if not SKILL_PARAMS.has(id):
			errors.append("[monster_skills] %s 没有对应的规则" % id)
			continue
		var params: Dictionary = row.get("params", {})
		for key: String in params:
			if not (SKILL_PARAMS[id] as Array).has(key):
				errors.append("[monster_skills] %s 多了 params.%s" % [id, key])
		for key: String in SKILL_PARAMS[id]:
			var v: Variant = params.get(key, null)
			if (typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT) or float(v) <= 0.0 or float(v) != floorf(float(v)):
				errors.append("[monster_skills] %s 的 params.%s 应为正整数" % [id, key])
				continue
			var shown := str(int(v))
			if key.ends_with("_tick"):
				shown = ("%.1f 秒" if int(v) % 10 != 0 else "%.0f 秒") % (int(v) / TICKS_PER_SECOND)
			if not str(row.get("desc_zh", "")).contains(shown):
				errors.append("[monster_skills] %s 的说明里没写 params.%s 的数值 %s" % [id, key, shown])
	for id: String in SKILL_PARAMS:
		if not seen.has(id):
			errors.append("[monster_skills] 缺少技能：%s" % id)
	return errors
