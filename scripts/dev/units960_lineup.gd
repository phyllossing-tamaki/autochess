# -*- coding: utf-8 -*-
## 12 单位 × 960 棋盘静态 lineup：按内容包围盒居中 + 脚底对齐。
## 由 capture_battle_960.gd 实例化并截图。
extends Node2D

const CELL := 64.0
const COLS := 8
const ROWS := 4
const ORIGIN := Vector2(224.0, 121.0)
const SHADOW := preload("res://assets/sprites/fx/shadow_ellipse_36x12.png")
const FONT := preload("res://assets/fonts/pixel_ui_font.tres")

const NAMES := [
	"knight", "warrior", "ranger", "rogue", "mage", "priest", "warlock", "paladin",
	"goblin", "skeleton", "wolf", "slime",
]
const PLACES := [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0),
	Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1),
]

@export var background: Texture2D
@export var show_labels := true
@export var show_grid := true


func _ready() -> void:
	if OS.get_environment("LINEUP_LABELS") == "0":
		show_labels = false
	if background:
		var bg := Sprite2D.new()
		bg.texture = background
		bg.centered = false
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(bg)

	for i in NAMES.size():
		_place(NAMES[i], PLACES[i])


func _place(unit: String, cell: Vector2i) -> void:
	var path := "res://assets/sprites/units/units64/%s.png" % unit
	if not ResourceLoader.exists(path):
		push_warning("[lineup] missing %s" % path)
		return
	var tex := load(path) as Texture2D
	var img := tex.get_image()
	var used := img.get_used_rect()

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

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.position = Vector2(
		roundf(cx - (used.position.x + used.size.x * 0.5)),
		roundf(foot - (used.position.y + used.size.y))
	)
	add_child(spr)

	if show_labels:
		var label := Label.new()
		label.text = unit
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", Color(0.93, 0.95, 0.98, 0.92))
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.position = Vector2(cx - 16, foot + 1)
		add_child(label)


func _draw() -> void:
	if not show_grid:
		return
	var c := Color(0.33, 0.65, 0.76, 0.35)
	var w := COLS * CELL
	var h := ROWS * CELL
	for i in COLS + 1:
		draw_line(ORIGIN + Vector2(i * CELL, 0), ORIGIN + Vector2(i * CELL, h), c, 1.0)
	for j in ROWS + 1:
		draw_line(ORIGIN + Vector2(0, j * CELL), ORIGIN + Vector2(w, j * CELL), c, 1.0)
