# -*- coding: utf-8 -*-
## 战帮（兽人）模拟：真实 BattleSim + 规则；side 0 启用 OrcRules，side 1 冻结成旧兽人。
## 运行：tools\godot\Godot_v4.7-stable_win64_console.exe --headless --path . -s res://scripts/dev/sim_orc.gd -- part=all seeds=40
## 可选：part=lineups|tiers|star|equip|grave|weakness|banner|probe|all；fm_lineups/fm_tiers/fm_star/fm_equip/fm_grave；o=key:val,...；eqs=EQP_008,EQP_009
extends "res://scripts/dev/sim_blood.gd"

## 铺满棋盘（6 兽人，6 人口，140 金）
const WARBAND6_IDS := ["CH_009", "CH_004", "CH_018", "CH_019", "CH_023", "CH_042"]
## 酋长冲锋（4 兽人，6 人口，190 金）
const CHIEF_IDS := ["CH_009", "CH_018", "CH_023", "CH_043", "CH_001", "CH_007"]
## 三星哥布林（5 人口，骑士 2 星）
const GOBLIN5_IDS := ["CH_009", "CH_019", "CH_018", "CH_023", "CH_001"]
## 三星恶魔术士 R5 同期（5 人口）
const DEMON5_IDS := ["CH_016", "CH_001", "CH_008", "CH_039", "CH_007"]
## 三星盾卫（5 人口，3 守卫 + 3 人族；bd_shoushi §7）
const SHIELD5_IDS := ["CH_019", "CH_001", "CH_017", "CH_007", "CH_039"]
## 旧版三星盾卫对照（带史莱姆幼体，4 守卫）
const SHIELD5_OLD_IDS := ["CH_019", "CH_001", "CH_017", "CH_038", "CH_007"]
## 三星盾卫 + 战帮大旗（6 人口，盾卫攒 300 永久生命）
const SHIELD_BANNER_IDS := ["CH_009", "CH_019", "CH_018", "CH_023", "CH_001", "CH_017"]
## 5 兽人 + 兽人转骑士（6 人口）
const TRANS_IDS := ["CH_009", "CH_004", "CH_018", "CH_019", "CH_023", "CH_001"]
## 群葬（2 兽人 + 4 亡灵，6 人口）
const GRAVE_IDS := ["CH_009", "CH_023", "CH_010", "CH_017", "CH_021", "CH_028"]

var _orc_cli: Dictionary = {}
var _unit_over: Dictionary = {}
var _gob_cli: Array = []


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
	for kv2: String in str(_cli.get("o", "")).split(",", false):
		var p := kv2.split(":")
		if p.size() == 2:
			_orc_cli[p[0]] = float(p[1]) if p[1].contains(".") else int(p[1])
	for grp: String in str(_cli.get("u", "")).split(",", false):
		var gp := grp.split(":")
		if gp.size() == 2:
			var fields := {}
			for fp: String in gp[1].split(";", false):
				var kvp := fp.split("=")
				if kvp.size() == 2:
					fields[kvp[0]] = int(kvp[1])
			_unit_over[gp[0]] = fields
	if _cli.has("gob"):
		for gs: String in str(_cli["gob"]).split(",", false):
			_gob_cli.append(int(gs))
	var part: String = str(_cli.get("part", "all"))
	var seeds: int = int(_cli.get("seeds", "40"))
	var fm_lineups := float(_cli.get("fm_lineups", "1.10"))
	var fm_tiers := float(_cli.get("fm_tiers", "1.10"))
	var fm_star := float(_cli.get("fm_star", "1.00"))
	var fm_equip := float(_cli.get("fm_equip", "1.10"))
	var fm_grave := float(_cli.get("fm_grave", "1.10"))
	if part == "all" or part == "lineups":
		_run_lineups(seeds, fm_lineups)
	if part == "all" or part == "tiers":
		_run_tiers(seeds, fm_tiers)
	if part == "all" or part == "star":
		_run_star(seeds, fm_star)
	if part == "all" or part == "equip":
		_run_equip(seeds, fm_equip)
	if part == "all" or part == "grave":
		_run_grave(seeds, fm_grave)
	if part == "all" or part == "weakness":
		_run_weakness(seeds, 1.00)
	if part == "all" or part == "banner":
		_run_banner(seeds, 1.50)
	if part == "probe":
		_run_probe(seeds)
	quit(0)


