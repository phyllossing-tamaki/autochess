class_name RelicRules
extends BattleRule
## 亡者行军遗物规则（§10.4）：白骨王座、守墓人提灯。

const RELIC_BONE_THRONE := "REL_001"
const RELIC_GRAVEKEEPER_LANTERN := "REL_002"

const BONE_THRONE_SOUL := 3
const LANTERN_REVIVE_HP_PCT := 0.50
const SHROUD_ID := "EQP_015"
const SHROUD_REVIVE_HP_PCT := 0.30

## relics_by_side: [[side0 遗物 id...], [side1 遗物 id...]]；也兼容直接传 side0 的扁平数组。
var relics_by_side: Array = [[], []]
var _used_lantern: Array[bool] = [false, false]


func _init(p_relics: Array = []) -> void:
	relics_by_side = [[], []]
	if p_relics.size() == 2 and p_relics[0] is Array and p_relics[1] is Array:
		relics_by_side[0] = (p_relics[0] as Array).duplicate()
		relics_by_side[1] = (p_relics[1] as Array).duplicate()
	else:
		relics_by_side[0] = p_relics.duplicate()


## 给某一方设置遗物列表（stage B 可从 RunState.relics 传入）。
func set_side_relics(side: int, relics: Array) -> void:
	while relics_by_side.size() <= side:
		relics_by_side.append([])
	relics_by_side[side] = relics.duplicate()


func add_relic(side: int, relic_id: String) -> void:
	while relics_by_side.size() <= side:
		relics_by_side.append([])
	(relics_by_side[side] as Array).append(relic_id)


func _has_relic(side: int, relic_id: String) -> bool:
	if side < 0 or side >= relics_by_side.size():
		return false
	var list: Array = relics_by_side[side]
	return list.has(relic_id)


func _count_relic(side: int, relic_id: String) -> int:
	if side < 0 or side >= relics_by_side.size():
		return 0
	var list: Array = relics_by_side[side]
	return list.count(relic_id)


func on_battle_start(sim: BattleSim) -> void:
	_used_lantern = [false, false]
	for s: int in [0, 1]:
		var n := _count_relic(s, RELIC_BONE_THRONE)
		if n > 0:
			sim.ashes[s] = int(sim.ashes[s]) + BONE_THRONE_SOUL * n


func on_death(sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u == null or u.is_token:
		return
	var side := u.side
	if side < 0 or side >= 2:
		return
	if not _has_relic(side, RELIC_GRAVEKEEPER_LANTERN) or _used_lantern[side]:
		return
	_used_lantern[side] = true
	var shrouds := u.equips.count(SHROUD_ID)
	var pct := LANTERN_REVIVE_HP_PCT + SHROUD_REVIVE_HP_PCT * float(shrouds)
	# 0 tick 复生：死亡事件之后由 sim 在本 tick 内立即结算（或提前已有复生排队）。
	sim.schedule_revive(u, 0, pct)
