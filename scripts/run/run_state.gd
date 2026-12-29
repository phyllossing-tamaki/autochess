# -*- coding: utf-8 -*-
## 一局内的可持久化状态：经济、等级、保险单、回合、连胜/连败、备战席、商店。
## 只放数据与纯规则；贴图、战斗 sim、输入/拖拽留在场景层。
## 这样后续回合/经济系统可以直接读写 RunState，也方便存档与单测。
class_name RunState
extends RefCounted

const BENCH_SLOTS := 9
const SHOP_SLOTS := Economy.SHOP_SLOTS
const SHOP_RARITIES: Array[String] = ["普通", "优秀", "卓越", "英雄", "传说", "神话"]
const START_GOLD := Economy.START_GOLD
const START_INSURANCE := Economy.START_INSURANCE
const START_LEVEL := 1

## 装备/锻造（§11）
const EQUIP_SLOTS := 3
const TRANSFORM_UNDEAD_ID := "EQP_042"
const UNDEAD_RACE := "亡灵"
const FORGE_OPTION_COUNT := 3
const FORGE_REFRESH_COST := 10
const FORGE_QUALITY_COST := 40
const FORGE_LEGEND_COST := 80
const FORGE_MYTHIC_COST := 120

## 狩猎积分簿（待调）：计分与奖励分数线集中放这一处。
const HUNT_POINTS_KILL := 1
const HUNT_POINTS_EXECUTE := 2
const HUNT_POINTS_BOSS := 5
const HUNT_THRESHOLDS: Array[int] = [20, 50, 90, 140]
const HUNT_REPEAT_STEP := 40
const HUNT_GOLD_REWARD := 50
const HUNT_RELIC_ID := "REL_010"

## 一局内的阶段：准备（买/上阵）→ 战斗 → 结算 → 下一回合准备；正式流程另有选对手/通关/结束。
enum Phase { PREPARE, BATTLE, SETTLE, GAME_OVER, CHOOSE, CLEARED, STAGE_END }

var phase: Phase = Phase.PREPARE

var gold: int = START_GOLD
var level: int = START_LEVEL
var exp: int = 0
## 保险单 = 血量；基础 3 份，失败 -1。失去全部保险后仍可继续，再失败 1 次才出局。
var insurance: int = START_INSURANCE
## 是否已出局（第 4 次失败；0 保险但不 defeated 时仍可通关）。
var defeated: bool = false
var round_num: int = 1
var win_streak: int = 0
var loss_streak: int = 0

## 备战席：9 槽，空槽为 null；占用槽为 {id, tex_key, name, cost, unit: BattleUnit}。
var bench: Array = []
## 棋盘快照（场景层写入；存档用）：[{id, x, y, star, stats}]。
var board: Array = []
## 商店：5 张卡（卡池字典副本 + sold 标记）。
var shop: Array = []
var shop_locked: bool = false
var shop_roll: int = 0
## 卡池副本余量（id -> 剩余张数）；空字典 = 未启用副本上限（兼容旧测试/旧池）。
## 计入规则：shop 里未售出的卡、备战席/棋盘上的单位都从池里扣掉；出售 / 免费刷新时退回。
var card_pool: Dictionary = {}

## 商店抽卡随机源（可按测试种子固定）。
var rng := RandomNumberGenerator.new()

## 最近一次结算明细，供结算 UI 读取。
var last_settle: Dictionary = {}

## 背包：装备 id（可重复）。
var inventory: Array[String] = []
## 已拥有的遗物 id。
var relics: Array[String] = []
## 深渊核心（神话锻造材料）。
var abyss_cores: int = 0
## 优质锻造候选缓存：base_id -> Array[String]（打开界面保留，刷新才重掷）。
var forge_cache: Dictionary = {}
## 狩猎积分簿：签约标记、本局累计积分、已领到第几档（旧存档缺字段按没签处理）。
var hunt_ledger_signed: bool = false
var hunt_points: int = 0
var hunt_reward_tier: int = 0
## 正式流程（阶段 1 第 2 步）：整局种子、段/格、选路选项与累计统计。
var run_flow: bool = false
var run_seed: int = 0
var stage: int = 1
var cell: int = 1
var battle_index: int = 0
var route_options: Array[Dictionary] = []
var route_pick: int = -1
var last_theme: String = ""
var battles_lost: int = 0
## 角色 id -> 本局累计伤害（含分裂幼体算回本体）。
var damage_by_id: Dictionary = {}


func _init() -> void:
	rng.randomize()
	reset()


func reset() -> void:
	phase = Phase.PREPARE
	gold = START_GOLD
	level = START_LEVEL
	exp = 0
	insurance = START_INSURANCE
	defeated = false
	round_num = 1
	win_streak = 0
	loss_streak = 0
	bench.clear()
	for i in BENCH_SLOTS:
		bench.append(null)
	board.clear()
	shop.clear()
	shop_locked = false
	shop_roll = 0
	card_pool.clear()
	last_settle = {}
	inventory.clear()
	relics.clear()
	abyss_cores = 0
	forge_cache.clear()
	hunt_ledger_signed = false
	hunt_points = 0
	hunt_reward_tier = 0
	run_flow = false
	run_seed = 0
	stage = 1
	cell = 1
	battle_index = 0
	route_options.clear()
	route_pick = -1
	last_theme = ""
	battles_lost = 0
	damage_by_id.clear()
	# 开局 1 件随机基础装备
	grant_random_basic_equipment()


## 人口上限：人口 = 等级 + 3；Lv1 初始 4 人口，常规 Lv6=9 人口，彩蛋 Lv7=10 人口。
func population_cap() -> int:
	return Economy.population_for_level(level)


## 当前等级升下一级需要的经验；满级返回 -1。
func xp_to_next_level() -> int:
	if level >= Economy.LEVEL_MAX:
		return -1
	return Economy.LEVEL_UP_COST[clampi(level - 1, 0, Economy.LEVEL_UP_COST.size() - 1)]