func _beat(ids: Array, seed: int, cfg: Dictionary, foes: Array = [], fm: float = 1.10) -> Dictionary:
	var foe_ids: Array = foes if not foes.is_empty() else FOES6["兽人"]
	var a := _build(ids, 0, seed, cfg)
	for u: BattleUnit in a:
		if _unit_over.has(u.id):
			var fo: Dictionary = _unit_over[u.id]
			if fo.has("hp"):
				u.max_hp = int(round(float(fo["hp"]) * Economy.star_hp_mult(u.star)))
				u.hp = u.max_hp
			if fo.has("atk"):
				u.atk = int(round(float(fo["atk"]) * Economy.star_atk_mult(u.star)))
			if fo.has("def"):
				u.defense = int(fo["def"])
			if fo.has("mana"):
				u.max_mana = int(fo["mana"])
	var b := _build(foe_ids, 1, seed, {})
	var equips: Dictionary = cfg.get("equips", {})
	if not equips.is_empty():
		for u: BattleUnit in a:
			var eq_list: Variant = equips.get(u.id, [])
			if eq_list is Array:
				for eq: Variant in eq_list:
					var s := str(eq)
					if s != "":
						u.equips.append(s)
	LegacyDwarf.restore_old_stats(b, 1)
	LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	for u: BattleUnit in b:
		u.max_hp = maxi(1, int(round(float(u.max_hp) * fm)))
		u.hp = u.max_hp
		u.atk = int(round(float(u.atk) * fm))
	LegacyHunt.freeze_old_hunt_side(b, _chars_rows, 1)
	LegacyMage.freeze_old_mage_side(b, _chars_rows, 1)
	LegacyElf.freeze_old_elf_side(b, _chars_rows, 1)
	LegacyDwarf.freeze_old_dwarf_side(b, _chars_rows, 1)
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
	var orc_r := OrcRules.new()
	orc_r.enabled = [true, false]
	for k: String in _orc_cli.keys():
		orc_r.set(k, _orc_cli[k])
	var orc_ov: Dictionary = cfg.get("orc_override", {})
	for k2: String in orc_ov.keys():
		orc_r.set(k2, orc_ov[k2])
	if cfg.has("force_tier"):
		orc_r.force_orc_tier = int(cfg["force_tier"])
	elif _cli.has("force_tier"):
		orc_r.force_orc_tier = int(_cli["force_tier"])
	if not _gob_cli.is_empty():
		orc_r.goblin_call_by_star = _gob_cli.duplicate()
	sim.rules.append(orc_r)
	sim.rules.append(LegacyMage.make_mage_rule(true))
	sim.rules.append(LegacyElf.make_arrow_rule(true))
	for ov: Array in [
		[human_r, cfg.get("human_override", {})],
		[oath_r, cfg.get("oath_override", {})],
		[curse_r, cfg.get("curse_override", {})],
		[blood_r, cfg.get("blood_override", {})],
	]:
		var target_rule: BattleRule = ov[0]
		var values: Dictionary = ov[1]
		for k3: String in values.keys():
			target_rule.set(k3, values[k3])
	_apply_synergies(res, a)
	_apply_synergies(res, b)
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u: BattleUnit in order_units:
		sim.add_unit(u)
	var stats := {"tokens_made": 0}
	sim.event_sink = func(event: String, payload: Dictionary) -> void:
		if event == "on_spawn":
			var sp: Variant = payload.get("unit", null)
			if sp is BattleUnit and (sp as BattleUnit).is_token:
				stats["tokens_made"] = int(stats["tokens_made"]) + 1
	var peak := 0
	while not sim.is_over() and sim.tick < BattleSim.MAX_TICKS:
		sim.step()
		var tok := 0
		for u: BattleUnit in sim.units:
			if u != null and u.is_token and u.is_alive():
				tok += 1
		if tok > peak:
			peak = tok
	var winner := -1
	if sim.side_alive(1) == 0 and sim.side_alive(0) > 0:
		winner = 0
	elif sim.side_alive(0) == 0 and sim.side_alive(1) > 0:
		winner = 1
	return {
		"win": 1 if winner == 0 else 0, "winner": winner, "tick": sim.tick,
		"tokens_made": int(stats["tokens_made"]), "peak": peak,
		"tier": orc_r.orc_tier(0),
	}


