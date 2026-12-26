# -*- coding: utf-8 -*-
## 亡者行军阶段一规则单测（§10.1 / §10.2 / §10.3 + 通用能力）。
## godot --headless --path . -s res://scripts/dev/test_undead_rules.gd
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
	var idx := RuleData.index("characters")
	var row: Dictionary = idx.get(id, {})
	var u: BattleUnit
	if row.is_empty():
		u = BattleUnit.new(id, side)
		u.max_hp = 100
		u.hp = 100
		u.atk = 10
		u.defense = 0
		u.atk_speed = 10.0
		u.max_mana = 0
		u.skill_id = ""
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


func _new_sim(seed: int = 1, with_resolver: bool = true) -> BattleSim:
	var sim := BattleSim.new(seed)
	if with_resolver:
		sim.resolver = EffectResolver.new([])
	sim.rules.append(UndeadRules.new())
	sim.rules.append(EquipRules.new())
	return sim


func _add_dummy_enemy(sim: BattleSim, x: int = 7, y: int = 3, hp: int = 100000) -> BattleUnit:
	var e := _mk("DUMMY", 1, x, y)
	e.max_hp = hp
	e.hp = hp
	e.atk = 0
	e.attack_range = 1
	e.atk_speed = 1000.0
	e.move_ticks = 999999
	e.max_mana = 0
	sim.add_unit(e)
	return e


