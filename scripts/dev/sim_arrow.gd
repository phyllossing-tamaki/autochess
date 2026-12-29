# -*- coding: utf-8 -*-
## 箭雨（精灵 + 游侠）模拟：真实 BattleSim + 全部规则；side 0 启用 ArrowRules，side 1 旧基准冻结
## （LegacyOrc / LegacyHunt / LegacyMage / LegacyElf；newfoe 时对手用新规则且不冻结）。
## 运行：
##   tools\godot\Godot_v4.7-stable_win64_console.exe --headless --path . --quit-after 60000 -s res://scripts/dev/sim_arrow.gd -- part=ref1 seeds=40
## 可选 part：ref1|ref2|ref3|foes|equip1|equip2|equip3|equip4|equip5|equip6|custom|all
## custom 参数：ids=CH_030,... fm=1.10 seeds=40 rt= et= stars=CH_002:2 equips=CH_030:EQP_063+EQP_003 relics=REL_012 foe=兽人|猎群|CH_xxx,... newfoe=1 no_root=1 freeze_elf=1
## 站位照原型：_place_side0(front) + _cluster；6 组旧对手、默认倍率 1.10、40 种子、双方不带装备（自定义除外）。
extends "res://scripts/dev/sim_arcane.gd"

const LINEUP_STD := ["CH_030", "CH_002", "CH_050", "CH_048", "CH_014", "CH_040"]
const LINEUP_START := ["CH_002", "CH_051", "CH_014", "CH_040", "CH_001", "CH_006"]
const LINEUP_MUSKET := ["CH_025", "CH_040", "CH_002", "CH_014", "CH_001", "CH_006"]
const LINEUP_CURSE_ELF := ["CH_008", "CH_016", "CH_033", "CH_050", "CH_048", "CH_024"]
const LINEUP_ELF6 := ["CH_022", "CH_050", "CH_048", "CH_008", "CH_020", "CH_024"]
const LINEUP_UNDEAD_BOW := ["CH_051", "CH_014", "CH_002", "CH_040", "CH_017", "CH_012"]
const LINEUP_R5 := ["CH_002", "CH_051", "CH_014", "CH_050", "CH_048"]
const LINEUP_ARCANE_ELF4 := ["CH_049", "CH_047", "CH_020", "CH_048", "CH_050", "CH_024"]

const FOE_HUNT_PACK := ["CH_011", "CH_031", "CH_044", "CH_014", "CH_004", "CH_046"]
const FOE_SIN6 := ["CH_004", "CH_046", "CH_011", "CH_022", "CH_028", "CH_031"]
const FOE_IRON := ["CH_001", "CH_006", "CH_019", "CH_017", "CH_003", "CH_040"]
const FOE_UNDEAD6 := ["CH_010", "CH_038", "CH_017", "CH_012", "CH_021", "CH_028"]
const FOE_WARBAND := ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023", "CH_043"]
const FOE_NAMED := {
	"兽人": ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023", "CH_011"],
	"人族": ["CH_001", "CH_003", "CH_006", "CH_007", "CH_037", "CH_013"],
	"矮战": ["CH_015", "CH_005", "CH_025", "CH_013", "CH_018", "CH_001"],
	"刺野": ["CH_011", "CH_031", "CH_029", "CH_004", "CH_009", "CH_022"],
	"辅助": ["CH_007", "CH_023", "CH_024", "CH_037", "CH_001", "CH_006"],
	"恶魔": ["CH_016", "CH_008", "CH_026", "CH_032", "CH_033", "CH_001"],
	"猎群": FOE_HUNT_PACK,
	"6刺客": FOE_SIN6,
	"铁壁": FOE_IRON,
	"6亡灵": FOE_UNDEAD6,
	"战帮": FOE_WARBAND,
}
const LINEUP_WARBAND := ["CH_009", "CH_004", "CH_018", "CH_019", "CH_023", "CH_042"]


