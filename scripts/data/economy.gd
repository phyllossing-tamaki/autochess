class_name Economy
extends RefCounted
## 经济与定价常量（镜像 2026-12-10 定版飞书数值表 / 《肉鸽自走棋-策划案》）。
## 数值源以飞书为准；此处供代码快速读取，改动请同步飞书与策划案。
## 注意：下列稀有度价格为「角色（棋子）」价格，与【装备价格无关】。

## 角色（棋子）购买价格：普通/优秀/卓越/英雄/传说/神话（对应 DataEnums.Rarity）
const UNIT_RARITY_COST: Array[int] = [10, 20, 30, 50, 100, 200]

## 暂不上架：占位神话角色，还没有技能和设计（只在正式流程商店隐藏，数据表不改）。
const SHOP_HIDDEN_IDS: Array[String] = ["CH_034", "CH_035"]

## 队伍等级：基础 6 级，彩蛋/随机事件最高 7 级。
const LEVEL_MAX: int = 6
const LEVEL_MAX_EASTER: int = 7
## 升级经验（1→2 ... 5→6）。
const LEVEL_UP_COST: Array[int] = [200, 400, 800, 1600, 2800]
## 人口公式：初始 Lv1 为 4 人口，每升 1 级 +1；常规 Lv6=9 人口，彩蛋 Lv7=10 人口。
const POP_OFFSET: int = 3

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
const INSURANCE_LOSS_COMPENSATION: Array[int] = [100, 150, 200]
## 选路里打赢困难对手，在正常收入外多给的金币。
const HARD_WIN_GOLD: int = 50

## 装备获取占位数值（阶段 2；概率/价格/权重集中此处）
const GEAR_QUALITY_COST: int = 40
const GEAR_LEGEND_COST: int = 80
const GEAR_TRANSFORM_COST: int = 80
const GEAR_CROWN_COST: int = 120
const GEAR_REFRESH_COST: int = 10
const GEAR_NORMAL_DROP_PCT: int = 35
const GEAR_NORMAL_DROP_PITY: int = 3
const GEAR_DROP_BASIC_PCT: int = 90
const GEAR_ELITE_PROTO_PCT: int = 30
const GEAR_REWARD_SKIP_GOLD: int = 40
const GEAR_SHOP_REFRESH_COST: int = 20
const GEAR_SHOP_SLOTS: int = 12
const GEAR_SHOP_BASIC_COST: int = 20
const GEAR_SHOP_PROTO_COST: int = 40
const GEAR_SHOP_QUALITY_COST: int = 80
const GEAR_SHOP_PROTO_PCT: int = 15
const GEAR_SHOP_GOLD: int = 50
const GEAR_SHOP_XP: int = 20
const GEAR_SELL_BASIC: int = 10
const GEAR_SELL_PROTO: int = 20
const GEAR_SELL_QUALITY: int = 40
const GEAR_SELL_LEGEND: int = 120
const GEAR_SELL_TRANSFORM: int = 70
const GEAR_SELL_CROWN: int = 180

## 商店：刷新 25 / 购买经验 50 金、每次 50 经验、5 槽；每节点免费开 1 店。
const REFRESH_COST: int = 25
## 卡池副本上限（按稀有度 普通/优秀/卓越/英雄/传说/神话）。
const RARITY_COPIES: Array[int] = [20, 15, 12, 9, 9, 9]
## 升星占用的牌池张数：1★ 1 / 2★ 3 / 3★ 9（出售按此退回牌池）。
const STAR_COPIES: Array[int] = [1, 3, 9]
const XP_COST: int = 50
const XP_PER_BUY: int = 50
const XP_PER_NODE: int = 20
const SHOP_SLOTS: int = 5

## 事件、休息处进门给的金币，和打一场的基础收入一样；利息和节点经验另算。
const EVENT_GOLD: int = 100
const REST_GOLD: int = 100
## 休息处：操练给的经验、每局最多修几次保险。
const REST_XP: int = 100
const INSURANCE_REPAIR_MAX: int = 2
## 消费保留：至少留 50 金；利息上限对应 500 金（模拟策略用）。
const SPEND_RESERVE_MIN: int = 50
const SPEND_RESERVE_CAP: int = 500

## 出售退款：1★ 100%，2★ 290%，3★ 890%（按投入扣 10% 手续费）。
const SELL_REFUND_MULT: Array[float] = [1.0, 2.9, 8.9]

## 升星倍率（1★ / 2★ / 3★，作用于 hp / atk）
const STAR_HP_MULT: Array[float] = [1.0, 1.8, 2.8]
const STAR_ATK_MULT: Array[float] = [1.0, 1.8, 2.8]

## 升星规则：三合一（集齐 3 个相同角色合成升 1 星）
const STAR_UP_RULE: String = "merge3"


## 按等级取上阵人口上限：人口 = 等级 + POP_OFFSET（Lv1=4、Lv6=9、Lv7 彩蛋=10）。
static func population_for_level(level: int) -> int:
	return clampi(level, 1, LEVEL_MAX_EASTER) + POP_OFFSET


## 按角色稀有度枚举取购买价格；越界返回 -1。
static func unit_rarity_cost(rarity: int) -> int:
	if rarity < 0 or rarity >= UNIT_RARITY_COST.size():
		return -1
	return UNIT_RARITY_COST[rarity]


## 按稀有度枚举取牌池副本数（DataEnums.Rarity 0~5）；越界返回 0。
static func rarity_copies(rarity: int) -> int:
	if rarity < 0 or rarity >= RARITY_COPIES.size():
		return 0
	return RARITY_COPIES[rarity]


## 按星级取占用 / 退回牌池的张数（1★=1，2★=3，3★=9）。
static func star_copies(star: int) -> int:
	return STAR_COPIES[clampi(star - 1, 0, STAR_COPIES.size() - 1)]


## 按星级(1~3)取 hp / atk 倍率。
static func star_hp_mult(star: int) -> float:
	return STAR_HP_MULT[clampi(star - 1, 0, STAR_HP_MULT.size() - 1)]

static func star_atk_mult(star: int) -> float:
	return STAR_ATK_MULT[clampi(star - 1, 0, STAR_ATK_MULT.size() - 1)]


## 出售退款：base 为 1★ 基础价；2★/3★ 按投入扣 10% 手续费。
static func sell_refund(base: int, star: int) -> int:
	var mult := SELL_REFUND_MULT[clampi(star - 1, 0, SELL_REFUND_MULT.size() - 1)]
	return maxi(0, int(round(float(base) * mult)))
