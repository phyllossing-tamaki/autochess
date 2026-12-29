# -*- coding: utf-8 -*-
## 血契（诅咒 / 献血）A 阶段模拟：全部走真实 BattleSim + 规则。
## 运行（默认 40 种子 × 6 对手）：
##   tools\godot\Godot_v4.7-stable_win64_console.exe --headless --path . -s res://scripts/dev/sim_blood.gd -- part=all seeds=40
## 可选：part=lineups|tiers|timeline|equip|star|weakness|all|probe；fm_* 覆盖；seeds=40
## 公平性：双方同一布阵函数（近战前排/远程后排）；测试开关只作用 side0；对手不继承玩家星级/装备/遗物。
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

const S1_IDS := ["CH_016", "CH_008", "CH_033", "CH_001", "CH_006", "CH_007"]
const S2_IDS := ["CH_041", "CH_026", "CH_033", "CH_032", "CH_001", "CH_037"]
const S3_IDS := ["CH_016", "CH_008", "CH_033", "CH_032", "CH_041", "CH_001"]
const S4_IDS := ["CH_016", "CH_001", "CH_008", "CH_039", "CH_003", "CH_040"]
const S5_IDS := ["CH_036", "CH_016", "CH_008", "CH_010", "CH_017", "CH_038"]

## 赌低费同期（第 7~11 节点，2 级 5 人口）：恶魔术士 + 骑士 2 星，其余 1 星
const R5_IDS := ["CH_016", "CH_001", "CH_008", "CH_039", "CH_007"]

const LINEUPS := [
	{"key": "S1", "name": "诅咒蔓延", "ids": S1_IDS},
	{"key": "S2", "name": "血焰爆发", "ids": S2_IDS},
	{"key": "S3", "name": "血咒合流", "ids": S3_IDS},
	{"key": "S4", "name": "三星恶魔术士", "ids": S4_IDS,
		"stars": {"CH_016": 3, "CH_001": 2, "CH_008": 2, "CH_039": 2, "CH_003": 2, "CH_040": 2}},
	{"key": "S5", "name": "冥火咒潮", "ids": S5_IDS},
]

