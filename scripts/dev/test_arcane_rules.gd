# -*- coding: utf-8 -*-
## 奥术超载（法师）规则单测：数据 / 0-2-4-6 档 / 连放 / 反噬 / 技能 / 4 档回血 / 亡灵与梦魇 /
## 装备与遗物 / 条款 / 镜像战，以及追加装备 EQP_061 汲魔宝珠（equip_rules.gd）。
## godot --headless --path . -s res://scripts/dev/test_arcane_rules.gd
extends SceneTree

class EventRec:
	extends RefCounted
	var events: Array = []

	func on_event(event: String, payload: Dictionary) -> void:
		events.append({"event": event, "payload": payload})


class KillOnSkillHitRule:
	extends BattleRule
	var victim: BattleUnit = null
	var fired := false

	func after_skill_damage(sim: BattleSim, _caster: BattleUnit, _target: BattleUnit, _dealt: int, _splash: bool) -> void:
		if not fired and victim != null:
			fired = true
			sim.deal_damage(null, victim, 999999)


class ProbeRule:
	extends BattleRule
	var after_damage_calls := 0
	var on_cast_start_calls := 0
	var heal_calls := 0
	var crit_calls := 0
	var crit_mult := 1.0
	var heal_damage := false
	var heal_caster: BattleUnit = null
	var heal_enemy: BattleUnit = null
	var trigger_once := true
	var fired := false

	func on_cast_start(_sim: BattleSim, _u: BattleUnit) -> void:
		on_cast_start_calls += 1

	func after_damage(_sim: BattleSim, _src: BattleUnit, _target: BattleUnit, _loss: int) -> void:
		after_damage_calls += 1

	func skill_cast_crit(_sim: BattleSim, _caster: BattleUnit) -> Dictionary:
		crit_calls += 1
		return {"active": true, "crit": true, "mult": crit_mult}

	func on_heal(sim: BattleSim, _src: Variant, _target: BattleUnit, _amount: int, _overflow: int) -> void:
		heal_calls += 1
		if heal_damage and (not trigger_once or not fired) and heal_caster != null and heal_enemy != null:
			fired = true
			sim.deal_damage(heal_caster, heal_enemy, 10)


var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _dummy(id: String, side: int, x: int, y: int, hp: int = 100, atk: int = 10,
		defense: int = 0) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.id = id
	u.side = side
	u.x = x
	u.y = y
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	u.atk_speed = 1000.0
	u.attack_range = 1
	u.move_ticks = 999
	u.move_cd = 999999
	u.max_mana = 0
	u.mana = 0
	u.footprint = 1
	u.equips.clear()
	u.crit_chance = 0.0
	u.skill_id = ""
	u.star = 1
	return u


func _char(id: String, side: int, x: int, y: int, hp: int, atk: int, skill: String,
		star: int = 1, max_mana: int = 60, equips: Array = []) -> BattleUnit:
	var u := _dummy(id, side, x, y, hp, atk)
	u.skill_id = skill
	u.max_mana = max_mana
	u.mana = 0
	u.star = star
	for e: Variant in equips:
		u.equips.append(str(e))
	return u


func _mk(id: String, side: int, x: int, y: int, equips: Array = []) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var u := BattleUnit.from_row(row, side, x, y)
	u.id = id
	u.equips.clear()
	for e: Variant in equips:
		u.equips.append(str(e))
	u.crit_chance = 0.0
	return u


func _sim(seed: int = 1, names: Array = ["arcane"], relics: Array = []) -> BattleSim:
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.relics_by_side[0] = relics.duplicate()
	sim.relics_by_side[1] = []
	var want := {}
	for nm: Variant in names:
		want[str(nm)] = true
	for canonical: String in ["equip", "human", "oath", "vitality", "curse", "blood", "undead", "relic", "orc", "hunt", "arcane"]:
		if not want.has(canonical):
			continue
		match canonical:
			"equip":
				sim.rules.append(EquipRules.new())
			"human":
				sim.rules.append(HumanRules.new())
			"oath":
				sim.rules.append(OathRules.new())
			"vitality":
				sim.rules.append(VitalityRules.new())
			"curse":
				sim.rules.append(CurseRules.new())
			"blood":
				sim.rules.append(BloodRules.new())
			"undead":
				sim.rules.append(UndeadRules.new())
			"relic":
				sim.rules.append(RelicRules.new(sim.relics_by_side))
			"orc":
				sim.rules.append(OrcRules.new())
			"hunt":
				sim.rules.append(HuntRules.new())
			"arcane":
				sim.rules.append(ArcaneRules.new())
	return sim


func _rule(sim: BattleSim, cls_name: String) -> Variant:
	for r: BattleRule in sim.rules:
		if cls_name == "arcane" and r is ArcaneRules:
			return r
		if cls_name == "equip" and r is EquipRules:
			return r
		if cls_name == "human" and r is HumanRules:
			return r
		if cls_name == "oath" and r is OathRules:
			return r
		if cls_name == "blood" and r is BloodRules:
			return r
		if cls_name == "undead" and r is UndeadRules:
			return r
		if cls_name == "vitality" and r is VitalityRules:
			return r
		if cls_name == "curse" and r is CurseRules:
			return r
	return null


func _add(sim: BattleSim, units: Array) -> void:
	for u: BattleUnit in units:
		sim.add_unit(u)


