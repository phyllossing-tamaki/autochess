# -*- coding: utf-8 -*-
## 结局画面（正式流程）：通关 / 未击败 Boss / 保险用尽；全屏变暗 + 居中面板。
class_name RunEnd960
extends PixelCanvas960

const PANEL_RECT := Rect2(100, 28, 760, 484)
const BUTTON_SIZE := Vector2(160, 36)
const ROSTER_COLS := 5
const ROSTER_ROW_H := 96.0

var _title := ""
var _subtitle := ""
var _lines: Array[String] = []
## 这局的遗物、条款，没有就不列。
var _perk_lines: Array[String] = []
var _roster: Array[Dictionary] = []


func _process(_delta: float) -> void:
	_update_mouse()


func open() -> void:
	visible = true
	_build_cache()
	queue_redraw()


func close() -> void:
	visible = false
	queue_redraw()


func is_open() -> bool:
	return visible


func title_text() -> String:
	return _title


func subtitle_text() -> String:
	return _subtitle


func button_rect() -> Rect2:
	return Rect2(PANEL_RECT.end.x - 24.0 - BUTTON_SIZE.x * 2.0 - 12.0,
		PANEL_RECT.end.y - 18.0 - BUTTON_SIZE.y, BUTTON_SIZE.x, BUTTON_SIZE.y)


func menu_button_rect() -> Rect2:
	return Rect2(PANEL_RECT.end.x - 24.0 - BUTTON_SIZE.x,
		PANEL_RECT.end.y - 18.0 - BUTTON_SIZE.y, BUTTON_SIZE.x, BUTTON_SIZE.y)


func _hover_index(pos: Vector2) -> int:
	if not visible or b == null:
		return -1
	if button_rect().has_point(pos):
		return 0
	if menu_button_rect().has_point(pos):
		return 1
	return -1


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_R:
			_sfx_ui("ui_click")
			b._restart_run()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if button_rect().has_point(mb.position):
				_sfx_ui("ui_click")
				b._restart_run()
			elif menu_button_rect().has_point(mb.position):
				_sfx_ui("ui_click")
				b.emit_signal("exit_to_menu")
		return true
	return true


func _build_cache() -> void:
	match _run.phase:
		RunState.Phase.CLEARED:
			_title = RunFlowText.END_TITLE_CLEARED
			_subtitle = ""
		RunState.Phase.STAGE_END:
			_title = RunFlowText.END_TITLE_STAGE_END
			var opt := _run.current_option()
			var enc := RunRoute.encounter(str(opt.get("encounter", "")))
			var boss_name := str(enc.get("name_zh", ""))
			if boss_name == "":
				boss_name = RunFlowText.ROUTE_BOSS_NAME
			_subtitle = RunFlowText.END_STAGE_END_SUB % boss_name
		_:
			_title = RunFlowText.END_TITLE_GAME_OVER
			var opt2 := _run.current_option()
			var enc2 := RunRoute.encounter(str(opt2.get("encounter", "")))
			var team := str(enc2.get("name_zh", ""))
			var tier := str(opt2.get("tier", ""))
			var tier_name := RunFlowText.ROUTE_TIER_ELITE if tier == RunRoute.TIER_ELITE \
				else (RunFlowText.ROUTE_TIER_HARD if tier == RunRoute.TIER_HARD \
				else (RunFlowText.ROUTE_TIER_BOSS if tier == RunRoute.TIER_BOSS else RunFlowText.ROUTE_TIER_NORMAL))
			var total := RunRoute.cell_count(_run.stage)
			_subtitle = RunFlowText.END_GAME_OVER_SUB % [_run.cell, total, team, tier_name]
	# 概要：剩余保险 / 输了几场 / 已激活羁绊 / 伤害最高
	var syn_text := _active_synergy_text()
	var top_text := _top_damage_text()
	_lines.clear()
	_lines.append("%s    %s" % [
		RunFlowText.END_SUMMARY_INSURANCE % _run.insurance,
		RunFlowText.END_SUMMARY_LOSSES % _run.battles_lost
	])
	_lines.append(RunFlowText.END_SUMMARY_SYNERGY % syn_text)
	_lines.append(top_text)
	_perk_lines.clear()
	if not _run.relics.is_empty():
		_perk_lines.append(RunFlowText.END_SUMMARY_RELICS % "、".join(_run.relics.map(
			func(id: String) -> String: return str(RunRelics.row(id).get("name_zh", id)))))
	if not _run.clauses.is_empty():
		_perk_lines.append(RunFlowText.END_SUMMARY_CLAUSES % "、".join(_run.clauses.map(
			func(id: String) -> String: return str(RunClauses.row(id).get("name_zh", id)))))
	# 最终阵容（最多 10 人）
	_roster.clear()
	for snap: Variant in _run.board:
		if _roster.size() >= 10:
			break
		if not (snap is Dictionary):
			continue
		var d: Dictionary = snap
		var id := str(d.get("id", ""))
		var row: Dictionary = DataLoader.get_character(id)
		var name := str(row.get("name_zh", id))
		var tex_key := str(d.get("tex", ""))
		if tex_key == "":
			tex_key = str(row.get("icon", ""))
		var eq_names: Array[String] = []
		var raw_eq: Variant = d.get("equips", [])
		if raw_eq is Array:
			for e: Variant in raw_eq:
				var eqp_id := str(e)
				var erow: Dictionary = DataLoader.get_equipment(eqp_id)
				var en := str(erow.get("name_zh", eqp_id))
				eq_names.append(en if en != "" else eqp_id)
		var eq_text := "\n".join(eq_names)
		_roster.append({
			"tex_key": tex_key,
			"name": name,
			"star": maxi(1, int(d.get("star", 1))),
			"equips": eq_text,
		})


