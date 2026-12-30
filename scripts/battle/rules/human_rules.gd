class_name HumanRules
extends BattleRule
## 人族羁绊（2/3/5 档特长）、7 个人族技能、人族转、誓师长枪、传令号角、联军名册。
## 双方通用；羁绊人数/种族转/职业转统一走 SynergyCalculator。

const HUMAN_RACE := "人族"
const TRANSFORM_HUMAN_ID := "EQP_043"
const SPEAR_ID := "EQP_022"
const HORN_ID := "EQP_023"
const SPEAR_ATK_PCT := 0.04
const HORN_SPEED_PCT := 0.10
const HORN_TICKS := 30
const KNIGHT_SKILL := "SKL_009"
const PRIEST_SKILL := "SKL_010"
const MAGE_SKILL := "SKL_011"
const PALADIN_SKILL := "SKL_012"
const BISHOP_SKILL := "SKL_013"
const SWORDSMAN_SKILL := "SKL_014"
const HUNTER_SKILL := "SKL_015"

var talent_by_char: Dictionary = {
	"CH_001": ["hp", 15.0],
	"CH_007": ["mana_regen", 2.0],
	"CH_039": ["atk", 2.0],
	"CH_003": ["skill_amp", 0.15],
	"CH_040": ["atk_speed", 0.08],
	"CH_006": ["def", 1.5],
	"CH_037": ["hp_regen", 0.01],
}
var talent_by_class: Dictionary = {
	"守卫": ["hp", 15.0],
	"战士": ["atk", 2.0],
	"重甲": ["def", 1.5],
	"游侠": ["atk_speed", 0.08],
	"法师": ["skill_amp", 0.15],
	"辅助": ["mana_regen", 2.0],
	"刺客": ["crit", 0.05],
	"术士": ["lifesteal", 0.05],
}
var force_human_tier: int = -1       ## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1 = 2 档，2 = 3 档，3 = 5 档
var talent_override: Dictionary = {}  ## 测试用：只替换 side 0 的角色特长
var disabled_talents: Array = []    ## 测试用（只作用于 side 0）：关闭某些特长 kind（如 ["hp","mana_regen"]）
var knight_shield: int = 40
var priest_heal: int = 50
var mage_fireball_mult: float = 2.5
var paladin_judge_mult: float = 1.5
var paladin_mana_on_counter: int = 30
var bishop_base_pct: float = 0.10
var bishop_per_human_pct: float = 0.01
var swordsman_pct: float = 0.25
var hunter_mark_pct: float = 0.10
var hunter_mark_ticks: int = 30

var _chars: Dictionary = {}
var _chars_rows: Array = []
var _side_talents: Array = [[], []]
var _human_count: Array[int] = [0, 0]
var _tier: Array[int] = [0, 0]
var _relics: Array = [[], []]
var _knight_used: Dictionary = {}
var _hunt_marks: Dictionary = {}      ## target -> {side, until}
var _horn_active: Dictionary = {}      ## unit -> bool
var _horn_until: Dictionary = {}       ## unit -> int
var _hp_regen_pct: Dictionary = {}     ## unit -> float
var _hp_regen_acc: Dictionary = {}     ## unit -> float


func _init(p_rows: Dictionary = {}) -> void:
	_chars_rows = p_rows.get("characters", RuleData.table("characters"))
	_chars.clear()
	for row: Variant in _chars_rows:
		if row is Dictionary:
			var d: Dictionary = row
			var rid := str(d.get("id", ""))
			if rid != "":
				_chars[rid] = d


func on_battle_start(sim: BattleSim) -> void:
	_reset_state()
	_relics = [[], []]
	for s: int in [0, 1]:
		if s < sim.relics_by_side.size() and sim.relics_by_side[s] is Array:
			_relics[s] = (sim.relics_by_side[s] as Array).duplicate()
		_compute_side_talents(sim, s)
	for s: int in [0, 1]:
		for u: BattleUnit in sim.units:
			if u != null and u.side == s:
				_apply_talents_to_unit(sim, u)
				_apply_spear(sim, u)


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u == null:
		return
	_apply_talents_to_unit(sim, u)
	_apply_spear(sim, u)
	_apply_inherited_horn(sim, u)


