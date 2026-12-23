# -*- coding: utf-8 -*-
## 960×540 原生战斗切片：64 格 / 5 单位 / 180 UI 栏 / 1px 原生线条。
## 背景与 UI/棋盘都在 960 原生坐标；外部用 2× NEAREST 显示到 1920。
extends Node2D

const CELL := 64.0
const COLS := 8
const ROWS := 4
const BATTLE_BOUNDS := Rect2i(0, 0, COLS, ROWS)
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
## 跑动循环（10 帧 @30fps = 0.33s，与 3 tick/格 = 0.3s 基本对齐）。
const ANIM_RUN_KNIGHT := "res://assets/sprites/units/anim/knight_run/frames"
const ANIM_FPS := 16.0
const RUN_FPS := 30.0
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
const RIGHT_RECT := Rect2(768, 72, 180, 456)
const BENCH_RECT := Rect2(192, 384, 576, 64)
const BENCH_SLOTS := RunState.BENCH_SLOTS
const BENCH_SLOT_SIZE := Vector2(64, 64)
const SHOP_RECT := Rect2(224, 448, 512, 92)
const SHOP_XP_BTN := Rect2(231, 454, 76, 34)
const SHOP_REFRESH_BTN := Rect2(231, 495, 76, 34)
const SHOP_LOCK_BTN := Rect2(642, 454, 84, 29)
const SHOP_START_BTN := Rect2(642, 495, 84, 43)
const SHOP_CARD_ORIGIN := Vector2(315, 452)
const SHOP_CARD_SIZE := Vector2(60, 88)
const SHOP_CARD_GAP := 4.0
## 商店卡池：购买后按 id 生成单位（数据表未填数值时用这里的演示 stats）。
## 定版价格（2026-12-10 面板）：普通 10 / 优秀 20 / 卓越 30 / 英雄 50 / 传说 100 / 神话 200。
## 射程按角色定位：近战 1 / 短程 2 / 远程 3 / 超远程 4~5，不按稀有度。
const SHOP_POOL := [
	{"id": "CH_001", "tex": "knight", "name": "骑士", "rarity": "普通", "cost": 10, "syn": "骑士 / 人类",
		"stats": {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0}},
	{"id": "CH_002", "tex": "ranger", "name": "游侠", "rarity": "普通", "cost": 10, "syn": "游侠 / 精灵",
		"stats": {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0}},
	{"id": "CH_003", "tex": "mage", "name": "法师", "rarity": "卓越", "cost": 30, "syn": "法师 / 人类",
		"stats": {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"}},
	{"id": "CH_004", "tex": "rogue", "name": "盗贼", "rarity": "优秀", "cost": 20, "syn": "盗贼 / 兽人",
		"stats": {"hp": 90, "atk": 18, "def": 3, "atk_speed": 8, "range": 1, "mana": 0}},
	{"id": "CH_005", "tex": "warrior", "name": "战士", "rarity": "卓越", "cost": 30, "syn": "战士 / 矮人",
		"stats": {"hp": 150, "atk": 16, "def": 8, "atk_speed": 12, "range": 1, "mana": 0}},
	{"id": "CH_006", "tex": "paladin", "name": "圣骑士", "rarity": "英雄", "cost": 50, "syn": "圣骑士 / 人类",
		"stats": {"hp": 180, "atk": 18, "def": 10, "atk_speed": 10, "range": 1, "mana": 100}},
	{"id": "CH_007", "tex": "priest", "name": "牧师", "rarity": "优秀", "cost": 20, "syn": "牧师 / 人类",
		"stats": {"hp": 85, "atk": 10, "def": 2, "atk_speed": 12, "range": 3, "mana": 100}},
	{"id": "CH_008", "tex": "warlock", "name": "术士", "rarity": "英雄", "cost": 50, "syn": "术士 / 恶魔",
		"stats": {"hp": 100, "atk": 22, "def": 3, "atk_speed": 12, "range": 3, "mana": 100}},
	{"id": "CH_009", "tex": "goblin", "name": "哥布林", "rarity": "普通", "cost": 10, "syn": "哥布林 / 兽人",
		"stats": {"hp": 90, "atk": 16, "def": 3, "atk_speed": 9, "range": 1, "mana": 0}},
	{"id": "CH_010", "tex": "skeleton", "name": "骷髅兵", "rarity": "普通", "cost": 10, "syn": "骷髅 / 亡灵",
		"stats": {"hp": 85, "atk": 15, "def": 4, "atk_speed": 9, "range": 1, "mana": 0}},
	{"id": "CH_011", "tex": "wolf", "name": "狼", "rarity": "优秀", "cost": 20, "syn": "狼 / 野兽",
		"stats": {"hp": 95, "atk": 20, "def": 2, "atk_speed": 7, "range": 1, "mana": 0}},
	{"id": "CH_012", "tex": "slime", "name": "史莱姆", "rarity": "普通", "cost": 10, "syn": "史莱姆 / 元素",
		"stats": {"hp": 130, "atk": 10, "def": 6, "atk_speed": 14, "range": 1, "mana": 0}},
]
const COST_COLORS := {
	10: Color(0.47, 0.44, 0.39),
	20: Color(0.33, 0.50, 0.36),
	30: Color(0.31, 0.43, 0.58),
	50: Color(0.49, 0.36, 0.57),
	100: Color(0.65, 0.53, 0.30),
	200: Color(0.85, 0.45, 0.30),
}
const BOSS_PANEL_X := 800.0
const BOSS_PANEL_W := 148.0
const BOSS_PANEL_Y := 14.0
const BOSS_ROW_H := 14.0
const BOSS_ROW_GAP := 2.0
## 皮肤资源；留空时用本文件里的代码绘制样式。
const DEFAULT_UI_SKIN := "res://assets/ui/battle_ui_skin.tres"
const SYNERGY_PAGE_PREV_RECT := Rect2(138, 78, 14, 18)
const SYNERGY_PAGE_NEXT_RECT := Rect2(174, 78, 14, 18)
const INVENTORY_RECT := Rect2(12, 286, 180, 242)
const INVENTORY_ITEM_TAB_RECT := Rect2(18, 296, 78, 20)
const INVENTORY_EQUIP_TAB_RECT := Rect2(102, 296, 84, 20)
const INVENTORY_GRID_ORIGIN := Vector2(22, 324)
const INVENTORY_CELL_SIZE := 32.0
const INVENTORY_COLUMNS := 5
const INVENTORY_ROWS := 5
const INVENTORY_PAGE_PREV_RECT := Rect2(54, 492, 22, 20)
const INVENTORY_PAGE_NEXT_RECT := Rect2(132, 492, 22, 20)
const SYNERGY_PAGE_NAMES := [
	["骑士", "法师", "游侠", "人类", "兽人"],
	["守护", "秘术", "迅捷", "暗影"],
]
const SYNERGY_PAGE_COUNTS := [
	[2, 1, 1, 2, 1],
	[2, 1, 1, 1],
]

const UNIT_NAMES := {
	"CH_001": "骑士",
	"CH_002": "游侠",
	"CH_003": "法师",
	"CH_004": "盗贼",
	"CH_005": "战士",
	"CH_006": "圣骑士",
	"CH_007": "牧师",
	"CH_008": "术士",
	"CH_009": "哥布林",
	"CH_010": "骷髅兵",
	"CH_011": "狼",
	"CH_012": "史莱姆",
}
const DMG_TAB_TEAM := Rect2(776, 112, 84, 18)
const DMG_TAB_ENEMY := Rect2(862, 112, 76, 18)
const RP_TAB_INFO := Rect2(776, 84, 84, 22)
const RP_TAB_DMG := Rect2(862, 84, 76, 22)
const INFO_SIZE := Vector2(320, 236)

@export var paladin_override: Texture2D
## 界面皮肤：贴图/九宫格样式集中在这里，换皮改资源即可。
@export var ui_skin: BattleUiSkin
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
## 演示阵容：开局放 3 个角色（knight/ranger/mage）；正式场景只放 1 个（Lv1 初始人口 4）。
@export var demo_lineup: bool = false

var sim: BattleSim
## 战斗效果运行时（光环/羁绊 modifier + 触发）；每回合 _start 重建。
var _resolver: EffectResolver
## 角色格位光环控制器（布阵锁定，开战结算一次，来源死亡移除）。
var _auras: InfluenceAuras
var _tick_timer: Timer
var _units: Array[BattleUnit] = []
var _views: Array[Node2D] = []
## 跨回合保留的上阵快照（战斗结束时记录，下一回合按满血重建）。
var _player_board: Array[Dictionary] = []
var _has_board_snapshot: bool = false
var _hero_tex: Array[Texture2D] = []
var _mon_tex: Array[Texture2D] = []
var _shadow_tex: Texture2D
var _anim_frame: int = 0
var _result_text: String = ""
var _bbox_cache: Dictionary = {}
var _anim_anchor: Dictionary = {}
var _anim_seq: Dictionary = {}
## 格间移动插值：BattleUnit -> {from, to, t, dur, dir}
var _move_anim: Dictionary = {}
## 跑动动画：BattleUnit -> AnimatedSprite2D（目前只有骑士）
var _run_views: Dictionary = {}
var _equip_target: BattleUnit = null
var _equip_base_speed: float = 15.0
var _equip_timer: Timer = null
var _equip_buffed: bool = false
## 短暂提示（人口满/金币不足等）。
var _hint_text: String = ""
var _hint_timer: Timer

## 右侧面板：0 = 信息，1 = 伤害。
var _right_tab: int = 0
## 右侧伤害面板：0 = 我方，1 = 怪物。
var _damage_tab: int = 0
## 商店贴图（view）；金币/等级/备战席/商店卡等状态在 _run。
var _shop_textures: Dictionary = {}
## id -> 商店卡（购买/出售时按 id 找回贴图与价格）。
var _card_by_id: Dictionary = {}
## 当前商店卡池：优先读 data/characters.json，缺失时回退 SHOP_POOL。
var _shop_pool: Array = []
## 一局状态：金币、等级、经验、血量、回合、连胜/连败、人口、备战席、商店。
var _run := RunState.new()
## 指针拖拽状态机；幽灵贴图/名字与 sim 暂停标志属于表现层，留在本文件。
var _drag := DragController.new()
var _drag_tex: Texture2D = null
var _drag_name: String = ""
var _drag_sim_was_running: bool = false
## 抓图/调试用：拖动幽灵的绘制位置；ZERO 时跟随鼠标。
var debug_drag_pos := Vector2.ZERO
## 左侧羁绊与背包演示分页。
var _synergy_page: int = 0
var _inventory_page: int = 0
var _inventory_tab: int = 0
## 右键单位信息弹窗。
var _info_unit: BattleUnit = null
var _info_layer: CanvasLayer
var _info_panel: Panel
var _info_portrait: TextureRect
var _info_name: Label
var _info_meta: Label
var _info_stats: Label
var _info_damage: Label
var _info_skill: Label
## 调试/截图用：启动后自动打开某个单位的信息（如 "MON_001"）。
@export var debug_info_id: String = ""
## 调试/截图用：启动时选中的伤害页签（0 我方 / 1 怪物）。
@export var debug_damage_tab: int = 0
## 调试/截图用：启动时选中右栏页签（0 信息 / 1 伤害）。
@export var debug_right_tab: int = 0

@onready var _board_view: BoardView = $BoardView
@onready var _units_root: Node2D = $Units
var _skin: BattleUiSkin


func _ready() -> void:
	_skin = ui_skin
	if _skin == null:
		_skin = load(DEFAULT_UI_SKIN) as BattleUiSkin
	_board_view.cell_size = CELL
	_board_view.origin = ORIGIN
	_board_view.cell_clicked.connect(_on_board_cell_clicked)
	_board_view.cell_hovered.connect(_on_board_cell_hovered)
	_hero_tex = [_load(HERO_B)]
	_mon_tex = [_load(MON_DRAGON), _load(MON_HYDRA), _load(MON_GOLEM)]
	for card: Dictionary in SHOP_POOL:
		var key := String(card["tex"])
		_shop_textures[key] = _load(CHAR_64 % key)
		_card_by_id[String(card["id"])] = card
	_shop_pool = _build_shop_pool()
	for card: Dictionary in _shop_pool:
		var key := String(card["tex"])
		_shop_textures[key] = _load(CHAR_64 % key)
		_card_by_id[String(card["id"])] = card
	_run.init_card_pool(_shop_pool)
	_roll_shop()
	_shadow_tex = _load("res://assets/sprites/fx/shadow_ellipse_72x24.png")
	_tick_timer = Timer.new()
	_tick_timer.wait_time = TICK_SECONDS
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)
	_hint_timer = Timer.new()
	_hint_timer.wait_time = 2.0
	_hint_timer.one_shot = true
	_hint_timer.timeout.connect(_clear_hint)
	add_child(_hint_timer)
	_build_info_ui()
	_start()
	if _is_demo():
		if not pause_sim:
			_tick_timer.start()
	else:
		_enter_prepare()


func _on_board_cell_clicked(cell: Vector2i) -> void:
	print("[Battle960] board click ", cell)


## 悬停切格时刷新右侧信息面板与光环预览高亮。
func _on_board_cell_hovered(_cell: Vector2i) -> void:
	queue_redraw()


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
	for r: AnimatedSprite2D in _run_views.values():
		if is_instance_valid(r):
			r.queue_free()
	_run_views.clear()
	_move_anim.clear()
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
	# 读档后场景层还没有快照：从 RunState.board 恢复上一回合的棋盘。
	if not _has_board_snapshot and not _run.board.is_empty():
		_player_board.clear()
		for snap: Variant in _run.board:
			if typeof(snap) == TYPE_DICTIONARY:
				_player_board.append((snap as Dictionary).duplicate(true))
		_has_board_snapshot = true
	_damage_tab = clampi(debug_damage_tab, 0, 1)
	_right_tab = clampi(debug_right_tab, 0, 1)
	_synergy_page = 0
	_inventory_page = 0
	_inventory_tab = 0
	_close_info()
	_reset_press()
	sim = BattleSim.new(12345)
	sim.bounds = Rect2i(0, 0, COLS, ROWS)
	_resolver = EffectResolver.new(DataLoader.table("effects"))
	_auras = InfluenceAuras.new(_resolver)
	sim.event_sink = _on_sim_event
	sim.before_action = _refresh_condition_mods
	if anim_mode and speed_demo:
		_add_anim_unit("SLOW_1.5s", 1, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": 15, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
		_add_anim_unit("FAST_1.0s", 3, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": 10, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
	elif anim_mode and equip_demo:
		_equip_base_speed = 15.0
		_add_anim_unit("BASE", 1, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": _equip_base_speed, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
		_equip_target = _add_anim_unit("AS+30%", 3, 2, {"hp": 500, "atk": 5, "def": 2, "atk_speed": _equip_base_speed, "range": 8, "mana": 0}, ANIM_RANGER, &"attack", false)
		_equip_timer = Timer.new()
		_equip_timer.wait_time = 3.0
		_equip_timer.one_shot = true
		_equip_timer.timeout.connect(_apply_equip_buff)
		add_child(_equip_timer)
		_equip_timer.start()
	elif _has_board_snapshot:
		for snap: Dictionary in _player_board:
			_spawn_snapshot(snap)
	elif anim_mode:
		_add_anim_unit("CH_001", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0}, ANIM_KNIGHT, &"idle", true)
		if demo_lineup:
			_add_anim_unit("CH_002", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0}, ANIM_RANGER, &"attack", false)
			var mage := _add_anim_unit("CH_003", 2, 2, {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"}, ANIM_MAGE, &"cast", false)
			mage.cast_time = 15
	else:
		# 正式运行时：角色用新的 64 批次（units64），旧角色（hero_sheet2_64 / paladin_64）废弃
		_add_char("CH_001", "knight", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0})
		if demo_lineup:
			_add_char("CH_002", "ranger", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0})
			_add_char("CH_003", "mage", 2, 2, {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"})
	# 怪物原始 128/256 不降采样，按占位落子：龙 3×3、九头蛇 2×2、魔像 1×1（内容约 1.2 格）
	# Boss 统一 2×2（拍板）：3×3 在 4 行棋盘会被 row 1 单位卡死；2×2 可绕行。
	_add_monster("MON_001", 5, 1, {"hp": 180, "atk": 22, "def": 8, "atk_speed": 9, "range": 1, "mana": 0}, _mon_tex[0], 2)
	_add_monster("MON_002", 3, 2, {"hp": 150, "atk": 18, "def": 5, "atk_speed": 10, "range": 2, "mana": 0}, _mon_tex[1], 2)
	_add_monster("MON_003", 3, 1, {"hp": 120, "atk": 16, "def": 10, "atk_speed": 8, "range": 1, "mana": 0}, _mon_tex[2], 1)
	_update_visuals()
	if debug_info_id != "":
		for u: BattleUnit in _units:
			if u.id == debug_info_id:
				_open_info(u)
				break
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
func _add_char(id: String, unit: String, x: int, y: int, demo: Dictionary) -> BattleUnit:
	var tex := _load(CHAR_64 % unit)
	if tex == null:
		push_error("[Battle960] 缺少角色 64 资产: %s" % unit)
		return null
	var u := _make_unit(id, 0, x, y, demo)
	var spr := _new_char_sprite(tex)
	_units_root.add_child(spr)
	_views.append(spr)
	if unit == "knight":
		_add_run_sprite(u)
	return u


## 从跨回合快照重建一个上阵单位（满血）。
func _spawn_snapshot(snap: Dictionary) -> void:
	var u := _add_char(
		String(snap.get("id", "CH_000")),
		String(snap.get("tex", "knight")),
		int(snap.get("x", 0)),
		int(snap.get("y", 0)),
		snap.get("stats", {}) as Dictionary
	)
	if u != null:
		u.star = maxi(1, int(snap.get("star", 1)))


func _new_char_sprite(tex: Texture2D) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 1
	return spr


## 跑动 sprite：只在格间移动时显示，静态 sprite 同时隐藏。
func _add_run_sprite(u: BattleUnit) -> void:
	var run := _make_anim_sprite(ANIM_RUN_KNIGHT, &"run", true)
	if run == null:
		return
	run.animation = &"run"
	run.speed_scale = 1.0
	run.visible = false
	run.z_index = 2
	_units_root.add_child(run)
	_run_views[u] = run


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
	if dir == ANIM_KNIGHT:
		_add_run_sprite(u)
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
		_finish_battle(e == 0 and p > 0)
		return
	var prev: Dictionary = {}
	var alive_before: Dictionary = {}
	for u: BattleUnit in _units:
		prev[u] = Vector2i(u.x, u.y)
		alive_before[u] = u.is_alive()
	sim.step()
	if _resolver != null:
		_resolver.tick()
		_resolver.refresh_conditions()
	for u: BattleUnit in _units:
		if bool(alive_before.get(u, false)) and not u.is_alive():
			if _auras != null:
				_auras.on_unit_died(u)
	for u: BattleUnit in _units:
		if not u.is_alive():
			_move_anim.erase(u)
			continue
		var p: Vector2i = prev.get(u, Vector2i(u.x, u.y))
		if p != Vector2i(u.x, u.y):
			# 起点用旧格（逻辑坐标已更新），若上一段还没走完则从当前插值位置接上
			var from := _unit_draw_foot(u)
			if _move_anim.get(u, {}).is_empty():
				from = _foot_at(p, u.footprint)
			var to := _foot_point(u)
			_move_anim[u] = {
				"from": from,
				"to": to,
				"t": 0.0,
				"dur": maxf(0.05, float(u.move_ticks) * TICK_SECONDS),
				"dir": signf(to.x - from.x),
			}
	_anim_frame = (_anim_frame + 2) % TOTAL_FRAMES
	_update_visuals()
	if _info_panel != null and _info_panel.visible:
		_refresh_info()


## 演示场景（speed/equip）仍自动开战；正式场景走准备/开战/结算。
func _is_demo() -> bool:
	return speed_demo or equip_demo


func _show_hint(text: String) -> void:
	_hint_text = text
	_hint_timer.start()
	queue_redraw()


func _clear_hint() -> void:
	_hint_text = ""
	queue_redraw()


## 我方上阵单位数（人口）。
func _board_population() -> int:
	var n := 0
	for u: BattleUnit in _units:
		if u.side == 0:
			n += 1
	return n


func _can_deploy_more() -> bool:
	return _board_population() < _run.population_cap()


func _enter_prepare() -> void:
	_tick_timer.stop()
	_result_text = ""
	queue_redraw()


## 准备阶段点「开战」：开始 tick，进入 BATTLE。
func _on_start_battle() -> void:
	if not _run.begin_battle():
		return
	_apply_battle_effects()
	_result_text = ""
	_tick_timer.start()
	queue_redraw()


## 开战按棋盘站位结算效果：先羁绊（最小接线），再角色格位光环（布阵锁定）。
func _apply_battle_effects() -> void:
	if _resolver == null:
		return
	var board_units: Array = []
	for u: BattleUnit in _units:
		if u.side == 0 and u.is_alive():
			board_units.append(u)
	if board_units.is_empty():
		return
	# 1) 羁绊：命中最高档 effect_id，source = synergy:<SYN_ID>
	var active := SynergyCalculator.active(
		board_units, DataLoader.table("synergies"), DataLoader.table("characters"))
	for s: Dictionary in active:
		var effect_id := str(s.get("effect_id", "")).strip_edges()
		if effect_id == "":
			continue
		var sid := str(s.get("id", ""))
		var sname := str(s.get("name_zh", ""))
		for token: String in effect_id.split("|"):
			var eid := token.strip_edges()
			if eid == "":
				continue
			var row := _resolver.effect_row(eid)
			if row.is_empty():
				continue
			if str(row.get("target", "")) == "self":
				# 自身档（例如独立羁绊）：只对命中该羁绊的成员自身生效
				var key := "race" if str(s.get("category", "")) == "种族" else "class"
				for u: BattleUnit in board_units:
					var char_row := DataLoader.get_character(u.id)
					if str(char_row.get(key, "")) == sname:
						_resolver.apply(eid, "synergy:" + sid, {
							"units": _units, "owner": u, "target": u, "bounds": BATTLE_BOUNDS,
						})
			else:
				_resolver.apply(eid, "synergy:" + sid, {
					"units": _units, "owner": board_units[0], "bounds": BATTLE_BOUNDS,
				})
	# 2) 角色格位光环（同 effect 同目标只叠一次；来源死亡时移除）
	if _auras != null:
		var summary := _auras.apply_board(_units, DataLoader.table("characters"), BATTLE_BOUNDS)
		print("[Battle960] auras applied: sources=%d entries=%d" % [
			int(summary.get("sources", 0)), (summary.get("entries", []) as Array).size()])
	_refresh_condition_mods()


## 战斗结束：还原战斗内效果（含光环/羁绊），避免把加成写进跨回合快照。
func _end_battle_effects() -> void:
	if _auras != null:
		_auras.remove_all()
	if _resolver != null:
		_resolver.on_battle_end()
		_resolver.clear()


func _refresh_condition_mods() -> void:
	if _resolver != null:
		_resolver.refresh_conditions()


## BattleSim 事件出口：触发型效果 + 死亡时移除光环来源。
func _on_sim_event(event: String, payload: Dictionary) -> void:
	if _resolver != null:
		_resolver.fire(event, payload)
	if event == "on_death" and _auras != null:
		var dead: Variant = payload.get("owner", null)
		if dead is BattleUnit:
			_auras.on_unit_died(dead as BattleUnit)


## 战斗结束：先还原效果再存快照 → RunState 结算 → 显示结算遮罩（不自动重开）。
func _finish_battle(win: bool) -> void:
	_end_battle_effects()
	_snapshot_player_board()
	var settle := _run.settle_round(win, "battle")
	_result_text = _settle_text(settle)
	_update_visuals()
	queue_redraw()


## 记录我方上阵单位（含已阵亡），下一回合按满血重建。
func _snapshot_player_board() -> void:
	_player_board.clear()
	for u: BattleUnit in _units:
		if u.side != 0:
			continue
		var card: Dictionary = _card_by_id.get(u.id, {})
		_player_board.append({
			"id": u.id,
			"tex": String(card.get("tex", "knight")),
			"x": u.x,
			"y": u.y,
			"star": u.star,
			"stats": {
				"hp": u.max_hp,
				"atk": u.atk,
				"def": u.defense,
				"atk_speed": u.atk_speed,
				"range": u.attack_range,
				"mana": u.max_mana,
				"skill_id": u.skill_id,
				"footprint": u.footprint,
			},
		})
	_has_board_snapshot = true
	_run.board = _player_board.duplicate(true)


func _settle_text(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	var lines := PackedStringArray()
	lines.append("第 %d 回合 · %s" % [int(s.get("round", 0)), "胜利" if bool(s.get("win", false)) else "失败"])
	lines.append("基础收入 +%d    利息 +%d    事件 +%d" % [
		int(s.get("base", 0)), int(s.get("interest", 0)), int(s.get("event", 0))])
	var comp := int(s.get("compensation", 0))
	if comp > 0:
		lines.append("保险赔付 +%d" % comp)
	lines.append("金币 %d → %d" % [int(s.get("gold_before", 0)), int(s.get("gold_after", 0))])
	var xp := int(s.get("xp", 0))
	if xp > 0:
		lines.append("节点经验 +%d（Lv%d）" % [xp, int(s.get("level_after", 1))])
	lines.append("剩余保险 %d" % _run.insurance)
	if _run.is_game_over():
		lines.append("保险耗尽，已出局。")
	return "\n".join(lines)


func _continue_after_settle() -> void:
	if _run.is_game_over():
		_restart_run()
		return
	if not _run.advance_round():
		return
	_start()
	_roll_shop()
	_enter_prepare()


func _restart_run() -> void:
	_run.reset()
	_run.init_card_pool(_shop_pool)
	_player_board.clear()
	_has_board_snapshot = false
	_start()
	_roll_shop(true)
	_enter_prepare()


## 占位底边中点（脚底比格底高 4px）：1 格 = 格内 (32, 60)，3 格 = (96, 188)。
func _foot_point(u: BattleUnit) -> Vector2:
	return ORIGIN + Vector2(
		u.x * CELL + u.footprint * CELL * 0.5,
		u.y * CELL + u.footprint * CELL - (CELL - FOOT_Y)
	)


func _foot_at(cell: Vector2i, footprint: int) -> Vector2:
	return ORIGIN + Vector2(
		cell.x * CELL + footprint * CELL * 0.5,
		cell.y * CELL + footprint * CELL - (CELL - FOOT_Y)
	)


## 当前显示脚底：格间移动时按 move_ticks × 0.1s 插值，其余时间等于格子脚底。
func _unit_draw_foot(u: BattleUnit) -> Vector2:
	var m: Dictionary = _move_anim.get(u, {})
	if m.is_empty():
		return _foot_point(u)
	var k := clampf(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
	return (m["from"] as Vector2).lerp(m["to"] as Vector2, k)


func _process(delta: float) -> void:
	if _move_anim.is_empty():
		return
	for u: BattleUnit in _move_anim.keys():
		var m: Dictionary = _move_anim[u]
		m["t"] = float(m["t"]) + delta
		if float(m["t"]) >= float(m["dur"]):
			_move_anim.erase(u)
	_update_visuals()


## 跑动动画只在格间移动插值期间显示；静态 sprite 由调用方隐藏。
func _update_run_sprite(u: BattleUnit, foot: Vector2) -> void:
	var run: AnimatedSprite2D = _run_views.get(u, null)
	if run == null or not is_instance_valid(run):
		return
	var moving: bool = u.is_alive() and not _move_anim.get(u, {}).is_empty()
	run.visible = moving
	if not moving:
		if run.is_playing():
			run.stop()
		run.frame = 0
		return
	if not run.is_playing():
		run.play(&"run")
	var m: Dictionary = _move_anim.get(u, {})
	if m.has("dir") and float(m["dir"]) != 0.0:
		run.flip_h = float(m["dir"]) < 0.0
	var used: Rect2i = _anim_anchor.get(run, Rect2i())
	var tex := run.sprite_frames.get_frame_texture(&"run", run.frame)
	var w := float(tex.get_width()) if tex != null else 0.0
	var cx := used.position.x + used.size.x * 0.5
	if run.flip_h and w > 0.0:
		cx = w - cx
	run.position = Vector2(
		roundf(foot.x - cx),
		roundf(foot.y - (used.position.y + used.size.y))
	)


func _update_visuals() -> void:
	for i in _units.size():
		var u: BattleUnit = _units[i]
		var v: Node2D = _views[i]
		if not is_instance_valid(v):
			continue
		if _drag.is_dragging() and _drag.unit != null and u == _drag.unit:
			v.visible = false
			continue
		var left := ORIGIN + Vector2(u.x * CELL, u.y * CELL)
		var foot := _unit_draw_foot(u)
		_update_run_sprite(u, foot)
		if v is UnitView:
			var view := v as UnitView
			view.position = foot
			view.set_facing(1 if u.side == 0 else -1)
			view.sync_from_unit(u)
			continue
		if v is AnimatedSprite2D:
			var a := v as AnimatedSprite2D
			var running: bool = _run_views.has(u) and not _move_anim.get(u, {}).is_empty()
			a.visible = u.is_alive() and not running
			_sync_anim(a, u, foot)
			continue
		var spr := v as Sprite2D
		var running: bool = _run_views.has(u) and not _move_anim.get(u, {}).is_empty()
		spr.visible = u.is_alive() and not running
		if spr.centered and spr.hframes > 1:
			spr.frame = _anim_frame
			spr.position = left + Vector2(CELL * 0.5, CELL * 0.5)
		else:
			_place_by_content(spr, foot)
	queue_redraw()


func _draw() -> void:
	_draw_ui()
	_draw_aura_overlay()
	_draw_boss_panel()
	for i in _units.size():
		var u: BattleUnit = _units[i]
		if not u.is_alive() or _views[i] is UnitView:
			continue
		var foot := _unit_draw_foot(u)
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
	if speed_demo or equip_demo:
		for i in _units.size():
			var u: BattleUnit = _units[i]
			if not u.is_alive():
				continue
			var foot := _unit_draw_foot(u)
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
	_draw_drag_feedback()


## 拖动幽灵位置：调试可覆盖，默认跟随鼠标。
func _drag_point() -> Vector2:
	return debug_drag_pos if debug_drag_pos != Vector2.ZERO else get_local_mouse_position()


## 拖动反馈：落点高亮 + 跟随鼠标的半透明幽灵。
func _draw_drag_feedback() -> void:
	if not _drag.is_dragging():
		return
	var p := _drag_point()
	var slot := _bench_slot_at(p)
	var cell := _board_cell_at(p)
	if slot >= 0:
		var ok := _drag.source != DragController.Source.SHOP or _run.bench[slot] == null
		if _drag.source == DragController.Source.SHOP and _run.bench[slot] != null:
			ok = _run.first_empty_bench() >= 0
		var r := Rect2(BENCH_RECT.position + Vector2(slot * BENCH_SLOT_SIZE.x, 0.0), BENCH_SLOT_SIZE)
		draw_rect(r, Color(0.35, 0.85, 0.45, 0.28) if ok else Color(0.85, 0.30, 0.25, 0.28), true)
		draw_rect(r, Color(0.45, 0.95, 0.55, 0.9) if ok else Color(0.95, 0.40, 0.32, 0.9), false, 1.0)
	elif cell.x >= 0:
		var ok := _cell_free_for(cell, _drag.unit)
		draw_rect(Rect2(ORIGIN + Vector2(cell) * CELL, Vector2(CELL, CELL)),
			Color(0.35, 0.85, 0.45, 0.22) if ok else Color(0.85, 0.30, 0.25, 0.22), true)
		draw_rect(Rect2(ORIGIN + Vector2(cell) * CELL, Vector2(CELL, CELL)),
			Color(0.45, 0.95, 0.55, 0.85) if ok else Color(0.95, 0.40, 0.32, 0.85), false, 1.0)
	if _drag_tex != null:
		draw_texture_rect(_drag_tex, Rect2(p - Vector2(32.0, 44.0), Vector2(64.0, 64.0)), false,
			Color(1, 1, 1, 0.88))
	if _drag_name != "":
		draw_string(UI_FONT, p + Vector2(-34, 36), _drag_name,
			HORIZONTAL_ALIGNMENT_LEFT, 68, 10, Color(1.0, 0.95, 0.82))
	if SHOP_RECT.has_point(p) and (_drag.source == DragController.Source.BENCH
			or _drag.source == DragController.Source.BOARD):
		_draw_outlined_text(
			SHOP_RECT.position + Vector2(0, SHOP_RECT.size.y * 0.5 + 6),
			"拖动到此处解约", 16, Color(1.0, 0.94, 0.90),
			SHOP_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)


## Boss 面板：TOP HUD 右上角（与设计稿一致，避免占用棋盘下方）。
func _draw_boss_panel() -> void:
	var bosses: Array[BattleUnit] = []
	for u: BattleUnit in _units:
		if u.is_alive() and u.footprint >= 2:
			bosses.append(u)
	if bosses.is_empty():
		return
	var x := BOSS_PANEL_X
	var w := BOSS_PANEL_W
	for i in bosses.size():
		var u := bosses[i]
		var ry := BOSS_PANEL_Y + i * (BOSS_ROW_H + BOSS_ROW_GAP)
		draw_rect(Rect2(x, ry, w, BOSS_ROW_H), Color(0.03, 0.04, 0.07, 0.90), true)
		draw_rect(Rect2(x, ry, w, BOSS_ROW_H), Color(0.38, 0.46, 0.55, 0.85), false, 1.0)
		draw_string(UI_FONT, Vector2(x + 5, ry + 10), _boss_name(u.id),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.96, 0.97, 1.0))
		var st := clampi(u.state, 0, STATE_NAMES.size() - 1)
		draw_string(UI_FONT, Vector2(x + 34, ry + 10), STATE_NAMES[st],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, STATE_COLORS[st])
		var bx := x + 62.0
		var bw := w - 62.0 - 34.0
		var by := ry + 5.0
		var frac := clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
		draw_rect(Rect2(bx - 1, by - 1, bw + 2, 6), Color(0.02, 0.02, 0.04, 0.95))
		draw_rect(Rect2(bx, by, bw, 4), Color(0.20, 0.10, 0.14, 0.95))
		var fill := int(round(bw * frac))
		var col := Color(0.46, 0.84, 0.45)
		if frac <= 0.50:
			col = Color(0.96, 0.78, 0.30)
		if frac <= 0.25:
			col = Color(0.92, 0.35, 0.28)
		if fill > 0:
			draw_rect(Rect2(bx, by, fill, 4), col)
		draw_string(UI_FONT, Vector2(x + w - 33, ry + 10), "%d/%d" % [u.hp, u.max_hp],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.85, 0.88, 0.92))


func _panel(rect: Rect2, label: String, fill := Color(0.04, 0.06, 0.09, 0.78)) -> void:
	var style: StyleBoxTexture = _skin.panel_style if _skin != null else null
	if style != null:
		draw_style_box(style, rect)
	else:
		draw_rect(rect, fill, true)
		draw_rect(rect, Color(0.42, 0.52, 0.62, 0.9), false, 1.0)
	if label != "":
		draw_string(UI_FONT, rect.position + Vector2(8, 16), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.95, 0.98))


func _draw_bench() -> void:
	var strip: Texture2D = _skin.bench_strip if _skin != null else null
	var art := Rect2(BENCH_RECT.position,
		Vector2(BENCH_SLOT_SIZE.x * BENCH_SLOTS, BENCH_SLOT_SIZE.y))
	if strip != null:
		draw_texture_rect(strip, art, false)
	else:
		# 没有贴图时退回占位格；换皮只需给 ui_skin.bench_strip 赋值。
		_panel(BENCH_RECT, "备战席")
		for i in BENCH_SLOTS:
			var slot := Rect2(Vector2(BENCH_RECT.position.x + i * BENCH_SLOT_SIZE.x, BENCH_RECT.position.y),
				BENCH_SLOT_SIZE - Vector2(6, 6)).grow(0.0)
			draw_rect(slot, Color(0.03, 0.05, 0.07, 0.7), true)
			draw_rect(slot, Color(0.38, 0.48, 0.58, 0.8), false, 1.0)
	_draw_bench_units()


## 备战席单位：每槽一张 64 立绘；拖动中的槽暂时不画（由幽灵跟随鼠标）。
func _draw_bench_units() -> void:
	for i in BENCH_SLOTS:
		var entry: Variant = _run.bench[i]
		if entry == null:
			continue
		if _drag.is_dragging() and _drag.source == DragController.Source.BENCH and _drag.index == i:
			continue
		var tex: Texture2D = _shop_textures.get(String(entry.get("tex_key", "")), null)
		if tex == null:
			continue
		draw_texture_rect(tex, Rect2(
			BENCH_RECT.position + Vector2(i * BENCH_SLOT_SIZE.x, 0.0), BENCH_SLOT_SIZE), false)


## 商店面板：布局对齐设计稿，目前是演示卡与演示按钮（无经济/抽卡逻辑）。
func _draw_shop() -> void:
	_panel(SHOP_RECT, "", Color(0.055, 0.045, 0.038, 0.98))
	_draw_shop_button(SHOP_XP_BTN, "购买经验", str(Economy.XP_COST), false)
	_draw_shop_button(SHOP_REFRESH_BTN, "刷新", str(Economy.REFRESH_COST), false)

	for i in _run.shop.size():
		var card: Dictionary = _run.shop[i]
		var pos := SHOP_CARD_ORIGIN + Vector2(i * (SHOP_CARD_SIZE.x + SHOP_CARD_GAP), 0)
		var rect := Rect2(pos, SHOP_CARD_SIZE)
		if bool(card.get("sold", false)):
			# 已售出：留空槽，避免卡片平移导致误点。
			draw_rect(rect, Color(0.07, 0.065, 0.055, 1.0), true)
			draw_rect(rect, Color(0.20, 0.17, 0.13, 1.0), false, 1.0)
			continue
		var col: Color = COST_COLORS.get(int(card["cost"]), COST_COLORS[10])
		draw_rect(rect, Color(0.10, 0.09, 0.08, 1.0), true)
		draw_rect(rect, col, false, 1.0)
		var tex: Texture2D = _shop_textures.get(String(card["tex"]), null)
		if tex != null:
			# 立绘按 64 原生尺寸绘制并对齐卡片中心，保持像素锐利。
			draw_texture_rect(tex, Rect2(pos.x - 2, pos.y, 64, 64), false)
		draw_string(UI_FONT, Vector2(pos.x + 3, pos.y + 68), String(card["name"]),
			HORIZONTAL_ALIGNMENT_LEFT, SHOP_CARD_SIZE.x - 6, 10, Color(0.93, 0.91, 0.88))
		draw_string(UI_FONT, Vector2(pos.x + 3, pos.y + 81), String(card["syn"]),
			HORIZONTAL_ALIGNMENT_LEFT, SHOP_CARD_SIZE.x - 6, 8, Color(0.70, 0.68, 0.63))
		var badge := Rect2(pos.x + SHOP_CARD_SIZE.x - 26, pos.y + 2, 24, 14)
		draw_rect(badge, Color(0.04, 0.035, 0.03, 1.0), true)
		draw_rect(badge, col, false, 1.0)
		draw_string(UI_FONT, badge.position + Vector2(0, 11), str(card["cost"]),
			HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 8, Color(0.96, 0.84, 0.55))

	_draw_shop_button(SHOP_LOCK_BTN, "锁定", "", _run.shop_locked)
	var start_label := "开战"
	if _run.is_battle():
		start_label = "战斗中"
	elif _run.is_settle():
		start_label = "结算"
	elif _run.is_game_over():
		start_label = "已出局"
	_draw_shop_button(SHOP_START_BTN, start_label, "", false, _run.is_prepare())

	# 拖动已购买角色时，商店变成“解约/出售”落点（文字在幽灵之后绘制，保证可读）。
	if _drag.is_dragging() and (_drag.source == DragController.Source.BENCH
			or _drag.source == DragController.Source.BOARD):
		var over := SHOP_RECT.has_point(_drag_point())
		draw_rect(SHOP_RECT, Color(0.52, 0.10, 0.08, 0.88) if over
			else Color(0.40, 0.08, 0.06, 0.70), true)
		draw_rect(SHOP_RECT, Color(0.96, 0.58, 0.46, 1.0), false, 1.0)


func _draw_shop_button(rect: Rect2, label: String, cost: String, active: bool, hot := false) -> void:
	var fill := Color(0.16, 0.13, 0.11, 1.0)
	var edge := Color(0.45, 0.37, 0.28, 1.0)
	if hot:
		fill = Color(0.44, 0.19, 0.14, 1.0)
		edge = Color(0.81, 0.49, 0.36, 1.0)
	if active:
		fill = Color(0.30, 0.23, 0.15, 1.0)
		edge = Color(0.88, 0.68, 0.33, 1.0)
	draw_rect(rect, fill, true)
	draw_rect(rect, edge, false, 1.0)
	if cost == "":
		draw_string(UI_FONT, rect.position + Vector2(0, rect.size.y * 0.5 + 4), label,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11,
			Color(0.97, 0.92, 0.84) if hot else Color(0.90, 0.86, 0.79))
	else:
		draw_string(UI_FONT, rect.position + Vector2(8, 14), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.90, 0.87, 0.80))
		draw_string(UI_FONT, rect.position + Vector2(8, 28), cost,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.96, 0.82, 0.52))


## 抽卡：按等级概率从数据卡池抽 5 张；没有概率/卡池数据时回退轮换。
func _roll_shop(force: bool = false) -> void:
	var probs := _level_probabilities(_run.level)
	if probs.is_empty():
		_run.roll_shop(_shop_pool, force)
	else:
		_run.roll_shop_weighted(_shop_pool, probs, force)


## 从 data/characters.json 构建商店池；缺字段的行跳过。
func _build_shop_pool() -> Array:
	var pool: Array = []
	for row: Dictionary in DataLoader.table("characters"):
		var id := str(row.get("id", "")).strip_edges()
		if id == "":
			continue
		if str(row.get("rarity", "")).strip_edges() == "":
			continue
		if str(row.get("cost", "")).strip_edges() == "":
			continue
		if str(row.get("hp", "")).strip_edges() == "":
			continue
		var icon := str(row.get("icon", "knight")).strip_edges()
		if icon == "":
			icon = "knight"
		pool.append({
			"id": id,
			"tex": icon,
			"name": str(row.get("name_zh", id)),
			"rarity": str(row.get("rarity", "")),
			"cost": int(row.get("cost", 10)),
			"syn": "%s / %s" % [str(row.get("race", "")), str(row.get("class", ""))],
			"stats": {
				"hp": int(row.get("hp", 1)),
				"atk": int(row.get("atk", 0)),
				"def": int(row.get("def", 0)),
				"atk_speed": float(row.get("atk_speed", 10)),
				"range": int(row.get("range", 1)),
				"mana": int(row.get("mana", 0)),
				"skill_id": str(row.get("skill_id", "")),
			},
		})
	if pool.is_empty():
		pool = SHOP_POOL.duplicate(true)
	return pool


## 当前等级概率：[普通, 优秀, 卓越, 英雄, 传说, 神话]%；缺失返回空数组。
func _level_probabilities(level: int) -> Array:
	for row: Dictionary in DataLoader.table("probabilities"):
		if int(row.get("level", 0)) != level:
			continue
		var keys := ["p_common", "p_good", "p_excellent", "p_hero", "p_legend", "p_myth"]
		var probs: Array = []
		var total := 0
		for k: String in keys:
			var v := maxi(0, int(row.get(k, 0)))
			probs.append(v)
			total += v
		if total > 0:
			return probs
	return []


## 购买经验：50 金 / 50 经验；基础 6 级封顶，7 级只走彩蛋/事件。
func _buy_xp() -> void:
	if _run.level >= Economy.LEVEL_MAX:
		_show_hint("已满级（%d 级）" % Economy.LEVEL_MAX)
		print("[shop] 已满级（%d 级）" % _run.level)
		return
	if not _run.spend(Economy.XP_COST):
		_show_hint("金币不足：购买经验需要 %d，当前 %d" % [Economy.XP_COST, _run.gold])
		print("[shop] 金币不足：购买经验需要 %d，当前 %d" % [Economy.XP_COST, _run.gold])
		return
	var levels := _run.add_exp(Economy.XP_PER_BUY)
	print("[shop] 购买经验 +%d（-%d 金，剩余 %d）：Lv%d %d/%d%s" % [
		Economy.XP_PER_BUY, Economy.XP_COST, _run.gold, _run.level,
		_run.exp, maxi(0, _run.xp_to_next_level()), "（升级）" if levels > 0 else ""])
	queue_redraw()


## 刷新商店：25 金；锁定状态下先提示解锁。
func _reroll_shop() -> void:
	if _run.shop_locked:
		_show_hint("商店已锁定，先解锁再刷新")
		print("[shop] 商店已锁定，先解锁再刷新")
		return
	if not _run.spend(Economy.REFRESH_COST):
		_show_hint("金币不足：刷新需要 %d，当前 %d" % [Economy.REFRESH_COST, _run.gold])
		print("[shop] 金币不足：刷新需要 %d，当前 %d" % [Economy.REFRESH_COST, _run.gold])
		return
	_roll_shop()
	queue_redraw()


# ---------------------------------------------------------------------------
# 商店购买 / 备战席 / 拖动 / 出售
# ---------------------------------------------------------------------------

func _shop_card_rect(i: int) -> Rect2:
	return Rect2(SHOP_CARD_ORIGIN + Vector2(i * (SHOP_CARD_SIZE.x + SHOP_CARD_GAP), 0.0),
		SHOP_CARD_SIZE)


func _shop_card_at(pos: Vector2) -> int:
	for i in _run.shop.size():
		if _shop_card_rect(i).has_point(pos):
			return i
	return -1


func _bench_slot_at(pos: Vector2) -> int:
	if not BENCH_RECT.has_point(pos):
		return -1
	var i := int((pos.x - BENCH_RECT.position.x) / BENCH_SLOT_SIZE.x)
	return clampi(i, 0, BENCH_SLOTS - 1)


func _board_cell_at(pos: Vector2) -> Vector2i:
	var local := pos - ORIGIN
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var cell := Vector2i(int(local.x / CELL), int(local.y / CELL))
	if cell.x >= COLS or cell.y >= ROWS:
		return Vector2i(-1, -1)
	return cell


func _cell_free_for(cell: Vector2i, ignore: BattleUnit = null) -> bool:
	for u: BattleUnit in _units:
		if u == ignore or not u.is_alive():
			continue
		if u.cell_rect().has_point(cell):
			return false
	return true


func _card_cost(id: String) -> int:
	var card: Dictionary = _card_by_id.get(id, {})
	return maxi(1, int(card.get("cost", 1)))


func _unit_cost(u: BattleUnit) -> int:
	return _card_cost(u.id) if u != null else 1


## 点击购买：扣钱 -> 最左侧空备战席。
func _buy_card_to_bench(index: int) -> void:
	var slot := _run.first_empty_bench()
	if slot < 0:
		_show_hint("备战席已满")
		print("[shop] 备战席已满，无法购买")
		return
	_buy_card_to_slot(index, slot)


func _buy_card_to_slot(index: int, slot: int) -> bool:
	var card := _run.shop_card(index)
	if card.is_empty():
		return false
	if slot < 0 or slot >= RunState.BENCH_SLOTS:
		return false
	var cost := int(card["cost"])
	if not _run.spend(cost):
		_show_hint("金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		print("[shop] 金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		return false
	_run.mark_sold(index)
	_run.put_bench(slot, _run.new_bench_entry(card))
	_try_merge_all()
	print("[shop] 购买 %s（-%d 金币，剩余 %d）：备战席 %d" % [card["name"], cost, _run.gold, slot])
	queue_redraw()
	return true


## 拖动购买到棋盘：直接生成到该格并加入战斗。
func _buy_card_to_board(index: int, cell: Vector2i) -> bool:
	var card := _run.shop_card(index)
	if card.is_empty():
		return false
	if not _can_deploy_more():
		_show_hint("人口已满（%d/%d），先升级或下阵" % [_board_population(), _run.population_cap()])
		print("[shop] 人口已满，无法上阵")
		return false
	if not _cell_free_for(cell):
		print("[shop] 目标格已被占用")
		return false
	var cost := int(card["cost"])
	if not _run.spend(cost):
		_show_hint("金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		print("[shop] 金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		return false
	_run.mark_sold(index)
	_add_char(String(card["id"]), String(card["tex"]), cell.x, cell.y, card.get("stats", {}))
	_try_merge_all()
	print("[shop] 购买 %s（-%d 金币，剩余 %d）：上阵 %s" % [card["name"], cost, _run.gold, cell])
	_update_visuals()
	return true


func _bench_to_board(slot: int, cell: Vector2i) -> bool:
	var entry: Variant = _run.bench_at(slot)
	if entry == null or not (entry is Dictionary) or entry.is_empty():
		return false
	if not _can_deploy_more():
		_show_hint("人口已满（%d/%d），先升级或下阵" % [_board_population(), _run.population_cap()])
		print("[bench] 人口已满，无法上阵")
		return false
	if not _cell_free_for(cell):
		return false
	var u: BattleUnit = entry["unit"]
	_run.take_bench(slot)
	var tex: Texture2D = _shop_textures.get(String(entry.get("tex_key", "")), null)
	_place_unit_on_board(u, tex, cell)
	print("[bench] %s 上阵 %s" % [entry["name"], cell])
	return true


## 把已有单位实体放上棋盘（备战席 -> 棋盘）。
func _place_unit_on_board(u: BattleUnit, tex: Texture2D, cell: Vector2i) -> void:
	u.x = cell.x
	u.y = cell.y
	u.hp = maxi(1, u.hp)
	u.state = BattleUnit.State.IDLE
	u.atk_cd = 0.0
	u.move_cd = 0
	sim.add_unit(u)
	_units.append(u)
	var spr := _new_char_sprite(tex)
	_units_root.add_child(spr)
	_views.append(spr)
	var card: Dictionary = _card_by_id.get(u.id, {})
	if String(card.get("tex", "")) == "knight":
		_add_run_sprite(u)
	_update_visuals()


## 三合一：3 个同名同星 → 升 1 星，保留一个（优先棋盘位），其余移除。
func _try_merge_all() -> void:
	var changed := true
	while changed:
		changed = false
		for star: int in [1, 2]:
			var groups: Dictionary = {}
			for i in _run.bench.size():
				var entry: Variant = _run.bench[i]
				if entry == null:
					continue
				var bu: BattleUnit = entry.get("unit", null)
				if bu == null or bu.star != star:
					continue
				if not groups.has(bu.id):
					groups[bu.id] = []
				groups[bu.id].append({"where": "bench", "index": i, "unit": bu})
			for i in _units.size():
				var u: BattleUnit = _units[i]
				if u.side != 0 or u.star != star:
					continue
				if not groups.has(u.id):
					groups[u.id] = []
				groups[u.id].append({"where": "board", "index": i, "unit": u})
			for id: String in groups:
				var picks: Array = groups[id]
				if picks.size() >= 3:
					_merge_three(picks.slice(0, 3))
					changed = true
					_update_visuals()
					queue_redraw()
					break
			if changed:
				break


func _merge_three(picks: Array) -> void:
	var keep: Dictionary = picks[0]
	for p: Dictionary in picks:
		if String(p["where"]) == "board":
			keep = p
			break
	var keep_unit: BattleUnit = keep["unit"]
	var old_star := keep_unit.star
	var bench_removals: Array[int] = []
	var board_removals: Array[int] = []
	for p: Dictionary in picks:
		if p == keep:
			continue
		if String(p["where"]) == "bench":
			bench_removals.append(int(p["index"]))
		else:
			board_removals.append(int(p["index"]))
	for i: int in bench_removals:
		_run.bench[i] = null
	board_removals.sort()
	board_removals.reverse()
	for i: int in board_removals:
		_remove_board_unit_at(i)
	keep_unit.star = old_star + 1
	var old_mult: float = Economy.STAR_HP_MULT[clampi(old_star - 1, 0, Economy.STAR_HP_MULT.size() - 1)]
	var new_mult: float = Economy.STAR_HP_MULT[clampi(old_star, 0, Economy.STAR_HP_MULT.size() - 1)]
	var ratio: float = new_mult / old_mult
	keep_unit.max_hp = int(round(float(keep_unit.max_hp) * ratio))
	keep_unit.atk = int(round(float(keep_unit.atk) * ratio))
	keep_unit.hp = keep_unit.max_hp
	if keep_unit.star >= 3:
		_run.remove_card_from_pool(String(keep_unit.id))
	print("[merge] %s %d★ -> %d★（HP %d / ATK %d）" % [
		keep_unit.id, old_star, keep_unit.star, keep_unit.max_hp, keep_unit.atk])


## 从棋盘移除单位，同时清理 sim / 视图 / 动画缓存（保持 _units 与 _views 对齐）。
func _remove_board_unit_at(index: int) -> void:
	if index < 0 or index >= _units.size():
		return
	var u: BattleUnit = _units[index]
	if sim != null:
		sim.units.erase(u)
	_units.remove_at(index)
	if index < _views.size():
		var v: Node = _views[index]
		if is_instance_valid(v):
			v.queue_free()
		_views.remove_at(index)
	_move_anim.erase(u)
	_run_views.erase(u)


func _move_board_unit(u: BattleUnit, cell: Vector2i) -> void:
	u.x = cell.x
	u.y = cell.y
	_move_anim.erase(u)
	print("[drag] %s 移动到 %s" % [_display_name(u), cell])
	_update_visuals()


func _board_to_bench(u: BattleUnit, slot: int) -> void:
	if slot < 0 or slot >= RunState.BENCH_SLOTS or _run.bench_at(slot) != null:
		return
	var card: Dictionary = _card_by_id.get(u.id, {})
	var entry := {
		"unit": u,
		"id": u.id,
		"name": _display_name(u),
		"cost": _unit_cost(u),
		"tex_key": String(card.get("tex", "")),
	}
	_remove_board_unit(u)
	_run.put_bench(slot, entry)
	print("[drag] %s 放入备战席 %d" % [entry["name"], slot])
	_update_visuals()


## 把棋盘单位从 sim / 视图里彻底移除（上阵到备战席或出售）。
func _remove_board_unit(u: BattleUnit) -> void:
	var i := _units.find(u)
	if i >= 0:
		if i < _views.size():
			var v: Node2D = _views[i]
			if is_instance_valid(v):
				v.queue_free()
			_views.remove_at(i)
		_units.remove_at(i)
	if sim != null:
		sim.units.erase(u)
	var run: AnimatedSprite2D = _run_views.get(u, null)
	if run != null and is_instance_valid(run):
		run.queue_free()
	_run_views.erase(u)
	_move_anim.erase(u)
	_anim_seq.erase(u)
	_anim_anchor.erase(u)


func _sell_bench(slot: int) -> void:
	var entry: Variant = _run.take_bench(slot)
	if entry == null or not (entry is Dictionary) or entry.is_empty():
		return
	var base_cost := int(entry["cost"])
	var star := 1
	var u: BattleUnit = entry.get("unit", null)
	if u != null:
		star = maxi(1, u.star)
	var refund := Economy.sell_refund(base_cost, star)
	_run.gain(refund)
	_run.return_copies_to_pool(String(entry["id"]), star)
	print("[shop] 出售 %s（%d★，+%d 金币，剩余 %d）" % [entry["name"], star, refund, _run.gold])
	queue_redraw()


func _sell_board(u: BattleUnit) -> void:
	if u == null or u.side != 0:
		return
	var refund := Economy.sell_refund(_unit_cost(u), maxi(1, u.star))
	var name := _display_name(u)
	_remove_board_unit(u)
	_run.gain(refund)
	_run.return_copies_to_pool(u.id, maxi(1, u.star))
	print("[shop] 出售 %s（%d★，+%d 金币，剩余 %d）" % [name, maxi(1, u.star), refund, _run.gold])
	_update_visuals()


## E 键出售：优先鼠标下的备战席单位，其次鼠标下的棋盘单位。
func _sell_at(pos: Vector2) -> void:
	var slot := _bench_slot_at(pos)
	if slot >= 0 and _run.bench_at(slot) != null:
		_sell_bench(slot)
		return
	var u := _unit_at_screen(pos)
	if u != null and u.side == 0:
		_sell_board(u)
		return
	print("[shop] 鼠标下没有可出售的我方单位")


# ---------------------------------------------------------------------------
# 拖动输入：DragController 管按下/阈值/取消；这里只做表现与落点结算
# ---------------------------------------------------------------------------

func _begin_drag(source: int, index: int, unit: BattleUnit, pos: Vector2) -> void:
	_drag.begin(source, index, unit, pos)
	_drag_tex = null
	_drag_name = ""


func _reset_press() -> void:
	_drag.reset()
	_drag_tex = null
	_drag_name = ""
	_drag_sim_was_running = false


func _update_press(pos: Vector2) -> void:
	if _drag.update(pos):
		_prepare_drag()
		queue_redraw()
	elif _drag.is_dragging():
		# 拖动中鼠标移动也要刷新幽灵与光环落点预览
		queue_redraw()


func _prepare_drag() -> void:
	match _drag.source:
		DragController.Source.SHOP:
			var card := _run.shop_card(_drag.index)
			if card.is_empty():
				return
			_drag_tex = _shop_textures.get(String(card["tex"]), null)
			_drag_name = String(card["name"])
		DragController.Source.BENCH:
			var entry: Variant = _run.bench_at(_drag.index)
			if entry == null:
				return
			_drag_tex = _shop_textures.get(String(entry.get("tex_key", "")), null)
			_drag_name = String(entry.get("name", ""))
		DragController.Source.BOARD:
			if _drag.unit == null:
				return
			_drag_tex = _unit_texture(_drag.unit)
			_drag_name = _display_name(_drag.unit)
			# 拖动期间暂停战斗，避免目标格被单位走动占用。
			_drag_sim_was_running = not _tick_timer.is_stopped()
			_tick_timer.stop()


## 结束一次拖拽/点击：恢复 sim（若因拖动暂停）并清状态。
func _finish_drag_state() -> void:
	var was_board := _drag.source == DragController.Source.BOARD
	var resume := _drag_sim_was_running
	_reset_press()
	if was_board and resume and sim != null and not sim.is_over() and not pause_sim and _run.is_battle():
		_tick_timer.start()
	# 卖光我方单位后 sim 已结束，但 timer 不会再 tick：这里补一次结算。
	if sim != null and sim.is_over() and _tick_timer.is_stopped() and _run.is_battle():
		_on_tick()
	_update_visuals()
	queue_redraw()


func _cancel_drag() -> void:
	if not _drag.is_pressed():
		return
	_finish_drag_state()


func _on_left_press(pos: Vector2) -> bool:
	if not _run.is_prepare():
		return false
	var card := _shop_card_at(pos)
	if card >= 0 and not _run.shop_card(card).is_empty():
		_begin_drag(DragController.Source.SHOP, card, null, pos)
		return true
	var slot := _bench_slot_at(pos)
	if slot >= 0 and _run.bench_at(slot) != null:
		_begin_drag(DragController.Source.BENCH, slot, null, pos)
		return true
	var u := _unit_at_screen(pos)
	if u != null and u.side == 0:
		_begin_drag(DragController.Source.BOARD, -1, u, pos)
		return true
	return false


func _on_left_release(pos: Vector2) -> void:
	if not _drag.is_pressed():
		return
	if _drag.is_dragging():
		match _drag.source:
			DragController.Source.SHOP:
				_drop_shop(pos)
			DragController.Source.BENCH:
				_drop_bench(pos)
			DragController.Source.BOARD:
				_drop_board(pos)
	elif _drag.source == DragController.Source.SHOP:
		_buy_card_to_bench(_drag.index)
	_finish_drag_state()


func _drop_shop(pos: Vector2) -> void:
	var slot := _bench_slot_at(pos)
	if slot >= 0:
		if _run.bench_at(slot) != null:
			slot = _run.first_empty_bench()
		if slot >= 0:
			_buy_card_to_slot(_drag.index, slot)
		else:
			print("[shop] 备战席已满，取消购买")
		return
	var cell := _board_cell_at(pos)
	if cell.x >= 0:
		_buy_card_to_board(_drag.index, cell)


func _drop_bench(pos: Vector2) -> void:
	var entry: Variant = _run.bench_at(_drag.index)
	if entry == null:
		return
	if SHOP_RECT.has_point(pos):
		_sell_bench(_drag.index)
		return
	var slot := _bench_slot_at(pos)
	if slot >= 0:
		if slot != _drag.index:
			_run.swap_bench(slot, _drag.index)
			queue_redraw()
		return
	var cell := _board_cell_at(pos)
	if cell.x >= 0:
		_bench_to_board(_drag.index, cell)


func _drop_board(pos: Vector2) -> void:
	var u := _drag.unit
	if u == null or not u.is_alive():
		return
	if SHOP_RECT.has_point(pos):
		_sell_board(u)
		return
	var slot := _bench_slot_at(pos)
	if slot >= 0:
		if _run.bench_at(slot) == null:
			_board_to_bench(u, slot)
		return
	var cell := _board_cell_at(pos)
	if cell.x >= 0 and _cell_free_for(cell, u):
		_move_board_unit(u, cell)


# ---------------------------------------------------------------------------
# 格位光环预览（准备阶段：选中 / 悬停 / 拖动落点）
# ---------------------------------------------------------------------------

func _player_unit_at_cell(cell: Vector2i) -> BattleUnit:
	if cell.x < 0 or cell.y < 0:
		return null
	for u: BattleUnit in _units:
		if u.is_alive() and u.side == 0 and u.cell_rect().has_point(cell):
			return u
	return null


## 当前要预览的光环：拖动落点 > 鼠标悬停单位 > 选中格单位；无光环返回 {}。
func _aura_preview_now() -> Dictionary:
	if not _run.is_prepare():
		return {}
	var effects_rows: Array = DataLoader.table("effects")
	var character_rows: Array = DataLoader.table("characters")
	if _drag.is_dragging():
		var cell := _board_cell_at(_drag_point())
		match _drag.source:
			DragController.Source.BOARD:
				var du := _drag.unit
				if du != null and du.side == 0:
					if cell.x >= 0 and _cell_free_for(cell, du):
						var pv_board := InfluenceAuras.preview_at(
							cell, du.id, _units, effects_rows, character_rows, BATTLE_BOUNDS, du)
						if not pv_board.is_empty():
							return {"preview": pv_board, "owner_cell": cell, "dragging": true}
					var pv_orig := InfluenceAuras.preview(
						du, _units, effects_rows, character_rows, BATTLE_BOUNDS)
					if not pv_orig.is_empty():
						return {"preview": pv_orig, "owner_cell": Vector2i(du.x, du.y), "dragging": true}
			DragController.Source.SHOP:
				if cell.x >= 0 and _cell_free_for(cell):
					var card := _run.shop_card(_drag.index)
					if not card.is_empty():
						var pv_shop := InfluenceAuras.preview_at(
							cell, String(card.get("id", "")), _units,
							effects_rows, character_rows, BATTLE_BOUNDS)
						if not pv_shop.is_empty():
							return {"preview": pv_shop, "owner_cell": cell, "dragging": true}
			DragController.Source.BENCH:
				if cell.x >= 0 and _cell_free_for(cell):
					var entry: Variant = _run.bench_at(_drag.index)
					if entry is Dictionary and not (entry as Dictionary).is_empty():
						var bench_unit: BattleUnit = null
						var raw_unit: Variant = (entry as Dictionary).get("unit", null)
						if raw_unit is BattleUnit:
							bench_unit = raw_unit as BattleUnit
						var pv_bench := InfluenceAuras.preview_at(
							cell, String((entry as Dictionary).get("id", "")), _units,
							effects_rows, character_rows, BATTLE_BOUNDS, bench_unit)
						if not pv_bench.is_empty():
							return {"preview": pv_bench, "owner_cell": cell, "dragging": true}
		return {}
	var hover_unit := _player_unit_at_cell(_board_view.hover_cell)
	var selected_unit := _player_unit_at_cell(_board_view.selected_cell)
	for candidate: Variant in [hover_unit, selected_unit]:
		if not (candidate is BattleUnit):
			continue
		var cu := candidate as BattleUnit
		var pv := InfluenceAuras.preview(
			cu, _units, effects_rows, character_rows, BATTLE_BOUNDS)
		if not pv.is_empty():
			return {"preview": pv, "owner_cell": Vector2i(cu.x, cu.y), "dragging": false}
	return {}


func _aura_preview_line(state: Dictionary) -> String:
	var pv: Dictionary = state.get("preview", {})
	var entries: Array = pv.get("entries", [])
	if entries.is_empty():
		return ""
	var labels := PackedStringArray()
	var include_self := false
	var target_label := "友军"
	for e: Dictionary in entries:
		var label := str(e.get("shape_label", ""))
		if label != "" and not labels.has(label):
			labels.append(label)
		if bool(e.get("include_self", false)):
			include_self = true
		if str(e.get("target", "")) == "enemy_shape":
			target_label = "敌方"
	var shape_text := " / ".join(labels)
	var count := (pv.get("targets", []) as Array).size()
	var suffix := "（含自身）" if include_self else ""
	var prefix := "落点预览" if bool(state.get("dragging", false)) else "格位光环"
	return "%s · %s → 覆盖 %d 名%s%s：%s" % [
		prefix, shape_text, count, target_label, suffix, str(pv.get("text", ""))]


## 供右侧信息面板复用的光环说明文本。
func _aura_text_for(u: BattleUnit) -> String:
	if u == null:
		return ""
	var pv := InfluenceAuras.preview(
		u, _units, DataLoader.table("effects"), DataLoader.table("characters"), BATTLE_BOUNDS)
	if pv.is_empty():
		return ""
	var entries: Array = pv.get("entries", [])
	var labels := PackedStringArray()
	for e: Dictionary in entries:
		var label := str(e.get("shape_label", ""))
		if label != "" and not labels.has(label):
			labels.append(label)
	var count := (pv.get("targets", []) as Array).size()
	return "%s（覆盖 %d 名友军）：%s" % [
		" / ".join(labels), count, str(pv.get("text", ""))]


## 布阵高亮：影响格半透明填充 + 来源格/被覆盖目标描边 + 顶部说明条。
func _draw_aura_overlay() -> void:
	var state := _aura_preview_now()
	if state.is_empty():
		return
	var pv: Dictionary = state["preview"]
	var owner_cell: Vector2i = state["owner_cell"]
	var cells: Array = pv.get("cells", [])
	var targets: Array = pv.get("targets", [])
	var target_cells := {}
	for t: BattleUnit in targets:
		var r := t.cell_rect()
		for ty in range(r.position.y, r.end.y):
			for tx in range(r.position.x, r.end.x):
				target_cells[Vector2i(tx, ty)] = true
	for cell: Vector2i in cells:
		var rect := Rect2(ORIGIN + Vector2(cell) * CELL, Vector2(CELL, CELL))
		var hit: bool = target_cells.has(cell)
		draw_rect(rect.grow(-1.0),
			Color(0.96, 0.74, 0.32, 0.22) if hit else Color(0.32, 0.78, 0.92, 0.16), true)
		draw_rect(rect.grow(-1.5),
			Color(1.0, 0.88, 0.50, 0.90) if hit else Color(0.45, 0.88, 1.0, 0.72), false, 1.0)
	var owner_rect := Rect2(ORIGIN + Vector2(owner_cell) * CELL, Vector2(CELL, CELL))
	draw_rect(owner_rect.grow(-1.5), Color(0.55, 1.0, 0.62, 0.95), false, 2.0)
	for t: BattleUnit in targets:
		if t == pv.get("owner", null):
			continue
		var tr := Rect2(ORIGIN + Vector2(t.x, t.y) * CELL, Vector2(t.footprint, t.footprint) * CELL)
		draw_rect(tr.grow(-3.0), Color(1.0, 0.94, 0.60, 0.95), false, 1.0)
	var line := _aura_preview_line(state)
	if line != "":
		var bar := Rect2(ORIGIN.x, ORIGIN.y - 22.0, COLS * CELL, 16.0)
		draw_rect(bar, Color(0.04, 0.06, 0.09, 0.90), true)
		draw_rect(bar, Color(0.38, 0.56, 0.66, 0.90), false, 1.0)
		draw_string(UI_FONT, bar.position + Vector2(6, 11), line,
			HORIZONTAL_ALIGNMENT_LEFT, bar.size.x - 12, 10, Color(0.90, 0.97, 1.0))


func _draw_ui() -> void:
	# 棋盘边界：960 下 1px 原生（显示 2px）
	draw_rect(Rect2(ORIGIN, Vector2(COLS * CELL, ROWS * CELL)), Color(1, 1, 1, 0.16), false, 1.0)

	_panel(TOP_RECT, "TOP HUD")
	var xp_text := "满级" if _run.level >= Economy.LEVEL_MAX else "%d/%d" % [_run.exp, _run.xp_to_next_level()]
	draw_string(UI_FONT, Vector2(20, 44),
		"回合 %d    等级 %d (%s)    人口 %d/%d    保险 %d    金币 %d" % [
			_run.round_num, _run.level, xp_text,
			_board_population(), _run.population_cap(), _run.insurance, _run.gold],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.95, 0.98))
	if _hint_text != "":
		_draw_outlined_text(Vector2(ORIGIN.x, ORIGIN.y - 8), _hint_text, 12, Color(1.0, 0.82, 0.40))

	_draw_synergy_panel()
	_draw_inventory_panel()

	_draw_right_panel()
	_draw_bench()
	_draw_shop()
	if _run.is_settle() or _run.is_game_over():
		_draw_settle_overlay()


func _draw_settle_overlay() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.02, 0.025, 0.03, 0.58), true)
	var rect := Rect2(200, 120, 560, 280)
	draw_rect(rect, Color(0.06, 0.07, 0.09, 0.97), true)
	draw_rect(rect, Color(0.78, 0.64, 0.40, 1.0), false, 1.0)
	var title := "战斗结算"
	if _run.is_game_over():
		title = "本局结束"
	draw_string(UI_FONT, rect.position + Vector2(18, 27), title,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.97, 0.91, 0.78))
	draw_multiline_string(UI_FONT, rect.position + Vector2(18, 58), _result_text,
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 36, 12, -1, Color(0.86, 0.90, 0.94))
	draw_string(UI_FONT, rect.position + Vector2(18, rect.size.y - 16),
		"点击继续" if _run.is_settle() else "点击或按 R 重新开始",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.66, 0.71, 0.76))


