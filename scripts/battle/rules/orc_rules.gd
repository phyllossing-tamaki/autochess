class_name OrcRules
extends BattleRule
## 战帮（兽人）规则：2/4/6 羁绊、哥布林杂兵、角色技能（围殴/呼朋引伴/仗势/战鼓/投掷/冲锋）、
## 新装备（旗枪/围猎矛/兽骨哨/兽皮盾/战帮大旗/兽人转/万军王冠）、遗物（战争图腾/群葬坑）与团体险条款。
## 双方通用（不写死 side 0）；角色判断一律走 skill_id；数值全部为 var，模拟/测试可覆盖。

const ORC_RACE := "兽人"
const TIER_COUNTS := [2, 4, 6]

const TOKEN_ID := "TOK_GOBLIN"
const TOKEN_ICON := "goblin"
const TOKEN_NAME := "哥布林杂兵"
const BRUTE_NAME := "哥布林暴徒"
## 杂兵属性行（只写在规则里，不进 characters.json / 商店 / 卡池 / 图鉴）。
const TOKEN_ROW := {
	"id": "TOK_GOBLIN", "name_zh": "哥布林杂兵", "race": "", "class": "",
	"rarity": "", "cost": 0, "hp": 60, "mana": 0, "atk": 8, "def": 0,
	"atk_speed": 10, "range": 2, "skill_id": "", "icon": "goblin",
}

const SKILL_BRAWL := "SKL_024"          ## 围殴（盗贼）
const SKILL_CALL_FRIENDS := "SKL_025"   ## 呼朋引伴（哥布林）
const SKILL_MOMENTUM := "SKL_026"       ## 仗势（兽人步兵）
const SKILL_WAR_DRUM := "SKL_027"       ## 战鼓（兽人萨满）
const SKILL_THROW := "SKL_028"          ## 投掷哥布林（兽人投掷手）
const SKILL_CHARGE := "SKL_029"         ## 全军冲锋（战争酋长）

const FLAG_SPEAR_ID := "EQP_007"        ## 领军旗枪
const HUNT_SPEAR_ID := "EQP_008"        ## 围猎矛
const BEAST_WHISTLE_ID := "EQP_009"     ## 兽骨哨
const BEAST_SHIELD_ID := "EQP_010"      ## 兽皮盾
const WAR_BANNER_ID := "EQP_033"        ## 战帮大旗
const ORC_TRANS_ID := "EQP_034"         ## 兽人转
const ARMY_CROWN_ID := "EQP_035"        ## 万军王冠

const RELIC_TOTEM_ID := "REL_008"       ## 战争图腾
const RELIC_GRAVE_PIT_ID := "REL_009"   ## 群葬坑

## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1=2 档，2=4 档，3=6 档。
var force_orc_tier: int = -1
## 可关掉某一方的全部战帮规则。
var enabled: Array = [true, true]

## 羁绊与杂兵数值。
var orc2_hp_pct: float = 0.25
var orc2_atk_pct: float = 0.15
var open_count: int = 2
var wave_interval_ticks: int = 30
var brute_hp_pct: float = 0.35
var brute_atk_pct: float = 0.35
var token_hp: int = 60
var token_atk: int = 8
var token_def: int = 0
var token_atk_speed: float = 10.0
var token_range: int = 2
var token_cap: int = 6

