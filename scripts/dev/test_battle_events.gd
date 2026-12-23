# -*- coding: utf-8 -*-
## BattleSim 事件发射单测：on_attack / on_cast / on_damage_dealt / on_hurt。
## godot --headless --path . -s res://scripts/dev/test_battle_events.gd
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


func _u(id: String, side: int) -> BattleUnit:
	var u := BattleUnit.new(id, side)
	u.max_hp = 100
	u.hp = 100
	u.atk = 20
	u.defense = 0
	u.attack_range = 1
	return u


func _initialize() -> void:
	var sim := BattleSim.new(1)
	var hero := _u("CH_001", 0)
	var mob := _u("CH_101", 1)
	hero.x = 0
	hero.y = 0
	mob.x = 1
	mob.y = 0
	sim.add_unit(hero)
	sim.add_unit(mob)

	var events: Array = []
	sim.event_sink = func(event: String, payload: Dictionary) -> void:
		events.append({"event": event, "payload": payload})

	sim._attack(hero, mob)
	_check(events.size() == 3, "attack emits 3 events")
	_check(events[0]["event"] == "on_attack", "attack event first")
	_check(events[1]["event"] == "on_damage_dealt", "damage dealt second")
	_check(events[2]["event"] == "on_hurt", "hurt last")
	_check(int(events[1]["payload"].get("amount", 0)) > 0, "damage amount > 0")
	_check(events[2]["payload"].get("owner") == mob, "hurt owner is victim")

	events.clear()
	sim._resolve_cast(hero)
	_check(events.size() == 3, "cast emits 3 events")
	_check(events[0]["event"] == "on_cast", "cast event first")
	_check(events[1]["event"] == "on_damage_dealt", "cast damage event")
	_check(events[2]["event"] == "on_hurt", "cast hurt event")

	# 击杀：额外发射 on_death（owner=死者），供光环来源死亡移除
	events.clear()
	var killer := _u("CH_003", 0)
	var victim := _u("CH_103", 1)
	victim.max_hp = 5
	victim.hp = 5
	sim._attack(killer, victim)
	_check(events.size() == 4, "lethal attack emits 4 events")
	_check(events[3]["event"] == "on_death", "on_death emitted after on_hurt")
	_check(events[3]["payload"].get("owner") == victim, "on_death owner is victim")
	_check(victim.hp == 0, "lethal target hp reaches 0")

	print("battle events: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