func _draw_synergy_panel() -> void:
	# 羁绊区直接叠在场景上，不铺不透明底；文字加近黑描边保证可读。
	_draw_outlined_text(Vector2(20, 94), "羁绊", 16, Color(0.96, 0.93, 0.86))
	_draw_page_arrow(SYNERGY_PAGE_PREV_RECT, true, _synergy_page > 0, false)
	_draw_page_arrow(SYNERGY_PAGE_NEXT_RECT, false, _synergy_page < 1, false)
	_draw_outlined_text(Vector2(153, 93), "%d/2" % (_synergy_page + 1), 9,
		Color(0.9, 0.88, 0.8), 20, HORIZONTAL_ALIGNMENT_CENTER)

	var page_names: Array = SYNERGY_PAGE_NAMES[_synergy_page]
	var page_counts: Array = SYNERGY_PAGE_COUNTS[_synergy_page]
	var marker_colors: Array[Color] = [
		Color(0.83, 0.64, 0.30),
		Color(0.48, 0.67, 0.85),
		Color(0.57, 0.76, 0.48),
		Color(0.76, 0.64, 0.84),
		Color(0.78, 0.54, 0.39),
	]
	for i in page_names.size():
		var row_y := 119.0 + i * 24.0
		var marker := marker_colors[i % marker_colors.size()]
		draw_rect(Rect2(20, row_y - 9, 8, 8), marker.darkened(0.38), true)
		draw_rect(Rect2(22, row_y - 7, 4, 4), marker, true)
		var label := String(page_names[i])
		_draw_outlined_text(Vector2(33, row_y), label, 15, Color(0.95, 0.94, 0.88))
		_draw_outlined_text(Vector2(166, row_y), str(page_counts[i]), 13,
			Color(0.98, 0.80, 0.39), 18, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_outlined_text(
	position: Vector2,
	text: String,
	font_size: int,
	color: Color,
	width: float = -1.0,
	alignment: int = HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	var outline := Color(0.035, 0.03, 0.025, 1.0)
	for ox in range(-1, 2):
		for oy in range(-1, 2):
			if ox == 0 and oy == 0:
				continue
			draw_string(UI_FONT, position + Vector2(ox, oy), text,
				alignment, width, font_size, outline)
	draw_string(UI_FONT, position, text, alignment, width, font_size, color)


func _draw_inventory_panel() -> void:
	# 背包是独立不透明底；格子 32×32 紧贴成阵列。
	var panel_style: StyleBoxTexture = _skin.panel_style if _skin != null else null
	if panel_style != null:
		draw_style_box(panel_style, INVENTORY_RECT)
	else:
		draw_rect(INVENTORY_RECT, Color(0.085, 0.068, 0.052, 1.0), true)
		draw_rect(INVENTORY_RECT, Color(0.52, 0.42, 0.30, 1.0), false, 1.0)
	_draw_tab(INVENTORY_ITEM_TAB_RECT, "道具", _inventory_tab == 0)
	_draw_tab(INVENTORY_EQUIP_TAB_RECT, "装备", _inventory_tab == 1)

	var item_count := _inventory_item_count()
	var slot_style: StyleBoxTexture = _skin.slot_style if _skin != null else null
	for i in INVENTORY_COLUMNS * INVENTORY_ROWS:
		var col := i % INVENTORY_COLUMNS
		var row := i / INVENTORY_COLUMNS
		var cell := Rect2(
			INVENTORY_GRID_ORIGIN + Vector2(col, row) * INVENTORY_CELL_SIZE,
			Vector2(INVENTORY_CELL_SIZE, INVENTORY_CELL_SIZE)
		)
		var occupied := i < item_count
		if slot_style != null:
			draw_style_box(slot_style, cell)
		else:
			var fill := Color(0.17, 0.14, 0.11, 1.0) if occupied else Color(0.105, 0.09, 0.075, 1.0)
			draw_rect(cell, fill, true)
			var edge := Color(0.36, 0.31, 0.24, 1.0) if occupied else Color(0.24, 0.21, 0.18, 1.0)
			draw_rect(cell, edge, false, 1.0)
		if occupied:
			_draw_inventory_icon(cell, (i + _inventory_page * 3 + _inventory_tab * 4) % 8)
			if _inventory_tab == 0 and i % 9 == 0:
				draw_string(UI_FONT, cell.position + Vector2(24, 30), "2",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.91, 0.66))
		if i == 0 and occupied:
			draw_rect(cell.grow(-1), Color(0.94, 0.72, 0.32), false, 1.0)

	_draw_page_arrow(INVENTORY_PAGE_PREV_RECT, true, _inventory_page > 0, true)
	_draw_page_arrow(INVENTORY_PAGE_NEXT_RECT, false, _inventory_page < 2, true)
	draw_string(UI_FONT, Vector2(78, 506), "%d / 3" % (_inventory_page + 1),
		HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(0.9, 0.87, 0.8))


func _draw_tab(rect: Rect2, label: String, active: bool) -> void:
	var style: StyleBoxTexture = null
	if _skin != null:
		style = _skin.tab_active_style if active else _skin.tab_style
	if style != null:
		draw_style_box(style, rect)
	else:
		var fill := Color(0.30, 0.23, 0.15, 1.0) if active else Color(0.09, 0.10, 0.11, 1.0)
		var edge := Color(0.88, 0.68, 0.33, 1.0) if active else Color(0.32, 0.34, 0.35, 1.0)
		draw_rect(rect, fill, true)
		draw_rect(rect, edge, false, 1.0)
	draw_string(UI_FONT, rect.position + Vector2(0, 15), label,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 10,
		Color(0.97, 0.92, 0.82) if active else Color(0.68, 0.69, 0.68))


func _draw_page_arrow(rect: Rect2, points_left: bool, enabled: bool, button_bg: bool) -> void:
	if button_bg:
		var button_style: StyleBoxTexture = _skin.tab_style if _skin != null else null
		if button_style != null:
			draw_style_box(button_style, rect)
		else:
			draw_rect(rect, Color(0.09, 0.10, 0.11, 1.0), true)
			draw_rect(rect, Color(0.36, 0.34, 0.30, 1.0), false, 1.0)
	var arrow_tex: Texture2D = null
	if _skin != null:
		arrow_tex = _skin.arrow_left if points_left else _skin.arrow_right
	var color := Color(1, 1, 1, 1) if enabled else Color(0.42, 0.42, 0.42, 1)
	if arrow_tex != null:
		draw_texture_rect(arrow_tex, rect.grow(-2.0), false, color)
		return
	color = Color(0.91, 0.82, 0.62) if enabled else Color(0.38, 0.39, 0.39)
	var cx := rect.position.x + rect.size.x * 0.5
	var cy := rect.position.y + rect.size.y * 0.5
	var points := PackedVector2Array()
	if points_left:
		points = PackedVector2Array([
			Vector2(cx + 2, cy - 4),
			Vector2(cx - 2, cy),
			Vector2(cx + 2, cy + 4),
		])
	else:
		points = PackedVector2Array([
			Vector2(cx - 2, cy - 4),
			Vector2(cx + 2, cy),
			Vector2(cx - 2, cy + 4),
		])
	draw_colored_polygon(points, color)


func _inventory_item_count() -> int:
	if _inventory_tab == 0:
		match _inventory_page:
			0:
				return 19
			1:
				return 12
			_:
				return 6
	match _inventory_page:
		0:
			return 14
		1:
			return 8
		_:
			return 4


func _draw_inventory_icon(cell: Rect2, icon_type: int) -> void:
	# Keep the icon art at 24px, centered in a larger 32px inventory slot.
	var x := cell.position.x + (cell.size.x - 24.0) * 0.5
	var y := cell.position.y + (cell.size.y - 24.0) * 0.5
	if _skin != null and _skin.item_icon_atlas != null:
		draw_texture_rect_region(_skin.item_icon_atlas, Rect2(x, y, 24, 24),
			Rect2(icon_type * 24, 0, 24, 24))
		return
	match icon_type:
		0: # 短剑
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + 14, y + 3), Vector2(x + 18, y + 7),
				Vector2(x + 10, y + 16), Vector2(x + 7, y + 13),
			]), Color(0.78, 0.84, 0.88))
			draw_rect(Rect2(x + 5, y + 13, 9, 2), Color(0.91, 0.68, 0.31), true)
			draw_rect(Rect2(x + 9, y + 15, 3, 5), Color(0.48, 0.27, 0.16), true)
		1: # 护盾
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + 5, y + 4), Vector2(x + 19, y + 4),
				Vector2(x + 18, y + 14), Vector2(x + 12, y + 20),
				Vector2(x + 6, y + 14),
			]), Color(0.50, 0.65, 0.72))
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + 10, y + 6), Vector2(x + 14, y + 6),
				Vector2(x + 14, y + 15), Vector2(x + 12, y + 17),
				Vector2(x + 10, y + 15),
			]), Color(0.88, 0.68, 0.32))
		2: # 药水
			draw_rect(Rect2(x + 9, y + 3, 6, 3), Color(0.83, 0.72, 0.47), true)
			draw_rect(Rect2(x + 10, y + 6, 4, 3), Color(0.70, 0.31, 0.25), true)
			draw_rect(Rect2(x + 7, y + 9, 10, 10), Color(0.64, 0.20, 0.19), true)
			draw_rect(Rect2(x + 8, y + 10, 3, 6), Color(0.92, 0.48, 0.34), true)
			draw_rect(Rect2(x + 8, y + 19, 8, 2), Color(0.40, 0.19, 0.16), true)
		3: # 戒指
			draw_rect(Rect2(x + 6, y + 8, 12, 10), Color(0.82, 0.65, 0.32), false, 2.0)
			draw_rect(Rect2(x + 10, y + 11, 4, 4), Color(0.12, 0.14, 0.15), true)
			draw_rect(Rect2(x + 10, y + 4, 4, 4), Color(0.49, 0.77, 0.84), true)
		4: # 卷轴
			draw_rect(Rect2(x + 6, y + 5, 12, 14), Color(0.70, 0.54, 0.32), true)
			draw_rect(Rect2(x + 8, y + 7, 8, 10), Color(0.86, 0.76, 0.56), true)
			draw_rect(Rect2(x + 9, y + 9, 6, 1), Color(0.44, 0.34, 0.24), true)
			draw_rect(Rect2(x + 9, y + 12, 5, 1), Color(0.44, 0.34, 0.24), true)
			draw_rect(Rect2(x + 9, y + 15, 6, 1), Color(0.44, 0.34, 0.24), true)
		5: # 水晶
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + 12, y + 3), Vector2(x + 18, y + 9),
				Vector2(x + 15, y + 18), Vector2(x + 9, y + 18),
				Vector2(x + 6, y + 9),
			]), Color(0.40, 0.69, 0.81))
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + 12, y + 4), Vector2(x + 12, y + 16),
				Vector2(x + 8, y + 9),
			]), Color(0.77, 0.91, 0.92))
			draw_rect(Rect2(x + 9, y + 19, 7, 2), Color(0.36, 0.45, 0.54), true)
		6: # 齿轮
			draw_rect(Rect2(x + 9, y + 3, 6, 18), Color(0.70, 0.55, 0.35), true)
			draw_rect(Rect2(x + 3, y + 9, 18, 6), Color(0.70, 0.55, 0.35), true)
			draw_rect(Rect2(x + 6, y + 6, 12, 12), Color(0.80, 0.67, 0.46), true)
			draw_rect(Rect2(x + 10, y + 10, 4, 4), Color(0.16, 0.17, 0.17), true)
		_: # 护符
			draw_rect(Rect2(x + 10, y + 3, 4, 3), Color(0.89, 0.73, 0.39), true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x + 12, y + 6), Vector2(x + 18, y + 12),
				Vector2(x + 12, y + 20), Vector2(x + 6, y + 12),
			]), Color(0.62, 0.46, 0.73))
			draw_rect(Rect2(x + 11, y + 10, 3, 5), Color(0.90, 0.78, 0.49), true)


