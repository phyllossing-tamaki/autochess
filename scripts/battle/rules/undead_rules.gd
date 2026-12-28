class_name UndeadRules
extends BattleRule
## 亡者行军（亡灵）规则：羁绊档位、复生、魂火、阵亡/复生触发、分裂、唤骨、冥火。
## 双方通用（不写死 side 0）；角色判断一律走 skill_id（SKL_xxx）。

const UNDEAD_RACE := "亡灵"
const TIER_COUNTS := [2, 4, 6]

const SKILL_BONE_PICK := "SKL_001"     ## 拾骨（骷髅兵）
const SKILL_SPLIT := "SKL_002"         ## 分裂（腐化史莱姆）
const SKILL_MARTYR := "SKL_003"        ## 殉守（守陵骷髅）
const SKILL_SOUL_WELCOME := "SKL_004"  ## 迎魂（幽魂盾卫）
const SKILL_BONE_CALL := "SKL_005"     ## 唤骨（唤骨法师）
const SKILL_GRUDGE := "SKL_006"        ## 怨念（怨灵刺客）
const SKILL_HELLFIRE := "SKL_007"      ## 冥火（冥火术士）
const SKILL_SPLASH := "SKL_008"        ## 溅液（史莱姆幼体）

const BONE_PICK_SOUL := 1
const BONE_PICK_REVIVE_ATK_PCT := 0.40
const SPLASH_DMG := 20.0
const MARTYR_SHIELD := 30.0
const WELCOME_ALLY_SHIELD := 35.0
const WELCOME_SELF_SHIELD := 15.0
const GRUDGE_ATK_PCT := 0.12
const GRUDGE_MAX_STACKS := 10
const SYN4_ATK_PCT := 0.06
const SYN4_MAX_STACKS := 10
const BONE_CALL_REVIVE_PCT := 0.30
const DEFAULT_CAST_ATK_MULT := 2.0
const HELLFIRE_ATK_MULT := 0.9

const REVIVE_HP_PCT := 0.50
const REVIVE_DELAY := 30
const REVIVE_DELAY_TIER6 := 15

const SHROUD_ID := "EQP_015"
const SHROUD_REVIVE_HP_PCT := 0.30
const LANTERN_ID := "EQP_037"
const TRANSFORM_ID := "EQP_042"

var _chars: Dictionary = {}
var _char_rows: Array = []
var _tier: Array[int] = [0, 0]
## unit -> { source_key -> stacks }
var _stacks: Dictionary = {}
## 分裂母体：不算阵亡、不复生、不能被唤骨。
var _split_mothers: Dictionary = {}


func _init(p_rows: Dictionary = {}) -> void:
	var char_rows: Array = p_rows.get("characters", RuleData.table("characters"))
	_char_rows = char_rows
	_chars.clear()
	for row: Variant in char_rows:
		if row is Dictionary:
			var d: Dictionary = row
			var rid := str(d.get("id", ""))
			if rid != "":
				_chars[rid] = d


# ---------------------------------------------------------------------------
# 钩子
# ---------------------------------------------------------------------------

func on_battle_start(sim: BattleSim) -> void:
	for s: int in [0, 1]:
		var units: Array = []
		for u: BattleUnit in sim.units:
			if u != null and u.side == s:
				units.append(u)
		var relics: Array = []
		if s < sim.relics_by_side.size() and sim.relics_by_side[s] is Array:
			relics = sim.relics_by_side[s] as Array
		var counts := SynergyCalculator.count_traits(units, _char_rows, relics)
		var count := int((counts["race"] as Dictionary).get(UNDEAD_RACE, {}).get("count", 0))
		var tier := 0
		for i: int in TIER_COUNTS.size():
			if count >= int(TIER_COUNTS[i]):
				tier = i + 1
		_tier[s] = tier
	for u: BattleUnit in sim.units:
		u.revives_left = _revive_charges(u)


