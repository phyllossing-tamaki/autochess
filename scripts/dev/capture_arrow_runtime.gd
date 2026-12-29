# -*- coding: utf-8 -*-
## 箭雨试玩入口验收截图（非 headless，SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_arrow_runtime.gd
## 输出到 docs/_local/arrow_shots。
extends SceneTree

const OUT_DIR := "res://docs/_local/arrow_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""
var _eqs := ["EQP_062", "EQP_063", "EQP_064", "EQP_065", "EQP_066", "EQP_067", "EQP_068", "EQP_069",
	"EQP_049", "EQP_008", "EQP_024"]
var _cards := ["CH_050", "CH_051", "CH_002", "CH_024", "CH_025", "CH_030"]


func _initialize() -> void:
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
		print("[capture_arrow] synergy not found: %s" % trait_name)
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
		print("[capture_arrow] equip not in inventory: %s" % eqp_id)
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
	print("[capture_arrow] %s %s" % [file_name, str(img.get_size())])


func _apply(bd: String) -> void:
	_scene._trial_bd = bd
	_scene._foe_scale = float(_scene._trial_default_foe_scale(bd))
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._run.round_num = 1
	_scene._run.insurance = RunState.START_INSURANCE
	_scene._run.last_settle = {}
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
	_apply("arrow")
	await _shot("arrow_prepare.png")
	_hover_synergy("游侠")
	await _shot("hover_synergy_ranger.png")
	_hover_synergy("精灵")
	await _shot("hover_synergy_elf.png")
	for eqp_id: String in _eqs:
		if _hover_equip(eqp_id):
			await _shot("hover_equip_%s.png" % eqp_id.substr(4))
	for cid: String in _cards:
		_hover_card(cid, 0)
		await _shot("hover_card_%s.png" % cid)
	_hover(Vector2.INF)
	# 标准队战斗：齐射 + 闪避飘字 + 结算
	_apply("arrow")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var got_volley := false
	var got_dodge := false
	var got_root := false
	for _step: int in 900:
		if not _scene._run.is_battle():
			break
		_scene._on_tick()
		_scene._hud._tick_feedback(0.1)
		if not _scene._run.is_battle():
			break
		if not got_volley and _scene._hud._arrow_flights.size() >= 5:
			await _shot("arrow_volley.png")
			got_volley = true
		if not got_dodge and not _scene._hud._dodge_floaters.is_empty():
			await _shot("arrow_dodge.png")
			got_dodge = true
		if not got_root and not _scene._hud._root_floaters.is_empty():
			await _shot("arrow_root.png")
			got_root = true
	await _shot("arrow_settle.png")
	print("[capture_arrow] arrow fight volley=%s dodge=%s root=%s win=%s tick=%d" % [
		str(got_volley), str(got_dodge), str(got_root),
		str(bool(_scene._run.last_settle.get("win", false))), int(_scene.sim.tick)])
	# 火枪队：手套金币飘字 + 结算
	_apply("musket")
	await _shot("musket_prepare.png")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var got_glove := false
	for _step2: int in 1200:
		if not _scene._run.is_battle():
			break
		_scene._on_tick()
		_scene._hud._tick_feedback(0.1)
		if not _scene._run.is_battle():
			break
		if not got_glove and not _scene._hud._glove_floaters.is_empty():
			await _shot("musket_glove.png")
			got_glove = true
	await _shot("musket_settle.png")
	print("[capture_arrow] musket fight glove=%s win=%s tick=%d glove_gold=%s" % [
		str(got_glove), str(bool(_scene._run.last_settle.get("win", false))),
		int(_scene.sim.tick), str(_scene._run.last_settle.get("glove", 0))])
	# 三星游侠：准备 + 战斗（齐射/箭矢）
	_apply("ranger")
	await _shot("ranger_prepare.png")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var got_rvolley := false
	var got_bracer_volley := false
	for _step3: int in 1500:
		if not _scene._run.is_battle():
			break
		_scene._on_tick()
		_scene._hud._tick_feedback(0.1)
		if not _scene._run.is_battle():
			break
		if not got_rvolley and _scene._hud._arrow_flights.size() >= 5:
			await _shot("ranger_volley.png")
			got_rvolley = true
		if not got_bracer_volley and _scene.sim.tick >= 30 and not _scene._hud._arrow_flights.is_empty():
			await _shot("ranger_battle.png")
			got_bracer_volley = true
	await _shot("ranger_settle.png")
	print("[capture_arrow] ranger fight volley=%s battle=%s win=%s tick=%d" % [
		str(got_rvolley), str(got_bracer_volley),
		str(bool(_scene._run.last_settle.get("win", false))), int(_scene.sim.tick)])
	quit()
