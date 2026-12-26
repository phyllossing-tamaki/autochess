# -*- coding: utf-8 -*-
## 守誓通用装备单测（EQP_019/020/021/038 任意角色可用，EQP_044 仍需 4 守卫）。
## godot --headless --path . -s res://scripts/dev/test_oath_gear.gd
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


func _near(a: float, b: float, eps: float = 0.0005) -> bool:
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
	e.crit_chance = 0.0
	return e


func _new_sim(seed: int, with_human: bool = false, with_oath: bool = false) -> Array:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	var equip := EquipRules.new()
	sim.rules.append(equip)
	if with_human:
		sim.rules.append(HumanRules.new())
	if with_oath:
		sim.rules.append(OathRules.new())
	return [sim, equip]


func _initialize() -> void:
	_test_shield_and_boots()
	_test_sword_mark()
	_test_reflect()
	print("oath gear: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_shield_and_boots() -> void:
	# EQP_019 承誓盾：非守卫任意角色可用（基础 160 + 小圆盾 40 = 200 → 20% = 40 盾）
	var pair := _new_sim(101)
	var sim: BattleSim = pair[0]
	var bearer := _dummy(0, 2, 1, 160)
	bearer.equips.append("EQP_019")
	var enemy := _dummy(1, 7, 3)
	sim.add_unit(bearer)
	sim.add_unit(enemy)
	sim.start_battle()
	_check(bearer.max_hp == 200 and bearer.defense == 3 and bearer.shield == 40,
		"EQP_019: any role no guards -> +40 hp/+3 def stats then 20% shield (200→40)")
	sim.deal_damage(enemy, bearer, 50)
	_check(bearer.shield == 0 and bearer.hp == 190, "EQP_019: shield absorbs 40 before hp (50→10 hp loss)")
	# 全部开战加成后：4 守卫骑士 (120+40)=160 → 守卫 +25%=200 → 盾 40（若先算盾则 32）
	var pair2 := _new_sim(102, false, true)
	var sim2: BattleSim = pair2[0]
	var k := _mk("CH_001", 0, 2, 1, 1, ["EQP_019"])
	var p := _mk("CH_006", 0, 0, 0)
	var o := _mk("CH_019", 0, 0, 1)
	var s := _mk("CH_017", 0, 0, 2)
	var en2 := _dummy(1, 7, 3)
	for u: BattleUnit in [k, p, o, s, en2]:
		sim2.add_unit(u)
	sim2.start_battle()
	_check(k.max_hp == 200 and k.hp == 200 and k.shield == 40,
		"EQP_019: shield uses final max hp after all battle-start bonuses (160→guards 200→40)")
	# 多件相加：基础 120 + 2×小圆盾 80 = 200，每件 40 → 80 盾
	var pair3 := _new_sim(103)
	var sim3: BattleSim = pair3[0]
	var b3 := _dummy(0, 2, 1, 120)
	b3.equips.append("EQP_019")
	b3.equips.append("EQP_019")
	var en3 := _dummy(1, 7, 3)
	sim3.add_unit(b3)
	sim3.add_unit(en3)
	sim3.start_battle()
	_check(b3.max_hp == 200 and b3.shield == 80, "EQP_019: two copies add shields (40×2=80)")

	# EQP_021 赴誓靴：任意角色；基础草鞋 +10% 后 10/1.1；周围 1 格 1 名存活敌人 → /1.06 + 护甲 +1
	var pairb := _new_sim(121)
	var simb: BattleSim = pairb[0]
	var equip_b: EquipRules = pairb[1]
	var b := _dummy(0, 2, 1, 1000)
	b.atk_speed = 10.0
	b.defense = 2
	b.equips.append("EQP_021")
	var e1 := _dummy(1, 3, 1)
	var e2 := _dummy(1, 4, 1)
	var e3 := _dummy(1, 7, 3)
	for u: BattleUnit in [b, e1, e2, e3]:
		simb.add_unit(u)
	simb.start_battle()
	var base_speed := 10.0 / 1.10
	_check(_near(b.atk_speed, base_speed / 1.06) and b.defense == 3,
		"EQP_021: 1 adjacent living enemy -> speed /1.06, def +1 (2→3)")
	# 第 2 名敌人走到相邻（斜角）：实时变 /1.12、护甲 +2
	e2.x = 2
	e2.y = 2
	equip_b.on_move(simb, e2)
	_check(_near(b.atk_speed, base_speed / 1.12) and b.defense == 4,
		"EQP_021: 2 adjacent living enemies -> speed /1.12, def +2 (2→4)")
	# 相邻敌人倒下：立即降回 1 名
	simb.deal_damage(null, e1, 99999)
	_check(not e1.is_alive() and _near(b.atk_speed, base_speed / 1.06) and b.defense == 3,
		"EQP_021: adjacent enemy dies -> immediately drops to 1 enemy (speed /1.06, def +1)")
	# 敌人离开 1 格：降回 0
	e2.x = 7
	e2.y = 0
	equip_b.on_move(simb, e2)
	_check(_near(b.atk_speed, base_speed) and b.defense == 2,
		"EQP_021: enemy leaves 1 cell -> speed returns base, def returns 2")
	# 敌人走进 1 格：重新生效；战斗结束清理精确还原
	e3.x = 1
	e3.y = 1
	equip_b.on_move(simb, e3)
	_check(_near(b.atk_speed, base_speed / 1.06) and b.defense == 3,
		"EQP_021: enemy enters 1 cell -> buff applies again")
	equip_b.clear_battle_effects(simb)
	simb.resolver.refresh_conditions()
	_check(_near(b.atk_speed, base_speed) and b.defense == 2,
		"EQP_021: clear_battle_effects exactly restores speed and defense")
	# 多件相加：2 件 → 基础 +20% (10/1.2)；1 名相邻敌人再 +12% → /1.12，护甲 +2
	var pairb2 := _new_sim(122)
	var simb2: BattleSim = pairb2[0]
	var b2 := _dummy(0, 2, 1, 1000)
	b2.atk_speed = 10.0
	b2.defense = 2
	b2.equips.append("EQP_021")
	b2.equips.append("EQP_021")
	var enb := _dummy(1, 3, 1)
	simb2.add_unit(b2)
	simb2.add_unit(enb)
	simb2.start_battle()
	_check(_near(b2.atk_speed, 10.0 / 1.20 / 1.12) and b2.defense == 4,
		"EQP_021: two copies add (base /1.20; 2×6%→/1.12; def +2 →4)")


func _test_sword_mark() -> void:
	# EQP_020 回誓剑：普攻命中携带者的敌人先被标记，下一次伤害 +10%；触发的那下不受影响
	var pair := _new_sim(111)
	var sim: BattleSim = pair[0]
	var bearer := _dummy(0, 2, 1, 5000)
	bearer.equips.append("EQP_020")
	var enemy := _dummy(1, 3, 1, 5000, 1)
	var ally := _dummy(0, 2, 0, 1000)
	for u: BattleUnit in [bearer, enemy, ally]:
		sim.add_unit(u)
	sim.start_battle()
	sim._attack(enemy, bearer)
	_check(bearer.hp == 4999, "EQP_020: triggering attack hits bearer normally (1 dmg)")
	sim.deal_damage(ally, enemy, 100)
	_check(enemy.hp == 5000 - 110, "EQP_020: next damage +10% (100→110)")
	# 不叠加只刷新：tick20 再次命中刷新到 50；tick49 仍 +10%；tick51 过期
	sim.tick = 20
	sim._attack(enemy, bearer)
	var hp_before := enemy.hp
	sim.deal_damage(ally, enemy, 100)
	_check(enemy.hp == hp_before - 110, "EQP_020: refresh does not stack (still +10%)")
	sim.tick = 49
	hp_before = enemy.hp
	sim.deal_damage(ally, enemy, 100)
	_check(enemy.hp == hp_before - 110, "EQP_020: active at tick 49 after refresh at 20")
	sim.tick = 51
	hp_before = enemy.hp
	sim.deal_damage(ally, enemy, 100)
	_check(enemy.hp == hp_before - 100, "EQP_020: expires after 3s (tick 51 → no bonus)")

	# 技能命中同样标记（deal_skill_damage 命中携带者）
	var pair2 := _new_sim(112)
	var sim2: BattleSim = pair2[0]
	var bearer2 := _dummy(0, 2, 1, 5000)
	bearer2.equips.append("EQP_020")
	var enemy2 := _dummy(1, 3, 1, 5000)
	var ally2 := _dummy(0, 2, 0, 1000)
	for u: BattleUnit in [bearer2, enemy2, ally2]:
		sim2.add_unit(u)
	sim2.start_battle()
	sim2.deal_skill_damage(enemy2, bearer2, 25)
	sim2.deal_damage(ally2, enemy2, 100)
	_check(bearer2.hp == 5000 - 25 and enemy2.hp == 5000 - 110,
		"EQP_020: skill hit marks enemy; next damage +10% (100→110)")

	# 直接规则伤害（deal_damage）不算普攻/技能命中，不标记
	var pair3 := _new_sim(113)
	var sim3: BattleSim = pair3[0]
	var equip3: EquipRules = pair3[1]
	var bearer3 := _dummy(0, 2, 1, 5000)
	bearer3.equips.append("EQP_020")
	var enemy3 := _dummy(1, 3, 1, 5000)
	var ally3 := _dummy(0, 2, 0, 1000)
	for u: BattleUnit in [bearer3, enemy3, ally3]:
		sim3.add_unit(u)
	sim3.start_battle()
	sim3.deal_damage(enemy3, bearer3, 25)
	sim3.deal_damage(ally3, enemy3, 100)
	_check(equip3.hit_vuln_for(enemy3, 0, 0) == 0.0 and enemy3.hp == 5000 - 100,
		"EQP_020: direct deal_damage does not mark (100→100)")

	# 与猎印按相加：+10% +10% = +20%（100→120，不是 121）
	var pair4 := _new_sim(114, true, false)
	var sim4: BattleSim = pair4[0]
	var human4: HumanRules = null
	for r: BattleRule in sim4.rules:
		if r is HumanRules:
			human4 = r as HumanRules
	var bearer4 := _dummy(0, 2, 1, 5000)
	bearer4.equips.append("EQP_020")
	var enemy4 := _dummy(1, 3, 1, 5000, 1)
	var ally4 := _dummy(0, 2, 0, 1000)
	var hunter4 := _mk("CH_040", 0, 1, 1)
	for u: BattleUnit in [bearer4, enemy4, ally4, hunter4]:
		sim4.add_unit(u)
	sim4.start_battle()
	human4.after_attack(sim4, hunter4, enemy4, 0)
	sim4._attack(enemy4, bearer4)
	sim4.deal_damage(ally4, enemy4, 100)
	_check(enemy4.hp == 5000 - 120, "EQP_020 + 猎印 additive: +10%+10% = +20% (100→120)")

	# 4 守卫承担让 deal_damage 提前返回：普攻命中守卫仍标记一次
	var pair5 := _new_sim(115, false, true)
	var sim5: BattleSim = pair5[0]
	var k5 := _mk("CH_001", 0, 2, 1, 1, ["EQP_020"])
	var p5 := _mk("CH_006", 0, 0, 0)
	var o5 := _mk("CH_019", 0, 0, 1)
	var s5 := _mk("CH_017", 0, 0, 2)
	var enemy5 := _dummy(1, 3, 1, 5000, 1)
	var ally5 := _dummy(0, 2, 0, 1000)
	for u: BattleUnit in [k5, p5, o5, s5, enemy5, ally5]:
		sim5.add_unit(u)
	sim5.start_battle()
	sim5._attack(enemy5, k5)
	sim5.deal_damage(ally5, enemy5, 100)
	_check(enemy5.hp == 5000 - 110, "EQP_020: marks once even when 4-guard cover skips deal_damage")


func _test_reflect() -> void:
	# EQP_038 不渝之誓：受普攻反伤 2% 最大生命，无视护甲，护盾可挡，统计归携带者
	var pair := _new_sim(131)
	var sim: BattleSim = pair[0]
	var bearer := _dummy(0, 2, 1, 160)
	bearer.equips.append("EQP_038")
	var enemy := _dummy(1, 3, 1, 1000, 10)
	enemy.defense = 999
	sim.add_unit(bearer)
	sim.add_unit(enemy)
	sim.start_battle()
	# 携带者 160+40=200；自身 +3 护甲 → 攻击 10 造成 round(10×10/13)=8；反伤 round(200×2%)=4
	sim._attack(enemy, bearer)
	_check(bearer.max_hp == 200 and bearer.defense == 3 and bearer.hp == 192,
		"EQP_038: inherits 小圆盾+铁剑 stats (200 hp/3 def), takes 8 basic damage")
	_check(enemy.hp == 996 and bearer.damage_dealt == 4 and enemy.damage_taken == 4,
		"EQP_038: basic hit reflects 2% max hp (4), ignores 999 armor, credited to bearer")
	# 技能伤害反伤 12%（200×12%=24）；目标护盾 10 可挡：盾 0、血 -14，统计 14
	var pair2 := _new_sim(132)
	var sim2: BattleSim = pair2[0]
	var bearer2 := _dummy(0, 2, 1, 160)
	bearer2.equips.append("EQP_038")
	var enemy2 := _dummy(1, 3, 1, 1000, 10)
	enemy2.shield = 10
	sim2.add_unit(bearer2)
	sim2.add_unit(enemy2)
	sim2.start_battle()
	sim2.deal_skill_damage(enemy2, bearer2, 30)
	_check(bearer2.hp == 200 - 30 and enemy2.shield == 0 and enemy2.hp == 1000 - 14
		and bearer2.damage_dealt == 14,
		"EQP_038: skill hit reflects 12% (24), enemy shield absorbs 10 → 14 hp/stat")
	# 普攻被护盾全挡也算命中：携带者盾 100 挡掉 8，仍反伤 4
	var pair3 := _new_sim(133)
	var sim3: BattleSim = pair3[0]
	var bearer3 := _dummy(0, 2, 1, 160)
	bearer3.equips.append("EQP_038")
	var enemy3 := _dummy(1, 3, 1, 1000, 10)
	sim3.add_unit(bearer3)
	sim3.add_unit(enemy3)
	sim3.start_battle()
	bearer3.shield = 100
	sim3._attack(enemy3, bearer3)
	_check(bearer3.hp == 200 and bearer3.shield == 92 and enemy3.hp == 996,
		"EQP_038: shield fully absorbs basic hit (shield 92) yet still reflects 4")
	# 携带者被这一下打倒：仍反伤一次
	var pair4 := _new_sim(134)
	var sim4: BattleSim = pair4[0]
	var bearer4 := _dummy(0, 2, 1, 160)
	bearer4.equips.append("EQP_038")
	var enemy4 := _dummy(1, 3, 1, 1000, 10)
	sim4.add_unit(bearer4)
	sim4.add_unit(enemy4)
	sim4.start_battle()
	bearer4.hp = 1
	sim4._attack(enemy4, bearer4)
	_check(not bearer4.is_alive() and enemy4.hp == 996,
		"EQP_038: bearer killed by the hit still reflects once (4)")
	# 双方都有 EQP_038：反伤不再触发对方反伤
	var pair5 := _new_sim(135)
	var sim5: BattleSim = pair5[0]
	var bearer5 := _dummy(0, 2, 1, 160)
	bearer5.equips.append("EQP_038")
	var enemy5 := _dummy(1, 3, 1, 300, 10)
	enemy5.equips.append("EQP_038")
	sim5.add_unit(bearer5)
	sim5.add_unit(enemy5)
	sim5.start_battle()
	# 攻击者 300+40=340 最大生命，攻击 10+5=15 对护甲 3 造成 round(15×10/13)=12
	sim5._attack(enemy5, bearer5)
	_check(bearer5.hp == 200 - 12 and enemy5.hp == 340 - 4,
		"EQP_038: both sides reflect; enemy takes 4 but does not reflect back (bearer -12 only)")
	# 反伤不触发对方的普攻/技能命中效果（回誓剑不标记）
	var pair6 := _new_sim(136)
	var sim6: BattleSim = pair6[0]
	var equip6: EquipRules = pair6[1]
	var bearer6 := _dummy(0, 2, 1, 160)
	bearer6.equips.append("EQP_038")
	var enemy6 := _dummy(1, 3, 1, 5000, 1)
	enemy6.equips.append("EQP_020")
	sim6.add_unit(bearer6)
	sim6.add_unit(enemy6)
	sim6.start_battle()
	sim6._attack(enemy6, bearer6)
	var hp_before := bearer6.hp
	sim6.deal_damage(enemy6, bearer6, 100)
	_check(equip6.hit_vuln_for(bearer6, 1, 0) == 0.0 and bearer6.hp == hp_before - 100,
		"EQP_038: reflect does not trigger EQP_020 hit effect (no mark on bearer)")

	# 诅咒 / 直接规则伤害 / 献血不触发反伤
	var pair7 := _new_sim(137)
	var sim7: BattleSim = pair7[0]
	var bearer7 := _dummy(0, 2, 1, 160)
	bearer7.equips.append("EQP_038")
	var enemy7 := _dummy(1, 3, 1, 1000, 10)
	sim7.add_unit(bearer7)
	sim7.add_unit(enemy7)
	sim7.start_battle()
	sim7.deal_curse_damage(enemy7, bearer7, 10)
	sim7.deal_damage(enemy7, bearer7, 20)
	sim7.notify_skill_hit(enemy7, bearer7)
	bearer7.hp -= 5
	_check(bearer7.hp == 200 - 10 - 20 - 5 and enemy7.hp == 1000,
		"EQP_038: curse/direct rule damage/skill-notify/direct hp loss trigger no reflect")
	# 献血（BloodRules.pay_blood）不触发反伤
	var sim8 := BattleSim.new(138)
	sim8.resolver = EffectResolver.new(RuleData.table("effects"))
	sim8.rules.append(EquipRules.new())
	var blood := BloodRules.new()
	sim8.rules.append(blood)
	var bearer8 := _dummy(0, 2, 1, 160)
	bearer8.equips.append("EQP_038")
	var enemy8 := _dummy(1, 3, 1, 1000, 10)
	sim8.add_unit(bearer8)
	sim8.add_unit(enemy8)
	sim8.start_battle()
	var paid := blood.pay_blood(sim8, bearer8, 10)
	_check(paid == 10 and bearer8.hp == 190 and enemy8.hp == 1000,
		"EQP_038: blood payment (pay_blood 10) triggers no reflect")
	# 反击（OathRules deal_damage）不触发反伤
	var pair9 := _new_sim(139, false, true)
	var sim9: BattleSim = pair9[0]
	var k9 := _mk("CH_001", 0, 2, 1)
	var p9 := _mk("CH_006", 0, 0, 0)
	var o9 := _mk("CH_019", 0, 0, 1)
	var s9 := _mk("CH_017", 0, 0, 2)
	var bearer9 := _dummy(1, 3, 1, 160)
	bearer9.equips.append("EQP_038")
	var source9 := _dummy(1, 0, 3, 1000)
	for u: BattleUnit in [k9, p9, o9, s9, bearer9, source9]:
		sim9.add_unit(u)
	sim9.start_battle()
	# 4 守卫骑士 150 血，门槛 60；受 60 触发反击 25%→15 打相邻 bearer9
	sim9.deal_damage(source9, k9, 60)
	_check(k9.hp == 90 and bearer9.hp == 200 - 15,
		"EQP_038: oath counter (15) hits bearer but does not trigger reflect (k stays 90)")
	# 附加伤害（EQP_017 噬魂矛）不额外触发反伤
	var pair10 := _new_sim(140)
	var sim10: BattleSim = pair10[0]
	var bearer10 := _dummy(0, 2, 1, 160)
	bearer10.equips.append("EQP_038")
	var enemy10 := _dummy(1, 3, 1, 1000, 10)
	enemy10.equips.append("EQP_017")
	sim10.add_unit(bearer10)
	sim10.add_unit(enemy10)
	sim10.start_battle()
	sim10.ashes[1] = 1
	sim10._attack(enemy10, bearer10)
	_check(enemy10.hp == 1000 - 4, "EQP_038: EQP_017 extra damage triggers no extra reflect (only 4)")
	# 火球溅射不触发反伤（主目标有 EQP_038 才反）
	var pair11 := _new_sim(141, true, false)
	var sim11: BattleSim = pair11[0]
	var human11: HumanRules = null
	for r: BattleRule in sim11.rules:
		if r is HumanRules:
			human11 = r as HumanRules
	var mage := _mk("CH_003", 1, 4, 1)
	var main_tgt := _dummy(0, 3, 1, 500)
	var bearer11 := _dummy(0, 2, 1, 160)
	bearer11.equips.append("EQP_038")
	for u: BattleUnit in [mage, main_tgt, bearer11]:
		sim11.add_unit(u)
	sim11.start_battle()
	var mage_hp := mage.hp
	var main_hp := main_tgt.hp
	var bearer_hp := bearer11.hp
	human11._cast_mage(sim11, mage)
	_check(mage.hp == mage_hp and main_tgt.hp < main_hp and bearer11.hp < bearer_hp,
		"EQP_038: fireball splash hits bearer but triggers no reflect (mage hp unchanged)")

	# 4 守卫承担让 deal_damage 提前返回：技能命中守卫仍反伤一次
	var pair12 := _new_sim(142, false, true)
	var sim12: BattleSim = pair12[0]
	var oath12: OathRules = null
	for r: BattleRule in sim12.rules:
		if r is OathRules:
			oath12 = r as OathRules
	var k12 := _mk("CH_001", 0, 2, 1, 1, ["EQP_038"])
	var p12 := _mk("CH_006", 0, 0, 0)
	var o12 := _mk("CH_019", 0, 0, 1)
	var s12 := _mk("CH_017", 0, 0, 2)
	var enemy12 := _dummy(1, 3, 1, 1000, 10)
	for u: BattleUnit in [k12, p12, o12, s12, enemy12]:
		sim12.add_unit(u)
	sim12.start_battle()
	# 骑士 120+40=160 → 守卫 +25%=200；技能 12%=24；受 10 伤 → 誓言 10
	sim12.deal_skill_damage(enemy12, k12, 10)
	_check(k12.max_hp == 200 and k12.hp == 190 and enemy12.hp == 1000 - 24
		and k12.damage_dealt == 24 and oath12.get_oath(k12) == 10,
		"EQP_038: 4-guard guard hit by skill (deal_damage early return) reflects 24 once, oath only 10")
	# 反伤打到 4 守卫目标：不被承担、不给誓言（直接扣血，统计归携带者）
	var pair13 := _new_sim(143, false, true)
	var sim13: BattleSim = pair13[0]
	var oath13: OathRules = null
	for r: BattleRule in sim13.rules:
		if r is OathRules:
			oath13 = r as OathRules
	var bearer13 := _dummy(0, 2, 1, 160)
	bearer13.equips.append("EQP_038")
	var g1 := _mk("CH_001", 1, 3, 1)
	var g2 := _mk("CH_006", 1, 4, 1)
	var g3 := _mk("CH_019", 1, 7, 0)
	var g4 := _mk("CH_017", 1, 7, 1)
	for u: BattleUnit in [bearer13, g1, g2, g3, g4]:
		sim13.add_unit(u)
	sim13.start_battle()
	sim13._attack(g1, bearer13)
	_check(g1.hp == 150 - 4 and g2.hp == 225 and g3.hp == 169 and g4.hp == 156
		and oath13.get_oath(g1) == 0,
		"EQP_038: reflect bypasses 4-guard cover and gives no oath (g1 -4, g2/g3/g4 full, oath 0)")
	# 来源已倒下则不触发反伤（反击先杀死攻击者）
	var pair14 := _new_sim(144, false, true)
	var sim14: BattleSim = pair14[0]
	var oath14: OathRules = null
	for r: BattleRule in sim14.rules:
		if r is OathRules:
			oath14 = r as OathRules
	var k14 := _mk("CH_001", 0, 2, 1, 1, ["EQP_038"])
	var p14 := _mk("CH_006", 0, 0, 0)
	var o14 := _mk("CH_019", 0, 0, 1)
	var s14 := _mk("CH_017", 0, 0, 2)
	var enemy14 := _dummy(1, 3, 1, 1000, 10)
	for u: BattleUnit in [k14, p14, o14, s14, enemy14]:
		sim14.add_unit(u)
	sim14.start_battle()
	# 骑士 200 血，门槛 80；先受 79 → 誓言 79；敌人 1 血，再普攻打出反击杀敌
	sim14.deal_damage(enemy14, k14, 79)
	enemy14.hp = 1
	sim14._attack(enemy14, k14)
	_check(not enemy14.is_alive() and k14.is_alive() and oath14.counter_count(k14) == 1
		and k14.damage_dealt == oath14.counter_damage(k14),
		"EQP_038: source dies to counter before reflect hook -> no reflect credited")