## 角色技能 / 装备 / 遗物 / 条款数值。
var goblin_call_by_star: Array = [1, 2, 3]
var goblin_call_token_star: int = 1     ## 呼朋引伴的杂兵固定 1 星；0 = 与哥布林同星
var beast_whistle_open_count: int = 1   ## 兽骨哨：开战时每件召来几名与携带者同星级的杂兵
var throw_atk_mult: float = 1.5
var throw_radius: int = 1
var war_drum_speed_pct: float = 0.25
var war_drum_ticks: int = 50
var brawl_step_pct: float = 0.10
var brawl_max_steps: int = 4
var momentum_step_pct: float = 0.05
var momentum_max_steps: int = 6
var flag_spear_step_pct: float = 0.03
var flag_spear_max_steps: int = 12
var hunt_spear_step_pct: float = 0.15
var hunt_spear_max_steps: int = 4
var banner_hp_pct: float = 0.15
var banner_atk_pct: float = 0.20
var orc_trans_step_pct: float = 0.03
var orc_trans_max_steps: int = 10
var beast_shield_amount: int = 15
var grave_pit_max: int = 6
var group_insurance_enabled: bool = false
var group_insurance_step_pct: float = 0.02
var group_insurance_max_pct: float = 0.24

var _chars_rows: Array = []
var _relics: Array = [[], []]
var _tier: Array[int] = [0, 0]
## 羁绊召来的杂兵星级：开战时按上场兽人平均星级定死，队友倒下不会让它变高。
var _wave_star: Array[int] = [1, 1]
var _crown_team: Array[bool] = [false, false]
var _crown_used: Dictionary = {}
var _grave_used: Array[int] = [0, 0]
var _brutes: Dictionary = {}
var _token_serial: Dictionary = {}
var _next_token_serial: int = 0

## 战帮临时加成的记录，战斗结束 clear_battle_effects 精确还原。
var _syn_bonus: Dictionary = {}          ## unit -> {max_hp, atk}
var _flag_atk: Dictionary = {}           ## unit -> int
var _orc_trans_factor: Dictionary = {}   ## unit -> float
var _war_drum_until: Array[int] = [0, 0]
var _war_drum_members: Array = [{}, {}]  ## side -> {unit: factor}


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
			if u != null and u.side == s and u.equips.count(ARMY_CROWN_ID) > 0:
				_crown_team[s] = true
	for s: int in [0, 1]:
		_compute_tier(sim, s)
		_wave_star[s] = _synergy_token_star(sim, s)
	for u: BattleUnit in sim.units:
		if u == null:
			continue
		if u.is_token:
			u.revives_left = 0
			continue
		if not _is_enabled(u.side):
			continue
		if _tier[u.side] >= 1 and _is_orc(u):
			var perm := u.perm_hp + u.perm_hp_relic
			var base_hp := maxi(0, u.max_hp - perm)
			var hp_bonus := int(round(float(base_hp) * orc2_hp_pct))
			var atk_bonus := int(round(float(u.atk) * orc2_atk_pct))
			if hp_bonus != 0 or atk_bonus != 0:
				_adjust(sim, u, {"max_hp": hp_bonus, "atk": atk_bonus})
				_syn_bonus[u] = {"max_hp": hp_bonus, "atk": atk_bonus}


func after_battle_start(sim: BattleSim) -> void:
	_refresh_dynamic(sim)
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		if _tier[s] >= 1:
			var near := _frontmost_ally(sim, s)
			if near != null:
				for _i: int in open_count:
					call_goblin(sim, s, _wave_star[s], near)
		for u: BattleUnit in _living_allies(sim, s):
			if u.skill_id == SKILL_CALL_FRIENDS:
				var idx := clampi(maxi(1, u.star) - 1, 0, goblin_call_by_star.size() - 1)
				var n := int(goblin_call_by_star[idx])
				var call_star := goblin_call_token_star if goblin_call_token_star > 0 else maxi(1, u.star)
				for _i: int in n:
					call_goblin(sim, s, call_star, u)
		for u: BattleUnit in _living_allies(sim, s):
			var copies := u.equips.count(BEAST_WHISTLE_ID) * beast_whistle_open_count
			for _i: int in copies:
				call_goblin(sim, s, maxi(1, u.star), u)


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u == null:
		return
	if u.is_token:
		u.revives_left = 0
		if not _token_serial.has(u):
			_token_serial[u] = _next_token_serial
			_next_token_serial += 1
	if _is_enabled(u.side):
		_refresh_dynamic(sim)


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	if u != null and _is_enabled(u.side):
		_refresh_dynamic(sim)


