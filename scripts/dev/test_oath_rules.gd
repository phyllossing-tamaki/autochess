# -*- coding: utf-8 -*-
## 守誓 v0.4 规则单测。
## godot --headless --path . -s res://scripts/dev/test_oath_rules.gd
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


func _mk(id: String, side: int, x: int = 0, y: int = 0, star: int = 1, equips: Array = []) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var u: BattleUnit
	if row.is_empty():
		u = BattleUnit.new(id, side)
		u.max_hp = 100
		u.hp = 100
		u.atk = 10
		u.defense = 0
		u.atk_speed = 10.0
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


func _dummy(side: int, x: int, y: int, hp: int = 100000, atk: int = 0) -> BattleUnit:
	var e := _mk("DUMMY", side, x, y)
	e.max_hp = hp
	e.hp = hp
	e.atk = atk
	e.defense = 0
	e.atk_speed = 1000.0
	e.attack_range = 1
	e.move_ticks = 999999
	e.max_mana = 0
	return e


func _new_sim(seed: int = 1, with_undead: bool = false, with_human: bool = false) -> Array:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.rules.append(EquipRules.new())
	if with_human:
		sim.rules.append(HumanRules.new())
	var oath := OathRules.new()
	sim.rules.append(oath)
	sim.rules.append(VitalityRules.new())
	if with_undead:
		sim.rules.append(UndeadRules.new())
	sim.rules.append(RelicRules.new())
	return [sim, oath]


func _four_guards(sim: BattleSim, seed_pos: bool = true) -> Array:
	var k := _mk("CH_001", 0, 0, 0)
	var p := _mk("CH_006", 0, 0, 1)
	var o := _mk("CH_019", 0, 0, 2)
	var s := _mk("CH_017", 0, 0, 3)
	sim.add_unit(k); sim.add_unit(p); sim.add_unit(o); sim.add_unit(s)
	return [k, p, o, s]


