class_name BattleSim
extends RefCounted
## 确定性战斗模拟骨架（固定 Tick 循环 + 整数运算）。
## 对应策划案第十章「固定 Tick 循环 + 确定性模拟」。
##
## 设计纪律：
##  - 1 tick = 0.1s，全程整数；不用物理/浮点时间。
##  - 全局唯一随机源 rng，调用顺序固定 → 同 seed 结果可复现。
##  - 每 tick 每个存活单位只做一次动作（攻击 / 走一格 / 进入施法前摇）。
##
## 用法：
##   var sim := BattleSim.new(12345)
##   sim.add_unit(unit)
##   var winner := sim.run()   # 0 玩家胜 / 1 敌方胜 / -1 超时或同归于尽

const MAX_TICKS := 300        ## 30s
const ARMOR_K := 10.0         ## 护甲减伤系数：def/(def+K)
const CRIT_CHANCE := 0.1
const CRIT_MULT := 1.5
const MANA_ON_ATTACK := 10
const MANA_ON_HURT := 5

var units: Array[BattleUnit] = []
var tick: int = 0
var rng: RandomNumberGenerator
## 规则钩子（流派/装备/遗物）；默认空，无规则时行为与旧版完全一致。
var rules: Array[BattleRule] = []
## 可选的效果解析器（规则调整基础属性时走 adjust_base；可空）。
var resolver: EffectResolver = null
## 双方魂火（按 side 索引，每场清零）。
var ashes := [0, 0]
## 事件出口：func(event: String, payload: Dictionary)。battle_960 可接到 EffectResolver。
var event_sink: Callable = Callable()
## 每个单位行动前的可选回调（battle_960 用来刷新 EffectResolver 的 has_shield 条件 modifier）。
var before_action: Callable = Callable()
## 棋盘格范围（960 / 1920 都是 8×4）；Boss 3×3 移动/占位不能越界。
var bounds := Rect2i(0, 0, 8, 4)
## 双方遗物 id 列表（规则读取：联军名册 / 殉誓徽 / 巨人之血等）。
var relics_by_side: Array = [[], []]
## 最近一次普攻是否暴击（公开给规则/测试；不反推伤害）。
var last_basic_crit: bool = false
## 正在结算箭矢伤害（shoot_arrow 期间为 true；规则据此跳过不该生效的普攻状态改动）。
var in_arrow: bool = false
## 正在结算符文横扫伤害（横扫期间为 true；规则据此跳过攻击方装备触发）。
var in_sweep: bool = false
## 多打 1 下请求标记：unit -> bool；以及当前是否处于“多打的那一下”里。
var _extra_pending: Dictionary = {}
var _in_extra_attack: bool = false

var _started: bool = false
## 本次施法的技能暴击倍率与是否暴击（会心法典；每次施法只判定一次）。
var _cast_crit_mult: float = 1.0
var _cast_skill_crit: bool = false
## 连放（recast）中的施法者 -> 伤害倍率；只在 recast 执行技能期间存在。
var _recast_scale: Dictionary = {}
## 复生队列：[{unit, at_tick, pct, origin}]
var _revives: Array = []
## 生成队列：[{unit, origin, parent}]
var _spawns: Array = []
## 已经处理过倒下流程的单位（复生/重新入列时清除），保证每次倒下只处理一次。
var _death_done: Dictionary = {}
const TAUNT_TICKS := 20

## 8 方向候选（BFS 邻居 + 贪心回退共用）。
const DIRS8 := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]


func _init(p_seed: int = 0) -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = p_seed


func add_unit(u: BattleUnit) -> void:
	units.append(u)


func _emit(event: String, payload: Dictionary) -> void:
	if event_sink.is_valid():
		event_sink.call(event, payload)


## (nx, ny) 作为 u 的左上角是否可站：不越界、不与其它存活单位占位重叠。
func can_occupy(u: BattleUnit, nx: int, ny: int) -> bool:
	if bounds.size != Vector2i.ZERO:
		if nx < bounds.position.x or ny < bounds.position.y:
			return false
		if nx + u.footprint > bounds.end.x or ny + u.footprint > bounds.end.y:
			return false
	var r := Rect2i(nx, ny, u.footprint, u.footprint)
	for o: BattleUnit in units:
		if o == u or not o.is_alive():
			continue
		if r.intersects(o.cell_rect()):
			return false
	return true


## 选一个可站立的移动落点：BFS 找绕行最短路；无路时用 8 方向贪心尽量靠近。
func _choose_step(u: BattleUnit, target: BattleUnit) -> Vector2i:
	var step := _bfs_step(u, target)
	if step != Vector2i(u.x, u.y):
		return step
	return _greedy_step_8(u, target)


## 在 8×4 网格上按 footprint 做 BFS，返回最短路的第一步；无路返回原地。
func _bfs_step(u: BattleUnit, target: BattleUnit) -> Vector2i:
	var start := Vector2i(u.x, u.y)
	var fp := u.footprint
	var goal := target.cell_rect()
	var reach := maxi(1, u.attack_range)
	var dirs := _ordered_dirs(u, target)
	var queue: Array[Vector2i] = [start]
	var head := 0
	var parent: Dictionary = {start: start}
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur != start and BattleUnit.rect_distance(Rect2i(cur.x, cur.y, fp, fp), goal) <= reach:
			return _first_step(parent, start, cur)
		for d: Vector2i in dirs:
			var nxt := cur + d
			if parent.has(nxt):
				continue
			if not can_occupy(u, nxt.x, nxt.y):
				continue
			parent[nxt] = cur
			queue.append(nxt)
	return start


