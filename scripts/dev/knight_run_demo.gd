# -*- coding: utf-8 -*-
## 跑动 demo：骑士在两个格子之间来回移动，同时播 10 帧跑动循环。
## 由 capture_battle_960_run.gd 截图。
extends Node2D

const CELL := 64.0
const ORIGIN := Vector2(224.0, 121.0)
const FOOT_Y := 60.0
const FRAMES_DIR := "res://assets/sprites/units/anim/knight_run/frames"
const SHADOW := preload("res://assets/sprites/fx/shadow_ellipse_36x12.png")
const RUN_FPS := 30.0

@export var background: Texture2D
@export var background_material: Material
@export var from_cell := Vector2i(1, 1)
@export var to_cell := Vector2i(6, 1)
@export var sec_per_cell := 0.3

var _spr: AnimatedSprite2D
var _shadow: Sprite2D
var _used := Rect2i()
var _foot := Vector2.ZERO
var _from := Vector2i()
var _to := Vector2i()
var _moving := false


func _ready() -> void:
	if background:
		var bg := Sprite2D.new()
		bg.texture = background
		bg.centered = false
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if background_material:
			bg.material = background_material
		add_child(bg)

	var files := Array(DirAccess.get_files_at(FRAMES_DIR))
	files.sort()
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	sf.add_animation(&"run")
	sf.set_animation_speed(&"run", RUN_FPS)
	sf.set_animation_loop(&"run", true)
	var first: Texture2D = null
	for f in files:
		if not str(f).ends_with(".png"):
			continue
		var tex := load(FRAMES_DIR + "/" + str(f)) as Texture2D
		if tex == null:
			continue
		if first == null:
			first = tex
		sf.add_frame(&"run", tex)
	if first == null:
		push_error("[run] no frames")
		return
	_used = first.get_image().get_used_rect()

	_shadow = Sprite2D.new()
	_shadow.texture = SHADOW
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.modulate = Color(0, 0, 0, 0.35)
	_shadow.z_index = -1
	add_child(_shadow)

	_spr = AnimatedSprite2D.new()
	_spr.sprite_frames = sf
	_spr.animation = &"run"
	_spr.centered = false
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.z_index = 1
	_spr.play(&"run")
	add_child(_spr)

	_from = from_cell
	_to = to_cell
	_foot = _cell_foot(_from)
	_start_move()


func _cell_foot(c: Vector2i) -> Vector2:
	return ORIGIN + Vector2(c.x * CELL + CELL * 0.5, (c.y + 1) * CELL - (CELL - FOOT_Y))


func _start_move() -> void:
	if _moving:
		return
	var a := _cell_foot(_from)
	var b := _cell_foot(_to)
	_spr.flip_h = b.x < a.x
	var dist := absi(_to.x - _from.x) + absi(_to.y - _from.y)
	var tw := create_tween()
	_moving = true
	tw.tween_property(self, "_foot", b, maxf(0.05, dist * sec_per_cell))
	tw.tween_callback(func() -> void:
		var t := _from
		_from = _to
		_to = t
		_moving = false
		_start_move()
	)


func _process(_delta: float) -> void:
	if _spr == null:
		return
	_spr.position = Vector2(
		roundf(_foot.x - (_used.position.x + _used.size.x * 0.5)),
		roundf(_foot.y - (_used.position.y + _used.size.y))
	)
	_shadow.position = Vector2(_foot.x, _foot.y - 2.0)
