# -*- coding: utf-8 -*-
## 格位影响形状 / 光环纯逻辑单测：形状库、边界裁剪、镜像、include_self、
## EffectResolver 形状目标、去重/叠加、星级不改形状、死亡移除、预览。
## godot --headless --path . -s res://scripts/dev/test_influence_auras.gd
extends SceneTree

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _u(id: String, side: int, x: int, y: int, hp: int = 100, atk: int = 10, defense: int = 5) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.x = x
	u.y = y
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	return u


func _shape_effect(id: String, target: String, stat: String, op: String, value: float, params: String) -> Dictionary:
	return {
		"id": id, "kind": "buff", "target": target, "trigger": "passive",
		"stat": stat, "op": op, "value": value,
		"duration": -1, "duration_unit": "battle",
		"stack_mode": "none", "max_stack": 1, "params": params,
		"name_zh": id, "desc_zh": "测试效果 " + id,
	}


func _cell_set(arr: Array) -> Dictionary:
	var out := {}
	for c: Vector2i in arr:
		out[c] = true
	return out


func _ids(units: Array) -> Array:
	var out: Array = []
	for u: BattleUnit in units:
		out.append(u.id)
	out.sort()
	return out


func _test_shapes() -> void:
	var adj4 := InfluenceShapes.cells("adj4", Vector2i(3, 1), Rect2i(0, 0, 8, 4), 0, false)
	var s := _cell_set(adj4)
	_check(adj4.size() == 4
		and s.has(Vector2i(4, 1)) and s.has(Vector2i(2, 1))
		and s.has(Vector2i(3, 2)) and s.has(Vector2i(3, 0)),
		"adj4 = 4 orthogonal neighbors")
	_check(_cell_set(InfluenceShapes.cells("cross1", Vector2i(3, 1))) == s, "cross1 alias equals adj4")

	var corner_clip := InfluenceShapes.cells("adj4", Vector2i(0, 0), Rect2i(0, 0, 8, 4), 0, false)
	_check(corner_clip.size() == 2 and _cell_set(corner_clip).has(Vector2i(1, 0))
		and _cell_set(corner_clip).has(Vector2i(0, 1)), "adj4 clipped at board corner")
	var corner_self := InfluenceShapes.cells("adj4", Vector2i(0, 0), Rect2i(0, 0, 8, 4), 0, true)
	_check(corner_self.size() == 3 and _cell_set(corner_self).has(Vector2i(0, 0)),
		"include_self adds origin without duplicates")

	var front2 := InfluenceShapes.cells("line_front2", Vector2i(3, 1), Rect2i(0, 0, 8, 4), 1, false)
	_check(front2.size() == 2 and _cell_set(front2).has(Vector2i(2, 1))
		and _cell_set(front2).has(Vector2i(1, 1)), "side=1 mirrors front line to -x")

	var c2 := InfluenceShapes.cells("corner_2x2", Vector2i(2, 1), Rect2i(0, 0, 8, 4), 0, false)
	_check(c2.size() == 3 and _cell_set(c2).has(Vector2i(3, 1))
		and _cell_set(c2).has(Vector2i(2, 2)) and _cell_set(c2).has(Vector2i(3, 2)),
		"corner_2x2 = 3 cells")
	var c2s := InfluenceShapes.cells("corner_2x2", Vector2i(2, 1), Rect2i(0, 0, 8, 4), 0, true)
	_check(c2s.size() == 4 and _cell_set(c2s).has(Vector2i(2, 1)), "corner_2x2 + include_self = 4 cells")

	_check(InfluenceShapes.cells("not_a_shape", Vector2i(3, 1)).is_empty(), "unknown shape -> empty")

	var parsed := InfluenceShapes.parse_params({"params": "{\"shape\":\"adj8\",\"include_self\":true}"})
	_check(parsed["shape"] == "adj8" and bool(parsed["include_self"]) == true, "parse params json")
	var parsed_bad := InfluenceShapes.parse_params({"params": "{\"shape\":\"adj8\",\"include_self\":\"yes\"}"})
	_check(parsed_bad["shape"] == "adj8" and bool(parsed_bad["include_self"]) == false,
		"non-bool include_self treated as false")

	var all_ok := true
	for shape_name: String in ["adj4", "cross1", "adj8", "diag4", "line_front1", "line_front2",
			"line_back1", "line_back2", "line_both1", "line_both2", "corner_2x2",
			"row_adj1", "row_adj2", "col_adj1", "col_adj2"]:
		if not InfluenceShapes.has_shape(shape_name) or InfluenceShapes.display_name(shape_name) == "":
			all_ok = false
	_check(all_ok, "all documented shapes registered + display names")


