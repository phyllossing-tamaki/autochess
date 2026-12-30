# -*- coding: utf-8 -*-
## 地图与 Boss 测试：按种子选图选 Boss、6 个 Boss 技能、蓄力、准备阶段预览、存档、过场和说明界面。
## godot --headless --path . -s res://scripts/dev/test_bosses.gd
extends SceneTree

const SAVE := "user://test_bosses_save.json"
const BOSSES := ["ENC_CELLAR_HYDRA", "ENC_CELLAR_COLOSSUS", "ENC_CELLAR_MATRON"]
## 第一次蓄力、第一次生效、第二次蓄力（毒息和鼠潮 / 苔壳）。
const FIRST := 40
const LAND := 55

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
	_test_maps()
	_test_pick()
	_test_venom()
	_test_regrow()
	_test_charge()
	_test_shell_and_crush()
	_test_brood_and_nest()
	_test_preview()
	_test_old_boss()
	_test_run_save()
	await _test_screens()
	print("bosses: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# 小工具
# ---------------------------------------------------------------------------

func _boss(id: String, x: int = 5, y: int = 1) -> BattleUnit:
	return BattleUnit.from_row(RuleData.index("monsters")[id], 1, x, y)


func _hero(x: int, y: int, hp: int = 1000) -> BattleUnit:
	return BattleUnit.from_row({"id": "CH_001", "hp": 1000, "atk": 0, "def": 5, "atk_speed": 10, "range": 1, "mana": 0}, 0, x, y) \
		if hp == 1000 else _hurt(_hero(x, y), hp)


func _hurt(u: BattleUnit, hp: int) -> BattleUnit:
	u.hp = hp
	return u


func _sim(units: Array) -> BattleSim:
	var sim := BattleSim.new(7)
	sim.rules.append(MonsterRules.new())
	for u: BattleUnit in units:
		sim.add_unit(u)
	sim.start_battle()
	return sim


func _rule(sim: BattleSim) -> MonsterRules:
	return sim.rules[0] as MonsterRules


## 只走规则的 on_tick，双方都不动手；召唤的怪照常落地。
func _to_tick(sim: BattleSim, tick: int) -> void:
	while sim.tick < tick:
		sim.tick += 1
		_rule(sim).on_tick(sim)
		sim._settle_spawns()


func _summoned(sim: BattleSim) -> Array:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.summoned)


# ---------------------------------------------------------------------------
# 地图
# ---------------------------------------------------------------------------

func _map_errors(maps: Array) -> Array[String]:
	return RunMaps.check_data(maps, RuleData.table("encounters"), RuleData.index("monsters"))


func _test_maps() -> void:
	var maps := RuleData.table("maps")
	_check(_map_errors(maps).is_empty(), "maps table is valid")
	var cellar := RunMaps.row("MAP_CELLAR")
	_check(cellar["bosses"] == BOSSES and cellar["themes"] == ["菌沼", "兽穴", "墓穴"], "cellar: 3 kinds and 3 bosses")
	for c: Array in [["themes", ["菌沼", "兽穴"]], ["elites", ["MON_018", "MON_017", "MON_004"]],
			["bosses", ["ENC_CELLAR_HYDRA", "ENC_CELLAR_COLOSSUS", "ENC_CELLAR_BOSS1"]], ["tint", "水"]]:
		var bad := maps.duplicate(true)
		bad[0][c[0]] = c[1]
		_check(not _map_errors(bad).is_empty(), "maps: bad %s is rejected" % c[0])
	var bad_trace := maps.duplicate(true)
	(bad_trace[0]["traces"] as Dictionary).erase("兽穴")
	_check(_map_errors(bad_trace).size() == 1, "maps: a kind without traces is rejected")


