# -*- coding: utf-8 -*-
## 主菜单（960×540）：黄昏背景压暗 + 居中面板；继续 / 新开局 / 退出 + 覆盖确认框。
class_name MainMenu960
extends PixelCanvas960

const BG_PATH := "res://assets/sprites/maps/hd2d_v6/bg_dusk.png"
const PANEL_RECT := Rect2(310, 115, 340, 262)
const BUTTON_SIZE := Vector2(240, 44)
const CONTINUE_RECT := Rect2(360, 173, 240, 44)
const NEW_GAME_RECT := Rect2(360, 249, 240, 44)
const QUIT_RECT := Rect2(360, 305, 240, 44)
const CONFIRM_RECT := Rect2(230, 200, 500, 166)
const CONFIRM_OK_RECT := Rect2(270, 300, 200, 42)
const CONFIRM_CANCEL_RECT := Rect2(490, 300, 200, 42)
const SOUND_RECT := Rect2(792, 476, 148, 44)

var status: int = RunSave.Status.NONE
var save_data: Dictionary = {}
var summary_text := ""
var confirm_open := false
var hint_text := ""
var _bg: Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg = load(BG_PATH) as Texture2D


func _process(_delta: float) -> void:
	if visible:
		_update_mouse()


func refresh() -> void:
	var p := str(b.get("save_path")) if b != null else ""
	var res := RunSave.read(p)
	status = int(res.get("status", RunSave.Status.NONE))
	save_data = res.get("data", {}) as Dictionary
	summary_text = RunSave.summary(save_data) if status == RunSave.Status.OK else ""
	confirm_open = false
	hint_text = ""
	_last_hover_idx = -1
	queue_redraw()


func set_hint(text: String) -> void:
	hint_text = text
	queue_redraw()


func is_confirm_open() -> bool:
	return confirm_open


func continue_rect() -> Rect2:
	return CONTINUE_RECT


func new_game_rect() -> Rect2:
	return NEW_GAME_RECT


func quit_rect() -> Rect2:
	return QUIT_RECT


func confirm_ok_rect() -> Rect2:
	return CONFIRM_OK_RECT


func confirm_cancel_rect() -> Rect2:
	return CONFIRM_CANCEL_RECT


func sound_rect() -> Rect2:
	return SOUND_RECT


func _sfx_on() -> bool:
	var s := _sfx_node()
	return true if s == null else bool(s.get("enabled"))


