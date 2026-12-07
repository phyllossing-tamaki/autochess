# -*- coding: utf-8 -*-
## 960×540 原生战斗切片：64 格 / 5 单位 / 180 UI 栏 / 1px 原生线条。
## 背景与 UI/棋盘都在 960 原生坐标；外部用 2× NEAREST 显示到 1920。
extends Node2D

const CELL := 64.0
const COLS := 8
const ROWS := 4
const ORIGIN := Vector2(224.0, 121.0)
const FOOT_Y := 60.0
const SHADOW_SIZE := Vector2(36, 12)
const UI_FONT := preload("res://assets/fonts/pixel_ui_font.tres")
const TICK_SECONDS := 0.1

const HERO_B := "res://assets/sprites/units/hero_sheet2_64.png"
## 怪物暂不降采样：使用原始 128/256 资产（尺寸会明显大于 64 格，后续再做 Boss 占位/缩放）
const MON_DRAGON := "res://assets/sprites/units/monster_stone_dragon.png"
const MON_HYDRA := "res://assets/sprites/units/monster_hydra.png"
const MON_GOLEM := "res://assets/sprites/units/monster_golem.png"
const PALADIN_VIEW := "res://scenes/battle/unit_view_64.tscn"
const HERO_H := 4
const HERO_V := 5
const TOTAL_FRAMES := 20

const ANIM_KNIGHT := "res://assets/sprites/units/anim/knight_idle/frames"
const ANIM_RANGER := "res://assets/sprites/units/anim/ranger_attack/frames"
const ANIM_MAGE := "res://assets/sprites/units/anim/mage_cast/frames"
const ANIM_FPS := 16.0
const CHAR_64 := "res://assets/sprites/units/units64/%s.png"
const BOSS_NAMES := {
	"MON_001": "石龙",
	"MON_002": "九头蛇",
	"MON_003": "石魔像",
}
const STATE_NAMES := ["待机", "移动", "攻击", "施法", "死亡"]
const STATE_COLORS: Array[Color] = [
	Color(0.62, 0.66, 0.70, 1.0),
	Color(0.42, 0.70, 0.86, 1.0),
	Color(0.94, 0.42, 0.34, 1.0),
	Color(0.78, 0.52, 0.92, 1.0),
	Color(0.30, 0.30, 0.34, 1.0),
]

const TOP_RECT := Rect2(12, 12, 936, 48)
const LEFT_RECT := Rect2(12, 72, 180, 456)
const RIGHT_RECT := Rect2(768, 72, 180, 456)
const BENCH_RECT := Rect2(224, 438, 512, 90)

@export var paladin_override: Texture2D
## true 时玩家侧改用网页 V2 动画（knight idle / ranger attack / mage cast）。
@export var anim_mode: bool = false
## 打印每次攻击/施法的 speed_scale（调试用）。
@export var anim_debug: bool = false
## 演示：两个游侠 1.5s / 1.0s 攻击间隔，验证 speed_scale。
@export var speed_demo: bool = false
## 演示：3 秒时给右侧游侠 +30% 攻速，验证间隔与动画实时变化。
@export var equip_demo: bool = false
## UnitView（paladin_view_64）的动画调试输出。
@export var view_debug: bool = false
## 打开后绘制每个单位的占位框（Boss 2×2/3×3 校验用）。
@export var show_footprints: bool = false
## 演示用：开战后不推进 tick，便于看清初始占位。
@export var pause_sim: bool = false

var sim: BattleSim
var _tick_timer: Timer
var _restart_timer: Timer
var _units: Array[BattleUnit] = []
var _views: Array[Node2D] = []
var _hero_tex: Array[Texture2D] = []
var _mon_tex: Array[Texture2D] = []
var _shadow_tex: Texture2D
var _anim_frame: int = 0
var _result_text: String = ""
var _bbox_cache: Dictionary = {}
var _anim_anchor: Dictionary = {}
var _anim_seq: Dictionary = {}
var _equip_target: BattleUnit = null
var _equip_base_speed: float = 15.0
var _equip_timer: Timer = null
var _equip_buffed: bool = false
@onready var _board_view: BoardView = $BoardView
@onready var _units_root: Node2D = $Units


