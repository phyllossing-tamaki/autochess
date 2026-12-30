# -*- coding: utf-8 -*-
## 通用 3 选 1 面板：只显示卡片并返回选择，不碰 RunState / 装备规则。
class_name ChoicePanel960
extends PixelCanvas960

signal chosen(index: int)
signal skipped()
## 提示条上点了“确定”。
signal confirmed()

const PANEL_RECT := Rect2(148, 40, 652, 336)
const TOGGLE_RECT := Rect2(722, 49, 64, 24)
const COLLAPSED_RECT := Rect2(148, 40, 104, 28)
const SKIP_RECT := Rect2(590, 49, 120, 24)
## 提示条：选棋盘、备战席或背包里的东西时，面板收成这一条，下面全都看得见、点得到。
const PROMPT_RECT := Rect2(148, 36, 652, 46)
const PROMPT_OK_RECT := Rect2(662, 47, 64, 24)
const PROMPT_BACK_RECT := Rect2(732, 47, 60, 24)
const CARD_X0 := 160.0
const CARD_Y := 80.0
const CARD_W := 204.0
const CARD_H := 288.0
const CARD_GAP := 8.0
const OFF_COLOR := Color("857a7a")

var _title := ""
var _cards: Array[Dictionary] = []
var _skip_text := ""
var _collapsed := false
var _collapsed_text := ""
var _subtitle := ""
## 模态：展开和收起时都不让点击漏给别处。事件和休息处不是模态，还能买人、换装备。
var _modal := true
var _prompt := false
var _prompt_text := ""
var _ok_text := ""
var _ok_ready := false


func _process(_delta: float) -> void:
	if visible:
		_update_mouse()


func open(title: String, cards: Array, skip_text: String, subtitle: String = "",
		collapsed_text: String = RunFlowText.CHOICE_COLLAPSED, modal: bool = true) -> void:
	_title = title
	_subtitle = subtitle
	_collapsed_text = collapsed_text
	_modal = modal
	_prompt = false
	set_cards(cards)
	_skip_text = skip_text
	_collapsed = false
	visible = true
	_last_mouse = Vector2.INF
	queue_redraw()


## 收成提示条：title 是选了哪一项，text 是接下来点哪里或已经选了谁。
func open_prompt(title: String, text: String, ok_text: String, ok_ready: bool) -> void:
	_title = title
	_prompt_text = text
	_ok_text = ok_text
	_ok_ready = ok_ready
	_prompt = true
	_collapsed = false
	visible = true
	queue_redraw()


func is_prompt() -> bool:
	return visible and _prompt


## 只换卡片内容（能不能选变了），收起状态和鼠标不动。
func set_cards(cards: Array) -> void:
	_cards.clear()
	for raw: Variant in cards:
		if raw is Dictionary:
			_cards.append((raw as Dictionary).duplicate())
	queue_redraw()


func close() -> void:
	visible = false
	_collapsed = false
	_prompt = false
	queue_redraw()


func is_collapsed() -> bool:
	return visible and _collapsed


func card_rect(i: int) -> Rect2:
	return Rect2(CARD_X0 + float(i) * (CARD_W + CARD_GAP), CARD_Y, CARD_W, CARD_H)


func card_count() -> int:
	return _cards.size()


func _hover_index(pos: Vector2) -> int:
	if not visible or _collapsed:
		return -1
	if _prompt:
		return 3 if PROMPT_OK_RECT.has_point(pos) else (4 if PROMPT_BACK_RECT.has_point(pos) else -1)
	if TOGGLE_RECT.has_point(pos):
		return 1
	if _skip_text != "" and SKIP_RECT.has_point(pos):
		return 2
	for i in _cards.size():
		if card_rect(i).has_point(pos):
			return 10 + i
	return -1


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if not (event is InputEventMouseButton):
		return false
	var mb := event as InputEventMouseButton
	if _prompt:
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if PROMPT_OK_RECT.has_point(mb.position):
				confirmed.emit()
				return true
			if PROMPT_BACK_RECT.has_point(mb.position):
				skipped.emit()
				return true
		return PROMPT_RECT.has_point(mb.position)
	if _collapsed:
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed \
				and COLLAPSED_RECT.has_point(mb.position):
			_collapsed = false
			_sfx_ui("ui_click")
			queue_redraw()
			return true
		return _modal
	if not _modal and not PANEL_RECT.has_point(mb.position):
		return false
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if TOGGLE_RECT.has_point(mb.position):
			_collapsed = true
			_sfx_ui("ui_click")
			queue_redraw()
			return true
		if _skip_text != "" and SKIP_RECT.has_point(mb.position):
			skipped.emit()
			return true
		for i in _cards.size():
			if card_rect(i).has_point(mb.position):
				chosen.emit(i)
				return true
	# 模态时面板外的点击也不漏给棋盘；不是模态时只吃面板范围内的。
	return true


