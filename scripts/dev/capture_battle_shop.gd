# -*- coding: utf-8 -*-
## 商店信息条和战斗中买牌的截图（2× NEAREST）：准备、战斗、选路、装备商店、锻造、图鉴、概率说明、拖动出售、结算。
## godot --path . --audio-driver Dummy --resolution 960x540 -s res://scripts/dev/capture_battle_shop.gd -- <输出目录>
extends SceneTree

var _vp: SubViewport
var _scene: Node
var _run: RunState
var _out := "user://"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	_scene.run_flow = true
	_scene.debug_run_seed = "12345"
	_vp.add_child(_scene)
	_scene.get_node("BoardView").process_mode = Node.PROCESS_MODE_DISABLED
	_run_all()


func _hover(p: Vector2) -> void:
	for layer: Node in [_scene._hud, _scene._route_panel, _scene._gear_shop_panel, _scene._forge_panel, _scene._atlas]:
		layer.set_process(false)
	_scene._hud._last_mouse = p


func _shot(label: String) -> void:
	_scene._update_visuals()
	for i in 5:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join(label + ".png"))


func _to_cell(cell: int, level: int, gold: int) -> void:
	_run.stage = 1
	_run.cell = cell
	_run.enter_node()
	_run.level = level
	_run.exp = Economy.LEVEL_UP_COST[mini(level, 5) - 1] - 130
	_run.gold = gold
	_scene._roll_shop(true)
	_scene._start()
	_scene._enter_prepare()
	_scene._open_route_panel()


func _card(id: String) -> Dictionary:
	for c: Dictionary in _scene._shop_pool:
		if str(c["id"]) == id:
			var out := c.duplicate(true)
			out["sold"] = false
			return out
	return {}


func _run_all() -> void:
	for i in 5:
		await process_frame
	_run = _scene._run
	_hover(Vector2.INF)
	_to_cell(5, 5, 1234)
	await _shot("1_route")
	_hover(Vector2(260, 450))
	await _shot("1b_route_level_odds")
	_hover(Vector2.INF)

	var shop_i := 0
	for i in _run.route_options.size():
		if str(_run.route_options[i].get("type", "")) == RunRoute.TYPE_SHOP:
			shop_i = i
	_scene._on_route_chosen(shop_i)
	await _shot("2_gear_shop")
	_scene._on_gear_shop_leave()

	_to_cell(8, 5, 1234)
	_scene._on_route_chosen(0)
	for c: Array in [["CH_006", 3, 1], ["CH_010", 3, 2], ["CH_002", 0, 1], ["CH_007", 0, 2]]:
		_run.shop[0] = _card(str(c[0]))
		_scene._buy_card_to_board(0, Vector2i(int(c[1]), int(c[2])))
	for i in RunState.BENCH_SLOTS - 1:
		_run.shop[0] = _card(["CH_002", "CH_011", "CH_012", "CH_029", "CH_005", "CH_020", "CH_043", "CH_030"][i])
		_scene._buy_card_to_bench(0)
	_scene._roll_shop(true)
	_run.shop[1] = _card("CH_002")
	_run.gold = 1234
	await _shot("3_prepare")

	_hover(Vector2(260, 450))
	await _shot("4_level_odds")
	_run.level = 6
	await _shot("5_level_odds_max")
	_run.level = 5
	_hover(Vector2.INF)

	_scene._open_forge("")
	await _shot("6_forge")
	_hover(Vector2(260, 450))
	await _shot("6b_forge_level_odds")
	_hover(Vector2.INF)
	_scene._close_forge()
	_scene._open_atlas()
	await _shot("7_atlas")
	_scene._close_atlas()

	_scene._on_start_battle()
	_scene._tick_timer.stop()
	for i in 25:
		_scene._on_tick()
	_scene._buy_card_to_bench(1)
	_hover(_scene._shop_card_rect(2).get_center())
	await _shot("8_battle_card_tip")
	_hover(Vector2.INF)
	_scene._sell_board(_scene._units[0])
	await _shot("9_battle_hint")
	_scene._clear_hint()
	_scene._begin_drag(DragController.Source.BENCH, 3, null, Vector2.ZERO)
	_scene._update_press(Vector2(480, 500))
	_scene.debug_drag_pos = Vector2(480, 505)
	await _shot("10_battle_sell")
	_scene._cancel_drag()
	while _run.is_battle():
		_scene._on_tick()
	await _shot("11_settle_merged")
	quit()