## 战帮杂兵等战斗中生成的友军也能享受正在持续的传令号角（不刷新时间）。
func _apply_inherited_horn(sim: BattleSim, u: BattleUnit) -> void:
	if u == null or _horn_active.has(u):
		return
	var until := -1
	for a: BattleUnit in sim.units:
		if a == null or a.side != u.side:
			continue
		if bool(_horn_active.get(a, false)):
			until = maxi(until, int(_horn_until.get(a, 0)))
	if until < sim.tick:
		return
	_horn_active[u] = true
	_horn_until[u] = until
	_adjust(sim, u, {"atk_speed_mult": 1.0 / (1.0 + HORN_SPEED_PCT)})


func on_tick(sim: BattleSim) -> void:
	# 传令号角到期还原
	for u: Variant in _horn_until.keys().duplicate():
		if not (u is BattleUnit):
			continue
		if sim.tick > int(_horn_until.get(u, 0)) and bool(_horn_active.get(u, false)):
			_horn_active.erase(u)
			_horn_until.erase(u)
			_adjust(sim, u as BattleUnit, {"atk_speed_mult": 1.0 + HORN_SPEED_PCT})
	# 圣光主教特长：每秒回复最大生命
	for u: BattleUnit in sim.units.duplicate():
		if u == null or not u.is_alive():
			continue
		var pct := float(_hp_regen_pct.get(u, 0.0))
		if pct <= 0.0 or u.hp >= u.max_hp:
			continue
		var acc := float(_hp_regen_acc.get(u, 0.0)) + float(u.max_hp) * pct / 10.0
		var heal_amount := int(floor(acc))
		acc -= float(heal_amount)
		_hp_regen_acc[u] = acc
		if heal_amount > 0:
			sim.heal(null, u, heal_amount)
	# 骑士援护：相邻队友每场首次低于 50% 生命给 40 护盾
	for k: BattleUnit in sim.units.duplicate():
		if k == null or not k.is_alive() or k.skill_id != KNIGHT_SKILL:
			continue
		for a: BattleUnit in sim.units:
			if a == null or a == k or not a.is_alive() or a.side != k.side:
				continue
			# 骑士援护不对战帮杂兵触发。
			if a.is_token:
				continue
			if k.distance_to(a) > 1:
				continue
			if a.has_meta("blood_no_knight_aid"):
				if a.hp * 2 >= a.max_hp:
					a.remove_meta("blood_no_knight_aid")
				else:
					continue
			var key := "%d|%d" % [k.get_instance_id(), a.get_instance_id()]
			if bool(_knight_used.get(key, false)):
				continue
			if a.hp > 0 and a.hp * 2 < a.max_hp:
				_knight_used[key] = true
				a.shield += knight_shield


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u == null:
		return
	if bool(_horn_active.get(u, false)):
		_horn_active.erase(u)
		_horn_until.erase(u)
		_adjust(sim, u, {"atk_speed_mult": 1.0 + HORN_SPEED_PCT})
	_hp_regen_acc.erase(u)


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	apply_hunter_mark(sim, attacker, target)


## 公开方法：猎印标记（普攻命中与箭命中共用；不伪造 after_attack）。
func apply_hunter_mark(sim: BattleSim, attacker: BattleUnit, target: BattleUnit) -> void:
	if attacker == null or target == null or not target.is_alive() or sim == null:
		return
	if attacker.skill_id == HUNTER_SKILL:
		_hunt_marks[target] = {"side": attacker.side, "until": sim.tick + hunter_mark_ticks}


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null:
		return false
	var handled := false
	match u.skill_id:
		PRIEST_SKILL:
			_cast_priest(sim, u)
			handled = true
		MAGE_SKILL:
			_cast_mage(sim, u)
			handled = true
		PALADIN_SKILL:
			_cast_paladin(sim, u)
			handled = true
		BISHOP_SKILL:
			_cast_bishop(sim, u)
			handled = true
	if _count_equip(u, HORN_ID) > 0:
		_apply_horn(sim, u)
	if handled:
		return true
	return false


