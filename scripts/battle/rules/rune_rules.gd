class_name RuneRules
extends BattleRule
## 符文工坊（矮人 + 战士 + 重甲）规则：
## 矮人 2/4/6（生命防御 / 核心装备属性翻倍 / 效果翻倍）、战士 2/4（攻击、重击、横扫、吸血）、
## 重甲 2/4（防御、普攻伤害）、4 个技能（趁手/临摹/蛮力/淬火）、7 件装备（070~076）、
## 遗物祖传铁砧与条款财产险。
## 双方通用；角色判断一律走 skill_id / SynergyCalculator；数值全部为 var。
## 绝不往 equips 里追加第二件：效果翻倍统一写 BattleUnit.rune_extra。

const DWARF_RACE := "矮人"
const WARRIOR_CLASS := "战士"
const HEAVY_CLASS := "重甲"

const SKILL_SHUPING := "SKL_047"   ## 趁手（矮人斧手）
const SKILL_LINMO := "SKL_048"     ## 临摹（符文剑士）
const SKILL_MANLI := "SKL_049"     ## 蛮力（矮人勇士）
const SKILL_CUIHUO := "SKL_050"    ## 淬火（符文大匠）

const AXE_ID := "EQP_070"          ## 开山斧
const CHARM_ID := "EQP_071"        ## 符文护符
const HAMMER_ID := "EQP_072"       ## 符文战锤
const DWARF_TRANS_ID := "EQP_073"  ## 矮人转
const WARRIOR_TRANS_ID := "EQP_074" ## 战士转
const HEAVY_TRANS_ID := "EQP_075"  ## 重甲转
const CROWN_ID := "EQP_076"        ## 符文王冠
const RELIC_ANVIL := "REL_013"     ## 祖传铁砧

## A3 翻倍分类表（唯一出处）：没登记的装备一律当 attr。
const FULL_IDS: Array[String] = [
	"EQP_007", "EQP_008", "EQP_010", "EQP_011", "EQP_012", "EQP_013", "EQP_015",
	"EQP_017", "EQP_018", "EQP_019", "EQP_021", "EQP_022", "EQP_024", "EQP_025",
	"EQP_026", "EQP_027", "EQP_028", "EQP_029", "EQP_038", "EQP_039", "EQP_046",
	"EQP_047", "EQP_048", "EQP_049", "EQP_050", "EQP_051", "EQP_056", "EQP_057",
	"EQP_061", "EQP_068", "EQP_069", "EQP_071",
]
const PART_IDS: Array[String] = ["EQP_036", "EQP_052", "EQP_070", "EQP_072"]
const ATTR_IDS: Array[String] = [
	"EQP_001", "EQP_002", "EQP_003", "EQP_004", "EQP_005", "EQP_006",
	"EQP_009", "EQP_014", "EQP_016", "EQP_020", "EQP_023", "EQP_030",
	"EQP_033", "EQP_037", "EQP_058", "EQP_062", "EQP_063", "EQP_067", "EQP_077",
]
const NONE_IDS: Array[String] = [
	"EQP_031", "EQP_032", "EQP_034", "EQP_040", "EQP_042", "EQP_043",
	"EQP_053", "EQP_054", "EQP_059", "EQP_064", "EQP_065",
	"EQP_035", "EQP_041", "EQP_044", "EQP_045", "EQP_055", "EQP_060", "EQP_066",
	"EQP_073", "EQP_074", "EQP_075", "EQP_076",
]
const RARITY_PRICE := {"基础": 20, "优质": 60, "传说": 200, "神话": 400}

## 测试/模拟强制档位（-1 自动，只作用 side 0）。
var force_dwarf_tier: int = -1
var force_warrior_tier: int = -1
var force_heavy_tier: int = -1
## "auto" / "none" / "attr" / "all"（只作用 side 0；供模拟对照）。
var force_double: String = "auto"
## 可关掉某一方的全部符文规则。
var enabled: Array = [true, true]

## 羁绊数值。
var dwarf_hp_pct: float = 0.10
var dwarf_def: int = 2
var warrior_atk_pct: float = 0.25
var heavy_def_tier1: int = 4
var heavy_def_tier2: int = 8
var heavy_dmg_per_def: float = 0.025
var heavy_dmg_cap: float = 0.60

## 重击 / 横扫数值。
var warrior_heavy_every: int = 3
var brute_heavy_every: int = 2
var axe_heavy_every: int = 4
var heavy_pct: float = 0.60
var heavy_pct_tier2: float = 1.00
var heavy_gear_bonus: float = 0.30
var sweep_pct: float = 0.60
var heavy_lifesteal_pct: float = 0.30

## 技能数值。
var shuping_by_star: Array = [0.04, 0.06, 0.09]
var shuping_max_items: int = 6
var linmo_pct: float = 0.40
var cuihuo_shield_pct: float = 0.30
var cuihuo_forge_times: int = 4

## 新装备数值。
var hamlet_hp_pct: float = 0.08       ## 符文护符/战锤：每件其他装备最大生命 +8%、防御 +2
var hamlet_def: int = 2
var hammer_shield_pct: float = 0.08   ## 符文战锤：每次重击后最大生命 8% 护盾
var dwarf_trans_dmg_pct: float = 0.08 ## 矮人转：每件其他装备伤害 +8%
var heavy_trans_def_step: int = 1     ## 重甲转：每次受到普攻防御 +1，最多 +8
var heavy_trans_def_max: int = 8

