class_name ArcaneRules
extends BattleRule
## 奥术超载（法师）规则 v0.8：2/4/6 法师羁绊（回蓝+连放 / 伤害回血 / 连放上限）、
## 连放与反噬、角色技能（导能/奥术飞弹/剑咏护壁/奥术洪流）、5 件装备、遗物星辰沙漏与条款高危附加费。
## 双方通用；羁绊人数只在开战时用 SynergyCalculator.count_traits 算一次（含法师转）。
## 角色判断走 skill_id；数值全部为 var，模拟/测试可覆盖。

const MAGE_CLASS := "法师"
const TIER_COUNTS := [2, 4, 6]

const SKILL_CONDUIT := "SKL_037"    ## 导能（符文学徒）
const SKILL_MISSILES := "SKL_038"   ## 奥术飞弹（精灵法师）
const SKILL_BLADEWARD := "SKL_039"  ## 剑咏护壁（剑咏者）
const SKILL_TORRENT := "SKL_040"    ## 奥术洪流（奥术宗师）

const STAFF_ID := "EQP_056"        ## 聚能法杖
const ROBE_ID := "EQP_057"         ## 秘银法袍
const ECHO_ID := "EQP_058"         ## 无尽回响
const MAGE_TRANS_ID := "EQP_059"   ## 法师转
const ARCANE_CROWN_ID := "EQP_060" ## 奥术王冠

const RELIC_HOURGLASS := "REL_011" ## 星辰沙漏

## 测试强制档位（只作用于 side 0）：-1 自动，0 无，1=2 档，2=4 档，3=6 档。
var force_mage_tier: int = -1
## 可关掉某一方的全部奥术规则（羁绊、装备、遗物、技能全部不生效）。
var enabled: Array = [true, true]

## 羁绊与连放数值。
var mage_regen_per_sec: float = 5.0
var chain_damage_scale: float = 0.6
var chain_count_by_tier: Array = [0, 1, 1, 2]
var chain_hp_pct: float = 0.5
var backlash_pct: float = 0.08
var heal_pct: float = 0.15
var endless_chains: int = 4
var crown_extra_chains: int = 1
var chain_skip_skills: Array = ["SKL_016", "SKL_027"]

## 角色技能数值。
var conduit_atk_mult: float = 1.0
var conduit_mana_by_star: Array = [30, 40, 50]
var conduit_radius: int = 1
var missiles_by_star: Array = [4, 5, 7]
var missiles_atk_mult: float = 0.8
var bladeward_pct: float = 0.15
var bladeward_allies: int = 2
var torrent_base: int = 3
var torrent_cap: int = 10
var torrent_atk_mult: float = 0.6

## 装备 / 遗物数值。
var staff_cast_bonus: float = 0.15
var robe_open_pct: float = 0.30
var robe_cast_pct: float = 0.12
var echo_cast_bonus: float = 0.15
var echo_mana_refund: int = 20
var hourglass_mana: int = 30

## 条款「高危附加费」（默认关闭）：我方因反噬或献血实际失去的生命，
## 每 4 点 1 金，每场最多 30 金，向下取整，结算时发。护盾挡掉的不算。
var surcharge_enabled: bool = false
var surcharge_step: int = 4
var surcharge_cap: int = 30

var _chars_rows: Array = []
var _relics: Array = [[], []]
var _tier: Array[int] = [0, 0]
var _crown_team: Array[bool] = [false, false]
## 开战回蓝的增量（精确还原）：unit -> float
var _regen_added: Dictionary = {}
## 本场全队已放技能次数（含连放，双方各记各的）
var _cast_count: Array[int] = [0, 0]
## 每次施法给携带者叠加的技能伤害加成（聚能法杖 / 无尽回响，按件）：unit -> float
var _gear_bonus: Dictionary = {}
## 高危附加费累计实际扣血（反噬 + 献血）：按 side
var _surcharge_loss: Array[int] = [0, 0]
## 倒下次数（检测“从施法开始到现在没有倒下过”）
var _death_count: Dictionary = {}
var _cast_death_mark: Dictionary = {}
## 4 档回血重入保护
var _healing: bool = false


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
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		for u: BattleUnit in sim.units:
			if u != null and u.side == s and u.equips.count(ARCANE_CROWN_ID) > 0:
				_crown_team[s] = true
	# 2 档：有法力条的法师每秒 +5 法力（0.5/tick，尊重 no_mana_gain）。
	var gain_per_tick := mage_regen_per_sec / 10.0
	for u: BattleUnit in sim.units:
		if u == null or u.is_token or not _is_enabled(u.side):
			continue
		if _tier[u.side] >= 1 and _is_mage(u) and u.max_mana > 0 and not u.no_mana_gain:
			if absf(gain_per_tick) > 1e-12:
				_adjust(sim, u, {"mana_regen": gain_per_tick})
				_regen_added[u] = float(_regen_added.get(u, 0.0)) + gain_per_tick
	# 星辰沙漏：开战时本方所有法师（含法师转）+30 法力，不超过上限，不要求羁绊。
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		var copies := (_relics[s] as Array).count(RELIC_HOURGLASS)
		if copies <= 0:
			continue
		for u: BattleUnit in sim.units:
			if u == null or u.side != s or u.is_token:
				continue
			if not _is_mage(u) or u.max_mana <= 0 or u.no_mana_gain:
				continue
			u.mana = mini(u.max_mana, u.mana + hourglass_mana * copies)


