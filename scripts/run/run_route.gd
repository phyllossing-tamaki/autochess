class_name RunRoute
extends RefCounted
## 路线与对手（纯逻辑，不依赖场景）：走格子、抽三选一、按强度生成对手。
## 数据：data/routes.json（每格的选项与强度）、data/encounters.json（对手队伍）。设计：docs/run_flow_design.md。

const TYPE_BATTLE := "battle"
const TYPE_BOSS := "boss"
const TYPE_SHOP := "shop"
const TYPES_READY: Array[String] = [TYPE_BATTLE, TYPE_BOSS, TYPE_SHOP]
## 占位，后续做：填进 slots 会被校验拦下，也不会被抽出来。
const TYPES_PLANNED: Array[String] = ["event", "rest", "forge"]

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


static func _mix(v: int) -> int:
	var z := v + 0x1E3779B97F4A7C15
	z = (z ^ (z >> 30)) * 0x3F58476D1CE4E5B9
	z = (z ^ (z >> 27)) * 0x14D049BB133111EB
	return z ^ (z >> 31)


# ---------------------------------------------------------------------------
# 抽选项
# ---------------------------------------------------------------------------

## 本格的选项：[{type, tier, encounter, power, reward_gold}]；队伍类别互不相同。
## last_theme：上一场打过的类别，尽量不连着出现。
static func options(run_seed: int, stage: int, cell: int, last_theme: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var row := cell_row(stage, cell)
	if row.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = options_seed(run_seed, stage, cell)
	var fresh: Array[Dictionary] = []
	var recent: Array[Dictionary] = []
	for enc: Dictionary in _shuffled(_pool(str(row.get("pool", ""))), rng):
		if last_theme != "" and str(enc.get("theme", "")) == last_theme:
			recent.append(enc)
		else:
			fresh.append(enc)
	var queue: Array[Dictionary] = fresh + recent
	var used: Dictionary = {}
	var row_power := float(row.get("power", 1.0))
	var row_win_gold := int(row.get("win_gold", 0))
	var elite_rng := RandomNumberGenerator.new()
	var elite_rng_ready := false
	for slot: Dictionary in row.get("slots", []):
		var type := str(slot.get("type", ""))
		if type == TYPE_SHOP:
			out.append({
				"type": TYPE_SHOP,
				"tier": TIER_NORMAL,
				"encounter": "",
				"power": float(slot.get("power", 1.0)),
				"reward_gold": Economy.GEAR_SHOP_GOLD,
			})
			continue
		if not TYPES_READY.has(type):
			push_error("[RunRoute] %s 的选项类型还没做：%s" % [row.get("id", ""), type])
			continue
		var tier := str(slot.get("tier", TIER_NORMAL))
		if type == TYPE_BATTLE and tier == TIER_NORMAL and slot.has("elite_pct"):
			if not elite_rng_ready:
				elite_rng.seed = _mix(options_seed(run_seed, stage, cell))
				elite_rng_ready = true
			var roll := elite_rng.randi_range(1, 100)
			var pct := float(slot.get("elite_pct", 0.0))
			if pct > 0.0 and float(roll) <= pct:
				tier = TIER_ELITE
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


static func reward_gold(tier: String) -> int:
	return Economy.HARD_WIN_GOLD if tier == TIER_HARD else 0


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

## 选项里的对手（side 1，已算星级和强度）；选路卡片和战场共用，保证看到的就是打到的。
static func build_foes(option: Dictionary) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	var enc := encounter(str(option.get("encounter", "")))
	var scale := float(option.get("power", 1.0)) * float(enc.get("adj", 1.0))
	var tier := str(option.get("tier", ""))
	var leader := int(enc.get("leader", -1)) if tier == TIER_HARD or tier == TIER_ELITE else -1
	var specs: Array = enc.get("units", [])
	var melee := 0
	var ranged := 0
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var id := str(spec.get("id", ""))
		var row: Dictionary = spec["stats"] if spec.has("stats") else RuleData.index("characters").get(id, {})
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
		u.max_hp = maxi(1, roundi(u.max_hp * Economy.star_hp_mult(u.star) * scale))
		u.hp = u.max_hp
		u.atk = roundi(u.atk * Economy.star_atk_mult(u.star) * scale)
		out.append(u)
	return out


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
	var themes_by_pool: Dictionary = {}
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
			if not spec.has("stats") and not characters.has(uid):
				errors.append("[encounters] %s 引用的单位 %s 不存在，也没有 stats" % [eid, uid])
		for u: BattleUnit in build_foes({"encounter": eid}):
			for dx in u.footprint:
				for dy in u.footprint:
					var c := Vector2i(u.x + dx, u.y + dy)
					if taken.has(c) or not Rect2i(FRONT_COL, 0, COLS - FRONT_COL, ROWS).has_point(c):
						errors.append("[encounters] %s 的 %s 站位重叠或越界：%s" % [eid, u.id, c])
					taken[c] = true
	var seen: Dictionary = {}
	var shop_cells_by_stage: Dictionary = {}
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
		var elite_count := 0
		var fixed_elites := 0
		var combat_count := 0
		for slot: Dictionary in slots:
			var type := str(slot.get("type", ""))
			var tier_name := str(slot.get("tier", ""))
			if TYPES_PLANNED.has(type):
				errors.append("[routes] %s 用了后续才做的类型：%s" % [rid, type])
			elif not TYPES_READY.has(type):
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
			elif type == TYPE_BATTLE or type == TYPE_BOSS:
				combat_count += 1
			if tier_name == TIER_ELITE:
				elite_count += 1
				fixed_elites += 1
				if key.y != ELITE_CELL:
					errors.append("[routes] %s 的固定精英只能在第 %d 格" % [rid, ELITE_CELL])
			if slot.has("elite_pct"):
				var raw_pct: Variant = slot.get("elite_pct")
				if type != TYPE_BATTLE or tier_name != TIER_NORMAL:
					errors.append("[routes] %s 的 elite_pct 只能写在普通战斗位" % rid)
				if typeof(raw_pct) != TYPE_INT and typeof(raw_pct) != TYPE_FLOAT:
					errors.append("[routes] %s 的 elite_pct 应为数值: %s" % [rid, str(raw_pct)])
				elif float(raw_pct) < 0.0 or float(raw_pct) > 100.0:
					errors.append("[routes] %s 的 elite_pct 应在 0~100" % rid)
				elif float(raw_pct) > 0.0:
					elite_count += 1
				if key.y < 3:
					errors.append("[routes] %s 的 elite_pct 第 3 格起才有" % rid)
		if shop_count > 1:
			errors.append("[routes] %s 每格最多 1 个商店" % rid)
		if shop_count > 0:
			if combat_count < 1:
				errors.append("[routes] %s 至少要 1 个战斗选项" % rid)
			if key.y < 3:
				errors.append("[routes] %s 的商店第 3 格起才有" % rid)
			shop_cells_by_stage[key.x] = int(shop_cells_by_stage.get(key.x, 0)) + 1
			if int(shop_cells_by_stage[key.x]) > 2:
				errors.append("[routes] 第 %d 段商店最多 2 格" % key.x)
		elif combat_count < 1:
			errors.append("[routes] %s 至少要 1 个战斗选项" % rid)
		if key.y == ELITE_CELL:
			if fixed_elites != ELITE_CELL_SLOTS or slots.size() != ELITE_CELL_SLOTS:
				errors.append("[routes] %s 必须正好是 %d 个精英" % [rid, ELITE_CELL_SLOTS])
		elif elite_count > 1:
			errors.append("[routes] %s 每格最多 1 个精英" % rid)
		var themes: Dictionary = themes_by_pool.get(str(row.get("pool", "")), {})
		if themes.size() < combat_count:
			errors.append("[routes] %s 的队伍类别不够 %d 种" % [rid, combat_count])
	return errors
