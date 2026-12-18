# -*- coding: utf-8 -*-
## RunState / DragController 纯逻辑单测（不加载场景，便于快速回归与后续存档）。
## godot --headless --path . -s res://scripts/dev/test_run_state.gd
extends SceneTree

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _pool() -> Array:
	return [
		{"id": "CH_001", "tex": "knight", "name": "骑士", "cost": 1,
			"stats": {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0}},
		{"id": "CH_002", "tex": "ranger", "name": "游侠", "cost": 2,
			"stats": {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0}},
	]


func _initialize() -> void:
	var st := RunState.new()
	_check(st.bench.size() == RunState.BENCH_SLOTS, "bench has 9 slots")
	_check(st.gold == 50 and st.insurance == 3 and st.level == 1, "start values")
	_check(st.first_empty_bench() == 0, "first empty bench is 0")

	# 商店
	st.roll_shop(_pool())
	_check(st.shop.size() == RunState.SHOP_SLOTS, "shop has 5 slots")
	_check(not bool(st.shop[0].get("sold", true)), "new shop cards not sold")
	var card := st.shop_card(0)
	_check(String(card.get("id", "")) == "CH_001", "shop_card returns card")
	st.mark_sold(0)
	_check(st.shop_card(0).is_empty(), "sold card not buyable")
	_check(st.shop_card(-1).is_empty() and st.shop_card(99).is_empty(), "invalid index empty")

	# 商店锁定 / 刷新
	var first_id := String(st.shop[1]["id"])
	st.shop_locked = true
	st.reroll(_pool())
	_check(String(st.shop[1]["id"]) == first_id, "locked shop does not reroll")
	st.roll_shop(_pool(), true)
	_check(st.shop.size() == 5, "forced roll works when locked")
	st.shop_locked = false

	# 等级概率抽卡：100% 神话 / 缺失稀有度回落
	var wp := RunState.new()
	var wpool := [
		{"id": "C1", "rarity": "普通", "cost": 10},
		{"id": "G1", "rarity": "优秀", "cost": 20},
		{"id": "H1", "rarity": "英雄", "cost": 50},
		{"id": "M1", "rarity": "神话", "cost": 200},
	]
	wp.rng.seed = 7
	wp.roll_shop_weighted(wpool, [0, 0, 0, 0, 0, 100], true)
	var all_myth := true
	for c: Dictionary in wp.shop:
		if String(c.get("rarity", "")) != "神话":
			all_myth = false
	_check(all_myth, "weighted shop picks mythic at 100%")
	wp.roll_shop_weighted(wpool, [100, 0, 0, 0, 0, 0], true)
	var all_common := true
	for c: Dictionary in wp.shop:
		if String(c.get("rarity", "")) != "普通":
			all_common = false
	_check(all_common, "weighted shop picks common at 100%")
	var no_myth := RunState.new()
	no_myth.rng.seed = 7
	no_myth.roll_shop_weighted(wpool.slice(0, 3), [0, 0, 0, 0, 100, 0], true)
	var fallback_hero := true
	for c: Dictionary in no_myth.shop:
		if String(c.get("rarity", "")) != "英雄":
			fallback_hero = false
	_check(fallback_hero, "missing legend falls back to hero")

	# 经济
	_check(st.spend(20) and st.gold == 30, "spend deducts")
	_check(not st.spend(99999), "cannot overspend")
	st.gain(5)
	_check(st.gold == 35, "gain adds")

	# 等级 / 经验 / 人口
	var need := st.xp_to_next_level()
	_check(need == Economy.LEVEL_UP_COST[0], "xp to next uses economy table")
	_check(st.population_cap() == 4, "Lv1 starts with 4 population")
	st.add_exp(need)
	_check(st.level == 2 and st.exp == 0, "add_exp levels up")
	_check(st.population_cap() == 5, "population follows level (+3)")
	st.level = 6
	_check(st.population_cap() == 9 and st.xp_to_next_level() == -1, "base level cap 6 = 9 pop")
	st.level = 7
	_check(st.population_cap() == 10, "easter level 7 = 10 pop")
	st.level = 2
	st.exp = 0

	# 备战席
	var entry := st.new_bench_entry(_pool()[0])
	_check(entry["id"] == "CH_001" and entry["tex_key"] == "knight" and entry["cost"] == 1,
		"bench entry keeps id/tex/cost")
	_check(entry["unit"] != null and entry["unit"].id == "CH_001", "bench entry creates unit")
	var slot := st.place_first_empty(entry)
	_check(slot == 0, "place_first_empty returns slot")
	_check(st.bench_count() == 1, "bench_count")
	_check(st.bench_index_of(entry["unit"]) == 0, "bench_index_of")
	_check(st.take_bench(0) == entry and st.bench[0] == null, "take_bench clears slot")
	st.put_bench(0, entry)
	st.put_bench(1, st.new_bench_entry(_pool()[1]))
	st.swap_bench(0, 1)
	_check(String(st.bench[0]["id"]) == "CH_002", "swap_bench")

	# 回合 / 连胜 / 保险赔付
	st.record_round(true)
	st.record_round(true)
	_check(st.round_num == 3 and st.win_streak == 2 and st.loss_streak == 0,
		"record_round win streak")
	var gold_before := st.gold
	var comp := st.record_round(false)
	_check(st.win_streak == 0 and st.loss_streak == 1, "record_round loss streak")
	_check(st.insurance == 2 and comp == 500 and st.gold == gold_before + 500,
		"first insurance loss pays 500")
	_check(st.record_round(false) == 1000 and st.insurance == 1,
		"second insurance loss pays 1000")
	_check(st.record_round(false) == 2000 and st.insurance == 0,
		"third insurance loss pays 2000")
	_check(not st.is_defeated(), "0 insurance can still clear")
	_check(st.record_round(false) == 0 and st.is_defeated(),
		"fourth loss after 0 insurance defeats")

	# DragController：阈值 / 取消 / 结束
	var drag := DragController.new()
	drag.begin(DragController.Source.SHOP, 2, null, Vector2(10, 10))
	_check(drag.is_pressed() and not drag.is_dragging(), "drag begin is pending")
	_check(not drag.update(Vector2(12, 12)), "small move stays pending")
	_check(drag.update(Vector2(30, 10)), "threshold starts drag")
	_check(drag.is_dragging(), "drag active")
	_check(not drag.update(Vector2(50, 50)), "update during drag returns false")
	drag.cancel()
	_check(not drag.is_pressed() and not drag.is_dragging() and drag.source == DragController.Source.NONE,
		"cancel resets")
	drag.begin(DragController.Source.BOARD, -1, null, Vector2.ZERO)
	drag.update(Vector2(20, 0))
	drag.finish()
	_check(not drag.is_pressed(), "finish resets")

	print("run state: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
