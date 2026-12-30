# -*- coding: utf-8 -*-
## 正式流程整局试算：正式 RunState 流程（选路/商店/事件/休息处/锻造/奖励/遗物/条款/走格子）+ 战斗。
## 运行：
##   godot --headless --path . --quit-after 3000 -s res://scripts/dev/sim_run_flow.gd -- mode=eval runs=200
## 参数：mode=eval|check|calib|elite|school|items；runs；only=；from/to；seed0=；elite_pct=
##   boss_try=1.0,1.1  到 Boss 时用同一支队伍把这张图的每个 Boss 按几档强度各打一遍，赢的局数记在 led 的 boss@队伍@强度 里
##   evp=1.5  事件里要付的金币乘几倍
##   rest_forge_max=1  试算“安心锻造每局最多几次”，不写就不限
##   mode=eval   整局各打法；only= STYLES 的下标，只跑一种（可并行）
##   mode=check  每支队伍在每一格的胜率（普通/精英）；from=1 to=12
##   mode=calib  反推每支队伍该用多大强度；tn=95 th=75
##   mode=items  每件优质、传说的单件价值（同一批阵容，带和不带的胜率差；分阵容对得上和对不上）
##   mode=boss   8 套羁绊各打这张图的每个 Boss（school=下标 只算一套，p=强度，不写就用第 12 格的）
##   mode=elite  精英四档对比；mode=school 8 流派各 300 局做本流派传说
extends SceneTree

const LAST_SHOP_CELL := 11
const MELEE_ROWS := [1, 2, 0, 3]
const VAL := {10: 10.0, 20: 14.0, 30: 18.0, 50: 24.0, 100: 34.0, 200: 36.0}
const SMUL := [1.0, 1.8, 2.8]
## 熟手心里的装备价值：单带 1 件涨多少胜率 [对得上阵容, 对不上]（mode=items 实测，2026-12-30）。
const GEAR_VALUE := {
	"EQP_007": [10, 7], "EQP_008": [8, 9], "EQP_009": [14, 11], "EQP_010": [7, 6], "EQP_011": [2, 3], "EQP_012": [8, 4], "EQP_013": [14, 7], "EQP_014": [0, 0],
	"EQP_015": [9, 6], "EQP_016": [6, 3], "EQP_017": [14, 7], "EQP_018": [16, 11], "EQP_019": [7, 10], "EQP_020": [7, 8], "EQP_021": [5, 7], "EQP_022": [4, 7],
	"EQP_023": [3, 4], "EQP_024": [5, 6], "EQP_025": [8, 8], "EQP_026": [3, 2], "EQP_027": [2, 3], "EQP_028": [7, 9], "EQP_029": [6, 7], "EQP_030": [2, 3],
	"EQP_033": [13, 8], "EQP_036": [23, 17], "EQP_037": [16, 13], "EQP_038": [24, 24], "EQP_039": [5, 8], "EQP_046": [7, 5], "EQP_047": [1, 2], "EQP_048": [9, 5],
	"EQP_049": [9, 6], "EQP_050": [14, 14], "EQP_051": [7, 3], "EQP_052": [28, 26], "EQP_056": [3, 3], "EQP_057": [12, 12], "EQP_058": [17, 12], "EQP_061": [7, 4],
	"EQP_062": [9, 9], "EQP_063": [31, 24], "EQP_067": [3, 2], "EQP_068": [16, 13], "EQP_069": [12, 12], "EQP_070": [9, 9], "EQP_071": [7, 6], "EQP_072": [39, 29],
}
## 80 金大约能换来的价值；锻造、买货低于这个就不划算。
const GOLD_80_VALUE := 8.0
## 每件装备该给谁：肉盾 / 施法者；没列出的给普攻输出。
const WEAR_TANK := ["EQP_003", "EQP_010", "EQP_015", "EQP_018", "EQP_019", "EQP_020", "EQP_021", "EQP_025", "EQP_033", "EQP_037",
	"EQP_038", "EQP_039", "EQP_050", "EQP_057", "EQP_071", "EQP_072"]
const WEAR_CASTER := ["EQP_004", "EQP_005", "EQP_023", "EQP_024", "EQP_027", "EQP_030", "EQP_047", "EQP_056", "EQP_058", "EQP_061"]
const WEAR_ORDER := {"legend": 0, "quality": 1, "transform": 2, "proto": 3, "basic": 4}
## 遗物、条款值多少，和 GEAR_VALUE 同一把尺（设计稿 7.2、8.2 的实测；10 金约值 1）；用不上的遗物按 0。
const RELIC_VALUE := {
	"REL_001": 1.0, "REL_002": 8.0, "REL_003": 3.0, "REL_004": 1.0, "REL_005": 3.0, "REL_006": 12.0, "REL_007": 5.0,
	"REL_008": 7.0, "REL_009": 1.0, "REL_010": 6.0, "REL_011": 4.0, "REL_012": 3.0, "REL_013": 1.0,
}
const CLAUSE_VALUE := {
	"deductible": 2.0, "group": 3.0, "joint": 1.0, "bounty": 11.0, "swift": 9.0, "life": 10.0, "surcharge": 6.0, "property": 5.0,
}
## 阵容分（VAL、羁绊分）换成上面这把尺。
const SCORE_TO_VALUE := 0.3
## 打法配置：route=normal|elite|elite_stable|stable_shop；shop=normal|casual|greedy|idle；
## reward=smart|first|skip；forge/gear_shop/equip 为对应行为开关。
## visit：空=不去事件和休息处；mix=见到不打架的就去（稳的时候先打精英）；event / rest=专挑这一种。
## rest_forge：休息处会不会锻造，不写就跟 forge 一样。
const STYLES := [
	{"name": "熟手攒钱", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "save_mode": true, "visit": "mix"},
	{"name": "熟手只走普通", "route": "normal", "shop": "normal", "forge": true, "gear_shop": false, "reward": "smart", "equip": true, "syn": true, "tank": 0},
	{"name": "熟手有精英就打", "route": "elite", "shop": "normal", "forge": true, "gear_shop": false, "reward": "smart", "equip": true, "syn": true, "tank": 0},
	{"name": "熟手稳了才打精英", "route": "elite_stable", "shop": "normal", "forge": true, "gear_shop": false, "reward": "smart", "equip": true, "syn": true, "tank": 0},
	{"name": "熟手", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "visit": "mix"},
	{"name": "熟手不锻造", "route": "stable_shop", "shop": "normal", "forge": false, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "visit": "mix"},
	{"name": "新手", "route": "normal", "shop": "casual", "forge": false, "gear_shop": false, "reward": "first", "equip": true, "syn": false, "tank": 0, "visit": "mix"},
	{"name": "新手有精英就打", "route": "elite", "shop": "casual", "forge": false, "gear_shop": false, "reward": "first", "equip": true, "syn": false, "tank": 0, "visit": "mix"},
	{"name": "只买最贵", "route": "normal", "shop": "greedy", "forge": false, "gear_shop": false, "reward": "skip", "equip": false, "syn": true, "tank": 0},
	{"name": "什么都不买", "route": "normal", "shop": "idle", "forge": false, "gear_shop": false, "reward": "skip", "equip": false, "syn": true, "tank": 0},
	{"name": "先故意输3场", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 3, "visit": "mix"},
	{"name": "先故意输1场", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 1, "visit": "mix"},
	{"name": "熟手攒钱花满120", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "save_mode": true, "save_full": true, "visit": "mix"},
	{"name": "熟手专挑事件", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "visit": "event"},
	{"name": "熟手专去休息处", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "visit": "rest"},
	{"name": "熟手不去事件和休息处", "route": "stable_shop", "shop": "normal", "forge": true, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0},
	{"name": "新手会用休息处锻造", "route": "normal", "shop": "casual", "forge": false, "rest_forge": true, "gear_shop": false, "reward": "first", "equip": true, "syn": false, "tank": 0, "visit": "mix"},
	{"name": "新手只打架", "route": "normal", "shop": "casual", "forge": false, "gear_shop": false, "reward": "first", "equip": true, "syn": false, "tank": 0},
	{"name": "熟手专去休息处不锻造", "route": "stable_shop", "shop": "normal", "forge": false, "gear_shop": true, "reward": "smart", "equip": true, "syn": true, "tank": 0, "visit": "rest"},
]

var chars: Array = []
var cb: Dictionary = {}
var syn: Array = []
var eff: Array = []
var pool: Array = []
var cli: Dictionary = {}
var fights := 0
var syn_w := 1.0
var school_target := ""
var _uid := 0
## 这一局的遗物（和 RunState.relics 是同一个数组），算阵容分时联军名册要用。
var _relics: Array = []
## 和 run.board 同序的角色，战后按它写回永久生命和事件代价。
var _board_owned: Array = []
## 玩家做选择用的随机数，不占用正式流程的随机源。
var _pick_rng := RandomNumberGenerator.new()
## 一局里各项开销合计（买人/刷新/经验/锻造/逛店/卖装备）。
var led: Dictionary = {}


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
	_apply_elite_override()
	_apply_win_gold_override()
	_apply_power_override()
	_apply_event_price_override()
	var t0 := Time.get_ticks_msec()
	match str(cli.get("mode", "eval")):
		"calib": _per_cell(true)
		"eval": _eval()
		"check": _per_cell(false)
		"elite": _elite_modes()
		"school": _school_modes()
		"items": _item_modes()
		"boss": _boss_modes()
	print("fights=", fights, " ms=", Time.get_ticks_msec() - t0)
	quit(0)


func _apply_elite_override() -> void:
	if not cli.has("elite_pct"):
		return
	_set_elite_pct(float(cli["elite_pct"]))


func _set_elite_pct(pct: float) -> void:
	for raw: Variant in RuleData.table("routes"):
		if not (raw is Dictionary):
			continue
		var row: Dictionary = raw
		var slots_raw: Variant = row.get("slots", [])
		if not (slots_raw is Array):
			continue
		for raw_slot: Variant in (slots_raw as Array):
			if raw_slot is Dictionary and (raw_slot as Dictionary).has("elite_pct"):
				(raw_slot as Dictionary)["elite_pct"] = pct