## 条款「财产险」（默认关闭）：战败时按开战核心装备总价返钱；正式数值在 data/clauses.json。
var property_insurance_enabled: bool = false
var property_insurance_pct: float = 0.10
var property_insurance_cap: int = 30

var _chars_rows: Array = []
var _relics: Array = [[], []]
var _dwarf_tier: Array[int] = [0, 0]
var _warrior_tier: Array[int] = [0, 0]
var _heavy_tier: Array[int] = [0, 0]
var _core: Array = [null, null]
var _double_attr: Array[bool] = [false, false]
var _double_eff: Array[bool] = [false, false]
var _entry_index: Dictionary = {}

## 本规则累计改过的属性（精确还原）：unit -> {atk, defense, max_hp, skill_amp, mana, speed_factor}
var _stat_delta: Dictionary = {}
## 核心翻倍部分（铁砧转移时只收回这一份）：unit -> 与 _stat_delta 同结构 + {speed_pct, extra}
var _core_double: Dictionary = {}
## 本规则额外累加的攻速百分比（用于与真实装备攻速相加后换算）。
var _extra_speed_pct: Dictionary = {}
## 普攻计数 / 本次是否重击 / 淬火剩余重击次数 / 重甲转防御层数。
var _basic_counts: Dictionary = {}
var _heavy_this: Dictionary = {}
var _forge_left: Dictionary = {}
var _heavy_trans_def: Dictionary = {}
var _anvil_used: Array[bool] = [false, false]
var _property_payout: Array[int] = [0, 0]
## 统计（模拟/报告用）：重击吸血实际回复量合计。
var heavy_heal_total: int = 0
var _equip_rule_ref: EquipRules = null
var _fallback_equip_rule: EquipRules = null


func _init(p_rows: Dictionary = {}) -> void:
	_chars_rows = p_rows.get("characters", RuleData.table("characters"))


# ---------------------------------------------------------------------------
# 分类 / 核心选择（界面与战斗共用）
# ---------------------------------------------------------------------------

static func is_registered(eqp_id: String) -> bool:
	return FULL_IDS.has(eqp_id) or PART_IDS.has(eqp_id) or ATTR_IDS.has(eqp_id) or NONE_IDS.has(eqp_id)


static func rune_category(eqp_id: String) -> String:
	if FULL_IDS.has(eqp_id):
		return "full"
	if PART_IDS.has(eqp_id):
		return "part"
	if NONE_IDS.has(eqp_id):
		return "none"
	# ATTR_IDS 与未登记 id 一律只翻属性
	return "attr"


static func equip_price(eqp_id: String) -> int:
	var row: Variant = RuleData.index("equipment").get(eqp_id, {})
	if not (row is Dictionary):
		return 0
	var rarity := str((row as Dictionary).get("rarity", ""))
	return int(RARITY_PRICE.get(rarity, 0))


static func equip_total_price(u: BattleUnit) -> int:
	if u == null:
		return 0
	var total := 0
	for raw: Variant in u.equips:
		total += equip_price(str(raw))
	return total


static func _candidate_better(a: Dictionary, b: Dictionary, side: int) -> bool:
	var ua: BattleUnit = a["u"] as BattleUnit
	var ub: BattleUnit = b["u"] as BattleUnit
	if ua.equips.size() != ub.equips.size():
		return ua.equips.size() > ub.equips.size()
	if ua.star != ub.star:
		return ua.star > ub.star
	var pa := equip_total_price(ua)
	var pb := equip_total_price(ub)
	if pa != pb:
		return pa > pb
	if ua.x != ub.x:
		return ua.x > ub.x if side == 0 else ua.x < ub.x
	if ua.y != ub.y:
		return ua.y < ub.y
	return int(a["idx"]) < int(b["idx"])


## 按核心顺序排出候选（王冠优先；min_equips 默认为 1）。
static func ordered_candidates(units: Array, side: int, min_equips: int = 1,
		exclude: BattleUnit = null) -> Array:
	var all_cands: Array = []
	var crown_cands: Array = []
	for i: int in units.size():
		var raw: Variant = units[i]
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side != side or not u.is_alive() or u.is_token or u.summoned:
			continue
		if u == exclude:
			continue
		if u.equips.size() < min_equips:
			continue
		var item := {"u": u, "idx": i}
		all_cands.append(item)
		if u.equips.has(CROWN_ID):
			crown_cands.append(item)
	var pool: Array = crown_cands if not crown_cands.is_empty() else all_cands
	# 稳定选择排序（候选 ≤ 十几个，确定性足够）。
	var out: Array = []
	while not pool.is_empty():
		var best_i := 0
		for j: int in range(1, pool.size()):
			if _candidate_better(pool[j], pool[best_i], side):
				best_i = j
		out.append(pool[best_i])
		pool.remove_at(best_i)
	return out


## 核心选择：活着、不是召唤物、至少 1 件装备；王冠携带者优先。
static func pick_core(units: Array, side: int) -> BattleUnit:
	var cands := ordered_candidates(units, side, 1, null)
	if cands.is_empty():
		return null
	return cands[0]["u"] as BattleUnit


# ---------------------------------------------------------------------------
# 钩子
# ---------------------------------------------------------------------------

