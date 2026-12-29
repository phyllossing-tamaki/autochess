# -*- coding: utf-8 -*-
## 奥术超载（法师）模拟：真实 BattleSim + 全部规则；side 0 启用 ArcaneRules，side 1 旧基准冻结
## （LegacyOrc / LegacyHunt / LegacyMage，ArcaneRules 关闭）。
## 运行：
##   tools\godot\Godot_v4.7-stable_win64_console.exe --headless --path . -s res://scripts/dev/sim_arcane.gd -- part=ref seeds=40
## 可选：part=ref|foes|equip1|equip2|orb|all|custom；seeds=40；fm=1.10
## 自定义阵容：
##   part=custom ids=CH_049,CH_047,... fm=1.10 seeds=40 tier=2 equips=CH_020:EQP_057+EQP_058;CH_049:EQP_061 place=front
## 站位：近战在前（place=front），远程按“学徒（SKL_037）→ 法师 → 其他”依次放
## (1,1)(1,2)(1,0)(0,1)(0,2)(0,0)，这样学徒挨着宗师和精灵法师；place=keep 保持 sim_blood 原站位。
extends "res://scripts/dev/sim_hunt.gd"

const M4 := ["CH_047", "CH_020", "CH_003", "CH_026", "CH_001", "CH_006"]
const M4B := ["CH_049", "CH_047", "CH_020", "CH_048", "CH_001", "CH_007"]
const M6 := ["CH_047", "CH_020", "CH_003", "CH_026", "CH_048", "CH_049"]
const MD := ["CH_026", "CH_032", "CH_047", "CH_048", "CH_041", "CH_001"]
const MU := ["CH_027", "CH_047", "CH_020", "CH_048", "CH_017", "CH_012"]
const BLOOD := ["CH_041", "CH_026", "CH_033", "CH_032", "CH_001", "CH_037"]
const R5 := ["CH_020", "CH_047", "CH_003", "CH_048", "CH_001"]
const HP := ["CH_011", "CH_031", "CH_044", "CH_014", "CH_004", "CH_046"]
const SIN6 := ["CH_004", "CH_046", "CH_011", "CH_022", "CH_028", "CH_031"]
const S1 := ["CH_016", "CH_008", "CH_033", "CH_001", "CH_006", "CH_007"]
const NIGHTMARE := ["CH_045", "CH_031", "CH_011", "CH_004", "CH_001", "CH_007"]
const CLUSTER_SPOTS := [[1, 1], [1, 2], [1, 0], [0, 1], [0, 2], [0, 0]]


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
	var part: String = str(_cli.get("part", "ref"))
	var seeds: int = int(_cli.get("seeds", "40"))
	var fm: float = float(_cli.get("fm", "1.10"))
	if part == "ref" or part == "all":
		_run_ref(seeds)
	if part == "foes" or part == "all":
		_run_foes(seeds)
	if part == "equip1" or part == "all":
		_run_equip1(seeds)
	if part == "equip2" or part == "all":
		_run_equip2(seeds)
	if part == "equip3" or part == "all":
		_run_equip3(seeds)
	if part == "equip4" or part == "all":
		_run_equip4(seeds)
	if part == "orb1" or part == "all":
		_run_orb1(seeds)
	if part == "orb2" or part == "all":
		_run_orb2(seeds)
	if part == "custom":
		_run_custom(seeds, fm)
	quit(0)


func _is_mage_u(u: BattleUnit) -> bool:
	return SynergyCalculator.unit_has_trait(u, "class", "法师", _chars_rows)


func _apply_syn_rows(res: EffectResolver, units: Array, rows: Array) -> void:
	if units.is_empty():
		return
	for s: Dictionary in SynergyCalculator.active(units, _synergies, rows, []):
		var eid := str(s.get("effect_id", ""))
		if eid == "":
			continue
		res.apply(eid, "s%d:%s" % [units[0].side, str(s.get("id", ""))], {"units": units, "owner": units[0]})


