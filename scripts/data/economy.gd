class_name Economy
extends RefCounted
## 经济与定价常量（镜像 2026-12-10 定版飞书数值表 / 《肉鸽自走棋-策划案》）。
## 数值源以飞书为准；此处供代码快速读取，改动请同步飞书与策划案。
## 注意：下列稀有度价格为「角色（棋子）」价格，与【装备价格无关】。

## 角色（棋子）购买价格：普通/优秀/卓越/英雄/传说/神话（对应 DataEnums.Rarity）
const UNIT_RARITY_COST: Array[int] = [10, 20, 30, 50, 100, 200]

## 队伍等级：基础 6 级，彩蛋/随机事件最高 7 级。
const LEVEL_MAX: int = 6
const LEVEL_MAX_EASTER: int = 7
## 升级经验（1→2 ... 5→6）。
const LEVEL_UP_COST: Array[int] = [200, 400, 800, 1600, 2800]

## 起始金币 / 保险单（保险单 = 血量）。
const START_GOLD: int = 50
const START_INSURANCE: int = 3

## 经济：每回合基础金币。
const GOLD_PER_ROUND: int = 100
## 利息：每 100 金 +10，上限 50。
const INTEREST_PER_GOLD: int = 100
const INTEREST_STEP: int = 10
const INTEREST_CAP: int = 50
## 失去第 1 / 2 / 3 份保险时的赔付（掉 1 点保险给玩家的补偿）。
const INSURANCE_LOSS_COMPENSATION: Array[int] = [500, 1000, 2000]

## 商店：刷新 20 / 购买经验 50 金、每次 50 经验、5 槽。
const REFRESH_COST: int = 20
const XP_COST: int = 50
const XP_PER_BUY: int = 50
const XP_PER_NODE: int = 20
const SHOP_SLOTS: int = 5

## 规则：事件等效金币 / 通关场上价值（1★原价，2★×3，3★×9）。
const EVENT_GOLD: int = 200
const CLEAR_BOARD_VALUE: int = 800
## 消费保留：至少留 50 金；利息上限对应 500 金。
const SPEND_RESERVE_MIN: int = 50
const SPEND_RESERVE_CAP: int = 500

## 出售退款：1★ 100%，2★ 290%，3★ 890%（按投入扣 10% 手续费）。
const SELL_REFUND_MULT: Array[float] = [1.0, 2.9, 8.9]

## 升星倍率（1★ / 2★ / 3★，作用于 hp / atk）
const STAR_HP_MULT: Array[float] = [1.0, 1.8, 2.8]
const STAR_ATK_MULT: Array[float] = [1.0, 1.8, 2.8]

## 升星规则：三合一（集齐 3 个相同角色合成升 1 星）
const STAR_UP_RULE: String = "merge3"


## 按角色稀有度枚举取购买价格；越界返回 -1。
static func unit_rarity_cost(rarity: int) -> int:
	if rarity < 0 or rarity >= UNIT_RARITY_COST.size():
		return -1
	return UNIT_RARITY_COST[rarity]


## 按星级(1~3)取 hp / atk 倍率。
static func star_hp_mult(star: int) -> float:
	return STAR_HP_MULT[clampi(star - 1, 0, STAR_HP_MULT.size() - 1)]

static func star_atk_mult(star: int) -> float:
	return STAR_ATK_MULT[clampi(star - 1, 0, STAR_ATK_MULT.size() - 1)]


## 出售退款：base 为 1★ 基础价；2★/3★ 按投入扣 10% 手续费。
static func sell_refund(base: int, star: int) -> int:
	var mult := SELL_REFUND_MULT[clampi(star - 1, 0, SELL_REFUND_MULT.size() - 1)]
	return maxi(0, int(round(float(base) * mult)))
