# -*- coding: utf-8 -*-
## 960×540 战斗界面：只负责画，点击区域常量和状态都在 battle_960.gd。
## 全部文字用 12px 像素字体的整数倍（12 / 24），保证 2× 显示时锐利。
class_name BattleHud960
extends Node2D

const FONT := preload("res://assets/fonts/fusion_pixel_12_zh_hans.woff2")
const FS := 12

const INK := Color("171420e6")
const INK_SOFT := Color("241e2ce6")
const LINE_DARK := Color("0c0a12")
const BRONZE := Color("7d5f3c")
const BRONZE_HI := Color("b8904f")
const GOLD := Color("f6d27c")
const TEXT := Color("f4ead6")
const MUTED := Color("ab9f8e")
const CYAN := Color("86d3d6")
const GREEN := Color("83c95c")
const RED := Color("d9583f")
const BLUE := Color("5fa4e0")
const CURSE_COLOR := Color("c48cff")
const HP_FLOAT_COLOR := Color("a8e36a")
const BLOOD_FLOAT_COLOR := Color("ff7a6a")
const EXEC_FLOAT_COLOR := Color("ffd166")
const CHAIN_FLOAT_COLOR := Color("8fe3ff")       ## 连放：冰蓝
const BACKLASH_FLOAT_COLOR := Color("ff9d3f")    ## 反噬：橙色
const SHIELDED_FLOAT_COLOR := Color("dcdce4")    ## 反噬被护盾全挡：灰白
const ARCANE_HEAL_FLOAT_COLOR := Color("4fe3b5") ## 4 档回血：青绿
const DODGE_FLOAT_COLOR := Color("dcdce4")       ## 闪避：灰白
const ROOT_FLOAT_COLOR := Color("9cab62")        ## 缠住：褐绿
const GLOVE_FLOAT_COLOR := Color("ffd166")       ## 点金手套：金色
const ARROW_DMG_FLOAT_COLOR := Color("ffe6b0")   ## 齐射箭伤：暖白
const HEAVY_FLOAT_COLOR := Color("ffb347")       ## 重击伤害：橙金（与普通区分）
const SWEEP_FX_COLOR := Color("ffd27a")
const FLOAT_ROW_STEP := 14.0

const RARITY_COLORS := {
	"普通": Color("a39a8c"),
	"优秀": Color("76b85a"),
	"卓越": Color("5b9ddb"),
	"英雄": Color("b57ad6"),
	"传说": Color("efb545"),
	"神话": Color("ee6f4c"),
}
const TRAIT_COLORS: Array[Color] = [
	Color("d9a44c"), Color("6fa8dc"), Color("7fbf62"), Color("b98ad4"),
	Color("dc7b55"), Color("5fc0b4"), Color("d884a4"), Color("a9b36a"),
]
const PHASE_NAMES := ["准备", "战斗", "结算", "出局"]
const SYNERGY_POS := Vector2(6, 8)
const SYNERGY_W := 130.0
const SYNERGY_ROW := 21.0
const SYNERGY_MAX_ROWS := 12

var b: Node2D
var _run: RunState
var _asc := 10.0
var _last_mouse := Vector2.INF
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
var _glove_floaters: Dictionary = {}
var _arrow_dmg_floaters: Dictionary = {}
## 箭矢飞行表现：[{from, to, t, dur}]
var _arrow_flights: Array = []
## 符文工坊：重击伤害飘字（0.5 秒合并）与横扫弧光（约 0.2 秒）。
var _heavy_floaters: Dictionary = {}
var _sweep_fx: Array = []


func setup(battle: Node2D) -> void:
	b = battle
	_run = b._run
	_asc = roundf(FONT.get_ascent(FS)) - 2.0   # 字形上方有 2px 留白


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
	_glove_floaters.clear()
	_arrow_dmg_floaters.clear()
	_arrow_flights.clear()
	_heavy_floaters.clear()
	_sweep_fx.clear()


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
	var m := get_local_mouse_position()
	if m != _last_mouse:
		_last_mouse = m
		queue_redraw()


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
			or not _dodge_floaters.is_empty() or not _root_floaters.is_empty() \
			or not _glove_floaters.is_empty() or not _arrow_dmg_floaters.is_empty() \
			or not _arrow_flights.is_empty() or not _heavy_floaters.is_empty() \
			or not _sweep_fx.is_empty():
		queue_redraw()


