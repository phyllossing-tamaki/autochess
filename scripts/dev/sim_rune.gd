# -*- coding: utf-8 -*-
## 符文工坊（矮人 + 战士 + 重甲）模拟：真实 BattleSim + 全部规则；side 0 启用 RuneRules，
## side 1 旧基准冻结（LegacyOrc / LegacyHunt / LegacyMage / LegacyElf / LegacyDwarf）。
## 用例格式同原型：名称|015 013 ...|{json}；键 fm、eq、dt、wt、ht、dbl、stars、relics，另加 foe、ls、prop。
## dbl 写 none / attr / all3，不写按真实规则（4 矮人默认只翻属性）。
## 运行：
##   godot --headless --path . --quit-after 60000 -s res://scripts/dev/sim_rune.gd -- file=用例.txt seeds=40
## 可选：shard=k/n（并行分片，按 case 序号取模）。
extends "res://scripts/dev/sim_arrow.gd"

const Shards := "shard"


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
	var file_path := str(_cli.get("file", ""))
	if file_path == "":
		print("[sim_rune] 缺少 file=用例.txt")
		quit(1)
		return
	var seeds := int(_cli.get("seeds", "40"))
	var shard_i := 0
	var shard_n := 1
	if _cli.has("shard"):
		var sp := str(_cli["shard"]).split("/", true, 1)
		shard_i = int(sp[0])
		shard_n = maxi(1, int(sp[1]) if sp.size() > 1 else 1)
	var text := ""
	if FileAccess.file_exists(file_path):
		text = FileAccess.get_file_as_string(file_path)
	elif FileAccess.file_exists("res://" + file_path):
		text = FileAccess.get_file_as_string("res://" + file_path)
	elif FileAccess.file_exists("user://" + file_path):
		text = FileAccess.get_file_as_string("user://" + file_path)
	else:
		print("[sim_rune] 找不到用例文件: %s" % file_path)
		quit(1)
		return
	var idx := 0
	for raw_line: String in text.split("\n", false):
		var line := raw_line.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var parts := line.split("|")
		if parts.size() < 2:
			continue
		var cur_idx := idx
		idx += 1
		if cur_idx % shard_n != shard_i:
			continue
		var label := parts[0].strip_edges()
		var ids: Array = []
		for tok: String in parts[1].strip_edges().split(" ", false):
			var t := tok.strip_edges()
			if t == "":
				continue
			ids.append(t if t.begins_with("CH_") else ("CH_" + t))
		var cfg: Dictionary = {}
		if parts.size() >= 3:
			var parsed: Variant = JSON.parse_string(parts[2].strip_edges())
			if parsed is Dictionary:
				cfg = parsed
		_run_case(cur_idx, label, ids, cfg, seeds)
	quit(0)


func _parse_eq_map(raw: String) -> Dictionary:
	var m: Dictionary = {}
	for part: String in raw.split(";", false):
		var kv := part.split(":", true, 1)
		if kv.size() != 2:
			continue
		var cid := kv[0].strip_edges()
		if not cid.begins_with("CH_"):
			cid = "CH_" + cid
		var list: Array = []
		for e: String in kv[1].split("+", false):
			var t := e.strip_edges()
			if t == "":
				continue
			list.append(t if t.begins_with("EQP_") else ("EQP_" + t))
		m[cid] = list
	return m