func on_battle_start(sim: BattleSim) -> void:
	_reset_state()
	_equip_rule_ref = null
	for r: BattleRule in sim.rules:
		if r is EquipRules:
			_equip_rule_ref = r as EquipRules
			break
	for s: int in [0, 1]:
		if s < sim.relics_by_side.size() and sim.relics_by_side[s] is Array:
			_relics[s] = (sim.relics_by_side[s] as Array).duplicate()
	# 进战斗先清掉可能残留的符文计数。
	for raw: Variant in sim.units:
		if raw is BattleUnit:
			(raw as BattleUnit).rune_extra.clear()
	for i: int in sim.units.size():
		var raw2: Variant = sim.units[i]
		if raw2 is BattleUnit:
			_entry_index[raw2] = i
	for s2: int in [0, 1]:
		if _is_enabled(s2):
			_compute_side(sim, s2)
	# 2. 羁绊基础加成（此时装备属性已加好）
	for s3: int in [0, 1]:
		if _is_enabled(s3):
			_apply_synergy_buffs(sim, s3)
	# 3. 临摹
	for s4: int in [0, 1]:
		if _is_enabled(s4):
			_apply_linmo(sim, s4)
	# 4. 核心属性翻倍
	for s5: int in [0, 1]:
		if _is_enabled(s5) and _double_attr[s5] and _core[s5] != null:
			_apply_core_attr(sim, s5, _core[s5] as BattleUnit)
	# 5. 效果翻倍
	for s6: int in [0, 1]:
		if _is_enabled(s6) and _double_eff[s6] and _core[s6] != null:
			_apply_core_extra(s6, _core[s6] as BattleUnit)
	# 6. 符文护符 / 符文战锤的生命和防御（矮人转伤害加成为被动查询）
	for s7: int in [0, 1]:
		if _is_enabled(s7):
			_apply_hamlet(sim, s7)
	# 7. 趁手
	for s8: int in [0, 1]:
		if _is_enabled(s8):
			_apply_shuping(sim, s8)
	# 财产险：记录开战时核心装备总价 × 10%，封顶 30
	for s9: int in [0, 1]:
		if not _is_enabled(s9) or _core[s9] == null:
			_property_payout[s9] = 0
			continue
		var price := equip_total_price(_core[s9] as BattleUnit)
		_property_payout[s9] = mini(property_insurance_cap,
			int(floor(float(price) * property_insurance_pct + 1e-9)))