func _initialize() -> void:
	_test_data()
	_test_tiers()
	_test_chain()
	_test_backlash()
	_test_blood_interaction()
	_test_skills()
	_test_heal()
	_test_undead_chain()
	_test_gear()
	_test_b4_table()
	_test_orb()
	_test_mirror_9v9()
	print("arcane rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
func _test_data() -> void:
	var chars: Dictionary = RuleData.index("characters")
	var c47: Dictionary = chars.get("CH_047", {})
	var c48: Dictionary = chars.get("CH_048", {})
	var c49: Dictionary = chars.get("CH_049", {})
	var c20: Dictionary = chars.get("CH_020", {})
	_check(str(c47.get("name_zh", "")) == "符文学徒" and str(c47.get("race", "")) == "矮人"
		and str(c47.get("class", "")) == "法师" and str(c47.get("rarity", "")) == "普通"
		and int(c47.get("cost", 0)) == 10 and int(c47.get("hp", 0)) == 90
		and int(c47.get("mana", 0)) == 60 and int(c47.get("atk", 0)) == 12
		and int(c47.get("def", 0)) == 3 and int(c47.get("atk_speed", 0)) == 10
		and int(c47.get("range", 0)) == 3 and str(c47.get("skill_id", "")) == "SKL_037"
		and str(c47.get("icon", "")) == "mage",
		"CH_047 符文学徒 data: 矮人/法师/普通10, 90/60/12/3, 10/3, SKL_037, mage")
	_check(str(c48.get("name_zh", "")) == "剑咏者" and str(c48.get("race", "")) == "精灵"
		and str(c48.get("class", "")) == "法师" and str(c48.get("rarity", "")) == "卓越"
		and int(c48.get("cost", 0)) == 30 and int(c48.get("hp", 0)) == 165
		and int(c48.get("mana", 0)) == 60 and int(c48.get("atk", 0)) == 13
		and int(c48.get("def", 0)) == 7 and int(c48.get("atk_speed", 0)) == 10
		and int(c48.get("range", 0)) == 1 and str(c48.get("skill_id", "")) == "SKL_039"
		and str(c48.get("icon", "")) == "mage",
		"CH_048 剑咏者 data: 精灵/法师/卓越30, 165/60/13/7, 10/1, SKL_039, mage")
	_check(str(c49.get("name_zh", "")) == "奥术宗师" and str(c49.get("race", "")) == "人族"
		and str(c49.get("class", "")) == "法师" and str(c49.get("rarity", "")) == "传说"
		and int(c49.get("cost", 0)) == 100 and int(c49.get("hp", 0)) == 150
		and int(c49.get("mana", 0)) == 80 and int(c49.get("atk", 0)) == 23
		and int(c49.get("def", 0)) == 6 and int(c49.get("atk_speed", 0)) == 10
		and int(c49.get("range", 0)) == 3 and str(c49.get("skill_id", "")) == "SKL_040"
		and str(c49.get("icon", "")) == "mage",
		"CH_049 奥术宗师 data: 人族/法师/传说100, 150/80/23/6, 10/3, SKL_040, mage")
	_check(int(c20.get("mana", 0)) == 60 and str(c20.get("skill_id", "")) == "SKL_038",
		"CH_020 精灵法师 mana 60 + SKL_038 奥术飞弹")
	var skills: Dictionary = RuleData.index("skills")
	var s37: Dictionary = skills.get("SKL_037", {})
	var s38: Dictionary = skills.get("SKL_038", {})
	var s39: Dictionary = skills.get("SKL_039", {})
	var s40: Dictionary = skills.get("SKL_040", {})
	_check(str(s37.get("name_zh", "")) == "导能" and int(s37.get("max_mana", 0)) == 60
		and str(s38.get("name_zh", "")) == "奥术飞弹" and int(s38.get("max_mana", 0)) == 60
		and str(s39.get("name_zh", "")) == "剑咏护壁" and int(s39.get("max_mana", 0)) == 60
		and str(s40.get("name_zh", "")) == "奥术洪流" and int(s40.get("max_mana", 0)) == 80
		and str(s37.get("desc_zh", "")).contains("30/40/50")
		and str(s38.get("desc_zh", "")).contains("4/5/7")
		and str(s40.get("desc_zh", "")).contains("最多 10"),
		"skills SKL_037~040 filled (导能/奥术飞弹/剑咏护壁/奥术洪流, mana 60/60/60/80)")
	var syn: Dictionary = RuleData.index("synergies").get("SYN_012", {})
	_check(int(syn.get("tier1_count", 0)) == 2 and int(syn.get("tier2_count", 0)) == 4
		and int(syn.get("tier3_count", 0)) == 6
		and str(syn.get("tier3_effect_id", "")) == "EFF_SYN_MAGE_6"
		and not str(syn.get("tier1_effect", "")).contains("全体友军伤害")
		and not str(syn.get("tier2_effect", "")).contains("全体友军伤害"),
		"SYN_012 updated to 2/4/6 mage tiers, old team damage removed")
	var eff: Dictionary = RuleData.index("effects")
	var e2: Dictionary = eff.get("EFF_SYN_MAGE_2", {})
	var e4: Dictionary = eff.get("EFF_SYN_MAGE_4", {})
	var e6: Dictionary = eff.get("EFF_SYN_MAGE_6", {})
	_check(str(e2.get("kind", "")) == "utility" and str(e4.get("kind", "")) == "utility"
		and str(e6.get("kind", "")) == "utility"
		and str(e2.get("stat", "")) == "" and str(e4.get("stat", "")) == ""
		and str(e2.get("params", "")).contains("arcane_rules")
		and str(e4.get("params", "")).contains("arcane_rules")
		and str(e6.get("params", "")).contains("arcane_rules"),
		"EFF_SYN_MAGE_2/4/6 utility placeholders (no old amp)")
	var eq: Dictionary = RuleData.index("equipment")
	var q56: Dictionary = eq.get("EQP_056", {})
	var q57: Dictionary = eq.get("EQP_057", {})
	var q58: Dictionary = eq.get("EQP_058", {})
	var q59: Dictionary = eq.get("EQP_059", {})
	var q60: Dictionary = eq.get("EQP_060", {})
	var q61: Dictionary = eq.get("EQP_061", {})
	_check(str(q56.get("name_zh", "")) == "聚能法杖" and str(q56.get("rarity", "")) == "优质"
		and int(q56.get("cost", 0)) == 20 and str(q56.get("forge_from", "")) == "EQP_005"
		and str(q57.get("name_zh", "")) == "秘银法袍" and str(q57.get("rarity", "")) == "优质"
		and int(q57.get("cost", 0)) == 20 and str(q57.get("forge_from", "")) == "EQP_003"
		and str(q58.get("name_zh", "")) == "无尽回响" and str(q58.get("rarity", "")) == "传说"
		and int(q58.get("cost", 0)) == 60 and str(q58.get("forge_from", "")) == "EQP_056|EQP_057"
		and str(q59.get("name_zh", "")) == "法师转" and str(q59.get("rarity", "")) == "传说"
		and str(q59.get("grant_trait", "")) == "class:法师" and str(q59.get("forge_from", "")) == ""
		and str(q60.get("name_zh", "")) == "奥术王冠" and str(q60.get("rarity", "")) == "神话"
		and int(q60.get("cost", 0)) == 120 and str(q60.get("forge_from", "")) == "",
		"EQP_056~060 data: names/rarities/costs/forge_from/grant_trait")
	_check(str(q61.get("name_zh", "")) == "汲魔宝珠" and str(q61.get("rarity", "")) == "优质"
		and int(q61.get("cost", 0)) == 20 and str(q61.get("forge_from", "")) == "EQP_004"
		and str(q61.get("tags", "")) == "通用"
		and str(q61.get("effect_zh", "")).contains("每造成 6 点") and str(q61.get("effect_zh", "")).contains("30"),
		"EQP_061 汲魔宝珠 data: 优质20, forge 水晶球 EQP_004, tags 通用, text 6/30")
	_check(RuleData.table("equipment").size() == 76 and RuleData.table("characters").size() == 52,
		"data totals: 76 equipment / 52 characters")
	var rel: Dictionary = RuleData.index("relics").get("REL_011", {})
	_check(str(rel.get("name_zh", "")) == "星辰沙漏" and str(rel.get("rarity", "")) == "传说"
		and str(rel.get("effect_zh", "")).contains("30 点法力"),
		"REL_011 星辰沙漏 data")
	var evts: Dictionary = RuleData.index("events")
	var ev18: Dictionary = evts.get("EVT_018", {})
	var ev19: Dictionary = evts.get("EVT_019", {})
	var c18: Variant = JSON.parse_string(str(ev18.get("choices", "")))
	var c19: Variant = JSON.parse_string(str(ev19.get("choices", "")))
	_check(str(ev18.get("name_zh", "")) == "坍塌的法师塔" and c18 is Array and (c18 as Array).size() == 3
		and int((c18 as Array)[0].get("cost_gold", 0)) == 40
		and str(ev19.get("name_zh", "")) == "流亡的宗师" and c19 is Array and (c19 as Array).size() == 3
		and int((c19 as Array)[0].get("cost_gold", 0)) == 60,
		"EVT_018 坍塌的法师塔 / EVT_019 流亡的宗师 names and 3 choices (40/60 gold)")


# ---------------------------------------------------------------------------
func _test_tiers() -> void:
	# 0 / 2 / 4 / 6 档
	var ids := ["CH_003", "CH_020", "CH_026", "CH_027", "CH_032", "CH_047", "CH_048", "CH_049"]
	var expect := {1: 0, 2: 1, 4: 2, 6: 3}
	for n: int in [1, 2, 4, 6]:
		var sim := _sim(1, ["arcane"])
		for i: int in n:
			var u := _char(ids[i], 0, i % 4, i / 4, 100, 10, "SKL_038")
			_add(sim, [u])
		_add(sim, [_dummy("E", 1, 7, 3, 1000)])
		sim.start_battle()
		var arc: ArcaneRules = _rule(sim, "arcane")
		_check(arc.mage_tier(0) == int(expect[n]), "tier: %d mage -> tier %d" % [n, int(expect[n])])
	# 转职补人数：骑士(非法师)带法师转 + 1 法师 = 2 人 -> 2 档
	var sim2 := _sim(2, ["equip", "arcane"])
	var k := _char("CH_001", 0, 0, 0, 100, 10, "SKL_009", 1, 60, ["EQP_059"])
	var m := _char("CH_003", 0, 1, 0, 100, 10, "SKL_011")
	_add(sim2, [k, m, _dummy("E", 1, 7, 3, 1000)])
	sim2.start_battle()
	var arc2: ArcaneRules = _rule(sim2, "arcane")
	_check(arc2.mage_tier(0) == 1 and arc2.is_mage(k) and _near(k.mana_regen, 0.5),
		"tier: mage trans EQP_059 counts (+1) and gets mage effects (regen 0.5)")
	# 同名只算 1 人
	var sim3 := _sim(3, ["arcane"])
	_add(sim3, [_char("CH_003", 0, 0, 0, 100, 10, "SKL_011"), _char("CH_003", 0, 1, 0, 100, 10, "SKL_011"),
		_dummy("E", 1, 7, 3, 1000)])
	sim3.start_battle()
	_check((_rule(sim3, "arcane") as ArcaneRules).mage_tier(0) == 0,
		"tier: duplicate same id counts once (2x CH_003 -> tier 0)")
	# 双方通用：各算各的
	var sim4 := _sim(4, ["arcane"])
	_add(sim4, [_char("CH_003", 0, 0, 0, 100, 10, "SKL_011"), _char("CH_020", 0, 1, 0, 100, 10, "SKL_038"),
		_char("CH_026", 1, 6, 0, 100, 10, "SKL_021"), _char("CH_027", 1, 6, 1, 100, 10, "SKL_005"),
		_char("CH_032", 1, 5, 0, 100, 10, "SKL_023"), _char("CH_047", 1, 5, 1, 100, 10, "SKL_037")])
	sim4.start_battle()
	var arc4: ArcaneRules = _rule(sim4, "arcane")
	_check(arc4.mage_tier(0) == 1 and arc4.mage_tier(1) == 2
		and _near(sim4.units[0].mana_regen, 0.5) and _near(sim4.units[2].mana_regen, 0.5),
		"tier: both sides counted separately (side0 tier1, side1 tier2)")
	# force_mage_tier 只作用 side0
	var sim5 := _sim(5, ["arcane"])
	_add(sim5, [_char("CH_003", 0, 0, 0, 100, 10, "SKL_011"), _char("CH_020", 0, 1, 0, 100, 10, "SKL_038"),
		_char("CH_026", 1, 6, 0, 100, 10, "SKL_021"), _char("CH_027", 1, 6, 1, 100, 10, "SKL_005")])
	(sim5.rules[0] as ArcaneRules).force_mage_tier = 3
	sim5.start_battle()
	var arc5: ArcaneRules = _rule(sim5, "arcane")
	_check(arc5.mage_tier(0) == 3 and arc5.mage_tier(1) == 1,
		"tier: force_mage_tier only affects side 0 (side0=3, side1 auto=1)")
	# enabled 关闭一方：羁绊、装备、遗物、技能全部不生效
	var sim6 := _sim(6, ["equip", "arcane"], ["REL_011"])
	(sim6.rules[sim6.rules.size() - 1] as ArcaneRules).enabled = [true, false]
	var en_mage := _char("CH_003", 1, 6, 0, 100, 10, "SKL_037", 1, 60, ["EQP_057"])
	var en_mage2 := _char("CH_020", 1, 6, 1, 100, 10, "SKL_038", 1, 60, ["EQP_061"])
	var en_target := _dummy("T", 0, 0, 0, 1000)
	_add(sim6, [en_mage, en_mage2, en_target])
	sim6.start_battle()
	var arc6: ArcaneRules = _rule(sim6, "arcane")
	_check(arc6.mage_tier(1) == 0 and _near(en_mage.mana_regen, 0.0) and en_mage.shield == 0
		and en_mage.mana == 0 and arc6.cast_count(1) == 0,
		"enabled[side]=false: no tier/regen/robe shield/hourglass on that side")
	# 关闭时技能不生效：SKL_037 落到默认 2 倍攻击伤害（10 -> 20），不充能不过载
	sim6._resolve_cast(en_mage)
	_check(en_target.hp == 1000 - 20 and en_mage.hp == 140 and arc6.cast_count(1) == 0,
		"enabled[side]=false: new skill falls back to default 2x damage, no chain/backlash")
	# 2 档回蓝：0.5/tick -> 10 tick +5；不加法力条/no_mana_gain 跳过；clear 精确还原
	var sim7 := _sim(7, ["arcane"])
	var m7 := _char("CH_003", 0, 0, 0, 100, 10, "SKL_011", 1, 60)
	var m7b := _char("CH_020", 0, 1, 0, 100, 10, "SKL_038", 1, 60)
	var m7c := _char("CH_026", 0, 2, 0, 100, 10, "SKL_021", 1, 60)
	m7c.no_mana_gain = true
	var nomana := _char("CH_027", 0, 3, 0, 100, 10, "SKL_005", 1, 0)
	var far := _dummy("E", 1, 7, 3, 100000)
	_add(sim7, [m7, m7b, m7c, nomana, far])
	sim7.start_battle()
	_check(_near(m7.mana_regen, 0.5) and _near(m7b.mana_regen, 0.5)
		and _near(m7c.mana_regen, 0.0) and _near(nomana.mana_regen, 0.0),
		"regen 2-tier: 0.5/tick on mana-bar mages, skipped for no_mana_gain / no mana bar")
	_add(sim7, [])
	for _i: int in 10:
		sim7._apply_mana_regen(m7)
	_check(m7.mana == 5, "regen 2-tier: 10 ticks -> +5 mana (0.5/tick)")
	var arc7: ArcaneRules = _rule(sim7, "arcane")
	arc7.clear_battle_effects(sim7)
	_check(_near(m7.mana_regen, 0.0) and _near(m7b.mana_regen, 0.0),
		"regen clear_battle_effects restores mana_regen exactly (0.5 -> 0)")
	# 没有 resolver 时直接改
	var sim8 := _sim(8, ["arcane"])
	sim8.resolver = null
	var m8 := _char("CH_003", 0, 0, 0, 100, 10, "SKL_011", 1, 60)
	var m8b := _char("CH_020", 0, 1, 0, 100, 10, "SKL_038", 1, 60)
	_add(sim8, [m8, m8b, _dummy("E", 1, 7, 3, 1000)])
	sim8.start_battle()
	_check(_near(m8.mana_regen, 0.5) and _near(m8b.mana_regen, 0.5),
		"regen 2-tier without resolver: direct mana_regen +0.5")
	(_rule(sim8, "arcane") as ArcaneRules).clear_battle_effects(sim8)
	_check(_near(m8.mana_regen, 0.0) and _near(m8b.mana_regen, 0.0),
		"regen clear without resolver restores mana_regen (0.5 -> 0)")


# ---------------------------------------------------------------------------
func _test_chain() -> void:
	# 刚好一半不放，多 1 点就放
	var sim := _sim(1, ["arcane"])
	var caster := _char("CH_020", 0, 0, 0, 100, 10, "SKL_038", 1, 60)
	caster.hp = 50
	var ally := _char("CH_003", 0, 0, 1, 100, 10, "SKL_011", 1, 60)
	var foe := _dummy("E", 1, 3, 0, 100000)
	_add(sim, [caster, ally, foe])
	sim.start_battle()
	sim._resolve_cast(caster)
	var arc: ArcaneRules = _rule(sim, "arcane")
	# 4 发 × 0.8 × 10 = 8/发 → 32
	_check(foe.hp == 100000 - 32 and caster.hp == 50 and arc.cast_count(0) == 1,
		"chain gate: hp exactly half (50/100) -> no chain (32 dmg, hp 50, casts 1)")
	var sim2 := _sim(2, ["arcane"])
	var caster2 := _char("CH_020", 0, 0, 0, 100, 10, "SKL_038", 1, 60)
	caster2.hp = 51
	var ally2 := _char("CH_003", 0, 0, 1, 100, 10, "SKL_011", 1, 60)
	var foe2 := _dummy("E", 1, 3, 0, 100000)
	_add(sim2, [caster2, ally2, foe2])
	sim2.start_battle()
	sim2._resolve_cast(caster2)
	# 连放 4 × round(8*0.6)=5 → 20；反噬 round(100*0.08)=8 -> hp 43
	_check(foe2.hp == 100000 - 32 - 20 and caster2.hp == 43
		and (_rule(sim2, "arcane") as ArcaneRules).cast_count(0) == 2,
		"chain gate: hp 51/100 -> 1 chain (52 dmg), backlash 8 -> hp 43, casts 2")
	# 6 档中途跌到一半以下停：tier3 n=2，hp 54 -> 连放 1 次后 46 停
	var sim3 := _sim(3, ["arcane"])
	var mages3: Array = []
	var ids6 := ["CH_020", "CH_003", "CH_026", "CH_027", "CH_032", "CH_047"]
	var caster3: BattleUnit = null
	for i: int in ids6.size():
		var u := _char(ids6[i], 0, i % 4, i / 4, 100, 10, "SKL_038" if i == 0 else "SKL_011", 1, 60)
		if i == 0:
			caster3 = u
			u.hp = 54
		mages3.append(u)
	var sink3 := mages3[1] as BattleUnit
	sink3.max_hp = 1000
	sink3.hp = 1  # 4 档回血目标（比例最低），避免治疗改变施法者血量
	var foe3 := _dummy("E", 1, 7, 3, 100000)
	_add(sim3, mages3)
	_add(sim3, [foe3])
	sim3.start_battle()
	sim3._resolve_cast(caster3)
	_check(foe3.hp == 100000 - 32 - 20 and caster3.hp == 46
		and (_rule(sim3, "arcane") as ArcaneRules).cast_count(0) == 2,
		"chain stop mid-way: 6-tier hp 54 -> 1 chain then hp 46 <= half stops")
	# 敌人死光停（正常施法就打死）
	var sim4 := _sim(4, ["arcane"])
	var caster4 := _char("CH_020", 0, 0, 0, 100, 10, "SKL_038", 1, 60)
	caster4.hp = 80
	var foe4 := _dummy("E", 1, 3, 0, 32)
	var mages4: Array = [caster4]
	for i2: int in 5:
		mages4.append(_char(ids6[i2 + 1], 0, i2, 2, 100, 0, "SKL_011", 1, 60))
	(mages4[1] as BattleUnit).max_hp = 1000
	(mages4[1] as BattleUnit).hp = 1
	_add(sim4, mages4)
	_add(sim4, [foe4])
	sim4.start_battle()
	sim4._resolve_cast(caster4)
	_check(not foe4.is_alive() and caster4.hp == 80
		and (_rule(sim4, "arcane") as ArcaneRules).cast_count(0) == 1,
		"chain stop: enemy dies from normal cast -> no chain, no backlash")
	# 第一轮连放打死最后一个敌人 -> 停，不吃第二轮
	var sim5 := _sim(5, ["arcane"])
	var caster5 := _char("CH_020", 0, 0, 0, 100, 10, "SKL_038", 1, 60)
	caster5.hp = 80
	var foe5 := _dummy("E", 1, 3, 0, 40)
	var mages5: Array = [caster5]
	for i3: int in 5:
		mages5.append(_char(ids6[i3 + 1], 0, i3, 2, 100, 0, "SKL_011", 1, 60))
	(mages5[1] as BattleUnit).max_hp = 1000
	(mages5[1] as BattleUnit).hp = 1  # 4 档回血目标
	_add(sim5, mages5)
	_add(sim5, [foe5])
	sim5.start_battle()
	sim5._resolve_cast(caster5)
	_check(not foe5.is_alive() and caster5.hp == 72
		and (_rule(sim5, "arcane") as ArcaneRules).cast_count(0) == 2,
		"chain stop: enemy dies in chain 1 -> one backlash only (hp 72, casts 2)")
	# 6 档最多 2 次
	var sim6 := _sim(6, ["arcane"])
	var mages6: Array = []
	var caster6: BattleUnit = null
	for i4: int in ids6.size():
		var u6 := _char(ids6[i4], 0, i4 % 4, i4 / 4, 100, 10, "SKL_038" if i4 == 0 else "SKL_011", 1, 60)
		if i4 == 0:
			caster6 = u6
		mages6.append(u6)
	(mages6[1] as BattleUnit).max_hp = 1000
	(mages6[1] as BattleUnit).hp = 1
	var foe6 := _dummy("E", 1, 7, 3, 100000)
	_add(sim6, mages6)
	_add(sim6, [foe6])
	sim6.start_battle()
	sim6._resolve_cast(caster6)
	# 32 + 20 + 20 = 72；反噬 8×2=16 -> hp 84；cast 3
	_check(foe6.hp == 100000 - 72 and caster6.hp == 84
		and (_rule(sim6, "arcane") as ArcaneRules).cast_count(0) == 3,
		"chain 6-tier max 2 chains (72 dmg, hp 84, casts 3)")
	# 第一发打死人后第二发换目标（导能单体）
	var sim7 := _sim(7, ["arcane"])
	var caster7 := _char("CH_047", 0, 0, 0, 100, 10, "SKL_037", 1, 60)
	var ally7 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var e7a := _dummy("EA", 1, 2, 0, 8)
	var e7b := _dummy("EB", 1, 2, 1, 1000)
	var far7 := _dummy("EF", 1, 7, 3, 1000)
	_add(sim7, [caster7, ally7, e7a, e7b, far7])
	sim7.start_battle()
	sim7._resolve_cast(caster7)
	# normal 10 kills EA; chain re-targets EB for round(10*0.6)=6; backlash 8 -> 92
	_check(not e7a.is_alive() and e7b.hp == 1000 - 6 and far7.hp == 1000
		and caster7.hp == 92,
		"chain re-target: kill first target, chain hits next (EB -6, far untouched, hp 92)")
	# recast 公开入口：不清法力、不触发 on_cast_start / on_cast、不会再触发连放、发 on_chain_cast
	var sim8 := _sim(8, ["arcane"])
	var caster8 := _char("CH_047", 0, 0, 0, 100, 10, "SKL_037", 1, 60)
	var ally8 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var foe8 := _dummy("E", 1, 3, 0, 1000)
	_add(sim8, [caster8, ally8, foe8])
	var probe8 := ProbeRule.new()
	probe8.crit_mult = 1.0
	probe8.crit_calls = 0
	sim8.event_sink = func(ev: String, pl: Dictionary) -> void:
		if ev == "on_chain_cast" or ev == "on_cast" or ev == "on_cast_start":
			_chain_events.append({"event": ev, "payload": pl})
	_chain_events.clear()
	sim8.start_battle()
	sim8.rules.append(probe8)
	caster8.mana = 37
	sim8.recast(caster8, 0.6)
	# ProbeRule.skill_cast_crit active=true forces crit x1.0; 导能 10*0.6=6
	_check(caster8.mana == 37 and caster8.hp == 100 and foe8.hp == 1000 - 6
		and (_rule(sim8, "arcane") as ArcaneRules).cast_count(0) == 0
		and probe8.on_cast_start_calls == 0 and probe8.crit_calls == 1
		and _chain_events.size() == 1 and str(_chain_events[0]["event"]) == "on_chain_cast"
		and _near(float((_chain_events[0]["payload"] as Dictionary).get("scale", 0.0)), 0.6)
		and _near(sim8.cast_scale(caster8), 1.0),
		"recast: keeps mana, no on_cast_start/on_cast, no cast_count/backlash, emits on_chain_cast(0.6)")
	# 每次施法/连放单独判暴击 + 只取整一次
	var sim9 := _sim(9, ["arcane"])
	var caster9 := _char("CH_047", 0, 0, 0, 100, 10, "SKL_037", 1, 60)
	var ally9 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var foe9 := _dummy("E", 1, 3, 0, 1000)
	_add(sim9, [caster9, ally9, foe9])
	sim9.start_battle()
	var probe9 := ProbeRule.new()
	probe9.crit_mult = 1.2
	sim9.rules.append(probe9)
	sim9._resolve_cast(caster9)
	# 正常：round(10 * 1.2)=12；连放：round(10 * 1.2 * 0.6)=round(7.2)=7；反噬 8 -> 92
	_check(foe9.hp == 1000 - 12 - 7 and caster9.hp == 92 and probe9.crit_calls == 2,
		"crit: normal and chain each roll once (12 + round(10*1.2*0.6)=7; crit_calls 2)")
	# 6 档 2 次连放都判暴击（crit_calls=3）
	var sim10 := _sim(10, ["arcane"])
	var mages10: Array = []
	var caster10: BattleUnit = null
	for i5: int in ids6.size():
		var u10 := _char(ids6[i5], 0, i5 % 4, i5 / 4, 100, 10, "SKL_038" if i5 == 0 else "SKL_011", 1, 60)
		if i5 == 0:
			caster10 = u10
		mages10.append(u10)
	(mages10[1] as BattleUnit).max_hp = 1000
	(mages10[1] as BattleUnit).hp = 1
	var foe10 := _dummy("E", 1, 7, 3, 100000)
	_add(sim10, mages10)
	_add(sim10, [foe10])
	sim10.start_battle()
	var probe10 := ProbeRule.new()
	probe10.crit_mult = 1.0
	sim10.rules.append(probe10)
	sim10._resolve_cast(caster10)
	_check(probe10.crit_calls == 3, "crit: 6-tier 2 chains -> skill crit rolled 3 times total")


var _chain_events: Array = []


# ---------------------------------------------------------------------------
func _test_backlash() -> void:
	# 护盾全挡 / 挡一部分 / 最少留 1 / 事件字段
	var sim := _sim(1, ["equip", "arcane"])
	var u := _dummy("U", 0, 0, 0, 100, 0)
	u.mana = 30
	u.max_mana = 60
	var ev := EventRec.new()
	sim.event_sink = func(event: String, payload: Dictionary) -> void: ev.on_event(event, payload)
	_add(sim, [u, _dummy("E", 1, 7, 3, 1000)])
	sim.start_battle()
	var equip_r: EquipRules = _rule(sim, "equip")
	var shield0 := 10
	u.shield = shield0
	var r1 := sim.apply_backlash(u, 8)
	var ev1: Dictionary = _last_event(ev, "on_backlash")
	_check(r1 == 0 and u.hp == 100 and u.shield == 2 and u.mana == 30
		and int(ev1.get("hp_loss", -1)) == 0 and int(ev1.get("absorbed", -1)) == 8,
		"backlash: shield absorbs all 8 (shield 10->2, hp 100, returns 0, event 0/8, no mana)")
	u.shield = 5
	var r2 := sim.apply_backlash(u, 8)
	var ev2: Dictionary = _last_event(ev, "on_backlash")
	_check(r2 == 3 and u.hp == 97 and u.shield == 0
		and int(ev2.get("hp_loss", -1)) == 3 and int(ev2.get("absorbed", -1)) == 5,
		"backlash: partial shield 5 -> hp loss 3 (hp 97, returns 3, event 3/5)")
	var u2 := _dummy("U2", 0, 1, 0, 5, 0)
	u2.max_mana = 60
	u2.mana = 11
	_add(sim, [u2])
	var r3 := sim.apply_backlash(u2, 8)
	_check(r3 == 4 and u2.hp == 1 and u2.mana == 11 and u2.damage_taken == 0,
		"backlash: leaves at least 1 hp (5-8 -> hp 1, returns 4), no mana, no damage_taken")
	# 不触发 after_damage
	var probe := ProbeRule.new()
	probe.crit_mult = 1.0
	sim.rules.append(probe)
	sim.apply_backlash(u2, 5)
	_check(probe.after_damage_calls == 0 and u2.damage_taken == 0,
		"backlash: does not call after_damage / damage_taken")
	# 不能被守卫分担、不给誓言（4 守卫）
	var sim_o := _sim(2, ["oath", "arcane"])
	var oath_r: OathRules = _rule(sim_o, "oath")
	oath_r.force_guard_tier = 2
	var g0 := _mk("CH_001", 0, 1, 1)
	var g1 := _mk("CH_006", 0, 1, 2)
	g0.max_hp = 500
	g0.hp = 500
	g1.max_hp = 500
	g1.hp = 500
	var foe_o := _dummy("E", 1, 7, 3, 10000)
	_add(sim_o, [g0, g1, foe_o])
	sim_o.start_battle()
	# 注意 start_battle 会给守卫加 25% 生命；直接按当前 max_hp 检查
	var g0_hp_before := g0.hp
	var g1_hp_before := g1.hp
	var loss_o := sim_o.apply_backlash(g0, 8)
	_check(loss_o == 8 and g0.hp == g0_hp_before - 8 and g1.hp == g1_hp_before
		and oath_r.get_oath(g0) == 0 and g0.damage_taken == 0,
		"backlash: not shared by 4-guard oath, gives no oath, no damage_taken")
	# 不触发骑士援护（跌过一半时设 blood_no_knight_aid）
	var sim_h := _sim(3, ["human", "blood", "arcane"])
	var human_r: HumanRules = _rule(sim_h, "human")
	human_r.disabled_talents = ["hp", "mana_regen", "atk", "def", "skill_amp", "atk_speed", "hp_regen", "crit", "lifesteal"]
	var knight := _mk("CH_001", 0, 0, 0)
	knight.max_hp = 100
	knight.hp = 100
	var ally_h := _dummy("CH_003", 0, 0, 1, 100, 0)
	ally_h.max_hp = 100
	ally_h.hp = 47
	ally_h.skill_id = "SKL_011"
	_add(sim_h, [knight, ally_h, _dummy("E", 1, 7, 3, 1000)])
	sim_h.start_battle()
	human_r.on_tick(sim_h)
	_check(ally_h.shield == 40, "knight aid control: adjacent ally below half gets 40 shield")
	ally_h.shield = 0
	ally_h.hp = 55
	# 清掉已用援护记录用新骑士
	var sim_h2 := _sim(4, ["human", "blood", "arcane"])
	var human_r2: HumanRules = _rule(sim_h2, "human")
	human_r2.disabled_talents = human_r.disabled_talents
	var knight2 := _mk("CH_001", 0, 0, 0)
	knight2.max_hp = 100
	knight2.hp = 100
	var ally_h2 := _dummy("CH_003", 0, 0, 1, 100, 0)
	ally_h2.max_hp = 100
	ally_h2.hp = 55
	ally_h2.skill_id = "SKL_011"
	_add(sim_h2, [knight2, ally_h2, _dummy("E", 1, 7, 3, 1000)])
	sim_h2.start_battle()
	sim_h2.apply_backlash(ally_h2, 8)
	human_r2.on_tick(sim_h2)
	_check(ally_h2.hp == 47 and ally_h2.has_meta("blood_no_knight_aid") and ally_h2.shield == 0,
		"backlash: crossing below half sets blood_no_knight_aid, knight aid does not trigger")
	# 献血后受击清除标记
	sim_h2.deal_damage(knight2, ally_h2, 1)
	_check(not ally_h2.has_meta("blood_no_knight_aid"),
		"after_damage (real hit) clears blood_no_knight_aid as before")
	# BloodRules.on_backlash 刷新已损失生命动态属性（魔化战士嗜血）
	var sim_b := _sim(5, ["blood", "arcane"])
	var bers := _mk("CH_041", 0, 0, 0)
	bers.max_hp = 140
	bers.hp = 140
	bers.atk = 18
	var d1 := _mk("CH_026", 0, 1, 0)
	var d2 := _mk("CH_016", 0, 2, 0)
	_add(sim_b, [bers, d1, d2, _dummy("E", 1, 7, 3, 1000)])
	sim_b.start_battle()
	# 2 恶魔；魔化战士 140 血，失去 14 -> floor(14*10/140)=1 步 -> 攻击 +round(18*10%)=2
	var atk0 := bers.atk
	sim_b.apply_backlash(bers, 14)
	_check(sim_b.rules.size() > 0 and bers.atk == atk0 + 2 and bers.hp == 126,
		"BloodRules.on_backlash refreshes missing-hp buffs (魔化战士 atk +2 at 10% missing)")


func _last_event(ev: EventRec, name: String) -> Dictionary:
	for i in range(ev.events.size() - 1, -1, -1):
		if str((ev.events[i] as Dictionary).get("event", "")) == name:
			return (ev.events[i] as Dictionary).get("payload", {}) as Dictionary
	return {}


# ---------------------------------------------------------------------------
func _test_blood_interaction() -> void:
	# 恶魔巫师一轮只献血 1 次，第二发仍有 +60%
	var sim := _sim(1, ["blood", "arcane"])
	var caster := _char("CH_026", 0, 0, 0, 200, 20, "SKL_021", 1, 80)
	var mage_ally := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var demon_ally := _char("CH_041", 0, 1, 0, 100, 0, "SKL_020", 1, 0)
	var foe := _dummy("E", 1, 3, 0, 10000)
	_add(sim, [caster, mage_ally, demon_ally, foe])
	sim.start_battle()
	var blood_r: BloodRules = _rule(sim, "blood")
	var arc: ArcaneRules = _rule(sim, "arcane")
	sim._resolve_cast(caster)
	# 献血 10%*200=20 (hp 180 -> missing 10% -> 血焰再 +10%，倍率 1.6+0.1=1.7)；
	# 正常 round(40*1.7)=68；连放 ×0.6 -> round(68*0.6)=round(40.8)=41；反噬 16 -> hp 164
	_check(caster.hp == 164 and blood_r.paid_total(caster) == 20 and foe.hp == 10000 - 68 - 41
		and arc.cast_count(0) == 2,
		"demon warlock: blood paid once (20), 68 + 41 (still +60% & missing +10%), backlash 16 -> hp 164")
	# 带血祭杖也只扣 1 次，伤害叠加 +60%+60%
	var sim2 := _sim(2, ["blood", "arcane"])
	var caster2 := _char("CH_026", 0, 0, 0, 200, 20, "SKL_021", 1, 80, ["EQP_027"])
	var mage_ally2 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var demon_ally2 := _char("CH_041", 0, 1, 0, 100, 0, "SKL_020", 1, 0)
	var foe2 := _dummy("E", 1, 3, 0, 10000)
	_add(sim2, [caster2, mage_ally2, demon_ally2, foe2])
	sim2.start_battle()
	var blood_r2: BloodRules = _rule(sim2, "blood")
	sim2._resolve_cast(caster2)
	# 献血 20+16=36 (hp 164 -> missing 18% -> 血焰 +10%)；倍率 1+0.6+0.6+0.1=2.3：
	# 正常 round(40*2.3)=92；连放 round(92*0.6)=round(55.2)=55；反噬 16 -> hp 148
	_check(caster2.hp == 148 and blood_r2.paid_total(caster2) == 36
		and foe2.hp == 10000 - 92 - 55,
		"demon warlock + 血祭杖: pays once (36 = 10%+8%), 92 + 55 dmg, backlash 16 -> hp 148")
	# 焰狱法师第二次焚身按扣完血算
	var sim3 := _sim(3, ["blood", "arcane"])
	var immo := _char("CH_032", 0, 0, 0, 200, 20, "SKL_023", 1, 80)
	var mage_ally3 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var demon_ally3 := _char("CH_041", 0, 1, 0, 100, 0, "SKL_020", 1, 0)
	var foe3 := _dummy("E", 1, 3, 0, 10000)
	_add(sim3, [immo, mage_ally3, demon_ally3, foe3])
	sim3.start_battle()
	sim3._resolve_cast(immo)
	# 献血 20 -> hp 180, missing 20: base=20+20*0.3=26, ×1.6=round(41.6)=42；连放：仍 missing 20 -> 42，×0.6=round(25.2)=25；反噬 16 -> hp 164
	_check(immo.hp == 164 and foe3.hp == 10000 - 42 - 25
		and (_rule(sim3, "blood") as BloodRules).paid_total(immo) == 20,
		"immolate chain: 2nd cast uses post-blood missing 20 (42 + 25), backlash 16 -> hp 164")


# ---------------------------------------------------------------------------
func _test_skills() -> void:
	# ---- 导能：1× 攻击伤害 + 相邻 1 格法力比例最高的友方法师 30/40/50 ----
	var sim := _sim(1, ["arcane"])
	var caster := _char("CH_047", 0, 0, 1, 45, 10, "SKL_037", 1, 60)
	caster.max_hp = 90
	caster.hp = 45  # 刚好一半不连放
	var ma := _char("CH_003", 0, 1, 1, 100, 0, "SKL_011", 1, 60)
	ma.mana = 10
	var mb := _char("CH_020", 0, 1, 0, 100, 0, "SKL_038", 1, 60)
	mb.mana = 20
	var other_app := _char("CH_047", 0, 0, 0, 100, 0, "SKL_037", 1, 60)
	other_app.mana = 50
	var foe := _dummy("E", 1, 7, 3, 1000)
	_add(sim, [caster, ma, mb, other_app, foe])
	sim.start_battle()
	sim._resolve_cast(caster)
	# damage 10；mb (20/60) > ma (10/60)，other_app 带导能排除 -> mb +30 = 50
	_check(foe.hp == 1000 - 10 and mb.mana == 50 and ma.mana == 10 and other_app.mana == 50,
		"conduit: 1x atk dmg 10, feeds highest-ratio adjacent mage +30 (20->50), skips 导能 holder")
	# 二星 +40、三星 +50、满法力截断
	for case: Array in [[2, 40, 5, 45], [3, 50, 40, 60]]:
		var sim_s := _sim(2, ["arcane"])
		var c_s := _char("CH_047", 0, 0, 1, 45, 10, "SKL_037", int(case[0]), 60)
		c_s.max_hp = 90
		c_s.hp = 45
		var a_s := _char("CH_003", 0, 1, 1, 100, 0, "SKL_011", 1, 60)
		a_s.mana = int(case[2])
		_add(sim_s, [c_s, a_s, _dummy("E", 1, 3, 0, 1000)])
		sim_s.start_battle()
		sim_s._resolve_cast(c_s)
		_check(a_s.mana == int(case[3]),
			"conduit star %d: +%d mana clamped (mana %d -> %d)" % [int(case[0]), int(case[1]), int(case[2]), int(case[3])])
	# 两名学徒相邻不会互相充能
	var sim2 := _sim(3, ["arcane"])
	var ap1 := _char("CH_047", 0, 0, 1, 45, 10, "SKL_037", 1, 60)
	ap1.max_hp = 90
	ap1.hp = 45
	var ap2 := _char("CH_047", 0, 0, 0, 90, 0, "SKL_037", 1, 60)
	ap2.mana = 30
	_add(sim2, [ap1, ap2, _dummy("E", 1, 3, 0, 1000)])
	sim2.start_battle()
	sim2._resolve_cast(ap1)
	_check(ap2.mana == 30, "conduit: two adjacent 学徒 do not feed each other")
	# 学徒隔 2 格充不到
	var sim3 := _sim(4, ["arcane"])
	var ap3 := _char("CH_047", 0, 0, 1, 45, 10, "SKL_037", 1, 60)
	ap3.max_hp = 90
	ap3.hp = 45
	var m3 := _char("CH_020", 0, 2, 1, 100, 0, "SKL_038", 1, 60)
	m3.mana = 10
	_add(sim3, [ap3, m3, _dummy("E", 1, 7, 3, 1000)])
	sim3.start_battle()
	sim3._resolve_cast(ap3)
	_check(m3.mana == 10, "conduit: mage 2 cells away (distance 2) not fed")
	# 满法力和变身中跳过；没有法力条跳过
	var sim4 := _sim(5, ["arcane"])
	var ap4 := _char("CH_047", 0, 0, 1, 45, 10, "SKL_037", 1, 60)
	ap4.max_hp = 90
	ap4.hp = 45
	var full_m := _char("CH_020", 0, 1, 1, 100, 0, "SKL_038", 1, 60)
	full_m.mana = 60
	var no_gain_m := _char("CH_003", 0, 1, 0, 100, 0, "SKL_011", 1, 60)
	no_gain_m.mana = 0
	no_gain_m.no_mana_gain = true
	var no_bar_m := _char("CH_026", 0, 0, 0, 100, 0, "SKL_021", 1, 0)
	_add(sim4, [ap4, full_m, no_gain_m, no_bar_m, _dummy("E", 1, 7, 3, 1000)])
	sim4.start_battle()
	sim4._resolve_cast(ap4)
	_check(full_m.mana == 60 and no_gain_m.mana == 0 and no_bar_m.mana == 0,
		"conduit: skips full mana, no_mana_gain (变身中), and no mana bar")
	# 导能连放：伤害 ×0.6，法力不打折
	var sim5 := _sim(6, ["arcane"])
	var ap5 := _char("CH_047", 0, 0, 1, 90, 10, "SKL_037", 1, 60)
	ap5.max_hp = 90
	ap5.hp = 90
	var m5 := _char("CH_020", 0, 1, 1, 100, 0, "SKL_038", 1, 60)
	m5.mana = 10
	var foe5 := _dummy("E", 1, 7, 3, 1000)
	_add(sim5, [ap5, m5, foe5])
	sim5.start_battle()
	sim5._resolve_cast(ap5)
	# normal 10 +235? feed +30 (10->40); chain dmg round(10*.6)=6, feed +30 (40->60 clamp); backlash 7 -> hp 83
	_check(foe5.hp == 1000 - 10 - 6 and m5.mana == 60 and ap5.hp == 83
		and (_rule(sim5, "arcane") as ArcaneRules).cast_count(0) == 2,
		"conduit chain: dmg 10+6, mana feed not discounted (10->40->60), backlash round(7.2)=7 -> hp 83")
	# ---- 奥术飞弹：4/5/7 发 × 0.8 atk ----
	for star_case: Array in [[1, 32], [2, 40], [3, 56]]:
		var sim_m := _sim(7, ["arcane"])
		var m_m := _char("CH_020", 0, 0, 0, 30, 10, "SKL_038", int(star_case[0]), 60)
		m_m.max_hp = 100
		m_m.hp = 30  # <= 一半不连放
		var f_m := _dummy("E", 1, 3, 0, 10000)
		_add(sim_m, [m_m, f_m])
		sim_m.start_battle()
		sim_m._resolve_cast(m_m)
		_check(f_m.hp == 10000 - int(star_case[1]),
			"missiles star %d: %d missiles x 8 = %d dmg" % [int(star_case[0]), int((star_case[1] as int) / 8), int(star_case[1])])
	# 敌人死光就停（16 血只吃 2 发）
	var sim_m2 := _sim(8, ["arcane"])
	var m_m2 := _char("CH_020", 0, 0, 0, 30, 10, "SKL_038", 1, 60)
	m_m2.max_hp = 100
	m_m2.hp = 30
	var f_m2 := _dummy("E", 1, 3, 0, 16)
	_add(sim_m2, [m_m2, f_m2])
	sim_m2.start_battle()
	sim_m2._resolve_cast(m_m2)
	_check(not f_m2.is_alive(), "missiles stop when enemies are dead (16 hp dies in 2 hits)")
	# ---- 剑咏护壁：自己 + 2 名队友各 15% 自身最大生命护盾；先法师，再按比例低到高 ----
	var sim_b := _sim(9, ["arcane"])
	var sword := _char("CH_048", 0, 0, 0, 100, 0, "SKL_039", 1, 60)
	sword.max_hp = 200
	sword.hp = 100  # 一半不连放
	var bm1 := _char("CH_003", 0, 2, 0, 80, 0, "SKL_011", 1, 60)
	bm1.max_hp = 100
	bm1.hp = 80
	var bm2 := _char("CH_020", 0, 2, 1, 30, 0, "SKL_038", 1, 60)
	bm2.max_hp = 100
	bm2.hp = 30
	var bn1 := _char("CH_001", 0, 1, 0, 10, 0, "SKL_009", 1, 0)
	bn1.max_hp = 100
	bn1.hp = 10
	var bn2 := _char("CH_006", 0, 1, 1, 90, 0, "SKL_012", 1, 0)
	bn2.max_hp = 100
	bn2.hp = 90
	_add(sim_b, [sword, bm1, bm2, bn1, bn2, _dummy("E", 1, 7, 3, 1000)])
	sim_b.start_battle()
	sim_b._resolve_cast(sword)
	# tier? 法师: sword, bm1, bm2 = 3 -> tier1（2 档）；sword hp=100/200 一半 -> 不连放
	# self round(200*.15)=30; mages sorted ratio: bm2 .3 -> 15, bm1 .8 -> 15; non-mages skip
	_check(sword.shield == 30 and bm2.shield == 15 and bm1.shield == 15
		and bn1.shield == 0 and bn2.shield == 0,
		"bladeward: self + 15% max hp; 2 mages first (lower ratio first), non-mages not picked")
	# 法师不足 2 名时按比例补非法师；连放护盾 ×0.6
	var sim_b2 := _sim(10, ["arcane"])
	var sword2 := _char("CH_048", 0, 0, 0, 200, 0, "SKL_039", 1, 60)
	sword2.max_hp = 200
	var bm := _char("CH_020", 0, 2, 0, 60, 0, "SKL_038", 1, 60)
	bm.max_hp = 100
	bm.hp = 60
	var bn := _char("CH_001", 0, 2, 1, 10, 0, "SKL_009", 1, 0)
	bn.max_hp = 100
	bn.hp = 10
	_add(sim_b2, [sword2, bm, bn, _dummy("E", 1, 7, 3, 1000)])
	sim_b2.start_battle()
	sim_b2._resolve_cast(sword2)
	# 只有 sword2 + bm 两个法师 -> tier1；hp 200/200 > 一半 -> 连放 1 次
	# normal: self round(200*.15)=30, bm round(100*.15)=15, bn round(100*.15)=15
	# chain: pct .15*.6=.09: self +round(18)=18 (48), bm +9 (24), bn +9 (24)
	# backlash round(200*.08)=16 先扣自身护盾 48-16=32 -> hp 200
	_check(sword2.shield == 32 and bm.shield == 24 and bn.shield == 24 and sword2.hp == 200,
		"bladeward chain: shields x0.6 (self 48-16=32 after backlash, mage 24, non-mage 24), hp 200")
	# ---- 奥术洪流：3 + 本场本方已放技能次数（连放也算，不含正在放的），最多 10 ----
	var sim_t := _sim(11, ["arcane"])
	var arch := _char("CH_049", 0, 0, 0, 20, 10, "SKL_040", 1, 80)
	arch.max_hp = 100
	arch.hp = 20  # 不连放
	var tp_ally := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var tf := _dummy("E", 1, 3, 0, 100000)
	_add(sim_t, [arch, tp_ally, tf])
	sim_t.start_battle()
	var arc_t: ArcaneRules = _rule(sim_t, "arcane")
	var expected_dmg := 0
	for k: int in 9:
		var n_cast := mini(3 + k, 10)
		expected_dmg += n_cast * 6
		sim_t._resolve_cast(arch)
	_check(tf.hp == 100000 - expected_dmg and arc_t.cast_count(0) == 9,
		"torrent: casts 1..9 fire min(3+k,10) missiles x6 (cap 10; total %d)" % expected_dmg)
	# 双方各记各的；连放计入且不含正在放的连放
	var sim_t2 := _sim(12, ["arcane"])
	var arch0 := _char("CH_049", 0, 0, 0, 20, 10, "SKL_040", 1, 80)
	arch0.max_hp = 100
	arch0.hp = 20
	var ally_mage := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var arch1 := _char("CH_049", 1, 6, 0, 20, 10, "SKL_040", 1, 80)
	arch1.max_hp = 100
	arch1.hp = 20
	var ally1 := _char("CH_003", 1, 6, 1, 100, 0, "SKL_011", 1, 60)
	_add(sim_t2, [arch0, ally_mage, arch1, ally1])
	sim_t2.start_battle()
	var arc_t2: ArcaneRules = _rule(sim_t2, "arcane")
	sim_t2._resolve_cast(arch1)  # side1 count 0 -> 3 missiles (18 dmg) to nearest side0
	_check(arc_t2.cast_count(1) == 1 and arc_t2.cast_count(0) == 0,
		"torrent: side1 cast count separate from side0")
	# 我方伤害验证：side1 3 发 ×6 = 18，打在 arch0 或 ally_mage 最近的（都距离? skip exact target）
	var sim_t3 := _sim(13, ["arcane"])
	var arch_c := _char("CH_049", 0, 0, 0, 100, 10, "SKL_040", 1, 80)
	arch_c.max_hp = 100
	var m_ally := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var tf3 := _dummy("E", 1, 3, 0, 100000)
	_add(sim_t3, [arch_c, m_ally, tf3])
	sim_t3.start_battle()
	sim_t3._resolve_cast(arch_c)
	# normal: 3 发×6=18 (cast_count->1); chain: n=3+1=4 发 × round(6*0.6)=round(3.6)=4 = 16；反噬 8 -> hp 92
	_check(tf3.hp == 100000 - 18 - 16 and arch_c.hp == 92
		and (_rule(sim_t3, "arcane") as ArcaneRules).cast_count(0) == 2,
		"torrent chain: normal 3x6=18, chain uses count 1 -> 4 missiles x round(3.6)=4 -> 16, backlash 8")


# ---------------------------------------------------------------------------
func _test_heal() -> void:
	# 4 档回血：给生命比例最低的存活队友（含自己，满血不算），不是数值最低
	var sim := _sim(1, ["arcane"])
	var caster := _char("CH_047", 0, 0, 0, 50, 20, "SKL_037", 1, 60)
	caster.max_hp = 50  # 满血且刚好一半不连放
	var a := _char("CH_020", 0, 0, 1, 60, 0, "SKL_038", 1, 60)
	a.max_hp = 100
	a.hp = 60  # 0.60
	var b := _char("CH_026", 0, 1, 0, 280, 0, "SKL_021", 1, 60)
	b.max_hp = 500
	b.hp = 280  # 0.56（数值高但比例最低）
	var c := _char("CH_027", 0, 1, 1, 100, 0, "SKL_005", 1, 60)
	var foe := _dummy("E", 1, 3, 0, 1000)
	_add(sim, [caster, a, b, c, foe])
	sim.start_battle()
	sim.deal_damage(caster, foe, 20)
	# 4 法师 -> tier2；伤害 20 -> 治疗 round(20*0.15)=3 -> b 283
	_check(b.hp == 283 and a.hp == 60 and c.hp == 100 and caster.hp == 50 and foe.hp == 980,
		"heal 4-tier: 20 dmg -> +3 to lowest ratio B (0.56 -> 283), not lowest hp A (60)")
	# 护盾吸收不算
	var sim2 := _sim(2, ["arcane"])
	var c2 := _char("CH_047", 0, 0, 0, 50, 20, "SKL_037", 1, 60)
	c2.max_hp = 50
	var b2 := _char("CH_026", 0, 1, 0, 280, 0, "SKL_021", 1, 60)
	b2.max_hp = 500
	b2.hp = 280
	var a2 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var c2b := _char("CH_027", 0, 1, 1, 100, 0, "SKL_005", 1, 60)
	var foe2 := _dummy("E", 1, 3, 0, 1000)
	foe2.shield = 50
	_add(sim2, [c2, b2, a2, c2b, foe2])
	sim2.start_battle()
	sim2.deal_damage(c2, foe2, 20)
	_check(b2.hp == 280 and foe2.hp == 1000 and foe2.shield == 30,
		"heal 4-tier: shield absorption (20) gives no actual loss -> no heal")
	# 满血队伍不治疗
	var sim3 := _sim(3, ["arcane"])
	var c3 := _char("CH_047", 0, 0, 0, 50, 20, "SKL_037", 1, 60)
	c3.max_hp = 50
	var a3 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var b3 := _char("CH_026", 0, 1, 0, 500, 0, "SKL_021", 1, 60)
	var c3b := _char("CH_027", 0, 1, 1, 100, 0, "SKL_005", 1, 60)
	var foe3 := _dummy("E", 1, 3, 0, 1000)
	_add(sim3, [c3, a3, b3, c3b, foe3])
	sim3.start_battle()
	sim3.deal_damage(c3, foe3, 20)
	_check(a3.hp == 100 and b3.hp == 500 and c3.hp == 50 and c3b.hp == 100 and foe3.hp == 980,
		"heal 4-tier: full-hp team not healed")
	# 每次扣血单独四舍五入，最少 1：3 dmg -> round(0.45)=0->1; 10 dmg -> round(1.5)=2
	b3.hp = 480
	sim3.deal_damage(c3, foe3, 3)
	var hp_after3 := b3.hp
	sim3.deal_damage(c3, foe3, 10)
	_check(hp_after3 == 481 and b3.hp == 483,
		"heal 4-tier: per-hit rounding with min 1 (3 dmg -> +1=481; 10 dmg -> +2=483)")
	# 重入保护：治疗引出的后续伤害不再触发治疗
	var sim4 := _sim(4, ["arcane"])
	var c4 := _char("CH_047", 0, 0, 0, 50, 20, "SKL_037", 1, 60)
	c4.max_hp = 50
	var a4 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var b4 := _char("CH_026", 0, 1, 0, 280, 0, "SKL_021", 1, 60)
	b4.max_hp = 500
	b4.hp = 280
	var c4b := _char("CH_027", 0, 1, 1, 100, 0, "SKL_005", 1, 60)
	var foe4 := _dummy("E", 1, 3, 0, 1000)
	_add(sim4, [c4, a4, b4, c4b, foe4])
	sim4.start_battle()
	var probe := ProbeRule.new()
	probe.crit_mult = 1.0
	probe.heal_damage = true
	probe.heal_caster = c4
	probe.heal_enemy = foe4
	sim4.rules.append(probe)
	sim4.deal_damage(c4, foe4, 20)
	# 第一次 heal +3 (b 283)；on_heal 触发额外 deal_damage 10 但重入保护不二次治疗
	_check(b4.hp == 283 and probe.heal_calls == 1 and foe4.hp == 1000 - 30,
		"heal 4-tier: reentry guard (heal-triggered 10 dmg does not heal again; b 283, heals 1)")
	# 2 档不回血
	var sim5 := _sim(5, ["arcane"])
	var c5 := _char("CH_047", 0, 0, 0, 50, 20, "SKL_037", 1, 60)
	c5.max_hp = 50
	c5.hp = 50
	var a5 := _char("CH_020", 0, 0, 1, 60, 0, "SKL_038", 1, 60)
	a5.max_hp = 100
	a5.hp = 60
	var foe5 := _dummy("E", 1, 3, 0, 1000)
	_add(sim5, [c5, a5, foe5])
	sim5.start_battle()
	sim5.deal_damage(c5, foe5, 20)
	_check(a5.hp == 60, "heal: 2-mage tier only does not heal")
	# 普攻、持续伤害都算；斩杀归零不算
	var sim6 := _sim(6, ["arcane"])
	var c6 := _char("CH_047", 0, 0, 0, 50, 20, "SKL_037", 1, 60)
	c6.max_hp = 50
	var a6 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var b6 := _char("CH_026", 0, 1, 0, 280, 0, "SKL_021", 1, 60)
	b6.max_hp = 500
	b6.hp = 280
	var c6b := _char("CH_027", 0, 1, 1, 100, 0, "SKL_005", 1, 60)
	var foe6 := _dummy("E", 1, 3, 0, 1000)
	var foe6b := _dummy("EB", 1, 4, 0, 500)
	_add(sim6, [c6, a6, b6, c6b, foe6, foe6b])
	sim6.start_battle()
	sim6._attack(c6, foe6)
	# 普攻 20（无暴击无甲免疫; amp1）-> +3
	var hp_after_atk := b6.hp
	sim6.deal_curse_damage(c6, foe6, 20)
	var hp_after_dot := b6.hp
	sim6.execute_unit(c6, foe6b)
	_check(hp_after_atk == 283 and hp_after_dot == 286 and b6.hp == 286,
		"heal 4-tier: basic attack (+3 -> 283) and DoT (+3 -> 286) count; execute (500) does not")


# ---------------------------------------------------------------------------
func _test_undead_chain() -> void:
	# 唤骨法师连放拉起 2 人
	var sim := _sim(1, ["undead", "arcane"])
	var necro := _char("CH_027", 0, 0, 0, 100, 10, "SKL_005", 1, 60)
	necro.max_hp = 125
	var mage_ally := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var dead1 := _dummy("CH_001", 0, 2, 0, 200, 0)
	dead1.max_hp = 200
	dead1.hp = 0
	dead1.state = BattleUnit.State.DEAD
	var dead2 := _dummy("CH_004", 0, 2, 1, 200, 0)
	dead2.max_hp = 200
	dead2.hp = 0
	dead2.state = BattleUnit.State.DEAD
	var foe := _dummy("E", 1, 7, 3, 100000)
	_add(sim, [necro, mage_ally, dead1, dead2, foe])
	sim.start_battle()
	sim._resolve_cast(necro)
	# 正常施法复活 dead1：start_max 200*30%=60；亡灵 tier1 -> 上限减半 100 还是满? hp 60 (desired 60, max 100 -> 60)
	# wait: desired=round(200*0.30)=60; on_revive tier1 (<3): target_max=start_hp/2 = 100; hp stays 60 (not full)
	# 连放复活 dead2 同理 hp 60；反噬 round(125*0.08)=10 -> hp 90
	_check(dead1.is_alive() and dead2.is_alive() and dead1.hp == 60 and dead2.hp == 60
		and dead1.max_hp == 100 and dead2.max_hp == 100
		and necro.hp == 90 and (_rule(sim, "arcane") as ArcaneRules).cast_count(0) == 2,
		"bone call chain: revives 2 dead allies (60/100 each), backlash 10 -> necro hp 90, casts 2")
	# 亡灵复生（上限减半、满血）后能连放
	var sim2 := _sim(2, ["undead", "arcane"])
	var revived := _char("CH_027", 0, 0, 0, 200, 10, "SKL_038", 1, 60)
	revived.max_hp = 200
	revived.hp = 200
	var und_ally := _char("CH_010", 0, 0, 1, 100, 0, "SKL_001", 1, 0)
	var mage_ally2 := _char("CH_003", 0, 1, 0, 100, 0, "SKL_011", 1, 60)
	var foe2 := _dummy("E", 1, 7, 3, 100000)
	_add(sim2, [revived, und_ally, mage_ally2, foe2])
	sim2.start_battle()
	sim2.deal_damage(foe2, revived, 99999)
	var died := not revived.is_alive()
	for _i: int in 30:
		sim2.step()
	# 30 tick 后复生：50% = 100，上限减半 100，满血 100/100
	_check(died and revived.is_alive() and revived.max_hp == 100 and revived.hp == 100,
		"undead revive: max_hp halved to 100 and hp full 100/100 after revive")
	revived.mana = 60
	sim2._resolve_cast(revived)
	# 4 发 ×8=32；hp 100 满 > 一半 -> 连放 4×5=20；反噬 round(100*.08)=8 -> hp 92
	_check(foe2.hp == 100000 - 32 - 20 and revived.hp == 92
		and (_rule(sim2, "arcane") as ArcaneRules).cast_count(0) == 2,
		"undead revive: full-hp revived mage can chain (32+20 dmg, backlash 8 -> hp 92)")
	# 施法途中倒下又立刻复生不连放（守墓人提灯 REL_002 + 裹尸布 EQP_015 -> 复生 80%=160/200 仍过半数）
	var sim3 := _sim(3, ["relic", "arcane"], ["REL_002"])
	var caster3 := _char("CH_020", 0, 0, 0, 200, 10, "SKL_037", 1, 60, ["EQP_015"])
	caster3.max_hp = 200
	var ally3 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var foe3 := _dummy("E", 1, 2, 0, 1000)
	_add(sim3, [caster3, ally3, foe3])
	sim3.start_battle()
	var killer := KillOnSkillHitRule.new()
	killer.victim = caster3
	sim3.rules.append(killer)
	sim3._resolve_cast(caster3)
	# 导能 10 伤后自定义规则当场打死 caster -> 提灯 0 tick 复生 80%*200=160（> 一半 100）
	# 倒下过 -> 不连放、无反噬：hp 160, cast_count 1, enemy 990
	_check(caster3.is_alive() and caster3.hp == 160
		and foe3.hp == 990 and (_rule(sim3, "arcane") as ArcaneRules).cast_count(0) == 1,
		"downed mid-cast then revived (hp 160 > half): no chain (casts 1, hp 160, enemy 990)")
	# 梦魇带法师转最多跳 6 次，献血 1 次
	var sim4 := _sim(4, ["blood", "hunt", "arcane"])
	var mane := _char("CH_045", 0, 0, 0, 160, 25, "SKL_036", 1, 60, ["EQP_059"])
	mane.max_hp = 160
	var mage_ally4 := _char("CH_003", 0, 1, 0, 100, 0, "SKL_011", 1, 60)
	var demon_ally4 := _char("CH_041", 0, 1, 1, 100, 0, "SKL_020", 1, 0)
	_add(sim4, [mane, mage_ally4, demon_ally4])
	var foes4: Array = []
	var foe_cells: Array = [Vector2i(7, 0), Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3),
		Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2)]
	for i: int in 7:
		var e := _dummy("E%d" % i, 1, foe_cells[i].x, foe_cells[i].y, 1, 0)
		foes4.append(e)
		_add(sim4, [e])
	sim4.start_battle()
	var arc4: ArcaneRules = _rule(sim4, "arcane")
	sim4._resolve_cast(mane)
	var dead_cnt := 0
	for e2: BattleUnit in foes4:
		if not e2.is_alive():
			dead_cnt += 1
	# 献血 round(160*0.1)=16 -> hp 144；3+3 跳杀 6 人；反噬 round(160*.08)=13 -> hp 131
	_check(dead_cnt == 6 and mane.hp == 131 and (_rule(sim4, "blood") as BloodRules).paid_total(mane) == 16
		and arc4.cast_count(0) == 2,
		"nightmare + 法师转: max 6 leaps (normal 3 + chain 3), blood paid once 16, backlash 13 -> hp 131")


