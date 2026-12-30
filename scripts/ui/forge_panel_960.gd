# -*- coding: utf-8 -*-
## 锻造台：两件材料 -> 优质/传说/转职/王冠；规则与价格全部来自 RunState / GearRules / Economy。
class_name ForgePanel960
extends PixelCanvas960

const PANEL_RECT := Rect2(148, 40, 652, 336)
const MAT1_RECT := Rect2(160, 74, 48, 48)
const MAT2_RECT := Rect2(222, 74, 48, 48)
const CAND_X0 := 160.0
const CAND_Y := 155.0
const CAND_W := 200.0
const CAND_H := 181.0
const CAND_GAP := 13.0
const CROWN_X0 := 160.0
const CROWN_Y0 := 154.0
const CROWN_W := 310.0
const CROWN_H := 38.0
const CROWN_STEP_Y := 40.0
const CROWN_GAP_X := 6.0
const CONFIRM_RECT := Rect2(160, 344, 100, 24)
const REFRESH_RECT := Rect2(270, 344, 150, 24)
const ATLAS_RECT := Rect2(430, 344, 90, 24)
const CLOSE_RECT := Rect2(696, 344, 90, 24)
const KEEP_X0 := 476.0
const KEEP_Y := 78.0
const KEEP_W := 150.0
const KEEP_H := 40.0
const KEEP_GAP := 8.0

var _mat1 := ""
var _mat2 := ""
var _selected := ""
## 休息处的安心锻造：不花金币，留下 _keep 那件材料，不能做王冠。
var _rest := false
var _keep := ""


func _process(_delta: float) -> void:
	if visible:
		if _sync_inventory():
			queue_redraw()
		_update_mouse()


func open(eqp_id: String = "", rest: bool = false) -> void:
	_rest = rest
	_keep = ""
	_mat1 = ""
	_mat2 = ""
	_selected = ""
	if eqp_id != "" and _run != null and _run.inventory.count(eqp_id) > 0:
		_mat1 = eqp_id
	visible = true
	_last_mouse = Vector2.INF
	queue_redraw()


func close() -> void:
	visible = false
	_rest = false
	_keep = ""
	_mat1 = ""
	_mat2 = ""
	_selected = ""
	queue_redraw()


func is_rest_mode() -> bool:
	return _rest


## 安心锻造能留下的材料；材料没放齐时为空。
func keep_ids() -> Array[String]:
	if not _rest or _run == null or _mat1 == "" or _mat2 == "":
		return []
	return _run.rest_keep_options(_mat1, _mat2)


func keep_rect(i: int) -> Rect2:
	return Rect2(KEEP_X0 + float(i) * (KEEP_W + KEEP_GAP), KEEP_Y, KEEP_W, KEEP_H)


func keep_id() -> String:
	return _keep


func material_ids() -> Array[String]:
	return [_mat1, _mat2]


func selected_id() -> String:
	return _selected


func is_crown_mode() -> bool:
	return not _rest and _mat1 != "" and GearRules.tier_of(_mat1) == "legend"


func _sync_inventory() -> bool:
	if _run == null:
		return false
	var changed := false
	if _mat1 != "" and _run.inventory.count(_mat1) <= 0:
		_mat1 = ""
		changed = true
	if _mat2 != "":
		var need := 2 if _mat2 == _mat1 else 1
		if _run.inventory.count(_mat2) < need:
			_mat2 = ""
			changed = true
	if changed:
		_selected = ""
		_sync_keep()
	return changed


## 只有 1 件能留时直接替玩家选上。
func _sync_keep() -> void:
	var ids := keep_ids()
	if ids.size() == 1:
		_keep = ids[0]
	elif not ids.has(_keep):
		_keep = ""


## 点击背包装备/拖到面板：放入空材料格；数量不能超过背包真有的件数。
func add_material(eqp_id: String) -> bool:
	if not visible or _run == null:
		return false
	_sync_inventory()
	if eqp_id == "" or _run.inventory.count(eqp_id) <= 0:
		return false
	var used := 0
	if _mat1 == eqp_id:
		used += 1
	if _mat2 == eqp_id:
		used += 1
	if used >= _run.inventory.count(eqp_id):
		return false
	if _rest and GearRules.tier_of(eqp_id) == "legend":
		b.call("_error_hint", RunFlowText.FORGE_REST_NO_CROWN)
		return false
	if _mat1 == "":
		_mat1 = eqp_id
		if is_crown_mode():
			_mat2 = ""
	elif not is_crown_mode() and _mat2 == "":
		_mat2 = eqp_id
	else:
		return false
	_selected = ""
	_after_material_change()
	return true