func on_tick(sim: BattleSim) -> void:
	for s: int in [0, 1]:
		if _war_drum_until[s] > 0 and sim.tick >= _war_drum_until[s]:
			var members: Dictionary = _war_drum_members[s]
			for raw: Variant in members.keys():
				if raw is BattleUnit:
					var factor := float(members[raw])
					if absf(factor - 1.0) > 1e-12:
						_adjust(sim, raw as BattleUnit, {"atk_speed_mult": 1.0 / factor})
			members.clear()
			_war_drum_until[s] = 0
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		if _tier[s] >= 2 and wave_interval_ticks > 0 and sim.tick % wave_interval_ticks == 0:
			var near := _frontmost_ally(sim, s)
			if near != null:
				call_goblin(sim, s, _wave_star[s], near)
	_refresh_dynamic(sim)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null or not _is_enabled(u.side):
		return false
	match u.skill_id:
		SKILL_WAR_DRUM:
			_cast_war_drum(sim, u)
			return true
		SKILL_THROW:
			_cast_throw(sim, u)
			return true
		SKILL_CHARGE:
			_cast_charge(sim, u)
			return true
	return false


## 杂兵倒下不算阵亡（群葬坑每方每场最多 6 次例外）；万军王冠第一次满血站起。
func before_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> bool:
	if u == null or not u.is_token:
		return false
	var side := u.side
	if not _is_enabled(side):
		return false
	_grant_beast_shield(sim, side)
	if _crown_team[side] and not bool(_crown_used.get(u, false)):
		_crown_used[u] = true
		u.hp = u.max_hp
		u.state = BattleUnit.State.IDLE
		sim.clear_death_mark(u)
		_refresh_dynamic(sim)
		return true
	if _has_relic(side, RELIC_GRAVE_PIT_ID) and int(_grave_used[side]) < grave_pit_max:
		_grave_used[side] = int(_grave_used[side]) + 1
		_refresh_dynamic(sim)
		return false
	_refresh_dynamic(sim)
	return true


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u == null:
		return
	var side := u.side
	if not _is_enabled(side):
		return
	if u.is_token:
		return
	if u.summoned:
		# 史莱姆幼体等召唤物也算召唤物倒下 → 兽皮盾。
		_grant_beast_shield(sim, side)
		_refresh_dynamic(sim)
		return
	if _has_relic(side, RELIC_TOTEM_ID) and _is_orc(u):
		call_goblin(sim, side, maxi(1, u.star), Vector2i(u.x, u.y))
	_refresh_dynamic(sim)


func modify_basic_damage(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, amount: int) -> int:
	if attacker == null or target == null or amount <= 0:
		return amount
	if not _is_enabled(attacker.side):
		return amount
	var pct := 0.0
	if attacker.skill_id == SKILL_BRAWL:
		var n := _other_allies_near(sim, attacker, target)
		pct += float(mini(n, brawl_max_steps)) * brawl_step_pct
	if attacker.skill_id == SKILL_MOMENTUM:
		var tokens := _alive_token_count(sim, attacker.side)
		pct += float(mini(tokens, momentum_max_steps)) * momentum_step_pct
	# 围猎矛（full）：每名友军 +15%（翻倍 +30%），封顶仍是 60% × 真实件数；人数不先截断。
	var spears := attacker.equips.count(HUNT_SPEAR_ID)
	if spears > 0:
		var n2 := _other_allies_near(sim, attacker, target)
		var spear_extra := attacker.eqp_extra(HUNT_SPEAR_ID)
		if spear_extra <= 0:
			pct += float(mini(n2, hunt_spear_max_steps)) * hunt_spear_step_pct * float(spears)
		else:
			var raw_pct := hunt_spear_step_pct * float(spears + spear_extra) * float(n2)
			var cap_pct := hunt_spear_step_pct * float(spears) * float(hunt_spear_max_steps)
			pct += minf(raw_pct, cap_pct)
	if pct > 0.0:
		return maxi(1, int(round(float(amount) * (1.0 + pct))))
	return amount


