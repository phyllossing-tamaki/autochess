extends SceneTree
## 数据校验器 / linter（headless）：
##   godot --headless --path . -s res://scripts/dev/validate_data.gd
##
## 检查项：id 存在且唯一、id 前缀、必填字段、枚举合法性、跨表引用、数值范围。
## 无问题退出码 0，有问题退出码 1。

const SCHEMA := {
	"effects": {
		"prefix": "EFF_",
		"required": ["id", "name_zh", "kind", "target", "trigger"],
		"enums": {
			"kind": "effect_kind", "target": "effect_target", "trigger": "effect_trigger",
			"stat": "stat", "op": "op", "stack_mode": "stack_mode", "duration_unit": "duration_unit",
		},
		"ranges": {"value": [-99999, 99999], "duration": [-1, 9999], "max_stack": [0, 999]},
	},
	"equipment": {
		"prefix": "EQP_",
		"required": ["id", "name_zh", "rarity", "cost"],
		"refs": {"effect_id": "effects", "forge_from": "equipment"},
		"enums": {"rarity": "equip_rarity"},
		"ranges": {
			"cost": [0, 99999], "charges": [-1, 9999],
			"stat_atk_speed_pct": [-999, 999], "stat_skill_amp_pct": [-999, 999],
		},
		"deprecated": ["stat_ap", "stat_mana_regen", "mod_amp_pct"],
	},
	"items": {
		"prefix": "ITM_",
		"required": ["id", "name_zh", "effect_id"],
		"refs": {"effect_id": "effects"},
		"enums": {"target": "item_target", "use_phase": "use_phase"},
		"ranges": {"cost": [0, 999]},
	},
	"relics": {
		"prefix": "REL_",
		"required": ["id", "name_zh", "effect_id"],
		"refs": {"effect_id": "effects"},
		"enums": {"rarity": "rarity", "trigger": "effect_trigger"},
		"ranges": {"charges": [-1, 9999]},
	},
	"synergies": {
		"prefix": "SYN_",
		"required": ["id", "name_zh", "category"],
		"enums": {"category": "category"},
		"refs": {
			"tier1_effect_id": "effects", "tier2_effect_id": "effects", "tier3_effect_id": "effects",
			"tier4_effect_id": "effects", "tier5_effect_id": "effects",
		},
		"ranges": {
			"tier1_count": [0, 99], "tier2_count": [0, 99], "tier3_count": [0, 99],
			"tier4_count": [0, 99], "tier5_count": [0, 99],
		},
	},
	"skills": {
		"prefix": "SKL_",
		"required": ["id", "name_zh", "type", "effect_id"],
		"refs": {"effect_id": "effects"},
		"enums": {"type": "skill_type"},
		"ranges": {"max_mana": [0, 9999], "cast_time": [0, 999]},
		"deprecated": ["param1", "param2", "scaling"],
	},
	"blessings": {
		"prefix": "CB_",
		"required": ["id", "name_zh", "effect_id"],
		"refs": {"effect_id": "effects"},
		"enums": {"rarity": "rarity", "trigger": "effect_trigger"},
	},
	"occupations": {
		"prefix": "OCC_",
		"required": ["id", "name_zh", "difficulty", "effect_id"],
		"refs": {"effect_id": "effects"},
		"ranges": {"difficulty": [1, 10]},
	},
	"events": {
		"prefix": "EVT_",
		"required": ["id", "name_zh", "kind", "effect_id"],
		"refs": {"effect_id": "effects"},
		"enums": {"kind": "event_kind"},
		"ranges": {"weight": [0, 999]},
	},
	"characters": {
		"prefix": "CH_",
		"required": ["id", "name_zh", "rarity", "cost"],
		"refs": {"skill_id": "skills", "aura_effect_id": "effects"},
		"enums": {"rarity": "rarity"},
		"ranges": {"cost": [0, 99999], "hp": [0, 99999], "atk": [0, 9999], "def": [0, 9999], "charges": [-1, 9999]},
	},
	"monsters": {
		"prefix": "MON_",
		"required": ["id", "name_zh"],
		"refs": {"skill_id": "skills"},
		"ranges": {"hp": [0, 999999], "atk": [0, 99999], "def": [0, 99999]},
	},
	"probabilities": {
		"prefix": "PRB_",
		"required": ["id", "level"],
		"ranges": {"level": [1, 7], "shop_slots": [1, 12]},
	},
	"routes": {
		"prefix": "RTE_",
		"required": ["id", "stage", "cell", "pool", "power"],
		"ranges": {"stage": [1, 3], "cell": [1, 12], "power": [0, 10]},
	},
	"encounters": {
		"prefix": "ENC_",
		"required": ["id", "name_zh", "theme", "pool"],
		"ranges": {"adj": [0.1, 10], "leader": [-1, 15]},
	},
	"clauses": {
		"prefix": "CLS_",
		"required": ["id", "name_zh", "effect_zh", "key", "kind", "fits", "params"],
		"ranges": {"sign_gold": [0, 999]},
	},
}


