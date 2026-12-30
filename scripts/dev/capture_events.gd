# -*- coding: utf-8 -*-
## 选路卡上的事件和休息处、事件面板、招人、休息处三项、安心锻造的截图（2× NEAREST）。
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
	quit()