func _apply_win_gold_override() -> void:
	if not cli.has("win_gold"):
		return
	var val := int(float(str(cli["win_gold"])))
	for raw: Variant in RuleData.table("routes"):
		if raw is Dictionary and (raw as Dictionary).has("win_gold"):
			(raw as Dictionary)["win_gold"] = val


## 先试数值再写进表：pw=6:0.95,e6:1.15（e 开头是那一格精英自己的强度）；adj=ENC_S1_D3:1.1
func _apply_power_override() -> void:
	for part: String in str(cli.get("pw", "")).split(",", false):
		var kv := part.split(":")
		var row := RunRoute.cell_row(1, int(kv[0].trim_prefix("e")))
		if not kv[0].begins_with("e"):
			row["power"] = float(kv[1])
			continue
		for slot: Dictionary in row["slots"]:
			if str(slot.get("tier", "")) == RunRoute.TIER_ELITE:
				slot["power"] = float(kv[1])
	for part: String in str(cli.get("adj", "")).split(",", false):
		var kv := part.split(":")
		RunRoute.encounter(kv[0])["adj"] = float(kv[1])


func _apply_event_price_override() -> void:
	if not cli.has("evp"):
		return
	for event: Dictionary in RuleData.table("events"):
		if str(event.get("choices", "")) == "":
			continue
		var list: Array = JSON.parse_string(str(event["choices"]))
		for choice: Dictionary in list:
			if choice.has("cost_gold"):
				choice["cost_gold"] = roundi(float(choice["cost_gold"]) * float(cli["evp"]))
		event["choices"] = JSON.stringify(list)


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


func _apply_syn(res: EffectResolver, units: Array, side_units: Array, relics: Array = []) -> void:
	for s: Dictionary in SynergyCalculator.active(side_units, syn, chars, relics):
		for tok: String in str(s.get("effect_id", "")).split("|", false):
			var row := res.effect_row(tok)
			if row.is_empty() or str(row.get("target", "")) == "self":
				continue
			res.apply(tok, "s%d:%s" % [side_units[0].side, s.get("id", "")], {"units": units, "owner": side_units[0], "bounds": Rect2i(0, 0, 8, 4)})


