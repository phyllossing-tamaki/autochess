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

## 狩猎积分簿（待调）：计分与奖励分数线集中放这一处。
const HUNT_POINTS_KILL := 1
const HUNT_POINTS_EXECUTE := 2
const HUNT_POINTS_BOSS := 5
const HUNT_THRESHOLDS: Array[int] = [20, 50, 90, 140]
## 正式流程的积分簿由事件签下，剩的场数少，前几档放低；试玩入口仍用上面那组。
const HUNT_THRESHOLDS_FLOW: Array[int] = [12, 25, 50, 100]
const HUNT_REPEAT_STEP := 40
const HUNT_GOLD_REWARD := 50
const HUNT_RELIC_ID := "REL_010"

## 待选奖励的类型。
const REWARD_EQUIP := "equip"
const REWARD_RELIC := "relic"
const REWARD_CLAUSE := "clause"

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
## 已签的条款 id。
var clauses: Array[String] = []
## 深渊核心（神话锻造材料）。
var abyss_cores: int = 0
## 优质锻造候选缓存：base_id -> Array[String]（打开界面保留，刷新才重掷）。
## 新配对候选键为排序后用 + 连接的两个装备 id。
var forge_cache: Dictionary = {}
## 待选奖励队列：{source, rarity, options, skip_gold}；遗物和条款另有 type，没有 type 就是装备。
## 顺序固定：装备 → 遗物 → 条款。
var pending_rewards: Array[Dictionary] = []
## 普通掉落保底：连续打赢没掉的场数。
var drop_dry: int = 0
## 第 2 段 Boss 战败欠的深渊核心。
var core_owed: bool = false
## 装备商店货架：{id, cost, sold}。
var gear_shop: Array[Dictionary] = []
## 进店、事件、休息处的进门结算明细（只给界面显示）：{interest, gold, xp}。
var gear_visit: Dictionary = {}
## 这个事件或休息处已经选过（含离开），不能再选。
var visit_done: bool = false
## 本局抽到过的事件 id，不重复出现。
var events_seen: Array[String] = []
## 事件留给下一场的改动：{foe_atk, foe_hp, team_hp_cut, fewer_units, bets}，真的打过一场才清掉。
## 单人的代价写在角色身上（BattleUnit.next_hp_cut / next_silence）。
var next_fight: Dictionary = {}
## 事件里换装备抽出的 3 张：“选项/装备 id” -> 装备 id，离开事件时清掉。
var event_rolls: Dictionary = {}
## 领过赔付的保险档位（0 / 1 / 2 对应 100 / 150 / 200），每局各 1 次。
var paid_claims: Array[int] = []
## 休息处修过几次保险。
var insurance_repairs: int = 0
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
## 这一段的地图和 Boss（encounters 的 id），进段时按种子定好；map_seen：公布画面看过没有。
var map_id: String = ""
var boss_id: String = ""
var map_seen: bool = false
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
	clauses.clear()
	abyss_cores = 0
	forge_cache.clear()
	pending_rewards.clear()
	drop_dry = 0
	core_owed = false
	gear_shop.clear()
	gear_visit = {}
	visit_done = false
	events_seen.clear()
	next_fight = {}
	event_rolls.clear()
	paid_claims.clear()
	insurance_repairs = 0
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
	map_id = ""
	boss_id = ""
	map_seen = false
	battles_lost = 0
	damage_by_id.clear()
	# 开局 1 件随机基础装备
	grant_random_basic_equipment()


## 人口上限：人口 = 等级 + 3；Lv1 初始 4 人口，常规 Lv6=9 人口，彩蛋 Lv7=10 人口。
func population_cap() -> int:
	return Economy.population_for_level(level)


## 这一场最多能上几人：人口上限减去事件扣掉的。
func deploy_cap() -> int:
	return maxi(1, population_cap() - int(next_fight.get("fewer_units", 0)))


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


## 记录一回合结果；失败扣 1 份保险并按失去第 N 份保险给补偿，每档每局只给 1 次（修好再输不重复给）。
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
	if lost_index >= 0 and lost_index < Economy.INSURANCE_LOSS_COMPENSATION.size() \
			and not paid_claims.has(lost_index):
		paid_claims.append(lost_index)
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


## 能不能动商店和备战席：准备阶段和战斗中都可以；动棋盘、装备、锻造仍只看 is_prepare()。
func can_shop() -> bool:
	return phase == Phase.PREPARE or phase == Phase.BATTLE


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


## 准备 → 战斗；只有 PREPARE 且未出局才能开战；装备商店、事件、休息处不能开战。
func begin_battle() -> bool:
	if phase != Phase.PREPARE or defeated:
		return false
	if is_quiet():
		return false
	phase = Phase.BATTLE
	return true


## 是否正在装备商店里（准备阶段且当前选项是商店）。
func is_gear_shop() -> bool:
	return phase == Phase.PREPARE and str(current_option().get("type", "")) == RunRoute.TYPE_SHOP


## 是否在不打架的去处（装备商店、事件、休息处）。
func is_quiet() -> bool:
	return phase == Phase.PREPARE and RunRoute.TYPES_QUIET.has(str(current_option().get("type", "")))


func is_event() -> bool:
	return phase == Phase.PREPARE and str(current_option().get("type", "")) == RunRoute.TYPE_EVENT


func is_rest() -> bool:
	return phase == Phase.PREPARE and str(current_option().get("type", "")) == RunRoute.TYPE_REST


## 事件或休息处还没选。
func is_visit_open() -> bool:
	return (is_event() or is_rest()) and not visit_done