## 加经验并自动升级（支持一次跨多级）。
func add_exp(amount: int) -> int:
	if amount <= 0:
		return 0
	exp += amount
	var levels := 0
	while level < Economy.LEVEL_MAX:
		var need := xp_to_next_level()
		if need < 0 or exp < need:
			break
		exp -= need
		level += 1
		levels += 1
	return levels


## 每个节点自动获得的经验（不花金币）。
func add_node_xp() -> int:
	return add_exp(Economy.XP_PER_NODE)


# ---------------------------------------------------------------------------
# 战斗结算 / 经济
# ---------------------------------------------------------------------------

func can_afford(cost: int) -> bool:
	return cost >= 0 and gold >= cost


func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	gold -= cost
	return true


func gain(amount: int) -> void:
	gold = maxi(0, gold + amount)


## 记录一回合结果；失败扣 1 份保险并按失去第 N 份保险给补偿。
## 3 份保险全部失去后仍可继续；再失败 1 次才 defeated。
## 返回本回合获得的保险赔付（胜利/已出局为 0）。
func record_round(win: bool) -> int:
	round_num += 1
	if win:
		win_streak += 1
		loss_streak = 0
		return 0
	loss_streak += 1
	win_streak = 0
	battles_lost += 1
	if defeated:
		return 0
	if insurance <= 0:
		defeated = true
		return 0
	var lost_index := START_INSURANCE - insurance
	insurance -= 1
	var comp := 0
	if lost_index >= 0 and lost_index < Economy.INSURANCE_LOSS_COMPENSATION.size():
		comp = Economy.INSURANCE_LOSS_COMPENSATION[lost_index]
		gold += comp
	return comp


func is_defeated() -> bool:
	return defeated


func insurance_lost() -> int:
	return mini(START_INSURANCE, START_INSURANCE - insurance)


# ---------------------------------------------------------------------------
# 回合阶段 / 结算
# ---------------------------------------------------------------------------

func is_prepare() -> bool:
	return phase == Phase.PREPARE


func is_battle() -> bool:
	return phase == Phase.BATTLE


func is_settle() -> bool:
	return phase == Phase.SETTLE


func is_game_over() -> bool:
	return phase == Phase.GAME_OVER


func is_choosing() -> bool:
	return phase == Phase.CHOOSE


func is_run_over() -> bool:
	return phase == Phase.GAME_OVER or phase == Phase.CLEARED or phase == Phase.STAGE_END


## 利息：每 100 金 +10，上限 50；按结算前手头金币计算。
@warning_ignore("integer_division")
func interest_income() -> int:
	var per := maxi(1, Economy.INTEREST_PER_GOLD)
	return mini(Economy.INTEREST_CAP, (gold / per) * Economy.INTEREST_STEP)


## 准备 → 战斗；只有 PREPARE 且未出局才能开战。
func begin_battle() -> bool:
	if phase != Phase.PREPARE or defeated:
		return false
	phase = Phase.BATTLE
	return true


## 战斗结束结算：利息 + 基础收入 + 事件金币 + 保险赔付 + 节点经验。
## node_type: battle / boss / event / shop_rest。reward_gold：打赢才给的额外金币（困难对手）。
func settle_round(win: bool, node_type: String = "battle", reward_gold: int = 0) -> Dictionary:
	if phase != Phase.BATTLE:
		return {}
	var gold_before := gold
	var round_before := round_num
	var level_before := level
	var interest := interest_income()
	var comp := record_round(win)
	var base := 0
	if node_type == "battle" or node_type == "boss":
		base = Economy.GOLD_PER_ROUND
	var event := 0
	if node_type == "event":
		event = Economy.EVENT_GOLD
	var reward := maxi(0, reward_gold) if win else 0
	gold += interest + base + event + reward
	var xp_gained := 0
	if not defeated:
		xp_gained = Economy.XP_PER_NODE
		add_node_xp()
	phase = Phase.GAME_OVER if defeated else Phase.SETTLE
	var equip_reward := ""
	if win and (node_type == "battle" or node_type == "boss"):
		equip_reward = grant_random_basic_equipment()
	last_settle = {
		"round": round_before,
		"win": win,
		"node_type": node_type,
		"interest": interest,
		"base": base,
		"event": event,
		"reward_gold": reward,
		"compensation": comp,
		"total_income": interest + base + event + reward + comp,
		"gold_before": gold_before,
		"gold_after": gold,
		"xp": xp_gained,
		"level_before": level_before,
		"level_after": level,
		"defeated": defeated,
		"phase": phase,
		"equip_reward": equip_reward,
	}
	return last_settle


## 结算 → 下一回合准备；出局后不可推进。
func advance_round() -> bool:
	if phase != Phase.SETTLE:
		return false
	phase = Phase.PREPARE
	return true


# ---------------------------------------------------------------------------
# 正式流程：进入节点 → 处理（战斗等）→ 离开节点
# ---------------------------------------------------------------------------

## 新开一局：先固定商店/奖励随机源，再重置，进入第 1 段第 1 格选路。
func start_flow(p_seed: int) -> void:
	rng.seed = p_seed
	reset()
	run_flow = true
	run_seed = p_seed
	stage = 1
	cell = 1
	enter_node()


## 进入当前段/格：抽出本格选项，等待玩家选择。
func enter_node() -> void:
	route_options = RunRoute.options(run_seed, stage, cell, last_theme)
	route_pick = -1
	phase = Phase.CHOOSE


## 选定一个选项（只能选一次）；战斗/ Boss 进入准备阶段。
func choose_option(i: int) -> bool:
	if phase != Phase.CHOOSE or route_pick != -1:
		return false
	if i < 0 or i >= route_options.size():
		return false
	var option: Dictionary = route_options[i]
	var type := str(option.get("type", ""))
	if type != RunRoute.TYPE_BATTLE and type != RunRoute.TYPE_BOSS:
		push_error("[RunState] 还没做的选项类型：%s" % type)
		return false
	route_pick = i
	battle_index += 1
	phase = Phase.PREPARE
	return true


