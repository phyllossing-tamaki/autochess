# -*- coding: utf-8 -*-
## 960×540 原生战斗切片：64 格 / 5 单位 / 180 UI 栏 / 1px 原生线条。
## 背景与 UI/棋盘都在 960 原生坐标；外部用 2× NEAREST 显示到 1920。
extends Node2D

signal exit_to_menu

const CELL := 64.0
const COLS := 8
const ROWS := 4
const BATTLE_BOUNDS := Rect2i(0, 0, COLS, ROWS)
const ORIGIN := Vector2(224.0, 121.0)
const SHADOW_SIZE := Vector2(36, 12)
const UI_FONT := preload("res://assets/fonts/fusion_pixel_12_zh_hans.woff2")
const SHADOW_SHADER := preload("res://assets/shaders/unit_shadow.gdshader")
const UNIT_SHADER := preload("res://assets/shaders/unit_lit.gdshader")
## 每 1px 身高在地面的影子位移，与舞台太阳方向一致。
const SUN_DAY := Vector2(0.55, -0.16)
const SUN_DUSK := Vector2(0.80, -0.22)
const SHADOW_COLOR := Color(0.10, 0.08, 0.17, 0.42)
const GRID_COLOR := Color(0.33, 0.65, 0.76, 0.26)
const DANGER_COLOR := Color("e2402f")
const DANGER_BURST_COLOR := Color(1.0, 0.72, 0.42, 0.62)
const TICK_SECONDS := 0.1
## 刺客跳到后排时最高离地多少像素。
const JUMP_HEIGHT := 72.0
## 结算前后这么久内的连点不算“点击继续”。
const SETTLE_CLICK_GUARD_MS := 600
## v0.4：所有角色格位光环先停用（代码/数据保留，光环测试仍可单独跑）
const AURAS_ENABLED := false

## 怪物暂不降采样：使用原始 128/256 资产（尺寸会明显大于 64 格，后续再做 Boss 占位/缩放）
const MON_DRAGON := "res://assets/sprites/units/monster_stone_dragon.png"
const MON_HYDRA := "res://assets/sprites/units/monster_hydra.png"
const MON_GOLEM := "res://assets/sprites/units/monster_golem.png"

