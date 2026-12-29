# -*- coding: utf-8 -*-
## 狩猎（野兽 + 刺客）模拟：真实 BattleSim + 全部规则；side 0 启用 HuntRules，side 1 冻结成旧兽人+旧狩猎占位羁绊。
## 运行：tools\godot\Godot_v4.7-stable_win64_console.exe --headless --path . -s res://scripts/dev/sim_hunt.gd -- part=all seeds=40
## 可选：part=lineups|nightmare|wolf|back|nohop|warband|equip|weakness|all；fm_lineups/fm_equip/...；seeds=40
extends "res://scripts/dev/sim_blood.gd"

## 猎群（4 刺客 + 4 野兽，140 金）
const HUNT_PACK_IDS := ["CH_011", "CH_031", "CH_044", "CH_014", "CH_004", "CH_046"]
## 暗杀团（6 刺客，170 金）
const ASSASSIN_TEAM_IDS := ["CH_004", "CH_046", "CH_011", "CH_022", "CH_028", "CH_031"]
## 噩梦连杀（210 金）
const NIGHTMARE_IDS := ["CH_045", "CH_031", "CH_011", "CH_004", "CH_001", "CH_007"]
## 巨熊猎群（220 金）
const BEAR_HUNT_IDS := ["CH_029", "CH_031", "CH_014", "CH_011", "CH_004", "CH_046"]
## 三星狼（5 人口，90 金）
const WOLF3_IDS := ["CH_011", "CH_044", "CH_004", "CH_046", "CH_022"]
## 猎群 140 金五组双开档位组合（0+0 / 2+2 / 4+2 / 2+4 / 4+4）
const COMBO_LINEUPS := [
	{"key": "0+0", "name": "猎群 0+0档", "ids": HUNT_PACK_IDS, "hunt_override": {"force_assassin_tier": 0, "force_beast_tier": 0}},
	{"key": "2+2", "name": "猎群 2+2档", "ids": HUNT_PACK_IDS, "hunt_override": {"force_assassin_tier": 1, "force_beast_tier": 1}},
	{"key": "4+2", "name": "猎群 4+2档", "ids": HUNT_PACK_IDS, "hunt_override": {"force_assassin_tier": 2, "force_beast_tier": 1}},
	{"key": "2+4", "name": "猎群 2+4档", "ids": HUNT_PACK_IDS, "hunt_override": {"force_assassin_tier": 1, "force_beast_tier": 2}},
	{"key": "4+4", "name": "猎群 4+4档", "ids": HUNT_PACK_IDS, "hunt_override": {"force_assassin_tier": 2, "force_beast_tier": 2}},
]
## 战帮（新规则后：哥布林改战士）
const WARBAND6_IDS := ["CH_009", "CH_004", "CH_018", "CH_019", "CH_023", "CH_042"]
const GRAVE_IDS := ["CH_009", "CH_023", "CH_010", "CH_017", "CH_021", "CH_028"]
const UNDEAD6_IDS := ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021", "CH_028"]

var _hunt_cli: Dictionary = {}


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
			_hunt_cli[kv[0].strip_edges()] = kv[1].strip_edges()
	var part: String = str(_hunt_cli.get("part", "all"))
	var seeds: int = int(_hunt_cli.get("seeds", "40"))
	var fm_lineups := float(_hunt_cli.get("fm_lineups", "1.10"))
	var fm_wolf := float(_hunt_cli.get("fm_wolf", "1.00"))
	var fm_equip := float(_hunt_cli.get("fm_equip", "1.10"))
	if part == "all" or part == "lineups":
		_h_run_lineups(seeds, fm_lineups, fm_wolf)
	if part == "all" or part == "nightmare":
		_h_run_nightmare_bear(seeds, fm_lineups)
	if part == "all" or part == "wolf":
		_h_run_wolf(seeds, fm_wolf)
	if part == "all" or part == "back":
		_h_run_back(seeds, fm_lineups)
	if part == "all" or part == "nohop":
		_h_run_nohop(seeds, fm_lineups)
	if part == "all" or part == "warband":
		_h_run_warband(seeds, fm_lineups)
	if part == "all" or part == "equip":
		_h_run_equip(seeds, fm_equip)
	if part == "all" or part == "weakness":
		_h_run_weakness(seeds)
	quit(0)


