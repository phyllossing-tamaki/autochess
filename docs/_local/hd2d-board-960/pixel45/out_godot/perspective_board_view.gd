extends RefCounted
## 45° 透视棋盘 2D 映射工具（原型）：读取由烘焙相机导出的 grid_projection*.json，
## 提供每格四边形、格心屏幕坐标、点选命中（point-in-polygon）与高亮绘制。
## 用法（未来接入 Battle960 / BoardView）：
##   var pb = preload("res://perspective_board_view.gd").new()
##   pb.load_from_json(JSON.parse_string(FileAccess.get_file_as_string("res://.../grid_projection_safe.json")))
##   var cell = pb.cell_at(get_local_mouse_position())
## BoardView 不再用 Rect2(origin+cell*64)，改用 pb.cell_polygon(cell)；单位画在 pb.cell_center(cell)（按 row 远→近排序）。

var cols: int = 8
var rows: int = 4
var corners: Dictionary = {}   # "c,r" (0..8, 0..4) -> Vector2
var centers: Dictionary = {}   # "c,r" (0..7, 0..3) -> Vector2
var loaded: bool = false


func load_from_json(data: Dictionary) -> bool:
	corners.clear()
	centers.clear()
	if not data.has("corners") or not data.has("centers"):
		return false
	for k in data["corners"].keys():
		var a: Array = data["corners"][k]
		corners[k] = Vector2(float(a[0]), float(a[1]))
	for k in data["centers"].keys():
		var a: Array = data["centers"][k]
		centers[k] = Vector2(float(a[0]), float(a[1]))
	cols = int(data.get("board", {}).get("cols", 8))
	rows = int(data.get("board", {}).get("rows", 4))
	loaded = corners.size() == (cols + 1) * (rows + 1) and centers.size() == cols * rows
	return loaded


func cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var c := cell.x
	var r := cell.y
	return PackedVector2Array([
		corners["%d,%d" % [c, r]],
		corners["%d,%d" % [c + 1, r]],
		corners["%d,%d" % [c + 1, r + 1]],
		corners["%d,%d" % [c, r + 1]],
	])


func cell_center(cell: Vector2i) -> Vector2:
	return centers.get("%d,%d" % [cell.x, cell.y], Vector2.ZERO)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func cell_at(pos: Vector2) -> Vector2i:
	if not loaded:
		return Vector2i(-1, -1)
	# 粗筛：先包围盒再 point-in-polygon，32 格遍历成本可忽略
	for r in range(rows):
		for c in range(cols):
			var poly := cell_polygon(Vector2i(c, r))
			if Geometry2D.is_point_in_polygon(pos, poly):
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func draw_highlight(canvas: CanvasItem, cell: Vector2i, fill: Color, line: Color, width: float = 2.0) -> void:
	if not in_bounds(cell):
		return
	var poly := cell_polygon(cell)
	canvas.draw_colored_polygon(poly, fill)
	canvas.draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), line, width)


func sort_cells_far_to_near() -> Array:
	var arr: Array = []
	for r in range(rows):
		for c in range(cols):
			arr.append(Vector2i(c, r))
	arr.sort_custom(func(a, b): return b.y > a.y if a.y != b.y else a.x < b.x)
	return arr
