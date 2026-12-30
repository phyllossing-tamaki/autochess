# -*- coding: utf-8 -*-
## 正式流程运行时：真场景 battle_960.tscn + run_flow + 固定种子，覆盖选路/对手/结局/存档/开关关闭/--bd。
## godot --headless --path . -s res://scripts/dev/test_run_flow_runtime.gd
extends SceneTree

const BIG_SEED := 4611686018427387905
const TEST_SEED := 12345

var _pass := 0
var _fail := 0
var _frames := 0
var _stage := 0
var _legacy: Node
var _scene: Node
var _probe := false
var _probe_root: Node


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "probe=main":
			_probe = true
			var packed := load("res://scenes/main.tscn") as PackedScene
			_probe_root = packed.instantiate()
			root.add_child(_probe_root)
			return
	var legacy_packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if legacy_packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_legacy = legacy_packed.instantiate()
	_legacy.pause_sim = true
	root.add_child(_legacy)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _enemy_count() -> int:
	var n := 0
	for u: BattleUnit in _scene._units:
		if u.side == 1:
			n += 1
	return n


func _fresh(seed_val: int, p_stage: int = 1, p_cell: int = 1) -> void:
	if _scene._run_end.is_open():
		_scene._run_end.close()
	_scene._run.start_flow(seed_val)
	if p_stage != 1 or p_cell != 1:
		_scene._run.stage = p_stage
		_scene._run.cell = p_cell
		_scene._run.enter_node()
	_scene._player_board.clear()
	_scene._has_board_snapshot = false
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._roll_shop(true)
	_scene._start()
	_scene._enter_prepare()
	if _scene._run.is_choosing():
		_scene._open_route_panel()


func _option_index(tier: String) -> int:
	for i in _scene._run.route_options.size():
		if str(_scene._run.route_options[i].get("tier", "")) == tier:
			return i
	return -1


func _choose_custom(option: Dictionary, seed_val: int = TEST_SEED) -> void:
	_fresh(seed_val)
	_scene._run.route_options.clear()
	_scene._run.route_options.append(option)
	_scene._run.route_pick = -1
	_scene._run.phase = RunState.Phase.CHOOSE
	_scene._on_route_chosen(0)


func _click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = pos
	_scene._unhandled_input(ev)
	var up := InputEventMouseButton.new()
	up.button_index = button
	up.pressed = false
	up.position = pos
	_scene._unhandled_input(up)


func _press_r() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_R
	ev.pressed = true
	_scene._unhandled_input(ev)


