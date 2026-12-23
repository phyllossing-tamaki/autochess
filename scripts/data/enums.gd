class_name DataEnums
extends RefCounted
## 数据枚举与「字符串 → 枚举」映射。
## 表里存的是字符串（部分中文、部分英文 token），代码里用整数枚举，避免字符串魔法。
## 用法：DataEnums.rarity("普通") -> DataEnums.Rarity.COMMON（未知返回 -1）。

enum Rarity { COMMON, GOOD, EXCELLENT, HERO, LEGEND, MYTH }
enum Category { RACE, CLASS }
enum EquipRarity { BASIC, FINE, LEGEND, MYTH }
enum SkillType { DAMAGE, HEAL, SHIELD, AOE, DOT, BUFF, DEBUFF, CONTROL, SUMMON, UTILITY }
enum EffectKind { BUFF, DEBUFF, DAMAGE, HEAL, SHIELD, DOT, CONTROL, SUMMON, UTILITY }
enum EffectTarget { SELF, ALLY_SINGLE, ALLY_ALL, ENEMY_SINGLE, ENEMY_ALL, LOWEST_HP_ALLY, HIGHEST_ATK_ENEMY, ALL, ALLY_SHAPE, ENEMY_SHAPE }
enum EffectTrigger {
	PASSIVE, ON_CAST, ON_HIT, ON_HURT, ON_DEATH, ON_KILL,
	BATTLE_START, TURN_START, AURA,
	ON_ATTACK, ON_DAMAGE_DEALT,
	ON_ROUND_START, ON_SHOP_REFRESH, ON_BUY, ON_SELL, ON_LEVEL_UP, ON_GOLD_GAIN, ON_NODE_ENTER,
	BEFORE_ROUND_INCOME, BEFORE_SHOP_REFRESH, BEFORE_BUY, BEFORE_SELL,
}
enum DurationUnit { TICK, ROUND, BATTLE, PERMANENT }
enum ItemTarget {
	SELF, ALLY_SINGLE, ALLY_ALL, ENEMY_SINGLE, ENEMY_ALL,
	LOWEST_HP_ALLY, HIGHEST_ATK_ENEMY, BOARD, SHOP, ANY,
}
enum UsePhase { PREPARE, BATTLE, SETTLE, ANY }
enum Stat { ATK, AP, DEF, HP, CRIT, AMP, RES, ATK_SPEED, MOVE_SPEED, MANA, MANA_REGEN, GOLD }
enum Op { ADD, MUL_FLAT, MUL_PCT, SET }
enum StackMode { NONE, REFRESH, STACK }
enum Keyword { NONE, BURN, SHIELD, COMBO, DEATHRATTLE, FRENZY, COMMAND, OVERLOAD, HUNT, VULNERABLE, SUSTAIN }
enum EventKind { ENHANCE, TRADE, RECRUIT, RISK, RULE, ADVENTURE, TRIAL }

const RARITY := {
	"普通": Rarity.COMMON, "common": Rarity.COMMON,
	"优秀": Rarity.GOOD, "good": Rarity.GOOD,
	"卓越": Rarity.EXCELLENT, "excellent": Rarity.EXCELLENT,
	"英雄": Rarity.HERO, "hero": Rarity.HERO,
	"传说": Rarity.LEGEND, "legend": Rarity.LEGEND, "legendary": Rarity.LEGEND,
	"神话": Rarity.MYTH, "myth": Rarity.MYTH, "mythic": Rarity.MYTH,
}

const CATEGORY := {
	"种族": Category.RACE, "race": Category.RACE,
	"职业": Category.CLASS, "class": Category.CLASS, "job": Category.CLASS,
}

const EQUIP_RARITY := {
	"基础": EquipRarity.BASIC, "basic": EquipRarity.BASIC,
	"优质": EquipRarity.FINE, "fine": EquipRarity.FINE,
	"传说": EquipRarity.LEGEND, "legend": EquipRarity.LEGEND,
	"神话": EquipRarity.MYTH, "myth": EquipRarity.MYTH,
}

