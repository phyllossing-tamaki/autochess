# -*- coding: utf-8 -*-
## 一次截出战斗界面的各个状态（2× NEAREST）。
## godot --path . --resolution 960x540 -s res://scripts/dev/capture_battle_states.gd -- <输出目录> [dusk]
extends SceneTree

var _vp: SubViewport
var _scene: Node
var _out := "user://"
var _dusk := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_dusk = args.size() > 1 and args[1] == "dusk"
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	_scene.pause_sim = true
	_scene.dusk = _dusk
	_vp.add_child(_scene)
	_scene.get_node("BoardView").process_mode = Node.PROCESS_MODE_DISABLED
	_run()


## 鼠标在 SubViewport 里不可用：停掉界面层的跟随，直接写悬停点。
func _hover(p: Vector2) -> void:
	_scene._hud.set_process(false)
	_scene._hud._last_mouse = p


func _shot(label: String) -> void:
	_scene._update_visuals()
	for i in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join("%s%s.png" % ["dusk_" if _dusk else "", label]))


func _run() -> void:
	for i in 5:
		await process_frame
	var run: RunState = _scene._run
	run.gold = 10000
	_scene._buy_card_to_bench(0)
	_scene._buy_card_to_bench(1)
	_scene._buy_card_to_board(2, Vector2i(1, 2))
	_scene._buy_card_to_board(3, Vector2i(0, 1))
	_scene._run.shop_locked = false
	_scene._roll_shop(true)
	run.gold = 45
	_hover(Vector2(60, 40))
	await _shot("1_prepare_synergy_tip")

	_hover(Vector2(30, 390))
	_scene._board_view.hover_cell = Vector2i(1, 1)
	_scene._show_hint("人口已满（4/4），先升级或下阵")
	await _shot("2_equip_tip_aura")

	_hover(Vector2.INF)
	_scene._clear_hint()
	_scene._drag.begin(DragController.Source.BENCH, 0, null, Vector2.ZERO)
	_scene._drag.active = true
	_scene._prepare_drag()
	_scene.debug_drag_pos = _scene._proj.cell_center(Vector2i(2, 3))
	await _shot("3_drag_board")
	_scene.debug_drag_pos = _scene.SHOP_RECT.get_center()
	await _shot("4_drag_sell")
	_scene._finish_drag_state()
	_scene._board_view.hover_cell = Vector2i(-1, -1)

	_scene._right_tab = 1
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	for i in 40:
		if not _scene.sim.is_over():
			_scene._on_tick()
	await _shot("5_battle")
	_scene._open_info(_scene._units[0])
	await _shot("6_info")
	_scene._close_info()
	for i in 1000:
		if run.is_battle():
			_scene._on_tick()
	await _shot("7_settle")
	quit()
