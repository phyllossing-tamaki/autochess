# -*- coding: utf-8 -*-
## 逐帧截图：godot --path . --script res://scripts/dev/capture_units960_anim.gd -- \
##   res://docs/_local/anim_preview/frame res://scenes/dev/units960_anim.tscn 8 10
## 参数：输出前缀、场景、截图张数、间隔帧（60fps 下 10 ≈ 0.166s）
extends SceneTree

const W := 960
const H := 540

var _frames := 0
var _saved := 0
var _vp: SubViewport
var _prefix := "res://docs/_local/anim_preview/frame"
var _scene_path := "res://scenes/dev/units960_anim.tscn"
var _count := 8
var _step := 10


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	if args.size() > 1:
		_scene_path = args[1]
	if args.size() > 2:
		_count = int(args[2])
	if args.size() > 3:
		_step = int(args[3])

	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var packed := load(_scene_path) as PackedScene
	if packed == null:
		push_error("[capture_anim] %s 加载失败" % _scene_path)
		quit(1)
		return
	_vp.add_child(packed.instantiate())


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 12:
		return false
	if (_frames - 12) % _step != 0:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png("%s_%02d.png" % [_prefix, _saved])
	print("[capture_anim] %s_%02d.png" % [_prefix, _saved])
	_saved += 1
	if _saved >= _count:
		quit()
		return true
	return false