func on_attack(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
	if attacker == null:
		return
	_register_attack(sim, attacker)


func after_attack_dodged(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
	if attacker == null:
		return
	# 被躲掉的普攻照样计数（轮到重击就浪费掉，不走 modify_basic_damage / after_attack）。
	_register_attack(sim, attacker)
	_heavy_this[attacker] = false


func modify_basic_damage(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, amount: int) -> int:
	if attacker == null or target == null or amount <= 0:
		return amount
	if not _is_enabled(attacker.side):
		return amount
	# 箭不生效、不改状态。
	if sim != null and sim.in_arrow:
		return amount
	var mult := 1.0
	if bool(_heavy_this.get(attacker, false)):
		mult = _heavy_multiplier(attacker)
	if _heavy_tier[attacker.side] >= 2 and _is_heavy(attacker):
		mult *= _heavy_armor_mult(attacker)
	var dt_bonus := _dwarf_trans_bonus(attacker)
	if dt_bonus > 0.0:
		mult *= 1.0 + dt_bonus
	if absf(mult - 1.0) <= 1e-12:
		return amount
	return maxi(1, int(round(float(amount) * mult)))


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, dealt: int) -> void:
	if attacker == null:
		return
	# 重甲转：每次受到普攻防御 +1，最多 +8（攻击方装备/规则开关不影响受击者）。
	if target != null and target.is_alive() and target.equips.count(HEAVY_TRANS_ID) > 0:
		_heavy_trans_gain(sim, target)
	if not _is_enabled(attacker.side):
		_heavy_this[attacker] = false
		return
	var heavy := bool(_heavy_this.get(attacker, false))
	_heavy_this[attacker] = false
	if not heavy:
		return
	sim._emit("on_heavy_hit", {
		"units": sim.units, "owner": attacker, "attacker": attacker,
		"target": target, "amount": dealt,
	})
	var total := maxi(0, dealt)
	var hmult := _heavy_multiplier(attacker)
	var armor_mult := 1.0
	if _heavy_tier[attacker.side] >= 2 and _is_heavy(attacker):
		armor_mult = _heavy_armor_mult(attacker)
	# 符文战锤：每次重击后得最大生命 8% 的护盾（翻倍 16%）。
	var hammers := attacker.eqp_count(HAMMER_ID)
	if hammers > 0 and attacker.is_alive():
		var shield_add := int(round(float(attacker.max_hp) * hammer_shield_pct * float(hammers)))
		if shield_add > 0:
			attacker.shield += shield_add
	# 横扫：4 战士或携带符文战锤；主目标周围 1 格的其他敌人。
	var can_sweep := _warrior_tier[attacker.side] >= 2 or attacker.equips.count(HAMMER_ID) > 0
	if can_sweep and target != null:
		var sweep_targets: Array = []
		for raw: Variant in sim.units.duplicate():
			if not (raw is BattleUnit):
				continue
			var e := raw as BattleUnit
			if e == null or e == target or e.side == attacker.side or not e.can_be_hit():
				continue
			if target.distance_to(e) <= 1:
				sweep_targets.append(e)
		if not sweep_targets.is_empty() and sim.units.has(attacker):
			var keep_ls := attacker.lifesteal
			var drink_part := _drink_blood_part(sim, attacker)
			var prev_sweep := sim.in_sweep
			sim.in_sweep = true
			attacker.lifesteal = maxf(0.0, attacker.lifesteal - drink_part)
			for raw2: Variant in sweep_targets:
				if not attacker.is_alive():
					break
				var e2 := raw2 as BattleUnit
				if e2 == null or not e2.is_alive():
					continue
				var raw_dmg := BattleSim.raw_damage(float(attacker.atk), float(e2.defense),
					attacker.amp_mult, 1.0)
				var dmg := maxi(1, int(round(raw_dmg * hmult * armor_mult * sweep_pct)))
				var sweep_dealt := sim.deal_damage(attacker, e2, dmg)
				total += maxi(0, sweep_dealt)
				sim._emit("on_sweep", {
					"units": sim.units, "owner": attacker, "attacker": attacker,
					"target": e2, "primary": target, "amount": sweep_dealt, "damage": dmg,
				})
			attacker.lifesteal = keep_ls
			sim.in_sweep = prev_sweep
	# 重击吸血：战士档 ≥ 1 且自己是战士，回复（这一击 + 横扫）实际伤害的 30%。
	if _warrior_tier[attacker.side] >= 1 and _is_warrior(attacker) and attacker.is_alive():
		var heal_amt := int(round(float(total) * heavy_lifesteal_pct))
		if heal_amt > 0:
			heavy_heal_total += sim.heal(attacker, attacker, heal_amt)


func on_cast(sim: BattleSim, u: BattleUnit) -> bool:
	if u == null or not _is_enabled(u.side):
		return false
	if u.skill_id != SKILL_CUIHUO:
		return false
	var target: BattleUnit = null
	var core_u: BattleUnit = _core[u.side] as BattleUnit
	if core_u != null and core_u.is_alive():
		target = core_u
	if target == null:
		# 核心没了：其他活着的队友里按同样顺序选（允许没带装备）；只剩自己就给自己。
		var cands := ordered_candidates(sim.units, u.side, 0, u)
		if not cands.is_empty():
			target = cands[0]["u"] as BattleUnit
	if target == null or not target.is_alive():
		target = u
	var scale := sim.cast_scale(u)
	var amount := maxi(1, int(round(float(u.max_hp) * cuihuo_shield_pct * scale)))
	target.shield += amount
	if target.is_alive():
		_forge_left[target] = cuihuo_forge_times
	return true


func skill_damage_bonus(_sim: BattleSim, u: BattleUnit) -> float:
	if u == null or not _is_enabled(u.side):
		return 0.0
	return _dwarf_trans_bonus(u)


func on_tick(sim: BattleSim) -> void:
	for s: int in [0, 1]:
		if not _is_enabled(s) or _anvil_used[s]:
			continue
		if not (_relics[s] as Array).has(RELIC_ANVIL):
			continue
		var old_core: BattleUnit = _core[s] as BattleUnit
		if old_core == null or old_core.is_alive():
			continue
		if sim.will_return(old_core):
			continue
		var new_core := pick_core(sim.units, s)
		if new_core == null or new_core == old_core:
			continue
		_transfer_core(sim, s, old_core, new_core)
		_anvil_used[s] = true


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
			if int(rec.get("defense", 0)) != 0:
				delta["defense"] = -int(rec["defense"])
			if int(rec.get("max_hp", 0)) != 0:
				delta["max_hp"] = -int(rec["max_hp"])
			var sf := float(rec.get("speed_factor", 1.0))
			if absf(sf - 1.0) > 1e-12:
				delta["atk_speed_mult"] = 1.0 / sf
			if not delta.is_empty():
				_adjust(sim, u, delta)
			var sa := float(rec.get("skill_amp", 0.0))
			if absf(sa) > 1e-12:
				u.skill_amp = maxf(0.0, u.skill_amp - sa)
			var mana_added := int(rec.get("mana", 0))
			if mana_added != 0 and u.max_mana > 0:
				u.mana = clampi(u.mana - mana_added, 0, u.max_mana)
		for raw2: Variant in sim.units:
			if raw2 is BattleUnit:
				(raw2 as BattleUnit).rune_extra.clear()
		for raw3: Variant in _core_double.keys():
			if raw3 is BattleUnit:
				(raw3 as BattleUnit).rune_extra.clear()
	_reset_state()
	if sim != null and sim.in_sweep:
		sim.in_sweep = false


# ---------------------------------------------------------------------------
# 查询接口
# ---------------------------------------------------------------------------

func core(side: int) -> BattleUnit:
	if side < 0 or side > 1:
		return null
	return _core[side] as BattleUnit


func dwarf_tier(side: int) -> int:
	return _dwarf_tier[side] if side >= 0 and side <= 1 else 0


func warrior_tier(side: int) -> int:
	return _warrior_tier[side] if side >= 0 and side <= 1 else 0


func heavy_tier(side: int) -> int:
	return _heavy_tier[side] if side >= 0 and side <= 1 else 0


func double_attr(side: int) -> bool:
	return _double_attr[side] if side >= 0 and side <= 1 else false


func double_eff(side: int) -> bool:
	return _double_eff[side] if side >= 0 and side <= 1 else false


func attack_count(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_basic_counts.get(u, 0))


func forge_left(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_forge_left.get(u, 0))


func heavy_trans_def(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_heavy_trans_def.get(u, 0))


func anvil_used(side: int) -> bool:
	if side < 0 or side > 1:
		return false
	return _anvil_used[side]


func core_equip_price(side: int) -> int:
	if side < 0 or side > 1 or _core[side] == null:
		return 0
	return equip_total_price(_core[side] as BattleUnit)


## 财产险应返金币（开战时核心装备总价 × 10%，封顶 30；未开启返回 0；战败才发）。
func property_payout(side: int = 0) -> int:
	if not property_insurance_enabled or side < 0 or side > 1:
		return 0
	return int(_property_payout[side])


# ---------------------------------------------------------------------------
# 内部：开战结算
# ---------------------------------------------------------------------------

func _reset_state() -> void:
	_relics = [[], []]
	_dwarf_tier = [0, 0]
	_warrior_tier = [0, 0]
	_heavy_tier = [0, 0]
	_core = [null, null]
	_double_attr = [false, false]
	_double_eff = [false, false]
	_entry_index.clear()
	_stat_delta.clear()
	_core_double.clear()
	_extra_speed_pct.clear()
	_basic_counts.clear()
	_heavy_this.clear()
	_forge_left.clear()
	_heavy_trans_def.clear()
	_anvil_used = [false, false]
	_property_payout = [0, 0]
	heavy_heal_total = 0


func _is_enabled(side: int) -> bool:
	if side < 0 or side > 1 or side >= enabled.size():
		return false
	return bool(enabled[side])


func _compute_side(sim: BattleSim, s: int) -> void:
	var units: Array = []
	for raw: Variant in sim.units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side == s and not u.is_token and not u.summoned:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, _chars_rows, _relics[s])
	var dc := int((counts["race"] as Dictionary).get(DWARF_RACE, {}).get("count", 0))
	var dt := 0
	if dc >= 6:
		dt = 3
	elif dc >= 4:
		dt = 2
	elif dc >= 2:
		dt = 1
	if s == 0 and force_dwarf_tier >= 0:
		dt = clampi(force_dwarf_tier, 0, 3)
	_dwarf_tier[s] = dt
	var wc := int((counts["class"] as Dictionary).get(WARRIOR_CLASS, {}).get("count", 0))
	var wt := 2 if wc >= 4 else (1 if wc >= 2 else 0)
	if s == 0 and force_warrior_tier >= 0:
		wt = clampi(force_warrior_tier, 0, 2)
	_warrior_tier[s] = wt
	var hc := int((counts["class"] as Dictionary).get(HEAVY_CLASS, {}).get("count", 0))
	var ht := 2 if hc >= 4 else (1 if hc >= 2 else 0)
	if s == 0 and force_heavy_tier >= 0:
		ht = clampi(force_heavy_tier, 0, 2)
	_heavy_tier[s] = ht
	_core[s] = pick_core(sim.units, s)
	var da := dt >= 2
	var de := dt >= 3
	var core_u: BattleUnit = _core[s] as BattleUnit
	if core_u != null and core_u.equips.has(CROWN_ID):
		da = true
		de = true
	if s == 0:
		match force_double:
			"none":
				da = false
				de = false
			"attr":
				da = true
				de = false
			"all":
				da = true
				de = true
	_double_attr[s] = da and core_u != null
	_double_eff[s] = de and core_u != null