## 战斗结束结算：利息 + 基础收入 + 事件金币 + 保险赔付 + 节点经验。
## node_type: battle / boss / event / shop_rest。reward_gold：打赢才给的额外金币（困难对手）。
## report：结算事件赌约用的 {ticks, leader_alive}。
func settle_round(win: bool, node_type: String = "battle", reward_gold: int = 0, report: Dictionary = {}) -> Dictionary:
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
	var extra_equips: Array = []
	var cores := 0
	var reward_choices := 0
	var relic_choice := false
	var clause_choice := false
	var bets: Array = []
	if run_flow:
		if not defeated:
			bets = _settle_bets(win, report)
		var option := current_option()
		var opt_type := str(option.get("type", node_type))
		var tier := str(option.get("tier", ""))
		if opt_type == RunRoute.TYPE_BOSS:
			if win:
				if RunRoute.next_cell(stage, cell) != Vector2i.ZERO:
					if stage == 1:
						_add_reward("boss", "优质")
						reward_choices += 1
						inventory.append(GearRules.PROTO_ID)
						extra_equips.append(GearRules.PROTO_ID)
					elif stage == 2:
						_add_reward("boss", "传说")
						reward_choices += 1
						abyss_cores += 1
						cores += 1
			elif stage == 2 and not defeated and RunRoute.next_cell(stage, cell) != Vector2i.ZERO:
				core_owed = true
		elif opt_type == RunRoute.TYPE_BATTLE and tier == RunRoute.TIER_ELITE:
			if win:
				_add_reward("elite", "优质")
				reward_choices += 1
				if stage == 2 or stage == 3:
					if rng.randi_range(1, 100) <= Economy.GEAR_ELITE_PROTO_PCT:
						inventory.append(GearRules.PROTO_ID)
						extra_equips.append(GearRules.PROTO_ID)
				if core_owed:
					abyss_cores += 1
					cores += 1
					core_owed = false
				if cell == RunRoute.ELITE_CELL:
					relic_choice = _add_relic_reward("elite")
		elif win and opt_type == RunRoute.TYPE_BATTLE \
				and (tier == RunRoute.TIER_NORMAL or tier == RunRoute.TIER_HARD):
			var dropped := false
			if drop_dry >= Economy.GEAR_NORMAL_DROP_PITY:
				dropped = true
			else:
				dropped = rng.randi_range(1, 100) <= Economy.GEAR_NORMAL_DROP_PCT
			if dropped:
				drop_dry = 0
				var reward_id := ""
				if rng.randi_range(1, 100) <= Economy.GEAR_DROP_BASIC_PCT:
					var basics := GearRules.basics()
					if not basics.is_empty():
						reward_id = basics[rng.randi_range(0, basics.size() - 1)]
				else:
					reward_id = GearRules.PROTO_ID
				if reward_id != "":
					inventory.append(reward_id)
					equip_reward = reward_id
			else:
				drop_dry += 1
		if not defeated and RunClauses.signs_after(stage, cell):
			clause_choice = _add_clause_reward()
	else:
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
		"extra_equips": extra_equips,
		"cores": cores,
		"reward_choices": reward_choices,
		"relic_choice": relic_choice,
		"clause_choice": clause_choice,
		"bets": bets,
	}
	return last_settle


## 事件赌约：做到了当场给装备，要挑的进待选奖励；没做到什么也不给。返回每条赌约加上 won。
func _settle_bets(win: bool, report: Dictionary) -> Array:
	var out: Array = []
	for bet: Dictionary in next_fight.get("bets", []):
		var won := RunEvents.bet_won(bet, win, int(report.get("ticks", 0)), bool(report.get("leader_alive", false)))
		if won:
			for id: Variant in bet["equips"]:
				inventory.append(str(id))
			if not (bet["pick"] as Array).is_empty():
				_insert_equip_reward("event", "基础", _to_string_array(bet["pick"]), 0)
		var row := bet.duplicate(true)
		row["won"] = won
		out.append(row)
	return out


func _add_reward(source: String, rarity: String) -> void:
	var pool: Array[String] = GearRules.all_of("quality" if rarity == "优质" else "legend")
	var order := _school_order()
	_insert_equip_reward(source, rarity, GearRules.pick_three(pool, [], order, rng), Economy.GEAR_REWARD_SKIP_GOLD)


func _insert_equip_reward(source: String, rarity: String, options: Array[String], skip_gold: int) -> void:
	# 积分簿的装备在结算之后才加，也要排在遗物和条款前面。
	var at := 0
	while at < pending_rewards.size() and reward_type(pending_rewards[at]) == REWARD_EQUIP:
		at += 1
	pending_rewards.insert(at, {
		"source": source,
		"rarity": rarity,
		"options": options,
		"skip_gold": skip_gold,
	})


static func reward_type(reward: Dictionary) -> String:
	return str(reward.get("type", REWARD_EQUIP))


func _add_relic_reward(source: String) -> bool:
	var options := RunRelics.pick_three(board, _owned_equipment_ids(), relics, rng)
	if options.is_empty():
		return false
	pending_rewards.append({
		"type": REWARD_RELIC,
		"source": source,
		"rarity": "",
		"options": options,
		"skip_gold": Economy.GEAR_REWARD_SKIP_GOLD,
	})
	return true


func _add_clause_reward() -> bool:
	var options := RunClauses.pick_three(board, clauses, relics, rng)
	if options.is_empty():
		return false
	pending_rewards.append({
		"type": REWARD_CLAUSE,
		"source": "round",
		"rarity": "",
		"options": options,
		"skip_gold": 0,
	})
	return true


## 结算 → 下一回合准备；出局后或还有待选奖励时不可推进。
func advance_round() -> bool:
	if phase != Phase.SETTLE:
		return false
	if not pending_rewards.is_empty():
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


## 进入当前段/格：抽出本格选项，等待玩家选择。事件也在这时定好，之后怎么买人、退出重进都不变。
func enter_node() -> void:
	if map_id == "" or int(RunMaps.row(map_id).get("stage", 0)) != stage:
		map_id = RunMaps.pick(run_seed, stage)
		boss_id = RunMaps.pick_boss(run_seed, stage, map_id)
		map_seen = false
	var event_id := ""
	if RunRoute.has_event(run_seed, stage, cell):
		event_id = RunEvents.draw(run_seed, stage, cell, board, relics, events_seen)
		if event_id != "":
			events_seen.append(event_id)
	route_options = RunRoute.options(run_seed, stage, cell, last_theme, event_id, map_id, boss_id)
	route_pick = -1
	phase = Phase.CHOOSE


## 选定一个选项（只能选一次）；战斗/ Boss 进入准备阶段，不打架的去处当场结算，商店另生成货架。
func choose_option(i: int) -> bool:
	if phase != Phase.CHOOSE or route_pick != -1:
		return false
	if i < 0 or i >= route_options.size():
		return false
	var option: Dictionary = route_options[i]
	var type := str(option.get("type", ""))
	if RunRoute.TYPES_QUIET.has(type):
		route_pick = i
		_enter_quiet(type)
		return true
	if type != RunRoute.TYPE_BATTLE and type != RunRoute.TYPE_BOSS:
		push_error("[RunState] 还没做的选项类型：%s" % type)
		return false
	route_pick = i
	battle_index += 1
	phase = Phase.PREPARE
	return true


## 这一段的 Boss 战；已经走到 Boss 那一格时用存下来的选项（旧存档的 Boss 没有技能）。
func boss_option() -> Dictionary:
	for option: Dictionary in route_options:
		if str(option.get("type", "")) == RunRoute.TYPE_BOSS:
			return option
	return RunRoute.boss_option(stage, boss_id)


## Boss 和随从，Boss 在最前。事件留给下一场的改动只在 Boss 那一格算进去。
func boss_foes() -> Array[BattleUnit]:
	var option := boss_option()
	if option.is_empty():
		return []
	return RunRoute.build_foes(option, next_fight if route_options.has(option) else {})