func _test_pick() -> void:
	var count: Dictionary = {}
	var steady := true
	for s in 3000:
		var run_seed := s * 7919 + 13
		var boss := RunMaps.pick_boss(run_seed, 1, RunMaps.pick(run_seed, 1))
		count[boss] = int(count.get(boss, 0)) + 1
		steady = steady and boss == RunMaps.pick_boss(run_seed, 1, "MAP_CELLAR")
	_check(steady and count.size() == 3 and BOSSES.all(func(id: String) -> bool: return absi(int(count[id]) - 1000) < 120),
		"boss is fixed by the seed, each about 1 in 3: %s" % count)
	var same := true
	for s in 200:
		var st := RunState.new()
		st.start_flow(s)
		var told := st.boss_id
		st.cell = 12
		st.enter_node()
		same = same and st.boss_id == told and str(st.route_options[0]["encounter"]) == told and st.boss_foes()[0].footprint == 2
	_check(same, "the boss told at the entrance is the boss in cell 12")


# ---------------------------------------------------------------------------
# 技能
# ---------------------------------------------------------------------------

func _test_venom() -> void:
	var near := _hero(3, 1)
	var far := _hero(0, 3)
	var weak := _hero(1, 0, 400)
	var fine := _hero(2, 3, 900)
	var hydra := _boss("MON_002")
	var sim := _sim([near, far, weak, fine, hydra])
	_to_tick(sim, FIRST - 1)
	_check(_rule(sim).areas.is_empty() and _rule(sim).charge_of(hydra, sim.tick).is_empty(), "venom: nothing before 4 s")
	_to_tick(sim, FIRST)
	var red := _rule(sim).danger_cells(sim.tick)
	_check(red.has(Vector2i(3, 1)) and red.has(Vector2i(0, 3)) and red.has(Vector2i(0, 0)) and not red.has(Vector2i(2, 3)),
		"venom: nearest, farthest and the most hurt of the rest")
	# 锁的是格子：最近的人走开，另一个人走进来。
	near.x = 5
	near.y = 3
	fine.x = 3
	fine.y = 0
	_to_tick(sim, LAND - 1)
	_check(fine.hp == 900 and far.hp == 1000, "venom: no damage while charging")
	_to_tick(sim, LAND)
	_check(near.hp == 1000 and fine.hp == 900 - 64 and far.hp == 1000 - 64 and weak.hp == 400 - 64,
		"venom: 80% attack to whoever stands in the cells after 1.5 s")
	_to_tick(sim, FIRST + 69)
	_check(_rule(sim).areas.is_empty(), "venom: quiet until 7 s later")
	_to_tick(sim, FIRST + 70)
	_check(_rule(sim).areas.size() == 1, "venom: again every 7 s")

	var pair := [_hero(3, 1), _hero(2, 1), _hero(2, 2)]
	sim = _sim(pair + [_boss("MON_002")])
	_to_tick(sim, LAND)
	_check(pair.all(func(u: BattleUnit) -> bool: return u.hp == 1000 - 64), "venom: overlapping breaths hurt once")
	var alone := _hero(3, 1)
	sim = _sim([alone, _boss("MON_002")])
	_to_tick(sim, LAND)
	_check(alone.hp == 1000 - 64, "venom: a single foe is only hit once")


func _test_regrow() -> void:
	# 7 个人两两隔开：一口只打 1 个，数得出打了几口。
	var spots := [Vector2i(4, 0), Vector2i(4, 3), Vector2i(2, 0), Vector2i(2, 3), Vector2i(0, 0), Vector2i(0, 3), Vector2i(0, 1)]
	for c: Array in [[600, 3], [599, 5]]:
		var foes: Array = []
		for i in spots.size():
			foes.append(_hero(spots[i].x, spots[i].y, 990 - i * 100))
		var hydra := _hurt(_boss("MON_002", 6, 1), c[0])
		var targets := MonsterRules._venom_targets(MonsterRules._sorted_foes(foes, hydra), int(c[1]))
		var sim := _sim(foes + [hydra])
		_to_tick(sim, FIRST)
		var want: Dictionary = {}
		for t: BattleUnit in targets:
			want.merge(MonsterRules._cells_in(sim.bounds, [MonsterRules._around(t, 1)]))
		var seen: Dictionary = {}
		for t: BattleUnit in targets:
			seen[t] = true
		_check(seen.size() == int(c[1]) and _rule(sim).danger_cells(sim.tick).keys().all(func(cell: Vector2i) -> bool: return want.has(cell))
			and _rule(sim).danger_cells(sim.tick).size() == want.size(), "regrow: %d breaths at %d / 1200 life" % [c[1], c[0]])
		var rest: Array = foes.filter(func(u: BattleUnit) -> bool: return not targets.has(u))
		_check(targets.slice(2).all(func(u: BattleUnit) -> bool:
			return rest.all(func(o: BattleUnit) -> bool: return u.hp < o.hp)), "regrow: the extra breaths take the most hurt (%d)" % c[1])


