# -*- coding: utf-8 -*-
## 960×540 战斗界面：只负责画，点击区域常量和状态都在 battle_960.gd。
## 全部文字用 12px 像素字体的整数倍（12 / 24），保证 2× 显示时锐利。
class_name BattleHud960
extends PixelCanvas960

const PHASE_NAMES := ["准备", "战斗", "结算", "出局"]
const FLOW_PHASE_NAMES := ["准备", "战斗", "结算", "出局", "选去处", "通关", "结束"]
const SYNERGY_POS := Vector2(6, 8)
const SYNERGY_W := 130.0
const SYNERGY_ROW := 21.0
const SYNERGY_MAX_ROWS := 12
const TOP_RECT_FLOW := Rect2(370, 6, 220, 26)
## 顶栏下面的一条：遗物每个 1 格，条款写名字；只在正式流程、有东西时显示。
const PERK_Y := 35.0
const NEXT_MAX_W := 222.0
const PERK_CELL := 20.0
const PERK_GAP := 2.0
const PERK_PAD := 4.0
## 左边不越过收起后的面板按钮（右沿 x=252）。
const PERK_MIN_X := 258.0
## Boss 那一格准备阶段的技能小条：右对齐到右侧面板左边。
const BOSS_SKILL_RIGHT := 800.0
const BOSS_SKILL_Y := 36.0

var _ui_time := 0.0
## 叠最大生命飘字：BattleUnit -> {amount, last_t, start_t}
var _hp_floaters: Dictionary = {}
## 献血飘字（红色 -N）：与 +N 共用 0.5 秒合并逻辑。
var _blood_floaters: Dictionary = {}
## 斩杀飘字（金色“斩杀”）。
var _exec_floaters: Dictionary = {}
## 连放飘字（冰蓝“连放 / 连放×N”，0.5 秒合并）与短暂闪亮到期时间。
var _chain_floaters: Dictionary = {}
var _chain_flash_until: Dictionary = {}
## 反噬飘字（橙色 -N；被护盾全挡时灰白 -N；0.5 秒合并）。
var _backlash_floaters: Dictionary = {}
## 4 档回血飘字（青绿 +N，0.5 秒合并）。
var _arcane_heal_floaters: Dictionary = {}
## 誓言条反击反馈：BattleUnit -> 上次反击次数 / 闪白到期时间
var _oath_prev_counts: Dictionary = {}
var _oath_flash_until: Dictionary = {}
## 箭雨飘字：闪避（count）/ 缠住（count）/ 点金手套（amount）/ 齐射箭伤（amount），0.5 秒合并。
var _dodge_floaters: Dictionary = {}
var _root_floaters: Dictionary = {}
var _stun_floaters: Dictionary = {}
var _glove_floaters: Dictionary = {}
var _arrow_dmg_floaters: Dictionary = {}
## 箭矢飞行表现：[{from, to, t, dur}]
var _arrow_flights: Array = []
## 符文工坊：重击伤害飘字（0.5 秒合并）与横扫弧光（约 0.2 秒）。
var _heavy_floaters: Dictionary = {}
var _sweep_fx: Array = []
## 正悬停的 Boss 技能 id；战场照着它在棋盘上画范围。
var hover_boss_skill := ""


func reset_feedback() -> void:
	_ui_time = 0.0
	_hp_floaters.clear()
	_blood_floaters.clear()
	_exec_floaters.clear()
	_chain_floaters.clear()
	_chain_flash_until.clear()
	_backlash_floaters.clear()
	_arcane_heal_floaters.clear()
	_oath_prev_counts.clear()
	_oath_flash_until.clear()
	_dodge_floaters.clear()
	_root_floaters.clear()
	_stun_floaters.clear()
	_glove_floaters.clear()
	_arrow_dmg_floaters.clear()
	_arrow_flights.clear()
	_heavy_floaters.clear()
	_sweep_fx.clear()


## 可点的商店卡（未卖掉）和商店按钮才响悬停音（准备和战斗中）；浮窗/拖动/锻造面板压住时不响。
func _hover_index(pos: Vector2) -> int:
	if _run == null or b == null or not visible:
		return -1
	if boss_button_rect().has_point(pos):
		return 30
	if not _run.can_shop():
		return -1
	if _modal_open() or b._forge_open or b._drag.is_dragging() or b._equip_drag_active:
		return -1
	if b._info_panel != null and b._info_panel.visible \
			and b._info_panel.get_global_rect().has_point(pos):
		return -1
	for i in _run.shop.size():
		var card: Variant = _run.shop[i]
		if not (card is Dictionary) or bool((card as Dictionary).get("sold", false)):
			continue
		if b._shop_card_rect(i).has_point(pos):
			return i
	if b.SHOP_XP_BTN.has_point(pos):
		return 10
	if b.SHOP_REFRESH_BTN.has_point(pos):
		return 11
	if b.SHOP_LOCK_BTN.has_point(pos):
		return 12
	if b.SHOP_START_BTN.has_point(pos) and _run.is_prepare():
		return 13
	if b.BAG_FORGE_BTN.has_point(pos) and _run.is_prepare():
		return 21
	if b.BAG_ATLAS_BTN.has_point(pos):
		return 22
	for tag: Dictionary in boss_skill_tags():
		if (tag["rect"] as Rect2).has_point(pos):
			return 31
	return -1


func _modal_open() -> bool:
	if b == null:
		return false
	return (b._choice_panel != null and b._choice_panel.visible and not b._choice_panel.is_prompt()) \
		or (b._forge_panel != null and b._forge_panel.visible) \
		or (b._gear_shop_panel != null and b._gear_shop_panel.visible) \
		or (b._atlas != null and b._atlas.visible) \
		or (b._boss_panel != null and b._boss_panel.visible) \
		or (b._route_panel != null and b._route_panel.is_expanded())


func _add_merged_float(store: Dictionary, u: BattleUnit, amount: int) -> void:
	if u == null or amount <= 0:
		return
	var now := _ui_time
	if store.has(u):
		var f: Dictionary = store[u]
		if now - float(f.get("last_t", now)) <= 0.5001:
			f["amount"] = int(f.get("amount", 0)) + amount
			f["last_t"] = now
			f["start_t"] = now
			store[u] = f
			queue_redraw()
			return
	store[u] = {"amount": amount, "last_t": now, "start_t": now}
	queue_redraw()


## 同一单位 0.5 秒内多次叠生命合并成一个 +N。
func add_hp_float(u: BattleUnit, amount: int) -> void:
	_add_merged_float(_hp_floaters, u, amount)


## 献血飘字：同一单位 0.5 秒内多次合并成一个 -N。
func add_blood_float(u: BattleUnit, amount: int) -> void:
	_add_merged_float(_blood_floaters, u, amount)


## 斩杀飘字：目标头顶显示“斩杀”（1 秒淡出）。
func add_execute_float(u: BattleUnit) -> void:
	if u == null:
		return
	_exec_floaters[u] = {"start_t": _ui_time}
	queue_redraw()


## 连放飘字：同一轮 0.5 秒内多次合并为“连放×N”（冰蓝），并短暂闪亮。
func add_chain_float(u: BattleUnit) -> void:
	if u == null:
		return
	var now := _ui_time
	var count := 1
	if _chain_floaters.has(u):
		var f: Dictionary = _chain_floaters[u]
		if now - float(f.get("last_t", now)) <= 0.5001:
			count = int(f.get("count", 1)) + 1
	_chain_floaters[u] = {"count": count, "last_t": now, "start_t": now}
	_chain_flash_until[u] = now + 0.25
	queue_redraw()


## 反噬飘字：hp_loss / absorbed 各自累计，0.5 秒内合并（橙色 -N，被护盾全挡时灰白 -N）。
func add_backlash_float(u: BattleUnit, hp_loss: int, absorbed: int) -> void:
	if u == null:
		return
	var add := maxi(0, hp_loss) + maxi(0, absorbed)
	if add <= 0:
		return
	var now := _ui_time
	if _backlash_floaters.has(u):
		var f: Dictionary = _backlash_floaters[u]
		if now - float(f.get("last_t", now)) <= 0.5001:
			f["hp_loss"] = int(f.get("hp_loss", 0)) + maxi(0, hp_loss)
			f["absorbed"] = int(f.get("absorbed", 0)) + maxi(0, absorbed)
			f["last_t"] = now
			f["start_t"] = now
			_backlash_floaters[u] = f
			queue_redraw()
			return
	_backlash_floaters[u] = {
		"hp_loss": maxi(0, hp_loss), "absorbed": maxi(0, absorbed),
		"last_t": now, "start_t": now,
	}
	queue_redraw()


## 4 档回血飘字（青绿 +N）：同一单位 0.5 秒内合并。
func add_arcane_heal_float(u: BattleUnit, amount: int) -> void:
	_add_merged_float(_arcane_heal_floaters, u, amount)


## 箭雨·闪避飘字（灰白“闪避”，0.5 秒内合并刷新）。
func add_dodge_float(u: BattleUnit) -> void:
	_add_merged_text_float(_dodge_floaters, u)


## 箭雨·缠住飘字（褐绿“缠住”，0.5 秒内合并刷新）。
func add_root_float(u: BattleUnit) -> void:
	_add_merged_text_float(_root_floaters, u)


## 怪物震地的眩晕飘字，0.5 秒内合并刷新。
func add_stun_float(u: BattleUnit) -> void:
	_add_merged_text_float(_stun_floaters, u)


## 箭雨·点金手套飘字（金色“+N金”，0.5 秒内合并金额）。
func add_glove_float(u: BattleUnit, amount: int) -> void:
	_add_merged_float(_glove_floaters, u, amount)


## 箭雨·齐射箭伤飘字（暖白“-N”，同一目标 0.5 秒内合并，不刷屏）。
func add_arrow_dmg_float(u: BattleUnit, amount: int) -> void:
	_add_merged_float(_arrow_dmg_floaters, u, amount)


## 重击伤害数字：橙金「重击 -N」，0.5 秒合并。
func add_heavy_float(u: BattleUnit, amount: int) -> void:
	if amount <= 0:
		return
	_add_merged_float(_heavy_floaters, u, amount)


