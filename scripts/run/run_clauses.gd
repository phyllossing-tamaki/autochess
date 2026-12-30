# -*- coding: utf-8 -*-
## 条款（纯静态，不存状态）：什么时候签、3 选 1 怎么抽、开战时打开哪些规则。
## 数据：data/clauses.json（本地表，不走飞书）。设计：docs/event_relic_clause_design.md 第 8 节。
class_name RunClauses
extends RefCounted

const KIND_GOLD := "gold"
const KIND_BATTLE := "battle"
## key -> 必须有的 params。
const KEY_PARAMS := {
	"deductible": ["amount"],
	"life": ["per", "cap"],
	"joint": ["targets"],
	"group": ["step_pct", "max_pct"],
	"bounty": ["line_pct", "per", "cap"],
	"surcharge": ["step", "cap"],
	"swift": ["slow_sec", "slow_gold", "fast_sec", "fast_gold"],
	"property": ["pct", "cap"],
}
## 打完整局的第几回合后签条款。
const SIGN_ROUNDS: Array[int] = [6, 12, 24]
const TICKS_PER_SECOND := 10


static func row(id: String) -> Dictionary:
	return RuleData.index("clauses").get(id, {})


## 打完这一格要不要签条款；后面没有下一格就不签（签了也用不上）。
static func signs_after(stage: int, cell: int) -> bool:
	if RunRoute.next_cell(stage, cell) == Vector2i.ZERO:
		return false
	var round_no := cell
	for s in range(1, stage):
		round_no += RunRoute.cell_count(s)
	return SIGN_ROUNDS.has(round_no)


## 3 选 1：第 1 张优先对得上已激活羁绊；用不上的和签过的不出。
static func pick_three(units: Array, owned: Array, relics: Array, rng: RandomNumberGenerator) -> Array[String]:
	var counts := SynergyCalculator.count_traits(units, RuleData.table("characters"), relics)
	var active: Dictionary = {}
	for s: Dictionary in SynergyCalculator.active(
			units, RuleData.table("synergies"), RuleData.table("characters"), relics):
		active[str(s.get("name_zh", ""))] = true
	var pool: Array[String] = []
	var matched: Array[String] = []
	for clause: Dictionary in RuleData.table("clauses"):
		var id := str(clause.get("id", ""))
		if owned.has(id) or not _meets(clause, counts):
			continue
		pool.append(id)
		if (clause.get("fits", []) as Array).any(func(f: Variant) -> bool: return active.has(str(f))):
			matched.append(id)
	return RunRelics.draw_three(pool, matched, rng)


static func _meets(clause: Dictionary, counts: Dictionary) -> bool:
	var need: Dictionary = clause.get("need", {})
	for k: Variant in need:
		if trait_count(counts, str(k)) < int(need[k]):
			return false
	var need_any: Dictionary = clause.get("need_any", {})
	if need_any.is_empty():
		return true
	for k: Variant in need_any:
		if trait_count(counts, str(k)) >= int(need_any[k]):
			return true
	return false


## count_traits 的结果里，某个种族或职业有几名。
static func trait_count(counts: Dictionary, trait_name: String) -> int:
	for key: String in ["race", "class"]:
		var bucket: Dictionary = counts.get(key, {})
		if bucket.has(trait_name):
			return int((bucket[trait_name] as Dictionary).get("count", 0))
	return 0


## 按已签的条款打开规则；必须在 sim.start_battle() 之前调。条款只对我方生效。
static func apply(rules: Array, clause_ids: Array) -> void:
	for raw_id: Variant in clause_ids:
		var clause := row(str(raw_id))
		if clause.is_empty():
			continue
		var p: Dictionary = clause.get("params", {})
		for r: BattleRule in rules:
			_apply_one(str(clause.get("key", "")), p, r)


