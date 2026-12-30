# -*- coding: utf-8 -*-
## 阶段 1 第 3 步：存档读写（RunSave）、主菜单、入口分流、Esc 暂停、四时机存读档一致性。
## 所有文件都走 user://test_run_save_*.json，跑完清理；绝不碰真正的 user://run_save.json。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_run_save.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const MAIN_PATH := "res://scenes/main.tscn"
const SAVE := "user://test_run_save_main.json"
const SAVE2 := "user://test_run_save_aux.json"
const SAVE_BD := "user://test_run_save_bd.json"
const SEED := 12345
const SEED2 := 54321
const BIG_SEED := 4611686018427387905

var _pass := 0
var _fail := 0
var _battle_packed: PackedScene
var _main_packed: PackedScene


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--child=bd":
			_child_bd()
			return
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


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _clean_all() -> void:
	for p: String in [SAVE, SAVE2, SAVE_BD]:
		RunSave.clear(p)


func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()


func _read_raw(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _raw_json(d: Dictionary) -> String:
	return JSON.stringify(d, "\t", false, true)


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


func _state_dict(run: RunState) -> Dictionary:
	return run.to_dict().duplicate(true)


func _diff_data(expected: Dictionary, actual: Dictionary) -> Array[String]:
	var diffs: Array[String] = []
	for k: Variant in expected.keys():
		if not actual.has(k) or not _deep_eq(expected[k], actual[k]):
			diffs.append(str(k))
	for k2: Variant in actual.keys():
		if not expected.has(k2):
			diffs.append(str(k2))
	return diffs


func _new_battle(path: String, seed_val: int, resume: Dictionary = {}, stop_timer: bool = true) -> Node2D:
	var b := _battle_packed.instantiate() as Node2D
	b.run_flow = true
	b.debug_run_seed = str(seed_val)
	b.pause_sim = true
	b.save_path = path
	if not resume.is_empty():
		b.resume_data = resume
	root.add_child(b)
	await process_frame
	if stop_timer and b._tick_timer != null:
		b._tick_timer.stop()
	return b


func _free_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.queue_free()
	await _wait(2)


func _mouse_ev(pos: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	return ev


func _motion_ev(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	return ev


func _click_battle(b: Node2D, pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	b._unhandled_input(_mouse_ev(pos, true, button))
	b._unhandled_input(_mouse_ev(pos, false, button))


func _drag_battle(b: Node2D, from: Vector2, to: Vector2) -> void:
	b._unhandled_input(_mouse_ev(from, true))
	b._unhandled_input(_motion_ev(from + Vector2(12, 0)))
	b._unhandled_input(_motion_ev(to))
	b._unhandled_input(_mouse_ev(to, false))


func _push_button(pos: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev, true)


func _push_click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	_push_button(pos, true, button)
	_push_button(pos, false, button)


func _push_key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	root.push_input(ev, true)
	var up := InputEventKey.new()
	up.keycode = keycode
	up.pressed = false
	root.push_input(up, true)


func _card_for(id: String) -> Dictionary:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	return {
		"id": id,
		"tex": str(row.get("icon", "knight")),
		"name": str(row.get("name_zh", id)),
		"rarity": str(row.get("rarity", "")),
		"cost": int(row.get("cost", 10)),
		"syn": "%s / %s" % [str(row.get("race", "")), str(row.get("class", ""))],
		"stats": {
			"hp": int(row.get("hp", 1)),
			"atk": int(row.get("atk", 0)),
			"def": int(row.get("def", 0)),
			"atk_speed": float(row.get("atk_speed", 10)),
			"range": int(row.get("range", 1)),
			"mana": int(row.get("mana", 0)),
			"skill_id": str(row.get("skill_id", "")),
		},
	}


func _make_valid_run(seed_val: int, cell: int, gold: int, insurance: int) -> RunState:
	var r := RunState.new()
	r.start_flow(seed_val)
	r.stage = 1
	r.cell = cell
	r.enter_node()
	r.choose_option(0)
	r.gold = gold
	r.insurance = insurance
	return r


func _make_rich_valid_run(seed_val: int) -> RunState:
	var r := _make_valid_run(seed_val, 3, 234, 2)
	var card2 := _card_for("CH_002")
	card2["sold"] = false
	r.shop = [card2.duplicate(true), _card_for("CH_001")]
	r.shop[1]["sold"] = true
	r.put_bench(1, r.new_bench_entry(card2))
	r.board = [{
		"id": "CH_001", "tex": "knight", "x": 1, "y": 1, "star": 2,
		"equips": ["EQP_001"], "perm_hp": 0, "perm_hp_relic": 0,
		"stats": {"hp": 216, "atk": 36, "def": 5, "atk_speed": 8.0, "range": 1,
			"mana": 0, "skill_id": "SKL_009", "footprint": 1},
	}]
	r.inventory.clear()
	r.inventory.append("EQP_001")
	r.relics.clear()
	r.relics.append("REL_001")
	r.forge_cache = {"EQP_001": ["EQP_013", "EQP_020"]}
	r.card_pool = {"CH_001": 15, "CH_002": 20}
	r.hunt_ledger_signed = true
	r.hunt_points = 7
	r.hunt_reward_tier = 1
	r.damage_by_id = {"CH_001": 321, "CH_002": 12}
	return r


func _run_all() -> void:
	_battle_packed = load(BATTLE_PATH) as PackedScene
	_main_packed = load(MAIN_PATH) as PackedScene
	_clean_all()
	test_save_file_basics()
	test_save_validation_and_backup()
	test_precision_and_key_order()
	await test_shop_operations_and_roundtrip()
	await test_choose_and_empty_board()
	await test_battle_resume_determinism()
	await test_settle_resume()
	await test_three_endings_clear_save()
	await test_main_menu()
	await test_pause_menu_and_esc()
	await test_entry_branching_and_no_save()
	_clean_all()
	print("run save: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# RunSave 文件行为
# ---------------------------------------------------------------------------

func test_save_file_basics() -> void:
	RunSave.clear(SAVE)
	var empty := RunSave.read(SAVE)
	_check(int(empty.get("status", -1)) == RunSave.Status.NONE and (empty.get("data", null) as Dictionary).is_empty(),
		"none: missing file -> NONE")
	var r := _make_rich_valid_run(SEED)
	_check(int(r.to_dict().get("version", 0)) == 2, "RunState.to_dict version 2")
	_check(RunSave.summary({"stage": 1, "cell": 5, "insurance": 2, "gold": 180})
		== "第 5/12 回合 · 保险 2 · 180 金", "summary format")
	var json := RunSave.to_json(r)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(json)
	f.close()
	var res := RunSave.read(SAVE)
	_check(int(res.get("status", -1)) == RunSave.Status.OK, "basic read valid -> OK")
	_check(not FileAccess.file_exists(SAVE + ".tmp"), "write leaves no .tmp")

	# 写两次：旧主文件进入 .bak；主文件是最新内容
	RunSave.clear(SAVE)
	var r1 := _make_valid_run(SEED, 2, 111, 3)
	var r2 := _make_valid_run(SEED, 4, 222, 2)
	_check(RunSave.write(r1, SAVE), "write first ok")
	_check(not FileAccess.file_exists(SAVE + ".bak"), "first write has no .bak")
	_check(RunSave.write(r2, SAVE), "write second ok")
	_check(FileAccess.file_exists(SAVE) and FileAccess.file_exists(SAVE + ".bak"), "second write keeps .bak")
	var after := RunSave.read(SAVE)
	_check(int(after.status) == RunSave.Status.OK and int(after.data.get("gold", 0)) == 222, "read prefers main")
	var bak_text := _read_raw(SAVE + ".bak")
	var jb := JSON.new()
	jb.parse(bak_text)
	var parsed_bak: Variant = jb.data
	var bak_gold := int((parsed_bak as Dictionary).get("gold", 0)) if parsed_bak is Dictionary else -1
	_check(bak_gold == 111, ".bak holds previous good save")
	RunSave.clear(SAVE)
	_check(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".bak")
		and not FileAccess.file_exists(SAVE + ".tmp"), "clear removes main/bak/tmp")
	_check(int(RunSave.read(SAVE).status) == RunSave.Status.NONE, "read after clear -> NONE")

	# 写失败不能把唯一好档弄没
	RunSave.clear(SAVE)
	_check(RunSave.write(r1, SAVE), "prepare good save before failed write")
	var block_dir := ProjectSettings.globalize_path(SAVE + ".tmp")
	var made := DirAccess.make_dir_absolute(block_dir)
	_check(made == OK, "create blocking dir for failed write test")
	var ok_fail := RunSave.write(r2, SAVE)
	_check(not ok_fail, "write fails when .tmp is a directory")
	var still := RunSave.read(SAVE)
	_check(int(still.status) == RunSave.Status.OK and int(still.data.get("gold", 0)) == 111,
		"failed write keeps previous good main save")
	DirAccess.remove_absolute(block_dir)
	_check(not RunSave.write(r2, "user://test_run_save_no_such_dir/x.json"), "write invalid dir returns false")


func test_save_validation_and_backup() -> void:
	RunSave.clear(SAVE)
	var r := _make_rich_valid_run(SEED)
	_check(RunSave.write(r, SAVE), "validation base write ok")
	var base := (RunSave.read(SAVE).get("data", {}) as Dictionary).duplicate(true)
	_check(not base.is_empty(), "validation base read data non-empty")

	var cases: Array = [
		["empty file", "", RunSave.Status.BROKEN],
		["half JSON", "{\"version\": 2, \"phase\":", RunSave.Status.BROKEN],
		["JSON array", "[1,2,3]", RunSave.Status.BROKEN],
	]
	for c: Array in cases:
		RunSave.clear(SAVE)
		_write_raw(SAVE, str(c[1]))
		var res := RunSave.read(SAVE)
		_check(int(res.status) == int(c[2]) and (res.data as Dictionary).is_empty(), str(c[0]))

	var bad_mutations: Array = [
		["gold string", func(d: Dictionary) -> void: d["gold"] = "many"],
		["board not array", func(d: Dictionary) -> void: d["board"] = {}],
		["bench not array", func(d: Dictionary) -> void: d["bench"] = "bad"],
		["route_options empty", func(d: Dictionary) -> void: d["route_options"] = []],
		["route_options not array", func(d: Dictionary) -> void: d["route_options"] = {}],
		["route_pick out of range", func(d: Dictionary) -> void: d["route_pick"] = 99],
		["run_flow false", func(d: Dictionary) -> void: d["run_flow"] = false],
		["phase out of enum", func(d: Dictionary) -> void: d["phase"] = 99],
		["missing field", func(d: Dictionary) -> void: d.erase("rng_state")],
		["unknown encounter", func(d: Dictionary) -> void:
			(d["route_options"] as Array)[0]["encounter"] = "ENC_NOPE"],
		["unknown board character", func(d: Dictionary) -> void:
			(d["board"] as Array)[0]["id"] = "CH_999"],
		["unknown bench character", func(d: Dictionary) -> void:
			(d["bench"] as Array)[1]["id"] = "CH_999"],
		["unknown shop character", func(d: Dictionary) -> void:
			(d["shop"] as Array)[0]["id"] = "CH_999"],
		["bad stage/cell", func(d: Dictionary) -> void:
			d["stage"] = 9
			d["cell"] = 9],
		["bad board stats type", func(d: Dictionary) -> void:
			(d["board"] as Array)[0]["stats"] = "oops"],
	]
	for m: Array in bad_mutations:
		var d: Dictionary = base.duplicate(true)
		(m[1] as Callable).call(d)
		RunSave.clear(SAVE)
		_write_raw(SAVE, _raw_json(d))
		var res2 := RunSave.read(SAVE)
		_check(int(res2.status) == RunSave.Status.BROKEN and (res2.data as Dictionary).is_empty(),
			"invalid -> BROKEN: " + str(m[0]))

	# version 1 / 99 -> OLD
	for ver: int in [1, 99]:
		var dv: Dictionary = base.duplicate(true)
		dv["version"] = ver
		RunSave.clear(SAVE)
		_write_raw(SAVE, _raw_json(dv))
		var rv := RunSave.read(SAVE)
		_check(int(rv.status) == RunSave.Status.OLD and (rv.data as Dictionary).is_empty(),
			"version %d -> OLD" % ver)

	# 主文件坏 -> 用备份
	var good_a := _make_valid_run(SEED, 2, 111, 3)
	var good_b := _make_valid_run(SEED, 4, 222, 2)
	RunSave.clear(SAVE)
	RunSave.write(good_a, SAVE)
	RunSave.write(good_b, SAVE)
	_write_raw(SAVE, "{broken")
	var from_bak := RunSave.read(SAVE)
	_check(int(from_bak.status) == RunSave.Status.OK and int(from_bak.data.get("gold", 0)) == 111,
		"broken main falls back to .bak")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var bak_only := RunSave.read(SAVE)
	_check(int(bak_only.status) == RunSave.Status.OK and int(bak_only.data.get("gold", 0)) == 111,
		"missing main falls back to .bak")

	# 主文件缺、.tmp 完整 -> 用 .tmp（优先于 .bak）
	RunSave.clear(SAVE)
	_write_raw(SAVE + ".tmp", _raw_json(good_b.to_dict()))
	_write_raw(SAVE + ".bak", _raw_json(good_a.to_dict()))
	var from_tmp := RunSave.read(SAVE)
	_check(int(from_tmp.status) == RunSave.Status.OK and int(from_tmp.data.get("gold", 0)) == 222,
		"missing main uses .tmp before .bak")
	# 全部坏 -> BROKEN
	_write_raw(SAVE, "{bad")
	_write_raw(SAVE + ".tmp", "{bad")
	_write_raw(SAVE + ".bak", "{bad")
	_check(int(RunSave.read(SAVE).status) == RunSave.Status.BROKEN, "all three broken -> BROKEN")
	RunSave.clear(SAVE)


func test_precision_and_key_order() -> void:
	RunSave.clear(SAVE)
	var r := _make_valid_run(BIG_SEED, 1, 321, 2)
	var card := _card_for("CH_002")
	var entry := r.new_bench_entry(card)
	var u: BattleUnit = entry["unit"]
	u.atk_speed = 7.312345678901234
	r.put_bench(0, entry)
	var frac := 8.123456789012345
	r.board = [{
		"id": "CH_001", "tex": "knight", "x": 1, "y": 1, "star": 2,
		"equips": ["EQP_001"], "perm_hp": 0, "perm_hp_relic": 0,
		"stats": {"hp": 216, "atk": 36, "def": 5, "atk_speed": frac, "range": 1,
			"mana": 0, "skill_id": "SKL_009", "footprint": 1},
	}]
	r.route_options[0]["power"] = 1.2345678901234567
	r.rng.state = 1234567890123456789
	_check(RunSave.write(r, SAVE), "precision save ok")
	var text := _read_raw(SAVE)
	var idx_version := text.find("\"version\"")
	var idx_phase := text.find("\"phase\"")
	var idx_gold := text.find("\"gold\"")
	var idx_abyss := text.find("\"abyss_cores\"")
	_check(idx_version >= 0 and idx_version < idx_phase and idx_phase < idx_gold,
		"JSON key order preserved (version before phase before gold)")
	_check(idx_abyss > idx_gold, "JSON keys not sorted alphabetically")
	_check(text.contains("\"run_seed\": \"" + str(BIG_SEED) + "\""), "run_seed stored as string text")
	var res := RunSave.read(SAVE)
	_check(int(res.status) == RunSave.Status.OK, "precision read ok")
	var loaded := RunState.new()
	_check(loaded.from_dict(res.data), "precision from_dict ok")
	_check(loaded.run_seed == BIG_SEED, "seed > 2^53 round-trips exactly")
	_check(loaded.rng.state == 1234567890123456789, "rng_state big int round-trips exactly")
	var lu: BattleUnit = loaded.bench[0]["unit"]
	_check(lu != null and lu.atk_speed == 7.312345678901234, "fractional bench atk_speed exact")
	_check(float(loaded.board[0]["stats"]["atk_speed"]) == frac, "fractional board atk_speed exact")
	_check(float(loaded.route_options[0]["power"]) == 1.2345678901234567, "fractional option power exact")
	_check(typeof(res.data["gold"]) == TYPE_INT and typeof(res.data["board"][0]["stats"]["hp"]) == TYPE_INT,
		"read converts integral floats to int")
	_check(typeof(res.data["bench"][0]["unit"]["atk_speed"]) == TYPE_FLOAT
		and typeof(res.data["board"][0]["stats"]["atk_speed"]) == TYPE_FLOAT,
		"read keeps fractional floats as float")
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 商店阶段：鼠标操作 → 每次存档；读档刷新 3 次一致
# ---------------------------------------------------------------------------

func _inventory_cell_center(b: Node2D, eqp_id: String) -> Vector2:
	var rows: Array = b._inventory_rows()
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("id", "")) == eqp_id:
			return b._inventory_cell_rect(i).get_center()
	return Vector2(-1, -1)


func _bench_pos(slot: int) -> Vector2:
	return Vector2(192.0 + float(slot) * 64.0 + 32.0, 384.0 + 32.0)


func _unit_screen(b: Node2D, u: BattleUnit) -> Vector2:
	var i: int = (b._units as Array).find(u)
	if i < 0:
		return Vector2(-1, -1)
	return b._view_foot(i) - Vector2(0, 24)


func _file_matches_run(b: Node2D, label: String) -> void:
	var res := RunSave.read(b.save_path)
	if int(res.status) != RunSave.Status.OK:
		_check(false, label + " file readable")
		return
	var loaded := RunState.new()
	loaded.from_dict(res.data)
	var diffs := _diff_data(_state_dict(b._run), _state_dict(loaded))
	_check(diffs.is_empty(), label + " file synced " + str(diffs))


func test_shop_operations_and_roundtrip() -> void:
	RunSave.clear(SAVE)
	var b := await _new_battle(SAVE, SEED)
	var res0 := RunSave.read(SAVE)
	_check(int(res0.status) == RunSave.Status.OK and int(res0.data.get("phase", -1)) == RunState.Phase.CHOOSE,
		"new game writes CHOOSE save")
	# 选路（鼠标点卡片）
	var card_rect0: Rect2 = b._route_panel._cards[0]["rect"]
	_click_battle(b, card_rect0.get_center())
	_check(b._run.phase == RunState.Phase.PREPARE, "shop stage entered PREPARE via mouse")
	# 测试准备：给足金币和指定基础装备，随后用鼠标事件逐项操作
	b._run.gold = 1000
	b._run.inventory.clear()
	b._run.inventory.append("EQP_001")
	_check(b._save_run(), "shop baseline save ok")
	var gold0: int = b._run.gold

	# 1) 买（点击商店卡 → 备战席）
	var bench_before: int = b._run.bench_count()
	_click_battle(b, b._shop_card_rect(0).get_center())
	_check(b._run.gold < gold0 and b._run.bench_count() == bench_before + 1, "mouse buy card to bench")
	_file_matches_run(b, "mouse buy")

	# 2) 卖（备战席拖到商店）
	var gold_after_buy: int = b._run.gold
	_drag_battle(b, _bench_pos(0), b.SHOP_RECT.get_center())
	_check(b._run.gold > gold_after_buy and b._run.bench_count() == 0, "mouse sell bench unit")
	_file_matches_run(b, "mouse sell")

	# 3) 刷新
	var shop_before_refresh: Array = b._run.shop.duplicate(true)
	var rng_before: int = b._run.rng.state
	var gold_before_refresh: int = b._run.gold
	_click_battle(b, b.SHOP_REFRESH_BTN.get_center())
	_check(b._run.rng.state != rng_before and not _deep_eq(b._run.shop, shop_before_refresh)
		and b._run.gold == gold_before_refresh - Economy.REFRESH_COST, "mouse refresh shop")
	_file_matches_run(b, "mouse refresh")

	# 4) 升级（买经验）
	var exp_before: int = b._run.exp
	var level_before: int = b._run.level
	var gold_before_xp: int = b._run.gold
	_click_battle(b, b.SHOP_XP_BTN.get_center())
	_check((b._run.exp != exp_before or b._run.level != level_before)
		and b._run.gold == gold_before_xp - Economy.XP_COST, "mouse buy xp")
	_file_matches_run(b, "mouse buy xp")

	# 5) 锁店
	var lock_before: bool = b._run.shop_locked
	_click_battle(b, b.SHOP_LOCK_BTN.get_center())
	_check(b._run.shop_locked == (not lock_before) and b._run.shop_locked, "mouse lock shop")
	_file_matches_run(b, "mouse lock")

	# 6) 穿装备（背包拖到骑士）
	var knight: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
	_check(knight != null, "knight present before equip")
	var inv_gold_before_equip: int = b._run.inventory.size()
	_drag_battle(b, _inventory_cell_center(b, "EQP_001"), _unit_screen(b, knight))
	_check(knight != null and knight.equips.has("EQP_001") and b._run.inventory.size() == inv_gold_before_equip - 1,
		"mouse equip EQP_001")
	_file_matches_run(b, "mouse equip")

	# 7) 卸装备（右键开信息窗 → 左键点装备名）
	_click_battle(b, _unit_screen(b, knight), MOUSE_BUTTON_RIGHT)
	_check(b._info_panel.visible and not b._info_equip_rects.is_empty(), "right click opens info with equip rect")
	if not b._info_equip_rects.is_empty():
		var eq_rect: Rect2 = b._info_equip_rects[0]["rect"]
		_click_battle(b, eq_rect.get_center())
	_check(knight != null and not knight.equips.has("EQP_001") and b._run.inventory.has("EQP_001"),
		"mouse unequip via info panel")
	_file_matches_run(b, "mouse unequip")
	b._close_info()

	# 8) 移动棋盘单位
	var from_cell := Vector2i(knight.x, knight.y)
	var to_cell := Vector2i(0, 1)
	if from_cell == to_cell:
		to_cell = Vector2i(2, 1)
	_drag_battle(b, _unit_screen(b, knight), b._proj.cell_center(to_cell))
	_check(knight != null and knight.x == to_cell.x and knight.y == to_cell.y, "mouse drag move board unit")
	_file_matches_run(b, "mouse move")

	# 9) 锻造（右键 EQP_001 → 点 EQP_002 放第 2 格 → 候选已抽并已存 → 选中 + 确认）
	b._run.inventory.append("EQP_002")
	b._save_run()
	var inv_pos := _inventory_cell_center(b, "EQP_001")
	_click_battle(b, inv_pos, MOUSE_BUTTON_RIGHT)
	_check(b._forge_open and b._forge_panel.material_ids()[0] == "EQP_001",
		"right-click inventory opens forge with first material")
	_click_battle(b, _inventory_cell_center(b, "EQP_002"))
	_check(b._forge_panel.material_ids() == ["EQP_001", "EQP_002"]
		and b._run.forge_cache.has("EQP_001+EQP_002")
		and not (b._run.forge_cache.get("EQP_001+EQP_002", []) as Array).is_empty(),
		"second material pre-rolls pair candidates")
	_file_matches_run(b, "mouse open forge")
	var forge_before_gold: int = b._run.gold
	var inv_count_before: int = b._run.inventory.size()
	var opts: Array[String] = b._forge_panel.candidate_ids()
	var chosen := opts[0] if not opts.is_empty() else ""
	_click_battle(b, b._forge_panel.candidate_rect(0).get_center())
	_click_battle(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(b._run.gold == forge_before_gold - Economy.GEAR_QUALITY_COST
		and b._run.inventory.size() == inv_count_before - 1
		and not b._run.inventory.has("EQP_001") and not b._run.inventory.has("EQP_002")
		and b._run.inventory.has(chosen),
		"mouse forge pair -> quality item")
	_file_matches_run(b, "mouse forge")
	if b._forge_open:
		b._close_forge()

	# 额外：再买一个留在备战席（让后续比较覆盖非空备战席），仍锁着店
	var shop_i := -1
	for i: int in b._run.shop.size():
		if not b._run.shop_card(i).is_empty():
			shop_i = i
			break
	if shop_i >= 0:
		_click_battle(b, b._shop_card_rect(shop_i).get_center())
	_check(b._run.bench_count() == 1 and b._run.shop_locked, "extra mouse buy keeps bench + lock")
	_file_matches_run(b, "extra buy")

	var expected_locked := _state_dict(b._run)
	var raw_locked := _read_raw(SAVE)
	_check(not raw_locked.is_empty(), "locked baseline file exists")
	var res_locked := RunSave.read(SAVE)
	var twice := RunSave.read(SAVE)
	_check(int(res_locked.status) == RunSave.Status.OK
		and _deep_eq(res_locked.data, twice.data)
		and _read_raw(SAVE) == raw_locked,
		"reading save twice leaves shop/file unchanged")
	await _free_node(b)

	# 释放场景 → 读档 → 比较全字段（含锁店、备战席、棋盘、背包、商店、选项、牌池、rng）
	var from_file := RunSave.read(SAVE)
	_check(int(from_file.status) == RunSave.Status.OK, "shop read after scene freed")
	var resumed := await _new_battle(SAVE, SEED, from_file.data)
	var diffs_locked := _diff_data(expected_locked, _state_dict(resumed._run))
	_check(diffs_locked.is_empty(), "shop resume matches locked baseline " + str(diffs_locked))
	_check(resumed._run.shop_locked and resumed._run.bench_count() == 1
		and resumed._run.phase == RunState.Phase.PREPARE, "resumed shop state fields")
	# 解锁（鼠标），准备两个完全相同的未锁定分支
	_click_battle(resumed, resumed.SHOP_LOCK_BTN.get_center())
	_check(not resumed._run.shop_locked, "mouse unlock shop")
	var expected_u := _state_dict(resumed._run)
	var raw_u := _read_raw(SAVE)
	await _free_node(resumed)

	# 连续读两次 + 两个读档场景状态一致
	RunSave.clear(SAVE2)
	_write_raw(SAVE, raw_u)
	_write_raw(SAVE2, raw_u)
	var ra := RunSave.read(SAVE)
	var rb := RunSave.read(SAVE)
	_check(int(ra.status) == RunSave.Status.OK and _deep_eq(ra.data, rb.data)
		and _read_raw(SAVE) == raw_u, "read twice unchanged before refresh test")
	var b0 := await _new_battle(SAVE, SEED, ra.data)
	var b1 := await _new_battle(SAVE2, SEED, rb.data)
	var d0 := _diff_data(expected_u, _state_dict(b0._run))
	var d1 := _diff_data(expected_u, _state_dict(b1._run))
	_check(d0.is_empty() and d1.is_empty() and _deep_eq(_state_dict(b0._run), _state_dict(b1._run)),
		"two resumed shops identical " + str(d0) + str(d1))

	# 不读档（b0）与读档（b1）各刷新 3 次，结果相同
	for k in 3:
		_click_battle(b0, b0.SHOP_REFRESH_BTN.get_center())
		_click_battle(b1, b1.SHOP_REFRESH_BTN.get_center())
	var s0 := _state_dict(b0._run)
	var s1 := _state_dict(b1._run)
	var d01 := _diff_data(s0, s1)
	_check(d01.is_empty(), "resumed 3 rerolls equal uninterrupted 3 rerolls " + str(d01))
	_check(not _deep_eq(s0.get("shop"), expected_u.get("shop"))
		and int(s0.get("gold", 0)) == int(expected_u.get("gold", 0)) - 75
		and str(s0.get("rng_state", "")) != str(expected_u.get("rng_state", "")),
		"3 rerolls changed shop, spent 75 gold and advanced rng")
	_file_matches_run(b0, "refresh3 branch0")
	_file_matches_run(b1, "refresh3 branch1")
	await _free_node(b0)
	await _free_node(b1)
	RunSave.clear(SAVE)
	RunSave.clear(SAVE2)


# ---------------------------------------------------------------------------
# 选路 / 空棋盘
# ---------------------------------------------------------------------------

func test_choose_and_empty_board() -> void:
	RunSave.clear(SAVE)
	# 第 1 回合选路时读档：骑士只有 1 个
	var c := await _new_battle(SAVE, SEED)
	var choose_state := _state_dict(c._run)
	_check(c._run.phase == RunState.Phase.CHOOSE and int(choose_state.get("route_options", []).size()) == 3,
		"new game CHOOSE has 3 options")
	_check(c._run.board.size() == 1 and str(c._run.board[0].get("id", "")) == "CH_001",
		"CHOOSE save snapshots single knight")
	await _free_node(c)
	var res := RunSave.read(SAVE)
	_check(int(res.status) == RunSave.Status.OK, "CHOOSE read ok")
	var r := await _new_battle(SAVE, SEED, res.data)
	var d := _diff_data(choose_state, _state_dict(r._run))
	_check(d.is_empty(), "CHOOSE resume state equal " + str(d))
	var knights := 0
	for u: BattleUnit in r._units:
		if u.side == 0 and u.id == "CH_001":
			knights += 1
	_check(r._run.phase == RunState.Phase.CHOOSE and knights == 1 and r._route_panel.is_expanded(),
		"CHOOSE resume has exactly 1 knight + route panel")
	await _free_node(r)

	# 空棋盘：卖掉骑士后读档，场上还是空的
	RunSave.clear(SAVE)
	var e := await _new_battle(SAVE, SEED2)
	var opt_rect: Rect2 = e._route_panel._cards[0]["rect"]
	_click_battle(e, opt_rect.get_center())
	_check(e._run.phase == RunState.Phase.PREPARE, "empty-board setup enters PREPARE")
	var knights2: Array[BattleUnit] = []
	for u: BattleUnit in e._units:
		if u.side == 0:
			knights2.append(u)
	_check(knights2.size() == 1, "PREPARE starts with 1 player unit")
	var knight2: BattleUnit = knights2[0]
	for u: BattleUnit in e._units:
		if u.side == 0:
			_drag_battle(e, _unit_screen(e, u), e.SHOP_RECT.get_center())
			break
	_check(e._run.board.is_empty(), "selling knight makes board snapshot empty")
	_file_matches_run(e, "sell knight save empty board")
	await _free_node(e)
	var empty_res := RunSave.read(SAVE)
	_check(int(empty_res.status) == RunSave.Status.OK
		and int(empty_res.data.get("phase", -1)) == RunState.Phase.PREPARE,
		"empty board save readable")
	var er := await _new_battle(SAVE, SEED2, empty_res.data)
	var players := 0
	var foes := 0
	for u: BattleUnit in er._units:
		if u.side == 0:
			players += 1
		else:
			foes += 1
	_check(er._run.board.is_empty() and players == 0 and foes > 0 and er._has_board_snapshot,
		"empty board resume gives no free knight")
	await _free_node(er)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 战斗中：0/20/80 拍中断 vs 不中断
# ---------------------------------------------------------------------------

func _battle_result(b: Node2D) -> Dictionary:
	var tick := 0
	var guard := 0
	while b._run.is_battle() and guard < 1000:
		guard += 1
		tick = b.sim.tick
		b._on_tick()
	var units: Array = []
	for u: BattleUnit in b._units:
		units.append({
			"id": u.id, "side": u.side, "star": u.star, "x": u.x, "y": u.y,
			"hp": u.hp, "max_hp": u.max_hp, "damage_dealt": u.damage_dealt,
			"damage_taken": u.damage_taken, "equips": u.equips.duplicate(),
			"atk_speed": u.atk_speed,
		})
	return {
		"phase": int(b._run.phase), "win": bool(b._run.last_settle.get("win", false)),
		"tick": tick, "sim_tick": b.sim.tick,
		"settle": b._run.last_settle.duplicate(true),
		"gold": b._run.gold, "insurance": b._run.insurance,
		"damage_by_id": b._run.damage_by_id.duplicate(true),
		"units": units,
	}


func _setup_battle_lineup(b: Node2D) -> void:
	# 换到第 4 格并组成低输出、高生存阵容，让战斗超过第 80 拍
	b._run.stage = 1
	b._run.cell = 4
	b._run.enter_node()
	b._open_route_panel()
	b._save_run()
	# 选路（鼠标）
	var rect0: Rect2 = b._route_panel._cards[0]["rect"]
	_click_battle(b, rect0.get_center())
	b._run.gold = 1000
	b._run.inventory.clear()
	b._run.inventory.append("EQP_003")
	b._run.shop[0] = _card_for("CH_050")
	b._run.shop[1] = _card_for("CH_012")
	b._run.shop[2] = _card_for("CH_012")
	b._run.shop[3] = _card_for("CH_012")
	for i: int in 4:
		b._run.shop[i]["sold"] = false
	b._save_run()
	# 新买的人（鼠标：买 → 拖到棋盘 2,1）
	_click_battle(b, b._shop_card_rect(0).get_center())
	_drag_battle(b, _bench_pos(0), b._proj.cell_center(Vector2i(2, 1)))
	# 2 星：同一张商店卡 3 份，鼠标买 3 次合成 2★，再拖到棋盘 3,1
	for idx: int in [1, 2, 3]:
		_click_battle(b, b._shop_card_rect(idx).get_center())
	var star2_slot := -1
	for slot: int in RunState.BENCH_SLOTS:
		var entry: Variant = b._run.bench_at(slot)
		if entry != null and int((entry["unit"] as BattleUnit).star) == 2:
			star2_slot = slot
			break
	if star2_slot >= 0:
		_drag_battle(b, _bench_pos(star2_slot), b._proj.cell_center(Vector2i(3, 1)))
	# 带装备的人：拖 EQP_003 到骑士
	var knight: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
	if knight != null:
		_drag_battle(b, _inventory_cell_center(b, "EQP_003"), _unit_screen(b, knight))


func test_battle_resume_determinism() -> void:
	RunSave.clear(SAVE)
	var b := await _new_battle(SAVE, SEED)
	_setup_battle_lineup(b)
	_check(b._run.phase == RunState.Phase.PREPARE, "lineup setup stays PREPARE")
	var player_ids: Array[String] = []
	var has_star2 := false
	var has_equipped := false
	for u: BattleUnit in b._units:
		if u.side == 0:
			player_ids.append(u.id)
			if u.star == 2:
				has_star2 = true
			if not u.equips.is_empty():
				has_equipped = true
	var foes_before := 0
	for u: BattleUnit in b._units:
		if u.side == 1:
			foes_before += 1
	_check(player_ids.size() == 3 and has_star2 and has_equipped and foes_before > 0,
		"lineup has prepared buy, 2-star and equipped unit")
	# 准备阶段新买的人排在对手后面
	var last_foe_idx := -1
	var first_bought_idx := -1
	for i: int in b._units.size():
		var u: BattleUnit = b._units[i]
		if u.side == 1:
			last_foe_idx = i
		elif u.id != "CH_001" and first_bought_idx < 0:
			first_bought_idx = i
	_check(last_foe_idx >= 0 and first_bought_idx > last_foe_idx,
		"bought unit appended after foes before battle start")

	_click_battle(b, b.SHOP_START_BTN.get_center())
	_check(b._run.phase == RunState.Phase.BATTLE, "mouse start battle")
	if b._tick_timer != null:
		b._tick_timer.stop()
	# 重建后我方全部排在对手前面
	var max_player_idx := -1
	var min_foe_idx := 999
	for i: int in b._units.size():
		var u: BattleUnit = b._units[i]
		if u.side == 0:
			max_player_idx = i
		elif min_foe_idx == 999:
			min_foe_idx = i
	_check(max_player_idx >= 0 and min_foe_idx < 999 and max_player_idx < min_foe_idx,
		"battle rebuild puts player snapshot before foes")
	var battle_state := _state_dict(b._run)
	_check(int(battle_state.get("phase", -1)) == RunState.Phase.BATTLE
		and (battle_state.get("board", []) as Array).size() == 3,
		"battle save has pre-battle snapshot")
	var pre_res := RunSave.read(SAVE)
	_check(int(pre_res.status) == RunSave.Status.OK, "battle save readable")
	var pre_tmp := await _new_battle(SAVE, SEED, pre_res.data)
	var pre_diff := _diff_data(battle_state, _state_dict(pre_tmp._run))
	_check(pre_diff.is_empty(), "battle resume state equal pre-battle save " + str(pre_diff))
	await _free_node(pre_tmp)
	# 保存 BATTLE 前文件文本，之后每次中断前恢复
	var raw_pre := _read_raw(SAVE)
	var baseline := _battle_result(b)
	_check(int(baseline["phase"]) == RunState.Phase.SETTLE and int(baseline["tick"]) > 80,
		"uninterrupted battle lasts past tick 80 (tick=%d)" % int(baseline["tick"]))
	_check(typeof(baseline["settle"].get("win")) == TYPE_BOOL, "uninterrupted battle settled")
	await _free_node(b)

	for cut: int in [0, 20, 80]:
		RunSave.clear(SAVE)
		_write_raw(SAVE, raw_pre)
		var cut_res := RunSave.read(SAVE)
		var r := await _new_battle(SAVE, SEED, cut_res.data)
		var steps := 0
		while steps < cut and r._run.is_battle():
			steps += 1
			r._on_tick()
		_check(r._run.is_battle(), "cut %d stays in battle" % cut)
		await _free_node(r)
		_check(_read_raw(SAVE) == raw_pre, "battle ticks do not rewrite save (cut %d)" % cut)
		var again := RunSave.read(SAVE)
		_check(int(again.status) == RunSave.Status.OK, "cut %d save still readable" % cut)
		var r2 := await _new_battle(SAVE, SEED, again.data)
		var result := _battle_result(r2)
		var diffs: Array[String] = []
		if not _deep_eq(result, baseline):
			diffs.append("result")
		_check(diffs.is_empty(), "cut %d resumed battle result identical" % cut)
		if not _deep_eq(result, baseline):
			print("  baseline=", JSON.stringify(baseline))
			print("  resumed =", JSON.stringify(result))
		await _free_node(r2)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 结算阶段
# ---------------------------------------------------------------------------

func _setup_cell(b: Node2D, cell: int) -> void:
	b._run.start_flow(int(b._run.run_seed))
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
	b._save_run()


func test_settle_resume() -> void:
	RunSave.clear(SAVE)
	var b := await _new_battle(SAVE, SEED)
	_setup_cell(b, 1)
	_click_battle(b, b._route_panel._cards[0]["rect"].get_center())
	_click_battle(b, b.SHOP_START_BTN.get_center())
	if b._tick_timer != null:
		b._tick_timer.stop()
	b._finish_battle(true)
	_check(b._run.phase == RunState.Phase.SETTLE, "finish win -> SETTLE")
	var settle_state := _state_dict(b._run)
	var result_text := str(b._result_text)
	var gold_after: int = b._run.gold
	var inv_after: Array = b._run.inventory.duplicate()
	var raw_settle := _read_raw(SAVE)
	_check(RunSave.read(SAVE).data.get("phase", -1) == RunState.Phase.SETTLE, "SETTLE save written")
	# 不中断：点一下进下一格
	_click_battle(b, Vector2(480, 300))
	var next_state := _state_dict(b._run)
	var next_diffs_check := int(next_state.get("cell", 0)) == 2 and int(next_state.get("phase", -1)) == RunState.Phase.CHOOSE
	_check(next_diffs_check, "click settlement advances to next cell CHOOSE")
	await _free_node(b)

	# 从结算存档恢复
	RunSave.clear(SAVE)
	_write_raw(SAVE, raw_settle)
	var sres := RunSave.read(SAVE)
	var r := await _new_battle(SAVE, SEED, sres.data)
	var sdiff := _diff_data(settle_state, _state_dict(r._run))
	_check(sdiff.is_empty(), "settle resume state equal " + str(sdiff))
	_check(r._run.phase == RunState.Phase.SETTLE and r._run.gold == gold_after
		and _deep_eq(r._run.inventory, inv_after), "settle resume keeps gold/inventory (no duplicate reward)")
	_check(r._result_text == result_text, "settle resume result text identical char-by-char")
	_check(_read_raw(SAVE) == raw_settle, "settle resume does not rewrite save on load")
	var foes_left := 0
	for u: BattleUnit in r._units:
		if u.side == 1:
			foes_left += 1
	_check(foes_left == 0 and r._units.size() == r._views.size() and r.sim.units.size() == r._units.size(),
		"settle resume after win removes foes and keeps lists aligned")
	_click_battle(r, Vector2(480, 300))
	var next_resumed := _state_dict(r._run)
	var ndiff := _diff_data(next_state, next_resumed)
	_check(ndiff.is_empty(), "settle resume click next cell matches uninterrupted " + str(ndiff))
	await _free_node(r)

	# GAME_OVER 结算读回后，点一下出结局画面
	RunSave.clear(SAVE)
	var g := await _new_battle(SAVE, SEED2)
	_setup_cell(g, 5)
	g._run.insurance = 0
	g._run.battles_lost = 3
	_click_battle(g, g._route_panel._cards[0]["rect"].get_center())
	_click_battle(g, g.SHOP_START_BTN.get_center())
	if g._tick_timer != null:
		g._tick_timer.stop()
	g._finish_battle(false)
	_check(g._run.phase == RunState.Phase.GAME_OVER, "finish loss at 0 insurance -> GAME_OVER")
	var go_state := _state_dict(g._run)
	var go_text := str(g._result_text)
	var go_gold: int = g._run.gold
	await _free_node(g)
	var go_res := RunSave.read(SAVE)
	_check(int(go_res.status) == RunSave.Status.OK
		and int(go_res.data.get("phase", -1)) == RunState.Phase.GAME_OVER, "GAME_OVER save readable")
	var gr := await _new_battle(SAVE, SEED2, go_res.data)
	var gd := _diff_data(go_state, _state_dict(gr._run))
	_check(gd.is_empty() and gr._run.gold == go_gold, "GAME_OVER resume state equal " + str(gd))
	_check(gr._result_text == go_text and gr._result_text.contains("保险耗尽"),
		"GAME_OVER resume result text identical")
	var go_foes := 0
	for u: BattleUnit in gr._units:
		if u.side == 1:
			go_foes += 1
	_check(go_foes > 0, "GAME_OVER loss resume keeps foes")
	_click_battle(gr, Vector2(480, 300))
	_check(gr._run_end.is_open() and gr._run_end.title_text() == RunFlowText.END_TITLE_GAME_OVER,
		"GAME_OVER resume click opens end screen")
	_check(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".bak")
		and not FileAccess.file_exists(SAVE + ".tmp"), "GAME_OVER end screen clears save")
	await _free_node(gr)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 三种结局清档 + 再来一局重新有档
# ---------------------------------------------------------------------------

func _to_ending(b: Node2D, cell: int, win: bool, insurance: int, lost: int) -> void:
	_setup_cell(b, cell)
	b._run.insurance = insurance
	b._run.battles_lost = lost
	_click_battle(b, b._route_panel._cards[0]["rect"].get_center())
	_click_battle(b, b.SHOP_START_BTN.get_center())
	if b._tick_timer != null:
		b._tick_timer.stop()
	b._finish_battle(win)


func test_three_endings_clear_save() -> void:
	var cases: Array = [
		["CLEARED", 12, true, 3, 0, RunFlowText.END_TITLE_CLEARED],
		["STAGE_END", 12, false, 2, 1, RunFlowText.END_TITLE_STAGE_END],
		["GAME_OVER", 5, false, 0, 3, RunFlowText.END_TITLE_GAME_OVER],
	]
	for c: Array in cases:
		RunSave.clear(SAVE)
		var b := await _new_battle(SAVE, SEED)
		_to_ending(b, int(c[1]), bool(c[2]), int(c[3]), int(c[4]))
		# 结算点击前手动造出 .bak / .tmp，验证结局打开时三者全清
		var main_text := _read_raw(SAVE)
		_write_raw(SAVE + ".bak", main_text)
		_write_raw(SAVE + ".tmp", main_text)
		_click_battle(b, Vector2(480, 300))
		_check(b._run_end.is_open() and b._run_end.title_text() == str(c[5]),
			"%s ending screen title" % str(c[0]))
		_check(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".bak")
			and not FileAccess.file_exists(SAVE + ".tmp")
			and int(RunSave.read(SAVE).status) == RunSave.Status.NONE,
			"%s clears main/.bak/.tmp" % str(c[0]))
		# 结局画面两个按钮都在
		var br: Rect2 = b._run_end.button_rect()
		var mr: Rect2 = b._run_end.menu_button_rect()
		_check(br.end.x <= mr.position.x and mr.end.x <= b._run_end.PANEL_RECT.end.x,
			"%s restart and menu buttons side by side inside panel" % str(c[0]))
		# 再来一局后又有了
		_click_battle(b, br.get_center())
		var after := RunSave.read(SAVE)
		_check(int(after.status) == RunSave.Status.OK
			and int(after.data.get("phase", -1)) == RunState.Phase.CHOOSE
			and int(after.data.get("cell", 0)) == 1
			and (after.data.get("route_options", []) as Array).size() == 3,
			"%s restart writes new save" % str(c[0]))
		_check(not b._run_end.is_open() and b._route_panel.is_expanded(),
			"%s restart hides ending and opens route panel" % str(c[0]))
		await _free_node(b)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 主菜单
# ---------------------------------------------------------------------------

func test_main_menu() -> void:
	RunSave.clear(SAVE)
	var main := _main_packed.instantiate() as Node2D
	main.save_path = SAVE
	root.add_child(main)
	await _wait(2)
	var menu: MainMenu960 = main._menu
	_check(menu != null and menu.visible and main._battle == null, "main menu shows without save")
	_check(menu.status == RunSave.Status.NONE and menu.summary_text == "", "no save -> NONE, empty summary")
	# 无存档点继续没反应
	_push_click(menu.continue_rect().get_center())
	await _wait(2)
	_check(menu.visible and main._battle == null and not FileAccess.file_exists(SAVE),
		"no save: click continue does nothing")
	# 无存档点新开局直接进入
	_push_click(menu.new_game_rect().get_center())
	await _wait(2)
	_check(not menu.visible and main._battle != null and main._battle._run.phase == RunState.Phase.CHOOSE,
		"no save: click new game starts directly")
	var seed1: int = main._battle._run.run_seed if main._battle != null else -1
	var raw_before := _read_raw(SAVE)
	_check(int(RunSave.read(SAVE).status) == RunSave.Status.OK, "new game from menu writes save")

	main.back_to_menu()
	await _wait(2)
	_check(main._battle == null and menu.visible, "back_to_menu frees battle and shows menu")
	var saved := RunSave.read(SAVE)
	_check(menu.status == RunSave.Status.OK and menu.summary_text == RunSave.summary(saved.data),
		"menu with save shows summary")
	# 有可用存档点新开局 -> 弹确认，存档不变
	_push_click(menu.new_game_rect().get_center())
	await _wait(1)
	_check(menu.confirm_open and main._battle == null and _read_raw(SAVE) == raw_before,
		"new game with save asks confirm and keeps save")
	# 确认框开着时底下按钮不能点
	_push_click(menu.new_game_rect().get_center())
	_push_click(menu.continue_rect().get_center())
	await _wait(1)
	_check(menu.confirm_open and main._battle == null and _read_raw(SAVE) == raw_before,
		"confirm modal blocks underlying buttons")
	# Esc = 取消
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(not menu.confirm_open and menu.visible and _read_raw(SAVE) == raw_before,
		"Esc cancels confirm and keeps save")
	# 取消按钮
	_push_click(menu.new_game_rect().get_center())
	await _wait(1)
	_check(menu.confirm_open, "confirm reopens")
	_push_click(menu.confirm_cancel_rect().get_center())
	await _wait(1)
	_check(not menu.confirm_open and _read_raw(SAVE) == raw_before, "cancel button keeps save")
	# 确认新开局
	_push_click(menu.new_game_rect().get_center())
	await _wait(1)
	_push_click(menu.confirm_ok_rect().get_center())
	await _wait(2)
	_check(main._battle != null and not menu.visible and not menu.confirm_open,
		"confirm new game starts new run")
	if main._battle != null:
		_check(main._battle._run.run_seed != seed1 and main._battle._run.phase == RunState.Phase.CHOOSE,
			"confirmed new game has new seed")
	main.back_to_menu()
	await _wait(2)

	# BROKEN / OLD 显示与继续无反应
	RunSave.clear(SAVE)
	_write_raw(SAVE, "{broken")
	main.back_to_menu()
	await _wait(1)
	_check(menu.status == RunSave.Status.BROKEN and menu.summary_text == "",
		"broken save -> BROKEN status, no summary")
	_push_click(menu.continue_rect().get_center())
	await _wait(1)
	_check(main._battle == null and menu.visible, "broken save: continue does nothing")
	# 损坏存档点新开局无需确认直接开始（非可用存档）
	_push_click(menu.new_game_rect().get_center())
	await _wait(2)
	_check(main._battle != null and not menu.visible, "broken save: new game starts without confirm")
	main.back_to_menu()
	await _wait(2)
	RunSave.clear(SAVE)
	var old := _make_valid_run(SEED, 1, 77, 3).to_dict()
	old["version"] = 1
	_write_raw(SAVE, _raw_json(old))
	main.back_to_menu()
	await _wait(1)
	_check(menu.status == RunSave.Status.OLD and menu.summary_text == "",
		"old save -> OLD status, no summary")
	_push_click(menu.continue_rect().get_center())
	await _wait(1)
	_check(main._battle == null and menu.visible, "old save: continue does nothing")
	await _free_node(main)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# Esc 暂停菜单
# ---------------------------------------------------------------------------

func _find_battle_node(n: Node) -> Node:
	if n.has_method("_on_start_battle"):
		return n
	for c: Node in n.get_children():
		var r := _find_battle_node(c)
		if r != null:
			return r
	return null


func _find_menu_node(n: Node) -> Node:
	if n.has_method("is_confirm_open"):
		return n
	for c: Node in n.get_children():
		var r := _find_menu_node(c)
		if r != null:
			return r
	return null


func test_pause_menu_and_esc() -> void:
	RunSave.clear(SAVE)
	var main := _main_packed.instantiate() as Node2D
	main.save_path = SAVE
	root.add_child(main)
	await _wait(2)
	var menu: MainMenu960 = main._menu
	_push_click(menu.new_game_rect().get_center())
	await _wait(2)
	var b: Node2D = main._battle
	_check(b != null, "pause test battle created from main menu")
	if b == null:
		return
	var k_rect: Rect2 = b._route_panel._cards[0]["rect"]
	_check(b._map_intro.visible, "new game from the menu shows the map first")
	_click_battle(b, k_rect.get_center())
	_check(not b._map_intro.visible and b._run.phase == RunState.Phase.CHOOSE, "first click enters the map")
	_click_battle(b, k_rect.get_center())
	_check(b._run.phase == RunState.Phase.PREPARE, "pause test in PREPARE")

	# 小面板 Esc 优先关闭
	var knight: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
	var upos := _unit_screen(b, knight)
	_click_battle(b, upos, MOUSE_BUTTON_RIGHT)
	_check(b._info_panel.visible, "info panel open before Esc")
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(not b._info_panel.visible and not b._pause_menu.is_open() and not paused,
		"Esc closes info panel first (no pause menu)")

	var first_eq := str(b._run.inventory[0]) if not b._run.inventory.is_empty() else ""
	var inv_pos := _inventory_cell_center(b, first_eq)
	if inv_pos.x < 0.0:
		inv_pos = b._inventory_cell_rect(0).get_center()
	_click_battle(b, inv_pos, MOUSE_BUTTON_RIGHT)
	_check(b._forge_open, "forge panel open before Esc")
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(not b._forge_open and not b._pause_menu.is_open() and not paused,
		"Esc closes forge first (no pause menu)")

	_push_button(inv_pos, true)
	await _wait(1)
	_check(b._equip_drag_id != "", "equip drag started with mouse press")
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(b._equip_drag_id == "" and not b._pause_menu.is_open() and not paused,
		"Esc cancels equip drag first (no pause menu)")
	_push_button(inv_pos, false)

	_push_button(upos, true)
	await _wait(1)
	_check(b._drag.is_pressed(), "unit drag started with mouse press")
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(not b._drag.is_pressed() and not b._pause_menu.is_open() and not paused,
		"Esc cancels unit drag first (no pause menu)")
	_push_button(upos, false)
	await _wait(1)

	# 再按一次 Esc 才打开暂停菜单；同一次 Esc 不会关了又开
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(b._pause_menu.is_open() and paused, "Esc opens pause menu when no small panels")
	_push_key(KEY_ESCAPE)
	await _wait(2)
	_check(not b._pause_menu.is_open() and not paused, "Esc closes pause menu once (same Esc does not reopen)")
	_push_key(KEY_ESCAPE)
	await _wait(1)
	_check(b._pause_menu.is_open() and paused, "Esc reopens pause menu normally")
	# 用继续游戏按钮关
	_push_click(b._pause_menu.continue_rect().get_center())
	await _wait(2)
	_check(not b._pause_menu.is_open() and not paused and main._battle == b,
		"continue button closes pause menu")

	# 战斗中：打开后 tick 不动，关闭后继续（加厚生命，避免并行测试时很快打完）
	for u: BattleUnit in b._units:
		if u.side == 0:
			u.max_hp = 99999
			u.hp = 99999
			u.atk = 1
	_click_battle(b, b.SHOP_START_BTN.get_center())
	_check(b._run.phase == RunState.Phase.BATTLE, "pause tick test battle starts")
	b._tick_timer.stop()
	b._tick_timer.wait_time = 0.02
	b._tick_timer.start()
	await _wait_ms(220)
	var tick0: int = b.sim.tick
	_check(tick0 > 0, "battle ticks before pause (tick=%d)" % tick0)
	_push_key(KEY_ESCAPE)
	await _wait(2)
	_check(b._pause_menu.is_open() and paused, "Esc opens pause menu in BATTLE")
	var tick_paused: int = b.sim.tick
	await _wait_ms(260)
	_check(b.sim.tick == tick_paused, "battle tick frozen while paused")
	_push_key(KEY_ESCAPE)
	await _wait(2)
	_check(not b._pause_menu.is_open() and not paused, "Esc closes pause menu in BATTLE")
	await _wait_ms(220)
	_check(b.sim.tick > tick_paused, "battle tick resumes after closing pause menu")

	# 回主菜单：paused == false，战场释放干净，存档为 BATTLE，继续可读回
	_push_key(KEY_ESCAPE)
	await _wait(2)
	_check(b._pause_menu.is_open() and paused, "pause again before return to menu")
	_push_click(b._pause_menu.menu_rect().get_center())
	await _wait(3)
	_check(not paused, "return to menu restores paused == false")
	_check(main._battle == null and _find_battle_node(main) == null,
		"return to menu frees battle (no leftover nodes/timers)")
	var after_menu := RunSave.read(SAVE)
	_check(int(after_menu.status) == RunSave.Status.OK
		and int(after_menu.data.get("phase", -1)) == RunState.Phase.BATTLE,
		"return to menu from BATTLE keeps BATTLE save")
	_check(menu.visible and menu.status == RunSave.Status.OK, "menu visible with save after return")
	# 从菜单继续，回到 BATTLE
	_push_click(menu.continue_rect().get_center())
	await _wait(2)
	_check(main._battle != null and main._battle._run.phase == RunState.Phase.BATTLE,
		"continue from menu resumes BATTLE")
	if main._battle != null:
		main._battle._tick_timer.stop()
		_check(main._battle.sim.rng.seed == RunRoute.battle_seed(main._battle._run.run_seed, main._battle._run.battle_index),
			"resumed BATTLE uses same battle seed")
	# 结局画面从主菜单进入：清理存档
	var mb: Node2D = main._battle
	# 直接触发结局（通关）并点回主菜单，继续应变灰
	mb._run.phase = RunState.Phase.CLEARED
	mb._open_run_end()
	await _wait(1)
	_check(mb._run_end.is_open(), "end screen open for menu-return test")
	_push_click(mb._run_end.menu_button_rect().get_center())
	await _wait(3)
	_check(main._battle == null and not paused, "run_end menu button returns to main menu")
	_check(menu.visible and menu.status == RunSave.Status.NONE and menu.summary_text == "",
		"after ending, menu save is gone")
	_push_click(menu.continue_rect().get_center())
	await _wait(1)
	_check(main._battle == null and menu.visible, "after ending, continue is disabled (grey)")
	await _free_node(main)
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 入口分流与不写存档
# ---------------------------------------------------------------------------

func test_entry_branching_and_no_save() -> void:
	RunSave.clear(SAVE)
	# battle_960.tscn 直接打开不写存档
	var d := _battle_packed.instantiate() as Node2D
	d.save_path = SAVE
	d.pause_sim = true
	root.add_child(d)
	_check(not d._run.run_flow, "direct battle_960 has run_flow off")
	d._on_start_battle()
	if d._tick_timer != null:
		d._tick_timer.stop()
	var guard := 0
	while d._run.is_battle() and guard < 1000:
		guard += 1
		d._on_tick()
	_check(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".bak")
		and not FileAccess.file_exists(SAVE + ".tmp"), "direct battle_960 writes no save")
	await _free_node(d)

	# 有效 --bd + --save-path 子进程：不出现菜单，打完一场文件不存在
	RunSave.clear(SAVE_BD)
	var exe := OS.get_executable_path()
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit-after", "1500",
		"-s", "res://scripts/dev/test_run_save.gd", "--",
		"--child=bd", "--bd=oath", "--save-path=user://test_run_save_bd.json",
	])
	var output: Array = []
	var code := OS.execute(exe, args, output, true)
	var text := "\n".join(output)
	_check(text.contains("CHILD_BD menu=false battle=true run_flow=false"), "--bd child opens battle, no menu")
	_check(text.contains("CHILD_BD finished=1"), "--bd child battle finished")
	_check(not text.contains("SCRIPT ERROR") and not text.contains("Parse Error"), "--bd child no errors (code=%d)" % code)
	_check(not FileAccess.file_exists(SAVE_BD) and not FileAccess.file_exists(SAVE_BD + ".bak")
		and not FileAccess.file_exists(SAVE_BD + ".tmp")
		and int(RunSave.read(SAVE_BD).status) == RunSave.Status.NONE,
		"--bd with --save-path never creates save file")


func _child_bd() -> void:
	_run_child_bd()


func _run_child_bd() -> void:
	var main := (load(MAIN_PATH) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	await _wait(4)
	var menu := _find_menu_node(main)
	var battle := _find_battle_node(main)
	var menu_visible: bool = menu != null and menu.visible
	print("CHILD_BD menu=%s battle=%s run_flow=%s" % [
		str(menu_visible), str(battle != null),
		str(battle._run.run_flow) if battle != null else "none"])
	if battle != null:
		battle._on_start_battle()
		if battle._tick_timer != null:
			battle._tick_timer.stop()
		var guard := 0
		while battle._run.is_battle() and guard < 1000:
			guard += 1
			battle._on_tick()
		print("CHILD_BD finished=%d phase=%d" % [1 if not battle._run.is_battle() else 0, int(battle._run.phase)])
	main.queue_free()
	await _wait(2)
	quit(0)