func _agg_custom(label: String, ids: Array, cfg: Dictionary, fm: float, seeds: int, foe_ids: Array) -> Dictionary:
	var wins := 0
	var fights := 0
	var timeouts := 0
	var tick_sum := 0
	for s: int in range(seeds):
		var c := cfg.duplicate(true)
		c["seed"] = s
		var r := _beat(ids, s, c, foe_ids, fm)
		fights += 1
		wins += int(r["win"])
		if int(r["winner"]) == -1:
			timeouts += 1
		tick_sum += int(r["tick"])
	var n := maxi(1, fights)
	return {
		"label": label, "fights": fights, "wins": wins, "timeouts": timeouts,
		"win_rate": 100.0 * float(wins) / float(n),
		"avg_tick": float(tick_sum) / float(n),
	}


func _agg(label: String, ids: Array, cfg: Dictionary, fm: float, seeds: int, foes: Array = FOE_NAMES) -> Dictionary:
	var wins := 0
	var fights := 0
	var timeouts := 0
	var tick_sum := 0
	var peak_sum := 0
	var made_sum := 0
	var per := {}
	for foe_name: String in foes:
		var w := 0
		var fl: Array = FOES6.get(foe_name, [])
		for s: int in range(seeds):
			var c := cfg.duplicate(true)
			c["seed"] = s
			var r := _beat(ids, s, c, fl, fm)
			fights += 1
			wins += int(r["win"])
			w += int(r["win"])
			if int(r["winner"]) == -1:
				timeouts += 1
			tick_sum += int(r["tick"])
			peak_sum += int(r["peak"])
			made_sum += int(r["tokens_made"])
		per[foe_name] = w
	var n := maxi(1, fights)
	return {
		"label": label, "fights": fights, "wins": wins, "timeouts": timeouts,
		"win_rate": 100.0 * float(wins) / float(n),
		"avg_tick": float(tick_sum) / float(n),
		"avg_peak": float(peak_sum) / float(n),
		"avg_made": float(made_sum) / float(n),
		"per_foe": per,
	}


func _print_agg(a: Dictionary, ids: Array, fm: float) -> void:
	print("%-14s 价%3d 人口%d | 胜率 %5.1f%% | 均 %.1f 秒 | 召 %.1f 峰值 %.1f | 超时 %d | %s" % [
		str(a["label"]), _lineup_cost(ids), ids.size(), float(a["win_rate"]),
		float(a["avg_tick"]) / 10.0, float(a["avg_made"]), float(a["avg_peak"]),
		int(a["timeouts"]), str(a["per_foe"])])


func _run_lineups(seeds: int, fm: float) -> void:
	print("== 1) 战帮主力阵容 vs 6 对手（%d 种子 / fm=%.2f / 无装备） ==" % [seeds, fm])
	var a := _agg("铺满棋盘", WARBAND6_IDS, {}, fm, seeds)
	_print_agg(a, WARBAND6_IDS, fm)
	var b := _agg("酋长冲锋", CHIEF_IDS, {}, fm, seeds)
	_print_agg(b, CHIEF_IDS, fm)


