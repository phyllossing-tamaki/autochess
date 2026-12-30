# -*- coding: utf-8 -*-
## 狩猎试玩入口与界面运行时测试（真实 battle_960 场景）：猎群连打 3 回合、积分为跨回合累计与存读档、
## 噩梦连杀 / 三星狼入口默认倍率获胜且够久（噩梦 ≥8 秒、三星狼 ≥7 秒）、加成不残留、跳跃弧线与斩杀飘字。
## godot --headless --path . -s res://scripts/dev/test_hunt_runtime.gd
extends SceneTree

var _pass := 0
var _fail := 0
var _frames := 0
var _scene: Node


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.set("pause_sim", true)
	root.add_child(_scene)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _apply_trial(bd: String) -> void:
	_scene._trial_bd = bd
	_scene._foe_scale = float(_scene._trial_default_foe_scale(bd))
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()
	if _scene._tick_timer != null:
		_scene._tick_timer.stop()


func _player_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0 and not u.is_token:
			out.append(u)
	return out


func _player_ids() -> Array:
	var ids: Array = []
	for u: BattleUnit in _player_units():
		ids.append(str(u.id))
	ids.sort()
	return ids


func _player_unit(id: String) -> BattleUnit:
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0 and u.id == id and not u.is_token:
			return u
	return null


func _has_inventory(eqp_id: String, copies: int) -> bool:
	return _scene._run.inventory.count(eqp_id) == copies


