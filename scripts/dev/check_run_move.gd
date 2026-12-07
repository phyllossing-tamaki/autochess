# -*- coding: utf-8 -*-
## 验证格间移动插值 + 跑动 sprite 切换（不依赖实时 Timer）。
## godot --headless --path . -s res://scripts/dev/check_run_move.gd
extends SceneTree

var _scene: Node2D


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	_scene = packed.instantiate() as Node2D
	_scene.pause_sim = true
	root.add_child(_scene)
	call_deferred("_run")


func _run() -> void:
	var knight: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.id == "CH_001":
			knight = u
			break
	if knight == null:
		print("FAIL no knight")
		quit(1)
		return

	var started := 0
	var prev := Vector2i(knight.x, knight.y)
	for i in 40:
		_scene._on_tick()
		var cell := Vector2i(knight.x, knight.y)
		var run: AnimatedSprite2D = _scene._run_views.get(knight, null)
		if cell != prev:
			started += 1
			print("tick %02d move %s -> %s  foot=%s run=%s frame=%d" % [
				i, prev, cell, _scene._unit_draw_foot(knight),
				run.visible if run else false, run.frame if run else -1])
			prev = cell
		if _scene.sim.is_over():
			print("sim over at tick", i)
			break
	print("moves=", started, " run_frames=",
		DirAccess.get_files_at("res://assets/sprites/units/anim/knight_run/frames").size())
	quit(0)