func _run_case(cur_idx: int, label: String, ids: Array, cfg: Dictionary, seeds: int) -> void:
	var fm := float(cfg.get("fm", 1.10))
	var foe_name := ""
	var foe_ids: Array = []
	var single := false
	if cfg.has("foe"):
		single = true
		var fraw := str(cfg["foe"]).strip_edges()
		if FOE_NAMED.has(fraw):
			foe_name = fraw
			foe_ids = _foe_ids(fraw)
		else:
			foe_name = "自定义"
			for ftok: String in fraw.split(",", false):
				var ft := ftok.strip_edges()
				if ft != "":
					foe_ids.append(ft if ft.begins_with("CH_") else ("CH_" + ft))
	if foe_ids.is_empty():
		single = false
	var totals := {
		"wins": 0, "n": 0, "tick": 0, "heavy": 0, "sweep": 0, "ls": 0,
		"coredead": 0, "peak_atk": 0, "peak_hp": 0, "anvil": 0,
		"payout": 0, "cap": 0, "timeout": 0,
	}
	var per: Array = []
	var foe_keys: Array = [foe_name] if single else FOE_NAMES
	for fname: String in foe_keys:
		var fids: Array = foe_ids if single else _foe_ids(fname)
		var w := 0
		for seed: int in range(seeds):
			var r := _fight_rune(ids, fids, seed, cfg, fm)
			if int(r["win"]) == 1:
				w += 1
				totals["wins"] = int(totals["wins"]) + 1
			totals["n"] = int(totals["n"]) + 1
			totals["tick"] = int(totals["tick"]) + int(r["tick"])
			totals["heavy"] = int(totals["heavy"]) + int(r["heavy"])
			totals["sweep"] = int(totals["sweep"]) + int(r["sweep"])
			totals["ls"] = int(totals["ls"]) + int(r["ls"])
			totals["coredead"] = int(totals["coredead"]) + int(r["coredead"])
			totals["peak_atk"] = int(totals["peak_atk"]) + int(r["peak_atk"])
			totals["peak_hp"] = int(totals["peak_hp"]) + int(r["peak_hp"])
			totals["anvil"] = int(totals["anvil"]) + int(r["anvil"])
			totals["payout"] = int(totals["payout"]) + int(r["payout"])
			totals["cap"] = int(totals["cap"]) + int(r["cap"])
			if int(r["winner"]) == -1:
				totals["timeout"] = int(totals["timeout"]) + 1
		per.append({"name": fname, "rate": 100.0 * float(w) / float(maxi(1, seeds))})
	var n := float(maxi(1, int(totals["n"])))
	var rate := 100.0 * float(totals["wins"]) / n
	var per_txt := ""
	for row: Dictionary in per:
		per_txt += " %s%.0f" % [str(row["name"]).left(1), float(row["rate"])]
	var prop_txt := ""
	if bool(cfg.get("prop", false)):
		prop_txt = " 险%.1f金 封顶%.0f%%" % [float(totals["payout"]) / n, 100.0 * float(totals["cap"]) / n]
	print("R#%d %-30s %5.1f%% %4.1fs 重%.1f 扫%.1f 吸%.0f 核死%.0f%% 峰攻%.0f 峰命%.0f 铁砧%.0f%%%s 超时%d |%s" % [
		cur_idx, label, rate, float(totals["tick"]) / n / 10.0,
		float(totals["heavy"]) / n, float(totals["sweep"]) / n, float(totals["ls"]) / n,
		100.0 * float(totals["coredead"]) / n, float(totals["peak_atk"]) / n,
		float(totals["peak_hp"]) / n, 100.0 * float(totals["anvil"]) / n,
		prop_txt, int(totals["timeout"]), per_txt])


