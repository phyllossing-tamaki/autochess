# -*- coding: utf-8 -*-
## 商店购买/拖动/出售界面截图（非 headless：SubViewport 才能拿到纹理）。
## godot --path . --resolution 960x540 -s res://scripts/dev/capture_shop_960.gd -- ^
##   out_native.png out_2x.png [drag|idle]

extends SceneTree

const W := 960
const H := 540

var _frames := 0
var _vp: SubViewport
var _scene: Node
var _out_native := "res://docs/rika-test/battle_960_shop_native.png"
var _out_2x := "res://docs/rika-test/battle_960_shop_2x.png"
var _mode := "idle"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_native = args[0]
	if args.size() > 1:
		_out_2x = args[1]
	if args.size() > 2:
		_mode = args[2]

	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("[capture_shop] battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.pause_sim = true
	_vp.add_child(_scene)
	var board_view = _scene.get_node_or_null("BoardView")
	if board_view:
		board_view.process_mode = Node.PROCESS_MODE_DISABLED


func _setup() -> void:
	# 3 张卡进备战席，1 张直接拖上棋盘（不经过备战席）。
	_scene._run.gold = 10000
	_scene._buy_card_to_bench(0)
	_scene._buy_card_to_bench(1)
	_scene._buy_card_to_bench(3)
	_scene._buy_card_to_board(2, Vector2i(4, 0))
	_scene._run.gold = 200
	# 拖动演示：备战席 1 号单位拖到商店上方，显示“拖动到此处解约”。
	if _mode == "drag" and _scene._run.bench[1] != null:
		_scene._drag.begin(DragController.Source.BENCH, 1, null, _scene.SHOP_RECT.get_center())
		_scene._drag.active = true
		_scene._drag_tex = _scene._shop_textures.get(
			String(_scene._run.bench[1].get("tex_key", "")), null)
		_scene._drag_name = String(_scene._run.bench[1].get("name", ""))
		_scene.debug_drag_pos = _scene.SHOP_RECT.get_center()
	_scene._update_visuals()
	_scene.queue_redraw()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 5:
		_setup()
	if _frames < 14:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out_native)
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(_out_2x)
	print("[capture_shop] %s / %s" % [_out_native, _out_2x])
	quit()
	return true