## 从 BFS 的 parent 链回溯出 start 之后的第一步。
func _first_step(parent: Dictionary, start: Vector2i, goal: Vector2i) -> Vector2i:
	var cur := goal
	while parent[cur] != start:
		cur = parent[cur]
	return cur


## 邻居按“朝向目标”排序，保证多条等长路径时优先走直线、且结果确定。
func _ordered_dirs(u: BattleUnit, target: BattleUnit) -> Array[Vector2i]:
	var uc := Vector2(u.x + u.footprint * 0.5, u.y + u.footprint * 0.5)
	var tc := Vector2(target.x + target.footprint * 0.5, target.y + target.footprint * 0.5)
	var dx := signi(int(tc.x - uc.x))
	var dy := signi(int(tc.y - uc.y))
	var out: Array[Vector2i] = []
	for d: Vector2i in DIRS8:
		out.append(d)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var sa := a.x * dx + a.y * dy
		var sb := b.x * dx + b.y * dy
		if sa != sb:
			return sa > sb
		return DIRS8.find(a) < DIRS8.find(b)
	)
	return out


## 无完整路径时的 8 方向贪心：选离目标最近的空格（走不过去时至少贴近）。
func _greedy_step_8(u: BattleUnit, target: BattleUnit) -> Vector2i:
	var best := Vector2i(u.x, u.y)
	var best_d := BattleUnit.rect_distance(
		Rect2i(u.x, u.y, u.footprint, u.footprint), target.cell_rect())
	for d: Vector2i in DIRS8:
		var n := Vector2i(u.x + d.x, u.y + d.y)
		if not can_occupy(u, n.x, n.y):
			continue
		var dist := BattleUnit.rect_distance(
			Rect2i(n.x, n.y, u.footprint, u.footprint), target.cell_rect())
		if dist < best_d:
			best_d = dist
			best = n
	return best


func side_alive(side: int) -> int:
	var n := 0
	for u: BattleUnit in units:
		if u.side == side and u.is_alive():
			n += 1
	# 等待复生 / 待生成的单位仍算存活（全员等待复生时不判负）。
	for e: Dictionary in _revives:
		var ru: BattleUnit = e.get("unit", null)
		if ru != null and ru.side == side and not ru.is_alive():
			n += 1
	for e: Dictionary in _spawns:
		var su: BattleUnit = e.get("unit", null)
		if su != null and su.side == side and not units.has(su):
			n += 1
	return n


## 对面活着的人是不是全跳在空中：这时放技能会打空，先等他们落地。
func foes_all_airborne(side: int) -> bool:
	var any := false
	for u: BattleUnit in units:
		if u.side == side or not u.is_alive():
			continue
		if not u.airborne:
			return false
		any = true
	return any


func is_over() -> bool:
	return side_alive(0) == 0 or side_alive(1) == 0


## 该单位是否还有排队中的复生 / 待生成（彻底倒下后为 false）。
func will_return(u: BattleUnit) -> bool:
	if u == null:
		return false
	for e: Dictionary in _revives:
		if e.get("unit", null) == u:
			return true
	for e: Dictionary in _spawns:
		if e.get("unit", null) == u:
			return true
	return false


## 开战：触发所有规则的 on_battle_start，再记录开战时数值快照（start_*）。
func start_battle() -> void:
	if _started:
		return
	_started = true
	_extra_pending.clear()
	_in_extra_attack = false
	in_arrow = false
	in_sweep = false
	# 跨场永久生命（战吼 perm_hp + 巨人之血 perm_hp_relic）先于规则/装备计入基础生命。
	for u: BattleUnit in units:
		if u == null:
			continue
		var perm := u.perm_hp + u.perm_hp_relic
		if perm > 0:
			u.max_hp += perm
			u.hp = mini(u.max_hp, u.hp + perm)
	for r: BattleRule in rules.duplicate():
		r.on_battle_start(self)
	for u: BattleUnit in units:
		if u.start_max_hp <= 0:
			u.start_max_hp = u.max_hp
		if u.start_atk <= 0:
			u.start_atk = u.atk
	for r: BattleRule in rules.duplicate():
		r.after_battle_start(self)


## 排队复生：ticks 个 tick 后以 start_max_hp × pct 的生命复生；无空格则下 tick 重试。
func schedule_revive(u: BattleUnit, ticks: int, pct: float) -> void:
	if u == null:
		return
	var at_tick := tick + maxi(0, ticks)
	for e: Dictionary in _revives:
		if e.get("unit", null) == u:
			if at_tick <= int(e.get("at_tick", 0)):
				e["at_tick"] = at_tick
				e["pct"] = pct
				e["origin"] = Vector2i(u.x, u.y)
			return
	_revives.append({
		"unit": u, "at_tick": at_tick, "pct": pct, "origin": Vector2i(u.x, u.y),
	})


