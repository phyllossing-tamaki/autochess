# -*- coding: utf-8 -*-
## 事件（纯静态，不存状态）：选项怎么读、哪些能开放、进格时抽哪一个。
## 数据：data/events.json 的 choices / fits。设计：docs/event_relic_clause_design.md 第 5、6 节。
class_name RunEvents
extends RefCounted

## 有多大机会从和已激活羁绊有关的事件里抽。
const RELATED_PCT := 75
const CHOICES_MAX := 3
const CHOICE_KEYS: Array[String] = [
	"title", "text", "leave", "todo", "cost_gold", "cost_insurance",
	"gain_equips", "gain_relic", "gain_units", "gain_star", "gain_gold",
]
const GAIN_KEYS: Array[String] = ["gain_equips", "gain_relic", "gain_units", "gain_gold"]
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


## 进这一格时抽 1 个事件，不出 seen 里的；都出过了返回空串。
## 只看本局种子、位置和上一回合结束时的阵容，和商店刷新用的随机数无关。
static func draw(run_seed: int, stage: int, cell: int, units: Array, relics: Array, seen: Array) -> String:
	var pool: Array[String] = ready_ids().filter(func(id: String) -> bool: return not seen.has(id))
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
			if not choice.has("cost_gold") and not choice.has("cost_insurance") and not choice.has("gain_units"):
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
	var limits := {"cost_gold": 999, "cost_insurance": Economy.START_INSURANCE, "gain_gold": 999, "gain_star": 3}
	for key: String in limits:
		if not choice.has(key):
			continue
		var v: Variant = choice[key]
		if (typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT) or float(v) != floorf(float(v)) \
				or float(v) < 1.0 or float(v) > float(limits[key]):
			errors.append("%s.%s 应为 1~%d 的整数: %s" % [at, key, limits[key], str(v)])
		elif not text.contains(str(int(v))):
			errors.append("%s 的 text 没写 %s 的数值 %d" % [at, key, int(v)])
	if choice.has("gain_star") and not choice.has("gain_units"):
		errors.append("%s 有 gain_star 但没有 gain_units" % at)
	for key: String in {"gain_equips": "equipment", "gain_units": "characters"}:
		if not choice.has(key):
			continue
		var ids: Variant = choice[key]
		if not (ids is Array) or (ids as Array).is_empty() or (ids as Array).size() > CHOICES_MAX:
			errors.append("%s.%s 应为 1~%d 个 id 的数组" % [at, key, CHOICES_MAX])
			continue
		for raw_id: Variant in (ids as Array):
			errors.append_array(_check_gain(at, key, str(raw_id),
				tables["equipment" if key == "gain_equips" else "characters"], text))
	if choice.has("gain_relic"):
		errors.append_array(_check_gain(at, "gain_relic", str(choice["gain_relic"]), tables["relics"], text))
	if choice.has("todo"):
		var todo := str(choice["todo"])
		if todo == "" or not Array(todo.split("")).all(func(c: String) -> bool: return TODO_CODES.contains(c)):
			errors.append("%s.todo 只能写 %s 里的字母: %s" % [at, TODO_CODES, todo])
	elif not GAIN_KEYS.any(func(k: String) -> bool: return choice.has(k)):
		errors.append("%s 没有实际效果" % at)
	return errors


static func _check_gain(at: String, key: String, id: String, index: Dictionary, text: String) -> Array[String]:
	var name := str((index.get(id, {}) as Dictionary).get("name_zh", "")).strip_edges()
	if name == "":
		return ["%s.%s 引用的 %s 不存在" % [at, key, id]]
	if not text.contains(name):
		return ["%s 的 text 没写到 %s（%s）" % [at, name, key]]
	return []
