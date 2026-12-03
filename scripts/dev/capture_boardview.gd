extends SceneTree
## 验证 BoardView：加载战斗场景，强制显示一个 hover + selected 格，然后 1:1 截图。
## godot --path . --script res://scripts/dev/capture_boardview.gd -- <out.png>
## 用 SubViewport 渲染 1920×1080，避免受窗口边框/缩放影响。

const W := 1920
const H := 1080

var _frames := 0
var _out := "res://docs/images/battle_boardview.png"
var _vp: SubViewport


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	if packed == null:
		push_error("[capture] battle.tscn 加载失败")
		quit(1)
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var scene := packed.instantiate()
	_vp.add_child(scene)

	var board_view = scene.get_node_or_null("BoardView")
	if board_view:
		# 截图时冻结鼠标跟随，固定显示一个 hover + selected 格。
		board_view.process_mode = Node.PROCESS_MODE_DISABLED
		board_view.selected_cell = Vector2i(2, 1)
		board_view.hover_cell = Vector2i(4, 2)
		board_view.queue_redraw()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 10:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out)
	print("[capture] boardview -> %s %s" % [_out, img.get_size()])
	quit()
	return true
