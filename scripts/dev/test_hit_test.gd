# -*- coding: utf-8 -*-
## 选中命中测试：视觉身体命中 + 格子兜底。
## godot --headless --path . --script res://scripts/dev/test_hit_test.gd
extends SceneTree

var _fail := 0
var _pass := 0
var _frames := 0
var _scene: Node


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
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

	var units: Array = _scene._units
	var views: Array = _scene._views
	_check(units.size() > 0, "units created")
	if units.is_empty():
		quit(1)
		return true

	var u0 = units[0]
	var foot: Vector2 = _scene._view_foot(0)
	_check(_scene._unit_at_screen(foot) == u0, "body hit at foot")

	# 视觉插值到两格之间：只移动视图，不动逻辑格
	views[0].position.x += 26.0
	var foot2: Vector2 = _scene._view_foot(0)
	_check(_scene._unit_at_screen(foot2) == u0, "body hit mid-cell (visual moved)")

	# 视图移到别处后，逻辑格兜底仍然能选中
	views[0].position.x += 200.0
	var cell_center: Vector2 = Vector2(224, 121) + Vector2(u0.x + 0.5, u0.y + 0.5) * 64.0
	_check(_scene._unit_at_screen(cell_center) == u0, "cell fallback")

	# 远处空白不应命中
	_check(_scene._unit_at_screen(Vector2(20, 520)) == null, "empty space")

	# 伤害行点击：切到伤害页签后，点第一行应打开该单位的信息
	_scene._right_tab = 1
	var layout: Array = _scene._damage_row_layout()
	_check(layout.size() > 0, "damage rows exist")
	if layout.size() > 0:
		var row: Dictionary = layout[0]
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = (row["rect"] as Rect2).get_center()
		_scene._unhandled_input(ev)
		_check(_scene._info_panel.visible and _scene._info_unit == row["unit"],
			"damage row click opens info")

	print("hit test: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