# ---------------------------------------------------------------------------
# 输入：左栏页签/翻页、右栏页签 + 右键单位信息
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# 快捷键：R 重开（出局后）；E 出售鼠标下的我方单位（仅准备阶段）。
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_R and _run.is_game_over():
				_restart_run()
			elif key.keycode == KEY_E and _run.is_prepare():
				if _drag.is_pressed():
					_cancel_drag()
				_sell_at(get_viewport().get_mouse_position())
		return
	# 拖动跟随：超过阈值才真正进入拖拽，避免点击被误判。
	if event is InputEventMouseMotion:
		if _drag.is_pressed():
			_update_press((event as InputEventMouseMotion).position)
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	# 结算遮罩：左键继续/重开。
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed \
			and (_run.is_settle() or _run.is_game_over()):
		_continue_after_settle()
		return
	# 拖动中右键 = 取消，角色回原位。
	if _drag.is_pressed() and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		_cancel_drag()
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		_on_left_release(mb.position)
		return
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if _info_panel != null and _info_panel.visible and not _info_panel.get_global_rect().has_point(mb.position):
			_close_info()
		# 商店卡 / 备战席单位 / 棋盘单位：按下先记 pending，抬起时再分点击或拖拽。
		if _on_left_press(mb.position):
			return
		if SYNERGY_PAGE_PREV_RECT.has_point(mb.position):
			_synergy_page = maxi(0, _synergy_page - 1)
			queue_redraw()
			return
		if SYNERGY_PAGE_NEXT_RECT.has_point(mb.position):
			_synergy_page = mini(1, _synergy_page + 1)
			queue_redraw()
			return
		if INVENTORY_ITEM_TAB_RECT.has_point(mb.position):
			_inventory_tab = 0
			_inventory_page = 0
			queue_redraw()
			return
		if INVENTORY_EQUIP_TAB_RECT.has_point(mb.position):
			_inventory_tab = 1
			_inventory_page = 0
			queue_redraw()
			return
		if INVENTORY_PAGE_PREV_RECT.has_point(mb.position):
			_inventory_page = maxi(0, _inventory_page - 1)
			queue_redraw()
			return
		if INVENTORY_PAGE_NEXT_RECT.has_point(mb.position):
			_inventory_page = mini(2, _inventory_page + 1)
			queue_redraw()
			return
		if SHOP_START_BTN.has_point(mb.position):
			if _run.is_prepare():
				_on_start_battle()
			return
		if _run.is_prepare() and SHOP_XP_BTN.has_point(mb.position):
			_buy_xp()
			return
		if _run.is_prepare() and SHOP_REFRESH_BTN.has_point(mb.position):
			_reroll_shop()
			return
		if _run.is_prepare() and SHOP_LOCK_BTN.has_point(mb.position):
			_run.shop_locked = not _run.shop_locked
			queue_redraw()
			return
		if RP_TAB_INFO.has_point(mb.position):
			_right_tab = 0
			queue_redraw()
			return
		if RP_TAB_DMG.has_point(mb.position):
			_right_tab = 1
			queue_redraw()
			return
		if _right_tab == 1 and DMG_TAB_TEAM.has_point(mb.position):
			_damage_tab = 0
			queue_redraw()
			return
		if _right_tab == 1 and DMG_TAB_ENEMY.has_point(mb.position):
			_damage_tab = 1
			queue_redraw()
			return
		if _right_tab == 1:
			for row in _damage_row_layout():
				var rr: Rect2 = row["rect"]
				if rr.has_point(mb.position):
					_open_info(row["unit"] as BattleUnit)
					return
		if _info_panel != null and _info_panel.visible and not _info_panel.get_global_rect().has_point(mb.position):
			_close_info()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if _info_panel != null and _info_panel.visible:
			_close_info()
			return
		var u := _unit_at_screen(mb.position)
		if u == null:
			u = _bench_unit_at_screen(mb.position)
		if u != null:
			_open_info(u)


