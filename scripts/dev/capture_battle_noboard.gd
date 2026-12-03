extends SceneTree
## 临时验证：隐藏占位 Board，保留 Background/DOF + BoardShade + Units。
## godot --path . --script res://scripts/dev/capture_battle_noboard.gd -- <out.png>

var _frames := 0
var _out := "res://docs/images/battle_a2_07h_dof_noboard.png"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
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


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 10:
		return false
	var img := root.get_texture().get_image()
	img.save_png(_out)
	print("[capture] noboard -> %s %s" % [_out, img.get_size()])
	quit()
	return true
