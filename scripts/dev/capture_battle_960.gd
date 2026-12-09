extends SceneTree
## 960 原生切片截图：SubViewport 960×540，另存 2× NEAREST 预览。
## godot --path . --script res://scripts/dev/capture_battle_960.gd

const W := 960
const H := 540

var _frames := 0
var _vp: SubViewport
var _out_native := "res://docs/rika-test/battle_960_native.png"
var _out_2x := "res://docs/rika-test/battle_960_2x.png"
var _scene_path := "res://scenes/battle/battle_960.tscn"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_native = args[0]
	if args.size() > 1:
		_out_2x = args[1]
	if args.size() > 2:
		_scene_path = args[2]

	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var packed := load(_scene_path) as PackedScene
	if packed == null:
		push_error("[capture960] %s 加载失败" % _scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	if args.size() > 3:
		scene.set("debug_right_tab", int(args[3]))
	if args.size() > 4:
		scene.set("debug_damage_tab", int(args[4]))
	_vp.add_child(scene)

	var board_view = scene.get_node_or_null("BoardView")
	if board_view:
		board_view.process_mode = Node.PROCESS_MODE_DISABLED
		board_view.selected_cell = Vector2i(2, 1)
		board_view.hover_cell = Vector2i(4, 2)
		board_view.queue_redraw()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 12:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out_native)
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(_out_2x)
	print("[capture960] %s %s / %s %s" % [_out_native, img.get_size(), _out_2x, img.get_size()])
	quit()
	return true
