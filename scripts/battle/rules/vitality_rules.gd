class_name VitalityRules
extends BattleRule
## 叠生命系：常青盾、祈愿圣杯、巨像之心、守卫转附加伤害、巨熊化（巨熊战士）、巨人之血写回。

const EVERGREEN_ID := "EQP_025"
const CUP_ID := "EQP_024"
const GIANT_HEART_ID := "EQP_039"
const GUARD_TRANS_ID := "EQP_040"
const BEAR_SKILL := "SKL_016"
const RELIC_GIANT_BLOOD := "REL_005"

var evergreen_pct: float = 0.50
var cup_mana: int = 10
var giant_step_hp: int = 40
var giant_atk_per_step: int = 5
var guard_trans_hp_pct: float = 0.02
var bear_hp_pct: float = 0.50
var bear_atk_pct: float = 1.00
var bear_duration_ticks: int = 80

var _giant_bonus: Dictionary = {}
var _bear_active: Dictionary = {}
var _bear_until: Dictionary = {}
var _bear_delta_hp: Dictionary = {}
var _bear_delta_atk: Dictionary = {}


func on_battle_start(_sim: BattleSim) -> void:
	_giant_bonus.clear()
	_bear_active.clear()
	_bear_until.clear()
	_bear_delta_hp.clear()
	_bear_delta_atk.clear()


func on_tick(sim: BattleSim) -> void:
	for u: Variant in _bear_until.keys().duplicate():
		if u is BattleUnit and bool(_bear_active.get(u, false)) and sim.tick > int(_bear_until.get(u, 0)):
			_end_bear(sim, u as BattleUnit, true)
	_refresh_giants(sim)


