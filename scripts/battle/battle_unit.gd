class_name BattleUnit
extends RefCounted
## 战斗单位数据结构（扁平化，全程整数/网格坐标）。
## 对应策划案第十章「2. 棋子数据结构」。

enum State { IDLE, MOVE, ATTACK, CAST, DEAD }

var id: String = ""
var side: int = 0            ## 0 = 玩家（左），1 = 敌方（右）
var job: String = ""         ## 职业
var star: int = 1

var max_hp: int = 1
var hp: int = 1
## 护盾：受伤先扣护盾，再扣 HP；不改变 max_hp。
var shield: int = 0
var atk: int = 0
var defense: int = 0
var amp_mult: float = 1.0    ## 增伤乘区（默认 1.0）

var atk_speed: float = 10.0   ## 每 N tick 攻击一次（支持小数，如 +7% 攻速）
var attack_range: int = 1    ## 射程（格，切比雪夫）
var move_ticks: int = 3      ## 每 N tick 走一格

var max_mana: int = 100
var mana: int = 0
## 每 tick（0.1s）自然回蓝；小数部分累计在 mana_regen_acc，满 1 点入账。
var mana_regen: float = 0.0
var mana_regen_acc: float = 0.0
var cast_time: int = 3       ## 施法前摇 tick
var cast_cd: int = 0
var skill_id: String = ""

## 装备栏（装备 id，最多 3 件）；战斗中复制的幼体继承同一份 id 列表。
var equips: Array[String] = []
## 符文工坊：装备 id -> 符文多算的件数（战斗内临时字段，不进存档、不进 to_dict）。
var rune_extra: Dictionary = {}
## 是否战斗中生成（分裂幼体等）：不占人口、不计羁绊、不进棋盘快照。
var summoned: bool = false
## 战帮杂兵（哥布林）：倒下不算阵亡（群葬坑除外）；不占人口/不算羁绊/不进快照。
var is_token: bool = false
## 技能伤害倍率（法杖等技能伤害 % 乘区，默认 1.0）。
var skill_amp: float = 1.0
## 暴击率（<0 = 使用 BattleSim.CRIT_CHANCE 原常量）。
var crit_chance: float = -1.0
## 造成伤害转生命比例（0 = 无）。
var lifesteal: float = 0.0
## 被挑衅目标与到期 tick（<= tick 失效）。
var taunt_target: BattleUnit = null
var taunt_until: int = 0
## 狩猎锁定目标（HuntRules 写入；为空时选目标与原逻辑完全一致，不影响嘲讽优先级）。
var lock_target: BattleUnit = null
## 猎王之牙：击杀后下一次行动立刻再普攻一下（由 BattleSim 在行动后消费）。
var extra_attack_ready: bool = false
## 狩猎跳跃瞬移序号（表现层据此跳过走路动画）。
var jump_seq: int = 0
## 刺客跳在空中：不能行动，也打不到（HuntRules 起跳时打开、落地时关掉）。
var airborne: bool = false
## 本场通过规则叠加的最大生命 / 跨场永久最大生命（战吼 / 巨人之血）。
var stacked_hp: int = 0
var perm_hp: int = 0
var perm_hp_relic: int = 0
## 事件代价：他下一次上场时开战生命少百分之几、不能放技能。跟着角色走，真的打过一场才清掉。
var next_hp_cut: int = 0
var next_silence: bool = false
## 本场不能放技能（EventRules 开战时按 next_silence 写入，不进存档）。
var silenced: bool = false
## 变身/法术期间禁止回法力（自然、普攻、受击、装备都不回）。
var no_mana_gain: bool = false
## 开战时数值快照（所有“按开战数值 x%”效果的基准）；0 = 尚未记录。
var start_max_hp: int = 0
var start_atk: int = 0
## 本场剩余可复生次数。
var revives_left: int = 0

## 本场战斗统计（右侧伤害面板 / 单位信息用）。
var damage_dealt: int = 0    ## 造成的总伤害
var damage_taken: int = 0    ## 承受的总伤害

var x: int = 0
var y: int = 0
var state: int = State.IDLE
var atk_cd: float = 0.0
var move_cd: int = 0
## 占地 N×N 格：(x, y) 是左上格。普通单位 1；Boss 2 或 3（原始 128/256 怪物不降采样）。
var footprint: int = 1

## 表现层用：每次真正攻击/移动/施法时 +1，避免状态持续时动画只播一次。
var attack_seq: int = 0
var move_seq: int = 0
var cast_seq: int = 0


