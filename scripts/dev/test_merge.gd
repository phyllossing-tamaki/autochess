# -*- coding: utf-8 -*-
## 三合一：3 个同名同星 → 升 1 星；备战席与棋盘都能合。
## godot --headless --path . -s res://scripts/dev/test_merge.gd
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

	var card: Dictionary = _scene._card_by_id["CH_009"]
	# 备战席三合一
	for i in 3:
		_scene._run.put_bench(i, _scene._run.new_bench_entry(card))
	_scene._try_merge_all()
	var kept: Variant = _scene._run.bench[0]
	_check(kept != null, "bench merge keeps one unit")
	_check(kept != null and int(kept["unit"].star) == 2, "bench merge upgrades to 2 star")
	_check(_scene._run.bench[1] == null and _scene._run.bench[2] == null,
		"bench merge clears other slots")
	_check(kept != null and kept["unit"].max_hp == 144 and kept["unit"].atk == 25,
		"2 star stats use 1.8x (CH_009 80/14 -> 144/25)")

	# 棋盘三合一（CH_009 不在初始阵容里）
	var n0 := _player_count()
	var stats: Dictionary = card["stats"]
	_scene._add_char("CH_009", "goblin", 4, 0, stats)
	_scene._add_char("CH_009", "goblin", 5, 0, stats)
	_scene._add_char("CH_009", "goblin", 6, 0, stats)
	_scene._try_merge_all()
	_check(_player_count() == n0 + 1, "board merge removes two units")
	var board_star2 := 0
	for u: BattleUnit in _scene._units:
		if u.side == 0 and u.id == "CH_009" and u.star == 2:
			board_star2 += 1
	_check(board_star2 == 1, "board merge leaves one 2 star goblin")

	# 商店卡星星提示：只在再买 1 张就能合成时出现（此时 CH_009 有 2 个 2★）
	var hud: Node = _scene._hud
	_check(hud._merge_star_after_buy("CH_009") == 0, "no hint with only two 2 star units")
	_scene._run.put_bench(1, _scene._run.new_bench_entry(card))
	_check(hud._merge_star_after_buy("CH_009") == 0, "no hint with one 1 star unit")
	_scene._run.put_bench(2, _scene._run.new_bench_entry(card))
	_check(hud._merge_star_after_buy("CH_009") == 3, "hint 3 stars when buy chains to 3 star")
	var other: Dictionary = _scene._card_by_id["CH_012"]
	_scene._run.put_bench(4, _scene._run.new_bench_entry(other))
	_check(hud._merge_star_after_buy("CH_012") == 0, "no hint with one copy")
	_scene._run.put_bench(5, _scene._run.new_bench_entry(other))
	_check(hud._merge_star_after_buy("CH_012") == 2, "hint 2 stars with two copies")
	# 真的买下这张，结果与提示一致
	_scene._run.put_bench(3, _scene._run.new_bench_entry(card))
	_scene._try_merge_all()
	var best := 0
	for u: BattleUnit in _scene._units:
		if u.side == 0 and u.id == "CH_009":
			best = maxi(best, u.star)
	_check(best == 3, "third copy really merges to 3 star")

	print("merge: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