func _trait(u: BattleUnit, cat: String, nm: String) -> bool:
	return SynergyCalculator.unit_has_trait(u, cat, nm, _chars_rows)


func _place_side0(a: Array, place: String) -> void:
	var counts := SynergyCalculator.count_traits(a, _chars_rows, [])
	var sin_count := int((counts["class"] as Dictionary).get("刺客", {}).get("count", 0))
	var used := {}
	for grp: int in 3:
		for raw: Variant in a:
			if not (raw is BattleUnit):
				continue
			var u := raw as BattleUnit
			var jumper := (sin_count >= 2 and _trait(u, "class", "刺客")) or u.equips.has("EQP_051")
			var g := 2 if jumper else (1 if u.attack_range > 1 else 0)
			if g != grp:
				continue
			var cols: Array
			if place == "back":
				cols = [[1, 0], [0, 1], [0, 1]][g]
			elif place == "allfront":
				cols = [[3, 2], [2, 1], [3, 2]][g]
			else:
				cols = [[3, 2], [1, 0], [0, 1]][g]
			var rows_order: Array = [1, 2, 0, 3] if g == 0 else [0, 3, 1, 2]
			var done := false
			for cx: int in cols:
				for cy: int in rows_order:
					if not done and not used.has(Vector2i(cx, cy)):
						used[Vector2i(cx, cy)] = true
						u.x = cx
						u.y = cy
						done = true


func _fight_hunt(ids: Array, seed: int, cfg: Dictionary = {}) -> Dictionary:
	var foe_ids: Array = cfg.get("foes", FOES6["兽人"])
	var fm := float(cfg.get("fm", 1.10))
	var a := _build(ids, 0, seed, cfg)
	var equips: Dictionary = cfg.get("equips", {})
	if not equips.is_empty():
		for raw: Variant in a:
			if not (raw is BattleUnit):
				continue
			var u := raw as BattleUnit
			var list: Variant = equips.get(u.id, [])
			if list is Array:
				for eq: Variant in list:
					var s := str(eq)
					if s != "":
						u.equips.append(s)
	var b := _build(foe_ids, 1, seed, {})
	# 冻结 side 1：旧兽人 + 旧狩猎占位羁绊；fm 缩放保持与 sim_blood 相同顺序。
	LegacyDwarf.restore_old_stats(b, 1)
	LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	for u2: BattleUnit in b:
		u2.max_hp = maxi(1, int(round(float(u2.max_hp) * fm)))
		u2.hp = u2.max_hp
		u2.atk = int(round(float(u2.atk) * fm))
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
	sim.relics_by_side[0] = relics0.duplicate()
	sim.relics_by_side[1] = []
	sim.rules.append(RelicRules.new(sim.relics_by_side))
	sim.rules.append(LegacyOrc.make_orc_rule(true))
	var hunt_r := HuntRules.new()
	hunt_r.enabled = [true, false]
	for k: String in (cfg.get("hunt_override", {}) as Dictionary).keys():
		hunt_r.set(k, cfg["hunt_override"][k])
	sim.rules.append(hunt_r)
	sim.rules.append(LegacyMage.make_mage_rule(true))
	sim.rules.append(LegacyElf.make_arrow_rule(true))
	if cfg.has("place"):
		_place_side0(a, str(cfg["place"]))
	_apply_synergies(res, a)
	_apply_synergies(res, b)
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u3: BattleUnit in order_units:
		sim.add_unit(u3)
	var winner := sim.run()
	return {
		"win": 1 if winner == 0 else 0, "winner": winner, "tick": sim.tick,
		"points": hunt_r.battle_points(0), "loot": hunt_r.loot_count(0),
	}


