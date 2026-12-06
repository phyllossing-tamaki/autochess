# -*- coding: utf-8 -*-
## 逐帧截图。
## 普通模式（按时间）：
##   godot --path . --script res://scripts/dev/capture_units960_anim.gd -- <prefix> <scene> 12 10
## 逐帧模式（step=0，精确取 24 帧）：
##   godot --path . --script res://scripts/dev/capture_units960_anim.gd -- <prefix> <scene> 24 0
extends SceneTree

const W := 960
const H := 540

var _frames := 0
var _saved := 0
var _vp: SubViewport
var _prefix := "res://docs/_local/anim_preview/frame"
var _scene_path := "res://scenes/dev/units960_anim.tscn"
var _count := 24
var _step := 0
var _sprites: Array[AnimatedSprite2D] = []
var _pending := -1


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


func _collect(node: Node) -> void:
	for c in node.get_children():
		if c is AnimatedSprite2D:
			_sprites.append(c)
		_collect(c)


func _save() -> void:
	var img := _vp.get_texture().get_image()
	img.save_png("%s_%02d.png" % [_prefix, _saved])
	print("[capture_anim] %s_%02d.png" % [_prefix, _saved])
	_saved += 1


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 10:
		return false

	if _step == 0:
		# 逐帧模式：先停动画、设 frame，下一帧再截，确保完整 24 帧
		if _pending >= 0:
			_save()
			_pending = -1
			if _saved >= _count:
				quit()
				return true
			return false
		if _sprites.is_empty():
			_collect(_vp)
			for s in _sprites:
				s.stop()
		var idx := _saved
		for s in _sprites:
			var n := s.sprite_frames.get_frame_count("default")
			s.frame = mini(idx, n - 1)
		_pending = idx
		return false

	if (_frames - 10) % _step != 0:
		return false
	_save()
	if _saved >= _count:
		quit()
		return true
	return false