static func _apply_one(key: String, p: Dictionary, r: BattleRule) -> void:
	match key:
		"deductible":
			if r is OathRules:
				var oath := r as OathRules
				oath.deductible_enabled = true
				oath.deductible_amount = int(p["amount"])
		"life":
			if r is ClauseRules:
				var life := r as ClauseRules
				life.life_enabled = true
				life.life_per = int(p["per"])
				life.life_cap = int(p["cap"])
		"joint":
			if r is CurseRules:
				(r as CurseRules).joint_targets = int(p["targets"])
		"group":
			if r is OrcRules:
				var orc := r as OrcRules
				orc.group_insurance_enabled = true
				orc.group_insurance_step_pct = float(p["step_pct"]) / 100.0
				orc.group_insurance_max_pct = float(p["max_pct"]) / 100.0
		"bounty":
			if r is HuntRules:
				var hunt := r as HuntRules
				hunt.bounty_enabled = true
				hunt.bounty_execute_line = float(p["line_pct"]) / 100.0
				hunt.bounty_per_execute = int(p["per"])
				hunt.bounty_cap = int(p["cap"])
		"surcharge":
			if r is ArcaneRules:
				var arcane := r as ArcaneRules
				arcane.surcharge_enabled = true
				arcane.surcharge_step = int(p["step"])
				arcane.surcharge_cap = int(p["cap"])
		"swift":
			if r is ArrowRules:
				var arrow := r as ArrowRules
				arrow.swift_enabled = true
				arrow.swift_slow_ticks = int(p["slow_sec"]) * TICKS_PER_SECOND
				arrow.swift_slow_gold = int(p["slow_gold"])
				arrow.swift_fast_ticks = int(p["fast_sec"]) * TICKS_PER_SECOND
				arrow.swift_fast_gold = int(p["fast_gold"])
		"property":
			if r is RuneRules:
				var rune := r as RuneRules
				rune.property_insurance_enabled = true
				rune.property_insurance_pct = float(p["pct"]) / 100.0
				rune.property_insurance_cap = int(p["cap"])


# ---------------------------------------------------------------------------
# 数据校验（validate_data.gd 与单测共用）
# ---------------------------------------------------------------------------

static func check_data(clauses: Array, synergies: Array) -> Array[String]:
	var errors: Array[String] = []
	var traits: Dictionary = {}
	for s: Dictionary in synergies:
		traits[str(s.get("name_zh", ""))] = true
	var keys: Dictionary = {}
	for clause: Dictionary in clauses:
		var id := str(clause.get("id", ""))
		var key := str(clause.get("key", ""))
		if not KEY_PARAMS.has(key):
			errors.append("[clauses] %s 的 key 不认识：%s" % [id, key])
			continue
		if keys.has(key):
			errors.append("[clauses] %s 的 key 重复：%s" % [id, key])
		keys[key] = true
		if not str(clause.get("kind", "")) in [KIND_GOLD, KIND_BATTLE]:
			errors.append("[clauses] %s 的 kind 只能是 gold / battle" % id)
		var raw_params: Variant = clause.get("params", {})
		var params: Dictionary = raw_params if raw_params is Dictionary else {}
		for name: String in KEY_PARAMS[key]:
			var v: Variant = params.get(name, null)
			if (typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT) or float(v) <= 0.0 or float(v) != floorf(float(v)):
				errors.append("[clauses] %s 的 params.%s 应为正整数" % [id, name])
			elif not str(clause.get("effect_zh", "")).contains(str(int(v))):
				errors.append("[clauses] %s 的说明里没写 params.%s 的数值 %d" % [id, name, int(v)])
		var fits: Variant = clause.get("fits", [])
		if not (fits is Array) or (fits as Array).is_empty():
			errors.append("[clauses] %s 的 fits 不能为空" % id)
		else:
			for f: Variant in (fits as Array):
				if not traits.has(str(f)):
					errors.append("[clauses] %s 的 fits 不是羁绊名：%s" % [id, f])
		for field: String in ["need", "need_any"]:
			var raw_need: Variant = clause.get(field, {})
			if not (raw_need is Dictionary):
				errors.append("[clauses] %s 的 %s 应为对象" % [id, field])
				continue
			for k: Variant in (raw_need as Dictionary):
				if not traits.has(str(k)) or int((raw_need as Dictionary)[k]) < 1:
					errors.append("[clauses] %s 的 %s 写法不对：%s" % [id, field, k])
	for key: String in KEY_PARAMS:
		if not keys.has(key):
			errors.append("[clauses] 缺少条款：%s" % key)
	return errors