## 公开：当前棋盘剩余可站 1×1 的格子数（只按当前存活单位占位计算）。
func free_cell_slots() -> int:
	var n := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var cell := Rect2i(x, y, 1, 1)
			var blocked := false
			for u: BattleUnit in units:
				if u != null and u.is_alive() and cell.intersects(u.cell_rect()):
					blocked = true
					break
			if not blocked:
				n += 1
	return n


## 公开：生成队列中尚未入场的单位（side = -1 表示双方）。
func pending_spawn_units(side: int = -1) -> Array:
	var out: Array = []
	for e: Dictionary in _spawns:
		var u: BattleUnit = e.get("unit", null)
		if u != null and (side < 0 or u.side == side):
			out.append(u)
	return out


## 公开：等待复生入场、仍占用格子的单位数。
func pending_revive_count() -> int:
	var n := 0
	for e: Dictionary in _revives:
		var u: BattleUnit = e.get("unit", null)
		if u != null and not u.is_alive():
			n += 1
	return n


## 公开：清除“已处理倒下”标记（万军王冠让杂兵满血站起后，之后还能正常倒下）。
func clear_death_mark(u: BattleUnit) -> void:
	if u != null:
		_death_done.erase(u)


## 公开：斩杀（即死）入口——不经过 modify_damage/守卫分担，生命归零并走正常死亡流程（分裂/复生照常）。
## 被斩掉的生命计入双方伤害统计，并广播 on_execute 事件。
func execute_unit(attacker: BattleUnit, target: BattleUnit) -> void:
	if target == null or not target.can_be_hit():
		return
	var lost := target.hp
	if lost > 0:
		if attacker != null:
			attacker.damage_dealt += lost
		target.damage_taken += lost
	target.hp = 0
	target.state = BattleUnit.State.DEAD
	_emit("on_execute", {
		"units": units, "owner": attacker, "attacker": attacker,
		"target": target, "amount": lost,
	})
	_handle_death(target, attacker)


## 排队生成单位：落到 near（BattleUnit / Vector2i）附近最近空格；无空格下 tick 重试。
func queue_spawn(unit: BattleUnit, near: Variant = null) -> void:
	if unit == null:
		return
	var origin := Vector2i(unit.x, unit.y)
	var parent: BattleUnit = null
	if near is BattleUnit:
		parent = near
		origin = Vector2i(parent.x, parent.y)
	elif near is Vector2i:
		origin = near
	_spawns.append({"unit": unit, "origin": origin, "parent": parent})


## 立即复生（唤骨 / 守墓人提灯等）：找不到空格返回 false，交由调用方排队重试。
func revive_now(u: BattleUnit, pct: float) -> bool:
	if u == null or u.is_alive():
		return false
	if not _place_unit_near(u, Vector2i(u.x, u.y)):
		return false
	_perform_revive(u, pct)
	return true


## 推进一整场，返回胜方（0/1），超时或同归于尽返回 -1。
func run() -> int:
	if not _started:
		start_battle()
	while not is_over() and tick < MAX_TICKS:
		step()
	if side_alive(1) == 0 and side_alive(0) > 0:
		return 0
	if side_alive(0) == 0 and side_alive(1) > 0:
		return 1
	return -1


## 推进一个 tick。
func step() -> void:
	tick += 1
	if not _started:
		start_battle()
	for r: BattleRule in rules.duplicate():
		r.on_tick(self)
	_scan_deaths()
	_settle_revives()
	_settle_spawns()
	if before_action.is_valid():
		before_action.call()
	for u: BattleUnit in units.duplicate():
		if u.is_alive():
			_apply_mana_regen(u)
	for u: BattleUnit in units.duplicate():
		if u.is_alive():
			if before_action.is_valid():
				before_action.call()
			_update_unit(u)


## 治疗统一入口：返回实际回复量，并触发 on_heal（amount=实际回复，overflow=溢出）。
func heal(src: Variant, target: BattleUnit, amount: int) -> int:
	if target == null or not target.is_alive() or amount <= 0:
		return 0
	var before := target.hp
	target.hp = mini(target.max_hp, target.hp + amount)
	var actual := target.hp - before
	var overflow := maxi(0, amount - actual)
	for r: BattleRule in rules.duplicate():
		r.on_heal(self, src, target, actual, overflow)
	return actual


## 叠最大生命统一入口：受开战时最大生命 100% 上限约束，当前生命同加（不走 heal）。
func gain_max_hp(u: BattleUnit, amount: int) -> int:
	if u == null or amount == 0:
		return 0
	var cap := u.start_max_hp if u.start_max_hp > 0 else u.max_hp
	var new_stacked := clampi(u.stacked_hp + amount, 0, cap)
	var delta := new_stacked - u.stacked_hp
	if delta == 0:
		return 0
	u.stacked_hp = new_stacked
	var was_alive := u.hp > 0
	if resolver != null:
		resolver.adjust_base(u, {"max_hp": delta})
	else:
		u.max_hp = maxi(1, u.max_hp + delta)
		if was_alive:
			u.hp = clampi(u.hp + delta, 0, u.max_hp)
	# resolver.adjust_base 已对存活单位同步当前生命；死亡单位保持 0。
	if not was_alive:
		u.hp = 0
	if delta > 0:
		_emit("on_max_hp_gain", {"units": units, "unit": u, "amount": delta, "source": "stack"})
	return delta


