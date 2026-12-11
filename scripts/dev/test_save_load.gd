# -*- coding: utf-8 -*-
## 存档 / 读档单测：RunState + BattleUnit 的 JSON 往返与文件读写。
## godot --headless --path . -s res://scripts/dev/test_save_load.gd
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


func _initialize() -> void:
	var st := RunState.new()
	st.phase = RunState.Phase.SETTLE
	st.gold = 321
	st.level = 4
	st.exp = 77
	st.insurance = 2
	st.round_num = 5
	st.win_streak = 2
	st.loss_streak = 1
	st.shop_locked = true
	st.shop_roll = 3
	st.rng.state = 123456789

	var card := {
		"id": "CH_001",
		"tex": "knight",
		"name": "骑士",
		"cost": 10,
		"stats": {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0},
	}
	var entry := st.new_bench_entry(card)
	var unit: BattleUnit = entry["unit"]
	unit.star = 2
	unit.max_hp = 200
	unit.hp = 150
	st.put_bench(0, entry)
	st.shop.append(card.duplicate(true))
	st.shop.append({
		"id": "CH_002", "tex": "ranger", "name": "游侠", "cost": 10,
		"stats": {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0},
		"sold": true,
	})
	st.board = [{
		"id": "CH_001", "tex": "knight", "x": 1, "y": 1, "star": 2,
		"stats": {"hp": 200, "atk": 30, "def": 8, "atk_speed": 8, "range": 1, "mana": 0},
	}]
	st.last_settle = {"round": 4, "win": true, "interest": 20, "gold_after": 321}

	var json := JSON.stringify(st.to_dict())
	var parsed: Variant = JSON.parse_string(json)
	_check(typeof(parsed) == TYPE_DICTIONARY, "to_dict -> JSON")
	var st2 := RunState.new()
	_check(st2.from_dict(parsed as Dictionary), "from_dict")
	_check(st2.phase == RunState.Phase.SETTLE, "phase round-trip")
	_check(st2.gold == 321 and st2.level == 4 and st2.exp == 77, "economy round-trip")
	_check(st2.insurance == 2 and st2.round_num == 5, "insurance/round round-trip")
	_check(st2.win_streak == 2 and st2.loss_streak == 1, "streak round-trip")
	_check(st2.shop_locked and st2.shop_roll == 3, "shop state round-trip")
	_check(st2.bench.size() == RunState.BENCH_SLOTS, "bench size")
	var u2: BattleUnit = st2.bench[0]["unit"]
	_check(u2 != null and u2.id == "CH_001" and u2.star == 2, "bench unit identity")
	_check(u2 != null and u2.max_hp == 200 and u2.hp == 150, "bench unit stats")
	_check(st2.shop.size() == 2 and st2.shop[1]["sold"] == true, "shop cards")
	_check(st2.board.size() == 1 and int(st2.board[0]["star"]) == 2, "board snapshot")
	_check(int(st2.last_settle.get("interest", 0)) == 20, "last settle")
	_check(st2.rng.state == 123456789, "rng state")

	var path := "user://test_save_load.json"
	_check(st.save_to_file(path), "save to file")
	var st3 := RunState.load_from_file(path)
	_check(st3 != null, "load from file")
	if st3 != null:
		_check(st3.gold == 321 and st3.level == 4, "file economy")
		var u3: BattleUnit = st3.bench[0]["unit"]
		_check(u3 != null and u3.star == 2 and u3.hp == 150, "file bench unit")
		_check(st3.board.size() == 1 and int(st3.board[0]["x"]) == 1, "file board")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# 坏数据/缺字段不应崩溃
	var st4 := RunState.new()
	_check(not st4.from_dict({}), "empty dict rejected")
	_check(st4.from_dict({"gold": "bad", "level": -5}), "bad values accepted/clamped")
	_check(st4.gold == 0 and st4.level == 1, "bad values defaults")

	print("save load: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
