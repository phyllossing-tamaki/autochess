# -*- coding: utf-8 -*-
## 怪物单测：14 个怪物技能、圈地“看到的就是打到的”、怪群和路线、选路卡痕迹、旧存档换怪群。
## godot --headless --path . -s res://scripts/dev/test_monster_rules.gd
extends SceneTree

const KINDS := ["菌沼", "兽穴", "墓穴"]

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
	_test_data()
	_test_summons()
	_test_leap()
	_test_passives()
	_test_acid()
	_test_areas()
	_test_quake_and_rain()
	_test_single_target()
	_test_pack()
	_test_red_cells_match_hits()
	_test_route_foes()
	_test_traces()
	_test_old_save()
	print("monster rules: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# 小工具
# ---------------------------------------------------------------------------

func _mon(id: String, x: int, y: int) -> BattleUnit:
	return BattleUnit.from_row(RuleData.index("monsters")[id], 1, x, y)


func _hero(x: int, y: int, hp: int = 1000, mana: int = 0) -> BattleUnit:
	var u := BattleUnit.from_row({"id": "CH_001", "hp": hp, "atk": 0, "def": 5, "atk_speed": 10, "range": 1, "mana": mana}, 0, x, y)
	return u


## 只装怪物规则；开战钩子已经走过，但一拍都没跑。
func _sim(units: Array, resolver: EffectResolver = null) -> BattleSim:
	var sim := BattleSim.new(7)
	sim.resolver = resolver
	sim.rules.append(MonsterRules.new())
	for u: BattleUnit in units:
		sim.add_unit(u)
	sim.start_battle()
	return sim


func _rule(sim: BattleSim) -> MonsterRules:
	return sim.rules[0] as MonsterRules


func _cast(sim: BattleSim, u: BattleUnit) -> void:
	_rule(sim).on_cast(sim, u)


## 只走规则的 on_tick，双方都不动手。
func _pass_ticks(sim: BattleSim, n: int) -> void:
	for i in n:
		sim.tick += 1
		_rule(sim).on_tick(sim)


func _lost(u: BattleUnit) -> int:
	return u.max_hp - u.hp


# ---------------------------------------------------------------------------
# 技能
# ---------------------------------------------------------------------------

func _test_data() -> void:
	var rows := RuleData.table("monster_skills")
	_check(rows.size() == 20 and MonsterRules.check_data(rows).is_empty(), "14 monster skills and 6 boss skills, table valid")
	var bad := rows.duplicate(true)
	bad[0]["params"]["hp_pct"] = 55
	_check(MonsterRules.check_data(bad).size() == 1, "text that disagrees with params is rejected")
	bad = rows.duplicate(true)
	(bad[4]["params"] as Dictionary).erase("delay_tick")
	_check(MonsterRules.check_data(bad).size() == 1, "missing param is rejected")
	_check(MonsterRules.check_data(rows.slice(1)).size() == 1, "missing skill is rejected")
	var filled := 0
	var linked := true
	for m: Dictionary in RuleData.table("monsters"):
		if str(m["hp"]) == "":
			continue
		filled += 1
		var skill := str(m["skill_id"])
		linked = linked and (skill == "" or MonsterRules.SKILL_PARAMS.has(skill)) \
			and ResourceLoader.exists("res://assets/sprites/units/%s%s.png" % ["" if str(m["tags"]) == "Boss" else "units64/", m["icon"]])
	_check(filled == 21 and linked, "21 monsters filled, every skill has a rule, every icon exists")


func _test_summons() -> void:
	for c: Array in [["MON_006", 1, 0.5, 0.8], ["MON_016", 2, 0.18, 0.4]]:
		var u := _mon(c[0], 6, 1)
		var sim := _sim([_hero(0, 0), u])
		_cast(sim, u)
		sim._settle_spawns()
		var dead: Array = sim.units.filter(func(o: BattleUnit) -> bool: return o.summoned)
		var as_told := dead.size() == int(c[1])
		for o: BattleUnit in dead:
			as_told = as_told and o.id == "MON_004" and o.side == 1 and o.max_hp == roundi(u.max_hp * float(c[2])) \
				and o.hp == o.max_hp and o.atk == roundi(u.atk * float(c[3]))
		_check(as_told, "%s calls %d skeletons at the stated strength" % c.slice(0, 2))
		for i in 6:
			_cast(sim, u)
		sim._settle_spawns()
		_check(sim.units.size() == 6 and u.no_mana_gain, "%s stops at 4 and no longer gains mana" % c[0])


func _test_leap() -> void:
	var near := _hero(3, 1)
	var far := _hero(0, 2)
	var beast := _mon("MON_008", 4, 1)
	var sim := _sim([near, far, beast])
	_pass_ticks(sim, 14)
	_check(beast.x == 4 and beast.lock_target == null, "leap: still in place at 1.4 s")
	_pass_ticks(sim, 1)
	_check(beast.distance_to(far) == 1 and beast.lock_target == far and beast.jump_seq == 1, "leap: next to the farthest foe at 1.5 s")
	var spot := Vector2i(beast.x, beast.y)
	_pass_ticks(sim, 30)
	_check(Vector2i(beast.x, beast.y) == spot, "leap: only once")


func _test_passives() -> void:
	var hero := _hero(0, 0)
	var hide := _mon("MON_009", 4, 1)
	var sim := _sim([hero, hide])
	sim.deal_damage(hero, hide, 100)
	_check(_lost(hide) == 70, "hide: 100 becomes 70")
	sim.deal_damage(hero, hide, 1)
	_check(_lost(hide) == 71, "hide: never below 1")
	sim.deal_curse_damage(hero, hide, 10)
	_check(_lost(hide) == 81, "hide: curse is not reduced")

	var stone := _mon("MON_012", 4, 1)
	sim = _sim([hero, stone])
	sim.deal_damage(hero, stone, 47)
	_check(stone.shield == 0, "stone: nothing above half")
	sim.deal_damage(hero, stone, 1)
	_check(stone.shield == 38, "stone: 40% shield below half")
	sim.deal_damage(hero, stone, 50)
	_check(stone.shield == 0 and stone.is_alive(), "stone: shield only once")


func _test_acid() -> void:
	for c: Array in [["MON_010", 14], ["MON_018", 23]]:
		var close := _hero(3, 0)
		var away := _hero(2, 2)
		var ooze := _mon(c[0], 4, 1)
		var ally := _mon("MON_004", 5, 1)
		var sim := _sim([close, away, ooze, ally], EffectResolver.new([]))
		sim.deal_damage(away, ooze, 9999)
		_check(_lost(close) == int(c[1]) and _lost(away) == 0 and _lost(ally) == 0, "%s acid: 100%% attack to adjacent foes only" % c[0])
		_check(close.defense == 3 and away.defense == 5, "%s acid: defense -2" % c[0])
		sim.resolver.adjust_base(close, {"atk": 1})
		_check(close.defense == 3, "%s acid: the loss survives a stat recompute" % c[0])
		_check(_rule(sim).burst_cells().size() == 9, "%s acid: 3x3 flash" % c[0])


func _test_areas() -> void:
	# 孢子云
	var a := _hero(2, 1)
	var b := _hero(1, 1)
	var spore := _mon("MON_011", 5, 1)
	var sim := _sim([a, b, spore])
	_cast(sim, spore)
	var red := _rule(sim).danger_cells(sim.tick)
	_check(red.size() == 9 and red.has(Vector2i(1, 0)) and red.has(Vector2i(3, 2)), "spore: 3x3 around the nearest foe")
	_pass_ticks(sim, 7)
	_check(_lost(a) == 0 and float(_rule(sim).danger_cells(sim.tick)[Vector2i(2, 1)]) > 0.8, "spore: nothing at 0.7 s, cells nearly full red")
	a.x = 6
	a.y = 3
	_pass_ticks(sim, 1)
	_check(_lost(a) == 0 and _lost(b) == 14, "spore: at 0.8 s only who is still inside gets hurt")
	_check(_rule(sim).danger_cells(sim.tick).is_empty() and _rule(sim).burst_cells().size() == 9, "spore: red cells gone, short flash")
	_pass_ticks(sim, 3)
	_check(_lost(b) == 14 and _rule(sim).burst_cells().is_empty(), "spore: lands once, flash ends")
	_cast(sim, spore)
	spore.hp = 0
	_check(_rule(sim).danger_cells(sim.tick).is_empty(), "area: red cells vanish with the caster")
	_pass_ticks(sim, 10)
	_check(_lost(b) == 14, "area: a dead caster hits nobody")

	# 射线
	a = _hero(2, 1)
	b = _hero(0, 1)
	var other := _hero(3, 3)
	var tower := _mon("MON_013", 5, 1)
	sim = _sim([a, b, other, tower])
	_cast(sim, tower)
	_check(_rule(sim).danger_cells(0).keys().all(func(c: Vector2i) -> bool: return c.y == 3) \
		or _rule(sim).danger_cells(0).keys().all(func(c: Vector2i) -> bool: return c.y == 1), "beam: one row")
	tower.x = 7
	_rule(sim).areas.clear()
	other.x = 0
	_cast(sim, tower)
	_check(_rule(sim).danger_cells(0).size() == 8, "beam: the full row of 8")
	_pass_ticks(sim, 10)
	_check(_lost(a) == 23 and _lost(b) == 23 and _lost(other) == 0, "beam: 130% to the row at 1 s")


func _test_quake_and_rain() -> void:
	var a := _hero(3, 1)
	var b := _hero(2, 1)
	var tide := _mon("MON_018", 4, 1)
	var sim := _sim([a, b, tide])
	_cast(sim, tide)
	_check(_rule(sim).danger_cells(0).size() == 20, "tide: 2 cells around, cut at the board edge")
	_pass_ticks(sim, 10)
	_check(_lost(a) == 21 and _lost(b) == 21, "tide: 90% attack")

	a = _hero(3, 1)
	b = _hero(2, 1)
	var guard := _mon("MON_019", 4, 1)
	sim = _sim([a, b, guard])
	_cast(sim, guard)
	_pass_ticks(sim, 10)
	_check(_lost(a) == 21 and _lost(b) == 0, "quake: 80% within 1 cell")
	_check(_rule(sim).blocks_action(sim, a) and not _rule(sim).blocks_action(sim, b), "quake: stunned right away")
	_pass_ticks(sim, 9)
	_check(_rule(sim).blocks_action(sim, a), "quake: still stunned at 0.9 s")
	_pass_ticks(sim, 1)
	_check(not _rule(sim).blocks_action(sim, a), "quake: stun ends after 1 s")

	var foes: Array = [_hero(0, 0), _hero(1, 0), _hero(2, 0)]
	var priest := _mon("MON_020", 6, 1)
	sim = _sim(foes + [priest])
	_cast(sim, priest)
	_check(_rule(sim).danger_cells(0).size() == 8, "rain: three overlapping spots merge")
	_pass_ticks(sim, 10)
	_check(foes.all(func(u: BattleUnit) -> bool: return _lost(u) == 27), "rain: overlap hurts once")
	foes = [_hero(0, 0), _hero(3, 0), _hero(0, 3), _hero(3, 3)]
	sim = _sim(foes + [priest])
	_cast(sim, priest)
	_pass_ticks(sim, 10)
	_check(foes.filter(func(u: BattleUnit) -> bool: return _lost(u) == 27).size() == 3, "rain: three different foes")


func _test_single_target() -> void:
	var near := _hero(3, 1)
	var full := _hero(0, 1, 1000, 100)
	var half := _hero(0, 3, 1000, 100)
	full.mana = 70
	half.mana = 30
	var mute := _mon("MON_014", 5, 1)
	var sim := _sim([near, full, half, mute])
	_cast(sim, mute)
	_check(full.mana == 30 and half.mana == 30 and _lost(full) == 16 and _lost(near) == 0, "mute: hits the foe with most mana, -40")
	var imp := _mon("MON_015", 5, 1)
	sim = _sim([near, full, imp])
	_cast(sim, imp)
	_check(_lost(near) == 40 and _lost(full) == 16, "fire: 220% to the nearest")


func _test_pack() -> void:
	for with_resolver: bool in [false, true]:
		var weak := _hero(3, 1, 10)
		var other := _hero(0, 1)
		var alpha := _mon("MON_017", 4, 1)
		var wolf := _mon("MON_007", 5, 1)
		var sim := _sim([weak, other, alpha, wolf], EffectResolver.new([]) if with_resolver else null)
		_check(wolf.atk == 21 and alpha.atk == 31, "pack: allies +15% attack (resolver %s)" % with_resolver)
		sim.deal_damage(wolf, weak, 1)
		_check(alpha.atk == 31, "pack: no bonus without a kill")
		sim.deal_damage(alpha, weak, 99)
		_check(alpha.atk == 36 and wolf.atk == 21, "pack: +15% after his own kill (resolver %s)" % with_resolver)


## 300 个随机站位：结算那一刻挨打的人，正好是站在红格子里的人。
func _test_red_cells_match_hits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var ok := true
	var hits := 0
	for i in 300:
		var id: String = ["MON_011", "MON_013", "MON_018", "MON_019", "MON_020"][i % 5]
		var foes: Array = []
		var taken: Dictionary = {}
		while foes.size() < 7:
			var p := Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 3))
			if not taken.has(p):
				taken[p] = true
				foes.append(_hero(p.x, p.y))
		var caster: BattleUnit = _mon(id, 0, 0)
		var at := Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 3))
		caster.x = at.x
		caster.y = at.y
		var sim := _sim(foes + [caster])
		_cast(sim, caster)
		_pass_ticks(sim, int(_rule(sim).areas[0]["at"]) - 1)
		for u: BattleUnit in foes:
			u.x = clampi(u.x + rng.randi_range(-1, 1), 0, 7)
		var red := _rule(sim).danger_cells(sim.tick)
		_pass_ticks(sim, 1)
		for u: BattleUnit in foes:
			ok = ok and (_lost(u) > 0) == red.has(Vector2i(u.x, u.y))
			hits += 1 if _lost(u) > 0 else 0
	_check(ok and hits > 300, "red cells = cells that hurt (300 layouts, %d hits)" % hits)


