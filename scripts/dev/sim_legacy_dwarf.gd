extends RefCounted
## 模拟器兼容辅助：把某一方冻结成“旧矮人 / 旧战士占位羁绊”（符文工坊数据重做前）。
## 写法同 sim_legacy_elf.gd；旧模拟（sim_oath / sim_orc / sim_blood / sim_hunt / sim_arcane / sim_arrow）
## 的 side 1 共用，sim_arrow 的 newfoe 对手不冻结。

const LegacyHunt = preload("res://scripts/dev/sim_legacy_hunt.gd")

const OLD_SKILL_CHARS := ["CH_005", "CH_013", "CH_015"]


## 在乘对手倍率之前调用：CH_013 改回 110 / 17 / 4；清空 CH_005 / 013 / 015 的新技能。
static func restore_old_stats(units: Array, side: int = 1) -> void:
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side != side:
			continue
		if OLD_SKILL_CHARS.has(u.id):
			u.skill_id = ""
		if u.id == "CH_013":
			u.max_hp = 110
			u.hp = 110
			u.atk = 17
			u.defense = 4


## 在乘倍率之后调用：按旧角色表计数，补回旧占位（取最高一档，不相加）。
static func freeze_old_dwarf_side(units: Array, character_rows: Array, side: int = 1) -> void:
	var side_units: Array = []
	for raw: Variant in units:
		if raw is BattleUnit and (raw as BattleUnit).side == side:
			side_units.append(raw)
	if side_units.is_empty():
		return
	var rows := legacy_character_rows(character_rows)
	var counts := SynergyCalculator.count_traits(side_units, rows, [])
	var dwarf_count := int((counts["race"] as Dictionary).get("矮人", {}).get("count", 0))
	# 旧 SYN_004：2 人防御 +3，3 人防御 +7（3 档顶档覆盖，不相加）。
	var def_bonus := 7 if dwarf_count >= 3 else (3 if dwarf_count >= 2 else 0)
	var warrior_count := int((counts["class"] as Dictionary).get("战士", {}).get("count", 0))
	# 旧 SYN_010：2 人攻击 +3，4 人攻击 +10（4 档顶档覆盖，不相加）。
	var atk_bonus := 10 if warrior_count >= 4 else (3 if warrior_count >= 2 else 0)
	if def_bonus <= 0 and atk_bonus <= 0:
		return
	for raw2: Variant in side_units:
		var bu := raw2 as BattleUnit
		if def_bonus > 0:
			bu.defense += def_bonus
		if atk_bonus > 0:
			bu.atk += atk_bonus


## 旧角色表视角：在 LegacyHunt 基础上 CH_005 / 010 / 018 / 029 职业改回战士、CH_044 改回守卫。
static func legacy_character_rows(character_rows: Array) -> Array:
	var base: Array = LegacyHunt.legacy_character_rows(character_rows)
	var rows: Array = []
	for raw_row: Variant in base:
		if raw_row is Dictionary:
			var d := (raw_row as Dictionary).duplicate(true)
			var cid := str(d.get("id", ""))
			if cid == "CH_005" or cid == "CH_010" or cid == "CH_018" or cid == "CH_029":
				d["class"] = "战士"
			elif cid == "CH_044":
				d["class"] = "守卫"
			rows.append(d)
		else:
			rows.append(raw_row)
	return rows


## 新建模拟用 RuneRules：默认仅 side 0 启用，side 1 冻结。
static func make_rune_rule(side0_enabled: bool = true) -> RuneRules:
	var r := RuneRules.new()
	r.enabled = [side0_enabled, false]
	return r
