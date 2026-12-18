# -*- coding: utf-8 -*-
## 9 槽备战席候选截图：9 个槽全部放上单位，确认贴图与左右边界。
## godot --path . --resolution 960x540 -s res://scripts/dev/capture_bench9.gd
extends SceneTree

const W := 960
const H := 540
const OUT := "res://docs/rika-test/bench_9slots_preview.png"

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
		push_error("[capture_bench9] battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.pause_sim = true
	_vp.add_child(_scene)
	var board_view = _scene.get_node_or_null("BoardView")
	if board_view:
		board_view.process_mode = Node.PROCESS_MODE_DISABLED


func _fill() -> void:
	var cards: Array = _scene._card_by_id.values()
	for i in 9:
		if i >= cards.size():
			break
		var card: Dictionary = cards[i]
		_scene._run.bench[i] = _scene._run.new_bench_entry(card)
	_scene._update_visuals()
	_scene.queue_redraw()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 6:
		_fill()
	if _frames >= 14:
		var img := _vp.get_texture().get_image()
		img.save_png(OUT)
		img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
		img.save_png(OUT.replace(".png", "_2x.png"))
		print("[capture_bench9] ", OUT)
		quit()
		return true
	return false