func _ready() -> void:
	_board_view.cell_size = CELL
	_board_view.origin = ORIGIN
	_board_view.cell_clicked.connect(_on_board_cell_clicked)
	_hero_tex = [_load(HERO_B)]
	_mon_tex = [_load(MON_DRAGON), _load(MON_HYDRA), _load(MON_GOLEM)]
	_shadow_tex = _load("res://assets/sprites/fx/shadow_ellipse_72x24.png")
	_tick_timer = Timer.new()
	_tick_timer.wait_time = TICK_SECONDS
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)
	_restart_timer = Timer.new()
	_restart_timer.wait_time = 2.0
	_restart_timer.one_shot = true
	_restart_timer.timeout.connect(_start)
	add_child(_restart_timer)
	_start()


func _on_board_cell_clicked(cell: Vector2i) -> void:
	print("[Battle960] board click ", cell)


## 装备演示：+30% 攻速 = 每秒攻击次数 ×1.3，所以间隔 ÷1.3。
func _apply_equip_buff() -> void:
	if _equip_target == null or not _equip_target.is_alive():
		return
	var before := _equip_target.atk_speed
	_equip_target.atk_speed = _equip_base_speed / 1.3
	_equip_buffed = true
	print("[equip] %s +30%% AS: %.3f -> %.3f tick (%.3fs -> %.3fs)" % [
		_equip_target.id, before, _equip_target.atk_speed,
		before * TICK_SECONDS, _equip_target.atk_speed * TICK_SECONDS])


func _load(p: String) -> Texture2D:
	if ResourceLoader.exists(p):
		return load(p)
	push_warning("[Battle960] 缺少: %s" % p)
	return null


