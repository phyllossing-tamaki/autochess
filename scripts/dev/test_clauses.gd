# -*- coding: utf-8 -*-
## 阶段 3 第 1 步：第 6 格必打精英、遗物 3 选 1、条款（抽取、规则、存档、顶栏下面的显示条）。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_clauses.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const SAVE := "user://test_clauses_save.json"
const JOINT := "CLS_003"
const SURCHARGE := "CLS_006"

## 每套阵容：[角色 id]，覆盖全部羁绊。
const BOARDS := {
	"empty": [],
	"undead": ["CH_010", "CH_017", "CH_021", "CH_036"],
	"warlock": ["CH_016", "CH_008", "CH_033"],
	"orc": ["CH_004", "CH_009", "CH_019", "CH_042"],
	"guard": ["CH_001", "CH_006", "CH_017", "CH_050"],
	"demon": ["CH_016", "CH_026", "CH_045"],
	"mage": ["CH_003", "CH_020", "CH_048"],
	"assassin": ["CH_004", "CH_011", "CH_046"],
	"ranger": ["CH_002", "CH_014", "CH_030"],
	"dwarf": ["CH_005", "CH_046", "CH_047", "CH_025"],
	"grave": ["CH_004", "CH_009", "CH_010", "CH_021"],
}

var _pass := 0
var _fail := 0


func _initialize() -> void:
	RunSave.clear(SAVE)
	_test_route()
	_test_clause_data()
	_test_clause_pick()
	_test_relic_pick()
	_test_settle_queue()
	_test_claims()
	_test_hunt_relic_overlap()
	_test_save()
	_test_apply()
	_test_life()
	_test_joint()
	_run_scene_tests()


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _board(name: String) -> Array:
	return (BOARDS[name] as Array).map(func(id: String) -> Dictionary: return {"id": id, "equips": []})


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _state(cell: int, tier: String, board: Array, s: int) -> RunState:
	var st := RunState.new()
	st.start_flow(s)
	st.cell = cell
	st.route_options.assign([{"type": "boss" if tier == "boss" else "battle", "tier": tier,
		"encounter": "ENC_S1_BOSS" if tier == "boss" else "ENC_S1_C2", "power": 1.0, "reward_gold": 0}])
	st.route_pick = 0
	st.board = board
	st.phase = RunState.Phase.PREPARE
	st.begin_battle()
	return st


func _types(st: RunState) -> Array:
	return st.pending_rewards.map(func(r: Dictionary) -> String: return RunState.reward_type(r))


# ---------------------------------------------------------------------------
# 路线
# ---------------------------------------------------------------------------

func _test_route() -> void:
	var ok := true
	var power := float(RunRoute.cell_row(1, 6)["slots"][0]["power"])
	for s in 1000:
		var opts := RunRoute.options(s, 1, 6)
		var themes: Dictionary = {}
		for o: Dictionary in opts:
			ok = ok and str(o["type"]) == "battle" and str(o["tier"]) == "elite" and is_equal_approx(float(o["power"]), power)
			themes[RunRoute.encounter(str(o["encounter"]))["theme"]] = true
		ok = ok and opts.size() == 3 and themes.size() == 3 and opts == RunRoute.options(s, 1, 6)
	_check(ok, "cell 6: 3 different elites at their own power, same seed same result (1000 seeds)")


# ---------------------------------------------------------------------------
# 条款数据和抽取
# ---------------------------------------------------------------------------