func before_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> bool:
	if u.skill_id != SKILL_SPLIT:
		return false
	_split_mothers[u] = true
	u.revives_left = 0
	var row := _baby_row()
	if row.is_empty():
		return true
	var hp_mult := _star_hp_mult(u.star)
	var atk_mult := _star_atk_mult(u.star)
	for _i: int in 2:
		var b := BattleUnit.from_row(row, u.side, u.x, u.y)
		b.id = str(row.get("id", b.id))
		b.star = maxi(1, u.star)
		b.equips.clear()
		for eq_id: String in u.equips:
			b.equips.append(eq_id)
		b.summoned = true
		var base_hp := int(row.get("hp", b.max_hp))
		var base_atk := int(row.get("atk", b.atk))
		b.max_hp = maxi(1, int(round(float(base_hp) * hp_mult)))
		b.hp = b.max_hp
		b.atk = int(round(float(base_atk) * atk_mult))
		b.start_max_hp = 0
		b.start_atk = 0
		b.revives_left = 0
		sim.queue_spawn(b, u)
	return true


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u.skill_id == SKILL_SPLIT:
		return
	var side := u.side
	# 魂火：每有 1 名友军阵亡 +1；骷髅兵拾骨额外 +1。
	sim.ashes[side] = int(sim.ashes[side]) + 1 + (BONE_PICK_SOUL if u.skill_id == SKILL_BONE_PICK else 0)
	if u.skill_id == SKILL_SPLASH:
		var dmg := maxi(1, int(round(SPLASH_DMG * _star_hp_mult(u.star))))
		for e: BattleUnit in _living_foes(sim, side):
			if u.distance_to(e) <= 1:
				sim.deal_damage(u, e, dmg)
	if u.skill_id == SKILL_MARTYR:
		var amount := maxi(1, int(round(MARTYR_SHIELD * _star_hp_mult(u.star))))
		for a: BattleUnit in _living_allies(sim, side):
			if a != u and u.distance_to(a) <= 1:
				a.shield += amount
	_apply_attack_stacks(sim, side)
	# 复生排队
	if u.revives_left > 0 and not sim.will_return(u):
		u.revives_left -= 1
		var delay := REVIVE_DELAY_TIER6 if _tier_of(side) >= 3 else REVIVE_DELAY
		var pct := REVIVE_HP_PCT + SHROUD_REVIVE_HP_PCT * float(_count_eqp(u, SHROUD_ID))
		sim.schedule_revive(u, delay, pct)


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	var start_hp := u.start_max_hp if u.start_max_hp > 0 else u.max_hp
	var target_max := u.max_hp
	if _tier_of(side) < 3:
		target_max = maxi(1, int(float(start_hp) / 2.0))
	if u.hp > target_max:
		target_max = u.hp
	if target_max != u.max_hp:
		_adjust(sim, u, {"max_hp": target_max - u.max_hp})
	# 拾骨：复生后攻击 +40% 开战攻击
	if u.skill_id == SKILL_BONE_PICK:
		var base_atk := u.start_atk if u.start_atk > 0 else u.atk
		_adjust(sim, u, {"atk": maxi(1, int(round(float(base_atk) * BONE_PICK_REVIVE_ATK_PCT)))})
	# 迎魂：每有友军复生，复生者得 35 护盾，自己得 15 护盾（按迎魂星级倍率）。
	for g: BattleUnit in _living_allies(sim, side):
		if g.skill_id == SKILL_SOUL_WELCOME:
			var mult := _star_hp_mult(g.star)
			u.shield += maxi(1, int(round(WELCOME_ALLY_SHIELD * mult)))
			g.shield += maxi(1, int(round(WELCOME_SELF_SHIELD * mult)))


