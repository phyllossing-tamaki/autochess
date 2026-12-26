class_name OathRules
extends BattleRule
## 守誓（守卫羁绊）规则 v0.4：2/4 档生命、承担 30%、誓言反击、战吼、装备与王冠、殉誓徽免赔额。
## 双方通用；羁绊人数统一走 SynergyCalculator。

const SKL_WARCRY := "SKL_017"
const SKL_PALADIN := "SKL_012"
const SHIELD_ID := "EQP_019"
const SWORD_ID := "EQP_020"
const BOOTS_ID := "EQP_021"
const LEGEND_ID := "EQP_038"
const CROWN_ID := "EQP_044"
const RELIC_MARTYR := "REL_004"

var force_guard_tier: int = -1       ## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1 = 2 档，2 = 4 档
var guard_hp_pct_tier2: float = 0.25
var guard_hp_pct_tier4: float = 0.25
var share_pct: float = 0.30
var oath_line_pct: float = 0.40
var counter_mult: float = 0.25
var counter_radius: int = 1
var boots_range_bonus: int = 1
var taunt_radius: int = 2
var taunt_ticks: int = 20
var war_cry_gain_by_star: Array = [2, 4, 10]
var war_cry_max_per_battle: int = 5
var shield_start_oath_pct: float = 0.50
var sword_vuln_pct: float = 0.15
var sword_vuln_ticks: int = 30
var legend_heal_pct: float = 0.08
var crown_mult: float = 2.0           ## 守誓王冠：伤害翻倍（相对正常反击倍率）
var paladin_mana_on_counter: int = 30
var deductible_enabled: bool = false
var deductible_amount: int = 15

var _chars_rows: Array = []
var _guard_tier: Array[int] = [0, 0]
var _crown_team: Array[bool] = [false, false]
var _relics: Array = [[], []]
var _oath: Dictionary = {}
var _crown_used: Dictionary = {}
var _deductible_left: Dictionary = {}
var _warcry_uses: Dictionary = {}
var _warcry_gain: Dictionary = {}
var _death_release_block: Dictionary = {}
var _first_death_tick: Dictionary = {}
var _initial_shield_count: Dictionary = {}

var _counter_counts: Dictionary = {}
var _first_counter_tick: Dictionary = {}
var _counter_damage: Dictionary = {}
var _total_releases: int = 0

var _internal_damage: int = 0
var _in_modify: int = 0
var _in_share_pass: bool = false
var _release_depth: int = 0
var _max_internal_damage_seen: int = 0
var _max_release_depth_seen: int = 0


func _init(p_rows: Dictionary = {}) -> void:
	_chars_rows = p_rows.get("characters", RuleData.table("characters"))


func on_battle_start(sim: BattleSim) -> void:
	_reset_state()
	_relics = [[], []]
	for s: int in [0, 1]:
		if s < sim.relics_by_side.size() and sim.relics_by_side[s] is Array:
			_relics[s] = (sim.relics_by_side[s] as Array).duplicate()
	for u: BattleUnit in sim.units:
		if u != null:
			u.taunt_target = null
			u.taunt_until = 0
	for s: int in [0, 1]:
		_compute_guard_tier(sim, s)
	for s: int in [0, 1]:
		var crown := false
		for u: BattleUnit in sim.units:
			if u != null and u.side == s and u.equips.count(CROWN_ID) > 0:
				crown = true
		_crown_team[s] = crown
	for s: int in [0, 1]:
		for u: BattleUnit in sim.units:
			if u == null or u.side != s:
				continue
			_apply_guard_hp(sim, u, false)
			_oath[u] = 0
			_crown_used[u] = false
			_warcry_uses[u] = 0
			_warcry_gain[u] = 0
			if deductible_enabled:
				_deductible_left[u] = deductible_amount
	# 承誓盾：开战自带一半誓言（需 4 守卫）
	for u: BattleUnit in sim.units:
		if u == null or not _active(u.side) or _guard_tier[u.side] < 2:
			continue
		if not _is_guard(u):
			continue
		var cnt := u.equips.count(SHIELD_ID)
		if cnt <= 0:
			continue
		var line := int(ceil(float(u.max_hp) * oath_line_pct))
		var add := int(ceil(float(line) * shield_start_oath_pct)) * cnt
		_oath[u] = mini(line - 1, int(_oath.get(u, 0)) + maxi(0, add))


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u == null or not _active(u.side):
		return
	_apply_guard_hp(sim, u, true)
	_oath[u] = 0
	_crown_used[u] = false
	_warcry_uses[u] = 0
	_warcry_gain[u] = 0