func _stats_state_from_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: BattleUnit in _player_units():
		var eqs: Array[String] = []
		for eq: String in u.equips:
			eqs.append(eq)
		out.append({
			"id": u.id, "star": u.star, "equips": eqs,
			"stats": {
				"hp": u.max_hp, "atk": u.atk, "def": u.defense,
				"atk_speed": u.atk_speed, "range": u.attack_range,
				"mana": u.max_mana, "skill_id": u.skill_id, "footprint": u.footprint,
				"crit": u.crit_chance, "lock": u.lock_target != null,
				"extra": u.extra_attack_ready,
			},
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return out


func _state_from_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: BattleUnit in _player_units():
		var eqs: Array[String] = []
		for eq: String in u.equips:
			eqs.append(eq)
		out.append({
			"id": u.id, "star": u.star, "x": u.x, "y": u.y, "equips": eqs,
			"stats": {
				"hp": u.max_hp, "atk": u.atk, "def": u.defense,
				"atk_speed": u.atk_speed, "range": u.attack_range,
				"mana": u.max_mana, "skill_id": u.skill_id, "footprint": u.footprint,
			},
		})
	return out


func _state_from_snapshots(snaps: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in snaps:
		if not (raw is Dictionary):
			continue
		var s: Dictionary = raw
		var eqs: Array[String] = []
		var raw_eq: Variant = s.get("equips", [])
		if raw_eq is Array:
			for eq: Variant in raw_eq:
				eqs.append(str(eq))
		var st: Dictionary = s.get("stats", {})
		out.append({
			"id": str(s.get("id", "")), "star": int(s.get("star", 1)),
			"x": int(s.get("x", 0)), "y": int(s.get("y", 0)), "equips": eqs,
			"stats": {
				"hp": int(st.get("hp", 1)), "atk": int(st.get("atk", 0)),
				"def": int(st.get("def", 0)), "atk_speed": float(st.get("atk_speed", 10.0)),
				"range": int(st.get("range", 1)), "mana": int(st.get("mana", 0)),
				"skill_id": str(st.get("skill_id", "")), "footprint": int(st.get("footprint", 1)),
			},
		})
	return out


func _views_aligned() -> bool:
	return (_scene._units as Array).size() == (_scene._views as Array).size() \
		and (_scene.sim == null or (_scene.sim.units as Array).size() == (_scene._units as Array).size())


func _fight_to_end(track: bool = false) -> Dictionary:
	var guard := 0
	var align_ok := true
	var saw_air_at_1 := false
	var landed_at_6 := false
	var walk_anim_not_used := true
	var jump_dust_seen := false
	var exec_seen := false
	while _scene._run.is_battle() and _scene.sim != null and guard < 1500:
		_scene._on_tick()
		guard += 1
		if not _views_aligned():
			align_ok = false
		if track:
			if _scene.sim.tick <= 5:
				for u: BattleUnit in _player_units():
					if u.airborne and (_scene._jump_arc as Dictionary).has(u):
						saw_air_at_1 = saw_air_at_1 or _scene.sim.tick == 1
					if u.airborne and (_scene._move_anim as Dictionary).has(u):
						walk_anim_not_used = false
			elif _scene.sim.tick == 6:
				landed_at_6 = (_scene._jump_arc as Dictionary).is_empty()
				for u2: BattleUnit in _player_units():
					if u2.airborne:
						landed_at_6 = false
				jump_dust_seen = not (_scene._jump_dust as Array).is_empty()
			if not (_scene._hud._exec_floaters as Dictionary).is_empty():
				exec_seen = true
	var settle: Dictionary = _scene._run.last_settle
	return {
		"win": bool(settle.get("win", false)), "ticks": int(_scene.sim.tick),
		"seconds": float(_scene.sim.tick) * float(_scene.TICK_SECONDS),
		"phase": int(_scene._run.phase), "aligned": align_ok,
		"jump": saw_air_at_1, "landed": landed_at_6,
		"no_walk": walk_anim_not_used, "dust": jump_dust_seen, "exec": exec_seen,
	}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("hunt runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	var hunt_eqs: Array = _scene.HUNT_TRIAL_EQUIPS
	var basics: Array = _scene.BASIC_EQUIPS
	# ---------------- 1) 猎群入口 ----------------
	_apply_trial("hunt")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _scene._run.hunt_ledger_signed and _scene._run.hunt_points == 0,
		"hunt trial: Lv7 / 999 gold / ledger signed at 0")
	_check(_player_ids() == ["CH_004", "CH_011", "CH_014", "CH_031", "CH_044", "CH_046"],
		"hunt trial: 6 units 狼/野猪/角鹰/影豹/盗贼/掘地矮人")
	var inv_ok := true
	for eq: Variant in hunt_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and _scene._run.abyss_cores == 1 and _scene._run.inventory.size() == 26
		and _has_inventory(GearRules.PROTO_ID, 1),
		"hunt trial: backpack has 13 hunt equips x1, basics x2 each, 1 proto, 1 core (26)")
	_check(_scene._run.population_cap() == 10 and _scene._board_population() == 6,
		"hunt trial: Lv7 pop cap 10, board population 6")
	var dl: Node = root.get_node("DataLoader")
	var shop_const: Array = (_scene.get_script() as Script).get_script_constant_map().get("SHOP_POOL", []) as Array
	var goblin_card_syn := ""
	for scard: Variant in shop_const:
		if scard is Dictionary and str((scard as Dictionary).get("id", "")) == "CH_009":
			goblin_card_syn = str((scard as Dictionary).get("syn", ""))
	var goblin_row: Dictionary = dl.call("get_character", "CH_009") as Dictionary
	_check(_scene._shop_pool.size() == 52 and _scene._card_by_id.has("CH_044")
		and _scene._card_by_id.has("CH_045") and _scene._card_by_id.has("CH_046")
		and _scene._card_by_id.has("CH_047") and _scene._card_by_id.has("CH_048")
		and _scene._card_by_id.has("CH_049") and _scene._card_by_id.has("CH_050")
		and _scene._card_by_id.has("CH_051") and _scene._card_by_id.has("CH_052")
		and goblin_card_syn == "战士 / 兽人" and str(goblin_row.get("class", "")) == "战士",
		"shop pool has 52 chars incl CH_044~052; CH_009 card 战士 / 兽人")
	var rows: Array = _scene._hud._synergy_rows()
	var sin_row: Dictionary = {}
	var beast_row: Dictionary = {}
	for r: Dictionary in rows:
		if str(r["name"]) == "刺客":
			sin_row = r
		elif str(r["name"]) == "野兽":
			beast_row = r
	_check(not sin_row.is_empty() and int(sin_row["count"]) == 4 and int(sin_row["tier"]) == 2
		and str((sin_row.get("row", {}) as Dictionary).get("tier3_effect", "")).contains("25%"),
		"hunt trial: 刺客 row shows 4 / tier2 (2/4/6)")
	_check(not beast_row.is_empty() and int(beast_row["count"]) == 4 and int(beast_row["tier"]) == 2
		and str((beast_row.get("row", {}) as Dictionary).get("tier2_effect", "")).contains("最多 8 次"),
		"hunt trial: 野兽 row shows 4 / tier2 (2/4)")
	# 13 件装备悬停文本 + 宽度换行不溢出（高度 <= 可用屏幕高度）
	var tip_ok := true
	var tip_height_ok := true
	for eq_id: String in hunt_eqs:
		var eq_row: Dictionary = dl.call("get_equipment", eq_id) as Dictionary
		var tip: String = _scene._equip_tooltip_text(eq_row)
		if tip.strip_edges() == "":
			tip_ok = false
		var body_h: float = _scene._hud._wrap_h(tip, 200.0) + 30.0
		if body_h > 528.0:
			tip_height_ok = false
	_check(tip_ok, "all 13 hunt equipment tooltips produce text")
	_check(tip_height_ok, "all 13 hunt equipment tooltips fit screen height")
	var cone_tip: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_012") as Dictionary)
	var blade_tip: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_036") as Dictionary)
	_check(cone_tip.contains("每次普攻暴击后") and cone_tip.contains("暴击率 +10%")
		and blade_tip.contains("数值等于当前暴击率"),
		"updated crit gear tooltips match new effects")
	# 新角色悬停/信息技能文本
	var skill_030: Dictionary = dl.call("get_skill", "SKL_030") as Dictionary
	var skill_036: Dictionary = dl.call("get_skill", "SKL_036") as Dictionary
	_check(str(skill_030.get("desc_zh", "")).contains("防御 -2")
		and str(skill_036.get("desc_zh", "")).contains("最多连续 3 次"),
		"new character skill descriptions available for hover/info")
	# 开战快照 / 属性
	var pre_json := JSON.stringify(_state_from_units())
	var pre_stats := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._run.is_battle(), "hunt round1 enters battle")
	_check(_scene.sim.rules.size() > 2 and _scene.sim.rules[_scene.sim.rules.size() - 1] is ArrowRules
		and _scene.sim.rules[_scene.sim.rules.size() - 2] is ArcaneRules
		and _scene.sim.rules[_scene.sim.rules.size() - 3] is HuntRules,
		"ArrowRules appended last, ArcaneRules second last, HuntRules third last in battle_960 sim rules")
	_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json
		and _scene._player_board.size() == 6,
		"hunt round1 start snapshot has 6 units and matches pre-battle stats")
	var hunt_r: HuntRules = _scene._hunt_rule()
	var boar := _player_unit("CH_044")
	var wolf := _player_unit("CH_011")
	var lynx := _player_unit("CH_031")
	# 4 野兽 + 4 刺客：野猪 130+33=163 / 14+2=16；狼 20+3=23 + assassin round(5.75)=6 ->29；暴击 .35
	_check(boar != null and boar.max_hp == 163 and boar.atk == 16
		and wolf != null and wolf.atk == 29 and _near(wolf.crit_chance, 0.35)
		and lynx != null and lynx.atk == 38 and _near(lynx.crit_chance, 0.35),
		"hunt round1 battle-start: beast 2-tier + assassin 2-tier applied (boar163/16, wolf29, lynx38)")
	var hres := _fight_to_end(true)
	print("[hunt runtime] hunt round1: win=%s ticks=%d sec=%.1f foe_scale=%.2f pts=%d" % [
		str(hres["win"]), int(hres["ticks"]), float(hres["seconds"]), float(_scene._foe_scale),
		int(_scene._run.hunt_points)])
	_check(bool(hres["win"]) and int(hres["ticks"]) >= 80,
		"hunt trial default: wins and lasts >= 8s (%.1fs)" % float(hres["seconds"]))
	_check(bool(hres["aligned"]), "hunt round1 _units/_views/sim.units aligned every tick")
	_check(bool(hres["jump"]) and bool(hres["landed"]) and bool(hres["no_walk"]) and bool(hres["dust"]),
		"hunt jump: arc from tick1, no walk animation, lands at tick6 with dust")
	_check(bool(hres["exec"]), "hunt execute floater store triggered during battle")
	_check(not (_scene._hud._exec_floaters as Dictionary).is_empty()
		and _hud_has_exec_text(), "hunt execute floater renders 斩杀 text")
	var hunt_pts1: int = hunt_r.battle_points(0)
	# 3 个怪物：MON_001/002 为 Boss 5+5，MON_003 被斩杀 2（不是 1+2）=> 12
	_check(hunt_pts1 == 12 and int(_scene._run.last_settle.get("hunt_added", -1)) == 12
		and int(_scene._run.last_settle.get("bounty", 0)) == 0,
		"hunt round1 ledger points = 5+5+2 = 12 (bosses 5 each, executed 2); bounty disabled")
	# 结算后属性还原（位置可能已跳跃；先比属性）
	_check(JSON.stringify(_stats_state_from_units()) == pre_stats,
		"hunt round1 settle: all temporary hunt stats/crit/lock restored")
	_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json,
		"hunt round1 settle: board snapshot unchanged")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned()
		and JSON.stringify(_state_from_units()) == pre_json,
		"hunt round1 prepare restored (positions/stats/equips identical)")
	# 存读档保留积分簿
	var saved: Dictionary = _scene._run.to_dict()
	var loaded := RunState.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	_check(loaded.hunt_ledger_signed and loaded.hunt_points == _scene._run.hunt_points
		and loaded.hunt_reward_tier == _scene._run.hunt_reward_tier,
		"hunt round1 save/load keeps signed/points/tier")
	# 再连打 2 回合：积分跨回合累计、加成不残留
	var expected_pts: int = _scene._run.hunt_points
	for round_i: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		_check(_scene._run.is_battle(), "hunt round%d enters battle" % (round_i + 2))
		_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json,
			"hunt round%d snapshot equals pre-battle" % (round_i + 2))
		var res := _fight_to_end(false)
		var round_pts: int = _scene._hunt_rule().battle_points(0)
		expected_pts += round_pts
		_check(bool(res["win"]) and int(res["ticks"]) >= 80,
			"hunt round%d wins and lasts >= 8s (%.1fs)" % [round_i + 2, float(res["seconds"])])
		_check(_scene._run.hunt_points == expected_pts
			and int(_scene._run.last_settle.get("hunt_added", -1)) == round_pts,
			"hunt round%d ledger accumulates (%d -> %d)" % [round_i + 2, expected_pts - round_pts, expected_pts])
		_check(JSON.stringify(_stats_state_from_units()) == pre_stats,
			"hunt round%d settle has no leftover temporary bonuses" % (round_i + 2))
		var saved2: Dictionary = _scene._run.to_dict()
		var loaded2 := RunState.new()
		loaded2.from_dict(JSON.parse_string(JSON.stringify(saved2)) as Dictionary)
		_check(loaded2.hunt_points == _scene._run.hunt_points,
			"hunt round%d save/load keeps points (%d)" % [round_i + 2, loaded2.hunt_points])
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and _views_aligned()
			and JSON.stringify(_state_from_units()) == pre_json,
			"hunt round%d prepare restored no residue" % (round_i + 2))

	# ---------------- 2) 噩梦连杀入口 ----------------
	_apply_trial("nightmare")
	_check(_scene._run.level == 7 and _scene._run.gold == 999 and not _scene._run.hunt_ledger_signed
		and _player_ids() == ["CH_001", "CH_004", "CH_007", "CH_011", "CH_031", "CH_045"],
		"nightmare trial: Lv7 / 999 / 6 units incl 梦魇, ledger unsigned")
	var mane := _player_unit("CH_045")
	_check(mane != null and mane.equips.has("EQP_052") and mane.max_mana == 60,
		"nightmare trial: 梦魇 carries 猎王之牙 EQP_052 and has 60 mana")
	var inv_n_ok := true
	for eq2: Variant in hunt_eqs:
		if not _has_inventory(str(eq2), 1):
			inv_n_ok = false
	for b2: Variant in basics:
		if not _has_inventory(str(b2), 2):
			inv_n_ok = false
	_check(inv_n_ok and _scene._run.inventory.size() == 26 and _scene._run.abyss_cores == 1
		and _has_inventory(GearRules.PROTO_ID, 1),
		"nightmare trial: backpack has 13 hunt equips + basics x2 + 1 proto + 1 core (26)")
	var npre := JSON.stringify(_state_from_units())
	var npre_stats := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var nm_res := _fight_to_end(false)
	print("[hunt runtime] nightmare trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f" % [
		str(nm_res["win"]), int(nm_res["ticks"]), float(nm_res["seconds"]), float(_scene._foe_scale)])
	_check(bool(nm_res["win"]) and int(nm_res["ticks"]) >= 80 and bool(nm_res["aligned"]),
		"nightmare trial default: wins and lasts >= 8s (%.1fs)" % float(nm_res["seconds"]))
	_check(_scene._run.hunt_points == 0 and not _scene._run.hunt_ledger_signed,
		"nightmare trial: unsigned ledger does not accumulate points")
	# 结算后：Hunt 临时加成全部还原（装备/人族静态加成留到下一回合重建）
	var n_clean := true
	for u: BattleUnit in _player_units():
		if u.crit_chance != -1.0 or u.lock_target != null or u.extra_attack_ready:
			n_clean = false
	var n_wolf := _player_unit("CH_011")
	var n_mane := _player_unit("CH_045")
	# 狼本体 95 + 15 人族守卫特长静态=110（2 野兽 +25% 已还原），梦魇本体 160+15 人族遗产=175；
	# 梦魇攻击=25+10 猎王之牙=35（刺客 +25% 已还原）
	if n_wolf != null and (n_wolf.max_hp != 110 or n_wolf.atk != 20):
		n_clean = false
	if n_mane != null and (n_mane.max_hp != 175 or n_mane.atk != 35):
		n_clean = false
	_check(n_clean, "nightmare trial settle: temporary hunt buffs/crit/lock restored")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned()
		and JSON.stringify(_state_from_units()) == npre,
		"nightmare trial prepare restored")

	# ---------------- 3) 三星狼入口 ----------------
	_apply_trial("wolf")
	_check(_scene._run.level == 7 and _scene._run.gold == 999 and not _scene._run.hunt_ledger_signed
		and _player_ids() == ["CH_004", "CH_011", "CH_022", "CH_044", "CH_046"],
		"wolf trial: Lv7 / 999 / 5 units 狼/野猪/盗贼/掘地矮人/月影")
	var wolf3 := _player_unit("CH_011")
	_check(wolf3 != null and wolf3.star == 3 and wolf3.equips.has("EQP_036")
		and _scene._board_population() == 5,
		"wolf trial: 3★ 狼 carries 断魂刃 EQP_036 (5 population)")
	var inv_w_ok := true
	for eq3: Variant in hunt_eqs:
		if not _has_inventory(str(eq3), 1):
			inv_w_ok = false
	for b3: Variant in basics:
		if not _has_inventory(str(b3), 2):
			inv_w_ok = false
	_check(inv_w_ok and _scene._run.inventory.size() == 26 and _scene._run.abyss_cores == 1
		and _has_inventory(GearRules.PROTO_ID, 1),
		"wolf trial: backpack has 13 hunt equips + basics x2 + 1 proto + 1 core (26)")
	var wpre := JSON.stringify(_state_from_units())
	var wpre_stats := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var w_res := _fight_to_end(false)
	print("[hunt runtime] wolf trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f" % [
		str(w_res["win"]), int(w_res["ticks"]), float(w_res["seconds"]), float(_scene._foe_scale)])
	# 刺客第 6 拍就落地开打（以前是第 10 拍），整场短了约半秒
	_check(bool(w_res["win"]) and int(w_res["ticks"]) >= 70 and bool(w_res["aligned"]),
		"wolf trial default: wins and lasts >= 7s (%.1fs)" % float(w_res["seconds"]))
	var w_clean := true
	for u2: BattleUnit in _player_units():
		if u2.crit_chance != -1.0 or u2.lock_target != null or u2.extra_attack_ready:
			w_clean = false
	var w3p := _player_unit("CH_011")
	var wb := _player_unit("CH_044")
	# 3★狼 266 生命（2 野兽 +25% 还原）、攻击 56+3 装备=59（刺客 +25% 还原）、攻速=7/(1.05)
	# 野猪 130 生命 / 14 攻（野兽 +25%/+15% 还原）
	if w3p != null and (w3p.max_hp != 266 or w3p.atk != 59 or not _near(w3p.atk_speed, 7.0 / 1.05)):
		w_clean = false
	if wb != null and (wb.max_hp != 130 or wb.atk != 14):
		w_clean = false
	_check(w_clean, "wolf trial settle: temporary hunt buffs/crit/lock restored")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned()
		and JSON.stringify(_state_from_units()) == wpre,
		"wolf trial prepare restored")


func _hud_has_exec_text() -> bool:
	for v: Dictionary in _scene._hud._floater_views():
		if str(v.get("text", "")) == "斩杀":
			return true
	return false
