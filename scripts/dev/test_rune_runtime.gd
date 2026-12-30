# -*- coding: utf-8 -*-
## 符文工坊试玩入口与界面运行时测试（真实 battle_960 场景）：
## 四个入口默认倍率获胜且 >=8 秒；真实场景连打 3 回合核心/符文/加成不残留；
## 核心标记实时更新、悬停说明不溢出、重击/横扫飘字与弧光、财产险结算。
## godot --headless --path . -s res://scripts/dev/test_rune_runtime.gd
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
	_scene._run.round_num = 1
	_scene._run.insurance = RunState.START_INSURANCE
	_scene._run.last_settle = {}
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()
	if _scene._tick_timer != null:
		_scene._tick_timer.stop()


func _player_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0 and not u.is_token and not u.summoned:
			out.append(u)
	return out


func _player_ids() -> Array:
	var ids: Array = []
	for u: BattleUnit in _player_units():
		ids.append(str(u.id))
	ids.sort()
	return ids


func _player_unit(id: String) -> BattleUnit:
	for u: BattleUnit in _player_units():
		if str(u.id) == id:
			return u
	return null


func _has_inventory(eqp_id: String, copies: int) -> bool:
	return _scene._run.inventory.count(eqp_id) == copies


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
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", "")))
	return out