func _apply_mana_regen(u: BattleUnit) -> void:
	if u.no_mana_gain or u.max_mana <= 0 or u.mana_regen == 0.0:
		return
	u.mana_regen_acc += u.mana_regen
	var gain := int(floor(u.mana_regen_acc))
	if gain != 0:
		u.mana_regen_acc -= float(gain)
		u.mana = clampi(u.mana + gain, 0, u.max_mana)
	u.mana_regen_acc = clampf(u.mana_regen_acc, 0.0, 0.999)


func _update_unit(u: BattleUnit) -> void:
	if u.taunt_target != null and (tick > u.taunt_until or not u.taunt_target.is_alive()):
		u.taunt_target = null
	if u.lock_target != null and (not u.lock_target.can_be_hit() or u.lock_target.side == u.side):
		u.lock_target = null
	for r: BattleRule in rules.duplicate():
		if r.blocks_action(self, u):
			return
	if u.state == BattleUnit.State.CAST:
		u.cast_cd -= 1
		if u.cast_cd <= 0 and not foes_all_airborne(u.side):
			_resolve_cast(u)
		return

	if u.atk_cd > 0.0:
		u.atk_cd -= 1.0
	if u.move_cd > 0:
		u.move_cd -= 1

	if u.max_mana > 0 and u.skill_id != "" and u.mana >= u.max_mana and not u.silenced \
			and not foes_all_airborne(u.side):
		u.state = BattleUnit.State.CAST
		u.cast_cd = u.cast_time
		u.cast_seq += 1
		return

	var target: BattleUnit = _select_attack_target(u)
	if target != null:
		if u.atk_cd <= 0.0:
			_attack(u, target)
			if u.extra_attack_ready:
				u.extra_attack_ready = false
				u.atk_cd = 0.0
			else:
				# 用 += 保留小数余量：7.7 tick 的攻速会平均落在 7/8 tick 上
				u.atk_cd += maxf(u.atk_speed, 0.1)
		u.state = BattleUnit.State.ATTACK
	else:
		# 没有目标时不积攒负冷却，避免重新进入射程后连续爆发
		u.atk_cd = maxf(u.atk_cd, 0.0)
		var mover: BattleUnit = _select_move_target(u)
		if mover != null and u.move_cd <= 0:
			var n := _choose_step(u, mover)
			if n != Vector2i(u.x, u.y):
				u.x = n.x
				u.y = n.y
				u.move_cd = u.move_ticks
				u.state = BattleUnit.State.MOVE
				u.move_seq += 1
				for r: BattleRule in rules.duplicate():
					r.on_move(self, u)


## 挑衅优先：目标存活、在射程内则必打；其次狩猎锁定目标（射程内）；否则按普通规则选最近敌人。
func _select_attack_target(u: BattleUnit) -> BattleUnit:
	var t := u.taunt_target
	if t != null and t.can_be_hit() and t.side != u.side and u.distance_to(t) <= u.attack_range:
		return t
	var l := u.lock_target
	if l != null and l.can_be_hit() and l.side != u.side and u.distance_to(l) <= u.attack_range:
		return l
	return select_attack_target(u, units)


## 移动目标：挑衅目标存活且确实能靠近时优先；其次锁定目标；否则忽略。
func _select_move_target(u: BattleUnit) -> BattleUnit:
	var t := u.taunt_target
	if t != null and t.can_be_hit() and t.side != u.side:
		if u.distance_to(t) <= u.attack_range:
			return t
		var step := _choose_step(u, t)
		if step != Vector2i(u.x, u.y):
			return t
	var l := u.lock_target
	if l != null and l.can_be_hit() and l.side != u.side:
		if u.distance_to(l) <= u.attack_range:
			return l
		var step2 := _choose_step(u, l)
		if step2 != Vector2i(u.x, u.y):
			return l
	return select_move_target(u, units)


## 公开：请求让 u 在下一次完整普攻结束后多打 1 下（只记标记；多打期间的新请求丢弃）。
func request_extra_attack(u: BattleUnit) -> void:
	if u == null or _in_extra_attack:
		return
	_extra_pending[u] = true


## 公开：当前是否正在结算“多打的那一下”（按次数触发的效果只数正常普攻）。
func is_extra_attack() -> bool:
	return _in_extra_attack


## 公开：闪避几率（各规则最大值；默认 0）。
func dodge_chance(attacker: BattleUnit, target: BattleUnit) -> float:
	var chance := 0.0
	for r: BattleRule in rules.duplicate():
		chance = maxf(chance, r.dodge_chance(self, attacker, target))
	return chance