func _is_dwarf(u: BattleUnit) -> bool:
	if u == null or u.is_token or u.summoned:
		return false
	return SynergyCalculator.unit_has_trait(u, "race", DWARF_RACE, _chars_rows)


func _is_warrior(u: BattleUnit) -> bool:
	if u == null or u.is_token or u.summoned:
		return false
	return SynergyCalculator.unit_has_trait(u, "class", WARRIOR_CLASS, _chars_rows)


func _is_heavy(u: BattleUnit) -> bool:
	if u == null or u.is_token or u.summoned:
		return false
	return SynergyCalculator.unit_has_trait(u, "class", HEAVY_CLASS, _chars_rows)


func _unit_loop(sim: BattleSim, s: int) -> Array:
	var out: Array = []
	for raw: Variant in sim.units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u == null or u.side != s or u.is_token or u.summoned:
			continue
		out.append(u)
	return out


func _apply_synergy_buffs(sim: BattleSim, s: int) -> void:
	for raw: Variant in _unit_loop(sim, s):
		var u := raw as BattleUnit
		if not u.is_alive():
			continue
		if _dwarf_tier[s] >= 1 and _is_dwarf(u):
			var perm := u.perm_hp + u.perm_hp_relic
			var base_hp := maxi(0, u.max_hp - perm)
			var hp_add := int(round(float(base_hp) * dwarf_hp_pct))
			_apply_recorded(sim, u, {"max_hp": hp_add, "defense": dwarf_def})
		if _warrior_tier[s] >= 1 and _is_warrior(u):
			var atk_add := int(round(float(u.atk) * warrior_atk_pct))
			_apply_recorded(sim, u, {"atk": atk_add})
		if _heavy_tier[s] >= 1 and _is_heavy(u):
			var def_add := heavy_def_tier2 if _heavy_tier[s] >= 2 else heavy_def_tier1
			_apply_recorded(sim, u, {"defense": def_add})


func _apply_linmo(sim: BattleSim, s: int) -> void:
	for raw: Variant in _unit_loop(sim, s):
		var u := raw as BattleUnit
		if not u.is_alive() or u.skill_id != SKILL_LINMO:
			continue
		var cands := ordered_candidates(sim.units, s, 1, u)
		if cands.is_empty():
			continue
		var target: BattleUnit = cands[0]["u"] as BattleUnit
		var total := _empty_stats()
		for e: String in target.equips:
			var st := _equipment_stats(e)
			for key: String in total.keys():
				total[key] = float(total[key]) + float(st.get(key, 0.0))
		if _stats_all_zero(total):
			continue
		var block := _empty_block()
		block["atk"] = int(round(float(total["atk"]) * linmo_pct))
		block["defense"] = int(round(float(total["defense"]) * linmo_pct))
		block["max_hp"] = int(round(float(total["max_hp"]) * linmo_pct))
		block["mana"] = int(round(float(total["mana"]) * linmo_pct))
		block["atk_speed_pct"] = float(total["atk_speed_pct"]) * linmo_pct
		block["skill_amp_pct"] = float(total["skill_amp_pct"]) * linmo_pct
		_apply_stats_block(sim, u, block, false, {})


