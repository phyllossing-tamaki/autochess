# -*- coding: utf-8 -*-
## 960×540 界面绘制基类：通用颜色/字体常量、面板与文字绘制函数、鼠标位置。
## HUD、选路面板、结局画面都继承它；只搬通用件，不改画面。
class_name PixelCanvas960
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
const STUN_FLOAT_COLOR := Color("f2d16b")        ## 眩晕：亮黄
const ROOT_FLOAT_COLOR := Color("9cab62")        ## 缠住：褐绿
const GLOVE_FLOAT_COLOR := Color("ffd166")       ## 点金手套：金色
const ARROW_DMG_FLOAT_COLOR := Color("ffe6b0")   ## 齐射箭伤：暖白
const HEAVY_FLOAT_COLOR := Color("ffb347")       ## 重击伤害：橙金（与普通区分）
const SWEEP_FX_COLOR := Color("ffd27a")
const FLOAT_ROW_STEP := 14.0
## 单位数值的固定顺序；右栏和单位面板共用。
const STAT_KEYS: Array[String] = ["atk", "def", "speed", "range", "crit"]
const STAT_NAMES: Array[String] = ["攻击", "防御", "攻速", "射程", "暴击"]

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

var b: Node2D
var _run: RunState
var _asc := 10.0
var _last_mouse := Vector2.INF
var _last_hover_idx := -1
var _wrap_re: RegEx


func setup(battle: Node2D) -> void:
	b = battle
	_run = b._run
	_asc = roundf(FONT.get_ascent(FS)) - 2.0   # 字形上方留 2px 留白


## 按节点路径取 Sfx（class_name 脚本不直接写 Sfx.，避免 -s 抢先编译报错）。
func _sfx_node() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/Sfx")


func _sfx_ui(id: String) -> void:
	var s := _sfx_node()
	if s != null:
		s.call("ui", id)


func _sfx_play(id: String, pitch: float = 1.0) -> void:
	var s := _sfx_node()
	if s != null:
		s.call("play", id, pitch)


## 鼠标下的可悬停控件序号；-1 = 不响悬停音，子类覆盖。
func _hover_index(_pos: Vector2) -> int:
	return -1


## 轮询本地鼠标位置，变化时重绘并返回是否有变化。
func _update_mouse() -> bool:
	var m := get_local_mouse_position()
	if m != _last_mouse:
		_last_mouse = m
		var hi := _hover_index(m)
		if hi != _last_hover_idx:
			_last_hover_idx = hi
			if hi >= 0:
				_sfx_ui("ui_hover")
		queue_redraw()
		return true
	return false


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


## 先排好换行：数字不拆成两行，标点不落在行首。
func _wrap_text(text: String, width: float) -> String:
	if _wrap_re == null:
		_wrap_re = RegEx.create_from_string("[（(]*([A-Za-z0-9+\\-%./]+|\\n|.)[，。；：、！？）)]*")
	var out := ""
	var line := ""
	for m: RegExMatch in _wrap_re.search_all(text):
		var token := m.get_string()
		if token == "\n":
			out += line.strip_edges(false, true) + "\n"
			line = ""
		elif line != "" and _tw(line + token) > width:
			out += line.strip_edges(false, true) + "\n"
			line = token.strip_edges(true, false)
		else:
			line += token
	return out + line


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


## 没有图标时的占位：底色加 1 个字。
func _badge(r: Rect2, text: String, col: Color, fs := FS, hot := false) -> void:
	_box(r, col.darkened(0.62), GOLD if hot else col.darkened(0.15))
	_t(Vector2(r.position.x, r.position.y + floorf((r.size.y - float(fs)) * 0.5)), text, col.lightened(0.35),
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, fs)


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


