# -*- coding: utf-8 -*-
## 装备获取第 2 步界面单测：真实 battle_960 场景 + 鼠标事件。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_gear_ui.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const SAVE := "user://test_gear_ui_save.json"

var _pass := 0
var _fail := 0
var _packed: PackedScene


func _initialize() -> void:
	_packed = load(BATTLE_PATH) as PackedScene
	RunSave.clear(SAVE)
	_run_all()


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _wait(frames: int = 1) -> void:
	for _i: int in frames:
		await process_frame


func _deep_eq(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	if ta != tb:
		if (ta == TYPE_INT or ta == TYPE_FLOAT) and (tb == TYPE_INT or tb == TYPE_FLOAT):
			return float(a) == float(b)
		return false
	if ta == TYPE_DICTIONARY:
		var da: Dictionary = a
		var db: Dictionary = b
		if da.size() != db.size():
			return false
		for k: Variant in da:
			if not db.has(k) or not _deep_eq(da[k], db[k]):
				return false
		return true
	if ta == TYPE_ARRAY:
		var aa: Array = a
		var ab: Array = b
		if aa.size() != ab.size():
			return false
		for i in aa.size():
			if not _deep_eq(aa[i], ab[i]):
				return false
		return true
	return a == b


func _new_battle(save_path: String = "", seed_val: int = 12345, resume: Dictionary = {},
		run_flow: bool = true) -> Node2D:
	var b := _packed.instantiate() as Node2D
	b.run_flow = run_flow
	if run_flow:
		b.debug_run_seed = str(seed_val)
	b.pause_sim = true
	b.save_path = save_path
	if not resume.is_empty():
		b.resume_data = resume
	root.add_child(b)
	await _wait(2)
	if b._tick_timer != null:
		b._tick_timer.stop()
	return b


func _free_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.queue_free()
	await _wait(2)


func _click(b: Node2D, pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = button
	down.pressed = true
	down.position = pos
	down.global_position = pos
	b._unhandled_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = button
	up.pressed = false
	up.position = pos
	up.global_position = pos
	b._unhandled_input(up)


func _drag(b: Node2D, from: Vector2, to: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	down.global_position = from
	b._unhandled_input(down)
	var mv := InputEventMouseMotion.new()
	mv.position = from + Vector2(16, 0)
	mv.global_position = mv.position
	b._unhandled_input(mv)
	var mv2 := InputEventMouseMotion.new()
	mv2.position = to
	mv2.global_position = to
	b._unhandled_input(mv2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	up.global_position = to
	b._unhandled_input(up)


func _key(b: Node2D, keycode: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.pressed = pressed
		b._unhandled_input(ev)


func _inv_cell(b: Node2D, eqp_id: String) -> Vector2:
	var rows: Array = b._inventory_rows()
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("id", "")) == eqp_id:
			return b._inventory_cell_rect(i).get_center()
	return Vector2(-1, -1)


func _unit_screen(b: Node2D, u: BattleUnit) -> Vector2:
	var i: int = (b._units as Array).find(u)
	if i < 0:
		return Vector2(-1, -1)
	return b._view_foot(i) - Vector2(0, 24)


func _setup_choose(b: Node2D, cell: int, seed_val: int) -> void:
	b._run.start_flow(seed_val)
	if cell != 1:
		b._run.stage = 1
		b._run.cell = cell
		b._run.enter_node()
	b._player_board.clear()
	b._has_board_snapshot = false
	b._run.init_card_pool(b._shop_pool)
	b._roll_shop(true)
	b._start()
	b._enter_prepare()
	if b._run.is_choosing():
		b._open_route_panel()
	_clear_mouse(b)


func _setup_prepare(b: Node2D, seed_val: int) -> void:
	_setup_choose(b, 1, seed_val)
	b._on_route_chosen(0)
	_clear_mouse(b)


func _clear_mouse(b: Node2D) -> void:
	for p: Variant in [b._route_panel, b._choice_panel, b._forge_panel, b._gear_shop_panel, b._atlas]:
		if p != null:
			p._last_mouse = Vector2.INF
	b._hud._last_mouse = Vector2.INF
	b._close_info()
	b.queue_redraw()


func _state_eq(a: Dictionary, b: Dictionary) -> bool:
	return _deep_eq(a, b)


func _equip_row(id: String) -> Dictionary:
	var raw: Variant = RuleData.index("equipment").get(id, {})
	return raw if raw is Dictionary else {}


func _run_all() -> void:
	await _test_forge_panel()
	await _test_choice_flow()
	await _test_shop_panel()
	await _test_atlas()
	await _test_ui_text_and_tags()
	await _test_win_gold_ui()
	await _test_backpack_buttons()
	await _test_save_reload()
	await _test_old_hard_save()
	await _test_legacy_pending()
	RunSave.clear(SAVE)
	print("gear ui: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# 锻造台
# ---------------------------------------------------------------------------

func _test_forge_panel() -> void:
	var b := await _new_battle("", 12345)
	_setup_prepare(b, 12345)
	var run: RunState = b._run
	run.inventory.clear()
	for id: String in ["EQP_001", "EQP_006", "EQP_002"]:
		run.inventory.append(id)
	run.gold = 500
	# 背包旁按钮：空台子
	_click(b, b.BAG_FORGE_BTN.get_center())
	_check(b._forge_open and b._forge_panel.visible
		and b._forge_panel.material_ids() == ["", ""],
		"backpack forge button opens empty forge panel")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	_check(not b._forge_open, "close button closes forge panel")
	# 右键放料 + 数量不超过背包
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_check(b._forge_open and b._forge_panel.material_ids() == ["EQP_001", ""],
		"right-click inventory places first material")
	_check(run.inventory.size() == 3, "material slot is only a mark until confirm")
	_click(b, _inv_cell(b, "EQP_001"))
	_check(b._forge_panel.material_ids() == ["EQP_001", ""],
		"cannot place more copies than inventory has")
	_click(b, _inv_cell(b, "EQP_006"))
	_check(b._forge_panel.material_ids() == ["EQP_001", "EQP_006"]
		and run.forge_cache.has("EQP_001+EQP_006")
		and b._forge_panel.candidate_ids().size() == 3,
		"left-click second material fills slot and rolls 3 candidates")
	var cands_first: Array[String] = b._forge_panel.candidate_ids().duplicate()
	# 点材料格取下，再换一件
	_click(b, ForgePanel960.MAT2_RECT.get_center())
	_check(b._forge_panel.material_ids() == ["EQP_001", ""], "click material slot clears it")
	_click(b, _inv_cell(b, "EQP_002"))
	_check(b._forge_panel.material_ids() == ["EQP_001", "EQP_002"],
		"replace second material from backpack")
	_click(b, ForgePanel960.MAT2_RECT.get_center())
	_click(b, _inv_cell(b, "EQP_006"))
	# Esc 关闭再开，候选不变
	_key(b, KEY_ESCAPE)
	_check(not b._forge_open, "Esc closes forge panel")
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_006"))
	_check(b._forge_panel.material_ids() == ["EQP_001", "EQP_006"]
		and b._forge_panel.candidate_ids() == cands_first,
		"reopen same pair keeps cached candidates")
	# 刷新 10 金
	var gold0 := run.gold
	_click(b, ForgePanel960.REFRESH_RECT.get_center())
	_check(run.gold == gold0 - Economy.GEAR_REFRESH_COST and b._forge_open
		and b._forge_panel.candidate_ids().size() == 3
		and b._forge_panel.selected_id() == "",
		"refresh pair costs 10 gold and keeps 3 candidates")
	# 选中 + 确认才扣
	var cands: Array[String] = b._forge_panel.candidate_ids()
	var chosen := cands[0]
	_click(b, b._forge_panel.candidate_rect(0).get_center())
	_check(b._forge_panel.selected_id() == chosen and run.gold == gold0 - 10
		and run.inventory.has("EQP_001") and run.inventory.has("EQP_006"),
		"selecting candidate does not deduct yet")
	_click(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(run.gold == gold0 - 10 - Economy.GEAR_QUALITY_COST
		and b._forge_open and b._forge_panel.material_ids() == ["", ""]
		and not run.inventory.has("EQP_001") and not run.inventory.has("EQP_006")
		and run.inventory.has(chosen) and b._hint_text.contains("锻造成功"),
		"confirm crafts quality, clears slots, keeps panel open")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())

	# 锻出传说
	run.inventory.clear()
	run.inventory.append("EQP_014")
	run.inventory.append("EQP_015")
	run.gold = 200
	_click(b, _inv_cell(b, "EQP_014"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_015"))
	_check(b._forge_panel.candidate_ids() == ["EQP_037"], "legend pair shows 亡灵 legend EQP_037")
	_click(b, b._forge_panel.candidate_rect(0).get_center())
	_click(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(run.inventory == ["EQP_037"] and run.gold == 200 - Economy.GEAR_LEGEND_COST,
		"craft legend via panel (-80 gold)")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())

	# 锻出转职
	run.inventory.clear()
	run.inventory.append("EQP_077")
	run.inventory.append("EQP_001")
	run.gold = Economy.GEAR_TRANSFORM_COST
	_click(b, _inv_cell(b, "EQP_077"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_001"))
	var tr_ids: Array[String] = b._forge_panel.candidate_ids()
	_check(tr_ids.size() == 2 and tr_ids.has("EQP_034") and tr_ids.has("EQP_074"),
		"proto + 铁剑 shows 战士转 / 兽人转")
	_click(b, b._forge_panel.candidate_rect(0).get_center())
	var tr_pick: String = b._forge_panel.selected_id()
	_click(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(run.inventory == [tr_pick] and run.gold == 0, "craft transform via panel (-80 gold)")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())

	# 不能合成原因 / 金币不够候选照样看
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_020")
	run.gold = 100
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_020"))
	_check(b._forge_panel.candidate_ids().is_empty()
		and b._forge_panel.reason_text() == "要放 2 件同档的装备",
		"cannot-combine reason shown in candidate area")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_034")
	run.gold = 100
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_034"))
	_check(b._forge_panel.candidate_ids().is_empty()
		and b._forge_panel.reason_text() == "转职不能当材料",
		"transform cannot be used as normal forging material")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_006")
	run.gold = 0
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_006"))
	_check(b._forge_panel.candidate_ids().size() == 3
		and b._forge_panel.reason_text() == "金币不足",
		"candidates still visible without enough gold")
	_click(b, b._forge_panel.candidate_rect(0).get_center())
	_click(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(b._forge_open and b._hint_text.contains("金币") and run.gold == 0
		and run.inventory.has("EQP_001") and run.inventory.has("EQP_006")
		and b._forge_panel.material_ids() == ["EQP_001", "EQP_006"],
		"confirm without gold fails and keeps materials")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())

	# 拖到面板上放料；背包变化自动清空格
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_006")
	run.gold = 100
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_drag(b, _inv_cell(b, "EQP_006"), Vector2(600, 100))
	_check(b._forge_panel.material_ids() == ["EQP_001", "EQP_006"],
		"drag inventory item onto forge panel adds material")
	run.inventory.erase("EQP_001")
	b._forge_panel._sync_inventory()
	_check(b._forge_panel.material_ids()[0] == "" and b._forge_panel.material_ids()[1] == "EQP_006",
		"inventory change clears missing material slot")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())

	# 点背包/商店/备战席不关闭；点棋盘、右键空白关闭
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_006")
	b._open_forge("EQP_001")
	b._forge_panel.add_material("EQP_006")
	_click(b, b.SHOP_RECT.position + Vector2(4, 4))
	_check(b._forge_open, "click shop area does not close forge")
	_click(b, Vector2(192 + 8 * 64 + 32, 384 + 32))
	_check(b._forge_open, "click bench area does not close forge")
	_click(b, Vector2(120, 250))
	_check(not b._forge_open, "click board outside panel closes forge")
	b._open_forge("EQP_001")
	_click(b, Vector2(120, 250), MOUSE_BUTTON_RIGHT)
	_check(not b._forge_open, "right-click blank outside panel closes forge")

	# 8 顶王冠
	var crown_rects: Array = []
	var crown_ids: Array[String] = []
	run.inventory.clear()
	run.inventory.append("EQP_037")
	run.gold = Economy.GEAR_CROWN_COST
	run.abyss_cores = 1
	_click(b, _inv_cell(b, "EQP_037"), MOUSE_BUTTON_RIGHT)
	_check(b._forge_panel.is_crown_mode() and b._forge_panel.crown_ids().size() == 8,
		"legend in slot1 enters crown mode with 8 crowns")
	crown_ids = b._forge_panel.crown_ids().duplicate()
	var inside_ok := true
	var overlap_ok := true
	for i in 8:
		var r: Rect2 = b._forge_panel.crown_rect(i)
		crown_rects.append(r)
		if not ForgePanel960.PANEL_RECT.encloses(r) or not r.grow(-1.0).has_area():
			inside_ok = false
		for j in range(i + 1, 8):
			if r.intersects(b._forge_panel.crown_rect(j)):
				overlap_ok = false
	_check(inside_ok, "8 crown cards all inside forge panel")
	_check(overlap_ok, "8 crown cards do not overlap")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	var all_crowns_ok := true
	for ci in crown_ids.size():
		run.inventory.clear()
		run.inventory.append("EQP_037")
		run.gold = Economy.GEAR_CROWN_COST
		run.abyss_cores = 1
		b._open_forge("EQP_037")
		var cid := crown_ids[ci]
		var idx: int = b._forge_panel.crown_ids().find(cid)
		if idx < 0:
			all_crowns_ok = false
			continue
		_click(b, b._forge_panel.crown_rect(idx).get_center())
		_click(b, ForgePanel960.CONFIRM_RECT.get_center())
		if run.inventory != [cid] or run.gold != 0 or run.abyss_cores != 0 or not b._forge_open:
			all_crowns_ok = false
		b._close_forge()
	_check(all_crowns_ok, "each of 8 crowns can be clicked and crafted")
	# 王冠模式里转职不能塞进材料
	run.inventory.clear()
	run.inventory.append("EQP_037")
	run.inventory.append("EQP_034")
	run.gold = Economy.GEAR_CROWN_COST
	run.abyss_cores = 1
	b._open_forge("EQP_037")
	_click(b, _inv_cell(b, "EQP_034"))
	_check(b._forge_panel.is_crown_mode() and b._forge_panel.material_ids() == ["EQP_037", ""]
		and b._forge_panel.crown_ids().size() == 8,
		"transform cannot be put into crown mode material slot")
	b._close_forge()
	await _free_node(b)


# ---------------------------------------------------------------------------
# 3 选 1 奖励流程
# ---------------------------------------------------------------------------

func _choice_card_ids(panel: ChoicePanel960) -> Array[String]:
	var out: Array[String] = []
	for card: Dictionary in panel._cards:
		var row: Variant = card.get("icon_row", {})
		out.append(str((row as Dictionary).get("id", "")) if row is Dictionary else "")
	return out


func _test_choice_flow() -> void:
	var b := await _new_battle("", 12345)
	_setup_choose(b, 6, 12345)
	var run: RunState = b._run
	_check(run.route_options.all(func(o: Dictionary) -> bool: return str(o["tier"]) == "elite"),
		"cell 6 cards are all elite")
	_click(b, b._route_panel._cards[2]["rect"].get_center())
	_check(run.phase == RunState.Phase.PREPARE and str(run.current_option()["tier"]) == "elite",
		"click elite route card enters prepare")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.phase == RunState.Phase.BATTLE, "elite battle starts")
	if b._tick_timer != null:
		b._tick_timer.stop()
	b._finish_battle(true)
	_check(run.phase == RunState.Phase.SETTLE and run.pending_rewards.size() == 3
		and b._result_text.contains("还有 1 份装备 3 选 1") and b._result_text.contains("还有 1 份遗物 3 选 1")
		and b._result_text.contains("还有 1 份条款要签"),
		"cell 6 elite win queues gear, relic, clause and says so")
	_check(not b._choice_panel.visible, "choice panel waits for settle continue click")
	_click(b, Vector2(480, 300))
	_check(b._choice_panel.visible and b._choice_panel.card_count() == 3,
		"continue opens 3-choice panel")
	var expected_ids: Array[String] = []
	for raw: Variant in (run.pending_rewards[0]["options"] as Array):
		expected_ids.append(str(raw))
	_check(_choice_card_ids(b._choice_panel) == expected_ids, "panel cards match pending options")
	# Esc 不能跳过奖励：开暂停菜单，面板仍在
	_key(b, KEY_ESCAPE)
	_check(b._choice_panel.visible and b._pause_menu.is_open(),
		"Esc on reward opens pause menu instead of skipping")
	_key(b, KEY_ESCAPE)
	if b._pause_menu.is_open():
		b._pause_menu.close()
	_check(b._choice_panel.visible, "reward panel stays after closing pause menu")
	var inv_before := run.inventory.size()
	_click(b, b._choice_panel.card_rect(0).get_center())
	var chosen := expected_ids[0]
	_check(b._choice_panel.visible and run.pending_rewards.size() == 2
		and run.phase == RunState.Phase.SETTLE and run.inventory.size() == inv_before + 1
		and run.inventory.has(chosen),
		"choosing gear grants item once and opens relic choice")
	# 遗物
	var relic_id := str((run.pending_rewards[0]["options"] as Array)[1])
	_check(b._choice_panel._title.contains("遗物") and b._choice_panel._skip_text != "", "relic panel can be skipped")
	_click(b, b._choice_panel.card_rect(1).get_center())
	_check(run.relics == [relic_id] and run.pending_rewards.size() == 1, "relic granted once")
	# 条款：没有跳过按钮，点原来的位置也没反应
	_check(b._choice_panel._title.contains("条款") and b._choice_panel._skip_text == "", "clause panel has no skip")
	var gold_before_clause := run.gold
	_click(b, ChoicePanel960.SKIP_RECT.get_center())
	_check(run.pending_rewards.size() == 1 and run.gold == gold_before_clause and b._choice_panel.visible,
		"clause cannot be skipped")
	var clause_id := str((run.pending_rewards[0]["options"] as Array)[0])
	_click(b, b._choice_panel.card_rect(0).get_center())
	_check(not b._choice_panel.visible and run.pending_rewards.is_empty() and run.clauses == [clause_id]
		and run.gold == gold_before_clause + int(RunClauses.row(clause_id).get("sign_gold", 0))
		and run.phase == RunState.Phase.CHOOSE and run.cell == 7 and b._route_panel.is_expanded(),
		"signing a clause pays the sign gold and advances to next cell")

	# 跳过装备和遗物各得 40 金
	_setup_choose(b, 6, 54321)
	_click(b, b._route_panel._cards[2]["rect"].get_center())
	_click(b, b.SHOP_START_BTN.get_center())
	if b._tick_timer != null:
		b._tick_timer.stop()
	b._finish_battle(true)
	_click(b, Vector2(480, 300))
	_check(b._choice_panel.visible, "second elite win opens choice panel")
	var gold_before_skip := run.gold
	var inv_before_skip := run.inventory.size()
	var skip_id := _choice_card_ids(b._choice_panel)[0]
	_click(b, ChoicePanel960.SKIP_RECT.get_center())
	_check(run.gold == gold_before_skip + Economy.GEAR_REWARD_SKIP_GOLD
		and run.pending_rewards.size() == 2 and run.inventory.size() == inv_before_skip
		and not run.inventory.has(skip_id), "skip gear gives 40 gold")
	_click(b, ChoicePanel960.SKIP_RECT.get_center())
	_check(run.gold == gold_before_skip + Economy.GEAR_REWARD_SKIP_GOLD * 2
		and run.relics.is_empty() and run.pending_rewards.size() == 1, "skip relic gives 40 gold")
	await _free_node(b)


# ---------------------------------------------------------------------------
# 装备商店
# ---------------------------------------------------------------------------

func _test_shop_panel() -> void:
	var b := await _new_battle("", 777)
	_setup_choose(b, 11, 777)
	var run: RunState = b._run
	_check(str(run.route_options[1]["type"]) == "shop", "cell 11 second card is shop")
	run.gold = 250
	run.exp = 0
	run.level = 1
	run.battle_index = 3
	run.round_num = 4
	_click(b, b._route_panel._cards[1]["rect"].get_center())
	_check(run.is_gear_shop() and run.phase == RunState.Phase.PREPARE
		and b._gear_shop_panel.visible and run.battle_index == 3 and run.round_num == 4
		and run.gear_visit == {"interest": 20, "gold": 50, "xp": 20}
		and run.gold == 250 + 20 + 50 and run.exp == 20,
		"shop entry settles interest+50 gold+20 xp, no battle/round advance")
	var foes := 0
	for u: BattleUnit in b._units:
		if u.side == 1:
			foes += 1
	var basics := GearRules.basics()
	var shelf_head_ok := run.gear_shop.size() == Economy.GEAR_SHOP_SLOTS
	for i in basics.size():
		if shelf_head_ok and str(run.gear_shop[i].get("id", "")) != basics[i]:
			shelf_head_ok = false
	_check(foes == 0 and shelf_head_ok and run.gear_shop[11].has("sold"),
		"shop has no foes and 12 shelf items with 6 fixed basics")
	var panel: GearShopPanel960 = b._gear_shop_panel
	var cards_ok := true
	for i in 12:
		var cr := panel.card_rect(i)
		if not GearShopPanel960.PANEL_RECT.encloses(cr):
			cards_ok = false
		for j in range(i + 1, 12):
			if cr.intersects(panel.card_rect(j)):
				cards_ok = false
	_check(cards_ok and panel.card_rect(0).position.x < panel.card_rect(1).position.x
		and panel.card_rect(0).position.y == panel.card_rect(2).position.y
		and panel.card_rect(3).position.y > panel.card_rect(0).position.y
		and panel.card_rect(9).position.y > panel.card_rect(6).position.y
		and not panel.card_rect(11).intersects(GearShopPanel960.REFRESH_RECT),
		"shop shelf cards form 3 columns x 4 rows inside panel without overlap")
	# 锻造台能盖在商店上
	_click(b, b.BAG_FORGE_BTN.get_center())
	_check(b._forge_open and b._gear_shop_panel.visible, "forge opens above gear shop")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	_check(not b._forge_open and b._gear_shop_panel.visible, "closing forge keeps shop panel")
	# 买：点击货架弹出确认；取消不扣钱；确认才买
	run.gold = 500
	run.inventory.clear()
	var item0: Dictionary = run.gear_shop[0].duplicate(true)
	_click(b, panel.card_rect(0).get_center())
	_check(panel.confirm_open() and run.gold == 500 and not bool(run.gear_shop[0]["sold"])
		and panel.confirm_message() == RunFlowText.GEAR_SHOP_CONFIRM_BUY % [int(item0["cost"]), "铁剑"]
		and panel.confirm_message() == "花 20 金买下 铁剑？",
		"click shelf card opens buy confirm without buying")
	_click(b, panel.card_rect(1).get_center())
	_check(panel.confirm_open() and str(panel.confirm_payload().get("id", "")) == str(item0["id"])
		and run.inventory.is_empty(), "confirm modal blocks clicks below")
	_click(b, GearShopPanel960.CONFIRM_CANCEL_RECT.get_center())
	_check(not panel.confirm_open() and run.gold == 500 and run.inventory.is_empty()
		and not bool(run.gear_shop[0]["sold"]), "cancel closes confirm without buying")
	_click(b, panel.card_rect(0).get_center())
	_click(b, GearShopPanel960.CONFIRM_OK_RECT.get_center())
	_check(not panel.confirm_open() and run.gold == 500 - int(item0["cost"])
		and bool(run.gear_shop[0]["sold"]) and run.inventory == [str(item0["id"])],
		"confirm buys item, deducts gold and marks sold")
	# 双击确认不重复买
	run.gold = 500
	var item1: Dictionary = run.gear_shop[1].duplicate(true)
	var before_count := run.inventory.size()
	_click(b, panel.card_rect(1).get_center())
	_click(b, GearShopPanel960.CONFIRM_OK_RECT.get_center())
	_click(b, GearShopPanel960.CONFIRM_OK_RECT.get_center())
	var bought_once := run.gold == 500 - int(item1["cost"]) \
		and run.inventory.size() == before_count + 1 and run.inventory.has(str(item1["id"]))
	if panel.confirm_open():
		_key(b, KEY_ESCAPE)
	_check(bought_once and not panel.confirm_open()
		and run.gold == 500 - int(item1["cost"]) and run.inventory.size() == before_count + 1,
		"double confirm click buys only once")
	var gold_bought := run.gold
	_click(b, panel.card_rect(0).get_center())
	_check(not panel.confirm_open() and run.gold == gold_bought,
		"clicking sold shelf card does nothing")
	# Esc 取消 / Enter 确认
	_click(b, panel.card_rect(2).get_center())
	_check(panel.confirm_open(), "third card opens confirm")
	_key(b, KEY_ESCAPE)
	_check(not panel.confirm_open() and run.gold == gold_bought, "Esc cancels confirm")
	_click(b, panel.card_rect(2).get_center())
	var item2: Dictionary = run.gear_shop[2].duplicate(true)
	_key(b, KEY_ENTER)
	_check(not panel.confirm_open() and run.gold == gold_bought - int(item2["cost"])
		and bool(run.gear_shop[2]["sold"]), "Enter accepts confirm")
	# 刷新：20 金，保留 1~6 格（含已售），只换 7~12 格，不弹确认
	var old_shelf: Array = run.gear_shop.duplicate(true)
	run.gold = 500
	_click(b, GearShopPanel960.REFRESH_RECT.get_center())
	var head_keep := true
	for i in 6:
		if not _deep_eq(old_shelf[i], run.gear_shop[i]):
			head_keep = false
	var tail_changed := false
	for i in range(6, 12):
		if not _deep_eq(old_shelf[i], run.gear_shop[i]):
			tail_changed = true
	_check(run.gold == 500 - Economy.GEAR_SHOP_REFRESH_COST and run.gear_shop.size() == 12
		and head_keep and tail_changed and not panel.confirm_open(),
		"shop refresh costs 20 gold and replaces only slots 7-12, no confirm")
	var all_tail_unsold := true
	for i in range(6, 12):
		if bool(run.gear_shop[i].get("sold", true)):
			all_tail_unsold = false
	_check(all_tail_unsold and bool(run.gear_shop[0]["sold"]),
		"refresh clears tail sold flags, keeps head sold flag")
	# 旧 4 格货架：显示 4 格，刷新后变 12 格
	run.gear_shop.clear()
	run.gear_shop.append({"id": "EQP_001", "cost": 20, "sold": false})
	run.gear_shop.append({"id": "EQP_007", "cost": 80, "sold": false})
	run.gear_shop.append({"id": "EQP_011", "cost": 80, "sold": true})
	run.gear_shop.append({"id": "EQP_077", "cost": 40, "sold": false})
	run.gold = 100
	_click(b, GearShopPanel960.REFRESH_RECT.get_center())
	_check(run.gear_shop.size() == 12 and run.gold == 100 - Economy.GEAR_SHOP_REFRESH_COST,
		"old 4-slot shelf refresh becomes 12 slots")
	# 卖装备：背包（确认文案 + 40 金）
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_007")
	panel.set_my_scroll(0.0)
	panel._rebuild_my_entries()
	panel._update_my_canvas()
	var entries: Array[Dictionary] = panel.my_gear_entries()
	var inv7_idx := -1
	for i in entries.size():
		if str(entries[i].get("where", "")) == "inventory" and str(entries[i].get("id", "")) == "EQP_007":
			inv7_idx = i
			break
	_check(inv7_idx >= 0, "shop my-gear lists inventory item EQP_007")
	if inv7_idx >= 0:
		var gold_sell := run.gold
		_click(b, panel.my_screen_rect(inv7_idx).get_center())
		_check(panel.confirm_open()
			and panel.confirm_message() == RunFlowText.GEAR_SHOP_CONFIRM_SELL % ["领军旗枪", 40]
			and panel.confirm_wearer_text() == "",
			"sell inventory item opens confirm with exact price text")
		_click(b, GearShopPanel960.CONFIRM_OK_RECT.get_center())
		_check(not panel.confirm_open() and run.gold == gold_sell + 40
			and run.inventory == ["EQP_001"],
			"confirm sell inventory item adds 40 gold and removes it")
	# 卖装备：骑士身上的磨锋剑（显示穿戴者并从棋盘/单位卸下）
	var knight_sell: BattleUnit = null
	for u2: BattleUnit in b._units:
		if u2.side == 0 and u2.id == "CH_001":
			knight_sell = u2
			break
	_check(knight_sell != null, "shop scene has knight for board sale")
	var board_sold_ok := false
	if knight_sell != null:
		knight_sell.equips.clear()
		knight_sell.equips.append("EQP_068")
		b._save_run()
		panel.set_my_scroll(0.0)
		panel._rebuild_my_entries()
		panel._update_my_canvas()
		var entries2: Array[Dictionary] = panel.my_gear_entries()
		var worn_idx := -1
		var worn_wearer := ""
		for i2 in entries2.size():
			if str(entries2[i2].get("where", "")) == "board" and str(entries2[i2].get("id", "")) == "EQP_068":
				worn_idx = i2
				worn_wearer = str(entries2[i2].get("wearer", ""))
				break
		_check(worn_idx >= 0 and worn_wearer == "骑士",
			"shop my-gear lists board worn gear with wearer")
		if worn_idx >= 0:
			var gold_w := run.gold
			_click(b, panel.my_screen_rect(worn_idx).get_center())
			_check(panel.confirm_open()
				and panel.confirm_message() == RunFlowText.GEAR_SHOP_CONFIRM_SELL % ["磨锋剑", 40]
				and panel.confirm_wearer_text() == "正由 骑士 穿戴",
				"sell worn gear confirm shows wearer and price")
			_click(b, GearShopPanel960.CONFIRM_OK_RECT.get_center())
			board_sold_ok = not panel.confirm_open() and run.gold == gold_w + 40 \
				and not knight_sell.equips.has("EQP_068")
	_check(board_sold_ok, "confirm sell worn gear removes it from knight and adds 40 gold")
	# 我的装备滚动（20+ 件）：裁剪、边界、滚轮、底部可见
	var many_inv: Array = []
	for rep in 4:
		for id_m: String in ["EQP_001", "EQP_002", "EQP_003", "EQP_004", "EQP_005", "EQP_006", "EQP_007"]:
			many_inv.append(id_m)
	run.inventory.clear()
	for id_m2: Variant in many_inv:
		run.inventory.append(str(id_m2))
	panel._rebuild_my_entries()
	panel.set_my_scroll(0.0)
	_check(panel.my_scroll_max() > 0.0 and panel._my_clip.clip_contents
		and panel._my_clip.position == GearShopPanel960.MY_VIEW_RECT.position
		and panel._my_clip.size == GearShopPanel960.MY_VIEW_RECT.size,
		"my-gear scroll clip matches view rect with 20+ items")
	panel.set_my_scroll(-50.0)
	_check(is_zero_approx(panel.my_scroll()), "my-gear scroll clamps at top")
	panel.set_my_scroll(99999.0)
	_check(is_equal_approx(panel.my_scroll(), panel.my_scroll_max())
		and is_equal_approx(panel._my_canvas.position.y, -panel.my_scroll()),
		"my-gear scroll clamps at bottom and moves content canvas")
	panel.set_my_scroll(0.0)
	_click(b, GearShopPanel960.MY_VIEW_RECT.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	var after_wheel := panel.my_scroll()
	_check(after_wheel > 0.0, "mouse wheel scrolls my-gear list")
	_click(b, GearShopPanel960.MY_BAR_RECT.grow(4.0).get_center(), MOUSE_BUTTON_WHEEL_UP)
	_check(panel.my_scroll() < after_wheel, "wheel up scrolls my-gear back")
	panel.set_my_scroll(panel.my_scroll_max())
	var last_rect := panel.my_screen_rect(panel.my_gear_entries().size() - 1)
	_check(GearShopPanel960.MY_VIEW_RECT.encloses(last_rect),
		"my-gear last item fully visible at bottom scroll")
	# 收起后能买人、移动
	run.inventory.clear()
	panel._rebuild_my_entries()
	panel.set_my_scroll(0.0)
	_click(b, GearShopPanel960.TOGGLE_RECT.get_center())
	_check(b._gear_shop_panel.is_collapsed(), "shop panel collapses")
	run.gold = 500
	var bench_before := run.bench_count()
	_click(b, b._shop_card_rect(0).get_center())
	_check(run.bench_count() == bench_before + 1 and b._gear_shop_panel.is_collapsed(),
		"collapsed shop panel allows buying unit")
	var knight: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
			break
	_check(knight != null, "shop scene has knight to move")
	if knight != null:
		var from_pos := _unit_screen(b, knight)
		_drag(b, from_pos, b._proj.cell_center(Vector2i(0, 1)))
		_check(knight.x == 0 and knight.y == 1 and b._gear_shop_panel.is_collapsed(),
			"collapsed shop panel allows moving board unit")
	# 离开（右下角大按钮）
	var round_before := run.round_num
	var bidx_before := run.battle_index
	_click(b, b.SHOP_START_BTN.get_center())
	_check(not run.is_gear_shop() and run.phase == RunState.Phase.CHOOSE
		and run.cell == 12 and run.round_num == round_before + 1
		and run.battle_index == bidx_before and run.gear_shop.is_empty()
		and run.gear_visit.is_empty() and not b._gear_shop_panel.visible
		and b._route_panel.is_expanded(),
		"big button leaves shop: round+1, clears shelf/visit, next cell CHOOSE")

	# 面板自己的“离开商店”按钮也走同一路径
	_setup_choose(b, 11, 780)
	_click(b, b._route_panel._cards[1]["rect"].get_center())
	_check(b._gear_shop_panel.visible, "shop reopened for leave-button test")
	_click(b, GearShopPanel960.LEAVE_RECT.get_center())
	_check(run.phase == RunState.Phase.CHOOSE and run.cell == 12
		and not b._gear_shop_panel.visible and b._route_panel.is_expanded(),
		"shop panel leave button advances to next cell")
	await _free_node(b)
# ---------------------------------------------------------------------------
# 图鉴 / 背包旁按钮
# ---------------------------------------------------------------------------

func _test_atlas() -> void:
	var b := await _new_battle("", 999)
	var run: RunState = b._run
	_check(run.is_choosing(), "atlas test starts in CHOOSE")
	run.inventory.clear()
	run.inventory.append("EQP_011")
	run.inventory.append("EQP_001")
	_click(b, b.BAG_ATLAS_BTN.get_center())
	var at: GearAtlas960 = b._atlas
	_check(at.visible, "backpack atlas button opens atlas in CHOOSE")
	_check(at.selected_id() == "EQP_011", "atlas defaults to first backpack item")
	# 6 个页签：全部 77，武器24 / 防具16 / 辅助15 / 转职14 / 王冠8
	var expect_counts := [77, 24, 16, 15, 14, 8]
	var label_expect: Array[String] = [RunFlowText.ATLAS_TAB_ALL, RunFlowText.ATLAS_TAB_WEAPON,
		RunFlowText.ATLAS_TAB_ARMOR, RunFlowText.ATLAS_TAB_SUPPORT,
		RunFlowText.ATLAS_TAB_TRANSFORM, RunFlowText.ATLAS_TAB_CROWN]
	var tabs_ok := at._tab_labels() == label_expect
	for t in 6:
		if at.all_tab_item_ids(t).size() != int(expect_counts[t]):
			tabs_ok = false
	var per_tab_seen := {}
	var partition_ok := true
	for t in range(1, 6):
		for id_t: String in at.all_tab_item_ids(t):
			if per_tab_seen.has(id_t):
				partition_ok = false
			per_tab_seen[id_t] = t
	var all_set := {}
	for id_t0: String in at.all_tab_item_ids(0):
		all_set[id_t0] = true
	partition_ok = partition_ok and per_tab_seen.size() == 77 and all_set.size() == 77
	for id_t1: String in per_tab_seen:
		if not all_set.has(id_t1):
			partition_ok = false
	for id_t2: String in GearRules.all_of("transform"):
		if int(per_tab_seen.get(id_t2, -1)) != 4:
			partition_ok = false
	for id_t3: String in GearRules.crowns():
		if int(per_tab_seen.get(id_t3, -1)) != 5:
			partition_ok = false
	_check(tabs_ok and partition_ok,
		"atlas 6 tabs: all77 / weapon24 / armor16 / support15 / transform14 / crown8")
	# 布局文字只用羁绊名，不出现旧流派名
	var texts_ok := true
	var texts_all := ""
	for t in 6:
		for tx: Dictionary in at._tab_layouts[t].get("texts", []):
			texts_all += str(tx.get("text", "")) + "\n"
	for bad: String in ["战帮", "守誓", "血契", "狩猎", "奥术", "箭雨", "符文", "亡者行军", "流派"]:
		if texts_all.contains(bad):
			texts_ok = false
	_check(texts_ok and texts_all.contains(RunFlowText.ATLAS_SECTION_BASIC)
		and texts_all.contains(RunFlowText.ATLAS_SECTION_QUALITY)
		and texts_all.contains(RunFlowText.ATLAS_SECTION_LEGEND),
		"atlas list section/group labels use synergy names only")
	# 每个页签滚动布局：可视内容不越界不重叠；滚动裁剪节点正确
	var layout_ok := true
	for t in 6:
		at.set_tab(t)
		var lmax := at.left_scroll_max()
		for frac: Variant in [0.0, 0.5, 1.0]:
			at.set_left_scroll(lmax * float(frac))
			var rects_t := at.item_rects()
			if rects_t.is_empty():
				layout_ok = false
			var keys_t := rects_t.keys()
			for ki in keys_t.size():
				var rk: Rect2 = rects_t[keys_t[ki]]
				if not GearAtlas960.LEFT_VIEW_RECT.encloses(rk):
					layout_ok = false
				for kj in range(ki + 1, keys_t.size()):
					if rk.intersects(rects_t[keys_t[kj]]):
						layout_ok = false
	_check(layout_ok and at._left_clip.clip_contents and at._right_clip.clip_contents
		and at._left_clip.position == GearAtlas960.LEFT_VIEW_RECT.position
		and at._left_clip.size == GearAtlas960.LEFT_VIEW_RECT.size
		and at._right_clip.position == GearAtlas960.RIGHT_VIEW_RECT.position
		and at._right_clip.size == GearAtlas960.RIGHT_VIEW_RECT.size,
		"atlas tab layouts clip to view; visible cells inside and non-overlapping")
	# 滚动边界
	at.set_tab(0)
	at.set_left_scroll(-20.0)
	_check(is_zero_approx(at.left_scroll()), "atlas left scroll clamps at top")
	at.set_left_scroll(99999.0)
	_check(is_equal_approx(at.left_scroll(), at.left_scroll_max())
		and is_equal_approx(at._left_canvas.position.y, -at.left_scroll()),
		"atlas left scroll clamps at bottom and moves canvas")
	# 77 件全部可达可点：切页签、滚到可见、点击选中
	var clickable_all := true
	for t in 6:
		at.set_tab(t)
		for id_c: String in at.all_tab_item_ids(t):
			at.set_left_scroll(0.0)
			at.scroll_item_into_view(id_c)
			var sr := at.item_screen_rect(id_c)
			if sr.size.x <= 0.0 or not GearAtlas960.LEFT_VIEW_RECT.encloses(sr):
				clickable_all = false
				continue
			_click(b, sr.get_center())
			if at.selected_id() != id_c:
				clickable_all = false
	_check(clickable_all and at.visible,
		"all 77 items reachable and clickable across 6 tabs")
	# 滚轮 / 拖动左滚动条
	at.set_tab(0)
	at.set_left_scroll(0.0)
	_click(b, GearAtlas960.LEFT_VIEW_RECT.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	_check(at.left_scroll() > 0.0, "mouse wheel scrolls atlas left list")
	at.set_left_scroll(0.0)
	var thumb := at._left_thumb()
	var bar_down := InputEventMouseButton.new()
	bar_down.button_index = MOUSE_BUTTON_LEFT
	bar_down.pressed = true
	bar_down.position = thumb.get_center()
	b._unhandled_input(bar_down)
	var bar_move := InputEventMouseMotion.new()
	bar_move.position = Vector2(thumb.get_center().x, GearAtlas960.LEFT_BAR_RECT.end.y - 4.0)
	bar_move.global_position = bar_move.position
	b._unhandled_input(bar_move)
	var bar_up := InputEventMouseButton.new()
	bar_up.button_index = MOUSE_BUTTON_LEFT
	bar_up.pressed = false
	bar_up.position = bar_move.position
	b._unhandled_input(bar_up)
	_check(at.left_scroll() > 0.0 and at._drag_scroll == "",
		"dragging left scrollbar thumb scrolls atlas and releases")
	# 传说（狩猎）：合成树显示 8 王冠 + 7 件优质材料
	at.set_tab(0)
	at.set_left_scroll(0.0)
	at.select_item("EQP_052", true)
	var tree: Dictionary = at._tree
	_check((tree["builds"] as Array).size() == 8 and (tree["left_entries"] as Array).size() == 7
		and (tree["right_entries"] as Array).size() == 1,
		"hunting legend tree: 8 crowns in builds-into and all 7 qualities in materials")
	var tree_rects: Array = at.tree_clickables()
	var tree_inside := true
	var tree_overlap := false
	var tree_visible := 0
	for i in tree_rects.size():
		var tr: Rect2 = tree_rects[i]["rect"]
		if not GearAtlas960.RIGHT_VIEW_RECT.encloses(tr):
			continue
		tree_visible += 1
		if not GearAtlas960.PANEL_RECT.encloses(tr):
			tree_inside = false
		for j in range(i + 1, tree_rects.size()):
			var tr2: Rect2 = tree_rects[j]["rect"]
			if tr.intersects(tr2):
				tree_overlap = true
	_check(tree_visible >= 10 and tree_inside and not tree_overlap,
		"atlas tree clickables inside panel and non-overlapping")
	var build_entry: Dictionary = (tree["builds"] as Array)[0]
	var build_screen := Rect2()
	for tc: Dictionary in tree_rects:
		if str(tc.get("id", "")) == str(build_entry["id"]) \
				and GearAtlas960.RIGHT_VIEW_RECT.encloses(tc["rect"] as Rect2):
			build_screen = tc["rect"]
			break
	if build_screen.size.x > 0.0:
		_click(b, build_screen.get_center())
	_check(at.selected_id() == str(build_entry["id"]),
		"clicking a builds-into chip jumps to that item")
	# 最长的说明全文显示，卡片按内容撑开不截断（放得下时无需滚动）
	at.select_item("EQP_072", true)
	at.set_right_scroll(0.0)
	var tree72: Dictionary = at._tree
	var card72: Rect2 = tree72["card_rect"]
	var fx72 := str(_equip_row("EQP_072").get("effect_zh", ""))
	# 属性单独列在上面，说明里从“每第 4 次普攻”开始写全。
	_check(str(tree72["body"]).contains("攻击 +5\n防御 +3\n生命 +40\n" + fx72.substr(fx72.find("；") + 1))
		and card72.size.y >= GearAtlas960.CARD_HEADER_H
		and float(tree72["content_h"]) >= card72.end.y
		and (at.right_scroll_max() > 0.0
			or card72.end.y + 4.0 <= GearAtlas960.RIGHT_VIEW_RECT.size.y),
		"atlas shows the full effect, card expands without truncation")
	# 右栏超出视口时滚动（找内容最高的一件）
	var tall_id := ""
	for t2 in 6:
		at.set_tab(t2)
		for id_r: String in at.all_tab_item_ids(t2):
			at.select_item(id_r, false)
			if at.right_scroll_max() > 0.0:
				tall_id = id_r
				break
		if tall_id != "":
			break
	if tall_id != "":
		at.select_item(tall_id, true)
		at.set_right_scroll(99999.0)
		_check(is_equal_approx(at.right_scroll(), at.right_scroll_max())
			and is_equal_approx(at._right_canvas.position.y, -at.right_scroll()),
			"atlas right scroll clamps at bottom and moves tree canvas (%s)" % tall_id)
		_click(b, GearAtlas960.RIGHT_VIEW_RECT.get_center(), MOUSE_BUTTON_WHEEL_UP)
		_check(at.right_scroll() < at.right_scroll_max(), "mouse wheel scrolls atlas right card")
	else:
		_check(at.right_scroll_max() == 0.0
			and at.right_scroll() == 0.0,
			"all atlas right cards fit view without scrolling")
	# 铁剑的“能变成”9 件（7 优质 + 2 转职）；基础不画材料树，写来源。
	at.set_right_scroll(0.0)
	at.select_item("EQP_001", true)
	var tree1: Dictionary = at._tree
	_check((tree1["builds"] as Array).size() == 9 and not bool(tree1.get("has_tree", true))
		and str(tree1.get("source_text", "")).contains("装备商店"),
		"iron sword: 9 builds (7 quality + 2 transforms), source text, no material tree")
	at.select_item(GearRules.PROTO_ID, true)
	var tree_proto: Dictionary = at._tree
	_check((tree_proto["builds"] as Array).size() == 14 and tree_proto.has("source_text"),
		"proto: all 14 transforms in builds-into; source text")
	# 点材料格跳转（优质磨锋剑的左侧基础铁剑）
	at.select_item("EQP_068", true)
	at.set_right_scroll(0.0)
	var base_screen := Rect2()
	var base_id := ""
	for tc2: Dictionary in at.tree_clickables():
		if str(tc2.get("id", "")) == "EQP_001" \
				and GearAtlas960.RIGHT_VIEW_RECT.encloses(tc2["rect"] as Rect2):
			base_screen = tc2["rect"]
			base_id = "EQP_001"
			break
	if base_screen.size.x <= 0.0:
		var le: Dictionary = (at._tree["left_entries"] as Array)[0]
		base_id = str(le["id"])
		var lr: Rect2 = le["rect"]
		base_screen = Rect2(GearAtlas960.RIGHT_VIEW_RECT.position.x + lr.position.x,
			GearAtlas960.RIGHT_VIEW_RECT.position.y + lr.position.y, lr.size.x, lr.size.y)
	_click(b, base_screen.get_center())
	_check(base_id == "EQP_001" and at.selected_id() == base_id,
		"clicking a named material chip jumps to that item")
	# 点传说材料里的优质格跳转
	at.select_item("EQP_052", true)
	at.set_right_scroll(0.0)
	var q_screen := Rect2()
	var q_id := ""
	for tc3: Dictionary in at.tree_clickables():
		var r3: Rect2 = tc3["rect"]
		if GearRules.tier_of(str(tc3["id"])) == "quality" \
				and GearAtlas960.RIGHT_VIEW_RECT.encloses(r3):
			q_id = str(tc3["id"])
			q_screen = r3
			break
	if q_screen.size.x > 0.0:
		_click(b, q_screen.get_center())
	_check(q_id != "" and at.selected_id() == q_id,
		"clicking a legend material quality chip jumps to that quality")
	# 悬停、空白不关闭、×、外部点击、Esc。
	at.select_item("EQP_038", true)
	at._last_mouse = at.item_screen_rect("EQP_038").get_center()
	_check(not at._hovered_entry().is_empty()
		and str(at._hovered_entry().get("id", "")) == "EQP_038",
		"atlas hover resolves equipment")
	_click(b, Vector2(480, 30))
	_check(at.visible, "clicking blank inside atlas does not close it")
	_click(b, GearAtlas960.CLOSE_RECT.get_center())
	_check(not at.visible, "top-right × closes atlas")
	_click(b, b.BAG_ATLAS_BTN.get_center())
	_check(at.visible, "atlas reopens")
	_click(b, Vector2(5, 5))
	_check(not at.visible, "click outside closes atlas")
	_click(b, b.BAG_ATLAS_BTN.get_center())
	_key(b, KEY_ESCAPE)
	_check(not at.visible, "Esc closes atlas")
	# 默认选中：背包空 -> 铁剑；从锻造台打开 -> 第 1 格材料。
	run.inventory.clear()
	b._open_atlas()
	_check(at.visible and at.selected_id() == "EQP_001",
		"empty backpack defaults atlas to iron sword")
	_click(b, Vector2(5, 5))
	run.inventory.append("EQP_020")
	_setup_prepare(b, 5555)
	run = b._run
	run.inventory.clear()
	run.inventory.append("EQP_020")
	b._open_forge("EQP_020")
	b._open_atlas()
	_check(at.visible and at.selected_id() == "EQP_020",
		"atlas opened from forge defaults to material slot 1")
	_click(b, Vector2(5, 5))
	b._close_forge()
	# 战斗阶段也能打开
	_setup_choose(b, 1, 999)
	_click(b, b._route_panel._cards[0]["rect"].get_center())
	_click(b, b.SHOP_START_BTN.get_center())
	if b._tick_timer != null:
		b._tick_timer.stop()
	_click(b, b.BAG_ATLAS_BTN.get_center())
	_check(at.visible and run.is_battle(), "atlas opens during BATTLE")
	_key(b, KEY_ESCAPE)
	_check(not at.visible, "Esc closes atlas in BATTLE")
	await _free_node(b)
func _test_ui_text_and_tags() -> void:
	var b := await _new_battle("", 2469)
	var texts: Array[String] = []
	var script := load("res://scripts/ui/run_flow_text.gd") as Script
	var cmap: Dictionary = script.get_script_constant_map()
	for v: Variant in cmap.values():
		if v is String:
			texts.append(str(v))
	for raw: Variant in RuleData.table("equipment"):
		if raw is Dictionary:
			texts.append(str((raw as Dictionary).get("name_zh", "")))
			texts.append(str((raw as Dictionary).get("effect_zh", "")))
	for raw2: Variant in RuleData.table("encounters"):
		if raw2 is Dictionary:
			texts.append(str((raw2 as Dictionary).get("name_zh", "")))
	var forbidden := ["战帮", "血契", "流派"]
	var bad_texts: Array[String] = []
	for t: String in texts:
		for w: String in forbidden:
			if t.contains(w):
				bad_texts.append(t)
	_check(bad_texts.is_empty(), "UI/route/settle/equipment texts contain no 战帮/血契/流派")
	var internal := ["战帮", "守誓", "血契", "狩猎", "奥术", "箭雨", "符文", "亡者行军"]
	var tags_ok := true
	for raw3: Variant in RuleData.table("equipment"):
		if not (raw3 is Dictionary):
			continue
		var id := str((raw3 as Dictionary).get("id", ""))
		if id == "":
			continue
		for tag: String in [b._equip_tag(id), b._forge_panel.candidate_tag(id),
				b._gear_shop_panel.card_tag(id), b._atlas.meta_text(id)]:
			for w2: String in internal:
				if tag.contains(w2):
					tags_ok = false
	_check(tags_ok, "generated tags/meta contain no internal school names")
	_check(b._forge_panel.candidate_tag("EQP_009") == "优质 · 适合 兽人"
		and b._gear_shop_panel.card_tag("EQP_020") == "优质 · 适合 人族/守卫"
		and b._equip_tag("EQP_070") == "优质 · 适合 矮人/战士/重甲",
		"tags use '稀有度 · 适合 羁绊名' wording")
	var run: RunState = b._run
	run.inventory.clear()
	run.inventory.append("EQP_038")
	run.pending_rewards.clear()
	run.pending_rewards.append({"source": "elite", "rarity": "优质",
		"options": ["EQP_019", "EQP_011", "EQP_026"], "skip_gold": 40})
	b._open_pending_reward()
	var tags_choice_ok: bool = b._choice_panel._cards.size() == 3
	for c: Dictionary in b._choice_panel._cards:
		var tg := str(c.get("tag", ""))
		if not tg.begins_with("优质 · 适合 "):
			tags_choice_ok = false
		for w3: String in internal:
			if tg.contains(w3):
				tags_choice_ok = false
	_check(tags_choice_ok, "3-choice reward tags show synergy labels only")
	b._choice_panel.close()
	var tip70: String = b._equip_tooltip_text(_equip_row("EQP_070"))
	var tip76: String = b._equip_tooltip_text(_equip_row("EQP_076"))
	_check(not tip70.contains("符文：") and not tip70.contains("不能刻符文")
		and not tip76.contains("符文：") and not tip76.contains("这件不能刻符文")
		and tip76.contains("都翻倍"),
		"equipment tooltips omit rune explanation; crown says it doubles")
	await _free_node(b)


func _test_win_gold_ui() -> void:
	var b := await _new_battle("", 2468)
	var run: RunState = b._run
	_setup_choose(b, 1, 2468)
	var row: Dictionary = RunRoute.cell_row(1, 1)
	var wg := int(row.get("win_gold", 0))
	var gold_ok: bool = wg > 0 and b._route_panel._cards.size() == 3
	for o: Dictionary in run.route_options:
		if str(o.get("type", "")) == "battle" and int(o.get("reward_gold", -1)) != wg:
			gold_ok = false
	_check(gold_ok, "cell 1 battle options carry win_gold %d" % wg)
	_click(b, b._route_panel._cards[0]["rect"].get_center())
	b._on_start_battle()
	if b._tick_timer != null:
		b._tick_timer.stop()
	b._finish_battle(true)
	_check(int(run.last_settle.get("reward_gold", -1)) == wg
		and b._result_text.contains("入职津贴 +%d 金" % wg)
		and not b._result_text.contains("困难奖励"),
		"normal win settle text shows 入职津贴 +%d 金" % wg)
	await _free_node(b)


func _test_backpack_buttons() -> void:
	var b := await _new_battle("", 31)
	_check(b.BAG_FORGE_BTN == Rect2(142, 484, 76, 22)
		and b.BAG_ATLAS_BTN == Rect2(142, 510, 76, 22),
		"backpack buttons use specified rects")
	_check(b._run.is_choosing(), "buttons test in CHOOSE")
	_click(b, b.BAG_FORGE_BTN.get_center())
	_check(not b._forge_open, "forge button inactive in CHOOSE")
	_click(b, b._route_panel._cards[0]["rect"].get_center())
	_click(b, b.BAG_FORGE_BTN.get_center())
	_check(b._forge_open and b._forge_panel.material_ids() == ["", ""],
		"forge button opens empty forge in PREPARE")
	b._close_forge()
	await _free_node(b)


# ---------------------------------------------------------------------------
# 存档：3 选 1 打开 / 选完一份还剩一份 / 商店买过 / 锻造候选
# ---------------------------------------------------------------------------

func _read_save() -> Dictionary:
	var res := RunSave.read(SAVE)
	return res if int(res.get("status", -1)) == RunSave.Status.OK else {}


func _resume_scene(seed_val: int = 12345) -> Node2D:
	var res := RunSave.read(SAVE)
	if int(res.get("status", -1)) != RunSave.Status.OK:
		_check(false, "resume: save file readable")
		return await _new_battle(SAVE, seed_val)
	return await _new_battle(SAVE, seed_val, res.data as Dictionary)


func _test_save_reload() -> void:
	# A) 3 选 1 打开时
	RunSave.clear(SAVE)
	var b := await _new_battle(SAVE, 4321)
	_setup_choose(b, 6, 4321)
	_click(b, b._route_panel._cards[2]["rect"].get_center())
	_click(b, b.SHOP_START_BTN.get_center())
	if b._tick_timer != null:
		b._tick_timer.stop()
	b._finish_battle(true)
	_click(b, Vector2(480, 300))
	_check(b._choice_panel.visible, "save A: choice panel open")
	b._save_run()
	var state_a: Dictionary = b._run.to_dict().duplicate(true)
	var opts_a: Array = (state_a["pending_rewards"] as Array)[0]["options"]
	await _free_node(b)
	var r := await _resume_scene(4321)
	_check(_state_eq(state_a, r._run.to_dict())
		and r._run.phase == RunState.Phase.SETTLE and r._run.pending_rewards.size() == 3
		and not r._choice_panel.visible,
		"save A: resume state identical, choice waits for continue")
	var inv_before_claim: Array = (state_a["inventory"] as Array).duplicate()
	_click(r, Vector2(480, 300))
	_check(r._choice_panel.visible and _choice_card_ids(r._choice_panel) == opts_a,
		"save A: continue shows same 3 cards")
	_click(r, r._choice_panel.card_rect(0).get_center())
	var claimed := str(opts_a[0])
	_check(int(r._run.inventory.count(claimed)) == int(inv_before_claim.count(claimed)) + 1
		and r._run.pending_rewards.size() == 2 and r._run.phase == RunState.Phase.SETTLE,
		"save A: claim once, no duplicate grant")
	# 遗物、条款每一步退出重进：选项不变，不重复领
	for step: String in ["relic", "clause"]:
		var before: Dictionary = r._run.to_dict().duplicate(true)
		await _free_node(r)
		r = await _resume_scene(4321)
		_check(_state_eq(before, r._run.to_dict()), "save A: %s step resumes identical" % step)
		_click(r, Vector2(480, 300))
		_click(r, r._choice_panel.card_rect(0).get_center())
	_check(r._run.relics.size() == 1 and r._run.clauses.size() == 1 and r._run.pending_rewards.is_empty()
		and r._run.phase == RunState.Phase.CHOOSE and r._run.cell == 7, "save A: relic and clause granted once")
	var done: Dictionary = r._run.to_dict().duplicate(true)
	await _free_node(r)
	r = await _resume_scene(4321)
	_check(_state_eq(done, r._run.to_dict()) and r._run.is_choosing(), "save A: after clause resumes on cell 7")
	await _free_node(r)

	# B) 选完一份还剩一份（临时造两份）
	RunSave.clear(SAVE)
	b = await _new_battle(SAVE, 5555)
	_setup_prepare(b, 5555)
	var run: RunState = b._run
	run.inventory.clear()
	run.phase = RunState.Phase.SETTLE
	run.route_options.clear()
	run.route_options.append({"type": "battle", "tier": "normal", "encounter": "ENC_S1_A1",
		"power": 1.0, "reward_gold": 0})
	run.route_pick = 0
	run.pending_rewards.clear()
	run.pending_rewards.append({"source": "elite", "rarity": "优质",
		"options": ["EQP_007", "EQP_008", "EQP_010"], "skip_gold": 40})
	run.pending_rewards.append({"source": "elite", "rarity": "优质",
		"options": ["EQP_019", "EQP_020", "EQP_021"], "skip_gold": 40})
	b._save_run()
	_click(b, Vector2(480, 300))
	_check(b._choice_panel.visible and b._choice_panel.card_count() == 3,
		"save B: first of two rewards opens")
	_click(b, b._choice_panel.card_rect(0).get_center())
	var first_id := "EQP_007"
	_check(run.pending_rewards.size() == 1 and run.inventory == [first_id]
		and b._choice_panel.visible and _choice_card_ids(b._choice_panel) == ["EQP_019", "EQP_020", "EQP_021"],
		"save B: choosing first leaves one pending and opens second")
	var state_b: Dictionary = b._run.to_dict().duplicate(true)
	await _free_node(b)
	var rb := await _resume_scene(5555)
	_check(_state_eq(state_b, rb._run.to_dict()) and rb._run.pending_rewards.size() == 1
		and rb._run.inventory == [first_id] and not rb._choice_panel.visible,
		"save B: resume keeps remaining reward, first item not duplicated")
	_click(rb, Vector2(480, 300))
	_check(rb._choice_panel.visible
		and _choice_card_ids(rb._choice_panel) == ["EQP_019", "EQP_020", "EQP_021"],
		"save B: continue shows same second 3 cards")
	_click(rb, rb._choice_panel.card_rect(0).get_center())
	_check(rb._run.pending_rewards.is_empty() and rb._run.inventory == [first_id, "EQP_019"]
		and rb._run.phase == RunState.Phase.CHOOSE and rb._run.cell == 2,
		"save B: second claim grants once and advances")
	await _free_node(rb)

	# C) 商店买过 1 件 -> 存档 -> 读档 -> 卖掉 -> 再读档
	RunSave.clear(SAVE)
	b = await _new_battle(SAVE, 6666)
	_setup_choose(b, 11, 6666)
	_click(b, b._route_panel._cards[1]["rect"].get_center())
	_check(b._gear_shop_panel.visible, "save C: shop open")
	run = b._run
	run.gold = 500
	run.inventory.clear()
	_click(b, b._gear_shop_panel.card_rect(0).get_center())
	_click(b, GearShopPanel960.CONFIRM_OK_RECT.get_center())
	var bought_id := str(run.gear_shop[0]["id"])
	var gold_after_buy := run.gold
	_check(bool(run.gear_shop[0]["sold"]) and run.inventory == [bought_id],
		"save C: bought slot 1 through confirm")
	b._save_run()
	var state_c: Dictionary = b._run.to_dict().duplicate(true)
	await _free_node(b)
	var rc := await _resume_scene(6666)
	_check(_state_eq(state_c, rc._run.to_dict()) and rc._run.is_gear_shop()
		and rc._gear_shop_panel.visible and not rc._gear_shop_panel.is_collapsed()
		and bool(rc._run.gear_shop[0]["sold"]),
		"save C: shop resume identical, auto-opens panel, sold flag kept")
	var rc_panel: GearShopPanel960 = rc._gear_shop_panel
	rc_panel.set_my_scroll(0.0)
	rc_panel._rebuild_my_entries()
	rc_panel._update_my_canvas()
	var rc_entries: Array[Dictionary] = rc_panel.my_gear_entries()
	var sell_i := -1
	for i: int in rc_entries.size():
		if str(rc_entries[i].get("id", "")) == bought_id:
			sell_i = i
			break
	_check(sell_i >= 0, "save C: resumed shop lists bought item for sale")
	if sell_i >= 0:
		_click(rc, rc_panel.my_screen_rect(sell_i).get_center())
		_click(rc, GearShopPanel960.CONFIRM_OK_RECT.get_center())
	_check(rc._run.gold == gold_after_buy + Economy.GEAR_SELL_BASIC
		and not rc._run.inventory.has(bought_id),
		"save C: selling bought basic adds 10 gold and removes it")
	rc._save_run()
	var state_c2: Dictionary = rc._run.to_dict().duplicate(true)
	await _free_node(rc)
	var rc2 := await _resume_scene(6666)
	_check(_state_eq(state_c2, rc2._run.to_dict()) and rc2._run.is_gear_shop()
		and rc2._run.gold == gold_after_buy + Economy.GEAR_SELL_BASIC
		and rc2._run.inventory.is_empty() and bool(rc2._run.gear_shop[0]["sold"]),
		"save C: resume after sale identical, gold and empty inventory kept")
	_test_sell_after_reequip(rc2)
	_click(rc2, GearShopPanel960.LEAVE_RECT.get_center())
	_check(rc2._run.phase == RunState.Phase.CHOOSE and rc2._run.cell == 12,
		"save C: leave after resume reaches next cell")
	await _free_node(rc2)

	# D) 锻造台有候选
	RunSave.clear(SAVE)
	b = await _new_battle(SAVE, 7777)
	_setup_prepare(b, 7777)
	run = b._run
	run.inventory.clear()
	run.inventory.append("EQP_001")
	run.inventory.append("EQP_006")
	run.gold = 500
	_click(b, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_click(b, _inv_cell(b, "EQP_006"))
	var cands_d: Array[String] = b._forge_panel.candidate_ids().duplicate()
	b._save_run()
	var state_d: Dictionary = b._run.to_dict().duplicate(true)
	await _free_node(b)
	var rd := await _resume_scene(7777)
	_check(_state_eq(state_d, rd._run.to_dict())
		and rd._run.forge_cache.has("EQP_001+EQP_006")
		and rd._run.forge_cache["EQP_001+EQP_006"] == cands_d,
		"save D: forge candidates cached in save and restored")
	_click(rd, _inv_cell(rd, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_click(rd, _inv_cell(rd, "EQP_006"))
	_check(rd._forge_panel.candidate_ids() == cands_d and rd._run.inventory.size() == 2,
		"save D: reopening same pair shows same candidates, materials not consumed")
	await _free_node(rd)
	# E) 读档丢掉没有 + 的旧缓存键
	var lc := RunState.new()
	lc.forge_cache = {"EQP_001": ["EQP_013"], "EQP_001+EQP_006": ["EQP_020", "EQP_021"]}
	var lc_loaded := RunState.new()
	lc_loaded.from_dict(JSON.parse_string(JSON.stringify(lc.to_dict())) as Dictionary)
	_check(not lc_loaded.forge_cache.has("EQP_001")
		and lc_loaded.forge_cache.has("EQP_001+EQP_006"),
		"from_dict drops legacy forge cache keys without +")
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 旧存档 hard 选项（自造；不依赖 TMP 文件）
# ---------------------------------------------------------------------------

## 在商店里穿上、取下装备后，出售列表要立刻跟上，同一件不能卖两次。
func _test_sell_after_reequip(b: Node2D) -> void:
	var run: RunState = b._run
	var panel: GearShopPanel960 = b._gear_shop_panel
	var unit: BattleUnit = null
	for u: BattleUnit in b._units:
		if u != null and u.side == 0 and not u.summoned and not u.is_token:
			unit = u
			break
	_check(unit != null, "reequip: board has a unit")
	if unit == null:
		return
	var id := "EQP_001"
	for old: String in unit.equips.duplicate():
		run.unequip(unit, old)
	run.inventory.clear()
	run.inventory.append(id)
	_check(run.equip(unit, id, b._units), "reequip: equip in shop")
	panel._rebuild_my_entries()
	var worn := panel.my_gear_entries().filter(func(e: Dictionary) -> bool: return str(e["id"]) == id)
	_check(worn.size() == 1 and str(worn[0]["where"]) == "board", "reequip: worn item listed once as worn")
	b._save_run()
	_check(run.unequip(unit, id), "reequip: unequip in shop")
	panel._rebuild_my_entries()
	var bag := panel.my_gear_entries().filter(func(e: Dictionary) -> bool: return str(e["id"]) == id)
	_check(bag.size() == 1 and str(bag[0]["where"]) == "inventory", "reequip: unequipped item listed once in bag")
	var gold := run.gold
	for k in 2:
		for i in run.gear_sale_entries().size():
			if str(run.gear_sale_entries()[i]["id"]) == id:
				b._gear_sell(i)
				break
	_check(run.gold == gold + Economy.GEAR_SELL_BASIC, "reequip: same item sells only once")


func _make_old_hard_run(phase: int) -> RunState:
	var r := RunState.new()
	r.start_flow(12345)
	r.route_options.clear()
	r.route_options.append({"type": "battle", "tier": "hard", "encounter": "ENC_S1_A1",
		"power": 1.0, "reward_gold": 50})
	r.route_pick = 0 if phase == RunState.Phase.PREPARE else -1
	r.phase = phase as RunState.Phase
	r.gold = 0
	r.inventory.clear()
	r.inventory.append("EQP_001")
	return r


func _test_old_hard_save() -> void:
	for phase: int in [RunState.Phase.CHOOSE, RunState.Phase.PREPARE]:
		RunSave.clear(SAVE)
		var r := _make_old_hard_run(phase)
		_check(RunSave.write(r, SAVE), "old hard save (%d) writes" % phase)
		var res := RunSave.read(SAVE)
		_check(int(res.get("status", -1)) == RunSave.Status.OK,
			"old hard save (%d) readable" % phase)
		var b := await _resume_scene(12345)
		var run: RunState = b._run
		_check(run.route_options.size() == 1 and str(run.route_options[0]["tier"]) == "hard"
			and int(run.route_options[0]["reward_gold"]) == 50,
			"old hard save (%d) keeps hard option" % phase)
		if phase == RunState.Phase.CHOOSE:
			_check(b._route_panel.is_expanded()
				and bool(b._route_panel._cards[0].get("hard", false)),
				"old hard CHOOSE opens route panel with hard card style")
			_click(b, b._route_panel._cards[0]["rect"].get_center())
		_check(run.phase == RunState.Phase.PREPARE, "old hard save (%d) enters prepare" % phase)
		_click(b, b.SHOP_START_BTN.get_center())
		_check(run.phase == RunState.Phase.BATTLE, "old hard save (%d) can fight" % phase)
		if b._tick_timer != null:
			b._tick_timer.stop()
		var gold_before := run.gold
		b._finish_battle(true)
		_check(int(run.last_settle.get("reward_gold", -1)) == 50
			and run.gold == gold_before + Economy.GOLD_PER_ROUND + 50
			and b._result_text.contains("困难奖励 +50 金"),
			"old hard save (%d) win still pays +50 gold" % phase)
		await _free_node(b)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# run_flow 关：旧路径也走 pending_rewards；出局奖励作废
# ---------------------------------------------------------------------------

func _test_legacy_pending() -> void:
	var b := await _new_battle("", 12345, {}, false)
	var run: RunState = b._run
	run.pending_rewards.clear()
	run.pending_rewards.append({"source": "hunt", "rarity": "优质",
		"options": ["EQP_007", "EQP_008", "EQP_010"], "skip_gold": 40})
	run.phase = RunState.Phase.SETTLE
	_click(b, Vector2(480, 300))
	_check(b._choice_panel.visible and b._choice_panel.card_count() == 3,
		"legacy settle with pending opens choice panel")
	_click(b, b._choice_panel.card_rect(0).get_center())
	_check(not b._choice_panel.visible and run.pending_rewards.is_empty()
		and run.inventory.has("EQP_007") and run.phase == RunState.Phase.PREPARE,
		"legacy claim completes and advances round")
	run.pending_rewards.append({"source": "hunt", "rarity": "优质",
		"options": ["EQP_007", "EQP_008", "EQP_010"], "skip_gold": 40})
	run.phase = RunState.Phase.GAME_OVER
	run.defeated = true
	_click(b, Vector2(480, 300))
	_check(run.pending_rewards.is_empty(), "game over voids pending rewards")
	# 积分簿结算文案
	var txt: String = b._settle_text({"win": true,
		"hunt_rewards": [{"kind": "equipment", "rarity": "优质"}]})
	_check(txt.contains("积分簿：优质装备 3 选 1"), "settle text mentions hunt equipment choice")
	await _free_node(b)