func _arrow_cli() -> Dictionary:
	var out: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			var kv := a.split("=", true, 1)
			out[kv[0].strip_edges()] = kv[1].strip_edges()
	return out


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
	# 修正 _FOES6 中“恶魔”组的第五人（与旧基准一致：CH_033、CH_001）。
	var parts: Array = str(_cli.get("part", "ref1")).split(",", false)
	for p: String in parts:
		match p.strip_edges():
			"ref1":
				_run_ref1(int(_cli.get("seeds", "40")))
			"ref2":
				_run_ref2(int(_cli.get("seeds", "40")))
			"ref3":
				_run_ref3(int(_cli.get("seeds", "40")))
			"foes":
				_run_foes(int(_cli.get("seeds", "40")))
			"equip1":
				_run_equip1(int(_cli.get("seeds", "40")))
			"equip2":
				_run_equip2(int(_cli.get("seeds", "40")))
			"equip3":
				_run_equip3(int(_cli.get("seeds", "40")))
			"equip4":
				_run_equip4(int(_cli.get("seeds", "40")))
			"equip5":
				_run_equip5(int(_cli.get("seeds", "40")))
			"equip6":
				_run_equip6(int(_cli.get("seeds", "40")))
			"custom":
				_run_custom(int(_cli.get("seeds", "40")), float(_cli.get("fm", "1.10")))
			"all":
				_run_ref1(int(_cli.get("seeds", "40")))
				_run_ref2(int(_cli.get("seeds", "40")))
				_run_ref3(int(_cli.get("seeds", "40")))
				_run_foes(int(_cli.get("seeds", "40")))
			_:
				print("[sim_arrow] unknown part: %s" % p)
	quit(0)


func _cluster_arrow(a: Array) -> void:
	var k := 0
	for grp: int in 3:
		for u3: BattleUnit in a:
			if u3.attack_range <= 1:
				continue
			var g := 0 if u3.skill_id == ArcaneRules.SKILL_CONDUIT else (1 if _is_mage_u(u3) else 2)
			if g == grp and k < CLUSTER_SPOTS.size():
				u3.x = int(CLUSTER_SPOTS[k][0])
				u3.y = int(CLUSTER_SPOTS[k][1])
				k += 1


func _foe_ids(name: String) -> Array:
	if FOE_NAMED.has(name):
		return (FOE_NAMED[name] as Array).duplicate()
	return []


func _fight_arrow(ids: Array, foe_ids: Array, seed: int, cfg: Dictionary) -> Dictionary:
	var fm := float(cfg.get("fm", 1.10))
	var newfoe := bool(cfg.get("newfoe", false))
	var a := _build(ids, 0, seed, cfg)
	var gear: Dictionary = cfg.get("equips", {})
	if not gear.is_empty():
		for u: BattleUnit in a:
			var list: Variant = gear.get(u.id, [])
			if list is Array:
				for e: Variant in list:
					var s := str(e)
					if s != "":
						u.equips.append(s)
	var b := _build(foe_ids, 1, seed, {})
	if not newfoe:
		LegacyDwarf.restore_old_stats(b, 1)
		LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	for u2: BattleUnit in b:
		u2.max_hp = maxi(1, int(round(float(u2.max_hp) * fm)))
		u2.hp = u2.max_hp
		u2.atk = int(round(float(u2.atk) * fm))
	if not newfoe:
		LegacyHunt.freeze_old_hunt_side(b, _chars_rows, 1)
		LegacyMage.freeze_old_mage_side(b, _chars_rows, 1)
		LegacyElf.freeze_old_elf_side(b, _chars_rows, 1)
		LegacyDwarf.freeze_old_dwarf_side(b, _chars_rows, 1)
	var freeze_elf0 := bool(cfg.get("freeze_elf", false))
	if freeze_elf0:
		LegacyElf.freeze_old_elf_side(a, _chars_rows, 0)
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(_effects)
	sim.resolver = res
	sim.relics_by_side[0] = (cfg.get("relics", []) as Array).duplicate()
	sim.relics_by_side[1] = []
	var orc := LegacyOrc.make_orc_rule(true)
	if newfoe:
		orc.enabled = [true, true]
	var hunt_r := HuntRules.new()
	hunt_r.enabled = [true, newfoe]
	var arc_r := ArcaneRules.new()
	arc_r.enabled = [true, newfoe]
	var arrow_r := ArrowRules.new()
	arrow_r.enabled = [not freeze_elf0, newfoe]
	if cfg.has("rt"):
		arrow_r.force_ranger_tier = int(cfg["rt"])
	if cfg.has("et"):
		arrow_r.force_elf_tier = int(cfg["et"])
	if bool(cfg.get("no_root", false)):
		arrow_r.root_jump_ticks_by_star = [0, 0, 0]
	var ao: Dictionary = cfg.get("arrow_override", {})
	for k: String in ao.keys():
		arrow_r.set(k, ao[k])
	var rune_r := LegacyDwarf.make_rune_rule(true)
	if newfoe:
		rune_r.enabled = [true, true]
	for r: BattleRule in [EquipRules.new(), rune_r, HumanRules.new(), OathRules.new(), VitalityRules.new(),
			CurseRules.new(), BloodRules.new(), UndeadRules.new(), RelicRules.new(sim.relics_by_side),
			orc, hunt_r, arc_r, arrow_r]:
		sim.rules.append(r)
	if str(cfg.get("place", "front")) == "front":
		_place_side0(a, "front")
		_cluster_arrow(a)
	if newfoe:
		_place_side0(b, "front")
		for ub: BattleUnit in b:
			ub.x = 7 - ub.x
	_apply_syn_rows(res, a, _chars_rows)
	if newfoe:
		_apply_syn_rows(res, b, _chars_rows)
	else:
		_apply_syn_rows(res, b, LegacyDwarf.legacy_character_rows(_chars_rows))
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u4: BattleUnit in order_units:
		sim.add_unit(u4)
	var ev_count := {"root": 0, "dodge": 0, "volley": 0, "dead_ticks": 0}
	sim.event_sink = func(event: String, _payload: Dictionary) -> void:
		if event == "on_root":
			ev_count["root"] = int(ev_count["root"]) + 1
		elif event == "on_dodge":
			ev_count["dodge"] = int(ev_count["dodge"]) + 1
		elif event == "on_volley_start":
			ev_count["volley"] = int(ev_count["volley"]) + 1
	var winner := sim.run()
	var equip_r: EquipRules = null
	for r2: BattleRule in sim.rules:
		if r2 is EquipRules:
			equip_r = r2 as EquipRules
			break
	var glove_gold := 0
	var glove_attacks := 0
	var team_attacks := 0
	for u5: BattleUnit in a:
		var ac: int = arrow_r.attack_count(u5)
		team_attacks += ac
		if u5.equips.count("EQP_067") > 0:
			glove_attacks += ac
	if equip_r != null:
		glove_gold = equip_r.glove_gold(0)
	return {
		"win": 1 if winner == 0 else 0, "winner": winner, "tick": sim.tick,
		"casts": arc_r.cast_count(0), "volleys": arrow_r.volley_count(0),
		"glove": glove_gold, "glove_attacks": glove_attacks, "team_attacks": team_attacks,
		"roots": int(ev_count["root"]), "dodges": int(ev_count["dodge"]),
	}