func _go(ids: Array, foe_ids: Array, seed: int, fm: float, o: Dictionary) -> Dictionary:
	var a := _build(ids, 0, seed, o)
	var gear: Dictionary = o.get("equips", {})
	if not gear.is_empty():
		for u: BattleUnit in a:
			var list: Variant = gear.get(u.id, [])
			if list is Array:
				for e: Variant in list:
					var s := str(e)
					if s != "":
						u.equips.append(s)
	var b := _build(foe_ids, 1, seed, {})
	var hf := bool(o.get("huntfoe", false))
	if not hf:
		LegacyDwarf.restore_old_stats(b, 1)
		LegacyOrc.freeze_old_orc_side(b, _chars_rows, 1)
	for u2: BattleUnit in b:
		u2.max_hp = maxi(1, int(round(float(u2.max_hp) * fm)))
		u2.hp = u2.max_hp
		u2.atk = int(round(float(u2.atk) * fm))
	if not hf:
		LegacyHunt.freeze_old_hunt_side(b, _chars_rows, 1)
		LegacyMage.freeze_old_mage_side(b, _chars_rows, 1)
		LegacyElf.freeze_old_elf_side(b, _chars_rows, 1)
		LegacyDwarf.freeze_old_dwarf_side(b, _chars_rows, 1)
	var freeze_elf0 := bool(o.get("freeze_elf", false))
	var fe_cli := str(_cli.get("freeze_elf", "")).strip_edges().to_lower()
	if fe_cli != "" and fe_cli != "0" and fe_cli != "false":
		freeze_elf0 = true
	if freeze_elf0:
		LegacyElf.freeze_old_elf_side(a, _chars_rows, 0)
	var sim := BattleSim.new(seed)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(_effects)
	sim.resolver = res
	var relics0: Array = o.get("relics", [])
	sim.relics_by_side[0] = relics0.duplicate()
	sim.relics_by_side[1] = []
	sim.rules.append(EquipRules.new())
	var rune_r := LegacyDwarf.make_rune_rule(true)
	if hf:
		rune_r.enabled = [true, true]
	sim.rules.append(rune_r)
	sim.rules.append(HumanRules.new())
	sim.rules.append(OathRules.new())
	sim.rules.append(VitalityRules.new())
	sim.rules.append(CurseRules.new())
	sim.rules.append(BloodRules.new())
	sim.rules.append(UndeadRules.new())
	sim.rules.append(RelicRules.new(sim.relics_by_side))
	sim.rules.append(LegacyOrc.make_orc_rule(true))
	var hunt_r := HuntRules.new()
	hunt_r.enabled = [true, hf]
	sim.rules.append(hunt_r)
	var arc_r := ArcaneRules.new()
	arc_r.enabled = [true, hf]
	if o.has("tier"):
		arc_r.force_mage_tier = int(o["tier"])
	elif o.has("mt"):
		arc_r.force_mage_tier = int(o["mt"])
	sim.rules.append(arc_r)
	# 箭雨规则最后；side 1 冻结，side 0 可用 freeze_elf 一并冻结。
	var arrow_r := LegacyElf.make_arrow_rule(not freeze_elf0)
	if hf:
		arrow_r.enabled = [not freeze_elf0, true]
	sim.rules.append(arrow_r)
	var place := str(o.get("place", "front"))
	var cluster := bool(o.get("cluster", place == "front"))
	if place == "front" or place == "back" or place == "allfront":
		_place_side0(a, place)
	if hf:
		# 新狩猎对手也按前站布阵再镜像到右侧（与试算原型一致）。
		_place_side0(b, "front")
		for ub: BattleUnit in b:
			ub.x = 7 - ub.x
	if cluster:
		var k := 0
		for grp: int in 3:
			for u3: BattleUnit in a:
				if u3.attack_range <= 1:
					continue
				var g := 0 if u3.skill_id == ArcaneRules.SKILL_CONDUIT else (1 if _is_mage_u(u3) else 2)
				if g != grp:
					continue
				if k < CLUSTER_SPOTS.size():
					u3.x = int(CLUSTER_SPOTS[k][0])
					u3.y = int(CLUSTER_SPOTS[k][1])
					k += 1
	_apply_syn_rows(res, a, _chars_rows)
	if hf:
		_apply_syn_rows(res, b, _chars_rows)
	else:
		_apply_syn_rows(res, b, LegacyDwarf.legacy_character_rows(_chars_rows))
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u4: BattleUnit in order_units:
		sim.add_unit(u4)
	var w := sim.run()
	return {"win": 1 if w == 0 else 0, "winner": w, "tick": sim.tick, "casts": arc_r.cast_count(0)}