func _stats_state_from_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: BattleUnit in _player_units():
		var eqs: Array[String] = []
		for eq: String in u.equips:
			eqs.append(eq)
		out.append({
			"id": u.id, "star": u.star, "equips": eqs,
			"stats": {
				"hp": u.max_hp, "atk": u.atk, "defense": u.defense,
				"atk_speed": u.atk_speed, "range": u.attack_range,
				"mana": u.max_mana, "skill_id": u.skill_id, "footprint": u.footprint,
				"mana_regen": u.mana_regen,
			},
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", "")))
	return out


func _views_aligned() -> bool:
	return (_scene._units as Array).size() == (_scene._views as Array).size() \
		and _scene.sim != null and (_scene.sim.units as Array).size() == (_scene._units as Array).size()


func _fight_to_end() -> Dictionary:
	var guard := 0
	var align_ok := true
	var saw_heavy := false
	var saw_sweep := false
	var saw_heavy_float_done := false
	var saw_sweep_fx := false
	var max_heavy_float := 0
	var max_stacks := 0
	while _scene._run.is_battle() and _scene.sim != null and guard < 1800:
		_scene._on_tick()
		guard += 1
		if not _views_aligned():
			align_ok = false
		if _scene._run.is_battle():
			var hud = _scene._hud
			if not hud._heavy_floaters.is_empty():
				saw_heavy = true
				for raw: Variant in hud._heavy_floaters.keys():
					max_heavy_float = maxi(max_heavy_float, int((hud._heavy_floaters[raw] as Dictionary).get("amount", 0)))
			if not hud._sweep_fx.is_empty():
				saw_sweep_fx = true
			var eqr: EquipRules = _scene._equip_rule()
			if eqr != null:
				for u: BattleUnit in _player_units():
					max_stacks = maxi(max_stacks, eqr.sword_stacks(u))
			hud._tick_feedback(0.1)
	var settle: Dictionary = _scene._run.last_settle
	return {
		"win": bool(settle.get("win", false)), "ticks": int(_scene.sim.tick),
		"seconds": float(_scene.sim.tick) * float(_scene.TICK_SECONDS),
		"phase": int(_scene._run.phase), "aligned": align_ok,
		"heavy": saw_heavy, "heavy_max": max_heavy_float, "sweep": saw_sweep_fx,
		"max_stacks": max_stacks, "settle": settle,
	}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("rune runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	var dl: Node = root.get_node("DataLoader")
	var trial_eqs: Array = _scene.RUNE_TRIAL_EQUIPS
	var basics: Array = _scene.BASIC_EQUIPS

	# ---------------- 1) 六矮人工坊（rune） ----------------
	_apply_trial("rune")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "rune trial: Lv7 / 999 gold")
	_check(_player_ids() == ["CH_005", "CH_013", "CH_015", "CH_025", "CH_046", "CH_052"],
		"rune trial: 6 dwarves 斧手/剑士/掘地/火枪/勇士/大匠")
	var axe := _player_unit("CH_015")
	_check(axe != null and axe.equips == ["EQP_068", "EQP_069", "EQP_028"],
		"rune trial: 斧手 carries 磨锋剑+疾风护腕+饮血剑")
	var inv_ok := true
	for eq: Variant in trial_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and trial_eqs.size() == 11 and _scene._run.abyss_cores == 1
		and _scene._run.inventory.size() == 24 and _has_inventory(GearRules.PROTO_ID, 1),
		"rune trial: backpack 7 new + 饮血/磨锋/疾风/断魂 + basics x2 + 1 proto + 1 core (24)")
	var inv_names_ok := true
	for id: String in ["EQP_070", "EQP_071", "EQP_072", "EQP_073", "EQP_074", "EQP_075", "EQP_076",
			"EQP_028", "EQP_068", "EQP_069", "EQP_036"]:
		if not _has_inventory(id, 1):
			inv_names_ok = false
	_check(inv_names_ok, "rune trial: 7 new gear + 饮血剑/磨锋剑/疾风护腕/断魂刃 present")
	_check(_scene._run.population_cap() == 10 and _scene._board_population() == 6,
		"rune trial: Lv7 pop cap 10, board population 6")
	# 准备阶段核心标记：6 矮人核心 = 斧手（3 件装备）。
	_check(_scene._rune_core_unit(0) == axe, "rune prepare: core marker points at 斧手 (3 equips)")
	var core_line: String = _scene._rune_core_tooltip_line()
	_check(core_line.contains("斧手"), "rune prepare: 矮人 tooltip names current core (%s)" % core_line)
	# 装备/站位/上下场变化实时更新核心标记。
	var eq_backup: Array[String] = axe.equips.duplicate()
	var sword := _player_unit("CH_013")
	axe.equips.clear()
	sword.equips.append_array(["EQP_001", "EQP_003", "EQP_006"])
	_check(_scene._rune_core_unit(0) == sword, "rune prepare: core marker updates live when equipment moves")
	sword.equips.clear()
	axe.equips.append_array(eq_backup)
	_check(_scene._rune_core_unit(0) == axe, "rune prepare: core marker returns after restore")
	# 只有 3 名矮人且无王冠 → 不显示标记。
	var keep_units: Array = _scene._units.duplicate()
	var removed := 0
	for raw: BattleUnit in keep_units:
		if raw.id == "CH_025" or raw.id == "CH_052" or raw.id == "CH_005":
			_scene._units.erase(raw)
			removed += 1
	_check(removed == 3 and _scene._rune_core_unit(0) == null,
		"core marker hidden below 4 dwarves and no crown")
	_scene._units.assign(keep_units)
	# 王冠：没有 4 矮人时，带王冠者直接核心并显示标记（用巨熊熔炉：非矮人巨熊带王冠，只留 3 名矮人）。
	_apply_trial("bear")
	var bear_crown := _player_unit("CH_029")
	for raw2: BattleUnit in _scene._units.duplicate():
		if raw2.id == "CH_025" or raw2.id == "CH_052":
			_scene._units.erase(raw2)
	bear_crown.equips.clear()
	bear_crown.equips.append_array(["EQP_076", "EQP_068", "EQP_028"])
	_check(_scene._rune_core_unit(0) == bear_crown, "crown carrier is core even below 4 dwarves")
	# 恢复并重新载入入口（避免临时修改残留）。
	_apply_trial("rune")
	axe = _player_unit("CH_015")
	# 羁绊面板（数据驱动）
	var rows: Array = _scene._hud._synergy_rows()
	var dwarf_row: Dictionary = {}
	var warrior_row: Dictionary = {}
	for r: Dictionary in rows:
		if str(r["name"]) == "矮人":
			dwarf_row = r
		elif str(r["name"]) == "战士":
			warrior_row = r
	_check(not dwarf_row.is_empty() and int(dwarf_row["count"]) == 6 and int(dwarf_row["tier"]) == 3
		and str((dwarf_row.get("row", {}) as Dictionary).get("tier1_effect", "")).contains("+10%")
		and str((dwarf_row.get("row", {}) as Dictionary).get("tier2_effect", "")).contains("属性翻倍")
		and str((dwarf_row.get("row", {}) as Dictionary).get("tier3_effect", "")).contains("效果"),
		"rune trial: 矮人 row 6 / tier3 (2/4/6 tiers)")
	_check(not warrior_row.is_empty() and int(warrior_row["count"]) == 2 and int(warrior_row["tier"]) == 1
		and str((warrior_row.get("row", {}) as Dictionary).get("tier1_effect", "")).contains("+25%"),
		"rune trial: 战士 row 2 / tier1 (2/4 tiers, +25%)")
	# 悬停说明：7 件新装备 + 饮血剑/磨锋剑/疾风护腕/断魂刃 + 基础/转职
	var tip_ok := true
	var tip_h_ok := true
	var tip_ids := ["EQP_070", "EQP_071", "EQP_072", "EQP_073", "EQP_074", "EQP_075", "EQP_076",
		"EQP_028", "EQP_068", "EQP_069", "EQP_036", "EQP_001", "EQP_004", "EQP_031", "EQP_058"]
	for eq_id: String in tip_ids:
		var er: Dictionary = dl.call("get_equipment", eq_id) as Dictionary
		var tip: String = _scene._equip_tooltip_text(er)
		if tip.strip_edges() == "":
			tip_ok = false
		if _scene._hud._wrap_h(tip, 240.0) + 30.0 > 528.0:
			tip_h_ok = false
	_check(tip_ok and tip_h_ok, "all rune equipment tooltips produce text and fit height (width 240)")
	var t70: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_070") as Dictionary)
	var t71: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_071") as Dictionary)
	var t72: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_072") as Dictionary)
	var t36: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_036") as Dictionary)
	var t52: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_052") as Dictionary)
	var t1: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_001") as Dictionary)
	var t31: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_031") as Dictionary)
	var t73: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_073") as Dictionary)
	var t76: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_076") as Dictionary)
	var no_rune_hint := true
	for tip_txt: String in [t70, t71, t72, t36, t52, t1, t31, t73, t76]:
		if tip_txt.contains("符文：") or tip_txt.contains("这件不能刻符文"):
			no_rune_hint = false
	_check(no_rune_hint and t76.contains("这顶王冠不能刻符文"),
		"rune doubling hint lines removed; rune crown own effect text kept")
	var skill_ok := true
	for sk: String in ["SKL_047", "SKL_048", "SKL_049", "SKL_050"]:
		var srow: Dictionary = dl.call("get_skill", sk) as Dictionary
		if str(srow.get("name_zh", "")) == "" or str(srow.get("desc_zh", "")).strip_edges() == "":
			skill_ok = false
	_check(skill_ok, "new skills SKL_047~050 have names and descriptions")
	var t47: String = str((dl.call("get_skill", "SKL_047") as Dictionary).get("desc_zh", ""))
	var t50: String = str((dl.call("get_skill", "SKL_050") as Dictionary).get("desc_zh", ""))
	_check(t47.contains("翻倍的那份也算") and not t47.contains("不能刻符文的装备之外")
		and _scene._hud._wrap_h(t50, 240.0) + 30.0 <= 420.0,
		"skill texts: SKL_047 plain wording, SKL_050 fits card tooltip")
	var card_h_ok := true
	for cid: String in ["CH_005", "CH_013", "CH_015", "CH_029", "CH_052"]:
		var crow: Dictionary = dl.call("get_character", cid) as Dictionary
		var sl: Dictionary = dl.call("get_skill", str(crow.get("skill_id", ""))) as Dictionary
		var body := "%s / %s · %s · %d 金\n生命 %s  攻击 %s  防御 %s\n攻速 %s  射程 %s  法力 %s\n技能：%s：%s" % [
			crow.get("race", ""), crow.get("class", ""), crow.get("rarity", ""), int(crow.get("cost", 0)),
			str(crow.get("hp", "")), str(crow.get("atk", "")), str(crow.get("def", "")),
			str(crow.get("atk_speed", "")), str(crow.get("range", "")), str(crow.get("mana", "")),
			str(sl.get("name_zh", "")), str(sl.get("desc_zh", ""))]
		if _scene._hud._wrap_h(body, 240.0) + 30.0 > 420.0:
			card_h_ok = false
	_check(card_h_ok, "new/updated character card tooltips fit above shop cards")
	var rel_row: Dictionary = dl.call("get_relic", "REL_013") as Dictionary
	_check(str(rel_row.get("name_zh", "")) == "祖传铁砧"
		and not str(rel_row.get("effect_zh", "")).strip_edges() == ""
		and _scene._hud._wrap_h(str(rel_row.get("effect_zh", "")), 200.0) + 30.0 <= 528.0,
		"REL_013 祖传铁砧 tooltip fits")
	# 羁绊/新装备悬停高度
	var syn_ok := true
	for rn: Array in [[dwarf_row, 380.0], [warrior_row, 380.0]]:
		var row_d: Dictionary = rn[0]
		var lines := PackedStringArray()
		for kk: int in range(1, 6):
			var txt := str((row_d.get("row", {}) as Dictionary).get("tier%d_effect" % kk, ""))
			if txt != "":
				lines.append(txt)
		if String(row_d.get("name", "")) == "矮人":
			lines.append(_scene._rune_core_tooltip_line())
		if _scene._hud._wrap_h("\n".join(lines), float(rn[1])) + 30.0 > 528.0:
			syn_ok = false
	_check(syn_ok, "矮人/战士 synergy tooltips fit with current core line")
	# 存档/读档保留背包
	var saved: Dictionary = _scene._run.to_dict()
	var loaded := RunState.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	_check(loaded.inventory.has("EQP_070") and loaded.inventory.has("EQP_076")
		and loaded.inventory.has("EQP_036") and loaded.inventory.size() == 24
		and loaded.inventory.has(GearRules.PROTO_ID),
		"save/load keeps rune trial backpack")
	# 开战
	var pre_json := JSON.stringify(_state_from_units())
	var pre_stats := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._run.is_battle(), "rune round1 enters battle")
	var rules: Array = _scene.sim.rules
	var rune_idx := -1
	var equip_idx := -1
	var human_idx := -1
	for i: int in rules.size():
		if rules[i] is EquipRules:
			equip_idx = i
		elif rules[i] is RuneRules:
			rune_idx = i
		elif rules[i] is HumanRules:
			human_idx = i
	_check(equip_idx >= 0 and rune_idx == equip_idx + 1 and human_idx == rune_idx + 1,
		"RuneRules sits after EquipRules and before HumanRules")
	var rr: RuneRules = _scene._rune_rule()
	_check(rr != null and rr.dwarf_tier(0) == 3 and rr.warrior_tier(0) == 1
		and rr.core(0) == axe and rr.double_attr(0) and rr.double_eff(0),
		"rune battle-start: dwarf tier3, warrior tier1, core 斧手, attr+effect doubled")
	var extra_ok: bool = axe.rune_extra.get("EQP_068", 0) == 1 and axe.rune_extra.get("EQP_069", 0) == 1 \
		and axe.rune_extra.get("EQP_028", 0) == 1 and axe.equips.size() == 3
	_check(extra_ok, "rune battle-start: 斧手 rune_extra 068/069/028=1, equips still 3 (no second copy)")
	# 6 矮人核心里 斧手有 3 装备：属性翻倍 + 效果翻倍 + 趁手 6 件；只验证核心标记与 rune_extra，不写死数值。
	_check(_scene._rune_core_unit(0) == axe, "rune battle: core marker follows core in battle")
	var hres := _fight_to_end()
	print("[rune runtime] rune: win=%s ticks=%d sec=%.1f foe_scale=%.2f heavy=%d heavy_max=%d sweep=%s stacks=%d" % [
		str(hres["win"]), int(hres["ticks"]), float(hres["seconds"]), float(_scene._foe_scale),
		int(bool(hres["heavy"])), int(hres["heavy_max"]), str(hres["sweep"]), int(hres["max_stacks"])])
	_check(bool(hres["win"]) and int(hres["ticks"]) >= 80,
		"rune trial default: wins and lasts >= 8s (%.1fs)" % float(hres["seconds"]))
	_check(bool(hres["aligned"]), "rune round1 _units/_views/sim.units aligned every tick")
	_check(bool(hres["heavy"]) and int(hres["heavy_max"]) > 0 and int(hres["max_stacks"]) > 0,
		"rune round1 HUD saw heavy floaters and sword stacks grew (#max %d)" % int(hres["heavy_max"]))
	# 战后清空：核心/符文/加成不残留。
	var clean_ok := rr.core(0) == null and not rr.double_attr(0) and not rr.double_eff(0)
	for u: BattleUnit in _player_units():
		if not u.rune_extra.is_empty():
			clean_ok = false
	_check(clean_ok, "rune round1 settle: core/rune_extra/doubling cleared")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned()
		and JSON.stringify(_state_from_units()) == pre_json
		and JSON.stringify(_stats_state_from_units()) == pre_stats,
		"rune round1 prepare restored (positions/stats/equips identical)")
	# 连打 2 回合（共 3 回合）
	for round_i: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		var r2 := _fight_to_end()
		var rr2: RuneRules = _scene._rune_rule()
		var clean_r: bool = rr2.core(0) == null and not rr2.double_attr(0)
		for u2: BattleUnit in _player_units():
			if not u2.rune_extra.is_empty():
				clean_r = false
		_check(bool(r2["win"]) and int(r2["ticks"]) >= 80 and bool(r2["aligned"]) and clean_r,
			"rune round%d wins >=8s and no rune residue (%.1fs)" % [round_i + 2, float(r2["seconds"])])
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre_json,
			"rune round%d prepare restored" % (round_i + 2))

	# ---------------- 2) 巨熊熔炉（bear） ----------------
	_apply_trial("bear")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_005", "CH_013", "CH_015", "CH_025", "CH_029", "CH_052"],
		"bear trial: 6 units 巨熊熔炉")
	var bear := _player_unit("CH_029")
	_check(bear != null and bear.equips == ["EQP_036", "EQP_068", "EQP_028"],
		"bear trial: 巨熊 carries 断魂刃+磨锋剑+饮血剑")
	_check(_scene._rune_core_unit(0) == bear, "bear prepare: core marker points at 巨熊 (3 equips)")
	var rows_b: Array = _scene._hud._synergy_rows()
	var rb_d: Dictionary = {}
	var rb_w: Dictionary = {}
	var rb_h: Dictionary = {}
	for r: Dictionary in rows_b:
		match str(r["name"]):
			"矮人": rb_d = r
			"战士": rb_w = r
			"重甲": rb_h = r
	_check(int(rb_d.get("count", 0)) == 5 and int(rb_d.get("tier", 0)) == 2
		and int(rb_w.get("count", 0)) == 2 and int(rb_w.get("tier", 0)) == 1
		and int(rb_h.get("count", 0)) == 2 and int(rb_h.get("tier", 0)) == 1,
		"bear trial: 矮人 5/tier2, 战士 2/tier1, 重甲 2/tier1")
	var pre_b := JSON.stringify(_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var rr_b: RuneRules = _scene._rune_rule()
	_check(rr_b.dwarf_tier(0) == 2 and rr_b.warrior_tier(0) == 1 and rr_b.heavy_tier(0) == 1
		and rr_b.core(0) == bear and not rr_b.double_eff(0),
		"bear battle-start: dwarf tier2 (5), warrior tier1, heavy tier1, core 巨熊, attr only")
	var bres := _fight_to_end()
	print("[rune runtime] bear: win=%s ticks=%d sec=%.1f foe_scale=%.2f heavy_max=%d sweep=%s" % [
		str(bres["win"]), int(bres["ticks"]), float(bres["seconds"]), float(_scene._foe_scale),
		int(bres["heavy_max"]), str(bres["sweep"])])
	_check(bool(bres["win"]) and int(bres["ticks"]) >= 80 and bool(bres["aligned"]),
		"bear trial default: wins and lasts >= 8s (%.1fs)" % float(bres["seconds"]))
	_check(bool(bres["heavy"]) and int(bres["heavy_max"]) > 0, "bear round1 HUD saw heavy floaters")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre_b,
		"bear prepare restored")

	# ---------------- 3) 三星斧手（axe） ----------------
	_apply_trial("axe")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_009", "CH_013", "CH_015", "CH_046", "CH_047"]
		and _scene._board_population() == 5,
		"axe trial: 5 units 三星斧手 5 population")
	var axe3 := _player_unit("CH_015")
	_check(axe3 != null and axe3.star == 3 and axe3.equips == ["EQP_001", "EQP_003", "EQP_006"],
		"axe trial: 3★ 斧手 carries 铁剑+小圆盾+草鞋")
	_check(_scene._rune_core_unit(0) == axe3, "axe prepare: core marker on 3★ 斧手 (4 dwarves)")
	var pre_a := JSON.stringify(_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var rr_a: RuneRules = _scene._rune_rule()
	_check(rr_a.dwarf_tier(0) == 2 and rr_a.warrior_tier(0) == 1 and rr_a.core(0) == axe3
		and not rr_a.double_eff(0), "axe battle-start: 4 dwarves attr only, 3 warriors? tier1, core 斧手")
	var ares := _fight_to_end()
	print("[rune runtime] axe: win=%s ticks=%d sec=%.1f foe_scale=%.2f heavy_max=%d" % [
		str(ares["win"]), int(ares["ticks"]), float(ares["seconds"]), float(_scene._foe_scale),
		int(ares["heavy_max"])])
	_check(bool(ares["win"]) and int(ares["ticks"]) >= 80 and bool(ares["aligned"]),
		"axe trial default: wins and lasts >= 8s (%.1fs)" % float(ares["seconds"]))
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre_a,
		"axe prepare restored")

	# ---------------- 4) 横扫队（sweep） ----------------
	_apply_trial("sweep")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_001", "CH_009", "CH_015", "CH_039", "CH_041", "CH_043"],
		"sweep trial: 6 units 酋长 / 哥布林 / 斧手 / 剑士 / 魔化战士 / 骑士")
	var no_eq := true
	for u: BattleUnit in _player_units():
		if not u.equips.is_empty():
			no_eq = false
	_check(no_eq, "sweep trial: nobody carries equipment")
	_check(_scene._rune_core_unit(0) == null, "sweep prepare: no core marker (no equipment core)")
	# 横扫弧光：同一主目标一次只画一道，约 0.2 秒后消失。
	_scene._hud._sweep_fx.clear()
	_scene._hud._ui_time = 0.0
	var fx_u: BattleUnit = _player_units()[0]
	_scene._hud.add_sweep_fx(fx_u)
	_scene._hud.add_sweep_fx(fx_u)
	_check(_scene._hud._sweep_fx.size() == 1, "sweep fx dedupes: one crescent per sweep (not per target)")
	_scene._hud._tick_feedback(0.21)
	_check(_scene._hud._sweep_fx.is_empty(), "sweep crescent fades out within ~0.2s")
	var pre_s := JSON.stringify(_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var rr_s: RuneRules = _scene._rune_rule()
	_check(rr_s.warrior_tier(0) == 2 and rr_s.core(0) == null and rr_s.dwarf_tier(0) == 0,
		"sweep battle-start: warrior tier2, no dwarves, no core")
	var sres := _fight_to_end()
	print("[rune runtime] sweep: win=%s ticks=%d sec=%.1f foe_scale=%.2f heavy_max=%d sweep_fx=%s" % [
		str(sres["win"]), int(sres["ticks"]), float(sres["seconds"]), float(_scene._foe_scale),
		int(sres["heavy_max"]), str(sres["sweep"])])
	_check(bool(sres["win"]) and int(sres["ticks"]) >= 80 and bool(sres["aligned"]),
		"sweep trial default: wins and lasts >= 8s (%.1fs)" % float(sres["seconds"]))
	_check(bool(sres["heavy"]) and bool(sres["sweep"]),
		"sweep trial HUD saw heavy floaters and sweep arc fx")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre_s,
		"sweep prepare restored")

	# ---------------- 5) 财产险结算（默认关闭；赢了不给；战败才给；结算显示） ----------------
	_apply_trial("rune")
	_check(not _scene._rune_rule().property_insurance_enabled,
		"property insurance disabled by default in trial entries")
	var txt: String = _scene._settle_text({"round": 1, "win": false, "property_insurance": 12,
		"gold_before": 100, "gold_after": 112})
	_check(txt.contains("财产险 +12 金"), "settlement text shows 财产险 +N 金")
	# 赢了不给：开启财产险后强制胜利结算，settle 不应有 property_insurance。
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var rr_w: RuneRules = _scene._rune_rule()
	rr_w.property_insurance_enabled = true
	_scene._finish_battle(true)
	_check(not _scene._run.last_settle.has("property_insurance")
		and _scene._result_text.find("财产险") < 0,
		"property insurance: win pays nothing")
	# 战败才给：六矮人核心 斧手 装备总价 3 优质=180 → 10% = 18 金；结算显示。
	_apply_trial("rune")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var rr_p: RuneRules = _scene._rune_rule()
	rr_p.property_insurance_enabled = true
	_check(rr_p.core_equip_price(0) == 180 and rr_p.property_payout(0) == 18,
		"property insurance: core price 180 -> payout 18")
	var gold_before_p: int = _scene._run.gold
	for u2: BattleUnit in _player_units():
		u2.hp = 0
		u2.state = BattleUnit.State.DEAD
	_scene._on_tick()
	var set_fail: Dictionary = _scene._run.last_settle
	_check(int(set_fail.get("property_insurance", 0)) == 18
		and int(set_fail.get("gold_after", 0)) == _scene._run.gold
		and _scene._run.gold >= gold_before_p + 18
		and _scene._result_text.contains("财产险 +18 金"),
		"property insurance: loss pays 18 gold and settlement shows 财产险 +18 金")