## 蓄力时停手、停步，眩晕打不断；倒下才取消。
func _test_charge() -> void:
	for id: String in ["MON_002", "MON_021", "MON_022"]:
		var boss := _boss(id)
		boss.max_hp = 100000
		boss.hp = 100000
		var hero := _hero(4, 1)
		hero.max_hp = 100000
		hero.hp = 100000
		var heard: Array = []
		var sim := BattleSim.new(7)
		sim.rules.append(MonsterRules.new())
		sim.event_sink = func(ev: String, p: Dictionary) -> void:
			if ev == "on_boss_charge":
				heard.append(p["unit"])
		sim.add_unit(hero)
		sim.add_unit(boss)
		sim.start_battle()
		while sim.tick < FIRST:
			sim.step()
		var hits := boss.attack_seq
		var at := Vector2i(boss.x, boss.y)
		var held := true
		while sim.tick < LAND - 1:
			sim.step()
			held = held and boss.attack_seq == hits and Vector2i(boss.x, boss.y) == at \
				and not _rule(sim).charge_of(boss, sim.tick).is_empty()
		_check(hits > 0 and held and heard == [boss], "%s: stands still for 1.5 s, one warning sound" % id)
		_check(float(_rule(sim).charge_of(boss, sim.tick)["progress"]) > 0.9, "%s: bar almost full at the end" % id)
		while sim.tick < LAND + 15:
			sim.step()
		_check(boss.attack_seq > hits and _rule(sim).charge_of(boss, sim.tick).is_empty(), "%s: fights on afterwards" % id)
		sim.event_sink = Callable()

	var target := _hero(3, 1)
	var hydra := _boss("MON_002")
	var sim2 := _sim([target, hydra])
	_to_tick(sim2, FIRST + 1)
	_rule(sim2)._stun_until[hydra] = 999
	_to_tick(sim2, LAND)
	_check(target.hp < 1000, "charge: a stun does not cancel it")
	target = _hero(3, 1)
	hydra = _boss("MON_002")
	sim2 = _sim([target, hydra])
	_to_tick(sim2, FIRST + 5)
	hydra.hp = 0
	_check(_rule(sim2).danger_cells(sim2.tick).is_empty() and _rule(sim2).charge_of(hydra, sim2.tick).is_empty(),
		"charge: red cells and bar vanish when the boss falls")
	_to_tick(sim2, LAND + 5)
	_check(target.hp == 1000, "charge: cancelled when the boss falls")


