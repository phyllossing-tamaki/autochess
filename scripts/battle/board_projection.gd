# -*- coding: utf-8 -*-
## 棋盘格 <-> 屏幕坐标的唯一换算入口：平面棋盘与透视棋盘共用同一套接口。
## 透视数据由 Blender 相机导出（projection.json），逻辑格子、寻路、存档都不受影响。
class_name BoardProjection
extends RefCounted

const NONE := Vector2i(-1, -1)

var cols: int = 8
var rows: int = 4
var perspective: bool = false
## 脚底相对格心的下移量。
var foot_dy: float = 28.0

var _corners := PackedVector2Array()
var _centers := PackedVector2Array()
var _bbox := Rect2()


static func flat(origin: Vector2, cell: float, p_cols: int, p_rows: int) -> BoardProjection:
	var p := BoardProjection.new()
	p.cols = p_cols
	p.rows = p_rows
	p.foot_dy = cell * 0.4375
	for r in p_rows + 1:
		for c in p_cols + 1:
			p._corners.append(origin + Vector2(c, r) * cell)
	for r in p_rows:
		for c in p_cols:
			p._centers.append(origin + (Vector2(c, r) + Vector2(0.5, 0.5)) * cell)
	p._bbox = Rect2(origin, Vector2(p_cols, p_rows) * cell)
	return p


## 读取失败返回 null，由调用方退回 flat()。
static func from_file(path: String) -> BoardProjection:
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var board: Dictionary = d.get("board", {})
	var p := BoardProjection.new()
	p.perspective = true
	p.foot_dy = float(d.get("foot_dy", 11.0))
	p.cols = int(board.get("cols", 8))
	p.rows = int(board.get("rows", 4))
	var corner_map: Dictionary = d.get("corners", {})
	var center_map: Dictionary = d.get("centers", {})
	for r in p.rows + 1:
		for c in p.cols + 1:
			var v: Variant = corner_map.get("%d,%d" % [c, r])
			if not v is Array or (v as Array).size() < 2:
				return null
			p._corners.append(Vector2(float(v[0]), float(v[1])))
	for r in p.rows:
		for c in p.cols:
			var v: Variant = center_map.get("%d,%d" % [c, r])
			if not v is Array or (v as Array).size() < 2:
				return null
			p._centers.append(Vector2(float(v[0]), float(v[1])))
	p._bbox = Rect2(p._corners[0], Vector2.ZERO)
	for v: Vector2 in p._corners:
		p._bbox = p._bbox.expand(v)
	return p


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func corner(c: int, r: int) -> Vector2:
	return _corners[clampi(r, 0, rows) * (cols + 1) + clampi(c, 0, cols)]


func cell_center(cell: Vector2i) -> Vector2:
	var c := cell.clamp(Vector2i.ZERO, Vector2i(cols - 1, rows - 1))
	return _centers[c.y * cols + c.x]


## 从 cell 起 footprint×footprint 的四边形（左上、右上、右下、左下）。
func cell_polygon(cell: Vector2i, footprint: int = 1) -> PackedVector2Array:
	return PackedVector2Array([
		corner(cell.x, cell.y),
		corner(cell.x + footprint, cell.y),
		corner(cell.x + footprint, cell.y + footprint),
		corner(cell.x, cell.y + footprint),
	])


func cell_at(pos: Vector2) -> Vector2i:
	if not _bbox.has_point(pos):
		return NONE
	for r in rows:
		for c in cols:
			if Geometry2D.is_point_in_polygon(pos, cell_polygon(Vector2i(c, r))):
				return Vector2i(c, r)
	return NONE


## 占位最前一排的中点，加脚底下移量。
func foot_at(cell: Vector2i, footprint: int = 1) -> Vector2:
	var y := cell.y + footprint - 1
	var a := cell_center(Vector2i(cell.x, y))
	var b := cell_center(Vector2i(cell.x + footprint - 1, y))
	return (a + b) * 0.5 + Vector2(0.0, foot_dy)
