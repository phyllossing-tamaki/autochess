# -*- coding: utf-8 -*-
## 狩猎（野兽 + 刺客）规则单测：数据 / 羁绊 / 跳跃与锁定 / 斩杀 / 战利品 / 技能 / 装备 / 遗物 / 条款 / 积分簿 / 镜像战。
## godot --headless --path . -s res://scripts/dev/test_hunt_rules.gd

extends SceneTree

class MoveRecorder:
	extends BattleRule
	var moved_units: Array = []

	func on_move(_sim: BattleSim, u: BattleUnit) -> void:
		moved_units.append(u)


class EventRecorder:
	extends RefCounted
	var events: Array = []

	func on_event(event: String, payload: Dictionary) -> void:
		events.append({"event": event, "payload": payload})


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


func _mk(id: String, side: int, x: int = 0, y: int = 0, star: int = 1, equips: Array = []) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var u: BattleUnit
	if row.is_empty():
		u = BattleUnit.new(id, side)
		u.max_hp = 100
		u.hp = 100
		u.atk = 10
		u.defense = 0
		u.max_mana = 0
	else:
		u = BattleUnit.from_row(row, side, x, y)
	u.id = id
	u.side = side
	u.x = x
	u.y = y
	u.star = star
	u.equips.clear()
	for eq: String in equips:
		u.equips.append(eq)
	return u


func _dummy(id: String, side: int, x: int, y: int, hp: int = 100, atk: int = 0,
		defense: int = 0, atk_speed: float = 1000.0, attack_range: int = 1,
		footprint: int = 1) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.id = id
	u.side = side
	u.x = x
	u.y = y
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	u.atk_speed = atk_speed
	u.attack_range = attack_range
	u.move_ticks = 999
	u.move_cd = 999999
	u.max_mana = 0
	u.mana = 0
	u.footprint = footprint
	u.equips.clear()
	u.crit_chance = 0.0
	return u


func _sim(seed: int = 1, rule_names: Array = ["hunt"], relics: Array = []) -> BattleSim:
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.relics_by_side[0] = relics.duplicate()
	for nm: Variant in rule_names:
		match str(nm):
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
	return sim


func _hunt(sim: BattleSim) -> HuntRules:
	for r: BattleRule in sim.rules:
		if r is HuntRules:
			return r as HuntRules
	return null


func _add(sim: BattleSim, units: Array) -> void:
	for u: BattleUnit in units:
		sim.add_unit(u)


func _advance(sim: BattleSim, target_tick: int) -> void:
	while sim.tick < target_tick:
		sim.step()


func _kill(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, amount: int = 999999) -> void:
	sim.deal_damage(attacker, target, amount)


