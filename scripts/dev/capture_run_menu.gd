# -*- coding: utf-8 -*-
## 阶段 1 第 3/4 步截图：主菜单（无档 / 有档 / 损坏 / 确认框 / 声音关 / 悬停声音开关）、
## Esc 菜单（选路 / 商店 / 战斗）、双按钮结局画面。合成 2 列大图到 TMP\flow_menu_sheet.png。运行：
##   godot --path . --resolution 960x540 --audio-driver Dummy -s res://scripts/dev/capture_run_menu.gd
extends SceneTree

const W := 960
const H := 540
const OUT_DIR := "C:/Users/phyll/AppData/Local/Temp/opencode"
const CAP_SAVE := "user://test_run_save_cap.json"
const CAP_SETTINGS := "user://test_settings_cap.cfg"
const SHOT_MENU_NONE := "flow_shot_menu_none.png"
const SHOT_MENU_SAVE := "flow_shot_menu_save.png"
const SHOT_MENU_BROKEN := "flow_shot_menu_broken.png"
const SHOT_MENU_CONFIRM := "flow_shot_menu_confirm.png"
const SHOT_MENU_SOUND_OFF := "flow_shot_menu_sound_off.png"
const SHOT_MENU_SOUND_HOVER := "flow_shot_menu_sound_hover.png"
const SHOT_PAUSE_CHOOSE := "flow_shot_pause_choose.png"
const SHOT_PAUSE_PREPARE := "flow_shot_pause_prepare.png"
const SHOT_PAUSE_BATTLE := "flow_shot_pause_battle.png"
const SHOT_END := "flow_shot_end_two_buttons.png"
const SHEET := "flow_menu_sheet.png"

var _vp: SubViewport
var _shots: Array[String] = []
var _sfx: Node


func _initialize() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_run_all()


func _wait(frames: int = 3) -> void:
	for _i: int in frames:
		await process_frame


func _capture(file_name: String) -> void:
	await _wait(2)
	var img := _vp.get_texture().get_image()
	img.save_png(OUT_DIR + "/" + file_name)
	_shots.append(file_name)
	print("[capture_run_menu] ", file_name)


func _clear_cap() -> void:
	RunSave.clear(CAP_SAVE)


func _make_menu_save() -> void:
	var st := RunState.new()
	st.start_flow(12345)
	st.stage = 1
	st.cell = 5
	st.enter_node()
	st.choose_option(0)
	st.gold = 180
	st.insurance = 2
	RunSave.write(st, CAP_SAVE)


func _make_main(save_path: String) -> Node2D:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node2D
	main.save_path = save_path
	_vp.add_child(main)
	return main


func _free_main(main: Node2D) -> void:
	if main != null and is_instance_valid(main):
		main.queue_free()
	await _wait(2)


func _freeze_menu(menu: MainMenu960) -> void:
	menu.set_process(false)
	menu._last_mouse = Vector2.INF
	menu.queue_redraw()


func _make_snapshot(id: String, star: int, x: int, y: int, equips: Array = []) -> Dictionary:
	var row: Dictionary = {}
	for r: Dictionary in RuleData.table("characters"):
		if str(r.get("id", "")) == id:
			row = r
			break
	var hp := int(row.get("hp", 1))
	var atk := int(row.get("atk", 0))
	if star > 1:
		hp = maxi(1, int(round(float(hp) * Economy.star_hp_mult(star))))
		atk = maxi(0, int(round(float(atk) * Economy.star_atk_mult(star))))
	var eqs: Array = []
	for e: Variant in equips:
		eqs.append(str(e))
	return {
		"id": id, "tex": str(row.get("icon", "knight")),
		"x": x, "y": y, "star": star,
		"equips": eqs, "perm_hp": 0, "perm_hp_relic": 0,
		"stats": {
			"hp": hp, "atk": atk, "def": int(row.get("def", 0)),
			"atk_speed": float(row.get("atk_speed", 10)),
			"range": int(row.get("range", 1)),
			"mana": int(row.get("mana", 0)),
			"skill_id": str(row.get("skill_id", "")),
			"footprint": int(row.get("footprint", 1)),
		},
	}


func _freeze_battle(b: Node2D) -> void:
	b._hud.set_process(false)
	b._route_panel.set_process(false)
	b._run_end.set_process(false)
	b._pause_menu.set_process(false)
	b._hud._last_mouse = Vector2.INF
	b._route_panel._last_mouse = Vector2.INF
	b._run_end._last_mouse = Vector2.INF
	b._pause_menu._last_mouse = Vector2.INF
	b._close_info()
	b._hud.queue_redraw()
	b._route_panel.queue_redraw()
	b._run_end.queue_redraw()
	b._pause_menu.queue_redraw()
	b.queue_redraw()


func _capture_pause_stage(b: Node2D, file_name: String) -> void:
	_freeze_battle(b)
	b._open_pause_menu()
	# 截图脚本自己保持场景树非暂停，方便 SubViewport 继续重绘
	paused = false
	b._pause_menu.queue_redraw()
	await _capture(file_name)
	b._pause_menu.close()