## 公开：额外射 1 箭。伤害 = 普攻伤害 × pct × scale（只取整一次，最少 1），
## 过各规则 modify_basic_damage 后走 deal_damage；不回法力、不触发 on_attack/after_attack、
## 不能被躲、不增加 attack_seq；结束后还原 last_basic_crit 与 in_arrow。
func shoot_arrow(shooter: BattleUnit, target: BattleUnit, pct: float, scale: float = 1.0) -> int:
	if shooter == null or target == null or not target.can_be_hit():
		return 0
	var prev_crit := last_basic_crit
	var prev_in_arrow := in_arrow
	in_arrow = true
	var base: int = compute_basic_damage(shooter, target)
	var dmg := maxi(1, int(round(float(base) * pct * scale)))
	for r: BattleRule in rules.duplicate():
		dmg = r.modify_basic_damage(self, shooter, target, dmg)
	var dealt := 0
	if dmg > 0 and target.is_alive():
		dealt = deal_damage(shooter, target, dmg)
	# 猎印：射手带 SKL_015 时，箭打中活着的目标也要标记。
	for r2: BattleRule in rules.duplicate():
		if r2 is HumanRules:
			(r2 as HumanRules).apply_hunter_mark(self, shooter, target)
	_emit("on_arrow_fired", {
		"units": units, "owner": shooter, "attacker": shooter, "target": target,
		"amount": dealt, "crit": last_basic_crit, "pct": pct, "scale": scale,
	})
	last_basic_crit = prev_crit
	in_arrow = prev_in_arrow
	return dealt


func _attack(attacker: BattleUnit, target: BattleUnit) -> void:
	_attack_body(attacker, target)
	if _in_extra_attack:
		return
	if bool(_extra_pending.get(attacker, false)):
		_extra_pending.erase(attacker)
		if attacker != null and attacker.is_alive():
			var extra_target: BattleUnit = _select_attack_target(attacker)
			if extra_target != null:
				_in_extra_attack = true
				_attack_body(attacker, extra_target)
				_in_extra_attack = false


func _attack_body(attacker: BattleUnit, target: BattleUnit) -> void:
	if not attacker.no_mana_gain:
		attacker.mana = mini(attacker.max_mana, attacker.mana + MANA_ON_ATTACK)
	if not target.no_mana_gain:
		target.mana = mini(target.max_mana, target.mana + MANA_ON_HURT)
	var dodge := dodge_chance(attacker, target)
	if dodge > 0.0 and rng.randf() < dodge:
		_emit("on_dodge", {"units": units, "owner": target, "attacker": attacker, "target": target})
		for r: BattleRule in rules.duplicate():
			r.after_attack_dodged(self, attacker, target)
		attacker.attack_seq += 1
		return
	_emit("on_attack", {"units": units, "owner": attacker, "attacker": attacker, "target": target})
	for r: BattleRule in rules.duplicate():
		r.on_attack(self, attacker, target)
	var dealt := 0
	if target.is_alive():
		var dmg: int = _compute_damage(attacker, target)
		var was_crit := last_basic_crit
		for r: BattleRule in rules.duplicate():
			dmg = r.modify_basic_damage(self, attacker, target, dmg)
		if dmg > 0:
			dealt = deal_damage(attacker, target, dmg)
		if was_crit:
			for r: BattleRule in rules.duplicate():
				r.on_crit(self, attacker, target, true)
	for r: BattleRule in rules.duplicate():
		r.after_attack(self, attacker, target, dealt)
	attacker.attack_seq += 1


## 统一伤害入口：扣血、统计、发 on_damage_dealt / on_hurt；归零走统一死亡流程。
## 返回实际造成的 HP 伤害（护盾吸收不算）。
func deal_damage(src: Variant, target: BattleUnit, amount: int) -> int:
	if target == null or not target.can_be_hit():
		return 0
	var dmg := maxi(0, amount)
	if dmg <= 0:
		return 0
	for r: BattleRule in rules.duplicate():
		dmg = r.modify_damage(self, src, target, dmg)
		if dmg <= 0:
			return 0
	var hp_before := target.hp
	var dealt := target.take_damage(dmg)
	var actual_loss := hp_before - target.hp
	var attacker: BattleUnit = src if src is BattleUnit else null
	if attacker != null:
		attacker.damage_dealt += dealt
	target.damage_taken += dealt
	_emit("on_damage_dealt", {
		"units": units, "owner": attacker if attacker != null else target,
		"attacker": attacker, "target": target, "amount": dealt,
	})
	_emit("on_hurt", {
		"units": units, "owner": target, "attacker": attacker,
		"target": target, "amount": dealt,
	})
	if attacker != null and attacker.lifesteal > 0.0 and attacker.is_alive() and actual_loss > 0:
		heal(attacker, attacker, maxi(1, int(round(float(actual_loss) * attacker.lifesteal))))
	if target.hp <= 0:
		target.state = BattleUnit.State.DEAD
		_handle_death(target, attacker)
	notify_after_damage(attacker, target, actual_loss)
	return dealt


## 诅咒、反噬、献血、反伤先过一遍 block_loss（条款「免赔额」），在护盾之前。
func loss_after_block(u: BattleUnit, amount: int) -> int:
	var left := amount
	for r: BattleRule in rules:
		if left <= 0:
			return 0
		left = r.block_loss(self, u, left)
	return maxi(0, left)