## 怪物图：按内容框裁掉空白，整数倍放大到放得下，居中；默认朝左，我方角色不翻。
func _unit_portrait(tex: Texture2D, box: Rect2, face_left: bool = true) -> void:
	if tex == null:
		return
	var used: Rect2 = b._content_rect(tex)
	var k := maxf(1.0, floorf(minf(box.size.x / used.size.x, box.size.y / used.size.y)))
	if k <= 1.0 and (used.size.x > box.size.x or used.size.y > box.size.y):
		k = minf(box.size.x / used.size.x, box.size.y / used.size.y)
	var size := used.size * k
	var at := (box.position + (box.size - size) * 0.5).floor()
	draw_set_transform(Vector2(at.x + size.x, at.y) if face_left else at, 0.0, Vector2(-1 if face_left else 1, 1))
	draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), used)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 右对齐的「金币图标 + 数字」；买不起时变红。
func _price(right_top: Vector2, cost: int) -> void:
	var s := str(cost)
	var w := _tw(s)
	_t(right_top - Vector2(w, 0), s, GOLD if _run.can_afford(cost) else Color("ff7a5c"))
	_coin(right_top + Vector2(-w - 10, 2))


func _tooltip(at: Vector2, title: String, title_col: Color, body: String, p_width: float = 190.0) -> void:
	var w := p_width
	var h := _wrap_h(body, w - 20) + 30
	var p := Vector2(at.x, clampf(at.y, 6, 534 - h))
	_panel(Rect2(p, Vector2(w, h)), INK, GOLD)
	_t(p + Vector2(10, 7), title, title_col)
	_tm(p + Vector2(10, 23), body, w - 20)


func _stat_num(key: String, v: float) -> String:
	match key:
		"speed":
			return "%.2f" % v
		"crit":
			return "%d%%" % roundi(v)
	return str(roundi(v))


## 右对齐写“底子 +加成”：加成绿色，减少写红色；没有变化只写底子。
func _stat_value(pos: Vector2, width: float, pair: Array, key: String = "") -> void:
	var base := _stat_num(key, pair[0])
	var bonus := _stat_num(key, absf(pair[1]))
	if bonus == _stat_num(key, 0.0):
		_t(pos, base, TEXT, width, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	bonus = ("+" if pair[1] > 0 else "-") + bonus
	_t(pos, bonus, GREEN if pair[1] > 0 else RED, width, HORIZONTAL_ALIGNMENT_RIGHT)
	_t(pos, base, TEXT, width - _tw(bonus) - 4.0, HORIZONTAL_ALIGNMENT_RIGHT)


## 单行文字超宽时截断并加省略号。
func _fit_text(text: String, max_w: float) -> String:
	if _tw(text) <= max_w:
		return text
	var s := text
	while s.length() > 0 and _tw(s + "…") > max_w:
		s = s.substr(0, s.length() - 1)
	return s + "…"


## 多行文字超高时截断并加省略号。
func _fit_multiline(text: String, width: float, max_h: float) -> String:
	if _wrap_h(text, width) <= max_h:
		return text
	var s := text
	while s.length() > 0 and _wrap_h(s + "…", width) > max_h:
		s = s.substr(0, s.length() - 1)
	return s + "…"


func _equip_row(id: String) -> Dictionary:
	var raw: Variant = RuleData.index("equipment").get(id, {})
	return raw if raw is Dictionary else {}


func _equip_color_for(row: Dictionary) -> Color:
	var id := str(row.get("id", ""))
	if id == GearRules.PROTO_ID:
		return Color("c9a24a")
	match str(row.get("rarity", "")).strip_edges():
		"优质":
			return Color("5b9ddb")
		"传说":
			return Color("efb545")
		"神话":
			return Color("ee6f4c")
	return Color("8d7f70")


## 装备图标：图集顺序 = EQP 编号；没有专属图标的用最后一格。
func _equip_icon(row: Dictionary, pos: Vector2, size: float = 32.0) -> void:
	var skin: BattleUiSkin = b._skin if b != null else null
	if skin == null or skin.item_icon_atlas == null:
		return
	var last := skin.item_icon_atlas.get_width() / 32 - 1
	var idx := last
	var id := str(row.get("id", ""))
	if id.begins_with("EQP_"):
		idx = clampi(id.trim_prefix("EQP_").to_int() - 1, 0, last)
	draw_texture_rect_region(skin.item_icon_atlas, Rect2(pos.floor(), Vector2(size, size)),
		Rect2(idx * 32, 0, 32, 32))
