# -*- coding: utf-8 -*-
## 拖动交换落点提示截图（非 headless，SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_drag_swap.gd
## 输出到 docs/_local/swap_shots：可交换金色提示 / 敌人格子红色提示。
extends SceneTree

const OUT_DIR := "res://docs/_local/swap_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""


func _initialize() -> void:
	_out = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(_out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	_scene.pause_sim = true
	_vp.add_child(_scene)
	_scene.get_node("BoardView").process_mode = Node.PROCESS_MODE_DISABLED
	_run()


func _shot(file_name: String) -> void:
	_scene._update_visuals()
	_scene.queue_redraw()
	_scene._hud.queue_redraw()
	for _i: int in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join(file_name))
	print("[capture_drag_swap] %s %s" % [file_name, str(img.get_size())])


func _run() -> void:
	for _i: int in 6:
		await process_frame
	_scene._hud.set_process(false)
	_scene._hud._last_mouse = Vector2.INF
	var run: RunState = _scene._run
	run.gold = 10000
	run.level = 6
	# 备战席放一个单位，拖到默认骑士 (1,1) 上 -> 可交换（金色）
	var card: Dictionary = (_scene._card_by_id as Dictionary)["CH_009"]
	run.put_bench(0, run.new_bench_entry(card))
	_scene._drag.begin(DragController.Source.BENCH, 0, null, Vector2(192 + 32, 384 + 32))
	_scene._drag.active = true
	_scene._prepare_drag()
	# 拖到敌人 MON_003 占据的 (3,1) -> 不可放（红色）
	_scene.debug_drag_pos = _scene._proj.cell_center(Vector2i(1, 1))
	await _shot("swap_hint_gold.png")
	_scene.debug_drag_pos = _scene._proj.cell_center(Vector2i(3, 1))
	await _shot("enemy_hint_red.png")
	_scene._reset_press()
	quit()