func _run_tiers(seeds: int, fm: float) -> void:
	print("== 2) 6 兽人固定阵容 强制 0/2/4/6 档（%d 种子 / fm=%.2f） ==" % [seeds, fm])
	var prev := -1.0
	for row: Array in [["0 档", 0], ["2 档", 1], ["4 档", 2], ["6 档", 3]]:
		var ag := _agg(str(row[0]), WARBAND6_IDS, {"force_tier": int(row[1])}, fm, seeds)
		var d := 0.0 if prev < 0.0 else float(ag["win_rate"]) - prev
		print("%-4s 胜率 %5.1f%% 较上档 %+5.1fpp | 均 %.1f 秒 | 召 %.1f 峰值 %.1f" % [
			str(row[0]), float(ag["win_rate"]), d, float(ag["avg_tick"]) / 10.0,
			float(ag["avg_made"]), float(ag["avg_peak"])])
		prev = float(ag["win_rate"])


func _run_star(seeds: int, fm: float) -> void:
	print("== 3) 赌低费同期：三星哥布林 vs 同队三星对照（%d 种子 / fm=%.2f） ==" % [seeds, fm])
	var g1 := _agg("哥布林1星", GOBLIN5_IDS, {"stars": {"CH_009": 1, "CH_001": 2}}, fm, seeds)
	_print_agg(g1, GOBLIN5_IDS, fm)
	var g2 := _agg("哥布林2星", GOBLIN5_IDS, {"stars": {"CH_009": 2, "CH_001": 2}}, fm, seeds)
	_print_agg(g2, GOBLIN5_IDS, fm)
	var g3 := _agg("哥布林3星", GOBLIN5_IDS, {"stars": {"CH_009": 3, "CH_001": 2}}, fm, seeds)
	_print_agg(g3, GOBLIN5_IDS, fm)
	# 同队对照（骑士 2★，其余 1★；同队只指定 1 名 3★，空 = 全队无 3★）
	var rows: Array = [
		["兽人队-步兵3星", GOBLIN5_IDS, "CH_018"],
		["兽人队-盾卫3星", GOBLIN5_IDS, "CH_019"],
		["恶魔队-无3星", DEMON5_IDS, ""],
		["恶魔队-术士3星", DEMON5_IDS, "CH_016"],
		["守卫队-无3星", SHIELD5_IDS, ""],
		["守卫队-盾卫3星", SHIELD5_IDS, "CH_019"],
	]
	var wr := {}
	for row: Array in rows:
		var st := {"CH_001": 2}
		if str(row[2]) != "":
			st[str(row[2])] = 3
		var ag := _agg(str(row[0]), row[1], {"stars": st}, fm, seeds)
		_print_agg(ag, row[1], fm)
		wr[str(row[0])] = float(ag["win_rate"])
	print("兽人队三张3星：步兵 %.1f%% / 盾卫 %.1f%% / 哥布林 %.1f%%（哥布林最弱）" % [
		float(wr.get("兽人队-步兵3星", 0.0)), float(wr.get("兽人队-盾卫3星", 0.0)), float(g3["win_rate"])])
	print("哥布林3星-1星 %+.1fpp；恶魔队3星-无3星 %+.1fpp；守卫队3星-无3星 %+.1fpp" % [
		float(g3["win_rate"]) - float(g1["win_rate"]),
		float(wr.get("恶魔队-术士3星", 0.0)) - float(wr.get("恶魔队-无3星", 0.0)),
		float(wr.get("守卫队-盾卫3星", 0.0)) - float(wr.get("守卫队-无3星", 0.0))])


