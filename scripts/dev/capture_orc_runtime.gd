# -*- coding: utf-8 -*-
## 战帮试玩入口验收截图（非 headless，SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_orc_runtime.gd -- --bd=warband
## 也支持 --bd=warchief / --bd=goblin；输出到 docs/_local/warband_shots。
extends SceneTree

const OUT_DIR := "res://docs/_local/warband_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""
var _bd := "warband"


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


func _hover_synergy(trait_name: String) -> void:
	var rows: Array = _scene._hud._synergy_rows()
	var idx := -1
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("name", "")) == trait_name:
			idx = i
			break
	if idx < 0:
		print("[capture_orc] synergy not found: %s" % trait_name)
		return
	var sr: Rect2 = _scene._hud._synergy_rect(rows.size())
	var p := Vector2(sr.position.x + 42.0, sr.position.y + 22.0 + idx * _scene._hud.SYNERGY_ROW + 9.0)
	_hover(p)
	_scene._board_view.hover_cell = Vector2i(-1, -1)


func _shot(file_name: String) -> void:
	_scene._update_visuals()
	_scene.queue_redraw()
	_scene._hud.queue_redraw()
	for _i: int in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join(file_name))
	print("[capture_orc] %s %s" % [file_name, str(img.get_size())])


func _step() -> void:
	_scene._on_tick()
	_scene._hud._tick_feedback(0.0)


func _player_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0:
			out.append(u)
	return out


func _alive_tokens() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.is_token and u.is_alive():
			out.append(u)
	return out


func _start_battle() -> void:
	_hover(Vector2.INF)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._hud._tick_feedback(0.0)


func _run() -> void:
	for _i: int in 6:
		await process_frame
	_hover(Vector2.INF)
	_scene._trial_bd = _bd
	_scene._foe_scale = float(_scene._trial_default_foe_scale(_bd))
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()
	_scene._tick_timer.stop()
	for _i: int in 4:
		await process_frame
	await _shot("%s_prepare.png" % _bd)
	_hover_synergy("兽人")
	await _shot("%s_hover_orc.png" % _bd)
	# 装备悬停（第一页第 7 格 领军旗枪 / 也可看兽骨哨）
	if _bd == "warband":
		_hover(_scene._inventory_cell_rect(6).get_center())
		await _shot("hover_equip_007.png")
		_hover(_scene._inventory_cell_rect(10).get_center())
		await _shot("hover_equip_033.png")
	_hover(Vector2.INF)
	if _bd == "goblin":
		await _run_fight(false)
	else:
		await _run_fight(true)
	quit()


func _run_fight(capture_all: bool) -> void:
	_start_battle()
	var got_start := false
	var peak := 0
	var got_throw := false
	var got_charge := false
	var prev_cast_042 := 0
	var cast_pending_042 := false
	var prev_cast_043 := 0
	var cast_pending_043 := false
	for step_i: int in 360:
		if not _scene._run.is_battle():
			break
		_step()
		if not _scene._run.is_battle():
			break
		var alive := _alive_tokens().size()
		if not got_start and alive > 0 and _scene.sim.tick >= 2:
			await _shot("%s_start_summon.png" % _bd)
			got_start = true
		if alive > peak:
			peak = alive
			if _bd == "warband" and peak >= 3:
				await _shot("warband_max_tokens.png")
			if _bd == "goblin" and peak >= 4:
				await _shot("goblin_max_tokens.png")
		# 投掷手施法瞬间
		if _bd == "warband" and not got_throw:
			for u: BattleUnit in _player_units():
				if u.id == "CH_042" and u.side == 0:
					if u.cast_seq > prev_cast_042:
						cast_pending_042 = true
						prev_cast_042 = u.cast_seq
					elif cast_pending_042 and u.state != BattleUnit.State.CAST:
						await _shot("warband_throw.png")
						got_throw = true
						cast_pending_042 = false
					break
		# 酋长冲锋瞬间
		if _bd == "warchief" and not got_charge:
			for u: BattleUnit in _player_units():
				if u.id == "CH_043" and u.side == 0:
					if u.cast_seq > prev_cast_043:
						cast_pending_043 = true
						prev_cast_043 = u.cast_seq
					elif cast_pending_043 and u.state != BattleUnit.State.CAST:
						await _shot("warchief_charge.png")
						got_charge = true
						cast_pending_043 = false
					break
		if _bd == "warband" and got_start and got_throw and peak >= 4:
			# 再多看几帧后继续到战斗结束
			pass
	print("[capture_orc] %s ticks=%d peak=%d start=%s throw=%s charge=%s" % [
		_bd, int(_scene.sim.tick), peak, str(got_start), str(got_throw), str(got_charge)])
