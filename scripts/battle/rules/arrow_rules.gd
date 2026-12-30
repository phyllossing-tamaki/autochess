class_name ArrowRules
extends BattleRule
## 箭雨（精灵 + 游侠）规则：2/4 游侠（攒箭与齐射）、2/4 精灵（闪避与攻速叠加）、
## 6 个技能（连珠/余矢/缠根/风愈/穿甲弹/翠羽令）、万箭弓/游侠转/精灵转/箭雨王冠、遗物鹰羽箭筒与条款速胜奖。
## 双方通用；羁绊人数只在开战时用 SynergyCalculator.count_traits 算一次（含转职装备）。
## 角色判断一律走 skill_id / 羁绊判定，不写死角色 id；数值全部为 var，模拟/测试可覆盖。
## 通用装备 EQP_062/067/068/069 与 063 的连弩计数写在 equip_rules.gd。

const RANGER_CLASS := "游侠"
const ELF_RACE := "精灵"
const TIER_COUNTS := [2, 4]

const SKILL_LIANZHU := "SKL_041"   ## 连珠（游侠）
const SKILL_YUSHI := "SKL_042"     ## 余矢（骷髅弓手）
const SKILL_CHANGEN := "SKL_043"   ## 缠根（林地守卫）
const SKILL_FENGYU := "SKL_044"    ## 风愈（精灵祭司）
const SKILL_CHUANJIA := "SKL_045"  ## 穿甲弹（矮人火枪手）
const SKILL_CUIYU := "SKL_046"     ## 翠羽令（翠羽游侠）

const WANJIAN_ID := "EQP_063"      ## 万箭弓（溅射 + 额外攒箭）
const RANGER_TRANS_ID := "EQP_064" ## 游侠转
const ELF_TRANS_ID := "EQP_065"    ## 精灵转
const CROWN_ID := "EQP_066"        ## 箭雨王冠
const RELIC_QUIVER := "REL_012"    ## 鹰羽箭筒

## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1 = 2 档，2 = 4 档。
var force_ranger_tier: int = -1
var force_elf_tier: int = -1
## 可关掉某一方的全部箭雨规则（该方羁绊、技能、装备、遗物全部不生效）。
var enabled: Array = [true, true]

## 游侠羁绊。
var ranger_atk_pct: float = 0.20
var arrows_needed: int = 10
var arrows_per_ranger: int = 3
var arrows_per_ranger_tier2: int = 5
var arrows_per_crown_non_ranger: int = 2
var arrow_pct: float = 0.5

## 精灵羁绊。
var elf_dodge_tier1: float = 0.10
var elf_dodge_tier2: float = 0.30
var elf_speed_step: float = 0.04
var elf_max_stacks: int = 8
var elf_tier2_every: int = 3

## 角色技能。
var lianzhu_by_star: Array = [1, 2, 4]
var lianzhu_pct: float = 0.5
var yushi_arrows: int = 3
var yushi_pct: float = 1.0
var root_hit_slow_pct: float = 0.20
var root_hit_ticks: int = 30
var root_jump_ticks_by_star: Array = [10, 15, 20]
var fengyu_heal_pct: float = 0.12
var fengyu_attackers: int = 2
var fengyu_speed_pct: float = 0.25
var fengyu_speed_ticks: int = 40
var chuanjia_def_ignore_pct: float = 0.20
var cuiyu_self_arrows: int = 3
var wanjian_splash_count: int = 2
var wanjian_splash_pct: float = 0.4
var quiver_start_arrows: int = 9

## 条款「速胜奖」（默认关闭）：我方获胜时按结束 tick 发金；试玩入口不开。
var swift_enabled: bool = false
var swift_fast_ticks: int = 100
var swift_fast_gold: int = 20
var swift_slow_ticks: int = 120
var swift_slow_gold: int = 10

