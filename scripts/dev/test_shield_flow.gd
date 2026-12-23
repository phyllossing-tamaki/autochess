# -*- coding: utf-8 -*-
## 护盾流效果单测：重复给盾（单体/全体）、盾转伤害/治疗（不消耗盾）、有盾条件加成、每 tick 回蓝。
## godot --headless --path . -s res://scripts/dev/test_shield_flow.gd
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


func _effect(id: String, kind: String, target: String, overrides: Dictionary = {}) -> Dictionary:
	var row := {
		"id": id, "name_zh": id, "kind": kind, "target": target, "trigger": "passive",
		"stat": "hp", "op": "add", "value": 0,
		"duration": -1, "duration_unit": "battle",
		"stack_mode": "none", "max_stack": 1, "params": "",
	}
	for k: Variant in overrides.keys():
		row[k] = overrides[k]
	return row


func _unit(id: String, side: int, hp: int, atk: int = 10, defense: int = 5, speed: float = 10.0) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	u.atk_speed = speed
	u.max_mana = 0
	u.mana = 0
	return u


func _initialize() -> void:
	# 1) 单体获得护盾：times=1 / times=3（重复给盾 = value × times）
	var u := _unit("A", 0, 100)
	var ally := _unit("B", 0, 100)
	var r := EffectResolver.new([
		_effect("EFF_SH_SINGLE", "shield", "self", {"value": 10, "params": "{\"times\":1}"}),
		_effect("EFF_SH_3", "shield", "self", {"value": 5, "params": "{\"times\":3}"}),
	])
	r.apply("EFF_SH_SINGLE", "test", {"units": [u, ally], "owner": u, "target": u})
	_check(u.shield == 10 and ally.shield == 0, "single self shield times=1 adds 10")
	r.apply("EFF_SH_3", "test", {"units": [u, ally], "owner": u, "target": u})
	_check(u.shield == 25, "single self shield times=3 adds 15")

	# 2) 目标友军获得护盾（ally_single + times=2）
	u.shield = 0
	ally.shield = 0
	r.set_effects([
		_effect("EFF_SH_ALLY", "shield", "ally_single", {"value": 7, "params": "{\"times\":2}"}),
	])
	r.apply("EFF_SH_ALLY", "test", {"units": [u, ally], "owner": u, "target": ally})
	_check(ally.shield == 14 and u.shield == 0, "ally_single shield times=2 adds 14 to target")

	# 3) 全体获得护盾（ally_all + times=2）
	var c := _unit("C", 0, 100)
	var d := _unit("D", 0, 100)
	r.set_effects([
		_effect("EFF_SH_ALL", "shield", "ally_all", {"value": 6, "params": "{\"times\":2}"}),
	])
	r.apply("EFF_SH_ALL", "test", {"units": [c, d], "owner": c, "target": c})
	_check(c.shield == 12 and d.shield == 12, "ally_all shield times=2 adds 12 to all allies")

	# 4) 触发型 on_hurt 重复给盾
	var h := _unit("H", 0, 100)
	r.set_effects([
		_effect("EFF_SH_HURT", "shield", "self", {"trigger": "on_hurt", "value": 4, "params": "{\"times\":2}"}),
	])
	r.attach("EFF_SH_HURT", "test", h, {"units": [h]}, -1)
	r.fire("on_hurt", {"units": [h], "owner": h, "target": h, "amount": 0})
	_check(h.shield == 8, "on_hurt shield times=2 adds 8")

	# 5) 造成当前护盾量 100% 的伤害：默认不消耗护盾
	var caster := _unit("CASTER", 0, 100)
	caster.shield = 30
	var enemy := _unit("ENEMY", 1, 100)
	var r2 := EffectResolver.new([
		_effect("EFF_SH_DMG", "damage", "enemy_single", {
			"value": 0, "params": "{\"handler\":\"shield_scaled_damage\",\"pct\":100}",
		}),
	])
	r2.apply("EFF_SH_DMG", "test", {"units": [caster, enemy], "owner": caster, "target": enemy})
	_check(enemy.hp == 70 and caster.shield == 30, "shield_scaled_damage 100% deals 30 without consuming shield")

	# 50% 缩放
	var enemy2 := _unit("ENEMY2", 1, 100)
	r2.set_effects([
		_effect("EFF_SH_DMG50", "damage", "enemy_single", {
			"value": 0, "params": "{\"handler\":\"shield_scaled_damage\",\"pct\":50}",
		}),
	])
	caster.shield = 40
	r2.apply("EFF_SH_DMG50", "test", {"units": [caster, enemy2], "owner": caster, "target": enemy2})
	_check(enemy2.hp == 80 and caster.shield == 40, "shield_scaled_damage 50% deals 20 without consuming shield")

	# 6) 回复当前护盾量 100% 的血量：默认不消耗盾、不超过最大生命
	var healer := _unit("HEALER", 0, 100)
	healer.shield = 25
	var hurt := _unit("HURT", 0, 100)
	hurt.hp = 40
	var r3 := EffectResolver.new([
		_effect("EFF_SH_HEAL", "heal", "ally_single", {
			"value": 0, "params": "{\"handler\":\"shield_scaled_heal\",\"pct\":100}",
		}),
	])
	r3.apply("EFF_SH_HEAL", "test", {"units": [healer, hurt], "owner": healer, "target": hurt})
	_check(hurt.hp == 65 and healer.shield == 25, "shield_scaled_heal 100% heals 25 without consuming shield")
	hurt.hp = 90
	r3.apply("EFF_SH_HEAL", "test", {"units": [healer, hurt], "owner": healer, "target": hurt})
	_check(hurt.hp == 100, "shield_scaled_heal caps at max_hp")

	# 7) 有护盾时加攻/防御/攻速/回蓝
	var buffed := _unit("BUFF", 0, 100, 10, 5, 10.0)
	buffed.max_mana = 100
	var r4 := EffectResolver.new([
		_effect("EFF_COND_ATK", "buff", "self", {"stat": "atk", "op": "add", "value": 10, "params": "{\"condition\":\"has_shield\"}"}),
		_effect("EFF_COND_DEF", "buff", "self", {"stat": "def", "op": "add", "value": 5, "params": "{\"condition\":\"has_shield\"}"}),
		_effect("EFF_COND_SPD", "buff", "self", {"stat": "atk_speed", "op": "mul_pct", "value": 20, "params": "{\"condition\":\"has_shield\"}"}),
		_effect("EFF_COND_MANA", "buff", "self", {"stat": "mana_regen", "op": "add", "value": 2, "params": "{\"condition\":\"has_shield\"}"}),
	])
	for id: String in ["EFF_COND_ATK", "EFF_COND_DEF", "EFF_COND_SPD", "EFF_COND_MANA"]:
		r4.apply(id, "test", {"units": [buffed], "owner": buffed, "target": buffed})
	_check(buffed.atk == 10 and buffed.defense == 5 and is_equal_approx(buffed.atk_speed, 10.0) and is_zero_approx(buffed.mana_regen),
		"has_shield buffs inactive at shield=0")
	buffed.shield = 20
	r4.refresh_conditions()
	_check(buffed.atk == 20 and buffed.defense == 10 and is_equal_approx(buffed.atk_speed, 12.0) and is_equal_approx(buffed.mana_regen, 2.0),
		"has_shield buffs active while shield>0")
	buffed.shield = 0
	r4.refresh_conditions()
	_check(buffed.atk == 10 and buffed.defense == 5 and is_equal_approx(buffed.atk_speed, 10.0) and is_zero_approx(buffed.mana_regen),
		"has_shield buffs drop when shield breaks")

	# 8) mana_regen 每 tick 动态回蓝（BattleSim step；带 before_action 刷新条件）
	var regen := _unit("REGEN", 0, 100, 10, 5, 10.0)
	regen.max_mana = 100
	regen.mana = 0
	regen.shield = 20
	regen.mana_regen = 2.0
	var sim := BattleSim.new(123)
	sim.before_action = Callable(r4, "refresh_conditions")
	sim.add_unit(regen)
	sim.step()
	_check(regen.mana == 2, "mana_regen 2/tick -> +2 after 1 tick")
	sim.step()
	_check(regen.mana == 4, "mana_regen 2/tick -> +4 after 2 ticks")
	# 小数累计：0.5/tick，2 tick 后 +1
	regen.mana_regen = 0.5
	regen.mana_regen_acc = 0.0
	sim.step()
	sim.step()
	_check(regen.mana == 5, "fractional mana_regen 0.5/tick accumulates +1 per 2 ticks")

	# 9) has_shield 条件 buff 通过 refresh 控制 mana_regen；再挂到 sim 验证每 tick 回蓝与盾破停止
	var cond_unit := _unit("COND", 0, 100, 10, 5, 10.0)
	cond_unit.max_mana = 100
	cond_unit.mana = 0
	var r5 := EffectResolver.new([
		_effect("EFF_COND_MANA2", "buff", "self", {"stat": "mana_regen", "op": "add", "value": 3, "params": "{\"condition\":\"has_shield\"}"}),
	])
	r5.apply("EFF_COND_MANA2", "test", {"units": [cond_unit], "owner": cond_unit, "target": cond_unit})
	var sim2 := BattleSim.new(456)
	sim2.before_action = Callable(r5, "refresh_conditions")
	sim2.add_unit(cond_unit)
	sim2.step()
	_check(cond_unit.mana == 0, "no mana regen without shield (conditional mana_regen)")
	cond_unit.shield = 10
	sim2.step()
	_check(cond_unit.mana == 3, "conditional mana_regen +3 after shield gained")
	sim2.step()
	_check(cond_unit.mana == 6, "conditional mana_regen continues while shield>0")
	cond_unit.shield = 0
	sim2.step()
	_check(cond_unit.mana == 6, "conditional mana_regen stops when shield breaks")

	print("shield flow: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
