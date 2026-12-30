# -*- coding: utf-8 -*-
## 装备商店：左侧横 3 竖 4 货架，右侧可滚动“我的装备”，买卖前确认。
class_name GearShopPanel960
extends PixelCanvas960

const PANEL_RECT := Rect2(148, 40, 652, 336)
const TOGGLE_RECT := Rect2(722, 49, 64, 24)
const COLLAPSED_RECT := Rect2(148, 40, 104, 28)
const SHELF_X0 := 160.0
const SHELF_Y0 := 92.0
const SHELF_COLS := 3
const CELL_W := 120.0
const CELL_H := 56.0
const CELL_GAP := 4.0
const MY_PANEL_RECT := Rect2(534.0, 90.0, 254.0, 238.0)
const MY_TITLE_POS := Vector2(540.0, 94.0)
const MY_VIEW_RECT := Rect2(536.0, 114.0, 246.0, 210.0)
const MY_BAR_RECT := Rect2(784.0, 114.0, 4.0, 210.0)
const MY_CELL_W := 121.0
const MY_CELL_H := 56.0
const MY_CELL_GAP := 4.0
const MY_ROW_H := 58.0
const MY_COLS := 2
const REFRESH_RECT := Rect2(160, 339, 150, 26)
const LEAVE_RECT := Rect2(656, 339, 130, 26)
const CONFIRM_RECT := Rect2(314.0, 128.0, 320.0, 160.0)
const CONFIRM_OK_RECT := Rect2(374.0, 244.0, 94.0, 28.0)
const CONFIRM_CANCEL_RECT := Rect2(482.0, 244.0, 94.0, 28.0)
const TOOLTIP_W := 250.0

var _collapsed := false
var _confirm: Dictionary = {}
var _my_entries: Array[Dictionary] = []
var _my_scroll := 0.0
var _my_clip: Control
var _my_canvas: GearScrollCanvas
var _overlay: GearScrollCanvas


func setup(battle: Node2D) -> void:
	super.setup(battle)
	_ensure_nodes()
	if _overlay != null:
		_overlay._asc = _asc
	if _my_canvas != null:
		_my_canvas._asc = _asc


func _process(_delta: float) -> void:
	if visible:
		var old := _last_mouse
		_update_mouse()
		if not _collapsed and _run != null:
			_rebuild_my_entries()
			_update_my_canvas()
		if _last_mouse != old:
			_queue_redraw_all()


func open_panel() -> void:
	_ensure_nodes()
	visible = true
	_collapsed = false
	_confirm = {}
	_my_scroll = 0.0
	_rebuild_my_entries()
	_last_mouse = Vector2.INF
	_update_my_canvas()
	_queue_redraw_all()


func close() -> void:
	visible = false
	_collapsed = false
	_confirm = {}
	_drag_clear()
	queue_redraw()


func is_collapsed() -> bool:
	return visible and _collapsed


func confirm_open() -> bool:
	return not _confirm.is_empty()


func confirm_payload() -> Dictionary:
	return _confirm.duplicate(true)


func confirm_message() -> String:
	if _confirm.is_empty():
		return ""
	var kind := str(_confirm.get("kind", ""))
	var id := str(_confirm.get("id", ""))
	var row := _equip_row(id)
	var nm := str(row.get("name_zh", id))
	if kind == "buy":
		return RunFlowText.GEAR_SHOP_CONFIRM_BUY % [int(_confirm.get("cost", 0)), nm]
	if kind == "sell":
		return RunFlowText.GEAR_SHOP_CONFIRM_SELL % [nm, int(_confirm.get("price", 0))]
	return ""


func confirm_wearer_text() -> String:
	if _confirm.is_empty() or str(_confirm.get("kind", "")) != "sell":
		return ""
	var wearer := str(_confirm.get("wearer", ""))
	if wearer == "":
		return ""
	return RunFlowText.GEAR_SHOP_CONFIRM_WEAR % wearer


func _drag_clear() -> void:
	pass


func card_rect(i: int) -> Rect2:
	var col := i % SHELF_COLS
	var row := int(float(i) / float(SHELF_COLS))
	return Rect2(SHELF_X0 + float(col) * (CELL_W + CELL_GAP),
		SHELF_Y0 + float(row) * (CELL_H + CELL_GAP), CELL_W, CELL_H)


func shelf_rect(i: int) -> Rect2:
	return card_rect(i)


