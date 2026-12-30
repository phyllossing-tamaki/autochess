# -*- coding: utf-8 -*-
## 战帮（兽人）规则单测：数据 / 羁绊与杂兵 / 边界 / 技能 / 装备 / 遗物 / 动态加成与还原 / 镜像战。
## godot --headless --path . -s res://scripts/dev/test_orc_rules.gd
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


func _dummy(id: String, side: int, x: int, y: int, hp: int = 1000, atk: int = 0) -> BattleUnit:
	var e := _mk(id, side, x, y)
	e.max_hp = hp
	e.hp = hp
	e.atk = atk
	e.defense = 0
	e.atk_speed = 1000.0
	e.attack_range = 1
	e.move_ticks = 999999
	e.move_cd = 999999
	e.max_mana = 0
	e.skill_id = ""
	return e


func _token(id: String, side: int, x: int, y: int, hp: int = 50) -> BattleUnit:
	var t := BattleUnit.new(id, side)
	t.is_token = true
	t.summoned = true
	t.max_hp = 100
	t.hp = hp
	t.atk = 8
	t.defense = 0
	t.atk_speed = 10.0
	t.attack_range = 2
	t.move_cd = 999999
	t.max_mana = 0
	t.x = x
	t.y = y
	return t


func _sim(rule_names: Array, seed: int = 1, relics: Array = []) -> BattleSim:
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
	return sim


func _full(seed: int = 1, relics: Array = []) -> BattleSim:
	return _sim(["equip", "human", "oath", "vitality", "curse", "blood", "undead", "relic", "orc"], seed, relics)


func _orc(sim: BattleSim) -> OrcRules:
	for r: BattleRule in sim.rules:
		if r is OrcRules:
			return r as OrcRules
	return null


func _add(sim: BattleSim, units: Array) -> void:
	for u: BattleUnit in units:
		sim.add_unit(u)


func _settle(sim: BattleSim) -> void:
	sim._settle_spawns()


func _tokens(sim: BattleSim, side: int = 0) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in sim.units:
		if u != null and u.is_token and u.side == side:
			out.append(u)
	return out


func _alive_tokens(sim: BattleSim, side: int = 0) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in _tokens(sim, side):
		if u.is_alive():
			out.append(u)
	return out


func _advance(sim: BattleSim, target_tick: int) -> void:
	while sim.tick < target_tick:
		sim.step()


