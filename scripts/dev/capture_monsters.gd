# -*- coding: utf-8 -*-
## 怪物上场的截图：选路卡、看对手、红格子、落下的闪光、五种精英怪同屏（2× NEAREST）。
## godot --path . --audio-driver Dummy --resolution 960x540 -s res://scripts/dev/capture_monsters.gd -- <输出目录>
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
	_scene.map_intro = true
	_vp.add_child(_scene)
	_scene.get_node("BoardView").process_mode = Node.PROCESS_MODE_DISABLED
	_run_all()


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


func _fight(encounter: String, tier: String) -> void:
	_run.phase = RunState.Phase.CHOOSE
	_run.route_pick = -1
	_run.route_options.assign([{"type": "battle", "tier": tier, "encounter": encounter, "power": 1.5, "reward_gold": 0}])
	_scene._on_route_chosen(0)


func _tick_until(cond: Callable) -> void:
	_scene._tick_timer.stop()
	for i in 250:
		if cond.call() or _run.phase != RunState.Phase.BATTLE:
			return
		_scene._on_tick()


func _run_all() -> void:
	for i in 5:
		await process_frame
	_run = _scene._run
	for layer: Node in [_scene._hud, _scene._route_panel, _scene._boss_panel]:
		layer.set_process(false)
		layer._last_mouse = Vector2.INF
	_scene._map_intro.modulate.a = 1.0
	_scene._map_intro._age = 1.0
	await _shot("0_map_intro")
	_scene._map_intro.close()
	_run.map_seen = true
	_to_cell(3)
	await _shot("1_route_cell3")
	_to_cell(6)
	await _shot("2_route_cell6")
	_fight("ENC_CELLAR_D3", "elite")
	for c: Array in [["CH_006", 3, 1], ["CH_010", 3, 2], ["CH_017", 2, 1], ["CH_007", 0, 2]]:
		_run.shop[0] = _card(str(c[0]))
		_scene._buy_card_to_board(0, Vector2i(int(c[1]), int(c[2])))
	_scene._board_view.hover_cell = Vector2i(4, 1)
	await _shot("3_prepare_elite")
	for u: BattleUnit in _scene._units:
		if u.id == "MON_011":
			_scene._open_info(u)
			break
	await _shot("4_info")
	_scene._close_info()
	_scene._board_view.hover_cell = Vector2i(-1, -1)
	_scene._on_start_battle()
	var rule: MonsterRules = _scene._monster_rule()
	_tick_until(func() -> bool: return not rule.areas.is_empty() \
		and int(rule.areas[0]["at"]) - _scene.sim.tick <= 3)
	await _shot("5_red_cells")
	_tick_until(func() -> bool: return not rule.bursts.is_empty())
	await _shot("6_burst")
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	_run.pending_rewards.clear()
	_to_cell(12)
	await _shot("7_boss_card")
	_fight("ENC_CELLAR_D1", "elite")
	_scene._on_start_battle()
	_tick_until(func() -> bool: return _scene._units.any(func(u: BattleUnit) -> bool: return u.summoned))
	await _shot("8_summons")
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	_run.pending_rewards.clear()
	for boss: String in RunMaps.row(_run.map_id)["bosses"]:
		await _boss_shots(boss)
	quit()


## 每个 Boss：选路卡、说明面板、两个技能的悬停预览、单位详情、蓄力。
func _boss_shots(boss: String) -> void:
	var tag := "b_" + boss.trim_prefix("ENC_CELLAR_").to_lower()
	_run.boss_id = boss
	_to_cell(12)
	await _shot(tag + "_1_card")
	_scene._open_boss_panel()
	await _shot(tag + "_2_panel")
	_scene._close_boss_panel()
	_scene._on_route_chosen(0)
	for c: Array in [["CH_006", 3, 1], ["CH_010", 3, 2], ["CH_017", 2, 1], ["CH_007", 0, 2], ["CH_006", 1, 3]]:
		_run.shop[0] = _card(str(c[0]))
		_run.gold = 300
		_scene._buy_card_to_board(0, Vector2i(int(c[1]), int(c[2])))
	for i in 2:
		var spot: Dictionary = _scene._hud.boss_skill_tags()[i]
		_scene._hud._last_mouse = (spot["rect"] as Rect2).get_center()
		_scene._hud._update_boss_hover()
		await _shot("%s_%d_hover" % [tag, 3 + i])
	_scene._hud._last_mouse = Vector2.INF
	_scene._hud._update_boss_hover()
	_scene._board_view.hover_cell = Vector2i(5, 1)
	_scene._open_info(_scene._stage_boss())
	await _shot(tag + "_6_info")
	_scene._close_info()
	_scene._board_view.hover_cell = Vector2i(-1, -1)
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			u.max_hp *= 20
			u.hp = u.max_hp
	_scene._on_start_battle()
	var rule: MonsterRules = _scene._monster_rule()
	_tick_until(func() -> bool: return _scene.sim.tick >= 130 and not rule.charges.is_empty() \
		and int(rule.charges.values()[0]["at"]) - _scene.sim.tick <= 5)
	await _shot(tag + "_5_charge")
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	_run.pending_rewards.clear()