## board: [[id, star, x, y, [eq], perm_hp, perm_hp_relic, next_hp_cut, next_silence]]，后 4 项可以不写。
## run：带上本局的遗物、条款和事件的“下一场”改动，规则顺序和 battle_960 一致；不传就是只比阵容和装备。
func fight(board: Array, foes: Array[BattleUnit], battle_seed: int, run: RunState = null) -> Dictionary:
	fights += 1
	if board.is_empty():
		return {"win": false, "tick": 0}
	var sim := BattleSim.new(battle_seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(eff)
	sim.resolver = res
	sim.before_action = res.refresh_conditions
	sim.event_sink = func(ev: String, p: Dictionary) -> void: res.fire(ev, p)
	var relics: Array = run.relics.duplicate() if run != null else []
	var relic_rules := RelicRules.new()
	relic_rules.set_side_relics(0, relics)
	sim.relics_by_side[0] = relics
	for r: BattleRule in [EquipRules.new(), RuneRules.new(), HumanRules.new(), OathRules.new(), VitalityRules.new(),
			CurseRules.new(), BloodRules.new(), UndeadRules.new(), relic_rules]:
		sim.rules.append(r)
	var event_rules := EventRules.new()
	if run != null:
		sim.rules.append(ClauseRules.new())
		event_rules.team_hp_cut = int(run.next_fight.get("team_hp_cut", 0))
		sim.rules.append(event_rules)
	for r: BattleRule in [MonsterRules.new(), OrcRules.new(), HuntRules.new(), ArcaneRules.new(), ArrowRules.new()]:
		sim.rules.append(r)
	if run != null:
		RunClauses.apply(sim.rules, run.clauses)
	var a: Array[BattleUnit] = []
	for b: Array in board:
		var mine := _unit(b[0], b[1], b[2], b[3], b[4])
		if b.size() > 5:
			mine.perm_hp = int(b[5])
			mine.perm_hp_relic = int(b[6])
			mine.next_hp_cut = int(b[7])
			mine.next_silence = bool(b[8])
		a.append(mine)
	var all: Array = a + foes
	for u: BattleUnit in all:
		sim.add_unit(u)
	_apply_syn(res, all, a, relics)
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
	var out := {"win": w, "tick": tk, "timeout": tk >= BattleSim.MAX_TICKS}
	if run != null:
		out["units"] = a
		out["report"] = {"ticks": tk, "leader_alive": event_rules.leader_alive(sim)}
		out["hunt_points"] = 0
		out["gold"] = _battle_gold(sim, w, out)
	return out


## 战斗里挣的钱（悬赏、点金手套、各条款），算法和 battle_960._finish_battle 一样；顺便记下狩猎积分。
func _battle_gold(sim: BattleSim, win: bool, out: Dictionary) -> Dictionary:
	var gold := {}
	for r: BattleRule in sim.rules:
		if r is HuntRules:
			var hunt := r as HuntRules
			out["hunt_points"] = hunt.battle_points(0)
			if hunt.bounty_enabled:
				gold["bounty"] = hunt.bounty_gold(0)
		elif r is ArcaneRules:
			gold["surcharge"] = (r as ArcaneRules).surcharge_gold(0)
		elif r is EquipRules:
			gold["glove"] = (r as EquipRules).glove_gold(0)
		elif r is ArrowRules:
			gold["swift"] = (r as ArrowRules).swift_gold(0, win, sim.tick)
		elif r is RuneRules and not win and (r as RuneRules).property_insurance_enabled:
			gold["property"] = (r as RuneRules).property_payout(0)
		elif r is ClauseRules:
			gold["life"] = (r as ClauseRules).life_gold()
	return gold


# ---------------------------------------------------------------- 玩家策略

func _new(id: String) -> Dictionary:
	_uid += 1
	return {"id": id, "star": 1, "u": _uid, "equips": [], "perm_hp": 0, "perm_hp_relic": 0, "cut": 0, "silence": false}


func _val(o: Dictionary) -> float:
	return float(VAL[int(cb[o["id"]]["cost"])]) * SMUL[int(o["star"]) - 1]


func _score(team: Array) -> float:
	var s := 0.0
	var cnt := {}
	var seen := {}
	for o: Dictionary in team:
		s += _val(o)
		if seen.has(o["id"]):
			continue
		seen[o["id"]] = true
		if school_target != "" and _char_matches_school(str(o["id"]), school_target):
			s += 12.0
		for k: String in ["race", "class"]:
			var n := str(cb[o["id"]][k])
			cnt[n] = int(cnt.get(n, 0)) + 1
	if _relics.has(SynergyCalculator.RELIC_HUMAN_BOOK):
		cnt["人族"] = int(cnt.get("人族", 0)) + 1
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


func _char_matches_school(id: String, school: String) -> bool:
	if not cb.has(id):
		return false
	var row: Dictionary = cb[id]
	var rs := str(GearRules.SYNERGY_SCHOOL.get(str(row.get("race", "")), ""))
	var cs := str(GearRules.SYNERGY_SCHOOL.get(str(row.get("class", "")), ""))
	return rs == school or cs == school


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
					(g[o["id"]] as Array).append(o)
			for id: String in g:
				var group: Array = g[id]
				if group.size() >= 3:
					var keep: Dictionary = group[0]
					owned.erase(group[1])
					owned.erase(group[2])
					keep["star"] = star + 1
					# 和 RunState.merge_unit_equips 一样：永久生命和事件代价取最高的，合成躲不掉。
					for donor: Dictionary in [group[1], group[2]]:
						for k: String in ["perm_hp", "perm_hp_relic", "cut"]:
							keep[k] = maxi(int(keep[k]), int(donor[k]))
						keep["silence"] = bool(keep["silence"]) or bool(donor["silence"])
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


func _note_gold(key: String, amount: int) -> void:
	led[key] = int(led.get(key, 0)) + amount


func _xp(run: RunState, min_keep: int = 0) -> bool:
	if run.level >= 6 or run.gold < 50 + min_keep:
		return false
	if not run.spend(50):
		return false
	_note_gold("xp", 50)
	run.add_exp(50)
	return true


func _sell(run: RunState, owned: Array, o: Dictionary) -> void:
	owned.erase(o)
	for e: Variant in (o.get("equips", []) as Array):
		run.inventory.append(str(e))
	(o["equips"] as Array).clear()
	var refund := Economy.sell_refund(int(cb[o["id"]]["cost"]), int(o["star"]))
	run.gain(refund)
	_note_gold("unit", -refund)
	run.return_copies_to_pool(o["id"], int(o["star"]))


func _shop_greedy(run: RunState, owned: Array) -> void:
	while run.gold >= 150 and run.level < 6:
		_xp(run)
		_sync_board(run, owned, false)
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
					_sync_board(run, owned, false)
				run.spend(int(c2["cost"]))
				_note_gold("unit", int(c2["cost"]))
				run.mark_sold(bi)
				owned.append(_new(str(c2["id"])))
				_merge(owned)
				_sync_board(run, owned, false)
				again = true
		if run.gold < 60:
			return
		run.spend(25)
		_note_gold("reroll", 25)
		_roll(run)


func _shop_normal(run: RunState, owned: Array, r: int, forge: bool, school_override: String, ctx: Dictionary, min_keep: int = 0) -> void:
	var reserve := 0 if min_keep > 0 or r >= 9 or r <= 3 else 50
	for tries in 10:
		_buy_good(run, owned, min_keep)
		if owned.size() >= run.population_cap():
			while run.gold >= 50 + min_keep and ((r >= 3 and run.level < 2) or (r >= 6 and run.level < 3)):
				_xp(run, min_keep)
				_sync_board(run, owned, true)
		_sync_board(run, owned, true)
		if forge and r >= 4 and run.gold >= 40 + reserve + min_keep:
			_forge(run, owned, true, school_override, ctx, min_keep)
		if run.gold < 45 + reserve + min_keep:
			break
		run.spend(25)
		_note_gold("reroll", 25)
		_roll(run)
	_buy_good(run, owned, min_keep)
	_sync_board(run, owned, true)


## 熟手攒钱前 3 回合：只买够满人口的便宜角色，总计最多 120 金；不刷新、不买经验、不锻造。
func _shop_save_early(run: RunState, owned: Array, ctx: Dictionary) -> void:
	while owned.size() < run.population_cap():
		var spent := int(ctx.get("early_spent", 0))
		if spent >= 120:
			break
		var bi := -1
		var best_cost := 999999
		for i in run.shop.size():
			var c := run.shop_card(i)
			if c.is_empty():
				continue
			var cost := int(c["cost"])
			if cost > run.gold or spent + cost > 120:
				continue
			if cost < best_cost:
				best_cost = cost
				bi = i
		if bi < 0:
			break
		var card := run.shop_card(bi)
		if not run.spend(best_cost):
			break
		_note_gold("unit", best_cost)
		run.mark_sold(bi)
		owned.append(_new(str(card["id"])))
		_merge(owned)
		ctx["early_spent"] = spent + best_cost
		_sync_board(run, owned, true)


## 前 3 回合把 120 金预算里剩下的钱也用来买有用的人。
func _shop_save_rest(run: RunState, owned: Array, ctx: Dictionary) -> void:
	var left := 120 - int(ctx.get("early_spent", 0))
	if left <= 0:
		return
	var before := run.gold
	_buy_good(run, owned, maxi(0, before - left))
	ctx["early_spent"] = int(ctx.get("early_spent", 0)) + before - run.gold


func _buy_good(run: RunState, owned: Array, min_keep: int = 0) -> void:
	var again := true
	while again:
		again = false
		var base := _score(_best_team(owned, run.population_cap()))
		var bi := -1
		var bg := 0.0
		for i in run.shop.size():
			var c := run.shop_card(i)
			if c.is_empty() or int(c["cost"]) > run.gold - min_keep:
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
			_note_gold("unit", int(c2["cost"]))
			run.mark_sold(bi)
			owned.append(_new(str(c2["id"])))
			# 先合成再看放不放得下：和游戏里“备战席满了，凑成三张就直接升星”一样。
			_merge(owned)
			_sync_board(run, owned, true)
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
				_sync_board(run, owned, true)


func _team_for(run: RunState, owned: Array, smart: bool) -> Array:
	if smart:
		return _best_team(owned, run.deploy_cap())
	return owned.slice(0, run.deploy_cap())


func _layout(team: Array, smart: bool) -> Array:
	var out: Array = []
	if team.is_empty():
		return out
	if not smart:
		for i in team.size():
			out.append([2 - int(float(i) / 4.0), i % 4])
		return out
	var m := 0
	var g := 0
	for o: Dictionary in team:
		if int(cb[o["id"]]["range"]) <= 1:
			out.append([3 - int(float(m) / 4.0), MELEE_ROWS[m % 4]])
			m += 1
		else:
			out.append([int(float(g) / 4.0), MELEE_ROWS[g % 4]])
			g += 1
	return out


func _snapshot_stats(row: Dictionary, star: int) -> Dictionary:
	var hp := int(row.get("hp", 1))
	var atk := int(row.get("atk", 0))
	if star > 1:
		hp = maxi(1, roundi(float(hp) * Economy.star_hp_mult(star)))
		atk = roundi(float(atk) * Economy.star_atk_mult(star))
	return {
		"hp": hp, "atk": atk, "def": int(row.get("def", 0)),
		"atk_speed": float(row.get("atk_speed", 10)), "range": int(row.get("range", 1)),
		"mana": int(row.get("mana", 0)), "skill_id": str(row.get("skill_id", "")),
		"footprint": int(row.get("footprint", 1)),
	}


## 把当前阵容（含已穿装备）写进 run.board。
func _sync_board(run: RunState, owned: Array, smart: bool) -> void:
	var team := _team_for(run, owned, smart)
	var layout := _layout(team, smart)
	var snaps: Array = []
	for i in team.size():
		var o: Dictionary = team[i]
		var id := str(o["id"])
		var row: Dictionary = cb[id]
		var eqs: Array = o.get("equips", [])
		snaps.append({
			"id": id, "tex": str(row.get("icon", "")),
			"x": int(layout[i][0]), "y": int(layout[i][1]), "star": int(o["star"]),
			"equips": eqs.duplicate(), "perm_hp": int(o["perm_hp"]), "perm_hp_relic": int(o["perm_hp_relic"]),
			"next_hp_cut": int(o["cut"]), "next_silence": bool(o["silence"]),
			"stats": _snapshot_stats(row, int(o["star"])),
		})
	run.board = snaps
	_board_owned = team


func _unequip_all(run: RunState, owned: Array) -> void:
	for o: Dictionary in owned:
		var eqs: Array = o.get("equips", [])
		for e: Variant in eqs:
			run.inventory.append(str(e))
		eqs.clear()


func _unit_from_owned(o: Dictionary) -> BattleUnit:
	var u := BattleUnit.from_row(cb[str(o["id"])], 0, 0, 0)
	u.id = str(o["id"])
	u.star = int(o["star"])
	for e: Variant in (o.get("equips", []) as Array):
		u.equips.append(str(e))
	return u


func _dps_of(o: Dictionary) -> float:
	var r: Dictionary = cb[o["id"]]
	return float(r["atk"]) * SMUL[int(o["star"]) - 1] / float(r["atk_speed"]) * (1.2 if int(r["range"]) > 1 and int(r["mana"]) == 0 else 1.0)


func _tank_of(o: Dictionary) -> float:
	var r: Dictionary = cb[o["id"]]
	return float(r["hp"]) * SMUL[int(o["star"]) - 1] * (1.0 if int(r["range"]) <= 1 else 0.5)


func _caster_of(o: Dictionary) -> float:
	var r: Dictionary = cb[o["id"]]
	return (1000.0 if int(r["mana"]) > 0 and int(r["range"]) > 1 else 0.0) + float(r["atk"]) * SMUL[int(o["star"]) - 1]


## 转职给能让某条羁绊升档的人，找不到再按血量给。
func _transform_order(run: RunState, pairs: Array, id: String) -> Array:
	var units: Array = []
	for p: Dictionary in pairs:
		units.append(p["u"])
	var base := _tier_sum(units)
	var good: Array = []
	var rest: Array = []
	for p: Dictionary in pairs:
		var u: BattleUnit = p["u"]
		if run.can_equip(u, id, units) != "" or u.equips.size() >= RunState.EQUIP_SLOTS:
			continue
		u.equips.append(id)
		if _tier_sum(units) > base:
			good.append(p)
		else:
			rest.append(p)
		u.equips.pop_back()
	return good + rest


func _tier_sum(units: Array) -> int:
	var n := 0
	for s: Dictionary in SynergyCalculator.active(units, syn, chars, _relics):
		n += int(s.get("tier", 0))
	return n


## 先发高档的，再按装备用途找人；逐件走 can_equip/equip。
func _allocate_equips(run: RunState, team: Array) -> void:
	if team.is_empty():
		return
	var pairs: Array = []
	var all_units: Array = []
	for o: Dictionary in team:
		var u := _unit_from_owned(o)
		all_units.append(u)
		pairs.append({"o": o, "u": u})
	var by_atk := pairs.duplicate()
	by_atk.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _dps_of(p["o"]) > _dps_of(q["o"]))
	var by_hp := pairs.duplicate()
	by_hp.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _tank_of(p["o"]) > _tank_of(q["o"]))
	var by_cast := pairs.duplicate()
	by_cast.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _caster_of(p["o"]) > _caster_of(q["o"]))
	var todo: Array = []
	for tier: String in WEAR_ORDER:
		for raw_e: Variant in run.inventory:
			if GearRules.tier_of(str(raw_e)) == tier:
				todo.append(str(raw_e))
	for e: String in todo:
		var order: Array = by_atk
		if e in WEAR_TANK:
			order = by_hp
		elif e in WEAR_CASTER:
			order = by_cast
		elif GearRules.tier_of(e) == "transform":
			order = _transform_order(run, pairs, e)
		for p: Dictionary in order:
			var u: BattleUnit = p["u"]
			if u.equips.size() >= RunState.EQUIP_SLOTS:
				continue
			if run.can_equip(u, e, all_units) != "":
				continue
			if run.equip(u, e, all_units):
				break
	for p: Dictionary in pairs:
		var o: Dictionary = p["o"]
		var u: BattleUnit = p["u"]
		o["equips"] = u.equips.duplicate()


## 计算本队第一流派（用真实阵容 + 全部已有装备；没有走私有方法）。
func _first_school(run: RunState) -> String:
	var active := SynergyCalculator.active(run.board, syn, chars, [])
	var owned_ids: Array = []
	for raw: Variant in run.inventory:
		owned_ids.append(str(raw))
	for raw_snap: Variant in run.board:
		if not (raw_snap is Dictionary):
			continue
		var eqs_raw: Variant = (raw_snap as Dictionary).get("equips", [])
		if eqs_raw is Array:
			for e: Variant in (eqs_raw as Array):
				owned_ids.append(str(e))
	var order := GearRules.school_order(active, owned_ids)
	return str(order[0]) if not order.is_empty() else ""


## 一件优质或传说对本队值多少；其他档位按 0。
func _gear_value(id: String, school: String) -> float:
	var v: Array = GEAR_VALUE.get(id, [])
	if v.is_empty():
		return 0.0
	return float(v[0]) if school != "" and GearRules.school_of(id) == school else float(v[1])


## 选最值钱的；target 不为空时（认准流派）先挑这个流派的。
func _pick_idx(options: Array, school: String, target: String = "") -> int:
	var best := -1
	var best_v := -1.0
	for i in options.size():
		var id := str(options[i])
		var v := _gear_value(id, school)
		if target != "" and GearRules.school_of(id) == target:
			v += 100.0
		if v > best_v:
			best_v = v
			best = i
	return best


## 背包里同一档的所有不重复配对。
func _pairs_of(run: RunState, tier: String) -> Array:
	var ids: Array = []
	for raw: Variant in run.inventory:
		if GearRules.tier_of(str(raw)) == tier:
			ids.append(str(raw))
	ids.sort()
	var out: Array = []
	var seen := {}
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var key := "%s+%s" % [ids[i], ids[j]]
			if not seen.has(key):
				seen[key] = true
				out.append([ids[i], ids[j]])
	return out


