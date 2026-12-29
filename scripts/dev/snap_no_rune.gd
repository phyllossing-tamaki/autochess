# -*- coding: utf-8 -*-
## 符文工坊改动前后的逐场基线：我方不凑矮人、战士、重甲羁绊，也不含改过技能或属性的角色。
## 一半对局给我方带装备（按种子轮换，覆盖除转职外的全部旧装备），用来查装备计数替换有没有改坏。
## 实现前后各跑一次，逐场逐字段必须完全一致。
## 运行：--headless --quit-after 12000 --path . -s res://scripts/dev/snap_no_rune.gd -- out=<输出路径>
extends SceneTree

const LegacyOrc = preload("res://scripts/dev/sim_legacy_orc.gd")
const LegacyHunt = preload("res://scripts/dev/sim_legacy_hunt.gd")
const LEGACY_MAGE_PATH := "res://scripts/dev/sim_legacy_mage.gd"
const LEGACY_ELF_PATH := "res://scripts/dev/sim_legacy_elf.gd"
const LEGACY_DWARF_PATH := "res://scripts/dev/sim_legacy_dwarf.gd"
const ARROW_RULE_PATH := "res://scripts/battle/rules/arrow_rules.gd"

const FOES6 := {
	"兽人": ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023", "CH_011"],
	"人族": ["CH_001", "CH_003", "CH_006", "CH_007", "CH_037", "CH_013"],
	"矮战": ["CH_015", "CH_005", "CH_025", "CH_013", "CH_018", "CH_001"],
	"刺野": ["CH_011", "CH_031", "CH_029", "CH_004", "CH_009", "CH_022"],
	"辅助": ["CH_007", "CH_023", "CH_024", "CH_037", "CH_001", "CH_006"],
	"恶魔": ["CH_016", "CH_008", "CH_026", "CH_032", "CH_033", "CH_001"],
}
const FOE_NAMES := ["兽人", "人族", "矮战", "刺野", "辅助", "恶魔"]
const MIRROR_NAME := "镜像"

