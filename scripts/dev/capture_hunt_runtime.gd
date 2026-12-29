# -*- coding: utf-8 -*-
## 狩猎试玩入口验收截图（非 headless，SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_hunt_runtime.gd -- --bd=hunt
## 输出到 docs/_local/hunt_shots。
extends SceneTree

const OUT_DIR := "res://docs/_local/hunt_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""
var _bd := "hunt"
var _hunt_eqs := ["EQP_011", "EQP_012", "EQP_036", "EQP_046", "EQP_047", "EQP_048", "EQP_049",
	"EQP_050", "EQP_051", "EQP_052", "EQP_053", "EQP_054", "EQP_055"]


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
		print("[capture_hunt] synergy not found: %s" % trait_name)
		return
	var sr: Rect2 = _scene._hud._synergy_rect(rows.size())
	var p := Vector2(sr.position.x + 42.0, sr.position.y + 22.0 + idx * _scene._hud.SYNERGY_ROW + 9.0)
	_hover(p)
	_scene._board_view.hover_cell = Vector2i(-1, -1)


func _hover_equip(eqp_id: String) -> bool:
	var rows: Array = _scene._inventory_rows()
	var idx := -1
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("id", "")) == eqp_id:
			idx = i
			break
	if idx < 0:
		print("[capture_hunt] equip not in inventory: %s" % eqp_id)
		return false
	var per_page: int = _scene.INVENTORY_COLUMNS * _scene.INVENTORY_ROWS
	_scene._inventory_tab = 0
	_scene._inventory_page = idx / per_page
	var cell_i := idx % per_page
	_hover(_scene._inventory_cell_rect(cell_i).get_center())
	return true


func _hover_card(card_id: String, slot: int = 0) -> void:
	var card: Dictionary = (_scene._card_by_id.get(card_id, {}) as Dictionary).duplicate(true)
	card["sold"] = false
	_scene._run.shop[slot] = card
	_hover(_scene._shop_card_rect(slot).get_center())


func _shot(file_name: String) -> void:
	_scene._update_visuals()
	_scene.queue_redraw()
	_scene._hud.queue_redraw()
	for _i: int in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join(file_name))
	print("[capture_hunt] %s %s" % [file_name, str(img.get_size())])


func _apply(bd: String) -> void:
	_scene._trial_bd = bd
	_scene._foe_scale = float(_scene._trial_default_foe_scale(bd))
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()
	if _scene._tick_timer != null:
		_scene._tick_timer.stop()
	_scene._hud.set_process(false)
	_hover(Vector2.INF)


func _step() -> void:
	_scene._on_tick()


func _run() -> void:
	for _i: int in 6:
		await process_frame
	_apply(_bd)
	await _shot("%s_prepare.png" % _bd)
	if _bd == "hunt":
		_hover_synergy("刺客")
		await _shot("hover_synergy_assassin.png")
		_hover_synergy("野兽")
		await _shot("hover_synergy_beast.png")
		for eqp_id: String in _hunt_eqs:
			if _hover_equip(eqp_id):
				await _shot("hover_equip_%s.png" % eqp_id.substr(4))
		for cid: String in ["CH_044", "CH_045", "CH_046"]:
			_hover_card(cid, 0)
			await _shot("hover_card_%s.png" % cid)
		_hover(Vector2.INF)
		await _run_fight_capture()
	# 其余入口的准备阶段也各截一张
	for other: String in ["nightmare", "wolf"]:
		if other == _bd:
			continue
		_apply(other)
		await _shot("%s_prepare.png" % other)
	quit()


func _run_fight_capture() -> void:
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._hud._tick_feedback(0.0)
	var got_crouch := false
	var got_landed := false
	var got_exec := false
	var jump_tick_seen := -1
	for step_i: int in 600:
		if not _scene._run.is_battle():
			break
		_step()
		if not _scene._run.is_battle():
			break
		if not got_crouch and _scene.sim.tick == 5:
			await _shot("hunt_crouch.png")
			got_crouch = true
		if jump_tick_seen < 0 and _scene.sim.tick >= 10:
			for u: BattleUnit in _scene._units:
				if u.side == 0 and u.jump_seq > 0:
					jump_tick_seen = _scene.sim.tick
					break
		if not got_landed and jump_tick_seen > 0 and _scene.sim.tick >= jump_tick_seen + 1:
			await _shot("hunt_landed.png")
			got_landed = true
		if not got_exec and not (_scene._hud._exec_floaters as Dictionary).is_empty():
			await _shot("hunt_execute.png")
			got_exec = true
	print("[capture_hunt] fight done win=%s tick=%d points=%d crouch=%s landed=%s exec=%s" % [
		str(bool(_scene._run.last_settle.get("win", false))), int(_scene.sim.tick),
		int(_scene._run.hunt_points), str(got_crouch), str(got_landed), str(got_exec)])
	await _shot("hunt_settle.png")
	_scene._continue_after_settle()
	_scene._hud.set_process(false)
	_hover(Vector2.INF)
	await _shot("hunt_ledger.png")