func _agg(ids: Array, o: Dictionary, fm: float, seeds: int) -> Dictionary:
	var wins := 0
	var n := 0
	var tick_sum := 0
	var cast_sum := 0
	var max_casts := 0
	var timeouts := 0
	var per: Array = []
	var foe_keys: Array = FOE_NAMES
	var single_foe := false
	if o.has("foes_override"):
		foe_keys = ["custom"]
		single_foe = true
	for foe_name: String in foe_keys:
		var foe_ids: Array = o["foes_override"] if single_foe else (FOES6[foe_name] as Array)
		var w := 0
		for s: int in range(seeds):
			var c := o.duplicate(true)
			c["seed"] = s
			var r := _go(ids, foe_ids, s, fm, c)
			wins += int(r["win"])
			w += int(r["win"])
			n += 1
			tick_sum += int(r["tick"])
			cast_sum += int(r["casts"])
			max_casts = maxi(max_casts, int(r["casts"]))
			if int(r["winner"]) == -1:
				timeouts += 1
		if not single_foe:
			per.append(w)
	return {
		"rate": 100.0 * float(wins) / float(maxi(1, n)), "wins": wins, "fights": n,
		"tick": float(tick_sum) / float(maxi(1, n)),
		"casts": float(cast_sum) / float(maxi(1, n)), "max_casts": max_casts,
		"timeouts": timeouts, "per_foe": per,
	}


func _p(label: String, ids: Array, o: Dictionary, fm: float = 1.10, seeds: int = 40,
		ref_v: float = -1.0, quiet: bool = false) -> float:
	var ag := _agg(ids, o, fm, seeds)
	var rate := float(ag["rate"])
	if not quiet:
		var ref_txt := ""
		if ref_v >= 0.0:
			ref_txt = " 参考%.0f 差%+.1f" % [ref_v, rate - ref_v]
		print("%-26s 价%-3d 胜率 %5.1f%%%s | %.1fs 施法%.1f 最多%d 超时%d | %s" % [
			label, _lineup_cost(ids), rate, ref_txt, float(ag["tick"]) / 10.0,
			float(ag["casts"]), int(ag["max_casts"]), int(ag["timeouts"]), str(ag["per_foe"])])
	return rate


func _agg_val(ids: Array, o: Dictionary, fm: float, seeds: int) -> Dictionary:
	return _agg(ids, o, fm, seeds)


func _run_ref(seeds: int) -> void:
	print("== 奥术超载参考对照（%d 种子 × 6 对手 / fm=1.10；三星精灵法师 fm=1.00）==" % seeds)
	for row: Array in [["起步队", M4, [20.0, 37.0, 60.0]], ["宗师队", M4B, [11.0, 44.0, 73.0]]]:
		var refs: Array = row[2]
		for t: int in 3:
			_p("%s %d档" % [str(row[0]), [0, 2, 4][t]], row[1], {"place": "front", "tier": t}, 1.10, seeds, float(refs[t]))
	var refs6: Array = [0.0, 16.0, 29.0, 58.0]
	for t2: int in 4:
		_p("6法师队 %d档" % [0, 2, 4, 6][t2], M6, {"place": "front", "tier": t2}, 1.10, seeds, float(refs6[t2]))
	_p("恶魔超载", MD, {"place": "front"}, 1.10, seeds, 68.0)
	_p("死灵回响", MU, {"place": "front"}, 1.10, seeds, 56.0)
	_p("血焰爆发(原站位)", BLOOD, {"place": "keep", "cluster": false}, 1.10, seeds, 73.0)
	var refs_r5: Array = [4.0, 57.0, 100.0]
	for star: int in [1, 2, 3]:
		_p("三星精灵法师 %d星" % star, R5, {"place": "front", "stars": {"CH_020": star}}, 1.00, seeds, float(refs_r5[star - 1]))