func current_option() -> Dictionary:
	if route_pick < 0 or route_pick >= route_options.size():
		return {}
	return route_options[route_pick]


## 离开当前节点（只允许在结算后，且没有待选奖励）：更新上一场类别，走到下一格或结束本局。
func leave_node() -> bool:
	if phase != Phase.SETTLE:
		return false
	if not pending_rewards.is_empty():
		return false
	var option := current_option()
	var type := str(option.get("type", ""))
	if type == RunRoute.TYPE_BATTLE or type == RunRoute.TYPE_BOSS:
		var enc := RunRoute.encounter(str(option.get("encounter", "")))
		last_theme = str(enc.get("theme", ""))
		next_fight = {}
	var won := bool(last_settle.get("win", false))
	return _walk_after_node(type == RunRoute.TYPE_BOSS and won)


## 走到下一格或结束；Boss 打赢为通关，其余为 STAGE_END。leave_node / leave_gear_shop / leave_visit 共用。
func _walk_after_node(boss_win: bool) -> bool:
	var next := RunRoute.next_cell(stage, cell)
	if next != Vector2i.ZERO:
		stage = next.x
		cell = next.y
		enter_node()
		return true
	phase = Phase.CLEARED if boss_win else Phase.STAGE_END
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


## 刷新一格时各稀有度的实际概率（%），顺序同 SHOP_RARITIES；不动随机数和牌池。
## 某档没有可刷的角色时，按 _candidates_for 的规则算到实际落到的那一档。
func shop_rarity_odds(pool: Array, probs: Array) -> Array[float]:
	var out: Array[float] = []
	out.resize(SHOP_RARITIES.size())
	out.fill(0.0)
	var total := 0
	for v: Variant in probs:
		total += maxi(0, int(v))
	if total <= 0:
		return out
	var by_rarity: Dictionary = {}
	for card: Dictionary in pool:
		var rarity := String(card.get("rarity", ""))
		if not by_rarity.has(rarity):
			by_rarity[rarity] = []
		by_rarity[rarity].append(card)
	# 刷新前会先把没卖掉的卡退回牌池，这里按退回后的余量算。
	var kept_pool := card_pool.duplicate()
	_return_unsold_shop_to_pool()
	for i in mini(probs.size(), SHOP_RARITIES.size()):
		var p := maxi(0, int(probs[i]))
		if p == 0:
			continue
		var candidates := _candidates_for(by_rarity, SHOP_RARITIES[i])
		if candidates.is_empty():
			continue
		var landed := SHOP_RARITIES.find(String((candidates[0] as Dictionary).get("rarity", "")))
		if landed >= 0:
			out[landed] += 100.0 * float(p) / float(total)
	card_pool = kept_pool
	return out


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


## 每场战斗胜利 / 开局奖励：随机 1 件基础装备进背包，返回装备 id（不含转职原型）。
func grant_random_basic_equipment() -> String:
	var basics := GearRules.basics()
	if basics.is_empty():
		return ""
	var pick := basics[rng.randi_range(0, basics.size() - 1)]
	inventory.append(pick)
	return pick


func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v: Variant in raw:
			out.append(str(v))
	return out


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


## 当前激活羁绊（带人数），供 school_order 汇总。
func _active_synergy_entries() -> Array:
	var out: Array = []
	if board.is_empty():
		return out
	var units: Array = []
	for snap: Variant in board:
		if snap is Dictionary:
			units.append(snap)
	var active := SynergyCalculator.active(
		units, RuleData.table("synergies"), RuleData.table("characters"))
	for s: Dictionary in active:
		if str(s.get("name_zh", "")).strip_edges() != "":
			out.append(s)
	return out


## 背包 + 棋盘快照 equips + 备战席单位 equips。
func _owned_equipment_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in inventory:
		out.append(id)
	for snap: Variant in board:
		if not (snap is Dictionary):
			continue
		var raw_eq: Variant = (snap as Dictionary).get("equips", [])
		if raw_eq is Array:
			for v: Variant in (raw_eq as Array):
				var sid := str(v)
				if sid != "":
					out.append(sid)
	for entry: Variant in bench:
		if not (entry is Dictionary):
			continue
		var raw_unit: Variant = (entry as Dictionary).get("unit", null)
		var raw_eq: Variant = null
		if raw_unit is BattleUnit:
			raw_eq = (raw_unit as BattleUnit).equips
		elif raw_unit is Dictionary:
			raw_eq = (raw_unit as Dictionary).get("equips", [])
		if raw_eq is Array:
			for v: Variant in (raw_eq as Array):
				var sid := str(v)
				if sid != "":
					out.append(sid)
	return out


func _school_order() -> Array[String]:
	return GearRules.school_order(_active_synergy_entries(), _owned_equipment_ids())


# ---------------------------------------------------------------------------
# 装备获取：奖励队列 / 新锻造 / 装备商店
# ---------------------------------------------------------------------------

## 领取队首奖励的第 i 件并出队；越界返回空串且不改状态。装备进背包，遗物和条款进各自的列表，条款另给签约金。
func claim_reward(i: int) -> String:
	if pending_rewards.is_empty():
		return ""
	var reward: Dictionary = pending_rewards[0]
	var raw_options: Variant = reward.get("options", [])
	if not (raw_options is Array):
		return ""
	var options: Array = raw_options
	if i < 0 or i >= options.size():
		return ""
	var id := str(options[i])
	pending_rewards.remove_at(0)
	match reward_type(reward):
		REWARD_RELIC:
			if not relics.has(id):
				relics.append(id)
		REWARD_CLAUSE:
			if not clauses.has(id):
				clauses.append(id)
				gain(int(RunClauses.row(id).get("sign_gold", 0)))
		_:
			inventory.append(id)
	return id


## 条款和事件给的装备必须选 1 个，不能跳过。
static func must_pick(reward: Dictionary) -> bool:
	return reward_type(reward) == REWARD_CLAUSE or str(reward.get("source", "")) == "event"


## 跳过队首奖励并出队，加 skip_gold 金；没有奖励、或是必须选的（条款、事件给的装备），返回 0 且不改状态。
func skip_reward() -> int:
	if pending_rewards.is_empty():
		return 0
	var reward: Dictionary = pending_rewards[0]
	if must_pick(reward):
		return 0
	pending_rewards.remove_at(0)
	var amount := maxi(0, int(reward.get("skip_gold", Economy.GEAR_REWARD_SKIP_GOLD)))
	gold += amount
	return amount


func _pair_key(a: String, b: String) -> String:
	return (a + "+" + b) if a <= b else (b + "+" + a)


func _pair_cost(kind: String) -> int:
	match kind:
		"quality":
			return Economy.GEAR_QUALITY_COST
		"legend":
			return Economy.GEAR_LEGEND_COST
		"transform":
			return Economy.GEAR_TRANSFORM_COST
	return -1


