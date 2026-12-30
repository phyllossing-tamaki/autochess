# -*- coding: utf-8 -*-
## 战斗音效：一拍里只记数，拍末统一播放；只收事件，不改任何战斗返回值/随机数。
class_name BattleSfx
extends BattleRule

## 每拍上限〔占位〕
const MAX_MELEE := 1
const MAX_RANGED := 1
const MAX_HURT := 2
const MAX_CRIT := 1
const MAX_CAST := 1
const MAX_DEATH := 2
const MAX_HEAL := 1
const MAX_SHIELD := 1

## 最小间隔〔占位〕，按拍数算：播后 N 拍内不再播。
const GAP_MELEE := 2
const GAP_RANGED := 2
const GAP_CAST := 2
const GAP_HEAL := 4
const GAP_SHIELD := 4

const MELEE_IDS: Array[String] = ["attack_melee_01", "attack_melee_02"]
const HIT_IDS: Array[String] = ["hit_01", "hit_02", "hit_03"]

var _tick_index: int = 0
var _in_tick: bool = false
var _before: Dictionary = {}
var _last_played: Dictionary = {}

var _melee: int = 0
var _ranged: int = 0
var _hurt: int = 0
var _crit: int = 0
var _cast: int = 0
var _death: int = 0
var _heal: int = 0
var _shield: int = 0
var _charge: int = 0


func _sfx_node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("Sfx")


func _play(id: String, pitch: float = 1.0) -> void:
	var s := _sfx_node()
	if s != null:
		s.call("play", id, pitch)


func _play_variant(ids: Array[String]) -> void:
	var s := _sfx_node()
	if s != null:
		s.call("play_variant", ids)


## 拍前调用：清计数并记下活着的单位的血量/血上限/护盾。
func begin_tick(units: Array) -> void:
	_in_tick = true
	_tick_index += 1
	_before.clear()
	_melee = 0
	_ranged = 0
	_hurt = 0
	_crit = 0
	_cast = 0
	_death = 0
	_heal = 0
	_shield = 0
	_charge = 0
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u: BattleUnit = raw
		if not u.is_alive():
			continue
		_before[u] = {"hp": u.hp, "max_hp": u.max_hp, "shield": u.shield}


## battle_960._on_sim_event 末尾调用；开战阶段（非 tick 中）的事件忽略。
func on_event(event: String, payload: Dictionary) -> void:
	if not _in_tick:
		return
	match event:
		"on_attack", "on_dodge":
			var attacker: Variant = payload.get("attacker", payload.get("owner", null))
			if attacker is BattleUnit:
				if (attacker as BattleUnit).attack_range >= 3:
					_ranged += 1
				else:
					_melee += 1
		"on_arrow_fired":
			_ranged += 1
			if bool(payload.get("crit", false)):
				_crit += 1
		"on_hurt":
			if str(payload.get("source", "")) == "curse":
				return
			_hurt += 1
		"on_cast", "on_chain_cast":
			_cast += 1
		"on_death":
			_death += 1
		"on_boss_charge":
			_charge += 1


## 普攻/技能暴击钩子（BattleRule）：只记数，不影响返回值。
func on_crit(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, _is_basic: bool) -> void:
	if _in_tick:
		_crit += 1


func _gap_ok(key: String, gap: int) -> bool:
	var last := int(_last_played.get(key, -100000))
	return _tick_index - last >= gap


func _mark_played(key: String) -> void:
	_last_played[key] = _tick_index


## 拍末调用：比较血量/护盾，再按上限和间隔统一播放。
func end_tick(units: Array) -> void:
	if not _in_tick:
		return
	_in_tick = false
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u: BattleUnit = raw
		if not u.is_alive():
			continue
		var before: Variant = _before.get(u, null)
		if not (before is Dictionary):
			continue
		var b: Dictionary = before
		var old_hp := int(b.get("hp", 0))
		var old_max := int(b.get("max_hp", 0))
		var old_shield := int(b.get("shield", 0))
		# 治疗：血量变多，并且缺口 (max_hp - hp) 变少；只涨上限不算。
		if u.hp > old_hp and (u.max_hp - u.hp) < (old_max - old_hp):
			_heal += 1
		if u.shield > old_shield:
			_shield += 1

	var melee_n := mini(_melee, MAX_MELEE)
	var ranged_n := mini(_ranged, MAX_RANGED)
	var crit_n := mini(_crit, MAX_CRIT)
	var hurt_n := mini(_hurt, MAX_HURT)
	if crit_n > 0:
		hurt_n = maxi(0, hurt_n - 1)
	var cast_n := mini(_cast, MAX_CAST)
	var death_n := mini(_death, MAX_DEATH)
	var heal_n := mini(_heal, MAX_HEAL)
	var shield_n := mini(_shield, MAX_SHIELD)

	if _charge > 0:
		_play("boss_charge")
	if melee_n > 0 and _gap_ok("melee", GAP_MELEE):
		for _i: int in melee_n:
			_play_variant(MELEE_IDS)
		_mark_played("melee")
	if ranged_n > 0 and _gap_ok("ranged", GAP_RANGED):
		for _i: int in ranged_n:
			_play("attack_ranged")
		_mark_played("ranged")
	if crit_n > 0:
		for _i: int in crit_n:
			_play("crit")
	if hurt_n > 0:
		for _i: int in hurt_n:
			_play_variant(HIT_IDS)
	if cast_n > 0 and _gap_ok("cast", GAP_CAST):
		for _i: int in cast_n:
			_play("cast")
		_mark_played("cast")
	if death_n > 0:
		_play("death")
		if death_n >= 2:
			_play("death", 0.92)
	if heal_n > 0 and _gap_ok("heal", GAP_HEAL):
		for _i: int in heal_n:
			_play("heal")
		_mark_played("heal")
	if shield_n > 0 and _gap_ok("shield", GAP_SHIELD):
		for _i: int in shield_n:
			_play("shield")
		_mark_played("shield")
