class_name EventRules
extends BattleRule
## 事件留下的“下一场”代价和赌约：开战少一截生命、不能放技能、谁是首领。只管我方。
## 扣生命放在 after_battle_start：这时羁绊、装备的最大生命都加完了，按最终数值扣。

## 全队开战生命少百分之几（单人的写在 BattleUnit.next_hp_cut 上）。
var team_hp_cut: int = 0

var _leader: BattleUnit = null


func on_battle_start(sim: BattleSim) -> void:
	_leader = RunEvents.leader(sim.units)


func after_battle_start(sim: BattleSim) -> void:
	for u: BattleUnit in sim.units:
		if u == null or u.side != 0 or not u.is_alive():
			continue
		var cut := mini(RunEvents.HP_CUT_MAX, team_hp_cut + u.next_hp_cut)
		if cut > 0:
			var loss := sim.loss_after_block(u, roundi(u.max_hp * cut / 100.0))
			u.hp = maxi(1, u.hp - loss)
		if u.next_silence:
			u.silenced = true
			u.no_mana_gain = true


## 首领活到最后：还会再起来的也算活着。
func leader_alive(sim: BattleSim) -> bool:
	return _leader != null and (_leader.is_alive() or sim.will_return(_leader))


func leader() -> BattleUnit:
	return _leader
