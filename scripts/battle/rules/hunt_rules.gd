class_name HuntRules
extends BattleRule
## 狩猎（野兽 + 刺客）规则 v0.7：2/4/6 刺客、2/4 野兽、开战跳后排与锁定、斩杀、战利品、
## 角色技能（凿甲/贪食/厚皮/鹰眼/月印/扑杀/噩梦）、13 件装备、遗物猎人罗盘与条款悬赏。
## 双方通用；羁绊人数只在开战时用 SynergyCalculator.count_traits 算一次（含转职装备）。
## 角色判断一律走 skill_id；数值全部为 var，模拟/测试可覆盖。

const ASSASSIN_CLASS := "刺客"
const BEAST_RACE := "野兽"
const ASSASSIN_TIERS := [2, 4, 6]
const BEAST_TIERS := [2, 4]

const SKILL_ARMOR_BREAK := "SKL_030"   ## 凿甲（掘地矮人）
const SKILL_GLUTTONY := "SKL_031"      ## 贪食（狼）
const SKILL_THICK_HIDE := "SKL_032"    ## 厚皮（野猪）
const SKILL_EAGLE_EYE := "SKL_033"     ## 鹰眼（角鹰射手）
const SKILL_MOON_MARK := "SKL_034"     ## 月印（月影刺客）
const SKILL_POUNCE := "SKL_035"        ## 扑杀（影豹刺客）
const SKILL_NIGHTMARE := "SKL_036"     ## 噩梦（梦魇）

const EAGLE_CHARM_ID := "EQP_011"      ## 鹰眼护符
const PIERCING_CONE_ID := "EQP_012"    ## 穿心锥
const SOUL_BLADE_ID := "EQP_036"       ## 断魂刃
const HASTE_BOOTS_ID := "EQP_046"      ## 疾影靴
const CRIT_TOME_ID := "EQP_047"        ## 会心法典
const SKIN_KNIFE_ID := "EQP_048"       ## 剥皮刀
const EXECUTION_AXE_ID := "EQP_049"    ## 处决斧
const NIGHT_CLOAK_ID := "EQP_050"      ## 夜行斗篷
const HUNT_BOOTS_ID := "EQP_051"       ## 猎靴
const KING_FANG_ID := "EQP_052"        ## 猎王之牙
const ASSASSIN_TRANS_ID := "EQP_053"   ## 刺客转
const BEAST_TRANS_ID := "EQP_054"      ## 野兽转
const HUNT_CROWN_ID := "EQP_055"       ## 狩猎王冠

const RELIC_COMPASS_ID := "REL_010"    ## 猎人罗盘

## 测试强制档位（只作用于 side 0）：-1 自动。
## force_assassin_tier: 0 无 / 1 = 2 档 / 2 = 4 档 / 3 = 6 档
## force_beast_tier:    0 无 / 1 = 2 档 / 2 = 4 档
var force_assassin_tier: int = -1
var force_beast_tier: int = -1
## 可关掉某一方的全部狩猎规则。
var enabled: Array = [true, true]

## 跳跃与锁定。
var jump_tick: int = 1
## 在空中的拍数；0 = 当拍落地。
var air_ticks: int = 5
var jump_enabled: bool = true

## 刺客羁绊。
var assassin_atk_pct: float = 0.25
var assassin_crit_add: float = 0.25
var execute_line_4: float = 0.15
var execute_line_6: float = 0.25
var execute_cap: float = 0.35
var execute_boss_mult: float = 0.50
var execute_heal_pct: float = 0.20

## 野兽羁绊。
var beast_hp_pct: float = 0.25
var beast_atk_pct: float = 0.15
var loot_atk_pct: float = 0.08
var loot_heal_pct: float = 0.10
var loot_cap: int = 8

## 角色技能。
var thick_hide_pct: float = 0.30
var gluttony_atk_by_star: Array = [0.10, 0.12, 0.15]
var gluttony_heal_pct: float = 0.15
var eagle_hp_threshold: float = 0.50
var eagle_dmg_pct: float = 0.40
var moon_step_pct: float = 0.15
var moon_max_steps: int = 5
var pounce_mult: float = 2.0
var nightmare_atk_mult: float = 3.0
var nightmare_max_casts: int = 3
var armor_break_def: int = 2
var armor_break_max: int = 3

## 暴击装备。
var crit_base_mult: float = 1.5
var crit_cap: float = 1.0
var eagle_charm_crit: float = 0.20
var eagle_charm_mana: int = 10
var cone_crit_step: float = 0.10
var blade_crit: float = 0.20
var blade_crit_step: float = 0.10
var assassin_trans_crit_dmg: float = 0.30
var haste_speed_pct: float = 0.30
var haste_ticks: int = 30
var tome_crit_add: float = 0.10

## 狩猎装备。
var skin_knife_atk_pct: float = 0.12
var axe_execute_add: float = 0.10
var cloak_shield_pct: float = 0.25
var hunt_boots_speed_pct: float = 0.20
var fang_execute_add: float = 0.10
var fang_team_atk_pct: float = 0.15
var beast_trans_hp_pct: float = 0.08
var crown_basic_line: float = 0.20
var crown_assassin_add: float = 0.10
var compass_shield: int = 40