func _aggregate_hunt(label: String, ids: Array, cfg: Dictionary, fm: float, seeds: int,
		foes: Array = FOE_NAMES, ref_v: float = -1.0) -> Dictionary:
	var wins := 0
	var n := 0
	var tick_sum := 0
	var pts_sum := 0
	var loot_sum := 0
	var timeouts := 0
	var per: Array = []
	for foe_name: String in foes:
		var w := 0
		var foe_ids: Array = FOES6.get(foe_name, [])
		if cfg.has("foes_override"):
			foe_ids = cfg["foes_override"]
		for s: int in range(seeds):
			var c := cfg.duplicate(true)
			c["fm"] = fm
			c["foes"] = foe_ids
			var r := _fight_hunt(ids, s, c)
			wins += int(r["win"])
			w += int(r["win"])
			n += 1
			tick_sum += int(r["tick"])
			pts_sum += int(r["points"])
			loot_sum += int(r["loot"])
			if int(r["winner"]) == -1:
				timeouts += 1
		per.append(w)
	var rate := 100.0 * float(wins) / float(maxi(1, n))
	var ref_txt := ""
	if ref_v >= 0.0:
		ref_txt = " 参考%.0f 差%+.0f" % [ref_v, rate - ref_v]
	print("%-24s 价%-3d 胜率 %5.1f%%%s | %.1fs 超时%d 积分%.1f 战利%.1f | %s" % [
		label, _lineup_cost(ids), rate, ref_txt, float(tick_sum) / float(maxi(1, n)) / 10.0,
		timeouts, float(pts_sum) / float(maxi(1, n)), float(loot_sum) / float(maxi(1, n)), str(per)])
	return {"rate": rate, "wins": wins, "n": n, "tick": float(tick_sum) / float(maxi(1, n)),
		"points": float(pts_sum) / float(maxi(1, n)), "loot": float(loot_sum) / float(maxi(1, n))}


func _h_run_lineups(seeds: int, fm: float, _fm_wolf: float) -> void:
	print("== 1) 猎群 140 金双开档位组合（%d 种子 × 6 对手 / fm=%.2f / 前站）==" % [seeds, fm])
	var refs := {"0+0": 0.0, "2+2": 15.0, "4+2": 29.0, "2+4": 43.0, "4+4": 61.0}
	for row: Dictionary in COMBO_LINEUPS:
		_aggregate_hunt(str(row["name"]), row["ids"],
			{"place": "front", "hunt_override": row["hunt_override"]}, fm, seeds, FOE_NAMES, float(refs[str(row["key"])]))
	print("== 2) 暗杀团 170 金：强制 0/2/4/6 刺客档（%d 种子 × 6 对手 / fm=%.2f）==" % [seeds, fm])
	var arefs := {0: 0.0, 1: 18.0, 2: 26.0, 3: 56.0}
	for tier: int in [0, 1, 2, 3]:
		var label_t := [0, 2, 4, 6][tier] as int
		_aggregate_hunt("暗杀团 %d刺客档" % label_t, ASSASSIN_TEAM_IDS,
			{"place": "front", "hunt_override": {"force_assassin_tier": tier}}, fm, seeds, FOE_NAMES, float(arefs[tier]))



func _h_run_nightmare_bear(seeds: int, fm: float) -> void:
	print("== 4) 噩梦连杀 210 金 / 巨熊猎群 220 金（%d 种子 × 6 对手 / fm=%.2f / 前站）==" % [seeds, fm])
	_aggregate_hunt("噩梦连杀", NIGHTMARE_IDS, {"place": "front"}, fm, seeds, FOE_NAMES, 53.0)
	_aggregate_hunt("巨熊猎群", BEAR_HUNT_IDS, {"place": "front"}, fm, seeds, FOE_NAMES, 79.0)