func _run_foes(seeds: int) -> void:
	var n_foe := maxi(seeds, 100)
	print("== 对猎群 / 6 刺客（对方用新狩猎规则 / fm=1.00 / %d 种子；3 小圆盾同）==" % n_foe)
	for f: Array in [["猎群", HP, [1.0, 0.0, 60.0]], ["6刺客", SIN6, [3.0, 1.0, 18.0]]]:
		var lu_refs: Array = f[2]
		var lis: Array = [M4B, M6, MD]
		var lnames: Array = ["宗师队", "6法师队", "恶魔超载"]
		for i: int in lis.size():
			_p("%s vs %s" % [str(lnames[i]), str(f[0])], lis[i],
				{"place": "front", "foe": true, "foes_override": f[1], "huntfoe": true},
				1.00, n_foe, float(lu_refs[i]))
	_p("宗师队 3小圆盾 vs 猎群", M4B,
		{"place": "front", "foe": true, "foes_override": HP, "huntfoe": true,
			"equips": {"CH_049": ["EQP_003"], "CH_020": ["EQP_003"], "CH_047": ["EQP_003"]}},
		1.00, n_foe, 69.0)


func _find_alt_fm(ids: Array, ctrl_cfg: Dictionary, seeds: int, fm: float, cur_agg: Dictionary) -> Dictionary:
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


func _case(label: String, lineup: String, ids: Array, carrier: String, new_eqs: Array, ctrl_eqs: Array,
		seeds: int, extra: Dictionary = {}) -> void:
	var base := extra.duplicate(true)
	base["place"] = str(base.get("place", "front"))
	var new_cfg := base.duplicate(true)
	new_cfg["equips"] = {carrier: new_eqs} if carrier != "" else {}
	var ctrl_cfg := base.duplicate(true)
	ctrl_cfg["equips"] = {carrier: ctrl_eqs} if carrier != "" else {}
	_run_cmp(label, lineup, ids, new_cfg, ctrl_cfg, seeds)


func _run_cmp(label: String, lineup: String, ids: Array, new_cfg: Dictionary, ctrl_cfg: Dictionary, seeds: int) -> void:
	var fm := 1.10
	var ag_new := _agg(ids, new_cfg, fm, seeds)
	var ag_ctrl := _agg(ids, ctrl_cfg, fm, seeds)
	var alt := _find_alt_fm(ids, ctrl_cfg, seeds, fm, ag_ctrl)
	var mark := "fm=%.2f" % fm
	if float(alt["fm"]) >= 0.0:
		fm = float(alt["fm"])
		ag_ctrl = alt["agg"]
		ag_new = _agg(ids, new_cfg, fm, seeds)
		mark = "重测 fm=%.2f" % fm
	var diff := float(ag_new["rate"]) - float(ag_ctrl["rate"])
	print("%-24s | %-14s | 新 %5.1f%% / 对照 %5.1f%% = %+5.1fpp | 施法%.1f/%.1f | %s" % [
		label, lineup, float(ag_new["rate"]), float(ag_ctrl["rate"]), diff,
		float(ag_new["casts"]), float(ag_ctrl["casts"]), mark])


func _run_equip1(seeds: int) -> void:
	print("== D3 装备重测 1（聚能法杖/秘银法袍；fm=1.10 / %d 种子 × 6 对手；基准超出 35%%~65%% 自动换倍率重测）==" % seeds)
	# 聚能法杖（优质，对照法杖 EQP_005）
	_case("聚能法杖", "精灵法师/起步队", M4, "CH_020", ["EQP_056"], ["EQP_005"], seeds)
	_case("聚能法杖", "精灵法师/宗师队", M4B, "CH_020", ["EQP_056"], ["EQP_005"], seeds)
	_case("聚能法杖", "宗师/宗师队", M4B, "CH_049", ["EQP_056"], ["EQP_005"], seeds)
	# 秘银法袍（优质，对照小圆盾 EQP_003）
	_case("秘银法袍", "精灵法师/起步队", M4, "CH_020", ["EQP_057"], ["EQP_003"], seeds)
	_case("秘银法袍", "精灵法师/宗师队", M4B, "CH_020", ["EQP_057"], ["EQP_003"], seeds)
	_case("秘银法袍", "宗师/宗师队", M4B, "CH_049", ["EQP_057"], ["EQP_003"], seeds)