func _draw() -> void:
	if b == null:
		return
	_draw_unit_bars()
	_draw_sweep_fx()
	_draw_arrow_flights()
	_draw_floaters()
	_draw_top()
	_draw_synergy()
	_draw_inventory()
	_draw_right()
	_draw_shop()
	_draw_messages()
	if _run.is_settle() or _run.is_game_over():
		_draw_settle()
		return
	if _run.hunt_ledger_signed:
		var score_text: String = _run.hunt_score_text()
		_t(Vector2(b.TOP_RECT.end.x + 8.0, b.TOP_RECT.position.y + 7.0), score_text, GOLD, -1,
			HORIZONTAL_ALIGNMENT_LEFT, true)
	if b._drag.is_dragging() or b._equip_drag_active:
		_draw_drag()
	elif not b._forge_open:
		_draw_tooltips()
	if b._forge_open:
		_draw_forge()


# ---------------------------------------------------------------------------
# 基础件
# ---------------------------------------------------------------------------

## pos 是文字左上角。
func _t(pos: Vector2, text: String, color := TEXT, width := -1.0,
		align := HORIZONTAL_ALIGNMENT_LEFT, outline := false, fs := FS) -> void:
	var p := Vector2(roundf(pos.x), roundf(pos.y) + _asc * (float(fs) / FS))
	if outline:
		for o: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_string(FONT, p + o, text, align, width, fs, LINE_DARK)
	draw_string(FONT, p, text, align, width, fs, color)


func _tw(text: String, fs := FS) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _wrap_h(text: String, width: float) -> float:
	return FONT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, FS,
		-1, TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND).y


func _tm(pos: Vector2, text: String, width: float, color := TEXT) -> void:
	draw_multiline_string(FONT, pos + Vector2(0, _asc), text, HORIZONTAL_ALIGNMENT_LEFT, width, FS,
		-1, color, TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND)


## 深色底 + 铜边 + 缺角，所有面板共用。
func _panel(r: Rect2, fill := INK, edge := BRONZE) -> void:
	var skin: BattleUiSkin = b._skin
	if skin != null and skin.panel_style != null:
		draw_style_box(skin.panel_style, r)
		return
	draw_rect(Rect2(r.position + Vector2(2, 0), r.size - Vector2(4, 0)), LINE_DARK)
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size - Vector2(0, 4)), LINE_DARK)
	var i := r.grow(-1.0)
	draw_rect(Rect2(i.position + Vector2(2, 0), i.size - Vector2(4, 0)), edge)
	draw_rect(Rect2(i.position + Vector2(0, 2), i.size - Vector2(0, 4)), edge)
	draw_rect(r.grow(-2.0), Color(fill, 1.0))
	draw_rect(Rect2(r.position + Vector2(4, 1), Vector2(r.size.x - 8, 1)), BRONZE_HI if edge == BRONZE else edge)


func _box(r: Rect2, fill: Color, edge: Color) -> void:
	draw_rect(r, edge)
	draw_rect(r.grow(-1.0), fill)


func _bar(r: Rect2, frac: float, col: Color) -> void:
	draw_rect(r, LINE_DARK)
	var i := r.grow(-1.0)
	draw_rect(i, Color("3a2f3a"))
	var w := roundf(i.size.x * clampf(frac, 0.0, 1.0))
	if w > 0.0:
		draw_rect(Rect2(i.position, Vector2(w, i.size.y)), col)
		if i.size.y >= 3.0:
			draw_rect(Rect2(i.position, Vector2(w, 1)), col.lightened(0.35))


func _coin(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(1, 0), Vector2(6, 8)), Color("8a5424"))
	draw_rect(Rect2(p + Vector2(0, 1), Vector2(8, 6)), Color("8a5424"))
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(6, 6)), Color("eab14a"))
	draw_rect(Rect2(p + Vector2(2, 1), Vector2(3, 1)), Color("ffeaa6"))
	draw_rect(Rect2(p + Vector2(3, 3), Vector2(2, 3)), Color("a86a2b"))


