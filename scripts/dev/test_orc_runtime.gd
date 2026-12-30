# -*- coding: utf-8 -*-
## 战帮（兽人）试玩入口与界面运行时测试（真实 battle_960 场景；warband 连打 3 回合无残留杂兵）。
## godot --headless --path . -s res://scripts/dev/test_orc_runtime.gd
extends SceneTree

var _pass := 0
var _fail := 0
var _frames := 0
var _scene: Node


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.set("pause_sim", true)
	root.add_child(_scene)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _apply_trial(bd: String) -> void:
	_scene._trial_bd = bd
	_scene._foe_scale = float(_scene._trial_default_foe_scale(bd))
	_scene._apply_trial_setup()
	_scene._run.init_card_pool(_scene._shop_pool)
	_scene._start()
	_scene._roll_shop(true)
	_scene._enter_prepare()
	if _scene._tick_timer != null:
		_scene._tick_timer.stop()


func _player_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0 and not u.is_token:
			out.append(u)
	return out


func _player_ids() -> Array:
	var ids: Array = []
	for u: BattleUnit in _player_units():
		ids.append(str(u.id))
	ids.sort()
	return ids


func _player_unit(id: String) -> BattleUnit:
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 0 and u.id == id and not u.is_token:
			return u
	return null


func _has_inventory(eqp_id: String, copies: int) -> bool:
	return _scene._run.inventory.count(eqp_id) == copies


func _state_from_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: BattleUnit in _scene._units:
		if u.side != 0 or u.summoned or u.is_token:
			continue
		var eqs: Array[String] = []
		for eq: String in u.equips:
			eqs.append(eq)
		out.append({
			"id": u.id, "star": u.star, "x": u.x, "y": u.y, "equips": eqs,
			"stats": {
				"hp": u.max_hp, "atk": u.atk, "def": u.defense,
				"atk_speed": u.atk_speed, "range": u.attack_range,
				"mana": u.max_mana, "skill_id": u.skill_id, "footprint": u.footprint,
			},
		})
	return out