## 看一遍候选，挑最划算的传说配对 [a, b, 选哪件]；不划算返回空。
func _choose_legend(run: RunState, school: String, target: String) -> Array:
	var best: Array = []
	var best_gain := GOLD_80_VALUE if run.cell < LAST_SHOP_CELL else 0.0
	if target != "":
		best_gain = -999.0
	for p: Array in _pairs_of(run, "quality"):
		if target != "" and GearRules.school_of(p[0]) != target and GearRules.school_of(p[1]) != target:
			continue
		var opts := run.pair_options(p[0], p[1])
		var idx := _pick_idx(opts, school, target)
		if idx < 0 or (target != "" and GearRules.school_of(str(opts[idx])) != target):
			continue
		var gain := _gear_value(str(opts[idx]), school) - _gear_value(p[0], school) - _gear_value(p[1], school)
		if gain > best_gain:
			best_gain = gain
			best = [p[0], p[1], str(opts[idx])]
	return best


## 挑最值钱的优质配对；都不够好就花 10 金换一次候选，还不行先留着材料。
func _choose_quality(run: RunState, school: String, target: String, min_keep: int) -> Array:
	var need := GOLD_80_VALUE if run.cell < LAST_SHOP_CELL else 5.0
	for attempt in 2:
		var best: Array = []
		var best_v := -1.0
		for p: Array in _pairs_of(run, "basic"):
			var opts := run.pair_options(p[0], p[1])
			var idx := _pick_idx(opts, school, target)
			if idx < 0:
				continue
			var v := _gear_value(str(opts[idx]), school)
			if target != "" and GearRules.school_of(str(opts[idx])) == target:
				v += 100.0
			if v > best_v:
				best_v = v
				best = [p[0], p[1], str(opts[idx])]
		if best.is_empty() or best_v >= need:
			return best
		if attempt > 0 or not run.can_afford(Economy.GEAR_QUALITY_COST + Economy.GEAR_REFRESH_COST + min_keep):
			break
		if run.refresh_pair(best[0], best[1]) != "":
			break
		_note_gold("forge", Economy.GEAR_REFRESH_COST)
	return []


func _transform_school(transform_id: String) -> String:
	var row: Dictionary = RuleData.index("equipment").get(transform_id, {})
	var token := str(row.get("grant_trait", "")).strip_edges()
	if token == "":
		return ""
	var parts := token.split(":", true, 1)
	if parts.size() != 2:
		return ""
	return str(GearRules.SYNERGY_SCHOOL.get(parts[1].strip_edges(), ""))


func _transform_raises_tier(run: RunState, owned: Array, smart: bool, transform_id: String) -> bool:
	var team := _team_for(run, owned, smart)
	if team.is_empty():
		return false
	var units: Array = []
	for o: Dictionary in team:
		units.append(_unit_from_owned(o))
	var before := SynergyCalculator.active(run.board, syn, chars, _relics)
	var before_tiers := {}
	for s: Dictionary in before:
		before_tiers[str(s.get("id", ""))] = int(s.get("tier", 0))
	for i in team.size():
		var u: BattleUnit = units[i]
		if run.can_equip(u, transform_id, units) != "":
			continue
		if i >= run.board.size():
			continue
		var hyp: Array = run.board.duplicate(true)
		var snap: Dictionary = hyp[i]
		var eqs: Array = (snap.get("equips", []) as Array).duplicate()
		eqs.append(transform_id)
		snap["equips"] = eqs
		var after := SynergyCalculator.active(hyp, syn, chars, _relics)
		for s: Dictionary in after:
			var sid := str(s.get("id", ""))
			if int(s.get("tier", 0)) > int(before_tiers.get(sid, 0)):
				return true
	return false


func _choose_transform(run: RunState, owned: Array, smart: bool, school: String) -> Array:
	if not run.inventory.has(GearRules.PROTO_ID):
		return []
	var counts := {}
	for raw: Variant in run.inventory:
		var id := str(raw)
		if GearRules.tier_of(id) == "basic":
			counts[id] = int(counts.get(id, 0)) + 1
	var candidates: Array = []
	var order := 0
	for base: String in GearRules.basics():
		if int(counts.get(base, 0)) <= 0:
			continue
		for t: String in GearRules.transforms_of_base(base):
			if not _transform_raises_tier(run, owned, smart, t):
				continue
			var pri := 0 if school != "" and _transform_school(t) == school else 1
			candidates.append({"base": base, "id": t, "pri": pri, "order": order})
			order += 1
	if candidates.is_empty():
		return []
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["pri"]) != int(b["pri"]):
			return int(a["pri"]) < int(b["pri"])
		return int(a["order"]) < int(b["order"])
	)
	return [candidates[0]["base"], candidates[0]["id"]]


func _note_forged(run: RunState, choice: String, target_school: String, ctx: Dictionary) -> void:
	var tier := GearRules.tier_of(choice)
	_note_gold("forge", {"quality": Economy.GEAR_QUALITY_COST, "legend": Economy.GEAR_LEGEND_COST, "transform": Economy.GEAR_TRANSFORM_COST}.get(tier, 0))
	if tier == "legend" and int(ctx.get("first_legend_round", 0)) == 0:
		ctx["first_legend_round"] = run.round_num
	if target_school != "" and tier == "legend" and GearRules.school_of(choice) == target_school \
			and int(ctx.get("first_target_legend_round", 0)) == 0:
		ctx["first_target_legend_round"] = run.round_num


func _forge(run: RunState, owned: Array, smart: bool, school_override: String, ctx: Dictionary, min_keep: int = 0) -> void:
	for _guard in 20:
		_sync_board(run, owned, smart)
		var school := _first_school(run)
		var target := school_override if int(ctx.get("first_target_legend_round", 0)) == 0 else ""
		var pick: Array = []
		if run.can_afford(Economy.GEAR_LEGEND_COST + min_keep):
			pick = _choose_legend(run, school, target)
		if pick.is_empty() and run.can_afford(Economy.GEAR_TRANSFORM_COST + min_keep) and run.inventory.has(GearRules.PROTO_ID):
			var act := _choose_transform(run, owned, smart, school)
			if not act.is_empty():
				pick = [GearRules.PROTO_ID, act[0], act[1]]
		if pick.is_empty() and run.can_afford(Economy.GEAR_QUALITY_COST + min_keep):
			pick = _choose_quality(run, school, target, min_keep)
		if pick.is_empty() or run.forge_pair(str(pick[0]), str(pick[1]), str(pick[2])) != "":
			break
		_note_forged(run, str(pick[2]), school_override, ctx)


## 逛装备商店（12 格）：只买三样——值这个价的优质；配手上单件基础凑一对；能让羁绊升档的转职材料。
## 不超过预算；后 6 格没有想要的才刷新，最多 2 次。
func _shop_gear(run: RunState, owned: Array, smart: bool, school_override: String, ctx: Dictionary, min_keep: int = 0) -> void:
	if not run.is_gear_shop():
		return
	var budget := run.gold - min_keep
	var refreshes := 0
	for _guard in 20:
		var target := school_override if int(ctx.get("first_target_legend_round", 0)) == 0 else ""
		if target != "":
			_forge(run, owned, smart, school_override, ctx, min_keep)
			budget = run.gold - min_keep
			if int(ctx.get("first_target_legend_round", 0)) > 0:
				target = ""
		var pick := _gear_want(run, owned, smart, target, budget)
		if pick >= 0:
			var cost := int(run.gear_shop[pick]["cost"])
			if run.buy_gear(pick) != "":
				break
			budget -= cost
			_note_gold("gear", cost)
			_sync_board(run, owned, smart)
			continue
		if refreshes >= (4 if target != "" else 2) or budget < Economy.GEAR_SHOP_REFRESH_COST + Economy.GEAR_SHOP_QUALITY_COST:
			break
		if run.refresh_gear_shop() != "":
			break
		budget -= Economy.GEAR_SHOP_REFRESH_COST
		_note_gold("gear", Economy.GEAR_SHOP_REFRESH_COST)
		refreshes += 1


## 货架上下一件该买的下标；没有想买的返回 -1。
func _gear_want(run: RunState, owned: Array, smart: bool, target: String, budget: int) -> int:
	var school := _first_school(run)
	var basics_in: Array = []
	var target_quality := 0
	var qualities := 0
	for raw: Variant in run.inventory:
		match GearRules.tier_of(str(raw)):
			"basic":
				basics_in.append(str(raw))
			"quality":
				qualities += 1
				if target != "" and GearRules.school_of(str(raw)) == target:
					target_quality += 1
	var best := -1
	var best_v := 0.0
	for i in run.gear_shop.size():
		var item: Dictionary = run.gear_shop[i]
		if bool(item.get("sold", false)):
			continue
		var id := str(item["id"])
		var cost := int(item["cost"])
		var v := 0.0
		# 认准流派又还没做出传说：先凑“1 件本流派优质 + 1 件任意优质”，别的不买，留钱锻造。
		if target != "":
			var own := GearRules.school_of(id) == target
			if GearRules.tier_of(id) == "quality" and budget >= cost and (own if target_quality == 0 else qualities < 2):
				v = 1.0 + _gear_value(id, school)
			if v > best_v:
				best_v = v
				best = i
			continue
		match GearRules.tier_of(id):
			"basic":
				if basics_in.size() % 2 == 1 and budget >= cost + Economy.GEAR_QUALITY_COST:
					for q: String in GearRules.qualities_of_base(id):
						v = maxf(v, 30.0 + _gear_value(q, school))
			"quality":
				if budget >= cost:
					var val := _gear_value(id, school)
					if val >= GOLD_80_VALUE:
						v = val
			"proto":
				if budget >= cost + Economy.GEAR_TRANSFORM_COST and not run.inventory.has(GearRules.PROTO_ID):
					for b: String in basics_in:
						for t: String in GearRules.transforms_of_base(b):
							if v <= 0.0 and _transform_raises_tier(run, owned, smart, t):
								v = 20.0
		if v > best_v:
			best_v = v
			best = i
	return best


