# -*- coding: utf-8 -*-
## 装备系统单测：穿脱、限制、锻造、合并、出售、存档（阶段一）。
## godot --headless --path . -s res://scripts/dev/test_equipment.gd
extends SceneTree

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _u(id: String, side: int = 0) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	if row.is_empty():
		var u := BattleUnit.new(id, side)
		u.max_hp = 100
		u.hp = 100
		return u
	return BattleUnit.from_row(row, side, 0, 0)


func _basic_ids() -> Array[String]:
	var out: Array[String] = []
	for row: Variant in RuleData.table("equipment"):
		if row is Dictionary and str((row as Dictionary).get("rarity", "")) == "基础":
			out.append(str((row as Dictionary).get("id", "")))
	return out


func _mk(id: String, side: int = 0, x: int = 0, y: int = 0, equips: Array = []) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var u := BattleUnit.from_row(row, side, x, y)
	u.id = id
	u.x = x
	u.y = y
	u.equips.clear()
	for eq: String in equips:
		u.equips.append(eq)
	return u


func _initialize() -> void:
	_test_inventory_and_equip()
	_test_limits()
	_test_transform_limits()
	_test_transform_synergy()
	_test_human_same_name_transform()
	_test_oath_same_name_guard_transform()
	_test_undead_same_name_transform()
	_test_merge_transform_equips()
	_test_forge_options()
	_test_forge_quality()
	_test_forge_legend()
	_test_forge_mythic()
	_test_rewards()
	_test_merge_and_sell_logic()
	_test_save_load()
	await _test_scene_merge_sell()
	print("equipment: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_inventory_and_equip() -> void:
	var st := RunState.new()
	var basics := _basic_ids()
	_check(st.inventory.size() == 1 and basics.has(st.inventory[0]) and st.relics.is_empty() and st.abyss_cores == 0,
		"new run starts with 1 random basic equipment, empty relics/cores")
	st.inventory.clear()
	var u := _u("CH_010")
	var board := [u]
	st.inventory.append("EQP_001")
	_check(st.can_equip(u, "EQP_001", board) == "", "can_equip basic returns empty")
	_check(st.equip(u, "EQP_001", board) and u.equips.size() == 1 and u.equips[0] == "EQP_001",
		"equip moves item from inventory to unit")
	_check(st.inventory.is_empty(), "equip removes item from inventory")
	_check(not st.equip(u, "EQP_001", board), "equip fails when not in inventory")
	st.inventory.append("EQP_002")
	st.inventory.append("EQP_003")
	st.inventory.append("EQP_004")
	_check(st.equip(u, "EQP_002", board) and st.equip(u, "EQP_003", board) and u.equips.size() == 3,
		"equip fills 3 slots")
	var reason := st.can_equip(u, "EQP_004", board)
	_check(reason != "" and not st.equip(u, "EQP_004", board) and st.inventory.has("EQP_004"),
		"4th slot rejected with reason, inventory untouched")
	_check(st.unequip(u, "EQP_002") and u.equips.size() == 2 and st.inventory.has("EQP_002"),
		"unequip returns item to inventory")
	_check(st.equip(u, "EQP_004", board) and u.equips.size() == 3, "equip works after freeing a slot")
	_check(not st.unequip(u, "EQP_002"), "unequip missing item fails")


func _test_limits() -> void:
	var st := RunState.new()
	st.inventory.clear()
	# 传说每人最多 1 件
	var pal := _u("CH_006") # 人族，非亡灵
	st.inventory.append("EQP_037")
	_check(st.equip(pal, "EQP_037", [pal]), "first legend equips")
	st.inventory.append("EQP_042")
	var r_legend := st.can_equip(pal, "EQP_042", [pal])
	_check(r_legend != "" and not st.equip(pal, "EQP_042", [pal]) and st.inventory.has("EQP_042"),
		"legendary limit: 1 per unit")
	# 亡灵转：亡灵不能装；同种不可重复；每队最多 1 件
	var undead := _u("CH_010")
	var r_undead := st.can_equip(undead, "EQP_042", [undead])
	_check(r_undead != "" and not st.equip(undead, "EQP_042", [undead]),
		"亡灵转: undead cannot equip")
	var p2 := _u("CH_006")
	_check(st.can_equip(p2, "EQP_042", [p2]) == "" and st.equip(p2, "EQP_042", [p2]),
		"亡灵转: non-undead can equip")
	var r_dup := st.can_equip(p2, "EQP_042", [p2])
	_check(r_dup != "", "亡灵转: same transform cannot repeat")
	# 转职不限制每队同种件数：不同角色可各带 1 件（每名角色仍最多 1 件传说）
	var p3 := _u("CH_001")
	st.inventory.append("EQP_042")
	_check(st.can_equip(p3, "EQP_042", [p2, p3]) == "" and st.equip(p3, "EQP_042", [p2, p3]),
		"亡灵转: different characters can each carry one (no per-team limit)")
	# 神话每队最多 1 件
	var st2 := RunState.new()
	st2.inventory.clear()
	var m1 := _u("CH_001")
	st2.inventory.append("EQP_041")
	_check(st2.can_equip(m1, "EQP_041", [m1]) == "" and st2.equip(m1, "EQP_041", [m1]),
		"first mythic equips")
	var m2 := _u("CH_003")
	st2.inventory.append("EQP_041")
	var r_myth := st2.can_equip(m2, "EQP_041", [m1, m2])
	_check(r_myth != "" and not st2.equip(m2, "EQP_041", [m1, m2]) and st2.inventory.has("EQP_041"),
		"mythic limit: 1 per team")


func _test_transform_limits() -> void:
	var st := RunState.new()
	st.inventory.clear()
	var a := _mk("CH_019")  # 兽人 守卫
	var b := _mk("CH_029")  # 野兽 战士
	var c := _mk("CH_029")  # 与 b 同名
	st.inventory.append("EQP_043")
	st.inventory.append("EQP_043")
	st.inventory.append("EQP_043")
	_check(st.can_equip(a, "EQP_043", [a]) == "" and st.equip(a, "EQP_043", [a]),
		"human trans: first carrier equips")
	_check(st.can_equip(b, "EQP_043", [a, b]) == "" and st.equip(b, "EQP_043", [a, b]),
		"human trans: different character carries another copy (no per-team limit)")
	_check(st.can_equip(c, "EQP_043", [a, b, c]) == "" and st.equip(c, "EQP_043", [a, b, c]),
		"human trans: same-name character also carries its own copy")
	var dup_reason := st.can_equip(b, "EQP_043", [a, b, c])
	_check(dup_reason == "同一种转职装备不能重复携带" and not st.equip(b, "EQP_043", [a, b, c]),
		"human trans: same unit cannot carry duplicate transform")
	_check(st.can_equip(_mk("CH_001"), "EQP_043", []) != "", "human cannot equip human trans")
	_check(st.can_equip(_mk("CH_019"), "EQP_040", []) != "", "guard cannot equip guard trans")
	_check(st.can_equip(_mk("CH_010"), "EQP_042", []) != "", "undead cannot equip undead trans")
	_check(st.can_equip(_mk("CH_034"), "EQP_043", []) != "", "独立 class cannot equip human trans")
	_check(st.can_equip(_mk("CH_035"), "EQP_042", []) != "", "独立 class cannot equip undead trans")
	var legend_owner := _mk("CH_019", 0, 0, 0, ["EQP_037"])
	_check(st.can_equip(legend_owner, "EQP_042", [legend_owner]) != "",
		"legendary limit: 1 per unit still blocks transform on legend holder")
	var st_m := RunState.new()
	st_m.inventory.clear()
	var m1 := _mk("CH_019")
	var m2 := _mk("CH_029")
	st_m.inventory.append("EQP_041")
	st_m.inventory.append("EQP_041")
	_check(st_m.equip(m1, "EQP_041", [m1]) and st_m.can_equip(m2, "EQP_041", [m1, m2]) != "",
		"mythic limit: still 1 per team")


func _test_transform_synergy() -> void:
	var chars := RuleData.table("characters")
	# 同名 2 名巨熊战士各带人族转 + 1 名骑士：人族 +1 → 共 2 人
	var k := _mk("CH_001")
	var b1 := _mk("CH_029", 0, 1, 0, ["EQP_043"])
	var b2 := _mk("CH_029", 0, 2, 0, ["EQP_043"])
	var counts := SynergyCalculator.count_traits([k, b1, b2], chars)
	var human: Dictionary = (counts["race"] as Dictionary).get("人族", {})
	var ids: Array = human.get("ids", [])
	_check(int(human.get("count", 0)) == 2 and ids.size() == 2 and ids.count("CH_029") == 1,
		"same-name carriers: human count +1 only (knight + CH_029 pair = 2 humans)")
	# 不同名角色各带人族转：各 +1
	var o1 := _mk("CH_019", 0, 3, 0, ["EQP_043"])
	var o2 := _mk("CH_029", 0, 4, 0, ["EQP_043"])
	var counts2 := SynergyCalculator.count_traits([o1, o2], chars)
	var human2: Dictionary = (counts2["race"] as Dictionary).get("人族", {})
	_check(int(human2.get("count", 0)) == 2 and (human2.get("ids", []) as Array).size() == 2,
		"different-name carriers: each adds +1 human (count 2)")


func _test_human_same_name_transform() -> void:
	# 2 名同名巨熊战士各带人族转 + 4 名自然人族 = 5 人族（同名只 +1）
	# 5 人族：人族自己 ×2；人族转按战士职业给的“攻击 +2”只算 1 份 → ×2 = +4
	var sim := BattleSim.new(101)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.rules.append(EquipRules.new())
	var human := HumanRules.new()
	sim.rules.append(human)
	var k := _mk("CH_001", 0, 0, 0)
	var mg := _mk("CH_003", 0, 0, 1)
	var pal := _mk("CH_006", 0, 0, 2)
	var pr := _mk("CH_007", 0, 0, 3)
	var b1 := _mk("CH_029", 0, 1, 0, ["EQP_043"])
	var b2 := _mk("CH_029", 0, 1, 1, ["EQP_043"])
	for u: BattleUnit in [k, mg, pal, pr, b1, b2]:
		sim.add_unit(u)
	sim.start_battle()
	# 巨熊 155 hp / 23 atk / 8 def；5 人族 ×2：+30 hp、+4 atk、+3 def、+30% 技能伤害
	# 骑士 120+30=150；法师 90+30=120；圣骑士 180+30=210；牧师 85+30=115
	_check(b1.max_hp == 185 and b2.max_hp == 185 and k.max_hp == 150 and mg.max_hp == 120
		and pal.max_hp == 210 and pr.max_hp == 115,
		"same-name human trans: 5-human x2 applies to both CH_029 and all humans (185/185/150/120/210/115)")
	# v1.0 符文工坊：CH_029 巨熊职业改为重甲，人族转按职业给的特长变为“防御 +1.5”：
	# 圣骑士 def 1.5 + 重甲 def 1.5 = 3.0，5 人族 ×2 = +6 防御：巨熊 8+6=14、骑士 5+6=11、法师 2+6=8；
	# 同名两名巨熊的人族转只算 1 份特长（若算 2 份会再多 +3 防御）。攻击无职业特长：巨熊 23、骑士 20、法师 12。
	_check(b1.atk == 23 and b2.atk == 23 and k.atk == 20 and mg.atk == 12,
		"same-name human trans: no atk class talent under 重甲 -> bears 23, knight 20, mage 12")
	_check(b1.defense == 14 and b2.defense == 14 and k.defense == 11 and mg.defense == 8,
		"same-name human trans: paladin def + heavy-class def counted once each at x2 -> bears 14, knight 11, mage 8")
	_check(is_equal_approx(b1.skill_amp, 1.30) and is_equal_approx(b2.skill_amp, 1.30),
		"same-name human trans: mage skill_amp +30% applies to both bears")
	# 3 名自然人族 + 2 名带人族转的巨熊 = 4 人族（同名只 +1）→ 3 人族档 ×1.5，不是 5 人族 ×2
	var sim2 := BattleSim.new(102)
	sim2.resolver = EffectResolver.new(RuleData.table("effects"))
	sim2.rules.append(EquipRules.new())
	sim2.rules.append(HumanRules.new())
	var k2 := _mk("CH_001", 0, 0, 0)
	var mg2 := _mk("CH_003", 0, 0, 1)
	var pal2 := _mk("CH_006", 0, 0, 2)
	var s1 := _mk("CH_029", 0, 1, 0, ["EQP_043"])
	var s2 := _mk("CH_029", 0, 1, 1, ["EQP_043"])
	for u: BattleUnit in [k2, mg2, pal2, s1, s2]:
		sim2.add_unit(u)
	sim2.start_battle()
	# ×1.5：巨熊 155+floor(22.5)=177 hp，23 atk（CH_029 改重甲后无攻击特长）
	_check(s1.max_hp == 177 and s2.max_hp == 177 and s1.atk == 23 and s2.atk == 23,
		"same-name human trans: 3 humans + pair = 4 (tier2 x1.5 -> 177hp/23atk), not 5")


func _test_oath_same_name_guard_transform() -> void:
	# 2 名同名巨熊战士各带守卫转 + 2 名自然守卫：守卫 = 2+1 = 3（同名只 +1）→ 1 档，不是 4 守卫 2 档
	var sim := BattleSim.new(111)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.rules.append(EquipRules.new())
	var oath := OathRules.new()
	sim.rules.append(oath)
	var g1 := _mk("CH_019", 0, 0, 0)  # 兽人盾卫 135 hp
	var g2 := _mk("CH_017", 0, 0, 1)  # 守陵骷髅 125 hp
	var b1 := _mk("CH_029", 0, 1, 0, ["EQP_040"])
	var b2 := _mk("CH_029", 0, 1, 1, ["EQP_040"])
	for u: BattleUnit in [g1, g2, b1, b2]:
		sim.add_unit(u)
	sim.start_battle()
	_check(oath.guard_tier(0) == 1,
		"same-name guard trans: 2 natural + pair(+1) = 3 guards -> tier 1, not tier 2")
	# 2 守卫档守卫最大生命 +25%，两名同名携带者都吃到：
	# 巨熊 155+round(38.75)=194；兽人 135+round(33.75)=169；守陵 125+round(31.25)=156
	_check(b1.max_hp == 194 and b2.max_hp == 194 and g1.max_hp == 169 and g2.max_hp == 156,
		"same-name guard trans: both CH_029 carriers get +25% hp (194 each)")
	_check(oath.is_guard(b1) and oath.is_guard(b2),
		"same-name guard trans: both carriers count as guards")
	# 3 名自然守卫 + 2 名同名携带者 = 4 守卫（同名只 +1）→ 2 档，两名携带者都成誓言承载者
	var sim2 := BattleSim.new(112)
	sim2.resolver = EffectResolver.new(RuleData.table("effects"))
	sim2.rules.append(EquipRules.new())
	var oath2 := OathRules.new()
	sim2.rules.append(oath2)
	var n1 := _mk("CH_019", 0, 0, 0)
	var n2 := _mk("CH_017", 0, 0, 1)
	var n3 := _mk("CH_001", 0, 0, 2)
	var c1 := _mk("CH_029", 0, 1, 0, ["EQP_040"])
	var c2 := _mk("CH_029", 0, 1, 1, ["EQP_040"])
	for u: BattleUnit in [n1, n2, n3, c1, c2]:
		sim2.add_unit(u)
	sim2.start_battle()
	_check(oath2.guard_tier(0) == 2 and oath2.is_oath_bearer(c1) and oath2.is_oath_bearer(c2)
		and c1.max_hp == 194 and c2.max_hp == 194,
		"same-name guard trans: 3 natural + pair = 4 guards -> tier2, both carriers are oath bearers (194hp)")


func _test_undead_same_name_transform() -> void:
	# 2 名同名圣骑士各带亡灵转 + 2 名自然亡灵 = 3 亡灵（同名只 +1）→ 1 档（2 亡灵档）
	var sim := BattleSim.new(121)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.rules.append(EquipRules.new())
	var undead := UndeadRules.new()
	sim.rules.append(undead)
	var sk := _mk("CH_010", 0, 0, 0)
	var sl := _mk("CH_012", 0, 0, 1)
	var p1 := _mk("CH_006", 0, 1, 0, ["EQP_042"])
	var p2 := _mk("CH_006", 0, 1, 1, ["EQP_042"])
	var fodder := _mk("CH_011", 0, 2, 0)
	fodder.max_hp = 1
	fodder.hp = 1
	for u: BattleUnit in [sk, sl, p1, p2, fodder]:
		sim.add_unit(u)
	p1.max_hp = 200
	p1.hp = 200
	p2.max_hp = 200
	p2.hp = 200
	p1.atk = 100
	p2.atk = 100
	sim.start_battle()
	var counts := SynergyCalculator.count_traits([sk, sl, p1, p2], RuleData.table("characters"))
	var uc: Dictionary = (counts["race"] as Dictionary).get("亡灵", {})
	_check(int(uc.get("count", 0)) == 3, "same-name undead trans: 2 natural + pair(+1) = 3 undead, not 4")
	_check(p1.revives_left == 1 and p2.revives_left == 1,
		"same-name undead trans: both paladin carriers get 2-tier revive charge")
	sim.deal_damage(null, fodder, 9999)
	# 3 亡灵只到 1 档（4 亡灵才是 2 档）→ 不叠 4 档加攻；两名携带者各自吃亡灵转 +5% 最大生命
	_check(p1.atk == 100 and p2.atk == 100,
		"same-name undead trans: 4-tier atk buff not active (count 3 < 4)")
	_check(p1.max_hp == 210 and p2.max_hp == 210,
		"same-name undead trans: both carriers each gain +5% max hp on death (210)")
	# 3 名自然亡灵 + 2 名同名携带者 = 4 亡灵（同名只 +1）→ 2 档：友军阵亡后两名携带者都叠 +6% 攻击
	var sim2 := BattleSim.new(122)
	sim2.resolver = EffectResolver.new(RuleData.table("effects"))
	sim2.rules.append(EquipRules.new())
	sim2.rules.append(UndeadRules.new())
	var u1 := _mk("CH_010", 0, 0, 0)
	var u2 := _mk("CH_012", 0, 0, 1)
	var u3 := _mk("CH_017", 0, 0, 2)
	var q1 := _mk("CH_006", 0, 1, 0, ["EQP_042"])
	var q2 := _mk("CH_006", 0, 1, 1, ["EQP_042"])
	var fd2 := _mk("CH_011", 0, 2, 0)
	fd2.max_hp = 1
	fd2.hp = 1
	for u: BattleUnit in [u1, u2, u3, q1, q2, fd2]:
		sim2.add_unit(u)
	q1.atk = 100
	q2.atk = 100
	sim2.start_battle()
	sim2.deal_damage(null, fd2, 9999)
	_check(q1.atk == 106 and q2.atk == 106,
		"same-name undead trans: 3 natural + pair = 4 undead -> tier2, both carriers get +6% atk (106)")


func _test_merge_transform_equips() -> void:
	# 三合一携带多件转职：保留者按 can_equip 吸收，装不下的回背包，一件不丢
	var st := RunState.new()
	st.inventory.clear()
	var keep := _mk("CH_029")
	var d1 := _mk("CH_029", 0, 0, 0, ["EQP_043"])
	var d2 := _mk("CH_029", 0, 0, 0, ["EQP_040"])
	st.merge_unit_equips(keep, [d1, d2], [keep])
	_check(keep.equips.size() == 1 and keep.equips[0] == "EQP_043"
		and d1.equips.is_empty() and d2.equips.is_empty(),
		"merge equips: multiple transforms merge up to per-unit legend limit")
	_check(st.inventory.size() == 1 and st.inventory[0] == "EQP_040",
		"merge equips: extra transform returns to inventory (nothing lost)")
	var st2 := RunState.new()
	st2.inventory.clear()
	var keep2 := _mk("CH_019", 0, 0, 0, ["EQP_042"])
	var d3 := _mk("CH_019", 0, 0, 0, ["EQP_043"])
	var d4 := _mk("CH_029", 0, 0, 0, ["EQP_040"])
	st2.merge_unit_equips(keep2, [d3, d4], [keep2])
	_check(keep2.equips.size() == 1 and keep2.equips[0] == "EQP_042"
		and st2.inventory.size() == 2 and st2.inventory.has("EQP_043") and st2.inventory.has("EQP_040"),
		"merge equips: donor transforms return to inventory when keeper already has a legend")


func _test_forge_options() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 100
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_006")
	var op := st.pair_options("EQP_001", "EQP_006")
	var pool := GearRules.pair_pool("EQP_001", "EQP_006")
	var iron_ok := op.size() == 3 and st.can_refresh_pair("EQP_001", "EQP_006")
	for oid: String in op:
		if not pool.has(oid):
			iron_ok = false
	_check(iron_ok, "pair_options(EQP_001,EQP_006) returns 3 pool options and can refresh")
	var op_again := st.pair_options("EQP_006", "EQP_001")
	_check(op_again == op and st.forge_cache.has("EQP_001+EQP_006"),
		"pair_options keeps cached candidates and shares sorted key")
	var g := st.gold
	var refresh_msg := st.refresh_pair("EQP_001", "EQP_006")
	var refreshed := st.pair_options("EQP_001", "EQP_006")
	var refresh_ok := refresh_msg == "" and st.gold == g - Economy.GEAR_REFRESH_COST and refreshed.size() == 3
	for rid: String in refreshed:
		if not pool.has(rid):
			refresh_ok = false
	_check(refresh_ok, "refresh_pair costs 10 gold")
	var op_spear_pool := GearRules.pair_pool("EQP_001", "EQP_002")
	st.inventory.append("EQP_002")
	var op_spear := st.pair_options("EQP_002", "EQP_001")
	var spear_pool_ok := op_spear.size() == 3 and st.can_refresh_pair("EQP_001", "EQP_002")
	for sid: String in op_spear:
		if not op_spear_pool.has(sid):
			spear_pool_ok = false
	_check(spear_pool_ok, "pair_options(EQP_002,EQP_001) returns 3 pool options")
	st.gold = 5
	var g_low := st.gold
	var fail_msg := st.refresh_pair("EQP_001", "EQP_006")
	_check(fail_msg != "" and st.gold == g_low, "refresh fails without deducting when gold < 10")


func _test_forge_quality() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 100
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_006")
	var opts := st.pair_options("EQP_001", "EQP_006")
	var target := opts[0]
	var msg := st.forge_pair("EQP_001", "EQP_006", target)
	_check(msg == "" and st.gold == 60 and st.inventory == [target],
		"forge_pair: consumes 2 basics + 40 gold, adds chosen quality")
	# 失败不扣任何东西
	st.inventory.clear()
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_006")
	st.gold = 100
	var before_inv := st.inventory.duplicate()
	_check(st.forge_pair("EQP_001", "EQP_006", "EQP_038") != "" and st.gold == 100
		and st.inventory == before_inv, "forge_pair invalid option fails without deduction")
	st.gold = 39
	_check(st.forge_pair("EQP_001", "EQP_006", target) != "" and st.gold == 39
		and st.inventory == before_inv, "forge_pair insufficient gold fails without deduction")
	st.gold = 100
	st.inventory.clear()
	st.inventory.append("EQP_001")
	_check(st.forge_pair("EQP_001", "EQP_006", target) != "" and st.gold == 100
		and st.inventory == ["EQP_001"], "forge_pair missing material fails without deduction")


func _test_forge_legend() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 200
	st.inventory.append("EQP_014")
	st.inventory.append("EQP_015")
	var opts := st.pair_options("EQP_014", "EQP_015")
	var ok := st.forge_pair("EQP_014", "EQP_015", "EQP_037")
	_check(ok == "" and opts.has("EQP_037") and st.gold == 120 and st.inventory.size() == 1
		and st.inventory[0] == "EQP_037",
		"forge_pair: 2 qualities + 80 gold -> EQP_037 (order 1)")
	# 顺序无关
	var st_rev := RunState.new()
	st_rev.inventory.clear()
	st_rev.gold = 200
	st_rev.inventory.append("EQP_014")
	st_rev.inventory.append("EQP_015")
	_check(st_rev.forge_pair("EQP_015", "EQP_014", "EQP_037") == "" and st_rev.inventory.has("EQP_037"),
		"forge_pair recipe order independent")
	# 失败不扣
	st.inventory.clear()
	st.inventory.append("EQP_013")
	st.inventory.append("EQP_014")
	st.gold = 200
	var before := st.inventory.duplicate()
	_check(st.forge_pair("EQP_013", "EQP_014", "EQP_038") != "" and st.gold == 200
		and st.inventory == before, "forge_pair wrong school target fails without deduction")
	st.gold = 79
	st.inventory.clear()
	st.inventory.append("EQP_014")
	st.inventory.append("EQP_015")
	before = st.inventory.duplicate()
	_check(st.forge_pair("EQP_014", "EQP_015", "EQP_037") != "" and st.gold == 79
		and st.inventory == before, "forge_pair insufficient gold fails without deduction")


func _test_forge_mythic() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 200
	st.abyss_cores = 1
	st.inventory.append("EQP_037")
	var ok := st.forge_crown("EQP_037", "EQP_035")
	_check(ok == "" and st.gold == 80 and st.abyss_cores == 0 and st.inventory.size() == 1
		and st.inventory[0] == "EQP_035",
		"forge_crown: 1 legend + 1 abyss core + 120 gold -> EQP_035")
	st.inventory.clear()
	st.inventory.append("EQP_037")
	st.gold = 200
	st.abyss_cores = 1
	_check(st.forge_crown("EQP_037", "EQP_041") == "" and st.inventory == ["EQP_041"],
		"forge_crown can craft EQP_041")
	# 失败不扣
	st.inventory.clear()
	st.inventory.append("EQP_037")
	st.gold = 200
	st.abyss_cores = 0
	_check(st.forge_crown("EQP_037", "EQP_035") != "" and st.gold == 200 and st.inventory.size() == 1
		and st.inventory[0] == "EQP_037", "forge_crown without abyss core fails without deduction")
	st.abyss_cores = 1
	st.gold = 119
	_check(st.forge_crown("EQP_037", "EQP_035") != "" and st.gold == 119 and st.abyss_cores == 1
		and st.inventory.size() == 1, "forge_crown insufficient gold fails without deduction")
	st.gold = 200
	st.inventory.clear()
	st.inventory.append("EQP_014")
	_check(st.forge_crown("EQP_014", "EQP_035") != "" and st.gold == 200 and st.abyss_cores == 1
		and st.inventory == ["EQP_014"], "forge_crown non-legend material fails without deduction")
	st.inventory.clear()
	st.inventory.append("EQP_035")
	_check(st.forge_crown("EQP_035", "EQP_035") != "" and st.abyss_cores == 1
		and st.inventory == ["EQP_035"], "forge_crown mythic material fails without deduction")


func _test_rewards() -> void:
	var basics := _basic_ids()
	var st := RunState.new()
	st.inventory.clear()
	st.begin_battle()
	var r := st.settle_round(true, "battle")
	var reward := str(r.get("equip_reward", ""))
	_check(reward != "" and basics.has(reward) and st.inventory.size() == 1 and st.inventory[0] == reward,
		"battle win grants 1 random basic equip written to settle.equip_reward")
	var st_loss := RunState.new()
	st_loss.inventory.clear()
	st_loss.begin_battle()
	var r_loss := st_loss.settle_round(false, "battle")
	_check(str(r_loss.get("equip_reward", "x")) == "" and st_loss.inventory.is_empty(),
		"battle loss gives no equip reward")
	var st_event := RunState.new()
	st_event.inventory.clear()
	st_event.begin_battle()
	var r_event := st_event.settle_round(true, "event")
	_check(str(r_event.get("equip_reward", "x")) == "" and st_event.inventory.is_empty(),
		"event node win gives no battle equip reward")
	var st_boss := RunState.new()
	st_boss.inventory.clear()
	st_boss.begin_battle()
	var r_boss := st_boss.settle_round(true, "boss")
	_check(basics.has(str(r_boss.get("equip_reward", ""))) and st_boss.inventory.size() == 1,
		"boss win grants 1 random basic equip")
	# reset 清空并重新给开局装备
	st.inventory.clear()
	st.relics.append("REL_001")
	st.abyss_cores = 2
	st.forge_cache["EQP_001"] = ["EQP_013"]
	st.reset()
	_check(st.inventory.size() == 1 and basics.has(st.inventory[0]) and st.relics.is_empty()
		and st.abyss_cores == 0 and st.forge_cache.is_empty(),
		"reset clears inventory/relics/cores/forge cache and grants opening basic")


func _test_merge_and_sell_logic() -> void:
	var st := RunState.new()
	st.inventory.clear()
	var keep := _u("CH_006")
	keep.equips.append("EQP_001")
	var d1 := _u("CH_001")
	d1.equips.append("EQP_002")
	d1.equips.append("EQP_003")
	var d2 := _u("CH_001")
	d2.equips.append("EQP_004")
	st.merge_unit_equips(keep, [d1, d2], [keep])
	_check(keep.equips.size() == 3 and keep.equips[0] == "EQP_001" and keep.equips[1] == "EQP_002"
		and keep.equips[2] == "EQP_003", "merge equips: keep unit receives up to 3 slots")
	_check(d1.equips.is_empty() and d2.equips.is_empty(), "merge equips: donors cleared")
	_check(st.inventory.size() == 1 and st.inventory[0] == "EQP_004",
		"merge equips: overflow returns to inventory")
	# 限制冲突回背包（传说上限）
	var st2 := RunState.new()
	st2.inventory.clear()
	var keep2 := _u("CH_006")
	keep2.equips.append("EQP_037")
	var donor2 := _u("CH_001")
	donor2.equips.append("EQP_042")
	st2.merge_unit_equips(keep2, [donor2], [keep2])
	_check(keep2.equips.size() == 1 and keep2.equips[0] == "EQP_037"
		and st2.inventory.has("EQP_042") and donor2.equips.is_empty(),
		"merge equips: rule-violating equip returns to inventory")
	# 神话团队上限冲突
	var st3 := RunState.new()
	st3.inventory.clear()
	var keep3 := _u("CH_006")
	var other := _u("CH_003")
	other.equips.append("EQP_041")
	var donor3 := _u("CH_001")
	donor3.equips.append("EQP_041")
	st3.merge_unit_equips(keep3, [donor3], [keep3, other])
	_check(keep3.equips.is_empty() and st3.inventory.has("EQP_041"),
		"merge equips: team mythic limit returns equip to inventory")
	# 出售：装备回背包
	var st4 := RunState.new()
	st4.inventory.clear()
	var seller := _u("CH_010")
	seller.equips.append("EQP_001")
	seller.equips.append("EQP_002")
	st4.return_unit_equips(seller)
	_check(seller.equips.is_empty() and st4.inventory.size() == 2
		and st4.inventory.has("EQP_001") and st4.inventory.has("EQP_002"),
		"sell unit returns all equips to inventory")


func _test_save_load() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_013")
	st.inventory.append("EQP_001")
	st.relics.append("REL_001")
	st.abyss_cores = 2
	st.forge_cache["EQP_001+EQP_006"] = ["EQP_013"]
	var unit := _u("CH_010")
	unit.equips.append("EQP_001")
	unit.equips.append("EQP_013")
	st.put_bench(0, {"id": "CH_010", "tex_key": "skeleton", "name": "骷髅兵", "cost": 10, "unit": unit})
	var parsed: Variant = JSON.parse_string(JSON.stringify(st.to_dict()))
	_check(typeof(parsed) == TYPE_DICTIONARY, "RunState to_dict JSON-safe")
	var st2 := RunState.new()
	_check(st2.from_dict(parsed as Dictionary), "RunState from_dict")
	_check(st2.inventory.size() == 3 and st2.inventory[0] == "EQP_001" and st2.inventory[1] == "EQP_013"
		and st2.inventory[2] == "EQP_001", "inventory round-trip incl duplicates")
	_check(st2.relics.size() == 1 and st2.relics[0] == "REL_001" and st2.abyss_cores == 2,
		"relics/abyss_cores round-trip")
	_check(st2.forge_cache.has("EQP_001+EQP_006")
		and (st2.forge_cache["EQP_001+EQP_006"] as Array).size() == 1,
		"forge_cache round-trip")
	var u2: BattleUnit = st2.bench[0]["unit"]
	_check(u2 != null and u2.equips.size() == 2 and u2.equips[0] == "EQP_001" and u2.equips[1] == "EQP_013",
		"bench unit equips round-trip")
	# 旧存档缺字段兼容
	var old_dict: Dictionary = st.to_dict()
	old_dict.erase("inventory")
	old_dict.erase("relics")
	old_dict.erase("abyss_cores")
	old_dict.erase("forge_cache")
	var bench_arr: Array = old_dict["bench"]
	var entry: Dictionary = bench_arr[0]
	var old_unit: Dictionary = entry["unit"]
	for k: String in ["equips", "summoned", "skill_amp", "start_max_hp", "start_atk", "revives_left"]:
		old_unit.erase(k)
	entry["unit"] = old_unit
	bench_arr[0] = entry
	old_dict["bench"] = bench_arr
	var st_old := RunState.new()
	_check(st_old.from_dict(old_dict), "old save without new fields loads")
	_check(st_old.inventory.is_empty() and st_old.relics.is_empty() and st_old.abyss_cores == 0,
		"old save defaults inventory/relics/cores")
	var old_u: BattleUnit = st_old.bench[0]["unit"]
	_check(old_u != null and old_u.equips.is_empty() and not old_u.summoned
		and is_equal_approx(old_u.skill_amp, 1.0) and old_u.start_max_hp == 0
		and old_u.start_atk == 0 and old_u.revives_left == 0,
		"old save BattleUnit new fields default cleanly")
	var raw_u := BattleUnit.new("X", 0)
	raw_u.equips.append("EQP_001")
	raw_u.equips.append("EQP_002")
	raw_u.equips.append("EQP_003")
	raw_u.equips.append("EQP_004")
	var d := raw_u.to_dict()
	var back := BattleUnit.from_dict(d)
	_check(back.equips.size() == 3 and back.equips[2] == "EQP_003", "BattleUnit equips capped at 3 on load")


func _test_scene_merge_sell() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		_check(false, "battle_960 scene loads")
		return
	var scene: Node = packed.instantiate()
	scene.set("pause_sim", true)
	root.add_child(scene)
	for _i: int in 3:
		await process_frame
	var run: RunState = scene.get("_run")
	run.inventory.clear()
	var card: Dictionary = (scene.get("_card_by_id") as Dictionary)["CH_009"]
	var e0 := run.new_bench_entry(card)
	var e1 := run.new_bench_entry(card)
	var e2 := run.new_bench_entry(card)
	(e0["unit"] as BattleUnit).equips.append("EQP_001")
	(e0["unit"] as BattleUnit).equips.append("EQP_002")
	(e1["unit"] as BattleUnit).equips.append("EQP_003")
	(e2["unit"] as BattleUnit).equips.append("EQP_004")
	run.put_bench(0, e0)
	run.put_bench(1, e1)
	run.put_bench(2, e2)
	scene.call("_try_merge_all")
	var kept_entry: Variant = run.bench[0]
	var ok_merge := false
	if kept_entry != null:
		var kept: BattleUnit = kept_entry["unit"]
		ok_merge = kept.star == 2 and kept.equips.size() == 3 and kept.equips[0] == "EQP_001" \
			and kept.equips[1] == "EQP_002" and kept.equips[2] == "EQP_003"
	_check(ok_merge, "scene merge3: kept unit receives merged equips (up to 3)")
	_check(run.bench[1] == null and run.bench[2] == null and run.inventory.size() == 1
		and run.inventory[0] == "EQP_004", "scene merge3: overflow equip returns to inventory")
	# 出售备战席单位：装备回背包
	scene.call("_sell_bench", 0)
	_check(run.bench[0] == null and run.inventory.size() == 4 and run.inventory.has("EQP_001")
		and run.inventory.has("EQP_002") and run.inventory.has("EQP_003"),
		"scene sell bench unit returns equips to inventory")
	# 出售棋盘单位：装备回背包
	var board_unit: BattleUnit = scene.call("_add_char", "CH_009", "goblin", 6, 3, card["stats"])
	board_unit.equips.append("EQP_005")
	scene.call("_sell_board", board_unit)
	_check(run.inventory.has("EQP_005") and not (scene.get("_units") as Array).has(board_unit),
		"scene sell board unit returns equips to inventory")
	# 快照保留装备并在下一回合重建
	var snap_unit: BattleUnit = scene.call("_add_char", "CH_009", "goblin", 4, 0, card["stats"])
	snap_unit.equips.append("EQP_006")
	scene.call("_snapshot_player_board")
	var found_snap: Dictionary = {}
	for snap: Variant in (scene.get("_player_board") as Array):
		if snap is Dictionary and str((snap as Dictionary).get("id", "")) == "CH_009":
			found_snap = snap as Dictionary
	_check(not found_snap.is_empty() and found_snap.has("equips")
		and str((found_snap["equips"] as Array)[0]) == "EQP_006",
		"scene board snapshot stores equips")
	if not found_snap.is_empty():
		var before_count: int = (scene.get("_units") as Array).size()
		scene.call("_spawn_snapshot", found_snap)
		var spawned: BattleUnit = null
		for u: BattleUnit in (scene.get("_units") as Array):
			if u.id == "CH_009" and u.equips.has("EQP_006") and u != snap_unit:
				spawned = u
		_check((scene.get("_units") as Array).size() == before_count + 1 and spawned != null,
			"scene spawn snapshot restores equips")
	scene.queue_free()
	await process_frame