func _test_shell_and_crush() -> void:
	var close := _hero(3, 1)
	var away := _hero(1, 1)
	var stone := _boss("MON_021")
	var sim := _sim([close, away, stone])
	_to_tick(sim, FIRST)
	_check(_rule(sim).danger_cells(sim.tick).is_empty() and str(_rule(sim).charge_of(stone, sim.tick)["skill"]) == "BSK_SHELL",
		"shell: the first one is not an attack")
	_to_tick(sim, LAND)
	_check(stone.shield == 120 and close.hp == 1000, "shell: 10% of max life")
	_to_tick(sim, FIRST + 80)
	_check(_rule(sim).danger_cells(sim.tick).size() == 20 and str(_rule(sim).charge_of(stone, sim.tick)["skill"]) == "BSK_CRUSH",
		"crush: 2 cells around him when the old shell still holds")
	_to_tick(sim, LAND + 80)
	_check(close.hp == 1000 - 80 and away.hp == 1000, "crush: 100% attack within 2 cells")
	_check(stone.shield == 120, "shell: does not stack")

	stone.shield = 50
	_to_tick(sim, FIRST + 160 + 5)
	_check(not _rule(sim).danger_cells(sim.tick).is_empty(), "crush: a cracked shell still counts")
	stone.shield = 0
	_check(_rule(sim).danger_cells(sim.tick).is_empty() and str(_rule(sim).charge_of(stone, sim.tick)["skill"]) == "BSK_SHELL",
		"crush: breaking the shell clears the red cells at once")
	_to_tick(sim, LAND + 160)
	_check(close.hp == 1000 - 80 and stone.shield == 120, "crush: cancelled, the new shell still grows")
	stone.shield = 0
	_to_tick(sim, FIRST + 240)
	_check(_rule(sim).danger_cells(sim.tick).is_empty(), "crush: no attack when the shell was broken in time")


func _test_brood_and_nest() -> void:
	var queen := _boss("MON_022")
	var sim := _sim([_hero(0, 0), queen])
	_to_tick(sim, LAND - 1)
	_check(_summoned(sim).is_empty(), "brood: none while charging")
	_to_tick(sim, LAND)
	var rats := _summoned(sim)
	_check(rats.size() == 2 and rats.all(func(u: BattleUnit) -> bool:
		return u.id == "MON_023" and u.side == 1 and u.max_hp == 108 and u.hp == 108 and u.atk == 24),
		"brood: 2 rats, 9% life and 30% attack")
	_to_tick(sim, LAND + 70)
	_check(_summoned(sim).size() == 4, "brood: again every 7 s")
	queen.hp = 599
	_to_tick(sim, LAND + 140)
	_check(_summoned(sim).size() == 7, "nest: 3 rats below half life")
	for i in 4:
		for u: BattleUnit in _summoned(sim):
			u.hp = 0
			u.x = -9
		_to_tick(sim, LAND + 210 + i * 70)
	_check(int(_rule(sim)._called[queen]) == 12, "brood: 12 at most in one fight")
	_to_tick(sim, FIRST + 70 * 8 + 3)
	_check(_rule(sim).charge_of(queen, sim.tick).is_empty(), "brood: no more charging once all 12 are out")


# ---------------------------------------------------------------------------
# 准备阶段预览
# ---------------------------------------------------------------------------

