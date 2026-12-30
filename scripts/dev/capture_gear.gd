# -*- coding: utf-8 -*-
## 装备获取第 2 步截图（960×540）：选路 / 3 选 1 / 锻造台 / 商店 / 图鉴 / 背包按钮。
## godot --path . --resolution 960x540 --audio-driver Dummy -s res://scripts/dev/capture_gear.gd
extends SceneTree

const W := 960
const H := 540
const OUT_DIR := "C:/Users/phyll/AppData/Local/Temp/opencode"
const SHOT_NAMES: Array[String] = [
	"gear_route_cell5.png",
	"gear_route_cell6.png",
	"gear_route_elite_random.png",
	"gear_choice_quality.png",
	"gear_forge_empty.png",
	"gear_forge_quality.png",
	"gear_forge_legend.png",
	"gear_forge_transform.png",
	"gear_forge_crowns.png",
	"gear_forge_reason.png",
	"gear_shop.png",
	"gear_shop_collapsed.png",
	"gear_atlas.png",
	"gear_atlas_hover.png",
	"gear_bag_buttons.png",
	"gear_route_cell1.png",
	"gear_atlas_basic.png",
	"gear_atlas_quality.png",
	"gear_atlas_legend_hunt.png",
	"gear_atlas_transform.png",
	"gear_atlas_crown.png",
	"gear_atlas_proto.png",
	"gear_atlas_legend_long.png",
	"gear_shop_long.png",
]
const SHEET := "gear_sheet.png"

var _vp: SubViewport
var _scene: Node
var _chars: Dictionary = {}
var _snaps: Array = []


