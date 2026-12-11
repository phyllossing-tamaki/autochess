# -*- coding: utf-8 -*-
## 场景层回合闭环：准备 → 开战 → 结算 → 下一回合；上阵快照跨回合保留。
## godot --headless --path . -s res://scripts/dev/test_battle_round.gd
extends SceneTree

var _pass := 0
var _fail := 0
var _frames := 0
var _scene: Node


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.pause_sim = true
	root.add_child(_scene)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _player_count() -> int:
	var n := 0
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			n += 1
	return n


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false

	_check(_scene._run.phase == RunState.Phase.PREPARE, "scene starts in prepare")
	_check(_scene._tick_timer.is_stopped(), "prepare does not tick")

	# 开战 → 结算（胜利）：120 金 → 利息 10 + 基础 100
	_scene._run.gold = 120
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._run.phase == RunState.Phase.BATTLE, "start battle enters battle")
	_scene._finish_battle(true)
	_check(_scene._run.phase == RunState.Phase.SETTLE, "finish battle enters settle")
	_check(_scene._run.gold == 230, "settle pays interest + base income")
	_check(_scene._has_board_snapshot, "settle snapshots board")
	var snap_size: int = _scene._player_board.size()
	_check(snap_size > 0, "snapshot has player units")

	# 结算 → 下一回合：上阵单位按快照重建、满血
	_scene._continue_after_settle()
	_check(_scene._run.phase == RunState.Phase.PREPARE, "continue returns to prepare")
	_check(_scene._run.round_num == 2, "continue advances round")
	_check(_player_count() == snap_size, "board units restored from snapshot")
	var full_hp := true
	for u: BattleUnit in _scene._units:
		if u.side == 0 and u.hp != u.max_hp:
			full_hp = false
	_check(full_hp, "restored units are full hp")
	_check(_scene._tick_timer.is_stopped(), "next prepare does not tick")

	# 失败：保险 -1
	_check(_scene._run.insurance == 3, "insurance starts at 3")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(false)
	_check(_scene._run.insurance == 2, "loss consumes one insurance")
	_check(_scene._run.gold > 0, "loss still pays compensation/base")
	_check(_scene._run.phase == RunState.Phase.SETTLE, "loss settles")

	print("battle round: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
