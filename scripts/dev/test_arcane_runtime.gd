# -*- coding: utf-8 -*-
## 奥术超载试玩入口与界面运行时测试（真实 battle_960 场景）：三个入口默认倍率获胜且 ≥8 秒、
## 真实场景连打 3 回合加成不残留、过半线 / 飘字 / 悬停说明不溢出。
## godot --headless --path . -s res://scripts/dev/test_arcane_runtime.gd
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


func _is_mage(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "class", "法师", RuleData.table("characters"))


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
				"mana_regen": u.mana_regen,
			},
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", "")))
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
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", "")))
	return out


func _views_aligned() -> bool:
	return (_scene._units as Array).size() == (_scene._views as Array).size() \
		and (_scene.sim == null or (_scene.sim.units as Array).size() == (_scene._units as Array).size())


func _fight_to_end(track: bool = false) -> Dictionary:
	var guard := 0
	var align_ok := true
	var saw_chain := false
	var saw_backlash := false
	var saw_heal := false
	var saw_dim := false
	var cast_max := 0
	while _scene._run.is_battle() and _scene.sim != null and guard < 1500:
		_scene._on_tick()
		guard += 1
		if not _views_aligned():
			align_ok = false
		if _scene._run.is_battle():
			var arc_live: ArcaneRules = _scene._arcane_rule()
			if arc_live != null:
				cast_max = maxi(cast_max, arc_live.cast_count(0))
		if track:
			if not (_scene._hud._chain_floaters as Dictionary).is_empty():
				saw_chain = true
			if not (_scene._hud._backlash_floaters as Dictionary).is_empty():
				saw_backlash = true
			if not (_scene._hud._arcane_heal_floaters as Dictionary).is_empty():
				saw_heal = true
			for u: BattleUnit in _player_units():
				var st: Dictionary = _scene._arcane_bar_state(u)
				if bool(st.get("visible", false)) and not bool(st.get("bright", true)):
					saw_dim = true
	var settle: Dictionary = _scene._run.last_settle
	return {
		"win": bool(settle.get("win", false)), "ticks": int(_scene.sim.tick),
		"seconds": float(_scene.sim.tick) * float(_scene.TICK_SECONDS),
		"phase": int(_scene._run.phase), "aligned": align_ok, "casts": cast_max,
		"chain": saw_chain, "backlash": saw_backlash, "heal": saw_heal, "dim": saw_dim,
	}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("arcane runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	var dl: Node = root.get_node("DataLoader")
	var trial_eqs: Array = _scene.ARCANE_TRIAL_EQUIPS
	var basics: Array = _scene.BASIC_EQUIPS
	# ---------------- 1) 奥术洪流入口（弧光/洪流） ----------------
	_apply_trial("arcane")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "arcane trial: Lv7 / 999 gold")
	_check(_player_ids() == ["CH_001", "CH_007", "CH_020", "CH_047", "CH_048", "CH_049"],
		"arcane trial: 6 units 宗师/学徒/精灵法师/剑咏者/骑士/牧师")
	var no_eq := true
	for u: BattleUnit in _player_units():
		if not u.equips.is_empty():
			no_eq = false
	_check(no_eq, "arcane trial: 6 units carry no equipment")
	var inv_ok := true
	for eq: Variant in trial_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and _has_inventory("EQP_061", 1) and _scene._run.abyss_cores == 1
		and _scene._run.inventory.size() == 21 and _has_inventory(GearRules.PROTO_ID, 1),
		"arcane trial: backpack has 5 new equips + 汲魔宝珠 + 鹰眼护符 + 会心法典, basics x2, 1 proto, 1 core (21)")
	var ap := _player_unit("CH_047")
	var elf := _player_unit("CH_020")
	var arch := _player_unit("CH_049")
	_check(ap != null and elf != null and arch != null
		and ap.distance_to(elf) <= 1 and ap.distance_to(arch) <= 1,
		"arcane trial: 符文学徒 stands adjacent to 精灵法师 and 奥术宗师")
	_check(_scene._run.population_cap() == 10 and _scene._board_population() == 6,
		"arcane trial: Lv7 pop cap 10, board population 6")
	_check(_scene._shop_pool.size() == 52 and _scene._card_by_id.has("CH_047")
		and _scene._card_by_id.has("CH_048") and _scene._card_by_id.has("CH_049")
		and _scene._card_by_id.has("CH_050") and _scene._card_by_id.has("CH_051")
		and _scene._card_by_id.has("CH_052"),
		"shop pool has 52 chars incl CH_047~052")
	var rows: Array = _scene._hud._synergy_rows()
	var mage_row: Dictionary = {}
	var human_row: Dictionary = {}
	for r: Dictionary in rows:
		if str(r["name"]) == "法师":
			mage_row = r
		elif str(r["name"]) == "人族":
			human_row = r
	_check(not mage_row.is_empty() and int(mage_row["count"]) == 4 and int(mage_row["tier"]) == 2
		and str((mage_row.get("row", {}) as Dictionary).get("tier1_effect", "")).contains("每秒 +5 法力")
		and str((mage_row.get("row", {}) as Dictionary).get("tier2_effect", "")).contains("15%")
		and str((mage_row.get("row", {}) as Dictionary).get("tier3_effect", "")).contains("连放 2 次"),
		"arcane trial: 法师 row shows 4 / tier2 (2/4/6 tiers)")
	_check(not human_row.is_empty() and int(human_row["count"]) == 3 and int(human_row["tier"]) == 2,
		"arcane trial: 人族 row shows 3 / tier2")
	# 悬停说明：装备 / 技能 / 卡牌 / 羁绊 / 遗物 不溢出
	var tip_ok := true
	var tip_height_ok := true
	for eq_id: String in trial_eqs:
		var eq_row: Dictionary = dl.call("get_equipment", eq_id) as Dictionary
		var tip: String = _scene._equip_tooltip_text(eq_row)
		if tip.strip_edges() == "":
			tip_ok = false
		if _scene._hud._wrap_h(tip, 200.0) + 30.0 > 528.0:
			tip_height_ok = false
	_check(tip_ok and tip_height_ok, "all 8 arcane trial equipment tooltips produce text and fit height")
	var orb_tip: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_061") as Dictionary)
	var echo_tip: String = _scene._equip_tooltip_text(dl.call("get_equipment", "EQP_058") as Dictionary)
	_check(orb_tip.contains("每造成 6 点") and orb_tip.contains("30")
		and echo_tip.contains("连放 4 次") and echo_tip.contains("20 法力")
		and echo_tip.contains("技能伤害 +15%"),
		"tooltips: EQP_061 汲魔宝珠 6/30 text; EQP_058 无尽回响 4 chains/20 mana/+15%")
	var skill_ok := true
	for sk: String in ["SKL_037", "SKL_038", "SKL_039", "SKL_040"]:
		var srow: Dictionary = dl.call("get_skill", sk) as Dictionary
		if str(srow.get("desc_zh", "")).strip_edges() == "":
			skill_ok = false
	_check(skill_ok, "new skills SKL_037~040 have descriptions for hover/info")
	var card_h_ok := true
	for cid: String in ["CH_047", "CH_048", "CH_049"]:
		var crow: Dictionary = dl.call("get_character", cid) as Dictionary
		var sl: Dictionary = dl.call("get_skill", str(crow.get("skill_id", ""))) as Dictionary
		var body := "%s / %s · %s · %d 金\n生命 %s  攻击 %s  防御 %s\n攻速 %s  射程 %s  法力 %s\n技能·%s：%s" % [
			crow.get("race", ""), crow.get("class", ""), crow.get("rarity", ""), int(crow.get("cost", 0)),
			str(crow.get("hp", "")), str(crow.get("atk", "")), str(crow.get("def", "")),
			str(crow.get("atk_speed", "")), str(crow.get("range", "")), str(crow.get("mana", "")),
			str(sl.get("name_zh", "")), str(sl.get("desc_zh", ""))]
		if _scene._hud._wrap_h(body, 240.0) + 30.0 > 420.0:
			card_h_ok = false
	_check(card_h_ok, "new character card tooltips fit above the shop cards")
	var rel_row: Dictionary = dl.call("get_relic", "REL_011") as Dictionary
	var rel_wrap: float = _scene._hud._wrap_h(str(rel_row.get("effect_zh", "")), 200.0) + 30.0
	_check(str(rel_row.get("name_zh", "")) == "星辰沙漏" and rel_wrap <= 528.0,
		"REL_011 星辰沙漏 tooltip text fits screen")
	var mage_lines := PackedStringArray()
	for kk: int in range(1, 6):
		var t := str((mage_row.get("row", {}) as Dictionary).get("tier%d_effect" % kk, ""))
		if t != "":
			mage_lines.append(t)
	_check(_scene._hud._wrap_h("\n".join(mage_lines), 380.0) + 30.0 <= 528.0,
		"法师 synergy tooltip fits with width 400")
	# 存档/读档保留 5 件新装备与汲魔宝珠在背包
	var saved: Dictionary = _scene._run.to_dict()
	var loaded := RunState.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	_check(loaded.inventory.has("EQP_056") and loaded.inventory.has("EQP_061")
		and loaded.inventory.has("EQP_060"), "save/load keeps arcane trial backpack")
	# 开战前状态
	var pre_json := JSON.stringify(_state_from_units())
	var pre_stats := JSON.stringify(_stats_state_from_units())
	var pre_regen: Array = []
	for u2: BattleUnit in _player_units():
		pre_regen.append(u2.mana_regen)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._run.is_battle(), "arcane round1 enters battle")
	_check(_scene.sim.rules.size() > 2 and _scene.sim.rules[_scene.sim.rules.size() - 1] is ArrowRules
		and _scene.sim.rules[_scene.sim.rules.size() - 2] is ArcaneRules
		and _scene.sim.rules[_scene.sim.rules.size() - 3] is HuntRules,
		"ArrowRules appended last, ArcaneRules second last, HuntRules third last in battle_960 sim rules")
	var arc_r: ArcaneRules = _scene._arcane_rule()
	_check(arc_r != null and arc_r.mage_tier(0) == 2 and arc_r.mage_tier(1) == 0,
		"arcane round1 battle-start: side0 mage tier 2 (4 mages)")
	# 人类 3 档(3 人族 tier2) 给全队 +0.3 回蓝，奥术 2 档法师再 +0.5 -> 法师 0.8 / 非法师 0.3
	var regen_ok := true
	for u3: BattleUnit in _player_units():
		if _is_mage(u3):
			if not _near(u3.mana_regen, 0.8):
				regen_ok = false
		else:
			if not _near(u3.mana_regen, 0.3):
				regen_ok = false
	_check(regen_ok, "arcane round1: mage mana_regen 0.8 (human 0.3 + arcane 0.5), non-mage 0.3")
	# 过半线状态（双方都画由无 side 条件保证；这里验证我方能连放单位）
	var m_calc := _player_unit("CH_049")
	var st_full: Dictionary = _scene._arcane_bar_state(m_calc)
	_check(bool(st_full.get("visible", false)) and bool(st_full.get("bright", false))
		and not bool((_scene._arcane_bar_state(_player_unit("CH_001")) as Dictionary).get("visible", true)),
		"arcane round1: half line visible+bright on mage, hidden on non-chainable knight")
	m_calc.hp = m_calc.max_hp / 2
	var st_half: Dictionary = _scene._arcane_bar_state(m_calc)
	m_calc.hp = m_calc.max_hp
	_check(bool(st_half.get("visible", false)) and not bool(st_half.get("bright", true)),
		"arcane round1: half line dims at <= half hp")
	var hres := _fight_to_end(true)
	print("[arcane runtime] arcane: win=%s ticks=%d sec=%.1f foe_scale=%.2f casts=%d" % [
		str(hres["win"]), int(hres["ticks"]), float(hres["seconds"]), float(_scene._foe_scale),
		int(hres["casts"])])
	_check(bool(hres["win"]) and int(hres["ticks"]) >= 80,
		"arcane trial default: wins and lasts >= 8s (%.1fs)" % float(hres["seconds"]))
	_check(bool(hres["aligned"]), "arcane round1 _units/_views/sim.units aligned every tick")
	_check(bool(hres["chain"]) and bool(hres["backlash"]) and bool(hres["heal"]) and bool(hres["dim"])
		and int(hres["casts"]) > 0,
		"arcane round1 HUD saw chain/backlash/heal floaters, dim half-line, and casts > 0")
	_check(_near(_player_unit("CH_049").mana_regen, 0.3) and arc_r.cast_count(0) == 0
		and _near(arc_r.gear_bonus(_player_unit("CH_020")), 0.0),
		"arcane round1 settle: ArcaneRules cleared (counts/gear bonus reset), regen restored 0.8->0.3")
	# 结算后属性（Arcane 临时回蓝已还原；其他静态加成留到下一回合重建）
	var settle_regen_ok := true
	for u4: BattleUnit in _player_units():
		if _is_mage(u4) and not _near(u4.mana_regen, 0.3):
			settle_regen_ok = false
	_check(settle_regen_ok, "arcane round1 settle: mage mana_regen restored to 0.3 (no residue)")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned()
		and JSON.stringify(_state_from_units()) == pre_json
		and JSON.stringify(_stats_state_from_units()) == pre_stats,
		"arcane round1 prepare restored (positions/stats/equips identical)")
	# 再连打 2 回合（共 3 回合）：每回合赢、≥8 秒、无残留
	for round_i: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		var r2 := _fight_to_end(false)
		_check(bool(r2["win"]) and int(r2["ticks"]) >= 80 and bool(r2["aligned"]),
			"arcane round%d wins and lasts >= 8s (%.1fs)" % [round_i + 2, float(r2["seconds"])])
		var clean_r := true
		for u5: BattleUnit in _player_units():
			if _is_mage(u5) and not _near(u5.mana_regen, 0.3):
				clean_r = false
		_check(clean_r and int(r2["casts"]) > 0 and _scene._arcane_rule().cast_count(0) == 0,
			"arcane round%d settle has no arcane residue (casts>0 during battle, reset after)" % (round_i + 2))
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre_json,
			"arcane round%d prepare restored" % (round_i + 2))

	# ---------------- 2) 全面超载入口 ----------------
	_apply_trial("overload")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_003", "CH_020", "CH_026", "CH_047", "CH_048", "CH_049"],
		"overload trial: 6 mages 学徒/精灵法师/法师/剑咏者/恶魔巫师/宗师")
	var inv_ok2 := true
	for eq2: Variant in trial_eqs:
		if not _has_inventory(str(eq2), 1):
			inv_ok2 = false
	for b2: Variant in basics:
		if not _has_inventory(str(b2), 2):
			inv_ok2 = false
	_check(inv_ok2 and _scene._run.inventory.size() == 21 and _scene._run.abyss_cores == 1,
		"overload trial: backpack same 20 items + 1 core")
	var ap2 := _player_unit("CH_047")
	_check(ap2 != null and ap2.distance_to(_player_unit("CH_020")) <= 1
		and ap2.distance_to(_player_unit("CH_003")) <= 1,
		"overload trial: 学徒 adjacent to 精灵法师 and 法师")
	var rows2: Array = _scene._hud._synergy_rows()
	var mage_row2: Dictionary = {}
	for r2b: Dictionary in rows2:
		if str(r2b["name"]) == "法师":
			mage_row2 = r2b
	_check(int(mage_row2.get("count", 0)) == 6 and int(mage_row2.get("tier", 0)) == 3,
		"overload trial: 法师 row shows 6 / tier3")
	var pre2 := JSON.stringify(_state_from_units())
	var pre_stats2 := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var arc2: ArcaneRules = _scene._arcane_rule()
	_check(arc2.mage_tier(0) == 3 and _near(_player_unit("CH_049").mana_regen, 0.5),
		"overload battle-start: mage tier 3 (6 mages), mana_regen 0.5")
	var ores := _fight_to_end(true)
	print("[arcane runtime] overload: win=%s ticks=%d sec=%.1f foe_scale=%.2f casts=%d" % [
		str(ores["win"]), int(ores["ticks"]), float(ores["seconds"]), float(_scene._foe_scale),
		int(ores["casts"])])
	_check(bool(ores["win"]) and int(ores["ticks"]) >= 80 and bool(ores["aligned"]),
		"overload trial default: wins and lasts >= 8s (%.1fs)" % float(ores["seconds"]))
	_check(bool(ores["chain"]) and bool(ores["backlash"]) and bool(ores["heal"]) and int(ores["casts"]) > 0,
		"overload HUD saw chain/backlash/heal floaters; casts > 0")
	_check(_near(_player_unit("CH_049").mana_regen, 0.0) and arc2.cast_count(0) == 0,
		"overload settle: mage mana_regen restored 0.5 -> 0.0, cast_count reset")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre2
		and JSON.stringify(_stats_state_from_units()) == pre_stats2,
		"overload prepare restored after settle")

	# ---------------- 3) 三星精灵法师入口 ----------------
	_apply_trial("elfmage")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_001", "CH_003", "CH_020", "CH_047", "CH_048"]
		and _scene._board_population() == 5,
		"elfmage trial: 5 units 精灵法师/学徒/法师/剑咏者/骑士 (pop 5)")
	var elf3 := _player_unit("CH_020")
	_check(elf3 != null and elf3.star == 3 and elf3.equips.has("EQP_058") and elf3.equips.has("EQP_057"),
		"elfmage trial: 3★ 精灵法师 carries 无尽回响 EQP_058 + 秘银法袍 EQP_057")
	var inv_ok3 := true
	for eq3: Variant in trial_eqs:
		if not _has_inventory(str(eq3), 1):
			inv_ok3 = false
	for b3: Variant in basics:
		if not _has_inventory(str(b3), 2):
			inv_ok3 = false
	_check(inv_ok3 and _scene._run.inventory.size() == 21 and _scene._run.abyss_cores == 1,
		"elfmage trial: backpack same 20 items + 1 core")
	var elf3_ap := _player_unit("CH_047")
	_check(elf3_ap != null and elf3_ap.distance_to(elf3) <= 1 and elf3_ap.distance_to(_player_unit("CH_003")) <= 1,
		"elfmage trial: 学徒 adjacent to 3★ 精灵法师 and 法师")
	var pre3 := JSON.stringify(_state_from_units())
	var pre_stats3 := JSON.stringify(_stats_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var arc3: ArcaneRules = _scene._arcane_rule()
	# 3★ 精灵法师基础 110*2.8=308；装备 058/057 提供 +80 生命 +6 防御 +15% 技能；人族 2 档 +15 生命 +15% 技能
	var expected_hp := int(round(110.0 * Economy.star_hp_mult(3))) + 80 + 15
	_check(arc3.mage_tier(0) == 2 and elf3.max_hp == expected_hp
		and elf3.shield == int(round(float(expected_hp) * 0.30))
		and _near(elf3.skill_amp, 1.30),
		"elfmage battle-start: 3★ hp %d (+80 equips +15 human), robe shield 30%%=%d, skill_amp 1.30"
			% [expected_hp, int(round(float(expected_hp) * 0.30))])
	var eres := _fight_to_end(true)
	print("[arcane runtime] elfmage: win=%s ticks=%d sec=%.1f foe_scale=%.2f casts=%d" % [
		str(eres["win"]), int(eres["ticks"]), float(eres["seconds"]), float(_scene._foe_scale),
		int(eres["casts"])])
	_check(bool(eres["win"]) and int(eres["ticks"]) >= 70 and bool(eres["aligned"]),
		"elfmage trial default: wins and lasts >= 7s (%.1fs)" % float(eres["seconds"]))
	_check(bool(eres["chain"]) and bool(eres["backlash"]) and bool(eres["heal"]) and int(eres["casts"]) > 0,
		"elfmage HUD saw chain/backlash/heal floaters; casts > 0")
	_check(_near(elf3.mana_regen, 0.0) and arc3.cast_count(0) == 0,
		"elfmage settle: mage mana_regen restored 0.5 -> 0.0, cast_count reset")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and JSON.stringify(_state_from_units()) == pre3
		and JSON.stringify(_stats_state_from_units()) == pre_stats3,
		"elfmage prepare restored after settle (equips/star keep, no battle residue)")

	# ---------------- 4) HUD 飘字：合并 / 颜色 / 上下错开 ----------------
	if _scene._hud != null:
		_scene._hud.reset_feedback()
		_scene._hud._ui_time = 0.0
		var u0: BattleUnit = _player_units()[0]
		var u1: BattleUnit = _player_units()[1]
		_scene._hud.add_chain_float(u0)
		_scene._hud._ui_time = 0.2
		_scene._hud.add_chain_float(u0)
		var chain_view: Dictionary = _find_view(u0, "chain")
		_check(str(chain_view.get("text", "")) == "连放×2"
			and (chain_view.get("color", Color.WHITE) as Color).is_equal_approx(
				Color(_scene._hud.CHAIN_FLOAT_COLOR, 1.0)),
			"HUD chain float merges within 0.5s to 连放×2 (ice blue)")
		_scene._hud.add_backlash_float(u0, 7, 0)
		_scene._hud.add_backlash_float(u1, 0, 12)
		var bl_view: Dictionary = _find_view(u0, "backlash")
		var sh_view: Dictionary = _find_view(u1, "backlash")
		_check(str(bl_view.get("text", "")) == "-7"
			and (bl_view.get("color", Color.WHITE) as Color).is_equal_approx(
				Color(_scene._hud.BACKLASH_FLOAT_COLOR, 1.0))
			and str(sh_view.get("text", "")) == "-12"
			and (sh_view.get("color", Color.WHITE) as Color).is_equal_approx(
				Color(_scene._hud.SHIELDED_FLOAT_COLOR, 1.0))
			and not (bl_view.get("color", Color.WHITE) as Color).is_equal_approx(
				Color(_scene._hud.BLOOD_FLOAT_COLOR, 1.0)),
			"HUD backlash float: orange -7; fully shielded grey-white -12 (distinct from blood red)")
		_scene._hud.add_arcane_heal_float(u0, 5)
		_scene._hud._ui_time = 0.4
		_scene._hud.add_arcane_heal_float(u0, 3)
		var heal_view: Dictionary = _find_view(u0, "arcane_heal")
		_check(str(heal_view.get("text", "")) == "+8"
			and (heal_view.get("color", Color.WHITE) as Color).is_equal_approx(
				Color(_scene._hud.ARCANE_HEAL_FLOAT_COLOR, 1.0)),
			"HUD 4-tier heal float merges to +8 (teal)")
		# 同一单位同时出现多种飘字：上下错开不重叠
		_scene._hud.add_hp_float(u0, 2)
		_scene._hud.add_blood_float(u0, 4)
		_scene._hud.add_execute_float(u0)
		var ys := {}
		var kinds := {}
		for v: Dictionary in _scene._hud._floater_views():
			if v.get("unit", null) == u0:
				ys[int(round((v["pos"] as Vector2).y))] = true
				kinds[str(v["kind"])] = true
		_check(kinds.has("chain") and kinds.has("backlash") and kinds.has("arcane_heal")
			and kinds.has("hp") and kinds.has("blood") and kinds.has("exec")
			and ys.size() == 6,
			"HUD: 6 simultaneous float kinds on one unit occupy distinct rows (no overlap)")
		_scene._hud._tick_feedback(1.5)
		_check(_scene._hud._chain_floaters.is_empty() and _scene._hud._backlash_floaters.is_empty()
			and _scene._hud._arcane_heal_floaters.is_empty(),
			"HUD: chain/backlash/arcane heal floaters expire after 1s")

	# ---------------- 5) 高危附加费结算发金（默认关闭；仅打开后结算生效） ----------------
	_apply_trial("arcane")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var arc4: ArcaneRules = _scene._arcane_rule()
	_check(arc4.surcharge_gold(0) == 0, "surcharge off by default in battle_960")
	arc4.surcharge_enabled = true
	var victim := _player_unit("CH_049")
	_scene.sim.apply_backlash(victim, 40)
	_check(arc4.surcharge_gold(0) == 10, "surcharge enabled: 40 hp loss -> 10 gold")
	_scene._finish_battle(false)
	var settle4: Dictionary = _scene._run.last_settle
	_check(int(settle4.get("surcharge", 0)) == 10,
		"surcharge paid at settle (last_settle.surcharge == 10)")


func _find_view(u: BattleUnit, kind: String) -> Dictionary:
	for v: Dictionary in _scene._hud._floater_views():
		if v.get("unit", null) == u and str(v.get("kind", "")) == kind:
			return v
	return {}
