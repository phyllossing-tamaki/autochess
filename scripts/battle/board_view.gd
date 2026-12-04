# -*- coding: utf-8 -*-
## 棋盘交互覆盖层：不画 tile，只画 hover / 选中 / 不可放置描边。
## 背景图直接作为棋盘视觉；本节点只负责鼠标位置和提示。
## 默认 1920 布局；960 场景通过导出参数设 cell_size=64、origin=(224,121)。
class_name BoardView
extends Node2D

signal cell_hovered(cell: Vector2i)
signal cell_clicked(cell: Vector2i)

@export var cell_size: float = 128.0
@export var origin := Vector2(448.0, 242.0)
@export var cols: int = 8
@export var rows: int = 4
@export var line_width: float = 2.0

const HOVER := Color(0.33, 0.65, 0.76, 0.95)
const HOVER_FILL := Color(0.33, 0.65, 0.76, 0.12)
const SELECTED := Color(1.0, 0.9, 0.35, 0.95)
const SELECTED_FILL := Color(1.0, 0.9, 0.35, 0.10)
const BLOCKED := Color(0.88, 0.35, 0.35, 0.95)
const BLOCKED_FILL := Color(0.88, 0.35, 0.35, 0.12)

var hover_cell := Vector2i(-1, -1)
var selected_cell := Vector2i(-1, -1)
var blocked: Dictionary = {}


func _ready() -> void:
	var vp := get_viewport()
	# SubViewport（截图/预览）没有 mouse_exited 信号，跳过连接。
	if vp != null and vp.has_signal("mouse_exited"):
		vp.mouse_exited.connect(_on_mouse_exited)
	queue_redraw()


func _process(_delta: float) -> void:
	var cell := _cell_at(get_local_mouse_position())
	if cell == hover_cell:
		return
	hover_cell = cell
	cell_hovered.emit(cell)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := _cell_at(get_local_mouse_position())
		if _in_bounds(cell):
			selected_cell = cell
			cell_clicked.emit(cell)
			queue_redraw()


func _on_mouse_exited() -> void:
	hover_cell = Vector2i(-1, -1)
	queue_redraw()


func _cell_at(pos: Vector2) -> Vector2i:
	var local := pos - origin
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var cell := Vector2i(int(local.x / cell_size), int(local.y / cell_size))
	return cell if _in_bounds(cell) else Vector2i(-1, -1)


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(cell) * cell_size, Vector2(cell_size, cell_size))


func _draw_cell(cell: Vector2i, fill: Color, line: Color) -> void:
	if not _in_bounds(cell):
		return
	var rect := _cell_rect(cell)
	draw_rect(rect.grow(-line_width), fill, true)
	draw_rect(rect.grow(-line_width), line, false, line_width)


func _draw() -> void:
	if _in_bounds(selected_cell):
		_draw_cell(selected_cell, SELECTED_FILL, SELECTED)
	if _in_bounds(hover_cell):
		if blocked.has(hover_cell):
			_draw_cell(hover_cell, BLOCKED_FILL, BLOCKED)
		else:
			_draw_cell(hover_cell, HOVER_FILL, HOVER)


func set_blocked(cell: Vector2i, value: bool = true) -> void:
	if value:
		blocked[cell] = true
	else:
		blocked.erase(cell)
	queue_redraw()


func clear_selected() -> void:
	selected_cell = Vector2i(-1, -1)
	queue_redraw()
