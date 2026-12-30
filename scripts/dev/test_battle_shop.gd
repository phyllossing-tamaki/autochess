# -*- coding: utf-8 -*-
## 战斗中买牌 / 调整备战席：战斗结果不受影响、立刻存档、重进一致、推迟的三合一、被拒绝的操作、实际概率、信息条位置。
## 存档只用 user://test_battle_shop_*.json，跑完清理。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_battle_shop.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const SAVE := "user://test_battle_shop_a.json"
const GLOVE := "EQP_067"

var _pass := 0
var _fail := 0
var _packed: PackedScene


func _initialize() -> void:
	_run_all()


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _run_all() -> void:
	await process_frame
	_packed = load(BATTLE_PATH) as PackedScene
	RunSave.clear(SAVE)
	test_layout()
	await test_result_independent()
	await test_legacy_independent()
	await test_save_and_resume()
	await test_refused()
	await test_drag_keeps_battle_running()
	await test_bench_merge_in_battle()
	await test_deferred_merge_all_endings()
	await test_deferred_merge_equips_and_chain()
	await test_gold_with_glove()
	await test_level_up_in_battle()
	await test_odds()
	RunSave.clear(SAVE)
	print("battle shop: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# 工具
# ---------------------------------------------------------------------------

func _open(flow: bool = true, resume: Dictionary = {}) -> Node2D:
	var b := _packed.instantiate() as Node2D
	b.run_flow = flow
	b.debug_run_seed = "12345"
	if flow:
		b.save_path = SAVE
		b.resume_data = resume
	root.add_child(b)
	await process_frame
	b._tick_timer.stop()
	return b


func _free_node(b: Node) -> void:
	b.queue_free()
	await process_frame
	await process_frame


func _card(id: String) -> Dictionary:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	return {
		"id": id, "tex": str(row.get("icon", "knight")), "name": str(row.get("name_zh", id)),
		"rarity": str(row.get("rarity", "")), "cost": int(row.get("cost", 10)), "syn": "", "sold": false,
		"stats": {
			"hp": int(row.get("hp", 1)), "atk": int(row.get("atk", 0)), "def": int(row.get("def", 0)),
			"atk_speed": float(row.get("atk_speed", 10)), "range": int(row.get("range", 1)),
			"mana": int(row.get("mana", 0)), "skill_id": str(row.get("skill_id", "")),
		},
	}


func _snap(id: String, star: int, x: int, y: int, equips: Array = []) -> Dictionary:
	var st: Dictionary = _card(id)["stats"]
	st["hp"] = int(round(float(st["hp"]) * Economy.star_hp_mult(star)))
	st["atk"] = int(round(float(st["atk"]) * Economy.star_atk_mult(star)))
	st["footprint"] = 1
	return {"id": id, "tex": _card(id)["tex"], "x": x, "y": y, "star": star, "equips": equips.duplicate(),
		"perm_hp": 0, "perm_hp_relic": 0, "stats": st}


func _put_bench(b: Node2D, slot: int, id: String, star: int = 1, equips: Array = []) -> BattleUnit:
	var entry: Dictionary = b._run.new_bench_entry(_card(id))
	var u: BattleUnit = entry["unit"]
	u.star = star
	u.max_hp = int(round(float(u.max_hp) * Economy.star_hp_mult(star)))
	u.hp = u.max_hp
	u.atk = int(round(float(u.atk) * Economy.star_atk_mult(star)))
	for e: Variant in equips:
		u.equips.append(str(e))
	b._run.put_bench(slot, entry)
	return u


func _set_shop(b: Node2D, ids: Array) -> void:
	b._run.shop.clear()
	for id: Variant in ids:
		b._run.shop.append(_card(str(id)))


## 摆好指定格的准备阶段（还没开战）。
func _prepare(b: Node2D, cell: int, snaps: Array, gold: int, level: int = 4) -> void:
	b._run.stage = 1
	b._run.cell = cell
	b._run.enter_node()
	b._run.level = level
	b._run.gold = gold
	b._player_board.clear()
	for s: Dictionary in snaps:
		b._player_board.append(s.duplicate(true))
	b._has_board_snapshot = true
	b._run.board = b._player_board.duplicate(true)
	b._on_route_chosen(0)


func _start_battle(b: Node2D) -> void:
	_click(b, b.SHOP_START_BTN.get_center())
	b._tick_timer.stop()


func _btn(pos: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	return ev


func _move(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	return ev


func _click(b: Node2D, pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	b._unhandled_input(_btn(pos, true, button))
	b._unhandled_input(_btn(pos, false, button))


func _drag(b: Node2D, from: Vector2, to: Vector2) -> void:
	b._unhandled_input(_btn(from, true))
	b._unhandled_input(_move(from + Vector2(0, -10)))
	b._unhandled_input(_move(to))
	b._unhandled_input(_btn(to, false))


func _bench_pos(slot: int) -> Vector2:
	return Vector2(192.0 + slot * 64.0 + 32.0, 416.0)


func _unit_pos(b: Node2D, u: BattleUnit) -> Vector2:
	return b._view_foot((b._units as Array).find(u)) - Vector2(0, 24)


func _knight(b: Node2D) -> BattleUnit:
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			return u
	return null


func _norm(v: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)


## 打完这场，返回胜负、时长、每个场上单位的伤害 / 承伤 / 剩余血量。ops 为空 = 什么都不做。
func _fight(b: Node2D, ops: Callable = Callable()) -> Dictionary:
	var tick := 0
	var units: Array = []
	var guard := 0
	while b._run.is_battle() and guard < 1000:
		guard += 1
		# 计时器停着时，松手会替它补最后一拍结算；测试里最后一拍留给下面记录
		if ops.is_valid() and not b.sim.is_over():
			ops.call(b, guard)
		tick = b.sim.tick
		units.clear()
		for u: BattleUnit in b._units:
			units.append([u.id, u.side, u.star, u.x, u.y, u.hp, u.max_hp, u.atk, u.damage_dealt, u.damage_taken, u.equips.duplicate()])
		b._on_tick()
	return {"win": b._run.last_settle.get("win"), "tick": tick, "units": units,
		"damage": b._run.damage_by_id.duplicate(true)}


## 每拍换着花样乱点：买、刷新、买经验、锁定、换位、卖、拖牌到场上、拖场上角色。全部走真鼠标事件。
func _chaos(b: Node2D, step: int) -> void:
	match step % 9:
		0:
			_click(b, b.SHOP_REFRESH_BTN.get_center())
		1, 2, 5:
			_click(b, b._shop_card_rect(step % 5).get_center())
		3:
			_drag(b, b._shop_card_rect((step + 2) % 5).get_center(), _bench_pos(step % 9))
		4:
			_drag(b, _bench_pos(step % 9), _bench_pos((step + 3) % 9))
		6:
			_drag(b, _bench_pos((step / 9) % 9), b.SHOP_RECT.get_center())
		7:
			_click(b, b.SHOP_XP_BTN.get_center())
		8:
			var u := _knight(b)
			if u != null and u.is_alive():
				_drag(b, _unit_pos(b, u), _bench_pos(8))
			_drag(b, b._shop_card_rect(0).get_center(), b._proj.cell_center(Vector2i(0, 0)))
	if step % 40 == 0:
		_click(b, b.SHOP_LOCK_BTN.get_center())
		_click(b, b.SHOP_LOCK_BTN.get_center())


func _lineup() -> Array:
	return [
		_snap("CH_001", 1, 3, 1, ["EQP_003"]), _snap("CH_006", 1, 3, 2), _snap("CH_050", 2, 2, 1),
		_snap("CH_007", 1, 0, 1), _snap("CH_002", 1, 0, 2, [GLOVE]), _snap("CH_010", 1, 2, 2),
	]


func _star_count(b: Node2D, id: String) -> Dictionary:
	var out := {1: 0, 2: 0, 3: 0}
	for snap: Dictionary in b._run.board:
		if str(snap["id"]) == id:
			out[int(snap["star"])] += 1
	for e: Variant in b._run.bench:
		if e != null and str(e["id"]) == id:
			out[(e["unit"] as BattleUnit).star] += 1
	return out


func _all_equips(b: Node2D) -> Array:
	var out: Array = b._run._owned_equipment_ids()
	out.sort()
	return out


# ---------------------------------------------------------------------------
# 用例
# ---------------------------------------------------------------------------

func test_layout() -> void:
	var s: GDScript = load("res://scripts/scenes/battle_960.gd")
	var c := s.get_script_constant_map()
	var shop: Rect2 = c["SHOP_RECT"]
	var bench: Rect2 = c["BENCH_RECT"]
	var info: Rect2 = c["SHOP_INFO_RECT"]
	_check(not shop.intersects(bench) and bench.has_point(Vector2(224, 440)), "shop panel does not cover bench feet or clicks")
	_check(Rect2(0, 0, 960, 540).encloses(shop) and shop.encloses(info), "info strip inside shop panel inside screen")
	var card := Rect2(c["SHOP_CARD_ORIGIN"], c["SHOP_CARD_SIZE"])
	_check(shop.grow(-2).encloses(card) and info.end.y <= card.position.y, "cards fully inside panel, below info strip")
	for key: String in ["SHOP_XP_BTN", "SHOP_REFRESH_BTN", "SHOP_LOCK_BTN", "SHOP_START_BTN"]:
		var r: Rect2 = c[key]
		_check(shop.encloses(r) and not r.intersects(info) and not r.intersects(card), key + " clear of strip and cards")
	# 面板脚本用到 DataLoader，测试里按路径加载，避免抢在 autoload 之前编译
	for name: String in ["route_panel_960", "gear_shop_panel_960", "forge_panel_960", "choice_panel_960"]:
		var panel: Rect2 = (load("res://scripts/ui/%s.gd" % name) as GDScript).get_script_constant_map()["PANEL_RECT"]
		_check(not panel.intersects(shop), name + " leaves info strip visible")


func test_result_independent() -> void:
	for cell: int in [4, 7, 10, 12]:
		var results: Array = []
		var spent := false
		for busy: bool in [false, true]:
			RunSave.clear(SAVE)
			var b := await _open()
			_prepare(b, cell, _lineup(), 3000)
			_start_battle(b)
			var rng0: int = b._run.rng.state
			var gold0: int = b._run.gold
			results.append(_fight(b, _chaos if busy else Callable()))
			if busy:
				spent = b._run.rng.state != rng0 and b._run.gold < gold0
			await _free_node(b)
		_check(spent, "cell %d: busy run really spent gold and rerolled" % cell)
		_check(_norm(results[0]) == _norm(results[1]),
			"cell %d: win/tick/per-unit damage identical (win=%s tick=%d)" % [cell, results[0]["win"], results[0]["tick"]])


func test_legacy_independent() -> void:
	var results: Array = []
	var bought := 0
	for busy: bool in [false, true]:
		var b := await _open(false)
		b._run.gold = 3000
		_start_battle(b)
		results.append(_fight(b, _chaos if busy else Callable()))
		if busy:
			bought = b._run.bench_count()
		await _free_node(b)
	_check(bought > 0 and _norm(results[0]) == _norm(results[1]), "trial entry: battle identical while buying")


func test_save_and_resume() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	_prepare(b, 7, _lineup(), 1000)
	_start_battle(b)
	var board0 := _norm(b._run.board)
	var raw_start := FileAccess.get_file_as_string(SAVE)
	var steps: Array = [
		["buy", func() -> void: _click(b, b._shop_card_rect(0).get_center())],
		["refresh", func() -> void: _click(b, b.SHOP_REFRESH_BTN.get_center())],
		["drag buy", func() -> void: _drag(b, b._shop_card_rect(1).get_center(), _bench_pos(5))],
		["xp", func() -> void: _click(b, b.SHOP_XP_BTN.get_center())],
		["swap", func() -> void: _drag(b, _bench_pos(5), _bench_pos(7))],
		["lock", func() -> void: _click(b, b.SHOP_LOCK_BTN.get_center())],
		["sell", func() -> void: _drag(b, _bench_pos(0), b.SHOP_RECT.get_center())],
	]
	for s: Array in steps:
		for i in 3:
			b._on_tick()
		var before := FileAccess.get_file_as_string(SAVE)
		(s[1] as Callable).call()
		var res := RunSave.read(SAVE)
		var loaded := RunState.new()
		loaded.from_dict(res.data)
		_check(FileAccess.get_file_as_string(SAVE) != before and _norm(loaded.to_dict()) == _norm(b._run.to_dict()),
			"battle %s saved at once" % str(s[0]))
		_check(_norm(loaded.board) == board0 and loaded.phase == RunState.Phase.BATTLE,
			"battle %s keeps start-of-battle board" % str(s[0]))
	_check(b._run.bench_at(7) != null and b._run.bench_at(0) == null and b._run.shop_locked, "battle ops took effect")
	var state := _norm(b._run.to_dict())
	await _free_node(b)

	# 重进：状态一致，这场和什么都不做时完全一样
	var r := await _open(true, RunSave.read(SAVE).data)
	_check(_norm(r._run.to_dict()) == state, "resume keeps gold/bench/shop/rng")
	var resumed := _fight(r)
	await _free_node(r)
	RunSave.clear(SAVE)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(raw_start)
	f.close()
	var clean := await _open(true, RunSave.read(SAVE).data)
	var untouched := _fight(clean)
	await _free_node(clean)
	_check(_norm(resumed) == _norm(untouched), "resume after shopping replays the same battle")


func test_refused() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	_prepare(b, 7, _lineup(), 1000)
	_put_bench(b, 0, "CH_011", 1, ["EQP_001"])
	b._run.inventory.clear()
	b._run.inventory.append("EQP_002")
	b._run.inventory.append("EQP_004")
	_set_shop(b, ["CH_002", "CH_011", "CH_012", "CH_015", "CH_018"])
	_start_battle(b)
	b._on_tick()
	var state := _norm(b._run.to_dict())
	var units: int = b._units.size()
	var knight := _knight(b)
	var inv: Vector2 = b._inventory_cell_rect(0).get_center()
	var cell_pos: Vector2 = b._proj.cell_center(Vector2i(0, 0))
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	var cases: Array = [
		["board -> bench", RunFlowText.HINT_BATTLE_BOARD, func() -> void: _drag(b, _unit_pos(b, knight), _bench_pos(4))],
		["board -> shop", RunFlowText.HINT_BATTLE_BOARD, func() -> void: _drag(b, _unit_pos(b, knight), b.SHOP_RECT.get_center())],
		["sell board", RunFlowText.HINT_BATTLE_BOARD, func() -> void: b._sell_at(_unit_pos(b, knight))],
		["bench -> board", RunFlowText.HINT_BATTLE_DEPLOY, func() -> void: _drag(b, _bench_pos(0), cell_pos)],
		["bench -> board unit", RunFlowText.HINT_BATTLE_DEPLOY,
			func() -> void: _drag(b, _bench_pos(0), b._proj.cell_center(Vector2i(knight.x, knight.y)))],
		["card -> board", RunFlowText.HINT_BATTLE_BUY_BOARD, func() -> void: _drag(b, b._shop_card_rect(0).get_center(), cell_pos)],
		["equip board", RunFlowText.HINT_BATTLE_EQUIP, func() -> void: _drag(b, inv, _unit_pos(b, knight))],
		["equip bench", RunFlowText.HINT_BATTLE_EQUIP, func() -> void: _drag(b, inv, _bench_pos(0))],
		["forge button", RunFlowText.HINT_BATTLE_FORGE, func() -> void: _click(b, b.BAG_FORGE_BTN.get_center())],
		["forge right click", RunFlowText.HINT_BATTLE_FORGE, func() -> void: _click(b, inv, MOUSE_BUTTON_RIGHT)],
		["start again", RunFlowText.HINT_BATTLE_START, func() -> void: _click(b, b.SHOP_START_BTN.get_center())],
	]
	for c: Array in cases:
		b._clear_hint()
		(c[2] as Callable).call()
		_check(b._hint_text == str(c[1]), "%s refused with hint (%s)" % [c[0], b._hint_text])
		_check(_norm(b._run.to_dict()) == state and b._units.size() == units and not b._drag.is_pressed()
			and b._equip_drag_id == "" and not b._forge_open, "%s changes nothing" % str(c[0]))
	# 卸装备：备战席角色的信息窗也不行
	b._open_info((b._run.bench_at(0) as Dictionary)["unit"])
	b._clear_hint()
	_click(b, (b._info_equip_rects[0]["rect"] as Rect2).get_center())
	_check(b._hint_text != "" and _norm(b._run.to_dict()) == state, "unequip refused in battle")
	b._close_info()
	# 点一下场上角色（没拖）不该报错
	b._clear_hint()
	_click(b, _unit_pos(b, knight))
	_check(b._hint_text == "", "plain click on board unit is silent")
	# 备战席满了不能买
	for i in RunState.BENCH_SLOTS:
		_put_bench(b, i, ["CH_002", "CH_007", "CH_011", "CH_012", "CH_015", "CH_018", "CH_019", "CH_020", "CH_022"][i])
	var gold0: int = b._run.gold
	_click(b, b._shop_card_rect(0).get_center())
	_check(b._hint_text == "备战席已满" and b._run.gold == gold0, "full bench refuses click buy")
	b._clear_hint()
	_drag(b, b._shop_card_rect(0).get_center(), _bench_pos(2))
	_check(b._hint_text == "备战席已满" and b._run.gold == gold0, "full bench refuses drag buy")
	# 没钱
	b._run.take_bench(0)
	b._run.gold = 0
	_click(b, b._shop_card_rect(0).get_center())
	_check(b._run.bench_at(0) == null and b._run.gold == 0 and b._hint_text.begins_with("金币不足"), "no gold refuses buy")
	await _free_node(b)


func test_drag_keeps_battle_running() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	_prepare(b, 7, _lineup(), 1000)
	_put_bench(b, 0, "CH_011")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(not b._tick_timer.is_stopped(), "battle timer running")
	for from: Vector2 in [_bench_pos(0), b._shop_card_rect(0).get_center(), _unit_pos(b, _knight(b))]:
		b._unhandled_input(_btn(from, true))
		b._unhandled_input(_move(from + Vector2(0, -12)))
		_check(not b._tick_timer.is_stopped(), "timer keeps running while dragging")
		b._unhandled_input(_btn(from, true, MOUSE_BUTTON_RIGHT))
		b._unhandled_input(_btn(from, false))
		_check(not b._tick_timer.is_stopped() and not b._drag.is_pressed(), "timer keeps running after cancel")
	# 拖着备战席角色时战斗结束：放回去，松手不生效，连点不会把结算点掉
	b._tick_timer.stop()
	b._unhandled_input(_btn(_bench_pos(0), true))
	b._unhandled_input(_move(_bench_pos(0) + Vector2(20, 0)))
	_check(b._drag.is_dragging(), "dragging bench unit when battle ends")
	b._finish_battle(true)
	var gold0: int = b._run.gold
	b._unhandled_input(_btn(b.SHOP_RECT.get_center(), false))
	_check(b._run.is_settle() and b._run.gold == gold0 and b._run.bench_at(0) != null, "release after settle does nothing")
	_click(b, b._shop_card_rect(0).get_center())
	_check(b._run.is_settle(), "spam click right after battle does not skip settlement")
	b._battle_press_ms = -100000
	_click(b, Vector2(480, 300))
	_check(not b._run.is_settle(), "normal click continues")
	await _free_node(b)


func test_bench_merge_in_battle() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	_prepare(b, 7, _lineup(), 1000)
	_put_bench(b, 0, "CH_011", 1, ["EQP_001"])
	_put_bench(b, 1, "CH_011", 1, ["EQP_002"])
	# 场上也有 1 名同名：备战席凑够 3 张照样当场合，场上那名不动
	_put_bench(b, 3, "CH_050", 2)
	_put_bench(b, 4, "CH_050", 2)
	_set_shop(b, ["CH_011", "CH_002", "CH_050", "CH_050", "CH_050"])
	_start_battle(b)
	b._on_tick()
	var guard_unit: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_050":
			guard_unit = u
	_check(b._hud._merge_star_after_buy("CH_011") == 2, "merge stars still light up in battle")
	_click(b, b._shop_card_rect(0).get_center())
	var got := _star_count(b, "CH_011")
	var merged: BattleUnit = (b._run.bench_at(0) as Dictionary)["unit"]
	_check(got[1] == 0 and got[2] == 1 and merged.star == 2, "3 on bench merge at once")
	_check(merged.equips == (["EQP_001", "EQP_002"] as Array[String]), "bench merge keeps equips")
	for i in [2, 3, 4]:
		_click(b, b._shop_card_rect(i).get_center())
	got = _star_count(b, "CH_050")
	_check(got[1] == 0 and got[2] == 1 and got[3] == 1 and guard_unit.star == 2,
		"bench chains to 3 star, board copy untouched " + str(got))
	_check(int(b._run.card_pool.get("CH_050", -1)) == 0, "3 star clears card pool in battle")
	await _free_node(b)


## 胜利 / 失败 / 出局 / 最后一场赢 / 最后一场输：都要在结算时补合，读档不重复合。
func test_deferred_merge_all_endings() -> void:
	var cases: Array = [
		["win", 7, true, 3, RunState.Phase.SETTLE], ["loss", 7, false, 3, RunState.Phase.SETTLE],
		["game over", 7, false, 0, RunState.Phase.GAME_OVER],
		["last win", 12, true, 3, RunState.Phase.SETTLE], ["last loss", 12, false, 2, RunState.Phase.SETTLE],
	]
	for c: Array in cases:
		var label := str(c[0])
		RunSave.clear(SAVE)
		var b := await _open()
		_prepare(b, int(c[1]), _lineup(), 1000)
		b._run.insurance = int(c[3])
		_put_bench(b, 2, "CH_002", 1, ["EQP_001"])
		_set_shop(b, ["CH_002", "CH_011", "CH_012", "CH_015", "CH_018"])
		_start_battle(b)
		var shooter: BattleUnit = null
		for u: BattleUnit in b._units:
			if u.side == 0 and u.id == "CH_002":
				shooter = u
		b._on_tick()
		var before := [shooter.star, shooter.max_hp, shooter.atk, shooter.equips.duplicate()]
		_click(b, b._shop_card_rect(0).get_center())
		var got := _star_count(b, "CH_002")
		_check(got[1] == 3 and got[2] == 0 and before == [shooter.star, shooter.max_hp, shooter.atk, shooter.equips.duplicate()],
			"%s: board copy does not merge or change in battle" % label)
		var equips := _all_equips(b)
		var in_battle := RunSave.read(SAVE)
		b._finish_battle(bool(c[2]))
		_check(b._run.phase == int(c[4]), "%s: phase after settle" % label)
		got = _star_count(b, "CH_002")
		_check(got[1] == 0 and got[2] == 1 and b._run.bench_count() == 0 and b._run.board.size() == 6,
			"%s: merged at settlement, nobody lost" % label)
		var snap: Dictionary = {}
		for s: Dictionary in b._run.board:
			if str(s["id"]) == "CH_002":
				snap = s
		var base: Dictionary = _card("CH_002")["stats"]
		_check(int(snap["stats"]["hp"]) == int(round(float(base["hp"]) * 1.8))
			and int(snap["stats"]["atk"]) == int(round(float(base["atk"]) * 1.8)) and int(snap["x"]) == 0 and int(snap["y"]) == 2,
			"%s: merged snapshot has clean 2-star stats and its cell" % label)
		_check((snap["equips"] as Array) == [GLOVE, "EQP_001"], "%s: equips moved to merged unit" % label)
		var after := _all_equips(b)
		for e: Variant in equips:
			after.erase(e)
		_check(_all_equips(b).size() - after.size() == equips.size(), "%s: no equipment lost" % label)
		_check(b._result_text.contains("战后合成："), "%s: settlement mentions merge" % label)

		# 结算后读档：不重复合
		var state := _norm(b._run.to_dict())
		var text: String = b._result_text
		await _free_node(b)
		var r := await _open(true, RunSave.read(SAVE).data)
		_check(_norm(r._run.to_dict()) == state and r._result_text == text, "%s: reload at settlement does not merge again" % label)
		await _free_node(r)

		# 结算没存成（停在战斗中的档）：重打后合成同样只发生一次
		var again := await _open(true, in_battle.data)
		again._finish_battle(bool(c[2]))
		_check(_norm(again._run.board) == _norm(JSON.parse_string(state)["board"])
			and _star_count(again, "CH_002") == {1: 0, 2: 1, 3: 0}, "%s: reload in battle gives the same merge" % label)
		again._battle_press_ms = -100000
		again._continue_after_settle()
		if again._run_end.is_open():
			var stars: Array = []
			for item: Dictionary in again._run_end._roster:
				if str(item["name"]) == str(_card("CH_002")["name"]):
					stars.append(int(item["star"]))
			_check(stars == [2], "%s: ending roster shows merged unit" % label)
		elif again._run.pending_rewards.is_empty():
			var live := 0
			for u: BattleUnit in again._units:
				if u.side == 0 and u.id == "CH_002":
					live = u.star
			_check(live == 2, "%s: next round board has the 2-star unit" % label)
		await _free_node(again)


func test_deferred_merge_equips_and_chain() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	# 场上 1 名 1 星 + 2 名 2 星；补 2 张 1 星后，结算时连合两次到 3 星；装备超过 3 件的回背包
	var snaps: Array = [
		_snap("CH_011", 2, 3, 0, ["EQP_001", "EQP_002"]), _snap("CH_011", 2, 3, 1, ["EQP_003", "EQP_004"]),
		_snap("CH_011", 1, 3, 2, ["EQP_005"]), _snap("CH_001", 1, 2, 1),
	]
	snaps[1]["perm_hp"] = 40
	_prepare(b, 7, snaps, 1000)
	_set_shop(b, ["CH_011", "CH_011", "CH_012", "CH_015", "CH_018"])
	_start_battle(b)
	b._on_tick()
	_click(b, b._shop_card_rect(0).get_center())
	_check(b._hud._merge_star_after_buy("CH_011") == 3, "card shows 3 stars for chained merge")
	_click(b, b._shop_card_rect(1).get_center())
	_check(_star_count(b, "CH_011") == {1: 3, 2: 2, 3: 0}, "chain waits for settlement")
	var equips := _all_equips(b)
	b._finish_battle(false)
	_check(_star_count(b, "CH_011") == {1: 0, 2: 0, 3: 1} and b._run.board.size() == 2 and b._run.bench_count() == 0,
		"chained merge to 3 star at settlement")
	_check(_all_equips(b) == equips, "overflow equips go back to inventory, none lost")
	_check(int(b._run.card_pool.get("CH_011", -1)) == 0, "3 star at settlement clears card pool")
	for s: Dictionary in b._run.board:
		if str(s["id"]) == "CH_011":
			_check(int(s["perm_hp"]) == 40 and (s["equips"] as Array).size() == 3, "keeps best permanent hp and 3 equips")
	_check(b._hud._merge_star_after_buy("CH_011") == 0, "no stale merge stars after settlement")
	_check((b._run.last_settle["merged"] as Array).size() == 2, "settlement lists both merges")
	await _free_node(b)


func test_gold_with_glove() -> void:
	var gloves: Array[int] = []
	for busy: bool in [false, true]:
		RunSave.clear(SAVE)
		var b := await _open()
		_prepare(b, 10, _lineup(), 520)
		_set_shop(b, ["CH_006", "CH_011", "CH_012", "CH_015", "CH_018"])
		_start_battle(b)
		for i in 10:
			b._on_tick()
		if busy:
			_click(b, b._shop_card_rect(0).get_center())
			_click(b, b.SHOP_REFRESH_BTN.get_center())
		var held: int = b._run.gold
		_check(held == (520 - 50 - 25 if busy else 520), "glove busy=%s: gold in hand" % busy)
		_fight(b)
		var s: Dictionary = b._run.last_settle
		var interest := mini(Economy.INTEREST_CAP, held / 100 * 10)
		gloves.append(int(s.get("glove", 0)))
		_check(int(s["interest"]) == interest and int(s["gold_before"]) == held, "glove busy=%s: interest from gold at settlement (%d)" % [busy, interest])
		_check(b._run.gold == held + interest + 100 + int(s["reward_gold"]) + int(s["compensation"]) + int(s.get("glove", 0)),
			"glove busy=%s: gold adds up (glove=%d)" % [busy, gloves[-1]])
		await _free_node(b)
	_check(gloves[0] > 0 and gloves[0] == gloves[1], "glove gold same with or without shopping " + str(gloves))


func test_level_up_in_battle() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	_prepare(b, 4, [_snap("CH_001", 1, 1, 1)], 1000, 1)
	b._run.exp = 150
	_start_battle(b)
	_click(b, b.SHOP_XP_BTN.get_center())
	_check(b._run.level == 2 and b._run.gold == 950, "buy xp levels up in battle")
	_drag(b, b._shop_card_rect(0).get_center(), b._proj.cell_center(Vector2i(0, 0)))
	_check(b._board_population() == 1, "new cap not usable this battle")
	b._finish_battle(false)
	b._battle_press_ms = -100000
	b._continue_after_settle()
	_check(b._run.population_cap() == 5, "new cap ready next round")
	await _free_node(b)


func test_odds() -> void:
	RunSave.clear(SAVE)
	var b := await _open()
	var run: RunState = b._run
	run.level = 6
	var probs: Array = b._level_probabilities(6)
	var rng0: int = run.rng.state
	var pool0 := _norm(run.card_pool)
	var odds := run.shop_rarity_odds(b._shop_pool, probs)
	_check(odds == ([5.0, 10.0, 25.0, 40.0, 20.0, 0.0] as Array[float]), "level 6 flow: 2%% mythic falls to legend %s" % str(odds))
	_check(run.rng.state == rng0 and _norm(run.card_pool) == pool0, "odds query changes nothing")
	# 和真的刷 4000 次对比
	var seen := {}
	var total := 0
	for i in 4000:
		run.roll_shop_weighted(b._shop_pool, probs, true)
		for card: Dictionary in run.shop:
			seen[str(card["rarity"])] = int(seen.get(str(card["rarity"]), 0)) + 1
			total += 1
	var worst := 0.0
	for i in RunState.SHOP_RARITIES.size():
		worst = maxf(worst, absf(100.0 * float(seen.get(RunState.SHOP_RARITIES[i], 0)) / total - odds[i]))
	_check(worst < 1.5, "odds match 20000 rolled cards (max diff %.2f)" % worst)
	# 传说抽光后落到英雄
	run.shop.clear()
	for card: Dictionary in b._shop_pool:
		if str(card["rarity"]) == "传说":
			run.card_pool[str(card["id"])] = 0
	odds = run.shop_rarity_odds(b._shop_pool, probs)
	_check(odds[3] == 60.0 and odds[4] == 0.0, "sold-out legend falls to hero")
	# 说明的两列
	run.level = 6
	_check(not b._hud._level_odds_rows()[0].has("next"), "max level shows current only")
	run.level = 5
	var rows: Array = b._hud._level_odds_rows()
	_check(rows.size() == 6 and float(rows[0]["now"]) == 10.0 and float(rows[0]["next"]) == 5.0, "level 5 shows current and next")
	await _free_node(b)
	# 试玩入口没下架神话，照表显示
	var old := await _open(false)
	odds = old._run.shop_rarity_odds(old._shop_pool, probs)
	_check(odds[4] == 18.0 and odds[5] == 2.0, "trial entry keeps 2% mythic")
	await _free_node(old)