func _agg(ids: Array, cfg_in: Dictionary, fm: float, seeds: int) -> Dictionary:
	var cfg := cfg_in.duplicate(true)
	cfg["fm"] = fm
	var wins := 0
	var n := 0
	var tick_sum := 0
	var cast_sum := 0
	var max_casts := 0
	var volley_sum := 0
	var glove_sum := 0
	var glove_hits := 0
	var glove_cap := 0
	var roots_sum := 0
	var dodges_sum := 0
	var timeouts := 0
	var per: Array = []
	var foe_keys: Array = FOE_NAMES
	var single_name := ""
	if cfg.has("foes_override"):
		foe_keys = ["custom"]
		single_name = str(cfg.get("foe_label", "单组"))
	for foe_name: String in foe_keys:
		var foe_ids: Array = cfg["foes_override"] if module_is_custom(cfg) else _foe_ids(foe_name)
		var w := 0
		for s: int in range(seeds):
			var r := _fight_arrow(ids, foe_ids, s, cfg)
			wins += int(r["win"])
			w += int(r["win"])
			n += 1
			tick_sum += int(r["tick"])
			cast_sum += int(r["casts"])
			max_casts = maxi(max_casts, int(r["casts"]))
			volley_sum += int(r["volleys"])
			glove_sum += int(r["glove"])
			glove_hits += int(r["glove_attacks"])
			if int(r["glove"]) >= 40:
				glove_cap += 1
			roots_sum += int(r["roots"])
			dodges_sum += int(r["dodges"])
			if int(r["winner"]) == -1:
				timeouts += 1
		if single_name != "":
			per.append({"name": single_name, "rate": 100.0 * float(w) / float(maxi(1, seeds))})
		else:
			per.append({"name": foe_name, "rate": 100.0 * float(w) / float(maxi(1, seeds))})
	return {
		"rate": 100.0 * float(wins) / float(maxi(1, n)), "wins": wins, "fights": n,
		"tick": float(tick_sum) / float(maxi(1, n)),
		"casts": float(cast_sum) / float(maxi(1, n)), "max_casts": max_casts,
		"volleys": float(volley_sum) / float(maxi(1, n)),
		"glove": float(glove_sum) / float(maxi(1, n)),
		"glove_attacks": float(glove_hits) / float(maxi(1, n)),
		"glove_cap": 100.0 * float(glove_cap) / float(maxi(1, n)),
		"timeouts": timeouts, "per": per,
		"roots": float(roots_sum) / float(maxi(1, n)),
		"dodges": float(dodges_sum) / float(maxi(1, n)),
	}


