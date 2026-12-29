# -*- coding: utf-8 -*-
## 正式流程整局试算：几种打法自动打完一局，看通关率和每格胜率；对手、经济、战斗都用正式代码。
## 数值背景见 docs/run_flow_design.md §4。改 data/routes.json、encounters.json 后用它复查。
## 运行：
##   godot --headless --path . --quit-after 3000 -s res://scripts/dev/sim_run_flow.gd -- mode=eval runs=100
##   mode=eval   整局；only=0..9 只跑一种打法（可并行）
##   mode=check  每支队伍在每一格的胜率（正常玩，普通/困难）；from=1 to=12
##   mode=calib  反推每支队伍该用多大强度才达到目标胜率；tn=95 th=75
extends SceneTree

const MELEE_ROWS := [1, 2, 0, 3]
const VAL := {10: 10.0, 20: 14.0, 30: 18.0, 50: 24.0, 100: 34.0, 200: 36.0}
const SMUL := [1.0, 1.8, 2.8]
const PREF := ["EQP_068", "EQP_069", "EQP_062", "EQP_019", "EQP_071", "EQP_057", "EQP_056", "EQP_028", "EQP_070", "EQP_024", "EQP_046", "EQP_050", "EQP_007"]

var chars: Array = []
var cb: Dictionary = {}
var syn: Array = []
var eff: Array = []
var pool: Array = []
var cli: Dictionary = {}
var fights := 0


func _initialize() -> void:
	chars = RuleData.table("characters")
	syn = RuleData.table("synergies")
	eff = RuleData.table("effects")
	for r: Dictionary in chars:
		cb[str(r["id"])] = r
		if str(r["id"]) in Economy.SHOP_HIDDEN_IDS:
			continue
		pool.append({"id": str(r["id"]), "rarity": str(r["rarity"]), "cost": int(r["cost"])})
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			var kv := a.split("=", true, 1)
			cli[kv[0]] = kv[1]
	var t0 := Time.get_ticks_msec()
	match str(cli.get("mode", "eval")):
		"calib": _per_cell(true)
		"eval": _eval()
		"check": _per_cell(false)
	print("fights=", fights, " ms=", Time.get_ticks_msec() - t0)
	quit(0)


# ---------------------------------------------------------------- 战斗

func _unit(id: String, star: int, x: int, y: int, eq: Array) -> BattleUnit:
	var u := BattleUnit.from_row(cb[id], 0, x, y)
	u.id = id
	u.star = star
	u.max_hp = maxi(1, roundi(u.max_hp * Economy.star_hp_mult(star)))
	u.hp = u.max_hp
	u.atk = roundi(u.atk * Economy.star_atk_mult(star))
	for e: Variant in eq:
		u.equips.append(str(e))
	return u


func _apply_syn(res: EffectResolver, units: Array, side_units: Array) -> void:
	for s: Dictionary in SynergyCalculator.active(side_units, syn, chars, []):
		for tok: String in str(s.get("effect_id", "")).split("|", false):
			var row := res.effect_row(tok)
			if row.is_empty() or str(row.get("target", "")) == "self":
				continue
			res.apply(tok, "s%d:%s" % [side_units[0].side, s.get("id", "")], {"units": units, "owner": side_units[0], "bounds": Rect2i(0, 0, 8, 4)})