## 右键命中：优先命中「视觉身体」，移动插值到两格之间也能选中；兜底才用逻辑格子。
func _unit_at_screen(pos: Vector2) -> BattleUnit:
	var best: BattleUnit = null
	var best_d := INF
	for i in _units.size():
		var u: BattleUnit = _units[i]
		if not u.is_alive():
			continue
		var foot := _view_foot(i)
		var w := CELL * 0.62 * u.footprint
		var h := CELL * 0.82 * u.footprint
		var body := Rect2(foot.x - w * 0.5, foot.y - h, w, h).grow(1.0)
		if body.has_point(pos):
			var d := pos.distance_squared_to(body.get_center())
			if d < best_d:
				best_d = d
				best = u
	if best != null:
		return best
	return _unit_at_cell(pos)


## 逻辑格子兜底（Boss 2×2 的 cell_rect 一并覆盖）。
func _unit_at_cell(pos: Vector2) -> BattleUnit:
	var local := pos - ORIGIN
	if local.x < 0.0 or local.y < 0.0:
		return null
	var cell := Vector2i(int(local.x / CELL), int(local.y / CELL))
	for u: BattleUnit in _units:
		if u.is_alive() and u.cell_rect().has_point(cell):
			return u
	return null


## 备战席单位的右键信息：返回槽内 BattleUnit。
func _bench_unit_at_screen(pos: Vector2) -> BattleUnit:
	var slot := _bench_slot_at(pos)
	if slot < 0:
		return null
	var entry: Variant = _run.bench_at(slot)
	if entry == null or not (entry is Dictionary):
		return null
	return entry.get("unit", null) as BattleUnit