func _test_clause_data() -> void:
	var rows := RuleData.table("clauses")
	var syn := RuleData.table("synergies")
	_check(rows.size() == 8 and RunClauses.check_data(rows, syn).is_empty(), "8 clauses, table valid")
	var cases := {
		"key": func(c: Dictionary) -> void: c["key"] = "typo",
		"kind": func(c: Dictionary) -> void: c["kind"] = "x",
		"params missing": func(c: Dictionary) -> void: c["params"] = {},
		"text number": func(c: Dictionary) -> void: c["params"]["amount"] = 16,
		"fits": func(c: Dictionary) -> void: c["fits"] = ["守誓"],
		"need": func(c: Dictionary) -> void: c["need"] = {"没有": 1},
	}
	for name: String in cases:
		var bad := rows.duplicate(true)
		(cases[name] as Callable).call(bad[0])
		_check(not RunClauses.check_data(bad, syn).is_empty(), "bad clause rejected: %s" % name)
	var gold_ok := rows.all(func(c: Dictionary) -> bool:
		return int(c["sign_gold"]) == (50 if str(c["kind"]) == "gold" else 0))
	_check(gold_ok, "gold clauses pay 50 on signing, battle clauses pay nothing")


func _test_clause_pick() -> void:
	var seen: Dictionary = {}
	var shape := true
	var first := true
	var useless := false
	for name: String in BOARDS:
		var board := _board(name)
		var counts := SynergyCalculator.count_traits(board, RuleData.table("characters"))
		var active := SynergyCalculator.active(board, RuleData.table("synergies"), RuleData.table("characters")).map(
			func(s: Dictionary) -> String: return str(s["name_zh"]))
		for s in 100:
			var got := RunClauses.pick_three(board, [], [], _rng(s))
			var uniq: Dictionary = {}
			for id: String in got:
				uniq[id] = true
				seen[id] = true
			shape = shape and got.size() == 3 and uniq.size() == 3
			if got.has(JOINT) and RunClauses.trait_count(counts, "术士") < 3:
				useless = true
			if got.has(SURCHARGE) and RunClauses.trait_count(counts, "法师") + RunClauses.trait_count(counts, "恶魔") < 1:
				useless = true
			if not active.is_empty():
				first = first and (RunClauses.row(got[0])["fits"] as Array).any(
					func(f: String) -> bool: return active.has(f))
	_check(shape, "always 3 different clauses")
	_check(first, "first clause matches an active synergy")
	_check(not useless, "useless clauses never offered")
	_check(seen.size() == 8, "all 8 clauses reachable")
	var owned := ["CLS_001", "CLS_002", "CLS_004"]
	var no_dup := true
	for s in 100:
		for id: String in RunClauses.pick_three(_board("guard"), owned, [], _rng(s)):
			no_dup = no_dup and not owned.has(id)
	_check(no_dup, "signed clauses never offered again")
	_check(RunClauses.signs_after(1, 6) and not RunClauses.signs_after(1, 5) and not RunClauses.signs_after(1, 12),
		"sign after round 6 only (nothing after round 12 in a 12-round run)")


# ---------------------------------------------------------------------------
# 遗物抽取
# ---------------------------------------------------------------------------

func _test_relic_pick() -> void:
	_check(RunRelics.ready_ids().size() == 13, "13 finished relics, blank rows excluded")
	var chars_ok := true
	var used: Dictionary = {}
	for id: String in RunRelics.ready_ids():
		chars_ok = chars_ok and RunRelics.ICON_CHARS.has(id) and not used.has(RunRelics.icon_char(id))
		used[RunRelics.icon_char(id)] = true
	_check(chars_ok, "every relic has its own icon character")
	var seen: Dictionary = {}
	var first_seen: Dictionary = {}
	var first := true
	var shape := true
	for name: String in BOARDS:
		for s in 200:
			var got := RunRelics.pick_three(_board(name), [], ["REL_006"], _rng(s))
			var uniq: Dictionary = {}
			for id: String in got:
				uniq[id] = true
				seen[id] = true
			shape = shape and got.size() == 3 and uniq.size() == 3 and not got.has("REL_006")
			first = first and RunRelics.unusable_reason(got[0], _board(name), []) == ""
			first_seen[got[0]] = true
	_check(shape, "always 3 different relics, never an owned one")
	_check(first, "first relic is usable")
	_check(seen.size() == 12 and first_seen.size() == 12, "every relic reachable, also as a first card (%d)" % first_seen.size())
	_check(RunRelics.unusable_reason("REL_011", _board("orc"), []) == "没有法师"
		and RunRelics.unusable_reason("REL_011", _board("mage"), []) == "", "relic reason follows the board")
	_check(RunRelics.unusable_reason("REL_013", _board("orc"), [RuneRules.CROWN_ID]) == ""
		and RunRelics.unusable_reason("REL_006", [], []) == "", "crown in bag or no requirement counts as usable")
	_check(RunRelics.pick_three([], [], RunRelics.ready_ids(), _rng(1)).is_empty(), "all owned: nothing to pick")