func _run_equip2(seeds: int) -> void:
	print("== D3 装备重测 2（无尽回响/无尽回响+秘银法袍；fm=1.10 / %d 种子 × 6 对手；基准超出 35%%~65%% 自动换倍率重测）==" % seeds)
	# 无尽回响（传说，对照法杖 + 小圆盾 EQP_005+EQP_003）
	_case("无尽回响", "精灵法师/起步队", M4, "CH_020", ["EQP_058"], ["EQP_005", "EQP_003"], seeds)
	_case("无尽回响", "精灵法师/宗师队", M4B, "CH_020", ["EQP_058"], ["EQP_005", "EQP_003"], seeds)
	_case("无尽回响", "宗师/宗师队", M4B, "CH_049", ["EQP_058"], ["EQP_005", "EQP_003"], seeds)
	# 无尽回响 + 秘银法袍（对照 法杖 + 小圆盾 ×2）
	_case("无尽回响+秘银法袍", "精灵法师/起步队", M4, "CH_020", ["EQP_058", "EQP_057"], ["EQP_005", "EQP_003", "EQP_003"], seeds)
	_case("无尽回响+秘银法袍", "精灵法师/宗师队", M4B, "CH_020", ["EQP_058", "EQP_057"], ["EQP_005", "EQP_003", "EQP_003"], seeds)


func _run_equip3(seeds: int) -> void:
	print("== D3 装备重测 3（鹰眼护符+会心法典/法师转；fm=1.10 / %d 种子 × 6 对手；基准超出 35%%~65%% 自动换倍率重测）==" % seeds)
	# 鹰眼护符 + 会心法典（对照 水晶球 + 法杖 EQP_004+EQP_005）
	_case("鹰眼护符+会心法典", "宗师/宗师队", M4B, "CH_049", ["EQP_011", "EQP_047"], ["EQP_004", "EQP_005"], seeds)
	_case("鹰眼护符+会心法典", "精灵法师/宗师队", M4B, "CH_020", ["EQP_011", "EQP_047"], ["EQP_004", "EQP_005"], seeds)
	_case("鹰眼护符+会心法典", "精灵法师/起步队", M4, "CH_020", ["EQP_011", "EQP_047"], ["EQP_004", "EQP_005"], seeds)
	# 法师转（传说转职，对照铁剑 EQP_001）：各换掉 1 名非法师（骑士 CH_001）
	var m4_nightmare := ["CH_047", "CH_020", "CH_003", "CH_026", "CH_045", "CH_006"]
	var m4_chief := ["CH_047", "CH_020", "CH_003", "CH_026", "CH_043", "CH_006"]
	var m4b_nightmare := ["CH_049", "CH_047", "CH_020", "CH_048", "CH_045", "CH_007"]
	var m4b_chief := ["CH_049", "CH_047", "CH_020", "CH_048", "CH_043", "CH_007"]
	_case("法师转·梦魇", "起步队换骑士", m4_nightmare, "CH_045", ["EQP_059"], ["EQP_001"], seeds)
	_case("法师转·酋长", "起步队换骑士", m4_chief, "CH_043", ["EQP_059"], ["EQP_001"], seeds)
	_case("法师转·梦魇", "宗师队换骑士", m4b_nightmare, "CH_045", ["EQP_059"], ["EQP_001"], seeds)
	_case("法师转·酋长", "宗师队换骑士", m4b_chief, "CH_043", ["EQP_059"], ["EQP_001"], seeds)


func _run_equip4(seeds: int) -> void:
	print("== D3 装备重测 4（奥术王冠/星辰沙漏；fm=1.10 / %d 种子 × 6 对手；基准超出 35%%~65%% 自动换倍率重测）==" % seeds)
	# 奥术王冠（对照不带；由骑士 CH_001 携带）
	for row: Array in [["宗师队", M4B], ["起步队", M4]]:
		var ids: Array = row[1]
		var new_cfg := {"place": "front", "equips": {"CH_001": ["EQP_060"]}}
		var ctrl_cfg := {"place": "front"}
		_run_cmp("奥术王冠", "骑士/" + str(row[0]), ids, new_cfg, ctrl_cfg, seeds)
	# 星辰沙漏（遗物，对照不带）
	for row2: Array in [["宗师队", M4B], ["起步队", M4]]:
		var ids2: Array = row2[1]
		var new_cfg2 := {"place": "front", "relics": ["REL_011"]}
		var ctrl_cfg2 := {"place": "front"}
		_run_cmp("星辰沙漏", str(row2[0]), ids2, new_cfg2, ctrl_cfg2, seeds)


