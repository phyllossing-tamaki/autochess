# -*- coding: utf-8 -*-
## 第 2.6 步截图（960×540）：图鉴 6 页签/滚动/合成树，商店 12 格/悬停/确认/卖装备/旧 4 格。
## godot --path . --resolution 960x540 --audio-driver Dummy -s res://scripts/dev/capture_gear26.gd
extends SceneTree

const W := 960
const H := 540
const OUT_DIR := "C:/Users/phyll/AppData/Local/Temp/opencode"
const SHOT_NAMES: Array[String] = [
	"gear26_atlas_tab_all.png",
	"gear26_atlas_tab_weapon.png",
	"gear26_atlas_tab_armor.png",
	"gear26_atlas_tab_support.png",
	"gear26_atlas_tab_transform.png",
	"gear26_atlas_tab_crown.png",
	"gear26_atlas_scroll_mid.png",
	"gear26_atlas_scroll_bottom.png",
	"gear26_atlas_basic.png",
	"gear26_atlas_quality.png",
	"gear26_atlas_legend_hunt.png",
	"gear26_atlas_transform.png",
	"gear26_atlas_crown.png",
	"gear26_atlas_long_effect.png",
	"gear26_shop_full.png",
	"gear26_shop_hover_shelf.png",
	"gear26_shop_hover_my.png",
	"gear26_shop_buy_confirm.png",
	"gear26_shop_sell_confirm.png",
	"gear26_shop_my_scroll.png",
	"gear26_shop_sold.png",
	"gear26_shop_old4.png",
	"gear26_shop_collapsed.png",
]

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
		push_error("[capture_gear26] battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.run_flow = true
	_scene.debug_run_seed = "12345"
	_scene.pause_sim = true
	_scene.save_path = ""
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
		"id": id, "tex": str(row.get("icon", "knight")),
		"x": x, "y": y, "star": star, "equips": eqs,
		"perm_hp": 0, "perm_hp_relic": 0,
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


func _disable_panel_process() -> void:
	for p: Variant in [_scene._hud, _scene._route_panel, _scene._choice_panel,
			_scene._forge_panel, _scene._gear_shop_panel, _scene._atlas, _scene._run_end]:
		if p != null:
			p.set_process(false)


func _clear_mouse() -> void:
	for p: Variant in [_scene._route_panel, _scene._choice_panel, _scene._forge_panel,
			_scene._gear_shop_panel, _scene._atlas, _scene._hud, _scene._run_end]:
		if p != null:
			p._last_mouse = Vector2.INF
	if _scene._atlas != null:
		_scene._atlas._queue_redraw_all()
	if _scene._gear_shop_panel != null:
		_scene._gear_shop_panel._queue_redraw_all()
	_scene._close_info()
	_scene.queue_redraw()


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
	print("[capture_gear26] ", file_name)


func _atlas_state(inv: Array, selected: String, tab_idx: int, left_scroll: float = 0.0, cores: int = 0) -> void:
	_setup_prepared(12345, 1, _snaps, 4, 120)
	_set_inventory(inv)
	_scene._run.abyss_cores = cores
	_scene._open_atlas()
	var at: GearAtlas960 = _scene._atlas
	at.set_tab(tab_idx)
	at.select_item(selected, false)
	at.set_left_scroll(left_scroll)
	_clear_mouse()
	at.queue_redraw()


func _atlas_tree_shot(file_name: String, inv: Array, selected: String, cores: int = 0) -> void:
	_setup_prepared(12345, 1, _snaps, 4, 120)
	_set_inventory(inv)
	_scene._run.abyss_cores = cores
	_scene._open_atlas()
	var at: GearAtlas960 = _scene._atlas
	at.select_item(selected, true)
	at.set_right_scroll(0.0)
	_clear_mouse()
	at.queue_redraw()
	await _capture(file_name)


func _setup_shop(seed_val: int, gold: int, inv: Array) -> GearShopPanel960:
	_setup(seed_val, 5, _snaps, 4, 150)
	_scene._on_route_chosen(2)
	var panel: GearShopPanel960 = _scene._gear_shop_panel
	_scene._run.gold = gold
	_set_inventory(inv)
	panel._rebuild_my_entries()
	panel.set_my_scroll(0.0)
	panel._confirm = {}
	panel._collapsed = false
	panel._rebuild_my_entries()
	panel._update_my_canvas()
	panel._queue_redraw_all()
	_clear_mouse()
	return panel


func _run_all() -> void:
	await _wait(4)
	_disable_panel_process()
	var inv := ["EQP_001", "EQP_001", "EQP_006", "EQP_014", "EQP_011", "EQP_048", "EQP_049", "EQP_077", "EQP_037", "EQP_031"]
	# 图鉴 6 个页签
	_atlas_state(inv, "EQP_001", 0)
	await _capture(SHOT_NAMES[0])
	_atlas_state(inv, "EQP_001", 1)
	await _capture(SHOT_NAMES[1])
	_atlas_state(inv, "EQP_003", 2)
	await _capture(SHOT_NAMES[2])
	_atlas_state(inv, "EQP_004", 3)
	await _capture(SHOT_NAMES[3])
	_atlas_state(inv, "EQP_034", 4)
	await _capture(SHOT_NAMES[4])
	_atlas_state(inv, "EQP_044", 5, 0.0, 1)
	await _capture(SHOT_NAMES[5])
	# 滚到中间 / 底部
	_setup_prepared(12345, 1, _snaps, 4, 120)
	_set_inventory(inv)
	_scene._open_atlas()
	var at: GearAtlas960 = _scene._atlas
	at.set_tab(0)
	at.select_item("EQP_001", false)
	at.set_left_scroll(at.left_scroll_max() * 0.5)
	_clear_mouse()
	at.queue_redraw()
	await _capture(SHOT_NAMES[6])
	at.set_left_scroll(at.left_scroll_max())
	_clear_mouse()
	at.queue_redraw()
	await _capture(SHOT_NAMES[7])
	# 各合成树
	await _atlas_tree_shot(SHOT_NAMES[8], inv, "EQP_001")
	await _atlas_tree_shot(SHOT_NAMES[9], inv, "EQP_068")
	await _atlas_tree_shot(SHOT_NAMES[10], inv, "EQP_052")
	await _atlas_tree_shot(SHOT_NAMES[11], inv, "EQP_034")
	await _atlas_tree_shot(SHOT_NAMES[12], inv, "EQP_044", 1)
	await _atlas_tree_shot(SHOT_NAMES[13], inv, "EQP_072")
	# 商店
	var shop_inv := ["EQP_007", "EQP_008", "EQP_011", "EQP_048", "EQP_037", "EQP_077"]
	var panel := _setup_shop(777, 500, shop_inv)
	await _capture(SHOT_NAMES[14])
	# 货架悬停（第 9 格优质）
	panel._last_mouse = panel.card_rect(9).get_center()
	panel._queue_redraw_all()
	await _capture(SHOT_NAMES[15])
	# 右侧悬停（第一条）
	_clear_mouse()
	panel._last_mouse = panel.my_screen_rect(0).get_center()
	panel._queue_redraw_all()
	await _capture(SHOT_NAMES[16])
	# 买确认
	_clear_mouse()
	panel._click_shelf(8)
	panel._queue_redraw_all()
	await _capture(SHOT_NAMES[17])
	# 卖确认（穿在骑士身上的铁剑）
	panel = _setup_shop(777, 500, shop_inv)
	var wear_idx := -1
	var entries := panel._run.gear_sale_entries()
	for i in entries.size():
		if str(entries[i].get("wearer", "")) != "":
			wear_idx = i
			break
	if wear_idx >= 0:
		panel._click_my(wear_idx)
	else:
		panel._click_my(0)
	panel._queue_redraw_all()
	await _capture(SHOT_NAMES[18])
	# 20+ 件时滚动
	panel = _setup_shop(777, 500, shop_inv)
	var many: Array = []
	for rep in 4:
		for id in ["EQP_001", "EQP_002", "EQP_003", "EQP_004", "EQP_005", "EQP_006", "EQP_007"]:
			many.append(id)
	_set_inventory(many)
	panel._rebuild_my_entries()
	panel.set_my_scroll(panel.my_scroll_max() * 0.5)
	_clear_mouse()
	panel._queue_redraw_all()
	await _capture(SHOT_NAMES[19])
	# 已售
	panel = _setup_shop(777, 500, shop_inv)
	panel._click_shelf(6)
	panel._accept_confirm()
	panel._click_shelf(0)
	panel._accept_confirm()
	panel._rebuild_my_entries()
	_clear_mouse()
	panel._queue_redraw_all()
	await _capture(SHOT_NAMES[20])
	# 旧 4 格
	panel = _setup_shop(777, 500, shop_inv)
	panel._run.gear_shop.clear()
	panel._run.gear_shop.append({"id": "EQP_001", "cost": 20, "sold": false})
	panel._run.gear_shop.append({"id": "EQP_007", "cost": 80, "sold": false})
	panel._run.gear_shop.append({"id": "EQP_011", "cost": 80, "sold": true})
	panel._run.gear_shop.append({"id": "EQP_077", "cost": 40, "sold": false})
	panel._rebuild_my_entries()
	panel._queue_redraw_all()
	_clear_mouse()
	await _capture(SHOT_NAMES[21])
	# 收起状态（右上“看棋盘”）：只剩顶部小条
	panel._collapsed = true
	panel._queue_redraw_all()
	_clear_mouse()
	await _capture(SHOT_NAMES[22])
	print("[capture_gear26] done")
	_scene.queue_free()
	_vp.queue_free()
	await _wait(2)
	quit(0)
