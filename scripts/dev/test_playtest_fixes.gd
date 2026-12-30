# -*- coding: utf-8 -*-
## 试玩反馈修复测试：传说不限件数、单位面板、14 种转职真的生效、开战预览、备战席满时买牌直接升星、刺客跳跃。
## godot --headless --path . -s res://scripts/dev/test_playtest_fixes.gd
extends SceneTree

const KNIGHT := "CH_001"
const MAGE := "CH_003"
const RANGER := "CH_002"
const SMITH := "CH_015"
const HYDRA := "ENC_CELLAR_HYDRA"

## [转职, 羁绊, 一起上阵的天生成员, 带转职的人]：两个人刚好够第一档。
const TRANSFORMS := [
	["EQP_031", "恶魔", "CH_041", "CH_003"],
	["EQP_032", "术士", "CH_016", "CH_002"],
	["EQP_034", "兽人", "CH_009", "CH_001"],
	["EQP_040", "守卫", "CH_017", "CH_015"],
	["EQP_042", "亡灵", "CH_010", "CH_001"],
	["EQP_043", "人族", "CH_001", "CH_015"],
	["EQP_053", "刺客", "CH_046", "CH_039"],
	["EQP_054", "野兽", "CH_044", "CH_001"],
	["EQP_059", "法师", "CH_047", "CH_030"],
	["EQP_064", "游侠", "CH_051", "CH_020"],
	["EQP_065", "精灵", "CH_050", "CH_040"],
	["EQP_073", "矮人", "CH_047", "CH_001"],
	["EQP_074", "战士", "CH_013", "CH_044"],
	["EQP_075", "重甲", "CH_018", "CH_001"],
]

var _pass := 0
var _fail := 0
var b: Node
var _run: RunState


func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label, "  ", detail)