func _run_equip(seeds: int, fm: float) -> void:
	print("== 4) 战帮装备逐件 vs 同角色基础装备对照（%d 种子 / fm=%.2f） ==" % [seeds, fm])
	var cases: Array = [
		{"id": "EQP_007", "name": "领军旗枪", "rarity": "优质", "ids": WARBAND6_IDS, "carrier": "CH_042",
			"new": ["EQP_007"], "control": ["EQP_002"]},
		{"id": "EQP_008", "name": "围猎矛", "rarity": "优质", "ids": WARBAND6_IDS, "carrier": "CH_004",
			"new": ["EQP_008"], "control": ["EQP_002"]},
		{"id": "EQP_009", "name": "兽骨哨", "rarity": "优质", "ids": WARBAND6_IDS, "carrier": "CH_023",
			"new": ["EQP_009"], "control": ["EQP_004"]},
		{"id": "EQP_010", "name": "兽皮盾", "rarity": "优质", "ids": WARBAND6_IDS, "carrier": "CH_019",
			"new": ["EQP_010"], "control": ["EQP_003"]},
		{"id": "EQP_033", "name": "战帮大旗", "rarity": "传说", "ids": WARBAND6_IDS, "carrier": "CH_019",
			"new": ["EQP_033"], "control": ["EQP_002", "EQP_004"]},
		{"id": "EQP_034", "name": "兽人转", "rarity": "传说", "ids": TRANS_IDS, "carrier": "CH_001",
			"new": ["EQP_034"], "control": ["EQP_001"]},
	]
	var eq_filter := str(_cli.get("eqs", ""))
	for row: Dictionary in cases:
		if eq_filter != "" and not eq_filter.split(",", false).has(str(row["id"])):
			continue
		var extra: Dictionary = (row.get("extra", {}) as Dictionary).duplicate(true)
		var cfg_new := extra.duplicate(true)
		cfg_new["equips"] = {str(row["carrier"]): row["new"]}
		var cfg_ctl := extra.duplicate(true)
		cfg_ctl["equips"] = {str(row["carrier"]): row["control"]}
		var ids: Array = row["ids"]
		var ag := _agg(str(row["name"]), ids, cfg_new, fm, seeds)
		var cg := _agg(str(row["name"]) + "对照", ids, cfg_ctl, fm, seeds)
		var diff := float(ag["win_rate"]) - float(cg["win_rate"])
		var target := "目标 +5~20" if str(row["rarity"]) == "优质" else "目标 +15~35"
		print("%s %-6s %s：新 %5.1f%% / 对照 %5.1f%% = %+5.1fpp（%s） 召 %.1f 峰值 %.1f" % [
			str(row["id"]), str(row["name"]), str(row["rarity"]), float(ag["win_rate"]),
			float(cg["win_rate"]), diff, target, float(ag["avg_made"]), float(ag["avg_peak"])])
	# 万军王冠（神话，参考；不套用传说胜率目标）
	var crown_cfg := {"equips": {"CH_019": ["EQP_035"]}}
	var ag_cr := _agg("万军王冠", WARBAND6_IDS, crown_cfg, fm, seeds)
	var ag_no := _agg("无王冠", WARBAND6_IDS, {}, fm, seeds)
	print("EQP_035 万军王冠（参考）：带 %5.1f%% / 不带 %5.1f%% = %+5.1fpp，召 %.1f 峰值 %.1f" % [
		float(ag_cr["win_rate"]), float(ag_no["win_rate"]),
		float(ag_cr["win_rate"]) - float(ag_no["win_rate"]),
		float(ag_cr["avg_made"]), float(ag_cr["avg_peak"])])


func _run_grave(seeds: int, fm: float) -> void:
	print("== 5) 群葬：2 兽人 + 4 亡灵（%d 种子 / fm=%.2f） ==" % [seeds, fm])
	var without := _agg("不带群葬坑", GRAVE_IDS, {}, fm, seeds)
	_print_agg(without, GRAVE_IDS, fm)
	var with_pit := _agg("带群葬坑", GRAVE_IDS, {"relics": ["REL_009"]}, fm, seeds)
	_print_agg(with_pit, GRAVE_IDS, fm)
	print("群葬坑：带 %.1f%% / 不带 %.1f%%（目标带坑 <= 75%%）" % [
		float(with_pit["win_rate"]), float(without["win_rate"])])