func _draw() -> void:
	if not visible:
		return
	if _prompt:
		_draw_prompt()
		return
	if _collapsed:
		var hot := COLLAPSED_RECT.has_point(_last_mouse)
		_box(COLLAPSED_RECT, Color("302632"), GOLD if hot else BRONZE)
		_t(COLLAPSED_RECT.position + Vector2(0, 8), _collapsed_text,
			GOLD if hot else TEXT, COLLAPSED_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_panel(PANEL_RECT)
	_t(PANEL_RECT.position + Vector2(14, 12), _title, TEXT, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	if _subtitle != "":
		_t(PANEL_RECT.position + Vector2(14.0 + _tw(_title, 24) + 14.0, 20), _subtitle, GOLD)
	if _skip_text != "":
		var shot := SKIP_RECT.has_point(_last_mouse)
		_box(SKIP_RECT, Color("2b2431"), GOLD if shot else BRONZE)
		_t(SKIP_RECT.position + Vector2(0, 6), _skip_text, GOLD if shot else TEXT,
			SKIP_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var hot_toggle := TOGGLE_RECT.has_point(_last_mouse)
	_box(TOGGLE_RECT, Color("2b2431"), GOLD if hot_toggle else BRONZE)
	_t(TOGGLE_RECT.position + Vector2(0, 6), RunFlowText.ROUTE_VIEW_BOARD,
		GOLD if hot_toggle else TEXT, TOGGLE_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	for i in _cards.size():
		_draw_card(i)


func _draw_prompt() -> void:
	_panel(PROMPT_RECT, INK, GOLD)
	var at := PROMPT_RECT.position + Vector2(12, 7)
	var w := PROMPT_OK_RECT.position.x - at.x - 10.0
	_t(at, _fit_text(_title, w), MUTED)
	_t(at + Vector2(0, 18), _fit_text(_prompt_text, w), GOLD if _ok_ready else TEXT)
	var ok_hot := _ok_ready and PROMPT_OK_RECT.has_point(_last_mouse)
	_box(PROMPT_OK_RECT, Color("8a3226") if _ok_ready else Color("302632"),
		GOLD if ok_hot else (BRONZE_HI if _ok_ready else BRONZE))
	_t(PROMPT_OK_RECT.position + Vector2(0, 6), _ok_text, TEXT if _ok_ready else OFF_COLOR,
		PROMPT_OK_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var back_hot := PROMPT_BACK_RECT.has_point(_last_mouse)
	_box(PROMPT_BACK_RECT, Color("2b2431"), GOLD if back_hot else BRONZE)
	_t(PROMPT_BACK_RECT.position + Vector2(0, 6), RunFlowText.VISIT_BACK, GOLD if back_hot else TEXT,
		PROMPT_BACK_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_card(i: int) -> void:
	var card: Dictionary = _cards[i]
	var r := card_rect(i)
	var off := bool(card.get("disabled", false))
	var col: Color = OFF_COLOR if off else card.get("color", TEXT)
	var body_col: Color = OFF_COLOR if off else TEXT
	var hot := not off and r.has_point(_last_mouse)
	_panel(r, INK_SOFT, GOLD if hot else col.darkened(0.15))
	var row: Dictionary = card.get("icon_row", {}) if card.get("icon_row", {}) is Dictionary else {}
	if not row.is_empty():
		_equip_icon(row, r.position + Vector2(12, 12), 32.0)
	var badge := str(card.get("badge", ""))
	if badge != "":
		_badge(Rect2(r.position + Vector2(12, 12), Vector2(32, 32)), badge, col, 24)
	var name_x := r.position.x + (56.0 if not row.is_empty() or badge != "" else 12.0)
	_t(Vector2(name_x, r.position.y + 10.0), _fit_text(str(card.get("name", "")), r.end.x - name_x - 10.0),
		col.lightened(0.2), -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	var tag := str(card.get("tag", ""))
	if tag != "":
		_t(r.position + Vector2(12, 52), _fit_text(tag, r.size.x - 24.0), MUTED)
	var body := _wrap_text(str(card.get("body", "")), r.size.x - 24.0)
	_tm(r.position + Vector2(12, 72), body, r.size.x - 24.0, body_col)
	var extra_y := r.position.y + 72.0 + _wrap_h(body, r.size.x - 24.0) + 10.0
	var bonus := str(card.get("bonus", ""))
	if bonus != "":
		_t(Vector2(r.position.x + 12.0, extra_y), bonus, col if off else GOLD)
		extra_y += 18.0
	var note := _wrap_text(str(card.get("note", "")), r.size.x - 24.0)
	if note != "":
		_tm(Vector2(r.position.x + 12.0, extra_y), note, r.size.x - 24.0, BACKLASH_FLOAT_COLOR)
	var tex: Texture2D = card.get("tex", null)
	if tex != null:
		var at := Vector2(r.position.x + floorf((r.size.x - 64.0) * 0.5), r.end.y - 72.0)
		draw_texture_rect(tex, Rect2(at, Vector2(64, 64)), false, Color(0.45, 0.42, 0.45) if off else Color.WHITE)
