# -*- coding: utf-8 -*-
## 事件（纯静态，不存状态）：选项怎么读、哪些能开放、进格时抽哪一个。
## 数据：data/events.json 的 choices / fits。设计：docs/event_relic_clause_design.md 第 5、6 节。
class_name RunEvents
extends RefCounted

## 有多大机会从和已激活羁绊有关的事件里抽。
const RELATED_PCT := 75
const CHOICES_MAX := 3
const CHOICE_KEYS: Array[String] = [
	"title", "text", "leave", "todo", "cost_gold", "cost_insurance", "cost_unit", "cost_gear",
	"gain_equips", "gain_relic", "gain_units", "gain_star", "gain_gold", "gain_race", "gain_max_cost", "gain_pick",
	"unit_hp_cut", "unit_silence", "unit_perm_hp", "unit_star_up", "remake", "sign_ledger",
	"foe_atk", "foe_hp", "team_hp_cut", "fewer_units", "bet", "bet_sec",
]
const GAIN_KEYS: Array[String] = [
	"gain_equips", "gain_relic", "gain_units", "gain_gold", "gain_race",
	"unit_perm_hp", "unit_star_up", "remake", "sign_ledger",
]
## 要先指定 1 名角色 / 背包里 1 件装备的字段。
const UNIT_KEYS: Array[String] = ["cost_unit", "unit_hp_cut", "unit_silence", "unit_perm_hp", "unit_star_up"]
const GEAR_KEYS: Array[String] = ["cost_gear", "remake"]
## 记进 RunState.next_fight 的整队改动，同一项加在一起。
const NEXT_KEYS: Array[String] = ["foe_atk", "foe_hp", "team_hp_cut", "fewer_units"]
## 赌约：几秒内赢 / 打赢 / 首领活到最后。
const BET_SWIFT := "swift"
const BET_WIN := "win"
const BET_LEADER := "leader"
const BETS: Array[String] = [BET_SWIFT, BET_WIN, BET_LEADER]
const REMAKE_UPGRADE := "upgrade"
const REMAKE_SWAP := "swap"
## 能献出去的角色：这个价钱以上，或者 2 星以上。
const SACRIFICE_MIN_COST := 20
## 同一名角色身上的开战生命代价最多叠到这么多。
const HP_CUT_MAX := 90
## 这些字段在 text 里必须写成这个样子。
const TEXT_FORMS := {
	"foe_atk": "敌人攻击 +%d%%", "foe_hp": "敌人生命 +%d%%", "team_hp_cut": "全队开战生命 -%d%%",
	"unit_hp_cut": "开战生命 -%d%%", "unit_perm_hp": "永久生命 +%d", "unit_star_up": "%d 金以下的 1 星角色升 2 星",
	"fewer_units": "少上 %d 人", "bet_sec": "%d 秒内赢", "gain_max_cost": "%d 金以下的",
}
const TEXT_WORDS := {
	"cost_unit": "失去 1 名角色", "cost_gear": "1 件基础装备", "unit_silence": "不能放技能", "sign_ledger": "签下积分簿",
}
## 还没做的机制编号，见设计稿 6.3；带 todo 的选项没做好，整个事件不出现。
const TODO_CODES := "ABCDE"


static func row(id: String) -> Dictionary:
	return RuleData.index("events").get(id, {})