func current_option() -> Dictionary:
	if route_pick < 0 or route_pick >= route_options.size():
		return {}
	return route_options[route_pick]


## 离开当前节点（只允许在结算后）：更新上一场类别，走到下一格或结束本局。
func leave_node() -> bool:
	if phase != Phase.SETTLE:
		return false
	var option := current_option()
	var type := str(option.get("type", ""))
	if type == RunRoute.TYPE_BATTLE or type == RunRoute.TYPE_BOSS:
		var enc := RunRoute.encounter(str(option.get("encounter", "")))
		last_theme = str(enc.get("theme", ""))
	var next := RunRoute.next_cell(stage, cell)
	if next != Vector2i.ZERO:
		stage = next.x
		cell = next.y
		enter_node()
		return true
	var won := bool(last_settle.get("win", false))
	if type == RunRoute.TYPE_BOSS and won:
		phase = Phase.CLEARED
	else:
		phase = Phase.STAGE_END
	return true


# ---------------------------------------------------------------------------
# 备战席
# ---------------------------------------------------------------------------

func bench_count() -> int:
	var n := 0
	for entry: Variant in bench:
		if entry != null:
			n += 1
	return n


func first_empty_bench() -> int:
	for i in bench.size():
		if bench[i] == null:
			return i
	return -1


func bench_at(slot: int) -> Variant:
	if slot < 0 or slot >= bench.size():
		return null
	return bench[slot]


## 从槽里取出单位（槽清空）；返回 entry 或 null。
func take_bench(slot: int) -> Variant:
	var entry: Variant = bench_at(slot)
	if entry == null:
		return null
	bench[slot] = null
	return entry


func put_bench(slot: int, entry: Dictionary) -> bool:
	if slot < 0 or slot >= bench.size():
		return false
	bench[slot] = entry
	return true


## 放入最左侧空槽；返回槽位，满则 -1。
func place_first_empty(entry: Dictionary) -> int:
	var slot := first_empty_bench()
	if slot < 0:
		return -1
	bench[slot] = entry
	return slot


func swap_bench(a: int, b: int) -> void:
	if a < 0 or b < 0 or a >= bench.size() or b >= bench.size():
		return
	var tmp: Variant = bench[a]
	bench[a] = bench[b]
	bench[b] = tmp


func bench_index_of(unit: BattleUnit) -> int:
	if unit == null:
		return -1
	for i in bench.size():
		var entry: Variant = bench[i]
		if entry != null and entry.get("unit", null) == unit:
			return i
	return -1


## 商店卡 -> 备战席 entry；单位已创建但不加入 sim，等上阵/出售。
func new_bench_entry(card: Dictionary) -> Dictionary:
	var u := BattleUnit.from_row(card.get("stats", {}), 0, 0, 0)
	u.id = String(card.get("id", "CH_000"))
	return {
		"id": u.id,
		"tex_key": String(card.get("tex", "")),
		"name": String(card.get("name", u.id)),
		"cost": maxi(1, int(card.get("cost", Economy.UNIT_RARITY_COST[0]))),
		"unit": u,
	}


# ---------------------------------------------------------------------------
# 商店
# ---------------------------------------------------------------------------

## 取可购买的商店卡；已售/越界返回空字典。
func shop_card(index: int) -> Dictionary:
	if index < 0 or index >= shop.size():
		return {}
	var card: Dictionary = shop[index]
	if bool(card.get("sold", false)):
		return {}
	return card


func mark_sold(index: int) -> void:
	if index >= 0 and index < shop.size():
		shop[index]["sold"] = true


## 初始化/重置牌池副本：pool 里每张卡按稀有度给 N 份（普通20/优秀15/卓越12/英雄9/传说9/神话9）。
func init_card_pool(pool: Array) -> void:
	card_pool.clear()
	for card: Dictionary in pool:
		var id := String(card.get("id", "")).strip_edges()
		if id == "" or card_pool.has(id):
			continue
		var copies := Economy.rarity_copies(DataEnums.rarity(card.get("rarity", "")))
		if copies <= 0:
			copies = Economy.RARITY_COPIES[0]
		card_pool[id] = copies


## 出售退回牌池：1★=1 张、2★=3 张、3★=9 张。未启用副本上限时不做任何事。
func return_copies_to_pool(id: String, star: int) -> void:
	if card_pool.is_empty() or id == "":
		return
	card_pool[id] = int(card_pool.get(id, 0)) + Economy.star_copies(star)


## 3★ 后该棋不再刷出：把牌池余量清零（见 docs/economy_sim.md）。
func remove_card_from_pool(id: String) -> void:
	if card_pool.is_empty() or id == "":
		return
	card_pool[id] = 0


## 尚未售出的商店卡退回牌池（刷新前调用；每槽 1 张）。
func _return_unsold_shop_to_pool() -> void:
	if card_pool.is_empty():
		return
	for card: Variant in shop:
		if typeof(card) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = card
		if bool(d.get("sold", false)):
			continue
		var id := String(d.get("id", ""))
		if id != "":
			card_pool[id] = int(card_pool.get(id, 0)) + 1


## 刷新商店；锁定时不刷新（force=true 可强制，测试用）。
func roll_shop(pool: Array, force: bool = false) -> void:
	if shop_locked and not force:
		return
	if pool.is_empty():
		shop.clear()
		return
	shop.clear()
	for i in SHOP_SLOTS:
		var card: Dictionary = (pool[(shop_roll + i) % pool.size()] as Dictionary).duplicate(true)
		card["sold"] = false
		shop.append(card)


## 刷新按钮：轮换卡池并重掷（锁定状态下 shop_roll 仍递增，与旧行为一致）。
func reroll(pool: Array) -> void:
	shop_roll += 1
	roll_shop(pool)