func _after_material_change() -> void:
	_sync_keep()
	if _mat1 != "" and _mat2 != "" and not is_crown_mode():
		# 提前算好并写进 forge_cache，关掉再开/读档后候选不变。
		_run.pair_options(_mat1, _mat2)
	if b != null and b.has_method("_save_run"):
		b.call("_save_run")
	queue_redraw()


func candidate_ids() -> Array[String]:
	if not visible or _run == null:
		return []
	_sync_inventory()
	if is_crown_mode():
		return _run.crown_options()
	if _mat1 == "" or _mat2 == "":
		return []
	var kind := GearRules.pair_kind(_mat1, _mat2)
	if kind == "":
		return []
	return _run.pair_options(_mat1, _mat2)


func crown_ids() -> Array[String]:
	if not is_crown_mode():
		return []
	return _run.crown_options()


func candidate_rect(i: int) -> Rect2:
	return Rect2(CAND_X0 + float(i) * (CAND_W + CAND_GAP), CAND_Y, CAND_W, CAND_H)


func crown_rect(i: int) -> Rect2:
	var col := i % 2
	var row := int(i / 2.0)
	return Rect2(CROWN_X0 + float(col) * (CROWN_W + CROWN_GAP_X),
		CROWN_Y0 + float(row) * CROWN_STEP_Y, CROWN_W, CROWN_H)


func target_info() -> Dictionary:
	if not visible or _run == null:
		return {"label": "", "cost": -1}
	_sync_inventory()
	if is_crown_mode():
		return {"label": RunFlowText.FORGE_TARGET_CROWN, "cost": Economy.GEAR_CROWN_COST}
	if _mat1 == "" or _mat2 == "":
		return {"label": "", "cost": -1}
	var kind := GearRules.pair_kind(_mat1, _mat2)
	match kind:
		"quality":
			return {"label": RunFlowText.FORGE_TARGET_QUALITY, "cost": _run.pair_cost(_mat1, _mat2)}
		"legend":
			return {"label": RunFlowText.FORGE_TARGET_LEGEND, "cost": _run.pair_cost(_mat1, _mat2)}
		"transform":
			return {"label": RunFlowText.FORGE_TARGET_TRANSFORM, "cost": _run.pair_cost(_mat1, _mat2)}
	return {"label": "", "cost": -1}


func reason_text() -> String:
	if not visible or _run == null:
		return ""
	_sync_inventory()
	if is_crown_mode():
		var ids := _run.crown_options()
		if ids.is_empty():
			return ""
		var target := _selected if ids.has(_selected) else str(ids[0])
		return _run.crown_check(_mat1, target)
	if _mat1 == "" and _mat2 == "":
		return RunFlowText.FORGE_EMPTY_HINT
	if _mat1 == "" or _mat2 == "":
		return RunFlowText.FORGE_ONE_MATERIAL_HINT
	if _rest:
		var reason := _run.rest_pair_check(_mat1, _mat2)
		return RunFlowText.FORGE_KEEP_HINT if reason == "" and _keep == "" else reason
	return _run.pair_check(_mat1, _mat2)


func _click_slot(which: int) -> void:
	if which == 1:
		if _mat1 == "":
			return
		_mat1 = ""
		_selected = ""
	else:
		if is_crown_mode() or _mat2 == "":
			return
		_mat2 = ""
		_selected = ""
	_sfx_ui("ui_click")
	_after_material_change()


func _select_candidate(id: String) -> void:
	if id == "":
		return
	_selected = id
	_sfx_ui("ui_click")
	queue_redraw()


func _click_refresh() -> void:
	if is_crown_mode() or _mat1 == "" or _mat2 == "":
		b.call("_error_hint", RunFlowText.FORGE_NO_REFRESH)
		return
	var reason := _run.refresh_pair(_mat1, _mat2)
	if reason != "":
		b.call("_error_hint", reason)
		return
	_selected = ""
	_sfx_ui("ui_reroll")
	if b.has_method("_save_run"):
		b.call("_save_run")
	queue_redraw()