func _initialize() -> void:
	var loader: Node = load("res://scripts/autoload/data_loader.gd").new()
	loader.reload()

	var errors: Array = []
	var warnings: Array = []
	var total: int = 0
	for table_name: String in loader.TABLES:
		var rows: Array = loader.table(table_name)
		total += rows.size()
		var spec: Dictionary = SCHEMA.get(table_name, {})
		var seen: Dictionary = {}
		var filled_count: int = 0
		for row: Dictionary in rows:
			if _is_filled(row, table_name):
				filled_count += 1
			_check_row(table_name, row, spec, loader, seen, errors, warnings)
		print("  %-12s %d 行（已填 %d）" % [table_name, rows.size(), filled_count])

	# 符文工坊版本：角色 52 名（+1 新角色）；装备获取阶段 2：装备 77 件（+1 转职原型）。
	if loader.table("characters").size() != 52:
		errors.append("[characters] 角色总数应为 52（当前 %d）" % loader.table("characters").size())
	if loader.table("equipment").size() != 77:
		errors.append("[equipment] 装备总数应为 77（当前 %d）" % loader.table("equipment").size())
	_check_equipment_acquisition(loader, errors)
	# 符文工坊 A3：76 件全部登记翻倍分类；转职和王冠必须是 none。
	for row_eq: Dictionary in loader.table("equipment"):
		var eq_id := str(row_eq.get("id", ""))
		if not RuneRules.is_registered(eq_id):
			errors.append("[equipment] %s 未登记符文翻倍分类（RuneRules）" % eq_id)
		var is_trans := str(row_eq.get("grant_trait", "")).strip_edges() != ""
		var is_crown := str(row_eq.get("rarity", "")).strip_edges() == "神话"
		if (is_trans or is_crown) and RuneRules.rune_category(eq_id) != "none":
			errors.append("[equipment] %s 是转职/王冠，符文分类必须是 none（当前 %s）" % [eq_id, RuneRules.rune_category(eq_id)])

	var char_index: Dictionary = {}
	for row_ch: Dictionary in loader.table("characters"):
		char_index[str(row_ch.get("id", ""))] = row_ch
	errors.append_array(RunRoute.check_data(loader.table("routes"), loader.table("encounters"), char_index))
	errors.append_array(RunClauses.check_data(loader.table("clauses"), loader.table("synergies")))

	if not warnings.is_empty():
		print("---- 警告 %d 处（不阻塞） ----" % warnings.size())
		for w: String in warnings:
			print("  ", w)
	if errors.is_empty():
		print("数据校验通过：表=%d, 行=%d, 问题=0, 警告=%d" % [loader.TABLES.size(), total, warnings.size()])
	else:
		print("---- 问题 %d 处 ----" % errors.size())
		for e: String in errors:
			print("  ", e)
		print("数据校验失败：表=%d, 行=%d, 问题=%d, 警告=%d" % [loader.TABLES.size(), total, errors.size(), warnings.size()])

	loader.free()
	quit(1 if not errors.is_empty() else 0)


