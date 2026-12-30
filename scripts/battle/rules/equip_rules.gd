class_name EquipRules
extends BattleRule
## 装备战斗规则：基础属性（沿 forge_from 递归求和）与 §10.3 装备效果。
## 双方通用；角色判断用 skill_id 或其他规则处理，本文件只按装备 id。

const LIFESCYTHE_ID := "EQP_013"
const LIFESCYTHE_ATK_PCT := 0.07
const LIFESCYTHE_MAX_STACKS := 10
const SOULBOX_ID := "EQP_014"
const SHROUD_ID := "EQP_015"
const SHROUD_SHIELD := 40.0
const BELL_ID := "EQP_016"
const BELL_SPEED_PCT := 0.08
const SPEAR_ID := "EQP_017"
const SPEAR_ATK_MULT := 0.4
const BONE_STAFF_ID := "EQP_018"
const BONE_STAFF_MAXHP_PCT := 0.25
const BONE_STAFF_RANGE := 2
const LANTERN_ID := "EQP_037"
const LANTERN_REVIVE_SOUL := 2
const CROWN_ID := "EQP_041"
const CROWN_BOSS_MAXHP_PCT := 0.10
const CROWN_NORMAL_MAXHP_PCT := 0.30
const CROWN_BOSS_FOOTPRINT := 2
const TRANSFORM_ID := "EQP_042"
const TRANSFORM_MAXHP_PCT := 0.05
const TRANSFORM_MAX_STACKS := 10
const VOW_SHIELD_ID := "EQP_019"
const VOW_SWORD_ID := "EQP_020"
const VOW_BOOTS_ID := "EQP_021"
const VOW_LEGEND_ID := "EQP_038"
const ORB_ID := "EQP_061"             ## 汲魔宝珠：每造成 6 点实际伤害回 1 法力
const CROSSBOW_ID := "EQP_062"        ## 连弩：每第 4 次普攻请求多打 1 下
const WANJIAN_ID := "EQP_063"         ## 万箭弓：自带连弩效果（计数共用）
const GLOVE_ID := "EQP_067"           ## 点金手套：每次普攻 25% 得 5 金（上限 40）
const SWORD_ID := "EQP_068"           ## 磨锋剑：每次普攻攻击 +8%（最多 10 层）
const BRACER_ID := "EQP_069"          ## 疾风护腕：每次普攻攻速 +6%（最多 10 层）
## 箭雨版本新增的 8 件装备（ArrowRules 关闭某方时该方这些装备也不生效）。
const ARROW_GEAR_IDS := ["EQP_062", "EQP_063", "EQP_064", "EQP_065", "EQP_066", "EQP_067", "EQP_068", "EQP_069"]

## 守誓通用装备数值（任意角色可用，便于调整）。
var vow_shield_pct: float = 0.20
var vow_sword_vuln_pct: float = 0.10
var vow_sword_vuln_ticks: int = 30
var vow_boots_range: int = 1
var vow_boots_speed_pct: float = 0.06
var vow_boots_defense: int = 1
var vow_reflect_skill_pct: float = 0.12
var vow_reflect_basic_pct: float = 0.02
## 汲魔宝珠（通用，不绑定羁绊）：每造成 6 点实际扣血回 1 法力（按件相加）；
## 每次施法（正常施法 + 本次全部连放）最多靠它回 30 点，同名多件不叠加上限。
var orb_damage_per_mana: int = 6
var orb_cast_cap: int = 30

## 箭雨版本通用装备数值（全部为 var，便于测试/模拟覆盖）。
var crossbow_every: int = 4
var glove_chance: float = 0.25
var glove_gold_each: int = 5
var glove_cap: int = 40
var sword_atk_pct: float = 0.08
var sword_max_stacks: int = 10
var bracer_speed_pct: float = 0.06
var bracer_max_stacks: int = 10

