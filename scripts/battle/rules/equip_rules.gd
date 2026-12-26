class_name EquipRules
extends BattleRule
## 装备战斗规则：基础属性（沿 forge_from 递归求和）与 §10.3 装备效果。
## 双方通用；角色判断用 skill_id 或其他规则处理，本文件只按装备 id。

const LIFESCYTHE_ID := "EQP_013"
const LIFESCYTHE_ATK_PCT := 0.07
const LIFESCYTHE_MAX_STACKS := 10
const SOULBOX_ID := "EQP_014"
const SHROUD_ID := "EQP_015"
const SHROUD_SHIELD := 40.0
const BELL_ID := "EQP_016"
const BELL_SPEED_PCT := 0.08
const SPEAR_ID := "EQP_017"
const SPEAR_ATK_MULT := 0.4
const BONE_STAFF_ID := "EQP_018"
const BONE_STAFF_MAXHP_PCT := 0.25
const BONE_STAFF_RANGE := 2
const LANTERN_ID := "EQP_037"
const LANTERN_REVIVE_SOUL := 2
const CROWN_ID := "EQP_041"
const CROWN_BOSS_MAXHP_PCT := 0.10
const CROWN_NORMAL_MAXHP_PCT := 0.30
const CROWN_BOSS_FOOTPRINT := 2
const TRANSFORM_ID := "EQP_042"
const TRANSFORM_MAXHP_PCT := 0.05
const TRANSFORM_MAX_STACKS := 10

var _equip: Dictionary = {}
var _stats_cache: Dictionary = {}
## unit -> { source_key -> stacks }
var _stacks: Dictionary = {}


func _init(p_rows: Dictionary = {}) -> void:
	var eq_rows: Array = p_rows.get("equipment", RuleData.table("equipment"))
	_equip.clear()
	_stats_cache.clear()
	for row: Variant in eq_rows:
		if row is Dictionary:
			var d: Dictionary = row
			var rid := str(d.get("id", ""))
			if rid != "":
				_equip[rid] = d


# ---------------------------------------------------------------------------
# 钩子
# ---------------------------------------------------------------------------

func on_battle_start(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units:
		_apply_equip_stats(sim, u)
	# 魂匣：开战时每件 +1 魂火
	for u: BattleUnit in sim.units:
		var boxes := _count_eqp(u, SOULBOX_ID)
		if boxes > 0:
			sim.ashes[u.side] = int(sim.ashes[u.side]) + boxes


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	# 分裂幼体继承装备：装备属性也生效
	_apply_equip_stats(sim, u)


func on_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit) -> void:
	var spears := _count_eqp(attacker, SPEAR_ID)
	if spears <= 0:
		return
	var side := attacker.side
	for _i: int in spears:
		if target == null or not target.is_alive():
			break
		if int(sim.ashes[side]) <= 0:
			break
		sim.ashes[side] = int(sim.ashes[side]) - 1
		var dmg := maxi(1, int(round(float(attacker.atk) * SPEAR_ATK_MULT)))
		sim.deal_damage(attacker, target, dmg)


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	var side := u.side
	# 魂匣：携带者阵亡时再 +1 魂火
	var boxes := _count_eqp(u, SOULBOX_ID)
	if boxes > 0:
		sim.ashes[side] = int(sim.ashes[side]) + boxes
	# 裂骨杖：2 格内所有敌人受开战时/当前最大生命较高者的 25% 伤害（多件叠加）
	var staffs := _count_eqp(u, BONE_STAFF_ID)
	if staffs > 0:
		var base_hp := maxi(u.start_max_hp if u.start_max_hp > 0 else u.max_hp, u.max_hp)
		var dmg := maxi(1, int(round(float(base_hp) * BONE_STAFF_MAXHP_PCT * float(staffs))))
		for e: BattleUnit in _living_units(sim, side, false):
			if u.distance_to(e) <= BONE_STAFF_RANGE:
				sim.deal_damage(u, e, dmg)
	# 殉葬王冠：随机 1 名敌人失去 30% 最大生命（Boss 10%）
	var crowns := _count_eqp(u, CROWN_ID)
	for _i: int in crowns:
		var foes := _living_units(sim, side, false)
		if foes.is_empty():
			break
		var pick := int(sim.rng.randi()) % foes.size()
		var e: BattleUnit = foes[pick]
		var pct := CROWN_BOSS_MAXHP_PCT if e.footprint >= CROWN_BOSS_FOOTPRINT else CROWN_NORMAL_MAXHP_PCT
		var dmg := maxi(1, int(round(float(e.max_hp) * pct)))
		sim.deal_damage(u, e, dmg)
	# 收魂镰：每有友军阵亡，存活的友军携带者攻击 +7%（每件独立，最多 10 次）
	for a: BattleUnit in _living_units(sim, side, true):
		for i in a.equips.size():
			if a.equips[i] != LIFESCYTHE_ID:
				continue
			if _inc_stack(a, "eqp:" + LIFESCYTHE_ID + "#" + str(i), LIFESCYTHE_MAX_STACKS):
				var base_atk := a.start_atk if a.start_atk > 0 else a.atk
				var add := maxi(1, int(round(float(base_atk) * LIFESCYTHE_ATK_PCT)))
				_adjust(sim, a, {"atk": add})
	# 亡灵转：每有角色阵亡（敌我都算），携带者最大生命 +5%（最多 10 次）
	for a: BattleUnit in _all_living(sim):
		for i in a.equips.size():
			if a.equips[i] != TRANSFORM_ID:
				continue
			if _inc_stack(a, "eqp:" + TRANSFORM_ID + "#" + str(i), TRANSFORM_MAX_STACKS):
				var base_hp := a.start_max_hp if a.start_max_hp > 0 else a.max_hp
				var add := maxi(1, int(round(float(base_hp) * TRANSFORM_MAXHP_PCT)))
				_adjust(sim, a, {"max_hp": add})


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	# 裹尸布：复生并得 40 护盾（生命 +30% 由复生 pct 计算）
	var shrouds := _count_eqp(u, SHROUD_ID)
	if shrouds > 0:
		u.shield += int(round(SHROUD_SHIELD * float(shrouds)))
	# 葬仪铃：携带者复生时，全队攻速 +8%（每件）
	var bells := _count_eqp(u, BELL_ID)
	if bells > 0:
		var mult := 1.0 / (1.0 + BELL_SPEED_PCT)
		for _i: int in bells:
			for a: BattleUnit in _living_units(sim, side, true):
				_adjust(sim, a, {"atk_speed_mult": mult})
	# 冥灯：每次复生 +2 魂火（每件）
	var lanterns := _count_eqp(u, LANTERN_ID)
	if lanterns > 0:
		sim.ashes[side] = int(sim.ashes[side]) + LANTERN_REVIVE_SOUL * lanterns


