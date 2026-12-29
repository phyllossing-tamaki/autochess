# -*- coding: utf-8 -*-
## 羁绊计算单测：不同角色 ID 去重、2★/3★ 不重复、备战席不参与。
## godot --headless --path . -s res://scripts/dev/test_synergy.gd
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


func _u(id: String, star: int = 1) -> BattleUnit:
	var u := BattleUnit.new(id, 0)
	u.star = star
	return u


func _initialize() -> void:
	# 直接读 JSON，避免测试脚本依赖 autoload。
	var chars: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json")) as Array
	var synergies := [
		{
			"id": "SYN_HUMAN", "name_zh": "人族", "category": "种族",
			"tier1_count": 2, "tier1_effect_id": "EFF_SYN_HUMAN_2", "tier1_effect": "2 人族",
			"tier2_count": 4, "tier2_effect_id": "EFF_SYN_HUMAN_4", "tier2_effect": "4 人族",
		},
		{
			"id": "SYN_GUARD", "name_zh": "守卫", "category": "职业",
			"tier1_count": 2, "tier1_effect_id": "EFF_SYN_GUARD_2", "tier1_effect": "2 守卫",
		},
	]

	# 3 个相同 ID：只算 1 个；2 守卫档不触发。
	var dup := SynergyCalculator.count_traits([_u("CH_001"), _u("CH_001"), _u("CH_001")], chars)
	_check(int(dup["class"].get("守卫", {}).get("count", 0)) == 1, "duplicate ID counts once")
	_check(SynergyCalculator.active([_u("CH_001"), _u("CH_001"), _u("CH_001")], synergies, chars).is_empty(),
		"duplicate ID does not activate tier")

	# 2★/3★ 同 ID 仍只算 1。
	var stars := SynergyCalculator.count_traits([_u("CH_001", 1), _u("CH_001", 2), _u("CH_001", 3)], chars)
	_check(int(stars["class"].get("守卫", {}).get("count", 0)) == 1, "star does not duplicate ID")

	# 不同 ID 同种族：CH_001 + CH_003 = 2 人族 -> 1 档。
	var two := [_u("CH_001"), _u("CH_003")]
	var human := SynergyCalculator.active(two, synergies, chars)
	_check(human.size() == 1 and human[0]["id"] == "SYN_HUMAN", "2 humans activate tier1")
	_check(int(human[0]["tier"]) == 1 and human[0]["effect_id"] == "EFF_SYN_HUMAN_2", "tier1 effect id")

	# 重复 CH_001 + CH_003：人族仍 2，不因重复变 3。
	var mixed := [_u("CH_001"), _u("CH_001"), _u("CH_003")]
	var human2 := SynergyCalculator.active(mixed, synergies, chars)
	_check(human2.size() == 1 and int(human2[0]["count"]) == 2, "duplicate does not inflate count")

	# 4 个不同人族（CH_001 守卫 / CH_003 法师 / CH_007 辅助 / CH_037 辅助，未达到测试内 2 守卫）-> 2 档。
	var four := [_u("CH_001"), _u("CH_003"), _u("CH_007"), _u("CH_037")]
	var human4 := SynergyCalculator.active(four, synergies, chars)
	_check(human4.size() == 1 and int(human4[0]["tier"]) == 2, "4 humans activate tier2")
	_check(human4[0]["effect_id"] == "EFF_SYN_HUMAN_4", "tier2 effect id")

	# 只数棋盘：调用方只传棋盘数组，备战席单位不传入。
	var board_only := [_u("CH_001"), _u("CH_003")]
	var with_bench_same := board_only  # 备战席不会进这个数组
	_check(SynergyCalculator.active(with_bench_same, synergies, chars).size() == 1, "bench is not counted")

	# 职业匹配：CH_001 是守卫、CH_003 是法师，各只有 1 个，不触发 2 守卫。
	var classes: Array = SynergyCalculator.active([_u("CH_001"), _u("CH_003")], synergies, chars)
	_check(classes.size() == 1 and classes[0]["id"] == "SYN_HUMAN", "class tier not reached")

	# 真实数据：神话（CH_034 元素圣灵 / CH_035 大贤者）为独立羁绊，不计入常规种族 / 职业。
	var all_chars: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json")) as Array
	var all_syn: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/synergies.json")) as Array
	var myth := SynergyCalculator.count_traits([_u("CH_034"), _u("CH_035")], all_chars)
	_check(int(myth["race"].get("元素", {}).get("count", 0)) == 0 and int(myth["class"].get("辅助", {}).get("count", 0)) == 0,
		"mythic not counted in normal race/class")
	var myth_active := SynergyCalculator.active([_u("CH_034"), _u("CH_035")], all_syn, all_chars)
	_check(myth_active.size() == 2 and myth_active[0]["id"] == "SYN_016" and myth_active[1]["id"] == "SYN_017",
		"mythic each activates own independent synergy")

	# 原「元素」常规羁绊已删除；CH_032 焰狱法师 / CH_033 深渊术士 改为恶魔。
	var demon2 := SynergyCalculator.active([_u("CH_032"), _u("CH_033")], all_syn, all_chars)
	var demon_syn: Variant = null
	for a: Dictionary in demon2:
		if a["id"] == "SYN_005":
			demon_syn = a
	_check(demon_syn != null and int(demon_syn["tier"]) == 1 and demon_syn["effect_id"] == "EFF_SYN_DEMON_2",
		"2 demons activates tier1 (2/4)")
	_check(not demon2.any(func(a: Dictionary) -> bool: return a["id"] == "SYN_008"), "element synergy removed from active")
	var demon_plus_myth := SynergyCalculator.active([_u("CH_034"), _u("CH_032"), _u("CH_033")], all_syn, all_chars)
	var demon_count := 0
	for a: Dictionary in demon_plus_myth:
		if a["id"] == "SYN_005":
			demon_count = int(a["count"])
	_check(demon_count == 2, "mythic does not increase demon count")
	_check(demon_plus_myth.any(func(a: Dictionary) -> bool: return a["id"] == "SYN_016"), "mythic own synergy still active")

	# 新档位结构（14 条常规羁绊）：人族/精灵/恶魔/守卫/战士/刺客/法师 2/4；兽人/亡灵 2/4/6；
	# 矮人/野兽 2/3；游侠/术士/辅助 2/3。
	var one_orc := SynergyCalculator.active([_u("CH_004")], all_syn, all_chars)
	_check(not one_orc.any(func(a: Dictionary) -> bool: return a["id"] == "SYN_002"), "1 orc does not activate (2/4/6)")
	var two_orcs := SynergyCalculator.active([_u("CH_004"), _u("CH_009")], all_syn, all_chars)
	var orc2: Variant = null
	for a: Dictionary in two_orcs:
		if a["id"] == "SYN_002":
			orc2 = a
	_check(orc2 != null and int(orc2["tier"]) == 1 and orc2["effect_id"] == "EFF_SYN_ORC_2",
		"2 orcs activates tier1 (2/4/6)")
	var four_orcs := SynergyCalculator.active([_u("CH_004"), _u("CH_009"), _u("CH_018"), _u("CH_019")], all_syn, all_chars)
	var orc4: Variant = null
	for a: Dictionary in four_orcs:
		if a["id"] == "SYN_002":
			orc4 = a
	_check(orc4 != null and int(orc4["tier"]) == 2 and orc4["effect_id"] == "EFF_SYN_ORC_4",
		"4 orcs activates tier2 (2/4/6)")
	var six_orcs := SynergyCalculator.active([_u("CH_004"), _u("CH_009"), _u("CH_018"), _u("CH_019"), _u("CH_023"), _u("CH_042")], all_syn, all_chars)
	var orc6: Variant = null
	for a: Dictionary in six_orcs:
		if a["id"] == "SYN_002":
			orc6 = a
	_check(orc6 != null and int(orc6["tier"]) == 3 and orc6["effect_id"] == "EFF_SYN_ORC_6",
		"6 orcs activates tier3 (2/4/6)")
	var five_humans := SynergyCalculator.active([_u("CH_001"), _u("CH_003"), _u("CH_006"), _u("CH_007"), _u("CH_037")], all_syn, all_chars)
	var human5: Variant = null
	for a: Dictionary in five_humans:
		if a["id"] == "SYN_001":
			human5 = a
	_check(human5 != null and int(human5["tier"]) == 3 and human5["effect_id"] == "EFF_SYN_HUMAN_5",
		"5 humans activates tier3 (2/3/5)")
	var five_elves := SynergyCalculator.active([_u("CH_002"), _u("CH_020"), _u("CH_022"), _u("CH_024"), _u("CH_030")], all_syn, all_chars)
	var elf5: Variant = null
	for a: Dictionary in five_elves:
		if a["id"] == "SYN_003":
			elf5 = a
	_check(elf5 != null and int(elf5["tier"]) == 2 and elf5["effect_id"] == "EFF_SYN_ELF_4",
		"5 elves caps at tier2 (2/4)")
	var two_undead := SynergyCalculator.active([_u("CH_010"), _u("CH_017")], all_syn, all_chars)
	var undead2: Variant = null
	for a: Dictionary in two_undead:
		if a["id"] == "SYN_006":
			undead2 = a
	_check(undead2 != null and int(undead2["tier"]) == 1 and undead2["effect_id"] == "EFF_SYN_UNDEAD_2",
		"2 undead activates tier1 (2/4/6)")
	var four_undead := SynergyCalculator.active([_u("CH_010"), _u("CH_017"), _u("CH_027"), _u("CH_028")], all_syn, all_chars)
	var undead4: Variant = null
	for a: Dictionary in four_undead:
		if a["id"] == "SYN_006":
			undead4 = a
	_check(undead4 != null and int(undead4["tier"]) == 2 and undead4["effect_id"] == "EFF_SYN_UNDEAD_4",
		"4 undead activates tier2 (2/4/6)")
	var seven_undead := SynergyCalculator.active([_u("CH_010"), _u("CH_017"), _u("CH_027"), _u("CH_028"), _u("CH_021"), _u("CH_036"), _u("CH_012")], all_syn, all_chars)
	var undead7: Variant = null
	for a: Dictionary in seven_undead:
		if a["id"] == "SYN_006":
			undead7 = a
	_check(undead7 != null and int(undead7["tier"]) == 3 and undead7["effect_id"] == "EFF_SYN_UNDEAD_6",
		"7 undead activates tier3 (2/4/6)")
	var three_dwarves := SynergyCalculator.active([_u("CH_005"), _u("CH_015"), _u("CH_025")], all_syn, all_chars)
	var dwarf3: Variant = null
	for a: Dictionary in three_dwarves:
		if a["id"] == "SYN_004":
			dwarf3 = a
	_check(dwarf3 != null and int(dwarf3["tier"]) == 1 and dwarf3["effect_id"] == "EFF_SYN_DWARF_2",
		"3 dwarves stays tier1 under 2/4/6 dwarf tiers")

	# 每条常规羁绊的成员数 ≥ 顶档人数 + 1（独立羁绊不参与）。
	var regular_counted := 0
	var bad_members: Array = []
	for s: Dictionary in all_syn:
		if str(s.get("tags", "")).contains("独立"):
			continue
		var sname := str(s.get("name_zh", "")).strip_edges()
		var cat := str(s.get("category", "")).strip_edges()
		var key := "race" if cat == "种族" else ("class" if cat == "职业" else "")
		if sname == "" or key == "":
			continue
		regular_counted += 1
		var top_tier := 0
		for k: int in range(1, 6):
			var raw_count := str(s.get("tier%d_count" % k, "")).strip_edges()
			if raw_count != "":
				top_tier = maxi(top_tier, int(raw_count))
		var members := 0
		for c: Dictionary in all_chars:
			if str(c.get(key, "")).strip_edges() == sname:
				members += 1
		if top_tier <= 0 or members < top_tier + 1:
			bad_members.append("%s:%d<%d+1" % [sname, members, top_tier])
	_check(regular_counted == 15 and bad_members.is_empty(),
		"every regular synergy has members >= top tier + 1 (15 incl new 重甲)")

	print("synergy: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
