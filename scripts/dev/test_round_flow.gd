# -*- coding: utf-8 -*-
## 回合阶段 / 结算单测：准备→开战→结算→下一回合；收入/利息/事件/保险/节点经验。
## godot --headless --path . -s res://scripts/dev/test_round_flow.gd
extends SceneTree

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _initialize() -> void:
	var st := RunState.new()
	_check(st.phase == RunState.Phase.PREPARE, "starts in prepare")
	_check(st.interest_income() == 0, "interest at 0 gold")

	# 未开战时不能结算
	var early := st.settle_round(true)
	_check(early.is_empty() and st.gold == Economy.START_GOLD, "cannot settle before battle")

	# 准备 → 战斗
	_check(st.begin_battle(), "begin battle from prepare")
	_check(st.phase == RunState.Phase.BATTLE, "phase is battle")
	_check(not st.begin_battle(), "cannot begin twice")

	# 战斗结算：120 金 → 利息 10，基础收入 100
	st.gold = 120
	var r := st.settle_round(true, "battle")
	_check(int(r.get("interest", -1)) == 10, "interest 10 at 120 gold")
	_check(int(r.get("base", -1)) == 100, "battle base income 100")
	_check(int(r.get("compensation", -1)) == 0, "win pays no compensation")
	_check(st.gold == 230, "gold after battle income")
	_check(st.round_num == 2, "round advances")
	_check(st.exp == Economy.XP_PER_NODE, "node xp granted")
	_check(st.phase == RunState.Phase.SETTLE, "phase is settle")
	_check(st.settle_round(true).is_empty(), "cannot settle twice")
	_check(st.advance_round(), "settle -> next prepare")
	_check(st.phase == RunState.Phase.PREPARE, "phase is prepare again")

	# 利息上限：600 金 → 50
	st.gold = 600
	_check(st.begin_battle(), "begin second battle")
	r = st.settle_round(true, "battle")
	_check(int(r.get("interest", -1)) == 50, "interest capped at 50")
	_check(st.gold == 750, "gold after capped interest")
	_check(st.exp == Economy.XP_PER_NODE * 2, "xp stacks")
	st.advance_round()

	# 事件节点：无基础收入，+100 事件金
	st.gold = 250
	st.begin_battle()
	r = st.settle_round(true, "event")
	_check(int(r.get("base", -1)) == 0, "event has no base income")
	_check(int(r.get("event", -1)) == Economy.EVENT_GOLD, "event gold 100")
	_check(int(r.get("interest", -1)) == 20, "event interest 20 at 250")
	_check(st.gold == 370, "gold after event")
	st.advance_round()

	# Boss 按战斗节点给基础收入
	st.gold = 50
	st.begin_battle()
	r = st.settle_round(true, "boss")
	_check(int(r.get("base", -1)) == 100, "boss gives battle base income")
	st.advance_round()

	# 失败：保险 -1 + 赔付 100
	st.gold = 0
	st.begin_battle()
	r = st.settle_round(false, "battle")
	_check(int(r.get("compensation", -1)) == 100, "first loss pays 100")
	_check(st.insurance == 2, "insurance 3 -> 2")
	_check(st.gold == 200, "loss gold = comp 100 + base 100")
	_check(st.phase == RunState.Phase.SETTLE, "loss can continue")
	st.advance_round()

	# 困难奖励：赢了才给
	st.gold = 0
	st.begin_battle()
	r = st.settle_round(true, "battle", 50)
	_check(int(r.get("reward_gold", -1)) == 50 and st.gold == 150, "hard win pays extra 50")
	st.advance_round()
	var st2 := RunState.new()
	st2.gold = 0
	st2.begin_battle()
	r = st2.settle_round(false, "battle", 50)
	_check(int(r.get("reward_gold", -1)) == 0 and st2.gold == 200, "hard loss pays no extra")

	# 连败到出局：第 4 次失败
	st.gold = 0
	st.begin_battle()
	st.settle_round(false, "battle")
	st.advance_round()
	st.begin_battle()
	st.settle_round(false, "battle")
	st.advance_round()
	_check(st.insurance == 0 and not st.defeated, "0 insurance still alive")
	var exp_before := st.exp
	var level_before := st.level
	st.begin_battle()
	st.settle_round(false, "battle")
	_check(st.defeated, "fourth loss defeats")
	_check(st.phase == RunState.Phase.GAME_OVER, "phase is game over")
	_check(not st.advance_round(), "cannot advance after game over")
	_check(st.exp == exp_before and st.level == level_before, "no node xp after defeat")
	_check(not st.begin_battle(), "cannot begin after defeat")

	# reset 回到准备阶段
	st.reset()
	_check(st.phase == RunState.Phase.PREPARE and st.gold == Economy.START_GOLD,
		"reset returns to prepare")

	print("round flow: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