func modify_damage(sim: BattleSim, src: Variant, target: BattleUnit, amount: int) -> int:
	if target == null or amount <= 0:
		return amount
	if _horn_active.has(target):
		pass
	var src_unit: BattleUnit = src as BattleUnit if src is BattleUnit else null
	if src_unit == null:
		return amount
	var out := amount
	# 受伤增加：猎印 +10% 与 回誓剑 +10% 相加（各自不叠加只刷新）
	var bonus := 0.0
	if _hunt_marks.has(target):
		var m: Dictionary = _hunt_marks[target]
		if int(m.get("side", -1)) == src_unit.side and sim.tick <= int(m.get("until", -1)):
			bonus += hunter_mark_pct
	var equip_r := _equip_rule(sim)
	if equip_r != null:
		bonus += equip_r.hit_vuln_for(target, src_unit.side, sim.tick)
	if bonus > 0.0:
		out = maxi(1, int(round(float(out) * (1.0 + bonus))))
	# 剑士夹击：目标也正被其他队友攻击时伤害 +25%
	if src_unit.skill_id == SWORDSMAN_SKILL and src_unit.side != target.side:
		for a: BattleUnit in sim.units:
			if a == null or a == src_unit or not a.is_alive() or a.side != src_unit.side:
				continue
			if BattleSim.select_attack_target(a, sim.units) == target:
				out = maxi(1, int(round(float(out) * (1.0 + swordsman_pct))))
				break
	return out


## 界面提示用：按当前上阵单位/遗物计算人族层数与每项特长来源（不修改规则状态）。
func preview_talents(units: Array, side: int, relics: Array = []) -> Dictionary:
	var counts := SynergyCalculator.count_traits(units, _chars_rows, relics)
	var bucket: Dictionary = (counts["race"] as Dictionary).get(HUMAN_RACE, {"count": 0, "ids": []})
	var count := int(bucket.get("count", 0))
	var tier := 3 if count >= 5 else (2 if count >= 3 else (1 if count >= 2 else 0))
	if force_human_tier >= 0 and side == 0:
		tier = clampi(force_human_tier, 0, 3)
	var entries: Array = []
	for id_v: Variant in bucket.get("ids", []):
		var id := str(id_v)
		var row: Dictionary = _chars.get(id, {})
		var natural_human := str(row.get("race", "")).strip_edges() == HUMAN_RACE
		var t: Variant = null
		if natural_human:
			t = talent_by_char.get(id, talent_by_class.get(str(row.get("class", "")), null))
			if side == 0 and talent_override.has(id):
				t = talent_override[id]
		else:
			t = talent_by_class.get(str(row.get("class", "")), null)
		if t is Array and (t as Array).size() >= 2:
			var kind := str(t[0])
			if side == 0 and disabled_talents.has(kind):
				continue
			entries.append({
				"id": id, "name": str(row.get("name_zh", id)),
				"kind": kind, "base": float(t[1]),
			})
	return {"count": count, "tier": tier, "entries": entries}


## 与人族规则实际取值一致的特长文字（整数项向下取整；百分比去掉多余 .0）。
static func format_talent_number(kind: String, value: float) -> String:
	match kind:
		"hp", "atk", "def":
			return "+%d" % int(floor(value + 0.0001))
		"mana_regen":
			return "+%s" % _fmt_num(value)
		"skill_amp", "atk_speed", "crit", "lifesteal":
			return "+%s%%" % _fmt_num(value * 100.0)
		"hp_regen":
			return "%s%%" % _fmt_num(value * 100.0)
	return _fmt_num(value)


static func format_talent_value(kind: String, value: float) -> String:
	var num := format_talent_number(kind, value)
	match kind:
		"hp":
			return "最大生命 " + num
		"atk":
			return "攻击 " + num
		"def":
			return "防御 " + num
		"mana_regen":
			return "每秒法力 " + num
		"skill_amp":
			return "技能伤害 " + num
		"atk_speed":
			return "攻速 " + num
		"crit":
			return "暴击率 " + num
		"lifesteal":
			return "吸血 " + num
		"hp_regen":
			return "每秒回复最大生命 " + num
	return kind


static func _fmt_num(v: float) -> String:
	if absf(v - roundf(v)) < 0.001:
		return str(int(roundf(v)))
	return ("%.1f" % v).trim_suffix("0")


# ---------------------------------------------------------------------------
func _reset_state() -> void:
	_side_talents = [[], []]
	_human_count = [0, 0]
	_tier = [0, 0]
	_knight_used.clear()
	_hunt_marks.clear()
	_horn_active.clear()
	_horn_until.clear()
	_hp_regen_pct.clear()
	_hp_regen_acc.clear()


func _count_equip(u: BattleUnit, eqp_id: String) -> int:
	if u == null:
		return 0
	return u.eqp_count(eqp_id)


