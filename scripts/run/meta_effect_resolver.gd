# -*- coding: utf-8 -*-
## 局外 / 元游戏效果运行时：金币、经验、商店、抽牌等，不碰 BattleUnit。
## 与战斗 EffectResolver 共享 effects 表、trigger 枚举、charges 语义。
class_name MetaEffectResolver
extends RefCounted

var _effects: Dictionary = {}
var _attached: Array = []


func _init(effect_rows: Array = []) -> void:
	set_effects(effect_rows)


func set_effects(rows: Array) -> void:
	_effects.clear()
	for row: Dictionary in rows:
		var id := str(row.get("id", ""))
		if id != "":
			_effects[id] = row


## ctx: {run: RunState}；返回每条 effect 的结果。
func apply(effect_id: String, source: String, ctx: Dictionary) -> Array:
	var results: Array = []
	var run: RunState = ctx.get("run", null)
	if run == null:
		return [{"ok": false, "reason": "missing run"}]
	for token: String in effect_id.split("|"):
		var id := token.strip_edges()
		if id == "":
			continue
		var row: Dictionary = _effects.get(id, {})
		if row.is_empty():
			results.append({"ok": false, "reason": "missing effect", "effect_id": id})
			continue
		results.append(_apply_row(row, source, run))
	return results


func _apply_row(row: Dictionary, _source: String, run: RunState) -> Dictionary:
	var id := str(row.get("id", ""))
	var stat := str(row.get("stat", "")).strip_edges()
	var op := str(row.get("op", "add"))
	var value := int(round(float(row.get("value", 0))))
	match stat:
		"gold":
			var before := run.gold
			run.gold = _apply_int(run.gold, op, value)
			return {"ok": true, "effect_id": id, "stat": "gold", "before": before, "after": run.gold}
		"xp":
			var before_exp := run.exp
			if op == "add":
				run.add_exp(value)
			elif op == "set":
				run.exp = maxi(0, value)
			elif op == "mul_pct":
				run.add_exp(int(round(float(run.exp) * value / 100.0)))
			return {"ok": true, "effect_id": id, "stat": "xp", "before": before_exp, "after": run.exp}
		_:
			var params := str(row.get("params", "")).strip_edges()
			if params != "":
				return {"ok": false, "effect_id": id, "reason": "params handler not implemented", "params": params}
			return {"ok": false, "effect_id": id, "reason": "unsupported meta stat", "stat": stat}


func _apply_int(base: int, op: String, value: int) -> int:
	match op:
		"add": return base + value
		"mul_flat": return int(round(float(base) * float(value)))
		"mul_pct": return int(round(float(base) * (1.0 + float(value) / 100.0)))
		"set": return value
	return base


## 挂一个按 trigger 触发的元游戏效果；charges=-1 无限。
func attach(effect_id: String, source: String, ctx: Dictionary, charges: int = -1) -> void:
	for token: String in effect_id.split("|"):
		var id := token.strip_edges()
		if id == "":
			continue
		var row: Dictionary = _effects.get(id, {})
		if row.is_empty():
			continue
		_attached.append({
			"effect_id": id,
			"source": source,
			"ctx": ctx.duplicate(true),
			"trigger": str(row.get("trigger", "passive")),
			"charges": charges,
		})


## fire("on_round_start" / "on_shop_refresh" / "on_buy" …)
func fire(event: String, ctx: Dictionary) -> Array:
	var results: Array = []
	for i in range(_attached.size() - 1, -1, -1):
		var a: Dictionary = _attached[i]
		if str(a["trigger"]) != event:
			continue
		if int(a["charges"]) == 0:
			_attached.remove_at(i)
			continue
		var merged: Dictionary = (a["ctx"] as Dictionary).duplicate(true)
		if ctx.has("run"):
			merged["run"] = ctx["run"]
		results.append_array(apply(str(a["effect_id"]), str(a["source"]), merged))
		if int(a["charges"]) > 0:
			a["charges"] = int(a["charges"]) - 1
			if int(a["charges"]) <= 0:
				_attached.remove_at(i)
	return results


func remove_source(source: String) -> void:
	for i in range(_attached.size() - 1, -1, -1):
		if _attached[i]["source"] == source:
			_attached.remove_at(i)


func clear() -> void:
	_attached.clear()