## 按等级概率抽 5 张：probs = [普通, 优秀, 卓越, 英雄, 传说, 神话]%。
## 某稀有度池为空时，优先向下找最近可用稀有度（例：6 级没传说/神话就落回英雄）。
func roll_shop_weighted(pool: Array, probs: Array, force: bool = false) -> void:
	if shop_locked and not force:
		return
	_return_unsold_shop_to_pool()
	shop.clear()
	if pool.is_empty():
		return
	var by_rarity: Dictionary = {}
	for card: Dictionary in pool:
		var rarity := String(card.get("rarity", ""))
		if not by_rarity.has(rarity):
			by_rarity[rarity] = []
		by_rarity[rarity].append(card)
	var limited := not card_pool.is_empty()
	for i in SHOP_SLOTS:
		var rarity := _weighted_rarity(probs)
		var candidates: Array = _candidates_for(by_rarity, rarity)
		if candidates.is_empty():
			if limited:
				continue
			candidates = pool
		var pick: Dictionary
		if limited:
			pick = (_pick_from_pool(candidates) as Dictionary).duplicate(true)
			var pick_id := String(pick.get("id", ""))
			card_pool[pick_id] = maxi(0, int(card_pool.get(pick_id, 0)) - 1)
		else:
			pick = (candidates[rng.randi_range(0, candidates.size() - 1)] as Dictionary).duplicate(true)
		pick["sold"] = false
		shop.append(pick)


## 按牌池余量加权抽 1 张（每张副本等概率）。
func _pick_from_pool(candidates: Array) -> Dictionary:
	var total := 0
	for c: Dictionary in candidates:
		total += maxi(0, int(card_pool.get(String(c.get("id", "")), 0)))
	if total <= 0:
		return candidates[0]
	var roll := rng.randi_range(1, total)
	var acc := 0
	for c: Dictionary in candidates:
		acc += maxi(0, int(card_pool.get(String(c.get("id", "")), 0)))
		if roll <= acc:
			return c
	return candidates[0]


func _weighted_rarity(probs: Array) -> String:
	var total := 0
	for v: Variant in probs:
		total += maxi(0, int(v))
	if total <= 0:
		return SHOP_RARITIES[0]
	var roll := rng.randi_range(1, total)
	var acc := 0
	for i in mini(probs.size(), SHOP_RARITIES.size()):
		acc += maxi(0, int(probs[i]))
		if roll <= acc:
			return SHOP_RARITIES[i]
	return SHOP_RARITIES[0]


func _candidates_for(by_rarity: Dictionary, rarity: String) -> Array:
	var idx := SHOP_RARITIES.find(rarity)
	if idx < 0:
		idx = 0
	for i in range(idx, -1, -1):
		var list := _rarity_candidates(by_rarity, SHOP_RARITIES[i])
		if not list.is_empty():
			return list
	for i in range(idx + 1, SHOP_RARITIES.size()):
		var list := _rarity_candidates(by_rarity, SHOP_RARITIES[i])
		if not list.is_empty():
			return list
	return []


## 某个稀有度的候选；启用牌池时只保留还有副本的棋。
func _rarity_candidates(by_rarity: Dictionary, rarity: String) -> Array:
	if not by_rarity.has(rarity):
		return []
	var raw: Array = by_rarity[rarity]
	if card_pool.is_empty():
		return raw
	var out: Array = []
	for card: Variant in raw:
		if typeof(card) != TYPE_DICTIONARY:
			continue
		var id := String((card as Dictionary).get("id", ""))
		if int(card_pool.get(id, 0)) > 0:
			out.append(card)
	return out


# ---------------------------------------------------------------------------
# 装备：穿戴 / 卸下 / 限制 / 锻造 / 合并 / 出售 / 奖励
# ---------------------------------------------------------------------------

func _equip_index() -> Dictionary:
	return RuleData.index("equipment")


func _equip_row(eqp_id: String) -> Dictionary:
	var row: Variant = _equip_index().get(eqp_id, {})
	return row if row is Dictionary else {}


func _char_row(unit: BattleUnit) -> Dictionary:
	if unit == null:
		return {}
	var row: Variant = RuleData.index("characters").get(unit.id, {})
	return row if row is Dictionary else {}


## 能否把 eqp_id 装到 unit 上：空串 = 可以，否则返回中文原因。
## board_units 用于“每队最多 1 件神话”的团队检查（同 side 单位）；
## 转职装备不限制每队件数，但同一角色不能重复携带同一种转职。
func can_equip(unit: BattleUnit, eqp_id: String, board_units: Array = []) -> String:
	if unit == null:
		return "单位不存在"
	var row := _equip_row(eqp_id)
	if row.is_empty():
		return "装备不存在"
	if unit.equips.size() >= EQUIP_SLOTS:
		return "装备栏已满（最多 %d 件）" % EQUIP_SLOTS
	var rarity := str(row.get("rarity", "")).strip_edges()
	var grant := str(row.get("grant_trait", "")).strip_edges()
	if grant == "" and eqp_id == TRANSFORM_UNDEAD_ID:
		grant = "race:亡灵"
	if grant != "":
		var gp := grant.split(":", true, 1)
		if gp.size() == 2:
			var gcat := gp[0].strip_edges()
			var gname := gp[1].strip_edges()
			var crow := _char_row(unit)
			if str(crow.get("class", "")).strip_edges() == "独立":
				return "独立职业不能装备转职装备"
			if str(crow.get(gcat, "")).strip_edges() == gname:
				return "%s不能装备%s" % [gname, str(row.get("name_zh", "转职"))]
			if _unit_has_grant_trait(unit, grant):
				return "同一种转职装备不能重复携带"
	if rarity == "传说" and _unit_has_rarity(unit, "传说"):
		return "每名角色最多携带 1 件传说装备"
	if rarity == "神话":
		for bu: BattleUnit in _team_units(unit, board_units):
			if _unit_has_rarity(bu, "神话"):
				return "每队最多携带 1 件神话装备"
	return ""


func _unit_has_grant_trait(unit: BattleUnit, grant: String) -> bool:
	if unit == null:
		return false
	for eqp_id: String in unit.equips:
		var row := _equip_row(eqp_id)
		var g := str(row.get("grant_trait", "")).strip_edges()
		if g == "" and eqp_id == TRANSFORM_UNDEAD_ID:
			g = "race:亡灵"
		if g == grant:
			return true
	return false


