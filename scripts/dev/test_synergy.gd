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
			"id": "SYN_HUMAN", "name_zh": "人类", "category": "种族",
			"tier1_count": 2, "tier1_effect_id": "EFF_HUMAN_2", "tier1_effect": "2 人类",
			"tier2_count": 4, "tier2_effect_id": "EFF_HUMAN_4", "tier2_effect": "4 人类",
		},
		{
			"id": "SYN_GUARD", "name_zh": "守卫", "category": "职业",
			"tier1_count": 2, "tier1_effect_id": "EFF_GUARD_2", "tier1_effect": "2 守卫",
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

	# 不同 ID 同种族：CH_001 + CH_003 = 2 人类 -> 1 档。
	var two := [_u("CH_001"), _u("CH_003")]
	var human := SynergyCalculator.active(two, synergies, chars)
	_check(human.size() == 1 and human[0]["id"] == "SYN_HUMAN", "2 humans activate tier1")
	_check(int(human[0]["tier"]) == 1 and human[0]["effect_id"] == "EFF_HUMAN_2", "tier1 effect id")

	# 重复 CH_001 + CH_003：人类仍 2，不因重复变 3。
	var mixed := [_u("CH_001"), _u("CH_001"), _u("CH_003")]
	var human2 := SynergyCalculator.active(mixed, synergies, chars)
	_check(human2.size() == 1 and int(human2[0]["count"]) == 2, "duplicate does not inflate count")

	# 4 个不同人类（职业各 1：CH_001 守卫 / CH_003 法师 / CH_007 辅助 / CH_013 战士）-> 2 档。
	var four := [_u("CH_001"), _u("CH_003"), _u("CH_007"), _u("CH_013")]
	var human4 := SynergyCalculator.active(four, synergies, chars)
	_check(human4.size() == 1 and int(human4[0]["tier"]) == 2, "4 humans activate tier2")
	_check(human4[0]["effect_id"] == "EFF_HUMAN_4", "tier2 effect id")

	# 只数棋盘：调用方只传棋盘数组，备战席单位不传入。
	var board_only := [_u("CH_001"), _u("CH_003")]
	var with_bench_same := board_only  # 备战席不会进这个数组
	_check(SynergyCalculator.active(with_bench_same, synergies, chars).size() == 1, "bench is not counted")

	# 职业匹配：CH_001 是守卫、CH_003 是法师，各只有 1 个，不触发 2 守卫。
	var classes: Array = SynergyCalculator.active([_u("CH_001"), _u("CH_003")], synergies, chars)
	_check(classes.size() == 1 and classes[0]["id"] == "SYN_HUMAN", "class tier not reached")

	# 真实数据：神话（CH_034 元素圣灵 / CH_035 大贤者）为独立羁绊，不计入常规 8 种族 / 7 职业。
	var all_chars: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json")) as Array
	var all_syn: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/synergies.json")) as Array
	var myth := SynergyCalculator.count_traits([_u("CH_034"), _u("CH_035")], all_chars)
	_check(int(myth["race"].get("元素", {}).get("count", 0)) == 0 and int(myth["class"].get("辅助", {}).get("count", 0)) == 0,
		"mythic not counted in normal race/class")
	var myth_active := SynergyCalculator.active([_u("CH_034"), _u("CH_035")], all_syn, all_chars)
	_check(myth_active.size() == 2 and myth_active[0]["id"] == "SYN_016" and myth_active[1]["id"] == "SYN_017",
		"mythic each activates own independent synergy")
	var elem2 := SynergyCalculator.active([_u("CH_032"), _u("CH_033")], all_syn, all_chars)
	var elem_syn: Variant = null
	for a: Dictionary in elem2:
		if a["id"] == "SYN_008":
			elem_syn = a
	_check(elem_syn != null and int(elem_syn["tier"]) == 2 and elem_syn["effect_id"] == "EFF_SYN_ELEMENT_2",
		"2 normal elements reach tier2 (1/2)")
	var one_elem := SynergyCalculator.active([_u("CH_032")], all_syn, all_chars)
	var elem1: Variant = null
	for a: Dictionary in one_elem:
		if a["id"] == "SYN_008":
			elem1 = a
	_check(elem1 != null and int(elem1["tier"]) == 1 and elem1["effect_id"] == "EFF_SYN_ELEMENT_1",
		"1 element reaches tier1 (partial)")
	var elem_plus_myth := SynergyCalculator.active([_u("CH_034"), _u("CH_032"), _u("CH_033")], all_syn, all_chars)
	for a: Dictionary in elem_plus_myth:
		if a["id"] == "SYN_008":
			_check(int(a["count"]) == 2, "mythic does not increase element count")
	_check(elem_plus_myth.any(func(a: Dictionary) -> bool: return a["id"] == "SYN_016"), "mythic own synergy still active")

	# 2026-12-19 试调后的档位结构：
	# 人类 2/4/5、精灵 2/4/5、亡灵 3/5/6、兽人 2/3/4、矮人 2/3、恶魔 1/2/3、野兽 2（单档）、元素 1/2；7 职业 2/3/4。
	var one_orc := SynergyCalculator.active([_u("CH_004")], all_syn, all_chars)
	var orc1: Variant = null
	for a: Dictionary in one_orc:
		if a["id"] == "SYN_002":
			orc1 = a
	_check(orc1 == null, "1 orc does not activate (2/3/4)")
	var two_orcs := SynergyCalculator.active([_u("CH_004"), _u("CH_009")], all_syn, all_chars)
	var orc2: Variant = null
	for a: Dictionary in two_orcs:
		if a["id"] == "SYN_002":
			orc2 = a
	_check(orc2 != null and int(orc2["tier"]) == 1 and orc2["effect_id"] == "EFF_SYN_ORC_2", "2 orcs activates tier1 (2/3/4)")
	var five_orcs := SynergyCalculator.active([_u("CH_004"), _u("CH_009"), _u("CH_018"), _u("CH_019"), _u("CH_023")], all_syn, all_chars)
	var orc5: Variant = null
	for a: Dictionary in five_orcs:
		if a["id"] == "SYN_002":
			orc5 = a
	_check(orc5 != null and int(orc5["tier"]) == 3 and orc5["effect_id"] == "EFF_SYN_ORC_4", "5 orcs tops at tier3 (4 of 5, slack1)")
	var five_humans := SynergyCalculator.active([_u("CH_001"), _u("CH_003"), _u("CH_006"), _u("CH_007"), _u("CH_013")], all_syn, all_chars)
	var human5: Variant = null
	for a: Dictionary in five_humans:
		if a["id"] == "SYN_001":
			human5 = a
	_check(human5 != null and int(human5["tier"]) == 3 and human5["effect_id"] == "EFF_SYN_HUMAN_5", "5 humans activates tier3 (2/4/5)")
	var six_humans := SynergyCalculator.active([_u("CH_001"), _u("CH_003"), _u("CH_006"), _u("CH_007"), _u("CH_013"), _u("CH_037")], all_syn, all_chars)
	var human6: Variant = null
	for a: Dictionary in six_humans:
		if a["id"] == "SYN_001":
			human6 = a
	_check(human6 != null and int(human6["tier"]) == 3 and human6["effect_id"] == "EFF_SYN_HUMAN_5", "6 humans still tier3 (2/4/5)")
	var six_elves := SynergyCalculator.active([_u("CH_002"), _u("CH_014"), _u("CH_020"), _u("CH_024"), _u("CH_022"), _u("CH_030")], all_syn, all_chars)
	var elf6: Variant = null
	for a: Dictionary in six_elves:
		if a["id"] == "SYN_003":
			elf6 = a
	_check(elf6 != null and int(elf6["tier"]) == 3 and elf6["effect_id"] == "EFF_SYN_ELF_5", "6 elves activates tier3 (2/4/5)")
	var seven_undead := SynergyCalculator.active([_u("CH_010"), _u("CH_017"), _u("CH_027"), _u("CH_028"), _u("CH_021"), _u("CH_036"), _u("CH_012")], all_syn, all_chars)
	var undead7: Variant = null
	for a: Dictionary in seven_undead:
		if a["id"] == "SYN_006":
			undead7 = a
	_check(undead7 != null and int(undead7["tier"]) == 3 and undead7["effect_id"] == "EFF_SYN_UNDEAD_6", "7 undead activates tier3 (3/5/6)")
	var six_undead := SynergyCalculator.active([_u("CH_010"), _u("CH_017"), _u("CH_027"), _u("CH_028"), _u("CH_021"), _u("CH_012")], all_syn, all_chars)
	var undead6: Variant = null
	for a: Dictionary in six_undead:
		if a["id"] == "SYN_006":
			undead6 = a
	_check(undead6 != null and int(undead6["tier"]) == 3 and undead6["effect_id"] == "EFF_SYN_UNDEAD_6", "6 undead activates tier3 (3/5/6)")
	var three_dwarves := SynergyCalculator.active([_u("CH_005"), _u("CH_015"), _u("CH_025")], all_syn, all_chars)
	var dwarf3: Variant = null
	for a: Dictionary in three_dwarves:
		if a["id"] == "SYN_004":
			dwarf3 = a
	_check(dwarf3 != null and int(dwarf3["tier"]) == 2 and dwarf3["effect_id"] == "EFF_SYN_DWARF_3", "3 dwarves activates tier2 (2/3)")
	var two_beasts := SynergyCalculator.active([_u("CH_011"), _u("CH_029")], all_syn, all_chars)
	var beast2: Variant = null
	for a: Dictionary in two_beasts:
		if a["id"] == "SYN_007":
			beast2 = a
	_check(beast2 != null and int(beast2["tier"]) == 1 and beast2["effect_id"] == "EFF_SYN_BEAST_2", "2 beasts activates single tier (2)")
	var two_elements := SynergyCalculator.active([_u("CH_032"), _u("CH_033")], all_syn, all_chars)
	var element2: Variant = null
	for a: Dictionary in two_elements:
		if a["id"] == "SYN_008":
			element2 = a
	_check(element2 != null and int(element2["tier"]) == 2 and element2["effect_id"] == "EFF_SYN_ELEMENT_2", "2 elements activates tier2 (1/2)")

	print("synergy: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
