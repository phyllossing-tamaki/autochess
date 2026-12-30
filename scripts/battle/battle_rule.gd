class_name BattleRule
extends RefCounted
## 战斗规则基类：所有流派/装备/遗物规则都继承它并覆写需要的钩子。
## 流派专属逻辑不要写进 battle_sim.gd。

## 开战（sim.start_battle）时调用一次。
func on_battle_start(_sim: BattleSim) -> void:
	pass


## 全部规则的 on_battle_start 结算后调用一次（按最终开战最大生命算护盾/刷新初始动态属性等）。
func after_battle_start(_sim: BattleSim) -> void:
	pass


## HP 归零时对全部规则先调用一次（不被其他规则的分裂/拦截跳过；清理诅咒等）。
func on_death_pre(_sim: BattleSim, _u: BattleUnit, _src: Variant) -> void:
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

## 不走 modify_damage 的掉血（诅咒、反噬、献血、反伤）结算前调用；返回挡掉之后还剩多少。
func block_loss(_sim: BattleSim, _u: BattleUnit, amount: int) -> int:
	return amount

## 施法时调用；返回 true = 技能已处理，跳过默认的 2 倍攻击伤害。
func on_cast(_sim: BattleSim, _u: BattleUnit) -> bool:
	return false

## 符文工坊：核心转移时调用（old/new 为 BattleUnit；供开战一次性常驻数值同步）。
func on_core_changed(_sim: BattleSim, _old: BattleUnit, _new: BattleUnit) -> void:
	pass


## 单位移动到新格后调用（位置已更新；只用于依赖站位的实时装备/光环）。
func on_move(_sim: BattleSim, _u: BattleUnit) -> void:
	pass


## 每 tick 一次（sim.step 开头，tick 已 +1）。
func on_tick(_sim: BattleSim) -> void:
	pass

## 治疗结算后调用；amount = 实际回复量，overflow = 溢出量（请求量 - 实际）。
func on_heal(_sim: BattleSim, _src: Variant, _target: BattleUnit, _amount: int, _overflow: int) -> void:
	pass

## 普攻动作结算后调用（仅普通攻击动作；反击/附加伤害/火球溅射不触发）。
func after_attack(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, _dealt: int) -> void:
	pass

## 施法开始（技能伤害计算前）调用；献血/血祭杖等施法前代价在这里处理。
func on_cast_start(_sim: BattleSim, _u: BattleUnit) -> void:
	pass

## 技能伤害的加算类增伤（返回小数，如 0.40 = +40%；与 skill_amp 相加后再乘）。
func skill_damage_bonus(_sim: BattleSim, _u: BattleUnit) -> float:
	return 0.0


## 技能附加诅咒时的层数加成（返回小数，相加后向上取整；献血 / 血祭杖）。
func skill_curse_bonus(_sim: BattleSim, _u: BattleUnit) -> float:
	return 0.0


## 普攻伤害结算前调整（仅普通攻击；不改变无规则时行为）。
func modify_basic_damage(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, amount: int) -> int:
	return amount


## 普攻闪避几率（只躲普攻；BattleSim 取全部规则的最大值）。默认 0。
func dodge_chance(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> float:
	return 0.0


## 普攻被闪避后调用（不走 on_attack / after_attack；用于计数/攒箭/叠攻速等）。
func after_attack_dodged(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> void:
	pass


## 是否阻止本次行动（HuntRules 蹲伏：不移动、不普攻、不施法）。默认 false。
func blocks_action(_sim: BattleSim, _u: BattleUnit) -> bool:
	return false


## 普攻暴击判定覆盖：-1 不干预，0 强制不暴击，1 强制暴击。
func override_crit(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> int:
	return -1


## 暴击时的额外暴击伤害倍率（加到基础 1.5 上）。
func crit_damage_bonus(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit) -> float:
	return 0.0


## 暴击后触发（is_basic=true 普攻暴击，false 技能暴击）。
func on_crit(_sim: BattleSim, _attacker: BattleUnit, _target: BattleUnit, _is_basic: bool) -> void:
	pass


## 施法时技能暴击判定（每次施法只调用一次）；返回 {active: bool, crit: bool, mult: float}。
func skill_cast_crit(_sim: BattleSim, _caster: BattleUnit) -> Dictionary:
	return {}


## 技能命中一次（每次对每名敌人造成伤害后调用；诅咒 2 档附层用）。
func after_skill_hit(_sim: BattleSim, _caster: BattleUnit, _target: BattleUnit, _dealt: int) -> void:
	pass


## 技能伤害结算后调用（deal_skill_damage 入口；is_splash=true 为火球溅射等规则溅射伤害）。
func after_skill_damage(_sim: BattleSim, _caster: BattleUnit, _target: BattleUnit, _dealt: int, _is_splash: bool) -> void:
	pass


## 任意伤害实际扣血后调用（诅咒/普攻/技能都会经过；献血不走这里）。
func after_damage(_sim: BattleSim, _src: BattleUnit, _target: BattleUnit, _actual_loss: int) -> void:
	pass


## 献血实际扣血后回调（血咒契约累计等；amount = 实际扣掉的生命）。
func on_pay_blood(_sim: BattleSim, _u: BattleUnit, _amount: int) -> void:
	pass


## 正常施法全部结算完后调用一次（连放不会调用；连放循环在这里触发）。
func after_cast(_sim: BattleSim, _u: BattleUnit) -> void:
	pass


## 一次正常施法连同它触发的全部连放彻底结束后调用一次（关闭施法窗口用）。
func after_cast_end(_sim: BattleSim, _u: BattleUnit) -> void:
	pass


## 反噬实际结算后回调：hp_loss = 实际扣掉的生命，absorbed = 护盾吸收量。
func on_backlash(_sim: BattleSim, _u: BattleUnit, _hp_loss: int, _absorbed: int) -> void:
	pass
