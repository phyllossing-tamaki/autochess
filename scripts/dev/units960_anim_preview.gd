# -*- coding: utf-8 -*-
## 3 个网页动画 × 960 棋盘：从 res:// 目录动态构建 SpriteFrames。
## 由 capture_units960_anim.gd 实例化并逐帧截图。
extends Node2D

const CELL := 64.0
const ORIGIN := Vector2(224.0, 121.0)
const SHADOW := preload("res://assets/sprites/fx/shadow_ellipse_36x12.png")
const FONT := preload("res://assets/fonts/pixel_ui_font.tres")

const UNITS := [
	{"name": "knight", "dir": "res://assets/sprites/units/anim/knight_idle/frames", "cell": Vector2i(2, 1), "loop": true},
	{"name": "ranger", "dir": "res://assets/sprites/units/anim/ranger_attack/frames", "cell": Vector2i(4, 1), "loop": false},
	{"name": "mage", "dir": "res://assets/sprites/units/anim/mage_cast/frames", "cell": Vector2i(6, 1), "loop": false},
]

@export var background: Texture2D
@export var background_material: Material
@export var show_labels := true


func _ready() -> void:
	if background:
		var bg := Sprite2D.new()
		bg.texture = background
		bg.centered = false
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if background_material:
			bg.material = background_material
		add_child(bg)

	for spec in UNITS:
		_place(spec)


func _place(spec: Dictionary) -> void:
	var dir: String = spec["dir"]
	if not DirAccess.dir_exists_absolute(dir):
		push_warning("[anim] missing %s" % dir)
		return
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	var sf := SpriteFrames.new()
	sf.set_animation_loop("default", spec["loop"])
	sf.set_animation_speed("default", 16.0)
	var first: Texture2D = null
	for f in files:
		if not str(f).ends_with(".png"):
			continue
		var tex := load(dir + "/" + str(f)) as Texture2D
		if tex == null:
			continue
		if first == null:
			first = tex
		sf.add_frame("default", tex)
	if first == null:
		push_warning("[anim] no frames in %s" % dir)
		return

	var used := first.get_image().get_used_rect()
	var cell: Vector2i = spec["cell"]
	var cx := ORIGIN.x + cell.x * CELL + CELL * 0.5
	var foot := ORIGIN.y + (cell.y + 1) * CELL

	var shadow := Sprite2D.new()
	shadow.texture = SHADOW
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.position = Vector2(cx, foot - 3.0)
	shadow.scale = Vector2(clampf(used.size.x / 36.0, 0.7, 2.1), 1.0)
	shadow.modulate = Color(0, 0, 0, 0.35)
	shadow.z_index = -1
	add_child(shadow)

	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.position = Vector2(
		roundf(cx - (used.position.x + used.size.x * 0.5)),
		roundf(foot - (used.position.y + used.size.y))
	)
	spr.play("default")
	add_child(spr)

	if not spec["loop"]:
		spr.animation_finished.connect(func() -> void:
			await get_tree().create_timer(0.8).timeout
			if is_instance_valid(spr):
				spr.play("default")
		)

	if show_labels:
		var label := Label.new()
		label.text = spec["name"]
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", Color(0.93, 0.95, 0.98, 0.92))
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.position = Vector2(cx - 18, foot + 1)
		add_child(label)
