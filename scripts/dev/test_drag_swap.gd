# -*- coding: utf-8 -*-
## 准备阶段拖动交换测试（真实 battle_960 场景）：
## 棋盘↔棋盘、备战席↔棋盘（含人口已满）、棋盘→已占用备战席、敌人格/商店卡拒绝、
## 星级/装备/永久生命/属性守恒、_units/_views/sim.units/bench 对齐、交换后开战并打完一场。
## godot --headless --path . -s res://scripts/dev/test_drag_swap.gd
extends SceneTree

var _pass := 0
var _fail := 0
var _scene: Node


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.pause_sim = true
	root.add_child(_scene)
	await _run_tests()


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _mouse(pos: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	_scene._unhandled_input(ev)


func _motion(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	_scene._unhandled_input(ev)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	_motion(from + Vector2(12, 0))
	_motion(to)
	_mouse(to, false)


func _cell_pos(cell: Vector2i) -> Vector2:
	return _scene._proj.cell_center(cell)


func _bench_pos(slot: int) -> Vector2:
	return Vector2(192 + slot * 64 + 32, 384 + 32)


func _unit_screen(u: BattleUnit) -> Vector2:
	var i: int = (_scene._units as Array).find(u)
	if i < 0:
		return Vector2.ZERO
	var foot: Vector2 = _scene._view_foot(i)
	return foot - Vector2(0, 24)


func _state(u: BattleUnit) -> Dictionary:
	var eqs: Array = []
	for eq: String in u.equips:
		eqs.append(eq)
	return {
		"id": u.id, "side": u.side, "star": u.star,
		"max_hp": u.max_hp, "hp": u.hp, "atk": u.atk, "defense": u.defense,
		"atk_speed": u.atk_speed, "attack_range": u.attack_range, "max_mana": u.max_mana,
		"skill_id": u.skill_id, "footprint": u.footprint, "equips": eqs,
		"perm_hp": u.perm_hp, "perm_hp_relic": u.perm_hp_relic,
		"skill_amp": u.skill_amp, "crit_chance": u.crit_chance, "lifesteal": u.lifesteal,
		"summoned": u.summoned,
	}


func _state_eq(a: BattleUnit, before: String) -> bool:
	return JSON.stringify(_state(a)) == before


func _aligned() -> bool:
	var units: Array = _scene._units
	var views: Array = _scene._views
	if units.size() != views.size():
		return false
	if _scene.sim == null:
		return false
	var su: Array = _scene.sim.units
	if su.size() != units.size():
		return false
	for u: BattleUnit in units:
		if units.count(u) != 1 or su.count(u) != 1:
			return false
	for v: Variant in views:
		if not (v is Node) or not is_instance_valid(v) or not (v as Node).is_inside_tree():
			return false
	for u: BattleUnit in (_scene._run_views as Dictionary).keys():
		if not units.has(u):
			return false
		var rv: Variant = _scene._run_views[u]
		if not (rv is Node) or not is_instance_valid(rv) or not (rv as Node).is_inside_tree():
			return false
	return true


func _no_residual_views() -> bool:
	var root_node: Node = _scene._units_root
	var expect: int = (_scene._views as Array).size() + (_scene._run_views as Dictionary).size()
	if root_node.get_child_count() != expect:
		return false
	for c: Node in root_node.get_children():
		if c.is_queued_for_deletion():
			return false
	return true


func _bench_entry_ok(u: BattleUnit, entry: Variant) -> bool:
	if not (entry is Dictionary):
		return false
	var e: Dictionary = entry
	if e.get("unit", null) != u:
		return false
	if str(e.get("id", "")) != u.id:
		return false
	if str(e.get("name", "")) != str(_scene._display_name(u)):
		return false
	if int(e.get("cost", -1)) != int(_scene._unit_cost(u)):
		return false
	var card: Dictionary = (_scene._card_by_id as Dictionary).get(u.id, {})
	if str(e.get("tex_key", "")) != str(card.get("tex", "")):
		return false
	var keys: Array = e.keys()
	keys.sort()
	return keys == ["cost", "id", "name", "tex_key", "unit"]


func _decorate(u: BattleUnit, star: int, equips: Array, perm_hp: int, perm_relic: int,
		max_hp: int, atk: int, defense: int, speed: float, atk_range: int, mana: int) -> void:
	u.star = star
	u.equips.clear()
	for eq: String in equips:
		u.equips.append(eq)
	u.perm_hp = perm_hp
	u.perm_hp_relic = perm_relic
	u.max_hp = max_hp
	u.hp = max_hp
	u.atk = atk
	u.defense = defense
	u.atk_speed = speed
	u.attack_range = atk_range
	u.max_mana = mana


func _new_bench(id: String) -> Dictionary:
	var card: Dictionary = (_scene._card_by_id as Dictionary)[id]
	return (_scene._run as RunState).new_bench_entry(card)


func _run_tests() -> void:
	for _i: int in 5:
		await process_frame
	var run: RunState = _scene._run
	run.inventory.clear()
	# 清掉默认演示角色（保留 3 个怪物），用 4 名可控角色铺满 Lv1 人口（4/4）
	var old_players: Array = []
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			old_players.append(u)
	for u: BattleUnit in old_players:
		_scene._remove_board_unit(u)
	_scene._update_visuals()
	run.gold = 10000
	run.level = 1
	_check(_scene._board_population() == 0 and run.population_cap() == 4, "setup: cleared players, Lv1 pop cap 4")
	var uA: BattleUnit = _scene._add_char("CH_001", "knight", 0, 0, {})
	var uB: BattleUnit = _scene._add_char("CH_005", "warrior", 1, 0, {})
	var uC: BattleUnit = _scene._add_char("CH_009", "goblin", 2, 0, {})
	var uD: BattleUnit = _scene._add_char("CH_004", "rogue", 0, 1, {})
	_scene._update_visuals()
	await process_frame
	_check(uA != null and uB != null and uC != null and uD != null, "setup: 4 player units spawned")
	_check(_scene._board_population() == 4 and run.population_cap() == 4, "setup: population full (4/4)")
	_check(_aligned() and _no_residual_views(), "setup: _units/_views/sim.units aligned, no residual views")

	# 备战席：slot0=游侠(A), slot1=狼(B), slot2=骷髅(C), slot3=法师(D)
	var eA: Dictionary = _new_bench("CH_002")
	var eB: Dictionary = _new_bench("CH_011")
	var eC: Dictionary = _new_bench("CH_010")
	var eD: Dictionary = _new_bench("CH_003")
	run.put_bench(0, eA)
	run.put_bench(1, eB)
	run.put_bench(2, eC)
	run.put_bench(3, eD)
	var bA: BattleUnit = eA["unit"]
	var bB: BattleUnit = eB["unit"]
	var bC: BattleUnit = eC["unit"]
	var bD: BattleUnit = eD["unit"]

	# ---------------- 落点提示状态：交换金色 / 敌人红 / 商店卡有人格红 ----------------
	_scene._drag.begin(DragController.Source.BENCH, 0, null, _bench_pos(0))
	_scene._drag.active = true
	_check(_scene._drop_cell_state(Vector2i(2, 0)) == _scene.DROP_STATE_SWAP,
		"hint: bench drag over player cell at full pop -> swap (gold)")
	_check(_scene._drop_cell_state(Vector2i(2, 1)) == _scene.DROP_STATE_BLOCKED,
		"hint: bench drag over empty cell at full pop -> blocked (red)")
	_check(_scene._drop_cell_state(Vector2i(3, 1)) == _scene.DROP_STATE_BLOCKED,
		"hint: bench drag over enemy cell -> blocked (red)")
	_check(_scene._drop_bench_state(0) == _scene.DROP_STATE_PLACE,
		"hint: bench drag over bench slot keeps bench-bench green")
	_scene._reset_press()

	_scene._drag.begin(DragController.Source.BOARD, -1, uD, _unit_screen(uD))
	_scene._drag.active = true
	_check(_scene._drop_cell_state(Vector2i(2, 0)) == _scene.DROP_STATE_SWAP,
		"hint: board drag over another player unit -> swap (gold)")
	_check(_scene._drop_cell_state(Vector2i(0, 1)) == _scene.DROP_STATE_PLACE,
		"hint: board drag over own cell -> place (green)")
	_check(_scene._drop_cell_state(Vector2i(3, 1)) == _scene.DROP_STATE_BLOCKED,
		"hint: board drag over enemy cell -> blocked (red)")
	_check(_scene._drop_bench_state(1) == _scene.DROP_STATE_SWAP,
		"hint: board drag over occupied bench slot -> swap (gold)")
	_scene._reset_press()

	# ---------------- 商店卡拖到有人的格子：维持现状（不买），红色 ----------------
	run.level = 6
	_check(run.population_cap() == 9, "shop test: level 6 pop cap 9 (not pop-blocked)")
	var shop_idx := -1
	for i: int in run.shop.size():
		if not (run.shop[i] as Dictionary).is_empty():
			shop_idx = i
			break
	_check(shop_idx >= 0, "shop test: unsold shop card exists")
	_scene._drag.begin(DragController.Source.SHOP, shop_idx, null, Vector2.ZERO)
	_scene._drag.active = true
	_check(_scene._drop_cell_state(Vector2i(2, 0)) == _scene.DROP_STATE_BLOCKED,
		"hint: shop card over occupied player cell -> blocked (red) even with pop available")
	_check(_scene._drop_cell_state(Vector2i(2, 1)) == _scene.DROP_STATE_PLACE,
		"hint: shop card over empty cell with pop available -> place (green)")
	_scene._reset_press()
	var gold_shop := run.gold
	var units_before_shop: int = (_scene._units as Array).size()
	var views_before_shop: int = (_scene._views as Array).size()
	if shop_idx >= 0:
		_drag(_scene._shop_card_rect(shop_idx).get_center(), _cell_pos(Vector2i(2, 0)))
	_check(run.gold == gold_shop, "shop card onto occupied cell: no gold spent")
	_check(shop_idx >= 0 and not bool(run.shop[shop_idx].get("sold", false)),
		"shop card onto occupied cell: card not sold")
	_check((_scene._units as Array).size() == units_before_shop
		and (_scene._views as Array).size() == views_before_shop
		and _scene._player_unit_at_cell(Vector2i(2, 0)) == uC,
		"shop card onto occupied cell: no unit added/replaced")
	run.level = 1
	_check(_scene._board_population() == 4 and run.population_cap() == 4, "restored Lv1 pop full (4/4)")

	# ---------------- 棋盘 -> 棋盘已有我方角色：交换格子 ----------------
	_decorate(uA, 2, ["EQP_001", "EQP_002"], 7, 3, 333, 44, 11, 7.5, 2, 60)
	_decorate(uB, 3, ["EQP_003"], 2, 0, 444, 55, 6, 9.0, 1, 40)
	var uA_before := JSON.stringify(_state(uA))
	var uB_before := JSON.stringify(_state(uB))
	var views_same: Array = (_scene._views as Array).duplicate()
	_drag(_unit_screen(uA), _cell_pos(Vector2i(1, 0)))
	_check(_scene._player_unit_at_cell(Vector2i(1, 0)) == uA
		and _scene._player_unit_at_cell(Vector2i(0, 0)) == uB,
		"board-board swap: uA and uB exchanged cells")
	_check(_state_eq(uA, uA_before) and _state_eq(uB, uB_before),
		"board-board swap: star/equips/perm_hp/perm_hp_relic/stats intact")
	_check(uA.star == 2 and uA.equips.size() == 2 and uA.perm_hp == 7 and uA.perm_hp_relic == 3
		and uB.star == 3 and uB.equips.size() == 1 and uB.perm_hp == 2,
		"board-board swap: concrete values kept (uA 2* 2eq hp7+3, uB 3* 1eq hp2)")
	_check((_scene._views as Array) == views_same and _aligned() and _no_residual_views(),
		"board-board swap: views untouched, arrays aligned")
	_check(_scene._board_population() == 4 and not (_scene._units as Array).has(null),
		"board-board swap: population still 4, no duplicate units")
	# 拖到自己原来的格子：什么都不做
	var uA_before2 := JSON.stringify(_state(uA))
	_drag(_unit_screen(uA), _cell_pos(Vector2i(1, 0)))
	_check(_scene._player_unit_at_cell(Vector2i(1, 0)) == uA and _state_eq(uA, uA_before2)
		and _aligned() and _scene._board_population() == 4,
		"board drop on own cell: no-op")

	# ---------------- 备战席 -> 棋盘已有我方角色（人口已满也允许） ----------------
	_decorate(bA, 2, ["EQP_004", "EQP_005"], 5, 9, 222, 33, 7, 11.0, 3, 30)
	_decorate(uC, 1, ["EQP_006"], 1, 4, 111, 22, 4, 10.0, 1, 0)
	var bA_before := JSON.stringify(_state(bA))
	var uC_before := JSON.stringify(_state(uC))
	var bench_views_before: int = (_scene._views as Array).size()
	_scene._open_info(uC)
	_check(_scene._info_panel.visible and _scene._info_unit == uC, "bench-board swap: info panel opened on target")
	_drag(_bench_pos(0), _cell_pos(Vector2i(2, 0)))
	await process_frame
	_check(_scene._player_unit_at_cell(Vector2i(2, 0)) == bA,
		"bench-board swap at full pop: bench unit deploys to target cell")
	_check(_state_eq(bA, bA_before), "bench-board swap: deployed unit keeps star/equips/perm_hp/stats")
	_check(run.bench[0] != null and _bench_entry_ok(uC, run.bench[0]) and _state_eq(uC, uC_before),
		"bench-board swap: old board unit returns to bench slot with _board_to_bench fields & data")
	_check(run.bench[1] == eB and run.bench[2] == eC and run.bench[3] == eD,
		"bench-board swap: other bench slots untouched")
	_check(not (_scene._units as Array).has(uC) and _scene._board_population() == 4,
		"bench-board swap: population still 4, old unit off board")
	_check(_aligned() and (_scene._views as Array).size() == bench_views_before and _no_residual_views(),
		"bench-board swap: _units/_views/sim.units aligned, no residual views")
	_check(not _scene._info_panel.visible and _scene._info_unit == null,
		"bench-board swap: info panel closed cleanly")

	# ---------------- 棋盘 -> 已有角色的备战席位：同样交换 ----------------
	_decorate(uD, 2, ["EQP_003"], 6, 1, 277, 41, 9, 8.5, 1, 20)
	_decorate(bB, 1, ["EQP_002"], 3, 2, 188, 19, 5, 10.5, 1, 0)
	var uD_before := JSON.stringify(_state(uD))
	var bB_before := JSON.stringify(_state(bB))
	var views_before_b2: int = (_scene._views as Array).size()
	_drag(_unit_screen(uD), _bench_pos(1))
	await process_frame
	_check(run.bench[1] != null and _bench_entry_ok(uD, run.bench[1]) and _state_eq(uD, uD_before),
		"board-bench swap: board unit moves into occupied bench slot with data intact")
	_check(_scene._player_unit_at_cell(Vector2i(0, 1)) == bB and _state_eq(bB, bB_before),
		"board-bench swap: bench unit deploys to board unit's old cell with data intact")
	_check(not (_scene._units as Array).has(uD) and _scene._board_population() == 4,
		"board-bench swap: population still 4")
	_check(_aligned() and (_scene._views as Array).size() == views_before_b2 and _no_residual_views(),
		"board-bench swap: arrays aligned, no residual views")
	# 交换时 _remove_board_unit 关闭锻造面板；交换回来验证数据仍完整
	run.inventory.append("EQP_001")
	_scene._open_forge("EQP_001")
	_check(_scene._forge_open, "board-bench swap: forge panel opened for closure check")
	var swapped_back: bool = _scene._swap_board_with_bench(bB, 1)
	await process_frame
	_check(swapped_back and not _scene._forge_open,
		"board-bench swap: _remove_board_unit closes forge panel")
	_check(_scene._player_unit_at_cell(Vector2i(0, 1)) == uD and _state_eq(uD, uD_before)
		and run.bench[1] != null and _bench_entry_ok(bB, run.bench[1]) and _state_eq(bB, bB_before),
		"board-bench swap back: both units restored with data intact")
	_check(_aligned() and _no_residual_views(), "board-bench swap back: arrays aligned, no residual views")

	# ---------------- 备战席之间交换保持原样 ----------------
	_drag(_bench_pos(2), _bench_pos(3))
	_check(run.bench[2] == eD and run.bench[3] == eC, "bench-bench swap: entries swapped as before")
	_check(_scene._player_unit_at_cell(Vector2i(2, 0)) == bA
		and _scene._player_unit_at_cell(Vector2i(0, 1)) == uD and _scene._board_population() == 4,
		"bench-bench swap: board unchanged")

	# 此时棋盘：uB(0,0) / uA(1,0) / bA(2,0) / uD(0,1)；备战席 slot0=uC, slot1=bB
	# ---------------- 目标是敌人占的格子：不能放，维持红色 ----------------
	var snap_u: Array = (_scene._units as Array).duplicate()
	var snap_bench: Array = run.bench.duplicate()
	var bench0_before := JSON.stringify(_state(uC))
	_drag(_bench_pos(0), _cell_pos(Vector2i(3, 1)))
	_check(run.bench[0] == snap_bench[0] and _state_eq(uC, bench0_before)
		and _scene._player_unit_at_cell(Vector2i(3, 1)) == null
		and (_scene._units as Array).size() == snap_u.size() and _aligned(),
		"enemy cell: bench unit drop rejected (no change)")
	_drag(_unit_screen(bA), _cell_pos(Vector2i(3, 1)))
	_check(_scene._player_unit_at_cell(Vector2i(2, 0)) == bA and _aligned()
		and (_scene._units as Array).size() == snap_u.size(),
		"enemy cell: board unit drop rejected (stays at own cell)")

	# ---------------- 交换后能正常开战并打完一场 ----------------
	var pre_board: Array = []
	for u: BattleUnit in _scene._units:
		if u.side == 0 and not u.summoned:
			pre_board.append({
				"id": u.id, "x": u.x, "y": u.y, "star": u.star,
				"equips": Array(u.equips), "perm_hp": u.perm_hp, "perm_hp_relic": u.perm_hp_relic,
				"hp": u.max_hp, "atk": u.atk, "def": u.defense,
			})
	_check(pre_board.size() == 4, "battle: 4 player units ready before start")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(run.is_battle(), "battle: enters BATTLE phase after swaps")
	var snap_by_id: Dictionary = {}
	for raw: Variant in run.board:
		if raw is Dictionary:
			var s: Dictionary = raw
			snap_by_id[str(s.get("id", ""))] = s
	var snap_ok := snap_by_id.size() == 4
	for item: Dictionary in pre_board:
		var s: Dictionary = snap_by_id.get(str(item["id"]), {})
		if s.is_empty() or int(s.get("x", -1)) != int(item["x"]) or int(s.get("y", -1)) != int(item["y"]) \
				or int(s.get("star", 0)) != int(item["star"]) or int(s.get("perm_hp", -1)) != int(item["perm_hp"]) \
				or int(s.get("perm_hp_relic", -1)) != int(item["perm_hp_relic"]) \
				or (s.get("equips", []) as Array) != (item["equips"] as Array):
			snap_ok = false
	_check(snap_ok, "battle: start snapshot keeps swapped cells/star/equips/perm_hp/perm_hp_relic")
	var a_snap: Dictionary = snap_by_id.get("CH_001", {})
	var b_snap: Dictionary = snap_by_id.get("CH_005", {})
	_check(int(a_snap.get("x", -1)) == 1 and int(a_snap.get("y", -1)) == 0
		and int(b_snap.get("x", -1)) == 0 and int(b_snap.get("y", -1)) == 0,
		"battle: snapshot positions reflect board-board swap (uA 1,0 / uB 0,0)")
	var guard := 0
	var align_ok := true
	while run.is_battle() and guard < 2000:
		_scene._on_tick()
		if (_scene._units as Array).size() != (_scene._views as Array).size() \
				or (_scene.sim.units as Array).size() != (_scene._units as Array).size():
			align_ok = false
		guard += 1
	_check(guard < 2000 and not run.is_battle() and run.is_settle(),
		"battle: swapped lineup fights to settle (ticks=%d)" % guard)
	_check(align_ok and _aligned(), "battle: _units/_views/sim.units aligned every tick")
	var post_ok: bool = (run.board as Array).size() == 4
	var post_by_id: Dictionary = {}
	for raw: Variant in run.board:
		if raw is Dictionary:
			post_by_id[str((raw as Dictionary).get("id", ""))] = raw
	for item: Dictionary in pre_board:
		var s: Dictionary = post_by_id.get(str(item["id"]), {})
		if s.is_empty() or int(s.get("x", -1)) != int(item["x"]) or int(s.get("y", -1)) != int(item["y"]) \
				or int(s.get("star", 0)) != int(item["star"]) or int(s.get("perm_hp", -1)) != int(item["perm_hp"]) \
				or int(s.get("perm_hp_relic", -1)) != int(item["perm_hp_relic"]) \
				or (s.get("equips", []) as Array) != (item["equips"] as Array):
			post_ok = false
	_check(post_ok, "battle: post-battle snapshot keeps swapped cells and unit data")

	print("drag swap: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