func _click_confirm() -> void:
	if _selected == "":
		b.call("_error_hint", RunFlowText.FORGE_PICK_CANDIDATE)
		return
	var reason := ""
	if _rest:
		reason = _run.rest_forge(_mat1, _mat2, _selected, _keep)
	elif is_crown_mode():
		reason = _run.forge_crown(_mat1, _selected)
	else:
		reason = _run.forge_pair(_mat1, _mat2, _selected)
	if reason != "":
		b.call("_error_hint", reason)
		return
	var made := _selected
	_mat1 = ""
	_mat2 = ""
	_selected = ""
	_sfx_ui("ui_buy")
	var row: Dictionary = _equip_row(made)
	var nm := str(row.get("name_zh", made))
	if b.has_method("_show_hint"):
		b.call("_show_hint", RunFlowText.FORGE_SUCCESS % nm)
	if b.has_method("_clamp_inventory_page"):
		b.call("_clamp_inventory_page")
	if b.get("_info_panel") != null and b.get("_info_panel").visible:
		b.call("_refresh_info")
	if _rest:
		b.call("_on_rest_forged")
	if b.has_method("_save_run"):
		b.call("_save_run")
	queue_redraw()


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if not (event is InputEventMouseButton):
		return false
	var mb := event as InputEventMouseButton
	if not PANEL_RECT.has_point(mb.position):
		return false
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return true
	_sync_inventory()
	var pos := mb.position
	if MAT1_RECT.has_point(pos):
		_click_slot(1)
		return true
	if MAT2_RECT.has_point(pos):
		_click_slot(2)
		return true
	if CLOSE_RECT.has_point(pos):
		_sfx_ui("ui_click")
		b.call("_close_forge")
		return true
	if ATLAS_RECT.has_point(pos):
		_sfx_ui("ui_click")
		b.call("_open_atlas")
		return true
	if REFRESH_RECT.has_point(pos):
		_click_refresh()
		return true
	if CONFIRM_RECT.has_point(pos):
		_click_confirm()
		return true
	var keeps := keep_ids()
	for i in keeps.size():
		if keep_rect(i).has_point(pos):
			_keep = keeps[i]
			_sfx_ui("ui_click")
			queue_redraw()
			return true
	var ids := candidate_ids()
	if is_crown_mode():
		for i in ids.size():
			if crown_rect(i).has_point(pos):
				_select_candidate(ids[i])
				return true
	else:
		for i in mini(ids.size(), 3):
			if candidate_rect(i).has_point(pos):
				_select_candidate(ids[i])
				return true
	return true


func _hover_index(pos: Vector2) -> int:
	if not visible:
		return -1
	if CLOSE_RECT.has_point(pos):
		return 2
	if ATLAS_RECT.has_point(pos):
		return 3
	if REFRESH_RECT.has_point(pos):
		return 4
	if CONFIRM_RECT.has_point(pos):
		return 5
	if MAT1_RECT.has_point(pos):
		return 6
	if MAT2_RECT.has_point(pos):
		return 7
	for i in keep_ids().size():
		if keep_rect(i).has_point(pos):
			return 10 + i
	var ids := candidate_ids()
	if is_crown_mode():
		for i in ids.size():
			if crown_rect(i).has_point(pos):
				return 20 + i
	else:
		for i in mini(ids.size(), 3):
			if candidate_rect(i).has_point(pos):
				return 20 + i
	return -1


func _hovered_equip() -> Dictionary:
	if not visible or _run == null:
		return {}
	if MAT1_RECT.has_point(_last_mouse) and _mat1 != "":
		return _equip_row(_mat1)
	if not is_crown_mode() and MAT2_RECT.has_point(_last_mouse) and _mat2 != "":
		return _equip_row(_mat2)
	var ids := candidate_ids()
	if is_crown_mode():
		for i in ids.size():
			if crown_rect(i).has_point(_last_mouse):
				return _equip_row(ids[i])
	else:
		for i in mini(ids.size(), 3):
			if candidate_rect(i).has_point(_last_mouse):
				return _equip_row(ids[i])
	return {}


