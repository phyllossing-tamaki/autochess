# -*- coding: utf-8 -*-
## 寻路单测（headless）：
##   godot --headless --path . -s res://scripts/dev/test_pathfinding.gd
extends SceneTree

var _fail: int = 0
var _pass: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		print("  FAIL: ", msg)


func _make(id: String, side: int, x: int, y: int, fp: int, hp: int, atk: int, rng: int, move_cd: int = 999) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.x = x
	u.y = y
	u.footprint = fp
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.attack_range = rng
	u.atk_speed = 10
	u.move_cd = move_cd
	return u


func _test_bfs_detour() -> void:
	var sim := BattleSim.new(1)
	var blocker := _make("BLOCK", 1, 2, 1, 1, 4000, 1, 1)
	var p := _make("P", 0, 0, 1, 1, 4000, 1, 1)
	var hydra := _make("HYDRA", 1, 4, 0, 2, 4000, 10, 1, 0)
	sim.add_unit(blocker)
	sim.add_unit(p)
	sim.add_unit(hydra)

	var step := sim._bfs_step(hydra, p)
	_assert(step != Vector2i(hydra.x, hydra.y), "2×2 被友军挡住时应能绕行（第一步不为原地）")
	_assert(sim.can_occupy(hydra, step.x, step.y), "BFS 第一步必须可站立")

	for i in 20:
		sim.step()
	_assert(hydra.distance_to(p) <= 1, "BFS 绕行后应进入攻击距离")

	var again := BattleSim.new(1)
	again.add_unit(_make("BLOCK", 1, 2, 1, 1, 4000, 1, 1))
	again.add_unit(_make("P", 0, 0, 1, 1, 4000, 1, 1))
	var h2 := _make("HYDRA", 1, 4, 0, 2, 4000, 10, 1, 0)
	again.add_unit(h2)
	_assert(again._bfs_step(h2, again.units[1]) == step, "同布局 BFS 结果应确定")


func _test_3x3_no_path() -> void:
	var sim := BattleSim.new(1)
	var blocker := _make("BLOCK", 1, 2, 1, 1, 4000, 1, 0)
	var p := _make("P", 0, 1, 1, 1, 4000, 1, 1)
	var dragon := _make("DRAGON", 1, 3, 0, 3, 4000, 10, 1, 0)
	sim.add_unit(blocker)
	sim.add_unit(p)
	sim.add_unit(dragon)

	var step := sim._bfs_step(dragon, p)
	_assert(step == Vector2i(3, 0), "4 行棋盘上 3×3 被第 1 行单位挡住时无路可走")
	_assert(sim._choose_step(dragon, p) == Vector2i(3, 0), "无路时 _choose_step 应原地（8 方向贪心也无更优）")


func _initialize() -> void:
	_test_bfs_detour()
	_test_3x3_no_path()
	if _fail == 0:
		print("寻路单测通过：%d/%d" % [_pass, _pass + _fail])
	else:
		print("寻路单测失败：%d 通过, %d 失败" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