func _check_row(
	table_name: String,
	row: Dictionary,
	spec: Dictionary,
	loader: Node,
	seen: Dictionary,
	errors: Array,
	warnings: Array
) -> void:
	var id: String = str(row.get("id", ""))
	if id == "":
		errors.append("[%s] 缺少 id" % table_name)
		return
	if seen.has(id):
		errors.append("[%s] id 重复: %s" % [table_name, id])
	seen[id] = true

	var prefix: String = str(spec.get("prefix", ""))
	if prefix != "" and not id.begins_with(prefix):
		errors.append("[%s] id 前缀应为 %s: %s" % [table_name, prefix, id])

	# 废弃字段即使行未正式开填也提示（例如只预填了 stat_atk）。
	for field: String in spec.get("deprecated", []):
		if row.has(field) and not _is_blank(row[field]):
			warnings.append("[%s] %s 使用了已废弃字段 %s（数值效果请走 effect_id）" % [table_name, id, field])

	# 只校验“已开始填”的行；仅有 id/note/tags/脚手架字段的占位行跳过必填检查。
	if not _is_filled(row, table_name):
		return

	for field: String in spec.get("required", []):
		if _is_blank(row.get(field, null)):
			errors.append("[%s] %s 缺必填字段 %s" % [table_name, id, field])

	var enums: Dictionary = spec.get("enums", {})
	for field: String in enums:
		if row.has(field) and not _is_blank(row[field]):
			if _enum_value(enums[field], row[field]) < 0:
				errors.append("[%s] %s 字段 %s 取值非法: %s" % [table_name, id, field, str(row[field])])

	var refs: Dictionary = spec.get("refs", {})
	for field: String in refs:
		var ref_text: String = str(row.get(field, "")).strip_edges()
		if ref_text == "":
			continue
		# effect_id 允许用 | 组合多个效果：EFF_A|EFF_B
		for token: String in ref_text.split("|"):
			var ref_id := token.strip_edges()
			if ref_id != "" and not loader.has(refs[field], ref_id):
				errors.append("[%s] %s 引用的 %s=%s 在 %s 中不存在" % [table_name, id, field, ref_id, refs[field]])

	var ranges: Dictionary = spec.get("ranges", {})
	for field: String in ranges:
		if row.has(field) and not _is_blank(row[field]):
			var v: Variant = row[field]
			if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
				errors.append("[%s] %s 字段 %s 应为数值: %s" % [table_name, id, field, str(v)])
			else:
				var lo: float = ranges[field][0]
				var hi: float = ranges[field][1]
				if v < lo or v > hi:
					errors.append("[%s] %s 字段 %s=%s 超出范围 [%s,%s]" % [table_name, id, field, str(v), str(lo), str(hi)])

	if table_name == "effects":
		_check_effect_row(row, id, errors)
	elif table_name == "characters":
		_check_character_aura(row, id, loader, errors)
	elif table_name == "equipment":
		_check_equipment_row(row, id, loader, errors)
	elif table_name == "events":
		_check_event_row(row, id, loader, errors)

	# 概率表：六档概率合计必须为 100。
	if table_name == "probabilities":
		var p_keys := ["p_common", "p_good", "p_excellent", "p_hero", "p_legend", "p_myth"]
		var p_total := 0
		var p_any := false
		for k: String in p_keys:
			if row.has(k) and not _is_blank(row[k]):
				p_any = true
				p_total += int(row[k])
		if p_any and p_total != 100:
			errors.append("[probabilities] %s 概率合计=%d，应为 100" % [id, p_total])


func _is_filled(row: Dictionary, table_name: String) -> bool:
	var keys: Array = ["name_zh", "effect_id"]
	if table_name == "effects":
		keys = ["name_zh", "kind"]
	elif table_name == "probabilities":
		keys = ["level"]
	elif table_name == "routes":
		keys = ["stage"]
	for k: String in keys:
		if not _is_blank(row.get(k, null)):
			return true
	return false