# ---------------------------------------------------------------------------
# 结算队列
# ---------------------------------------------------------------------------

func _test_settle_queue() -> void:
	var st := _state(6, "elite", _board("guard"), 11)
	var settle := st.settle_round(true, "battle", 0)
	_check(_types(st) == ["equip", "relic", "clause"] and bool(settle["relic_choice"]) and bool(settle["clause_choice"]),
		"cell 6 win: gear, relic, clause in order")
	st = _state(6, "elite", _board("guard"), 11)
	settle = st.settle_round(false, "battle", 0)
	_check(_types(st) == ["clause"] and not bool(settle["relic_choice"]), "cell 6 loss: clause only")
	st = _state(6, "elite", _board("guard"), 11)
	st.insurance = 0
	st.settle_round(false, "battle", 0)
	_check(st.is_defeated() and st.pending_rewards.is_empty(), "out of the run at cell 6: nothing")
	st = _state(4, "elite", _board("guard"), 11)
	st.settle_round(true, "battle", 0)
	_check(_types(st) == ["equip"], "random elite elsewhere: no relic")
	st = _state(12, "boss", _board("guard"), 11)
	st.settle_round(true, "boss", 0)
	_check(st.pending_rewards.is_empty(), "round 12 is the end: no clause")
	# 积分簿的装备在结算之后才加，也要排在遗物、条款前面
	st = _state(6, "elite", _board("guard"), 11)
	st.settle_round(true, "battle", 0)
	st._add_reward("hunt", "优质")
	_check(_types(st) == ["equip", "equip", "relic", "clause"], "ledger gear goes before relic and clause")
	# 旧存档停在第 6 格、选项还是旧的普通战：照样能签条款
	st = _state(6, "normal", _board("guard"), 11)
	st.settle_round(true, "battle", 0)
	_check(_types(st) == ["clause"], "old save on cell 6 normal fight: clause, no relic")
	# 同一种子结果一样
	var a := _state(6, "elite", _board("orc"), 77)
	var b := _state(6, "elite", _board("orc"), 77)
	a.settle_round(true, "battle", 0)
	b.settle_round(true, "battle", 0)
	_check(a.pending_rewards == b.pending_rewards, "same seed, same options")
	# 1000 局里 13 个遗物、8 条条款都能拿到
	var relics: Dictionary = {}
	var clauses: Dictionary = {}
	var names := BOARDS.keys()
	for s in 1000:
		var run := _state(6, "elite", _board(names[s % names.size()]), 5000 + s)
		run.settle_round(true, "battle", 0)
		run.claim_reward(0)
		run.claim_reward(s % 3)
		run.claim_reward(s % 3)
		relics[run.relics[0]] = true
		clauses[run.clauses[0]] = true
	_check(relics.size() == 13 and clauses.size() == 8, "1000 runs reach all relics (%d) and clauses (%d)" % [
		relics.size(), clauses.size()])