func _initialize() -> void:
	for row: Dictionary in RuleData.table("characters"):
		_chars[str(row.get("id", ""))] = row
	_snaps = _board_six()
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("[capture_gear] battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.run_flow = true
	_scene.debug_run_seed = "12345"
	_scene.pause_sim = true
	_vp.add_child(_scene)
	var bv: Node = _scene.get_node_or_null("BoardView")
	if bv != null:
		bv.process_mode = Node.PROCESS_MODE_DISABLED
	_run_all()


func _wait(frames: int = 3) -> void:
	for _i: int in frames:
		await process_frame


func _snap(id: String, star: int, x: int, y: int, equips: Array = []) -> Dictionary:
	var row: Dictionary = _chars.get(id, {})
	var hp := int(row.get("hp", 1))
	var atk := int(row.get("atk", 0))
	if star > 1:
		hp = maxi(1, int(round(float(hp) * Economy.star_hp_mult(star))))
		atk = maxi(0, int(round(float(atk) * Economy.star_atk_mult(star))))
	var eqs: Array = []
	for e: Variant in equips:
		eqs.append(str(e))
	return {
		"id": id,
		"tex": str(row.get("icon", "knight")),
		"x": x, "y": y, "star": star,
		"equips": eqs, "perm_hp": 0, "perm_hp_relic": 0,
		"stats": {
			"hp": hp, "atk": atk, "def": int(row.get("def", 0)),
			"atk_speed": float(row.get("atk_speed", 10)),
			"range": int(row.get("range", 1)),
			"mana": int(row.get("mana", 0)),
			"skill_id": str(row.get("skill_id", "")),
			"footprint": int(row.get("footprint", 1)),
		},
	}


func _board_six() -> Array:
	return [
		_snap("CH_001", 1, 1, 1, ["EQP_001"]),
		_snap("CH_003", 1, 0, 1, ["EQP_006"]),
		_snap("CH_006", 2, 2, 1, []),
		_snap("CH_010", 1, 1, 0, []),
		_snap("CH_017", 1, 0, 0, []),
		_snap("CH_038", 1, 3, 1, []),
	]


func _board_dwarves() -> Array:
	return [
		_snap("CH_005", 1, 3, 1, []),
		_snap("CH_013", 1, 3, 2, []),
		_snap("CH_015", 1, 3, 0, []),
		_snap("CH_025", 1, 0, 1, []),
		_snap("CH_052", 1, 0, 2, []),
		_snap("CH_046", 1, 3, 3, []),
	]


func _clear_mouse() -> void:
	for p: Variant in [_scene._route_panel, _scene._choice_panel, _scene._forge_panel,
			_scene._gear_shop_panel, _scene._atlas, _scene._hud, _scene._run_end]:
		if p != null:
			p._last_mouse = Vector2.INF
			p.queue_redraw()
	_scene._close_info()
	_scene.queue_redraw()


func _disable_panel_process() -> void:
	for p: Variant in [_scene._hud, _scene._route_panel, _scene._choice_panel,
			_scene._forge_panel, _scene._gear_shop_panel, _scene._atlas, _scene._run_end]:
		if p != null:
			p.set_process(false)


func _setup(seed_val: int, cell: int, snaps: Array, level: int = -1, gold: int = -1) -> void:
	if _scene._run_end.is_open():
		_scene._run_end.close()
	_scene._route_panel.close()
	_scene._choice_panel.close()
	_scene._gear_shop_panel.close()
	_scene._close_forge()
	_scene._atlas.close()
	_scene._run.start_flow(seed_val)
	if cell != 1:
		_scene._run.stage = 1
		_scene._run.cell = cell
		_scene._run.enter_node()
	if level > 0:
		_scene._run.level = level
	if gold >= 0:
		_scene._run.gold = gold
	_scene._run.inventory.clear()
	for id: String in ["EQP_001", "EQP_006", "EQP_002", "EQP_014", "EQP_020", "EQP_011", "EQP_037"]:
		_scene._run.inventory.append(id)
	_scene._player_board.clear()
	for s: Dictionary in snaps:
		_scene._player_board.append(s.duplicate(true))
	_scene._has_board_snapshot = not snaps.is_empty()
	_scene._run.board = _scene._player_board.duplicate(true)
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._roll_shop(true)
	_scene._start()
	_scene._enter_prepare()
	if _scene._run.is_choosing():
		_scene._open_route_panel()
	_clear_mouse()


func _setup_prepared(seed_val: int, cell: int, snaps: Array, level: int = -1, gold: int = -1) -> void:
	_setup(seed_val, cell, snaps, level, gold)
	if _scene._run.is_choosing():
		_scene._on_route_chosen(0)
	_clear_mouse()


func _set_inventory(ids: Array) -> void:
	_scene._run.inventory.clear()
	for id: Variant in ids:
		_scene._run.inventory.append(str(id))


func _capture(file_name: String) -> void:
	await _wait(3)
	var img := _vp.get_texture().get_image()
	img.save_png(OUT_DIR + "/" + file_name)
	print("[capture_gear] ", file_name)


func _find_elite_seed(cell: int) -> int:
	for s in range(1, 20000):
		for o: Dictionary in RunRoute.options(s, 1, cell):
			if str(o.get("tier", "")) == RunRoute.TIER_ELITE:
				return s
	return 1


func _run_all() -> void:
	await _wait(4)
	_disable_panel_process()
	# 1) 第 5 格选路（普通/普通/商店）
	_setup(12345, 5, _snaps, 4, 120)
	await _capture(SHOT_NAMES[0])
	# 2) 第 6 格选路（精英固定卡）
	_setup(12345, 6, _snaps, 4, 120)
	await _capture(SHOT_NAMES[1])
	# 3) 非第 6 格随机精英选路
	var eseed := _find_elite_seed(3)
	_setup(eseed, 3, _snaps, 4, 120)
	await _capture(SHOT_NAMES[2])
	# 4) 优质 3 选 1
	_setup_prepared(12345, 1, _snaps, 4, 200)
	_set_inventory(["EQP_001", "EQP_006", "EQP_014"])
	_scene._run.pending_rewards.clear()
	_scene._run._add_reward("elite", "优质")
	_scene._run.phase = RunState.Phase.SETTLE
	_scene._open_pending_reward()
	_clear_mouse()
	await _capture(SHOT_NAMES[3])
	_scene._choice_panel.close()
	# 5) 锻造台：空
	_setup_prepared(12345, 1, _snaps, 4, 260)
	_set_inventory(["EQP_001", "EQP_006", "EQP_014", "EQP_011", "EQP_077", "EQP_037", "EQP_020"])
	_scene._open_forge("")
	_clear_mouse()
	await _capture(SHOT_NAMES[4])
	# 6) 锻造台：优质候选
	_setup_prepared(12345, 1, _snaps, 4, 260)
	_set_inventory(["EQP_001", "EQP_006", "EQP_014", "EQP_011", "EQP_077", "EQP_037", "EQP_020"])
	_scene._open_forge("EQP_001")
	_scene._forge_panel.add_material("EQP_006")
	_clear_mouse()
	await _capture(SHOT_NAMES[5])
	# 7) 锻造台：传说候选
	_setup_prepared(12345, 1, _snaps, 4, 260)
	_set_inventory(["EQP_020", "EQP_011", "EQP_001", "EQP_006", "EQP_037"])
	_scene._open_forge("EQP_020")
	_scene._forge_panel.add_material("EQP_011")
	_clear_mouse()
	await _capture(SHOT_NAMES[6])
	# 8) 锻造台：转职
	_setup_prepared(12345, 1, _snaps, 4, 260)
	_set_inventory(["EQP_077", "EQP_001", "EQP_006", "EQP_014"])
	_scene._open_forge("EQP_077")
	_scene._forge_panel.add_material("EQP_001")
	_clear_mouse()
	await _capture(SHOT_NAMES[7])
	# 9) 锻造台：8 顶王冠
	_setup_prepared(12345, 1, _snaps, 4, 260)
	_set_inventory(["EQP_037", "EQP_020", "EQP_001", "EQP_006"])
	_scene._run.abyss_cores = 1
	_scene._open_forge("EQP_037")
	_clear_mouse()
	await _capture(SHOT_NAMES[8])
	# 10) 锻造台：不能合成
	_setup_prepared(12345, 1, _snaps, 4, 260)
	_set_inventory(["EQP_001", "EQP_020", "EQP_006"])
	_scene._open_forge("EQP_001")
	_scene._forge_panel.add_material("EQP_020")
	_clear_mouse()
	await _capture(SHOT_NAMES[9])
	# 11) 装备商店
	_setup(777, 5, _snaps, 4, 150)
	_scene._on_route_chosen(2)
	_clear_mouse()
	_scene._run.gold = 260
	_scene._run.buy_gear(0)
	_scene._gear_shop_panel.queue_redraw()
	await _capture(SHOT_NAMES[10])
	# 12) 商店收起
	_scene._gear_shop_panel._collapsed = true
	_scene._gear_shop_panel.queue_redraw()
	await _capture(SHOT_NAMES[11])
	# 13) 图鉴（默认选中：背包第 1 件）
	_setup_prepared(12345, 1, _snaps, 4, 120)
	_set_inventory(["EQP_001", "EQP_006", "EQP_014", "EQP_011", "EQP_037"])
	_scene._open_atlas()
	_clear_mouse()
	await _capture(SHOT_NAMES[12])
	# 14) 图鉴悬停
	_scene._atlas.select_item("EQP_052")
	var rect: Rect2 = _scene._atlas.item_rects().get("EQP_033", Rect2())
	if rect.has_area():
		_scene._atlas._last_mouse = rect.get_center()
		_scene._atlas.queue_redraw()
	await _capture(SHOT_NAMES[13])
	# 15) 背包旁按钮
	_setup_prepared(12345, 1, _snaps, 4, 120)
	_set_inventory(["EQP_001", "EQP_006", "EQP_014", "EQP_037", "EQP_077"])
	_clear_mouse()
	await _capture(SHOT_NAMES[14])
	# 16) 第 1 格选路（+win_gold 金）
	_setup(12345, 1, _snaps, 4, 120)
	await _capture(SHOT_NAMES[15])
	# 17~23) 图鉴各选中一张
	var atlas_inv := ["EQP_001", "EQP_001", "EQP_006", "EQP_014", "EQP_011", "EQP_048", "EQP_049", "EQP_077", "EQP_037", "EQP_031"]
	await _atlas_shot(SHOT_NAMES[16], "EQP_001", atlas_inv, 0)
	await _atlas_shot(SHOT_NAMES[17], "EQP_068", atlas_inv, 0)
	await _atlas_shot(SHOT_NAMES[18], "EQP_052", atlas_inv, 0)
	await _atlas_shot(SHOT_NAMES[19], "EQP_034", atlas_inv, 0)
	await _atlas_shot(SHOT_NAMES[20], "EQP_044", atlas_inv, 1)
	await _atlas_shot(SHOT_NAMES[21], "EQP_077", atlas_inv, 0)
	await _atlas_shot(SHOT_NAMES[22], "EQP_072", atlas_inv, 0)
	# 24) 商店里最长的羁绊标签（矮人/战士/重甲）
	var dwarf_snaps := _board_dwarves()
	for s: int in range(700, 900):
		_setup(s, 5, dwarf_snaps, 4, 150)
		_scene._on_route_chosen(2)
		var first_id := str((_scene._run.gear_shop[0] as Dictionary).get("id", "")) if not _scene._run.gear_shop.is_empty() else ""
		if GearRules.tier_of(first_id) == "quality" and GearRules.school_of(first_id) == "符文":
			break
	_clear_mouse()
	await _capture(SHOT_NAMES[23])
	_compose_sheet()
	print("[capture_gear] done seed_elite=%d" % eseed)
	_scene.queue_free()
	_vp.queue_free()
	await _wait(2)
	quit(0)


func _atlas_shot(file_name: String, selected_id: String, inv: Array, cores: int) -> void:
	_setup_prepared(12345, 1, _snaps, 4, 120)
	_set_inventory(inv)
	_scene._run.abyss_cores = cores
	_scene._open_atlas()
	_scene._atlas.select_item(selected_id)
	_clear_mouse()
	await _capture(file_name)


func _compose_sheet() -> void:
	var cols := 2
	var rows := int(ceil(float(SHOT_NAMES.size()) / float(cols)))
	var sheet := Image.create(W * cols, H * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.04, 0.07, 1.0))
	for i in SHOT_NAMES.size():
		var img := Image.new()
		var err := img.load(OUT_DIR + "/" + SHOT_NAMES[i])
		if err != OK:
			push_error("[capture_gear] 读取失败: %s" % SHOT_NAMES[i])
			continue
		var col := i % cols
		var row := int(i / float(cols))
		sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(col * W, row * H))
	sheet.save_png(OUT_DIR + "/" + SHEET)
	print("[capture_gear] sheet ", SHEET, " ", sheet.get_size())