func _draw() -> void:
	if not visible or _run == null:
		return
	_sync_inventory()
	_panel(PANEL_RECT)
	_t(PANEL_RECT.position + Vector2(14, 6),
		RunFlowText.FORGE_REST_TITLE if _rest else RunFlowText.FORGE_TITLE, GOLD, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_draw_slots()
	_draw_target()
	_draw_keep()
	var reason := reason_text()
	var reason_y := 141.0
	if reason != "":
		_t(Vector2(PANEL_RECT.position.x + 14, reason_y), _fit_text(reason, PANEL_RECT.size.x - 28.0),
			GOLD if _mat1 != "" and _mat2 != "" else MUTED)
	if is_crown_mode():
		_draw_crowns()
	else:
		_draw_candidates()
	_draw_buttons()
	_draw_hover_tooltip()


func _draw_slots() -> void:
	var slots: Array = [[MAT1_RECT, _mat1], [MAT2_RECT, _mat2]]
	for idx in slots.size():
		var rect: Rect2 = slots[idx][0]
		var eqp_id := str(slots[idx][1])
		var hot := rect.has_point(_last_mouse)
		if idx == 1 and is_crown_mode():
			_box(rect, Color("2b2431"), Color("c48cff"))
			draw_rect(Rect2(rect.position + Vector2(18, 10), Vector2(12, 12)), Color("c48cff"))
			draw_rect(Rect2(rect.position + Vector2(21, 7), Vector2(6, 18)), Color("e5c8ff"))
			var cnt := _run.abyss_cores
			var cs := "×%d" % cnt
			var cw := _tw(cs)
			draw_rect(Rect2(rect.end.x - cw - 5.0, rect.end.y - 15.0, cw + 4.0, 13.0), Color("171420"))
			_t(Vector2(rect.end.x - cw - 3.0, rect.end.y - 15.0), cs, GOLD if cnt > 0 else Color("ff7a5c"))
			_t(Vector2(rect.position.x, rect.end.y + 2.0), RunFlowText.FORGE_CORE_NAME,
				MUTED, rect.size.x + 10.0)
			continue
		if eqp_id == "":
			_box(rect, Color("221c28"), GOLD if hot else Color("4b3f45"))
			draw_rect(Rect2(rect.position.x + 23, rect.position.y + 12, 2, 24), Color("5a5058"))
			draw_rect(Rect2(rect.position.x + 12, rect.position.y + 23, 24, 2), Color("5a5058"))
			continue
		var row: Dictionary = _equip_row(eqp_id)
		_box(rect, Color("2b2431"), GOLD if hot else _equip_color_for(row))
		_equip_icon(row, rect.position + Vector2(8, 8), 32.0)
		_t(Vector2(rect.position.x, rect.end.y + 2.0),
			_fit_text(str(row.get("name_zh", eqp_id)), rect.size.x + 8.0), TEXT)


func _draw_target() -> void:
	var info := target_info()
	var tx := 288.0
	var ty := 82.0
	var label := str(info.get("label", ""))
	if label == "":
		_t(Vector2(tx, ty), RunFlowText.FORGE_RESULT_UNKNOWN, MUTED, -1,
			HORIZONTAL_ALIGNMENT_LEFT, false, 24)
		return
	_t(Vector2(tx, ty), RunFlowText.FORGE_RESULT_FORMAT % label, GOLD, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	var cost := int(info.get("cost", -1))
	if _rest:
		_t(Vector2(tx, ty + 34.0), RunFlowText.FORGE_FREE, GREEN)
	elif cost >= 0:
		_t(Vector2(tx, ty + 34.0), RunFlowText.FORGE_PRICE % cost,
			GOLD if _run.can_afford(cost) else Color("ff7a5c"))


func _draw_keep() -> void:
	var ids := keep_ids()
	if ids.is_empty():
		return
	_t(Vector2(KEEP_X0 - 40.0, KEEP_Y + 14.0), RunFlowText.FORGE_KEEP, TEXT)
	for i in ids.size():
		var r := keep_rect(i)
		var on := ids[i] == _keep
		var row := _equip_row(ids[i])
		_box(r, Color("5a4128") if on else Color("302632"), GOLD if on or r.has_point(_last_mouse) else BRONZE)
		_equip_icon(row, r.position + Vector2(4, 4), 32.0)
		_t(r.position + Vector2(42, 14), _fit_text(str(row.get("name_zh", ids[i])), KEEP_W - 48.0), GOLD if on else TEXT)


func candidate_tag(id: String) -> String:
	var row: Dictionary = _equip_row(id)
	var tag := str(row.get("rarity", ""))
	var tier := GearRules.tier_of(id)
	if tier == "quality" or tier == "legend" or tier == "mythic":
		var school := GearRules.school_of(id)
		if school != "":
			tag = "%s · 适合 %s" % [tag, GearRules.school_label(school)]
	elif tier == "proto":
		tag = str(row.get("name_zh", ""))
	return tag


func _draw_candidates() -> void:
	var ids := candidate_ids()
	for i in mini(ids.size(), 3):
		var id := ids[i]
		var row: Dictionary = _equip_row(id)
		var r := candidate_rect(i)
		var hot := r.has_point(_last_mouse)
		var selected := id == _selected
		var col := _equip_color_for(row)
		_panel(r, INK_SOFT, GOLD if selected or hot else col.darkened(0.15))
		_equip_icon(row, r.position + Vector2(8, 8), 32.0)
		_t(Vector2(r.position.x + 44.0, r.position.y + 8.0),
			_fit_text(str(row.get("name_zh", id)), r.size.x - 50.0),
			col.lightened(0.2), -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
		_t(r.position + Vector2(8, 42), candidate_tag(id), MUTED, r.size.x - 16.0)
		# 稀有度已经写在小字里，正文不再重复。
		var body := str(b.call("_equip_tooltip_text", row)).trim_prefix("【%s】\n" % str(row.get("rarity", "")))
		var body_w := r.size.x - 16.0
		var body_h := r.size.y - 62.0
		_tm(r.position + Vector2(8, 58), _fit_multiline(body, body_w, body_h), body_w)


func _draw_crowns() -> void:
	var ids := crown_ids()
	for i in ids.size():
		var id := ids[i]
		var row: Dictionary = _equip_row(id)
		var r := crown_rect(i)
		var hot := r.has_point(_last_mouse)
		var selected := id == _selected
		var col := _equip_color_for(row)
		_box(r, Color("2b2431") if not (selected or hot) else Color("3a2f3a"),
			GOLD if selected or hot else col.darkened(0.1))
		var school := GearRules.school_of(id)
		var title := str(row.get("name_zh", id))
		if school != "":
			title += " · 适合 " + GearRules.school_label(school)
		if id == "EQP_044":
			title += "  " + RunFlowText.FORGE_NEED_GUARD
		_t(r.position + Vector2(8, 4), _fit_text(title, r.size.x - 16.0),
			col.lightened(0.2))
		var fx := str(row.get("effect_zh", "")).strip_edges()
		_t(r.position + Vector2(8, 20), _fit_text(fx, r.size.x - 16.0), MUTED)


func _draw_buttons() -> void:
	_button(CONFIRM_RECT, RunFlowText.FORGE_CONFIRM, -1, _selected != "", visible)
	_button(REFRESH_RECT, RunFlowText.FORGE_REFRESH,
		Economy.GEAR_REFRESH_COST if not is_crown_mode() else -1, false,
		not is_crown_mode() and _run.can_refresh_pair(_mat1, _mat2))
	_button(ATLAS_RECT, RunFlowText.FORGE_ATLAS, -1, false, true)
	_button(CLOSE_RECT, RunFlowText.FORGE_CLOSE, -1, false, true)


func _draw_hover_tooltip() -> void:
	var row := _hovered_equip()
	if row.is_empty():
		return
	var id := str(row.get("id", ""))
	var col := _equip_color_for(row)
	var body := str(b.call("_equip_tooltip_text", row))
	var w := 250.0
	var px := _last_mouse.x + 16.0
	if px + w > 954.0:
		px = _last_mouse.x - w - 16.0
	px = clampf(px, 6.0, 954.0 - w)
	_tooltip(Vector2(px, _last_mouse.y + 12.0), str(row.get("name_zh", id)),
		col.lightened(0.25), body, w)
