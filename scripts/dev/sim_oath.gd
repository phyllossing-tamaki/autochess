# -*- coding: utf-8 -*-
## 守誓 / 人族 / 叠生命 v0.4 原型对比模拟（全部走真实 BattleSim + 规则类）。
## 运行（默认 40 种子 × 6 对手，不带光环）：
##   tools\godot\Godot_v4.7-stable_win64_console.exe --headless --path . -s res://scripts/dev/sim_oath.gd -- part=all
## 可选参数 key=value：part=lineups|tiers|talents|vitality|guards|l6|gear|all，seeds=40，
##   fm_lineups / fm_tiers / fm_talents / fm_vitality / fm_guards / fm_l6 / fm_gear
extends SceneTree

const LegacyOrc = preload("res://scripts/dev/sim_legacy_orc.gd")
const LegacyHunt = preload("res://scripts/dev/sim_legacy_hunt.gd")
const LegacyMage = preload("res://scripts/dev/sim_legacy_mage.gd")
const LegacyElf = preload("res://scripts/dev/sim_legacy_elf.gd")
const LegacyDwarf = preload("res://scripts/dev/sim_legacy_dwarf.gd")

const FOES6 := {
	"兽人": ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023", "CH_011"],
	"人族": ["CH_001", "CH_003", "CH_006", "CH_007", "CH_037", "CH_013"],
	"矮战": ["CH_015", "CH_005", "CH_025", "CH_013", "CH_018", "CH_001"],
	"刺野": ["CH_011", "CH_031", "CH_029", "CH_004", "CH_009", "CH_022"],
	"辅助": ["CH_007", "CH_023", "CH_024", "CH_037", "CH_001", "CH_006"],
	"恶魔": ["CH_016", "CH_008", "CH_026", "CH_032", "CH_033", "CH_001"],
}
const FOE_NAMES := ["兽人", "人族", "矮战", "刺野", "辅助", "恶魔"]
const UNDEAD_IDS := ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021", "CH_027", "CH_028", "CH_036"]

