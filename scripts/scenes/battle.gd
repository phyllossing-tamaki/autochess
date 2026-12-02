extends Node2D
## 战斗预览（临时）：1920x1080，8x4 棋盘（格 128）。
## 左：paladin（UnitView + SpriteFrames 状态机）+ 远程英雄（旧 Sprite2D 路径）。
## 右：三只怪物（原图朝右，flip_h 翻转朝左；按内容包围盒对齐脚底，不再写死 feet_y）。
## 仅用于美术/比例/站位测试，数据不接角色表。

const CELL := 128.0
const COLS := 8
const ROWS := 4
const ORIGIN := Vector2(328.0, 242.0)
const FOOT_Y := 120.0
const SHADOW_TEX := "res://assets/sprites/fx/shadow_ellipse_72x24.png"
const UI_FONT := preload("res://assets/fonts/pixel_ui_font.tres")
const TICK_SECONDS := 0.1

const HERO_B := "res://assets/sprites/units/hero_sheet2.png"
const MON_DRAGON := "res://assets/sprites/units/monster_stone_dragon.png"
const MON_HYDRA := "res://assets/sprites/units/monster_hydra.png"
const MON_GOLEM := "res://assets/sprites/units/monster_golem.png"
const PALADIN_VIEW := "res://scenes/battle/unit_view.tscn"
const HERO_H := 4
const HERO_V := 5
const TOTAL_FRAMES := 20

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
@onready var _board: TileMapLayer = $Board
@onready var _units_root: Node2D = $Units


func _ready() -> void:
	_paint_board()
	_hero_tex = [_load(HERO_B)]
	_mon_tex = [_load(MON_DRAGON), _load(MON_HYDRA), _load(MON_GOLEM)]
	_shadow_tex = _load(SHADOW_TEX)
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


func _paint_board() -> void:
	_board.clear()
	for gy in ROWS:
		for gx in COLS:
			var variant := 0 if (gx + gy) % 2 == 0 else 1
			if (gx * 3 + gy * 5) % 11 == 0:
				variant = 2
			elif (gx * 5 + gy * 7) % 13 == 0:
				variant = 3
			_board.set_cell(Vector2i(gx, gy), 0, Vector2i(variant, 0))
	print("[Battle] board %dx%d tiles=%d" % [COLS, ROWS, _board.get_used_cells().size()])


func _load(p: String) -> Texture2D:
	if ResourceLoader.exists(p):
		return load(p)
	push_warning("[Battle] 缺少: %s" % p)
	return null


func _start() -> void:
	for v: Node2D in _views:
		if is_instance_valid(v):
			v.queue_free()
	_views.clear()
	_units.clear()
	_anim_frame = 0
	_result_text = ""
	sim = BattleSim.new(12345)
	# 左：paladin（UnitView + SpriteFrames 状态机）
	_add_paladin("CH_001", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0})
	# 左：远程英雄（旧 Sprite2D 路径保留作对照）
	_add_hero("CH_002", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 100}, _hero_tex[0], 4.0)
	# 右：怪物（翻转朝左，按内容包围盒对齐脚底）
	_add_monster("MON_001", 6, 0, {"hp": 180, "atk": 22, "def": 8, "atk_speed": 9, "range": 1, "mana": 0}, _mon_tex[0])
	_add_monster("MON_002", 7, 2, {"hp": 150, "atk": 18, "def": 5, "atk_speed": 10, "range": 2, "mana": 0}, _mon_tex[1])
	_add_monster("MON_003", 5, 1, {"hp": 120, "atk": 16, "def": 10, "atk_speed": 8, "range": 1, "mana": 0}, _mon_tex[2])
	_update_visuals()
	_tick_timer.start()
	print("[Battle] preview units=%d (2 heroes + 3 monsters)" % _units.size())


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
	spr.z_index = 1
	_units_root.add_child(spr)
	_views.append(spr)