var _equip: Dictionary = {}
## 汲魔宝珠：不足 6 点的零头（unit -> int）、施法窗口（unit -> bool）、本次施法已回法力
var _orb_acc: Dictionary = {}
var _orb_window: Dictionary = {}
var _orb_cast_gained: Dictionary = {}
var _stats_cache: Dictionary = {}
## unit -> { source_key -> stacks }
var _stacks: Dictionary = {}
## 回誓剑易伤：target -> {side, until}
var _vow_vuln: Dictionary = {}
## 赴誓靴实时加成：unit -> {factor, defense}
var _boots_state: Dictionary = {}
## 连弩/万箭弓共用计数：unit -> int
var _crossbow_counts: Dictionary = {}
## 点金手套：按 side 累计（只结算 side 0）
var _glove_gold: Array[int] = [0, 0]
## 磨锋剑：unit -> [每件层数]；unit -> 已加攻击
var _sword_stacks: Dictionary = {}
var _sword_applied: Dictionary = {}
## 疾风护腕：unit -> [每件层数]；unit -> 已应用攻速区间倍率
var _bracer_stacks: Dictionary = {}
var _bracer_factors: Dictionary = {}


func _init(p_rows: Dictionary = {}) -> void:
	var eq_rows: Array = p_rows.get("equipment", RuleData.table("equipment"))
	_equip.clear()
	_stats_cache.clear()
	for row: Variant in eq_rows:
		if row is Dictionary:
			var d: Dictionary = row
			var rid := str(d.get("id", ""))
			if rid != "":
				_equip[rid] = d


# ---------------------------------------------------------------------------
# 钩子
# ---------------------------------------------------------------------------

func on_battle_start(sim: BattleSim) -> void:
	_stacks.clear()
	_vow_vuln.clear()
	_boots_state.clear()
	_orb_acc.clear()
	_orb_window.clear()
	_orb_cast_gained.clear()
	_crossbow_counts.clear()
	_glove_gold = [0, 0]
	_sword_stacks.clear()
	_sword_applied.clear()
	_bracer_stacks.clear()
	_bracer_factors.clear()
	for u: BattleUnit in sim.units:
		_apply_equip_stats(sim, u)
	# 魂匣：开战时每件 +1 魂火
	for u: BattleUnit in sim.units:
		var boxes := _count_eqp(u, SOULBOX_ID)
		if boxes > 0:
			sim.ashes[u.side] = int(sim.ashes[u.side]) + boxes


func after_battle_start(sim: BattleSim) -> void:
	# 承誓盾：全部开战加成（装备属性/羁绊/特长/守卫生命等）结算后的最大生命 20% 护盾
	for u: BattleUnit in sim.units:
		if u == null or not u.is_alive():
			continue
		var shields := _count_eqp(u, VOW_SHIELD_ID)
		if shields > 0:
			var each := int(round(float(u.max_hp) * vow_shield_pct))
			if each > 0:
				u.shield += each * shields
	_refresh_vow_boots(sim)


func on_death_pre(sim: BattleSim, _u: BattleUnit, _src: Variant) -> void:
	# 汲魔宝珠：倒下时零头清零，关闭施法窗口
	if _u != null:
		_orb_acc.erase(_u)
		_orb_window.erase(_u)
		_orb_cast_gained.erase(_u)
	# 倒下即视为不再存活（含分裂拦截 before_death 的单位），实时刷新赴誓靴
	_refresh_vow_boots(sim)


func on_cast_start(_sim: BattleSim, u: BattleUnit) -> void:
	# 汲魔宝珠：正常施法开始时打开本次施法窗口（连放在窗口内共用 30 上限）。
	if u != null and u.eqp_count(ORB_ID) > 0:
		_orb_window[u] = true
		_orb_cast_gained[u] = 0


func after_cast_end(_sim: BattleSim, u: BattleUnit) -> void:
	# 正常施法与全部连放结束后关闭窗口；零头保留到施法外继续累计。
	if u != null:
		_orb_window.erase(u)
		_orb_cast_gained.erase(u)


