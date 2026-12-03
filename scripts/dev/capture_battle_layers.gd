extends SceneTree
## 引擎内分层验证：隐藏占位 Board，可切换 DOF / BoardShade。
## godot --path . --script res://scripts/dev/capture_battle_layers.gd -- <out.png> <none|shade|dof|dof_shade>

var _frames := 0
var _out := "res://docs/images/battle_layers.png"
var _mode := "dof_shade"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_mode = args[1]
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	if packed == null:
		push_error("[capture] battle.tscn 加载失败")
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	var board := scene.get_node_or_null("Board")
	if board:
		board.visible = false
	var bg := scene.get_node_or_null("Background") as Sprite2D
	var shade := scene.get_node_or_null("BoardShade") as ColorRect
	if _mode == "none" or _mode == "shade":
		if bg:
			bg.material = null
	if _mode == "none" or _mode == "dof":
		if shade:
			shade.visible = false


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 10:
		return false
	var img := root.get_texture().get_image()
	img.save_png(_out)
	print("[capture] %s -> %s %s" % [_mode, _out, img.get_size()])
	quit()
	return true
