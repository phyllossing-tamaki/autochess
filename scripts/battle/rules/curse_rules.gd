class_name CurseRules
extends BattleRule
## 血契·诅咒（术士羁绊 + 蚀咒/瘟咒/引爆 + 蚀心杖/血咒契约/术士转/永劫王冠/干涸圣杯）。
## 双方通用；羁绊人数、种族转/职业转统一走 SynergyCalculator。

const WARLOCK_CLASS := "术士"
const CROWN_ID := "EQP_045"
const STAFF_HEART_ID := "EQP_026"
const CONTRACT_ID := "EQP_030"
const TRANSFORM_WARLOCK_ID := "EQP_032"
const RELIC_DRY_GRAIL := "REL_006"
const SKILL_ETCH := "SKL_018"
const SKILL_PLAGUE := "SKL_019"
const SKILL_EXPLODE := "SKL_022"

var base_max_stacks: int = 20
var tier3_max_stacks: int = 30
var growth_interval: int = 30
const DAMAGE_INTERVAL := 10
const UNLIMITED_STACKS := 1000000
var etch_by_star: Array = [3, 6, 20]
const PLAGUE_BASE := 3
var explode_per_stack: int = 4
var staff_every_attacks: int = 2
var warlock_hit_stacks: int = 2
var transfer_pct: float = 0.5
var etch_spread_radius: int = 2
var staff_curse: int = 3
const RELIC_DRY_GRAIL_CURSE := 2
var contract_step: int = 6
## 诅咒转给几名敌人；条款「连带责任」改为 2，只对我方生效。
var joint_targets: int = 1

var force_warlock_tier: int = -1  ## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1=2 档，2=3 档
var _chars_rows: Array = []
var _relics: Array = [[], []]
var _tier: Array[int] = [0, 0]
var _no_cap: Array[bool] = [false, false]

## BattleUnit -> int 层数；首次中诅咒的 tick；最后施加者。
var _curse: Dictionary = {}
var _start_tick: Dictionary = {}
var _last_applier: Dictionary = {}
var _contract_acc: Dictionary = {}
var _staff_attacks: Dictionary = {}
var _total_curse_damage: Array[int] = [0, 0]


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
			if u != null and u.side == s and u.equips.count(CROWN_ID) > 0:
				_no_cap[s] = true
	# 干涸圣杯：开战时所有敌人各附 2 层诅咒（无角色施加者）
	for s: int in [0, 1]:
		if not _has_relic(s, RELIC_DRY_GRAIL):
			continue
		for e: BattleUnit in sim.units:
			if e != null and e.side != s and e.is_alive():
				_add_curse(sim, e, RELIC_DRY_GRAIL_CURSE, null)


