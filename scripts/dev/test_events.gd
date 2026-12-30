# -*- coding: utf-8 -*-
## 阶段 3 第 2、3 步：随机路线、事件、休息处、5 种事件机制（抽取、执行、赔付、存档、界面、下一场）。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_events.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const SAVE := "user://test_events_save.json"
const EVENT_COUNT := 23
const PROTO := GearRules.PROTO_ID

var _pass := 0
var _fail := 0


func _initialize() -> void:
	RunSave.clear(SAVE)
	_test_plan()
	_test_route_check()
	_test_event_data()
	_test_draw()
	_test_walk()
	_test_event_claims()
	_test_all_choices()
	_test_targets()
	_test_bets_and_ledger()
	_test_repair_and_claims()
	_test_rest()
	_test_save()
	_test_save_next_fight()
	_run_scene_tests()


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _board(ids: Array) -> Array:
	return ids.map(func(id: String) -> Dictionary: return {"id": id, "equips": []})


func _quiet_option(type: String, event_id: String = "") -> Dictionary:
	var out := {"type": type, "tier": "normal", "encounter": "", "power": 1.0, "reward_gold": 100}
	if event_id != "":
		out["event"] = event_id
	return out


## 停在某一格的选路，第 1 个选项换成指定的事件或休息处，并走进去。
func _visit(type: String, event_id: String = "", gold: int = 250, cell: int = 7) -> RunState:
	var st := RunState.new()
	st.start_flow(4242)
	st.cell = cell
	st.enter_node()
	st.route_options[0] = _quiet_option(type, event_id)
	st.inventory.clear()
	st.gold = gold
	st.choose_option(0)
	return st


func _count(kinds: Array, type: String, tier: String = "") -> int:
	return kinds.filter(func(k: Dictionary) -> bool:
		return k["type"] == type and (tier == "" or k["tier"] == tier)).size()


# ---------------------------------------------------------------------------
# 随机路线
# ---------------------------------------------------------------------------

func _test_plan() -> void:
	var fixed := true
	var limits := true
	var shops := true
	var keep_event := true
	var keep_fight := true
	var stable := true
	var events := 0
	var elites := 0
	var shop_cells: Dictionary = {}
	for s in range(1, 1001):
		var plan := RunRoute.plan(s, 1)
		stable = stable and plan == RunRoute.plan(s, 1)
		fixed = fixed and plan.size() == 12 and _count(plan[1], "battle", "normal") == 3 \
			and _count(plan[6], "battle", "elite") == 3 and plan[7][1]["type"] == "rest" \
			and plan[11].map(func(k: Dictionary) -> String: return k["type"]) == ["battle", "shop", "rest"] \
			and _count(plan[12], "boss") == 1 and _count(plan[2], "battle", "elite") == 0
		var shop_n := 0
		for cell: int in plan:
			var kinds: Array = plan[cell]
			limits = limits and _count(kinds, "event") <= 1 and _count(kinds, "random") == 0
			if cell != 6:
				limits = limits and _count(kinds, "battle", "elite") <= 1
				elites += _count(kinds, "battle", "elite")
			if cell != 12:
				limits = limits and kinds[0] == {"type": "battle", "tier": "elite" if cell == 6 else "normal"}
			events += _count(kinds, "event")
			if _count(kinds, "shop") > 0:
				shop_n += 1
				shop_cells[cell] = int(shop_cells.get(cell, 0)) + 1
		shops = shops and shop_n == 2
		for group: Array in [[2, 3, 4, 5], [8, 9, 10]]:
			keep_event = keep_event and group.any(func(c: int) -> bool: return _count(plan[c], "event") > 0)
			keep_fight = keep_fight and group.any(func(c: int) -> bool: return _count(plan[c], "battle") == 3)
	_check(fixed, "1000 runs: fixed cells 1/6/7/11/12 are right, no elite in cell 2")
	_check(limits, "1000 runs: first card is a fight, max 1 event and 1 elite per cell")
	_check(shops and shop_cells.size() == 4 and [3, 4, 5].all(func(c: int) -> bool:
		return absf(float(shop_cells[c]) / 1000.0 - 1.0 / 3.0) < 0.06), "shop: once in cells 3-5 (evenly) and once in 11")
	_check(keep_event and keep_fight, "1000 runs: cells 2-5 and 8-10 each have an event and an all-fight cell")
	_check(stable, "same seed, same plan")
	_check(absf(events / 1000.0 - 3.3) <= 0.3, "average events per stage %.2f" % (events / 1000.0))
	_check(absf(elites / 1000.0 - 1.7) <= 0.3, "average extra elites per stage %.2f" % (elites / 1000.0))
	var with_event := 0
	var same_teams := true
	for s in range(1, 200):
		for cell in range(2, 11):
			var a := RunRoute.options(s, 1, cell, "", "EVT_002")
			var none := RunRoute.options(s, 1, cell)
			var types := a.map(func(o: Dictionary) -> String: return str(o["type"]))
			if RunRoute.has_event(s, 1, cell):
				with_event += 1
				var i := types.find("event")
				same_teams = same_teams and str(a[i]["event"]) == "EVT_002" and int(a[i]["reward_gold"]) == 100 \
					and str(none[i]["type"]) == "battle" and str(none[i]["tier"]) == "normal" and none.size() == 3 \
					and none == RunRoute.options(s, 1, cell)
			else:
				same_teams = same_teams and a == none
	_check(with_event > 100 and same_teams, "no event left: the slot becomes a normal fight, same every time")


func _test_route_check() -> void:
	var enc := RuleData.table("encounters")
	var chars := RuleData.index("characters")
	var err := func(edit: Callable) -> Array[String]:
		var bad: Array = RuleData.table("routes").duplicate(true)
		edit.call(bad)
		return RunRoute.check_data(bad, enc, chars)
	var has := func(errors: Array[String], text: String) -> bool:
		return errors.any(func(e: String) -> bool: return e.contains(text))
	_check(has.call(err.call(func(t: Array) -> void: t[2]["slots"][1]["event_pct"] = 90), "超过 100"), "chances above 100 rejected")
	_check(has.call(err.call(func(t: Array) -> void: t[2]["slots"][1]["event_pct"] = "35"), "event_pct 应为数值"), "text chance rejected")
	_check(has.call(err.call(func(t: Array) -> void: t[2]["slots"][1]["tier"] = "elite"), "random 档位"), "random slot tier rejected")
	_check(has.call(err.call(func(t: Array) -> void: t[2]["slots"][0]["group"] = "early"), "只能写在 random"), "group on a fight rejected")
	_check(has.call(err.call(func(t: Array) -> void: t[6]["slots"][2]["type"] = "rest"), "最多 1 个休息处"), "two rests in a cell rejected")
	_check(has.call(err.call(func(t: Array) -> void: t[6]["slots"][2]["group"] = "alone"), "格子不够"), "one-cell guarantee group rejected")
	_check(has.call(err.call(func(t: Array) -> void: t[7]["slots"][2]["shop_group"] = "late"), "商店最多 2 格"), "third shop rejected")


# ---------------------------------------------------------------------------
# 事件数据与抽取
# ---------------------------------------------------------------------------

func _event_errors(choices: Variant) -> Array[String]:
	var refs: Dictionary = {}
	for name: String in ["synergies", "equipment", "relics", "characters"]:
		refs[name] = RuleData.index(name)
	return RunEvents.check_data([{"id": "EVT_T", "effect_zh": "x", "fits": "亡灵",
		"choices": choices if choices is String else JSON.stringify(choices)}], refs)