## 最后一家店：穿戴分完后还留在背包里、又凑不成合成材料的装备卖掉。
func _sell_spare_gear(run: RunState) -> void:
	var i := run.inventory.size() - 1
	while i >= 0:
		var price := run.gear_sell_price(run.inventory[i])
		if run.sell_gear(i) == "":
			_note_gold("gear_sell", price)
		i -= 1


func _resolve_rewards(run: RunState, owned: Array, smart: bool, reward_mode: String, school_override: String) -> void:
	while not run.pending_rewards.is_empty() and not run.is_defeated():
		var reward: Dictionary = run.pending_rewards[0]
		var opts: Array = reward.get("options", [])
		if reward_mode == "skip" and not RunState.must_pick(reward):
			run.skip_reward()
			continue
		if reward_mode != "smart":
			_note_reward(run, reward, 0)
			run.claim_reward(0)
			continue
		if RunState.reward_type(reward) != RunState.REWARD_EQUIP:
			var pick := _pick_relic(run, opts) if RunState.reward_type(reward) == RunState.REWARD_RELIC else _pick_clause(run, opts)
			if pick < 0:
				run.skip_reward()
			else:
				_note_reward(run, reward, pick)
				run.claim_reward(pick)
			continue
		_sync_board(run, owned, smart)
		var idx := _pick_idx(opts, _first_school(run), school_override)
		if idx < 0:
			run.skip_reward()
		else:
			run.claim_reward(idx)


func _note_reward(_run: RunState, reward: Dictionary, i: int) -> void:
	if RunState.reward_type(reward) != RunState.REWARD_EQUIP:
		_note_gold("get_" + str((reward["options"] as Array)[i]), 1)


func _relic_value(run: RunState, id: String) -> float:
	var equips: Array = run.inventory.duplicate()
	for snap: Dictionary in run.board:
		equips.append_array(snap.get("equips", []))
	return float(RELIC_VALUE.get(id, 0.0)) if RunRelics.unusable_reason(id, run.board, equips) == "" else 0.0


## 熟手挑最值钱的遗物；都不如跳过拿的 40 金就返回 -1。
func _pick_relic(run: RunState, options: Array) -> int:
	var best := -1
	var best_v := Economy.GEAR_REWARD_SKIP_GOLD / 10.0
	for i in options.size():
		var v := _relic_value(run, str(options[i]))
		if v >= best_v:
			best_v = v
			best = i
	return best


func _pick_clause(run: RunState, options: Array) -> int:
	var names := {}
	for s: Dictionary in SynergyCalculator.active(run.board, syn, chars, _relics):
		names[str(s.get("name_zh", ""))] = true
	var best := 0
	var best_v := -1.0
	for i in options.size():
		var row := RunClauses.row(str(options[i]))
		var v := float(CLAUSE_VALUE.get(str(row.get("key", "")), 0.0))
		for n: Variant in row.get("fits", []):
			if names.has(str(n)):
				v += 2.0
				break
		if v > best_v:
			best_v = v
			best = i
	return best


# ---------------------------------------------------------------- 事件和休息处

## 把试算用的角色摆成正式的样子：上场的给 board，其余放进 run.bench，好直接调 claim_event。
## 返回 {board: [BattleUnit], owned_of: {BattleUnit: 角色字典}}。
func _seat_units(run: RunState, owned: Array) -> Dictionary:
	var board_units: Array = []
	var owned_of := {}
	for o: Dictionary in _board_owned + owned.filter(func(x: Dictionary) -> bool: return not _board_owned.has(x)):
		var u := _unit_from_owned(o)
		u.perm_hp = int(o["perm_hp"])
		u.next_hp_cut = int(o["cut"])
		u.next_silence = bool(o["silence"])
		owned_of[u] = o
		if board_units.size() < _board_owned.size():
			board_units.append(u)
		elif run.place_first_empty({"id": u.id, "unit": u, "cost": int(cb[u.id]["cost"])}) < 0:
			push_error("[Sim] 备战席放不下")
	return {"board": board_units, "owned_of": owned_of}


## 选完事件后把正式状态写回试算用的角色；gone 是献出去的那名。
func _unseat_units(run: RunState, owned: Array, owned_of: Dictionary, gone: BattleUnit) -> void:
	for u: BattleUnit in owned_of:
		var o: Dictionary = owned_of[u]
		o["star"] = u.star
		o["perm_hp"] = u.perm_hp
		o["cut"] = u.next_hp_cut
		o["silence"] = u.next_silence
	if gone != null:
		owned.erase(owned_of[gone])
	for i in run.bench.size():
		var entry: Variant = run.bench[i]
		if entry is Dictionary and not owned_of.has(entry["unit"]):
			var n := _new(str(entry["id"]))
			n["star"] = (entry["unit"] as BattleUnit).star
			owned.append(n)
		run.bench[i] = null
	_merge(owned)


## 多了（或少了、升星了）角色以后，阵容分变多少，换成装备的尺。
func _team_gain(run: RunState, owned: Array, changed: Array) -> float:
	_merge(changed)
	var cap := run.population_cap()
	return (_score(_best_team(changed, cap)) - _score(_best_team(owned, cap))) * SCORE_TO_VALUE


## 熟手给一个选项估价，并定下选谁、选哪件；返回 {v, unit_pick, pick}。
func _plan_choice(run: RunState, owned: Array, i: int, seat: Dictionary, school: String) -> Dictionary:
	var choice: Dictionary = run.event_choices()[i]
	var pick := {}
	var unit_pick := 0
	var v := (float(choice.get("gain_gold", 0)) - float(choice.get("cost_gold", 0))) * 0.1
	v -= 12.0 * int(choice.get("cost_insurance", 0))
	for key: String in ["foe_atk", "foe_hp", "team_hp_cut", "unit_hp_cut"]:
		v -= {"foe_atk": 0.3, "foe_hp": 0.2, "team_hp_cut": 0.2, "unit_hp_cut": 0.07}[key] * float(choice.get(key, 0))
	v -= 4.0 * int(choice.get("fewer_units", 0)) + (2.0 if choice.has("unit_silence") else 0.0)
	var gear := 0.0
	for id: Variant in choice.get("gain_equips", []) + (choice.get("gain_pick", []) as Array).slice(0, 1):
		gear += {"basic": 2.0, "proto": 6.0}.get(GearRules.tier_of(str(id)), _gear_value(str(id), school))
	v += gear * float({"swift": 0.5, "win": 0.9, "leader": 0.6}.get(str(choice.get("bet", "")), 1.0))
	if choice.has("gain_relic"):
		v += _relic_value(run, str(choice["gain_relic"]))
	if choice.has("sign_ledger"):
		v += 8.0
	v += 0.05 * float(choice.get("unit_perm_hp", 0))
	var ids := run.event_unit_ids(i)
	var best_unit := -999.0
	for k in ids.size():
		var n := _new(ids[k])
		n["star"] = int(choice.get("gain_star", 1))
		var g := maxf(_team_gain(run, owned, owned.duplicate(true) + [n]),
			Economy.sell_refund(int(cb[ids[k]]["cost"]), int(n["star"])) * 0.1)
		if g > best_unit:
			best_unit = g
			unit_pick = k
	if not ids.is_empty():
		v += best_unit
	if RunEvents.needs_unit(choice):
		var best_u := -999.0
		for u: BattleUnit in run.event_targets(i, seat["board"]):
			var o: Dictionary = seat["owned_of"][u]
			var g := 0.0
			if choice.has("cost_unit"):
				g = _team_gain(run, owned, owned.filter(func(x: Dictionary) -> bool: return x != o).duplicate(true)) \
					- Economy.sell_refund(int(cb[u.id]["cost"]), u.star) * 0.05
			elif choice.has("unit_star_up"):
				var changed := owned.duplicate(true)
				changed[owned.find(o)]["star"] = 2
				g = _team_gain(run, owned, changed)
			elif choice.has("unit_perm_hp"):
				g = _tank_of(o) * 0.0001
			else:
				g = -_val(o) * 0.0001
			if g > best_u:
				best_u = g
				pick = {"unit": u}
		v += best_u
	if choice.has("cost_gear"):
		v -= 2.0
	if RunEvents.needs_gear(choice):
		var best_g := -999.0
		for id: String in run.inventory.duplicate():
			if run.event_gear_reason(i, id) != "":
				continue
			var g := 0.0
			var make := ""
			if choice.has("remake"):
				var makes := run.event_remakes(i, id)
				make = makes[_pick_idx(makes, school)]
				g = _gear_value(make, school) - (_gear_value(id, school) if GearRules.tier_of(id) == "quality" else 2.0)
			if g > best_g:
				best_g = g
				pick = {"gear": id, "make": make}
		v += best_g
	return {"v": v, "unit_pick": unit_pick, "pick": pick}


## 新手随便挑一个能选的，目标也随便。
func _random_choice(run: RunState, i: int, seat: Dictionary) -> Dictionary:
	var choice: Dictionary = run.event_choices()[i]
	var out := {"v": 1.0 + _pick_rng.randf(), "unit_pick": 0, "pick": {}}
	if RunEvents.needs_unit(choice):
		var targets := run.event_targets(i, seat["board"])
		out["pick"] = {"unit": targets[_pick_rng.randi_range(0, targets.size() - 1)]}
	if RunEvents.needs_gear(choice):
		for id: String in run.inventory:
			if run.event_gear_reason(i, id) == "":
				out["pick"] = {"gear": id}
				break
		if choice.has("remake"):
			out["pick"]["make"] = run.event_remakes(i, str(out["pick"]["gear"]))[0]
	return out


