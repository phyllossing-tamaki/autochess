# -*- coding: utf-8 -*-
## MetaEffectResolver 单测：金币/经验/百分比、on_round_start、charges。
## godot --headless --path . -s res://scripts/dev/test_meta_effect_resolver.gd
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


func _effect(id: String, stat: String, op: String, value: int, trigger: String = "passive",
		params: String = "") -> Dictionary:
	return {
		"id": id, "kind": "utility", "target": "self", "trigger": trigger,
		"stat": stat, "op": op, "value": value, "params": params,
		"duration": -1, "duration_unit": "permanent",
		"stack_mode": "none", "max_stack": 1,
	}


func _initialize() -> void:
	var effects := [
		_effect("EFF_GOLD_200", "gold", "add", 200),
		_effect("EFF_GOLD_PCT", "gold", "mul_pct", 10),
		_effect("EFF_XP_20", "xp", "add", 20),
		_effect("EFF_GOLD_TURN", "gold", "add", 1, "on_round_start"),
		_effect("EFF_SHOP", "", "add", 0, "passive", '{"rarity":"legend","delta":5}'),
	]

	var run := RunState.new()
	_check(run.gold == 50, "start gold 50")
	var r := MetaEffectResolver.new(effects)

	r.apply("EFF_GOLD_200", "event", {"run": run})
	_check(run.gold == 250, "gold +200")
	r.apply("EFF_GOLD_PCT", "event", {"run": run})
	_check(run.gold == 275, "gold +10%")
	r.apply("EFF_XP_20", "event", {"run": run})
	_check(run.exp == 20, "xp +20")

	# on_round_start + charges=2
	r.attach("EFF_GOLD_TURN", "relic:TEST", {"run": run}, 2)
	r.fire("on_round_start", {"run": run})
	r.fire("on_round_start", {"run": run})
	_check(run.gold == 277, "round start gold x2")
	r.fire("on_round_start", {"run": run})
	_check(run.gold == 277, "charges exhausted")
	r.remove_source("relic:TEST")

	# params 复杂效果：handler 未实现时返回明确错误
	var shop: Array = r.apply("EFF_SHOP", "event", {"run": run})
	_check(shop.size() == 1 and shop[0].get("ok") == false, "params handler marked unsupported")

	print("meta effect: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
