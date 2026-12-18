# -*- coding: utf-8 -*-
## 牌池副本 + 出售退池 + 刷新归还未售卡 单测。
## godot --headless --path . -s res://scripts/dev/test_card_pool.gd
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
		{"id": "C1", "rarity": "普通", "cost": 10, "name": "C1"},
		{"id": "C2", "rarity": "普通", "cost": 10, "name": "C2"},
		{"id": "G1", "rarity": "优秀", "cost": 20, "name": "G1"},
		{"id": "H1", "rarity": "英雄", "cost": 50, "name": "H1"},
		{"id": "L1", "rarity": "传说", "cost": 100, "name": "L1"},
		{"id": "M1", "rarity": "神话", "cost": 200, "name": "M1"},
	]


func _sum_pool(st: RunState, ids: Array) -> int:
	var total := 0
	for id: String in ids:
		total += int(st.card_pool.get(id, 0))
	return total


func _initialize() -> void:
	_check(Economy.RARITY_COPIES == [20, 15, 12, 9, 9, 9], "rarity copies 20/15/12/9/9/9")
	_check(Economy.REFRESH_COST == 25, "refresh cost 25")
	_check(Economy.star_copies(1) == 1 and Economy.star_copies(2) == 3 and Economy.star_copies(3) == 9,
		"star copies 1/3/9")

	var pool := _pool()
	var st := RunState.new()
	st.init_card_pool(pool)
	_check(int(st.card_pool.get("C1", 0)) == 20 and int(st.card_pool.get("G1", 0)) == 15,
		"init copies by rarity")
	_check(int(st.card_pool.get("H1", 0)) == 9 and int(st.card_pool.get("L1", 0)) == 9 and int(st.card_pool.get("M1", 0)) == 9,
		"init high rarity copies")
	st.rng.seed = 11
	st.roll_shop_weighted(pool, [100, 0, 0, 0, 0, 0], true)
	_check(st.shop.size() == 5, "pool shop 5 slots")
	var all_common := true
	for c: Dictionary in st.shop:
		if String(c.get("rarity", "")) != "普通":
			all_common = false
	_check(all_common, "100% common picks common")
	_check(_sum_pool(st, ["C1", "C2"]) == 35, "shop roll removes 5 copies from pool")

	# 刷新：未售出 5 张先退回再扣 5 → 仍 35
	st.roll_shop_weighted(pool, [100, 0, 0, 0, 0, 0], true)
	_check(_sum_pool(st, ["C1", "C2"]) == 35, "reroll returns unsold then re-draws")

	# 买 1 张（sold）：刷新时只退 4 张 → 35 - 1 = 34
	st.mark_sold(0)
	st.roll_shop_weighted(pool, [100, 0, 0, 0, 0, 0], true)
	_check(_sum_pool(st, ["C1", "C2"]) == 34, "sold card stays out of pool")

	# 出售退回：1★ +1、2★ +3、3★ +9
	st.return_copies_to_pool("C1", 1)
	st.return_copies_to_pool("C2", 2)
	st.return_copies_to_pool("G1", 3)
	_check(int(st.card_pool.get("G1", 0)) == 24, "sell 3-star returns 9 copies (15 + 9)")
	_check(_sum_pool(st, ["C1", "C2"]) == 38, "sell 1/2-star returns 1/3 copies")
	st.remove_card_from_pool("G1")
	_check(int(st.card_pool.get("G1", -1)) == 0, "3-star removes remaining copies")

	# 耗尽与回落：只留 1 张普通，抽完即无卡；其他稀有度有货时回落
	var one := [
		{"id": "C1", "rarity": "普通", "cost": 10, "name": "C1"},
		{"id": "H1", "rarity": "英雄", "cost": 50, "name": "H1"},
	]
	var ex := RunState.new()
	ex.init_card_pool(one)
	ex.card_pool["C1"] = 1
	ex.card_pool["H1"] = 0
	ex.rng.seed = 5
	ex.roll_shop_weighted(one, [100, 0, 0, 0, 0, 0], true)
	_check(ex.shop.size() == 1 and int(ex.card_pool.get("C1", 0)) == 0, "pool exhaustion yields fewer slots")
	ex.mark_sold(0)  # 已买走，刷新时不退回
	ex.card_pool["C1"] = 0
	ex.card_pool["H1"] = 3
	ex.roll_shop_weighted(one, [100, 0, 0, 0, 0, 0], true)
	_check(ex.shop.size() == 3 and String(ex.shop[0].get("rarity", "")) == "英雄", "fallback to available rarity")
	_check(int(ex.card_pool.get("H1", 0)) == 0, "fallback consumes copies")

	# 旧模式（未 init_card_pool）：不限副本仍然成立
	var legacy := RunState.new()
	legacy.rng.seed = 3
	legacy.roll_shop_weighted(pool, [100, 0, 0, 0, 0, 0], true)
	_check(legacy.shop.size() == 5 and legacy.card_pool.is_empty(), "legacy unlimited mode still works")

	# 存档往返 + reset
	var saved := st.to_dict()
	var st2 := RunState.new()
	_check(st2.from_dict(saved), "from_dict ok")
	_check(int(st2.card_pool.get("G1", -1)) == int(st.card_pool.get("G1", -2)), "card_pool round-trip")
	st.reset()
	_check(st.card_pool.is_empty(), "reset clears card_pool")

	print("card pool: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