const CONTROL_LINEUPS := [
	{"key": "C_IRON", "name": "铁壁反击", "ids": ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_040"]},
	{"key": "C_HUMAN", "name": "人族联军", "ids": ["CH_001", "CH_007", "CH_039", "CH_003", "CH_040", "CH_006"]},
	{"key": "C_UNDEAD150", "name": "6亡灵150", "ids": ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021", "CH_028"]},
	{"key": "C_UNDEAD170", "name": "6亡灵170", "ids": ["CH_010", "CH_038", "CH_017", "CH_021", "CH_027", "CH_028"]},
]

const S4_MATES_2STAR := {"CH_001": 2, "CH_008": 2, "CH_039": 2, "CH_003": 2, "CH_040": 2}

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
	var fm_lineups := float(_cli.get("fm_lineups", "1.10"))
	var fm_tiers := float(_cli.get("fm_tiers", "1.10"))
	var fm_timeline := float(_cli.get("fm_timeline", "1.10"))
	var fm_equip := float(_cli.get("fm_equip", "1.10"))
	var fm_star := float(_cli.get("fm_star", "1.00"))
	var fm_weakness := float(_cli.get("fm_weakness", "1.00"))
	if part == "all" or part == "lineups":
		_run_lineups(seeds, fm_lineups)
	if part == "all" or part == "tiers":
		_run_tiers(seeds, fm_tiers)
	if part == "all" or part == "timeline":
		_run_timeline(seeds, fm_timeline)
	if part == "all" or part == "equip":
		_run_equip(seeds, fm_equip)
	if part == "all" or part == "star":
		_run_star(seeds, fm_star)
	if part == "all" or part == "weakness":
		_run_weakness(seeds, fm_weakness)
	if part == "tune":
		_run_tune(seeds, fm_lineups, fm_star)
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
	var reload_perm: Dictionary = cfg.get("perm", {})
	var reload_perm2: Dictionary = cfg.get("perm_relic", {})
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
		var star := int(stars.get(cid, 1)) if side == 0 else 1
		if star > 1:
			u.star = star
			u.max_hp = maxi(1, int(round(float(u.max_hp) * Economy.star_hp_mult(star))))
			u.hp = u.max_hp
			u.atk = int(round(float(u.atk) * Economy.star_atk_mult(star)))
		if side == 0:
			u.perm_hp = int(reload_perm.get(cid, 0))
			u.perm_hp_relic = int(reload_perm2.get(cid, 0))
		out.append(u)
	return out


func _fight(cfg: Dictionary) -> Dictionary:
	var seed := int(cfg.get("seed", 0))
	var lineup: Array = cfg.get("lineup", S1_IDS)
	var foe_ids: Array = cfg.get("foes", FOES6["兽人"])
	var fm := float(cfg.get("fm", 1.0))
	var stars: Dictionary = cfg.get("stars", {})
	var eqs: Dictionary = cfg.get("equips", {})
	var a := _build(lineup, 0, seed, cfg)
	var b := _build(foe_ids, 1, seed, {})
	for u: BattleUnit in a:
		var eq_list: Variant = eqs.get(u.id, [])
		if eq_list is Array:
			for eq: Variant in eq_list:
				var s := str(eq)
				if s != "":
					u.equips.append(s)
	# side 1 冻结成旧兽人（新 skill_id 清空、萨满 100 法力、旧 2/4 兽人全队防御 +2/+7、CH_009 还原 90/16），再做 fm 缩放。
	LegacyDwarf.restore_old_stats(b, 1)
	LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	for u: BattleUnit in b:
		u.max_hp = maxi(1, int(round(float(u.max_hp) * fm)))
		u.hp = u.max_hp
		u.atk = int(round(float(u.atk) * fm))
	# 旧狩猎占位羁绊（哥布林仍算刺客；2/3 野兽生命 +40/+90，2/4 刺客攻击 +5/+13）在 fm 之后补回。
	LegacyHunt.freeze_old_hunt_side(b, _chars_rows, 1)
	# 旧法师占位羁绊（2/4 法师全队伤害 +5%/+16%）在 fm 之后补回；ArcaneRules 关闭。
	LegacyMage.freeze_old_mage_side(b, _chars_rows, 1)
	# 旧精灵/游侠占位羁绊（2/4 精灵 +4%/+9%，2/3 游侠 +3%/+6%）；ArrowRules 关闭。
	LegacyElf.freeze_old_elf_side(b, _chars_rows, 1)
	# 旧矮人/战士占位羁绊（2/3 矮人全队防御 +3/+7，2/4 战士全队攻击 +3/+10）；RuneRules 关闭。
	LegacyDwarf.freeze_old_dwarf_side(b, _chars_rows, 1)
	# 开关 freeze_mage=1（或 cfg.freeze_mage）：把 side 0 也冻结成旧法师规则（复核血焰爆发 65.0%）。
	var freeze_mage0 := bool(cfg.get("freeze_mage", false))
	var fm_cli := str(_cli.get("freeze_mage", _cli.get("freeze0", ""))).strip_edges().to_lower()
	if fm_cli != "" and fm_cli != "0" and fm_cli != "false":
		freeze_mage0 = true
	if freeze_mage0:
		LegacyMage.freeze_old_mage_side(a, _chars_rows, 0)
	# 开关 freeze_elf=1（或 cfg.freeze_elf）：把 side 0 也冻结成旧精灵/游侠规则。
	var freeze_elf0 := bool(cfg.get("freeze_elf", false))
	var fe_cli := str(_cli.get("freeze_elf", "")).strip_edges().to_lower()
	if fe_cli != "" and fe_cli != "0" and fe_cli != "false":
		freeze_elf0 = true
	if freeze_elf0:
		LegacyElf.freeze_old_elf_side(a, _chars_rows, 0)
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(_effects)
	sim.resolver = res
	var human_r := HumanRules.new()
	var oath_r := OathRules.new()
	var curse_r := CurseRules.new()
	var blood_r := BloodRules.new()
	var undead_r := UndeadRules.new()
	sim.rules.append(EquipRules.new())
	sim.rules.append(LegacyDwarf.make_rune_rule(true))
	sim.rules.append(human_r)
	sim.rules.append(oath_r)
	sim.rules.append(VitalityRules.new())
	sim.rules.append(curse_r)
	sim.rules.append(blood_r)
	sim.rules.append(undead_r)
	var relics0: Array = cfg.get("relics", [])
	var relics1: Array = cfg.get("relics1", [])
	sim.relics_by_side[0] = relics0.duplicate()
	sim.relics_by_side[1] = relics1.duplicate()
	sim.rules.append(RelicRules.new(sim.relics_by_side))
	# 战帮：side 0 启用新规则，side 1 保持旧兽人（冻结）。
	sim.rules.append(LegacyOrc.make_orc_rule(true))
	# 奥术超载规则；side 1 冻结，side 0 可用 freeze_mage 一并冻结。
	sim.rules.append(LegacyMage.make_mage_rule(not freeze_mage0))
	# 箭雨规则最后；side 1 冻结，side 0 可用 freeze_elf 一并冻结。
	sim.rules.append(LegacyElf.make_arrow_rule(not freeze_elf0))
	for ov: Array in [
		[human_r, cfg.get("human_override", {})],
		[oath_r, cfg.get("oath_override", {})],
		[curse_r, cfg.get("curse_override", {})],
		[blood_r, cfg.get("blood_override", {})],
	]:
		var target_rule: BattleRule = ov[0]
		var values: Dictionary = ov[1]
		for k: String in values.keys():
			target_rule.set(k, values[k])
	# c= / b=：命令行数值覆盖（双方同用），格式 key:value,key:value
	for pair: Array in [[curse_r, "c"], [blood_r, "b"]]:
		for kv: String in str(_cli.get(pair[1], "")).split(",", false):
			var p := kv.split(":")
			if p[0] == "etch3":
				curse_r.etch_by_star[2] = int(p[1])
				continue
			(pair[0] as BattleRule).set(p[0], float(p[1]) if p[1].contains(".") else int(p[1]))
	_apply_synergies(res, a)
	_apply_synergies(res, b)
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u: BattleUnit in order_units:
		sim.add_unit(u)
	var winner := -1
	var track_timeline := bool(cfg.get("track_timeline", false))
	var cp_ticks := [50, 80, 120]
	var cp_done := {"50": false, "80": false, "120": false}
	var timeline := {}
	var max_curse := 0
	var reached12 := 0
	while not sim.is_over() and sim.tick < BattleSim.MAX_TICKS:
		sim.step()
		for e: BattleUnit in b:
			if e != null and curse_r.get_curse(e) > max_curse:
				max_curse = curse_r.get_curse(e)
		if track_timeline:
			for t: int in cp_ticks:
				var key := str(t)
				if not bool(cp_done[key]) and sim.tick >= t:
					cp_done[key] = true
					var team_dmg := _team_damage(a)
					var c_dmg := curse_r.total_curse_damage(0)
					timeline[key] = {
						"curse": c_dmg, "team": team_dmg,
						"share": 100.0 * float(c_dmg) / float(maxi(1, team_dmg)),
					}
					if t == 120:
						reached12 += 1
	if sim.side_alive(1) == 0 and sim.side_alive(0) > 0:
		winner = 0
	elif sim.side_alive(0) == 0 and sim.side_alive(1) > 0:
		winner = 1
	return {
		"win": 1 if winner == 0 else 0, "winner": winner, "tick": sim.tick,
		"max_curse": max_curse, "timeline": timeline,
		"reached12": reached12,
		"team_damage": _team_damage(a),
		"curse_damage": curse_r.total_curse_damage(0),
		"curse_share": 100.0 * float(curse_r.total_curse_damage(0)) / float(maxi(1, _team_damage(a))),
		"paid_total": _paid_total(a, blood_r),
	}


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
		res.apply(eid, "s%d:%s" % [units[0].side, str(s.get("id", ""))], {"units": units, "owner": units[0]})


func _team_damage(units: Array) -> int:
	var total := 0
	for u: BattleUnit in units:
		if u != null:
			total += u.damage_dealt
	return total


func _paid_total(units: Array, blood_r: BloodRules) -> int:
	var total := 0
	for u: BattleUnit in units:
		if u != null:
			total += blood_r.paid_total(u)
	return total


func _aggregate(label: String, cfg: Dictionary, fm: float, seeds: int, foes: Array = FOE_NAMES) -> Dictionary:
	var agg := {
		"label": label, "fights": 0, "wins": 0, "timeouts": 0,
		"max_curse": 0, "curse_damage": 0, "team_damage": 0, "curse_share_sum": 0.0,
		"paid_total": 0, "reached12": 0, "timeline": {},
		"per_foe": {},
	}
	for foe_name: String in foes:
		var w := 0
		for s: int in range(seeds):
			var c := cfg.duplicate(true)
			c["seed"] = s
			if FOES6.has(foe_name):
				c["foes"] = FOES6[foe_name]
			c["fm"] = fm
			var r := _fight(c)
			agg["fights"] = int(agg["fights"]) + 1
			agg["wins"] = int(agg["wins"]) + int(r["win"])
			w += int(r["win"])
			if int(r["winner"]) == -1:
				agg["timeouts"] = int(agg["timeouts"]) + 1
			agg["max_curse"] = int(agg["max_curse"]) + int(r["max_curse"])
			agg["curse_damage"] = int(agg["curse_damage"]) + int(r["curse_damage"])
			agg["team_damage"] = int(agg["team_damage"]) + int(r["team_damage"])
			agg["curse_share_sum"] = float(agg["curse_share_sum"]) + float(r["curse_share"])
			agg["paid_total"] = int(agg["paid_total"]) + int(r["paid_total"])
			agg["reached12"] = int(agg["reached12"]) + int(r["reached12"])
			for tkey: Variant in (r["timeline"] as Dictionary).keys():
				var t := str(tkey)
				if not (agg["timeline"] as Dictionary).has(t):
					(agg["timeline"] as Dictionary)[t] = {"count": 0, "curse": 0.0, "share": 0.0, "team": 0.0}
				var entry: Dictionary = (agg["timeline"] as Dictionary)[t]
				entry["count"] = int(entry["count"]) + 1
				entry["curse"] = float(entry["curse"]) + float((r["timeline"] as Dictionary)[tkey]["curse"])
				entry["team"] = float(entry["team"]) + float((r["timeline"] as Dictionary)[tkey]["team"])
				entry["share"] = float(entry["share"]) + float((r["timeline"] as Dictionary)[tkey]["share"])
		(agg["per_foe"] as Dictionary)[foe_name] = w
	var n := maxi(1, int(agg["fights"]))
	agg["win_rate"] = 100.0 * float(agg["wins"]) / float(n)
	agg["avg_max_curse"] = float(agg["max_curse"]) / float(n)
	agg["avg_curse_damage"] = float(agg["curse_damage"]) / float(n)
	agg["avg_team_damage"] = float(agg["team_damage"]) / float(n)
	agg["avg_curse_share"] = float(agg["curse_share_sum"]) / float(n)
	agg["avg_paid"] = float(agg["paid_total"]) / float(n)
	var tl_out := {}
	for tkey: Variant in (agg["timeline"] as Dictionary).keys():
		var e2: Dictionary = (agg["timeline"] as Dictionary)[tkey]
		var n2 := maxi(1, int(e2.get("count", 0)))
		tl_out[str(tkey)] = {
			"count": int(e2.get("count", 0)),
			"curse": float(e2["curse"]) / float(n2),
			"team": float(e2["team"]) / float(n2),
			"share": float(e2["share"]) / float(n2),
		}
	agg["timeline_avg"] = tl_out
	return agg


func _lineup_cost(ids: Array) -> int:
	var total := 0
	for id: Variant in ids:
		total += int(_cb.get(str(id), {}).get("cost", 0))
	return total


func _fair_note(ids_a: Array, ids_b: Array) -> String:
	var pop_d := absi(ids_a.size() - ids_b.size())
	var cost_d := absi(_lineup_cost(ids_a) - _lineup_cost(ids_b))
	if pop_d == 0 and cost_d <= 20:
		return "公平"
	return "不公平，仅参考(价差%d)" % cost_d


func _lineup_cfg(l: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var c := {"lineup": l["ids"]}
	for k: String in l.keys():
		if k != "ids" and k != "key" and k != "name":
			c[k] = l[k]
	for k: String in extra.keys():
		c[k] = extra[k]
	return c


func _run_lineups(seeds: int, fm: float) -> void:
	print("== 1) §8 五套阵容 vs 对照（%d 种子 × %d 对手 / fm=%.2f / 无装备无光环） ==" % [seeds, FOE_NAMES.size(), fm])
	var ctrl := {}
	for c: Dictionary in CONTROL_LINEUPS:
		var ag := _aggregate(str(c["name"]), _lineup_cfg(c), fm, seeds)
		ctrl[str(c["key"])] = ag
		print("CONTROL %-10s 人口%d 价%d 胜率 %5.1f%% 诅咒占比 %4.1f%%" % [
			str(c["name"]), (c["ids"] as Array).size(), _lineup_cost(c["ids"]),
			float(ag["win_rate"]), float(ag["avg_curse_share"])])
	for l: Dictionary in LINEUPS:
		var cfg := _lineup_cfg(l)
		var ag2 := _aggregate(str(l["name"]), cfg, fm, seeds)
		var notes: Array = []
		for c: Dictionary in CONTROL_LINEUPS:
			var note := _fair_note(l["ids"], c["ids"])
			notes.append("%s:%+.1fpp[%s]" % [
				str(c["key"]), float(ag2["win_rate"]) - float(ctrl[str(c["key"])]["win_rate"]), note])
		print("%s %-8s 人口%d 价%d 胜率 %5.1f%% | %s" % [
			str(l["key"]), str(l["name"]), (l["ids"] as Array).size(), _lineup_cost(l["ids"]),
			float(ag2["win_rate"]), " ".join(notes)])
		print("    每对手胜场：", ag2["per_foe"], " 诅咒伤害 %.1f 占比 %.1f%% 平均献血 %.1f" % [
			float(ag2["avg_curse_damage"]), float(ag2["avg_curse_share"]), float(ag2["avg_paid"])])


func _run_tiers(seeds: int, fm: float) -> void:
	print("== 2) 术士 0/2/3 档（S1）与恶魔 0/2/4 档（S2）（%d 种子 × %d 对手 / fm=%.2f；仅 side0 强制） ==" % [seeds, FOE_NAMES.size(), fm])
	var prev := -1.0
	for row: Array in [["术士 0 档", 0], ["术士 2 档", 1], ["术士 3 档", 2]]:
		var l: Dictionary = LINEUPS[0]
		var ag := _aggregate(str(row[0]), _lineup_cfg(l, {"curse_override": {"force_warlock_tier": int(row[1])}}), fm, seeds)
		var d := 0.0 if prev < 0.0 else float(ag["win_rate"]) - prev
		print("%-8s 胜率 %5.1f%% 较上档 %+5.1fpp 诅咒占比 %4.1f%%" % [
			str(row[0]), float(ag["win_rate"]), d, float(ag["avg_curse_share"])])
		prev = float(ag["win_rate"])
	prev = -1.0
	for row: Array in [["恶魔 0 档", 0], ["恶魔 2 档", 1], ["恶魔 4 档", 2]]:
		var l2: Dictionary = LINEUPS[1]
		var ag2 := _aggregate(str(row[0]), _lineup_cfg(l2, {"blood_override": {"force_demon_tier": int(row[1])}}), fm, seeds)
		var d2 := 0.0 if prev < 0.0 else float(ag2["win_rate"]) - prev
		print("%-8s 胜率 %5.1f%% 较上档 %+5.1fpp 平均献血 %.1f" % [
			str(row[0]), float(ag2["win_rate"]), d2, float(ag2["avg_paid"])])
		prev = float(ag2["win_rate"])


func _run_timeline(seeds: int, fm: float) -> void:
	print("== 3) 诅咒时间线：S1 诅咒蔓延（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var cfg := _lineup_cfg({"ids": S1_IDS}, {"track_timeline": true})
	var ag := _aggregate("S1", cfg, fm, seeds)
	print("S1 胜率 %5.1f%%" % float(ag["win_rate"]))
	for t: String in ["50", "80", "120"]:
		var e: Dictionary = (ag["timeline_avg"] as Dictionary).get(t, {"curse": 0.0, "share": 0.0, "team": 0.0, "count": 0})
		print("第 %d 秒（%d/%d 场到达）：诅咒累计伤害 %.1f | 全队伤害 %.1f | 占比 %.1f%%" % [
			int(t) / 10, int(e.get("count", 0)), int(ag["fights"]),
			float(e["curse"]), float(e["team"]), float(e["share"])])


func _run_equip(seeds: int, fm: float) -> void:
	print("== 4) 装备逐件 vs 同角色对照（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var demon3 := ["CH_026", "CH_033", "CH_032", "CH_006", "CH_001", "CH_037"]
	var wswap := ["CH_016", "CH_008", "CH_040", "CH_001", "CH_006", "CH_007"]
	var human_ids := ["CH_001", "CH_007", "CH_039", "CH_003", "CH_040", "CH_006"]
	var cases: Array = [
		{"id": "EQP_026", "name": "蚀心杖", "rarity": "优质", "ids": human_ids, "carrier": "CH_040", "new": ["EQP_026"], "control": ["EQP_005"]},
		{"id": "EQP_027", "name": "血祭杖", "rarity": "优质", "ids": S2_IDS, "carrier": "CH_032", "new": ["EQP_027"], "control": ["EQP_005"]},
		{"id": "EQP_028", "name": "饮血剑", "rarity": "优质", "ids": human_ids, "carrier": "CH_039", "new": ["EQP_028"], "control": ["EQP_001"]},
		{"id": "EQP_029", "name": "猩红战靴", "rarity": "优质", "ids": S2_IDS, "carrier": "CH_041", "new": ["EQP_029"], "control": ["EQP_006"]},
		{"id": "EQP_030", "name": "血咒契约", "rarity": "传说", "ids": S3_IDS, "carrier": "CH_032", "new": ["EQP_030"], "control": ["EQP_005", "EQP_005"]},
		{"id": "EQP_031", "name": "恶魔转", "rarity": "传说", "ids": demon3, "carrier": "CH_006", "new": ["EQP_031"], "control": ["EQP_001"]},
		{"id": "EQP_032", "name": "术士转", "rarity": "传说", "ids": wswap, "carrier": "CH_040", "new": ["EQP_032"], "control": ["EQP_001"]},
	]
	for row: Dictionary in cases:
		var base := {"lineup": row["ids"], "carrier": row["carrier"]}
		var cfg_new := base.merged({"equips": {str(row["carrier"]): row["new"]}}, true)
		var cfg_ctrl := base.merged({"equips": {str(row["carrier"]): row["control"]}}, true)
		var ag := _aggregate(str(row["name"]), cfg_new, fm, seeds)
		var ctrl := _aggregate(str(row["name"]) + "对照", cfg_ctrl, fm, seeds)
		var diff := float(ag["win_rate"]) - float(ctrl["win_rate"])
		var target := "目标 +5~20" if str(row["rarity"]) == "优质" else "目标 +15~35"
		print("%s %-6s %s：新 %5.1f%% / 对照 %5.1f%% = %+5.1fpp（%s） 诅咒占比 %.1f%%" % [
			str(row["id"]), str(row["name"]), str(row["rarity"]), float(ag["win_rate"]),
			float(ctrl["win_rate"]), diff, target, float(ag["avg_curse_share"])])
	# 永劫王冠单独看平均最高层数（S1，骑士携带）
	var crown_cfg := {"lineup": S1_IDS, "equips": {"CH_001": ["EQP_045"]}, "carrier": "CH_001"}
	var crown_ag := _aggregate("永劫王冠", crown_cfg, fm, seeds)
	var no_crown := _aggregate("无王冠", {"lineup": S1_IDS}, fm, seeds)
	print("EQP_045 永劫王冠：胜率 %5.1f%% | 平均最高诅咒层数 %.1f（无冠 %.1f，无冠上限 30）" % [
		float(crown_ag["win_rate"]), float(crown_ag["avg_max_curse"]),
		float(no_crown["avg_max_curse"])])


func _run_star(seeds: int, fm: float) -> void:
	print("== 5) 三星恶魔术士：R5 赌低费阵容 1/2/3 星（%d 种子 × %d 对手 / fm=%.2f） ==" % [seeds, FOE_NAMES.size(), fm])
	var rates := {}
	for star: int in [1, 2, 3]:
		var stars := {"CH_001": 2, "CH_016": star}
		var ag := _aggregate("R5_%d星" % star, {"lineup": R5_IDS, "stars": stars}, fm, seeds)
		rates[star] = float(ag["win_rate"])
		print("恶魔术士 %d★：胜率 %5.1f%% | 诅咒伤害 %.1f 占比 %.1f%%" % [
			star, float(ag["win_rate"]), float(ag["avg_curse_damage"]), float(ag["avg_curse_share"])])
	print("R5 阵容：价%d 人口%d" % [_lineup_cost(R5_IDS), R5_IDS.size()])
	var controls: Array = [
		["同期守卫", ["CH_001", "CH_019", "CH_017", "CH_003", "CH_040"], {"CH_001": 2, "CH_019": 2}],
		["同期亡灵", ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021"], {"CH_010": 2, "CH_038": 2}],
	]
	for row: Array in controls:
		var cids: Array = row[1]
		var ag2 := _aggregate(str(row[0]), {"lineup": cids, "stars": row[2]}, fm, seeds)
		print("%s（价%d 人口%d，%s）：胜率 %5.1f%% | 3★差 %+5.1fpp" % [
			str(row[0]), _lineup_cost(cids), cids.size(), _fair_note(R5_IDS, cids),
			float(ag2["win_rate"]), float(rates[3]) - float(ag2["win_rate"])])


func _run_weakness(seeds: int, fm: float) -> void:
	print("== 6) 弱点检验：S1 诅咒蔓延 vs 平均 / 刺客 / 高治疗（%d 种子 × 6 对手 / fm=%.2f） ==" % [seeds, fm])
	var cfg := {"lineup": S1_IDS}
	var avg := _aggregate("S1", cfg, fm, seeds)
	var assassins := ["CH_004", "CH_009", "CH_011", "CH_022", "CH_028", "CH_031"]
	var healers := ["CH_001", "CH_003", "CH_006", "CH_007", "CH_037", "CH_039"]
	var ass := _aggregate("刺客", cfg.merged({"foes": assassins}, true), fm, seeds, ["刺客"])
	var heal := _aggregate("高治疗", cfg.merged({"foes": healers}, true), fm, seeds, ["高治疗"])
	print("平均胜率 %5.1f%%（价%d）" % [float(avg["win_rate"]), _lineup_cost(S1_IDS)])
	print("对刺客阵容（价%d）：胜率 %5.1f%%（%+.1fpp）[%s]" % [
		_lineup_cost(assassins), float(ass["win_rate"]), float(ass["win_rate"]) - float(avg["win_rate"]),
		_fair_note(S1_IDS, assassins)])
	print("对高治疗阵容（牧师+主教，价%d）：胜率 %5.1f%%（%+.1fpp）[%s]" % [
		_lineup_cost(healers), float(heal["win_rate"]), float(heal["win_rate"]) - float(avg["win_rate"]),
		_fair_note(S1_IDS, healers)])
	for row: Array in [
		["铁壁", CONTROL_LINEUPS[0]["ids"]],
		["亡灵150", CONTROL_LINEUPS[2]["ids"]],
		["人族", CONTROL_LINEUPS[1]["ids"]],
	]:
		var cids: Array = row[1]
		var cag := _aggregate(str(row[0]), {"lineup": cids, "foes": healers}, fm, seeds, ["高治疗"])
		print("%s 对同一高治疗阵容（价%d）：胜率 %5.1f%% [%s]" % [
			str(row[0]), _lineup_cost(healers), float(cag["win_rate"]), _fair_note(cids, healers)])


## 调参速览：每组一行。后期铁壁：30 金及以下 2 星，更贵的 1 星。
func _run_tune(seeds: int, fm: float, fm_star: float) -> void:
	var mates := {"CH_016": 2, "CH_008": 2, "CH_026": 2, "CH_041": 2, "CH_001": 2, "CH_007": 2, "CH_019": 2, "CH_017": 2, "CH_003": 2, "CH_040": 2}
	var rows: Array = [
		["S1术0", {"lineup": S1_IDS, "curse_override": {"force_warlock_tier": 0}}, fm],
		["S1术2", {"lineup": S1_IDS, "curse_override": {"force_warlock_tier": 1}}, fm],
		["S1术3", {"lineup": S1_IDS, "track_timeline": true}, fm],
		["S2魔0", {"lineup": S2_IDS, "blood_override": {"force_demon_tier": 0}}, fm],
		["S2魔2", {"lineup": S2_IDS, "blood_override": {"force_demon_tier": 1}}, fm],
		["S2魔4", {"lineup": S2_IDS}, fm],
		["S3", {"lineup": S3_IDS}, fm], ["S5", {"lineup": S5_IDS}, fm],
		["星1", {"lineup": R5_IDS, "stars": {"CH_001": 2, "CH_016": 1}}, fm_star],
		["星2", {"lineup": R5_IDS, "stars": {"CH_001": 2, "CH_016": 2}}, fm_star],
		["星3", {"lineup": R5_IDS, "stars": {"CH_001": 2, "CH_016": 3}}, fm_star],
		["同期守卫", {"lineup": ["CH_001", "CH_019", "CH_017", "CH_003", "CH_040"], "stars": {"CH_001": 2, "CH_019": 2}}, fm_star],
		["同期亡灵", {"lineup": ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021"], "stars": {"CH_010": 2, "CH_038": 2}}, fm_star],
		["后期铁壁", {"lineup": CONTROL_LINEUPS[0]["ids"], "stars": mates}, fm_star],
	]
	var line := ""
	for row: Array in rows:
		var ag := _aggregate(str(row[0]), row[1] as Dictionary, float(row[2]), seeds)
		line += "%s %.0f | " % [row[0], float(ag["win_rate"])]
		if (row[1] as Dictionary).has("track_timeline"):
			for k: String in ["50", "80", "120"]:
				var e: Dictionary = (ag["timeline_avg"] as Dictionary).get(k, {})
				line += "%s:%.0f%% " % [k, float(e.get("share", 0.0))]
			line += "| "
	print(line)
	var healers := ["CH_001", "CH_003", "CH_006", "CH_007", "CH_037", "CH_039"]
	var hl := "对高治疗："
	for l: Array in [["S1", S1_IDS], ["铁壁", CONTROL_LINEUPS[0]["ids"]], ["亡灵150", CONTROL_LINEUPS[2]["ids"]], ["人族", CONTROL_LINEUPS[1]["ids"]]]:
		var ag2 := _aggregate("h", {"lineup": l[1], "foes": healers}, 1.0, seeds, ["h"])
		hl += "%s %.0f  " % [l[0], float(ag2["win_rate"])]
	print(hl)


## 校准用：对基准阵容在 1.0~2.4 之间扫描对手倍率，找 35%~65% 区间。
func _run_probe(seeds: int) -> void:
	var fms: Array = []
	for raw: String in str(_cli.get("probe_fms", "1.0,1.05,1.1,1.15,1.2,1.25,1.3,1.4,1.6,1.8,2.0,2.2,2.4")).split(",", false):
		fms.append(float(raw))
	var s4_3 := {"lineup": S4_IDS, "stars": S4_MATES_2STAR.merged({"CH_016": 3})}
	var s4_1 := {"lineup": S4_IDS, "stars": S4_MATES_2STAR.merged({"CH_016": 1})}
	var s3_2 := {"lineup": S3_IDS, "stars": {"CH_016": 2, "CH_008": 2, "CH_033": 2, "CH_026": 2, "CH_041": 2, "CH_001": 2}}
	var rows: Array = [
		["S1", {"lineup": S1_IDS}],
		["S2", {"lineup": S2_IDS}],
		["S3", {"lineup": S3_IDS}],
		["S3_2star", s3_2],
		["S4_3star", s4_3],
		["S4_1star", s4_1],
		["S5", {"lineup": S5_IDS}],
		["C_IRON", {"lineup": CONTROL_LINEUPS[0]["ids"]}],
		["C_HUMAN", {"lineup": CONTROL_LINEUPS[1]["ids"]}],
		["C_UNDEAD150", {"lineup": CONTROL_LINEUPS[2]["ids"]}],
		["C_UNDEAD170", {"lineup": CONTROL_LINEUPS[3]["ids"]}],
	]
	for row: Array in rows:
		var line := str(row[0])
		for f: float in fms:
			var ag := _aggregate(str(row[0]), row[1] as Dictionary, f, seeds)
			line += " | %.2f:%.0f%%" % [f, float(ag["win_rate"])]
		print(line)
