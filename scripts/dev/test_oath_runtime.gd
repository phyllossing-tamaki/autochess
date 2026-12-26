# -*- coding: utf-8 -*-
## B/D3 运行时接线：三个试玩入口、誓言条条件、叠生命 +N 合并与事件。
## godot --headless --path . -s res://scripts/dev/test_oath_runtime.gd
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
	_scene._foe_scale = float(_scene.DEFAULT_UNDEAD_FOE_SCALE)
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()


func _player_unit(id: String) -> BattleUnit:
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0 and u.id == id:
			return u
	return null


func _player_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0:
			out.append(u)
	return out


func _has_line(lines: Array, text: String) -> bool:
	for l: Variant in lines:
		if str(l) == text:
			return true
	return false


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("oath runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	# 1) 不倒巨人入口
	_apply_trial("oath")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "oath trial: Lv7 / 999 gold")
	_check(_player_units().size() == 6, "oath trial: 6 units on board")
	var bear := _player_unit("CH_029")
	var orc := _player_unit("CH_019")
	var pal := _player_unit("CH_006")
	_check(bear != null and bear.equips.has("EQP_040") and bear.equips.has("EQP_025"),
		"oath trial: bear starts with 守卫转 + 常青盾")
	_check(orc != null and orc.equips.has("EQP_024") and orc.equips.has("EQP_019"),
		"oath trial: orc shieldguard starts with 圣杯 + 承誓盾")
	_check(pal != null and pal.equips.has("EQP_039"), "oath trial: paladin starts with 巨像之心")
	var tooltip: Array = _scene._human_talent_tooltip_lines()
	_check(_has_line(tooltip, "当前生效（4 人族）"), "oath trial: human tooltip header 4 humans")
	_check(_has_line(tooltip, "骑士：最大生命 +22"), "oath tooltip: knight hp 15x1.5 floor 22")
	_check(_has_line(tooltip, "圣骑士：护甲 +2"), "oath tooltip: paladin def 1.5x1.5 floor 2")
	_check(_has_line(tooltip, "牧师：每秒法力 +3"), "oath tooltip: priest mana regen 2x1.5=3")
	_check(_has_line(tooltip, "圣光主教：每秒回复最大生命 1.5%"), "oath tooltip: bishop hp regen 1.5%")
	# 神话锻造候选：4 守卫时守誓王冠出现
	_check(_scene._player_guard_count() == 4, "oath trial: own guard trait count 4")
	_scene._open_forge("EQP_038")
	var oath_ids: Array = []
	for er: Dictionary in _scene._forge_entries():
		oath_ids.append(str(er.get("id", "")))
	_check(oath_ids.has("EQP_044"), "oath trial forge (4 guards): EQP_044 守誓王冠 appears")
	_scene._close_forge()
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var oath_rule: OathRules = _scene._oath_rule()
	_check(oath_rule != null and oath_rule.guard_tier(0) == 2, "oath trial battle: 4 guards tier active")
	# 承誓盾：开战按全部开战加成后的最大生命给 20% 护盾（兽人盾卫 1 件）
	_check(orc != null and orc.shield == int(round(float(orc.max_hp) * 0.2)),
		"oath trial: EQP_019 grants 20% max hp shield after battle-start bonuses")
	_check(bool(_scene._oath_bar_state(bear).get("visible", false))
		and bool(_scene._oath_bar_state(pal).get("visible", false)),
		"oath bar visible for tier-4 guards in battle")
	# 叠生命事件 → 飘字；0.5 秒内同名单位合并
	_scene._hud.reset_feedback()
	_scene._hud._ui_time = 0.0
	_scene._hud.add_hp_float(bear, 2)
	_scene._hud._ui_time = 0.4
	_scene._hud.add_hp_float(bear, 4)
	var merged: Dictionary = _scene._hud._hp_floaters.get(bear, {})
	_check(int(merged.get("amount", 0)) == 6, "stack +N floats merge within 0.5s (2+4=6)")
	_scene._hud._ui_time = 1.1
	_scene._hud.add_hp_float(bear, 2)
	var fresh: Dictionary = _scene._hud._hp_floaters.get(bear, {})
	_check(int(fresh.get("amount", 0)) == 2, "stack +N after 0.5s starts a new number")
	_scene._hud.reset_feedback()
	var before_max := bear.max_hp
	_scene.sim.gain_max_hp(bear, 30)
	_check(bear.max_hp == before_max + 30 and int((_scene._hud._hp_floaters.get(bear, {}) as Dictionary).get("amount", 0)) == 30,
		"gain_max_hp emits on_max_hp_gain and HUD shows +30")
	_scene._hud.reset_feedback()
	_scene.sim._resolve_cast(orc)
	_check(orc.perm_hp == 2 and int((_scene._hud._hp_floaters.get(orc, {}) as Dictionary).get("amount", 0)) == 2,
		"warcry emits +2 perm hp float")
	# 满门槛反击反馈：闪白计时
	_scene._hud.reset_feedback()
	_scene._hud._tick_feedback(0.0)
	var line := oath_rule.oath_line_for(pal)
	var enemy: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 1 and u.is_alive():
			enemy = u
			break
	_scene.sim.deal_damage(enemy, pal, line * 2)
	_scene._hud._tick_feedback(0.016)
	_check(oath_rule.counter_count(pal) == 1 and not _scene._hud._oath_flash_until.is_empty(),
		"full oath counter triggers white-flash feedback")
	_scene._finish_battle(true)

	# 2) 人族联军入口
	_apply_trial("human")
	_check(_scene._run.level == 7 and _scene._run.gold == 999, "human trial: Lv7 / 999 gold")
	_check(_player_units().size() == 6, "human trial: 6 units on board")
	var dl: Node = root.get_node("DataLoader")
	var chars: Array = dl.call("table", "characters") as Array
	var counts := SynergyCalculator.count_traits(_player_units(), chars, _scene._run.relics)
	_check(int((counts["race"] as Dictionary).get("人族", {}).get("count", 0)) == 6,
		"human trial: 6 humans on board")
	var h_tip: Array = _scene._human_talent_tooltip_lines()
	_check(_has_line(h_tip, "当前生效（6 人族）"), "human trial: tooltip header 6 humans")
	_check(_has_line(h_tip, "骑士：最大生命 +30（非人族 +22）"),
		"human tooltip: knight +30 human / +22 non-human")
	_check(_has_line(h_tip, "圣骑士：护甲 +3（非人族 +2）"),
		"human tooltip: paladin def +3 / +2")
	_check(_has_line(h_tip, "法师：技能伤害 +30%（非人族 +22.5%）"),
		"human tooltip: mage skill amp +30% / +22.5%")
	_check(_has_line(h_tip, "猎手：攻速 +16%（非人族 +12%）"),
		"human tooltip: hunter speed +16% / +12%")
	# 恰好 2 名守卫（边界 >=2）：守誓王冠仍出现在候选里；战斗内仍无 4 守卫王冠效果
	_check(_scene._player_guard_count() == 2, "human trial: own guard trait count 2")
	_scene._open_forge("EQP_038")
	var human_ids: Array = []
	for er: Dictionary in _scene._forge_entries():
		human_ids.append(str(er.get("id", "")))
	_check(human_ids.has("EQP_044"), "human trial forge (exactly 2 guards): EQP_044 appears")
	_scene._close_forge()
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._oath_rule().guard_tier(0) == 1
		and not bool(_scene._oath_bar_state(_player_unit("CH_001")).get("visible", false)),
		"human trial: 2 guards no tier-4 oath bar")
	_scene._finish_battle(true)

	# 3) reroll 入口
	_apply_trial("reroll")
	_check(_scene._run.level == 2 and _scene._run.gold == 300, "reroll trial: Lv2 / 300 gold")
	_check(_scene._run.population_cap() == 5, "reroll trial: Lv2 population cap 5")
	var reroll_units := _player_units()
	var orc_count := 0
	var reroll_ok := true
	for u: BattleUnit in reroll_units:
		if u.id == "CH_019" and u.star == 2:
			orc_count += 1
		else:
			reroll_ok = false
	_check(reroll_units.size() == 2 and orc_count == 2 and reroll_ok,
		"reroll trial: two 2-star CH_019 shieldguards on board")
	var snap_ok := (_scene._player_board as Array).size() == 2
	for snap: Variant in _scene._player_board:
		if not (snap is Dictionary):
			snap_ok = false
			continue
		var sd: Dictionary = snap
		var st: Dictionary = sd.get("stats", {}) as Dictionary
		if str(sd.get("id", "")) != "CH_019" or int(sd.get("star", 0)) != 2 \
				or int(st.get("hp", 0)) != 243 or int(st.get("atk", 0)) != 31:
			snap_ok = false
	_check(snap_ok, "reroll snapshots: two CH_019 2-star (hp 243, atk 31)")
	_check(_scene._human_talent_tooltip_lines().is_empty(), "reroll trial: no human talents")
	# 同名 2 张 2 星盾卫只算 1 名不同守卫（<2）：神话候选隐藏守誓王冠，仍显示其他神话
	_check(_scene._player_guard_count() == 1, "reroll trial: two same-id guards count as 1 guard trait")
	_scene._open_forge("EQP_038")
	var reroll_ids: Array = []
	for er: Dictionary in _scene._forge_entries():
		reroll_ids.append(str(er.get("id", "")))
	_check(not reroll_ids.has("EQP_044") and reroll_ids.has("EQP_041") and reroll_ids.has("EQP_045"),
		"reroll forge (1 guard): EQP_044 hidden, other mythics stay")
	_scene._close_forge()
	# 没有别的候选时（只剩 EQP_044 且守卫不足 2）正常返回空数组，不卡死
	var only_crown: Array = [{"id": "EQP_044", "rarity": "神话"}]
	_check(_scene._mythic_forge_candidates(only_crown, 1).is_empty()
		and _scene._mythic_forge_candidates(only_crown, 2).size() == 1,
		"mythic forge candidate filter: empty list when only hidden crown; shows at 2 guards")