func _test_event_data() -> void:
	_check(RunEvents.ready_ids().size() == EVENT_COUNT and RunEvents.ready_ids().all(func(id: String) -> bool:
		return str(RunEvents.row(id)["effect_zh"]).length() >= 12), "all 23 events are open and have an intro line")
	var leave := {"title": "离开", "leave": true}
	_check(_event_errors([{"title": "a", "text": "付 40 金，得收魂镰", "cost_gold": 40, "gain_equips": ["EQP_013"]}, leave]).is_empty(),
		"a real choice passes")
	var bad := {
		"没有实际效果": [{"title": "a", "text": "什么也没有"}, leave],
		"没写 cost_gold": [{"title": "a", "text": "得收魂镰", "cost_gold": 40, "gain_equips": ["EQP_013"]}, leave],
		"没写到 收魂镰": [{"title": "a", "text": "得好东西", "gain_equips": ["EQP_013"]}, leave],
		"不存在": [{"title": "a", "text": "得遗物", "gain_relic": "REL_099"}, leave],
		"会卡住": [{"title": "a", "text": "付 40 金，得收魂镰", "cost_gold": 40, "gain_equips": ["EQP_013"]}],
		"未知字段": [{"title": "a", "text": "得 40 金", "gain_gold": 40, "result_zh": "x"}, leave],
		"todo 只能写": [{"title": "a", "text": "以后做", "todo": "Z"}, leave],
		"不是 JSON 数组": "{}",
		"应写成“敌人攻击 +10%”": [{"title": "a", "text": "下一场敌人变强 10，得 40 金", "foe_atk": 10, "gain_gold": 40}, leave],
		"没写“失去 1 名角色”": [{"title": "a", "text": "得白骨王座", "cost_unit": true, "gain_relic": "REL_001"}, leave],
		"有 bet 但没写": [{"title": "a", "text": "打赢得 40 金", "bet": "win", "gain_gold": 40}, leave],
		"bet_sec 和 bet": [{"title": "a", "text": "打赢，得收魂镰", "bet": "swift", "gain_equips": ["EQP_013"]}, leave],
		"有 gain_pick 但没有": [{"title": "a", "text": "得收魂镰、铁剑", "gain_equips": ["EQP_013"], "gain_pick": ["EQP_001"]}, leave],
		"remake 只能是": [{"title": "a", "text": "换一件", "remake": "x"}, leave],
		"不能又选角色又选装备": [{"title": "a", "text": "永久生命 +60，换一件", "unit_perm_hp": 60, "remake": "swap"}, leave],
		"gain_max_cost 一起写": [{"title": "a", "text": "亡灵选 1 名", "gain_race": "亡灵"}, leave],
	}
	var all_found := true
	for text: String in bad:
		if not _event_errors(bad[text]).any(func(e: String) -> bool: return e.contains(text)):
			all_found = false
			print("  missing error: ", text, " got ", _event_errors(bad[text]))
	_check(all_found, "bad choices are all reported")
	_check(_event_errors([{"title": "a", "text": "失去 1 名角色，得白骨王座", "cost_unit": true, "gain_relic": "REL_001"}])
		.any(func(e: String) -> bool: return e.contains("会卡住")), "a choice that needs a unit is no way out")
	_check(_event_errors([{"title": "a", "text": "以后做", "todo": "AB"}, leave]).is_empty()
		and not RunEvents.is_ready({"choices": JSON.stringify([{"title": "a", "todo": "A"}, leave])}),
		"an unfinished choice is allowed but keeps the whole event closed")


func _test_draw() -> void:
	var undead := _board(["CH_010", "CH_027", "CH_028"])
	var hit := 0
	for s in 2000:
		if RunEvents.draw(s, 1, 3, undead, [], []) in ["EVT_002", "EVT_003", "EVT_004", "EVT_014"]:
			hit += 1
	# 75% 从 4 个亡灵事件里抽 + 25% 从全部 23 个里抽
	_check(absf(hit / 2000.0 - 0.75 - 0.25 * 4 / EVENT_COUNT) < 0.03, "undead team meets undead events %.3f" % (hit / 2000.0))
	var plain: Dictionary = {}
	var late: Dictionary = {}
	for s in 1500:
		plain[RunEvents.draw(s, 1, 3, [], [], [])] = true
		late[RunEvents.draw(s, 1, 10, [], [], [])] = true
	_check(plain.size() == EVENT_COUNT, "no synergy: drawn from every open event")
	_check(late.size() == EVENT_COUNT - 3 and not ["EVT_015", "EVT_021", "EVT_023"].any(func(id: String) -> bool: return late.has(id))
		and RunEvents.fits_cell("EVT_015", 5) and not RunEvents.fits_cell("EVT_015", 6) and RunEvents.fits_cell("EVT_021", 9),
		"ledger only in cells 2-5, bets never right before the boss")
	var repeated := false
	for s in 200:
		repeated = repeated or RunEvents.draw(s, 1, 3, undead, [], ["EVT_002"]) == "EVT_002"
	_check(not repeated and RunEvents.draw(1, 1, 3, undead, [], RunEvents.ready_ids()) == "", "seen events never come back")


## 一路只走不打架的去处（没有就打普通战，直接判赢），检查整局。
func _walk(s: int, spend_rng: bool) -> Array:
	var st := RunState.new()
	st.start_flow(s)
	var log: Array = []
	while not st.is_run_over():
		var pick := 0
		log.append(st.route_options.duplicate(true))
		for i in st.route_options.size():
			if str(st.route_options[i]["type"]) in ["event", "rest"]:
				pick = i
		if spend_rng:
			for k in 7:
				st.rng.randi()
		st.choose_option(pick)
		if st.is_event() or st.is_rest():
			if st.begin_battle() or st.leave_visit() or st.leave_gear_shop():
				return []
			st.skip_visit()
			if st.is_visit_open() or st.skip_visit() or not st.leave_visit():
				return []
			continue
		st.begin_battle()
		st.settle_round(true, "battle")
		while not st.pending_rewards.is_empty():
			st.claim_reward(0)
		st.leave_node()
	return log


func _test_walk() -> void:
	var ok := true
	var unique := true
	var same := true
	for s in range(1, 301):
		var log := _walk(s, false)
		same = same and log == _walk(s, true)
		ok = ok and log.size() == 12
		var seen: Dictionary = {}
		for cell in log.size():
			var events: Array = (log[cell] as Array).filter(func(o: Dictionary) -> bool: return o["type"] == "event")
			ok = ok and events.is_empty() != RunRoute.has_event(s, 1, cell + 1)
			for o: Dictionary in events:
				unique = unique and not seen.has(o["event"]) and RunEvents.fits_cell(o["event"], cell + 1)
				seen[o["event"]] = true
	_check(ok and unique, "300 runs walk all 12 cells, no event twice in a run")
	_check(same, "using up the shop's random numbers changes no route and no event")
	var turned := 0
	for s in range(1, 60):
		var st := RunState.new()
		st.start_flow(s)
		st.events_seen = RunEvents.ready_ids()
		st.cell = 4
		st.enter_node()
		if RunRoute.has_event(s, 1, 4):
			turned += 1
			ok = ok and st.route_options.size() == 3 and st.route_options.all(func(o: Dictionary) -> bool: return o["type"] != "event")
	_check(ok and turned > 0, "with every event used up, %d event slots became fights" % turned)


# ---------------------------------------------------------------------------
# 事件选项
# ---------------------------------------------------------------------------

