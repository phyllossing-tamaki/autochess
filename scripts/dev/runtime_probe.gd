# -*- coding: utf-8 -*-
## 运行时探针：实例化战场场景并截 root viewport，用来确认 stretch 模式的实际渲染分辨率。
extends Node


func _ready() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed:
		add_child(packed.instantiate())


func _process(_delta: float) -> void:
	if Engine.get_process_frames() < 20:
		return
	var vp := get_viewport()
	var img := vp.get_texture().get_image()
	print("[probe] viewport_size=%s render=%s stretch=%s" % [
		vp.size,
		img.get_size(),
		str(ProjectSettings.get_setting("display/window/stretch/mode")),
	])
	img.save_png("res://docs/_local/runtime_probe.png")
	set_process(false)
	get_tree().quit()
