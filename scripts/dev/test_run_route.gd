# -*- coding: utf-8 -*-
## 路线与对手单测：抽三选一、走格子、对手强度、数据校验。
## godot --headless --path . -s res://scripts/dev/test_run_route.gd
extends SceneTree

const SEEDS := 200

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _initialize() -> void:
	_test_options()
	_test_seeds()
	_test_foes()
	_test_walk()
	_test_check_data()
	print("run route: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _tiers(opts: Array[Dictionary]) -> Array:
	return opts.map(func(o: Dictionary) -> String: return str(o["tier"]))


func _test_options() -> void:
	var distinct := true
	var layout := true
	var ready_only := true
	var gold := true
	var elite_limits := true
	for s in SEEDS:
		for cell in range(1, 13):
			var opts := RunRoute.options(s, 1, cell)
			var layout_ok := true
			if cell == 12:
				layout_ok = opts.size() == 1 and str(opts[0]["type"]) == "boss" \
					and str(opts[0]["tier"]) == "boss"
			elif cell == 11:
				layout_ok = opts.map(func(o: Dictionary) -> String: return str(o["type"])) == ["battle", "shop", "rest"]
			elif cell == 6:
				layout_ok = _tiers(opts) == ["elite", "elite", "elite"]
			else:
				layout_ok = opts.size() == 3 and str(opts[0]["type"]) == "battle" and str(opts[0]["tier"]) == "normal"
				for i in range(1, 3):
					var type := str(opts[i]["type"])
					if type == "rest":
						layout_ok = layout_ok and cell == 7 and i == 1
					elif type == "shop":
						layout_ok = layout_ok and cell in [3, 4, 5]
					elif type != "battle":
						layout_ok = false
				for o: Dictionary in opts:
					if str(o["tier"]) != "normal" and str(o["tier"]) != "elite":
						layout_ok = false
			if cell in [1, 2, 11]:
				for o2: Dictionary in opts:
					if str(o2["tier"]) == "elite":
						layout_ok = false
			layout = layout and layout_ok
			if cell in [3, 4, 5, 7, 8, 9, 10]:
				var has_elite := 0
				for o3: Dictionary in opts:
					if str(o3["tier"]) == "elite":
						has_elite += 1
				if has_elite > 1:
					elite_limits = false
			var themes: Dictionary = {}
			var row_cell: Dictionary = RunRoute.cell_row(1, cell)
			for o4: Dictionary in opts:
				if str(o4["type"]) in ["battle", "boss"]:
					themes[RunRoute.encounter(str(o4["encounter"])).get("theme", "")] = true
				ready_only = ready_only and RunRoute.TYPES_READY.has(str(o4["type"]))
				var want_gold := RunRoute.quiet_gold(str(o4["type"]))
				if str(o4["type"]) in ["battle", "boss"]:
					want_gold = int(row_cell.get("win_gold", 0)) + RunRoute.reward_gold(str(o4["tier"]))
				gold = gold and int(o4["reward_gold"]) == want_gold
			distinct = distinct and themes.size() == opts.filter(func(o: Dictionary) -> bool:
				return str(o["type"]) in ["battle", "boss"]).size()
	var win_gold_layout := true
	for wcell in range(1, 13):
		var wrow: Dictionary = RunRoute.cell_row(1, wcell)
		if wcell <= 3:
			if not wrow.has("win_gold") or int(wrow.get("win_gold", -1)) < 0:
				win_gold_layout = false
		elif wrow.has("win_gold"):
			win_gold_layout = false
	_check(layout, "layout: first card always a normal fight, shop in 3-5 and 11, rest in 7 and 11, cell 6 three elites, 12 boss")
	_check(distinct, "options never share a theme (quiet places excluded)")
	_check(ready_only, "only ready types drawn")
	_check(gold, "battle options add row win_gold; shop 50, rest 100; no hard reward")
	_check(win_gold_layout, "only cells 1-3 carry non-negative win_gold")
	_check(elite_limits, "at most one random elite per cell")
	_check(str(RunRoute.options(7, 1, 12)[0]["encounter"]) == RunMaps.pick_boss(7, 1, "MAP_CELLAR"), "cell 12 is the boss")

	var seen: Dictionary = {}
	for s in SEEDS:
		for o: Dictionary in RunRoute.options(s, 1, 8):
			seen[o["encounter"]] = true
	_check(seen.size() == 3, "all 3 teams of a pool show up")

	var repeated := false
	for s in SEEDS:
		var first: Dictionary = RunRoute.options(s, 1, 8, "墓穴")[0]
		repeated = repeated or RunRoute.encounter(str(first["encounter"]))["theme"] == "墓穴"
	_check(not repeated, "last fought theme comes last")
	_check(RunRoute.options(1, 9, 9).is_empty(), "missing cell gives no options")


func _test_seeds() -> void:
	var big := 4611686018427387905
	_check(RunRoute.options(big, 1, 3) == RunRoute.options(big, 1, 3), "same seed, same options")
	var differs := 0
	for s in SEEDS:
		if RunRoute.options(s, 1, 3) != RunRoute.options(s + 1, 1, 3):
			differs += 1
	_check(differs > SEEDS * 0.9, "neighbour seeds give different options")
	var battle: Dictionary = {}
	for s in 20:
		for i in range(1, 37):
			battle[RunRoute.battle_seed(s, i)] = true
			battle[RunRoute.options_seed(s, 1, i)] = true
	_check(battle.size() == 20 * 36 * 2, "battle and option seeds never collide")


func _test_foes() -> void:
	var opt := {"type": "battle", "tier": "normal", "encounter": "ENC_S1_C2", "power": 1.0}
	var normal := RunRoute.build_foes(opt)
	opt["tier"] = "hard"
	var hard := RunRoute.build_foes(opt)
	_check(normal.size() == 5 and normal.all(func(u: BattleUnit) -> bool: return u.side == 1 and u.star == 1),
		"normal team: 5 one-star foes")
	_check(hard[0].star == 2 and hard.slice(1).all(func(u: BattleUnit) -> bool: return u.star == 1),
		"hard only upgrades the leader")
	# 影豹 165 生命 / 26 攻击，本队修正 0.85
	_check(normal[0].max_hp == roundi(165 * 0.85) and normal[0].atk == roundi(26 * 0.85), "adj applied")
	_check(hard[0].max_hp == roundi(165 * 1.8 * 0.85) and hard[0].hp == hard[0].max_hp, "leader star multiplier applied")
	_check(normal[0].skill_id == "SKL_035", "foes keep their skills")
	opt["power"] = 2.0
	_check(RunRoute.build_foes(opt)[1].max_hp == roundi(95 * 2.0 * 0.85), "power applied")

	var boss := RunRoute.build_foes(RunRoute.options(1, 1, 12, "", "", "MAP_CELLAR", "ENC_CELLAR_HYDRA")[0])
	var scale := float(RunRoute.cell_row(1, 12)["power"]) * float(RunRoute.encounter("ENC_CELLAR_HYDRA")["adj"])
	_check(boss[0].id == "MON_002" and boss[0].footprint == 2 and boss[0].max_hp == roundi(1200 * scale)
		and boss[0].atk == roundi(80 * scale), "boss is a 2x2 hydra, 1200/80 times the strength of cell 12")
	_check(boss.size() == 4 and boss[1].star == 2, "boss has 3 two-star guards")


func _test_walk() -> void:
	_check(RunRoute.cell_count(1) == 12, "stage 1 has 12 cells")
	_check(RunRoute.next_cell(1, 1) == Vector2i(1, 2), "walk to next cell")
	_check(RunRoute.next_cell(1, 12) == Vector2i.ZERO, "nothing after stage 1 yet")
	# 临时加第 2 段：只加数据就能接着走
	var routes := RuleData.table("routes")
	var extra: Dictionary = RunRoute.cell_row(1, 1).duplicate(true)
	extra["id"] = "RTE_2_01"
	extra["stage"] = 2
	routes.append(extra)
	_check(RunRoute.options(5, 2, 1).is_empty(), "stage 2 has nothing to draw without a map")
	var maps := RuleData.table("maps")
	var extra_map: Dictionary = RunMaps.row("MAP_CELLAR").duplicate(true)
	extra_map["stage"] = 2
	maps.append(extra_map)
	_check(RunRoute.next_cell(1, 12) == Vector2i(2, 1), "stage 2 follows once its rows exist")
	_check(RunRoute.options(5, 2, 1).size() == 3, "stage 2 draws options")
	maps.pop_back()
	routes.pop_back()


func _errors(routes: Array, encounters: Array) -> Array[String]:
	return RunRoute.check_data(routes, encounters, RuleData.index("characters"))


func _test_check_data() -> void:
	var routes := RuleData.table("routes")
	var encounters := RuleData.table("encounters")
	_check(_errors(routes, encounters).is_empty(), "shipped tables are valid")
	for type: String in ["event", "forge", "typo"]:
		var bad := routes.duplicate(true)
		bad[0]["slots"][0]["type"] = type
		_check(_errors(bad, encounters).size() == 1, "slot type '%s' is rejected" % type)
	var bad_unit := encounters.duplicate(true)
	bad_unit[0]["units"][0]["id"] = "CH_999"
	_check(_errors(routes, bad_unit).size() == 1, "unknown unit is rejected")
	var few := encounters.filter(func(e: Dictionary) -> bool: return not str(e["id"]) in ["ENC_CELLAR_A1"])
	_check(_errors(routes, few).size() == 2, "too few themes for the slots is rejected")
	var bad_wg_neg := routes.duplicate(true)
	bad_wg_neg[0]["win_gold"] = -1
	var bad_wg_float := routes.duplicate(true)
	bad_wg_float[0]["win_gold"] = 1.5
	var bad_wg_str := routes.duplicate(true)
	bad_wg_str[0]["win_gold"] = "80"
	var ok_wg_zero := routes.duplicate(true)
	ok_wg_zero[0]["win_gold"] = 0
	_check(_errors(bad_wg_neg, encounters).size() == 1
		and _errors(bad_wg_neg, encounters)[0].contains("win_gold")
		and _errors(bad_wg_float, encounters).size() == 1
		and _errors(bad_wg_str, encounters).size() == 1
		and _errors(ok_wg_zero, encounters).is_empty(),
		"win_gold must be a non-negative integer")