func _visit_event(run: RunState, owned: Array, style: Dictionary) -> void:
	var event_id := str(run.current_option().get("event", ""))
	_note_gold("n_event", 1)
	var seat := _seat_units(run, owned)
	var school := _first_school(run)
	var min_keep := _min_keep(run, style)
	var best := -1
	var best_plan := {"v": 0.0}
	var choices := run.event_choices()
	for i in choices.size():
		if run.event_choice_reason(i, seat["board"]) != "":
			continue
		if int(choices[i].get("cost_insurance", 0)) > 0 and run.insurance <= 1:
			continue
		var cost := int(choices[i].get("cost_gold", 0))
		if bool(style.get("save_mode", false)) and cost > 0 and (run.cell <= 3 or run.gold - cost < min_keep):
			continue
		var plan := _plan_choice(run, owned, i, seat, school) if str(style.get("reward", "")) == "smart" else _random_choice(run, i, seat)
		if float(plan["v"]) > float(best_plan["v"]):
			best = i
			best_plan = plan
	var gone: BattleUnit = null
	if best >= 0:
		var why := run.claim_event(best, int(best_plan["unit_pick"]), best_plan["pick"], seat["board"])
		if why != "":
			push_error("[Sim] %s 选项 %d：%s" % [event_id, best, why])
		else:
			_note_gold("ev_take", 1)
			_note_gold("%s_%d" % [event_id, best], 1)
			if choices[best].has("cost_unit"):
				gone = best_plan["pick"]["unit"]
	if not run.visit_done:
		run.skip_visit()
		_note_gold("%s_no" % event_id, 1)
	_unseat_units(run, owned, seat["owned_of"], gone)


## 休息处：快出局先修保险；会锻造就挑最划算的一对；否则操练。
func _visit_rest(run: RunState, style: Dictionary, ctx: Dictionary) -> void:
	_note_gold("n_rest", 1)
	if run.insurance <= 1 and run.rest_repair() == "":
		_note_gold("rest_fix", 1)
		return
	if bool(style.get("rest_forge", style.get("forge", false))) \
			and int(led.get("rest_forge", 0)) < int(cli.get("rest_forge_max", "99")) and _rest_forge(run, ctx):
		_note_gold("rest_forge", 1)
		return
	if run.rest_train() == "":
		_note_gold("rest_xp", 1)
	elif run.rest_repair() == "":
		_note_gold("rest_fix", 1)
	else:
		run.skip_visit()


func _rest_forge(run: RunState, ctx: Dictionary) -> bool:
	var school := _first_school(run)
	var best: Array = []
	var best_v := GOLD_80_VALUE
	for tier: String in ["quality", "basic"]:
		for p: Array in _pairs_of(run, tier):
			var opts := run.pair_options(p[0], p[1])
			var idx := _pick_idx(opts, school)
			if idx < 0:
				continue
			var keep: String = p[0] if _gear_value(p[0], school) >= _gear_value(p[1], school) else p[1]
			var lost: String = p[1] if keep == p[0] else p[0]
			var gain := _gear_value(str(opts[idx]), school) - _gear_value(lost, school)
			if gain >= best_v:
				best_v = gain
				best = [p[0], p[1], str(opts[idx]), keep]
	if best.is_empty() or run.rest_forge(best[0], best[1], best[2], best[3]) != "":
		return false
	if GearRules.tier_of(best[2]) == "legend" and int(ctx.get("first_legend_round", 0)) == 0:
		ctx["first_legend_round"] = run.round_num
	return true


## 攒钱的打法第 4～8 格至少留 500 金。
func _min_keep(run: RunState, style: Dictionary) -> int:
	return 500 if bool(style.get("save_mode", false)) and run.cell >= 4 and run.cell <= 8 else 0


func _prep(run: RunState, owned: Array, style: Dictionary, target_school: String, ctx: Dictionary) -> void:
	var smart := bool(style.get("equip", true))
	var save_mode := bool(style.get("save_mode", false))
	var min_keep := _min_keep(run, style)
	_unequip_all(run, owned)
	_sync_board(run, owned, smart)
	if bool(style.get("gear_shop", false)):
		_shop_gear(run, owned, smart, target_school, ctx, min_keep)
	var shop_mode := str(style.get("shop", "normal"))
	if shop_mode == "greedy":
		_shop_greedy(run, owned)
	elif shop_mode == "normal":
		if save_mode and run.cell <= 3:
			_shop_save_early(run, owned, ctx)
			if bool(style.get("save_full", false)):
				_shop_save_rest(run, owned, ctx)
		else:
			_shop_normal(run, owned, run.cell, bool(style.get("forge", false)), target_school, ctx, min_keep)
	elif shop_mode == "casual":
		_shop_normal(run, owned, run.cell, false, target_school, ctx)
	_sync_board(run, owned, smart)


## 分配装备并写出 run.board；返回给 fight 用的棋盘数组。
func _prepare_board(run: RunState, owned: Array, style: Dictionary) -> Array:
	var smart := bool(style.get("equip", true))
	if smart:
		_allocate_equips(run, _team_for(run, owned, smart))
	_sync_board(run, owned, smart)
	var out: Array = []
	for snap: Dictionary in run.board:
		out.append([snap["id"], snap["star"], snap["x"], snap["y"], (snap["equips"] as Array).duplicate(),
			snap["perm_hp"], snap["perm_hp_relic"], snap["next_hp_cut"], snap["next_silence"]])
	return out


## 打完写回：永久生命照正式流程算，上过场的事件代价清掉，战斗里挣的钱和积分入账。
func _after_battle(run: RunState, f: Dictionary) -> void:
	VitalityRules.write_back_snapshots(run.board, f.get("units", []), run.relics.has("REL_005"))
	for i in run.board.size():
		var snap: Dictionary = run.board[i]
		snap["next_hp_cut"] = 0
		snap["next_silence"] = false
		var o: Dictionary = _board_owned[i]
		o["perm_hp"] = int(snap["perm_hp"])
		o["perm_hp_relic"] = int(snap["perm_hp_relic"])
		o["cut"] = 0
		o["silence"] = false


func _try_boss(run: RunState, board: Array, opt: Dictionary) -> void:
	for power: String in str(cli.get("boss_try", "")).split(",", false):
		for boss: String in RunMaps.row(run.map_id).get("bosses", []):
			var alt := opt.duplicate()
			alt["encounter"] = boss
			alt["power"] = float(power)
			var f := fight(board, RunRoute.build_foes(alt, run.next_fight), RunRoute.battle_seed(run.run_seed, run.battle_index), run)
			_note_gold("boss@%s@%s" % [boss, power], 1 if f["win"] else 0)
			_note_gold("btick@%s@%s" % [boss, power], int(f["tick"]))


func _find_type(opts: Array, type: String) -> int:
	for i in opts.size():
		if str(opts[i].get("type", "")) == type:
			return i
	return -1


## fight_only：故意输的那几场必须去打架。
func _pick_option(run: RunState, style: Dictionary, fight_only: bool = false) -> int:
	var opts := run.route_options
	if opts.is_empty():
		return -1
	var route := str(style.get("route", "normal"))
	var visit := str(style.get("visit", "")) if not fight_only else ""
	var stable := run.insurance >= 2 and run.win_streak >= 1
	var shop_i := _find_type(opts, RunRoute.TYPE_SHOP) if bool(style.get("gear_shop", false)) and not fight_only else -1
	if visit == "event" or visit == "rest":
		var want := _find_type(opts, visit)
		if want >= 0:
			return want
	if visit != "mix" and shop_i >= 0:
		return shop_i
	if route == "elite" or ((route == "elite_stable" or route == "stable_shop") and stable):
		for i in opts.size():
			if str(opts[i].get("tier", "")) == RunRoute.TIER_ELITE:
				return i
	if visit == "mix":
		if shop_i >= 0 and run.cell == LAST_SHOP_CELL:
			return shop_i
		var quiet: Array = []
		for i: int in [shop_i, _find_type(opts, RunRoute.TYPE_EVENT), _find_type(opts, RunRoute.TYPE_REST)]:
			if i >= 0:
				quiet.append(i)
		if not quiet.is_empty():
			return quiet[_pick_rng.randi_range(0, quiet.size() - 1)]
	for i in opts.size():
		var t := str(opts[i].get("type", ""))
		var tier := str(opts[i].get("tier", ""))
		if (t == RunRoute.TYPE_BATTLE or t == RunRoute.TYPE_BOSS) \
				and (tier == RunRoute.TIER_NORMAL or tier == RunRoute.TIER_BOSS):
			return i
	for i in opts.size():
		var t2 := str(opts[i].get("type", ""))
		if t2 == RunRoute.TYPE_BATTLE or t2 == RunRoute.TYPE_BOSS:
			return i
	return 0


func _gear_counts(run: RunState, owned: Array, target_school: String) -> Dictionary:
	var quality := 0
	var legend := 0
	var transform := 0
	var target_legends := 0
	var ids: Array = []
	for raw: Variant in run.inventory:
		ids.append(str(raw))
	for o: Dictionary in owned:
		for e: Variant in (o.get("equips", []) as Array):
			ids.append(str(e))
	for raw_id: Variant in ids:
		var id := str(raw_id)
		match GearRules.tier_of(id):
			"quality":
				quality += 1
			"legend":
				legend += 1
				if target_school != "" and GearRules.school_of(id) == target_school:
					target_legends += 1
			"transform":
				transform += 1
	return {"quality": quality, "legend": legend, "transform": transform, "target_legends": target_legends}


