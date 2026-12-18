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

## 一局内的阶段：准备（买/上阵）→ 战斗 → 结算 → 下一回合准备。
enum Phase { PREPARE, BATTLE, SETTLE, GAME_OVER }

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
## node_type: battle / boss / event / shop_rest。
func settle_round(win: bool, node_type: String = "battle") -> Dictionary:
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
	gold += interest + base + event
	var xp_gained := 0
	if not defeated:
		xp_gained = Economy.XP_PER_NODE
		add_node_xp()
	phase = Phase.GAME_OVER if defeated else Phase.SETTLE
	last_settle = {
		"round": round_before,
		"win": win,
		"node_type": node_type,
		"interest": interest,
		"base": base,
		"event": event,
		"compensation": comp,
		"total_income": interest + base + event + comp,
		"gold_before": gold_before,
		"gold_after": gold,
		"xp": xp_gained,
		"level_before": level_before,
		"level_after": level,
		"defeated": defeated,
		"phase": phase,
	}
	return last_settle


## 结算 → 下一回合准备；出局后不可推进。
func advance_round() -> bool:
	if phase != Phase.SETTLE:
		return false
	phase = Phase.PREPARE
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
