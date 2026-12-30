# -*- coding: utf-8 -*-
## 第 6 格精英、遗物 3 选 1、签条款、顶栏下面的遗物条款条、结局画面的截图（2× NEAREST）。
## godot --path . --audio-driver Dummy --resolution 960x540 -s res://scripts/dev/capture_clauses.gd -- <输出目录>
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


func _hover_perk(i: int) -> void:
	_hover((_scene._hud._perk_entries()[i]["rect"] as Rect2).get_center())


func _shot(label: String) -> void:
	_scene._update_visuals()
	for i in 5:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join(label + ".png"))


func _to_cell(cell: int) -> void:
	_run.cell = cell
	_run.enter_node()
	_run.level = 5
	_run.gold = 300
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
	_to_cell(6)
	await _shot("1_route_cell6")
	_scene._on_route_chosen(0)
	for c: Array in [["CH_006", 3, 1], ["CH_010", 3, 2], ["CH_017", 2, 1], ["CH_007", 0, 2]]:
		_run.shop[0] = _card(str(c[0]))
		_scene._buy_card_to_board(0, Vector2i(int(c[1]), int(c[2])))
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	await _shot("2_settle")
	_scene._continue_after_settle()
	await _shot("3_gear_choice")
	_scene._on_reward_chosen(0)
	_run.pending_rewards[0]["options"] = ["REL_004", "REL_011", "REL_009"]
	_scene._open_pending_reward()
	await _shot("4_relic_choice")
	_scene._on_reward_chosen(0)
	_run.pending_rewards[0]["options"] = ["CLS_002", "CLS_001", "CLS_005"]
	_scene._open_pending_reward()
	await _shot("5_clause_choice")
	_run.relics.assign(RunRelics.ready_ids())
	_scene._choice_panel._collapsed = true
	_scene._choice_panel.queue_redraw()
	await _shot("5b_clause_collapsed")
	_run.relics.assign(["REL_004"])
	_scene._open_pending_reward()
	_scene._on_reward_chosen(0)
	_scene._on_route_chosen(0)
	_hover(Vector2.INF)
	await _shot("6_prepare_bar")
	_run.relics.assign(["REL_004", "REL_011"])
	_hover_perk(1)
	await _shot("7_relic_tooltip")
	_hover_perk(2)
	await _shot("8_clause_tooltip")
	_scene._on_start_battle()
	for i in 30:
		_scene._on_tick()
	_run.relics.assign(RunRelics.ready_ids())
	_run.clauses.assign(["CLS_002", "CLS_003", "CLS_006"])
	_hover_perk(15)
	await _shot("9_battle_full_bar")
	_hover(Vector2.INF)
	_scene._tick_timer.stop()
	_run.phase = RunState.Phase.CLEARED
	_scene._run_end.open()
	await _shot("10_end_full")
	quit()