func _process(_delta: float) -> bool:
	if _probe:
		_frames += 1
		if _frames < 5:
			return false
		var battle := _find_battle(_probe_root)
		var menu := _find_menu(_probe_root)
		if battle != null:
			var n := 0
			for u: BattleUnit in battle._units:
				if u.side == 1:
					n += 1
			print("PROBE run_flow=%s phase=%d enemies=%d" % [
				str(battle._run.run_flow), int(battle._run.phase), n])
		else:
			var st := int(menu.status) if menu != null else -1
			print("PROBE menu=%s battle=%s status=%d" % [
				str(menu != null and menu.visible), str(battle != null), st])
		quit(0)
		return true
	_frames += 1
	if _stage == 0 and _frames >= 4:
		_check_legacy()
		_legacy.queue_free()
		_legacy = null
		var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
		_scene = packed.instantiate()
		_scene.run_flow = true
		_scene.debug_run_seed = str(TEST_SEED)
		_scene.pause_sim = true
		root.add_child(_scene)
		_stage = 1
		_frames = 0
	elif _stage == 1 and _frames >= 4:
		_run_flow_tests()
		_stage = 2
	elif _stage == 2:
		print("run flow: %d passed, %d failed" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
		return true
	return false


func _check_legacy() -> void:
	_check(not _legacy._run.run_flow, "legacy: run_flow off")
	_check(_legacy._run.phase == RunState.Phase.PREPARE, "legacy: starts in PREPARE")
	_check(_enemy_count_legacy() == 3, "legacy: 3 fixed monsters")
	_check(_legacy.sim.rng.seed == 12345, "legacy: sim seed 12345")
	_check(_legacy._hud._top_round_label() == "第 1 回合", "legacy: top bar 第 N 回合")
	_check(_legacy._hud._top_rect() == _legacy.TOP_RECT, "legacy: top rect unchanged")
	_check(not _legacy._route_panel.is_expanded() and not _legacy._run_end.is_open(), "legacy: no route/end panel")
	_check(_legacy._run.route_options.is_empty() and _legacy._run.run_seed == 0, "legacy: no flow state")
	var knight: BattleUnit = null
	for u: BattleUnit in _legacy._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
	_check(knight != null and knight.skill_id == "", "legacy: hardcoded knight keeps no skill")


func _enemy_count_legacy() -> int:
	var n := 0
	for u: BattleUnit in _legacy._units:
		if u.side == 1:
			n += 1
	return n


func _run_flow_tests() -> void:
	# 1) 开局 CHOOSE / 3 选项 / 无敌人 / 不能操作 / 选定不能改
	_fresh(TEST_SEED)
	_check(_scene._run.run_flow and _scene._run.phase == RunState.Phase.CHOOSE, "flow starts in CHOOSE")
	_check(_scene._run.is_choosing() and _scene._run.route_pick == -1, "CHOOSE helpers")
	_check(_scene._run.route_options.size() == 3, "3 route options")
	_check(_enemy_count() == 0, "CHOOSE board has no enemies")
	_check(_scene._route_panel.is_expanded(), "route panel opened in CHOOSE")
	var knight: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
	_check(knight != null and knight.skill_id == "SKL_009", "opening knight has SKL_009")

	var gold0: int = _scene._run.gold
	var shop0: Array = _scene._run.shop.duplicate(true)
	var bench0: int = _scene._run.bench_count()
	var lock0: bool = _scene._run.shop_locked
	_scene._on_start_battle()
	_check(_scene._run.phase == RunState.Phase.CHOOSE, "CHOOSE cannot start battle")
	_check(not _scene._buy_card_to_bench(0) and not _scene._buy_card_to_slot(0, 0), "CHOOSE cannot buy")
	_check(_scene._run.gold == gold0 and _scene._run.bench_count() == bench0, "CHOOSE buy leaves state")
	_scene._reroll_shop()
	_scene._buy_xp()
	_check(_scene._run.gold == gold0 and _scene._run.shop == shop0, "CHOOSE cannot refresh/xp")
	_click(_scene.SHOP_LOCK_BTN.get_center())
	_check(_scene._run.shop_locked == lock0, "CHOOSE cannot lock shop")
	_scene._open_forge(str(_scene._run.inventory[0]) if not _scene._run.inventory.is_empty() else "EQP_001")
	_check(not _scene._forge_open, "CHOOSE cannot open forge")
	_scene._begin_equip_drag(str(_scene._run.inventory[0]) if not _scene._run.inventory.is_empty() else "EQP_001", Vector2(20, 330))
	_check(_scene._equip_drag_id == "", "CHOOSE cannot drag equipment")
	# 正式流程没有“道具”页签；收起后可右键看信息
	var item_tab_center: Vector2 = _scene.INVENTORY_ITEM_TAB_RECT.get_center()
	_click(item_tab_center)
	_check(_scene._inventory_tab == 0, "run flow has no item tab")
	_click(_scene._route_panel.TOGGLE_RECT.get_center())
	_check(_scene._route_panel._collapsed, "看棋盘 collapses route panel")
	var k_idx: int = _scene._units.find(knight)
	var k_pos: Vector2 = _scene._view_foot(k_idx) + Vector2(0, -18)
	_click(k_pos, MOUSE_BUTTON_RIGHT)
	_check(_scene._info_panel.visible, "CHOOSE right click opens info after collapse")
	_scene._close_info()
	_click(_scene._route_panel.COLLAPSED_RECT.get_center())
	_check(_scene._route_panel.is_expanded(), "选择对手 button reopens panel")

	# 选路卡只有类型和痕迹，没有对手的任何东西
	_check(_scene._route_panel._cards.all(func(c: Dictionary) -> bool:
		return bool(c["quiet"]) or (not c.has("enc") and (c["foes"] as Array).is_empty()
			and (c["units"] as Array).is_empty() and str(c["trace"]) != "")), "fight cards show a trace, nothing about the foes")
	_check(_scene._route_panel._unit_at_mouse() == null, "fight cards have nothing to hover")

	# 点卡片选择（面板范围内点击生效，且不能改选）
	var c0: Vector2 = _scene._route_panel._card_rect(0).get_center()
	_click(c0)
	_check(_scene._run.phase == RunState.Phase.PREPARE and _scene._run.route_pick == 0, "card click picks option 0")
	_check(not _scene._run.choose_option(1), "cannot change pick after choosing")
	_scene._on_route_chosen(1)
	_check(_scene._run.route_pick == 0, "second choose ignored")
	_check(not _scene._route_panel.is_expanded(), "route panel closes after pick")

	# 2) 对手与 build_foes 一致 / 视图对齐 / 朝左 / 名字
	var opt: Dictionary = _scene._run.current_option()
	var expected: Array[BattleUnit] = RunRoute.build_foes(opt)
	var actual: Array[BattleUnit] = []
	for u: BattleUnit in _scene._units:
		if u.side == 1:
			actual.append(u)
	_check(actual.size() == expected.size() and actual.size() > 0, "foe count matches build_foes")
	var same_foes := actual.size() == expected.size()
	for i in mini(actual.size(), expected.size()):
		var a := actual[i]
		var e := expected[i]
		if a.id != e.id or a.star != e.star or a.max_hp != e.max_hp or a.hp != e.hp \
				or a.atk != e.atk or a.defense != e.defense or a.x != e.x or a.y != e.y \
				or a.skill_id != e.skill_id or a.footprint != e.footprint or a.attack_range != e.attack_range \
				or not is_equal_approx(a.atk_speed, e.atk_speed):
			same_foes = false
	_check(same_foes, "foe stats/positions equal build_foes")
	var right_half := true
	for u: BattleUnit in actual:
		if u.x < RunRoute.FRONT_COL or u.x > 7:
			right_half = false
	_check(right_half, "all foes stand in columns 4..7")
	_check(_scene.sim.units.size() == _scene._units.size() and _scene._views.size() == _scene._units.size(),
		"sim/_units/_views aligned")
	_check(_scene.sim.rng.seed == RunRoute.battle_seed(_scene._run.run_seed, _scene._run.battle_index),
		"sim seed uses RunRoute.battle_seed")
	var no_ch := true
	var flipped := true
	var foot_ok := true
	for i in _scene._units.size():
		var u: BattleUnit = _scene._units[i]
		if _scene._display_name(u).contains("CH_"):
			no_ch = false
		if u.side == 1:
			var v: Node2D = _scene._views[i]
			if not (v is Sprite2D) or not (v as Sprite2D).flip_h:
				flipped = false
		var vf: Vector2 = _scene._view_foot(i)
		var fp: Vector2 = _scene._foot_point(u)
		if absf(vf.x - fp.x) > 1.5 or absf(vf.y - fp.y) > 1.5:
			foot_ok = false
	_check(no_ch, "display names never show CH_ ids")
	_check(flipped, "enemy sprites face left")
	_check(foot_ok, "view foot matches logical foot (flipped sprites included)")

	# 3) 部署限制：只能放左边 4 列
	_scene._run.gold = 500
	_check(not _scene._cell_free_for(Vector2i(4, 0)), "run_flow blocks column 4+")
	_check(_scene._cell_free_for(Vector2i(0, 0)), "run_flow allows left half")
	var before_gold: int = _scene._run.gold
	_check(not _scene._buy_card_to_board(0, Vector2i(4, 1)), "click-buy right half rejected")
	_check(_scene._run.gold == before_gold, "rejected placement costs nothing")
	_check(_scene._hint_text.contains(RunFlowText.HINT_LEFT_HALF), "right half shows hint")
	var slot_entry: Dictionary = _scene._run.new_bench_entry(_scene._run.shop_card(0))
	_scene._run.put_bench(0, slot_entry)
	_check(not _scene._bench_to_board(0, Vector2i(5, 0)), "bench-to-board right half rejected")
	_check(_scene._hint_text.contains(RunFlowText.HINT_LEFT_HALF), "bench right half shows hint")

	# 4) 敌方羁绊（ally_all）：临时加一支 2 辅助队伍，验证 hp +35 与 source
	var encs: Array = RuleData.table("encounters")
	var test_enc := {
		"id": "ENC_TEST_SUPPORT", "name_zh": "测试辅助队", "theme": "测试",
		"pool": "s1_test", "adj": 1.0, "leader": 0,
		"units": [{"id": "CH_007", "star": 1}, {"id": "CH_023", "star": 1}, {"id": "CH_040", "star": 1}],
	}
	encs.append(test_enc)
	RuleData.index("encounters")["ENC_TEST_SUPPORT"] = test_enc
	_choose_custom({"type": "battle", "tier": "normal", "encounter": "ENC_TEST_SUPPORT", "power": 1.0, "reward_gold": 0})
	var hp_before: Array = []
	for u: BattleUnit in _scene._units:
		if u.side == 1:
			hp_before.append([u.id, u.max_hp, u.hp])
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var syn_ok := true
	var foes_after: Array = []
	for u: BattleUnit in _scene._units:
		if u.side == 1:
			foes_after.append(u)
	if foes_after.size() != hp_before.size():
		syn_ok = false
	else:
		for i in foes_after.size():
			var u2: BattleUnit = foes_after[i]
			if u2.id != str(hp_before[i][0]) or u2.max_hp != int(hp_before[i][1]) + 35 \
					or u2.hp != int(hp_before[i][2]) + 35:
				syn_ok = false
	_check(syn_ok, "enemy ally_all synergy adds +35 hp to all foes")
	var source_ok := false
	for m: Dictionary in _scene._resolver._mods:
		if str(m.get("source", "")) == "synergy:1:SYN_015":
			source_ok = true
	_check(source_ok, "enemy synergy source is synergy:1:<id>")
	encs.erase(test_enc)
	RuleData.index("encounters").erase("ENC_TEST_SUPPORT")

	# 5) 敌方骑士朝左 + 分裂幼体朝左 + 伤害累计到本体
	_choose_custom({"type": "battle", "tier": "normal", "encounter": "ENC_S1_C6", "power": 1.0, "reward_gold": 0})
	var enemy_knight: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.side == 1 and u.id == "CH_001":
			enemy_knight = u
	_check(enemy_knight != null, "圣堂分队 has enemy knight")
	if enemy_knight != null:
		var run_spr: AnimatedSprite2D = _scene._run_views.get(enemy_knight, null)
		_check(run_spr != null and run_spr.flip_h, "enemy knight run sprite faces left")
		_scene._open_info(enemy_knight)
		_check(_scene._info_panel.meta_text().begins_with("敌方 · ") and _scene._info_panel.meta_text().contains(" / "),
			"enemy character info shows 敌方 · 种族 / 职业")
		_scene._close_info()
		_check(_scene._hud._right_sub_text(enemy_knight).begins_with("敌方 · ")
			and _scene._hud._right_sub_text(enemy_knight).contains(" / "),
			"right panel enemy character shows 敌方 · 种族 / 职业")
	var child := BattleUnit.from_row(RuleData.index("characters").get("CH_038", {}), 1, 5, 0)
	child.id = "CH_038"
	child.summoned = true
	_scene.sim.add_unit(child)
	_scene._on_sim_event("on_spawn", {"unit": child, "parent": enemy_knight})
	var last_view: Node2D = _scene._views[_scene._views.size() - 1]
	_check(last_view is Sprite2D and (last_view as Sprite2D).flip_h, "enemy spawned larva faces left")
	_check(_scene._units.size() == _scene._views.size() and _scene._units.size() == _scene.sim.units.size(),
		"spawned larva keeps lists aligned")

	_fresh(TEST_SEED)
	var n_idx := _option_index(RunRoute.TIER_NORMAL)
	_scene._on_route_chosen(n_idx)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var my_knight: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.side == 0 and u.id == "CH_001":
			my_knight = u
	my_knight.damage_dealt = 40
	var my_child := BattleUnit.from_row(RuleData.index("characters").get("CH_038", {}), 0, 1, 0)
	my_child.id = "CH_038"
	my_child.summoned = true
	my_child.damage_dealt = 25
	_scene.sim.add_unit(my_child)
	_scene._on_sim_event("on_spawn", {"unit": my_child, "parent": my_knight})
	_scene._finish_battle(true)
	_check(int(_scene._run.damage_by_id.get("CH_001", 0)) == 65, "damage: larva counted to parent id")
	_check(int(_scene._run.damage_by_id.get("CH_038", 0)) == 0, "damage: larva not stored under its own id")

	# 6) 平时输一场：保险 -1，进下一格，回 CHOOSE
	_fresh(TEST_SEED)
	_scene._on_route_chosen(_option_index(RunRoute.TIER_NORMAL))
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(false)
	_check(_scene._run.phase == RunState.Phase.SETTLE and _scene._run.insurance == 2, "loss: insurance -1, SETTLE")
	_check(_scene._run.battles_lost == 1, "loss increments battles_lost")
	_check(_scene._result_text.contains("第 1/12 回合") and _scene._result_text.contains("失败"), "settle text round/name")
	_scene._continue_after_settle()
	_check(_scene._run.phase == RunState.Phase.CHOOSE and _scene._run.cell == 2, "loss advances to next cell CHOOSE")
	_check(_scene._run.insurance == 2 and _scene._run.route_options.size() == 3, "next cell keeps insurance/options")
	_check(_enemy_count() == 0 and _scene._route_panel.is_expanded(), "next CHOOSE has no foes, panel open")
	_check(_scene._hud._top_round_label() == "第 2/12 回合", "top bar shows 第 N/12 回合")

	# 7) 困难赢比普通赢正好多 50 金；困难输没有奖励（新局不再出困难，直接构造旧 hard 选项）
	var normal_opt := {
		"type": "battle", "tier": "normal", "encounter": "ENC_S1_A1",
		"power": 1.0, "reward_gold": 0,
	}
	var hard_opt := {
		"type": "battle", "tier": "hard", "encounter": "ENC_S1_A1",
		"power": 1.0, "reward_gold": 50,
	}
	var normal_win := _play_option(TEST_SEED, normal_opt, true)
	var hard_win := _play_option(TEST_SEED, hard_opt, true)
	_check(int(hard_win.get("reward_gold", 0)) == 50 and int(normal_win.get("reward_gold", 0)) == 0,
		"hard win carries 50 reward flag")
	_check(int(hard_win.get("gold_after", 0)) - int(normal_win.get("gold_after", 0)) == 50,
		"hard win gives exactly +50 gold")
	var normal_loss := _play_option(TEST_SEED, normal_opt, false)
	var hard_loss := _play_option(TEST_SEED, hard_opt, false)
	_check(int(hard_loss.get("reward_gold", 0)) == 0
		and int(hard_loss.get("gold_after", 0)) == int(normal_loss.get("gold_after", 0)),
		"hard loss has no reward gold")
	_check(_scene._result_text.contains("第 1/12 回合 · 失败"), "loss text header")

	# 困难赢结算文案含困难奖励
	_play_option(TEST_SEED, hard_opt, true)
	_check(_scene._result_text.contains("困难奖励 +50 金"), "hard settle text shows +50")
	_check(_scene._result_text.contains("第 1/12 回合 · 胜利"), "win settle text header")
	var timeout_text: String = _scene._settle_text({
		"round": 1, "win": false, "reward_gold": 0, "timeout": true,
		"base": 100, "interest": 0, "event": 0, "gold_before": 0, "gold_after": 100, "xp": 0,
	})
	_check(timeout_text.contains("超时：30 秒内没打完，按失败算"), "settle text timeout line")
	_check(not timeout_text.is_empty(), "timeout text non-empty")

	# 8) 三种结局 + 再来一局 + R 键只结局画面生效
	# 8a CLEARED
	_fresh(TEST_SEED, 1, 12)
	_check(_scene._run.route_options.size() == 1 and str(_scene._run.route_options[0]["type"]) == "boss", "cell 12 only boss")
	_scene._run.boss_id = "ENC_CELLAR_HYDRA"
	_scene._run.enter_node()
	_scene._on_route_chosen(0)
	var hydra: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.side == 1 and u.id == "MON_002":
			hydra = u
	_check(hydra != null, "boss spawns MON_002")
	if hydra != null:
		var hv: Node2D = _scene._views[_scene._units.find(hydra)]
		_check(hv is Sprite2D and (hv as Sprite2D).flip_h
			and (hv as Sprite2D).texture == _scene._foe_tex("MON_002"), "hydra uses its own art, facing left")
		_check(_scene._hud._right_sub_text(hydra) == RunFlowText.ENEMY_KIND % "菌沼", "boss right panel names its kind")
	var pre_seed: int = _scene._run.run_seed
	_press_r()
	_check(_scene._run.run_seed == pre_seed and _scene._run.phase == RunState.Phase.PREPARE, "R ignored outside end screen")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	_check(_scene._run.phase == RunState.Phase.SETTLE and not _scene._run_end.is_open(), "boss win settles before end screen")
	_check(not _scene._run.is_run_over(), "not over until continue")
	_scene._continue_after_settle()
	_check(_scene._run.phase == RunState.Phase.CLEARED and _scene._run.is_run_over(), "boss win -> CLEARED")
	_check(_scene._run_end.is_open() and _scene._run_end.title_text() == "任务完成", "CLEARED end screen title")
	_check(not _scene._route_panel.is_expanded(), "route panel closed on end screen")
	_click(_scene._run_end.button_rect().get_center())
	_check(_scene._run.run_seed != pre_seed and _scene._run.phase == RunState.Phase.CHOOSE,
		"再来一局 gives new seed & CHOOSE")
	_check(_scene._run.cell == 1 and _scene._run.stage == 1 and _scene._run.insurance == 3, "restart at cell 1 with 3 insurance")
	_check(_scene._run.route_options.size() == 3 and _enemy_count() == 0 and not _scene._run_end.is_open(),
		"restart: choices ready, no foes, end closed")
	_check(_scene._route_panel.is_expanded() and _scene._has_board_snapshot
		and _scene._run.board.size() == 1 and str(_scene._run.board[0].get("id", "")) == "CH_001",
		"restart: panel open, fresh snapshot saved")

	# 8b STAGE_END（未击败 Boss）
	_fresh(TEST_SEED, 1, 12)
	_scene._run.insurance = 2
	_scene._run.boss_id = "ENC_CELLAR_MATRON"
	_scene._run.enter_node()
	_scene._on_route_chosen(0)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(false)
	_check(_scene._run.insurance == 1 and _scene._run.phase == RunState.Phase.SETTLE, "boss loss settles, insurance -1")
	_scene._continue_after_settle()
	_check(_scene._run.phase == RunState.Phase.STAGE_END and _scene._run.is_run_over(), "boss loss -> STAGE_END")
	_check(_scene._run_end.is_open() and _scene._run_end.title_text() == "第 1 段结束", "STAGE_END title")
	_check(_scene._run_end.subtitle_text() == "未击败鼠群之母", "STAGE_END subtitle names boss")
	var stage_seed: int = _scene._run.run_seed
	_click(_scene._run_end.button_rect().get_center())
	_check(_scene._run.run_seed != stage_seed and _scene._run.phase == RunState.Phase.CHOOSE
		and _scene._run.insurance == 3 and _scene._run.cell == 1, "STAGE_END restart resets run")

	# 8c GAME_OVER：保险 0 还能打，再输才出局
	_fresh(TEST_SEED)
	_scene._run.insurance = 0
	_scene._on_route_chosen(_option_index(RunRoute.TIER_NORMAL))
	_scene._on_start_battle()
	_check(_scene._run.phase == RunState.Phase.BATTLE, "0 insurance can still start battle")
	_scene._tick_timer.stop()
	_scene._finish_battle(true)
	_check(_scene._run.phase == RunState.Phase.SETTLE and not _scene._run.is_game_over(), "0 insurance win still settles")
	_fresh(TEST_SEED, 1, 5)
	_scene._run.insurance = 0
	_scene._run.battles_lost = 3
	_scene._on_route_chosen(_option_index(RunRoute.TIER_NORMAL))
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(false)
	_check(_scene._run.is_game_over() and _scene._run.defeated and _scene._run.insurance == 0, "loss at 0 insurance -> GAME_OVER")
	_check(_scene._run.battles_lost == 4, "GAME_OVER counts 4th loss")
	_check(not _scene._run_end.is_open(), "GAME_OVER shows settle before end screen")
	_check(_scene._result_text.contains("保险耗尽"), "GAME_OVER settle text mentions 保险耗尽")
	_click(Vector2(480, 300))
	_check(_scene._run_end.is_open() and _scene._run_end.title_text() == "保险用尽", "click opens GAME_OVER end screen")
	var sub: String = _scene._run_end.subtitle_text()
	_check(sub.begins_with("倒在第 5/12 回合，输给 "), "GAME_OVER subtitle position/team")
	var gameover_seed: int = _scene._run.run_seed
	_press_r()
	_check(_scene._run.run_seed != gameover_seed and _scene._run.phase == RunState.Phase.CHOOSE
		and _scene._run.insurance == 3 and _scene._run.battles_lost == 0 and not _scene._run_end.is_open(),
		"R on end screen restarts fresh run")

	# 9) 存档往返（大于 2^53 的种子；缺字段旧存档）
	var st := RunState.new()
	st.run_flow = true
	st.run_seed = BIG_SEED
	st.stage = 1
	st.cell = 7
	st.battle_index = 5
	st.route_options = RunRoute.options(BIG_SEED, 1, 7, "野兽")
	st.route_pick = 2
	st.last_theme = "野兽"
	st.battles_lost = 2
	st.damage_by_id = {"CH_001": 123, "CH_011": 45}
	var d: Dictionary = st.to_dict()
	_check(int(d.get("version", 0)) == 2, "save version stays 2")
	_check(typeof(d["run_seed"]) == TYPE_STRING, "run_seed stored as string")
	var parsed: Variant = JSON.parse_string(JSON.stringify(d))
	var st2 := RunState.new()
	_check(st2.from_dict(parsed as Dictionary), "JSON roundtrip loads")
	_check(st2.run_flow and st2.run_seed == BIG_SEED, "seed survives JSON exactly")
	_check(st2.stage == 1 and st2.cell == 7 and st2.battle_index == 5 and st2.route_pick == 2, "flow ints survive")
	_check(st2.last_theme == "野兽" and st2.battles_lost == 2, "theme/losses survive")
	_check(st2.damage_by_id == st.damage_by_id, "damage_by_id survives")
	_check(typeof(st2.damage_by_id["CH_001"]) == TYPE_INT, "damage_by_id values are int")
	_check(st2.route_options.size() == st.route_options.size() and st2.route_options == st.route_options,
		"route options survive")
	var types_ok := true
	for o: Dictionary in st2.route_options:
		if typeof(o.get("reward_gold")) != TYPE_INT or typeof(o.get("power")) != TYPE_FLOAT:
			types_ok = false
	_check(types_ok, "route option reward_gold int / power float")
	var old := st.to_dict()
	for k: String in ["run_flow", "run_seed", "stage", "cell", "battle_index", "route_options",
			"route_pick", "last_theme", "battles_lost", "damage_by_id"]:
		old.erase(k)
	var st3 := RunState.new()
	_check(st3.from_dict(old), "old save without flow fields loads")
	_check(not st3.run_flow and st3.run_seed == 0 and st3.stage == 1 and st3.cell == 1
		and st3.battle_index == 0 and st3.route_options.is_empty() and st3.route_pick == -1
		and st3.last_theme == "" and st3.battles_lost == 0 and st3.damage_by_id.is_empty(),
		"old save gets default flow values")

	# 10) 子进程 --bd=oath（main.tscn）不进流程；不带 --bd 显示主菜单且没有战场节点
	RunSave.clear("user://test_run_flow_probe.json")
	var out_oath := _run_probe(["--bd=oath"])
	_check(out_oath.contains("PROBE run_flow=false phase=0 enemies=3"), "--bd=oath probe: legacy PREPARE 3 foes")
	var out_main := _run_probe(["--save-path=user://test_run_flow_probe.json"])
	_check(out_main.contains("PROBE menu=true battle=false"), "main.tscn without --bd: main menu, no battle node")
	RunSave.clear("user://test_run_flow_probe.json")


func _play_simple(seed_val: int, tier: String, win: bool) -> Dictionary:
	_fresh(seed_val)
	_scene._run.gold = 100
	_scene._on_route_chosen(_option_index(tier))
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(win)
	return _scene._run.last_settle.duplicate(true)


func _play_option(seed_val: int, option: Dictionary, win: bool) -> Dictionary:
	_fresh(seed_val)
	_scene._run.route_options.clear()
	_scene._run.route_options.append(option.duplicate(true))
	_scene._run.route_pick = -1
	_scene._run.phase = RunState.Phase.CHOOSE
	_scene._run.gold = 100
	_scene._on_route_chosen(0)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._finish_battle(win)
	return _scene._run.last_settle.duplicate(true)


func _find_battle(n: Node) -> Node:
	if n.has_method("_on_start_battle"):
		return n
	for c: Node in n.get_children():
		var r := _find_battle(c)
		if r != null:
			return r
	return null


func _find_menu(n: Node) -> Node:
	if n.has_method("is_confirm_open"):
		return n
	for c: Node in n.get_children():
		var r := _find_menu(c)
		if r != null:
			return r
	return null


func _run_probe(extra: Array) -> String:
	var exe := OS.get_executable_path()
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600", "-s", "res://scripts/dev/test_run_flow_runtime.gd", "--", "probe=main"])
	for e: Variant in extra:
		args.append(str(e))
	var output: Array = []
	var code := OS.execute(exe, args, output, true)
	var text := "\n".join(output)
	if not text.contains("PROBE "):
		text += "\n(code=%d)" % code
	return text
