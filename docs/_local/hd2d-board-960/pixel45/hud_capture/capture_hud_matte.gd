extends SceneTree
## 干净 HUD matte 采集（本地副本场景，不改主工程）：纯黑/纯白背景只画 HUD。
## godot --path . --script res://docs/_local/hd2d-board-960/pixel45/hud_capture/capture_hud_matte.gd -- <black|white> <out.png>
const W := 960
const H := 540
var _frames := 0
var _vp: SubViewport
var _out_path := ""
var _mode := "black"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _mode = args[0]
	if args.size() > 1: _out_path = args[1]
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var packed := load("res://docs/_local/hd2d-board-960/pixel45/hud_capture/hud_only_960.tscn") as PackedScene
	if packed == null:
		push_error("[hud_matte] local scene load failed")
		quit(1)
		return
	var scene := packed.instantiate()
	_vp.add_child(scene)
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE if _mode == "white" else Color.BLACK)
	var bg := scene.get_node_or_null("Background")
	if bg != null:
		bg.texture = ImageTexture.create_from_image(img)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 12:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out_path)
	print("[hud_matte_clean] ", _mode, " -> ", _out_path, " ", img.get_size())
	quit()
	return true
