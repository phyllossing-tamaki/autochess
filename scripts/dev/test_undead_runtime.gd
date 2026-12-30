# -*- coding: utf-8 -*-
## 亡者行军阶段二运行时集成测试（真实 battle_960 场景 + --bd=undead，连打 3 回合）。
## godot --headless --path . -s res://scripts/dev/test_undead_runtime.gd -- --bd=undead
extends SceneTree

var _pass := 0
var _fail := 0
var _frames := 0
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


func _click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	_mouse(pos, true, button)
	_mouse(pos, false, button)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	_motion(from + Vector2(12, 0))
	_motion(to)
	_mouse(to, false)


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


func _unit_screen(u: BattleUnit) -> Vector2:
	var i: int = (_scene._units as Array).find(u)
	if i < 0:
		return Vector2.ZERO
	var foot: Vector2 = _scene._view_foot(i)
	return foot - Vector2(0, 24)


func _equip_ids_of_unit(u: BattleUnit) -> Array[String]:
	var out: Array[String] = []
	for eq: String in u.equips:
		out.append(eq)
	return out


func _all_equips_sorted() -> Array[String]:
	var out: Array[String] = []
	for eq: String in _scene._run.inventory:
		out.append(eq)
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			for eq: String in u.equips:
				out.append(eq)
	for entry: Variant in _scene._run.bench:
		if entry is Dictionary:
			var bu: Variant = (entry as Dictionary).get("unit", null)
			if bu is BattleUnit:
				for eq: String in (bu as BattleUnit).equips:
					out.append(eq)
	out.sort()
	return out


func _equip_total() -> int:
	return _all_equips_sorted().size()


func _state_from_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: BattleUnit in _scene._units:
		if u.side != 0 or u.summoned:
			continue
		out.append({
			"id": u.id,
			"star": u.star,
			"x": u.x,
			"y": u.y,
			"equips": _equip_ids_of_unit(u),
			"stats": {
				"hp": u.max_hp, "atk": u.atk, "def": u.defense,
				"atk_speed": u.atk_speed, "range": u.attack_range,
				"mana": u.max_mana, "skill_id": u.skill_id, "footprint": u.footprint,
			},
		})
	return out


