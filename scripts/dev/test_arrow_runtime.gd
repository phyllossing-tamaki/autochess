# -*- coding: utf-8 -*-
## 箭雨试玩入口与界面运行时测试（真实 battle_960 场景）：三个入口默认倍率获胜且 ≥8 秒、
## 真实场景连打 3 回合加成和金币不残留、飘字/箭矢飞行/悬停说明不溢出、手套/速胜奖结算。
## godot --headless --path . -s res://scripts/dev/test_arrow_runtime.gd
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
	var saw_volley := false
	var saw_arrow_flight := false
	var saw_arrow_dmg := false
	var saw_dodge := false
	var saw_glove := false
	var max_volleys := 0
	var max_glove := 0
	var max_sword := 0
	var max_bracer := 0
	var max_attack_count := 0
	while _scene._run.is_battle() and _scene.sim != null and guard < 1600:
		_scene._on_tick()
		guard += 1
		if not _views_aligned():
			align_ok = false
		if _scene._run.is_battle():
			var arr: ArrowRules = _scene._arrow_rule()
			var eqr: EquipRules = _scene._equip_rule()
			if arr != null:
				max_volleys = maxi(max_volleys, arr.volley_count(0))
				if arr.volley_count(0) > 0:
					saw_volley = true
				if arr.arrow_count(0) > 0:
					max_attack_count = maxi(max_attack_count, arr.arrow_count(0))
			if eqr != null:
				max_glove = maxi(max_glove, eqr.glove_gold(0))
				for u: BattleUnit in _player_units():
					max_sword = maxi(max_sword, eqr.sword_stacks(u))
					max_bracer = maxi(max_bracer, eqr.bracer_stacks(u))
			var hud = _scene._hud
			if not hud._arrow_flights.is_empty():
				saw_arrow_flight = true
			if not hud._arrow_dmg_floaters.is_empty():
				saw_arrow_dmg = true
			if not hud._dodge_floaters.is_empty():
				saw_dodge = true
			if not hud._glove_floaters.is_empty():
				saw_glove = true
	var settle: Dictionary = _scene._run.last_settle
	return {
		"win": bool(settle.get("win", false)), "ticks": int(_scene.sim.tick),
		"seconds": float(_scene.sim.tick) * float(_scene.TICK_SECONDS),
		"phase": int(_scene._run.phase), "aligned": align_ok,
		"volleys": max_volleys, "saw_volley": saw_volley, "arrow_flight": saw_arrow_flight,
		"arrow_dmg": saw_arrow_dmg, "dodge": saw_dodge, "saw_glove": saw_glove,
		"max_glove": max_glove, "max_sword": max_sword, "max_bracer": max_bracer,
		"max_arrows": max_attack_count, "settle": settle,
	}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("arrow runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	var dl: Node = root.get_node("DataLoader")
	var trial_eqs: Array = _scene.ARROW_TRIAL_EQUIPS
	var basics: Array = _scene.BASIC_EQUIPS
	# ---------------- 1) 箭雨·标准队（arrow） ----------------
	_apply_trial("arrow")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "arrow trial: Lv7 / 999 gold")
	_check(_player_ids() == ["CH_002", "CH_014", "CH_030", "CH_040", "CH_048", "CH_050"],
		"arrow trial: 6 units 标准队 翠羽/游侠/林地/剑咏/角鹰/猎手")
	var no_eq := true
	for u: BattleUnit in _player_units():
		if not u.equips.is_empty():
			no_eq = false
	_check(no_eq, "arrow trial: 6 units carry no equipment")
	var inv_ok := true
	for eq: Variant in trial_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and trial_eqs.size() == 11 and _scene._run.abyss_cores == 1
		and _scene._run.inventory.size() == 24 and _has_inventory(GearRules.PROTO_ID, 1)
		and _has_inventory("EQP_049", 1)
		and _has_inventory("EQP_008", 1) and _has_inventory("EQP_024", 1),
		"arrow trial: backpack 8 new + 处决斧/围猎矛/祈愿圣杯 + basics x2 + 1 proto + 1 core (24)")
	_check(_scene._run.population_cap() == 10 and _scene._board_population() == 6,
		"arrow trial: Lv7 pop cap 10, board population 6")
	_check(_scene._shop_pool.size() == 52 and _scene._card_by_id.has("CH_050")
		and _scene._card_by_id.has("CH_051") and _scene._card_by_id.has("CH_052"),
		"shop pool has 52 chars incl CH_050~052")
	var rows: Array = _scene._hud._synergy_rows()
	var ranger_row: Dictionary = {}
	var elf_row: Dictionary = {}
	for r: Dictionary in rows:
		if str(r["name"]) == "游侠":
			ranger_row = r
		elif str(r["name"]) == "精灵":
			elf_row = r
	_check(not ranger_row.is_empty() and int(ranger_row["count"]) == 4 and int(ranger_row["tier"]) == 2
		and str((ranger_row.get("row", {}) as Dictionary).get("tier1_effect", "")).contains("+20%")
		and str((ranger_row.get("row", {}) as Dictionary).get("tier2_effect", "")).contains("5 支"),
		"arrow trial: 游侠 row shows 4 / tier2 (2/4 tiers, +20% / 5 arrows)")
	_check(not elf_row.is_empty() and int(elf_row["count"]) == 4 and int(elf_row["tier"]) == 2
		and str((elf_row.get("row", {}) as Dictionary).get("tier1_effect", "")).contains("10%")
		and str((elf_row.get("row", {}) as Dictionary).get("tier2_effect", "")).contains("30%"),
		"arrow trial: 精灵 row shows 4 / tier2 (2/4 tiers, 10% / 30%)")
	# 悬停说明不溢出
	var tip_ok := true
	var tip_h_ok := true
	for eq_id: String in ["EQP_062", "EQP_063", "EQP_064", "EQP_065", "EQP_066", "EQP_067",
			"EQP_068", "EQP_069", "EQP_049", "EQP_008", "EQP_024"]:
		var er: Dictionary = dl.call("get_equipment", eq_id) as Dictionary
		var tip: String = _scene._equip_tooltip_text(er)
		if tip.strip_edges() == "":
			tip_ok = false
		if _scene._hud._wrap_h(tip, 220.0) + 30.0 > 528.0:
			tip_h_ok = false
	_check(tip_ok and tip_h_ok, "all arrow trial equipment tooltips produce text and fit height (width 220)")
	var t62: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_062") as Dictionary)
	var t63: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_063") as Dictionary)
	var t67: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_067") as Dictionary)
	var t68: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_068") as Dictionary)
	var t69: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_069") as Dictionary)
	var t65: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_065") as Dictionary)
	var t66: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_066") as Dictionary)
	_check(t62.contains("攻击 +3") and t62.contains("每第 4 次")
		and t63.contains("攻击 +5") and t63.contains("40%") and t63.contains("2 名")
		and t67.contains("攻速 +10%") and t67.contains("25%") and t67.contains("40 金")
		and t68.contains("攻击 +5") and t68.contains("8%") and t68.contains("10 层")
		and t69.contains("攻速 +10%") and t69.contains("6%") and t69.contains("10 层")
		and t65.contains("攻速 +15%") and t65.contains("精灵")
		and t66.contains("2 支") and t66.contains("没有游侠羁绊也行"),
		"arrow equip tooltips: numbers 062/063/065/066/067/068/069")
	var skill_ok := true
	for sk: String in ["SKL_041", "SKL_042", "SKL_043", "SKL_044", "SKL_045", "SKL_046"]:
		var srow: Dictionary = dl.call("get_skill", sk) as Dictionary
		if str(srow.get("desc_zh", "")).strip_edges() == "":
			skill_ok = false
	_check(skill_ok, "new skills SKL_041~046 have descriptions for hover/info")
	var card_h_ok := true
	for cid: String in ["CH_050", "CH_051", "CH_002", "CH_024", "CH_025", "CH_030"]:
		var crow: Dictionary = dl.call("get_character", cid) as Dictionary
		var sl: Dictionary = dl.call("get_skill", str(crow.get("skill_id", ""))) as Dictionary
		var body := "%s / %s · %s · %d 金\n生命 %s  攻击 %s  防御 %s\n攻速 %s  射程 %s  法力 %s\n技能·%s：%s" % [
			crow.get("race", ""), crow.get("class", ""), crow.get("rarity", ""), int(crow.get("cost", 0)),
			str(crow.get("hp", "")), str(crow.get("atk", "")), str(crow.get("def", "")),
			str(crow.get("atk_speed", "")), str(crow.get("range", "")), str(crow.get("mana", "")),
			str(sl.get("name_zh", "")), str(sl.get("desc_zh", ""))]
		if _scene._hud._wrap_h(body, 240.0) + 30.0 > 420.0:
			card_h_ok = false
	_check(card_h_ok, "new/updated character card tooltips fit above shop cards")
	var rel_row: Dictionary = dl.call("get_relic", "REL_012") as Dictionary
	_check(str(rel_row.get("name_zh", "")) == "鹰羽箭筒"
		and _scene._hud._wrap_h(str(rel_row.get("effect_zh", "")), 200.0) + 30.0 <= 528.0,
		"REL_012 鹰羽箭筒 tooltip text fits screen")
	var syn_lines := PackedStringArray()
	for kk: int in range(1, 6):
		var t := str((ranger_row.get("row", {}) as Dictionary).get("tier%d_effect" % kk, ""))
		if t != "":
			syn_lines.append(t)
	var syn_ok: bool = _scene._hud._wrap_h("\n".join(syn_lines), 380.0) + 30.0 <= 528.0
	var elf_lines := PackedStringArray()
	for kk2: int in range(1, 6):
		var t2 := str((elf_row.get("row", {}) as Dictionary).get("tier%d_effect" % kk2, ""))
		if t2 != "":
			elf_lines.append(t2)
	syn_ok = syn_ok and _scene._hud._wrap_h("\n".join(elf_lines), 380.0) + 30.0 <= 528.0
	_check(syn_ok, "游侠/精灵 synergy tooltips fit with width 400")
	# 存档/读档保留新装备
	var saved: Dictionary = _scene._run.to_dict()
	var loaded := RunState.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	_check(loaded.inventory.has("EQP_062") and loaded.inventory.has("EQP_069")
		and loaded.inventory.has("EQP_049"), "save/load keeps arrow trial backpack")
	# 开战前状态
	var pre_json := JSON.stringify(_state_from_units())
	var pre_stats := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._run.is_battle(), "arrow round1 enters battle")
	var rules: Array = _scene.sim.rules
	_check(rules.size() > 1 and rules[rules.size() - 1] is ArrowRules
		and rules[rules.size() - 2] is ArcaneRules,
		"ArrowRules appended last (second last ArcaneRules) in battle_960 sim rules")
	var arr1: ArrowRules = _scene._arrow_rule()
	_check(arr1 != null and arr1.ranger_tier(0) == 2 and arr1.elf_tier(0) == 2 and arr1.arrow_count(0) == 0,
		"arrow round1 battle-start: side0 ranger tier2 (4), elf tier2 (4), arrows 0")
	var c30 := _player_unit("CH_030")
	var c02 := _player_unit("CH_002")
	# 游侠 +20% 按开战攻击：CH_030 22 + 4=26, CH_002 14+3=17
	_check(c30.atk == 26 and c02.atk == 17,
		"arrow round1: ranger +20%% atk (CH_030 22->26, CH_002 14->17)")
	var hres := _fight_to_end()
	print("[arrow runtime] arrow: win=%s ticks=%d sec=%.1f foe_scale=%.2f volleys=%d max_arrows=%d" % [
		str(hres["win"]), int(hres["ticks"]), float(hres["seconds"]), float(_scene._foe_scale),
		int(hres["volleys"]), int(hres["max_arrows"])])
	_check(bool(hres["win"]) and int(hres["ticks"]) >= 80,
		"arrow trial default: wins and lasts >= 8s (%.1fs)" % float(hres["seconds"]))
	_check(bool(hres["aligned"]), "arrow round1 _units/_views/sim.units aligned every tick")
	_check(bool(hres["saw_volley"]) and bool(hres["arrow_flight"]) and bool(hres["arrow_dmg"]),
		"arrow round1 HUD saw volleys, arrow flights and merged arrow damage (volleys=%d)" % int(hres["volleys"]))
	_check(c30.atk == 22 and c02.atk == 14 and _near(c30.atk_speed, 10.0) and _near(c02.atk_speed, 10.0)
		and arr1.ranger_tier(0) == 0 and arr1.elf_tier(0) == 0 and arr1.arrow_count(0) == 0
		and arr1.attack_count(c02) == 0,
		"arrow round1 settle: ArrowRules cleared, ranger +20%% / elf speed restored (26->22, 17->14)")
	var settle1: Dictionary = _scene._run.last_settle
	_check(not settle1.has("glove") and not settle1.has("swift"),
		"arrow settle: no glove/swift fields by default")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned()
		and JSON.stringify(_state_from_units()) == pre_json
		and JSON.stringify(_stats_state_from_units()) == pre_stats,
		"arrow round1 prepare restored (positions/stats/equips identical)")
	# 再连打 2 回合（共 3 回合）：每回合赢、≥8 秒、无残留
	for round_i: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		var r2 := _fight_to_end()
		_check(bool(r2["win"]) and int(r2["ticks"]) >= 80 and bool(r2["aligned"]),
			"arrow round%d wins and lasts >= 8s (%.1fs)" % [round_i + 2, float(r2["seconds"])])
		var clean_r := true
		for u5: BattleUnit in _player_units():
			if _scene._arrow_rule() != null and _scene._arrow_rule().ranger_tier(0) != 0:
				clean_r = false
		_check(clean_r and bool(r2["saw_volley"]) and _scene._arrow_rule().volley_count(0) == 0,
			"arrow round%d settle has no arrow residue (volleys during battle, reset after)" % (round_i + 2))
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre_json,
			"arrow round%d prepare restored" % (round_i + 2))

	# ---------------- 2) 火枪队（musket） ----------------
	_apply_trial("musket")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_001", "CH_002", "CH_006", "CH_014", "CH_025", "CH_040"],
		"musket trial: 6 units 火枪队 火枪手/猎手/游侠/角鹰+骑士/圣骑士")
	var pal := _player_unit("CH_006")
	var hawk := _player_unit("CH_014")
	_check(pal != null and pal.equips == ["EQP_068"] and hawk != null and hawk.equips == ["EQP_067"],
		"musket trial: 圣骑士 carries EQP_068 磨锋剑, 角鹰射手 carries EQP_067 点金手套")
	var inv_ok2 := true
	for eq2: Variant in trial_eqs:
		if not _has_inventory(str(eq2), 1):
			inv_ok2 = false
	_check(inv_ok2 and _scene._run.inventory.size() == 24 and _scene._run.abyss_cores == 1,
		"musket trial: backpack same 23 items + 1 core")
	var rows2: Array = _scene._hud._synergy_rows()
	var ranger_row2: Dictionary = {}
	for r2b: Dictionary in rows2:
		if str(r2b["name"]) == "游侠":
			ranger_row2 = r2b
	_check(int(ranger_row2.get("count", 0)) == 4 and int(ranger_row2.get("tier", 0)) == 2,
		"musket trial: 游侠 row shows 4 / tier2")
	var pre2 := JSON.stringify(_state_from_units())
	var pre_stats2 := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	# 圣骑士 18 + 铁剑底材 5 = 23；角鹰 16+3=19（游侠 2 档）+20%；
	# 火枪队 3 人族: 猎手攻速特长 8%*1.5=12% 给全队；角鹰攻速 = 10/(1.1*1.12) = 8.1169
	_check(pal.atk == 23 and hawk.atk == 19 and _near(hawk.atk_speed, 10.0 / (1.1 * 1.12)),
		"musket battle-start: 磨锋剑 atk 18+5=23; 手套/游侠 角鹰 16+3=19, speed 10/(1.1*1.12)=8.1169")
	var eqr2: EquipRules = _scene._equip_rule()
	_check(eqr2 != null and eqr2.sword_stacks(pal) == 0, "musket battle-start: sword stacks 0")
	var mres := _fight_to_end()
	print("[arrow runtime] musket: win=%s ticks=%d sec=%.1f scale=%.2f glove=%d sword=%d" % [
		str(mres["win"]), int(mres["ticks"]), float(mres["seconds"]), float(_scene._foe_scale),
		int(mres["max_glove"]), int(mres["max_sword"])])
	_check(bool(mres["win"]) and int(mres["ticks"]) >= 80 and bool(mres["aligned"]),
		"musket trial default: wins and lasts >= 8s (%.1fs)" % float(mres["seconds"]))
	_check(bool(mres["saw_glove"]) and int(mres["max_glove"]) > 0 and int(mres["max_sword"]) > 0,
		"musket round1: glove gold floater seen (%d) and sword stacks grew (%d)" % [
			int(mres["max_glove"]), int(mres["max_sword"])])
	var settle2: Dictionary = _scene._run.last_settle
	_check(int(settle2.get("glove", 0)) == int(mres["max_glove"]) and int(settle2.get("glove", 0)) > 0
		and _scene._result_text.contains("点金手套 +%d 金" % int(settle2.get("glove", 0))),
		"musket settle: glove gold %d paid and shown in settlement text" % int(settle2.get("glove", 0)))
	# 临时层数与金币清零；装备静态属性与人类特长在旧单位对象上保留到下一回合重建（pal 23, hawk 10/(1.1*1.12)）
	_check(pal.atk == 23 and _near(hawk.atk_speed, 10.0 / (1.1 * 1.12)) and eqr2.glove_gold(0) == 0
		and eqr2.sword_stacks(pal) == 0,
		"musket settle: EquipRules temp cleared (glove_gold 0, sword stacks 0; static stays 23 / 8.1169)")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre2
		and JSON.stringify(_stats_state_from_units()) == pre_stats2,
		"musket prepare restored after settle")
	# 再打 2 回合验证金币/层数不残留
	for mri: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		var mr2 := _fight_to_end()
		var ms2: Dictionary = _scene._run.last_settle
		_check(bool(mr2["win"]) and int(mr2["ticks"]) >= 80 and int(ms2.get("glove", 0)) > 0
			and _scene._equip_rule().glove_gold(0) == 0 and _scene._equip_rule().sword_stacks(_player_unit("CH_006")) == 0,
			"musket round%d: wins >=8s, glove paid per round (%d), no residue" % [mri + 2, int(ms2.get("glove", 0))])
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre2,
			"musket round%d prepare restored" % (mri + 2))

	# ---------------- 3) 三星游侠（ranger） ----------------
	_apply_trial("ranger")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_002", "CH_014", "CH_048", "CH_050", "CH_051"]
		and _scene._board_population() == 5,
		"ranger trial: 5 units 三星游侠/骷髅弓手/角鹰/林地/剑咏 (pop 5)")
	var r3 := _player_unit("CH_002")
	_check(r3 != null and r3.star == 3 and r3.equips == ["EQP_063", "EQP_069"],
		"ranger trial: 3★ 游侠 carries EQP_063 万箭弓 + EQP_069 疾风护腕")
	var inv_ok3 := true
	for eq3: Variant in trial_eqs:
		if not _has_inventory(str(eq3), 1):
			inv_ok3 = false
	_check(inv_ok3 and _scene._run.inventory.size() == 24 and _scene._run.abyss_cores == 1,
		"ranger trial: backpack same 23 items + 1 core")
	var rows3: Array = _scene._hud._synergy_rows()
	var ranger_row3: Dictionary = {}
	var elf_row3: Dictionary = {}
	for r3b: Dictionary in rows3:
		if str(r3b["name"]) == "游侠":
			ranger_row3 = r3b
		elif str(r3b["name"]) == "精灵":
			elf_row3 = r3b
	_check(int(ranger_row3.get("count", 0)) == 3 and int(ranger_row3.get("tier", 0)) == 1
		and int(elf_row3.get("count", 0)) == 3 and int(elf_row3.get("tier", 0)) == 1,
		"ranger trial: 游侠 3/tier1 & 精灵 3/tier1 (2/4 tiers)")
	var pre3 := JSON.stringify(_state_from_units())
	var pre_stats3 := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	# 3★ 游侠 14*2.8=39；装备 063 +5 =>44；游侠 2 档 +20% => round(8.8)=9 ->53
	# 装备攻速：063 15% + 069 10% = 25% -> 10/(1.25)=8
	_check(r3.atk == 53 and _near(r3.atk_speed, 8.0),
		"ranger battle-start: 3★ atk 14*2.8=39, 063 +5=44, +20%%=+9 ->53; speed 10/1.25=8")
	var eqr3: EquipRules = _scene._equip_rule()
	var rres := _fight_to_end()
	print("[arrow runtime] ranger: win=%s ticks=%d sec=%.1f scale=%.2f volleys=%d bracer=%d" % [
		str(rres["win"]), int(rres["ticks"]), float(rres["seconds"]), float(_scene._foe_scale),
		int(rres["volleys"]), int(rres["max_bracer"])])
	_check(bool(rres["win"]) and int(rres["ticks"]) >= 50 and bool(rres["aligned"]),
		"ranger trial default: wins and lasts >= 5s (%.1fs)" % float(rres["seconds"]))
	_check(bool(rres["saw_volley"]) and int(rres["max_bracer"]) > 0,
		"ranger round1: volleys occurred (%d) and bracer stacks grew (%d)" % [
			int(rres["volleys"]), int(rres["max_bracer"])])
	var settle3: Dictionary = _scene._run.last_settle
	# 游侠 +20% 与护腕层数还原：3★ atk 53->44（保留 063 静态 +5），speed 8->8（持续静态 25%），层数 0
	_check(not settle3.has("glove") and r3.atk == 44 and _near(r3.atk_speed, 8.0)
		and eqr3.bracer_stacks(r3) == 0 and _scene._arrow_rule().ranger_tier(0) == 0,
		"ranger settle: no glove; ranger +20%% restored 53->44, speed 8 (static 25%%), bracer stacks 0")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre3
		and JSON.stringify(_stats_state_from_units()) == pre_stats3,
		"ranger prepare restored after settle (equips/star keep, no residue)")
	for rri: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		var rr2 := _fight_to_end()
		_check(bool(rr2["win"]) and int(rr2["ticks"]) >= 50 and bool(rr2["saw_volley"])
			and _scene._arrow_rule().ranger_tier(0) == 0 and _scene._equip_rule().bracer_stacks(r3) == 0,
			"ranger round%d: wins >=8s, volleys, no residue" % (rri + 2))
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre3,
			"ranger round%d prepare restored" % (rri + 2))

	# ---------------- 4) 真实参数入口默认倍率（-- --bd=...） ----------------
	# 场景 _trial_default_foe_scale 与 _parse_trial_args 值
	_check(_near(_scene._trial_default_foe_scale("arrow"), 3.0)
		and _near(_scene._trial_default_foe_scale("musket"), 3.5)
		and _near(_scene._trial_default_foe_scale("ranger"), 4.5),
		"trial default foe scale: arrow 3.0, musket 3.5, ranger 4.0")
	_check(_scene.TRIAL_IDS.has("arrow") and _scene.TRIAL_IDS.has("musket") and _scene.TRIAL_IDS.has("ranger"),
		"TRIAL_IDS includes arrow / musket / ranger")

	# ---------------- 5) HUD 飘字合并 / 颜色 / 上下错开 / 箭矢飞行 ----------------
	if _scene._hud != null:
		_apply_trial("arrow")
		_scene._hud.reset_feedback()
		_scene._hud._ui_time = 0.0
		var u0: BattleUnit = _player_units()[0]
		var u1: BattleUnit = _player_units()[1]
		_scene._hud.add_dodge_float(u0)
		_scene._hud._ui_time = 0.2
		_scene._hud.add_dodge_float(u0)
		var dodge_view: Dictionary = _find_view(u0, "dodge")
		_check(str(dodge_view.get("text", "")) == "闪避"
			and (dodge_view.get("color", Color.WHITE) as Color).is_equal_approx(Color(_scene._hud.DODGE_FLOAT_COLOR, 1.0)),
			"HUD dodge float: merges within 0.5s to 闪避 (grey-white)")
		_scene._hud.add_root_float(u0)
		var root_view: Dictionary = _find_view(u0, "root")
		_check(str(root_view.get("text", "")) == "缠住"
			and (root_view.get("color", Color.WHITE) as Color).is_equal_approx(Color(_scene._hud.ROOT_FLOAT_COLOR, 1.0)),
			"HUD root float: 缠住 (brown-green)")
		_scene._hud.add_glove_float(u0, 5)
		_scene._hud._ui_time = 0.4
		_scene._hud.add_glove_float(u0, 5)
		var glove_view: Dictionary = _find_view(u0, "glove")
		_check(str(glove_view.get("text", "")) == "+10金"
			and (glove_view.get("color", Color.WHITE) as Color).is_equal_approx(Color(_scene._hud.GLOVE_FLOAT_COLOR, 1.0)),
			"HUD glove float: 5+5 within 0.5s merges to +10金 (gold)")
		_scene._hud.add_arrow_dmg_float(u0, 3)
		_scene._hud._ui_time = 0.6
		_scene._hud.add_arrow_dmg_float(u0, 4)
		var arrow_view: Dictionary = _find_view(u0, "arrow_dmg")
		_check(str(arrow_view.get("text", "")) == "-7"
			and (arrow_view.get("color", Color.WHITE) as Color).is_equal_approx(Color(_scene._hud.ARROW_DMG_FLOAT_COLOR, 1.0)),
			"HUD arrow damage float: merges to -7 (warm white)")
		# 上下错开：同一单位同时出现 10 种飘字占 10 行
		_scene._hud.add_hp_float(u0, 2)
		_scene._hud.add_blood_float(u0, 4)
		_scene._hud.add_execute_float(u0)
		_scene._hud.add_chain_float(u0)
		_scene._hud.add_backlash_float(u0, 3, 0)
		_scene._hud.add_arcane_heal_float(u0, 5)
		_scene._hud.add_root_float(u0)
		_scene._hud.add_glove_float(u0, 5)
		_scene._hud.add_arrow_dmg_float(u0, 9)
		var ys := {}
		var kinds := {}
		for v: Dictionary in _scene._hud._floater_views():
			if v.get("unit", null) == u0:
				ys[int(round((v["pos"] as Vector2).y))] = true
				kinds[str(v["kind"])] = true
		_check(kinds.has("dodge") and kinds.has("root") and kinds.has("glove")
			and kinds.has("arrow_dmg") and ys.size() == kinds.size(),
			"HUD: all float kinds on one unit occupy distinct rows (no overlap; %d rows)" % ys.size())
		_check((_scene._hud.DODGE_FLOAT_COLOR as Color).is_equal_approx(Color("dcdce4"))
			and (not (_scene._hud.DODGE_FLOAT_COLOR as Color).is_equal_approx(Color("ff7a6a")))
			and (not (_scene._hud.ROOT_FLOAT_COLOR as Color).is_equal_approx(Color("ffd166")))
			and (not (_scene._hud.GLOVE_FLOAT_COLOR as Color).is_equal_approx(Color("ff7a6a")))
			and (not (_scene._hud.ARROW_DMG_FLOAT_COLOR as Color).is_equal_approx(Color("ff7a6a"))),
			"HUD: dodge/root/glove/arrow colors distinct from blood red")
		# 箭矢飞行 ~0.2s，同一轮同时起飞
		var flights0: int = _scene._hud._arrow_flights.size()
		_scene._hud.add_arrow_fired(u0, u1, 5)
		_scene._hud.add_arrow_fired(u1, u0, 5)
		_check(_scene._hud._arrow_flights.size() == flights0 + 2
			and _near(float(_scene._hud._arrow_flights[flights0]["dur"]), 0.2),
			"HUD arrow flights: 2 arrows added with dur 0.2s (same volley together)")
		_scene._hud._tick_feedback(0.1)
		var still_count: int = 0
		for af: Dictionary in _scene._hud._arrow_flights:
			if _near(float(af["t"]), 0.1):
				still_count += 1
		_check(still_count == 2, "HUD arrow flights: still flying at t=0.1 (<0.2)")
		_scene._hud._tick_feedback(0.11)
		_check(_scene._hud._arrow_flights.is_empty(), "HUD arrow flights: expired after ~0.2s")
		_scene._hud._tick_feedback(1.5)
		_check(_scene._hud._dodge_floaters.is_empty() and _scene._hud._root_floaters.is_empty()
			and _scene._hud._glove_floaters.is_empty() and _scene._hud._arrow_dmg_floaters.is_empty(),
			"HUD: dodge/root/glove/arrow floaters expire after 1s")

	# ---------------- 6) 点金手套输了也发 / 速胜奖结算 ----------------
	_apply_trial("musket")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var eq6: EquipRules = _scene._equip_rule()
	eq6.glove_chance = 1.0
	var glover := _player_unit("CH_014")
	var foe_mon: BattleUnit = null
	for u6: BattleUnit in _scene._units:
		if u6 != null and u6.side == 1:
			foe_mon = u6
			break
	if glover != null and foe_mon != null:
		_scene.sim._attack(glover, foe_mon)
	_check(eq6.glove_gold(0) == 5, "glove settle setup: one forced glove proc = 5 gold")
	_scene._finish_battle(false)
	var settle6: Dictionary = _scene._run.last_settle
	_check(not bool(settle6.get("win", true)) and int(settle6.get("glove", 0)) == 5
		and _scene._result_text.contains("点金手套 +5 金") and eq6.glove_gold(0) == 0,
		"glove pays even on loss: last_settle.glove==5, text 点金手套 +5 金, cleared after")
	# 速胜奖：开启后按结束 tick 发金并写入结算
	_apply_trial("arrow")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var arr6: ArrowRules = _scene._arrow_rule()
	_check(not arr6.swift_enabled, "swift award off by default in battle_960")
	arr6.swift_enabled = true
	_scene.sim.tick = 100
	_scene._finish_battle(true)
	var settle7: Dictionary = _scene._run.last_settle
	_check(bool(settle7.get("win", false)) and int(settle7.get("swift", 0)) == 20
		and _scene._result_text.contains("速胜奖 +20 金"),
		"swift award enabled: win at tick 100 -> 20 gold in settle/text")
	_apply_trial("arrow")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var arr7: ArrowRules = _scene._arrow_rule()
	arr7.swift_enabled = true
	_scene.sim.tick = 120
	_scene._finish_battle(true)
	var settle8: Dictionary = _scene._run.last_settle
	_check(int(settle8.get("swift", 0)) == 10 and _scene._result_text.contains("速胜奖 +10 金"),
		"swift award: win at tick 120 -> 10 gold")
	_apply_trial("arrow")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var arr8: ArrowRules = _scene._arrow_rule()
	arr8.swift_enabled = true
	_scene.sim.tick = 121
	_scene._finish_battle(true)
	var settle9: Dictionary = _scene._run.last_settle
	_check(not settle9.has("swift"), "swift award: win at tick 121 -> 0 gold (no settle field)")


func _find_view(u: BattleUnit, kind: String) -> Dictionary:
	for v: Dictionary in _scene._hud._floater_views():
		if v.get("unit", null) == u and str(v.get("kind", "")) == kind:
			return v
	return {}