# ---------------------------------------------------------------------------
# 怪群、路线、痕迹、旧存档
# ---------------------------------------------------------------------------

func _test_route_foes() -> void:
	var monsters := true
	var kinds := true
	var same := true
	var elites: Dictionary = {}
	var elite_ok := true
	for s in 1000:
		for cell in range(1, 13):
			var opts := RunRoute.options(s, 1, cell)
			if s < 50:
				same = same and opts == RunRoute.options(s, 1, cell)
			for o: Dictionary in opts:
				if str(o["encounter"]) == "":
					continue
				var enc := RunRoute.encounter(str(o["encounter"]))
				kinds = kinds and (KINDS.has(str(enc["theme"])) or cell == 12)
				var foes := RunRoute.build_foes(o)
				for u: BattleUnit in foes:
					monsters = monsters and u.id.begins_with("MON_") and u.max_hp > 1 and u.atk > 0
				if str(o["tier"]) == "elite":
					elites[foes[0].id] = true
					elite_ok = elite_ok and foes[0].id == str(enc["elite"]) and foes.size() == (enc["units"] as Array).size() \
						and foes.all(func(u: BattleUnit) -> bool: return u.star == 1)
	_check(monsters, "1000 runs: every foe comes from the monster table")
	_check(kinds, "stage 1 only draws swamp, beasts and crypt")
	_check(same, "same seed, same foes")
	_check(elite_ok and elites.size() == 3, "elite fights: 1 elite replaces the first of the team")
	var foe := RunRoute.build_foes({"encounter": "ENC_CELLAR_C3", "tier": "elite", "power": 1.5})
	_check(foe[0].id == "MON_018" and foe[0].max_hp == roundi(331 * 1.5 * float(RunRoute.encounter("ENC_CELLAR_C3")["adj"]))
		and foe[0].skill_id == "MSK_TIDE", "elite uses its own stats, power and adj applied")

	var routes := RuleData.table("routes")
	var chars := RuleData.index("characters")
	var bad := RuleData.table("encounters").duplicate(true)
	for e: Dictionary in bad:
		if str(e["id"]) == "ENC_CELLAR_D1":
			e["units"][0]["id"] = "CH_010"
			e["elite"] = "MON_004"
	var errors := RunRoute.check_data(routes, bad, chars)
	_check(errors.size() == 5 and errors.any(func(t: String) -> bool: return t.contains("玩家角色"))
		and errors.any(func(t: String) -> bool: return t.contains("不是精英怪")), "characters or a fake elite in a used pool are rejected")


