extends RefCounted
## 模拟器兼容辅助：把某一方冻结成“旧狩猎羁绊”（狩猎数据重做前）。
## HuntRules 关闭、新 skill_id 清空、哥布林仍算刺客，
## 并补回旧占位加成：2/3 野兽全队生命 +40/+90，2/4 刺客全队攻击 +5/+13。
## 写法同 sim_legacy_orc.gd；旧模拟（sim_blood/sim_oath/sim_orc）与 sim_hunt 的 side 1 共用。

const NEW_HUNT_SKILLS := [
	HuntRules.SKILL_ARMOR_BREAK, HuntRules.SKILL_GLUTTONY, HuntRules.SKILL_THICK_HIDE,
	HuntRules.SKILL_EAGLE_EYE, HuntRules.SKILL_MOON_MARK, HuntRules.SKILL_POUNCE,
	HuntRules.SKILL_NIGHTMARE,
]


static func freeze_old_hunt_side(units: Array, character_rows: Array, side: int = 1) -> void:
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side != side:
			continue
		if NEW_HUNT_SKILLS.has(u.skill_id):
			u.skill_id = ""
	var side_units: Array = []
	for raw2: Variant in units:
		if raw2 is BattleUnit and (raw2 as BattleUnit).side == side:
			side_units.append(raw2)
	if side_units.is_empty():
		return
	# 旧数据里 CH_009 哥布林是刺客（v0.7 改战士）；冻结时按旧职业计数。
	var rows := legacy_character_rows(character_rows)
	var counts := SynergyCalculator.count_traits(side_units, rows, [])
	var beast_count := int((counts["race"] as Dictionary).get(HuntRules.BEAST_RACE, {}).get("count", 0))
	var hp_bonus := 90 if beast_count >= 3 else (40 if beast_count >= 2 else 0)
	if hp_bonus > 0:
		for raw3: Variant in side_units:
			var bu := raw3 as BattleUnit
			bu.max_hp += hp_bonus
			bu.hp = bu.max_hp
	var assassin_count := int((counts["class"] as Dictionary).get(HuntRules.ASSASSIN_CLASS, {}).get("count", 0))
	var atk_bonus := 13 if assassin_count >= 4 else (5 if assassin_count >= 2 else 0)
	if atk_bonus > 0:
		for raw4: Variant in side_units:
			(raw4 as BattleUnit).atk += atk_bonus


## 旧角色表视角（CH_009 仍为刺客），用于冻结 side 1 的羁绊计数。
static func legacy_character_rows(character_rows: Array) -> Array:
	var rows: Array = []
	for raw_row: Variant in character_rows:
		if raw_row is Dictionary:
			var d := (raw_row as Dictionary).duplicate(true)
			if str(d.get("id", "")) == "CH_009":
				d["class"] = "刺客"
			rows.append(d)
		else:
			rows.append(raw_row)
	return rows


## 新建模拟用 HuntRules：默认仅 side 0 启用，side 1 冻结。
static func make_hunt_rule(side0_enabled: bool = true) -> HuntRules:
	var r := HuntRules.new()
	r.enabled = [side0_enabled, false]
	return r