func _pair_inventory_reason(a: String, b: String) -> String:
	if a == b:
		if _inventory_count(a) < 2:
			return "背包里需要 2 件这件装备"
		return ""
	if _inventory_count(a) < 1 or _inventory_count(b) < 1:
		return "材料不在背包里"
	return ""


## 新锻造配对检查：种类 → 背包里真有（相同要 2 件）→ 金币。成功返回 ""。
func pair_check(a: String, b: String) -> String:
	var kind := GearRules.pair_kind(a, b)
	if kind == "":
		return GearRules.pair_reason(a, b)
	var inv_reason := _pair_inventory_reason(a, b)
	if inv_reason != "":
		return inv_reason
	var cost := _pair_cost(kind)
	if cost < 0 or not can_afford(cost):
		return "金币不足"
	return ""


func _pair_material_pools(a: String, b: String) -> Array:
	var kind := GearRules.pair_kind(a, b)
	if kind == "quality":
		return [GearRules.qualities_of_base(a), GearRules.qualities_of_base(b)]
	if kind == "legend":
		return [
			GearRules.legends_of_school(GearRules.school_of(a)),
			GearRules.legends_of_school(GearRules.school_of(b)),
		]
	return []


func _roll_pair_options(a: String, b: String) -> Array[String]:
	var pool := GearRules.pair_pool(a, b)
	var material_pools := _pair_material_pools(a, b)
	return GearRules.pick_three(pool, material_pools, _school_order(), rng)


## 当前配对的候选；只在种类对、材料在背包时出候选。转职直接给该基础的全部转职。
func pair_options(a: String, b: String) -> Array[String]:
	var kind := GearRules.pair_kind(a, b)
	if kind == "":
		return []
	if _pair_inventory_reason(a, b) != "":
		return []
	if kind == "transform":
		var basic_id := b if GearRules.tier_of(a) == "proto" else a
		return GearRules.transforms_of_base(basic_id)
	var key := _pair_key(a, b)
	if forge_cache.has(key):
		return _to_string_array(forge_cache[key])
	var rolled := _roll_pair_options(a, b)
	forge_cache[key] = rolled.duplicate()
	return rolled


## 当前配对的锻造价格；无效配对返回 -1。
func pair_cost(a: String, b: String) -> int:
	return _pair_cost(GearRules.pair_kind(a, b))


## 候选池多于 3 件才能刷新；转职永远不能刷新。
func can_refresh_pair(a: String, b: String) -> bool:
	if GearRules.pair_kind(a, b) == "transform":
		return false
	return GearRules.pair_pool(a, b).size() > 3


## 花 10 金重抽；尽量不给出和刚才完全相同的 3 件（最多重抽 8 次）。
func refresh_pair(a: String, b: String) -> String:
	var kind := GearRules.pair_kind(a, b)
	if kind == "":
		return GearRules.pair_reason(a, b)
	if kind == "transform" or not can_refresh_pair(a, b):
		return "这个配方不能刷新"
	var inv_reason := _pair_inventory_reason(a, b)
	if inv_reason != "":
		return inv_reason
	if not can_afford(Economy.GEAR_REFRESH_COST):
		return "金币不足"
	var key := _pair_key(a, b)
	var old_options := pair_options(a, b)
	spend(Economy.GEAR_REFRESH_COST)
	var pool := GearRules.pair_pool(a, b)
	var material_pools := _pair_material_pools(a, b)
	var order := _school_order()
	var old_sorted := old_options.duplicate()
	old_sorted.sort()
	var rolled: Array[String] = []
	for _attempt: int in 8:
		rolled = GearRules.pick_three(pool, material_pools, order, rng)
		var new_sorted := rolled.duplicate()
		new_sorted.sort()
		if new_sorted != old_sorted:
			break
	forge_cache[key] = rolled.duplicate()
	return ""


## 确认锻造一对材料；choice 必须在候选里。成功后扣材料/金币、进背包并删这对缓存。
func forge_pair(a: String, b: String, choice: String) -> String:
	var check := pair_check(a, b)
	if check != "":
		return check
	return _forge(a, b, choice, _pair_cost(GearRules.pair_kind(a, b)))


## keep：留下不消耗的那件材料，空串 = 两件都消耗。
func _forge(a: String, b: String, choice: String, cost: int, keep: String = "") -> String:
	var key := _pair_key(a, b)
	var had_cache := forge_cache.has(key)
	var cached_before: Variant = forge_cache.get(key, null)
	var rng_before := rng.state
	var options := pair_options(a, b)
	if not options.has(choice):
		rng.state = rng_before
		if had_cache:
			forge_cache[key] = cached_before
		else:
			forge_cache.erase(key)
		return "候选里没有这件装备"
	if keep != a:
		_remove_one_from_inventory(a)
	if keep != b or keep == a:
		_remove_one_from_inventory(b)
	spend(cost)
	inventory.append(choice)
	forge_cache.erase(key)
	return ""


## 8 顶王冠全给，对得上 school_order 的在前，其余按表里顺序。
func crown_options() -> Array[String]:
	var all_crowns := GearRules.crowns()
	var out: Array[String] = []
	for school: String in _school_order():
		for id: String in all_crowns:
			if GearRules.school_of(id) == school and not out.has(id):
				out.append(id)
	for id: String in all_crowns:
		if not out.has(id):
			out.append(id)
	return out


## 王冠锻造检查；成功返回 ""，失败返回中文原因且不改状态。
func crown_check(legend_id: String, crown_id: String) -> String:
	if GearRules.tier_of(legend_id) == "transform":
		return "转职装备不能做王冠"
	if GearRules.tier_of(legend_id) != "legend":
		return "只能用传说装备做王冠"
	if GearRules.tier_of(crown_id) != "mythic":
		return "只能锻造王冠"
	if _inventory_count(legend_id) < 1:
		return "背包里没有这件传说装备"
	if abyss_cores < 1:
		return "缺少深渊核心"
	if not can_afford(Economy.GEAR_CROWN_COST):
		return "金币不足"
	return ""


## 王冠锻造：传说 1 件 + 核心 1 个 + 120 金；失败不改任何状态。
func forge_crown(legend_id: String, crown_id: String) -> String:
	var reason := crown_check(legend_id, crown_id)
	if reason != "":
		return reason
	_remove_one_from_inventory(legend_id)
	abyss_cores -= 1
	spend(Economy.GEAR_CROWN_COST)
	inventory.append(crown_id)
	return ""