func before_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> bool:
	if u == null:
		return false
	if u.skill_id == "SKL_002":
		# 分裂不算阵亡：不放出剩余誓言，母体誓言清零
		_oath[u] = 0
		_first_death_tick[u] = sim.tick
		return false
	return false


func on_death(sim: BattleSim, u: BattleUnit, src: Variant) -> void:
	if u == null or not _active(u.side):
		return
	if not _first_death_tick.has(u):
		_first_death_tick[u] = sim.tick
	if bool(_crown_used.get(u, false)):
		pass
	var reviving := u.revives_left > 0 or sim.will_return(u)
	if reviving:
		_oath[u] = 0
		_death_release_block.erase(u)
		return
	var block := bool(_death_release_block.get(u, false))
	_death_release_block.erase(u)
	var remaining := int(_oath.get(u, 0))
	_oath[u] = 0
	if block or remaining <= 0:
		return
	if _has_relic(u.side, RELIC_MARTYR) and _is_guard(u) and _guard_tier[u.side] >= 2:
		_release(sim, src, u, "relic", false, remaining, 1.0)


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	if u == null:
		return
	_oath[u] = 0
	_death_release_block.erase(u)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null or u.skill_id != SKL_WARCRY:
		return false
	var uses := int(_warcry_uses.get(u, 0))
	if uses < war_cry_max_per_battle:
		_warcry_uses[u] = uses + 1
		var star_idx := clampi(maxi(1, u.star) - 1, 0, war_cry_gain_by_star.size() - 1)
		var gain := int(war_cry_gain_by_star[star_idx])
		if gain > 0:
			u.perm_hp += gain
			_warcry_gain[u] = int(_warcry_gain.get(u, 0)) + gain
			_adjust(sim, u, {"max_hp": gain})
			sim._emit("on_max_hp_gain", {"units": sim.units, "unit": u, "amount": gain, "source": "warcry"})
		# 嘲讽周围 2 格敌人 2 秒
		for e: BattleUnit in sim.units:
			if e == null or not e.is_alive() or e.side == u.side:
				continue
			if u.distance_to(e) <= taunt_radius:
				e.taunt_target = u
				e.taunt_until = sim.tick + taunt_ticks
	return true


func modify_damage(sim: BattleSim, src: Variant, target: BattleUnit, amount: int) -> int:
	if target == null or amount <= 0:
		return amount
	if _internal_damage > 0:
		return amount
	var src_unit: BattleUnit = src as BattleUnit if src is BattleUnit else null
	var out := amount
	# 单独挂 OathRules（无 HumanRules）时，回誓剑易伤由本规则叠加
	if not _has_human_rule(sim) and src_unit != null:
		if target.has_meta("oath_vuln_until"):
			if int(target.get_meta("oath_vuln_side", -1)) == src_unit.side and sim.tick <= int(target.get_meta("oath_vuln_until", -1)):
				out = maxi(1, int(round(float(out) * (1.0 + sword_vuln_pct))))
	if not _active(target.side):
		return out
	if src_unit == null or src_unit.side == target.side:
		return out
	assert(_in_modify < 8, "OathRules.modify_damage 嵌套过深（承担再承担 / 反击引发反击）")
	_in_modify += 1
	var result := _modify_active(sim, src_unit, target, out)
	_in_modify -= 1
	return result


