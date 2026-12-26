# -*- coding: utf-8 -*-
## 叠生命系规则单测（vitality_rules）。
## godot --headless --path . -s res://scripts/dev/test_vitality_rules.gd
extends SceneTree

var _pass := 0
var _fail := 0

class CountRule extends BattleRule:
	var heals: int = 0
	var after_attacks: int = 0
	func on_heal(_sim: BattleSim, _src: Variant, _t: BattleUnit, _a: int, _o: int) -> void:
		heals += 1
	func after_attack(_sim: BattleSim, _a: BattleUnit, _t: BattleUnit, _d: int) -> void:
		after_attacks += 1


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _mk(id: String, side: int, x: int = 0, y: int = 0, equips: Array = []) -> BattleUnit:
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


func _new_sim(seed: int = 1, with_undead: bool = false) -> Array:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.rules.append(EquipRules.new())
	var human := HumanRules.new()
	sim.rules.append(human)
	var vit := VitalityRules.new()
	sim.rules.append(vit)
	if with_undead:
		sim.rules.append(UndeadRules.new())
	return [sim, vit, human]


func _initialize() -> void:
	_test_evergreen_and_cup()
	_test_giant_heart()
	_test_guard_trans_and_bear()
	_test_giant_blood_and_perm_fields()
	print("vitality rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_evergreen_and_cup() -> void:
	# 常青盾：每次受到治疗，最大生命 + 治疗量的 50%（溢出也算）；不算治疗
	var pair := _new_sim(11)
	var sim: BattleSim = pair[0]
	var vit: VitalityRules = pair[1]
	var cnt := CountRule.new()
	sim.rules.append(cnt)
	var u := _mk("CH_001", 0, 0, 0, ["EQP_025"])
	var e := _dummy(1, 5, 0)
	sim.add_unit(u); sim.add_unit(e)
	sim.start_battle()
	# Equip stats 小圆盾 +40 hp => start_max 160
	_check(u.max_hp == 160 and u.start_max_hp == 160, "EQP_025 常青盾 inherits 小圆盾 hp+40 (160)")
	u.hp = 150  # 缺 10
	var heals_before := cnt.heals
	sim.heal(u, u, 50)
	# 实际回复 10 + 溢出 40 = 50 => 常青盾 50% => +25 最大生命（走 gain_max_hp 不再触发 heal）
	_check(u.max_hp == 185 and u.stacked_hp == 25 and u.hp == 185,
		"EQP_025 常青盾: heal 50 (overflow40) gives +25 max hp via gain_max_hp")
	_check(cnt.heals == heals_before + 1, "gain_max_hp from 常青盾 does not fire on_heal again")
	# 满血治疗：actual=0, overflow=50 也算，50% => +25；上限 100% start_max=160
	sim.heal(u, u, 50)
	_check(u.max_hp == 210 and u.stacked_hp == 50, "EQP_025 counts overflow-only heal too")
	for i: int in 20:
		sim.heal(u, u, 50)
	_check(u.stacked_hp == 160 and u.max_hp == 320,
		"stacked_hp capped at 100% of start_max_hp (160), max_hp 320")
	var capped_max := u.max_hp
	sim.heal(u, u, 50)
	_check(u.max_hp == capped_max, "常青盾 cannot exceed stacked cap")

	# 祈愿圣杯：普攻额外 +10 法力
	var pair2 := _new_sim(12)
	var sim2: BattleSim = pair2[0]
	var cup := _mk("CH_006", 0, 0, 0, ["EQP_024"])
	var foe := _dummy(1, 1, 0)
	sim2.add_unit(cup); sim2.add_unit(foe)
	sim2.start_battle()
	# 初始法力 += 20 (水晶球)
	var mana0 := cup.mana
	sim2._attack(cup, foe)
	# 初始 20（水晶球）+ 普攻 10 + 圣杯 10 = 40
	_check(mana0 == 20 and cup.mana == 40, "EQP_024 祈愿圣杯: basic attack grants extra 10 mana (10+10+initial20)")
	var plain := _mk("CH_006", 0, 0, 0)
	var pair3 := _new_sim(13)
	var sim3: BattleSim = pair3[0]
	var foe3 := _dummy(1, 1, 0)
	sim3.add_unit(plain); sim3.add_unit(foe3)
	sim3.start_battle()
	sim3._attack(plain, foe3)
	_check(plain.mana == 10, "basic attack without cup gives 10 mana")


func _test_giant_heart() -> void:
	# 巨像之心：最大生命每比开战时多 40，攻击 +5；变少时重算不低于 0
	var pair := _new_sim(21)
	var sim: BattleSim = pair[0]
	var vit: VitalityRules = pair[1]
	var u := _mk("CH_006", 0, 0, 0, ["EQP_039"])
	var e := _dummy(1, 5, 0)
	sim.add_unit(u); sim.add_unit(e)
	sim.start_battle()
	# 巨像之心原料：祈愿圣杯(水晶球 mana+20)+常青盾(小圆盾 def+3 hp+40) => 180+40=220
	_check(u.start_max_hp == 220 and u.atk == 18, "EQP_039 巨像之心 inherits ingredients stats (hp220, atk18)")
	sim.gain_max_hp(u, 60)
	vit.refresh(sim)
	# 60/40=1 档 ×5 攻击 → 18+5=23
	_check(vit.giant_bonus(u) == 5 and u.atk == 23, "giant heart: +60 max hp => +5 atk (23)")
	sim.gain_max_hp(u, 70)
	vit.refresh(sim)
	# 共 +130 → floor(130/40)=3 档 ×5=15 → 18+15=33
	_check(vit.giant_bonus(u) == 15 and u.atk == 33, "giant heart: +130 max hp => +15 atk (33)")
	sim.gain_max_hp(u, -100)
	vit.refresh(sim)
	_check(vit.giant_bonus(u) == 0 and u.atk == 18, "giant heart: max hp shrink recalculates, atk bonus down to 0")


func _test_guard_trans_and_bear() -> void:
	# 守卫转：获得守卫羁绊 + 每次攻击附加最大生命 2% 伤害；不触发 after_attack 递归
	var pair := _new_sim(31)
	var sim: BattleSim = pair[0]
	var vit: VitalityRules = pair[1]
	var cnt := CountRule.new()
	sim.rules.append(cnt)
	var bear := _mk("CH_029", 0, 1, 1, ["EQP_040"])
	var foe := _dummy(1, 2, 1, 5000, 0)
	sim.add_unit(bear); sim.add_unit(foe)
	sim.start_battle()
	_check(SynergyCalculator.unit_has_trait(bear, "class", "守卫", RuleData.table("characters")),
		"EQP_040 守卫转 grants guard trait")
	bear.atk = 10
	bear.max_hp = 200
	bear.hp = 200
	bear.crit_chance = 0.0
	foe.defense = 0
	var before_attacks := cnt.after_attacks
	sim._attack(bear, foe)
	# 普攻 10 + 附加 2%*200=4 => 14；只触发 1 次 after_attack（附加伤害不递归）
	_check(foe.hp == 5000 - 14, "EQP_040: attack adds 2% max hp damage (10+4)")
	_check(cnt.after_attacks == before_attacks + 1, "extra max-hp damage does not trigger after_attack again")
	# 不受护甲影响
	foe.defense = 100
	var hp_before := foe.hp
	sim._attack(bear, foe)
	var base_only := int(round(10.0 * (1.0 - 100.0 / 110.0)))
	_check(foe.hp <= hp_before - 4 and foe.hp >= hp_before - (base_only + 5),
		"EQP_040 extra damage ignores armor (still adds ~4)")
	foe.defense = 0

	# 巨熊战士：巨熊化 60 法力 8 秒，最大生命+50% / 攻击+100%，期间不回法力；结束还原且不致死
	var pair2 := _new_sim(32)
	var sim2: BattleSim = pair2[0]
	var vit2: VitalityRules = pair2[1]
	var b2 := _mk("CH_029", 0, 1, 1, ["EQP_024"])
	var foe2 := _dummy(1, 2, 1, 100000, 10)
	sim2.add_unit(b2); sim2.add_unit(foe2)
	sim2.start_battle()
	var base_max := b2.max_hp
	var base_atk := b2.atk
	_check(base_max == 155 and base_atk == 23 and b2.max_mana == 60 and b2.skill_id == "SKL_016",
		"CH_029 巨熊战士 data: mana60, skill SKL_016")
	sim2._resolve_cast(b2)
	var form_max := base_max + int(round(float(base_max) * 0.5))
	var form_atk := base_atk + int(round(float(base_atk) * 1.0))
	_check(b2.max_hp == form_max and b2.atk == form_atk and b2.hp == form_max
		and b2.no_mana_gain and vit2.is_bear_active(b2),
		"巨熊化: max hp +50% and atk +100%, no mana gain flag")
	# 期间不回法力：自然、普攻、受击、圣杯
	b2.mana = 0
	b2.mana_regen = 1.0
	sim2._apply_mana_regen(b2)
	sim2._attack(b2, foe2)
	sim2.deal_damage(foe2, b2, 10)
	sim2.heal(b2, b2, 0)
	_check(b2.mana == 0, "巨熊化期间 natural/attack/hurt/cup grant no mana")
	# 伤害后 hp 降至 100（< 还原后的 base_max），结束时不致死且保留 100
	b2.hp = 100
	sim2.tick = int(vit2.bear_until(b2)) + 1
	vit2.on_tick(sim2)
	_check(b2.max_hp == base_max and b2.atk == base_atk and b2.hp == 100
		and not b2.no_mana_gain and not vit2.is_bear_active(b2),
		"巨熊化 ends: exact max hp/atk restore, hp above cap trimmed without dying")

	# 变身中倒下：清掉变身（不保留最大生命/攻击加成）
	var pair3 := _new_sim(33)
	var sim3: BattleSim = pair3[0]
	var vit3: VitalityRules = pair3[1]
	var b3 := _mk("CH_029", 0, 1, 1)
	var foe3 := _dummy(1, 2, 1, 100000, 0)
	sim3.add_unit(b3); sim3.add_unit(foe3)
	sim3.start_battle()
	var bm3 := b3.max_hp
	var ba3 := b3.atk
	sim3._resolve_cast(b3)
	sim3.deal_damage(foe3, b3, 99999)
	_check(not b3.is_alive() and b3.max_hp == bm3 and b3.atk == ba3
		and not b3.no_mana_gain and not vit3.is_bear_active(b3),
		"death during 巨熊化 clears transform and restores base stats")
	# 复生清掉：直接触发 on_revive 时若仍 active 也应清理
	var pair3b := _new_sim(34)
	var sim3b: BattleSim = pair3b[0]
	var vit3b: VitalityRules = pair3b[1]
	var b3b := _mk("CH_029", 0, 1, 1)
	var fo3b := _dummy(1, 2, 1, 100000, 0)
	sim3b.add_unit(b3b); sim3b.add_unit(fo3b)
	sim3b.start_battle()
	var bm3b := b3b.max_hp
	sim3b._resolve_cast(b3b)
	vit3b.on_revive(sim3b, b3b)
	_check(b3b.max_hp == bm3b and not vit3b.is_bear_active(b3b) and not b3b.no_mana_gain,
		"on_revive clears 巨熊化 and restores stats")

	# 变身中实际复生（6 亡灵全队复生 + 巨熊）：倒下清掉，复生后仍是基础状态
	var sim4 := BattleSim.new(35)
	sim4.resolver = EffectResolver.new(RuleData.table("effects"))
	sim4.rules.append(EquipRules.new())
	sim4.rules.append(HumanRules.new())
	sim4.rules.append(VitalityRules.new())
	sim4.rules.append(UndeadRules.new())
	var vit4: VitalityRules = null
	for r: BattleRule in sim4.rules:
		if r is VitalityRules:
			vit4 = r as VitalityRules
	for id: String in ["CH_010", "CH_012", "CH_017", "CH_021", "CH_027", "CH_036"]:
		sim4.add_unit(_mk(id, 0, 0, 0))
	var bear4 := _mk("CH_029", 0, 0, 1)
	sim4.add_unit(bear4)
	var foe4 := _dummy(1, 7, 3)
	sim4.add_unit(foe4)
	sim4.start_battle()
	var bm4 := bear4.max_hp
	sim4._resolve_cast(bear4)
	sim4.deal_damage(foe4, bear4, 99999)
	_check(not bear4.is_alive() and not vit4.is_bear_active(bear4) and bear4.max_hp == bm4,
		"6-undead bear transform cleared on death before revive")
	for i: int in 15:
		sim4.step()
	_check(bear4.is_alive() and not vit4.is_bear_active(bear4) and not bear4.no_mana_gain,
		"revived bear is alive without leftover transform/no_mana_gain")

	# 战斗结束清理
	var pair5 := _new_sim(36)
	var sim5: BattleSim = pair5[0]
	var vit5: VitalityRules = pair5[1]
	var b5 := _mk("CH_029", 0, 1, 1)
	var fo5 := _dummy(1, 2, 1)
	sim5.add_unit(b5); sim5.add_unit(fo5)
	sim5.start_battle()
	var bm5 := b5.max_hp
	var ba5 := b5.atk
	sim5._resolve_cast(b5)
	vit5.clear_battle_transforms(sim5)
	_check(b5.max_hp == bm5 and b5.atk == ba5 and not b5.no_mana_gain,
		"clear at battle end restores 巨熊化 stats")


func _test_giant_blood_and_perm_fields() -> void:
	# 开战时永久生命（战吼 + 巨人之血）在装备之前计入基础生命
	var sim := BattleSim.new(41)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	var u := _mk("CH_001", 0, 0, 0)
	u.max_hp = 120
	u.hp = 120
	u.perm_hp = 20
	u.perm_hp_relic = 30
	sim.add_unit(u)
	var e := _dummy(1, 5, 0)
	sim.add_unit(e)
	sim.start_battle()
	_check(u.max_hp == 170 and u.hp == 170 and u.start_max_hp == 170,
		"perm_hp + perm_hp_relic applied at battle start before start snapshot")

	# 战后写回快照：战吼永久生命写 perm_hp；巨人之血按 stacked_hp 10% 写 perm_hp_relic（上限300）
	var snaps: Array = [
		{"id": "CH_001", "perm_hp": 0, "perm_hp_relic": 0},
		{"id": "CH_019", "perm_hp": 10, "perm_hp_relic": 295},
	]
	var units: Array = []
	var u1 := _mk("CH_001", 0, 0, 0)
	u1.perm_hp = 25
	u1.perm_hp_relic = 0
	u1.stacked_hp = 100
	var u2 := _mk("CH_019", 0, 0, 1)
	u2.perm_hp = 10
	u2.perm_hp_relic = 295
	u2.stacked_hp = 1000
	units = [u1, u2]
	VitalityRules.write_back_snapshots(snaps, units, true)
	_check(int(snaps[0]["perm_hp"]) == 25 and int(snaps[0]["perm_hp_relic"]) == 10
		and int(snaps[1]["perm_hp"]) == 10 and int(snaps[1]["perm_hp_relic"]) == 300,
		"write_back: 战吼 perm_hp + 巨人之血 10% stacked capped 300; perm_hp not duplicated")
	VitalityRules.write_back_snapshots(snaps, units, false)
	_check(int(snaps[0]["perm_hp_relic"]) == 10, "without 巨人之血 perm_hp_relic unchanged")

	# 同名两名盾卫：按顺序各写回自己的快照，不能都落到第一个快照
	var same_snaps: Array = [
		{"id": "CH_019", "perm_hp": 0, "perm_hp_relic": 0},
		{"id": "CH_019", "perm_hp": 0, "perm_hp_relic": 0},
	]
	var same_a := _mk("CH_019", 0, 0, 0)
	same_a.perm_hp = 12
	same_a.stacked_hp = 50
	var same_b := _mk("CH_019", 0, 0, 1)
	same_b.perm_hp = 34
	same_b.perm_hp_relic = 100
	same_b.stacked_hp = 120
	VitalityRules.write_back_snapshots(same_snaps, [same_a, same_b], true)
	# 甲：战吼 12，巨人之血 floor(50×10%)=5；乙：战吼 34，巨人之血 100+floor(120×10%)=112
	_check(int(same_snaps[0]["perm_hp"]) == 12 and int(same_snaps[0]["perm_hp_relic"]) == 5
		and int(same_snaps[1]["perm_hp"]) == 34 and int(same_snaps[1]["perm_hp_relic"]) == 112,
		"duplicate shield guards write back to separate snapshots with own perm hp/relic")

	# 三合一：永久生命各取三者最高
	var st := RunState.new()
	var k := _mk("CH_001", 0, 0, 0)
	k.perm_hp = 10
	k.perm_hp_relic = 100
	var d1 := _mk("CH_001", 0, 0, 0)
	d1.perm_hp = 50
	d1.perm_hp_relic = 20
	var d2 := _mk("CH_001", 0, 0, 0)
	d2.perm_hp = 30
	d2.perm_hp_relic = 300
	st.merge_unit_equips(k, [d1, d2], [k, d1, d2])
	_check(k.perm_hp == 50 and k.perm_hp_relic == 300,
		"three-in-one merge takes max perm_hp (50) and max perm_hp_relic (300)")

	# 存档：BattleUnit to_dict/from_dict 保存 perm_hp / perm_hp_relic / stacked_hp
	var saved := k.to_dict()
	var loaded := BattleUnit.from_dict(saved)
	_check(loaded.perm_hp == 50 and loaded.perm_hp_relic == 300 and loaded.stacked_hp == k.stacked_hp,
		"perm_hp/perm_hp_relic serialized in BattleUnit save data")