func _equip_rule(sim: BattleSim) -> EquipRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is EquipRules:
			return r as EquipRules
	return null


func _compute_side_talents(sim: BattleSim, side: int) -> void:
	var units: Array = []
	for u: BattleUnit in sim.units:
		if u != null and u.side == side:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[side])
	var bucket: Dictionary = (counts["race"] as Dictionary).get(HUMAN_RACE, {"count": 0, "ids": []})
	var count := int(bucket.get("count", 0))
	_human_count[side] = count
	_tier[side] = 3 if count >= 5 else (2 if count >= 3 else (1 if count >= 2 else 0))
	if force_human_tier >= 0 and side == 0:
		_tier[side] = clampi(force_human_tier, 0, 3)
	var talents: Array = []
	for id_v: Variant in bucket.get("ids", []):
		var id := str(id_v)
		var row: Dictionary = _chars.get(id, {})
		var natural_human := str(row.get("race", "")).strip_edges() == HUMAN_RACE
		var t: Variant = null
		if natural_human:
			t = talent_by_char.get(id, talent_by_class.get(str(row.get("class", "")), null))
			if side == 0 and talent_override.has(id):
				t = talent_override[id]
		else:
			# 非人族 + 人族转：按自己的职业给全队一项特长
			t = talent_by_class.get(str(row.get("class", "")), null)
		if t is Array and (t as Array).size() >= 2:
			talents.append({"kind": str(t[0]), "base": float(t[1])})
	_side_talents[side] = talents


func _is_human_unit(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "race", HUMAN_RACE, _chars_rows)


func _talent_mult(side: int, target_human: bool) -> float:
	if _tier[side] <= 0:
		return 0.0
	if _tier[side] == 1:
		return 1.0
	if _tier[side] == 2:
		return 1.5
	return 2.0 if target_human else 1.5


func _apply_talents_to_unit(sim: BattleSim, u: BattleUnit) -> void:
	if u == null:
		return
	var side := u.side
	var mult := _talent_mult(side, _is_human_unit(u))
	if mult <= 0.0:
		return
	var atk_add := 0.0
	var def_add := 0.0
	var hp_add := 0.0
	var mana_regen_add := 0.0
	var speed_pct := 0.0
	var skill_amp_add := 0.0
	var crit_add := 0.0
	var lifesteal_add := 0.0
	var hp_regen_pct := 0.0
	for t: Dictionary in _side_talents[side]:
		var kind := str(t.get("kind", ""))
		if side == 0 and disabled_talents.has(kind):
			continue
		var v := float(t.get("base", 0.0)) * mult
		match kind:
			"hp": hp_add += v
			"mana_regen": mana_regen_add += v / 10.0
			"atk": atk_add += v
			"def": def_add += v
			"skill_amp": skill_amp_add += v
			"atk_speed": speed_pct += v
			"hp_regen": hp_regen_pct += v
			"crit": crit_add += v
			"lifesteal": lifesteal_add += v
	var delta := {}
	if not is_zero_approx(atk_add):
		delta["atk"] = int(round(atk_add))
	if not is_zero_approx(def_add):
		delta["defense"] = int(floor(def_add + 0.001))
	if not is_zero_approx(hp_add):
		delta["max_hp"] = int(floor(hp_add + 0.001))
	if not is_zero_approx(mana_regen_add):
		delta["mana_regen"] = mana_regen_add
	if speed_pct > 0.0:
		delta["atk_speed_mult"] = 1.0 / (1.0 + speed_pct)
	if not delta.is_empty():
		_adjust(sim, u, delta)
	if not is_zero_approx(skill_amp_add):
		u.skill_amp += skill_amp_add
	if not is_zero_approx(crit_add):
		var base := u.crit_chance if u.crit_chance >= 0.0 else BattleSim.CRIT_CHANCE
		u.crit_chance = base + crit_add
	if not is_zero_approx(lifesteal_add):
		u.lifesteal += lifesteal_add
	if hp_regen_pct > 0.0:
		_hp_regen_pct[u] = float(_hp_regen_pct.get(u, 0.0)) + hp_regen_pct


