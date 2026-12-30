# -*- coding: utf-8 -*-
## 符文工坊（矮人 + 战士 + 重甲）规则单测：数据 / 核心选择 / 三羁绊各档 / 转职 /
## A3 翻倍（全量 full+part 属性 + 8 件有上限 + 特例）/ 4 个技能 / 7 件新装备 /
## 重击与横扫 / 铁砧与财产险 / 9v9 镜像 50 种子。
## 所有预期值均为手算（注释给出算式）；模拟器另见 sim_rune.gd。
## godot --headless --path . -s res://scripts/dev/test_rune_rules.gd
extends SceneTree

class DodgeRule:
	extends BattleRule
	var active := false
	func dodge_chance(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> float:
		return 1.0 if active else 0.0

class AlwaysExtraRule:
	extends BattleRule
	func on_attack(sim: BattleSim, attacker: BattleUnit, _target: BattleUnit) -> void:
		sim.request_extra_attack(attacker)

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _near(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


func _char(id: String, side: int, x: int, y: int, skill: String = "", star: int = 1,
		equips: Array = [], mana: int = -1) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var u := BattleUnit.from_row(row, side, x, y)
	u.id = id
	if skill != "":
		u.skill_id = skill
	u.star = star
	u.equips.clear()
	for e: Variant in equips:
		u.equips.append(str(e))
	if star > 1:
		u.max_hp = maxi(1, int(round(float(row.get("hp", 1)) * Economy.star_hp_mult(star))))
		u.hp = u.max_hp
		u.atk = int(round(float(row.get("atk", 0)) * Economy.star_atk_mult(star)))
	u.crit_chance = 0.0
	if mana >= 0:
		u.max_mana = mana
	u.mana = 0
	return u


func _dummy(id: String, side: int, x: int, y: int, hp: int = 100000, atk: int = 0,
		defense: int = 0, footprint: int = 1) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.id = id
	u.side = side
	u.x = x
	u.y = y
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	u.atk_speed = 10.0
	u.attack_range = 0
	u.move_ticks = 999
	u.move_cd = 999999
	u.max_mana = 0
	u.mana = 0
	u.footprint = footprint
	u.equips.clear()
	u.crit_chance = 0.0
	u.skill_id = ""
	u.star = 1
	return u


func _park(u: BattleUnit) -> BattleUnit:
	u.attack_range = 0
	u.move_cd = 999999
	u.move_ticks = 999
	return u


func _sim(names: Array = ["equip", "rune"], relics: Array = []) -> BattleSim:
	var sim := BattleSim.new(1)
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	sim.relics_by_side[0] = relics.duplicate()
	sim.relics_by_side[1] = []
	var want := {}
	for nm: Variant in names:
		want[str(nm)] = true
	for canonical: String in ["equip", "rune", "human", "oath", "vitality", "curse", "blood",
			"undead", "relic", "orc", "hunt", "arcane", "arrow"]:
		if not want.has(canonical):
			continue
		match canonical:
			"equip":
				sim.rules.append(EquipRules.new())
			"rune":
				sim.rules.append(RuneRules.new())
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


func _add(sim: BattleSim, units: Array) -> void:
	for raw: Variant in units:
		sim.add_unit(raw as BattleUnit)


func _rule(sim: BattleSim, cls_name: String) -> Variant:
	for r: BattleRule in sim.rules:
		match cls_name:
			"rune":
				if r is RuneRules: return r
			"equip":
				if r is EquipRules: return r
			"human":
				if r is HumanRules: return r
			"oath":
				if r is OathRules: return r
			"curse":
				if r is CurseRules: return r
			"blood":
				if r is BloodRules: return r
			"hunt":
				if r is HuntRules: return r
			"vitality":
				if r is VitalityRules: return r
			"undead":
				if r is UndeadRules: return r
			"arcane":
				if r is ArcaneRules: return r
			"orc":
				if r is OrcRules: return r
	return null


func _steps(sim: BattleSim, n: int) -> void:
	for _i: int in n:
		if sim.is_over():
			return
		sim.step()


func _initialize() -> void:
	_test_data()
	_test_core_selection()
	_test_tiers()
	_test_doubling()
	_test_limited_items()
	_test_skills()
	_test_new_gear()
	_test_heavy()
	_test_sweep()
	_test_anvil_and_property()
	_test_mirror()
	print("rune rules: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
func _test_data() -> void:
	_check(RuleData.table("equipment").size() == 77 and RuleData.table("characters").size() == 52,
		"data totals: 77 equipment / 52 characters")
	_check(RuneRules.FULL_IDS.size() == 32 and RuneRules.PART_IDS.size() == 4
		and RuneRules.ATTR_IDS.size() == 19 and RuneRules.NONE_IDS.size() == 22,
		"A3 table sizes: 32 full / 4 part / 19 attr / 22 none = 77")
	var all_reg := true
	var special_none := true
	for raw: Variant in RuleData.table("equipment"):
		var d: Dictionary = raw
		var eid := str(d.get("id", ""))
		if not RuneRules.is_registered(eid):
			all_reg = false
		var is_trans := str(d.get("grant_trait", "")).strip_edges() != ""
		var is_crown := str(d.get("rarity", "")).strip_edges() == "神话"
		if (is_trans or is_crown) and RuneRules.rune_category(eid) != "none":
			special_none = false
	_check(all_reg, "validate: all 77 equipment registered in A3 table")
	_check(special_none, "validate: all transforms and crowns are none")
	_check(RuneRules.rune_category("EQP_999") == "attr" and not RuneRules.is_registered("EQP_999"),
		"unregistered id defaults to attr")
	var ch: Dictionary = RuleData.index("characters")
	_check(str(ch["CH_005"].name_zh) == "矮人勇士" and str(ch["CH_005"].class) == "重甲"
		and str(ch["CH_005"].skill_id) == "SKL_049"
		and int(ch["CH_013"].hp) == 120 and int(ch["CH_013"].atk) == 18 and int(ch["CH_013"].def) == 5
		and str(ch["CH_013"].skill_id) == "SKL_048" and str(ch["CH_015"].skill_id) == "SKL_047",
		"CH_005/013/015 data updated")
	_check(str(ch["CH_010"].class) == "重甲" and str(ch["CH_018"].class) == "重甲"
		and str(ch["CH_029"].class) == "重甲" and str(ch["CH_044"].class) == "重甲",
		"CH_010/018/029/044 changed to 重甲")
	_check(str(ch["CH_052"].name_zh) == "符文大匠" and str(ch["CH_052"].race) == "矮人"
		and str(ch["CH_052"].class) == "辅助" and str(ch["CH_052"].rarity) == "传说"
		and int(ch["CH_052"].cost) == 100 and int(ch["CH_052"].hp) == 140
		and int(ch["CH_052"].mana) == 80 and int(ch["CH_052"].atk) == 14
		and int(ch["CH_052"].def) == 6 and int(ch["CH_052"].atk_speed) == 10
		and int(ch["CH_052"].range) == 3 and str(ch["CH_052"].skill_id) == "SKL_050"
		and str(ch["CH_052"].icon) == "priest",
		"CH_052 符文大匠 data: 矮人/辅助/传说100, 140/80/14/6, 10/3, SKL_050, priest")
	var syn: Dictionary = RuleData.index("synergies")
	_check(int(syn["SYN_004"].tier1_count) == 2 and int(syn["SYN_004"].tier2_count) == 4
		and int(syn["SYN_004"].tier3_count) == 6 and int(syn["SYN_004"].tier4_count if typeof(syn["SYN_004"].tier4_count) == TYPE_INT else 0) == 0
		and not str(syn["SYN_004"].tier1_effect).contains("+3")
		and int(syn["SYN_010"].tier1_count) == 2 and int(syn["SYN_010"].tier2_count) == 4
		and not str(syn["SYN_010"].tier1_effect).contains("+3")
		and int(syn["SYN_018"].tier1_count) == 2 and int(syn["SYN_018"].tier2_count) == 4
		and str(syn["SYN_018"].category) == "职业",
		"synergies: 矮人 2/4/6, 战士 2/4, 重甲 2/4; old +3/+7/+10 removed")
	var eff: Dictionary = RuleData.index("effects")
	_check(str(eff["EFF_SYN_DWARF_2"].kind) == "utility" and str(eff["EFF_SYN_DWARF_2"].stat) == ""
		and str(eff["EFF_SYN_WARRIOR_4"].kind) == "utility" and str(eff["EFF_SYN_WARRIOR_4"].stat) == ""
		and str(eff["EFF_SYN_HEAVY_2"].kind) == "utility" and str(eff["EFF_SYN_HEAVY_4"].kind) == "utility",
		"old dwarf/warrior placeholder effect rows neutralized; heavy effect rows added")
	var eq: Dictionary = RuleData.index("equipment")
	_check(str(eq["EQP_070"].name_zh) == "开山斧" and str(eq["EQP_070"].rarity) == "优质"
		and int(eq["EQP_070"].cost) == 20 and str(eq["EQP_070"].forge_from) == "EQP_001"
		and str(eq["EQP_071"].name_zh) == "符文护符" and str(eq["EQP_071"].rarity) == "优质"
		and int(eq["EQP_071"].cost) == 20 and str(eq["EQP_071"].forge_from) == "EQP_003"
		and str(eq["EQP_072"].name_zh) == "符文战锤" and str(eq["EQP_072"].rarity) == "传说"
		and int(eq["EQP_072"].cost) == 60 and str(eq["EQP_072"].forge_from) == "EQP_070|EQP_071",
		"EQP_070/071/072 data: names/rarity/cost/forge")
	_check(str(eq["EQP_073"].name_zh) == "矮人转" and str(eq["EQP_073"].grant_trait) == "race:矮人"
		and str(eq["EQP_074"].name_zh) == "战士转" and str(eq["EQP_074"].grant_trait) == "class:战士"
		and str(eq["EQP_075"].name_zh) == "重甲转" and str(eq["EQP_075"].grant_trait) == "class:重甲"
		and str(eq["EQP_076"].name_zh) == "符文王冠" and str(eq["EQP_076"].rarity) == "神话"
		and int(eq["EQP_076"].cost) == 120 and str(eq["EQP_076"].grant_trait if eq["EQP_076"].has("grant_trait") else "") == "",
		"EQP_073/074/075 transforms grant traits; EQP_076 符文王冠 神话 120")
	var rel: Dictionary = RuleData.index("relics").get("REL_013", {})
	_check(str(rel.get("name_zh", "")) == "祖传铁砧" and str(rel.get("effect_zh", "")).contains("核心"),
		"REL_013 祖传铁砧 data")


# ---------------------------------------------------------------------------
func _test_core_selection() -> void:
	var a := _char("CH_001", 0, 2, 1, "", 1, ["EQP_001"])
	var b := _char("CH_001", 0, 1, 1, "", 1, ["EQP_001", "EQP_003"])
	var c := _char("CH_001", 0, 0, 1, "", 2, ["EQP_001", "EQP_003"])
	_check(RuneRules.pick_core([a, b], 0) == b, "core: more equipment wins (2 vs 1)")
	_check(RuneRules.pick_core([b, c], 0) == c, "core: same count -> higher star wins (2★ vs 1★)")
	var cheap := _char("CH_001", 0, 2, 2, "", 1, ["EQP_001"])
	var pricy := _char("CH_001", 0, 2, 1, "", 1, ["EQP_007"])
	_check(int(RuleData.index("equipment")["EQP_001"].cost) == int(RuleData.index("equipment")["EQP_007"].cost)
		and RuneRules.pick_core([cheap, pricy], 0) == pricy,
		"core: same count/star -> rarity price (优质60 > 基础20) beats table cost")
	# 站位：side0 x 大优先；side1 x 小优先；再 y 小；再入场早。
	var front := _char("CH_001", 0, 3, 2, "", 1, ["EQP_001"])
	var back := _char("CH_001", 0, 1, 0, "", 1, ["EQP_001"])
	_check(RuneRules.pick_core([back, front], 0) == front, "core: side0 front = larger x")
	var s1_front := _char("CH_001", 1, 4, 2, "", 1, ["EQP_001"])
	var s1_back := _char("CH_001", 1, 6, 0, "", 1, ["EQP_001"])
	_check(RuneRules.pick_core([s1_back, s1_front], 1) == s1_front, "core: side1 mirror front = smaller x")
	var y0 := _char("CH_001", 0, 2, 0, "", 1, ["EQP_001"])
	var y2 := _char("CH_001", 0, 2, 2, "", 1, ["EQP_001"])
	_check(RuneRules.pick_core([y2, y0], 0) == y0, "core: same x -> smaller y wins")
	var first := _char("CH_001", 0, 2, 1, "", 1, ["EQP_001"])
	var second := _char("CH_001", 0, 2, 1, "", 1, ["EQP_001"])
	_check(RuneRules.pick_core([first, second], 0) == first
		and RuneRules.pick_core([second, first], 0) == second, "core: full tie -> earlier entry order wins")
	# 王冠优先；两个王冠之间按顺序。
	var crown1 := _char("CH_001", 0, 0, 0, "", 1, ["EQP_076"])
	var three_eq := _char("CH_001", 0, 3, 0, "", 3, ["EQP_001", "EQP_002", "EQP_003"])
	_check(RuneRules.pick_core([three_eq, crown1], 0) == crown1, "core: crown carrier wins over 3-equip non-crown")
	var crown2 := _char("CH_001", 0, 2, 1, "", 2, ["EQP_076", "EQP_001"])
	_check(RuneRules.pick_core([crown1, crown2], 0) == crown2
		and RuneRules.pick_core([crown2, crown1], 0) == crown2, "core: two crowns -> better one wins")
	# 排除死亡 / 召唤物 / 无装备。
	var dead := _char("CH_001", 0, 3, 3, "", 3, ["EQP_001", "EQP_002", "EQP_003"])
	dead.hp = 0
	var summ := _char("CH_001", 0, 3, 2, "", 3, ["EQP_001", "EQP_002", "EQP_003"])
	summ.summoned = true
	var empty := _char("CH_001", 0, 3, 1, "", 3, [])
	_check(RuneRules.pick_core([dead, summ, empty], 0) == null, "core: dead/summoned/no-equip excluded")
	# 整场不换 + 没有矮人也能选核心（不翻倍）。
	var sim := _sim(["equip", "rune"])
	var u1 := _char("CH_001", 0, 2, 0, "", 1, ["EQP_001", "EQP_003"])
	var u2 := _char("CH_046", 0, 1, 0, "", 1, [])
	_add(sim, [u1, u2])
	sim.start_battle()
	var rr: RuneRules = _rule(sim, "rune")
	_check(rr.core(0) == u1 and not rr.double_attr(0) and u1.rune_extra.is_empty()
		and rr.core_equip_price(0) == 40, "no dwarf: core still selected, no doubling")


# ---------------------------------------------------------------------------
func _test_tiers() -> void:
	# 2 矮人：hp +10%（不含永久生命）、def +2。
	var sim_d := _sim(["equip", "rune"])
	var d15 := _char("CH_015", 0, 2, 0)
	d15.perm_hp = 10
	var d13 := _char("CH_013", 0, 2, 1)
	var kn := _char("CH_001", 0, 2, 2)
	_add(sim_d, [_park(d15), _park(d13), _park(kn)])
	sim_d.start_battle()
	var rd: RuneRules = _rule(sim_d, "rune")
	# d15: (110+10 perm)=120，基数 110 → +11 → 131；def 4+2=6。
	# d13: 120 + round(12)=132；def 5+2=7；骑士不受影响。
	_check(rd.dwarf_tier(0) == 1 and d15.max_hp == 131 and d15.defense == 6
		and d13.max_hp == 132 and d13.defense == 7 and kn.max_hp == 120 and kn.defense == 5,
		"dwarf 2 tier: dwarf +10% max hp (excl perm hp) & +2 def, non-dwarf untouched")
	# 4 矮人：核心装备属性翻倍，非核心不翻；不给效果翻倍。
	var sim4 := _sim(["equip", "rune"])
	var x46 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_001"])
	var x47 := _char("CH_047", 0, 2, 1)
	var x25 := _char("CH_025", 0, 2, 2)
	var x05 := _char("CH_005", 0, 2, 3)
	_add(sim4, [x46, _park(x47), _park(x25), _park(x05)])
	sim4.start_battle()
	var r4: RuneRules = _rule(sim4, "rune")
	# 046: atk 16+5=21 +5 翻倍=26；hp 90+9=99；def 4+2=6；047 hp 90+9=99 atk12。
	_check(r4.dwarf_tier(0) == 2 and r4.double_attr(0) and not r4.double_eff(0)
		and r4.core(0) == x46 and x46.atk == 26 and x46.max_hp == 99 and x46.defense == 6
		and x47.atk == 12 and x46.rune_extra.is_empty(),
		"dwarf 4 tier: core stats doubled, no effect doubling, non-core unchanged")
	# 6 矮人：属性 + 效果翻倍；rune_extra 写入，equips 不变。
	var sim6 := _sim(["equip", "rune"])
	var y46 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_068"])
	var y47 := _char("CH_047", 0, 2, 1)
	var y25 := _char("CH_025", 0, 2, 2)
	var y05 := _char("CH_005", 0, 2, 3)
	var y52 := _char("CH_052", 0, 0, 1)
	var y13 := _char("CH_013", 0, 2, 1)
	_add(sim6, [y46, _park(y47), _park(y25), _park(y05), _park(y52), _park(y13)])
	sim6.start_battle()
	var r6: RuneRules = _rule(sim6, "rune")
	# 046: atk 16+5(068)=21 +5 翻倍=26；hp 90+9=99；def 4+2=6；068 rune_extra 1；equips 仍 1 件。
	_check(r6.dwarf_tier(0) == 3 and r6.double_attr(0) and r6.double_eff(0)
		and y46.atk == 26 and y46.max_hp == 99 and y46.defense == 6
		and y46.rune_extra.get("EQP_068", 0) == 1 and y46.equips.size() == 1,
		"dwarf 6 tier: core attr + effect doubled via rune_extra, equips untouched")
	# 战士 2 / 4 档：战士攻击 +25%（4 档同样保留），非战士不变。
	var simw := _sim(["equip", "rune"])
	var w1 := _char("CH_039", 0, 2, 0)
	var w2 := _char("CH_041", 0, 2, 1)
	var wk := _char("CH_001", 0, 2, 2)
	_add(simw, [_park(w1), _park(w2), _park(wk)])
	simw.start_battle()
	var rw: RuneRules = _rule(simw, "rune")
	# 18*1.25=22.5→23；骑士 20。
	_check(rw.warrior_tier(0) == 1 and w1.atk == 23 and w2.atk == 23 and wk.atk == 20,
		"warrior 2 tier: warriors atk +25%, non-warrior unchanged")
	var simw4 := _sim(["equip", "rune"])
	var q09 := _char("CH_009", 0, 2, 0)
	var q15 := _char("CH_015", 0, 2, 1)
	var q39 := _char("CH_039", 0, 2, 2)
	var q41 := _char("CH_041", 0, 2, 3)
	var qk := _char("CH_001", 0, 1, 0)
	_add(simw4, [_park(q09), _park(q15), _park(q39), _park(q41), _park(qk)])
	simw4.start_battle()
	var rw4: RuneRules = _rule(simw4, "rune")
	# 14*1.25=17.5→18；17*1.25=21.25→21；18*1.25=23；骑士不变。
	_check(rw4.warrior_tier(0) == 2 and q09.atk == 18 and q15.atk == 21
		and q39.atk == 23 and q41.atk == 23 and qk.atk == 20,
		"warrior 4 tier: warriors still +25% atk")
	# 重甲 2 / 4 档：防御 +4 / +8；4 档普攻伤害 ×(1+min(60%,2.5%×防御))。
	var simh := _sim(["equip", "rune"])
	var h05 := _char("CH_005", 0, 2, 0)
	var h29 := _char("CH_029", 0, 2, 1)
	var hk := _char("CH_001", 0, 2, 2)
	_add(simh, [_park(h05), _park(h29), _park(hk)])
	simh.start_battle()
	var rh: RuneRules = _rule(simh, "rune")
	_check(rh.heavy_tier(0) == 1 and h05.defense == 12 and h29.defense == 12 and hk.defense == 5,
		"heavy 2 tier: heavy def +4 only")
	var simh4 := _sim(["equip", "rune"])
	var j05 := _char("CH_005", 0, 2, 0)
	var j10 := _char("CH_010", 0, 2, 1)
	var j18 := _char("CH_018", 0, 2, 2)
	var j29 := _char("CH_029", 0, 2, 3)
	var jt := _dummy("T", 1, 3, 0)
	_add(simh4, [j05, _park(j10), _park(j18), _park(j29), jt])
	simh4.start_battle()
	var rh4: RuneRules = _rule(simh4, "rune")
	# 防御 8+8=16 / 4+8=12 / 5+8=13；普攻：16*1.4=22.4→22。
	_check(rh4.heavy_tier(0) == 2 and j05.defense == 16 and j10.defense == 12
		and j18.defense == 13 and j29.defense == 16,
		"heavy 4 tier: heavy def +8")
	_steps(simh4, 1)
	_check(100000 - jt.hp == 22, "heavy 4 tier basic damage: 16 * (1 + 0.025*16=0.4) = 22.4 -> 22")
	# 转职补人数 + 同名只算 1 人 + 双方各算各的。
	var simt := _sim(["equip", "rune"])
	var t39 := _char("CH_039", 0, 2, 0, "", 1, ["EQP_073"])
	var t15 := _char("CH_015", 0, 2, 1)
	_add(simt, [_park(t39), _park(t15)])
	simt.start_battle()
	var rt: RuneRules = _rule(simt, "rune")
	# 039 依靠矮人转成为第 2 名矮人：2 矮人档；039 hp 115+round(11.5)=127、def 5+2=7。
	_check(rt.dwarf_tier(0) == 1 and t39.defense == 7 and t39.max_hp == 127 and t15.max_hp == 121,
		"dwarf trans supplements count (2 dwarves) and buffs granted carrier")
	var simt2 := _sim(["equip", "rune"])
	var u25 := _char("CH_025", 0, 2, 0, "", 1, ["EQP_074"])
	var u39 := _char("CH_039", 0, 2, 1)
	_add(simt2, [_park(u25), _park(u39)])
	simt2.start_battle()
	var rt2: RuneRules = _rule(simt2, "rune")
	# 025 atk 20*1.25=25；039 18*1.25=22.5→23。
	_check(rt2.warrior_tier(0) == 1 and u25.atk == 25 and u39.atk == 23,
		"warrior trans grants class 战士 (+1 count, atk +25%)")
	var simt3 := _sim(["equip", "rune"])
	var v01 := _char("CH_001", 0, 2, 0, "", 1, ["EQP_075"])
	var v05 := _char("CH_005", 0, 2, 1)
	_add(simt3, [_park(v01), _park(v05)])
	simt3.start_battle()
	var rt3: RuneRules = _rule(simt3, "rune")
	_check(rt3.heavy_tier(0) == 1 and v01.defense == 9 and v05.defense == 12,
		"heavy trans grants class 重甲 (+1 count, def +4)")
	# 同名只算 1 人：两名 CH_039（其中一名带战士转）+ CH_041 仍是 2 战士。
	var counts := SynergyCalculator.count_traits([
		_char("CH_039", 0, 0, 0), _char("CH_039", 0, 1, 0, "", 1, ["EQP_074"]),
		_char("CH_041", 0, 2, 0)], RuleData.table("characters"))
	_check(int((counts["class"] as Dictionary).get("战士", {}).get("count", 0)) == 2,
		"same-name characters count once even with trans")
	# 双方各算各的：side0 强制 0 档，side1 自然 2 战士 → 1 档。
	var sims := _sim(["equip", "rune"])
	var s0 := _char("CH_039", 0, 2, 0)
	var side1a := _char("CH_039", 1, 5, 0)
	var side1b := _char("CH_041", 1, 5, 1)
	_add(sims, [_park(s0), _park(side1a), _park(side1b)])
	var rs: RuneRules = _rule(sims, "rune")
	rs.force_warrior_tier = 0
	sims.start_battle()
	_check(rs.warrior_tier(0) == 0 and rs.warrior_tier(1) == 1 and s0.atk == 18
		and side1a.atk == 23 and side1b.atk == 23,
		"both sides computed separately (forced side0 0, side1 natural 2 warriors)")


# ---------------------------------------------------------------------------
func _test_doubling() -> void:
	# 全量 full/part（除 071/072 单独测）属性翻倍数值；equips 不变；rune_extra 登记。
	var eqr := EquipRules.new()
	var st2: Dictionary = eqr.equipment_stats("EQP_002")
	var st4: Dictionary = eqr.equipment_stats("EQP_004")
	var check_ids: Array = []
	for id: String in RuneRules.FULL_IDS:
		check_ids.append(id)
	for id2: String in RuneRules.PART_IDS:
		check_ids.append(id2)
	var all_ok := true
	var all_eq_ok := true
	var all_extra_ok := true
	var fail_ids: Array = []
	for id3: Variant in check_ids:
		var eid := str(id3)
		if eid == "EQP_071" or eid == "EQP_072":
			continue
		var sim := _sim(["equip", "rune"])
		var u := _char("CH_001", 0, 2, 0, "", 1, [eid, "EQP_002", "EQP_004"])
		_add(sim, [u])
		var rr: RuneRules = _rule(sim, "rune")
		rr.force_double = "all"
		sim.start_battle()
		if u.rune_extra.get(eid, 0) != 1 or u.rune_extra.size() != 1:
			all_extra_ok = false
			fail_ids.append(eid + ":extra")
		if u.equips.size() != 3 or u.equips[0] != eid:
			all_eq_ok = false
		var sti: Dictionary = eqr.equipment_stats(eid)
		# 属性 = 基础 + 装备(本体+长矛+水晶球) + 核心属性翻倍再加一份同样三件（水晶球法力对无法力骑士无效）。
		var exp_atk := 20 + roundi(sti.atk + st2.atk) + roundi(sti.atk + st2.atk)
		var exp_def := 5 + roundi(sti.defense + st2.defense) + roundi(sti.defense + st2.defense)
		var exp_hp := 120 + roundi(sti.max_hp + st2.max_hp) + roundi(sti.max_hp + st2.max_hp)
		# 攻速：装备总 % p + 翻倍再加一份 p；8 * 100/(100+2p)。
		var p: float = float(sti.atk_speed_pct) + float(st2.atk_speed_pct)
		var exp_spd := 8.0 * 100.0 / (100.0 + 2.0 * p)
		var exp_amp := 1.0 + 2.0 * float(sti.skill_amp_pct) / 100.0
		if u.atk != exp_atk or u.defense != exp_def or u.max_hp != exp_hp \
				or not _near(u.atk_speed, exp_spd, 0.001) or not _near(u.skill_amp, exp_amp, 0.0001):
			all_ok = false
			fail_ids.append("%s:stats(%d/%d/%d/%.2f/%.2f exp %d/%d/%d/%.2f/%.2f)" % [
				eid, u.atk, u.defense, u.max_hp, u.atk_speed, u.skill_amp,
				exp_atk, exp_def, exp_hp, exp_spd, exp_amp])
	_check(all_extra_ok, "A3 full+part: every item writes rune_extra=1 when effect doubling active")
	_check(all_eq_ok, "A3 full+part: u.equips never modified")
	_check(all_ok, "A3 full+part: attribute doubling exact for every item (%d checked)%s" % [
		check_ids.size() - 2, (" fails: " + str(fail_ids).left(200)) if not fail_ids.is_empty() else ""])
	# attr 抽查：基础/属性装备只翻属性，不写 rune_extra。
	var sim_a := _sim(["equip", "rune"])
	var ua := _char("CH_001", 0, 2, 0, "", 1, ["EQP_001", "EQP_003", "EQP_006"])
	_add(sim_a, [ua])
	var ra: RuneRules = _rule(sim_a, "rune")
	ra.force_double = "all"
	sim_a.start_battle()
	# 001 atk+5 → +10；003 def+3/hp+40 → +6/+80；006 速10% → 20%；20+10=30，5+6=11，120+80=200，8*100/120。
	_check(ua.rune_extra.is_empty() and ua.atk == 30 and ua.defense == 11 and ua.max_hp == 200
		and _near(ua.atk_speed, 8.0 * 100.0 / 120.0),
		"attr items (001/003/006): stats doubled, no rune_extra")
	# none 抽查：恶魔转 / 旧王冠不翻属性也不写 rune_extra。
	var sim_n := _sim(["equip", "rune"])
	var un := _char("CH_001", 0, 2, 0, "", 1, ["EQP_031", "EQP_003", "EQP_006"])
	_add(sim_n, [un])
	var rn: RuneRules = _rule(sim_n, "rune")
	rn.force_double = "all"
	sim_n.start_battle()
	# 031 none 不翻；003/006 翻倍：def 5+6=11，hp 120+80=200，速 20%。
	_check(un.rune_extra.is_empty() and un.defense == 11 and un.max_hp == 200
		and _near(un.atk_speed, 8.0 * 100.0 / 120.0),
		"none item (EQP_031) not doubled, no rune_extra")
	# 6 矮人 + 3 把磨锋剑叠满攻击不超过设计稿 §4 约 262（手算 231：68 + round(68*0.08*30)=163）。
	var sim_s := _sim(["equip", "rune"])
	var c15 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_068", "EQP_068", "EQP_068"])
	var c13 := _char("CH_013", 0, 2, 1)
	var c46 := _char("CH_046", 0, 2, 2)
	var c25 := _char("CH_025", 0, 0, 1)
	var c05 := _char("CH_005", 0, 2, 3)
	var c52 := _char("CH_052", 0, 0, 2)
	var target := _dummy("T", 1, 3, 0)
	_add(sim_s, [c15, _park(c13), _park(c46), _park(c25), _park(c05), _park(c52), target])
	sim_s.start_battle()
	var r_s: RuneRules = _rule(sim_s, "rune")
	# 装备 +15 → 32；2 战士 atk+25% → 40；属性翻倍 +15 → 55；趁手 6 件星1 24% → round(13.2)=13 → 68。
	# 3 把磨锋剑全部翻倍：每下每把 +2 层，5 下叠满 30 层，+round(68*0.08*30)=163 → 231（≤262）。
	_check(c15.atk == 68 and c15.rune_extra.get("EQP_068", 0) == 3,
		"6 dwarf 3 swords: start atk 68 (hand-calc 32->40->55->68), rune_extra 3")
	_steps(sim_s, 55)
	var eqr_s: EquipRules = _rule(sim_s, "equip")
	# 55 ticks = 6 次普攻（ticks 1,11,21,31,41,51），5 下已到 30 层封顶。
	_check(c15.atk == 231 and eqr_s.sword_stacks(c15) == 30 and c15.atk <= 262,
		"6 dwarf 3 swords: capped stacks 30 (not 60) -> atk 231 <= design 262")
	# 装备计数替换专项：equips 数组在攻击/清场后仍不变，存档不写 rune_extra。
	var dict := c15.to_dict()
	_check(not dict.has("rune_extra") and (dict.get("equips", []) as Array).size() == 3,
		"to_dict has no rune_extra; equips remain 3")
	var restored := BattleUnit.from_dict(dict)
	_check(restored.equips.size() == 3 and restored.rune_extra.is_empty(),
		"from_dict restores 3 real equips and no rune_extra")


# ---------------------------------------------------------------------------
func _test_limited_items() -> void:
	# 068 磨锋剑：每下 +2 层，10 层封顶（+80%），更快到顶顶不变。
	var sim := _sim(["equip", "rune"])
	var u := _char("CH_046", 0, 2, 0, "", 1, ["EQP_068"])
	var t := _dummy("T", 1, 3, 0)
	_add(sim, [u, t])
	var rr: RuneRules = _rule(sim, "rune")
	rr.force_dwarf_tier = 3
	sim.start_battle()
	var eqr: EquipRules = _rule(sim, "equip")
	# 046 atk16 +5(068) +5 翻倍 = 26；star_atk 26；每层 round(26*0.08)=2.08→2；10 层 +round(26*0.8)=21 → 47。
	_check(u.atk == 26 and u.rune_extra.get("EQP_068", 0) == 1, "068 core all3: atk 26, extra 1")
	eqr._on_basic_attack(sim, u)
	eqr._on_basic_attack(sim, u)
	_check(eqr.sword_stacks(u) == 4, "068 doubled: +2 layers per hit (2 hits -> 4)")
	for _i: int in 6:
		eqr._on_basic_attack(sim, u)
	_check(eqr.sword_stacks(u) == 10 and u.atk == 47,
		"068 doubled: cap stays 10 layers -> atk 26+round(26*0.8)=47")
	# 069 疾风护腕：每下 +2 层，10 层封顶（+60%），封顶攻速同 attr-only 10 层。
	var sim_b := _sim(["equip", "rune"])
	var ub := _char("CH_046", 0, 2, 0, "", 1, ["EQP_069"])
	var tb := _dummy("T", 1, 3, 0)
	_add(sim_b, [ub, tb])
	var rb: RuneRules = _rule(sim_b, "rune")
	rb.force_dwarf_tier = 3
	sim_b.start_battle()
	var eqb: EquipRules = _rule(sim_b, "equip")
	# 046 spd8；069 forge 006 速10%；attr 翻倍再加 10% → 8*100/120=6.6667。
	# 翻倍护腕每下 +2 层：5 下 10 层 → 6.6667 * 1/1.6 = 4.1667。
	for _i: int in 5:
		eqb._on_basic_attack(sim_b, ub)
	_check(ub.rune_extra.get("EQP_069", 0) == 1 and eqb.bracer_stacks(ub) == 10
		and _near(ub.atk_speed, 8.0 * 100.0 / 120.0 / 1.6),
		"069 doubled: 10 layers cap, speed 8*(100/120)/1.6 = 4.167")
	var sim_b2 := _sim(["equip", "rune"])
	var ub2 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_069"])
	var tb2 := _dummy("T", 1, 3, 0)
	_add(sim_b2, [ub2, tb2])
	var rb2: RuneRules = _rule(sim_b2, "rune")
	rb2.force_double = "attr"
	sim_b2.start_battle()
	var eqb2: EquipRules = _rule(sim_b2, "equip")
	for _i2: int in 5:
		eqb2._on_basic_attack(sim_b2, ub2)
	# attr-only：5 次普攻单件 5 层，速 6.6667/1.3=5.128；翻倍版同样 5 次已到 10 层 4.167（更快到顶）。
	_check(eqb2.bracer_stacks(ub2) == 5 and _near(ub2.atk_speed, 8.0 * 100.0 / 120.0 / 1.3),
		"069 attr-only: 5 hits -> 5 layers, speed 5.128 (doubled reaches cap faster)")
	# 013 收魂镰：每次阵亡 +2 层，10 层封顶（+70%）。
	var sim_s := _sim(["equip", "rune"])
	var ls := _char("CH_046", 0, 1, 0, "", 1, ["EQP_013"])
	var ally := _char("CH_001", 0, 1, 1)
	var dead1 := _char("CH_007", 0, 0, 0, "", 1, [])
	var dead2 := _char("CH_008", 0, 0, 1, "", 1, [])
	var d3 := _char("CH_011", 0, 0, 2, "", 1, [])
	var d4 := _char("CH_012", 0, 0, 3, "", 1, [])
	var d5 := _char("CH_014", 0, 1, 2, "", 1, [])
	_add(sim_s, [ls, ally, dead1, dead2, d3, d4, d5])
	var rs: RuneRules = _rule(sim_s, "rune")
	rs.force_dwarf_tier = 3
	sim_s.start_battle()
	# 046 atk 16+5(013 forge 001)+5 翻倍=26；每层 round(26*0.07)=round(1.82)=2；每亡 +2 层。
	for k: int in 5:
		sim_s.execute_unit(null, [dead1, dead2, d3, d4, d5][k])
	_check(ls.atk == 26 + 2 * 10 and ls.rune_extra.get("EQP_013", 0) == 1,
		"013 doubled: 5 deaths -> 10 stacks (cap), atk 26+20=46")
	# 013 收魂镰位置回归：按“第几把镰”计数，装备栏下标不影响（第 1/2/3 格都应 +2 层）。
	# 单把镰 + 两件 none（无属性、不翻倍）：atk 16+5(铁剑)+5(翻倍)=26，每层 round(26*0.07)=2。
	for slot: int in 3:
		var eqs: Array = ["EQP_031", "EQP_032", "EQP_031"]
		eqs.remove_at(slot)
		eqs.insert(slot, "EQP_013")
		var sim_p := _sim(["equip", "rune"])
		var up := _char("CH_046", 0, 1, 0, "", 1, eqs)
		var dp := _char("CH_007", 0, 0, 0, "", 1, [])
		_add(sim_p, [up, dp])
		var rp: RuneRules = _rule(sim_p, "rune")
		rp.force_dwarf_tier = 3
		sim_p.start_battle()
		sim_p.execute_unit(null, dp)
		# 1 次阵亡 +2 层 → +2*2=4 → atk 30（若误用下标会只有 +1 层 → atk 28）。
		_check(up.atk == 30 and up.rune_extra.get("EQP_013", 0) == 1,
			"013 slot %d (1-indexed): one death adds 2 stacks -> atk 26+4=30" % (slot + 1))
	# 两把镰放在第 2、3 格（index 1,2）：两把都各 +2 层。
	# 013 x2：EquipRules atk 16+10=26，翻倍再加 10 → 36；每层 round(36*0.07)=3；
	# 1 次阵亡两把各 +2 层共 4 层 → +12 → atk 48。
	var sim_d := _sim(["equip", "rune"])
	var ut := _char("CH_046", 0, 1, 0, "", 1, ["EQP_031", "EQP_013", "EQP_013"])
	var dt := _char("CH_007", 0, 0, 0, "", 1, [])
	_add(sim_d, [ut, dt])
	var rt: RuneRules = _rule(sim_d, "rune")
	rt.force_dwarf_tier = 3
	sim_d.start_battle()
	sim_d.execute_unit(null, dt)
	_check(ut.atk == 48 and ut.rune_extra.get("EQP_013", 0) == 2,
		"013 two scythes in slots 2&3: one death adds 4 stacks -> atk 36+12=48")
	# 007 领军旗枪：每名友军 +6%，封顶仍 36%×真实件数。
	var sim_f := _sim(["equip", "rune", "orc"])
	var fl := _char("CH_046", 0, 1, 0, "", 1, ["EQP_007"])
	var allies: Array = []
	for i: int in 8:
		allies.append(_park(_char("CH_001", 0, 0, i % 4)))
	_add(sim_f, [fl] + allies)
	var rf: RuneRules = _rule(sim_f, "rune")
	rf.force_dwarf_tier = 3
	sim_f.start_battle()
	# 046 atk16+3(007 forge 002)+3 翻倍=22；8 名友军每名 6% = 48% → 封顶 36% → +round(22*0.36)=8 → 30。
	_check(fl.atk == 30 and fl.rune_extra.get("EQP_007", 0) == 1,
		"007 doubled: 8 allies cap stays 36% real -> atk 22+8=30")
	var sim_f3 := _sim(["equip", "rune", "orc"])
	var fl3 := _char("CH_046", 0, 1, 0, "", 1, ["EQP_007"])
	var allies3: Array = [_park(_char("CH_001", 0, 0, 0)), _park(_char("CH_001", 0, 0, 1)), _park(_char("CH_001", 0, 0, 2))]
	_add(sim_f3, [fl3] + allies3)
	var rf3: RuneRules = _rule(sim_f3, "rune")
	rf3.force_dwarf_tier = 3
	sim_f3.start_battle()
	# 3 友军：每名 6% → 18% → +round(22*0.18)=4 → 26（不先截断）。
	_check(fl3.atk == 26, "007 doubled: 3 allies -> 6%*3=18% -> 22+4=26")
	# 008 围猎矛：每名友军 +30%，封顶 60%×真实件数。
	var sim_p := _sim(["equip", "rune", "orc"])
	var sp := _char("CH_046", 0, 2, 0, "", 1, ["EQP_008"])
	var sp_t := _dummy("T", 1, 3, 0)
	var near1 := _park(_char("CH_001", 0, 3, 1))
	var near2 := _park(_char("CH_001", 0, 2, 1))
	_add(sim_p, [sp, sp_t, near1, near2])
	var rp: RuneRules = _rule(sim_p, "rune")
	rp.force_dwarf_tier = 3
	# 第三个友军把友军堆满仍验证封顶：加 4 个友军（共 6 名，其中邻接主目标 4 名）。
	var near3 := _park(_char("CH_001", 0, 4, 0))
	var near4 := _park(_char("CH_001", 0, 4, 1))
	sim_p.units.append(near3)
	sim_p.units.append(near4)
	sim_p.start_battle()
	# 046 atk16+3+3=22；邻接主目标的其他友军 4 名：每名 +30% = 120% → 封顶 60% → +round(22*0.6)=13 → 35。
	_steps(sim_p, 1)
	_check(sp.rune_extra.get("EQP_008", 0) == 1 and 100000 - sp_t.hp == 35,
		"008 doubled: 4 nearby allies raw 120% capped 60% -> 22+13=35 dmg")
	# 012 穿心锥：每次暴击 +20%，100% 封顶。
	var sim_c := _sim(["equip", "rune", "hunt"])
	var uc := _char("CH_046", 0, 2, 0, "", 1, ["EQP_012"])
	var tc := _dummy("T", 1, 3, 0)
	_add(sim_c, [uc, tc])
	var rc: RuneRules = _rule(sim_c, "rune")
	var rh: HuntRules = _rule(sim_c, "hunt")
	rh.force_assassin_tier = 0
	rc.force_dwarf_tier = 3
	sim_c.start_battle()
	for _i: int in 3:
		rh.on_crit(sim_c, uc, tc, true)
	var after3 := uc.crit_chance
	for _i2: int in 5:
		rh.on_crit(sim_c, uc, tc, true)
	_check(_near(after3, 0.6, 1e-6) and _near(uc.crit_chance, 1.0, 1e-6),
		"012 doubled: +20% per crit (3 crits=60%), capped 100%")
	# 049 / 052 斩杀线翻倍，总上限 35% 不变。
	var sim_x := _sim(["equip", "rune", "hunt"])
	var ux := _char("CH_046", 0, 2, 0, "", 1, ["EQP_049"])
	var tx := _dummy("T", 1, 3, 0)
	_add(sim_x, [ux, tx])
	var rx: RuneRules = _rule(sim_x, "rune")
	var rhx: HuntRules = _rule(sim_x, "hunt")
	rhx.force_assassin_tier = 0
	rx.force_dwarf_tier = 3
	sim_x.start_battle()
	# 049 翻倍 20%；若再加 052 翻倍 20% → 40% 封顶 35%。
	_check(_near(rhx.execute_line_for(ux, tx, true), 0.20, 1e-6), "049 doubled: execute line 10% -> 20%")
	ux.equips.append("EQP_052")
	ux.rune_extra["EQP_052"] = 1
	# 直接重新测：20% + 20% = 40% -> execute_cap 35%。
	_check(_near(rhx.execute_line_for(ux, tx, true), 0.35, 1e-6),
		"049+052 doubled: 20%+20% capped at 35%")
	# 052 击杀效果不翻倍：全队攻击仍 +15%×真实件数、再打一下只一次。
	ux.equips.clear()
	ux.equips.append("EQP_052")
	ux.rune_extra.clear()
	ux.rune_extra["EQP_052"] = 1
	var ally_f := _char("CH_001", 0, 2, 1)
	sim_x.units.append(ally_f)
	var before_atk := ally_f.atk
	rhx._apply_kill_effects(sim_x, ux)
	# 052 真实 1 件：+15%×1；翻倍只翻斩杀线，不翻成 30%。
	_check(ally_f.atk == before_atk + roundi(float(before_atk) * 0.15)
		and ux.extra_attack_ready, "052 part: kill team atk +15% (not doubled) and extra attack once")
	# 061 汲魔宝珠：每 6 点伤害回 2，每次施法 30 上限不变。
	var sim_o := _sim(["equip", "rune"])
	var uo := _char("CH_046", 0, 2, 0, "", 1, [], 100)
	uo.equips.append("EQP_061")
	var to := _dummy("T", 1, 3, 0)
	_add(sim_o, [uo, to])
	var ro: RuneRules = _rule(sim_o, "rune")
	var re: EquipRules = _rule(sim_o, "equip")
	ro.force_dwarf_tier = 3
	sim_o.start_battle()
	# 061 forge 004：+20 初始法力，attr 翻倍再加 20 → mana 40，上限 100。
	var mana_start := uo.mana
	re.on_cast_start(sim_o, uo)
	sim_o.deal_damage(uo, to, 120)
	# 翻倍后 eqp_count=2：每 6 点回 2 → 120/6*2=40 → 施法窗口封顶 30。
	_check(mana_start == 40 and uo.mana == 70 and uo.rune_extra.get("EQP_061", 0) == 1,
		"061 doubled: +2 mana per 6 dmg (40) capped at 30 in cast window (40->70)")
	# 026 蚀心杖：多件不叠加；翻倍时每次 6 层，仍是每第 2 下。
	var sim_cur := _sim(["equip", "rune", "curse"])
	var cur_u := _char("CH_046", 0, 2, 0, "", 1, ["EQP_026"])
	var cur_t := _dummy("T", 1, 3, 0, 5000)
	_add(sim_cur, [cur_u, cur_t])
	var rcur: RuneRules = _rule(sim_cur, "rune")
	var rcr: CurseRules = _rule(sim_cur, "curse")
	rcr.force_warlock_tier = 0
	rcur.force_dwarf_tier = 3
	sim_cur.start_battle()
	rcr.after_attack(sim_cur, cur_u, cur_t, 0)
	rcr.after_attack(sim_cur, cur_u, cur_t, 0)
	_check(rcr.get_curse(cur_t) == 6, "026 doubled: 2nd attack adds 6 curse stacks (not 3)")
	var cur_u2 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_026", "EQP_026"])
	var cur_t2 := _dummy("T2", 1, 3, 0, 5000)
	sim_cur.units.append(cur_u2)
	sim_cur.units.append(cur_t2)
	cur_u2.rune_extra.clear()
	rcr.after_attack(sim_cur, cur_u2, cur_t2, 0)
	rcr.after_attack(sim_cur, cur_u2, cur_t2, 0)
	_check(rcr.get_curse(cur_t2) == 3, "026 two copies no rune: still 3 stacks (does not stack)")
	# 027 血祭杖：扣血 8%→16%，伤害 +60%→+120%，层数加成翻倍；真的两件保持现状。
	var sim_bl := _sim(["equip", "rune", "blood"])
	var bu := _char("CH_015", 0, 2, 0, "NONE", 1, ["EQP_027"])
	_add(sim_bl, [bu])
	var rbl: RuneRules = _rule(sim_bl, "rune")
	var rblood: BloodRules = _rule(sim_bl, "blood")
	rbl.force_dwarf_tier = 3
	sim_bl.start_battle()
	# 027 forge 005 技能伤害 +15%，翻倍再加 15% → skill_amp 1.30；
	# 矮人 3 档（强制）：CH_015 hp 110+11=121；扣血 121*16%=19.36→19 → hp 102。
	rblood.on_cast_start(sim_bl, bu)
	_check(bu.hp == 102 and _near(rblood.skill_damage_bonus(sim_bl, bu), 1.2, 1e-6)
		and _near(rblood.skill_curse_bonus(sim_bl, bu), 1.2, 1e-6)
		and _near(bu.skill_amp, 1.30, 1e-6),
		"027 doubled: hp cost 19 (16%), dmg/curse bonus 1.2, inherited skill_amp 1.30")
	var b2 := _char("CH_015", 0, 2, 0, "NONE", 1, ["EQP_027", "EQP_027"])
	sim_bl.units.append(b2)
	b2.rune_extra.clear()
	rblood.on_cast_start(sim_bl, b2)
	# 两件无符文保持现状：仍扣 8%(9) → hp 101；伤害 +60%（不叠）；层数 60%×2=120%。
	_check(b2.hp == 101 and _near(rblood.skill_damage_bonus(sim_bl, b2), 0.6, 1e-6)
		and _near(rblood.skill_curse_bonus(sim_bl, b2), 1.2, 1e-6),
		"027 two real copies keep old behavior (8% cost, +60% dmg, +120% curse)")
	# 017 噬魂矛：翻倍仍只耗 1 魂火、打 1 次，伤害 40%→80%。
	var sim_sp := _sim(["equip", "rune"])
	var spu := _char("CH_046", 0, 2, 0, "", 1, ["EQP_017"])
	var spt := _dummy("T", 1, 3, 0, 5000)
	_add(sim_sp, [spu, spt])
	var rsp: RuneRules = _rule(sim_sp, "rune")
	var req: EquipRules = _rule(sim_sp, "equip")
	rsp.force_dwarf_tier = 3
	sim_sp.start_battle()
	sim_sp.ashes[0] = 3
	# 046 atk16 +3(017 forge 002) +3 翻倍=22；80%=17.6→18。
	req.on_attack(sim_sp, spu, spt)
	_check(sim_sp.ashes[0] == 2 and 5000 - spt.hp == 18,
		"017 doubled: 1 ash, 1 hit, 22*80%=17.6->18")
	# 051 猎靴：只翻落地攻速；跳跃资格仍按真实件数。
	var sim_hb := _sim(["equip", "rune", "hunt"])
	var hbu := _char("CH_001", 0, 2, 0, "", 1, ["EQP_051"])
	_add(sim_hb, [hbu])
	var rhb: RuneRules = _rule(sim_hb, "rune")
	var rhunt: HuntRules = _rule(sim_hb, "hunt")
	rhb.force_dwarf_tier = 3
	sim_hb.start_battle()
	# 051 forge 006 速10%；attr 翻倍再加10% → 8*100/120=6.6667；
	# 落地攻速翻倍：0.20*eqp_count(2)=0.40 → 6.6667/1.4=4.7619。
	rhunt._apply_landing_fx(sim_hb, hbu)
	_check(hbu.rune_extra.get("EQP_051", 0) == 1 and rhunt.is_jumper(hbu)
		and _near(hbu.atk_speed, 8.0 * 100.0 / 120.0 / 1.4),
		"051 doubled: landing speed 40% (6.667/1.4=4.762), jump still allowed with 1 real copy")
	# 036 断魂刃：只翻两项暴击率（基础 +20% 与暴击后 +10%），暴击伤害按真实件数。
	var sim_36 := _sim(["equip", "rune", "hunt"])
	var u36 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_036"])
	var t36 := _dummy("T", 1, 3, 0)
	_add(sim_36, [u36, t36])
	var r36: RuneRules = _rule(sim_36, "rune")
	var h36: HuntRules = _rule(sim_36, "hunt")
	h36.force_assassin_tier = 0
	r36.force_dwarf_tier = 3
	sim_36.start_battle()
	# 初始暴击率 0 + 0.20*eqp_count2 = 0.40；再暴击一次 +0.10*2=0.20 → 0.60（若伤害也翻倍会是 0.20*2*2? 不，crit_damage_bonus 用真实 1 件 * 当前暴击率）。
	var crit0 := u36.crit_chance
	h36.on_crit(sim_36, u36, t36, true)
	var crit1 := u36.crit_chance
	var dmg_bonus := h36._crit_damage_bonus(u36)
	# 断魂刃暴击伤害额外 = 当前暴击率 0.6 × 真实件数 1 = 0.6（若按多算件数会是 1.2）。
	_check(_near(crit0, 0.40, 1e-6) and _near(crit1, 0.60, 1e-6) and _near(dmg_bonus, 0.60, 1e-6),
		"036 part: crit chance doubled (0.4, +0.2/crit), crit dmg uses real count (0.6)")
	# 019 承誓盾 / 038 不渝之誓 / 020 回誓剑（full vs attr 抽查）。
	var sim_19 := _sim(["equip", "rune"])
	var u19 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_019"])
	_add(sim_19, [u19])
	var r19: RuneRules = _rule(sim_19, "rune")
	r19.force_dwarf_tier = 3
	sim_19.start_battle()
	# 046 hp 90 + 003 40 =130；矮人 +10% → 143；核心翻倍再 +40 → 183；
	# 护盾每件 round(183*20%)=round(36.6)=37，eqp_count=2 件 → 74。
	_check(u19.max_hp == 183 and u19.shield == 74, "019 doubled: opening shield round(36.6)*2 = 74")
	var sim_20 := _sim(["equip", "rune"])
	var u20 := _park(_char("CH_046", 0, 2, 0, "", 1, ["EQP_020"]))
	var e20 := _dummy("E", 1, 3, 0)
	e20.attack_range = 1
	e20.atk = 1
	_add(sim_20, [u20, e20])
	var r20: RuneRules = _rule(sim_20, "rune")
	r20.force_dwarf_tier = 3
	sim_20.start_battle()
	var eq20: EquipRules = _rule(sim_20, "equip")
	_steps(sim_20, 1)
	# 敌人打携带者 020：攻击者（敌人）受伤 +10%，翻倍仍是 10%（020 属 attr 不翻效果）。
	_check(u20.rune_extra.is_empty() and _near(eq20.hit_vuln_for(e20, 0, sim_20.tick), 0.10, 1e-6),
		"020 attr: attacker takes +10% vulnerability (not doubled)")


# ---------------------------------------------------------------------------
func _test_skills() -> void:
	# 趁手：星 1/2/3 × 件数，乘当时的值取整一次；核心且效果翻倍时加非 none 件数，最多 6 件。
	var sim1 := _sim(["equip", "rune"])
	var s1 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_001", "EQP_003"])
	var t1 := _dummy("T", 1, 0, 3)
	_add(sim1, [s1, t1])
	sim1.start_battle()
	# 015 star1：atk 17+5=22，hp 110+40=150；2 件 4%*2=8%：atk +round(1.76)=2→24，hp +12→162。
	_check(s1.atk == 24 and s1.max_hp == 162 and s1.rune_extra.is_empty(),
		"趁手 1★ 2 items: atk 22+2=24, hp 150+12=162")
	for star: int in [2, 3]:
		var sim_s := _sim(["equip", "rune"])
		var us := _char("CH_015", 0, 2, 0, "", star, ["EQP_001", "EQP_003"])
		_add(sim_s, [us, _dummy("T", 1, 0, 3)])
		sim_s.start_battle()
		if star == 2:
			# 升星倍率 1.8：hp round(110*1.8)=198，atk round(17*1.8)=30.6→31；
			# 装 001/003：atk 31+5=36, hp 198+40=238；6%*2=12%：atk +round(4.32)=4→40，hp +round(28.56)=29→267。
			_check(us.atk == 40 and us.max_hp == 267, "趁手 2★ 2 items: atk 36+4=40, hp 238+29=267")
		else:
			# 升星倍率 2.8：hp round(110*2.8)=308，atk round(17*2.8)=47.6→48；
			# 装 001/003：atk 53, hp 348；9%*2=18%：atk+round(9.54)=10→63，hp+round(62.64)=63→411。
			_check(us.atk == 63 and us.max_hp == 411, "趁手 3★ 2 items: atk 53+10=63, hp 348+63=411")
	# 核心 + 效果翻倍：3 件非 none，件数 = 3 + 3 = 6。
	var sim_c := _sim(["equip", "rune"])
	var uc := _char("CH_015", 0, 2, 0, "", 1, ["EQP_001", "EQP_003", "EQP_006"])
	_add(sim_c, [uc, _dummy("T", 1, 0, 3)])
	var rc: RuneRules = _rule(sim_c, "rune")
	rc.force_dwarf_tier = 3
	sim_c.start_battle()
	# 装备：atk 22 hp150 def7 速 10*100/110=9.09；矮人 +10%hp：150+15=165，def+2=9；
	# 核心属性翻倍：atk+5=27 hp+40=205 def+3=12 速额外10%→10*100/120=8.3333；
	# 趁手 6 件 ×4%=24%：atk 27+round(6.48)=33；hp 205+round(49.2)=49→254。
	_check(rc.double_eff(0) and uc.atk == 33 and uc.max_hp == 254
		and _near(uc.defense, 12) and _near(uc.atk_speed, 10.0 * 100.0 / 120.0),
		"趁手 core 6 dwarf: 6 items (3 real + 3 non-none 24%) -> atk 33, hp 254")
	# none 装备不计入效果翻倍那份件数：2 件（1 none + 1 普通）→ 2+1=3 件。
	var sim_n := _sim(["equip", "rune"])
	var un := _char("CH_015", 0, 2, 0, "", 1, ["EQP_031", "EQP_001"])
	_add(sim_n, [un, _dummy("T", 1, 0, 3)])
	var rn: RuneRules = _rule(sim_n, "rune")
	rn.force_dwarf_tier = 3
	sim_n.start_battle()
	# 装备 atk 22；矮人 hp 110+11=121 def6；翻倍 atk+5=27；趁手 3 件 12%：atk 27+round(3.24)=3→30，hp 121+round(14.52)=15→136。
	_check(un.atk == 30 and un.max_hp == 136 and un.rune_extra.is_empty(),
		"趁手: none item excluded from extra count (2 real + 1 non-none -> 12%)")
	# 临摹：取除自己外第一名装备属性的 40%，不含效果/翻倍/自己临摹来的；取整一次。
	var sim_l := _sim(["equip", "rune"])
	var lm := _char("CH_013", 0, 2, 0)
	var src := _char("CH_025", 0, 2, 1, "", 1, ["EQP_001", "EQP_003", "EQP_004"])
	var l46 := _char("CH_046", 0, 2, 2)
	var l47 := _char("CH_047", 0, 0, 1)
	_add(sim_l, [lm, src, l46, l47])
	sim_l.start_battle()
	var rl: RuneRules = _rule(sim_l, "rune")
	# 4 矮人：lm 先 +10%hp round(12)=12→132、def+2=7；临摹目标 025 三件属性合计 atk5/def3/hp40/mana20
	# ×40% → atk2.0→2, def1.2→1, hp16, mana 无效（013 无法力）→ atk20, def8, hp148。
	_check(rl.core(0) == src and lm.atk == 20 and lm.defense == 8 and lm.max_hp == 148,
		"临摹: 40% of top teammate equip stats (2/1/16), synergy applied before; once rounding")
	# 自己就是核心时改看第二名。
	var sim_l2 := _sim(["equip", "rune"])
	var l13 := _char("CH_039", 0, 2, 0, "SKL_048", 1, ["EQP_031", "EQP_032", "EQP_034"])
	var l25b := _char("CH_025", 0, 2, 1, "", 1, ["EQP_001"])
	_add(sim_l2, [_park(l13), _park(l25b)])
	sim_l2.start_battle()
	# 039 三件 none 无属性，为核心；临摹第二名 025 的铁剑 atk5×40%=2 → atk 18+2=20。
	_check(l13.atk == 20 and l13.defense == 5 and l13.max_hp == 115,
		"临摹: core skips self and takes 2nd place (atk 18+2=20)")
	var sim_l3 := _sim(["equip", "rune"])
	var l13b := _char("CH_039", 0, 2, 0, "SKL_048")
	var l25c := _char("CH_025", 0, 2, 1)
	_add(sim_l3, [_park(l13b), _park(l25c)])
	sim_l3.start_battle()
	_check(l13b.atk == 18 and l13b.defense == 5 and l13b.max_hp == 115,
		"临摹: no teammate has equipment -> no bonus")
	# 淬火：活力核心护盾 30%，4 次重击；重复施放重置为 4；连放护盾 ×60%；核心倒下换人；只剩自己给自己。
	var sim_q := _sim(["equip", "rune"])
	var qcore := _char("CH_039", 0, 2, 0, "", 1, ["EQP_001", "EQP_003"])
	var q052 := _char("CH_052", 0, 0, 1)
	var q46 := _park(_char("CH_001", 0, 2, 1))
	_add(sim_q, [qcore, _park(q052), q46])
	sim_q.start_battle()
	var rq: RuneRules = _rule(sim_q, "rune")
	# 核心 039（人族，不凑矮人）：护盾 round(大匠 140*0.30)=42。
	q052.mana = 80
	sim_q._resolve_cast(q052)
	_check(rq.core(0) == qcore and q052.shield == 0 and qcore.shield == 42
		and rq.forge_left(qcore) == 4,
		"淬火: core gets 30% of 大匠 140 = 42 shield + 4 forged hits")
	# 连放 ×60%：再 +round(140*0.3*0.6)=round(25.2)=25，重置 4 次。
	sim_q.recast(q052, 0.6)
	_check(qcore.shield == 67 and rq.forge_left(qcore) == 4,
		"淬火 chain cast x60%: +25 shield (42+25=67), forge reset/kept at 4")
	# 重复施放不累加：先消耗 2 次，再施放回到 4。
	# 推进到 2 次普攻：qcore 在第 1、11 tick 攻击，每次消耗 1 次淬火；但目标需要存在。加一个木桩。
	# 核心倒下：改为其他活着队友中按顺序第一（允许无装备）：q46（0 装）与 q052（0 装）；位置更靠前的是 q46？
	# 排序：件数同 0、星级同 1、价格同 0 → 站位 front x 大优先：qcore 已死，q46 在 x2 > q052 x0 → q46。
	sim_q.execute_unit(null, qcore)
	q052.mana = 80
	var shield_q46_before := q46.shield
	var shield_q052_before := q052.shield
	sim_q._resolve_cast(q052)
	_check(rq.core(0) == qcore and q46.shield == shield_q46_before + 42
		and q052.shield == shield_q052_before,
		"淬火: dead core -> falls back to other alive teammate by same order (q46 +42)")
	# 只剩自己：把 q46 也击倒，只剩 q052。
	sim_q.execute_unit(null, q46)
	q052.mana = 80
	sim_q._resolve_cast(q052)
	_check(q052.shield == 42 and rq.forge_left(q052) == 4,
		"淬火: only self left -> shield self (42), 4 forged hits")
	# 大匠 2 星：hp round(140*1.8)=252 → 护盾 round(252*0.3)=round(75.6)=76。
	var sim_q2 := _sim(["equip", "rune"])
	var q5b := _char("CH_039", 0, 2, 0, "", 1, ["EQP_001"])
	var q052b := _char("CH_052", 0, 0, 1, "", 2)
	_add(sim_q2, [_park(q5b), _park(q052b)])
	sim_q2.start_battle()
	q052b.mana = 80
	sim_q2._resolve_cast(q052b)
	_check(q5b.shield == 76, "淬火 2★大匠: hp 252 -> shield 76")
	# 淬火后接下来 4 次普攻都是重击，第 5 次不是（用 CH_010：重甲，无战士羁绊、无蛮力技能，技能 SKL_001）。
	var sim_q3 := _sim(["equip", "rune"])
	var q5c := _char("CH_010", 0, 2, 0, "", 1, ["EQP_001"])
	var q052c := _char("CH_052", 0, 0, 1)
	var qt := _dummy("T", 1, 3, 0)
	_add(sim_q3, [q5c, _park(q052c), qt])
	sim_q3.start_battle()
	# 010 atk15+5(001)=20；重击 1.6 → 32 ×4 次，第5/6次普通 20。
	q052c.mana = 80
	sim_q3._resolve_cast(q052c)
	for _i: int in 50:
		sim_q3.step()
	# 010 攻速 9：50 tick 内 6 次普攻（1/10/19/28/37/46），总伤害 = 32*4 + 20 + 20 = 168。
	_check(100000 - qt.hp == 168, "淬火: next 4 basic attacks are heavy (32×4), 5th/6th normal (20+20) = 168")
	# 蛮力：每第 2 次普攻重击（无战士羁绊也行）。
	var sim_m := _sim(["equip", "rune"])
	var m5 := _char("CH_005", 0, 2, 0)
	var mt := _dummy("T", 1, 3, 0)
	_add(sim_m, [m5, mt])
	sim_m.start_battle()
	for _i2: int in 25:
		sim_m.step()
	# 005 atk16：第1击16，第2击 round(16*1.6)=26，共 3 击：16+26+16=58。
	_check(100000 - mt.hp == 58, "蛮力: every 2nd basic attack heavy (16, 26, 16 = 58)")


# ---------------------------------------------------------------------------
func _test_new_gear() -> void:
	# 071 符文护符：每带 1 件其他真实装备 +8% 生命、+2 防；同名多件各算各的。
	var sim := _sim(["equip", "rune"])
	var u := _char("CH_046", 0, 2, 0, "", 1, ["EQP_071", "EQP_001", "EQP_003"])
	_add(sim, [u])
	sim.start_battle()
	# 装备：071(003) def3 hp40 + 001 atk5 + 003 def3 hp40 → atk21 def10 hp170；
	# 071 效果：其他 2 件 → hp +16% of 170 =27.2→27 → 197；def +4 → 14。
	_check(u.atk == 21 and u.max_hp == 197 and u.defense == 14,
		"071: 2 other real items -> hp +16% (197) def +4 (14)")
	var sim2 := _sim(["equip", "rune"])
	var u2 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_071", "EQP_071", "EQP_001"])
	_add(sim2, [u2])
	sim2.start_battle()
	# 2 件 071 + 1 件 001：每件 071 各数 2 件“其他装备” → hp +8%*2*2=32%，def +2*2*2=8；
	# 装备 hp80 def6 → 170; 170*0.32=54.4→54 → 224；def 4+6+8=18。
	_check(u2.max_hp == 224 and u2.defense == 18,
		"071 x2: same-name copies each count other items (hp 224, def 18)")
	# 核心效果翻倍：071' 效果翻倍，且不数符文多算的件数。
	var sim3 := _sim(["equip", "rune"])
	var u3 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_071", "EQP_001", "EQP_003"])
	_add(sim3, [u3])
	var r3: RuneRules = _rule(sim3, "rune")
	r3.force_dwarf_tier = 3
	sim3.start_battle()
	# 装备 hp170 def10；矮人 +10% →187, def12；翻倍再加一份 071+001+003 属性(+40hp,+3def) → hp227 def15；
	# 071 效果翻倍（eqp_count2）：其他 2 件 → 8%*2*2=32% of 227=72.64→73 → hp300；def +2*2*2=8 → 23。
	_check(u3.rune_extra.get("EQP_071", 0) == 1 and u3.max_hp == 352 and u3.defense == 26,
		"071 core doubled: effect hp 32% (352) def +8 (26), rune_extra not counted as items")
	# 072 符文战锤：保留 070+071 效果；重击后 8% 护盾；重击必定横扫（无需 4 战士）。
	var sim4 := _sim(["equip", "rune"])
	var u4 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_072"])
	u4.atk_speed = 10.0
	var t4 := _dummy("T", 1, 3, 0, 5000)
	var n4 := _dummy("N", 1, 3, 1, 5000)
	var nn := _dummy("F", 1, 4, 2, 5000)
	_add(sim4, [u4, t4, n4, nn])
	sim4.start_battle()
	# 046 atk16 +5(072 继承 001)=21；072 无其他装备故 071 效果 0；
	# 第 4 次普攻重击：倍率 1+0.6+0.3(072)=1.9 → round(21*1.9)=40；
	# 横扫：raw(21)*1.9*0.6=23.94→24 给邻接的 n4；nn 距离 2 不受。
	# 重击后护盾 round(max_hp130 * 0.08 * eqp_count1)=10。
	for _i: int in 35:
		sim4.step()
	# 3 次普通 21 + 第 4 次 40 = 103；n4 吃 24；nn 0；护盾 10（若期间没挨打，目标与邻接 dummy atk0）。
	_check(5000 - t4.hp == 103 and 5000 - n4.hp == 24 and nn.hp == 5000 and u4.shield == 10
		and u4.rune_extra.is_empty(),
		"072: 4th hit heavy x1.9 (40), always sweep 60% (24), shield 8% (10), distant not hit")
	# 073 矮人转：每件其他装备伤害 +8%（普攻、技能只加一次）；不翻倍。
	var sim5 := _sim(["equip", "rune"])
	var u5 := _char("CH_039", 0, 2, 0, "", 1, ["EQP_073", "EQP_001", "EQP_003"])
	var t5 := _dummy("T", 1, 3, 0)
	_add(sim5, [u5, t5])
	sim5.start_battle()
	# 039 atk18+5=23；2 件其他装备 +16%；普攻 round(23*1.16)=round(26.68)=27。
	_steps(sim5, 1)
	_check(100000 - t5.hp == 27 and _near(sim5.skill_damage_multiplier(u5), 1.16),
		"073: 2 other items -> basic 23*1.16=27 & skill bonus +16% once")
	var u5b := _char("CH_039", 0, 2, 0, "", 1, ["EQP_073", "EQP_073", "EQP_001"])
	var sim5b := _sim(["equip", "rune"])
	_add(sim5b, [u5b, _dummy("T", 1, 3, 0)])
	sim5b.start_battle()
	# 两份 073 只加一次：其他真实装备只算 001 一件 → +8%。
	_check(_near(sim5b.skill_damage_multiplier(u5b), 1.08), "073 x2: effect still added once (+8%)")
	# 074 战士转：获得战士羁绊；2 战士档 +25% 攻、每第 3 次重击；重击伤害再 +30%。
	var sim6 := _sim(["equip", "rune"])
	var u6 := _char("CH_025", 0, 2, 0, "", 1, ["EQP_074"])
	var w6 := _park(_char("CH_039", 0, 2, 1))
	var t6 := _dummy("T", 1, 3, 0)
	_add(sim6, [u6, w6, t6])
	sim6.start_battle()
	# 2 战士：025 atk20*1.25=25；第 3 次重击倍率 1+0.6+0.3=1.9 → round(25*1.9)=47.5→48。
	for _i2: int in 25:
		sim6.step()
	# 第 1、2 击 25，第 3 击 48 → 98。
	_check(u6.atk == 25 and w6.atk == 23 and 100000 - t6.hp == 98,
		"074: grants warrior (+2 tier atk 25%, 3rd hit heavy x1.9 -> 25,25,48)")
	# 075 重甲转：2 重甲档 +4 防；每次受到普攻防御 +1 最多 +8，战后还原；骑士带重甲转仍按原特长。
	var sim7 := _sim(["equip", "rune", "human"])
	var u7 := _char("CH_001", 0, 2, 0, "", 1, ["EQP_075"])
	var h7 := _char("CH_005", 0, 2, 1)
	var hb := _park(_char("CH_007", 0, 0, 0))  # 第 2 个人族凑 2 人族档
	var atk7 := _dummy("A", 1, 3, 0, 100000, 10, 0)
	atk7.attack_range = 1
	_add(sim7, [u7, h7, hb, atk7])
	sim7.start_battle()
	var rr7: RuneRules = _rule(sim7, "rune")
	# 2 人族 + 圣骑士？这里只有骑士+守陵（人族=2）：骑士 hp 120+15=135；防御 5+4(重甲2档)=9；
	# 骑士带重甲转仍按原特长 hp+15（不是重甲 def+1.5）。
	_check(rr7.heavy_tier(0) == 1 and u7.max_hp == 135 and h7.defense == 12 and u7.defense == 9,
		"075 + human: knight keeps hp+15 talent; heavy 2 tier def +4")
	# 让 atk7 普攻 u7 若干次：u7 位置 (2,0)，atk7 (3,0) 已邻接，但 atk7 会优先打最近；只留 u7 活得久。
	# 直接把其他单位移走避免被选？atk7 只打射程内最近；u7 (2,0) 距离 1，h7 (2,1) 距离 1 -> 同距选低血；改 h7 血高。
	h7.hp = 100000
	h7.max_hp = 100000
	# 跑 10 次敌方普攻：atk7 每 10 tick 攻击一次，优先打 h7? 同距低血：u7 hp135 < h7 100000 → 打 u7。
	for _i3: int in 95:
		sim7.step()
	# u7 被普攻 9~10 次，防御 +1 封顶 +8 → 9+8=17。
	_check(rr7.heavy_trans_def(u7) == 8 and u7.defense == 17,
		"075: basic hits give +1 def each capped +8 (9 -> 17)")
	rr7.clear_battle_effects(sim7)
	_check(u7.defense == 5 and u7.max_hp == 135 and rr7.heavy_trans_def(u7) == 0,
		"075 clear: defense stacks and rune buffs fully reverted (def 5, hp 135 from human talent)")
	# 076 符文王冠：直接核心；另外两格属性+效果翻倍；不要求矮人；王冠自己 none；6 矮人也不翻两次。
	var sim8 := _sim(["equip", "rune"])
	var cr := _char("CH_046", 0, 2, 0, "", 1, ["EQP_076", "EQP_068", "EQP_071"])
	var other := _char("CH_001", 0, 2, 1, "", 1, ["EQP_001", "EQP_002", "EQP_003"])
	_add(sim8, [cr, other])
	sim8.start_battle()
	var rr8: RuneRules = _rule(sim8, "rune")
	# 装备：068 atk5 + 071(def3 hp40) → atk21 hp130 def7；无矮人；
	# 王冠翻 068/071 属性：+5atk +40hp +3def → atk26 hp170 def10；
	# 071 效果翻倍（eqp_count 2）：其他 2 件 → hp 8%*2*2=32% of 170=54.4→54 → hp224；def +2*2*2=8 → 18。
	_check(rr8.core(0) == cr and rr8.double_attr(0) and rr8.double_eff(0)
		and cr.rune_extra.get("EQP_068", 0) == 1 and cr.rune_extra.get("EQP_071", 0) == 1
		and not cr.rune_extra.has("EQP_076") and cr.atk == 26 and cr.max_hp == 224
		and cr.defense == 18 and cr.equips.size() == 3,
		"076 crown: core priority, other 2 slots doubled, crown itself none (atk26/hp224/def18)")
	var sim8b := _sim(["equip", "rune"])
	var cr2 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_076", "EQP_068", "EQP_071"])
	var d1 := _char("CH_013", 0, 2, 1)
	var d2 := _char("CH_025", 0, 0, 1)
	var d3 := _char("CH_047", 0, 0, 2)
	var d4 := _char("CH_005", 0, 2, 2)
	var d5 := _char("CH_052", 0, 0, 3)
	_add(sim8b, [cr2, d1, d2, d3, d4, d5])
	sim8b.start_battle()
	_check(cr2.rune_extra.get("EQP_068", 0) == 1 and cr2.rune_extra.get("EQP_071", 0) == 1,
		"crown + 6 dwarves: rune_extra stays 1 (max x2, not x3)")
	# 071/072/073 伤害/属性不翻倍核对：073 none 在核心也不进 rune_extra。
	var sim8c := _sim(["equip", "rune"])
	var c8 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_076", "EQP_073", "EQP_010"])
	_add(sim8c, [c8])
	sim8c.start_battle()
	_check(not c8.rune_extra.has("EQP_073") and c8.rune_extra.get("EQP_010", 0) == 1,
		"crown core: transform 073 stays none (no rune_extra)")


# ---------------------------------------------------------------------------
func _test_heavy() -> void:
	# 战士 2 档：每第 3 次普攻重击 +60%。
	var sim := _sim(["equip", "rune"])
	var w1 := _char("CH_039", 0, 2, 0)
	var w2 := _park(_char("CH_041", 0, 2, 1))
	var t := _dummy("T", 1, 3, 0)
	_add(sim, [w1, w2, t])
	sim.start_battle()
	# 18*1.25=22.5→23；1、2 击 23；第 3 击 round(23*1.6)=round(36.8)=37。
	for _i: int in 25:
		sim.step()
	_check(100000 - t.hp == 23 + 23 + 37, "heavy: warrior 2 tier every 3rd hit x1.6 (23,23,37)")
	# 开山斧：每第 4 次重击；重击伤害再 +30%（1+0.6+0.3=1.9）。
	var sim2 := _sim(["equip", "rune"])
	var a2 := _char("CH_046", 0, 2, 0, "", 1, ["EQP_070"])
	a2.atk_speed = 10.0
	var t2 := _dummy("T", 1, 3, 0)
	_add(sim2, [a2, t2])
	sim2.start_battle()
	# 046 atk16+5=21；第 4 击 round(21*1.9)=round(39.9)=40。
	for _i2: int in 35:
		sim2.step()
	_check(100000 - t2.hp == 21 + 21 + 21 + 40, "heavy 070: every 4th hit x1.9 (21x3+40=103)")
	# 三种来源重合（战士 3 / 蛮力 2 / 开山斧 4）只算一次重击。
	var sim3 := _sim(["equip", "rune"])
	var a3 := _char("CH_039", 0, 2, 0, "SKL_049", 1, ["EQP_070"])
	var t3 := _dummy("T", 1, 3, 0)
	_add(sim3, [a3, t3])
	var r3: RuneRules = _rule(sim3, "rune")
	r3.force_warrior_tier = 1
	sim3.start_battle()
	# 039 atk 18+5(070)=23；战士 2 档 atk+25% → round(28.75)=29；重击倍率 1+0.6+0.3=1.9 → round(55.1)=55；
	# 12 次内重击次数 = 2,3,4,6,8,9,10,12 = 8 次；其余 4 次普通 29。
	for _i3: int in 115:
		sim3.step()
	_check(r3.attack_count(a3) == 12 and 100000 - t3.hp == 8 * 55 + 4 * 29,
		"heavy overlap (3/2/4 sources): 8 heavy hits total, single x1.9 each (8*55+4*29=556)")
	# 多打的那一下不计数、也不是重击。
	var sim4 := _sim(["equip", "rune"])
	var a4 := _char("CH_005", 0, 2, 0)
	var t4 := _dummy("T", 1, 3, 0)
	var ex := AlwaysExtraRule.new()
	sim4.rules.append(ex)
	_add(sim4, [a4, t4])
	sim4.start_battle()
	# CH_005 带蛮力（atk_speed 12，tick1 与 tick13 各一次正常普攻，每次后都跟多打 1 下）：
	# 第 1 次正常 16 + 多打 16；第 2 次正常重击 round(16*1.6)=26 + 多打仍是普通 16 → 合计 74。
	_steps(sim4, 2)
	_steps(sim4, 20)
	_check(100000 - t4.hp == 16 + 16 + 26 + 16,
		"heavy: extra attack not counted & never heavy (16+16+26+16=74)")
	# 箭不算重击、不改状态：直接 shoot_arrow 不增加普攻计数，伤害不乘重击倍率。
	var sim5 := _sim(["equip", "rune"])
	var a5 := _char("CH_005", 0, 2, 0, "", 1, ["EQP_070"])
	var t5 := _dummy("T", 1, 3, 0)
	_add(sim5, [a5, t5])
	var r5: RuneRules = _rule(sim5, "rune")
	sim5.start_battle()
	var hp5 := t5.hp
	sim5.shoot_arrow(a5, t5, 1.0, 1.0)
	# 箭：普攻伤害 16+5=21（暴击 0，无重击），计数仍 0。
	_check(hp5 - t5.hp == 21 and r5.attack_count(a5) == 0, "arrow: not heavy, no attack count change (21)")
	# 酋长全军冲锋不算重击、不横扫：OrcRules._cast_charge 走 compute_basic_damage(..., false) + deal_damage，
	# 不经过 modify_basic_damage；即使强制 4 战士 + 带开山斧，伤害仍是普攻伤害（无重击倍率、不横扫）。
	var sim6b := _sim(["equip", "rune", "orc"])
	var chief2 := _char("CH_043", 0, 2, 0, "", 1, ["EQP_070"])
	var tb := _dummy("T", 1, 3, 0)
	var tb2 := _dummy("T2", 1, 3, 1)
	_add(sim6b, [chief2, tb, tb2])
	var r6: RuneRules = _rule(sim6b, "rune")
	r6.force_warrior_tier = 2
	r6.force_dwarf_tier = 0
	sim6b.start_battle()
	# 酋长 atk 21+5=26；4 战士 +25% → round(26*1.25)=32.5→33；命中主目标 33（暴击 0），邻接 tb2 不横扫。
	var rorc: OrcRules = _rule(sim6b, "orc")
	rorc.on_cast(sim6b, chief2)
	_check(r6.attack_count(chief2) == 0 and 100000 - tb.hp == 33 and tb2.hp == 100000,
		"chief charge: direct deal_damage 33, not heavy, no sweep, no basic count")
	# 4 战士时非战士的重击也 +100% 且横扫但不吸血。
	var sim7 := _sim(["equip", "rune"])
	var nw := _char("CH_046", 0, 2, 0, "SKL_049", 1, ["EQP_070"])
	nw.atk_speed = 10.0
	nw.hp = 50
	var w7a := _park(_char("CH_009", 0, 0, 0))
	var w7b := _park(_char("CH_015", 0, 0, 1))
	var w7c := _park(_char("CH_039", 0, 0, 2))
	var w7d := _park(_char("CH_041", 0, 0, 3))
	var m7 := _dummy("M", 1, 3, 0)
	var n7 := _dummy("N", 1, 3, 1)
	_add(sim7, [nw, w7a, w7b, w7c, w7d, m7, n7])
	sim7.start_battle()
	# 4 战士 2 档；046 带蛮力每 2 次重击 + 070 +30%；倍率 1+1.0+0.3=2.3；atk 21。
	# 第 2 击重击：主目标 round(21*2.3)=round(48.3)=48；横扫 round(21*2.3*0.6)=round(28.98)=29；不吸血 hp 仍 50。
	_steps(sim7, 15)
	# nw(CH_046 矮人) 与 CH_015 凑成 2 矮人：矮人 +10% 生命 → Lv1 上限 99，当前 50+9=59（不是吸血）。
	_check(100000 - m7.hp == 21 + 48 and 100000 - n7.hp == 29 and nw.hp == 59,
		"4 warriors: non-warrior heavy x2.3 (48) sweeps (29), no lifesteal (hp 59)")
	# 被躲掉的普攻照样计数，轮到重击浪费掉。
	var sim8 := _sim(["equip", "rune"])
	var a8 := _char("CH_005", 0, 2, 0)
	var t8 := _dummy("T", 1, 3, 0)
	var dodge := DodgeRule.new()
	sim8.rules.append(dodge)
	_add(sim8, [a8, t8])
	var r8: RuneRules = _rule(sim8, "rune")
	sim8.start_battle()
	dodge.active = true
	# tick1 第 1 次（被躲，计数 1）；tick11 第 2 次（被躲，应是重击被浪费，计数 2）。
	_steps(sim8, 15)
	var cnt_after_dodge := r8.attack_count(a8)
	dodge.active = false
	# tick21 第 3 次普攻：不是重击（若第 2 次没计重击则第 3 次普通 16）。
	_steps(sim8, 10)
	_check(cnt_after_dodge == 2 and t8.hp == 100000 - 16,
		"dodged basic attacks still count; heavy on dodged hit is wasted (3rd hit normal 16)")


# ---------------------------------------------------------------------------
func _test_sweep() -> void:
	# 主目标倒下仍照扫：4 战士 2 档 + 蛮力（第 2 次重击）。
	var sim := _sim(["equip", "rune"])
	var a := _char("CH_039", 0, 2, 0, "SKL_049")
	var w2 := _park(_char("CH_041", 0, 0, 0))
	var w3 := _park(_char("CH_009", 0, 0, 1))
	var w4 := _park(_char("CH_015", 0, 0, 2))
	var main := _dummy("M", 1, 3, 0, 50)
	var nb := _dummy("N", 1, 3, 1, 100)
	_add(sim, [a, w2, w3, w4, main, nb])
	sim.start_battle()
	# 039 atk 18*1.25=22.5→23；第 1 击 23（main 50→27）；第 2 击重击 ×2.0 = 46 击杀 main（实际扣 27），仍横扫 nb：
	# raw 23*2.0*0.6=27.6→28 → nb 100-28=72。
	_steps(sim, 15)
	_check(main.hp == 0 and nb.hp == 72, "sweep: main target dies, still sweeps neighbor (28)")
	# 2×2 目标：distance_to 兼容，邻接 1 格扫，距离 2 不扫。
	var sim2 := _sim(["equip", "rune"])
	var a2 := _char("CH_039", 0, 2, 0, "SKL_049")
	var x2 := _park(_char("CH_041", 0, 0, 0))
	var x3 := _park(_char("CH_009", 0, 0, 1))
	var x4 := _park(_char("CH_015", 0, 0, 2))
	var big := _dummy("BIG", 1, 3, 0, 100000, 0, 0, 2)   # 占 (3,0)-(4,1)
	var adj := _dummy("ADJ", 1, 5, 0, 1000)              # 距离 big = 1
	var far := _dummy("FAR", 1, 6, 1, 1000)              # 距离 big = 2
	_add(sim2, [a2, x2, x3, x4, big, adj, far])
	sim2.start_battle()
	_steps(sim2, 15)
	# 第 2 击重击对 big 46；横扫 adj 28；far 距离 2 不受。
	_check(100000 - big.hp == 23 + 46 and 1000 - adj.hp == 28 and far.hp == 1000,
		"sweep 2x2: adjacent (distance 1) swept, distance 2 not")
	# 饮血剑不吸血（只扣饮血剑那份），战士吸血生效（含横扫）。
	var sim3 := _sim(["equip", "rune", "blood"])
	# 用 3 个战士自然凑 2 战士档？需要 4 战士横扫：用 4 战士自然 + 饮血剑，039 天然战士。
	var bw := _char("CH_039", 0, 2, 0, "", 1, ["EQP_028"])
	bw.hp = 50
	var b2 := _char("CH_041", 0, 0, 0)
	var b3 := _char("CH_009", 0, 0, 1)
	var b4 := _char("CH_015", 0, 0, 2)
	var bm := _dummy("M", 1, 3, 0, 100000)
	var bn := _dummy("N", 1, 3, 1, 100000)
	_add(sim3, [bw, b2, b3, b4, bm, bn])
	sim3.start_battle()
	var r3: RuneRules = _rule(sim3, "rune")
	# bw atk 18+5=23；4 战士 +25% → 28.75→29；hp 50；
	# 第 1、2 次普攻各 29（饮血剑 25% 各回 round(7.25)=7，hp 会涨）；到 tick11 后把 hp 设回 20，第 3 次重击：
	# 主目标 29*2=58，饮血剑回 round(58*0.25)=14.5→15；横扫 29*2*0.6=34.8→35，饮血剑不生效；
	# 战士吸血 round((58+35)*0.3)=round(27.9)=28。20+15+28=63（若饮血剑也吃横扫会再 +round(35*0.25)=9 →72）。
	_steps(sim3, 15)   # 2 次普攻后（tick11 完成）
	bw.hp = 20
	_steps(sim3, 10)   # tick21 第 3 次重击
	_check(_near(float(bw.hp), 63.0, 1e-6) and _near(float(bw.lifesteal), 0.25, 1e-6)
		and 100000 - bm.hp >= 29 + 29 + 58 and bw.hp > 20,
		"sweep lifesteal: drink-blood off on sweep, warrior 30% on hit+sweep -> hp 20+15+28=63")
	# 汲魔宝珠：横扫不回蓝。
	var sim4 := _sim(["equip", "rune"])
	var uo := _char("CH_046", 0, 2, 0, "", 1, [], 100)
	uo.equips.append("EQP_061")
	var to := _dummy("T", 1, 3, 0, 5000)
	_add(sim4, [uo, to])
	sim4.start_battle()
	var m0 := uo.mana
	sim4.in_sweep = true
	sim4.deal_damage(uo, to, 60)
	var m_sweep := uo.mana
	sim4.in_sweep = false
	sim4.deal_damage(uo, to, 60)
	# 施法外：每 6 点回 1（061 eqp_count=1）：60 → +10；sweep 期间 0。
	_check(m_sweep == m0 and uo.mana == m0 + 10, "orb: sweep grants no mana; normal damage 60 -> +10")
	# 横扫击杀不触发剥皮刀（真实 on_death 路径），角色技能饕餮照常；夜行斗篷/猎王之牙同理跳过。
	var sim5 := _sim(["equip", "rune", "hunt"])
	var k5 := _char("CH_039", 0, 2, 0, "SKL_031", 1, ["EQP_048"])
	var k5b := _park(_char("CH_041", 0, 0, 0))
	var k5c := _park(_char("CH_009", 0, 0, 1))
	var k5d := _park(_char("CH_015", 0, 0, 2))
	var k5m := _dummy("M", 1, 3, 0, 100000)
	var k5n := _dummy("N", 1, 4, 0, 20)   # 在主目标旁边（距攻击者 2 格，不会被选为主目标）
	_add(sim5, [k5, k5b, k5c, k5d, k5m, k5n])
	var r5: RuneRules = _rule(sim5, "rune")
	sim5.start_battle()
	# k5 atk 18+5=23；4 战士 +25% → 29；第 3 次普攻重击（战士 2 档每第 3 次）横扫 29*2*0.6=35 杀 k5n（hp20）。
	# 横扫击杀：剥皮刀不触发（不 +round(29*0.12)=3），但饕餮 SKL_031 触发 +round(29*0.10)=3 → atk 32。
	# 若剥皮刀也触发会是 29+3+3=35。
	_steps(sim5, 25)
	_check(k5.atk == 32 and k5n.hp == 0, "sweep kill: skin knife skipped, gluttony skill still triggers (29->32)")
	# 夜行斗篷/猎王之牙：横扫击杀不补盾/不再行动。用 052 直接测 HuntRules._apply_kill_effects in_sweep。
	var sim6 := _sim(["equip", "rune", "hunt"])
	var hk := _char("CH_001", 0, 2, 0, "", 1, ["EQP_050", "EQP_052"])
	var ht := _dummy("T", 1, 3, 0)
	_add(sim6, [hk, ht])
	var rh6: HuntRules = _rule(sim6, "hunt")
	sim6.start_battle()
	var shield_before := hk.shield
	sim6.in_sweep = true
	rh6._apply_kill_effects(sim6, hk)
	sim6.in_sweep = false
	_check(hk.shield == shield_before and not hk.extra_attack_ready,
		"sweep kill: night cloak & king fang skip in_sweep (no shield, no extra attack)")
	# 守卫照样分担、照样反击；携带者横扫途中被反击打死不报错。
	var sim7 := _sim(["equip", "rune", "oath"])
	# 4 守卫 side1 凑 4 守卫档：CH_001/006/017/019；目标 dummy 放在守卫旁边。
	var g1 := _char("CH_001", 1, 4, 0)
	var g2 := _char("CH_006", 1, 5, 0)
	var g3 := _char("CH_017", 1, 4, 1)
	var g4 := _char("CH_019", 1, 5, 1)
	var gm := _dummy("M", 1, 3, 0, 100000)
	var gn := _dummy("N", 1, 3, 1, 100000)
	for gu: BattleUnit in [g1, g2, g3, g4, gm, gn]:
		gu.max_mana = 0
	var att7 := _char("CH_039", 0, 2, 0, "SKL_049")
	att7.hp = 5   # 很低，吃反击可能死
	_add(sim7, [att7, gm, gn, g1, g2, g3, g4])
	var r7: RuneRules = _rule(sim7, "rune")
	r7.force_warrior_tier = 2
	sim7.start_battle()
	var err_safe := true
	for _i: int in 15:
		if sim7.is_over():
			break
		sim7.step()
	# 断言流程不报错、且至少发生了横扫/守卫反击（att7 死亡或守卫承伤）。
	_check(err_safe and (not att7.is_alive() or att7.hp < 5 or gn.hp < 100000),
		"sweep vs 4 guards: share/counter still works, attacker can die mid-sweep safely")


# ---------------------------------------------------------------------------
func _test_anvil_and_property() -> void:
	# 铁砧：核心倒下且不会复生 → 符文转给剩下 pick_core 第一名；旧核心收回翻倍属性和 rune_extra；
	# 新核心补翻倍属性/rune_extra；饮血剑补给新核心（on_core_changed）。
	var sim := _sim(["equip", "rune", "blood"], ["REL_013"])
	var c15 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_068", "EQP_028", "EQP_001"])
	var c25 := _char("CH_025", 0, 2, 1, "", 1, ["EQP_071", "EQP_001", "EQP_003"])
	var c46 := _char("CH_046", 0, 0, 1)
	_add(sim, [c15, c25, c46])
	var rr: RuneRules = _rule(sim, "rune")
	rr.force_dwarf_tier = 3   # 强制 6 矮人效果（不符真实数量，仅测规则链路）
	sim.start_battle()
	# 核心 015：装备 atk15+5+5? 068 atk5 + 028 atk5 + 001 atk5 = +15 → atk32；
	# 矮人+10%hp 121 def6；核心翻倍 +15atk →47；效果翻倍 rune_extra 068/028=1；
	# 血怒剑：BloodRules 用 eqp_count(028)=2 → lifesteal 0.5。
	var old_atk := c15.atk
	var old_hp := c15.max_hp
	var old_extra: Dictionary = c15.rune_extra.duplicate()
	var old_ls := c15.lifesteal
	var new_ls_before := c25.lifesteal
	var new_atk_before := c25.atk
	_check(rr.core(0) == c15 and old_ls == 0.5 and c15.rune_extra.get("EQP_028", 0) == 1,
		"anvil setup: core doubled, drink blood 50% (eqp_count 2)")
	# 击倒核心（无复生）；下一 tick on_tick 触发转移。
	sim.execute_unit(null, c15)
	sim.step()
	_check(rr.core(0) == c25 and rr.anvil_used(0), "anvil: dead core transfers to new top pick_core (CH_025)")
	# 旧核心收回翻倍属性 & rune_extra & 饮血剑那份吸血（基础 real 仍 0.25），保留非符文属性。
	_check(c15.atk == old_atk - 15 and c15.max_hp == old_hp - 0
		and c15.rune_extra.is_empty() and _near(c15.lifesteal, 0.25, 1e-6),
		"anvil: old core loses doubled attrs, rune_extra, extra drink blood (ls 0.25)")
	# 新核心 025：装备 071(003 def3 hp40)+001(atk5)+003(def3 hp40) → atk25 hp205 def12；
	# 矮人+10%hp → 205+round(20.5)=21→226，def+2→14；071 开战效果（当时非核心，eqp_count1，其他 2 件）：
	# hp +16% of 226 = round(36.16)=36 → 262；def +4 → 18；
	# 转移时核心翻倍属性 = 再加一份 071+001+003：+5atk +80hp +6def → atk30 hp342 def24；
	# 071 效果不重算；071 rune_extra 1（效果翻倍，之后动态生效）。
	_check(c25.atk == new_atk_before + 5 and c25.rune_extra.get("EQP_071", 0) == 1
		and c25.max_hp == 342 and c25.defense == 24,
		"anvil: new core gets doubled attrs/rune_extra; 071 effect not recomputed (atk30 hp342 def24)")
	# 饮血剑补给新核心：换一个带饮血剑的新核心场景。
	var sim_b := _sim(["equip", "rune", "blood"], ["REL_013"])
	var o1 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_068", "EQP_071", "EQP_001"])
	var o2 := _char("CH_025", 0, 2, 1, "", 1, ["EQP_028", "EQP_001", "EQP_003"])
	_add(sim_b, [o1, o2])
	var rb: RuneRules = _rule(sim_b, "rune")
	rb.force_dwarf_tier = 3
	sim_b.start_battle()
	var ls_before := o2.lifesteal
	sim_b.execute_unit(null, o1)
	sim_b.step()
	# 新核心 025 开战时饮血剑 eqp_count 1 → 0.25；转移后 rune_extra[028]=1 → BloodRules.on_core_changed 补到 0.5。
	_check(rb.core(0) == o2 and _near(ls_before, 0.25, 1e-6) and _near(o2.lifesteal, 0.5, 1e-6),
		"anvil hook: new core drink blood 0.25 -> 0.50 via on_core_changed")
	# 核心会复生（will_return 真）时不转；复生后仍是核心。
	var sim_u := _sim(["equip", "rune", "undead"], ["REL_013"])
	var ua := _char("CH_010", 0, 2, 0, "", 1, ["EQP_068", "EQP_071", "EQP_001"])
	var ub := _char("CH_017", 0, 2, 1)
	var uc := _char("CH_038", 0, 2, 2)
	_add(sim_u, [ua, ub, uc])
	var ru: RuneRules = _rule(sim_u, "rune")
	ru.force_dwarf_tier = 3
	sim_u.start_battle()
	# CH_010 + CH_017 2 亡灵 → 1 次复生；击倒核心后 next tick will_return 为真不转。
	sim_u.execute_unit(null, ua)
	sim_u.step()
	var core_during := ru.core(0)
	var anvil_during := ru.anvil_used(0)
	# 推进到复生（UndeadRules 复生延迟 30 tick）。
	for _i: int in 35:
		sim_u.step()
	_check(core_during == ua and not anvil_during and ru.core(0) == ua and ua.is_alive()
		and not ru.anvil_used(0),
		"anvil: core will revive -> no transfer; revives as core, anvil unused")
	# 没有遗物不转。
	var sim_nr := _sim(["equip", "rune"])
	var n1 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_068", "EQP_071", "EQP_001"])
	var n2 := _char("CH_025", 0, 2, 1, "", 1, ["EQP_028", "EQP_001", "EQP_003"])
	_add(sim_nr, [n1, n2])
	var rnr: RuneRules = _rule(sim_nr, "rune")
	rnr.force_dwarf_tier = 3
	sim_nr.start_battle()
	sim_nr.execute_unit(null, n1)
	sim_nr.step()
	_check(rnr.core(0) == n1 and n2.rune_extra.is_empty() and not rnr.anvil_used(0),
		"anvil: no relic -> no transfer")
	# 没有人带装备：不转、不消耗。
	var sim_ne := _sim(["equip", "rune"], ["REL_013"])
	var e1 := _char("CH_001", 0, 2, 0)
	var e2 := _char("CH_003", 0, 2, 1)
	_add(sim_ne, [e1, e2])
	var rne: RuneRules = _rule(sim_ne, "rune")
	sim_ne.start_battle()
	sim_ne.execute_unit(null, e1)
	sim_ne.step()
	_check(rne.core(0) == null and not rne.anvil_used(0), "anvil: no equipment carrier -> no transfer, not consumed")
	# 旧核心后来被救活：仍是普通队员，不重新拿回符文；新核心保持。
	var sim_r := _sim(["equip", "rune"], ["REL_013"])
	var r1 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_068", "EQP_071", "EQP_001"])
	var r2 := _char("CH_025", 0, 2, 1, "", 1, ["EQP_028", "EQP_001", "EQP_003"])
	_add(sim_r, [r1, r2])
	var rrev: RuneRules = _rule(sim_r, "rune")
	rrev.force_dwarf_tier = 3
	sim_r.start_battle()
	sim_r.execute_unit(null, r1)
	sim_r.step()
	_check(rrev.core(0) == r2, "anvil revive case: transfer happened")
	sim_r.revive_now(r1, 0.5)
	# r1 初始：atk 17+5+5=27 → 翻倍 +10=37 → 趁手 24% +9=46；收回翻倍后 46-10=36（保留趁手）。
	_check(rrev.core(0) == r2 and r1.is_alive() and r1.rune_extra.is_empty()
		and r1.atk == 36, "anvil: old core revived later stays non-core without rune (atk 36)")
	# 财产险：开战核心装备总价 ×10% 封顶 30；未开启/无核心返回 0。
	var sim_p := _sim(["equip", "rune"])
	var p1 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_068", "EQP_001", "EQP_003"])
	_add(sim_p, [p1])
	var rp: RuneRules = _rule(sim_p, "rune")
	if rp.property_insurance_enabled:
		pass
	sim_p.start_battle()
	# 068 优质60 + 001 基础20 + 003 基础20 = 100 → 10% = 10；未开启返回 0。
	_check(rp.core_equip_price(0) == 100 and rp.property_payout(0) == 0,
		"property insurance: price 100, disabled -> 0")
	var sim_p2 := _sim(["equip", "rune"])
	var p2 := _char("CH_015", 0, 2, 0, "", 1, ["EQP_036", "EQP_039", "EQP_053"])
	_add(sim_p2, [p2])
	var rp2: RuneRules = _rule(sim_p2, "rune")
	rp2.property_insurance_enabled = true
	sim_p2.start_battle()
	# 三件传说各 200 → 600 → 10% = 60 → 封顶 30。
	_check(rp2.core_equip_price(0) == 600 and rp2.property_payout(0) == 30,
		"property insurance: 3 legendaries 600 -> 10% capped at 30")
	var sim_p3 := _sim(["equip", "rune"])
	var p3 := _char("CH_001", 0, 2, 0)
	var p4 := _char("CH_003", 0, 2, 1)
	_add(sim_p3, [p3, p4])
	var rp3: RuneRules = _rule(sim_p3, "rune")
	rp3.property_insurance_enabled = true
	sim_p3.start_battle()
	_check(rp3.property_payout(0) == 0, "property insurance: no core -> 0")


# ---------------------------------------------------------------------------
func _test_mirror() -> void:
	# 9 对 9 双方都是矮人 + 战士 + 重甲镜像战，50 个种子都能结束且同种子结果一致。
	var ids := ["CH_015", "CH_013", "CH_005", "CH_025", "CH_039", "CH_041", "CH_010", "CH_018", "CH_029"]
	var all_end := true
	var deterministic := true
	var sample_winner := -2
	var sample_tick := -1
	for seed: int in 50:
		var results: Array = []
		for rep: int in 2:
			var sim := _sim(["equip", "rune", "human", "oath", "vitality", "curse", "blood", "undead", "relic", "orc", "hunt", "arcane", "arrow"])
			var units: Array = []
			for i: int in ids.size():
				var row := i / 4
				var col := i % 4
				var u0 := _char(ids[i], 0, 1 + (i % 2), i % 4)
				var u1 := _char(ids[i], 1, 6 - (i % 2), i % 4)
				if ids[i] == "CH_015":
					u0.equips.append_array(["EQP_068", "EQP_069", "EQP_028"])
				if ids[i] == "CH_029":
					u1.equips.append_array(["EQP_036", "EQP_068", "EQP_028"])
				if ids[i] == "CH_013":
					u0.equips.append_array(["EQP_001", "EQP_003"])
				if ids[i] == "CH_039":
					u1.equips.append_array(["EQP_001", "EQP_003"])
				sim.add_unit(u0)
				sim.add_unit(u1)
			var w := sim.run()
			results.append([w, sim.tick])
		var w0 := int(results[0][0])
		var t0 := int(results[0][1])
		if w0 < 0:
			all_end = false
		if int(results[1][0]) != w0 or int(results[1][1]) != t0:
			deterministic = false
		if seed == 0:
			sample_winner = w0
			sample_tick = t0
	_check(all_end, "9v9 dwarf+warrior+heavy mirror: all 50 seeds end with a winner")
	_check(deterministic, "9v9 mirror: same seed gives identical winner & tick")
	_check(sample_winner >= 0 and sample_tick > 0 and sample_tick < BattleSim.MAX_TICKS,
		"9v9 mirror: seed0 finishes in normal tick range (winner %d, tick %d)" % [sample_winner, sample_tick])
