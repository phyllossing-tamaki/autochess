# -*- coding: utf-8 -*-
## 羁绊 -> EffectResolver 串联：2 人族 / 4 人族档，换档时先移除旧来源。
## godot --headless --path . -s res://scripts/dev/test_synergy_effect.gd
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


func _u(id: String) -> BattleUnit:
	var u := BattleUnit.new(id, 0)
	u.max_hp = 100
	u.hp = 100
	u.atk = 10
	u.defense = 5
	return u


func _effect(id: String, value: float) -> Dictionary:
	return {
		"id": id, "kind": "buff", "target": "ally_all", "trigger": "passive",
		"stat": "def", "op": "add", "value": value,
		"duration": -1, "duration_unit": "permanent",
		"stack_mode": "none", "max_stack": 1,
	}


func _initialize() -> void:
	var chars: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json")) as Array
	var synergies := [{
		"id": "SYN_HUMAN", "name_zh": "人族", "category": "种族",
		"tier1_count": 2, "tier1_effect_id": "EFF_HUMAN_2", "tier1_effect": "2 人族 +10 护甲",
		"tier2_count": 4, "tier2_effect_id": "EFF_HUMAN_4", "tier2_effect": "4 人族 +25 护甲",
	}]
	var effects := [_effect("EFF_HUMAN_2", 10), _effect("EFF_HUMAN_4", 25)]

	var board := [_u("CH_001"), _u("CH_003")]
	var active := SynergyCalculator.active(board, synergies, chars)
	_check(active.size() == 1 and active[0]["effect_id"] == "EFF_HUMAN_2", "2 humans -> tier1")

	var r := EffectResolver.new(effects)
	r.apply(active[0]["effect_id"], "synergy:SYN_HUMAN", {"units": board, "owner": board[0]})
	_check(board[0].defense == 15 and board[1].defense == 15, "tier1 applies +10 def")

	# 升到 4 人族：先移除旧来源，再套 2 档
	board.append(_u("CH_006"))
	board.append(_u("CH_007"))
	r.remove_source("synergy:SYN_HUMAN")
	var active4: Array = SynergyCalculator.active(board, synergies, chars)
	_check(active4.size() == 1 and active4[0]["effect_id"] == "EFF_HUMAN_4", "4 humans -> tier2")
	r.apply(active4[0]["effect_id"], "synergy:SYN_HUMAN", {"units": board, "owner": board[0]})
	_check(board[0].defense == 30, "tier2 replaces tier1 (5 + 25)")

	print("synergy effect: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