func _h_run_wolf(seeds: int, fm: float) -> void:
	print("== 4b) 三星狼（倍率 %.2f，5 人口）==" % fm)
	var refs := {1: 8.0, 2: 65.0, 3: 92.0}
	for star: int in [1, 2, 3]:
		_aggregate_hunt("三星狼 狼%d星" % star, WOLF3_IDS,
			{"place": "front", "stars": {"CH_011": star}}, fm, seeds, FOE_NAMES, float(refs[star]))


func _h_run_back(seeds: int, fm: float) -> void:
	print("== 5) 全员站后（%d 种子 × 6 对手 / fm=%.2f）==" % [seeds, fm])
	var rows: Array = [
		["猎群站后", HUNT_PACK_IDS, 65.0],
		["噩梦连杀站后", NIGHTMARE_IDS, 61.0],
		["巨熊猎群站后", BEAR_HUNT_IDS, 85.0],
	]
	for row: Array in rows:
		_aggregate_hunt(str(row[0]), row[1], {"place": "back"}, fm, seeds, FOE_NAMES, float(row[2]))


func _h_run_nohop(seeds: int, fm: float) -> void:
	print("== 6) 猎群不跳（%d 种子 × 6 对手 / fm=%.2f）==" % [seeds, fm])
	_aggregate_hunt("猎群不跳", HUNT_PACK_IDS,
		{"place": "front", "hunt_override": {"jump_enabled": false}}, fm, seeds, FOE_NAMES, 31.0)
	print("== 6b) 猎群 vs 6 亡灵（%d 种子 / fm=1.00）==" % seeds)
	var wins := 0
	for s: int in range(seeds):
		var r := _fight_hunt(HUNT_PACK_IDS, s, {"place": "front", "fm": 1.00, "foes": UNDEAD6_IDS})
		wins += int(r["win"])
	print("猎群 vs 6亡灵          胜率 %5.1f%% 参考0 差%+.0f" % [100.0 * wins / float(seeds), 100.0 * wins / float(seeds)])


func _h_run_warband(seeds: int, fm: float) -> void:
	print("== 7) 战帮铺满棋盘 / 群葬（新规则后：哥布林改战士 / %d 种子 × 6 对手 / fm=%.2f）==" % [seeds, fm])
	_aggregate_hunt("铺满棋盘", WARBAND6_IDS, {"place": "front"}, fm, seeds, FOE_NAMES, 37.0)
	_aggregate_hunt("群葬", GRAVE_IDS, {"place": "front"}, fm, seeds, FOE_NAMES, 36.0)