# ---------------------------------------------------------------------------
func _test_gear() -> void:
	# 聚能法杖：继承法杖 +15%（stat_skill_amp_pct），每次施法再 +15%
	var sim := _sim(1, ["equip", "arcane"])
	var caster := _char("CH_003", 0, 0, 0, 100, 10, "SKL_037", 1, 60, ["EQP_056"])
	caster.hp = 10
	var foe := _dummy("E", 1, 3, 0, 100000)
	_add(sim, [caster, foe])
	sim.start_battle()
	var equip_r: EquipRules = _rule(sim, "equip")
	var arc: ArcaneRules = _rule(sim, "arcane")
	var st56 := equip_r.equipment_stats("EQP_056")
	_check(_near(float(st56.get("skill_amp_pct", 0.0)), 15.0) and _near(caster.skill_amp, 1.15),
		"EQP_056 聚能法杖 static: inherits 法杖 stat_skill_amp_pct 15% (skill_amp 1.15)")
	sim._resolve_cast(caster)  # mult 1.15 -> round(11.5)=12; 之后 bonus 0.15
	_check(foe.hp == 100000 - 12 and _near(arc.gear_bonus(caster), 0.15),
		"staff cast 1: 10*1.15 -> 12 dmg, gear bonus +0.15")
	sim._resolve_cast(caster)  # mult 1.30 -> 13; 之后 bonus 0.30 -> mult 1.45
	_check(foe.hp == 100000 - 12 - 13 and _near(sim.skill_damage_multiplier(caster), 1.45),
		"staff cast 2: mult 1.30 -> 13 dmg (bonus stacks via skill_damage_bonus -> 1.45)")
	sim._resolve_cast(caster)  # mult 1.45 -> round(14.5)=15; 之后 bonus 0.45
	_check(foe.hp == 100000 - 12 - 13 - 15 and _near(arc.gear_bonus(caster), 0.45),
		"staff cast 3: mult 1.45 -> 15 dmg, gear bonus 0.45")
	# 同名多件：2 件法杖 = 静态 30%，每次施法 +30%
	var sim2 := _sim(2, ["equip", "arcane"])
	var c2 := _char("CH_003", 0, 0, 0, 100, 10, "SKL_037", 1, 60, ["EQP_056", "EQP_056"])
	c2.hp = 10
	var foe2 := _dummy("E", 1, 3, 0, 100000)
	_add(sim2, [c2, foe2])
	sim2.start_battle()
	sim2._resolve_cast(c2)  # mult 1.30 -> 13
	_check(foe2.hp == 100000 - 13 and _near(sim2.skill_damage_multiplier(c2), 1.60),
		"staff x2: static 30% (cast 13), after cast +0.30 -> mult 1.60")
	# 聚能法杖 + 无尽回响各加各的：静态 30%（各继承 15%），每次施法 +30%
	var sim3 := _sim(3, ["equip", "arcane"])
	var c3 := _char("CH_003", 0, 0, 0, 100, 10, "SKL_037", 1, 60, ["EQP_056", "EQP_058"])
	c3.hp = 10
	var foe3 := _dummy("E", 1, 3, 0, 100000)
	_add(sim3, [c3, foe3])
	sim3.start_battle()
	var st58 := ( _rule(sim3, "equip") as EquipRules).equipment_stats("EQP_058")
	_check(_near(float(st58.get("skill_amp_pct", 0.0)), 15.0)
		and _near(float(st58.get("max_hp", 0.0)), 40.0) and _near(float(st58.get("defense", 0.0)), 3.0)
		and _near(c3.skill_amp, 1.30),
		"EQP_058 无尽回响 inherits 法杖 15% amp + 小圆盾 40hp/3def; with staff static amp 1.30")
	sim3._resolve_cast(c3)
	_check(_near((_rule(sim3, "arcane") as ArcaneRules).gear_bonus(c3), 0.30)
		and foe3.hp == 100000 - 13 and c3.mana == 20,
		"staff+echo: each adds +0.15 per cast (0.30), normal cast 13 dmg, echo refunds 20 mana")
	# 秘银法袍：开战按最终最大生命 30%，每次施法 +12%；连放/装备静态加成一起算
	var sim4 := _sim(4, ["equip", "oath", "arcane"])
	var pal := _char("CH_006", 0, 0, 0, 200, 10, "SKL_037", 1, 60, ["EQP_057"])
	var guard_ally := _char("CH_001", 0, 0, 1, 100, 0, "SKL_009", 1, 0)
	( _rule(sim4, "oath") as OathRules).force_guard_tier = 1
	var foe4 := _dummy("E", 1, 3, 0, 1000)
	_add(sim4, [pal, guard_ally, foe4])
	sim4.start_battle()
	# pal: 200 + 40(小圆盾) = 240; 2守卫 +round(240*25%)=60 -> max 300; robe shield round(300*30%)=90
	_check(pal.max_hp == 300 and pal.shield == 90,
		"robe open shield: after_battle_start on final max hp 300 -> 30% = 90")
	pal.hp = 150  # 一半不连放
	sim4._resolve_cast(pal)
	_check(pal.shield == 90 + 36 and pal.hp == 150,
		"robe per cast: +round(300*12%)=36 -> shield 126 (no chain at half hp)")
	# 2 件法袍：开战 30%×2，施法 12%×2
	var sim5 := _sim(5, ["equip", "oath", "arcane"])
	var pal2 := _char("CH_006", 0, 0, 0, 200, 10, "SKL_037", 1, 60, ["EQP_057", "EQP_057"])
	var guard_ally2 := _char("CH_001", 0, 0, 1, 100, 0, "SKL_009", 1, 0)
	( _rule(sim5, "oath") as OathRules).force_guard_tier = 1
	_add(sim5, [pal2, guard_ally2, _dummy("E", 1, 3, 0, 1000)])
	sim5.start_battle()
	# 200+80=280; +round(280*25%)=70 -> 350; open round(350*30%*2)=210
	_check(pal2.max_hp == 350 and pal2.shield == 210,
		"robe x2 open: max 350, shield round(350*30%*2)=210")
	pal2.hp = 175
	sim5._resolve_cast(pal2)
	_check(pal2.shield == 210 + 84,
		"robe x2 per cast: +round(350*12%*2)=84 -> 294")
	# 无尽回响：连放 4 次；不需要法师羁绊也返 20 法力并叠伤害
	var sim6 := _sim(6, ["equip", "arcane"])
	var elf := _char("CH_020", 0, 0, 0, 500, 20, "SKL_037", 1, 60, ["EQP_058"])
	elf.max_hp = 500
	var mage6 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var foe6 := _dummy("E", 1, 3, 0, 100000)
	_add(sim6, [elf, mage6, foe6])
	sim6.start_battle()
	# EquipRules +40hp -> 540/540；2 法师 tier1；echo -> n=4；反噬 round(540*.08)=round(43.2)=43 ×4 = 172 -> hp 368
	sim6._resolve_cast(elf)
	# atk 20, static amp 1.15; 伤害 23 +16+17+19+21 = 96
	_check(elf.max_hp == 540 and elf.hp == 368 and elf.mana == 20
		and foe6.hp == 100000 - 96
		and (_rule(sim6, "arcane") as ArcaneRules).cast_count(0) == 5
		and _near((_rule(sim6, "arcane") as ArcaneRules).gear_bonus(elf), 0.75),
		"echo: 4 chains (23+16+17+19+21=96 dmg), refund 20, bonus 0.75, backlash 43x4 -> hp 368")
	# 无尽回响没有 2 法师时不连放（但返 20 法力、叠 +15% 仍生效）
	var sim7 := _sim(7, ["equip", "arcane"])
	var solo := _char("CH_020", 0, 0, 0, 500, 20, "SKL_037", 1, 60, ["EQP_058"])
	solo.max_hp = 500
	var foe7 := _dummy("E", 1, 3, 0, 100000)
	_add(sim7, [solo, foe7])
	sim7.start_battle()
	sim7._resolve_cast(solo)
	_check(solo.hp == 540 and solo.mana == 20 and foe7.hp == 100000 - 23
		and (_rule(sim7, "arcane") as ArcaneRules).cast_count(0) == 1
		and _near((_rule(sim7, "arcane") as ArcaneRules).gear_bonus(solo), 0.15),
		"echo without 2-mage tier: no chain (hp 540), still refund 20 + +0.15 bonus (23 dmg)")
	# 王冠 + 无尽回响 = 5 次连放
	var sim8 := _sim(8, ["equip", "arcane"])
	var c8 := _char("CH_020", 0, 0, 0, 1000, 10, "SKL_037", 1, 60, ["EQP_058"])
	c8.max_hp = 1000
	var mage8 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var crown8 := _char("CH_001", 0, 1, 0, 100, 0, "SKL_009", 1, 0, ["EQP_060"])
	_add(sim8, [c8, mage8, crown8, _dummy("E", 1, 3, 0, 100000)])
	sim8.start_battle()
	sim8._resolve_cast(c8)
	# +40hp -> max 1040; 反噬 round(83.2)=83 ×5=415 -> hp 625；cast 6
	_check(c8.max_hp == 1040 and c8.hp == 625
		and (_rule(sim8, "arcane") as ArcaneRules).cast_count(0) == 6,
		"crown + echo = 5 chains (casts 6, backlash 83x5 -> hp 625)")
	# 王冠无法师羁绊 = 1 次（任何友军，非法师也可）
	var sim9 := _sim(9, ["equip", "arcane"])
	var nonmage := _char("CH_001", 0, 0, 0, 100, 10, "SKL_037", 1, 60)
	var crown9 := _char("CH_006", 0, 1, 1, 100, 0, "SKL_009", 1, 0, ["EQP_060"])
	var foe9 := _dummy("E", 1, 3, 0, 1000)
	_add(sim9, [nonmage, crown9, foe9])
	sim9.start_battle()
	# tier0; crown -> n=0+1=1；normal 10 + chain 6；反噬 8 -> hp 92
	sim9._resolve_cast(nonmage)
	_check(foe9.hp == 1000 - 10 - 6 and nonmage.hp == 92
		and (_rule(sim9, "arcane") as ArcaneRules).cast_count(0) == 2,
		"crown without mage synergy: 1 chain for any ally (casts 2, 10+6 dmg, hp 92)")
	# 王冠多件不叠加
	var sim10 := _sim(10, ["equip", "arcane"])
	var c10 := _char("CH_020", 0, 0, 0, 500, 10, "SKL_037", 1, 60)
	c10.max_hp = 500
	var m10 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var cr10a := _char("CH_001", 0, 1, 0, 100, 0, "SKL_009", 1, 0, ["EQP_060"])
	var cr10b := _char("CH_006", 0, 1, 1, 100, 0, "SKL_012", 1, 0, ["EQP_060"])
	_add(sim10, [c10, m10, cr10a, cr10b, _dummy("E", 1, 3, 0, 100000)])
	sim10.start_battle()
	sim10._resolve_cast(c10)
	# tier1 + crown +1 = 2 chains (not 3): cast 3; backlash 40 ×2 -> hp 420
	_check(c10.hp == 420 and (_rule(sim10, "arcane") as ArcaneRules).cast_count(0) == 3,
		"two crowns do not stack extra chain (tier1+1=2 chains, casts 3, hp 420)")
	# 非法师单独带无尽回响、没有王冠，即使本方有 2 法师也不能连放
	var sim11 := _sim(11, ["equip", "arcane"])
	var nm11 := _char("CH_001", 0, 0, 0, 100, 10, "SKL_037", 1, 60, ["EQP_058"])
	var mm11 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var mm11b := _char("CH_020", 0, 1, 1, 100, 0, "SKL_038", 1, 60)
	var foe11 := _dummy("E", 1, 3, 0, 100000)
	_add(sim11, [nm11, mm11, mm11b, foe11])
	sim11.start_battle()
	sim11._resolve_cast(nm11)
	# non-mage no crown -> n=0; 导能 10×1.15 -> 12 dmg; +40hp -> max 140 hp 140; refund 20; bonus 0.15
	_check(nm11.hp == 140 and nm11.mana == 20 and foe11.hp == 100000 - 12
		and (_rule(sim11, "arcane") as ArcaneRules).cast_count(0) == 1
		and _near((_rule(sim11, "arcane") as ArcaneRules).gear_bonus(nm11), 0.15),
		"non-mage with echo, no crown: cannot chain even with 2 mages (casts 1, hp 140, mana 20)")
	# 跳过名单：巨熊化 SKL_016 / 战鼓 SKL_027 不连放也不反噬
	for skip_skill: String in ["SKL_016", "SKL_027"]:
		var sim_sk := _sim(12, ["arcane"])
		var c_sk := _char("CH_020", 0, 0, 0, 100, 10, skip_skill, 1, 60)
		var m_sk := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
		var foe_sk := _dummy("E", 1, 3, 0, 1000)
		_add(sim_sk, [c_sk, m_sk, foe_sk])
		sim_sk.start_battle()
		sim_sk._resolve_cast(c_sk)
		_check(c_sk.hp == 100 and foe_sk.hp == 1000 - 20
			and (_rule(sim_sk, "arcane") as ArcaneRules).cast_count(0) == 1,
			"skip list %s: no chain, no backlash (default 20 dmg, hp 100, casts 1)" % skip_skill)
	# 法师转：获得法师羁绊；可装备规则；转职不重复；同名只 +1
	var st := RunState.new()
	var k_tr := _dummy("CH_001", 0, 0, 0, 100, 10)
	var natural_mage := _dummy("CH_003", 0, 0, 0, 100, 10)
	_check(st.can_equip(k_tr, "EQP_059", [k_tr]) == ""
		and st.can_equip(natural_mage, "EQP_059", [natural_mage]) != "",
		"mage trans EQP_059: non-mage can equip, natural mage blocked")
	var k_tr2 := _dummy("CH_001", 0, 1, 0, 100, 10)
	k_tr2.equips.append("EQP_059")
	_check(st.can_equip(k_tr2, "EQP_059", [k_tr2]) != "",
		"mage trans EQP_059: same transform cannot repeat on one unit")
	var counts := SynergyCalculator.count_traits([k_tr2, _dummy("CH_001", 0, 2, 0, 100, 10)], RuleData.table("characters"))
	_check(int((counts["class"] as Dictionary).get("法师", {}).get("count", 0)) == 1,
		"mage trans: duplicate same character counts once for 法师")
	# 星辰沙漏：所有法师（含法师转）+30，不超过上限，不要求羁绊；无变身/满蓝逻辑
	var sim12 := _sim(13, ["equip", "arcane"], ["REL_011"])
	var m12a := _char("CH_003", 0, 0, 0, 100, 0, "SKL_011", 1, 60)
	var m12b := _char("CH_020", 0, 1, 0, 100, 0, "SKL_038", 1, 100)
	m12b.mana = 85
	var m12c := _char("CH_001", 0, 2, 0, 100, 0, "SKL_037", 1, 60, ["EQP_059"])
	m12c.mana = 10
	var m12d := _char("CH_026", 0, 3, 0, 100, 0, "SKL_021", 1, 60)
	m12d.no_mana_gain = true
	var non_m12 := _char("CH_006", 0, 0, 1, 100, 0, "SKL_012", 1, 0)
	_add(sim12, [m12a, m12b, m12c, m12d, non_m12])
	sim12.start_battle()
	_check(m12a.mana == 30 and m12b.mana == 100 and m12c.mana == 40 and m12d.mana == 0
		and non_m12.mana == 0,
		"hourglass REL_011: all mages +30 incl mage trans (clamped), skips no_mana_gain/non-mage")
	var sim13 := _sim(14, ["arcane"], ["REL_011"])
	var solo_m := _char("CH_003", 0, 0, 0, 100, 0, "SKL_011", 1, 60)
	_add(sim13, [solo_m])
	sim13.start_battle()
	_check(solo_m.mana == 30, "hourglass: works without 2-mage synergy (single mage 0 -> 30)")
	# 高危附加费
	var sim14 := _sim(15, ["blood", "arcane"])
	var arc14: ArcaneRules = _rule(sim14, "arcane")
	var u14 := _dummy("CH_003", 0, 0, 0, 500, 0)
	u14.max_mana = 60
	_add(sim14, [u14])
	sim14.start_battle()
	sim14.apply_backlash(u14, 12)
	_check(arc14.surcharge_gold(0) == 0 and arc14.surcharge_loss(0) == 0,
		"surcharge default off: backlash gives 0 gold / 0 loss")
	arc14.surcharge_enabled = true
	u14.shield = 5
	sim14.apply_backlash(u14, 12)  # absorb 5, hp_loss 7 -> loss 7
	u14.shield = 20
	sim14.apply_backlash(u14, 8)   # absorb 8, hp_loss 0 -> not counted
	var loss1 := arc14.surcharge_loss(0)
	var gold1 := arc14.surcharge_gold(0)
	(_rule(sim14, "blood") as BloodRules).pay_blood(sim14, u14, 10)  # +10 -> loss 17
	_check(loss1 == 7 and gold1 == 1 and arc14.surcharge_loss(0) == 17 and arc14.surcharge_gold(0) == 4,
		"surcharge: shield-absorbed not counted; 7 + 10 = 17 loss -> floor(17/4)=4 gold")
	sim14.apply_backlash(u14, 400)  # absorbs 12 then hp_loss to leave 1; pushes total over 120
	_check(arc14.surcharge_gold(0) == 30, "surcharge: capped at 30 gold per battle")