## board: [[id, star, x, y, [eq]]]
func fight(board: Array, foes: Array[BattleUnit], battle_seed: int) -> Dictionary:
	fights += 1
	if board.is_empty():
		return {"win": false, "tick": 0}
	var sim := BattleSim.new(battle_seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(eff)
	sim.resolver = res
	sim.before_action = res.refresh_conditions
	sim.event_sink = func(ev: String, p: Dictionary) -> void: res.fire(ev, p)
	for r: BattleRule in [EquipRules.new(), RuneRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(),
			CurseRules.new(), BloodRules.new(), UndeadRules.new(), RelicRules.new(), OrcRules.new(), HuntRules.new(),
			ArcaneRules.new(), ArrowRules.new()]:
		sim.rules.append(r)
	var a: Array[BattleUnit] = []
	for b: Array in board:
		a.append(_unit(b[0], b[1], b[2], b[3], b[4]))
	var all: Array = a + foes
	for u: BattleUnit in all:
		sim.add_unit(u)
	_apply_syn(res, all, a)
	_apply_syn(res, all, foes)
	res.refresh_conditions()
	sim.start_battle()
	while not sim.is_over() and sim.tick < BattleSim.MAX_TICKS:
		sim.step()
		res.tick()
		sim.process_pending_deaths()
		res.refresh_conditions()
	var w := sim.side_alive(1) == 0 and sim.side_alive(0) > 0
	var tk := sim.tick
	sim.event_sink = Callable()
	sim.before_action = Callable()
	return {"win": w, "tick": tk, "timeout": tk >= BattleSim.MAX_TICKS}


# ---------------------------------------------------------------- 玩家策略

var _uid := 0


func _new(id: String) -> Dictionary:
	_uid += 1
	return {"id": id, "star": 1, "u": _uid}


func _val(o: Dictionary) -> float:
	return float(VAL[int(cb[o["id"]]["cost"])]) * SMUL[int(o["star"]) - 1]


var syn_w := 1.0


func _score(team: Array) -> float:
	var s := 0.0
	var cnt := {}
	var seen := {}
	for o: Dictionary in team:
		s += _val(o)
		if seen.has(o["id"]):
			continue
		seen[o["id"]] = true
		for k: String in ["race", "class"]:
			var n := str(cb[o["id"]][k])
			cnt[n] = int(cnt.get(n, 0)) + 1
	var melee := 0
	for o: Dictionary in team:
		if int(cb[o["id"]]["range"]) <= 1:
			melee += 1
	if team.size() >= 4 and melee < 2:
		s -= 15.0
	for r: Dictionary in syn:
		var n := str(r["name_zh"])
		var tier := 0
		for t in range(1, 6):
			var c := str(r.get("tier%d_count" % t, ""))
			if c != "" and int(cnt.get(n, 0)) >= int(float(c)):
				tier = t
		s += [0.0, 9.0, 21.0, 34.0, 45.0, 55.0][tier] * syn_w
	return s


func _best_team(owned: Array, cap: int) -> Array:
	if owned.size() <= cap:
		return owned.duplicate()
	var sorted := owned.duplicate()
	sorted.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _val(p) > _val(q))
	var team: Array = sorted.slice(0, cap)
	var rest: Array = sorted.slice(cap)
	var cur := _score(team)
	var improved := true
	while improved:
		improved = false
		for i in team.size():
			for j in rest.size():
				var t2 := team.duplicate()
				t2[i] = rest[j]
				var sc := _score(t2)
				if sc > cur + 0.01:
					rest[j] = team[i]
					team = t2
					cur = sc
					improved = true
	return team


func _merge(owned: Array) -> void:
	var again := true
	while again:
		again = false
		for star in [1, 2]:
			var g := {}
			for o: Dictionary in owned:
				if int(o["star"]) == star:
					if not g.has(o["id"]):
						g[o["id"]] = []
					g[o["id"]].append(o)
			for id: String in g:
				if g[id].size() >= 3:
					owned.erase(g[id][1])
					owned.erase(g[id][2])
					g[id][0]["star"] = star + 1
					again = true
					break
			if again:
				break


func _copies(owned: Array, id: String) -> int:
	var n := 0
	for o: Dictionary in owned:
		if o["id"] == id and int(o["star"]) == 1:
			n += 1
	return n


func _probs(level: int) -> Array:
	for row: Dictionary in RuleData.table("probabilities"):
		if int(row["level"]) == level:
			return [int(row["p_common"]), int(row["p_good"]), int(row["p_excellent"]), int(row["p_hero"]), int(row["p_legend"]), int(row["p_myth"])]
	return []


func _roll(run: RunState) -> void:
	run.roll_shop_weighted(pool, _probs(run.level))


func _xp(run: RunState) -> bool:
	if run.level >= 6 or not run.spend(50):
		return false
	run.add_exp(50)
	return true


func _sell(run: RunState, owned: Array, o: Dictionary) -> void:
	owned.erase(o)
	run.gain(Economy.sell_refund(int(cb[o["id"]]["cost"]), int(o["star"])))
	run.return_copies_to_pool(o["id"], int(o["star"]))