func _test_claims() -> void:
	var st := _state(6, "elite", _board("undead"), 21)
	st.settle_round(true, "battle", 0)
	var relic := str(st.pending_rewards[1]["options"][2])
	st.claim_reward(0)
	var inv := st.inventory.size()
	_check(st.claim_reward(2) == relic and st.relics == [relic] and st.inventory.size() == inv, "relic goes to relics, not the bag")
	_check(st.skip_reward() == 0 and st.pending_rewards.size() == 1 and not st.leave_node(), "clause cannot be skipped")
	st.pending_rewards[0]["options"] = ["CLS_002", "CLS_001", "CLS_004"]
	var gold := st.gold
	st.claim_reward(0)
	_check(st.clauses == ["CLS_002"] and st.gold == gold + 50 and st.claim_reward(0) == "" and st.gold == gold + 50,
		"gold clause pays 50 once")
	_check(st.leave_node() and st.cell == 7, "after the clause the run goes on")
	st = _state(6, "elite", _board("undead"), 21)
	st.settle_round(true, "battle", 0)
	st.claim_reward(0)
	gold = st.gold
	_check(st.skip_reward() == 40 and st.gold == gold + 40 and st.relics.is_empty(), "skipping the relic gives 40 gold")
	st.reset()
	_check(st.clauses.is_empty(), "reset clears clauses")


func _test_hunt_relic_overlap() -> void:
	var st := _state(6, "elite", _board("assassin"), 31)
	st.settle_round(true, "battle", 0)
	st.pending_rewards[1]["options"] = [RunState.HUNT_RELIC_ID, "REL_005", "REL_006"]
	st._grant_hunt_reward(2)
	var opts: Array = st.pending_rewards[1]["options"]
	_check(st.relics == [RunState.HUNT_RELIC_ID] and opts.size() == 3 and not opts.has(RunState.HUNT_RELIC_ID),
		"ledger relic is removed from the pending relic choice")


# ---------------------------------------------------------------------------
# 存档
# ---------------------------------------------------------------------------

func _raw(data: Dictionary) -> int:
	RunSave.clear(SAVE)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t", false, true))
	f.close()
	return int(RunSave.read(SAVE)["status"])


func _test_save() -> void:
	var st := _state(6, "elite", [], 41)
	st.clauses.append("CLS_004")
	st.settle_round(true, "battle", 0)
	_check(RunSave.write(st, SAVE), "write mid-choice")
	var loaded := RunState.new()
	loaded.from_dict(RunSave.read(SAVE)["data"])
	_check(loaded.pending_rewards == st.pending_rewards and loaded.clauses == ["CLS_004"]
		and loaded.relics == st.relics, "pending relic and clause survive a reload")
	var old := st.to_dict()
	old.erase("clauses")
	old["pending_rewards"] = [old["pending_rewards"][0]]
	_check(_raw(old) == RunSave.Status.OK, "old save without the new fields is readable")
	var from_old := RunState.new()
	from_old.clauses.append("CLS_001")
	from_old.from_dict(RunSave.read(SAVE)["data"])
	_check(from_old.clauses.is_empty() and _types(from_old) == ["equip"], "old save: no clauses, reward counts as gear")
	var bad := st.to_dict()
	bad["pending_rewards"][1]["type"] = "typo"
	_check(_raw(bad) == RunSave.Status.BROKEN, "unknown reward type rejected")
	bad = st.to_dict()
	bad["pending_rewards"][1]["options"] = ["EQP_001"]
	_check(_raw(bad) == RunSave.Status.BROKEN, "relic reward with gear id rejected")
	bad = st.to_dict()
	bad["pending_rewards"][2]["options"] = []
	_check(_raw(bad) == RunSave.Status.BROKEN, "clause reward without options rejected (would get stuck)")
	bad = st.to_dict()
	bad["clauses"] = [1]
	_check(_raw(bad) == RunSave.Status.BROKEN, "clauses must be strings")
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 规则
# ---------------------------------------------------------------------------

func _unit(id: String, side: int, x: int, y: int, equips: Array = []) -> BattleUnit:
	var u := BattleUnit.from_row(RuleData.index("characters")[id], side, x, y)
	u.id = id
	u.equips.assign(equips)
	return u