func _init(p_id: String = "", p_side: int = 0) -> void:
	id = p_id
	side = p_side


## 从数据行（角色表/怪物表导出的一行）构建单位。
static func from_row(row: Dictionary, p_side: int, px: int, py: int) -> BattleUnit:
	var u := BattleUnit.new(str(row.get("id", "unit")), p_side)
	u.max_hp = int(row.get("hp", 1))
	u.hp = u.max_hp
	u.atk = int(row.get("atk", 0))
	u.defense = int(row.get("def", 0))
	u.atk_speed = float(row.get("atk_speed", 10))
	u.attack_range = int(row.get("range", 1))
	u.max_mana = int(row.get("mana", 0))
	u.mana_regen = float(row.get("mana_regen", 0.0))
	u.skill_id = str(row.get("skill_id", ""))
	u.x = px
	u.y = py
	u.footprint = maxi(1, int(row.get("footprint", 1)))
	return u


func is_alive() -> bool:
	return hp > 0


## 能不能被选为目标、被伤到。挑敌人、算范围伤害统一用这个。
func can_be_hit() -> bool:
	return hp > 0 and not airborne


## 符文工坊统一计数：真实件数 + 符文多算的件数（绝不真的往 equips 里加第二件）。
func eqp_count(eqp_id: String) -> int:
	return equips.count(eqp_id) + int(rune_extra.get(eqp_id, 0))


## 符文工坊：该装备符文多算的件数（未翻倍为 0）。
func eqp_extra(eqp_id: String) -> int:
	return int(rune_extra.get(eqp_id, 0))


## 受伤：先扣 shield，再扣 HP；返回实际 HP 伤害（护盾吸收不算 HP 伤害）。
func take_damage(amount: int) -> int:
	var remaining := maxi(0, amount)
	if shield > 0:
		var absorbed := mini(shield, remaining)
		shield -= absorbed
		remaining -= absorbed
	hp = maxi(0, hp - remaining)
	if hp == 0:
		state = State.DEAD
	return remaining


## 占用的格子范围（(x, y) 为左上格）。
func cell_rect() -> Rect2i:
	return Rect2i(x, y, footprint, footprint)


## 占位感知的切比雪夫距离：两块占地之间的格数（相邻 = 1，重叠 = 0）。
static func rect_distance(a: Rect2i, b: Rect2i) -> int:
	var dx := maxi(a.position.x - b.end.x, b.position.x - a.end.x)
	var dy := maxi(a.position.y - b.end.y, b.position.y - a.end.y)
	return maxi(0, 1 + maxi(dx, dy))


func distance_to(other: BattleUnit) -> int:
	return rect_distance(cell_rect(), other.cell_rect())


## 朝目标移动一格的落点（不修改自身）；bounds 尺寸非 0 时限制在棋盘内。
## 默认先 x 后 y（y_first 反过来），多格 Boss 也只挪 1 格。
func next_step(target: BattleUnit, bounds: Rect2i = Rect2i(), y_first: bool = false) -> Vector2i:
	var a := cell_rect()
	var b := target.cell_rect()
	var nx := x
	var ny := y
	var dx := 0
	var dy := 0
	if a.end.x <= b.position.x:
		dx = 1
	elif a.position.x >= b.end.x:
		dx = -1
	if a.end.y <= b.position.y:
		dy = 1
	elif a.position.y >= b.end.y:
		dy = -1
	if y_first:
		if dy != 0:
			ny += dy
		elif dx != 0:
			nx += dx
	else:
		if dx != 0:
			nx += dx
		elif dy != 0:
			ny += dy
	if bounds.size != Vector2i.ZERO:
		nx = clampi(nx, bounds.position.x, bounds.end.x - footprint)
		ny = clampi(ny, bounds.position.y, bounds.end.y - footprint)
	return Vector2i(nx, ny)


## 朝目标移动一格；返回是否真的移动（被棋盘边界卡住时返回 false）。
func step_toward(target: BattleUnit, bounds: Rect2i = Rect2i()) -> bool:
	var n := next_step(target, bounds)
	if n == Vector2i(x, y):
		return false
	x = n.x
	y = n.y
	return true


