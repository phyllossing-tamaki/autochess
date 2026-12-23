# -*- coding: utf-8 -*-
## EffectResolver 单测：数值 modifier、目标、时长、DOT、来源移除、叠层。
## godot --headless --path . -s res://scripts/dev/test_effect_resolver.gd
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


func _u(id: String, side: int, hp: int = 100, atk: int = 10, defense: int = 5) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.max_hp = hp
	u.hp = hp
	u.atk = atk
	u.defense = defense
	return u


func _effect(id: String, kind: String, target: String, stat: String, op: String, value: float,
		duration: int = -1, unit_kind: String = "permanent", stack_mode: String = "none",
		max_stack: int = 1) -> Dictionary:
	return {
		"id": id, "kind": kind, "target": target, "trigger": "passive",
		"stat": stat, "op": op, "value": value,
		"duration": duration, "duration_unit": unit_kind,
		"stack_mode": stack_mode, "max_stack": max_stack,
	}


func _initialize() -> void:
	var effects := [
		_effect("EFF_ATK", "buff", "self", "atk", "add", 5),
		_effect("EFF_DEF_PCT", "buff", "self", "def", "mul_pct", 20),
		_effect("EFF_SET", "buff", "self", "atk", "set", 3),
		_effect("EFF_TICK", "buff", "self", "atk", "add", 10, 2, "tick"),
		_effect("EFF_ROUND", "buff", "self", "def", "add", 2, 1, "round"),
		_effect("EFF_BATTLE", "buff", "self", "atk", "add", 7, -1, "battle"),
		_effect("EFF_ENEMY_ALL", "debuff", "enemy_all", "def", "add", -2),
		_effect("EFF_LOW_HEAL", "heal", "lowest_hp_ally", "hp", "add", 20, 0, "tick"),
		_effect("EFF_HIGH_DMG", "damage", "highest_atk_enemy", "hp", "add", 30, 0, "tick"),
		_effect("EFF_DOT", "dot", "enemy_single", "hp", "add", 3, 2, "tick"),
		_effect("EFF_STACK", "buff", "self", "atk", "add", 5, -1, "permanent", "stack", 3),
		_effect("EFF_SHIELD", "shield", "self", "hp", "add", 10, 0, "tick"),
		_effect("EFF_HIT_SELF", "damage", "self", "hp", "add", 15, 0, "tick"),
	]

	var r: EffectResolver = EffectResolver.new(effects)
	var u := _u("CH_001", 0, 100, 10, 5)
	var e := _u("CH_101", 1, 100, 20, 5)
	var units := [u, e]

	r.apply("EFF_ATK", "test", {"units": units, "owner": u, "target": u})
	_check(u.atk == 15, "atk +5")
	r.remove_source("test")
	_check(u.atk == 10, "remove source restores base")

	r.apply("EFF_DEF_PCT", "pct", {"units": units, "owner": u, "target": u})
	_check(u.defense == 6, "def +20% (5 -> 6)")
	r.remove_source("pct")

	r.apply("EFF_SET", "set", {"units": units, "owner": u, "target": u})
	_check(u.atk == 3, "set atk 3")
	r.remove_source("set")

	# tick 时长：2 tick 后恢复
	r.apply("EFF_TICK", "tick", {"units": units, "owner": u, "target": u})
	_check(u.atk == 20, "tick buff applied")
	r.tick()
	_check(u.atk == 20, "tick buff still active after 1 tick")
	r.tick()
	_check(u.atk == 10, "tick buff expired after 2 ticks")

	# round 时长
	r.apply("EFF_ROUND", "round", {"units": units, "owner": u, "target": u})
	_check(u.defense == 7, "round buff applied")
	r.on_round()
	_check(u.defense == 5, "round buff expired")

	# battle 时长
	r.apply("EFF_BATTLE", "battle", {"units": units, "owner": u, "target": u})
	_check(u.atk == 17, "battle buff applied")
	r.on_battle_end()
	_check(u.atk == 10, "battle buff cleared at battle end")

	# enemy_all
	var e1 := _u("CH_101", 1, 100, 10, 5)
	var e2 := _u("CH_102", 1, 100, 10, 5)
	r.apply("EFF_ENEMY_ALL", "enemy", {"units": [u, e1, e2], "owner": u})
	_check(e1.defense == 3 and e2.defense == 3, "enemy_all debuff")

	# lowest_hp_ally
	var a1 := _u("CH_001", 0, 50, 10, 5)
	var a2 := _u("CH_002", 0, 80, 10, 5)
	a1.hp = 30
	r.apply("EFF_LOW_HEAL", "heal", {"units": [a1, a2], "owner": a1})
	_check(a1.hp == 50 and a2.hp == 80, "lowest_hp_ally heal")

	# highest_atk_enemy
	var t1 := _u("CH_101", 1, 100, 20, 5)
	var t2 := _u("CH_102", 1, 100, 30, 5)
	r.apply("EFF_HIGH_DMG", "dmg", {"units": [a1, t1, t2], "owner": a1})
	_check(t1.hp == 100 and t2.hp == 70, "highest_atk_enemy damage")

	# DOT：3 伤害 × 2 tick
	var d := _u("CH_103", 1, 100, 10, 5)
	r.apply("EFF_DOT", "dot", {"units": [a1, d], "owner": a1, "target": d})
	r.tick()
	_check(d.hp == 97, "dot first tick")
	r.tick()
	_check(d.hp == 94, "dot second tick")
	r.tick()
	_check(d.hp == 94, "dot expired after 2 ticks")

	# 叠层：+5 × 3，第 4 次封顶
	var s := _u("CH_004", 0, 100, 10, 5)
	for i in 4:
		r.apply("EFF_STACK", "stack", {"units": [s], "owner": s, "target": s})
	_check(s.atk == 25, "stack capped at 3")
	r.remove_source("stack")
	_check(s.atk == 10, "stack source removed")

	# 两个来源可叠加，移除一个只掉一个
	var x := _u("CH_005", 0, 100, 10, 5)
	r.apply("EFF_ATK", "A", {"units": [x], "owner": x})
	r.apply("EFF_ATK", "B", {"units": [x], "owner": x})
	_check(x.atk == 20, "two sources stack")
	r.remove_source("A")
	_check(x.atk == 15, "remove one source")

	# 护盾：先扣盾，再扣血
	var sh := _u("CH_006", 0, 100, 10, 5)
	r.apply("EFF_SHIELD", "shield", {"units": [sh], "owner": sh})
	_check(sh.shield == 10, "shield +10")
	r.apply("EFF_HIT_SELF", "dmg", {"units": [sh], "owner": sh, "target": sh})
	_check(sh.shield == 0 and sh.hp == 95, "damage consumes shield first")
	_check(sh.take_damage(5) == 5 and sh.hp == 90, "take_damage after shield")

	# 触发：on_attack 每次攻击 1 次 + charges=2
	var atk := _u("CH_007", 0, 100, 10, 5)
	var dummy := _u("CH_107", 1, 100, 10, 5)
	var on_attack := _effect("EFF_ON_ATTACK", "buff", "self", "atk", "add", 1)
	on_attack["trigger"] = "on_attack"
	on_attack["duration_unit"] = "permanent"
	on_attack["stack_mode"] = "stack"
	on_attack["max_stack"] = 99
	effects.append(on_attack)
	r.set_effects(effects)
	r.attach("EFF_ON_ATTACK", "eq:TEST", atk, {"units": [atk, dummy], "owner": atk}, 2)
	r.fire("on_attack", {"units": [atk, dummy], "target": dummy})
	r.fire("on_attack", {"units": [atk, dummy], "target": dummy})
	_check(atk.atk == 12, "on_attack + charges 2")
	r.fire("on_attack", {"units": [atk, dummy], "target": dummy})
	_check(atk.atk == 12, "charges exhausted")

	# 触发效果不一定是护盾：on_attack 也可以触发伤害
	var t_atk := _u("CH_009", 0, 100, 10, 5)
	var t_vic := _u("CH_109", 1, 100, 10, 5)
	var on_attack_dmg := _effect("EFF_ON_ATTACK_DMG", "damage", "enemy_single", "hp", "add", 3)
	on_attack_dmg["trigger"] = "on_attack"
	on_attack_dmg["duration_unit"] = "tick"
	effects.append(on_attack_dmg)
	r.set_effects(effects)
	r.attach("EFF_ON_ATTACK_DMG", "eq:DMG2", t_atk, {"units": [t_atk, t_vic], "owner": t_atk}, -1)
	r.fire("on_attack", {"units": [t_atk, t_vic], "target": t_vic})
	_check(t_vic.hp == 97 and t_vic.shield == 0, "triggered effect can be damage, not shield")

	# 触发：on_damage_dealt 每次伤害 1 次 + charges=1
	var dealer := _u("CH_008", 0, 100, 10, 5)
	var victim := _u("CH_108", 1, 100, 10, 5)
	var on_dmg := _effect("EFF_ON_DMG", "damage", "enemy_single", "hp", "add", 5)
	on_dmg["trigger"] = "on_damage_dealt"
	effects.append(on_dmg)
	r.set_effects(effects)
	r.attach("EFF_ON_DMG", "eq:DMG", dealer, {"units": [dealer, victim], "owner": dealer}, 1)
	r.fire("on_damage_dealt", {"units": [dealer, victim], "target": victim})
	_check(victim.hp == 95, "on_damage_dealt fires")
	r.fire("on_damage_dealt", {"units": [dealer, victim], "target": victim})
	_check(victim.hp == 95, "on_damage_dealt charges exhausted")

	# 形状目标：ally_shape（默认不含自身）/ enemy_shape（相邻敌人），来源可移除
	var s_owner := _u("CH_010", 0, 100, 10, 5)
	s_owner.x = 2
	s_owner.y = 1
	var s_near := _u("CH_011", 0, 100, 10, 5)
	s_near.x = 3
	s_near.y = 1
	var s_far := _u("CH_012", 0, 100, 10, 5)
	s_far.x = 6
	s_far.y = 3
	var s_foe := _u("MON_900", 1, 100, 10, 5)
	s_foe.x = 2
	s_foe.y = 2
	var shape_ally := _effect("EFF_SHAPE_ALLY", "buff", "ally_shape", "atk", "add", 7)
	shape_ally["params"] = "{\"shape\":\"adj4\",\"include_self\":false}"
	var shape_enemy := _effect("EFF_SHAPE_ENEMY", "debuff", "enemy_shape", "def", "add", -1)
	shape_enemy["params"] = "{\"shape\":\"adj4\"}"
	effects.append(shape_ally)
	effects.append(shape_enemy)
	r.set_effects(effects)
	r.apply("EFF_SHAPE_ALLY", "aura:test", {"units": [s_owner, s_near, s_far, s_foe], "owner": s_owner})
	_check(s_near.atk == 17 and s_owner.atk == 10 and s_far.atk == 10 and s_foe.atk == 10,
		"ally_shape adj4 only adjacent allies, excludes self")
	r.remove_source("aura:test")
	r.apply("EFF_SHAPE_ENEMY", "aura:foe", {"units": [s_owner, s_near, s_far, s_foe], "owner": s_owner})
	_check(s_foe.defense == 4 and s_near.defense == 5, "enemy_shape adj4 debuffs adjacent enemy only")
	r.remove_source("aura:foe")
	_check(s_foe.defense == 5, "shape source removal restores")

	print("effect resolver: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
