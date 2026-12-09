# -*- coding: utf-8 -*-
## 指针拖拽状态机：按下 -> 超过阈值进入拖拽 -> 松手 / 右键取消。
## 只负责指针状态；落点判定与业务（购买/上阵/出售）留在场景层。
class_name DragController
extends RefCounted

enum Source { NONE, SHOP, BENCH, BOARD }

## 移动超过这个距离才进入拖拽，避免点击被误判。
const THRESHOLD := 6.0

var source: int = Source.NONE
var index: int = -1
var unit: BattleUnit = null
var press_pos := Vector2.ZERO
var active: bool = false


func begin(p_source: int, p_index: int, p_unit: BattleUnit, pos: Vector2) -> void:
	source = p_source
	index = p_index
	unit = p_unit
	press_pos = pos
	active = false


func is_pressed() -> bool:
	return source != Source.NONE


func is_dragging() -> bool:
	return active


## 更新指针位置；首次越过阈值返回 true（场景用这次转换开始拖拽表现）。
func update(pos: Vector2) -> bool:
	if source == Source.NONE or active:
		return false
	if pos.distance_to(press_pos) < THRESHOLD:
		return false
	active = true
	return true


func finish() -> void:
	reset()


func cancel() -> void:
	reset()


func reset() -> void:
	source = Source.NONE
	index = -1
	unit = null
	active = false