func my_content_rect(i: int) -> Rect2:
	var col := i % MY_COLS
	var row := int(float(i) / float(MY_COLS))
	return Rect2(float(col) * (MY_CELL_W + MY_CELL_GAP),
		float(row) * MY_ROW_H, MY_CELL_W, MY_CELL_H)


func my_screen_rect(i: int) -> Rect2:
	var r := my_content_rect(i)
	return Rect2(MY_VIEW_RECT.position.x + r.position.x,
		MY_VIEW_RECT.position.y + r.position.y - _my_scroll, r.size.x, r.size.y)


func my_gear_entries() -> Array[Dictionary]:
	if _run == null:
		return []
	return _run.gear_sale_entries()


func card_tag(id: String) -> String:
	var row := _equip_row(id)
	var school := GearRules.school_of(id)
	var tag := str(row.get("rarity", ""))
	if school != "":
		tag = "%s · 适合 %s" % [tag, GearRules.school_label(school)]
	elif GearRules.tier_of(id) == "proto":
		tag = str(row.get("name_zh", tag))
	return tag


func my_scroll_max() -> float:
	var rows := int(ceil(float(_my_entries.size()) / float(MY_COLS)))
	var content_h := float(rows) * MY_ROW_H - (MY_ROW_H - MY_CELL_H)
	return maxf(0.0, content_h - MY_VIEW_RECT.size.y)


func my_scroll() -> float:
	return _my_scroll


func set_my_scroll(v: float) -> void:
	_my_scroll = clampf(v, 0.0, my_scroll_max())
	_update_my_canvas()
	_queue_redraw_all()


func _ensure_nodes() -> void:
	if _my_clip != null:
		return
	_my_clip = Control.new()
	_my_clip.name = "MyGearClip"
	_my_clip.clip_contents = true
	_my_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_my_clip.position = MY_VIEW_RECT.position
	_my_clip.size = MY_VIEW_RECT.size
	add_child(_my_clip)
	_my_canvas = GearScrollCanvas.new()
	_my_canvas.b = b
	_my_canvas._run = _run
	_my_canvas._asc = _asc
	_my_canvas.draw_callback = Callable(self, "_draw_my_gear")
	_my_clip.add_child(_my_canvas)
	_overlay = GearScrollCanvas.new()
	_overlay.name = "Overlay"
	_overlay.b = b
	_overlay._run = _run
	_overlay._asc = _asc
	_overlay.draw_callback = Callable(self, "_draw_overlay")
	add_child(_overlay)


func _update_my_canvas() -> void:
	if _my_canvas == null:
		return
	_my_scroll = clampf(_my_scroll, 0.0, my_scroll_max())
	_my_canvas.position = Vector2(0.0, -_my_scroll)
	_my_canvas.queue_redraw()


func _queue_redraw_all() -> void:
	queue_redraw()
	if _my_canvas != null:
		_my_canvas.queue_redraw()
	if _overlay != null:
		_overlay.queue_redraw()


func _rebuild_my_entries() -> void:
	if _run == null:
		_my_entries.clear()
		return
	# 店里能随时穿脱装备，先更新棋盘快照，否则同一件会列两次。
	if b != null and b.has_method("_snapshot_player_board"):
		b.call("_snapshot_player_board")
	_my_entries = _run.gear_sale_entries()
	_my_scroll = clampf(_my_scroll, 0.0, my_scroll_max())


