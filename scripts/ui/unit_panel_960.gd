# -*- coding: utf-8 -*-
## 单位面板：右键角色、怪物或 Boss 打开，写羁绊、数值、装备和技能。
## 站在左半边的人面板放右边，右半边的放左边，不挡住他自己。
class_name UnitPanel960
extends PixelCanvas960

const W := 304.0
const PAD := 12.0
const ART_SIZE := 112.0
const SLOT := 36.0
const LEFT_X := 142.0
const RIGHT_X := 498.0
const TOP_Y := 34.0
const BOTTOM_Y := 534.0
const GRANT_COLOR := Color("86d3d6")

var unit: BattleUnit = null
## 可点击卸下的装备：[{id, rect}]，rect 是屏幕坐标。
var equip_rects: Array[Dictionary] = []

var _h := 200.0
var _traits: Array[Dictionary] = []
var _skills: Array[Dictionary] = []


func _process(_delta: float) -> void:
	if visible:
		_update_mouse()


func open(u: BattleUnit) -> void:
	unit = u
	visible = true
	var on_left: bool = b._unit_screen_x(u) < 480.0
	position = Vector2(RIGHT_X if on_left else LEFT_X, TOP_Y)
	refresh()


func close() -> void:
	unit = null
	visible = false
	equip_rects.clear()


func get_global_rect() -> Rect2:
	return Rect2(position, Vector2(W, _h))


func close_rect() -> Rect2:
	return Rect2(position + Vector2(W - 28.0, 8.0), Vector2(20, 20))


func _hover_index(pos: Vector2) -> int:
	return 0 if Rect2(Vector2(W - 28.0, 8.0), Vector2(20, 20)).has_point(pos) else -1


## 名字下面那行：我方写费用，敌方写身份。
func meta_text() -> String:
	return "" if unit == null else b._hud._right_sub_text(unit)


## 数据变了（卸装备、战斗推进）就重排一次。
func refresh() -> void:
	if unit == null:
		return
	_traits = _trait_rows()
	_skills = _skill_rows()
	equip_rects.clear()
	var y := _equips_y()
	if _has_slots():
		for i in mini(unit.equips.size(), RunState.EQUIP_SLOTS):
			equip_rects.append({"id": unit.equips[i],
				"rect": Rect2(position + Vector2(PAD + i * (SLOT + 6.0), y), Vector2(SLOT, SLOT))})
	y = _skills_y()
	for s: Dictionary in _skills:
		y += 17.0 + _wrap_h(str(s["body"]), W - PAD * 2.0) + 6.0
	_h = y + 6.0
	position.y = clampf(TOP_Y, 6.0, maxf(6.0, BOTTOM_Y - _h))
	for i in equip_rects.size():
		equip_rects[i]["rect"] = Rect2(position + Vector2(PAD + i * (SLOT + 6.0), _equips_y()), Vector2(SLOT, SLOT))
	queue_redraw()


func _has_slots() -> bool:
	return unit.side == 0 or not unit.equips.is_empty()


func _bars_y() -> float:
	return PAD + ART_SIZE + 8.0


func _stats_y() -> float:
	return _bars_y() + (38.0 if unit.max_mana > 0 else 20.0)


func _equips_y() -> float:
	return _stats_y() + 40.0


func _skills_y() -> float:
	return _equips_y() + (SLOT + 10.0 if _has_slots() else (22.0 if _side_text() != "" else 2.0))


## [{text, granted}]：种族、职业和转职得来的羁绊，都带场上人数。
func _trait_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var row: Dictionary = DataLoader.get_character(unit.id)
	if row.is_empty() or unit.is_token:
		return out
	var pairs: Array = [["race", str(row.get("race", "")), false], ["class", str(row.get("class", "")), false]]
	for eqp_id: String in unit.equips:
		var grant := str(DataLoader.get_equipment(eqp_id).get("grant_trait", "")).split(":")
		if grant.size() == 2 and str(row.get(grant[0], "")) != grant[1] \
				and not pairs.any(func(p: Array) -> bool: return p[1] == grant[1]):
			pairs.append([grant[0], grant[1], true])
	var team: Array = b._units.filter(func(u: BattleUnit) -> bool: return u.side == unit.side and not u.summoned)
	var counts := SynergyCalculator.count_traits(team, DataLoader.table("characters"),
		_run.relics if unit.side == 0 else [])
	for p: Array in pairs:
		if p[1] == "":
			continue
		var n := int((counts[p[0]].get(p[1], {}) as Dictionary).get("count", 0))
		out.append({"text": "%s %d/%d" % [p[1], n, _next_tier(str(p[1]), n)], "granted": p[2], "on": n >= _next_tier(str(p[1]), 0)})
	return out