func _test_traces() -> void:
	var secrets: Array[String] = []
	for table: String in ["monsters", "monster_skills", "encounters"]:
		for row: Dictionary in RuleData.table(table):
			if str(row["name_zh"]) != "":
				secrets.append(str(row["name_zh"]))
	var clean := true
	for map: Dictionary in RuleData.table("maps"):
		for kind: String in map["themes"]:
			for line: String in map["traces"][kind]:
				clean = clean and not line.contains(kind) and secrets.all(func(s: String) -> bool: return not line.contains(s))
	_check(clean, "traces never name a kind, monster, team or skill")
	var used: Dictionary = {}
	var same := true
	for s in 200:
		var line := RunMaps.trace("MAP_CELLAR", "菌沼", RunRoute.trace_seed(s, 1, 3, 0))
		used[line] = true
		same = same and line == RunMaps.trace("MAP_CELLAR", "菌沼", RunRoute.trace_seed(s, 1, 3, 0))
	_check(same and used.size() == 3, "trace is fixed by the seed, all 3 lines show up")
	_check(RunMaps.trace("MAP_CELLAR", "亡灵", 1) == "", "teams from an old save have no trace of their own")


## 换怪群之前存的局：这一格仍打存下来的对手，下一格换成怪群。
func _test_old_save() -> void:
	var st := RunState.new()
	st.start_flow(4242)
	st.cell = 8
	st.route_options.assign([
		{"type": "battle", "tier": "normal", "encounter": "ENC_S1_D1", "power": 0.85, "reward_gold": 0},
		{"type": "battle", "tier": "elite", "encounter": "ENC_S1_D4", "power": 0.85, "reward_gold": 0},
	])
	st.route_pick = 1
	st.last_theme = "野兽"
	st.phase = RunState.Phase.PREPARE
	var back := RunState.new()
	back.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var foes := RunRoute.build_foes(back.current_option())
	_check(foes.size() == 6 and foes[0].id == "CH_005" and foes[0].star == 2 and foes[1].star == 1,
		"old save: this cell keeps the stored team, its captain still gets a star")
	back.begin_battle()
	back.settle_round(false, "battle", 0)
	back.pending_rewards.clear()
	_check(back.leave_node() and back.cell == 9 and back.route_options.all(func(o: Dictionary) -> bool:
		return str(o["encounter"]) == "" or str(o["encounter"]).begins_with("ENC_CELLAR_")), "old save: monsters from the next cell on")