func on_attack(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
	if attacker == null:
		return
	if attacker.equips.count(CUP_ID) > 0 and not attacker.no_mana_gain and attacker.max_mana > 0:
		attacker.mana = mini(attacker.max_mana, attacker.mana + cup_mana * attacker.equips.count(CUP_ID))


func on_heal(sim: BattleSim, _src: Variant, target: BattleUnit, amount: int, overflow: int) -> void:
	if target == null or not target.is_alive():
		return
	var shields := target.equips.count(EVERGREEN_ID)
	if shields <= 0:
		return
	var total_heal := amount + overflow
	if total_heal <= 0:
		return
	var gain := int(round(float(total_heal) * evergreen_pct * float(shields)))
	if gain > 0:
		sim.gain_max_hp(target, gain)
		_refresh_giants(sim)


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	if attacker == null or target == null:
		return
	var trans := attacker.equips.count(GUARD_TRANS_ID)
	if trans > 0 and target.is_alive():
		var dmg := maxi(1, int(round(float(attacker.max_hp) * guard_trans_hp_pct * float(trans))))
		sim.deal_damage(attacker, target, dmg)
	_refresh_giants(sim)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u != null and u.skill_id == BEAR_SKILL:
		_start_bear(sim, u)
		return true
	return false


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u == null:
		return
	if bool(_bear_active.get(u, false)):
		_end_bear(sim, u, false)
	_refresh_giants(sim)


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	if u == null:
		return
	if bool(_bear_active.get(u, false)):
		_end_bear(sim, u, false)
	_refresh_giants(sim)


## 战斗结束清理变身（让单位属性还原；快照已单独写回）。
func clear_battle_transforms(sim: BattleSim) -> void:
	for u: Variant in _bear_active.keys().duplicate():
		if u is BattleUnit and bool(_bear_active.get(u, false)):
			_end_bear(sim, u as BattleUnit, true)
	_bear_active.clear()
	_bear_until.clear()
	_bear_delta_hp.clear()
	_bear_delta_atk.clear()


func refresh(sim: BattleSim) -> void:
	_refresh_giants(sim)


func is_bear_active(u: BattleUnit) -> bool:
	return bool(_bear_active.get(u, false))


func bear_until(u: BattleUnit) -> int:
	return int(_bear_until.get(u, 0))


func giant_bonus(u: BattleUnit) -> int:
	return int(_giant_bonus.get(u, 0))


func _start_bear(sim: BattleSim, u: BattleUnit) -> void:
	if bool(_bear_active.get(u, false)):
		_bear_until[u] = sim.tick + bear_duration_ticks
		return
	var dhp := int(round(float(u.max_hp) * bear_hp_pct))
	var datk := int(round(float(u.atk) * bear_atk_pct))
	_bear_active[u] = true
	_bear_until[u] = sim.tick + bear_duration_ticks
	_bear_delta_hp[u] = dhp
	_bear_delta_atk[u] = datk
	u.no_mana_gain = true
	_adjust(sim, u, {"max_hp": dhp, "atk": datk})


func _end_bear(sim: BattleSim, u: BattleUnit, restore_hp: bool) -> void:
	if not bool(_bear_active.get(u, false)):
		return
	_bear_active.erase(u)
	_bear_until.erase(u)
	u.no_mana_gain = false
	var dhp := int(_bear_delta_hp.get(u, 0))
	var datk := int(_bear_delta_atk.get(u, 0))
	_bear_delta_hp.erase(u)
	_bear_delta_atk.erase(u)
	var old_hp := u.hp
	var delta := {}
	if dhp != 0:
		delta["max_hp"] = -dhp
	if datk != 0:
		delta["atk"] = -datk
	if not delta.is_empty():
		_adjust(sim, u, delta)
	if restore_hp and old_hp > 0 and u.hp > 0:
		u.hp = clampi(mini(old_hp, u.max_hp), 1, maxi(1, u.max_hp))
	elif old_hp <= 0:
		u.hp = 0


func _refresh_giants(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units.duplicate():
		if u == null:
			continue
		var cnt := u.equips.count(GIANT_HEART_ID)
		var desired := 0
		if cnt > 0 and u.start_max_hp > 0:
			var extra := maxi(0, u.max_hp - u.start_max_hp)
			desired = (extra / giant_step_hp) * giant_atk_per_step * cnt
		var applied := int(_giant_bonus.get(u, 0))
		if desired == applied:
			continue
		_giant_bonus[u] = desired
		_adjust(sim, u, {"atk": desired - applied})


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
	if delta.has("mana_regen"):
		u.mana_regen = maxf(0.0, u.mana_regen + float(delta["mana_regen"]))
	if delta.has("max_hp"):
		var old_max := u.max_hp
		u.max_hp = maxi(1, u.max_hp + int(round(float(delta["max_hp"]))))
		if was_dead:
			u.hp = 0
		else:
			u.hp = clampi(u.hp + (u.max_hp - old_max), 0, u.max_hp)


## 战后写回棋盘快照：战吼永久生命写 perm_hp；巨人之血按本场 stacked_hp 10% 写 perm_hp_relic（上限 300）。
static func write_back_snapshots(snapshots: Array, units: Array, has_giant_blood: bool) -> void:
	# 同名角色可能有多名：快照与单位同序，写过的不再匹配
	var used := {}
	for u: BattleUnit in units:
		if u == null or u.side != 0 or u.summoned:
			continue
		var snap: Dictionary = {}
		for i: int in snapshots.size():
			var s: Variant = snapshots[i]
			if not used.has(i) and s is Dictionary and str((s as Dictionary).get("id", "")) == u.id:
				snap = s as Dictionary
				used[i] = true
				break
		if snap.is_empty():
			continue
		snap["perm_hp"] = maxi(0, u.perm_hp)
		var old_relic := maxi(int(snap.get("perm_hp_relic", 0)), u.perm_hp_relic)
		if has_giant_blood:
			var add := int(floor(float(u.stacked_hp) * 0.10))
			old_relic = mini(300, old_relic + maxi(0, add))
		snap["perm_hp_relic"] = mini(300, old_relic)