func _apply_core_attr(sim: BattleSim, s: int, core_u: BattleUnit) -> void:
	if core_u == null:
		return
	var extra_map: Dictionary = {}
	if _core_double.has(core_u):
		extra_map = (_core_double[core_u] as Dictionary).get("extra", {}) as Dictionary
	var rec := _core_record(core_u, extra_map)
	for e: String in core_u.equips:
		if rune_category(e) == "none":
			continue
		var st := _equipment_stats(e)
		if _stats_all_zero(st):
			continue
		var block := _empty_block()
		block["atk"] = int(round(float(st["atk"])))
		block["defense"] = int(round(float(st["defense"])))
		block["max_hp"] = int(round(float(st["max_hp"])))
		block["mana"] = int(round(float(st["mana"])))
		block["atk_speed_pct"] = float(st["atk_speed_pct"])
		block["skill_amp_pct"] = float(st["skill_amp_pct"])
		_apply_stats_block(sim, core_u, block, true, rec)
	_core_double[core_u] = rec


func _apply_core_extra(s: int, core_u: BattleUnit) -> void:
	if core_u == null:
		return
	var extra: Dictionary = {}
	for raw: Variant in core_u.equips:
		var e := str(raw)
		var cat := rune_category(e)
		if cat == "full" or cat == "part":
			extra[e] = int(extra.get(e, 0)) + 1
	core_u.rune_extra = extra.duplicate()
	var extra_stored: Dictionary = extra
	if not _core_double.has(core_u):
		_core_double[core_u] = _core_record(core_u, extra_stored)
	else:
		(_core_double[core_u] as Dictionary)["extra"] = extra_stored.duplicate()


func _apply_hamlet(sim: BattleSim, s: int) -> void:
	for raw: Variant in _unit_loop(sim, s):
		var u := raw as BattleUnit
		if not u.is_alive():
			continue
		var n071 := u.equips.count(CHARM_ID)
		var n072 := u.equips.count(HAMMER_ID)
		if n071 + n072 <= 0:
			continue
		var others := maxi(0, u.equips.size() - 1)
		if others <= 0:
			continue
		var eff_n := float(u.eqp_count(CHARM_ID) + u.eqp_count(HAMMER_ID))
		if eff_n <= 0.0:
			continue
		var hp_pct := hamlet_hp_pct * float(others) * eff_n
		var hp_add := int(round(float(u.max_hp) * hp_pct))
		var def_add := int(round(float(hamlet_def) * float(others) * eff_n))
		_apply_recorded(sim, u, {"max_hp": hp_add, "defense": def_add})


func _apply_shuping(sim: BattleSim, s: int) -> void:
	for raw: Variant in _unit_loop(sim, s):
		var u := raw as BattleUnit
		if not u.is_alive() or u.skill_id != SKILL_SHUPING:
			continue
		var n := u.equips.size()
		if u == _core[s] and _double_eff[s]:
			var non_none := 0
			for raw_e: Variant in u.equips:
				if rune_category(str(raw_e)) != "none":
					non_none += 1
			n += non_none
		n = mini(n, shuping_max_items)
		if n <= 0:
			continue
		var idx := clampi(maxi(1, u.star) - 1, 0, shuping_by_star.size() - 1)
		var k := float(shuping_by_star[idx]) * float(n)
		var atk_add := int(round(float(u.atk) * k))
		var hp_add := int(round(float(u.max_hp) * k))
		_apply_recorded(sim, u, {"atk": atk_add, "max_hp": hp_add})


# ---------------------------------------------------------------------------
# 内部：战斗
# ---------------------------------------------------------------------------

func _register_attack(sim: BattleSim, attacker: BattleUnit) -> void:
	if not _is_enabled(attacker.side):
		_heavy_this[attacker] = false
		return
	# 多打的那一下不计数，也不是重击。
	if sim != null and sim.is_extra_attack():
		_heavy_this[attacker] = false
		return
	var n := int(_basic_counts.get(attacker, 0)) + 1
	_basic_counts[attacker] = n
	var heavy := false
	if _warrior_tier[attacker.side] >= 1 and _is_warrior(attacker) \
			and n % maxi(1, warrior_heavy_every) == 0:
		heavy = true
	if attacker.skill_id == SKILL_MANLI and n % maxi(1, brute_heavy_every) == 0:
		heavy = true
	if (attacker.equips.count(AXE_ID) > 0 or attacker.equips.count(HAMMER_ID) > 0) \
			and n % maxi(1, axe_heavy_every) == 0:
		heavy = true
	var forge := int(_forge_left.get(attacker, 0))
	if forge > 0:
		_forge_left[attacker] = forge - 1
		heavy = true
	_heavy_this[attacker] = heavy


