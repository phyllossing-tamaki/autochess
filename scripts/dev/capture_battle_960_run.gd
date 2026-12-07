# -*- coding: utf-8 -*-
## 960 战斗连续截图（按真实时间间隔），用于把动画串成动图。
## godot --path . --script res://scripts/dev/capture_battle_960_run.gd -- <prefix> <scene> <count> <interval>
## 例：... -- res://docs/_local/anim_battle/f battle_960_anim.tscn 24 0.1
extends SceneTree

const W := 960
const H := 540

var _prefix := "res://docs/_local/anim_battle/f"
var _scene_path := "res://scenes/battle/battle_960_anim.tscn"
var _count := 24
var _interval := 0.1
var _warm := 10
var _frames := 0
var _saved := 0
var _acc := 0.0
var _vp: SubViewport


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	if args.size() > 1:
		_scene_path = args[1]
	if args.size() > 2:
		_count = int(args[2])
	if args.size() > 3:
		_interval = float(args[3])
	if args.size() > 4:
		_warm = int(args[4])

	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var packed := load(_scene_path) as PackedScene
	if packed == null:
		push_error("[capture_run] %s 加载失败" % _scene_path)
		quit(1)
		return
	_vp.add_child(packed.instantiate())


func _process(delta: float) -> bool:
	_frames += 1
	if _frames < _warm:
		return false
	_acc += delta
	if _acc < _interval:
		return false
	_acc = 0.0
	var img := _vp.get_texture().get_image()
	img.save_png("%s_%02d.png" % [_prefix, _saved])
	print("[capture_run] %s_%02d.png" % [_prefix, _saved])
	_saved += 1
	if _saved >= _count:
		quit()
		return true
	return false
