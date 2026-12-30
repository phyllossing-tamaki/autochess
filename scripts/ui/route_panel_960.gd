# -*- coding: utf-8 -*-
## 选路面板（正式流程）：3 选 1 卡片 / Boss 大卡 / 悬停说明 / 看棋盘收起。
## 战斗卡只写类型和一句痕迹，不泄露对手的名字、人数、技能；Boss 卡照常全写。
class_name RoutePanel960
extends PixelCanvas960

## 三张卡的面板矮一些，少挡棋盘；Boss 大卡用满高。
const PANEL_RECT := Rect2(148, 40, 652, 336)
const CARDS_PANEL_H := 196.0
const TOGGLE_RECT := Rect2(722, 49, 64, 24)
const MAP_RECT := Rect2(516, 49, 198, 24)
const COLLAPSED_RECT := Rect2(148, 40, 104, 28)
const CARD_X0 := 160.0
const CARD_Y := 80.0
const CARD_W := 204.0
const CARD_H := 148.0
const CARD_GAP := 8.0
const BOSS_CARD := Rect2(160, 80, 628, 288)
const BOSS_RX := 456.0
const BOSS_RW := 316.0
const TIP_W := 250.0

var _cards: Array[Dictionary] = []
var _collapsed := false


func _process(_delta: float) -> void:
	_update_mouse()


func open() -> void:
	visible = true
	_collapsed = false
	_rebuild_cards()
	queue_redraw()


func close() -> void:
	visible = false
	_collapsed = false
	queue_redraw()


func is_expanded() -> bool:
	return visible and not _collapsed


func _hover_index(pos: Vector2) -> int:
	if not visible or b == null:
		return -1
	if _collapsed:
		return 0 if COLLAPSED_RECT.has_point(pos) else -1
	if TOGGLE_RECT.has_point(pos):
		return 1
	if MAP_RECT.has_point(pos) and _run.map_id != "":
		return 2
	for i in _cards.size():
		var rect: Rect2 = _cards[i].get("rect", Rect2())
		if rect.has_point(pos):
			return 10 + i
	return -1


## 收起/展开/点击卡片；面板范围内的点击都吃掉，不穿到棋盘。
func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if not (event is InputEventMouseButton):
		return false
	var mb := event as InputEventMouseButton
	if _collapsed:
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and COLLAPSED_RECT.has_point(mb.position):
			_collapsed = false
			_sfx_ui("ui_click")
			queue_redraw()
			return true
		return false
	if not panel_rect().has_point(mb.position):
		return false
	if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if TOGGLE_RECT.has_point(mb.position):
			_collapsed = true
			_sfx_ui("ui_click")
			queue_redraw()
			return true
		if MAP_RECT.has_point(mb.position) and _run.map_id != "":
			b._open_boss_panel()
			return true
		for i in _cards.size():
			var rect: Rect2 = _cards[i]["rect"]
			if rect.has_point(mb.position):
				b._on_route_chosen(i)
				return true
	return true


func panel_rect() -> Rect2:
	if _cards.any(func(c: Dictionary) -> bool: return bool(c["boss"])):
		return PANEL_RECT
	return Rect2(PANEL_RECT.position, Vector2(PANEL_RECT.size.x, CARDS_PANEL_H))


func _card_rect(i: int) -> Rect2:
	return Rect2(CARD_X0 + float(i) * (CARD_W + CARD_GAP), CARD_Y, CARD_W, CARD_H)


func _rebuild_cards() -> void:
	_cards.clear()
	for i in _run.route_options.size():
		var option: Dictionary = _run.route_options[i]
		var enc := RunRoute.encounter(str(option.get("encounter", "")))
		var type := str(option.get("type", ""))
		var is_quiet := RunRoute.TYPES_QUIET.has(type)
		var is_boss := type == RunRoute.TYPE_BOSS
		var foes: Array[BattleUnit] = []
		if is_boss:
			foes = RunRoute.build_foes(option, _run.next_fight)
		var tier := str(option.get("tier", RunRoute.TIER_NORMAL))
		var trace := ""
		if not is_quiet and not is_boss:
			trace = RunMaps.trace(_run.map_id, str(enc.get("theme", "")),
				RunRoute.trace_seed(_run.run_seed, _run.stage, _run.cell, i))
			if trace == "":
				trace = RunFlowText.ROUTE_TRACE_OTHER
		var card := {
			"option": option,
			"foes": foes,
			"trace": trace,
			"rect": BOSS_CARD if is_boss else _card_rect(i),
			"boss": is_boss,
			"quiet": is_quiet,
			"hard": tier == RunRoute.TIER_HARD,
			"elite": tier == RunRoute.TIER_ELITE,
			"units": [],
		}
		if is_boss:
			_build_boss_layout(card)
		_cards.append(card)