func _active_synergy_text() -> String:
	var units: Array = []
	for snap: Variant in _run.board:
		if snap is Dictionary:
			units.append(snap)
	if units.is_empty():
		return RunFlowText.ROUTE_SYNERGY_NONE
	var active := SynergyCalculator.active(units, DataLoader.table("synergies"), DataLoader.table("characters"), _run.relics)
	if active.is_empty():
		return RunFlowText.ROUTE_SYNERGY_NONE
	var parts: Array[String] = []
	for s: Dictionary in active:
		parts.append("%s %d" % [str(s.get("name_zh", "")), int(s.get("count", 0))])
	return " · ".join(parts)


func _top_damage_text() -> String:
	var best_id := ""
	var best_v := 0
	for k: Variant in _run.damage_by_id:
		var v := int(_run.damage_by_id[k])
		if v > best_v:
			best_v = v
			best_id = str(k)
	if best_id == "":
		return RunFlowText.END_SUMMARY_TOP_DAMAGE_NONE
	var row: Dictionary = DataLoader.get_character(best_id)
	var name := str(row.get("name_zh", best_id))
	if name == "":
		name = best_id
	return RunFlowText.END_SUMMARY_TOP_DAMAGE % [name, best_v]


func _roster_tex(key: String) -> Texture2D:
	if key == "" or b == null:
		return null
	var tex: Texture2D = b._shop_textures.get(key, null)
	if tex == null:
		var path := "res://assets/sprites/units/units64/%s.png" % key
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
	return tex


func _draw() -> void:
	if not visible or _run == null:
		return
	draw_rect(Rect2(0, 0, 960, 540), Color(0.03, 0.02, 0.05, 0.78))
	_panel(PANEL_RECT, INK, GOLD)
	var r := PANEL_RECT
	_t(r.position + Vector2(24, 12), _title, GOLD, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	if _subtitle != "":
		_t(r.position + Vector2(24, 46), _subtitle, CYAN, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	var sy := r.position.y + (84.0 if _subtitle != "" else 56.0)
	if _lines.size() >= 1:
		_t(Vector2(r.position.x + 24, sy), _lines[0], TEXT)
		sy += 16.0
	if _lines.size() >= 2:
		var line2 := _lines[1]
		_tm(Vector2(r.position.x + 24, sy), line2, r.size.x - 48.0, TEXT)
		sy += _wrap_h(line2, r.size.x - 48.0) + 4.0
	if _lines.size() >= 3:
		_t(Vector2(r.position.x + 24, sy), _lines[2], GOLD)
		sy += 16.0
	# 最终阵容
	var roster_title_y := sy + 8.0
	_t(Vector2(r.position.x + 24, roster_title_y), RunFlowText.END_ROSTER_TITLE, GOLD)
	var roster_top := roster_title_y + 18.0
	if _roster.is_empty():
		_t(Vector2(r.position.x + 24, roster_top + 8.0), RunFlowText.END_ROSTER_EMPTY, MUTED)
	else:
		var inner_w := r.size.x - 48.0
		var gap := 4.0
		var col_w := (inner_w - gap * float(ROSTER_COLS - 1)) / float(ROSTER_COLS)
		for i in _roster.size():
			var item: Dictionary = _roster[i]
			var col := i % ROSTER_COLS
			var row_i := int(i / float(ROSTER_COLS))
			var ix := r.position.x + 24.0 + float(col) * (col_w + gap)
			var iy := roster_top + float(row_i) * ROSTER_ROW_H
			var icon_rect := Rect2(ix, iy + 2.0, 48, 48)
			var tex := _roster_tex(str(item["tex_key"]))
			if tex != null:
				draw_texture_rect(tex, icon_rect, false)
			var tx := ix + 54.0
			var tw := col_w - 54.0
			_t(Vector2(tx, iy), str(item["name"]), TEXT, tw)
			var star_n := int(item["star"])
			for k in star_n:
				_star(Vector2(tx + float(k) * 7.0, iy + 16.0))
			var eq_text := str(item["equips"])
			if eq_text != "":
				_tm(Vector2(tx, iy + 24.0), eq_text, tw, MUTED)
	# 遗物 / 条款：阵容（最多 2 行）和按钮之间
	var perk_y := roster_top + ROSTER_ROW_H * 2.0 + 4.0
	for line: String in _perk_lines:
		_tm(Vector2(r.position.x + 24, perk_y), line, r.size.x - 48.0, CYAN)
		perk_y += _wrap_h(line, r.size.x - 48.0) + 4.0
	# 再来一局 / 回主菜单
	_draw_end_button(button_rect(), RunFlowText.END_BUTTON_RESTART)
	_draw_end_button(menu_button_rect(), RunFlowText.END_BUTTON_MENU)


func _draw_end_button(br: Rect2, label: String) -> void:
	var hot := br.has_point(_last_mouse)
	_box(br, Color("5a4128") if hot else Color("302632"), GOLD if hot else BRONZE)
	_t(Vector2(br.position.x, br.position.y + floorf((br.size.y - 24.0) * 0.5)),
		label, GOLD if hot else TEXT, br.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