## 正式流程跑一局；until 在指定格开头做准备后把棋盘交出去（检查用）；boards 收集棋盘。
func _play_core(run_seed: int, style: Dictionary, until: int = 0, boards: Array = []) -> Dictionary:
	syn_w = 1.0 if bool(style.get("syn", true)) else 0.0
	school_target = str(style.get("target_school", "")) if bool(style.get("school_mode", false)) else ""
	var target_school := str(style.get("target_school", ""))
	var ctx := {"first_legend_round": 0, "first_target_legend_round": 0}
	led = {}
	var started := Time.get_ticks_msec()
	var run := RunState.new()
	run.start_flow(run_seed)
	run.init_card_pool(pool)
	_relics = run.relics
	_pick_rng.seed = run_seed * 7 + 3
	_roll(run)
	var owned: Array = [_new("CH_001")]
	var forced_left := int(style.get("tank", 0))
	var rounds: Array = []
	var elite_seen := 0
	var elite_fought := 0
	var elite_wins := 0
	var tick_total := 0
	var timeout_count := 0
	var shop_visits := 0
	var until_hit := false
	var gold_r4 := -1
	while true:
		if run.is_run_over():
			break
		if run.phase == RunState.Phase.CHOOSE and run.stage == 1 and run.cell == 4 and gold_r4 < 0:
			gold_r4 = run.gold
		if run.phase == RunState.Phase.CHOOSE and until > 0 and run.stage == 1 and run.cell == until:
			if forced_left <= 0:
				_prep(run, owned, style, target_school, ctx)
			var bd := _prepare_board(run, owned, style)
			boards.append(bd)
			until_hit = true
			break
		if run.phase != RunState.Phase.CHOOSE:
			break
		var has_elite := false
		for o: Dictionary in run.route_options:
			if str(o.get("tier", "")) == RunRoute.TIER_ELITE:
				has_elite = true
				break
		if has_elite:
			elite_seen += 1
		var pick_i := _pick_option(run, style, forced_left > 0)
		if pick_i < 0:
			break
		if not run.choose_option(pick_i):
			break
		var opt: Dictionary = run.current_option()
		var opt_type := str(opt.get("type", ""))
		if opt_type == RunRoute.TYPE_SHOP:
			shop_visits += 1
			_prep(run, owned, style, target_school, ctx)
			_prepare_board(run, owned, style)
			if run.cell == LAST_SHOP_CELL:
				_sell_spare_gear(run)
			if not run.leave_gear_shop():
				break
			if run.is_run_over():
				break
			_roll(run)
			continue
		if opt_type == RunRoute.TYPE_EVENT or opt_type == RunRoute.TYPE_REST:
			_unequip_all(run, owned)
			_sync_board(run, owned, bool(style.get("equip", true)))
			if opt_type == RunRoute.TYPE_EVENT:
				_visit_event(run, owned, style)
			else:
				_visit_rest(run, style, ctx)
			_prep(run, owned, style, target_school, ctx)
			_prepare_board(run, owned, style)
			if not run.leave_visit():
				break
			_roll(run)
			continue
		var cell_now := run.cell
		if forced_left > 0:
			forced_left -= 1
			if not run.begin_battle():
				break
			run.settle_round(false, opt_type, int(opt.get("reward_gold", 0)))
			rounds.append([cell_now, str(opt.get("tier", "")), false, 0, run.level, owned.size()])
			if run.is_defeated():
				break
			if not run.leave_node():
				break
			if run.is_run_over():
				break
			_roll(run)
			continue
		_prep(run, owned, style, target_school, ctx)
		var board_arrays := _prepare_board(run, owned, style)
		if not run.begin_battle():
			break
		var win := false
		var tick := 0
		var timed_out := false
		var f := {}
		if bool(style.get("school_mode", false)):
			win = true
		else:
			var foes := RunRoute.build_foes(opt, run.next_fight)
			f = fight(board_arrays, foes, RunRoute.battle_seed(run.run_seed, run.battle_index), run)
			win = bool(f["win"])
			if opt_type == RunRoute.TYPE_BOSS:
				_note_gold("met@" + str(opt["encounter"]), 1)
				_note_gold("beat@" + str(opt["encounter"]), 1 if win else 0)
				_try_boss(run, board_arrays, opt)
			tick = int(f["tick"])
			timed_out = bool(f.get("timeout", false))
		_after_battle(run, f)
		var settled := run.settle_round(win, opt_type, int(opt.get("reward_gold", 0)), f.get("report", {}))
		for bet: Dictionary in settled.get("bets", []):
			_note_gold("bet_" + str(bet["kind"]), 1)
			_note_gold("won_" + str(bet["kind"]), 1 if bool(bet["won"]) else 0)
		for k: String in f.get("gold", {}):
			run.gain(int(f["gold"][k]))
			_note_gold("in_" + k, int(f["gold"][k]))
		run.add_hunt_points(int(f.get("hunt_points", 0)))
		rounds.append([cell_now, str(opt.get("tier", "")), win, tick, run.level, owned.size()])
		tick_total += tick
		if timed_out:
			timeout_count += 1
		if str(opt.get("tier", "")) == RunRoute.TIER_ELITE:
			elite_fought += 1
			_note_gold("e%d_n" % cell_now, 1)
			_note_gold("e%d_w" % cell_now, 1 if win else 0)
			if win:
				elite_wins += 1
		if not run.is_defeated():
			_resolve_rewards(run, owned, bool(style.get("equip", true)), str(style.get("reward", "smart")), target_school)
		if run.is_defeated():
			break
		if not run.leave_node():
			break
		if run.is_run_over():
			break
		_roll(run)
	var counts := _gear_counts(run, owned, target_school)
	var clear := run.phase == RunState.Phase.CLEARED
	return {
		"stuck": not until_hit and not run.is_run_over(),
		"ms": Time.get_ticks_msec() - started,
		"relics": run.relics.size(),
		"clear": clear,
		"until": until_hit,
		"end": run.cell,
		"phase": int(run.phase),
		"losses": run.battles_lost,
		"log": rounds,
		"gold_final": run.gold,
		"gold_r4": gold_r4,
		"quality": int(counts["quality"]),
		"legend": int(counts["legend"]),
		"transform": int(counts["transform"]),
		"target_legends": int(counts["target_legends"]),
		"first_legend_round": int(ctx.get("first_legend_round", 0)),
		"first_target_legend_round": int(ctx.get("first_target_legend_round", 0)),
		"elite_seen": elite_seen,
		"elite_fought": elite_fought,
		"elite_wins": elite_wins,
		"tick_total": tick_total,
		"timeout_count": timeout_count,
		"shop_visits": shop_visits,
		"led": led.duplicate(),
	}


func play(run_seed: int, style: Dictionary, until: int = 0, boards: Array = []) -> Dictionary:
	return _play_core(run_seed, style, until, boards)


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
	var hi := 6.0
	for it in 8:
		var mid := sqrt(lo * hi)
		if _rate(boards, enc, tier, mid) >= target:
			lo = mid
		else:
			hi = mid
	return sqrt(lo * hi)


func _boards_at(r: int, runs: int) -> Array:
	var boards: Array = []
	var st := STYLES[1]
	for s in runs:
		_play_core(int(cli.get("seed0", "1001")) + s + 500, st, r, boards)
	return boards


func _cell_power(row: Dictionary, tier: String) -> float:
	if tier == RunRoute.TIER_ELITE:
		for raw_slot: Variant in row.get("slots", []):
			if raw_slot is Dictionary:
				var slot: Dictionary = raw_slot
				if str(slot.get("tier", "")) == RunRoute.TIER_ELITE and slot.has("power"):
					return float(slot["power"])
	return float(row.get("power", 1.0))


func _per_cell(calib: bool) -> void:
	var runs := int(cli.get("runs", "40"))
	for r in range(int(cli.get("from", "1")), int(cli.get("to", "12")) + 1):
		var row := RunRoute.cell_row(1, r)
		var boards := _boards_at(r, runs)
		var tiers: Array = ["boss"] if r == RunRoute.cell_count(1) else ["normal", "elite"]
		var line := "R%d" % r
		for e: Dictionary in RuleData.table("encounters"):
			if str(e["pool"]) != RunMaps.pool(RunMaps.default_map(1), str(row["pool"])):
				continue
			var vals := PackedStringArray()
			for tier: String in tiers:
				var power := _cell_power(row, tier)
				if calib:
					var target := float(cli.get("th", "75")) if tier == "elite" else float(cli.get("tn", "95"))
					vals.append("%.2f" % _find(boards, e, tier, target))
				else:
					vals.append("%.0f" % _rate(boards, e, tier, power))
			line += " %s:%s" % [e["name_zh"], "/".join(vals)]
		print(line)


func _aggregate_style(st_idx: int, runs: int, seed0: int) -> Dictionary:
	var st: Dictionary = STYLES[st_idx]
	var clear := 0
	var flawless := 0
	var loss := 0
	var wr := {}
	var lv := {}
	var tk := 0
	var tn := 0
	var gs_final := 0
	var ends := {}
	var maxt := 0
	var tmo := 0
	var q_sum := 0
	var l_sum := 0
	var t_sum := 0
	var first_leg_sum := 0
	var first_leg_runs := 0
	var seen_sum := 0
	var fought_sum := 0
	var elite_wins := 0
	var r4_values: Array = []
	var led_sum := {}
	var stuck := 0
	var max_ms := 0
	var relic_sum := 0
	for s in runs:
		var res := _play_core(seed0 + s, st)
		stuck += 1 if res["stuck"] else 0
		max_ms = maxi(max_ms, int(res["ms"]))
		relic_sum += int(res["relics"])
		if int(res.get("gold_r4", -1)) >= 0:
			r4_values.append(int(res["gold_r4"]))
		if res["clear"]:
			clear += 1
			if int(res["losses"]) == 0:
				flawless += 1
		else:
			ends[res["end"]] = int(ends.get(res["end"], 0)) + 1
		loss += int(res["losses"])
		for k: String in (res["led"] as Dictionary):
			led_sum[k] = int(led_sum.get(k, 0)) + int(res["led"][k])
		q_sum += int(res["quality"])
		l_sum += int(res["legend"])
		t_sum += int(res["transform"])
		if int(res["first_legend_round"]) > 0:
			first_leg_sum += int(res["first_legend_round"])
			first_leg_runs += 1
		seen_sum += int(res["elite_seen"])
		fought_sum += int(res["elite_fought"])
		elite_wins += int(res["elite_wins"])
		gs_final += int(res["gold_final"])
		for raw_L: Variant in res["log"]:
			var L: Array = raw_L
			var key := int(L[0])
			if not wr.has(key):
				wr[key] = [0, 0]
			wr[key][1] += 1
			if bool(L[2]):
				wr[key][0] += 1
			lv[key] = float(lv.get(key, 0.0)) + float(L[4])
			tk += int(L[3])
			tn += 1
			maxt = maxi(maxt, int(L[3]))
			if int(L[3]) >= BattleSim.MAX_TICKS:
				tmo += 1
	return {
		"name": str(st["name"]), "runs": runs,
		"clear": clear, "flawless": flawless, "loss": loss, "ends": ends,
		"wr": wr, "lv": lv, "tk": tk, "tn": tn, "maxt": maxt, "tmo": tmo,
		"gold": gs_final, "quality": q_sum, "legend": l_sum, "transform": t_sum,
		"first_leg_sum": first_leg_sum, "first_leg_runs": first_leg_runs,
		"elite_seen": seen_sum, "elite_fought": fought_sum, "elite_wins": elite_wins,
		"timeout_count": tmo, "r4_values": r4_values, "led": led_sum,
		"stuck": stuck, "max_ms": max_ms, "relics": relic_sum,
	}


