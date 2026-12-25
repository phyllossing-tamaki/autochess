extends RefCounted
## 45° 透视棋盘 2D 映射工具（pixel45 / v4）：读取烘焙相机导出的 grid_projection_safe.json，
## 提供每格四边形、格心屏幕坐标、点选命中（point-in-polygon）与高亮绘制。
## v4 加固：坏 JSON / 缺字段 / 非数值 / 越界 cell 一律安全返回，不抛错。
## 用法（未来接入 Battle960 / BoardView）：
##   var pb = preload("res://.../perspective_board_view.gd").new()
##   pb.load_from_json(JSON.parse_string(FileAccess.get_file_as_string("res://.../grid_projection_safe.json")))
##   var cell = pb.cell_at(get_local_mouse_position())
## BoardView 不再用 Rect2(origin+cell*64)，改用 pb.cell_polygon(cell)；单位画在 pb.cell_center(cell)（按 row 远→近排序）。

const MAX_COLS := 32
const MAX_ROWS := 32

var cols: int = 8
var rows: int = 4
var corners: Dictionary = {}   # "c,r" (0..cols, 0..rows) -> Vector2
var centers: Dictionary = {}   # "c,r" (0..cols-1, 0..rows-1) -> Vector2
var loaded: bool = false
var _bbox: Rect2 = Rect2()


static func _read_point(raw: Variant) -> Variant:
	if typeof(raw) != TYPE_ARRAY:
		return null
	var arr: Array = raw
	if arr.size() < 2:
		return null
	var tx := typeof(arr[0])
	var ty := typeof(arr[1])
	if not (tx in [TYPE_INT, TYPE_FLOAT]) or not (ty in [TYPE_INT, TYPE_FLOAT]):
		return null
	var x := float(arr[0])
	var y := float(arr[1])
	if is_nan(x) or is_nan(y) or is_inf(x) or is_inf(y):
		return null
	return Vector2(x, y)


func parse(data: Variant) -> bool:
	corners.clear()
	centers.clear()
	_bbox = Rect2()
	loaded = false
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data
	if not d.has("corners") or not d.has("centers"):
		return false
	if typeof(d["corners"]) != TYPE_DICTIONARY or typeof(d["centers"]) != TYPE_DICTIONARY:
		return false
	var board_raw: Variant = d.get("board", {})
	if typeof(board_raw) != TYPE_DICTIONARY:
		return false
	var board: Dictionary = board_raw
	var new_cols := int(board.get("cols", 8))
	var new_rows := int(board.get("rows", 4))
	if new_cols < 1 or new_rows < 1 or new_cols > MAX_COLS or new_rows > MAX_ROWS:
		return false
	var cdict: Dictionary = d["corners"]
	var mdict: Dictionary = d["centers"]
	if cdict.size() != (new_cols + 1) * (new_rows + 1) or mdict.size() != new_cols * new_rows:
		return false
	var new_corners := {}
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for r in range(new_rows + 1):
		for c in range(new_cols + 1):
			var key := "%d,%d" % [c, r]
			if not cdict.has(key):
				return false
			var p: Variant = _read_point(cdict[key])
			if p == null:
				return false
			var v: Vector2 = p
			new_corners[key] = v
			min_p = min_p.min(v)
			max_p = max_p.max(v)
	var new_centers := {}
	for r in range(new_rows):
		for c in range(new_cols):
			var key := "%d,%d" % [c, r]
			if not mdict.has(key):
				return false
			var p: Variant = _read_point(mdict[key])
			if p == null:
				return false
			new_centers[key] = p
	var bb := Rect2(min_p, max_p - min_p)
	if bb.size.x <= 1.0 or bb.size.y <= 1.0:
		return false
	cols = new_cols
	rows = new_rows
	corners = new_corners
	centers = new_centers
	_bbox = bb.grow(2.0)
	loaded = true
	return true


func load_from_json(data: Variant) -> bool:
	return parse(data)


func load_from_file(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return false
	var json := JSON.new()
	if json.parse(text) != OK:
		return false
	return parse(json.data)


func in_bounds(cell: Vector2i) -> bool:
	return loaded and cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func cell_polygon(cell: Vector2i) -> PackedVector2Array:
	if not in_bounds(cell):
		return PackedVector2Array()
	var c := cell.x
	var r := cell.y
	return PackedVector2Array([
		corners["%d,%d" % [c, r]],
		corners["%d,%d" % [c + 1, r]],
		corners["%d,%d" % [c + 1, r + 1]],
		corners["%d,%d" % [c, r + 1]],
	])


func cell_center(cell: Vector2i) -> Vector2:
	if not in_bounds(cell):
		return Vector2.ZERO
	return centers.get("%d,%d" % [cell.x, cell.y], Vector2.ZERO)


func cell_at(pos: Vector2) -> Vector2i:
	if not loaded:
		return Vector2i(-1, -1)
	if is_nan(pos.x) or is_nan(pos.y) or is_inf(pos.x) or is_inf(pos.y):
		return Vector2i(-1, -1)
	if not _bbox.has_point(pos):
		return Vector2i(-1, -1)
	# 从远排到近检测，边界像素优先归属靠前的格；32 格遍历成本可忽略
	for r in range(rows):
		for c in range(cols):
			var poly := cell_polygon(Vector2i(c, r))
			if Geometry2D.is_point_in_polygon(pos, poly):
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func draw_highlight(canvas: CanvasItem, cell: Vector2i, fill: Color, line: Color, width: float = 2.0) -> void:
	if canvas == null or not in_bounds(cell):
		return
	var poly := cell_polygon(cell)
	if poly.size() != 4:
		return
	canvas.draw_colored_polygon(poly, fill)
	canvas.draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), line, width)


func sort_cells_far_to_near() -> Array:
	var arr: Array = []
	if not loaded:
		return arr
	for r in range(rows):
		for c in range(cols):
			arr.append(Vector2i(c, r))
	arr.sort_custom(func(a, b): return b.y > a.y if a.y != b.y else a.x < b.x)
	return arr