func after_damage(sim: BattleSim, src: BattleUnit, _target: BattleUnit, actual_loss: int) -> void:
	if src == null or actual_loss <= 0:
		return
	# 符文横扫：不触发攻击方装备（汲魔宝珠不回蓝）。
	if sim != null and sim.in_sweep:
		return
	var copies := src.eqp_count(ORB_ID)
	if copies > 0:
		_orb_gain_mana(sim, src, actual_loss, copies)


func on_spawn(sim: BattleSim, u: BattleUnit, _parent: BattleUnit) -> void:
	# 分裂幼体继承装备：装备属性也生效
	_apply_equip_stats(sim, u)
	_refresh_vow_boots(sim)


func on_move(sim: BattleSim, _u: BattleUnit) -> void:
	_refresh_vow_boots(sim)


func on_tick(sim: BattleSim) -> void:
	_refresh_vow_boots(sim)


func after_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	# 箭雨版本通用装备：连弩/万箭弓计数、点金手套、磨锋剑、疾风护腕。
	_on_basic_attack(sim, attacker)
	# 回誓剑：攻击携带者的敌人 3 秒内受伤 +10%（先标记，下一次伤害起生效；不叠加只刷新）
	_apply_vow_sword_mark(sim, attacker, target)
	# 不渝之誓：受到普攻反伤 2% 最大生命
	_try_vow_reflect(sim, target, attacker, vow_reflect_basic_pct)