## 当前视觉脚底（跟着 Sprite/AnimatedSprite 的插值位置走）。
func _view_foot(i: int) -> Vector2:
	if i < 0 or i >= _views.size():
		return Vector2.ZERO
	if i < _units.size():
		var run: AnimatedSprite2D = _run_views.get(_units[i], null)
		if run != null and is_instance_valid(run) and run.visible:
			return _unit_draw_foot(_units[i])
	var v: Node2D = _views[i]
	if v is AnimatedSprite2D:
		var a := v as AnimatedSprite2D
		var used: Rect2i = _anim_anchor.get(a, Rect2i())
		return a.position + Vector2(
			(used.position.x + used.size.x * 0.5) * a.scale.x,
			(used.position.y + used.size.y) * a.scale.y)
	if v is Sprite2D:
		var sp := v as Sprite2D
		if sp.texture == null:
			return sp.position
		var cr := _content_rect(sp.texture)
		var ts := sp.texture.get_size()
		if sp.centered:
			var cx := cr.position.x + cr.size.x * 0.5
			if sp.flip_h:
				cx = ts.x - cx
			var top_left := sp.position - Vector2(ts.x * sp.scale.x, ts.y * sp.scale.y) * 0.5
			return Vector2(
				top_left.x + cx * sp.scale.x,
				top_left.y + (cr.position.y + cr.size.y) * sp.scale.y)
		return sp.position + Vector2(
			(cr.position.x + cr.size.x * 0.5) * sp.scale.x,
			(cr.position.y + cr.size.y) * sp.scale.y)
	if v is UnitView:
		return v.position
	return v.position