func _dummy(side: int, x: int, y: int, hp: int = 1000) -> BattleUnit:
	var u := BattleUnit.new("DUMMY%d%d" % [x, y], side)
	u.x = x
	u.y = y
	u.max_hp = hp
	u.hp = hp
	u.atk = 0
	u.defense = 0
	u.max_mana = 0
	u.move_ticks = 999999
	return u


func _sim(clause_ids: Array, units: Array) -> BattleSim:
	var sim := BattleSim.new(5)
	sim.resolver = EffectResolver.new(RuleData.table("effects"))
	for r: BattleRule in [EquipRules.new(), RuneRules.new(), OathRules.new(), BloodRules.new(), CurseRules.new(), UndeadRules.new(),
			ClauseRules.new(), OrcRules.new(), HuntRules.new(), ArcaneRules.new(), ArrowRules.new()]:
		sim.rules.append(r)
	RunClauses.apply(sim.rules, clause_ids)
	for u: BattleUnit in units:
		sim.add_unit(u)
	sim.start_battle()
	return sim


func _rule(sim: BattleSim, type: Variant) -> BattleRule:
	for r: BattleRule in sim.rules:
		if is_instance_of(r, type):
			return r
	return null


func _hit(sim: BattleSim, u: BattleUnit, amount: int, src: BattleUnit = null) -> int:
	var hp := u.hp
	sim.deal_damage(src, u, amount)
	return hp - u.hp


func _lose(sim: BattleSim, kind: String, u: BattleUnit, src: BattleUnit, amount: int) -> int:
	var hp := u.hp
	match kind:
		"curse":
			sim.deal_curse_damage(src, u, amount)
		"backlash":
			sim.apply_backlash(u, amount)
		"blood":
			(_rule(sim, BloodRules) as BloodRules).pay_blood(sim, u, amount)
		"reflect":
			sim.deal_reflect_damage(src, u, amount)
	return hp - u.hp