var _chars_rows: Array = []
var _relics: Array = [[], []]
var _ranger_tier: Array[int] = [0, 0]
var _elf_tier: Array[int] = [0, 0]
var _crown_team: Array[bool] = [false, false]
var _arrows: Array[int] = [0, 0]
var _volley_ing: Array[bool] = [false, false]
var _volley_count: Array[int] = [0, 0]
## 每名角色累计完成的普攻次数（含被躲掉的、多打的）。
var _basic_attacks: Dictionary = {}
## 精灵攻速层数 / 4 档额外攻击计数（本场保留，复生也保留）。
var _elf_stacks: Dictionary = {}
var _elf_tier2_counts: Dictionary = {}
## 游侠 2 档开战攻击加成（精确还原用）：unit -> int。
var _ranger_atk_bonus: Dictionary = {}
## 攻速效果：unit -> {key: 区间倍率}；timed：unit -> {key: 到期 tick}。
var _speed_fx: Dictionary = {}
var _timed_speed: Dictionary = {}
## 缠根阻止行动到期 tick：unit -> int。
var _root_until: Dictionary = {}
## 已检测的跳跃序号：unit -> int。
var _jump_seen: Dictionary = {}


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
	_compute_tiers(sim)
	for u: BattleUnit in sim.units:
		if u == null:
			continue
		_jump_seen[u] = u.jump_seq
		if not _is_enabled(u.side):
			continue
		# 游侠 2 档：游侠攻击 +20%（按开战攻击四舍五入）。
		if _ranger_tier[u.side] >= 1 and _is_ranger(u):
			var bonus := int(round(float(u.atk) * ranger_atk_pct))
			if bonus != 0:
				_adjust(sim, u, {"atk": bonus})
				_ranger_atk_bonus[u] = int(_ranger_atk_bonus.get(u, 0)) + bonus
	# 鹰羽箭筒：开战时已攒 9 支箭（需能攒箭才有意义）。
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		var copies := (_relics[s] as Array).count(RELIC_QUIVER)
		if copies > 0 and _can_accumulate_side(s):
			_arrows[s] = int(_arrows[s]) + quiver_start_arrows * copies