func _test_resolver_shape_targets() -> void:
	var eff_adj4 := _shape_effect("EFF_T_ADJ4", "ally_shape", "atk", "add", 5,
		"{\"shape\":\"adj4\",\"include_self\":false}")
	var eff_adj4_self := _shape_effect("EFF_T_ADJ4_SELF", "ally_shape", "atk", "add", 5,
		"{\"shape\":\"adj4\",\"include_self\":true}")
	var eff_enemy_line := _shape_effect("EFF_T_ENEMY_LINE", "enemy_shape", "def", "add", -2,
		"{\"shape\":\"line_front1\"}")
	var eff_enemy_adj8 := _shape_effect("EFF_T_ENEMY_ADJ8", "enemy_shape", "def", "add", -1,
		"{\"shape\":\"adj8\"}")
	var effects := [eff_adj4, eff_adj4_self, eff_enemy_line, eff_enemy_adj8]
	var r := EffectResolver.new(effects)

	var owner := _u("OWNER", 0, 2, 1)
	var ally_right := _u("ALLY_R", 0, 3, 1)
	var ally_up := _u("ALLY_U", 0, 2, 0)
	var ally_dead := _u("ALLY_D", 0, 1, 1, 0)
	var enemy_adj := _u("ENEMY_A", 1, 2, 2)
	var far_ally := _u("FAR", 0, 6, 3)
	var units := [owner, ally_right, ally_up, ally_dead, enemy_adj, far_ally]

	var targets := EffectResolver.resolve_targets(eff_adj4, {"units": units, "owner": owner})
	_check(_ids(targets) == ["ALLY_R", "ALLY_U"], "ally_shape adj4 default excludes self/dead/enemy/far")

	r.apply("EFF_T_ADJ4", "aura:test", {"units": units, "owner": owner})
	_check(ally_right.atk == 15 and ally_up.atk == 15, "ally_shape applies to adjacent allies")
	_check(owner.atk == 10 and ally_dead.atk == 10 and enemy_adj.atk == 10 and far_ally.atk == 10,
		"self/dead/enemy/far untouched")
	r.remove_source("aura:test")
	_check(ally_right.atk == 10 and ally_up.atk == 10, "remove_source restores shape buff")

	r.apply("EFF_T_ADJ4_SELF", "aura:self", {"units": units, "owner": owner})
	_check(owner.atk == 15 and ally_right.atk == 15, "include_self also buffs owner")
	r.remove_source("aura:self")
	_check(owner.atk == 10 and ally_right.atk == 10, "include_self removed")

	# enemy_shape 朝向：来源 side=0 朝 +x（line_front1 -> (3,1)）
	var old_owner := _u("OWNER", 0, 2, 1)
	var ally_at_front := _u("ALLY_F", 0, 3, 1)
	var enemy_at_front := _u("ENEMY_F", 1, 3, 1)
	var enemy_units := [old_owner, ally_at_front, enemy_at_front]
	var e_targets := EffectResolver.resolve_targets(eff_enemy_line, {"units": enemy_units, "owner": old_owner})
	_check(_ids(e_targets) == ["ENEMY_F"], "enemy_shape picks enemy side in front (+x)")
	r.apply("EFF_T_ENEMY_LINE", "aura:enemy", {"units": enemy_units, "owner": old_owner})
	_check(enemy_at_front.defense == 3 and ally_at_front.defense == 5 and old_owner.defense == 5,
		"enemy_shape debuff only hits enemy")
	r.remove_source("aura:enemy")

	# side=1 来源面向 -x：enemy_shape（对 side=1 的敌人=side 0）打 (2,1)
	var enemy_owner := _u("ENEMY_OWNER", 1, 3, 1)
	var player_in_front := _u("PLAYER_F", 0, 2, 1)
	var e1_targets := EffectResolver.resolve_targets(eff_enemy_line,
		{"units": [enemy_owner, player_in_front], "owner": enemy_owner})
	_check(_ids(e1_targets) == ["PLAYER_F"], "side=1 enemy_shape mirrored to -x")

	# 2×2 footprint：形状多格落在同一目标占位里只返回一次
	var boss := _u("BOSS", 1, 5, 0)
	boss.footprint = 2
	var shooter := _u("SHOOTER", 0, 4, 1)
	var fp_targets := EffectResolver.resolve_targets(eff_enemy_adj8,
		{"units": [shooter, boss], "owner": shooter})
	_check(fp_targets.size() == 1 and fp_targets[0] == boss, "footprint target deduped once")
	r.apply("EFF_T_ENEMY_ADJ8", "aura:fp", {"units": [shooter, boss], "owner": shooter})
	_check(boss.defense == 4, "footprint debuff applied once")
	r.remove_source("aura:fp")

	# 自定义棋盘边界裁剪
	var bounded_owner := _u("BOWNER", 0, 3, 1)
	var right_oob := _u("RIGHT_OOB", 0, 4, 1)
	var left_in := _u("LEFT_IN", 0, 2, 1)
	var b_targets := EffectResolver.resolve_targets(eff_adj4, {
		"units": [bounded_owner, right_oob, left_in], "owner": bounded_owner,
		"bounds": Rect2i(0, 0, 4, 2),
	})
	_check(_ids(b_targets) == ["LEFT_IN"], "bounds clipping ignores cells outside board")

	# 无 owner 不解析形状目标
	_check(EffectResolver.resolve_targets(eff_adj4, {"units": units}).is_empty(),
		"shape target needs owner")


