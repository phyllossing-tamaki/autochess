extends SceneTree
## pixel45 v4 透视棋盘映射自测（含坏 JSON / 越界加固测试）。
## 运行：Godot_v4.5.1 --headless --path <repo> -s docs/_local/hd2d-board-960/pixel45/test_perspective.gd

const BASE := "res://docs/_local/hd2d-board-960/pixel45/"

func _initialize() -> void:
	var PB = load(BASE + "perspective_board_view.gd")
	if PB == null:
		print("FAIL: cannot load perspective_board_view.gd")
		quit(1)
		return
	var pb = PB.new()
	var fails := 0

	# --- 坏输入：必须安全返回 false，不崩 ---
	var bad_inputs: Array = [null, 123, "x", [], {}, {"corners": {}, "centers": {}},
		{"corners": {"0,0": [1]}, "centers": {}},
		{"corners": [1, 2], "centers": {}},
		{"corners": {"0,0": ["a", 2]}, "centers": {}},
		{"corners": {"0,0": [1, 2]}, "centers": {"0,0": [1, 2]}, "board": {"cols": 0, "rows": 4}}]
	for bi in bad_inputs:
		if pb.load_from_json(bi):
			fails += 1
			print("FAIL bad input accepted: ", bi)
	if pb.loaded:
		fails += 1
		print("FAIL loaded should be false after bad inputs")
	if pb.cell_at(Vector2(100, 100)) != Vector2i(-1, -1):
		fails += 1
		print("FAIL cell_at on unloaded should be -1,-1")
	if pb.cell_polygon(Vector2i(0, 0)).size() != 0:
		fails += 1
		print("FAIL cell_polygon on unloaded should be empty")
	if pb.sort_cells_far_to_near().size() != 0:
		fails += 1
		print("FAIL sort on unloaded should be empty")

	# --- 缺文件 / 坏 JSON 文本 ---
	if pb.load_from_file("res://__no_such_projection__.json"):
		fails += 1
		print("FAIL missing file accepted")
	if pb.load_from_json(JSON.parse_string("{not json")):
		fails += 1
		print("FAIL broken json accepted")

	# --- 真实投影 JSON ---
	var ok: bool = pb.load_from_file(BASE + "grid_projection_safe.json")
	print("loaded=", ok, " cols=", pb.cols, " rows=", pb.rows)
	if not ok or not pb.loaded or pb.cols != 8 or pb.rows != 4:
		fails += 1
		print("FAIL projection load")

	var centers_ok := 0
	var corners_ok := 0
	for r in range(pb.rows):
		for c in range(pb.cols):
			var cell := Vector2i(c, r)
			var center: Vector2 = pb.cell_center(cell)
			if pb.cell_at(center) == cell:
				centers_ok += 1
			else:
				fails += 1
				print("FAIL center ", cell, " -> ", pb.cell_at(center), " center=", center)
			var poly: PackedVector2Array = pb.cell_polygon(cell)
			if poly.size() != 4:
				fails += 1
				print("FAIL poly size ", cell)
				continue
			for p in poly:
				for k in [0.04, 0.10]:
					var inward: Vector2 = p.lerp(center, k)
					if pb.cell_at(inward) == cell:
						corners_ok += 1
					else:
						fails += 1
						print("FAIL corner-in ", cell, " k=", k, " -> ", pb.cell_at(inward), " p=", p)

	# 越界 cell 安全
	for bad_cell in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(8, 0), Vector2i(0, 4), Vector2i(99, 99)]:
		if pb.in_bounds(bad_cell):
			fails += 1
			print("FAIL in_bounds true for ", bad_cell)
		if pb.cell_polygon(bad_cell).size() != 0:
			fails += 1
			print("FAIL polygon for ", bad_cell)
		if pb.cell_center(bad_cell) != Vector2.ZERO:
			fails += 1
			print("FAIL center for ", bad_cell)
	pb.draw_highlight(null, Vector2i(0, 0), Color.WHITE, Color.WHITE)
	pb.draw_highlight(null, Vector2i(-5, 0), Color.WHITE, Color.WHITE)

	# 界外 / NaN
	for p in [Vector2(10, 10), Vector2(-50, 300), Vector2(480, 500), Vector2(NAN, NAN), Vector2(INF, 0)]:
		if pb.cell_at(p) != Vector2i(-1, -1):
			fails += 1
			print("FAIL outside point hit: ", p, " -> ", pb.cell_at(p))

	# 排序：远(行小) → 近(行大)，同行列小→大
	var order: Array = pb.sort_cells_far_to_near()
	if order.size() != 32 or order[0] != Vector2i(0, 0) or order[31] != Vector2i(7, 3):
		fails += 1
		print("FAIL sort endpoints: ", order[0], order[order.size() - 1])
	var prev := Vector2i(-1, -1)
	for cell_v in order:
		var cell: Vector2i = cell_v
		var good: bool = (cell.y > prev.y) or (cell.y == prev.y and cell.x > prev.x)
		if not good:
			fails += 1
			print("FAIL sort order at ", cell, " after ", prev)
		prev = cell

	print("centers_ok=%d/32 corner_nudges_ok=%d/256" % [centers_ok, corners_ok])
	print("corners TL=", pb.corners["0,0"], " TR=", pb.corners["8,0"], " BL=", pb.corners["0,4"], " BR=", pb.corners["8,4"])
	if fails == 0:
		print("PASS: 32/32 centers hit, 256/256 nudged corners hit, bad-input/bounds hardened, sort ok, loaded=", ok)
	else:
		print("FAILS=", fails)
	quit(1 if fails > 0 else 0)
