class_name BattleRule
extends RefCounted
## 战斗规则基类：所有流派/装备/遗物规则都继承它并覆写需要的钩子。
## 流派专属逻辑不要写进 battle_sim.gd。

## 开战（sim.start_battle）时调用一次。
func on_battle_start(_sim: BattleSim) -> void:
	pass

## 单位 HP 归零时最先调用；返回 true = 本次不算阵亡（如分裂），跳过后续 on_death 与 on_death 事件。
func before_death(_sim: BattleSim, _u: BattleUnit, _src: Variant) -> bool:
	return false

## 真正阵亡时调用（before_death 未拦截）。
func on_death(_sim: BattleSim, _u: BattleUnit, _src: Variant) -> void:
	pass

## 单位复生时调用（HP 已按 pct 设置，可在此调整上限/护盾等）。
func on_revive(_sim: BattleSim, _u: BattleUnit) -> void:
	pass

## 生成队列结算、单位加入 sim 后调用。parent 为分裂母体等来源（可空）。
func on_spawn(_sim: BattleSim, _u: BattleUnit, _parent: BattleUnit) -> void:
	pass

## 普攻命中前调用（on_attack 事件之后、主伤害之前）。
func on_attack(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> void:
	pass

## 伤害结算前调用（deal_damage 扣血前，可减免/转移/改伤）；返回实际交给目标扣血的伤害。
## 默认原样返回；无规则覆写时不得改变既有随机数顺序与结算行为。
func modify_damage(_sim: BattleSim, _src: Variant, _target: BattleUnit, amount: int) -> int:
	return amount

## 施法时调用；返回 true = 技能已处理，跳过默认的 2 倍攻击伤害。
func on_cast(_sim: BattleSim, _u: BattleUnit) -> bool:
	return false

## 每 tick 一次（sim.step 开头，tick 已 +1）。
func on_tick(_sim: BattleSim) -> void:
	pass

## 治疗结算后调用；amount = 实际回复量，overflow = 溢出量（请求量 - 实际）。
func on_heal(_sim: BattleSim, _src: Variant, _target: BattleUnit, _amount: int, _overflow: int) -> void:
	pass

## 普攻动作结算后调用（仅普通攻击动作；反击/附加伤害/火球溅射不触发）。
func after_attack(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, _dealt: int) -> void:
	pass