## 只买最贵的：先升级，再买买得起的最贵的；满了就把最便宜的换掉。不用装备、不看羁绊、不挑站位。
func _shop_greedy(run: RunState, owned: Array) -> void:
	while run.gold >= 150 and run.level < 6:
		_xp(run)
	for tries in 8:
		var again := true
		while again:
			again = false
			var bi := -1
			for i in run.shop.size():
				var c := run.shop_card(i)
				if c.is_empty() or int(c["cost"]) > run.gold:
					continue
				if bi < 0 or int(c["cost"]) > int(run.shop_card(bi)["cost"]):
					bi = i
			if bi >= 0:
				var c2 := run.shop_card(bi)
				if owned.size() >= run.population_cap():
					var low: Dictionary = owned[0]
					for o: Dictionary in owned:
						if _val(o) < _val(low):
							low = o
					if float(VAL[int(c2["cost"])]) <= _val(low):
						break
					_sell(run, owned, low)
				run.spend(int(c2["cost"]))
				run.mark_sold(bi)
				owned.append(_new(str(c2["id"])))
				_merge(owned)
				again = true
		if run.gold < 60:
			return
		run.spend(25)
		_roll(run)


## 正常玩：先铺满人口，按回合升级，留对子、凑羁绊、穿装备、锻几件优质。
func _shop_normal(run: RunState, owned: Array, r: int, forge: bool) -> void:
	var reserve := 0 if r >= 9 or r <= 3 else 50
	for tries in 10:
		_buy_good(run, owned)
		if owned.size() >= run.population_cap():
			while run.gold >= 50 and ((r >= 3 and run.level < 2) or (r >= 6 and run.level < 3)):
				_xp(run)
		if forge and r >= 4 and run.gold >= 40 + reserve:
			_forge(run)
		if run.gold < 45 + reserve:
			break
		run.spend(25)
		_roll(run)
	_buy_good(run, owned)


func _buy_good(run: RunState, owned: Array) -> void:
	var again := true
	while again:
		again = false
		var base := _score(_best_team(owned, run.population_cap()))
		var bi := -1
		var bg := 0.0
		for i in run.shop.size():
			var c := run.shop_card(i)
			if c.is_empty() or int(c["cost"]) > run.gold:
				continue
			var o2 := owned.duplicate(true)
			o2.append(_new(str(c["id"])))
			_merge(o2)
			var gain := _score(_best_team(o2, run.population_cap())) - base
			if _copies(owned, str(c["id"])) == 1:
				gain += 5.0
			gain -= float(c["cost"]) * 0.1
			if gain > bg:
				bg = gain
				bi = i
		if bi >= 0 and bg > 1.0:
			var c2 := run.shop_card(bi)
			run.spend(int(c2["cost"]))
			run.mark_sold(bi)
			owned.append(_new(str(c2["id"])))
			_merge(owned)
			again = true
			var team := _best_team(owned, run.population_cap())
			while owned.size() > run.population_cap() + 5:
				var low: Dictionary = {}
				for o: Dictionary in owned:
					if team.has(o):
						continue
					if low.is_empty() or _val(o) < _val(low):
						low = o
				if low.is_empty():
					break
				_sell(run, owned, low)


func _forge(run: RunState) -> void:
	for b in ["EQP_001", "EQP_006", "EQP_002", "EQP_003", "EQP_005", "EQP_004"]:
		if run.inventory.has(b):
			var opts := run.forge_options(b)
			for p: String in PREF:
				if opts.has(p):
					run.forge_quality(b, p)
					return


func _board(run: RunState, owned: Array, smart: bool) -> Array:
	var team := _best_team(owned, run.population_cap()) if smart else owned.slice(0, run.population_cap())
	var out: Array = []
	if not smart:
		for i in team.size():
			out.append([team[i]["id"], int(team[i]["star"]), 2 - int(i / 4.0), i % 4, []])
		return out
	var m := 0
	var g := 0
	for o: Dictionary in team:
		if int(cb[o["id"]]["range"]) <= 1:
			out.append([o["id"], int(o["star"]), 3 - int(m / 4.0), MELEE_ROWS[m % 4], []])
			m += 1
		else:
			out.append([o["id"], int(o["star"]), int(g / 4.0), MELEE_ROWS[g % 4], []])
			g += 1
	var by_atk := out.duplicate()
	by_atk.sort_custom(func(p: Array, q: Array) -> bool: return _dps(p) > _dps(q))
	var by_hp := out.duplicate()
	by_hp.sort_custom(func(p: Array, q: Array) -> bool: return _tank(p) > _tank(q))
	var by_cast := out.duplicate()
	by_cast.sort_custom(func(p: Array, q: Array) -> bool: return _caster(p) > _caster(q))
	for e: String in run.inventory:
		var fam := e
		var row: Dictionary = RuleData.index("equipment").get(e, {})
		if str(row.get("forge_from", "")) != "":
			fam = str(row["forge_from"])
		var order: Array = by_atk
		if fam == "EQP_003":
			order = by_hp
		elif fam in ["EQP_004", "EQP_005"]:
			order = by_cast
		for u: Array in order:
			if u[4].size() < 3:
				u[4].append(e)
				break
	return out


