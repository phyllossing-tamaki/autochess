# -*- coding: utf-8 -*-
## Esc 暂停菜单（正式流程）：变暗遮罩 + 继续游戏 / 回主菜单；打开时暂停整棵场景树。
class_name PauseMenu960
extends PixelCanvas960

const PANEL_RECT := Rect2(280, 138, 400, 218)
const BUTTON_SIZE := Vector2(240, 44)
const CONTINUE_RECT := Rect2(360, 234, 240, 44)
const MENU_RECT := Rect2(360, 288, 240, 44)

var _paused_by_me := false


func _process(_delta: float) -> void:
	if visible:
		_update_mouse()


func open() -> void:
	visible = true
	_paused_by_me = true
	if is_inside_tree():
		get_tree().paused = true
	queue_redraw()


func close() -> void:
	visible = false
	_restore_pause()
	queue_redraw()


func is_open() -> bool:
	return visible


func continue_rect() -> Rect2:
	return CONTINUE_RECT


func menu_rect() -> Rect2:
	return MENU_RECT


func _hover_index(pos: Vector2) -> int:
	if not visible or b == null:
		return -1
	if CONTINUE_RECT.has_point(pos):
		return 0
	if MENU_RECT.has_point(pos):
		return 1
	return -1


func _restore_pause() -> void:
	if _paused_by_me and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.paused = false
	_paused_by_me = false


func _exit_tree() -> void:
	_restore_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			_sfx_ui("ui_click")
			close()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if CONTINUE_RECT.has_point(mb.position):
				_sfx_ui("ui_click")
				close()
			elif MENU_RECT.has_point(mb.position):
				_sfx_ui("ui_click")
				if b != null:
					b._on_pause_to_menu()
	get_viewport().set_input_as_handled()


func _draw() -> void:
	if not visible or _run == null:
		return
	draw_rect(Rect2(0, 0, 960, 540), Color(0.03, 0.02, 0.05, 0.74))
	_panel(PANEL_RECT, INK, GOLD)
	var cx := PANEL_RECT.position.x + PANEL_RECT.size.x * 0.5
	var title := RunFlowText.PAUSE_TITLE
	_t(Vector2(cx - _tw(title, 24) * 0.5, PANEL_RECT.position.y + 18.0), title, GOLD,
		-1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	var info := RunFlowText.PAUSE_SAVED_BATTLE if _run.phase == RunState.Phase.BATTLE \
		else RunFlowText.PAUSE_SAVED
	_t(Vector2(cx - _tw(info, 12) * 0.5, PANEL_RECT.position.y + 62.0), info, TEXT)
	_draw_button(CONTINUE_RECT, RunFlowText.PAUSE_CONTINUE)
	_draw_button(MENU_RECT, RunFlowText.PAUSE_TO_MENU)


func _draw_button(r: Rect2, label: String) -> void:
	var hot := r.has_point(_last_mouse)
	_box(r, Color("5a4128") if hot else Color("302632"), GOLD if hot else BRONZE)
	_t(Vector2(r.position.x, r.position.y + floorf((r.size.y - 24.0) * 0.5)), label,
		GOLD if hot else TEXT, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
