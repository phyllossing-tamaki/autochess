extends SceneTree
## 验证 960 预览场景：SubViewportContainer 2× 显示，截 1920 图。
## godot --path . --script res://scripts/dev/capture_battle_960_preview.gd

const W := 1920
const H := 1080

var _frames := 0
var _vp: SubViewport
var _out := "res://docs/rika-test/battle_960_preview.png"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var packed := load("res://scenes/dev/battle_960_preview.tscn") as PackedScene
	if packed == null:
		push_error("[capture960] preview 场景加载失败")
		quit(1)
		return
	_vp.add_child(packed.instantiate())


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 16:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out)
	print("[capture960] preview -> %s %s" % [_out, img.get_size()])
	quit()
	return true