# ---------------------------------------------------------------------------
# 右侧面板：信息（默认）/ 伤害
# ---------------------------------------------------------------------------

## 伤害列表布局：排序 + 行矩形（绘制和点击共用，不依赖 _draw 时机）。
func _damage_row_layout() -> Array[Dictionary]:
	var side := 0 if _damage_tab == 0 else 1
	var list: Array[BattleUnit] = []
	for u: BattleUnit in _units:
		if u.side == side:
			list.append(u)
	list.sort_custom(func(a, b):
		return a.damage_dealt > b.damage_dealt)
	var out: Array[Dictionary] = []
	var y := 164.0
	for u: BattleUnit in list:
		if y > RIGHT_RECT.end.y - 24.0:
			break
		out.append({
			"unit": u,
			"y": y,
			"rect": Rect2(RIGHT_RECT.position.x + 4, y - 2, RIGHT_RECT.size.x - 8, 24),
		})
		y += 26.0
	return out


func _draw_right_panel() -> void:
	_panel(RIGHT_RECT, "", Color(0.03, 0.045, 0.06, 0.94))
	_draw_tab(RP_TAB_INFO, "信息", _right_tab == 0)
	_draw_tab(RP_TAB_DMG, "伤害", _right_tab == 1)
	if _right_tab == 1:
		_draw_right_damage()
	else:
		_draw_right_info()


