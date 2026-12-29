# -*- coding: utf-8 -*-
## 正式流程截图：选路（第 1 格 / 第 8 格 6 人队 / 悬停 / Boss / 备战 / 困难结算）+ 三种结局；
## 拼两张 2 列大图到 TMP。运行：
##   godot --path . --resolution 960x540 -s res://scripts/dev/capture_run_flow.gd
extends SceneTree

const W := 960
const H := 540
const OUT_DIR := "C:/Users/phyll/AppData/Local/Temp/opencode"
const SHOT_CELL1 := "flow_shot_route_cell1.png"
const SHOT_CELL8 := "flow_shot_route_cell8.png"
const SHOT_HOVER := "flow_shot_route_hover.png"
const SHOT_BOSS := "flow_shot_route_boss.png"
const SHOT_PREPARE := "flow_shot_prepare.png"
const SHOT_HARD_SETTLE := "flow_shot_hard_settle.png"
const SHOT_CLEARED := "flow_shot_end_cleared.png"
const SHOT_STAGE_END := "flow_shot_end_stage_end.png"
const SHOT_GAME_OVER := "flow_shot_end_game_over.png"
const SHEET_ROUTE := "flow_route_sheet.png"
const SHEET_END := "flow_end_sheet.png"

var _vp: SubViewport
var _scene: Node
var _route_sheet_imgs: Array[String] = []
var _end_sheet_imgs: Array[String] = []
var _chars: Dictionary = {}
var _equips: Array[String] = []
var _by_icon: Dictionary = {}