func _test_event_claims() -> void:
	var st := _visit("event", "EVT_002")
	_check(st.is_event() and st.is_visit_open() and st.gold == 250 + 20 + 100 and st.exp == 20
		and st.gear_visit == {"interest": 20, "gold": 100, "xp": 20} and st.battle_index == 0,
		"entering an event gives 100 gold, interest and 20 exp; no battle counted")
	_check(st.claim_event(0) == "" and st.gold == 330 and st.inventory == [PROTO, "EQP_004"] and st.visit_done,
		"002-1: pay 40, get the prototype and a crystal ball")
	_check(st.claim_event(1) != "" and st.gold == 330 and st.inventory.size() == 2, "only one choice per event")
	st = _visit("event", "EVT_002")
	_check(st.claim_event(1) == "" and st.gold == 330 and st.inventory == ["EQP_013"], "002-2: 收魂镰")
	st = _visit("event", "EVT_006")
	_check(st.claim_event(0) == "" and st.gold == 330 and st.inventory == [PROTO, "EQP_003"], "006-1: prototype and shield")
	st = _visit("event", "EVT_006")
	_check(st.claim_event(1) == "" and st.gold == 330 and st.inventory == ["EQP_019"], "006-2: 承誓盾")
	st = _visit("event", "EVT_007")
	_check(st.claim_event(0) == "" and st.gold == 330 and st.inventory == [PROTO, "EQP_002"], "007-1: prototype and spear")
	for pick in 2:
		st = _visit("event", "EVT_007")
		st.card_pool = {"CH_039": 15, "CH_040": 12}
		var id: String = ["CH_039", "CH_040"][pick]
		var left := int(st.card_pool[id]) - 1
		_check(st.claim_event(1, pick) == "" and st.gold == 350 and str(st.bench[0]["id"]) == id
			and (st.bench[0]["unit"] as BattleUnit).star == 1 and int(st.card_pool[id]) == left,
			"007-2: pay 20, %s joins the bench and leaves the pool" % id)
	st = _visit("event", "EVT_007")
	_check(st.claim_event(1, 2) != "" and st.gold == 370 and not st.visit_done, "a wrong unit pick changes nothing")
	st = _visit("event", "EVT_007")
	_check(st.claim_event(2) == "" and st.gold == 330 and st.relics == ["REL_003"], "007-3: 联军名册")
	st = _visit("event", "EVT_008")
	st.card_pool = {"CH_006": 9}
	var ok := st.claim_event(0) == ""
	var u: BattleUnit = st.bench[0]["unit"]
	var row: Dictionary = RuleData.index("characters")["CH_006"]
	_check(ok and st.insurance == 2 and st.gold == 370 and st.paid_claims.is_empty() and u.star == 2
		and u.max_hp == roundi(int(row["hp"]) * 1.8) and u.hp == u.max_hp and u.atk == roundi(int(row["atk"]) * 1.8)
		and int(st.card_pool["CH_006"]) == 6 and int(st.bench[0]["cost"]) == int(row["cost"]),
		"008-1: lose 1 insurance without payout, a 2-star paladin joins")
	st = _visit("event", "EVT_008")
	_check(st.claim_event(1) == "" and st.gold == 330 and st.relics == ["REL_004"], "008-2: 殉誓徽")

	st = _visit("event", "EVT_002", 0)
	st.gold = 30
	_check(st.event_choice_reason(0) == "金币不够，还差 10 金" and st.claim_event(0) != "" and st.gold == 30
		and st.inventory.is_empty(), "not enough gold: reason given, nothing changes")
	st = _visit("event", "EVT_008")
	st.insurance = 0
	st.relics.append("REL_004")
	_check(st.event_choice_reason(0) == "已经没有保险了" and st.event_choice_reason(1) == "已经有这个遗物了",
		"no insurance / relic already owned are blocked")
	st = _visit("event", "EVT_007")
	for i in RunState.BENCH_SLOTS:
		st.bench[i] = st.new_bench_entry({"id": "CH_010", "stats": RuleData.index("characters")["CH_010"]})
	_check(st.event_choice_reason(1).contains("备战席满了") and st.event_choice_reason(0) == "", "full bench blocks only recruiting")
	st = _visit("event", "EVT_002")
	var round_before := st.round_num
	_check(not st.begin_battle() and not st.leave_visit() and st.skip_visit() and st.gold == 370
		and st.leave_visit() and st.round_num == round_before + 1 and st.cell == 8 and st.is_choosing()
		and not st.visit_done and st.gear_visit.is_empty(), "leaving keeps the 100 gold and walks on")


func _mk(id: String, star: int = 1) -> BattleUnit:
	var u := BattleUnit.from_row(RuleData.index("characters")[id], 0, 0, 0)
	u.id = id
	u.star = star
	return u


## 23 个事件的每个选项都真的选一遍：代价和奖励都对得上数据。
func _test_all_choices() -> void:
	var done := 0
	for id: String in RunEvents.ready_ids():
		var list := RunEvents.choices(id)
		for i in list.size():
			var c := list[i]
			var st := _visit("event", id, 250, 4)
			var board: Array = [_mk("CH_027"), _mk("CH_039")]
			st.inventory.assign(["EQP_001", "EQP_013"])
			var gear := "EQP_013" if str(c.get("remake", "")) == "swap" else "EQP_001"
			var target: BattleUnit = board[1] if c.has("unit_star_up") else board[0]
			var pick := {}
			if RunEvents.needs_unit(c):
				pick = {"unit": target}
			elif RunEvents.needs_gear(c):
				pick = {"gear": gear, "make": st.event_remakes(i, gear)[2] if c.has("remake") else ""}
			var want: Array = ["EQP_001", "EQP_013"]
			if not pick.is_empty() and pick.has("gear"):
				want.erase(gear)
				if c.has("remake"):
					want.append(pick["make"])
			if not c.has("bet"):
				want.append_array(c.get("gain_equips", []))
			var ok := (pick.is_empty() or st.claim_event(i, 0, {}, board) != "") and st.gold == 370 and not st.visit_done
			ok = ok and st.claim_event(i, 0, pick, board) == "" and st.visit_done and st.claim_event(i, 0, pick, board) != ""
			ok = ok and st.gold == 370 - int(c.get("cost_gold", 0)) + int(c.get("gain_gold", 0)) \
				and st.insurance == 3 - int(c.get("cost_insurance", 0)) and Array(st.inventory) == want \
				and st.relics == ([c["gain_relic"]] if c.has("gain_relic") else []) \
				and st.bench_count() == (1 if c.has("gain_units") or c.has("gain_race") else 0) \
				and st.hunt_ledger_signed == c.has("sign_ledger")
			for key: String in RunEvents.NEXT_KEYS:
				ok = ok and int(st.next_fight.get(key, 0)) == int(c.get(key, 0))
			ok = ok and st.next_fight.has("bets") == c.has("bet") and target.next_hp_cut == int(c.get("unit_hp_cut", 0)) \
				and target.next_silence == c.has("unit_silence") and target.perm_hp == int(c.get("unit_perm_hp", 0)) \
				and target.star == (2 if c.has("unit_star_up") else 1)
			done += 1
			if not ok:
				_check(false, "%s choice %d: %s" % [id, i + 1, c["text"]])
	_check(done == 47, "every choice of every event pays and gives exactly what its card says (%d)" % done)