## 条款「团体险」（默认关闭，只对我方生效）：每有 1 名存活友军，全队受到的伤害 -2%，最多 -24%。
func modify_damage(sim: BattleSim, _src: Variant, target: BattleUnit, amount: int) -> int:
	if not group_insurance_enabled or target == null or target.side != 0 or amount <= 0:
		return amount
	if not _is_enabled(target.side):
		return amount
	var n := _alive_side_count(sim, target.side)
	if n <= 0:
		return amount
	var pct := minf(group_insurance_max_pct, group_insurance_step_pct * float(n))
	if pct <= 0.0:
		return amount
	return maxi(1, int(round(float(amount) * (1.0 - pct))))


# ---------------------------------------------------------------------------
# 杂兵统一入口
# ---------------------------------------------------------------------------

## 召来 1 名杂兵；返回是否成功排队。满了 / 没有空格 / 没有存活正式角色 都不召不排队。
func call_goblin(sim: BattleSim, side: int, star: int, near: Variant) -> bool:
	if sim == null or side < 0 or side > 1 or not _is_enabled(side):
		return false
	if _token_total(sim, side) >= token_cap:
		return false
	if not _has_alive_formal(sim, side):
		return false
	if not _has_room(sim):
		return false
	var st := clampi(star, 1, 3)
	var b := BattleUnit.from_row(TOKEN_ROW, side, 0, 0)
	b.id = TOKEN_ID
	b.star = st
	b.is_token = true
	b.summoned = true
	b.job = ""
	b.equips.clear()
	b.skill_id = ""
	b.max_mana = 0
	b.mana = 0
	b.defense = token_def
	b.atk_speed = token_atk_speed
	b.attack_range = token_range
	var hp := int(round(float(token_hp) * Economy.star_hp_mult(st)))
	var atk := int(round(float(token_atk) * Economy.star_atk_mult(st)))
	if _tier[side] >= 1:
		hp = int(round(float(hp) * (1.0 + orc2_hp_pct)))
		atk = int(round(float(atk) * (1.0 + orc2_atk_pct)))
	var brute := _tier[side] >= 3
	if brute:
		hp = int(round(float(hp) * (1.0 + brute_hp_pct)))
		atk = int(round(float(atk) * (1.0 + brute_atk_pct)))
	# 战帮大旗：杂兵额外获得携带者 15% 最大生命 / 20% 攻击。
	var bonus_hp := 0
	var bonus_atk := 0
	for a: BattleUnit in sim.units:
		if a == null or a.side != side or not a.is_alive():
			continue
		var copies := a.equips.count(WAR_BANNER_ID)
		if copies <= 0:
			continue
		bonus_hp += int(round(float(a.max_hp) * banner_hp_pct * float(copies)))
		bonus_atk += int(round(float(a.atk) * banner_atk_pct * float(copies)))
	b.max_hp = maxi(1, hp + bonus_hp)
	b.hp = b.max_hp
	b.atk = maxi(0, atk + bonus_atk)
	b.start_max_hp = 0
	b.start_atk = 0
	b.revives_left = 0
	if brute:
		_brutes[b] = true
	_token_serial[b] = _next_token_serial
	_next_token_serial += 1
	sim.queue_spawn(b, near)
	return true


# ---------------------------------------------------------------------------
# 查询接口
# ---------------------------------------------------------------------------

func orc_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _tier[side]


func is_brute(u: BattleUnit) -> bool:
	return u != null and _brutes.has(u)


func alive_token_count(sim: BattleSim, side: int) -> int:
	return _alive_token_count(sim, side)