## choices 是写在字符串里的 JSON（飞书表格的一格）；写错时返回空。
static func _parse(event: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw := str(event.get("choices", "")).strip_edges()
	if raw == "":
		return out
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Array:
		for item: Variant in (parsed as Array):
			if item is Dictionary:
				out.append(item)
	return out


## 能选的选项，不含“离开”。
static func choices(id: String) -> Array[Dictionary]:
	return _parse(row(id)).filter(func(c: Dictionary) -> bool: return not bool(c.get("leave", false)))


static func can_leave(id: String) -> bool:
	return _parse(row(id)).any(func(c: Dictionary) -> bool: return bool(c.get("leave", false)))


## 每个选项都做好了才开放。
static func is_ready(event: Dictionary) -> bool:
	var list := _parse(event)
	return not list.is_empty() and list.all(func(c: Dictionary) -> bool: return not c.has("todo"))


static func ready_ids() -> Array[String]:
	var out: Array[String] = []
	for event: Dictionary in RuleData.table("events"):
		if is_ready(event):
			out.append(str(event.get("id", "")))
	return out


## 相关羁绊；空 = 谁都能用。
static func fits(id: String) -> Array:
	return Array(str(row(id).get("fits", "")).split("|", false))


## 只在某几格出现的事件写 cells（如 "2-5"）；没写就哪一格都行。
static func fits_cell(id: String, cell: int) -> bool:
	var span := str(row(id).get("cells", "")).split("-", false)
	return span.size() != 2 or (cell >= span[0].to_int() and cell <= span[1].to_int())


## 进这一格时抽 1 个事件，不出 seen 里的；都出过了返回空串。
## 只看本局种子、位置和上一回合结束时的阵容，和商店刷新用的随机数无关。
static func draw(run_seed: int, stage: int, cell: int, units: Array, relics: Array, seen: Array) -> String:
	var pool: Array[String] = ready_ids().filter(func(id: String) -> bool: return not seen.has(id) and fits_cell(id, cell))
	if pool.is_empty():
		return ""
	var active: Dictionary = {}
	for s: Dictionary in SynergyCalculator.active(
			units, RuleData.table("synergies"), RuleData.table("characters"), relics):
		active[str(s.get("name_zh", ""))] = true
	var related := pool.filter(func(id: String) -> bool:
		return fits(id).any(func(f: Variant) -> bool: return active.has(str(f))))
	var rng := RandomNumberGenerator.new()
	rng.seed = RunRoute.event_seed(run_seed, stage, cell)
	var from: Array = related if rng.randi_range(1, 100) <= RELATED_PCT and not related.is_empty() else pool
	return str(from[rng.randi_range(0, from.size() - 1)])


# ---------------------------------------------------------------------------
# 要指定对象的选项
# ---------------------------------------------------------------------------

static func needs_unit(choice: Dictionary) -> bool:
	return UNIT_KEYS.any(func(k: String) -> bool: return choice.has(k))


static func needs_gear(choice: Dictionary) -> bool:
	return GEAR_KEYS.any(func(k: String) -> bool: return choice.has(k))


## 代价落在下一场的，只能选场上的角色，免得拿不上场的人顶包。
static func only_on_board(choice: Dictionary) -> bool:
	return choice.has("unit_hp_cut") or choice.has("unit_silence")


## 要哪一档的装备。
static func gear_tier(choice: Dictionary) -> String:
	return "quality" if str(choice.get("remake", "")) == REMAKE_SWAP else "basic"


## 这名角色能不能选；空串 = 能。
static func unit_reason(choice: Dictionary, u: BattleUnit, on_board: bool) -> String:
	var char_row: Dictionary = RuleData.index("characters").get(u.id, {})
	var cost := int(char_row.get("cost", 0))
	if choice.has("cost_unit") and cost < SACRIFICE_MIN_COST and u.star < 2:
		return "要 %d 金以上或 2 星以上的角色" % SACRIFICE_MIN_COST
	if choice.has("unit_star_up") and (cost > int(choice["unit_star_up"]) or u.star != 1):
		return "要 %d 金以下的 1 星角色" % int(choice["unit_star_up"])
	if only_on_board(choice) and not on_board:
		return "只能选场上的角色"
	if choice.has("unit_silence"):
		if u.skill_id == "" or u.max_mana <= 0:
			return "他没有要攒法力的主动技能"
		if u.next_silence:
			return "他下一场已经不能放技能了"
	if u.next_hp_cut > 0 and u.next_hp_cut + int(choice.get("unit_hp_cut", 0)) > HP_CUT_MAX:
		return "他下一场开战生命已经 -%d%%，扛不住更多了" % u.next_hp_cut
	return ""


## 能招的角色；gain_race 是从这个种族里抽 3 名，同一格每次都一样。
static func unit_ids(choice: Dictionary, run_seed: int, stage: int, cell: int) -> Array[String]:
	var out: Array[String] = []
	if not choice.has("gain_race"):
		for id: Variant in choice.get("gain_units", []):
			out.append(str(id))
		return out
	var pool := race_pool(choice)
	var rng := RandomNumberGenerator.new()
	rng.seed = RunRoute.event_seed(run_seed, stage, cell) + 1
	while out.size() < CHOICES_MAX and not pool.is_empty():
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


static func race_pool(choice: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for char_row: Dictionary in RuleData.table("characters"):
		if str(char_row.get("race", "")) == str(choice.get("gain_race", "")) \
				and int(char_row.get("cost", 0)) <= int(choice.get("gain_max_cost", 0)):
			out.append(str(char_row.get("id", "")))
	return out


# ---------------------------------------------------------------------------
# 下一场
# ---------------------------------------------------------------------------

## 首领：场上装备最多的我方角色；一样多时先看星级，再看价钱，再看谁排在前面。
static func leader(units: Array) -> BattleUnit:
	var best: BattleUnit = null
	var best_score: Array = []
	for u: BattleUnit in units:
		if u == null or u.side != 0 or u.summoned or u.is_token:
			continue
		var score := [u.equips.size(), u.star, int((RuleData.index("characters").get(u.id, {}) as Dictionary).get("cost", 0))]
		if best == null or score > best_score:
			best = u
			best_score = score
	return best


static func bet_won(bet: Dictionary, win: bool, ticks: int, leader_alive: bool) -> bool:
	match str(bet.get("kind", "")):
		BET_SWIFT:
			return win and ticks <= int(bet.get("sec", 0)) * RunClauses.TICKS_PER_SECOND
		BET_WIN:
			return win
		BET_LEADER:
			return leader_alive
	return false


## next_fight 逐条写成一句话。
static func next_lines(next_fight: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in NEXT_KEYS:
		if int(next_fight.get(key, 0)) > 0:
			out.append(str(TEXT_FORMS[key]) % int(next_fight[key]))
	for bet: Dictionary in next_fight.get("bets", []):
		out.append("%s，%s" % [bet_goal(bet), bet_prize(bet)])
	return out


static func bet_goal(bet: Dictionary) -> String:
	match str(bet.get("kind", "")):
		BET_SWIFT:
			return str(TEXT_FORMS["bet_sec"]) % int(bet.get("sec", 0))
		BET_LEADER:
			return "装备最多的角色活到最后"
	return "打赢"


static func bet_prize(bet: Dictionary) -> String:
	var names := func(ids: Array) -> String:
		return "、".join(PackedStringArray(ids.map(func(id: Variant) -> String:
			return str((RuleData.index("equipment").get(id, {}) as Dictionary).get("name_zh", id)))))
	var text := "得" + str(names.call(bet.get("equips", [])))
	if not (bet.get("pick", []) as Array).is_empty():
		text += "，再从%s里选 1 件" % names.call(bet["pick"])
	return text


## 这名角色下次上场要付的代价；没有就是空串。
static func unit_cost_text(u: BattleUnit) -> String:
	var parts := PackedStringArray()
	if u.next_hp_cut > 0:
		parts.append(str(TEXT_FORMS["unit_hp_cut"]) % u.next_hp_cut)
	if u.next_silence:
		parts.append(str(TEXT_WORDS["unit_silence"]))
	return "，".join(parts)


## 存档里的 next_fight 写得对不对。
static func next_fight_ok(raw: Variant) -> bool:
	if not (raw is Dictionary):
		return false
	var equipment: Dictionary = RuleData.index("equipment")
	for key: Variant in (raw as Dictionary):
		var v: Variant = raw[key]
		if NEXT_KEYS.has(str(key)):
			if typeof(v) != TYPE_INT or int(v) < 0:
				return false
		elif str(key) != "bets" or not (v is Array):
			return false
		else:
			for bet: Variant in (v as Array):
				if not (bet is Dictionary) or not BETS.has(str(bet.get("kind", ""))) or row(str(bet.get("event", ""))).is_empty() \
						or typeof(bet.get("sec", 0)) != TYPE_INT:
					return false
				for field: String in ["equips", "pick"]:
					var ids: Variant = bet.get(field)
					if not (ids is Array) or not (ids as Array).all(func(id: Variant) -> bool: return equipment.has(id)):
						return false
	return true


# ---------------------------------------------------------------------------
# 数据校验（validate_data.gd 与单测共用）
# ---------------------------------------------------------------------------

static func check_data(events: Array, tables: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var traits: Dictionary = {}
	for s: Dictionary in tables["synergies"].values():
		traits[str(s.get("name_zh", ""))] = true
	for event: Dictionary in events:
		var id := str(event.get("id", ""))
		for f: String in str(event.get("fits", "")).split("|", false):
			if not traits.has(f):
				errors.append("[events] %s 的 fits 不是羁绊名：%s" % [id, f])
		var span := str(event.get("cells", ""))
		if span != "":
			var ends := span.split("-")
			if ends.size() != 2 or not ends[0].is_valid_int() or not ends[1].is_valid_int() \
					or ends[0].to_int() < 1 or ends[0].to_int() > ends[1].to_int():
				errors.append("[events] %s 的 cells 应写成“2-5”：%s" % [id, span])
		var raw := str(event.get("choices", "")).strip_edges()
		if raw == "":
			continue
		var parsed: Variant = JSON.parse_string(raw)
		if not (parsed is Array):
			errors.append("[events] %s choices 不是 JSON 数组" % id)
			continue
		var picks := 0
		var way_out := false
		for i in (parsed as Array).size():
			var item: Variant = parsed[i]
			var at := "[events] %s choices[%d]" % [id, i]
			if not (item is Dictionary):
				errors.append("%s 不是对象" % at)
				continue
			var choice: Dictionary = item
			for key: Variant in choice:
				if not CHOICE_KEYS.has(str(key)):
					errors.append("%s 未知字段 %s" % [at, key])
			if str(choice.get("title", "")).strip_edges() == "":
				errors.append("%s 缺 title" % at)
			if bool(choice.get("leave", false)):
				way_out = true
				if choice.size() != 2:
					errors.append("%s 是离开，不能再写花费或奖励" % at)
				continue
			picks += 1
			errors.append_array(_check_choice(at, choice, tables))
			if not ["cost_gold", "cost_insurance", "gain_units", "gain_race"].any(func(k: String) -> bool: return choice.has(k)) \
					and not needs_unit(choice) and not needs_gear(choice):
				way_out = true
		if picks < 1 or picks > CHOICES_MAX:
			errors.append("[events] %s 除离开外需要 1~%d 个选项（当前 %d）" % [id, CHOICES_MAX, picks])
		if not way_out:
			errors.append("[events] %s 没有离开，也没有不花东西的选项，会卡住" % id)
		if is_ready(event) and str(event.get("effect_zh", "")).strip_edges() == "":
			errors.append("[events] %s 已开放但 effect_zh（选路卡上的一句话）是空的" % id)
	return errors


## 每个选项都要真的给东西，或用 todo 标明缺哪种机制；文字里要写到花费和奖励。
static func _check_choice(at: String, choice: Dictionary, tables: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var text := str(choice.get("text", ""))
	if text.strip_edges() == "":
		errors.append("%s 缺 text" % at)
	var limits := {"cost_gold": 999, "cost_insurance": Economy.START_INSURANCE, "gain_gold": 999, "gain_star": 3,
		"foe_atk": 100, "foe_hp": 100, "team_hp_cut": HP_CUT_MAX, "unit_hp_cut": HP_CUT_MAX, "unit_perm_hp": 999,
		"unit_star_up": 999, "fewer_units": 3, "bet_sec": 30, "gain_max_cost": 999}
	for key: String in limits:
		if not choice.has(key):
			continue
		var v: Variant = choice[key]
		if (typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT) or float(v) != floorf(float(v)) \
				or float(v) < 1.0 or float(v) > float(limits[key]):
			errors.append("%s.%s 应为 1~%d 的整数: %s" % [at, key, limits[key], str(v)])
		elif not text.contains(str(int(v))):
			errors.append("%s 的 text 没写 %s 的数值 %d" % [at, key, int(v)])
		elif TEXT_FORMS.has(key) and not text.contains(str(TEXT_FORMS[key]) % int(v)):
			errors.append("%s 的 text 应写成“%s”" % [at, str(TEXT_FORMS[key]) % int(v)])
	for key: String in TEXT_WORDS:
		if choice.has(key) and (not (choice[key] is bool) or not bool(choice[key])):
			errors.append("%s.%s 只能写 true" % [at, key])
		elif choice.has(key) and not text.contains(str(TEXT_WORDS[key])):
			errors.append("%s 的 text 没写“%s”" % [at, TEXT_WORDS[key]])
	errors.append_array(_check_combos(at, choice, text, tables))
	if choice.has("gain_star") and not choice.has("gain_units"):
		errors.append("%s 有 gain_star 但没有 gain_units" % at)
	for key: String in {"gain_equips": "equipment", "gain_pick": "equipment", "gain_units": "characters"}:
		if not choice.has(key):
			continue
		var ids: Variant = choice[key]
		if not (ids is Array) or (ids as Array).is_empty() or (ids as Array).size() > CHOICES_MAX:
			errors.append("%s.%s 应为 1~%d 个 id 的数组" % [at, key, CHOICES_MAX])
			continue
		for raw_id: Variant in (ids as Array):
			errors.append_array(_check_gain(at, key, str(raw_id),
				tables["characters" if key == "gain_units" else "equipment"], text))
	if choice.has("gain_relic"):
		errors.append_array(_check_gain(at, "gain_relic", str(choice["gain_relic"]), tables["relics"], text))
	if choice.has("todo"):
		var todo := str(choice["todo"])
		if todo == "" or not Array(todo.split("")).all(func(c: String) -> bool: return TODO_CODES.contains(c)):
			errors.append("%s.todo 只能写 %s 里的字母: %s" % [at, TODO_CODES, todo])
	elif not GAIN_KEYS.any(func(k: String) -> bool: return choice.has(k)):
		errors.append("%s 没有实际效果" % at)
	return errors


## 几个字段要一起写才有意义。
static func _check_combos(at: String, choice: Dictionary, text: String, tables: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if needs_unit(choice) and needs_gear(choice):
		errors.append("%s 不能又选角色又选装备" % at)
	if choice.has("cost_unit") and UNIT_KEYS.any(func(k: String) -> bool: return k != "cost_unit" and choice.has(k)):
		errors.append("%s 献出去的角色不能再有别的改动" % at)
	if choice.has("remake") and (not str(choice["remake"]) in [REMAKE_UPGRADE, REMAKE_SWAP] or choice.has("cost_gear")):
		errors.append("%s.remake 只能是 upgrade / swap，且不能和 cost_gear 一起写" % at)
	if choice.has("bet"):
		if not BETS.has(str(choice["bet"])):
			errors.append("%s.bet 只能是 %s" % [at, " / ".join(PackedStringArray(BETS))])
		if not choice.has("gain_equips"):
			errors.append("%s 有 bet 但没写 gain_equips" % at)
		for key: String in GAIN_KEYS:
			if key != "gain_equips" and choice.has(key):
				errors.append("%s 的赌约只支持给装备，不能写 %s" % [at, key])
	elif choice.has("gain_pick"):
		errors.append("%s 有 gain_pick 但没有 bet" % at)
	if choice.has("bet_sec") != (str(choice.get("bet", "")) == BET_SWIFT):
		errors.append("%s 的 bet_sec 和 bet = swift 要一起写" % at)
	if choice.has("gain_race") != choice.has("gain_max_cost") or (choice.has("gain_race") and choice.has("gain_units")):
		errors.append("%s 的 gain_race 要和 gain_max_cost 一起写，且不能再写 gain_units" % at)
	elif choice.has("gain_race"):
		var fit: Array = tables["characters"].values().filter(func(c: Dictionary) -> bool:
			return str(c.get("race", "")) == str(choice["gain_race"]) and int(c.get("cost", 0)) <= int(choice["gain_max_cost"]))
		if fit.size() < CHOICES_MAX:
			errors.append("%s 的 gain_race 不够 %d 名可选" % [at, CHOICES_MAX])
		if not text.contains(str(choice["gain_race"])):
			errors.append("%s 的 text 没写到 %s" % [at, choice["gain_race"]])
	return errors


static func _check_gain(at: String, key: String, id: String, index: Dictionary, text: String) -> Array[String]:
	var name := str((index.get(id, {}) as Dictionary).get("name_zh", "")).strip_edges()
	if name == "":
		return ["%s.%s 引用的 %s 不存在" % [at, key, id]]
	if not text.contains(name):
		return ["%s 的 text 没写到 %s（%s）" % [at, name, key]]
	return []