func on_spawn(_sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u != null and u.equips.count(CROWN_ID) > 0:
		_no_cap[u.side] = true


func on_revive(_sim: BattleSim, u: BattleUnit) -> void:
	if u != null:
		_remove_curse(u)


## 死亡（含分裂母体、将要复生）先处理 3 术士转移，再清空；不依赖规则顺序。
func on_death_pre(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u == null:
		return
	var stacks := int(_curse.get(u, 0))
	if stacks <= 0:
		return
	var owner_side := 1 - u.side
	if _tier[owner_side] >= 2:
		var raw_applier: Variant = _last_applier.get(u, null)
		var applier: BattleUnit = raw_applier as BattleUnit if raw_applier is BattleUnit else null
		var targets: Array[BattleUnit] = []
		for _i in joint_targets if owner_side == 0 else 1:
			var nxt := _nearest_same_side_enemy(sim, u, targets)
			if nxt == null:
				break
			targets.append(nxt)
		for t: BattleUnit in targets:
			_add_curse(sim, t, ceili(float(stacks) * transfer_pct), applier)
	_remove_curse(u)


func on_tick(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units.duplicate():
		if u == null or not u.is_alive():
			continue
		var stacks := int(_curse.get(u, 0))
		if stacks <= 0:
			continue
		var start := int(_start_tick.get(u, sim.tick))
		var age := sim.tick - start
		# 先结算本秒伤害，再处理每 3 秒增长（与设计稿手算时间线一致）。
		if age > 0 and age % DAMAGE_INTERVAL == 0:
			_settle_curse_damage(sim, u, stacks)
			if not u.is_alive():
				continue
			stacks = int(_curse.get(u, 0))
			if stacks <= 0:
				continue
		if age > 0 and age % growth_interval == 0:
			var owner_side := 1 - u.side
			var cap := max_stacks_for_side(owner_side)
			var add := int(ceil(float(stacks) * 0.5))
			_curse[u] = mini(cap, stacks + add)


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	if attacker == null or target == null:
		return
	if _tier[attacker.side] >= 1 and _is_warlock(attacker) and target.is_alive():
		_add_curse(sim, target, warlock_hit_stacks, attacker)
	# 蚀心杖：携带者每第 2 次普攻额外附 3 层（任意角色，不需术士羁绊）。
	# 多件不叠加；符文翻倍时每次附 6 层，仍是每第 2 下。
	if attacker.equips.count(STAFF_HEART_ID) > 0:
		var count := int(_staff_attacks.get(attacker, 0)) + 1
		_staff_attacks[attacker] = count
		if count % staff_every_attacks == 0 and target.is_alive():
			var layers := staff_curse * (2 if attacker.eqp_extra(STAFF_HEART_ID) > 0 else 1)
			_add_curse(sim, target, layers, attacker)


func modify_damage(_sim: BattleSim, src: Variant, target: BattleUnit, amount: int) -> int:
	# 注意：参数名以 _sim 传入，这里直接用 _sim 检查 in_sweep。
	if target == null or amount <= 0:
		return amount
	var src_unit: BattleUnit = src as BattleUnit if src is BattleUnit else null
	if src_unit == null:
		return amount
	var count := src_unit.equips.count(TRANSFORM_WARLOCK_ID)
	if count <= 0:
		return amount
	# 符文横扫不触发攻击方装备（术士转不加伤）。
	if _sim != null and _sim.in_sweep:
		return amount
	var stacks := get_curse(target)
	if stacks <= 0:
		return amount
	var bonus := 0.01 * float(stacks) * float(count)
	return maxi(1, int(round(float(amount) * (1.0 + bonus))))


func after_skill_hit(sim: BattleSim, caster: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	if caster == null or target == null or not target.is_alive():
		return
	if _tier[caster.side] >= 1 and _is_warlock(caster):
		_add_curse(sim, target, warlock_hit_stacks, caster)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null:
		return false
	match u.skill_id:
		SKILL_ETCH:
			_cast_etch(sim, u)
			return true
		SKILL_PLAGUE:
			_cast_plague(sim, u)
			return true
		SKILL_EXPLODE:
			_cast_explode(sim, u)
			return true
	return false


## 血咒契约：携带者每因献血实际失去 10 点生命，给所有敌人各附 1 层（余数保留）。
func on_pay_blood(sim: BattleSim, u: BattleUnit, amount: int) -> void:
	if u == null or amount <= 0 or u.equips.count(CONTRACT_ID) <= 0:
		return
	var acc := int(_contract_acc.get(u, 0)) + amount
	while acc >= contract_step:
		acc -= contract_step
		for e: BattleUnit in sim.units.duplicate():
			if e != null and e.can_be_hit() and e.side != u.side:
				_add_curse(sim, e, 1, u)
	_contract_acc[u] = acc


# ---------------------------------------------------------------------------
# 查询接口（B 阶段界面 / 测试）
# ---------------------------------------------------------------------------

func get_curse(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_curse.get(u, 0))


func get_last_applier(u: BattleUnit) -> BattleUnit:
	if u == null:
		return null
	var raw: Variant = _last_applier.get(u, null)
	return raw as BattleUnit if raw is BattleUnit else null


func warlock_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _tier[side]


func max_stacks_for_side(side: int) -> int:
	if side < 0 or side > 1:
		return base_max_stacks
	if _no_cap[side]:
		return UNLIMITED_STACKS
	if _tier[side] >= 2:
		return tier3_max_stacks
	return base_max_stacks


func total_curse_damage(side: int = 0) -> int:
	if side < 0 or side > 1:
		return 0
	return _total_curse_damage[side]


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_tier = [0, 0]
	_no_cap = [false, false]
	_curse.clear()
	_start_tick.clear()
	_last_applier.clear()
	_contract_acc.clear()
	_staff_attacks.clear()
	_total_curse_damage = [0, 0]


func _compute_tier(sim: BattleSim, side: int) -> void:
	var units: Array = []
	for u: BattleUnit in sim.units:
		if u != null and u.side == side:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[side])
	var count := int((counts["class"] as Dictionary).get(WARLOCK_CLASS, {}).get("count", 0))
	var tier := 2 if count >= 3 else (1 if count >= 2 else 0)
	if force_warlock_tier >= 0 and side == 0:
		tier = clampi(force_warlock_tier, 0, 2)
	_tier[side] = tier


func _is_warlock(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "class", WARLOCK_CLASS, _chars_rows)


func _has_relic(side: int, relic_id: String) -> bool:
	if side < 0 or side >= _relics.size():
		return false
	return (_relics[side] as Array).has(relic_id)


func _add_curse(sim: BattleSim, target: BattleUnit, amount: int, applier: BattleUnit) -> int:
	if target == null or not target.is_alive() or amount <= 0:
		return 0
	var owner_side := applier.side if applier != null else 1 - target.side
	var cap := max_stacks_for_side(owner_side)
	var current := int(_curse.get(target, 0))
	var updated := mini(cap, current + amount)
	var gained := updated - current
	if updated <= 0:
		return 0
	if current <= 0:
		_start_tick[target] = sim.tick
	_curse[target] = updated
	if applier != null:
		_last_applier[target] = applier
	elif current <= 0:
		_last_applier.erase(target)
	return gained


func _remove_curse(u: BattleUnit) -> void:
	_curse.erase(u)
	_start_tick.erase(u)
	_last_applier.erase(u)


func _nearest_same_side_enemy(sim: BattleSim, dead: BattleUnit, skip: Array[BattleUnit]) -> BattleUnit:
	var best: BattleUnit = null
	var best_d := 1 << 30
	var best_id := ""
	for e: BattleUnit in sim.units:
		if e == null or e == dead or skip.has(e) or not e.can_be_hit() or e.side != dead.side:
			continue
		var d := dead.distance_to(e)
		if best == null or d < best_d or (d == best_d and str(e.id) < best_id):
			best = e
			best_d = d
			best_id = str(e.id)
	return best


func _settle_curse_damage(sim: BattleSim, target: BattleUnit, stacks: int) -> int:
	var raw_applier: Variant = _last_applier.get(target, null)
	var applier: BattleUnit = raw_applier as BattleUnit if raw_applier is BattleUnit else null
	var dmg := stacks
	if applier != null:
		var count := applier.equips.count(TRANSFORM_WARLOCK_ID)
		if count > 0:
			dmg = maxi(1, int(round(float(stacks) * (1.0 + 0.01 * float(stacks) * float(count)))))
	var dealt := sim.deal_curse_damage(applier, target, dmg)
	if dealt > 0:
		var owner_side := applier.side if applier != null else 1 - target.side
		_total_curse_damage[owner_side] += dealt
	return dealt


func _cast_etch(sim: BattleSim, u: BattleUnit) -> void:
	var target := BattleSim.select_move_target(u, sim.units)
	if target == null:
		return
	var idx := clampi(maxi(1, u.star) - 1, 0, etch_by_star.size() - 1)
	var stacks := _chain_scaled_stacks(sim, u, _skill_stacks(sim, u, int(etch_by_star[idx])))
	var hits: Array = [target]
	# 三星蚀咒扩散到目标周围 2 格
	if u.star >= 3:
		for e: BattleUnit in sim.units:
			if e != null and e != target and e.can_be_hit() and e.side != u.side and target.distance_to(e) <= etch_spread_radius:
				hits.append(e)
	for e: BattleUnit in hits:
		_add_curse(sim, e, stacks, u)
		sim.notify_skill_hit(u, e)


func _skill_stacks(sim: BattleSim, u: BattleUnit, base: int) -> int:
	var bonus := 0.0
	for r: BattleRule in sim.rules:
		bonus += r.skill_curse_bonus(sim, u)
	return ceili(float(base) * (1.0 + bonus) - 0.001)


## 连放时蚀咒/瘟咒层数 × 0.6，向上取整，最少 1（正常施法原样返回）。
func _chain_scaled_stacks(sim: BattleSim, u: BattleUnit, base: int) -> int:
	var scale := sim.cast_scale(u)
	if absf(scale - 1.0) <= 1e-9:
		return base
	return maxi(1, ceili(float(base) * scale - 0.001))


func _cast_plague(sim: BattleSim, u: BattleUnit) -> void:
	var target := BattleSim.select_move_target(u, sim.units)
	if target == null:
		return
	var current := get_curse(target)
	var hit_targets: Array = []
	if current <= 0:
		_add_curse(sim, target, _chain_scaled_stacks(sim, u, _skill_stacks(sim, u, PLAGUE_BASE)), u)
	else:
		var copy := int(floor(float(current) * 0.5))
		if copy > 0:
			copy = _chain_scaled_stacks(sim, u, copy)
			for e: BattleUnit in sim.units.duplicate():
				if e == null or e == target or not e.can_be_hit() or e.side == u.side:
					continue
				if target.distance_to(e) <= 1:
					_add_curse(sim, e, copy, u)
					hit_targets.append(e)
	sim.notify_skill_hit(u, target)
	for e: BattleUnit in hit_targets:
		if e.is_alive():
			sim.notify_skill_hit(u, e)


func _cast_explode(sim: BattleSim, u: BattleUnit) -> void:
	var target: BattleUnit = null
	var best := 0
	for e: BattleUnit in sim.units:
		if e == null or e.side == u.side or not e.can_be_hit():
			continue
		var c := int(_curse.get(e, 0))
		if c > best:
			best = c
			target = e
	if target == null or best <= 0:
		return
	var base_damage := best * explode_per_stack
	var mult := sim.skill_damage_multiplier(u) * sim.cast_scale(u)
	var dmg := maxi(1, int(round(float(base_damage) * mult)))
	sim.deal_damage(u, target, dmg)
	if target.is_alive():
		var half := int(floor(float(best) * 0.5))
		if half > 0:
			_curse[target] = mini(half, max_stacks_for_side(1 - target.side))
		else:
			_remove_curse(target)
		sim.notify_skill_hit(u, target)