func module_is_custom(cfg: Dictionary) -> bool:
	return cfg.has("foes_override")


func _per_text(per: Array) -> String:
	var parts := PackedStringArray()
	for row: Dictionary in per:
		parts.append("%s%.1f%%" % [str(row["name"]), float(row["rate"])])
	return "[" + " ".join(parts) + "]"


func _ap(label: String, ids: Array, o: Dictionary, fm: float = 1.10, seeds: int = 40, ref_v: float = -1.0) -> Dictionary:
	var ag := _agg(ids, o, fm, seeds)
	var ref_txt := ""
	if ref_v >= 0.0:
		ref_txt = " 参考%.0f 差%+.1f" % [ref_v, float(ag["rate"]) - ref_v]
	print("%-28s 价%-3d 胜率 %5.1f%%%s | %.1fs 齐射%.1f 施法%.1f 超时%d | 逐组%s" % [
		label, _lineup_cost(ids), float(ag["rate"]), ref_txt,
		float(ag["tick"]) / 10.0, float(ag["volleys"]), float(ag["casts"]),
		int(ag["timeouts"]), _per_text(ag["per"])])
	if _cli.has("diag"):
		print("    diag roots=%.2f dodges=%.2f" % [float(ag["roots"]), float(ag["dodges"])])
	return ag


func _run_ref1(seeds: int) -> void:
	print("== 箭雨参考1：标准队 游侠 0/2/4 × 精灵 0/2/4（%d 种子 × 6 旧对手 / fm=1.10）==" % seeds)
	var refs := [[0.0, 0.0, 10.0], [8.0, 17.0, 36.0], [18.0, 28.0, 64.0]]
	for r: int in 3:
		for e: int in 3:
			_ap("标准 游侠%d 精灵%d" % [[0, 2, 4][r], [0, 2, 4][e]], LINEUP_STD,
				{"rt": r, "et": e}, 1.10, seeds, float(refs[r][e]))


func _run_ref2(seeds: int) -> void:
	print("== 箭雨参考2：单羁绊阵容（%d 种子 × 6 旧对手 / fm=1.10）==" % seeds)
	var rrefs := [16.0, 35.0, 54.0]
	for t: int in 3:
		_ap("起步 游侠%d" % [0, 2, 4][t], LINEUP_START, {"rt": t, "et": 0}, 1.10, seeds, float(rrefs[t]))
	var mrefs := [17.0, 38.0, 70.0]
	for t2: int in 3:
		_ap("火枪 游侠%d" % [0, 2, 4][t2], LINEUP_MUSKET, {"rt": t2, "et": 0}, 1.10, seeds, float(mrefs[t2]))
	var cref := [17.0, 31.0, 70.0]
	for t3: int in 3:
		_ap("风中诅咒 精灵%d" % [0, 2, 4][t3], LINEUP_CURSE_ELF, {"rt": 0, "et": t3}, 1.10, seeds, float(cref[t3]))
	var eref := [0.0, 15.0, 35.0]
	for t4: int in 3:
		_ap("六精灵 精灵%d" % [0, 2, 4][t4], LINEUP_ELF6, {"rt": 0, "et": t4}, 1.10, seeds, float(eref[t4]))


func _run_ref3(seeds: int) -> void:
	print("== 箭雨参考3：混搭 / 三星 / 新精灵下的法师队（%d 种子 × 6 旧对手）==" % seeds)
	_ap("亡灵弓", LINEUP_UNDEAD_BOW, {}, 1.10, seeds, 50.0)
	_ap("奥术四精灵", LINEUP_ARCANE_ELF4, {}, 1.10, seeds, 78.0)
	var sref := [0.0, 16.0, 62.0]
	for star: int in [1, 2, 3]:
		_ap("三星游侠 游侠%d星" % star, LINEUP_R5,
			{"stars": {"CH_002": star}}, 1.00, seeds, float(sref[star - 1]))
	_ap("宗师队(新精灵)", M4B, {}, 1.10, seeds, 79.0)
	_ap("6法师队(新精灵)", M6, {}, 1.10, seeds, 69.0)
	_ap("死灵回响(新精灵)", MU, {}, 1.10, seeds, 73.0)