## 横扫表现：以主目标为中心的一道短月牙弧光（半径约 1 格，约 0.2 秒淡出）；一次横扫只画一道。
func add_sweep_fx(primary: BattleUnit) -> void:
	if primary == null or b == null:
		return
	for raw: Variant in _sweep_fx:
		var cur: Dictionary = raw as Dictionary
		if cur.get("center", null) == primary and float(cur.get("t", 0.0)) < float(cur.get("dur", 0.2)):
			return
	_sweep_fx.append({"center": primary, "t": 0.0, "dur": 0.2})
	queue_redraw()


func _add_merged_text_float(store: Dictionary, u: BattleUnit) -> void:
	if u == null:
		return
	var now := _ui_time
	if store.has(u):
		var f: Dictionary = store[u]
		if now - float(f.get("last_t", now)) <= 0.5001:
			f["count"] = int(f.get("count", 1)) + 1
			f["last_t"] = now
			f["start_t"] = now
			store[u] = f
			queue_redraw()
			return
	store[u] = {"count": 1, "last_t": now, "start_t": now}
	queue_redraw()


## 箭矢飞行（短线 0.2 秒）：同一轮齐射的箭同时起飞；命中伤害按目标合并。
func add_arrow_fired(shooter: BattleUnit, target: BattleUnit, amount: int) -> void:
	if b == null or shooter == null or target == null:
		return
	var from: Vector2 = b._unit_draw_foot(shooter)
	var to: Vector2 = b._unit_draw_foot(target)
	_arrow_flights.append({"from": from, "to": to, "t": 0.0, "dur": 0.2})
	if amount > 0:
		_add_merged_float(_arrow_dmg_floaters, target, amount)
	queue_redraw()


func _process(delta: float) -> void:
	_tick_feedback(delta)
	_update_mouse()
	_update_boss_hover()


func _tick_feedback(delta: float) -> void:
	_ui_time += delta
	var now := _ui_time
	var changed := false
	for u: Variant in _hp_floaters.keys():
		var f: Dictionary = _hp_floaters[u]
		if now - float(f.get("start_t", 0.0)) >= 1.0:
			_hp_floaters.erase(u)
			changed = true
	for u: Variant in _blood_floaters.keys():
		var f2: Dictionary = _blood_floaters[u]
		if now - float(f2.get("start_t", 0.0)) >= 1.0:
			_blood_floaters.erase(u)
			changed = true
	for u3: Variant in _exec_floaters.keys():
		var f3: Dictionary = _exec_floaters[u3]
		if now - float(f3.get("start_t", 0.0)) >= 1.0:
			_exec_floaters.erase(u3)
			changed = true
	for u4: Variant in _chain_floaters.keys():
		var f4: Dictionary = _chain_floaters[u4]
		if now - float(f4.get("start_t", 0.0)) >= 1.0:
			_chain_floaters.erase(u4)
			changed = true
	for u5: Variant in _backlash_floaters.keys():
		var f5: Dictionary = _backlash_floaters[u5]
		if now - float(f5.get("start_t", 0.0)) >= 1.0:
			_backlash_floaters.erase(u5)
			changed = true
	for u6: Variant in _arcane_heal_floaters.keys():
		var f6: Dictionary = _arcane_heal_floaters[u6]
		if now - float(f6.get("start_t", 0.0)) >= 1.0:
			_arcane_heal_floaters.erase(u6)
			changed = true
	for u7: Variant in _chain_flash_until.keys():
		if now >= float(_chain_flash_until[u7]):
			_chain_flash_until.erase(u7)
			changed = true
	for u8: Variant in _dodge_floaters.keys():
		if now - float((_dodge_floaters[u8] as Dictionary).get("start_t", 0.0)) >= 1.0:
			_dodge_floaters.erase(u8)
			changed = true
	for u9: Variant in _root_floaters.keys():
		if now - float((_root_floaters[u9] as Dictionary).get("start_t", 0.0)) >= 1.0:
			_root_floaters.erase(u9)
	for u12: Variant in _stun_floaters.keys():
		if now - float((_stun_floaters[u12] as Dictionary).get("start_t", 0.0)) >= 1.0:
			_stun_floaters.erase(u12)
			changed = true
	for u10: Variant in _glove_floaters.keys():
		if now - float((_glove_floaters[u10] as Dictionary).get("start_t", 0.0)) >= 1.0:
			_glove_floaters.erase(u10)
			changed = true
	for u11: Variant in _arrow_dmg_floaters.keys():
		if now - float((_arrow_dmg_floaters[u11] as Dictionary).get("start_t", 0.0)) >= 1.0:
			_arrow_dmg_floaters.erase(u11)
			changed = true
	for u12: Variant in _heavy_floaters.keys():
		if now - float((_heavy_floaters[u12] as Dictionary).get("start_t", 0.0)) >= 1.0:
			_heavy_floaters.erase(u12)
			changed = true
	for i: int in range(_arrow_flights.size() - 1, -1, -1):
		var af: Dictionary = _arrow_flights[i]
		af["t"] = float(af.get("t", 0.0)) + delta
		changed = true
		if float(af["t"]) >= float(af.get("dur", 0.2)):
			_arrow_flights.remove_at(i)
	for i2: int in range(_sweep_fx.size() - 1, -1, -1):
		var sfx: Dictionary = _sweep_fx[i2]
		sfx["t"] = float(sfx.get("t", 0.0)) + delta
		changed = true
		if float(sfx["t"]) >= float(sfx.get("dur", 0.2)):
			_sweep_fx.remove_at(i2)
	if b != null:
		var rule: OathRules = b._oath_rule() if b.has_method("_oath_rule") else null
		if rule != null and b.sim != null:
			for u: BattleUnit in b._units:
				if u == null:
					continue
				var c := rule.counter_count(u)
				if not _oath_prev_counts.has(u):
					_oath_prev_counts[u] = c
				else:
					if c > int(_oath_prev_counts[u]):
						_oath_flash_until[u] = now + 0.25
						changed = true
					_oath_prev_counts[u] = c
	for u: Variant in _oath_flash_until.keys():
		if now >= float(_oath_flash_until[u]):
			_oath_flash_until.erase(u)
			changed = true
	if changed or not _hp_floaters.is_empty() or not _blood_floaters.is_empty() \
			or not _exec_floaters.is_empty() or not _oath_flash_until.is_empty() \
			or not _chain_floaters.is_empty() or not _backlash_floaters.is_empty() \
			or not _arcane_heal_floaters.is_empty() or not _chain_flash_until.is_empty() \
			or not _dodge_floaters.is_empty() or not _root_floaters.is_empty() or not _stun_floaters.is_empty() \
			or not _glove_floaters.is_empty() or not _arrow_dmg_floaters.is_empty() \
			or not _arrow_flights.is_empty() or not _heavy_floaters.is_empty() \
			or not _sweep_fx.is_empty():
		queue_redraw()


func _draw() -> void:
	if b == null:
		return
	if b._atlas != null and b._atlas.visible:
		return
	var hide_board: bool = b._route_panel != null and b._route_panel.is_expanded()
	if b._choice_panel != null and b._choice_panel.visible and not b._choice_panel.is_prompt():
		hide_board = true
	if b._forge_open or (b._boss_panel != null and b._boss_panel.visible):
		hide_board = true
	if b._gear_shop_panel != null and b._gear_shop_panel.visible \
			and not b._gear_shop_panel.is_collapsed():
		hide_board = true
	if not hide_board:
		_draw_unit_bars()
		_draw_sweep_fx()
		_draw_arrow_flights()
		_draw_floaters()
	_draw_top()
	_draw_boss_entry()
	_draw_perks()
	_draw_synergy()
	_draw_inventory()
	_draw_right()
	_draw_shop()
	_draw_bench_tags()
	_draw_pick_marks()
	_draw_messages()
	if _run.is_settle() or _run.is_game_over():
		if b._choice_panel == null or not b._choice_panel.visible:
			_draw_settle()
		return
	if _run.hunt_ledger_signed:
		var score_text: String = _run.hunt_score_text()
		_t(Vector2(maxf(_top_rect().end.x, boss_button_rect().end.x) + 8.0, _top_rect().position.y + 7.0), score_text, GOLD, -1,
			HORIZONTAL_ALIGNMENT_LEFT, true)
	if b._drag.is_dragging() or b._equip_drag_active:
		_draw_drag()
	elif b.SHOP_LEVEL_RECT.has_point(_last_mouse):
		_draw_level_odds()
	elif not _modal_open() and not b._forge_open:
		_draw_tooltips()


# ---------------------------------------------------------------------------
# 顶部：回合 / 阶段 / 保险（等级、经验、人口、金币在商店信息条）
# ---------------------------------------------------------------------------

func _top_rect() -> Rect2:
	return TOP_RECT_FLOW if _run.run_flow else b.TOP_RECT


## 顶栏第一段：正式流程显示第 N/12 回合，老路线保持第 N 回合。
func _top_round_label() -> String:
	if _run.run_flow:
		return "第 %d/%d 回合" % [_run.cell, RunRoute.cell_count(_run.stage)]
	# 结算时 round_num 已经进位，这里仍显示刚打完的那一回合
	var shown: int = int(_run.last_settle.get("round", _run.round_num)) if _run.is_settle() else _run.round_num
	return "第 %d 回合" % shown


func _draw_top() -> void:
	var r: Rect2 = _top_rect()
	_panel(r)
	var y := r.position.y + 7
	var x := r.position.x + 10
	var round_label := _top_round_label()
	_t(Vector2(x, y), round_label)
	x += _tw(round_label) + 6
	var phase_idx := int(_run.phase)
	var phase := String(FLOW_PHASE_NAMES[clampi(phase_idx, 0, 6)]) if _run.run_flow \
		else String(PHASE_NAMES[clampi(phase_idx, 0, 3)])
	_t(Vector2(x, y), phase, CYAN if _run.is_prepare() else Color("f0936c"))
	x = r.position.x + (148 if _run.run_flow else 112)
	draw_rect(Rect2(x - 9, y, 1, 12), Color("4b3f45"))
	_t(Vector2(x, y), "保险", MUTED)
	for i in maxi(RunState.START_INSURANCE, _run.insurance):
		_policy(Vector2(x + 28 + i * 12, y), i < _run.insurance)
	var next := _next_hint()
	if not next.is_empty():
		var nr: Rect2 = next["rect"]
		_panel(nr, INK, GOLD if nr.has_point(_last_mouse) else BRONZE)
		_t(nr.position + Vector2(8, 7), str(next["text"]), BACKLASH_FLOAT_COLOR)