# ---------------------------------------------------------------------------
## B4 表：连放时各规则的折扣（逐行手算）
func _test_b4_table() -> void:
	# 引爆 SKL_022：直接 deal_damage，连放 ×0.6
	var sim := _sim(1, ["curse", "arcane"])
	var caster := _char("CH_003", 0, 0, 0, 100, 10, "SKL_022", 1, 80)
	var ally := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe := _dummy("E", 1, 3, 0, 1000)
	_add(sim, [caster, ally, foe])
	sim.start_battle()
	var curse_r: CurseRules = _rule(sim, "curse")
	curse_r._add_curse(sim, foe, 5, caster)
	sim._resolve_cast(caster)
	# normal: 5 层 ×4=20；连放：诅咒减半为 2 层 -> 2×4=8，×0.6 -> round(4.8)=5；层数再减半 1；反噬 8 -> hp 92
	_check(foe.hp == 1000 - 20 - 5 and curse_r.get_curse(foe) == 1 and caster.hp == 92
		and (_rule(sim, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 引爆: normal 20, chain 8*0.6=5 (curse 5->2->1), backlash 8 -> hp 92")
	# 全军冲锋 SKL_029：直接 deal_damage，按施法者 cast_scale 乘
	var sim2 := _sim(2, ["orc", "arcane"])
	var chief := _char("CH_003", 0, 1, 0, 100, 10, "SKL_029", 1, 120)
	var ally2 := _char("CH_020", 0, 0, 3, 100, 0, "SKL_038", 1, 60)
	var foe2 := _dummy("E", 1, 2, 0, 1000)
	_add(sim2, [chief, ally2, foe2])
	sim2.start_battle()
	sim2._resolve_cast(chief)
	# normal: 普攻 10；连放: 普攻 10 ×0.6=6；反噬 8 -> hp 92
	_check(foe2.hp == 1000 - 10 - 6 and chief.hp == 92
		and (_rule(sim2, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 全军冲锋: normal 10, chain 10*0.6=6, backlash 8 -> hp 92")
	# 圣愈 SKL_010：治疗 ×0.6（溢出变盾也用折后数值）
	var sim3 := _sim(3, ["human", "arcane"])
	var priest := _char("CH_003", 0, 0, 0, 100, 0, "SKL_010", 1, 100)
	var patient := _char("CH_020", 0, 0, 1, 40, 0, "SKL_038", 1, 60)
	patient.max_hp = 100
	patient.hp = 40
	_add(sim3, [priest, patient, _dummy("E", 1, 7, 3, 1000)])
	sim3.start_battle()
	sim3._resolve_cast(priest)
	# normal +50 -> 90；连放 +round(50*0.6)=30 -> 100 溢出 20 变盾；反噬 8 -> hp 92
	_check(patient.hp == 100 and patient.shield == 20 and priest.hp == 92
		and (_rule(sim3, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 圣愈: normal +50 (40->90), chain +30 (10 hp + 20 shield), backlash 8 -> hp 92")
	# 圣域 SKL_013：全队回复最大生命比例 ×0.6
	var sim4 := _sim(4, ["human", "arcane"])
	var bishop := _char("CH_003", 0, 0, 0, 100, 0, "SKL_013", 1, 100)
	var flock := _char("CH_020", 0, 0, 1, 50, 0, "SKL_038", 1, 60)
	flock.max_hp = 100
	flock.hp = 50
	_add(sim4, [bishop, flock, _dummy("E", 1, 7, 3, 1000)])
	sim4.start_battle()
	sim4._resolve_cast(bishop)
	# 1 人族 (CH_003)：pct=0.10+0.01=0.11 -> normal round(100*0.11)=11 (flock 61)
	# chain pct 0.066 -> round(6.6)=7 (flock 68)；反噬 8 -> bishop hp 92
	_check(flock.hp == 68 and bishop.hp == 92
		and (_rule(sim4, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 圣域: normal +11 (50->61), chain +7 (->68), backlash 8 -> hp 92")
	# 审判 SKL_012：伤害走 deal_skill_damage ×0.6，加的最大生命 ×0.6
	var sim5 := _sim(5, ["human", "arcane"])
	var pal := _char("CH_003", 0, 0, 0, 100, 10, "SKL_012", 1, 100)
	var ally5 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe5 := _dummy("E", 1, 1, 0, 1000)
	_add(sim5, [pal, ally5, foe5])
	sim5.start_battle()
	sim5._resolve_cast(pal)
	# normal: 伤害 round(10*1.5)=15；max_hp +10 (100->110, hp 110)
	# chain: 伤害 round(15*0.6)=9；max_hp +round(10*0.6)=6 (110->116, hp 116)
	# 反噬 round(116*0.08)=round(9.28)=9 -> hp 107
	_check(foe5.hp == 1000 - 15 - 9 and pal.max_hp == 116 and pal.hp == 107
		and pal.stacked_hp == 16
		and (_rule(sim5, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 审判: dmg 15+9, max_hp +10 then +6 (116), backlash 9 -> hp 107")
	# 蚀咒 SKL_018：层数 ×0.6 向上取整，最少 1
	var sim6 := _sim(6, ["curse", "arcane"])
	var etcher := _char("CH_003", 0, 0, 0, 100, 0, "SKL_018", 1, 60)
	var ally6 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe6 := _dummy("E", 1, 3, 0, 10000)
	_add(sim6, [etcher, ally6, foe6])
	sim6.start_battle()
	var curse6: CurseRules = _rule(sim6, "curse")
	sim6._resolve_cast(etcher)
	# star1 base 3：normal +3；chain ceil(3*0.6 - 0.001)=ceil(1.799)=2 -> 5 层；反噬 8 -> hp 92
	_check(curse6.get_curse(foe6) == 5 and etcher.hp == 92
		and (_rule(sim6, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 蚀咒: normal 3 + chain ceil(1.8)=2 layers (total 5), backlash 8 -> hp 92")
	var sim6b := _sim(7, ["curse", "arcane"])
	var etcher2 := _char("CH_003", 0, 0, 0, 100, 0, "SKL_018", 1, 60)
	var ally6b := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe6b := _dummy("E", 1, 3, 0, 10000)
	_add(sim6b, [etcher2, ally6b, foe6b])
	var curse6b: CurseRules = _rule(sim6b, "curse")
	curse6b.etch_by_star = [1, 2, 3]
	sim6b.start_battle()
	sim6b._resolve_cast(etcher2)
	# base 1：normal 1 + chain ceil(0.6)=1（最少 1）-> 2 层
	_check(curse6b.get_curse(foe6b) == 2,
		"B4 蚀咒 min: base 1 -> normal 1 + chain ceil(0.6)=1 (min 1) = 2 layers")
	# 瘟咒 SKL_019：复制/附加层数 ×0.6 向上取整，最少 1
	var sim7 := _sim(8, ["curse", "arcane"])
	var plagu := _char("CH_003", 0, 0, 0, 100, 0, "SKL_019", 1, 80)
	var ally7 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe7a := _dummy("EA", 1, 2, 0, 100000)
	var foe7b := _dummy("EB", 1, 3, 1, 100000)
	_add(sim7, [plagu, ally7, foe7a, foe7b])
	sim7.start_battle()
	var curse7: CurseRules = _rule(sim7, "curse")
	sim7._resolve_cast(plagu)
	# 目标 0 层：normal 附 3 层；chain 复制 floor(3/2)=1，缩放 ceil(0.6)=1 -> 相邻 foe7b 1 层
	_check(curse7.get_curse(foe7a) == 3 and curse7.get_curse(foe7b) == 1 and plagu.hp == 92,
		"B4 瘟咒 (fresh): normal +3, chain copy floor(3/2)=1 -> ceil(0.6)=1 to adjacent (3 / 1)")
	var sim7b := _sim(9, ["curse", "arcane"])
	var plagu2 := _char("CH_003", 0, 0, 0, 100, 0, "SKL_019", 1, 80)
	var ally7b := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe7c := _dummy("EA", 1, 2, 0, 100000)
	var foe7d := _dummy("EB", 1, 3, 1, 100000)
	foe7c.max_hp = 100000
	_add(sim7b, [plagu2, ally7b, foe7c, foe7d])
	sim7b.start_battle()
	var curse7b: CurseRules = _rule(sim7b, "curse")
	curse7b._add_curse(sim7b, foe7c, 10, plagu2)
	sim7b._resolve_cast(plagu2)
	# 目标 10 层：normal 复制 floor(10/2)=5 -> foe7d 5；chain 复制 5 缩放 ceil(3 - .001)=3 -> foe7d 8 层
	_check(curse7b.get_curse(foe7c) == 10 and curse7b.get_curse(foe7d) == 8 and plagu2.hp == 92,
		"B4 瘟咒 (10 stacks): normal copy 5 (x1.0) + chain ceil(5*0.6)=3 -> adjacent 8 layers")
	# 投掷手召杂兵 SKL_028：不打折（两次施法各召 1 名，共 2 名排队）
	var sim8 := _sim(10, ["orc", "arcane"])
	var thrower := _char("CH_003", 0, 0, 0, 100, 20, "SKL_028", 1, 80)
	var ally8 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var foe8 := _dummy("E", 1, 7, 3, 1000)
	_add(sim8, [thrower, ally8, foe8])
	sim8.start_battle()
	sim8._resolve_cast(thrower)
	var pending: Array = sim8.pending_spawn_units(0)
	_check(pending.size() == 2 and thrower.hp == 92
		and (_rule(sim8, "arcane") as ArcaneRules).cast_count(0) == 2,
		"B4 投掷手召杂兵: normal + chain each queue 1 goblin (2 pending, not discounted), backlash 8 -> hp 92")
	# 战吼 SKL_017：嘲讽不打折；永久生命不打折，照样占每场 5 次上限
	var sim9 := _sim(11, ["oath", "arcane"])
	var shaman := _char("CH_003", 0, 0, 0, 10000, 0, "SKL_017", 1, 80)
	shaman.hp = 10000
	shaman.max_hp = 10000
	var ally9 := _char("CH_020", 0, 0, 1, 100, 0, "SKL_038", 1, 60)
	var near_foe := _dummy("NEAR", 1, 2, 1, 1000)
	var far_foe := _dummy("FAR", 1, 7, 3, 1000)
	_add(sim9, [shaman, ally9, near_foe, far_foe])
	sim9.start_battle()
	var oath_r: OathRules = _rule(sim9, "oath")
	sim9._resolve_cast(shaman)
	# 1 次正常 + 1 次连放：uses 2, 永久生命 +2+2=4；nearest taunt target = shaman；far 不受嘲讽
	_check(oath_r.warcry_uses(shaman) == 2 and oath_r.warcry_gain_total(shaman) == 4
		and shaman.perm_hp == 4 and shaman.max_hp == 10004
		and near_foe.taunt_target == shaman and far_foe.taunt_target == null,
		"B4 战吼: chain gives full +2 perm hp & taunt (uses 2, gain 4, max 10004)")
	# 继续施放到上限 5 次：3 次施法 -> 2+2+1 = 5 次，增益 4+4+2=10
	sim9._resolve_cast(shaman)
	sim9._resolve_cast(shaman)
	_check(oath_r.warcry_uses(shaman) == 5 and oath_r.warcry_gain_total(shaman) == 10
		and shaman.perm_hp == 10 and shaman.max_hp == 10010,
		"B4 战吼: chains count toward 5-use cap (3 casts -> uses 5, gain 10, max 10010)")


# ---------------------------------------------------------------------------
func _test_orb() -> void:
	var orb := "EQP_061"
	# 零头累计 + 护盾吸收不算 + DoT + 斩杀不算
	var sim := _sim(1, ["equip"])
	var caster := _char("CH_003", 0, 0, 0, 100, 0, "", 1, 100, [orb])
	var foe := _dummy("E", 1, 3, 0, 1000)
	var foe2 := _dummy("E2", 1, 4, 0, 500)
	_add(sim, [caster, foe])
	sim.start_battle()
	caster.mana = 0  # 水晶球底材给的初始 +20 清零
	var equip_r: EquipRules = _rule(sim, "equip")
	sim.deal_damage(caster, foe, 4)
	var left1 := equip_r.orb_leftover(caster)
	sim.deal_damage(caster, foe, 2)
	_check(left1 == 4 and caster.mana == 1 and equip_r.orb_leftover(caster) == 0,
		"orb leftover: 4 dmg (left 4, mana 0) + 2 dmg -> 1 mana, leftover 0")
	sim.deal_damage(caster, foe, 5)
	sim.deal_damage(caster, foe, 1)
	_check(caster.mana == 2, "orb leftover: 5 + 1 -> 1 more mana (total 2)")
	foe.shield = 100
	sim.deal_damage(caster, foe, 20)
	_check(caster.mana == 2 and equip_r.orb_leftover(caster) == 0,
		"orb: shield absorption (20) does not count (no mana, no leftover)")
	foe.shield = 0
	sim.deal_damage(caster, foe, 3)
	sim.deal_curse_damage(caster, foe, 3)
	_check(caster.mana == 3 and equip_r.orb_leftover(caster) == 0,
		"orb: DoT attributed to carrier counts (3 + 3 curse dmg -> 1 mana)")
	sim.deal_damage(caster, foe, 5)
	sim.execute_unit(caster, foe2)
	_check(caster.mana == 3 and equip_r.orb_leftover(caster) == 5,
		"orb: execute (斩杀 to 0) does not count and keeps leftover 5")
	# 没有法力条不生效
	var nomana := _char("CH_001", 0, 1, 0, 100, 0, "SKL_009", 1, 0, [orb])
	_add(sim, [nomana])
	equip_r.on_battle_start(sim)  # 新单位补一次开战装备（重置零头）
	sim.deal_damage(nomana, foe, 100)
	_check(nomana.mana == 0 and equip_r.orb_leftover(nomana) == 0,
		"orb: unit without mana bar gets nothing")
	# 倒下清零；跨场清除
	var sim_d := _sim(2, ["equip"])
	var cd := _char("CH_003", 0, 0, 0, 100, 0, "", 1, 100, [orb])
	var cd2 := _char("CH_020", 0, 1, 0, 100, 0, "", 1, 100, [orb])
	var fd := _dummy("E", 1, 3, 0, 10000)
	_add(sim_d, [cd, cd2, fd])
	sim_d.start_battle()
	cd.mana = 0
	cd2.mana = 0
	var er_d: EquipRules = _rule(sim_d, "equip")
	sim_d.deal_damage(cd, fd, 5)
	sim_d.deal_damage(cd2, fd, 4)
	var left_before_death := er_d.orb_leftover(cd)
	sim_d.deal_damage(null, cd, 99999)
	_check(left_before_death == 5 and er_d.orb_leftover(cd) == 0 and er_d.orb_leftover(cd2) == 4,
		"orb: death clears carrier's own leftover only (5 -> 0; other unit stays 4)")
	er_d.clear_battle_effects(sim_d)
	_check(er_d.orb_leftover(cd2) == 0, "orb: clear_battle_effects clears leftover")
	# 巨熊变身中不回
	var sim_b := _sim(3, ["equip", "vitality"])
	var bear := _char("CH_029", 0, 0, 0, 100, 10, "SKL_016", 1, 60, [orb])
	var fb := _dummy("E", 1, 3, 0, 100000)
	_add(sim_b, [bear, fb])
	sim_b.start_battle()
	bear.mana = 0
	sim_b._resolve_cast(bear)
	var er_b: EquipRules = _rule(sim_b, "equip")
	var ok_bear := bear.no_mana_gain
	sim_b.deal_damage(bear, fb, 100)
	var bear_mana1 := bear.mana
	var bear_left1 := er_b.orb_leftover(bear)
	bear.no_mana_gain = false
	sim_b.deal_damage(bear, fb, 6)
	_check(ok_bear and bear_mana1 == 0 and bear_left1 == 0 and bear.mana == 1,
		"orb: 巨熊变身 no_mana_gain -> no mana, damage not accumulated (left 0); after +6 dmg -> 1 mana")
	# 群攻/施法窗口打满 30 封顶，超出的伤害不留零头；普攻不受上限
	var sim_c := _sim(4, ["equip"])
	var cc := _char("CH_003", 0, 0, 0, 100, 200, "", 1, 100, [orb])
	var fc := _dummy("E", 1, 3, 0, 100000)
	_add(sim_c, [cc, fc])
	sim_c.start_battle()
	var er_c: EquipRules = _rule(sim_c, "equip")
	cc.mana = 0
	sim_c._resolve_cast(cc)  # 默认技能伤害 2×200=400，施法窗口内封顶 30
	_check(fc.hp == 100000 - 400 and cc.mana == 30 and er_c.orb_leftover(cc) == 0,
		"orb cast window: 400 dmg capped at 30 mana, excess damage discarded (left 0)")
	# 普攻：先 +10 攻击回蓝，再按 50 实际伤害回 8、零头 2（无上限）
	cc.atk = 50
	sim_c._attack(cc, fc)
	_check(fc.hp == 100000 - 400 - 50 and cc.mana == 48 and er_c.orb_leftover(cc) == 2,
		"orb outside cast: basic attack uncapped (30 + 10 attack + 8 orb = 48 mana, left 2)")
	# 同名两件：速度相加、上限仍 30
	var sim_x := _sim(5, ["equip"])
	var cx := _char("CH_003", 0, 0, 0, 100, 200, "", 1, 100, [orb, orb])
	var fx := _dummy("E", 1, 3, 0, 100000)
	_add(sim_x, [cx, fx])
	sim_x.start_battle()
	cx.mana = 0
	sim_x._resolve_cast(cx)  # 400 dmg in window: 每 6 点 2 法力 -> 30 封顶
	var er_x: EquipRules = _rule(sim_x, "equip")
	_check(cx.mana == 30 and er_x.orb_leftover(cx) == 0,
		"orb x2: 2 mana per 6 dmg, cap still 30 (not 60), leftover 0")
	cx.mana = 0
	sim_x.deal_damage(cx, fx, 9)  # 9 -> 1 proc x2 = +2, leftover 3
	_check(cx.mana == 2 and er_x.orb_leftover(cx) == 3,
		"orb x2 outside cast: 9 dmg -> +2 mana, leftover 3 (speed doubled)")
	sim_x.deal_damage(cx, fx, 3)  # leftover 3 + 3 -> +2 more
	_check(cx.mana == 4 and er_x.orb_leftover(cx) == 0,
		"orb x2: leftover 3 + 3 -> another 2 mana (total 4)")
	# 连放与正常施法共用上限（ArcaneRules 连放）
	var sim_ch := _sim(6, ["equip", "arcane"])
	var mch := _char("CH_020", 0, 0, 0, 100, 100, "", 1, 100, [orb])
	var mch_ally := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var fch := _dummy("E", 1, 3, 0, 100000)
	_add(sim_ch, [mch, mch_ally, fch])
	sim_ch.start_battle()
	sim_ch._resolve_cast(mch)
	# normal 200 dmg -> orb 30; chain recast 200*0.6=120 -> blocked; backlash 8 -> hp 92
	_check(mch.mana == 30 and mch.hp == 92 and fch.hp == 100000 - 200 - 120
		and (_rule(sim_ch, "arcane") as ArcaneRules).cast_count(0) == 2
		and (_rule(sim_ch, "equip") as EquipRules).orb_leftover(mch) == 0,
		"orb + chain: normal 200 (30 mana) + chain 120 gives no more, backlash 8 -> hp 92")
	# 与无尽回响返还 20 同带：一轮最多 50
	var sim_e := _sim(7, ["equip", "arcane"])
	var me := _char("CH_020", 0, 0, 0, 1000, 300, "", 1, 100, ["EQP_058", orb])
	var me_ally := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	var fe := _dummy("E", 1, 3, 0, 1000000)
	_add(sim_e, [me, me_ally, fe])
	sim_e.start_battle()
	sim_e._resolve_cast(me)
	# +40hp -> max 1040; orb 30 + echo refund 20 = 50; echo n=4 chains; backlash 83×4=332 -> hp 708
	_check(me.mana == 50 and me.hp == 708 and me.max_hp == 1040
		and (_rule(sim_e, "arcane") as ArcaneRules).cast_count(0) == 5,
		"orb + echo: one cast cycle gives at most 30 + 20 = 50 mana (4 chains, hp 708)")
	# 同名两件与无尽回响：orb 30 + 20 = 50 不是 80
	var sim_e2 := _sim(8, ["equip", "arcane"])
	var me2 := _char("CH_020", 0, 0, 0, 1000, 300, "", 1, 100, ["EQP_058", orb, orb])
	var me_ally2 := _char("CH_003", 0, 0, 1, 100, 0, "SKL_011", 1, 60)
	_add(sim_e2, [me2, me_ally2, _dummy("E", 1, 3, 0, 1000000)])
	sim_e2.start_battle()
	sim_e2._resolve_cast(me2)
	_check(me2.mana == 50, "orb x2 + echo: still capped at 50 (30 orb + 20 refund)")
	# 群攻（法师火球主目标 + 溅射）在同一施法窗口打满 30 封顶，溅射不再回蓝
	var sim_aoe := _sim(10, ["equip", "human"])
	var faoe := _char("CH_003", 0, 0, 0, 100, 100, "SKL_011", 1, 60, [orb])
	var eaoe1 := _dummy("EA", 1, 2, 0, 100000)
	var eaoe2 := _dummy("EB", 1, 3, 1, 100000)
	_add(sim_aoe, [faoe, eaoe1, eaoe2])
	sim_aoe.start_battle()
	faoe.mana = 0
	sim_aoe._resolve_cast(faoe)
	# 火球主目标 round(100*2.5)=250；溅射 round(100*2.5*0.5)=125；宝珠只回 30 封顶
	_check(eaoe1.hp == 100000 - 250 and eaoe2.hp == 100000 - 125 and faoe.mana == 30
		and (_rule(sim_aoe, "equip") as EquipRules).orb_leftover(faoe) == 0,
		"orb AoE (fireball+splash): 250 + 125 dmg in one cast -> capped at 30 mana, no leftover")
	# 普通施法单次回蓝：技能伤害 300 只回 30
	var sim_s := _sim(9, ["equip"])
	var ms := _char("CH_020", 0, 0, 0, 100, 300, "", 1, 100, [orb])
	_add(sim_s, [ms, _dummy("E", 1, 3, 0, 1000000)])
	sim_s.start_battle()
	ms.mana = 0
	sim_s._resolve_cast(ms)
	_check(ms.mana == 30, "orb single cast: 600 dmg -> 30 mana cap")


# ---------------------------------------------------------------------------
func _test_mirror_9v9() -> void:
	var mage_ids := ["CH_003", "CH_020", "CH_026", "CH_027", "CH_032", "CH_047", "CH_048", "CH_049"]
	var lineup: Array = mage_ids.duplicate()
	lineup.append("CH_047")  # 9 人（同名 1 个，仍算 8 名法师 -> 6 档）
	var cells := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1),
		Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)]
	var ok_finish := true
	var ok_tier := true
	var ok_deterministic := true
	var timeouts := 0
	for seed: int in 50:
		var results: Array = []
		for run_i: int in 2:
			var sim := _sim(seed, ["equip", "human", "oath", "vitality", "curse", "blood", "undead", "relic", "orc", "hunt", "arcane"])
			var order: Array = []
			for i: int in lineup.size():
				var a := _mk(str(lineup[i]), 0, cells[i].x, cells[i].y)
				var b := _mk(str(lineup[i]), 1, 7 - cells[i].x, cells[i].y)
				sim.add_unit(a)
				sim.add_unit(b)
				order.append(a)
				order.append(b)
			var w := sim.run()
			if run_i == 0:
				var arc: ArcaneRules = _rule(sim, "arcane")
				if arc.mage_tier(0) != 3 or arc.mage_tier(1) != 3:
					ok_tier = false
				if w == -1:
					timeouts += 1
					ok_finish = false
				var h0 := 0
				var h1 := 0
				for u: BattleUnit in sim.units:
					if u.side == 0:
						h0 += u.hp
					else:
						h1 += u.hp
				results.append([w, sim.tick, h0, h1])
			else:
				var h0b := 0
				var h1b := 0
				for u2: BattleUnit in sim.units:
					if u2.side == 0:
						h0b += u2.hp
					else:
						h1b += u2.hp
				results.append([w, sim.tick, h0b, h1b])
		if results[0] != results[1]:
			ok_deterministic = false
	_check(ok_tier, "mirror 9v9: both sides 8 unique mages -> 6-tier (tier 3)")
	_check(ok_finish and timeouts == 0, "mirror 9v9: all 50 seeds finish with a winner (timeouts=%d)" % timeouts)
	_check(ok_deterministic, "mirror 9v9: same seed gives identical result")
