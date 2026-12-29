# -*- coding: utf-8 -*-
## 奥术超载试玩入口验收截图（非 headless，SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_arcane_runtime.gd -- --bd=arcane
## 输出到 docs/_local/arcane_shots。
extends SceneTree

const OUT_DIR := "res://docs/_local/arcane_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""
var _bd := "arcane"
var _eqs := ["EQP_056", "EQP_057", "EQP_058", "EQP_059", "EQP_060", "EQP_061", "EQP_011", "EQP_047"]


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
		print("[capture_arcane] synergy not found: %s" % trait_name)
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
		print("[capture_arcane] equip not in inventory: %s" % eqp_id)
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
	print("[capture_arcane] %s %s" % [file_name, str(img.get_size())])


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
	_scene._hud._ui_time = 0.0
	_hover(Vector2.INF)


func _run() -> void:
	for _i: int in 6:
		await process_frame
	_apply("arcane")
	await _shot("arcane_prepare.png")
	_hover_synergy("法师")
	await _shot("hover_synergy_mage.png")
	for eqp_id: String in _eqs:
		if _hover_equip(eqp_id):
			await _shot("hover_equip_%s.png" % eqp_id.substr(4))
	for cid: String in ["CH_047", "CH_048", "CH_049"]:
		_hover_card(cid, 0)
		await _shot("hover_card_%s.png" % cid)
	_hover(Vector2.INF)
	await _run_fight_capture()
	for other: String in ["overload", "elfmage"]:
		_apply(other)
		await _shot("%s_prepare.png" % other)
	quit()


func _is_chainable(u: BattleUnit) -> bool:
	var st: Dictionary = _scene._arcane_bar_state(u)
	return bool(st.get("visible", false))


func _run_fight_capture() -> void:
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._hud._tick_feedback(0.0)
	var got_battle := false
	var got_dim := false
	var got_heal := false
	var got_chain := false
	for _step_i: int in 900:
		if not _scene._run.is_battle():
			break
		_scene._on_tick()
		_scene._hud._tick_feedback(0.1)
		if not _scene._run.is_battle():
			break
		if not got_battle and _scene.sim.tick == 2:
			await _shot("arcane_battle.png")
			got_battle = true
		if not got_dim:
			var dim_any := false
			var dim_ranged := false
			for u: BattleUnit in _scene._units:
				if u == null or u.side != 0 or not u.is_alive() or not _is_chainable(u):
					continue
				var st: Dictionary = _scene._arcane_bar_state(u)
				if not bool(st.get("bright", true)):
					dim_any = true
					if u.x <= 1:
						dim_ranged = true
			if dim_ranged and not dim_any:
				dim_any = true
			if dim_ranged:
				await _shot("arcane_half_line.png")
				got_dim = true
		if not got_heal and not (_scene._hud._arcane_heal_floaters as Dictionary).is_empty():
			await _shot("arcane_heal.png")
			got_heal = true
		if not got_chain and not (_scene._hud._chain_floaters as Dictionary).is_empty() \
				and not (_scene._hud._backlash_floaters as Dictionary).is_empty():
			await _shot("arcane_chain_backlash.png")
			got_chain = true
	print("[capture_arcane] fight done win=%s tick=%d battle=%s dim=%s heal=%s chain=%s" % [
		str(bool(_scene._run.last_settle.get("win", false))), int(_scene.sim.tick),
		str(got_battle), str(got_dim), str(got_heal), str(got_chain)])
	await _shot("arcane_settle.png")