## 进不打架的去处：进门就给金币、利息和经验；商店另上货架。
func _enter_quiet(type: String) -> void:
	var interest := interest_income()
	var base_gold := RunRoute.quiet_gold(type)
	var xp := Economy.GEAR_SHOP_XP if type == RunRoute.TYPE_SHOP else Economy.XP_PER_NODE
	gold += interest + base_gold
	add_exp(xp)
	gear_visit = {"interest": interest, "gold": base_gold, "xp": xp}
	visit_done = false
	if type == RunRoute.TYPE_SHOP:
		_roll_gear_shop()
	phase = Phase.PREPARE


func _gear_shop_cost(id: String) -> int:
	match GearRules.tier_of(id):
		"basic":
			return Economy.GEAR_SHOP_BASIC_COST
		"proto":
			return Economy.GEAR_SHOP_PROTO_COST
		"quality":
			return Economy.GEAR_SHOP_QUALITY_COST
	return 0


## 重抽第 7~12 格：5 件互不相同的优质（至少 2 件对上阵容）+ 第 12 格。
func _roll_gear_shop_tail() -> void:
	while gear_shop.size() > 6:
		gear_shop.pop_back()
	var order := _school_order()
	var top_school := str(order[0]) if not order.is_empty() else ""
	var all_q := GearRules.all_of("quality")
	var match_q: Array[String] = []
	if top_school != "":
		for qid: String in all_q:
			if GearRules.school_of(qid) == top_school:
				match_q.append(qid)
	var used: Dictionary = {}
	var picked: Array[String] = []
	var want_match := mini(2, match_q.size())
	for _i in want_match:
		var cands: Array[String] = []
		for qid: String in match_q:
			if not used.has(qid):
				cands.append(qid)
		if cands.is_empty():
			break
		var chosen := cands[rng.randi_range(0, cands.size() - 1)]
		used[chosen] = true
		picked.append(chosen)
	while picked.size() < 5:
		var rest: Array[String] = []
		for qid: String in all_q:
			if not used.has(qid):
				rest.append(qid)
		if rest.is_empty():
			break
		var chosen2 := rest[rng.randi_range(0, rest.size() - 1)]
		used[chosen2] = true
		picked.append(chosen2)
	for qid2: String in picked:
		gear_shop.append({"id": qid2, "cost": _gear_shop_cost(qid2), "sold": false})
	var slot_id := ""
	if rng.randi_range(1, 100) <= Economy.GEAR_SHOP_PROTO_PCT:
		slot_id = GearRules.PROTO_ID
	else:
		var left: Array[String] = []
		for qid3: String in all_q:
			if not used.has(qid3):
				left.append(qid3)
		if left.is_empty():
			slot_id = GearRules.PROTO_ID
		else:
			slot_id = left[rng.randi_range(0, left.size() - 1)]
	if slot_id != "":
		gear_shop.append({"id": slot_id, "cost": _gear_shop_cost(slot_id), "sold": false})


## 新货架 12 格：前 6 格固定 6 基础，后 6 格按流派/随机规则。
func _roll_gear_shop() -> void:
	gear_shop.clear()
	for bid: String in GearRules.basics():
		gear_shop.append({"id": bid, "cost": _gear_shop_cost(bid), "sold": false})
	_roll_gear_shop_tail()


## 买货架第 i 件；失败返回中文原因且不改状态。
func buy_gear(i: int) -> String:
	if not is_gear_shop():
		return "不在装备商店"
	if i < 0 or i >= gear_shop.size():
		return "没有这件商品"
	var item: Dictionary = gear_shop[i]
	if bool(item.get("sold", false)):
		return "这件已经买过了"
	var cost := int(item.get("cost", 0))
	if not can_afford(cost):
		return "金币不足"
	spend(cost)
	item["sold"] = true
	gear_shop[i] = item
	inventory.append(str(item.get("id", "")))
	return ""


## 刷新：12 格货架保留第 1~6 格，只重抽第 7~12 格；旧 4 格存档刷新后变新 12 格。
func refresh_gear_shop() -> String:
	if not is_gear_shop():
		return "不在装备商店"
	if not can_afford(Economy.GEAR_SHOP_REFRESH_COST):
		return "金币不足"
	spend(Economy.GEAR_SHOP_REFRESH_COST)
	if gear_shop.size() == Economy.GEAR_SHOP_SLOTS:
		_roll_gear_shop_tail()
	else:
		_roll_gear_shop()
	return ""


func gear_sell_price(id: String) -> int:
	match GearRules.tier_of(id):
		"basic":
			return Economy.GEAR_SELL_BASIC
		"proto":
			return Economy.GEAR_SELL_PROTO
		"quality":
			return Economy.GEAR_SELL_QUALITY
		"legend":
			return Economy.GEAR_SELL_LEGEND
		"transform":
			return Economy.GEAR_SELL_TRANSFORM
		"mythic":
			return Economy.GEAR_SELL_CROWN
	return 0


## 商店“我的装备”列表：背包在前，随后棋盘快照、备战席身上穿戴的装备。
func gear_sale_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in inventory.size():
		var inv_id := str(inventory[i])
		out.append({"id": inv_id, "price": gear_sell_price(inv_id), "where": "inventory", "inv_index": i})
	var char_rows: Dictionary = RuleData.index("characters")
	for bi in board.size():
		var snap_raw: Variant = board[bi]
		if not (snap_raw is Dictionary):
			continue
		var snap: Dictionary = snap_raw
		var eqs_raw: Variant = snap.get("equips", [])
		if not (eqs_raw is Array):
			continue
		var wearer := ""
		var cid := str(snap.get("id", ""))
		var crow: Variant = char_rows.get(cid, {})
		if crow is Dictionary:
			wearer = str((crow as Dictionary).get("name_zh", cid))
		else:
			wearer = cid
		for ei in (eqs_raw as Array).size():
			var bid := str((eqs_raw as Array)[ei])
			if bid != "":
				out.append({"id": bid, "price": gear_sell_price(bid), "where": "board",
					"board_index": bi, "equip_index": ei, "wearer": wearer})
	for si in bench.size():
		var entry_raw: Variant = bench[si]
		if not (entry_raw is Dictionary):
			continue
		var entry: Dictionary = entry_raw
		var unit_raw: Variant = entry.get("unit", null)
		var eq_list: Array = []
		var wearer_b := str(entry.get("name", ""))
		if unit_raw is BattleUnit:
			var bu: BattleUnit = unit_raw
			eq_list = bu.equips
			if wearer_b == "":
				wearer_b = bu.id
		elif unit_raw is Dictionary:
			var ud: Dictionary = unit_raw
			var eq_raw: Variant = ud.get("equips", [])
			if eq_raw is Array:
				eq_list = eq_raw as Array
			if wearer_b == "":
				wearer_b = str(ud.get("id", ""))
		for ei2 in eq_list.size():
			var bid2 := str(eq_list[ei2])
			if bid2 != "":
				out.append({"id": bid2, "price": gear_sell_price(bid2), "where": "bench",
					"bench_index": si, "equip_index": ei2, "wearer": wearer_b})
	return out