## 信息面板显示谁：信息弹窗单位 > 棋盘悬停单位 > 选中单位 > 第一个玩家单位。
func _stat_unit() -> BattleUnit:
	if _info_unit != null and _info_unit.is_alive():
		return _info_unit
	var hv := _board_view.hover_cell
	if hv.x >= 0 and hv.y >= 0:
		for u: BattleUnit in _units:
			if u.is_alive() and u.cell_rect().has_point(hv):
				return u
	var sel := _board_view.selected_cell
	if sel.x >= 0 and sel.y >= 0:
		for u: BattleUnit in _units:
			if u.is_alive() and u.cell_rect().has_point(sel):
				return u
	for u: BattleUnit in _units:
		if u.is_alive() and u.side == 0:
			return u
	for u: BattleUnit in _units:
		if u.is_alive():
			return u
	return null


func _draw_right_info() -> void:
	var x0 := RIGHT_RECT.position.x + 10.0
	var w := RIGHT_RECT.size.x - 26.0
	var u := _stat_unit()
	if u == null:
		draw_string(UI_FONT, Vector2(x0, 140), "无单位",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.58, 0.64, 0.70))
		return

	_draw_outlined_text(Vector2(x0, 136), _display_name(u), 15, Color(0.96, 0.92, 0.84))

	var frac := clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
	var bar := Rect2(x0, 146, w, 6)
	draw_rect(bar, Color(0.10, 0.10, 0.12, 1.0), true)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)),
		Color(0.46, 0.80, 0.44), true)
	draw_rect(bar, Color(0.32, 0.34, 0.36, 1.0), false, 1.0)
	draw_string(UI_FONT, Vector2(x0, 168), "生命 %d / %d" % [u.hp, u.max_hp],
		HORIZONTAL_ALIGNMENT_LEFT, w, 10, Color(0.82, 0.86, 0.90))

	var rows := [
		["攻击", str(u.atk)],
		["护甲", str(u.defense)],
		["攻速", "%.1f" % (10.0 / maxf(0.1, u.atk_speed))],
		["射程", str(u.attack_range)],
		["星级", "%d ★" % u.star],
	]
	var y := 196.0
	for row in rows:
		draw_string(UI_FONT, Vector2(x0, y), String(row[0]),
			HORIZONTAL_ALIGNMENT_LEFT, w - 44, 12, Color(0.76, 0.81, 0.86))
		draw_string(UI_FONT, Vector2(x0, y), String(row[1]),
			HORIZONTAL_ALIGNMENT_RIGHT, w, 12, Color(0.97, 0.85, 0.55))
		y += 24.0

	var aura_text := _aura_text_for(u)
	if aura_text != "":
		draw_string(UI_FONT, Vector2(x0, 322), "格位光环",
			HORIZONTAL_ALIGNMENT_LEFT, w, 10, Color(0.52, 0.88, 0.96))
		draw_multiline_string(UI_FONT, Vector2(x0, 338), aura_text,
			HORIZONTAL_ALIGNMENT_LEFT, w, 9, 3, Color(0.80, 0.88, 0.92))

	draw_string(UI_FONT, Vector2(x0, RIGHT_RECT.end.y - 14), "右键单位查看详情",
		HORIZONTAL_ALIGNMENT_LEFT, w, 9, Color(0.52, 0.57, 0.62))