## 诅咒/持续伤害专用入口：无视护甲、不走 modify_damage（不被守卫承担/不给誓言），
## 护盾可挡；统计归最后施加者，吸血按实际扣血，不触发 on_attack / after_attack。
func deal_curse_damage(src: BattleUnit, target: BattleUnit, amount: int) -> int:
	if target == null or not target.can_be_hit() or amount <= 0:
		return 0
	amount = loss_after_block(target, amount)
	if amount <= 0:
		return 0
	var hp_before := target.hp
	target.take_damage(amount)
	var actual_loss := hp_before - target.hp
	if actual_loss > 0:
		if src != null:
			src.damage_dealt += actual_loss
		target.damage_taken += actual_loss
	_emit("on_damage_dealt", {
		"units": units, "owner": src if src != null else target,
		"attacker": src, "target": target, "amount": actual_loss, "source": "curse",
	})
	_emit("on_hurt", {
		"units": units, "owner": target, "attacker": src,
		"target": target, "amount": actual_loss, "source": "curse",
	})
	if src != null and src.is_alive() and src.lifesteal > 0.0 and actual_loss > 0:
		heal(src, src, maxi(1, int(round(float(actual_loss) * src.lifesteal))))
	if target.hp <= 0:
		target.state = BattleUnit.State.DEAD
		_handle_death(target, src)
	notify_after_damage(src, target, actual_loss)
	return actual_loss


func deal_reflect_damage(src: BattleUnit, target: BattleUnit, amount: int) -> int:
	if target == null or not target.can_be_hit() or amount <= 0:
		return 0
	amount = loss_after_block(target, amount)
	if amount <= 0:
		return 0
	var dealt := target.take_damage(amount)
	if dealt > 0:
		if src != null:
			src.damage_dealt += dealt
		target.damage_taken += dealt
	if target.hp <= 0:
		target.state = BattleUnit.State.DEAD
		_handle_death(target, src)
	return dealt


func notify_after_damage(src: BattleUnit, target: BattleUnit, actual_loss: int) -> void:
	if actual_loss <= 0:
		return
	for r: BattleRule in rules.duplicate():
		r.after_damage(self, src, target, actual_loss)


## 技能伤害倍率：u.skill_amp（含法杖/特长等）+ 规则临时加算（恶魔2档/血祭杖/血焰等）相加后统一乘。
func skill_damage_multiplier(u: BattleUnit, extra_bonus: float = 0.0) -> float:
	if u == null:
		return maxf(0.0, 1.0 + extra_bonus)
	var mult := float(u.skill_amp) + extra_bonus
	for r: BattleRule in rules.duplicate():
		mult += r.skill_damage_bonus(self, u)
	return maxf(0.0, mult)


func notify_skill_hit(caster: BattleUnit, target: BattleUnit, dealt: int = 0) -> void:
	if caster == null or target == null:
		return
	for r: BattleRule in rules.duplicate():
		r.after_skill_hit(self, caster, target, dealt)


func deal_skill_damage(caster: BattleUnit, target: BattleUnit, amount: int, trigger_hit: bool = true, is_splash: bool = false) -> int:
	if target == null or not target.can_be_hit() or amount <= 0:
		return 0
	var final_amount := amount
	var scale := cast_scale(caster)
	if absf(_cast_crit_mult - 1.0) > 1e-9 or absf(scale - 1.0) > 1e-9:
		final_amount = maxi(1, int(round(float(amount) * _cast_crit_mult * scale)))
	var dealt := deal_damage(caster, target, final_amount)
	if trigger_hit and caster != null:
		notify_skill_hit(caster, target, dealt)
	if _cast_skill_crit and caster != null:
		for r: BattleRule in rules.duplicate():
			r.on_crit(self, caster, target, false)
	for r: BattleRule in rules.duplicate():
		r.after_skill_damage(self, caster, target, dealt, is_splash)
	return dealt


## 统一死亡流程：每次倒下只处理一次。
## before_death（可拦截，如分裂）→ on_death 钩子 → 原有 on_death 事件。
func _handle_death(u: BattleUnit, src: Variant) -> void:
	if u == null or _death_done.has(u) or u.is_alive():
		return
	_death_done[u] = true
	u.state = BattleUnit.State.DEAD
	# 锁定持续到目标倒下：清掉所有指向该单位的锁定。
	for o: BattleUnit in units:
		if o != null and o.lock_target == u:
			o.lock_target = null
	u.lock_target = null
	for r: BattleRule in rules.duplicate():
		r.on_death_pre(self, u, src)
	for r: BattleRule in rules.duplicate():
		if r.before_death(self, u, src):
			return
	for r: BattleRule in rules.duplicate():
		r.on_death(self, u, src)
	_emit("on_death", {"units": units, "owner": u, "attacker": src, "target": u})
	# 立即复生（delay=0，例如守墓人提灯）：在死亡事件之后本 tick 内完成。
	_settle_due_revive(u)


