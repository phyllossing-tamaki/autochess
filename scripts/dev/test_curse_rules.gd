# -*- coding: utf-8 -*-
## 血契·诅咒规则单测（CurseRules + 数据 + 通用边界）。
## godot --headless --path . -s res://scripts/dev/test_curse_rules.gd
extends SceneTree

var _pass := 0
var _fail := 0


class CountRule extends BattleRule:
	var on_attacks: int = 0
	var after_attacks: int = 0
	var modifies: int = 0
	func on_attack(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> void:
		on_attacks += 1
	func after_attack(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, _dealt: int) -> void:
		after_attacks += 1
	func modify_damage(_sim: BattleSim, _src: Variant, _target: BattleUnit, amount: int) -> int:
		modifies += 1
		return amount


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


func _new_sim(seed: int = 1, extra: Array = []) -> Dictionary:
	var sim := BattleSim.new(seed)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.bounds = Rect2i(0, 0, 8, 4)
	var equip := EquipRules.new()
	var curse := CurseRules.new()
	sim.rules.append(equip)
	sim.rules.append(curse)
	var blood: BloodRules = null
	var oath: OathRules = null
	var undead: UndeadRules = null
	for name: String in extra:
		match name:
			"blood":
				blood = BloodRules.new()
				sim.rules.append(blood)
			"oath":
				oath = OathRules.new()
				sim.rules.append(oath)
			"undead":
				undead = UndeadRules.new()
				sim.rules.append(undead)
			"human":
				sim.rules.append(HumanRules.new())
			"vitality":
				sim.rules.append(VitalityRules.new())
			"relic":
				sim.rules.append(RelicRules.new())
	return {"sim": sim, "curse": curse, "blood": blood, "oath": oath, "undead": undead}


func _initialize() -> void:
	_test_data()
	_test_tiers_and_relics()
	_test_curse_ticks_and_timeline()
	_test_skills_and_attach()
	_test_death_transfer_revive_split()
	_test_damage_attribution_and_interactions()
	_test_smoke_and_unchanged()
	print("curse rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_data() -> void:
	var chars := RuleData.index("characters")
	var c8: Dictionary = chars.get("CH_008", {})
	_check(str(c8.get("name_zh", "")) == "暗精灵咒师" and str(c8.get("race", "")) == "精灵"
		and str(c8.get("class", "")) == "术士" and int(c8.get("cost", 0)) == 20
		and int(c8.get("hp", 0)) == 100 and int(c8.get("atk", 0)) == 22
		and int(c8.get("mana", 0)) == 80 and str(c8.get("skill_id", "")) == "SKL_019",
		"CH_008 data: 暗精灵咒师/精灵/术士 20, stats kept, mana80 SKL_019")
	var c41: Dictionary = chars.get("CH_041", {})
	_check(str(c41.get("name_zh", "")) == "魔化战士" and str(c41.get("race", "")) == "恶魔"
		and str(c41.get("class", "")) == "战士" and str(c41.get("rarity", "")) == "优秀"
		and int(c41.get("cost", 0)) == 20 and int(c41.get("hp", 0)) == 140
		and int(c41.get("atk", 0)) == 18 and int(c41.get("def", 0)) == 5
		and int(c41.get("atk_speed", 0)) == 10 and int(c41.get("range", 0)) == 1
		and int(c41.get("mana", -1)) == 0 and str(c41.get("skill_id", "")) == "SKL_020"
		and str(c41.get("icon", "")) == "warrior",
		"CH_041 data: 魔化战士 恶魔/战士 优秀20, 140 HP, SKL_020")
	_check(int(chars.get("CH_016", {}).get("mana", 0)) == 60
		and str(chars.get("CH_016", {}).get("skill_id", "")) == "SKL_018"
		and int(chars.get("CH_026", {}).get("mana", 0)) == 80
		and str(chars.get("CH_026", {}).get("skill_id", "")) == "SKL_021"
		and int(chars.get("CH_032", {}).get("mana", 0)) == 80
		and str(chars.get("CH_032", {}).get("skill_id", "")) == "SKL_023"
		and int(chars.get("CH_033", {}).get("mana", 0)) == 80
		and str(chars.get("CH_033", {}).get("skill_id", "")) == "SKL_022"
		and int(chars.get("CH_036", {}).get("mana", 0)) == 60
		and str(chars.get("CH_036", {}).get("skill_id", "")) == "SKL_007",
		"caster data: CH_016/026/032/033/036 mana and skills")
	var skills := RuleData.index("skills")
	_check(str(skills.get("SKL_018", {}).get("name_zh", "")) == "蚀咒"
		and str(skills.get("SKL_019", {}).get("name_zh", "")) == "瘟咒"
		and str(skills.get("SKL_020", {}).get("name_zh", "")) == "嗜血"
		and str(skills.get("SKL_021", {}).get("name_zh", "")) == "血焰"
		and str(skills.get("SKL_022", {}).get("name_zh", "")) == "引爆"
		and str(skills.get("SKL_023", {}).get("name_zh", "")) == "焚身",
		"skills SKL_018~023 names populated")
	var eq := RuleData.index("equipment")
	_check(str(eq.get("EQP_026", {}).get("name_zh", "")) == "蚀心杖"
		and str(eq.get("EQP_026", {}).get("rarity", "")) == "优质"
		and str(eq.get("EQP_026", {}).get("forge_from", "")) == "EQP_005"
		and str(eq.get("EQP_027", {}).get("name_zh", "")) == "血祭杖"
		and str(eq.get("EQP_028", {}).get("forge_from", "")) == "EQP_001"
		and str(eq.get("EQP_029", {}).get("forge_from", "")) == "EQP_006"
		and str(eq.get("EQP_030", {}).get("name_zh", "")) == "血咒契约"
		and str(eq.get("EQP_030", {}).get("rarity", "")) == "传说"
		and str(eq.get("EQP_030", {}).get("forge_from", "")) == "EQP_026|EQP_027"
		and str(eq.get("EQP_031", {}).get("grant_trait", "")) == "race:恶魔"
		and str(eq.get("EQP_032", {}).get("grant_trait", "")) == "class:术士"
		and str(eq.get("EQP_045", {}).get("name_zh", "")) == "永劫王冠"
		and str(eq.get("EQP_045", {}).get("rarity", "")) == "神话",
		"equipment EQP_026~032/045 populated with forge/grants")
	var relics := RuleData.index("relics")
	_check(str(relics.get("REL_006", {}).get("name_zh", "")) == "干涸圣杯"
		and str(relics.get("REL_007", {}).get("name_zh", "")) == "血月石",
		"relics REL_006/007 populated")
	var events := RuleData.index("events")
	_check(str(events.get("EVT_009", {}).get("name_zh", "")) == "血月祭坛"
		and str(events.get("EVT_010", {}).get("name_zh", "")) == "女巫的坩埚"
		and str(events.get("EVT_011", {}).get("name_zh", "")) == "被缚的恶魔",
		"events EVT_009~011 populated")
	var syn := RuleData.index("synergies")
	_check(str(syn.get("SYN_005", {}).get("tier1_effect", "")).contains("先扣自己 10% 最大生命")
		and str(syn.get("SYN_005", {}).get("tier1_effect", "")).contains("技能伤害 +60%")
		and str(syn.get("SYN_005", {}).get("tier1_effect", "")).contains("层数 +60%")
		and str(syn.get("SYN_005", {}).get("tier2_effect", "")).contains("25%")
		and str(syn.get("SYN_005", {}).get("tier2_effect", "")).contains("攻速 +4%")
		and not str(syn.get("SYN_005", {}).get("tier1_effect", "")).contains("全体友军伤害")
		and str(syn.get("SYN_014", {}).get("tier1_effect", "")).contains("每次命中附 2 层诅咒")
		and str(syn.get("SYN_014", {}).get("tier2_effect", "")).contains("30 层")
		and str(syn.get("SYN_014", {}).get("tier2_effect", "")).contains("一半")
		and not str(syn.get("SYN_014", {}).get("tier2_effect", "")).contains("全体友军伤害"),
		"synergy texts updated to v0.3 values and old damage text removed")
	var eff := RuleData.index("effects")
	_check(str(eff.get("EFF_SYN_DEMON_2", {}).get("kind", "")) == "utility"
		and int(eff.get("EFF_SYN_DEMON_2", {}).get("value", -1)) == 0
		and str(eff.get("EFF_SYN_DEMON_4", {}).get("kind", "")) == "utility"
		and int(eff.get("EFF_SYN_DEMON_4", {}).get("value", -1)) == 0
		and str(eff.get("EFF_SYN_WARLOCK_2", {}).get("kind", "")) == "utility"
		and int(eff.get("EFF_SYN_WARLOCK_3", {}).get("value", -1)) == 0,
		"old demon/warlock damage effects replaced by utility placeholders")
	var all_chars := RuleData.table("characters")
	var all_syn := RuleData.table("synergies")
	var demons := [_mk("CH_016", 0), _mk("CH_041", 0), _mk("CH_026", 0), _mk("CH_033", 0), _mk("CH_032", 0)]
	var active_d := SynergyCalculator.active(demons, all_syn, all_chars)
	var has_d4 := active_d.any(func(a: Dictionary) -> bool:
		return str(a["id"]) == "SYN_005" and int(a["tier"]) == 2 and int(a["count"]) == 5)
	_check(has_d4, "5 demons activate 4-tier (2/4)")
	var locks := [_mk("CH_016", 0), _mk("CH_008", 0), _mk("CH_033", 0), _mk("CH_036", 0)]
	var active_w := SynergyCalculator.active(locks, all_syn, all_chars)
	var has_w3 := active_w.any(func(a: Dictionary) -> bool:
		return str(a["id"]) == "SYN_014" and int(a["tier"]) == 2 and int(a["count"]) == 4)
	_check(has_w3, "4 warlocks activate 3-tier (2/3)")
	var k := _mk("CH_001", 0, 0, 0, 1, ["EQP_032"])
	_check(SynergyCalculator.unit_has_trait(k, "class", "术士", all_chars),
		"EQP_032 grants 术士 trait for counts")
	var demon_k := _mk("CH_001", 0, 0, 0, 1, ["EQP_031"])
	_check(SynergyCalculator.unit_has_trait(demon_k, "race", "恶魔", all_chars),
		"EQP_031 grants 恶魔 trait for counts")
	var st := RunState.new()
	st.inventory.clear()
	var plain_k := _mk("CH_001", 0, 0, 0)
	var nat_w := _mk("CH_016", 0, 1, 0)
	var nat_d := _mk("CH_016", 0, 2, 0)
	_check(st.can_equip(plain_k, "EQP_032", [plain_k]) == ""
		and st.can_equip(nat_w, "EQP_032", [nat_w]) != ""
		and st.can_equip(nat_d, "EQP_031", [nat_d]) != "",
		"generic transform can_equip: non-warlock allowed, natural/repeat blocked")
	plain_k.equips.append("EQP_031")
	_check(st.can_equip(plain_k, "EQP_032", [plain_k]) != "",
		"one legendary per character blocks second transform")
	# 转职不限制每队件数：第二名角色可带同种术士转；同名角色各带只 +1 术士人数
	var k1 := _mk("CH_001", 0, 0, 0, 1, ["EQP_032"])
	var k2 := _mk("CH_001", 0, 1, 0)
	_check(st.can_equip(k2, "EQP_032", [k1, k2]) == "",
		"same transform can be carried by multiple characters (no per-team limit)")
	k2.equips.append("EQP_032")
	var counts2 := SynergyCalculator.count_traits([k1, k2], RuleData.table("characters"))
	_check(int((counts2["class"] as Dictionary).get("术士", {}).get("count", 0)) == 1,
		"two same-name characters with 术士转 count as +1 warlock only")
	var nat_w2 := _mk("CH_016", 0, 2, 0)
	var counts3 := SynergyCalculator.count_traits([nat_w2, k1, k2], RuleData.table("characters"))
	_check(int((counts3["class"] as Dictionary).get("术士", {}).get("count", 0)) == 2,
		"same-name double 术士转 + natural warlock counts 2 total (tier1)")


func _test_tiers_and_relics() -> void:
	var d := _new_sim(11)
	var sim: BattleSim = d["sim"]
	var curse: CurseRules = d["curse"]
	sim.add_unit(_mk("CH_016", 0, 0, 0))
	sim.start_battle()
	_check(curse.warlock_tier(0) == 0 and curse.max_stacks_for_side(0) == 20,
		"1 warlock: no tier, max20")
	var d2 := _new_sim(12)
	var sim2: BattleSim = d2["sim"]
	var curse2: CurseRules = d2["curse"]
	sim2.add_unit(_mk("CH_016", 0, 0, 0))
	sim2.add_unit(_mk("CH_016", 0, 1, 0))
	sim2.add_unit(_mk("CH_008", 0, 2, 0))
	sim2.start_battle()
	_check(curse2.warlock_tier(0) == 1 and curse2.max_stacks_for_side(0) == 20,
		"2 distinct warlocks (duplicate CH_016 doesn't inflate) -> tier1 max20")
	var d3 := _new_sim(13)
	var sim3: BattleSim = d3["sim"]
	var curse3: CurseRules = d3["curse"]
	sim3.add_unit(_mk("CH_016", 0, 0, 0))
	sim3.add_unit(_mk("CH_008", 0, 1, 0))
	sim3.add_unit(_mk("CH_033", 0, 2, 0))
	sim3.start_battle()
	_check(curse3.warlock_tier(0) == 2 and curse3.max_stacks_for_side(0) == 30,
		"3 warlocks -> tier2 max30")
	# 强制档位只作用 side0
	var d4 := _new_sim(14)
	var sim4: BattleSim = d4["sim"]
	var curse4: CurseRules = d4["curse"]
	curse4.force_warlock_tier = 0
	sim4.add_unit(_mk("CH_016", 0, 0, 0))
	sim4.add_unit(_mk("CH_008", 0, 0, 1))
	sim4.add_unit(_mk("CH_033", 0, 0, 2))
	for id: String in ["CH_016", "CH_008", "CH_033"]:
		sim4.add_unit(_mk(id, 1, 5, 0))
	sim4.start_battle()
	_check(curse4.warlock_tier(0) == 0 and curse4.warlock_tier(1) == 2,
		"force warlock tier applies only to side0")
	# EQP_032 counts toward side tier
	var d5 := _new_sim(15)
	var sim5: BattleSim = d5["sim"]
	var curse5: CurseRules = d5["curse"]
	sim5.add_unit(_mk("CH_016", 0, 0, 0))
	sim5.add_unit(_mk("CH_001", 0, 0, 1, 1, ["EQP_032"]))
	sim5.start_battle()
	_check(curse5.warlock_tier(0) == 1, "EQP_032 carrier counts as second warlock")
	# 永劫王冠
	var d6 := _new_sim(16)
	var sim6: BattleSim = d6["sim"]
	var curse6: CurseRules = d6["curse"]
	sim6.add_unit(_mk("CH_016", 0, 0, 0))
	sim6.add_unit(_mk("CH_008", 0, 0, 1))
	sim6.add_unit(_mk("CH_001", 0, 0, 2, 1, ["EQP_045"]))
	var t6 := _dummy(1, 5, 1)
	sim6.add_unit(t6)
	sim6.start_battle()
	curse6._add_curse(sim6, t6, 25, _mk("CH_016", 0))
	_check(curse6.max_stacks_for_side(0) == CurseRules.UNLIMITED_STACKS
		and curse6.get_curse(t6) == 25,
		"EQP_045 removes cap (25 layers allowed above 20)")
	# 干涸圣杯
	var d7 := _new_sim(17)
	var sim7: BattleSim = d7["sim"]
	var curse7: CurseRules = d7["curse"]
	sim7.relics_by_side[0] = ["REL_006"]
	sim7.add_unit(_mk("CH_016", 0, 0, 0))
	var e1 := _dummy(1, 5, 1)
	var e2 := _dummy(1, 5, 2)
	sim7.add_unit(e1); sim7.add_unit(e2)
	sim7.start_battle()
	_check(curse7.get_curse(e1) == 2 and curse7.get_curse(e2) == 2
		and curse7.get_last_applier(e1) == null,
		"REL_006 start: all enemies get 2 curse with no applier")
	# 双方都有圣杯
	var d8 := _new_sim(18)
	var sim8: BattleSim = d8["sim"]
	var curse8: CurseRules = d8["curse"]
	sim8.relics_by_side[0] = ["REL_006"]
	sim8.relics_by_side[1] = ["REL_006"]
	var a8 := _mk("CH_016", 0, 0, 0)
	var b8 := _dummy(1, 5, 1)
	sim8.add_unit(a8); sim8.add_unit(b8)
	sim8.start_battle()
	_check(curse8.get_curse(a8) == 2 and curse8.get_curse(b8) == 2,
		"REL_006 both sides curse each other")


func _test_curse_ticks_and_timeline() -> void:
	# 2 术士普攻附 2 层；逐秒伤害/增长手算
	var d := _new_sim(21)
	var sim: BattleSim = d["sim"]
	var curse: CurseRules = d["curse"]
	var caster := _mk("CH_016", 0, 1, 1)
	var ally := _mk("CH_008", 0, 0, 0)
	var target := _dummy(1, 5, 1, 1000)
	target.defense = 500
	sim.add_unit(caster); sim.add_unit(ally); sim.add_unit(target)
	var counter := CountRule.new()
	sim.rules.append(counter)
	sim.start_battle()
	caster.crit_chance = 0.0
	sim.tick = 1
	sim._attack(caster, target)
	var hp0 := target.hp
	_check(curse.get_curse(target) == 2 and curse.get_last_applier(target) == caster
		and counter.on_attacks == 1 and counter.after_attacks == 1,
		"2-warlock basic attack attaches 2 curse and records last applier")
	counter.on_attacks = 0
	counter.after_attacks = 0
	counter.modifies = 0
	sim.tick = 10
	curse.on_tick(sim)
	_check(target.hp == hp0, "curse age9: no tick damage")
	sim.tick = 11
	curse.on_tick(sim)
	_check(target.hp == hp0 - 2 and curse.total_curse_damage(0) == 2,
		"tick11 (age10): 2 layers deal 2, armor ignored")
	sim.tick = 21
	curse.on_tick(sim)
	_check(target.hp == hp0 - 4, "tick21: 2 layers deal 2 (total4)")
	sim.tick = 31
	curse.on_tick(sim)
	_check(target.hp == hp0 - 6 and curse.get_curse(target) == 3,
		"tick31 (age30): damage old2 then growth +ceil(2/2)=1 -> 3 layers")
	sim.tick = 41
	curse.on_tick(sim)
	_check(target.hp == hp0 - 9, "tick41: 3 layers deal 3")
	sim.tick = 61
	curse.on_tick(sim)
	_check(target.hp == hp0 - 12 and curse.get_curse(target) == 5,
		"tick61: damage3 then growth +ceil(3/2)=2 -> 5 layers")
	_check(counter.on_attacks == 0 and counter.after_attacks == 0 and counter.modifies == 0,
		"curse damage does not trigger on_attack/after_attack/modify_damage")
	# 护盾可挡，实际扣血才计统计/伤害
	target.shield = 7
	sim.tick = 71
	curse.on_tick(sim)
	_check(target.hp == hp0 - 12 and target.shield == 2 and curse.total_curse_damage(0) == 12,
		"curse tick5: shield 7 absorbs5 -> shield2, no HP loss/stats")
	sim.tick = 81
	curse.on_tick(sim)
	_check(target.hp == hp0 - 15 and target.shield == 0 and curse.total_curse_damage(0) == 15,
		"curse tick: shield absorbs2 then HP loses3, stats count actual3")
	# 增长上限与按目标首次中诅咒计时
	var d2 := _new_sim(22)
	var sim2: BattleSim = d2["sim"]
	var curse2: CurseRules = d2["curse"]
	var w1 := _mk("CH_016", 0, 0, 0)
	var w2 := _mk("CH_008", 0, 0, 1)
	var t2 := _dummy(1, 5, 1, 1000)
	sim2.add_unit(w1); sim2.add_unit(w2); sim2.add_unit(t2)
	sim2.start_battle()
	curse2._add_curse(sim2, t2, 18, w1)
	sim2.tick = 30
	curse2.on_tick(sim2)
	_check(t2.hp == 1000 - 18 and curse2.get_curse(t2) == 20,
		"tier1 cap20: 18 dmg then +ceil(9)=27 capped20")
	sim2.tick = 60
	curse2.on_tick(sim2)
	_check(t2.hp == 1000 - 38 and curse2.get_curse(t2) == 20, "cap20 stays at 20")
	# 3术士 cap30
	var d3 := _new_sim(23)
	var sim3: BattleSim = d3["sim"]
	var curse3: CurseRules = d3["curse"]
	sim3.add_unit(_mk("CH_016", 0, 0, 0))
	sim3.add_unit(_mk("CH_008", 0, 0, 1))
	sim3.add_unit(_mk("CH_033", 0, 0, 2))
	var t3 := _dummy(1, 5, 1, 1000)
	sim3.add_unit(t3)
	sim3.start_battle()
	curse3._add_curse(sim3, t3, 25, sim3.units[0])
	sim3.tick = 30
	curse3.on_tick(sim3)
	_check(t3.hp == 1000 - 25 and curse3.get_curse(t3) == 30,
		"tier2 cap30: 25 dmg then +ceil(12.5)=13 capped30")
	# 按每名敌人首次中诅咒起算
	var d4 := _new_sim(24)
	var sim4: BattleSim = d4["sim"]
	var curse4: CurseRules = d4["curse"]
	var a4 := _mk("CH_016", 0, 0, 0)
	var b4 := _mk("CH_008", 0, 0, 1)
	var eA := _dummy(1, 5, 1, 1000)
	var eB := _dummy(1, 5, 2, 1000)
	sim4.add_unit(a4); sim4.add_unit(b4); sim4.add_unit(eA); sim4.add_unit(eB)
	sim4.start_battle()
	curse4._add_curse(sim4, eA, 1, a4)
	sim4.tick = 5
	curse4._add_curse(sim4, eB, 1, a4)
	sim4.tick = 10
	curse4.on_tick(sim4)
	_check(eA.hp == 999 and eB.hp == 1000, "timeline starts per target (A ticks at10, B at age5 no)")
	sim4.tick = 35
	curse4.on_tick(sim4)
	_check(eA.hp == 999 and curse4.get_curse(eA) == 1
		and eB.hp == 999 and curse4.get_curse(eB) == 2,
		"B age30 at tick35: damage1 then growth2; A age35 untouched")


func _test_skills_and_attach() -> void:
	# 蚀咒 3/6/20 基础（1★/2★/3★）
	for star: int in [1, 2, 3]:
		var d := _new_sim(30 + star)
		var sim: BattleSim = d["sim"]
		var curse: CurseRules = d["curse"]
		curse.force_warlock_tier = 0
		var caster := _mk("CH_016", 0, 0, 0, star)
		var target := _dummy(1, 5, 1, 1000)
		sim.add_unit(caster); sim.add_unit(target)
		sim.start_battle()
		sim._resolve_cast(caster)
		var expect: int = [3, 6, 20][star - 1]
		_check(curse.get_curse(target) == expect,
			"蚀咒 %d★ with tier0 helper: %d layers" % [star, expect])
	# 2 术士命中 +2：用 3 术士（上限30）避免 20+2 被 20 上限截断
	var d2 := _new_sim(35)
	var sim2: BattleSim = d2["sim"]
	var curse2: CurseRules = d2["curse"]
	sim2.add_unit(_mk("CH_016", 0, 0, 0, 3))
	sim2.add_unit(_mk("CH_008", 0, 1, 0))
	sim2.add_unit(_mk("CH_033", 0, 0, 1))
	var t2 := _dummy(1, 5, 1, 1000)
	sim2.add_unit(t2)
	sim2.start_battle()
	sim2._resolve_cast(sim2.units[0])
	_check(curse2.get_curse(t2) == 22,
		"蚀咒 3★ 20 + 2-warlock skill hit adds 2: 20+2=22 (cap30)")
	# 三星蚀咒扩散到目标周围 2 格，每人全额（3 术士上限30 → 20+2=22）
	var d2b := _new_sim(351)
	var sim2b: BattleSim = d2b["sim"]
	var curse2b: CurseRules = d2b["curse"]
	var etcher := _mk("CH_016", 0, 1, 0, 3)
	var w2b := _mk("CH_008", 0, 0, 0)
	var w3b := _mk("CH_033", 0, 0, 1)
	var etgt := _dummy(1, 3, 1, 1000)
	var enear1 := _dummy(1, 4, 1, 1000)
	var enear2 := _dummy(1, 3, 3, 1000)
	var efar := _dummy(1, 6, 1, 1000)
	for u: BattleUnit in [etcher, w2b, w3b, etgt, enear1, enear2, efar]:
		sim2b.add_unit(u)
	sim2b.start_battle()
	sim2b._resolve_cast(etcher)
	_check(curse2b.get_curse(etgt) == 22 and curse2b.get_curse(enear1) == 22
		and curse2b.get_curse(enear2) == 22 and curse2b.get_curse(efar) == 0,
		"3★ etch spreads full 20+2 layers to enemies within 2 cells; dist3 untouched")
	# 瘟咒：复制一半（向下取整）、目标无诅咒附3、2术士命中+2
	var d3 := _new_sim(36)
	var sim3: BattleSim = d3["sim"]
	var curse3: CurseRules = d3["curse"]
	curse3.force_warlock_tier = 0
	var caster3 := _mk("CH_008", 0, 0, 1)
	var target3 := _dummy(1, 5, 1, 500)
	var near1 := _dummy(1, 5, 2, 1000)
	var near2 := _dummy(1, 6, 1, 1000)
	var far3 := _dummy(1, 7, 3, 1000)
	for u: BattleUnit in [caster3, target3, near1, near2, far3]:
		sim3.add_unit(u)
	sim3.start_battle()
	curse3._add_curse(sim3, target3, 5, caster3)
	sim3._resolve_cast(caster3)
	_check(curse3.get_curse(target3) == 5 and curse3.get_curse(near1) == 2
		and curse3.get_curse(near2) == 2 and curse3.get_curse(far3) == 0,
		"瘟咒 tier0: 5 -> floor half2 to 1-cell neighbors, target/far unchanged")
	# 目标无诅咒 -> 3层（tier0）；tier1 下 3+命中2=5
	var d4 := _new_sim(37)
	var sim4: BattleSim = d4["sim"]
	var curse4: CurseRules = d4["curse"]
	curse4.force_warlock_tier = 0
	var caster4 := _mk("CH_008", 0, 0, 1)
	var target4 := _dummy(1, 5, 1, 500)
	sim4.add_unit(caster4); sim4.add_unit(target4)
	sim4.start_battle()
	sim4._resolve_cast(caster4)
	_check(curse4.get_curse(target4) == 3, "瘟咒 target no curse -> base 3 at tier0")
	var d5 := _new_sim(38)
	var sim5: BattleSim = d5["sim"]
	var curse5: CurseRules = d5["curse"]
	curse5.force_warlock_tier = 1
	var caster5 := _mk("CH_008", 0, 0, 1)
	var target5 := _dummy(1, 5, 1, 500)
	var near5 := _dummy(1, 5, 2, 1000)
	sim5.add_unit(caster5); sim5.add_unit(target5); sim5.add_unit(near5)
	sim5.start_battle()
	curse5._add_curse(sim5, target5, 6, caster5)
	sim5._resolve_cast(caster5)
	_check(curse5.get_curse(target5) == 8 and curse5.get_curse(near5) == 5,
		"瘟咒 tier1: copy3+hit2=5 neighbor; target 6+hit2=8")
	# 引爆：20层=80；2恶魔献血后+60% =128；层数减半10
	var d6 := _new_sim(39, ["blood"])
	var sim6: BattleSim = d6["sim"]
	var curse6: CurseRules = d6["curse"]
	var blood6: BloodRules = d6["blood"]
	curse6.force_warlock_tier = 0
	blood6.force_demon_tier = 0
	var caster6 := _mk("CH_033", 0, 0, 1)
	var target6 := _dummy(1, 5, 1, 1000)
	sim6.add_unit(caster6); sim6.add_unit(target6)
	sim6.start_battle()
	curse6._add_curse(sim6, target6, 20, caster6)
	sim6._resolve_cast(caster6)
	_check(target6.hp == 1000 - 80 and curse6.get_curse(target6) == 10,
		"引爆 tier0/no blood: 20 layers -> 80 damage, halved to10")
	var d7 := _new_sim(40, ["blood"])
	var sim7: BattleSim = d7["sim"]
	var curse7: CurseRules = d7["curse"]
	var blood7: BloodRules = d7["blood"]
	curse7.force_warlock_tier = 0
	blood7.force_demon_tier = 1
	var caster7 := _mk("CH_033", 0, 0, 1)
	var target7 := _dummy(1, 5, 1, 1000)
	sim7.add_unit(caster7); sim7.add_unit(target7)
	sim7.start_battle()
	curse7._add_curse(sim7, target7, 20, caster7)
	sim7._resolve_cast(caster7)
	# 165 * 10% = 16.5 → round 17 献血；80 * 1.6 = 128
	_check(caster7.hp == 165 - 17 and target7.hp == 1000 - 128
		and curse7.get_curse(target7) == 10,
		"引爆 + 2恶魔献血: pay17, 80×1.60=128, layers half10")
	# 2术士普攻附层与转职；非术士不附
	var d8 := _new_sim(41)
	var sim8: BattleSim = d8["sim"]
	var curse8: CurseRules = d8["curse"]
	var c8 := _mk("CH_016", 0, 1, 1)
	var ally8 := _mk("CH_008", 0, 0, 0)
	var nonw := _mk("CH_001", 0, 2, 1)
	var t8 := _dummy(1, 5, 1, 1000)
	for u: BattleUnit in [c8, ally8, nonw, t8]:
		sim8.add_unit(u)
	sim8.start_battle()
	sim8._attack(c8, t8)
	sim8._attack(nonw, t8)
	_check(curse8.get_curse(t8) == 2, "2-warlock passive: basic +2, non-warlock no curse")
	# 转职术士普攻和技能（法师火球多目标）
	var d9 := _new_sim(42, ["human"])
	var sim9: BattleSim = d9["sim"]
	var curse9: CurseRules = d9["curse"]
	var mage9 := _mk("CH_003", 0, 1, 1, 1, ["EQP_032"])
	var w9 := _mk("CH_016", 0, 0, 0)
	var e1_9 := _dummy(1, 2, 1, 100)
	var e2_9 := _dummy(1, 2, 2, 1000)
	for u: BattleUnit in [mage9, w9, e1_9, e2_9]:
		sim9.add_unit(u)
	sim9.start_battle()
	sim9._resolve_cast(mage9)
	_check(curse9.get_curse(e1_9) == 2 and curse9.get_curse(e2_9) == 2,
		"EQP_032 mage fireball main+splash each attach 2 curse (2-warlock)")
	# 蚀心杖每第2次普攻 +3；无术士羁绊也行
	var d10 := _new_sim(43)
	var sim10: BattleSim = d10["sim"]
	var curse10: CurseRules = d10["curse"]
	var k10 := _mk("CH_001", 0, 1, 1, 1, ["EQP_026"])
	var t10 := _dummy(1, 5, 1, 100000)
	sim10.add_unit(k10); sim10.add_unit(t10)
	sim10.start_battle()
	var seq: Array = []
	for i: int in 6:
		sim10._attack(k10, t10)
		seq.append(curse10.get_curse(t10))
	_check(seq == [0, 3, 3, 6, 6, 9], "蚀心杖: +3 on 2nd, 4th and 6th basic attack")
	# 冥火每发1层
	var d11 := _new_sim(44, ["undead"])
	var sim11: BattleSim = d11["sim"]
	var curse11: CurseRules = d11["curse"]
	var lock11 := _mk("CH_036", 0, 0, 1)
	var ally11 := _mk("CH_016", 0, 0, 0)
	var t11 := _dummy(1, 4, 1, 100000)
	for u: BattleUnit in [lock11, ally11, t11]:
		sim11.add_unit(u)
	sim11.start_battle()
	sim11.ashes[0] = 2
	sim11._resolve_cast(lock11)
	_check(curse11.get_curse(t11) == 4, "冥火 2 bolts each attach 2 curse (total4)")
	# 血咒契约：累计献血每满6点给所有敌人1层，余数保留
	var d12 := _new_sim(45, ["blood"])
	var sim12: BattleSim = d12["sim"]
	var curse12: CurseRules = d12["curse"]
	var blood12: BloodRules = d12["blood"]
	var carrier12 := _mk("CH_016", 0, 0, 1, 1, ["EQP_030"])
	var e12a := _dummy(1, 5, 1, 100000)
	var e12b := _dummy(1, 5, 2, 100000)
	for u: BattleUnit in [carrier12, e12a, e12b]:
		sim12.add_unit(u)
	sim12.start_battle()
	blood12.pay_blood(sim12, carrier12, 25)
	# 25 / 6 = 4 层余 1
	_check(curse12.get_curse(e12a) == 4 and curse12.get_curse(e12b) == 4
		and carrier12.hp == 75,
		"血咒契约 25 paid -> 4 layers all enemies, remainder1")
	blood12.pay_blood(sim12, carrier12, 5)
	# 余1+5=6 -> 第5层，余0
	_check(curse12.get_curse(e12a) == 5 and curse12.get_curse(e12b) == 5,
		"血咒契约 remainder1+5 triggers 5th layer")
	blood12.pay_blood(sim12, carrier12, 4)
	_check(curse12.get_curse(e12a) == 5, "血咒契约 partial4 keeps remainder4")
	blood12.pay_blood(sim12, carrier12, 6)
	# 余4+6=10 -> 触发1次余4 → 第6层
	_check(curse12.get_curse(e12a) == 6 and blood12.paid_total(carrier12) == 40,
		"血咒契约 4+6 reaches next step (6 layers, paid40)")
	# 2 恶魔 + 血祭杖：附诅咒技能层数 +60%+60%（向上取整），含 2术士命中+2
	var d12b := _new_sim(451, ["blood"])
	var sim12b: BattleSim = d12b["sim"]
	var curse12b: CurseRules = d12b["curse"]
	var demon_cast := _mk("CH_016", 0, 0, 0, 1, ["EQP_027"])
	var demon_mate := _mk("CH_041", 0, 0, 1)
	var warlock_mate := _mk("CH_008", 0, 0, 2)
	var target12b := _dummy(1, 5, 1, 1000)
	for u: BattleUnit in [demon_cast, demon_mate, warlock_mate, target12b]:
		sim12b.add_unit(u)
	sim12b.start_battle()
	sim12b._resolve_cast(demon_cast)
	# 100 血：2恶魔10 + 血祭杖8 = 18；1★蚀咒3×(1+0.6+0.6)=6.6→ceil7；2术士命中+2 → 9
	_check(demon_cast.hp == 82 and curse12b.get_curse(target12b) == 9,
		"2-demon + 血祭杖 curse layers: 3×(1+0.6+0.6)=6.6→7 + hit2 =9; pay18")
	# 2 恶魔单独（无血祭杖）：3×1.6=4.8→5 + hit2=7；付10
	var d12c := _new_sim(452, ["blood"])
	var sim12c: BattleSim = d12c["sim"]
	var curse12c: CurseRules = d12c["curse"]
	var demon_cast2 := _mk("CH_016", 0, 0, 0, 1)
	var target12c := _dummy(1, 5, 1, 1000)
	sim12c.add_unit(demon_cast2); sim12c.add_unit(_mk("CH_041", 0, 1, 0))
	sim12c.add_unit(_mk("CH_008", 0, 2, 0)); sim12c.add_unit(target12c)
	sim12c.start_battle()
	sim12c._resolve_cast(demon_cast2)
	_check(demon_cast2.hp == 90 and curse12c.get_curse(target12c) == 7,
		"2-demon only curse layers: 3×1.6=4.8→ceil5 + hit2=7; pay10")
	# 血咒契约由真实施法献血触发：165 血付 10%→17 → 每 6 点 1 层，17→2 层余5
	var d12d := _new_sim(453, ["blood"])
	var sim12d: BattleSim = d12d["sim"]
	var curse12d: CurseRules = d12d["curse"]
	var contract_caster := _mk("CH_032", 0, 0, 1, 1, ["EQP_030"])
	var target12d := _dummy(1, 5, 1, 1000)
	var target12e := _dummy(1, 5, 2, 1000)
	for u: BattleUnit in [contract_caster, _mk("CH_041", 0, 1, 0), target12d, target12e]:
		sim12d.add_unit(u)
	sim12d.start_battle()
	sim12d._resolve_cast(contract_caster)
	_check(contract_caster.hp == 148 and curse12d.get_curse(target12d) == 2
		and curse12d.get_curse(target12e) == 2,
		"blood contract on cast: pay17 → 2 layers to all enemies (remainder5)")
	# 术士转：目标每层诅咒使携带者伤害 +1%
	var d13 := _new_sim(46)
	var sim13: BattleSim = d13["sim"]
	var curse13: CurseRules = d13["curse"]
	var k13 := _mk("CH_001", 0, 0, 1, 1, ["EQP_032"])
	var e13 := _dummy(1, 5, 1, 1000)
	sim13.add_unit(k13); sim13.add_unit(e13)
	sim13.start_battle()
	curse13._add_curse(sim13, e13, 6, k13)
	sim13.deal_damage(k13, e13, 100)
	_check(e13.hp == 1000 - 106, "EQP_032 carrier deals +1% per curse layer (6 -> 106)")
	# EQP_032 对诅咒持续伤害也 +1%/层
	curse13._add_curse(sim13, e13, 4, k13)  # total10
	sim13.tick = 10
	curse13.on_tick(sim13)
	# 10 stacks × 10% = +10% -> round(10*1.1)=11
	_check(e13.hp == 1000 - 106 - 11, "EQP_032 boosts curse tick too (10 -> 11)")


func _test_death_transfer_revive_split() -> void:
	# 3术士死亡转移：最近同阵营存活、平局编号靠前、clamp上限
	var d := _new_sim(51)
	var sim: BattleSim = d["sim"]
	var curse: CurseRules = d["curse"]
	sim.add_unit(_mk("CH_016", 0, 0, 0))
	sim.add_unit(_mk("CH_008", 0, 0, 1))
	sim.add_unit(_mk("CH_033", 0, 0, 2))
	var dead := _mk("CH_010", 1, 5, 1)
	var tieA := _mk("CH_009", 1, 6, 1)
	var tieB := _mk("CH_004", 1, 4, 1)
	var far := _mk("CH_005", 1, 7, 3)
	for e: BattleUnit in [dead, tieA, tieB, far]:
		sim.add_unit(e)
	sim.start_battle()
	curse._add_curse(sim, dead, 25, sim.units[0])
	curse._add_curse(sim, tieA, 0, sim.units[0])
	curse._add_curse(sim, tieB, 0, sim.units[0])
	# dead(5,1) 与 tieA(6,1)/tieB(4,1) 距离均1；编号 CH_004 < CH_009
	sim.deal_damage(sim.units[0], dead, 9999)
	_check(not dead.is_alive() and curse.get_curse(dead) == 0
		and curse.get_curse(tieB) == 13 and curse.get_curse(tieA) == 0
		and curse.get_curse(far) == 0,
		"3-warlock death transfer: ceil half 13 to nearest tie lower id CH_004; others 0")
	# 2术士（tier1）死亡只清空不转移
	var d2 := _new_sim(52)
	var sim2: BattleSim = d2["sim"]
	var curse2: CurseRules = d2["curse"]
	sim2.add_unit(_mk("CH_016", 0, 0, 0))
	sim2.add_unit(_mk("CH_008", 0, 0, 1))
	var dead2 := _mk("CH_010", 1, 5, 1)
	var other2 := _mk("CH_009", 1, 6, 1)
	sim2.add_unit(dead2); sim2.add_unit(other2)
	sim2.start_battle()
	curse2._add_curse(sim2, dead2, 5, sim2.units[0])
	sim2.deal_damage(sim2.units[0], dead2, 9999)
	_check(curse2.get_curse(dead2) == 0 and curse2.get_curse(other2) == 0,
		"tier1 (2 warlocks): death clears curse, no transfer")
	# 复生：倒下（含将要复生）先清空/转移，复生后0
	var d3 := _new_sim(53, ["undead"])
	var sim3: BattleSim = d3["sim"]
	var curse3: CurseRules = d3["curse"]
	sim3.add_unit(_mk("CH_016", 0, 0, 0))
	sim3.add_unit(_mk("CH_008", 0, 0, 1))
	sim3.add_unit(_mk("CH_033", 0, 0, 2))
	var und1 := _mk("CH_017", 1, 5, 1)
	var und2 := _mk("CH_021", 1, 6, 1)
	sim3.add_unit(und1); sim3.add_unit(und2)
	sim3.start_battle()
	_check(und1.revives_left == 1, "2 undead enemy get revive charge")
	curse3._add_curse(sim3, und1, 4, sim3.units[0])
	sim3.deal_damage(sim3.units[0], und1, 9999)
	_check(curse3.get_curse(und1) == 0 and not und1.is_alive()
		and sim3.will_return(und1) and curse3.get_curse(und2) == 2,
		"will-revive death: transfer ceil half 2 to nearest, source cleared")
	# 冻结所有单位避免复生后被再次附诅咒，跑 tick 让复生队列生效
	for u: BattleUnit in sim3.units:
		u.atk_cd = 999999.0
		u.move_cd = 999999
		u.max_mana = 0
		u.mana = 0
	for _i: int in 35:
		sim3.step()
	_check(und1.is_alive() and curse3.get_curse(und1) == 0,
		"revived enemy starts with 0 curse")
	# 分裂母体也按倒下处理（on_death_pre 不受规则顺序影响）
	var d4 := _new_sim(54, ["undead"])
	var sim4: BattleSim = d4["sim"]
	var curse4: CurseRules = d4["curse"]
	sim4.add_unit(_mk("CH_016", 0, 0, 0))
	sim4.add_unit(_mk("CH_008", 0, 0, 1))
	sim4.add_unit(_mk("CH_033", 0, 0, 2))
	var slime := _mk("CH_012", 1, 4, 1)
	var mate := _mk("CH_010", 1, 5, 1)
	sim4.add_unit(slime); sim4.add_unit(mate)
	sim4.start_battle()
	curse4._add_curse(sim4, slime, 6, sim4.units[0])
	sim4.deal_damage(sim4.units[0], slime, 9999)
	_check(curse4.get_curse(slime) == 0 and curse4.get_curse(mate) == 3,
		"split mother death also transfers half (ceil 3) to nearest ally")
	for _i: int in 2:
		sim4.step()
	_check(curse4.get_curse(mate) == 3, "spawned slime babies don't duplicate curse")


func _test_damage_attribution_and_interactions() -> void:
	# 最后施加者统计、死亡施加者继续扣血
	var d := _new_sim(61)
	var sim: BattleSim = d["sim"]
	var curse: CurseRules = d["curse"]
	var a := _mk("CH_016", 0, 0, 0)
	var b := _mk("CH_008", 0, 0, 1)
	var target := _dummy(1, 5, 1, 1000)
	for u: BattleUnit in [a, b, target]:
		sim.add_unit(u)
	sim.start_battle()
	curse._add_curse(sim, target, 5, a)
	curse._add_curse(sim, target, 1, b)
	sim.tick = 10
	curse.on_tick(sim)
	_check(target.hp == 994 and b.damage_dealt == 6 and a.damage_dealt == 0
		and curse.total_curse_damage(0) == 6 and curse.get_last_applier(target) == b,
		"curse damage credited to last applier B (6), total_curse_damage 6")
	sim.deal_damage(null, b, 9999)
	_check(not b.is_alive(), "applier B died")
	sim.tick = 20
	curse.on_tick(sim)
	_check(target.hp == 994 - 6 and b.damage_dealt == 12 and curse.total_curse_damage(0) == 12,
		"dead applier's curse keeps ticking and counts damage")
	# 与守卫/Oath：不攒誓言、不被承担、不触发反击
	var d2 := _new_sim(62, ["oath"])
	var sim2: BattleSim = d2["sim"]
	var curse2: CurseRules = d2["curse"]
	var oath2: OathRules = d2["oath"]
	sim2.add_unit(_mk("CH_016", 0, 1, 1))
	for item: Array in [["CH_001", 5, 1], ["CH_006", 6, 1], ["CH_019", 5, 2], ["CH_017", 6, 2]]:
		sim2.add_unit(_mk(str(item[0]), 1, int(item[1]), int(item[2])))
	sim2.start_battle()
	var guard_target: BattleUnit = null
	for u: BattleUnit in sim2.units:
		if u.side == 1 and u.id == "CH_001":
			guard_target = u
			break
	var other_hp: Dictionary = {}
	for u: BattleUnit in sim2.units:
		if u.side == 1 and u != guard_target:
			other_hp[u] = u.hp
	guard_target.shield = 0
	var start_hp := guard_target.hp
	curse2._add_curse(sim2, guard_target, 20, sim2.units[0])
	sim2.tick = 10
	curse2.on_tick(sim2)
	var untouched := true
	for u: BattleUnit in sim2.units:
		if u.side == 1 and u != guard_target and u.hp != int(other_hp[u]):
			untouched = false
	_check(guard_target.hp == start_hp - 20 and untouched
		and oath2.get_oath(guard_target) == 0 and oath2.counter_count(guard_target) == 0,
		"curse damage bypasses Oath share/oath/counter and guard oath stays 0")
	# 与 Blood：4恶魔+饮血剑吸血按实际扣血，溢出不计；死亡不吸
	var d3 := _new_sim(63, ["blood"])
	var sim3: BattleSim = d3["sim"]
	var curse3: CurseRules = d3["curse"]
	var blood3: BloodRules = d3["blood"]
	blood3.force_demon_tier = 2
	var demon := _mk("CH_016", 0, 0, 0, 1, ["EQP_028"])
	var t3 := _dummy(1, 5, 1, 100)
	sim3.add_unit(demon); sim3.add_unit(t3)
	sim3.start_battle()
	demon.hp = 50
	curse3._add_curse(sim3, t3, 20, demon)
	sim3.tick = 10
	curse3.on_tick(sim3)
	# 吸血 25% + 25% = 50%；20 dmg -> round10=10；hp50→60
	_check(t3.hp == 80 and demon.hp == 60 and demon.damage_dealt == 20
		and t3.damage_taken == 20 and curse3.total_curse_damage(0) == 20,
		"curse lifesteal = 4-demon25% + 饮血剑25% = 50% of actual20 -> +10")
	var d4 := _new_sim(64, ["blood"])
	var sim4: BattleSim = d4["sim"]
	var curse4: CurseRules = d4["curse"]
	var blood4: BloodRules = d4["blood"]
	blood4.force_demon_tier = 2
	var demon4 := _mk("CH_016", 0, 0, 0, 1, ["EQP_028"])
	var t4 := _dummy(1, 5, 1, 10)
	sim4.add_unit(demon4); sim4.add_unit(t4)
	sim4.start_battle()
	demon4.hp = 50
	curse4._add_curse(sim4, t4, 20, demon4)
	sim4.tick = 10
	curse4.on_tick(sim4)
	# actual loss10 -> 10*50%=5; hp50→55
	_check(not t4.is_alive() and demon4.hp == 55 and curse4.total_curse_damage(0) == 10,
		"curse overkill: actual10, lifesteal 50% = 5, target dies")
	# 施加者已死：不吸血
	var d5 := _new_sim(65, ["blood"])
	var sim5: BattleSim = d5["sim"]
	var curse5: CurseRules = d5["curse"]
	var blood5: BloodRules = d5["blood"]
	blood5.force_demon_tier = 2
	var dead_caster := _mk("CH_016", 0, 0, 0, 1, ["EQP_028"])
	var t5 := _dummy(1, 5, 1, 100)
	sim5.add_unit(dead_caster); sim5.add_unit(t5)
	sim5.start_battle()
	dead_caster.hp = 50
	curse5._add_curse(sim5, t5, 20, dead_caster)
	sim5.deal_damage(null, dead_caster, 9999)
	sim5.tick = 10
	curse5.on_tick(sim5)
	_check(not dead_caster.is_alive() and dead_caster.hp == 0
		and t5.hp == 80 and curse5.total_curse_damage(0) == 20,
		"dead applier: curse still deals20 but lifesteal does not heal")


func _test_smoke_and_unchanged() -> void:
	# 无恶魔/术士时挂新规则不改变既有结果与随机顺序
	var a := _build_plain(false, 77)
	var b := _build_plain(true, 77)
	var wa := a.run()
	var wb := b.run()
	_check(wa == wb and _sig(a) == _sig(b),
		"no demons/warlocks: adding Curse/Blood rules leaves result identical")
	# 连锁死亡/转移不会无限递归，50 种子稳定结束且同种子一致
	var stable := true
	var deterministic := true
	for seed: int in 50:
		var s1 := _build_blood_battle(seed)
		var w1 := s1.run()
		var sig1 := _sig(s1)
		var s2 := _build_blood_battle(seed)
		var w2 := s2.run()
		var sig2 := _sig(s2)
		if w1 < -1 or w1 > 1 or s1.tick > BattleSim.MAX_TICKS:
			stable = false
		if w1 != w2 or sig1 != sig2:
			deterministic = false
	_check(stable, "50 seeds curse+blood battles end within MAX_TICKS")
	_check(deterministic, "same seed curse+blood battle deterministic")
	# 连锁倒下：三个1血带诅咒敌人同 tick 倒下不递归失控
	var d := _new_sim(78, ["undead"])
	var sim: BattleSim = d["sim"]
	var curse: CurseRules = d["curse"]
	for id: String in ["CH_016", "CH_008", "CH_033"]:
		sim.add_unit(_mk(id, 0, 0, 0))
	var chain: Array = []
	for i: int in 3:
		var e := _dummy(1, 5, i, 1)
		e.id = "E_%d" % i
		chain.append(e)
		sim.add_unit(e)
	sim.start_battle()
	for e: BattleUnit in chain:
		curse._add_curse(sim, e, 1, sim.units[0])
	sim.tick = 10
	curse.on_tick(sim)
	var dead_count := 0
	for e: BattleUnit in chain:
		if not e.is_alive():
			dead_count += 1
	_check(dead_count >= 1 and sim.units.size() == chain.size() + 3,
		"chain curse deaths resolve without recursion/spawn explosion")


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


func _build_blood_battle(seed: int) -> BattleSim:
	var sim := BattleSim.new(seed + 900)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.bounds = Rect2i(0, 0, 8, 4)
	for r: BattleRule in [EquipRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(), CurseRules.new(), BloodRules.new(), UndeadRules.new(), RelicRules.new()]:
		sim.rules.append(r)
	var ids0 := ["CH_016", "CH_008", "CH_033", "CH_026", "CH_041", "CH_001"]
	var ids1 := ["CH_036", "CH_032", "CH_012", "CH_017", "CH_010", "CH_007"]
	sim.relics_by_side[0] = ["REL_006"]
	sim.relics_by_side[1] = ["REL_007"]
	for i: int in ids0.size():
		var u0 := _mk(str(ids0[i]), 0, 2, i % 4)
		var u1 := _mk(str(ids1[i]), 1, 5, i % 4)
		sim.add_unit(u0)
		sim.add_unit(u1)
	return sim


func _sig(sim: BattleSim) -> String:
	var parts := PackedStringArray()
	parts.append("%d" % sim.tick)
	for u: BattleUnit in sim.units:
		parts.append("%s:%d:%d:%d:%d" % [u.id, u.side, u.hp, u.max_hp, u.star])
	return "|".join(parts)