func _h_run_equip(seeds: int, fm: float) -> void:
	print("== 8) 装备提升（%d 种子 × 6 对手 / fm=%.2f）==" % [seeds, fm])
	# 每一项：名称, 阵容, 携带者, 新装备, 对照装备, 参考提升
	var cases: Array = [
		["鹰眼护符(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_011"], ["EQP_004"], 1.0],
		["鹰眼护符(梦魇/噩梦)", NIGHTMARE_IDS, "CH_045", ["EQP_011"], ["EQP_004"], 14.0],
		["穿心锥(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_012"], ["EQP_002"], 6.0],
		["断魂刃(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_036"], ["EQP_004", "EQP_002"], 30.0],
		["断魂刃(狼/猎群)", HUNT_PACK_IDS, "CH_011", ["EQP_036"], ["EQP_004", "EQP_002"], 19.0],
		["疾影靴(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_046"], ["EQP_006"], 12.0],
		["会心法典(梦魇/噩梦)", NIGHTMARE_IDS, "CH_045", ["EQP_047"], ["EQP_005"], 11.0],
		["剥皮刀(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_048"], ["EQP_001"], 5.0],
		["处决斧(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_049"], ["EQP_001"], 13.0],
		["夜行斗篷(影豹/猎群)", HUNT_PACK_IDS, "CH_031", ["EQP_050"], ["EQP_003"], 12.0],
		["猎靴(巨熊/巨熊猎群)", BEAR_HUNT_IDS, "CH_029", ["EQP_051"], ["EQP_006"], 9.0],
		["猎王之牙(梦魇/噩梦)", NIGHTMARE_IDS, "CH_045", ["EQP_052"], ["EQP_001", "EQP_001"], 32.0],
		["刺客转(巨熊/4野兽3刺)", ["CH_029", "CH_031", "CH_014", "CH_011", "CH_004", "CH_007"], "CH_029", ["EQP_053"], ["EQP_001"], 25.0],
		["野兽转(骑士/4野3刺)", ["CH_011", "CH_031", "CH_044", "CH_004", "CH_046", "CH_001"], "CH_001", ["EQP_054"], ["EQP_001"], 30.0],
	]
	for row: Array in cases:
		var ids: Array = row[1]
		var carrier := str(row[2])
		var new_eq: Array = row[3]
		var ctrl_eq: Array = row[4]
		var ref_imp := float(row[5])
		var ag_new := _aggregate_hunt("%s 新装" % str(row[0]), ids,
			{"place": "front", "equips": {carrier: new_eq}}, fm, seeds, FOE_NAMES, -1.0)
		# 对照只打印差值（不重复长输出）
		var wins_c := 0
		var n_c := 0
		for foe_name: String in FOE_NAMES:
			for s: int in range(seeds):
				var r := _fight_hunt(ids, s, {"place": "front", "fm": fm, "foes": FOES6[foe_name], "equips": {carrier: ctrl_eq}})
				wins_c += int(r["win"])
				n_c += 1
		var ctrl_rate := 100.0 * float(wins_c) / float(maxi(1, n_c))
		var diff := float(ag_new["rate"]) - ctrl_rate
		print("%-24s 新 %5.1f%% / 对照 %5.1f%% = %+5.1fpp  参考 +%.0f 差 %+.0fpp" % [
			str(row[0]), float(ag_new["rate"]), ctrl_rate, diff, ref_imp, diff - ref_imp])
	# 狩猎王冠：神话，对照不带
	var crown_ag := _aggregate_hunt("狩猎王冠(影豹/猎群)", HUNT_PACK_IDS,
		{"place": "front", "equips": {"CH_031": ["EQP_055"]}}, fm, seeds, FOE_NAMES, -1.0)
	var no_eq := _aggregate_hunt("猎群无装", HUNT_PACK_IDS, {"place": "front"}, fm, seeds, FOE_NAMES, -1.0)
	print("狩猎王冠 新 %5.1f%% / 不带 %5.1f%% = %+5.1fpp  参考 +19 差 %+.0fpp" % [
		float(crown_ag["rate"]), float(no_eq["rate"]), float(crown_ag["rate"]) - float(no_eq["rate"]),
		float(crown_ag["rate"]) - float(no_eq["rate"]) - 19.0])


func _h_run_weakness(seeds: int) -> void:
	print("== 9) 弱点参考（fm=1.00，%d 种子；设计稿 §10 对手）==" % seeds)
	var reps := [
		["6亡灵", UNDEAD6_IDS],
		["铁壁反击", ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_040"]],
	]
	var lineups := [
		["猎群", HUNT_PACK_IDS],
		["6刺客", ASSASSIN_TEAM_IDS],
		["噩梦连杀", NIGHTMARE_IDS],
		["巨熊猎群", BEAR_HUNT_IDS],
	]
	for rep: Array in reps:
		var parts: Array = []
		for lu: Array in lineups:
			var wins := 0
			for s: int in range(seeds):
				var r := _fight_hunt(lu[1], s, {"place": "front", "fm": 1.00, "foes": rep[1]})
				wins += int(r["win"])
			parts.append("%s %.1f%%" % [str(lu[0]), 100.0 * wins / float(seeds)])
		print("对%s：%s" % [str(rep[0]), " | ".join(parts)])