## 下一档要几个人；已经满档就写最后一档。
func _next_tier(trait_name: String, count: int) -> int:
	var need := 0
	for s: Dictionary in DataLoader.table("synergies"):
		if str(s.get("name_zh", "")) != trait_name:
			continue
		for i in range(1, 6):
			var tier := int(s.get("tier%d_count" % i, 0))
			if tier > 0:
				need = tier
				if count < tier:
					return need
	return need


func _skill_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for foe_skill: Dictionary in MonsterRules.skill_rows(unit.skill_id):
		out.append({"name": str(foe_skill["name_zh"]), "body": _wrap_text(str(foe_skill["desc_zh"]), W - PAD * 2.0)})
	if out.is_empty() and unit.skill_id != "":
		var row := DataLoader.get_skill(unit.skill_id)
		if not row.is_empty():
			out.append({"name": str(row.get("name_zh", "")),
				"body": _wrap_text(str(row.get("desc_zh", "")), W - PAD * 2.0)})
	if out.is_empty():
		out.append({"name": RunFlowText.UNIT_NO_SKILL, "body": ""})
	return out


## 装备格右边的两行：战斗中写本场伤害，平时写这个人欠下的代价。
func _side_text() -> String:
	if _run.is_battle() or _run.is_settle():
		return RunFlowText.UNIT_DAMAGE % [unit.damage_dealt, unit.damage_taken]
	var owed := RunEvents.unit_cost_text(unit)
	return "" if owed == "" else RunFlowText.NEXT_INFO % owed


func _draw() -> void:
	if unit == null:
		return
	var stats: Dictionary = b._unit_stats(unit)
	_panel(Rect2(0, 0, W, _h), INK, GOLD)
	_draw_head()
	var y := _bars_y()
	var bw := W - PAD * 2.0
	_draw_hp(Rect2(PAD, y, bw, 16), stats)
	if unit.max_mana > 0:
		var bar := Rect2(PAD, y + 18.0, bw, 16)
		var mana := int(unit.mana) if _run.is_battle() else 0
		_bar(bar, float(mana) / unit.max_mana, BLUE.darkened(0.2))
		_t(bar.position + Vector2(6, 2), "法力", TEXT, -1, HORIZONTAL_ALIGNMENT_LEFT, true)
		_t(bar.position + Vector2(0, 2), "%d/%d" % [mana, unit.max_mana], TEXT, bw - 6.0, HORIZONTAL_ALIGNMENT_RIGHT, true)
	y = _stats_y()
	var cell := (bw - 20.0) / 3.0
	for i in STAT_KEYS.size():
		var at := Vector2(PAD + (i % 3) * (cell + 10.0), y + (i / 3) * 18.0)
		_t(at, STAT_NAMES[i], MUTED)
		_stat_value(at, cell, stats[STAT_KEYS[i]], STAT_KEYS[i])
	y = _equips_y()
	var side_x := PAD
	if _has_slots():
		for i in RunState.EQUIP_SLOTS:
			var slot := Rect2(PAD + i * (SLOT + 6.0), y, SLOT, SLOT)
			var row: Dictionary = DataLoader.get_equipment(unit.equips[i]) if i < unit.equips.size() else {}
			_box(slot, Color("3a3040") if not row.is_empty() else Color("221c28"),
				_equip_color_for(row) if not row.is_empty() else Color("4b3f45"))
			if not row.is_empty():
				_equip_icon(row, slot.position + Vector2(2, 2))
		side_x = PAD + 3.0 * (SLOT + 6.0) + 6.0
	var side_text := _side_text()
	if side_text != "":
		var side_w := W - PAD - side_x
		if _has_slots():
			_tm(Vector2(side_x, y + 4.0), _fit_multiline(_wrap_text(side_text, side_w), side_w, 36.0), side_w, GOLD)
		else:
			_t(Vector2(side_x, y), side_text.replace("\n", "    "), GOLD)
	y = _skills_y()
	draw_rect(Rect2(PAD, y - 4.0, bw, 1), Color("4b3f45"))
	for s: Dictionary in _skills:
		var body := str(s["body"])
		_t(Vector2(PAD, y), str(s["name"]), MUTED if body == "" else CYAN)
		if body != "":
			_tm(Vector2(PAD, y + 17.0), body, bw)
		y += 17.0 + _wrap_h(body, bw) + 6.0
	_draw_equip_tip()