func _resolve_cast(u: BattleUnit) -> void:
	# 骨架实现：对射程内最近敌人造成 2×攻击的伤害，然后清蓝回待机。
	u.state = BattleUnit.State.IDLE
	u.mana = 0
	var target: BattleUnit = select_move_target(u, units)
	for r: BattleRule in rules.duplicate():
		r.on_cast_start(self, u)
	_emit("on_cast", {"units": units, "owner": u, "caster": u, "target": target})
	_execute_cast_skill(u, target)
	# 正常施法全部结算完后调用一次 after_cast（连放只在这里触发，不会递归）。
	for r: BattleRule in rules.duplicate():
		r.after_cast(self, u)
	# 连放全部结束：通知规则关闭本次施法窗口。
	for r2: BattleRule in rules.duplicate():
		r2.after_cast_end(self, u)


## 判技能暴击 → 走各规则 on_cast → 默认 2 倍伤害。正常施法与连放（recast）共用。
func _execute_cast_skill(u: BattleUnit, target: BattleUnit) -> void:
	# 技能暴击（会心法典）：每次施法只判定一次；只有携带者消耗随机数。
	_cast_crit_mult = 1.0
	_cast_skill_crit = false
	for r: BattleRule in rules.duplicate():
		var info: Dictionary = r.skill_cast_crit(self, u)
		if bool(info.get("active", false)):
			_cast_skill_crit = bool(info.get("crit", false))
			_cast_crit_mult = float(info.get("mult", 1.0))
			break
	var handled := false
	for r: BattleRule in rules.duplicate():
		if r.on_cast(self, u):
			handled = true
			break
	if not handled and target != null and target.is_alive():
		deal_skill_damage(u, target, maxi(1, u.atk * 2))
	_cast_crit_mult = 1.0
	_cast_skill_crit = false


## 公开：连放（recast）：不清法力、不调用 on_cast_start、不发 on_cast 事件；
## 重新选目标、重新判一次技能暴击、执行技能，最后发 on_chain_cast 给界面。
func recast(u: BattleUnit, scale: float) -> void:
	if u == null or not u.is_alive():
		return
	var target: BattleUnit = select_move_target(u, units)
	_recast_scale[u] = scale
	_execute_cast_skill(u, target)
	_recast_scale.erase(u)
	_emit("on_chain_cast", {
		"units": units, "owner": u, "caster": u, "target": target, "scale": scale,
	})


## 公开：正在连放的施法者返回 scale，其他情况返回 1.0。
func cast_scale(u: BattleUnit) -> float:
	if u == null:
		return 1.0
	return float(_recast_scale.get(u, 1.0))


## 公开：反噬入口：先扣护盾，再扣生命（最少留 1），返回实际扣掉的生命。
## 不走 deal_damage / pay_blood：不回法力、不给誓言、不能被分担、不计受伤统计、不触发 after_damage。
func apply_backlash(u: BattleUnit, amount: int) -> int:
	if u == null or not u.is_alive() or amount <= 0:
		return 0
	var was_low := u.hp * 2 < u.max_hp
	var unblocked := loss_after_block(u, amount)
	var absorbed := mini(u.shield, unblocked)
	u.shield -= absorbed
	var remaining := unblocked - absorbed
	var hp_loss := mini(remaining, maxi(0, u.hp - 1))
	u.hp -= hp_loss
	if not was_low and u.hp * 2 < u.max_hp:
		# 与献血一致：防止 HumanRules 骑士援护把这个血线误当成受击触发。
		u.set_meta("blood_no_knight_aid", true)
	for r: BattleRule in rules.duplicate():
		r.on_backlash(self, u, hp_loss, absorbed)
	_emit("on_backlash", {
		"units": units, "unit": u, "owner": u, "amount": hp_loss,
		"hp_loss": hp_loss, "absorbed": absorbed, "requested": amount,
	})
	return hp_loss


## 公开接口：外部系统（EffectResolver DOT 等）结算后，立刻让 sim 处理 hp=0 的死亡/复生排队。
func process_pending_deaths() -> void:
	_scan_deaths()


## 扫描 hp 归零但尚未走死亡流程的单位（例如 DOT 致死）。
func _scan_deaths() -> void:
	for u: BattleUnit in units.duplicate():
		if u == null or u.is_alive() or _death_done.has(u):
			continue
		u.state = BattleUnit.State.DEAD
		_handle_death(u, null)