func _dps(b: Array) -> float:
	var r: Dictionary = cb[b[0]]
	return float(r["atk"]) * SMUL[b[1] - 1] / float(r["atk_speed"]) * (1.2 if int(r["range"]) > 1 and int(r["mana"]) == 0 else 1.0)


func _tank(b: Array) -> float:
	var r: Dictionary = cb[b[0]]
	return float(r["hp"]) * SMUL[b[1] - 1] * (1.0 if int(r["range"]) <= 1 else 0.5)


func _caster(b: Array) -> float:
	var r: Dictionary = cb[b[0]]
	return (1000.0 if int(r["mana"]) > 0 and int(r["range"]) > 1 else 0.0) + float(r["atk"]) * SMUL[b[1] - 1]


# ---------------------------------------------------------------- 路线

## 返回一局结果。shop=normal|noforge|greedy|idle  route=normal|hard|mix  tank=故意先输几场
func play(run_seed: int, shop: String, route: String, tank: int = 0, until: int = 13, boards: Array = []) -> Dictionary:
	syn_w = 0.0 if shop == "casual" else 1.0
	var run := RunState.new()
	run.rng.seed = run_seed * 7919 + 13
	run.reset()
	run.init_card_pool(pool)
	_roll(run)
	var owned: Array = [_new("CH_001")]
	var pos := Vector2i(1, 1)
	var last := ""
	var won_boss := false
	var losses := 0
	var rounds: Array = []
	var golds: Array = []
	var node := 0
	while pos != Vector2i.ZERO:
		node += 1
		var r := pos.y
		if r == until:
			break
		var opts := RunRoute.options(run_seed, pos.x, pos.y, last)
		var pick: Dictionary = opts[0]
		var want := "normal"
		if route == "hard" or (route == "mix" and run.insurance >= 2 and run.win_streak >= 1):
			want = "hard"
		for o: Dictionary in opts:
			if str(o["tier"]) == want:
				pick = o
				break
		if losses < tank:
			pass
		elif shop == "greedy":
			_shop_greedy(run, owned)
		elif shop != "idle":
			_shop_normal(run, owned, r, shop == "normal")
		var bd := _board(run, owned, shop != "greedy" and shop != "idle")
		var win := false
		if losses >= tank:
			var f := fight(bd, RunRoute.build_foes(pick), RunRoute.battle_seed(run_seed, node))
			win = bool(f["win"])
			rounds.append([r, pick["tier"], win, int(f["tick"]), run.level, owned.size()])
		else:
			rounds.append([r, pick["tier"], false, 0, run.level, owned.size()])
		run.begin_battle()
		run.settle_round(win, str(pick["type"]), int(pick["reward_gold"]))
		golds.append(run.gold)
		if not win:
			losses += 1
		if run.is_defeated():
			return {"clear": false, "end": r, "losses": losses, "log": rounds, "gold": golds}
		won_boss = win and pick["type"] == RunRoute.TYPE_BOSS
		pos = RunRoute.next_cell(pos.x, pos.y)
		if pos == Vector2i.ZERO:
			return {"clear": won_boss, "end": r, "losses": losses, "log": rounds, "gold": golds}
		run.advance_round()
		last = str(RunRoute.encounter(pick["encounter"])["theme"])
		_roll(run)
	# until：把当前回合买完后的棋盘交出去
	if shop == "greedy":
		_shop_greedy(run, owned)
	else:
		_shop_normal(run, owned, pos.y, shop == "normal")
	boards.append(_board(run, owned, shop != "greedy"))
	return {"clear": false, "end": pos.y, "losses": losses, "log": rounds, "gold": golds}


# ---------------------------------------------------------------- 模式

func _option(enc: Dictionary, tier: String, power: float) -> Dictionary:
	return {"type": "battle", "tier": tier, "encounter": enc["id"], "power": power}


func _rate(boards: Array, enc: Dictionary, tier: String, power: float) -> float:
	var w := 0
	for i in boards.size():
		if fight(boards[i], RunRoute.build_foes(_option(enc, tier, power)), 5000 + i * 31)["win"]:
			w += 1
	return 100.0 * w / boards.size()


