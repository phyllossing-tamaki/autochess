# -*- coding: utf-8 -*-
## Boss 说明：这一段的 Boss 是谁、有什么技能、怎么应对、带哪些随从。选路和准备阶段都能点开。
class_name BossPanel960
extends PixelCanvas960

const PANEL_RECT := Rect2(148, 40, 652, 336)
const CLOSE_RECT := Rect2(766, 49, 24, 24)
const ART_RECT := Rect2(160, 84, 232, 180)
const RX := 408.0
const RW := 380.0

var _foes: Array[BattleUnit] = []


func _process(_delta: float) -> void:
	if visible:
		_update_mouse()


func open() -> void:
	_foes = _run.boss_foes()
	visible = not _foes.is_empty()
	queue_redraw()


func close() -> void:
	visible = false


func _hover_index(pos: Vector2) -> int:
	return 0 if visible and CLOSE_RECT.has_point(pos) else -1


## 开着的时候点击都归它：点叉或面板外面关掉。
func handle_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if CLOSE_RECT.has_point(mb.position) or not PANEL_RECT.has_point(mb.position):
		_sfx_ui("ui_click")
		b._close_boss_panel()


func _draw() -> void:
	if _foes.is_empty():
		return
	var boss := _foes[0]
	_panel(PANEL_RECT)
	_t(PANEL_RECT.position + Vector2(14, 9), b._display_name(boss), GOLD, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_t(Vector2(RX, PANEL_RECT.position.y + 18), RunFlowText.BOSS_WHERE % [
		RunMaps.row(_run.map_id).get("name_zh", ""), RunRoute.cell_count(_run.stage)], MUTED)
	_box(CLOSE_RECT, Color("2b2431"), GOLD if CLOSE_RECT.has_point(_last_mouse) else BRONZE)
	_t(CLOSE_RECT.position + Vector2(0, 6), "×", TEXT, CLOSE_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	_box(ART_RECT, INK_SOFT, BRONZE)
	_unit_portrait(b._foe_tex(boss.id), ART_RECT.grow(-6.0))
	var y := ART_RECT.end.y + 10.0
	_t(Vector2(ART_RECT.position.x, y), RunFlowText.ROUTE_TOOLTIP_STATS % [boss.max_hp, boss.atk, boss.defense])
	_t(Vector2(ART_RECT.position.x, y + 20.0), RunFlowText.ROUTE_BOSS_OTHERS, MUTED)
	var x := ART_RECT.position.x + 8.0
	for i in range(1, _foes.size()):
		_unit_portrait(b._foe_tex(_foes[i].id), Rect2(x, y + 36.0, 48, 36))
		_t(Vector2(x - 8.0, y + 74.0), b._display_name(_foes[i]), TEXT, 64.0, HORIZONTAL_ALIGNMENT_CENTER)
		x += 80.0

	y = ART_RECT.position.y
	var skills := MonsterRules.skill_rows(boss.skill_id)
	if skills.is_empty():
		_t(Vector2(RX, y), RunFlowText.ROUTE_TOOLTIP_SKILL_NONE, MUTED)
	for skill: Dictionary in skills:
		_t(Vector2(RX, y), str(skill["name_zh"]), CYAN)
		var body := _wrap_text(str(skill["desc_zh"]), RW)
		_tm(Vector2(RX, y + 17.0), body, RW)
		y += 17.0 + _wrap_h(body, RW) + 4.0
		var tip := _wrap_text(RunFlowText.BOSS_TIP % skill["tip_zh"], RW)
		_tm(Vector2(RX, y), tip, RW, GREEN)
		y += _wrap_h(tip, RW) + 14.0