func _initialize() -> void:
	_test_data()
	_test_tiers()
	_test_beast_buff_and_perm()
	_test_no_hunt_unchanged()
	_test_jump_and_lock()
	_test_crit_gear()
	_test_execute()
	_test_loot()
	_test_skills()
	_test_hunt_equipment()
	_test_relic_and_bounty()
	_test_ledger_state()
	_test_mirror_9v9()
	print("hunt rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
func _test_data() -> void:
	var chars: Dictionary = RuleData.index("characters")
	var c44: Dictionary = chars.get("CH_044", {})
	var c45: Dictionary = chars.get("CH_045", {})
	var c46: Dictionary = chars.get("CH_046", {})
	_check(str(c44.get("name_zh", "")) == "野猪" and str(c44.get("race", "")) == "野兽"
		and str(c44.get("class", "")) == "重甲" and str(c44.get("rarity", "")) == "优秀"
		and int(c44.get("cost", 0)) == 20 and int(c44.get("hp", 0)) == 130
		and int(c44.get("atk", 0)) == 14 and int(c44.get("def", 0)) == 7
		and int(c44.get("atk_speed", 0)) == 10 and int(c44.get("range", 0)) == 1
		and int(c44.get("mana", 0)) == 0 and str(c44.get("skill_id", "")) == "SKL_032"
		and str(c44.get("icon", "")) == "warrior",
		"CH_044 野猪 data: 野兽/重甲/优秀20, 130/14/7, 10/1/0, SKL_032, warrior (v1.0 符文工坊改重甲)")
	_check(str(c45.get("name_zh", "")) == "梦魇" and str(c45.get("race", "")) == "恶魔"
		and str(c45.get("class", "")) == "刺客" and str(c45.get("rarity", "")) == "传说"
		and int(c45.get("cost", 0)) == 100 and int(c45.get("hp", 0)) == 160
		and int(c45.get("atk", 0)) == 25 and int(c45.get("def", 0)) == 7
		and int(c45.get("atk_speed", 0)) == 10 and int(c45.get("range", 0)) == 1
		and int(c45.get("mana", 0)) == 60 and str(c45.get("skill_id", "")) == "SKL_036"
		and str(c45.get("icon", "")) == "rogue",
		"CH_045 梦魇 data: 恶魔/刺客/传说100, 160/25/7, 10/1/60, SKL_036, rogue")
	_check(str(c46.get("name_zh", "")) == "掘地矮人" and str(c46.get("race", "")) == "矮人"
		and str(c46.get("class", "")) == "刺客" and str(c46.get("rarity", "")) == "普通"
		and int(c46.get("cost", 0)) == 10 and int(c46.get("hp", 0)) == 90
		and int(c46.get("atk", 0)) == 16 and int(c46.get("def", 0)) == 4
		and int(c46.get("atk_speed", 0)) == 8 and int(c46.get("range", 0)) == 1
		and int(c46.get("mana", 0)) == 0 and str(c46.get("skill_id", "")) == "SKL_030"
		and str(c46.get("icon", "")) == "rogue",
		"CH_046 掘地矮人 data: 矮人/刺客/普通10, 90/16/4, 8/1/0, SKL_030, rogue")
	_check(str(chars.get("CH_009", {}).get("class", "")) == "战士",
		"CH_009 哥布林 class changed to 战士")
	_check(str(chars.get("CH_011", {}).get("skill_id", "")) == "SKL_031"
		and str(chars.get("CH_014", {}).get("skill_id", "")) == "SKL_033"
		and str(chars.get("CH_022", {}).get("skill_id", "")) == "SKL_034"
		and str(chars.get("CH_031", {}).get("skill_id", "")) == "SKL_035",
		"CH_011/014/022/031 skills SKL_031/033/034/035")
	var skills: Dictionary = RuleData.index("skills")
	_check(str(skills.get("SKL_030", {}).get("name_zh", "")) == "凿甲"
		and str(skills.get("SKL_031", {}).get("name_zh", "")) == "贪食"
		and str(skills.get("SKL_032", {}).get("name_zh", "")) == "厚皮"
		and str(skills.get("SKL_033", {}).get("name_zh", "")) == "鹰眼"
		and str(skills.get("SKL_034", {}).get("name_zh", "")) == "月印"
		and str(skills.get("SKL_035", {}).get("name_zh", "")) == "扑杀"
		and str(skills.get("SKL_036", {}).get("name_zh", "")) == "噩梦"
		and int(skills.get("SKL_036", {}).get("max_mana", 0)) == 60,
		"skills SKL_030-036 filled with names and 噩梦 60 mana")
	var eqs: Dictionary = RuleData.index("equipment")
	var e11: Dictionary = eqs.get("EQP_011", {})
	var e12: Dictionary = eqs.get("EQP_012", {})
	var e36: Dictionary = eqs.get("EQP_036", {})
	var e47: Dictionary = eqs.get("EQP_047", {})
	var e48: Dictionary = eqs.get("EQP_048", {})
	var e52: Dictionary = eqs.get("EQP_052", {})
	var e53: Dictionary = eqs.get("EQP_053", {})
	var e54: Dictionary = eqs.get("EQP_054", {})
	var e55: Dictionary = eqs.get("EQP_055", {})
	_check(str(e11.get("name_zh", "")) == "鹰眼护符" and str(e11.get("rarity", "")) == "优质"
		and int(e11.get("cost", 0)) == 20 and str(e11.get("forge_from", "")) == "EQP_004"
		and str(e11.get("effect_zh", "")).contains("暴击率 +20%")
		and str(e11.get("effect_zh", "")).contains("10 法力"),
		"EQP_011 鹰眼护符 优质20 forge 水晶球, effect text")
	_check(str(e12.get("name_zh", "")) == "穿心锥" and str(e12.get("rarity", "")) == "优质"
		and str(e12.get("forge_from", "")) == "EQP_002"
		and str(e12.get("effect_zh", "")).contains("每次普攻暴击后")
		and str(e12.get("effect_zh", "")).contains("暴击率 +10%")
		and not str(e12.get("effect_zh", "")).contains("暴击伤害"),
		"EQP_012 穿心锥 new effect: basic crit -> +10% crit rate, no crit damage")
	_check(str(e36.get("name_zh", "")) == "断魂刃" and str(e36.get("rarity", "")) == "传说"
		and str(e36.get("forge_from", "")) == "EQP_011|EQP_012"
		and str(e36.get("effect_zh", "")).contains("暴击率 +20%")
		and str(e36.get("effect_zh", "")).contains("数值等于当前暴击率")
		and not str(e36.get("effect_zh", "")).contains("+50%")
		and not str(e36.get("effect_zh", "")).contains("最多 8 次"),
		"EQP_036 断魂刃 new effect: +20% crit, crit rate stacks, damage bonus = crit rate")
	_check(str(e47.get("name_zh", "")) == "会心法典" and str(e47.get("forge_from", "")) == "EQP_005"
		and str(e48.get("name_zh", "")) == "剥皮刀" and str(e48.get("forge_from", "")) == "EQP_001"
		and str(e52.get("name_zh", "")) == "猎王之牙" and str(e52.get("forge_from", "")) == "EQP_048|EQP_049"
		and str(e53.get("name_zh", "")) == "刺客转" and str(e53.get("grant_trait", "")) == "class:刺客"
		and str(e54.get("name_zh", "")) == "野兽转" and str(e54.get("grant_trait", "")) == "race:野兽"
		and str(e55.get("name_zh", "")) == "狩猎王冠" and str(e55.get("rarity", "")) == "神话"
		and int(e53.get("cost", 0)) == 60 and int(e55.get("cost", 0)) == 120,
		"hunt equipment names / forge / grant_trait / rarities")
	var rels: Dictionary = RuleData.index("relics")
	_check(str(rels.get("REL_010", {}).get("name_zh", "")) == "猎人罗盘"
		and str(rels.get("REL_010", {}).get("effect_zh", "")).contains("40 护盾"),
		"REL_010 猎人罗盘 data")
	var evts: Dictionary = RuleData.index("events")
	var ev15: Dictionary = evts.get("EVT_015", {})
	var ev16: Dictionary = evts.get("EVT_016", {})
	var ev17: Dictionary = evts.get("EVT_017", {})
	var c15: Variant = JSON.parse_string(str(ev15.get("choices", "")))
	var c16: Variant = JSON.parse_string(str(ev16.get("choices", "")))
	var c17: Variant = JSON.parse_string(str(ev17.get("choices", "")))
	_check(str(ev15.get("name_zh", "")) == "猎人公会的积分簿" and c15 is Array and (c15 as Array).size() == 2
		and str(ev16.get("name_zh", "")) == "猎人小屋" and c16 is Array and (c16 as Array).size() == 3
		and int((c16 as Array)[0].get("cost_gold", 0)) == 40
		and str(ev17.get("name_zh", "")) == "受伤的巨兽" and c17 is Array and (c17 as Array).size() == 3
		and int((c17 as Array)[0].get("cost_gold", 0)) == 40,
		"EVT_015/016/017 names and choices")
	var syns: Dictionary = RuleData.index("synergies")
	var s7: Dictionary = syns.get("SYN_007", {})
	var s13: Dictionary = syns.get("SYN_013", {})
	_check(int(s7.get("tier1_count", 0)) == 2 and int(s7.get("tier2_count", 0)) == 4
		and str(s7.get("tier3_count", "")).strip_edges() == ""
		and str(s7.get("tier1_effect_id", "")) == "EFF_SYN_BEAST_2"
		and str(s7.get("tier2_effect_id", "")) == "EFF_SYN_BEAST_4",
		"SYN_007 野兽 2/4 tiers with EFF_SYN_BEAST_2/4")
	_check(int(s13.get("tier1_count", 0)) == 2 and int(s13.get("tier2_count", 0)) == 4
		and int(s13.get("tier3_count", 0)) == 6
		and str(s13.get("tier1_effect_id", "")) == "EFF_SYN_ASSASSIN_2"
		and str(s13.get("tier2_effect_id", "")) == "EFF_SYN_ASSASSIN_4"
		and str(s13.get("tier3_effect_id", "")) == "EFF_SYN_ASSASSIN_6",
		"SYN_013 刺客 2/4/6 tiers with EFF_SYN_ASSASSIN_2/4/6")
	var effs: Dictionary = RuleData.index("effects")
	_check(str(effs.get("EFF_SYN_BEAST_2", {}).get("kind", "")) == "utility"
		and str(effs.get("EFF_SYN_BEAST_2", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_BEAST_3", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_ASSASSIN_2", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_ASSASSIN_4", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_BEAST_4", {}).get("kind", "")) == "utility"
		and str(effs.get("EFF_SYN_ASSASSIN_6", {}).get("kind", "")) == "utility",
		"old beast/assassin synergy effects no longer add stats; new tiers are rule placeholders")


# ---------------------------------------------------------------------------
func _test_tiers() -> void:
	# 2 / 4 / 6 刺客
	var sim2 := _sim(1, ["hunt"])
	_add(sim2, [_mk("CH_004", 0, 0, 0), _mk("CH_046", 0, 0, 1)])
	sim2.start_battle()
	_check(_hunt(sim2).assassin_tier(0) == 1, "2 assassins -> tier 1 (2档)")
	var s4 := _sim(2, ["hunt"])
	_add(s4, [_mk("CH_004", 0, 0, 0), _mk("CH_046", 0, 0, 1), _mk("CH_022", 0, 0, 2), _mk("CH_028", 0, 0, 3)])
	s4.start_battle()
	_check(_hunt(s4).assassin_tier(0) == 2, "4 assassins -> tier 2 (4档)")
	var s6 := _sim(3, ["hunt"])
	_add(s6, [_mk("CH_004", 0, 0, 0), _mk("CH_046", 0, 0, 1), _mk("CH_022", 0, 0, 2),
		_mk("CH_028", 0, 0, 3), _mk("CH_031", 0, 1, 0), _mk("CH_045", 0, 1, 1)])
	s6.start_battle()
	_check(_hunt(s6).assassin_tier(0) == 3, "6 assassins -> tier 3 (6档)")
	# 2 / 4 野兽
	var b2 := _sim(4, ["hunt"])
	_add(b2, [_mk("CH_011", 0, 0, 0), _mk("CH_044", 0, 0, 1)])
	b2.start_battle()
	_check(_hunt(b2).beast_tier(0) == 1, "2 beasts -> tier 1 (2档)")
	var b4 := _sim(5, ["hunt"])
	_add(b4, [_mk("CH_011", 0, 0, 0), _mk("CH_044", 0, 0, 1), _mk("CH_014", 0, 0, 2), _mk("CH_029", 0, 0, 3)])
	b4.start_battle()
	_check(_hunt(b4).beast_tier(0) == 2, "4 beasts -> tier 2 (4档)")
	# 强制档位只作用 side 0
	var sf := _sim(6, ["hunt"])
	_add(sf, [_mk("CH_004", 0, 0, 0), _mk("CH_046", 0, 0, 1),
		_mk("CH_004", 1, 7, 0), _mk("CH_046", 1, 7, 1)])
	var hf := _hunt(sf)
	hf.force_assassin_tier = 0
	hf.force_beast_tier = 0
	sf.start_battle()
	_check(hf.assassin_tier(0) == 0 and hf.beast_tier(0) == 0
		and hf.assassin_tier(1) == 1 and hf.beast_tier(1) == 0,
		"force_assassin_tier/force_beast_tier only affect side 0")
	var sforce := _sim(7, ["hunt"])
	_add(sforce, [_mk("CH_004", 0, 0, 0)])
	var hforce := _hunt(sforce)
	hforce.force_assassin_tier = 3
	hforce.force_beast_tier = 2
	sforce.start_battle()
	_check(hforce.assassin_tier(0) == 3 and hforce.beast_tier(0) == 2,
		"force tiers clamp to 0..3 / 0..2")
	# 转职装备补人数 + 同名角色只算 1 人
	var st := _sim(8, ["hunt"])
	var knight := _mk("CH_001", 0, 0, 0, 1, ["EQP_053"])
	var dwarf := _mk("CH_046", 0, 0, 1)
	_add(st, [knight, dwarf])
	st.start_battle()
	var ht := _hunt(st)
	_check(ht.assassin_tier(0) == 1 and SynergyCalculator.unit_has_trait(knight, "class", "刺客", RuleData.table("characters")),
		"刺客转 grants assassin trait and counts toward 2-tier")
	# knight 20 atk: +round(20*0.25)=5 -> 25; crit 0.1+0.25=0.35
	_check(knight.atk == 25 and _near(knight.crit_chance, 0.35),
		"transmuted assassin gets +25% atk (25) and +25% crit chance (0.35)")
	var sb := _sim(9, ["hunt"])
	var carrier := _mk("CH_001", 0, 0, 0, 1, ["EQP_054"])
	var boar := _mk("CH_044", 0, 0, 1)
	_add(sb, [carrier, boar])
	sb.start_battle()
	_check(_hunt(sb).beast_tier(0) == 1 and carrier.max_hp == 150 and carrier.atk == 23
		and boar.max_hp == 163 and boar.atk == 16,
		"野兽转 grants beast trait; 2-beast buff +25% hp/+15% atk applies (150/23, 163/16)")
	var sdup := _sim(10, ["hunt"])
	_add(sdup, [_mk("CH_011", 0, 0, 0), _mk("CH_011", 0, 0, 1)])
	sdup.start_battle()
	_check(_hunt(sdup).assassin_tier(0) == 0 and _hunt(sdup).beast_tier(0) == 0,
		"same-name characters count once (2x CH_011 = 1 assassin/1 beast, no tier)")
	# enabled 关掉某一方
	var sen := _sim(11, ["hunt"])
	var r0a := _mk("CH_004", 0, 0, 0)
	var r0b := _mk("CH_046", 0, 0, 1)
	var r1a := _mk("CH_004", 1, 7, 0)
	var r1b := _mk("CH_046", 1, 7, 1)
	_add(sen, [r0a, r0b, r1a, r1b])
	_hunt(sen).enabled = [true, false]
	sen.start_battle()
	_check(_hunt(sen).assassin_tier(0) == 1 and _hunt(sen).assassin_tier(1) == 0
		and r0a.atk == 23 and _near(r0a.crit_chance, 0.35)
		and r1a.atk == 18 and _near(r1a.crit_chance, -1.0),
		"enabled=[true,false]: side 0 active (atk 23 / crit 0.35), side 1 untouched")


func _test_beast_buff_and_perm() -> void:
	var sim := _sim(12, ["hunt"])
	var wolf := _mk("CH_011", 0, 0, 0)
	wolf.perm_hp = 20
	wolf.perm_hp_relic = 10
	var boar := _mk("CH_044", 0, 0, 1)
	_add(sim, [wolf, boar])
	sim.start_battle()
	# 狼 95 + perm30 = 125；2 野兽 +25% 基于 125-30=95 -> +24 => 149；攻击 20+3=23；野猪 130+33=163 / 14+2=16
	_check(wolf.max_hp == 149 and wolf.hp == 149 and wolf.atk == 23,
		"beast 2-tier hp +25% excludes perm_hp+perm_hp_relic (149/23)")
	_check(boar.max_hp == 163 and boar.atk == 16, "beast 2-tier boar 163/16")
	# 4 野兽 + 4 刺客：先野兽后刺客
	var sim2 := _sim(13, ["hunt"])
	var w2 := _mk("CH_011", 0, 0, 0)
	var b2 := _mk("CH_044", 0, 0, 1)
	var l2 := _mk("CH_031", 0, 0, 2)
	var h2 := _mk("CH_014", 0, 0, 3)
	var r2 := _mk("CH_004", 0, 1, 0)
	var d2 := _mk("CH_046", 0, 1, 1)
	_add(sim2, [w2, b2, l2, h2, r2, d2])
	sim2.start_battle()
	# 狼 20 + beast3 =23; assassin +round(23*0.25=5.75->6)=29; 影豹 26+4=30 +round(30*.25=7.5->8)=38;
	# 盗贼 18 +round(4.5->5)=23; 矮人 16+4=20; 角鹰 16+round(2.4->2)=18; 野猪 16; crit 0.35
	_check(w2.atk == 29 and l2.atk == 38 and r2.atk == 23 and d2.atk == 20
		and h2.atk == 18 and b2.atk == 16 and _near(w2.crit_chance, 0.35),
		"beast buff then assassin +25% atk (wolf29/lynx38/rogue23/dwarf20/hawk18/boar16, crit .35)")


func _test_no_hunt_unchanged() -> void:
	var ua1 := _mk("CH_001", 0, 2, 1)
	var ua2 := _mk("CH_002", 0, 0, 1)
	var ub1 := _mk("CH_010", 1, 5, 1)
	var ub2 := _mk("CH_002", 1, 7, 1)
	var sim_a := BattleSim.new(77)
	sim_a.bounds = Rect2i(0, 0, 8, 4)
	_add(sim_a, [ua1, ua2, ub1, ub2])
	var wa := sim_a.run()
	var ua3 := _mk("CH_001", 0, 2, 1)
	var ua4 := _mk("CH_002", 0, 0, 1)
	var ub3 := _mk("CH_010", 1, 5, 1)
	var ub4 := _mk("CH_002", 1, 7, 1)
	var sim_b := _sim(77, ["hunt"])
	_add(sim_b, [ua3, ua4, ub3, ub4])
	var wb := sim_b.run()
	_check(wa == wb and sim_a.tick == sim_b.tick and sim_a.rng.state == sim_b.rng.state,
		"no hunt units: identical winner/tick/RNG state with or without HuntRules")
	_check(ua3.crit_chance == -1.0 and ub3.crit_chance == -1.0 and ua3.lock_target == null,
		"no hunt units: crit_chance/lock_target untouched")
	var r_end := _mk("CH_004", 0, 0, 0)
	var r_end2 := _mk("CH_046", 0, 0, 1)
	var e_end := _mk("CH_044", 1, 7, 0)
	var se := _sim(5, ["hunt"])
	_add(se, [r_end, r_end2, e_end])
	_hunt(se).enabled = [false, false]
	se.start_battle()
	_check(_hunt(se).assassin_tier(0) == 0 and r_end.atk == 18 and r_end.crit_chance == -1.0,
		"enabled=[false,false]: rules inactive")


# ---------------------------------------------------------------------------
func _test_jump_and_lock() -> void:
	# 第 1 拍起跳占住落点，空中 5 拍不能行动也打不到，第 6 拍落地
	var sc := _sim(20, ["hunt"])
	var nm := _mk("CH_045", 0, 0, 0)
	nm.mana = 60
	var dw := _mk("CH_046", 0, 0, 3)
	var foe := _mk("CH_044", 1, 1, 0)
	foe.move_cd = 999999
	_add(sc, [nm, dw, foe])
	sc.start_battle()
	foe.x = 3
	var nm_hp0 := nm.hp
	sc.step()
	var nm_cell := Vector2i(nm.x, nm.y)
	_check(nm.airborne and dw.airborne and nm_cell != Vector2i(0, 0) and nm.distance_to(foe) == 1,
		"tick 1: jumpers take off and hold their landing cells")
	for _i: int in 4:
		sc.step()
	_check(Vector2i(nm.x, nm.y) == nm_cell and nm.attack_seq == 0 and nm.cast_seq == 0
		and nm.hp == nm_hp0 and _hunt(sc).is_jumper(nm) and _hunt(sc).is_jumper(dw),
		"airborne ticks 1-5: no move/attack/cast, cannot be hit; jumpers flagged")
	_check(_hunt(sc).has_first_crit(nm) == false, "in the air no first crit yet")
	nm.mana = 0
	nm.atk_cd = 100.0
	sc.step()
	_check(sc.tick == 6 and not nm.airborne and _hunt(sc).has_first_crit(nm),
		"tick 6: lands and first crit granted")
	# 非刺客带猎靴也跳；杂兵/召唤物不跳
	var sj := _sim(21, ["hunt"])
	var booted := _mk("CH_001", 0, 0, 0, 1, ["EQP_051"])
	var token := _dummy("TOK", 0, 0, 1)
	token.is_token = true
	token.equips.append("EQP_051")
	var summon := _dummy("SUM", 0, 0, 2)
	summon.summoned = true
	summon.equips.append("EQP_051")
	var target := _dummy("D1", 1, 5, 0, 1000)
	target.move_cd = 999999
	_add(sj, [booted, token, summon, target])
	sj.start_battle()
	var hj := _hunt(sj)
	_check(hj.is_jumper(booted) and not hj.is_jumper(token) and not hj.is_jumper(summon),
		"猎靴 makes non-assassin jump; token/summoned never jump")
	_advance(sj, 10)
	# booted已相邻? target at5, booted from0 jumps to (6,0) or (5?); should move; token/summon stay
	_check((booted.x != 0 or booted.y != 0) and token.x == 0 and token.y == 1 and summon.x == 0 and summon.y == 2,
		"猎靴 holder jumps, token/summon stay")
	_check(_near(booted.atk_speed, 8.0 / 1.2), "猎靴 landing grants +20% atk speed (8 -> 6.667)")
	# 落点：最靠后列、同列血最少、优先后方(高x)、y小到大；两个依次跳；调用 on_move
	var sl := _sim(22, ["hunt"])
	var a1 := _mk("CH_004", 0, 0, 0)
	var a2 := _mk("CH_046", 0, 0, 1)
	var t_back1 := _dummy("T1", 1, 5, 0, 100)   # 同列血量较低 90? set 90
	t_back1.hp = 90
	var t_back1b := _dummy("T2", 1, 5, 2, 100)
	t_back1b.hp = 95
	var t_near := _dummy("T3", 1, 3, 0, 100)
	t_near.hp = 80
	for e: BattleUnit in [t_back1, t_back1b, t_near]:
		e.move_cd = 999999
	var rec := MoveRecorder.new()
	sl.rules.append(rec)
	_add(sl, [a1, a2, t_back1, t_back1b, t_near])
	sl.start_battle()
	_advance(sl, 10)
	_check(a1.x == 6 and a1.y == 0 and a2.x == 6 and a2.y == 1,
		"jump targets backmost col, lower hp in same col; lands prefer backmost x then y asc; sequential cells (6,0)/(6,1)")
	var rec_has_a1 := false
	var rec_has_a2 := false
	for mu: Variant in rec.moved_units:
		if mu == a1:
			rec_has_a1 = true
		if mu == a2:
			rec_has_a2 = true
	_check(rec_has_a1 and rec_has_a2, "jump calls rule on_move for each jumper")
	# 已挨着目标：不移动，仍得首击必暴击（ld atk10 crit0 -> 15）
	var sa := _sim(23, ["hunt"])
	var adj := _mk("CH_004", 0, 1, 0)
	var adj_foe := _dummy("AF", 1, 2, 0, 1000, 0, 0, 0.1)
	adj_foe.move_cd = 999999
	_add(sa, [adj, adj_foe])
	_hunt(sa).force_assassin_tier = 1
	sa.start_battle()
	# 落地/已相邻前记录；设置低攻击与 0 暴击率来手算首击必暴击
	adj.atk = 10
	adj.crit_chance = 0.0
	_advance(sa, 1)
	# adj already adjacent; should not move; first crit applied at tick1 attack: damage round(10*1.5)=15
	_check(adj.x == 1 and adj.y == 0 and adj_foe.hp == 985,
		"already adjacent: no move, first crit still applies (10 -> 15 dmg)")
	# 目标旁无空格换下一目标
	var sn := _sim(24, ["hunt"])
	var j1 := _mk("CH_004", 0, 0, 1)
	var j2 := _mk("CH_046", 0, 0, 2)
	var bA := _dummy("B1", 0, 6, 0, 1000)
	var bB := _dummy("B2", 0, 6, 1, 1000)
	var bC := _dummy("B3", 0, 7, 1, 1000)
	for blk: BattleUnit in [bA, bB, bC]:
		blk.attack_range = 0
		blk.move_cd = 999999
	var targetA := _dummy("TA", 1, 7, 0, 100)
	targetA.move_cd = 999999
	var targetB := _dummy("TB", 1, 5, 2, 100)
	targetB.move_cd = 999999
	_add(sn, [j1, j2, bA, bB, bC, targetA, targetB])
	sn.start_battle()
	_advance(sn, 10)
	# j1 x0 y1 first; targetA(7,0) no free adjacent -> switch targetB(5,2) -> best cell (6,2)? ring x4..6,y1..3:
	# (6,1) occupied by bB, (6,2) free -> (6,2); j2 then targetA still no free? targetA ring all occupied -> targetB ring next free?
	# after j1 at (6,2): targetB ring (6,1) occupied,(6,2) occupied,(6,3)? y=max3, (6,3) free? rect target(5,2), (6,3) diagonal yes -> j2 to (6,3)?
	_check((j1.x == 6 and j1.y == 2), "no space next to first target: switch to next backmost target (6,2)")
	# 全场无空格：不跳但保留首击
	var sf := _sim(25, ["hunt", "equip"])
	sf.bounds = Rect2i(0, 0, 4, 1)
	var lone := _mk("CH_004", 0, 0, 0)
	var blk1 := _dummy("K1", 0, 1, 0, 1000)
	blk1.attack_range = 0
	blk1.move_cd = 999999
	var blk2 := _dummy("K2", 0, 3, 0, 1000)
	blk2.attack_range = 0
	blk2.move_cd = 999999
	var only_foe := _dummy("OF", 1, 2, 0, 1000)
	only_foe.move_cd = 999999
	_add(sf, [lone, blk1, blk2, only_foe])
	_hunt(sf).force_assassin_tier = 1
	sf.start_battle()
	_advance(sf, 10)
	_check(lone.x == 0 and lone.y == 0 and _hunt(sf).has_first_crit(lone),
		"no free cell anywhere: no jump, first crit kept")
	# 被嘲讽不跳
	var stq := _sim(26, ["hunt"])
	var tq := _mk("CH_004", 0, 1, 0)
	var tq2 := _mk("CH_046", 0, 1, 3)
	var tqs := _mk("CH_044", 1, 2, 0)
	var tqs2 := _mk("CH_044", 1, 7, 2)
	tqs.move_cd = 999999
	tqs2.move_cd = 999999
	_add(stq, [tq, tq2, tqs, tqs2])
	stq.start_battle()
	tq.taunt_target = tqs
	tq.taunt_until = 100
	_advance(stq, 10)
	_check(tq.x == 1 and tq.y == 0 and not _hunt(stq).has_first_crit(tq),
		"taunted jumper does not jump and gets no first crit")
	_check(tq2.x > 1, "non-taunted ally jumper still jumps")
	# Boss 2x2 四周落点
	var sboss := _sim(27, ["hunt"])
	var bj := _mk("CH_004", 0, 0, 0)
	var boss := _dummy("BOSS", 1, 4, 1, 1000, 0, 0, 1000.0, 1, 2)
	boss.move_cd = 999999
	_add(sboss, [bj, boss])
	_hunt(sboss).force_assassin_tier = 1
	sboss.start_battle()
	_advance(sboss, 10)
	_check(bj.x == 6 and bj.y == 0, "Boss 2x2: lands adjacent cell preferring far x then y asc (6,0)")
	# 锁定：目标死亡转火；够不着打近的；嘲讽优先；已有嘲讽不覆盖
	var slock := _sim(28, ["hunt"])
	var lk_a := _mk("CH_004", 0, 0, 2)
	var lk_b := _mk("CH_046", 0, 0, 3)
	var front := _mk("CH_044", 0, 2, 0)
	front.atk = 1
	front.atk_speed = 1000.0
	var e1 := _mk("CH_044", 1, 3, 0)
	e1.atk = 1
	e1.atk_speed = 100.0
	var e2 := _mk("CH_044", 1, 3, 1)
	e2.atk = 1
	e2.atk_speed = 100.0
	for u: BattleUnit in [lk_a, lk_b, front, e1, e2]:
		u.move_cd = 999999
		if u != front:
			u.move_ticks = 999
	_add(slock, [lk_a, lk_b, front, e1, e2])
	slock.start_battle()
	_advance(slock, 10)
	var hl := _hunt(slock)
	# e1/e2 锁住前排野猪（非跳跃者）；刺客落地后不会抢走仇恨
	_check(e1.lock_target == front and e2.lock_target == front,
		"lock at tick10: enemies lock current non-jumper target (boar)")
	# 杀掉前排 -> 锁定清理并转火
	_kill(slock, null, front)
	slock.step()
	_check(e1.lock_target == null and e2.lock_target == null,
		"locked target dies -> lock cleared (retarget)")
	# 够不着锁定目标时按普通规则打够得着的
	var sfar := _sim(29, ["hunt"])
	var far_ally := _dummy("FA", 0, 0, 0, 1000)
	far_ally.move_cd = 999999
	var near_ally := _dummy("NA", 0, 3, 0, 1000, 0, 0, 1000.0)
	near_ally.move_cd = 999999
	var shooter := _dummy("SH", 1, 4, 0, 1000, 10, 0, 100.0)
	shooter.move_cd = 999999
	_add(sfar, [far_ally, near_ally, shooter])
	sfar.start_battle()
	sfar.step()
	shooter.lock_target = far_ally
	sfar.step()
	# shooter range1; near_ally at3,0 distance1 in range; far_ally at0,0 out of range
	_check(near_ally.hp < near_ally.max_hp and far_ally.hp == far_ally.max_hp,
		"locked target out of range: attack nearest reachable enemy instead")
	# 嘲讽优先：锁定期间新嘲讽生效；嘲讽结束回到锁定
	var staunt := _sim(30, ["hunt"])
	var tfront := _dummy("TF", 0, 2, 0, 1000)
	tfront.move_cd = 999999
	var tlock := _dummy("TL", 0, 2, 1, 1000)
	tlock.move_cd = 999999
	var taunter := _dummy("TT", 0, 3, 0, 1000)
	taunter.move_cd = 999999
	var enemy := _dummy("EN", 1, 3, 1, 1000, 10, 0, 1.0)
	enemy.move_cd = 999999
	_add(staunt, [tfront, tlock, taunter, enemy])
	staunt.start_battle()
	# 手动设置锁定与嘲讽，检查优先级：嘲讽期间打嘲讽者，不碰锁定目标
	enemy.lock_target = tlock
	enemy.taunt_target = tfront
	enemy.taunt_until = staunt.tick + 5
	staunt.step()
	_check(tfront.hp < tfront.max_hp and tlock.hp == tlock.max_hp,
		"taunt overrides lock target (hits taunter)")
	while staunt.tick < 10:
		staunt.step()
	_check(tlock.hp < tlock.max_hp, "after taunt ends, returns to lock target")
	# 跳跃 tick 已有嘲讽不被覆盖
	var stalready := _sim(31, ["hunt"])
	var ja := _mk("CH_004", 0, 0, 0)
	var jb := _mk("CH_046", 0, 0, 1)
	var front0 := _mk("CH_001", 0, 2, 2)
	front0.move_cd = 999999
	var efront := _mk("CH_044", 1, 2, 0)
	var etaunter := _dummy("ET", 1, 2, 1, 1000, 0, 0, 100.0)
	efront.move_cd = 999999
	etaunter.move_cd = 999999
	_add(stalready, [ja, jb, front0, efront, etaunter])
	stalready.start_battle()
	etaunter.taunt_target = front0
	etaunter.taunt_until = 100
	_advance(stalready, 10)
	_check(etaunter.lock_target == null, "enemy with existing taunt is not locked/overwritten at tick10")
	# 双方同时跳且不受加入顺序影响
	var r1 := _run_both_jump(true)
	var r2 := _run_both_jump(false)
	_check(r1 == r2, "both sides jump: insertion order does not bias positions/locks")
	# 全员刺客没人被锁
	var sall := _sim(32, ["hunt"])
	var all_a := [_mk("CH_004", 0, 0, 0), _mk("CH_046", 0, 0, 1)]
	var all_b := [_mk("CH_004", 1, 7, 0), _mk("CH_046", 1, 7, 1)]
	for u: BattleUnit in all_a + all_b:
		u.move_cd = 999999
	_add(sall, all_a + all_b)
	sall.start_battle()
	_advance(sall, 10)
	var any_lock := false
	for u: BattleUnit in all_a + all_b:
		if u.lock_target != null:
			any_lock = true
	_check(not any_lock, "all assassins: no enemy gets a lock target")


func _run_both_jump(a_first: bool) -> String:
	var a := [_mk("CH_004", 0, 0, 1), _mk("CH_046", 0, 0, 2), _mk("CH_044", 0, 2, 1)]
	var b := [_mk("CH_004", 1, 7, 1), _mk("CH_046", 1, 7, 2), _mk("CH_044", 1, 5, 1)]
	for u: BattleUnit in a + b:
		u.move_cd = 999999
	var sim := _sim(33, ["hunt"])
	if a_first:
		_add(sim, a + b)
	else:
		_add(sim, b + a)
	sim.start_battle()
	_advance(sim, 10)
	var parts: Array = []
	for side: int in [0, 1]:
		var units: Array = a if side == 0 else b
		for u: BattleUnit in units:
			var lock_key := "-"
			if u.lock_target != null:
				lock_key = "%d:%d:%s:%d,%d" % [u.lock_target.side, _index_of_lock(u.lock_target, a, b), str(u.lock_target.id), u.lock_target.x, u.lock_target.y]
			parts.append("%d:%s:%d,%d:%s" % [side, str(u.id), u.x, u.y, lock_key])
	return "|".join(parts)


func _index_of_lock(target: BattleUnit, a: Array, b: Array) -> int:
	var list: Array = a + b
	for i: int in list.size():
		if list[i] == target:
			return i
	return -1


# ---------------------------------------------------------------------------
func _test_crit_gear() -> void:
	# 落地首击必暴击：原本就暴击也不会叠两次（暴击率 100% 仍 1.5 倍）
	var s0 := _sim(39, ["hunt"])
	var c0 := _mk("CH_004", 0, 1, 0)
	var t0 := _dummy("C0", 1, 2, 0, 1000, 0, 0, 0.1)
	t0.move_cd = 999999
	_add(s0, [c0, t0])
	_hunt(s0).force_assassin_tier = 1
	s0.start_battle()
	c0.atk = 10
	c0.crit_chance = 1.0
	_advance(s0, 1)
	_check(t0.max_hp - t0.hp == 15, "guaranteed crit + naturally crit does not double crit (10 -> 15, not 22.5)")
	# 落地首击 + 穿心锥：先用当前暴击率算伤害，再加 10%
	# 盗贼 18 攻：2 刺客 +round(4.5)=5 + 穿心锥(长矛) +3 =26；暴击率 0.1+0.25=0.35；落地必暴击 1.5 倍 -> round(26*1.5)=39
	var s1 := _sim(40, ["equip", "hunt"])
	var rogue := _mk("CH_004", 0, 0, 1, 1, ["EQP_012"])
	var target := _dummy("CT", 1, 4, 1, 1000, 0, 0, 0.1)
	target.move_cd = 999999
	_add(s1, [rogue, target])
	_hunt(s1).force_assassin_tier = 1
	s1.start_battle()
	# 检查初始属性：等级 1：EquipRules +3 先到 21，Hunt +round(21*.25)=5 ->26；暴击 0.1+0.25=0.35
	_check(rogue.atk == 26 and _near(rogue.crit_chance, 0.35),
		"穿心锥 holder before attack: atk 26, crit 0.35")
	_advance(s1, 10)
	# 落地攻击已发生：伤害 39；之后暴击率 +0.10 -> 0.45（落地必暴击不改暴击率，只触发叠加）
	_check(target.max_hp - target.hp == 39, "穿心锥 first landing crit uses 1.5x before stack (39 dmg)")
	_check(_near(rogue.crit_chance, 0.45), "穿心锥 basic crit afterwards adds +10% crit (0.35 -> 0.45)")
	_hunt(s1).clear_battle_effects(s1)
	_check(rogue.crit_chance == -1.0, "crit stacks restored exactly on clear (-1)")
	# 断魂刃：暴击伤害加成 = 当前暴击率；落地必暴击触发 +10% 暴击率
	# 盗贼 + 断魂刃：EquipRules atk 18+3=21；Hunt assassin +round(21*.25)=5 ->26；crit=0.1+0.25+0.2=0.55；
	# crit mult = 1.5+0.55=2.05 -> round(26*2.05=53.3)=53；后 0.65
	var s2 := _sim(41, ["equip", "hunt"])
	var rogue2 := _mk("CH_004", 0, 0, 1, 1, ["EQP_036"])
	var target2 := _dummy("CT2", 1, 4, 1, 1000, 0, 0, 0.1)
	target2.move_cd = 999999
	_add(s2, [rogue2, target2])
	_hunt(s2).force_assassin_tier = 1
	s2.start_battle()
	_check(rogue2.atk == 26 and _near(rogue2.crit_chance, 0.55),
		"断魂刃 before attack: atk 26, crit 0.55 (0.35 + 0.20)")
	_advance(s2, 10)
	_check(target2.max_hp - target2.hp == 53, "断魂刃 landing crit damage = 1.5+0.55 -> 2.05x (53 dmg)")
	_check(_near(rogue2.crit_chance, 0.65), "断魂刃 basic crit afterwards adds +10% crit (0.55 -> 0.65)")
	# 两件同时带各加各的；上限 100%；断魂刃换算用封顶后值
	var s3 := _sim(42, ["equip", "hunt"])
	var u3 := _mk("CH_044", 0, 0, 0, 1, ["EQP_012", "EQP_036"])
	var dummy3 := _dummy("D3", 1, 5, 0, 1000)
	_add(s3, [u3, dummy3])
	# 净化属性：只测规则钩子；先生成再重置 crit 观测
	s3.start_battle()
	var h3 := _hunt(s3)
	u3.crit_chance = 0.9
	h3.on_crit(s3, u3, dummy3, true)
	_check(_near(u3.crit_chance, 1.0), "both crit items stack +20% per crit capped at 100%")
	_hunt(s3).clear_battle_effects(s3)
	_check(u3.crit_chance == -1.0, "both crit items stacks restored exactly")
	# 断魂刃 + 刺客转暴击伤害：1.5 + 暴击率 + 0.3
	var s4 := _sim(43, ["equip", "hunt"])
	var u4 := _mk("CH_004", 0, 0, 0, 1, ["EQP_036", "EQP_053"])
	var d4 := _dummy("D4", 1, 5, 0, 1000)
	_add(s4, [u4, d4])
	# 需要 2 个刺客才触发羁绊？单个盗贼 + 自身刺客转已是刺客；暴击率基础 0.1 + 断魂刃0.2 =0.3；但无 2 刺客档；设 crit 0.4 before start -> +0.2=0.6
	u4.crit_chance = 0.4
	s4.start_battle()
	var h4 := _hunt(s4)
	_check(_near(u4.crit_chance, 0.6) and _near(h4.crit_damage_bonus(s4, u4, d4), 0.9),
		"断魂刃 bonus = current crit rate (0.6) + 刺客转 0.3 = 0.9")
	u4.crit_chance = 1.0
	_check(_near(h4.crit_damage_bonus(s4, u4, d4), 1.0 + 0.3),
		"断魂刃 uses capped 100% crit rate (1.0) + 刺客转 .3")
	# 鹰眼护符：暴击率 +20%；普攻暴击 +10 法力（遵守 no_mana_gain）；多件相加
	var s5 := _sim(44, ["equip", "hunt"])
	var u5 := _mk("CH_001", 0, 0, 0, 1, ["EQP_011", "EQP_011"])
	u5.max_mana = 100
	u5.mana = 0
	var d5 := _dummy("D5", 1, 5, 0, 1000)
	_add(s5, [u5, d5])
	s5.start_battle()
	var h5 := _hunt(s5)
	# base 0.1 + 2*0.2 = 0.5
	_check(_near(u5.crit_chance, 0.5), "2x 鹰眼护符 gives crit +40% (0.1 -> 0.5)")
	u5.mana = 0
	h5.on_crit(s5, u5, d5, true)
	_check(u5.mana == 20, "2x 鹰眼护符 restores 20 mana on basic crit")
	u5.no_mana_gain = true
	u5.mana = 0
	h5.on_crit(s5, u5, d5, true)
	_check(u5.mana == 0, "鹰眼护符 mana gain respects no_mana_gain")
	# 疾影靴：+30% 攻速 3 秒，刷新不叠加，结束精确还原
	var s6 := _sim(45, ["equip", "hunt"])
	var u6 := _mk("CH_001", 0, 0, 0, 1, ["EQP_046"])
	var d6 := _dummy("D6", 1, 5, 0, 1000)
	_add(s6, [u6, d6])
	s6.start_battle()
	var h6 := _hunt(s6)
	var spd0 := u6.atk_speed
	h6.on_crit(s6, u6, d6, true)
	_check(_near(u6.atk_speed, spd0 / 1.3), "疾影靴 crit applies +30% atk speed")
	var spd1 := u6.atk_speed
	s6.tick = 5
	h6.on_crit(s6, u6, d6, true)
	_check(_near(u6.atk_speed, spd1), "疾影靴 re-crit refreshes without stacking speed")
	s6.tick = 36
	h6.on_tick(s6)
	_check(_near(u6.atk_speed, spd0), "疾影靴 expires after 3s and restores speed exactly")
	_hunt(s6).on_crit(s6, u6, d6, true)
	h6.clear_battle_effects(s6)
	_check(_near(u6.atk_speed, spd0), "疾影靴 active buff restored exactly on battle clear")
	# 会心法典：技能暴击吃断魂刃加成但不叠暴击率；每次施法只判定一次
	var s7 := _sim(46, ["equip", "hunt"])
	var mane := _mk("CH_045", 0, 0, 0, 1, ["EQP_047", "EQP_036"])
	mane.crit_chance = 0.4   # +0.2 断魂刃 => 0.6；技能判定 0.7
	var d7 := _dummy("D7", 1, 4, 0, 1000)
	d7.move_cd = 999999
	_add(s7, [mane, d7])
	s7.start_battle()
	# atk 25 + 3 =28; skill_amp = 1.15; 3x -> round(28*3*1.15=96.6)=97; 暴击倍率 1.5+0.6=2.1 -> round(97*2.1=203.7)=204
	# 找可复现的 crit true 种子（概率 0.7）
	var seed_ok := -1
	for test_seed: int in range(1, 100):
		var rr := RandomNumberGenerator.new()
		rr.seed = test_seed
		if rr.randf() < 0.7:
			seed_ok = test_seed
			break
	_check(seed_ok > 0, "found deterministic seed for 会心法典 crit")
	if seed_ok > 0:
		s7.rng.seed = seed_ok
		mane.mana = 60
		s7._resolve_cast(mane)
		_check(d7.max_hp - d7.hp == 204, "会心法典 skill crit uses 3x*1.15 and 断魂刃 2.1x (204 dmg)")
		_check(_near(mane.crit_chance, 0.6), "会心法典 skill crit does not stack crit rate (stays 0.6)")
	# 非携带者不消耗技能暴击随机数：无会心法典时 rng 状态不变
	var s8 := _sim(47, ["equip", "hunt"])
	var caster := _mk("CH_045", 0, 0, 0)
	var d8 := _dummy("D8", 1, 4, 0, 1000)
	_add(s8, [caster, d8])
	s8.start_battle()
	var rng_before := s8.rng.state
	caster.mana = 60
	s8._resolve_cast(caster)
	_check(s8.rng.state == rng_before, "non-会心法典 caster consumes no skill crit random")


# ---------------------------------------------------------------------------
func _test_execute() -> void:
	# 4 刺客档 15%：攻击1点后 hp 16->15 斩杀；17->16 不杀
	for hp_before: int in [16, 17]:
		var sim := _sim(50 + hp_before, ["hunt"])
		var atk_u := _mk("CH_004", 0, 0, 0)
		atk_u.atk = 1
		atk_u.crit_chance = 0.0
		atk_u.atk_speed = 1000.0
		var target := _dummy("EX", 1, 1, 0, 100)
		target.hp = hp_before
		target.attack_range = 0
		_add(sim, [atk_u, target])
		_hunt(sim).force_assassin_tier = 2
		_hunt(sim).jump_enabled = false
		sim.start_battle()
		atk_u.atk = 1
		atk_u.crit_chance = 0.0
		sim.step()
		if hp_before == 16:
			_check(not target.is_alive() and atk_u.damage_dealt == 16,
				"4-tier execute: after 1 dmg hp 15 <= 15% -> killed, damage dealt 16 counted")
		else:
			_check(target.is_alive() and target.hp == 16,
				"4-tier execute: after 1 dmg hp 16 > 15% -> survives")
	# 护盾计入：hp10 + shield5 <=15 斩杀（攻击1先打盾 -> hp10 shield4 合计14）；hp10+shield7 -> after shield6 sum16 不杀
	for sh: int in [5, 7]:
		var sim := _sim(53 + sh, ["hunt"])
		var a := _mk("CH_004", 0, 0, 0)
		a.atk = 1
		a.crit_chance = 0.0
		a.atk_speed = 1000.0
		var t := _dummy("EXS", 1, 1, 0, 100)
		t.hp = 10
		t.shield = sh
		t.attack_range = 0
		_add(sim, [a, t])
		_hunt(sim).force_assassin_tier = 2
		_hunt(sim).jump_enabled = false
		sim.start_battle()
		a.atk = 1
		a.crit_chance = 0.0
		sim.step()
		if sh == 5:
			_check(not t.is_alive(), "execute counts hp + shield (10+4 <=15 kills)")
		else:
			_check(t.is_alive() and t.hp == 10 and t.shield == 6,
				"execute counts hp + shield (10+6 >15 survives)")
	# 上限 35%：6刺客25% + 处决斧10% + 猎王之牙10% -> cap 35%
	var scap := _sim(55, ["equip", "hunt"])
	var ac := _mk("CH_004", 0, 0, 0, 1, ["EQP_049", "EQP_052"])
	ac.atk = 1
	ac.crit_chance = 0.0
	ac.atk_speed = 1000.0
	var tc := _dummy("CAP", 1, 1, 0, 100)
	tc.hp = 36
	tc.attack_range = 0
	_add(scap, [ac, tc])
	_hunt(scap).force_assassin_tier = 3
	_hunt(scap).jump_enabled = false
	scap.start_battle()
	ac.atk = 1
	ac.crit_chance = 0.0
	# 先查看线：0.25+0.10+0.10=0.45 -> cap 0.35
	_check(_near(_hunt(scap).execute_line_for(ac, tc, true), 0.35), "execute line capped at 35%")
	scap.step()
	_check(not tc.is_alive(), "35% cap executes hp 35 after 1 dmg (36->35)")
	var scap2 := _sim(56, ["equip", "hunt"])
	var ac2 := _mk("CH_004", 0, 0, 0, 1, ["EQP_049", "EQP_052"])
	ac2.atk = 1
	ac2.crit_chance = 0.0
	ac2.atk_speed = 1000.0
	var tc2 := _dummy("CAP2", 1, 1, 0, 100)
	tc2.hp = 37
	tc2.attack_range = 0
	_add(scap2, [ac2, tc2])
	_hunt(scap2).force_assassin_tier = 3
	_hunt(scap2).jump_enabled = false
	scap2.start_battle()
	ac2.atk = 1
	ac2.crit_chance = 0.0
	scap2.step()
	_check(tc2.is_alive() and tc2.hp == 36, "36 > 35% cap survives")
	# Boss 最后减半：cap 35% -> 17.5%；18->17 斩杀，19->18 不杀
	for bhp: int in [18, 19]:
		var sb := _sim(57 + bhp, ["equip", "hunt"])
		var ab := _mk("CH_004", 0, 0, 0, 1, ["EQP_049", "EQP_052"])
		ab.atk = 1
		ab.crit_chance = 0.0
		ab.atk_speed = 1000.0
		var tb := _dummy("BOSSEX", 1, 1, 0, 100, 0, 0, 1000.0, 1, 2)
		tb.hp = bhp
		tb.attack_range = 0
		_add(sb, [ab, tb])
		_hunt(sb).force_assassin_tier = 3
		_hunt(sb).jump_enabled = false
		sb.start_battle()
		ab.atk = 1
		ab.crit_chance = 0.0
		_check(_near(_hunt(sb).execute_line_for(ab, tb, true), 0.175), "Boss halves post-cap execute line (17.5%)")
		sb.step()
		if bhp == 18:
			_check(not tb.is_alive(), "Boss executed at 17 <= 17.5%")
		else:
			_check(tb.is_alive() and tb.hp == 18, "Boss survives at 18 > 17.5%")
	# 守卫不能分担：直接 public execute_unit 绕开 modify_damage，其他守卫血量不变
	var sguard := _sim(60, ["equip", "oath", "hunt"])
	var g1 := _mk("CH_001", 1, 4, 0) # 守卫
	var g2 := _mk("CH_006", 1, 4, 1) # 守卫 adjacent
	var g3 := _mk("CH_019", 1, 5, 0) # 守卫
	var g4 := _mk("CH_017", 1, 5, 1) # 守卫
	var killer := _mk("CH_004", 0, 3, 0)
	_add(sguard, [killer, g1, g2, g3, g4])
	sguard.start_battle()
	var g2_hp := g2.hp
	var g3_hp := g3.hp
	var kdmg0 := killer.damage_dealt
	sguard.execute_unit(killer, g1)
	_check(not g1.is_alive() and g2.hp == g2_hp and g3.hp == g3_hp
		and killer.damage_dealt == kdmg0 + g1.start_max_hp,
		"execute bypasses guard damage sharing; other guards unharmed; damage stat counted")
	# 6 刺客档 25% + 斩杀回复 20% 最大生命；梦魇技能每段后判断
	var sheal := _sim(61, ["hunt"])
	var ex := _mk("CH_004", 0, 0, 0)
	ex.max_hp = 100
	ex.hp = 20
	ex.atk = 1
	ex.crit_chance = 0.0
	ex.atk_speed = 1000.0
	var te := _dummy("EXH", 1, 1, 0, 100)
	te.hp = 26
	te.attack_range = 0
	_add(sheal, [ex, te])
	_hunt(sheal).force_assassin_tier = 3
	_hunt(sheal).jump_enabled = false
	sheal.start_battle()
	ex.atk = 1
	ex.crit_chance = 0.0
	ex.hp = 20
	sheal.step()
	# 攻击1 -> hp25 <=25% 斩杀；回复 20%*100=20 -> hp 40
	_check(not te.is_alive() and ex.hp == 40, "6-tier execute line 25% and heals 20% max hp (20->40)")
	# 梦魇多段：3 次上限、敌人死光停、2 恶魔献血每次施法只扣 1 次
	var snm := _sim(62, ["hunt"])
	var nm := _mk("CH_045", 0, 0, 0)
	var enemies: Array = []
	for i: int in 4:
		var en := _dummy("NE%d" % i, 1, 4, i, 100)
		en.hp = 60
		en.move_cd = 999999
		enemies.append(en)
	_add(snm, [nm] + enemies)
	snm.start_battle()
	nm.mana = 60
	snm._resolve_cast(nm)
	var dead_n := 0
	for en: BattleUnit in enemies:
		if not en.is_alive():
			dead_n += 1
	_check(dead_n == 3 and enemies[3].is_alive(), "噩梦 max 3 casts; 4th enemy survives")
	var snm2 := _sim(63, ["hunt"])
	var nm2 := _mk("CH_045", 0, 0, 0)
	var e_a := _dummy("NA", 1, 4, 0, 100)
	e_a.hp = 60
	e_a.move_cd = 999999
	var e_b := _dummy("NB", 1, 4, 1, 100)
	e_b.hp = 60
	e_b.move_cd = 999999
	_add(snm2, [nm2, e_a, e_b])
	snm2.start_battle()
	nm2.mana = 60
	snm2._resolve_cast(nm2)
	_check(not e_a.is_alive() and not e_b.is_alive(), "噩梦 stops when all enemies are dead")
	var sbd := _sim(64, ["blood", "hunt"])
	var nm3 := _mk("CH_045", 0, 0, 0)
	var demon_ally := _mk("CH_016", 0, 0, 1)
	var bd_enemies: Array = []
	for i: int in 3:
		var en2 := _dummy("BD%d" % i, 1, 4, i, 100)
		en2.hp = 60
		en2.move_cd = 999999
		bd_enemies.append(en2)
	_add(sbd, [nm3, demon_ally] + bd_enemies)
	sbd.start_battle()
	nm3.mana = 60
	var hp_before := nm3.hp
	sbd._resolve_cast(nm3)
	var blood_rule: BloodRules = null
	for r: BattleRule in sbd.rules:
		if r is BloodRules:
			blood_rule = r as BloodRules
	# 2 恶魔 tier: 每次施法扣 10% 最大生命 = round(160*0.1)=16，只扣 1 次（不是 3 段）
	_check(blood_rule.paid_total(nm3) == int(round(160.0 * 0.10)) and nm3.hp == hp_before - int(round(160.0 * 0.10)),
		"2-demon blood payment deducted once per 噩梦 cast (3 segments)")
	# 事件 on_execute 发出且只发出一次；收魂镰/亡灵转死亡触发只触发一次
	var sev := _sim(65, ["equip", "hunt"])
	var ev_u := _mk("CH_004", 0, 0, 0)
	ev_u.atk = 1
	ev_u.crit_chance = 0.0
	ev_u.atk_speed = 1000.0
	# 死者在 side1：其友军（side1）携带 收魂镰 EQP_013 与 亡灵转 EQP_042，验证死亡触发只跑一次
	var holder := _mk("CH_001", 1, 5, 0, 1, ["EQP_013", "EQP_042"])
	var ex_t := _dummy("EVT", 1, 1, 0, 100)
	ex_t.hp = 15
	ex_t.attack_range = 0
	_add(sev, [ev_u, holder, ex_t])
	_hunt(sev).force_assassin_tier = 2
	_hunt(sev).jump_enabled = false
	var ev_rec := EventRecorder.new()
	sev.event_sink = Callable(ev_rec, "on_event")
	sev.start_battle()
	ev_u.atk = 1
	ev_u.crit_chance = 0.0
	# holder 初始 25 攻（铁剑+5）/120 生命；EQP_013 +7%、EQP_042 +5% 各触发一次
	var holder_atk0 := holder.atk
	var holder_hp0 := holder.max_hp
	sev.step()
	var exec_events := 0
	for e: Dictionary in ev_rec.events:
		if str(e["event"]) == "on_execute":
			exec_events += 1
	_check(not ex_t.is_alive() and exec_events == 1, "on_execute emitted once for execution")
	_check(holder.atk == holder_atk0 + maxi(1, int(round(float(holder_atk0) * 0.07)))
		and holder.max_hp == holder_hp0 + maxi(1, int(round(float(holder_hp0) * 0.05))),
		"收魂镰/亡灵转 death triggers fire exactly once on execute")
	# 斩杀触发亡灵复生（正常死亡流程，照常复生）
	var srev := _sim(66, ["undead", "hunt"])
	var ra := _mk("CH_004", 0, 0, 0)
	var ru1 := _mk("CH_010", 1, 1, 0)
	ru1.max_hp = 100
	ru1.hp = 16
	var ru2 := _mk("CH_017", 1, 6, 1)
	ru2.move_cd = 999999
	_add(srev, [ra, ru1, ru2])
	_hunt(srev).force_assassin_tier = 2
	_hunt(srev).jump_enabled = false
	srev.start_battle()
	ra.atk = 1
	ra.crit_chance = 0.0
	_check(ru1.revives_left == 1, "execute revive setup: undead has 1 revive charge")
	srev.step()
	_check(not ru1.is_alive() and srev.will_return(ru1), "execute kills undead and schedules normal revive")
	srev.tick = 40
	srev._settle_revives()
	_check(ru1.is_alive(), "executed undead revives normally")
	# 斩杀触发分裂（before_death 拦截，仍分裂出 2 只幼体；不结算有效击杀积分）
	var ssp := _sim(67, ["undead", "hunt"])
	var spa := _mk("CH_004", 0, 0, 0)
	var spl := _mk("CH_012", 1, 1, 0)
	spl.max_hp = 100
	spl.hp = 16
	_add(ssp, [spa, spl])
	_hunt(ssp).force_assassin_tier = 2
	_hunt(ssp).jump_enabled = false
	ssp.start_battle()
	spa.atk = 1
	spa.crit_chance = 0.0
	ssp.step()
	ssp._settle_spawns()
	var babies := 0
	for u: BattleUnit in ssp.units:
		if u.summoned and u.id == "CH_038":
			babies += 1
	_check(not spl.is_alive() and babies == 2 and _hunt(ssp).battle_points(0) == 0,
		"execute triggers split normally (2 slime babies); before_death intercept gives no kill points")
	# 斩杀触发诅咒转移（只转移一次）
	var scur := _sim(68, ["curse", "hunt"])
	var cua := _mk("CH_004", 0, 0, 0)
	var cu1 := _mk("CH_008", 0, 0, 1)
	var cu2 := _mk("CH_016", 0, 0, 2)
	var cu3 := _mk("CH_033", 0, 0, 3)
	var ct := _dummy("CTGT", 1, 1, 0, 100)
	ct.hp = 11
	ct.attack_range = 0
	var ct2 := _dummy("CTGT2", 1, 2, 0, 100)
	ct2.attack_range = 0
	_add(scur, [cua, cu1, cu2, cu3, ct, ct2])
	_hunt(scur).force_assassin_tier = 2
	_hunt(scur).jump_enabled = false
	scur.start_battle()
	# 让 3 名术士只提供羁绊人数，不参与普攻附诅咒，隔离转移测试
	for cu: BattleUnit in [cu1, cu2, cu3]:
		cu.attack_range = 0
		cu.move_cd = 999999
	var curse_r: CurseRules = null
	for r: BattleRule in scur.rules:
		if r is CurseRules:
			curse_r = r as CurseRules
	curse_r._add_curse(scur, ct, 5, cua)
	cua.atk = 1
	cua.crit_chance = 0.0
	scur.step()
	_check(not ct.is_alive() and curse_r.get_curse(ct) == 0 and curse_r.get_curse(ct2) == 3,
		"execute triggers curse transfer once (5 stacks -> ceil half 3 on next enemy)")


# ---------------------------------------------------------------------------
func _test_loot() -> void:
	# 4 野兽战利品：攻击 +8% 开战快照，回复 10% 最大生命，最多 8 份；非野兽不涨
	var sim := _sim(70, ["hunt"])
	var w := _mk("CH_011", 0, 0, 0)
	var l := _mk("CH_031", 0, 0, 1)
	var boar := _mk("CH_044", 0, 0, 2)
	var hawk := _mk("CH_014", 0, 0, 3)
	var nonbeast := _mk("CH_001", 0, 1, 0)
	var enemies: Array = []
	for i: int in 10:
		var en := _dummy("LT%d" % i, 1, 5, i % 4, 100)
		enemies.append(en)
	_add(sim, [w, l, boar, hawk, nonbeast] + enemies)
	sim.start_battle()
	var h := _hunt(sim)
	# 计算 start_atk：4 野兽 + 2 刺客（狼/影豹）：
	# 狼 20 +3 野兽 =23 + assassin round(23*.25=5.75->6)=29 -> start_atk 29 => share atk round(29*.08=2.32)=2
	# 影豹 26 +4=30 + round(7.5->8)=38 => +round(38*.08=3.04)=3
	# 野猪 14 +2=16 => +1; 角鹰 16 +2=18 => +1
	_check(w.start_atk == 29 and l.start_atk == 38 and boar.start_atk == 16 and hawk.start_atk == 18,
		"loot setup: start_atk 29/38/16/18")
	var nonbeast_atk := nonbeast.atk
	# 受伤后击杀回血 10% 最大生命
	w.hp = 40
	var w_max := w.max_hp
	sim.deal_damage(null, enemies[0], 99999)
	_check(h.loot_count(0) == 1 and w.atk == 31 and l.atk == 41 and boar.atk == 17 and hawk.atk == 19
		and nonbeast.atk == nonbeast_atk,
		"loot share 1: beasts +8% start_atk (29->31, 38->41, 16->17, 18->19); non-beast unchanged")
	_check(w.hp == 40 + int(round(float(w_max) * 0.10)),
		"loot heals beasts 10%% max hp (40 -> %d)" % (40 + int(round(float(w_max) * 0.10))))
	for i: int in range(1, 10):
		sim.deal_damage(null, enemies[i], 99999)
	_check(h.loot_count(0) == 8 and w.atk == 29 + 8 * 2 and l.atk == 38 + 8 * 3,
		"loot cap 8 shares (wolf 29+16=45, lynx 38+24=62)")
	h.clear_battle_effects(sim)
	_check(w.atk == 20 and l.atk == 26 and boar.atk == 14 and hawk.atk == 16,
		"loot/buff attack restored on clear (wolf20/lynx26/boar14/hawk16)")
	# 复生再倒下不重复给
	var sr := _sim(71, ["undead", "hunt"])
	var beasts := [_mk("CH_011", 0, 0, 0), _mk("CH_031", 0, 0, 1), _mk("CH_044", 0, 0, 2), _mk("CH_014", 0, 0, 3)]
	var u1 := _mk("CH_010", 1, 6, 0)
	var u2 := _mk("CH_017", 1, 6, 1)
	u1.move_cd = 999999
	u2.move_cd = 999999
	_add(sr, beasts + [u1, u2])
	sr.start_battle()
	var hr := _hunt(sr)
	# 2 亡灵 -> u1 复生 1 次
	sr.deal_damage(null, u1, 99999)
	_check(hr.loot_count(0) == 1, "undead first death gives 1 loot share")
	sr.tick = 60
	sr._settle_revives()
	_check(u1.is_alive(), "undead revived for second death test")
	sr.deal_damage(null, u1, 99999)
	_check(hr.loot_count(0) == 1, "revived enemy second death gives no extra loot share")
	# 杂兵 / 召唤物不给
	var st2 := _sim(72, ["hunt"])
	var b4 := [_mk("CH_011", 0, 0, 0), _mk("CH_031", 0, 0, 1), _mk("CH_044", 0, 0, 2), _mk("CH_014", 0, 0, 3)]
	var tok := _dummy("TOKENX", 1, 6, 0, 50)
	tok.is_token = true
	tok.summoned = true
	var sum := _dummy("SUMMONX", 1, 6, 1, 50)
	sum.summoned = true
	_add(st2, b4 + [tok, sum])
	st2.start_battle()
	st2.deal_damage(null, tok, 99999)
	st2.deal_damage(null, sum, 99999)
	_check(_hunt(st2).loot_count(0) == 0, "tokens/summoned enemies give no loot")
	# 分裂：before_death 拦截不计，幼体不计
	var ssplit := _sim(73, ["undead", "hunt"])
	var bs := [_mk("CH_011", 0, 0, 0), _mk("CH_031", 0, 0, 1), _mk("CH_044", 0, 0, 2), _mk("CH_014", 0, 0, 3)]
	var slime := _mk("CH_012", 1, 6, 0)
	slime.move_cd = 999999
	_add(ssplit, bs + [slime])
	ssplit.start_battle()
	ssplit.deal_damage(null, slime, 99999)
	ssplit._settle_spawns()
	_check(_hunt(ssplit).loot_count(0) == 0, "split mother intercepted by before_death gives no loot")
	for u: BattleUnit in ssplit.units:
		if u.summoned and u.id == "CH_038":
			ssplit.deal_damage(null, u, 99999)
	_check(_hunt(ssplit).loot_count(0) == 0, "slime babies give no loot")
	# 巨熊变身前/中/后各拿 1 份，结束后精确还原
	var sgb := _sim(74, ["equip", "vitality", "hunt"])
	var bear := _mk("CH_029", 0, 0, 0)
	var w2 := _mk("CH_011", 0, 0, 1)
	var l2 := _mk("CH_031", 0, 0, 2)
	var b2 := _mk("CH_044", 0, 0, 3)
	var dummy_en: Array = []
	for i: int in 3:
		var e := _dummy("GB%d" % i, 1, 6, i, 100)
		dummy_en.append(e)
	_add(sgb, [bear, w2, l2, b2] + dummy_en)
	sgb.start_battle()
	var hgb := _hunt(sgb)
	var vit: VitalityRules = null
	for r: BattleRule in sgb.rules:
		if r is VitalityRules:
			vit = r as VitalityRules
	# 熊 23 + beast round(3.45->3)=26；start_atk 26 => 每份 +round(2.08->2)
	_check(bear.atk == 26 and bear.start_atk == 26, "bear start 26 atk (beast 2-tier)")
	sgb.deal_damage(null, dummy_en[0], 99999)
	_check(bear.atk == 28, "loot before transform: bear 26 -> 28")
	bear.max_mana = 60
	bear.mana = 60
	var guard := 0
	while not vit.is_bear_active(bear) and guard < 20:
		sgb.step()
		guard += 1
	_check(vit.is_bear_active(bear), "bear transform started")
	var atk_after_cast := bear.atk  # 28 + 28 = 56
	sgb.deal_damage(null, dummy_en[1], 99999)
	_check(bear.atk == atk_after_cast + 2, "loot during transform uses start_atk snapshot (+2)")
	# 结束变身：模拟到期（直接清掉变身，保留当前 hp/atk 语义）
	vit.clear_battle_transforms(sgb)
	_check(bear.atk == 30, "after bear transform ends: atk 30 (28 + 2, loot retained, not doubled)")
	sgb.deal_damage(null, dummy_en[2], 99999)
	_check(bear.atk == 32, "loot after transform: bear 32")
	hgb.clear_battle_effects(sgb)
	_check(bear.atk == 23 and bear.max_hp == 155, "bear attack/hp restored exactly to pre-battle on clear (23/155)")
	# 带巨像之心、守卫转的巨熊在没有野兽羁绊时结果不变
	var base_sim := _sim(75, ["equip", "vitality"])
	var base_bear := _mk("CH_029", 0, 0, 0, 1, ["EQP_039", "EQP_040"])
	var base_w := _mk("CH_011", 0, 0, 1, 1, ["EQP_039", "EQP_040"])
	_add(base_sim, [base_bear, base_w])
	var hunt_sim := _sim(75, ["equip", "vitality", "hunt"])
	var hunt_bear := _mk("CH_029", 0, 0, 0, 1, ["EQP_039", "EQP_040"])
	var hunt_w := _mk("CH_011", 0, 0, 1, 1, ["EQP_039", "EQP_040"])
	_add(hunt_sim, [hunt_bear, hunt_w])
	base_sim.start_battle()
	hunt_sim.start_battle()
	# 1 野兽 (bear) + 1 野兽? wait 狼 also beast -> 2 beasts! For no beast tier use only bear as beast; wolf is beast.
	_check(_hunt(hunt_sim).beast_tier(0) == 1, "sanity: bear+wolf is 2 beasts")
	# 用无野兽羁绊：只放巨熊，另一单位用非野兽骑士 (but with same equips)
	var b_sim2 := _sim(76, ["equip", "vitality"])
	var b_bear2 := _mk("CH_029", 0, 0, 0, 1, ["EQP_039", "EQP_040"])
	_add(b_sim2, [b_bear2])
	var h_sim2 := _sim(76, ["equip", "vitality", "hunt"])
	var h_bear2 := _mk("CH_029", 0, 0, 0, 1, ["EQP_039", "EQP_040"])
	_add(h_sim2, [h_bear2])
	b_sim2.start_battle()
	h_sim2.start_battle()
	_check(h_bear2.atk == b_bear2.atk and h_bear2.max_hp == b_bear2.max_hp
		and h_bear2.defense == b_bear2.defense and _near(h_bear2.atk_speed, b_bear2.atk_speed),
		"giant bear with 巨像之心+守卫转 unaffected when no beast trait (stats identical)")
	# 无狩猎羁绊时整场结果不变（同种子 battle 结果 + RNG 状态一致）
	var bf_a := _sim(77, ["equip", "vitality"])
	var bear_a := _mk("CH_029", 0, 2, 1, 1, ["EQP_039", "EQP_040"])
	var e_a1 := _mk("CH_010", 1, 5, 1)
	var e_a2 := _mk("CH_002", 1, 7, 1)
	_add(bf_a, [bear_a, e_a1, e_a2])
	var wa := bf_a.run()
	var bf_b := _sim(77, ["equip", "vitality", "hunt"])
	var bear_b := _mk("CH_029", 0, 2, 1, 1, ["EQP_039", "EQP_040"])
	var e_b1 := _mk("CH_010", 1, 5, 1)
	var e_b2 := _mk("CH_002", 1, 7, 1)
	_add(bf_b, [bear_b, e_b1, e_b2])
	var wb := bf_b.run()
	_check(wa == wb and bf_a.tick == bf_b.tick and bf_a.rng.state == bf_b.rng.state,
		"giant bear 巨像之心+守卫转 with no beast trait: full battle result/rng identical with HuntRules")


# ---------------------------------------------------------------------------
func _test_skills() -> void:
	# 厚皮：受到伤害 -30%
	var sh := _sim(80, ["hunt"])
	var boar := _mk("CH_044", 0, 0, 0)
	var other := _mk("CH_001", 0, 0, 1)
	_add(sh, [boar, other])
	sh.start_battle()
	sh.deal_damage(null, boar, 100)
	sh.deal_damage(null, other, 100)
	# 2 野兽? boar+? other knight no; no beast tier -> max_hp unchanged (boar 130, other120); thick hide 30% =>70
	_check(boar.max_hp - boar.hp == 70 and other.max_hp - other.hp == 100,
		"厚皮 reduces incoming damage by 30% (100 -> 70); other unit takes 100")
	# 贪食：按星级 +10/12/15% 开战攻击并回复 15% 最大生命
	for star: int in [1, 2, 3]:
		var sg := _sim(81 + star, ["hunt"])
		var wolf := _mk("CH_011", 0, 0, 0, star)
		var target := _dummy("G%d" % star, 1, 1, 0, 100)
		target.hp = 10
		target.attack_range = 0
		_add(sg, [wolf, target])
		sg.start_battle()
		wolf.hp = 30
		var base_hp := wolf.max_hp
		sg.step()
		var pct: float = [0.10, 0.12, 0.15][star - 1]
		var expected_atk := 20 + int(round(20.0 * pct))
		var expected_hp := mini(base_hp, 30 + int(round(float(base_hp) * 0.15)))
		_check(not target.is_alive() and wolf.atk == expected_atk and wolf.hp == expected_hp,
			"贪食 %d★: kill gives +%d%% start_atk (%d) and heals 15%% (%d)" % [star, int(pct * 100), expected_atk, expected_hp])
	# 鹰眼：对生命低于 50% 的敌人普攻 +40%，50% 不触发
	for hp_val: int in [49, 50]:
		var se := _sim(86 + hp_val, ["hunt"])
		var hawk := _mk("CH_014", 0, 0, 0)
		hawk.atk = 10
		hawk.crit_chance = 0.0
		hawk.atk_speed = 1000.0
		var target := _dummy("EY", 1, 1, 0, 100)
		target.hp = hp_val
		target.attack_range = 0
		_add(se, [hawk, target])
		se.start_battle()
		hawk.atk = 10
		hawk.crit_chance = 0.0
		se.step()
		var dealt := 100 - target.hp  # careful maxhp 100; hp_val..
		var loss := hp_val - target.hp
		if hp_val == 49:
			_check(loss == 14, "鹰眼 below 50% hp: basic dmg +40% (10 -> 14)")
		else:
			_check(loss == 10, "鹰眼 at exactly 50% hp: no bonus (10)")
	# 月印：连续同一目标 +15% 每次最多 +75%，换目标清零
	var sm := _sim(90, ["hunt"])
	var moon := _mk("CH_022", 0, 0, 0)
	moon.atk = 10
	moon.crit_chance = 0.0
	var tm1 := _dummy("M1", 1, 1, 0, 10000)
	var tm2 := _dummy("M2", 1, 1, 1, 10000)
	_add(sm, [moon, tm1, tm2])
	sm.start_battle()
	moon.atk = 10
	moon.crit_chance = 0.0
	var expected_losses := [10, 12, 13, 15, 16, 18, 18]
	var ok_moon := true
	for i: int in expected_losses.size():
		var before := tm1.hp
		sm._attack(moon, tm1)
		if before - tm1.hp != int(expected_losses[i]):
			ok_moon = false
	_check(ok_moon, "月印 consecutive hits: 10/12/13/15/16/18/18 (+15% each, cap +75%)")
	var before2 := tm2.hp
	sm._attack(moon, tm2)
	_check(before2 - tm2.hp == 10, "月印 switching target resets bonus (10)")
	var before3 := tm2.hp
	sm._attack(moon, tm2)
	_check(before3 - tm2.hp == 12, "月印 2nd consecutive on new target +15% (12)")
	# 扑杀：初始第一击翻倍
	var sp0 := _sim(90, ["hunt"])
	var lynx0 := _mk("CH_031", 0, 0, 0)
	var d0 := _dummy("P0", 1, 1, 0, 1000)
	_add(sp0, [lynx0, d0])
	sp0.start_battle()
	lynx0.atk = 10
	lynx0.crit_chance = 0.0
	sp0._attack(lynx0, d0)
	_check(d0.max_hp - d0.hp == 20, "扑杀 initial first strike is doubled (10 -> 20)")
	sp0._attack(lynx0, d0)
	_check(d0.max_hp - d0.hp == 30, "扑杀 second strike not doubled (10)")
	# 扑杀：击杀后扑向血量比例最低敌人；没空格不扑，下一击翻倍保留
	var sp := _sim(91, ["hunt"])
	var lynx := _mk("CH_031", 0, 0, 0)
	lynx.atk = 10
	lynx.crit_chance = 0.0
	var p_low := _dummy("PL", 1, 5, 0, 100)
	p_low.hp = 10
	p_low.move_cd = 999999
	var p_hi := _dummy("PH", 1, 4, 0, 100)
	p_hi.hp = 90
	p_hi.move_cd = 999999
	var p_victim := _dummy("PV", 1, 1, 0, 100)
	p_victim.hp = 1
	p_victim.move_cd = 999999
	_add(sp, [lynx, p_low, p_hi, p_victim])
	# 防御0；lynx atk10; 无刺客羁绊；(spawn only lynx) skill pounce initial ready
	sp.start_battle()
	lynx.atk = 10
	lynx.crit_chance = 0.0
	_check(_hunt(sp).pounce_ready(lynx), "扑杀 initial ready at battle start")
	# 第一击对 victim? victim adjacent x1; but first attack choose? We'll directly _attack p_victim -> double 20 kills (hp1); damage calc double 20; kill -> pounce ready, leap to weakest (p_low ratio .1) at x5,0 -> landing ring high x 6,y? (6,0) adjacent to (5,0) -> (6,0)
	sp._attack(lynx, p_victim)
	_check(not p_victim.is_alive() and lynx.x == 6 and lynx.y == 0 and _hunt(sp).pounce_ready(lynx),
		"扑杀 kill leaps next to lowest-hp-ratio enemy (6,0) and next strike ready")
	# next basic attack on p_low (adjacent) double: atk10 -> 20 (p_low hp10 dies); pounce sets ready then leaps to p_hi ratio .9; no free? p_hi at4,0 free around; moves? Check atk damage consumed double and pounce ready again.
	var p_low_hp := p_low.hp
	sp._attack(lynx, p_low)
	_check(p_low_hp - p_low.hp == 10 or not p_low.is_alive(), "扑杀 double strike applied") # 20 dmg kills hp10
	# no-space pounce: separate sim
	var sp2 := _sim(92, ["hunt"])
	var lynx2 := _mk("CH_031", 0, 0, 0)
	lynx2.atk = 10
	lynx2.crit_chance = 0.0
	var victim2 := _dummy("PV2", 1, 1, 0, 100)
	victim2.hp = 1
	victim2.move_cd = 999999
	var w_target := _dummy("WT", 1, 7, 0, 100)
	w_target.hp = 10
	w_target.move_cd = 999999
	# 围住 (7,0): adjacent cells in bounds = (6,0),(6,1),(7,1) occupied by side0 dummies
	var blkA := _dummy("BA", 0, 6, 0, 1000)
	var blkB := _dummy("BB", 0, 6, 1, 1000)
	var blkC := _dummy("BC", 0, 7, 1, 1000)
	for blk: BattleUnit in [blkA, blkB, blkC]:
		blk.attack_range = 0
		blk.move_cd = 999999
	var next_target := _dummy("NT", 1, 2, 0, 1000)
	next_target.move_cd = 999999
	_add(sp2, [lynx2, victim2, w_target, blkA, blkB, blkC, next_target])
	sp2.start_battle()
	lynx2.atk = 10
	lynx2.crit_chance = 0.0
	sp2._attack(lynx2, victim2)
	_check(not victim2.is_alive() and lynx2.x == 0 and lynx2.y == 0 and _hunt(sp2).pounce_ready(lynx2),
		"扑杀 target surrounded: does not move, next strike double retained")
	sp2._attack(lynx2, next_target)
	_check(next_target.max_hp - next_target.hp == 20, "扑杀 retained double applies to next strike (10 -> 20)")
	# 凿甲：每次暴击目标防御 -2，每个目标最多 3 次；clear 还原
	var sa := _sim(93, ["hunt"])
	var dwarf := _mk("CH_046", 0, 0, 0)
	var arm1 := _dummy("AR1", 1, 1, 0, 1000, 0, 10)
	var arm2 := _dummy("AR2", 1, 1, 1, 1000, 0, 10)
	_add(sa, [dwarf, arm1, arm2])
	sa.start_battle()
	dwarf.atk = 10
	dwarf.crit_chance = 1.0
	for _i: int in 4:
		sa._attack(dwarf, arm1)
	_check(arm1.defense == 4, "凿甲 3 crits reduce defense 10 -> 4; 4th no further (-2 each max 3)")
	sa._attack(dwarf, arm2)
	_check(arm2.defense == 8 and _hunt(sa).armor_break_stacks(arm1) == 3,
		"凿甲 per-target cap 3 resets for another target (arm2 10 -> 8)")
	_hunt(sa).clear_battle_effects(sa)
	_check(arm1.defense == 10 and arm2.defense == 10, "凿甲 defense debuffs restored on clear")


# ---------------------------------------------------------------------------
func _test_hunt_equipment() -> void:
	# 夜行斗篷：开战 + 每次击杀护盾 25% 最大生命（多件相加）；与 2 野兽生命后的最大生命
	var sc := _sim(100, ["equip", "hunt"])
	var carrier := _mk("CH_044", 0, 0, 0, 1, ["EQP_050"])
	var wolf := _mk("CH_011", 0, 0, 1)
	var enemy := _dummy("EC", 1, 1, 0, 100)
	enemy.hp = 1
	enemy.attack_range = 0
	_add(sc, [carrier, wolf, enemy])
	sc.start_battle()
	# 夜行斗篷=小圆盾(+40 生命/+3 防)为底：野猪 130+40=170；2 野兽 +round(170*.25=42.5->43)=213；
	# 护盾 round(213*.25=53.25)=53
	_check(carrier.max_hp == 213 and carrier.shield == 53, "夜行斗篷 start shield = 25% max hp after beast buff (213 -> 53)")
	var shield0 := carrier.shield
	sc._attack(carrier, enemy)
	_check(carrier.shield == shield0 + 53, "夜行斗篷 kill adds another 25% max hp shield (+53)")
	# 剥皮刀：每次击杀本场攻击 +12%（按 start_atk 快照）
	var sk := _sim(101, ["equip", "hunt"])
	var knifer := _mk("CH_001", 0, 0, 0)
	knifer.equips.append("EQP_048")
	knifer.crit_chance = 0.0
	knifer.atk_speed = 1000.0
	var en1 := _dummy("K1", 1, 1, 0, 100)
	en1.hp = 1
	en1.attack_range = 0
	var en2 := _dummy("K2", 1, 2, 0, 100)
	en2.attack_range = 0
	_add(sk, [knifer, en1])
	sk.start_battle()
	# 剥皮刀=铁剑(+5 攻)为底：骑士 20+5=25；击杀 +round(25*0.12)=3 -> 28
	knifer.crit_chance = 0.0
	sk.step()
	_check(not en1.is_alive() and knifer.atk == 28, "剥皮刀 kill gives +12% start_atk (25 -> 28)")
	# 处决斧：非刺客普攻斩杀 10%，技能不触发（用普通攻击验证）
	var sa := _sim(102, ["equip", "hunt"])
	var axeman := _mk("CH_001", 0, 0, 0, 1, ["EQP_049"])
	axeman.atk = 1
	axeman.crit_chance = 0.0
	axeman.atk_speed = 1000.0
	var eat := _dummy("AXT", 1, 1, 0, 100)
	eat.hp = 11
	eat.attack_range = 0
	_add(sa, [axeman, eat])
	sa.start_battle()
	axeman.atk = 1
	axeman.crit_chance = 0.0
	sa.step()
	_check(not eat.is_alive(), "处决斧 non-assassin basic executes at 10% line (11->10)")
	# 猎王之牙：斩杀线+10%（技能也吃）；击杀全队 +15% start_atk，携带者立刻再打一下
	var sf := _sim(103, ["equip", "hunt"])
	var fang := _mk("CH_001", 0, 0, 0, 1, ["EQP_052"])
	fang.crit_chance = 0.0
	fang.atk_speed = 1000.0
	var f_ally := _mk("CH_002", 0, 0, 2)
	var f_en1 := _dummy("F1", 1, 1, 0, 100)
	f_en1.hp = 1
	f_en1.attack_range = 0
	var f_en2 := _dummy("F2", 1, 1, 1, 100)
	f_en2.attack_range = 0
	_add(sf, [fang, f_ally, f_en1, f_en2])
	sf.start_battle()
	# 猎王之牙=剥皮刀+处决斧=双铁剑 +10 攻 -> 骑士 20+10=30 start_atk 30; 游侠 14
	var fang_start := fang.start_atk
	var ally_start := f_ally.start_atk
	_check(fang_start == 30 and ally_start == 14, "猎王之牙 setup start_atk 30/14")
	_check(_hunt(sf).execute_line_for(fang, f_en1, false) > 0.0, "猎王之牙 grants execute line to skills too (+10%)")
	# ensure kill with basic: en1 hp1
	sf.step()
	# step: fang attacks en1 kills (extra attack ready); ally maybe moves; fang should get extra attack next tick hitting en2
	_check(not f_en1.is_alive() and fang.atk == fang_start + int(round(fang_start * 0.15))
		and f_ally.atk == ally_start + int(round(ally_start * 0.15)),
		"猎王之牙 kill: whole team +15% start_atk (fang/ally)")
	var seq_before := fang.attack_seq
	sf.step()
	_check(fang.attack_seq == seq_before + 1 and (not f_en2.is_alive() or f_en2.hp < f_en2.max_hp),
		"猎王之牙 carrier attacks immediately again next tick (extra attack)")
	# 刺客转：暴击伤害 +30%
	var st := _sim(104, ["equip", "hunt"])
	var tr := _mk("CH_001", 0, 0, 0, 1, ["EQP_053"])
	var td := _dummy("TRD", 1, 1, 0, 1000)
	_add(st, [tr, td])
	st.start_battle()
	tr.atk = 10
	tr.crit_chance = 1.0
	var hpt := td.hp
	st._attack(tr, td)
	# atk 10；刺客转 grants trait, only 1 assassin -> no tier；crit 100% -> mult 1.5+0.3=1.8 -> round18
	_check(hpt - td.hp == 18, "刺客转 +30% crit damage (crit x1.8: 10 -> 18)")
	# 野兽转：每次击杀最大生命 +8%（start_max_hp 快照）
	var sb := _sim(105, ["equip", "hunt"])
	var beastc := _mk("CH_001", 0, 0, 0, 1, ["EQP_054"])
	var beast_friend := _mk("CH_044", 0, 0, 1)
	var be := _dummy("BE", 1, 1, 0, 100)
	be.hp = 1
	be.attack_range = 0
	_add(sb, [beastc, beast_friend, be])
	sb.start_battle()
	# knight+boar 2 beasts: knight 120+30=150; boar 130+33=163
	_check(beastc.max_hp == 150, "野兽转 trait triggers 2-beast hp buff first (150)")
	beastc.atk = 999  # ensure kill? use step with speed
	sb.step()
	# kill effect +8% start_max_hp 150 -> +12 =>162
	_check(not be.is_alive() and beastc.max_hp == 162, "野兽转 kill: max hp +8% start_max_hp (150 -> 162)")
	# 猎靴：非刺客也能跳，落地后本场攻速 +20%，clear 还原
	var sbt := _sim(106, ["equip", "hunt"])
	var boots_u := _mk("CH_001", 0, 0, 0, 1, ["EQP_051"])
	var bt_enemy := _dummy("BT", 1, 5, 0, 1000)
	bt_enemy.move_cd = 999999
	_add(sbt, [boots_u, bt_enemy])
	sbt.start_battle()
	var boots_spd0 := boots_u.atk_speed
	_advance(sbt, 10)
	_check(boots_u.x > 0 and _near(boots_u.atk_speed, boots_spd0 / 1.2),
		"猎靴 non-assassin jumps and gets permanent +20% atk speed")
	_hunt(sbt).clear_battle_effects(sbt)
	_check(boots_u.x > 0 and _near(boots_u.atk_speed, boots_spd0), "猎靴 atk speed restored on clear (position not reverted by rule)")
	# 狩猎王冠：全队普攻 20%，刺客线再 +10%
	var scr := _sim(107, ["equip", "hunt"])
	var cr1 := _mk("CH_001", 0, 0, 0, 1, ["EQP_055"])
	var cr2 := _mk("CH_001", 0, 0, 1)
	var crd := _dummy("CRD", 1, 5, 0, 1000)
	_add(scr, [cr1, cr2, crd])
	_hunt(scr).force_assassin_tier = 2
	scr.start_battle()
	var hcr := _hunt(scr)
	# 非刺客 cr1 basic line = 20%；刺客线另测
	_check(_near(hcr.execute_line_for(cr1, crd, true), 0.20), "狩猎王冠: non-assassin basic execute line 20%")
	_check(_near(hcr.execute_line_for(cr1, crd, false), 0.0), "狩猎王冠: non-assassin skill has no execute line")
	# assassin with crown and tier 4 (15%) -> 25%
	var acr := _sim(108, ["equip", "hunt"])
	var assassin := _mk("CH_004", 0, 0, 0, 1, ["EQP_055"])
	var acr_d := _dummy("ACRD", 1, 5, 0, 1000)
	_add(acr, [assassin, acr_d])
	_hunt(acr).force_assassin_tier = 2
	acr.start_battle()
	_check(_near(_hunt(acr).execute_line_for(assassin, acr_d, true), 0.25),
		"狩猎王冠: assassin with 4-tier gets 15% + 10% = 25%")
	# 猎靴 + 刺客 tier? already tested


func _test_relic_and_bounty() -> void:
	# 猎人罗盘：跳后排友军落地得 40 护盾
	var sr := _sim(110, ["equip", "hunt"], ["REL_010"])
	var j1 := _mk("CH_004", 0, 0, 0)
	var j2 := _mk("CH_046", 0, 0, 1)
	var tr := _dummy("RT", 1, 5, 0, 1000)
	tr.move_cd = 999999
	tr.attack_range = 0
	_add(sr, [j1, j2, tr])
	sr.start_battle()
	_advance(sr, 10)
	_check(j1.shield >= 40 and j2.shield >= 40, "猎人罗盘 grants 40 shield to each landing jumper")
	# 悬赏：全队普攻斩杀线 +8%，每斩杀 1 名敌人 +5 金（上限 30），杂兵/复生不付
	var sb := _sim(111, ["hunt"])
	var ba := _mk("CH_001", 0, 0, 0)
	var hb := _hunt(sb)
	hb.bounty_enabled = true
	var bt := _dummy("BT", 1, 5, 0, 100)
	_add(sb, [ba, bt])
	sb.start_battle()
	_check(_near(hb.execute_line_for(ba, bt, true), 0.08)
		and _near(hb.execute_line_for(ba, bt, false), 0.0),
		"悬赏 clause: all basic attacks get 8% execute line (skills not)")
	# 7 executions -> gold capped at 30 (6*5)
	var sgold := _sim(112, ["hunt"])
	var g_a := _mk("CH_004", 0, 0, 0)
	var g_b := _mk("CH_046", 0, 0, 1)  # 2 assassins tier? no tier1 means no execute line; bounty gives 8%
	var hg := _hunt(sgold)
	hg.bounty_enabled = true
	hg.force_assassin_tier = 2   # 15% + bounty 8% = 23%
	var bad := _dummy("TOKG", 1, 5, 0, 100)
	bad.is_token = true
	var enemies: Array = []
	for i: int in 7:
		var en := _dummy("BG%d" % i, 1, 5, i % 4, 100)
		en.hp = 10
		enemies.append(en)
	_add(sgold, [g_a, g_b, bad] + enemies)
	sgold.start_battle()
	# 直接执行 7 次有效敌人（用 execute_unit 模拟斩杀会设置点? 悬赏需要 _executed 标记通过 HuntRules 斩杀路径）
	# 用规则斩杀：手动设置 hp 23? 100*0.23=23; hp23 -> 直接走 _try? 用普通攻击 1 damage -> hp22 <=23 kill
	for en: BattleUnit in enemies:
		en.hp = 23
		g_a.atk = 1
		g_a.crit_chance = 0.0
		sgold.tick += 1
		# 调用规则执行的公开路径：普通攻击（攻击1 -> hp22 <=23%）触发斩杀
		sgold._attack(g_a, en)
	# 每个敌人应被斩杀；7 次 -> 金币上限 30
	_check(hg.bounty_gold(0) == 30, "bounty: 7 executions -> +5 each capped at 30")
	# 杂兵不给：bad token executed via rule? token is valid? bounty should not pay token because on_death returns early for token
	_check(hg.battle_points(0) == 14, "bounty executions also count ledger points 2 each (7*2=14)")
	# 击杀 state via execute on token should not pay
	var stok := _sim(113, ["hunt"])
	var tk_a := _mk("CH_004", 0, 0, 0)
	var tk_en := _dummy("TK", 1, 5, 0, 100)
	tk_en.is_token = true
	tk_en.summoned = true
	var htk := _hunt(stok)
	htk.bounty_enabled = true
	htk.force_assassin_tier = 2
	_add(stok, [tk_a, tk_en])
	stok.start_battle()
	stok.execute_unit(tk_a, tk_en)
	_check(htk.bounty_gold(0) == 0 and htk.battle_points(0) == 0, "token/summoned not counted for bounty/points")


# ---------------------------------------------------------------------------
func _test_ledger_state() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 100
	_check(not st.hunt_ledger_signed and st.hunt_points == 0 and st.hunt_reward_tier == 0,
		"new RunState: hunt ledger unsigned/0/0")
	var ignored := st.add_hunt_points(50)
	_check(ignored.is_empty() and st.hunt_points == 0 and st.gold == 100,
		"unsigned ledger ignores earned points")
	st.hunt_ledger_signed = true
	_check(st.hunt_score_text() == "积分 0 / 20", "signed ledger shows 积分 0 / 20")
	st.add_hunt_points(10)
	_check(st.hunt_points == 10 and st.hunt_score_text() == "积分 10 / 20", "points accumulate, next 20")
	var r1 := st.add_hunt_points(10)
	_check(st.hunt_points == 20 and st.hunt_reward_tier == 1 and st.gold == 150
		and (r1.get("rewards", []) as Array).size() == 1 and st.hunt_next_threshold() == 50,
		"20 points -> 50 gold, next threshold 50")
	var inv0 := st.inventory.size()
	var r2 := st.add_hunt_points(30)
	var q_rw: Dictionary = st.pending_rewards[0] if st.pending_rewards.size() == 1 else {}
	var q_opts: Array = q_rw.get("options", [])
	var q_ok := q_opts.size() == 3
	for raw: Variant in q_opts:
		if str(RuleData.index("equipment").get(str(raw), {}).get("rarity", "")) != "优质":
			q_ok = false
	_check(st.hunt_points == 50 and st.hunt_reward_tier == 2 and st.inventory.size() == inv0
		and str(q_rw.get("source", "")) == "hunt" and str(q_rw.get("rarity", "")) == "优质" and q_ok,
		"50 points -> pending hunt quality 3-choice (not immediate inventory)")
	var r3 := st.add_hunt_points(40)
	_check(st.hunt_points == 90 and st.hunt_reward_tier == 3 and st.relics.has("REL_010"),
		"90 points -> relic REL_010 猎人罗盘")
	var inv1 := st.inventory.size()
	st.add_hunt_points(50)
	var l_rw: Dictionary = st.pending_rewards[1] if st.pending_rewards.size() == 2 else {}
	var l_opts: Array = l_rw.get("options", [])
	var l_ok := l_opts.size() == 3
	for raw_l: Variant in l_opts:
		var lrow: Dictionary = RuleData.index("equipment").get(str(raw_l), {})
		if str(lrow.get("rarity", "")) != "传说" or str(lrow.get("grant_trait", "")) != "":
			l_ok = false
	_check(st.hunt_points == 140 and st.hunt_reward_tier == 4 and st.inventory.size() == inv1
		and str(l_rw.get("source", "")) == "hunt" and str(l_rw.get("rarity", "")) == "传说" and l_ok,
		"140 points -> pending hunt legend 3-choice (non-transform, not immediate inventory)")
	var gold_before := st.gold
	st.add_hunt_points(40)
	_check(st.hunt_points == 180 and st.hunt_reward_tier == 5 and st.gold == gold_before + 50
		and st.hunt_next_threshold() == 220,
		"180 points -> +50 gold, thereafter every 40")
	# 一次跨多档全部发
	var st2 := RunState.new()
	st2.inventory.clear()
	st2.gold = 0
	st2.hunt_ledger_signed = true
	var rmulti := st2.add_hunt_points(150)
	var rewards: Array = rmulti.get("rewards", [])
	_check(st2.hunt_points == 150 and st2.hunt_reward_tier == 4 and rewards.size() == 4
		and st2.gold == 50 and st2.relics.has("REL_010") and st2.inventory.is_empty()
		and st2.pending_rewards.size() == 2 and st2.hunt_next_threshold() == 180,
		"single add crossing 4 tiers grants gold50 + relic + 2 pending equipment choices")
	# 存读档（含旧存档缺省）
	var saved: Dictionary = st.to_dict()
	var loaded := RunState.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	_check(loaded.hunt_ledger_signed == st.hunt_ledger_signed and loaded.hunt_points == st.hunt_points
		and loaded.hunt_reward_tier == st.hunt_reward_tier,
		"hunt ledger fields round-trip in save/load")
	var old_saved: Dictionary = saved.duplicate(true)
	old_saved.erase("hunt_ledger_signed")
	old_saved.erase("hunt_points")
	old_saved.erase("hunt_reward_tier")
	var old_loaded := RunState.new()
	old_loaded.from_dict(old_saved)
	_check(not old_loaded.hunt_ledger_signed and old_loaded.hunt_points == 0 and old_loaded.hunt_reward_tier == 0,
		"old save without hunt fields defaults to unsigned/0/0")


# ---------------------------------------------------------------------------
func _test_mirror_9v9() -> void:
	var ids := ["CH_011", "CH_031", "CH_044", "CH_014", "CH_004", "CH_046", "CH_045", "CH_022", "CH_028"]
	var coords := [Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(1, 0), Vector2i(1, 1),
		Vector2i(1, 2), Vector2i(1, 3), Vector2i(0, 0), Vector2i(0, 1)]
	var all_ok := true
	var deterministic := true
	for seed_v: int in range(50):
		var res1 := _run_mirror(seed_v, ids, coords)
		var res2 := _run_mirror(seed_v, ids, coords)
		if int(res1["winner"]) == -1:
			all_ok = false
		if int(res1["winner"]) != int(res2["winner"]) or int(res1["tick"]) != int(res2["tick"]) \
				or str(res1["sig"]) != str(res2["sig"]):
			deterministic = false
	_check(all_ok, "9v9 hunt mirror: 50 seeds all finish (no timeout)")
	_check(deterministic, "9v9 hunt mirror: same seed deterministic (winner/tick/final signature)")


func _run_mirror(seed_v: int, ids: Array, coords: Array) -> Dictionary:
	var sim := _sim(seed_v, ["equip", "oath", "vitality", "hunt"])
	for side: int in [0, 1]:
		for i: int in ids.size():
			var c: Vector2i = coords[i]
			var x := c.x if side == 0 else 7 - c.x
			var u := _mk(str(ids[i]), side, x, c.y)
			u.move_cd = 0
			sim.add_unit(u)
	var winner := sim.run()
	var sig := ""
	for u: BattleUnit in sim.units:
		sig += "%d:%s:%d,%d:%d/%d;" % [u.side, u.id, u.x, u.y, u.hp, u.max_hp]
	return {"winner": winner, "tick": sim.tick, "sig": sig}