## 条款「悬赏」（默认关闭，只对我方生效）：每斩杀 1 名敌人 +5 金，每场最多 30 金；全队普攻斩杀线 +8%。
var bounty_enabled: bool = false
var bounty_per_execute: int = 5
var bounty_cap: int = 30
var bounty_execute_line: float = 0.08

var _chars_rows: Array = []
var _relics: Array = [[], []]
var _assassin_tier: Array[int] = [0, 0]
var _beast_tier: Array[int] = [0, 0]
var _crown_team: Array[bool] = [false, false]
## 暴击率原始值（战斗结束精确还原）。
var _orig_crit: Dictionary = {}
## 开战/生成时装备提供的暴击率（鹰眼护符/断魂刃；核心转移时按差值增减）。
var _equip_crit_added: Dictionary = {}
## 属性增量的实际变化量：unit -> {atk, max_hp, defense}
var _stat_delta: Dictionary = {}
## 攻速倍率效果：unit -> {key: factor}
var _speed_fx: Dictionary = {}
## 在空中的刺客 -> 落地的 tick
var _air_until: Dictionary = {}
var _first_crit: Dictionary = {}
var _pounce_ready: Dictionary = {}
var _armor_break: Dictionary = {}
var _haste_until: Dictionary = {}
var _moon_last: Dictionary = {}
var _moon_stacks: Dictionary = {}
## 每名有效敌人第一次真正倒下才结算一次。
var _counted: Dictionary = {}
var _executed: Dictionary = {}
var _loot_count: Array[int] = [0, 0]
var _battle_points: Array[int] = [0, 0]
var _bounty_gold: Array[int] = [0, 0]
var _bounty_paid: Dictionary = {}


func _init(p_rows: Dictionary = {}) -> void:
	_chars_rows = p_rows.get("characters", RuleData.table("characters"))


# ---------------------------------------------------------------------------
# 钩子
# ---------------------------------------------------------------------------

func on_battle_start(sim: BattleSim) -> void:
	_reset_state()
	for s: int in [0, 1]:
		if s < sim.relics_by_side.size() and sim.relics_by_side[s] is Array:
			_relics[s] = (sim.relics_by_side[s] as Array).duplicate()
	for u: BattleUnit in sim.units:
		if u == null:
			continue
		u.lock_target = null
		u.airborne = false
		u.extra_attack_ready = false
	_compute_tiers(sim)
	for u: BattleUnit in sim.units:
		if u == null or not _is_enabled(u.side) or u.is_token or u.summoned:
			continue
		if u.equips.count(HUNT_CROWN_ID) > 0:
			_crown_team[u.side] = true
	for u: BattleUnit in sim.units:
		if u == null or not _is_enabled(u.side) or u.is_token or u.summoned:
			continue
		# 野兽 2 档：生命 +25%（不含永久生命）与攻击 +15%。
		if _beast_tier[u.side] >= 1 and _is_beast(u):
			var perm := u.perm_hp + u.perm_hp_relic
			var base_hp := maxi(0, u.max_hp - perm)
			var hp_bonus := int(round(float(base_hp) * beast_hp_pct))
			var atk_bonus := int(round(float(u.atk) * beast_atk_pct))
			var delta := {}
			if hp_bonus != 0:
				delta["max_hp"] = hp_bonus
			if atk_bonus != 0:
				delta["atk"] = atk_bonus
			if not delta.is_empty():
				_apply_delta(sim, u, delta)
		# 刺客 2 档：刺客攻击 +25%、暴击率 +25%。
		if _assassin_tier[u.side] >= 1 and _is_assassin(u):
			var add_atk := int(round(float(u.atk) * assassin_atk_pct))
			if add_atk != 0:
				_apply_delta(sim, u, {"atk": add_atk})
			_add_crit_chance(u, assassin_crit_add)
		# 鹰眼护符（full）/ 断魂刃（part：只翻暴击率）：暴击率 +20%（按件相加）。
		var crit_add := _equip_crit_total(u)
		if crit_add > 0.0:
			_add_crit_chance(u, crit_add)
			_equip_crit_added[u] = float(_equip_crit_added.get(u, 0.0)) + crit_add
		if u.skill_id == SKILL_POUNCE:
			_pounce_ready[u] = true


func after_battle_start(sim: BattleSim) -> void:
	# 夜行斗篷：开战时得 25% 最大生命的护盾（按件相加）。
	for u: BattleUnit in sim.units:
		if u == null or not u.is_alive():
			continue
		if not _is_enabled(u.side):
			continue
		var copies := u.eqp_count(NIGHT_CLOAK_ID)
		if copies > 0:
			var amount := int(round(float(u.max_hp) * cloak_shield_pct * float(copies)))
			if amount > 0:
				u.shield += amount


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u == null or not _is_enabled(u.side):
		return
	var crit_add := _equip_crit_total(u)
	if crit_add > 0.0:
		_add_crit_chance(u, crit_add)
		_equip_crit_added[u] = float(_equip_crit_added.get(u, 0.0)) + crit_add
	if u.skill_id == SKILL_POUNCE:
		_pounce_ready[u] = true