## 同队单位（传入的 board_units + 备战席 + 单位自身，按单位去重且同 side）。
func _team_units(unit: BattleUnit, board_units: Array) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	if unit == null:
		return out
	var seen := {}
	var candidates: Array = []
	candidates.append_array(board_units)
	for entry: Variant in bench:
		if entry is Dictionary:
			var raw: Variant = (entry as Dictionary).get("unit", null)
			if raw is BattleUnit:
				candidates.append(raw)
	candidates.append(unit)
	for v: Variant in candidates:
		if not (v is BattleUnit):
			continue
		var bu: BattleUnit = v
		if bu.side != unit.side or seen.has(bu):
			continue
		seen[bu] = true
		out.append(bu)
	return out


func _unit_has_rarity(unit: BattleUnit, rarity: String) -> bool:
	if unit == null:
		return false
	for eqp_id: String in unit.equips:
		var row := _equip_row(eqp_id)
		if str(row.get("rarity", "")).strip_edges() == rarity:
			return true
	return false


## 从背包取 1 件装到单位；失败不扣背包。
func equip(unit: BattleUnit, eqp_id: String, board_units: Array = []) -> bool:
	if unit == null:
		return false
	var idx := inventory.find(eqp_id)
	if idx < 0:
		return false
	var reason := can_equip(unit, eqp_id, board_units)
	if reason != "":
		return false
	inventory.remove_at(idx)
	unit.equips.append(eqp_id)
	return true


## 卸下 1 件装备回背包。
func unequip(unit: BattleUnit, eqp_id: String) -> bool:
	if unit == null:
		return false
	var idx := unit.equips.find(eqp_id)
	if idx < 0:
		return false
	unit.equips.remove_at(idx)
	inventory.append(eqp_id)
	return true


func _inventory_count(eqp_id: String) -> int:
	return inventory.count(eqp_id)


func _remove_one_from_inventory(eqp_id: String) -> bool:
	var idx := inventory.find(eqp_id)
	if idx < 0:
		return false
	inventory.remove_at(idx)
	return true


## 每场战斗胜利 / 开局奖励：随机 1 件基础装备进背包，返回装备 id。
func grant_random_basic_equipment() -> String:
	var basics: Array[String] = []
	for row: Variant in RuleData.table("equipment"):
		if not (row is Dictionary):
			continue
		var r: Dictionary = row
		if str(r.get("rarity", "")).strip_edges() == "基础":
			var rid := str(r.get("id", ""))
			if rid != "":
				basics.append(rid)
	if basics.is_empty():
		return ""
	var pick := basics[rng.randi_range(0, basics.size() - 1)]
	inventory.append(pick)
	return pick


## 某基础装备对应的优质候选（最多 3 个；候选按 rng 决定并保留，刷新才重掷）。
## refresh=true 时花 10 金重掷（金币不足失败不扣钱也不重掷）。
func forge_options(base_id: String, refresh: bool = false) -> Array[String]:
	if refresh:
		if not spend(FORGE_REFRESH_COST):
			return forge_options(base_id, false)
		forge_cache.erase(base_id)
	if forge_cache.has(base_id):
		return _to_string_array(forge_cache[base_id])
	var rolled := _roll_forge_options(base_id)
	forge_cache[base_id] = rolled.duplicate()
	return rolled


## 候选多于一屏时刷新才有意义。
func can_refresh_forge(base_id: String) -> bool:
	return _forge_pool(base_id).size() > FORGE_OPTION_COUNT


## 刷新候选：花 10 金重掷（金币不足失败不扣钱也不重掷）。
func refresh_forge_options(base_id: String) -> Array[String]:
	return forge_options(base_id, true)


func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v: Variant in raw:
			out.append(str(v))
	return out


func _forge_pool(base_id: String) -> Array[String]:
	var pool: Array[String] = []
	for row: Variant in RuleData.table("equipment"):
		if not (row is Dictionary):
			continue
		var r: Dictionary = row
		if str(r.get("rarity", "")).strip_edges() != "优质":
			continue
		if str(r.get("forge_from", "")).strip_edges() != base_id:
			continue
		var rid := str(r.get("id", ""))
		if rid != "":
			pool.append(rid)
	return pool


func _roll_forge_options(base_id: String) -> Array[String]:
	var pool := _forge_pool(base_id)
	if pool.size() <= FORGE_OPTION_COUNT:
		return pool
	var active := _active_synergy_names()
	var match_pool: Array[String] = []
	var generic_pool: Array[String] = []
	for id: String in pool:
		var r := _equip_row(id)
		var text := "%s|%s|%s|%s" % [
			str(r.get("tags", "")), str(r.get("effect_zh", "")),
			str(r.get("name_zh", "")), str(r.get("note", "")),
		]
		var matched := false
		for syn_name: String in active:
			if syn_name != "" and text.contains(syn_name):
				matched = true
				break
		if matched:
			match_pool.append(id)
		var tags := str(r.get("tags", "")).strip_edges()
		if tags == "" or text.contains("通用"):
			generic_pool.append(id)
	var picked: Array[String] = []
	if not match_pool.is_empty():
		picked.append(match_pool[rng.randi_range(0, match_pool.size() - 1)])
	var generic_left: Array[String] = []
	for id: String in generic_pool:
		if not picked.has(id):
			generic_left.append(id)
	if not generic_left.is_empty():
		picked.append(generic_left[rng.randi_range(0, generic_left.size() - 1)])
	var remaining: Array[String] = []
	for id: String in pool:
		if not picked.has(id):
			remaining.append(id)
	while picked.size() < FORGE_OPTION_COUNT and not remaining.is_empty():
		var idx := rng.randi_range(0, remaining.size() - 1)
		picked.append(remaining[idx])
		remaining.remove_at(idx)
	return picked


