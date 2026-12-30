# -*- coding: utf-8 -*-
## 阶段 3 第 2 步：随机路线、事件、休息处（抽取、执行、赔付、存档、界面）。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_events.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const SAVE := "user://test_events_save.json"
const OPEN_EVENTS: Array[String] = ["EVT_002", "EVT_006", "EVT_007", "EVT_008"]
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
	_test_repair_and_claims()
	_test_rest()
	_test_save()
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
	_check(RunEvents.ready_ids() == OPEN_EVENTS, "only 002/006/007/008 are open")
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
	}
	var all_found := true
	for text: String in bad:
		if not _event_errors(bad[text]).any(func(e: String) -> bool: return e.contains(text)):
			all_found = false
			print("  missing error: ", text, " got ", _event_errors(bad[text]))
	_check(all_found, "bad choices are all reported")
	_check(_event_errors([{"title": "a", "text": "以后做", "todo": "AB"}, leave]).is_empty()
		and not RunEvents.is_ready({"choices": JSON.stringify([{"title": "a", "todo": "A"}, leave])}),
		"an unfinished choice is allowed but keeps the whole event closed")


func _test_draw() -> void:
	var undead := _board(["CH_010", "CH_027", "CH_028"])
	var hit := 0
	for s in 2000:
		if RunEvents.draw(s, 1, 3, undead, [], []) == "EVT_002":
			hit += 1
	# 75% 直接抽到 + 25% 里再随便抽到 1/4
	_check(absf(hit / 2000.0 - 0.8125) < 0.03, "undead team meets the undead event %.3f" % (hit / 2000.0))
	var plain: Dictionary = {}
	for s in 400:
		plain[RunEvents.draw(s, 1, 3, [], [], [])] = true
	_check(plain.size() == 4, "no synergy: drawn from every open event")
	var repeated := false
	for s in 200:
		repeated = repeated or RunEvents.draw(s, 1, 3, undead, [], ["EVT_002"]) == "EVT_002"
	_check(not repeated and RunEvents.draw(1, 1, 3, undead, [], OPEN_EVENTS) == "", "seen events never come back")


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
	var turned := 0
	for s in range(1, 301):
		var log := _walk(s, false)
		same = same and log == _walk(s, true)
		ok = ok and log.size() == 12
		var seen: Dictionary = {}
		for cell in log.size():
			var events: Array = (log[cell] as Array).filter(func(o: Dictionary) -> bool: return o["type"] == "event")
			if events.is_empty() and RunRoute.has_event(s, 1, cell + 1):
				turned += 1
				ok = ok and seen.size() == 4 and (log[cell] as Array).size() == 3
			for o: Dictionary in events:
				unique = unique and not seen.has(o["event"]) and OPEN_EVENTS.has(o["event"])
				seen[o["event"]] = true
	_check(ok and unique, "300 runs walk all 12 cells, no event twice in a run")
	_check(same, "using up the shop's random numbers changes no route and no event")
	_check(turned > 0, "after all 4 events are used, %d event slots became fights" % turned)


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
	RunSave.clear(SAVE)
	print("events: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