func _apply_spear(sim: BattleSim, u: BattleUnit) -> void:
	var count := _count_equip(u, SPEAR_ID)
	if count <= 0:
		return
	var human_count := _human_count[u.side] if u.side >= 0 and u.side < 2 else 0
	if human_count <= 0:
		return
	var add := int(round(float(u.atk) * SPEAR_ATK_PCT * float(human_count) * float(count)))
	if add > 0:
		_adjust(sim, u, {"atk": add})


func _cast_priest(sim: BattleSim, u: BattleUnit) -> void:
	var best: BattleUnit = null
	var best_ratio := 2.0
	for a: BattleUnit in sim.units:
		if a == null or a.side != u.side or not a.is_alive():
			continue
		var ratio := float(a.hp) / float(maxi(1, a.max_hp))
		if ratio < best_ratio:
			best_ratio = ratio
			best = a
	if best == null:
		return
	var amount := priest_heal
	var scale := sim.cast_scale(u)
	if absf(scale - 1.0) > 1e-9:
		amount = maxi(1, int(round(float(amount) * scale)))
	var actual := sim.heal(u, best, amount)
	var overflow := maxi(0, amount - actual)
	if overflow > 0:
		best.shield += overflow


func _cast_mage(sim: BattleSim, u: BattleUnit) -> void:
	var target := BattleSim.select_move_target(u, sim.units)
	if target == null:
		return
	var mult := sim.skill_damage_multiplier(u)
	var main_dmg := maxi(1, int(round(float(u.atk) * mage_fireball_mult * mult)))
	sim.deal_skill_damage(u, target, main_dmg)
	# 对目标周围 1 格的溅射伤害：标记为溅射，不触发装备反伤（仍算技能命中）
	var splash_dmg := maxi(1, int(round(float(u.atk) * mage_fireball_mult * 0.5 * mult)))
	for e: BattleUnit in sim.units.duplicate():
		if e == null or e == target or not e.can_be_hit() or e.side == u.side:
			continue
		if target.distance_to(e) <= 1:
			sim.deal_skill_damage(u, e, splash_dmg, true, true)


func _cast_paladin(sim: BattleSim, u: BattleUnit) -> void:
	var mult := sim.skill_damage_multiplier(u)
	var dmg := maxi(1, int(round(float(u.atk) * paladin_judge_mult * mult)))
	for e: BattleUnit in sim.units.duplicate():
		if e == null or not e.can_be_hit() or e.side == u.side:
			continue
		if u.distance_to(e) <= 1:
			sim.deal_skill_damage(u, e, dmg)
	var hp_gain := u.atk
	var scale := sim.cast_scale(u)
	if absf(scale - 1.0) > 1e-9:
		hp_gain = maxi(0, int(round(float(hp_gain) * scale)))
	sim.gain_max_hp(u, hp_gain)


func _cast_bishop(sim: BattleSim, u: BattleUnit) -> void:
	var allies: Array = []
	for a: BattleUnit in sim.units:
		if a != null and a.side == u.side and a.is_alive():
			allies.append(a)
	var counts := SynergyCalculator.count_traits(allies, _chars_rows, _relics[u.side])
	var hcount := int((counts["race"] as Dictionary).get(HUMAN_RACE, {}).get("count", 0))
	var pct := (bishop_base_pct + bishop_per_human_pct * float(hcount)) * sim.cast_scale(u)
	for a: BattleUnit in allies:
		var amount := int(round(float(a.max_hp) * pct))
		if amount > 0:
			sim.heal(u, a, amount)


func _apply_horn(sim: BattleSim, caster: BattleUnit) -> void:
	var until := sim.tick + HORN_TICKS
	for a: BattleUnit in sim.units:
		if a == null or a.side != caster.side or not a.is_alive():
			continue
		if bool(_horn_active.get(a, false)):
			_horn_until[a] = until
			continue
		_horn_active[a] = true
		_horn_until[a] = until
		_adjust(sim, a, {"atk_speed_mult": 1.0 / (1.0 + HORN_SPEED_PCT)})


func _adjust(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
	if u == null:
		return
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
	if delta.has("mana_regen"):
		u.mana_regen = maxf(0.0, u.mana_regen + float(delta["mana_regen"]))
	if delta.has("max_hp"):
		var old_max := u.max_hp
		u.max_hp = maxi(1, u.max_hp + int(round(float(delta["max_hp"]))))
		if was_dead:
			u.hp = 0
		else:
			u.hp = clampi(u.hp + (u.max_hp - old_max), 0, u.max_hp)