func _run_all() -> void:
	await _wait(4)
	# Sfx autoload 的 _ready 已跑完，再换成独立测试设置文件，绝不碰玩家真正的 settings.cfg。
	_sfx = root.get_node_or_null("Sfx")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CAP_SETTINGS))
	if _sfx != null:
		_sfx.call("load_settings", CAP_SETTINGS)
		_sfx.call("set_enabled", true)
	_clear_cap()
	# 1) 主菜单 无存档
	var none_main := _make_main(CAP_SAVE)
	await _wait(3)
	var menu_none: MainMenu960 = none_main._menu
	_freeze_menu(menu_none)
	await _capture(SHOT_MENU_NONE)
	# 声音关闭 + 鼠标停在声音开关上（用测试设置文件切换）
	if _sfx != null:
		_sfx.call("set_enabled", false)
	menu_none._last_mouse = Vector2.INF
	menu_none.queue_redraw()
	await _capture(SHOT_MENU_SOUND_OFF)
	if _sfx != null:
		_sfx.call("set_enabled", true)
	menu_none._last_mouse = menu_none.sound_rect().get_center()
	menu_none.queue_redraw()
	await _capture(SHOT_MENU_SOUND_HOVER)
	await _free_main(none_main)

	# 2) 主菜单 有存档
	_clear_cap()
	_make_menu_save()
	var save_main := _make_main(CAP_SAVE)
	await _wait(3)
	var menu_save: MainMenu960 = save_main._menu
	_freeze_menu(menu_save)
	await _capture(SHOT_MENU_SAVE)
	# 4) 确认框
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = menu_save.new_game_rect().get_center()
	menu_save._unhandled_input(click)
	menu_save.queue_redraw()
	await _capture(SHOT_MENU_CONFIRM)
	await _free_main(save_main)

	# 3) 主菜单 存档损坏
	_clear_cap()
	var f := FileAccess.open(CAP_SAVE, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var broken_main := _make_main(CAP_SAVE)
	await _wait(3)
	var menu_broken: MainMenu960 = broken_main._menu
	_freeze_menu(menu_broken)
	await _capture(SHOT_MENU_BROKEN)
	await _free_main(broken_main)
	_clear_cap()

	# 5/6/7) Esc 菜单：选路 / 商店 / 战斗
	var b := (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate() as Node2D
	b.run_flow = true
	b.debug_run_seed = "12345"
	b.pause_sim = true
	b.save_path = CAP_SAVE
	_vp.add_child(b)
	await _wait(4)
	b._parse_trial_args()
	# CHOOSE（初始就是选路，保留 1 个骑士）
	await _capture_pause_stage(b, SHOT_PAUSE_CHOOSE)
	# PREPARE（商店）
	b._on_route_chosen(0)
	await _wait(3)
	await _capture_pause_stage(b, SHOT_PAUSE_PREPARE)
	# BATTLE
	b._on_start_battle()
	if b._tick_timer != null:
		b._tick_timer.stop()
	await _wait(3)
	await _capture_pause_stage(b, SHOT_PAUSE_BATTLE)
	b._pause_menu.close()
	b.queue_free()
	await _wait(2)
	_clear_cap()

	# 8) 双按钮结局画面（通关）
	var e := (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate() as Node2D
	e.run_flow = true
	e.debug_run_seed = "12345"
	e.pause_sim = true
	e.save_path = CAP_SAVE
	_vp.add_child(e)
	await _wait(4)
	e._run.start_flow(12345)
	e._run.stage = 1
	e._run.cell = 12
	e._run.enter_node()
	e._run.insurance = 2
	e._run.battles_lost = 1
	var board: Array = [
		_make_snapshot("CH_010", 1, 1, 1),
		_make_snapshot("CH_038", 1, 0, 1),
		_make_snapshot("CH_051", 2, 2, 1, ["EQP_001"]),
		_make_snapshot("CH_017", 1, 1, 0),
		_make_snapshot("CH_021", 1, 0, 0),
		_make_snapshot("CH_027", 1, 3, 1),
	]
	e._player_board.clear()
	for s: Dictionary in board:
		e._player_board.append(s.duplicate(true))
	e._has_board_snapshot = true
	e._run.board = e._player_board.duplicate(true)
	e._run.init_card_pool(e._shop_pool)
	e._roll_shop(true)
	e._start()
	e._enter_prepare()
	e._open_route_panel()
	e._on_route_chosen(0)
	e._on_start_battle()
	if e._tick_timer != null:
		e._tick_timer.stop()
	var dmg := 0
	for u: BattleUnit in e._units:
		if u.side == 0:
			u.damage_dealt = 1800 - dmg * 130
			dmg += 1
	e._finish_battle(true)
	e._continue_after_settle()
	_freeze_battle(e)
	e._run_end.queue_redraw()
	await _capture(SHOT_END)
	e.queue_free()
	await _wait(2)
	_clear_cap()

	_compose_sheet(_shots, 2, SHEET)
	for suf: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CAP_SETTINGS + suf))
	print("[capture_run_menu] done shots=%d" % _shots.size())
	quit(0)


func _compose_sheet(names: Array[String], cols: int, out_name: String) -> void:
	var rows := int(ceil(float(names.size()) / float(cols)))
	var sheet := Image.create(W * cols, H * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.04, 0.07, 1.0))
	for i in names.size():
		var img := Image.new()
		var err := img.load(OUT_DIR + "/" + names[i])
		if err != OK:
			push_error("[capture_run_menu] 读取失败: %s" % names[i])
			continue
		var col := i % cols
		var row := int(i / float(cols))
		sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(col * W, row * H))
	sheet.save_png(OUT_DIR + "/" + out_name)
	print("[capture_run_menu] sheet ", out_name, " ", sheet.get_size())
