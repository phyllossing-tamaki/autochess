class_name RunRoute
extends RefCounted
## 路线与对手（纯逻辑，不依赖场景）：走格子、抽三选一、按强度生成对手。
## 数据：data/routes.json（每格的选项与强度）、data/encounters.json（对手队伍）。设计：docs/run_flow_design.md。

const TYPE_BATTLE := "battle"
const TYPE_BOSS := "boss"
const TYPE_SHOP := "shop"
const TYPE_EVENT := "event"
const TYPE_REST := "rest"
## 只写在 slots 里：开局时按概率变成普通战、事件或精英，不会出现在选项里。
const TYPE_RANDOM := "random"
const TYPES_READY: Array[String] = [TYPE_BATTLE, TYPE_BOSS, TYPE_SHOP, TYPE_EVENT, TYPE_REST]
## 不打架的去处。
const TYPES_QUIET: Array[String] = [TYPE_SHOP, TYPE_EVENT, TYPE_REST]
## slots 里能写的类型；事件只能由 random 抽出来。
const SLOT_TYPES: Array[String] = [TYPE_BATTLE, TYPE_BOSS, TYPE_SHOP, TYPE_REST, TYPE_RANDOM]
## 占位，后续做：填进 slots 会被校验拦下，也不会被抽出来。
const TYPES_PLANNED: Array[String] = ["forge"]

const TIER_NORMAL := "normal"
const TIER_HARD := "hard"
const TIER_ELITE := "elite"
const TIER_BOSS := "boss"
const TIERS: Array[String] = [TIER_NORMAL, TIER_HARD, TIER_ELITE, TIER_BOSS]

const COLS := 8
const ROWS := 4
## 自动站位：近战从这一列往后排，玩家半场（0～3 列）留空。
const FRONT_COL := 4
## 每段这一格必打精英：3 支里挑 1 支。
const ELITE_CELL := 6
const ELITE_CELL_SLOTS := 3
const ROW_ORDER: Array[int] = [1, 2, 0, 3]


# ---------------------------------------------------------------------------
# 走格子
# ---------------------------------------------------------------------------

static func cell_row(stage: int, cell: int) -> Dictionary:
	for row: Dictionary in RuleData.table("routes"):
		if int(row.get("stage", 0)) == stage and int(row.get("cell", 0)) == cell:
			return row
	return {}


static func cell_count(stage: int) -> int:
	var n := 0
	for row: Dictionary in RuleData.table("routes"):
		if int(row.get("stage", 0)) == stage:
			n = maxi(n, int(row.get("cell", 0)))
	return n


## 下一格 (stage, cell)；后面没有了返回 (0, 0)。输赢都往前走。
static func next_cell(stage: int, cell: int) -> Vector2i:
	if not cell_row(stage, cell + 1).is_empty():
		return Vector2i(stage, cell + 1)
	if not cell_row(stage + 1, 1).is_empty():
		return Vector2i(stage + 1, 1)
	return Vector2i.ZERO


# ---------------------------------------------------------------------------
# 种子：只由本局种子和位置决定，和玩家操作无关
# ---------------------------------------------------------------------------

static func options_seed(run_seed: int, stage: int, cell: int) -> int:
	return _mix(_mix(run_seed) + stage * 1000 + cell)


## battle_index：本局第几场战斗（从 1 起）。
static func battle_seed(run_seed: int, battle_index: int) -> int:
	return _mix(_mix(run_seed) + 1000000 + battle_index)


static func plan_seed(run_seed: int, stage: int) -> int:
	return _mix(_mix(run_seed) + 2000000 + stage)


static func event_seed(run_seed: int, stage: int, cell: int) -> int:
	return _mix(_mix(run_seed) + 3000000 + stage * 1000 + cell)


## 选路卡上那句痕迹用哪一句；只看位置，退出重进不变。
static func trace_seed(run_seed: int, stage: int, cell: int, slot: int) -> int:
	return _mix(_mix(run_seed) + 4000000 + stage * 1000 + cell * 10 + slot)


static func map_seed(run_seed: int, stage: int) -> int:
	return _mix(_mix(run_seed) + 5000000 + stage)


static func boss_seed(run_seed: int, stage: int) -> int:
	return _mix(_mix(run_seed) + 6000000 + stage)


static func _mix(v: int) -> int:
	var z := v + 0x1E3779B97F4A7C15
	z = (z ^ (z >> 30)) * 0x3F58476D1CE4E5B9
	z = (z ^ (z >> 27)) * 0x14D049BB133111EB
	return z ^ (z >> 31)