const SKILL_TYPE := {
	"damage": SkillType.DAMAGE, "heal": SkillType.HEAL, "shield": SkillType.SHIELD,
	"aoe": SkillType.AOE, "dot": SkillType.DOT, "buff": SkillType.BUFF,
	"debuff": SkillType.DEBUFF, "control": SkillType.CONTROL, "summon": SkillType.SUMMON, "utility": SkillType.UTILITY,
}

const EFFECT_KIND := {
	"buff": EffectKind.BUFF, "debuff": EffectKind.DEBUFF, "damage": EffectKind.DAMAGE,
	"heal": EffectKind.HEAL, "shield": EffectKind.SHIELD, "dot": EffectKind.DOT,
	"control": EffectKind.CONTROL, "summon": EffectKind.SUMMON, "utility": EffectKind.UTILITY,
}

const EFFECT_TARGET := {
	"self": EffectTarget.SELF, "ally_single": EffectTarget.ALLY_SINGLE, "ally_all": EffectTarget.ALLY_ALL,
	"enemy_single": EffectTarget.ENEMY_SINGLE, "enemy_all": EffectTarget.ENEMY_ALL,
	"lowest_hp_ally": EffectTarget.LOWEST_HP_ALLY, "highest_atk_enemy": EffectTarget.HIGHEST_ATK_ENEMY, "all": EffectTarget.ALL,
	"ally_shape": EffectTarget.ALLY_SHAPE, "enemy_shape": EffectTarget.ENEMY_SHAPE,
}

const EFFECT_TRIGGER := {
	"passive": EffectTrigger.PASSIVE, "on_cast": EffectTrigger.ON_CAST, "on_hit": EffectTrigger.ON_HIT,
	"on_hurt": EffectTrigger.ON_HURT, "on_death": EffectTrigger.ON_DEATH, "on_kill": EffectTrigger.ON_KILL,
	"battle_start": EffectTrigger.BATTLE_START, "turn_start": EffectTrigger.TURN_START, "aura": EffectTrigger.AURA,
	"on_attack": EffectTrigger.ON_ATTACK, "on_damage_dealt": EffectTrigger.ON_DAMAGE_DEALT,
	"on_round_start": EffectTrigger.ON_ROUND_START, "on_shop_refresh": EffectTrigger.ON_SHOP_REFRESH,
	"on_buy": EffectTrigger.ON_BUY, "on_sell": EffectTrigger.ON_SELL,
	"on_level_up": EffectTrigger.ON_LEVEL_UP, "on_gold_gain": EffectTrigger.ON_GOLD_GAIN,
	"on_node_enter": EffectTrigger.ON_NODE_ENTER,
	"before_round_income": EffectTrigger.BEFORE_ROUND_INCOME, "before_shop_refresh": EffectTrigger.BEFORE_SHOP_REFRESH,
	"before_buy": EffectTrigger.BEFORE_BUY, "before_sell": EffectTrigger.BEFORE_SELL,
}

const DURATION_UNIT := {
	"tick": DurationUnit.TICK, "round": DurationUnit.ROUND,
	"battle": DurationUnit.BATTLE, "permanent": DurationUnit.PERMANENT,
}

const ITEM_TARGET := {
	"self": ItemTarget.SELF, "ally_single": ItemTarget.ALLY_SINGLE, "ally_all": ItemTarget.ALLY_ALL,
	"enemy_single": ItemTarget.ENEMY_SINGLE, "enemy_all": ItemTarget.ENEMY_ALL,
	"lowest_hp_ally": ItemTarget.LOWEST_HP_ALLY, "highest_atk_enemy": ItemTarget.HIGHEST_ATK_ENEMY,
	"board": ItemTarget.BOARD, "shop": ItemTarget.SHOP, "any": ItemTarget.ANY,
}

const USE_PHASE := {
	"prepare": UsePhase.PREPARE, "battle": UsePhase.BATTLE,
	"settle": UsePhase.SETTLE, "any": UsePhase.ANY,
}