func _draw_my_gear(c: GearScrollCanvas) -> void:
	if _my_entries.is_empty():
		c._t(Vector2(0.0, 20.0), RunFlowText.GEAR_SHOP_MY_EMPTY, MUTED, MY_VIEW_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	for i in _my_entries.size():
		var entry: Dictionary = _my_entries[i]
		var r := my_content_rect(i)
		var id := str(entry.get("id", ""))
		var row := _equip_row(id)
		var col := _equip_color_for(row)
		var sr := Rect2(MY_VIEW_RECT.position.x + r.position.x,
			MY_VIEW_RECT.position.y + r.position.y - _my_scroll, r.size.x, r.size.y)
		var hot := sr.has_point(_last_mouse) and MY_VIEW_RECT.has_point(_last_mouse)
		c._box(r, Color("2b2431") if hot else Color("1e1925"),
			col.lightened(0.15) if hot else col.darkened(0.15))
		var icon_pos := r.position + Vector2(4, 4)
		c._equip_icon(row, icon_pos, 32.0)
		var tx := r.position.x + 40.0
		var tw := r.size.x - 44.0
		c._t(Vector2(tx, r.position.y + 3.0), _fit_text(str(row.get("name_zh", id)), tw), TEXT, tw)
		var price_txt := RunFlowText.GEAR_SHOP_SELL_PRICE % int(entry.get("price", 0))
		c._t(Vector2(tx, r.position.y + 20.0), price_txt, GOLD, tw)
		var wearer := str(entry.get("wearer", ""))
		if wearer != "":
			c._t(Vector2(tx, r.position.y + 37.0),
				_fit_text(RunFlowText.GEAR_SHOP_MY_WEARER % wearer, tw), CYAN, tw)


func _draw() -> void:
	if _my_clip != null:
		_my_clip.visible = not _collapsed
	if not visible or _run == null:
		return
	if _collapsed:
		var hot := COLLAPSED_RECT.has_point(_last_mouse)
		_box(COLLAPSED_RECT, Color("302632"), GOLD if hot else BRONZE)
		_t(COLLAPSED_RECT.position + Vector2(0, 8), RunFlowText.GEAR_SHOP_COLLAPSED,
			GOLD if hot else TEXT, COLLAPSED_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_ensure_nodes()
	_panel(PANEL_RECT)
	_t(PANEL_RECT.position + Vector2(14, 6), RunFlowText.GEAR_SHOP_TITLE, GOLD, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	var visit := _run.gear_visit
	if not visit.is_empty():
		_t(PANEL_RECT.position + Vector2(14, 34), RunFlowText.GEAR_SHOP_VISIT % [
			int(visit.get("gold", 0)), int(visit.get("interest", 0))], MUTED)
	var hot_toggle := TOGGLE_RECT.has_point(_last_mouse)
	_box(TOGGLE_RECT, Color("2b2431"), GOLD if hot_toggle else BRONZE)
	_t(TOGGLE_RECT.position + Vector2(0, 6), RunFlowText.ROUTE_VIEW_BOARD,
		GOLD if hot_toggle else TEXT, TOGGLE_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	for i in _run.gear_shop.size():
		_draw_shelf_card(i)
	_box(MY_PANEL_RECT, Color("1c1721"), BRONZE)
	_t(MY_TITLE_POS, RunFlowText.GEAR_SHOP_MY_TITLE, GOLD)
	_button(REFRESH_RECT, RunFlowText.GEAR_SHOP_REFRESH, Economy.GEAR_SHOP_REFRESH_COST,
		false, _run.can_afford(Economy.GEAR_SHOP_REFRESH_COST))
	_button(LEAVE_RECT, RunFlowText.GEAR_SHOP_LEAVE, -1, false, true)
	_update_my_canvas()


func _draw_shelf_card(i: int) -> void:
	var item: Dictionary = _run.gear_shop[i]
	var id := str(item.get("id", ""))
	var row := _equip_row(id)
	var r := card_rect(i)
	var sold := bool(item.get("sold", false))
	var hot := r.has_point(_last_mouse) and not sold
	var col := _equip_color_for(row)
	if sold:
		_box(r, Color("1c1721"), Color("3a3138"))
	else:
		_box(r, col.darkened(0.72) if not hot else col.darkened(0.56),
			GOLD if hot else col.darkened(0.1))
	var icon_pos := r.position + Vector2(6, 12)
	_equip_icon(row, icon_pos, 32.0)
	if sold:
		draw_rect(Rect2(icon_pos, Vector2(32, 32)), Color(0.09, 0.08, 0.11, 0.58))
	var tx := r.position.x + 44.0
	var tw := r.size.x - 48.0
	_t(Vector2(tx, r.position.y + 12.0), _fit_text(str(row.get("name_zh", id)), tw),
		MUTED if sold else TEXT, tw)
	if sold:
		_t(Vector2(tx, r.position.y + 30.0), RunFlowText.GEAR_SHOP_SOLD, GOLD, tw)
	else:
		var cost := int(item.get("cost", 0))
		var pcol := GOLD if _run.can_afford(cost) else Color("ff7a5c")
		_t(Vector2(tx, r.position.y + 30.0), RunFlowText.ATLAS_PRICE % cost, pcol, tw)


func _tooltip_body(id: String) -> String:
	var row := _equip_row(id)
	var lines: Array[String] = []
	var meta := str(row.get("rarity", ""))
	var school := GearRules.school_of(id)
	if school != "":
		meta += " · 适合 " + GearRules.school_label(school)
	lines.append(meta)
	var tip := ""
	if b != null and b.has_method("_equip_tooltip_text"):
		tip = str(b.call("_equip_tooltip_text", row))
	if tip == "":
		tip = str(row.get("effect_zh", ""))
	var tip_lines := tip.split("\n")
	if not tip_lines.is_empty() and tip_lines[0].begins_with("【") and tip_lines[0].ends_with("】"):
		tip_lines.remove_at(0)
	for ln: String in tip_lines:
		if ln != "":
			lines.append(ln)
	var builds := GearRules.builds_into(id)
	var names: Array[String] = []
	for bid: String in builds:
		names.append(str(_equip_row(bid).get("name_zh", bid)))
	var btxt := RunFlowText.GEAR_SHOP_TOOLTIP_NONE if names.is_empty() else RunFlowText.GEAR_SHOP_TOOLTIP_SEP.join(names)
	lines.append(RunFlowText.GEAR_SHOP_TOOLTIP_BUILDS % btxt)
	return "\n".join(lines)


func _tooltip_for(c: PixelCanvas960, id: String, cell_rect: Rect2, prefer_left: bool = false) -> void:
	if id == "":
		return
	var row := _equip_row(id)
	var col := _equip_color_for(row)
	var body := _tooltip_body(id)
	var w := TOOLTIP_W
	var h := _wrap_h(body, w - 20.0) + 30.0
	var px := cell_rect.end.x + 8.0
	if prefer_left:
		px = cell_rect.position.x - w - 8.0
	px = clampf(px, PANEL_RECT.position.x + 4.0, PANEL_RECT.end.x - w - 4.0)
	var py_max := maxf(PANEL_RECT.position.y + 4.0, PANEL_RECT.end.y - h - 4.0)
	var py := clampf(cell_rect.position.y, PANEL_RECT.position.y + 4.0, py_max)
	c._tooltip(Vector2(px, py), str(row.get("name_zh", id)), col.lightened(0.2), body, w)


func _hover_shelf_index() -> int:
	if _collapsed or not _confirm.is_empty():
		return -1
	if not PANEL_RECT.has_point(_last_mouse):
		return -1
	for i in _run.gear_shop.size():
		if card_rect(i).has_point(_last_mouse):
			return i
	return -1


func _hover_my_index() -> int:
	if _collapsed or not _confirm.is_empty():
		return -1
	if not MY_VIEW_RECT.has_point(_last_mouse):
		return -1
	for i in _my_entries.size():
		if my_screen_rect(i).has_point(_last_mouse):
			return i
	return -1


func _draw_overlay(c: GearScrollCanvas) -> void:
	if _collapsed:
		return
	var mx := my_scroll_max()
	if mx > 0.0:
		var content_h := MY_VIEW_RECT.size.y + mx
		var th := maxf(24.0, MY_BAR_RECT.size.y * MY_BAR_RECT.size.y / content_h)
		var ty := MY_BAR_RECT.position.y + (_my_scroll / mx) * (MY_BAR_RECT.size.y - th)
		c.draw_rect(MY_BAR_RECT, Color(1, 1, 1, 0.06))
		c.draw_rect(Rect2(MY_BAR_RECT.position.x, ty, MY_BAR_RECT.size.x, th), GOLD.darkened(0.15))
	if not _confirm.is_empty():
		c.draw_rect(PANEL_RECT, Color(0.05, 0.04, 0.07, 0.62))
		c._panel(CONFIRM_RECT, INK, GOLD)
		var msg := confirm_message()
		var wearer := confirm_wearer_text()
		var text := msg if wearer == "" else msg + "\n" + wearer
		c._tm(Vector2(CONFIRM_RECT.position.x + 14.0, CONFIRM_RECT.position.y + 18.0),
			text, CONFIRM_RECT.size.x - 28.0, TEXT)
		c._button(CONFIRM_OK_RECT, RunFlowText.GEAR_SHOP_CONFIRM_OK, -1, false, true)
		c._button(CONFIRM_CANCEL_RECT, RunFlowText.GEAR_SHOP_CONFIRM_CANCEL, -1, false, true)
		return
	var hi := _hover_shelf_index()
	if hi >= 0 and hi < _run.gear_shop.size():
		var item: Dictionary = _run.gear_shop[hi]
		var cid := str(item.get("id", ""))
		if cid != "":
			_tooltip_for(c, cid, card_rect(hi))
			return
	var mi := _hover_my_index()
	if mi >= 0 and mi < _my_entries.size():
		_tooltip_for(c, str(_my_entries[mi].get("id", "")), my_screen_rect(mi), true)


func _click_shelf(i: int) -> void:
	if i < 0 or i >= _run.gear_shop.size():
		return
	var item: Dictionary = _run.gear_shop[i]
	if bool(item.get("sold", false)):
		return
	var id := str(item.get("id", ""))
	var cost := int(item.get("cost", 0))
	if not _run.can_afford(cost):
		if b != null and b.has_method("_error_hint"):
			b.call("_error_hint", RunFlowText.GEAR_SHOP_NO_GOLD)
		_sfx_ui("ui_error")
		return
	_confirm = {"kind": "buy", "index": i, "id": id, "cost": cost}
	_sfx_ui("ui_click")
	_queue_redraw_all()


func _click_my(i: int) -> void:
	_rebuild_my_entries()
	if i < 0 or i >= _my_entries.size():
		return
	var e: Dictionary = _my_entries[i]
	_confirm = {"kind": "sell", "index": i, "id": str(e.get("id", "")),
		"price": int(e.get("price", 0)), "wearer": str(e.get("wearer", "")),
		"where": str(e.get("where", ""))}
	_sfx_ui("ui_click")
	_queue_redraw_all()


func _cancel_confirm() -> void:
	if _confirm.is_empty():
		return
	_confirm = {}
	_sfx_ui("ui_click")
	_queue_redraw_all()


func _accept_confirm() -> void:
	if _confirm.is_empty():
		return
	var p := _confirm.duplicate(true)
	_confirm = {}
	var reason := ""
	if str(p.get("kind", "")) == "buy":
		reason = _run.buy_gear(int(p.get("index", -1)))
		if reason == "":
			_sfx_ui("ui_buy")
			if b != null and b.has_method("_save_run"):
				b.call("_save_run")
	elif str(p.get("kind", "")) == "sell":
		if b != null and b.has_method("_gear_sell"):
			reason = str(b.call("_gear_sell", int(p.get("index", -1))))
		else:
			reason = _run.sell_gear(int(p.get("index", -1)))
			if reason == "" and b != null and b.has_method("_save_run"):
				b.call("_save_run")
		if reason == "":
			_sfx_ui("ui_sell")
	if reason != "":
		if b != null and b.has_method("_error_hint"):
			b.call("_error_hint", reason)
		_sfx_ui("ui_error")
	_rebuild_my_entries()
	_update_my_canvas()
	_queue_redraw_all()


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventKey:
		if _confirm.is_empty():
			return false
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				_accept_confirm()
				return true
			if key.keycode == KEY_ESCAPE:
				_cancel_confirm()
				return true
		return true
	if not (event is InputEventMouseButton):
		return false
	var mb := event as InputEventMouseButton
	var pos := mb.position
	_last_mouse = pos
	if not _confirm.is_empty():
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if CONFIRM_OK_RECT.has_point(pos):
				_accept_confirm()
			elif CONFIRM_CANCEL_RECT.has_point(pos):
				_cancel_confirm()
		return true
	if _collapsed:
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and COLLAPSED_RECT.has_point(pos):
			_collapsed = false
			_rebuild_my_entries()
			_update_my_canvas()
			_sfx_ui("ui_click")
			_queue_redraw_all()
			return true
		return false
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if not mb.pressed:
			return true
		if MY_VIEW_RECT.has_point(pos) or MY_BAR_RECT.grow(4.0).has_point(pos):
			var dir := -1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			set_my_scroll(_my_scroll + dir * 58.0)
			return true
		return PANEL_RECT.has_point(pos)
	if not PANEL_RECT.has_point(pos):
		return false
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return true
	if TOGGLE_RECT.has_point(pos):
		_collapsed = true
		_sfx_ui("ui_click")
		_queue_redraw_all()
		return true
	if REFRESH_RECT.has_point(pos):
		var reason := _run.refresh_gear_shop()
		if reason != "":
			if b != null and b.has_method("_error_hint"):
				b.call("_error_hint", reason)
			_sfx_ui("ui_error")
		else:
			_sfx_ui("ui_reroll")
			if b != null and b.has_method("_save_run"):
				b.call("_save_run")
			_rebuild_my_entries()
			_queue_redraw_all()
		return true
	if LEAVE_RECT.has_point(pos):
		if b != null:
			b.call("_on_gear_shop_leave")
		return true
	for i in _run.gear_shop.size():
		if card_rect(i).has_point(pos):
			_click_shelf(i)
			return true
	if MY_VIEW_RECT.has_point(pos):
		_rebuild_my_entries()
		for i in _my_entries.size():
			if my_screen_rect(i).has_point(pos):
				_click_my(i)
				return true
	return true