func _draw_right_damage() -> void:
	_draw_tab(DMG_TAB_TEAM, "我方", _damage_tab == 0)
	_draw_tab(DMG_TAB_ENEMY, "怪物", _damage_tab == 1)

	var layout := _damage_row_layout()
	var total := 0
	var maxd := 1
	for row in layout:
		var u: BattleUnit = row["unit"]
		total += u.damage_dealt
		maxd = maxi(maxd, u.damage_dealt)
	var secs := 1.0
	if sim != null:
		secs = maxf(0.1, float(sim.tick) * TICK_SECONDS)
	draw_string(UI_FONT, Vector2(RIGHT_RECT.position.x + 8, 152),
		"总伤害 %d   DPS %.1f" % [total, float(total) / secs],
		HORIZONTAL_ALIGNMENT_LEFT, RIGHT_RECT.size.x - 16, 10, Color(0.78, 0.85, 0.92))

	if layout.is_empty():
		draw_string(UI_FONT, Vector2(RIGHT_RECT.position.x + 8, 188), "暂无数据",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.58, 0.64, 0.70))
		return

	var bar_w := RIGHT_RECT.size.x - 16.0
	for row in layout:
		var u: BattleUnit = row["unit"]
		var y: float = row["y"]
		var col := Color(0.90, 0.93, 0.97) if u.is_alive() else Color(0.55, 0.60, 0.66)
		draw_string(UI_FONT, Vector2(RIGHT_RECT.position.x + 8, y + 12), _display_name(u),
			HORIZONTAL_ALIGNMENT_LEFT, 100, 11, col)
		draw_string(UI_FONT, Vector2(RIGHT_RECT.position.x + 8, y + 12), str(u.damage_dealt),
			HORIZONTAL_ALIGNMENT_RIGHT, bar_w, 11, col)
		draw_rect(Rect2(RIGHT_RECT.position.x + 8, y + 16, bar_w, 3),
			Color(0.12, 0.15, 0.19), true)
		var frac := clampf(float(u.damage_dealt) / float(maxd), 0.0, 1.0)
		if frac > 0.0:
			draw_rect(Rect2(RIGHT_RECT.position.x + 8, y + 16, bar_w * frac, 3),
				Color(0.42, 0.72, 0.86), true)


# ---------------------------------------------------------------------------
# 单位信息弹窗（右键）
# ---------------------------------------------------------------------------

func _build_info_ui() -> void:
	_info_layer = CanvasLayer.new()
	_info_layer.layer = 20
	add_child(_info_layer)

	_info_panel = Panel.new()
	_info_panel.visible = false
	_info_panel.size = INFO_SIZE
	_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.05, 0.08, 0.97)
	sb.border_color = Color(0.42, 0.52, 0.62, 1.0)
	sb.set_border_width_all(2)
	_info_panel.add_theme_stylebox_override("panel", sb)
	_info_layer.add_child(_info_panel)

	_info_portrait = TextureRect.new()
	_info_portrait.position = Vector2(12, 12)
	_info_portrait.size = Vector2(128, 128)
	_info_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_info_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_info_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_info_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_panel.add_child(_info_portrait)

	_info_name = _mk_info_label(Vector2(152, 10), Vector2(156, 26), 16, Color(0.96, 0.97, 1.0))
	_info_meta = _mk_info_label(Vector2(152, 38), Vector2(156, 18), 10, Color(0.68, 0.76, 0.84))
	_info_stats = _mk_info_label(Vector2(152, 60), Vector2(156, 92), 11, Color(0.86, 0.90, 0.95))
	_info_damage = _mk_info_label(Vector2(12, 148), Vector2(296, 18), 11, Color(0.92, 0.82, 0.48))
	_info_skill = _mk_info_label(Vector2(12, 172), Vector2(296, 56), 10, Color(0.72, 0.82, 0.92))
	_info_skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var close := Button.new()
	close.text = "×"
	close.position = Vector2(INFO_SIZE.x - 28, 6)
	close.size = Vector2(20, 20)
	close.focus_mode = Control.FOCUS_NONE
	close.mouse_filter = Control.MOUSE_FILTER_STOP
	close.pressed.connect(_close_info)
	_info_panel.add_child(close)


func _mk_info_label(pos: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_override("font", UI_FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_panel.add_child(l)
	return l


func _open_info(u: BattleUnit) -> void:
	_info_unit = u
	_info_panel.visible = true
	_info_portrait.texture = _unit_texture(u)
	var p := get_viewport().get_mouse_position()
	if p == Vector2.ZERO:
		p = Vector2(320, 90)
	p.x = clampf(p.x + 14.0, 8.0, 960.0 - INFO_SIZE.x - 8.0)
	p.y = clampf(p.y + 14.0, 8.0, 540.0 - INFO_SIZE.y - 8.0)
	_info_panel.position = p
	_refresh_info()


func _close_info() -> void:
	_info_unit = null
	if _info_panel != null:
		_info_panel.visible = false


func _refresh_info() -> void:
	var u := _info_unit
	if u == null or _info_panel == null or not _info_panel.visible:
		return
	_info_portrait.texture = _unit_texture(u)
	_info_name.text = _display_name(u)
	_info_meta.text = "%s · %d★ · %s" % [_side_text(u), u.star, u.id]
	var per_sec := 1.0 / maxf(0.01, u.atk_speed * TICK_SECONDS)
	_info_stats.text = "HP %d / %d\n攻击 %d\n护甲 %d\n射程 %d\n攻速 %.2f 次/秒" % [
		u.hp, u.max_hp, u.atk, u.defense, u.attack_range, per_sec]
	_info_damage.text = "本场伤害：造成 %d    承受 %d" % [u.damage_dealt, u.damage_taken]
	var skill := u.skill_id if u.skill_id != "" else "—"
	var desc := "技能数据未接入（空模板）"
	if u.skill_id != "":
		var row := DataLoader.get_skill(u.skill_id)
		if not row.is_empty():
			var nm := str(row.get("name_zh", ""))
			if nm != "":
				skill = "%s（%s）" % [nm, u.skill_id]
			var d := str(row.get("desc_zh", ""))
			if d != "":
				desc = d
	_info_skill.text = "技能：%s\n%s" % [skill, desc]


func _side_text(u: BattleUnit) -> String:
	return "我方" if u.side == 0 else "敌方"


func _display_name(u: BattleUnit) -> String:
	var row: Dictionary = DataLoader.get_character(u.id) if u.side == 0 else DataLoader.get_monster(u.id)
	var n := ""
	if not row.is_empty():
		n = str(row.get("name_zh", ""))
	if n == "":
		n = str(UNIT_NAMES.get(u.id, ""))
	if n == "" and u.side == 1:
		n = _boss_name(u.id)
	if n == "":
		n = u.id
	return n


## 从当前视图取立绘：Sprite2D / AnimatedSprite2D / UnitView 都兼容。
func _unit_texture(u: BattleUnit) -> Texture2D:
	var i := _units.find(u)
	if i < 0 or i >= _views.size():
		var card: Dictionary = _card_by_id.get(u.id, {})
		return _shop_textures.get(String(card.get("tex", "")), null)
	var v: Node2D = _views[i]
	if v is Sprite2D:
		return (v as Sprite2D).texture
	if v is AnimatedSprite2D:
		var a := v as AnimatedSprite2D
		if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
			return a.sprite_frames.get_frame_texture(a.animation, 0)
	if v is UnitView:
		for c in v.find_children("*", "Sprite2D", true, false):
			var t := (c as Sprite2D).texture
			if t != null:
				return t
		for c in v.find_children("*", "AnimatedSprite2D", true, false):
			var a2 := c as AnimatedSprite2D
			if a2.sprite_frames != null and a2.sprite_frames.has_animation(a2.animation):
				return a2.sprite_frames.get_frame_texture(a2.animation, 0)
	return null