# ---------------------------------------------------------------------------
# 装备属性（沿 forge_from 递归求和）
# ---------------------------------------------------------------------------

## 单件装备的完整属性（含 forge_from 原料属性；优质=原料，传说=两件原料之和）。
func equipment_stats(eqp_id: String) -> Dictionary:
	if _stats_cache.has(eqp_id):
		return _stats_cache[eqp_id]
	var out := _empty_stats()
	_accumulate_stats(eqp_id, out)
	_stats_cache[eqp_id] = out
	return out


func _accumulate_stats(eqp_id: String, out: Dictionary) -> void:
	var row: Dictionary = _equip.get(eqp_id, {})
	if row.is_empty():
		return
	out["atk"] += _num(row.get("stat_atk", 0.0))
	out["defense"] += _num(row.get("stat_def", 0.0))
	out["max_hp"] += _num(row.get("stat_hp", 0.0))
	out["mana"] += _num(row.get("stat_mana", 0.0))
	out["atk_speed_pct"] += _num(row.get("stat_atk_speed_pct", 0.0))
	out["skill_amp_pct"] += _num(row.get("stat_skill_amp_pct", 0.0))
	var forge := str(row.get("forge_from", "")).strip_edges()
	if forge == "":
		return
	for token: String in forge.split("|"):
		var child := token.strip_edges()
		if child != "" and child != eqp_id:
			_accumulate_stats(child, out)


func _empty_stats() -> Dictionary:
	return {
		"atk": 0.0, "defense": 0.0, "max_hp": 0.0, "mana": 0.0,
		"atk_speed_pct": 0.0, "skill_amp_pct": 0.0,
	}


func _apply_equip_stats(sim: BattleSim, u: BattleUnit) -> void:
	if u == null or u.equips.is_empty():
		return
	var total := _empty_stats()
	for eqp_id: String in u.equips:
		var st := equipment_stats(eqp_id)
		for key: String in total.keys():
			total[key] = float(total[key]) + float(st.get(key, 0.0))
	var delta := {}
	if not is_zero_approx(float(total["atk"])):
		delta["atk"] = int(round(float(total["atk"])))
	if not is_zero_approx(float(total["defense"])):
		delta["defense"] = int(round(float(total["defense"])))
	if not is_zero_approx(float(total["max_hp"])):
		delta["max_hp"] = int(round(float(total["max_hp"])))
	var spd_pct := float(total["atk_speed_pct"])
	if not is_zero_approx(spd_pct):
		delta["atk_speed_mult"] = 100.0 / (100.0 + spd_pct)
	if not delta.is_empty():
		_adjust(sim, u, delta)
	var skill_pct := float(total["skill_amp_pct"])
	if not is_zero_approx(skill_pct):
		u.skill_amp += skill_pct / 100.0
	var mana := int(round(float(total["mana"])))
	if mana != 0 and u.max_mana > 0:
		u.mana = clampi(u.mana + mana, 0, u.max_mana)


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _num(v: Variant) -> float:
	if v == null:
		return 0.0
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	var s := str(v).strip_edges()
	if s == "":
		return 0.0
	return s.to_float()


func _count_eqp(u: BattleUnit, eqp_id: String) -> int:
	if u == null:
		return 0
	return u.equips.count(eqp_id)


func _all_living(sim: BattleSim) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u != null and u.is_alive():
			out.append(u)
	return out


func _living_units(sim: BattleSim, side: int, allies: bool) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u == null or not u.is_alive():
			continue
		if (u.side == side) == allies:
			out.append(u)
	return out


func _inc_stack(u: BattleUnit, key: String, max_stacks: int) -> bool:
	var stacks: Dictionary = _stacks.get(u, {})
	var cur := int(stacks.get(key, 0))
	if cur >= max_stacks:
		return false
	stacks[key] = cur + 1
	_stacks[u] = stacks
	return true


func _adjust(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
	if sim.resolver != null:
		sim.resolver.adjust_base(u, delta)
		return
	var was_dead := u.hp <= 0
	if delta.has("atk"):
		u.atk = maxi(0, u.atk + int(round(float(delta["atk"]))))
	if delta.has("defense"):
		u.defense = maxi(0, u.defense + int(round(float(delta["defense"]))))
	if delta.has("atk_speed_mult"):
		u.atk_speed = maxf(0.1, u.atk_speed * float(delta["atk_speed_mult"]))
	if delta.has("max_hp"):
		var old_max := u.max_hp
		u.max_hp = maxi(1, u.max_hp + int(round(float(delta["max_hp"]))))
		if was_dead:
			u.hp = 0
		else:
			u.hp = clampi(u.hp + (u.max_hp - old_max), 0, u.max_hp)
