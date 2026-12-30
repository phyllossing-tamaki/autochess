# -*- coding: utf-8 -*-
## 选路卡上的事件和休息处、事件面板、招人、休息处三项、安心锻造、选角色和装备、下一场的截图（2× NEAREST）。
## godot --path . --audio-driver Dummy --resolution 960x540 -s res://scripts/dev/capture_events.gd -- <输出目录>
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


func _shot(label: String) -> void:
	for layer: Node in [_scene._hud, _scene._route_panel, _scene._choice_panel, _scene._forge_panel]:
		layer.set_process(false)
		layer._last_mouse = Vector2.INF
	_scene._update_visuals()
	for i in 5:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join(label + ".png"))


func _quiet(type: String, event_id: String = "") -> Dictionary:
	var out := {"type": type, "tier": "normal", "encounter": "", "power": 1.0, "reward_gold": 100}
	if event_id != "":
		out["event"] = event_id
	return out


func _to_cell(cell: int, options: Dictionary, gold: int = 180) -> void:
	_run.cell = cell
	_run.enter_node()
	for i: int in options:
		_run.route_options[i] = options[i]
	_run.level = 4
	_run.gold = gold
	_scene._roll_shop(true)
	_scene._start()
	_scene._enter_prepare()
	_scene._open_route_panel()


func _run_all() -> void:
	for i in 5:
		await process_frame
	_run = _scene._run
	_run.inventory.assign(["EQP_002", "EQP_004"])
	_to_cell(7, {1: _quiet("rest"), 2: _quiet("event", "EVT_008")})
	await _shot("1_route_rest_event")
	_scene._on_route_chosen(2)
	await _shot("2_event_008")
	_to_cell(4, {2: _quiet("event", "EVT_007")}, 0)
	_scene._on_route_chosen(2)
	_run.gold = 30
	_scene._refresh_visit_panel()
	await _shot("3_event_007_poor")
	_scene._on_reward_chosen(1)
	await _shot("4_recruit")
	_scene._on_reward_chosen(0)
	await _shot("5_after_choice")
	_to_cell(4, {2: _quiet("event", "EVT_002")})
	_scene._on_route_chosen(2)
	await _shot("6_event_002")
	_to_cell(7, {})
	_scene._on_route_chosen(1)
	await _shot("7_rest")
	_scene._on_reward_chosen(1)
	_scene._forge_panel.add_material("EQP_002")
	_scene._forge_panel.add_material("EQP_004")
	await _shot("8_rest_forge")
	await _all_events()
	await _picks()
	await _next_fight()
	quit()


func _unit(id: String, x: int, y: int) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters")[id]
	return _scene._add_char(id, str(row["icon"]), x, y, row)


func _bench(slot: int, id: String) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters")[id]
	_run.bench[slot] = _run.new_bench_entry({"id": id, "cost": row["cost"], "tex": row["icon"], "stats": row})
	return _run.bench[slot]["unit"]


func _enter_event(id: String, cell: int = 4) -> void:
	_to_cell(cell, {2: _quiet("event", id)})
	_scene._on_route_chosen(2)
	_scene._refresh_visit_panel()


## 23 个事件的面板拼成几张图，看文字放不放得下。
func _all_events() -> void:
	var area := Rect2i(ChoicePanel960.PANEL_RECT)
	var ids := RunEvents.ready_ids()
	_unit("CH_027", 0, 2)
	_unit("CH_039", 2, 2)
	for page in ceili(ids.size() / 6.0):
		var sheet := Image.create(area.size.x * 2, area.size.y * 3, false, Image.FORMAT_RGBA8)
		for k in 6:
			var i := page * 6 + k
			if i >= ids.size():
				break
			_enter_event(ids[i])
			_scene._choice_panel.set_process(false)
			_scene._choice_panel._last_mouse = Vector2.INF
			for f in 3:
				await process_frame
			var img := _vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, area, Vector2i(k % 2, k / 2) * area.size)
		sheet.save_png(_out.path_join("9_events_%d.png" % (page + 1)))


func _picks() -> void:
	_run.inventory.assign(["EQP_001", "EQP_002", "EQP_004", "EQP_013", "EQP_019"])
	_bench(0, "CH_011")
	_bench(1, "CH_010")
	_enter_event("EVT_003")
	_scene._on_reward_chosen(0)
	await _shot("10_pick_unit")
	_scene._visit_pick["unit"] = _run.bench[0]["unit"]
	_scene._open_visit_panel()
	await _shot("11_unit_picked")
	_scene._on_visit_skipped()
	_scene._on_visit_skipped()
	_enter_event("EVT_001")
	_scene._on_reward_chosen(0)
	_scene._visit_pick["gear"] = "EQP_001"
	_scene._open_visit_panel()
	await _shot("12_gear_picked")
	_scene._on_pick_confirmed()
	await _shot("13_gear_results")
	_scene._on_visit_skipped()
	_scene._on_visit_skipped()
	_enter_event("EVT_004")
	_scene._on_reward_chosen(0)
	await _shot("14_undead_pick")


func _next_fight() -> void:
	_run.next_fight = {"foe_atk": 10}
	_to_cell(8, {})
	await _shot("15_route_next_fight")
	_scene._on_route_chosen(0)
	_unit("CH_027", 0, 2)
	_unit("CH_039", 2, 2).star = 2
	var team: Array = _scene._units.filter(func(u: BattleUnit) -> bool: return u.side == 0)
	team[0].next_hp_cut = 30
	team[0].perm_hp = 60
	team[1].next_silence = true
	team[1].next_hp_cut = 50
	team[2].next_hp_cut = 30
	(_run.bench[0]["unit"] as BattleUnit).next_hp_cut = 30
	team[0].equips.assign(["EQP_001"])
	_run.next_fight = {"foe_atk": 10, "fewer_units": 6, "bets": [
		{"event": "EVT_023", "kind": "win", "sec": 0, "equips": ["EQP_077"], "pick": ["EQP_001", "EQP_003"]},
		{"event": "EVT_023", "kind": "leader", "sec": 0, "equips": ["EQP_070"], "pick": []},
		{"event": "EVT_021", "kind": "swift", "sec": 12, "equips": ["EQP_062"], "pick": []}]}
	_run.hunt_ledger_signed = true
	_scene._on_start_battle()
	await _shot("16_too_many_units")
	_scene._clear_hint()
	_scene._hud._last_mouse = _scene._hud._next_hint()["rect"].get_center()
	_scene._hud.queue_redraw()
	for i in 3:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join("17_next_fight_tooltip.png"))
	_scene._open_info(team[1])
	await _shot("18_unit_info")
	_scene._close_info()
	_run.next_fight["fewer_units"] = 0
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	await _shot("19_battle")
	_run.hunt_points = 11
	for u: BattleUnit in _scene._units:
		if u.side == 1:
			u.hp = 0
			_scene.sim._handle_death(u, _scene._units[0])
	_scene.sim.tick = 150
	_scene._finish_battle(true)
	await _shot("20_result")
	_scene._continue_after_settle()
	await _shot("21_bet_reward")