func on_spawn(_sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	u.revives_left = _revive_charges(u)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u.skill_id == SKILL_BONE_CALL:
		_cast_bone_call(sim, u)
		return true
	if u.skill_id == SKILL_HELLFIRE:
		_cast_hellfire(sim, u)
		return true
	return false


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _tier_of(side: int) -> int:
	if side < 0 or side >= _tier.size():
		return 0
	return _tier[side]


func _revive_charges(u: BattleUnit) -> int:
	if u.is_token:
		return 0
	var tier := _tier_of(u.side)
	var n := 0
	if tier >= 3:
		n = 1
	elif tier >= 1 and _is_undead(u):
		n = 1
	n += _count_eqp(u, LANTERN_ID)
	return n


func _is_undead(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "race", UNDEAD_RACE, _char_rows)


func _baby_row() -> Dictionary:
	for row: Variant in _chars.values():
		if row is Dictionary and str((row as Dictionary).get("skill_id", "")) == SKILL_SPLASH:
			return row as Dictionary
	return {}


func _count_eqp(u: BattleUnit, eqp_id: String) -> int:
	if u == null:
		return 0
	return u.equips.count(eqp_id)


func _star_hp_mult(star: int) -> float:
	return Economy.STAR_HP_MULT[clampi(star - 1, 0, Economy.STAR_HP_MULT.size() - 1)]


func _star_atk_mult(star: int) -> float:
	return Economy.STAR_ATK_MULT[clampi(star - 1, 0, Economy.STAR_ATK_MULT.size() - 1)]


func _living_allies(sim: BattleSim, side: int) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u != null and u.side == side and u.is_alive():
			out.append(u)
	return out


func _living_foes(sim: BattleSim, side: int) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u != null and u.side != side and u.is_alive():
			out.append(u)
	return out


func _apply_attack_stacks(sim: BattleSim, side: int) -> void:
	for a: BattleUnit in _living_allies(sim, side):
		if _tier_of(side) >= 2 and _is_undead(a):
			_add_stack(sim, a, "syn4", SYN4_ATK_PCT, SYN4_MAX_STACKS)
		if a.skill_id == SKILL_GRUDGE:
			_add_stack(sim, a, "skill:" + SKILL_GRUDGE, GRUDGE_ATK_PCT, GRUDGE_MAX_STACKS)


func _add_stack(sim: BattleSim, u: BattleUnit, key: String, pct: float, max_stacks: int) -> void:
	var stacks: Dictionary = _stacks.get(u, {})
	var cur := int(stacks.get(key, 0))
	if cur >= max_stacks:
		return
	stacks[key] = cur + 1
	_stacks[u] = stacks
	var base_atk := u.start_atk if u.start_atk > 0 else u.atk
	var add := maxi(1, int(round(float(base_atk) * pct)))
	_adjust(sim, u, {"atk": add})


func _cast_bone_call(sim: BattleSim, u: BattleUnit) -> void:
	var target: BattleUnit = null
	for d: BattleUnit in sim.units:
		if d.side != u.side or d.is_alive():
			continue
		if _split_mothers.has(d) or sim.will_return(d):
			continue
		target = d
		break
	if target != null:
		var pct := BONE_CALL_REVIVE_PCT + SHROUD_REVIVE_HP_PCT * float(_count_eqp(target, SHROUD_ID))
		if not sim.revive_now(target, pct):
			sim.schedule_revive(target, 0, pct)
		return
	_cast_default_amp(sim, u)


func _cast_hellfire(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	var n := int(sim.ashes[side])
	if n <= 0:
		_cast_default_amp(sim, u)
		return
	sim.ashes[side] = 0
	var mult := sim.skill_damage_multiplier(u)
	var dmg := maxi(1, int(round(float(u.atk) * HELLFIRE_ATK_MULT * mult)))
	for _i: int in n:
		var foes := _living_foes(sim, side)
		if foes.is_empty():
			break
		var pick := int(sim.rng.randi()) % foes.size()
		sim.deal_skill_damage(u, foes[pick], dmg)


func _cast_default_amp(sim: BattleSim, u: BattleUnit) -> void:
	var target := BattleSim.select_move_target(u, sim.units)
	if target == null:
		return
	var dmg := maxi(1, int(round(float(u.atk) * DEFAULT_CAST_ATK_MULT * sim.skill_damage_multiplier(u))))
	sim.deal_skill_damage(u, target, dmg)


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