func _test_apply() -> void:
	var a := _dummy(0, 0, 0)
	var e := _dummy(1, 6, 0)
	var sim := _sim(["CLS_001"], [a, e])
	_check(_hit(sim, a, 40, e) == 25 and _hit(sim, a, 40, e) == 40 and _hit(sim, e, 40, a) == 40,
		"免赔额: first 15 damage blocked, ours only")
	# 诅咒、反噬、献血、反伤也挡；三种加起来只免 15 点；敌方不受影响
	for kind: String in ["curse", "backlash", "blood", "reflect"]:
		a = _dummy(0, 0, 0)
		e = _dummy(1, 6, 0)
		sim = _sim(["CLS_001"], [a, e])
		_check([_lose(sim, kind, a, e, 10), _lose(sim, kind, a, e, 10), _lose(sim, kind, a, e, 10)] == [0, 5, 10]
			and _lose(sim, kind, e, a, 10) == 10, "免赔额: blocks %s, ours only" % kind)
		sim = _sim([], [a, e])
		_check(_lose(sim, kind, a, e, 10) == 10, "no clause: %s unchanged" % kind)
	a = _dummy(0, 0, 0)
	e = _dummy(1, 6, 0)
	sim = _sim(["CLS_001"], [a, e])
	_check(_lose(sim, "blood", a, e, 6) == 0 and _hit(sim, a, 6, e) == 0 and _lose(sim, "curse", a, e, 6) == 3,
		"免赔额: one 15 point allowance shared by all sources")
	a = _dummy(0, 0, 0)
	sim = _sim(["CLS_001", SURCHARGE], [a, _dummy(1, 6, 0)])
	_lose(sim, "blood", a, null, 15 + 8)
	_check((_rule(sim, ArcaneRules) as ArcaneRules).surcharge_gold(0) == 2, "高危附加费: only counts blood really lost")
	# 分担：4 守卫替队友挨的那份，也先扣自己的免赔额
	var guards := [_unit("CH_001", 0, 0, 0), _unit("CH_006", 0, 0, 1), _unit("CH_017", 0, 0, 2), _unit("CH_050", 0, 0, 3)]
	a = _dummy(0, 1, 1)
	e = _dummy(1, 6, 0)
	sim = _sim(["CLS_001"], guards + [a, e])
	var guard_hp := guards.map(func(g: BattleUnit) -> int: return g.hp)
	var a_lost := _hit(sim, a, 55, e)
	_check(a_lost > 0 and a_lost < 40 and guards.map(func(g: BattleUnit) -> int: return g.hp) == guard_hp,
		"免赔额: guards' shared damage is blocked by their own allowance")
	a = _dummy(0, 0, 0)
	e = _dummy(1, 6, 0)
	sim = _sim(["CLS_004"], [a, _dummy(0, 0, 1), _dummy(0, 0, 2), e, _dummy(1, 6, 1), _dummy(1, 6, 2)])
	_check(_hit(sim, a, 100) == 94 and _hit(sim, e, 100) == 100, "团体险: -2% per ally, ours only")
	a = _dummy(0, 0, 0)
	e = _dummy(1, 6, 0)
	sim = _sim(["CLS_005"], [a, e])
	var hunt := _rule(sim, HuntRules) as HuntRules
	_check(is_equal_approx(hunt.execute_line_for(a, e, true), 0.08) and is_zero_approx(hunt.execute_line_for(e, a, true)),
		"悬赏条款: 8% execute line, ours only")
	var arrow := _rule(_sim(["CLS_007"], []), ArrowRules) as ArrowRules
	_check(arrow.swift_gold(0, true, 100) == 20 and arrow.swift_gold(0, true, 101) == 10
		and arrow.swift_gold(0, true, 121) == 0 and arrow.swift_gold(0, false, 50) == 0, "速胜奖: 20 / 10 / 0 gold")
	a = _dummy(0, 0, 0)
	sim = _sim([SURCHARGE], [a])
	var arcane := _rule(sim, ArcaneRules) as ArcaneRules
	arcane.on_pay_blood(sim, a, 9)
	_check(arcane.surcharge_gold(0) == 2, "高危附加费: 9 hp -> 2 gold")
	arcane.on_pay_blood(sim, a, 9999)
	_check(arcane.surcharge_gold(0) == 30, "高危附加费: capped at 30")
	# 没有矮人也按装备最多的人算
	var rich := _unit("CH_001", 0, 0, 0, ["EQP_007", "EQP_009"])
	sim = _sim(["CLS_008"], [_unit("CH_002", 0, 0, 1, ["EQP_001"]), rich])
	var rune := _rule(sim, RuneRules) as RuneRules
	_check(rune.property_payout(0) == mini(100, int(RuneRules.equip_total_price(rich) * 0.3)) and rune.property_payout(0) > 0,
		"财产险: 30%% of the best-equipped unit without dwarves (%d)" % rune.property_payout(0))
	sim = _sim([], [_dummy(0, 0, 0)])
	_check(not (_rule(sim, OathRules) as OathRules).deductible_enabled and (_rule(sim, CurseRules) as CurseRules).joint_targets == 1
		and (_rule(sim, ClauseRules) as ClauseRules).life_gold() == 0, "no clause: everything stays off")


func _kill(sim: BattleSim, u: BattleUnit) -> void:
	sim.deal_damage(null, u, 999999)
	sim.process_pending_deaths()