## 卖掉装备：只在装备商店；装备可从角色身上取下，所以棋盘/备战席的也直接卖。
func sell_gear(index: int) -> String:
	if not is_gear_shop():
		return "不在装备商店"
	var entries := gear_sale_entries()
	if index < 0 or index >= entries.size():
		return "没有这件装备"
	var e: Dictionary = entries[index]
	var id := str(e.get("id", ""))
	var price := gear_sell_price(id)
	if price <= 0:
		return "这件不能卖"
	match str(e.get("where", "")):
		"inventory":
			var inv_i := int(e.get("inv_index", -1))
			if inv_i < 0 or inv_i >= inventory.size() or inventory[inv_i] != id:
				return "没有这件装备"
			inventory.remove_at(inv_i)
		"board":
			var bi := int(e.get("board_index", -1))
			var ei := int(e.get("equip_index", -1))
			if bi < 0 or bi >= board.size() or not (board[bi] is Dictionary):
				return "没有这件装备"
			var bsnap: Dictionary = board[bi]
			var beqs_raw: Variant = bsnap.get("equips", [])
			if not (beqs_raw is Array):
				return "没有这件装备"
			var beqs: Array = beqs_raw
			if ei < 0 or ei >= beqs.size() or str(beqs[ei]) != id:
				return "没有这件装备"
			beqs.remove_at(ei)
		"bench":
			var si := int(e.get("bench_index", -1))
			var ei2 := int(e.get("equip_index", -1))
			if si < 0 or si >= bench.size() or not (bench[si] is Dictionary):
				return "没有这件装备"
			var bentry: Dictionary = bench[si]
			var bu_raw: Variant = bentry.get("unit", null)
			if bu_raw is BattleUnit:
				var bu2: BattleUnit = bu_raw
				if ei2 < 0 or ei2 >= bu2.equips.size() or bu2.equips[ei2] != id:
					return "没有这件装备"
				bu2.equips.remove_at(ei2)
			elif bu_raw is Dictionary:
				var ud2: Dictionary = bu_raw
				var ueq_raw: Variant = ud2.get("equips", [])
				if not (ueq_raw is Array):
					return "没有这件装备"
				var ueqs: Array = ueq_raw
				if ei2 < 0 or ei2 >= ueqs.size() or str(ueqs[ei2]) != id:
					return "没有这件装备"
				ueqs.remove_at(ei2)
			else:
				return "没有这件装备"
		_:
			return "没有这件装备"
	gold += price
	return ""


## 离开装备商店：回合数 +1，清空货架和进店明细，走到下一格或结束。
func leave_gear_shop() -> bool:
	if not is_gear_shop():
		return false
	round_num += 1
	gear_shop.clear()
	gear_visit = {}
	return _walk_after_node(false)


# ---------------------------------------------------------------------------
# 事件 / 休息处：进门选 1 次，选完还能买人、锻造、布阵，再离开
# ---------------------------------------------------------------------------

## 当前事件的选项，不含“离开”。
func event_choices() -> Array[Dictionary]:
	return RunEvents.choices(str(current_option().get("event", "")))


## 第 i 个选项能招的角色 id；没有就是空的。
func event_unit_ids(i: int) -> Array[String]:
	return RunEvents.unit_ids(event_choices()[i], run_seed, stage, cell)


## 第 i 个选项能指定的角色：场上的（由场景传进来）加备战席的。
func event_targets(i: int, board_units: Array) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	var choice := event_choices()[i]
	for u: BattleUnit in _own_units(board_units):
		if RunEvents.unit_reason(choice, u, board_units.has(u)) == "":
			out.append(u)
	return out


func _own_units(board_units: Array) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in board_units:
		if u.side == 0 and not u.summoned and not u.is_token:
			out.append(u)
	for entry: Variant in bench:
		if entry is Dictionary and entry.get("unit", null) is BattleUnit:
			out.append(entry["unit"])
	return out


## 背包里这件装备能不能给第 i 个选项用；空串 = 能。
func event_gear_reason(i: int, gear: String) -> String:
	if not inventory.has(gear):
		return "要选背包里的装备，穿着的先卸下"
	if RunEvents.gear_tier(event_choices()[i]) == "quality":
		return "" if GearRules.tier_of(gear) == "quality" else "要选 1 件优质装备"
	return "" if GearRules.tier_of(gear) == "basic" else "要选 1 件基础装备"


## 这件装备能变成哪 3 件；第一次看时抽好存下来，反复看、退出重进都不变。
func event_remakes(i: int, gear: String) -> Array[String]:
	var key := "%d/%s" % [i, gear]
	if not event_rolls.has(key):
		var pool: Array[String] = GearRules.qualities_of_base(gear)
		if str(event_choices()[i].get("remake", "")) == RunEvents.REMAKE_SWAP:
			pool = GearRules.all_of("quality")
			pool.erase(gear)
		event_rolls[key] = GearRules.pick_three(pool, [], _school_order(), rng)
	return _to_string_array(event_rolls[key])


## 第 i 个选项现在能不能选；空串 = 能选，否则返回原因。board_units：场上的单位。
func event_choice_reason(i: int, board_units: Array = []) -> String:
	if not is_event() or visit_done:
		return "这里已经选过了"
	var list := event_choices()
	if i < 0 or i >= list.size():
		return "没有这个选项"
	var choice := list[i]
	var cost := int(choice.get("cost_gold", 0))
	if not can_afford(cost):
		return "金币不够，还差 %d 金" % (cost - gold)
	if insurance < int(choice.get("cost_insurance", 0)):
		return "已经没有保险了"
	if relics.has(str(choice.get("gain_relic", ""))):
		return "已经有这个遗物了"
	if (choice.has("gain_units") or choice.has("gain_race")) and first_empty_bench() < 0:
		return "备战席满了，先腾出 1 格"
	if choice.has("sign_ledger") and hunt_ledger_signed:
		return "已经签过积分簿了"
	if choice.has("cost_unit") and _own_units(board_units).size() < 2:
		return "只剩 1 名角色了"
	if RunEvents.needs_unit(choice) and event_targets(i, board_units).is_empty():
		return _no_target_reason(choice)
	if RunEvents.needs_gear(choice) and not inventory.any(func(id: String) -> bool: return event_gear_reason(i, id) == ""):
		return "背包里没有%s装备（穿着的先卸下）" % ("优质" if RunEvents.gear_tier(choice) == "quality" else "基础")
	return ""