## 顶栏右边的“Boss：xx”，点开看说明；没有 Boss 时是空框。
func boss_button_rect() -> Rect2:
	if not _run.run_flow or _run.map_id == "" or _run.is_run_over():
		return Rect2()
	var top := _top_rect()
	return Rect2(top.end.x + 6.0, top.position.y, _tw(RunFlowText.BOSS_BUTTON % b._stage_boss_name()) + 16.0, top.size.y)


## Boss 那一格准备阶段：[{id, rect}]，每个技能一条，悬停看范围。
func boss_skill_tags() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _run.run_flow or not _run.is_prepare() or _modal_open() \
			or str(_run.current_option().get("type", "")) != RunRoute.TYPE_BOSS:
		return out
	var boss: BattleUnit = b._stage_boss()
	if boss == null:
		return out
	var x := BOSS_SKILL_RIGHT
	var rows := MonsterRules.skill_rows(boss.skill_id)
	for i in range(rows.size() - 1, -1, -1):
		var w := _tw(str(rows[i]["name_zh"])) + 16.0
		x -= w
		out.push_front({"id": str(rows[i]["id"]), "rect": Rect2(x, BOSS_SKILL_Y, w, 20.0)})
		x -= 4.0
	return out


func _draw_boss_entry() -> void:
	var r := boss_button_rect()
	if r.size == Vector2.ZERO:
		return
	var hot := r.has_point(_last_mouse)
	_panel(r, INK, GOLD if hot else BRONZE)
	_t(r.position + Vector2(8, 7), RunFlowText.BOSS_BUTTON % b._stage_boss_name(), GOLD if hot else Color("f0936c"))
	for tag: Dictionary in boss_skill_tags():
		var tr: Rect2 = tag["rect"]
		var on := str(tag["id"]) == hover_boss_skill
		_box(tr, Color("4a2626") if on else Color("2b2431"), GOLD if on else BRONZE)
		_t(tr.position + Vector2(8, 4), str(MonsterRules.skill_row(str(tag["id"]))["name_zh"]), GOLD if on else TEXT)


## 悬停的技能变了就让战场重画范围。
func _update_boss_hover() -> void:
	var now := ""
	if not b._drag.is_dragging() and not b._equip_drag_active:
		for tag: Dictionary in boss_skill_tags():
			if (tag["rect"] as Rect2).has_point(_last_mouse):
				now = str(tag["id"])
	if now != hover_boss_skill:
		hover_boss_skill = now
		b.queue_redraw()
		queue_redraw()


## 顶栏左边：下一场和平时不一样的地方；放不下就只写几项，悬停看明细。
func _next_hint() -> Dictionary:
	var lines: Array[String] = b._next_fight_lines()
	if lines.is_empty():
		return {}
	var prefix := RunFlowText.NEXT_PREFIX_BATTLE if _run.is_battle() else RunFlowText.NEXT_PREFIX
	var text := prefix + "，".join(PackedStringArray(lines))
	if _tw(text) > NEXT_MAX_W - 16.0:
		text = RunFlowText.NEXT_COUNT % [prefix, lines.size()]
	var w := _tw(text) + 16.0
	return {"rect": Rect2(_top_rect().position.x - 6.0 - w, _top_rect().position.y, w, _top_rect().size.y),
		"text": text, "lines": lines}


# ---------------------------------------------------------------------------
# 顶栏下面：遗物 / 条款
# ---------------------------------------------------------------------------

## 中间的大面板（y=40 起）展开时会盖住这一条，那时不画。
func _perks_visible() -> bool:
	if not _run.run_flow or (_run.relics.is_empty() and _run.clauses.is_empty()):
		return false
	return not (b._forge_open
		or (b._boss_panel != null and b._boss_panel.visible)
		or (b._route_panel != null and b._route_panel.is_expanded())
		or (b._choice_panel != null and b._choice_panel.visible and not b._choice_panel.is_collapsed())
		or (b._gear_shop_panel != null and b._gear_shop_panel.visible and not b._gear_shop_panel.is_collapsed()))


## [{id, clause, text, rect}]：遗物在前，条款在后，整条居中。
func _perk_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var x := 0.0
	for id: String in _run.relics:
		out.append({"id": id, "clause": false, "text": RunRelics.icon_char(id),
			"rect": Rect2(x, PERK_Y + PERK_PAD, PERK_CELL, PERK_CELL)})
		x += PERK_CELL + PERK_GAP
	if not _run.relics.is_empty() and not _run.clauses.is_empty():
		x += 6.0
	for id: String in _run.clauses:
		var text := str(RunClauses.row(id).get("name_zh", id))
		var w := _tw(text) + 12.0
		out.append({"id": id, "clause": true, "text": text,
			"rect": Rect2(x, PERK_Y + PERK_PAD, w, PERK_CELL)})
		x += w + PERK_GAP
	var left := maxf(PERK_MIN_X, roundf(480.0 - (x - PERK_GAP) * 0.5))
	for e: Dictionary in out:
		var r: Rect2 = e["rect"]
		e["rect"] = Rect2(r.position + Vector2(left, 0), r.size)
	return out


func _draw_perks() -> void:
	if not _perks_visible():
		return
	var entries := _perk_entries()
	var first: Rect2 = entries[0]["rect"]
	var last: Rect2 = entries[entries.size() - 1]["rect"]
	_panel(Rect2(first.position - Vector2(PERK_PAD, PERK_PAD),
		Vector2(last.end.x - first.position.x + PERK_PAD * 2.0, PERK_CELL + PERK_PAD * 2.0)))
	for e: Dictionary in entries:
		var r: Rect2 = e["rect"]
		var col: Color = b._clause_color(str(e["id"])) if bool(e["clause"]) else b.RELIC_COLOR
		_badge(r, str(e["text"]), col, FS, r.has_point(_last_mouse))


## 悬停说明；没停在上面返回空字典。
func _perk_tooltip() -> Dictionary:
	if not _perks_visible():
		return {}
	for e: Dictionary in _perk_entries():
		var r: Rect2 = e["rect"]
		if not r.has_point(_last_mouse):
			continue
		var id := str(e["id"])
		if bool(e["clause"]):
			var clause := RunClauses.row(id)
			return {"rect": r, "title": str(clause.get("name_zh", id)), "color": b._clause_color(id),
				"body": str(clause.get("effect_zh", ""))}
		var body := str(RunRelics.row(id).get("effect_zh", ""))
		return {"rect": r, "title": str(RunRelics.row(id).get("name_zh", id)), "color": b.RELIC_COLOR, "body": body}
	return {}


# ---------------------------------------------------------------------------
# 左上：羁绊（真实统计：上阵的不同角色）
# ---------------------------------------------------------------------------

## [{name, count, tier, next, color, row}]，已激活的排前面。
func _synergy_rows() -> Array[Dictionary]:
	var allies: Array = []
	for u: BattleUnit in b._units:
		if u.side == 0 and not u.summoned:
			allies.append(u)
	var counts := SynergyCalculator.count_traits(allies, DataLoader.table("characters"), _run.relics)
	var out: Array[Dictionary] = []
	var table: Array = DataLoader.table("synergies")
	for i in table.size():
		var row: Dictionary = table[i]
		var key := ""
		match DataEnums.category(str(row.get("category", ""))):
			DataEnums.Category.RACE:
				key = "race"
			DataEnums.Category.CLASS:
				key = "class"
		if key == "":
			continue
		var trait_name := str(row.get("name_zh", ""))
		var bucket: Dictionary = counts[key]
		if not bucket.has(trait_name):
			continue
		var n := int(bucket[trait_name]["count"])
		var tier := 0
		var next := 0
		for k in range(1, 6):
			var need := int(row.get("tier%d_count" % k, 0))
			if need <= 0:
				continue
			if n >= need:
				tier = k
				next = need
			else:
				next = need
				break
		out.append({"name": trait_name, "count": n, "tier": tier, "next": next, "row": row,
			"color": TRAIT_COLORS[i % TRAIT_COLORS.size()]})
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		if p["tier"] != q["tier"]:
			return p["tier"] > q["tier"]
		return p["count"] > q["count"])
	return out.slice(0, SYNERGY_MAX_ROWS)


func _synergy_rect(count: int) -> Rect2:
	return Rect2(SYNERGY_POS, Vector2(SYNERGY_W, 26 + maxi(1, count) * SYNERGY_ROW))


func _draw_synergy() -> void:
	var rows := _synergy_rows()
	var r := _synergy_rect(rows.size())
	_panel(r)
	_t(r.position + Vector2(8, 6), "羁绊", GOLD)
	if rows.is_empty():
		_t(r.position + Vector2(8, 26), "上阵角色后显示", MUTED)
		return
	for i in rows.size():
		var s := rows[i]
		var p := r.position + Vector2(8, 23 + i * SYNERGY_ROW)
		var on: bool = int(s["tier"]) > 0
		var col: Color = s["color"]
		if Rect2(r.position.x, p.y - 1, r.size.x, SYNERGY_ROW).has_point(_last_mouse):
			draw_rect(Rect2(r.position.x + 3, p.y - 1, r.size.x - 6, SYNERGY_ROW), Color(1, 1, 1, 0.07))
		var badge := Rect2(p, Vector2(18, 18))
		draw_rect(badge.grow_individual(-2, 0, -2, 0), LINE_DARK)
		draw_rect(badge.grow_individual(0, -2, 0, -2), LINE_DARK)
		draw_rect(badge.grow(-1.0).grow_individual(-1, 0, -1, 0), col if on else Color("453c48"))
		_t(p + Vector2(0, 3), str(s["count"]), LINE_DARK if on else MUTED, 18, HORIZONTAL_ALIGNMENT_CENTER)
		_t(p + Vector2(24, 3), String(s["name"]), TEXT if on else MUTED)
		var right_text := "%d/%d" % [s["count"], s["next"]]
		var right_col: Color = GOLD if on else MUTED
		if String(s["name"]) == "亡灵" and _run.is_battle() and b.sim != null and int(b.sim.ashes[0]) > 0:
			_t(p + Vector2(52, 3), "魂火%d" % int(b.sim.ashes[0]), CYAN)
		if String(s["name"]) == "游侠" and _run.is_battle() and b.has_method("_arrow_rule"):
			var arr: ArrowRules = b._arrow_rule()
			if arr != null and arr.can_accumulate(0):
				_t(p + Vector2(50, 3), "箭 %d/10" % arr.arrow_count(0), CYAN)
		_t(p + Vector2(24, 3), right_text, right_col, r.size.x - 40, HORIZONTAL_ALIGNMENT_RIGHT)