func _test_life() -> void:
	var a := _dummy(0, 0, 0)
	var token := _dummy(0, 0, 1)
	token.is_token = true
	var e := _dummy(1, 6, 0)
	var sim := _sim(["CLS_002"], [a, token, _dummy(0, 0, 3), e, _dummy(1, 6, 1)])
	var life := _rule(sim, ClauseRules) as ClauseRules
	_kill(sim, token)
	_kill(sim, e)
	_check(life.life_gold() == 0, "人寿险: tokens and enemies do not count")
	_kill(sim, a)
	_check(life.life_gold() == 5, "人寿险: ally death +5")
	sim.revive_now(a, 0.5)
	_kill(sim, a)
	_check(life.life_gold() == 10, "人寿险: dying again after a revive counts")
	for i in 6:
		sim.revive_now(a, 0.5)
		_kill(sim, a)
	_check(life.life_gold() == 30, "人寿险: capped at 30")
	# 史莱姆：分裂不算阵亡，2 只幼体倒下各算 1 次
	var slime := _unit("CH_012", 0, 1, 1)
	sim = _sim(["CLS_002"], [slime, _dummy(0, 0, 3), _dummy(1, 6, 1)])
	life = _rule(sim, ClauseRules) as ClauseRules
	_kill(sim, slime)
	var after_split := life.life_gold()
	for i in 3:
		sim.step()
	var babies := sim.units.filter(func(u: BattleUnit) -> bool: return u.summoned and u.is_alive())
	for baby: BattleUnit in babies:
		_kill(sim, baby)
	_check(after_split == 0 and babies.size() == 2 and life.life_gold() == 10, "人寿险: slime babies count, the split does not")


func _curse_case(clause_ids: Array, owner: int, enemies: int, stacks: int) -> Array:
	var units: Array = []
	for i in 3:
		units.append(_unit(["CH_016", "CH_008", "CH_033"][i], owner, 0, i))
	var foes: Array = []
	for i in enemies:
		foes.append(_dummy(1 - owner, 4 + i, 0))
	var sim := _sim(clause_ids, units + foes)
	var curse := _rule(sim, CurseRules) as CurseRules
	curse._add_curse(sim, foes[0], stacks, units[0])
	_kill(sim, foes[0])
	return foes.slice(1).map(func(u: BattleUnit) -> int: return curse.get_curse(u))


func _test_joint() -> void:
	_check(_curse_case([], 0, 4, 9) == [5, 0, 0], "no clause: half to the nearest one")
	_check(_curse_case([JOINT], 0, 4, 9) == [5, 5, 0], "连带责任: nearest two get half each, rounded up")
	_check(_curse_case([JOINT], 0, 2, 9) == [5], "连带责任: only one left gets one share")
	_check(_curse_case([JOINT], 1, 4, 9) == [5, 0, 0], "连带责任: enemy warlocks unaffected")


# ---------------------------------------------------------------------------
# 真场景
# ---------------------------------------------------------------------------

func _new_battle(run_flow: bool) -> Node2D:
	var b := (load(BATTLE_PATH) as PackedScene).instantiate() as Node2D
	b.run_flow = run_flow
	b.debug_run_seed = "12345" if run_flow else ""
	b.pause_sim = true
	root.add_child(b)
	await process_frame
	await process_frame
	b._tick_timer.stop()
	b._hud.set_process(false)
	return b