func _run_foes(seeds: int) -> void:
	print("== 箭雨参考4：对手逐组 / 新规则对手（%d 种子）==" % seeds)
	_ap("标准(逐组)", LINEUP_STD, {}, 1.10, seeds)
	var nfoe := maxi(seeds, 100)
	print("-- 对方用已上线的新规则（newfoe / fm=1.00 / 单组 / %d 种子）--" % nfoe)
	for row: Array in [["猎群", FOE_HUNT_PACK, 30.0], ["6刺客", FOE_SIN6, 23.0]]:
		var fname := str(row[0])
		_ap("标准 vs %s" % fname, LINEUP_STD,
			{"newfoe": true, "foes_override": row[1], "foe_label": fname}, 1.00, nfoe, float(row[2]))
	var shields := {"CH_030": ["EQP_003"], "CH_002": ["EQP_003"], "CH_014": ["EQP_003"]}
	_ap("标准+3圆盾 vs 猎群", LINEUP_STD,
		{"newfoe": true, "foes_override": FOE_HUNT_PACK, "foe_label": "猎群", "equips": shields}, 1.00, nfoe, 88.0)
	_ap("标准+3圆盾 vs 6刺客", LINEUP_STD,
		{"newfoe": true, "foes_override": FOE_SIN6, "foe_label": "6刺客", "equips": shields}, 1.00, nfoe, 93.0)
	_ap("标准 缠根关掉 vs 猎群", LINEUP_STD,
		{"newfoe": true, "foes_override": FOE_HUNT_PACK, "foe_label": "猎群", "no_root": true}, 1.00, nfoe, 0.0)
	_ap("标准 缠根关掉 vs 6刺客", LINEUP_STD,
		{"newfoe": true, "foes_override": FOE_SIN6, "foe_label": "6刺客", "no_root": true}, 1.00, nfoe, 0.0)
	for row2: Array in [["铁壁反击", FOE_IRON, 23.0], ["6亡灵", FOE_UNDEAD6, 8.0], ["战帮", FOE_WARBAND, 88.0]]:
		var nm := str(row2[0])
		_ap("标准 vs %s" % nm, LINEUP_STD,
			{"newfoe": true, "foes_override": row2[1], "foe_label": nm}, 1.00, nfoe, float(row2[2]))
	print("-- 旧基准校准（side0 也冻结旧精灵/游侠；fm=1.10）--")
	_ap("宗师队 freeze_elf=1", M4B, {"freeze_elf": true}, 1.10, seeds, 73.0)
	_ap("6法师队 freeze_elf=1", M6, {"freeze_elf": true}, 1.10, seeds, 57.0)
	_ap("死灵回响 freeze_elf=1", MU, {"freeze_elf": true}, 1.10, seeds, 56.0)


# ---------------------------------------------------------------------------
# D3 装备重测
# ---------------------------------------------------------------------------
const EQUIP_CARRIERS := [
	{"key": "起步", "line": LINEUP_START, "carrier": "CH_014", "name": "角鹰"},
	{"key": "标准", "line": LINEUP_STD, "carrier": "CH_030", "name": "翠羽"},
	{"key": "猎群", "line": FOE_HUNT_PACK, "carrier": "CH_031", "name": "影豹"},
	{"key": "铁壁", "line": FOE_IRON, "carrier": "CH_006", "name": "圣骑士"},
	{"key": "诅咒", "line": S1_IDS, "carrier": "CH_016", "name": "恶魔术士"},
]


func _find_alt_fm_arrow(ids: Array, ctrl_cfg: Dictionary, seeds: int, fm: float, cur_agg: Dictionary) -> Dictionary:
	var cur_rate := float(cur_agg["rate"])
	if cur_rate >= 35.0 and cur_rate <= 65.0:
		return {"fm": -1.0, "agg": cur_agg}
	var cands: Array = [1.16, 1.20, 1.24, 1.28, 1.12, 1.32, 1.36, 1.14, 1.18, 1.22, 1.26, 1.30, 1.40]
	if cur_rate < 35.0:
		cands = [1.00, 0.96, 0.92, 1.04, 0.88, 1.08]
	for cand: float in cands:
		if absf(cand - fm) < 1e-6:
			continue
		var ag := _agg(ids, ctrl_cfg, cand, seeds)
		if float(ag["rate"]) >= 35.0 and float(ag["rate"]) <= 65.0:
			return {"fm": cand, "agg": ag}
	return {"fm": -1.0, "agg": cur_agg}


