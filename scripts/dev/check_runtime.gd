# -*- coding: utf-8 -*-
## 运行时自检：确认逻辑分辨率与战场场景，并截一张 root viewport。
## godot --path . --script res://scripts/dev/check_runtime.gd
extends SceneTree


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("[runtime] battle_960.tscn 加载失败")
		quit(1)
		return
	root.add_child(packed.instantiate())


func _process(_delta: float) -> bool:
	if Engine.get_process_frames() < 15:
		return false
	print("[runtime] viewport=%s window=%s settings=%dx%d stretch=%s/%s" % [
		root.size,
		DisplayServer.window_get_size(),
		int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		int(ProjectSettings.get_setting("display/window/size/viewport_height")),
		str(ProjectSettings.get_setting("display/window/stretch/mode")),
		str(ProjectSettings.get_setting("display/window/stretch/aspect")),
	])
	var img := root.get_texture().get_image()
	img.save_png("res://docs/_local/runtime_main.png")
	print("[runtime] capture=%s" % img.get_size())
	quit()
	return true