## 战斗结束清理临时加成，让单位属性回到开战前（OrcRules 生效前）。
func clear_battle_effects(sim: BattleSim) -> void:
	for s: int in [0, 1]:
		var members: Dictionary = _war_drum_members[s]
		for raw: Variant in members.keys():
			if raw is BattleUnit:
				var factor := float(members[raw])
				if absf(factor - 1.0) > 1e-12:
					_adjust(sim, raw as BattleUnit, {"atk_speed_mult": 1.0 / factor})
		members.clear()
		_war_drum_until[s] = 0
	for raw: Variant in _orc_trans_factor.keys().duplicate():
		if raw is BattleUnit:
			var factor2 := float(_orc_trans_factor[raw])
			if absf(factor2 - 1.0) > 1e-12:
				_adjust(sim, raw as BattleUnit, {"atk_speed_mult": 1.0 / factor2})
	_orc_trans_factor.clear()
	for raw: Variant in _flag_atk.keys().duplicate():
		if raw is BattleUnit:
			var add := int(_flag_atk[raw])
			if add != 0:
				_adjust(sim, raw as BattleUnit, {"atk": -add})
	_flag_atk.clear()
	for raw: Variant in _syn_bonus.keys().duplicate():
		if raw is BattleUnit:
			var d: Dictionary = _syn_bonus[raw]
			var delta := {}
			var hp_add := int(d.get("max_hp", 0))
			var atk_add := int(d.get("atk", 0))
			if hp_add != 0:
				delta["max_hp"] = -hp_add
			if atk_add != 0:
				delta["atk"] = -atk_add
			if not delta.is_empty():
				_adjust(sim, raw as BattleUnit, delta)
	_syn_bonus.clear()


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_tier = [0, 0]
	_wave_star = [1, 1]
	_crown_team = [false, false]
	_crown_used.clear()
	_grave_used = [0, 0]
	_brutes.clear()
	_token_serial.clear()
	_next_token_serial = 0
	_syn_bonus.clear()
	_flag_atk.clear()
	_orc_trans_factor.clear()
	_war_drum_until = [0, 0]
	_war_drum_members = [{}, {}]


func _is_enabled(side: int) -> bool:
	if side < 0 or side > 1 or side >= enabled.size():
		return false
	return bool(enabled[side])


func _compute_tier(sim: BattleSim, side: int) -> void:
	_tier[side] = 0
	if not _is_enabled(side):
		return
	var units: Array = []
	for u: BattleUnit in sim.units:
		if u != null and u.side == side:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[side])
	var count := int((counts["race"] as Dictionary).get(ORC_RACE, {}).get("count", 0))
	var tier := 0
	for i: int in TIER_COUNTS.size():
		if count >= int(TIER_COUNTS[i]):
			tier = i + 1
	if force_orc_tier >= 0 and side == 0:
		tier = clampi(force_orc_tier, 0, 3)
	_tier[side] = tier


func _is_orc(u: BattleUnit) -> bool:
	if u == null or u.is_token:
		return false
	return SynergyCalculator.unit_has_trait(u, "race", ORC_RACE, _chars_rows)


func _has_relic(side: int, relic_id: String) -> bool:
	if side < 0 or side >= _relics.size():
		return false
	return (_relics[side] as Array).has(relic_id)


func _side_units(sim: BattleSim, side: int) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units:
		if u != null and u.side == side:
			out.append(u)
	return out


func _living_allies(sim: BattleSim, side: int) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u != null and u.side == side and u.is_alive():
			out.append(u)
	return out


func _alive_token_count(sim: BattleSim, side: int) -> int:
	var n := 0
	for u: BattleUnit in sim.units:
		if u != null and u.side == side and u.is_token and u.is_alive():
			n += 1
	return n


func _token_total(sim: BattleSim, side: int) -> int:
	var n := _alive_token_count(sim, side)
	for raw: Variant in sim.pending_spawn_units(side):
		if raw is BattleUnit and (raw as BattleUnit).is_token:
			n += 1
	return n