func _click(b: Node2D, pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		b._unhandled_input(ev)


func _to_battle(b: Node2D, cell: int) -> void:
	b._run.cell = cell
	b._run.enter_node()
	b._start()
	b._on_route_chosen(0)
	b._on_start_battle()
	b._tick_timer.stop()


func _run_scene_tests() -> void:
	var b := await _new_battle(true)
	var run: RunState = b._run
	_check(not b._hud._perks_visible(), "no relic or clause: bar hidden")
	run.relics.assign(["REL_006", "REL_011"])
	run.clauses.assign(["CLS_002"])
	_check(not b._hud._perks_visible(), "bar hidden under the open route panel")
	_to_battle(b, 7)
	_check(b._hud._perks_visible(), "bar visible in battle")
	var entries: Array = b._hud._perk_entries()
	_check(entries.size() == 3 and str(entries[0]["text"]) == "杯" and str(entries[2]["text"]) == "人寿险",
		"bar lists relics then clause names")
	b._hud._last_mouse = (entries[1]["rect"] as Rect2).get_center()
	_check(not str(b._hud._perk_tooltip().get("body", "")).contains("用不上"), "relic tooltip only says what it does")
	b._hud._last_mouse = (entries[2]["rect"] as Rect2).get_center()
	_check(str(b._hud._perk_tooltip().get("title", "")) == "人寿险", "clause tooltip")
	# 13 个遗物 + 3 条条款也放得下，不碰右栏和收起后的按钮
	run.relics.assign(RunRelics.ready_ids())
	run.clauses.assign(["CLS_002", "CLS_003", "CLS_006"])
	entries = b._hud._perk_entries()
	var end_x: float = (entries[entries.size() - 1]["rect"] as Rect2).end.x
	_check((entries[0]["rect"] as Rect2).position.x > ChoicePanel960.COLLAPSED_RECT.end.x + 4.0
		and end_x + 4.0 < b.RIGHT_RECT.position.x, "full bar fits (%.0f)" % end_x)
	# 换行：不丢字，数字不拆开，标点不在行首，每行不超宽
	var wrap_ok := true
	for table: String in ["clauses", "relics", "equipment"]:
		for row: Dictionary in RuleData.table(table):
			var text := str(row.get("effect_zh", ""))
			for width: float in [180.0, 200.0]:
				var wrapped: String = b._hud._wrap_text(text, width)
				wrap_ok = wrap_ok and wrapped.replace("\n", "").replace(" ", "") == text.replace("\n", "").replace(" ", "")
				var lines := wrapped.split("\n")
				for i in lines.size():
					wrap_ok = wrap_ok and b._hud._tw(lines[i]) <= width
					if i > 0 and lines[i] != "":
						wrap_ok = wrap_ok and not "，。；：、！？）) ".contains(lines[i][0])
						if lines[i - 1] != "":
							wrap_ok = wrap_ok and not (lines[i][0].is_valid_int() and lines[i - 1].right(1).is_valid_int())
	_check(wrap_ok, "wrapped text keeps numbers whole and punctuation off line starts")
	# 人寿险结算：开场骑士倒下 1 次
	run.relics.clear()
	run.clauses.assign(["CLS_002"])
	_to_battle(b, 7)
	_check(b._clause_rule() != null and b._clause_rule().life_enabled, "clause switched on at battle start")
	for u: BattleUnit in b._units.duplicate():
		if u.side == 0:
			b.sim.deal_damage(null, u, 999999)
	var gold := run.gold
	b._finish_battle(false)
	var settle := run.last_settle
	_check(int(settle.get("life_insurance", 0)) == 5 and b._result_text.contains("人寿险 +5 金")
		and run.gold == gold + int(settle["total_income"]) + 5, "life insurance paid on settle and shown")
	var txt: String = b._settle_text({"win": true, "bounty": 15, "surcharge": 7})
	_check(txt.contains("悬赏条款 +15 金") and txt.contains("高危附加费 +7 金"), "bounty and surcharge lines shown")
	# 道具页签
	_click(b, b.INVENTORY_ITEM_TAB_RECT.get_center())
	_check(b._inventory_tab == 0, "run flow: no item tab")
	# 结局画面
	run.relics.assign(["REL_006"])
	b._run_end.open()
	_check(b._run_end._perk_lines == ["遗物：干涸圣杯", "条款：人寿险"], "ending lists relics and clauses")
	b.queue_free()
	await process_frame
	# 试玩入口：不挂条款规则，道具页签还在
	var t := await _new_battle(false)
	_check(t._clause_rule() == null and not t._hud._perks_visible(), "trial: no clause rule, no bar")
	_click(t, t.INVENTORY_ITEM_TAB_RECT.get_center())
	_check(t._inventory_tab == 1, "trial: item tab still there")
	t.queue_free()
	await process_frame
	RunSave.clear(SAVE)
	print("clauses: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