func _build_boss_layout(card: Dictionary) -> void:
	var foes: Array = card["foes"]
	var box := Rect2(BOSS_CARD.position.x + 16.0, BOSS_CARD.position.y + 16.0, 256.0, 256.0)
	var units: Array = []
	if not foes.is_empty():
		units.append({
			"unit": foes[0],
			"icon": box,
			"cell": box,
			"name_pos": Vector2(BOSS_RX, BOSS_CARD.position.y + 12.0),
			"leader": false,
		})
	var others: Array = []
	for k in range(1, foes.size()):
		var u: BattleUnit = foes[k]
		var row_y := BOSS_CARD.position.y + 64.0 + float(k - 1) * 56.0
		var entry := {
			"unit": u,
			"icon": Rect2(BOSS_RX, row_y, 48, 48),
			"cell": Rect2(BOSS_RX, row_y, BOSS_RW, 52),
			"name_pos": Vector2(BOSS_RX + 56.0, row_y + 4.0),
			"star_pos": Vector2(BOSS_RX + 56.0, row_y + 20.0),
			"leader": false,
		}
		units.append(entry)
		others.append(entry)
	card["units"] = units
	card["others"] = others


func _draw() -> void:
	if not visible or _run == null:
		return
	if _collapsed:
		_draw_collapsed()
		return
	_panel(panel_rect())
	var total := RunRoute.cell_count(_run.stage)
	var title := RunFlowText.ROUTE_TITLE % [_run.cell, total]
	_t(PANEL_RECT.position + Vector2(14, 9), title, TEXT, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	if _run.map_id != "":
		var hot_map := MAP_RECT.has_point(_last_mouse)
		_box(MAP_RECT, Color("2b2431"), GOLD if hot_map else BRONZE)
		_t(MAP_RECT.position + Vector2(0, 6), RunFlowText.MAP_BUTTON % [RunMaps.row(_run.map_id)["name_zh"], b._stage_boss_name()],
			GOLD if hot_map else TEXT, MAP_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var hot_toggle := TOGGLE_RECT.has_point(_last_mouse)
	_box(TOGGLE_RECT, Color("2b2431"), GOLD if hot_toggle else BRONZE)
	_t(TOGGLE_RECT.position + Vector2(0, 6), RunFlowText.ROUTE_VIEW_BOARD,
		GOLD if hot_toggle else TEXT, TOGGLE_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	for i in _cards.size():
		var card: Dictionary = _cards[i]
		if bool(card["boss"]):
			_draw_boss_card(card)
		elif bool(card["quiet"]):
			_draw_quiet_card(card)
		else:
			_draw_card(card)
	var hover_u := _unit_at_mouse()
	if hover_u != null:
		_draw_unit_tooltip(hover_u)


func _draw_collapsed() -> void:
	var hot := COLLAPSED_RECT.has_point(_last_mouse)
	_box(COLLAPSED_RECT, Color("302632"), GOLD if hot else BRONZE)
	_t(COLLAPSED_RECT.position + Vector2(0, 8), RunFlowText.ROUTE_COLLAPSED_BUTTON,
		GOLD if hot else TEXT, COLLAPSED_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 12)


func _draw_tex_flipped(tex: Texture2D, r: Rect2) -> void:
	if tex == null:
		return
	draw_set_transform(Vector2(r.end.x, r.position.y), 0.0, Vector2(-1, 1))
	draw_texture_rect(tex, Rect2(Vector2.ZERO, r.size), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_card(card: Dictionary) -> void:
	var r: Rect2 = card["rect"]
	var opt: Dictionary = card["option"]
	var hard := bool(card["hard"])
	var elite := bool(card["elite"])
	var title := RunFlowText.ROUTE_BATTLE_TITLE
	var title_col: Color = TEXT
	var edge := BRONZE
	if elite:
		title = RunFlowText.ROUTE_TIER_ELITE
		title_col = GOLD
		edge = GOLD
	elif hard:
		title = RunFlowText.ROUTE_TIER_HARD
		title_col = RED
		edge = RED
	if r.has_point(_last_mouse):
		edge = edge.lightened(0.25) if elite or hard else GOLD
	_panel(r, INK_SOFT, edge)
	_t(r.position + Vector2(12, 10), title, title_col, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_draw_card_body(r, str(card["trace"]))
	var lines: Array[String] = []
	if elite:
		lines.append(RunFlowText.ROUTE_REWARD_ELITE)
		if _run.cell == RunRoute.ELITE_CELL:
			lines.append(RunFlowText.ROUTE_REWARD_ELITE_RELIC)
	else:
		lines.append(RunFlowText.ROUTE_REWARD_NORMAL % Economy.GEAR_NORMAL_DROP_PCT)
	if int(opt.get("reward_gold", 0)) > 0:
		lines.append(RunFlowText.ROUTE_REWARD_GOLD % int(opt["reward_gold"]))
	_draw_card_gains(r, lines, TEXT if not elite else GOLD)


func _draw_card_body(r: Rect2, text: String) -> void:
	var w := r.size.x - 24.0
	_tm(r.position + Vector2(12, 52), _wrap_text(text, w), w)


## 能得到什么，贴着卡片底边往上排；第一行颜色由调用方定，其余金色。
func _draw_card_gains(r: Rect2, lines: Array[String], first: Color) -> void:
	var y := r.end.y - 10.0 - lines.size() * 16.0
	draw_rect(Rect2(r.position.x + 12.0, y - 6.0, r.size.x - 24.0, 1), Color("4b3f45"))
	for i in lines.size():
		_t(Vector2(r.position.x + 12.0, y + i * 16.0), lines[i], first if i == 0 else GOLD)


## 不打架的去处：装备商店 / 事件 / 休息处。
func _draw_quiet_card(card: Dictionary) -> void:
	match str((card["option"] as Dictionary).get("type", "")):
		RunRoute.TYPE_SHOP:
			_draw_shop_card(card)
		RunRoute.TYPE_EVENT:
			_draw_event_card(card)
		RunRoute.TYPE_REST:
			_draw_rest_card(card)


## 只写事件名、一句话和给多少金；具体选项进去才看到。
func _draw_event_card(card: Dictionary) -> void:
	var r: Rect2 = card["rect"]
	var id := str((card["option"] as Dictionary).get("event", ""))
	var event := RunEvents.row(id)
	_panel(r, INK_SOFT, GOLD if r.has_point(_last_mouse) else CURSE_COLOR)
	_t(r.position + Vector2(12, 8), RunFlowText.ROUTE_EVENT_TAG, CURSE_COLOR)
	var title := str(event.get("name_zh", id))
	# 8 个字的名字比正文宽，往左让一点，左右留一样的边。
	_t(r.position + Vector2(minf(12.0, floorf((r.size.x - _tw(title, 24)) / 2.0)), 22), title, TEXT, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	var w := r.size.x - 24.0
	_tm(r.position + Vector2(12, 62), _wrap_text(str(event.get("effect_zh", "")), w), w)
	_draw_card_gains(r, [RunFlowText.ROUTE_REWARD_GOLD % Economy.EVENT_GOLD], GOLD)


func _draw_rest_card(card: Dictionary) -> void:
	var r: Rect2 = card["rect"]
	_panel(r, INK_SOFT, GOLD if r.has_point(_last_mouse) else GREEN)
	_t(r.position + Vector2(12, 10), RunFlowText.ROUTE_REST_TITLE, GREEN, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_draw_card_body(r, RunFlowText.ROUTE_REST_INTRO)
	_draw_card_gains(r, [RunFlowText.ROUTE_REWARD_GOLD % Economy.REST_GOLD], GOLD)


func _draw_shop_card(card: Dictionary) -> void:
	var r: Rect2 = card["rect"]
	var hover := r.has_point(_last_mouse)
	_panel(r, INK_SOFT, GOLD if hover else CYAN)
	_t(r.position + Vector2(12, 10), RunFlowText.ROUTE_SHOP_TITLE, CYAN, -1,
		HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_draw_card_body(r, RunFlowText.ROUTE_SHOP_ITEMS % Economy.GEAR_SHOP_SLOTS)
	_draw_card_gains(r, [RunFlowText.ROUTE_REWARD_GOLD % Economy.GEAR_SHOP_GOLD], GOLD)


func _draw_boss_card(card: Dictionary) -> void:
	var r: Rect2 = card["rect"]
	var hover := r.has_point(_last_mouse)
	_panel(r, INK_SOFT, GOLD if hover else BRONZE)
	var units: Array = card["units"]
	var boss_entry: Dictionary = units[0] if not units.is_empty() else {}
	if not boss_entry.is_empty():
		var boss: BattleUnit = boss_entry["unit"]
		_unit_portrait(b._foe_tex(boss.id), boss_entry["icon"])
		_t(boss_entry["name_pos"], b._display_name(boss), GOLD, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_t(Vector2(BOSS_RX, r.position.y + 46.0), RunFlowText.ROUTE_BOSS_OTHERS, MUTED)
	for entry: Dictionary in card.get("others", []):
		var u: BattleUnit = entry["unit"]
		var icon: Rect2 = entry["icon"]
		_draw_tex_flipped(b._foe_tex(u.id), icon)
		_t(entry["name_pos"], b._display_name(u), TEXT)
		var star_n := maxi(1, u.star)
		for k in star_n:
			_star(Vector2(float(entry["star_pos"].x) + float(k) * 7.0, float(entry["star_pos"].y)))
	var next := RunRoute.next_cell(_run.stage, _run.cell)
	var notice := RunFlowText.ROUTE_BOSS_CLEAR if next == Vector2i.ZERO else RunFlowText.ROUTE_BOSS_ONCE
	if next != Vector2i.ZERO:
		var reward_text := ""
		if _run.stage == 1:
			reward_text = RunFlowText.ROUTE_REWARD_BOSS_STAGE1
		elif _run.stage == 2:
			reward_text = RunFlowText.ROUTE_REWARD_BOSS_STAGE2
		if reward_text != "":
			_t(Vector2(BOSS_RX, r.position.y + 214.0), reward_text, GOLD)
	_t(Vector2(BOSS_RX, r.position.y + 236.0), notice, GOLD)
	_t(Vector2(BOSS_RX, r.position.y + 254.0), RunFlowText.ROUTE_BOSS_INSURANCE % _run.insurance, TEXT)


func _unit_at_mouse() -> BattleUnit:
	if not panel_rect().has_point(_last_mouse):
		return null
	for card: Dictionary in _cards:
		for entry: Dictionary in card.get("units", []):
			var cell: Rect2 = entry["cell"]
			if cell.has_point(_last_mouse):
				return entry["unit"] as BattleUnit
	return null


func _draw_unit_tooltip(u: BattleUnit) -> void:
	var row: Dictionary = DataLoader.get_character(u.id)
	var meta := RunFlowText.ROUTE_MONSTER
	if not row.is_empty():
		meta = "%s / %s" % [str(row.get("race", "")), str(row.get("class", ""))]
	elif str(DataLoader.get_monster(u.id).get("race", "")) != "":
		meta = str(DataLoader.get_monster(u.id)["race"])
	meta = RunFlowText.ROUTE_TOOLTIP_META % [meta, maxi(1, u.star)]
	var per_sec := 10.0 / maxf(0.1, u.atk_speed)
	var lines := PackedStringArray()
	lines.append(meta)
	lines.append(RunFlowText.ROUTE_TOOLTIP_STATS % [u.max_hp, u.atk, u.defense])
	lines.append(RunFlowText.ROUTE_TOOLTIP_COMBAT % [per_sec, u.attack_range, u.max_mana])
	var skills := MonsterRules.skill_rows(u.skill_id)
	for skill: Dictionary in skills:
		lines.append(RunFlowText.ROUTE_TOOLTIP_SKILL % str(skill["name_zh"]))
		lines.append(_wrap_text(str(skill["desc_zh"]), TIP_W - 20.0))
	if skills.is_empty():
		lines.append(RunFlowText.ROUTE_TOOLTIP_SKILL_NONE)
	var body := "\n".join(lines)
	var w := TIP_W
	var h := _wrap_h(body, w - 20.0) + 30.0
	var px := clampf(_last_mouse.x + 14.0, PANEL_RECT.position.x, PANEL_RECT.end.x - w)
	var py := clampf(_last_mouse.y + 14.0, PANEL_RECT.position.y, 378.0 - h)
	var tr := Rect2(px, py, w, h)
	_panel(tr, INK, GOLD)
	_t(tr.position + Vector2(10, 7), b._display_name(u), GOLD)
	_tm(tr.position + Vector2(10, 23), body, w - 20.0)