func _print_eval(tag: String, agg: Dictionary) -> void:
	var n := int(agg["runs"])
	var fought := int(agg["elite_fought"])
	var elite_wr := (100.0 * float(agg["elite_wins"]) / float(fought)) if fought > 0 else -1.0
	var first_avg := (float(agg["first_leg_sum"]) / float(agg["first_leg_runs"])) if int(agg["first_leg_runs"]) > 0 else -1.0
	var r4_raw: Array = agg.get("r4_values", [])
	var r4_n := r4_raw.size()
	var r4_500 := 0
	var r4_sum := 0
	for raw_v: Variant in r4_raw:
		var v := int(raw_v)
		r4_sum += v
		if v >= 500:
			r4_500 += 1
	var r4_sorted := r4_raw.duplicate()
	r4_sorted.sort()
	var r4_med := 0.0
	if r4_n > 0:
		var mid := int(r4_n / 2)
		r4_med = float(r4_sorted[mid]) if r4_n % 2 == 1 else (float(r4_sorted[mid - 1]) + float(r4_sorted[mid])) * 0.5
	var r4_avg := (float(r4_sum) / float(r4_n)) if r4_n > 0 else -1.0
	var r4_pct := (100.0 * float(r4_500) / float(r4_n)) if r4_n > 0 else -1.0
	print("%s style=%s clear=%.1f%% flawless=%.1f%% loss=%.2f gold=%.1f qual=%.2f leg=%.2f trans=%.2f first_leg=%.2f(%d) elite_seen=%.2f elite_fought=%.2f elite_wr=%.1f%% r4_500=%.1f%% r4_med=%.1f r4_avg=%.1f ends=%s" % [
		tag, str(agg["name"]), 100.0 * float(agg["clear"]) / float(n),
		100.0 * float(agg["flawless"]) / float(n), float(agg["loss"]) / float(n),
		float(agg["gold"]) / float(n), float(agg["quality"]) / float(n),
		float(agg["legend"]) / float(n), float(agg["transform"]) / float(n),
		first_avg, int(agg["first_leg_runs"]),
		float(agg["elite_seen"]) / float(n), float(fought) / float(n), elite_wr,
		r4_pct, r4_med, r4_avg, str(agg["ends"])])
	var t1 := ""
	var wr: Dictionary = agg["wr"]
	for k: int in wr:
		t1 += " %d:%.0f" % [k, 100.0 * float(wr[k][0]) / float(wr[k][1])]
	var t2 := ""
	var lv: Dictionary = agg["lv"]
	for k: int in lv:
		t2 += " %.1f" % (float(lv[k]) / float(wr[k][1]))
	var led_sum: Dictionary = agg["led"]
	var t3 := ""
	for k: String in ["n_event", "ev_take", "n_rest", "rest_forge", "rest_xp", "rest_fix"]:
		t3 += " %s=%.2f" % [k, float(led_sum.get(k, 0)) / float(n)]
	print("   visits%s relics=%.2f fights=%.2f stuck=%d slowest=%.1fs" % [
		t3, float(agg["relics"]) / float(n), float(agg["tn"]) / float(n), int(agg["stuck"]), int(agg["max_ms"]) / 1000.0])
	var avg_time := float(agg["tk"]) / float(maxi(1, int(agg["tn"]))) / 10.0
	print("   cells%s level%s avg=%.1fs tmo=%d maxt=%d" % [t1, t2, avg_time, int(agg["timeout_count"]), int(agg["maxt"])])
	if cli.has("raw"):
		print("RAW " + JSON.stringify(agg))


func _eval() -> void:
	var runs := int(cli.get("runs", "100"))
	var seed0 := int(cli.get("seed0", "1001"))
	var indexes: Array = []
	if cli.has("only"):
		indexes = [int(cli["only"])]
	else:
		for i in STYLES.size():
			indexes.append(i)
	for idx: Variant in indexes:
		var agg := _aggregate_style(int(idx), runs, seed0)
		_print_eval("EVAL", agg)


func _elite_modes() -> void:
	var runs := int(cli.get("runs", "200"))
	var seed0 := int(cli.get("seed0", "1001"))
	var levels: Array = []
	if cli.has("elite_pct"):
		levels = [float(cli["elite_pct"])]
	else:
		levels = [0.0, 15.0, 25.0, 40.0]
	var idxs: Array = [4, 2, 7]
	if cli.has("only"):
		idxs = [int(cli["only"])]
	for raw_level: Variant in levels:
		var level := float(raw_level)
		_set_elite_pct(level)
		for raw_idx: Variant in idxs:
			var idx := int(raw_idx)
			var agg := _aggregate_style(idx, runs, seed0)
			var n := int(agg["runs"])
			var fought := int(agg["elite_fought"])
			var elite_wr := (100.0 * float(agg["elite_wins"]) / float(fought)) if fought > 0 else -1.0
			print("ELITE pct=%.0f style=%s clear=%.1f%% elite_seen=%.2f elite_fought=%.2f elite_wr=%.1f%% qual=%.2f leg=%.2f" % [
				level, str(agg["name"]), 100.0 * float(agg["clear"]) / float(n),
				float(agg["elite_seen"]) / float(n), float(fought) / float(n), elite_wr,
				float(agg["quality"]) / float(n), float(agg["legend"]) / float(n)])


func _school_modes() -> void:
	var runs := int(cli.get("runs", "300"))
	var seed0 := int(cli.get("seed0", "1001"))
	var indexes: Array = []
	if cli.has("only"):
		indexes = [int(cli["only"])]
	else:
		for i in GearRules.SCHOOLS.size():
			indexes.append(i)
	for raw_idx: Variant in indexes:
		var idx := int(raw_idx)
		if idx < 0 or idx >= GearRules.SCHOOLS.size():
			continue
		var school: String = GearRules.SCHOOLS[idx]
		var st := {
			"name": "流派-" + school, "route": "stable_shop", "shop": "normal",
			"forge": true, "gear_shop": true, "reward": "smart", "equip": true,
			"syn": true, "tank": 0, "school_mode": true, "target_school": school,
		}
		var made := 0
		var first_sum := 0
		var q_sum := 0
		var l_sum := 0
		var t_sum := 0
		for s in runs:
			var res := _play_core(seed0 + s, st)
			if int(res["target_legends"]) > 0:
				made += 1
			if int(res["first_target_legend_round"]) > 0:
				first_sum += int(res["first_target_legend_round"])
			q_sum += int(res["quality"])
			l_sum += int(res["legend"])
			t_sum += int(res["transform"])
		print("SCHOOL name=%s made=%d/%d pct=%.1f%% first_round=%.2f qual=%.2f leg=%.2f trans=%.2f" % [
			school, made, runs, 100.0 * float(made) / float(runs),
			(float(first_sum) / float(made)) if made > 0 else -1.0,
			float(q_sum) / float(runs), float(l_sum) / float(runs), float(t_sum) / float(runs)])


## 单件价值：熟手阵容脱光，只给最合适的人带 1 件，对第 10 格的队伍打。
func _item_modes() -> void:
	var runs := int(cli.get("runs", "20"))
	var boards := _boards_at(int(cli.get("cell", "10")), runs)
	var power := float(cli.get("power", "1.2"))
	var ids: Array = GearRules.all_of("quality") + GearRules.all_of("legend")
	var encs: Array = []
	for e: Dictionary in RuleData.table("encounters"):
		if str(e["pool"]) == "s1_d":
			encs.append(e)
	var out := {}
	for bi in boards.size():
		var bd: Array = boards[bi]
		var snaps: Array = []
		for b: Array in bd:
			b[4] = []
			snaps.append({"id": b[0], "star": b[1], "equips": []})
		var order := GearRules.school_order(SynergyCalculator.active(snaps, syn, chars, []), [])
		var top := str(order[0]) if not order.is_empty() else ""
		for k in 3:
			var enc: Dictionary = encs[(bi + k * 2) % encs.size()]
			var sd := 7000 + bi * 31 + k
			var base := 1 if fight(bd, RunRoute.build_foes(_option(enc, "normal", power)), sd)["win"] else 0
			for id: String in ids:
				var who := 0
				for i in snaps.size():
					var a := _wear_score(snaps[i], id)
					if a > _wear_score(snaps[who], id):
						who = i
				bd[who][4] = [id]
				var w := 1 if fight(bd, RunRoute.build_foes(_option(enc, "normal", power)), sd)["win"] else 0
				bd[who][4] = []
				var key := id + ("+" if GearRules.school_of(id) == top else "-")
				if not out.has(key):
					out[key] = [0, 0, 0]
				out[key][0] += 1
				out[key][1] += base
				out[key][2] += w
	print("RAW " + JSON.stringify({"name": "items", "runs": runs, "items": out}))


## 每套羁绊按熟手打法打到 Boss 前，再拿同一批阵容去打每个 Boss。
func _boss_modes() -> void:
	var runs := int(cli.get("runs", "50"))
	var last := RunRoute.cell_count(1)
	var power := float(cli.get("p", RunRoute.cell_row(1, last)["power"]))
	for i in GearRules.SCHOOLS.size():
		if cli.has("school") and int(cli["school"]) != i:
			continue
		var style: Dictionary = (STYLES[4] as Dictionary).duplicate()
		style["school_mode"] = true
		style["target_school"] = GearRules.SCHOOLS[i]
		var boards: Array = []
		for s in runs:
			_play_core(int(cli.get("seed0", "1001")) + s, style, last, boards)
		for map: Dictionary in RunMaps.in_stage(1):
			for boss: String in map["bosses"]:
				var enc := RunRoute.encounter(boss)
				print("BOSS %d|%s|%s|%.1f" % [i, boss, enc["name_zh"], _rate(boards, enc, "boss", power)])


func _wear_score(o: Dictionary, id: String) -> float:
	if id in WEAR_TANK:
		return _tank_of(o)
	return _caster_of(o) if id in WEAR_CASTER else _dps_of(o)
