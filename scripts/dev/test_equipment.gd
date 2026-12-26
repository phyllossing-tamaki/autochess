# -*- coding: utf-8 -*-
## 装备系统单测：穿脱、限制、锻造、合并、出售、存档（阶段一）。
## godot --headless --path . -s res://scripts/dev/test_equipment.gd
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


func _u(id: String, side: int = 0) -> BattleUnit:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	if row.is_empty():
		var u := BattleUnit.new(id, side)
		u.max_hp = 100
		u.hp = 100
		return u
	return BattleUnit.from_row(row, side, 0, 0)


func _basic_ids() -> Array[String]:
	var out: Array[String] = []
	for row: Variant in RuleData.table("equipment"):
		if row is Dictionary and str((row as Dictionary).get("rarity", "")) == "基础":
			out.append(str((row as Dictionary).get("id", "")))
	return out


func _initialize() -> void:
	_test_inventory_and_equip()
	_test_limits()
	_test_forge_options()
	_test_forge_quality()
	_test_forge_legend()
	_test_forge_mythic()
	_test_rewards()
	_test_merge_and_sell_logic()
	_test_save_load()
	await _test_scene_merge_sell()
	print("equipment: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _test_inventory_and_equip() -> void:
	var st := RunState.new()
	var basics := _basic_ids()
	_check(st.inventory.size() == 1 and basics.has(st.inventory[0]) and st.relics.is_empty() and st.abyss_cores == 0,
		"new run starts with 1 random basic equipment, empty relics/cores")
	st.inventory.clear()
	var u := _u("CH_010")
	var board := [u]
	st.inventory.append("EQP_001")
	_check(st.can_equip(u, "EQP_001", board) == "", "can_equip basic returns empty")
	_check(st.equip(u, "EQP_001", board) and u.equips.size() == 1 and u.equips[0] == "EQP_001",
		"equip moves item from inventory to unit")
	_check(st.inventory.is_empty(), "equip removes item from inventory")
	_check(not st.equip(u, "EQP_001", board), "equip fails when not in inventory")
	st.inventory.append("EQP_002")
	st.inventory.append("EQP_003")
	st.inventory.append("EQP_004")
	_check(st.equip(u, "EQP_002", board) and st.equip(u, "EQP_003", board) and u.equips.size() == 3,
		"equip fills 3 slots")
	var reason := st.can_equip(u, "EQP_004", board)
	_check(reason != "" and not st.equip(u, "EQP_004", board) and st.inventory.has("EQP_004"),
		"4th slot rejected with reason, inventory untouched")
	_check(st.unequip(u, "EQP_002") and u.equips.size() == 2 and st.inventory.has("EQP_002"),
		"unequip returns item to inventory")
	_check(st.equip(u, "EQP_004", board) and u.equips.size() == 3, "equip works after freeing a slot")
	_check(not st.unequip(u, "EQP_002"), "unequip missing item fails")


func _test_limits() -> void:
	var st := RunState.new()
	st.inventory.clear()
	# 传说每人最多 1 件
	var pal := _u("CH_006") # 人族，非亡灵
	st.inventory.append("EQP_037")
	_check(st.equip(pal, "EQP_037", [pal]), "first legend equips")
	st.inventory.append("EQP_042")
	var r_legend := st.can_equip(pal, "EQP_042", [pal])
	_check(r_legend != "" and not st.equip(pal, "EQP_042", [pal]) and st.inventory.has("EQP_042"),
		"legendary limit: 1 per unit")
	# 亡灵转：亡灵不能装；同种不可重复；每队最多 1 件
	var undead := _u("CH_010")
	var r_undead := st.can_equip(undead, "EQP_042", [undead])
	_check(r_undead != "" and not st.equip(undead, "EQP_042", [undead]),
		"亡灵转: undead cannot equip")
	var p2 := _u("CH_006")
	_check(st.can_equip(p2, "EQP_042", [p2]) == "" and st.equip(p2, "EQP_042", [p2]),
		"亡灵转: non-undead can equip")
	var r_dup := st.can_equip(p2, "EQP_042", [p2])
	_check(r_dup != "", "亡灵转: same transform cannot repeat")
	var p3 := _u("CH_001")
	var r_team := st.can_equip(p3, "EQP_042", [p2, p3])
	_check(r_team != "" and not st.equip(p3, "EQP_042", [p2, p3]),
		"亡灵转: max 1 per team")
	# 神话每队最多 1 件
	var st2 := RunState.new()
	st2.inventory.clear()
	var m1 := _u("CH_001")
	st2.inventory.append("EQP_041")
	_check(st2.can_equip(m1, "EQP_041", [m1]) == "" and st2.equip(m1, "EQP_041", [m1]),
		"first mythic equips")
	var m2 := _u("CH_003")
	st2.inventory.append("EQP_041")
	var r_myth := st2.can_equip(m2, "EQP_041", [m1, m2])
	_check(r_myth != "" and not st2.equip(m2, "EQP_041", [m1, m2]) and st2.inventory.has("EQP_041"),
		"mythic limit: 1 per team")


func _test_forge_options() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 100
	var op := st.forge_options("EQP_001")
	_check(op.size() == 2 and op.has("EQP_013") and op.has("EQP_020"),
		"forge_options(EQP_001) lists 收魂镰 + 回誓剑")
	var op_again := st.forge_options("EQP_001")
	_check(op_again.size() == 2 and op_again.has("EQP_013") and op_again.has("EQP_020"),
		"forge_options keeps cached candidates")
	var g := st.gold
	var refreshed := st.refresh_forge_options("EQP_001")
	_check(st.gold == g - 10 and refreshed.size() == 2 and refreshed.has("EQP_013") and refreshed.has("EQP_020"),
		"refresh forge options costs 10 gold")
	var op_spear := st.forge_options("EQP_002")
	_check(op_spear.size() == 2 and op_spear.has("EQP_017") and op_spear.has("EQP_022"),
		"forge_options(EQP_002) returns 噬魂矛 + 誓师长枪")
	st.gold = 5
	var g_low := st.gold
	st.refresh_forge_options("EQP_001")
	_check(st.gold == g_low, "refresh fails without deducting when gold < 10")


func _test_forge_quality() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 100
	st.inventory.append("EQP_001")
	var ok := st.forge_quality("EQP_001", "EQP_013")
	_check(ok and st.gold == 60 and st.inventory.has("EQP_013") and not st.inventory.has("EQP_001"),
		"forge_quality: consumes base + 40 gold, adds chosen quality")
	# 失败不扣任何东西
	st.inventory.clear()
	st.inventory.append("EQP_001")
	st.gold = 100
	var before_inv := st.inventory.duplicate()
	_check(not st.forge_quality("EQP_001", "EQP_017") and st.gold == 100
		and st.inventory == before_inv, "forge_quality invalid option fails without deduction")
	st.gold = 39
	_check(not st.forge_quality("EQP_001", "EQP_013") and st.gold == 39
		and st.inventory == before_inv, "forge_quality insufficient gold fails without deduction")
	st.gold = 100
	st.inventory.clear()
	_check(not st.forge_quality("EQP_001", "EQP_013") and st.gold == 100 and st.inventory.is_empty(),
		"forge_quality missing base fails without deduction")


func _test_forge_legend() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 200
	st.inventory.append("EQP_014")
	st.inventory.append("EQP_015")
	var ok := st.forge_legend("EQP_014", "EQP_015")
	_check(ok and st.gold == 120 and st.inventory.size() == 1 and st.inventory[0] == "EQP_037",
		"forge_legend: 2 qualities + 80 gold -> EQP_037 (order 1)")
	# 顺序无关
	var st_rev := RunState.new()
	st_rev.inventory.clear()
	st_rev.gold = 200
	st_rev.inventory.append("EQP_014")
	st_rev.inventory.append("EQP_015")
	_check(st_rev.forge_legend("EQP_015", "EQP_014") and st_rev.inventory.has("EQP_037"),
		"forge_legend recipe order independent")
	# 失败不扣
	st.inventory.clear()
	st.inventory.append("EQP_013")
	st.inventory.append("EQP_014")
	st.gold = 200
	var before := st.inventory.duplicate()
	_check(not st.forge_legend("EQP_013", "EQP_014") and st.gold == 200 and st.inventory == before,
		"forge_legend wrong recipe fails without deduction")
	st.gold = 79
	st.inventory.clear()
	st.inventory.append("EQP_014")
	st.inventory.append("EQP_015")
	before = st.inventory.duplicate()
	_check(not st.forge_legend("EQP_014", "EQP_015") and st.gold == 79 and st.inventory == before,
		"forge_legend insufficient gold fails without deduction")


func _test_forge_mythic() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.gold = 200
	st.abyss_cores = 1
	st.inventory.append("EQP_037")
	var ok := st.forge_mythic("EQP_037")
	_check(ok and st.gold == 80 and st.abyss_cores == 0 and st.inventory.size() == 1
		and st.inventory[0] == "EQP_041",
		"forge_mythic: 1 legend + 1 abyss core + 120 gold -> EQP_041")
	# 失败不扣
	st.inventory.clear()
	st.inventory.append("EQP_037")
	st.gold = 200
	st.abyss_cores = 0
	_check(not st.forge_mythic("EQP_037") and st.gold == 200 and st.inventory.size() == 1
		and st.inventory[0] == "EQP_037", "forge_mythic without abyss core fails without deduction")
	st.abyss_cores = 1
	st.gold = 119
	_check(not st.forge_mythic("EQP_037") and st.gold == 119 and st.abyss_cores == 1
		and st.inventory.size() == 1, "forge_mythic insufficient gold fails without deduction")
	st.gold = 200
	st.inventory.clear()
	st.inventory.append("EQP_014")
	_check(not st.forge_mythic("EQP_014") and st.gold == 200 and st.abyss_cores == 1
		and st.inventory == ["EQP_014"], "forge_mythic non-legend material fails without deduction")


func _test_rewards() -> void:
	var basics := _basic_ids()
	var st := RunState.new()
	st.inventory.clear()
	st.begin_battle()
	var r := st.settle_round(true, "battle")
	var reward := str(r.get("equip_reward", ""))
	_check(reward != "" and basics.has(reward) and st.inventory.size() == 1 and st.inventory[0] == reward,
		"battle win grants 1 random basic equip written to settle.equip_reward")
	var st_loss := RunState.new()
	st_loss.inventory.clear()
	st_loss.begin_battle()
	var r_loss := st_loss.settle_round(false, "battle")
	_check(str(r_loss.get("equip_reward", "x")) == "" and st_loss.inventory.is_empty(),
		"battle loss gives no equip reward")
	var st_event := RunState.new()
	st_event.inventory.clear()
	st_event.begin_battle()
	var r_event := st_event.settle_round(true, "event")
	_check(str(r_event.get("equip_reward", "x")) == "" and st_event.inventory.is_empty(),
		"event node win gives no battle equip reward")
	var st_boss := RunState.new()
	st_boss.inventory.clear()
	st_boss.begin_battle()
	var r_boss := st_boss.settle_round(true, "boss")
	_check(basics.has(str(r_boss.get("equip_reward", ""))) and st_boss.inventory.size() == 1,
		"boss win grants 1 random basic equip")
	# reset 清空并重新给开局装备
	st.inventory.clear()
	st.relics.append("REL_001")
	st.abyss_cores = 2
	st.forge_cache["EQP_001"] = ["EQP_013"]
	st.reset()
	_check(st.inventory.size() == 1 and basics.has(st.inventory[0]) and st.relics.is_empty()
		and st.abyss_cores == 0 and st.forge_cache.is_empty(),
		"reset clears inventory/relics/cores/forge cache and grants opening basic")


func _test_merge_and_sell_logic() -> void:
	var st := RunState.new()
	st.inventory.clear()
	var keep := _u("CH_006")
	keep.equips.append("EQP_001")
	var d1 := _u("CH_001")
	d1.equips.append("EQP_002")
	d1.equips.append("EQP_003")
	var d2 := _u("CH_001")
	d2.equips.append("EQP_004")
	st.merge_unit_equips(keep, [d1, d2], [keep])
	_check(keep.equips.size() == 3 and keep.equips[0] == "EQP_001" and keep.equips[1] == "EQP_002"
		and keep.equips[2] == "EQP_003", "merge equips: keep unit receives up to 3 slots")
	_check(d1.equips.is_empty() and d2.equips.is_empty(), "merge equips: donors cleared")
	_check(st.inventory.size() == 1 and st.inventory[0] == "EQP_004",
		"merge equips: overflow returns to inventory")
	# 限制冲突回背包（传说上限）
	var st2 := RunState.new()
	st2.inventory.clear()
	var keep2 := _u("CH_006")
	keep2.equips.append("EQP_037")
	var donor2 := _u("CH_001")
	donor2.equips.append("EQP_042")
	st2.merge_unit_equips(keep2, [donor2], [keep2])
	_check(keep2.equips.size() == 1 and keep2.equips[0] == "EQP_037"
		and st2.inventory.has("EQP_042") and donor2.equips.is_empty(),
		"merge equips: rule-violating equip returns to inventory")
	# 神话团队上限冲突
	var st3 := RunState.new()
	st3.inventory.clear()
	var keep3 := _u("CH_006")
	var other := _u("CH_003")
	other.equips.append("EQP_041")
	var donor3 := _u("CH_001")
	donor3.equips.append("EQP_041")
	st3.merge_unit_equips(keep3, [donor3], [keep3, other])
	_check(keep3.equips.is_empty() and st3.inventory.has("EQP_041"),
		"merge equips: team mythic limit returns equip to inventory")
	# 出售：装备回背包
	var st4 := RunState.new()
	st4.inventory.clear()
	var seller := _u("CH_010")
	seller.equips.append("EQP_001")
	seller.equips.append("EQP_002")
	st4.return_unit_equips(seller)
	_check(seller.equips.is_empty() and st4.inventory.size() == 2
		and st4.inventory.has("EQP_001") and st4.inventory.has("EQP_002"),
		"sell unit returns all equips to inventory")


func _test_save_load() -> void:
	var st := RunState.new()
	st.inventory.clear()
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_013")
	st.inventory.append("EQP_001")
	st.relics.append("REL_001")
	st.abyss_cores = 2
	st.forge_cache["EQP_001"] = ["EQP_013"]
	var unit := _u("CH_010")
	unit.equips.append("EQP_001")
	unit.equips.append("EQP_013")
	st.put_bench(0, {"id": "CH_010", "tex_key": "skeleton", "name": "骷髅兵", "cost": 10, "unit": unit})
	var parsed: Variant = JSON.parse_string(JSON.stringify(st.to_dict()))
	_check(typeof(parsed) == TYPE_DICTIONARY, "RunState to_dict JSON-safe")
	var st2 := RunState.new()
	_check(st2.from_dict(parsed as Dictionary), "RunState from_dict")
	_check(st2.inventory.size() == 3 and st2.inventory[0] == "EQP_001" and st2.inventory[1] == "EQP_013"
		and st2.inventory[2] == "EQP_001", "inventory round-trip incl duplicates")
	_check(st2.relics.size() == 1 and st2.relics[0] == "REL_001" and st2.abyss_cores == 2,
		"relics/abyss_cores round-trip")
	_check(st2.forge_cache.has("EQP_001") and (st2.forge_cache["EQP_001"] as Array).size() == 1,
		"forge_cache round-trip")
	var u2: BattleUnit = st2.bench[0]["unit"]
	_check(u2 != null and u2.equips.size() == 2 and u2.equips[0] == "EQP_001" and u2.equips[1] == "EQP_013",
		"bench unit equips round-trip")
	# 旧存档缺字段兼容
	var old_dict: Dictionary = st.to_dict()
	old_dict.erase("inventory")
	old_dict.erase("relics")
	old_dict.erase("abyss_cores")
	old_dict.erase("forge_cache")
	var bench_arr: Array = old_dict["bench"]
	var entry: Dictionary = bench_arr[0]
	var old_unit: Dictionary = entry["unit"]
	for k: String in ["equips", "summoned", "skill_amp", "start_max_hp", "start_atk", "revives_left"]:
		old_unit.erase(k)
	entry["unit"] = old_unit
	bench_arr[0] = entry
	old_dict["bench"] = bench_arr
	var st_old := RunState.new()
	_check(st_old.from_dict(old_dict), "old save without new fields loads")
	_check(st_old.inventory.is_empty() and st_old.relics.is_empty() and st_old.abyss_cores == 0,
		"old save defaults inventory/relics/cores")
	var old_u: BattleUnit = st_old.bench[0]["unit"]
	_check(old_u != null and old_u.equips.is_empty() and not old_u.summoned
		and is_equal_approx(old_u.skill_amp, 1.0) and old_u.start_max_hp == 0
		and old_u.start_atk == 0 and old_u.revives_left == 0,
		"old save BattleUnit new fields default cleanly")
	var raw_u := BattleUnit.new("X", 0)
	raw_u.equips.append("EQP_001")
	raw_u.equips.append("EQP_002")
	raw_u.equips.append("EQP_003")
	raw_u.equips.append("EQP_004")
	var d := raw_u.to_dict()
	var back := BattleUnit.from_dict(d)
	_check(back.equips.size() == 3 and back.equips[2] == "EQP_003", "BattleUnit equips capped at 3 on load")


func _test_scene_merge_sell() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		_check(false, "battle_960 scene loads")
		return
	var scene: Node = packed.instantiate()
	scene.set("pause_sim", true)
	root.add_child(scene)
	for _i: int in 3:
		await process_frame
	var run: RunState = scene.get("_run")
	run.inventory.clear()
	var card: Dictionary = (scene.get("_card_by_id") as Dictionary)["CH_009"]
	var e0 := run.new_bench_entry(card)
	var e1 := run.new_bench_entry(card)
	var e2 := run.new_bench_entry(card)
	(e0["unit"] as BattleUnit).equips.append("EQP_001")
	(e0["unit"] as BattleUnit).equips.append("EQP_002")
	(e1["unit"] as BattleUnit).equips.append("EQP_003")
	(e2["unit"] as BattleUnit).equips.append("EQP_004")
	run.put_bench(0, e0)
	run.put_bench(1, e1)
	run.put_bench(2, e2)
	scene.call("_try_merge_all")
	var kept_entry: Variant = run.bench[0]
	var ok_merge := false
	if kept_entry != null:
		var kept: BattleUnit = kept_entry["unit"]
		ok_merge = kept.star == 2 and kept.equips.size() == 3 and kept.equips[0] == "EQP_001" \
			and kept.equips[1] == "EQP_002" and kept.equips[2] == "EQP_003"
	_check(ok_merge, "scene merge3: kept unit receives merged equips (up to 3)")
	_check(run.bench[1] == null and run.bench[2] == null and run.inventory.size() == 1
		and run.inventory[0] == "EQP_004", "scene merge3: overflow equip returns to inventory")
	# 出售备战席单位：装备回背包
	scene.call("_sell_bench", 0)
	_check(run.bench[0] == null and run.inventory.size() == 4 and run.inventory.has("EQP_001")
		and run.inventory.has("EQP_002") and run.inventory.has("EQP_003"),
		"scene sell bench unit returns equips to inventory")
	# 出售棋盘单位：装备回背包
	var board_unit: BattleUnit = scene.call("_add_char", "CH_009", "goblin", 6, 3, card["stats"])
	board_unit.equips.append("EQP_005")
	scene.call("_sell_board", board_unit)
	_check(run.inventory.has("EQP_005") and not (scene.get("_units") as Array).has(board_unit),
		"scene sell board unit returns equips to inventory")
	# 快照保留装备并在下一回合重建
	var snap_unit: BattleUnit = scene.call("_add_char", "CH_009", "goblin", 4, 0, card["stats"])
	snap_unit.equips.append("EQP_006")
	scene.call("_snapshot_player_board")
	var found_snap: Dictionary = {}
	for snap: Variant in (scene.get("_player_board") as Array):
		if snap is Dictionary and str((snap as Dictionary).get("id", "")) == "CH_009":
			found_snap = snap as Dictionary
	_check(not found_snap.is_empty() and found_snap.has("equips")
		and str((found_snap["equips"] as Array)[0]) == "EQP_006",
		"scene board snapshot stores equips")
	if not found_snap.is_empty():
		var before_count: int = (scene.get("_units") as Array).size()
		scene.call("_spawn_snapshot", found_snap)
		var spawned: BattleUnit = null
		for u: BattleUnit in (scene.get("_units") as Array):
			if u.id == "CH_009" and u.equips.has("EQP_006") and u != snap_unit:
				spawned = u
		_check((scene.get("_units") as Array).size() == before_count + 1 and spawned != null,
			"scene spawn snapshot restores equips")
	scene.queue_free()
	await process_frame