func _modify_active(sim: BattleSim, src: BattleUnit, target: BattleUnit, amount: int) -> int:
	var out := amount
	# 免赔额
	if deductible_enabled:
		var left := int(_deductible_left.get(target, 0))
		if left > 0:
			var absorbed := mini(left, out)
			_deductible_left[target] = left - absorbed
			out -= absorbed
			if out <= 0:
				return 0
	# 承担：4 守卫档，其他守卫（不含自己）均摊 30%
	var coverers := _collect_coverers(sim, target)
	var shares: Array = []
	var total_share := 0
	if not coverers.is_empty() and out > 0:
		assert(not _in_share_pass, "OathRules 承担结算重入")
		_in_share_pass = true
		var n := coverers.size()
		var avail := out
		for b: BattleUnit in coverers:
			var share := int(ceil(float(out) * share_pct / float(n) - 1e-9))
			share = maxi(0, mini(avail, share))
			if share > 0:
				shares.append([b, share])
				total_share += share
				avail -= share
		_in_share_pass = false
	var target_remaining := maxi(0, out - total_share)
	var target_is_oath_guard := int(_guard_tier[target.side]) >= 2 and _is_guard(target)
	var target_should_die := false
	var crown_triggered := false
	if target_is_oath_guard:
		# 先结算目标本份扣血（含王冠锁血），再计誓言/反击/回血，最后承担者份额
		if target_remaining > 0 and target.is_alive():
			var shield_absorb := mini(target.shield, target_remaining)
			var after_shield := target_remaining - shield_absorb
			var lethal := after_shield >= target.hp
			if lethal and _can_crown(target):
				crown_triggered = true
				var allowed_loss := maxi(0, target.hp - 1)
				target_remaining = mini(target_remaining, shield_absorb + allowed_loss)
			var hp_before := target.hp
			var dealt := target.take_damage(target_remaining)
			var actual_loss := hp_before - target.hp
			src.damage_dealt += dealt
			target.damage_taken += dealt
			sim._emit("on_damage_dealt", {
				"units": sim.units, "owner": src, "attacker": src,
				"target": target, "amount": dealt,
			})
			sim._emit("on_hurt", {
				"units": sim.units, "owner": target, "attacker": src,
				"target": target, "amount": dealt,
			})
			if src.lifesteal > 0.0 and src.is_alive() and dealt > 0:
				sim.heal(src, src, maxi(1, int(round(float(dealt) * src.lifesteal))))
			if actual_loss > 0:
				_oath[target] = int(_oath.get(target, 0)) + actual_loss
			if crown_triggered:
				_crown_used[target] = true
				var oath_now := int(_oath.get(target, 0))
				_oath[target] = 0
				_release(sim, src, target, "crown", true, oath_now, crown_mult)
			elif target.hp <= 0:
				target_should_die = true
				if int(_oath.get(target, 0)) >= _line_for(target):
					_release(sim, src, target, "full", false, int(_oath.get(target, 0)), 1.0)
					_oath[target] = 0
					_death_release_block[target] = true
			elif int(_oath.get(target, 0)) >= _line_for(target):
				_release(sim, src, target, "full", true, int(_oath.get(target, 0)), 1.0)
				_oath[target] = 0
		for item: Array in shares:
			_apply_share(sim, src, item[0] as BattleUnit, int(item[1]))
		if target_should_die:
			_trigger_death(sim, target, src)
		return 0
	for item: Array in shares:
		_apply_share(sim, src, item[0] as BattleUnit, int(item[1]))
	return target_remaining



func _apply_share(sim: BattleSim, src: BattleUnit, bearer: BattleUnit, share: int) -> void:
	if bearer == null or not bearer.is_alive() or share <= 0:
		return
	var absorbed := mini(bearer.shield, share)
	bearer.shield -= absorbed
	var hp_dmg := share - absorbed
	var before_hp := bearer.hp
	var oath_guard := int(_guard_tier[bearer.side]) >= 2 and _is_guard(bearer)
	if hp_dmg >= before_hp and oath_guard and _can_crown(bearer):
		# 王冠：留 1 点生命，按实际失去生命计誓后伤害翻倍反击
		var actual := maxi(0, before_hp - 1)
		bearer.hp = 1
		if src != null:
			src.damage_dealt += hp_dmg
		bearer.damage_taken += hp_dmg
		if actual > 0:
			_oath[bearer] = int(_oath.get(bearer, 0)) + actual
		_crown_used[bearer] = true
		var oath_now := int(_oath.get(bearer, 0))
		_oath[bearer] = 0
		_release(sim, src, bearer, "crown", true, oath_now, crown_mult)
		return
	bearer.hp = maxi(0, bearer.hp - hp_dmg)
	var actual_loss := before_hp - bearer.hp
	if src != null:
		src.damage_dealt += hp_dmg
	bearer.damage_taken += hp_dmg
	if oath_guard:
		if actual_loss > 0:
			_oath[bearer] = int(_oath.get(bearer, 0)) + actual_loss
		if bearer.hp <= 0:
			if int(_oath.get(bearer, 0)) >= _line_for(bearer):
				_release(sim, src, bearer, "full", false, int(_oath.get(bearer, 0)), 1.0)
				_oath[bearer] = 0
				_death_release_block[bearer] = true
			_trigger_death(sim, bearer, src)
			return
		if int(_oath.get(bearer, 0)) >= _line_for(bearer):
			_release(sim, src, bearer, "full", true, int(_oath.get(bearer, 0)), 1.0)
			_oath[bearer] = 0
	elif bearer.hp <= 0:
		_trigger_death(sim, bearer, src)


