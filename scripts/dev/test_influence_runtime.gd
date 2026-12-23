# -*- coding: utf-8 -*-
## 战斗运行时接线测试：准备阶段光环预览、开战应用光环+最小羁绊、死亡移除、结算还原与快照不污染。
## godot --headless --path . -s res://scripts/dev/test_influence_runtime.gd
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
	_scene.pause_sim = true
	root.add_child(_scene)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false

	var knight: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.id == "CH_001" and u.side == 0:
			knight = u
			break
	_check(knight != null, "initial knight exists")
	if knight == null:
		print("influence runtime: %d passed, %d failed" % [_pass, _fail])
		quit(1)
		return true

	var dl: Node = root.get_node_or_null("DataLoader")
	_check(dl != null, "DataLoader autoload available")
	if dl == null:
		print("influence runtime: %d passed, %d failed" % [_pass, _fail])
		quit(1)
		return true
	var row_k: Dictionary = dl.call("get_character", "CH_001") as Dictionary
	var row_r: Dictionary = dl.call("get_character", "CH_002") as Dictionary
	var row_m: Dictionary = dl.call("get_character", "CH_003") as Dictionary
	var eff_k: Dictionary = dl.call("get_effect", str(row_k.get("aura_effect_id", ""))) as Dictionary
	var eff_r: Dictionary = dl.call("get_effect", str(row_r.get("aura_effect_id", ""))) as Dictionary
	var eff_m: Dictionary = dl.call("get_effect", str(row_m.get("aura_effect_id", ""))) as Dictionary
	_check(not eff_k.is_empty() and not eff_r.is_empty() and not eff_m.is_empty(),
		"first-batch aura effects found in data")

	# 加一个相邻友军：游侠在骑士下方 (1,2)，同时游侠同列光环影响骑士 (1,1)
	var ranger: BattleUnit = _scene._add_char("CH_002", "ranger", 1, 2, {})
	_check(ranger != null, "ranger spawned next to knight")
	if ranger == null:
		print("influence runtime: %d passed, %d failed" % [_pass, _fail])
		quit(1)
		return true
	var base_def_r := int(ranger.defense)
	var base_amp_k := float(knight.amp_mult)
	_check(absf(base_amp_k - 1.0) < 0.0001 and base_def_r == int(ranger.defense),
		"prepare phase has no battle modifiers")

	# 悬停预览：骑士高亮四邻并覆盖 1 名友军（游侠）；说明条含形状与人数
	_scene._board_view.hover_cell = Vector2i(1, 1)
	var state: Dictionary = _scene._aura_preview_now()
	_check(not state.is_empty(), "hover knight shows aura preview")
	var line: String = _scene._aura_preview_line(state) if not state.is_empty() else ""
	_check(line.contains("格位光环") and line.contains("四邻") and line.contains("覆盖 1 名友军"),
		"preview line shows shape + 1 ally: " + line)
	var pv: Dictionary = state.get("preview", {})
	_check((pv.get("cells", []) as Array).has(Vector2i(1, 2)), "preview highlights neighbor cell")
	_check((pv.get("targets", []) as Array).has(ranger), "preview target contains ranger")
	_check(str(_scene._aura_text_for(knight)).contains("四邻"), "right-panel aura text for knight")

	# 悬停游侠：同列相邻命中骑士
	_scene._board_view.hover_cell = Vector2i(1, 2)
	var state_r: Dictionary = _scene._aura_preview_now()
	_check(not state_r.is_empty(), "hover ranger shows aura preview")
	var pv_r: Dictionary = state_r.get("preview", {})
	_check((pv_r.get("targets", []) as Array).has(knight), "ranger col aura preview covers knight")
	# 拖动落点预览：用拖拽状态模拟从商店拖 CH_002 到 (0,1)
	var original_hover := Vector2i(0, 1)
	_scene._drag.begin(DragController.Source.SHOP, 0, null, Vector2.ZERO)
	_scene._drag.active = true
	_scene.debug_drag_pos = Vector2(224.0 + 32.0, 121.0 + 64.0 + 32.0)
	var drag_state: Dictionary = _scene._aura_preview_now()
	# 商店第 0 张卡可能是任意角色；无光环时为空，这里只校验拖动落点预览逻辑不报错
	if not drag_state.is_empty():
		var drag_line: String = _scene._aura_preview_line(drag_state)
		_check(drag_line.begins_with("落点预览"), "drag preview shows drop-preview prefix")
	else:
		_check(true, "shop card 0 has no aura (drag preview empty, no error)")
	_scene._drag.reset()
	_scene.debug_drag_pos = Vector2.ZERO
	_scene._board_view.hover_cell = original_hover

	# 开战：骑士四邻给游侠 +def；游侠同列相邻给骑士 +amp%
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var def_bonus_k := int(float(eff_k.get("value", 0)))
	var amp_bonus_r := float(eff_r.get("value", 0)) / 100.0
	_check(ranger.defense == base_def_r + def_bonus_k, "knight adj4 aura adds def to ranger")
	_check(knight.defense == int(row_k.get("def", 0)), "knight not buffed by own aura (include_self false)")
	_check(absf(knight.amp_mult - (1.0 + amp_bonus_r)) < 0.0001, "ranger col aura adds amp to knight")
	_check(_scene._auras.has_aura(knight) and _scene._auras.has_aura(ranger), "both aura sources active")

	# 布阵锁定：战斗中移动来源/目标不改变已生效光环
	knight.x = 5
	knight.y = 0
	ranger.x = 6
	ranger.y = 3
	_check(ranger.defense == base_def_r + def_bonus_k, "movement keeps locked aura target/buff")
	_check(absf(knight.amp_mult - (1.0 + amp_bonus_r)) < 0.0001, "movement keeps locked buff on moved source")
	knight.x = 1
	knight.y = 1
	ranger.x = 1
	ranger.y = 2

	# 来源死亡事件：骑士死亡 -> 游侠失去骑士光环，游侠给骑士的光环仍在
	knight.hp = 0
	knight.state = BattleUnit.State.DEAD
	_scene._on_sim_event("on_death", {"units": _scene._units, "owner": knight, "target": knight})
	_check(not _scene._auras.has_aura(knight), "dead source removed from aura runtime")
	_check(ranger.defense == base_def_r, "ranger loses dead knight's aura")
	_check(absf(knight.amp_mult - (1.0 + amp_bonus_r)) < 0.0001, "surviving aura remains on target")

	# 结算：先还原效果再存快照（避免光环加成写进跨回合快照）
	_scene._finish_battle(true)
	_check(_scene._run.phase == RunState.Phase.SETTLE, "battle enters settle")
	_check(absf(knight.amp_mult - 1.0) < 0.0001, "battle end restores amp")
	_check(ranger.defense == base_def_r, "battle end keeps base def")
	var snap_ok := true
	for snap: Variant in _scene._player_board:
		if snap is Dictionary and String((snap as Dictionary).get("id", "")) == "CH_002":
			var stats: Dictionary = (snap as Dictionary).get("stats", {}) as Dictionary
			if int(stats.get("def", -1)) != base_def_r:
				snap_ok = false
	_check(snap_ok, "snapshot does not bake aura bonus into stats")

	# 下一回合：重建满血单位，加入法师 (0,2) 形成 2 人类羁绊 + 法师直线光环
	_scene._continue_after_settle()
	_check(_scene._run.phase == RunState.Phase.PREPARE, "continue returns to prepare")
	var knight2: BattleUnit = null
	var ranger2: BattleUnit = null
	for u: BattleUnit in _scene._units:
		if u.id == "CH_001" and u.side == 0:
			knight2 = u
		elif u.id == "CH_002" and u.side == 0:
			ranger2 = u
	_check(knight2 != null and ranger2 != null, "units restored from snapshot")
	if knight2 == null or ranger2 == null:
		print("influence runtime: %d passed, %d failed" % [_pass, _fail])
		quit(1)
		return true
	var mage: BattleUnit = _scene._add_char("CH_003", "mage", 0, 2, {})
	_check(mage != null, "mage spawned for 2-human synergy")
	if mage == null:
		print("influence runtime: %d passed, %d failed" % [_pass, _fail])
		quit(1)
		return true
	var atk_k0 := int(knight2.atk)
	var atk_r0 := int(ranger2.atk)
	var atk_m0 := int(mage.atk)
	var syn_atk := int(float((dl.call("get_effect", "EFF_SYN_HUMAN_2") as Dictionary).get("value", 0)))
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(mage.atk == atk_m0 + syn_atk, "2-human synergy adds atk to mage")
	_check(knight2.atk == atk_k0 + syn_atk, "2-human synergy adds atk to knight")
	_check(ranger2.atk == atk_r0 + syn_atk, "2-human synergy adds atk to ranger")
	_check(ranger2.defense == base_def_r + def_bonus_k, "knight aura applies again next round")
	var amp_bonus_m := float(eff_m.get("value", 0)) / 100.0
	_check(absf(ranger2.amp_mult - (1.0 + amp_bonus_m)) < 0.0001,
		"mage line_front2 aura adds amp to ranger")
	_scene._finish_battle(true)
	_check(absf(ranger2.amp_mult - 1.0) < 0.0001 and ranger2.atk == atk_r0,
		"second battle end restores amp/atk base")

	print("influence runtime: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