func _no_target_reason(choice: Dictionary) -> String:
	if choice.has("cost_unit"):
		return "没有 %d 金以上或 2 星以上的角色" % RunEvents.SACRIFICE_MIN_COST
	if choice.has("unit_star_up"):
		return "没有 %d 金以下的 1 星角色" % int(choice["unit_star_up"])
	if choice.has("unit_silence"):
		return "场上没有能选的角色，要有靠法力放的技能"
	return "场上没有能选的角色"


## 选第 i 个选项，付代价、拿奖励；unit_pick：招人时选第几名。失败返回原因且不改状态。
## pick：要指定对象时传 {unit: BattleUnit} 或 {gear: 装备 id, make: 变成哪件}；board_units：场上的单位。
## 献出去的如果是场上的角色，由场景把他从棋盘上拿掉。
func claim_event(i: int, unit_pick: int = 0, pick: Dictionary = {}, board_units: Array = []) -> String:
	var reason := event_choice_reason(i, board_units)
	if reason != "":
		return reason
	var choice := event_choices()[i]
	var unit_ids := event_unit_ids(i)
	if not unit_ids.is_empty() and (unit_pick < 0 or unit_pick >= unit_ids.size()):
		return "没有这名角色"
	var target: BattleUnit = pick.get("unit", null)
	if RunEvents.needs_unit(choice):
		if target == null or not _own_units(board_units).has(target):
			return "先选 1 名角色"
		reason = RunEvents.unit_reason(choice, target, board_units.has(target))
	var gear := str(pick.get("gear", ""))
	var make := str(pick.get("make", ""))
	if RunEvents.needs_gear(choice):
		reason = event_gear_reason(i, gear)
		if reason == "" and choice.has("remake") and not event_remakes(i, gear).has(make):
			reason = "先选变成哪一件"
	if reason != "":
		return reason

	spend(int(choice.get("cost_gold", 0)))
	insurance -= int(choice.get("cost_insurance", 0))
	if target != null and RunEvents.needs_unit(choice):
		_change_unit(choice, target)
	if RunEvents.needs_gear(choice):
		_remove_one_from_inventory(gear)
		if choice.has("remake"):
			inventory.append(make)
	for key: String in RunEvents.NEXT_KEYS:
		if choice.has(key):
			next_fight[key] = int(next_fight.get(key, 0)) + int(choice[key])
	gain(int(choice.get("gain_gold", 0)))
	if choice.has("bet"):
		if not next_fight.has("bets"):
			next_fight["bets"] = []
		next_fight["bets"].append({
			"event": str(current_option().get("event", "")), "kind": str(choice["bet"]),
			"sec": int(choice.get("bet_sec", 0)),
			"equips": _to_string_array(choice.get("gain_equips", [])),
			"pick": _to_string_array(choice.get("gain_pick", [])),
		})
	else:
		for id: Variant in choice.get("gain_equips", []):
			inventory.append(str(id))
	if choice.has("sign_ledger"):
		hunt_ledger_signed = true
	if choice.has("gain_relic"):
		relics.append(str(choice["gain_relic"]))
	if not unit_ids.is_empty():
		_recruit(str(unit_ids[unit_pick]), int(choice.get("gain_star", 1)))
	visit_done = true
	return ""


## 指定的那名角色：献出去（装备回背包）、加永久生命、升星，或者记下他下一场的代价。
func _change_unit(choice: Dictionary, u: BattleUnit) -> void:
	if choice.has("cost_unit"):
		return_unit_equips(u)
		return_copies_to_pool(u.id, u.star)
		var slot := bench_index_of(u)
		if slot >= 0:
			bench[slot] = null
		return
	u.perm_hp += int(choice.get("unit_perm_hp", 0))
	u.next_hp_cut += int(choice.get("unit_hp_cut", 0))
	u.next_silence = u.next_silence or choice.has("unit_silence")
	if choice.has("unit_star_up"):
		var had := Economy.star_copies(u.star)
		raise_star(u)
		if card_pool.has(u.id):
			card_pool[u.id] = maxi(0, int(card_pool[u.id]) - Economy.star_copies(u.star) + had)


## 升 1 星：生命和攻击按星级倍率换算，生命回满。
func raise_star(u: BattleUnit) -> void:
	var ratio := Economy.star_hp_mult(u.star + 1) / Economy.star_hp_mult(u.star)
	u.star += 1
	u.max_hp = roundi(u.max_hp * ratio)
	u.atk = roundi(u.atk * ratio)
	u.hp = u.max_hp


## 免费得到 1 名角色，放进备战席；和买的一样占牌池张数。
func _recruit(id: String, star: int) -> void:
	var row: Dictionary = RuleData.index("characters").get(id, {})
	var entry := new_bench_entry({
		"id": id, "tex": str(row.get("icon", "")), "name": str(row.get("name_zh", id)),
		"cost": int(row.get("cost", 0)), "stats": row,
	})
	var u: BattleUnit = entry["unit"]
	u.star = star
	u.max_hp = roundi(u.max_hp * Economy.star_hp_mult(star))
	u.hp = u.max_hp
	u.atk = roundi(u.atk * Economy.star_atk_mult(star))
	place_first_empty(entry)
	if card_pool.has(id):
		card_pool[id] = maxi(0, int(card_pool[id]) - Economy.star_copies(star))


func repair_reason() -> String:
	if not is_rest() or visit_done:
		return "这里已经选过了"
	if insurance >= START_INSURANCE:
		return "保险完好"
	if insurance_repairs >= Economy.INSURANCE_REPAIR_MAX:
		return "这一局已经修过 %d 次" % Economy.INSURANCE_REPAIR_MAX
	return ""


func rest_repair() -> String:
	var reason := repair_reason()
	if reason != "":
		return reason
	insurance += 1
	insurance_repairs += 1
	visit_done = true
	return ""


func train_reason() -> String:
	if not is_rest() or visit_done:
		return "这里已经选过了"
	if level >= Economy.LEVEL_MAX:
		return "已经满级"
	return ""


func rest_train() -> String:
	var reason := train_reason()
	if reason != "":
		return reason
	add_exp(Economy.REST_XP)
	visit_done = true
	return ""


## 能不能选安心锻造：背包里要有能配成一对的材料。
func rest_forge_reason() -> String:
	if not is_rest() or visit_done:
		return "这里已经选过了"
	for i in inventory.size():
		for j in range(i + 1, inventory.size()):
			if GearRules.pair_kind(inventory[i], inventory[j]) != "":
				return ""
	return "背包里没有能锻造的 2 件装备（穿着的先卸下）"


## 这一对能不能安心锻造：和平时一样的配方，只是不看金币。
func rest_pair_check(a: String, b: String) -> String:
	if not is_rest() or visit_done:
		return "这里已经选过了"
	if GearRules.pair_kind(a, b) == "":
		return GearRules.pair_reason(a, b)
	return _pair_inventory_reason(a, b)