func _add_paladin(id: String, x: int, y: int, demo: Dictionary) -> void:
	var u := _make_unit(id, 0, x, y, demo)
	var scene := load(PALADIN_VIEW) as PackedScene
	if scene == null:
		push_error("[Battle] 无法加载 " + PALADIN_VIEW)
		return
	var view := scene.instantiate() as UnitView
	view.name = "PaladinView"
	view.z_index = 1
	_units_root.add_child(view)
	view.bind(u)
	view.set_facing(1)
	_views.append(view)


func _add_monster(id: String, x: int, y: int, demo: Dictionary, tex: Texture2D) -> void:
	_make_unit(id, 1, x, y, demo)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = true
	spr.flip_h = true
	spr.z_index = 1
	_units_root.add_child(spr)
	_views.append(spr)


## 取贴图的内容包围盒（缓存，避免每 tick 从 GPU 回读）。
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


## 把 sprite 的内容底边中心对齐到 foot（脚底锚点），替代写死的 feet_y / scale。
func _place_by_content(spr: Sprite2D, foot: Vector2) -> void:
	var tex := spr.texture
	if tex == null:
		return
	var ts := tex.get_size()
	var cr := _content_rect(tex)
	var cx := cr.position.x + cr.size.x * 0.5
	if spr.flip_h:
		cx = ts.x - cx
	var bottom := cr.position.y + cr.size.y
	spr.position = Vector2(foot.x - (cx - ts.x * 0.5), foot.y - (bottom - ts.y * 0.5))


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
		_result_text = "PLAYER WIN" if e == 0 and p > 0 else ("ENEMY WIN" if p == 0 and e > 0 else "DRAW / TIMEOUT")
		_update_visuals()
		print("[Battle] end tick=%d %s" % [sim.tick, _result_text])
		_restart_timer.start()
		return
	sim.step()
	_anim_frame = (_anim_frame + 2) % TOTAL_FRAMES
	_update_visuals()


func _update_visuals() -> void:
	for i in _units.size():
		var u: BattleUnit = _units[i]
		var v: Node2D = _views[i]
		if not is_instance_valid(v):
			continue
		var left := ORIGIN + Vector2(u.x * CELL, u.y * CELL)
		if v is UnitView:
			var view := v as UnitView
			view.position = Vector2(left.x + CELL * 0.5, left.y + FOOT_Y)
			view.set_facing(1 if u.side == 0 else -1)
			view.sync_from_unit(u)
			continue
		var spr := v as Sprite2D
		spr.visible = u.is_alive()
		if spr.centered and spr.hframes > 1:
			spr.frame = _anim_frame
			spr.position = left + Vector2(CELL * 0.5, CELL * 0.5)
		else:
			_place_by_content(spr, left + Vector2(CELL * 0.5, FOOT_Y))
	queue_redraw()


func _draw() -> void:
	for i in _units.size():
		var u: BattleUnit = _units[i]
		if not u.is_alive():
			continue
		# UnitView 自带像素阴影（Shadow 节点），这里不再重复画。
		if _views[i] is UnitView:
			continue
		var foot := ORIGIN + Vector2(u.x * CELL + CELL * 0.5, u.y * CELL + FOOT_Y)
		if _shadow_tex:
			draw_texture_rect(_shadow_tex, Rect2(foot.x - 36, foot.y - 12, 72, 24), false)
	for i in _units.size():
		var u: BattleUnit = _units[i]
		if not u.is_alive():
			continue
		var v: Node2D = _views[i]
		if v is UnitView:
			continue
		var spr := v as Sprite2D
		if spr.texture == null:
			var p := ORIGIN + Vector2(u.x * CELL + 16, u.y * CELL + 16)
			var col := Color(0.3, 0.6, 1.0) if u.side == 0 else Color(1.0, 0.35, 0.35)
			draw_rect(Rect2(p, Vector2(CELL - 32, CELL - 32)), col)
	var font: Font = UI_FONT
	draw_string(font, Vector2(40, 60), "Preview 1920x1080 | cell128 | L:paladin(UnitView)+hero | R:3 monsters(flip, bbox-align) | tick %d" % sim.tick, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	if _result_text != "":
		draw_string(font, ORIGIN + Vector2(0, -24), _result_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.YELLOW)