## 我方 10 套：矮人、战士、重甲都不到 2 名，不含 CH_005 / 013 / 015。
const OUR_LINEUPS := [
	{"key": "undead6", "name": "6亡灵", "ids": ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021", "CH_028"]},
	{"key": "warband", "name": "兽人混编", "ids": ["CH_009", "CH_004", "CH_019", "CH_023", "CH_042", "CH_001"]},
	{"key": "hunt", "name": "猎群", "ids": ["CH_011", "CH_031", "CH_044", "CH_014", "CH_004", "CH_046"]},
	{"key": "nightmare", "name": "噩梦连杀", "ids": ["CH_045", "CH_031", "CH_011", "CH_004", "CH_001", "CH_007"]},
	{"key": "curse", "name": "诅咒蔓延", "ids": ["CH_016", "CH_008", "CH_033", "CH_001", "CH_006", "CH_007"]},
	{"key": "blood", "name": "血焰爆发", "ids": ["CH_041", "CH_026", "CH_033", "CH_032", "CH_001", "CH_037"]},
	{"key": "iron", "name": "铁壁反击", "ids": ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_040"]},
	{"key": "arcane", "name": "恶魔超载", "ids": ["CH_026", "CH_032", "CH_047", "CH_048", "CH_041", "CH_001"]},
	{"key": "arrow", "name": "箭雨标准", "ids": ["CH_030", "CH_002", "CH_050", "CH_048", "CH_014", "CH_040"]},
	{"key": "bear", "name": "巨熊守卫", "ids": ["CH_029", "CH_001", "CH_006", "CH_019", "CH_007", "CH_037"]},
]
## 不参与轮换的转职装备（会改羁绊人数）。
const SKIP_EQUIPS := ["EQP_031", "EQP_032", "EQP_034", "EQP_040", "EQP_042", "EQP_043", "EQP_053", "EQP_054", "EQP_059", "EQP_064", "EQP_065"]
const SEEDS := 12
const FM := 1.10

var _chars_rows: Array = []
var _effects: Array = []
var _synergies: Array = []
var _cb: Dictionary = {}
var _cli: Dictionary = {}


func _initialize() -> void:
	_chars_rows = RuleData.table("characters")
	_effects = RuleData.table("effects")
	_synergies = RuleData.table("synergies")
	for row: Variant in _chars_rows:
		if row is Dictionary:
			var d: Dictionary = row
			_cb[str(d.get("id", ""))] = d
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			var kv := a.split("=", true, 1)
			_cli[kv[0].strip_edges()] = kv[1].strip_edges()
	var out_path: String = str(_cli.get("out", "C:/Users/phyll/AppData/Local/Temp/opencode/snap_no_rune.json"))
	var legacy_mage: Script = null
	if ResourceLoader.exists(LEGACY_MAGE_PATH):
		legacy_mage = load(LEGACY_MAGE_PATH) as Script
	var legacy_elf: Script = null
	if ResourceLoader.exists(LEGACY_ELF_PATH):
		legacy_elf = load(LEGACY_ELF_PATH) as Script
	var legacy_dwarf: Script = null
	if ResourceLoader.exists(LEGACY_DWARF_PATH):
		legacy_dwarf = load(LEGACY_DWARF_PATH) as Script
	var arrow_script: Script = null
	if ResourceLoader.exists(ARROW_RULE_PATH):
		arrow_script = load(ARROW_RULE_PATH) as Script
	var fights: Array = []
	var wins0 := 0
	for lu: Dictionary in OUR_LINEUPS:
		var ids: Array = lu["ids"]
		var foe_keys: Array = FOE_NAMES.duplicate()
		foe_keys.append(MIRROR_NAME)
		for foe_key: String in foe_keys:
			var foe_ids: Array = ids if foe_key == MIRROR_NAME else (FOES6[foe_key] as Array)
			for seed: int in range(SEEDS):
				var r := _fight(ids, foe_ids, seed, legacy_mage, legacy_elf, arrow_script, legacy_dwarf)
				if int(r["winner"]) == 0:
					wins0 += 1
				fights.append({
					"lineup": str(lu["key"]), "foe": foe_key, "seed": seed,
					"winner": int(r["winner"]), "tick": int(r["tick"]),
					"hp0": int(r["hp0"]), "hp1": int(r["hp1"]),
					"dmg0": int(r["dmg0"]), "dmg1": int(r["dmg1"]),
				})
	var payload := {
		"arrow_loaded": arrow_script != null, "legacy_dwarf_loaded": legacy_dwarf != null,
		"fm": FM, "seeds": SEEDS, "fights": fights,
	}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		push_error("[snap_no_rune] cannot write %s" % out_path)
		quit(1)
		return
	f.store_string(JSON.stringify(payload, "", false))
	f.close()
	print("[snap_no_rune] fights=%d side0_wins=%d arrow_loaded=%s legacy_dwarf_loaded=%s -> %s" % [
		fights.size(), wins0, str(arrow_script != null), str(legacy_dwarf != null), out_path])
	quit(0)


func _build(ids: Array, side: int, seed: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7 + side
	var order := ids.duplicate()
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = r.randi_range(0, i)
		var tmp: Variant = order[i]
		order[i] = order[j]
		order[j] = tmp
	var out: Array = []
	var m := 0
	var g := 0
	for n: Variant in order:
		var cid := str(n)
		var row: Dictionary = _cb.get(cid, {})
		var x := 0
		var y := 0
		if int(row.get("range", 1)) <= 1:
			x = 3 - int(m / 4.0)
			y = m % 4
			m += 1
		else:
			x = int(g / 4.0)
			y = g % 4
			g += 1
		var u := BattleUnit.from_row(row, side, x if side == 0 else 7 - x, y)
		u.id = cid
		out.append(u)
	return out


## 每人 3 件，按种子轮换；seed 3、7、11 时第三件和第一件相同，覆盖同名多件。
func _give_equips(units: Array, seed: int) -> void:
	var pool: Array = []
	for i: int in range(1, 70):
		var eid := "EQP_%03d" % i
		if not SKIP_EQUIPS.has(eid):
			pool.append(eid)
	var k := seed * 11
	for u: BattleUnit in units:
		for j: int in 3:
			if j == 2 and seed % 4 == 3:
				u.equips.append(u.equips[0])
			else:
				u.equips.append(str(pool[(k * 7) % pool.size()]))
			k += 1


func _apply_synergies(res: EffectResolver, units: Array, legacy_dwarf: Script) -> void:
	if units.is_empty():
		return
	var rows: Array = _chars_rows
	if units[0] is BattleUnit and (units[0] as BattleUnit).side == 1:
		rows = LegacyHunt.legacy_character_rows(_chars_rows)
		if legacy_dwarf != null:
			rows = legacy_dwarf.call("legacy_character_rows", _chars_rows)
	for s: Dictionary in SynergyCalculator.active(units, _synergies, rows, []):
		var eid := str(s.get("effect_id", ""))
		if eid == "":
			continue
		res.apply(eid, "s%d:%s" % [units[0].side, str(s.get("id", ""))], {"units": units, "owner": units[0]})


func _fight(ids: Array, foe_ids: Array, seed: int, legacy_mage: Script, legacy_elf: Script, arrow_script: Script, legacy_dwarf: Script) -> Dictionary:
	var a := _build(ids, 0, seed)
	if seed % 2 == 1:
		_give_equips(a, seed)
	var b := _build(foe_ids, 1, seed)
	LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	if legacy_dwarf != null:
		legacy_dwarf.call("restore_old_stats", b, 1)
	for u: BattleUnit in b:
		u.max_hp = maxi(1, int(round(float(u.max_hp) * FM)))
		u.hp = u.max_hp
		u.atk = int(round(float(u.atk) * FM))
	LegacyHunt.freeze_old_hunt_side(b, _chars_rows, 1)
	if legacy_mage != null:
		legacy_mage.call("freeze_old_mage_side", b, _chars_rows, 1)
	if legacy_elf != null:
		legacy_elf.call("freeze_old_elf_side", b, _chars_rows, 1)
	if legacy_dwarf != null:
		legacy_dwarf.call("freeze_old_dwarf_side", b, _chars_rows, 1)
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(_effects)
	sim.resolver = res
	sim.rules.append(EquipRules.new())
	if legacy_dwarf != null:
		sim.rules.append(legacy_dwarf.call("make_rune_rule", true) as BattleRule)
	sim.rules.append(HumanRules.new())
	sim.rules.append(OathRules.new())
	sim.rules.append(VitalityRules.new())
	sim.rules.append(CurseRules.new())
	sim.rules.append(BloodRules.new())
	sim.rules.append(UndeadRules.new())
	sim.rules.append(RelicRules.new(sim.relics_by_side))
	sim.rules.append(LegacyOrc.make_orc_rule(true))
	var hunt_r := HuntRules.new()
	hunt_r.enabled = [true, false]
	sim.rules.append(hunt_r)
	if legacy_mage != null:
		var mage_r: Variant = legacy_mage.call("make_mage_rule", true)
		mage_r.call("set", "enabled", [true, false])
		sim.rules.append(mage_r as BattleRule)
	if arrow_script != null:
		var arrow_r: Variant = arrow_script.new()
		arrow_r.set("enabled", [true, false])
		sim.rules.append(arrow_r as BattleRule)
	_apply_synergies(res, a, legacy_dwarf)
	_apply_synergies(res, b, legacy_dwarf)
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u2: BattleUnit in order_units:
		sim.add_unit(u2)
	var winner := sim.run()
	var hp0 := 0
	var hp1 := 0
	var dmg0 := 0
	var dmg1 := 0
	for u3: BattleUnit in sim.units:
		if u3 == null:
			continue
		if u3.side == 0:
			hp0 += u3.hp
			dmg0 += u3.damage_dealt
		else:
			hp1 += u3.hp
			dmg1 += u3.damage_dealt
	return {"winner": winner, "tick": sim.tick, "hp0": hp0, "hp1": hp1, "dmg0": dmg0, "dmg1": dmg1}