func _initialize() -> void:
	_test_tiers_and_guard_hp()
	_test_bearing_and_oath()
	_test_counter_radius_boots_war_cry()
	_test_equipment_and_crown()
	_test_relic_and_revive_split()
	_test_both_sides_and_smoke()
	print("oath rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_tiers_and_guard_hp() -> void:
	# 1 守卫：0 档无加成；2 守卫：+25%；4 守卫：同样 +25% + 承担和誓言
	var pair := _new_sim(11)
	var sim: BattleSim = pair[0]
	var oath: OathRules = pair[1]
	var orc := _mk("CH_019", 0, 2, 1)
	var mage := _mk("CH_003", 0, 3, 1)
	var enemy := _dummy(1, 5, 1)
	sim.add_unit(orc); sim.add_unit(mage); sim.add_unit(enemy)
	sim.start_battle()
	_check(oath.guard_tier(0) == 0 and orc.max_hp == 135 and oath.get_oath(orc) == 0,
		"1 guard: no tier, no hp bonus, no oath")
	sim.deal_damage(enemy, orc, 30)
	_check(orc.hp == 105 and oath.get_oath(orc) == 0 and oath.counter_count(orc) == 0,
		"1 guard: damage taken gives no oath")
	# 2 守卫档
	var pair2 := _new_sim(12)
	var sim2: BattleSim = pair2[0]
	var oath2: OathRules = pair2[1]
	var g1 := _mk("CH_019", 0, 2, 0)
	var g2 := _mk("CH_017", 0, 2, 2)
	var m2 := _mk("CH_003", 0, 2, 1)
	var en2 := _dummy(1, 5, 1)
	for u: BattleUnit in [g1, g2, m2, en2]:
		sim2.add_unit(u)
	sim2.start_battle()
	_check(oath2.guard_tier(0) == 1 and g1.max_hp == 169 and g2.max_hp == 156 and m2.max_hp == 90,
		"2 guards tier1: guards +25% max hp (135→169, 125→156), non-guard unchanged")
	# 4 守卫档
	var pair4 := _new_sim(13)
	var sim4: BattleSim = pair4[0]
	var oath4: OathRules = pair4[1]
	var guards := _four_guards(sim4)
	var en4 := _dummy(1, 2, 1)
	sim4.add_unit(en4)
	sim4.start_battle()
	# 4 守卫同 +25%：骑士 120→150，圣骑士 180→225，兽人盾卫 135+34=169，幽魂盾卫 125+31=156
	_check(oath4.guard_tier(0) == 2 and (guards[0] as BattleUnit).max_hp == 150
		and (guards[1] as BattleUnit).max_hp == 225 and (guards[2] as BattleUnit).max_hp == 169
		and (guards[3] as BattleUnit).max_hp == 156,
		"4 guards tier2: guards +25% max hp (same as 2-tier; 150/225/169/156)")
	# 开战自带承誓盾一半誓言
	var pair5 := _new_sim(14)
	var sim5: BattleSim = pair5[0]
	var oath5: OathRules = pair5[1]
	var k5 := _mk("CH_001", 0, 2, 0, 1, ["EQP_019"])
	var g5a := _mk("CH_006", 0, 0, 0)
	var g5b := _mk("CH_019", 0, 0, 1)
	var g5c := _mk("CH_017", 0, 0, 2)
	sim5.add_unit(k5); sim5.add_unit(g5a); sim5.add_unit(g5b); sim5.add_unit(g5c)
	sim5.start_battle()
	var line5 := int(ceil(float(k5.max_hp) * oath5.oath_line_pct))
	_check(oath5.get_oath(k5) == int(ceil(float(line5) * 0.5)),
		"EQP_019 承誓盾: starts with half oath line")


func _test_bearing_and_oath() -> void:
	var pair := _new_sim(21)
	var sim: BattleSim = pair[0]
	var oath: OathRules = pair[1]
	var k := _mk("CH_001", 0, 2, 0)
	var o := _mk("CH_019", 0, 2, 2)
	var p := _mk("CH_006", 0, 0, 0)
	var s := _mk("CH_017", 0, 0, 1)
	var mage := _mk("CH_003", 0, 2, 1)
	var enemy := _dummy(1, 5, 1)
	for u: BattleUnit in [k, o, p, s, mage, enemy]:
		sim.add_unit(u)
	sim.start_battle()
	# 两名守卫均摊 30%
	sim.deal_damage(enemy, mage, 100)
	_check(mage.hp == 90 - 70 and oath.get_oath(k) == 15 and oath.get_oath(o) == 15,
		"bearing: 2 coverers split 30% => 15 each, target takes 70")
	# 承担份不再转手：被承担的守卫不因别人再承担而少扣（骑士150、盾卫169）
	_check(k.hp == 150 - 15 and o.hp == 169 - 15, "bearing damage taken directly, no double bearing")
	# 护盾挡掉承担份不计入誓言：盾10 档10，剩5 扣血 → 骑士 135-5=130，誓言 15+5=20
	k.shield = 10
	sim.deal_damage(enemy, mage, 100)
	_check(k.shield == 0 and k.hp == 150 - 15 - 5 and oath.get_oath(k) == 15 + 5,
		"shield absorbing bearer share does not count into oath")
	# 自身受伤计誓，护盾吸收不计
	var o_shield_before := o.hp
	sim.deal_damage(enemy, k, 30)
	# o 在 (2,2)，k 在 (2,0) 距离 2，超过 1 格保护范围，不覆盖
	_check(k.hp == 150 - 15 - 5 - 30 and oath.get_oath(k) == 20 + 30,
		"own hp loss accumulates oath equally")
	# 护盾20挡掉20，只掉5血 → 骑士 100-5=95，誓言 50+5=55（低于门槛 60）
	k.shield = 20
	var oath_before := oath.get_oath(k)
	sim.deal_damage(enemy, k, 25)
	_check(k.hp == 95 and oath.get_oath(k) == oath_before + 5 and oath.counter_count(k) == 0,
		"shield absorbs 20, only 5 hp loss adds oath (55 < line 60)")
	# 持续伤害/直接改 hp 不计誓
	var oath_dot := oath.get_oath(o)
	o.hp -= 5
	_check(oath.get_oath(o) == oath_dot, "hp loss outside damage pipeline (DOT) adds no oath")
	_check(p.hp == 225 and s.hp == 156, "non-covering guards untouched")


func _test_counter_radius_boots_war_cry() -> void:
	# 4 守卫：誓言满 40% 反击 1 格内所有敌人，伤害为累计值 25%，2 格外不打
	var pair := _new_sim(31)
	var sim: BattleSim = pair[0]
	var oath: OathRules = pair[1]
	var pal := _mk("CH_006", 0, 2, 1)
	var k := _mk("CH_001", 0, 0, 0)
	var o := _mk("CH_019", 0, 0, 1)
	var s := _mk("CH_017", 0, 0, 2)
	var e1 := _dummy(1, 3, 1, 1000)   # 距 pal 1 格
	var e2 := _dummy(1, 4, 1, 1000)   # 距 pal 2 格
	var far := _dummy(1, 7, 0, 1000)
	for u: BattleUnit in [pal, k, o, s, e1, e2, far]:
		sim.add_unit(u)
	sim.start_battle()
	# pal +25% 生命 225，line ceil(90)=90；打 101 → 誓言 101 触发
	sim.deal_damage(e1, pal, 101)
	# 反击 25% → round(25.25)=25，只命中 1 格内 e1；2 格 e2 与远处不打
	_check(e1.hp == 1000 - 25 and e2.hp == 1000 and far.hp == 1000,
		"oath counter: 25% of 101 oath → 25 to 1-cell enemy, 2-cell/far untouched")
	_check(oath.get_oath(pal) == 0 and oath.counter_count(pal) == 1
		and oath.first_counter_tick(pal) == 0 and oath.counter_damage(pal) == 25,
		"counter clears oath and tracks count/tick/damage")
	# 赴誓靴：承担范围与反击范围各 +1
	var pair2 := _new_sim(32)
	var sim2: BattleSim = pair2[0]
	var oath2: OathRules = pair2[1]
	var pal2 := _mk("CH_006", 0, 2, 1, 1, ["EQP_021"])
	var k2 := _mk("CH_001", 0, 0, 0)
	var o2 := _mk("CH_019", 0, 0, 1)
	var s2 := _mk("CH_017", 0, 0, 2)
	var ally2 := _mk("CH_003", 0, 4, 1)  # 与 pal2 距离 2
	var e3 := _dummy(1, 4, 2, 1000)      # 与 pal2 距离 2（穿靴后可反击）
	var e4 := _dummy(1, 5, 1, 1000)      # 与 pal2 距离 3（仍打不到）
	for u: BattleUnit in [pal2, k2, o2, s2, ally2, e3, e4]:
		sim2.add_unit(u)
	sim2.start_battle()
	# 保护范围 2：pal2 承担 ally2 30% =30；目标剩 70，法师 90→20
	sim2.deal_damage(e3, ally2, 100)
	_check(oath2.get_oath(pal2) == 30 and ally2.hp == 20,
		"EQP_021 赴誓靴: protect range +1 (distance 2 ally covered, 30 oath)")
	# 反击半径 2：打出满誓（225×40%=90，已有30，再受60）→ 25%×90=round22.5=23
	var max_hp2 := pal2.max_hp
	var line2 := int(ceil(float(max_hp2) * oath2.oath_line_pct))
	var need := line2 - oath2.get_oath(pal2)
	sim2.deal_damage(e3, pal2, need)
	_check(e3.hp == 1000 - 23 and e4.hp == 1000,
		"EQP_021: counter radius +1 hits distance 2 enemy (23), distance 3 untouched")

	# 兽人盾卫战吼：星级永久生命 2/4/10、每场最多 5 次、嘲讽 2 秒
	for star: int in [1, 2, 3]:
		var pairw := _new_sim(33 + star)
		var simw: BattleSim = pairw[0]
		var ow: OathRules = pairw[1]
		var orc_w := _mk("CH_019", 0, 2, 1, star)
		var g1w := _mk("CH_001", 0, 0, 0)
		var g2w := _mk("CH_006", 0, 0, 1)
		var g3w := _mk("CH_017", 0, 0, 2)
		var close := _dummy(1, 4, 1, 1000)
		var outer := _dummy(1, 5, 1, 1000)
		for u: BattleUnit in [orc_w, g1w, g2w, g3w, close, outer]:
			simw.add_unit(u)
		simw.start_battle()
		var before_max := orc_w.max_hp
		var expect_gain: int = [2, 4, 10][star - 1]
		simw._resolve_cast(orc_w)
		_check(orc_w.max_hp == before_max + expect_gain and orc_w.perm_hp == expect_gain
			and ow.warcry_gain_total(orc_w) == expect_gain,
			"war cry %d★: permanent hp +%d and current max hp +%d" % [star, expect_gain, expect_gain])
		_check(close.taunt_target == orc_w and close.taunt_until == simw.tick + 20
			and outer.taunt_target == null,
			"war cry %d★: taunts enemies within 2 cells for 2s" % star)
		for i: int in 4:
			simw._resolve_cast(orc_w)
		var max_after5 := orc_w.max_hp
		simw._resolve_cast(orc_w)
		_check(ow.warcry_uses(orc_w) == 5 and orc_w.max_hp == max_after5
			and orc_w.perm_hp == expect_gain * 5,
			"war cry %d★: max 5 uses per battle" % star)


func _test_equipment_and_crown() -> void:
	# 不渝之誓：基础属性（小圆盾+铁剑）+ 每次反击回复 8% 最大生命
	var pair := _new_sim(41)
	var sim: BattleSim = pair[0]
	var oath: OathRules = pair[1]
	var pal := _mk("CH_006", 0, 2, 1, 1, ["EQP_038"])
	var k := _mk("CH_001", 0, 0, 0)
	var o := _mk("CH_019", 0, 0, 1)
	var s := _mk("CH_017", 0, 0, 2)
	var e := _dummy(1, 4, 1, 1000)
	for u: BattleUnit in [pal, k, o, s, e]:
		sim.add_unit(u)
	sim.start_battle()
	# 180 + 40 (圆盾) = 220；4 守卫 +25% → round55 → 275
	_check(pal.max_hp == 275 and pal.defense == 13 and pal.atk == 23,
		"EQP_038 不渝之誓: inherits 小圆盾+铁剑 stats then guard +25% hp (275)")
	# 门槛 ceil(275×40%)=110；反击后回复 8% 最大生命 round22=22：275-110+22=187
	var line := int(ceil(float(pal.max_hp) * oath.oath_line_pct))
	sim.deal_damage(e, pal, line)
	var hp_after_dmg := 275 - line
	var heal := int(round(float(pal.max_hp) * oath.legend_heal_pct))
	_check(pal.hp == hp_after_dmg + heal and pal.hp == 187,
		"EQP_038: heals 8% max hp after counter (187)")

	# 回誓剑 + 猎印：+15% 与 +10% 相加 = +25%（不叠乘）；e2 需在 1 格反击范围内
	var pair2 := _new_sim(42, false, true)
	var sim2: BattleSim = pair2[0]
	var oath2: OathRules = pair2[1]
	var pal2 := _mk("CH_006", 0, 2, 1, 1, ["EQP_020"])
	var k2 := _mk("CH_001", 0, 0, 0)
	var o2 := _mk("CH_019", 0, 0, 1)
	var s2 := _mk("CH_017", 0, 0, 2)
	var hunter := _mk("CH_040", 0, 1, 1)
	var e2 := _dummy(1, 3, 1, 5000)
	for u: BattleUnit in [pal2, k2, o2, s2, hunter, e2]:
		sim2.add_unit(u)
	sim2.start_battle()
	# 猎人标记 e2，再让 pal2 被 e2 打满誓（225×40%=90）反击命中 e2 标记回誓剑易伤
	var human2: HumanRules = null
	for r: BattleRule in sim2.rules:
		if r is HumanRules:
			human2 = r as HumanRules
	human2.after_attack(sim2, hunter, e2, 0)
	var line2 := int(ceil(float(pal2.max_hp) * oath2.oath_line_pct))
	sim2.deal_damage(e2, pal2, line2)
	# 此时 e2 有 猎印 +10% 与 回誓剑 +15%；队友打 100 → 125
	var before := e2.hp
	sim2.deal_damage(k2, e2, 100)
	_check(e2.hp == before - 125, "回誓剑 +15% and 猎印 +10% are additive (damage +25%)")
	# 单独 OathRules 时回誓剑仍可生效（+15%）；ea 在 1 格内
	var sim_alone := BattleSim.new(43)
	sim_alone.resolver = EffectResolver.new(RuleData.table("effects"))
	sim_alone.rules.append(EquipRules.new())
	var oa := OathRules.new()
	sim_alone.rules.append(oa)
	var pa := _mk("CH_006", 0, 2, 1, 1, ["EQP_020"])
	var ga := _mk("CH_001", 0, 0, 0)
	var gb := _mk("CH_019", 0, 0, 1)
	var gc := _mk("CH_017", 0, 0, 2)
	var ea := _dummy(1, 3, 1, 5000)
	for u: BattleUnit in [pa, ga, gb, gc, ea]:
		sim_alone.add_unit(u)
	sim_alone.start_battle()
	var linea := int(ceil(float(pa.max_hp) * oa.oath_line_pct))
	sim_alone.deal_damage(ea, pa, linea)
	var bfa := ea.hp
	sim_alone.deal_damage(ga, ea, 100)
	_check(ea.hp == bfa - 115, "回誓剑 +15% works with OathRules alone")

	# 守誓王冠：每名守卫每场首次致命留 1 血，立刻以当前誓言反击，伤害翻倍（25%×2=50%），只一次
	var pair3 := _new_sim(44)
	var sim3: BattleSim = pair3[0]
	var oath3: OathRules = pair3[1]
	var pal3 := _mk("CH_006", 0, 2, 1, 1, ["EQP_044"])
	var k3 := _mk("CH_001", 0, 0, 0)
	var o3 := _mk("CH_019", 0, 0, 1)
	var s3 := _mk("CH_017", 0, 0, 2)
	var e4 := _dummy(1, 3, 1, 5000)  # 1 格内可被王冠反击命中
	for u: BattleUnit in [pal3, k3, o3, s3, e4]:
		sim3.add_unit(u)
	sim3.start_battle()
	sim3.deal_damage(e4, pal3, 50)
	var hp_before_lethal := pal3.hp
	sim3.deal_damage(e4, pal3, 999)
	var crown_oath := oath3.get_oath(pal3)
	# pal3 225 血：先失 50 剩 175；致命 999 实际失 174 → 誓言 50+174=224；
	# 王冠伤害 25%×2=50% → round(224×50%)=112
	_check(pal3.hp == 1 and pal3.is_alive() and oath3.counter_count(pal3) == 1,
		"EQP_044 守誓王冠: lethal locks 1 hp and counters immediately")
	# e4 距离 pal3 1 格被打 112
	_check(e4.hp == 5000 - 112, "crown counter damage doubled (25% -> 50% of oath = 112)")
	# 第二次致命不再触发王冠；直接死亡
	sim3.deal_damage(e4, pal3, 999)
	_check(not pal3.is_alive() and oath3.counter_count(pal3) == 1,
		"crown only triggers once per guard per battle; second lethal kills")


func _test_relic_and_revive_split() -> void:
	# 殉誓徽：彻底倒下时用剩余誓言反击一次
	var pair := _new_sim(51, true)
	var sim: BattleSim = pair[0]
	var oath: OathRules = pair[1]
	sim.relics_by_side[0] = ["REL_004"]
	var k := _mk("CH_001", 0, 2, 1)
	var o := _mk("CH_019", 0, 0, 0)
	var p := _mk("CH_006", 0, 0, 1)
	var s := _mk("CH_017", 0, 0, 2)
	var e := _dummy(1, 3, 1, 1000)  # 1 格内，可被殉誓徽反击命中
	for u: BattleUnit in [k, o, p, s, e]:
		sim.add_unit(u)
	sim.start_battle()
	# k +25% 生命 150，line ceil(60)=60；先打 20 攒 20，再 1 血致死失 1 → 誓言 21
	sim.deal_damage(e, k, 20)
	k.hp = 1
	sim.deal_damage(e, k, 10)  # 实际失去 1 → 誓言 21 < 60，致死触发殉誓徽
	# 殉誓徽反击 25% ×21 = round(5.25)=5
	_check(not k.is_alive() and oath.counter_count(k) == 1 and e.hp == 1000 - 5,
		"REL_004 殉誓徽: true death releases remaining oath counter (21×25%→5)")
	_check(oath.get_oath(k) == 0, "oath cleared after death release")

	# 无殉誓徽致死不放剩余誓言
	var pair_n := _new_sim(52, true)
	var sim_n: BattleSim = pair_n[0]
	var oath_n: OathRules = pair_n[1]
	var kn := _mk("CH_001", 0, 2, 1)
	var on := _mk("CH_019", 0, 0, 0)
	var pn := _mk("CH_006", 0, 0, 1)
	var sn := _mk("CH_017", 0, 0, 2)
	for u: BattleUnit in [kn, on, pn, sn]:
		sim_n.add_unit(u)
	sim_n.start_battle()
	sim_n.deal_damage(null, kn, 20)
	kn.hp = 1
	sim_n.deal_damage(null, kn, 10)
	_check(not kn.is_alive() and oath_n.counter_count(kn) == 0 and oath_n.get_oath(kn) == 0,
		"death without 殉誓徽 does not release remaining oath")

	# 复生后誓言清零（可复生时不放剩余）
	var pair_r := _new_sim(53, true)
	var sim_r: BattleSim = pair_r[0]
	var oath_r: OathRules = pair_r[1]
	sim_r.relics_by_side[0] = ["REL_004"]
	var sk := _mk("CH_017", 0, 2, 1)
	var gh := _mk("CH_021", 0, 0, 0)
	var rk := _mk("CH_001", 0, 0, 1)
	var rp := _mk("CH_006", 0, 0, 2)
	var en := _dummy(1, 7, 3)
	for u: BattleUnit in [sk, gh, rk, rp, en]:
		sim_r.add_unit(u)
	sim_r.start_battle()
	_check(sk.revives_left == 1 and gh.revives_left == 1, "2 undead: guards have 1 revive")
	# 造成 20 伤害攒 20；调低到 1 血再致死（总失去 21 < line=ceil(156×40%)=63）
	sim_r.deal_damage(en, sk, 20)
	sk.hp = 1
	sim_r.deal_damage(en, sk, 10)
	_check(not sk.is_alive() and sim_r.will_return(sk) and oath_r.counter_count(sk) == 0
		and oath_r.get_oath(sk) == 0,
		"guard with revive: no death release even with 殉誓徽, oath reset")
	for i: int in 30:
		sim_r.step()
	_check(sk.is_alive() and oath_r.get_oath(sk) == 0, "revived guard oath starts from 0")

	# 分裂：母体誓言清零不放出，幼体成为守卫并吃 +25% 生命（70→88）
	var pair_s := _new_sim(54, true)
	var sim_s: BattleSim = pair_s[0]
	var oath_s: OathRules = pair_s[1]
	sim_s.relics_by_side[0] = ["REL_004"]
	# 四名守卫：骑士、圣骑士、幽魂盾卫、腐蚀史莱姆
	var slime := _mk("CH_012", 0, 2, 1)
	var s1 := _mk("CH_001", 0, 0, 0)
	var s2 := _mk("CH_006", 0, 0, 1)
	var s3 := _mk("CH_017", 0, 0, 2)
	var es := _dummy(1, 7, 3)
	for u: BattleUnit in [slime, s1, s2, s3, es]:
		sim_s.add_unit(u)
	sim_s.start_battle()
	sim_s.deal_damage(es, slime, 30)
	slime.hp = 1
	sim_s.deal_damage(es, slime, 10)
	_check(oath_s.get_oath(slime) == 0 and oath_s.counter_count(slime) == 0
		and oath_s.total_releases() == 0, "split mother: no death release, oath cleared")
	sim_s.step()
	var babies: Array[BattleUnit] = []
	for u: BattleUnit in sim_s.units:
		if u != null and u.summoned and u.id == "CH_038":
			babies.append(u)
	var baby_ok := babies.size() == 2
	for b: BattleUnit in babies:
		if b.max_hp != int(round(70.0 * 1.25)) or oath_s.get_oath(b) != 0 or not oath_s.is_guard(b):
			baby_ok = false
	_check(baby_ok, "split babies: guards get tier +25% max hp (88) and start oath 0")


func _test_both_sides_and_smoke() -> void:
	# 双方都是守誓：反击伤害不给对方攒誓言，不无限循环
	var sim := BattleSim.new(61)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	for r: BattleRule in [EquipRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(), UndeadRules.new(), RelicRules.new()]:
		sim.rules.append(r)
	var oath: OathRules = null
	for r: BattleRule in sim.rules:
		if r is OathRules:
			oath = r as OathRules
	var a0 := _mk("CH_006", 0, 2, 1)
	var a1 := _mk("CH_001", 0, 0, 0)
	var a2 := _mk("CH_019", 0, 0, 1)
	var a3 := _mk("CH_017", 0, 0, 2)
	var b0 := _mk("CH_006", 1, 3, 1)  # 与 a0 相邻（1 格），让反击真的命中
	var b1 := _mk("CH_001", 1, 7, 0)
	var b2 := _mk("CH_019", 1, 7, 1)
	var b3 := _mk("CH_017", 1, 7, 2)
	for u: BattleUnit in [a0, a1, a2, a3, b0, b1, b2, b3]:
		sim.add_unit(u)
	sim.start_battle()
	# 双方各 2 人族（骑士+圣骑士）→ 人族 2 档生命 +15，再吃守卫 +25%：
	# 圣骑士 (180+15)=195 → round(195×1.25)=244；line=ceil(244×40%)=98
	# 先给 b0 攒 10 点誓言（不触发）：b0 244→234
	sim.deal_damage(a0, b0, 10)
	_check(oath.get_oath(b0) == 10, "both-sided oath: b0 accumulates 10 from a0 hit")
	# 让 a0 触发反击命中 b0：25%×98=round24.5=25；b0 234→209，但誓言保持 10 不增加
	var line_a := int(ceil(float(a0.max_hp) * oath.oath_line_pct))
	sim.deal_damage(b0, a0, line_a)
	_check(oath.total_releases() >= 1 and b0.hp == 209 and oath.get_oath(b0) == 10
		and oath.max_release_depth_seen() <= 8,
		"counter damage hits enemy guard (234→209) but gives no oath and depth bounded")
	# 50 seeds 稳定结束 + 同 seed 一致
	var sig_ok := true
	var all_done := true
	for seed: int in 50:
		var s1 := _build_oath_vs_oath(seed)
		var w1 := s1.run()
		var sig1 := _sig(s1)
		var s2 := _build_oath_vs_oath(seed)
		var w2 := s2.run()
		var sig2 := _sig(s2)
		if w1 != w2 or sig1 != sig2:
			sig_ok = false
		if s1.tick > BattleSim.MAX_TICKS or w1 < -1 or w1 > 1:
			all_done = false
	_check(sig_ok, "same seed both-sided oath battle identical result")
	_check(all_done, "50 seeds both-sided oath battles end stably within MAX_TICKS")


func _build_oath_vs_oath(seed: int) -> BattleSim:
	var sim := BattleSim.new(seed + 500)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	for r: BattleRule in [EquipRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(), UndeadRules.new(), RelicRules.new()]:
		sim.rules.append(r)
	var ids := ["CH_001", "CH_006", "CH_019", "CH_017"]
	for i: int in ids.size():
		sim.add_unit(_mk(ids[i], 0, 2, i))
		sim.add_unit(_mk(ids[i], 1, 5, i))
	return sim


func _sig(sim: BattleSim) -> String:
	var parts := PackedStringArray()
	parts.append("%d" % sim.tick)
	for u: BattleUnit in sim.units:
		parts.append("%s:%d:%d:%d" % [u.id, u.side, u.hp, u.max_hp])
	return "|".join(parts)
