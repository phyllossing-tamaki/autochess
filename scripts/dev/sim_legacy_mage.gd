extends RefCounted
## 模拟器兼容辅助：把某一方冻结成“旧法师占位羁绊”（奥术超载数据重做前）。
## ArcaneRules 关闭、4 个新技能清空、CH_020 法力改回 100，
## 并补回旧占位加成：2/4 法师全队伤害 +5% / +16%（原来是 amp 的 mul_pct，
## 直接乘在 amp_mult 上与旧 EffectResolver 的叠加结果逐场一致）。
## 写法同 sim_legacy_hunt.gd；旧模拟（sim_blood/sim_oath/sim_orc/sim_hunt）与 sim_arcane 的旧对手共用。

const NEW_MAGE_SKILLS := [
	ArcaneRules.SKILL_CONDUIT, ArcaneRules.SKILL_MISSILES,
	ArcaneRules.SKILL_BLADEWARD, ArcaneRules.SKILL_TORRENT,
]


static func freeze_old_mage_side(units: Array, character_rows: Array, side: int = 1) -> void:
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side != side:
			continue
		if NEW_MAGE_SKILLS.has(u.skill_id):
			u.skill_id = ""
		if u.id == "CH_020":
			u.max_mana = 100
			u.mana = 0
	var side_units: Array = []
	for raw2: Variant in units:
		if raw2 is BattleUnit and (raw2 as BattleUnit).side == side:
			side_units.append(raw2)
	if side_units.is_empty():
		return
	var counts := SynergyCalculator.count_traits(side_units, character_rows, [])
	var count := int((counts["class"] as Dictionary).get(ArcaneRules.MAGE_CLASS, {}).get("count", 0))
	var pct := 0.16 if count >= 4 else (0.05 if count >= 2 else 0.0)
	if pct <= 0.0:
		return
	for raw3: Variant in side_units:
		var bu := raw3 as BattleUnit
		bu.amp_mult = bu.amp_mult * (1.0 + pct)


## 新建模拟用 ArcaneRules：默认仅 side 0 启用，side 1 冻结。
static func make_mage_rule(side0_enabled: bool = true) -> ArcaneRules:
	var r := ArcaneRules.new()
	r.enabled = [side0_enabled, false]
	return r