func _case_equip(label: String, lineup: String, ids: Array, carrier: String, new_eqs: Array,
		ctrl_eqs: Array, seeds: int, extra: Dictionary = {}) -> void:
	var base := {"place": "front"}
	if not extra.is_empty():
		for k: String in extra.keys():
			base[k] = extra[k]
	var new_cfg := base.duplicate(true)
	new_cfg["equips"] = {carrier: new_eqs} if carrier != "" else {}
	var ctrl_cfg := base.duplicate(true)
	ctrl_cfg["equips"] = {carrier: ctrl_eqs} if carrier != "" else {}
	var fm := 1.10
	var ag_new := _agg(ids, new_cfg, fm, seeds)
	var ag_ctrl := _agg(ids, ctrl_cfg, fm, seeds)
	var alt := _find_alt_fm_arrow(ids, ctrl_cfg, seeds, fm, ag_ctrl)
	var mark := "fm=%.2f" % fm
	if float(alt["fm"]) >= 0.0:
		fm = float(alt["fm"])
		ag_ctrl = alt["agg"]
		ag_new = _agg(ids, new_cfg, fm, seeds)
		mark = "重测fm=%.2f" % fm
	var diff := float(ag_new["rate"]) - float(ag_ctrl["rate"])
	print("%-22s | %-12s | 新%5.1f%% 对照%5.1f%% = %+5.1fpp | 金%.1f 攻%.1f 封顶%.0f%% | %s" % [
		label, lineup, float(ag_new["rate"]), float(ag_ctrl["rate"]), diff,
		float(ag_new["glove"]), float(ag_new["glove_attacks"]), float(ag_new["glove_cap"]), mark])
	print("    新逐组%s 对照逐组%s" % [_per_text(ag_new["per"]), _per_text(ag_ctrl["per"])])


func _run_named_item(item_label: String, new_id: String, ctrl_eqs: Array, seeds: int) -> void:
	print("== D3 %s（%s；%d 种子 × 6 旧对手；基准超出 35%%~65%% 自动换倍率重测）==" % [
		item_label, new_id, seeds])
	for row: Dictionary in EQUIP_CARRIERS:
		_case_equip("%s/%s" % [item_label, str(row["name"])], str(row["key"]), row["line"],
			str(row["carrier"]), [new_id], ctrl_eqs, seeds)


func _run_equip1(seeds: int) -> void:
	_run_named_item("连弩", "EQP_062", ["EQP_002"], seeds)


func _run_equip2(seeds: int) -> void:
	_run_named_item("万箭弓", "EQP_063", ["EQP_002", "EQP_006"], seeds)


func _run_equip3(seeds: int) -> void:
	_run_named_item("磨锋剑", "EQP_068", ["EQP_001"], seeds)


func _run_equip4(seeds: int) -> void:
	_run_named_item("疾风护腕", "EQP_069", ["EQP_006"], seeds)


func _run_equip5(seeds: int) -> void:
	_run_named_item("点金手套", "EQP_067", ["EQP_006"], seeds)
	print("== D3 点金手套追加：三人各带 1 件 / 和疾风护腕同带 ==")
	var cfg3 := {"equips": {
		"CH_030": ["EQP_067"], "CH_002": ["EQP_067"], "CH_014": ["EQP_067"],
	}, "place": "front"}
	var ctrl3 := {"equips": {
		"CH_030": ["EQP_006"], "CH_002": ["EQP_006"], "CH_030_": ["EQP_006"],
	}, "place": "front"}
	ctrl3["equips"] = {"CH_030": ["EQP_006"], "CH_002": ["EQP_006"], "CH_014": ["EQP_006"]}
	var ag3 := _agg(LINEUP_STD, cfg3, 1.10, seeds)
	var ag3c := _agg(LINEUP_STD, ctrl3, 1.10, seeds)
	print("标准 三人各带1件手套 新%5.1f%% 对照(3草鞋)%5.1f%% = %+.1fpp | 平均金%.1f 普攻%.1f 封顶%.0f%%" % [
		float(ag3["rate"]), float(ag3c["rate"]), float(ag3["rate"]) - float(ag3c["rate"]),
		float(ag3["glove"]), float(ag3["glove_attacks"]), float(ag3["glove_cap"])])
	var cfg_b := {"equips": {"CH_030": ["EQP_067", "EQP_069"]}, "place": "front"}
	var ctrl_b := {"equips": {"CH_030": ["EQP_006", "EQP_006"]}, "place": "front"}
	var agb := _agg(LINEUP_STD, cfg_b, 1.10, seeds)
	var agbc := _agg(LINEUP_STD, ctrl_b, 1.10, seeds)
	print("标准 翠羽 手套+护腕 新%5.1f%% 对照(2草鞋)%5.1f%% = %+.1fpp | 平均金%.1f 普攻%.1f 封顶%.0f%%" % [
		float(agb["rate"]), float(agbc["rate"]), float(agb["rate"]) - float(agbc["rate"]),
		float(agb["glove"]), float(agb["glove_attacks"]), float(agb["glove_cap"])])
	# 和疾风护腕同带：以疾风护腕单带为对照，看金币与战力
	var ctrl_br := {"equips": {"CH_030": ["EQP_069"]}, "place": "front"}
	var agbr := _agg(LINEUP_STD, ctrl_br, 1.10, seeds)
	print("标准 翠羽 疾风护腕单带 对照%5.1f%% | 手套+护腕提升 %+.1fpp" % [
		float(agbr["rate"]), float(agb["rate"]) - float(agbr["rate"])])