func _has_alive_formal(sim: BattleSim, side: int) -> bool:
	for u: BattleUnit in sim.units:
		if u != null and u.side == side and u.is_alive() and not u.summoned and not u.is_token:
			return true
	return false


func _has_room(sim: BattleSim) -> bool:
	var free := sim.free_cell_slots()
	var pending := sim.pending_spawn_units().size() + sim.pending_revive_count()
	return free > pending


func _frontmost_ally(sim: BattleSim, side: int) -> BattleUnit:
	var best: BattleUnit = null
	for u: BattleUnit in sim.units:
		if u == null or u.side != side or not u.is_alive():
			continue
		if best == null:
			best = u
		elif side == 0:
			if u.x > best.x:
				best = u
		else:
			if u.x < best.x:
				best = u
	return best


func _synergy_token_star(sim: BattleSim, side: int) -> int:
	var sum := 0
	var n := 0
	for u: BattleUnit in sim.units:
		if u == null or u.side != side or not u.is_alive():
			continue
		if not _is_orc(u):
			continue
		sum += maxi(1, u.star)
		n += 1
	if n <= 0:
		return 1
	return clampi(int(floor(float(sum) / float(n))), 1, 3)


func _other_alive_count(sim: BattleSim, u: BattleUnit) -> int:
	var n := 0
	for a: BattleUnit in sim.units:
		if a != null and a != u and a.side == u.side and a.is_alive():
			n += 1
	return n


func _alive_side_count(sim: BattleSim, side: int) -> int:
	var n := 0
	for a: BattleUnit in sim.units:
		if a != null and a.side == side and a.is_alive():
			n += 1
	return n


func _other_allies_near(sim: BattleSim, attacker: BattleUnit, target: BattleUnit) -> int:
	var n := 0
	for a: BattleUnit in sim.units:
		if a == null or a == attacker or not a.is_alive() or a.side != attacker.side:
			continue
		if target.distance_to(a) <= 1:
			n += 1
	return n