func _initialize() -> void:
	for row: Dictionary in RuleData.table("characters"):
		_chars[str(row.get("id", ""))] = row
	for row2: Dictionary in RuleData.table("equipment"):
		if str(row2.get("rarity", "")) in ["基础", "优质"]:
			_equips.append(str(row2.get("id", "")))
	if _equips.is_empty():
		for row3: Dictionary in RuleData.table("equipment"):
			_equips.append(str(row3.get("id", "")))
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("[capture_run_flow] battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.run_flow = true
	_scene.debug_run_seed = "12345"
	_scene.pause_sim = true
	_vp.add_child(_scene)
	var bv: Node = _scene.get_node_or_null("BoardView")
	if bv != null:
		bv.process_mode = Node.PROCESS_MODE_DISABLED
	_run_all()


func _wait(frames: int = 3) -> void:
	for _i: int in frames:
		await process_frame


func _snap(id: String, star: int, x: int, y: int, equips: Array = []) -> Dictionary:
	var row: Dictionary = _chars.get(id, {})
	var hp := int(row.get("hp", 1))
	var atk := int(row.get("atk", 0))
	if star > 1:
		hp = maxi(1, int(round(float(hp) * Economy.star_hp_mult(star))))
		atk = maxi(0, int(round(float(atk) * Economy.star_atk_mult(star))))
	var eqs: Array = []
	for e: Variant in equips:
		eqs.append(str(e))
	return {
		"id": id,
		"tex": str(row.get("icon", "knight")),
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


func _clear_mouse() -> void:
	_scene._route_panel._last_mouse = Vector2.INF
	_scene._hud._last_mouse = Vector2.INF
	_scene._run_end._last_mouse = Vector2.INF
	_scene._close_info()
	_scene._hud.queue_redraw()
	_scene._route_panel.queue_redraw()
	_scene._run_end.queue_redraw()
	_scene.queue_redraw()


func _setup(seed_val: int, cell: int, snaps: Array, level: int = -1, gold: int = -1) -> void:
	if _scene._run_end.is_open():
		_scene._run_end.close()
	_scene._run.start_flow(seed_val)
	if cell != 1:
		_scene._run.stage = 1
		_scene._run.cell = cell
		_scene._run.enter_node()
	if level > 0:
		_scene._run.level = level
	if gold >= 0:
		_scene._run.gold = gold
	_scene._player_board.clear()
	for s: Dictionary in snaps:
		_scene._player_board.append(s.duplicate(true))
	_scene._has_board_snapshot = not snaps.is_empty()
	_scene._run.board = _scene._player_board.duplicate(true)
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._roll_shop(true)
	_scene._start()
	_scene._enter_prepare()
	if _scene._run.is_choosing():
		_scene._open_route_panel()
	_clear_mouse()


func _capture(file_name: String) -> void:
	await _wait(2)
	var img := _vp.get_texture().get_image()
	var path := OUT_DIR + "/" + file_name
	img.save_png(path)
	print("[capture_run_flow] ", file_name)


func _find_seed(cell: int, enc_id: String, tier: String) -> int:
	for s in range(1, 5000):
		for o: Dictionary in RunRoute.options(s, 1, cell):
			if str(o.get("encounter", "")) == enc_id and str(o.get("tier", "")) == tier:
				return s
	return 1


func _board_six() -> Array:
	return [
		_snap("CH_010", 1, 1, 1),
		_snap("CH_038", 1, 0, 1),
		_snap("CH_051", 2, 2, 1),
		_snap("CH_017", 1, 1, 0),
		_snap("CH_021", 1, 0, 0),
		_snap("CH_027", 1, 3, 1),
	]


func _board_ten() -> Array:
	var ids := ["CH_010", "CH_038", "CH_051", "CH_017", "CH_021", "CH_027", "CH_001", "CH_006", "CH_007", "CH_002"]
	var pos := [[1, 1], [0, 1], [2, 1], [3, 1], [0, 0], [1, 0], [2, 0], [3, 0], [0, 2], [1, 2]]
	var out: Array = []
	for i in ids.size():
		var eqs: Array = []
		for k in 3:
			if not _equips.is_empty():
				eqs.append(_equips[(i * 3 + k) % _equips.size()])
		var star := 2 if i < 6 else 1
		if i == 2:
			star = 3
		out.append(_snap(str(ids[i]), star, int(pos[i][0]), int(pos[i][1]), eqs))
	return out


func _run_all() -> void:
	await _wait(4)
	_scene._hud.set_process(false)
	_scene._route_panel.set_process(false)
	_scene._run_end.set_process(false)
	# 1) 第 1 格选路
	_setup(12345, 1, [_snap("CH_001", 1, 1, 1)], 1, 50)
	await _wait(3)
	await _capture(SHOT_CELL1)
	_route_sheet_imgs.append(SHOT_CELL1)

	# 2) 第 8 格 6 人队选路（含 符文工坊：最长角色名 矮人火枪手 + 3 条激活羁绊）
	var seed8 := _find_seed(8, "ENC_S1_D4", RunRoute.TIER_NORMAL)
	if seed8 == 1:
		seed8 = _find_seed(8, "ENC_S1_D4", RunRoute.TIER_HARD)
	_setup(seed8, 8, _board_six(), 4, 120)
	await _wait(3)
	await _capture(SHOT_CELL8)
	_route_sheet_imgs.append(SHOT_CELL8)

	# 3) 悬停说明（悬停 符文工坊 的 矮人火枪手）
	var card_i := -1
	for i in _scene._route_panel._cards.size():
		var c: Dictionary = _scene._route_panel._cards[i]
		if str((c["enc"] as Dictionary).get("id", "")) == "ENC_S1_D4":
			card_i = i
	if card_i >= 0:
		var entries: Array = _scene._route_panel._cards[card_i]["units"]
		for e: Dictionary in entries:
			var u: BattleUnit = e["unit"]
			if _scene._display_name(u) == "矮人火枪手":
				_scene._route_panel._last_mouse = (e["cell"] as Rect2).get_center()
				break
		_scene._route_panel.queue_redraw()
	await _wait(3)
	await _capture(SHOT_HOVER)
	_route_sheet_imgs.append(SHOT_HOVER)
	_clear_mouse()

	# 4) Boss 卡（第 12 格）
	_setup(12345, 12, _board_six(), 4, 150)
	await _wait(3)
	await _capture(SHOT_BOSS)
	_route_sheet_imgs.append(SHOT_BOSS)

	# 5) 选完后的备战画面（第 8 格选 符文工坊 普通）
	_setup(seed8, 8, _board_six(), 4, 120)
	_scene._on_route_chosen(card_i)
	await _wait(3)
	await _capture(SHOT_PREPARE)
	_route_sheet_imgs.append(SHOT_PREPARE)

	# 6) 困难胜利结算（第 8 格）
	_setup(seed8, 8, _board_six(), 4, 120)
	var hard_i := 0
	for i in _scene._run.route_options.size():
		if str(_scene._run.route_options[i].get("tier", "")) == RunRoute.TIER_HARD:
			hard_i = i
	_scene._on_route_chosen(hard_i)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	await _wait(3)
	await _capture(SHOT_HARD_SETTLE)
	_route_sheet_imgs.append(SHOT_HARD_SETTLE)

	# 7) 通关结局（10 人满装备）
	_setup(12345, 12, _board_ten(), 7, 200)
	_scene._run.insurance = 2
	_scene._run.battles_lost = 1
	_scene._on_route_chosen(0)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var dmg_i := 0
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			u.damage_dealt = 1800 - dmg_i * 130
			dmg_i += 1
	_scene._finish_battle(true)
	_scene._continue_after_settle()
	_clear_mouse()
	await _wait(3)
	await _capture(SHOT_CLEARED)
	_end_sheet_imgs.append(SHOT_CLEARED)

	# 8) 未击败 Boss（第 1 段结束）
	var five := _board_six().slice(0, 5)
	_setup(12345, 12, five, 5, 150)
	_scene._run.insurance = 2
	_scene._run.battles_lost = 1
	_scene._on_route_chosen(0)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	dmg_i = 0
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			u.damage_dealt = 900 - dmg_i * 90
			dmg_i += 1
	_scene._finish_battle(false)
	_scene._continue_after_settle()
	_clear_mouse()
	await _wait(3)
	await _capture(SHOT_STAGE_END)
	_end_sheet_imgs.append(SHOT_STAGE_END)

	# 9) 保险用尽（倒在第 9/12 回合，输给 巨熊领地（困难））
	var seed9 := _find_seed(9, "ENC_S1_D2", RunRoute.TIER_HARD)
	_setup(seed9, 9, _board_six(), 4, 180)
	_scene._run.insurance = 0
	_scene._run.battles_lost = 3
	var pick_i := 0
	for i in _scene._run.route_options.size():
		if str(_scene._run.route_options[i].get("encounter", "")) == "ENC_S1_D2" \
				and str(_scene._run.route_options[i].get("tier", "")) == RunRoute.TIER_HARD:
			pick_i = i
	_scene._on_route_chosen(pick_i)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	dmg_i = 0
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			u.damage_dealt = 700 - dmg_i * 80
			dmg_i += 1
	_scene._finish_battle(false)
	_scene._continue_after_settle()
	_clear_mouse()
	await _wait(3)
	await _capture(SHOT_GAME_OVER)
	_end_sheet_imgs.append(SHOT_GAME_OVER)

	_compose_sheet(_route_sheet_imgs, 2, SHEET_ROUTE)
	_compose_sheet(_end_sheet_imgs, 2, SHEET_END)
	print("[capture_run_flow] done seed8=%d seed9=%d" % [seed8, seed9])
	quit(0)


func _compose_sheet(names: Array[String], cols: int, out_name: String) -> void:
	var rows := int(ceil(float(names.size()) / float(cols)))
	var sheet := Image.create(W * cols, H * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.04, 0.07, 1.0))
	for i in names.size():
		var img := Image.new()
		var err := img.load(OUT_DIR + "/" + names[i])
		if err != OK:
			push_error("[capture_run_flow] 读取失败: %s" % names[i])
			continue
		var col := i % cols
		var row := int(i / float(cols))
		sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(col * W, row * H))
	sheet.save_png(OUT_DIR + "/" + out_name)
	print("[capture_run_flow] sheet ", out_name, " ", sheet.get_size())
