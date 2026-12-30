class_name BloodRules
extends BattleRule
## 血契·献血（恶魔羁绊 + 献血/嗜血/血焰/焚身 + 血祭杖/饮血剑/猩红战靴/恶魔转/血月石）。
## 献血统一入口 pay_blood(sim, u, amount) -> int；不算受到攻击。

const DEMON_RACE := "恶魔"
const BLOOD_STAFF_ID := "EQP_027"
const DRINK_BLOOD_SWORD_ID := "EQP_028"
const CRIMSON_BOOTS_ID := "EQP_029"
const DEMON_TRANS_ID := "EQP_031"
const RELIC_BLOOD_MOON := "REL_007"
const SKILL_BLOODLUST := "SKL_020"
const SKILL_BLOOD_FLAME := "SKL_021"
const SKILL_IMMOLATE := "SKL_023"

var cast_blood_pct: float = 0.10
var cast_damage_pct: float = 0.60
var staff_blood_pct: float = 0.08
var staff_damage_pct: float = 0.60
var demon4_lifesteal_pct: float = 0.25
var demon4_speed_pct: float = 0.04
var drink_blood_pct: float = 0.25
var boots_speed_pct: float = 0.08
var bloodlust_atk_pct: float = 0.10
const BLOOD_FLAME_MISSING_PCT := 0.10
var demon_trans_basic_pct: float = 0.30
const DEMON_TRANS_BLOOD_PCT := 0.01
const BLOOD_MOON_HEAL_PCT := 0.25
const BLOOD_FLAME_ATK_MULT := 2.0
const IMMOLATE_ATK_MULT := 1.0
var immolate_lost_pct: float = 0.30

var force_demon_tier: int = -1  ## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1=2 档，2=4 档
var _chars_rows: Array = []
var _relics: Array = [[], []]
var _tier: Array[int] = [0, 0]
var _bloodmoon_used: Dictionary = {}
var _paid_total: Dictionary = {}
var _atk_base: Dictionary = {}
var _atk_bonus: Dictionary = {}
var _speed_factor: Dictionary = {}
var _lifesteal_added: Dictionary = {}


func _init(p_rows: Dictionary = {}) -> void:
	_chars_rows = p_rows.get("characters", RuleData.table("characters"))


func on_battle_start(sim: BattleSim) -> void:
	_reset_state()
	for s: int in [0, 1]:
		if s < sim.relics_by_side.size() and sim.relics_by_side[s] is Array:
			_relics[s] = (sim.relics_by_side[s] as Array).duplicate()
	for s: int in [0, 1]:
		_compute_tier(sim, s)
	for u: BattleUnit in sim.units:
		if u == null:
			continue
		_apply_static_lifesteal(u)
		if _has_relic(u.side, RELIC_BLOOD_MOON) and _is_demon(u):
			_bloodmoon_used[u] = false


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u == null:
		return
	_apply_static_lifesteal(u)
	if _has_relic(u.side, RELIC_BLOOD_MOON) and _is_demon(u):
		_bloodmoon_used[u] = false
	_refresh_unit(sim, u)


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	_refresh_unit(sim, u)