# ---------------------------------------------------------------------------
# 左下：装备 / 道具
# ---------------------------------------------------------------------------

func _draw_inventory() -> void:
	_panel(b.INVENTORY_RECT)
	if _run.run_flow:
		_tab(b.INVENTORY_EQUIP_TAB_RECT_FLOW, "装备", true)
	else:
		_tab(b.INVENTORY_EQUIP_TAB_RECT, "装备", b._inventory_tab == 0)
		_tab(b.INVENTORY_ITEM_TAB_RECT, "道具", b._inventory_tab == 1)
	var skin: BattleUiSkin = b._skin
	var rows: Array = b._inventory_rows()
	var per_page: int = b.INVENTORY_COLUMNS * b.INVENTORY_ROWS
	for i in per_page:
		var cell: Rect2 = b._inventory_cell_rect(i)
		var idx: int = b._inventory_page * per_page + i
		var row: Dictionary = rows[idx] if idx < rows.size() else {}
		var hot := cell.has_point(_last_mouse)
		if skin != null and skin.slot_style != null:
			draw_style_box(skin.slot_style, cell)
		else:
			var edge := Color("4b3f45")
			if not row.is_empty():
				edge = _equip_color(row)
			if hot:
				edge = GOLD
			_box(cell, Color("3a3040") if not row.is_empty() else Color("221c28"), edge)
			draw_rect(Rect2(cell.position + Vector2(1, 1), Vector2(cell.size.x - 2, 1)), Color(0, 0, 0, 0.35))
		if not row.is_empty():
			_draw_item_icon(row, cell.get_center() - Vector2(16, 16))
			var cnt := int(row.get("count", 1))
			if cnt > 1:
				var cs := "×%d" % cnt
				var cw := _tw(cs)
				var bx := cell.end.x - cw - 5.0
				draw_rect(Rect2(bx, cell.end.y - 15.0, cw + 4.0, 13.0), Color("171420"))
				_t(Vector2(bx + 2.0, cell.end.y - 15.0), cs, GOLD)
	if rows.is_empty():
		var g: Rect2 = b.INVENTORY_RECT
		var empty_text := "暂无装备" if b._inventory_tab == 0 else "暂无道具"
		_t(Vector2(g.position.x, g.get_center().y), empty_text, MUTED, g.size.x, HORIZONTAL_ALIGNMENT_CENTER, true)
	var pages: int = b._inventory_pages()
	_arrow(b.INVENTORY_PAGE_PREV_RECT, true, b._inventory_page > 0)
	_arrow(b.INVENTORY_PAGE_NEXT_RECT, false, b._inventory_page < pages - 1)
	_t(Vector2(b.INVENTORY_RECT.position.x, b.INVENTORY_PAGE_PREV_RECT.position.y + 3),
		"%d/%d" % [b._inventory_page + 1, pages], MUTED, b.INVENTORY_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_button(b.BAG_FORGE_BTN, RunFlowText.BAG_BTN_FORGE, -1, false, _run.is_prepare())
	_button(b.BAG_ATLAS_BTN, RunFlowText.BAG_BTN_ATLAS, -1, false, true)


func _equip_color(row: Dictionary) -> Color:
	match str(row.get("rarity", "")):
		"优质":
			return Color("5b9ddb")
		"稀有", "史诗":
			return Color("b57ad6")
		"传说":
			return Color("efb545")
		"神话":
			return Color("ee6f4c")
	return Color("8d7f70")


## 图集顺序 = EQP 编号；没有专属图标的用最后一格（箱子）。
func _draw_item_icon(row: Dictionary, pos: Vector2) -> void:
	var skin: BattleUiSkin = b._skin
	if skin == null or skin.item_icon_atlas == null:
		return
	var last := skin.item_icon_atlas.get_width() / 32 - 1
	var idx := last
	var id := str(row.get("id", ""))
	if id.begins_with("EQP_"):
		idx = clampi(id.trim_prefix("EQP_").to_int() - 1, 0, last)
	draw_texture_rect_region(skin.item_icon_atlas, Rect2(pos.floor(), Vector2(32, 32)), Rect2(idx * 32, 0, 32, 32))


# ---------------------------------------------------------------------------
# 右侧：单位信息 / 伤害统计（高度随内容收缩，不遮场景）
# ---------------------------------------------------------------------------

func _draw_right() -> void:
	var base: Rect2 = b.RIGHT_RECT
	if b._right_tab == 1:
		var layout: Array = b._damage_row_layout()
		_panel(Rect2(base.position, Vector2(base.size.x, 80 + maxi(1, layout.size()) * 24)))
		_draw_right_damage(layout)
	else:
		_draw_right_info()
	_tab(b.RP_TAB_INFO, "信息", b._right_tab == 0)
	_tab(b.RP_TAB_DMG, "伤害", b._right_tab == 1)


## 右栏种族/职业行：我方「种族 / 职业」；敌方角色「敌方 · 种族 / 职业」，怪物仍是「敌方」。
func _right_sub_text(u: BattleUnit) -> String:
	if u == null:
		return ""
	var row: Dictionary = DataLoader.get_character(u.id)
	if u.side == 1:
		if row.is_empty():
			var kind := str(DataLoader.get_monster(u.id).get("race", ""))
			return "敌方" if kind == "" else RunFlowText.ENEMY_KIND % kind
		return "敌方 · %s / %s" % [row.get("race", ""), row.get("class", "")]
	return "%s / %s" % [row.get("race", "—"), row.get("class", "—")]


func _draw_right_info() -> void:
	var base: Rect2 = b.RIGHT_RECT
	var x := base.position.x + 10
	var w := base.size.x - 20
	var u: BattleUnit = b._stat_unit()
	if u == null:
		_panel(Rect2(base.position, Vector2(base.size.x, 56)))
		_t(Vector2(x, base.position.y + 34), "没有单位", MUTED)
		return
	var aura: String = b._aura_text_for(u)
	var aura_h := 0.0 if aura == "" else _wrap_h(aura, w) + 12
	var mana_h := 16.0 if u.max_mana > 0 else 0.0
	var skills := MonsterRules.skill_rows(u.skill_id)
	var skill_h := 0.0
	for skill: Dictionary in skills:
		skill_h += _wrap_h(_wrap_text(str(skill["desc_zh"]), w), w) + 24
	var stats: Dictionary = b._unit_stats(u)
	# 我方一行一项，写得下“+N”；敌方和怪物技能长，两项并一行。
	var stat_h := 80.0 if u.side == 0 else 38.0
	_panel(Rect2(base.position, Vector2(base.size.x, 108 + stat_h + mana_h + aura_h + skill_h)))
	var y := base.position.y + 32
	_t(Vector2(x, y), b._display_name(u), GOLD if u.side == 0 else Color("f0936c"))
	for i in u.star:
		_star(Vector2(x + w - 6 - i * 7, y + 4))
	y += 16
	_t(Vector2(x, y), _right_sub_text(u), MUTED)
	y += 18
	_bar(Rect2(x, y, w, 8), float(u.hp) / maxi(1, u.max_hp), GREEN if u.side == 0 else RED)
	_t(Vector2(x, y + 10), "生命", MUTED)
	if _run.is_battle():
		_t(Vector2(x, y + 10), "%d/%d" % [u.hp, u.max_hp], TEXT, w, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_stat_value(Vector2(x, y + 10), w, stats["hp"])
	y += 26
	if u.max_mana > 0:
		_t(Vector2(x, y), "法力", MUTED)
		_t(Vector2(x, y), "%d/%d" % [int(u.mana), u.max_mana], BLUE, w, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 16
	if u.side == 0:
		for i in STAT_KEYS.size():
			_t(Vector2(x, y + i * 15), STAT_NAMES[i], MUTED)
			_stat_value(Vector2(x, y + i * 15), w, stats[STAT_KEYS[i]], STAT_KEYS[i])
	else:
		var half := (w - 10) * 0.5
		for i in 4:
			var p := Vector2(x + (i % 2) * (half + 10), y + (i / 2) * 17)
			var pair: Array = stats[STAT_KEYS[i]]
			_t(p, STAT_NAMES[i], MUTED)
			_t(p, _stat_num(STAT_KEYS[i], pair[0] + pair[1]), GREEN if pair[1] > 0 else TEXT, half, HORIZONTAL_ALIGNMENT_RIGHT)
	y += stat_h
	for skill: Dictionary in skills:
		var skill_text := _wrap_text(str(skill["desc_zh"]), w)
		draw_rect(Rect2(x, y - 2, w, 1), Color("4b3f45"))
		_t(Vector2(x, y + 3), RunFlowText.ENEMY_SKILL % str(skill["name_zh"]), CYAN)
		_tm(Vector2(x, y + 18), skill_text, w)
		y += _wrap_h(skill_text, w) + 24
	if aura != "":
		draw_rect(Rect2(x, y - 2, w, 1), Color("4b3f45"))
		_t(Vector2(x, y + 3), "格位光环", CYAN)
		_tm(Vector2(x, y + 18), aura, w)


func _draw_right_damage(layout: Array) -> void:
	_tab(b.DMG_TAB_TEAM, "我方", b._damage_tab == 0)
	_tab(b.DMG_TAB_ENEMY, "怪物", b._damage_tab == 1)
	var x: float = b.RIGHT_RECT.position.x + 10
	var w: float = b.RIGHT_RECT.size.x - 20
	var y: float = b.RIGHT_RECT.position.y + 56
	var total := 0
	var top := 1
	for row: Dictionary in layout:
		var u: BattleUnit = row["unit"]
		total += u.damage_dealt
		top = maxi(top, u.damage_dealt)
	_t(Vector2(x, y), "总计 %d" % total, MUTED)
	var secs := maxf(0.1, float(b.sim.tick) * b.TICK_SECONDS) if b.sim != null else 1.0
	_t(Vector2(x, y), "%.1f/秒" % (total / secs), MUTED, w, HORIZONTAL_ALIGNMENT_RIGHT)
	if layout.is_empty():
		_t(Vector2(x, y + 20), "暂无数据", MUTED)
	for row: Dictionary in layout:
		var u: BattleUnit = row["unit"]
		var r: Rect2 = row["rect"]
		if r.has_point(_last_mouse):
			draw_rect(r, Color(1, 1, 1, 0.07))
		var col := TEXT if u.is_alive() else Color("7a6f72")
		_t(Vector2(x, r.position.y + 2), b._display_name(u), col)
		_t(Vector2(x, r.position.y + 2), str(u.damage_dealt), col, w, HORIZONTAL_ALIGNMENT_RIGHT)
		_bar(Rect2(x, r.position.y + 15, w, 5), float(u.damage_dealt) / top, BLUE if u.side == 0 else RED)


# ---------------------------------------------------------------------------
# 底部：商店（最上面一行是信息条：等级 / 经验 / 人口 / 金币）
# ---------------------------------------------------------------------------

func _draw_shop() -> void:
	var r: Rect2 = b.SHOP_RECT
	_panel(r)
	_draw_shop_info()
	var open := _run.can_shop()
	_button(b.SHOP_XP_BTN, "经验", Economy.XP_COST, false, open)
	_button(b.SHOP_REFRESH_BTN, "刷新", Economy.REFRESH_COST, false, open)
	for i in _run.shop.size():
		_draw_card(i)
	_button(b.SHOP_LOCK_BTN, "已锁定" if _run.shop_locked else "锁定", -1, _run.shop_locked, open)
	_draw_start()
	if b._drag.is_dragging() and b._drag.source != DragController.Source.SHOP:
		var over := r.has_point(b._drag_point())
		var cover := _sell_cover_rect()
		draw_rect(cover, Color(0.42, 0.10, 0.09, 0.94 if over else 0.62))
		draw_rect(cover, Color("f0936c") if over else Color("a3523f"), false, 1.0)


## 出售时的红色遮罩：不盖信息条，卖之前能看到现在有多少金币（松手范围仍是整个商店面板）。
func _sell_cover_rect() -> Rect2:
	var r: Rect2 = b.SHOP_RECT
	var top: float = b.SHOP_CARD_ORIGIN.y
	return Rect2(r.position.x + 3, top, r.size.x - 6, r.end.y - 3 - top)


func _draw_shop_info() -> void:
	var r: Rect2 = b.SHOP_INFO_RECT
	var y := r.position.y
	var level_rect: Rect2 = b.SHOP_LEVEL_RECT
	var hot := level_rect.has_point(_last_mouse)
	var x := r.position.x
	_t(Vector2(x, y), RunFlowText.INFO_LEVEL % _run.level, GOLD if hot else TEXT)
	var need := _run.xp_to_next_level()
	_bar(Rect2(x + 44, y + 3, 112, 7), 1.0 if need <= 0 else float(_run.exp) / need, BLUE)
	_t(Vector2(x + 162, y), RunFlowText.INFO_LEVEL_MAX if need <= 0 else "%d/%d" % [_run.exp, need],
		GOLD if hot else MUTED)
	x = level_rect.end.x + 10
	draw_rect(Rect2(x - 10, y + 1, 1, 11), Color("4b3f45"))
	var pop: int = b._board_population()
	var cap := _run.deploy_cap()
	_t(Vector2(x, y), RunFlowText.INFO_POPULATION, MUTED)
	_t(Vector2(x + 28, y), "%d/%d" % [pop, cap], RED if pop > cap else (GOLD if pop >= cap else TEXT))
	x += 80
	draw_rect(Rect2(x - 10, y + 1, 1, 11), Color("4b3f45"))
	_coin(Vector2(x, y + 2))
	_t(Vector2(x + 13, y), str(_run.gold), GOLD)


## [{name, color, now, next}]：当前等级和下一级各稀有度的实际概率；满级时没有 next。
func _level_odds_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pool: Array = b._shop_pool
	var now := _run.shop_rarity_odds(pool, b._level_probabilities(_run.level))
	var has_next := _run.xp_to_next_level() > 0
	var next: Array[float] = []
	if has_next:
		next = _run.shop_rarity_odds(pool, b._level_probabilities(_run.level + 1))
	for i in RunState.SHOP_RARITIES.size():
		var rarity := RunState.SHOP_RARITIES[i]
		var row := {"name": rarity, "color": RARITY_COLORS[rarity], "now": now[i]}
		if has_next:
			row["next"] = next[i]
		out.append(row)
	return out


func _draw_level_odds() -> void:
	var rows := _level_odds_rows()
	var has_next: bool = rows[0].has("next")
	var w := 176.0
	var h := 46.0 + rows.size() * 16.0
	var shop: Rect2 = b.SHOP_RECT
	var p := Vector2(shop.position.x, shop.position.y - h - 4)
	_panel(Rect2(p, Vector2(w, h)), INK, GOLD)
	_t(p + Vector2(10, 7), RunFlowText.ODDS_TITLE, GOLD)
	var now_x := p.x + 52
	var next_x := p.x + 112
	var col_w := 54.0
	_t(Vector2(now_x, p.y + 23), RunFlowText.ODDS_LEVEL % _run.level, TEXT, col_w, HORIZONTAL_ALIGNMENT_RIGHT)
	_t(Vector2(next_x, p.y + 23), RunFlowText.ODDS_LEVEL % (_run.level + 1) if has_next else RunFlowText.ODDS_MAX,
		CYAN if has_next else MUTED, col_w, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(p.x + 10, p.y + 38, w - 20, 1), Color("4b3f45"))
	for i in rows.size():
		var row := rows[i]
		var y := p.y + 41 + i * 16
		var col: Color = row["color"]
		_t(Vector2(p.x + 10, y), String(row["name"]), col)
		var now := float(row["now"])
		_t(Vector2(now_x, y), _odds_text(now), col if now > 0.0 else MUTED, col_w, HORIZONTAL_ALIGNMENT_RIGHT)
		if has_next:
			var next := float(row["next"])
			_t(Vector2(next_x, y), _odds_text(next), col if next > 0.0 else MUTED, col_w, HORIZONTAL_ALIGNMENT_RIGHT)


func _odds_text(v: float) -> String:
	return "%d%%" % roundi(v) if is_equal_approx(v, roundf(v)) else "%.1f%%" % v


func _draw_start() -> void:
	var r: Rect2 = b.SHOP_START_BTN
	var labels := ["开战", "战斗中", "结算", "出局"]
	if _run.run_flow:
		labels = ["开战", "战斗中", "结算", "出局", "选去处", "通关", "结束"]
	var in_gear_shop := _run.is_gear_shop()
	var in_visit := _run.is_event() or _run.is_rest()
	var prep := _run.is_prepare() and not _run.is_visit_open()
	var hot := prep and r.has_point(_last_mouse)
	_box(r, Color("a8402c") if hot else (Color("8a3226") if prep else Color("302632")),
		GOLD if prep else Color("4b3f45"))
	if prep:
		draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), Color("d9704e"))
	var fs := 24 if prep else 12
	var label := String(labels[clampi(int(_run.phase), 0, 6)]) if _run.run_flow \
		else String(labels[clampi(int(_run.phase), 0, 3)])
	if in_gear_shop:
		label = RunFlowText.START_BUTTON_LEAVE
	elif in_visit:
		label = RunFlowText.START_BUTTON_NEXT
	_t(Vector2(r.position.x, r.position.y + floorf((r.size.y - fs) * 0.5)),
		label, Color("fff0cf") if prep else MUTED,
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER, prep, fs)


## 再买 1 张能合成到几星：2 / 3；不能合成返回 0。计数口径与 battle_960._try_merge_all 一致；
## 战斗中也算场上的（等结算时合）；结算后场上还是旧单位，改看已经合好的快照。
func _merge_star_after_buy(id: String) -> int:
	var ones := 0
	var twos := 0
	var stars: Array[int] = []
	for e: Variant in _run.bench:
		if e is Dictionary and e.get("unit", null) is BattleUnit and (e["unit"] as BattleUnit).id == id:
			stars.append((e["unit"] as BattleUnit).star)
	if _run.is_settle() or _run.is_game_over():
		for snap: Dictionary in _run.board:
			if str(snap.get("id", "")) == id:
				stars.append(int(snap.get("star", 1)))
	else:
		for u: BattleUnit in b._units:
			if u.side == 0 and not u.summoned and not u.is_token and u.id == id:
				stars.append(u.star)
	for star: int in stars:
		if star == 1:
			ones += 1
		elif star == 2:
			twos += 1
	if ones < 2:
		return 0
	return 3 if twos >= 2 else 2


func _draw_card(i: int) -> void:
	var card: Dictionary = _run.shop[i]
	var r: Rect2 = b._shop_card_rect(i)
	if bool(card.get("sold", false)):
		_box(r, Color("1c1721"), Color("3a3138"))
		_t(Vector2(r.position.x, r.get_center().y - 6), "已签约", Color("6b6068"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var id := str(card.get("id", ""))
	var row := DataLoader.get_character(id)
	var col: Color = RARITY_COLORS.get(str(row.get("rarity", card.get("rarity", ""))), RARITY_COLORS["普通"])
	var hot := r.has_point(_last_mouse) and _run.can_shop()
	var afford := _run.can_afford(int(card["cost"]))
	_box(r, col.darkened(0.72) if not hot else col.darkened(0.58), GOLD if hot else col)
	var tex: Texture2D = b._shop_textures.get(String(card["tex"]), null)
	if tex != null:
		draw_texture_rect(tex, Rect2(r.position.x + (r.size.x - 64) * 0.5, r.position.y - 8, 64, 64), false,
			Color.WHITE if afford else Color(0.62, 0.58, 0.62))
	draw_rect(Rect2(r.position.x + 1, r.end.y - 28, r.size.x - 2, 27), Color("171420"))
	draw_rect(Rect2(r.position.x + 1, r.end.y - 28, r.size.x - 2, 1), col)
	_t(Vector2(r.position.x, r.end.y - 27), String(card["name"]), TEXT if afford else MUTED, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var syn := "%s·%s" % [row.get("race", ""), row.get("class", "")] if not row.is_empty() else String(card["syn"])
	_t(Vector2(r.position.x, r.end.y - 14), syn, MUTED, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var s := str(card["cost"])
	var bw := _tw(s) + 14
	draw_rect(Rect2(r.end.x - bw - 1, r.position.y + 1, bw, 14), Color("171420"))
	_price(Vector2(r.end.x - 3, r.position.y + 2), int(card["cost"]))
	var merge_star := _merge_star_after_buy(id)
	if merge_star > 0:
		draw_rect(Rect2(r.position.x + 1, r.position.y + 1, merge_star * 7 + 3, 11), Color("171420"))
		for k in merge_star:
			_star(Vector2(r.position.x + 4 + k * 7, r.position.y + 4))


# ---------------------------------------------------------------------------
# 场上：头顶血条（生命和法力跟着单位走，不占顶栏）
# ---------------------------------------------------------------------------

func _draw_unit_bars() -> void:
	var hover: Vector2i = b._board_view.hover_cell
	var leader: BattleUnit = b._bet_leader()
	var boss_marks: Dictionary = {}
	for mark: Dictionary in b._boss_preview().get("marks", []):
		boss_marks[mark["unit"]] = RunFlowText.BOSS_MARKS[mark["kind"]]
	for i in b._units.size():
		var u: BattleUnit = b._units[i]
		if not u.is_alive() or (b._drag.is_dragging() and b._drag.unit == u):
			continue
		var hovered := hover.x >= 0 and u.cell_rect().has_point(hover)
		var is_rune_core: bool = false
		if b.has_method("_rune_core_unit"):
			is_rune_core = b._rune_core_unit(u.side) == u
		var foot: Vector2 = b._unit_draw_foot(u)
		var w := 34.0 if u.footprint == 1 else 64.0
		var top := (foot - Vector2(w * 0.5, b._unit_visual_height(i) + 9)).floor()
		top.y = maxf(top.y, 46.0)
		var show_bars: bool = _run.is_battle() or hovered
		if is_rune_core:
			# 核心符文标记：战斗中在血条/星级上方（不重叠）；准备阶段无血条，紧贴自己头顶。
			var marker_y := 0.0
			if show_bars:
				if u.footprint > 1:
					marker_y = top.y - 28.0
				elif u.star > 1:
					marker_y = top.y - 19.0
				else:
					marker_y = top.y - 15.0
			else:
				# 准备阶段无血条：紧贴角色头顶（在星级下方/贴头上方，不重叠）。
				marker_y = top.y + 10.0
			var marker := Vector2(top.x + w * 0.5, marker_y)
			_draw_rune_marker(marker, u.side == 0)
		var tags := _cost_tags(u) if _run.is_prepare() or _run.is_choosing() else []
		if u == leader and not _run.is_settle():
			tags.append([RunFlowText.TAG_LEADER, GOLD])
		if boss_marks.has(u):
			tags.append([boss_marks[u], Color("ff7a5c")])
		_draw_boss_charge(u, foot.x, top.y)
		var tag_y := top.y - (20.0 if u.star > 1 else (13.0 if show_bars else 4.0))
		if is_rune_core:
			tag_y -= 19.0 if u.star > 1 or show_bars else 6.0
		for tag: Array in tags:
			_tag(foot.x, tag_y, tag)
			tag_y -= 14.0
		if not _run.is_battle() and not hovered and u.star <= 1:
			continue
		if _run.is_battle() or hovered:
			_bar(Rect2(top, Vector2(w, 5)), float(u.hp) / maxi(1, u.max_hp), GREEN if u.side == 0 else RED)
			# 奥术过半线：能连放的单位血条正中画 1px 竖线；生命过半亮，跌破变暗（双方都画）。
			if b.has_method("_arcane_bar_state"):
				var arc: Dictionary = b._arcane_bar_state(u)
				if bool(arc.get("visible", false)):
					var lx := roundf(top.x + w * 0.5)
					var lcol := Color("fffdf0") if bool(arc.get("bright", false)) else Color("5f5966")
					draw_rect(Rect2(lx, top.y, 1.0, 5.0), lcol)
			# 连放短暂闪亮：血条外框一圈冰蓝。
			if _chain_flash_until.has(u) and _ui_time < float(_chain_flash_until[u]):
				draw_rect(Rect2(top.x - 1.0, top.y - 1.0, w + 2.0, 7.0), Color(0.56, 0.89, 1.0, 0.72), false, 1.0)
			if u.max_mana > 0:
				_bar(Rect2(top + Vector2(0, 4), Vector2(w, 4)), float(u.mana) / u.max_mana, BLUE)
			var oath_state: Dictionary = b._oath_bar_state(u)
			if bool(oath_state.get("visible", false)):
				var by := top.y + (8.0 if u.max_mana > 0 else 5.0)
				var flashing := _oath_flash_until.has(u) and _ui_time < float(_oath_flash_until[u])
				var oath_frac := 1.0 if flashing else float(oath_state.get("fraction", 0.0))
				_bar(Rect2(Vector2(top.x, by), Vector2(w, 4)), oath_frac,
					Color.WHITE if flashing else GOLD)
			# 诅咒层数：血条右侧紫色 12 号数字（仅在战斗中有诅咒时显示，数字变化不闪烁）
			var curse_n: int = b._curse_stacks(u) if b.has_method("_curse_stacks") else 0
			if curse_n > 0 and _run.is_battle():
				var ctext := str(curse_n)
				var ctw := _tw(ctext)
				var cx := top.x + w + 4.0
				if cx + ctw > 954.0:
					cx = maxf(2.0, top.x - ctw - 4.0)
				_t(Vector2(cx, top.y - 4.0), ctext, CURSE_COLOR, -1,
					HORIZONTAL_ALIGNMENT_LEFT, true)
			if u.footprint > 1:
				_t(top - Vector2(20, 14), b._display_name(u), TEXT, w + 40, HORIZONTAL_ALIGNMENT_CENTER, true)
		if u.star > 1:
			for k in u.star:
				var sp := top + Vector2(w * 0.5 - u.star * 3.5 + k * 7, -7 if u.footprint == 1 else -20)
				draw_rect(Rect2(sp - Vector2.ONE, Vector2(7, 7)), LINE_DARK)
				_star(sp)


## Boss 蓄力：名字上面写技能名，下面一条越走越满。
func _draw_boss_charge(u: BattleUnit, center_x: float, top_y: float) -> void:
	var rule: MonsterRules = b._monster_rule()
	if rule == null or not _run.is_battle():
		return
	var charge := rule.charge_of(u, b.sim.tick)
	if charge.is_empty():
		return
	var title := str(MonsterRules.skill_row(str(charge["skill"]))["name_zh"])
	var r := Rect2(roundf(center_x - 40.0), maxf(34.0, top_y - 44.0), 80.0, 27.0)
	_box(r, Color("2a1418"), Color("ff7a5c"))
	_t(r.position + Vector2(0, 4), title, Color("ffd2b8"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_bar(Rect2(r.position + Vector2(4, 18), Vector2(r.size.x - 8.0, 6)), float(charge["progress"]), Color("ff7a5c"))


## 这名角色下次上场要付的代价：[[文字, 颜色]]。
func _cost_tags(u: BattleUnit) -> Array:
	var out: Array = []
	if u.side == 0 and u.next_hp_cut > 0:
		out.append([RunFlowText.TAG_HP_CUT % u.next_hp_cut, BLOOD_FLOAT_COLOR])
	if u.side == 0 and u.next_silence:
		out.append([RunFlowText.TAG_SILENCE, CURSE_COLOR])
	return out


## 角色头顶的小字条，带深色底，压在石台和树丛上也看得清。
func _tag(center_x: float, y: float, tag: Array) -> void:
	var w := _tw(str(tag[0])) + 4.0
	var x := roundf(center_x - w * 0.5)
	draw_rect(Rect2(x, roundf(y), w, 13), INK)
	_t(Vector2(x + 2.0, roundf(y)), str(tag[0]), tag[1])


func _bench_slot_rect(slot: int) -> Rect2:
	return Rect2(b.BENCH_RECT.position + Vector2(slot * b.BENCH_SLOT_SIZE.x + 3.0, 1.0), Vector2(58, 56))


func _draw_bench_tags() -> void:
	for i in _run.bench.size():
		var entry: Variant = _run.bench[i]
		if not (entry is Dictionary) or not (entry.get("unit", null) is BattleUnit):
			continue
		var r := _bench_slot_rect(i)
		var y := r.position.y
		for tag: Array in _cost_tags(entry["unit"]):
			_tag(r.get_center().x, y, tag)
			y += 14.0


## 事件里选角色或装备：能选的画亮框，选中的画金框。
func _draw_pick_marks() -> void:
	if b._choice_panel == null or not b._choice_panel.is_prompt() or b._visit_pick.is_empty():
		return
	var choice_i := int(b._visit_pick["choice"])
	if RunEvents.needs_gear(_run.event_choices()[choice_i]):
		var rows: Array = b._inventory_rows()
		var per_page: int = b.INVENTORY_COLUMNS * b.INVENTORY_ROWS
		for i in per_page:
			var at: int = b._inventory_page * per_page + i
			if at < rows.size() and _run.event_gear_reason(choice_i, str(rows[at]["id"])) == "":
				_pick_mark(b._inventory_cell_rect(i), str(rows[at]["id"]) == str(b._visit_pick["gear"]))
		return
	for u: BattleUnit in _run.event_targets(choice_i, b._units):
		var i: int = b._units.find(u)
		if i < 0:
			_pick_mark(_bench_slot_rect(_run.bench_index_of(u)), u == b._visit_pick["unit"])
			continue
		var foot: Vector2 = b._unit_draw_foot(u)
		var h: float = b._unit_visual_height(i)
		_pick_mark(Rect2(roundf(foot.x - 26.0), roundf(foot.y - h - 4.0), 52, h + 9.0), u == b._visit_pick["unit"])


## 四个角的框；选中的更粗。
func _pick_mark(r: Rect2, chosen: bool) -> void:
	var col := GOLD if chosen else CYAN
	var t := 3.0 if chosen else 2.0
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := r.position + r.size * c
		for size: Vector2 in [Vector2(12, t), Vector2(t, 12)]:
			draw_rect(Rect2(p - size * c, size).grow(1.0), LINE_DARK)
		for size: Vector2 in [Vector2(12, t), Vector2(t, 12)]:
			draw_rect(Rect2(p - size * c, size), col)


## 核心符文标记（现有绘制手段，不新增贴图）：加粗深色描边 + 深色底 + 菱形符文 + 亮色内芯。
func _draw_rune_marker(c: Vector2, for_player: bool = true) -> void:
	var r := 5.5
	var pts := PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0),
	])
	var inner := PackedVector2Array([
		c + Vector2(0, -2.8), c + Vector2(2.8, 0), c + Vector2(0, 2.8), c + Vector2(-2.8, 0),
	])
	# 深色外描边（比符文本体大一圈）
	var back := PackedVector2Array([
		c + Vector2(0, -r - 1.8), c + Vector2(r + 1.8, 0), c + Vector2(0, r + 1.8), c + Vector2(-r - 1.8, 0),
	])
	draw_colored_polygon(back, Color("0c0914"))
	draw_colored_polygon(pts, Color("1a1524"))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, GOLD if for_player else Color("f0936c"), 1.8)
	draw_colored_polygon(inner, CYAN if for_player else Color("ffd0a0"))


## 横扫弧光：以主目标为中心的一道短月牙弧光（透视压扁的椭圆弧，半径约 1 格），约 0.2 秒淡出。
func _draw_sweep_fx() -> void:
	for raw: Dictionary in _sweep_fx:
		var center_unit: BattleUnit = raw.get("center", null) as BattleUnit
		if center_unit == null:
			continue
		var dur := maxf(0.01, float(raw.get("dur", 0.2)))
		var k := clampf(float(raw.get("t", 0.0)) / dur, 0.0, 1.0)
		var alpha := (1.0 - k) * (1.0 - k * 0.35)
		var c: Vector2 = b._unit_draw_foot(center_unit) + Vector2(0, -5)
		var rx := 46.0
		var ry := rx * 0.42
		# 弧光随时间扫过主目标周围：从左上开始，展开约 140 度。
		var a0 := -2.55 + k * 0.25
		var span := 2.45 * (0.45 + 0.55 * k)
		var n := 18
		var pts := PackedVector2Array()
		var inner := PackedVector2Array()
		for i: int in n + 1:
			var tt := float(i) / float(n)
			var ang := a0 + span * tt
			pts.append((c + Vector2(cos(ang) * rx, sin(ang) * ry)).floor())
			inner.append((c + Vector2(cos(ang) * rx * 0.84, sin(ang) * ry * 0.84)).floor())
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.10, 0.07, 0.14, 0.85 * alpha), 5.0)
			draw_polyline(pts, Color(SWEEP_FX_COLOR.r, SWEEP_FX_COLOR.g, SWEEP_FX_COLOR.b, alpha), 2.6)
			draw_polyline(inner, Color(1.0, 0.96, 0.82, 0.65 * alpha), 1.2)
		# 弧尾一点闪光
		if pts.size() >= 2:
			var tail: Vector2 = pts[pts.size() - 1]
			draw_circle(tail, 2.6, Color(1.0, 0.95, 0.8, 0.85 * alpha))


## 飘字列表（绘制与测试共用）：叠生命 +N 绿、献血 -N 红、连放 冰蓝、反噬 -N 橙（全挡灰白）、
## 4 档回血 +N 青绿、斩杀 金；同一单位同时出现时按列上下错开不重叠。
func _floater_views() -> Array[Dictionary]:
	var views: Array[Dictionary] = []
	if b == null:
		return views
	var stores: Array = [
		["hp", _hp_floaters], ["blood", _blood_floaters],
		["chain", _chain_floaters], ["backlash", _backlash_floaters],
		["arcane_heal", _arcane_heal_floaters], ["exec", _exec_floaters],
		["arrow_dmg", _arrow_dmg_floaters], ["dodge", _dodge_floaters],
		["root", _root_floaters], ["stun", _stun_floaters], ["glove", _glove_floaters],
		["heavy", _heavy_floaters],
	]
	for entry: Array in stores:
		var kind := str(entry[0])
		var store: Dictionary = entry[1]
		for raw: Variant in store.keys():
			if not (raw is BattleUnit):
				continue
			var u: BattleUnit = raw as BattleUnit
			var i: int = (b._units as Array).find(u)
			if i < 0:
				continue
			var f: Dictionary = store[raw]
			var elapsed := _ui_time - float(f.get("start_t", 0.0))
			if elapsed < 0.0 or elapsed > 1.0:
				continue
			var foot: Vector2 = b._unit_draw_foot(u)
			var vh: float = b._unit_visual_height(i)
			var w := 38.0 if u.footprint == 1 else 64.0
			var rise := (10.0 if kind == "exec" else 12.0) * clampf(elapsed, 0.0, 1.0)
			var p := Vector2(foot.x - w * 0.5, foot.y - vh - 25.0 - rise)
			var alpha := 1.0 if elapsed <= 0.65 else clampf((1.0 - elapsed) / 0.35, 0.0, 1.0)
			var col := TEXT
			var text := ""
			match kind:
				"hp":
					col = HP_FLOAT_COLOR
					text = "+%d" % int(f.get("amount", 0))
				"blood":
					col = BLOOD_FLOAT_COLOR
					text = "-%d" % int(f.get("amount", 0))
				"chain":
					col = CHAIN_FLOAT_COLOR
					var cnt := int(f.get("count", 1))
					text = "连放" if cnt <= 1 else ("连放×%d" % cnt)
				"backlash":
					var hp_loss := int(f.get("hp_loss", 0))
					var absorbed := int(f.get("absorbed", 0))
					col = BACKLASH_FLOAT_COLOR if hp_loss > 0 else SHIELDED_FLOAT_COLOR
					text = "-%d" % (hp_loss if hp_loss > 0 else absorbed)
				"arcane_heal":
					col = ARCANE_HEAL_FLOAT_COLOR
					text = "+%d" % int(f.get("amount", 0))
				"exec":
					col = EXEC_FLOAT_COLOR
					text = "斩杀"
				"arrow_dmg":
					col = ARROW_DMG_FLOAT_COLOR
					text = "-%d" % int(f.get("amount", 0))
				"dodge":
					col = DODGE_FLOAT_COLOR
					text = "闪避"
				"root":
					col = ROOT_FLOAT_COLOR
					text = "缠住"
				"stun":
					col = STUN_FLOAT_COLOR
					text = "眩晕"
				"glove":
					col = GLOVE_FLOAT_COLOR
					text = "+%d金" % int(f.get("amount", 0))
				"heavy":
					col = HEAVY_FLOAT_COLOR
					text = "重击 -%d" % int(f.get("amount", 0))
			col.a = alpha
			views.append({
				"unit": u, "kind": kind, "text": text, "color": col, "pos": p, "width": w,
			})
	# 上下错开：同一单位同时出现的飘字各占一行（血条上方从下往上）。
	var present := {}
	for v0: Dictionary in views:
		var uu: BattleUnit = v0["unit"]
		if not present.has(uu):
			present[uu] = {}
		(present[uu] as Dictionary)[str(v0["kind"])] = true
	var row_order := ["hp", "blood", "backlash", "arcane_heal", "arrow_dmg", "heavy", "chain", "dodge", "root", "stun", "glove"]
	for v: Dictionary in views:
		var unit_v: BattleUnit = v["unit"]
		var kinds: Dictionary = present.get(unit_v, {})
		var slot := 0
		if str(v["kind"]) == "exec":
			var others := 0
			for kk: String in row_order:
				if kinds.has(kk):
					others += 1
			slot = maxi(1, others)
		else:
			slot = 0
			for kk: String in row_order:
				if kk == str(v["kind"]):
					break
				if kinds.has(kk):
					slot += 1
		v["pos"] = (v["pos"] as Vector2) - Vector2(0, float(slot) * FLOAT_ROW_STEP)
	return views


## 飘字绘制：各颜色区分；同单位同时出现时上下错开。
func _draw_floaters() -> void:
	if b == null:
		return
	if _hp_floaters.is_empty() and _blood_floaters.is_empty() and _exec_floaters.is_empty() \
			and _chain_floaters.is_empty() and _backlash_floaters.is_empty() \
			and _arcane_heal_floaters.is_empty() and _dodge_floaters.is_empty() \
			and _root_floaters.is_empty() and _stun_floaters.is_empty() and _glove_floaters.is_empty() \
			and _arrow_dmg_floaters.is_empty() and _heavy_floaters.is_empty():
		return
	for raw: Dictionary in _floater_views():
		var p: Vector2 = raw["pos"]
		var fw := float(raw.get("width", 38.0))
		_t(p, str(raw["text"]), raw["color"] as Color, fw, HORIZONTAL_ALIGNMENT_CENTER, true)


## 箭矢飞行：短线从射手飞向目标，0.2 秒；同一轮齐射的多支箭同时起飞。
func _draw_arrow_flights() -> void:
	for raw: Dictionary in _arrow_flights:
		var from: Vector2 = raw.get("from", Vector2.ZERO)
		var to: Vector2 = raw.get("to", Vector2.ZERO)
		var dur := maxf(0.01, float(raw.get("dur", 0.2)))
		var k := clampf(float(raw.get("t", 0.0)) / dur, 0.0, 1.0)
		var head := from.lerp(to, k)
		var tail := from.lerp(to, maxf(0.0, k - 0.22))
		if head.distance_to(tail) < 1.0:
			tail = head - (to - from).normalized() * 2.0
		draw_line(tail.floor(), head.floor(), Color("3a2a1a"), 4.0)
		draw_line(tail.floor(), head.floor(), Color("ffe6b0"), 2.0)
		draw_rect(Rect2(head.floor() - Vector2(1, 1), Vector2(3, 3)), Color("fff4cf"))


# ---------------------------------------------------------------------------
# 提示 / 拖拽 / 悬浮说明 / 结算
# ---------------------------------------------------------------------------

func _draw_messages() -> void:
	var line: String = b._aura_preview_line(b._aura_preview_now()) if _run.is_prepare() else ""
	if line != "":
		var w := minf(_tw(line) + 20, 640)
		var r := Rect2(roundf(480 - w * 0.5), 40, w, 20)
		_panel(r)
		_t(r.position + Vector2(10, 4), line, CYAN, w - 20)
	if b._hint_text != "":
		var w := _tw(b._hint_text) + 24
		var r := Rect2(roundf(480 - w * 0.5), 176, w, 22)
		_panel(r, INK, GOLD)
		_t(r.position + Vector2(12, 5), b._hint_text, GOLD)


func _draw_drag() -> void:
	var p: Vector2 = b._drag_point().round()
	if b._equip_drag_active:
		var erow: Dictionary = DataLoader.get_equipment(b._equip_drag_id)
		if not erow.is_empty():
			_draw_item_icon(erow, p - Vector2(16, 16))
			_t(p + Vector2(-40, 20), str(erow.get("name_zh", "")), TEXT, 80, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	if b._drag_tex != null:
		var s: Vector2 = b._drag_tex.get_size() if b._drag_tex.get_width() <= 64 else Vector2(64, 64)
		draw_texture_rect(b._drag_tex, Rect2((p - Vector2(s.x * 0.5, s.y * 0.7)).round(), s), false, Color(1, 1, 1, 0.92))
	var shop: Rect2 = b.SHOP_RECT
	if b._drag.source != DragController.Source.SHOP:
		var over := shop.has_point(p)
		_t(Vector2(shop.position.x, _sell_cover_rect().position.y + 6), "%s  +%d 金币" % ["松手解约" if over else "拖到这里解约", b._drag_refund()],
			GOLD if over else TEXT, shop.size.x, HORIZONTAL_ALIGNMENT_CENTER, true)
	if b._drag_name != "" and not shop.has_point(p):
		_t(p + Vector2(-40, 22), b._drag_name, TEXT, 80, HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_tooltips() -> void:
	if b._forge_open:
		return
	var next := _next_hint()
	if not next.is_empty() and (next["rect"] as Rect2).has_point(_last_mouse):
		var nr: Rect2 = next["rect"]
		_tooltip(Vector2(nr.position.x, nr.end.y + 4.0),
			RunFlowText.NEXT_TITLE_BATTLE if _run.is_battle() else RunFlowText.NEXT_TITLE, BACKLASH_FLOAT_COLOR,
			_wrap_text("\n".join(PackedStringArray(next["lines"])), 240.0), 260.0)
		return
	if hover_boss_skill != "":
		var skill := MonsterRules.skill_row(hover_boss_skill)
		_tooltip(Vector2(BOSS_SKILL_RIGHT - 340.0, BOSS_SKILL_Y + 24.0), str(skill["name_zh"]), CYAN,
			_wrap_text("%s\n%s" % [skill["desc_zh"], skill["preview_zh"]], 320.0), 340.0)
		return
	var perk := _perk_tooltip()
	if not perk.is_empty():
		var pr: Rect2 = perk["rect"]
		_tooltip(Vector2(pr.position.x, pr.end.y + PERK_PAD + 2.0), str(perk["title"]), perk["color"],
			_wrap_text(str(perk["body"]), 200.0), 220.0)
		return
	var rows := _synergy_rows()
	var sr := _synergy_rect(rows.size())
	if sr.has_point(_last_mouse) and not rows.is_empty():
		var i := int((_last_mouse.y - sr.position.y - 22) / SYNERGY_ROW)
		if _last_mouse.y >= sr.position.y + 22 and i < rows.size():
			var lines := PackedStringArray()
			for k in range(1, 6):
				var text := str(rows[i]["row"].get("tier%d_effect" % k, ""))
				if text != "":
					lines.append(("▶ " if k == int(rows[i]["tier"]) else "") + text)
			var tooltip_w := 190.0
			if String(rows[i]["name"]) == "人族":
				tooltip_w = 260.0
			elif String(rows[i]["name"]) == "兽人":
				tooltip_w = 400.0
			elif String(rows[i]["name"]) == "刺客":
				tooltip_w = 400.0
			elif String(rows[i]["name"]) == "野兽":
				tooltip_w = 360.0
			elif String(rows[i]["name"]) == "法师":
				tooltip_w = 400.0
			elif String(rows[i]["name"]) == "精灵" or String(rows[i]["name"]) == "游侠":
				tooltip_w = 400.0
			elif String(rows[i]["name"]) == "矮人" or String(rows[i]["name"]) == "战士" or String(rows[i]["name"]) == "重甲":
				tooltip_w = 400.0
			if String(rows[i]["name"]) == "人族":
				var human_lines: Array = b._human_talent_tooltip_lines()
				if not human_lines.is_empty():
					for hl: Variant in human_lines:
						lines.append(str(hl))
			if String(rows[i]["name"]) == "矮人" and b.has_method("_rune_core_tooltip_line"):
				lines.append(b._rune_core_tooltip_line())
			_tooltip(Vector2(sr.end.x + 4, _last_mouse.y - 10), rows[i]["name"], rows[i]["color"],
				"\n".join(lines), tooltip_w)
		return
	var hit: Dictionary = b._inventory_row_at(_last_mouse)
	if not hit.is_empty():
		if b._inventory_tab == 0:
			_tooltip(Vector2(b.INVENTORY_RECT.end.x + 4, _last_mouse.y - 20), str(hit.get("name_zh", "")),
				_equip_color(hit).lightened(0.25), b._equip_tooltip_text(hit), 240.0)
		else:
			var fx: Dictionary = DataLoader.get_effect(str(hit.get("effect_id", "")))
			_tooltip(Vector2(b.INVENTORY_RECT.end.x + 4, _last_mouse.y - 20), str(hit.get("name_zh", "")),
				_equip_color(hit).lightened(0.25), "%s\n%s" % [hit.get("rarity", ""), fx.get("desc_zh", "")], 220.0)
		return
	if _run.can_shop() or _run.is_choosing():
		var card_i: int = b._shop_card_at(_last_mouse)
		if card_i >= 0 and card_i < _run.shop.size():
			_draw_shop_card_tooltip(_run.shop[card_i], card_i)
			return


## 商店卡悬停说明（角色信息 + 技能说明；固定宽度避免溢出，放在卡片上方）。
func _draw_shop_card_tooltip(card: Dictionary, card_i: int) -> void:
	var id := str(card.get("id", ""))
	var row: Dictionary = DataLoader.get_character(id)
	if row.is_empty():
		return
	var title := str(row.get("name_zh", card.get("name", id)))
	var title_col: Color = RARITY_COLORS.get(str(row.get("rarity", "")), TEXT).lightened(0.25)
	var lines := PackedStringArray()
	lines.append("%s / %s · %s · %d 金" % [
		row.get("race", ""), row.get("class", ""), row.get("rarity", ""), int(row.get("cost", 0))])
	lines.append("生命 %s  攻击 %s  防御 %s" % [
		str(row.get("hp", "")), str(row.get("atk", "")), str(row.get("def", ""))])
	var mana_text := str(row.get("mana", 0))
	lines.append("攻速 %s  射程 %s  法力 %s" % [
		str(row.get("atk_speed", "")), str(row.get("range", "")), mana_text])
	var skill_id := str(row.get("skill_id", ""))
	if skill_id != "":
		var srow: Dictionary = DataLoader.get_skill(skill_id)
		if not srow.is_empty():
			var sn := str(srow.get("name_zh", ""))
			var sd := str(srow.get("desc_zh", ""))
			if sn != "":
				lines.append("技能·%s：%s" % [sn, sd])
	var card_rect: Rect2 = b._shop_card_rect(card_i)
	var shop: Rect2 = b.SHOP_RECT
	var body := "\n".join(lines)
	var tw := 260.0
	var th := _wrap_h(body, tw - 20.0) + 30.0
	var px := clampf(card_rect.position.x - 20.0, 6.0, 960.0 - tw - 6.0)
	var py := clampf(shop.position.y - th - 4.0, 6.0, 534.0 - th)
	_tooltip(Vector2(px, py), title, title_col, body, tw)


func _draw_settle() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.04, 0.03, 0.07, 0.62))
	var h: float = 104 + _wrap_h(b._result_text, 300)
	var r := Rect2(300, roundf(250 - h * 0.5), 360, h)
	_panel(r, INK, GOLD)
	_t(r.position + Vector2(0, 16), "本局结束" if _run.is_game_over() else "战斗结算", GOLD,
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
	draw_rect(Rect2(r.position + Vector2(30, 50), Vector2(r.size.x - 60, 1)), BRONZE)
	_tm(r.position + Vector2(30, 60), b._result_text, 300)
	var hint := "点击继续" if (_run.is_settle() or _run.run_flow) else "点击或按 R 重新开始"
	_t(Vector2(r.position.x, r.end.y - 24), hint, CYAN, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