func _find(boards: Array, enc: Dictionary, tier: String, target: float) -> float:
	var lo := 0.3
	var hi := 3.0
	for it in 7:
		var mid := sqrt(lo * hi)
		if _rate(boards, enc, tier, mid) >= target:
			lo = mid
		else:
			hi = mid
	return sqrt(lo * hi)


## 正常玩打到第 r 格时的棋盘；提前出局的那些局不算。
func _boards_at(r: int, runs: int) -> Array:
	var boards: Array = []
	for s in runs:
		play(s + 501, "normal", "normal", 0, r, boards)
	return boards


func _per_cell(calib: bool) -> void:
	var runs := int(cli.get("runs", "40"))
	for r in range(int(cli.get("from", "1")), int(cli.get("to", "12")) + 1):
		var row := RunRoute.cell_row(1, r)
		var boards := _boards_at(r, runs)
		var tiers: Array = ["boss"] if r == RunRoute.cell_count(1) else ["normal", "hard"]
		var line := "R%d" % r
		for e: Dictionary in RuleData.table("encounters"):
			if str(e["pool"]) != str(row["pool"]):
				continue
			var vals := PackedStringArray()
			for tier: String in tiers:
				if calib:
					vals.append("%.2f" % _find(boards, e, tier, float(cli.get("th" if tier == "hard" else "tn", "75" if tier == "hard" else "95"))))
				else:
					vals.append("%.0f" % _rate(boards, e, tier, float(row["power"])))
			line += " %s:%s" % [e["name_zh"], "/".join(vals)]
		print(line)


func _eval() -> void:
	var runs := int(cli.get("runs", "100"))
	var cases := [
		["正常玩/走普通", "normal", "normal", 0], ["正常玩/稳了才走困难", "normal", "mix", 0], ["正常玩/总走困难", "normal", "hard", 0],
		["正常玩不锻造/走普通", "noforge", "normal", 0],
		["只买最贵/走普通", "greedy", "normal", 0], ["只买最贵/总走困难", "greedy", "hard", 0],
		["什么都不买", "idle", "normal", 0], ["先故意输3场再正常玩", "normal", "normal", 3], ["先故意输1场再正常玩", "normal", "normal", 1], ["新手（不看羁绊不锻造）/走普通", "casual", "normal", 0], ["新手/总走困难", "casual", "hard", 0],
	]
	if cli.has("only"):
		cases = [cases[int(cli["only"])]]
	for c: Array in cases:
		var clear := 0
		var flawless := 0
		var loss := 0
		var wr := {}
		var lv := {}
		var tk := 0
		var tn := 0
		var gs := {}
		var ends := {}
		var maxt := 0
		var tmo := 0
		for s in runs:
			var res := play(s + 1001, c[1], c[2], c[3])
			if res["clear"]:
				clear += 1
				if res["losses"] == 0:
					flawless += 1
			else:
				ends[res["end"]] = int(ends.get(res["end"], 0)) + 1
			loss += int(res["losses"])
			for i in res["log"].size():
				var L: Array = res["log"][i]
				var key := int(L[0])
				if not wr.has(key):
					wr[key] = [0, 0]
				wr[key][1] += 1
				if L[2]:
					wr[key][0] += 1
				lv[key] = float(lv.get(key, 0.0)) + float(L[4])
				tk += int(L[3])
				tn += 1
				maxt = maxi(maxt, int(L[3]))
				if int(L[3]) >= BattleSim.MAX_TICKS:
					tmo += 1
				gs[key] = float(gs.get(key, 0.0)) + float(res["gold"][i])
		var t1 := ""
		for k: int in wr:
			t1 += " %d:%.0f" % [k, 100.0 * wr[k][0] / wr[k][1]]
		var t2 := ""
		for k: int in lv:
			t2 += " %.1f" % (float(lv[k]) / wr[k][1])
		var t3 := ""
		for k: int in gs:
			t3 += " %.0f" % (float(gs[k]) / wr[k][1])
		print("%s  通关%.0f%% 全胜%.0f%% 平均输%.2f 均时%.1fs 超时%d\n   各格胜率%s\n   等级%s\n   战后金币%s\n   出局格%s" % [c[0], 100.0 * clear / runs, 100.0 * flawless / runs, float(loss) / runs, float(tk) / tn / 10.0, tmo, t1, t2, t3, str(ends)])
