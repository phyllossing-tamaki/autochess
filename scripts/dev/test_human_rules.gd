# -*- coding: utf-8 -*-
## 人族规则 + BattleSim 通用能力单测。
## godot --headless --path . -s res://scripts/dev/test_human_rules.gd
extends SceneTree

var _pass := 0
var _fail := 0

class HookRule extends BattleRule:
	var heals: Array = []
	var after_attacks: int = 0
	var ticks: int = 0
	func on_heal(_sim: BattleSim, _src: Variant, target: BattleUnit, amount: int, overflow: int) -> void:
		heals.append([target, amount, overflow])
	func after_attack(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, _dealt: int) -> void:
		after_attacks += 1
	func on_tick(_sim: BattleSim) -> void:
		ticks += 1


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


func _new_sim(seed: int = 1, with_equip: bool = true) -> Array:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	if with_equip:
		sim.rules.append(EquipRules.new())
	var human := HumanRules.new()
	sim.rules.append(human)
	return [sim, human]


func _approx(a: float, b: float, eps: float = 0.002) -> bool:
	return absf(a - b) <= eps


func _initialize() -> void:
	_test_battle_sim_generic()
	_test_talents_and_tiers()
	_test_transforms_and_relics()
	_test_skills()
	_test_equipment_human()
	await _test_aura_disabled_scene()
	print("human rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_battle_sim_generic() -> void:
	# heal / on_heal / overflow / 死者不能治疗 / lifesteal / crit / gain_max_hp / taunt
	var sim := BattleSim.new(5)
	var hook := HookRule.new()
	sim.rules.append(hook)
	var a := _mk("DUMMY", 0, 0, 0)
	var b := _mk("DUMMY", 1, 1, 0)
	a.max_hp = 100; a.hp = 50; a.atk = 20; a.lifesteal = 0.5
	b.max_hp = 200; b.hp = 200; b.defense = 0
	sim.add_unit(a); sim.add_unit(b)
	sim.start_battle()
	_check(sim.heal(a, a, 30) == 30 and a.hp == 80, "heal returns actual healing 30")
	_check(sim.heal(a, a, 50) == 20 and a.hp == 100 and hook.heals.size() == 2
		and int(hook.heals[1][1]) == 20 and int(hook.heals[1][2]) == 30,
		"heal overflow passed to on_heal (amount 20 overflow 30)")
	# lifesteal：直接伤害 40 → 召唤者回 20（不超过上限）
	a.hp = 50
	var dealt := sim.deal_damage(a, b, 40)
	_check(dealt == 40 and a.hp == 70, "lifesteal heals 50% of damage dealt")
	# 死者不能被治疗
	b.hp = 0
	b.state = BattleUnit.State.DEAD
	_check(sim.heal(a, b, 30) == 0 and b.hp == 0, "dead target cannot be healed")
	# crit_chance：1.0 必定暴击；0.0 不暴击
	var sim2 := BattleSim.new(9)
	var u := _mk("DUMMY", 0, 0, 0)
	var e := _mk("DUMMY", 1, 1, 0)
	u.atk = 100; e.defense = 0
	sim2.add_unit(u); sim2.add_unit(e); sim2.start_battle()
	u.crit_chance = 0.0
	var no_crit := sim2._compute_damage(u, e)
	u.crit_chance = 1.0
	var crit := sim2._compute_damage(u, e)
	_check(no_crit == 100 and crit == 150, "crit_chance 0 / 1 controls crit")
	# gain_max_hp：上限 start_max_hp 100%，不走 heal
	var sim3 := BattleSim.new(11)
	var hook3 := HookRule.new()
	sim3.rules.append(hook3)
	var g := _mk("DUMMY", 0, 0, 0)
	g.max_hp = 100; g.hp = 100
	sim3.add_unit(g); sim3.start_battle()
	var d1 := sim3.gain_max_hp(g, 150)
	_check(d1 == 100 and g.max_hp == 200 and g.hp == 200 and g.stacked_hp == 100,
		"gain_max_hp caps at start_max_hp 100% and adds current hp")
	_check(sim3.gain_max_hp(g, 50) == 0, "gain_max_hp over cap gains 0")
	var d2 := sim3.gain_max_hp(g, -30)
	_check(d2 == -30 and g.max_hp == 170 and g.hp == 170 and g.stacked_hp == 70
		and hook3.heals.is_empty(), "gain_max_hp negative allowed and does not trigger heal")
	# taunt：优先攻击嘲讽者；超出射程回退；到期清除
	var sim4 := BattleSim.new(13)
	var attacker := _mk("DUMMY", 0, 2, 1)
	var near := _mk("DUMMY", 1, 3, 1)
	var taunter := _mk("DUMMY", 1, 2, 2)
	var taunt_caster := _mk("DUMMY", 1, 0, 0)
	for x: BattleUnit in [attacker, near, taunter, taunt_caster]:
		x.max_hp = 100; x.hp = 100; x.atk = 0
	sim4.add_unit(attacker); sim4.add_unit(near); sim4.add_unit(taunter); sim4.add_unit(taunt_caster)
	sim4.start_battle()
	near.x = 3; near.y = 0
	taunter.x = 2; taunter.y = 2
	taunt_caster.x = 7; taunt_caster.y = 3
	attacker.taunt_target = taunter
	attacker.taunt_until = sim4.tick + 20
	_check(sim4._select_attack_target(attacker) == taunter, "taunt target in range is prioritized")
	taunter.x = 7; taunter.y = 0
	_check(sim4._select_attack_target(attacker) != taunter, "taunt target out of range ignored for attack")
	taunter.x = 2; taunter.y = 2
	if attacker.taunt_until != 0:
		sim4.tick = attacker.taunt_until + 1
		attacker.atk_cd = 0.0
		sim4._update_unit(attacker)
	_check(attacker.taunt_target == null, "taunt expires after until tick")
	# Crit/lifesteal/mana_regen no-rule behavior remains deterministic via 50 seeds smoke in oath test.


func _test_talents_and_tiers() -> void:
	# 1 人族不激活
	var pair := _new_sim(21)
	var sim: BattleSim = pair[0]
	var human: HumanRules = pair[1]
	var k := _mk("CH_001", 0, 0, 0)
	sim.add_unit(k)
	sim.start_battle()
	_check(k.max_hp == 120, "1 human: no talent active")

	# 2 人族：骑士 max hp +15，法师技能伤害 +15%，全队共享
	var pair2 := _new_sim(22)
	var sim2: BattleSim = pair2[0]
	var k2 := _mk("CH_001", 0, 0, 0)
	var m2 := _mk("CH_003", 0, 1, 0)
	sim2.add_unit(k2); sim2.add_unit(m2)
	sim2.start_battle()
	# 骑士 120+15=135；法师 90+15=105
	_check(k2.max_hp == 135 and k2.hp == 135 and m2.max_hp == 105,
		"2 humans tier1: knight hp +15 applies to team (135/105)")
	_check(_approx(m2.skill_amp, 1.15) and _approx(k2.skill_amp, 1.15),
		"2 humans tier1: mage skill amp +15% applies to team")

	# 3 人族：全队 1.5 倍（15×1.5=22.5 向下取整 22；15%×1.5=22.5%；2/秒×1.5=0.3/tick）
	var pair3 := _new_sim(23)
	var sim3: BattleSim = pair3[0]
	var k3 := _mk("CH_001", 0, 0, 0)
	var m3 := _mk("CH_003", 0, 1, 0)
	var p3 := _mk("CH_007", 0, 2, 0)
	sim3.add_unit(k3); sim3.add_unit(m3); sim3.add_unit(p3)
	sim3.start_battle()
	_check(k3.max_hp == 142 and _approx(m3.skill_amp, 1.225) and _approx(p3.mana_regen, 0.3),
		"3 humans tier2: all talents x1.5 (hp22, amp22.5%, mana_regen 0.3/tick)")

	# 5 人族：人族自己 x2，非人族 x1.5；含新增剑士/猎手与圣骑士/主教
	var pair5 := _new_sim(25)
	var sim5: BattleSim = pair5[0]
	var k5 := _mk("CH_001", 0, 0, 0)
	var pr5 := _mk("CH_007", 0, 0, 1)
	var sw5 := _mk("CH_039", 0, 0, 2)
	var mg5 := _mk("CH_003", 0, 0, 3)
	var hu5 := _mk("CH_040", 0, 1, 3)
	var orc5 := _mk("CH_019", 0, 1, 0)
	var pal5 := _mk("CH_006", 0, 1, 1)
	var bi5 := _mk("CH_037", 0, 1, 2)
	for x: BattleUnit in [k5, pr5, sw5, mg5, hu5, orc5, pal5, bi5]:
		sim5.add_unit(x)
	sim5.start_battle()
	# 骑士 120+15×2=150；圣骑士 180+30=210；非人族兽人 135+floor(22.5)=157
	_check(k5.max_hp == 150 and orc5.max_hp == 157 and pal5.max_hp == 210,
		"5+ humans: human hp talent x2 (150 / 180+30) / non-human x1.5 (orc 135+22)")
	# 法师 15%×2=30%；非人族 15%×1.5=22.5%
	_check(_approx(mg5.skill_amp, 1.30) and _approx(orc5.skill_amp, 1.225),
		"5 humans: human skill_amp +30%, non-human +22.5%")
	_check(k5.atk == 24 and orc5.atk == 20, "5 humans: swordsman atk +4/+3")
	# 圣骑士 1.5×2=3 → 10+3=13；非人族 1.5×1.5=2.25 向下取整 2 → 8+2=10
	_check(pal5.defense == 13 and orc5.defense == 10, "5 humans: paladin def 1.5 x2=+3 / x1.5=+2 (13/10)")
	_check(_approx(k5.atk_speed, 8.0 / 1.16) and _approx(orc5.atk_speed, 10.0 / 1.12),
		"5 humans: hunter atk_speed +16%/+12%")
	# 圣光主教特长：每秒回复最大生命 1% (5 人族时人族 2%)
	mg5.hp = 10
	var human5: HumanRules = pair5[1]
	var before_hp := mg5.hp
	for i: int in 10:
		sim5.tick += 1
		human5.on_tick(sim5)
	_check(mg5.hp > before_hp, "bishop talent hp regen heals over ticks")
	# 圣骑士 + 骑士等 7 个角色中未测的牧师/法师天赋已覆盖；主教已覆盖

	# 强制人族档位 0 / 1 / 2 / 3
	var pair_force := _new_sim(26)
	var simf: BattleSim = pair_force[0]
	var hf: HumanRules = pair_force[1]
	hf.force_human_tier = 0
	var kf := _mk("CH_001", 0, 0, 0)
	var mf := _mk("CH_003", 0, 1, 0)
	simf.add_unit(kf); simf.add_unit(mf)
	simf.start_battle()
	_check(kf.max_hp == 120 and _approx(mf.skill_amp, 1.0), "force human tier 0 disables talents")


func _test_transforms_and_relics() -> void:
	# 人族转：非人族装备后 +1 人族计数，并按职业给特长（守卫 → 生命 +15）
	var pair := _new_sim(31)
	var sim: BattleSim = pair[0]
	var k := _mk("CH_001", 0, 0, 0)
	var mg := _mk("CH_003", 0, 1, 0)
	var orc := _mk("CH_019", 0, 2, 0, 1, ["EQP_043"])
	sim.add_unit(k); sim.add_unit(mg); sim.add_unit(orc)
	sim.start_battle()
	# 3 名人族（含转职）→ 3 档 x1.5；骑士生命与兽人守卫职业生命各 15×1.5=22.5，
	# 合计 45 向下取整 → +45：骑士 120+45=165，兽人 135+45=180，法师 90+45=135
	_check(k.max_hp == 165 and orc.max_hp == 180 and mg.max_hp == 135,
		"human trans: counts as human and guard class hp +15 stacks at 3-tier x1.5")
	# 人族本来不能装人族转；守卫不能装守卫转；独立职业不能装
	var st := RunState.new()
	st.inventory.clear()
	_check(st.can_equip(k, "EQP_043", [k]) != "" and st.can_equip(orc, "EQP_040", [orc]) != "",
		"human cannot equip human trans; guard cannot equip guard trans")
	var myth := _mk("CH_034", 0, 0, 0)
	_check(st.can_equip(myth, "EQP_043", [myth]) != "", "独立 class cannot equip transform")
	# 术士职业特长：造成伤害 5% 转生命
	var pair2 := _new_sim(32)
	var sim2: BattleSim = pair2[0]
	var k2 := _mk("CH_001", 0, 0, 0)
	var wl := _mk("CH_008", 0, 1, 0, 1, ["EQP_043"])
	sim2.add_unit(k2); sim2.add_unit(wl)
	sim2.start_battle()
	_check(wl.lifesteal >= 0.05 - 0.0001 and k2.lifesteal >= 0.05 - 0.0001,
		"human trans warlock class grants team lifesteal 5%")
	# 联军名册：人族人数 +1 但不提供特长（只有 1 个实际人族也能开 2 档）
	var pair3 := _new_sim(33)
	var sim3: BattleSim = pair3[0]
	sim3.relics_by_side[0] = ["REL_003"]
	var k3 := _mk("CH_001", 0, 0, 0)
	sim3.add_unit(k3)
	sim3.start_battle()
	_check(k3.max_hp == 135, "REL_003 联军名册 +1 human count activates 2-tier with 1 human (+15)")

	# 人族转与术士在 3 档/5 档的倍率已在天赋测试覆盖；技能测试见下


func _test_skills() -> void:
	# 骑士援护
	var pair := _new_sim(41)
	var sim: BattleSim = pair[0]
	var human: HumanRules = pair[1]
	var kn := _mk("CH_001", 0, 2, 1)
	var mg := _mk("CH_003", 0, 2, 2)
	sim.add_unit(kn); sim.add_unit(mg)
	sim.start_battle()
	mg.hp = 44  # < 50% of 110? max 110 due talent? Let's compute below dynamically
	mg.hp = int(mg.max_hp) / 2 - 1
	human.on_tick(sim)
	_check(mg.shield == 40, "knight 援护 gives 40 shield when adjacent ally first below 50% hp")
	human.on_tick(sim)
	_check(mg.shield == 40, "knight 援护 triggers only once per ally per battle")

	# 牧师圣愈：治疗 50，溢出变护盾；最低血%优先
	var pair2 := _new_sim(42)
	var sim2: BattleSim = pair2[0]
	var pr := _mk("CH_007", 0, 0, 0)
	var a1 := _mk("CH_003", 0, 1, 0)
	var a2 := _mk("CH_001", 0, 2, 0)
	sim2.add_unit(pr); sim2.add_unit(a1); sim2.add_unit(a2)
	sim2.start_battle()
	a1.hp = a1.max_hp - 10
	a2.hp = a2.max_hp - 60
	sim2._resolve_cast(pr)
	_check(a2.hp == a2.max_hp - 10 and a2.shield == 0 and a1.hp == a1.max_hp - 10,
		"priest 圣愈 heals lowest hp% ally 50 (no overflow here)")
	# 过量：目标只缺 10 → 溢出 40 变护盾
	var pair2b := _new_sim(43)
	var sim2b: BattleSim = pair2b[0]
	var prb := _mk("CH_007", 0, 0, 0)
	var t2 := _mk("CH_003", 0, 1, 0)
	sim2b.add_unit(prb); sim2b.add_unit(t2)
	sim2b.start_battle()
	t2.hp = t2.max_hp - 10
	sim2b._resolve_cast(prb)
	_check(t2.hp == t2.max_hp and t2.shield == 40, "priest 圣愈 overflow becomes equal shield")

	# 法师火球：主目标 2.5x，周围 1 格一半
	var pair3 := _new_sim(44)
	var sim3: BattleSim = pair3[0]
	var mg3 := _mk("CH_003", 0, 0, 1)
	var e1 := _dummy(1, 2, 1, 1000)
	var e2 := _dummy(1, 2, 2, 1000)
	var e3 := _dummy(1, 5, 0, 1000)
	sim3.add_unit(mg3); sim3.add_unit(e1); sim3.add_unit(e2); sim3.add_unit(e3)
	sim3.start_battle()
	mg3.atk = 20
	mg3.skill_amp = 1.0
	sim3._resolve_cast(mg3)
	_check(e1.hp == 1000 - 50 and e2.hp == 1000 - 25 and e3.hp == 1000,
		"mage 火球: 2.5x main target, half to adjacent, far untouched")

	# 圣骑士审判：周围 1 格 1.5x；最大生命 + 自身攻击
	var pair4 := _new_sim(45)
	var sim4: BattleSim = pair4[0]
	var pal := _mk("CH_006", 0, 2, 1)
	var pa := _dummy(1, 3, 1, 1000)
	var pb := _dummy(1, 2, 2, 1000)
	var pc := _dummy(1, 5, 3, 1000)
	sim4.add_unit(pal); sim4.add_unit(pa); sim4.add_unit(pb); sim4.add_unit(pc)
	sim4.start_battle()
	pal.atk = 20
	pal.skill_amp = 1.0
	sim4._resolve_cast(pal)
	_check(pa.hp == 1000 - 30 and pb.hp == 1000 - 30 and pc.hp == 1000,
		"paladin 审判: 1.5x attack to enemies within 1 cell")
	_check(pal.max_hp == 200 and pal.stacked_hp == 20 and pal.hp == 200,
		"paladin 审判: max hp + own atk (20) as temp stack")

	# 圣光主教圣域：全队回复 10% + 每名不同人族 1%
	var pair5 := _new_sim(46)
	var sim5: BattleSim = pair5[0]
	var bi := _mk("CH_037", 0, 0, 0)
	var h1 := _mk("CH_001", 0, 1, 0)
	var h2 := _mk("CH_003", 0, 2, 0)
	sim5.add_unit(bi); sim5.add_unit(h1); sim5.add_unit(h2)
	sim5.start_battle()
	h2.hp = 1
	var pct := 0.10 + 0.01 * 3.0
	var expect_heal := mini(h2.max_hp - 1, int(round(float(h2.max_hp) * pct)))
	sim5._resolve_cast(bi)
	_check(h2.hp == 1 + expect_heal and bi.hp == bi.max_hp and h1.hp == h1.max_hp,
		"bishop 圣域 heals team 10% + 1% per distinct human (3 humans -> 13%)")

	# 剑士夹击：目标同时被其他队友攻击时 +25%
	var pair6 := _new_sim(47)
	var sim6: BattleSim = pair6[0]
	var sw := _mk("CH_039", 0, 1, 1)
	var ally := _mk("CH_001", 0, 1, 2)
	var foe := _dummy(1, 2, 1, 1000)
	sim6.add_unit(sw); sim6.add_unit(ally); sim6.add_unit(foe)
	sim6.start_battle()
	sim6.deal_damage(sw, foe, 100)
	_check(foe.hp == 1000 - 125, "swordsman 夹击 +25% when another ally also targets the foe")
	# 单独时无加成
	var pair6b := _new_sim(48)
	var sim6b: BattleSim = pair6b[0]
	var swb := _mk("CH_039", 0, 1, 1)
	var foeb := _dummy(1, 2, 1, 1000)
	sim6b.add_unit(swb); sim6b.add_unit(foeb)
	sim6b.start_battle()
	sim6b.deal_damage(swb, foeb, 100)
	_check(foeb.hp == 1000 - 100, "swordsman 夹击 no bonus without another ally attacking target")

	# 猎手猎印：普攻标记 3 秒，全队伤害 +10%，不叠加
	var pair7 := _new_sim(49)
	var sim7: BattleSim = pair7[0]
	var hu := _mk("CH_040", 0, 1, 1)
	var pal7 := _mk("CH_006", 0, 1, 0)
	var e7 := _dummy(1, 2, 1, 5000)
	sim7.add_unit(hu); sim7.add_unit(pal7); sim7.add_unit(e7)
	sim7.start_battle()
	sim7._attack(hu, e7)
	var after_shot := e7.hp
	sim7.deal_damage(pal7, e7, 100)
	_check(e7.hp == after_shot - 110, "hunter 猎印: marked enemy takes +10% team damage")
	sim7._attack(hu, e7)
	after_shot = e7.hp
	sim7.deal_damage(pal7, e7, 100)
	_check(e7.hp == after_shot - 110, "hunter 猎印 refresh does not stack (still +10%)")
	sim7.tick += 31
	var before_exp := e7.hp
	sim7.deal_damage(pal7, e7, 100)
	_check(e7.hp == before_exp - 100, "hunter 猎印 expires after 3s")


func _test_equipment_human() -> void:
	# 誓师长枪：3 人族时装备者攻击 +12%
	var pair := _new_sim(51)
	var sim: BattleSim = pair[0]
	var k := _mk("CH_001", 0, 0, 0, 1, ["EQP_022"])
	var m := _mk("CH_003", 0, 1, 0)
	var p := _mk("CH_007", 0, 2, 0)
	sim.add_unit(k); sim.add_unit(m); sim.add_unit(p)
	sim.start_battle()
	# 长矛 +3 atk → 23；3 人族 +12% → 23 + round(2.76)=26
	_check(k.atk == 26, "EQP_022 誓师长枪: 长矛+3 then 3 humans -> attack +12% (20+3→26)")
	# 传令号角：携带者施法后全队攻速 +10% 3 秒，刷新不叠加，到期还原
	var pair2 := _new_sim(52)
	var sim2: BattleSim = pair2[0]
	var human2: HumanRules = pair2[1]
	var mage := _mk("CH_003", 0, 0, 0, 1, ["EQP_023"])
	var ally := _mk("CH_001", 0, 1, 0)
	var foe := _dummy(1, 5, 0, 1000)
	sim2.add_unit(mage); sim2.add_unit(ally); sim2.add_unit(foe)
	sim2.start_battle()
	sim2._resolve_cast(mage)
	_check(_approx(ally.atk_speed, 8.0 / 1.10) and _approx(mage.atk_speed, 12.0 / 1.10),
		"EQP_023 传令号角: cast gives whole team +10% atk speed")
	sim2._resolve_cast(mage)
	_check(_approx(ally.atk_speed, 8.0 / 1.10), "EQP_023 refresh does not stack")
	sim2.tick += 31
	human2.on_tick(sim2)
	_check(_approx(ally.atk_speed, 8.0) and _approx(mage.atk_speed, 12.0),
		"EQP_023 expires after 3s and restores speed")


func _test_aura_disabled_scene() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		_check(false, "battle_960 loads")
		return
	var scene: Node = packed.instantiate()
	scene.set("pause_sim", true)
	root.add_child(scene)
	for _i: int in 3:
		await process_frame
	var enabled := bool(scene.get("AURAS_ENABLED")) if scene.get("AURAS_ENABLED") != null else true
	# const 可通过脚本读取
	_check(scene.call("_aura_preview_now").is_empty(), "battle_960 aura preview hidden when AURAS_ENABLED=false")
	var knight: BattleUnit = null
	for u: BattleUnit in scene.get("_units"):
		if u.id == "CH_001" and u.side == 0:
			knight = u
			break
	if knight != null:
		_check(str(scene.call("_aura_text_for", knight)) == "", "battle_960 aura text hidden")
	scene.queue_free()
	await process_frame