func _start() -> void:
	for v: Node2D in _views:
		if is_instance_valid(v):
			v.queue_free()
	_views.clear()
	_units.clear()
	_anim_anchor.clear()
	_anim_seq.clear()
	_equip_target = null
	_equip_buffed = false
	if _equip_timer != null and is_instance_valid(_equip_timer):
		_equip_timer.queue_free()
		_equip_timer = null
	_anim_frame = 0
	_result_text = ""
	sim = BattleSim.new(12345)
	sim.bounds = Rect2i(0, 0, COLS, ROWS)
	if anim_mode:
		if speed_demo:
			_add_anim_unit("SLOW_1.5s", 1, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": 15, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
			_add_anim_unit("FAST_1.0s", 3, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": 10, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
		elif equip_demo:
			_equip_base_speed = 15.0
			_add_anim_unit("BASE", 1, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": _equip_base_speed, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
			_equip_target = _add_anim_unit("AS+30%", 3, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": _equip_base_speed, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
			_equip_timer = Timer.new()
			_equip_timer.wait_time = 3.0
			_equip_timer.one_shot = true
			_equip_timer.timeout.connect(_apply_equip_buff)
			add_child(_equip_timer)
			_equip_timer.start()
		else:
			_add_anim_unit("CH_001", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0}, ANIM_KNIGHT, &"idle", true)
			_add_anim_unit("CH_002", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0}, ANIM_RANGER, &"attack", false)
			var mage := _add_anim_unit("CH_003", 2, 2, {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"}, ANIM_MAGE, &"cast", false)
			mage.cast_time = 15
	else:
		# 正式运行时：角色用新的 64 批次（units64），旧角色（hero_sheet2_64 / paladin_64）废弃
		_add_char("CH_001", "knight", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0})
		_add_char("CH_002", "ranger", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0})
		_add_char("CH_003", "mage", 2, 2, {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"})
	# 怪物原始 128/256 不降采样，按占位落子：龙 3×3、九头蛇 2×2、魔像 1×1（内容约 1.2 格）
	# Boss 统一 2×2（拍板）：3×3 在 4 行棋盘会被 row 1 单位卡死；2×2 可绕行。
	_add_monster("MON_001", 5, 1, {"hp": 180, "atk": 22, "def": 8, "atk_speed": 9, "range": 1, "mana": 0}, _mon_tex[0], 2)
	_add_monster("MON_002", 3, 2, {"hp": 150, "atk": 18, "def": 5, "atk_speed": 10, "range": 2, "mana": 0}, _mon_tex[1], 2)
	_add_monster("MON_003", 3, 1, {"hp": 120, "atk": 16, "def": 10, "atk_speed": 8, "range": 1, "mana": 0}, _mon_tex[2], 1)
	_update_visuals()
	if not pause_sim:
		_tick_timer.start()
	print("[Battle960] units=%d" % _units.size())


func _make_unit(id: String, side: int, x: int, y: int, demo: Dictionary) -> BattleUnit:
	var row: Dictionary = DataLoader.get_character(id) if side == 0 else DataLoader.get_monster(id)
	var stats: Dictionary = demo
	if not row.is_empty() and str(row.get("hp", "")) != "":
		stats = row
	var u := BattleUnit.from_row(stats, side, x, y)
	u.id = id
	sim.add_unit(u)
	_units.append(u)
	return u


func _add_hero(id: String, x: int, y: int, demo: Dictionary, tex: Texture2D, offset_y: float) -> void:
	_make_unit(id, 0, x, y, demo)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.hframes = HERO_H
	spr.vframes = HERO_V
	spr.frame = 0
	spr.centered = true
	spr.offset = Vector2(0, offset_y)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 1
	_units_root.add_child(spr)
	_views.append(spr)


## 正式运行时角色：新 64 批次（units64），按内容包围盒居中 + 脚底对齐。
func _add_char(id: String, unit: String, x: int, y: int, demo: Dictionary) -> void:
	var tex := _load(CHAR_64 % unit)
	if tex == null:
		push_error("[Battle960] 缺少角色 64 资产: %s" % unit)
		return
	_make_unit(id, 0, x, y, demo)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 1
	_units_root.add_child(spr)
	_views.append(spr)


func _add_paladin(id: String, x: int, y: int, demo: Dictionary) -> void:
	var u := _make_unit(id, 0, x, y, demo)
	if paladin_override != null:
		var spr := Sprite2D.new()
		spr.texture = paladin_override
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.z_index = 1
		_units_root.add_child(spr)
		_views.append(spr)
		return
	var scene := load(PALADIN_VIEW) as PackedScene
	if scene == null:
		push_error("[Battle960] 无法加载 " + PALADIN_VIEW)
		return
	var view := scene.instantiate() as UnitView
	view.name = "PaladinView"
	view.z_index = 1
	view.debug_anim = view_debug
	_units_root.add_child(view)
	view.bind(u)
	view.set_facing(1)
	_views.append(view)


## 怪物：原始纹理 1:1 摆放；占格由调用方显式给（普通 1 / Boss 2–3），不做尺寸推断。
func _add_monster(id: String, x: int, y: int, demo: Dictionary, tex: Texture2D, footprint: int = 1) -> void:
	var u := _make_unit(id, 1, x, y, demo)
	u.footprint = maxi(1, footprint)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = true
	spr.flip_h = true
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 1
	_units_root.add_child(spr)
	_views.append(spr)


func _boss_name(id: String) -> String:
	return str(BOSS_NAMES.get(id, id))


func _make_unit_raw(id: String, side: int, x: int, y: int, stats: Dictionary) -> BattleUnit:
	var u := BattleUnit.from_row(stats, side, x, y)
	u.id = id
	sim.add_unit(u)
	_units.append(u)
	return u


func _add_anim_unit(id: String, x: int, y: int, stats: Dictionary, dir: String,
		action: StringName, loop_action: bool) -> BattleUnit:
	var u := _make_unit_raw(id, 0, x, y, stats)
	var spr := _make_anim_sprite(dir, action, loop_action)
	if spr == null:
		push_error("[Battle960] 动画帧缺失: %s" % dir)
		return u
	_units_root.add_child(spr)
	_views.append(spr)
	_anim_seq[spr] = {"atk": u.attack_seq, "cast": u.cast_seq}
	return u


func _load_frames(dir: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f in files:
		var n := str(f)
		if not n.ends_with(".png"):
			continue
		var tex := load(dir + "/" + n) as Texture2D
		if tex != null:
			out.append(tex)
	return out


## idle 播全帧（循环）；其它动作把首帧当 idle、全帧当指定动作（一次性）。
func _make_anim_sprite(dir: String, action: StringName, loop_action: bool) -> AnimatedSprite2D:
	var texs := _load_frames(dir)
	if texs.is_empty():
		return null
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	sf.add_animation(&"idle")
	sf.set_animation_speed(&"idle", ANIM_FPS)
	sf.set_animation_loop(&"idle", true)
	if action == &"idle":
		for t in texs:
			sf.add_frame(&"idle", t)
	else:
		sf.add_frame(&"idle", texs[0])
		sf.add_animation(action)
		sf.set_animation_speed(action, ANIM_FPS)
		sf.set_animation_loop(action, loop_action)
		for t in texs:
			sf.add_frame(action, t)

	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.animation = &"idle"
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 1
	var img := texs[0].get_image()
	var used := img.get_used_rect() if img != null else Rect2i(Vector2i.ZERO, Vector2i(texs[0].get_size()))
	_anim_anchor[spr] = used
	spr.play(&"idle")
	return spr


func _sync_anim(spr: AnimatedSprite2D, u: BattleUnit, foot: Vector2) -> void:
	spr.visible = u.is_alive()
	var used: Rect2i = _anim_anchor[spr]
	spr.position = Vector2(
		roundf(foot.x - (used.position.x + used.size.x * 0.5)),
		roundf(foot.y - (used.position.y + used.size.y))
	)
	var sf := spr.sprite_frames
	var st: Dictionary = _anim_seq[spr]
	if u.cast_seq != int(st.get("cast", -1)) and sf.has_animation(&"cast"):
		st["cast"] = u.cast_seq
		var cast_interval := maxf(1.0, float(u.cast_time)) * TICK_SECONDS
		spr.speed_scale = AnimTiming.scale_for_interval(sf, &"cast", cast_interval)
		if anim_debug:
			print("[anim] %s cast interval=%.2fs speed=%.2f" % [u.id, cast_interval, spr.speed_scale])
		spr.play(&"cast")
		return
	if u.attack_seq != int(st.get("atk", -1)) and sf.has_animation(&"attack"):
		st["atk"] = u.attack_seq
		var atk_interval := float(u.atk_speed) * TICK_SECONDS
		spr.speed_scale = AnimTiming.scale_for_interval(sf, &"attack", atk_interval)
		if anim_debug:
			print("[anim] %s attack interval=%.2fs speed=%.2f" % [u.id, atk_interval, spr.speed_scale])
		spr.play(&"attack")
		return
	if (u.state == BattleUnit.State.IDLE or u.state == BattleUnit.State.MOVE) and spr.animation != &"idle":
		spr.speed_scale = 1.0
		spr.play(&"idle")


func _content_rect(tex: Texture2D) -> Rect2:
	var key := tex.get_instance_id()
	if _bbox_cache.has(key):
		return _bbox_cache[key]
	var r := Rect2(Vector2.ZERO, tex.get_size())
	var img := tex.get_image()
	if img != null:
		var used := img.get_used_rect()
		if used.size != Vector2i.ZERO:
			r = Rect2(Vector2(used.position), Vector2(used.size))
	_bbox_cache[key] = r
	return r


## 脚底对齐；按 sprite.scale 换算到 960 坐标。
func _place_by_content(spr: Sprite2D, foot: Vector2) -> void:
	var tex := spr.texture
	if tex == null:
		return
	var cr := _content_rect(tex)
	if not spr.centered:
		# units64 的 64 画布：按内容包围盒中心 x + 底边 y 对齐
		spr.position = Vector2(
			roundf(foot.x - (cr.position.x + cr.size.x * 0.5)),
			roundf(foot.y - (cr.position.y + cr.size.y))
		)
		return
	var s := spr.scale.x
	var ts := tex.get_size()
	var cx := cr.position.x + cr.size.x * 0.5
	if spr.flip_h:
		cx = ts.x - cx
	var bottom := cr.position.y + cr.size.y
	spr.position = Vector2(
		roundf(foot.x - (cx - ts.x * 0.5) * s),
		roundf(foot.y - (bottom - ts.y * 0.5) * s)
	)


func _on_tick() -> void:
	if sim.is_over() or sim.tick >= BattleSim.MAX_TICKS:
		_tick_timer.stop()
		var p := 0
		var e := 0
		for u: BattleUnit in _units:
			if u.is_alive():
				if u.side == 0:
					p += 1
				else:
					e += 1
		_result_text = "PLAYER WIN" if e == 0 and p > 0 else ("ENEMY WIN" if p == 0 and e > 0 else "DRAW")
		_update_visuals()
		_restart_timer.start()
		return
	sim.step()
	_anim_frame = (_anim_frame + 2) % TOTAL_FRAMES
	_update_visuals()


## 占位底边中点（脚底比格底高 4px）：1 格 = 格内 (32, 60)，3 格 = (96, 188)。
func _foot_point(u: BattleUnit) -> Vector2:
	return ORIGIN + Vector2(
		u.x * CELL + u.footprint * CELL * 0.5,
		u.y * CELL + u.footprint * CELL - (CELL - FOOT_Y)
	)


func _update_visuals() -> void:
	for i in _units.size():
		var u: BattleUnit = _units[i]
		var v: Node2D = _views[i]
		if not is_instance_valid(v):
			continue
		var left := ORIGIN + Vector2(u.x * CELL, u.y * CELL)
		var foot := _foot_point(u)
		if v is UnitView:
			var view := v as UnitView
			view.position = foot
			view.set_facing(1 if u.side == 0 else -1)
			view.sync_from_unit(u)
			continue
		if v is AnimatedSprite2D:
			_sync_anim(v as AnimatedSprite2D, u, foot)
			continue
		var spr := v as Sprite2D
		spr.visible = u.is_alive()
		if spr.centered and spr.hframes > 1:
			spr.frame = _anim_frame
			spr.position = left + Vector2(CELL * 0.5, CELL * 0.5)
		else:
			_place_by_content(spr, foot)
	queue_redraw()


func _draw() -> void:
	_draw_ui()
	_draw_boss_panel()
	for i in _units.size():
		var u: BattleUnit = _units[i]
		if not u.is_alive() or _views[i] is UnitView:
			continue
		var foot := _foot_point(u)
		if _shadow_tex:
			var sw := SHADOW_SIZE.x * u.footprint
			var sh := SHADOW_SIZE.y * u.footprint
			draw_texture_rect(_shadow_tex, Rect2(foot.x - sw * 0.5, foot.y - sh * 0.5, sw, sh), false)
	if show_footprints:
		for u: BattleUnit in _units:
			if not u.is_alive():
				continue
			var r := Rect2(ORIGIN + Vector2(u.x, u.y) * CELL, Vector2(u.footprint, u.footprint) * CELL)
			draw_rect(r, Color(0.32, 0.86, 1.0, 0.85), false, 1.0)
			draw_string(UI_FONT, r.position + Vector2(2, 11),
				"%d×%d" % [u.footprint, u.footprint],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.95, 1.0))
	if _result_text != "":
		draw_string(UI_FONT, ORIGIN + Vector2(0, -10), _result_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.YELLOW)
	if speed_demo or equip_demo:
		for i in _units.size():
			var u: BattleUnit = _units[i]
			if not u.is_alive():
				continue
			var foot := _foot_point(u)
			var eff := float(u.atk_speed) * TICK_SECONDS
			var suffix := ""
			if equip_demo and u == _equip_target and _equip_buffed:
				suffix = " (+30%)"
			draw_string(UI_FONT, Vector2(foot.x - 30, foot.y + 14),
				"%s %.2fs%s" % [u.id, eff, suffix],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.93, 0.55))
	if equip_demo:
		var status := "装备 +30% 攻速：已生效" if _equip_buffed else "装备 +30% 攻速：3s 后生效"
		draw_string(UI_FONT, Vector2(600, 44), status,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.88, 0.42))


## Boss 面板：TOP HUD 下方、棋盘上方的两条（最多 3 条）。
func _draw_boss_panel() -> void:
	var bosses: Array[BattleUnit] = []
	for u: BattleUnit in _units:
		if u.is_alive() and u.footprint >= 2:
			bosses.append(u)
	if bosses.is_empty():
		return
	var x := ORIGIN.x
	var w := COLS * CELL
	# 放在棋盘下方、备战席上方，避免盖住 Boss 贴图/顶部 HUD
	var y0 := ORIGIN.y + ROWS * CELL + 9.0
	var row_h := 18.0
	var gap := 2.0
	for i in bosses.size():
		var u := bosses[i]
		var ry := y0 + i * (row_h + gap)
		draw_rect(Rect2(x, ry, w, row_h), Color(0.03, 0.04, 0.07, 0.86), true)
		draw_rect(Rect2(x, ry, w, row_h), Color(0.38, 0.46, 0.55, 0.85), false, 1.0)
		draw_string(UI_FONT, Vector2(x + 8, ry + 13), _boss_name(u.id),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.96, 0.97, 1.0))
		var st := clampi(u.state, 0, STATE_NAMES.size() - 1)
		draw_string(UI_FONT, Vector2(x + 76, ry + 13), STATE_NAMES[st],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, STATE_COLORS[st])
		var bx := x + 150.0
		var bw := w - 150.0 - 64.0
		var by := ry + 6.0
		var frac := clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
		draw_rect(Rect2(bx - 1, by - 1, bw + 2, 8), Color(0.02, 0.02, 0.04, 0.95))
		draw_rect(Rect2(bx, by, bw, 6), Color(0.20, 0.10, 0.14, 0.95))
		var fill := int(round(bw * frac))
		var col := Color(0.46, 0.84, 0.45)
		if frac <= 0.50:
			col = Color(0.96, 0.78, 0.30)
		if frac <= 0.25:
			col = Color(0.92, 0.35, 0.28)
		if fill > 0:
			draw_rect(Rect2(bx, by, fill, 6), col)
			draw_rect(Rect2(bx, by, fill, 1), col.lightened(0.25))
		draw_string(UI_FONT, Vector2(x + w - 62, ry + 13), "%d/%d" % [u.hp, u.max_hp],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.85, 0.88, 0.92))