## 寻找离 origin 最近的空格（固定环形扫描顺序，保证确定性）；无空格返回 (-1, -1)。
func _nearest_free_cell(u: BattleUnit, origin: Vector2i) -> Vector2i:
	var max_r := maxi(bounds.size.x, bounds.size.y) + 2
	for r in range(0, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var nx := origin.x + dx
				var ny := origin.y + dy
				if can_occupy(u, nx, ny):
					return Vector2i(nx, ny)
	return Vector2i(-1, -1)


func _place_unit_near(u: BattleUnit, origin: Vector2i) -> bool:
	var cell := _nearest_free_cell(u, origin)
	if cell.x < 0:
		return false
	u.x = cell.x
	u.y = cell.y
	return true


func _settle_revives() -> void:
	var i := 0
	while i < _revives.size():
		var e: Dictionary = _revives[i]
		if int(e.get("at_tick", 0)) > tick:
			i += 1
			continue
		var u: BattleUnit = e.get("unit", null)
		if u == null or u.is_alive():
			_revives.remove_at(i)
			continue
		if not _place_unit_near(u, Vector2i(e.get("origin", Vector2i(u.x, u.y)))):
			i += 1
			continue
		_revives.remove_at(i)
		_perform_revive(u, float(e.get("pct", 0.5)))


## 本 tick 已到期（delay=0）的某个单位复生；无空格则继续留在队列。
func _settle_due_revive(u: BattleUnit) -> void:
	for i in _revives.size():
		var e: Dictionary = _revives[i]
		if e.get("unit", null) != u:
			continue
		if int(e.get("at_tick", 0)) > tick:
			return
		if not _place_unit_near(u, Vector2i(e.get("origin", Vector2i(u.x, u.y)))):
			return
		_revives.remove_at(i)
		_perform_revive(u, float(e.get("pct", 0.5)))
		return


func _settle_spawns() -> void:
	var i := 0
	while i < _spawns.size():
		var e: Dictionary = _spawns[i]
		var u: BattleUnit = e.get("unit", null)
		if u == null:
			_spawns.remove_at(i)
			continue
		if not _place_unit_near(u, Vector2i(e.get("origin", Vector2i(u.x, u.y)))):
			i += 1
			continue
		_spawns.remove_at(i)
		u.state = BattleUnit.State.IDLE
		_death_done.erase(u)
		units.append(u)
		var parent: BattleUnit = e.get("parent", null)
		for r: BattleRule in rules.duplicate():
			r.on_spawn(self, u, parent)
		if u.start_max_hp <= 0:
			u.start_max_hp = u.max_hp
		if u.start_atk <= 0:
			u.start_atk = u.atk
		_emit("on_spawn", {"units": units, "owner": u, "unit": u, "parent": parent})


func _perform_revive(u: BattleUnit, pct: float) -> void:
	_death_done.erase(u)
	u.state = BattleUnit.State.IDLE
	u.mana = 0
	u.cast_cd = 0
	u.atk_cd = 0.0
	u.move_cd = 0
	var base_hp := u.start_max_hp if u.start_max_hp > 0 else u.max_hp
	var desired_hp := maxi(1, int(round(float(base_hp) * pct)))
	u.hp = desired_hp
	for r: BattleRule in rules.duplicate():
		r.on_revive(self, u)
	u.hp = clampi(desired_hp, 1, maxi(1, u.max_hp))
	_emit("on_revive", {"units": units, "owner": u, "unit": u, "target": u})


func _compute_damage(attacker: BattleUnit, target: BattleUnit) -> int:
	return compute_basic_damage(attacker, target)


## 公开：普攻伤害公式（含暴击；每次调用消耗一次固定随机源，与普攻一致）。
## use_crit_hooks=false 时（如战帮冲锋）不询问规则的暴击覆盖/暴击伤害加成，只按暴击率随机。
func compute_basic_damage(attacker: BattleUnit, target: BattleUnit, use_crit_hooks: bool = true) -> int:
	var cc := attacker.crit_chance if attacker.crit_chance >= 0.0 else CRIT_CHANCE
	var roll := rng.randf()
	var crit := roll < cc
	if use_crit_hooks:
		var override := -1
		for r: BattleRule in rules.duplicate():
			var ov := r.override_crit(self, attacker, target)
			if ov == 1:
				override = 1
			elif ov == 0 and override != 1:
				override = 0
		if override == 1:
			crit = true
		elif override == 0:
			crit = false
	last_basic_crit = crit
	var crit_mult := 1.0
	if crit:
		crit_mult = CRIT_MULT
		if use_crit_hooks:
			for r: BattleRule in rules.duplicate():
				crit_mult += r.crit_damage_bonus(self, attacker, target)
	var raw := raw_damage(float(attacker.atk), float(target.defense), attacker.amp_mult, crit_mult)
	return maxi(1, int(round(raw)))


## 纯函数伤害公式（不含随机，便于单测）：攻击区 × 增伤区 × 暴击区 × 抗性区。
static func raw_damage(atk: float, defense: float, amp: float, crit_mult: float) -> float:
	var resist := 1.0 - defense / (defense + ARMOR_K)
	return maxf(0.0, atk * amp * crit_mult * resist)


## 攻击目标 = 射程内最近的敌人（同距按最低血量、再按 id 固定顺序）。
static func select_attack_target(u: BattleUnit, all: Array) -> BattleUnit:
	var best: BattleUnit = null
	var best_d := 1 << 30
	var best_hp := 1 << 30
	for e: BattleUnit in all:
		if e.side == u.side or not e.can_be_hit():
			continue
		var d := u.distance_to(e)
		if d > u.attack_range:
			continue
		if d < best_d or (d == best_d and e.hp < best_hp):
			best = e
			best_d = d
			best_hp = e.hp
	return best


## 移动目标 = 全场最近的敌人。
static func select_move_target(u: BattleUnit, all: Array) -> BattleUnit:
	var best: BattleUnit = null
	var best_d := 1 << 30
	var best_hp := 1 << 30
	for e: BattleUnit in all:
		if e.side == u.side or not e.can_be_hit():
			continue
		var d := u.distance_to(e)
		if d < best_d or (d == best_d and e.hp < best_hp):
			best = e
			best_d = d
			best_hp = e.hp
	return best