## 保险单 = 生命；失去的画成空框。
func _policy(p: Vector2, on: bool) -> void:
	draw_rect(Rect2(p, Vector2(9, 11)), LINE_DARK)
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(7, 9)), Color("f0e2c0") if on else Color("3a323c"))
	if on:
		draw_rect(Rect2(p + Vector2(2, 3), Vector2(5, 1)), Color("b39a72"))
		draw_rect(Rect2(p + Vector2(2, 5), Vector2(3, 1)), Color("b39a72"))
		draw_rect(Rect2(p + Vector2(5, 7), Vector2(2, 2)), RED)


func _star(p: Vector2, col := GOLD) -> void:
	draw_rect(Rect2(p + Vector2(2, 0), Vector2(1, 5)), col)
	draw_rect(Rect2(p + Vector2(0, 1), Vector2(5, 2)), col)
	draw_rect(Rect2(p + Vector2(1, 3), Vector2(3, 1)), col)


func _tab(r: Rect2, label: String, active: bool) -> void:
	var skin: BattleUiSkin = b._skin
	var style: StyleBoxTexture = null
	if skin != null:
		style = skin.tab_active_style if active else skin.tab_style
	if style != null:
		draw_style_box(style, r)
	else:
		var hot := r.has_point(_last_mouse)
		_box(r, Color("4a3626") if active else Color("2b2431"),
			GOLD if active else (BRONZE_HI if hot else Color("4b3f45")))
	_t(r.position + Vector2(0, (r.size.y - 12) * 0.5), label, GOLD if active else MUTED,
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _arrow(r: Rect2, left: bool, enabled: bool) -> void:
	_box(r, Color("2b2431"), Color("4b3f45"))
	var col := GOLD if enabled else Color("5a5058")
	var c := (r.position + r.size * 0.5).floor()
	for i in 4:
		var x := c.x + (i - 2 if left else 1 - i)
		draw_rect(Rect2(x, c.y - i, 1, i * 2 + 1), col)


# ---------------------------------------------------------------------------
# 顶部：回合 / 等级 / 人口 / 保险
# ---------------------------------------------------------------------------

func _draw_top() -> void:
	var r: Rect2 = b.TOP_RECT
	_panel(r)
	var y := r.position.y + 7
	var x := r.position.x + 10
	# 结算时 round_num 已经进位，这里仍显示刚打完的那一回合
	var shown: int = int(_run.last_settle.get("round", _run.round_num)) if _run.is_settle() else _run.round_num
	_t(Vector2(x, y), "第 %d 回合" % shown)
	x += _tw("第 %d 回合" % shown) + 6
	var phase := String(PHASE_NAMES[clampi(int(_run.phase), 0, 3)])
	_t(Vector2(x, y), phase, CYAN if _run.is_prepare() else Color("f0936c"))
	x = r.position.x + 112
	draw_rect(Rect2(x - 9, y, 1, 12), Color("4b3f45"))
	var lv := "等级 %d" % _run.level
	_t(Vector2(x, y), lv)
	x += _tw(lv) + 6
	var need := _run.xp_to_next_level()
	_bar(Rect2(x, y + 3, 42, 7), 1.0 if need <= 0 else float(_run.exp) / need, BLUE)
	_t(Vector2(x + 46, y), "满级" if need <= 0 else "%d/%d" % [_run.exp, need], MUTED)
	x = r.position.x + 252
	draw_rect(Rect2(x - 9, y, 1, 12), Color("4b3f45"))
	var pop: int = b._board_population()
	var cap := _run.population_cap()
	_t(Vector2(x, y), "人口", MUTED)
	_t(Vector2(x + 28, y), "%d/%d" % [pop, cap], GOLD if pop >= cap else TEXT)
	x = r.position.x + 326
	draw_rect(Rect2(x - 9, y, 1, 12), Color("4b3f45"))
	_t(Vector2(x, y), "保险", MUTED)
	for i in maxi(RunState.START_INSURANCE, _run.insurance):
		_policy(Vector2(x + 28 + i * 12, y), i < _run.insurance)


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
	_panel(Rect2(base.position, Vector2(base.size.x, 146 + mana_h + aura_h)))
	var y := base.position.y + 32
	_t(Vector2(x, y), b._display_name(u), GOLD if u.side == 0 else Color("f0936c"))
	for i in u.star:
		_star(Vector2(x + w - 6 - i * 7, y + 4))
	y += 16
	var row: Dictionary = DataLoader.get_character(u.id) if u.side == 0 else {}
	var sub := "敌方" if u.side == 1 else "%s / %s" % [row.get("race", "—"), row.get("class", "—")]
	_t(Vector2(x, y), sub, MUTED)
	y += 18
	_bar(Rect2(x, y, w, 8), float(u.hp) / maxi(1, u.max_hp), GREEN if u.side == 0 else RED)
	var hp_label := "生命" if u.stacked_hp <= 0 else "生命 +%d" % u.stacked_hp
	_t(Vector2(x, y + 10), hp_label, GOLD if u.stacked_hp > 0 else MUTED)
	_t(Vector2(x, y + 10), "%d/%d" % [u.hp, u.max_hp], TEXT, w, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 26
	if u.max_mana > 0:
		_t(Vector2(x, y), "法力", MUTED)
		_t(Vector2(x, y), "%d/%d" % [int(u.mana), u.max_mana], BLUE, w, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 16
	var stats := [["攻击", str(u.atk)], ["护甲", str(u.defense)],
		["攻速", "%.1f" % (10.0 / maxf(0.1, u.atk_speed))], ["射程", str(u.attack_range)]]
	var half := (w - 10) * 0.5
	for i in stats.size():
		var p := Vector2(x + (i % 2) * (half + 10), y + (i / 2) * 17)
		_t(p, stats[i][0], MUTED)
		_t(p, stats[i][1], TEXT, half, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 38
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
# 底部：商店（金币放在花钱的按钮旁边）
# ---------------------------------------------------------------------------

func _button(r: Rect2, label: String, cost := -1, active := false, enabled := true) -> void:
	var hot := enabled and r.has_point(_last_mouse)
	var edge := GOLD if active or hot else BRONZE
	_box(r, Color("5a4128") if active else (Color("43332f") if hot else Color("302632")), edge if enabled else Color("4b3f45"))
	var ty := r.position.y + floorf((r.size.y - 12) * 0.5)
	var col := TEXT if enabled else Color("857a7a")
	if cost < 0:
		_t(Vector2(r.position.x, ty), label, GOLD if active else col, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_t(Vector2(r.position.x + 7, ty), label, col)
	_price(Vector2(r.end.x - 6, ty), cost)


## 右对齐的「金币图标 + 数字」；买不起时变红。
func _price(right_top: Vector2, cost: int) -> void:
	var s := str(cost)
	var w := _tw(s)
	_t(right_top - Vector2(w, 0), s, GOLD if _run.can_afford(cost) else Color("ff7a5c"))
	_coin(right_top + Vector2(-w - 10, 2))


func _draw_shop() -> void:
	var r: Rect2 = b.SHOP_RECT
	_panel(r)
	var prep := _run.is_prepare()
	var gx: float = b.SHOP_XP_BTN.position.x
	_coin(Vector2(gx + 6, r.position.y + 11))
	_t(Vector2(gx + 19, r.position.y + 9), str(_run.gold), GOLD)
	_button(b.SHOP_XP_BTN, "经验", Economy.XP_COST, false, prep)
	_button(b.SHOP_REFRESH_BTN, "刷新", Economy.REFRESH_COST, false, prep)
	for i in _run.shop.size():
		_draw_card(i)
	_button(b.SHOP_LOCK_BTN, "已锁定" if _run.shop_locked else "锁定", -1, _run.shop_locked, prep)
	_draw_start()
	if b._drag.is_dragging() and b._drag.source != DragController.Source.SHOP:
		var over := r.has_point(b._drag_point())
		draw_rect(r.grow(-3), Color(0.42, 0.10, 0.09, 0.94 if over else 0.62))
		draw_rect(r.grow(-3), Color("f0936c") if over else Color("a3523f"), false, 1.0)


func _draw_start() -> void:
	var r: Rect2 = b.SHOP_START_BTN
	var labels := ["开战", "战斗中", "结算", "出局"]
	var prep := _run.is_prepare()
	var hot := prep and r.has_point(_last_mouse)
	_box(r, Color("a8402c") if hot else (Color("8a3226") if prep else Color("302632")),
		GOLD if prep else Color("4b3f45"))
	if prep:
		draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), Color("d9704e"))
	var fs := 24 if prep else 12
	_t(Vector2(r.position.x, r.position.y + floorf((r.size.y - fs) * 0.5)),
		labels[clampi(int(_run.phase), 0, 3)], Color("fff0cf") if prep else MUTED,
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER, prep, fs)


func _owned_copies(id: String) -> int:
	var n := 0
	for e: Variant in _run.bench:
		if e is Dictionary and str(e.get("id", "")) == id:
			n += 1
	for u: BattleUnit in b._units:
		if u.side == 0 and not u.summoned and u.id == id:
			n += 1
	return n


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
	var hot := r.has_point(_last_mouse) and _run.is_prepare()
	var afford := _run.can_afford(int(card["cost"]))
	_box(r, col.darkened(0.72) if not hot else col.darkened(0.58), GOLD if hot else col)
	var tex: Texture2D = b._shop_textures.get(String(card["tex"]), null)
	if tex != null:
		draw_texture_rect(tex, Rect2(r.position.x + (r.size.x - 64) * 0.5, r.position.y - 6, 64, 64), false,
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
	for k in mini(_owned_copies(id), 5):
		_star(Vector2(r.position.x + 4, r.position.y + 4 + k * 7))


# ---------------------------------------------------------------------------
# 场上：头顶血条（生命和法力跟着单位走，不占顶栏）
# ---------------------------------------------------------------------------

func _draw_unit_bars() -> void:
	var hover: Vector2i = b._board_view.hover_cell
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
		["root", _root_floaters], ["glove", _glove_floaters],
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
	var row_order := ["hp", "blood", "backlash", "arcane_heal", "arrow_dmg", "heavy", "chain", "dodge", "root", "glove"]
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
			and _root_floaters.is_empty() and _glove_floaters.is_empty() \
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
		_t(Vector2(shop.position.x, shop.position.y + 10), "%s  +%d 金币" % ["松手解约" if over else "拖到这里解约", b._drag_refund()],
			GOLD if over else TEXT, shop.size.x, HORIZONTAL_ALIGNMENT_CENTER, true)
	if b._drag_name != "" and not shop.has_point(p):
		_t(p + Vector2(-40, 22), b._drag_name, TEXT, 80, HORIZONTAL_ALIGNMENT_CENTER, true)


func _tooltip(at: Vector2, title: String, title_col: Color, body: String, p_width: float = 190.0) -> void:
	var w := p_width
	var h := _wrap_h(body, w - 20) + 30
	var p := Vector2(at.x, clampf(at.y, 6, 534 - h))
	_panel(Rect2(p, Vector2(w, h)), INK, GOLD)
	_t(p + Vector2(10, 7), title, title_col)
	_tm(p + Vector2(10, 23), body, w - 20)


func _draw_tooltips() -> void:
	if b._forge_open:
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
	if _run.is_prepare():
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
	var body := "\n".join(lines)
	var tw := 260.0
	var th := _wrap_h(body, tw - 20.0) + 30.0
	var px := clampf(card_rect.position.x - 20.0, 6.0, 960.0 - tw - 6.0)
	var py := clampf(card_rect.position.y - th - 6.0, 6.0, 534.0 - th)
	_tooltip(Vector2(px, py), title, title_col, body, tw)


# ---------------------------------------------------------------------------
# 锻造小面板（沿用 _panel 风格；不盖住商店）
# ---------------------------------------------------------------------------

func _draw_forge() -> void:
	if not b._forge_open:
		return
	var r: Rect2 = b.FORGE_RECT
	_panel(r, INK, GOLD)
	var base_row: Dictionary = DataLoader.get_equipment(b._forge_eqp_id)
	var title := "%s · 锻造" % str(base_row.get("name_zh", "装备"))
	_t(r.position + Vector2(12, 7), title, GOLD)
	var cr: Rect2 = b.FORGE_CLOSE_RECT
	_box(cr, Color("2b2431"), GOLD if cr.has_point(_last_mouse) else Color("4b3f45"))
	_t(cr.position + Vector2(0, 3), "×", TEXT, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var entries: Array = b._forge_entries()
	var rarity := str(base_row.get("rarity", "")).strip_edges()
	if entries.is_empty():
		var msg := "暂无可锻造选项"
		if rarity == "神话":
			msg = "已是最高稀有度，无法继续锻造"
		elif rarity == "优质":
			msg = "暂无可合成的传说装备"
		elif rarity == "基础":
			msg = "当前没有对应的优质装备"
		_tm(r.position + Vector2(14, 46), msg, r.size.x - 28, MUTED)
	for i in entries.size():
		if i >= 3:
			break
		_draw_forge_row(i, entries[i])
	if rarity == "基础":
		_button(b.FORGE_REFRESH_RECT, "刷新", RunState.FORGE_REFRESH_COST, false,
			_run.is_prepare() and _run.can_refresh_forge(b._forge_eqp_id)
				and _run.can_afford(RunState.FORGE_REFRESH_COST))
	_t(Vector2(r.position.x + 12, r.position.y + 262), "点击空白处或 Esc 关闭", MUTED)


func _draw_forge_row(i: int, er: Dictionary) -> void:
	var rr: Rect2 = b._forge_row_rect(i)
	var hot := rr.has_point(_last_mouse)
	var can: bool = bool(er.get("can", false))
	var erow: Dictionary = er.get("row", {})
	var edge: Color = _equip_color(erow)
	if hot:
		edge = GOLD if can else Color("a3523f")
	elif not can:
		edge = Color("4b3f45")
	_box(rr, Color("2e2630") if hot else Color("221c28"), edge)
	_draw_item_icon(erow, rr.position + Vector2(6, 12))
	var tx := rr.position.x + 44.0
	var title_col: Color = _equip_color(erow).lightened(0.25)
	_t(Vector2(tx, rr.position.y + 5), str(erow.get("name_zh", "")), title_col, rr.size.x - 50.0 - 54.0)
	var cost := RunState.FORGE_QUALITY_COST
	var kind := str(er.get("kind", ""))
	if kind == "legend":
		cost = RunState.FORGE_LEGEND_COST
	elif kind == "mythic":
		cost = RunState.FORGE_MYTHIC_COST
	_price(Vector2(rr.end.x - 8.0, rr.position.y + 5), cost)
	var line2 := ""
	var status: String = b._forge_entry_status(er)
	if kind == "quality":
		line2 = str(erow.get("effect_zh", ""))
	else:
		var recipe: String = b._forge_entry_recipe_text(er)
		line2 = "%s · %s" % [recipe, status] if recipe != "" else status
	_tm(Vector2(tx, rr.position.y + 20), line2, rr.size.x - 48.0, GOLD if can else MUTED)


func _draw_settle() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.04, 0.03, 0.07, 0.62))
	var h: float = 104 + _wrap_h(b._result_text, 300)
	var r := Rect2(300, roundf(250 - h * 0.5), 360, h)
	_panel(r, INK, GOLD)
	_t(r.position + Vector2(0, 16), "本局结束" if _run.is_game_over() else "战斗结算", GOLD,
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
	draw_rect(Rect2(r.position + Vector2(30, 50), Vector2(r.size.x - 60, 1)), BRONZE)
	_tm(r.position + Vector2(30, 60), b._result_text, 300)
	_t(Vector2(r.position.x, r.end.y - 24), "点击继续" if _run.is_settle() else "点击或按 R 重新开始", CYAN,
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