const ANIM_KNIGHT := "res://assets/sprites/units/anim/knight_idle/frames"
const ANIM_RANGER := "res://assets/sprites/units/anim/ranger_attack/frames"
const ANIM_MAGE := "res://assets/sprites/units/anim/mage_cast/frames"
## 跑动循环（10 帧 @30fps = 0.33s，与 3 tick/格 = 0.3s 基本对齐）。
const ANIM_RUN_KNIGHT := "res://assets/sprites/units/anim/knight_run/frames"
const ANIM_FPS := 16.0
const RUN_FPS := 30.0
const CHAR_64 := "res://assets/sprites/units/units64/%s.png"
const BOSS_ART := "res://assets/sprites/units/%s.png"
const BOSS_NAMES := {
	"MON_001": "石龙",
	"MON_002": "九头蛇",
	"MON_003": "石魔像",
}
const TOP_RECT := Rect2(388, 6, 184, 26)
const RIGHT_RECT := Rect2(806, 8, 148, 280)
const BENCH_RECT := Rect2(192, 384, 576, 58)
const BENCH_SLOTS := RunState.BENCH_SLOTS
const BENCH_SLOT_SIZE := Vector2(64, 64)
## 拖动落点提示状态：不可放（红）/ 可放（绿）/ 可交换（金）。
const DROP_STATE_BLOCKED := 0
const DROP_STATE_PLACE := 1
const DROP_STATE_SWAP := 2
const SHOP_RECT := Rect2(224, 442, 512, 98)
## 商店面板最上面一行：等级、经验、人口、金币；悬停等级那段看概率。
const SHOP_INFO_RECT := Rect2(231, 445, 498, 13)
const SHOP_LEVEL_RECT := Rect2(224, 442, 234, 17)
const SHOP_XP_BTN := Rect2(231, 460, 78, 36)
const SHOP_REFRESH_BTN := Rect2(231, 500, 78, 36)
const SHOP_LOCK_BTN := Rect2(655, 460, 74, 22)
const SHOP_START_BTN := Rect2(655, 486, 74, 50)
const SHOP_CARD_ORIGIN := Vector2(315, 459)
const SHOP_CARD_SIZE := Vector2(64, 78)
const SHOP_CARD_GAP := 4.0
## 商店卡池：购买后按 id 生成单位（数据表未填数值时用这里的演示 stats）。
## 定版价格（2026-12-10 面板）：普通 10 / 优秀 20 / 卓越 30 / 英雄 50 / 传说 100 / 神话 200。
## 射程按角色定位：近战 1 / 短程 2 / 远程 3 / 超远程 4~5，不按稀有度。
const SHOP_POOL := [
	{"id": "CH_001", "tex": "knight", "name": "骑士", "rarity": "普通", "cost": 10, "syn": "守卫 / 人族",
		"stats": {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0}},
	{"id": "CH_002", "tex": "ranger", "name": "游侠", "rarity": "普通", "cost": 10, "syn": "游侠 / 精灵",
		"stats": {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0}},
	{"id": "CH_003", "tex": "mage", "name": "法师", "rarity": "卓越", "cost": 30, "syn": "法师 / 人族",
		"stats": {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"}},
	{"id": "CH_004", "tex": "rogue", "name": "盗贼", "rarity": "普通", "cost": 10, "syn": "刺客 / 兽人",
		"stats": {"hp": 90, "atk": 18, "def": 3, "atk_speed": 8, "range": 1, "mana": 0}},
	{"id": "CH_005", "tex": "warrior", "name": "矮人勇士", "rarity": "卓越", "cost": 30, "syn": "重甲 / 矮人",
		"stats": {"hp": 150, "atk": 16, "def": 8, "atk_speed": 12, "range": 1, "mana": 0, "skill_id": "SKL_049"}},
	{"id": "CH_006", "tex": "paladin", "name": "圣骑士", "rarity": "英雄", "cost": 50, "syn": "守卫 / 人族",
		"stats": {"hp": 180, "atk": 18, "def": 10, "atk_speed": 10, "range": 1, "mana": 100}},
	{"id": "CH_007", "tex": "priest", "name": "牧师", "rarity": "优秀", "cost": 20, "syn": "辅助 / 人族",
		"stats": {"hp": 85, "atk": 10, "def": 2, "atk_speed": 12, "range": 3, "mana": 100}},
	{"id": "CH_008", "tex": "warlock", "name": "暗精灵咒师", "rarity": "优秀", "cost": 20, "syn": "术士 / 精灵",
		"stats": {"hp": 100, "atk": 22, "def": 3, "atk_speed": 12, "range": 3, "mana": 80, "skill_id": "SKL_019"}},
	{"id": "CH_009", "tex": "goblin", "name": "哥布林", "rarity": "普通", "cost": 10, "syn": "战士 / 兽人",
		"stats": {"hp": 80, "atk": 14, "def": 3, "atk_speed": 9, "range": 1, "mana": 0}},
	{"id": "CH_010", "tex": "skeleton", "name": "骷髅兵", "rarity": "普通", "cost": 10, "syn": "重甲 / 亡灵",
		"stats": {"hp": 85, "atk": 15, "def": 4, "atk_speed": 9, "range": 1, "mana": 0}},
	{"id": "CH_011", "tex": "wolf", "name": "狼", "rarity": "优秀", "cost": 20, "syn": "刺客 / 野兽",
		"stats": {"hp": 95, "atk": 20, "def": 2, "atk_speed": 7, "range": 1, "mana": 0}},
	{"id": "CH_012", "tex": "slime", "name": "史莱姆", "rarity": "普通", "cost": 10, "syn": "守卫 / 亡灵",
		"stats": {"hp": 130, "atk": 10, "def": 6, "atk_speed": 14, "range": 1, "mana": 0}},
	{"id": "CH_042", "tex": "ranger", "name": "兽人投掷手", "rarity": "英雄", "cost": 50, "syn": "游侠 / 兽人",
		"stats": {"hp": 140, "atk": 22, "def": 6, "atk_speed": 10, "range": 3, "mana": 80, "skill_id": "SKL_028"}},
	{"id": "CH_043", "tex": "warrior", "name": "战争酋长", "rarity": "传说", "cost": 100, "syn": "战士 / 兽人",
		"stats": {"hp": 165, "atk": 21, "def": 8, "atk_speed": 10, "range": 1, "mana": 120, "skill_id": "SKL_029"}},
	{"id": "CH_044", "tex": "warrior", "name": "野猪", "rarity": "优秀", "cost": 20, "syn": "重甲 / 野兽",
		"stats": {"hp": 130, "atk": 14, "def": 7, "atk_speed": 10, "range": 1, "mana": 0, "skill_id": "SKL_032"}},
	{"id": "CH_045", "tex": "rogue", "name": "梦魇", "rarity": "传说", "cost": 100, "syn": "刺客 / 恶魔",
		"stats": {"hp": 160, "atk": 25, "def": 7, "atk_speed": 10, "range": 1, "mana": 60, "skill_id": "SKL_036"}},
	{"id": "CH_046", "tex": "rogue", "name": "掘地矮人", "rarity": "普通", "cost": 10, "syn": "刺客 / 矮人",
		"stats": {"hp": 90, "atk": 16, "def": 4, "atk_speed": 8, "range": 1, "mana": 0, "skill_id": "SKL_030"}},
	{"id": "CH_047", "tex": "mage", "name": "符文学徒", "rarity": "普通", "cost": 10, "syn": "法师 / 矮人",
		"stats": {"hp": 90, "atk": 12, "def": 3, "atk_speed": 10, "range": 3, "mana": 60, "skill_id": "SKL_037"}},
	{"id": "CH_048", "tex": "mage", "name": "剑咏者", "rarity": "卓越", "cost": 30, "syn": "法师 / 精灵",
		"stats": {"hp": 165, "atk": 13, "def": 7, "atk_speed": 10, "range": 1, "mana": 60, "skill_id": "SKL_039"}},
	{"id": "CH_049", "tex": "mage", "name": "奥术宗师", "rarity": "传说", "cost": 100, "syn": "法师 / 人族",
		"stats": {"hp": 150, "atk": 23, "def": 6, "atk_speed": 10, "range": 3, "mana": 80, "skill_id": "SKL_040"}},
	{"id": "CH_050", "tex": "knight", "name": "林地守卫", "rarity": "优秀", "cost": 20, "syn": "守卫 / 精灵",
		"stats": {"hp": 130, "atk": 14, "def": 7, "atk_speed": 10, "range": 1, "mana": 0, "skill_id": "SKL_043"}},
	{"id": "CH_051", "tex": "ranger", "name": "骷髅弓手", "rarity": "优秀", "cost": 20, "syn": "游侠 / 亡灵",
		"stats": {"hp": 90, "atk": 15, "def": 3, "atk_speed": 10, "range": 3, "mana": 0, "skill_id": "SKL_042"}},
	{"id": "CH_052", "tex": "priest", "name": "符文大匠", "rarity": "传说", "cost": 100, "syn": "辅助 / 矮人",
		"stats": {"hp": 140, "atk": 14, "def": 6, "atk_speed": 10, "range": 3, "mana": 80, "skill_id": "SKL_050"}},
]
## 遗物、条款的底色（还没有图标）；条款按“收钱 / 帮打架”分两色。
const RELIC_COLOR := Color("c79bea")
const CLAUSE_GOLD_COLOR := Color("efb545")
const CLAUSE_BATTLE_COLOR := Color("86d3d6")
## 皮肤资源；留空时用本文件里的代码绘制样式。
const DEFAULT_UI_SKIN := "res://assets/ui/battle_ui_skin.tres"
const INVENTORY_RECT := Rect2(6, 318, 130, 216)
const INVENTORY_EQUIP_TAB_RECT := Rect2(12, 324, 58, 20)
const INVENTORY_ITEM_TAB_RECT := Rect2(72, 324, 58, 20)
const INVENTORY_GRID_ORIGIN := Vector2(12, 348)
const INVENTORY_CELL_SIZE := 38.0
const INVENTORY_CELL_GAP := 2.0
const INVENTORY_COLUMNS := 3
const INVENTORY_ROWS := 4
const INVENTORY_PAGE_PREV_RECT := Rect2(12, 510, 26, 18)
const INVENTORY_PAGE_NEXT_RECT := Rect2(104, 510, 26, 18)
## 正式流程没有道具，只留一个横跨整行的“装备”页签。
const INVENTORY_EQUIP_TAB_RECT_FLOW := Rect2(12, 324, 118, 20)
const BAG_FORGE_BTN := Rect2(142, 484, 76, 22)
const BAG_ATLAS_BTN := Rect2(142, 510, 76, 22)

## 亡者行军试玩入口：-- --bd=undead [--foe-scale=2.5]
const UNDEAD_TRIAL_EQUIPS: Array[String] = [
	"EQP_013", "EQP_014", "EQP_015", "EQP_016", "EQP_017", "EQP_018",
	"EQP_037", "EQP_041", "EQP_042",
]
const BASIC_EQUIPS: Array[String] = ["EQP_001", "EQP_002", "EQP_003", "EQP_004", "EQP_005", "EQP_006"]
const WARBAND_TRIAL_EQUIPS: Array[String] = [
	"EQP_007", "EQP_008", "EQP_009", "EQP_010", "EQP_033", "EQP_034", "EQP_035",
]
const TRIAL_IDS: Array[String] = [
	"undead", "oath", "human", "reroll", "curse", "blood", "warband", "warchief", "goblin",
	"hunt", "nightmare", "wolf", "arcane", "overload", "elfmage", "arrow", "musket", "ranger",
	"rune", "bear", "axe", "sweep",
]
## 符文工坊试玩入口：-- --bd=rune|bear|axe|sweep [--foe-scale=...]
## 背包：7 件新装备 + 饮血剑/磨锋剑/疾风护腕/断魂刃 + 每种基础装备 2 件 + 1 个深渊核心。
const RUNE_TRIAL_EQUIPS: Array[String] = [
	"EQP_070", "EQP_071", "EQP_072", "EQP_073", "EQP_074", "EQP_075", "EQP_076",
	"EQP_028", "EQP_068", "EQP_069", "EQP_036",
]
const BLOOD_TRIAL_EQUIPS: Array[String] = [
	"EQP_026", "EQP_027", "EQP_028", "EQP_029",
	"EQP_030", "EQP_031", "EQP_032", "EQP_045",
]
const OATH_TRIAL_EQUIPS: Array[String] = [
	"EQP_019", "EQP_020", "EQP_021", "EQP_022", "EQP_023", "EQP_024", "EQP_025",
	"EQP_038", "EQP_039", "EQP_040", "EQP_043", "EQP_044",
]
const HUNT_TRIAL_EQUIPS: Array[String] = [
	"EQP_011", "EQP_012", "EQP_036", "EQP_046", "EQP_047", "EQP_048", "EQP_049",
	"EQP_050", "EQP_051", "EQP_052", "EQP_053", "EQP_054", "EQP_055",
]
## 奥术超载试玩入口：-- --bd=arcane|overload|elfmage [--foe-scale=2.5]
## 背包：5 件新装备 + 汲魔宝珠 + 鹰眼护符 + 会心法典，外加每种基础装备 2 件与 1 个深渊核心。
const ARCANE_TRIAL_EQUIPS: Array[String] = [
	"EQP_056", "EQP_057", "EQP_058", "EQP_059", "EQP_060", "EQP_061", "EQP_011", "EQP_047",
]
## 箭雨试玩入口：-- --bd=arrow|musket|ranger [--foe-scale=...]
## 背包：8 件新装备 + 处决斧 + 围猎矛 + 祈愿圣杯，外加每种基础装备 2 件与 1 个深渊核心。
const ARROW_TRIAL_EQUIPS: Array[String] = [
	"EQP_062", "EQP_063", "EQP_064", "EQP_065", "EQP_066", "EQP_067", "EQP_068", "EQP_069",
	"EQP_049", "EQP_008", "EQP_024",
]
## 诅咒蔓延：恶魔术士、暗精灵咒师、深渊术士 + 骑士、圣骑士、牧师。
const CURSE_TRIAL_BOARD := [
	{"id": "CH_001", "x": 2, "y": 1, "equips": []},
	{"id": "CH_006", "x": 2, "y": 2, "equips": []},
	{"id": "CH_016", "x": 0, "y": 0, "equips": []},
	{"id": "CH_008", "x": 0, "y": 1, "equips": []},
	{"id": "CH_033", "x": 0, "y": 2, "equips": []},
	{"id": "CH_007", "x": 0, "y": 3, "equips": []},
]
## 血咒合流：恶魔术士、暗精灵咒师、深渊术士、焰狱法师、魔化战士 + 骑士；焰狱法师带血咒契约。
const BLOOD_TRIAL_BOARD := [
	{"id": "CH_041", "x": 2, "y": 1, "equips": []},
	{"id": "CH_001", "x": 2, "y": 2, "equips": []},
	{"id": "CH_016", "x": 0, "y": 0, "equips": []},
	{"id": "CH_008", "x": 0, "y": 1, "equips": []},
	{"id": "CH_033", "x": 0, "y": 2, "equips": []},
	{"id": "CH_032", "x": 0, "y": 3, "equips": ["EQP_030"]},
]
## 不倒巨人：4 守卫（巨熊带守卫转）+ 牧师/主教；圣骑士带巨像之心，巨熊带常青盾。
const OATH_TRIAL_BOARD := [
	{"id": "CH_001", "x": 2, "y": 0, "equips": []},
	{"id": "CH_006", "x": 2, "y": 1, "equips": ["EQP_039"]},
	{"id": "CH_019", "x": 2, "y": 2, "equips": ["EQP_024", "EQP_019"]},
	{"id": "CH_029", "x": 2, "y": 3, "equips": ["EQP_040", "EQP_025"]},
	{"id": "CH_007", "x": 0, "y": 1, "equips": []},
	{"id": "CH_037", "x": 0, "y": 2, "equips": []},
]
## 人族联军：6 名人族（骑士、剑士、圣骑士、牧师、法师、猎手）。
const HUMAN_TRIAL_BOARD := [
	{"id": "CH_001", "x": 2, "y": 0, "equips": []},
	{"id": "CH_039", "x": 2, "y": 1, "equips": []},
	{"id": "CH_006", "x": 2, "y": 2, "equips": []},
	{"id": "CH_007", "x": 0, "y": 1, "equips": []},
	{"id": "CH_003", "x": 0, "y": 2, "equips": []},
	{"id": "CH_040", "x": 0, "y": 3, "equips": []},
]
## 重刷进度：等级 2，场上 2 张 2 星兽人盾卫（同名，各写各自永久生命）。
const REROLL_TRIAL_BOARD := [
	{"id": "CH_019", "x": 2, "y": 1, "star": 2, "equips": []},
	{"id": "CH_019", "x": 2, "y": 2, "star": 2, "equips": []},
]
## 战帮·铺满棋盘（6 兽人，6 人口，140 金）
const WARBAND_TRIAL_BOARD := [
	{"id": "CH_004", "x": 2, "y": 0, "equips": []},
	{"id": "CH_009", "x": 2, "y": 1, "equips": []},
	{"id": "CH_018", "x": 2, "y": 2, "equips": []},
	{"id": "CH_019", "x": 2, "y": 3, "equips": []},
	{"id": "CH_023", "x": 0, "y": 1, "equips": []},
	{"id": "CH_042", "x": 0, "y": 2, "equips": []},
]
## 战帮·酋长冲锋（4 兽人，6 人口，190 金）
const WARCHIEF_TRIAL_BOARD := [
	{"id": "CH_001", "x": 2, "y": 0, "equips": []},
	{"id": "CH_009", "x": 2, "y": 1, "equips": []},
	{"id": "CH_043", "x": 2, "y": 2, "equips": []},
	{"id": "CH_018", "x": 2, "y": 3, "equips": []},
	{"id": "CH_007", "x": 0, "y": 1, "equips": []},
	{"id": "CH_023", "x": 0, "y": 2, "equips": []},
]
## 战帮·哥布林（三星哥布林 + 三星盾卫带战帮大旗，配步兵、萨满、骑士、守陵骷髅）
const GOBLIN_TRIAL_BOARD := [
	{"id": "CH_001", "x": 2, "y": 0, "star": 2, "equips": []},
	{"id": "CH_019", "x": 2, "y": 1, "star": 3, "equips": ["EQP_033"]},
	{"id": "CH_018", "x": 2, "y": 2, "star": 1, "equips": []},
	{"id": "CH_009", "x": 2, "y": 3, "star": 3, "equips": []},
	{"id": "CH_017", "x": 1, "y": 2, "star": 1, "equips": []},
	{"id": "CH_023", "x": 0, "y": 1, "star": 1, "equips": []},
]
const TRIAL_BOARD := [
	["CH_010", 2, 0], ["CH_012", 2, 1], ["CH_017", 2, 2], ["CH_021", 2, 3],
	["CH_027", 0, 1], ["CH_028", 1, 1], ["CH_036", 0, 2],
]
## 狩猎·猎群（4 刺客 + 4 野兽，140 金）：狼、野猪、角鹰、影豹、盗贼、掘地矮人。
const HUNT_TRIAL_BOARD := [
	{"id": "CH_044", "x": 2, "y": 1, "equips": []},
	{"id": "CH_011", "x": 1, "y": 0, "equips": []},
	{"id": "CH_031", "x": 1, "y": 1, "equips": []},
	{"id": "CH_004", "x": 1, "y": 2, "equips": []},
	{"id": "CH_046", "x": 1, "y": 3, "equips": []},
	{"id": "CH_014", "x": 0, "y": 0, "equips": []},
]
## 狩猎·噩梦连杀（210 金）：梦魇带猎王之牙 + 影豹、狼、盗贼 + 骑士、牧师。
const NIGHTMARE_TRIAL_BOARD := [
	{"id": "CH_045", "x": 1, "y": 1, "equips": ["EQP_052"]},
	{"id": "CH_031", "x": 1, "y": 2, "equips": []},
	{"id": "CH_011", "x": 1, "y": 0, "equips": []},
	{"id": "CH_004", "x": 1, "y": 3, "equips": []},
	{"id": "CH_001", "x": 2, "y": 1, "equips": []},
	{"id": "CH_007", "x": 0, "y": 2, "equips": []},
]
## 狩猎·三星狼（5 人口 90 金）：3 星狼带断魂刃 + 野猪、盗贼、掘地矮人、月影。
const WOLF_TRIAL_BOARD := [
	{"id": "CH_011", "x": 1, "y": 2, "star": 3, "equips": ["EQP_036"]},
	{"id": "CH_044", "x": 3, "y": 1, "equips": []},
	{"id": "CH_004", "x": 0, "y": 0, "equips": []},
	{"id": "CH_046", "x": 0, "y": 3, "equips": []},
	{"id": "CH_022", "x": 0, "y": 1, "equips": []},
]
## 奥术洪流：奥术宗师、符文学徒、精灵法师、剑咏者 + 骑士、牧师（4 法师 + 3 人族，不带装备）。
const ARCANE_TRIAL_BOARD := [
	{"id": "CH_048", "x": 2, "y": 1, "equips": []},
	{"id": "CH_001", "x": 2, "y": 2, "equips": []},
	{"id": "CH_047", "x": 1, "y": 1, "equips": []},
	{"id": "CH_020", "x": 1, "y": 2, "equips": []},
	{"id": "CH_049", "x": 1, "y": 0, "equips": []},
	{"id": "CH_007", "x": 0, "y": 1, "equips": []},
]
## 全面超载：6 法师（符文学徒、精灵法师、法师、剑咏者、恶魔巫师、奥术宗师，不带装备）。
const OVERLOAD_TRIAL_BOARD := [
	{"id": "CH_048", "x": 2, "y": 1, "equips": []},
	{"id": "CH_047", "x": 1, "y": 1, "equips": []},
	{"id": "CH_020", "x": 1, "y": 2, "equips": []},
	{"id": "CH_003", "x": 1, "y": 0, "equips": []},
	{"id": "CH_026", "x": 0, "y": 1, "equips": []},
	{"id": "CH_049", "x": 0, "y": 2, "equips": []},
]
## 三星精灵法师：3★ 精灵法师带无尽回响 + 秘银法袍，配符文学徒、法师、剑咏者、骑士。
const ELFMAGE_TRIAL_BOARD := [
	{"id": "CH_020", "x": 1, "y": 2, "star": 3, "equips": ["EQP_058", "EQP_057"]},
	{"id": "CH_047", "x": 1, "y": 1, "equips": []},
	{"id": "CH_003", "x": 1, "y": 0, "equips": []},
	{"id": "CH_048", "x": 2, "y": 1, "equips": []},
	{"id": "CH_001", "x": 2, "y": 2, "equips": []},
]
## 箭雨·标准队（220 金，6 人口，不带装备）：翠羽游侠、游侠、角鹰射手、猎手 + 林地守卫、剑咏者。
const ARROW_TRIAL_BOARD := [
	{"id": "CH_050", "x": 2, "y": 1, "equips": []},
	{"id": "CH_048", "x": 2, "y": 2, "equips": []},
	{"id": "CH_030", "x": 1, "y": 1, "equips": []},
	{"id": "CH_002", "x": 1, "y": 2, "equips": []},
	{"id": "CH_014", "x": 0, "y": 1, "equips": []},
	{"id": "CH_040", "x": 0, "y": 2, "equips": []},
]
## 箭雨·火枪队（180 金，6 人口）：圣骑士带磨锋剑，角鹰射手带点金手套。
const MUSKET_TRIAL_BOARD := [
	{"id": "CH_001", "x": 2, "y": 1, "equips": []},
	{"id": "CH_006", "x": 2, "y": 2, "equips": ["EQP_068"]},
	{"id": "CH_025", "x": 1, "y": 1, "equips": []},
	{"id": "CH_040", "x": 1, "y": 2, "equips": []},
	{"id": "CH_002", "x": 0, "y": 1, "equips": []},
	{"id": "CH_014", "x": 0, "y": 2, "equips": ["EQP_067"]},
]
## 箭雨·三星游侠（5 人口）：3★ 游侠带万箭弓 + 疾风护腕，配骷髅弓手、角鹰射手、林地守卫、剑咏者。
const RANGER_TRIAL_BOARD := [
	{"id": "CH_050", "x": 2, "y": 1, "equips": []},
	{"id": "CH_048", "x": 2, "y": 2, "equips": []},
	{"id": "CH_002", "x": 1, "y": 1, "star": 3, "equips": ["EQP_063", "EQP_069"]},
	{"id": "CH_051", "x": 1, "y": 2, "equips": []},
	{"id": "CH_014", "x": 0, "y": 1, "equips": []},
]
## 符文工坊：六矮人（斧手带磨锋剑+疾风护腕+饮血剑）
const RUNE_TRIAL_BOARD := [
	{"id": "CH_005", "x": 2, "y": 0, "equips": []},
	{"id": "CH_015", "x": 2, "y": 1, "equips": ["EQP_068", "EQP_069", "EQP_028"]},
	{"id": "CH_013", "x": 2, "y": 2, "equips": []},
	{"id": "CH_046", "x": 2, "y": 3, "equips": []},
	{"id": "CH_025", "x": 0, "y": 1, "equips": []},
	{"id": "CH_052", "x": 0, "y": 2, "equips": []},
]
## 符文工坊：巨熊熔炉（巨熊带断魂刃+磨锋剑+饮血剑）
const BEAR_TRIAL_BOARD := [
	{"id": "CH_015", "x": 2, "y": 0, "equips": []},
	{"id": "CH_029", "x": 2, "y": 1, "equips": ["EQP_036", "EQP_068", "EQP_028"]},
	{"id": "CH_013", "x": 2, "y": 2, "equips": []},
	{"id": "CH_005", "x": 2, "y": 3, "equips": []},
	{"id": "CH_025", "x": 0, "y": 1, "equips": []},
	{"id": "CH_052", "x": 0, "y": 2, "equips": []},
]
## 符文工坊：三星斧手（3★ 斧手带铁剑+小圆盾+草鞋，5 人口）
const AXE_TRIAL_BOARD := [
	{"id": "CH_009", "x": 2, "y": 0, "equips": []},
	{"id": "CH_015", "x": 2, "y": 1, "star": 3, "equips": ["EQP_001", "EQP_003", "EQP_006"]},
	{"id": "CH_013", "x": 2, "y": 2, "equips": []},
	{"id": "CH_046", "x": 2, "y": 3, "equips": []},
	{"id": "CH_047", "x": 0, "y": 1, "equips": []},
]
## 符文工坊：横扫队（4 战士，不带装备）
const SWEEP_TRIAL_BOARD := [
	{"id": "CH_009", "x": 2, "y": 0, "equips": []},
	{"id": "CH_015", "x": 2, "y": 1, "equips": []},
	{"id": "CH_043", "x": 2, "y": 2, "equips": []},
	{"id": "CH_039", "x": 2, "y": 3, "equips": []},
	{"id": "CH_041", "x": 3, "y": 1, "equips": []},
	{"id": "CH_001", "x": 0, "y": 1, "equips": []},
]
const DEFAULT_UNDEAD_FOE_SCALE := 2.5
const DEFAULT_CURSE_FOE_SCALE := 2.5
const DEFAULT_BLOOD_FOE_SCALE := 2.5
const DEFAULT_WARBAND_FOE_SCALE := 2.5
const DEFAULT_WARCHIEF_FOE_SCALE := 2.5
const DEFAULT_GOBLIN_FOE_SCALE := 4.2
const DEFAULT_HUNT_FOE_SCALE := 2.5
const DEFAULT_NIGHTMARE_FOE_SCALE := 2.5
const DEFAULT_WOLF_FOE_SCALE := 3.7
const DEFAULT_ARCANE_FOE_SCALE := 3.0
const DEFAULT_OVERLOAD_FOE_SCALE := 2.6
const DEFAULT_ELFMAGE_FOE_SCALE := 10.5
const DEFAULT_ARROW_FOE_SCALE := 3.0
const DEFAULT_MUSKET_FOE_SCALE := 3.5
const DEFAULT_RANGER_FOE_SCALE := 4.5
const DEFAULT_RUNE_FOE_SCALE := 3.9
const DEFAULT_BEAR_FOE_SCALE := 4.4
const DEFAULT_AXE_FOE_SCALE := 3.7
const DEFAULT_SWEEP_FOE_SCALE := 2.8

## 等待复生的残影：半透明冷色。
const GHOST_TINT := Color(0.62, 0.82, 1.0, 0.5)

const UNIT_NAMES := {
	"CH_001": "骑士",
	"CH_002": "游侠",
	"CH_003": "法师",
	"CH_004": "盗贼",
	"CH_005": "矮人勇士",
	"CH_006": "圣骑士",
	"CH_007": "牧师",
	"CH_008": "暗精灵咒师",
	"CH_009": "哥布林",
	"CH_010": "骷髅兵",
	"CH_011": "狼",
	"CH_012": "史莱姆",
	"CH_042": "兽人投掷手",
	"CH_043": "战争酋长",
	"CH_044": "野猪",
	"CH_045": "梦魇",
	"CH_046": "掘地矮人",
	"CH_047": "符文学徒",
	"CH_048": "剑咏者",
	"CH_049": "奥术宗师",
	"CH_050": "林地守卫",
	"CH_051": "骷髅弓手",
	"CH_052": "符文大匠",
	"TOK_GOBLIN": "哥布林杂兵",
}
const DMG_TAB_TEAM := Rect2(812, 38, 67, 20)
const DMG_TAB_ENEMY := Rect2(881, 38, 67, 20)
const RP_TAB_INFO := Rect2(812, 14, 67, 20)
const RP_TAB_DMG := Rect2(881, 14, 67, 20)

## 界面皮肤：贴图/九宫格样式集中在这里，换皮改资源即可。
@export var ui_skin: BattleUiSkin
## 透视棋盘投影；留空 = 旧的 64px 平面棋盘（历史对照场景）。
@export_file("*.json") var projection_path: String = ""
## 黄昏舞台（影子更长、单位染冷色）。
@export var dusk: bool = false
@export var dusk_background: Texture2D
## true 时玩家侧改用网页 V2 动画（knight idle / ranger attack / mage cast）。
@export var anim_mode: bool = false
## 打印每次攻击/施法的 speed_scale（调试用）。
@export var anim_debug: bool = false
## 打开后绘制每个单位的占位框（Boss 2×2/3×3 校验用）。
@export var show_footprints: bool = false
## 演示用：开战后不推进 tick，便于看清初始占位。
@export var pause_sim: bool = false
## 演示阵容：开局放 3 个角色（knight/ranger/mage）；正式场景只放 1 个（Lv1 初始人口 4）。
@export var demo_lineup: bool = false
## 正式流程开关（默认关；关着时保持旧的 3 只固定怪 / 种子 12345）。
@export var run_flow: bool = false
## 调试/测试用固定本局种子；空串时每局随机。
@export var debug_run_seed: String = ""
## 存档路径（空 = 不存；正式流程由 main.gd 在 add_child 前设置）。
var save_path: String = ""
## 读档数据（由 main.gd 设置；非空时直接恢复而不开新局）。
var resume_data: Dictionary = {}
var _save_cleared: bool = false
var _last_saved_json: String = ""

var sim: BattleSim
## 战斗音效规则：一拍只记数，拍末统一播放（不参与结算）。
var _battle_sfx: BattleSfx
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
var _mon_tex: Array[Texture2D] = []
var _shadow_tex: Texture2D
var _result_text: String = ""
var _bbox_cache: Dictionary = {}
var _anim_anchor: Dictionary = {}
var _anim_seq: Dictionary = {}
## 格间移动插值：BattleUnit -> {from, to, t, dur, dir}
var _move_anim: Dictionary = {}
## 刺客在空中的弧线：BattleUnit -> {from, to, t, dur}
var _jump_arc: Dictionary = {}
## 跳跃瞬移淡入：BattleUnit -> {t, dur}；落地尘土：[{pos, t, dur}]
var _jump_fade: Dictionary = {}
var _jump_dust: Array = []
## 跑动动画：BattleUnit -> AnimatedSprite2D（目前只有骑士）
var _run_views: Dictionary = {}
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
## 战斗中最后一次按鼠标 / 进入结算的时刻（毫秒）：避免买牌连点把刚弹出的结算点掉。
var _battle_press_ms: int = -100000
var _settle_ms: int = -100000
## 指针拖拽状态机；幽灵贴图/名字与 sim 暂停标志属于表现层，留在本文件。
var _drag := DragController.new()
var _drag_tex: Texture2D = null
var _drag_name: String = ""
var _drag_sim_was_running: bool = false
## 抓图/调试用：拖动幽灵的绘制位置；ZERO 时跟随鼠标。
var debug_drag_pos := Vector2.ZERO
## 背包：页签 0 装备（只显示拥有的装备）/ 1 道具。
var _inventory_page: int = 0
var _inventory_tab: int = 0
## 拖拽装备（不占用 DragController，保持既有商店/备战席/棋盘拖动逻辑不变）。
var _equip_drag_id: String = ""
var _equip_drag_active: bool = false
var _equip_drag_press := Vector2.ZERO
## 锻造台薄封装状态（面板本身是 ForgePanel960）。
var _forge_open: bool = false
## 亡者行军试玩入口状态。
var _trial_bd: String = ""
var _foe_scale: float = 1.0
## 右键单位信息弹窗。
var _info_unit: BattleUnit = null
var _info_layer: CanvasLayer
var _info_panel: UnitPanel960
## 单位信息面板里可点击卸下的装备区域：[{id, rect}]
var _info_equip_rects: Array[Dictionary] = []
## 开战那一刻每个人的底子数值（_unit_stats 用）。
var _base_stats: Dictionary = {}
## 准备阶段“开战后会是多少”的缓存；preview_runs 是真正重算过几次（测试用）。
var _preview_key: String = ""
var _preview_units: Dictionary = {}
var preview_runs: int = 0
## 调试/截图用：启动后自动打开某个单位的信息（如 "MON_001"）。
@export var debug_info_id: String = ""
## 进新地图时先出整屏过场；默认关，只有主菜单开的局会打开。
var map_intro: bool = false
## 调试/截图用：启动时选中的伤害页签（0 我方 / 1 怪物）。
@export var debug_damage_tab: int = 0
## 调试/截图用：启动时选中右栏页签（0 信息 / 1 伤害）。
@export var debug_right_tab: int = 0

@onready var _board_view: BoardView = $BoardView
@onready var _units_root: Node2D = $Units
var _skin: BattleUiSkin
var _proj: BoardProjection
var _unit_material: ShaderMaterial
var _shadow_layer: Node2D
var _bench_layer: Node2D
var _rune_aura_layer: Node2D
var _hud: BattleHud960
var _route_panel: RoutePanel960
var _choice_panel: ChoicePanel960
var _forge_panel: ForgePanel960
## 事件里正在挑第几个选项的角色；-1 = 还在看选项。
var _visit_unit_choice := -1
## 正在给哪个选项指定角色或装备：{choice, unit, gear, make}；make = 已经在看 3 件里选哪件。空 = 没在选。
var _visit_pick: Dictionary = {}
var _gear_shop_panel: GearShopPanel960
var _atlas: GearAtlas960
var _run_end: RunEnd960
var _boss_panel: BossPanel960
var _map_intro: MapIntro960
var _pause_layer: CanvasLayer
var _pause_menu: PauseMenu960
## 分裂幼体等召唤物 -> 本体 id（结算伤害时算回本体）。
var _spawn_parent_id: Dictionary = {}


func _ready() -> void:
	_skin = ui_skin
	if _skin == null:
		_skin = load(DEFAULT_UI_SKIN) as BattleUiSkin
	_build_stage()
	_board_view.cell_clicked.connect(_on_board_cell_clicked)
	_board_view.cell_hovered.connect(_on_board_cell_hovered)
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
	_parse_trial_args()
	if TRIAL_IDS.has(_trial_bd):
		run_flow = false
		_apply_trial_setup()
	# 正式流程商店去掉暂不上架的占位神话角色（试玩入口保持 52 名）。
	if run_flow:
		var filtered: Array = []
		for card: Variant in _shop_pool:
			if card is Dictionary and Economy.SHOP_HIDDEN_IDS.has(str((card as Dictionary).get("id", ""))):
				continue
			filtered.append(card)
		_shop_pool = filtered
	var resumed := false
	if run_flow and not resume_data.is_empty():
		_run.from_dict(resume_data)
		_player_board.clear()
		for snap: Variant in _run.board:
			if typeof(snap) == TYPE_DICTIONARY:
				_player_board.append((snap as Dictionary).duplicate(true))
		_has_board_snapshot = true
		_last_saved_json = RunSave.to_json(_run)
		resumed = true
	else:
		if run_flow:
			var seed_val: int = debug_run_seed.strip_edges().to_int() \
				if debug_run_seed.strip_edges() != "" else randi()
			_run.start_flow(seed_val)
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
	if resumed:
		match _run.phase:
			RunState.Phase.CHOOSE:
				_enter_prepare()
				_open_route_panel()
			RunState.Phase.PREPARE:
				_enter_prepare()
				_open_quiet_panel()
			RunState.Phase.BATTLE:
				_begin_battle_playback()
			RunState.Phase.SETTLE, RunState.Phase.GAME_OVER:
				_result_text = _settle_text(_run.last_settle)
				if bool(_run.last_settle.get("win", false)):
					_remove_foe_units()
				queue_redraw()
		return
	if _run.run_flow:
		_save_run()
	_enter_prepare()
	if _run.run_flow and _run.is_choosing():
		_open_route_panel()


## 投影、备战席层、界面层。界面永远盖在单位上面。
func _build_stage() -> void:
	if dusk and dusk_background != null:
		($Background as Sprite2D).texture = dusk_background
	if projection_path != "":
		_proj = BoardProjection.from_file(projection_path)
		if _proj == null:
			push_error("[Battle960] 投影文件无效: " + projection_path)
	if _proj == null:
		_proj = BoardProjection.flat(ORIGIN, CELL, COLS, ROWS)
	_board_view.projection = _proj
	if _proj.perspective:
		_unit_material = ShaderMaterial.new()
		_unit_material.shader = UNIT_SHADER
		if dusk:
			_unit_material.set_shader_parameter("tint", Color(0.96, 0.86, 0.90))
			_unit_material.set_shader_parameter("rim", Color(1.0, 0.71, 0.45))
			_unit_material.set_shader_parameter("rim_amount", 0.42)
	_shadow_layer = Node2D.new()
	_shadow_layer.name = "ShadowLayer"
	_shadow_layer.draw.connect(_draw_shadows)
	if _proj.perspective:
		var shadow_mat := ShaderMaterial.new()
		shadow_mat.shader = SHADOW_SHADER
		_shadow_layer.material = shadow_mat
		# 黄昏本来就暗，云影只留一点流动感
		for mat: ShaderMaterial in [shadow_mat, _unit_material, $Background.material]:
			mat.set_shader_parameter("cloud_strength", 0.45 if dusk else 1.0)
	add_child(_shadow_layer)
	_bench_layer = Node2D.new()
	_bench_layer.name = "BenchLayer"
	_bench_layer.z_index = 2
	_bench_layer.material = _unit_material
	_bench_layer.draw.connect(_draw_bench)
	add_child(_bench_layer)
	# 符文核心脚下光环：z=1 与 BoardView 同层但在其后添加，画在网格之上、角色(Units z=2)之下。
	_rune_aura_layer = Node2D.new()
	_rune_aura_layer.name = "RuneAuraLayer"
	_rune_aura_layer.z_index = 1
	_rune_aura_layer.draw.connect(_draw_rune_aura)
	add_child(_rune_aura_layer)
	_hud = BattleHud960.new()
	_hud.name = "Hud"
	_hud.z_index = 1000
	add_child(_hud)
	_hud.setup(self)
	_route_panel = RoutePanel960.new()
	_route_panel.name = "RoutePanel"
	_route_panel.z_index = 500
	_route_panel.visible = false
	add_child(_route_panel)
	_route_panel.setup(self)
	_gear_shop_panel = GearShopPanel960.new()
	_gear_shop_panel.name = "GearShopPanel"
	_gear_shop_panel.z_index = 550
	_gear_shop_panel.visible = false
	add_child(_gear_shop_panel)
	_gear_shop_panel.setup(self)
	_choice_panel = ChoicePanel960.new()
	_choice_panel.name = "ChoicePanel"
	_choice_panel.z_index = 600
	_choice_panel.visible = false
	add_child(_choice_panel)
	_choice_panel.setup(self)
	_choice_panel.chosen.connect(_on_reward_chosen)
	_choice_panel.skipped.connect(_on_reward_skipped)
	_choice_panel.confirmed.connect(_on_pick_confirmed)
	_forge_panel = ForgePanel960.new()
	_forge_panel.name = "ForgePanel"
	_forge_panel.z_index = 620
	_forge_panel.visible = false
	add_child(_forge_panel)
	_forge_panel.setup(self)
	_atlas = GearAtlas960.new()
	_atlas.name = "GearAtlas"
	_atlas.z_index = 700
	_atlas.visible = false
	add_child(_atlas)
	_atlas.setup(self)
	_boss_panel = BossPanel960.new()
	_boss_panel.name = "BossPanel"
	_boss_panel.z_index = 650
	_boss_panel.visible = false
	add_child(_boss_panel)
	_boss_panel.setup(self)
	_map_intro = MapIntro960.new()
	_map_intro.name = "MapIntro"
	_map_intro.z_index = 1500
	_map_intro.visible = false
	add_child(_map_intro)
	_map_intro.setup(self)
	_map_intro.closed.connect(_on_map_intro_closed)
	_run_end = RunEnd960.new()
	_run_end.name = "RunEnd"
	_run_end.z_index = 2000
	_run_end.visible = false
	add_child(_run_end)
	_run_end.setup(self)
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseLayer"
	_pause_layer.layer = 30
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	_pause_menu = PauseMenu960.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.visible = false
	_pause_layer.add_child(_pause_menu)
	_pause_menu.setup(self)


func _on_board_cell_clicked(cell: Vector2i) -> void:
	print("[Battle960] board click ", cell)


## 悬停切格时刷新右侧信息面板与光环预览高亮。
func _on_board_cell_hovered(_cell: Vector2i) -> void:
	queue_redraw()


## 解析试玩入口参数：--bd=undead|oath|human|reroll|curse|blood|warband|warchief|goblin|hunt|nightmare|wolf|arcane|overload|elfmage [--foe-scale=2.5]
func _parse_trial_args() -> void:
	_trial_bd = ""
	_foe_scale = 1.0
	var foe_arg := ""
	for arg: Variant in OS.get_cmdline_user_args():
		var s := str(arg).strip_edges()
		if s.begins_with("--bd="):
			_trial_bd = s.trim_prefix("--bd=").strip_edges()
		elif s.begins_with("--foe-scale="):
			foe_arg = s.trim_prefix("--foe-scale=").strip_edges()
	if TRIAL_IDS.has(_trial_bd):
		_foe_scale = _trial_default_foe_scale(_trial_bd)
		if foe_arg != "":
			_foe_scale = maxf(0.1, foe_arg.to_float())


func _trial_default_foe_scale(bd: String) -> float:
	match bd:
		"reroll":
			return 1.0
		"curse":
			return DEFAULT_CURSE_FOE_SCALE
		"blood":
			return DEFAULT_BLOOD_FOE_SCALE
		"warband":
			return DEFAULT_WARBAND_FOE_SCALE
		"warchief":
			return DEFAULT_WARCHIEF_FOE_SCALE
		"goblin":
			return DEFAULT_GOBLIN_FOE_SCALE
		"hunt":
			return DEFAULT_HUNT_FOE_SCALE
		"nightmare":
			return DEFAULT_NIGHTMARE_FOE_SCALE
		"wolf":
			return DEFAULT_WOLF_FOE_SCALE
		"arcane":
			return DEFAULT_ARCANE_FOE_SCALE
		"overload":
			return DEFAULT_OVERLOAD_FOE_SCALE
		"elfmage":
			return DEFAULT_ELFMAGE_FOE_SCALE
		"arrow":
			return DEFAULT_ARROW_FOE_SCALE
		"musket":
			return DEFAULT_MUSKET_FOE_SCALE
		"ranger":
			return DEFAULT_RANGER_FOE_SCALE
		"rune":
			return DEFAULT_RUNE_FOE_SCALE
		"bear":
			return DEFAULT_BEAR_FOE_SCALE
		"axe":
			return DEFAULT_AXE_FOE_SCALE
		"sweep":
			return DEFAULT_SWEEP_FOE_SCALE
		_:
			return DEFAULT_UNDEAD_FOE_SCALE


func _trial_snapshot_stats(row: Dictionary, star: int = 1) -> Dictionary:
	var hp := int(row.get("hp", 1))
	var atk := int(row.get("atk", 0))
	if star > 1:
		hp = maxi(1, int(round(float(hp) * Economy.star_hp_mult(star))))
		atk = maxi(0, int(round(float(atk) * Economy.star_atk_mult(star))))
	return {
		"hp": hp,
		"atk": atk,
		"def": int(row.get("def", 0)),
		"atk_speed": float(row.get("atk_speed", 10)),
		"range": int(row.get("range", 1)),
		"mana": int(row.get("mana", 0)),
		"skill_id": str(row.get("skill_id", "")),
		"footprint": int(row.get("footprint", 1)),
	}


func _trial_reset_common(p_level: int, p_gold: int, equips: Array) -> void:
	_run.phase = RunState.Phase.PREPARE
	_run.level = p_level
	_run.exp = 0
	_run.gold = p_gold
	_run.hunt_ledger_signed = false
	_run.hunt_points = 0
	_run.hunt_reward_tier = 0
	_run.inventory.clear()
	for eqp_id: Variant in equips:
		_run.inventory.append(str(eqp_id))
	for eqp_id: String in BASIC_EQUIPS:
		_run.inventory.append(eqp_id)
		_run.inventory.append(eqp_id)
	_run.inventory.append(GearRules.PROTO_ID)
	_run.relics.clear()
	_run.abyss_cores = 1
	_run.forge_cache.clear()
	_player_board.clear()


func _apply_trial_setup() -> void:
	match _trial_bd:
		"oath":
			_setup_lineup_trial(7, 999, OATH_TRIAL_BOARD, OATH_TRIAL_EQUIPS)
		"human":
			_setup_lineup_trial(7, 999, HUMAN_TRIAL_BOARD, OATH_TRIAL_EQUIPS)
		"reroll":
			_setup_lineup_trial(2, 300, REROLL_TRIAL_BOARD, OATH_TRIAL_EQUIPS)
		"curse":
			_setup_lineup_trial(7, 999, CURSE_TRIAL_BOARD, BLOOD_TRIAL_EQUIPS)
		"blood":
			_setup_lineup_trial(7, 999, BLOOD_TRIAL_BOARD, BLOOD_TRIAL_EQUIPS)
		"warband":
			_setup_lineup_trial(7, 999, WARBAND_TRIAL_BOARD, WARBAND_TRIAL_EQUIPS)
		"warchief":
			_setup_lineup_trial(7, 999, WARCHIEF_TRIAL_BOARD, WARBAND_TRIAL_EQUIPS)
		"goblin":
			_setup_lineup_trial(7, 999, GOBLIN_TRIAL_BOARD, WARBAND_TRIAL_EQUIPS)
		"hunt":
			_setup_lineup_trial(7, 999, HUNT_TRIAL_BOARD, HUNT_TRIAL_EQUIPS)
			_run.hunt_ledger_signed = true
		"nightmare":
			_setup_lineup_trial(7, 999, NIGHTMARE_TRIAL_BOARD, HUNT_TRIAL_EQUIPS)
		"wolf":
			_setup_lineup_trial(7, 999, WOLF_TRIAL_BOARD, HUNT_TRIAL_EQUIPS)
		"arcane":
			_setup_lineup_trial(7, 999, ARCANE_TRIAL_BOARD, ARCANE_TRIAL_EQUIPS)
		"overload":
			_setup_lineup_trial(7, 999, OVERLOAD_TRIAL_BOARD, ARCANE_TRIAL_EQUIPS)
		"elfmage":
			_setup_lineup_trial(7, 999, ELFMAGE_TRIAL_BOARD, ARCANE_TRIAL_EQUIPS)
		"arrow":
			_setup_lineup_trial(7, 999, ARROW_TRIAL_BOARD, ARROW_TRIAL_EQUIPS)
		"musket":
			_setup_lineup_trial(7, 999, MUSKET_TRIAL_BOARD, ARROW_TRIAL_EQUIPS)
		"ranger":
			_setup_lineup_trial(7, 999, RANGER_TRIAL_BOARD, ARROW_TRIAL_EQUIPS)
		"rune":
			_setup_lineup_trial(7, 999, RUNE_TRIAL_BOARD, RUNE_TRIAL_EQUIPS)
		"bear":
			_setup_lineup_trial(7, 999, BEAR_TRIAL_BOARD, RUNE_TRIAL_EQUIPS)
		"axe":
			_setup_lineup_trial(7, 999, AXE_TRIAL_BOARD, RUNE_TRIAL_EQUIPS)
		"sweep":
			_setup_lineup_trial(7, 999, SWEEP_TRIAL_BOARD, RUNE_TRIAL_EQUIPS)
		_:
			_apply_undead_trial_setup()


func _setup_lineup_trial(p_level: int, p_gold: int, rows: Array, trial_equips: Array) -> void:
	_trial_reset_common(p_level, p_gold, trial_equips)
	for raw: Variant in rows:
		if not (raw is Dictionary):
			continue
		var item: Dictionary = raw
		var id := str(item.get("id", ""))
		var row: Dictionary = DataLoader.get_character(id)
		var card: Dictionary = _card_by_id.get(id, {})
		var tex := str(card.get("tex", row.get("icon", "knight")))
		var star := maxi(1, int(item.get("star", 1)))
		var eqs: Array = []
		var raw_eq: Variant = item.get("equips", [])
		if raw_eq is Array:
			for e: Variant in raw_eq:
				eqs.append(str(e))
		_player_board.append({
			"id": id,
			"tex": tex,
			"x": int(item.get("x", 0)),
			"y": int(item.get("y", 0)),
			"star": star,
			"equips": eqs,
			"stats": _trial_snapshot_stats(row, star),
		})
	_has_board_snapshot = true
	_run.board = _player_board.duplicate(true)


func _apply_undead_trial_setup() -> void:
	_trial_reset_common(7, 999, UNDEAD_TRIAL_EQUIPS)
	for item: Array in TRIAL_BOARD:
		var id := str(item[0])
		var row: Dictionary = DataLoader.get_character(id)
		var card: Dictionary = _card_by_id.get(id, {})
		var tex := str(card.get("tex", row.get("icon", "knight")))
		_player_board.append({
			"id": id,
			"tex": tex,
			"x": int(item[1]),
			"y": int(item[2]),
			"star": 1,
			"equips": [],
			"stats": _trial_snapshot_stats(row),
		})
	_has_board_snapshot = true
	_run.board = _player_board.duplicate(true)


func _load(p: String) -> Texture2D:
	if ResourceLoader.exists(p):
		return load(p)
	push_warning("[Battle960] 缺少: %s" % p)
	return null


func _start() -> void:
	if _tick_timer != null:
		_tick_timer.stop()
	for v: Node2D in _views:
		if is_instance_valid(v):
			v.queue_free()
	_views.clear()
	for r: AnimatedSprite2D in _run_views.values():
		if is_instance_valid(r):
			r.queue_free()
	_run_views.clear()
	_spawn_parent_id.clear()
	_move_anim.clear()
	_clear_jump_fx()
	_units.clear()
	_anim_anchor.clear()
	_anim_seq.clear()
	_result_text = ""
	_hint_text = ""
	if _hud != null:
		_hud.reset_feedback()
	_close_forge()
	_visit_unit_choice = -1
	_visit_pick = {}
	if _choice_panel != null:
		_choice_panel.close()
	if _gear_shop_panel != null:
		_gear_shop_panel.close()
	if _atlas != null:
		_atlas.close()
	if _boss_panel != null:
		_boss_panel.close()
	if _run.run_flow:
		($Background.material as ShaderMaterial).set_shader_parameter("map_tint", RunMaps.tint(_run.map_id))
	_equip_drag_id = ""
	_equip_drag_active = false
	# 读档后场景层还没有快照：从 RunState.board 恢复上一回合的棋盘。
	if not _has_board_snapshot and not _run.board.is_empty():
		_player_board.clear()
		for snap: Variant in _run.board:
			if typeof(snap) == TYPE_DICTIONARY:
				_player_board.append((snap as Dictionary).duplicate(true))
		_has_board_snapshot = true
	_damage_tab = clampi(debug_damage_tab, 0, 1)
	_right_tab = clampi(debug_right_tab, 0, 1)
	_inventory_page = 0
	_inventory_tab = 0
	_close_info()
	_reset_press()
	var sim_seed: int = RunRoute.battle_seed(_run.run_seed, _run.battle_index) if _run.run_flow else 12345
	sim = BattleSim.new(sim_seed)
	sim.bounds = Rect2i(0, 0, COLS, ROWS)
	_resolver = EffectResolver.new(DataLoader.table("effects"))
	_auras = InfluenceAuras.new(_resolver)
	sim.resolver = _resolver
	sim.event_sink = _on_sim_event
	sim.before_action = _refresh_condition_mods
	_battle_sfx = BattleSfx.new()
	_add_battle_rules(sim, _battle_sfx)
	if _has_board_snapshot:
		for snap: Dictionary in _player_board:
			_spawn_snapshot(snap)
	elif _run.run_flow:
		# 正式流程：开局骑士用角色表（带 SKL_009），角色用 units64 图。
		_add_char("CH_001", "knight", 1, 1, DataLoader.get_character("CH_001"))
	elif anim_mode:
		_add_anim_unit("CH_001", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0}, ANIM_KNIGHT, &"idle", true)
		if demo_lineup:
			_add_anim_unit("CH_002", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0}, ANIM_RANGER, &"attack", false)
			var mage := _add_anim_unit("CH_003", 2, 2, {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"}, ANIM_MAGE, &"cast", false)
			mage.cast_time = 15
	else:
		# 正式运行时：角色用新的 64 批次（units64）
		_add_char("CH_001", "knight", 1, 1, {"hp": 120, "atk": 20, "def": 5, "atk_speed": 8, "range": 1, "mana": 0})
		if demo_lineup:
			_add_char("CH_002", "ranger", 0, 2, {"hp": 80, "atk": 14, "def": 2, "atk_speed": 10, "range": 3, "mana": 0})
			_add_char("CH_003", "mage", 2, 2, {"hp": 90, "atk": 12, "def": 2, "atk_speed": 12, "range": 3, "mana": 100, "skill_id": "SKL_demo"})
	if _run.run_flow:
		var option := _run.current_option()
		if not option.is_empty() and not RunRoute.TYPES_QUIET.has(str(option.get("type", ""))):
			_spawn_foes(option)
	else:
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


## 一场战斗要带的全部规则；正式开战和准备阶段的预览共用，免得两边对不上。
func _add_battle_rules(target_sim: BattleSim, sfx: BattleSfx = null) -> void:
	target_sim.relics_by_side[0] = _run.relics.duplicate()
	target_sim.rules.append(EquipRules.new())
	target_sim.rules.append(RuneRules.new())
	target_sim.rules.append(HumanRules.new())
	target_sim.rules.append(OathRules.new())
	target_sim.rules.append(VitalityRules.new())
	target_sim.rules.append(CurseRules.new())
	target_sim.rules.append(BloodRules.new())
	target_sim.rules.append(UndeadRules.new())
	var relic_rules := RelicRules.new()
	relic_rules.set_side_relics(0, _run.relics)
	target_sim.rules.append(relic_rules)
	if _run.run_flow:
		target_sim.rules.append(ClauseRules.new())
		var event_rules := EventRules.new()
		event_rules.team_hp_cut = int(_run.next_fight.get("team_hp_cut", 0))
		target_sim.rules.append(event_rules)
	# 音效规则只收事件，插在流派规则前，保持 Orc/Hunt/Arcane/Arrow 尾部顺序（旧测试按此断言）。
	if sfx != null:
		target_sim.rules.append(sfx)
	target_sim.rules.append(MonsterRules.new())
	# 战帮规则在狩猎之前；狩猎规则在奥术之前；奥术超载其次；箭雨规则放最后（回合末还原全部临时加成）。
	target_sim.rules.append(OrcRules.new())
	target_sim.rules.append(HuntRules.new())
	target_sim.rules.append(ArcaneRules.new())
	target_sim.rules.append(ArrowRules.new())
	if _run.run_flow:
		RunClauses.apply(target_sim.rules, _run.clauses)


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


## 正式流程对手上场：数值/站位直接取 RunRoute.build_foes，不加倍率；视图朝左。
func _spawn_foes(option: Dictionary) -> void:
	for u: BattleUnit in RunRoute.build_foes(option, _run.next_fight):
		sim.add_unit(u)
		_units.append(u)
		var key := _icon_key(u.id)
		var tex := _icon_tex(key)
		if tex != null:
			var spr := _new_char_sprite(tex)
			spr.flip_h = true
			_units_root.add_child(spr)
			_views.append(spr)
			if key == "knight":
				_add_run_sprite(u)
		else:
			var empty := Sprite2D.new()
			empty.z_index = 1
			_units_root.add_child(empty)
			_views.append(empty)


## 角色或怪物的图名（不带后缀）；monster_ 开头的是 Boss 大图，在 units 下，其他在 units64 下。没有返回空。
func _icon_key(id: String) -> String:
	var key := str((_card_by_id.get(id, {}) as Dictionary).get("tex", ""))
	if key == "":
		var row := DataLoader.get_monster(id) if id.begins_with("MON_") else DataLoader.get_character(id)
		key = str(row.get("icon", ""))
	return key


func _icon_tex(key: String) -> Texture2D:
	if key == "":
		return null
	if _shop_textures.get(key, null) == null:
		_shop_textures[key] = _load((BOSS_ART if key.begins_with("monster_") else CHAR_64) % key)
	return _shop_textures[key]


func _foe_tex(id: String) -> Texture2D:
	return _icon_tex(_icon_key(id))


## 从跨回合快照重建一个上阵单位（满血，属性/星级/装备按快照还原）。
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
		u.perm_hp = maxi(0, int(snap.get("perm_hp", 0)))
		u.perm_hp_relic = maxi(0, int(snap.get("perm_hp_relic", 0)))
		u.next_hp_cut = maxi(0, int(snap.get("next_hp_cut", 0)))
		u.next_silence = bool(snap.get("next_silence", false))
		var stats_raw: Variant = snap.get("stats", {})
		if stats_raw is Dictionary and not (stats_raw as Dictionary).is_empty():
			var st: Dictionary = stats_raw
			var hp := maxi(1, int(st.get("hp", u.max_hp)))
			u.max_hp = hp
			u.hp = hp
			u.atk = int(st.get("atk", u.atk))
			u.defense = int(st.get("def", u.defense))
			u.atk_speed = maxf(0.1, float(st.get("atk_speed", u.atk_speed)))
			u.attack_range = maxi(1, int(st.get("range", u.attack_range)))
			u.max_mana = int(st.get("mana", u.max_mana))
			u.mana = 0
			u.skill_id = str(st.get("skill_id", u.skill_id))
			u.footprint = maxi(1, int(st.get("footprint", u.footprint)))
		u.equips.clear()
		var raw_equips: Variant = snap.get("equips", [])
		if raw_equips is Array:
			for raw_eq: Variant in raw_equips:
				if u.equips.size() >= RunState.EQUIP_SLOTS:
					break
				var eqp_id := str(raw_eq).strip_edges()
				if eqp_id != "":
					u.equips.append(eqp_id)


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
	run.flip_h = u.side == 1
	_units_root.add_child(run)
	_run_views[u] = run


## 怪物：原始纹理 1:1 摆放；占格由调用方显式给（普通 1 / Boss 2–3），不做尺寸推断。
func _add_monster(id: String, x: int, y: int, demo: Dictionary, tex: Texture2D, footprint: int = 1) -> void:
	var u := _make_unit_raw(id, 1, x, y, demo)
	u.footprint = maxi(1, footprint)
	if _foe_scale != 1.0:
		u.max_hp = maxi(1, int(round(float(u.max_hp) * _foe_scale)))
		u.hp = u.max_hp
		u.atk = int(round(float(u.atk) * _foe_scale))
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
		# units64 的 64 画布：按内容包围盒中心 x + 底边 y 对齐；翻转时中心镜像
		var ncx := cr.position.x + cr.size.x * 0.5
		if spr.flip_h:
			ncx = tex.get_size().x - ncx
		spr.position = Vector2(
			roundf(foot.x - ncx),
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
	if sim == null:
		return
	if sim.is_over() or sim.tick >= BattleSim.MAX_TICKS:
		_tick_timer.stop()
		var p: int = sim.side_alive(0)
		var e: int = sim.side_alive(1)
		_finish_battle(e == 0 and p > 0)
		return
	var prev: Dictionary = {}
	var prev_jump: Dictionary = {}
	var prev_air: Dictionary = {}
	var alive_before: Dictionary = {}
	for u: BattleUnit in _units:
		prev[u] = Vector2i(u.x, u.y)
		prev_jump[u] = u.jump_seq
		prev_air[u] = u.airborne
		alive_before[u] = u.is_alive()
	if _battle_sfx != null:
		_battle_sfx.begin_tick(_units)
	sim.step()
	if _resolver != null:
		_resolver.tick()
		# DOT 致死必须立刻走死亡流程（否则等待复生的最后一人会被误判负）。
		sim.process_pending_deaths()
		_resolver.refresh_conditions()
	if _battle_sfx != null:
		_battle_sfx.end_tick(_units)
	for u: BattleUnit in _units:
		if bool(alive_before.get(u, false)) and not u.is_alive():
			if _auras != null and not sim.will_return(u):
				_auras.on_unit_died(u)
	for u: BattleUnit in _units:
		if not u.is_alive():
			_move_anim.erase(u)
			_jump_arc.erase(u)
			continue
		var p: Vector2i = prev.get(u, Vector2i(u.x, u.y))
		var was_air := bool(prev_air.get(u, false))
		if was_air and not u.airborne:
			_jump_arc.erase(u)
			_jump_dust.append({"pos": _foot_at(p, u.footprint), "t": 0.0, "dur": 0.28})
		if u.airborne and not was_air:
			var take_off := _unit_ground_foot(u) if _move_anim.has(u) else _foot_at(p, u.footprint)
			_move_anim.erase(u)
			_jump_arc[u] = {"from": take_off, "to": _foot_point(u), "t": 0.0,
				"dur": float(_hunt_rule().air_ticks) * TICK_SECONDS}
		elif p != Vector2i(u.x, u.y):
			if not was_air and u.jump_seq != int(prev_jump.get(u, 0)):
				# 狩猎跳跃：瞬移到落点，不播走路；淡入 + 落地尘土。
				_move_anim.erase(u)
				_spawn_jump_fx(u, p)
			else:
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
	_update_visuals()
	if _info_panel != null and _info_panel.visible:
		_refresh_info()


func _show_hint(text: String) -> void:
	_hint_text = text
	_hint_timer.start()
	queue_redraw()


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


## 拒绝提示：弹提示并响 ui_error。
func _error_hint(text: String) -> void:
	_show_hint(text)
	_sfx_ui("ui_error")


func _clear_hint() -> void:
	_hint_text = ""
	queue_redraw()


## 我方上阵单位数（人口）：生成的幼体不占人口。
func _board_population() -> int:
	var n := 0
	for u: BattleUnit in _units:
		if u.side == 0 and not u.summoned and not u.is_token:
			n += 1
	return n


func _can_deploy_more() -> bool:
	return _board_population() < _run.deploy_cap()


func _pop_full_text() -> String:
	if _run.deploy_cap() < _run.population_cap():
		return RunFlowText.HINT_POP_FEWER % _run.deploy_cap()
	return RunFlowText.HINT_POP_FULL % [_board_population(), _run.population_cap()]


func _enter_prepare() -> void:
	_tick_timer.stop()
	_result_text = ""
	queue_redraw()


## 准备阶段点「开战」：开始 tick，进入 BATTLE。
func _on_start_battle() -> void:
	var extra := _board_population() - _run.deploy_cap()
	if int(_run.next_fight.get("fewer_units", 0)) > 0 and extra > 0:
		_error_hint(RunFlowText.HINT_TOO_MANY % [_run.deploy_cap(), extra])
		return
	if not _run.begin_battle():
		return
	if not _run.run_flow:
		_close_forge()
		_equip_drag_id = ""
		_equip_drag_active = false
		# 棋盘快照必须在开战那一刻、施加任何效果之前拍（复生减半/装备加成都不能写进存档）。
		_snapshot_player_board()
		_apply_battle_effects()
		if sim != null:
			sim.start_battle()
		_result_text = ""
		_sfx_play("battle_start")
		_tick_timer.start()
		queue_redraw()
		return
	_close_forge()
	_equip_drag_id = ""
	_equip_drag_active = false
	_snapshot_player_board()
	var saved_ok := _save_run()
	var keep_right := _right_tab
	var keep_damage := _damage_tab
	var keep_inv_tab := _inventory_tab
	var keep_inv_page := _inventory_page
	_start()
	_right_tab = keep_right
	_damage_tab = keep_damage
	_inventory_tab = keep_inv_tab
	_inventory_page = keep_inv_page
	if not saved_ok and save_path != "":
		_show_hint(RunFlowText.HINT_SAVE_FAIL)
	_begin_battle_playback()


## 开战/读档 BATTLE：效果 → sim.start_battle → 计时器（战场已由 _start 重建好）。
func _begin_battle_playback() -> void:
	_apply_battle_effects()
	if sim != null:
		sim.start_battle()
	_result_text = ""
	_sfx_play("battle_start")
	_tick_timer.start()
	queue_redraw()


## 开战按棋盘站位结算效果：先羁绊（我方/敌方各一次），再角色格位光环（布阵锁定）。
func _apply_battle_effects() -> void:
	_record_base_stats()
	if _resolver == null:
		return
	var allies: Array = _side_units(0)
	if allies.is_empty():
		return
	_apply_side_synergy(0, allies, _resolver, _units)
	_apply_side_synergy(1, _side_units(1), _resolver, _units)
	# 2) 角色格位光环（v0.4 先全部停用；代码/数据保留）
	if AURAS_ENABLED and _auras != null:
		var summary := _auras.apply_board(_units, DataLoader.table("characters"), BATTLE_BOUNDS)
		print("[Battle960] auras applied: sources=%d entries=%d" % [
			int(summary.get("sources", 0)), (summary.get("entries", []) as Array).size()])
	_refresh_condition_mods()


func _side_units(side: int) -> Array:
	var out: Array = []
	for u: BattleUnit in _units:
		if u.side == side and u.is_alive():
			out.append(u)
	return out


func _apply_side_synergy(side: int, side_units: Array, res: EffectResolver, units: Array) -> void:
	if side_units.is_empty():
		return
	var relics: Array = _run.relics if side == 0 else []
	var source_prefix := "synergy:" if side == 0 else "synergy:1:"
	# 1) 羁绊：命中最高档 effect_id，我方 source = synergy:<SYN_ID>，敌方 synergy:1:<SYN_ID>
	var active := SynergyCalculator.active(
		side_units, DataLoader.table("synergies"), DataLoader.table("characters"), relics)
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
			var row := res.effect_row(eid)
			if row.is_empty():
				continue
			if str(row.get("target", "")) == "self":
				# 自身档（例如独立羁绊）：只对命中该羁绊的成员自身生效，转职得来的也算
				var key := "race" if str(s.get("category", "")) == "种族" else "class"
				for u: BattleUnit in side_units:
					if SynergyCalculator.unit_has_trait(u, key, sname, DataLoader.table("characters")):
						res.apply(eid, source_prefix + sid, {
							"units": units, "owner": u, "target": u, "bounds": BATTLE_BOUNDS,
						})
			else:
				res.apply(eid, source_prefix + sid, {
					"units": units, "owner": side_units[0], "bounds": BATTLE_BOUNDS,
				})


## 战斗结束：还原战斗内效果（含光环/羁绊），避免把加成写进跨回合快照。
func _end_battle_effects() -> void:
	if AURAS_ENABLED and _auras != null:
		_auras.remove_all()
	if sim != null:
		for r: BattleRule in sim.rules:
			if r is BloodRules:
				(r as BloodRules).clear_battle_effects(sim)
			elif r is VitalityRules:
				(r as VitalityRules).clear_battle_transforms(sim)
			elif r is EquipRules:
				(r as EquipRules).clear_battle_effects(sim)
			elif r is OrcRules:
				(r as OrcRules).clear_battle_effects(sim)
			elif r is HuntRules:
				(r as HuntRules).clear_battle_effects(sim)
			elif r is ArcaneRules:
				(r as ArcaneRules).clear_battle_effects(sim)
			elif r is ArrowRules:
				(r as ArrowRules).clear_battle_effects(sim)
			elif r is RuneRules:
				(r as RuneRules).clear_battle_effects(sim)
	if _resolver != null:
		_resolver.on_battle_end()
		_resolver.clear()


func _refresh_condition_mods() -> void:
	if _resolver != null:
		_resolver.refresh_conditions()


## BattleSim 事件出口：触发型效果 + 死亡时移除光环来源 + 幼体建视图。
func _on_sim_event(event: String, payload: Dictionary) -> void:
	if _resolver != null:
		_resolver.fire(event, payload)
	if event == "on_death":
		var dead: Variant = payload.get("owner", null)
		if AURAS_ENABLED and dead is BattleUnit and _auras != null:
			# 还会复生（等待复生）时保留光环，彻底倒下才移除。
			if sim == null or not sim.will_return(dead as BattleUnit):
				_auras.on_unit_died(dead as BattleUnit)
	elif event == "on_spawn":
		var child: Variant = payload.get("unit", payload.get("owner", null))
		if child is BattleUnit:
			var parent_v: Variant = payload.get("parent", null)
			if parent_v is BattleUnit:
				_spawn_parent_id[child] = (parent_v as BattleUnit).id
			_attach_spawned_unit_view(child as BattleUnit)
	elif event == "on_max_hp_gain":
		var gain_unit: Variant = payload.get("unit", null)
		var gain_amount := int(payload.get("amount", 0))
		if gain_unit is BattleUnit and gain_amount > 0 and _hud != null:
			_hud.add_hp_float(gain_unit as BattleUnit, gain_amount)
	elif event == "on_pay_blood":
		var pay_unit: Variant = payload.get("unit", payload.get("owner", null))
		var pay_amount := int(payload.get("amount", 0))
		if pay_unit is BattleUnit and pay_amount > 0 and _hud != null:
			_hud.add_blood_float(pay_unit as BattleUnit, pay_amount)
	elif event == "on_execute":
		var exec_target: Variant = payload.get("target", null)
		if exec_target is BattleUnit and _hud != null:
			_hud.add_execute_float(exec_target as BattleUnit)
	elif event == "on_backlash":
		var bl_unit: Variant = payload.get("unit", payload.get("owner", null))
		if bl_unit is BattleUnit and _hud != null:
			_hud.add_backlash_float(bl_unit as BattleUnit, int(payload.get("hp_loss", 0)),
				int(payload.get("absorbed", 0)))
	elif event == "on_arcane_heal":
		var ah_unit: Variant = payload.get("unit", null)
		var ah_amount := int(payload.get("amount", 0))
		if ah_unit is BattleUnit and ah_amount > 0 and _hud != null:
			_hud.add_arcane_heal_float(ah_unit as BattleUnit, ah_amount)
	elif event == "on_chain_cast":
		var cc_unit: Variant = payload.get("caster", payload.get("owner", null))
		if cc_unit is BattleUnit and _hud != null:
			_hud.add_chain_float(cc_unit as BattleUnit)
	elif event == "on_dodge":
		var dg_target: Variant = payload.get("target", payload.get("owner", null))
		if dg_target is BattleUnit and _hud != null:
			_hud.add_dodge_float(dg_target as BattleUnit)
	elif event == "on_root":
		var rt_unit: Variant = payload.get("unit", payload.get("target", payload.get("owner", null)))
		if rt_unit is BattleUnit and _hud != null:
			_hud.add_root_float(rt_unit as BattleUnit)
	elif event == "on_stun":
		var st_unit: Variant = payload.get("unit", null)
		if st_unit is BattleUnit and _hud != null:
			_hud.add_stun_float(st_unit as BattleUnit)
	elif event == "on_glove_gold":
		var gg_unit: Variant = payload.get("unit", payload.get("owner", null))
		var gg_amount := int(payload.get("amount", 0))
		if gg_unit is BattleUnit and _hud != null:
			_hud.add_glove_float(gg_unit as BattleUnit, gg_amount)
	elif event == "on_arrow_fired":
		var af_shooter: Variant = payload.get("attacker", payload.get("owner", null))
		var af_target: Variant = payload.get("target", null)
		if af_shooter is BattleUnit and af_target is BattleUnit and _hud != null:
			_hud.add_arrow_fired(af_shooter as BattleUnit, af_target as BattleUnit,
				int(payload.get("amount", 0)))
	elif event == "on_heavy_hit":
		var hh_target: Variant = payload.get("target", payload.get("owner", null))
		var hh_amount := int(payload.get("amount", 0))
		if hh_target is BattleUnit and _hud != null:
			_hud.add_heavy_float(hh_target as BattleUnit, hh_amount)
	elif event == "on_sweep":
		var sw_primary: Variant = payload.get("primary", payload.get("target", null))
		if sw_primary is BattleUnit and _hud != null:
			_hud.add_sweep_fx(sw_primary as BattleUnit)
	if _battle_sfx != null:
		_battle_sfx.on_event(event, payload)


func _orc_rule() -> OrcRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is OrcRules:
			return r as OrcRules
	return null


func _oath_rule() -> OathRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is OathRules:
			return r as OathRules
	return null


func _hunt_rule() -> HuntRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is HuntRules:
			return r as HuntRules
	return null


func _arcane_rule() -> ArcaneRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is ArcaneRules:
			return r as ArcaneRules
	return null


func _arrow_rule() -> ArrowRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is ArrowRules:
			return r as ArrowRules
	return null


func _equip_rule() -> EquipRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is EquipRules:
			return r as EquipRules
	return null


func _clause_rule() -> ClauseRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is ClauseRules:
			return r as ClauseRules
	return null


func _event_rule() -> EventRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is EventRules:
			return r as EventRules
	return null


func _monster_rule() -> MonsterRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is MonsterRules:
			return r as MonsterRules
	return null


func _rune_rule() -> RuneRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is RuneRules:
			return r as RuneRules
	return null


## 符文核心标记（界面/测试共用）：只在 4 矮人以上或有符文王冠时返回核心，否则 null。
func _rune_core_unit(side: int = 0) -> BattleUnit:
	if _run.is_battle() and sim != null:
		var rr := _rune_rule()
		if rr == null:
			return null
		var show := rr.double_attr(side) or rr.double_eff(side)
		if not show:
			return null
		var c := rr.core(side)
		if c != null and c.is_alive():
			return c
		return null
	if side != 0:
		return null
	var units: Array = []
	for u: BattleUnit in _units:
		if u != null and u.side == 0 and not u.summoned and not u.is_token and u.is_alive():
			units.append(u)
	if units.is_empty():
		return null
	var counts := SynergyCalculator.count_traits(units, DataLoader.table("characters"), _run.relics)
	var dc := int((counts["race"] as Dictionary).get("矮人", {}).get("count", 0))
	var has_crown := false
	for u2: BattleUnit in units:
		if u2.equips.has("EQP_076"):
			has_crown = true
			break
	if dc < 4 and not has_crown:
		return null
	return RuneRules.pick_core(units, 0)


const RUNE_AURA_DARK := Color(0.08, 0.04, 0.14, 0.92)
const RUNE_AURA_FILL := Color(0.62, 0.32, 0.92, 0.20)
const RUNE_AURA_COLOR := Color(0.78, 0.46, 1.0, 0.95)
const RUNE_AURA_INNER := Color(0.96, 0.88, 1.0, 0.92)


## 核心脚下符文光环：在角色下面、地面之上；按透视压扁的椭圆，紫罗兰色（区别于黄色选中圈与青色格线）。
func _draw_rune_aura() -> void:
	if _rune_aura_layer == null:
		return
	for s: int in [0, 1]:
		var core := _rune_core_unit(s)
		if core == null or not core.is_alive():
			continue
		var foot := _unit_ground_foot(core)
		var rx := 25.0 if core.footprint == 1 else 44.0
		var ry := rx * 0.42
		var c := foot + Vector2(0, -3)
		var pts := PackedVector2Array()
		var inner := PackedVector2Array()
		for i: int in 32:
			var ang := TAU * float(i) / 32.0
			pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
			inner.append(c + Vector2(cos(ang) * rx * 0.78, sin(ang) * ry * 0.78))
		_rune_aura_layer.draw_colored_polygon(pts, RUNE_AURA_FILL)
		var outline := pts.duplicate()
		outline.append(pts[0])
		_rune_aura_layer.draw_polyline(outline, RUNE_AURA_DARK, 5.0)
		_rune_aura_layer.draw_polyline(outline, RUNE_AURA_COLOR, 2.5)
		var inner_closed := inner.duplicate()
		inner_closed.append(inner[0])
		_rune_aura_layer.draw_polyline(inner_closed, RUNE_AURA_INNER, 1.0)
		# 四个方位的小符文刻点
		for k: int in 4:
			var a2 := TAU * float(k) / 4.0 + PI * 0.25
			var p := c + Vector2(cos(a2) * rx * 0.89, sin(a2) * ry * 0.89)
			var dia := PackedVector2Array([
				p + Vector2(0, -2.5), p + Vector2(2.5, 0), p + Vector2(0, 2.5), p + Vector2(-2.5, 0),
			])
			_rune_aura_layer.draw_colored_polygon(dia, RUNE_AURA_INNER)
			var dia_line := dia.duplicate()
			dia_line.append(dia[0])
			_rune_aura_layer.draw_polyline(dia_line, RUNE_AURA_DARK, 1.5)


## 矮人羁绊悬停：写出当前核心是谁。
func _rune_core_tooltip_line() -> String:
	var core := _rune_core_unit(0)
	if core == null:
		return "当前核心：无（需要 4 名矮人或符文王冠）"
	return "当前核心：%s（装备 %d 件）" % [_display_name(core), core.equips.size()]


## 奥术过半线：能连放的单位血条正中画 1px 竖线；生命过半亮，跌破变暗。
func _arcane_bar_state(u: BattleUnit) -> Dictionary:
	if u == null or sim == null or not _run.is_battle() or not u.is_alive():
		return {"visible": false, "bright": false}
	var rule := _arcane_rule()
	if rule == null or not rule.can_chain(u):
		return {"visible": false, "bright": false}
	return {"visible": true, "bright": float(u.hp) * 2.0 > float(u.max_hp)}


## 4 守卫档生效时，双方守卫都显示细誓言条。
func _oath_bar_state(u: BattleUnit) -> Dictionary:
	if u == null or sim == null or not _run.is_battle():
		return {"visible": false, "fraction": 0.0}
	var rule := _oath_rule()
	if rule == null or not rule.is_oath_active(u.side) or not rule.is_oath_bearer(u):
		return {"visible": false, "fraction": 0.0}
	return {"visible": true, "fraction": rule.oath_ratio(u)}


func _curse_rule() -> CurseRules:
	if sim == null:
		return null
	for r: BattleRule in sim.rules:
		if r is CurseRules:
			return r as CurseRules
	return null


## 当前单位诅咒层数（界面数字显示 / 测试查询）。
func _curse_stacks(u: BattleUnit) -> int:
	var rule := _curse_rule()
	if rule == null or u == null:
		return 0
	return rule.get_curse(u)


## 人族羁绊悬停：列出当前人族人数、档位与每项生效特长/数值。
func _human_talent_tooltip_lines() -> Array[String]:
	var lines: Array[String] = []
	var units: Array = []
	for u: BattleUnit in _units:
		if u != null and u.side == 0 and not u.summoned:
			units.append(u)
	var rule: HumanRules = null
	if sim != null:
		for r: BattleRule in sim.rules:
			if r is HumanRules:
				rule = r as HumanRules
				break
	if rule == null:
		rule = HumanRules.new()
	var pv := rule.preview_talents(units, 0, _run.relics)
	var tier := int(pv.get("tier", 0))
	if tier <= 0:
		return lines
	var human_mult := 1.0 if tier == 1 else (1.5 if tier == 2 else 2.0)
	var nonhuman_mult := 1.5 if tier == 3 else human_mult
	var entries: Array = pv.get("entries", [])
	lines.append("当前生效（%d 人族）" % int(pv.get("count", 0)))
	for raw: Variant in entries:
		var e: Dictionary = raw
		var kind := str(e.get("kind", ""))
		var base := float(e.get("base", 0.0))
		var human_text := HumanRules.format_talent_value(kind, base * human_mult)
		if absf(human_mult - nonhuman_mult) > 0.001:
			var non_num := HumanRules.format_talent_number(kind, base * nonhuman_mult)
			lines.append("%s：%s（非人族 %s）" % [str(e.get("name", "")), human_text, non_num])
		else:
			lines.append("%s：%s" % [str(e.get("name", "")), human_text])
	return lines


## 战斗结束：先还原效果 → RunState 结算 → 显示结算遮罩（快照已开战时拍，不再覆盖）。
func _finish_battle(win: bool) -> void:
	_close_forge()
	_equip_drag_id = ""
	_equip_drag_active = false
	# 战斗中可以拖备战席和商店；还没松手就结算时直接放回去。
	_reset_press()
	_settle_ms = Time.get_ticks_msec()
	var hunt_r := _hunt_rule()
	var hunt_pts := 0
	var hunt_bounty := 0
	if hunt_r != null:
		hunt_pts = hunt_r.battle_points(0)
		if hunt_r.bounty_enabled:
			hunt_bounty = hunt_r.bounty_gold(0)
	var arcane_r := _arcane_rule()
	var surcharge_gold := 0
	if arcane_r != null:
		surcharge_gold = arcane_r.surcharge_gold(0)
	# 点金手套 / 速胜奖：必须在 _end_battle_effects 清空状态之前取出。
	var equip_r := _equip_rule()
	var glove_gold := 0
	if equip_r != null:
		glove_gold = equip_r.glove_gold(0)
	var arrow_r := _arrow_rule()
	var swift_gold := 0
	if arrow_r != null and sim != null:
		swift_gold = arrow_r.swift_gold(0, win, sim.tick)
	var rune_r := _rune_rule()
	var property_gold := 0
	if rune_r != null and not win and rune_r.property_insurance_enabled:
		property_gold = rune_r.property_payout(0)
	var clause_r := _clause_rule()
	var life_gold := clause_r.life_gold() if clause_r != null else 0
	# 战后写回永久生命快照（战吼 perm_hp / 巨人之血 perm_hp_relic），再清掉变身等临时效果
	VitalityRules.write_back_snapshots(_player_board, _units, _run.relics.has("REL_005"))
	# 上过场的，事件代价算付完了；没上场的还留着。
	for snap: Dictionary in _player_board:
		snap["next_hp_cut"] = 0
		snap["next_silence"] = false
	var event_r := _event_rule()
	var report := {"ticks": sim.tick if sim != null else 0,
		"leader_alive": event_r != null and event_r.leader_alive(sim)}
	# 战斗中推迟的三合一在发奖励之前补上，和结算结果一起存一次档；没存成就从开战重打，不会合两次。
	var merged := _merge_after_battle()
	_run.board = _player_board.duplicate(true)
	if _run.run_flow:
		_accumulate_run_damage()
	_end_battle_effects()
	_remove_summoned_units()
	_clear_jump_fx()
	var settle: Dictionary
	if _run.run_flow:
		var opt := _run.current_option()
		settle = _run.settle_round(win, str(opt.get("type", "battle")), int(opt.get("reward_gold", 0)), report)
		settle["timeout"] = sim != null and sim.tick >= BattleSim.MAX_TICKS and not sim.is_over()
	else:
		settle = _run.settle_round(win, "battle")
	if not merged.is_empty():
		settle["merged"] = merged
	if hunt_bounty > 0:
		_run.gain(hunt_bounty)
		settle["bounty"] = hunt_bounty
		settle["gold_after"] = _run.gold
	if surcharge_gold > 0:
		_run.gain(surcharge_gold)
		settle["surcharge"] = surcharge_gold
		settle["gold_after"] = _run.gold
	if glove_gold > 0:
		_run.gain(glove_gold)
		settle["glove"] = glove_gold
		settle["gold_after"] = _run.gold
	if swift_gold > 0:
		_run.gain(swift_gold)
		settle["swift"] = swift_gold
		settle["gold_after"] = _run.gold
	if property_gold > 0:
		_run.gain(property_gold)
		settle["property_insurance"] = property_gold
		settle["gold_after"] = _run.gold
	if life_gold > 0:
		_run.gain(life_gold)
		settle["life_insurance"] = life_gold
		settle["gold_after"] = _run.gold
	if _run.hunt_ledger_signed:
		var res := _run.add_hunt_points(hunt_pts)
		settle["hunt_added"] = int(res.get("added", 0)) if not res.is_empty() else 0
		settle["hunt_total"] = _run.hunt_points
		settle["hunt_rewards"] = res.get("rewards", []) if not res.is_empty() else []
		if _run.run_flow:
			settle["gold_after"] = _run.gold
	_run.last_settle = settle
	_result_text = _settle_text(settle)
	_sfx_play("victory" if win else "defeat")
	_update_visuals()
	queue_redraw()
	_save_run()


## 本局累计伤害：我方每人 damage_dealt；杂兵不算，分裂幼体算回本体 id。
func _accumulate_run_damage() -> void:
	for u: BattleUnit in _units:
		if u.side != 0 or u.is_token:
			continue
		var id := u.id
		if u.summoned:
			var pid := str(_spawn_parent_id.get(u, ""))
			if pid != "":
				id = pid
		_run.damage_by_id[id] = int(_run.damage_by_id.get(id, 0)) + u.damage_dealt


## 战斗结束清理场上召唤物（幼体），保持 _units/_views/sim.units 对齐。
func _remove_summoned_units() -> void:
	var i := _units.size() - 1
	while i >= 0:
		var u: BattleUnit = _units[i]
		if u != null and u.summoned:
			if sim != null:
				sim.units.erase(u)
			if i < _views.size():
				var v: Node2D = _views[i]
				if is_instance_valid(v):
					v.queue_free()
				_views.remove_at(i)
			_units.remove_at(i)
			_move_anim.erase(u)
			_run_views.erase(u)
			_anim_seq.erase(u)
			_anim_anchor.erase(u)
		i -= 1


## 给 sim 生成的新单位（分裂幼体）建视图，并同步所有平行容器；
## 注意：sim.units 已由 BattleSim 加入该单位，这里只追加 _units，绝不重复 sim.add_unit。
func _attach_spawned_unit_view(u: BattleUnit) -> void:
	if u == null or _units.has(u):
		return
	_units.append(u)
	var v: Node2D
	if u.is_token or u.id.begins_with("MON_"):
		# 战帮杂兵和怪物召来的小怪：原图按 75% 缩小 + 最近邻，和正常单位区分。
		var gtex := _icon_tex("goblin" if u.is_token else _icon_key(u.id))
		if gtex != null:
			var tspr := Sprite2D.new()
			tspr.texture = gtex
			tspr.centered = true
			tspr.scale = Vector2(0.75, 0.75)
			tspr.flip_h = u.side == 1
			tspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tspr.z_index = 1
			_units_root.add_child(tspr)
			v = tspr
		else:
			v = Node2D.new()
			_units_root.add_child(v)
		_views.append(v)
		_move_anim.erase(u)
		queue_redraw()
		return
	var key := _icon_key(u.id)
	var tex := _icon_tex(key)
	if tex != null:
		var spr := _new_char_sprite(tex)
		spr.flip_h = u.side == 1
		_units_root.add_child(spr)
		v = spr
		if key == "knight":
			_add_run_sprite(u)
	else:
		v = Node2D.new()
		_units_root.add_child(v)
	if v is AnimatedSprite2D:
		_anim_seq[v] = {"atk": u.attack_seq, "cast": u.cast_seq}
	_views.append(v)
	_move_anim.erase(u)
	queue_redraw()


## 记录我方上阵单位（含已阵亡），下一回合按满血重建。
func _snapshot_player_board() -> void:
	_player_board.clear()
	for u: BattleUnit in _units:
		if u.side != 0 or u.summoned or u.is_token:
			continue
		var card: Dictionary = _card_by_id.get(u.id, {})
		_player_board.append({
			"id": u.id,
			"tex": String(card.get("tex", "knight")),
			"x": u.x,
			"y": u.y,
			"star": u.star,
			"equips": u.equips.duplicate(),
			"perm_hp": u.perm_hp,
			"perm_hp_relic": u.perm_hp_relic,
			"next_hp_cut": u.next_hp_cut,
			"next_silence": u.next_silence,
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


## 正式流程存档总入口：准备阶段先拍棋盘快照；save_path 为空只做快照；内容没变不写。
func _save_run() -> bool:
	if not _run.run_flow:
		return true
	if _run.phase == RunState.Phase.CHOOSE or _run.phase == RunState.Phase.PREPARE:
		_snapshot_player_board()
	if save_path == "" or _save_cleared:
		return true
	var json := RunSave.to_json(_run)
	if json == _last_saved_json:
		return true
	if not RunSave.write(_run, save_path):
		_show_hint(RunFlowText.HINT_SAVE_FAIL)
		return false
	_last_saved_json = json
	return true


## 结算读档时上一场赢了：把场上的对手视图/单位清掉（输了保留）。
func _remove_foe_units() -> void:
	var i := _units.size() - 1
	while i >= 0:
		var u: BattleUnit = _units[i]
		if u != null and u.side == 1:
			if sim != null:
				sim.units.erase(u)
			if i < _views.size():
				var v: Node2D = _views[i]
				if is_instance_valid(v):
					_anim_seq.erase(v)
					_anim_anchor.erase(v)
					v.queue_free()
				_views.remove_at(i)
			var rv: Variant = _run_views.get(u, null)
			if rv is Node2D and is_instance_valid(rv as Node2D):
				(rv as Node2D).queue_free()
			_run_views.erase(u)
			_move_anim.erase(u)
			_jump_arc.erase(u)
			_jump_fade.erase(u)
			_spawn_parent_id.erase(u)
			_units.remove_at(i)
		i -= 1
	_update_visuals()


func _settle_text(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	var win := bool(s.get("win", false))
	var lines := PackedStringArray()
	if _run.run_flow:
		var opt := _run.current_option()
		var enc := RunRoute.encounter(str(opt.get("encounter", "")))
		var tier := str(opt.get("tier", RunRoute.TIER_NORMAL))
		var tier_name := RunFlowText.ROUTE_TIER_NORMAL
		if tier == RunRoute.TIER_ELITE:
			tier_name = RunFlowText.ROUTE_TIER_ELITE
		elif tier == RunRoute.TIER_HARD:
			tier_name = RunFlowText.ROUTE_TIER_HARD
		elif tier == RunRoute.TIER_BOSS:
			tier_name = RunFlowText.ROUTE_TIER_BOSS
		var total := RunRoute.cell_count(_run.stage)
		lines.append(RunFlowText.SETTLE_HEADER % [_run.cell, total,
			RunFlowText.SETTLE_WIN if win else RunFlowText.SETTLE_LOSE,
			str(enc.get("name_zh", "")), tier_name])
		if bool(s.get("timeout", false)):
			lines.append(RunFlowText.SETTLE_TIMEOUT)
		var reward_n := int(s.get("reward_gold", 0))
		if win and reward_n > 0:
			if tier == RunRoute.TIER_HARD:
				lines.append(RunFlowText.SETTLE_HARD_BONUS % reward_n)
			else:
				lines.append(RunFlowText.SETTLE_SIGN_ON_BONUS % reward_n)
	else:
		lines.append("第 %d 回合 · %s" % [int(s.get("round", 0)), "胜利" if win else "失败"])
	lines.append("基础收入 +%d    利息 +%d    事件 +%d" % [
		int(s.get("base", 0)), int(s.get("interest", 0)), int(s.get("event", 0))])
	var comp := int(s.get("compensation", 0))
	if comp > 0:
		lines.append("保险赔付 +%d" % comp)
	lines.append("金币 %d → %d" % [int(s.get("gold_before", 0)), int(s.get("gold_after", 0))])
	var glove_n := int(s.get("glove", 0))
	if glove_n > 0:
		lines.append("点金手套 +%d 金" % glove_n)
	var swift_n := int(s.get("swift", 0))
	if swift_n > 0:
		lines.append("速胜奖 +%d 金" % swift_n)
	var prop_n := int(s.get("property_insurance", 0))
	if prop_n > 0:
		lines.append("财产险 +%d 金" % prop_n)
	var life_n := int(s.get("life_insurance", 0))
	if life_n > 0:
		lines.append(RunFlowText.SETTLE_LIFE % life_n)
	var bounty_n := int(s.get("bounty", 0))
	if bounty_n > 0:
		lines.append(RunFlowText.SETTLE_BOUNTY % bounty_n)
	var surcharge_n := int(s.get("surcharge", 0))
	if surcharge_n > 0:
		lines.append(RunFlowText.SETTLE_SURCHARGE % surcharge_n)
	var xp := int(s.get("xp", 0))
	if xp > 0:
		lines.append("节点经验 +%d（Lv%d）" % [xp, int(s.get("level_after", 1))])
	lines.append("剩余保险 %d" % _run.insurance)
	var merged: Variant = s.get("merged", [])
	if merged is Array and not (merged as Array).is_empty():
		var names := PackedStringArray()
		for raw_m: Variant in (merged as Array):
			var m: Dictionary = raw_m
			names.append("%s %d 星" % [str(DataLoader.get_character(str(m.get("id", ""))).get("name_zh", "")),
				int(m.get("star", 1))])
		lines.append(RunFlowText.SETTLE_MERGED % "、".join(names))
	var reward := str(s.get("equip_reward", ""))
	if reward != "":
		lines.append("获得装备：%s" % _equip_name(reward))
	var extras: Variant = s.get("extra_equips", [])
	if extras is Array:
		for raw_id: Variant in (extras as Array):
			var extra_id := str(raw_id)
			if extra_id != "":
				lines.append(RunFlowText.SETTLE_EXTRA_EQUIP % _equip_name(extra_id))
	var cores := int(s.get("cores", 0))
	if cores > 0:
		lines.append(RunFlowText.SETTLE_CORES % cores)
	var reward_choices := int(s.get("reward_choices", 0))
	if reward_choices > 0:
		lines.append(RunFlowText.SETTLE_REWARD_CHOICES % reward_choices)
	for bet: Dictionary in s.get("bets", []):
		var bet_name := str(RunEvents.row(str(bet["event"])).get("name_zh", ""))
		lines.append(RunFlowText.SETTLE_BET_WON % [bet_name, RunEvents.bet_prize(bet)] if bool(bet["won"])
			else RunFlowText.SETTLE_BET_LOST % [bet_name, RunEvents.bet_goal(bet)])
	var hunt_rewards: Variant = s.get("hunt_rewards", [])
	if _run.run_flow and int(s.get("hunt_added", 0)) > 0:
		lines.append(RunFlowText.SETTLE_HUNT_POINTS % [int(s["hunt_added"]), int(s.get("hunt_total", 0))])
		for rw: Dictionary in hunt_rewards:
			if str(rw.get("kind", "")) == "gold":
				lines.append(RunFlowText.SETTLE_HUNT_GOLD % int(rw.get("amount", 0)))
			elif str(rw.get("kind", "")) == "relic":
				lines.append(RunFlowText.SETTLE_HUNT_RELIC % str(RunRelics.row(str(rw.get("id", ""))).get("name_zh", "")))
	if hunt_rewards is Array:
		for raw_rw: Variant in (hunt_rewards as Array):
			if raw_rw is Dictionary and str((raw_rw as Dictionary).get("kind", "")) == "equipment":
				lines.append(RunFlowText.SETTLE_HUNT_CHOICE % str((raw_rw as Dictionary).get("rarity", "优质")))
	if bool(s.get("relic_choice", false)):
		lines.append(RunFlowText.SETTLE_RELIC_CHOICE)
	if bool(s.get("clause_choice", false)):
		lines.append(RunFlowText.SETTLE_CLAUSE_CHOICE)
	if _run.is_game_over():
		lines.append("保险耗尽，已出局。")
	return "\n".join(lines)


func _continue_after_settle() -> void:
	_sfx_ui("ui_click")
	if _run.is_game_over():
		_run.pending_rewards.clear()
		if _run.run_flow:
			_open_run_end()
		else:
			_restart_run()
		return
	if not _run.pending_rewards.is_empty():
		_open_pending_reward()
		return
	_proceed_after_settle()


func _proceed_after_settle() -> void:
	if _run.run_flow:
		if _run.is_game_over():
			_open_run_end()
			return
		if not _run.leave_node():
			return
		if _run.is_run_over():
			_open_run_end()
			return
		_start()
		_roll_shop()
		_enter_prepare()
		_open_route_panel()
		_save_run()
		return
	if _run.is_game_over():
		_restart_run()
		return
	if not _run.advance_round():
		return
	_start()
	_roll_shop()
	_enter_prepare()


func _equip_tag(id: String) -> String:
	var row: Dictionary = DataLoader.get_equipment(id)
	var tag := str(row.get("rarity", ""))
	var school := GearRules.school_of(id)
	if school != "":
		tag += " · 适合 " + GearRules.school_label(school)
	elif GearRules.tier_of(id) == "proto":
		tag = str(row.get("name_zh", tag))
	return tag


func _open_pending_reward() -> void:
	if _run.pending_rewards.is_empty() or _choice_panel == null:
		return
	var reward: Dictionary = _run.pending_rewards[0]
	match RunState.reward_type(reward):
		RunState.REWARD_RELIC:
			_open_relic_reward(reward)
			return
		RunState.REWARD_CLAUSE:
			_open_clause_reward(reward)
			return
	var rarity := str(reward.get("rarity", "优质"))
	var cards: Array = []
	var raw_options: Variant = reward.get("options", [])
	if raw_options is Array:
		for raw_id: Variant in (raw_options as Array):
			if not DataLoader.get_equipment(str(raw_id)).is_empty():
				cards.append(_equip_card(str(raw_id)))
	if cards.is_empty():
		return
	var title_fmt := RunFlowText.CHOICE_REWARD_TITLE
	match str(reward.get("source", "")):
		"hunt":
			title_fmt = RunFlowText.CHOICE_HUNT_TITLE
		"event":
			title_fmt = RunFlowText.CHOICE_EVENT_TITLE
	var title := title_fmt % [rarity, cards.size()]
	var skip_text := "" if RunState.must_pick(reward) else RunFlowText.CHOICE_SKIP % int(
		reward.get("skip_gold", Economy.GEAR_REWARD_SKIP_GOLD))
	_choice_panel.open(title, cards, skip_text)
	queue_redraw()


func _equip_card(id: String) -> Dictionary:
	var row: Dictionary = DataLoader.get_equipment(id)
	return {
		"icon_row": row,
		"name": str(row.get("name_zh", id)),
		"color": _hud._equip_color(row) if _hud != null else Color("f4ead6"),
		"tag": _equip_tag(id),
		"body": _equip_tooltip_text(row),
	}


func _open_relic_reward(reward: Dictionary) -> void:
	var cards: Array = []
	for id: String in reward["options"]:
		cards.append({
			"badge": RunRelics.icon_char(id),
			"name": str(RunRelics.row(id).get("name_zh", id)),
			"color": RELIC_COLOR,
			"tag": _fits_text(RunRelics.fits(id)),
			"body": str(RunRelics.row(id).get("effect_zh", "")),
		})
	_choice_panel.open(RunFlowText.CHOICE_RELIC_TITLE % cards.size(), cards,
		RunFlowText.CHOICE_SKIP % int(reward.get("skip_gold", 0)))
	queue_redraw()


## 条款必须选 1 条：不给跳过按钮。
func _open_clause_reward(reward: Dictionary) -> void:
	var cards: Array = []
	for id: String in reward["options"]:
		var clause := RunClauses.row(id)
		var sign_gold := int(clause.get("sign_gold", 0))
		cards.append({
			"badge": str(clause.get("name_zh", "")).left(1),
			"name": str(clause.get("name_zh", id)),
			"color": _clause_color(id),
			"tag": _fits_text(clause.get("fits", [])),
			"body": str(clause.get("effect_zh", "")),
			"bonus": "" if sign_gold <= 0 else RunFlowText.CLAUSE_SIGN_GOLD % sign_gold,
		})
	_choice_panel.open(RunFlowText.CHOICE_CLAUSE_TITLE % cards.size(), cards, "")
	queue_redraw()


func _fits_text(fits: Array) -> String:
	return RunFlowText.FITS_ANY if fits.is_empty() else RunFlowText.FITS % " / ".join(PackedStringArray(fits))


func _clause_color(id: String) -> Color:
	return CLAUSE_GOLD_COLOR if str(RunClauses.row(id).get("kind", "")) == RunClauses.KIND_GOLD else CLAUSE_BATTLE_COLOR


func _on_reward_chosen(index: int) -> void:
	if _run.is_visit_open():
		_on_visit_chosen(index)
		return
	if _run.pending_rewards.is_empty() or _choice_panel == null:
		return
	var id := _run.claim_reward(index)
	if id == "":
		return
	_sfx_ui("ui_buy")
	_choice_panel.close()
	_save_run()
	if not _run.pending_rewards.is_empty():
		_open_pending_reward()
		return
	_proceed_after_settle()


func _on_reward_skipped() -> void:
	if _run.is_visit_open():
		_on_visit_skipped()
		return
	if _run.pending_rewards.is_empty() or _choice_panel == null:
		return
	var amount := _run.skip_reward()
	if amount <= 0:
		return
	_sfx_ui("ui_buy")
	_choice_panel.close()
	_save_run()
	if not _run.pending_rewards.is_empty():
		_open_pending_reward()
		return
	_proceed_after_settle()


func _restart_run() -> void:
	if _run.run_flow:
		_run.start_flow(randi())
		_player_board.clear()
		_has_board_snapshot = false
		_save_cleared = false
		_last_saved_json = ""
		if _run_end != null:
			_run_end.close()
		_run.init_card_pool(_shop_pool)
		_roll_shop(true)
		_start()
		_enter_prepare()
		_open_route_panel()
		_save_run()
		return
	_run.reset()
	_player_board.clear()
	_has_board_snapshot = false
	if TRIAL_IDS.has(_trial_bd):
		_apply_trial_setup()
	_run.init_card_pool(_shop_pool)
	_start()
	_roll_shop(true)
	_enter_prepare()


## 选定去处：重建战场（对手由状态生成；不打架的去处不放对手）→ 准备阶段 → 收起选路面板。
func _on_route_chosen(i: int) -> void:
	if not _run.run_flow:
		return
	if not _run.choose_option(i):
		_sfx_ui("ui_error")
		return
	_sfx_ui("ui_click")
	_board_view.clear_selected()
	_start()
	_enter_prepare()
	if _route_panel != null:
		_route_panel.close()
	_open_quiet_panel()
	queue_redraw()
	_save_run()


## 不打架的去处：打开对应的面板；事件和休息处选过就不再打开。
func _open_quiet_panel() -> void:
	if _run.is_gear_shop() and _gear_shop_panel != null:
		_gear_shop_panel.open_panel()
	elif _run.is_visit_open():
		_open_visit_panel()


func _on_gear_shop_leave() -> void:
	if not _run.is_gear_shop():
		return
	_sfx_ui("ui_click")
	_snapshot_player_board()
	if not _run.leave_gear_shop():
		return
	_after_quiet_leave()


func _on_visit_leave() -> void:
	if _run.is_visit_open():
		_error_hint(RunFlowText.VISIT_PICK_FIRST)
		return
	_sfx_ui("ui_click")
	_snapshot_player_board()
	if not _run.leave_visit():
		return
	_after_quiet_leave()


func _after_quiet_leave() -> void:
	if _gear_shop_panel != null:
		_gear_shop_panel.close()
	if _run.is_run_over():
		_open_run_end()
		return
	_start()
	_roll_shop()
	_enter_prepare()
	_open_route_panel()
	_save_run()


# ---------------------------------------------------------------------------
# 事件 / 休息处
# ---------------------------------------------------------------------------

func _open_visit_panel() -> void:
	if _choice_panel == null or not _run.is_visit_open():
		return
	var title := RunFlowText.ROUTE_REST_TITLE
	if _run.is_event():
		title = str(RunEvents.row(_event_id()).get("name_zh", ""))
	var skip := RunFlowText.VISIT_LEAVE
	if not _visit_pick.is_empty() and not bool(_visit_pick["make"]):
		var picking := _run.event_choices()[int(_visit_pick["choice"])]
		_choice_panel.open_prompt("%s：%s" % [picking["title"], picking["text"]], _pick_text(picking),
			RunFlowText.PICK_MAKE if picking.has("remake") else RunFlowText.PICK_OK,
			_visit_pick["unit"] != null or str(_visit_pick["gear"]) != "")
		queue_redraw()
		return
	if not _visit_pick.is_empty():
		title = RunFlowText.PICK_MAKE_TITLE % _equip_name(str(_visit_pick["gear"]))
		skip = RunFlowText.VISIT_BACK
	elif _visit_unit_choice >= 0:
		title = RunFlowText.VISIT_PICK_UNIT
		skip = RunFlowText.VISIT_BACK
	elif _run.is_event() and not RunEvents.can_leave(_event_id()):
		skip = ""
	_choice_panel.open(title, _visit_cards(), skip,
		RunFlowText.VISIT_INCOME % int(_run.gear_visit.get("gold", 0)),
		RunFlowText.VISIT_COLLAPSED, false)
	queue_redraw()


func _event_id() -> String:
	return str(_run.current_option().get("event", ""))


## 买卖、换装备以后，能不能选会变，卡片跟着更新。
func _refresh_visit_panel() -> void:
	if not _run.is_visit_open() or _choice_panel == null or not _choice_panel.visible:
		return
	if not _visit_pick.is_empty():
		# 选中的人被卖掉、装备被穿走或锻造掉了：回到还没选的样子。
		var i := int(_visit_pick["choice"])
		if _visit_pick["unit"] != null and not _run.event_targets(i, _units).has(_visit_pick["unit"]):
			_visit_pick["unit"] = null
		if str(_visit_pick["gear"]) != "" and _run.event_gear_reason(i, _visit_pick["gear"]) != "":
			_visit_pick["gear"] = ""
			_visit_pick["make"] = false
		if not bool(_visit_pick["make"]):
			_open_visit_panel()
			return
	_choice_panel.set_cards(_visit_cards())


## 提示条第二行：还没选就说点哪里，选了就说选了谁、会怎样。
func _pick_text(choice: Dictionary) -> String:
	if RunEvents.needs_gear(choice):
		if str(_visit_pick["gear"]) != "":
			return RunFlowText.PICK_CHOSEN % _equip_name(str(_visit_pick["gear"]))
		return RunFlowText.PICK_GEAR % ("优质" if RunEvents.gear_tier(choice) == "quality" else "基础")
	var u: BattleUnit = _visit_pick["unit"]
	if u == null:
		return RunFlowText.PICK_UNIT_BOARD if RunEvents.only_on_board(choice) else RunFlowText.PICK_UNIT
	var parts := PackedStringArray([RunFlowText.PICK_CHOSEN % (RunFlowText.PICK_UNIT_NAME % [_display_name(u), u.star])])
	if choice.has("cost_unit"):
		parts.append(RunFlowText.PICK_LOSE)
	if choice.has("unit_star_up"):
		parts.append(RunFlowText.PICK_STAR % (u.star + 1))
	if choice.has("unit_perm_hp"):
		parts.append(str(RunEvents.TEXT_FORMS["unit_perm_hp"]) % int(choice["unit_perm_hp"]))
	if choice.has("unit_hp_cut"):
		parts.append(RunFlowText.PICK_NEXT % (str(RunEvents.TEXT_FORMS["unit_hp_cut"]) % (u.next_hp_cut + int(choice["unit_hp_cut"]))))
	if choice.has("unit_silence"):
		parts.append(RunFlowText.PICK_NEXT % str(RunEvents.TEXT_WORDS["unit_silence"]))
	return "，".join(parts)


## 选目标时点场上、备战席或背包；点到能选的东西返回 true，不再当成拖动。
func _pick_click(pos: Vector2) -> bool:
	var i := int(_visit_pick["choice"])
	var choice := _run.event_choices()[i]
	var reason := ""
	if RunEvents.needs_gear(choice):
		var row := _inventory_row_at(pos)
		if row.is_empty():
			return false
		reason = _run.event_gear_reason(i, str(row["id"]))
		if reason == "":
			_visit_pick["gear"] = str(row["id"])
	else:
		var u := _unit_at_screen(pos)
		if u == null:
			u = _bench_unit_at_screen(pos)
		if u == null or u.side != 0:
			return false
		reason = RunEvents.unit_reason(choice, u, _units.has(u))
		if reason == "":
			_visit_pick["unit"] = u
	if reason != "":
		_error_hint(reason)
		return true
	_sfx_ui("ui_click")
	_open_visit_panel()
	return true


func _on_pick_confirmed() -> void:
	if _visit_pick.is_empty():
		return
	var i := int(_visit_pick["choice"])
	var choice := _run.event_choices()[i]
	if (_visit_pick["unit"] == null and RunEvents.needs_unit(choice)) \
			or (str(_visit_pick["gear"]) == "" and RunEvents.needs_gear(choice)):
		_error_hint(_pick_text(choice))
		return
	if choice.has("remake"):
		_snapshot_player_board()
		_visit_pick["make"] = true
		_sfx_ui("ui_click")
		_open_visit_panel()
		return
	_claim_visit(i, 0, _visit_pick)


func _claim_visit(i: int, unit_pick: int = 0, pick: Dictionary = {}) -> void:
	var lost: BattleUnit = pick.get("unit", null) if _run.event_choices()[i].has("cost_unit") else null
	var reason := _run.claim_event(i, unit_pick, pick, _units)
	if reason != "":
		_error_hint(reason)
		return
	if lost != null and _units.has(lost):
		_remove_board_unit(lost)
	_try_merge_all()
	_update_visuals()
	_finish_visit()


func _visit_cards() -> Array:
	if _run.is_rest():
		return _rest_cards()
	var cards: Array = []
	if not _visit_pick.is_empty():
		var picking := int(_visit_pick["choice"])
		for id: String in _run.event_remakes(picking, str(_visit_pick["gear"])):
			cards.append(_with_reason(_equip_card(id), _run.event_choice_reason(picking, _units)))
		return cards
	if _visit_unit_choice >= 0:
		var star := int(_run.event_choices()[_visit_unit_choice].get("gain_star", 1))
		for id: String in _run.event_unit_ids(_visit_unit_choice):
			cards.append(_with_reason(_unit_card(id, star), _run.event_choice_reason(_visit_unit_choice, _units)))
		return cards
	for i in _run.event_choices().size():
		cards.append(_with_reason(_event_card(i), _run.event_choice_reason(i, _units)))
	return cards


## 选不了的卡片变灰，并写明原因。
func _with_reason(card: Dictionary, reason: String) -> Dictionary:
	if reason != "":
		card["disabled"] = true
		card["note"] = RunFlowText.VISIT_CHOICE_NOW % reason
	return card


## 事件选项：标题 + 花什么得什么 + 得到的东西有什么用。
func _event_card(index: int) -> Dictionary:
	var choice := _run.event_choices()[index]
	var card := {
		"name": str(choice.get("title", "")),
		"badge": str(choice.get("title", "")).left(1),
		"color": Color("f4ead6"),
		"body": str(choice.get("text", "")),
	}
	var details := PackedStringArray()
	var equips: Array = choice.get("gain_equips", [])
	if not equips.is_empty():
		# 有转职原型时，图标和颜色用原型的，再写明两件能做成什么。
		var row: Dictionary = DataLoader.get_equipment(str(equips[0]))
		card.erase("badge")
		card["icon_row"] = row
		card["color"] = _hud._equip_color(row)
		if equips.size() == 2 and GearRules.pair_kind(str(equips[0]), str(equips[1])) == "transform":
			var names := PackedStringArray()
			for id: String in GearRules.pair_pool(str(equips[0]), str(equips[1])):
				names.append(_equip_name(id))
			card["tag"] = RunFlowText.VISIT_TAG_PROTO
			details.append(RunFlowText.VISIT_FORGES_INTO % "、".join(names))
		else:
			card["tag"] = _equip_tag(str(equips[0]))
			for id: Variant in equips:
				details.append(_equip_tooltip_text(DataLoader.get_equipment(str(id))))
	if choice.has("gain_relic"):
		var relic := str(choice["gain_relic"])
		card["badge"] = RunRelics.icon_char(relic)
		card["color"] = RELIC_COLOR
		card["tag"] = RunFlowText.VISIT_TAG_RELIC % _fits_text(RunRelics.fits(relic))
		details.append(str(RunRelics.row(relic).get("effect_zh", "")))
	if RunEvents.only_on_board(choice):
		details.append(RunFlowText.VISIT_STICKY)
	if str(choice.get("bet", "")) == RunEvents.BET_LEADER:
		var leader := RunEvents.leader(_units)
		if leader != null:
			details.append(RunFlowText.VISIT_LEADER % _display_name(leader))
	if choice.has("sign_ledger"):
		details.append(RunFlowText.VISIT_LEDGER % [" / ".join(PackedStringArray(RunState.HUNT_THRESHOLDS_FLOW.map(
			func(n: int) -> String: return str(n)))), RunState.HUNT_GOLD_REWARD,
			RunRelics.row(RunState.HUNT_RELIC_ID).get("name_zh", "")])
	var units := _run.event_unit_ids(index)
	if not units.is_empty():
		card["tag"] = RunFlowText.VISIT_TAG_UNIT
	if units.size() > 1:
		details.append(RunFlowText.VISIT_UNITS % "、".join(PackedStringArray(units.map(func(id: String) -> String:
			return str(DataLoader.get_character(id).get("name_zh", id))))))
	if units.size() == 1:
		var unit := _unit_card(str(units[0]), int(choice.get("gain_star", 1)))
		card["color"] = unit["color"]
		card["tex"] = unit["tex"]
		details.append(str(unit["body"]))
	if not details.is_empty():
		card["body"] = "%s\n\n%s" % [card["body"], "\n".join(details)]
	return card


func _unit_card(id: String, star: int) -> Dictionary:
	var row: Dictionary = DataLoader.get_character(id)
	var stats := _trial_snapshot_stats(row, star)
	var skill: Dictionary = DataLoader.get_skill(str(row.get("skill_id", "")))
	var lines := PackedStringArray(["%s / %s · %d 星" % [row.get("race", ""), row.get("class", ""), star],
		RunFlowText.ROUTE_TOOLTIP_STATS % [stats["hp"], stats["atk"], stats["def"]]])
	if not skill.is_empty():
		lines.append(RunFlowText.VISIT_UNIT_SKILL % [skill.get("name_zh", ""), skill.get("desc_zh", "")])
	return {
		"name": str(row.get("name_zh", id)),
		"color": PixelCanvas960.RARITY_COLORS.get(str(row.get("rarity", "")), Color("f4ead6")),
		"body": "\n".join(lines),
		"tex": _shop_textures.get(str(row.get("icon", "")), null),
	}


func _rest_cards() -> Array:
	var next := _run.xp_to_next_level()
	var train := RunFlowText.REST_TRAIN_BODY % Economy.REST_XP
	if next > 0:
		train += "\n\n" + RunFlowText.REST_TRAIN_NEXT % [_run.level, next - _run.exp]
	return [
		_with_reason({"name": RunFlowText.REST_REPAIR, "badge": "保", "color": CLAUSE_GOLD_COLOR,
			"body": RunFlowText.REST_REPAIR_BODY % [Economy.INSURANCE_REPAIR_MAX,
				maxi(0, Economy.INSURANCE_REPAIR_MAX - _run.insurance_repairs)]}, _run.repair_reason()),
		_with_reason({"name": RunFlowText.REST_FORGE, "badge": "锻", "color": CLAUSE_BATTLE_COLOR,
			"body": RunFlowText.REST_FORGE_BODY}, _run.rest_forge_reason()),
		_with_reason({"name": RunFlowText.REST_TRAIN, "badge": "练", "color": Color("83c95c"),
			"body": train}, _run.train_reason()),
	]


func _on_visit_chosen(index: int) -> void:
	if _run.is_rest():
		_on_rest_chosen(index)
		return
	if not _visit_pick.is_empty():
		var picking := int(_visit_pick["choice"])
		var gear := str(_visit_pick["gear"])
		_claim_visit(picking, 0, {"gear": gear, "make": _run.event_remakes(picking, gear)[index]})
		return
	var choice_i := _visit_unit_choice if _visit_unit_choice >= 0 else index
	var reason := _run.event_choice_reason(choice_i, _units)
	if reason != "":
		_error_hint(reason)
		return
	# 能招的不止 1 名时，先挑人再付钱；可以返回。
	if _visit_unit_choice < 0 and _run.event_unit_ids(index).size() > 1:
		_visit_unit_choice = index
		_sfx_ui("ui_click")
		_open_visit_panel()
		return
	var choice := _run.event_choices()[choice_i]
	if RunEvents.needs_unit(choice) or RunEvents.needs_gear(choice):
		_visit_pick = {"choice": choice_i, "unit": null, "gear": "", "make": false}
		_close_info()
		_sfx_ui("ui_click")
		_open_visit_panel()
		return
	_claim_visit(choice_i, index if _visit_unit_choice >= 0 else 0)


func _on_rest_chosen(index: int) -> void:
	var reason := ""
	match index:
		0:
			reason = _run.rest_repair()
		1:
			reason = _run.rest_forge_reason()
			if reason == "":
				_choice_panel.close()
				_open_forge("", true)
				return
		2:
			reason = _run.rest_train()
	if reason != "":
		_error_hint(reason)
		return
	_finish_visit()


## 安心锻造做完（由锻造台调用）。
func _on_rest_forged() -> void:
	_close_forge()
	_finish_visit("")


func _on_visit_skipped() -> void:
	if not _visit_pick.is_empty():
		if bool(_visit_pick["make"]):
			_visit_pick["make"] = false
		else:
			_visit_pick = {}
		_sfx_ui("ui_click")
		_open_visit_panel()
		return
	if _visit_unit_choice >= 0:
		_visit_unit_choice = -1
		_sfx_ui("ui_click")
		_open_visit_panel()
		return
	if _run.skip_visit():
		_finish_visit("ui_click")


## 选完收起面板并马上存档；之后还能买人、锻造、布阵，再点“下一格”。
func _finish_visit(sound: String = "ui_buy") -> void:
	_visit_unit_choice = -1
	_visit_pick = {}
	if sound != "":
		_sfx_ui(sound)
	_choice_panel.close()
	_clamp_inventory_page()
	_save_run()
	queue_redraw()


## 下一场的变化，一条一句：整队的在前，单人的代价在后。
func _next_fight_lines() -> Array[String]:
	if not _run.run_flow or _run.is_settle() or _run.is_game_over():
		return []
	var out := RunEvents.next_lines(_run.next_fight)
	for u: BattleUnit in _run._own_units(_units):
		var text := RunEvents.unit_cost_text(u)
		# 战斗中只说场上的，备战席的代价这一场用不上。
		if text != "" and (not _run.is_battle() or _units.has(u)):
			out.append(RunFlowText.NEXT_UNIT % [_display_name(u), text])
	return out


## 押了首领的那一场，谁是首领；没押返回 null。
func _bet_leader() -> BattleUnit:
	if not (_run.next_fight.get("bets", []) as Array).any(func(bet: Dictionary) -> bool:
			return str(bet["kind"]) == RunEvents.BET_LEADER):
		return null
	var rule := _event_rule()
	if _run.is_battle() and rule != null:
		return rule.leader()
	return RunEvents.leader(_units)


## 商店里卖装备：RunState 改状态，棋盘单位同步卸下，马上存档，避免重进重复拿钱。
func _gear_sell(sale_index: int) -> String:
	if not _run.is_gear_shop():
		return "不在装备商店"
	_snapshot_player_board()
	var entries := _run.gear_sale_entries()
	if sale_index < 0 or sale_index >= entries.size():
		return "没有这件装备"
	var e: Dictionary = entries[sale_index]
	var where := str(e.get("where", ""))
	var id := str(e.get("id", ""))
	var reason := _run.sell_gear(sale_index)
	if reason != "":
		return reason
	if where == "board":
		var board_units: Array = []
		for u: BattleUnit in _units:
			if u != null and u.side == 0 and not u.summoned and not u.is_token:
				board_units.append(u)
		var bi := int(e.get("board_index", -1))
		if bi >= 0 and bi < board_units.size():
			var bu: BattleUnit = board_units[bi]
			var idx := bu.equips.find(id)
			if idx >= 0:
				bu.equips.remove_at(idx)
	if has_method("_clamp_inventory_page"):
		_clamp_inventory_page()
	if _info_panel != null and _info_panel.visible:
		_refresh_info()
	_save_run()
	queue_redraw()
	return ""


func _open_route_panel() -> void:
	if _route_panel == null:
		return
	_close_info()
	_route_panel.open()
	if map_intro and _run.is_choosing() and _run.map_id != "" and not _run.map_seen:
		_map_intro.open()
	if _hud != null:
		_hud.queue_redraw()


func _on_map_intro_closed() -> void:
	_sfx_ui("ui_click")
	_run.map_seen = true
	_save_run()


func _open_boss_panel() -> void:
	_close_info()
	_boss_panel.open()
	_sfx_ui("ui_click")
	queue_redraw()


func _close_boss_panel() -> void:
	_boss_panel.close()
	queue_redraw()


## 这一段 Boss 的名字；没有地图返回空。
func _stage_boss_name() -> String:
	return str(RunRoute.encounter(str(_run.boss_option().get("encounter", ""))).get("name_zh", ""))


## 已经在场上的 Boss；这一格不是 Boss 战返回 null。
func _stage_boss() -> BattleUnit:
	if str(_run.current_option().get("type", "")) != RunRoute.TYPE_BOSS:
		return null
	for u: BattleUnit in _units:
		if u.side == 1 and not u.summoned and u.footprint > 1:
			return u
	return null


## 准备阶段悬停 Boss 技能时的范围和目标；没悬停返回空字典。
func _boss_preview() -> Dictionary:
	var boss := _stage_boss() if _hud.hover_boss_skill != "" and _run.is_prepare() else null
	if boss == null:
		return {}
	return MonsterRules.boss_preview(_hud.hover_boss_skill, boss, _units, BATTLE_BOUNDS)


func _open_atlas() -> void:
	if _atlas == null:
		return
	_close_info()
	_atlas.open()
	_sfx_ui("ui_click")
	if _hud != null:
		_hud.queue_redraw()


func _close_atlas() -> void:
	if _atlas == null:
		return
	_atlas.close()
	_sfx_ui("ui_click")
	if _hud != null:
		_hud.queue_redraw()


func _open_run_end() -> void:
	_close_info()
	if _route_panel != null:
		_route_panel.close()
	if save_path != "":
		RunSave.clear(save_path)
		_save_cleared = true
		_last_saved_json = ""
	if _run_end != null:
		_run_end.open()
	if _hud != null:
		_hud.queue_redraw()
	queue_redraw()


## 占位最前一排的脚底中点。
func _foot_point(u: BattleUnit) -> Vector2:
	return _proj.foot_at(Vector2i(u.x, u.y), u.footprint)


func _foot_at(cell: Vector2i, footprint: int) -> Vector2:
	return _proj.foot_at(cell, footprint)


## 当前显示脚底：在空中时抬起来，其余等于地面上的位置。
func _unit_draw_foot(u: BattleUnit) -> Vector2:
	var foot := _unit_ground_foot(u)
	var arc: Dictionary = _jump_arc.get(u, {})
	if not arc.is_empty():
		var k := clampf(float(arc["t"]) / float(arc["dur"]), 0.0, 1.0)
		foot.y -= 4.0 * JUMP_HEIGHT * k * (1.0 - k)
	return foot


## 地面上的位置：格间移动按 move_ticks × 0.1s 插值，跳跃按弧线的水平进度，其余等于格子脚底。
func _unit_ground_foot(u: BattleUnit) -> Vector2:
	var m: Dictionary = _jump_arc.get(u, _move_anim.get(u, {}))
	if m.is_empty():
		return _foot_point(u)
	var k := clampf(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
	return (m["from"] as Vector2).lerp(m["to"] as Vector2, k)


func _process(delta: float) -> void:
	if _proj.perspective:
		_shadow_layer.queue_redraw()   # 剪影投影跟随动画帧
	var changed := false
	for u: BattleUnit in _move_anim.keys().duplicate():
		var m: Dictionary = _move_anim[u]
		m["t"] = float(m["t"]) + delta
		changed = true
		if float(m["t"]) >= float(m["dur"]):
			_move_anim.erase(u)
	for u1: BattleUnit in _jump_arc:
		_jump_arc[u1]["t"] = float(_jump_arc[u1]["t"]) + delta
		changed = true
	for u2: BattleUnit in _jump_fade.keys().duplicate():
		var jf: Dictionary = _jump_fade[u2]
		jf["t"] = float(jf["t"]) + delta
		changed = true
		if float(jf["t"]) >= float(jf["dur"]):
			_jump_fade.erase(u2)
	for i in range(_jump_dust.size() - 1, -1, -1):
		var d: Dictionary = _jump_dust[i]
		d["t"] = float(d["t"]) + delta
		changed = true
		if float(d["t"]) >= float(d["dur"]):
			_jump_dust.remove_at(i)
	if changed:
		_update_visuals()


func _spawn_jump_fx(u: BattleUnit, _from_cell: Vector2i) -> void:
	if u == null:
		return
	_jump_fade[u] = {"t": 0.0, "dur": 0.22}
	_jump_dust.append({"pos": _foot_point(u), "t": 0.0, "dur": 0.28})


func _clear_jump_fx() -> void:
	_jump_arc.clear()
	_jump_fade.clear()
	_jump_dust.clear()


## 跑动动画只在格间移动插值期间显示；静态 sprite 由调用方隐藏。
func _update_run_sprite(u: BattleUnit, foot: Vector2) -> void:
	var run: AnimatedSprite2D = _run_views.get(u, null)
	if run == null or not is_instance_valid(run):
		return
	var moving: bool = u.is_alive() and not _move_anim.get(u, {}).is_empty()
	run.visible = moving
	run.z_index = 1 + int(foot.y)
	run.material = _unit_material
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
		if i >= _views.size():
			break
		var u: BattleUnit = _units[i]
		var v: Node2D = _views[i]
		if not is_instance_valid(v):
			continue
		if _drag.is_dragging() and _drag.unit != null and u == _drag.unit:
			v.visible = false
			continue
		var foot := _unit_draw_foot(u)
		var waiting: bool = not u.is_alive() and _run.is_battle() and sim != null and sim.will_return(u)
		var jump_alpha := 1.0
		var jf: Dictionary = _jump_fade.get(u, {})
		if not jf.is_empty():
			var jk := clampf(float(jf.get("t", 0.0)) / maxf(0.01, float(jf.get("dur", 0.22))), 0.0, 1.0)
			jump_alpha = clampf((jk - 0.35) / 0.65, 0.0, 1.0)
		# 透视棋盘上近处的单位压住远处的
		v.z_index = 1 + int(_unit_ground_foot(u).y)
		v.material = _unit_material
		_update_run_sprite(u, foot)
		if v is AnimatedSprite2D:
			var a := v as AnimatedSprite2D
			var running: bool = _run_views.has(u) and not _move_anim.get(u, {}).is_empty()
			a.visible = (u.is_alive() or waiting) and not running
			var amod := GHOST_TINT if waiting else Color.WHITE
			amod.a *= jump_alpha
			a.modulate = amod
			_sync_anim(a, u, foot)
			if waiting:
				if a.animation != &"idle":
					a.play(&"idle")
				a.stop()
				a.frame = 0
				a.speed_scale = 1.0
			elif u.is_alive() and a.animation == &"idle" and not a.is_playing():
				a.speed_scale = 1.0
				a.play(&"idle")
			continue
		var spr := v as Sprite2D
		var running: bool = _run_views.has(u) and not _move_anim.get(u, {}).is_empty()
		spr.visible = waiting or (u.is_alive() and not running)
		var smod := GHOST_TINT if waiting else _unit_tint(u)
		smod.a *= jump_alpha
		spr.modulate = smod
		_place_by_content(spr, foot)
	queue_redraw()


func _draw() -> void:
	_draw_grid()
	_draw_aura_cells()
	_draw_danger_cells()
	_draw_boss_preview()
	_draw_drop_cell()
	_draw_jump_dust()
	_shadow_layer.queue_redraw()
	_bench_layer.queue_redraw()
	if _rune_aura_layer != null:
		_rune_aura_layer.queue_redraw()
	_hud.queue_redraw()
	if show_footprints:
		for u: BattleUnit in _units:
			if u.is_alive():
				_outline(_proj.cell_polygon(Vector2i(u.x, u.y), u.footprint), Color(0.32, 0.86, 1.0, 0.85))


func _outline(poly: PackedVector2Array, color: Color, width: float = -1.0) -> void:
	var line := poly.duplicate()
	line.append(poly[0])
	draw_polyline(line, color, width)


## 准备阶段格线清楚一点，开战后几乎隐去，让位给角色。
func _draw_grid() -> void:
	var line := GRID_COLOR
	line.a *= 1.0 if _run.is_prepare() else 0.35
	if _proj.perspective:
		for r in ROWS:
			for c in COLS:
				draw_colored_polygon(_proj.cell_polygon(Vector2i(c, r)),
					Color(1, 0.95, 0.8, 0.045) if (c + r) % 2 == 0 else Color(0.18, 0.10, 0.12, 0.05))
	for r in ROWS + 1:
		draw_line(_proj.corner(0, r), _proj.corner(COLS, r), line)
	for c in COLS + 1:
		draw_line(_proj.corner(c, 0), _proj.corner(c, ROWS), line)


## 影子：透视舞台用立牌剪影沿太阳方向压到地面，平面棋盘沿用椭圆贴图。
func _draw_shadows() -> void:
	for i in _units.size():
		var u: BattleUnit = _units[i]
		if not u.is_alive() or (_drag.is_dragging() and _drag.unit == u):
			continue
		var foot := _unit_ground_foot(u)
		if _proj.perspective and not _jump_arc.has(u):
			_draw_cast_shadow(i, foot)
		if _shadow_tex:
			var size := SHADOW_SIZE * u.footprint
			_shadow_layer.draw_texture_rect(_shadow_tex, Rect2(foot - size * 0.5, size), false)
	if not _proj.perspective:
		return
	for i in BENCH_SLOTS:
		var tex := _bench_texture(i)
		if tex != null:
			var foot := _bench_foot(i)
			_cast_shadow(tex, foot, Rect2(foot - Vector2(32, 60), Vector2(64, 64)))
			_shadow_layer.draw_texture_rect(_shadow_tex, Rect2(foot - SHADOW_SIZE * 0.5, SHADOW_SIZE), false)


func _draw_cast_shadow(i: int, foot: Vector2) -> void:
	var run: AnimatedSprite2D = _run_views.get(_units[i], null)
	var v: Node2D = run if run != null and run.visible else _views[i]
	var tex: Texture2D = null
	var centered := false
	var flip := false
	if v is AnimatedSprite2D:
		var a := v as AnimatedSprite2D
		tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		centered = a.centered
		flip = a.flip_h
	elif v is Sprite2D and (v as Sprite2D).hframes == 1:
		var sp := v as Sprite2D
		tex = sp.texture
		centered = sp.centered
		flip = sp.flip_h
	if tex == null:
		return
	var size := tex.get_size() * v.scale
	var rect := Rect2(v.position - (size * 0.5 if centered else Vector2.ZERO), size)
	if flip:
		rect.size.x = -rect.size.x
	_cast_shadow(tex, foot, rect)


func _cast_shadow(tex: Texture2D, foot: Vector2, rect: Rect2) -> void:
	var sun := SUN_DUSK if dusk else SUN_DAY
	_shadow_layer.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, -sun, foot))
	_shadow_layer.draw_texture_rect(tex, Rect2(rect.position - foot, rect.size), false, SHADOW_COLOR)
	_shadow_layer.draw_set_transform_matrix(Transform2D.IDENTITY)


func _bench_foot(slot: int) -> Vector2:
	return BENCH_RECT.position + Vector2((slot + 0.5) * BENCH_SLOT_SIZE.x, 56.0)


func _bench_texture(slot: int) -> Texture2D:
	var entry: Variant = _run.bench[slot]
	if entry == null or (_drag.is_dragging() and _drag.source == DragController.Source.BENCH and _drag.index == slot):
		return null
	return _shop_textures.get(String(entry.get("tex_key", "")), null)


## 备战席：石台已在舞台背景里，这里只画单位；平面场景仍铺旧贴图条。
func _draw_bench() -> void:
	if not _proj.perspective and _skin != null and _skin.bench_strip != null:
		_bench_layer.draw_texture_rect(_skin.bench_strip,
			Rect2(BENCH_RECT.position, Vector2(BENCH_RECT.size.x, BENCH_SLOT_SIZE.y)), false)
	for i in BENCH_SLOTS:
		var tex := _bench_texture(i)
		if tex != null:
			_bench_layer.draw_texture_rect(tex, Rect2(_bench_foot(i) - Vector2(32, 60), Vector2(64, 64)), false)


## 单位内容高度（像素），头顶血条定位用。
func _unit_visual_height(i: int) -> float:
	var v: Node2D = _views[i]
	if v is AnimatedSprite2D:
		return float((_anim_anchor.get(v, Rect2i(0, 0, 52, 52)) as Rect2i).size.y) * v.scale.y
	if v is Sprite2D and (v as Sprite2D).hframes == 1:
		return _content_rect((v as Sprite2D).texture).size.y * v.scale.y
	return 52.0


## 跳跃落地尘土色块（不新增图片素材）。
func _draw_jump_dust() -> void:
	for raw: Variant in _jump_dust:
		var d: Dictionary = raw
		var k := clampf(float(d.get("t", 0.0)) / maxf(0.01, float(d.get("dur", 0.28))), 0.0, 1.0)
		var pos: Vector2 = d.get("pos", Vector2.ZERO)
		var col := Color(0.87, 0.81, 0.69, (1.0 - k) * 0.78)
		var spread := 4.0 + k * 10.0
		draw_rect(Rect2((pos + Vector2(-spread - 6.0, -3.0)).floor(), Vector2(5, 2)), col)
		draw_rect(Rect2((pos + Vector2(spread, -1.0)).floor(), Vector2(4, 2)), col)
		draw_rect(Rect2((pos + Vector2(-2.0, 1.0 + k * 2.0)).floor(), Vector2(6, 2)), col)


## 怪物的圈地技能：越快落下越红，落下那一刻闪一下。格子直接取规则里结算用的那份。
func _draw_danger_cells() -> void:
	var rule := _monster_rule()
	if rule == null or not _run.is_battle():
		return
	var danger := rule.danger_cells(sim.tick)
	for cell: Vector2i in danger:
		var poly := _proj.cell_polygon(cell)
		draw_colored_polygon(poly, Color(DANGER_COLOR, 0.20 + 0.30 * float(danger[cell])))
		_outline(poly, Color(DANGER_COLOR, 0.9), 1.0)
	for cell: Vector2i in rule.burst_cells():
		draw_colored_polygon(_proj.cell_polygon(cell), DANGER_BURST_COLOR)


func _draw_boss_preview() -> void:
	for cell: Vector2i in _boss_preview().get("cells", {}):
		var poly := _proj.cell_polygon(cell)
		draw_colored_polygon(poly, Color(DANGER_COLOR, 0.28))
		_outline(poly, Color(DANGER_COLOR, 0.9), 1.0)


## 拖动落点：绿色可放，金色可交换，红色不可放。
func _draw_drop_cell() -> void:
	if not _drag.is_dragging():
		return
	var p := _drag_point()
	var slot := _bench_slot_at(p)
	var cell := _board_cell_at(p)
	var state := DROP_STATE_BLOCKED
	var poly: PackedVector2Array
	if slot >= 0:
		state = _drop_bench_state(slot)
		var r := Rect2(BENCH_RECT.position + Vector2(slot * BENCH_SLOT_SIZE.x + 3, 13), Vector2(58, 43))
		poly = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	elif cell != BoardProjection.NONE:
		state = _drop_cell_state(cell)
		poly = _proj.cell_polygon(cell)
	else:
		return
	var fill := Color(0.35, 0.85, 0.45, 0.26)
	var edge := Color(0.60, 1.0, 0.62, 0.95)
	if state == DROP_STATE_SWAP:
		fill = Color(0.98, 0.80, 0.32, 0.24)
		edge = Color(1.0, 0.86, 0.45, 0.95)
	elif state == DROP_STATE_BLOCKED:
		fill = Color(0.85, 0.30, 0.25, 0.28)
		edge = Color(1.0, 0.48, 0.38, 0.95)
	draw_colored_polygon(poly, fill)
	_outline(poly, edge)


## 备战席落点状态：空格 / 备战席内交换可放，棋盘拖到有人槽位可交换，商店卡维持原规则。
func _drop_bench_state(slot: int) -> int:
	if slot < 0 or slot >= BENCH_SLOTS:
		return DROP_STATE_BLOCKED
	if _run.bench_at(slot) == null:
		return DROP_STATE_PLACE
	if _drag.source == DragController.Source.BENCH:
		return DROP_STATE_PLACE
	if _drag.source == DragController.Source.SHOP:
		return DROP_STATE_PLACE if _run.first_empty_bench() >= 0 or _completes_merge(_drag.index) \
			else DROP_STATE_BLOCKED
	if _drag.source == DragController.Source.BOARD and _run.is_prepare():
		return DROP_STATE_SWAP
	return DROP_STATE_BLOCKED


## 棋盘落点状态：空格绿色；我方单位格可交换（金色）；敌人格 / 商店卡拖到有人格红色。
func _drop_cell_state(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or not _run.is_prepare():
		return DROP_STATE_BLOCKED
	if _drag.source == DragController.Source.SHOP:
		var fits := _cell_free_for(cell) if _can_deploy_more() else _completes_merge(_drag.index)
		return DROP_STATE_PLACE if fits else DROP_STATE_BLOCKED
	if _cell_free_for(cell, _drag.unit):
		if _drag.source == DragController.Source.BOARD or _can_deploy_more():
			return DROP_STATE_PLACE
		return DROP_STATE_BLOCKED
	var target := _player_unit_at_cell(cell)
	if target != null and target != _drag.unit and _run.is_prepare():
		return DROP_STATE_SWAP
	return DROP_STATE_BLOCKED


## 拖到商店能拿回多少金币。
func _drag_refund() -> int:
	if _drag.source == DragController.Source.BENCH:
		var entry: Variant = _run.bench_at(_drag.index)
		if entry is Dictionary:
			var bu: BattleUnit = entry.get("unit", null)
			return Economy.sell_refund(int(entry["cost"]), maxi(1, bu.star) if bu != null else 1)
	elif _drag.unit != null:
		if _drag.unit.is_token or _drag.unit.summoned:
			return 0
		return Economy.sell_refund(_unit_cost(_drag.unit), maxi(1, _drag.unit.star))
	return 0


## 拖动幽灵位置：调试可覆盖，默认跟随鼠标。
func _drag_point() -> Vector2:
	return debug_drag_pos if debug_drag_pos != Vector2.ZERO else get_local_mouse_position()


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
	if not _run.can_shop():
		return
	if _run.level >= Economy.LEVEL_MAX:
		_error_hint("已满级（%d 级）" % Economy.LEVEL_MAX)
		print("[shop] 已满级（%d 级）" % _run.level)
		return
	if not _run.spend(Economy.XP_COST):
		_error_hint("金币不足：购买经验需要 %d，当前 %d" % [Economy.XP_COST, _run.gold])
		print("[shop] 金币不足：购买经验需要 %d，当前 %d" % [Economy.XP_COST, _run.gold])
		return
	var levels := _run.add_exp(Economy.XP_PER_BUY)
	if levels > 0:
		_sfx_ui("ui_level_up")
	else:
		_sfx_ui("ui_buy")
	print("[shop] 购买经验 +%d（-%d 金，剩余 %d）：Lv%d %d/%d%s" % [
		Economy.XP_PER_BUY, Economy.XP_COST, _run.gold, _run.level,
		_run.exp, maxi(0, _run.xp_to_next_level()), "（升级）" if levels > 0 else ""])
	queue_redraw()


## 刷新商店：25 金；锁定状态下先提示解锁。
func _reroll_shop() -> void:
	if not _run.can_shop():
		return
	if _run.shop_locked:
		_error_hint("商店已锁定，先解锁再刷新")
		print("[shop] 商店已锁定，先解锁再刷新")
		return
	if not _run.spend(Economy.REFRESH_COST):
		_error_hint("金币不足：刷新需要 %d，当前 %d" % [Economy.REFRESH_COST, _run.gold])
		print("[shop] 金币不足：刷新需要 %d，当前 %d" % [Economy.REFRESH_COST, _run.gold])
		return
	_roll_shop()
	_sfx_ui("ui_reroll")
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
	return _proj.cell_at(pos)


func _cell_free_for(cell: Vector2i, ignore: BattleUnit = null) -> bool:
	if _run.run_flow and cell.x >= RunRoute.FRONT_COL:
		return false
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


## 点击购买：扣钱 -> 最左侧空备战席；备战席满了但正好凑成三张，就直接升星。
func _buy_card_to_bench(index: int) -> void:
	if not _run.can_shop():
		return
	var slot := _run.first_empty_bench()
	if slot < 0:
		if _completes_merge(index):
			_buy_card_into_merge(index)
			return
		_error_hint("备战席已满")
		print("[shop] 备战席已满，无法购买")
		return
	_buy_card_to_slot(index, slot)


## 手里能和这张 1 星合成的同名角色（最多 2 个，场上的在前）；战斗中场上的不能动，只看备战席。
func _merge_mates(id: String) -> Array:
	var out: Array = []
	if not _run.is_battle():
		for i in _units.size():
			var u: BattleUnit = _units[i]
			if u.id == id and u.side == 0 and u.star == 1 and not u.summoned and not u.is_token:
				out.append({"where": "board", "index": i, "unit": u})
	for i in _run.bench.size():
		var entry: Variant = _run.bench[i]
		if entry == null:
			continue
		var bu: BattleUnit = entry.get("unit", null)
		if bu != null and bu.id == id and bu.star == 1 and not bu.is_token:
			out.append({"where": "bench", "index": i, "unit": bu})
	return out.slice(0, 2)


## 买下商店第 index 张卡能不能马上凑成三张。
func _completes_merge(index: int) -> bool:
	var card := _run.shop_card(index)
	return not card.is_empty() and _merge_mates(String(card["id"])).size() == 2


## 没有空位也能买：新买的这张直接并进去升星，不占备战席也不占人口。
func _buy_card_into_merge(index: int) -> bool:
	var card := _run.shop_card(index)
	var cost := int(card["cost"])
	if not _run.spend(cost):
		_error_hint("金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		return false
	_run.mark_sold(index)
	var picks := _merge_mates(String(card["id"]))
	picks.append({"where": "shop", "index": -1, "unit": _run.new_bench_entry(card)["unit"]})
	_merge_three(picks)
	_try_merge_all()
	_sfx_ui("ui_buy")
	print("[shop] 购买 %s（-%d 金币，剩余 %d）：直接升星" % [card["name"], cost, _run.gold])
	_update_visuals()
	return true


func _buy_card_to_slot(index: int, slot: int) -> bool:
	if not _run.can_shop():
		return false
	var card := _run.shop_card(index)
	if card.is_empty():
		return false
	if slot < 0 or slot >= RunState.BENCH_SLOTS:
		return false
	var cost := int(card["cost"])
	if not _run.spend(cost):
		_error_hint("金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		print("[shop] 金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		return false
	_run.mark_sold(index)
	_run.put_bench(slot, _run.new_bench_entry(card))
	_try_merge_all()
	_sfx_ui("ui_buy")
	print("[shop] 购买 %s（-%d 金币，剩余 %d）：备战席 %d" % [card["name"], cost, _run.gold, slot])
	queue_redraw()
	return true


## 拖动购买到棋盘：直接生成到该格并加入战斗。
func _buy_card_to_board(index: int, cell: Vector2i) -> bool:
	if not _run.is_prepare():
		if _run.is_battle():
			_error_hint(RunFlowText.HINT_BATTLE_BUY_BOARD)
		return false
	var card := _run.shop_card(index)
	if card.is_empty():
		return false
	if not _can_deploy_more():
		if _completes_merge(index):
			return _buy_card_into_merge(index)
		_error_hint(_pop_full_text())
		print("[shop] 人口已满，无法上阵")
		return false
	if _run.run_flow and cell.x >= RunRoute.FRONT_COL:
		_error_hint(RunFlowText.HINT_LEFT_HALF)
		return false
	if not _cell_free_for(cell):
		_sfx_ui("ui_error")
		print("[shop] 目标格已被占用")
		return false
	var cost := int(card["cost"])
	if not _run.spend(cost):
		_error_hint("金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		print("[shop] 金币不足：需要 %d，当前 %d" % [cost, _run.gold])
		return false
	_run.mark_sold(index)
	_add_char(String(card["id"]), String(card["tex"]), cell.x, cell.y, card.get("stats", {}))
	_try_merge_all()
	_sfx_ui("ui_buy")
	print("[shop] 购买 %s（-%d 金币，剩余 %d）：上阵 %s" % [card["name"], cost, _run.gold, cell])
	_update_visuals()
	return true


func _bench_to_board(slot: int, cell: Vector2i) -> bool:
	if not _run.is_prepare():
		if _run.is_battle():
			_error_hint(RunFlowText.HINT_BATTLE_DEPLOY)
		return false
	var entry: Variant = _run.bench_at(slot)
	if entry == null or not (entry is Dictionary) or entry.is_empty():
		return false
	var u: BattleUnit = entry.get("unit", null)
	if u == null:
		return false
	# 准备阶段拖到已有我方单位的格子：与备战席该单位交换（人数不变，人口满也允许）。
	if _run.is_prepare():
		var target := _player_unit_at_cell(cell)
		if target != null:
			return _swap_bench_with_board(slot, target)
	if not _can_deploy_more():
		_error_hint(_pop_full_text())
		print("[bench] 人口已满，无法上阵")
		return false
	if _run.run_flow and cell.x >= RunRoute.FRONT_COL:
		_error_hint(RunFlowText.HINT_LEFT_HALF)
		return false
	if not _cell_free_for(cell):
		_sfx_ui("ui_error")
		return false
	_run.take_bench(slot)
	var tex: Texture2D = _shop_textures.get(String(entry.get("tex_key", "")), null)
	_place_unit_on_board(u, tex, cell)
	_sfx_ui("ui_click")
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
## 战斗中只看备战席：场上的角色绝不能变，差的那次留到 _merge_after_battle。
func _try_merge_all() -> void:
	var board_units: Array = [] if _run.is_battle() else _units
	var picks := _find_merge(board_units)
	while not picks.is_empty():
		_merge_three(picks)
		_update_visuals()
		queue_redraw()
		picks = _find_merge(board_units)


## 找出能合成的 3 个（备战席在前，棋盘在后）；没有返回空数组。
func _find_merge(board_units: Array) -> Array:
	for star: int in [1, 2]:
		var groups: Dictionary = {}
		for i in _run.bench.size():
			var entry: Variant = _run.bench[i]
			if entry == null:
				continue
			var bu: BattleUnit = entry.get("unit", null)
			if bu == null or bu.star != star or bu.is_token:
				continue
			if not groups.has(bu.id):
				groups[bu.id] = []
			groups[bu.id].append({"where": "bench", "index": i, "unit": bu})
		for i in board_units.size():
			var u: BattleUnit = board_units[i]
			if u.side != 0 or u.star != star or u.summoned or u.is_token:
				continue
			if not groups.has(u.id):
				groups[u.id] = []
			groups[u.id].append({"where": "board", "index": i, "unit": u})
		for id: String in groups:
			var picks: Array = groups[id]
			if picks.size() >= 3:
				return picks.slice(0, 3)
	return []


## 合成后保留哪一个：有棋盘位就留棋盘位。
func _merge_keep(picks: Array) -> Dictionary:
	for p: Dictionary in picks:
		if String(p["where"]) == "board":
			return p
	return picks[0]


## 结算时补上战斗中推迟的三合一。只改棋盘快照和备战席，场上单位不动，下一回合按快照重建。
## 返回 [{id, star}]，给结算文字用。
func _merge_after_battle() -> Array:
	var team: Array = []
	for snap: Dictionary in _player_board:
		var st: Dictionary = snap["stats"]
		var u := BattleUnit.new(str(snap["id"]), 0)
		u.star = int(snap["star"])
		u.max_hp = int(st["hp"])
		u.atk = int(st["atk"])
		u.perm_hp = int(snap.get("perm_hp", 0))
		u.perm_hp_relic = int(snap.get("perm_hp_relic", 0))
		u.next_hp_cut = int(snap.get("next_hp_cut", 0))
		u.next_silence = bool(snap.get("next_silence", false))
		for eqp_id: Variant in snap.get("equips", []):
			u.equips.append(str(eqp_id))
		team.append(u)
	var merged: Array = []
	var picks := _find_merge(team)
	while not picks.is_empty():
		var keep := _merge_keep(picks)
		var keep_unit: BattleUnit = keep["unit"]
		var donors: Array = []
		var gone: Array[int] = []
		for p: Dictionary in picks:
			if p == keep:
				continue
			donors.append(p["unit"])
			if String(p["where"]) == "bench":
				_run.bench[int(p["index"])] = null
			else:
				gone.append(int(p["index"]))
		_upgrade_merged(keep_unit, donors, team)
		if String(keep["where"]) == "board":
			var snap: Dictionary = _player_board[int(keep["index"])]
			var st: Dictionary = snap["stats"]
			snap["star"] = keep_unit.star
			snap["equips"] = keep_unit.equips.duplicate()
			snap["perm_hp"] = keep_unit.perm_hp
			snap["perm_hp_relic"] = keep_unit.perm_hp_relic
			snap["next_hp_cut"] = keep_unit.next_hp_cut
			snap["next_silence"] = keep_unit.next_silence
			st["hp"] = keep_unit.max_hp
			st["atk"] = keep_unit.atk
		gone.sort()
		gone.reverse()
		for i: int in gone:
			team.remove_at(i)
			_player_board.remove_at(i)
		merged.append({"id": keep_unit.id, "star": keep_unit.star})
		picks = _find_merge(team)
	return merged


func _merge_three(picks: Array) -> void:
	var keep := _merge_keep(picks)
	var keep_unit: BattleUnit = keep["unit"]
	var bench_removals: Array[int] = []
	var board_removals: Array[int] = []
	var donor_units: Array = []
	for p: Dictionary in picks:
		if p == keep:
			continue
		donor_units.append(p.get("unit", null))
		if String(p["where"]) == "bench":
			bench_removals.append(int(p["index"]))
		elif String(p["where"]) == "board":
			board_removals.append(int(p["index"]))
	for i: int in bench_removals:
		_run.bench[i] = null
	board_removals.sort()
	board_removals.reverse()
	for i: int in board_removals:
		_remove_board_unit_at(i)
	_upgrade_merged(keep_unit, donor_units, _units)


## 保留者升 1 星：属性按星级倍率换算，装备并过来（装不下的回背包），3 星后牌池不再出。
func _upgrade_merged(keep_unit: BattleUnit, donor_units: Array, team: Array) -> void:
	var old_star := keep_unit.star
	keep_unit.star = old_star + 1
	var old_mult: float = Economy.STAR_HP_MULT[clampi(old_star - 1, 0, Economy.STAR_HP_MULT.size() - 1)]
	var new_mult: float = Economy.STAR_HP_MULT[clampi(old_star, 0, Economy.STAR_HP_MULT.size() - 1)]
	var ratio: float = new_mult / old_mult
	keep_unit.max_hp = int(round(float(keep_unit.max_hp) * ratio))
	keep_unit.atk = int(round(float(keep_unit.atk) * ratio))
	keep_unit.hp = keep_unit.max_hp
	_run.merge_unit_equips(keep_unit, donor_units, team)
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
		_anim_seq.erase(v)
		_anim_anchor.erase(v)
	_move_anim.erase(u)
	_jump_arc.erase(u)
	_run_views.erase(u)


func _move_board_unit(u: BattleUnit, cell: Vector2i) -> void:
	u.x = cell.x
	u.y = cell.y
	_move_anim.erase(u)
	_sfx_ui("ui_click")
	print("[drag] %s 移动到 %s" % [_display_name(u), cell])
	_update_visuals()


## 生成备战席条目（棋盘单位放入备战席 / 交换共用，字段与 _board_to_bench 一致）。
func _make_bench_entry(u: BattleUnit) -> Dictionary:
	var card: Dictionary = _card_by_id.get(u.id, {})
	return {
		"unit": u,
		"id": u.id,
		"name": _display_name(u),
		"cost": _unit_cost(u),
		"tex_key": String(card.get("tex", "")),
	}


func _board_to_bench(u: BattleUnit, slot: int) -> void:
	if slot < 0 or slot >= RunState.BENCH_SLOTS or _run.bench_at(slot) != null:
		return
	if not _run.is_prepare():
		return
	var entry := _make_bench_entry(u)
	_remove_board_unit(u)
	_run.put_bench(slot, entry)
	_sfx_ui("ui_click")
	print("[drag] %s 放入备战席 %d" % [entry["name"], slot])
	_update_visuals()


## 备战席 -> 棋盘已有我方单位：备战席单位上阵到该格，原棋盘单位回到备战席位。
func _swap_bench_with_board(slot: int, target: BattleUnit) -> bool:
	if not _run.is_prepare() or target == null or target.side != 0:
		return false
	var entry: Variant = _run.bench_at(slot)
	if entry == null or not (entry is Dictionary) or entry.is_empty():
		return false
	var bench_unit: BattleUnit = entry.get("unit", null)
	if bench_unit == null:
		return false
	var cell := Vector2i(target.x, target.y)
	var tex: Texture2D = _shop_textures.get(String(entry.get("tex_key", "")), null)
	var target_name := _display_name(target)
	var bench_name := String(entry.get("name", _display_name(bench_unit)))
	_run.take_bench(slot)
	_remove_board_unit(target)
	_run.put_bench(slot, _make_bench_entry(target))
	_place_unit_on_board(bench_unit, tex, cell)
	_sfx_ui("ui_click")
	print("[drag] %s 上阵 %s，%s 回到备战席 %d" % [bench_name, cell, target_name, slot])
	return true


## 棋盘单位 -> 备战席已有单位：两者交换（棋盘单位进备战席，备战席单位上阵到原格）。
func _swap_board_with_bench(u: BattleUnit, slot: int) -> bool:
	if not _run.is_prepare() or u == null or u.side != 0:
		return false
	var entry: Variant = _run.bench_at(slot)
	if entry == null or not (entry is Dictionary) or entry.is_empty():
		return false
	var bench_unit: BattleUnit = entry.get("unit", null)
	if bench_unit == null:
		return false
	var cell := Vector2i(u.x, u.y)
	var tex: Texture2D = _shop_textures.get(String(entry.get("tex_key", "")), null)
	var u_name := _display_name(u)
	var bench_name := String(entry.get("name", _display_name(bench_unit)))
	_run.take_bench(slot)
	_remove_board_unit(u)
	_run.put_bench(slot, _make_bench_entry(u))
	_place_unit_on_board(bench_unit, tex, cell)
	_sfx_ui("ui_click")
	print("[drag] %s 与备战席 %s 交换（%s 上阵 %s）" % [u_name, bench_name, bench_name, cell])
	return true


## 棋盘上两名我方单位交换格子（原地换坐标，不重建视图）。
func _swap_board_units(a: BattleUnit, b: BattleUnit) -> void:
	if not _run.is_prepare() or a == null or b == null or a == b:
		return
	if a.side != 0 or b.side != 0:
		return
	var ax := a.x
	var ay := a.y
	a.x = b.x
	a.y = b.y
	b.x = ax
	b.y = ay
	_move_anim.erase(a)
	_move_anim.erase(b)
	_sfx_ui("ui_click")
	print("[drag] %s ↔ %s 交换位置 %s / %s" % [_display_name(a), _display_name(b), Vector2i(a.x, a.y), Vector2i(b.x, b.y)])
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
			_anim_seq.erase(v)
			_anim_anchor.erase(v)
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
	if _info_unit == u:
		_close_info()
	if _forge_open:
		_close_forge()


func _sell_bench(slot: int) -> void:
	if not _run.can_shop():
		return
	var entry: Variant = _run.take_bench(slot)
	if entry == null or not (entry is Dictionary) or entry.is_empty():
		return
	var base_cost := int(entry["cost"])
	var star := 1
	var u: BattleUnit = entry.get("unit", null)
	if u != null:
		star = maxi(1, u.star)
	var refund := Economy.sell_refund(base_cost, star)
	_run.return_unit_equips(u)
	_run.gain(refund)
	_run.return_copies_to_pool(String(entry["id"]), star)
	_sfx_ui("ui_sell")
	print("[shop] 出售 %s（%d★，+%d 金币，剩余 %d）" % [entry["name"], star, refund, _run.gold])
	queue_redraw()


func _sell_board(u: BattleUnit) -> void:
	if not _run.is_prepare():
		if _run.is_battle():
			_error_hint(RunFlowText.HINT_BATTLE_BOARD)
		return
	if u == null or u.side != 0 or u.is_token or u.summoned:
		return
	var refund := Economy.sell_refund(_unit_cost(u), maxi(1, u.star))
	var name := _display_name(u)
	_run.return_unit_equips(u)
	_remove_board_unit(u)
	_run.gain(refund)
	_run.return_copies_to_pool(u.id, maxi(1, u.star))
	_sfx_ui("ui_sell")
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
	_sfx_ui("ui_error")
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
		if _drag.source == DragController.Source.BOARD and not _run.is_prepare():
			_reset_press()
			_error_hint(RunFlowText.HINT_BATTLE_BOARD)
			return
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
	if not _run.can_shop():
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
		elif _completes_merge(_drag.index):
			_buy_card_into_merge(_drag.index)
		else:
			_error_hint("备战席已满")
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
			_sfx_ui("ui_click")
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
		else:
			_swap_board_with_bench(u, slot)
		return
	var cell := _board_cell_at(pos)
	if cell.x < 0:
		return
	if cell == Vector2i(u.x, u.y):
		return
	var target := _player_unit_at_cell(cell)
	if target != null:
		if target != u:
			_swap_board_units(u, target)
		return
	if _run.run_flow and cell.x >= RunRoute.FRONT_COL:
		_error_hint(RunFlowText.HINT_LEFT_HALF)
		return
	if _cell_free_for(cell, u):
		_move_board_unit(u, cell)
	else:
		_sfx_ui("ui_error")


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
	if not AURAS_ENABLED:
		return {}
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
		prefix, shape_text, count, target_label, suffix, str(pv.get("text", "")).replace("（占位）", "")]


## 供右侧信息面板复用的光环说明文本。
func _aura_text_for(u: BattleUnit) -> String:
	if not AURAS_ENABLED:
		return ""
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
	return "%s · 覆盖 %d 名\n%s" % [
		" / ".join(labels), count,
		str(pv.get("text", "")).replace("（占位）", "").replace(" +", "+")]


# ---------------------------------------------------------------------------
# 输入：左栏页签/翻页、右栏页签 + 右键单位信息
# ---------------------------------------------------------------------------

func _inventory_rows() -> Array:
	var out: Array = []
	if _inventory_tab == 0:
		# 装备栏只显示拥有的装备，同名叠加显示数量。
		var counts := {}
		for eqp_id: String in _run.inventory:
			counts[eqp_id] = int(counts.get(eqp_id, 0)) + 1
		for row: Dictionary in DataLoader.table("equipment"):
			if str(row.get("name_zh", "")) == "":
				continue
			var id := str(row.get("id", ""))
			var n := int(counts.get(id, 0))
			if n <= 0:
				continue
			var copy: Dictionary = row.duplicate(true)
			copy["count"] = n
			out.append(copy)
		return out
	for row: Dictionary in DataLoader.table("items"):
		if str(row.get("name_zh", "")) != "":
			out.append(row)
	return out


func _inventory_pages() -> int:
	var pages := maxi(1, ceili(float(_inventory_rows().size()) / (INVENTORY_COLUMNS * INVENTORY_ROWS)))
	_inventory_page = clampi(_inventory_page, 0, pages - 1)
	return pages


func _clamp_inventory_page() -> void:
	var pages := maxi(1, ceili(float(_inventory_rows().size()) / (INVENTORY_COLUMNS * INVENTORY_ROWS)))
	_inventory_page = clampi(_inventory_page, 0, pages - 1)


func _inventory_cell_rect(i: int) -> Rect2:
	var step := INVENTORY_CELL_SIZE + INVENTORY_CELL_GAP
	return Rect2(INVENTORY_GRID_ORIGIN + Vector2(i % INVENTORY_COLUMNS, i / INVENTORY_COLUMNS) * step,
		Vector2(INVENTORY_CELL_SIZE, INVENTORY_CELL_SIZE))


func _inventory_row_at(pos: Vector2) -> Dictionary:
	if not INVENTORY_RECT.has_point(pos):
		return {}
	var per_page := INVENTORY_COLUMNS * INVENTORY_ROWS
	var rows := _inventory_rows()
	for i in per_page:
		var idx := _inventory_page * per_page + i
		if idx < rows.size() and _inventory_cell_rect(i).has_point(pos):
			return rows[idx]
	return {}


## 装备悬停说明：属性（沿 forge_from 递归求和）+ 效果。
func _equip_tooltip_text(row: Dictionary) -> String:
	var lines: Array[String] = []
	var rarity := str(row.get("rarity", "")).strip_edges()
	if rarity != "":
		lines.append("【%s】" % rarity)
	var totals := {}
	_accumulate_equip_stats(str(row.get("id", "")), totals, 0)
	if not is_zero_approx(float(totals.get("atk", 0.0))):
		lines.append("攻击 +%d" % int(round(float(totals["atk"]))))
	if not is_zero_approx(float(totals.get("defense", 0.0))):
		lines.append("防御 +%d" % int(round(float(totals["defense"]))))
	if not is_zero_approx(float(totals.get("max_hp", 0.0))):
		lines.append("生命 +%d" % int(round(float(totals["max_hp"]))))
	if not is_zero_approx(float(totals.get("mana", 0.0))):
		lines.append("初始法力 +%d" % int(round(float(totals["mana"]))))
	if not is_zero_approx(float(totals.get("atk_speed_pct", 0.0))):
		lines.append("攻速 +%d%%" % int(round(float(totals["atk_speed_pct"]))))
	if not is_zero_approx(float(totals.get("skill_amp_pct", 0.0))):
		lines.append("技能伤害 +%d%%" % int(round(float(totals["skill_amp_pct"]))))
	var fx := str(row.get("effect_zh", "")).strip_edges()
	if fx == "":
		var fx_row: Dictionary = DataLoader.get_effect(str(row.get("effect_id", "")))
		fx = str(fx_row.get("desc_zh", "")).strip_edges()
	# 属性已经单独列在上面，说明里原样重复的那段不再写。
	var rest := PackedStringArray()
	for part: String in fx.split("；", false):
		if not Array(part.split("，", false)).all(func(s: String) -> bool: return lines.has(s)):
			rest.append(part)
	if not rest.is_empty():
		lines.append("；".join(rest))
	if lines.size() == 0:
		lines.append("无属性")
	return "\n".join(lines)


func _accumulate_equip_stats(eqp_id: String, out: Dictionary, depth: int) -> void:
	if depth > 5 or eqp_id == "":
		return
	var row: Dictionary = DataLoader.get_equipment(eqp_id)
	if row.is_empty():
		return
	for pair: Array in [
		["stat_atk", "atk"], ["stat_def", "defense"], ["stat_hp", "max_hp"],
		["stat_mana", "mana"], ["stat_atk_speed_pct", "atk_speed_pct"],
		["stat_skill_amp_pct", "skill_amp_pct"],
	]:
		var raw: Variant = row.get(str(pair[0]), 0.0)
		var v := 0.0
		if raw is int or raw is float:
			v = float(raw)
		elif raw != null:
			v = str(raw).strip_edges().to_float()
		if not is_zero_approx(v):
			out[pair[1]] = float(out.get(pair[1], 0.0)) + v
	var forge := str(row.get("forge_from", "")).strip_edges()
	if forge == "":
		return
	for token: String in forge.split("|"):
		var child := token.strip_edges()
		if child != "" and child != eqp_id:
			_accumulate_equip_stats(child, out, depth + 1)


# ---------------------------------------------------------------------------
# 装备拖拽 / 卸下
# ---------------------------------------------------------------------------

func _begin_equip_drag(eqp_id: String, pos: Vector2) -> void:
	if not _run.can_shop() or eqp_id == "":
		return
	if _run.inventory.find(eqp_id) < 0:
		return
	_equip_drag_id = eqp_id
	_equip_drag_press = pos
	_equip_drag_active = false
	_close_info()
	queue_redraw()


func _on_equip_drag_release(pos: Vector2) -> void:
	var eqp_id := _equip_drag_id
	var was_active := _equip_drag_active
	_equip_drag_id = ""
	_equip_drag_active = false
	if _forge_open and _forge_panel != null and eqp_id != "" \
			and (not was_active or ForgePanel960.PANEL_RECT.has_point(pos)):
		_forge_panel.add_material(eqp_id)
		queue_redraw()
		return
	if was_active and _run.is_prepare():
		var target: BattleUnit = _unit_at_screen(pos)
		if target == null or target.side != 0:
			target = _bench_unit_at_screen(pos)
		if target == null or target.side != 0:
			_error_hint("请拖到棋盘或备战席的我方单位上")
		else:
			var reason := _run.can_equip(target, eqp_id, _units)
			if reason != "":
				_error_hint(reason)
			elif _run.equip(target, eqp_id, _units):
				_sfx_ui("ui_click")
				_clamp_inventory_page()
				if _info_unit == target:
					_refresh_info()
			else:
				_sfx_ui("ui_error")
	queue_redraw()


func _try_info_equip_click(pos: Vector2) -> bool:
	if _info_unit == null or _info_panel == null or not _info_panel.visible:
		return false
	for item: Dictionary in _info_equip_rects:
		var rect: Rect2 = item.get("rect", Rect2())
		if not rect.has_point(pos):
			continue
		if not _run.is_prepare():
			_error_hint("仅准备阶段可调整装备")
			return true
		var eqp_id := str(item.get("id", ""))
		if _run.unequip(_info_unit, eqp_id):
			_sfx_ui("ui_click")
			_clamp_inventory_page()
			_refresh_info()
			queue_redraw()
		else:
			_sfx_ui("ui_error")
		return true
	return false


# ---------------------------------------------------------------------------
# 锻造小面板（数据查询与点击）
# ---------------------------------------------------------------------------

func _equip_name(eqp_id: String) -> String:
	var row: Dictionary = DataLoader.get_equipment(eqp_id)
	var nm := str(row.get("name_zh", ""))
	return nm if nm != "" else eqp_id


## 己方上阵守卫羁绊人数（同 SynergyCalculator，含守卫转，同名只算 1 个）。
func _player_guard_count() -> int:
	var units: Array = []
	for u: BattleUnit in _units:
		if u != null and u.side == 0 and not u.summoned:
			units.append(u)
	var counts := SynergyCalculator.count_traits(units, DataLoader.table("characters"), _run.relics)
	var bucket: Dictionary = (counts["class"] as Dictionary).get("守卫", {})
	return int(bucket.get("count", 0))


## 锻造台薄封装：面板本体是 ForgePanel960。
func _open_forge(eqp_id: String = "", rest: bool = false) -> void:
	if not _run.is_prepare() or _forge_panel == null:
		return
	if eqp_id != "" and _run.inventory.find(eqp_id) < 0:
		return
	_close_info()
	_forge_panel.open(eqp_id, rest)
	_forge_open = true
	_sfx_ui("ui_click")
	queue_redraw()


func _close_forge() -> void:
	_forge_open = false
	var back := _forge_panel != null and _forge_panel.is_rest_mode()
	if _forge_panel != null:
		_forge_panel.close()
	# 安心锻造没做就关掉：回到休息处重新选。
	if back and _run.is_visit_open():
		_open_visit_panel()
	if is_inside_tree():
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _pause_menu != null and _pause_menu.is_open():
		return
	_handle_input(event)
	if not (event is InputEventMouseMotion):
		_refresh_visit_panel()
	# 战斗中的买卖也立刻存，否则能靠退出重来刷商店；_save_run 在战斗中不会重拍棋盘。
	if _run.run_flow and _run.can_shop() and not (event is InputEventMouseMotion) \
			and not _drag.is_pressed() and _equip_drag_id == "":
		_save_run()


func _open_pause_menu() -> void:
	if not _run.run_flow or _pause_menu == null:
		return
	_sfx_ui("ui_click")
	_pause_menu.open()


## 暂停菜单「回主菜单」：先存（BATTLE/SETTLE 不快照），再通知入口切换。
func _on_pause_to_menu() -> void:
	_save_run()
	if _pause_menu != null:
		_pause_menu.close()
	exit_to_menu.emit()


func _handle_input(event: InputEvent) -> void:
	# 结局画面开着时，点击和按键只交给它。
	if _run.run_flow and _run_end != null and _run_end.is_open():
		_run_end.handle_input(event)
		return
	if _map_intro.visible:
		_map_intro.handle_input(event)
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if _boss_panel.visible:
		if event is InputEventKey:
			if event.pressed and event.keycode == KEY_ESCAPE:
				_sfx_ui("ui_click")
				_close_boss_panel()
			get_viewport().set_input_as_handled()
		else:
			_boss_panel.handle_input(event)
		return
	if _atlas != null and _atlas.visible and not (event is InputEventKey):
		_atlas.handle_input(event)
		return
	# 快捷键：Esc 关图鉴/锻造/信息弹窗；R 重开（老路出局后；正式流程在结局画面）；E 出售（仅准备阶段）。
	if event is InputEventKey:
		var key := event as InputEventKey
		if _atlas != null and _atlas.visible:
			if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
				_close_atlas()
			if _run.run_flow and key.pressed:
				get_viewport().set_input_as_handled()
			return
		if _gear_shop_panel != null and _gear_shop_panel.visible and _gear_shop_panel.confirm_open():
			_gear_shop_panel.handle_input(event)
			if _run.run_flow and key.pressed:
				get_viewport().set_input_as_handled()
			return
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE:
				if _atlas != null and _atlas.visible:
					_close_atlas()
					if _run.run_flow:
						get_viewport().set_input_as_handled()
					return
				if _forge_open:
					_close_forge()
					_sfx_ui("ui_click")
					if _run.run_flow:
						get_viewport().set_input_as_handled()
					return
				if _equip_drag_id != "":
					_equip_drag_id = ""
					_equip_drag_active = false
					if _run.run_flow:
						get_viewport().set_input_as_handled()
					queue_redraw()
					return
				if _run.run_flow:
					if _drag.is_pressed():
						_cancel_drag()
						queue_redraw()
						get_viewport().set_input_as_handled()
						return
					if _info_panel != null and _info_panel.visible:
						_close_info()
						_sfx_ui("ui_click")
						get_viewport().set_input_as_handled()
						return
					if not _visit_pick.is_empty():
						_on_visit_skipped()
						get_viewport().set_input_as_handled()
						return
					_open_pause_menu()
					get_viewport().set_input_as_handled()
					return
				if _info_panel != null and _info_panel.visible:
					_close_info()
					_sfx_ui("ui_click")
					return
			if key.keycode == KEY_R and _run.is_game_over() and not _run.run_flow:
				_restart_run()
			elif key.keycode == KEY_E and _run.can_shop():
				if _drag.is_pressed():
					_cancel_drag()
				_sell_at(get_viewport().get_mouse_position())
		return
	# 拖动跟随：装备拖拽或既有单位拖拽。
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _equip_drag_id != "":
			if not _equip_drag_active and motion.position.distance_to(_equip_drag_press) >= DragController.THRESHOLD:
				if _run.is_prepare():
					_equip_drag_active = true
				else:
					_equip_drag_id = ""
					_error_hint(RunFlowText.HINT_BATTLE_EQUIP)
			queue_redraw()
			return
		if _drag.is_pressed():
			_update_press(motion.position)
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	var pos := mb.position
	# 拖动中右键 = 取消，角色回原位。
	if _drag.is_pressed() and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		_cancel_drag()
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		if _equip_drag_id != "":
			_on_equip_drag_release(pos)
			return
		if _drag.is_pressed():
			_on_left_release(pos)
			return
		return
	if not mb.pressed:
		return
	if _run.is_battle():
		_battle_press_ms = Time.get_ticks_msec()
	# 最上层界面依次吃点击；面板范围内的点击不漏到棋盘。
	if _atlas != null and _atlas.visible:
		_atlas.handle_input(event)
		return
	# 单位面板盖在最上面：点在它身上的左键不漏到下面。
	if mb.button_index == MOUSE_BUTTON_LEFT and _info_panel.visible and _info_panel.get_global_rect().has_point(pos):
		if _info_panel.close_rect().has_point(pos):
			_close_info()
			_sfx_ui("ui_click")
		else:
			_try_info_equip_click(pos)
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and _hud.boss_button_rect().has_point(pos):
		_open_boss_panel()
		return
	if _choice_panel != null and _choice_panel.visible and not _forge_open:
		if _choice_panel.handle_input(event):
			return
		if _choice_panel.is_prompt() and mb.button_index == MOUSE_BUTTON_LEFT and _pick_click(pos):
			return
	if _forge_open and _forge_panel != null:
		if _forge_panel.handle_input(event):
			return
		if not (INVENTORY_RECT.has_point(pos) or SHOP_RECT.has_point(pos)
				or BENCH_RECT.has_point(pos) or BAG_FORGE_BTN.has_point(pos)
				or BAG_ATLAS_BTN.has_point(pos)):
			_close_forge()
			_sfx_ui("ui_click")
			return
	if _gear_shop_panel != null and _gear_shop_panel.visible:
		if _gear_shop_panel.handle_input(event):
			return
	# 信息弹窗盖在上面时先归弹窗，免得误选对手。
	var on_info := _info_panel != null and _info_panel.visible \
		and _info_panel.get_global_rect().has_point(pos)
	if _run.run_flow and not on_info and _route_panel != null and _route_panel.handle_input(event):
		return
	# 结算遮罩：左键继续/重开。
	if mb.button_index == MOUSE_BUTTON_LEFT and (_run.is_settle() or _run.is_game_over()):
		if _choice_panel != null and _choice_panel.visible:
			return
		if _settle_ms - _battle_press_ms < SETTLE_CLICK_GUARD_MS \
				and Time.get_ticks_msec() - _settle_ms < SETTLE_CLICK_GUARD_MS:
			return
		_continue_after_settle()
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		var closed_info_by_click := false
		if _info_panel != null and _info_panel.visible:
			_close_info()
			closed_info_by_click = true
		if BAG_FORGE_BTN.has_point(pos):
			if not _forge_open and _run.is_prepare():
				_open_forge("")
			elif _run.is_battle():
				_error_hint(RunFlowText.HINT_BATTLE_FORGE)
			return
		if BAG_ATLAS_BTN.has_point(pos):
			_open_atlas()
			return
		# 商店卡 / 备战席单位 / 棋盘单位：按下先记 pending，抬起时再分点击或拖拽。
		if _on_left_press(pos):
			return
		if not _run.run_flow and INVENTORY_ITEM_TAB_RECT.has_point(pos):
			if _inventory_tab != 1 or _inventory_page != 0:
				_inventory_tab = 1
				_inventory_page = 0
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if INVENTORY_EQUIP_TAB_RECT.has_point(pos):
			if _inventory_tab != 0 or _inventory_page != 0:
				_inventory_tab = 0
				_inventory_page = 0
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if _run.can_shop() and _inventory_tab == 0:
			var hit_eq: Dictionary = _inventory_row_at(pos)
			if not hit_eq.is_empty():
				_begin_equip_drag(str(hit_eq.get("id", "")), pos)
				return
		if INVENTORY_PAGE_PREV_RECT.has_point(pos):
			var prev_page := maxi(0, _inventory_page - 1)
			if prev_page != _inventory_page:
				_inventory_page = prev_page
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if INVENTORY_PAGE_NEXT_RECT.has_point(pos):
			var old_page := _inventory_page
			var next_page := mini(_inventory_pages() - 1, old_page + 1)
			if next_page != old_page:
				_inventory_page = next_page
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if SHOP_START_BTN.has_point(pos):
			if _run.is_gear_shop():
				_on_gear_shop_leave()
			elif _run.is_event() or _run.is_rest():
				_on_visit_leave()
			elif _run.is_prepare():
				_on_start_battle()
			elif _run.is_battle():
				_error_hint(RunFlowText.HINT_BATTLE_START)
			return
		if _run.can_shop() and SHOP_XP_BTN.has_point(pos):
			_buy_xp()
			return
		if _run.can_shop() and SHOP_REFRESH_BTN.has_point(pos):
			_reroll_shop()
			return
		if _run.can_shop() and SHOP_LOCK_BTN.has_point(pos):
			_run.shop_locked = not _run.shop_locked
			_sfx_ui("ui_lock")
			queue_redraw()
			return
		if RP_TAB_INFO.has_point(pos):
			if _right_tab != 0:
				_right_tab = 0
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if RP_TAB_DMG.has_point(pos):
			if _right_tab != 1:
				_right_tab = 1
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if _right_tab == 1 and DMG_TAB_TEAM.has_point(pos):
			if _damage_tab != 0:
				_damage_tab = 0
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if _right_tab == 1 and DMG_TAB_ENEMY.has_point(pos):
			if _damage_tab != 1:
				_damage_tab = 1
				_sfx_ui("ui_tab")
				queue_redraw()
			return
		if _right_tab == 1:
			for row in _damage_row_layout():
				var rr: Rect2 = row["rect"]
				if rr.has_point(pos):
					_open_info(row["unit"] as BattleUnit)
					_sfx_ui("ui_click")
					return
		if closed_info_by_click:
			_sfx_ui("ui_click")
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if _run.can_shop() and _inventory_tab == 0:
			var hit_forge: Dictionary = _inventory_row_at(pos)
			if not hit_forge.is_empty():
				if _run.is_battle():
					_error_hint(RunFlowText.HINT_BATTLE_FORGE)
				elif not _forge_open:
					_open_forge(str(hit_forge.get("id", "")))
				return
		if _forge_open:
			if not (SHOP_RECT.has_point(pos) or BENCH_RECT.has_point(pos)):
				_close_forge()
				_sfx_ui("ui_click")
				return
		if _info_panel != null and _info_panel.visible:
			_close_info()
			_sfx_ui("ui_click")
			return
		var u := _unit_at_screen(pos)
		if u == null:
			u = _bench_unit_at_screen(pos)
		if u != null:
			_open_info(u)
			_sfx_ui("ui_click")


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
	var cell := _proj.cell_at(pos)
	if cell == BoardProjection.NONE:
		return null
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
		var ncx := cr.position.x + cr.size.x * 0.5
		if sp.flip_h:
			ncx = ts.x - ncx
		return sp.position + Vector2(
			ncx * sp.scale.x,
			(cr.position.y + cr.size.y) * sp.scale.y)
	return v.position


## 布阵高亮：影响格半透明填充，来源格绿框，命中的友军金框。
func _draw_aura_cells() -> void:
	if not AURAS_ENABLED:
		return
	var state := _aura_preview_now()
	if state.is_empty():
		return
	var pv: Dictionary = state["preview"]
	var target_cells := {}
	for t: BattleUnit in pv.get("targets", []):
		var r := t.cell_rect()
		for ty in range(r.position.y, r.end.y):
			for tx in range(r.position.x, r.end.x):
				target_cells[Vector2i(tx, ty)] = true
	for cell: Vector2i in pv.get("cells", []):
		var hit: bool = target_cells.has(cell)
		var poly := _proj.cell_polygon(cell)
		draw_colored_polygon(poly, Color(0.98, 0.76, 0.30, 0.26) if hit else Color(0.32, 0.78, 0.92, 0.20))
		_outline(poly, Color(1.0, 0.88, 0.50, 0.90) if hit else Color(0.55, 0.92, 1.0, 0.70))
	_outline(_proj.cell_polygon(state["owner_cell"]), Color(0.60, 1.0, 0.62, 0.95), 2.0)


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
	var y := RIGHT_RECT.position.y + 74.0
	for u: BattleUnit in list:
		if y > RIGHT_RECT.end.y - 24.0:
			break
		out.append({
			"unit": u,
			"rect": Rect2(RIGHT_RECT.position.x + 4, y, RIGHT_RECT.size.x - 8, 23),
		})
		y += 24.0
	return out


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


# ---------------------------------------------------------------------------
# 单位信息弹窗（右键）
# ---------------------------------------------------------------------------

func _build_info_ui() -> void:
	_info_layer = CanvasLayer.new()
	_info_layer.layer = 20
	add_child(_info_layer)
	_info_panel = UnitPanel960.new()
	_info_panel.name = "UnitPanel"
	_info_panel.visible = false
	_info_layer.add_child(_info_panel)
	_info_panel.setup(self)


## 这个人现在画在屏幕的哪一列；备战席的按格子算。
func _unit_screen_x(u: BattleUnit) -> float:
	if _units.has(u):
		return _unit_draw_foot(u).x
	for slot in _run.bench.size():
		var entry: Variant = _run.bench[slot]
		if entry != null and entry.get("unit", null) == u:
			return _bench_foot(slot).x
	return 0.0


func _open_info(u: BattleUnit) -> void:
	_info_unit = u
	_info_panel.open(u)
	_info_equip_rects = _info_panel.equip_rects


func _close_info() -> void:
	_info_unit = null
	if _info_panel != null:
		_info_panel.close()


func _refresh_info() -> void:
	if _info_unit == null or _info_panel == null or not _info_panel.visible:
		return
	_info_panel.refresh()
	_info_equip_rects = _info_panel.equip_rects


# ---------------------------------------------------------------------------
# 单位数值：平时的底子 + 开战后的加成
# ---------------------------------------------------------------------------

## 开战前记下每个人的底子，战斗中用它算加成。
func _record_base_stats() -> void:
	_base_stats.clear()
	for u: BattleUnit in _units:
		_base_stats[u] = _raw_stats(u)


func _raw_stats(u: BattleUnit) -> Dictionary:
	return {
		"hp": u.max_hp, "atk": u.atk, "def": u.defense, "range": u.attack_range,
		"speed": 10.0 / maxf(0.1, u.atk_speed),
		"crit": roundi(100.0 * (u.crit_chance if u.crit_chance >= 0.0 else BattleSim.CRIT_CHANCE)),
		"shield": u.shield, "mana": u.max_mana,
	}


## {hp/atk/def/range/speed/crit/shield/mana: [底子, 加成]}；准备阶段的加成是“开战后会多多少”。
func _unit_stats(u: BattleUnit) -> Dictionary:
	var base := _raw_stats(u)
	var now := base
	if _run.is_battle():
		base = _base_stats.get(u, base)
	elif _can_preview():
		var copy: BattleUnit = _battle_preview().get(u, null)
		if copy != null:
			now = _raw_stats(copy)
		elif u.side == 0:
			now = base.duplicate()
			now["hp"] += u.perm_hp + u.perm_hp_relic
	var out := {}
	for key: String in base:
		out[key] = [base[key], now[key] - base[key]]
	return out


func _can_preview() -> bool:
	return _run.is_prepare() or _run.is_choosing()


## 用棋盘副本另起一场，走完开战那一步，读数后丢掉；真实单位、存档和随机数都不动。
## 返回 {真实单位: 开战后的副本}；站位、装备、遗物都没变就用上次的结果。
func _battle_preview() -> Dictionary:
	var key := [_run.relics, _run.clauses, _run.next_fight, _run.level]
	for u: BattleUnit in _units:
		key.append([u.get_instance_id(), u.id, u.star, u.x, u.y, u.equips, u.max_hp, u.atk, u.defense,
			u.perm_hp, u.perm_hp_relic, u.next_hp_cut, u.next_silence])
	var stamp := var_to_str(key)
	if stamp == _preview_key:
		return _preview_units
	_preview_key = stamp
	_preview_units = {}
	preview_runs += 1
	var copies: Array = []
	var test_sim := BattleSim.new(1)
	test_sim.bounds = Rect2i(0, 0, COLS, ROWS)
	var res := EffectResolver.new(DataLoader.table("effects"))
	test_sim.resolver = res
	test_sim.event_sink = res.fire
	test_sim.before_action = res.refresh_conditions
	_add_battle_rules(test_sim)
	for u: BattleUnit in _units:
		if not u.is_alive():
			continue
		var copy := BattleUnit.from_dict(u.to_dict())
		copies.append(copy)
		test_sim.add_unit(copy)
		_preview_units[u] = copy
	for side in 2:
		_apply_side_synergy(side, copies.filter(func(c: BattleUnit) -> bool: return c.side == side), res, copies)
	res.refresh_conditions()
	test_sim.start_battle()
	test_sim.event_sink = Callable()
	test_sim.before_action = Callable()
	return _preview_units


## 弹窗立绘：我方用 64 画布原图（放大 2 倍正好填满），敌方用场上贴图。
func _info_texture(u: BattleUnit) -> Texture2D:
	var card: Dictionary = _card_by_id.get(u.id, {})
	var tex: Texture2D = _shop_textures.get(String(card.get("tex", "")), null)
	return tex if u.side == 0 and tex != null else _unit_texture(u)


func _side_text(u: BattleUnit) -> String:
	return "我方" if u.side == 0 else "敌方"


## 杂兵：普通灰白，6 档暴徒略微偏暖色。
func _unit_tint(u: BattleUnit) -> Color:
	if u != null and u.is_token:
		var rule := _orc_rule()
		if rule != null and rule.is_brute(u):
			return Color(1.0, 0.78, 0.68)
	return Color.WHITE


func _display_name(u: BattleUnit) -> String:
	if u.is_token:
		var rule := _orc_rule()
		if rule != null and rule.is_brute(u):
			return OrcRules.BRUTE_NAME
		return OrcRules.TOKEN_NAME
	var row: Dictionary = DataLoader.get_character(u.id) if u.side == 0 else DataLoader.get_monster(u.id)
	if u.side == 1 and row.is_empty():
		row = DataLoader.get_character(u.id)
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


## 从当前视图取立绘：Sprite2D / AnimatedSprite2D 都兼容。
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
	return null