func _panel(rect: Rect2, label: String) -> void:
	draw_rect(rect, Color(0.04, 0.06, 0.09, 0.78), true)
	draw_rect(rect, Color(0.42, 0.52, 0.62, 0.9), false, 1.0)
	draw_string(UI_FONT, rect.position + Vector2(8, 16), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.95, 0.98))


func _draw_ui() -> void:
	# 棋盘边界：960 下 1px 原生（显示 2px）
	draw_rect(Rect2(ORIGIN, Vector2(COLS * CELL, ROWS * CELL)), Color(1, 1, 1, 0.16), false, 1.0)

	_panel(TOP_RECT, "TOP HUD")
	draw_string(UI_FONT, Vector2(20, 44), "回合 1    生命 100    金币 50",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.92, 0.95, 0.98))

	_panel(LEFT_RECT, "羁绊")
	draw_string(UI_FONT, Vector2(22, 108), "骑士 2", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.95))
	draw_string(UI_FONT, Vector2(22, 132), "法师 1", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.95))
	draw_string(UI_FONT, Vector2(22, 156), "游侠 1", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.95))

	_panel(RIGHT_RECT, "信息")
	draw_string(UI_FONT, Vector2(778, 108), "攻击 42", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.95))
	draw_string(UI_FONT, Vector2(778, 132), "护甲 8", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.95))
	draw_string(UI_FONT, Vector2(778, 156), "攻速 1.2", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.95))

	_panel(BENCH_RECT, "备战席")
	for i in 8:
		var x := BENCH_RECT.position.x + 6 + i * 63
		var y := BENCH_RECT.position.y + 18
		draw_rect(Rect2(x, y, 56, 56), Color(0.03, 0.05, 0.07, 0.7), true)
		draw_rect(Rect2(x, y, 56, 56), Color(0.38, 0.48, 0.58, 0.8), false, 1.0)

	draw_string(UI_FONT, Vector2(12, 532), "960x540 native · 2x display · cell 64",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.62, 0.7))