func _equip_crit_total(u: BattleUnit) -> float:
	if u == null:
		return 0.0
	return eagle_charm_crit * float(u.eqp_count(EAGLE_CHARM_ID)) \
		+ blade_crit * float(u.eqp_count(SOUL_BLADE_ID))


## 符文工坊：核心转移后按差值补/收回鹰眼护符与断魂刃的暴击率加成。
func on_core_changed(_sim: BattleSim, old_core: BattleUnit, new_core: BattleUnit) -> void:
	for raw: Variant in [old_core, new_core]:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if not _is_enabled(u.side):
			continue
		var want := _equip_crit_total(u)
		var cur := float(_equip_crit_added.get(u, 0.0))
		var delta := want - cur
		if absf(delta) > 1e-12:
			_add_crit_chance(u, delta)
			_equip_crit_added[u] = want


func on_tick(sim: BattleSim) -> void:
	_process_haste(sim)
	_process_landings(sim)
	if jump_tick > 0 and sim.tick == jump_tick:
		_perform_jump_tick(sim)


func blocks_action(sim: BattleSim, u: BattleUnit) -> bool:
	return u.airborne or (sim.tick < jump_tick and is_jumper(u))


func override_crit(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> int:
	if attacker == null:
		return -1
	# 箭不算普攻：不吃掉落地必暴击，也不消耗。
	if sim != null and sim.in_arrow:
		return -1
	if _first_crit.has(attacker):
		_first_crit.erase(attacker)
		return 1
	return -1


func crit_damage_bonus(_sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> float:
	if attacker == null or not _is_enabled(attacker.side):
		return 0.0
	return _crit_damage_bonus(attacker)


func on_crit(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, is_basic: bool) -> void:
	if attacker == null or not _is_enabled(attacker.side):
		return
	if is_basic:
		# 穿心锥 / 断魂刃（part：只翻暴击率）：每次普攻暴击后本场暴击率 +10%（按件各加各的）。
		var cone_copies := attacker.eqp_count(PIERCING_CONE_ID)
		var blade_copies := attacker.eqp_count(SOUL_BLADE_ID)
		var inc := cone_crit_step * float(cone_copies) + blade_crit_step * float(blade_copies)
		if inc > 0.0:
			_add_crit_chance(attacker, inc)
		# 鹰眼护符：每次普攻暴击额外回 10 法力（遵守 no_mana_gain）。
		var charm_copies := attacker.eqp_count(EAGLE_CHARM_ID)
		if charm_copies > 0 and not attacker.no_mana_gain and attacker.max_mana > 0:
			var amount := eagle_charm_mana * charm_copies
			attacker.mana = mini(attacker.max_mana, attacker.mana + amount)
		# 疾影靴：普攻暴击后攻速 +30%，持续 3 秒，再次暴击刷新（不叠加）。
		var boot_copies := attacker.eqp_count(HASTE_BOOTS_ID)
		if boot_copies > 0 and attacker.is_alive():
			if not _haste_until.has(attacker):
				_set_speed_fx(sim, attacker, "haste", 1.0 / (1.0 + haste_speed_pct * float(boot_copies)))
			_haste_until[attacker] = sim.tick + haste_ticks
	# 凿甲：每次暴击让目标防御 -2，每个目标最多 3 次。
	if target != null and target.is_alive() and attacker.skill_id == SKILL_ARMOR_BREAK:
		var cur := int(_armor_break.get(target, 0))
		if cur < armor_break_max:
			_armor_break[target] = cur + 1
			_apply_delta(sim, target, {"defense": -armor_break_def})


func modify_basic_damage(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, amount: int) -> int:
	if attacker == null or target == null or amount <= 0:
		return amount
	if not _is_enabled(attacker.side):
		return amount
	var in_arrow := sim != null and sim.in_arrow
	var out := amount
	var pct := 0.0
	# 鹰眼：对生命低于 50% 的敌人普攻伤害 +40%（箭也生效）。
	if attacker.skill_id == SKILL_EAGLE_EYE and float(target.hp) < float(target.max_hp) * eagle_hp_threshold:
		pct += eagle_dmg_pct
	# 月印：连续攻击同一目标每次 +15%，最多 +75%；换目标清零（箭不改状态也不加伤）。
	if not in_arrow and attacker.skill_id == SKILL_MOON_MARK:
		if _moon_last.get(attacker) == target:
			var cur := mini(int(_moon_stacks.get(attacker, 0)) + 1, moon_max_steps)
			_moon_stacks[attacker] = cur
		else:
			_moon_last[attacker] = target
			_moon_stacks[attacker] = 0
		pct += moon_step_pct * float(int(_moon_stacks.get(attacker, 0)))
	if pct > 0.0:
		out = maxi(1, int(round(float(out) * (1.0 + pct))))
	# 扑杀：每次落地后的第一下普攻伤害翻倍（箭不改状态也不加伤）。
	if not in_arrow and attacker.skill_id == SKILL_POUNCE and bool(_pounce_ready.get(attacker, false)):
		_pounce_ready[attacker] = false
		out = maxi(1, int(round(float(out) * pounce_mult)))
	return out


func modify_damage(_sim: BattleSim, _src: Variant, target: BattleUnit, amount: int) -> int:
	if target == null or amount <= 0:
		return amount
	if not _is_enabled(target.side):
		return amount
	if target.skill_id == SKILL_THICK_HIDE and thick_hide_pct > 0.0:
		return maxi(1, int(round(float(amount) * (1.0 - thick_hide_pct))))
	return amount


func skill_cast_crit(sim: BattleSim, caster: BattleUnit) -> Dictionary:
	if caster == null or not _is_enabled(caster.side):
		return {}
	var tomes := caster.eqp_count(CRIT_TOME_ID)
	if tomes <= 0:
		return {}
	var chance := minf(crit_cap, _crit_chance(caster) + tome_crit_add * float(tomes))
	var crit := sim.rng.randf() < chance
	if not crit:
		return {"active": true, "crit": false, "mult": 1.0}
	var mult := crit_base_mult + _crit_damage_bonus(caster)
	return {"active": true, "crit": true, "mult": mult}


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null or not _is_enabled(u.side):
		return false
	if u.skill_id != SKILL_NIGHTMARE:
		return false
	for _i: int in nightmare_max_casts:
		var w := _weakest_enemy(sim, u.side)
		if w == null:
			break
		if not _is_taunted(u, sim.tick):
			_leap_toward(sim, u, w)
		var mult := sim.skill_damage_multiplier(u)
		var dmg := maxi(1, int(round(float(u.atk) * nightmare_atk_mult * mult)))
		sim.deal_skill_damage(u, w, dmg)
		if w.is_alive():
			_try_execute(sim, u, w, false)
		if w.is_alive():
			break
	return true


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	if attacker == null or target == null or not target.is_alive():
		return
	if not _is_enabled(attacker.side) or not attacker.is_alive():
		return
	_try_execute(sim, attacker, target, true)


func on_death(sim: BattleSim, u: BattleUnit, src: Variant) -> void:
	if u == null:
		return
	if _haste_until.has(u):
		_haste_until.erase(u)
		_remove_speed_fx(sim, u, "haste")
	var victim_side := u.side
	var killer_side := 1 - victim_side
	if not _is_enabled(killer_side):
		return
	if u.summoned or u.is_token:
		return
	if _counted.has(u):
		return
	_counted[u] = true
	# 积分簿（双方通用记录；由 RunState 按是否签下决定是否使用）。
	var pts := int(RunState.HUNT_POINTS_KILL)
	if u.footprint >= 2:
		pts = int(RunState.HUNT_POINTS_BOSS)
	elif _executed.has(u):
		pts = int(RunState.HUNT_POINTS_EXECUTE)
	_battle_points[killer_side] = int(_battle_points[killer_side]) + pts
	# 悬赏：每个有效敌人只付一次（斩杀）。
	if bounty_enabled and killer_side == 0 and _executed.has(u) and not _bounty_paid.has(u):
		_bounty_paid[u] = true
		_bounty_gold[killer_side] = mini(bounty_cap, int(_bounty_gold[killer_side]) + bounty_per_execute)
	# 野兽 4 档：战利品（所有野兽本场攻击 +8%、回复 10% 最大生命，最多 8 份）。
	if _beast_tier[killer_side] >= 2 and int(_loot_count[killer_side]) < loot_cap:
		_loot_count[killer_side] = int(_loot_count[killer_side]) + 1
		for b: BattleUnit in sim.units.duplicate():
			if b == null or b.side != killer_side or not b.is_alive() or not _is_beast(b):
				continue
			var base_atk := b.start_atk if b.start_atk > 0 else b.atk
			var add_atk := int(round(float(base_atk) * loot_atk_pct))
			if add_atk != 0:
				_apply_delta(sim, b, {"atk": add_atk})
			var heal_amt := int(round(float(b.max_hp) * loot_heal_pct))
			if heal_amt > 0:
				sim.heal(b, b, heal_amt)
	# 击杀者装备 / 技能。
	if src is BattleUnit:
		var k := src as BattleUnit
		if k.side == killer_side and k.is_alive() and _is_enabled(k.side):
			_apply_kill_effects(sim, k)


func clear_battle_effects(sim: BattleSim) -> void:
	if sim != null:
		for raw: Variant in _stat_delta.keys().duplicate():
			if not (raw is BattleUnit):
				continue
			var u := raw as BattleUnit
			var rec: Dictionary = _stat_delta[raw]
			var delta := {}
			if int(rec.get("atk", 0)) != 0:
				delta["atk"] = -int(rec["atk"])
			if int(rec.get("max_hp", 0)) != 0:
				delta["max_hp"] = -int(rec["max_hp"])
			if int(rec.get("defense", 0)) != 0:
				delta["defense"] = -int(rec["defense"])
			if not delta.is_empty():
				_raw_adjust(sim, u, delta)
		for raw2: Variant in _speed_fx.keys().duplicate():
			if not (raw2 is BattleUnit):
				continue
			var u2 := raw2 as BattleUnit
			var m: Dictionary = _speed_fx[raw2]
			for key: Variant in m.keys():
				var factor := float(m[key])
				if absf(factor - 1.0) > 1e-12:
					_raw_adjust(sim, u2, {"atk_speed_mult": 1.0 / factor})
		for raw3: Variant in _orig_crit.keys().duplicate():
			if raw3 is BattleUnit:
				(raw3 as BattleUnit).crit_chance = float(_orig_crit[raw3])
		for u3: BattleUnit in sim.units:
			if u3 != null:
				u3.lock_target = null
				u3.airborne = false
				u3.extra_attack_ready = false
	_stat_delta.clear()
	_speed_fx.clear()
	_orig_crit.clear()
	_equip_crit_added.clear()
	_air_until.clear()
	_first_crit.clear()
	_pounce_ready.clear()
	_armor_break.clear()
	_haste_until.clear()
	_moon_last.clear()
	_moon_stacks.clear()
	_counted.clear()
	_executed.clear()
	_bounty_paid.clear()


# ---------------------------------------------------------------------------
# 查询接口
# ---------------------------------------------------------------------------

func assassin_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _assassin_tier[side]


func beast_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _beast_tier[side]


func loot_count(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _loot_count[side]


func battle_points(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _battle_points[side]


func bounty_gold(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _bounty_gold[side]


func armor_break_stacks(target: BattleUnit) -> int:
	if target == null:
		return 0
	return int(_armor_break.get(target, 0))


func has_first_crit(u: BattleUnit) -> bool:
	return u != null and _first_crit.has(u)


func pounce_ready(u: BattleUnit) -> bool:
	return u != null and bool(_pounce_ready.get(u, false))


func is_jumper(u: BattleUnit) -> bool:
	if u == null or not u.is_alive() or u.is_token or u.summoned:
		return false
	if not _is_enabled(u.side) or not jump_enabled:
		return false
	if _assassin_tier[u.side] >= 1 and _is_assassin(u):
		return true
	return u.equips.count(HUNT_BOOTS_ID) > 0


func execute_line_for(u: BattleUnit, target: BattleUnit, is_basic: bool) -> float:
	return _execute_line(u, target, is_basic)


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_assassin_tier = [0, 0]
	_beast_tier = [0, 0]
	_crown_team = [false, false]
	_orig_crit.clear()
	_equip_crit_added.clear()
	_stat_delta.clear()
	_speed_fx.clear()
	_air_until.clear()
	_first_crit.clear()
	_pounce_ready.clear()
	_armor_break.clear()
	_haste_until.clear()
	_moon_last.clear()
	_moon_stacks.clear()
	_counted.clear()
	_executed.clear()
	_loot_count = [0, 0]
	_battle_points = [0, 0]
	_bounty_gold = [0, 0]
	_bounty_paid.clear()


func _is_enabled(side: int) -> bool:
	if side < 0 or side > 1 or side >= enabled.size():
		return false
	return bool(enabled[side])


func _compute_tiers(sim: BattleSim) -> void:
	_assassin_tier = [0, 0]
	_beast_tier = [0, 0]
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		var units: Array = []
		for u: BattleUnit in sim.units:
			if u != null and u.side == s:
				units.append(u)
		var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[s])
		var a_count := int((counts["class"] as Dictionary).get(ASSASSIN_CLASS, {}).get("count", 0))
		var a_tier := 0
		for i: int in ASSASSIN_TIERS.size():
			if a_count >= int(ASSASSIN_TIERS[i]):
				a_tier = i + 1
		if s == 0 and force_assassin_tier >= 0:
			a_tier = clampi(force_assassin_tier, 0, 3)
		_assassin_tier[s] = a_tier
		var b_count := int((counts["race"] as Dictionary).get(BEAST_RACE, {}).get("count", 0))
		var b_tier := 0
		for i: int in BEAST_TIERS.size():
			if b_count >= int(BEAST_TIERS[i]):
				b_tier = i + 1
		if s == 0 and force_beast_tier >= 0:
			b_tier = clampi(force_beast_tier, 0, 2)
		_beast_tier[s] = b_tier


func _is_assassin(u: BattleUnit) -> bool:
	if u == null or u.is_token:
		return false
	return SynergyCalculator.unit_has_trait(u, "class", ASSASSIN_CLASS, _chars_rows)


func _is_beast(u: BattleUnit) -> bool:
	if u == null or u.is_token:
		return false
	return SynergyCalculator.unit_has_trait(u, "race", BEAST_RACE, _chars_rows)


func _has_relic(side: int, relic_id: String) -> bool:
	if side < 0 or side >= _relics.size():
		return false
	return (_relics[side] as Array).has(relic_id)


func _crit_chance(u: BattleUnit) -> float:
	if u == null:
		return 0.0
	var base := u.crit_chance if u.crit_chance >= 0.0 else BattleSim.CRIT_CHANCE
	return clampf(base, 0.0, crit_cap)


func _add_crit_chance(u: BattleUnit, amount: float) -> void:
	if u == null or amount == 0.0:
		return
	var cur := _crit_chance(u)
	var nxt := minf(crit_cap, cur + amount)
	if absf(nxt - cur) <= 1e-12 and u.crit_chance >= 0.0:
		return
	if not _orig_crit.has(u):
		_orig_crit[u] = u.crit_chance
	u.crit_chance = nxt


func _crit_damage_bonus(attacker: BattleUnit) -> float:
	if attacker == null:
		return 0.0
	var bonus := 0.0
	# 断魂刃（part）：暴击伤害按真实件数，不随符文翻倍。
	var blades := attacker.equips.count(SOUL_BLADE_ID)
	if blades > 0:
		# 断魂刃：暴击伤害额外增加，数值等于当前（封顶后的）暴击率。
		bonus += _crit_chance(attacker) * float(blades)
	var trans := attacker.equips.count(ASSASSIN_TRANS_ID)
	if trans > 0:
		bonus += assassin_trans_crit_dmg * float(trans)
	return bonus


func _active_taunt(u: BattleUnit, tick: int) -> bool:
	if u == null:
		return false
	var t := u.taunt_target
	return t != null and t.is_alive() and t.side != u.side and tick <= u.taunt_until


func _is_taunted(u: BattleUnit, tick: int) -> bool:
	return _active_taunt(u, tick)


func _process_haste(sim: BattleSim) -> void:
	for raw: Variant in _haste_until.keys().duplicate():
		if not (raw is BattleUnit):
			_haste_until.erase(raw)
			continue
		var u := raw as BattleUnit
		if sim.tick > int(_haste_until.get(u, 0)) or not u.is_alive():
			_haste_until.erase(u)
			_remove_speed_fx(sim, u, "haste")


func _set_speed_fx(sim: BattleSim, u: BattleUnit, key: String, factor: float) -> void:
	if u == null:
		return
	var m: Dictionary = _speed_fx.get(u, {})
	var old := float(m.get(key, 1.0))
	if absf(factor - old) <= 1e-12:
		return
	_raw_adjust(sim, u, {"atk_speed_mult": factor / old})
	if absf(factor - 1.0) <= 1e-12:
		m.erase(key)
	else:
		m[key] = factor
	if m.is_empty():
		_speed_fx.erase(u)
	else:
		_speed_fx[u] = m


func _remove_speed_fx(sim: BattleSim, u: BattleUnit, key: String) -> void:
	if u == null or not _speed_fx.has(u):
		return
	var m: Dictionary = _speed_fx[u]
	if not m.has(key):
		return
	var old := float(m[key])
	if absf(old - 1.0) > 1e-12:
		_raw_adjust(sim, u, {"atk_speed_mult": 1.0 / old})
	m.erase(key)
	if m.is_empty():
		_speed_fx.erase(u)
	else:
		_speed_fx[u] = m


func _apply_delta(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
	if u == null or delta.is_empty():
		return
	var atk_before := u.atk
	var hp_before := u.max_hp
	var def_before := u.defense
	_raw_adjust(sim, u, delta)
	var rec: Dictionary = _stat_delta.get(u, {})
	if u.atk != atk_before:
		rec["atk"] = int(rec.get("atk", 0)) + (u.atk - atk_before)
	if u.max_hp != hp_before:
		rec["max_hp"] = int(rec.get("max_hp", 0)) + (u.max_hp - hp_before)
	if u.defense != def_before:
		rec["defense"] = int(rec.get("defense", 0)) + (u.defense - def_before)
	if not rec.is_empty():
		_stat_delta[u] = rec


func _raw_adjust(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
	if u == null or delta.is_empty():
		return
	if sim != null and sim.resolver != null:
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


func _perform_jump_tick(sim: BattleSim) -> void:
	var eligible: Array = []
	for u: BattleUnit in sim.units.duplicate():
		if is_jumper(u) and not _is_taunted(u, sim.tick):
			eligible.append(u)
	if eligible.is_empty():
		return
	var jumper_sides := {}
	for u: BattleUnit in eligible:
		jumper_sides[u.side] = true
	# 先给双方（有跳跃者的一方对应的敌人）都算完锁定，再跳。
	for s: int in [0, 1]:
		if not jumper_sides.has(s):
			continue
		var enemy_side := 1 - s
		for e: BattleUnit in sim.units.duplicate():
			if e == null or e.side != enemy_side or not e.is_alive():
				continue
			if _active_taunt(e, sim.tick):
				continue
			var target: BattleUnit = BattleSim.select_attack_target(e, sim.units)
			if target == null:
				target = BattleSim.select_move_target(e, sim.units)
			if target == null:
				continue
			if is_jumper(target):
				continue
			e.lock_target = target
	var width := sim.bounds.size.x if sim.bounds.size.x > 0 else 8
	eligible.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		var fa := a.x if a.side == 0 else (width - 1 - a.x)
		var fb := b.x if b.side == 0 else (width - 1 - b.x)
		if fa != fb:
			return fa > fb
		if a.y != b.y:
			return a.y < b.y
		if a.side != b.side:
			return a.side < b.side
		if a.x != b.x:
			return a.x < b.x
		if str(a.id) != str(b.id):
			return str(a.id) < str(b.id)
		return a.get_instance_id() < b.get_instance_id()
	)
	for u: BattleUnit in eligible:
		if u != null and u.is_alive():
			_dive(sim, u)


func _dive(sim: BattleSim, u: BattleUnit) -> void:
	var targets: Array = []
	for e: BattleUnit in sim.units:
		if e != null and e.side != u.side and e.is_alive():
			targets.append(e)
	# 先挑还在地上的；对面全在空中时才跳到他们的落点旁边。
	targets.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		if a.airborne != b.airborne:
			return b.airborne
		return _dive_target_before(a, b, u.side)
	)
	for t: BattleUnit in targets:
		if u.distance_to(t) <= 1:
			_first_crit[u] = true
			_apply_landing_fx(sim, u)
			return
		var cell := _landing_cell(sim, u, t)
		if cell.x < 0:
			continue
		# 先占住落点，再在空中停 air_ticks 拍。
		u.x = cell.x
		u.y = cell.y
		if air_ticks <= 0:
			_touch_down(sim, u)
			return
		u.airborne = true
		_air_until[u] = sim.tick + air_ticks
		return
	# 落不了地的刺客也保留落地首击暴击。
	_first_crit[u] = true


func _process_landings(sim: BattleSim) -> void:
	for u: BattleUnit in _air_until.keys():
		if sim.tick >= int(_air_until[u]):
			_air_until.erase(u)
			_touch_down(sim, u)


func _touch_down(sim: BattleSim, u: BattleUnit) -> void:
	u.airborne = false
	u.jump_seq += 1
	_first_crit[u] = true
	_notify_on_move(sim, u)
	if u.is_alive():
		_apply_landing_fx(sim, u)


func _dive_target_before(a: BattleUnit, b: BattleUnit, side: int) -> bool:
	if a.x != b.x:
		return a.x > b.x if side == 0 else a.x < b.x
	if a.hp != b.hp:
		return a.hp < b.hp
	if a.y != b.y:
		return a.y < b.y
	if str(a.id) != str(b.id):
		return str(a.id) < str(b.id)
	return a.get_instance_id() < b.get_instance_id()


func _landing_cell(sim: BattleSim, u: BattleUnit, target: BattleUnit) -> Vector2i:
	if sim == null or u == null or target == null:
		return Vector2i(-1, -1)
	var bounds := sim.bounds
	var minx := bounds.position.x if bounds.size.x > 0 else 0
	var maxx := bounds.end.x - 1 if bounds.size.x > 0 else 7
	var miny := bounds.position.y if bounds.size.y > 0 else 0
	var maxy := bounds.end.y - 1 if bounds.size.y > 0 else 3
	var xs: Array[int] = []
	if u.side == 0:
		for x in range(maxx, minx - 1, -1):
			xs.append(x)
	else:
		for x in range(minx, maxx + 1):
			xs.append(x)
	var target_rect := target.cell_rect()
	for x: int in xs:
		for y in range(miny, maxy + 1):
			var r := Rect2i(x, y, u.footprint, u.footprint)
			if BattleUnit.rect_distance(r, target_rect) != 1:
				continue
			if sim.can_occupy(u, x, y):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _apply_landing_fx(sim: BattleSim, u: BattleUnit) -> void:
	# 猎靴：只翻落地攻速，跳跃资格仍按真实件数。
	var boots := u.eqp_count(HUNT_BOOTS_ID)
	if boots > 0:
		_set_speed_fx(sim, u, "boots", 1.0 / (1.0 + hunt_boots_speed_pct * float(boots)))
	if _has_relic(u.side, RELIC_COMPASS_ID) and compass_shield > 0:
		u.shield += compass_shield


func _leap_toward(sim: BattleSim, u: BattleUnit, target: BattleUnit) -> bool:
	if sim == null or u == null or target == null or not u.is_alive() or not target.is_alive():
		return false
	if _is_taunted(u, sim.tick):
		return false
	if u.distance_to(target) <= 1:
		return true
	var cell := _landing_cell(sim, u, target)
	if cell.x < 0:
		return false
	u.x = cell.x
	u.y = cell.y
	u.jump_seq += 1
	_notify_on_move(sim, u)
	return true


func _notify_on_move(sim: BattleSim, u: BattleUnit) -> void:
	for r: BattleRule in sim.rules.duplicate():
		r.on_move(sim, u)


func _execute_line(u: BattleUnit, target: BattleUnit, is_basic: bool) -> float:
	if u == null:
		return 0.0
	var line := 0.0
	if _is_assassin(u):
		if _assassin_tier[u.side] >= 3:
			line += execute_line_6
		elif _assassin_tier[u.side] >= 2:
			line += execute_line_4
	if is_basic:
		# 处决斧（full）：斩杀线 +10% 按 eqp_count，总上限 execute_cap 35% 不变。
		line += axe_execute_add * float(u.eqp_count(EXECUTION_AXE_ID))
		if bounty_enabled and u.side == 0 and _is_enabled(u.side):
			line += bounty_execute_line
	# 猎王之牙（part）：只翻斩杀线；总上限 35% 不变。
	line += fang_execute_add * float(u.eqp_count(KING_FANG_ID))
	if _crown_team[u.side]:
		if line > 0.0:
			line += crown_assassin_add
		elif is_basic:
			line = crown_basic_line
	if line <= 0.0:
		return 0.0
	line = minf(line, execute_cap)
	if target != null and target.footprint >= 2:
		line *= execute_boss_mult
	return line


func _try_execute(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, is_basic: bool) -> bool:
	if sim == null or attacker == null or target == null or not target.can_be_hit():
		return false
	if not _is_enabled(attacker.side):
		return false
	var line := _execute_line(attacker, target, is_basic)
	if line <= 0.0:
		return false
	if float(target.hp + target.shield) > float(target.max_hp) * line + 1e-9:
		return false
	_executed[target] = true
	sim.execute_unit(attacker, target)
	if _assassin_tier[attacker.side] >= 3 and _is_assassin(attacker) and attacker.is_alive():
		var heal_amt := int(round(float(attacker.max_hp) * execute_heal_pct))
		if heal_amt > 0:
			sim.heal(attacker, attacker, heal_amt)
	return true


func _weakest_enemy(sim: BattleSim, side: int) -> BattleUnit:
	var best: BattleUnit = null
	var best_ratio := INF
	var best_hp := 1 << 30
	var best_id := ""
	for e: BattleUnit in sim.units:
		if e == null or e.side == side or not e.can_be_hit():
			continue
		var ratio := float(e.hp) / float(maxi(1, e.max_hp))
		var take := false
		if best == null:
			take = true
		elif ratio < best_ratio - 1e-12:
			take = true
		elif absf(ratio - best_ratio) <= 1e-12:
			if e.hp < best_hp:
				take = true
			elif e.hp == best_hp and str(e.id) < best_id:
				take = true
		if take:
			best = e
			best_ratio = ratio
			best_hp = e.hp
			best_id = str(e.id)
	return best


func _apply_kill_effects(sim: BattleSim, k: BattleUnit) -> void:
	if k.skill_id == SKILL_GLUTTONY:
		var idx := clampi(maxi(1, k.star) - 1, 0, gluttony_atk_by_star.size() - 1)
		var base_atk := k.start_atk if k.start_atk > 0 else k.atk
		var add := int(round(float(base_atk) * float(gluttony_atk_by_star[idx])))
		if add != 0:
			_apply_delta(sim, k, {"atk": add})
		var heal_amt := int(round(float(k.max_hp) * gluttony_heal_pct))
		if heal_amt > 0:
			sim.heal(k, k, heal_amt)
	# 横扫击杀不触发剥皮刀、夜行斗篷、猎王之牙、野兽转（角色技能与羁绊战利品照常）。
	if sim != null and sim.in_sweep:
		return
	# 剥皮刀（full）：每次击杀攻击 +12% 按 eqp_count。
	var knives := k.eqp_count(SKIN_KNIFE_ID)
	if knives > 0:
		var base_atk2 := k.start_atk if k.start_atk > 0 else k.atk
		var add2 := int(round(float(base_atk2) * skin_knife_atk_pct * float(knives)))
		if add2 != 0:
			_apply_delta(sim, k, {"atk": add2})
	# 野兽转（none）：不翻倍，按真实件数。
	var beast_trans := k.equips.count(BEAST_TRANS_ID)
	if beast_trans > 0:
		var base_hp := k.start_max_hp if k.start_max_hp > 0 else k.max_hp
		var add_hp := int(round(float(base_hp) * beast_trans_hp_pct * float(beast_trans)))
		if add_hp != 0:
			_apply_delta(sim, k, {"max_hp": add_hp})
	# 夜行斗篷（full）：击杀护盾 +25% 按 eqp_count。
	var cloaks := k.eqp_count(NIGHT_CLOAK_ID)
	if cloaks > 0:
		var sh := int(round(float(k.max_hp) * cloak_shield_pct * float(cloaks)))
		if sh > 0:
			k.shield += sh
	# 猎王之牙（part）：只翻斩杀线，击杀全队攻击 +15% 与再打一下不翻倍（按真实件数）。
	var fangs := k.equips.count(KING_FANG_ID)
	if fangs > 0:
		for a: BattleUnit in sim.units.duplicate():
			if a == null or a.side != k.side or not a.is_alive():
				continue
			var base_atk3 := a.start_atk if a.start_atk > 0 else a.atk
			var add3 := int(round(float(base_atk3) * fang_team_atk_pct * float(fangs)))
			if add3 != 0:
				_apply_delta(sim, a, {"atk": add3})
		k.extra_attack_ready = true
	if k.skill_id == SKILL_POUNCE:
		_pounce_ready[k] = true
		var w := _weakest_enemy(sim, k.side)
		if w != null:
			_leap_toward(sim, k, w)
