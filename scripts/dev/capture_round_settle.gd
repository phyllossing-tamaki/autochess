# -*- coding: utf-8 -*-
## 回合闭环截图：准备阶段（开战按钮）与战斗结算遮罩。
## godot --path . --resolution 960x540 -s res://scripts/dev/capture_round_settle.gd
extends SceneTree

const W := 960
const H := 540
const OUT_PREPARE := "res://docs/rika-test/battle_960_round_prepare.png"
const OUT_SETTLE := "res://docs/rika-test/battle_960_round_settle.png"

var _frames := 0
var _vp: SubViewport
var _scene: Node


func _initialize() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("[capture_round] battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.pause_sim = true
	_vp.add_child(_scene)
	var board_view = _scene.get_node_or_null("BoardView")
	if board_view:
		board_view.process_mode = Node.PROCESS_MODE_DISABLED


func _capture(path: String) -> void:
	var img := _vp.get_texture().get_image()
	img.save_png(path)
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(path.replace(".png", "_2x.png"))
	print("[capture_round] ", path)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 6:
		_capture(OUT_PREPARE)
		_scene._run.gold = 120
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		_scene._finish_battle(true)
		_scene.queue_redraw()
	if _frames >= 14:
		_capture(OUT_SETTLE)
		quit()
		return true
	return false