func _trigger_death(sim: BattleSim, u: BattleUnit, src: Variant) -> void:
	if u == null or u.is_alive():
		return
	u.state = BattleUnit.State.DEAD
	sim._handle_death(u, src)


func _release(sim: BattleSim, src: Variant, u: BattleUnit, reason: String, alive: bool, oath_amount: int, extra_mult: float) -> void:
	if u == null:
		return
	assert(_release_depth < 8, "OathRules 反击嵌套过深（可能反击引发反击）")
	_release_depth += 1
	if _release_depth > _max_release_depth_seen:
		_max_release_depth_seen = _release_depth
	var side := u.side
	var mult := counter_mult * extra_mult
	var base_damage := int(round(float(oath_amount) * mult))
	var radius := counter_radius + boots_range_bonus * u.equips.count(BOOTS_ID)
	var targets: Array[BattleUnit] = []
	for e: BattleUnit in sim.units:
		if e != null and e.is_alive() and e.side != side and u.distance_to(e) <= radius:
			targets.append(e)
	if targets.is_empty():
		_release_depth -= 1
		# 即使没有目标，也已触发反击（清空誓言由调用方完成）；计入次数
		_counter_counts[u] = int(_counter_counts.get(u, 0)) + 1
		if not _first_counter_tick.has(u):
			_first_counter_tick[u] = sim.tick
		_total_releases += 1
		_after_counter_effects(sim, u, side, alive, [], int(src.get_instance_id()) if src is BattleUnit else -1)
		return
	_counter_counts[u] = int(_counter_counts.get(u, 0)) + 1
	if not _first_counter_tick.has(u):
		_first_counter_tick[u] = sim.tick
	_total_releases += 1
	var hit_targets: Array[BattleUnit] = []
	for t: BattleUnit in targets:
		if t == null or not t.is_alive():
			continue
		var dealt := 0
		if base_damage > 0:
			_internal_damage += 1
			if _internal_damage > _max_internal_damage_seen:
				_max_internal_damage_seen = _internal_damage
			assert(_internal_damage <= 4, "OathRules 内部伤害嵌套过深")
			dealt = sim.deal_damage(u, t, base_damage)
			_internal_damage -= 1
		_counter_damage[u] = int(_counter_damage.get(u, 0)) + dealt
		hit_targets.append(t)
	_after_counter_effects(sim, u, side, alive, hit_targets, int(src.get_instance_id()) if src is BattleUnit else -1)
	_release_depth -= 1


func _after_counter_effects(sim: BattleSim, u: BattleUnit, side: int, alive: bool, hit_targets: Array, _src_id: int) -> void:
	# 回誓剑：反击命中的敌人 3 秒内受到的伤害 +15%（只刷新时长）
	if _guard_tier[side] >= 2 and u.equips.count(SWORD_ID) > 0:
		for t: BattleUnit in hit_targets:
			if t != null and t.is_alive():
				t.set_meta("oath_vuln_until", sim.tick + sword_vuln_ticks)
				t.set_meta("oath_vuln_side", side)
	# 不渝之誓：每次反击后回复 8% 最大生命（需 4 守卫）
	if alive and u.is_alive() and _guard_tier[side] >= 2 and u.equips.count(LEGEND_ID) > 0:
		var amount := int(round(float(u.max_hp) * legend_heal_pct))
		if amount > 0:
			sim.heal(u, u, amount)
	# 圣骑士联动：每次誓言反击后，存活友方圣骑士得 30 法力
	for a: BattleUnit in sim.units.duplicate():
		if a == null or not a.is_alive() or a.side != side:
			continue
		if a.skill_id != SKL_PALADIN or a.no_mana_gain or a.max_mana <= 0:
			continue
		a.mana = mini(a.max_mana, a.mana + paladin_mana_on_counter)


# ---------------------------------------------------------------------------
# 查询接口（sim / 测试）
# ---------------------------------------------------------------------------
func get_oath(u: BattleUnit) -> int:
	return int(_oath.get(u, 0))


func counter_count(u: BattleUnit) -> int:
	return int(_counter_counts.get(u, 0))


func first_counter_tick(u: BattleUnit) -> int:
	return int(_first_counter_tick.get(u, -1))


func counter_damage(u: BattleUnit) -> int:
	return int(_counter_damage.get(u, 0))


func total_releases() -> int:
	return _total_releases


func guard_tier(side: int) -> int:
	return _guard_tier[clampi(side, 0, 1)]