func _test_targets() -> void:
	# 场上才能承担代价
	var st := _visit("event", "EVT_009")
	var field := _mk("CH_001")
	var spare := _mk("CH_039")
	st.bench[0] = {"unit": spare, "id": spare.id, "name": "x", "cost": 20, "tex_key": "warrior"}
	_check(st.event_targets(0, [field]) == [field] and st.claim_event(0, 0, {"unit": spare}, [field]) == "只能选场上的角色"
		and st.event_choice_reason(0, []) == "场上没有能选的角色" and st.inventory.is_empty(), "the price can only be paid by a unit on the board")
	field.next_hp_cut = 50
	_check(st.event_targets(0, [field]).is_empty(), "one unit cannot carry more than -90%")

	# 献出角色
	st = _visit("event", "EVT_003")
	var cheap := _mk("CH_010")
	field = _mk("CH_039")
	field.equips.assign(["EQP_013"])
	st.card_pool = {"CH_039": 5, "CH_010": 5}
	_check(st.event_targets(0, [cheap, field]) == [field] and st.claim_event(0, 0, {"unit": cheap}, [cheap, field]) != ""
		and st.claim_event(0, 0, {"unit": field}, [cheap, field]) == "" and st.inventory == ["EQP_013"]
		and int(st.card_pool["CH_039"]) == 6 and st.relics == ["REL_001"], "sacrifice: 20 gold or more, gear comes back, copy returns to the pool")
	st = _visit("event", "EVT_003")
	_check(st.event_choice_reason(0, [_mk("CH_039")]) == "只剩 1 名角色了", "the last unit cannot be sacrificed")
	_check(st.event_choice_reason(0, [_mk("CH_010"), _mk("CH_010")]).contains("20 金以上")
		and st.event_choice_reason(0, [_mk("CH_010", 2), _mk("CH_010")]) == "", "a cheap unit needs 2 stars")
	st.bench[3] = {"unit": _mk("CH_039"), "id": "CH_039", "name": "x", "cost": 20, "tex_key": "warrior"}
	_check(st.claim_event(0, 0, {"unit": st.bench[3]["unit"]}, [cheap]) == "" and st.bench[3] == null, "a bench unit can be sacrificed")

	# 直接升星
	st = _visit("event", "EVT_019")
	st.card_pool = {"CH_039": 5}
	var up := _mk("CH_039")
	var hp := up.max_hp
	var atk := up.atk
	_check(st.event_targets(1, [_mk("CH_027"), _mk("CH_039", 2), up]) == [up] and st.claim_event(1, 0, {"unit": up}, [up]) == ""
		and up.star == 2 and up.max_hp == roundi(hp * 1.8) and up.atk == roundi(atk * 1.8) and int(st.card_pool["CH_039"]) == 3,
		"star up: only 1-star units up to 30 gold, stats like a merge, 2 copies leave the pool")

	# 禁技能只能选有主动技能的
	st = _visit("event", "EVT_021")
	var mage := _mk("CH_027")
	_check(st.event_targets(1, [_mk("CH_039"), mage]) == [mage] and st.event_choice_reason(1, [_mk("CH_039")]).contains("靠法力放的技能"),
		"silence: only units with a mana skill")

	# 换装备：3 件固定，退出重进也一样
	st = _visit("event", "EVT_001")
	st.inventory.assign(["EQP_001", "EQP_013"])
	var made := st.event_remakes(0, "EQP_001")
	var swapped := st.event_remakes(1, "EQP_013")
	var back := _reload(st)
	_check(made.size() == 3 and made.all(func(id: String) -> bool: return GearRules.qualities_of_base("EQP_001").has(id))
		and swapped.size() == 3 and not swapped.has("EQP_013") and swapped.all(func(id: String) -> bool: return GearRules.tier_of(id) == "quality")
		and back.event_remakes(0, "EQP_001") == made and back.event_remakes(1, "EQP_013") == swapped,
		"001: the 3 results never change by looking again or reloading")
	_check(st.claim_event(0, 0, {"gear": "EQP_013", "make": made[0]}) != "" and st.claim_event(0, 0, {"gear": "EQP_001", "make": "EQP_077"}) != ""
		and st.gold == 370 and st.inventory.size() == 2, "001: wrong tier or a result not offered changes nothing")
	st.leave_visit()
	st.skip_visit()
	st.leave_visit()
	_check(st.event_rolls.is_empty(), "the offered results are forgotten after leaving")
	st = _visit("event", "EVT_022")
	st.inventory.assign([PROTO, "EQP_013"])
	_check(st.event_choice_reason(1).contains("没有基础装备"), "022: the prototype and better gear do not count as basic gear")

	# 无主墓园
	st = _visit("event", "EVT_004")
	var ids := st.event_unit_ids(0)
	var fair := ids.size() == 3 and ids == _visit("event", "EVT_004").event_unit_ids(0)
	for id: String in ids:
		var row: Dictionary = RuleData.index("characters")[id]
		fair = fair and row["race"] == "亡灵" and int(row["cost"]) <= 30 and ids.count(id) == 1
	_check(fair and st.claim_event(0, 2) == "" and str(st.bench[0]["id"]) == ids[2] and st.gold == 370, "004: 3 fixed undead up to 30 gold, free")


## 站到一场打架的选项上，并开打。
func _fight(st: RunState, cell: int = 8) -> void:
	st.cell = cell
	st.enter_node()
	st.choose_option(0)
	st.begin_battle()


func _test_bets_and_ledger() -> void:
	var bets := func(id: String, i: int, win: bool, ticks: int, alive: bool) -> RunState:
		var st := _visit("event", id, 250, 4)
		st.claim_event(i, 0, {}, [])
		st.leave_visit()
		st.inventory.clear()
		_fight(st)
		st.settle_round(win, "battle", 0, {"ticks": ticks, "leader_alive": alive})
		return st
	var st: RunState = bets.call("EVT_021", 0, true, 120, true)
	_check(st.inventory.has("EQP_062") and st.last_settle["bets"][0]["won"], "swift bet: 12.0 s still wins")
	st = bets.call("EVT_021", 0, true, 121, true)
	_check(not st.inventory.has("EQP_062") and not st.last_settle["bets"][0]["won"], "swift bet: 12.1 s is too late")
	_check(RunEvents.bet_goal(st.last_settle["bets"][0]) == "12 秒内赢" and RunEvents.bet_prize(st.last_settle["bets"][0]) == "得连弩",
		"the result screen names the bet that was missed")
	st = bets.call("EVT_021", 0, false, 60, true)
	_check(not st.inventory.has("EQP_062"), "swift bet: a quick loss is still lost")
	st = bets.call("EVT_023", 1, false, 200, true)
	_check(st.inventory.has("EQP_070"), "leader bet: only the leader has to survive")
	st = bets.call("EVT_023", 1, true, 200, false)
	_check(not st.inventory.has("EQP_070"), "leader bet: lost when the leader falls")
	st = bets.call("EVT_023", 0, false, 200, true)
	_check(not st.inventory.has(PROTO) and st.pending_rewards.is_empty(), "short-handed bet: nothing for a loss")
	st = bets.call("EVT_023", 0, true, 200, true)
	var reward: Dictionary = st.pending_rewards[0]
	_check(st.inventory.count(PROTO) == 1 and reward["options"] == ["EQP_001", "EQP_003"] and st.skip_reward() == 0
		and st.pending_rewards.size() >= 1, "short-handed bet: prototype, then sword or shield; cannot be skipped")
	var back := _reload(st)
	_check(back != null and back.pending_rewards == st.pending_rewards and back.inventory == st.inventory
		and back.settle_round(true, "battle", 0, {"ticks": 1, "leader_alive": true}).is_empty(), "reloading the result screen pays no bet twice")
	_check(st.claim_reward(1) == "EQP_003" and st.deploy_cap() == st.population_cap() - 1, "shield picked")
	while not st.pending_rewards.is_empty():
		st.claim_reward(0)
	st.leave_node()
	_check(st.next_fight.is_empty() and st.deploy_cap() == st.population_cap(), "after the fight everything is back to normal")

	# 两个事件叠在一起，逛商店和休息不会清掉
	st = _visit("event", "EVT_017", 250, 3)
	st.claim_event(1)
	st.leave_visit()
	for pair: Array in [["EVT_011", 0], ["EVT_010", 1]]:
		st.route_options[0] = _quiet_option("event", pair[0])
		st.choose_option(0)
		st.claim_event(pair[1])
		st.leave_visit()
	st.route_options[0] = _quiet_option("rest")
	st.choose_option(0)
	st.skip_visit()
	st.leave_visit()
	_check(st.next_fight == {"foe_atk": 20, "team_hp_cut": 20}, "changes add up and wait for the next real fight")
	var option := st.route_options[0]
	var normal := RunRoute.build_foes(option)
	var strong := RunRoute.build_foes(option, {"foe_atk": 20, "foe_hp": 15})
	var ok := normal.size() == strong.size()
	for i in normal.size():
		ok = ok and absf(strong[i].atk - normal[i].atk * 1.2) <= 1.1 and absf(strong[i].max_hp - normal[i].max_hp * 1.15) <= 1.1 \
			and strong[i].hp == strong[i].max_hp
	_check(ok, "foes get exactly +20% attack and +15% health")

	# 积分簿
	st = _visit("event", "EVT_015", 250, 4)
	st.claim_event(0)
	var steps: Array[int] = []
	for i in 6:
		steps.append(st.hunt_next_threshold())
		st.add_hunt_points(st.hunt_next_threshold() - st.hunt_points)
	_check(steps == [12, 25, 50, 100, 140, 180], "ledger steps in the real run: %s" % str(steps))
	st = _visit("event", "EVT_015", 250, 4)
	st.hunt_ledger_signed = true
	_check(st.event_choice_reason(0) != "" and st.event_choice_reason(1) == "", "a signed ledger cannot be signed again")