func after_battle_start(sim: BattleSim) -> void:
	# 秘银法袍：开战护盾按最终开战最大生命 30%（按件相加）。
	for u: BattleUnit in sim.units:
		if u == null or not u.is_alive() or not _is_enabled(u.side):
			continue
		var copies := u.eqp_count(ROBE_ID)
		if copies <= 0:
			continue
		var amount := int(round(float(u.max_hp) * robe_open_pct * float(copies)))
		if amount > 0:
			u.shield += amount


func on_death_pre(_sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u != null:
		_death_count[u] = int(_death_count.get(u, 0)) + 1


func on_cast_start(_sim: BattleSim, u: BattleUnit) -> void:
	if u != null:
		_cast_death_mark[u] = int(_death_count.get(u, 0))


func on_pay_blood(_sim: BattleSim, u: BattleUnit, amount: int) -> void:
	if u == null or amount <= 0 or not _is_enabled(u.side):
		return
	if surcharge_enabled:
		_surcharge_loss[u.side] = int(_surcharge_loss[u.side]) + amount


func on_backlash(_sim: BattleSim, u: BattleUnit, hp_loss: int, _absorbed: int) -> void:
	if u == null or not _is_enabled(u.side):
		return
	if surcharge_enabled and hp_loss > 0:
		_surcharge_loss[u.side] = int(_surcharge_loss[u.side]) + hp_loss


func skill_damage_bonus(_sim: BattleSim, u: BattleUnit) -> float:
	if u == null or not _is_enabled(u.side):
		return 0.0
	return float(_gear_bonus.get(u, 0.0))


## 4 档：法师造成实际扣血后，把 15% 治疗给生命比例最低的存活队友（含自己，满血不算）。
func after_damage(sim: BattleSim, src: BattleUnit, _target: BattleUnit, actual_loss: int) -> void:
	if _healing or src == null or actual_loss <= 0:
		return
	if not _is_enabled(src.side) or _tier[src.side] < 2 or not _is_mage(src):
		return
	var best: BattleUnit = null
	for a: BattleUnit in sim.units:
		if a == null or a.side != src.side or not a.is_alive():
			continue
		if a.hp >= a.max_hp:
			continue
		if best == null or float(a.hp) / float(maxi(1, a.max_hp)) \
				< float(best.hp) / float(maxi(1, best.max_hp)):
			best = a
	if best == null:
		return
	var amount := maxi(1, int(round(float(actual_loss) * heal_pct)))
	_healing = true
	var healed := sim.heal(src, best, amount)
	_healing = false
	if healed > 0:
		sim._emit("on_arcane_heal", {
			"units": sim.units, "unit": best, "source": src, "amount": healed,
		})


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null or not _is_enabled(u.side):
		return false
	match u.skill_id:
		SKILL_CONDUIT:
			_cast_conduit(sim, u)
			return true
		SKILL_MISSILES:
			_cast_missiles(sim, u)
			return true
		SKILL_BLADEWARD:
			_cast_bladeward(sim, u)
			return true
		SKILL_TORRENT:
			_cast_torrent(sim, u)
			return true
	return false


## 正常施法全部结算后触发连放循环（连放本身不调用 after_cast）。
func after_cast(sim: BattleSim, u: BattleUnit) -> void:
	if u == null or not _is_enabled(u.side):
		return
	# 1) 记 1 次施法（全队计数、装备叠加、法袍护盾），再返还无尽回响的法力。
	_record_cast(u)
	_refund_echo(u)
	# 2) 算连放次数上限 n。
	var tier := _tier[u.side]
	var is_mage := _is_mage(u)
	var has_crown := _crown_team[u.side]
	var n := 0
	if is_mage or has_crown:
		n = int(chain_count_by_tier[clampi(tier, 0, chain_count_by_tier.size() - 1)])
		if u.equips.count(ECHO_ID) > 0 and tier >= 1:
			n = endless_chains
		if has_crown:
			n += crown_extra_chains
	if n <= 0:
		return
	var start_deaths := int(_cast_death_mark.get(u, int(_death_count.get(u, 0))))
	# 3) 循环：每轮先检查全部条件。
	for _i: int in n:
		if not u.is_alive():
			break
		if int(_death_count.get(u, 0)) != start_deaths:
			break
		if not _has_alive_enemy(sim, u.side):
			break
		if float(u.hp) * 2.0 <= float(u.max_hp) * (chain_hp_pct * 2.0):
			break
		if chain_skip_skills.has(u.skill_id):
			break
		# 4) 连放 → 记 1 次施法（不返还法力）→ 反噬。
		sim.recast(u, chain_damage_scale)
		_record_cast(u)
		if not u.is_alive():
			break
		if int(_death_count.get(u, 0)) != start_deaths:
			break
		var amount := maxi(1, int(round(float(u.max_hp) * backlash_pct)))
		sim.apply_backlash(u, amount)


# ---------------------------------------------------------------------------
# 查询接口
# ---------------------------------------------------------------------------

func mage_tier(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _tier[side]


func cast_count(side: int) -> int:
	if side < 0 or side > 1:
		return 0
	return _cast_count[side]


func gear_bonus(u: BattleUnit) -> float:
	if u == null:
		return 0.0
	return float(_gear_bonus.get(u, 0.0))


func surcharge_loss(side: int = 0) -> int:
	if side < 0 or side > 1:
		return 0
	return _surcharge_loss[side]


## 高危附加费应发金币（向下取整，每场上限 30；未开启返回 0）。
func surcharge_gold(side: int = 0) -> int:
	if not surcharge_enabled or side < 0 or side > 1:
		return 0
	return mini(surcharge_cap, int(_surcharge_loss[side]) / maxi(1, surcharge_step))


## 该单位是否可以连放（界面过半线用；不含当前血量条件）。
func can_chain(u: BattleUnit) -> bool:
	if u == null or u.is_token or not _is_enabled(u.side):
		return false
	if u.max_mana <= 0 or u.skill_id == "" or chain_skip_skills.has(u.skill_id):
		return false
	if _is_mage(u) and _tier[u.side] >= 1:
		return true
	return _crown_team[u.side]


## 是否法师（含法师转；走职业羁绊判定）。
func is_mage(u: BattleUnit) -> bool:
	return _is_mage(u)


## 战斗结束清理：精确还原开战回蓝，清空本场计数。
func clear_battle_effects(sim: BattleSim) -> void:
	if sim != null:
		for raw: Variant in _regen_added.keys().duplicate():
			if not (raw is BattleUnit):
				continue
			var amount := float(_regen_added[raw])
			if absf(amount) > 1e-12:
				_adjust(sim, raw as BattleUnit, {"mana_regen": -amount})
	_regen_added.clear()
	_gear_bonus.clear()
	_cast_count = [0, 0]
	_surcharge_loss = [0, 0]
	_death_count.clear()
	_cast_death_mark.clear()
	_healing = false


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_tier = [0, 0]
	_crown_team = [false, false]
	_regen_added.clear()
	_cast_count = [0, 0]
	_gear_bonus.clear()
	_surcharge_loss = [0, 0]
	_death_count.clear()
	_cast_death_mark.clear()
	_healing = false


func _is_enabled(side: int) -> bool:
	if side < 0 or side > 1 or side >= enabled.size():
		return false
	return bool(enabled[side])


func _compute_tiers(sim: BattleSim) -> void:
	_tier = [0, 0]
	for s: int in [0, 1]:
		if not _is_enabled(s):
			continue
		var units: Array = []
		for u: BattleUnit in sim.units:
			if u != null and u.side == s:
				units.append(u)
		var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[s])
		var count := int((counts["class"] as Dictionary).get(MAGE_CLASS, {}).get("count", 0))
		var tier := 0
		for i: int in TIER_COUNTS.size():
			if count >= int(TIER_COUNTS[i]):
				tier = i + 1
		if s == 0 and force_mage_tier >= 0:
			tier = clampi(force_mage_tier, 0, 3)
		_tier[s] = tier


func _is_mage(u: BattleUnit) -> bool:
	if u == null or u.is_token:
		return false
	return SynergyCalculator.unit_has_trait(u, "class", MAGE_CLASS, _chars_rows)


func _has_alive_enemy(sim: BattleSim, side: int) -> bool:
	for e: BattleUnit in sim.units:
		if e != null and e.side != side and e.is_alive():
			return true
	return false


func _record_cast(u: BattleUnit) -> void:
	var side := u.side
	_cast_count[side] = int(_cast_count[side]) + 1
	# 聚能法杖（full）按 eqp_count；无尽回响（attr）只翻属性，效果不翻倍。
	var staff := u.eqp_count(STAFF_ID)
	var echo := u.equips.count(ECHO_ID)
	if staff > 0 or echo > 0:
		var add := staff_cast_bonus * float(staff) + echo_cast_bonus * float(echo)
		_gear_bonus[u] = float(_gear_bonus.get(u, 0.0)) + add
	var robes := u.eqp_count(ROBE_ID)
	if robes > 0 and u.is_alive():
		var shield := int(round(float(u.max_hp) * robe_cast_pct * float(robes)))
		if shield > 0:
			u.shield += shield


func _refund_echo(u: BattleUnit) -> void:
	var echoes := u.equips.count(ECHO_ID)
	if echoes <= 0 or not u.is_alive():
		return
	if u.no_mana_gain or u.max_mana <= 0:
		return
	u.mana = mini(u.max_mana, u.mana + echo_mana_refund * echoes)


func _living_foes(sim: BattleSim, side: int) -> Array:
	var out: Array = []
	for e: BattleUnit in sim.units:
		if e != null and e.side != side and e.can_be_hit():
			out.append(e)
	return out


func _volley(sim: BattleSim, u: BattleUnit, count: int, atk_mult: float) -> void:
	for _i: int in count:
		if not u.is_alive():
			return
		var foes := _living_foes(sim, u.side)
		if foes.is_empty():
			return
		var pick := int(sim.rng.randi_range(0, foes.size() - 1))
		var t: BattleUnit = foes[pick]
		var mult := sim.skill_damage_multiplier(u)
		var dmg := maxi(1, int(round(float(u.atk) * atk_mult * mult)))
		sim.deal_skill_damage(u, t, dmg)


func _cast_conduit(sim: BattleSim, u: BattleUnit) -> void:
	var target := BattleSim.select_move_target(u, sim.units)
	if target != null:
		var mult := sim.skill_damage_multiplier(u)
		var dmg := maxi(1, int(round(float(u.atk) * conduit_atk_mult * mult)))
		sim.deal_skill_damage(u, target, dmg)
	var idx := clampi(maxi(1, u.star) - 1, 0, conduit_mana_by_star.size() - 1)
	var amount := int(conduit_mana_by_star[idx])
	var best: BattleUnit = null
	for a: BattleUnit in sim.units:
		if a == null or a == u or a.side != u.side or not a.is_alive() or a.is_token:
			continue
		if a.distance_to(u) > conduit_radius:
			continue
		if not _is_mage(a):
			continue
		if a.skill_id == SKILL_CONDUIT:
			continue
		if a.max_mana <= 0 or a.mana >= a.max_mana or a.no_mana_gain:
			continue
		if best == null or float(a.mana) / float(a.max_mana) \
				> float(best.mana) / float(best.max_mana):
			best = a
	if best != null:
		best.mana = mini(best.max_mana, best.mana + amount)


func _cast_missiles(sim: BattleSim, u: BattleUnit) -> void:
	var idx := clampi(maxi(1, u.star) - 1, 0, missiles_by_star.size() - 1)
	_volley(sim, u, int(missiles_by_star[idx]), missiles_atk_mult)


func _cast_bladeward(sim: BattleSim, u: BattleUnit) -> void:
	var pct := bladeward_pct * sim.cast_scale(u)
	var self_amount := int(round(float(u.max_hp) * pct))
	if self_amount > 0:
		u.shield += self_amount
	var cands: Array = []
	for i: int in sim.units.size():
		var a: BattleUnit = sim.units[i]
		if a == null or a == u or a.side != u.side or not a.is_alive():
			continue
		cands.append({
			"unit": a, "mage": 0 if _is_mage(a) else 1,
			"ratio": float(a.hp) / float(maxi(1, a.max_hp)), "idx": i,
		})
	cands.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		if int(p["mage"]) != int(q["mage"]):
			return int(p["mage"]) < int(q["mage"])
		if absf(float(p["ratio"]) - float(q["ratio"])) > 1e-12:
			return float(p["ratio"]) < float(q["ratio"])
		return int(p["idx"]) < int(q["idx"])
	)
	for j: int in mini(bladeward_allies, cands.size()):
		var t: BattleUnit = cands[j]["unit"]
		var amount := int(round(float(t.max_hp) * pct))
		if amount > 0:
			t.shield += amount


func _cast_torrent(sim: BattleSim, u: BattleUnit) -> void:
	var n := mini(torrent_base + int(_cast_count[u.side]), torrent_cap)
	_volley(sim, u, n, torrent_atk_mult)


func _adjust(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
	if u == null:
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
	if delta.has("mana_regen"):
		u.mana_regen = maxf(0.0, u.mana_regen + float(delta["mana_regen"]))
	if delta.has("max_hp"):
		var old_max := u.max_hp
		u.max_hp = maxi(1, u.max_hp + int(round(float(delta["max_hp"]))))
		if was_dead:
			u.hp = 0
		else:
			u.hp = clampi(u.hp + (u.max_hp - old_max), 0, u.max_hp)