func _active_synergy_names() -> Array[String]:
	var out: Array[String] = []
	if board.is_empty():
		return out
	var units: Array = []
	for snap: Variant in board:
		if snap is Dictionary:
			units.append(snap)
	var active := SynergyCalculator.active(
		units, RuleData.table("synergies"), RuleData.table("characters"))
	for s: Dictionary in active:
		var name := str(s.get("name_zh", "")).strip_edges()
		if name != "":
			out.append(name)
	return out


## 优质锻造：消耗 1 件基础 + 40 金，从当前三选一候选里选 1 件；失败不扣任何东西。
## option 可为候选 id、候选下标（int）或空串（取第一个候选）。
func forge_quality(base_id: String, option: Variant = "") -> bool:
	var options := forge_options(base_id)
	if options.is_empty():
		return false
	var chosen := ""
	if option is int or option is float:
		var idx := int(option)
		if idx < 0 or idx >= options.size():
			return false
		chosen = options[idx]
	elif option is String:
		chosen = str(option)
	else:
		return false
	if chosen == "":
		chosen = options[0]
	if not options.has(chosen):
		return false
	if _inventory_count(base_id) <= 0:
		return false
	if not can_afford(FORGE_QUALITY_COST):
		return false
	_remove_one_from_inventory(base_id)
	spend(FORGE_QUALITY_COST)
	inventory.append(chosen)
	return true


## 传说锻造：指定 2 件优质 + 80 金，合出 forge_from 匹配的传说；失败不扣任何东西。
## 支持 forge_legend(id_a, id_b) / forge_legend([id_a, id_b]) / forge_legend(legend_id) /
## forge_legend(legend_id, id_a, id_b)。
func forge_legend(a: Variant, b: Variant = "", c: Variant = "") -> bool:
	var id_a := ""
	var id_b := ""
	var target_id := ""
	if a is Array:
		var arr: Array = a
		if arr.size() != 2:
			return false
		id_a = str(arr[0])
		id_b = str(arr[1])
	elif c is String and str(c) != "":
		target_id = str(a)
		id_a = str(b)
		id_b = str(c)
	elif b is String and str(b) != "":
		id_a = str(a)
		id_b = str(b)
	elif a is String and str(a) != "":
		target_id = str(a)
	else:
		return false
	if target_id != "":
		var trow := _equip_row(target_id)
		if trow.is_empty() or str(trow.get("rarity", "")).strip_edges() != "传说":
			return false
		var forge := str(trow.get("forge_from", "")).strip_edges()
		var tokens: Array[String] = []
		for token: String in forge.split("|"):
			var t := token.strip_edges()
			if t != "":
				tokens.append(t)
		if tokens.size() != 2:
			return false
		if id_a == "" and id_b == "":
			id_a = tokens[0]
			id_b = tokens[1]
		else:
			var matches := (tokens[0] == id_a and tokens[1] == id_b) or (tokens[0] == id_b and tokens[1] == id_a)
			if not matches:
				return false
	if id_a == "" or id_b == "":
		return false
	if not can_afford(FORGE_LEGEND_COST):
		return false
	var need := {}
	need[id_a] = 1
	need[id_b] = int(need.get(id_b, 0)) + 1
	for eqp_id: String in need:
		if _inventory_count(eqp_id) < int(need[eqp_id]):
			return false
	var recipe := _find_legend_recipe(id_a, id_b)
	if recipe == "" or (target_id != "" and recipe != target_id):
		return false
	_remove_one_from_inventory(id_a)
	_remove_one_from_inventory(id_b)
	spend(FORGE_LEGEND_COST)
	inventory.append(recipe)
	return true


func _find_legend_recipe(id_a: String, id_b: String) -> String:
	for row: Variant in RuleData.table("equipment"):
		if not (row is Dictionary):
			continue
		var r: Dictionary = row
		if str(r.get("rarity", "")).strip_edges() != "传说":
			continue
		var forge := str(r.get("forge_from", "")).strip_edges()
		if forge == "":
			continue
		var tokens: Array[String] = []
		for token: String in forge.split("|"):
			var t := token.strip_edges()
			if t != "":
				tokens.append(t)
		if tokens.size() != 2:
			continue
		if (tokens[0] == id_a and tokens[1] == id_b) or (tokens[0] == id_b and tokens[1] == id_a):
			return str(r.get("id", ""))
	return ""


## 神话锻造：1 件传说 + 1 深渊核心 + 120 金；失败不扣任何东西。
func forge_mythic(legend_id: String = "", mythic_id: String = "") -> bool:
	if legend_id == "":
		for eqp_id: String in inventory:
			var row := _equip_row(eqp_id)
			if str(row.get("rarity", "")).strip_edges() == "传说":
				legend_id = eqp_id
				break
	if legend_id == "":
		return false
	var target := mythic_id
	if target == "":
		for row: Variant in RuleData.table("equipment"):
			if row is Dictionary and str((row as Dictionary).get("rarity", "")).strip_edges() == "神话":
				target = str((row as Dictionary).get("id", ""))
				break
	if target == "":
		return false
	var mythic_row := _equip_row(target)
	if mythic_row.is_empty() or str(mythic_row.get("rarity", "")).strip_edges() != "神话":
		return false
	var legend_row := _equip_row(legend_id)
	if legend_row.is_empty() or str(legend_row.get("rarity", "")).strip_edges() != "传说":
		return false
	if _inventory_count(legend_id) <= 0:
		return false
	if abyss_cores < 1:
		return false
	if not can_afford(FORGE_MYTHIC_COST):
		return false
	_remove_one_from_inventory(legend_id)
	abyss_cores -= 1
	spend(FORGE_MYTHIC_COST)
	inventory.append(target)
	return true