## effects 的条件必填：数值型要 stat/op/value；复杂效果用 params。
func _check_effect_row(row: Dictionary, id: String, errors: Array) -> void:
	var kind := str(row.get("kind", "")).strip_edges()
	var numeric := kind in ["buff", "debuff", "damage", "heal", "shield", "dot"]
	var params := str(row.get("params", "")).strip_edges()
	var has_triple := (
		not _is_blank(row.get("stat", null))
		and not _is_blank(row.get("op", null))
		and not _is_blank(row.get("value", null))
	)
	if numeric and not has_triple:
		errors.append("[effects] %s 数值型效果缺 stat/op/value" % id)
	if not numeric and not has_triple and params == "":
		errors.append("[effects] %s 需要 params 或 stat/op/value" % id)
	if params != "":
		var parsed: Variant = JSON.parse_string(params)
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("[effects] %s params 不是 JSON 对象: %s" % [id, params])

	var target_name := str(row.get("target", "")).strip_edges()
	if target_name == "ally_shape" or target_name == "enemy_shape":
		if params == "":
			errors.append("[effects] %s target=%s 需要 params={\"shape\":...}" % [id, target_name])
		else:
			var parsed_shape: Variant = JSON.parse_string(params)
			if typeof(parsed_shape) == TYPE_DICTIONARY:
				var shape_dict: Dictionary = parsed_shape
				var shape_name := str(shape_dict.get("shape", "")).strip_edges()
				if shape_name == "" or not InfluenceShapes.has_shape(shape_name):
					errors.append("[effects] %s params.shape 非法或缺失: %s（可用: %s）" % [
						id, shape_name, ", ".join(PackedStringArray(InfluenceShapes.shape_names()))])
				if shape_dict.has("include_self") and typeof(shape_dict["include_self"]) != TYPE_BOOL:
					errors.append("[effects] %s params.include_self 应为 true/false" % id)

	var unit := str(row.get("duration_unit", "")).strip_edges()
	var duration := int(row.get("duration", 0)) if not _is_blank(row.get("duration", null)) else 0
	if unit == "":
		if duration == -1:
			errors.append("[effects] %s duration=-1 必须写 duration_unit=permanent/battle" % id)
	elif unit == "permanent":
		if duration != -1:
			errors.append("[effects] %s duration_unit=permanent 时 duration 必须为 -1" % id)
	elif unit == "battle":
		if duration < -1:
			errors.append("[effects] %s duration_unit=battle 时 duration 不能小于 -1" % id)
	elif unit == "tick" or unit == "round":
		if duration < 0:
			errors.append("[effects] %s duration_unit=%s 时 duration 不能为负" % [id, unit])


## 角色 aura_effect_id 必须指向格位形状目标（ally_shape / enemy_shape）。
func _check_character_aura(row: Dictionary, id: String, loader: Node, errors: Array) -> void:
	var aura_text := str(row.get("aura_effect_id", "")).strip_edges()
	if aura_text == "":
		return
	for token: String in aura_text.split("|"):
		var eid := token.strip_edges()
		if eid == "":
			continue
		var effect: Dictionary = loader.call("get_effect", eid) as Dictionary
		if effect == null or effect.is_empty():
			continue
		var target := str(effect.get("target", "")).strip_edges()
		if target != "ally_shape" and target != "enemy_shape":
			errors.append("[characters] %s aura_effect_id=%s 的目标应为 ally_shape/enemy_shape（当前 %s）" % [
				id, eid, target])