# ---------------------------------------------------------------------------
# 整段排布
# ---------------------------------------------------------------------------

## 整段每一格放什么：{格: [{type, tier}]}，顺序和 slots 一致。只看“本局种子 + 第几段”，开局就固定。
## slots 里的 random 按 event_pct / elite_pct 抽，其余是普通战；shop_group 同名的几个里挑 1 个变成商店；
## group 同名的几格合起来至少 1 格有事件，也至少 1 格全是战斗。
static func plan(run_seed: int, stage: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = plan_seed(run_seed, stage)
	var rows: Array[Dictionary] = []
	var shop_groups: Dictionary = {}
	for row: Dictionary in RuleData.table("routes"):
		if int(row.get("stage", 0)) != stage:
			continue
		rows.append(row)
		var slots: Array = row.get("slots", [])
		for i in slots.size():
			var shop_group := str((slots[i] as Dictionary).get("shop_group", ""))
			if shop_group != "":
				if not shop_groups.has(shop_group):
					shop_groups[shop_group] = []
				shop_groups[shop_group].append(Vector2i(int(row["cell"]), i))
	var shop_at: Dictionary = {}
	for shop_group: String in shop_groups:
		var places: Array = shop_groups[shop_group]
		shop_at[places[rng.randi_range(0, places.size() - 1)]] = true

	var out: Dictionary = {}
	var groups: Dictionary = {}
	for row: Dictionary in rows:
		var cell := int(row["cell"])
		var kinds: Array[Dictionary] = []
		var has_event := false
		var has_elite := false
		for slot: Dictionary in row.get("slots", []):
			var kind := _kind(str(slot.get("type", "")), str(slot.get("tier", TIER_NORMAL)))
			if kind["type"] == TYPE_RANDOM:
				if shop_at.has(Vector2i(cell, kinds.size())):
					kind = _kind(TYPE_SHOP)
				else:
					kind = _roll_random(slot, rng, has_event, has_elite)
					has_event = has_event or kind["type"] == TYPE_EVENT
					has_elite = has_elite or kind["tier"] == TIER_ELITE
				var group := str(slot.get("group", ""))
				if group != "":
					if not groups.has(group):
						groups[group] = []
					if not groups[group].has(cell):
						groups[group].append(cell)
			kinds.append(kind)
		out[cell] = kinds
	for group: String in groups:
		_keep_group(out, groups[group], rows, rng)
	return out


static func _kind(type: String, tier: String = TIER_NORMAL) -> Dictionary:
	return {"type": type, "tier": tier}


## 同一格最多 1 个事件、1 个精英，重复抽到就换成普通战。
static func _roll_random(slot: Dictionary, rng: RandomNumberGenerator, has_event: bool, has_elite: bool) -> Dictionary:
	var roll := rng.randi_range(1, 100)
	var event_pct := int(slot.get("event_pct", 0))
	if roll <= event_pct:
		return _kind(TYPE_BATTLE if has_event else TYPE_EVENT)
	if roll <= event_pct + int(slot.get("elite_pct", 0)) and not has_elite:
		return _kind(TYPE_BATTLE, TIER_ELITE)
	return _kind(TYPE_BATTLE)


## 两条保底：先挑 1 格全是战斗，再看其余格有没有事件，没有就补 1 个。
static func _keep_group(out: Dictionary, cells: Array, rows: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	var free: Array = cells.filter(func(c: int) -> bool:
		return (out[c] as Array).all(func(k: Dictionary) -> bool: return k["type"] in [TYPE_BATTLE, TYPE_EVENT]))
	if free.is_empty():
		return
	var fight_cell: int = free[rng.randi_range(0, free.size() - 1)]
	var kinds: Array = out[fight_cell]
	for i in kinds.size():
		if kinds[i]["type"] == TYPE_EVENT:
			kinds[i] = _kind(TYPE_BATTLE)
	var others: Array = cells.filter(func(c: int) -> bool: return c != fight_cell)
	if others.is_empty() or others.any(func(c: int) -> bool: return _has_type(out[c], TYPE_EVENT)):
		return
	var event_cell: int = others[rng.randi_range(0, others.size() - 1)]
	for row: Dictionary in rows:
		if int(row["cell"]) != event_cell:
			continue
		var slots: Array = row["slots"]
		for i in range(slots.size() - 1, -1, -1):
			if str(slots[i].get("type", "")) == TYPE_RANDOM and out[event_cell][i]["type"] != TYPE_SHOP:
				out[event_cell][i] = _kind(TYPE_EVENT)
				return


static func _has_type(kinds: Array, type: String) -> bool:
	return kinds.any(func(k: Dictionary) -> bool: return k["type"] == type)


## 这一格排到事件没有（抽事件之前先问一下）。
static func has_event(run_seed: int, stage: int, cell: int) -> bool:
	return _has_type(plan(run_seed, stage).get(cell, []), TYPE_EVENT)


# ---------------------------------------------------------------------------
# 抽选项
# ---------------------------------------------------------------------------

## 本格的选项：[{type, tier, encounter, power, reward_gold}]，事件另有 event（事件 id）；队伍类别互不相同。
## last_theme：上一场打过的类别，尽量不连着出现。event_id：这一格的事件；没有事件可用时留空，事件位换成普通战。
## map_id / boss_id：这一段的地图和 Boss；不填就按种子抽。
static func options(run_seed: int, stage: int, cell: int, last_theme: String = "", event_id: String = "",
		map_id: String = "", boss_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var row := cell_row(stage, cell)
	if row.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = options_seed(run_seed, stage, cell)
	var map := map_id if map_id != "" else RunMaps.pick(run_seed, stage)
	var boss := boss_id if boss_id != "" else RunMaps.pick_boss(run_seed, stage, map)
	var fresh: Array[Dictionary] = []
	var recent: Array[Dictionary] = []
	for enc: Dictionary in _shuffled(_pool(RunMaps.pool(map, str(row.get("pool", "")))), rng):
		if last_theme != "" and str(enc.get("theme", "")) == last_theme:
			recent.append(enc)
		else:
			fresh.append(enc)
	var queue: Array[Dictionary] = fresh + recent
	var used: Dictionary = {}
	var row_power := float(row.get("power", 1.0))
	var row_win_gold := int(row.get("win_gold", 0))
	var slots: Array = row.get("slots", [])
	var kinds: Array = plan(run_seed, stage)[cell]
	for i in slots.size():
		var slot: Dictionary = slots[i]
		var type: String = kinds[i]["type"]
		if type == TYPE_EVENT and event_id == "":
			type = TYPE_BATTLE
		if TYPES_QUIET.has(type):
			var quiet := {
				"type": type,
				"tier": TIER_NORMAL,
				"encounter": "",
				"power": float(slot.get("power", 1.0)),
				"reward_gold": quiet_gold(type),
			}
			if type == TYPE_EVENT:
				quiet["event"] = event_id
			out.append(quiet)
			continue
		if not TYPES_READY.has(type):
			push_error("[RunRoute] %s 的选项类型还没做：%s" % [row.get("id", ""), type])
			continue
		if type == TYPE_BOSS and boss != "":
			out.append(boss_option(stage, boss))
			continue
		var tier: String = kinds[i]["tier"]
		var power := float(slot.get("power", row_power))
		for enc: Dictionary in queue:
			var theme := str(enc.get("theme", ""))
			if used.has(theme):
				continue
			used[theme] = true
			out.append({
				"type": type,
				"tier": tier,
				"encounter": str(enc.get("id", "")),
				"power": power,
				"reward_gold": reward_gold(tier) + row_win_gold,
			})
			break
	return out


## 这一段 Boss 战的选项；提前看 Boss 用的也是它。这一段没有 Boss 格时返回空。
static func boss_option(stage: int, boss_id: String) -> Dictionary:
	if encounter(boss_id).is_empty():
		return {}
	for row: Dictionary in RuleData.table("routes"):
		if int(row.get("stage", 0)) != stage:
			continue
		for slot: Dictionary in row.get("slots", []):
			if str(slot.get("type", "")) == TYPE_BOSS:
				var tier := str(slot.get("tier", TIER_BOSS))
				return {
					"type": TYPE_BOSS,
					"tier": tier,
					"encounter": boss_id,
					"power": float(slot.get("power", row.get("power", 1.0))),
					"reward_gold": reward_gold(tier) + int(row.get("win_gold", 0)),
				}
	return {}


static func reward_gold(tier: String) -> int:
	return Economy.HARD_WIN_GOLD if tier == TIER_HARD else 0


## 不打架的去处进门给多少金（利息和经验另算）。
static func quiet_gold(type: String) -> int:
	match type:
		TYPE_SHOP:
			return Economy.GEAR_SHOP_GOLD
		TYPE_EVENT:
			return Economy.EVENT_GOLD
		TYPE_REST:
			return Economy.REST_GOLD
	return 0


static func encounter(id: String) -> Dictionary:
	return RuleData.index("encounters").get(id, {})


static func _pool(pool: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for enc: Dictionary in RuleData.table("encounters"):
		if str(enc.get("pool", "")) == pool:
			out.append(enc)
	return out


static func _shuffled(list: Array[Dictionary], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


# ---------------------------------------------------------------------------
# 生成对手
# ---------------------------------------------------------------------------

## 选项里的对手（side 1，已算星级和强度）。精英战：队伍写了 elite 就由它顶替第 1 名（星级照旧），
## 没写的是旧存档里的角色队伍，leader 那名 +1 星。
## next_fight：RunState.next_fight，事件让下一场敌人攻击、生命多百分之几。
static func build_foes(option: Dictionary, next_fight: Dictionary = {}) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	var enc := encounter(str(option.get("encounter", "")))
	var scale := float(option.get("power", 1.0)) * float(enc.get("adj", 1.0))
	var hp_mult := 1.0 + int(next_fight.get("foe_hp", 0)) / 100.0
	var atk_mult := 1.0 + int(next_fight.get("foe_atk", 0)) / 100.0
	var tier := str(option.get("tier", ""))
	var leader := int(enc.get("leader", -1)) if tier == TIER_HARD or tier == TIER_ELITE else -1
	var elite := str(enc.get("elite", "")) if tier == TIER_ELITE else ""
	var specs: Array = enc.get("units", [])
	var melee := 0
	var ranged := 0
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var id := elite if elite != "" and i == 0 else str(spec.get("id", ""))
		var row: Dictionary = spec["stats"] if spec.has("stats") and id != elite else _unit_row(id)
		if row.is_empty():
			push_error("[RunRoute] %s 找不到单位：%s" % [enc.get("id", ""), id])
			continue
		var pos := Vector2i(int(spec.get("x", -1)), int(spec.get("y", -1)))
		if not spec.has("x"):
			if int(row.get("range", 1)) <= 1:
				pos = Vector2i(FRONT_COL + floori(melee / float(ROWS)), ROW_ORDER[melee % ROWS])
				melee += 1
			else:
				pos = Vector2i(COLS - 1 - floori(ranged / float(ROWS)), ROW_ORDER[ranged % ROWS])
				ranged += 1
		var u := BattleUnit.from_row(row, 1, pos.x, pos.y)
		u.id = id
		u.star = clampi(int(spec.get("star", 1)) + (1 if i == leader else 0), 1, 3)
		u.max_hp = maxi(1, roundi(u.max_hp * Economy.star_hp_mult(u.star) * scale * hp_mult))
		u.hp = u.max_hp
		u.atk = roundi(u.atk * Economy.star_atk_mult(u.star) * scale * atk_mult)
		out.append(u)
	return out


static func _unit_row(id: String) -> Dictionary:
	return RuleData.index("monsters" if id.begins_with("MON_") else "characters").get(id, {})


# ---------------------------------------------------------------------------
# 数据校验（validate_data.gd 与单测共用）
# ---------------------------------------------------------------------------

static func _is_nonneg_int(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return int(v) >= 0
	if typeof(v) == TYPE_FLOAT:
		var f := float(v)
		return is_finite(f) and f == floorf(f) and f >= 0.0
	return false


static func check_data(routes: Array, encounters: Array, characters: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var monsters: Dictionary = RuleData.index("monsters")
	var themes_by_pool: Dictionary = {}
	## 批次 -> 有问题的队伍：混进玩家角色的 / 没有精英怪的。
	var human_pools: Dictionary = {}
	var no_elite_pools: Dictionary = {}
	for enc: Dictionary in encounters:
		var eid := str(enc.get("id", ""))
		var pool := str(enc.get("pool", ""))
		if not themes_by_pool.has(pool):
			themes_by_pool[pool] = {}
		themes_by_pool[pool][str(enc.get("theme", ""))] = true
		var specs: Array = enc.get("units", [])
		if specs.is_empty():
			errors.append("[encounters] %s 没有单位" % eid)
		if int(enc.get("leader", -1)) >= specs.size():
			errors.append("[encounters] %s 的 leader 超出人数" % eid)
		var taken: Dictionary = {}
		for spec: Dictionary in specs:
			var uid := str(spec.get("id", ""))
			if not uid.begins_with("MON_"):
				human_pools[pool] = eid
			if spec.has("stats") or characters.has(uid):
				continue
			if str((monsters.get(uid, {}) as Dictionary).get("hp", "")) == "":
				errors.append("[encounters] %s 引用的单位 %s 不存在或没填属性，也没有 stats" % [eid, uid])
		var elite := str(enc.get("elite", ""))
		if elite == "":
			no_elite_pools[pool] = eid
		elif str((monsters.get(elite, {}) as Dictionary).get("tags", "")) != "精英":
			errors.append("[encounters] %s 的 elite 不是精英怪：%s" % [eid, elite])
		for tier_name: String in [TIER_NORMAL, TIER_ELITE]:
			taken.clear()
			for u: BattleUnit in build_foes({"encounter": eid, "tier": tier_name}):
				for dx in u.footprint:
					for dy in u.footprint:
						var c := Vector2i(u.x + dx, u.y + dy)
						if taken.has(c) or not Rect2i(FRONT_COL, 0, COLS - FRONT_COL, ROWS).has_point(c):
							errors.append("[encounters] %s 的 %s 站位重叠或越界：%s" % [eid, u.id, c])
						taken[c] = true
	var seen: Dictionary = {}
	var shop_cells_by_stage: Dictionary = {}
	## 段 + 组名 -> {cells: 有几格, open: 其中一定没有商店和休息处的格数, shop: 会不会占掉 1 格}
	var groups: Dictionary = {}
	var shop_groups: Dictionary = {}
	for row: Dictionary in routes:
		var rid := str(row.get("id", ""))
		var key := Vector2i(int(row.get("stage", 0)), int(row.get("cell", 0)))
		if seen.has(key):
			errors.append("[routes] %s 的段、格重复" % rid)
		seen[key] = true
		if key.y > 1 and cell_row(key.x, key.y - 1).is_empty():
			errors.append("[routes] %s 前面缺一格" % rid)
		if float(row.get("power", 0.0)) <= 0.0:
			errors.append("[routes] %s 的 power 必须大于 0" % rid)
		if row.has("win_gold") and not _is_nonneg_int(row.get("win_gold")):
			errors.append("[routes] %s 的 win_gold 必须是不小于 0 的整数" % rid)
		var slots: Array = row.get("slots", [])
		if slots.is_empty():
			errors.append("[routes] %s 没有选项" % rid)
		var shop_count := 0
		var fixed_shops := 0
		var rest_count := 0
		var fixed_elites := 0
		## combat_count：一定是战斗的；combat_max：抽完最多有几个战斗。
		var combat_count := 0
		var combat_max := 0
		var row_groups: Dictionary = {}
		for slot: Dictionary in slots:
			var type := str(slot.get("type", ""))
			var tier_name := str(slot.get("tier", ""))
			if TYPES_PLANNED.has(type):
				errors.append("[routes] %s 用了后续才做的类型：%s" % [rid, type])
			elif type == TYPE_EVENT:
				errors.append("[routes] %s 的事件只能由 random 抽出来" % rid)
			elif not SLOT_TYPES.has(type):
				errors.append("[routes] %s 的类型不认识：%s" % [rid, type])
			if not TIERS.has(tier_name):
				errors.append("[routes] %s 的档位不认识：%s" % [rid, slot.get("tier", "")])
			if slot.has("power"):
				var raw_power: Variant = slot.get("power")
				if typeof(raw_power) != TYPE_INT and typeof(raw_power) != TYPE_FLOAT:
					errors.append("[routes] %s 的 slot.power 应为数值: %s" % [rid, str(raw_power)])
				elif float(raw_power) <= 0.0:
					errors.append("[routes] %s 的 slot.power 必须大于 0" % rid)
			if type == TYPE_SHOP:
				shop_count += 1
				fixed_shops += 1
			elif type == TYPE_REST:
				rest_count += 1
			elif type == TYPE_BATTLE or type == TYPE_BOSS:
				combat_count += 1
				combat_max += 1
			elif type == TYPE_RANDOM:
				combat_max += 1
				errors.append_array(_check_random_slot(rid, key.y, slot))
				if str(slot.get("group", "")) != "":
					row_groups[str(slot["group"])] = true
				var shop_group := str(slot.get("shop_group", ""))
				if shop_group != "":
					shop_count += 1
					shop_groups["%d/%s" % [key.x, shop_group]] = key.x
			if type != TYPE_RANDOM:
				for field: String in ["event_pct", "elite_pct", "group", "shop_group"]:
					if slot.has(field):
						errors.append("[routes] %s 的 %s 只能写在 random 上" % [rid, field])
			if tier_name == TIER_ELITE:
				fixed_elites += 1
				if key.y != ELITE_CELL:
					errors.append("[routes] %s 的固定精英只能在第 %d 格" % [rid, ELITE_CELL])
		if shop_count > 1:
			errors.append("[routes] %s 每格最多 1 个商店" % rid)
		if rest_count > 1:
			errors.append("[routes] %s 每格最多 1 个休息处" % rid)
		if combat_count < 1:
			errors.append("[routes] %s 至少要 1 个战斗选项" % rid)
		if shop_count > 0 and key.y < 3:
			errors.append("[routes] %s 的商店第 3 格起才有" % rid)
		if fixed_shops > 0:
			shop_cells_by_stage[key.x] = int(shop_cells_by_stage.get(key.x, 0)) + 1
		for group: String in row_groups:
			var group_key := "%d/%s" % [key.x, group]
			var info: Dictionary = groups.get(group_key, {"cells": 0, "open": 0, "shop": false})
			info["cells"] += 1
			if fixed_shops + rest_count == 0:
				info["open"] += 1
			if shop_count > fixed_shops:
				info["shop"] = true
			groups[group_key] = info
		if key.y == ELITE_CELL:
			if fixed_elites != ELITE_CELL_SLOTS or slots.size() != ELITE_CELL_SLOTS:
				errors.append("[routes] %s 必须正好是 %d 个精英" % [rid, ELITE_CELL_SLOTS])
		var row_pools: Array[String] = []
		for map: Dictionary in RunMaps.in_stage(key.x):
			row_pools.append(RunMaps.pool(str(map["id"]), str(row.get("pool", ""))))
		if row_pools.is_empty():
			row_pools.append(str(row.get("pool", "")))
		for row_pool: String in row_pools:
			if human_pools.has(row_pool):
				errors.append("[routes] %s 的对手里混进了玩家角色：%s" % [rid, human_pools[row_pool]])
			if no_elite_pools.has(row_pool) and slots.any(func(slot: Dictionary) -> bool:
					return str(slot.get("tier", "")) == TIER_ELITE or slot.has("elite_pct")):
				errors.append("[routes] %s 会打精英，但 %s 没写精英怪" % [rid, no_elite_pools[row_pool]])
			var themes: Dictionary = themes_by_pool.get(row_pool, {})
			if themes.size() < combat_max:
				errors.append("[routes] %s 的队伍类别不够 %d 种" % [rid, combat_max])
	for shop_group: String in shop_groups:
		var shop_stage: int = shop_groups[shop_group]
		shop_cells_by_stage[shop_stage] = int(shop_cells_by_stage.get(shop_stage, 0)) + 1
	for shop_stage: int in shop_cells_by_stage:
		if int(shop_cells_by_stage[shop_stage]) > 2:
			errors.append("[routes] 第 %d 段商店最多 2 格" % shop_stage)
	for group_key: String in groups:
		var info: Dictionary = groups[group_key]
		if int(info["cells"]) < 2 or int(info["open"]) - (1 if info["shop"] else 0) < 1:
			errors.append("[routes] 保底组 %s 的格子不够：要 1 格放事件、1 格全是战斗" % group_key)
	return errors


static func _check_random_slot(rid: String, cell: int, slot: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if str(slot.get("tier", "")) != TIER_NORMAL:
		errors.append("[routes] %s 的 random 档位只能写 normal" % rid)
	var total := 0.0
	for field: String in ["event_pct", "elite_pct"]:
		var raw: Variant = slot.get(field, 0)
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append("[routes] %s 的 %s 应为数值: %s" % [rid, field, str(raw)])
			continue
		if float(raw) < 0.0 or float(raw) > 100.0:
			errors.append("[routes] %s 的 %s 应在 0~100" % [rid, field])
		total += float(raw)
	if total > 100.0:
		errors.append("[routes] %s 的 event_pct + elite_pct 超过 100" % rid)
	if slot.has("elite_pct") and cell < 3:
		errors.append("[routes] %s 的 elite_pct 第 3 格起才有" % rid)
	return errors