## 三合一：把 donor 单位的装备并到保留者；超出 3 件或违反限制的回背包。
func merge_unit_equips(keep_unit: BattleUnit, donor_units: Array, board_units: Array = []) -> void:
	if keep_unit == null:
		return
	var moved: Array[String] = []
	for raw: Variant in donor_units:
		if not (raw is BattleUnit):
			continue
		var donor: BattleUnit = raw
		if donor == keep_unit:
			continue
		# 三合一：永久生命（战吼 / 巨人之血）各取三者最高，不相加
		keep_unit.perm_hp = maxi(keep_unit.perm_hp, donor.perm_hp)
		keep_unit.perm_hp_relic = maxi(keep_unit.perm_hp_relic, donor.perm_hp_relic)
		for eqp_id: String in donor.equips:
			moved.append(eqp_id)
		donor.equips.clear()
	for eqp_id: String in moved:
		if can_equip(keep_unit, eqp_id, board_units) == "":
			keep_unit.equips.append(eqp_id)
		else:
			inventory.append(eqp_id)


# ---------------------------------------------------------------------------
# 狩猎积分簿（待调）
# ---------------------------------------------------------------------------

## 下一档所需累计积分：20 / 50 / 90 / 140，之后每 40。
func hunt_next_threshold() -> int:
	var tier := maxi(0, hunt_reward_tier)
	if tier < HUNT_THRESHOLDS.size():
		return int(HUNT_THRESHOLDS[tier])
	return int(HUNT_THRESHOLDS[HUNT_THRESHOLDS.size() - 1]) \
		+ (tier - HUNT_THRESHOLDS.size() + 1) * HUNT_REPEAT_STEP


## 界面显示：只在签下后返回“积分 X / Y”。
func hunt_score_text() -> String:
	if not hunt_ledger_signed:
		return ""
	return "积分 %d / %d" % [hunt_points, hunt_next_threshold()]


## 把一场积分交给 RunState（胜负都记；未签下不累计）。一次跨过多档全部发放。
## 返回 {added, total, rewards:[{tier, threshold, kind, amount?, id?}]}。
func add_hunt_points(points: int) -> Dictionary:
	if not hunt_ledger_signed or points <= 0:
		return {}
	hunt_points += points
	var rewards: Array = []
	while hunt_points >= hunt_next_threshold():
		var step := hunt_reward_tier
		var threshold := hunt_next_threshold()
		hunt_reward_tier += 1
		var reward := _grant_hunt_reward(step)
		reward["tier"] = step + 1
		reward["threshold"] = threshold
		rewards.append(reward)
	return {"added": points, "total": hunt_points, "rewards": rewards}


func _grant_hunt_reward(step: int) -> Dictionary:
	if step == 0 or step >= 4:
		gain(HUNT_GOLD_REWARD)
		return {"kind": "gold", "amount": HUNT_GOLD_REWARD}
	if step == 1:
		var eq := _roll_hunt_equipment("优质")
		if eq != "":
			inventory.append(eq)
		return {"kind": "equipment", "rarity": "优质", "id": eq}
	if step == 2:
		if not relics.has(HUNT_RELIC_ID):
			relics.append(HUNT_RELIC_ID)
		return {"kind": "relic", "id": HUNT_RELIC_ID}
	var legend := _roll_hunt_equipment("传说")
	if legend != "":
		inventory.append(legend)
	return {"kind": "equipment", "rarity": "传说", "id": legend}


## 按本局随机源抽 1 件装备（无三选一界面时按本局随机种子给 1 件，走 rng 状态存档）。
func _roll_hunt_equipment(rarity: String) -> String:
	var pool: Array[String] = []
	for row: Variant in RuleData.table("equipment"):
		if not (row is Dictionary):
			continue
		var r: Dictionary = row
		if str(r.get("rarity", "")).strip_edges() != rarity:
			continue
		var id := str(r.get("id", "")).strip_edges()
		if id == "" or str(r.get("name_zh", "")).strip_edges() == "":
			continue
		if rarity == "传说" and str(r.get("grant_trait", "")).strip_edges() != "":
			continue
		pool.append(id)
	if pool.is_empty():
		return ""
	return pool[rng.randi_range(0, pool.size() - 1)]


## 出售单位：装备全部回背包。
func return_unit_equips(unit: BattleUnit) -> void:
	if unit == null:
		return
	for eqp_id: String in unit.equips:
		inventory.append(eqp_id)
	unit.equips.clear()


# ---------------------------------------------------------------------------
# 存档 / 读档
# ---------------------------------------------------------------------------

## 把一局压成 JSON 安全的字典；BattleUnit 走自己的 to_dict()。
func to_dict() -> Dictionary:
	var bench_data: Array = []
	for entry: Variant in bench:
		if entry == null:
			bench_data.append(null)
			continue
		var e: Dictionary = entry
		var u: BattleUnit = null
		var raw_unit: Variant = e.get("unit", null)
		if raw_unit is BattleUnit:
			u = raw_unit
		bench_data.append({
			"id": str(e.get("id", "")),
			"tex_key": str(e.get("tex_key", "")),
			"name": str(e.get("name", "")),
			"cost": int(e.get("cost", 0)),
			"unit": u.to_dict() if u != null else null,
		})
	return {
		"version": 1,
		"phase": int(phase),
		"gold": gold,
		"level": level,
		"exp": exp,
		"insurance": insurance,
		"defeated": defeated,
		"round_num": round_num,
		"win_streak": win_streak,
		"loss_streak": loss_streak,
		"bench": bench_data,
		"board": board.duplicate(true),
		"shop": shop.duplicate(true),
		"shop_locked": shop_locked,
		"shop_roll": shop_roll,
		"card_pool": card_pool.duplicate(true),
		"last_settle": last_settle.duplicate(true),
		"inventory": inventory.duplicate(),
		"relics": relics.duplicate(),
		"abyss_cores": abyss_cores,
		"forge_cache": forge_cache.duplicate(true),
		"hunt_ledger_signed": hunt_ledger_signed,
		"hunt_points": hunt_points,
		"hunt_reward_tier": hunt_reward_tier,
		"run_flow": run_flow,
		"run_seed": str(run_seed),
		"stage": stage,
		"cell": cell,
		"battle_index": battle_index,
		"route_options": route_options.duplicate(true),
		"route_pick": route_pick,
		"last_theme": last_theme,
		"battles_lost": battles_lost,
		"damage_by_id": damage_by_id.duplicate(true),
		"rng_state": str(rng.state),
	}