func _heavy_multiplier(u: BattleUnit) -> float:
	if u == null:
		return 1.0
	var base := heavy_pct_tier2 if _warrior_tier[u.side] >= 2 else heavy_pct
	var m := 1.0 + base
	var gear_n := u.eqp_count(AXE_ID) + u.eqp_count(HAMMER_ID)
	if gear_n > 0:
		m += heavy_gear_bonus * float(gear_n)
	var trans_n := u.equips.count(WARRIOR_TRANS_ID)
	if trans_n > 0:
		m += heavy_gear_bonus * float(trans_n)
	return m


func _heavy_armor_mult(u: BattleUnit) -> float:
	if u == null:
		return 1.0
	return 1.0 + minf(heavy_dmg_cap, heavy_dmg_per_def * float(maxi(0, u.defense)))


func _dwarf_trans_bonus(u: BattleUnit) -> float:
	if u == null or not _is_enabled(u.side):
		return 0.0
	if u.equips.count(DWARF_TRANS_ID) <= 0:
		return 0.0
	var others := 0
	for raw: Variant in u.equips:
		if str(raw) != DWARF_TRANS_ID:
			others += 1
	return dwarf_trans_dmg_pct * float(others)


func _heavy_trans_gain(sim: BattleSim, target: BattleUnit) -> void:
	if target == null or not target.is_alive():
		return
	var cur := int(_heavy_trans_def.get(target, 0))
	if cur >= heavy_trans_def_max:
		return
	_heavy_trans_def[target] = cur + heavy_trans_def_step
	_apply_recorded(sim, target, {"defense": heavy_trans_def_step})


func _drink_blood_part(sim: BattleSim, attacker: BattleUnit) -> float:
	var swords := attacker.eqp_count("EQP_028")
	if swords <= 0:
		return 0.0
	var pct := 0.25
	if sim != null:
		for r: BattleRule in sim.rules:
			if r is BloodRules:
				pct = (r as BloodRules).drink_blood_pct
				break
	return pct * float(swords)


func _transfer_core(sim: BattleSim, s: int, old_core: BattleUnit, new_core: BattleUnit) -> void:
	_revert_core_double(sim, old_core)
	if old_core != null:
		old_core.rune_extra.clear()
	_core[s] = new_core
	var extra_map: Dictionary = {}
	if _double_eff[s]:
		for raw: Variant in new_core.equips:
			var e := str(raw)
			var cat := rune_category(e)
			if cat == "full" or cat == "part":
				extra_map[e] = int(extra_map.get(e, 0)) + 1
	new_core.rune_extra = extra_map.duplicate()
	if _double_attr[s]:
		_apply_core_attr(sim, s, new_core)
		if _core_double.has(new_core):
			(_core_double[new_core] as Dictionary)["extra"] = extra_map.duplicate()
	else:
		_core_double[new_core] = _core_record(new_core, extra_map.duplicate())
	sim._emit("on_core_changed", {
		"units": sim.units, "old": old_core, "new": new_core, "side": s,
	})
	for r: BattleRule in sim.rules.duplicate():
		if r != self:
			r.on_core_changed(sim, old_core, new_core)


func _revert_core_double(sim: BattleSim, u: BattleUnit) -> void:
	if u == null or not _core_double.has(u):
		return
	var rec: Dictionary = _core_double[u]
	var delta := {}
	var atk_d := int(rec.get("atk", 0))
	var def_d := int(rec.get("defense", 0))
	var hp_d := int(rec.get("max_hp", 0))
	if atk_d != 0:
		delta["atk"] = -atk_d
	if def_d != 0:
		delta["defense"] = -def_d
	if hp_d != 0:
		delta["max_hp"] = -hp_d
	var sf := float(rec.get("speed_factor", 1.0))
	if absf(sf - 1.0) > 1e-12:
		delta["atk_speed_mult"] = 1.0 / sf
	if not delta.is_empty():
		_adjust(sim, u, delta)
	var sa := float(rec.get("skill_amp", 0.0))
	if absf(sa) > 1e-12:
		u.skill_amp = maxf(0.0, u.skill_amp - sa)
	var mana_added := int(rec.get("mana", 0))
	if mana_added != 0 and u.max_mana > 0:
		u.mana = clampi(u.mana - mana_added, 0, u.max_mana)
	# 从总账里扣掉这一份（战斗结束不再重复还原）
	if _stat_delta.has(u):
		var total_rec: Dictionary = _stat_delta[u]
		total_rec["atk"] = int(total_rec.get("atk", 0)) - atk_d
		total_rec["defense"] = int(total_rec.get("defense", 0)) - def_d
		total_rec["max_hp"] = int(total_rec.get("max_hp", 0)) - hp_d
		total_rec["skill_amp"] = float(total_rec.get("skill_amp", 0.0)) - sa
		total_rec["mana"] = int(total_rec.get("mana", 0)) - mana_added
		total_rec["speed_factor"] = float(total_rec.get("speed_factor", 1.0)) / sf
	var spd_pct := float(rec.get("speed_pct", 0.0))
	if not is_zero_approx(spd_pct):
		_extra_speed_pct[u] = float(_extra_speed_pct.get(u, 0.0)) - spd_pct
	_core_double.erase(u)


func _core_record(u: BattleUnit, extra: Dictionary) -> Dictionary:
	return {
		"atk": 0, "defense": 0, "max_hp": 0, "skill_amp": 0.0, "mana": 0,
		"speed_factor": 1.0, "speed_pct": 0.0, "extra": extra.duplicate(),
	}


func _empty_stats() -> Dictionary:
	return {"atk": 0.0, "defense": 0.0, "max_hp": 0.0, "mana": 0.0,
		"atk_speed_pct": 0.0, "skill_amp_pct": 0.0}


