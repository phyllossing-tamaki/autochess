# -*- coding: utf-8 -*-
## D3 试玩入口非 headless 验收截图（SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_oath_runtime.gd -- --bd=oath
## 也支持 --bd=human / --bd=reroll；输出到 docs/_local/oath_shots。
extends SceneTree

const OUT_DIR := "res://docs/_local/oath_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""
var _bd := "oath"


func _initialize() -> void:
	for arg: Variant in OS.get_cmdline_user_args():
		var s := str(arg).strip_edges()
		if s.begins_with("--bd="):
			_bd = s.trim_prefix("--bd=").strip_edges()
	_out = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(_out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	_scene.pause_sim = true
	_vp.add_child(_scene)
	_scene.get_node("BoardView").process_mode = Node.PROCESS_MODE_DISABLED
	_run()


func _hover(p: Vector2) -> void:
	_scene._hud.set_process(false)
	_scene._hud._last_mouse = p
	_scene._hud.queue_redraw()


func _shot(file_name: String) -> void:
	_scene._update_visuals()
	_scene._hud.queue_redraw()
	for _i: int in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join(file_name))
	print("[capture_oath] %s %s" % [file_name, str(img.get_size())])


func _hover_synergy(trait_name: String) -> void:
	var rows: Array = _scene._hud._synergy_rows()
	var idx := -1
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("name", "")) == trait_name:
			idx = i
			break
	if idx < 0:
		print("[capture_oath] synergy not found: %s" % trait_name)
		return
	var sr: Rect2 = _scene._hud._synergy_rect(rows.size())
	var p := Vector2(sr.position.x + 42.0, sr.position.y + 22.0 + idx * _scene._hud.SYNERGY_ROW + 9.0)
	_hover(p)
	_scene._board_view.hover_cell = Vector2i(-1, -1)


func _run() -> void:
	for _i: int in 6:
		await process_frame
	_hover(Vector2.INF)
	if _bd == "reroll":
		await _shot("reroll_prepare.png")
		quit()
		return
	if _bd == "human":
		await _shot("human_prepare.png")
		_hover_synergy("人族")
		await _shot("human_synergy_hover.png")
		_hover(Vector2.INF)
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		_scene._hud._tick_feedback(0.0)
		var got_plus := false
		for _step: int in 240:
			if not _scene._run.is_battle():
				break
			_scene._on_tick()
			_scene._hud._tick_feedback(0.0)
			if not got_plus and not _scene._hud._hp_floaters.is_empty():
				await _shot("human_battle_plus.png")
				got_plus = true
		print("[capture_oath] human battle ticks=%d plus=%s" % [int(_scene.sim.tick), str(got_plus)])
		quit()
		return
	# oath
	await _shot("oath_prepare.png")
	_hover_synergy("人族")
	await _shot("oath_synergy_hover.png")
	_hover(Vector2.INF)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._hud._tick_feedback(0.0)
	var oath_rule: OathRules = _scene._oath_rule()
	var got_bar := false
	var got_plus := false
	var got_flash := false
	var got_info := false
	for _step: int in 280:
		if not _scene._run.is_battle():
			break
		_scene._on_tick()
		_scene._hud._tick_feedback(0.0)
		if not got_bar:
			for u: BattleUnit in _scene._units:
				if u != null and u.side == 0 and u.is_alive() and oath_rule.is_oath_bearer(u):
					if oath_rule.counter_count(u) == 0 and oath_rule.oath_ratio(u) > 0.18:
						await _shot("oath_battle_bar.png")
						got_bar = true
						break
		if not got_plus and not _scene._hud._hp_floaters.is_empty():
			await _shot("oath_stack_plus.png")
			got_plus = true
		if got_plus and not got_info:
			for u: BattleUnit in _scene._units:
				if u != null and u.side == 0 and u.stacked_hp > 0:
					_scene._open_info(u)
					_scene._info_panel.position = Vector2(300, 72)
					_scene._refresh_info()
					await _shot("oath_info_plus.png")
					_scene._close_info()
					got_info = true
					break
		if not got_flash:
			for u: BattleUnit in _scene._units:
				if u != null and oath_rule.counter_count(u) > 0 and _scene._hud._oath_flash_until.has(u):
					await _shot("oath_counter_flash.png")
					got_flash = true
					break
		if got_bar and got_plus and got_flash and got_info:
			break
	print("[capture_oath] oath ticks=%d bar=%s plus=%s flash=%s info=%s" % [
		int(_scene.sim.tick), str(got_bar), str(got_plus), str(got_flash), str(got_info)])
	quit()