func on_spawn(_sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	if u != null:
		_jump_seen[u] = u.jump_seq


func after_battle_start(_sim: BattleSim) -> void:
	pass


func on_tick(sim: BattleSim) -> void:
	_scan_jumps(sim)
	_expire_timed(sim)


func on_move(sim: BattleSim, u: BattleUnit) -> void:
	if u != null:
		_check_jump(sim, u)


func blocks_action(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null:
		return false
	if not _root_until.has(u):
		return false
	return sim.tick <= int(_root_until.get(u, -1))


func dodge_chance(_sim: BattleSim, attacker: BattleUnit, target: BattleUnit) -> float:
	if attacker == null or target == null or not target.is_alive():
		return 0.0
	if attacker.side == target.side or not _is_enabled(target.side):
		return 0.0
	if not _is_elf(target):
		return 0.0
	if _elf_tier[target.side] >= 2:
		return elf_dodge_tier2
	if _elf_tier[target.side] >= 1:
		return elf_dodge_tier1
	return 0.0


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	_on_basic_attack_common(sim, attacker, target, true)


func after_attack_dodged(sim: BattleSim, attacker: BattleUnit, target: BattleUnit) -> void:
	_on_basic_attack_common(sim, attacker, target, false)


func modify_basic_damage(_sim: BattleSim, attacker: BattleUnit, target: BattleUnit, amount: int) -> int:
	if attacker == null or target == null or amount <= 0:
		return amount
	if not _is_enabled(attacker.side):
		return amount
	# 穿甲弹：普攻和箭无视目标 20% 防御。
	if attacker.skill_id != SKILL_CHUANJIA:
		return amount
	var def := float(target.defense)
	var ignore := clampf(chuanjia_def_ignore_pct, 0.0, 1.0)
	var mult := (10.0 + def) / (10.0 + def * (1.0 - ignore))
	return maxi(1, int(round(float(amount) * mult)))


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u == null or u.is_token or not _is_enabled(u.side):
		return
	# 余矢：每次真正倒下向 3 名敌人各射 1 箭（100%）；复生后再倒下再触发。
	if u.skill_id == SKILL_YUSHI:
		var picks := _pick_targets(sim, u.side, yushi_arrows, null)
		for raw: Variant in picks:
			var t: BattleUnit = raw as BattleUnit
			if t == null or not t.is_alive():
				var foes := _living_foes(sim, u.side)
				if foes.is_empty():
					break
				t = foes[sim.rng.randi_range(0, foes.size() - 1)]
			sim.shoot_arrow(u, t, yushi_pct, 1.0)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null or not _is_enabled(u.side):
		return false
	match u.skill_id:
		SKILL_FENGYU:
			_cast_fengyu(sim, u)
			return true
		SKILL_CUIYU:
			_cast_cuiyu(sim, u)
			return true
	return false


# ---------------------------------------------------------------------------
# 查询接口
# ---------------------------------------------------------------------------

func ranger_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _ranger_tier[side]


func elf_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _elf_tier[side]


func arrow_count(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return int(_arrows[side])


func can_accumulate(side: int) -> bool:
	return _can_accumulate_side(side)


func is_ranger(u: BattleUnit) -> bool:
	return u != null and _is_enabled(u.side) and _is_ranger(u)


func is_elf(u: BattleUnit) -> bool:
	return u != null and _is_enabled(u.side) and _is_elf(u)


func elf_stacks(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_elf_stacks.get(u, 0))


func elf_extra_count(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_elf_tier2_counts.get(u, 0))


func volley_count(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return int(_volley_count[side])


func volley_in_progress(side: int) -> bool:
	if side < 0 or side > 1:
		return false
	return bool(_volley_ing[side])


func attack_count(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_basic_attacks.get(u, 0))


func root_until(u: BattleUnit) -> int:
	if u == null:
		return -1
	return int(_root_until.get(u, -1))


func speed_factor_for(u: BattleUnit, key: String) -> float:
	if u == null:
		return 1.0
	var m: Dictionary = _speed_fx.get(u, {})
	return float(m.get(key, 1.0))


## 条款「速胜奖」应发金币（默认关闭；我方获胜时按结束 tick；试玩入口不开）。
func swift_gold(side: int, win: bool, end_tick: int) -> int:
	if not swift_enabled or side != 0 or not win:
		return 0
	if end_tick <= swift_fast_ticks:
		return swift_fast_gold
	if end_tick <= swift_slow_ticks:
		return swift_slow_gold
	return 0


## 战斗结束清理：精确还原开战攻击加成与全部攻速效果，清空本场状态。
func clear_battle_effects(sim: BattleSim) -> void:
	if sim != null:
		for raw: Variant in _ranger_atk_bonus.keys().duplicate():
			if not (raw is BattleUnit):
				continue
			var add := int(_ranger_atk_bonus[raw])
			if add != 0:
				_adjust(sim, raw as BattleUnit, {"atk": -add})
		for raw2: Variant in _speed_fx.keys().duplicate():
			if not (raw2 is BattleUnit):
				continue
			var u := raw2 as BattleUnit
			var m: Dictionary = _speed_fx[raw2]
			for key: Variant in m.keys():
				var factor := float(m[key])
				if absf(factor - 1.0) > 1e-12:
					_adjust(sim, u, {"atk_speed_mult": 1.0 / factor})
	_reset_state()


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_ranger_tier = [0, 0]
	_elf_tier = [0, 0]
	_crown_team = [false, false]
	_arrows = [0, 0]
	_volley_ing = [false, false]
	_volley_count = [0, 0]
	_basic_attacks.clear()
	_elf_stacks.clear()
	_elf_tier2_counts.clear()
	_ranger_atk_bonus.clear()
	_speed_fx.clear()
	_timed_speed.clear()
	_root_until.clear()
	_jump_seen.clear()


func _is_enabled(side: int) -> bool:
	if side < 0 or side > 1 or side >= enabled.size():
		return false
	return bool(enabled[side])


func _compute_tiers(sim: BattleSim) -> void:
	_ranger_tier = [0, 0]
	_elf_tier = [0, 0]
	_crown_team = [false, false]
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		var units: Array = []
		for u: BattleUnit in sim.units:
			if u != null and u.side == s and not u.is_token and not u.summoned:
				units.append(u)
		var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[s])
		var rc := int((counts["class"] as Dictionary).get(RANGER_CLASS, {}).get("count", 0))
		var rt := 0
		for i: int in TIER_COUNTS.size():
			if rc >= int(TIER_COUNTS[i]):
				rt = i + 1
		if s == 0 and force_ranger_tier >= 0:
			rt = clampi(force_ranger_tier, 0, 2)
		_ranger_tier[s] = rt
		var ec := int((counts["race"] as Dictionary).get(ELF_RACE, {}).get("count", 0))
		var et := 0
		for i2: int in TIER_COUNTS.size():
			if ec >= int(TIER_COUNTS[i2]):
				et = i2 + 1
		if s == 0 and force_elf_tier >= 0:
			et = clampi(force_elf_tier, 0, 2)
		_elf_tier[s] = et
	for u2: BattleUnit in sim.units:
		if u2 == null or u2.is_token or u2.summoned or not _is_enabled(u2.side):
			continue
		if u2.equips.count(CROWN_ID) > 0:
			_crown_team[u2.side] = true


func _is_ranger(u: BattleUnit) -> bool:
	if u == null or u.is_token or u.summoned:
		return false
	return SynergyCalculator.unit_has_trait(u, "class", RANGER_CLASS, _chars_rows)


func _is_elf(u: BattleUnit) -> bool:
	if u == null or u.is_token or u.summoned:
		return false
	return SynergyCalculator.unit_has_trait(u, "race", ELF_RACE, _chars_rows)


func _can_accumulate_side(side: int) -> bool:
	if side < 0 or side > 1 or not _is_enabled(side):
		return false
	return _ranger_tier[side] >= 1 or _crown_team[side]


func _can_unit_accumulate(u: BattleUnit) -> bool:
	if u == null or u.is_token or u.summoned:
		return false
	if not _can_accumulate_side(u.side):
		return false
	return _is_ranger(u) or _crown_team[u.side]


func _living_foes(sim: BattleSim, side: int) -> Array:
	var out: Array = []
	for e: BattleUnit in sim.units:
		if e != null and e.can_be_hit() and e.side != side:
			out.append(e)
	return out


## 随机不重复选 n 个敌人；不够时从头（仍优先排除 skip，若敌人多于 1）。
func _pick_targets(sim: BattleSim, side: int, n: int, skip: BattleUnit) -> Array:
	var out: Array = []
	var pool: Array = []
	for _i: int in n:
		if pool.is_empty():
			pool = _living_foes(sim, side)
			if skip != null and pool.size() > 1:
				pool.erase(skip)
			if pool.is_empty():
				return out
		var j := sim.rng.randi_range(0, pool.size() - 1)
		out.append(pool[j])
		pool.remove_at(j)
	return out


func _nearest_other_foes(sim: BattleSim, attacker: BattleUnit, exclude: BattleUnit, count: int) -> Array:
	var cands: Array = []
	for i: int in sim.units.size():
		var e: BattleUnit = sim.units[i]
		if e == null or not e.can_be_hit() or e.side == attacker.side or e == exclude:
			continue
		var d := attacker.distance_to(e)
		if d > attacker.attack_range:
			continue
		cands.append({"unit": e, "d": d, "hp": e.hp, "idx": i})
	cands.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		if int(p["d"]) != int(q["d"]):
			return int(p["d"]) < int(q["d"])
		if int(p["hp"]) != int(q["hp"]):
			return int(p["hp"]) < int(q["hp"])
		return int(p["idx"]) < int(q["idx"])
	)
	var out: Array = []
	for j: int in mini(count, cands.size()):
		out.append(cands[j]["unit"])
	return out


func _add_arrows(sim: BattleSim, side: int, n: int) -> void:
	if n <= 0 or not _can_accumulate_side(side):
		return
	if _volley_ing[side]:
		return
	_arrows[side] = int(_arrows[side]) + n
	if int(_arrows[side]) >= arrows_needed:
		_arrows[side] = int(_arrows[side]) - arrows_needed
		_start_volley(sim, side)


func _start_volley(sim: BattleSim, side: int, only_self: BattleUnit = null, scale: float = 1.0,
		self_only: bool = false) -> void:
	if sim == null or role_guard_fail(side):
		return
	if _volley_ing[side]:
		return
	var shooters: Array = []
	if self_only:
		if only_self != null and only_self.is_alive() and not only_self.is_token and not only_self.summoned:
			shooters.append(only_self)
	elif only_self != null:
		if only_self.is_alive():
			shooters.append(only_self)
	else:
		for raw: BattleUnit in sim.units:
			if raw == null or raw.side != side or not raw.is_alive():
				continue
			if raw.is_token or raw.summoned:
				continue
			if _is_ranger(raw) or _crown_team[side]:
				shooters.append(raw)
	if shooters.is_empty():
		return
	_volley_ing[side] = true
	_volley_count[side] = int(_volley_count[side]) + 1
	sim._emit("on_volley_start", {"units": sim.units, "side": side, "shooter": only_self})
	var tier := _ranger_tier[side]
	for raw2: Variant in shooters:
		var u: BattleUnit = raw2 as BattleUnit
		if u == null:
			continue
		var n := 0
		if self_only:
			n = cuiyu_self_arrows
		elif _is_ranger(u):
			n = arrows_per_ranger_tier2 if tier >= 2 else arrows_per_ranger
		else:
			n = arrows_per_crown_non_ranger
		var picks := _pick_targets(sim, side, n, null)
		for raw3: Variant in picks:
			if not u.is_alive():
				break
			var foes := _living_foes(sim, side)
			if foes.is_empty():
				break
			var t: BattleUnit = raw3 as BattleUnit
			if t == null or not t.is_alive():
				t = foes[sim.rng.randi_range(0, foes.size() - 1)]
			sim.shoot_arrow(u, t, arrow_pct, scale)
	_volley_ing[side] = false
	sim._emit("on_volley_end", {"units": sim.units, "side": side})


func role_guard_fail(side: int) -> bool:
	return side < 0 or side > 1 or not _is_enabled(side)


func _on_basic_attack_common(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, hit: bool) -> void:
	if sim == null or attacker == null or attacker.side < 0 or attacker.side > 1:
		return
	if not _is_enabled(attacker.side):
		return
	if not attacker.is_alive():
		return
	var side := attacker.side
	var count := int(_basic_attacks.get(attacker, 0)) + 1
	_basic_attacks[attacker] = count
	# 1) 精灵：每次普攻（含被躲掉的、多打的）攻速 +4%，最多 8 层；4 档满层后每第 3 次正常普攻请求多打 1 下。
	if _elf_tier[side] >= 1 and _is_elf(attacker):
		var st := int(_elf_stacks.get(attacker, 0))
		if st < elf_max_stacks:
			st += 1
			_elf_stacks[attacker] = st
			_set_speed_bonus(sim, attacker, "elf", elf_speed_step * float(st))
		elif _elf_tier[side] >= 2 and not sim.is_extra_attack():
			var k := int(_elf_tier2_counts.get(attacker, 0)) + 1
			_elf_tier2_counts[attacker] = k
			if k % maxi(1, elf_tier2_every) == 0:
				sim.request_extra_attack(attacker)
	# 2) 连珠：每第 2 次普攻额外射 1/2/4 支（按星级），每支 50%，优先不射当前目标。
	var extra_accum := 0
	if attacker.skill_id == SKILL_LIANZHU and count % 2 == 0:
		var idx := clampi(maxi(1, attacker.star) - 1, 0, lianzhu_by_star.size() - 1)
		var n2 := int(lianzhu_by_star[idx])
		var picks := _pick_targets(sim, side, n2, target)
		for raw: Variant in picks:
			if not attacker.is_alive():
				break
			var t: BattleUnit = raw as BattleUnit
			if t == null or not t.is_alive():
				var foes := _living_foes(sim, side)
				if foes.is_empty():
					break
				t = foes[sim.rng.randi_range(0, foes.size() - 1)]
			sim.shoot_arrow(attacker, t, lianzhu_pct, 1.0)
			if _is_ranger(attacker) and _can_accumulate_side(side):
				extra_accum += 1
	# 3) 万箭弓：每次普攻后射程内最近的其他 2 名敌人各中 1 箭（40%）；能攒箭时每支多攒 1 支。
	var bows := attacker.equips.count(WANJIAN_ID)
	if bows > 0:
		for _b: int in bows:
			if not attacker.is_alive():
				break
			var others := _nearest_other_foes(sim, attacker, target, wanjian_splash_count)
			for raw2: Variant in others:
				if not attacker.is_alive():
					break
				var t2: BattleUnit = raw2 as BattleUnit
				if t2 == null or not t2.is_alive():
					continue
				sim.shoot_arrow(attacker, t2, wanjian_splash_pct, 1.0)
				if _can_unit_accumulate(attacker):
					extra_accum += 1
	# 4) 缠根：打中的敌人攻速 -20%，3 秒，刷新不叠加（多名守卫也不叠加）。
	if hit and target != null and target.is_alive() and attacker.skill_id == SKILL_CHANGEN:
		_apply_timed_speed(sim, target, "root_hit", -root_hit_slow_pct, root_hit_ticks)
	# 5) 攒箭：本人能攒箭时普攻 +1，连珠/万箭弓的每支箭再 +1；满 10 减 10 并齐射。
	var gain := 0
	if _can_unit_accumulate(attacker):
		gain += 1 + extra_accum
	if gain > 0:
		_add_arrows(sim, side, gain)


func _cast_fengyu(sim: BattleSim, u: BattleUnit) -> void:
	var cands: Array = []
	for i: int in sim.units.size():
		var a: BattleUnit = sim.units[i]
		if a == null or a.side != u.side or not a.is_alive():
			continue
		cands.append({
			"unit": a, "ratio": float(a.hp) / float(maxi(1, a.max_hp)), "idx": i,
		})
	cands.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		if absf(float(p["ratio"]) - float(q["ratio"])) > 1e-12:
			return float(p["ratio"]) < float(q["ratio"])
		return int(p["idx"]) < int(q["idx"])
	)
	var scale := sim.cast_scale(u)
	for j: int in mini(fengyu_attackers, cands.size()):
		var t: BattleUnit = cands[j]["unit"] as BattleUnit
		var amount := maxi(1, int(round(float(t.max_hp) * fengyu_heal_pct * scale)))
		sim.heal(u, t, amount)
		_apply_timed_speed(sim, t, "bless", fengyu_speed_pct, fengyu_speed_ticks)


func _cast_cuiyu(sim: BattleSim, u: BattleUnit) -> void:
	var scale := sim.cast_scale(u)
	if _can_accumulate_side(u.side):
		_start_volley(sim, u.side, null, scale, false)
	else:
		_start_volley(sim, u.side, u, scale, true)


func _scan_jumps(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units:
		if u != null and u.is_alive():
			_check_jump(sim, u)


func _check_jump(sim: BattleSim, u: BattleUnit) -> void:
	var seen := int(_jump_seen.get(u, 0))
	if u.jump_seq <= seen:
		return
	_jump_seen[u] = u.jump_seq
	if not _is_enabled(u.side):
		return
	var best := 0
	var src_guard: BattleUnit = null
	for g: BattleUnit in sim.units:
		if g == null or not g.is_alive() or g.side == u.side:
			continue
		if not _is_enabled(g.side):
			continue
		if g.skill_id != SKILL_CHANGEN or g.is_token or g.summoned:
			continue
		var idx := clampi(maxi(1, g.star) - 1, 0, root_jump_ticks_by_star.size() - 1)
		var ticks := int(root_jump_ticks_by_star[idx])
		if ticks > best:
			best = ticks
			src_guard = g
	if best <= 0:
		return
	var until := sim.tick + best
	var prev := int(_root_until.get(u, -1))
	if until > prev:
		_root_until[u] = until
	sim._emit("on_root", {
		"units": sim.units, "owner": u, "unit": u, "target": u,
		"attacker": src_guard, "source": src_guard, "ticks": best,
	})


func _expire_timed(sim: BattleSim) -> void:
	for raw: Variant in _timed_speed.keys().duplicate():
		if not (raw is BattleUnit):
			_timed_speed.erase(raw)
			continue
		var u := raw as BattleUnit
		var d: Dictionary = _timed_speed[raw]
		for key: Variant in d.keys().duplicate():
			if sim.tick > int(d[key]):
				d.erase(key)
				_set_speed_bonus(sim, u, str(key), 0.0)
		if d.is_empty():
			_timed_speed.erase(raw)
	for raw2: Variant in _root_until.keys().duplicate():
		if sim.tick > int(_root_until[raw2]):
			_root_until.erase(raw2)


func _apply_timed_speed(sim: BattleSim, u: BattleUnit, key: String, bonus: float, ticks: int) -> void:
	if u == null:
		return
	_set_speed_bonus(sim, u, key, bonus)
	var d: Dictionary = _timed_speed.get(u, {})
	d[key] = sim.tick + ticks
	_timed_speed[u] = d


func _set_speed_bonus(sim: BattleSim, u: BattleUnit, key: String, bonus: float) -> void:
	var factor := 1.0
	if absf(1.0 + bonus) > 1e-12:
		factor = 1.0 / (1.0 + bonus)
	_set_speed_factor(sim, u, key, factor)


func _set_speed_factor(sim: BattleSim, u: BattleUnit, key: String, factor: float) -> void:
	if u == null:
		return
	var m: Dictionary = _speed_fx.get(u, {})
	var old := float(m.get(key, 1.0))
	if absf(factor - old) <= 1e-12:
		if absf(factor - 1.0) <= 1e-12 and m.has(key):
			m.erase(key)
			if m.is_empty():
				_speed_fx.erase(u)
			else:
				_speed_fx[u] = m
		return
	_adjust(sim, u, {"atk_speed_mult": factor / old})
	if absf(factor - 1.0) <= 1e-12:
		m.erase(key)
	else:
		m[key] = factor
	if m.is_empty():
		_speed_fx.erase(u)
	else:
		_speed_fx[u] = m


func _adjust(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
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