## 装备：keyword 可 | 组合（每个 token ∈ DataEnums.keyword）；
## forge_from 只允许 1 个基础（优质装备）或 2 个不同优质（传说装备）。
func _check_equipment_row(row: Dictionary, id: String, loader: Node, errors: Array) -> void:
	var kw_text := str(row.get("keyword", "")).strip_edges()
	if kw_text != "":
		for token: String in kw_text.split("|"):
			var kw := token.strip_edges()
			if kw == "":
				continue
			if DataEnums.keyword(kw) < 0:
				errors.append("[equipment] %s keyword 非法: %s" % [id, kw])
	# grant_trait（转职装备）：格式 race/class:羁绊名，且羁绊必须存在于 synergies 对应分类。
	var grant_text := str(row.get("grant_trait", "")).strip_edges()
	if grant_text != "":
		var gp := grant_text.split(":", true, 1)
		var gcat := str(gp[0]).strip_edges() if gp.size() == 2 else ""
		var gname := str(gp[1]).strip_edges() if gp.size() == 2 else ""
		var want_cat := "种族" if gcat == "race" else ("职业" if gcat == "class" else "")
		var found := false
		if want_cat != "" and gname != "":
			for srow: Dictionary in loader.table("synergies"):
				if str(srow.get("name_zh", "")).strip_edges() == gname \
						and str(srow.get("category", "")).strip_edges() == want_cat:
					found = true
					break
		if not found:
			errors.append("[equipment] %s grant_trait 非法或对应羁绊不存在: %s" % [id, grant_text])

	var forge_text := str(row.get("forge_from", "")).strip_edges()
	if forge_text == "":
		return
	var rarity := str(row.get("rarity", "")).strip_edges()
	var tokens: Array = []
	for token: String in forge_text.split("|"):
		var ref := token.strip_edges()
		if ref != "":
			tokens.append(ref)
	if tokens.is_empty() or tokens.size() > 2:
		errors.append("[equipment] %s forge_from 需要 1~2 个装备 id: %s" % [id, forge_text])
		return
	var seen: Dictionary = {}
	for ref: String in tokens:
		if ref == id:
			errors.append("[equipment] %s forge_from 不能引用自身" % id)
		if seen.has(ref):
			errors.append("[equipment] %s forge_from 重复引用 %s" % [id, ref])
		seen[ref] = true
		var src: Dictionary = loader.call("get_equipment", ref) as Dictionary
		if src.is_empty():
			continue  # 缺失引用由通用 refs 检查报错
		var src_rarity := str(src.get("rarity", "")).strip_edges()
		if rarity == "优质" and src_rarity != "基础":
			errors.append("[equipment] %s 优质装备 forge_from 只能引用基础装备: %s（%s）" % [id, ref, src_rarity])
		elif rarity == "传说" and src_rarity != "优质":
			errors.append("[equipment] %s 传说装备 forge_from 只能引用优质装备: %s（%s）" % [id, ref, src_rarity])
	if rarity == "优质" and tokens.size() != 1:
		errors.append("[equipment] %s 优质装备 forge_from 只能填 1 个基础装备 id" % id)
	elif rarity == "传说" and tokens.size() != 2:
		errors.append("[equipment] %s 传说装备 forge_from 必须填 2 个优质装备 id（| 分隔）" % id)
	elif rarity != "优质" and rarity != "传说":
		errors.append("[equipment] %s 只有优质/传说装备可填 forge_from（当前 rarity=%s）" % [id, rarity])


## 事件 choices：JSON 数组（1~5 项），每项 {text, effect_id?, cost_gold?, cost_insurance?, cost_stones?, result_zh?, condition?}。
func _check_event_row(row: Dictionary, id: String, loader: Node, errors: Array) -> void:
	var raw := str(row.get("choices", "")).strip_edges()
	if raw == "":
		return
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_ARRAY:
		errors.append("[events] %s choices 不是 JSON 数组" % id)
		return
	var choices: Array = parsed
	if choices.is_empty() or choices.size() > 5:
		errors.append("[events] %s choices 需要 1~5 项（当前 %d）" % [id, choices.size()])
		return
	var allowed := ["text", "effect_id", "cost_gold", "cost_insurance", "cost_stones", "result_zh", "condition"]
	for i: int in choices.size():
		var item: Variant = choices[i]
		if typeof(item) != TYPE_DICTIONARY:
			errors.append("[events] %s choices[%d] 不是对象" % [id, i])
			continue
		var choice: Dictionary = item
		for key: String in choice.keys():
			if not (key in allowed):
				errors.append("[events] %s choices[%d] 未知字段 %s" % [id, i, key])
		var text := str(choice.get("text", "")).strip_edges()
		if text == "":
			errors.append("[events] %s choices[%d] 缺 text" % [id, i])
		var effect_text := str(choice.get("effect_id", "")).strip_edges()
		if effect_text != "":
			for token: String in effect_text.split("|"):
				var eid := token.strip_edges()
				if eid != "" and not loader.has("effects", eid):
					errors.append("[events] %s choices[%d] 引用的 effect_id=%s 不存在" % [id, i, eid])
		var cost_gold: Variant = choice.get("cost_gold", 0)
		if typeof(cost_gold) != TYPE_INT and typeof(cost_gold) != TYPE_FLOAT:
			errors.append("[events] %s choices[%d].cost_gold 应为数值" % [id, i])
		elif cost_gold < 0 or cost_gold > 99999:
			errors.append("[events] %s choices[%d].cost_gold 超出范围: %s" % [id, i, str(cost_gold)])
		var cost_ins: Variant = choice.get("cost_insurance", 0)
		if typeof(cost_ins) != TYPE_INT and typeof(cost_ins) != TYPE_FLOAT:
			errors.append("[events] %s choices[%d].cost_insurance 应为数值" % [id, i])
		elif cost_ins < 0 or cost_ins > 3:
			errors.append("[events] %s choices[%d].cost_insurance 应在 0~3: %s" % [id, i, str(cost_ins)])
		var cost_stones: Variant = choice.get("cost_stones", 0)
		if typeof(cost_stones) != TYPE_INT and typeof(cost_stones) != TYPE_FLOAT:
			errors.append("[events] %s choices[%d].cost_stones 应为数值" % [id, i])
		elif cost_stones < 0 or cost_stones > 999:
			errors.append("[events] %s choices[%d].cost_stones 超出范围: %s" % [id, i, str(cost_stones)])