func _initialize() -> void:
	_test_data()
	_test_unit_flag()
	_test_tiers_and_buffs()
	_test_no_orc_unchanged()
	_test_call_goblin_and_cap()
	_test_call_limits()
	_test_token_death_exclusions()
	_test_grave_pit_and_lantern()
	_test_curse_transfer()
	_test_beast_shield_and_crown()
	_test_synergy_banner_and_goblin_skill()
	_test_dynamic_and_clear()
	_test_war_drum_and_whistle()
	_test_throw()
	_test_charge()
	_test_totem_and_equip_rules()
	_test_protection_and_team_buffs()
	_test_mirror_matches()
	print("orc rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
func _test_data() -> void:
	var chars: Dictionary = RuleData.index("characters")
	_check(not chars.has("TOK_GOBLIN"), "TOK_GOBLIN not in characters.json")
	_check(str(OrcRules.TOKEN_ROW.get("id", "")) == "TOK_GOBLIN"
		and str(OrcRules.TOKEN_ROW.get("icon", "")) == "goblin"
		and str(OrcRules.TOKEN_ROW.get("race", "")) == "",
		"OrcRules.TOKEN_ROW constant: TOK_GOBLIN / goblin / race empty")
	var c42: Dictionary = chars.get("CH_042", {})
	_check(str(c42.get("name_zh", "")) == "兽人投掷手" and str(c42.get("race", "")) == "兽人"
		and str(c42.get("class", "")) == "游侠" and str(c42.get("rarity", "")) == "英雄"
		and int(c42.get("cost", 0)) == 50 and int(c42.get("hp", 0)) == 140
		and int(c42.get("atk", 0)) == 22 and int(c42.get("def", 0)) == 6
		and int(c42.get("atk_speed", 0)) == 10 and int(c42.get("range", 0)) == 3
		and int(c42.get("mana", 0)) == 80 and str(c42.get("skill_id", "")) == "SKL_028"
		and str(c42.get("icon", "")) == "ranger",
		"CH_042 兽人投掷手 data: 兽人/游侠/英雄50, 140/22/6/10/3/80, SKL_028, ranger")
	var c43: Dictionary = chars.get("CH_043", {})
	_check(str(c43.get("name_zh", "")) == "战争酋长" and str(c43.get("race", "")) == "兽人"
		and str(c43.get("class", "")) == "战士" and str(c43.get("rarity", "")) == "传说"
		and int(c43.get("cost", 0)) == 100 and int(c43.get("hp", 0)) == 165
		and int(c43.get("atk", 0)) == 21 and int(c43.get("def", 0)) == 8
		and int(c43.get("atk_speed", 0)) == 10 and int(c43.get("range", 0)) == 1
		and int(c43.get("mana", 0)) == 120 and str(c43.get("skill_id", "")) == "SKL_029"
		and str(c43.get("icon", "")) == "warrior",
		"CH_043 战争酋长 data: 兽人/战士/传说100, 165/21/8/10/1/120, SKL_029, warrior")
	var c09: Dictionary = chars.get("CH_009", {})
	_check(str(c09.get("name_zh", "")) == "哥布林" and int(c09.get("hp", 0)) == 80
		and int(c09.get("atk", 0)) == 14 and int(c09.get("def", 0)) == 3
		and int(c09.get("atk_speed", 0)) == 9 and int(c09.get("range", 0)) == 1
		and int(c09.get("cost", 0)) == 10 and str(c09.get("race", "")) == "兽人"
		and str(c09.get("class", "")) == "战士" and str(c09.get("skill_id", "")) == "SKL_025",
		"CH_009 哥布林 data: 80 生命 / 14 攻，职业=战士（v0.7 狩猎）")
	_check(int(chars.get("CH_023", {}).get("mana", 0)) == 60
		and str(chars.get("CH_023", {}).get("skill_id", "")) == "SKL_027",
		"CH_023 shaman mana 60 and skill SKL_027")
	_check(str(chars.get("CH_004", {}).get("skill_id", "")) == "SKL_024"
		and str(chars.get("CH_009", {}).get("skill_id", "")) == "SKL_025"
		and str(chars.get("CH_018", {}).get("skill_id", "")) == "SKL_026"
		and str(chars.get("CH_019", {}).get("skill_id", "")) == "SKL_017",
		"004/009/018 filled SKL_024/025/026; 019 keeps SKL_017")
	var skills: Dictionary = RuleData.index("skills")
	var s24: Dictionary = skills.get("SKL_024", {})
	var s25: Dictionary = skills.get("SKL_025", {})
	var s26: Dictionary = skills.get("SKL_026", {})
	var s27: Dictionary = skills.get("SKL_027", {})
	var s28: Dictionary = skills.get("SKL_028", {})
	var s29: Dictionary = skills.get("SKL_029", {})
	_check(str(s24.get("name_zh", "")) == "围殴" and str(s25.get("name_zh", "")) == "呼朋引伴"
		and str(s26.get("name_zh", "")) == "仗势" and str(s27.get("name_zh", "")) == "战鼓"
		and str(s28.get("name_zh", "")) == "投掷哥布林" and str(s29.get("name_zh", "")) == "全军冲锋"
		and int(s27.get("max_mana", 0)) == 60 and int(s28.get("max_mana", 0)) == 80
		and int(s29.get("max_mana", 0)) == 120
		and str(s25.get("desc_zh", "")).contains("1 / 2 / 3") and str(s25.get("desc_zh", "")).contains("1 星"),
		"skills SKL_024-029 names/mana 60/80/120; 呼朋引伴 desc 1/2/3 名 1 星")
	var eqs: Dictionary = RuleData.index("equipment")
	var e7: Dictionary = eqs.get("EQP_007", {})
	var e8: Dictionary = eqs.get("EQP_008", {})
	var e9: Dictionary = eqs.get("EQP_009", {})
	var e10: Dictionary = eqs.get("EQP_010", {})
	var e33: Dictionary = eqs.get("EQP_033", {})
	var e34: Dictionary = eqs.get("EQP_034", {})
	var e35: Dictionary = eqs.get("EQP_035", {})
	_check(str(e7.get("name_zh", "")) == "领军旗枪" and str(e7.get("rarity", "")) == "优质"
		and str(e7.get("forge_from", "")) == "EQP_002"
		and str(e8.get("name_zh", "")) == "围猎矛" and str(e8.get("rarity", "")) == "优质"
		and str(e8.get("forge_from", "")) == "EQP_002"
		and str(e8.get("effect_zh", "")).contains("+15%") and str(e8.get("effect_zh", "")).contains("+60%")
		and str(e9.get("name_zh", "")) == "兽骨哨" and str(e9.get("rarity", "")) == "优质"
		and str(e9.get("forge_from", "")) == "EQP_004"
		and str(e9.get("effect_zh", "")).contains("开战时") and str(e9.get("effect_zh", "")).contains("同星级")
		and str(e10.get("name_zh", "")) == "兽皮盾" and str(e10.get("rarity", "")) == "优质"
		and str(e10.get("forge_from", "")) == "EQP_003",
		"EQP_007-010 quality names and forge_from bases")
	_check(str(e33.get("name_zh", "")) == "兽人战旗" and str(e33.get("rarity", "")) == "传说"
		and str(e33.get("forge_from", "")) == "EQP_007|EQP_009"
		and str(e34.get("name_zh", "")) == "兽人转" and str(e34.get("rarity", "")) == "传说"
		and str(e34.get("grant_trait", "")) == "race:兽人"
		and str(e35.get("name_zh", "")) == "万军王冠" and str(e35.get("rarity", "")) == "神话",
		"EQP_033/034/035 legend/mythic, 大旗 forge 007|009, 兽人转 race:兽人")
	var rels: Dictionary = RuleData.index("relics")
	_check(str(rels.get("REL_008", {}).get("name_zh", "")) == "战争图腾"
		and str(rels.get("REL_009", {}).get("name_zh", "")) == "群葬坑",
		"REL_008 战争图腾 / REL_009 群葬坑")
	var evts: Dictionary = RuleData.index("events")
	var ev12: Dictionary = evts.get("EVT_012", {})
	var ev13: Dictionary = evts.get("EVT_013", {})
	var ev14: Dictionary = evts.get("EVT_014", {})
	var ch12: Variant = JSON.parse_string(str(ev12.get("choices", "")))
	var ch13: Variant = JSON.parse_string(str(ev13.get("choices", "")))
	var ch14: Variant = JSON.parse_string(str(ev14.get("choices", "")))
	_check(str(ev12.get("name_zh", "")) == "哥布林营地" and ch12 is Array and (ch12 as Array).size() == 3
		and int((ch12 as Array)[0].get("cost_gold", 0)) == 40
		and str(ev13.get("name_zh", "")) == "兽人角斗场" and ch13 is Array and (ch13 as Array).size() == 3
		and int((ch13 as Array)[1].get("cost_gold", 0)) == 40
		and str(ev14.get("name_zh", "")) == "无名万人坑" and ch14 is Array and (ch14 as Array).size() == 3
		and int((ch14 as Array)[1].get("cost_gold", 0)) == 40,
		"EVT_012/013/014 names and 3 choices with 40/40/40 gold")
	var syns: Dictionary = RuleData.index("synergies")
	var syn: Dictionary = syns.get("SYN_002", {})
	_check(int(syn.get("tier1_count", 0)) == 2 and int(syn.get("tier2_count", 0)) == 4
		and int(syn.get("tier3_count", 0)) == 6
		and str(syn.get("tier1_effect_id", "")) == "EFF_SYN_ORC_2"
		and str(syn.get("tier2_effect_id", "")) == "EFF_SYN_ORC_4"
		and str(syn.get("tier3_effect_id", "")) == "EFF_SYN_ORC_6"
		and str(syn.get("tier2_effect", "")).contains("每 3 秒")
		and str(syn.get("tier3_effect", "")).contains("+35%"),
		"SYN_002 orc 2/4/6 tiers with EFF_SYN_ORC_2/4/6, 3 秒 / +35% text")
	var effs: Dictionary = RuleData.index("effects")
	_check(str(effs.get("EFF_SYN_ORC_2", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_ORC_4", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_ORC_6", {}).get("stat", "x")) == ""
		and str(effs.get("EFF_SYN_ORC_2", {}).get("kind", "")) == "utility",
		"orc synergy effects are rule-handled placeholders (no old def +2/+7)")


func _test_unit_flag() -> void:
	var u := BattleUnit.new("CH_001", 0)
	_check(not u.is_token and not bool(u.to_dict().get("is_token", true)),
		"BattleUnit default is_token=false, to_dict has false")
	u.is_token = true
	var back := BattleUnit.from_dict(u.to_dict())
	_check(back.is_token, "BattleUnit to_dict/from_dict round-trips is_token=true")
	# 史莱姆幼体：summoned=true, is_token=false
	var sim := _full(3)
	var mom := _mk("CH_012", 0, 2, 1)
	sim.add_unit(mom)
	sim.start_battle()
	sim.deal_damage(null, mom, 99999)
	_settle(sim)
	var babies := 0
	var baby_token := false
	for x: BattleUnit in sim.units:
		if x.id == "CH_038" and x.summoned:
			babies += 1
			if x.is_token:
				baby_token = true
	_check(babies == 2 and not baby_token, "slime split babies: summoned=true, is_token=false")
	# 规则召来的杂兵：is_token=true, summoned=true
	var sim2 := _sim(["equip", "orc"], 4)
	sim2.add_unit(_mk("CH_004", 0, 2, 0))
	sim2.add_unit(_mk("CH_018", 0, 2, 1))
	sim2.start_battle()
	_settle(sim2)
	var toks := _tokens(sim2, 0)
	_check(toks.size() == 2 and toks[0].is_token and toks[0].summoned
		and toks[0].id == "TOK_GOBLIN" and toks[0].equips.is_empty(),
		"call_goblin tokens are is_token + summoned, id TOK_GOBLIN, no equips")


func _test_tiers_and_buffs() -> void:
	var s0 := _sim(["equip", "orc"], 1)
	s0.add_unit(_mk("CH_004", 0, 2, 0))
	s0.start_battle()
	_check(_orc(s0).orc_tier(0) == 0, "1 orc: tier 0")
	var s2 := _sim(["equip", "orc"], 2)
	s2.add_unit(_mk("CH_004", 0, 2, 0))
	s2.add_unit(_mk("CH_018", 0, 2, 1))
	s2.start_battle()
	var o2 := _orc(s2)
	_check(o2.orc_tier(0) == 1, "2 distinct orcs: tier 1 (2)")
	# CH_004 90hp/18atk → +25% hp round(22.5)=23 →113；+15% atk round(2.7)=3 →21
	# CH_018 120hp/19atk → 150 / round(2.85)=3 →22
	var c4 := s2.units[0]
	var c18 := s2.units[1]
	_check(c4.max_hp == 113 and c4.hp == 113 and c4.atk == 21
		and c18.max_hp == 150 and c18.atk == 22,
		"2-tier orc buff: CH_004 113hp/21atk, CH_018 150hp/22atk")
	# 同名不重复计数
	var sd := _sim(["equip", "orc"], 3)
	sd.add_unit(_mk("CH_004", 0, 2, 0))
	sd.add_unit(_mk("CH_004", 0, 2, 1))
	sd.add_unit(_mk("CH_018", 0, 2, 2))
	sd.start_battle()
	_check(_orc(sd).orc_tier(0) == 1, "duplicate CH_004 counts once: 2 distinct orcs -> tier1")
	# 4 / 6 档
	var s4 := _sim(["equip", "orc"], 4)
	for i: int in 4:
		s4.add_unit(_mk(["CH_004", "CH_009", "CH_018", "CH_019"][i], 0, 2, i))
	s4.start_battle()
	_check(_orc(s4).orc_tier(0) == 2, "4 distinct orcs: tier 2 (4)")
	var s6 := _sim(["equip", "orc"], 5)
	var orc6 := ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023", "CH_042"]
	for i: int in orc6.size():
		s6.add_unit(_mk(orc6[i], 0, 2, i % 4))
	s6.start_battle()
	_check(_orc(s6).orc_tier(0) == 3, "6 distinct orcs: tier 3 (6)")
	# 强制档位只作用 side 0
	var sf := _sim(["equip", "orc"], 6)
	var orcf := _orc(sf)
	orcf.force_orc_tier = 0
	sf.add_unit(_mk("CH_004", 0, 2, 0))
	sf.add_unit(_mk("CH_018", 0, 2, 1))
	sf.add_unit(_mk("CH_004", 1, 5, 0))
	sf.add_unit(_mk("CH_018", 1, 5, 1))
	sf.start_battle()
	_check(orcf.orc_tier(0) == 0 and orcf.orc_tier(1) == 1
		and sf.units[0].max_hp == 90 and sf.units[2].max_hp == 113,
		"force_orc_tier only side0; side1 natural 2 orcs tier1")
	# enabled 关闭一方
	var se := _sim(["equip", "orc"], 7)
	var orce := _orc(se)
	orce.enabled = [false, true]
	se.add_unit(_mk("CH_004", 0, 2, 0))
	se.add_unit(_mk("CH_018", 0, 2, 1))
	se.add_unit(_mk("CH_004", 1, 5, 0))
	se.add_unit(_mk("CH_018", 1, 5, 1))
	se.start_battle()
	_check(orce.orc_tier(0) == 0 and orce.orc_tier(1) == 1
		and se.units[0].max_hp == 90 and se.units[2].max_hp == 113,
		"enabled[0]=false turns off all side0 战帮 rules; side1 works")
	# 不包含 perm_hp + perm_hp_relic
	var sp := _sim(["equip", "orc"], 8)
	var guard := _mk("CH_019", 0, 2, 0)
	guard.perm_hp = 45
	guard.perm_hp_relic = 10
	guard.atk = 17
	sp.add_unit(guard)
	sp.add_unit(_mk("CH_004", 0, 2, 1))
	sp.start_battle()
	# 开战先 +55 → 190；2 档只按 135×25%=33.75→34 → 224；atk 17×15%=2.55→3 →20
	_check(guard.max_hp == 224 and guard.atk == 20,
		"tier2 hp bonus excludes perm_hp+perm_hp_relic: 135+34+55=224, atk 20")
	# 兽人转计入 6 兽人：5 兽人 + 骑士带 EQP_034 → tier3，且骑士吃到兽人增益
	var st := _sim(["equip", "orc"], 9)
	var five := ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023"]
	for i: int in five.size():
		st.add_unit(_mk(five[i], 0, 2, i % 4))
	var knight := _mk("CH_001", 0, 0, 0, 1, ["EQP_034"])
	st.add_unit(knight)
	st.start_battle()
	# 骑士 120hp/20atk → 2 档 +25%hp=30 / +15%atk=3
	_check(_orc(st).orc_tier(0) == 3 and knight.max_hp == 150 and knight.atk == 23,
		"EQP_034 grants orc count -> 6 orcs tier3; knight gets orc buff 150hp/23atk")
	# 无 reciver 时正常关闭；clear 之后精确还原（在本函数末尾由 dynamic 测试覆盖）

	var back := _sim(["equip", "orc"], 10)
	var c0 := _mk("CH_004", 0, 2, 0)
	c0.perm_hp = 0
	back.add_unit(c0)
	back.add_unit(_mk("CH_018", 0, 2, 1))
	back.start_battle()
	var o := _orc(back)
	o.clear_battle_effects(back)
	_check(c0.max_hp == 90 and c0.atk == 18 and back.units[1].max_hp == 120
		and back.units[1].atk == 19, "clear_battle_effects restores orc synergy hp/atk exactly")


func _test_no_orc_unchanged() -> void:
	var ids_a := ["CH_001", "CH_003", "CH_007"]
	var ids_b := ["CH_016", "CH_041", "CH_011"]
	var res := []
	for with_orc: bool in [false, true]:
		var sim := BattleSim.new(777)
		sim.bounds = Rect2i(0, 0, 8, 4)
		sim.resolver = EffectResolver.new(RuleData.table("effects"))
		sim.rules.append(EquipRules.new())
		if with_orc:
			sim.rules.append(OrcRules.new())
		var positions := [[2, 0], [2, 1], [0, 1], [5, 0], [5, 1], [7, 1]]
		var idx := 0
		for id: String in ids_a:
			sim.add_unit(_mk(id, 0, positions[idx][0], positions[idx][1]))
			idx += 1
		for id: String in ids_b:
			sim.add_unit(_mk(id, 1, positions[idx][0], positions[idx][1]))
			idx += 1
		var w := sim.run()
		var hp: Array = []
		for u: BattleUnit in sim.units:
			hp.append("%d/%d/%d" % [u.hp, u.max_hp, u.x * 10 + u.y])
		res.append({"w": w, "tick": sim.tick, "hp": hp, "rng": str(sim.rng.state)})
	_check(res[0]["w"] == res[1]["w"] and res[0]["tick"] == res[1]["tick"]
		and str(res[0]["hp"]) == str(res[1]["hp"]) and res[0]["rng"] == res[1]["rng"],
		"no orcs/equip/relic: adding OrcRules keeps winner/ticks/states/RNG identical")
	# 关闭全部兽人规则：2 兽人阵容与不加 OrcRules 行为一致
	var results := []
	for with_off: bool in [false, true]:
		var sim2 := BattleSim.new(55)
		sim2.bounds = Rect2i(0, 0, 8, 4)
		sim2.resolver = EffectResolver.new(RuleData.table("effects"))
		sim2.rules.append(EquipRules.new())
		if with_off:
			var o := OrcRules.new()
			o.enabled = [false, false]
			sim2.rules.append(o)
		sim2.add_unit(_mk("CH_004", 0, 3, 0))
		sim2.add_unit(_mk("CH_018", 0, 3, 1))
		sim2.add_unit(_mk("CH_016", 1, 4, 0))
		sim2.add_unit(_mk("CH_011", 1, 4, 1))
		var w2 := sim2.run()
		var hps: Array = []
		for u: BattleUnit in sim2.units:
			hps.append(u.max_hp)
		results.append({"w": w2, "tick": sim2.tick, "hp": hps})
	_check(results[0]["w"] == results[1]["w"] and results[0]["tick"] == results[1]["tick"]
		and str(results[0]["hp"]) == str(results[1]["hp"]),
		"enabled=[false,false]: 2 orcs behave as plain units (no buffs/no tokens)")


func _test_call_goblin_and_cap() -> void:
	var sim := _sim(["equip", "orc"], 11)
	var ids := ["CH_009", "CH_004", "CH_018", "CH_019", "CH_023", "CH_042"]
	for i: int in ids.size():
		sim.add_unit(_mk(ids[i], 0, 2, i % 4))
	# 兽骨哨给萨满 CH_023：开战召 1 名同星级；哥布林 1★ 呼朋引伴 +1；羁绊 2 名 → 共 4
	sim.units[4].equips.append("EQP_009")
	sim.start_battle()
	_settle(sim)
	var o := _orc(sim)
	var toks := _tokens(sim, 0)
	_check(toks.size() == 4 and o.alive_token_count(sim, 0) == 4,
		"opening: 6 orcs tier3 -> synergy 2 + goblin 1 + 兽骨哨 1 = 4 tokens")
	var first := toks[0]
	# 6 档暴徒：1★ hp 60×1.25=75 → ×1.35=round(101.25)=101；atk round(8×1.15)=9 → ×1.35=round(12.15)=12
	_check(first.max_hp == 101 and first.atk == 12 and o.is_brute(first),
		"tier3 brute 1★ token: 101hp / 12atk, is_brute=true")
	_advance(sim, 30)
	_settle(sim)
	_check(_tokens(sim, 0).size() == 5, "4-tier wave at tick 30 (3s) adds 1 token -> 5")
	_advance(sim, 60)
	_settle(sim)
	_check(_tokens(sim, 0).size() == 6, "tick 60 wave adds 1 token -> 6 (cap)")
	var pending_before := sim.pending_spawn_units(0).size()
	_advance(sim, 90)
	_check(sim.pending_spawn_units(0).is_empty() and pending_before == 0
		and _tokens(sim, 0).size() == 6,
		"at cap 6: tick 90 wave does not queue; no retry queue")
	# 兽骨哨与施法无关：满员时施法也不会多召
	var shaman := sim.units[4]
	shaman.mana = shaman.max_mana
	sim._resolve_cast(shaman)
	_check(sim.pending_spawn_units(0).is_empty() and _alive_tokens(sim, 0).size() == 6,
		"whistle is not cast-triggered: shaman cast at cap 6 adds nothing")
	# 投掷手在满员时有杂兵可扔就扔，不会再召；数量不超上限
	var thrower := sim.units[5]
	thrower.mana = thrower.max_mana
	sim._resolve_cast(thrower)
	_check(sim.pending_spawn_units(0).is_empty() and _alive_tokens(sim, 0).size() == 5,
		"thrower at cap 6: throws one token (5 alive), no extra summon")
	# 补回 1 名再测满员
	var near := sim.units[0]
	_check(o.call_goblin(sim, 0, 1, near), "refill after throw")
	_settle(sim)
	_check(_alive_tokens(sim, 0).size() == 6, "back to 6 tokens after throw refill")
	# 倒下一名后能再补 1 个；排队中也占上限
	var victim := _alive_tokens(sim, 0)[0]
	sim.deal_damage(null, victim, 99999)
	_check(not victim.is_alive() and _alive_tokens(sim, 0).size() == 5,
		"token falls (before_death) -> alive tokens 5")
	_check(o.call_goblin(sim, 0, 1, near), "after one falls, call_goblin succeeds (refill)")
	_check(not o.call_goblin(sim, 0, 1, near), "queued token already occupies cap slot: 5 alive + 1 queued = 6")
	_settle(sim)
	_check(_alive_tokens(sim, 0).size() == 6, "refill token settles -> 6 alive")


func _test_call_limits() -> void:
	# 无存活正式角色：不能召
	var s1 := _sim(["equip", "orc"], 21)
	s1.add_unit(_mk("CH_001", 0, 2, 0))
	s1.start_battle()
	var o1 := _orc(s1)
	_check(o1.call_goblin(s1, 0, 1, s1.units[0]), "setup: call_goblin with formal alive succeeds")
	_settle(s1)
	_check(_tokens(s1, 0).size() == 1, "setup: token placed")
	s1.add_unit(_dummy("EN", 1, 7, 3))
	s1.deal_damage(null, s1.units[0], 99999)
	_check(not o1.call_goblin(s1, 0, 1, _tokens(s1, 0)[0]), "no alive formal character: call_goblin false")
	_check(not s1.is_over() and s1.side_alive(0) > 0 and _tokens(s1, 0).size() == 1,
		"only tokens left: side not defeated; no more summons")
	# 棋盘占满：不召、不排队、不影响胜负
	var s2 := _sim(["equip", "orc"], 22)
	for y: int in 4:
		for x: int in 8:
			var side := 0 if (x + y) % 2 == 0 else 1
			var u := _dummy("CELL_%d_%d" % [x, y], side, x, y, 100)
			if x == 0 and y == 0:
				u.id = "CH_001"
				u.skill_id = ""
			s2.add_unit(u)
	# 板上有我方式正式角色 CH_001（未知 id 行空也算非召唤）
	s2.start_battle()
	var o2 := _orc(s2)
	_check(s2.free_cell_slots() == 0, "setup: board 8x4 full")
	_check(not o2.call_goblin(s2, 0, 1, Vector2i(0, 0)) and s2.pending_spawn_units().is_empty()
		and not s2.is_over(), "full board: call_goblin false, nothing queued, battle not over")
	# 只剩 1 个空格：第一个排队后第二个不排
	var s3 := _sim(["equip", "orc"], 23)
	var placed := 0
	for y: int in 4:
		for x: int in 8:
			if x == 7 and y == 3:
				continue
			var u := _dummy("C3_%d_%d" % [x, y], 0 if placed == 0 else 1, x, y, 100)
			if placed == 0:
				u.id = "CH_001"
			s3.add_unit(u)
			placed += 1
	s3.start_battle()
	var o3 := _orc(s3)
	_check(s3.free_cell_slots() == 1, "setup: 1 free cell left")
	_check(o3.call_goblin(s3, 0, 1, Vector2i(0, 0)), "one free cell: first token queues")
	_check(not o3.call_goblin(s3, 0, 1, Vector2i(0, 0)), "pending token reserves the last free cell: second is refused")
	_check(s3.pending_spawn_units().size() == 1, "only 1 token queued (no retry queue)")


func _test_token_death_exclusions() -> void:
	# 无群葬坑：6 亡灵 + 2 兽人；杂兵清零复生；倒下不触发魂火/怨念/4亡灵/收魂镰/亡灵转/提灯
	var sim := _full(31, ["REL_002"])
	var orcs := [_mk("CH_004", 0, 2, 0), _mk("CH_018", 0, 2, 1)]
	var undeads := [
		_mk("CH_010", 0, 0, 0, 1, ["EQP_013", "EQP_042"]),
		_mk("CH_017", 0, 2, 2), _mk("CH_021", 0, 2, 3),
		_mk("CH_028", 0, 1, 0), _mk("CH_027", 0, 0, 2), _mk("CH_036", 0, 0, 3),
	]
	_add(sim, orcs)
	_add(sim, undeads)
	sim.start_battle()
	_settle(sim)
	var toks := _tokens(sim, 0)
	_check(toks.size() == 2, "setup: 2-orc opening tokens")
	_check(toks[0].revives_left == 0 and toks[1].revives_left == 0,
		"6-undead on_spawn gives charges then OrcRules zeroes token revives_left")
	var skel: BattleUnit = undeads[0]
	var grudge: BattleUnit = undeads[3]
	var undead1: BattleUnit = undeads[1]
	# EQP_013 继承铁剑 +5 atk：骷髅兵 15+5=20；EQP_042 无属性
	var before_ashes := int(sim.ashes[0])
	var before_s_ash := grudge.atk
	var before_s_hp := skel.max_hp
	var before_s_atk := skel.atk
	var before_u_atk := undead1.atk
	sim.deal_damage(null, toks[0], 99999)
	_check(not toks[0].is_alive() and not sim.will_return(toks[0])
		and toks[0].revives_left == 0,
		"token falls without revive queue even under 6 undead")
	_check(int(sim.ashes[0]) == before_ashes and grudge.atk == before_s_ash
		and skel.max_hp == before_s_hp and skel.atk == before_s_atk
		and undead1.atk == before_u_atk,
		"no 魂火/怨念/4 亡灵/收魂镰/亡灵转 on token fall (ashes 0, atk 24/20/15, hp 85)")
	# 提灯未被杂兵消耗：随后正式角色倒下仍立即复生
	sim.deal_damage(null, orcs[1], 99999)
	_check(orcs[1].is_alive(), "守墓人提灯 not consumed by token: next formal ally revives immediately")


func _test_grave_pit_and_lantern() -> void:
	for side: int in [0, 1]:
		var sim := _full(32 + side, ["REL_002", "REL_009"])
		if side == 1:
			sim.relics_by_side[1] = ["REL_009"]
		var sx := 2 if side == 0 else 5
		var oa := _mk("CH_004", side, sx, 0)
		var ob := _mk("CH_018", side, sx, 1)
		sim.add_unit(oa)
		sim.add_unit(ob)
		sim.start_battle()
		_settle(sim)
		var o := _orc(sim)
		var pits := 0
		var lantern_ok := true
		for i: int in 7:
			var alive := _alive_tokens(sim, side)
			if alive.is_empty():
				if not o.call_goblin(sim, side, 1, oa):
					lantern_ok = false
					break
				_settle(sim)
				alive = _alive_tokens(sim, side)
			var tok := alive[0]
			sim.deal_damage(null, tok, 99999)
			if tok.is_alive():
				lantern_ok = false
			if int(sim.ashes[side]) > pits:
				pits = int(sim.ashes[side])
			if i < 6:
				if not o.call_goblin(sim, side, 1, oa):
					lantern_ok = false
				else:
					_settle(sim)
		_check(pits == 6 and int(sim.ashes[side]) == 6 and lantern_ok,
			"side%d grave pit: token falls count as death max 6 (ashes 6), lantern never revives tokens" % side)
		# 提灯仍给正式角色（若还有）；先杀 CH_004，CH_018 仍在时不应提前失败
		if not ob.is_alive():
			pass
		if side == 0:
			sim.deal_damage(null, oa, 99999)
			_check(oa.is_alive(), "grave pit: lantern still revives formal ally after 6 token deaths")


func _test_curse_transfer() -> void:
	var sim := _full(41)
	# side1 3 术士（3 档转移一半向上取整）；side0 2 兽人 + 1 个相邻队友
	var w1 := _mk("CH_016", 1, 5, 0)
	var w2 := _mk("CH_008", 1, 5, 1)
	var w3 := _mk("CH_033", 1, 5, 2)
	var o1 := _mk("CH_004", 0, 2, 0)
	var o2 := _mk("CH_018", 0, 2, 1)
	var target := _dummy("CURSE_NEXT", 0, 2, 2, 1000)
	_add(sim, [w1, w2, w3, o1, o2, target])
	sim.start_battle()
	_settle(sim)
	var tok := _alive_tokens(sim, 0)[0]
	var curse_r: CurseRules = null
	for r: BattleRule in sim.rules:
		if r is CurseRules:
			curse_r = r as CurseRules
	var before_ashes := int(sim.ashes[0])
	curse_r._add_curse(sim, tok, 5, w1)
	_check(curse_r.get_curse(tok) == 5, "setup: token has 5 curse")
	sim.deal_damage(null, tok, 99999)
	# 最近同侧队友：token 在 (2,0)? 开战落点靠近最前排；直接找最近存活同侧单位算期望
	var nearest: BattleUnit = null
	var best_d := 1 << 30
	var best_id := ""
	for e: BattleUnit in sim.units:
		if e == null or e == tok or not e.is_alive() or e.side != 0:
			continue
		var d := tok.distance_to(e)
		if nearest == null or d < best_d or (d == best_d and str(e.id) < best_id):
			nearest = e
			best_d = d
			best_id = str(e.id)
	var expected := int(ceil(5 * 0.5))
	_check(not tok.is_alive() and curse_r.get_curse(tok) == 0 and nearest != null
		and curse_r.get_curse(nearest) == expected and int(sim.ashes[0]) == before_ashes,
		"token on_death_pre runs: 5 curse -> ceil(2.5)=3 transferred to nearest ally; still no ashes")


func _test_beast_shield_and_crown() -> void:
	# 兽皮盾：杂兵倒下 +15；史莱姆幼体倒下 +15
	var sim := _sim(["equip", "orc"], 51)
	var c1 := _mk("CH_001", 0, 1, 0, 1, ["EQP_010"])
	var o1 := _mk("CH_004", 0, 2, 0)
	var o2 := _mk("CH_018", 0, 2, 1)
	_add(sim, [c1, o1, o2])
	sim.start_battle()
	_settle(sim)
	var tok := _alive_tokens(sim, 0)[0]
	sim.deal_damage(null, tok, 99999)
	_check(c1.shield == 15, "EQP_010 兽皮盾: token falls -> carrier +15 shield")
	# 同一场再加腐化史莱姆分裂幼体（重生）；另开一场只测幼体
	var sim2 := _sim(["equip", "orc", "undead"], 52)
	var c2 := _mk("CH_001", 0, 1, 0, 1, ["EQP_010"])
	var mom := _mk("CH_012", 0, 2, 1)
	_add(sim2, [c2, mom])
	sim2.start_battle()
	sim2.deal_damage(null, mom, 99999)
	_settle(sim2)
	var babies: Array[BattleUnit] = []
	for u: BattleUnit in sim2.units:
		if u.id == "CH_038" and u.summoned:
			babies.append(u)
	sim2.deal_damage(null, babies[0], 99999)
	_check(babies.size() == 2 and c2.shield == 15,
		"EQP_010: slime baby (is_token=false) death also grants +15 shield")
	# 万军王冠：每名杂兵第一次倒下满血站起；第二次真正倒下；占用上限
	var sim3 := _sim(["equip", "orc"], 53)
	var crown := _mk("CH_001", 0, 1, 0, 1, ["EQP_035", "EQP_010"])
	var a1 := _mk("CH_004", 0, 2, 0)
	var a2 := _mk("CH_018", 0, 2, 1)
	_add(sim3, [crown, a1, a2])
	sim3.start_battle()
	_settle(sim3)
	var o3 := _orc(sim3)
	var front := a1
	while _alive_tokens(sim3, 0).size() < 6:
		if not o3.call_goblin(sim3, 0, 1, front):
			break
		_settle(sim3)
	var ts := _alive_tokens(sim3, 0)
	_check(ts.size() == 6, "crown setup: 6 tokens at cap")
	var tk := ts[0]
	sim3.deal_damage(null, tk, 99999)
	# 2 orc tier1 star1 hp 60*1.25=75
	_check(tk.is_alive() and tk.hp == 75 and tk.max_hp == 75 and crown.shield == 15,
		"EQP_035 crown: first fall -> full hp 75 again (and 兽皮盾 +15); still alive")
	_check(not o3.call_goblin(sim3, 0, 1, front),
		"crown revived token still occupies cap slot -> call_goblin false at 6")
	sim3.deal_damage(null, tk, 99999)
	_check(not tk.is_alive() and crown.shield == 30,
		"crown second fall -> really dies; 兽皮盾 +15 again (30)")
	_check(o3.call_goblin(sim3, 0, 1, front), "after second fall, slot frees -> call_goblin succeeds")
	_settle(sim3)
	# 另一名杂兵也有自己的第一次
	var tk2 := _alive_tokens(sim3, 0)[0]
	sim3.deal_damage(null, tk2, 99999)
	_check(tk2.is_alive() and tk2.hp == tk2.max_hp,
		"EQP_035 crown works once per token (second token also revives once)")


func _test_synergy_banner_and_goblin_skill() -> void:
	# 战帮大旗：2 兽人 tier1，骑士带大旗（基础属性继承长矛 +3 攻/5% 攻速 + 水晶球 +20 法力）
	var sim := _sim(["equip", "orc"], 61)
	var o1 := _mk("CH_004", 0, 2, 0)
	var o2 := _mk("CH_018", 0, 2, 1)
	var knight := _mk("CH_001", 0, 1, 0, 1, ["EQP_033"])
	_add(sim, [o1, o2, knight])
	sim.start_battle()
	_settle(sim)
	var toks := _tokens(sim, 0)
	# 骑士 20+3=23 atk，hp 120；大旗给杂兵 +round(120*0.15)=18 hp、+round(23*0.20)=5 atk
	# 杂兵 tier1 1★：hp75 atk9 → 93 / 14
	_check(toks.size() == 2 and toks[0].max_hp == 93 and toks[0].atk == 14
		and knight.atk == 23 and _near(knight.atk_speed, 8.0 / 1.05),
		"EQP_033 大旗: token 93hp/14atk (tier1 75/9 + banner 18/5); knight equips stats 23atk, 5% speed")
	# 呼朋引伴：1/2/3 星分别带 1/2/3 名固定 1 星杂兵；另有开战 2 兽人档的 2 名平均星级杂兵
	# 1★: 平均 floor(2/2)=1 → 2×1★ + 技能 1×1★ = 3 个 1★
	# 2★: 平均 floor(3/2)=1 → 2×1★ + 技能 2×1★ = 4 个 1★
	# 3★: 平均 floor(4/2)=2 → 2×2★ + 技能 3×1★ = 3 个 1★ + 2 个 2★
	var expectations := [
		[1, 3, {"star1": 3}],
		[2, 4, {"star1": 4}],
		[3, 5, {"star1": 3, "star2": 2}],
	]
	for row: Array in expectations:
		var st := row[0] as int
		var sg := _sim(["equip", "orc"], 62 + st)
		var gob := _mk("CH_009", 0, 2, 0)
		gob.star = st
		var inf := _mk("CH_018", 0, 2, 1)
		sg.add_unit(gob)
		sg.add_unit(inf)
		sg.start_battle()
		_settle(sg)
		var arr := _tokens(sg, 0)
		var counts := {}
		var stats_ok := true
		for t: BattleUnit in arr:
			var key := "star%d" % t.star
			counts[key] = int(counts.get(key, 0)) + 1
			if t.star == 1 and (t.max_hp != 75 or t.atk != 9):
				stats_ok = false
			elif t.star == 2 and (t.max_hp != 135 or t.atk != 16):
				stats_ok = false
			elif t.star == 3:
				stats_ok = false
		var exp_counts: Dictionary = row[2]
		var counts_ok := counts.size() == exp_counts.size()
		for ck: Variant in exp_counts.keys():
			if int(counts.get(ck, -1)) != int(exp_counts[ck]):
				counts_ok = false
		_check(arr.size() == int(row[1]) and counts_ok and stats_ok,
			"呼朋引伴 %d★: total %d tokens stars %s (skill tokens fixed 1★), tier1 1★=75/9, 2★=135/16" % [
				st, int(row[1]), str(row[2])])
	# 3★哥布林 + 3 个 1★队友：开战平均 floor((3+1+1+1)/4)=1 定死；1★队友全倒后，羁绊召来的仍是 1★
	var sf := _sim(["equip", "orc"], 66)
	var g3 := _mk("CH_009", 0, 2, 0)
	g3.star = 3
	var mates: Array = [
		_mk("CH_018", 0, 2, 1), _mk("CH_004", 0, 2, 2), _mk("CH_019", 0, 2, 3),
	]
	sf.add_unit(g3)
	for m: BattleUnit in mates:
		sf.add_unit(m)
	sf.start_battle()
	_settle(sf)
	var all1 := true
	var arr0 := _tokens(sf, 0)
	for t: BattleUnit in arr0:
		if t.star != 1:
			all1 = false
	_check(_orc(sf).orc_tier(0) == 2 and all1 and arr0.size() == 5,
		"freeze setup: 4 orcs tier2, avg 1★ -> opening 2 + 呼朋引伴 3 = 5 tokens all 1★")
	for m2: BattleUnit in mates:
		sf.deal_damage(null, m2, 99999)
	_check(not mates[0].is_alive() and not mates[1].is_alive() and not mates[2].is_alive() and g3.is_alive(),
		"all 1★ orc mates are dead; only 3★ goblin remains")
	_advance(sf, 30)
	var arr1 := _tokens(sf, 0)
	var new_tok: BattleUnit = null
	for t2: BattleUnit in arr1:
		if not arr0.has(t2):
			new_tok = t2
	# 4 兽人档 tier2，杂兵 1★：hp 75 / atk 9（若按存活兽人平均会错成 3★ 210/25）
	_check(arr1.size() == 6 and new_tok != null and new_tok.star == 1
		and new_tok.max_hp == 75 and new_tok.atk == 9,
		"after 1★ mates die, 4-tier wave token remains 1★ (75/9), not 3★")


func _test_dynamic_and_clear() -> void:
	# 1) 旗枪（EQP_007 继承长矛：+3 攻 / 攻速 +5%）按其他存活友军实时算、人数减少回落
	var sim := _sim(["equip", "orc"], 71)
	var carrier := _mk("CH_001", 0, 1, 0, 1, ["EQP_007"])
	var ally1 := _dummy("A1", 0, 1, 1, 50)
	var ally2 := _dummy("A2", 0, 1, 2, 50)
	var ally3 := _dummy("A3", 0, 1, 3, 50)
	_add(sim, [carrier, ally1, ally2, ally3])
	sim.start_battle()
	# Equip 后 atk=23；3 名其他友军：round(23*0.03*3)=round(2.07)=2 → 25
	_check(carrier.atk == 25, "EQP_007 旗枪: 3 other allies -> atk 23+2=25")
	sim.deal_damage(null, ally1, 99999)
	# 2 名：round(23*0.06)=round(1.38)=1 → 24
	_check(carrier.atk == 24, "旗枪 drops with fewer allies: 2 others -> 24")
	sim.deal_damage(null, ally2, 99999)
	sim.deal_damage(null, ally3, 99999)
	_check(carrier.atk == 23, "旗枪 back to base 23 with 0 other allies")
	# 2) 围猎矛：每有 1 名其他友军在目标 1 格内 +15%，最多 +60%（4 名）
	var sh := _sim(["equip", "orc"], 72)
	var orc_r := _orc(sh)
	var rogue := _mk("CH_042", 0, 2, 1, 1, ["EQP_008"])
	var target := _dummy("T", 1, 4, 1, 500)
	var n1 := _dummy("N1", 0, 3, 0, 50)
	var n2 := _dummy("N2", 0, 3, 1, 50)
	var n3 := _dummy("N3", 0, 3, 2, 50)
	var n4 := _dummy("N4", 0, 4, 0, 50)
	var n5 := _dummy("N5", 0, 4, 2, 50)
	_add(sh, [rogue, target, n1, n2, n3, n4, n5])
	_add(sh, [])
	rogue.x = 2
	rogue.y = 1
	# 先只放 2 名相邻友军在 target(4,1) 周围：n1(3,0)? distance to T: dx1,dy? (3,0) to (4,1) dist2 不邻
	# 重新布置：让 n1=(3,1) n2=(3,2) n3=(4,0) n4=(4,2) n5=(5,0)
	n1.x = 3; n1.y = 1
	n2.x = 3; n2.y = 2
	n3.x = 4; n3.y = 0
	n4.x = 4; n4.y = 2
	n5.x = 5; n5.y = 0
	# 先移除 n3..n5，只留 n1,n2
	sh.units.erase(n3); sh.units.erase(n4); sh.units.erase(n5)
	var dmg0 := orc_r.modify_basic_damage(sh, rogue, target, 100)
	_check(dmg0 == 130, "EQP_008 围猎矛: 2 other allies near target -> 100→130 (+30%)")
	# 加 n3,n4（共 4）→ 160；加 n5（共5）仍 160；杀 n5 不影响
	sh.add_unit(n3); sh.add_unit(n4)
	var dmg4 := orc_r.modify_basic_damage(sh, rogue, target, 100)
	sh.add_unit(n5)
	var dmg5 := orc_r.modify_basic_damage(sh, rogue, target, 100)
	n5.hp = 0
	var dmg_dead := orc_r.modify_basic_damage(sh, rogue, target, 100)
	_check(dmg4 == 160 and dmg5 == 160 and dmg_dead == 160,
		"围猎矛 caps at +60% (4 allies), extra/dead ally doesn't count")
	# 3) 围殴：目标 1 格每有 1 名其他友军 +10%，最多 +40%
	var sb := _sim(["equip", "orc"], 73)
	var brawler := _mk("CH_004", 0, 2, 1)
	var bt := _dummy("BT", 1, 4, 1, 500)
	sb.add_unit(brawler)
	sb.add_unit(bt)
	var helper := _dummy("H1", 0, 3, 1, 50)
	sb.add_unit(helper)
	_check(_orc(sb).modify_basic_damage(sb, brawler, bt, 100) == 110, "围殴: 1 other ally near target -> 110")
	for i: int in 4:
		sb.add_unit(_dummy("H%d" % (i + 2), 0, 4, 0 if i < 2 else 2, 50))
	# 现在 5 名其他友军（helper + 4），最多按 4 → 140
	var dmax := _orc(sb).modify_basic_damage(sb, brawler, bt, 100)
	helper.hp = 0
	# 实际邻近的另 4 名仍满 → 仍 140；再杀 1 名 → 130
	var extra := sb.units[3]
	extra.hp = 0
	var d3 := _orc(sb).modify_basic_damage(sb, brawler, bt, 100)
	_check(dmax == 140 and d3 == 130, "围殴 caps +40%; dead helper drops 140→130 (real-time)")
	# 4) 仗势：每有 1 名存活杂兵 +5%，最多 +30%
	var sm2 := _sim(["equip", "orc"], 74)
	var inf := _mk("CH_018", 0, 2, 0)
	var mt := _dummy("MT", 1, 4, 0, 500)
	sm2.add_unit(inf)
	sm2.add_unit(mt)
	for i: int in 2:
		sm2.add_unit(_token("TK%d" % i, 0, 1, i))
	_check(_orc(sm2).modify_basic_damage(sm2, inf, mt, 100) == 110, "仗势: 2 alive tokens -> 110")
	for i: int in 4:
		sm2.add_unit(_token("TK%d" % (i + 2), 0, 0, i))
	var all6 := _orc(sm2).modify_basic_damage(sm2, inf, mt, 100)
	sm2.units[sm2.units.size() - 1].hp = 0
	var five := _orc(sm2).modify_basic_damage(sm2, inf, mt, 100)
	_check(all6 == 130 and five == 125, "仗势 caps +30% at 6 tokens; 5 alive -> 125")
	# 5) 兽人转：每有 1 名其他存活友军攻速 +3%，最多 +30%；实时回落
	var st2 := _sim(["equip", "orc"], 75)
	var kt := _mk("CH_001", 0, 1, 0, 1, ["EQP_034"])
	var d1 := _dummy("D1", 0, 1, 1, 50)
	var d2 := _dummy("D2", 0, 1, 2, 50)
	_add(st2, [kt, d1, d2])
	st2.start_battle()
	_check(_near(kt.atk_speed, 8.0 / 1.06), "EQP_034 兽人转: 2 other allies -> speed 8/1.06")
	st2.deal_damage(null, d1, 99999)
	_check(_near(kt.atk_speed, 8.0 / 1.03), "兽人转 drops with 1 other ally -> 8/1.03")
	st2.deal_damage(null, d2, 99999)
	_check(_near(kt.atk_speed, 8.0, 0.00001), "兽人转 back to base 8.0 with 0 others")
	# 6) 团体险（默认关）：每有 1 名存活友军全队受伤 -2%，最多 -24%
	var gi := _sim(["equip", "orc"], 76)
	var og := _orc(gi)
	var tgt := _mk("CH_001", 0, 2, 0)
	var g1 := _dummy("G1", 0, 2, 1, 50)
	var g2 := _dummy("G2", 0, 2, 2, 50)
	var src := _dummy("SRC", 1, 5, 0)
	_add(gi, [tgt, g1, g2, src])
	_check(og.modify_damage(gi, src, tgt, 100) == 100, "团体险 default disabled: 100 remains")
	og.group_insurance_enabled = true
	_check(og.modify_damage(gi, src, tgt, 100) == 94, "团体险 3 alive allies -> -6% -> 94")
	g1.hp = 0
	_check(og.modify_damage(gi, src, tgt, 100) == 96, "团体险 2 alive -> 96")
	for i: int in 12:
		gi.add_unit(_dummy("GX%d" % i, 0, i % 8, 3, 50))
	# 2+12=14 alive -> capped 24% -> 76
	_check(og.modify_damage(gi, src, tgt, 100) == 76, "团体险 capped at -24% -> 76")
	og.group_insurance_enabled = false
	# 7) 综合战斗结束精确还原
	var sc := _sim(["equip", "orc"], 77)
	var five_ids := ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023"]
	for i: int in five_ids.size():
		sc.add_unit(_mk(five_ids[i], 0, 2, i % 4))
	var hero := _mk("CH_001", 0, 0, 0, 1, ["EQP_034", "EQP_007"])
	sc.add_unit(hero)
	for u: BattleUnit in sc.units:
		u.crit_chance = 0.0
	sc.start_battle()
	# 6 兽人 tier3：骑士变兽人吃 +25%hp(30)/+15%atk：20+3=23 → +3=26；大旗附加轮：start_atk=26
	# 其他存活 5 → round(26*0.03*5)=round(3.9)=4 → 30；兽人转 5 人 → 1/1.15 攻速；
	# 装备长矛先给 8/1.05；战鼓（萨满施法）：全部存活 +1/1.25 攻速
	var sh2 := sc.units[4]
	sc._resolve_cast(sh2)
	_check(hero.max_hp == 150 and hero.atk == 30 and _near(hero.atk_speed, 8.0 / 1.05 / 1.15 * 0.8),
		"combined buffs: hero 150hp / atk 30 / atk_speed 8/1.05/1.15*0.8")
	_check(_near(sh2.atk_speed, 10.0 * 0.8), "war drum on shaman: 10→8")
	var o_c := _orc(sc)
	o_c.clear_battle_effects(sc)
	_check(hero.max_hp == 120 and hero.atk == 23 and _near(hero.atk_speed, 8.0 / 1.05)
		and _near(sh2.atk_speed, 10.0) and sc.units[0].max_hp == 90 and sc.units[0].atk == 18
		and _near(sc.units[0].atk_speed, 8.0),
		"clear_battle_effects restores hero 120hp/23atk, speeds, and orc buffs exactly")


func _test_war_drum_and_whistle() -> void:
	# 战鼓：+25% 攻速 5 秒；重复只刷新不叠加；期间新杂兵不补；到期还原
	var sim := _sim(["equip", "orc"], 81)
	var shaman := _mk("CH_023", 0, 1, 0)
	var inf := _mk("CH_018", 0, 2, 0)
	var knight := _mk("CH_001", 0, 1, 1)
	_add(sim, [shaman, inf, knight])
	sim.start_battle()
	_advance(sim, 1)
	_settle(sim)
	var toks := _tokens(sim, 0)
	_check(toks.size() == 2, "war drum setup: 2 orcs tier1 spawns 2 tokens")
	sim._resolve_cast(shaman)
	_check(shaman.mana == 0 and _near(shaman.atk_speed, 8.0) and _near(inf.atk_speed, 8.0)
		and _near(knight.atk_speed, 6.4) and _near(toks[0].atk_speed, 8.0),
		"战鼓 cast: shaman/inf 10→8, knight 8→6.4, token 10→8 (+25%)")
	# 重复施放只刷新时间
	sim.tick = 20
	sim._resolve_cast(shaman)
	_check(_near(shaman.atk_speed, 8.0) and _near(knight.atk_speed, 6.4),
		"战鼓 repeat cast refreshes only (no stacking: still 8.0/6.4)")
	# 持续期间新杂兵不补
	var o := _orc(sim)
	_check(o.call_goblin(sim, 0, 1, shaman), "new token queued during war drum")
	_settle(sim)
	var new_tok: BattleUnit = null
	for t: BattleUnit in _alive_tokens(sim, 0):
		if t != toks[0] and t != toks[1]:
			new_tok = t
	_check(new_tok != null and _near(new_tok.atk_speed, 10.0),
		"token joining during war drum gets no retroactive buff (speed 10)")
	# 再次重复也不给新杂兵补
	sim.tick = 30
	sim._resolve_cast(shaman)
	_check(_near(new_tok.atk_speed, 10.0) and _near(shaman.atk_speed, 8.0),
		"repeat cast still doesn't buff new token")
	# 到期（30+50=80）还原
	sim.tick = 79
	o.on_tick(sim)
	_check(_near(shaman.atk_speed, 8.0), "war drum active at tick 79")
	sim.tick = 80
	o.on_tick(sim)
	_check(_near(shaman.atk_speed, 10.0) and _near(inf.atk_speed, 10.0)
		and _near(knight.atk_speed, 8.0) and _near(toks[0].atk_speed, 10.0)
		and _near(new_tok.atk_speed, 10.0),
		"war drum expires at tick 80: all members restored (10/10/8/10)")
	# 兽骨哨：开战召 1 名与携带者同星级的杂兵；与施法无关
	var sw := _sim(["equip", "orc"], 82)
	var sh2 := _mk("CH_023", 0, 1, 0, 2, ["EQP_009"])
	sw.add_unit(sh2)
	sw.start_battle()
	_settle(sw)
	var wt := _tokens(sw, 0)
	# 1 兽人 tier0；2★ 杂兵 hp 60*1.8=108 / atk round(8*1.8)=round(14.4)=14
	_check(wt.size() == 1 and wt[0].star == 2 and wt[0].max_hp == 108 and wt[0].atk == 14,
		"EQP_009 兽骨哨 opening: 1 token same star (2★: 108hp/14atk, tier0)")
	sw.tick = 0
	sw._resolve_cast(sh2)
	_settle(sw)
	_check(sw.pending_spawn_units(0).is_empty() and _tokens(sw, 0).size() == 1,
		"EQP_009: carrier cast does not summon (unrelated to casting)")
	# 任何角色都能用：非兽人骑士（0 兽人）带兽骨哨，开战召 1 名 1★ 60/8
	var sk := _sim(["equip", "orc"], 83)
	var non_orc_knight := _mk("CH_001", 0, 1, 0, 1, ["EQP_009"])
	sk.add_unit(non_orc_knight)
	sk.start_battle()
	_settle(sk)
	var kt := _tokens(sk, 0)
	_check(kt.size() == 1 and kt[0].star == 1 and kt[0].max_hp == 60 and kt[0].atk == 8,
		"EQP_009 on non-orc knight (0 orcs): opening 1 token 1★ 60hp/8atk")


func _test_throw() -> void:
	# 投掷：血量最低（平局入场早）；目标点 1 格内敌人最多（平局 id 靠前）；1.5 倍伤害；1 格内；兽皮盾
	var sim := _sim(["equip", "orc"], 91)
	var thrower := _mk("CH_042", 0, 2, 1)
	var carrier := _mk("CH_001", 0, 1, 1, 1, ["EQP_010"])
	_add(sim, [thrower, carrier])
	sim.start_battle()
	var o := _orc(sim)
	for i: int in 3:
		_check(o.call_goblin(sim, 0, 1, thrower), "queue token %d" % i)
	_settle(sim)
	var ts := _tokens(sim, 0)
	_check(ts.size() == 3, "throw setup: 3 tokens")
	var ta := ts[0]
	var tb := ts[1]
	var tc := ts[2]
	ta.hp = 20
	tb.hp = 20
	tc.hp = 30
	# 颠倒 sim.units 中 ta/tb 顺序：仍应按入场早（serial）选 ta
	var ia := sim.units.find(ta)
	var ib := sim.units.find(tb)
	sim.units[ia] = tb
	sim.units[ib] = ta
	var e3 := _dummy("MON_005", 1, 6, 2, 100)
	var e4 := _dummy("MON_004", 1, 6, 3, 100)
	var e1 := _dummy("MON_003", 1, 4, 0, 100)
	var e2 := _dummy("MON_002", 1, 4, 1, 100)
	# 按 e3, e4, e1, e2 顺序加入，若按遍历顺序会选 MON_005，按编号应选 MON_002
	_add(sim, [e3, e4, e1, e2])
	sim._resolve_cast(thrower)
	# 1.5×22=33；目标点 MON_002(4,1) 1 格内 MON_003/MON_002 受伤；MON_004/005 不受伤
	_check(not ta.is_alive() and tb.is_alive() and tb.hp == 20 and tc.is_alive() and tc.hp == 30,
		"throw: lowest hp token tie -> earliest entered (ta) falls, tb stays 20hp")
	_check(e1.hp == 67 and e2.hp == 67 and e3.hp == 100 and e4.hp == 100,
		"throw: target densest tie -> smallest id MON_002; 33 dmg to MON_002/MON_003 only")
	_check(carrier.shield == 15, "throw: fallen token triggers 兽皮盾 +15 shield")
	# 无杂兵时改为召来 1 名（同召唤者星级），技能召来的也吃羁绊加成
	var sn := _sim(["equip", "orc"], 92)
	var th2 := _mk("CH_042", 0, 2, 1)
	th2.star = 2
	var inf := _mk("CH_018", 0, 2, 0)
	_add(sn, [th2, inf])
	sn.start_battle()
	_settle(sn)
	var ot := _orc(sn)
	for t: BattleUnit in _alive_tokens(sn, 0):
		sn.deal_damage(null, t, 99999)
	_check(_alive_tokens(sn, 0).is_empty() and _tokens(sn, 0).size() == 2, "setup: opening tokens cleared")
	sn._resolve_cast(th2)
	_check(sn.pending_spawn_units(0).size() == 1, "throw with no tokens: summons 1 token instead")
	_settle(sn)
	var newt := _alive_tokens(sn, 0)[0]
	# 2 兽人 tier1；召唤者 2★：hp round(60*1.8)=108 *1.25=135；atk round(8*1.8)=14 *1.15=round16.1=16
	_check(newt.star == 2 and newt.max_hp == 135 and newt.atk == 16,
		"skill-summoned token uses caster star and tier1 bonus: 2★ 135hp/16atk")
	# 万军王冠：被扔的杂兵第一次倒下满血站起（兽皮盾仍有效），第二次才倒下
	var sc := _sim(["equip", "orc"], 93)
	var th3 := _mk("CH_042", 0, 2, 1)
	var cr := _mk("CH_001", 0, 1, 1, 1, ["EQP_035", "EQP_010"])
	_add(sc, [th3, cr])
	sc.start_battle()
	_check(_orc(sc).call_goblin(sc, 0, 1, th3), "crown throw setup: summon 1 token")
	_settle(sc)
	var ct := _alive_tokens(sc, 0)[0]
	ct.hp = 10
	var en := _dummy("TGT", 1, 4, 1, 500)
	sc.add_unit(en)
	sc._resolve_cast(th3)
	_check(ct.is_alive() and ct.hp == ct.max_hp and cr.shield == 15 and en.hp == 467,
		"thrown token with crown stands up full hp, 兽皮盾 +15, enemy still takes 33")
	sc._resolve_cast(th3)
	_check(not ct.is_alive() and cr.shield == 30 and en.hp == 434,
		"thrown token second time: crown used up -> falls, 兽皮盾 +15 again (30)")


func _test_charge() -> void:
	# 全军冲锋：射程内友军各 1 下，普攻公式含暴击，直接 deal_damage；不回法力/不触发 on_attack/after_attack；
	# 围殴/仗势不算；酋长自己打；射程外不打
	var sim := _sim(["equip", "vitality", "orc"], 101)
	var o := _orc(sim)
	o.force_orc_tier = 0
	var chief := _mk("CH_043", 0, 3, 1)
	var rogue := _mk("CH_004", 0, 3, 2)
	var inf := _mk("CH_018", 0, 3, 0, 1, ["EQP_040"])
	var thrower := _mk("CH_042", 0, 1, 1, 1, ["EQP_024"])
	var shaman := _mk("CH_023", 0, 0, 0)
	_add(sim, [chief, rogue, inf, thrower, shaman])
	for u: BattleUnit in sim.units:
		u.crit_chance = 0.0
	sim.start_battle()
	# 两只杂兵：放在 (2,2)/(2,3)，射程 2 可打到目标 (4,1)
	_check(o.call_goblin(sim, 0, 1, chief), "charge setup: token 1 queued")
	_check(o.call_goblin(sim, 0, 1, chief), "charge setup: token 2 queued")
	_settle(sim)
	var toks := _alive_tokens(sim, 0)
	toks[0].x = 2; toks[0].y = 2
	toks[1].x = 2; toks[1].y = 3
	for t: BattleUnit in toks:
		t.crit_chance = 0.0
	var target := _dummy("T5000", 1, 4, 1, 5000)
	target.defense = 5
	sim.add_unit(target)
	chief.mana = chief.max_mana
	for u: BattleUnit in [rogue, inf, thrower, shaman]:
		u.mana = 30
	target.mana = 0
	sim._resolve_cast(chief)
	# 伤害：酋长21*2/3=14；盗贼18*2/3=12；步兵19*2/3=12.67→13；投掷手22*2/3=14.67→15；
	# 两杂兵 atk8*2/3=5.33→5 each → 合计 64；若围殴(+20%→14)/仗势(+10%→14)/步兵守卫转 after_attack(+2)
	# 或祈愿圣杯 on_attack(+10 法力) 任一触发都会超过
	_check(target.hp == 4936, "charge: 14+12+13+15+5+5=64 total (target 4936), brawl/momentum not applied")
	_check(chief.damage_dealt == 14 and chief.mana == 0, "chief attacks too (14 dmg) and pays cast mana (0)")
	_check(thrower.damage_dealt == 15 and thrower.mana == 30,
		"thrower hits 15; EQP_024 cup on_attack not triggered (mana stays 30, not 40)")
	_check(inf.damage_dealt == 13 and rogue.damage_dealt == 12 and shaman.mana == 30,
		"infantry/rogue hit; out-of-range shaman does not attack (mana 30)")
	_check(chief.attack_seq == 0 and rogue.attack_seq == 0 and inf.attack_seq == 0
		and thrower.attack_seq == 0 and toks[0].attack_seq == 0 and toks[1].attack_seq == 0
		and target.damage_taken == 64,
		"charge uses direct deal_damage: no attack_seq / no after_attack extra (total 64)")
	# 暴击测试：酋长 atk16，目标 def0，暴击 ×1.5
	var sc := _sim(["equip", "orc"], 102)
	var och := _orc(sc)
	och.force_orc_tier = 0
	var ch2 := _mk("CH_043", 0, 3, 1)
	sc.add_unit(ch2)
	sc.start_battle()
	var t2 := _dummy("T2", 1, 4, 1, 1000)
	sc.add_unit(t2)
	ch2.crit_chance = 1.0
	ch2.mana = ch2.max_mana
	sc._resolve_cast(ch2)
	_check(t2.hp == 968, "charge crit=1.0: round(21*1.5)=32 dmg -> 968")
	ch2.crit_chance = 0.0
	ch2.mana = ch2.max_mana
	sc._resolve_cast(ch2)
	_check(t2.hp == 947, "charge crit=0.0: 21 dmg -> 947")


func _test_totem_and_equip_rules() -> void:
	# 战争图腾：兽人倒下原地召 1 名同星级杂兵；最后一名正式角色倒下不召
	var sim := _full(111, ["REL_008"])
	var o1 := _mk("CH_004", 0, 2, 0)
	o1.star = 2
	var o2 := _mk("CH_018", 0, 2, 1)
	_add(sim, [o1, o2])
	sim.start_battle()
	_settle(sim)
	# 平均星级 floor((2+1)/2)=1 → 开场 2 个 1★杂兵
	_check(_tokens(sim, 0).size() == 2 and _tokens(sim, 0)[0].star == 1,
		"totem setup: opening tokens use average star floor(1.5)=1")
	sim.deal_damage(null, o1, 99999)
	_check(sim.pending_spawn_units(0).size() == 1, "战争图腾: orc CH_004(2★) dies -> queues 1 token at its cell")
	_settle(sim)
	var star2 := 0
	for t: BattleUnit in _alive_tokens(sim, 0):
		if t.star == 2:
			star2 += 1
	_check(_alive_tokens(sim, 0).size() == 3 and star2 == 1,
		"totem token is same star as fallen orc (2★); 3 tokens total")
	var t2: BattleUnit = null
	for t: BattleUnit in _alive_tokens(sim, 0):
		if t.star == 2:
			t2 = t
	# 2 orc tier1 still (o2 alive) → 2★ token tier1 hp135/16
	_check(t2 != null and t2.max_hp == 135 and t2.atk == 16,
		"totem 2★ token gets tier1 bonus: 135hp/16atk")
	# 最后一名正式角色倒下：不召（只剩杂兵）
	var s2 := _sim(["equip", "orc"], 112, ["REL_008"])
	var only := _mk("CH_004", 0, 2, 0)
	s2.add_unit(only)
	s2.start_battle()
	var oo := _orc(s2)
	_check(oo.call_goblin(s2, 0, 1, only), "setup: manually summon 1 token before last orc dies")
	_settle(s2)
	var before_t := _tokens(s2, 0).size()
	s2.deal_damage(null, only, 99999)
	_check(s2.pending_spawn_units(0).is_empty() and _tokens(s2, 0).size() == before_t,
		"战争图腾: last formal orc dies -> no token summoned (only tokens remain, no queue)")
	# 兽人转装备规则：兽人不能装，非兽人可装，同名转职每角色一件；大旗可与转职并存？
	var st := RunState.new()
	st.inventory.clear()
	st.inventory.append("EQP_034")
	st.inventory.append("EQP_034")
	var orc_u := _mk("CH_004", 0)
	var knight := _mk("CH_001", 0)
	var knight2 := _mk("CH_018", 0) # 兽人
	_check(st.can_equip(orc_u, "EQP_034", []) != "" and st.can_equip(knight, "EQP_034", []) == ""
		and st.can_equip(knight2, "EQP_034", []) != "",
		"EQP_034 兽人转: orcs cannot equip; non-orc knight can")
	_check(st.equip(knight, "EQP_034", [knight]) and knight.equips.has("EQP_034"),
		"EQP_034 can be equipped by non-orc")
	_check(st.can_equip(knight, "EQP_034", [knight]) != "", "EQP_034 duplicate on same unit rejected")
	# EQP_035 我方每队最多 1 件神话
	var sm := RunState.new()
	sm.inventory.clear()
	sm.inventory.append("EQP_035")
	sm.inventory.append("EQP_035")
	var k1 := _mk("CH_001", 0)
	var k2 := _mk("CH_007", 0)
	_check(sm.equip(k1, "EQP_035", [k1, k2]) and sm.can_equip(k2, "EQP_035", [k1, k2]) != "",
		"EQP_035 万军王冠: team max 1 mythic")
	# 装备面板/锻造：领军旗枪/围猎矛为长矛优质，战帮大旗 = 领军旗枪+兽骨哨
	var st2 := RunState.new()
	st2.inventory.clear()
	st2.gold = 500
	st2.inventory.append("EQP_007")
	st2.inventory.append("EQP_009")
	var opts2 := st2.pair_options("EQP_007", "EQP_009")
	_check(opts2.has("EQP_033") and st2.forge_pair("EQP_007", "EQP_009", "EQP_033") == ""
		and st2.inventory.has("EQP_033") and st2.gold == 420,
		"pair_options/forge_pair EQP_007+EQP_009 -> EQP_033 兽人战旗 (-80 gold)")
	var st3 := RunState.new()
	st3.inventory.clear()
	st3.gold = 500
	st3.abyss_cores = 1
	st3.inventory.append("EQP_033")
	_check(st3.forge_crown("EQP_033", "EQP_035") == "" and st3.inventory == ["EQP_035"]
		and st3.abyss_cores == 0 and st3.gold == 380,
		"forge_crown EQP_033+深渊核心 -> EQP_035 万军王冠 (-120 gold)")


func _test_protection_and_team_buffs() -> void:
	# 4 守卫不替杂兵承担伤害
	var sc := _sim(["equip", "oath", "orc"], 201)
	var guards := [
		_mk("CH_001", 0, 2, 0), _mk("CH_006", 0, 2, 1),
		_mk("CH_019", 0, 2, 2), _mk("CH_017", 0, 2, 3),
	]
	var tok := _token("TOK_GOBLIN", 0, 3, 1, 150)
	var enemy := _dummy("ESRC", 1, 7, 3, 1000)
	for g: BattleUnit in guards:
		sc.add_unit(g)
	sc.add_unit(tok)
	sc.add_unit(enemy)
	sc.start_battle()
	_check(_orc(sc).orc_tier(0) == 0, "protection setup: only 1 orc -> no orc tier")
	var oath_r: OathRules = null
	for r: BattleRule in sc.rules:
		if r is OathRules:
			oath_r = r as OathRules
	_check(oath_r.guard_tier(0) == 2, "protection setup: 4 guards oath tier2 active")
	var g_hp_before: Array = []
	for g: BattleUnit in guards:
		g_hp_before.append(g.hp)
	sc.deal_damage(enemy, tok, 100)
	var guards_untouched := true
	for i: int in guards.size():
		if (guards[i] as BattleUnit).hp != int(g_hp_before[i]):
			guards_untouched = false
	_check(tok.hp == 50 and guards_untouched,
		"4 guards do not cover tokens: token takes full 100 (150→50), guards hp unchanged")
	# 骑士援护不对杂兵触发
	var sh := _sim(["equip", "human", "orc"], 202)
	var knight := _mk("CH_001", 0, 2, 1)
	var ally := _dummy("ALLY", 0, 2, 2, 100)
	ally.hp = 40
	var tk := _token("TOK_GOBLIN", 0, 3, 1, 75)
	tk.hp = 30
	sh.add_unit(knight)
	sh.add_unit(ally)
	sh.add_unit(tk)
	sh.start_battle()
	var human_r: HumanRules = null
	for r2: BattleRule in sh.rules:
		if r2 is HumanRules:
			human_r = r2 as HumanRules
	human_r.on_tick(sh)
	_check(ally.shield == 40 and tk.shield == 0,
		"knight aid triggers on formal ally below 50% (+40 shield), not on token")
	# 传令号角（人族全队增益）：持续期间新加入的杂兵也享受
	var sb := _sim(["equip", "human", "orc"], 203)
	var priest := _mk("CH_007", 0, 1, 1, 1, ["EQP_023"])
	sb.add_unit(priest)
	sb.start_battle()
	sb._resolve_cast(priest)
	_check(_near(priest.atk_speed, 12.0 / 1.10), "horn cast: priest speed 12→12/1.1")
	var ob := _orc(sb)
	_check(ob.call_goblin(sb, 0, 1, priest), "call token while horn active")
	_settle(sb)
	var nt := _alive_tokens(sb, 0)[0]
	_check(_near(nt.atk_speed, 10.0 / 1.10),
		"token joining during horn also gets +10% speed (10/1.1)")


func _mirror_units() -> Array:
	var ids := ["CH_009", "CH_004", "CH_018", "CH_019", "CH_023", "CH_042", "CH_043", "CH_042", "CH_043"]
	var out: Array = []
	for side: int in [0, 1]:
		var m := 0
		var g := 0
		for cid: String in ids:
			var row: Dictionary = RuleData.index("characters").get(cid, {})
			var x := 0
			var y := 0
			if int(row.get("range", 1)) <= 1:
				x = 3 - int(m / 4)
				y = m % 4
				m += 1
			else:
				x = int(g / 4)
				y = g % 4
				g += 1
			if side == 1:
				x = 7 - x
			var u := BattleUnit.from_row(row, side, x, y)
			u.id = cid
			out.append(u)
	return out


func _run_mirror(seed: int) -> Array:
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.rules.append(EquipRules.new())
	sim.rules.append(HumanRules.new())
	sim.rules.append(OathRules.new())
	sim.rules.append(VitalityRules.new())
	sim.rules.append(CurseRules.new())
	sim.rules.append(BloodRules.new())
	sim.rules.append(UndeadRules.new())
	sim.rules.append(RelicRules.new(sim.relics_by_side))
	sim.rules.append(OrcRules.new())
	for u: BattleUnit in _mirror_units():
		sim.add_unit(u)
	var w := sim.run()
	return [w, sim.tick, sim.side_alive(0), sim.side_alive(1)]


func _test_mirror_matches() -> void:
	var all_end := true
	var deterministic := true
	var bad_seed := -1
	var bad_det := -1
	for seed: int in 50:
		var r1 := _run_mirror(seed)
		var r2 := _run_mirror(seed)
		if int(r1[0]) == -1 or int(r1[1]) >= BattleSim.MAX_TICKS:
			all_end = false
			if bad_seed < 0:
				bad_seed = seed
		if r1 != r2:
			deterministic = false
			if bad_det < 0:
				bad_det = seed
	if not all_end:
		print("mirror bad seed=", bad_seed, " r=", _run_mirror(bad_seed))
	_check(all_end, "mirror 9-pop orcs x2: 50 seeds all end with a winner (first bad=%d)" % bad_seed)
	_check(deterministic, "mirror 9-pop orcs x2: same seed same winner/tick/alive (first bad=%d)" % bad_det)
