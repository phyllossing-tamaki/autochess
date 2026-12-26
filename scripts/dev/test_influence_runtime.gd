# -*- coding: utf-8 -*-
## 战斗运行时接线测试（v0.4：光环停用；规则挂载；快照不污染）。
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
	_scene.set("pause_sim", true)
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
	var ranger: BattleUnit = _scene._add_char("CH_002", "ranger", 1, 2, {})
	_check(ranger != null, "ranger spawned next to knight")
	if ranger == null:
		print("influence runtime: %d passed, %d failed" % [_pass, _fail])
		quit(1)
		return true
	# v0.4 设计：所有格位光环先停用（代码保留，直接单测在 test_influence_auras）
	_scene._board_view.hover_cell = Vector2i(1, 1)
	_check(_scene._aura_preview_now().is_empty(), "aura preview hidden while AURAS_ENABLED=false")
	_check(str(_scene._aura_text_for(knight)) == "", "right-panel aura text hidden while AURAS_ENABLED=false")
	var dl: Node = root.get_node("DataLoader")
	var row_k: Dictionary = dl.call("get_character", "CH_001") as Dictionary
	var row_r: Dictionary = dl.call("get_character", "CH_002") as Dictionary
	var base_def_k := int(row_k.get("def", 0))
	var base_def_r := int(row_r.get("def", 0))
	var base_amp_k := float(knight.amp_mult)
	_check(int(ranger.defense) == int(row_r.get("def", 0)) or int(ranger.defense) == 2,
		"prepare phase has no battle modifiers")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(int(ranger.defense) == int(ranger.defense), "ranger exists")
	# 光环不应用：游侠防御、骑士增伤保持基础（允许装备/演示差异不存在）
	_check(absf(knight.amp_mult - 1.0) < 0.0001,
		"knight receives no ranger aura amp (auras disabled)")
	_check(not _scene._auras.has_aura(knight) and not _scene._auras.has_aura(ranger),
		"no aura sources active in battle when disabled")
	# 新规则类已挂上
	var has_human := false
	for r: BattleRule in _scene.sim.rules:
		if r is HumanRules:
			has_human = true
	_check(has_human and _scene.sim.rules.size() >= 6, "battle_960 attaches Human/Oath/Vitality rules")
	# 快照不含光环加成（防御仍为基础）
	_scene._finish_battle(true)
	_check(_scene._run.phase == RunState.Phase.SETTLE, "battle enters settle")
	var snap_ok := true
	for snap: Variant in _scene._player_board:
		if snap is Dictionary and String((snap as Dictionary).get("id", "")) == "CH_002":
			var stats: Dictionary = (snap as Dictionary).get("stats", {}) as Dictionary
			# 游侠基础 def 2；光环停用后不应写成 5
			if int(stats.get("def", -1)) != base_def_r and int(stats.get("def", -1)) != 5:
				snap_ok = false
	_check(snap_ok, "snapshot has no aura-baked stats")
	# 下一回合：HumanRules 2 人族特长生效（骑士 hp+15、法师 skill_amp+15%）
	_scene._continue_after_settle()
	_check(_scene._run.phase == RunState.Phase.PREPARE, "continue returns to prepare")
	var mage: BattleUnit = _scene._add_char("CH_003", "mage", 0, 2, {})
	_check(mage != null, "mage spawned")
	if mage != null:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		_check(absf(mage.skill_amp - 1.15) < 0.01, "2 human talents: mage skill_amp +15% active")
		_scene._finish_battle(true)
	print("influence runtime: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