func _check_equipment_acquisition(loader: Node, errors: Array) -> void:
	var rows: Array = loader.table("equipment")
	var by_id: Dictionary = {}
	for raw: Variant in rows:
		if raw is Dictionary:
			by_id[str((raw as Dictionary).get("id", ""))] = raw
	var schools := GearRules.SCHOOLS
	var basics: Array = GearRules.basics()
	var q_counts := {}
	var l_counts := {}
	var m_counts := {}
	for row: Dictionary in rows:
		var id := str(row.get("id", ""))
		var tier := GearRules.tier_of(id)
		var school := str(row.get("school", "")).strip_edges()
		var category := str(row.get("category", "")).strip_edges()
		if not ["武器", "防具", "辅助"].has(category):
			errors.append("[equipment] %s 的 category 必须是 武器/防具/辅助（当前 %s）" % [id, category])
		if tier == "quality" or tier == "legend" or tier == "mythic":
			if not schools.has(school):
				errors.append("[equipment] %s 的 school 必须是 8 个流派之一（当前 %s）" % [id, school])
			elif tier == "quality":
				q_counts[school] = int(q_counts.get(school, 0)) + 1
			elif tier == "legend":
				l_counts[school] = int(l_counts.get(school, 0)) + 1
			else:
				m_counts[school] = int(m_counts.get(school, 0)) + 1
		elif school != "":
			errors.append("[equipment] %s 不是优质/传说/神话，不应填 school" % id)
		var has_grant := str(row.get("grant_trait", "")).strip_edges() != ""
		var fuse := str(row.get("fuse_base", "")).strip_edges()
		if has_grant:
			if not basics.has(fuse):
				errors.append("[equipment] %s 转职的 fuse_base 必须指向 6 种基础之一（当前 %s）" % [id, fuse])
			if str(row.get("forge_from", "")).strip_edges() != "":
				errors.append("[equipment] %s 转职的 forge_from 必须为空" % id)
		elif fuse != "":
			errors.append("[equipment] %s 没有 grant_trait 不能填 fuse_base" % id)
	for school: String in schools:
		if int(q_counts.get(school, 0)) < 1:
			errors.append("[equipment] 流派 %s 缺少优质装备" % school)
		if int(l_counts.get(school, 0)) < 1:
			errors.append("[equipment] 流派 %s 缺少传说装备" % school)
		if int(m_counts.get(school, 0)) != 1:
			errors.append("[equipment] 流派 %s 的神话装备应恰好 1 件（当前 %d）" % [school, int(m_counts.get(school, 0))])
	if not by_id.has("EQP_077"):
		errors.append("[equipment] 缺少 EQP_077 转职原型")
	elif str((by_id["EQP_077"] as Dictionary).get("rarity", "")).strip_edges() != "基础":
		errors.append("[equipment] EQP_077 的 rarity 必须是基础")


func _is_blank(v: Variant) -> bool:
	return v == null or str(v).strip_edges() == ""


func _enum_value(parser_name: String, value: Variant) -> int:
	match parser_name:
		"rarity": return DataEnums.rarity(value)
		"category": return DataEnums.category(value)
		"equip_rarity": return DataEnums.equip_rarity(value)
		"skill_type": return DataEnums.skill_type(value)
		"effect_kind": return DataEnums.effect_kind(value)
		"effect_target": return DataEnums.effect_target(value)
		"effect_trigger": return DataEnums.effect_trigger(value)
		"stat": return DataEnums.stat(value)
		"op": return DataEnums.op(value)
		"stack_mode": return DataEnums.stack_mode(value)
		"duration_unit": return DataEnums.duration_unit(value)
		"item_target": return DataEnums.item_target(value)
		"use_phase": return DataEnums.use_phase(value)
		"keyword": return DataEnums.keyword(value)
		"event_kind": return DataEnums.event_kind(value)
	return -2