const STAT := {
	"atk": Stat.ATK, "ap": Stat.AP, "def": Stat.DEF, "hp": Stat.HP, "crit": Stat.CRIT,
	"amp": Stat.AMP, "res": Stat.RES, "atk_speed": Stat.ATK_SPEED, "move_speed": Stat.MOVE_SPEED,
	"mana": Stat.MANA, "mana_regen": Stat.MANA_REGEN, "gold": Stat.GOLD,
}

const OP := {
	"add": Op.ADD, "mul_flat": Op.MUL_FLAT, "mul_pct": Op.MUL_PCT, "set": Op.SET,
}

const STACK_MODE := {
	"none": StackMode.NONE, "refresh": StackMode.REFRESH, "stack": StackMode.STACK,
}

## 关键词（BD 构筑主轴；8 核心 + 2 候选，阶段 1 先用 灼烧/护盾/连击）
const KEYWORD := {
	"灼烧": Keyword.BURN, "burn": Keyword.BURN,
	"护盾": Keyword.SHIELD, "shield": Keyword.SHIELD,
	"连击": Keyword.COMBO, "combo": Keyword.COMBO,
	"亡语": Keyword.DEATHRATTLE, "deathrattle": Keyword.DEATHRATTLE,
	"狂怒": Keyword.FRENZY, "frenzy": Keyword.FRENZY,
	"号令": Keyword.COMMAND, "command": Keyword.COMMAND,
	"过载": Keyword.OVERLOAD, "overload": Keyword.OVERLOAD,
	"猎杀": Keyword.HUNT, "hunt": Keyword.HUNT,
	"易伤": Keyword.VULNERABLE, "vulnerable": Keyword.VULNERABLE,
	"续航": Keyword.SUSTAIN, "sustain": Keyword.SUSTAIN,
}

## 事件分类（BD §5.5 推荐枚举）
const EVENT_KIND := {
	"强化": EventKind.ENHANCE, "enhance": EventKind.ENHANCE,
	"交易": EventKind.TRADE, "trade": EventKind.TRADE,
	"招募": EventKind.RECRUIT, "recruit": EventKind.RECRUIT,
	"风险": EventKind.RISK, "risk": EventKind.RISK,
	"规则": EventKind.RULE, "rule": EventKind.RULE,
	"奇遇": EventKind.ADVENTURE, "adventure": EventKind.ADVENTURE,
	"试炼": EventKind.TRIAL, "trial": EventKind.TRIAL,
}


static func _lookup(map: Dictionary, s: Variant) -> int:
	var key := str(s).strip_edges().to_lower()
	if map.has(key):
		return map[key]
	return map.get(str(s).strip_edges(), -1)


static func rarity(s: Variant) -> int:
	return _lookup(RARITY, s)

static func category(s: Variant) -> int:
	return _lookup(CATEGORY, s)

static func equip_rarity(s: Variant) -> int:
	return _lookup(EQUIP_RARITY, s)

static func skill_type(s: Variant) -> int:
	return _lookup(SKILL_TYPE, s)

static func effect_kind(s: Variant) -> int:
	return _lookup(EFFECT_KIND, s)

static func effect_target(s: Variant) -> int:
	return _lookup(EFFECT_TARGET, s)

static func effect_trigger(s: Variant) -> int:
	return _lookup(EFFECT_TRIGGER, s)

static func stat(s: Variant) -> int:
	return _lookup(STAT, s)

static func op(s: Variant) -> int:
	return _lookup(OP, s)


static func stack_mode(s: Variant) -> int:
	return _lookup(STACK_MODE, s)


static func duration_unit(s: Variant) -> int:
	return _lookup(DURATION_UNIT, s)


static func item_target(s: Variant) -> int:
	return _lookup(ITEM_TARGET, s)


static func use_phase(s: Variant) -> int:
	return _lookup(USE_PHASE, s)


static func keyword(s: Variant) -> int:
	return _lookup(KEYWORD, s)


static func event_kind(s: Variant) -> int:
	return _lookup(EVENT_KIND, s)
