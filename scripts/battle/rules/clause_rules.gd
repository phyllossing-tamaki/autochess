class_name ClauseRules
extends BattleRule
## 条款「人寿险」：队友每阵亡 1 次给钱（复生后再倒下也算），杂兵不算；只记我方。
## 其他条款的开关在各流派规则里，由 RunClauses.apply() 打开。

var life_enabled: bool = false
var life_per: int = 5
var life_cap: int = 30

var _life_deaths: int = 0


func on_battle_start(_sim: BattleSim) -> void:
	_life_deaths = 0


func on_death(_sim: BattleSim, u: BattleUnit, _src: Variant) -> void:
	if u != null and u.side == 0 and not u.is_token:
		_life_deaths += 1


func life_gold() -> int:
	return mini(life_cap, _life_deaths * life_per) if life_enabled else 0