func _orb_triple(label: String, lineup: String, ids: Array, carrier: String, seeds: int) -> void:
	var fm := 1.10
	var cfg_orb := {"place": "front", "equips": {carrier: ["EQP_061"]}}
	var cfg_crystal := {"place": "front", "equips": {carrier: ["EQP_004"]}}
	var cfg_cup := {"place": "front", "equips": {carrier: ["EQP_024"]}}
	var a_orb := _agg(ids, cfg_orb, fm, seeds)
	var a_cry := _agg(ids, cfg_crystal, fm, seeds)
	var a_cup := _agg(ids, cfg_cup, fm, seeds)
	var alt := _find_alt_fm(ids, cfg_crystal, seeds, fm, a_cry)
	var mark := "fm=%.2f" % fm
	if float(alt["fm"]) >= 0.0:
		fm = float(alt["fm"])
		a_cry = alt["agg"]
		a_orb = _agg(ids, cfg_orb, fm, seeds)
		a_cup = _agg(ids, cfg_cup, fm, seeds)
		mark = "重测 fm=%.2f" % fm
	print("%-22s | %-16s | 宝珠 %5.1f%% / 水晶球 %5.1f%% (%+5.1f) / 圣杯 %5.1f%% (%+5.1f) | 施法 %.1f/%.1f/%.1f 最多%d | %s" % [
		label, lineup, float(a_orb["rate"]), float(a_cry["rate"]),
		float(a_orb["rate"]) - float(a_cry["rate"]), float(a_cup["rate"]),
		float(a_orb["rate"]) - float(a_cup["rate"]), float(a_orb["casts"]),
		float(a_cry["casts"]), float(a_cup["casts"]), int(a_orb["max_casts"]), mark])


func _run_orb1(seeds: int) -> void:
	print("== G 追加 汲魔宝珠 EQP_061 1/2（对照水晶球 EQP_004 / 祈愿圣杯 EQP_024；%d 种子 × 6 对手）==" % seeds)
	_orb_triple("宗师", "宗师队", M4B, "CH_049", seeds)
	_orb_triple("精灵法师", "宗师队", M4B, "CH_020", seeds)
	_orb_triple("精灵法师", "起步队", M4, "CH_020", seeds)


func _run_orb2(seeds: int) -> void:
	print("== G 追加 汲魔宝珠 EQP_061 2/2（对照水晶球 EQP_004 / 祈愿圣杯 EQP_024；%d 种子 × 6 对手）==" % seeds)
	_orb_triple("焰狱法师", "恶魔超载", MD, "CH_032", seeds)
	_orb_triple("深渊术士", "诅咒蔓延", S1, "CH_033", seeds)
	_orb_triple("梦魇(近战有技能)", "噩梦连杀", NIGHTMARE, "CH_045", seeds)


func _run_custom(seeds_cli: int, fm_cli: float) -> void:
	var ids: Array = []
	for tok: String in str(_cli.get("ids", "")).split(",", false):
		var t := tok.strip_edges()
		if t != "":
			ids.append(t)
	if ids.is_empty():
		print("[custom] 缺少 ids=CH_xxx,...")
		return
	var cfg := {"place": str(_cli.get("place", "front"))}
	if _cli.has("tier"):
		cfg["tier"] = int(str(_cli["tier"]))
	if _cli.has("relics"):
		var rels: Array = []
		for tok2: String in str(_cli["relics"]).split(",", false):
			var rt := tok2.strip_edges()
			if rt != "":
				rels.append(rt)
		cfg["relics"] = rels
	if _cli.has("equips"):
		var eqs := {}
		for part: String in str(_cli["equips"]).split(";", false):
			var kv2 := part.split(":", true, 1)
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
		for part2: String in str(_cli["stars"]).split(";", false):
			var kv3 := part2.split(":", true, 1)
			if kv3.size() == 2:
				stars[kv3[0].strip_edges()] = int(kv3[1].strip_edges())
		cfg["stars"] = stars
	var seeds: int = int(_cli.get("seeds", str(seeds_cli)))
	var fm: float = float(_cli.get("fm", str(fm_cli)))
	_p("custom", ids, cfg, fm, seeds)