# ---------------------------------------------------------------------------
# 保险与休息处
# ---------------------------------------------------------------------------

func _test_repair_and_claims() -> void:
	var st := _visit("rest")
	_check(st.is_rest() and st.gold == 370 and st.exp == 20 and st.repair_reason() == "保险完好"
		and st.rest_repair() != "" and not st.visit_done, "rest gives 100 gold; full insurance cannot be repaired")
	var paid: Array[int] = []
	var repair := func() -> String:
		st.phase = RunState.Phase.PREPARE
		st.route_options.assign([_quiet_option("rest")])
		st.route_pick = 0
		st.visit_done = false
		return st.rest_repair()
	paid.append(st.record_round(false))
	var first: String = repair.call()
	paid.append(st.record_round(false))
	var second: String = repair.call()
	paid.append(st.record_round(false))
	var third: String = repair.call()
	paid.append(st.record_round(false))
	paid.append(st.record_round(false))
	_check(first == "" and second == "" and third.contains("修过 2 次") and st.insurance_repairs == 2, "insurance repaired at most twice a run")
	_check(paid == [100, 0, 0, 150, 200] and st.insurance == 0 and not st.defeated, "each payout only once: %s" % str(paid))
	st.record_round(false)
	_check(st.defeated, "losing with no insurance still ends the run")
	st = RunState.new()
	st.insurance = 2
	_check(st.record_round(false) == 150 and st.record_round(false) == 200, "insurance spent in an event pays nothing for that share")


func _test_rest() -> void:
	var st := _visit("rest")
	_check(st.rest_train() == "" and st.exp == 120 and st.rest_train() != "" and st.exp == 120, "training: +100 exp, once")
	st = _visit("rest")
	st.level = Economy.LEVEL_MAX
	_check(st.train_reason() == "已经满级", "training blocked at max level")

	st = _visit("rest")
	st.inventory.assign(["EQP_001"])
	_check(st.rest_forge_reason().contains("没有能锻造"), "one item: nothing to forge")
	st.inventory.assign(["EQP_001", "EQP_002"])
	st.gold = 0
	var pick := st.pair_options("EQP_001", "EQP_002")[0]
	_check(st.rest_forge_reason() == "" and st.rest_keep_options("EQP_001", "EQP_002") == ["EQP_001", "EQP_002"]
		and st.rest_forge("EQP_001", "EQP_002", pick, "") == "先选留下哪件材料" and st.inventory.size() == 2 and not st.visit_done,
		"must choose what to keep")
	_check(st.rest_forge("EQP_001", "EQP_002", pick, "EQP_002") == "" and st.gold == 0
		and st.inventory == ["EQP_002", pick] and st.visit_done, "free quality forge keeps the chosen material")
	_check(st.rest_forge("EQP_002", pick, pick, "EQP_002") != "" and st.inventory.size() == 2, "one free forge per rest")

	st = _visit("rest")
	st.inventory.assign(["EQP_003", "EQP_003"])
	pick = st.pair_options("EQP_003", "EQP_003")[0]
	_check(st.rest_keep_options("EQP_003", "EQP_003") == ["EQP_003"] and st.rest_forge("EQP_003", "EQP_003", pick, "EQP_003") == ""
		and st.inventory == ["EQP_003", pick], "two of the same: only one is used up")
	st = _visit("rest")
	st.inventory.assign(["EQP_013", "EQP_019"])
	pick = st.pair_options("EQP_013", "EQP_019")[0]
	_check(st.rest_forge("EQP_013", "EQP_019", pick, "EQP_013") == "" and st.inventory == ["EQP_013", pick]
		and GearRules.tier_of(pick) == "legend", "legend forge works too")
	st = _visit("rest")
	st.inventory.assign([PROTO, "EQP_004"])
	_check(st.rest_keep_options(PROTO, "EQP_004") == ["EQP_004"] and st.rest_forge(PROTO, "EQP_004", "EQP_042", PROTO) != ""
		and st.rest_forge(PROTO, "EQP_004", "EQP_042", "EQP_004") == "" and st.inventory == ["EQP_004", "EQP_042"],
		"class change uses up the prototype and keeps the basic item")
	st = _visit("rest")
	st.abyss_cores = 1
	st.inventory.assign([pick, "EQP_013"])
	_check(st.rest_forge_reason() != "" and st.rest_pair_check(pick, "EQP_013").contains("王冠"), "no crown in the free forge")
	st = _visit("rest", "", 1000)
	st.inventory.assign(["EQP_001", "EQP_002"])
	var gold := st.gold
	_check(st.forge_pair("EQP_001", "EQP_002", st.pair_options("EQP_001", "EQP_002")[0]) == ""
		and st.gold == gold - Economy.GEAR_QUALITY_COST and st.inventory.size() == 1 and not st.visit_done,
		"the normal forge still costs gold and both materials")


# ---------------------------------------------------------------------------
# 存档
# ---------------------------------------------------------------------------

func _reload(st: RunState) -> RunState:
	if not RunSave.write(st, SAVE):
		return null
	var res := RunSave.read(SAVE)
	if int(res["status"]) != RunSave.Status.OK:
		return null
	var out := RunState.new()
	out.from_dict(res["data"])
	return out


func _test_save() -> void:
	var st := _visit("event", "EVT_002")
	st.events_seen.assign(["EVT_002", "EVT_007"])
	st.paid_claims.assign([0])
	st.insurance_repairs = 1
	var back := _reload(st)
	_check(back != null and back.to_dict() == st.to_dict() and back.is_visit_open()
		and str(back.current_option()["event"]) == "EVT_002", "event before choosing survives a reload")
	st.claim_event(0)
	back = _reload(st)
	_check(back != null and back.to_dict() == st.to_dict() and not back.is_visit_open() and back.claim_event(1) != "",
		"event after choosing cannot be claimed again")
	st = _visit("rest")
	st.rest_train()
	back = _reload(st)
	_check(back != null and back.to_dict() == st.to_dict() and back.rest_train() != "", "rest cannot be used twice by reloading")
	st = RunState.new()
	st.start_flow(77)
	for cell in range(2, 11):
		st.cell = cell
		st.enter_node()
		back = _reload(st)
		if back == null or back.route_options != st.route_options or back.events_seen != st.events_seen:
			_check(false, "route choices survive a reload (cell %d)" % cell)
	_check(st.events_seen.size() >= 2, "route choices with events survive a reload")

	var old := _visit("rest").to_dict()
	for key: String in ["visit_done", "events_seen", "paid_claims", "insurance_repairs"]:
		old.erase(key)
	old["insurance"] = 2
	var data: Dictionary = RunSave._to_ints(JSON.parse_string(JSON.stringify(old)))
	var from_old := RunState.new()
	from_old.from_dict(data)
	_check(RunSave._valid(data) and from_old.paid_claims == [0] and from_old.events_seen.is_empty()
		and from_old.insurance_repairs == 0 and not from_old.visit_done, "old save without the new fields still loads")
	from_old.rest_repair()
	_check(from_old.insurance == 3 and from_old.record_round(false) == 0, "old save: the first payout counts as already taken")
	var bad := _visit("event", "EVT_002").to_dict()
	bad["route_options"][0]["event"] = "EVT_999"
	var bad2 := _visit("event", "EVT_002").to_dict()
	bad2["phase"] = RunState.Phase.BATTLE
	var bad3 := _visit("event", "EVT_002").to_dict()
	bad3["paid_claims"] = ["x"]
	_check(not RunSave._valid(bad) and not RunSave._valid(bad2) and not RunSave._valid(bad3), "broken event saves are refused")


