# -*- coding: utf-8 -*-
## 进地图的整屏过场：地图名、有哪几类怪、这次的 Boss。点一下进入，每张地图只出现一次。
class_name MapIntro960
extends PixelCanvas960

signal closed

const SCREEN := Rect2(0, 0, 960, 540)
const FADE_SECONDS := 0.35

var _age := 0.0
var _foes: Array[BattleUnit] = []


func _process(delta: float) -> void:
	if not visible:
		return
	if _age < FADE_SECONDS:
		_age += delta
		modulate.a = clampf(_age / FADE_SECONDS, 0.0, 1.0)


func open() -> void:
	visible = true
	_age = 0.0
	modulate.a = 0.0
	_foes = _run.boss_foes()
	queue_redraw()


## 直接收起，不算看过。
func close() -> void:
	visible = false


## 盖着的时候所有点击和按键都归它；点左键或按任意键进入。
func handle_input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if click or (event is InputEventKey and event.pressed and not event.echo):
		visible = false
		closed.emit()


func _draw() -> void:
	draw_rect(SCREEN, Color(0.03, 0.04, 0.07))
	var map := RunMaps.row(_run.map_id)
	var w := SCREEN.size.x
	_t(Vector2(0, 64), str(map.get("name_zh", "")), TEXT, w, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
	_t(Vector2(0, 98), str(map.get("intro_zh", "")), MUTED, w, HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(400, 124, 160, 1), BRONZE)
	_t(Vector2(0, 136), RunFlowText.MAP_KINDS % "、".join(PackedStringArray(map.get("themes", []))), CYAN, w,
		HORIZONTAL_ALIGNMENT_CENTER)
	if not _foes.is_empty():
		var boss := _foes[0]
		_unit_portrait(b._foe_tex(boss.id), Rect2(352, 160, 256, 216))
		_t(Vector2(0, 392), b._display_name(boss), GOLD, w, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
		_t(Vector2(0, 426), RunFlowText.MAP_BOSS_WAITS % RunRoute.cell_count(_run.stage), TEXT, w,
			HORIZONTAL_ALIGNMENT_CENTER)
	_t(Vector2(0, 482), RunFlowText.MAP_ENTER, MUTED, w, HORIZONTAL_ALIGNMENT_CENTER)
