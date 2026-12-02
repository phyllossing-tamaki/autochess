class_name UnitHud
extends Node2D
## 单位挂件层：脚下椭圆阴影 + 血条 + 星级 + 状态图标。
## 全部使用整数像素坐标绘制，避免半像素导致像素图发糊。
##
## 挂在 UnitView 下，由 UnitView 每帧/每次同步时调用 set_state()。

const SHADOW_RADIUS := 36.0          ## 72px 宽
const SHADOW_SCALE_Y := 0.333        ## 72×24 左右的定量椭圆
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.35)

const BAR_W := 64
const BAR_H := 6
const BAR_Y := -126.0
const BAR_BORDER := 1

const STAR_SIZE := 6
const STAR_GAP := 2
const STAR_Y := -140.0
const STAR_MAX := 3
const STAR_COLOR := Color(1.0, 0.82, 0.30, 1.0)
const STAR_DARK := Color(0.16, 0.10, 0.06, 1.0)

const STATUS_SIZE := 6
const STATUS_GAP := 2
const STATUS_Y := -152.0
const STATUS_MAX := 4
const STATUS_COLORS: Array[Color] = [
	Color(0.85, 0.35, 0.66, 1.0),   # 品红：危险/减益
	Color(0.33, 0.65, 0.76, 1.0),   # 青蓝：护盾/增益
	Color(1.0, 0.76, 0.48, 1.0),    # 暖橙：灼烧/持续
	Color(0.62, 0.72, 0.48, 1.0),   # 苔绿：中毒/回复
]

var hp: int = 1
var max_hp: int = 1
var star: int = 1
var status_count: int = 0
var dead: bool = false
var show_hp: bool = true


func set_state(p_hp: int, p_max_hp: int, p_star: int, p_status_count: int, p_dead: bool) -> void:
	var changed := (
		p_hp != hp
		or p_max_hp != max_hp
		or p_star != star
		or p_status_count != status_count
		or p_dead != dead
	)
	hp = p_hp
	max_hp = maxi(1, p_max_hp)
	star = clampi(p_star, 1, STAR_MAX)
	status_count = clampi(p_status_count, 0, STATUS_MAX)
	dead = p_dead
	if changed:
		queue_redraw()


func _draw() -> void:
	if not dead:
		_draw_shadow()
	if dead or not show_hp:
		return
	_draw_hp_bar()
	_draw_stars()
	_draw_statuses()


func _draw_shadow() -> void:
	# 用缩放后的正圆得到定量椭圆；半径是整数，边缘仍是 1px 硬边。
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, SHADOW_SCALE_Y))
	draw_circle(Vector2.ZERO, SHADOW_RADIUS, SHADOW_COLOR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hp_bar() -> void:
	var left := -BAR_W / 2
	var frac := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var fill_w := int(round(BAR_W * frac))
	var outer := Rect2(left - BAR_BORDER, BAR_Y - BAR_BORDER, BAR_W + BAR_BORDER * 2, BAR_H + BAR_BORDER * 2)
	draw_rect(outer, Color(0.04, 0.03, 0.06, 0.90))
	draw_rect(Rect2(left, BAR_Y, BAR_W, BAR_H), Color(0.22, 0.14, 0.18, 0.95))
	if fill_w > 0:
		var col := Color(0.46, 0.84, 0.45, 1.0)
		if frac <= 0.50:
			col = Color(0.96, 0.78, 0.30, 1.0)
		if frac <= 0.25:
			col = Color(0.92, 0.35, 0.28, 1.0)
		draw_rect(Rect2(left, BAR_Y, fill_w, BAR_H), col)
		# 顶部 1px 亮部，做出像素体积感。
		draw_rect(Rect2(left, BAR_Y, fill_w, 1), col.lightened(0.25))


func _draw_stars() -> void:
	var total := star * (STAR_SIZE + STAR_GAP) - STAR_GAP
	var left := -total / 2
	for i in star:
		var x := left + i * (STAR_SIZE + STAR_GAP)
		draw_rect(Rect2(x, STAR_Y, STAR_SIZE, STAR_SIZE), STAR_DARK)
		draw_rect(Rect2(x + 1, STAR_Y + 1, STAR_SIZE - 2, STAR_SIZE - 2), STAR_COLOR)


func _draw_statuses() -> void:
	if status_count <= 0:
		return
	var total := status_count * (STATUS_SIZE + STATUS_GAP) - STATUS_GAP
	var left := -total / 2
	for i in status_count:
		var x := left + i * (STATUS_SIZE + STATUS_GAP)
		var col: Color = STATUS_COLORS[i % STATUS_COLORS.size()]
		draw_rect(Rect2(x, STATUS_Y, STATUS_SIZE, STATUS_SIZE), Color(0.05, 0.04, 0.07, 0.95))
		draw_rect(Rect2(x + 1, STATUS_Y + 1, STATUS_SIZE - 2, STATUS_SIZE - 2), col)