func _test_save_next_fight() -> void:
	var st := _visit("event", "EVT_023", 250, 4)
	var u := _mk("CH_027")
	u.next_hp_cut = 30
	u.next_silence = true
	st.bench[0] = {"unit": u, "id": u.id, "name": "x", "cost": 50, "tex_key": "mage"}
	st.next_fight = {"foe_atk": 10}
	st.claim_event(0)
	var back := _reload(st)
	_check(back != null and back.to_dict() == st.to_dict() and back.next_fight == st.next_fight and back.next_fight["fewer_units"] == 1
		and back.next_fight["bets"][0]["pick"] == ["EQP_001", "EQP_003"], "next-fight changes and bets survive a reload")
	_check((back.bench[0]["unit"] as BattleUnit).next_hp_cut == 30 and (back.bench[0]["unit"] as BattleUnit).next_silence,
		"a unit's own price survives a reload")
	var old := st.to_dict()
	for key: String in ["next_fight", "event_rolls"]:
		old.erase(key)
	(old["bench"][0]["unit"] as Dictionary).erase("next_hp_cut")
	(old["bench"][0]["unit"] as Dictionary).erase("next_silence")
	var data: Dictionary = RunSave._to_ints(JSON.parse_string(JSON.stringify(old)))
	var from_old := RunState.new()
	from_old.from_dict(data)
	_check(RunSave._valid(data) and from_old.next_fight.is_empty() and from_old.event_rolls.is_empty()
		and (from_old.bench[0]["unit"] as BattleUnit).next_hp_cut == 0, "an older save without these fields still loads")
	var refused := true
	for bad: Variant in ["x", {"foe_atk": -5}, {"foe_atk": "10"}, {"luck": 1}, {"bets": [{"kind": "win"}]},
			{"bets": [{"kind": "win", "event": "EVT_023", "sec": 0, "equips": ["EQP_999"], "pick": []}]}]:
		var d := st.to_dict()
		d["next_fight"] = bad
		refused = refused and not RunSave._valid(d)
	var d2 := st.to_dict()
	d2["event_rolls"] = {"0/EQP_001": ["EQP_999"]}
	var d3 := st.to_dict()
	d3["pending_rewards"] = [{"source": "event", "rarity": "基础", "options": [], "skip_gold": 0}]
	_check(refused and not RunSave._valid(d2) and not RunSave._valid(d3) and RunSave._valid(st.to_dict()), "broken next-fight data is refused")


# ---------------------------------------------------------------------------
# 真场景
# ---------------------------------------------------------------------------

func _new_battle(resume: Dictionary = {}) -> Node2D:
	var b := (load(BATTLE_PATH) as PackedScene).instantiate() as Node2D
	b.run_flow = true
	b.debug_run_seed = "12345"
	b.pause_sim = true
	b.save_path = SAVE
	b.resume_data = resume
	root.add_child(b)
	await process_frame
	await process_frame
	b._tick_timer.stop()
	b._hud.set_process(false)
	return b


func _resume(b: Node2D) -> Node2D:
	b.queue_free()
	await process_frame
	var res := RunSave.read(SAVE)
	_check(int(res["status"]) == RunSave.Status.OK, "save on disk is valid")
	return await _new_battle(res["data"])


