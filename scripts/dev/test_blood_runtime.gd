# -*- coding: utf-8 -*-
## C3 血契试玩入口与界面运行时测试（真实 battle_960 场景）。
## godot --headless --path . -s res://scripts/dev/test_blood_runtime.gd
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


func _apply_trial(bd: String) -> void:
	_scene._trial_bd = bd
	_scene._foe_scale = float(_scene._trial_default_foe_scale(bd))
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()


func _player_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0:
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
		if u != null and u.side == 0 and u.id == id:
			return u
	return null


func _has_inventory(eqp_id: String, copies: int) -> bool:
	return _scene._run.inventory.count(eqp_id) == copies


func _fight_to_end() -> Dictionary:
	var guard := 0
	while _scene._run.is_battle() and _scene.sim != null and guard < 600:
		_scene._on_tick()
		guard += 1
	var settle: Dictionary = _scene._run.last_settle
	return {
		"win": bool(settle.get("win", false)),
		"ticks": int(_scene.sim.tick),
		"seconds": float(_scene.sim.tick) * float(_scene.TICK_SECONDS),
		"phase": int(_scene._run.phase),
	}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("blood runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	var blood_eqs: Array = _scene.BLOOD_TRIAL_EQUIPS
	var basics: Array = _scene.BASIC_EQUIPS
	# 1) 诅咒蔓延入口
	_apply_trial("curse")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "curse trial: Lv7 / 999 gold")
	_check(_player_ids() == ["CH_001", "CH_006", "CH_007", "CH_008", "CH_016", "CH_033"],
		"curse trial: 6 units 恶魔术士/暗精灵咒师/深渊术士/骑士/圣骑士/牧师")
	var inv_ok := true
	for eq: Variant in blood_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and _scene._run.abyss_cores == 1,
		"curse trial: backpack has all 8 blood equips once, basics x2 each, 1 core")
	var rows: Array = _scene._hud._synergy_rows()
	var demon_text := ""
	var warlock_text := ""
	for r: Dictionary in rows:
		if str(r["name"]) == "恶魔":
			demon_text = str((r["row"] as Dictionary).get("tier1_effect", ""))
		elif str(r["name"]) == "术士":
			warlock_text = str((r["row"] as Dictionary).get("tier1_effect", "")) + "|" \
				+ str((r["row"] as Dictionary).get("tier2_effect", ""))
	_check(demon_text.contains("技能伤害 +60%") and demon_text.contains("层数 +60%"),
		"curse trial: 恶魔 tooltip uses +60% skill / +60% curse-layer text")
	_check(warlock_text.contains("每次命中附 2 层诅咒") and warlock_text.contains("一半"),
		"curse trial: 术士 tooltip uses 2-layer hit / half-transfer text")
	# HUD 飘字：+N 与献血 -N 各自合并、同时出现上下错开；诅咒层数查询
	if _scene._hud != null:
		_scene._hud.reset_feedback()
		_scene._hud._ui_time = 0.0
		var u0: BattleUnit = _player_units()[0]
		_scene._hud.add_hp_float(u0, 2)
		_scene._hud._ui_time = 0.4
		_scene._hud.add_hp_float(u0, 4)
		_scene._hud.add_blood_float(u0, 7)
		_scene._hud._ui_time = 0.8
		_scene._hud.add_blood_float(u0, 3)
		_check(int((_scene._hud._hp_floaters.get(u0, {}) as Dictionary).get("amount", 0)) == 6
			and int((_scene._hud._blood_floaters.get(u0, {}) as Dictionary).get("amount", 0)) == 10,
			"HUD: +N and -N each merge within 0.5s (6 / 10)")
		var views: Array = _scene._hud._floater_views()
		var hp_pos := Vector2.INF
		var blood_pos := Vector2.INF
		var texts_ok := true
		for v: Dictionary in views:
			if str(v.get("kind", "")) == "hp":
				hp_pos = v["pos"]
				if str(v.get("text", "")) != "+6":
					texts_ok = false
			elif str(v.get("kind", "")) == "blood":
				blood_pos = v["pos"]
				if str(v.get("text", "")) != "-10":
					texts_ok = false
		_check(texts_ok and hp_pos != Vector2.INF and blood_pos != Vector2.INF
			and blood_pos.y < hp_pos.y,
			"HUD: +6 / -10 vertically offset when shown together")
		_scene._hud._tick_feedback(0.5)
		# 0.8 + 0.5 = 1.3s since first start -> hp start 0.4 (still?), blood start 0.8; advance to clear all
		_scene._hud._tick_feedback(1.0)
		_check(_scene._hud._hp_floaters.is_empty() and _scene._hud._blood_floaters.is_empty(),
			"HUD: both float types expire after 1s")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var cres := _fight_to_end()
	print("[blood runtime] curse trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f" % [
		str(cres["win"]), int(cres["ticks"]), float(cres["seconds"]), float(_scene._foe_scale)])
	_check(bool(cres["win"]) and int(cres["ticks"]) >= 80,
		"curse trial default: wins and lasts >= 8s (%.1fs)" % float(cres["seconds"]))
	# 诅咒层数查询（重新开一场，不干预默认胜负）
	_apply_trial("curse")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var curse_rule: CurseRules = _scene._curse_rule()
	var enemy_unit: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 1 and u.is_alive():
			enemy_unit = u
			break
	if curse_rule != null and enemy_unit != null:
		curse_rule._add_curse(_scene.sim, enemy_unit, 5, _player_units()[0])
		_check(_scene._curse_stacks(enemy_unit) == 5, "curse runtime query: _curse_stacks returns 5")
	_scene._finish_battle(false)
	# 2) 血咒合流入口
	_apply_trial("blood")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "blood trial: Lv7 / 999 gold")
	_check(_player_ids() == ["CH_001", "CH_008", "CH_016", "CH_032", "CH_033", "CH_041"],
		"blood trial: 6 units 血咒合流 lineup")
	var pyra := _player_unit("CH_032")
	_check(pyra != null and pyra.equips.has("EQP_030"),
		"blood trial: 焰狱法师 starts with 血咒契约")
	inv_ok = true
	for eq: Variant in blood_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and _scene._run.abyss_cores == 1,
		"blood trial: backpack has all 8 blood equips once, basics x2 each, 1 core")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var bres := _fight_to_end()
	print("[blood runtime] blood trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f" % [
		str(bres["win"]), int(bres["ticks"]), float(bres["seconds"]), float(_scene._foe_scale)])
	_check(bool(bres["win"]) and int(bres["ticks"]) >= 80,
		"blood trial default: wins and lasts >= 8s (%.1fs)" % float(bres["seconds"]))
