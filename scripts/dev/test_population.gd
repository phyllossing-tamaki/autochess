# -*- coding: utf-8 -*-
## 人口上限：准备阶段上阵受等级限制；升级后可继续上阵。
## godot --headless --path . -s res://scripts/dev/test_population.gd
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

	# 清空初始演示阵容，从 0 人口开始
	for i in range(_scene._units.size() - 1, -1, -1):
		if _scene._units[i].side == 0:
			_scene._remove_board_unit_at(i)
	_check(_player_count() == 0, "cleared demo board")

	_scene._run.gold = 10000
	_scene._run.level = 1
	# 固定 5 张不同的牌：随机商店出 3 张同名会自动合成，人数断言会偶发失败
	var ids := ["CH_001", "CH_002", "CH_004", "CH_009", "CH_010"]
	for i: int in ids.size():
		_scene._run.shop[i] = (_scene._card_by_id[ids[i]] as Dictionary).duplicate()
	_check(_scene._run.population_cap() == 4, "level 1 pop 4")
	_check(_scene._buy_card_to_board(0, Vector2i(4, 0)), "deploy 1st unit at pop 4")
	_check(_scene._buy_card_to_board(1, Vector2i(5, 0)), "deploy 2nd unit at pop 4")
	_check(_scene._buy_card_to_board(2, Vector2i(6, 0)), "deploy 3rd unit at pop 4")
	_check(_scene._buy_card_to_board(3, Vector2i(7, 0)), "deploy 4th unit at pop 4")
	_check(_player_count() == 4, "board has 4 units")
	var gold_before: int = _scene._run.gold
	_check(not _scene._buy_card_to_board(4, Vector2i(3, 0)), "cannot exceed pop 4")
	_check(_scene._run.gold == gold_before, "blocked deploy costs nothing")
	_check(_scene._hint_text != "", "blocked deploy shows hint")

	_scene._run.level = 2
	_check(_scene._run.population_cap() == 5, "level 2 pop 5")
	_check(_scene._buy_card_to_board(4, Vector2i(3, 0)), "can deploy at pop 5")
	_check(_player_count() == 5, "board has 5 units")

	# 备战席 -> 棋盘 同样受人口限制（Lv3 人口 6）
	_scene._run.level = 3
	_check(_scene._run.population_cap() == 6, "level 3 pop 6")
	_scene._roll_shop()
	var card: Dictionary = (_scene._card_by_id["CH_015"] as Dictionary).duplicate()
	_scene._run.put_bench(0, _scene._run.new_bench_entry(card))
	_check(_scene._bench_to_board(0, Vector2i(2, 0)), "bench deploy at pop 6")
	_check(_player_count() == 6, "board has 6 units")

	print("population: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