func _click(b: Node2D, pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		b._unhandled_input(ev)


func _enter(b: Node2D, cell: int, type: String, event_id: String = "", gold: int = 250) -> void:
	b._run.cell = cell
	b._run.enter_node()
	b._run.route_options[1] = _quiet_option(type, event_id)
	b._run.gold = gold
	b._start()
	b._enter_prepare()
	b._open_route_panel()
	_click(b, b._route_panel._cards[1]["rect"].get_center())


func _card(b: Node2D, i: int) -> Vector2:
	return b._choice_panel.card_rect(i).get_center()


func _run_scene_tests() -> void:
	var b := await _new_battle()
	var run: RunState = b._run
	var panel: ChoicePanel960 = b._choice_panel
	_enter(b, 3, "event", "EVT_007")
	run.inventory.clear()
	_check(run.is_event() and panel.visible and panel.card_count() == 3 and not b._route_panel.visible
		and b._units.all(func(u: BattleUnit) -> bool: return u.side == 0), "event opens the 3-choice panel, no foes on the board")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.is_event() and b._hint_text == RunFlowText.VISIT_PICK_FIRST, "cannot walk on before choosing or leaving")
	_click(b, _card(b, 1))
	_check(panel.card_count() == 2 and run.gold == 370 and not run.visit_done, "recruiting asks which unit first, nothing paid yet")
	_click(b, ChoicePanel960.SKIP_RECT.get_center())
	_check(panel.visible and panel.card_count() == 3 and not run.visit_done, "back returns to the three choices")
	b = await _resume(b)
	run = b._run
	panel = b._choice_panel
	_check(run.is_visit_open() and panel.visible and run.gold == 370, "reload reopens the same event, gold not given twice")
	_click(b, _card(b, 1))
	_click(b, _card(b, 1))
	_check(run.visit_done and not panel.visible and run.gold == 350 and str(run.bench[0]["id"]) == "CH_040",
		"picked the hunter: paid 20, unit on the bench")
	run.shop[0] = {"id": "CH_010", "tex": "skeleton", "name": "x", "cost": 10, "sold": false,
		"stats": RuleData.index("characters")["CH_010"]}
	_click(b, b._shop_card_rect(0).get_center())
	_check(run.gold == 340 and run.bench_count() == 2, "after choosing, the unit shop still works")
	b = await _resume(b)
	run = b._run
	_check(run.is_event() and not b._choice_panel.visible and run.gold == 340 and run.bench_count() == 2,
		"reload after choosing: panel stays closed, nothing given again")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.is_choosing() and run.cell == 4 and b._route_panel.is_expanded(), "next cell button walks on")

	# 选不了的变灰；卖掉角色后马上能选；三合一当场合成
	panel = b._choice_panel
	_enter(b, 4, "event", "EVT_007", 0)
	for i in RunState.BENCH_SLOTS:
		run.bench[i] = run.new_bench_entry({"id": "CH_039" if i < 2 else "CH_01%d" % (i % 3), "cost": 10, "tex": "warrior",
			"stats": RuleData.index("characters")["CH_039" if i < 2 else "CH_01%d" % (i % 3)]})
	b._refresh_visit_panel()
	_check(bool(panel._cards[1].get("disabled", false)) and str(panel._cards[1]["note"]).contains("备战席满了")
		and not bool(panel._cards[0].get("disabled", false)), "full bench greys out recruiting with the reason")
	_click(b, _card(b, 1))
	_check(panel.card_count() == 3 and b._hint_text.contains("备战席满了"), "clicking a grey card explains why")
	_click(b, ChoicePanel960.TOGGLE_RECT.get_center())
	_check(panel.is_collapsed(), "panel can be folded to see the board")
	b._sell_bench(8)
	b._refresh_visit_panel()
	_click(b, ChoicePanel960.COLLAPSED_RECT.get_center())
	_check(not panel.is_collapsed() and not bool(panel._cards[1].get("disabled", false)), "selling a unit frees the choice")
	_click(b, _card(b, 1))
	_click(b, _card(b, 0))
	var stars := run.bench.filter(func(e: Variant) -> bool: return e != null and e["id"] == "CH_039")
	_check(run.visit_done and stars.size() == 1 and (stars[0]["unit"] as BattleUnit).star == 2, "third swordsman merges at once")
	_click(b, b.SHOP_START_BTN.get_center())

	_enter(b, 5, "event", "EVT_002")
	_click(b, ChoicePanel960.SKIP_RECT.get_center())
	_check(run.visit_done and not panel.visible and run.gold == 370, "leave keeps the entry gold and closes the panel")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.cell == 6 and run.is_choosing(), "left the event")

	# 休息处
	_enter(b, 7, "rest")
	run.inventory.assign(["EQP_001", "EQP_002"])
	b._refresh_visit_panel()
	_check(panel.visible and panel.card_count() == 3 and str(panel._cards[0]["note"]).contains("保险完好")
		and bool(panel._cards[0]["disabled"]) and not bool(panel._cards[1].get("disabled", false)), "rest shows 3 cards, repair greyed out")
	_click(b, _card(b, 0))
	_check(not run.visit_done and panel.visible, "greyed repair does nothing")
	_click(b, _card(b, 1))
	var forge: ForgePanel960 = b._forge_panel
	_check(forge.visible and forge.is_rest_mode() and not panel.visible, "free forge opens the forge")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	_check(not forge.visible and panel.visible and not run.visit_done, "closing the forge returns to the rest choices")
	b._open_forge("")
	_check(forge.visible and not forge.is_rest_mode(), "the paid forge can still be opened at a rest")
	_click(b, ForgePanel960.CLOSE_RECT.get_center())
	_check(panel.visible and not forge.visible, "paid forge closed, rest choices still there")
	_click(b, _card(b, 1))
	forge.add_material("EQP_001")
	forge.add_material("EQP_002")
	var made := forge.candidate_ids()[0]
	_click(b, forge.candidate_rect(0).get_center())
	_click(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(not run.visit_done and run.inventory.size() == 2 and b._hint_text == RunFlowText.FORGE_KEEP_FIRST, "confirm without a kept material is refused")
	_click(b, forge.keep_rect(1).get_center())
	var gold := run.gold
	_click(b, ForgePanel960.CONFIRM_RECT.get_center())
	_check(run.visit_done and run.gold == gold and run.inventory == ["EQP_002", made] and not forge.visible and not panel.visible,
		"free forge done: no gold spent, chosen material kept")
	b = await _resume(b)
	run = b._run
	_check(run.is_rest() and run.visit_done and not b._choice_panel.visible and run.inventory == ["EQP_002", made], "reload after the free forge gives nothing twice")
	b._open_forge("")
	_check(not b._forge_panel.is_rest_mode(), "after the rest is used only the paid forge opens")
	b._close_forge()
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.cell == 8 and run.is_choosing(), "left the rest")
	b.queue_free()
	await process_frame
	await _run_pick_tests()
	await _run_fight_tests()
	RunSave.clear(SAVE)
	print("events: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _put(b: Node2D, id: String, cell: Vector2i) -> BattleUnit:
	return b._add_char(id, str(RuleData.index("characters")[id]["icon"]), cell.x, cell.y, RuleData.index("characters")[id])


func _unit_at(b: Node2D, u: BattleUnit) -> Vector2:
	return b._view_foot(b._units.find(u)) - Vector2(0, 20)


func _bench_at(b: Node2D, slot: int) -> Vector2:
	return b.BENCH_RECT.position + Vector2(slot * 64 + 32, 30)


func _gear_at(b: Node2D, id: String) -> Vector2:
	var ids: Array = b._inventory_rows().map(func(r: Dictionary) -> String: return str(r["id"]))
	return b._inventory_cell_rect(ids.find(id)).get_center()


func _run_pick_tests() -> void:
	var b := await _new_battle()
	var run: RunState = b._run
	var panel: ChoicePanel960 = b._choice_panel
	var ok_btn := ChoicePanel960.PROMPT_OK_RECT.get_center()
	var back_btn := ChoicePanel960.PROMPT_BACK_RECT.get_center()

	# 献出角色：提示条 → 选人 → 确定
	_enter(b, 3, "event", "EVT_003")
	var knight: BattleUnit = b._units[0]
	var wolf := _put(b, "CH_011", Vector2i(2, 2))
	wolf.equips.assign(["EQP_013"])
	run.inventory.clear()
	b._refresh_visit_panel()
	_click(b, _card(b, 0))
	_check(panel.is_prompt() and run.relics.is_empty(), "choosing a sacrifice first asks who")
	_click(b, ok_btn)
	_check(panel.is_prompt() and not run.visit_done, "confirm without a unit does nothing")
	_click(b, _unit_at(b, knight))
	_check(b._visit_pick["unit"] == null and b._hint_text.contains("20 金以上"), "a unit that does not qualify says why")
	_click(b, back_btn)
	_check(panel.visible and not panel.is_prompt() and panel.card_count() == 2, "back returns to the choices")
	_click(b, _card(b, 0))
	_click(b, _unit_at(b, wolf))
	_check(b._visit_pick["unit"] == wolf and b._units.has(wolf) and b._units.size() == 2, "unit chosen, nothing lost yet")
	b._sell_board(wolf)
	b._refresh_visit_panel()
	_check(b._visit_pick["unit"] == null and panel.is_prompt(), "selling the chosen unit clears the pick")
	wolf = _put(b, "CH_011", Vector2i(2, 2))
	wolf.equips.assign(["EQP_013"])
	run.inventory.clear()
	_click(b, _unit_at(b, wolf))
	_click(b, ok_btn)
	_check(run.visit_done and not panel.visible and not b._units.has(wolf) and b._units.size() == b._views.size()
		and run.relics == ["REL_001"] and run.inventory == ["EQP_013"], "sacrificed: off the board, gear back, relic gained")
	b = await _resume(b)
	run = b._run
	panel = b._choice_panel
	_check(b._units.size() == 1 and run.relics == ["REL_001"] and not panel.visible, "sacrifice is saved at once")
	_click(b, b.SHOP_START_BTN.get_center())

	# 升星后马上三合一
	_enter(b, 4, "event", "EVT_019")
	run.level = 4
	for i in 2:
		run.bench[i] = run.new_bench_entry({"id": "CH_039", "cost": 20, "tex": "warrior", "stats": RuleData.index("characters")["CH_039"]})
		(run.bench[i]["unit"] as BattleUnit).star = 2
	run.bench[2] = run.new_bench_entry({"id": "CH_039", "cost": 20, "tex": "warrior", "stats": RuleData.index("characters")["CH_039"]})
	b._refresh_visit_panel()
	_click(b, _card(b, 1))
	_click(b, _bench_at(b, 2))
	_click(b, ok_btn)
	var left := run.bench.filter(func(e: Variant) -> bool: return e != null)
	_check(run.visit_done and left.size() == 1 and (left[0]["unit"] as BattleUnit).star == 3 and run.next_fight == {"foe_atk": 10},
		"star up from the bench merges three 2-star units into a 3-star")
	_click(b, b.SHOP_START_BTN.get_center())

	# 换装备：选背包里的 → 看 3 件 → 选 1 件
	_enter(b, 5, "event", "EVT_001")
	run.inventory.assign(["EQP_001", "EQP_013"])
	b._refresh_visit_panel()
	_click(b, _card(b, 0))
	_click(b, _gear_at(b, "EQP_013"))
	_check(str(b._visit_pick["gear"]) == "" and b._hint_text.contains("基础装备"), "a quality item cannot be upgraded")
	_click(b, _gear_at(b, "EQP_001"))
	_click(b, ok_btn)
	var offered := panel._cards.map(func(c: Dictionary) -> String: return str(c["name"]))
	_check(not panel.is_prompt() and panel.card_count() == 3 and run.gold == 370 and run.inventory.size() == 2, "3 results shown, nothing paid yet")
	b = await _resume(b)
	run = b._run
	panel = b._choice_panel
	_check(run.is_visit_open() and panel.card_count() == 2, "reload goes back to the event's choices")
	_click(b, _card(b, 0))
	_click(b, _gear_at(b, "EQP_001"))
	_click(b, ok_btn)
	_check(panel._cards.map(func(c: Dictionary) -> String: return str(c["name"])) == offered, "the same 3 results after a reload")
	_click(b, ChoicePanel960.SKIP_RECT.get_center())
	_check(panel.is_prompt() and str(b._visit_pick["gear"]) == "EQP_001", "back from the results keeps the item chosen")
	_click(b, ok_btn)
	_click(b, _card(b, 1))
	_check(run.visit_done and run.gold == 330 and run.inventory.size() == 2 and not run.inventory.has("EQP_001")
		and b._equip_name(run.inventory[1]) == offered[1], "paid 40 and got the chosen item")
	b.queue_free()
	await process_frame


## 进事件、选好、离开，再走进下一格的第 1 个对手。
func _to_fight(b: Node2D) -> void:
	_click(b, b.SHOP_START_BTN.get_center())
	b._on_route_chosen(0)


func _finish_fight(b: Node2D, win: bool) -> void:
	b._finish_battle(win)
	b._battle_press_ms = 0
	b._settle_ms = -100000


func _run_fight_tests() -> void:
	var b := await _new_battle()
	var run: RunState = b._run
	var ok_btn := ChoicePanel960.PROMPT_OK_RECT.get_center()
	run.level = 4

	# 开战生命 -50%：换下场躲不掉，打过一场才清
	_enter(b, 3, "event", "EVT_009")
	var knight: BattleUnit = b._units[0]
	_put(b, "CH_039", Vector2i(2, 2))
	_click(b, _card(b, 0))
	_click(b, _unit_at(b, knight))
	_click(b, ok_btn)
	_check(run.visit_done and knight.next_hp_cut == 50 and b._next_fight_lines() == ["骑士上场时：开战生命 -50%"], "009: the knight carries the price")
	b._board_to_bench(knight, 0)
	_to_fight(b)
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.is_battle() and b._units.filter(func(u: BattleUnit) -> bool: return u.side == 0).all(func(u: BattleUnit) -> bool:
		return u.hp == u.max_hp), "nobody else pays for the unit on the bench")
	_finish_fight(b, true)
	_check((run.bench[0]["unit"] as BattleUnit).next_hp_cut == 50, "sitting out a fight does not clear the price")
	run.pending_rewards.clear()
	b._proceed_after_settle()
	b._on_route_chosen(0)
	b._bench_to_board(0, Vector2i(1, 1))
	_click(b, b.SHOP_START_BTN.get_center())
	var fighter: BattleUnit = b._units.filter(func(u: BattleUnit) -> bool: return u.id == "CH_001" and u.side == 0)[0]
	_check(fighter.hp == fighter.max_hp - roundi(fighter.max_hp * 0.5) and fighter.hp > 0, "on the board he starts at half health (%d/%d)" % [fighter.hp, fighter.max_hp])
	b = await _resume(b)
	run = b._run
	fighter = b._units.filter(func(u: BattleUnit) -> bool: return u.id == "CH_001" and u.side == 0)[0]
	_check(run.is_battle() and fighter.hp + fighter.damage_taken == fighter.max_hp - roundi(fighter.max_hp * 0.5), "reload in battle: same price again, not twice")
	_finish_fight(b, true)
	b = await _resume(b)
	run = b._run
	_check(run.is_settle() and run.board.all(func(s: Dictionary) -> bool: return int(s["next_hp_cut"]) == 0), "price paid after the fight")
	run.pending_rewards.clear()
	b._proceed_after_settle()

	# 全队 -20%、敌人加强；选路卡、战场、结算读档三处一致
	_enter(b, 7, "event", "EVT_010")
	_click(b, _card(b, 1))
	run.next_fight["foe_atk"] = 10
	run.next_fight["foe_hp"] = 15
	_click(b, b.SHOP_START_BTN.get_center())
	var plain := RunRoute.build_foes(run.route_options[0])
	var shown := RunRoute.build_foes(run.route_options[0], run.next_fight)
	b._on_route_chosen(0)
	var foes: Array = b._units.filter(func(u: BattleUnit) -> bool: return u.side == 1)
	var ok := foes.size() == shown.size()
	for i in foes.size():
		ok = ok and foes[i].max_hp == shown[i].max_hp and foes[i].atk == shown[i].atk and foes[i].max_hp > plain[i].max_hp
	_check(ok, "the foes on the board match the route card, stronger than normal")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(b._units.filter(func(u: BattleUnit) -> bool: return u.side == 0).all(func(u: BattleUnit) -> bool:
		return u.hp == u.max_hp - roundi(u.max_hp * 0.2)), "the whole team starts at 80%")
	_finish_fight(b, false)
	b = await _resume(b)
	run = b._run
	foes = b._units.filter(func(u: BattleUnit) -> bool: return u.side == 1)
	ok = run.is_settle() and foes.size() == shown.size()
	for i in foes.size():
		ok = ok and foes[i].max_hp == shown[i].max_hp
	_check(ok, "result screen after a reload still shows the same foes")
	run.pending_rewards.clear()
	b._proceed_after_settle()
	_check(run.next_fight.is_empty() and b._next_fight_lines().is_empty(), "back to normal after that fight")

	# 禁技能
	_enter(b, 8, "event", "EVT_021")
	var mage := _put(b, "CH_027", Vector2i(0, 1))
	_click(b, _card(b, 1))
	_click(b, _unit_at(b, mage))
	_click(b, ok_btn)
	_check(mage.next_silence and b._info_panel != null, "021: the mage is silenced for his next fight")
	_to_fight(b)
	_click(b, b.SHOP_START_BTN.get_center())
	mage = b._units.filter(func(u: BattleUnit) -> bool: return u.id == "CH_027" and u.side == 0)[0]
	mage.shield = 99999
	mage.mana = mage.max_mana
	for i in 60:
		b.sim.step()
	_check(mage.is_alive() and mage.cast_seq == 0, "full mana, still no cast in 6 seconds")
	mage.silenced = false
	for i in 60:
		if not b.sim.is_over():
			b.sim.step()
	_check(mage.cast_seq > 0, "the same mage casts as soon as the silence is lifted")
	_finish_fight(b, true)
	run.pending_rewards.clear()
	b._proceed_after_settle()

	# 少上 1 人 + 押首领
	run.cell = 8
	_enter(b, 8, "event", "EVT_023")
	run.level = 1
	run.inventory.clear()
	_click(b, _card(b, 0))
	run.next_fight["bets"].append({"event": "EVT_023", "kind": "leader", "sec": 0, "equips": ["EQP_070"], "pick": []})
	while b._board_population() < 4:
		_put(b, "CH_010", Vector2i(0, b._board_population() - 1))
	_to_fight(b)
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.is_prepare() and b._hint_text.contains("最多上 3 人"), "4 units on the board: the fight does not start")
	_check(not b._can_deploy_more(), "no more units can be added")
	b._board_to_bench(b._units.filter(func(u: BattleUnit) -> bool: return u.side == 0 and u.id == "CH_010")[0], 5)
	var boss: BattleUnit = b._units.filter(func(u: BattleUnit) -> bool: return u.side == 0 and u.id == "CH_001")[0]
	boss.equips.assign(["EQP_001", "EQP_003"])
	_check(b._bet_leader() == boss, "the unit with the most gear is marked before the fight")
	_click(b, b.SHOP_START_BTN.get_center())
	_check(run.is_battle() and b._bet_leader().id == "CH_001", "one unit fewer: the fight starts, leader locked in")
	_finish_fight(b, true)
	_check(run.inventory.has(PROTO) and run.inventory.has("EQP_070") and b._result_text.contains("做到了，得开山斧")
		and str(run.pending_rewards[0]["source"]) == "event", "both bets paid and written on the result screen")
	b._continue_after_settle()
	var panel: ChoicePanel960 = b._choice_panel
	_check(panel.visible and panel.card_count() == 2 and panel._skip_text == "", "sword or shield, no skip button")
	_click(b, _card(b, 0))
	_check(run.inventory.has("EQP_001") and (not run.pending_rewards.is_empty() or run.is_choosing()), "sword taken")

	# 积分簿：签下后结算里能看到
	run.pending_rewards.clear()
	if run.is_settle():
		b._proceed_after_settle()
	_enter(b, 4, "event", "EVT_015")
	_click(b, _card(b, 0))
	run.hunt_points = 11
	_to_fight(b)
	_click(b, b.SHOP_START_BTN.get_center())
	for u: BattleUnit in b._units:
		if u.side == 1:
			u.hp = 0
			b.sim._handle_death(u, b._units[0])
	_finish_fight(b, true)
	_check(run.hunt_points >= 12 and b._result_text.contains("→ %d" % run.gold) and b._result_text.contains("积分簿 +") and b._result_text.contains("积分簿奖励 +50 金"),
		"ledger points and the 50 gold show on the result screen")
	b.queue_free()
	await process_frame
