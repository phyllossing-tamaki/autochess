class_name UnitView
extends Node2D
## 战斗单位表现层：承载一个 AnimatedSprite2D（例如 paladin_view.tscn），
## 用 SpriteFrames 的动画名驱动 idle / walk / attack / cast / hit / die。
##
## 逻辑与表现分离：
##  - BattleUnit / BattleSim 只负责状态、伤害、位置。
##  - UnitView 读取 hp / attack_seq / move_seq / cast_seq / state，决定播哪个动画。
##
## 用法：
##   var view := preload("res://scenes/battle/unit_view.tscn").instantiate()
##   add_child(view)
##   view.bind(unit)
##   # 每 tick：
##   view.position = foot_position
##   view.set_facing(1 if unit.side == 0 else -1)
##   view.sync_from_unit(unit)

@export var visual_scene: PackedScene
@export var debug_anim: bool = false
## 战斗 tick 秒数（battle_960 是 0.1）；用于把 atk_speed 换算成攻击间隔。
@export var tick_seconds: float = 0.1

var _sprite: AnimatedSprite2D
var _hud: UnitHud
var _shadow: Sprite2D
var _unit: BattleUnit
var _current: StringName = &""
var _last_hp: int = -1
var _last_attack: int = -1
var _last_move: int = -1
var _last_cast: int = -1
var _dead: bool = false


func _ready() -> void:
	if visual_scene:
		var visual := visual_scene.instantiate()
		add_child(visual)
		_sprite = visual.get_node_or_null("Sprite") as AnimatedSprite2D
	if _sprite == null:
		_sprite = get_node_or_null("Sprite") as AnimatedSprite2D
	_shadow = get_node_or_null("Shadow") as Sprite2D
	_hud = get_node_or_null("Hud") as UnitHud
	if _hud == null:
		_hud = UnitHud.new()
		_hud.name = "Hud"
		add_child(_hud)
		move_child(_hud, 0)
	if _sprite == null:
		push_warning("[UnitView] 没有找到 AnimatedSprite2D")
		return
	_sprite.animation_finished.connect(_on_animation_finished)


func bind(unit: BattleUnit) -> void:
	if unit == null:
		return
	_unit = unit
	_last_hp = unit.hp
	_last_attack = unit.attack_seq
	_last_move = unit.move_seq
	_last_cast = unit.cast_seq
	_dead = false
	_sync_hud(unit)
	_play(&"idle")


func set_facing(dir: int) -> void:
	if _sprite:
		_sprite.flip_h = dir < 0


func sync_from_unit(unit: BattleUnit) -> void:
	if unit == null:
		return
	_unit = unit
	_sync_hud(unit)
	if _sprite == null:
		return

	# 掉血优先播 hit；死亡由下面统一处理。
	if unit.hp < _last_hp and unit.hp > 0:
		_last_hp = unit.hp
		_play(&"hit")
		return
	_last_hp = unit.hp

	if unit.state == BattleUnit.State.DEAD:
		if not _dead:
			_dead = true
			_play(&"die")
		return

	if unit.attack_seq != _last_attack:
		_last_attack = unit.attack_seq
		_play(&"attack")
		return

	if unit.cast_seq != _last_cast:
		_last_cast = unit.cast_seq
		_play(&"cast")
		return

	if unit.move_seq != _last_move:
		_last_move = unit.move_seq
		_play(&"walk")
		return

	if unit.state == BattleUnit.State.IDLE:
		_play(&"idle")


func current_animation() -> StringName:
	return _current


func _play(anim: StringName) -> void:
	if _sprite == null or _current == anim:
		return
	var frames := _sprite.sprite_frames
	if frames == null:
		return
	if not frames.has_animation(anim):
		if anim == &"cast" and frames.has_animation(&"attack"):
			anim = &"attack"
		elif frames.has_animation(&"idle"):
			anim = &"idle"
		else:
			return
	_current = anim
	_sprite.speed_scale = _speed_scale_for(anim)
	_sprite.play(anim)
	if debug_anim:
		print("[UnitView] %s -> %s (speed %.2f)" % [name, anim, _sprite.speed_scale])


## 攻速 → 动画速度：逻辑（atk_speed/cast_time）主导，动画跟随。
func _speed_scale_for(anim: StringName) -> float:
	if _unit == null or _sprite == null:
		return 1.0
	var sf := _sprite.sprite_frames
	if anim == &"attack":
		return AnimTiming.scale_for_interval(sf, anim, float(_unit.atk_speed) * tick_seconds)
	if anim == &"cast":
		return AnimTiming.scale_for_interval(sf, anim, maxf(1.0, float(_unit.cast_time)) * tick_seconds)
	return 1.0


## 状态图标暂时只有占位数量；等状态系统接入后改成真实 debuff/buff 列表。
func _sync_hud(unit: BattleUnit) -> void:
	if _shadow:
		_shadow.visible = unit.state != BattleUnit.State.DEAD
	if _hud == null:
		return
	_hud.set_state(unit.hp, unit.max_hp, unit.star, 0, unit.state == BattleUnit.State.DEAD)


func _on_animation_finished() -> void:
	if _dead:
		return
	if _current in [&"attack", &"cast", &"hit", &"walk"]:
		_play(&"idle")