func _state_from_snapshots(snaps: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in snaps:
		if not (raw is Dictionary):
			continue
		var s: Dictionary = raw
		var eqs: Array[String] = []
		var raw_eq: Variant = s.get("equips", [])
		if raw_eq is Array:
			for eq: Variant in raw_eq:
				eqs.append(str(eq))
		var st: Dictionary = s.get("stats", {})
		out.append({
			"id": str(s.get("id", "")), "star": int(s.get("star", 1)),
			"x": int(s.get("x", 0)), "y": int(s.get("y", 0)), "equips": eqs,
			"stats": {
				"hp": int(st.get("hp", 1)), "atk": int(st.get("atk", 0)),
				"def": int(st.get("def", 0)), "atk_speed": float(st.get("atk_speed", 10.0)),
				"range": int(st.get("range", 1)), "mana": int(st.get("mana", 0)),
				"skill_id": str(st.get("skill_id", "")), "footprint": int(st.get("footprint", 1)),
			},
		})
	return out


func _views_aligned() -> bool:
	return (_scene._units as Array).size() == (_scene._views as Array).size() \
		and (_scene.sim == null or (_scene.sim.units as Array).size() == (_scene._units as Array).size())


func _no_tokens_or_summons() -> bool:
	for u: BattleUnit in _scene._units:
		if u == null or u.summoned or u.is_token:
			return false
		if u.id == "TOK_GOBLIN":
			return false
	if _scene.sim != null:
		for u: BattleUnit in _scene.sim.units:
			if u == null or u.is_token:
				return false
	for raw: Variant in _scene._run.board:
		if raw is Dictionary:
			var d: Dictionary = raw
			if bool(d.get("is_token", false)) or bool(d.get("summoned", false)) \
					or str(d.get("id", "")) == "TOK_GOBLIN":
				return false
	var saved: Dictionary = _scene._run.to_dict()
	for raw2: Variant in saved.get("board", []):
		if raw2 is Dictionary:
			var d2: Dictionary = raw2
			if bool(d2.get("is_token", false)) or str(d2.get("id", "")) == "TOK_GOBLIN":
				return false
	return true


func _alive_tokens() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in _scene._units:
		if u != null and u.is_token and u.is_alive():
			out.append(u)
	return out


func _fight_to_end() -> Dictionary:
	var guard := 0
	var align_ok := true
	var peak_tokens := 0
	while _scene._run.is_battle() and _scene.sim != null and guard < 1500:
		_scene._on_tick()
		if not _views_aligned():
			align_ok = false
		peak_tokens = maxi(peak_tokens, _alive_tokens().size())
		guard += 1
	var settle: Dictionary = _scene._run.last_settle
	return {
		"win": bool(settle.get("win", false)),
		"ticks": int(_scene.sim.tick),
		"seconds": float(_scene.sim.tick) * float(_scene.TICK_SECONDS),
		"phase": int(_scene._run.phase),
		"aligned": align_ok,
		"peak": peak_tokens,
	}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_run_tests()
	print("orc runtime: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return true


func _run_tests() -> void:
	var orc_eqs: Array = _scene.WARBAND_TRIAL_EQUIPS
	var basics: Array = _scene.BASIC_EQUIPS
	# ---------------- 1) 战帮·铺满棋盘入口 ----------------
	_apply_trial("warband")
	_check(_scene._run.level == 7 and _scene._run.gold == 999,
		"warband trial: Lv7 / 999 gold")
	_check(_player_ids() == ["CH_004", "CH_009", "CH_018", "CH_019", "CH_023", "CH_042"],
		"warband trial: 6 orcs (盗贼/哥布林/步兵/盾卫/萨满/投掷手)")
	var inv_ok := true
	for eq: Variant in orc_eqs:
		if not _has_inventory(str(eq), 1):
			inv_ok = false
	for b: Variant in basics:
		if not _has_inventory(str(b), 2):
			inv_ok = false
	_check(inv_ok and _scene._run.abyss_cores == 1 and _scene._run.inventory.size() == 20
		and _has_inventory(GearRules.PROTO_ID, 1),
		"warband trial: backpack has all 7 warband equips x1, basics x2 each, 1 proto, 1 core")
	_check(_scene._run.population_cap() == 10 and _scene._board_population() == 6,
		"warband trial: Lv7 pop cap 10, board population 6")
	_check(not _scene._card_by_id.has("TOK_GOBLIN") and not _scene._shop_pool.any(
		func(c: Dictionary) -> bool: return str(c.get("id", "")) == "TOK_GOBLIN"),
		"shop pool / card index excludes TOK_GOBLIN")
	_check(_scene._card_by_id.has("CH_042") and _scene._card_by_id.has("CH_043")
		and _scene._card_by_id.has("CH_044") and _scene._card_by_id.has("CH_045")
		and _scene._card_by_id.has("CH_046") and _scene._card_by_id.has("CH_047")
		and _scene._card_by_id.has("CH_048") and _scene._card_by_id.has("CH_049")
		and _scene._card_by_id.has("CH_050") and _scene._card_by_id.has("CH_051")
		and _scene._card_by_id.has("CH_052")
		and _scene._shop_pool.size() == 52,
		"shop pool includes CH_042~CH_052 (52 characters)")
	var rows: Array = _scene._hud._synergy_rows()
	var orc_row: Dictionary = {}
	for r: Dictionary in rows:
		if str(r["name"]) == "兽人":
			orc_row = r
	_check(not orc_row.is_empty() and int(orc_row["count"]) == 6 and int(orc_row["tier"]) == 3,
		"warband trial: 兽人 row shows 6 / tier3")
	var orc_syn: Dictionary = orc_row.get("row", {})
	_check(str(orc_syn.get("tier1_effect", "")).contains("+25%")
		and str(orc_syn.get("tier2_effect", "")).contains("每 3 秒")
		and str(orc_syn.get("tier3_effect", "")).contains("哥布林暴徒")
		and str(orc_syn.get("tier3_effect", "")).contains("+35%"),
		"兽人 synergy text: 2/4/6 tiers match final values (25%/15%, 3s, 暴徒 +35%)")
	# 新装备悬停说明可取到
	var tip_ok := true
	var dl: Node = root.get_node("DataLoader")
	for eq_id: String in orc_eqs:
		var eq_row: Dictionary = dl.call("get_equipment", eq_id) as Dictionary
		var tip: String = _scene._equip_tooltip_text(eq_row)
		if tip.strip_edges() == "":
			tip_ok = false
	_check(tip_ok, "all 7 warband equipment tooltips produce text")
	# 开战快照 / 杂兵不进快照、人口、贩卖、三合一
	var pre_json := JSON.stringify(_state_from_units())
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_check(_scene._run.is_battle(), "warband round1 enters battle")
	_check(_scene.sim.rules.size() > 3 and _scene.sim.rules[_scene.sim.rules.size() - 1] is ArrowRules
		and _scene.sim.rules[_scene.sim.rules.size() - 2] is ArcaneRules
		and _scene.sim.rules[_scene.sim.rules.size() - 3] is HuntRules
		and _scene.sim.rules[_scene.sim.rules.size() - 4] is OrcRules,
		"OrcRules/HuntRules present; ArrowRules last, ArcaneRules second last in battle_960 sim rules")
	_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json
		and _scene._player_board.size() == 6 and _no_tokens_or_summons(),
		"battle start snapshot has 6 formal units, no tokens/summoned")
	# 推进到第一批杂兵入场
	var token_seen := false
	var view_ok := false
	var sell_ok := false
	var merge_ok := false
	var pop_ok := false
	var vanish_ok := false
	var peak := 0
	var align_ok := true
	var ghost_checked := false
	var guard := 0
	while _scene._run.is_battle() and guard < 1500:
		_scene._on_tick()
		guard += 1
		if not _views_aligned():
			align_ok = false
		peak = maxi(peak, _alive_tokens().size())
		if not token_seen:
			var toks := _alive_tokens()
			if not toks.is_empty():
				token_seen = true
				var tok := toks[0]
				var idx := (_scene._units as Array).find(tok)
				var v: Node2D = _scene._views[idx] if idx >= 0 and idx < (_scene._views as Array).size() else null
				if v is Sprite2D:
					var sp := v as Sprite2D
					view_ok = sp.texture == _scene._shop_textures.get("goblin", null) \
						and is_equal_approx(sp.scale.x, 0.75) and is_equal_approx(sp.scale.y, 0.75) \
						and sp.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
				# 人口不计杂兵
				pop_ok = _scene._board_population() == 6
				# 贩卖无效
				var gold_before: int = _scene._run.gold
				_scene._sell_board(tok)
				sell_ok = _scene._run.gold == gold_before and (_scene._units as Array).has(tok)
				# 三合一不吃杂兵
				var star_before := tok.star
				_scene._try_merge_all()
				merge_ok = (_scene._units as Array).has(tok) and tok.star == star_before
				# 杂兵倒下视图消失（无复生）
				_scene.sim.deal_damage(null, tok, 999999)
				_scene._update_visuals()
				var idx2 := (_scene._units as Array).find(tok)
				var v2: Node2D = _scene._views[idx2] if idx2 >= 0 and idx2 < (_scene._views as Array).size() else null
				vanish_ok = not tok.is_alive() and not _scene.sim.will_return(tok) \
					and (v2 == null or not v2.visible)
				ghost_checked = true
		if ghost_checked and _alive_tokens().size() > 0:
			# 后续继续跑
			pass
	_check(token_seen and view_ok,
		"tokens enter battle; view uses goblin texture scaled 0.75 nearest-neighbor")
	_check(pop_ok and sell_ok and merge_ok,
		"token not counted in population, cannot be sold, not merged")
	_check(vanish_ok, "fallen token view hides/disappears normally (no revive ghost)")
	_check(peak > 0 and peak <= 6, "warband round1 peak alive tokens %d in 1..6" % peak)
	_check(guard < 1500 and _scene._run.is_settle(), "warband round1 battle finishes")
	print("[orc runtime] warband trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f peak=%d" % [
		str(bool(_scene._run.last_settle.get("win", false))), int(_scene.sim.tick),
		float(_scene.sim.tick) * float(_scene.TICK_SECONDS), float(_scene._foe_scale), peak])
	_check(bool(_scene._run.last_settle.get("win", false)) and int(_scene.sim.tick) >= 80,
		"warband trial default: wins and lasts >= 8s (%.1fs)" % (float(_scene.sim.tick) * float(_scene.TICK_SECONDS)))
	_check(align_ok, "warband round1 _units/_views/sim.units aligned every tick incl. tokens")
	_check(_views_aligned() and _no_tokens_or_summons(),
		"warband round1 settle has no leftover tokens in units/views/snapshots/save")
	_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json,
		"warband round1 snapshot unchanged after battle")
	_scene._continue_after_settle()
	_check(_scene._run.is_prepare() and _views_aligned() and _no_tokens_or_summons()
		and JSON.stringify(_state_from_units()) == pre_json,
		"warband round1 prepare restored, no tokens/ghosts")
	# 再连打 2 回合
	for round_i: int in 2:
		_scene._on_start_battle()
		_scene._tick_timer.stop()
		_check(_scene._run.is_battle(), "warband round%d enters battle" % (round_i + 2))
		_check(JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json
			and _no_tokens_or_summons(),
			"warband round%d snapshot equal pre-battle and has no tokens" % (round_i + 2))
		var g := 0
		var al_ok := true
		var pk := 0
		while _scene._run.is_battle() and g < 1500:
			_scene._on_tick()
			g += 1
			if not _views_aligned():
				al_ok = false
			pk = maxi(pk, _alive_tokens().size())
		_check(g < 1500 and _scene._run.is_settle() and al_ok,
			"warband round%d finishes, aligned every tick (peak %d)" % [round_i + 2, pk])
		_check(_views_aligned() and _no_tokens_or_summons()
			and JSON.stringify(_state_from_snapshots(_scene._run.board)) == pre_json,
			"warband round%d settle no leftover tokens; snapshot unchanged" % (round_i + 2))
		_scene._continue_after_settle()
		_check(_scene._run.is_prepare() and _views_aligned() and _no_tokens_or_summons()
			and JSON.stringify(_state_from_units()) == pre_json,
			"warband round%d prepare restored with no tokens" % (round_i + 2))

	# ---------------- 2) 酋长冲锋入口 ----------------
	_apply_trial("warchief")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_001", "CH_007", "CH_009", "CH_018", "CH_023", "CH_043"],
		"warchief trial: Lv7 / 999 gold / 6 units 哥布林+步兵+萨满+酋长+骑士+牧师")
	var wrows: Array = _scene._hud._synergy_rows()
	var worc: Dictionary = {}
	for r: Dictionary in wrows:
		if str(r["name"]) == "兽人":
			worc = r
	_check(not worc.is_empty() and int(worc["count"]) == 4 and int(worc["tier"]) == 2,
		"warchief trial: 4 orcs tier2 (4-tier)")
	var wchief := _player_unit("CH_043")
	_check(wchief != null and wchief.max_hp == 165 and wchief.atk == 21
		and wchief.defense == 8 and wchief.max_mana == 120 and wchief.skill_id == "SKL_029",
		"warchief trial unit CH_043 uses final stats 165/21/8, mana 120, SKL_029")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var wres := _fight_to_end()
	print("[orc runtime] warchief trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f peak=%d" % [
		str(wres["win"]), int(wres["ticks"]), float(wres["seconds"]),
		float(_scene._foe_scale), int(wres["peak"])])
	_check(bool(wres["win"]) and int(wres["ticks"]) >= 80 and bool(wres["aligned"])
		and _no_tokens_or_summons(),
		"warchief trial default: wins, lasts >= 8s (%.1fs), no leftover tokens" % float(wres["seconds"]))

	# ---------------- 3) 哥布林入口 ----------------
	_apply_trial("goblin")
	_check(_scene._run.level == 7 and _scene._run.gold == 999
		and _player_ids() == ["CH_001", "CH_009", "CH_017", "CH_018", "CH_019", "CH_023"],
		"goblin trial: Lv7 / 999 / 6 units 哥布林+盾卫+步兵+萨满+骑士+守陵骷髅")
	var gob := _player_unit("CH_009")
	var sguard := _player_unit("CH_019")
	var kn := _player_unit("CH_001")
	_check(gob != null and gob.star == 3 and sguard != null and sguard.star == 3
		and kn != null and kn.star == 2,
		"goblin trial stars: 哥布林3★, 盾卫3★, 骑士2★")
	_check(sguard != null and sguard.equips.has("EQP_033"),
		"goblin trial: 3★ shieldguard carries EQP_033 兽人战旗")
	_check(_scene._shop_pool.size() == 52 and _scene._card_by_id.has("CH_042")
		and _scene._card_by_id.has("CH_043") and _scene._card_by_id.has("CH_044")
		and _scene._card_by_id.has("CH_045") and _scene._card_by_id.has("CH_046")
		and _scene._card_by_id.has("CH_047") and _scene._card_by_id.has("CH_048")
		and _scene._card_by_id.has("CH_049") and _scene._card_by_id.has("CH_050")
		and _scene._card_by_id.has("CH_051") and _scene._card_by_id.has("CH_052"),
		"goblin trial reuses full shop pool (52 characters)")
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	# 开战召来的杂兵：4 兽人 tier2，非暴徒白色；大旗加成来自 3★盾卫
	_scene._on_tick()
	_scene._tick_timer.stop()
	var gtoks := _alive_tokens()
	_check(not gtoks.is_empty() and gtoks.size() <= 6,
		"goblin trial: opening tokens spawned (count %d)" % gtoks.size())
	# tier2 1★ token base 75hp/9atk + banner：3★盾卫 max_hp 135*2.8=378→Oath? 2 guards (盾卫+守陵骷髅) +25% hp -> round(378*1.25)=473? then banner 15% not needed exact here
	if not gtoks.is_empty():
		var gidx := (_scene._units as Array).find(gtoks[0])
		var gv: Node2D = _scene._views[gidx] if gidx >= 0 and gidx < (_scene._views as Array).size() else null
		_check(gv is Sprite2D and is_equal_approx((gv as Sprite2D).scale.x, 0.75)
			and (gv as Sprite2D).modulate.is_equal_approx(Color.WHITE),
			"goblin trial: 4-orc tier2 token view 0.75 scale, plain (non-brute) tint")
	var gres := _fight_to_end()
	print("[orc runtime] goblin trial: win=%s ticks=%d sec=%.1f foe_scale=%.2f peak=%d" % [
		str(gres["win"]), int(gres["ticks"]), float(gres["seconds"]),
		float(_scene._foe_scale), int(gres["peak"])])
	_check(bool(gres["win"]) and int(gres["ticks"]) >= 80 and bool(gres["aligned"])
		and _no_tokens_or_summons(),
		"goblin trial default: wins, lasts >= 8s (%.1fs), no leftover tokens" % float(gres["seconds"]))