func after_attack_dodged(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
	# 被躲掉的普攻照常算攻击过一次：装备计数/叠层/掉金币照常触发。
	_on_basic_attack(sim, attacker)


## 每次完整普攻（含被躲掉的、多打的）触发一次。
func _on_basic_attack(sim: BattleSim, attacker: BattleUnit) -> void:
	if sim == null or attacker == null or attacker.side < 0 or attacker.side > 1:
		return
	if not _arrow_gear_enabled(sim, attacker.side):
		return
	# 点金手套：仅我方（side 0）产生收益；每件独立 25% 判定，每场最多 40 金。
	if attacker.side == 0:
		var gloves := attacker.equips.count(GLOVE_ID)
		for _i: int in gloves:
			if sim.rng.randf() < glove_chance:
				var cur := int(_glove_gold[0])
				var add := mini(glove_gold_each, maxi(0, glove_cap - cur))
				if add > 0:
					_glove_gold[0] = cur + add
					sim._emit("on_glove_gold", {
						"units": sim.units, "owner": attacker, "unit": attacker, "amount": add,
					})
	# 连弩 / 万箭弓：每第 4 次正常普攻请求多打 1 下（多打的不计数）；同时带连弩时计数共用，不叠加。
	if not sim.is_extra_attack() \
			and (attacker.equips.count(CROSSBOW_ID) > 0 or attacker.equips.count(WANJIAN_ID) > 0):
		var n := int(_crossbow_counts.get(attacker, 0)) + 1
		_crossbow_counts[attacker] = n
		if n % maxi(1, crossbow_every) == 0:
			sim.request_extra_attack(attacker)
	# 磨锋剑：每件每次普攻一层（每件最多 10 层；符文翻倍的那件每下 +2 层，仍是 10 层封顶）。
	var swords := attacker.equips.count(SWORD_ID)
	if swords > 0:
		var sword_extra := mini(attacker.eqp_extra(SWORD_ID), swords)
		var stacks: Array = _sword_stacks.get(attacker, [])
		_fit_stack_array(stacks, swords)
		var total := 0
		for i: int in swords:
			var gain := 1 + (1 if i < sword_extra else 0)
			for _g: int in gain:
				if int(stacks[i]) < sword_max_stacks:
					stacks[i] = int(stacks[i]) + 1
			total += int(stacks[i])
		_sword_stacks[attacker] = stacks
		var base_atk := attacker.start_atk if attacker.start_atk > 0 else attacker.atk
		var desired := int(round(float(base_atk) * sword_atk_pct * float(total)))
		var applied := int(_sword_applied.get(attacker, 0))
		if desired != applied:
			_adjust(sim, attacker, {"atk": desired - applied})
			_sword_applied[attacker] = desired
	# 疾风护腕：每件每次普攻一层（每件最多 10 层），同来源攻速百分比相加；符文翻倍只翻叠层速度。
	var bracers := attacker.equips.count(BRACER_ID)
	if bracers > 0:
		var bracer_extra := mini(attacker.eqp_extra(BRACER_ID), bracers)
		var bstacks: Array = _bracer_stacks.get(attacker, [])
		_fit_stack_array(bstacks, bracers)
		var btotal := 0
		for j: int in bracers:
			var bgain := 1 + (1 if j < bracer_extra else 0)
			for _g2: int in bgain:
				if int(bstacks[j]) < bracer_max_stacks:
					bstacks[j] = int(bstacks[j]) + 1
			btotal += int(bstacks[j])
		_bracer_stacks[attacker] = bstacks
		var bonus := bracer_speed_pct * float(btotal)
		var desired_factor := 1.0 / (1.0 + bonus)
		var old_factor := float(_bracer_factors.get(attacker, 1.0))
		if absf(desired_factor - old_factor) > 1e-12:
			_adjust(sim, attacker, {"atk_speed_mult": desired_factor / old_factor})
			_bracer_factors[attacker] = desired_factor


func _fit_stack_array(stacks: Array, copies: int) -> void:
	while stacks.size() < copies:
		stacks.append(0)
	if stacks.size() > copies:
		stacks.resize(copies)


func _arrow_gear_enabled(sim: BattleSim, side: int) -> bool:
	if sim == null:
		return true
	for r: BattleRule in sim.rules:
		if r is ArrowRules:
			var arr := r as ArrowRules
			if side >= 0 and side < arr.enabled.size():
				return bool(arr.enabled[side])
			return false
	return true


## 点金手套本场应发金币（只结算 side 0；敌方带不产生收益）。
func glove_gold(side: int = 0) -> int:
	if side != 0:
		return 0
	return mini(glove_cap, maxi(0, int(_glove_gold[0])))


## 测试查询：磨锋剑总层数 / 疾风护腕总层数 / 连弩计数。
func sword_stacks(u: BattleUnit) -> int:
	if u == null:
		return 0
	var total := 0
	for v: Variant in (_sword_stacks.get(u, []) as Array):
		total += int(v)
	return total


func bracer_stacks(u: BattleUnit) -> int:
	if u == null:
		return 0
	var total := 0
	for v: Variant in (_bracer_stacks.get(u, []) as Array):
		total += int(v)
	return total


func crossbow_count(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_crossbow_counts.get(u, 0))


func after_skill_hit(sim: BattleSim, caster: BattleUnit, target: BattleUnit, _dealt: int) -> void:
	# 技能命中携带者：同样触发回誓剑标记（诅咒命中不含伤害，不触发反伤）
	_apply_vow_sword_mark(sim, caster, target)


func after_skill_damage(sim: BattleSim, caster: BattleUnit, target: BattleUnit, _dealt: int, is_splash: bool) -> void:
	if is_splash:
		return
	# 不渝之誓：受到技能伤害（deal_skill_damage 入口，含守卫承担/护盾全挡）反伤 12%
	_try_vow_reflect(sim, target, caster, vow_reflect_skill_pct)


func modify_damage(_sim: BattleSim, src: Variant, target: BattleUnit, amount: int) -> int:
	# 单人测试 / 无 HumanRules 时由本规则结算回誓剑易伤；有 HumanRules 时由它统一与猎印相加
	if target == null or amount <= 0:
		return amount
	if not (src is BattleUnit):
		return amount
	if _has_human_rule(_sim):
		return amount
	var bonus := hit_vuln_for(target, (src as BattleUnit).side, _sim.tick)
	if bonus > 0.0:
		return maxi(1, int(round(float(amount) * (1.0 + bonus))))
	return amount


## 回誓剑易伤查询（HumanRules 与单测读取；未命中/过期/方向不符返回 0）。
func hit_vuln_for(target: BattleUnit, src_side: int, p_tick: int) -> float:
	if target == null or not _vow_vuln.has(target):
		return 0.0
	var m: Dictionary = _vow_vuln[target]
	if int(m.get("side", -1)) != src_side:
		return 0.0
	if p_tick > int(m.get("until", -1)):
		return 0.0
	return vow_sword_vuln_pct


func on_attack(sim: BattleSim, attacker: BattleUnit, target: BattleUnit) -> void:
	# 噬魂矛：真实件数决定次数与耗魂火；符文翻倍的那件伤害 40% → 80%。
	var spears := attacker.equips.count(SPEAR_ID)
	if spears <= 0:
		return
	var spear_extra := mini(attacker.eqp_extra(SPEAR_ID), spears)
	var side := attacker.side
	for i: int in spears:
		if target == null or not target.is_alive():
			break
		if int(sim.ashes[side]) <= 0:
			break
		sim.ashes[side] = int(sim.ashes[side]) - 1
		var mult := SPEAR_ATK_MULT * (1.0 + (1.0 if i < spear_extra else 0.0))
		var dmg := maxi(1, int(round(float(attacker.atk) * mult)))
		sim.deal_damage(attacker, target, dmg)


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	var side := u.side
	# 魂匣：携带者阵亡时再 +1 魂火
	var boxes := _count_eqp(u, SOULBOX_ID)
	if boxes > 0:
		sim.ashes[side] = int(sim.ashes[side]) + boxes
	# 裂骨杖：2 格内所有敌人受开战时/当前最大生命较高者的 25% 伤害（多件叠加）
	var staffs := _count_eqp(u, BONE_STAFF_ID)
	if staffs > 0:
		var base_hp := maxi(u.start_max_hp if u.start_max_hp > 0 else u.max_hp, u.max_hp)
		var dmg := maxi(1, int(round(float(base_hp) * BONE_STAFF_MAXHP_PCT * float(staffs))))
		for e: BattleUnit in _living_units(sim, side, false):
			if u.distance_to(e) <= BONE_STAFF_RANGE:
				sim.deal_damage(u, e, dmg)
	# 殉葬王冠：随机 1 名敌人失去 30% 最大生命（Boss 10%；旧王冠属于 none，不翻倍）
	var crowns := u.equips.count(CROWN_ID)
	for _i: int in crowns:
		var foes := _living_units(sim, side, false)
		if foes.is_empty():
			break
		var pick := int(sim.rng.randi()) % foes.size()
		var e: BattleUnit = foes[pick]
		var pct := CROWN_BOSS_MAXHP_PCT if e.footprint >= CROWN_BOSS_FOOTPRINT else CROWN_NORMAL_MAXHP_PCT
		var dmg := maxi(1, int(round(float(e.max_hp) * pct)))
		sim.deal_damage(u, e, dmg)
	# 收魂镰：每有友军阵亡，存活的友军携带者攻击 +7%（每件独立，最多 10 次；
	# 符文翻倍的那件每次阵亡 +2 层，仍是 10 层封顶）
	for a: BattleUnit in _living_units(sim, side, true):
		var scythe_extra := a.eqp_extra(LIFESCYTHE_ID)
		var scythe_idx := 0
		for i in a.equips.size():
			if a.equips[i] != LIFESCYTHE_ID:
				continue
			# 按“第几把镰”计数（不是装备栏下标）：前 scythe_extra 把各 +2 层。
			var gain := 1 + (1 if scythe_idx < scythe_extra else 0)
			scythe_idx += 1
			var added := 0
			for _g: int in gain:
				if _inc_stack(a, "eqp:" + LIFESCYTHE_ID + "#" + str(i), LIFESCYTHE_MAX_STACKS):
					added += 1
			if added > 0:
				var base_atk := a.start_atk if a.start_atk > 0 else a.atk
				var add := maxi(1, int(round(float(base_atk) * LIFESCYTHE_ATK_PCT))) * added
				_adjust(sim, a, {"atk": add})
	# 亡灵转：每有角色阵亡（敌我都算），携带者最大生命 +5%（最多 10 次）
	for a: BattleUnit in _all_living(sim):
		for i in a.equips.size():
			if a.equips[i] != TRANSFORM_ID:
				continue
			if _inc_stack(a, "eqp:" + TRANSFORM_ID + "#" + str(i), TRANSFORM_MAX_STACKS):
				var base_hp := a.start_max_hp if a.start_max_hp > 0 else a.max_hp
				var add := maxi(1, int(round(float(base_hp) * TRANSFORM_MAXHP_PCT)))
				_adjust(sim, a, {"max_hp": add})
	_refresh_vow_boots(sim)


func on_revive(sim: BattleSim, u: BattleUnit) -> void:
	var side := u.side
	# 裹尸布：复生并得 40 护盾（生命 +30% 由复生 pct 计算）
	var shrouds := _count_eqp(u, SHROUD_ID)
	if shrouds > 0:
		u.shield += int(round(SHROUD_SHIELD * float(shrouds)))
	# 葬仪铃：携带者复生时，全队攻速 +8%（每件）
	var bells := _count_eqp(u, BELL_ID)
	if bells > 0:
		var mult := 1.0 / (1.0 + BELL_SPEED_PCT)
		for _i: int in bells:
			for a: BattleUnit in _living_units(sim, side, true):
				_adjust(sim, a, {"atk_speed_mult": mult})
	# 冥灯：每次复生 +2 魂火（每件）
	var lanterns := _count_eqp(u, LANTERN_ID)
	if lanterns > 0:
		sim.ashes[side] = int(sim.ashes[side]) + LANTERN_REVIVE_SOUL * lanterns
	_refresh_vow_boots(sim)


## 战斗结束清理：还原赴誓靴实时攻速/护甲，清空回誓剑易伤标记，还原磨锋剑/疾风护腕。
func clear_battle_effects(sim: BattleSim) -> void:
	if sim != null:
		for raw_s: Variant in _sword_applied.keys().duplicate():
			if not (raw_s is BattleUnit):
				continue
			var add := int(_sword_applied[raw_s])
			if add != 0:
				_adjust(sim, raw_s as BattleUnit, {"atk": -add})
		for raw_b: Variant in _bracer_factors.keys().duplicate():
			if not (raw_b is BattleUnit):
				continue
			var bf := float(_bracer_factors[raw_b])
			if absf(bf - 1.0) > 1e-12:
				_adjust(sim, raw_b as BattleUnit, {"atk_speed_mult": 1.0 / bf})
	for raw: Variant in _boots_state.keys().duplicate():
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		var st: Dictionary = _boots_state.get(raw, {})
		var factor := float(st.get("factor", 1.0))
		if absf(factor - 1.0) > 1e-12:
			_adjust(sim, u, {"atk_speed_mult": 1.0 / factor})
		var def_add := int(st.get("defense", 0))
		if def_add != 0:
			_adjust(sim, u, {"defense": -def_add})
	_boots_state.clear()
	_vow_vuln.clear()
	_orb_acc.clear()
	_orb_window.clear()
	_orb_cast_gained.clear()
	_crossbow_counts.clear()
	_glove_gold = [0, 0]
	_sword_stacks.clear()
	_sword_applied.clear()
	_bracer_stacks.clear()
	_bracer_factors.clear()


# ---------------------------------------------------------------------------
# 装备属性（沿 forge_from 递归求和）
# ---------------------------------------------------------------------------

## 单件装备的完整属性（含 forge_from 原料属性；优质=原料，传说=两件原料之和）。
func equipment_stats(eqp_id: String) -> Dictionary:
	if _stats_cache.has(eqp_id):
		return _stats_cache[eqp_id]
	var out := _empty_stats()
	_accumulate_stats(eqp_id, out)
	_stats_cache[eqp_id] = out
	return out


func _accumulate_stats(eqp_id: String, out: Dictionary) -> void:
	var row: Dictionary = _equip.get(eqp_id, {})
	if row.is_empty():
		return
	out["atk"] += _num(row.get("stat_atk", 0.0))
	out["defense"] += _num(row.get("stat_def", 0.0))
	out["max_hp"] += _num(row.get("stat_hp", 0.0))
	out["mana"] += _num(row.get("stat_mana", 0.0))
	out["atk_speed_pct"] += _num(row.get("stat_atk_speed_pct", 0.0))
	out["skill_amp_pct"] += _num(row.get("stat_skill_amp_pct", 0.0))
	var forge := str(row.get("forge_from", "")).strip_edges()
	if forge == "":
		return
	for token: String in forge.split("|"):
		var child := token.strip_edges()
		if child != "" and child != eqp_id:
			_accumulate_stats(child, out)


func _empty_stats() -> Dictionary:
	return {
		"atk": 0.0, "defense": 0.0, "max_hp": 0.0, "mana": 0.0,
		"atk_speed_pct": 0.0, "skill_amp_pct": 0.0,
	}


func _apply_equip_stats(sim: BattleSim, u: BattleUnit) -> void:
	if u == null or u.equips.is_empty():
		return
	var total := _empty_stats()
	for eqp_id: String in u.equips:
		if ARROW_GEAR_IDS.has(eqp_id) and not _arrow_gear_enabled(sim, u.side):
			continue
		var st := equipment_stats(eqp_id)
		for key: String in total.keys():
			total[key] = float(total[key]) + float(st.get(key, 0.0))
	var delta := {}
	if not is_zero_approx(float(total["atk"])):
		delta["atk"] = int(round(float(total["atk"])))
	if not is_zero_approx(float(total["defense"])):
		delta["defense"] = int(round(float(total["defense"])))
	if not is_zero_approx(float(total["max_hp"])):
		delta["max_hp"] = int(round(float(total["max_hp"])))
	var spd_pct := float(total["atk_speed_pct"])
	if not is_zero_approx(spd_pct):
		delta["atk_speed_mult"] = 100.0 / (100.0 + spd_pct)
	if not delta.is_empty():
		_adjust(sim, u, delta)
	var skill_pct := float(total["skill_amp_pct"])
	if not is_zero_approx(skill_pct):
		u.skill_amp += skill_pct / 100.0
	var mana := int(round(float(total["mana"])))
	if mana != 0 and u.max_mana > 0:
		u.mana = clampi(u.mana + mana, 0, u.max_mana)


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _num(v: Variant) -> float:
	if v == null:
		return 0.0
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	var s := str(v).strip_edges()
	if s == "":
		return 0.0
	return s.to_float()


func _count_eqp(u: BattleUnit, eqp_id: String) -> int:
	if u == null:
		return 0
	return u.eqp_count(eqp_id)


func _all_living(sim: BattleSim) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u != null and u.is_alive():
			out.append(u)
	return out


func _living_units(sim: BattleSim, side: int, allies: bool) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units.duplicate():
		if u == null or not u.is_alive():
			continue
		if (u.side == side) == allies and (allies or u.can_be_hit()):
			out.append(u)
	return out


func _orb_gain_mana(_sim: BattleSim, u: BattleUnit, amount: int, copies: int) -> void:
	# 变身/禁回蓝期间伤害不累计；没有法力条不生效；死者不累计。
	if not u.is_alive() or u.no_mana_gain or u.max_mana <= 0:
		return
	var in_cast := bool(_orb_window.get(u, false))
	var gained := int(_orb_cast_gained.get(u, 0))
	if in_cast and gained >= orb_cast_cap:
		# 本次施法已封顶：超出伤害直接作废，不留零头。
		_orb_acc.erase(u)
		return
	var acc := int(_orb_acc.get(u, 0)) + amount
	while acc >= orb_damage_per_mana:
		if in_cast and gained >= orb_cast_cap:
			acc = 0
			break
		acc -= orb_damage_per_mana
		var add := copies
		if in_cast:
			add = mini(add, orb_cast_cap - gained)
			gained += add
		u.mana = mini(u.max_mana, u.mana + add)
	if in_cast:
		if gained >= orb_cast_cap:
			acc = 0
		_orb_cast_gained[u] = gained
	if acc <= 0:
		_orb_acc.erase(u)
	else:
		_orb_acc[u] = acc


## 测试查询：汲魔宝珠当前零头（0~5）。
func orb_leftover(u: BattleUnit) -> int:
	if u == null:
		return 0
	return int(_orb_acc.get(u, 0))


func _inc_stack(u: BattleUnit, key: String, max_stacks: int) -> bool:
	var stacks: Dictionary = _stacks.get(u, {})
	var cur := int(stacks.get(key, 0))
	if cur >= max_stacks:
		return false
	stacks[key] = cur + 1
	_stacks[u] = stacks
	return true


func _has_human_rule(sim: BattleSim) -> bool:
	if sim == null:
		return false
	for r: BattleRule in sim.rules:
		if r is HumanRules:
			return true
	return false


func _apply_vow_sword_mark(sim: BattleSim, attacker: BattleUnit, bearer: BattleUnit) -> void:
	if sim == null or attacker == null or bearer == null:
		return
	if attacker.side == bearer.side or not attacker.is_alive():
		return
	if _count_eqp(bearer, VOW_SWORD_ID) <= 0:
		return
	_vow_vuln[attacker] = {"side": bearer.side, "until": sim.tick + vow_sword_vuln_ticks}


func _try_vow_reflect(sim: BattleSim, bearer: BattleUnit, source: BattleUnit, pct: float) -> void:
	if sim == null or bearer == null or source == null:
		return
	if bearer.side == source.side or not source.is_alive():
		return
	var copies := _count_eqp(bearer, VOW_LEGEND_ID)
	if copies <= 0:
		return
	var amount := maxi(1, int(round(float(bearer.max_hp) * pct * float(copies))))
	if amount > 0:
		sim.deal_reflect_damage(bearer, source, amount)


func _refresh_vow_boots(sim: BattleSim) -> void:
	if sim == null:
		return
	for u: BattleUnit in sim.units.duplicate():
		if u == null:
			continue
		var copies := _count_eqp(u, VOW_BOOTS_ID)
		var pct := 0.0
		var def_add := 0
		if copies > 0 and u.is_alive():
			var nearby := 0
			for e: BattleUnit in sim.units:
				if e == null or not e.is_alive() or e.side == u.side:
					continue
				if u.distance_to(e) <= vow_boots_range:
					nearby += 1
			pct = vow_boots_speed_pct * float(nearby) * float(copies)
			def_add = vow_boots_defense * nearby * copies
		_apply_vow_boots_state(sim, u, pct, def_add)


func _apply_vow_boots_state(sim: BattleSim, u: BattleUnit, pct: float, def_add: int) -> void:
	var cur: Dictionary = _boots_state.get(u, {})
	var applied_factor := float(cur.get("factor", 1.0))
	var applied_def := int(cur.get("defense", 0))
	var desired_factor := 1.0 if pct <= 0.0 else 1.0 / (1.0 + pct)
	if absf(desired_factor - applied_factor) > 1e-12:
		_adjust(sim, u, {"atk_speed_mult": desired_factor / applied_factor})
		applied_factor = desired_factor
	if def_add != applied_def:
		_adjust(sim, u, {"defense": def_add - applied_def})
		applied_def = def_add
	if is_zero_approx(pct) and def_add == 0:
		_boots_state.erase(u)
	else:
		_boots_state[u] = {"factor": applied_factor, "defense": applied_def}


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