func _fight_rune(ids: Array, foe_ids: Array, seed: int, cfg_in: Dictionary, fm: float) -> Dictionary:
	var cfg := cfg_in.duplicate(true)
	cfg["fm"] = fm
	if cfg.has("eq") and not cfg.has("equips"):
		cfg["equips"] = _parse_eq_map(str(cfg["eq"]))
	var a := _build(ids, 0, seed, cfg)
	var gear: Dictionary = cfg.get("equips", {})
	if not gear.is_empty():
		for raw: Variant in a:
			if not (raw is BattleUnit):
				continue
			var u := raw as BattleUnit
			var list: Variant = gear.get(u.id, [])
			if list is Array:
				for e: Variant in list:
					var s := str(e)
					if s != "":
						u.equips.append(s)
	var b := _build(foe_ids, 1, seed, {})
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
	sim.relics_by_side[0] = (cfg.get("relics", []) as Array).duplicate()
	sim.relics_by_side[1] = []
	var orc := LegacyOrc.make_orc_rule(true)
	var hunt_r := HuntRules.new()
	hunt_r.enabled = [true, false]
	var arc_r := ArcaneRules.new()
	arc_r.enabled = [true, false]
	var arrow_r := ArrowRules.new()
	arrow_r.enabled = [true, false]
	var rune_r := LegacyDwarf.make_rune_rule(true)
	if cfg.has("dt"):
		rune_r.force_dwarf_tier = int(cfg["dt"])
	if cfg.has("wt"):
		rune_r.force_warrior_tier = int(cfg["wt"])
	if cfg.has("ht"):
		rune_r.force_heavy_tier = int(cfg["ht"])
	if cfg.has("dbl"):
		match str(cfg["dbl"]):
			"none":
				rune_r.force_double = "none"
			"attr":
				rune_r.force_double = "attr"
			"all3", "all":
				rune_r.force_double = "all"
			_:
				rune_r.force_double = "auto"
	if cfg.has("ls"):
		rune_r.heavy_lifesteal_pct = float(cfg["ls"])
	if bool(cfg.get("prop", false)):
		rune_r.property_insurance_enabled = true
	for r: BattleRule in [EquipRules.new(), rune_r, HumanRules.new(), OathRules.new(), VitalityRules.new(),
			CurseRules.new(), BloodRules.new(), UndeadRules.new(), RelicRules.new(sim.relics_by_side),
			orc, hunt_r, arc_r, arrow_r]:
		sim.rules.append(r)
	_place_side0(a, "front")
	_cluster_arrow(a)
	_apply_syn_rows(res, a, _chars_rows)
	_apply_syn_rows(res, b, LegacyDwarf.legacy_character_rows(_chars_rows))
	var order_units: Array = a + b if seed % 2 == 0 else b + a
	for u4: BattleUnit in order_units:
		sim.add_unit(u4)
	var ev := {"heavy": 0, "sweep": 0, "coredead": 0, "anvil": 0}
	var core_ref: Array = [null]
	sim.event_sink = func(event: String, payload: Dictionary) -> void:
		if event == "on_heavy_hit":
			ev["heavy"] = int(ev["heavy"]) + 1
		elif event == "on_sweep":
			ev["sweep"] = int(ev["sweep"]) + 1
		elif event == "on_death":
			var dead: Variant = payload.get("owner", payload.get("target", null))
			if core_ref[0] != null and dead == core_ref[0]:
				ev["coredead"] = 1
		elif event == "on_core_changed":
			if int(payload.get("side", -1)) == 0:
				ev["anvil"] = int(ev["anvil"]) + 1
	sim.start_battle()
	var core_u: BattleUnit = rune_r.core(0)
	core_ref[0] = core_u
	var peak_atk := 0
	var peak_hp := 0
	if core_u != null:
		peak_atk = maxi(peak_atk, core_u.atk)
		peak_hp = maxi(peak_hp, core_u.max_hp)
	while not sim.is_over() and sim.tick < BattleSim.MAX_TICKS:
		sim.step()
		if core_u != null:
			peak_atk = maxi(peak_atk, core_u.atk)
			peak_hp = maxi(peak_hp, core_u.max_hp)
	var w := -1
	if sim.side_alive(1) == 0 and sim.side_alive(0) > 0:
		w = 0
	elif sim.side_alive(0) == 0 and sim.side_alive(1) > 0:
		w = 1
	var payout := 0
	var cap := 0
	if bool(cfg.get("prop", false)) and w == 1:
		payout = rune_r.property_payout(0)
		if payout >= rune_r.property_insurance_cap:
			cap = 1
	return {
		"win": 1 if w == 0 else 0, "winner": w, "tick": sim.tick,
		"heavy": int(ev["heavy"]), "sweep": int(ev["sweep"]), "ls": rune_r.heavy_heal_total,
		"coredead": int(ev["coredead"]), "peak_atk": peak_atk, "peak_hp": peak_hp,
		"anvil": int(ev["anvil"]), "payout": payout, "cap": cap,
		"casts": 0, "volleys": 0, "glove": 0, "glove_attacks": 0, "team_attacks": 0,
		"roots": 0, "dodges": 0,
	}