func is_guard(u: BattleUnit) -> bool:
	return _is_guard(u)


func is_oath_active(side: int) -> bool:
	return _active(side) and _guard_tier[clampi(side, 0, 1)] >= 2


func oath_line_for(u: BattleUnit) -> int:
	if u == null:
		return 0
	return _line_for(u)


func oath_ratio(u: BattleUnit) -> float:
	if u == null:
		return 0.0
	var line := _line_for(u)
	if line <= 0:
		return 0.0
	return clampf(float(get_oath(u)) / float(line), 0.0, 1.0)


func is_oath_bearer(u: BattleUnit) -> bool:
	return u != null and _active(u.side) and _guard_tier[u.side] >= 2 and _is_guard(u)


func death_tick(u: BattleUnit) -> int:
	if _first_death_tick.has(u):
		return int(_first_death_tick[u])
	return -1


func warcry_uses(u: BattleUnit) -> int:
	return int(_warcry_uses.get(u, 0))


func warcry_gain_total(u: BattleUnit) -> int:
	return int(_warcry_gain.get(u, 0))


func max_internal_damage_seen() -> int:
	return _max_internal_damage_seen


func max_release_depth_seen() -> int:
	return _max_release_depth_seen


# ---------------------------------------------------------------------------
func _reset_state() -> void:
	_guard_tier = [0, 0]
	_crown_team = [false, false]
	_oath.clear()
	_crown_used.clear()
	_deductible_left.clear()
	_warcry_uses.clear()
	_warcry_gain.clear()
	_death_release_block.clear()
	_first_death_tick.clear()
	_initial_shield_count.clear()
	_counter_counts.clear()
	_first_counter_tick.clear()
	_counter_damage.clear()
	_total_releases = 0
	_internal_damage = 0
	_in_modify = 0
	_in_share_pass = false
	_release_depth = 0
	_max_internal_damage_seen = 0
	_max_release_depth_seen = 0


func _active(side: int) -> bool:
	return side == 0 or side == 1


func _has_human_rule(sim: BattleSim) -> bool:
	for r: BattleRule in sim.rules:
		if r is HumanRules:
			return true
	return false


func _has_relic(side: int, relic_id: String) -> bool:
	if side < 0 or side >= _relics.size():
		return false
	return (_relics[side] as Array).has(relic_id)


func _compute_guard_tier(sim: BattleSim, side: int) -> void:
	var units: Array = []
	for u: BattleUnit in sim.units:
		if u != null and u.side == side:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[side])
	var bucket: Dictionary = (counts["class"] as Dictionary).get("守卫", {"count": 0})
	var count := int(bucket.get("count", 0))
	var tier := 0
	if count >= 4:
		tier = 2
	elif count >= 2:
		tier = 1
	if force_guard_tier >= 0 and side == 0:
		tier = clampi(force_guard_tier, 0, 2)
	_guard_tier[side] = tier


func _is_guard(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "class", "守卫", _chars_rows)


func _line_for(u: BattleUnit) -> int:
	var start_hp := u.start_max_hp if u.start_max_hp > 0 else u.max_hp
	return maxi(1, int(ceil(float(start_hp) * oath_line_pct - 1e-9)))


func _apply_guard_hp(sim: BattleSim, u: BattleUnit, is_spawn: bool) -> void:
	if u == null or not _active(u.side):
		return
	var tier := _guard_tier[u.side]
	if tier <= 0 or not _is_guard(u):
		return
	var pct := guard_hp_pct_tier4 if tier >= 2 else guard_hp_pct_tier2
	var base_hp := u.max_hp
	var bonus := int(round(float(base_hp) * pct))
	if bonus > 0:
		_adjust(sim, u, {"max_hp": bonus})


func _protect_range(u: BattleUnit) -> int:
	return 1 + boots_range_bonus * u.equips.count(BOOTS_ID)


func _collect_coverers(sim: BattleSim, target: BattleUnit) -> Array:
	var out: Array = []
	if _guard_tier[target.side] < 2:
		return out
	for u: BattleUnit in sim.units:
		if u == null or u == target or not u.is_alive() or u.side != target.side:
			continue
		if not _is_guard(u):
			continue
		if target.distance_to(u) <= _protect_range(u):
			out.append(u)
	return out


func _can_crown(u: BattleUnit) -> bool:
	if u == null or _guard_tier[u.side] < 2 or not _crown_team[u.side]:
		return false
	if not _is_guard(u):
		return false
	return not bool(_crown_used.get(u, false))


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