func _run_equip6(seeds: int) -> void:
	print("== D3 转职 / 箭雨王冠 / 鹰羽箭筒 / 汲魔宝珠（%d 种子 × 6 旧对手；基准超出 35%%~65%% 自动换倍率）==" % seeds)
	# 游侠转（对照铁剑）：标准队林地守卫带；起步队圣骑士带
	_case_equip("游侠转/标准林地", "标准", LINEUP_STD, "CH_050", ["EQP_064"], ["EQP_001"], seeds)
	_case_equip("游侠转/起步圣骑士", "起步", LINEUP_START, "CH_006", ["EQP_064"], ["EQP_001"], seeds)
	# 精灵转（对照铁剑）：标准角鹰带（已 4 精灵，多一个精灵）；起步角鹰带（凑 2 精灵）
	_case_equip("精灵转/标准角鹰", "标准", LINEUP_STD, "CH_014", ["EQP_065"], ["EQP_001"], seeds)
	_case_equip("精灵转/起步角鹰", "起步", LINEUP_START, "CH_014", ["EQP_065"], ["EQP_001"], seeds)
	# 箭雨王冠（对照不带）
	for row: Array in [["标准", LINEUP_STD, "CH_050"], ["铺满棋盘", LINEUP_WARBAND, "CH_009"]]:
		var ids: Array = row[1]
		var cfg_new := {"place": "front", "equips": {str(row[2]): ["EQP_066"]}}
		var cfg_ctrl := {"place": "front"}
		_report_pair("箭雨王冠/%s" % str(row[0]), ids, cfg_new, cfg_ctrl, seeds)
	# 鹰羽箭筒（对照不带）
	for row2: Array in [["标准", LINEUP_STD], ["起步", LINEUP_START]]:
		var ids2: Array = row2[1]
		var cfg_new2 := {"place": "front", "relics": ["REL_012"]}
		var cfg_ctrl2 := {"place": "front"}
		_report_pair("鹰羽箭筒/%s" % str(row2[0]), ids2, cfg_new2, cfg_ctrl2, seeds)
	# 汲魔宝珠给翠羽游侠（对照水晶球；看施法次数/齐射次数与胜负）
	var cfg_orb := {"place": "front", "equips": {"CH_030": ["EQP_061"]}}
	var cfg_cry := {"place": "front", "equips": {"CH_030": ["EQP_004"]}}
	var cfg_cup := {"place": "front", "equips": {"CH_030": ["EQP_024"]}}
	var ao := _agg(LINEUP_STD, cfg_orb, 1.10, seeds)
	var ac := _agg(LINEUP_STD, cfg_cry, 1.10, seeds)
	var acup := _agg(LINEUP_STD, cfg_cup, 1.10, seeds)
	print("汲魔宝珠/标准翠羽 | 宝珠%5.1f%% 水晶球%5.1f%% 圣杯%5.1f%% | 平均施法 %.1f/%.1f/%.1f 最多%d 齐射%.1f 超时%d | 逐组%s" % [
		float(ao["rate"]), float(ac["rate"]), float(acup["rate"]),
		float(ao["casts"]), float(ac["casts"]), float(acup["casts"]),
		int(ao["max_casts"]), float(ao["volleys"]), int(ao["timeouts"]), _per_text(ao["per"])])