func _hover_index(pos: Vector2) -> int:
	if not visible or b == null:
		return -1
	if confirm_open:
		if CONFIRM_OK_RECT.has_point(pos):
			return 3
		if CONFIRM_CANCEL_RECT.has_point(pos):
			return 4
		return -1
	if status == RunSave.Status.OK and CONTINUE_RECT.has_point(pos):
		return 0
	if NEW_GAME_RECT.has_point(pos):
		return 1
	if QUIT_RECT.has_point(pos):
		return 2
	if SOUND_RECT.has_point(pos):
		return 5
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if not visible or b == null:
		return
	if confirm_open:
		if event is InputEventKey:
			var key := event as InputEventKey
			if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
				confirm_open = false
				_sfx_ui("ui_click")
				queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				if CONFIRM_OK_RECT.has_point(mb.position):
					confirm_open = false
					_sfx_ui("ui_click")
					b.start_new()
				elif CONFIRM_CANCEL_RECT.has_point(mb.position):
					confirm_open = false
					_sfx_ui("ui_click")
					queue_redraw()
			get_viewport().set_input_as_handled()
			return
		return
	if event is InputEventMouseButton:
		var mb2 := event as InputEventMouseButton
		if mb2.button_index == MOUSE_BUTTON_LEFT and mb2.pressed:
			if CONTINUE_RECT.has_point(mb2.position):
				if status == RunSave.Status.OK:
					_sfx_ui("ui_click")
					b.continue_run()
				else:
					_sfx_ui("ui_error")
			elif NEW_GAME_RECT.has_point(mb2.position):
				if status == RunSave.Status.OK:
					confirm_open = true
					hint_text = ""
					_sfx_ui("ui_click")
					queue_redraw()
				else:
					_sfx_ui("ui_click")
					b.start_new()
			elif QUIT_RECT.has_point(mb2.position):
				get_tree().quit()
			elif SOUND_RECT.has_point(mb2.position):
				var s := _sfx_node()
				if s != null:
					if _sfx_on():
						s.call("set_enabled", false)
					else:
						s.call("set_enabled", true)
						_sfx_ui("ui_click")
				queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if b == null or _run == null:
		return
	if _bg != null:
		draw_texture_rect(_bg, Rect2(0, 0, 960, 540), false)
	draw_rect(Rect2(0, 0, 960, 540), Color(0.03, 0.02, 0.05, 0.42))
	_panel(PANEL_RECT, INK, GOLD)
	var cx := PANEL_RECT.position.x + PANEL_RECT.size.x * 0.5
	var title := RunFlowText.MENU_TITLE
	_t(Vector2(cx - _tw(title, 24) * 0.5, PANEL_RECT.position.y + 18.0), title, GOLD,
		-1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_draw_menu_button(CONTINUE_RECT, RunFlowText.MENU_CONTINUE, status == RunSave.Status.OK)
	_draw_menu_button(NEW_GAME_RECT, RunFlowText.MENU_NEW_GAME, true)
	_draw_menu_button(QUIT_RECT, RunFlowText.MENU_QUIT, true)
	var sfx_on := _sfx_on()
	_draw_menu_button(SOUND_RECT, RunFlowText.MENU_SOUND_ON if sfx_on else RunFlowText.MENU_SOUND_OFF,
		true, not sfx_on)
	var line := ""
	var line_col := MUTED
	if status == RunSave.Status.OK:
		line = summary_text
	elif status == RunSave.Status.BROKEN:
		line = RunFlowText.MENU_SAVE_BROKEN
		line_col = BLOOD_FLOAT_COLOR
	elif status == RunSave.Status.OLD:
		line = RunFlowText.MENU_SAVE_OLD
		line_col = BLOOD_FLOAT_COLOR
	if line != "":
		_t(Vector2(cx - _tw(line, 12) * 0.5, 223.0), line, line_col)
	if hint_text != "":
		_t(Vector2(cx - _tw(hint_text, 12) * 0.5, 357.0), hint_text, BLOOD_FLOAT_COLOR)
	if confirm_open:
		_draw_confirm()


func _draw_menu_button(r: Rect2, label: String, enabled: bool, muted_text: bool = false) -> void:
	var hot := enabled and not confirm_open and r.has_point(_last_mouse)
	var fill := Color("302632")
	var edge := BRONZE
	var text_col := MUTED if muted_text else TEXT
	if not enabled:
		fill = Color("221c28")
		edge = Color("4b3f45")
		text_col = Color("857a7a")
	elif hot:
		fill = Color("5a4128")
		edge = GOLD
		text_col = GOLD
	_box(r, fill, edge)
	_t(Vector2(r.position.x, r.position.y + floorf((r.size.y - 24.0) * 0.5)), label,
		text_col, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)


func _draw_confirm() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.03, 0.02, 0.05, 0.68))
	_panel(CONFIRM_RECT, INK, GOLD)
	var msg := RunFlowText.MENU_CONFIRM_OVERWRITE % summary_text
	var inner_w := CONFIRM_RECT.size.x - 40.0
	var cx := CONFIRM_RECT.position.x + CONFIRM_RECT.size.x * 0.5
	if _tw(msg, 12) <= inner_w:
		_t(Vector2(cx - _tw(msg, 12) * 0.5, CONFIRM_RECT.position.y + 44.0), msg, TEXT)
	else:
		_tm(Vector2(CONFIRM_RECT.position.x + 20.0, CONFIRM_RECT.position.y + 38.0), msg, inner_w)
	_draw_big_button(CONFIRM_OK_RECT, RunFlowText.MENU_CONFIRM_OK)
	_draw_big_button(CONFIRM_CANCEL_RECT, RunFlowText.MENU_CONFIRM_CANCEL)


func _draw_big_button(r: Rect2, label: String) -> void:
	var hot := r.has_point(_last_mouse)
	_box(r, Color("5a4128") if hot else Color("302632"), GOLD if hot else BRONZE)
	_t(Vector2(r.position.x, r.position.y + floorf((r.size.y - 24.0) * 0.5)), label,
		GOLD if hot else TEXT, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