const LINEUPS := [
	{"key": "L1", "name": "铁壁反击", "ids": ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_040"]},
	{"key": "L2", "name": "人族联军", "ids": ["CH_001", "CH_007", "CH_039", "CH_003", "CH_040", "CH_006"]},
	{"key": "L3", "name": "法系人族小队", "ids": ["CH_001", "CH_007", "CH_003", "CH_020", "CH_026", "CH_032"],
		"note": "暂不评价：CH_020/026/032 尚无技能"},
	{"key": "L4", "name": "亡灵守卫", "ids": ["CH_017", "CH_021", "CH_012", "CH_001", "CH_028", "CH_010"]},
	{"key": "L5", "name": "不倒巨人", "ids": ["CH_001", "CH_006", "CH_019", "CH_029", "CH_007", "CH_037"],
		"equips": {"CH_029": ["EQP_040", "EQP_025"], "CH_006": ["EQP_039"]}, "carrier": "CH_029"},
	{"key": "L6", "name": "三星盾卫", "ids": ["CH_019", "CH_001", "CH_017", "CH_038", "CH_007"]},
]

const GEAR_CARRIERS := [
	{"name": "巨熊(非守卫)", "carrier": "CH_029",
		"ids": ["CH_001", "CH_006", "CH_019", "CH_029", "CH_007", "CH_037"]},
	{"name": "剑士(人族)", "carrier": "CH_039",
		"ids": ["CH_001", "CH_007", "CH_039", "CH_003", "CH_040", "CH_006"]},
	{"name": "圣骑士(4守卫队)", "carrier": "CH_006",
		"ids": ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_010"]},
]
const GEAR_ITEMS := [
	{"id": "EQP_019", "name": "承誓盾", "rarity": "优质", "control": ["EQP_003"], "lo": 5.0, "hi": 20.0},
	{"id": "EQP_020", "name": "回誓剑", "rarity": "优质", "control": ["EQP_001"], "lo": 5.0, "hi": 20.0},
	{"id": "EQP_021", "name": "赴誓靴", "rarity": "优质", "control": ["EQP_006"], "lo": 5.0, "hi": 20.0},
	{"id": "EQP_038", "name": "不渝之誓", "rarity": "传说", "control": ["EQP_003", "EQP_001"], "lo": 15.0, "hi": 35.0},
]

var _chars_rows: Array = []
var _cb: Dictionary = {}
var _effects: Array = []
var _synergies: Array = []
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
	var part: String = str(_cli.get("part", "all"))
	var seeds: int = int(_cli.get("seeds", "40"))
	var fm_lineups := float(_cli.get("fm_lineups", "1.4"))
	var fm_tiers := float(_cli.get("fm_tiers", "1.2"))
	var fm_talents := float(_cli.get("fm_talents", "1.2"))
	var fm_vitality := float(_cli.get("fm_vitality", "1.9"))
	var fm_guards := float(_cli.get("fm_guards", "1.4"))
	var fm_l6 := float(_cli.get("fm_l6", "2.0"))
	var fm_gear := float(_cli.get("fm_gear", "1.47"))
	if part == "all" or part == "lineups":
		_run_lineups(seeds, fm_lineups)
	if part == "all" or part == "tiers":
		_run_tiers(seeds, fm_tiers)
	if part == "all" or part == "talents":
		_run_talents(seeds, fm_talents)
	if part == "all" or part == "vitality":
		_run_vitality(seeds, fm_vitality)
	if part == "all" or part == "guards":
		_run_guards(seeds, fm_guards)
	if part == "all" or part == "l6":
		_run_l6(seeds, fm_l6)
	if part == "all" or part == "gear":
		_run_gear(seeds, fm_gear)
	if part == "probe":
		_run_probe(seeds)
	quit(0)


func _build(ids: Array, side: int, seed: int, cfg: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7 + side
	var order := ids.duplicate()
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = r.randi_range(0, i)
		var tmp: Variant = order[i]
		order[i] = order[j]
		order[j] = tmp
	var stars: Dictionary = cfg.get("stars", {})
	var perm: Dictionary = cfg.get("perm", {})
	var perm_relic: Dictionary = cfg.get("perm_relic", {})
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
		var star := int(stars.get(cid, 1))
		if star > 1:
			u.star = star
			u.max_hp = maxi(1, int(round(float(u.max_hp) * Economy.star_hp_mult(star))))
			u.hp = u.max_hp
			u.atk = int(round(float(u.atk) * Economy.star_atk_mult(star)))
		if side == 0:
			u.perm_hp = int(perm.get(cid, 0))
			u.perm_hp_relic = int(perm_relic.get(cid, 0))
		out.append(u)
	return out


func _fight(cfg: Dictionary) -> Dictionary:
	var seed := int(cfg.get("seed", 0))
	var lineup: Array = cfg.get("lineup", LINEUPS[0]["ids"])
	var foe_ids: Array = cfg.get("foes", FOES6["兽人"])
	var fm := float(cfg.get("fm", 1.0))
	var a := _build(lineup, 0, seed, cfg)
	var b := _build(foe_ids, 1, seed, cfg)
	var equips: Dictionary = cfg.get("equips", {})
	for u: BattleUnit in a:
		var eq_list: Variant = equips.get(u.id, [])
		if eq_list is Array:
			for eq: Variant in eq_list:
				var s := str(eq)
				if s != "":
					u.equips.append(s)
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(_effects)
	sim.resolver = res
	var equip_r := EquipRules.new()
	var human_r := HumanRules.new()
	var oath_r := OathRules.new()
	var vit_r := VitalityRules.new()
	sim.rules.append(equip_r)
	sim.rules.append(LegacyDwarf.make_rune_rule(true))
	sim.rules.append(human_r)
	sim.rules.append(oath_r)
	sim.rules.append(vit_r)
	sim.rules.append(UndeadRules.new())
	sim.rules.append(RelicRules.new())
	# 战帮：side 0 启用新规则，side 1 保持旧兽人（冻结）。
	LegacyDwarf.restore_old_stats(b, 1)
	LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	LegacyHunt.freeze_old_hunt_side(b, _chars_rows, 1)
	LegacyMage.freeze_old_mage_side(b, _chars_rows, 1)
	LegacyElf.freeze_old_elf_side(b, _chars_rows, 1)
	sim.rules.append(LegacyOrc.make_orc_rule(true))
	sim.rules.append(LegacyMage.make_mage_rule(true))
	sim.rules.append(LegacyElf.make_arrow_rule(true))
	var hov: Dictionary = cfg.get("human_override", {})
	for k: String in hov.keys():
		human_r.set(k, hov[k])
	var oov: Dictionary = cfg.get("oath_override", {})
	for k: String in oov.keys():
		oath_r.set(k, oov[k])
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u: BattleUnit in order_units:
		sim.add_unit(u)
	var all: Array = []
	for u: BattleUnit in a + b:
		all.append(u)
	_apply_synergies(res, a)
	_apply_synergies(res, b)
	for u: BattleUnit in b:
		u.max_hp = int(u.max_hp * fm)
		u.hp = u.max_hp
		u.atk = int(u.atk * fm)
	LegacyDwarf.freeze_old_dwarf_side(b, _chars_rows, 1)
	# v=叠生命参数覆盖（命令行，格式 key:value,key:value）
	for kv: String in str(_cli.get("v", "")).split(",", false):
		var p := kv.split(":")
		vit_r.set(p[0], float(p[1]) if p[1].contains(".") else int(p[1]))
	var w := sim.run()
	return _collect(sim, a, cfg, w, oath_r, human_r, vit_r)


func _apply_synergies(res: EffectResolver, units: Array) -> void:
	if units.is_empty():
		return
	var rows: Array = _chars_rows
	if units[0] is BattleUnit and (units[0] as BattleUnit).side == 1:
		rows = LegacyDwarf.legacy_character_rows(_chars_rows)
	for s: Dictionary in SynergyCalculator.active(units, _synergies, rows, []):
		var eid := str(s.get("effect_id", ""))
		if eid == "":
			continue
		res.apply(eid, "s%d:%s" % [units[0].side, str(s.get("id", ""))],
			{"units": units, "owner": units[0]})


func _collect(sim: BattleSim, roster: Array, cfg: Dictionary, winner: int,
		oath_r: OathRules, human_r: HumanRules, vit_r: VitalityRules) -> Dictionary:
	var carrier := str(cfg.get("carrier", ""))
	var team_damage := 0
	var guard_counters := 0
	var guard_count := 0
	var guard_survival := 0.0
	var carrier_damage := 0
	var carrier_stacked := 0
	var team_stacked := 0
	var warcry_uses := 0
	var warcry_gain := 0
	var orc_unit: BattleUnit = null
	for u: BattleUnit in sim.units:
		if u == null or u.side != 0:
			continue
		team_damage += u.damage_dealt
		team_stacked += u.stacked_hp
		if u.id == carrier:
			carrier_damage += u.damage_dealt
			carrier_stacked += u.stacked_hp
		if u.id == "CH_019" and not u.summoned:
			orc_unit = u
	for u: BattleUnit in roster:
		if u == null:
			continue
		var is_guard := SynergyCalculator.unit_has_trait(u, "class", "守卫", _chars_rows)
		if is_guard:
			guard_count += 1
			guard_counters += oath_r.counter_count(u)
			var dt := oath_r.death_tick(u)
			var life := float(sim.tick if dt < 0 else dt) / 10.0
			guard_survival += life
	if orc_unit != null:
		warcry_uses = oath_r.warcry_uses(orc_unit)
		warcry_gain = oath_r.warcry_gain_total(orc_unit)
	return {
		"win": 1 if winner == 0 else 0, "winner": winner, "tick": sim.tick,
		"team_damage": team_damage, "carrier_damage": carrier_damage,
		"carrier_stacked": carrier_stacked, "team_stacked": team_stacked,
		"guard_counters": guard_counters, "guard_count": guard_count,
		"guard_survival": guard_survival,
		"warcry_uses": warcry_uses, "warcry_gain": warcry_gain,
		"max_depth": oath_r.max_release_depth_seen(),
	}

func _aggregate(label: String, cfg: Dictionary, fm: float, seeds: int, foes: Array = FOE_NAMES) -> Dictionary:
	var agg := {
		"label": label, "fights": 0, "wins": 0, "timeouts": 0, "team_damage": 0,
		"carrier_damage": 0, "carrier_stacked": 0, "team_stacked": 0,
		"guard_counters": 0, "guard_count": 0, "guard_survival": 0.0,
		"warcry_uses": 0, "warcry_gain": 0, "per_foe": {},
	}
	for foe_name: String in foes:
		var w := 0
		for s: int in range(seeds):
			var c := cfg.duplicate(true)
			c["seed"] = s
			c["foes"] = FOES6[foe_name]
			c["fm"] = fm
			var r := _fight(c)
			agg["fights"] = int(agg["fights"]) + 1
			agg["wins"] = int(agg["wins"]) + int(r["win"])
			w += int(r["win"])
			if int(r["winner"]) == -1:
				agg["timeouts"] = int(agg["timeouts"]) + 1
			agg["team_damage"] = int(agg["team_damage"]) + int(r["team_damage"])
			agg["carrier_damage"] = int(agg["carrier_damage"]) + int(r["carrier_damage"])
			agg["carrier_stacked"] = int(agg["carrier_stacked"]) + int(r["carrier_stacked"])
			agg["team_stacked"] = int(agg["team_stacked"]) + int(r["team_stacked"])
			agg["guard_counters"] = int(agg["guard_counters"]) + int(r["guard_counters"])
			agg["guard_count"] = int(agg["guard_count"]) + int(r["guard_count"])
			agg["guard_survival"] = float(agg["guard_survival"]) + float(r["guard_survival"])
			agg["warcry_uses"] = int(agg["warcry_uses"]) + int(r["warcry_uses"])
			agg["warcry_gain"] = int(agg["warcry_gain"]) + int(r["warcry_gain"])
		(agg["per_foe"] as Dictionary)[foe_name] = w
	var fights := maxi(1, int(agg["fights"]))
	agg["win_rate"] = 100.0 * float(agg["wins"]) / float(fights)
	agg["guard_avg_counters"] = float(agg["guard_counters"]) / float(maxi(1, int(agg["guard_count"])))
	agg["guard_avg_survival_s"] = float(agg["guard_survival"]) / float(maxi(1, int(agg["guard_count"])))
	agg["avg_carrier_stacked"] = float(agg["carrier_stacked"]) / float(fights)
	agg["avg_team_stacked"] = float(agg["team_stacked"]) / float(fights)
	agg["carrier_damage_share"] = 100.0 * float(agg["carrier_damage"]) / float(maxi(1, int(agg["team_damage"])))
	agg["avg_warcry_uses"] = float(agg["warcry_uses"]) / float(fights)
	agg["avg_warcry_gain"] = float(agg["warcry_gain"]) / float(fights)
	return agg


func _lineup_cfg(l: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var c := {"lineup": l["ids"], "equips": l.get("equips", {}), "carrier": l.get("carrier", "")}
	for k: String in extra.keys():
		c[k] = extra[k]
	return c


func _lineup_cost(ids: Array) -> int:
	var total := 0
	for id: Variant in ids:
		total += int(_cb.get(str(id), {}).get("cost", 0))
	return total


func _nearest_undead(cost: int) -> Array:
	var best: Array = []
	var best_diff := 1 << 30
	for i: int in UNDEAD_IDS.size():
		for j: int in range(i + 1, UNDEAD_IDS.size()):
			var chosen: Array = []
			for k: int in UNDEAD_IDS.size():
				if k != i and k != j:
					chosen.append(UNDEAD_IDS[k])
			var diff := absi(_lineup_cost(chosen) - cost)
			if diff < best_diff:
				best_diff = diff
				best = chosen
	return best


func _run_lineups(seeds: int, fm: float) -> void:
	print("== 1) §7 阵容 vs 同总价 6 亡灵（%d 种子 × %d 对手 / fm=%.2f / 无光环） ==" % [seeds, FOE_NAMES.size(), fm])
	for i: int in 5:
		var l: Dictionary = LINEUPS[i]
		var cost := _lineup_cost(l["ids"])
		var undead := _nearest_undead(cost)
		# 公平对照：双方都不带装备
		var ag := _aggregate("%s %s" % [l["key"], l["name"]], _lineup_cfg(l, {"equips": {}}), fm, seeds)
		var uag := _aggregate("6亡灵", {"lineup": undead, "equips": {}}, fm, seeds)
		var note_suffix := (" | " + str(l["note"])) if l.has("note") else ""
		print("%s %-8s 人口%d 价%d | 胜率 %5.1f%% | 对6亡灵(价%d) %5.1f%% | 差 %+5.1fpp | 守卫反击 %.2f次 存活 %.1fs%s" % [
			l["key"], l["name"], (l["ids"] as Array).size(), cost, float(ag["win_rate"]), _lineup_cost(undead),
			float(uag["win_rate"]), float(ag["win_rate"]) - float(uag["win_rate"]),
			float(ag["guard_avg_counters"]), float(ag["guard_avg_survival_s"]), note_suffix,
		])
		print("    每对手胜场：", ag["per_foe"], " 亡灵：", uag["per_foe"])


func _run_tiers(seeds: int, fm: float) -> void:
	print("== 2) 强制档位（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var l2: Dictionary = LINEUPS[1]
	var human_rows: Array = [
		["人族 0 档", 0], ["人族 2 档", 1], ["人族 3 档", 2], ["人族 5 档", 3],
	]
	var prev := -1.0
	for row: Array in human_rows:
		var ag := _aggregate(str(row[0]), _lineup_cfg(l2, {"human_override": {"force_human_tier": int(row[1])}}), fm, seeds)
		var delta := 0.0 if prev < 0.0 else float(ag["win_rate"]) - prev
		print("%-8s 胜率 %5.1f%% 较上档 %+5.1fpp" % [row[0], float(ag["win_rate"]), delta])
		prev = float(ag["win_rate"])
	var l1: Dictionary = LINEUPS[0]
	var guard_rows: Array = [["守卫 0 档", 0], ["守卫 2 档", 1], ["守卫 4 档", 2]]
	prev = -1.0
	for row: Array in guard_rows:
		var ag2 := _aggregate(str(row[0]), _lineup_cfg(l1, {"oath_override": {"force_guard_tier": int(row[1])}}), fm, seeds)
		var delta2 := 0.0 if prev < 0.0 else float(ag2["win_rate"]) - prev
		print("%-8s 胜率 %5.1f%% 较上档 %+5.1fpp 守卫反击 %.2f 存活 %.1fs" % [
			row[0], float(ag2["win_rate"]), delta2, float(ag2["guard_avg_counters"]), float(ag2["guard_avg_survival_s"])])
		prev = float(ag2["win_rate"])


func _run_talents(seeds: int, fm: float) -> void:
	print("== 3) 人族特长逐项关闭（L2 人族联军 / %d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var l2: Dictionary = LINEUPS[1]
	var full := _aggregate("全开", _lineup_cfg(l2), fm, seeds)
	print("全开 胜率 %5.1f%%" % float(full["win_rate"]))
	var kinds := ["hp", "mana_regen", "atk", "skill_amp", "atk_speed", "def", "hp_regen"]
	var deltas := {}
	for kind: String in kinds:
		var ag := _aggregate("关" + kind, _lineup_cfg(l2, {"human_override": {"disabled_talents": [kind]}}), fm, seeds)
		var d := float(full["win_rate"]) - float(ag["win_rate"])
		deltas[kind] = d
		print("关闭 %-11s 胜率 %5.1f%% 贡献 %+5.1fpp" % [kind, float(ag["win_rate"]), d])
	# L2 没有主教，回血特长单独用“主教替换圣骑士”的阵容测
	var bishop := {"lineup": ["CH_001", "CH_007", "CH_039", "CH_003", "CH_040", "CH_037"]}
	var bon := _aggregate("主教", bishop, fm, seeds)
	var boff := _aggregate("主教关", bishop.merged({"human_override": {"disabled_talents": ["hp_regen"]}}), fm, seeds)
	print("主教阵容 胜率 %5.1f%% 关闭 hp_regen %5.1f%% 贡献 %+5.1fpp" % [
		float(bon["win_rate"]), float(boff["win_rate"]), float(bon["win_rate"]) - float(boff["win_rate"])])
	# 骑士 +15 vs +50
	var t50 := {"CH_001": ["hp", 50.0]}
	var ag50 := _aggregate("骑士+50", _lineup_cfg(l2, {"human_override": {"talent_override": t50}}), fm, seeds)
	print("骑士 +15 胜率 %5.1f%% | 骑士 +50 胜率 %5.1f%% (%+5.1fpp)" % [
		float(full["win_rate"]), float(ag50["win_rate"]), float(ag50["win_rate"]) - float(full["win_rate"])])


func _run_vitality(seeds: int, fm: float) -> void:
	print("== 4) 叠生命链（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var support_ids := ["CH_001", "CH_006", "CH_019", "CH_017", "CH_007", "CH_037"]
	var pal_rows: Array = [
		["圣骑士 白板", []],
		["+圣杯", ["EQP_024"]],
		["+常青盾", ["EQP_025"]],
		["+巨像之心", ["EQP_039"]],
		["3铁剑", ["EQP_001", "EQP_001", "EQP_001"]],
		["圣杯+常青盾", ["EQP_024", "EQP_025"]],
		["三件齐全", ["EQP_024", "EQP_025", "EQP_039"]],
	]
	var pal_rates := {}
	for row: Array in pal_rows:
		var cfg := {"lineup": support_ids, "equips": {"CH_006": row[1]}, "carrier": "CH_006"}
		var ag := _aggregate(str(row[0]), cfg, fm, seeds)
		pal_rates[row[0]] = float(ag["win_rate"])
		print("%-14s 胜率 %5.1f%% | 叠生命(承担者) %.1f / 全队 %.1f | 终端伤害占比 %5.1f%%" % [
			row[0], float(ag["win_rate"]), float(ag["avg_carrier_stacked"]),
			float(ag["avg_team_stacked"]), float(ag["carrier_damage_share"])])
	var p0 := float(pal_rates["圣骑士 白板"])
	print("单件差值：圣杯 %+.1fpp 常青盾 %+.1fpp 巨像之心 %+.1fpp；三者之和 %+.1fpp vs 三件齐全 %+.1fpp" % [
		float(pal_rates["+圣杯"]) - p0, float(pal_rates["+常青盾"]) - p0, float(pal_rates["+巨像之心"]) - p0,
		(float(pal_rates["+圣杯"]) - p0) + (float(pal_rates["+常青盾"]) - p0) + (float(pal_rates["+巨像之心"]) - p0),
		float(pal_rates["三件齐全"]) - p0,
	])
	var bear_ids := ["CH_001", "CH_006", "CH_019", "CH_029", "CH_007", "CH_037"]
	var bear_rows: Array = [
		["巨熊 白板", []],
		["3铁剑", ["EQP_001", "EQP_001", "EQP_001"]],
		["+圣杯", ["EQP_024"]],
		["+巨像之心", ["EQP_039"]],
		["+守卫转", ["EQP_040"]],
		["守卫转+常青盾", ["EQP_040", "EQP_025"]],
	]
	var bear0 := 0.0
	for row: Array in bear_rows:
		var cfg2 := {"lineup": bear_ids, "equips": {"CH_029": row[1]}, "carrier": "CH_029"}
		var ag2 := _aggregate(str(row[0]), cfg2, fm, seeds)
		if str(row[0]) == "巨熊 白板":
			bear0 = float(ag2["win_rate"])
		print("%-14s 胜率 %5.1f%% (%+5.1fpp) | 叠生命(承担者) %.1f / 全队 %.1f | 终端伤害占比 %5.1f%%" % [
			row[0], float(ag2["win_rate"]), float(ag2["win_rate"]) - bear0,
			float(ag2["avg_carrier_stacked"]), float(ag2["avg_team_stacked"]), float(ag2["carrier_damage_share"])])


func _run_guards(seeds: int, fm: float) -> void:
	print("== 5) 每名守卫平均反击次数与存活时间（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	for i: int in [0, 3, 4, 5]:
		var l: Dictionary = LINEUPS[i]
		var ag := _aggregate("%s %s" % [l["key"], l["name"]], _lineup_cfg(l), fm, seeds)
		print("%s %-8s 胜率 %5.1f%% | 每守卫反击 %.2f 次/场 | 平均存活 %.1fs" % [
			l["key"], l["name"], float(ag["win_rate"]), float(ag["guard_avg_counters"]), float(ag["guard_avg_survival_s"])])


func _run_gear(seeds: int, fm: float) -> void:
	print("== 7) 守誓通用装备：3 携带者 × 4 件（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	for item: Dictionary in GEAR_ITEMS:
		var eq_id := str(item["id"])
		var control: Array = item["control"]
		var lo := float(item["lo"])
		var hi := float(item["hi"])
		for c: Dictionary in GEAR_CARRIERS:
			var carrier := str(c["carrier"])
			var ids: Array = c["ids"]
			var new_cfg := {"lineup": ids, "equips": {carrier: [eq_id]}, "carrier": carrier}
			var ctl_cfg := {"lineup": ids, "equips": {carrier: control}, "carrier": carrier}
			var ag := _aggregate(str(item["name"]), new_cfg, fm, seeds)
			var cag := _aggregate(str(item["name"]) + " 对照", ctl_cfg, fm, seeds)
			var new_w := float(ag["win_rate"])
			var ctl_w := float(cag["win_rate"])
			var delta := new_w - ctl_w
			var ok := "达标" if delta >= lo - 0.0001 and delta <= hi + 0.0001 else "未达"
			print("%s %-6s %-14s %-6s 新 %5.1f%% / 对照 %5.1f%% = %+5.1fpp（目标 +%s~+%s） %s" % [
				str(item["rarity"]), str(item["name"]), str(c["name"]), eq_id,
				new_w, ctl_w, delta, str(int(lo)), str(int(hi)), ok])


func _run_l6(seeds: int, fm: float) -> void:
	print("== 6) 三星盾卫：兽人盾卫星级 × 永久生命 / 整局累计（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var l6: Dictionary = LINEUPS[5]
	# 停在 2 级刷牌时，其余低费角色按 2 星算；对照阵容 30 金以下同样按 2 星
	var mates := {"CH_001": 2, "CH_017": 2, "CH_038": 2, "CH_007": 2}
	var rows: Array = [
		["1星 0 永久", 1, 0], ["2星 60 永久", 2, 60], ["3星 100 永久", 3, 100], ["3星 300 永久", 3, 300], ["3星 600 永久", 3, 600],
	]
	var rates := {}
	var uses_by_star := {}
	for row: Array in rows:
		var cfg := _lineup_cfg(l6, {"stars": mates.merged({"CH_019": int(row[1])}), "perm": {"CH_019": int(row[2])}})
		var ag := _aggregate(str(row[0]), cfg, fm, seeds)
		rates[str(row[0])] = float(ag["win_rate"])
		uses_by_star[int(row[1])] = float(ag["avg_warcry_uses"])
		print("%-12s 胜率 %5.1f%% | 每场战吼 %.2f 次 / 永久生命 +%.1f | 守卫反击 %.2f 存活 %.1fs" % [
			row[0], float(ag["win_rate"]), float(ag["avg_warcry_uses"]), float(ag["avg_warcry_gain"]),
			float(ag["guard_avg_counters"]), float(ag["guard_avg_survival_s"])])
	# 同期 6 人口成型阵容（铁壁反击 L1）同 fm
	var l1: Dictionary = LINEUPS[0]
	var ag1 := _aggregate("同期 L1 铁壁反击", {"lineup": l1["ids"], "stars": {"CH_001": 2, "CH_019": 2, "CH_017": 2, "CH_003": 2, "CH_040": 2}}, fm, seeds)
	print("同期 L1 铁壁反击 胜率 %5.1f%% | 3星盾卫差 %+5.1fpp" % [
		float(ag1["win_rate"]), float(rates["3星 600 永久"]) - float(ag1["win_rate"])])
	# 整局累计：24 场，第 16 场时三星；假设 1★ 第1~7场、2★ 第8~15场、3★ 第16~24场
	var cum: float = float(uses_by_star.get(1, 0.0)) * 2.0 * 7.0 + float(uses_by_star.get(2, 0.0)) * 4.0 * 8.0 + float(uses_by_star.get(3, 0.0)) * 10.0 * 9.0
	print("整局累计（24 场，第16场起3星；1★1-7 / 2★8-15 / 3★16-24）：%.1f 永久生命（战吼次数 %.2f/%.2f/%.2f）" % [
		cum, float(uses_by_star.get(1, 0.0)), float(uses_by_star.get(2, 0.0)), float(uses_by_star.get(3, 0.0))])


## 调参探针：全部不带装备；o=守誓参数覆盖（双方同用），格式 key:value,key:value
func _run_probe(seeds: int) -> void:
	var oov := {}
	for kv: String in str(_cli.get("o", "")).split(",", false):
		var p := kv.split(":")
		oov[p[0]] = float(p[1]) if p[1].contains(".") else int(p[1])
	var fms: Array = Array(str(_cli.get("fms", "1.3")).split(","))
	var tov := {}
	for kv: String in str(_cli.get("h", "")).split(",", false):
		var p := kv.split(":")
		tov[p[0]] = [p[1], float(p[2])]
	var rows := [
		["6亡灵170", {"lineup": _nearest_undead(170)}], ["6亡灵250", {"lineup": _nearest_undead(250)}],
		["L1", {"lineup": LINEUPS[0]["ids"]}], ["L1守卫2档", {"lineup": LINEUPS[0]["ids"], "g": 1}], ["L1守卫0档", {"lineup": LINEUPS[0]["ids"], "g": 0}],
		["L2", {"lineup": LINEUPS[1]["ids"]}], ["L3", {"lineup": LINEUPS[2]["ids"]}], ["L4+怨灵骷髅", {"lineup": LINEUPS[3]["ids"] + ["CH_028", "CH_010"]}],
		["L5无装", {"lineup": LINEUPS[4]["ids"]}],
	]
	for row: Array in rows:
		var line := ""
		for f: String in fms:
			var cfg: Dictionary = (row[1] as Dictionary).duplicate(true)
			var o := oov.duplicate()
			if cfg.has("g"):
				o["force_guard_tier"] = cfg["g"]
			cfg["oath_override"] = o
			cfg["human_override"] = {"talent_override": tov}
			var ag := _aggregate(str(row[0]), cfg, float(f), seeds)
			line += " | x%s %5.1f%% 超时%d 反击%.1f 存活%.1f" % [f, float(ag["win_rate"]), int(ag["timeouts"]), float(ag["guard_avg_counters"]), float(ag["guard_avg_survival_s"])]
			if fms.size() == 1:
				line += " " + str(ag["per_foe"])
		print("%s 价%d%s" % [row[0], _lineup_cost(row[1]["lineup"]), line])