func on_tick(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units.duplicate():
		if u != null and u.is_alive():
			_refresh_unit(sim, u)


func on_heal(sim: BattleSim, _src: Variant, target: BattleUnit, _amount: int, _overflow: int) -> void:
	if target != null and target.is_alive():
		_refresh_unit(sim, target)


func after_damage(sim: BattleSim, _src: BattleUnit, target: BattleUnit, _actual_loss: int) -> void:
	# 献血后又真的挨打：恢复骑士援护资格
	if target != null and target.has_meta("blood_no_knight_aid"):
		target.remove_meta("blood_no_knight_aid")
	if target != null and target.is_alive():
		_refresh_unit(sim, target)


func on_backlash(sim: BattleSim, u: BattleUnit, _hp_loss: int, _absorbed: int) -> void:
	# 反噬损失的生命同样算“已损失生命”，刷新嗜血/恶魔攻速/血月石等动态属性。
	if u != null and u.is_alive():
		_refresh_unit(sim, u)


func on_attack(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
	if attacker == null or not attacker.is_alive():
		return
	if attacker.equips.count(DEMON_TRANS_ID) > 0:
		var amount := maxi(1, int(round(float(attacker.max_hp) * DEMON_TRANS_BLOOD_PCT)))
		pay_blood(sim, attacker, amount)


func on_cast_start(sim: BattleSim, u: BattleUnit) -> void:
	if u == null or not u.is_alive():
		return
	if _tier[u.side] >= 1 and _is_demon(u):
		var cast_cost := maxi(1, int(round(float(u.max_hp) * cast_blood_pct)))
		pay_blood(sim, u, cast_cost)
	# 血祭杖：扣血 8%（符文翻倍 16%）；真的带两件时保持现状（仍只扣一次 8%）。
	if u.equips.count(BLOOD_STAFF_ID) > 0:
		var staff_mult := 2 if u.eqp_extra(BLOOD_STAFF_ID) > 0 else 1
		var staff_cost := maxi(1, int(round(float(u.max_hp) * staff_blood_pct * float(staff_mult))))
		pay_blood(sim, u, staff_cost)


## 附诅咒的技能没有伤害，献血换来的加成改为加在层数上。
func skill_curse_bonus(_sim: BattleSim, u: BattleUnit) -> float:
	if u == null:
		return 0.0
	var bonus := 0.0
	if _tier[u.side] >= 1 and _is_demon(u):
		bonus += cast_damage_pct
	# 血祭杖：层数加成 60% × (真实件数 + 符文多算)；真的带两件且无符文时保持 120%。
	var staff_n := u.equips.count(BLOOD_STAFF_ID)
	if staff_n > 0:
		bonus += staff_damage_pct * float(staff_n + u.eqp_extra(BLOOD_STAFF_ID))
	return bonus


func skill_damage_bonus(_sim: BattleSim, u: BattleUnit) -> float:
	if u == null:
		return 0.0
	var bonus := 0.0
	if _tier[u.side] >= 1 and _is_demon(u):
		bonus += cast_damage_pct
	# 血祭杖：伤害 +60%（符文翻倍 +120%）；真的带两件时保持现状（不叠加更不高过翻倍）。
	if u.equips.count(BLOOD_STAFF_ID) > 0:
		var staff_mult := 2 if u.eqp_extra(BLOOD_STAFF_ID) > 0 else 1
		bonus += staff_damage_pct * float(staff_mult)
	if u.skill_id == SKILL_BLOOD_FLAME:
		bonus += BLOOD_FLAME_MISSING_PCT * float(_missing_steps(u))
	return bonus


func modify_basic_damage(_sim: BattleSim, attacker: BattleUnit, _target: BattleUnit, amount: int) -> int:
	if attacker == null or amount <= 0:
		return amount
	if attacker.equips.count(DEMON_TRANS_ID) > 0:
		return maxi(1, int(round(float(amount) * (1.0 + demon_trans_basic_pct))))
	return amount


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null:
		return false
	if u.skill_id == SKILL_BLOOD_FLAME:
		_cast_blood_flame(sim, u)
		return true
	if u.skill_id == SKILL_IMMOLATE:
		_cast_immolate(sim, u)
		return true
	return false


## 献血统一入口：直接扣 HP（最少留 1），不算受到攻击、不加法力/不给誓言/不触发援护/不计受伤。
func pay_blood(sim: BattleSim, u: BattleUnit, amount: int) -> int:
	if sim == null or u == null or not u.is_alive() or amount <= 0:
		return 0
	var actual := sim.loss_after_block(u, mini(amount, maxi(0, u.hp - 1)))
	if actual <= 0:
		return 0
	var was_low := u.hp * 2 < u.max_hp
	u.hp -= actual
	if not was_low and u.hp * 2 < u.max_hp:
		# 防止HumanRules骑士援护把这个血线误当成受击触发。
		u.set_meta("blood_no_knight_aid", true)
	_paid_total[u] = int(_paid_total.get(u, 0)) + actual
	for r: BattleRule in sim.rules.duplicate():
		r.on_pay_blood(sim, u, actual)
	sim._emit("on_pay_blood", {
		"units": sim.units, "unit": u, "owner": u,
		"amount": actual, "requested": amount,
	})
	_refresh_unit(sim, u)
	return actual


# ---------------------------------------------------------------------------
# 查询接口（测试）
# ---------------------------------------------------------------------------

func demon_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _tier[side]


func paid_total(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_paid_total.get(u, 0))


func paid_blood(sim: BattleSim, u: BattleUnit, amount: int) -> int:
	return pay_blood(sim, u, amount)


## 战斗结束清理动态攻速/攻击/吸血加成（让单位属性回到开战时）。
func clear_battle_effects(sim: BattleSim) -> void:
	for raw: Variant in _atk_bonus.keys():
		if raw is BattleUnit and int(_atk_bonus[raw]) != 0:
			_adjust(sim, raw as BattleUnit, {"atk": -int(_atk_bonus[raw])})
	for raw: Variant in _speed_factor.keys():
		if raw is BattleUnit and absf(float(_speed_factor[raw]) - 1.0) > 1e-9:
			_adjust(sim, raw as BattleUnit, {"atk_speed_mult": 1.0 / float(_speed_factor[raw])})
	for raw: Variant in _lifesteal_added.keys():
		if raw is BattleUnit:
			var u := raw as BattleUnit
			u.lifesteal = maxf(0.0, u.lifesteal - float(_lifesteal_added[raw]))
	_atk_bonus.clear()
	_speed_factor.clear()
	_lifesteal_added.clear()
	_atk_base.clear()


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_tier = [0, 0]
	_bloodmoon_used.clear()
	_paid_total.clear()
	_atk_base.clear()
	_atk_bonus.clear()
	_speed_factor.clear()
	_lifesteal_added.clear()


func _compute_tier(sim: BattleSim, side: int) -> void:
	var units: Array = []
	for u: BattleUnit in sim.units:
		if u != null and u.side == side:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[side])
	var count := int((counts["race"] as Dictionary).get(DEMON_RACE, {}).get("count", 0))
	var tier := 2 if count >= 4 else (1 if count >= 2 else 0)
	if force_demon_tier >= 0 and side == 0:
		tier = clampi(force_demon_tier, 0, 2)
	_tier[side] = tier


func _is_demon(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "race", DEMON_RACE, _chars_rows)


func _has_relic(side: int, relic_id: String) -> bool:
	if side < 0 or side >= _relics.size():
		return false
	return (_relics[side] as Array).has(relic_id)


func _missing_steps(u: BattleUnit) -> int:
	if u == null:
		return 0
	var max_hp := maxi(1, u.max_hp)
	var missing := maxi(0, max_hp - u.hp)
	return int(floor(float(missing * 10) / float(max_hp)))


func _apply_static_lifesteal(u: BattleUnit) -> void:
	if u == null:
		return
	var add := 0.0
	var swords := u.eqp_count(DRINK_BLOOD_SWORD_ID)
	if swords > 0:
		add += drink_blood_pct * float(swords)
	if u.side >= 0 and u.side < 2 and _tier[u.side] >= 2 and _is_demon(u):
		add += demon4_lifesteal_pct
	var cur := float(_lifesteal_added.get(u, 0.0))
	var delta := add - cur
	if absf(delta) <= 1e-12:
		return
	u.lifesteal = maxf(0.0, u.lifesteal + delta)
	if add > 1e-12:
		_lifesteal_added[u] = add
	else:
		_lifesteal_added.erase(u)


## 符文工坊：核心转移后同步开战一次性吸血（饮血剑翻倍部分补给新核心、旧核心收回）。
func on_core_changed(_sim: BattleSim, old_core: BattleUnit, new_core: BattleUnit) -> void:
	if old_core != null:
		_apply_static_lifesteal(old_core)
	if new_core != null:
		_apply_static_lifesteal(new_core)


func _refresh_unit(sim: BattleSim, u: BattleUnit) -> void:
	if sim == null or u == null or not u.is_alive():
		return
	var steps := _missing_steps(u)
	# 魔化战士·嗜血（被动）：每损失 10% 生命，攻击 +6%（按基础攻击，整数化）。
	if u.skill_id == SKILL_BLOODLUST:
		if not _atk_base.has(u):
			_atk_base[u] = u.start_atk if u.start_atk > 0 else u.atk
		var base_atk := int(_atk_base[u])
		var desired_atk := int(round(float(base_atk) * bloodlust_atk_pct * float(steps)))
		var applied_atk := int(_atk_bonus.get(u, 0))
		if desired_atk != applied_atk:
			_adjust(sim, u, {"atk": desired_atk - applied_atk})
			_atk_bonus[u] = desired_atk
	# 4 恶魔 + 猩红战靴：每损失 10% 生命，攻速 +4%（按当前速度比例修正，可精确回落）。
	var speed_pct := 0.0
	if _tier[u.side] >= 2 and _is_demon(u):
		speed_pct += demon4_speed_pct * float(steps)
	var boots := u.eqp_count(CRIMSON_BOOTS_ID)
	if boots > 0:
		speed_pct += boots_speed_pct * float(boots) * float(steps)
	var desired_factor := 1.0 / (1.0 + speed_pct)
	var applied_factor := float(_speed_factor.get(u, 1.0))
	if absf(desired_factor - applied_factor) > 1e-9:
		_adjust(sim, u, {"atk_speed_mult": desired_factor / applied_factor})
		if absf(desired_factor - 1.0) <= 1e-9:
			_speed_factor.erase(u)
		else:
			_speed_factor[u] = desired_factor
	# 血月石：每名恶魔每场首次低于 30% 生命时，回复 25% 最大生命。
	if _has_relic(u.side, RELIC_BLOOD_MOON) and _is_demon(u) \
			and not bool(_bloodmoon_used.get(u, false)) and u.hp * 10 < u.max_hp * 3:
		_bloodmoon_used[u] = true
		var heal_amount := maxi(1, int(round(float(u.max_hp) * BLOOD_MOON_HEAL_PCT)))
		sim.heal(u, u, heal_amount)


func _cast_blood_flame(sim: BattleSim, u: BattleUnit) -> void:
	var target := BattleSim.select_move_target(u, sim.units)
	if target == null:
		return
	var mult := sim.skill_damage_multiplier(u)
	var dmg := maxi(1, int(round(float(u.atk) * BLOOD_FLAME_ATK_MULT * mult)))
	sim.deal_skill_damage(u, target, dmg)


func _cast_immolate(sim: BattleSim, u: BattleUnit) -> void:
	var missing := maxi(0, u.max_hp - u.hp)
	var base := float(u.atk) * IMMOLATE_ATK_MULT + float(missing) * immolate_lost_pct
	var mult := sim.skill_damage_multiplier(u)
	var dmg := maxi(1, int(round(base * mult)))
	for e: BattleUnit in sim.units.duplicate():
		if e != null and e.can_be_hit() and e.side != u.side:
			sim.deal_skill_damage(u, e, dmg)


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
	if delta.has("max_hp"):
		var old_max := u.max_hp
		u.max_hp = maxi(1, u.max_hp + int(round(float(delta["max_hp"]))))
		if was_dead:
			u.hp = 0
		else:
			u.hp = clampi(u.hp + (u.max_hp - old_max), 0, u.max_hp)