## 200 个随机站位：开打后没人动，预览的格子和第一次真正的红格子对得上。
func _test_preview() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var venom_ok := true
	var crush_ok := true
	for i in 200:
		var foes: Array = []
		var taken: Dictionary = {}
		while foes.size() < 2 + i % 6:
			var p := Vector2i(rng.randi_range(0, 3), rng.randi_range(0, 3))
			if not taken.has(p):
				taken[p] = true
				foes.append(_hero(p.x, p.y))
		var hydra := _boss("MON_002")
		var seen := MonsterRules.boss_preview("BSK_VENOM", hydra, foes + [hydra], Rect2i(0, 0, 8, 4))
		var sim := _sim(foes + [hydra])
		_to_tick(sim, FIRST)
		var red := _rule(sim).danger_cells(sim.tick)
		venom_ok = venom_ok and seen["marks"].size() == 2 and (seen["cells"] as Dictionary).keys().all(
			func(c: Vector2i) -> bool: return red.has(c))
		if foes.size() == 2:
			venom_ok = venom_ok and seen["cells"].size() == red.size()
		_to_tick(sim, LAND)
		venom_ok = venom_ok and (seen["marks"] as Array).all(func(m: Dictionary) -> bool: return (m["unit"] as BattleUnit).hp < 1000)

		for u: BattleUnit in foes:
			u.hp = 1000
		var stone := _boss("MON_021", 4, 1)
		seen = MonsterRules.boss_preview("BSK_CRUSH", stone, foes + [stone], Rect2i(0, 0, 8, 4))
		sim = _sim(foes + [stone])
		_to_tick(sim, LAND + 80)
		var hit := foes.filter(func(u: BattleUnit) -> bool: return u.hp < 1000)
		crush_ok = crush_ok and hit.size() == seen["marks"].size() \
			and (seen["marks"] as Array).all(func(m: Dictionary) -> bool: return hit.has(m["unit"]))
	_check(venom_ok, "preview: venom marks the same nearest and farthest foe the fight picks (200 layouts)")
	_check(crush_ok, "preview: crush marks exactly who gets hit (200 layouts)")
	var queen := _boss("MON_022")
	_check(MonsterRules.boss_preview("BSK_SHELL", queen, [queen], Rect2i(0, 0, 8, 4))["cells"].is_empty()
		and MonsterRules.boss_preview("BSK_BROOD", queen, [queen], Rect2i(0, 0, 8, 4))["cells"].size() == 16
		and MonsterRules.boss_preview("BSK_VENOM", queen, [queen], Rect2i(0, 0, 8, 4))["cells"].is_empty(),
		"preview: shell draws nothing, brood draws the ring, an empty board is fine")


# ---------------------------------------------------------------------------
# 存档
# ---------------------------------------------------------------------------

## 旧存档已经走到 Boss 那一格：还打存下来的那支，九头蛇没有技能。
func _test_old_boss() -> void:
	var st := RunState.new()
	st.start_flow(99)
	st.cell = 12
	st.enter_node()
	st.route_options.assign([{"type": "boss", "tier": "boss", "encounter": "ENC_CELLAR_BOSS1", "power": 1.3, "reward_gold": 0}])
	var data := st.to_dict()
	for k: String in ["map_id", "boss_id", "map_seen"]:
		data.erase(k)
	var back := RunState.new()
	back.from_dict(JSON.parse_string(JSON.stringify(data)))
	_check(back.map_id == "MAP_CELLAR" and back.boss_id == "ENC_CELLAR_HYDRA" and not back.map_seen, "old save: first map, hydra")
	var foes := back.boss_foes()
	_check(foes[0].id == "MON_002" and foes[0].max_hp == 1560 and foes[0].skill_id == "" and foes.size() == 4,
		"old save in cell 12: the stored hydra, same strength, no skills")


func _test_run_save() -> void:
	RunSave.clear(SAVE)
	var ok := true
	for s in 30:
		var st := RunState.new()
		st.start_flow(s * 31)
		st.map_seen = s % 2 == 0
		RunSave.write(st, SAVE)
		var got := RunSave.read(SAVE)
		var back := RunState.new()
		ok = ok and int(got["status"]) == RunSave.Status.OK and back.from_dict(got["data"]) and back.map_id == st.map_id \
			and back.boss_id == st.boss_id and back.map_seen == st.map_seen
		back.cell = 12
		back.enter_node()
		ok = ok and str(back.route_options[0]["encounter"]) == st.boss_id
	_check(ok, "save: map, boss and seen flag survive quitting")

	var run := RunState.new()
	run.start_flow(4)
	var data := run.to_dict()
	_check(RunSave._valid(data), "save: valid as written")
	for c: Array in [["map_id", "MAP_NOWHERE"], ["map_id", 3], ["boss_id", "ENC_CELLAR_A1"], ["boss_id", 1], ["map_seen", "yes"]]:
		var bad := data.duplicate(true)
		bad[c[0]] = c[1]
		_check(not RunSave._valid(bad), "save: %s = %s is rejected" % c)
	for k: String in ["map_id", "boss_id", "map_seen"]:
		data.erase(k)
	_check(RunSave._valid(data), "save: fields may be missing")
	RunSave.clear(SAVE)