func _initialize() -> void:
	b = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	b.run_flow = true
	b.debug_run_seed = "12345"
	root.add_child(b)
	await process_frame
	_run = b._run
	_test_legends()
	_test_transforms()
	_test_solo_transform()
	_test_preview()
	_test_unit_panel()
	_test_full_bench_buy()
	_test_full_bench_drag()
	_test_full_bench_in_battle()
	_test_jump_rules()
	_test_jump_scene()
	b.queue_free()
	await process_frame
	print("playtest_fixes: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# 小工具
# ---------------------------------------------------------------------------

## 进一场普通战斗的准备阶段，场上和备战席都清空。
func _prepare(encounter: String = "ENC_CELLAR_D3", level: int = 9) -> void:
	b._tick_timer.stop()
	_run.start_flow(12345)
	_run.level = level
	_run.gold = 5000
	_run.init_card_pool(b._shop_pool)
	b._roll_shop(true)
	b._player_board.clear()
	b._has_board_snapshot = false
	_run.route_options.assign([{"type": "boss" if encounter == HYDRA else "battle", "tier": "normal",
		"encounter": encounter, "power": 1.0, "reward_gold": 0}])
	_run.route_pick = -1
	_run.phase = RunState.Phase.CHOOSE
	b._start()
	b._on_route_chosen(0)
	for u: BattleUnit in b._side_units(0):
		b._remove_board_unit(u)
	for i in _run.bench.size():
		_run.bench[i] = null
	_run.inventory.clear()


func _stock(id: String, slot: int = 0) -> void:
	for c: Dictionary in b._shop_pool:
		if str(c["id"]) == id:
			_run.shop[slot] = c.duplicate(true)
			_run.shop[slot]["sold"] = false
			return


func _put(id: String, cell: Vector2i) -> BattleUnit:
	_stock(id)
	b._buy_card_to_board(0, cell)
	for u: BattleUnit in b._units:
		if u.side == 0 and Vector2i(u.x, u.y) == cell:
			return u
	return null


func _bench_put(id: String, slot: int) -> BattleUnit:
	_stock(id)
	b._buy_card_to_slot(0, slot)
	return (_run.bench[slot] as Dictionary)["unit"]


## 和玩家一样把背包里的装备拖到人身上。
func _wear(u: BattleUnit, eqp_id: String) -> void:
	_run.inventory.append(eqp_id)
	b._begin_equip_drag(eqp_id, Vector2.ZERO)
	b._equip_drag_active = true
	b._on_equip_drag_release(b._unit_draw_foot(u) - Vector2(0, 16))


func _rule(kind: Variant) -> BattleRule:
	for r: BattleRule in b.sim.rules:
		if is_instance_of(r, kind):
			return r
	return null


## 开战会按快照重建整个战场，之前拿到的单位都作废；返回同一格上新的那个。
func _start_battle(u: BattleUnit = null) -> BattleUnit:
	var cell := Vector2i(u.x, u.y) if u != null else Vector2i(-1, -1)
	b._on_start_battle()
	b._tick_timer.stop()
	for x: BattleUnit in b._units:
		if x.side == 0 and Vector2i(x.x, x.y) == cell:
			return x
	return null


## 敌人不还手、打不死，专门看我方的效果。
func _make_dummies() -> void:
	for u: BattleUnit in b._side_units(1):
		u.max_hp = 100000
		u.hp = u.max_hp
		u.atk = 0


func _board_star(id: String, star: int) -> int:
	return b._units.filter(func(u: BattleUnit) -> bool: return u.side == 0 and u.id == id and u.star == star).size()


func _bench_count() -> int:
	return _run.bench.filter(func(e: Variant) -> bool: return e != null).size()


func _fill_bench(ids: Array) -> void:
	for i in _run.bench.size():
		_bench_put(str(ids[i]), i)


func _left_click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = down
		ev.position = pos
		b._unhandled_input(ev)


# ---------------------------------------------------------------------------
# 1. 传说不限件数
# ---------------------------------------------------------------------------

func _test_legends() -> void:
	_prepare()
	var mage := _put(MAGE, Vector2i(1, 1))
	_put("CH_047", Vector2i(1, 2))
	for i in 3:
		_wear(mage, "EQP_057")
	_check(mage.equips == ["EQP_057", "EQP_057", "EQP_057"], "legend: 3 same-name legends on one unit", str(mage.equips))
	b._snapshot_player_board()
	_check(b._player_board.any(func(s: Dictionary) -> bool: return (s["equips"] as Array).size() == 3), "legend: saved with the board")
	mage = _start_battle(mage)
	_make_dummies()
	var longest := 0
	for i in 300:
		var before := mage.cast_seq
		b._on_tick()
		longest = maxi(longest, mage.cast_seq - before)
	_check(b.sim.tick == 300 and longest <= 4, "legend: 3 echoes keep casting without a runaway chain", "tick %d chain %d" % [b.sim.tick, longest])
	# 任意两种、三种传说混着带，都能正常打完。
	var legends: Array = RuleData.table("equipment").filter(func(r: Dictionary) -> bool:
		return str(r.get("rarity", "")) == "传说").map(func(r: Dictionary) -> String: return str(r["id"]))
	var bad: Array[String] = []
	for i in legends.size():
		_prepare()
		var u := _put(SMITH, Vector2i(3, 1))
		_put("CH_006", Vector2i(3, 2))
		for k in 3:
			_wear(u, legends[(i + k * (1 + i % 3)) % legends.size()])
		if u.equips.is_empty():
			bad.append(legends[i])
			continue
		_start_battle()
		for t in BattleSim.MAX_TICKS + 5:
			if not _run.is_battle():
				break
			b._on_tick()
		if _run.is_battle():
			bad.append("%s hangs" % legends[i])
	_check(bad.is_empty(), "legend: every mix of 3 legends finishes a battle", str(bad))
	_prepare()
	var guard := _put(KNIGHT, Vector2i(1, 1))
	_check(_run.can_equip(guard, "EQP_040", b._units) != "", "legend: a transform for a trait he has is still refused")
	_wear(guard, "EQP_034")
	_run.inventory.append("EQP_034")
	_check(_run.can_equip(guard, "EQP_034", b._units) != "", "legend: the same transform twice is still refused")
	_wear(guard, "EQP_042")
	_check(guard.equips == ["EQP_034", "EQP_042"], "legend: two different transforms on one unit")


# ---------------------------------------------------------------------------
# 4. 14 种转职在真场景里生效
# ---------------------------------------------------------------------------

## 走一遍“上阵 → 拖装备 → 开战”，量带转职那个人的变化；wear=false 是没带转职的对照。
func _transform_run(t: Array, wear: bool) -> Dictionary:
	_prepare()
	_put(str(t[2]), Vector2i(2, 1))
	var u := _put(str(t[3]), Vector2i(2, 2))
	if wear:
		_wear(u, str(t[0]))
	var base: Dictionary = b._raw_stats(u)
	var regen := u.mana_regen
	var guess: Dictionary = b._unit_stats(u)
	u = _start_battle(u)
	var now: Dictionary = b._raw_stats(u)
	var out := {"worn": u.equips.has(str(t[0])), "preview": true, "regen": u.mana_regen - regen,
		"revives": u.revives_left}
	for key: String in base:
		out[key] = now[key] - base[key]
		if not is_equal_approx(guess[key][0] + guess[key][1], now[key]):
			out["preview"] = false
	out["hp_pct"] = 100.0 * (now["hp"] - base["hp"]) / base["hp"]
	out["atk_pct"] = 100.0 * (now["atk"] - base["atk"]) / base["atk"]
	_make_dummies()
	var foe: BattleUnit = b._side_units(1)[0]
	out["dodge"] = (_rule(ArrowRules) as ArrowRules).dodge_chance(b.sim, foe, u)
	var paid := [0]
	var sink: Callable = b.sim.event_sink
	b.sim.event_sink = func(ev: String, p: Dictionary) -> void:
		if ev == "on_pay_blood" and p.get("unit", null) == u:
			paid[0] += 1
		sink.call(ev, p)
	b._on_tick()
	out["air"] = u.airborne
	out["tokens"] = b._units.filter(func(x: BattleUnit) -> bool: return x.is_token and x.side == 0).size()
	# 天生的术士也在附诅咒，所以每拍都看一眼最后是谁附的。
	var curse := _rule(CurseRules) as CurseRules
	out["cursed"] = false
	for i in 250:
		b._on_tick()
		out["cursed"] = out["cursed"] or b._side_units(1).any(func(x: BattleUnit) -> bool: return curse.get_last_applier(x) == u)
	out["paid"] = paid[0]
	out["arrows"] = (_rule(ArrowRules) as ArrowRules).is_ranger(u)
	return out


func _transform_works(name: String, r: Dictionary) -> bool:
	match name:
		"恶魔":
			return r["paid"] > 0
		"术士":
			return r["cursed"]
		"兽人":
			return r["hp_pct"] >= 24.0 and r["atk_pct"] >= 14.0 and r["tokens"] >= 2
		"守卫":
			return r["hp_pct"] >= 24.0
		"亡灵":
			return r["revives"] >= 1
		"人族":
			return r["hp"] >= 15 and r["atk"] >= 2
		"刺客":
			return r["atk_pct"] >= 24.0 and r["crit"] >= 25 and r["air"]
		"野兽":
			return r["hp_pct"] >= 24.0 and r["atk_pct"] >= 14.0
		"法师":
			return r["regen"] >= 0.49
		"游侠":
			return r["atk_pct"] >= 17.0 and r["arrows"]
		"精灵":
			return r["dodge"] >= 0.099
		"矮人":
			return r["hp_pct"] >= 9.0 and r["def"] >= 2
		"战士":
			return r["atk_pct"] >= 24.0
		"重甲":
			return r["def"] >= 4
	return false


func _test_transforms() -> void:
	for t: Array in TRANSFORMS:
		var worn := _transform_run(t, true)
		var bare := _transform_run(t, false)
		_check(worn["worn"] and _transform_works(str(t[1]), worn), "transform %s: 2 members, the carrier gets the bonus" % t[1], str(worn))
		_check(not _transform_works(str(t[1]), bare), "transform %s: nothing without it" % t[1], str(bare))
		_check(worn["preview"], "transform %s: the prepare preview equals the real start" % t[1])
	var listed := RuleData.table("equipment").filter(func(r: Dictionary) -> bool: return str(r.get("grant_trait", "")) != "").size()
	_check(listed == TRANSFORMS.size(), "transform: all %d are covered" % listed)


## 只有 1 名守卫时没有加成是正常规则。
func _test_solo_transform() -> void:
	_prepare()
	var u := _put(SMITH, Vector2i(2, 2))
	_wear(u, "EQP_040")
	b._open_info(u)
	_check(b._info_panel._traits.any(func(x: Dictionary) -> bool: return x["text"] == "守卫 1/2" and x["granted"]),
		"solo guard transform: panel says 1/2", str(b._info_panel._traits))
	# 转职原型自带的生命照给，羁绊那 25% 没有。
	var item_hp: int = b._unit_stats(u)["hp"][1]
	_check(item_hp < roundi(u.max_hp * 0.25), "solo guard transform: only the item itself, no synergy bonus", str(item_hp))
	_put("CH_017", Vector2i(2, 1))
	b._refresh_info()
	_check(b._info_panel._traits.any(func(x: Dictionary) -> bool: return x["text"] == "守卫 2/4"), "second guard: panel follows",
		str(b._info_panel._traits))
	_check(b._unit_stats(u)["hp"][1] >= item_hp + roundi(u.max_hp * 0.25), "second guard: preview +25% hp", str([item_hp, b._unit_stats(u)["hp"]]))
	b._close_info()


# ---------------------------------------------------------------------------
# 4. 开战预览不碰真东西
# ---------------------------------------------------------------------------

func _test_preview() -> void:
	_prepare()
	var guard := _put("CH_017", Vector2i(2, 1))
	var u := _put(SMITH, Vector2i(2, 2))
	var before := JSON.stringify(_run.to_dict())
	var units_before: Array = b._units.map(func(x: BattleUnit) -> Dictionary: return x.to_dict())
	var rng: int = b.sim.rng.state
	var runs: int = b.preview_runs
	b._unit_stats(u)
	for i in 20:
		b._unit_stats(guard)
	_check(b.preview_runs == runs + 1, "preview: one simulation for many reads", str(b.preview_runs - runs))
	_check(JSON.stringify(_run.to_dict()) == before and b.sim.rng.state == rng \
		and b._units.map(func(x: BattleUnit) -> Dictionary: return x.to_dict()) == units_before,
		"preview: units, run and random numbers are untouched")
	_wear(u, "EQP_040")
	b._unit_stats(u)
	_check(b.preview_runs == runs + 2, "preview: a new item makes it run again")
	u.x = 1
	b._unit_stats(u)
	_check(b.preview_runs == runs + 3, "preview: moving makes it run again")
	# 有预览和没有预览的同一场，打出来一模一样。
	var results: Array = []
	for look: bool in [false, true]:
		_prepare()
		_put("CH_017", Vector2i(3, 1))
		var x := _put(SMITH, Vector2i(3, 2))
		_wear(x, "EQP_040")
		if look:
			b._unit_stats(x)
		_start_battle()
		for i in 120:
			if _run.is_battle():
				b._on_tick()
		results.append(b._units.map(func(v: BattleUnit) -> Array: return [v.id, v.hp, v.x, v.y, v.damage_dealt]))
	_check(results[0] == results[1], "preview: the battle plays out the same")


# ---------------------------------------------------------------------------
# 3. 单位面板
# ---------------------------------------------------------------------------

func _panel_fits(label: String) -> void:
	var r: Rect2 = b._info_panel.get_global_rect()
	_check(Rect2(0, 0, 960, 540).encloses(r), "panel fits the screen: " + label, str(r))


func _test_unit_panel() -> void:
	_prepare(HYDRA)
	var u := _put(SMITH, Vector2i(1, 1))
	_wear(u, "EQP_040")
	_left_click(b._unit_draw_foot(u) - Vector2(0, 16), MOUSE_BUTTON_RIGHT)
	var panel: Node2D = b._info_panel
	_check(panel.visible and b._info_unit == u and panel.position.x > 480.0, "panel: a unit on the left opens it on the right")
	_panel_fits("ally")
	_left_click((b._info_equip_rects[0]["rect"] as Rect2).get_center())
	_check(u.equips.is_empty() and _run.inventory == ["EQP_040"] and panel.visible, "panel: clicking an item takes it off")
	_left_click(panel.close_rect().get_center())
	_check(not panel.visible and b._info_unit == null, "panel: the cross closes it")
	var boss: BattleUnit = b._stage_boss()
	b._open_info(boss)
	_check(panel.position.x < 480.0 and panel._skills.size() == 2 and panel.meta_text() == RunFlowText.ENEMY_KIND % "菌沼",
		"panel: the boss opens on the left with both skills")
	_panel_fits("hydra")
	_left_click(Vector2(700, 60))
	_check(not panel.visible, "panel: a click outside closes it")
	var sub := _bench_put(MAGE, 0)
	_left_click(b._bench_foot(0) - Vector2(0, 16), MOUSE_BUTTON_RIGHT)
	_check(panel.visible and b._info_unit == sub, "panel: right click works on the bench")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	b._unhandled_input(esc)
	_check(not panel.visible and not b._pause_menu.is_open(), "panel: Esc closes it first")
	# 所有角色和怪物都放得下。
	var over: Array[String] = []
	for id: String in RuleData.index("characters").keys() + RuleData.index("monsters").keys():
		var row: Dictionary = RuleData.index("characters").get(id, RuleData.index("monsters").get(id, {}))
		var x := BattleUnit.from_row(row, 1 if id.begins_with("MON_") else 0, 0, 0)
		x.equips.assign(["EQP_031", "EQP_034", "EQP_042"])
		b._open_info(x)
		if not Rect2(0, 0, 960, 540).encloses(panel.get_global_rect()):
			over.append(id)
	_check(over.is_empty(), "panel: every character and monster fits", str(over))
	b._close_info()


# ---------------------------------------------------------------------------
# 5. 备战席满时凑三张
# ---------------------------------------------------------------------------

const FILLER := ["CH_002", "CH_004", "CH_005", "CH_007", "CH_008", "CH_009", "CH_010", "CH_011", "CH_012"]


func _test_full_bench_buy() -> void:
	_prepare()
	var keep := _put(KNIGHT, Vector2i(1, 1))
	_wear(keep, "EQP_001")
	var ids := FILLER.slice(0, _run.bench.size())
	ids[2] = KNIGHT
	_fill_bench(ids)
	var spare: BattleUnit = _run.bench[2]["unit"]
	spare.equips.append("EQP_002")
	_stock(KNIGHT)
	var gold := _run.gold
	var pool := int(_run.card_pool.get(KNIGHT, -1))
	b._buy_card_to_bench(0)
	_check(keep.star == 2 and b._units.has(keep) and _board_star(KNIGHT, 2) == 1, "full bench: the board copy becomes 2 stars")
	_check(keep.equips == ["EQP_001", "EQP_002"], "full bench: items are merged", str(keep.equips))
	_check(_run.gold == gold - 10 and bool(_run.shop[0]["sold"]), "full bench: gold is paid and the card is gone")
	_check(_run.bench[2] == null and _bench_count() == _run.bench.size() - 1, "full bench: the spare left its slot")
	_check(int(_run.card_pool.get(KNIGHT, -1)) == pool, "full bench: the pool is not touched by merging")
	var saved := RunState.new()
	b._snapshot_player_board()
	saved.from_dict(JSON.parse_string(JSON.stringify(_run.to_dict())))
	_check(saved.board.any(func(s: Dictionary) -> bool: return str(s["id"]) == KNIGHT and int(s["star"]) == 2)
		and saved.gold == _run.gold and saved.bench[2] == null, "full bench: save and load keep the result")
	# 1 → 2 → 3 连升
	_prepare()
	for x in 2:
		_put(KNIGHT, Vector2i(x, 1)).star = 2
	_put(KNIGHT, Vector2i(2, 1))
	ids = FILLER.slice(0, _run.bench.size())
	ids[0] = KNIGHT
	_fill_bench(ids)
	_stock(KNIGHT)
	b._buy_card_to_bench(0)
	_check(_board_star(KNIGHT, 3) == 1 and _board_star(KNIGHT, 2) == 0 and _board_star(KNIGHT, 1) == 0,
		"full bench: 1 to 2 to 3 stars in one buy")
	# 钱不够、凑不成
	_prepare()
	_put(KNIGHT, Vector2i(1, 1))
	_fill_bench(ids)
	_stock(KNIGHT)
	_run.gold = 5
	b._buy_card_to_bench(0)
	_check(_run.gold == 5 and _board_star(KNIGHT, 1) == 1 and _bench_count() == _run.bench.size() \
		and b._hint_text.contains("金币不足"), "full bench: not enough gold is still refused", b._hint_text)
	_run.gold = 100
	_stock(MAGE)
	b._buy_card_to_bench(0)
	_check(_run.gold == 100 and b._hint_text.contains("备战席已满"), "full bench: a card that completes nothing is refused")


func _drag_shop(to: Vector2) -> void:
	var from: Vector2 = b._shop_card_rect(0).get_center()
	for step: Array in [[from, true], [to, false]]:
		if not bool(step[1]):
			for p: Vector2 in [from + Vector2(0, -20), to]:
				var mv := InputEventMouseMotion.new()
				mv.position = p
				b._unhandled_input(mv)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = step[1]
		ev.position = step[0]
		b._unhandled_input(ev)


func _test_full_bench_drag() -> void:
	for where: String in ["bench", "board"]:
		_prepare("ENC_CELLAR_D3", 1)
		_put(KNIGHT, Vector2i(1, 1))
		while b._can_deploy_more():
			_put(SMITH, Vector2i(0, b._board_population() % 4))
		var ids := FILLER.slice(0, _run.bench.size())
		ids[1] = KNIGHT
		_fill_bench(ids)
		_stock(KNIGHT)
		var gold := _run.gold
		_drag_shop(b._bench_foot(4) - Vector2(0, 10) if where == "bench" else b._foot_at(Vector2i(3, 3), 1) - Vector2(0, 6))
		_check(_board_star(KNIGHT, 2) == 1 and _run.gold == gold - 10, "full bench: dragging the card to the %s merges too" % where,
			"gold %d hint %s" % [_run.gold, b._hint_text])
	_prepare("ENC_CELLAR_D3", 1)
	while b._can_deploy_more():
		_put(KNIGHT, Vector2i(1, b._board_population() % 4))
	_stock(MAGE)
	var gold_before := _run.gold
	_drag_shop(b._foot_at(Vector2i(3, 3), 1) - Vector2(0, 6))
	_check(_run.gold == gold_before, "full board: a card that completes nothing is still refused")


func _test_full_bench_in_battle() -> void:
	_prepare()
	_put(KNIGHT, Vector2i(1, 1))
	_put(KNIGHT, Vector2i(1, 2))
	var ids := FILLER.slice(0, _run.bench.size())
	ids[0] = SMITH
	ids[3] = SMITH
	_fill_bench(ids)
	_start_battle()
	_make_dummies()
	_stock(KNIGHT)
	var gold := _run.gold
	b._buy_card_to_bench(0)
	_check(_run.gold == gold and _board_star(KNIGHT, 1) == 2, "battle: copies on the board do not count")
	_stock(SMITH)
	b._buy_card_to_bench(0)
	var up: Array = _run.bench.filter(func(e: Variant) -> bool: return e != null and e["unit"].id == SMITH)
	_check(_run.gold == gold - 10 and up.size() == 1 and up[0]["unit"].star == 2,
		"battle: 2 copies on the bench complete a merge")


# ---------------------------------------------------------------------------
# 6. 刺客跳跃
# ---------------------------------------------------------------------------

func _unit(id: String, side: int, x: int, y: int, hp: int = 5000) -> BattleUnit:
	var u := BattleUnit.from_row(RuleData.index("characters")[id], side, x, y)
	u.max_hp = hp
	u.hp = hp
	return u


func _hunt_sim(units: Array, seed_val: int = 7) -> BattleSim:
	var sim := BattleSim.new(seed_val)
	sim.bounds = Rect2i(0, 0, 8, 4)
	sim.rules.append(HuntRules.new())
	for u: BattleUnit in units:
		sim.add_unit(u)
	sim.start_battle()
	return sim


func _test_jump_rules() -> void:
	var a := _unit("CH_046", 0, 0, 1)
	var a2 := _unit("CH_004", 0, 0, 2)
	var tank := _unit(KNIGHT, 0, 3, 1)
	var foe := _unit(KNIGHT, 1, 5, 1)
	var back := _unit(RANGER, 1, 7, 1)
	var sim := _hunt_sim([a, a2, tank, foe, back])
	var start := Vector2i(a.x, a.y)
	sim.step()
	_check(a.airborne and a2.airborne and Vector2i(a.x, a.y) != start, "jump: on the first beat both take off and hold the landing cell")
	_check(Vector2i(a.x, a.y) != Vector2i(a2.x, a2.y) and a.distance_to(back) == 1, "jump: landing cells differ, next to the back row")
	_check(not a.can_be_hit() and a.is_alive(), "jump: in the air he cannot be hit")
	var hp := a.hp
	sim.deal_damage(foe, a, 500)
	sim.deal_skill_damage(foe, a, 500)
	_check(a.hp == hp, "jump: damage does not reach him")
	var air := 0
	var acted := false
	while a.airborne and sim.tick < 20:
		air += 1
		acted = acted or a.attack_seq > 0 or a.cast_seq > 0 or a.move_seq > 0
		for f: BattleUnit in [foe, back]:
			acted = acted or (f.lock_target != null and f.lock_target.airborne)
		sim.step()
	_check(air == 5 and sim.tick == 6, "jump: 5 beats in the air", "air %d tick %d" % [air, sim.tick])
	_check(not acted and a.hp == hp, "jump: he does nothing and nobody locks on him")
	# 两边只剩空中的人：不报错、不提前结束。
	var p := _unit("CH_046", 0, 0, 0)
	var p2 := _unit("CH_004", 0, 0, 3)
	var q := _unit("CH_046", 1, 7, 0)
	var q2 := _unit("CH_004", 1, 7, 3)
	sim = _hunt_sim([p, p2, q, q2])
	sim.step()
	_check(p.airborne and q.airborne and not sim.is_over(), "jump: everyone in the air is not the end of the battle")
	for i in 400:
		if not sim.is_over():
			sim.step()
	_check(sim.is_over() or sim.tick >= 400, "jump: that battle goes on")
	# 后跳的先挑地上的敌人，不去找已经在空中的
	var late := _unit("CH_046", 1, 7, 0)
	var flying := _unit(KNIGHT, 0, 0, 0)
	var ground := _unit(RANGER, 0, 2, 3)
	sim = _hunt_sim([late, flying, ground])
	flying.airborne = true
	(sim.rules[0] as HuntRules)._dive(sim, late)
	_check(late.airborne and late.distance_to(ground) == 1, "jump: a later jumper goes for someone on the ground",
		str(Vector2i(late.x, late.y)))
	# 殉葬王冠随机点名时不会点到空中的
	var crown_ok := true
	for i in 20:
		var dead := _unit(KNIGHT, 0, 0, 0)
		dead.equips.append(EquipRules.CROWN_ID)
		var up := _unit(KNIGHT, 1, 5, 0)
		var down := _unit(KNIGHT, 1, 5, 2)
		sim = BattleSim.new(i)
		sim.bounds = Rect2i(0, 0, 8, 4)
		var gear := EquipRules.new()
		sim.rules.append(gear)
		for x: BattleUnit in [dead, up, down]:
			sim.add_unit(x)
		up.airborne = true
		gear.on_death(sim, dead, null)
		crown_ok = crown_ok and up.hp == up.max_hp and down.hp < down.max_hp
	_check(crown_ok, "jump: the burial crown never picks someone in the air")
	# 同种子同结果
	var logs: Array = []
	for i in 2:
		sim = _hunt_sim([_unit("CH_046", 0, 0, 1, 300), _unit("CH_004", 0, 0, 2, 300), _unit(KNIGHT, 1, 5, 1, 300), _unit(RANGER, 1, 7, 1, 300)], 99)
		while not sim.is_over() and sim.tick < 300:
			sim.step()
		logs.append([sim.tick, sim.units.map(func(u: BattleUnit) -> Array: return [u.hp, u.x, u.y])])
	_check(logs[0] == logs[1], "jump: the same seed gives the same battle")


func _test_jump_scene() -> void:
	_prepare()
	var a := _put("CH_046", Vector2i(0, 1))
	_put("CH_004", Vector2i(0, 2))
	_put(KNIGHT, Vector2i(3, 1))
	a = _start_battle(a)
	_make_dummies()
	var from: Vector2 = b._unit_ground_foot(a)
	b._on_tick()
	_check(a.airborne and b._jump_arc.has(a), "jump scene: the arc starts on the first beat")
	_check(b._unit_ground_foot(a).distance_to(from) < 2.0, "jump scene: he leaves from where he stood")
	(b._jump_arc[a] as Dictionary)["t"] = float(b._jump_arc[a]["dur"]) * 0.5
	_check(b._unit_draw_foot(a).y < b._unit_ground_foot(a).y - 10.0, "jump scene: he is up in the air half way")
	for i in 5:
		b._on_tick()
	_check(not a.airborne and not b._jump_arc.has(a) and not b._jump_dust.is_empty(), "jump scene: he lands with dust")