## 从 to_dict() 的结果恢复；缺字段用默认值，坏数据返回 false。
func from_dict(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	phase = int(data.get("phase", int(Phase.PREPARE)))
	gold = int(data.get("gold", START_GOLD))
	level = clampi(int(data.get("level", START_LEVEL)), 1, Economy.LEVEL_MAX_EASTER)
	exp = maxi(0, int(data.get("exp", 0)))
	insurance = clampi(int(data.get("insurance", START_INSURANCE)), 0, START_INSURANCE)
	defeated = bool(data.get("defeated", false))
	round_num = maxi(1, int(data.get("round_num", 1)))
	win_streak = maxi(0, int(data.get("win_streak", 0)))
	loss_streak = maxi(0, int(data.get("loss_streak", 0)))
	shop_locked = bool(data.get("shop_locked", false))
	shop_roll = int(data.get("shop_roll", 0))
	card_pool.clear()
	var saved_pool: Variant = data.get("card_pool", null)
	if typeof(saved_pool) == TYPE_DICTIONARY:
		var pool_dict: Dictionary = saved_pool
		for k: Variant in pool_dict:
			card_pool[str(k)] = int(pool_dict[k])

	bench.clear()
	var saved_bench: Array = data.get("bench", []) as Array
	for i in BENCH_SLOTS:
		var entry: Variant = saved_bench[i] if i < saved_bench.size() else null
		if typeof(entry) != TYPE_DICTIONARY:
			bench.append(null)
			continue
		var e: Dictionary = entry
		var u: BattleUnit = null
		var raw_unit: Variant = e.get("unit", null)
		if typeof(raw_unit) == TYPE_DICTIONARY:
			u = BattleUnit.from_dict(raw_unit as Dictionary)
		bench.append({
			"id": str(e.get("id", "")),
			"tex_key": str(e.get("tex_key", "")),
			"name": str(e.get("name", "")),
			"cost": int(e.get("cost", 0)),
			"unit": u,
		})

	board.clear()
	var saved_board: Array = data.get("board", []) as Array
	board = saved_board.duplicate(true)

	shop.clear()
	var saved_shop: Array = data.get("shop", []) as Array
	for card: Variant in saved_shop:
		if typeof(card) == TYPE_DICTIONARY:
			shop.append((card as Dictionary).duplicate(true))

	var saved_settle: Variant = data.get("last_settle", {})
	last_settle = (saved_settle as Dictionary).duplicate(true) if typeof(saved_settle) == TYPE_DICTIONARY else {}
	if last_settle.has("reward_gold"):
		last_settle["reward_gold"] = int(last_settle["reward_gold"])

	# 装备 / 遗物 / 深渊核心 / 锻造候选（旧存档缺字段按空处理）
	inventory.clear()
	var saved_inv: Variant = data.get("inventory", [])
	if saved_inv is Array:
		for v: Variant in saved_inv:
			var eqp_id := str(v).strip_edges()
			if eqp_id != "":
				inventory.append(eqp_id)
	relics.clear()
	var saved_relics: Variant = data.get("relics", [])
	if saved_relics is Array:
		for v: Variant in saved_relics:
			var relic_id := str(v).strip_edges()
			if relic_id != "":
				relics.append(relic_id)
	abyss_cores = maxi(0, int(data.get("abyss_cores", 0)))
	forge_cache.clear()
	var saved_forge: Variant = data.get("forge_cache", {})
	if saved_forge is Dictionary:
		var fc: Dictionary = saved_forge
		for k: Variant in fc:
			forge_cache[str(k)] = _to_string_array(fc[k])
	# 积分簿：旧存档缺字段按没签处理。
	hunt_ledger_signed = bool(data.get("hunt_ledger_signed", false))
	hunt_points = maxi(0, int(data.get("hunt_points", 0)))
	hunt_reward_tier = maxi(0, int(data.get("hunt_reward_tier", 0)))
	# 正式流程（旧存档缺字段按默认值）
	run_flow = bool(data.get("run_flow", false))
	var raw_seed: Variant = data.get("run_seed", "0")
	if raw_seed is String:
		run_seed = (raw_seed as String).strip_edges().to_int()
	else:
		run_seed = int(raw_seed)
	stage = maxi(1, int(data.get("stage", 1)))
	cell = maxi(1, int(data.get("cell", 1)))
	battle_index = maxi(0, int(data.get("battle_index", 0)))
	route_options.clear()
	var saved_opts: Variant = data.get("route_options", [])
	if saved_opts is Array:
		for raw_opt: Variant in saved_opts:
			if not (raw_opt is Dictionary):
				continue
			var opt: Dictionary = (raw_opt as Dictionary).duplicate(true)
			opt["power"] = float(opt.get("power", 1.0))
			opt["reward_gold"] = int(opt.get("reward_gold", 0))
			route_options.append(opt)
	route_pick = int(data.get("route_pick", -1))
	if route_pick >= route_options.size():
		route_pick = -1
	last_theme = str(data.get("last_theme", ""))
	battles_lost = maxi(0, int(data.get("battles_lost", 0)))
	damage_by_id.clear()
	var saved_damage: Variant = data.get("damage_by_id", {})
	if saved_damage is Dictionary:
		var dd: Dictionary = saved_damage
		for k: Variant in dd:
			damage_by_id[str(k)] = int(dd[k])

	var rng_state := str(data.get("rng_state", ""))
	if rng_state != "":
		rng.state = int(rng_state)
	else:
		rng.randomize()
	return true


## 写入 JSON 文件；失败返回 false。
func save_to_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true


## 读取 JSON 文件；不存在/损坏返回 null。
static func load_from_file(path: String) -> RunState:
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	var run := RunState.new()
	if not run.from_dict(parsed as Dictionary):
		return null
	return run
