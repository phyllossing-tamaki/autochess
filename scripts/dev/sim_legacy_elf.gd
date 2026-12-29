extends RefCounted
## 模拟器兼容辅助：把某一方冻结成“旧精灵/游侠占位羁绊”（箭雨数据重做前）。
## ArrowRules 关闭、6 个新技能清空、CH_024 法力改回 100、CH_030 法力改回 0，
## 并补回旧占位加成：2/4 精灵全队伤害 +4% / +9%，2/3 游侠全队伤害 +3% / +6%
## （原来都是 amp 的 mul_pct，直接乘在 amp_mult 上与旧 EffectResolver 的叠加结果逐场一致）。
## 写法同 sim_legacy_mage.gd；旧模拟（sim_blood/sim_oath/sim_orc/sim_hunt/sim_arcane）共用。

const NEW_ELF_SKILLS := [
	ArrowRules.SKILL_LIANZHU, ArrowRules.SKILL_YUSHI, ArrowRules.SKILL_CHANGEN,
	ArrowRules.SKILL_FENGYU, ArrowRules.SKILL_CHUANJIA, ArrowRules.SKILL_CUIYU,
]


static func freeze_old_elf_side(units: Array, character_rows: Array, side: int = 1) -> void:
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side != side:
			continue
		if NEW_ELF_SKILLS.has(u.skill_id):
			u.skill_id = ""
		if u.id == "CH_024":
			u.max_mana = 100
			u.mana = 0
		if u.id == "CH_030":
			u.max_mana = 0
			u.mana = 0
	var side_units: Array = []
	for raw2: Variant in units:
		if raw2 is BattleUnit and (raw2 as BattleUnit).side == side:
			side_units.append(raw2)
	if side_units.is_empty():
		return
	var rows: Array = _legacy_character_rows(character_rows)
	var counts := SynergyCalculator.count_traits(side_units, rows, [])
	var elf_count := int((counts["race"] as Dictionary).get(ArrowRules.ELF_RACE, {}).get("count", 0))
	var elf_pct := 0.09 if elf_count >= 4 else (0.04 if elf_count >= 2 else 0.0)
	var ranger_count := int((counts["class"] as Dictionary).get(ArrowRules.RANGER_CLASS, {}).get("count", 0))
	# 旧 SYN_011 是 2/3 档（2 人 +3%，3 人 +6%）。
	var ranger_pct := 0.06 if ranger_count >= 3 else (0.03 if ranger_count >= 2 else 0.0)
	if elf_pct <= 0.0 and ranger_pct <= 0.0:
		return
	for raw3: Variant in side_units:
		var bu := raw3 as BattleUnit
		if elf_pct > 0.0:
			bu.amp_mult = bu.amp_mult * (1.0 + elf_pct)
		if ranger_pct > 0.0:
			bu.amp_mult = bu.amp_mult * (1.0 + ranger_pct)


## 旧角色表视角（CH_009 仍为刺客），与 LegacyHunt 一致。
static func _legacy_character_rows(character_rows: Array) -> Array:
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


## 新建模拟用 ArrowRules：默认仅 side 0 启用，side 1 冻结。
static func make_arrow_rule(side0_enabled: bool = true) -> ArrowRules:
	var r := ArrowRules.new()
	r.enabled = [side0_enabled, false]
	return r
