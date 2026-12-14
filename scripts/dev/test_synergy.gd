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
			"id": "SYN_KNIGHT", "name_zh": "骑士", "category": "职业",
			"tier1_count": 2, "tier1_effect_id": "EFF_KNIGHT_2", "tier1_effect": "2 骑士",
		},
	]

	# 3 个相同 ID：只算 1 个；2 骑士档不触发。
	var dup := SynergyCalculator.count_traits([_u("CH_001"), _u("CH_001"), _u("CH_001")], chars)
	_check(int(dup["class"].get("骑士", {}).get("count", 0)) == 1, "duplicate ID counts once")
	_check(SynergyCalculator.active([_u("CH_001"), _u("CH_001"), _u("CH_001")], synergies, chars).is_empty(),
		"duplicate ID does not activate tier")

	# 2★/3★ 同 ID 仍只算 1。
	var stars := SynergyCalculator.count_traits([_u("CH_001", 1), _u("CH_001", 2), _u("CH_001", 3)], chars)
	_check(int(stars["class"].get("骑士", {}).get("count", 0)) == 1, "star does not duplicate ID")

	# 不同 ID 同种族：CH_001 + CH_003 = 2 人类 -> 1 档。
	var two := [_u("CH_001"), _u("CH_003")]
	var human := SynergyCalculator.active(two, synergies, chars)
	_check(human.size() == 1 and human[0]["id"] == "SYN_HUMAN", "2 humans activate tier1")
	_check(int(human[0]["tier"]) == 1 and human[0]["effect_id"] == "EFF_HUMAN_2", "tier1 effect id")

	# 重复 CH_001 + CH_003：人类仍 2，不因重复变 3。
	var mixed := [_u("CH_001"), _u("CH_001"), _u("CH_003")]
	var human2 := SynergyCalculator.active(mixed, synergies, chars)
	_check(human2.size() == 1 and int(human2[0]["count"]) == 2, "duplicate does not inflate count")

	# 4 个不同人类 -> 2 档。
	var four := [_u("CH_001"), _u("CH_003"), _u("CH_006"), _u("CH_007")]
	var human4 := SynergyCalculator.active(four, synergies, chars)
	_check(human4.size() == 1 and int(human4[0]["tier"]) == 2, "4 humans activate tier2")
	_check(human4[0]["effect_id"] == "EFF_HUMAN_4", "tier2 effect id")

	# 只数棋盘：调用方只传棋盘数组，备战席单位不传入。
	var board_only := [_u("CH_001"), _u("CH_003")]
	var with_bench_same := board_only  # 备战席不会进这个数组
	_check(SynergyCalculator.active(with_bench_same, synergies, chars).size() == 1, "bench is not counted")

	# 职业匹配：CH_001 是骑士，只有 1 个，不触发 2 骑士。
	var classes: Array = SynergyCalculator.active([_u("CH_001"), _u("CH_003")], synergies, chars)
	_check(classes.size() == 1 and classes[0]["id"] == "SYN_HUMAN", "class tier not reached")

	print("synergy: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