func _initialize() -> void:
	_test_data()
	_test_recompute_and_adjust_base()
	_test_synergy_tiers_and_revive()
	_test_revive_queue_no_lose()
	_test_skills()
	_test_split()
	_test_equipment_effects()
	_test_equip_death_only_on_real_death()
	_test_relics()
	_test_determinism_and_seeds()
	await _test_snapshot_unchanged()
	if _fail == 0:
		print("undead rules: %d passed, %d failed" % [_pass, _fail])
	else:
		print("undead rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_data() -> void:
	var chars := RuleData.index("characters")
	var expect := {
		"CH_010": "SKL_001", "CH_012": "SKL_002", "CH_017": "SKL_003", "CH_021": "SKL_004",
		"CH_027": "SKL_005", "CH_028": "SKL_006", "CH_036": "SKL_007", "CH_038": "SKL_008",
	}
	var ok_skills := true
	for id: String in expect:
		if str(chars.get(id, {}).get("skill_id", "")) != expect[id]:
			ok_skills = false
	_check(ok_skills, "data: 8 undead skill_id filled")
	_check(int(chars.get("CH_027", {}).get("mana", 0)) == 60
		and int(chars.get("CH_036", {}).get("mana", 0)) == 60,
		"data: CH_027/CH_036 mana=60")
	var mana_ok := true
	for id: String in expect:
		if id == "CH_027" or id == "CH_036":
			continue
		if int(chars.get(id, {}).get("mana", -1)) != 0:
			mana_ok = false
	_check(mana_ok, "data: other undead mana still 0")
	var syn: Dictionary = RuleData.index("synergies").get("SYN_006", {})
	_check(str(syn.get("tier1_effect", "")) == "2 亡灵：亡灵每场可复生 1 次"
		and str(syn.get("tier2_effect", "")) == "4 亡灵：每有友军阵亡，存活的亡灵攻击 +6%（最多 10 次）"
		and str(syn.get("tier3_effect", "")) == "6 亡灵：全队都能复生；复生只需 1.5 秒，且生命上限不减半",
		"data: SYN_006 tier texts follow §10.1")
	var eff_idx := RuleData.index("effects")
	var eff_ok := true
	for eid: String in ["EFF_SYN_UNDEAD_2", "EFF_SYN_UNDEAD_4", "EFF_SYN_UNDEAD_6"]:
		var row: Dictionary = eff_idx.get(eid, {})
		if str(row.get("kind", "")) != "utility" or str(row.get("stat", "")) != "" or str(row.get("value", "")) != "":
			eff_ok = false
		if not str(row.get("params", "")).contains("undead_rules"):
			eff_ok = false
	_check(eff_ok, "data: EFF_SYN_UNDEAD_* rule-handled, no more atk")
	var eq_idx := RuleData.index("equipment")
	_check(int(eq_idx.get("EQP_001", {}).get("cost", 0)) == 20
		and int(eq_idx.get("EQP_001", {}).get("stat_atk", 0)) == 5
		and int(eq_idx.get("EQP_002", {}).get("stat_atk_speed_pct", 0)) == 5
		and int(eq_idx.get("EQP_003", {}).get("stat_hp", 0)) == 40
		and int(eq_idx.get("EQP_004", {}).get("stat_mana", 0)) == 20
		and int(eq_idx.get("EQP_005", {}).get("stat_skill_amp_pct", 0)) == 15
		and int(eq_idx.get("EQP_006", {}).get("stat_atk_speed_pct", 0)) == 10,
		"data: 6 basic equipments stats + cost 20")
	_check(str(eq_idx.get("EQP_001", {}).get("effect_id", "x")) == "", "data: basic old effect_id removed")
	var cols_ok := true
	for row: Variant in RuleData.table("equipment"):
		var r: Dictionary = row
		if not r.has("stat_atk_speed_pct") or not r.has("stat_skill_amp_pct"):
			cols_ok = false
	_check(cols_ok, "data: new atk_speed_pct/skill_amp_pct columns on all rows")


func _test_recompute_and_adjust_base() -> void:
	var e_rows := [{
		"id": "EFF_HP_UP", "name_zh": "hp", "kind": "buff", "target": "self", "trigger": "passive",
		"stat": "hp", "op": "add", "value": 50, "duration": -1, "duration_unit": "permanent",
		"stack_mode": "none", "max_stack": 1, "params": "",
	}]
	var res := EffectResolver.new(e_rows)
	var u := _mk("DUMMY", 0, 0, 0)
	u.max_hp = 100
	u.hp = 100
	u.atk = 10
	u.defense = 5
	u.atk_speed = 10.0
	res.adjust_base(u, {"atk": 5, "max_hp": 20, "defense": 2, "atk_speed_mult": 0.5})
	_check(u.atk == 15 and u.max_hp == 120 and u.hp == 120 and u.defense == 7 and is_equal_approx(u.atk_speed, 5.0),
		"adjust_base: atk/max_hp/defense/atk_speed_mult applied")
	res.apply("EFF_HP_UP", "test", {"units": [u], "owner": u, "target": u})
	_check(u.atk == 15 and u.max_hp == 170, "adjust_base persists across recompute")
	# 死者重算后必须仍为 0：先让死者 hp=0，再加生命上限/修饰符
	u.hp = 0
	u.state = BattleUnit.State.DEAD
	res.adjust_base(u, {"max_hp": 100})
	_check(u.hp == 0, "dead unit stays hp=0 after adjust_base max_hp")
	res.apply("EFF_HP_UP", "test2", {"units": [u], "owner": u, "target": u})
	_check(u.hp == 0, "dead unit stays hp=0 after _recompute with max_hp up")
	var dead_sim := _new_sim(3)
	var d := _mk("CH_017", 0, 0, 0)
	d.max_hp = 100
	d.hp = 100
	dead_sim.add_unit(d)
	_add_dummy_enemy(dead_sim)
	dead_sim.start_battle()
	dead_sim.deal_damage(null, d, 999)
	dead_sim.resolver.apply("EFF_HP_UP", "x", {"units": [d], "owner": d, "target": d})
	_check(not d.is_alive() and d.hp == 0, "dead unit not revived by resolver recompute in sim")


func _test_synergy_tiers_and_revive() -> void:
	# 2 亡灵：亡灵可复生 1 次，非亡灵不可；30 tick 后 50% 生命，上限减半，法力冷却清零
	var sim := _new_sim(11)
	var a := _mk("CH_010", 0, 0, 0)
	var b := _mk("CH_017", 0, 0, 1)
	b.max_hp = 100
	b.hp = 100
	var human := _mk("CH_001", 0, 0, 2)
	sim.add_unit(a)
	sim.add_unit(b)
	sim.add_unit(human)
	_add_dummy_enemy(sim)
	sim.start_battle()
	_check(a.revives_left == 1 and b.revives_left == 1 and human.revives_left == 0,
		"§10.1 2 undead: undead units get 1 revive, non-undead 0")
	b.mana = 30
	b.cast_cd = 2
	sim.deal_damage(null, b, 9999)
	_check(sim.ashes[0] == 1, "friendly death gives 1 soul fire")
	_check(sim.will_return(b) and sim.side_alive(0) == 3, "queued revive counts in side_alive")
	for _i: int in 29:
		sim.step()
	_check(not b.is_alive(), "2 undead revive waits 3.0s (30 ticks)")
	sim.step()
	_check(b.is_alive() and b.hp == 50 and b.max_hp == 50, "2 undead revive: hp 50%, max_hp halved")
	_check(b.mana == 0 and b.cast_cd == 0, "revive resets mana and cast cooldown")
	# 非亡灵不进入复生队列
	sim.deal_damage(null, human, 9999)
	_check(not sim.will_return(human) and human.revives_left == 0, "2 undead: non-undead does not revive")

	# 4 亡灵：每有友军阵亡，存活亡灵攻击 +6%（最多 10 次），非亡灵不享受
	var sim4 := _new_sim(12)
	var u17 := _mk("CH_017", 0, 0, 0)
	u17.atk = 100
	var u10 := _mk("CH_010", 0, 0, 1)
	var u27 := _mk("CH_027", 0, 0, 2)
	var u36 := _mk("CH_036", 0, 0, 3)
	var human2 := _mk("CH_001", 0, 1, 0)
	human2.atk = 20
	sim4.add_unit(u17)
	sim4.add_unit(u10)
	sim4.add_unit(u27)
	sim4.add_unit(u36)
	sim4.add_unit(human2)
	var fodders: Array[BattleUnit] = []
	for i: int in 11:
		var f := _mk("FODDER", 0, 1 + (i % 3), 1 + int(i / 3))
		f.max_hp = 1
		f.hp = 1
		sim4.add_unit(f)
		fodders.append(f)
	_add_dummy_enemy(sim4)
	sim4.start_battle()
	_check(u17.start_atk == 100, "4 undead setup start_atk snapshot")
	for f: BattleUnit in fodders:
		sim4.deal_damage(null, f, 10)
	_check(u17.atk == 100 + 10 * 6, "4 undead: +6% start_atk per ally death, capped 10 stacks")
	_check(human2.atk == 20, "4 undead: only living undead get attack stacks")

	# 6 亡灵：全队复生（含非亡灵），15 tick，上限不减半；4 档加攻仍生效
	var sim6 := _new_sim(13)
	var team6 := ["CH_010", "CH_017", "CH_021", "CH_027", "CH_028", "CH_036"]
	for i: int in team6.size():
		sim6.add_unit(_mk(team6[i], 0, 0, i))
	var h6 := _mk("CH_001", 0, 3, 0)
	h6.max_hp = 100
	h6.hp = 100
	sim6.add_unit(h6)
	sim6.add_unit(_mk("FODDER6", 0, 3, 1))
	var enemy6 := _add_dummy_enemy(sim6)
	sim6.start_battle()
	_check(h6.revives_left == 1, "§10.1 6 undead: non-undead team member also revives")
	h6.mana = 40
	h6.cast_cd = 2
	sim6.deal_damage(null, h6, 9999)
	for _i: int in 14:
		sim6.step()
	_check(not h6.is_alive(), "6 undead revive takes 1.5s (15 ticks)")
	sim6.step()
	_check(h6.is_alive() and h6.max_hp == 100 and h6.hp == 50, "6 undead revive: max_hp not halved")
	_check(h6.mana == 0 and h6.cast_cd == 0, "6 undead revive resets mana/cd")
	var u17_6: BattleUnit = null
	for u: BattleUnit in sim6.units:
		if u.id == "CH_017":
			u17_6 = u
			break
	var atk_before := u17_6.atk
	# 杀一个友军（非亡灵 fodder）验证 6 档仍保留 4 档加攻
	var fodder6: BattleUnit = null
	for u: BattleUnit in sim6.units:
		if u.id == "FODDER6":
			fodder6 = u
			break
	sim6.deal_damage(null, fodder6, 9999)
	_check(u17_6.atk == atk_before + maxi(1, int(round(float(u17_6.start_atk) * 0.06))),
		"6 undead keeps 4-tier ally-death attack bonus")


func _test_revive_queue_no_lose() -> void:
	var sim := _new_sim(21)
	var a := _mk("CH_010", 0, 0, 0)
	var b := _mk("CH_017", 0, 0, 1)
	sim.add_unit(a)
	sim.add_unit(b)
	_add_dummy_enemy(sim)
	sim.start_battle()
	sim.deal_damage(null, a, 9999)
	sim.deal_damage(null, b, 9999)
	_check(sim.side_alive(0) == 2 and sim.side_alive(1) == 1, "all waiting revive still count as alive")
	_check(not sim.is_over(), "all units waiting revive does not lose")
	for _i: int in 30:
		sim.step()
	_check(a.is_alive() and b.is_alive(), "both units revived after 30 ticks")
	sim.deal_damage(null, a, 9999)
	sim.deal_damage(null, b, 9999)
	_check(sim.side_alive(0) == 0 and sim.is_over(), "truly dead with no revives -> side wiped")


func _test_skills() -> void:
	# 骷髅兵拾骨：额外 +1 魂火；复生后攻击 +40% 开战攻击
	var sim := _new_sim(31)
	var sk := _mk("CH_010", 0, 0, 0)
	sk.atk = 20
	var guard := _mk("CH_017", 0, 0, 1)
	sim.add_unit(sk)
	sim.add_unit(guard)
	_add_dummy_enemy(sim)
	sim.start_battle()
	sim.deal_damage(null, sk, 9999)
	_check(sim.ashes[0] == 2, "SKL_001 拾骨: death gives 1 extra soul fire (total 2)")
	for _i: int in 30:
		sim.step()
	_check(sk.is_alive(), "拾骨 carrier revived")
	_check(sk.atk == 20 + int(round(20 * 0.40)), "拾骨: revive grants +40% start_atk")
	sim.resolver.refresh_conditions()
	_check(sk.atk == 20 + int(round(20 * 0.40)), "拾骨 attack bonus persists through recompute")

	# 史莱姆幼体溅液：阵亡对相邻敌人造成 20 × 星级倍率（两侧通用）
	var sim_s := _new_sim(32)
	var baby := _mk("CH_038", 1, 4, 2, 2)
	baby.max_hp = 140
	baby.hp = 140
	var near := _mk("DUMMY", 0, 4, 1)
	near.max_hp = 100
	near.hp = 100
	var far := _mk("DUMMY", 0, 1, 0)
	far.max_hp = 100
	far.hp = 100
	sim_s.add_unit(baby)
	sim_s.add_unit(near)
	sim_s.add_unit(far)
	sim_s.start_battle()
	sim_s.deal_damage(null, baby, 9999)
	_check(near.hp == 100 - int(round(20 * 1.8)) and far.hp == 100, "SKL_008 溅液: 20×star mult to adjacent enemies")
	_check(sim_s.ashes[1] == 1, "spawned/bought CH_038 death counts as friendly death")

	# 守陵骷髅殉守：阵亡给相邻友军 30 × 星级倍率护盾
	var sim_m := _new_sim(33)
	var guardian := _mk("CH_017", 0, 2, 2, 2)
	var adj := _mk("CH_001", 0, 2, 1)
	var nonadj := _mk("CH_003", 0, 5, 0)
	sim_m.add_unit(guardian)
	sim_m.add_unit(adj)
	sim_m.add_unit(nonadj)
	_add_dummy_enemy(sim_m, 7, 3)
	sim_m.start_battle()
	sim_m.deal_damage(null, guardian, 9999)
	_check(adj.shield == int(round(30 * 1.8)) and nonadj.shield == 0,
		"SKL_003 殉守: adjacent allies get 30×star mult shield")

	# 幽魂盾卫迎魂：友军复生时复生者 +35×星级倍率盾，自己 +15×星级倍率盾
	var sim_w := _new_sim(34)
	var warden := _mk("CH_021", 0, 3, 0, 2)
	var ally := _mk("CH_017", 0, 0, 0)
	sim_w.add_unit(warden)
	sim_w.add_unit(ally)
	_add_dummy_enemy(sim_w, 7, 3)
	sim_w.start_battle()
	sim_w.deal_damage(null, ally, 9999)
	for _i: int in 30:
		sim_w.step()
	_check(ally.is_alive() and ally.shield == int(round(35 * 1.8)) and warden.shield == int(round(15 * 1.8)),
		"SKL_004 迎魂: revived ally +35 and holder +15 (×star mult) shield")

	# 唤骨：让彻底倒下友军 30% 复生；无目标时 2×攻击×skill_amp
	var sim_b := _new_sim(35)
	var caster := _mk("CH_027", 0, 0, 0)
	var dead_ally := _mk("CH_001", 0, 0, 1)
	dead_ally.max_hp = 100
	dead_ally.hp = 100
	var foe := _add_dummy_enemy(sim_b, 7, 3, 1000)
	sim_b.add_unit(caster)
	sim_b.add_unit(dead_ally)
	sim_b.start_battle()
	_check(caster.max_mana == 60 and caster.skill_id == "SKL_005", "唤骨法师 data: SKL_005 + 60 mana")
	sim_b.deal_damage(null, dead_ally, 9999)
	_check(not dead_ally.is_alive() and not sim_b.will_return(dead_ally), "non-undead ally truly dead before 唤骨")
	sim_b._resolve_cast(caster)
	_check(dead_ally.is_alive() and dead_ally.hp == 30 and dead_ally.max_hp == 50,
		"SKL_005 唤骨: revives truly dead ally at 30% hp, max_hp halved not below hp")
	_check(caster.mana == 0 and dead_ally.revives_left == 0, "唤骨 consumes mana and does not grant revive charge")
	# 无目标：2×攻击 × skill_amp
	var sim_b2 := _new_sim(36)
	var caster2 := _mk("CH_027", 0, 0, 0)
	caster2.atk = 20
	caster2.skill_amp = 1.15
	var foe2 := _add_dummy_enemy(sim_b2, 5, 0, 1000)
	sim_b2.add_unit(caster2)
	sim_b2.start_battle()
	sim_b2._resolve_cast(caster2)
	_check(foe2.hp == 1000 - int(round(20 * 2.0 * 1.15)), "SKL_005 no target: 2×atk×skill_amp damage")

	# 怨念：每有友军阵亡攻击 +12%（最多 10 次）
	var sim_g := _new_sim(37)
	var grudge := _mk("CH_028", 0, 0, 0)
	grudge.atk = 100
	sim_g.add_unit(grudge)
	var gf: Array[BattleUnit] = []
	for i: int in 11:
		var f := _mk("FODDER", 0, 1 + (i % 3), 1 + int(i / 3))
		f.max_hp = 1
		f.hp = 1
		sim_g.add_unit(f)
		gf.append(f)
	_add_dummy_enemy(sim_g, 7, 3)
	sim_g.start_battle()
	for f: BattleUnit in gf:
		sim_g.deal_damage(null, f, 10)
	_check(grudge.atk == 100 + 10 * 12, "SKL_006 怨念: +12% start_atk per ally death, capped 10")

	# 冥火：60 法力；消耗全部魂火，每点 0.9×攻击×skill_amp；0 魂火按默认 2×攻击
	var sim_h := _new_sim(38)
	var lock := _mk("CH_036", 0, 0, 0)
	lock.atk = 20
	lock.skill_amp = 1.5
	var target := _add_dummy_enemy(sim_h, 5, 0, 1000)
	sim_h.add_unit(lock)
	sim_h.start_battle()
	_check(lock.max_mana == 60 and lock.skill_id == "SKL_007", "冥火术士 data: SKL_007 + 60 mana")
	sim_h.ashes[0] = 3
	sim_h._resolve_cast(lock)
	_check(target.hp == 1000 - 3 * int(round(20 * 0.9 * 1.5)), "SKL_007 冥火: each soul fires 0.9×atk×skill_amp")
	_check(sim_h.ashes[0] == 0 and lock.mana == 0, "冥火 consumes all soul fire and mana")
	sim_h._resolve_cast(lock)
	_check(target.hp == 1000 - 3 * int(round(20 * 0.9 * 1.5)) - int(round(20 * 2.0 * 1.5)),
		"冥火 with 0 soul fire falls back to default 2×atk×skill_amp")


func _test_split() -> void:
	var sim := _new_sim(41)
	var mother := _mk("CH_012", 0, 1, 1, 2, ["EQP_018", "EQP_014"])
	var ally := _mk("CH_010", 0, 3, 1, 1, ["EQP_013"])
	ally.atk = 20
	var near := _add_dummy_enemy(sim, 1, 2, 1000)
	var far := _add_dummy_enemy(sim, 7, 3, 1000)
	sim.add_unit(mother)
	sim.add_unit(ally)
	sim.start_battle()
	_check(mother.revives_left == 1 and ally.revives_left == 1, "2 undead before split both have 1 revive")
	_check(sim.ashes[0] == 1, "魂匣 start of battle +1 soul fire")
	var deaths: Array = []
	sim.event_sink = func(event: String, payload: Dictionary) -> void:
		if event == "on_death" and payload.get("owner") == mother:
			deaths.append(payload)
	var ally_atk_before := ally.atk
	sim.deal_damage(null, mother, 9999)
	_check(sim.ashes[0] == 1, "split mother gives no soul fire and no 魂匣 death soul")
	_check(deaths.is_empty(), "split mother emits no on_death event")
	_check(near.hp == 1000 and far.hp == 1000, "split mother death effects (裂骨杖) do not trigger")
	_check(ally.atk == ally_atk_before, "split mother death does not trigger 收魂镰 stack")
	_check(not sim.will_return(mother), "split mother does not enter revive queue")
	_check(sim.side_alive(0) == 3, "split babies waiting spawn count as alive")
	# 重开一场做真实分裂（不手动 queue_spawn）
	var sim2 := _new_sim(42)
	var m2 := _mk("CH_012", 0, 1, 1, 2, ["EQP_018", "EQP_014"])
	var a2 := _mk("CH_010", 0, 3, 1, 1, ["EQP_013"])
	sim2.add_unit(m2)
	sim2.add_unit(a2)
	_add_dummy_enemy(sim2, 7, 3)
	sim2.start_battle()
	sim2.deal_damage(null, m2, 9999)
	_check(sim2.ashes[0] == 1, "real split: soul fire unchanged")
	sim2.step()
	var babies: Array[BattleUnit] = []
	for u: BattleUnit in sim2.units:
		if u.summoned:
			babies.append(u)
	_check(babies.size() == 2, "split spawns 2 babies on next tick")
	var attrs_ok := true
	for b: BattleUnit in babies:
		if b.id != "CH_038" or b.skill_id != "SKL_008" or b.star != 2:
			attrs_ok = false
		if b.max_hp != int(round(70 * 1.8)) or b.atk != int(round(10 * 1.8)):
			attrs_ok = false
		if b.equips.size() != 2 or b.equips[0] != "EQP_018" or b.equips[1] != "EQP_014":
			attrs_ok = false
		if b.revives_left != 1:
			attrs_ok = false
	_check(attrs_ok, "split baby: CH_038 row × star mult, inherits star/equips/summoned/revive 1")
	_check(babies[0].x != babies[1].x or babies[0].y != babies[1].y, "split babies placed on different cells")
	# 幼体倒下算阵亡，并各自可复生 1 次
	sim2.deal_damage(null, babies[0], 9999)
	_check(sim2.will_return(babies[0]) and sim2.ashes[0] == 3, "baby death counts (soul + inherited 魂匣) and can revive")
	# 分裂母体不能被唤骨：有唤骨法师时无可选目标 -> 打 2 倍伤害
	var sim3 := _new_sim(43)
	var m3 := _mk("CH_012", 0, 1, 1)
	var c3 := _mk("CH_027", 0, 0, 0)
	c3.atk = 20
	var foe3 := _add_dummy_enemy(sim3, 5, 1, 1000)
	sim3.add_unit(m3)
	sim3.add_unit(c3)
	sim3.start_battle()
	sim3.deal_damage(null, m3, 9999)
	sim3._resolve_cast(c3)
	_check(not m3.is_alive() and not sim3.will_return(m3), "split mother cannot be revived by 唤骨")
	_check(foe3.hp == 1000 - int(round(20 * 2.0)), "唤骨 without valid target deals 2×atk damage")
	# 单独购买的 CH_038 同规则（已有溅液测试）；复生同样生效
	var sim4 := _new_sim(44)
	var bought := _mk("CH_038", 0, 0, 0)
	var other := _mk("CH_017", 0, 0, 1)
	sim4.add_unit(bought)
	sim4.add_unit(other)
	_add_dummy_enemy(sim4)
	sim4.start_battle()
	_check(bought.revives_left == 1, "bought CH_038 gets revive 1 under 2 undead")
	sim4.deal_damage(null, bought, 9999)
	for _i: int in 30:
		sim4.step()
	_check(bought.is_alive(), "bought CH_038 revives same as split baby")


func _test_equipment_effects() -> void:
	var erules := EquipRules.new()
	# 属性递归：优质=原料，传说=两件原料之和
	var st_sword := erules.equipment_stats("EQP_013")
	_check(int(round(float(st_sword["atk"]))) == 5, "EQP_013 收魂镰 inherits 铁剑 atk+5")
	var st_lantern := erules.equipment_stats("EQP_037")
	_check(int(round(float(st_lantern["max_hp"]))) == 40 and int(round(float(st_lantern["defense"]))) == 3
		and int(round(float(st_lantern["mana"]))) == 20,
		"EQP_037 冥灯 inherits 魂匣 + 裹尸布 stats recursively")
	var st_spear := erules.equipment_stats("EQP_017")
	_check(int(round(float(st_spear["atk"]))) == 3 and is_equal_approx(float(st_spear["atk_speed_pct"]), 5.0),
		"EQP_017 噬魂矛 inherits 长矛 atk+3 spd+5%")
	var st_staff := erules.equipment_stats("EQP_018")
	_check(is_equal_approx(float(st_staff["skill_amp_pct"]), 15.0), "EQP_018 裂骨杖 inherits 法杖 skill_amp+15%")

	# 基础属性生效 + 收魂镰加攻（每件来源独立上限 10）
	var sim := _new_sim(51)
	var assa := _mk("CH_028", 0, 0, 0)
	assa.atk = 100
	assa.equips.append("EQP_001")
	sim.add_unit(assa)
	var fodders: Array[BattleUnit] = []
	for i: int in 11:
		var f := _mk("FODDER", 0, 1 + (i % 3), 1 + int(i / 3))
		f.max_hp = 1
		f.hp = 1
		sim.add_unit(f)
		fodders.append(f)
	_add_dummy_enemy(sim, 7, 3)
	sim.start_battle()
	_check(assa.start_atk == 105, "EQP_001 铁剑 +5 atk applied before start_atk snapshot")
	for f: BattleUnit in fodders:
		sim.deal_damage(null, f, 10)
	# 100->105 开战攻击；怨念 12% + 4 档不在（只有 1 亡灵）
	_check(assa.atk == 105 + 10 * int(round(105 * 0.12)), "EQP_001 stats persist with 怨念 stacks")

	var sim_scy := _new_sim(52)
	var a2 := _mk("CH_028", 0, 0, 0)
	a2.equips.append("EQP_013")
	sim_scy.add_unit(a2)
	var f2: Array[BattleUnit] = []
	for i: int in 11:
		var f := _mk("FODDER", 0, 1 + (i % 3), 1 + int(i / 3))
		f.max_hp = 1
		f.hp = 1
		sim_scy.add_unit(f)
		f2.append(f)
	_add_dummy_enemy(sim_scy, 7, 3)
	sim_scy.start_battle()
	var base_atk := a2.atk
	var per := maxi(1, int(round(float(a2.start_atk) * 0.07)))
	for f: BattleUnit in f2:
		sim_scy.deal_damage(null, f, 10)
	# 每死亡一次同时触发 怨念(12%) 与 收魂镰(7%) 两个独立来源，各 10 层
	_check(a2.atk == base_atk + 10 * int(round(float(base_atk) * 0.12)) + 10 * per,
		"EQP_013 收魂镰: separate stack source capped at 10")

	# 魂匣：开战 +1 魂火；携带者阵亡再 +1；水晶球初始法力 +20
	var sim_box := _new_sim(53)
	var mage := _mk("CH_027", 0, 0, 0)
	mage.equips.append("EQP_014")
	sim_box.add_unit(mage)
	_add_dummy_enemy(sim_box, 7, 3)
	sim_box.start_battle()
	_check(mage.mana == 20, "EQP_014/水晶球: initial mana +20")
	_check(sim_box.ashes[0] == 1, "EQP_014 魂匣: battle start +1 soul fire")
	sim_box.deal_damage(null, mage, 9999)
	_check(sim_box.ashes[0] == 3, "EQP_014 魂匣: carrier death +1 bonus soul (plus base 1)")

	# 裹尸布：基础属性 + 复生生命 +30% + 40 护盾
	var sim_sh := _new_sim(54)
	var tank := _mk("CH_017", 0, 0, 0)
	tank.equips.append("EQP_015")
	var tank_ally := _mk("CH_010", 0, 0, 1)
	sim_sh.add_unit(tank)
	sim_sh.add_unit(tank_ally)
	_add_dummy_enemy(sim_sh, 7, 3)
	sim_sh.start_battle()
	_check(tank.start_max_hp == 165 and tank.defense == 10, "EQP_015/小圆盾 +40 hp +3 def applied")
	sim_sh.deal_damage(null, tank, 9999)
	for _i: int in 30:
		sim_sh.step()
	_check(tank.is_alive(), "shroud carrier revived")
	_check(tank.hp == int(round(165 * 0.8)) and tank.max_hp == int(round(165 * 0.8)),
		"EQP_015 裹尸布: revive hp = 50%+30% start_max_hp (not below half rule)")
	_check(tank.shield == 40, "EQP_015 裹尸布: revive grants 40 shield")

	# 葬仪铃：基础攻速 +10%；携带者复生时全队攻速 +8%
	var sim_bell := _new_sim(55)
	var bell := _mk("CH_017", 0, 0, 0)
	bell.equips.append("EQP_016")
	var mate := _mk("CH_010", 0, 0, 1)
	sim_bell.add_unit(bell)
	sim_bell.add_unit(mate)
	_add_dummy_enemy(sim_bell, 7, 3)
	sim_bell.start_battle()
	var bell_speed0 := 10.0 / 1.1
	var mate_speed0 := mate.atk_speed
	_check(absf(bell.atk_speed - bell_speed0) < 0.001, "EQP_016/草鞋 +10% attack speed applied")
	sim_bell.deal_damage(null, bell, 9999)
	for _i: int in 30:
		sim_bell.step()
	_check(bell.is_alive() and absf(bell.atk_speed - bell_speed0 / 1.08) < 0.002
		and absf(mate.atk_speed - mate_speed0 / 1.08) < 0.002,
		"EQP_016 葬仪铃: revive grants whole team +8% attack speed")

	# 噬魂矛：攻击消耗 1 魂火追加 40% 攻击伤害；0 魂火无效
	var sim_sp := _new_sim(56)
	var lancer := _mk("CH_028", 0, 0, 0)
	lancer.atk = 20
	lancer.equips.append("EQP_017")
	var sp_target := _add_dummy_enemy(sim_sp, 1, 0, 1000)
	sim_sp.add_unit(lancer)
	sim_sp.start_battle()
	_check(lancer.start_atk == 23 and absf(lancer.atk_speed - 10.0 / 1.05) < 0.001,
		"EQP_017 inherits 长矛 atk+3 spd+5%")
	var dmg_events: Array = []
	sim_sp.event_sink = func(event: String, payload: Dictionary) -> void:
		if event == "on_damage_dealt":
			dmg_events.append(int(payload.get("amount", 0)))
	sim_sp.ashes[0] = 1
	sim_sp.rng.seed = 99
	sim_sp._attack(lancer, sp_target)
	_check(sim_sp.ashes[0] == 0 and dmg_events.size() == 2, "EQP_017 噬魂矛: consumes 1 soul fire and adds extra damage")
	_check(not dmg_events.is_empty() and int(dmg_events[0]) == int(round(float(lancer.atk) * 0.4)),
		"噬魂矛 extra damage = 40% attack")
	dmg_events.clear()
	sim_sp.ashes[0] = 0
	sim_sp._attack(lancer, sp_target)
	_check(dmg_events.size() == 1, "噬魂矛 with 0 soul fire does nothing extra")

	# 裂骨杖：阵亡对 2 格内敌人造成 25% 最大生命伤害
	var sim_st := _new_sim(57)
	var carrier := _mk("CH_017", 0, 2, 2)
	carrier.equips.append("EQP_018")
	carrier.max_hp = 200
	carrier.hp = 200
	var near2 := _add_dummy_enemy(sim_st, 2, 0, 500)
	var far3 := _add_dummy_enemy(sim_st, 6, 2, 500)
	sim_st.add_unit(carrier)
	sim_st.start_battle()
	sim_st.deal_damage(null, carrier, 9999)
	_check(near2.hp == 500 - int(round(200 * 0.25)) and far3.hp == 500,
		"EQP_018 裂骨杖: 2-cell AoE 25% start_max_hp on death")
	_check(is_equal_approx(carrier.skill_amp, 1.15), "EQP_018 inherits 法杖 skill_amp +15%")

	# 冥灯：多 1 次复生；每次复生 +2 魂火
	var sim_la := _new_sim(58)
	var lc := _mk("CH_017", 0, 0, 0)
	lc.equips.append("EQP_037")
	var la_ally := _mk("CH_010", 0, 0, 1)
	sim_la.add_unit(lc)
	sim_la.add_unit(la_ally)
	_add_dummy_enemy(sim_la, 7, 3)
	sim_la.start_battle()
	_check(lc.revives_left == 2, "EQP_037 冥灯: +1 revive on top of 2-undead revive")
	sim_la.deal_damage(null, lc, 9999)
	_check(sim_la.ashes[0] == 1, " lantern carrier first death gives 1 soul")
	for _i: int in 30:
		sim_la.step()
	_check(lc.is_alive() and sim_la.ashes[0] == 3, "EQP_037 冥灯: each revive +2 soul fire")
	sim_la.deal_damage(null, lc, 9999)
	_check(sim_la.will_return(lc) and lc.revives_left == 0, "冥灯 extra revive lets carrier revive a second time")
	for _i: int in 30:
		sim_la.step()
	_check(lc.is_alive() and sim_la.ashes[0] == 1 + 2 + 1 + 2, "second revive also +2 soul fire")
	sim_la.deal_damage(null, lc, 9999)
	_check(not sim_la.will_return(lc), "after 2 revives no more revive charges")

	# 殉葬王冠：随机 1 名敌人失去 30% 最大生命（Boss footprint>=2 为 10%）
	var sim_cr := _new_sim(59)
	var cc := _mk("CH_017", 0, 0, 0)
	cc.equips.append("EQP_041")
	var normal := _add_dummy_enemy(sim_cr, 5, 0, 100)
	sim_cr.add_unit(cc)
	sim_cr.start_battle()
	sim_cr.deal_damage(null, cc, 9999)
	_check(normal.hp == 100 - 30, "EQP_041 殉葬王冠: normal enemy loses 30% max hp")
	var sim_cr2 := _new_sim(60)
	var cc2 := _mk("CH_017", 0, 0, 0)
	cc2.equips.append("EQP_041")
	var boss := _add_dummy_enemy(sim_cr2, 4, 0, 200)
	boss.footprint = 2
	sim_cr2.add_unit(cc2)
	sim_cr2.start_battle()
	sim_cr2.deal_damage(null, cc2, 9999)
	_check(boss.hp == 200 - 20, "EQP_041 殉葬王冠: Boss loses 10% max hp")

	# 亡灵转：每有角色阵亡（敌我都算）携带者最大生命 +5%（最多 10 次）
	var sim_tr := _new_sim(61)
	var paladin := _mk("CH_006", 0, 0, 0)
	paladin.equips.append("EQP_042")
	paladin.max_hp = 200
	paladin.hp = 200
	sim_tr.add_unit(paladin)
	var tr_ally := _mk("FODDER", 0, 0, 1)
	tr_ally.max_hp = 1
	tr_ally.hp = 1
	sim_tr.add_unit(tr_ally)
	var tr_foes: Array[BattleUnit] = []
	for i: int in 10:
		var e := _mk("EFOD", 1, 4 + (i % 3), i % 4)
		e.max_hp = 1
		e.hp = 1
		sim_tr.add_unit(e)
		tr_foes.append(e)
	sim_tr.start_battle()
	var start_hp := paladin.max_hp
	sim_tr.deal_damage(null, tr_ally, 10)
	sim_tr.deal_damage(null, tr_foes[0], 10)
	_check(paladin.max_hp == start_hp + 2 * int(round(start_hp * 0.05)),
		"EQP_042 亡灵转: max_hp +5% per death (ally and enemy)")
	_check(paladin.hp == paladin.max_hp, "亡灵转 max_hp increase also heals same amount")
	for i: int in range(1, 10):
		sim_tr.deal_damage(null, tr_foes[i], 10)
	_check(paladin.max_hp == start_hp + 10 * int(round(start_hp * 0.05)),
		"EQP_042 亡灵转: max 10 stacks")
	# 亡灵转计入羁绊（5 亡灵 + 圣骑士 = 6 亡灵）
	var syn_rows := RuleData.table("synergies")
	var char_rows := RuleData.table("characters")
	var five: Array = []
	for id: String in ["CH_010", "CH_017", "CH_021", "CH_027", "CH_028"]:
		five.append(_mk(id, 0))
	var without := SynergyCalculator.active(five, syn_rows, char_rows)
	var with_pal: Array = five.duplicate()
	var pal := _mk("CH_006", 0)
	pal.equips.append("EQP_042")
	with_pal.append(pal)
	with_pal.append(_mk("CH_001", 0))
	var active_with := SynergyCalculator.active(with_pal, syn_rows, char_rows)
	var tier_without := 0
	for s: Dictionary in without:
		if s.get("id") == "SYN_006":
			tier_without = int(s.get("tier", 0))
	var tier_with := 0
	for s: Dictionary in active_with:
		if s.get("id") == "SYN_006":
			tier_with = int(s.get("tier", 0))
	_check(tier_without == 2 and tier_with == 3, "EQP_042 亡灵转: +1 undead synergy count, activates 6 tier")
	# 原羁绊保留（圣骑士仍有人类 + 职业）
	var has_human := false
	for s: Dictionary in active_with:
		if s.get("name_zh") == "人类":
			has_human = true
	_check(has_human, "亡灵转 keeps original race synergy")
	# 亡灵转携带者被视为亡灵，可享受 4 档加攻
	var sim_tb := _new_sim(62)
	var p2 := _mk("CH_006", 0, 0, 0)
	p2.atk = 100
	p2.equips.append("EQP_042")
	sim_tb.add_unit(p2)
	for id: String in ["CH_010", "CH_017", "CH_021"]:
		sim_tb.add_unit(_mk(id, 0, 0, 1))
	var tb_ally := _mk("FODDER", 0, 1, 1)
	tb_ally.max_hp = 1
	tb_ally.hp = 1
	sim_tb.add_unit(tb_ally)
	_add_dummy_enemy(sim_tb, 7, 3)
	sim_tb.start_battle()
	# 3 亡灵 + 亡灵转圣骑士 = 4 亡灵
	_check(p2.revives_left == 1, "亡灵转 carrier counts as undead for 2-tier revive")
	sim_tb.deal_damage(null, tb_ally, 10)
	_check(p2.atk == 100 + int(round(100 * 0.06)),
		"亡灵转 carrier counts as undead for 4-tier attack buff")


func _test_equip_death_only_on_real_death() -> void:
	var sim := _new_sim(71)
	var mother := _mk("CH_012", 0, 1, 1, 1, ["EQP_018", "EQP_014"])
	var ally := _mk("CH_010", 0, 3, 1, 1, ["EQP_013"])
	ally.atk = 20
	var foe := _add_dummy_enemy(sim, 1, 2, 500)
	sim.add_unit(mother)
	sim.add_unit(ally)
	sim.start_battle()
	var atk_before := ally.atk
	sim.deal_damage(null, mother, 9999)
	_check(foe.hp == 500, "equip 裂骨杖 does not trigger on split (not real death)")
	_check(sim.ashes[0] == 1, "equip 魂匣 death soul does not trigger on split")
	_check(ally.atk == atk_before, "equip 收魂镰 stack does not trigger on split")


func _test_relics() -> void:
	# REL_001 白骨王座：开战 +3 魂火
	var sim := BattleSim.new(81)
	sim.resolver = EffectResolver.new([])
	var relics := RelicRules.new([["REL_001", "REL_002"], []])
	sim.rules.append(relics)
	sim.add_unit(_mk("CH_017", 0, 0, 0))
	_add_dummy_enemy(sim, 7, 3)
	sim.start_battle()
	_check(sim.ashes[0] == 3 and sim.ashes[1] == 0, "REL_001 白骨王座: +3 soul fire at battle start")
	# REL_002 守墓人提灯：每场首名阵亡友军立刻复生（非亡灵也有效，只触发一次）
	var sim2 := BattleSim.new(82)
	sim2.resolver = EffectResolver.new([])
	sim2.rules.append(relics)
	var h1 := _mk("CH_001", 0, 0, 0)
	var h2 := _mk("CH_003", 0, 0, 1)
	sim2.add_unit(h1)
	sim2.add_unit(h2)
	_add_dummy_enemy(sim2, 7, 3)
	sim2.start_battle()
	sim2.deal_damage(null, h1, 9999)
	_check(h1.is_alive() and h1.hp == int(round(float(h1.start_max_hp) * 0.5)),
		"REL_002 守墓人提灯: first friendly death revives immediately (non-undead works)")
	sim2.deal_damage(null, h2, 9999)
	_check(not h2.is_alive() and not sim2.will_return(h2),
		"REL_002 守墓人提灯: only first death per battle")


func _build_standard(seed: int) -> BattleSim:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new([])
	sim.rules.append(UndeadRules.new())
	sim.rules.append(EquipRules.new())
	var setup := [
		["CH_010", 0, 0, ["EQP_013", "EQP_014"]],
		["CH_012", 0, 1, ["EQP_018", "EQP_037"]],
		["CH_017", 0, 2, ["EQP_015", "EQP_018"]],
		["CH_021", 0, 3, ["EQP_016", "EQP_015"]],
		["CH_027", 1, 0, ["EQP_014", "EQP_005"]],
		["CH_028", 1, 1, ["EQP_013", "EQP_017"]],
	]
	for item: Array in setup:
		var u := _mk(item[0], 0, item[1], item[2])
		for eq_id: String in item[3]:
			u.equips.append(eq_id)
		sim.add_unit(u)
	var foe_ids := ["CH_001", "CH_003", "CH_004", "CH_009", "CH_033", "CH_006"]
	for i: int in foe_ids.size():
		var e := _mk(foe_ids[i], 1, 5 + (i % 3), i % 4)
		e.max_hp = int(round(float(e.max_hp) * 0.25))
		e.hp = e.max_hp
		e.atk = int(round(float(e.atk) * 0.5))
		sim.add_unit(e)
	return sim


func _sim_signature(sim: BattleSim) -> String:
	var parts := PackedStringArray()
	parts.append("%d|%d|%d|%d" % [sim.tick, int(sim.ashes[0]), int(sim.ashes[1]), sim.units.size()])
	for u: BattleUnit in sim.units:
		parts.append("%s:%d:%d:%d:%d:%d:%d:%d:%d" % [
			u.id, u.side, u.hp, u.max_hp, u.atk, u.x, u.y, int(u.star), int(u.summoned),
		])
	return "|".join(parts)


func _test_determinism_and_seeds() -> void:
	var a := _build_standard(42)
	var b := _build_standard(42)
	var wa := a.run()
	var wb := b.run()
	_check(wa == wb and _sim_signature(a) == _sim_signature(b), "same seed twice -> identical result")
	var ok := true
	var all_finished := true
	for seed: int in range(50):
		var sim := _build_standard(seed)
		var w := sim.run()
		if sim.tick > BattleSim.MAX_TICKS or w < -1 or w > 1:
			ok = false
		if w == -1:
			all_finished = false
	_check(ok, "50 seeds 6-undead + equips finish within MAX_TICKS without error")
	_check(all_finished, "50 seeds all reach natural result (no timeout)")


func _test_snapshot_unchanged() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		_check(false, "battle_960 scene loads for snapshot test")
		return
	var scene: Node = packed.instantiate()
	scene.set("pause_sim", true)
	root.add_child(scene)
	for _i: int in 3:
		await process_frame
	scene.call("_snapshot_player_board")
	var before: Array = (scene.get("_player_board") as Array).duplicate(true)
	var baby_row: Dictionary = RuleData.index("characters").get("CH_009", {})
	var baby: BattleUnit = scene.call("_add_char", "CH_009", "goblin", 6, 3, baby_row)
	baby.summoned = true
	scene.call("_snapshot_player_board")
	var after: Array = scene.get("_player_board")
	_check(JSON.stringify(before) == JSON.stringify(after) and after.all(
		func(s: Variant) -> bool: return not (s is Dictionary and str((s as Dictionary).get("id", "")) == "CH_009")
	), "last board snapshot unchanged: summoned split babies excluded")
	scene.queue_free()
	await process_frame