# ---------------------------------------------------------------------------
# 界面
# ---------------------------------------------------------------------------

func _click(scene: Node, pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		scene._unhandled_input(ev)


func _key(scene: Node, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	scene._unhandled_input(ev)


func _test_screens() -> void:
	var scene: Node = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	scene.run_flow = true
	scene.map_intro = true
	scene.save_path = SAVE
	scene.debug_run_seed = "12345"
	root.add_child(scene)
	for i in 5:
		await process_frame
	var run: RunState = scene._run
	_check(scene._map_intro.visible and not run.map_seen, "intro: covers a new map")
	var card: Rect2 = scene._route_panel._cards[0]["rect"]
	_click(scene, card.get_center())
	_check(not scene._map_intro.visible and run.map_seen and run.is_choosing(), "intro: the first click only enters the map")
	_check(bool(RunSave.read(SAVE)["data"].get("map_seen", false)), "intro: seen flag is saved")
	scene._open_route_panel()
	_check(not scene._map_intro.visible, "intro: shown once per map")
	var tint: Variant = (scene.get_node("Background").material as ShaderMaterial).get_shader_parameter("map_tint")
	_check(tint == RunMaps.tint("MAP_CELLAR") and tint != Color.WHITE, "map tint is on the background shader")

	_click(scene, scene._route_panel.MAP_RECT.get_center())
	_check(scene._boss_panel.visible and run.is_choosing(), "boss panel opens from the route panel")
	_key(scene, KEY_ESCAPE)
	_check(not scene._boss_panel.visible, "Esc closes the boss panel")
	_click(scene, card.get_center())
	_check(run.is_prepare(), "a route card still works")
	_check(scene._hud.boss_skill_tags().is_empty(), "no skill tags before the boss cell")
	_click(scene, scene._hud.boss_button_rect().get_center())
	_check(scene._boss_panel.visible, "boss panel opens while preparing")
	_click(scene, scene._boss_panel.CLOSE_RECT.get_center())
	_check(not scene._boss_panel.visible, "the cross closes it")

	for boss: String in BOSSES:
		run.cell = 12
		run.boss_id = boss
		run.enter_node()
		scene._start()
		scene._enter_prepare()
		scene._on_route_chosen(0)
		var tags: Array[Dictionary] = scene._hud.boss_skill_tags()
		var art: Node = scene._views[scene._units.find(scene._stage_boss())]
		_check(tags.size() == 2 and art is Sprite2D and (art as Sprite2D).texture != null, "%s: on the board with 2 skill tags" % boss)
		var fits := true
		for tag: Dictionary in tags:
			fits = fits and not (tag["rect"] as Rect2).intersects(scene._hud.boss_button_rect()) \
				and (tag["rect"] as Rect2).end.x <= scene._hud.BOSS_SKILL_RIGHT
			scene._hud._last_mouse = (tag["rect"] as Rect2).get_center()
			scene._hud._update_boss_hover()
			_check(scene._hud.hover_boss_skill == str(tag["id"]) and not scene._boss_preview().is_empty(),
				"%s: hovering %s asks for a preview" % [boss, tag["id"]])
		scene._hud._last_mouse = Vector2.INF
		scene._hud._update_boss_hover()
		_check(fits and scene._boss_preview().is_empty(), "%s: tags fit, preview ends with the hover" % boss)
		for u: BattleUnit in scene._units:
			if u.side == 0:
				u.max_hp = 99999
				u.hp = 99999
		scene._on_start_battle()
		scene._tick_timer.stop()
		for i in FIRST + 3:
			if run.is_battle():
				scene._on_tick()
		var unit: BattleUnit = scene._stage_boss()
		_check(run.is_battle() and not scene._monster_rule().charge_of(unit, scene.sim.tick).is_empty(), "%s: charges in the real battle" % boss)
		await process_frame
		scene._finish_battle(false)
		run.pending_rewards.clear()
	scene.queue_free()
	await process_frame
	RunSave.clear(SAVE)