func _report_pair(label: String, ids: Array, new_cfg: Dictionary, ctrl_cfg: Dictionary, seeds: int) -> void:
	var fm := 1.10
	var ag_new := _agg(ids, new_cfg, fm, seeds)
	var ag_ctrl := _agg(ids, ctrl_cfg, fm, seeds)
	var alt := _find_alt_fm_arrow(ids, ctrl_cfg, seeds, fm, ag_ctrl)
	var mark := "fm=%.2f" % fm
	if float(alt["fm"]) >= 0.0:
		fm = float(alt["fm"])
		ag_ctrl = alt["agg"]
		ag_new = _agg(ids, new_cfg, fm, seeds)
		mark = "重测fm=%.2f" % fm
	print("%-22s | 新%5.1f%% 对照%5.1f%% = %+5.1fpp | 齐射%.1f 施法%.1f | %s" % [
		label, float(ag_new["rate"]), float(ag_ctrl["rate"]),
		float(ag_new["rate"]) - float(ag_ctrl["rate"]), float(ag_new["volleys"]),
		float(ag_new["casts"]), mark])
	print("    新逐组%s 对照逐组%s" % [_per_text(ag_new["per"]), _per_text(ag_ctrl["per"])])


func _run_custom(seeds_cli: int, fm_cli: float) -> void:
	var ids: Array = []
	for tok: String in str(_cli.get("ids", "")).split(",", false):
		var t := tok.strip_edges()
		if t != "":
			ids.append(t)
	if ids.is_empty():
		print("[custom] 缺少 ids=CH_xxx,...")
		return
	var cfg := {"place": "front"}
	if _cli.has("rt"):
		cfg["rt"] = int(_cli["rt"])
	if _cli.has("et"):
		cfg["et"] = int(_cli["et"])
	if _cli.has("newfoe"):
		cfg["newfoe"] = str(_cli["newfoe"]) != "0"
	if _cli.has("no_root"):
		cfg["no_root"] = str(_cli["no_root"]) != "0"
	if _cli.has("freeze_elf"):
		cfg["freeze_elf"] = str(_cli["freeze_elf"]) != "0"
	if _cli.has("ao") or _cli.has("root_ticks"):
		var ao := {}
		if _cli.has("ao"):
			for pair: String in str(_cli["ao"]).split(",", false):
				var p := pair.split(":", true, 1)
				if p.size() != 2:
					continue
				var val := p[1].strip_edges()
				if val.contains("."):
					ao[p[0].strip_edges()] = val.to_float()
				else:
					ao[p[0].strip_edges()] = int(val)
		if _cli.has("root_ticks"):
			var rt := int(_cli["root_ticks"])
			ao["root_jump_ticks_by_star"] = [rt, rt, rt]
		cfg["arrow_override"] = ao
	if _cli.has("relics"):
		var rels: Array = []
		for tok2: String in str(_cli["relics"]).split(",", false):
			var rt := tok2.strip_edges()
			if rt != "":
				rels.append(rt)
		cfg["relics"] = rels
	if _cli.has("equips"):
		var eqs := {}
		for part2: String in str(_cli["equips"]).split(";", false):
			var kv2 := part2.split(":", true, 1)
			if kv2.size() != 2:
				continue
			var cid := kv2[0].strip_edges()
			var list: Array = []
			for e: String in kv2[1].split("+", false):
				var et := e.strip_edges()
				if et != "":
					list.append(et)
			eqs[cid] = list
		cfg["equips"] = eqs
	if _cli.has("stars"):
		var stars := {}
		for part3: String in str(_cli["stars"]).split(";", false):
			var kv3 := part3.split(":", true, 1)
			if kv3.size() == 2:
				stars[kv3[0].strip_edges()] = int(kv3[1].strip_edges())
		cfg["stars"] = stars
	if _cli.has("foe"):
		var foe_raw := str(_cli["foe"]).strip_edges()
		if FOE_NAMED.has(foe_raw):
			cfg["foes_override"] = _foe_ids(foe_raw)
			cfg["foe_label"] = foe_raw
		else:
			var fids: Array = []
			for ftok: String in foe_raw.split(",", false):
				var ft := ftok.strip_edges()
				if ft != "":
					fids.append(ft)
			if not fids.is_empty():
				cfg["foes_override"] = fids
				cfg["foe_label"] = "自定义"
	var seeds: int = int(_cli.get("seeds", str(seeds_cli)))
	var fm: float = float(_cli.get("fm", str(fm_cli)))
	_ap("custom", ids, cfg, fm, seeds)