func _draw_head() -> void:
	var art := Rect2(PAD, PAD, ART_SIZE, ART_SIZE)
	_box(art, INK_SOFT, BRONZE)
	_unit_portrait(b._info_texture(unit), art.grow(-3.0), unit.side == 1)
	var close_box := Rect2(W - 28.0, 8.0, 20, 20)
	_box(close_box, Color("2b2431"), GOLD if close_box.has_point(_last_mouse) else BRONZE)
	_t(close_box.position + Vector2(0, 4), "×", TEXT, close_box.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	var x := art.end.x + 10.0
	var row: Dictionary = DataLoader.get_character(unit.id)
	var unit_name: String = b._display_name(unit)
	var fs := 24 if _tw(unit_name, 24) <= close_box.position.x - x - 4.0 else FS
	var col: Color = Color("f0936c") if unit.side == 1 else RARITY_COLORS.get(str(row.get("rarity", "")), TEXT).lightened(0.2)
	_t(Vector2(x, PAD - 1.0 if fs == 24 else PAD + 5.0), unit_name, col, -1, HORIZONTAL_ALIGNMENT_LEFT, false, fs)
	var y := PAD + 30.0
	draw_set_transform(Vector2(x, y + 1.0), 0.0, Vector2(2, 2))
	for i in unit.star:
		_star(Vector2(i * 6.0, 0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if unit.side == 0 and not row.is_empty():
		_coin(Vector2(x + 46.0, y + 2.0))
		_t(Vector2(x + 57.0, y), str(int(row.get("cost", 0))), GOLD)
	elif row.is_empty():
		_t(Vector2(x + 46.0, y), meta_text(), MUTED)
	else:
		_t(Vector2(x + 46.0, y), b._side_text(unit), MUTED)
	y += 21.0
	for i in _traits.size():
		var info := _traits[i]
		var chip := Rect2(x + (i % 2) * 81.0, y + (i / 2) * 20.0, 77.0, 17.0)
		var tint: Color = GRANT_COLOR if bool(info["granted"]) else BRONZE_HI
		_box(chip, tint.darkened(0.72), tint if bool(info["on"]) else tint.darkened(0.45))
		_t(chip.position + Vector2(0, 2), str(info["text"]),
			GRANT_COLOR if bool(info["granted"]) else (TEXT if bool(info["on"]) else MUTED), chip.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_hp(bar: Rect2, stats: Dictionary) -> void:
	var in_battle := _run.is_battle() or _run.is_settle()
	var pair: Array = stats["hp"]
	var shield := int(stats["shield"][0] + stats["shield"][1])
	var full := maxf(1.0, float(unit.max_hp) if in_battle else float(pair[0] + pair[1]))
	var hp := float(unit.hp) if in_battle else full
	var scale_to := maxf(full, hp + shield)
	_bar(bar, hp / scale_to, (GREEN if unit.side == 0 else RED).darkened(0.25))
	if shield > 0:
		var from := roundf((bar.size.x - 2.0) * hp / scale_to)
		var wide := maxf(2.0, roundf((bar.size.x - 2.0) * shield / scale_to))
		draw_rect(Rect2(bar.position + Vector2(1.0 + from, 1), Vector2(minf(wide, bar.size.x - 2.0 - from), bar.size.y - 2.0)), Color("c9c4d6"))
	var label := "生命" if shield <= 0 else RunFlowText.UNIT_SHIELD % shield
	_t(bar.position + Vector2(6, 2), label, TEXT, -1, HORIZONTAL_ALIGNMENT_LEFT, true)
	# 战斗中的“现有/上限”已经含加成，再写 +N 会被看成还能再加。
	var bonus := 0 if in_battle else roundi(pair[1])
	var right := bar.size.x - 6.0
	if bonus != 0:
		var text := "%s%d" % ["+" if bonus > 0 else "-", absi(bonus)]
		_t(bar.position + Vector2(0, 2), text, Color("b9f08a") if bonus > 0 else Color("ff9a80"), right, HORIZONTAL_ALIGNMENT_RIGHT, true)
		right -= _tw(text) + 5.0
	_t(bar.position + Vector2(0, 2), "%d/%d" % [unit.hp, unit.max_hp] if in_battle else str(int(pair[0])),
		TEXT, right, HORIZONTAL_ALIGNMENT_RIGHT, true)


## 悬停装备格：说明画在格子下面，放不下就往上挪。
func _draw_equip_tip() -> void:
	for item: Dictionary in equip_rects:
		var rect: Rect2 = item["rect"]
		if not rect.has_point(_last_mouse + position):
			continue
		var row: Dictionary = DataLoader.get_equipment(str(item["id"]))
		var body := _wrap_text(b._equip_tooltip_text(row), 220.0)
		var high := _wrap_h(body, 220.0) + 30.0
		var y := minf(rect.end.y + 4.0, BOTTOM_Y - high) - position.y
		_tooltip(Vector2(PAD, y), str(row.get("name_zh", item["id"])), _equip_color_for(row).lightened(0.25), body, 240.0)
		return
