# -*- coding: utf-8 -*-
## 血契·献血规则单测（BloodRules + 技能/装备/遗物 + 边界）。
## godot --headless --path . -s res://scripts/dev/test_blood_rules.gd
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


func _dummy(side: int, x: int, y: int, hp: int = 1000, atk: int = 0) -> BattleUnit:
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


func _new_sim(seed: int = 1, flags: Array = []) -> Dictionary:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.rules.append(EquipRules.new())
	if flags.has("human"):
		sim.rules.append(HumanRules.new())
	if flags.has("oath"):
		sim.rules.append(OathRules.new())
	if flags.has("vitality"):
		sim.rules.append(VitalityRules.new())
	var curse: CurseRules = null
	if flags.has("curse"):
		curse = CurseRules.new()
		sim.rules.append(curse)
	var blood := BloodRules.new()
	sim.rules.append(blood)
	if flags.has("undead"):
		sim.rules.append(UndeadRules.new())
	if flags.has("relic"):
		sim.rules.append(RelicRules.new())
	return {"sim": sim, "blood": blood, "curse": curse}


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _initialize() -> void:
	_test_tiers_and_sides()
	_test_pay_blood()
	_test_demon2_cast_and_skills()
	_test_bloodlust_and_speed()
	_test_lifesteal_weapons_relics()
	_test_smoke()
	print("blood rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_tiers_and_sides() -> void:
	var d := _new_sim(1)
	var sim: BattleSim = d["sim"]
	var blood: BloodRules = d["blood"]
	sim.add_unit(_mk("CH_016", 0, 0, 0))
	sim.start_battle()
	_check(blood.demon_tier(0) == 0, "1 demon: no tier")
	var d2 := _new_sim(2)
	var sim2: BattleSim = d2["sim"]
	var blood2: BloodRules = d2["blood"]
	sim2.add_unit(_mk("CH_016", 0, 0, 0))
	sim2.add_unit(_mk("CH_016", 0, 1, 0))
	sim2.add_unit(_mk("CH_041", 0, 2, 0))
	sim2.start_battle()
	_check(blood2.demon_tier(0) == 1, "duplicate CH_016 doesn't inflate; 2 distinct demons -> tier1")
	var d3 := _new_sim(3)
	var sim3: BattleSim = d3["sim"]
	var blood3: BloodRules = d3["blood"]
	for id: String in ["CH_016", "CH_041", "CH_026", "CH_033"]:
		sim3.add_unit(_mk(id, 0, 0, 0))
	sim3.start_battle()
	_check(blood3.demon_tier(0) == 2, "4 demons -> tier2 (2/4)")
	# 强制档位只作用于 side0；side1 自然计数
	var d4 := _new_sim(4)
	var sim4: BattleSim = d4["sim"]
	var blood4: BloodRules = d4["blood"]
	blood4.force_demon_tier = 0
	sim4.add_unit(_mk("CH_016", 0, 0, 0))
	sim4.add_unit(_mk("CH_041", 0, 0, 1))
	sim4.add_unit(_mk("CH_026", 1, 5, 0))
	sim4.add_unit(_mk("CH_041", 1, 5, 1))
	sim4.start_battle()
	_check(blood4.demon_tier(0) == 0 and blood4.demon_tier(1) == 1,
		"force demon tier only side0; side1 natural 2 demons tier1")
	# EQP_031 转职计入恶魔人数
	var d5 := _new_sim(5)
	var sim5: BattleSim = d5["sim"]
	var blood5: BloodRules = d5["blood"]
	sim5.add_unit(_mk("CH_016", 0, 0, 0))
	sim5.add_unit(_mk("CH_001", 0, 0, 1, 1, ["EQP_031"]))
	sim5.start_battle()
	_check(blood5.demon_tier(0) == 1, "EQP_031 carrier counts as second demon")
	# 双方各自按自己人数生效
	var d6 := _new_sim(6)
	var sim6: BattleSim = d6["sim"]
	var blood6: BloodRules = d6["blood"]
	sim6.add_unit(_mk("CH_003", 0, 0, 1))
	sim6.add_unit(_mk("CH_026", 1, 5, 1))
	sim6.add_unit(_mk("CH_041", 1, 5, 2))
	sim6.start_battle()
	var caster := sim6.units[1]
	var target := sim6.units[0]
	sim6._resolve_cast(caster)
	# side1 自然 2 恶魔：125 血先付 13，血焰 19*2*(1+0.6+0.1)=38*1.7=64.6→65
	_check(blood6.demon_tier(0) == 0 and blood6.demon_tier(1) == 1
		and caster.hp == 112 and target.hp == 90 - 65,
		"side1 natural 2 demons pay blood and get +60% skill damage (65); side0 unaffected")
	# 血月石在血液规则文件外不测试；遗物规则见下


func _test_pay_blood() -> void:
	var d := _new_sim(11, ["human", "oath"])
	var sim: BattleSim = d["sim"]
	var blood: BloodRules = d["blood"]
	var oath: OathRules = null
	for r: BattleRule in sim.rules:
		if r is OathRules:
			oath = r as OathRules
	var knight := _mk("CH_001", 0, 2, 1)
	var pal := _mk("CH_006", 0, 2, 2)
	var orc := _mk("CH_019", 0, 0, 0)
	var ghost := _mk("CH_017", 0, 0, 1)
	var foe := _dummy(1, 7, 3)
	for u: BattleUnit in [knight, pal, orc, ghost, foe]:
		sim.add_unit(u)
	sim.start_battle()
	# 4 守卫档已生效，且骑士相邻
	_check(oath.guard_tier(0) == 2 and pal.max_hp > 0, "setup: 4 guards oath tier active")
	pal.mana = 20
	pal.damage_taken = 0
	pal.hp = pal.max_hp
	var amount := pal.max_hp - int(floor(float(pal.max_hp) * 0.4))
	var events: Array = []
	sim.event_sink = func(ev: String, payload: Dictionary) -> void:
		if ev == "on_pay_blood":
			events.append(payload.duplicate())
	var actual := blood.pay_blood(sim, pal, amount)
	_check(actual == amount and pal.hp == int(floor(float(pal.max_hp) * 0.4))
		and blood.paid_total(pal) == amount,
		"pay_blood deducts requested amount, returns actual, tracks total")
	_check(pal.mana == 20 and pal.damage_taken == 0,
		"pay_blood is not an attack: no mana gain / no damage_taken")
	_check(oath.get_oath(pal) == 0 and oath.counter_count(pal) == 0,
		"pay_blood gives no oath / no counter")
	_check(events.size() == 1 and str((events[0] as Dictionary).get("unit", null)) != ""
		and int((events[0] as Dictionary).get("amount", 0)) == amount,
		"pay_blood emits on_pay_blood event for future floating text")
	# 献血跨过 50% 不触发骑士援护
	var human: HumanRules = null
	for r: BattleRule in sim.rules:
		if r is HumanRules:
			human = r as HumanRules
	human.on_tick(sim)
	_check(pal.shield == 0, "blood crossing below 50% does not trigger knight aid")
	# 献血后真的挨打：after_damage 清掉抑制标记，援护恢复触发
	sim.deal_damage(foe, pal, 10)
	_check(not pal.has_meta("blood_no_knight_aid"), "real hit after blood payment clears no-aid meta")
	human.on_tick(sim)
	_check(pal.shield == 40, "knight aid works again after real hit below 50%")
	# 最少留 1 点
	pal.shield = 3
	pal.hp = 5
	var actual2 := blood.pay_blood(sim, pal, 100)
	_check(actual2 == 4 and pal.hp == 1 and pal.shield == 3 and pal.is_alive(),
		"pay_blood leaves at least 1 HP (5 -> 1), shield untouched")
	_check(blood.pay_blood(sim, pal, 10) == 0 and pal.hp == 1,
		"pay_blood at 1 HP returns 0 and does not die")


func _test_demon2_cast_and_skills() -> void:
	# CH_026 2恶魔献血：125 血付 round12.5=13；血焰自身 missing13/125=1档 +10%
	var d := _new_sim(21)
	var sim: BattleSim = d["sim"]
	var blood: BloodRules = d["blood"]
	blood.force_demon_tier = 1
	var caster := _mk("CH_026", 0, 0, 1)
	var foe := _dummy(1, 5, 1, 1000)
	sim.add_unit(caster); sim.add_unit(foe)
	sim.start_battle()
	sim._resolve_cast(caster)
	# 38 * (1 + 0.6 + 0.1) = 38*1.7 = 64.6 ->65
	_check(caster.hp == 112 and foe.hp == 1000 - 65,
		"2-demon cast: pay13 HP and 血焰 deals 65 (38 × 1.7)")
	# 同一施法不献血（force 0）
	var d2 := _new_sim(22)
	var sim2: BattleSim = d2["sim"]
	var blood2: BloodRules = d2["blood"]
	blood2.force_demon_tier = 0
	var caster2 := _mk("CH_026", 0, 0, 1)
	var foe2 := _dummy(1, 5, 1, 1000)
	sim2.add_unit(caster2); sim2.add_unit(foe2)
	sim2.start_battle()
	sim2._resolve_cast(caster2)
	_check(caster2.hp == 125 and foe2.hp == 1000 - 38,
		"tier0: no blood payment, 血焰 base 2×19=38")
	# 血祭杖 + 法杖15% + 恶魔2 60% + 血焰自身10% = 加算 145%
	var d3 := _new_sim(23)
	var sim3: BattleSim = d3["sim"]
	var blood3: BloodRules = d3["blood"]
	blood3.force_demon_tier = 1
	var caster3 := _mk("CH_026", 0, 0, 1, 1, ["EQP_027"])
	var foe3 := _dummy(1, 5, 1, 1000)
	sim3.add_unit(caster3); sim3.add_unit(foe3)
	sim3.start_battle()
	sim3._resolve_cast(caster3)
	# 付 13 + round(10)=10 => hp102；missing23 => 1档 +10%
	# 倍率 = skill_amp1.15 + 0.6 + 0.6 + 0.1 = 2.45；38×2.45=93.1 -> 93
	_check(caster3.hp == 102 and foe3.hp == 1000 - 93,
		"血祭杖+法杖+恶魔2+血焰自身 additive: 1.15+0.6+0.6+0.1=2.45 ->93")
	# 血祭杖单独给非恶魔：90 血付 8% round7.2=7; 火球 30 × (1.15+0.60)=52.5 ->53
	var d4 := _new_sim(24, ["human"])
	var sim4: BattleSim = d4["sim"]
	var blood4: BloodRules = d4["blood"]
	blood4.force_demon_tier = 0
	var mage := _mk("CH_003", 0, 0, 1, 1, ["EQP_027"])
	var foe4 := _dummy(1, 2, 1, 1000)
	sim4.add_unit(mage); sim4.add_unit(foe4)
	sim4.start_battle()
	sim4._resolve_cast(mage)
	_check(mage.hp == 90 - 7 and foe4.hp == 1000 - 53,
		"non-demon with 血祭杖: pays7 HP, fireball 30×(1.15+0.60)=52.5→53")
	# 非恶魔不吃恶魔2：force tier1 但无恶魔身份
	var d5 := _new_sim(25, ["human"])
	var sim5: BattleSim = d5["sim"]
	var blood5: BloodRules = d5["blood"]
	blood5.force_demon_tier = 1
	var mage5 := _mk("CH_003", 0, 0, 1)
	var foe5 := _dummy(1, 2, 1, 1000)
	sim5.add_unit(mage5); sim5.add_unit(foe5)
	sim5.start_battle()
	sim5._resolve_cast(mage5)
	_check(mage5.hp == 90 and foe5.hp == 1000 - 30,
		"non-demon does not pay/don't get +60% even with forced demon tier side0")
	# 焚身：无加成时 23 + 已损失50×30%=38
	var d6 := _new_sim(26)
	var sim6: BattleSim = d6["sim"]
	var blood6: BloodRules = d6["blood"]
	blood6.force_demon_tier = 0
	var pyra := _mk("CH_032", 0, 0, 1)
	var e1 := _dummy(1, 5, 1, 1000)
	var e2 := _dummy(1, 5, 2, 1000)
	sim6.add_unit(pyra); sim6.add_unit(e1); sim6.add_unit(e2)
	sim6.start_battle()
	pyra.hp = 115
	sim6._resolve_cast(pyra)
	_check(e1.hp == 1000 - 38 and e2.hp == 1000 - 38,
		"焚身 tier0: all enemies take 23 + 50×30% = 38")
	# 焚身 + 恶魔2 + 血祭杖：165 血付17+13=30，剩135；损失30->+9；base32；mult2.35 ->75
	var d7 := _new_sim(27)
	var sim7: BattleSim = d7["sim"]
	var blood7: BloodRules = d7["blood"]
	blood7.force_demon_tier = 1
	var pyra7 := _mk("CH_032", 0, 0, 1, 1, ["EQP_027"])
	var e7a := _dummy(1, 5, 1, 1000)
	var e7b := _dummy(1, 5, 2, 1000)
	sim7.add_unit(pyra7); sim7.add_unit(e7a); sim7.add_unit(e7b)
	sim7.start_battle()
	sim7._resolve_cast(pyra7)
	_check(pyra7.hp == 135 and e7a.hp == 1000 - 75 and e7b.hp == 1000 - 75,
		"焚身 + 2恶魔 + 血祭杖: pay30, (23+30×0.3)×(1.15+0.6+0.6)=32×2.35→75")


func _test_bloodlust_and_speed() -> void:
	# 魔化战士嗜血：每整 10% 损失，攻击 +10%（基础 140/18）
	var d := _new_sim(31)
	var sim: BattleSim = d["sim"]
	var blood: BloodRules = d["blood"]
	var c := _mk("CH_041", 0, 0, 1)
	var foe := _dummy(1, 5, 1, 1000)
	sim.add_unit(c); sim.add_unit(foe)
	sim.start_battle()
	_check(c.atk == 18 and c.max_hp == 140 and c.skill_id == "SKL_020",
		"魔化战士 base 18 atk / 140 HP / SKL_020")
	sim.deal_damage(foe, c, 14)  # 140-14=126, floor(14*10/140)=1 档
	# round(18*0.10*1)=round1.8=2 ->20
	_check(c.hp == 126 and c.atk == 20, "嗜血 1 档: 126/140 HP -> atk 18+2=20")
	c.hp = 127
	blood.on_tick(sim)
	_check(c.atk == 18, "嗜血 floor: 13 missing (9.3%) -> 0 档, atk18")
	c.hp = 126
	blood.on_tick(sim)
	_check(c.atk == 20, "嗜血 boundary: 14 missing (10.0%) -> 1 档, atk20")
	sim.deal_damage(foe, c, 28)  # 126-28=98, missing42 -> floor(420/140)=3
	# round(18*0.10*3)=round5.4=5 ->23
	_check(c.hp == 98 and c.atk == 23, "嗜血 3 档: missing42 -> atk18+5=23")
	sim.heal(foe, c, 100)
	_check(c.hp == 140 and c.atk == 18, "heal to full lowers 嗜血 back to base atk18")
	# 4恶魔 + 猩红战靴：每档攻速 4% + 8% = 12%，回血下降
	var d2 := _new_sim(32)
	var sim2: BattleSim = d2["sim"]
	var blood2: BloodRules = d2["blood"]
	blood2.force_demon_tier = 2
	var demon := _mk("CH_016", 0, 0, 1, 1, ["EQP_029"])
	var foe2 := _dummy(1, 5, 1, 1000)
	sim2.add_unit(demon); sim2.add_unit(foe2)
	sim2.start_battle()
	# 草鞋 +10% 攻速 => 10 / 1.1
	var base_speed := demon.atk_speed
	_check(_near(base_speed, 10.0 / 1.10, 0.0002), "boots base speed=10/1.1")
	sim2.deal_damage(foe2, demon, 10)  # 100->90 => 1档；4恶魔4%+靴8%=12%
	_check(_near(demon.atk_speed, base_speed / 1.12, 0.0005),
		"4-demon+boots at 10% missing: speed +12% (interval /1.12)")
	sim2.heal(foe2, demon, 10)
	_check(_near(demon.atk_speed, base_speed, 0.0005),
		"heal to full restores attack speed to base")
	demon.hp = 91
	blood2.on_tick(sim2)
	_check(_near(demon.atk_speed, base_speed, 0.0005),
		"9% missing floors to 0档 -> base speed")
	demon.hp = 90
	blood2.on_tick(sim2)
	_check(_near(demon.atk_speed, base_speed / 1.12, 0.0005),
		"10% missing -> 1档 -> /1.12")
	demon.hp = 80
	blood2.on_tick(sim2)
	_check(_near(demon.atk_speed, base_speed / 1.24, 0.0005),
		"20% missing -> 2档 (12%/档) -> /1.24")
	# 只有恶魔吃 4 恶魔攻速；靴子给非恶魔只 +8%/档
	var d3 := _new_sim(33)
	var sim3: BattleSim = d3["sim"]
	var blood3: BloodRules = d3["blood"]
	blood3.force_demon_tier = 2
	var human := _mk("CH_001", 0, 0, 1, 1, ["EQP_029"])
	var foe3 := _dummy(1, 5, 1, 1000)
	sim3.add_unit(human); sim3.add_unit(foe3)
	sim3.start_battle()
	var hbase := human.atk_speed  # 8 / 1.1
	sim3.deal_damage(foe3, human, 60)  # 120->60 => 50% =>5档; only boots +40%
	_check(_near(human.atk_speed, hbase / 1.40, 0.0005),
		"non-demon with 猩红战靴: 5档 ×8%=+40% only")
	# 战斗结束清理恢复
	var before_clear := human.atk_speed
	blood3.clear_battle_effects(sim3)
	_check(_near(human.atk_speed, hbase, 0.0005) and not _near(before_clear, hbase, 0.001),
		"clear_battle_effects restores dynamic attack speed")


func _test_lifesteal_weapons_relics() -> void:
	# 4恶魔25% + 饮血剑25% =50%，走 heal 触发常青盾
	var d := _new_sim(41, ["vitality"])
	var sim: BattleSim = d["sim"]
	var blood: BloodRules = d["blood"]
	blood.force_demon_tier = 2
	var demon := _mk("CH_016", 0, 0, 1, 1, ["EQP_028", "EQP_025"])
	var foe := _dummy(1, 5, 1, 1000)
	sim.add_unit(demon); sim.add_unit(foe)
	sim.start_battle()
	_check(_near(demon.lifesteal, 0.50, 0.0001), "4-demon + 饮血剑 lifesteal = 25%+25%=50%")
	demon.hp = 50
	sim.deal_damage(demon, foe, 100)
	# 实际100 -> heal50 (hp50→100/140) -> 常青盾 +50% = maxhp+25, hp+25 =>125/165
	_check(demon.hp == 125 and demon.max_hp == 165 and demon.stacked_hp == 25,
		"lifesteal 50 triggers heal() and 常青盾 50%: +25 max hp/current hp")
	# 非恶魔只有饮血剑25%；溢出击杀按实际伤害10算
	var d2 := _new_sim(42)
	var sim2: BattleSim = d2["sim"]
	var blood2: BloodRules = d2["blood"]
	blood2.force_demon_tier = 2
	var knight := _mk("CH_001", 0, 0, 1, 1, ["EQP_028"])
	var low := _dummy(1, 5, 1, 10)
	sim2.add_unit(knight); sim2.add_unit(low)
	sim2.start_battle()
	knight.hp = 50
	sim2.deal_damage(knight, low, 100)
	# actual_loss10 -> round(10*0.25)=2.5→3，hp53
	_check(not low.is_alive() and knight.hp == 53 and _near(knight.lifesteal, 0.25, 0.0001),
		"non-demon 饮血剑 25%; overkill counts actual10 -> heal3")
	# 4恶魔吸血对诅咒伤害同样生效（在 curse 单测覆盖，这里测施加者已死不回血）
	var d3 := _new_sim(43)
	var sim3: BattleSim = d3["sim"]
	var blood3: BloodRules = d3["blood"]
	blood3.force_demon_tier = 2
	var dead := _mk("CH_016", 0, 0, 0, 1, ["EQP_028"])
	var t3 := _dummy(1, 5, 1, 1000)
	sim3.add_unit(dead); sim3.add_unit(t3)
	sim3.start_battle()
	dead.hp = 50
	sim3.deal_damage(dead, t3, 100)
	_check(dead.hp == 100, "pre-kill lifesteal 50 on100 -> hp50+50=100")
	# 血月石：每名恶魔每场首次低于30%回复25%最大生命
	var d4 := _new_sim(44)
	var sim4: BattleSim = d4["sim"]
	var blood4: BloodRules = d4["blood"]
	blood4.force_demon_tier = 0
	sim4.relics_by_side[0] = ["REL_007"]
	var dem := _mk("CH_016", 0, 0, 1)  # 100 HP
	var nondem := _mk("CH_001", 0, 0, 2)  # 120 HP
	var e4 := _dummy(1, 5, 1, 1000)
	sim4.add_unit(dem); sim4.add_unit(nondem); sim4.add_unit(e4)
	sim4.start_battle()
	sim4.deal_damage(e4, dem, 71)  # hp29 < 30 -> heal round(100*25%)=25 ->54
	_check(dem.hp == 54 and blood4._bloodmoon_used.get(dem, false) == true,
		"血月石 first below30%: 29 + heal25 = 54")
	sim4.deal_damage(e4, dem, 20)  # hp34 >30
	sim4.deal_damage(e4, dem, 10)  # hp24 <30 again but already used -> no heal
	_check(dem.hp == 24, "血月石 once per demon per battle")
	sim4.deal_damage(e4, nondem, 100)  # hp20 <30% but non-demon
	_check(nondem.hp == 20, "血月石 does not heal non-demons")
	# 恶魔转：普攻 +30%，每次普攻扣 1% 最大生命（至少1点）
	var d5 := _new_sim(45)
	var sim5: BattleSim = d5["sim"]
	var blood5: BloodRules = d5["blood"]
	var k5 := _mk("CH_001", 0, 0, 1, 1, ["EQP_031"])
	var e5 := _dummy(1, 5, 1, 1000)
	sim5.add_unit(k5); sim5.add_unit(e5)
	sim5.start_battle()
	k5.crit_chance = 0.0
	sim5._attack(k5, e5)
	# atk20 *1.30 = 26；1% of120 =1
	_check(k5.hp == 119 and e5.hp == 1000 - 26 and blood5.paid_total(k5) == 1,
		"恶魔转 basic: pay1 HP (1% of120) and deal 20×1.30=26")
	sim5._attack(k5, e5)
	_check(k5.hp == 118 and e5.hp == 1000 - 52, "恶魔转 basic 2: pay1 and deal26 again")
	# 战斗结束清理：动态攻击/攻速/吸血恢复
	var d6 := _new_sim(46, ["curse"])
	var sim6: BattleSim = d6["sim"]
	var blood6: BloodRules = d6["blood"]
	blood6.force_demon_tier = 2
	var b6 := _mk("CH_041", 0, 0, 1, 1, ["EQP_028", "EQP_029"])
	var e6 := _dummy(1, 5, 1, 5000)
	sim6.add_unit(b6); sim6.add_unit(e6)
	sim6.start_battle()
	var base_atk := b6.atk
	var base_spd := b6.atk_speed
	sim6.deal_damage(e6, b6, 24)  # 140-24=116，missing24/140=1 档
	blood6.on_tick(sim6)
	# 饮血剑(铁剑原料)使开战 atk=18+5=23；116/140 缺24 -> 1档；round(23*0.10*1)=round2.3=2
	_check(b6.atk == base_atk + 2 and not _near(b6.atk_speed, base_spd),
		"setup: 嗜血 +2 atk (base23×10%×1档) and speed boost active before clear")
	blood6.clear_battle_effects(sim6)
	_check(b6.atk == base_atk and _near(b6.atk_speed, base_spd, 0.0005)
		and _near(b6.lifesteal, 0.0, 0.0001),
		"clear_battle_effects restores atk/speed/lifesteal exactly")
	# 50 seeds stable/deterministic (blood side)
	var ok := true
	for seed: int in 50:
		var s1 := _build_battle(seed)
		var w1 := s1.run()
		var sig1 := _sig(s1)
		var s2 := _build_battle(seed)
		var w2 := s2.run()
		var sig2 := _sig(s2)
		if w1 < -1 or w1 > 1 or s1.tick > BattleSim.MAX_TICKS or w1 != w2 or sig1 != sig2:
			ok = false
	_check(ok, "50 seeds blood battles end stably and same seed identical")


func _test_smoke() -> void:
	# 没有术士/恶魔时新规则不改变旧结果与 RNG 顺序
	var a := _build_plain(false, 71)
	var b := _build_plain(true, 71)
	_check(a.run() == b.run() and _sig(a) == _sig(b),
		"no demons/warlocks: adding Curse/Blood rules leaves result identical")


func _build_plain(extra_rules: bool, seed: int) -> BattleSim:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.bounds = Rect2i(0, 0, 8, 4)
	for r: BattleRule in [EquipRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(), UndeadRules.new(), RelicRules.new()]:
		sim.rules.append(r)
	if extra_rules:
		sim.rules.append(CurseRules.new())
		sim.rules.append(BloodRules.new())
	var ids0 := ["CH_001", "CH_006", "CH_003", "CH_040", "CH_007", "CH_039"]
	var ids1 := ["CH_010", "CH_012", "CH_017", "CH_021", "CH_027", "CH_028"]
	for i: int in ids0.size():
		sim.add_unit(_mk(str(ids0[i]), 0, 2, i % 4))
		sim.add_unit(_mk(str(ids1[i]), 1, 5, i % 4))
	return sim


func _build_battle(seed: int) -> BattleSim:
	var sim := BattleSim.new(seed + 700)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.bounds = Rect2i(0, 0, 8, 4)
	for r: BattleRule in [EquipRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(), CurseRules.new(), BloodRules.new(), UndeadRules.new(), RelicRules.new()]:
		sim.rules.append(r)
	var ids0 := ["CH_016", "CH_008", "CH_033", "CH_026", "CH_041", "CH_001"]
	var ids1 := ["CH_036", "CH_032", "CH_012", "CH_017", "CH_010", "CH_007"]
	sim.relics_by_side[0] = ["REL_005"]
	sim.relics_by_side[1] = ["REL_007"]
	for i: int in ids0.size():
		sim.add_unit(_mk(str(ids0[i]), 0, 2, i % 4))
		sim.add_unit(_mk(str(ids1[i]), 1, 5, i % 4))
	return sim


func _sig(sim: BattleSim) -> String:
	var parts := PackedStringArray()
	parts.append("%d" % sim.tick)
	for u: BattleUnit in sim.units:
		parts.append("%s:%d:%d:%d:%d:%d" % [u.id, u.side, u.hp, u.max_hp, u.mana, u.star])
	return "|".join(parts)