func _refresh_dynamic(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units:
		if u == null or not u.is_alive():
			continue
		if not _is_enabled(u.side):
			continue
		# 领军旗枪（full）：每名友军 +3%（翻倍 +6%），封顶仍是 36% × 真实件数；人数不先截断。
		var flag_copies := u.equips.count(FLAG_SPEAR_ID)
		if flag_copies > 0:
			var others := _other_alive_count(sim, u)
			var base_atk := u.start_atk if u.start_atk > 0 else u.atk
			var flag_extra := u.eqp_extra(FLAG_SPEAR_ID)
			var desired := 0
			if flag_extra <= 0:
				var steps := mini(others, flag_spear_max_steps)
				desired = int(round(float(base_atk) * flag_spear_step_pct * float(steps) * float(flag_copies)))
			else:
				var raw_flag := flag_spear_step_pct * float(flag_copies + flag_extra) * float(others)
				var cap_flag := flag_spear_step_pct * float(flag_copies) * float(flag_spear_max_steps)
				desired = int(round(float(base_atk) * minf(raw_flag, cap_flag)))
			var applied := int(_flag_atk.get(u, 0))
			if desired != applied:
				_adjust(sim, u, {"atk": desired - applied})
				if desired == 0:
					_flag_atk.erase(u)
				else:
					_flag_atk[u] = desired
		elif _flag_atk.has(u):
			var applied_old := int(_flag_atk[u])
			if applied_old != 0:
				_adjust(sim, u, {"atk": -applied_old})
			_flag_atk.erase(u)
		var trans_copies := u.equips.count(ORC_TRANS_ID)
		var desired_factor := 1.0
		if trans_copies > 0:
			var others2 := _other_alive_count(sim, u)
			var steps2 := mini(others2, orc_trans_max_steps)
			var pct := orc_trans_step_pct * float(steps2) * float(trans_copies)
			desired_factor = 1.0 / (1.0 + pct)
		var applied_factor := float(_orc_trans_factor.get(u, 1.0))
		if absf(desired_factor - applied_factor) > 1e-12:
			_adjust(sim, u, {"atk_speed_mult": desired_factor / applied_factor})
			if absf(desired_factor - 1.0) <= 1e-12:
				_orc_trans_factor.erase(u)
			else:
				_orc_trans_factor[u] = desired_factor


func _grant_beast_shield(sim: BattleSim, side: int) -> void:
	for a: BattleUnit in sim.units.duplicate():
		if a == null or a.side != side or not a.is_alive():
			continue
		var copies := a.eqp_count(BEAST_SHIELD_ID)
		if copies > 0:
			a.shield += beast_shield_amount * copies


func _cast_war_drum(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	var until := sim.tick + war_drum_ticks
	if _war_drum_until[side] > 0 and sim.tick < _war_drum_until[side]:
		# 重复施放只刷新时间，不叠加；新加入的友军不补。
		_war_drum_until[side] = until
		return
	_war_drum_until[side] = until
	var members: Dictionary = {}
	var factor := 1.0 / (1.0 + war_drum_speed_pct)
	for a: BattleUnit in sim.units.duplicate():
		if a != null and a.side == side and a.is_alive():
			_adjust(sim, a, {"atk_speed_mult": factor})
			members[a] = factor
	_war_drum_members[side] = members


func _pick_lowest_token(sim: BattleSim, side: int) -> BattleUnit:
	var best: BattleUnit = null
	var best_serial := 1 << 60
	for u: BattleUnit in sim.units:
		if u == null or not u.is_token or u.side != side or not u.is_alive():
			continue
		var serial := int(_token_serial.get(u, 1 << 50))
		if best == null or u.hp < best.hp or (u.hp == best.hp and serial < best_serial):
			best = u
			best_serial = serial
	return best


func _densest_enemy(sim: BattleSim, side: int) -> BattleUnit:
	var best: BattleUnit = null
	var best_count := -1
	var best_id := ""
	for e: BattleUnit in sim.units:
		if e == null or e.side == side or not e.can_be_hit():
			continue
		var c := 0
		for f: BattleUnit in sim.units:
			if f != null and f.side == e.side and f.can_be_hit() and e.distance_to(f) <= throw_radius:
				c += 1
		if best == null or c > best_count or (c == best_count and str(e.id) < best_id):
			best = e
			best_count = c
			best_id = str(e.id)
	return best


func _cast_throw(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	var ammo := _pick_lowest_token(sim, side)
	if ammo == null:
		call_goblin(sim, side, maxi(1, u.star), u)
		return
	ammo.hp = 0
	sim.process_pending_deaths()
	var target := _densest_enemy(sim, side)
	if target == null:
		return
	var mult := sim.skill_damage_multiplier(u)
	var dmg := maxi(1, int(round(float(u.atk) * throw_atk_mult * mult)))
	var targets: Array[BattleUnit] = []
	for f: BattleUnit in sim.units:
		if f != null and f.side != side and f.can_be_hit() and target.distance_to(f) <= throw_radius:
			targets.append(f)
	for f: BattleUnit in targets:
		if f.is_alive():
			sim.deal_skill_damage(u, f, dmg)


func _cast_charge(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	var scale := sim.cast_scale(u)
	var allies := _living_allies(sim, side)
	for a: BattleUnit in allies:
		if a == null or not a.is_alive():
			continue
		var target := BattleSim.select_attack_target(a, sim.units)
		if target == null:
			continue
		var dmg := sim.compute_basic_damage(a, target, false)
		if dmg > 0:
			if absf(scale - 1.0) > 1e-9:
				dmg = maxi(1, int(round(float(dmg) * scale)))
			sim.deal_damage(a, target, dmg)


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