func _empty_block() -> Dictionary:
	return {"atk": 0, "defense": 0, "max_hp": 0, "mana": 0,
		"atk_speed_pct": 0.0, "skill_amp_pct": 0.0}


func _stats_all_zero(st: Dictionary) -> bool:
	for key: String in st.keys():
		if absf(float(st[key])) > 1e-12:
			return false
	return true


func _equipment_stats(eqp_id: String) -> Dictionary:
	if _equip_rule_ref == null:
		if _fallback_equip_rule == null:
			_fallback_equip_rule = EquipRules.new()
		_equip_rule_ref = _fallback_equip_rule
	return _equip_rule_ref.equipment_stats(eqp_id)


func _apply_recorded(sim: BattleSim, u: BattleUnit, delta: Dictionary) -> void:
	if u == null or delta.is_empty():
		return
	_adjust(sim, u, delta)
	var rec: Dictionary = _stat_delta.get(u, {
		"atk": 0, "defense": 0, "max_hp": 0, "skill_amp": 0.0, "mana": 0, "speed_factor": 1.0,
	})
	if delta.has("atk"):
		rec["atk"] = int(rec.get("atk", 0)) + int(round(float(delta["atk"])))
	if delta.has("defense"):
		rec["defense"] = int(rec.get("defense", 0)) + int(round(float(delta["defense"])))
	if delta.has("max_hp"):
		rec["max_hp"] = int(rec.get("max_hp", 0)) + int(round(float(delta["max_hp"])))
	if delta.has("atk_speed_mult"):
		rec["speed_factor"] = float(rec.get("speed_factor", 1.0)) * float(delta["atk_speed_mult"])
	_stat_delta[u] = rec


## block: atk/defense/max_hp 为整数值；atk_speed_pct 为额外百分比；skill_amp_pct 为百分点；mana 为整数值。
func _apply_stats_block(sim: BattleSim, u: BattleUnit, block: Dictionary, is_core: bool,
		core_rec_in: Dictionary) -> void:
	if u == null:
		return
	var delta := {}
	var atk_add := int(block.get("atk", 0))
	var def_add := int(block.get("defense", 0))
	var hp_add := int(block.get("max_hp", 0))
	if atk_add != 0:
		delta["atk"] = atk_add
	if def_add != 0:
		delta["defense"] = def_add
	if hp_add != 0:
		delta["max_hp"] = hp_add
	var spd_pct := float(block.get("atk_speed_pct", 0.0))
	if not is_zero_approx(spd_pct):
		var base_pct := 0.0
		for raw: Variant in u.equips:
			var st := _equipment_stats(str(raw))
			base_pct += float(st.get("atk_speed_pct", 0.0))
		var old := float(_extra_speed_pct.get(u, 0.0))
		var nw := old + spd_pct
		delta["atk_speed_mult"] = (100.0 + base_pct + old) / (100.0 + base_pct + nw)
		_extra_speed_pct[u] = nw
	var skill_amp_add := float(block.get("skill_amp_pct", 0.0)) / 100.0
	var mana_add := 0
	var mana_val := int(block.get("mana", 0))
	if mana_val != 0 and u.max_mana > 0:
		var before := u.mana
		u.mana = clampi(u.mana + mana_val, 0, u.max_mana)
		mana_add = u.mana - before
	if not delta.is_empty():
		_adjust(sim, u, delta)
	if absf(skill_amp_add) > 1e-12:
		u.skill_amp += skill_amp_add
	var rec: Dictionary = _stat_delta.get(u, {
		"atk": 0, "defense": 0, "max_hp": 0, "skill_amp": 0.0, "mana": 0, "speed_factor": 1.0,
	})
	if atk_add != 0:
		rec["atk"] = int(rec.get("atk", 0)) + atk_add
	if def_add != 0:
		rec["defense"] = int(rec.get("defense", 0)) + def_add
	if hp_add != 0:
		rec["max_hp"] = int(rec.get("max_hp", 0)) + hp_add
	if absf(skill_amp_add) > 1e-12:
		rec["skill_amp"] = float(rec.get("skill_amp", 0.0)) + skill_amp_add
	if mana_add != 0:
		rec["mana"] = int(rec.get("mana", 0)) + mana_add
	if delta.has("atk_speed_mult"):
		rec["speed_factor"] = float(rec.get("speed_factor", 1.0)) * float(delta["atk_speed_mult"])
	_stat_delta[u] = rec
	if is_core:
		var crec: Dictionary = core_rec_in if not core_rec_in.is_empty() else _core_record(u, {})
		if atk_add != 0:
			crec["atk"] = int(crec.get("atk", 0)) + atk_add
		if def_add != 0:
			crec["defense"] = int(crec.get("defense", 0)) + def_add
		if hp_add != 0:
			crec["max_hp"] = int(crec.get("max_hp", 0)) + hp_add
		if absf(skill_amp_add) > 1e-12:
			crec["skill_amp"] = float(crec.get("skill_amp", 0.0)) + skill_amp_add
		if mana_add != 0:
			crec["mana"] = int(crec.get("mana", 0)) + mana_add
		if not is_zero_approx(spd_pct):
			crec["speed_pct"] = float(crec.get("speed_pct", 0.0)) + spd_pct
			crec["speed_factor"] = float(crec.get("speed_factor", 1.0)) * float(delta.get("atk_speed_mult", 1.0))
		_core_double[u] = crec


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
