extends RefCounted
## 模拟器兼容辅助：side 1 保持“旧兽人”（无新技能、萨满 100 法力、旧 2/4 兽人全队防御 +2/+7）。
## sim_blood.gd / sim_oath.gd / sim_orc.gd 共用；side 0 在新模拟里才启用 OrcRules。

const NEW_ORC_SKILLS := [
	OrcRules.SKILL_BRAWL, OrcRules.SKILL_CALL_FRIENDS, OrcRules.SKILL_MOMENTUM,
	OrcRules.SKILL_WAR_DRUM, OrcRules.SKILL_THROW, OrcRules.SKILL_CHARGE,
]


## 把某一方冻结成旧兽人（在 _apply_synergies 之前调用）：清 empty 新 skill_id、萨满法力 100、旧防御加成。
static func freeze_old_orc_side(units: Array, character_rows: Array, side: int = 1) -> void:
	for raw: Variant in units:
		if not (raw is BattleUnit):
			continue
		var u := raw as BattleUnit
		if u.side != side:
			continue
		# v0.3：CH_009 本体从 90/16 下调到 80/14；旧基准对手还原成 90/16。
		if u.id == "CH_009":
			var st := clampi(maxi(1, u.star), 1, 3)
			u.max_hp = maxi(1, int(round(90.0 * Economy.star_hp_mult(st))))
			u.hp = u.max_hp
			u.atk = int(round(16.0 * Economy.star_atk_mult(st)))
		if u.skill_id == OrcRules.SKILL_WAR_DRUM:
			u.max_mana = 100
			u.mana = 0
		if NEW_ORC_SKILLS.has(u.skill_id):
			u.skill_id = ""
	var side_units: Array = []
	for raw: Variant in units:
		if raw is BattleUnit and (raw as BattleUnit).side == side:
			side_units.append(raw)
	if side_units.is_empty():
		return
	var counts := SynergyCalculator.count_traits(side_units, character_rows, [])
	var count := int((counts["race"] as Dictionary).get(OrcRules.ORC_RACE, {}).get("count", 0))
	var def_bonus := 7 if count >= 4 else (2 if count >= 2 else 0)
	if def_bonus > 0:
		for raw: Variant in side_units:
			(raw as BattleUnit).defense += def_bonus


## 新建模拟用 OrcRules：默认仅 side 0 启用，side 1 冻结。
static func make_orc_rule(side0_enabled: bool = true) -> OrcRules:
	var r := OrcRules.new()
	r.enabled = [side0_enabled, false]
	return r