func _state_from_snapshots(snaps: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in snaps:
		if not (raw is Dictionary):
			continue
		var s: Dictionary = raw
		var eqs: Array[String] = []
		var raw_eq: Variant = s.get("equips", [])
		if raw_eq is Array:
			for eq: Variant in raw_eq:
				eqs.append(str(eq))
		var st: Dictionary = s.get("stats", {})
		out.append({
			"id": str(s.get("id", "")),
			"star": int(s.get("star", 1)),
			"x": int(s.get("x", 0)),
			"y": int(s.get("y", 0)),
			"equips": eqs,
			"stats": {
				"hp": int(st.get("hp", 1)), "atk": int(st.get("atk", 0)),
				"def": int(st.get("def", 0)), "atk_speed": float(st.get("atk_speed", 10.0)),
				"range": int(st.get("range", 1)), "mana": int(st.get("mana", 0)),
				"skill_id": str(st.get("skill_id", "")), "footprint": int(st.get("footprint", 1)),
			},
		})
	return out


func _same_state(a: Array, b: Array) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


func _views_aligned() -> bool:
	return (_scene._units as Array).size() == (_scene._views as Array).size()


func _no_summoned_board_or_snapshot() -> bool:
	for u: BattleUnit in _scene._units:
		if u.summoned:
			return false
	if (_scene.sim != null) and (_scene.sim.units as Array).size() != (_scene._units as Array).size():
		return false
	for raw: Variant in (_scene._run.board as Array):
		if raw is Dictionary and bool((raw as Dictionary).get("summoned", false)):
			return false
	return true


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("undead runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	# 保证即使单独运行（未带 --bd=undead）也能测到试玩入口
	if str(_scene._trial_bd) != "undead":
		_scene._trial_bd = "undead"
		_scene._foe_scale = float(_scene.DEFAULT_UNDEAD_FOE_SCALE)
		_scene._apply_trial_setup()
		_scene._run.init_card_pool(_scene._shop_pool)
		_scene._start()
		_scene._enter_prepare()
	var run: RunState = _scene._run
	_check(run.level == 7 and run.gold == 999 and run.abyss_cores == 1, "trial: Lv7 / 999 gold / 1 abyss core")
	var inv_counts := {}
	for eq: String in run.inventory:
		inv_counts[eq] = int(inv_counts.get(eq, 0)) + 1
	var inv_ok := true
	for eq: String in _scene.UNDEAD_TRIAL_EQUIPS:
		if int(inv_counts.get(eq, 0)) != 1:
			inv_ok = false
	for eq: String in _scene.BASIC_EQUIPS:
		if int(inv_counts.get(eq, 0)) != 2:
			inv_ok = false
	_check(inv_ok and int(inv_counts.get(GearRules.PROTO_ID, 0)) == 1
		and run.inventory.size() == 22,
		"trial inventory: each undead equip x1 + each basic x2 + 1 proto")
	var player_units: Array[BattleUnit] = []
	for u: BattleUnit in _scene._units:
		if u.side == 0:
			player_units.append(u)
	_check(player_units.size() == 7 and run.population_cap() == 10, "trial board: 7 undead units deployed at Lv7")
	_check(_views_aligned(), "initial _units and _views aligned")

	# ---------------- 回合 1 准备阶段操作：穿 / 卸 / 锻造 / 三合一 ----------------
	var total0 := _equip_total()
	var multiset0 := JSON.stringify(_all_equips_sorted())
	_check(total0 == 22, "initial equipment total = 22 (incl. proto)")
	var target: BattleUnit = _scene._player_unit_at_cell(Vector2i(1, 1))
	if target == null:
		for u: BattleUnit in _scene._units:
			if u.side == 0 and u.id == "CH_028":
				target = u
				break
	_check(target != null, "found CH_028 on board")
	if target == null:
		return
	# 1) 拖装备到棋盘单位 = 穿上
	var cell0: Rect2 = _scene._inventory_cell_rect(0)
	_drag(cell0.get_center(), _unit_screen(target))
	_check(target.equips.has("EQP_001") and run.inventory.count("EQP_001") == 1,
		"drag inventory equipment onto board unit equips it")
	_check(_equip_total() == total0, "equipment total conserved after equip")
	# 2) 右键单位打开信息面板，点击装备卸下
	_click(_unit_screen(target), MOUSE_BUTTON_RIGHT)
	_check(_scene._info_panel.visible and _scene._info_equip_rects.size() == 1,
		"right-click unit opens info panel listing equipment")
	if _scene._info_equip_rects.size() > 0:
		var er: Rect2 = _scene._info_equip_rects[0]["rect"]
		_click(er.get_center())
	_check(target.equips.is_empty() and run.inventory.count("EQP_001") == 2,
		"clicking equipment in info panel unequips it back to inventory")
	_check(_equip_total() == total0, "equipment total conserved after unequip")
	_scene._close_info()
	# 3) 右键装备栏基础装备打开锻造台；左键再放第 2 件；刷新 10 金；选中+确认锻出优质
	run.forge_cache["EQP_001+EQP_001"] = ["EQP_013", "EQP_020", "EQP_028"]
	_click(cell0.get_center(), MOUSE_BUTTON_RIGHT)
	_check(_scene._forge_open and _scene._forge_panel.material_ids()[0] == "EQP_001",
		"right-click inventory opens forge panel with EQP_001")
	_check(not ForgePanel960.PANEL_RECT.intersects(_scene.SHOP_RECT),
		"forge panel does not cover shop")
	_click(cell0.get_center())
	_check(_scene._forge_panel.material_ids() == ["EQP_001", "EQP_001"],
		"left-click inventory adds second EQP_001 material")
	var entries: Array[String] = _scene._forge_panel.candidate_ids()
	var entry_ids := {}
	for id: String in entries:
		entry_ids[id] = true
	_check(entries.size() == 3 and entry_ids.has("EQP_013") and entry_ids.has("EQP_020")
		and entry_ids.has("EQP_028"),
		"basic forge panel lists EQP_013/EQP_020/EQP_028 candidates")
	var g_before: int = run.gold
	_click(ForgePanel960.REFRESH_RECT.get_center())
	_check(run.gold == g_before - 10, "forge refresh costs 10 gold when pool >3")
	var opts_after: Array[String] = _scene._forge_panel.candidate_ids()
	_check(opts_after.size() == 3, "refresh keeps 3 candidates")
	var chosen: String = opts_after[0]
	var chosen_before: int = run.inventory.count(chosen)
	_click(_scene._forge_panel.candidate_rect(0).get_center())
	_check(run.gold == g_before - 10 and _scene._forge_panel.selected_id() == chosen,
		"clicking candidate only selects it")
	_click(ForgePanel960.CONFIRM_RECT.get_center())
	_check(run.inventory.count("EQP_001") == 0 and run.inventory.count(chosen) == chosen_before + 1
		and run.gold == g_before - 10 - Economy.GEAR_QUALITY_COST and _scene._forge_open
		and _scene._forge_panel.material_ids() == ["", ""],
		"confirm crafts quality (-40 gold), clears materials, panel stays open")
	_check(_equip_total() == total0 - 1, "quality forge consumes 2 -> 1 (net -1 item)")
	var total_after_forge := _equip_total()
	_key(KEY_ESCAPE)
	_check(not _scene._forge_open, "Esc closes forge panel")
	_click(cell0.get_center(), MOUSE_BUTTON_RIGHT)
	_check(_scene._forge_open, "forge panel reopens")
	_click(Vector2(900, 500))
	_check(not _scene._forge_open, "clicking blank area closes forge panel")
	# 4) 三合一：把两个 CH_010 放备战席并各穿装备，合成后装备并到保留者/溢出回背包，总数守恒
	var card: Dictionary = _scene._card_by_id["CH_010"]
	var e0 := run.new_bench_entry(card)
	var e1 := run.new_bench_entry(card)
	run.put_bench(0, e0)
	run.put_bench(1, e1)
	var d0: BattleUnit = e0["unit"]
	var d1: BattleUnit = e1["unit"]
	# 通过真实拖拽给备战席单位穿装备
	var row_cell1: Rect2 = _scene._inventory_cell_rect(1) # EQP_002
	var bench0_pos := Vector2(192 + 32, 384 + 32)
	var bench1_pos := Vector2(192 + 64 + 32, 384 + 32)
	_drag(row_cell1.get_center(), bench0_pos)
	_drag(row_cell1.get_center(), bench1_pos)
	_drag(_scene._inventory_cell_rect(2).get_center(), bench0_pos) # EQP_003
	_check(d0.equips.size() == 2 and d1.equips.size() == 1, "drag equipment onto bench units works")
	var board_ch010: BattleUnit = _scene._player_unit_at_cell(Vector2i(2, 0))
	_check(board_ch010 != null and board_ch010.id == "CH_010", "found board CH_010 for merge")
	var before_merge := JSON.stringify(_all_equips_sorted())
	_scene._try_merge_all()
	_check(run.bench[0] == null and run.bench[1] == null and board_ch010 != null and board_ch010.star == 2,
		"three-in-one merges board CH_010 with two bench copies")
	_check(board_ch010 != null and board_ch010.equips.size() == 3, "merged unit receives donor equips up to 3 slots")
	_check(JSON.stringify(_all_equips_sorted()) == before_merge and _equip_total() == total_after_forge,
		"equipment total/multiset conserved after three-in-one merge")
	_check(_views_aligned(), "_units and _views aligned after merge")

	# ---------------- 连打 3 回合：开战快照 / 结算 / 下一回合 ----------------
	var old_sim: BattleSim = null
	for round_i: int in 3:
		var pre_state := _state_from_units()
		var pre_json := JSON.stringify(pre_state)
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		_check(run.is_battle(), "round %d enters battle" % (round_i + 1))
		var start_snap := _state_from_snapshots(_scene._run.board)
		_check(JSON.stringify(start_snap) == pre_json, "round %d snapshot count/stats/pos/equips equal pre-battle" % (round_i + 1))
		_check(_scene._player_board.size() == start_snap.size(), "round %d _player_board snapshot equal" % (round_i + 1))
		_check(_no_summoned_board_or_snapshot(), "round %d no summoned in snapshot at battle start" % (round_i + 1))
		_check(not _scene.sim.rules.is_empty() and _scene.sim.resolver != null and _scene.sim.resolver == _scene._resolver,
			"round %d sim carries resolver + rules" % (round_i + 1))
		if old_sim != null:
			_check(_scene.sim != old_sim, "round %d uses fresh sim/rules instance" % (round_i + 1))
		# 确定性验证一次残影/魂火/复生恢复：
		if round_i == 0 and board_ch010 != null:
			_scene.sim.deal_damage(null, board_ch010, 999999)
			_scene._update_visuals()
			var idx: int = (_scene._units as Array).find(board_ch010)
			var view: Node2D = _scene._views[idx] if idx >= 0 and idx < (_scene._views as Array).size() else null
			var waiting_ok: bool = not board_ch010.is_alive() and _scene.sim.will_return(board_ch010)
			_check(waiting_ok and int(_scene.sim.ashes[0]) > 0, "death queues revive and grants soul fire")
			_check(view != null and view.visible and view.modulate.a < 0.9 and view.modulate.b > view.modulate.r,
				"waiting revive unit shows semi-transparent cold ghost in place")
		var guard := 0
		var align_ok := true
		var ghost_seen := false
		while run.is_battle() and guard < 1500:
			_scene._on_tick()
			if not _views_aligned():
				align_ok = false
			if (_scene.sim.units as Array).size() != (_scene._units as Array).size():
				align_ok = false
			if not ghost_seen:
				for i: int in (_scene._units as Array).size():
					var u: BattleUnit = _scene._units[i]
					if not u.is_alive() and _scene.sim.will_return(u) and i < (_scene._views as Array).size():
						var vv: Node2D = _scene._views[i]
						if vv != null and vv.visible and vv.modulate.a < 0.9:
							ghost_seen = true
							break
			guard += 1
		_check(guard < 1500 and not run.is_battle(), "round %d battle finishes" % (round_i + 1))
		_check(align_ok, "round %d _units/_views/sim.units aligned every tick incl. spawned babies" % (round_i + 1))
		_check(run.is_settle(), "round %d reaches settle" % (round_i + 1))
		_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json,
			"round %d snapshot unchanged after battle (no revive-halving/position pollution)" % (round_i + 1))
		_check(JSON.stringify(_state_from_snapshots(_scene._player_board)) == pre_json,
			"round %d _player_board snapshot unchanged after battle" % (round_i + 1))
		_check(_views_aligned() and _no_summoned_board_or_snapshot(),
			"round %d settle has no summoned left on board/views/snapshot" % (round_i + 1))
		if round_i == 0:
			_check(ghost_seen, "round 1 battle shows waiting-revive ghost in view")
		# 结算 → 下一回合准备
		old_sim = _scene.sim
		_scene._continue_after_settle()
		_check(run.is_prepare(), "round %d continue returns to prepare" % (round_i + 1))
		_check(_views_aligned(), "round %d prepare _units/_views aligned" % (round_i + 1))
		_check(_no_summoned_board_or_snapshot(), "round %d prepare has no leftover summoned units" % (round_i + 1))
		_check(_scene.sim.ashes[0] == 0 and _scene.sim.ashes[1] == 0, "round %d next prepare soul fire reset" % (round_i + 1))
		_check(JSON.stringify(_state_from_units()) == pre_json,
			"round %d restored board matches pre-battle state" % (round_i + 1))
		# 残影/状态清理：新单位全部正常可见、modulate 恢复
		var clean_view := true
		for v: Variant in _scene._views:
			if v is CanvasItem:
				var ci: CanvasItem = v
				if not ci.visible or ci.modulate.a < 0.99:
					clean_view = false
		_check(clean_view, "round %d no ghost/modulate leftovers in prepare" % (round_i + 1))
	# 重开一局后旧规则/幼体/魂火不残留
	var prev_sim: BattleSim = _scene.sim
	var prev_rule: BattleRule = prev_sim.rules[0] if not prev_sim.rules.is_empty() else null
	_scene._restart_run()
	_check(_scene.sim != prev_sim and (prev_rule == null or not _scene.sim.rules.has(prev_rule)),
		"restart creates fresh rules/sim (no old rule instance)")
	_check(_scene.sim.ashes[0] == 0 and _scene.sim.ashes[1] == 0, "restart clears soul fire")
	_check(_views_aligned() and _no_summoned_board_or_snapshot(), "restart leaves no babies/ghosts")