## 弱点检验（docs §9）：fm=1.00，四组对手。
func _run_weakness(seeds: int, fm: float) -> void:
	print("== 6) 弱点检验（%d 种子 × 4 对手 / fm=%.2f） ==" % [seeds, fm])
	var foes: Array = [
		["焰狱法师队", ["CH_032", "CH_026", "CH_016", "CH_001", "CH_006", "CH_007"]],
		["诅咒蔓延", ["CH_016", "CH_008", "CH_033", "CH_001", "CH_006", "CH_007"]],
		["铁壁反击", ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_040"]],
		["6亡灵", ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021", "CH_028"]],
	]
	for line: Array in [["铺满棋盘", WARBAND6_IDS], ["酋长冲锋", CHIEF_IDS]]:
		var s := str(line[0])
		for fo: Array in foes:
			var ag := _agg_custom(str(fo[0]), line[1], {}, fm, seeds, fo[1])
			s += " | %s %.1f%%(超时%d)" % [str(fo[0]), float(ag["win_rate"]), int(ag["timeouts"])]
		print(s)


## 盾卫大旗试算（docs §6）：fm=1.50，三星盾卫 + 300 永久生命；哥布林 2★、骑士 2★。
func _run_banner(seeds: int, fm: float) -> void:
	print("== 7) 盾卫大旗试算（%d 种子 / fm=%.2f / 300 永久生命） ==" % [seeds, fm])
	var stars := {"CH_019": 3, "CH_009": 2, "CH_001": 2}
	var base := {"stars": stars, "perm": {"CH_019": 300}}
	var rows: Array = [
		["不带大旗", base.duplicate(true)],
		["只加生命(大旗攻击0)", base.merged({"equips": {"CH_019": ["EQP_033"]}, "orc_override": {"banner_atk_pct": 0.0}}, true)],
		["带战帮大旗", base.merged({"equips": {"CH_019": ["EQP_033"]}}, true)],
	]
	var no_vals := {}
	var full := 0.0
	for row: Array in rows:
		var ag := _agg(str(row[0]), SHIELD_BANNER_IDS, row[1], fm, seeds)
		_print_agg(ag, SHIELD_BANNER_IDS, fm)
		if str(row[0]) == "不带大旗":
			no_vals = {"wr": float(ag["win_rate"])}
		elif str(row[0]) == "带战帮大旗":
			full = float(ag["win_rate"])
	print("大旗增益：带 %.1f%% / 不带 %.1f%% = %+.1fpp" % [full, float(no_vals.get("wr", 0.0)), full - float(no_vals.get("wr", 0.0))])


func _run_probe(seeds: int) -> void:
	var fms: Array = []
	for raw: String in str(_cli.get("probe_fms", "1.1,1.2,1.3,1.4,1.5,1.6,1.8,2.0")).split(",", false):
		fms.append(float(raw))
	var rows: Array = [
		["铺满棋盘", WARBAND6_IDS, {}],
		["酋长冲锋", CHIEF_IDS, {}],
		["哥布林3星", GOBLIN5_IDS, {"stars": {"CH_009": 3, "CH_001": 2}}],
		["哥布林1星", GOBLIN5_IDS, {"stars": {"CH_009": 1, "CH_001": 2}}],
		["恶魔3星", DEMON5_IDS, {"stars": {"CH_001": 2, "CH_016": 3}}],
		["盾卫3星", SHIELD5_IDS, {"stars": {"CH_019": 3, "CH_001": 2, "CH_017": 2, "CH_038": 2, "CH_007": 2}}],
		["群葬", GRAVE_IDS, {"relics": ["REL_009"]}],
	]
	for row: Array in rows:
		var line := str(row[0])
		for f: float in fms:
			var ag := _agg(str(row[0]), row[1], row[2], f, seeds)
			line += " | %.2f:%.0f" % [f, float(ag["win_rate"])]
		print(line)