func _test_influence_auras_runtime() -> void:
	var effects := [
		_shape_effect("EFF_A_A", "ally_shape", "atk", "add", 5,
			"{\"shape\":\"adj4\",\"include_self\":false}"),
		_shape_effect("EFF_A_B", "ally_shape", "def", "add", 3,
			"{\"shape\":\"col_adj1\"}"),
		_shape_effect("EFF_A_C", "ally_shape", "hp", "add", 20,
			"{\"shape\":\"adj4\",\"include_self\":true}"),
		_shape_effect("EFF_A_ENEMY", "enemy_shape", "def", "add", -2,
			"{\"shape\":\"line_front1\"}"),
		{
			"id": "EFF_A_BAD", "kind": "buff", "target": "self", "trigger": "passive",
			"stat": "atk", "op": "add", "value": 99, "duration": -1,
			"duration_unit": "battle", "stack_mode": "none", "max_stack": 1,
			"params": "", "name_zh": "bad", "desc_zh": "bad",
		},
	]
	var chars := [
		{"id": "CH_A", "aura_effect_id": "EFF_A_A"},
		{"id": "CH_B", "aura_effect_id": "EFF_A_B"},
		{"id": "CH_C", "aura_effect_id": "EFF_A_C"},
		{"id": "CH_E", "aura_effect_id": "EFF_A_ENEMY"},
		{"id": "CH_BAD", "aura_effect_id": "EFF_A_BAD"},
		{"id": "CH_X", "aura_effect_id": ""},
	]

	var a1 := _u("CH_A", 0, 2, 1)
	var target := _u("CH_X", 0, 3, 1)
	var a2 := _u("CH_A", 0, 4, 1)
	var b1 := _u("CH_B", 0, 3, 2)
	var u := _u("CH_X", 0, 2, 2)
	var c1 := _u("CH_C", 0, 6, 2)
	var c_nb := _u("CH_X", 0, 7, 2)
	var e_src := _u("CH_E", 0, 0, 2)
	var enemy := _u("MON_X", 1, 1, 2)
	var bad := _u("CH_BAD", 0, 5, 3)
	var units := [a1, target, a2, b1, u, c1, c_nb, e_src, enemy, bad]

	# 预览：a1 的 adj4 覆盖 target 与 u（不含自己）；无光环 / 非形状光环返回空
	var pv_a1 := InfluenceAuras.preview(a1, units, effects, chars)
	_check(not pv_a1.is_empty() and pv_a1["owner_id"] == "CH_A", "preview returns aura info")
	_check((pv_a1["cells"] as Array).size() == 4, "preview shows 4 influence cells")
	var pv_targets := _ids(pv_a1["targets"])
	_check(pv_targets == ["CH_X", "CH_X"], "preview targets = target + u (two CH_X)")
	_check((pv_a1["targets"] as Array).has(target) and (pv_a1["targets"] as Array).has(u)
		and not (pv_a1["targets"] as Array).has(a1), "preview excludes self by default")
	_check(str(pv_a1["text"]).contains("测试效果 EFF_A_A"), "preview text contains desc")
	_check(InfluenceAuras.preview(target, units, effects, chars).is_empty(), "no aura -> empty preview")
	_check(InfluenceAuras.preview(bad, units, effects, chars).is_empty(),
		"non-shape aura effect -> preview skipped")

	# 预览：星级不改变形状/目标
	a1.star = 3
	var pv_star3 := InfluenceAuras.preview(a1, units, effects, chars)
	_check((pv_star3["cells"] as Array) == (pv_a1["cells"] as Array)
		and _ids(pv_star3["targets"]) == _ids(pv_a1["targets"]), "star 3 does not change shape/targets")
	a1.star = 1

	# 预览落点：边界裁剪 + include_self 计为自身目标
	var pv_at := InfluenceAuras.preview_at(Vector2i(0, 0), "CH_A", [target], effects, chars)
	_check(not pv_at.is_empty() and (pv_at["cells"] as Array).size() == 2,
		"preview_at clips shape at corner")
	var pv_at_self := InfluenceAuras.preview_at(Vector2i(0, 0), "CH_C", [], effects, chars)
	_check(not pv_at_self.is_empty() and (pv_at_self["targets"] as Array).size() == 1
		and (pv_at_self["targets"] as Array)[0] == pv_at_self["owner"],
		"preview_at include_self counts synthetic self")

	# 开战结算：同 effect 同目标只叠一次；不同 effect 叠加
	var r := EffectResolver.new(effects)
	var auras := InfluenceAuras.new(r)
	var summary := auras.apply_board(units, chars, Rect2i(0, 0, 8, 4))
	_check(int(summary["sources"]) == 4, "4 applied aura sources (duplicate a2 skipped)")
	_check(target.atk == 15, "duplicate same-character aura does not stack (atk 10+5)")
	_check(u.atk == 15, "a1 adj4 buffs second neighbor once")
	_check(target.defense == 8, "different aura effect stacks (def 5+3)")
	_check(a1.atk == 10 and b1.defense == 5 and a2.atk == 10, "sources unaffected by own aura")
	_check(c1.max_hp == 120 and c1.hp == 120, "include_self buff once on source (100+20)")
	_check(c_nb.max_hp == 120, "include_self aura also buffs neighbor")
	_check(enemy.defense == 3, "enemy_shape aura applies to enemy")
	_check(bad.atk == 10, "non-shape aura effect is skipped at runtime")
	_check(auras.has_aura(a1) and auras.has_aura(a2) == false and auras.has_aura(b1),
		"active source tracking matches applied sources")

	# 死亡移除：a1 死亡只移除它自己的光环
	_check(auras.on_unit_died(a1) == true, "on_unit_died removes applied source")
	_check(target.atk == 10 and u.atk == 10, "dead aura source buffs removed")
	_check(target.defense == 8, "other source aura remains after death")
	_check(auras.on_unit_died(target) == false, "non-source death returns false")
	_check(auras.on_unit_died(a1) == false, "double death idempotent")
	_check(auras.on_unit_died(b1) == true and target.defense == 5, "second source removal restores def")
	_check(auras.on_unit_died(e_src) == true and enemy.defense == 5, "enemy_shape source removal works")

	# remove_all 清空剩余光环（c1）并还原 HP
	auras.remove_all()
	_check(c1.max_hp == 100 and c1.hp == 100 and c_nb.max_hp == 100, "remove_all restores hp buffs")
	_check(auras.active_sources().is_empty(), "remove_all clears sources")

	# 多 token 光环（A|B）与角色行字典形式：mt 吃四邻 +atk，mt2 吃同列 +def
	var multi_chars := {"CH_M": {"id": "CH_M", "aura_effect_id": "EFF_A_A|EFF_A_B"}}
	var m := _u("CH_M", 0, 2, 1)
	var mt := _u("CH_X", 0, 3, 1)
	var mt2 := _u("CH_X", 0, 2, 2)
	var r2 := EffectResolver.new(effects)
	var auras2 := InfluenceAuras.new(r2)
	auras2.apply_board([m, mt, mt2], multi_chars, Rect2i(0, 0, 8, 4))
	_check(mt.atk == 15 and mt2.defense == 8, "multi-token aura applies all shape effects")


func _initialize() -> void:
	_test_shapes()
	_test_resolver_shape_targets()
	_test_influence_auras_runtime()
	print("influence auras: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