## 哪几件材料可以留下：做转职时原型照样消耗，只能留基础。
func rest_keep_options(a: String, b: String) -> Array[String]:
	var out: Array[String] = []
	if GearRules.pair_kind(a, b) == "":
		return out
	for id: String in [a, b]:
		if GearRules.tier_of(id) != "proto" and not out.has(id):
			out.append(id)
	return out


## 安心锻造：不花金币，留下 keep 那件材料；每次休息 1 次。
func rest_forge(a: String, b: String, choice: String, keep: String) -> String:
	var reason := rest_pair_check(a, b)
	if reason != "":
		return reason
	if not rest_keep_options(a, b).has(keep):
		return "先选留下哪件材料"
	reason = _forge(a, b, choice, 0, keep)
	if reason == "":
		visit_done = true
	return reason


## 事件或休息处什么都不选。
func skip_visit() -> bool:
	if not is_visit_open():
		return false
	visit_done = true
	return true


## 离开事件或休息处：选过（或跳过）才能走，回合数 +1。
func leave_visit() -> bool:
	if not (is_event() or is_rest()) or not visit_done:
		return false
	round_num += 1
	gear_visit = {}
	visit_done = false
	event_rolls.clear()
	return _walk_after_node(false)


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
		# 事件代价也留着，合成躲不掉
		keep_unit.next_hp_cut = maxi(keep_unit.next_hp_cut, donor.next_hp_cut)
		keep_unit.next_silence = keep_unit.next_silence or donor.next_silence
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

## 下一档所需累计积分：正式流程 12 / 25 / 50 / 100，试玩 20 / 50 / 90 / 140，之后每 40。
func hunt_next_threshold() -> int:
	var tier := maxi(0, hunt_reward_tier)
	var steps := HUNT_THRESHOLDS_FLOW if run_flow else HUNT_THRESHOLDS
	if tier < steps.size():
		return steps[tier]
	return steps[steps.size() - 1] + (tier - steps.size() + 1) * HUNT_REPEAT_STEP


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
		_add_reward("hunt", "优质")
		return {"kind": "equipment", "rarity": "优质"}
	if step == 2:
		if not relics.has(HUNT_RELIC_ID):
			relics.append(HUNT_RELIC_ID)
			_reroll_pending_relic(HUNT_RELIC_ID)
		return {"kind": "relic", "id": HUNT_RELIC_ID}
	_add_reward("hunt", "传说")
	return {"kind": "equipment", "rarity": "传说"}


## 刚拿到的遗物如果正好在待选的 3 个里，重抽那 3 个，免得选到重复的。
func _reroll_pending_relic(id: String) -> void:
	for reward: Dictionary in pending_rewards:
		if reward_type(reward) == REWARD_RELIC and (reward["options"] as Array).has(id):
			reward["options"] = RunRelics.pick_three(board, _owned_equipment_ids(), relics, rng)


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
		"version": 2,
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
		"clauses": clauses.duplicate(),
		"abyss_cores": abyss_cores,
		"forge_cache": forge_cache.duplicate(true),
		"pending_rewards": pending_rewards.duplicate(true),
		"drop_dry": drop_dry,
		"core_owed": core_owed,
		"gear_shop": gear_shop.duplicate(true),
		"gear_visit": gear_visit.duplicate(true),
		"visit_done": visit_done,
		"events_seen": events_seen.duplicate(),
		"next_fight": next_fight.duplicate(true),
		"event_rolls": event_rolls.duplicate(true),
		"paid_claims": paid_claims.duplicate(),
		"insurance_repairs": insurance_repairs,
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
		"map_id": map_id,
		"boss_id": boss_id,
		"map_seen": map_seen,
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
	clauses = _to_string_array(data.get("clauses", []))
	abyss_cores = maxi(0, int(data.get("abyss_cores", 0)))
	forge_cache.clear()
	var saved_forge: Variant = data.get("forge_cache", {})
	if saved_forge is Dictionary:
		var fc: Dictionary = saved_forge
		for k: Variant in fc:
			var key_text := str(k)
			if not key_text.contains("+"):
				continue
			forge_cache[key_text] = _to_string_array(fc[k])
	# 装备获取新字段（旧存档缺字段用默认值）
	pending_rewards.clear()
	var saved_rewards: Variant = data.get("pending_rewards", [])
	if saved_rewards is Array:
		for raw_reward: Variant in (saved_rewards as Array):
			if not (raw_reward is Dictionary):
				continue
			var rw: Dictionary = raw_reward
			var restored := {
				"source": str(rw.get("source", "")),
				"rarity": str(rw.get("rarity", "")),
				"options": _to_string_array(rw.get("options", [])),
				"skip_gold": int(rw.get("skip_gold", Economy.GEAR_REWARD_SKIP_GOLD)),
			}
			if reward_type(rw) != REWARD_EQUIP:
				restored["type"] = reward_type(rw)
			pending_rewards.append(restored)
	drop_dry = maxi(0, int(data.get("drop_dry", 0)))
	core_owed = bool(data.get("core_owed", false))
	gear_shop.clear()
	var saved_gear_shop: Variant = data.get("gear_shop", [])
	if saved_gear_shop is Array:
		for raw_item: Variant in (saved_gear_shop as Array):
			if not (raw_item is Dictionary):
				continue
			var it: Dictionary = raw_item
			gear_shop.append({
				"id": str(it.get("id", "")),
				"cost": int(it.get("cost", 0)),
				"sold": bool(it.get("sold", false)),
			})
	gear_visit = {}
	var saved_visit: Variant = data.get("gear_visit", {})
	if saved_visit is Dictionary:
		var gv: Dictionary = saved_visit
		for k: Variant in gv:
			gear_visit[str(k)] = int(gv[k])
	visit_done = bool(data.get("visit_done", false))
	events_seen = _to_string_array(data.get("events_seen", []))
	next_fight = {}
	if data.get("next_fight") is Dictionary:
		next_fight = (data["next_fight"] as Dictionary).duplicate(true)
	event_rolls.clear()
	if data.get("event_rolls") is Dictionary:
		for k: Variant in data["event_rolls"]:
			event_rolls[str(k)] = _to_string_array(data["event_rolls"][k])
	insurance_repairs = maxi(0, int(data.get("insurance_repairs", 0)))
	paid_claims.clear()
	if data.get("paid_claims") is Array:
		for v: Variant in data["paid_claims"]:
			paid_claims.append(int(v))
	else:
		# 旧存档没有这一项：那时每丢 1 份保险都赔过。
		for i in START_INSURANCE - insurance:
			paid_claims.append(i)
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
	map_id = str(data.get("map_id", RunMaps.default_map(stage)))
	boss_id = str(data.get("boss_id", RunMaps.default_boss(map_id)))
	map_seen = bool(data.get("map_seen", false))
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
