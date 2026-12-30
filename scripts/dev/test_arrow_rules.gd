# -*- coding: utf-8 -*-
## 箭雨（精灵 + 游侠）规则单测：数据 / 羁绊档位 / 攒箭与齐射 / 箭矢 / 闪避 / 多打 1 下 /
## 6 个技能 / 8 件装备 / 遗物 / 速胜奖 / 镜像战。
## 所有预期值均为手算（注释给出算式）。
## godot --headless --path . -s res://scripts/dev/test_arrow_rules.gd
extends SceneTree

class EventRec:
	extends RefCounted
	var events: Array = []

	func on_event(event: String, payload: Dictionary) -> void:
		events.append({"event": event, "payload": payload})


class AlwaysExtraRule:
	extends BattleRule
	var calls := 0

	func on_attack(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
		calls += 1
		sim.request_extra_attack(attacker)


class ForceCritRule:
	extends BattleRule
	var force := 1

	func override_crit(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> int:
		return force


class ProbeRule:
	extends BattleRule
	var dodged_calls := 0
	var dodge_targets: Array = []

	func after_attack_dodged(_sim: BattleSim, _attacker: BattleUnit, target: BattleUnit) -> void:
		dodged_calls += 1
		dodge_targets.append(target)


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


func _dummy(id: String, side: int, x: int, y: int, hp: int = 100, atk: int = 10,
		defense: int = 0) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.id = id
	u.side = side
	u.x = x
	u.y = y
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	u.atk_speed = 1000.0
	u.attack_range = 1
	u.move_ticks = 999
	u.move_cd = 999999
	u.max_mana = 0
	u.mana = 0
	u.footprint = 1
	u.equips.clear()
	u.crit_chance = 0.0
	u.skill_id = ""
	u.star = 1
	return u


func _char(id: String, side: int, x: int, y: int, skill: String = "", star: int = 1,
		equips: Array = [], mana: int = 0) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var u := BattleUnit.from_row(row, side, x, y)
	u.id = id
	if skill != "":
		u.skill_id = skill
	u.star = star
	u.equips.clear()
	for e: Variant in equips:
		u.equips.append(str(e))
	u.crit_chance = 0.0
	u.attack_range = int(row.get("range", 1))
	u.max_mana = int(row.get("mana", 0))
	if mana > 0:
		u.max_mana = mana
	u.mana = 0
	return u


func _sim(seed: int = 1, names: Array = ["arrow"], relics: Array = []) -> BattleSim:
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.relics_by_side[0] = relics.duplicate()
	sim.relics_by_side[1] = []
	var want := {}
	for nm: Variant in names:
		want[str(nm)] = true
	for canonical: String in ["equip", "human", "oath", "vitality", "curse", "blood", "undead", "relic", "orc", "hunt", "arcane", "arrow"]:
		if not want.has(canonical):
			continue
		match canonical:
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
			"arcane":
				sim.rules.append(ArcaneRules.new())
			"arrow":
				sim.rules.append(ArrowRules.new())
	return sim


func _rule(sim: BattleSim, cls_name: String) -> Variant:
	for r: BattleRule in sim.rules:
		if cls_name == "arrow" and r is ArrowRules:
			return r
		if cls_name == "equip" and r is EquipRules:
			return r
		if cls_name == "human" and r is HumanRules:
			return r
		if cls_name == "oath" and r is OathRules:
			return r
		if cls_name == "hunt" and r is HuntRules:
			return r
		if cls_name == "curse" and r is CurseRules:
			return r
		if cls_name == "undead" and r is UndeadRules:
			return r
		if cls_name == "arcane" and r is ArcaneRules:
			return r
		if cls_name == "blood" and r is BloodRules:
			return r
		if cls_name == "relic" and r is RelicRules:
			return r
		if cls_name == "orc" and r is OrcRules:
			return r
	return null


func _add(sim: BattleSim, units: Array) -> void:
	for u: BattleUnit in units:
		sim.add_unit(u)


func _initialize() -> void:
	_test_data()
	_test_tiers()
	_test_arrows_volley()
	_test_ranger_trait()
	_test_arrow_damage()
	_test_dodge()
	_test_extra_attack()
	_test_skills()
	_test_equipment()
	_test_relic_swift()
	_test_undead_revive_keeps_elf()
	_test_glove_three_shared()
	_test_arrow_clear_restores()
	_test_mirror()
	print("arrow rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
func _test_data() -> void:
	var chars: Dictionary = RuleData.index("characters")
	var c50: Dictionary = chars.get("CH_050", {})
	var c51: Dictionary = chars.get("CH_051", {})
	_check(str(c50.get("name_zh", "")) == "林地守卫" and str(c50.get("race", "")) == "精灵"
		and str(c50.get("class", "")) == "守卫" and str(c50.get("rarity", "")) == "优秀"
		and int(c50.get("cost", 0)) == 20 and int(c50.get("hp", 0)) == 130
		and int(c50.get("mana", -1)) == 0 and int(c50.get("atk", 0)) == 14
		and int(c50.get("def", 0)) == 7 and int(c50.get("atk_speed", 0)) == 10
		and int(c50.get("range", 0)) == 1 and str(c50.get("skill_id", "")) == "SKL_043"
		and str(c50.get("icon", "")) == "knight" and str(c50.get("note", "")).contains("占位"),
		"CH_050 林地守卫 data: 精灵/守卫/优秀20, 130/0/14/7, 10/1, SKL_043, icon knight")
	_check(str(c51.get("name_zh", "")) == "骷髅弓手" and str(c51.get("race", "")) == "亡灵"
		and str(c51.get("class", "")) == "游侠" and str(c51.get("rarity", "")) == "优秀"
		and int(c51.get("cost", 0)) == 20 and int(c51.get("hp", 0)) == 90
		and int(c51.get("mana", -1)) == 0 and int(c51.get("atk", 0)) == 15
		and int(c51.get("def", 0)) == 3 and int(c51.get("atk_speed", 0)) == 10
		and int(c51.get("range", 0)) == 3 and str(c51.get("skill_id", "")) == "SKL_042"
		and str(c51.get("icon", "")) == "ranger" and str(c51.get("note", "")).contains("占位"),
		"CH_051 骷髅弓手 data: 亡灵/游侠/优秀20, 90/0/15/3, 10/3, SKL_042, icon ranger")
	_check(str(chars.get("CH_002", {}).get("skill_id", "")) == "SKL_041"
		and int(chars.get("CH_024", {}).get("mana", 0)) == 60
		and str(chars.get("CH_024", {}).get("skill_id", "")) == "SKL_044"
		and str(chars.get("CH_025", {}).get("skill_id", "")) == "SKL_045"
		and int(chars.get("CH_030", {}).get("mana", 0)) == 100
		and str(chars.get("CH_030", {}).get("skill_id", "")) == "SKL_046",
		"old chars: CH_002 SKL_041, CH_024 mana60+SKL_044, CH_025 SKL_045, CH_030 mana100+SKL_046")
	var skills: Dictionary = RuleData.index("skills")
	var s41: Dictionary = skills.get("SKL_041", {})
	var s42: Dictionary = skills.get("SKL_042", {})
	var s43: Dictionary = skills.get("SKL_043", {})
	var s44: Dictionary = skills.get("SKL_044", {})
	var s45: Dictionary = skills.get("SKL_045", {})
	var s46: Dictionary = skills.get("SKL_046", {})
	_check(str(s41.get("name_zh", "")) == "连珠" and str(s41.get("desc_zh", "")).contains("1/2/4")
		and str(s42.get("name_zh", "")) == "余矢" and str(s42.get("desc_zh", "")).contains("3 名")
		and str(s43.get("name_zh", "")) == "缠根" and str(s43.get("desc_zh", "")).contains("1/1.5/2")
		and str(s44.get("name_zh", "")) == "风愈" and int(s44.get("max_mana", 0)) == 60
		and str(s45.get("name_zh", "")) == "穿甲弹" and str(s45.get("desc_zh", "")).contains("20%")
		and str(s46.get("name_zh", "")) == "翠羽令" and int(s46.get("max_mana", 0)) == 100,
		"skills SKL_041~046 filled (连珠/余矢/缠根/风愈60/穿甲弹/翠羽令100)")
	var syn: Dictionary = RuleData.index("synergies")
	var syn3: Dictionary = syn.get("SYN_003", {})
	var syn11: Dictionary = syn.get("SYN_011", {})
	_check(int(syn3.get("tier1_count", 0)) == 2 and int(syn3.get("tier2_count", 0)) == 4
		and int(syn3.get("tier3_count", 0)) == 0 and str(syn3.get("tier1_effect", "")).contains("10%")
		and str(syn3.get("tier2_effect", "")).contains("30%")
		and not str(syn3.get("tier1_effect", "")).contains("全体友军伤害")
		and int(syn11.get("tier1_count", 0)) == 2 and int(syn11.get("tier2_count", 0)) == 4
		and int(syn11.get("tier3_count", 0)) == 0
		and str(syn11.get("tier1_effect_id", "")) == "EFF_SYN_RANGER_2"
		and str(syn11.get("tier2_effect_id", "")) == "EFF_SYN_RANGER_4",
		"SYN_003 精灵 2/4 & SYN_011 游侠 2/4 (old team damage removed)")
	var eff: Dictionary = RuleData.index("effects")
	var e2: Dictionary = eff.get("EFF_SYN_ELF_2", {})
	var e4: Dictionary = eff.get("EFF_SYN_ELF_4", {})
	var r2: Dictionary = eff.get("EFF_SYN_RANGER_2", {})
	var r4: Dictionary = eff.get("EFF_SYN_RANGER_4", {})
	_check(str(e2.get("kind", "")) == "utility" and str(e4.get("kind", "")) == "utility"
		and str(r2.get("kind", "")) == "utility" and str(r4.get("kind", "")) == "utility"
		and str(e2.get("stat", "")) == "" and str(r2.get("stat", "")) == ""
		and str(r4.get("params", "")).contains("arrow_rules"),
		"EFF_SYN_ELF_2/4 & EFF_SYN_RANGER_2/4 utility placeholders (no old amp)")
	var eq: Dictionary = RuleData.index("equipment")
	var q62: Dictionary = eq.get("EQP_062", {})
	var q63: Dictionary = eq.get("EQP_063", {})
	var q64: Dictionary = eq.get("EQP_064", {})
	var q65: Dictionary = eq.get("EQP_065", {})
	var q66: Dictionary = eq.get("EQP_066", {})
	var q67: Dictionary = eq.get("EQP_067", {})
	var q68: Dictionary = eq.get("EQP_068", {})
	var q69: Dictionary = eq.get("EQP_069", {})
	_check(str(q62.get("name_zh", "")) == "连弩" and str(q62.get("rarity", "")) == "优质"
		and str(q62.get("forge_from", "")) == "EQP_002" and str(q63.get("name_zh", "")) == "万箭弓"
		and str(q63.get("rarity", "")) == "传说" and str(q63.get("forge_from", "")) == "EQP_062|EQP_046"
		and int(q63.get("stat_atk", 0)) == 2
		and str(q64.get("grant_trait", "")) == "class:游侠"
		and str(q65.get("grant_trait", "")) == "race:精灵" and int(q65.get("stat_atk_speed_pct", 0)) == 15
		and str(q66.get("rarity", "")) == "神话" and int(q66.get("cost", 0)) == 120
		and str(q67.get("forge_from", "")) == "EQP_006" and str(q68.get("forge_from", "")) == "EQP_001"
		and str(q69.get("forge_from", "")) == "EQP_006",
		"EQP_062~069 data: rarities/costs/forge/grant_trait")
	_check(RuleData.table("equipment").size() == 77 and RuleData.table("characters").size() == 52,
		"data totals: 77 equipment / 52 characters")
	var rel: Dictionary = RuleData.index("relics").get("REL_012", {})
	_check(str(rel.get("name_zh", "")) == "鹰羽箭筒" and str(rel.get("rarity", "")) == "传说"
		and str(rel.get("effect_zh", "")).contains("9 支"),
		"REL_012 鹰羽箭筒 data")
	var evts: Dictionary = RuleData.index("events")
	var ev20: Dictionary = evts.get("EVT_020", {})
	var ev21: Dictionary = evts.get("EVT_021", {})
	var c20: Variant = JSON.parse_string(str(ev20.get("choices", "")))
	var c21: Variant = JSON.parse_string(str(ev21.get("choices", "")))
	_check(str(ev20.get("name_zh", "")) == "烧毁的哨塔" and c20 is Array and (c20 as Array).size() == 3
		and int((c20 as Array)[0].get("cost_gold", 0)) == 40
		and str(ev21.get("name_zh", "")) == "月下比箭" and c21 is Array and (c21 as Array).size() == 3
		and int((c21 as Array)[0].get("cost_gold", 0)) == 20,
		"EVT_020 烧毁的哨塔 / EVT_021 月下比箭 names and 3 choices (40/20 gold)")


# ---------------------------------------------------------------------------
func _test_tiers() -> void:
	# 游侠 0 / 2 / 4 档（CH_002/CH_051/CH_014/CH_040 是 4 名不同游侠；CH_025/CH_030/CH_042 其余）
	var ranger_ids := ["CH_002", "CH_051", "CH_014", "CH_040", "CH_025", "CH_030", "CH_042"]
	for n: int in [1, 2, 4]:
		var sim := _sim(10 + n, ["arrow"])
		for i: int in n:
			_add(sim, [_char(ranger_ids[i], 0, i % 4, i / 4)])
		_add(sim, [_dummy("E", 1, 7, 3, 1000)])
		sim.start_battle()
		var arr: ArrowRules = _rule(sim, "arrow")
		var expect := 0 if n < 2 else (1 if n < 4 else 2)
		_check(arr.ranger_tier(0) == expect, "ranger tier: %d rangers -> tier %d" % [n, expect])
	# 精灵 0 / 2 / 4 档（精灵 8 人：002/008/020/022/024/030/048/050）
	var elf_ids := ["CH_002", "CH_008", "CH_020", "CH_022", "CH_024", "CH_030", "CH_048", "CH_050"]
	for n2: int in [1, 2, 4]:
		var sim2 := _sim(20 + n2, ["arrow"])
		for i2: int in n2:
			_add(sim2, [_char(elf_ids[i2], 0, i2 % 4, i2 / 4)])
		_add(sim2, [_dummy("E", 1, 7, 3, 1000)])
		sim2.start_battle()
		var arr2: ArrowRules = _rule(sim2, "arrow")
		var expect2 := 0 if n2 < 2 else (1 if n2 < 4 else 2)
		_check(arr2.elf_tier(0) == expect2, "elf tier: %d elves -> tier %d" % [n2, expect2])
	# 转职补人数：CH_001 + 游侠转 + CH_014 -> 2 游侠；CH_001 + 精灵转 + CH_002 -> 2 精灵
	var sim3 := _sim(31, ["equip", "arrow"])
	var k3 := _char("CH_001", 0, 0, 0, "", 1, ["EQP_064"])
	var rg3 := _char("CH_014", 0, 1, 0)
	_add(sim3, [k3, rg3, _dummy("E", 1, 7, 3, 1000)])
	sim3.start_battle()
	var arr3: ArrowRules = _rule(sim3, "arrow")
	_check(arr3.ranger_tier(0) == 1 and arr3.is_ranger(k3) and k3.atk == 24,
		"tier: ranger trans EQP_064 counts (+1) and gets ranger effects (20*1.2=24)")
	var sim4 := _sim(32, ["equip", "arrow"])
	var k4 := _char("CH_001", 0, 0, 0, "", 1, ["EQP_065"])
	var ef4 := _char("CH_002", 0, 1, 0)
	_add(sim4, [k4, ef4, _dummy("E", 1, 7, 3, 1000)])
	sim4.start_battle()
	var arr4: ArrowRules = _rule(sim4, "arrow")
	# 精灵转攻速 +15%：CH_001 基础攻速 8 -> 8*100/115 = 6.9565 (先快照再乘)
	_check(arr4.elf_tier(0) == 1 and arr4.is_elf(k4) and _near(k4.atk_speed, 8.0 * 100.0 / 115.0),
		"tier: elf trans EQP_065 counts (+1) and gets +15% atk_speed (8*100/115=6.9565)")
	# 同名只算 1 人
	var sim5 := _sim(41, ["arrow"])
	var dup1 := _char("CH_002", 0, 0, 0)
	var dup2 := _char("CH_002", 0, 1, 0)
	_add(sim5, [dup1, dup2, _dummy("E", 1, 7, 3, 1000)])
	sim5.start_battle()
	var arr5: ArrowRules = _rule(sim5, "arrow")
	_check(arr5.ranger_tier(0) == 0 and arr5.elf_tier(0) == 0,
		"tier: duplicate CH_002 counts once -> ranger 0 (1<2), elf 0 (1<2)")
	# 双方各算各的
	var sim6 := _sim(51, ["arrow"])
	var a60 := _char("CH_002", 0, 0, 0)
	var a61 := _char("CH_014", 0, 1, 0)
	var b60 := _char("CH_002", 1, 6, 0)
	var b61 := _char("CH_051", 1, 6, 1)
	var b62 := _char("CH_014", 1, 6, 2)
	var b63 := _char("CH_040", 1, 6, 3)
	_add(sim6, [a60, a61, b60, b61, b62, b63])
	sim6.start_battle()
	var arr6: ArrowRules = _rule(sim6, "arrow")
	_check(arr6.ranger_tier(0) == 1 and arr6.ranger_tier(1) == 2 and arr6.elf_tier(0) == 0 and arr6.elf_tier(1) == 0,
		"tier: both sides counted separately (side0 2 rangers tier1, side1 4 rangers tier2)")
	# force 只作用 side 0
	var sim7 := _sim(61, ["arrow"])
	_add(sim7, [_char("CH_002", 0, 0, 0), _char("CH_014", 0, 1, 0), _char("CH_051", 0, 2, 0),
		_char("CH_040", 0, 3, 0), _char("CH_002", 1, 6, 0), _char("CH_014", 1, 6, 1)])
	var arr7: ArrowRules = _rule(sim7, "arrow")
	arr7.force_ranger_tier = 2
	arr7.force_elf_tier = 2
	sim7.start_battle()
	_check(arr7.ranger_tier(0) == 2 and arr7.elf_tier(0) == 2 and arr7.ranger_tier(1) == 1 and arr7.elf_tier(1) == 0,
		"tier: force_ranger/elf_tier only affects side 0")
	# 召唤物/杂兵不算游侠、精灵：一个 CH_002 summoned + 正常只 1 个游侠 -> tier 0
	var sim8 := _sim(71, ["arrow"])
	var real := _char("CH_002", 0, 0, 0)
	var summ := _char("CH_014", 0, 1, 0)
	summ.summoned = true
	var tok := _char("CH_030", 0, 2, 0)
	tok.is_token = true
	tok.summoned = true
	_add(sim8, [real, summ, tok, _dummy("E", 1, 7, 3, 1000)])
	sim8.start_battle()
	var arr8: ArrowRules = _rule(sim8, "arrow")
	_check(arr8.ranger_tier(0) == 0 and not arr8.is_ranger(summ) and not arr8.is_elf(summ)
		and not arr8.is_ranger(tok),
		"tier: summons/tokens not counted as ranger or elf (only 1 real ranger -> tier 0)")
	# enabled[side]=false：该方羁绊、技能、装备、遗物全部不生效
	var sim9 := _sim(81, ["equip", "arrow"], ["REL_012"])
	var ar9: ArrowRules = _rule(sim9, "arrow")
	ar9.enabled = [true, false]
	var en_r := _char("CH_014", 1, 6, 0, "", 1, ["EQP_067", "EQP_068", "EQP_069", "EQP_065"])
	var en_r2 := _char("CH_051", 1, 6, 1, "", 1, ["EQP_064"])
	var en_guard := _char("CH_050", 1, 6, 2)
	var en_target := _dummy("T", 0, 0, 0, 1000)
	_add(sim9, [en_r, en_r2, en_guard, en_target])
	sim9.start_battle()
	# 另一侧（side 1）完全失效：tier 0、装备属性不加、遗物不攒箭、减甲/穿甲不生效
	_check(ar9.ranger_tier(1) == 0 and ar9.elf_tier(1) == 0 and ar9.arrow_count(1) == 0
		and not ar9.is_ranger(en_r2) and en_r.atk == 16 and _near(en_r.atk_speed, 10.0)
		and en_r.defense == 4 and en_r.equips.has("EQP_065"),
		"enabled[side]=false: no tier/equip stats/arrow on that side (atk16 speed10 def4)")
	# 关闭边的技能落到默认：CH_024 带 SKL_044 施法 -> 默认 2x 攻击伤害（不治疗）
	var sim10 := _sim(82, ["equip", "arrow"])
	var ar10: ArrowRules = _rule(sim10, "arrow")
	ar10.enabled = [true, false]
	var dis_priest := _char("CH_024", 1, 6, 0, "SKL_044", 1, [], 60)
	var dis_ally := _dummy("A", 1, 5, 0, 100, 10)
	dis_ally.hp = 50
	var dis_enemy := _dummy("E", 0, 0, 0, 1000)
	_add(sim10, [dis_priest, dis_ally, dis_enemy])
	sim10.start_battle()
	sim10._resolve_cast(dis_priest)
	# 默认 cast 对最近敌人造成 2 倍攻击 = 19*2=38；友军没被治疗（仍 50）
	_check(dis_enemy.hp == 1000 - 38 and dis_ally.hp == 50 and _near(dis_ally.atk_speed, 1000.0),
		"enabled[side]=false: SKL_044 not handled -> default 2x atk 38, no heal/speed")


# ---------------------------------------------------------------------------
func _test_arrows_volley() -> void:
	# 刚好 10 支：9+1 触发齐射，余 0
	var sim := _sim(1, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var r1 := _char("CH_014", 0, 0, 0, "", 1)
	var r2 := _char("CH_040", 0, 1, 0, "", 1)
	var foe := _dummy("E", 1, 3, 0, 100000, 0)
	var rec := EventRec.new()
	sim.event_sink = Callable(rec, "on_event")
	_add(sim, [r1, r2, foe])
	sim.start_battle()
	arr._arrows[0] = 9
	sim._attack(r1, foe)
	_check(arr.volley_count(0) == 1 and arr.arrow_count(0) == 0,
		"accumulate: 9 + 1 = 10 -> volley -1 (count 0), volley_count 1")
	# 齐射 2 游侠各 3 支 50%：CH_014/CH_040 攻击 16，防御 0，每支 round(16*0.5)=8，6 支 = 48
	# 基础普攻 16 也打中，总扣血 16 + 48 = 64
	_check(foe.hp == 100000 - 64, "volley: 2 rangers x 3 arrows at 50%% (16*0.5=8 x6=48) + basic 16 = 64")
	# 一次加多支后有余数：9 + 4（连珠 3★ 4 支 + 普攻 1）? 先直接测 add_arrows(9+3)
	var sim2 := _sim(2, ["arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var r2a := _char("CH_014", 0, 0, 0, "", 1)
	var r2b := _char("CH_040", 0, 1, 0, "", 1)
	var f2 := _dummy("E", 1, 3, 0, 100000, 0)
	_add(sim2, [r2a, r2b, f2])
	sim2.start_battle()
	arr2._add_arrows(sim2, 0, 13)
	_check(arr2.arrow_count(0) == 3 and arr2.volley_count(0) == 1,
		"accumulate: one batch +13 -> 13-10=3 leftover, one volley")
	# 被躲掉的普攻也攒箭；箭不攒箭
	var sim3 := _sim(3, ["arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.ranger_atk_pct = 0.0
	arr3.elf_dodge_tier2 = 1.0
	var shooter3 := _char("CH_040", 0, 0, 0, "", 1)
	var ally_r3 := _char("CH_014", 0, 0, 1, "", 1)
	var elf_a := _char("CH_002", 1, 6, 0, "", 1)
	var elf_b := _char("CH_020", 1, 6, 1, "", 1)
	var elf_target := _char("CH_002", 1, 2, 0, "SKL_041", 1)
	elf_target.max_hp = 100000
	elf_target.hp = 100000
	_add(sim3, [shooter3, ally_r3, elf_a, elf_b, elf_target])
	sim3.start_battle()
	# 侧0 2 游侠 tier1；侧1 的 CH_002/CH_020 是 2 精灵 -> tier1；改 dodge_tier1=1 强制闪避
	arr3.elf_dodge_tier1 = 1.0
	sim3._attack(shooter3, elf_target)
	_check(elf_target.hp == 100000 and arr3.arrow_count(0) == 1,
		"accumulate: dodged basic attack still adds 1 arrow (7/8 ranger tier1, HP unchanged)")
	var before_arrows := arr3.arrow_count(0)
	var dealt := sim3.shoot_arrow(shooter3, elf_target, 0.5)
	_check(dealt > 0 and arr3.arrow_count(0) == before_arrows,
		"accumulate: shoot_arrow does not add arrows (count stays %d)" % before_arrows)
	# 不足 2 游侠且没王冠：不攒箭、不齐射
	var sim4 := _sim(4, ["arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	var solo := _char("CH_014", 0, 0, 0, "", 1)
	var f4 := _dummy("E", 1, 3, 0, 100000, 0)
	_add(sim4, [solo, f4])
	sim4.start_battle()
	for _i: int in 12:
		sim4._attack(solo, f4)
	_check(arr4.arrow_count(0) == 0 and arr4.volley_count(0) == 0 and not arr4.can_accumulate(0),
		"no accumulate: <2 rangers and no crown -> 0 arrows / 0 volleys after 12 attacks")
	# 齐射目标分配：敌人比箭多不重复；比箭少重复；单个大怪吃满
	var sim5 := _sim(5, ["arrow"])
	var arr5: ArrowRules = _rule(sim5, "arrow")
	arr5.ranger_atk_pct = 0.0
	var s5a := _char("CH_014", 0, 0, 0, "", 1)
	var s5b := _char("CH_040", 0, 1, 0, "", 1)
	var foes5: Array = []
	for k: int in 5:
		foes5.append(_dummy("E%d" % k, 1, 3, k % 4, 100000, 0))
	_add(sim5, [s5a, s5b] + foes5)
	sim5.start_battle()
	arr5._arrows[0] = 10
	arr5._add_arrows(sim5, 0, 10)
	# 2 游侠 x3 = 6 箭 vs 5 敌人：每人各自随机不重复，单射手 3 箭必中 3 个不同敌人
	var hit_counts := {}
	for e: BattleUnit in foes5:
		var d := 100000 - e.hp
		if d > 0:
			hit_counts[e] = d
	_check(arr5.volley_count(0) >= 1, "volley: triggers when count reaches 10")
	# 每个敌人收到的伤害 = 8 * 被命中次数；两射手各不重复 -> 任一敌人最多被 2 名射手各命中 1 次；总 6 箭
	var ok_dist := true
	var total_hits := 0
	for e: BattleUnit in foes5:
		var cnt := (100000 - e.hp) / 8
		if (100000 - e.hp) % 8 != 0 or cnt > 2:
			ok_dist = false
		total_hits += cnt
	_check(ok_dist and total_hits == 6,
		"volley: 6 arrows over 5 foes -> each shooter 3 distinct, each foe hit <=2, total hits 6 (8 each)")
	# 比箭少重复：2 个敌人 vs 2 游侠各 3 支 = 6 箭；每射手对 2 敌按池 3=2+1 -> 合计分布为 4/2 或 3/3? 单射手3箭：A,B,A -> 2/1
	var sim6 := _sim(6, ["arrow"])
	var arr6: ArrowRules = _rule(sim6, "arrow")
	arr6.ranger_atk_pct = 0.0
	var a6 := _char("CH_014", 0, 0, 0, "", 1)
	var b6 := _char("CH_040", 0, 1, 0, "", 1)
	var e6a := _dummy("E1", 1, 3, 0, 100000, 0)
	var e6b := _dummy("E2", 1, 3, 1, 100000, 0)
	_add(sim6, [a6, b6, e6a, e6b])
	sim6.start_battle()
	arr6._add_arrows(sim6, 0, 10)
	var cnt6a := (100000 - e6a.hp) / 8
	var cnt6b := (100000 - e6b.hp) / 8
	_check(cnt6a + cnt6b == 6 and cnt6a >= 2 and cnt6b >= 2 and cnt6a <= 4 and cnt6b <= 4,
		"volley: fewer foes repeat -> 6 arrows split %d/%d (each shooter 3 = 2+1)" % [cnt6a, cnt6b])
	# 单个大怪吃满：2 游侠各 3 支 = 6 支全中 -> 6*8=48
	var sim7 := _sim(7, ["arrow"])
	var arr7: ArrowRules = _rule(sim7, "arrow")
	arr7.ranger_atk_pct = 0.0
	var c7 := _char("CH_014", 0, 0, 0, "", 1)
	var d7 := _char("CH_040", 0, 1, 0, "", 1)
	var big := _dummy("BOSS", 1, 3, 0, 100000, 0, 0)
	big.footprint = 1
	_add(sim7, [c7, d7, big])
	sim7.start_battle()
	arr7._add_arrows(sim7, 0, 10)
	_check(100000 - big.hp == 48, "volley: single big monster takes all 6 arrows = 48 (no waste)")
	# 能射到后排（不限射程）：敌人放在 (7,3)，距离远
	var sim8 := _sim(8, ["arrow"])
	var arr8: ArrowRules = _rule(sim8, "arrow")
	arr8.ranger_atk_pct = 0.0
	var e8a := _char("CH_014", 0, 0, 0, "", 1)
	var e8b := _char("CH_040", 0, 1, 0, "", 1)
	var far := _dummy("FAR", 1, 7, 3, 100000, 0)
	_add(sim8, [e8a, e8b, far])
	sim8.start_battle()
	arr8._add_arrows(sim8, 0, 10)
	_check(100000 - far.hp == 48, "volley: unlimited range hits backline (7,3) for 48")
	# 4 档每人 5 支：2 游侠强制 4 档 -> 10 箭 -> 10*8=80
	var sim9 := _sim(9, ["arrow"])
	var arr9: ArrowRules = _rule(sim9, "arrow")
	arr9.ranger_atk_pct = 0.0
	arr9.force_ranger_tier = 2
	var g9 := _char("CH_014", 0, 0, 0, "", 1)
	var h9 := _char("CH_040", 0, 1, 0, "", 1)
	var big9 := _dummy("BOSS", 1, 3, 0, 100000, 0)
	_add(sim9, [g9, h9, big9])
	sim9.start_battle()
	arr9._add_arrows(sim9, 0, 10)
	_check(100000 - big9.hp == 80, "volley 4-tier: 2 rangers x 5 arrows = 10 arrows = 80")
	# 中途射手倒下：事件里把第一个射手 hp 置 0 -> 该射手只射 1 支，另一个射满 3 支 -> 4 支 = 32
	var sim10 := _sim(10, ["arrow"])
	var arr10: ArrowRules = _rule(sim10, "arrow")
	arr10.ranger_atk_pct = 0.0
	var i10 := _char("CH_014", 0, 0, 0, "", 1)
	var j10 := _char("CH_040", 0, 1, 0, "", 1)
	var big10 := _dummy("BOSS", 1, 3, 0, 100000, 0)
	_add(sim10, [i10, j10, big10])
	sim10.event_sink = func(event: String, payload: Dictionary) -> void:
		if event == "on_arrow_fired" and payload.get("attacker", null) == i10:
			i10.hp = 0
	sim10.start_battle()
	arr10._add_arrows(sim10, 0, 10)
	_check(100000 - big10.hp == 32 and not i10.is_alive(),
		"volley: shooter dies mid-volley -> stops after 1 arrow (1+3=4 arrows = 32)")
	# 敌人中途死光：单个 1 血敌人，第一箭打死 -> 其余箭不再发（总 1 箭 = 8 伤害实际扣 1）
	var sim11 := _sim(11, ["arrow"])
	var arr11: ArrowRules = _rule(sim11, "arrow")
	arr11.ranger_atk_pct = 0.0
	var k11 := _char("CH_014", 0, 0, 0, "", 1)
	var l11 := _char("CH_040", 0, 1, 0, "", 1)
	var weak := _dummy("WEAK", 1, 3, 0, 1, 0)
	_add(sim11, [k11, l11, weak])
	sim11.start_battle()
	arr11._add_arrows(sim11, 0, 10)
	_check(not weak.is_alive() and arr11.volley_count(0) == 1, "volley: enemies die mid-volley -> stops")
	# 齐射过程中不会再开始一次齐射（event_sink 在 on_volley_start 里再请求）
	var sim12 := _sim(12, ["arrow"])
	var arr12: ArrowRules = _rule(sim12, "arrow")
	arr12.ranger_atk_pct = 0.0
	var m12 := _char("CH_014", 0, 0, 0, "", 1)
	var n12 := _char("CH_040", 0, 1, 0, "", 1)
	var big12 := _dummy("BOSS", 1, 3, 0, 100000, 0)
	_add(sim12, [m12, n12, big12])
	var rec12 := EventRec.new()
	sim12.event_sink = func(event: String, payload: Dictionary) -> void:
		rec12.on_event(event, payload)
		if event == "on_volley_start":
			arr12._start_volley(sim12, 0)
	sim12.start_battle()
	arr12._add_arrows(sim12, 0, 10)
	var start_events := 0
	for ev: Dictionary in rec12.events:
		if str(ev.get("event", "")) == "on_volley_start":
			start_events += 1
	_check(arr12.volley_count(0) == 1 and start_events == 1 and 100000 - big12.hp == 48,
		"volley reentry guard: nested volley request ignored (volleys=1, arrows=6)")


# ---------------------------------------------------------------------------
func _test_ranger_trait() -> void:
	# 2 档攻击 +20% 按开战攻击四舍五入：CH_014 16->+3=19; CH_040 16->19; CH_042 22->+4=26
	var sim := _sim(1, ["arrow"])
	var a := _char("CH_014", 0, 0, 0, "", 1)
	var b := _char("CH_040", 0, 1, 0, "", 1)
	var c := _char("CH_042", 0, 2, 0, "", 1)
	var d := _char("CH_025", 0, 3, 0, "", 1)
	_add(sim, [a, b, c, d, _dummy("E", 1, 7, 3, 1000)])
	sim.start_battle()
	_check(a.atk == 19 and b.atk == 19 and c.atk == 26 and d.atk == 24,
		"ranger 2-tier: atk +20%% rounded (16->19, 16->19, 22->26, 20->24)")
	# 0 档不加攻击；4 档同样 +20% 一次
	var sim2 := _sim(2, ["arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.force_ranger_tier = 0
	var e2 := _char("CH_014", 0, 0, 0, "", 1)
	var f2 := _char("CH_040", 0, 1, 0, "", 1)
	_add(sim2, [e2, f2, _dummy("E", 1, 7, 3, 1000)])
	sim2.start_battle()
	_check(e2.atk == 16 and f2.atk == 16, "ranger 0-tier: no atk bonus (16/16)")
	# 4 档（强制）同样只 +20%
	var sim3 := _sim(3, ["arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.force_ranger_tier = 2
	var g3 := _char("CH_014", 0, 0, 0, "", 1)
	var h3 := _char("CH_040", 0, 1, 0, "", 1)
	_add(sim3, [g3, h3, _dummy("E", 1, 7, 3, 1000)])
	sim3.start_battle()
	_check(g3.atk == 19 and h3.atk == 19, "ranger 4-tier: still single +20% atk (19/19)")
	# 游侠只由技能/羁绊判定，不写死角色 id：给 CH_001 加游侠转即算游侠并加攻击
	var sim4 := _sim(4, ["equip", "arrow"])
	var k4 := _char("CH_001", 0, 0, 0, "", 1, ["EQP_064"])
	var l4 := _char("CH_014", 0, 1, 0, "", 1)
	_add(sim4, [k4, l4, _dummy("E", 1, 7, 3, 1000)])
	sim4.start_battle()
	# CH_001 基础 20 -> +4 = 24；CH_014 16 -> +3 = 19
	_check(k4.atk == 24 and l4.atk == 19, "ranger 2-tier via trans: CH_001 20->24, CH_014 16->19")


# ---------------------------------------------------------------------------
func _test_arrow_damage() -> void:
	# 伤害公式：普攻伤害 × pct × scale 只取整一次，最少 1
	var sim := _sim(1, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var sh := _dummy("SH", 0, 0, 0, 100, 11, 0)
	sh.attack_range = 3
	sh.lifesteal = 0.0
	var tg := _dummy("TG", 1, 3, 0, 100, 0, 0)
	_add(sim, [sh, tg])
	sim.start_battle()
	# 基础伤害 11（防御 0，不暴击）；11*0.5*0.6=3.3 -> round 3（若分两次取整会 6*0.6=3.6->4）
	sh.crit_chance = 0.0
	var dealt := sim.shoot_arrow(sh, tg, 0.5, 0.6)
	_check(dealt == 3 and tg.hp == 97, "arrow damage: 11*0.5*0.6=3.3 -> round once 3 (not 4)")
	# 最少 1
	var dealt0 := sim.shoot_arrow(sh, tg, 0.001, 1.0)
	_check(dealt0 == 1, "arrow damage: minimum 1 (11*0.001 -> 1)")
	# 不回法力、不增 attack_seq、不触发 on_attack/after_attack、还原 in_arrow/last_basic_crit
	sh.max_mana = 100
	sh.mana = 30
	tg.max_mana = 100
	tg.mana = 20
	var seq_before := sh.attack_seq
	sim.in_arrow = false
	sim.last_basic_crit = true
	sim.rules.append(AlwaysExtraRule.new())
	var extra_rule := sim.rules[sim.rules.size() - 1] as AlwaysExtraRule
	sim.shoot_arrow(sh, tg, 0.5, 1.0)
	# AlwaysExtraRule.on_attack 不应被触发
	_check(sh.mana == 30 and tg.mana == 20 and sh.attack_seq == seq_before
		and extra_rule.calls == 0 and not sim.in_arrow and sim.last_basic_crit,
		"arrow: no mana gain for both, attack_seq unchanged, no on_attack, restores in_arrow/last_basic_crit")
	# 能暴击：crit_chance=1.0 -> 11*1.5=16.5 round 17；箭 50% -> round(17*0.5)=9 (16.5*0.5=8.25? 注意先取整普攻 17 再乘 0.5)
	sh.crit_chance = 1.0
	var dealt_crit := sim.shoot_arrow(sh, tg, 0.5, 1.0)
	# compute_basic_damage: raw=11*1*1.5=16.5 -> round 17；17*0.5=8.5 -> round 9
	_check(dealt_crit == 9, "arrow can crit: 11*1.5=16.5->17, *0.5=8.5->9")
	sh.crit_chance = 0.0
	# 能吸血：吸血 0.25，伤害 10 -> 回复 round(2.5)=3
	sh.atk = 20
	sh.hp = 50
	sh.lifesteal = 0.25
	var dealt_ls := sim.shoot_arrow(sh, tg, 0.5, 1.0) # 20*0.5=10
	_check(dealt_ls == 10 and sh.hp == 53, "arrow lifesteal: 10 dmg * 0.25 = round(2.5)=3 -> hp 50->53")
	# 射手已死也允许射箭但不吸血（余矢场景）
	sh.hp = 0
	sh.hp = 0
	tg.hp = 100
	var dead_dealt := sim.shoot_arrow(sh, tg, 1.0, 1.0)
	_check(dead_dealt == 20 and sh.hp == 0 and tg.hp == 80,
		"arrow: dead shooter allowed, deals 20, no lifesteal (hp stays 0)")
	# 不触发 after_attack 类装备：点金手套不摇钱、不渝之誓不反伤
	var sim2 := _sim(2, ["equip", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var sh2 := _dummy("SH", 0, 0, 0, 100, 10, 0)
	sh2.atk_speed = 10.0
	sh2.equips.append("EQP_067")
	var tg2 := _dummy("TG", 1, 3, 0, 100, 10, 0)
	tg2.equips.append("EQP_038")
	_add(sim2, [sh2, tg2])
	sim2.start_battle()
	var equip2: EquipRules = _rule(sim2, "equip")
	var hp_sh2 := sh2.hp
	var hp_tg2 := tg2.hp
	var rng_before := sim2.rng.state
	sim2.shoot_arrow(sh2, tg2, 0.5, 1.0)
	# 手套不掉钱；不渝之誓不受普攻反伤（箭不算普攻）；目标掉血 10*0.5*10/13 = 3.846 -> 4（不渝之誓继承小圆盾防御 +3）
	_check(equip2.glove_gold(0) == 0 and sh2.hp == hp_sh2 and tg2.hp == hp_tg2 - 4,
		"arrow: no after_attack gear (glove_gold 0, vow reflect no damage to shooter, target -4)")
	# 箭会消耗一次暴击随机（compute_basic_damage），但不会再多摇手套的随机：state 对得上 1 次 randf
	var r_ref := RandomNumberGenerator.new()
	r_ref.seed = 2
	# 由于战斗开始未消耗随机，这里 rng_before 与 seed 相同；射击后消耗 1 次 randf
	r_ref.randf()
	_check(sim2.rng.state == r_ref.state, "arrow: only 1 rng roll (crit), glove does not roll on arrow")
	# 守誓 4 档：箭被守卫分担 30% 并攒誓言
	var sim3 := _sim(3, ["oath", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.ranger_atk_pct = 0.0
	var g_target := _char("CH_001", 1, 4, 2, "", 1)
	var g1 := _char("CH_006", 1, 5, 2, "", 1)
	var g2 := _char("CH_017", 1, 0, 0, "", 1)
	var g3 := _char("CH_019", 1, 0, 1, "", 1)
	# CH_001/CH_006/CH_017/CH_019 共 4 名守卫 -> 4 档；只有 g1 与 g_target 相邻
	var shooter := _dummy("SH", 0, 0, 0, 100, 20, 0)
	_add(sim3, [g_target, g1, g2, g3, shooter])
	sim3.start_battle()
	var oath3: OathRules = _rule(sim3, "oath")
	sim3.shoot_arrow(shooter, g_target, 0.5, 1.0)
	# 防御：守卫开局 +25% 最大生命，防御不变（CH_001 def5）。
	# 基础 compute：20 * (1 - 5/15)=13.333->13；箭 50% -> round(13*0.5)=7。
	# 守卫分担：1 名相邻守卫 g1 承担 ceil(7*0.3)=3，g_target 承担 7-3=4；g1/g_target 都攒誓言 3/4
	_check(oath3.guard_tier(1) == 2 and oath3.get_oath(g1) == 3 and oath3.get_oath(g_target) == 4
		and g1.hp == g1.max_hp - 3 and g_target.hp == g_target.max_hp - 4,
		"arrow guard share: 7 dmg -> coverer 3 / target 4, both gain oath 3/4; shooter lifesteal none")
	# 鹰眼对箭生效：CH_014 SKL_033，目标 hp<50% -> +40%
	var sim4 := _sim(4, ["hunt", "arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	arr4.ranger_atk_pct = 0.0
	var eagle := _char("CH_014", 0, 0, 0, "", 1)
	var low := _dummy("LOW", 1, 3, 0, 100, 0, 0)
	low.hp = 49
	_add(sim4, [eagle, low])
	sim4.start_battle()
	# compute 16；箭 16*0.5=8；modify_basic 鹰眼 +40% -> round(8*1.4)=11
	var de := sim4.shoot_arrow(eagle, low, 0.5, 1.0)
	_check(de == 11 and low.hp == 38, "arrow eagle eye: 8 * 1.4 = 11 (hp 49->38)")
	low.hp = 100
	low.max_hp = 100
	# 目标满血不触发：8
	_check(sim4.shoot_arrow(eagle, low, 0.5, 1.0) == 8, "arrow eagle eye: hp>=50% no bonus -> 8")
	# 猎印：箭打中活着的目标要标记；下一箭 +10%；击杀时不标
	var sim5 := _sim(5, ["human", "arrow"])
	var arr5: ArrowRules = _rule(sim5, "arrow")
	arr5.ranger_atk_pct = 0.0
	var hunter := _char("CH_040", 0, 0, 0, "", 1)
	var mark_t := _dummy("M", 1, 3, 0, 100, 0, 0)
	_add(sim5, [hunter, mark_t])
	sim5.start_battle()
	var d1 := sim5.shoot_arrow(hunter, mark_t, 0.5, 1.0)  # 16*0.5=8
	var d2 := sim5.shoot_arrow(hunter, mark_t, 0.5, 1.0)  # 8 * 1.1 = round 8.8 = 9
	_check(d1 == 8 and d2 == 9 and mark_t.hp == 100 - 8 - 9,
		"arrow hunt mark: CH_040 arrow 8 marks, next arrow 8*1.1=9 (hp 83)")
	var hm5: HumanRules = _rule(sim5, "human")
	var dead_t := _dummy("DEAD", 1, 3, 1, 5, 0, 0)
	_add(sim5, [dead_t])
	dead_t.hp = 5
	hm5._hunt_marks.clear()
	sim5.shoot_arrow(hunter, dead_t, 1.0, 1.0)  # 16 kills 5hp
	_check(not dead_t.is_alive() and not hm5._hunt_marks.has(dead_t),
		"arrow hunt mark: killing arrow does not mark dead target")
	# 穿甲弹：CH_025 SKL_045，目标防御 8 -> 乘 18/16.4
	var sim6 := _sim(6, ["arrow"])
	var arr6: ArrowRules = _rule(sim6, "arrow")
	arr6.ranger_atk_pct = 0.0
	var musket := _char("CH_025", 0, 0, 0, "", 1)
	var armored := _dummy("ARM", 1, 3, 0, 100, 0, 8)
	_add(sim6, [musket, armored])
	sim6.start_battle()
	# compute：20 * 10/(8+10)=11.11 -> 11；箭 50% -> round(11*0.5)=6；
	# 穿甲 modify_basic：6 * (10+8)/(10+8*0.8)=6*18/16.4=6.585 -> round 7
	var dp := sim6.shoot_arrow(musket, armored, 0.5, 1.0)
	_check(dp == 7 and armored.hp == 93, "arrow pierce 20%%: 11->arrow 6 -> *18/16.4=6.585->7 (hp 93)")
	# 普攻穿甲也生效：compute 11 -> modify *18/16.4=12.07->12
	sim6._attack(musket, armored)
	_check(armored.hp == 81, "basic pierce 20%%: 11 * 18/16.4 = 12.07 -> 12 (hp 93->81)")
	# 月影刺客带游侠转：箭不改月印状态也不加伤；正常普攻第一下 +0%，第二下 +15%
	var sim7 := _sim(7, ["equip", "hunt", "arrow"])
	var arr7: ArrowRules = _rule(sim7, "arrow")
	arr7.ranger_atk_pct = 0.0
	var moon := _char("CH_022", 0, 0, 0, "", 1, ["EQP_064"])
	var mt := _dummy("MT", 1, 3, 0, 200, 0, 0)
	_add(sim7, [moon, mt])
	sim7.start_battle()
	# 箭：20*0.5=10（无月印加伤）
	var dm := sim7.shoot_arrow(moon, mt, 0.5, 1.0)
	# 第一次普攻：未连续 -> pct 0 -> 20
	sim7._attack(moon, mt)
	# 第二次普攻：连续 +15% -> round(20*1.15)=23
	sim7._attack(moon, mt)
	_check(dm == 10 and mt.hp == 200 - 10 - 20 - 23,
		"moon mark + ranger trans: arrow 10 no moon state; next basics 20 then 23 (hp 147)")
	# 扑杀：箭不消耗落地翻倍也不加伤；之后普攻翻倍
	var sim8 := _sim(8, ["hunt", "arrow"])
	var arr8: ArrowRules = _rule(sim8, "arrow")
	arr8.ranger_atk_pct = 0.0
	var pounce := _char("CH_031", 0, 0, 0, "SKL_035", 1)
	var pt := _dummy("PT", 1, 3, 0, 200, 0, 0)
	_add(sim8, [pounce, pt])
	sim8.start_battle()
	var hunt8: HuntRules = _rule(sim8, "hunt")
	# 落地的第一下箭不影响扑杀状态：26*0.5=13
	var dpon := sim8.shoot_arrow(pounce, pt, 0.5, 1.0)
	var pounce_still := hunt8.pounce_ready(pounce)
	sim8._attack(pounce, pt)  # 26*2=52
	_check(dpon == 13 and pounce_still and pt.hp == 200 - 13 - 52,
		"pounce arrow: 26*0.5=13, pounce still ready, next basic 26*2=52 (hp 135)")
	# 刺客落地必暴击不被箭吃掉
	var sim9 := _sim(9, ["hunt", "arrow"])
	var arr9: ArrowRules = _rule(sim9, "arrow")
	arr9.ranger_atk_pct = 0.0
	var hunt9: HuntRules = _rule(sim9, "hunt")
	hunt9.assassin_atk_pct = 0.0
	hunt9.assassin_crit_add = 0.0
	hunt9.air_ticks = 0
	var a1 := _char("CH_004", 0, 0, 0, "", 1)
	var a2 := _char("CH_046", 0, 1, 0, "", 1)
	var t9 := _dummy("T9", 1, 5, 0, 200, 0, 0)
	_add(sim9, [a1, a2, t9])
	sim9.start_battle()
	a1.atk_cd = 100.0
	a2.atk_cd = 100.0
	t9.atk_cd = 100.0
	# 第 1 步触发开战跳后排 -> _first_crit[a1]=true；a1 位置被跳到 t9 旁（冷却压住避免同 tick 自动出手）
	sim9.step()
	var jumped_far := a1.jump_seq > 0
	var d_ar := sim9.shoot_arrow(a1, t9, 0.5, 1.0)  # 18*0.5=9 不暴击
	var first_crit_still := hunt9.has_first_crit(a1)
	sim9._attack(a1, t9)  # 落地首击必暴击：18*1.5=27
	_check(jumped_far and d_ar == 9 and first_crit_still and t9.hp == 200 - 9 - 27,
		"assassin landing crit: arrow 9 does not consume first crit; next basic crit 18*1.5=27 (hp 164)")


# ---------------------------------------------------------------------------
func _test_dodge() -> void:
	# 几率 0 不消耗随机数：无精灵规则 vs 目标非精灵，rng state 相同（都只消耗 1 次暴击 randf）
	var simA := _sim(5, ["arrow"])
	var arrA: ArrowRules = _rule(simA, "arrow")
	var atA := _dummy("A", 0, 0, 0, 100, 10, 0)
	var tgA := _dummy("T", 1, 1, 0, 1000, 0, 0)
	_add(simA, [atA, tgA])
	simA.start_battle()
	var simB := _sim(5, [])
	var atB := _dummy("A", 0, 0, 0, 100, 10, 0)
	var tgB := _dummy("T", 1, 1, 0, 1000, 0, 0)
	_add(simB, [atB, tgB])
	simB.start_battle()
	simA._attack(atA, tgA)
	simB._attack(atB, tgB)
	_check(simA.rng.state == simB.rng.state,
		"dodge: chance 0 consumes no extra rng (state equals no-rule sim after attack)")
	# 几率 >0 才消耗随机数：目标精灵 tier1 概率 0.1；改 0 用 force_elf_tier=0
	var simC := _sim(6, ["arrow"])
	var arrC: ArrowRules = _rule(simC, "arrow")
	arrC.elf_dodge_tier1 = 1.0
	var atC := _dummy("A", 0, 0, 0, 100, 10, 0)
	var el1 := _char("CH_002", 1, 1, 0, "", 1)
	var el2 := _char("CH_020", 1, 1, 1, "", 1)
	el1.max_hp = 1000
	el1.hp = 1000
	_add(simC, [atC, el1, el2])
	simC.start_battle()
	arrC.elf_dodge_tier1 = 1.0
	simC._attack(atC, el1)
	# 闪避必定成功，只消耗闪避那一次 randf（不触发 compute_basic_damage）
	var ref := RandomNumberGenerator.new()
	ref.seed = 6
	ref.randf()
	_check(el1.hp == 1000 and simC.rng.state == ref.state, "dodge: chance>0 consumes exactly 1 rng roll on dodge")
	# 闪避后：发 on_dodge、调 after_attack_dodged、attack_seq+1；mana 照常；不附诅咒/猎印/斩杀/耗魂火
	var simD := _sim(7, ["equip", "human", "curse", "hunt", "arrow"])
	var arrD: ArrowRules = _rule(simD, "arrow")
	arrD.elf_dodge_tier1 = 1.0
	# 攻击者：暗精灵咒师(术士) 技能改成猎印 -> 同时满足术士羁绊附诅咒 + 猎手技能
	var attacker := _char("CH_008", 0, 0, 0, "SKL_015", 1, ["EQP_017", "EQP_049"])
	attacker.atk = 10
	attacker.max_mana = 100
	attacker.mana = 0
	var warlock2 := _char("CH_016", 0, 1, 0, "", 1)
	var elf_t := _char("CH_002", 1, 2, 0, "", 1)
	elf_t.hp = 1
	elf_t.max_hp = 80
	elf_t.max_mana = 100
	elf_t.mana = 0
	var elf_t2 := _char("CH_020", 1, 2, 1, "", 1)
	var probe := ProbeRule.new()
	var rec := EventRec.new()
	simD.rules.append(probe)
	simD.event_sink = Callable(rec, "on_event")
	_add(simD, [attacker, warlock2, elf_t, elf_t2])
	simD.start_battle()
	arrD.elf_dodge_tier1 = 1.0
	simD.ashes[0] = 5
	simD._attack(attacker, elf_t)
	var hr: HumanRules = _rule(simD, "human")
	var cr: CurseRules = _rule(simD, "curse")
	_check(attacker.attack_seq == 1 and attacker.mana == 10 and elf_t.mana == 5,
		"dodge: attack_seq+1, both sides still gain mana (10 / 5)")
	_check(probe.dodged_calls == 1 and probe.dodge_targets.has(elf_t) and _has_event(rec, "on_dodge")
		and not _has_event(rec, "on_attack"),
		"dodge: emits on_dodge, calls after_attack_dodged, does not emit on_attack")
	_check(elf_t.hp == 1 and not hr._hunt_marks.has(elf_t) and cr.get_curse(elf_t) == 0
		and int(simD.ashes[0]) == 5,
		"dodge: no curse, no hunt mark, no execute (hp1 alive), no soul fire spent (ashes 5)")
	# 技能不闪避：取消强制闪避后 deal_skill_damage 10 击杀 1 血目标
	arrD.elf_dodge_tier1 = 0.0
	arrD.elf_dodge_tier2 = 0.0
	simD.rules.erase(probe)
	simD.deal_skill_damage(attacker, elf_t, 10, false)
	_check(not elf_t.is_alive() and elf_t.hp == 0, "dodge: skills do not dodge (10 kills 1hp target)")
	# 重新造一个满血精灵堆测试箭/诅咒/反击不闪避
	var simE := _sim(8, ["arrow"])
	var arrE: ArrowRules = _rule(simE, "arrow")
	arrE.ranger_atk_pct = 0.0
	arrE.elf_dodge_tier1 = 1.0
	arrE.elf_dodge_tier2 = 1.0
	var shE := _dummy("SH", 0, 0, 0, 100, 10, 0)
	var eE1 := _char("CH_002", 1, 1, 0, "", 1)
	var eE2 := _char("CH_020", 1, 1, 1, "", 1)
	eE1.max_hp = 1000
	eE1.hp = 1000
	eE1.defense = 0
	_add(simE, [shE, eE1, eE2])
	simE.start_battle()
	arrE.elf_dodge_tier1 = 1.0
	arrE.elf_dodge_tier2 = 1.0
	simE.shoot_arrow(shE, eE1, 1.0, 1.0)  # 10 伤害（不被闪避）
	_check(eE1.hp == 990, "dodge: arrows cannot be dodged (hp 1000->990)")
	simE.deal_curse_damage(shE, eE1, 10)
	_check(eE1.hp == 980, "dodge: curse damage cannot be dodged (hp 990->980)")
	simE.deal_reflect_damage(shE, eE1, 10)
	_check(eE1.hp == 970, "dodge: reflect/counter damage cannot be dodged (hp 980->970)")
	# 普攻打 100% 闪避目标：掉血 0
	var hp_before := eE1.hp
	simE._attack(shE, eE1)
	_check(eE1.hp == hp_before, "dodge: normal basic attack fully dodged (hp unchanged)")


func _has_event(rec: EventRec, name: String) -> bool:
	for e: Dictionary in rec.events:
		if str(e.get("event", "")) == name:
			return true
	return false


# ---------------------------------------------------------------------------
func _test_extra_attack() -> void:
	# 连弩：每第 4 次普攻请求多打 1 下；第 4 次打出 2 下（第 3 次后累计 5 次）
	var sim := _sim(1, ["equip", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var u := _dummy("U", 0, 0, 0, 100, 10, 0)
	u.atk_speed = 10.0
	u.max_mana = 100
	u.mana = 0
	u.equips.append("EQP_062")
	var tg := _dummy("T", 1, 1, 0, 1000, 0, 0)
	tg.max_mana = 100
	_add(sim, [u, tg])
	sim.start_battle()
	var equip_r: EquipRules = _rule(sim, "equip")
	# 连弩继承长矛属性：攻击 +3 -> 13，攻速 +5%；开战后攻击 13
	_check(u.atk == 13 and _near(u.atk_speed, 10.0 * 100.0 / 105.0),
		"EQP_062 stats: 长矛底材 atk+3 (10->13), atk_speed +5%% (10/1.05)")
	for i: int in 3:
		sim._attack(u, tg)
	_check(u.attack_seq == 3 and tg.hp == 1000 - 3 * 13 and equip_r.crossbow_count(u) == 3,
		"连弩: first 3 attacks no extra (seq=3, dmg 39)")
	sim._attack(u, tg)
	# 第 4 次普攻 + 多打 1 下 = 2 次 13 = 26；总 seq=5，累伤 65；多打那一下不计入连弩计数 -> 4
	_check(u.attack_seq == 5 and tg.hp == 1000 - 65 and equip_r.crossbow_count(u) == 4,
		"连弩: 4th attack triggers one extra (seq 5, damage 39+26=65, count 4 excl extra)")
	# 蓝耗：每次完整普攻（含多打）双方回法力 +10/+5：5 次 -> u.mana 50, tg.mana 25
	_check(u.mana == 50 and tg.mana == 25, "连弩 extra is full basic: mana gained twice on 4th (50/25)")
	for _i: int in 3:
		sim._attack(u, tg)
	_check(u.attack_seq == 8, "连弩: normal attacks 5-7 no extra (seq 8)")
	sim._attack(u, tg)
	_check(u.attack_seq == 10 and tg.hp == 1000 - 10 * 13,
		"连弩: 8th normal attack triggers the second extra (seq 10)")
	# 连弩 + 万箭弓同时带：计数共用，不叠加（1 次攻击计数只 +1）
	var sim2 := _sim(2, ["equip", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var u2 := _dummy("U2", 0, 0, 0, 100, 10, 0)
	u2.equips.append("EQP_062")
	u2.equips.append("EQP_063")
	var tg2 := _dummy("T2", 1, 1, 0, 100000, 0, 0)
	_add(sim2, [u2, tg2])
	sim2.start_battle()
	var eq2: EquipRules = _rule(sim2, "equip")
	sim2._attack(u2, tg2)
	_check(eq2.crossbow_count(u2) == 1, "连弩+万箭弓: shared counter increments once per attack (1 not 2)")
	# 精灵 4 档：8 层前每次 +1 层攻速 4%；满 8 层后每第 3 次普攻请求多打 1 下
	var sim3 := _sim(3, ["arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.ranger_atk_pct = 0.0
	var e1 := _char("CH_002", 0, 0, 0, "", 1)
	e1.skill_id = ""
	var e2 := _char("CH_020", 0, 1, 0, "", 1)
	var e3 := _char("CH_022", 0, 2, 0, "", 1)
	var e4 := _char("CH_024", 0, 3, 0, "", 1)
	var dummy := _dummy("T3", 1, 1, 0, 100000, 0, 0)
	_add(sim3, [e1, e2, e3, e4, dummy])
	sim3.start_battle()
	# 4 精灵 -> tier2；e1 基础攻速 10
	e1.atk_speed = 10.0
	for i: int in 8:
		sim3._attack(e1, dummy)
	# 8 层后倍率 1+0.04*8=1.32；区间 = 10/1.32 = 7.5758
	_check(arr3.elf_stacks(e1) == 8 and _near(e1.atk_speed, 10.0 / 1.32),
		"elf 4-tier: 8 attacks -> 8 stacks, speed factor 1/(1+0.04*8)=1/1.32 (7.5758)")
	_check(e1.attack_seq == 8, "elf 4-tier: no extra during first 8 attacks")
	# 满层后第 1、2 次无多打；第 3 次多打 1 下
	sim3._attack(e1, dummy)
	sim3._attack(e1, dummy)
	_check(e1.attack_seq == 10, "elf 4-tier: maxed attack 1-2 no extra")
	sim3._attack(e1, dummy)
	# 第 3 次正常普攻 + 多打 1 下 = 2 次（多打不计入 4 档计数）
	_check(e1.attack_seq == 12, "elf 4-tier: 3rd attack after max triggers one extra (seq 12)")
	# 8 层攻速上限：再多攻击层数仍 8，倍率 1.32
	for _i: int in 2:
		sim3._attack(e1, dummy)
	_check(e1.attack_seq == 14, "elf 4-tier: extra not counted, next 2 normal attacks no extra (seq 14)")
	sim3._attack(e1, dummy)
	_check(e1.attack_seq == 16, "elf 4-tier: 3rd normal attack triggers again (seq 16)")
	_check(arr3.elf_stacks(e1) == 8 and _near(e1.atk_speed, 10.0 / 1.32),
		"elf stacks cap at 8; speed stays 10/1.32")
	# 连弩与精灵 4 档同时到点只打 1 下；各自计数照常前进
	var sim4 := _sim(4, ["equip", "arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	arr4.ranger_atk_pct = 0.0
	var ee1 := _char("CH_002", 0, 0, 0, "", 1)
	ee1.skill_id = ""
	ee1.equips.append("EQP_062")
	var ee2 := _char("CH_020", 0, 1, 0, "", 1)
	var ee3 := _char("CH_022", 0, 2, 0, "", 1)
	var ee4 := _char("CH_024", 0, 3, 0, "", 1)
	var td4 := _dummy("T4", 1, 1, 0, 100000, 0, 0)
	_add(sim4, [ee1, ee2, ee3, ee4, td4])
	sim4.start_battle()
	var eq4: EquipRules = _rule(sim4, "equip")
	# 准备到同时触发点：精灵已 8 层且计数 2（下一次是第 3），连弩计数 3（下一次是第 4）
	ee1.atk_speed = 10.0
	for _i: int in 8:
		sim4._attack(ee1, td4)
	# 此时连弩计数 8 (8%4=0 在第 8 次触发过多打? 第 8 次同时触发连弩 + 精灵尚未满层不触发精灵)
	# 另组更简单：直接设内部状态
	arr4._elf_stacks[ee1] = 8
	arr4._elf_tier2_counts[ee1] = 2
	eq4._crossbow_counts[ee1] = 3
	eq4._sword_stacks.clear()
	eq4._sword_applied.clear()
	eq4._bracer_stacks.clear()
	eq4._bracer_factors.clear()
	var seq4_before := ee1.attack_seq
	sim4._attack(ee1, td4)
	_check(ee1.attack_seq == seq4_before + 2,
		"连弩+精灵4档 both due: only one extra (seq +2)")
	# 各自只数正常普攻：精灵 2->3，连弩 3->4；多打那一下不计
	_check(arr4.elf_extra_count(ee1) == 3 and eq4.crossbow_count(ee1) == 4,
		"both due: counters only count normal attacks (elf 3, crossbow 4)")
	# 多打的那一下期间新请求一律丢弃（AlwaysExtraRule 每次攻击都请求 -> 只多打 1 下，不无限）
	var sim5 := _sim(5, ["arrow"])
	var arr5: ArrowRules = _rule(sim5, "arrow")
	arr5.ranger_atk_pct = 0.0
	var u5 := _dummy("U5", 0, 0, 0, 100, 10, 0)
	var t5 := _dummy("T5", 1, 1, 0, 100000, 0, 0)
	var always := AlwaysExtraRule.new()
	sim5.rules.append(always)
	_add(sim5, [u5, t5])
	sim5.start_battle()
	sim5._attack(u5, t5)
	_check(always.calls == 2 and u5.attack_seq == 2 and 100000 - t5.hp == 20,
		"extra attack: only 1 extra per normal attack (on_attack calls 2, seq 2, dmg 20)")
	# 目标死了换人；没人就作废
	var sim6 := _sim(6, ["arrow"])
	var arr6: ArrowRules = _rule(sim6, "arrow")
	arr6.ranger_atk_pct = 0.0
	var u6 := _dummy("U6", 0, 0, 0, 100, 10, 0)
	u6.attack_range = 3
	var victim := _dummy("V", 1, 1, 0, 5, 0, 0)
	var other := _dummy("O", 1, 2, 0, 100, 0, 0)
	var always6 := AlwaysExtraRule.new()
	sim6.rules.append(always6)
	_add(sim6, [u6, victim, other])
	sim6.start_battle()
	sim6._attack(u6, victim)
	# 第 1 下打死 victim（5），请求多打；重选目标选 other 再打 10 -> other 90
	_check(not victim.is_alive() and other.hp == 90 and u6.attack_seq == 2,
		"extra attack retargets: victim dead, extra hits other for 10 (hp 90, seq2)")
	# 只有一个目标且已死：待办作废，不多打
	var sim7 := _sim(7, ["arrow"])
	var arr7: ArrowRules = _rule(sim7, "arrow")
	arr7.ranger_atk_pct = 0.0
	var u7 := _dummy("U7", 0, 0, 0, 100, 10, 0)
	var sole := _dummy("S", 1, 1, 0, 5, 0, 0)
	var always7 := AlwaysExtraRule.new()
	sim7.rules.append(always7)
	_add(sim7, [u7, sole])
	sim7.start_battle()
	sim7._attack(u7, sole)
	_check(not sole.is_alive() and u7.attack_seq == 1 and always7.calls == 1,
		"extra attack discarded: no target after kill (seq stays 1)")
	# 和猎王之牙同带正常结束
	var sim8 := _sim(8, ["equip", "human", "hunt", "arrow"])
	var arr8: ArrowRules = _rule(sim8, "arrow")
	arr8.ranger_atk_pct = 0.0
	var fang := _char("CH_004", 0, 2, 0, "", 1, ["EQP_052", "EQP_062"])
	var prey := _dummy("P", 1, 3, 0, 8, 0, 0)
	var fang2 := _char("CH_046", 0, 2, 1, "", 1)
	var prey2 := _dummy("P2", 1, 4, 1, 30, 0, 0)
	_add(sim8, [fang, fang2, prey, prey2])
	sim8.start_battle()
	var guard := 0
	while not sim8.is_over() and guard < 300:
		sim8.step()
		guard += 1
	_check(sim8.is_over() and guard < 300 and sim8.tick <= BattleSim.MAX_TICKS,
		"extra attack + 猎王之牙: battle ends normally within %d ticks" % sim8.tick)


# ---------------------------------------------------------------------------
func _test_skills() -> void:
	_test_lianzhu()
	_test_yushi()
	_test_changen()
	_test_fengyu()
	_test_chuanjia()
	_test_cuiyu()


func _test_lianzhu() -> void:
	# 每第 2 次普攻，额外 1/2/4 支（按星级）各 50%，优先不射当前目标、不重复
	for star: int in [1, 2, 3]:
		var sim := _sim(100 + star, ["arrow"])
		var arr: ArrowRules = _rule(sim, "arrow")
		arr.force_ranger_tier = 0
		var hero := _char("CH_002", 0, 0, 0, "SKL_041", star)
		var cur := _dummy("CUR", 1, 1, 0, 100000, 0, 0)
		var o1 := _dummy("O1", 1, 2, 0, 100000, 0, 0)
		var o2 := _dummy("O2", 1, 3, 0, 100000, 0, 0)
		var o3 := _dummy("O3", 1, 4, 0, 100000, 0, 0)
		_add(sim, [hero, cur, o1, o2, o3])
		sim.start_battle()
		# 第 1 次普攻不触发连珠：只有普攻 14
		sim._attack(hero, cur)
		_check(cur.hp == 100000 - 14 and o1.hp == 100000,
			"连珠 %d★: 1st attack no extra (cur -14)" % star)
		# 第 2 次普攻触发 n 支，每支 14*0.5=7；优先不射当前目标 -> cur 不再掉 连珠 伤害
		sim._attack(hero, cur)
		var n := [1, 2, 4][star - 1] as int
		var total_extra := 0
		var current_extra := 0
		for e: BattleUnit in [o1, o2, o3]:
			var d := 100000 - e.hp
			total_extra += d / 7
		current_extra = (100000 - cur.hp - 28) / 7
		_check(total_extra == n and current_extra == 0,
			"连珠 %d★: 2nd attack shoots %d arrows (7 each) to non-current targets" % [star, n])
	# 没有羁绊也照样射（强制游侠 0 档、且无精灵；上面已覆盖）
	# 本人算游侠且本方在攒箭时每支攒 1 支箭：3★ 连珠 4 支 + 普攻 1 = +5 支
	var sim2 := _sim(120, ["arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var h2 := _char("CH_002", 0, 0, 0, "SKL_041", 3)
	var other2 := _char("CH_014", 0, 0, 1, "", 1)
	var foe2 := _dummy("F", 1, 3, 0, 100000, 0, 0)
	var foe3 := _dummy("F2", 1, 4, 0, 100000, 0, 0)
	_add(sim2, [h2, other2, foe2, foe3])
	sim2.start_battle()
	sim2._attack(h2, foe2)
	_check(arr2.arrow_count(0) == 1, "连珠: 1st attack accumulates 1 (ranger 2-tier)")
	sim2._attack(h2, foe2)
	_check(arr2.arrow_count(0) == 6,
		"连珠 3★ accumulate: first 1 + second (1 base + 4 arrows) = 6 (<10 no volley)")
	# 攒箭但本人不是游侠（CH_002 游侠转? 用非游侠技能改 SKL_041）：连珠照样射但不攒箭
	var sim3 := _sim(130, ["arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.ranger_atk_pct = 0.0
	arr3.force_ranger_tier = 1
	var non_r := _char("CH_001", 0, 0, 0, "SKL_041", 3)
	var ally_r := _char("CH_014", 0, 0, 1, "", 1)
	var ally_r2 := _char("CH_040", 0, 0, 2, "", 1)
	var tf := _dummy("F", 1, 3, 0, 100000, 0, 0)
	var tf2 := _dummy("F2", 1, 4, 0, 100000, 0, 0)
	_add(sim3, [non_r, ally_r, ally_r2, tf, tf2])
	sim3.start_battle()
	sim3._attack(non_r, tf)
	sim3._attack(non_r, tf)
	_check(tf.hp < 100000 and tf2.hp < 100000 and arr3.arrow_count(0) == 0,
		"连珠 non-ranger: still shoots arrows, but does not accumulate myself (count 0)")


func _test_yushi() -> void:
	# 倒下时向 3 名敌人各射 1 箭 100%（完整普攻伤害）
	var sim := _sim(140, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.force_ranger_tier = 0
	var archer := _char("CH_051", 0, 0, 0, "SKL_042", 1)
	archer.lifesteal = 0.5
	var e1 := _dummy("E1", 1, 3, 0, 200, 0, 0)
	var e2 := _dummy("E2", 1, 3, 1, 200, 0, 0)
	var e3 := _dummy("E3", 1, 3, 2, 200, 0, 0)
	_add(sim, [archer, e1, e2, e3])
	sim.start_battle()
	# 直接让骷髅弓手倒下（真实走死亡流程）
	sim.deal_damage(null, archer, 999)
	# CH_051 攻 15，防御 0，每箭 15，3 个敌人各 -15；射手死不能吸血
	_check(not archer.is_alive() and archer.hp == 0 and e1.hp == 185 and e2.hp == 185 and e3.hp == 185,
		"余矢: on death 3 arrows 100% (15 each) to 3 enemies; dead shooter no lifesteal")
	# 敌人少于 3：重复选（1 个敌人 -> 3 箭都打它 = 45）
	var sim2 := _sim(141, ["arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.force_ranger_tier = 0
	var archer2 := _char("CH_051", 0, 0, 0, "SKL_042", 1)
	var solo := _dummy("S", 1, 3, 0, 200, 0, 0)
	_add(sim2, [archer2, solo])
	sim2.start_battle()
	sim2.deal_damage(null, archer2, 999)
	_check(solo.hp == 155, "余矢: 1 enemy takes all 3 arrows = 45 (hp 155)")
	# 亡灵复生后再次倒下再触发：CH_051 + CH_010 两亡灵 -> 1 次复生
	var sim3 := _sim(142, ["undead", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.force_ranger_tier = 0
	var sk := _char("CH_051", 0, 0, 0, "SKL_042", 1)
	var sk2 := _char("CH_010", 0, 1, 0, "", 1)
	var t3 := _dummy("T3", 1, 3, 0, 200, 0, 0)
	_add(sim3, [sk, sk2, t3])
	sim3.start_battle()
	sim3.deal_damage(null, sk, 999)
	# 只有一个敌人：3 箭都打在 t3 = 15*3=45 -> 200-45=155
	_check(t3.hp == 155 and sim3.pending_revive_count() == 1,
		"余矢+revive: first death 3 arrows all hit sole foe 45 dmg (200->155), revive queued (1)")
	# 推进到复生（delay 30 ticks）
	for _i: int in 30:
		sim3.step()
	_check(sk.is_alive(), "余矢+revive: undead revived after 30 ticks")
	# 复生后再次真正倒下 -> 再射 3 箭 45 -> t3 hp -45
	var hp_before := t3.hp
	sim3.deal_damage(null, sk, 999999)
	_check(t3.hp == hp_before - 45, "余矢: triggers again after revive and second death (-45)")


func _test_changen() -> void:
	# 普攻打中：攻速 -20% 3 秒，刷新不叠加，多名守卫不叠加
	var sim := _sim(150, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var guard := _char("CH_050", 0, 0, 0, "SKL_043", 1)
	var guard2 := _char("CH_050", 0, 0, 1, "SKL_043", 1)
	var target := _dummy("T", 1, 1, 0, 100000, 0, 0)
	target.atk_speed = 10.0
	target.attack_range = 1
	# 给目标装备守卫? 不需要
	_add(sim, [guard, guard2, target])
	sim.start_battle()
	target.atk_speed = 10.0
	sim._attack(guard, target)
	# 攻速 -20% -> 区间倍率 1/0.8=1.25 -> 10*1.25=12.5
	_check(_near(target.atk_speed, 12.5) and arr.root_until(target) < 0,
		"缠根 hit: target attack speed -20%% -> interval 10/0.8=12.5")
	# 再打刷新不叠加（仍 12.5）；多名守卫也不叠加
	sim._attack(guard2, target)
	_check(_near(target.atk_speed, 12.5), "缠根 hit: second guard refresh, no stack (still 12.5)")
	# 3 秒 = 30 tick 后恢复：到期 tick=30；tick=30 仍慢，tick=31 恢复 10
	var t0 := sim.tick
	var until := t0 + 30
	sim.tick = until
	arr.on_tick(sim)
	var still_slow := _near(target.atk_speed, 12.5)
	sim.tick = until + 1
	arr.on_tick(sim)
	_check(still_slow and _near(target.atk_speed, 10.0), "缠根 hit: expires after 3s=30 ticks -> speed 10")
	# 跳跃落地缠住：四种跳跃都触发；星级 1/1.5/2 秒 = 10/15/20 ticks；多名取最长；守卫要活着；再次跳刷新
	_test_root_jump()


func _test_root_jump() -> void:
	# 1) 开战跳后排（刺客 2 档）
	var sim := _sim(151, ["hunt", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	var hunt_r: HuntRules = _rule(sim, "hunt")
	hunt_r.assassin_atk_pct = 0.0
	hunt_r.assassin_crit_add = 0.0
	var guard := _char("CH_050", 0, 3, 1, "SKL_043", 1)
	var aa := _char("CH_004", 1, 6, 0, "", 1)
	var ab := _char("CH_046", 1, 6, 1, "", 1)
	var dummy0 := _dummy("D", 0, 0, 1, 1000, 0, 0)
	_add(sim, [guard, dummy0, aa, ab])
	sim.start_battle()
	for _i: int in 6:
		sim.step()  # tick1 起跳，tick6 落地
	var jumped := aa.jump_seq > 0
	# 记录落地时 tick=6，1★ 1s=10 ticks -> until=16；blocks_action 在 tick<=16 有效
	_check(jumped and arr.root_until(aa) == 16 and arr.blocks_action(sim, aa),
		"缠根 jump dive: assassin lands tick6 -> root until 16 (1s=10 ticks), blocked")
	# 2) 猎靴 EQP_051：不是刺客也跳
	var sim2 := _sim(152, ["equip", "hunt", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	var hunt2: HuntRules = _rule(sim2, "hunt")
	var guard2 := _char("CH_050", 0, 3, 1, "SKL_043", 2)  # 2★ = 1.5s = 15 ticks
	var bootman := _char("CH_001", 1, 6, 0, "", 1, ["EQP_051"])
	var dummy2 := _dummy("D", 0, 0, 1, 1000, 0, 0)
	_add(sim2, [guard2, dummy2, bootman])
	sim2.start_battle()
	for _i: int in 6:
		sim2.step()
	_check(bootman.jump_seq > 0 and arr2.root_until(bootman) == 21 and arr2.blocks_action(sim2, bootman),
		"缠根 jump boots EQP_051: 2★ guard roots 1.5s=15 ticks -> until 21")
	# 3) 扑杀 SKL_035 跳跃：击杀后扑向血量最低敌人
	var sim3 := _sim(153, ["hunt", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	var guard3 := _char("CH_050", 0, 3, 1, "SKL_043", 3)  # 3★ = 2s = 20 ticks
	var pounce := _char("CH_031", 1, 6, 0, "SKL_035", 1)
	var victim := _dummy("V", 0, 1, 1, 5, 0, 0)
	var other := _dummy("O", 0, 0, 1, 1000, 0, 0)
	_add(sim3, [guard3, victim, other, pounce])
	sim3.start_battle()
	# 直接击杀 victim 触发 pounce 跳跃（position: CH_031 at (6,0)，目标在左侧，落到相邻格）
	sim3.deal_damage(pounce, victim, 999)
	var leap_ok := pounce.jump_seq > 0
	_check(leap_ok and arr3.root_until(pounce) == sim3.tick + 20 and arr3.blocks_action(sim3, pounce),
		"缠根 jump pounce SKL_035: 3★ guard roots 2s=20 ticks (tick %d)" % sim3.tick)
	# 4) 噩梦 SKL_036 跳跃：施法时跳到最低血敌人身边
	var sim4 := _sim(154, ["hunt", "arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	var guard4 := _char("CH_050", 0, 3, 1, "SKL_043", 1)
	var night := _char("CH_045", 1, 6, 0, "SKL_036", 1, [], 60)
	var foe4 := _dummy("F", 0, 0, 1, 1000, 0, 0)
	_add(sim4, [guard4, foe4, night])
	sim4.start_battle()
	sim4._resolve_cast(night)
	_check(night.jump_seq > 0 and arr4.root_until(night) == sim4.tick + 10 and arr4.blocks_action(sim4, night),
		"缠根 jump nightmare SKL_036: leaps and gets rooted 1s=10 ticks")
	# 多名守卫取最长（同一跳同时被 1★ 与 3★ 守卫看到 -> 20 ticks）
	var sim5 := _sim(155, ["arrow"])
	var arr5: ArrowRules = _rule(sim5, "arrow")
	var g1 := _char("CH_050", 0, 3, 0, "SKL_043", 1)
	var g3 := _char("CH_050", 0, 3, 2, "SKL_043", 3)
	var jumper := _char("CH_014", 1, 5, 0, "", 1)
	var d5 := _dummy("D5", 0, 0, 0, 1000, 0, 0)
	_add(sim5, [g1, g3, d5, jumper])
	sim5.start_battle()
	jumper.jump_seq += 1
	arr5.on_tick(sim5)
	_check(arr5.root_until(jumper) == sim5.tick + 20,
		"缠根 multiple guards: takes longest (3★ 20 ticks) not 10")
	# 再次跳跃刷新（延长）：已 root until t+20 的 jumper 再跳一次 -> +5 ticks? 当前 tick 推进后刷新
	sim5.tick = 5
	jumper.jump_seq += 1
	arr5.on_move(sim5, jumper)
	_check(arr5.root_until(jumper) == 25, "缠根 re-jump refreshes root until tick+20=25")
	# 本人（守卫）死了无效
	var sim6 := _sim(156, ["arrow"])
	var arr6: ArrowRules = _rule(sim6, "arrow")
	var dead_guard := _char("CH_050", 0, 3, 0, "SKL_043", 3)
	var jumper6 := _char("CH_014", 1, 5, 0, "", 1)
	var d6 := _dummy("D6", 0, 0, 0, 1000, 0, 0)
	_add(sim6, [dead_guard, d6, jumper6])
	sim6.start_battle()
	dead_guard.hp = 0
	jumper6.jump_seq += 1
	arr6.on_tick(sim6)
	_check(arr6.root_until(jumper6) < 0, "缠根 guard dead: no root applied")
	# 无敌方守卫时也不 root
	var arr7: ArrowRules = _rule(sim6, "arrow")
	dead_guard.hp = dead_guard.max_hp
	arr7._root_until.clear()
	jumper6.jump_seq += 1
	arr7.on_tick(sim6)
	_check(arr7._root_until.has(jumper6), "缠根 living guard root works")


func _test_fengyu() -> void:
	# 60 法力；最低 2 名存活队友（可含自己）各回 12% 最大生命 + 攻速 +25% 4 秒，治疗吃 cast_scale，攻速不打折
	var sim := _sim(160, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	var priest := _char("CH_024", 0, 0, 0, "SKL_044", 1, [], 60)
	priest.max_hp = 125
	priest.hp = 100
	var allyA := _dummy("A", 0, 1, 0, 100, 10, 0)
	allyA.atk_speed = 10.0
	allyA.hp = 30
	var allyB := _dummy("B", 0, 2, 0, 200, 10, 0)
	allyB.atk_speed = 10.0
	allyB.hp = 100
	var allyC := _dummy("C", 0, 3, 0, 100, 10, 0)
	allyC.atk_speed = 10.0
	allyC.hp = 60
	# 还有召唤物队友也能被治疗？选最低两名在友军中
	_add(sim, [priest, allyA, allyB, allyC])
	sim.start_battle()
	sim._resolve_cast(priest)
	# 比例：A .30, B .50, C .60, self .80 -> 最低 A/B
	# A: round(100*0.12)=12 -> 42; B: round(200*0.12)=24 -> 124
	# 攻速 +25% -> 区间 10/1.25=8；持续 4s=40 tick
	_check(allyA.hp == 42 and allyB.hp == 124 and allyC.hp == 60 and priest.hp == 100,
		"风愈: lowest 2 allies A/B healed 12%% max (30->42, 100->124), self/C untouched")
	_check(_near(allyA.atk_speed, 8.0) and _near(allyB.atk_speed, 8.0)
		and _near(allyC.atk_speed, 10.0) and _near(priest.atk_speed, 10.0),
		"风愈: A/B attack speed +25%% -> interval 10/1.25=8; others 10")
	# 刷新不叠加：再次施法（重入 _resolve_cast），攻速仍 8
	sim._resolve_cast(priest)
	_check(_near(allyA.atk_speed, 8.0), "风愈: refresh does not stack (still 8)")
	# 4 秒=40 tick 后恢复 10
	var until := sim.tick + 40
	sim.tick = until + 1
	arr.on_tick(sim)
	_check(_near(allyA.atk_speed, 10.0), "风愈: speed buff expires after 4s=40 ticks -> 10")
	# 连放 60%：治疗乘 0.6，攻速不打折
	var sim2 := _sim(161, ["arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	var priest2 := _char("CH_024", 0, 0, 0, "SKL_044", 1, [], 60)
	priest2.max_hp = 125
	priest2.hp = 100
	var a2 := _dummy("A", 0, 1, 0, 100, 10, 0)
	a2.atk_speed = 10.0
	a2.hp = 30
	a2.max_hp = 100
	var b2 := _dummy("B", 0, 2, 0, 200, 10, 0)
	b2.atk_speed = 10.0
	b2.hp = 100
	b2.max_hp = 200
	_add(sim2, [priest2, a2, b2])
	sim2.start_battle()
	# 使用 recast 路径：sim.recast(priest2, 0.6) 直接执行 on_cast 且 cast_scale=0.6
	sim2.recast(priest2, 0.6)
	# A: round(100*0.12*0.6)=round(7.2)=7 -> 37; B: round(200*0.12*0.6)=round(14.4)=14 -> 114
	# 攻速仍 +25% -> 8（不打折）
	_check(a2.hp == 37 and b2.hp == 114 and _near(a2.atk_speed, 8.0) and _near(b2.atk_speed, 8.0),
		"风愈 recast 60%%: heal 7/14, attack speed still 10/1.25=8 (not discounted)")
	# 可含自己：自己比例最低时被选中
	var sim3 := _sim(162, ["arrow"])
	var priest3 := _char("CH_024", 0, 0, 0, "SKL_044", 1, [], 60)
	priest3.max_hp = 125
	priest3.hp = 10  # .08 最低
	var big := _dummy("B", 0, 1, 0, 1000, 10, 0)
	big.hp = 900  # .9
	var mid := _dummy("C", 0, 2, 0, 100, 10, 0)
	mid.hp = 60  # .6
	_add(sim3, [priest3, big, mid])
	sim3.start_battle()
	sim3._resolve_cast(priest3)
	# self: round(125*0.12)=15 -> 25; mid: round(100*0.12)=12 -> 72
	_check(priest3.hp == 25 and mid.hp == 72 and big.hp == 900 and _near(priest3.atk_speed, 8.0),
		"风愈 can include self: 10+15=25, mid 60+12=72, big untouched, self speed 8")


func _test_chuanjia() -> void:
	# 已在箭测试里覆盖 20% 防御公式；这里确认 0 防御不变 & 不作用于技能
	var sim := _sim(170, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	var m := _char("CH_025", 0, 0, 0, "SKL_045", 1)
	var t0 := _dummy("T0", 1, 1, 0, 100, 0, 0)
	_add(sim, [m, t0])
	sim.start_battle()
	# 防御 0：乘 10/10=1 -> 普攻 20*10/10=20
	sim._attack(m, t0)
	_check(t0.hp == 80, "穿甲: defense 0 multiplier 1 -> basic 20")
	# 技能不受影响（默认 cast 2x = 40 无穿甲；这里直接 deal_skill_damage 20）
	sim.deal_skill_damage(m, t0, 20, false)
	_check(t0.hp == 60, "穿甲: only basic/arrow (skill 20 unchanged)")


func _test_cuiyu() -> void:
	# 翠羽令：立刻本方齐射，不消耗不清空攒箭；毒? 按普攻算；连放整轮 ×0.6；无 2 游侠无王冠只自己射 3 支
	var sim := _sim(180, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var c30 := _char("CH_030", 0, 0, 0, "SKL_046", 1, [], 100)
	var c02 := _char("CH_002", 0, 0, 1, "SKL_041", 1)
	var c14 := _char("CH_014", 0, 0, 2, "", 1)
	var c40 := _char("CH_040", 0, 0, 3, "", 1)
	var boss := _dummy("BOSS", 1, 4, 0, 100000, 0, 0)
	var rec := EventRec.new()
	sim.event_sink = Callable(rec, "on_event")
	_add(sim, [c30, c02, c14, c40, boss])
	sim.start_battle()
	arr._arrows[0] = 7
	sim._resolve_cast(c30)
	# 4 游侠 -> 4 档（tier2）：每人 5 支，共 20 支；攻击 22/14/16/16，50% => 11/7/8/8
	# 每个射手 5 支全部打 boss：5*(11+7+8+8)=5*34=170
	_check(arr.arrow_count(0) == 7 and arr.volley_count(0) == 1 and 100000 - boss.hp == 170,
		"翠羽令: 4 rangers volley 5 arrows each at 50% (5*(11+7+8+8)=170), keeps 7 arrows")
	# 连放 60%：sim.recast(c30,0.6) -> 整轮箭 ×0.6；每支 round(base*0.5*0.6): 22->6.6->7,14->4.2->4,16->4.8->5,16->5
	# 每射手 5 支：35+20+25+25=105；累计 275；箭数仍 7
	sim.recast(c30, 0.6)
	_check(100000 - boss.hp == 275 and arr.arrow_count(0) == 7,
		"翠羽令 recast 60%%: whole volley x0.6 => 105 more (total 275), arrows still 7")
	# 没有 2 游侠也没有王冠：只有自己射 3 支（即使队友在场）
	var sim2 := _sim(181, ["arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var solo30 := _char("CH_030", 0, 0, 0, "SKL_046", 1, [], 100)
	var knight := _char("CH_001", 0, 0, 1, "", 1)
	var boss2 := _dummy("BOSS2", 1, 4, 0, 100000, 0, 0)
	_add(sim2, [solo30, knight, boss2])
	sim2.start_battle()
	arr2._arrows[0] = 0
	sim2._resolve_cast(solo30)
	# solo30 攻 22，每支 50%=11，3 支=33
	_check(100000 - boss2.hp == 33 and arr2.arrow_count(0) == 0 and arr2.volley_count(0) == 1,
		"翠羽令 no 2-ranger/crown: only self 3 arrows 50% (11*3=33), no arrow count change")
	# 不吃技能伤害加成/技能暴击：给携带者 skill_amp=2.0 仍按普攻 22 算
	var sim3 := _sim(182, ["arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.ranger_atk_pct = 0.0
	var c3 := _char("CH_030", 0, 0, 0, "SKL_046", 1, [], 100)
	c3.skill_amp = 2.0
	var boss3 := _dummy("BOSS3", 1, 4, 0, 100000, 0, 0)
	_add(sim3, [c3, boss3])
	sim3.start_battle()
	sim3._resolve_cast(c3)
	# 仍 3 支 * round(22*0.5)=11 -> 33（若吃 skill_amp 会 66）
	_check(100000 - boss3.hp == 33, "翠羽令 ignores skill_amp (still 33, not 66)")
	# 按普攻算：暴击钩子生效（crit_chance=1）
	var sim4 := _sim(183, ["arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	arr4.ranger_atk_pct = 0.0
	var c4 := _char("CH_030", 0, 0, 0, "SKL_046", 1, [], 100)
	c4.crit_chance = 1.0
	var boss4 := _dummy("BOSS4", 1, 4, 0, 100000, 0, 0)
	_add(sim4, [c4, boss4])
	sim4.start_battle()
	sim4._resolve_cast(c4)
	# 每支：compute 22*1.5=33；*0.5=16.5 -> round 17；3 支 = 51
	_check(100000 - boss4.hp == 51, "翠羽令 uses basic crit: 22*1.5=33 -> *0.5=16.5->17 x3=51")


# ---------------------------------------------------------------------------
func _test_equipment() -> void:
	# 连弩已在多打测试覆盖；这里测试万箭弓 / 点金手套 / 磨锋剑 / 疾风护腕 / 游侠转 / 精灵转 / 王冠
	_test_wanjian()
	_test_glove()
	_test_sword_bracer()
	_test_crown()


func _test_wanjian() -> void:
	var sim := _sim(190, ["equip", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	var shooter := _char("CH_014", 0, 1, 1, "", 1, ["EQP_063"])
	var r2 := _char("CH_040", 0, 0, 1, "", 1)
	var foe_main := _dummy("M", 1, 2, 1, 100, 0, 0)
	var foe_a := _dummy("A", 1, 3, 0, 100, 0, 0)
	var foe_b := _dummy("B", 1, 3, 2, 100, 0, 0)
	var foe_out := _dummy("OUT", 1, 7, 3, 100, 0, 0)
	_add(sim, [shooter, r2, foe_main, foe_a, foe_b, foe_out])
	sim.start_battle()
	# 万箭弓属性：基础 16 + 20% ranger = round(16*1.2)=19 + 武器 atk？顺序 EquipRules 先加攻击：16+5=21，ArrowRules 再 +20% => round(21*1.2)=25.2 -> 25?
	# 注意装备属性在 EquipRules.on_battle_start 先应用：CH_014 atk16 +5 =21; 游侠 2 档 +20% = round(4.2)=4 -> 25
	# 攻速 +15% (连弩长矛5% + 疾影靴草鞋10%) => 10*100/115 = 8.6957
	_check(shooter.atk == 25 and _near(shooter.atk_speed, 10.0 * 100.0 / 115.0),
		"EQP_063 stats: atk 16+5=21, ranger +20%%=+4 -> 25; atk_speed +15%% -> 8.6957")
	# 普攻 25 -> main 75；溅射 2 名最近敌人在射程内（A/B 距离2 <=3）各 round(25*0.4)=10 -> 90
	# 射程外 OUT 不中；攒箭：普攻 +1、每支溅射箭 +1 => +3 支
	shooter.crit_chance = 0.0
	sim._attack(shooter, foe_main)
	_check(foe_main.hp == 75 and foe_a.hp == 90 and foe_b.hp == 90 and foe_out.hp == 100,
		"万箭弓 splash: basic 25 + 2 nearest others in range each 10 (40%%) -> 75/90/90, out-of-range 100")
	_check(arr.arrow_count(0) == 3,
		"万箭弓 accumulate: base +1 and 2 splash arrows +1 each = 3 arrows")
	# 携带者不能攒箭时（非游侠无王冠）：溅射照打，但不攒箭
	var sim2 := _sim(191, ["equip", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var carrier2 := _char("CH_001", 0, 1, 1, "", 1, ["EQP_063"])
	var rr1 := _char("CH_014", 0, 0, 1, "", 1)
	var rr2 := _char("CH_040", 0, 0, 2, "", 1)
	var fm2 := _dummy("M", 1, 2, 1, 1000, 0, 0)
	var fa2 := _dummy("A", 1, 2, 0, 1000, 0, 0)
	var fb2 := _dummy("B", 1, 2, 2, 1000, 0, 0)
	_add(sim2, [carrier2, rr1, rr2, fm2, fa2, fb2])
	sim2.start_battle()
	# CH_001 20 +5 =25；非游侠不加成；普攻 25；溅射 round(25*0.4)=10 各
	sim2._attack(carrier2, fm2)
	_check(fm2.hp == 1000 - 25 and fa2.hp == 1000 - 10 and fb2.hp == 1000 - 10
		and arr2.arrow_count(0) == 0,
		"万箭弓 non-accumulating carrier: splash 25/10/10 works, no arrows added (count 0)")
	# 箭/溅射不触发点金手套（攻击者同时带手套+万箭弓：只普攻摇一次 25%）
	var sim3 := _sim(192, ["equip", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	var carrier3 := _char("CH_001", 0, 1, 1, "", 1, ["EQP_063", "EQP_067"])
	var e3m := _dummy("M", 1, 2, 1, 1000, 0, 0)
	var e3a := _dummy("A", 1, 2, 0, 1000, 0, 0)
	var e3b := _dummy("B", 1, 2, 2, 1000, 0, 0)
	_add(sim3, [carrier3, e3m, e3a, e3b])
	sim3.start_battle()
	var eq3: EquipRules = _rule(sim3, "equip")
	eq3.glove_chance = 1.0
	sim3._attack(carrier3, e3m)
	_check(eq3.glove_gold(0) == 5,
		"万箭弓+手套: only basic attack rolls glove once -> 5 gold (splash arrows no roll)")
	# 连弩+万箭弓同时带：4th 只多打 1 下（计数共用）——已测 count once；再测 4 次攻击总 seq=5
	var sim4 := _sim(193, ["equip", "arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	arr4.ranger_atk_pct = 0.0
	var u4 := _dummy("U", 0, 0, 0, 100, 10, 0)
	u4.attack_range = 3
	u4.equips.append("EQP_062")
	u4.equips.append("EQP_063")
	var t4m := _dummy("M", 1, 1, 0, 100000, 0, 0)
	var t4a := _dummy("A", 1, 2, 1, 100000, 0, 0)
	var t4b := _dummy("B", 1, 2, -1, 100000, 0, 0)
	# y=-1 越界不好；放在 (2,0) 与 (1,1)
	t4b = _dummy("B", 1, 1, 1, 100000, 0, 0)
	_add(sim4, [u4, t4m, t4a, t4b])
	sim4.start_battle()
	for _i: int in 4:
		sim4._attack(u4, t4m)
	_check(u4.attack_seq == 5, "连弩+万箭弓 shared crossbow: 4 attacks -> 1 extra (seq 5)")


func _test_glove() -> void:
	var sim := _sim(200, ["equip", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var u := _dummy("U", 0, 0, 0, 100, 10, 0)
	u.atk_speed = 10.0
	u.equips.append("EQP_067")
	var t := _dummy("T", 1, 1, 0, 100000, 0, 0)
	_add(sim, [u, t])
	sim.start_battle()
	var eqr: EquipRules = _rule(sim, "equip")
	# 继承草鞋攻速 +10% -> 10/1.1 = 9.0909
	_check(_near(u.atk_speed, 10.0 / 1.1), "EQP_067 stats: 草鞋底材 atk_speed +10%% -> 9.0909")
	eqr.glove_chance = 1.0
	# 每次普攻 +5；9 次到 45 封顶 40
	for _i: int in 9:
		sim._attack(u, t)
	_check(eqr.glove_gold(0) == 40, "glove: 9 attacks x 5 = 45 capped at 40")
	sim._attack(u, t)
	_check(eqr.glove_gold(0) == 40, "glove: stays capped at 40 after more attacks")
	# 翻页重置/新场：clear 后归 0；敌方带不产生收益
	var hps := t.hp
	eqr.clear_battle_effects(sim)
	_check(eqr.glove_gold(0) == 0, "glove: clear_battle_effects resets gold to 0")
	# 同名多件各加几率：chance=1.0 两件 -> 一次 10 金
	var sim2 := _sim(201, ["equip", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var u2 := _dummy("U2", 0, 0, 0, 100, 10, 0)
	u2.equips.append("EQP_067")
	u2.equips.append("EQP_067")
	var t2 := _dummy("T2", 1, 1, 0, 100000, 0, 0)
	_add(sim2, [u2, t2])
	sim2.start_battle()
	var eq2: EquipRules = _rule(sim2, "equip")
	eq2.glove_chance = 1.0
	sim2._attack(u2, t2)
	_check(eq2.glove_gold(0) == 10, "glove x2 copies: two independent 25%% rolls at 100%% chance -> 10 gold")
	# 被躲掉、多打的普攻也可掉金币：dodge 100% target elf -> 一次攻击掉 5
	var sim3 := _sim(202, ["equip", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.elf_dodge_tier1 = 1.0
	var u3 := _dummy("U3", 0, 0, 0, 100, 10, 0)
	u3.equips.append("EQP_067")
	var e3a := _char("CH_002", 1, 1, 0, "", 1)
	var e3b := _char("CH_020", 1, 1, 1, "", 1)
	_add(sim3, [u3, e3a, e3b])
	sim3.start_battle()
	arr3.elf_dodge_tier1 = 1.0
	var eq3: EquipRules = _rule(sim3, "equip")
	eq3.glove_chance = 1.0
	sim3._attack(u3, e3a)
	_check(eq3.glove_gold(0) == 5, "glove: dodged basic attack also rolls -> 5 gold")
	# 敌方带手套不产生收益（glove_gold(side0/side1)=0）
	var sim4 := _sim(203, ["equip", "arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	var eu := _dummy("EU", 1, 1, 0, 100, 10, 0)
	eu.equips.append("EQP_067")
	var tu := _dummy("TU", 0, 0, 0, 100000, 0, 0)
	_add(sim4, [tu, eu])
	sim4.start_battle()
	var eq4: EquipRules = _rule(sim4, "equip")
	eq4.glove_chance = 1.0
	sim4._attack(eu, tu)
	_check(eq4.glove_gold(0) == 0 and eq4.glove_gold(1) == 0,
		"glove: enemy carrying produces no gold (side0=0, side1=0)")
	# 没有人带时不消耗随机数：无装备普攻 rng state 与无规则一致
	var sim5 := _sim(204, ["equip", "arrow"])
	var u5 := _dummy("U5", 0, 0, 0, 100, 10, 0)
	var t5 := _dummy("T5", 1, 1, 0, 1000, 0, 0)
	_add(sim5, [u5, t5])
	sim5.start_battle()
	var sim6 := _sim(204, [])
	var u6 := _dummy("U6", 0, 0, 0, 100, 10, 0)
	var t6 := _dummy("T6", 1, 1, 0, 1000, 0, 0)
	_add(sim6, [u6, t6])
	sim6.start_battle()
	sim5._attack(u5, t5)
	sim6._attack(u6, t6)
	_check(sim5.rng.state == sim6.rng.state, "new gear: nobody carries glove -> no extra rng roll (state equal)")


func _test_sword_bracer() -> void:
	# 磨锋剑：低攻击按总层数取整；最多 10 层；每层 +8% 开战攻击
	# 构造 atk=5 + 铁剑底材 +5 -> 开战 10? 为了验证"避免低攻击每层都是0"用 atk=0+5=5
	var sim := _sim(210, ["equip", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var u := _dummy("U", 0, 0, 0, 100, 0, 0)
	u.equips.append("EQP_068")
	var t := _dummy("T", 1, 1, 0, 100000, 0, 0)
	_add(sim, [u, t])
	sim.start_battle()
	# 铁剑底材 +5 -> atk 5（开战攻击 start_atk=5）；每层 8%：n=1 round(5*.08)=0; n=2 round(0.8)=1; n=3 round(1.2)=1
	_check(u.atk == 5, "EQP_068 stats: 铁剑底材 atk+5 -> 5")
	var eqr: EquipRules = _rule(sim, "equip")
	sim._attack(u, t)
	_check(eqr.sword_stacks(u) == 1 and u.atk == 5, "磨锋剑 low atk n=1: round(5*0.08)=0 -> atk 5")
	sim._attack(u, t)
	# n=2: round(5*0.16)=round(0.8)=1 -> atk 6
	_check(eqr.sword_stacks(u) == 2 and u.atk == 6, "磨锋剑 n=2: round(0.8)=1 -> atk 6 (not 0 per layer)")
	sim._attack(u, t)
	# n=3: round(5*0.24)=round(1.2)=1 -> atk 6
	_check(eqr.sword_stacks(u) == 3 and u.atk == 6, "磨锋剑 n=3: round(1.2)=1 -> atk 6")
	for _i: int in 7:
		sim._attack(u, t)
	# n=10: round(5*0.8)=round(4.0)=4 -> atk 9
	_check(eqr.sword_stacks(u) == 10 and u.atk == 9, "磨锋剑 max 10 stacks: round(4)=4 -> atk 9")
	sim._attack(u, t)
	_check(eqr.sword_stacks(u) == 10 and u.atk == 9, "磨锋剑 caps at 10 stacks")
	# 清除还原：atk 回 5；clear 清零层数
	eqr.clear_battle_effects(sim)
	_check(u.atk == 5 and eqr.sword_stacks(u) == 0, "磨锋剑 clear: atk restored 9->5, stacks 0")
	# 高攻击按总层数：atk20 + 铁剑5 =25；第1层 round(25*0.08)=round(2)=2 -> 27
	var sim2 := _sim(211, ["equip", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var u2 := _dummy("U2", 0, 0, 0, 100, 20, 0)
	u2.equips.append("EQP_068")
	var t2 := _dummy("T2", 1, 1, 0, 100000, 0, 0)
	_add(sim2, [u2, t2])
	sim2.start_battle()
	_check(u2.atk == 25, "磨锋剑 alt: atk 20 + 5 = 25")
	sim2._attack(u2, t2)
	_check(u2.atk == 27, "磨锋剑: first stack +8%% of 25 = 2 -> 27")
	# 同名多件各叠各的：2 把，1 次攻击总层 2 -> round(start*0.16)
	var sim3 := _sim(212, ["equip", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	arr3.ranger_atk_pct = 0.0
	var u3 := _dummy("U3", 0, 0, 0, 100, 0, 0)
	u3.equips.append("EQP_068")
	u3.equips.append("EQP_068")
	var t3 := _dummy("T3", 1, 1, 0, 100000, 0, 0)
	_add(sim3, [u3, t3])
	sim3.start_battle()
	# 两把铁剑底材 +10 -> start_atk 10；一次攻击各+1层 total2 -> round(10*.16)=round(1.6)=2 -> atk12
	var eq3: EquipRules = _rule(sim3, "equip")
	sim3._attack(u3, t3)
	_check(u3.atk == 12 and eq3.sword_stacks(u3) == 2,
		"磨锋剑 x2: start 10 (2x铁剑), one attack 2 stacks -> round(1.6)=2 -> atk12")
	# 疾风护腕：草鞋底材 +10%；每次普攻 +6% 最多 10 层；同来源相加
	var sim4 := _sim(213, ["equip", "arrow"])
	var arr4: ArrowRules = _rule(sim4, "arrow")
	arr4.ranger_atk_pct = 0.0
	var u4 := _dummy("U4", 0, 0, 0, 100, 10, 0)
	u4.atk_speed = 10.0
	u4.equips.append("EQP_069")
	var t4 := _dummy("T4", 1, 1, 0, 100000, 0, 0)
	_add(sim4, [u4, t4])
	sim4.start_battle()
	var eq4: EquipRules = _rule(sim4, "equip")
	# 开战：草鞋 +10% -> 10/1.1 = 9.0909
	_check(_near(u4.atk_speed, 10.0 / 1.1), "EQP_069 stats: 草鞋底材 +10%% -> 10/1.1")
	sim4._attack(u4, t4)
	# 1 层 +6%：区间再 /1.06 -> 10/(1.1*1.06)=8.576
	_check(eq4.bracer_stacks(u4) == 1 and _near(u4.atk_speed, 10.0 / (1.1 * 1.06)),
		"疾风护腕 n=1: speed 10/(1.1*1.06)=8.576")
	for _i: int in 14:
		sim4._attack(u4, t4)
	# 10 层：1+0.06*10=1.6 -> 10/(1.1*1.6)=5.6818
	_check(eq4.bracer_stacks(u4) == 10 and _near(u4.atk_speed, 10.0 / (1.1 * 1.6)),
		"疾风护腕 caps at 10 stacks: speed 10/(1.1*1.6)=5.6818")
	eq4.clear_battle_effects(sim4)
	# 临时层数还原后仍保留装备静态 +10%（10/1.1=9.0909）
	_check(_near(u4.atk_speed, 10.0 / 1.1) and eq4.bracer_stacks(u4) == 0,
		"疾风护腕 clear: temporary stacks restored to static 10/1.1, stacks 0")


func _test_crown() -> void:
	# 箭雨王冠：本方所有人（召唤物除外）攒箭、参加齐射；不是游侠射 2 支；不要羁绊；多件不叠加
	var sim := _sim(220, ["equip", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	# 无游侠：两个守卫（人类）带 1 件王冠；另加一个杂兵/召唤物
	var a := _char("CH_001", 0, 0, 0, "", 1, ["EQP_066"])
	var b := _char("CH_006", 0, 1, 0, "", 1)
	var tok := _char("CH_014", 0, 2, 0)
	tok.is_token = true
	tok.summoned = true
	var boss := _dummy("BOSS", 1, 4, 0, 100000, 0, 0)
	var rec := EventRec.new()
	sim.event_sink = Callable(rec, "on_event")
	_add(sim, [a, b, tok, boss])
	arr.ranger_atk_pct = 0.0
	sim.start_battle()
	_check(arr.ranger_tier(0) == 0 and arr.can_accumulate(0) and arr.arrow_count(0) == 0,
		"crown: no ranger trait required, team can accumulate arrows")
	# 非召唤 a/b 普攻各攒 1；杂兵也能攻击但不攒
	sim._attack(a, boss)
	_check(arr.arrow_count(0) == 1, "crown: all non-summon allies accumulate (a +1)")
	sim._attack(b, boss)
	_check(arr.arrow_count(0) == 2, "crown: non-ranger b also accumulates (+1 -> 2)")
	sim._attack(tok, boss)
	_check(arr.arrow_count(0) == 2, "crown: summon/token does not accumulate (still 2)")
	# 攒满 10 触发齐射：2 名非游侠各 2 支 = 4 支；每支 50%：
	# a CH_001 攻20 -> 10 each*2=20; b CH_006 攻18 -> 9 each*2=18; 共 38（不含杂兵）
	arr._add_arrows(sim, 0, 8)
	# 之前三次普攻已打掉 20+18+16=54；齐射 2 名非游侠各 2 支：20+18=38；总计 92
	_check(arr.arrow_count(0) == 0 and arr.volley_count(0) == 1 and 100000 - boss.hp == 92,
		"crown volley: 2 non-rangers shoot 2 arrows each (20+18=38), token excluded (total 54+38=92)")
	# 多件不叠加：两个人都带王冠 -> 仍各 2 支（总 38 不变），齐射名单不翻倍
	var sim2 := _sim(221, ["equip", "arrow"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var c1 := _char("CH_001", 0, 0, 0, "", 1, ["EQP_066"])
	var c2 := _char("CH_006", 0, 1, 0, "", 1, ["EQP_066"])
	var boss2 := _dummy("BOSS2", 1, 4, 0, 100000, 0, 0)
	_add(sim2, [c1, c2, boss2])
	sim2.start_battle()
	arr2._add_arrows(sim2, 0, 10)
	_check(100000 - boss2.hp == 38, "crown x2: does not stack (still 2 non-rangers x2 arrows = 38)")
	# 有游侠时：游侠射 3 支，非游侠射 2 支；游侠仍 +20% 攻击（tier1）
	var sim3 := _sim(222, ["equip", "arrow"])
	var arr3: ArrowRules = _rule(sim3, "arrow")
	var r3 := _char("CH_014", 0, 0, 0, "", 1)
	var n3 := _char("CH_001", 0, 1, 0, "", 1, ["EQP_066"])
	var boss3 := _dummy("BOSS3", 1, 4, 0, 100000, 0, 0)
	_add(sim3, [r3, n3, boss3])
	sim3.start_battle()
	# 只有 1 名游侠（王冠不补游侠档）-> 不加 20% 攻击：CH_014 16；CH_001 20 (非游侠)
	# 游侠3支*round(16*0.5)=8*3=24；非游侠2支*10*2=20；共44
	arr3._add_arrows(sim3, 0, 10)
	_check(r3.atk == 16 and 100000 - boss3.hp == 44,
		"crown + 1 ranger: ranger 3 arrows (16*0.5=8 x3=24) + non-ranger 2 arrows (10x2=20) = 44")


# ---------------------------------------------------------------------------
func _test_relic_swift() -> void:
	# 鹰羽箭筒：开战时已攒 9 支，第一次普攻即齐射
	var sim := _sim(230, ["arrow"], ["REL_012"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var r1 := _char("CH_014", 0, 0, 0, "", 1)
	var r2 := _char("CH_040", 0, 1, 0, "", 1)
	var boss := _dummy("BOSS", 1, 4, 0, 100000, 0, 0)
	_add(sim, [r1, r2, boss])
	sim.start_battle()
	# 9 支 -> +1 =10 -> 齐射 -1 -> 0；齐射 6 箭 = 48；加普攻 16 -> 64
	_check(arr.arrow_count(0) == 9, "REL_012 quiver: starts with 9 arrows")
	sim._attack(r1, boss)
	_check(arr.arrow_count(0) == 0 and arr.volley_count(0) == 1 and 100000 - boss.hp == 64,
		"REL_012 quiver: first basic attack triggers volley (9+1=10 -> 0, dmg 16+48=64)")
	# 没有 2 游侠也没有王冠：箭筒不攒箭（无意义 -> count 0, 不齐射）
	var sim2 := _sim(231, ["arrow"], ["REL_012"])
	var arr2: ArrowRules = _rule(sim2, "arrow")
	arr2.ranger_atk_pct = 0.0
	var solo := _char("CH_014", 0, 0, 0, "", 1)
	var boss2 := _dummy("BOSS2", 1, 4, 0, 100000, 0, 0)
	_add(sim2, [solo, boss2])
	sim2.start_battle()
	sim2._attack(solo, boss2)
	_check(arr2.arrow_count(0) == 0 and arr2.volley_count(0) == 0,
		"REL_012 quiver without 2 rangers/crown: 0 arrows, no volley")
	# 速胜奖：默认关闭；开启后 win & tick<=100 ->20，<=120 ->10，>120 ->0；输/敌侧 ->0
	var arr3: ArrowRules = _rule(_sim(232, ["arrow"]), "arrow")
	_check(not arr3.swift_enabled and arr3.swift_gold(0, true, 50) == 0,
		"swift award default off -> 0 gold")
	arr3.swift_enabled = true
	_check(arr3.swift_gold(0, true, 50) == 20 and arr3.swift_gold(0, true, 100) == 20
		and arr3.swift_gold(0, true, 101) == 10 and arr3.swift_gold(0, true, 120) == 10
		and arr3.swift_gold(0, true, 121) == 0 and arr3.swift_gold(0, false, 50) == 0
		and arr3.swift_gold(1, true, 50) == 0,
		"swift award: tick<=100 ->20, <=120 ->10, >120/lose/side1 ->0")


# ---------------------------------------------------------------------------
func _test_undead_revive_keeps_elf() -> void:
	# 亡灵转 CH_002(游侠/精灵) + CH_010 -> 2 亡灵可复生；另 CH_014 凑 2 游侠、CH_020 凑 2 精灵
	var sim := _sim(240, ["equip", "undead", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var c2 := _char("CH_002", 0, 0, 0, "", 1, ["EQP_042"])
	var c10 := _char("CH_010", 0, 0, 1, "", 1)
	var c14 := _char("CH_014", 0, 1, 0, "", 1)
	var c20 := _char("CH_020", 0, 1, 1, "", 1)
	var tg := _dummy("T", 1, 4, 0, 100000, 0, 0)
	_add(sim, [c2, c10, c14, c20, tg])
	sim.start_battle()
	c2.skill_id = ""  # 避免连珠干扰；保留精灵/游侠/亡灵羁绊
	var und: UndeadRules = _rule(sim, "undead")
	_check(und._tier_of(0) == 1 and c2.revives_left == 1 and arr.elf_tier(0) == 1 and arr.ranger_tier(0) == 1,
		"undead revive setup: EQP_042 grants undead on CH_002 -> 2 undead tier1, 2 elf tier1, 2 ranger tier1")
	# 攻击 3 次：精灵层数 3（攻速 10/(1+0.04*3)=10/1.12），攒箭 3
	for _i: int in 3:
		sim._attack(c2, tg)
	_check(arr.elf_stacks(c2) == 3 and _near(c2.atk_speed, 10.0 / 1.12) and arr.arrow_count(0) == 3,
		"before death: elf stacks 3 (speed 10/1.12), arrows 3")
	# 真正倒下 -> 排队复生 30 tick（复生期间层数不丢）
	sim.deal_damage(null, c2, 999)
	_check(not c2.is_alive() and sim.pending_revive_count() == 1, "CH_002 (via undead trans) queued revive")
	# 推进 tick 到复生时点，仅结算复生（避免其他单位同 tick 行动干扰手算）
	sim.tick = 30
	sim._settle_revives()
	_check(c2.is_alive() and arr.elf_stacks(c2) == 3 and _near(c2.atk_speed, 10.0 / 1.12),
		"after revive: elf stacks kept 3, speed still 10/1.12")
	# 复生后仍算游侠并参加齐射：9 支 + 普攻 1 = 10 -> 齐射；2 游侠各 3 支
	arr._arrows[0] = 9
	var hp_before := tg.hp
	var volleys_before := arr.volley_count(0)
	sim._attack(c2, tg)
	# 普攻 c2 14 + c2 3 箭(7*3=21) + c14 3 箭(8*3=24) = 59
	_check(arr.volley_count(0) == volleys_before + 1 and hp_before - tg.hp == 59
		and arr.elf_stacks(c2) == 4,
		"revived ranger participates in volley: basic14 + c2 21 + c14 24 = 59; stack 3->4")


func _test_glove_three_shared() -> void:
	var sim := _sim(250, ["equip", "arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	arr.ranger_atk_pct = 0.0
	var u1 := _dummy("U1", 0, 0, 0, 100, 10, 0)
	var u2 := _dummy("U2", 0, 1, 0, 100, 10, 0)
	var u3 := _dummy("U3", 0, 2, 0, 100, 10, 0)
	for uu: BattleUnit in [u1, u2, u3]:
		uu.atk_speed = 10.0
		uu.equips.append("EQP_067")
	var tg := _dummy("T", 1, 4, 0, 100000, 0, 0)
	_add(sim, [u1, u2, u3, tg])
	sim.start_battle()
	var eqr: EquipRules = _rule(sim, "equip")
	eqr.glove_chance = 1.0
	# 三人各带 1 件，每场合计共用一个 40 上限：每人打 3 次 = 9 次 *5=45 -> 封顶 40
	for _i: int in 3:
		sim._attack(u1, tg)
		sim._attack(u2, tg)
		sim._attack(u3, tg)
	_check(eqr.glove_gold(0) == 40,
		"glove 3 carriers shared per-side cap: 9 attacks x5=45 -> 40")
	_check(eqr.glove_gold(1) == 0, "glove 3 carriers: side1 still 0")


func _test_arrow_clear_restores() -> void:
	# 箭雨临时加成：游侠 +20% 攻击、精灵攻速层数、箭头/齐射计数，clear 后全部还原/清零
	var sim := _sim(260, ["arrow"])
	var arr: ArrowRules = _rule(sim, "arrow")
	var c2 := _char("CH_002", 0, 0, 0, "", 1)
	c2.skill_id = ""
	var c14 := _char("CH_014", 0, 1, 0, "", 1)
	var c20 := _char("CH_020", 0, 2, 0, "", 1)
	var c22 := _char("CH_022", 0, 3, 0, "", 1)
	var c24 := _char("CH_024", 0, 0, 1, "", 1)
	var tg := _dummy("T", 1, 4, 0, 100000, 0, 0)
	_add(sim, [c2, c14, c20, c22, c24, tg])
	sim.start_battle()
	# 4 游侠？这里只有 c2/c14 2 游侠 -> tier1 +20%：c2 14+3=17，c14 16+3=19
	# 4 精灵 (c2,c20,c22,c24) -> tier2；c2 普攻 4 次叠 4 层：10/(1+0.16)=10/1.16
	_check(c2.atk == 17 and c14.atk == 19, "clear setup: ranger tier1 atk +20% (17/19)")
	for _i: int in 4:
		sim._attack(c2, tg)
	_check(arr.elf_stacks(c2) == 4 and _near(c2.atk_speed, 10.0 / 1.16) and arr.arrow_count(0) == 4,
		"clear setup: elf stacks 4 (speed 10/1.16), arrows 4")
	arr.clear_battle_effects(sim)
	_check(c2.atk == 14 and c14.atk == 16 and _near(c2.atk_speed, 10.0)
		and arr.elf_stacks(c2) == 0 and arr.arrow_count(0) == 0 and arr.ranger_tier(0) == 0
		and arr.elf_tier(0) == 0 and arr.attack_count(c2) == 0,
		"clear_battle_effects: atk 17/19 -> 14/16, speed -> 10, stacks/arrows/tiers/counters 0")


# ---------------------------------------------------------------------------
func _test_mirror() -> void:
	var ids := ["CH_030", "CH_002", "CH_050", "CH_048", "CH_014", "CH_040", "CH_025", "CH_042", "CH_051"]
	var cells := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1),
		Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)]
	var ok_finish := true
	var ok_tier := true
	var ok_det := true
	var timeouts := 0
	for seed: int in 50:
		var results: Array = []
		for run_i: int in 2:
			var sim := _sim(seed, ["equip", "human", "oath", "vitality", "curse", "blood", "undead", "relic", "orc", "hunt", "arcane", "arrow"])
			for i: int in ids.size():
				var a := _char(str(ids[i]), 0, cells[i].x, cells[i].y)
				var b := _char(str(ids[i]), 1, 7 - cells[i].x, cells[i].y)
				sim.add_unit(a)
				sim.add_unit(b)
			var w := sim.run()
			if run_i == 0:
				var arr: ArrowRules = _rule(sim, "arrow")
				if arr.elf_tier(0) != 2 or arr.elf_tier(1) != 2 or arr.ranger_tier(0) != 2 or arr.ranger_tier(1) != 2:
					ok_tier = false
				if w == -1:
					timeouts += 1
					ok_finish = false
				var h0 := 0
				var h1 := 0
				for u: BattleUnit in sim.units:
					if u.side == 0:
						h0 += u.hp
					else:
						h1 += u.hp
				results.append([w, sim.tick, h0, h1])
			else:
				var h0b := 0
				var h1b := 0
				for u2: BattleUnit in sim.units:
					if u2.side == 0:
						h0b += u2.hp
					else:
						h1b += u2.hp
				results.append([w, sim.tick, h0b, h1b])
		if results[0] != results[1]:
			ok_det = false
	_check(ok_tier, "mirror 9v9: both sides 4 elf (tier2) + 7 ranger (tier2)")
	_check(ok_finish and timeouts == 0, "mirror 9v9: all 50 seeds finish with a winner (timeouts=%d)" % timeouts)
	_check(ok_det, "mirror 9v9: same seed gives identical result")