## 存档用：把战斗单位压成 JSON 安全的字典（不含场景节点/贴图）。
func to_dict() -> Dictionary:
	return {
		"id": id,
		"side": side,
		"job": job,
		"star": star,
		"max_hp": max_hp,
		"hp": hp,
		"shield": shield,
		"atk": atk,
		"defense": defense,
		"amp_mult": amp_mult,
		"atk_speed": atk_speed,
		"attack_range": attack_range,
		"move_ticks": move_ticks,
		"max_mana": max_mana,
		"mana": mana,
		"mana_regen": mana_regen,
		"mana_regen_acc": mana_regen_acc,
		"cast_time": cast_time,
		"cast_cd": cast_cd,
		"skill_id": skill_id,
		"equips": equips.duplicate(),
		"summoned": summoned,
		"is_token": is_token,
		"skill_amp": skill_amp,
		"crit_chance": crit_chance,
		"lifesteal": lifesteal,
		"stacked_hp": stacked_hp,
		"perm_hp": perm_hp,
		"perm_hp_relic": perm_hp_relic,
		"next_hp_cut": next_hp_cut,
		"next_silence": next_silence,
		"start_max_hp": start_max_hp,
		"start_atk": start_atk,
		"revives_left": revives_left,
		"damage_dealt": damage_dealt,
		"damage_taken": damage_taken,
		"x": x,
		"y": y,
		"state": state,
		"atk_cd": atk_cd,
		"move_cd": move_cd,
		"footprint": footprint,
		"attack_seq": attack_seq,
		"move_seq": move_seq,
		"cast_seq": cast_seq,
	}


## 存档用：从 to_dict() 的结果重建单位。
static func from_dict(data: Dictionary) -> BattleUnit:
	var u := BattleUnit.new(str(data.get("id", "")), int(data.get("side", 0)))
	u.job = str(data.get("job", ""))
	u.star = int(data.get("star", 1))
	u.max_hp = int(data.get("max_hp", 1))
	u.hp = int(data.get("hp", u.max_hp))
	u.shield = maxi(0, int(data.get("shield", 0)))
	u.atk = int(data.get("atk", 0))
	u.defense = int(data.get("defense", 0))
	u.amp_mult = float(data.get("amp_mult", 1.0))
	u.atk_speed = float(data.get("atk_speed", 10.0))
	u.attack_range = int(data.get("attack_range", 1))
	u.move_ticks = int(data.get("move_ticks", 3))
	u.max_mana = int(data.get("max_mana", 100))
	u.mana = int(data.get("mana", 0))
	u.mana_regen = float(data.get("mana_regen", 0.0))
	u.mana_regen_acc = float(data.get("mana_regen_acc", 0.0))
	u.cast_time = int(data.get("cast_time", 3))
	u.cast_cd = int(data.get("cast_cd", 0))
	u.skill_id = str(data.get("skill_id", ""))
	u.equips.clear()
	var saved_equips: Variant = data.get("equips", [])
	if saved_equips is Array:
		for raw_eq: Variant in saved_equips:
			if u.equips.size() >= 3:
				break
			var eq_id := str(raw_eq).strip_edges()
			if eq_id != "":
				u.equips.append(eq_id)
	u.summoned = bool(data.get("summoned", false))
	u.is_token = bool(data.get("is_token", false))
	u.skill_amp = float(data.get("skill_amp", 1.0))
	u.crit_chance = float(data.get("crit_chance", -1.0))
	u.lifesteal = float(data.get("lifesteal", 0.0))
	u.stacked_hp = maxi(0, int(data.get("stacked_hp", 0)))
	u.perm_hp = maxi(0, int(data.get("perm_hp", 0)))
	u.perm_hp_relic = maxi(0, int(data.get("perm_hp_relic", 0)))
	u.next_hp_cut = maxi(0, int(data.get("next_hp_cut", 0)))
	u.next_silence = bool(data.get("next_silence", false))
	u.start_max_hp = int(data.get("start_max_hp", 0))
	u.start_atk = int(data.get("start_atk", 0))
	u.revives_left = maxi(0, int(data.get("revives_left", 0)))
	u.damage_dealt = int(data.get("damage_dealt", 0))
	u.damage_taken = int(data.get("damage_taken", 0))
	u.x = int(data.get("x", 0))
	u.y = int(data.get("y", 0))
	u.state = int(data.get("state", State.IDLE))
	u.atk_cd = float(data.get("atk_cd", 0.0))
	u.move_cd = int(data.get("move_cd", 0))
	u.footprint = maxi(1, int(data.get("footprint", 1)))
	u.attack_seq = int(data.get("attack_seq", 0))
	u.move_seq = int(data.get("move_seq", 0))
	u.cast_seq = int(data.get("cast_seq", 0))
	return u
