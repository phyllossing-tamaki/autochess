# -*- coding: utf-8 -*-
## 装备获取阶段 2 第 1 步：数据、规则、掉落、奖励、商店、存档单测。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_gear_rules.gd
extends SceneTree

const SAVE_PATH := "user://test_gear_rules_save.json"
const FUSE_EXPECT := {
	"EQP_001": ["EQP_034", "EQP_074"],
	"EQP_002": ["EQP_043", "EQP_064"],
	"EQP_003": ["EQP_040", "EQP_073", "EQP_075"],
	"EQP_004": ["EQP_032", "EQP_042"],
	"EQP_005": ["EQP_031", "EQP_059"],
	"EQP_006": ["EQP_053", "EQP_054", "EQP_065"],
}

var _pass := 0
var _fail := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _deep_eq(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	if ta != tb:
		if (ta == TYPE_INT or ta == TYPE_FLOAT) and (tb == TYPE_INT or tb == TYPE_FLOAT):
			return float(a) == float(b)
		return false
	if ta == TYPE_DICTIONARY:
		var da: Dictionary = a
		var db: Dictionary = b
		if da.size() != db.size():
			return false
		for k: Variant in da:
			if not db.has(k) or not _deep_eq(da[k], db[k]):
				return false
		return true
	if ta == TYPE_ARRAY:
		var aa: Array = a
		var ab: Array = b
		if aa.size() != ab.size():
			return false
		for i in aa.size():
			if not _deep_eq(aa[i], ab[i]):
				return false
		return true
	return a == b


func _state_sig(st: RunState) -> Dictionary:
	return {
		"inventory": st.inventory.duplicate(),
		"gold": st.gold,
		"abyss_cores": st.abyss_cores,
		"forge_cache": st.forge_cache.duplicate(true),
		"rng_state": st.rng.state,
		"pending_rewards": st.pending_rewards.duplicate(true),
		"drop_dry": st.drop_dry,
		"core_owed": st.core_owed,
		"gear_shop": st.gear_shop.duplicate(true),
		"gear_visit": st.gear_visit.duplicate(true),
		"exp": st.exp,
		"level": st.level,
	}


func _same_sig(st: RunState, sig: Dictionary) -> bool:
	return _deep_eq(_state_sig(st), sig)


func _prep_pair(st: RunState, a: String, b: String, seed_val: int, gold: int = 100) -> void:
	st.run_flow = true
	st.rng.seed = seed_val
	st.inventory.clear()
	st.inventory.append(a)
	st.inventory.append(b)
	st.gold = gold
	st.forge_cache.clear()
	st.board.clear()
	st.pending_rewards.clear()
	st.drop_dry = 0
	st.core_owed = false
	st.gear_shop.clear()
	st.gear_visit = {}
	st.phase = RunState.Phase.PREPARE


func _make_settle_state(stage_val: int, cell_val: int, option: Dictionary, seed_val: int,
		gold: int = 100, insurance: int = 3) -> RunState:
	var st := RunState.new()
	st.run_flow = true
	st.run_seed = 12345
	st.rng.seed = seed_val
	st.stage = stage_val
	st.cell = cell_val
	st.route_options.clear()
	st.route_options.append(option.duplicate(true))
	st.route_pick = 0
	st.phase = RunState.Phase.PREPARE
	st.inventory.clear()
	st.pending_rewards.clear()
	st.drop_dry = 0
	st.core_owed = false
	st.abyss_cores = 0
	st.gold = gold
	st.insurance = insurance
	st.battles_lost = 0
	st.defeated = false
	st.board.clear()
	return st


func _make_choose_state(stage_val: int, cell_val: int, option: Dictionary, seed_val: int) -> RunState:
	var st := RunState.new()
	st.run_flow = true
	st.run_seed = 12345
	st.rng.seed = seed_val
	st.stage = stage_val
	st.cell = cell_val
	st.route_options.clear()
	st.route_options.append(option.duplicate(true))
	st.route_pick = -1
	st.phase = RunState.Phase.CHOOSE
	st.inventory.clear()
	st.pending_rewards.clear()
	st.drop_dry = 0
	st.core_owed = false
	st.abyss_cores = 0
	st.gold = 100
	st.board.clear()
	return st


func _option_battle(tier: String, reward_gold: int = 0) -> Dictionary:
	return {
		"type": "battle", "tier": tier, "encounter": "ENC_S1_A1",
		"power": 1.0, "reward_gold": reward_gold,
	}


func _option_boss() -> Dictionary:
	return {
		"type": "boss", "tier": "boss", "encounter": "ENC_S1_BOSS",
		"power": 1.0, "reward_gold": 0,
	}


func _option_shop() -> Dictionary:
	return {
		"type": "shop", "tier": "normal", "encounter": "",
		"power": 1.0, "reward_gold": Economy.GEAR_SHOP_GOLD,
	}


func _initialize() -> void:
	_test_data()
	_test_school_helpers()
	_test_pairs()
	_test_match_first()
	_test_first_card_match()
	_test_transforms()
	_test_crowns()
	_test_forge_failures()
	_test_cache_cleared_after_forge()
	_test_drops()
	_test_elite_boss_core()
	_test_rewards()
	_test_shop()
	_test_sell()
	_test_route_rules()
	_test_win_gold_rules()
	_test_random_elite()
	_test_save()
	_test_legacy_flow_off()
	RunSave.clear(SAVE_PATH)
	print("gear rules: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------------------
# 数据
# ---------------------------------------------------------------------------

func _test_data() -> void:
	var rows: Array = RuleData.table("equipment")
	_check(rows.size() == 77, "equipment total 77")
	_check(GearRules.basics().size() == 6, "6 basics (proto excluded)")
	_check(GearRules.all_of("proto") == ["EQP_077"], "1 proto EQP_077")
	_check(GearRules.all_of("quality").size() == 38, "38 quality")
	_check(GearRules.all_of("legend").size() == 10, "10 non-transform legend")
	_check(GearRules.all_of("transform").size() == 14, "14 transforms")
	_check(GearRules.crowns().size() == 8, "8 crowns")
	_check(GearRules.SCHOOLS.size() == 8, "8 schools")

	var counts := {}
	var owners_ok := true
	for school: String in GearRules.SCHOOLS:
		counts[school] = {"q": 0, "l": 0, "m": 0}
	for raw: Variant in rows:
		var row: Dictionary = raw
		var id := str(row.get("id", ""))
		var tier := GearRules.tier_of(id)
		if tier == "quality" or tier == "legend" or tier == "mythic":
			var school := str(row.get("school", "")).strip_edges()
			if not GearRules.SCHOOLS.has(school):
				owners_ok = false
				continue
			var key := "q" if tier == "quality" else ("l" if tier == "legend" else "m")
			counts[school][key] = int(counts[school][key]) + 1
		elif str(row.get("school", "")).strip_edges() != "":
			owners_ok = false
	_check(owners_ok, "all quality/legend/mythic have valid school; others have none")
	var school_counts_ok := true
	for school: String in GearRules.SCHOOLS:
		if int(counts[school]["q"]) < 1 or int(counts[school]["l"]) < 1 \
				or int(counts[school]["m"]) != 1:
			school_counts_ok = false
	_check(school_counts_ok, "each school has >=1 quality, >=1 legend, exactly 1 mythic")

	var proto: Dictionary = RuleData.index("equipment").get("EQP_077", {})
	_check(str(proto.get("name_zh", "")) == "转职原型" and str(proto.get("rarity", "")) == "基础"
		and int(proto.get("cost", 0)) == 40 and int(proto.get("stat_atk", 0)) == 3
		and int(proto.get("stat_hp", 0)) == 20
		and str(proto.get("effect_zh", "")) == "攻击 +3，生命 +20。和 1 件基础装备融合成转职装备",
		"EQP_077 proto data")
	_check(RuneRules.is_registered("EQP_077") and RuneRules.rune_category("EQP_077") == "attr",
		"EQP_077 registered as attr in RuneRules")

	var fuse_ok := true
	for base: String in FUSE_EXPECT:
		var got := GearRules.transforms_of_base(base)
		var want: Array = FUSE_EXPECT[base]
		if got.size() != want.size():
			fuse_ok = false
		for id: String in want:
			if not got.has(id):
				fuse_ok = false
	for raw: Variant in rows:
		var row: Dictionary = raw
		var has_grant := str(row.get("grant_trait", "")).strip_edges() != ""
		var fuse := str(row.get("fuse_base", "")).strip_edges()
		if has_grant:
			if not GearRules.basics().has(fuse) or str(row.get("forge_from", "")) != "":
				fuse_ok = false
		elif fuse != "":
			fuse_ok = false
	_check(fuse_ok, "14 transforms fuse_base mapping exact; forge_from empty; others no fuse_base")

	var cat_ok := true
	var cat_counts := {"武器": 0, "防具": 0, "辅助": 0}
	for raw: Variant in rows:
		var crow: Dictionary = raw
		var cat := str(crow.get("category", ""))
		if not cat_counts.has(cat):
			cat_ok = false
		else:
			cat_counts[cat] = int(cat_counts[cat]) + 1
	_check(cat_ok and int(cat_counts["武器"]) == 24 and int(cat_counts["防具"]) == 16
		and int(cat_counts["辅助"]) == 37,
		"all 77 equipment rows have category 武器24/防具16/辅助37")


# ---------------------------------------------------------------------------
# 配对候选不变量
# ---------------------------------------------------------------------------

func _pair_result_ok(opts: Array[String], pool: Array[String], mats: Array) -> bool:
	var seen := {}
	for id: String in opts:
		if seen.has(id) or not pool.has(id):
			return false
		seen[id] = true
	if opts.size() != mini(3, pool.size()):
		return false
	for raw_mp: Variant in mats:
		var mp: Array = raw_mp
		var has := false
		for raw_id: Variant in mp:
			if opts.has(str(raw_id)):
				has = true
				break
		if not has:
			return false
	return true


func _sorted_strs(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in raw:
		out.append(str(v))
	out.sort()
	return out


func _test_school_helpers() -> void:
	var expected := {
		"战帮": "兽人", "亡灵": "亡灵", "守誓": "人族/守卫", "血契": "恶魔/术士",
		"狩猎": "野兽/刺客", "奥术": "法师", "箭雨": "精灵/游侠", "符文": "矮人/战士/重甲",
	}
	var labels_ok := GearRules.school_label("") == ""
	for school: String in GearRules.SCHOOLS:
		if GearRules.school_label(school) != str(expected.get(school, "")):
			labels_ok = false
	_check(labels_ok, "school_label maps all 8 schools to synergy labels")
	var basics_ok := true
	for b: String in GearRules.basics():
		var expected_b: Array = []
		expected_b.append_array(GearRules.qualities_of_base(b))
		expected_b.append_array(GearRules.transforms_of_base(b))
		var via_pool: Array = []
		via_pool.append_array(GearRules.pair_pool(b, b))
		via_pool.append_array(GearRules.pair_pool(GearRules.PROTO_ID, b))
		if _sorted_strs(GearRules.builds_into(b)) != _sorted_strs(expected_b) \
				or _sorted_strs(GearRules.builds_into(b)) != _sorted_strs(via_pool):
			basics_ok = false
	_check(basics_ok, "builds_into(basic) = own quality column + transforms = pair_pool")
	var proto_expected: Array = GearRules.all_of("transform")
	var proto_pool: Array = []
	for b2: String in GearRules.basics():
		proto_pool.append_array(GearRules.pair_pool(GearRules.PROTO_ID, b2))
	_check(_sorted_strs(GearRules.builds_into(GearRules.PROTO_ID)) == _sorted_strs(proto_expected)
		and _sorted_strs(GearRules.builds_into(GearRules.PROTO_ID)) == _sorted_strs(proto_pool),
		"builds_into(proto) = all 14 transforms from pair_pool")
	var q_ok := GearRules.all_of("quality").size() == 38
	for q: String in GearRules.all_of("quality"):
		var exp_q: Array = GearRules.legends_of_school(GearRules.school_of(q))
		if _sorted_strs(GearRules.builds_into(q)) != _sorted_strs(exp_q) \
				or _sorted_strs(GearRules.builds_into(q)) != _sorted_strs(GearRules.pair_pool(q, q)):
			q_ok = false
	_check(q_ok, "38 qualities builds_into = school legends = pair_pool(q,q)")
	var l_ok := GearRules.all_of("legend").size() == 10
	for l: String in GearRules.all_of("legend"):
		if _sorted_strs(GearRules.builds_into(l)) != _sorted_strs(GearRules.crowns()):
			l_ok = false
	_check(l_ok, "10 legends builds_into = 8 crowns")
	var t_ok := GearRules.all_of("transform").size() == 14
	for t: String in GearRules.all_of("transform"):
		if not GearRules.builds_into(t).is_empty():
			t_ok = false
		for b3: String in GearRules.basics():
			if not GearRules.pair_pool(t, b3).is_empty():
				t_ok = false
	_check(t_ok, "14 transforms builds_into empty and not in pair_pool")
	_check(GearRules.can_make_now("EQP_020", ["EQP_001", "EQP_006"], 0)
		and GearRules.can_make_now("EQP_020", ["EQP_001", "EQP_001"], 0)
		and not GearRules.can_make_now("EQP_020", ["EQP_001"], 0)
		and not GearRules.can_make_now("EQP_020", ["EQP_002", "EQP_006"], 0)
		and not GearRules.can_make_now("EQP_020", ["EQP_001", GearRules.PROTO_ID], 0),
		"can_make_now quality: 2 basics incl base; proto is not basic")
	_check(GearRules.can_make_now("EQP_038", ["EQP_019", "EQP_011"], 0)
		and GearRules.can_make_now("EQP_038", ["EQP_019", "EQP_019"], 0)
		and not GearRules.can_make_now("EQP_038", ["EQP_019"], 0)
		and not GearRules.can_make_now("EQP_038", ["EQP_011", "EQP_010"], 0)
		and not GearRules.can_make_now("EQP_038", ["EQP_019", "EQP_001"], 0),
		"can_make_now legend: 2 qualities incl school")
	_check(GearRules.can_make_now("EQP_034", [GearRules.PROTO_ID, "EQP_001"], 0)
		and not GearRules.can_make_now("EQP_034", [GearRules.PROTO_ID, "EQP_002"], 0)
		and not GearRules.can_make_now("EQP_034", ["EQP_001", "EQP_001"], 0),
		"can_make_now transform: proto + matching base")
	_check(GearRules.can_make_now("EQP_044", ["EQP_038"], 1)
		and not GearRules.can_make_now("EQP_044", ["EQP_038"], 0)
		and not GearRules.can_make_now("EQP_044", ["EQP_031"], 1)
		and not GearRules.can_make_now("EQP_044", [], 1),
		"can_make_now crown: legend + core; transform is not legend")
	_check(not GearRules.can_make_now("EQP_001", ["EQP_001", "EQP_006"], 0)
		and not GearRules.can_make_now(GearRules.PROTO_ID, [GearRules.PROTO_ID], 0),
		"can_make_now basic/proto false")


func _test_win_gold_rules() -> void:
	var rows: Array = RuleData.table("routes")
	rows.append({
		"id": "RTE_TEST_WG", "stage": 2, "cell": 1, "pool": "s1_a", "power": 1.0, "win_gold": 80,
		"slots": [
			{"type": "battle", "tier": "normal"},
			{"type": "battle", "tier": "elite", "power": 1.0},
			{"type": "shop", "tier": "normal"},
		],
	})
	var opts := RunRoute.options(31415, 2, 1)
	rows.pop_back()
	var battle_rewards: Array = []
	var shop_reward := -1
	for o: Dictionary in opts:
		if str(o.get("type", "")) == "shop":
			shop_reward = int(o.get("reward_gold", -1))
		elif str(o.get("type", "")) == "battle":
			battle_rewards.append(int(o.get("reward_gold", -1)))
	_check(opts.size() == 3 and battle_rewards == [80, 80] and shop_reward == Economy.GEAR_SHOP_GOLD,
		"win_gold adds to battle/elite reward_gold, not shop")
	var zero_ok := true
	for o2: Dictionary in RunRoute.options(31415, 1, 4):
		if str(o2.get("type", "")) == "battle" and int(o2.get("reward_gold", -1)) != 0:
			zero_ok = false
	_check(zero_ok, "rows without win_gold keep reward_gold 0")
	var row1: Dictionary = RunRoute.cell_row(1, 1)
	var o1 := RunRoute.options(777, 1, 1)
	_check(int(row1.get("win_gold", -1)) >= 0 and not o1.is_empty()
		and int(o1[0].get("reward_gold", -1)) == int(row1["win_gold"]),
		"cell 1 battle option carries win_gold")


func _test_pairs() -> void:
	var st1 := RunState.new()
	var st2 := RunState.new()
	var basics := GearRules.basics()
	var combo_count := 0
	var bad_pool := 0
	var bad_size := 0
	var bad_sym := 0
	var bad_stable := 0
	var bad_refresh := 0
	var sample_fail := ""
	for i in basics.size():
		for j in range(i, basics.size()):
			var a := basics[i]
			var b := basics[j]
			var pool := GearRules.pair_pool(a, b)
			var mats := [GearRules.qualities_of_base(a), GearRules.qualities_of_base(b)]
			for seed_i in 50:
				combo_count += 1
				var sv := 100000 + i * 5000 + j * 100 + seed_i
				_prep_pair(st1, a, b, sv)
				_prep_pair(st2, b, a, sv)
				var op1 := st1.pair_options(a, b)
				var op2 := st2.pair_options(b, a)
				if not _pair_result_ok(op1, pool, mats):
					bad_pool += 1
					if sample_fail == "":
						sample_fail = "%s+%s seed=%d opts=%s" % [a, b, seed_i, str(op1)]
				if op1.size() != mini(3, pool.size()):
					bad_size += 1
				if op1 != op2:
					bad_sym += 1
					if sample_fail == "":
						sample_fail = "sym %s+%s seed=%d %s vs %s" % [a, b, seed_i, str(op1), str(op2)]
				var rng_snap := st1.rng.state
				var again := st1.pair_options(a, b)
				if again != op1 or st1.rng.state != rng_snap:
					bad_stable += 1
				if st1.can_refresh_pair(a, b):
					var gold0 := st1.gold
					var msg := st1.refresh_pair(a, b)
					var refreshed := st1.pair_options(a, b)
					if msg != "" or st1.gold != gold0 - Economy.GEAR_REFRESH_COST \
							or not _pair_result_ok(refreshed, pool, mats) \
							or _deep_eq(st1.rng.state, rng_snap):
						bad_refresh += 1
						if sample_fail == "":
							sample_fail = "refresh %s+%s seed=%d msg=%s gold=%d/%d opts=%s" % [
								a, b, seed_i, msg, st1.gold, gold0, str(refreshed)]
	_check(combo_count == 21 * 50 and bad_pool == 0,
		"basic pairs x50: candidates from materials/cover both/no dupes %s" % sample_fail)
	_check(bad_size == 0, "basic pairs x50: exactly 3 when pool >=3")
	_check(bad_sym == 0, "basic pairs x50: (a,b) == (b,a)")
	_check(bad_stable == 0, "basic pairs x50: second call stable, no extra rng")
	_check(bad_refresh == 0, "basic pairs x50: refresh costs 10 gold, stays valid %s" % sample_fail)

	# 8 个流派两两组合（含相同），每种 3 对具体装备，各 50 个种子
	var quals_by_school := {}
	for school: String in GearRules.SCHOOLS:
		var list: Array[String] = []
		for id: String in GearRules.all_of("quality"):
			if GearRules.school_of(id) == school:
				list.append(id)
		quals_by_school[school] = list
	var l_combo := 0
	var l_bad_pool := 0
	var l_bad_size := 0
	var l_bad_sym := 0
	var l_bad_stable := 0
	var l_bad_refresh := 0
	var l_sample := ""
	for si in GearRules.SCHOOLS.size():
		var sa := GearRules.SCHOOLS[si]
		for sj in range(si, GearRules.SCHOOLS.size()):
			var sb := GearRules.SCHOOLS[sj]
			var la: Array[String] = quals_by_school[sa]
			var lb: Array[String] = quals_by_school[sb]
			for k in 3:
				l_combo += 1
				var a2 := la[k % la.size()]
				var b2 := lb[(k + si + sj) % lb.size()]
				var pool2 := GearRules.pair_pool(a2, b2)
				var mats2 := [
					GearRules.legends_of_school(GearRules.school_of(a2)),
					GearRules.legends_of_school(GearRules.school_of(b2)),
				]
				for seed_i in 50:
					var sv2 := 700000 + si * 10000 + sj * 500 + k * 50 + seed_i
					_prep_pair(st1, a2, b2, sv2)
					_prep_pair(st2, b2, a2, sv2)
					var op1 := st1.pair_options(a2, b2)
					var op2 := st2.pair_options(b2, a2)
					if not _pair_result_ok(op1, pool2, mats2):
						l_bad_pool += 1
						if l_sample == "":
							l_sample = "legend %s+%s seed=%d opts=%s pool=%s" % [
								a2, b2, seed_i, str(op1), str(pool2)]
					if op1.size() != mini(3, pool2.size()):
						l_bad_size += 1
					if op1 != op2:
						l_bad_sym += 1
						if l_sample == "":
							l_sample = "legend sym %s+%s seed=%d %s vs %s" % [
								a2, b2, seed_i, str(op1), str(op2)]
					var rng_snap := st1.rng.state
					var again := st1.pair_options(a2, b2)
					if again != op1 or st1.rng.state != rng_snap:
						l_bad_stable += 1
					if st1.can_refresh_pair(a2, b2):
						var gold0 := st1.gold
						var msg := st1.refresh_pair(a2, b2)
						var refreshed := st1.pair_options(a2, b2)
						if msg != "" or st1.gold != gold0 - Economy.GEAR_REFRESH_COST \
								or not _pair_result_ok(refreshed, pool2, mats2):
							l_bad_refresh += 1
							if l_sample == "":
								l_sample = "legend refresh %s+%s seed=%d msg=%s" % [
									a2, b2, seed_i, msg]
	_check(l_combo == 36 * 3 and l_bad_pool == 0,
		"quality pairs 36 school combos x3 x50: valid candidates %s" % l_sample)
	_check(l_bad_size == 0, "quality pairs x150: size = min(3, pool)")
	_check(l_bad_sym == 0, "quality pairs x150: (a,b) == (b,a)")
	_check(l_bad_stable == 0, "quality pairs x150: cached second call stable")
	_check(l_bad_refresh == 0, "quality pairs x150: refresh costs 10 gold")


# ---------------------------------------------------------------------------
# 主会话补丁：池子 <=3 时也把对得上的挪到第 1 张
# ---------------------------------------------------------------------------

func _test_match_first() -> void:
	var pool := ["EQP_019", "EQP_007", "EQP_013"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var before := rng.state
	var got := GearRules.pick_three(pool, [], ["亡灵"], rng)
	_check(got == ["EQP_013", "EQP_019", "EQP_007"] and rng.state == before,
		"pick_three pool<=3 moves matching school first without rng")
	var got2 := GearRules.pick_three(pool, [], ["奥术"], rng)
	_check(got2 == ["EQP_019", "EQP_007", "EQP_013"] and rng.state == before,
		"pick_three pool<=3 keeps order when no school matches")
	var direct := GearRules._match_first(["EQP_019", "EQP_013"], ["守誓"])
	_check(direct == ["EQP_019", "EQP_013"], "_match_first moves matching id to front")


# ---------------------------------------------------------------------------
# 第 1 张对得上
# ---------------------------------------------------------------------------

func _test_first_card_match() -> void:
	var order1 := GearRules.school_order(
		[{"name_zh": "人族", "count": 2}, {"name_zh": "守卫", "count": 2},
		{"name_zh": "兽人", "count": 3}, {"name_zh": "精灵", "count": 1}], [])
	_check(order1 == ["守誓", "战帮", "箭雨"], "school_order sums active synergy counts by school")
	var order2 := GearRules.school_order(
		[{"name_zh": "兽人", "count": 2}, {"name_zh": "亡灵", "count": 2},
		{"name_zh": "精灵", "count": 2}, {"name_zh": "矮人", "count": 2}], [])
	_check(order2 == ["战帮", "亡灵", "箭雨", "符文"], "school_order ties follow SCHOOLS order")
	var order3 := GearRules.school_order(["辅助"], ["EQP_026", "EQP_027", "EQP_007"])
	_check(order3 == ["血契", "战帮"], "school_order falls back to owned quality counts")
	var order4 := GearRules.school_order([], ["EQP_001", "EQP_077", "EQP_030"])
	_check(order4.is_empty(), "school_order ignores non-quality and returns empty")
	_check(GearRules.school_order([], []).is_empty(), "school_order no info returns empty")

	var st := RunState.new()
	var matches := true
	for seed_i in 50:
		_prep_pair(st, "EQP_001", "EQP_002", 2000 + seed_i)
		st.board = [{"id": "CH_001"}, {"id": "CH_003"}]
		var opts := st.pair_options("EQP_001", "EQP_002")
		if opts.size() != 3 or GearRules.school_of(opts[0]) != "守誓":
			matches = false
	_check(matches, "first card matches active synergy school (50 seeds)")

	var owned_ok := true
	for seed_i in 50:
		_prep_pair(st, "EQP_001", "EQP_006", 3000 + seed_i)
		st.inventory.append("EQP_020")
		st.inventory.append("EQP_022")
		st.inventory.append("EQP_007")
		var opts2 := st.pair_options("EQP_001", "EQP_006")
		if opts2.size() != 3 or GearRules.school_of(opts2[0]) != "守誓":
			owned_ok = false
	_check(owned_ok, "first card matches owned quality school when no active synergy")

	var fallback_ok := true
	var no_info_ok := true
	var pool12 := GearRules.pair_pool("EQP_001", "EQP_002")
	for seed_i in 50:
		_prep_pair(st, "EQP_001", "EQP_002", 4000 + seed_i)
		st.inventory.append("EQP_056")  # 奥术，不在 001/002 的池子里
		var opts3 := st.pair_options("EQP_001", "EQP_002")
		if opts3.size() != 3:
			fallback_ok = false
		for id: String in opts3:
			if not pool12.has(id):
				fallback_ok = false
		_prep_pair(st, "EQP_001", "EQP_002", 5000 + seed_i)
		var opts4 := st.pair_options("EQP_001", "EQP_002")
		if opts4.size() != 3:
			no_info_ok = false
		for id2: String in opts4:
			if not pool12.has(id2):
				no_info_ok = false
	_check(fallback_ok, "no matching school in pool falls back without error")
	_check(no_info_ok, "no synergy and no owned quality still returns 3 candidates")


# ---------------------------------------------------------------------------
# 转职 / 王冠
# ---------------------------------------------------------------------------

func _test_transforms() -> void:
	var st := RunState.new()
	var bad_fwd := 0
	var bad_rev := 0
	var bad_candidates := 0
	for base: String in FUSE_EXPECT:
		var want: Array = FUSE_EXPECT[base]
		var found := GearRules.transforms_of_base(base)
		if found.size() != want.size():
			bad_candidates += 1
		for t: String in want:
			if not found.has(t):
				bad_candidates += 1
			_prep_pair(st, GearRules.PROTO_ID, base, 6000 + _pass + _fail)
			var rng_before := st.rng.state
			var opts := st.pair_options(GearRules.PROTO_ID, base)
			if opts.size() != want.size() or not st.forge_cache.is_empty() \
					or st.rng.state != rng_before or st.can_refresh_pair(GearRules.PROTO_ID, base):
				bad_candidates += 1
			for id: String in want:
				if not opts.has(id):
					bad_candidates += 1
			if st.pair_check(GearRules.PROTO_ID, base) != "":
				bad_candidates += 1
			if st.forge_pair(GearRules.PROTO_ID, base, t) != "":
				bad_fwd += 1
			elif st.inventory != [t] or st.gold != 100 - Economy.GEAR_TRANSFORM_COST \
					or not st.forge_cache.is_empty():
				bad_fwd += 1
			_prep_pair(st, GearRules.PROTO_ID, base, 6500 + _pass + _fail)
			var opts_rev := st.pair_options(base, GearRules.PROTO_ID)
			if opts_rev != opts:
				bad_candidates += 1
			if st.forge_pair(base, GearRules.PROTO_ID, t) != "":
				bad_rev += 1
			elif st.inventory != [t]:
				bad_rev += 1
	_check(bad_candidates == 0, "14 transforms: candidates match 1.1, no cache/rng, no refresh")
	_check(bad_fwd == 0, "14 transforms craftable proto first")
	_check(bad_rev == 0, "14 transforms craftable proto second")


func _test_crowns() -> void:
	var crowns := GearRules.crowns()
	var craft_ok := true
	for crown: String in crowns:
		var st := RunState.new()
		st.inventory.clear()
		st.inventory.append("EQP_030")
		st.gold = Economy.GEAR_CROWN_COST
		st.abyss_cores = 1
		var msg := st.forge_crown("EQP_030", crown)
		if msg != "" or st.inventory != [crown] or st.gold != 0 or st.abyss_cores != 0:
			craft_ok = false
	_check(craft_ok, "all 8 crowns craftable via legend + core + 120 gold")

	var st2 := RunState.new()
	st2.inventory.clear()
	st2.board = [{"id": "CH_001"}, {"id": "CH_003"}]
	var opts := st2.crown_options()
	var order_ok := opts.size() == 8
	if order_ok:
		order_ok = GearRules.school_of(opts[0]) == "守誓"
		var seen := {}
		for id: String in opts:
			if seen.has(id):
				order_ok = false
			seen[id] = true
	_check(order_ok, "crown_options all 8, matching school first, unique")
	var st3 := RunState.new()
	st3.inventory.clear()
	_check(st3.crown_options() == GearRules.crowns(), "crown_options table order without lineup")
	var st4 := RunState.new()
	st4.inventory.clear()
	st4.inventory.append("EQP_026")
	st4.inventory.append("EQP_026")
	st4.board = [{"id": "CH_001"}, {"id": "CH_003"}]
	st4.inventory.append("EQP_026")  # 库存血契 3 件，但激活人族按羁绊优先
	var opts4 := st4.crown_options()
	_check(GearRules.school_of(opts4[0]) == "守誓"
		and GearRules.tier_of(str(opts4[1])) == "mythic",
		"crown_options active synergy order first")


# ---------------------------------------------------------------------------
# 失败不改状态
# ---------------------------------------------------------------------------

func _test_forge_failures() -> void:
	var st := RunState.new()
	# 种类不对
	_prep_pair(st, "EQP_001", "EQP_020", 7001)
	var sig := _state_sig(st)
	_check(st.pair_check("EQP_001", "EQP_020").contains("同档")
		and st.pair_options("EQP_001", "EQP_020").is_empty()
		and st.forge_pair("EQP_001", "EQP_020", "EQP_013") != "" and _same_sig(st, sig),
		"mixed tier pair rejected without state change")
	_prep_pair(st, "EQP_034", "EQP_074", 7002)
	var trans_reason := GearRules.pair_reason("EQP_034", "EQP_074")
	_check(trans_reason == "转职不能当材料"
		and GearRules.pair_reason("EQP_035", "EQP_041") == "王冠已经是最高档"
		and GearRules.pair_reason("EQP_030", "EQP_030") == "传说要配深渊核心做王冠"
		and GearRules.pair_reason("EQP_077", "EQP_077") == "转职原型要配 1 件基础装备"
		and GearRules.pair_reason("EQP_007", "EQP_008") == "要放 2 件同档的装备",
		"pair_reason covers all 5 Chinese reasons")

	var cases := [
		["quality", "EQP_001", "EQP_006", "EQP_020", Economy.GEAR_QUALITY_COST],
		["legend", "EQP_020", "EQP_019", "EQP_038", Economy.GEAR_LEGEND_COST],
		["transform", GearRules.PROTO_ID, "EQP_001", "EQP_034", Economy.GEAR_TRANSFORM_COST],
	]
	for c: Array in cases:
		var kind := str(c[0])
		var a := str(c[1])
		var b := str(c[2])
		var choice := str(c[3])
		var cost := int(c[4])
		# 材料不足（只放 1 件，a==b 也只放 1 件）
		_prep_pair(st, a, a, 7100 + cost)
		st.inventory.clear()
		st.inventory.append(a)
		sig = _state_sig(st)
		_check(st.pair_check(a, a) != "" and st.pair_check(a, b) != ""
			and st.pair_options(a, b).is_empty()
			and st.forge_pair(a, b, choice) != "" and _same_sig(st, sig),
			"%s: missing material fails without state change" % kind)
		# 金币不够：pair_options 仍可预览，forge_pair 不改状态
		_prep_pair(st, a, b, 7200 + cost, cost - 1)
		sig = _state_sig(st)
		_check(st.pair_check(a, b).contains("金币") and st.forge_pair(a, b, choice) != ""
			and _same_sig(st, sig),
			"%s: insufficient gold forge_pair fails without state change" % kind)
		var preview_ok := st.pair_options(a, b).size() > 0
		_check(preview_ok, "%s: pair_options previews without enough gold" % kind)
		# 选择不在候选里：不改背包/金币/缓存/随机数
		_prep_pair(st, a, b, 7300 + cost, 100)
		sig = _state_sig(st)
		var bad_choice := "EQP_999"
		_check(st.forge_pair(a, b, bad_choice) != "" and _same_sig(st, sig),
			"%s: invalid choice fails without cache/rng change" % kind)
		# 有缓存时选择错也不改缓存
		var opts_pre := st.pair_options(a, b)
		var wrong := "EQP_999"
		if opts_pre.size() > 0:
			wrong = "EQP_001" if not opts_pre.has("EQP_001") else "EQP_006"
		sig = _state_sig(st)
		_check(st.forge_pair(a, b, wrong) != "" and _same_sig(st, sig),
			"%s: invalid choice keeps existing cache" % kind)

	# 刷新失败不改状态
	_prep_pair(st, GearRules.PROTO_ID, "EQP_001", 7401)
	sig = _state_sig(st)
	_check(st.refresh_pair(GearRules.PROTO_ID, "EQP_001") != "" and not st.can_refresh_pair(
		GearRules.PROTO_ID, "EQP_001") and _same_sig(st, sig),
		"transform refresh rejected without state change")
	_prep_pair(st, "EQP_026", "EQP_027", 7402)
	sig = _state_sig(st)
	_check(not st.can_refresh_pair("EQP_026", "EQP_027")
		and st.refresh_pair("EQP_026", "EQP_027") != "" and _same_sig(st, sig),
		"pool <= 3 cannot refresh")
	_prep_pair(st, "EQP_001", "EQP_006", 7403, Economy.GEAR_REFRESH_COST - 1)
	sig = _state_sig(st)
	_check(st.can_refresh_pair("EQP_001", "EQP_006")
		and st.refresh_pair("EQP_001", "EQP_006") != "" and _same_sig(st, sig),
		"refresh insufficient gold fails without state change")

	# 王冠失败：转职、优质、没核心、金币不够、缺传说、目标不是王冠
	var crown_cases: Array = [
		["transform material", "EQP_034", "EQP_035", 1, 120, true, "EQP_034"],
		["quality material", "EQP_020", "EQP_035", 1, 120, true, "EQP_020"],
		["no core", "EQP_030", "EQP_035", 0, 120, true, "EQP_030"],
		["insufficient gold", "EQP_030", "EQP_035", 1, 119, true, "EQP_030"],
		["missing legend", "EQP_030", "EQP_035", 1, 120, false, ""],
		["bad crown target", "EQP_030", "EQP_001", 1, 120, true, "EQP_030"],
	]
	for cc: Array in crown_cases:
		_prep_pair(st, "EQP_001", "EQP_006", 7500)
		st.inventory.clear()
		if bool(cc[5]):
			st.inventory.append(str(cc[6]))
		st.gold = int(cc[4])
		st.abyss_cores = int(cc[3])
		st.forge_cache["EQP_001+EQP_006"] = ["EQP_020", "EQP_021"]
		sig = _state_sig(st)
		var res := st.forge_crown(str(cc[1]), str(cc[2]))
		var unchanged := _same_sig(st, sig)
		var label := "crown fail: %s unchanged" % str(cc[0])
		if str(cc[0]) == "transform material":
			_check(res == "转职装备不能做王冠" and unchanged, label)
		else:
			_check(res != "" and unchanged, label)


func _test_cache_cleared_after_forge() -> void:
	var st := RunState.new()
	_prep_pair(st, "EQP_001", "EQP_006", 8001, 200)
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_006")
	var opts := st.pair_options("EQP_001", "EQP_006")
	var key := "EQP_001+EQP_006"
	_check(st.forge_cache.has(key), "pair cache key sorted ids joined by +")
	var pick := opts[0]
	var msg := st.forge_pair("EQP_001", "EQP_006", pick)
	_check(msg == "" and not st.forge_cache.has(key) and st.inventory.has(pick)
		and st.gold == 200 - Economy.GEAR_QUALITY_COST,
		"forge_pair clears pair cache after success")
	st.rng.seed = 8002
	var rng_before := st.rng.state
	var opts2 := st.pair_options("EQP_006", "EQP_001")
	_check(st.forge_cache.has(key) and st.rng.state != rng_before and opts2.size() == 3,
		"same pair re-rolls after cache cleared; reverse order uses same cache key")
	var rng_cached := st.rng.state
	var opts_rev := st.pair_options("EQP_001", "EQP_006")
	_check(opts_rev == opts2 and st.rng.state == rng_cached,
		"reverse pair hits same cached candidate without rng")


# ---------------------------------------------------------------------------
# 掉落 / 精英 / Boss / 核心
# ---------------------------------------------------------------------------

func _test_drops() -> void:
	var st := _make_settle_state(1, 1, _option_battle("normal"), 910001, 0)
	st.drop_dry = 0
	var drops := 0
	var proto_drops := 0
	var misses := 0
	var max_miss := 0
	var bad_one := 0
	var bad_kind := 0
	var bad_extras := 0
	for _i in 10000:
		st.phase = RunState.Phase.PREPARE
		if not st.begin_battle():
			bad_one += 1
			break
		var inv_before := st.inventory.size()
		var r := st.settle_round(true, "battle", 0)
		var eq := str(r.get("equip_reward", ""))
		var gained := st.inventory.size() - inv_before
		if gained > 1 or (gained == 1) != (eq != ""):
			bad_one += 1
		if not (r.get("extra_equips", []) as Array).is_empty() or int(r.get("cores", -1)) != 0 \
				or int(r.get("reward_choices", -1)) != 0 or not st.pending_rewards.is_empty():
			bad_extras += 1
		if eq != "":
			drops += 1
			misses = 0
			if eq == GearRules.PROTO_ID:
				proto_drops += 1
			var tier := GearRules.tier_of(eq)
			if tier != "basic" and tier != "proto":
				bad_kind += 1
		else:
			misses += 1
			max_miss = maxi(max_miss, misses)
		if not st.advance_round():
			bad_extras += 1
			break
	_check(bad_one == 0, "10000 normal wins: at most 1 item and matches equip_reward")
	_check(bad_extras == 0, "10000 normal wins: no pending/extras/cores/choices; advance ok")
	_check(max_miss <= 3, "never 4 consecutive misses (max=%d)" % max_miss)
	_check(bad_kind == 0, "10000 normal wins stage 1: drops only basic/proto, no legend")
	var p := float(Economy.GEAR_NORMAL_DROP_PCT) / 100.0
	var q := 1.0 - p
	var theory_rate := 1.0 / (1.0 + q + q * q + q * q * q)
	var rate := float(drops) / 10000.0
	var proto_share := float(proto_drops) / float(maxi(1, drops))
	_check(absf(rate - theory_rate) <= 0.02,
		"10000 normal win drop rate %.4f vs theory %.4f (±2pt)" % [rate, theory_rate])
	_check(absf(proto_share - 0.10) <= 0.02,
		"proto share %.4f vs 0.10 (±2pt)" % proto_share)

	# 打输不判定、不改计数；保底场次必掉
	var st2 := _make_settle_state(1, 1, _option_battle("normal"), 920001, 0)
	st2.drop_dry = 2
	st2.insurance = 3
	st2.begin_battle()
	var rl := st2.settle_round(false, "battle", 0)
	_check(str(rl.get("equip_reward", "x")) == "" and st2.drop_dry == 2
		and st2.inventory.is_empty(), "loss keeps drop_dry unchanged (2) and no drop")
	st2.phase = RunState.Phase.PREPARE
	st2.begin_battle()
	var rw := st2.settle_round(true, "battle", 0)
	_check(st2.drop_dry == 0 if str(rw.get("equip_reward", "")) != "" else st2.drop_dry == 3,
		"win after 2 misses keeps counter consistent (0 on drop, 3 on miss)")
	var saw_miss := false
	for s_i in 20:
		var sts := _make_settle_state(1, 1, _option_battle("normal"), 921000 + s_i, 0)
		sts.drop_dry = 2
		sts.begin_battle()
		var rs := sts.settle_round(true, "battle", 0)
		if str(rs.get("equip_reward", "")) == "" and sts.drop_dry == 3:
			saw_miss = true
	_check(saw_miss, "win after 2 misses still uses 35% roll (not guaranteed)")
	var st3 := _make_settle_state(1, 1, _option_battle("normal"), 920002, 0)
	st3.drop_dry = Economy.GEAR_NORMAL_DROP_PITY
	st3.insurance = 3
	st3.begin_battle()
	st3.settle_round(false, "battle", 0)
	_check(st3.drop_dry == Economy.GEAR_NORMAL_DROP_PITY, "loss does not reset pity counter at 3")
	st3.phase = RunState.Phase.PREPARE
	st3.begin_battle()
	var rg := st3.settle_round(true, "battle", 0)
	_check(str(rg.get("equip_reward", "")) != "" and st3.drop_dry == 0,
		"4th win after 3 misses guaranteed drop and resets counter")


func _is_gear_then_clause(st: RunState) -> bool:
	return st.pending_rewards.size() == 2 and not st.pending_rewards[0].has("type") \
		and str(st.pending_rewards[1].get("type", "")) == "clause"


func _run_elite_trials(stage_val: int, n: int, seed_val: int) -> Dictionary:
	var st := _make_settle_state(stage_val, 4, _option_battle("elite"), seed_val)
	var proto_hits := 0
	var bad := 0
	for _i in n:
		st.phase = RunState.Phase.PREPARE
		st.inventory.clear()
		st.pending_rewards.clear()
		st.defeated = false
		st.begin_battle()
		var r := st.settle_round(true, "battle", 0)
		var extras: Array = r.get("extra_equips", [])
		if extras.has(GearRules.PROTO_ID):
			proto_hits += 1
			if st.inventory.count(GearRules.PROTO_ID) != 1:
				bad += 1
		elif not extras.is_empty() or st.inventory.has(GearRules.PROTO_ID):
			bad += 1
		if st.pending_rewards.size() != 1 or int(r.get("reward_choices", 0)) != 1:
			bad += 1
		else:
			var rw: Dictionary = st.pending_rewards[0]
			if str(rw.get("source", "")) != "elite" or str(rw.get("rarity", "")) != "优质" \
					or (rw.get("options", []) as Array).size() != 3:
				bad += 1
	return {"hits": proto_hits, "bad": bad}


func _test_elite_boss_core() -> void:
	var st := _make_settle_state(1, 4, _option_battle("elite"), 930001, 50)
	st.drop_dry = 2
	st.begin_battle()
	var r := st.settle_round(true, "battle", 0)
	var rw: Dictionary = st.pending_rewards[0] if st.pending_rewards.size() == 1 else {}
	var opts: Array = rw.get("options", [])
	var opts_ok := opts.size() == 3
	var seen := {}
	for raw: Variant in opts:
		var id := str(raw)
		if seen.has(id) or GearRules.tier_of(id) != "quality" or not GearRules.SCHOOLS.has(
				GearRules.school_of(id)):
			opts_ok = false
		seen[id] = true
	_check(int(r.get("reward_choices", 0)) == 1 and st.pending_rewards.size() == 1
		and str(rw.get("source", "")) == "elite" and str(rw.get("rarity", "")) == "优质"
		and int(rw.get("skip_gold", 0)) == Economy.GEAR_REWARD_SKIP_GOLD and opts_ok,
		"elite win stage 1: 1 quality 3-choice reward")
	_check(str(r.get("equip_reward", "x")) == "" and (r.get("extra_equips", []) as Array).is_empty()
		and int(r.get("cores", -1)) == 0 and st.inventory.is_empty() and st.drop_dry == 2,
		"elite win does not touch drop_dry and gives no direct item at stage 1")
	_check(not st.advance_round() and not st.leave_node(), "pending reward blocks advance/leave")

	var trial1 := _run_elite_trials(1, 300, 930002)
	var trial2 := _run_elite_trials(2, 2000, 930003)
	var trial3 := _run_elite_trials(3, 500, 930004)
	var rate2 := float(int(trial2["hits"])) / 2000.0
	var rate3 := float(int(trial3["hits"])) / 500.0
	_check(int(trial1["bad"]) == 0 and int(trial1["hits"]) == 0,
		"stage 1 elite never gives proto (300 wins)")
	_check(int(trial2["bad"]) == 0 and absf(rate2 - 0.30) <= 0.04,
		"stage 2 elite proto rate %.3f near 0.30" % rate2)
	_check(int(trial3["bad"]) == 0 and rate3 > 0.20,
		"stage 3 elite can give proto (%.3f)" % rate3)

	# 第 1 段 Boss：临时加下一格才给奖励
	var routes: Array = RuleData.table("routes")
	routes.append({"id": "RTE_TEST_2_01", "stage": 2, "cell": 1})
	var sb1 := _make_settle_state(1, 12, _option_boss(), 940001, 0)
	sb1.drop_dry = 1
	sb1.begin_battle()
	var rb1 := sb1.settle_round(true, "boss", 0)
	# 第 12、24 回合后还要签条款，排在装备后面
	var b1_rw: Dictionary = sb1.pending_rewards[0] if _is_gear_then_clause(sb1) else {}
	var b1_opts: Array = b1_rw.get("options", [])
	var b1_opts_ok := b1_opts.size() == 3
	for raw: Variant in b1_opts:
		if GearRules.tier_of(str(raw)) != "quality":
			b1_opts_ok = false
	_check(int(rb1.get("reward_choices", 0)) == 1 and str(b1_rw.get("source", "")) == "boss"
		and str(b1_rw.get("rarity", "")) == "优质" and b1_opts_ok and sb1.inventory == [GearRules.PROTO_ID]
		and (rb1.get("extra_equips", []) as Array) == [GearRules.PROTO_ID]
		and int(rb1.get("cores", -1)) == 0 and str(rb1.get("equip_reward", "x")) == ""
		and sb1.drop_dry == 1,
		"stage 1 boss with next cell: quality 3-choice + proto")
	routes.pop_back()

	# 第 2 段 Boss 有下一格：传说 3 选 1 + 1 核心
	routes.append({"id": "RTE_TEST_3_01", "stage": 3, "cell": 1})
	var sb2 := _make_settle_state(2, 12, _option_boss(), 940002, 0)
	sb2.begin_battle()
	var rb2 := sb2.settle_round(true, "boss", 0)
	var b2_rw: Dictionary = sb2.pending_rewards[0] if _is_gear_then_clause(sb2) else {}
	var b2_opts: Array = b2_rw.get("options", [])
	var b2_opts_ok := b2_opts.size() == 3
	var b2_seen := {}
	for raw: Variant in b2_opts:
		var id := str(raw)
		if b2_seen.has(id) or GearRules.tier_of(id) != "legend":
			b2_opts_ok = false
		b2_seen[id] = true
	_check(int(rb2.get("reward_choices", 0)) == 1 and str(b2_rw.get("source", "")) == "boss"
		and str(b2_rw.get("rarity", "")) == "传说" and b2_opts_ok and sb2.abyss_cores == 1
		and int(rb2.get("cores", 0)) == 1 and (rb2.get("extra_equips", []) as Array).is_empty()
		and sb2.inventory.is_empty() and str(rb2.get("equip_reward", "x")) == "",
		"stage 2 boss with next cell: legend 3-choice (no transform) + 1 core")

	# 第 2 段 Boss 打输记 core_owed，下次精英赢补核心并清掉
	var sl := _make_settle_state(2, 12, _option_boss(), 940003, 0, 2)
	sl.begin_battle()
	var rls := sl.settle_round(false, "boss", 0)
	_check(not bool(rls.get("win", true)) and sl.core_owed
		and sl.pending_rewards.all(func(p: Dictionary) -> bool: return str(p.get("type", "")) == "clause")
		and (rls.get("extra_equips", []) as Array).is_empty() and int(rls.get("cores", 0)) == 0
		and int(rls.get("reward_choices", 0)) == 0,
		"stage 2 boss loss with next cell and not defeated sets core_owed")
	sl.route_options.clear()
	sl.route_options.append(_option_battle("elite"))
	sl.route_pick = 0
	sl.stage = 1
	sl.cell = 4
	sl.phase = RunState.Phase.PREPARE
	sl.inventory.clear()
	sl.pending_rewards.clear()
	sl.begin_battle()
	var re := sl.settle_round(true, "battle", 0)
	_check(int(re.get("cores", 0)) == 1 and sl.abyss_cores == 1 and not sl.core_owed,
		"next elite win grants owed core and clears core_owed")
	routes.pop_back()

	# 第 2 段 Boss 打输：没下一格 / 已出局 都不记
	var sl2 := _make_settle_state(2, 12, _option_boss(), 940004, 0, 2)
	sl2.begin_battle()
	sl2.settle_round(false, "boss", 0)
	_check(not sl2.core_owed, "stage 2 boss loss without next cell does not set core_owed")
	routes.append({"id": "RTE_TEST_3_01", "stage": 3, "cell": 1})
	var sl3 := _make_settle_state(2, 12, _option_boss(), 940005, 0, 0)
	sl3.battles_lost = 3
	sl3.begin_battle()
	sl3.settle_round(false, "boss", 0)
	_check(sl3.defeated and not sl3.core_owed,
		"stage 2 boss loss when defeated does not set core_owed")
	routes.pop_back()

	# 最后一格 Boss（后面没有下一格）什么都不给
	var slast2 := _make_settle_state(2, 12, _option_boss(), 940006, 0)
	slast2.begin_battle()
	var rlast2 := slast2.settle_round(true, "boss", 0)
	_check(slast2.pending_rewards.is_empty() and (rlast2.get("extra_equips", []) as Array).is_empty()
		and int(rlast2.get("cores", 0)) == 0 and int(rlast2.get("reward_choices", 0)) == 0
		and slast2.inventory.is_empty() and slast2.abyss_cores == 0
		and str(rlast2.get("equip_reward", "x")) == "",
		"last-cell boss win grants nothing (stage 2 end)")
	var slast1 := _make_settle_state(1, 12, _option_boss(), 940007, 0)
	slast1.begin_battle()
	var rlast1 := slast1.settle_round(true, "boss", 0)
	_check(slast1.pending_rewards.is_empty() and slast1.inventory.is_empty()
		and int(rlast1.get("reward_choices", 0)) == 0 and slast1.abyss_cores == 0,
		"last-cell boss win grants nothing (current 12-turn game)")
	var sb1_loss := _make_settle_state(1, 12, _option_boss(), 940008, 0, 2)
	sb1_loss.begin_battle()
	sb1_loss.settle_round(false, "boss", 0)
	_check(not sb1_loss.core_owed, "stage 1 boss loss never sets core_owed")


# ---------------------------------------------------------------------------
# 奖励队列
# ---------------------------------------------------------------------------

func _test_rewards() -> void:
	var st := _make_settle_state(1, 4, _option_battle("elite"), 950001)
	st.board = [{"id": "CH_001"}, {"id": "CH_003"}]  # 人族 -> 守誓
	var first_ok := true
	for seed_i in 40:
		st.rng.seed = 950100 + seed_i
		st.phase = RunState.Phase.PREPARE
		st.inventory.clear()
		st.pending_rewards.clear()
		st.begin_battle()
		var rr := st.settle_round(true, "battle", 0)
		if int(rr.get("reward_choices", 0)) != 1 or st.pending_rewards.size() != 1:
			first_ok = false
			continue
		var opts: Array = st.pending_rewards[0].get("options", [])
		if opts.size() != 3:
			first_ok = false
			continue
		var seen := {}
		for raw: Variant in opts:
			var id := str(raw)
			if seen.has(id) or GearRules.tier_of(id) != "quality":
				first_ok = false
			seen[id] = true
		if GearRules.school_of(str(opts[0])) != "守誓":
			first_ok = false
	_check(first_ok, "elite reward 3 cards unique, all quality, first matches 守誓 (40 seeds)")

	var routes: Array = RuleData.table("routes")
	routes.append({"id": "RTE_TEST_3_01", "stage": 3, "cell": 1})
	var stl := _make_settle_state(2, 12, _option_boss(), 950200)
	stl.board = [{"id": "CH_001"}, {"id": "CH_003"}]
	var legend_ok := true
	for seed_i in 20:
		stl.rng.seed = 950300 + seed_i
		stl.phase = RunState.Phase.PREPARE
		stl.pending_rewards.clear()
		stl.inventory.clear()
		stl.abyss_cores = 0
		stl.defeated = false
		stl.begin_battle()
		stl.settle_round(true, "boss", 0)
		if not _is_gear_then_clause(stl):
			legend_ok = false
			continue
		var opts: Array = stl.pending_rewards[0].get("options", [])
		if opts.size() != 3:
			legend_ok = false
			continue
		var seen := {}
		for raw: Variant in opts:
			var id := str(raw)
			if seen.has(id) or GearRules.tier_of(id) != "legend":
				legend_ok = false
			seen[id] = true
		if GearRules.school_of(str(opts[0])) != "守誓":
			legend_ok = false
	_check(legend_ok, "boss legend reward 3 unique non-transform, first matches 守誓 (20 seeds)")
	routes.pop_back()

	# 靠已有优质对得上
	var st_owned := _make_settle_state(1, 4, _option_battle("elite"), 950400)
	st_owned.inventory.append("EQP_026")
	st_owned.inventory.append("EQP_026")
	var owned_first := true
	for seed_i in 20:
		st_owned.rng.seed = 950500 + seed_i
		st_owned.phase = RunState.Phase.PREPARE
		st_owned.pending_rewards.clear()
		st_owned.inventory.clear()
		st_owned.inventory.append("EQP_026")
		st_owned.inventory.append("EQP_026")
		st_owned.begin_battle()
		st_owned.settle_round(true, "battle", 0)
		if st_owned.pending_rewards.size() != 1:
			owned_first = false
			continue
		var opts3: Array = st_owned.pending_rewards[0].get("options", [])
		if opts3.size() != 3 or GearRules.school_of(str(opts3[0])) != "血契":
			owned_first = false
	_check(owned_first, "reward first card matches owned quality school (血契)")

	# 领取一次、越界不消耗、跳过得 40
	var st2 := _make_settle_state(1, 4, _option_battle("elite"), 950600)
	st2.begin_battle()
	st2.settle_round(true, "battle", 0)
	var opts2: Array = st2.pending_rewards[0].get("options", [])
	var inv_before := st2.inventory.size()
	_check(st2.claim_reward(3) == "" and st2.claim_reward(-1) == ""
		and st2.pending_rewards.size() == 1 and st2.inventory.size() == inv_before,
		"claim_reward out of range returns '' and dequeues nothing")
	var got := st2.claim_reward(1)
	_check(got == str(opts2[1]) and st2.inventory.size() == inv_before + 1
		and st2.inventory[inv_before] == got and st2.pending_rewards.is_empty()
		and st2.claim_reward(0) == "", "claim_reward takes only once and dequeues")

	var st3 := _make_settle_state(1, 4, _option_battle("elite"), 950700)
	st3.begin_battle()
	st3.settle_round(true, "battle", 0)
	var gold_before := st3.gold
	var skip_amt := st3.skip_reward()
	_check(skip_amt == Economy.GEAR_REWARD_SKIP_GOLD
		and st3.gold == gold_before + Economy.GEAR_REWARD_SKIP_GOLD
		and st3.pending_rewards.is_empty() and st3.skip_reward() == 0
		and st3.gold == gold_before + Economy.GEAR_REWARD_SKIP_GOLD,
		"skip_reward gives 40 gold once, empty gives 0")

	# 没领完不能离开/推进；领完可以
	var st4 := _make_settle_state(1, 4, _option_battle("elite"), 950800)
	st4.begin_battle()
	st4.settle_round(true, "battle", 0)
	_check(st4.phase == RunState.Phase.SETTLE and st4.pending_rewards.size() == 1,
		"elite settle creates one pending reward in SETTLE")
	_check(not st4.leave_node() and not st4.advance_round() and st4.phase == RunState.Phase.SETTLE
		and st4.cell == 4, "pending reward blocks leave_node and advance_round")
	st4.claim_reward(0)
	var left := st4.leave_node()
	_check(left and st4.phase == RunState.Phase.CHOOSE and st4.cell == 5,
		"after claiming reward leave_node advances to next cell")
	var st5 := _make_settle_state(1, 4, _option_battle("elite"), 950900)
	st5.begin_battle()
	st5.settle_round(true, "battle", 0)
	st5.claim_reward(0)
	_check(st5.advance_round() and st5.phase == RunState.Phase.PREPARE,
		"after claiming reward advance_round goes to PREPARE")


# ---------------------------------------------------------------------------
# 装备商店
# ---------------------------------------------------------------------------

func _quality_for_school(school: String) -> String:
	for id: String in GearRules.all_of("quality"):
		if GearRules.school_of(id) == school:
			return id
	return ""


func _basic_for_school(school: String) -> bool:
	for id: String in GearRules.all_of("quality"):
		if GearRules.school_of(id) == school:
			return true
	return false


func _shop_shelf_ok(shelf: Array[Dictionary], target_school: String) -> bool:
	if shelf.size() != Economy.GEAR_SHOP_SLOTS:
		return false
	var seen := {}
	var basics := GearRules.basics()
	for i in basics.size():
		var bitem: Dictionary = shelf[i]
		var bid := str(bitem.get("id", ""))
		if bid != basics[i] or int(bitem.get("cost", -1)) != Economy.GEAR_SHOP_BASIC_COST \
				or bool(bitem.get("sold", true)):
			return false
		seen[bid] = true
	var match_count := 0
	for i in range(basics.size(), 11):
		var item: Dictionary = shelf[i]
		var id := str(item.get("id", ""))
		if seen.has(id) or GearRules.tier_of(id) != "quality" \
				or int(item.get("cost", -1)) != Economy.GEAR_SHOP_QUALITY_COST \
				or bool(item.get("sold", true)):
			return false
		seen[id] = true
		if target_school != "" and GearRules.school_of(id) == target_school:
			match_count += 1
	if target_school != "":
		var qn := 0
		for qid: String in GearRules.all_of("quality"):
			if GearRules.school_of(qid) == target_school:
				qn += 1
		if match_count < mini(2, qn):
			return false
	var last: Dictionary = shelf[11]
	var lid := str(last.get("id", ""))
	if seen.has(lid) or bool(last.get("sold", true)):
		return false
	var ltier := GearRules.tier_of(lid)
	if ltier == "proto":
		return int(last.get("cost", -1)) == Economy.GEAR_SHOP_PROTO_COST
	if ltier == "quality":
		return int(last.get("cost", -1)) == Economy.GEAR_SHOP_QUALITY_COST
	return false


func _test_shop() -> void:
	var st := RunState.new()
	st.run_flow = true
	st.run_seed = 12345
	st.stage = 1
	st.cell = 5
	var bad_shelves := 0
	var tail_proto := 0
	for i in 1000:
		var target := GearRules.SCHOOLS[i % GearRules.SCHOOLS.size()]
		var qid := _quality_for_school(target)
		st.inventory.clear()
		st.inventory.append(qid)
		st.board.clear()
		st.bench.clear()
		for _b in RunState.BENCH_SLOTS:
			st.bench.append(null)
		st.route_options.clear()
		st.route_options.append(_option_shop())
		st.route_pick = -1
		st.phase = RunState.Phase.CHOOSE
		st.rng.seed = 600000 + i
		st.gold = 100
		st.exp = 0
		st.level = 1
		st.gear_shop.clear()
		st.gear_visit = {}
		if not st.choose_option(0) or not st.is_gear_shop():
			bad_shelves += 1
			continue
		if not _shop_shelf_ok(st.gear_shop, target):
			bad_shelves += 1
		if GearRules.tier_of(str(st.gear_shop[11].get("id", ""))) == "proto":
			tail_proto += 1
	_check(bad_shelves == 0,
		"1000 shelves: 6 fixed basics + 5 distinct qualities(>=2 lineup) + slot12 proto/quality")
	_check(Economy.GEAR_SHOP_PROTO_PCT == 15 and tail_proto >= 105 and tail_proto <= 195,
		"slot 12 proto ~15%% of 1000 seeds (%d)" % tail_proto)

	# 没有阵容信息：随机但不报错
	var no_info_ok := true
	for i in 100:
		st.inventory.clear()
		st.board.clear()
		st.route_options.clear()
		st.route_options.append(_option_shop())
		st.route_pick = -1
		st.phase = RunState.Phase.CHOOSE
		st.rng.seed = 650000 + i
		if not st.choose_option(0) or not _shop_shelf_ok(st.gear_shop, ""):
			no_info_ok = false
	_check(no_info_ok, "100 shelves without lineup info are valid")

	# 进店结算 / 不能开战 / 离开到下一格 / 场次不加
	var se := _make_choose_state(1, 5, _option_shop(), 660001)
	se.gold = 250
	se.exp = 0
	se.level = 1
	se.round_num = 4
	se.battle_index = 3
	se.win_streak = 2
	se.loss_streak = 0
	se.drop_dry = 2
	se.core_owed = true
	se.last_theme = "亡灵"
	var base_exp := se.exp
	var interest := se.interest_income()
	_check(se.choose_option(0) and se.is_gear_shop() and se.phase == RunState.Phase.PREPARE,
		"choose shop enters PREPARE gear shop")
	_check(se.gold == 250 + interest + Economy.GEAR_SHOP_GOLD
		and se.exp == base_exp + Economy.GEAR_SHOP_XP
		and _deep_eq(se.gear_visit, {
			"interest": interest, "gold": Economy.GEAR_SHOP_GOLD, "xp": Economy.GEAR_SHOP_XP})
		and se.battle_index == 3 and se.round_num == 4 and se.win_streak == 2
		and se.loss_streak == 0 and se.drop_dry == 2 and se.core_owed
		and se.last_theme == "亡灵",
		"shop entry: interest+50 gold+20 xp, no battle/round/streak/pity/theme change")
	_check(se.gear_shop.size() == Economy.GEAR_SHOP_SLOTS and not se.begin_battle()
		and se.phase == RunState.Phase.PREPARE and se.is_gear_shop(),
		"cannot begin battle in gear shop")
	var case_before := se.cell
	var round_before := se.round_num
	var bidx_before := se.battle_index
	var theme_before := se.last_theme
	var left := se.leave_gear_shop()
	_check(left and se.round_num == round_before + 1 and se.phase == RunState.Phase.CHOOSE
		and se.stage == 1 and se.cell == case_before + 1 and se.gear_shop.is_empty()
		and se.gear_visit.is_empty() and se.battle_index == bidx_before
		and se.last_theme == theme_before and not se.is_gear_shop(),
		"leave shop: round+1, clears shelf/visit, advances to next cell, battle_index same")
	_check(not se.is_gear_shop(), "not shop after leaving")

	# 买 / 买不起 / 重复买 / 刷新
	var sb := _make_choose_state(1, 5, _option_shop(), 670001)
	sb.choose_option(0)
	sb.gold = 500
	sb.inventory.clear()
	var item0: Dictionary = sb.gear_shop[0].duplicate(true)
	var buy0 := sb.buy_gear(0)
	_check(buy0 == "" and sb.gold == 500 - int(item0["cost"])
		and bool(sb.gear_shop[0]["sold"]) and sb.inventory == [str(item0["id"])],
		"buy_gear buys item and marks sold")
	var sig_bought := _state_sig(sb)
	_check(sb.buy_gear(0) != "" and _same_sig(sb, sig_bought),
		"buying sold item fails without state change")
	var item1: Dictionary = sb.gear_shop[1].duplicate(true)
	var keep_gold := sb.gold
	sb.gold = int(item1["cost"]) - 1
	var sig_poor := _state_sig(sb)
	_check(sb.buy_gear(1) != "" and _same_sig(sb, sig_poor),
		"buying without gold fails without state change")
	sb.gold = keep_gold
	var sig_bounds := _state_sig(sb)
	_check(sb.buy_gear(-1) != "" and sb.buy_gear(99) != "" and _same_sig(sb, sig_bounds),
		"buy_gear out of range fails unchanged")
	# 刷新：保留 1~6 格（含已售），只重抽 7~12 格
	sb.gold = 300
	sb.rng.seed = 670002
	var old_shelf := sb.gear_shop.duplicate(true)
	var refresh_msg := sb.refresh_gear_shop()
	var head_same := true
	for i in 6:
		if not _deep_eq(old_shelf[i], sb.gear_shop[i]):
			head_same = false
	var tail_changed := false
	var tail_unsold := true
	for i in range(6, 12):
		if not _deep_eq(old_shelf[i], sb.gear_shop[i]):
			tail_changed = true
		if bool(sb.gear_shop[i].get("sold", true)):
			tail_unsold = false
	var sb_fresh: Array[Dictionary] = []
	for item_c: Dictionary in sb.gear_shop:
		var ic: Dictionary = item_c.duplicate(true)
		ic["sold"] = false
		sb_fresh.append(ic)
	_check(refresh_msg == "" and sb.gold == 300 - Economy.GEAR_SHOP_REFRESH_COST
		and sb.gear_shop.size() == Economy.GEAR_SHOP_SLOTS and head_same and tail_changed
		and tail_unsold and _shop_shelf_ok(sb_fresh, ""),
		"refresh_gear_shop costs 20 gold and rerolls only slots 7-12, keeps 1-6")
	_check(bool(sb.gear_shop[0]["sold"]) and not _deep_eq(old_shelf, sb.gear_shop),
		"refresh keeps sold slot 1 and unsold tail")
	sb.gold = Economy.GEAR_SHOP_REFRESH_COST - 1
	var sig_low := _state_sig(sb)
	_check(sb.refresh_gear_shop() != "" and _same_sig(sb, sig_low),
		"refresh without 20 gold fails unchanged")

	# 旧 4 格货架（旧存档）：刷新后变成新 12 格
	var so := _make_choose_state(1, 5, _option_shop(), 670005)
	so.choose_option(0)
	so.gold = 100
	so.gear_shop.clear()
	for pair: Array in [["EQP_001", 20], ["EQP_007", 80], ["EQP_011", 80], ["EQP_012", 80]]:
		so.gear_shop.append({"id": str(pair[0]), "cost": int(pair[1]), "sold": false})
	so.gear_shop[1]["sold"] = true
	so.rng.seed = 670006
	var old4_msg := so.refresh_gear_shop()
	_check(old4_msg == "" and so.gold == 100 - Economy.GEAR_SHOP_REFRESH_COST
		and so.gear_shop.size() == Economy.GEAR_SHOP_SLOTS
		and _shop_shelf_ok(so.gear_shop, ""),
		"old 4-slot shelf refresh becomes full 12-slot shelf")

	sb.gold = 100
	_check(sb.leave_gear_shop(), "leave shop for non-shop checks")
	var sig_left := _state_sig(sb)
	_check(sb.buy_gear(0) != "" and sb.refresh_gear_shop() != ""
		and _same_sig(sb, sig_left), "shop actions fail outside shop unchanged")

	# 最后一格商店离开 -> STAGE_END
	var send := _make_choose_state(1, 12, _option_shop(), 670003)
	send.choose_option(0)
	var r_end := send.round_num
	_check(send.leave_gear_shop() and send.phase == RunState.Phase.STAGE_END
		and send.round_num == r_end + 1 and send.gear_shop.is_empty() and send.gear_visit.is_empty(),
		"leave last-cell shop -> STAGE_END, clears shelf/visit")


func _test_sell() -> void:
	var st := RunState.new()
	var price_expect := {
		"EQP_001": 10, "EQP_077": 20, "EQP_068": 40,
		"EQP_052": 120, "EQP_034": 70, "EQP_044": 180,
	}
	var prices_ok := Economy.GEAR_SELL_BASIC == 10 and Economy.GEAR_SELL_PROTO == 20 \
		and Economy.GEAR_SELL_QUALITY == 40 and Economy.GEAR_SELL_LEGEND == 120 \
		and Economy.GEAR_SELL_TRANSFORM == 70 and Economy.GEAR_SELL_CROWN == 180
	for id: String in price_expect:
		if st.gear_sell_price(id) != int(price_expect[id]):
			prices_ok = false
	_check(prices_ok and st.gear_sell_price("EQP_999") == 0,
		"sell prices: basic10/proto20/quality40/legend120/transform70/crown180")

	var ns := _make_choose_state(1, 5, _option_shop(), 680000)
	ns.inventory.clear()
	ns.inventory.append("EQP_001")
	var sig_ns := _state_sig(ns)
	_check(ns.sell_gear(0) != "" and _same_sig(ns, sig_ns),
		"sell_gear outside gear shop fails without state change")

	var s1 := _make_choose_state(1, 5, _option_shop(), 680001)
	s1.choose_option(0)
	s1.gold = 100
	s1.inventory.clear()
	s1.inventory.append("EQP_001")
	s1.inventory.append("EQP_007")
	s1.board.clear()
	s1.board.append({"id": "CH_001", "equips": ["EQP_068", "EQP_001"]})
	var bu := BattleUnit.from_row({}, 0, 0, 0)
	bu.id = "CH_003"
	bu.equips.append("EQP_034")
	for slot in RunState.BENCH_SLOTS:
		s1.bench[slot] = null
	s1.bench[0] = {"id": "CH_003", "tex_key": "priest", "name": "牧师", "cost": 2, "unit": bu}
	var entries := s1.gear_sale_entries()
	_check(entries.size() == 5
		and str(entries[0].get("where", "")) == "inventory"
		and str(entries[0].get("id", "")) == "EQP_001" and int(entries[0].get("price", 0)) == 10
		and str(entries[1].get("where", "")) == "inventory"
		and str(entries[1].get("id", "")) == "EQP_007"
		and str(entries[2].get("where", "")) == "board"
		and str(entries[2].get("id", "")) == "EQP_068"
		and str(entries[2].get("wearer", "")) == "骑士"
		and int(entries[2].get("board_index", -1)) == 0
		and str(entries[3].get("where", "")) == "board"
		and str(entries[3].get("id", "")) == "EQP_001"
		and str(entries[4].get("where", "")) == "bench"
		and str(entries[4].get("id", "")) == "EQP_034"
		and str(entries[4].get("wearer", "")) == "牧师"
		and int(entries[4].get("bench_index", -1)) == 0,
		"gear_sale_entries: inventory -> board -> bench with wearer/price/indices")

	var sig_before := _state_sig(s1)
	var gold0 := s1.gold
	var board0 := s1.board.duplicate(true)
	_check(s1.sell_gear(1) == "" and s1.gold == gold0 + 40
		and s1.inventory == ["EQP_001"] and s1.exp == int(sig_before["exp"])
		and s1.level == int(sig_before["level"])
		and _deep_eq(s1.board, board0) and _deep_eq(s1.gear_shop, sig_before["gear_shop"])
		and _deep_eq(s1.gear_visit, sig_before["gear_visit"]),
		"selling inventory quality adds 40 gold, removes one item, no other state change")
	var gold1 := s1.gold
	_check(s1.sell_gear(1) == "" and s1.gold == gold1 + 40
		and (s1.board[0]["equips"] as Array) == ["EQP_001"],
		"selling board gear removes it from board snapshot and adds 40 gold")
	var gold2 := s1.gold
	_check(s1.sell_gear(2) == "" and s1.gold == gold2 + 70
		and bu.equips.is_empty() and s1.inventory == ["EQP_001"],
		"selling bench unit gear removes it from unit and adds 70 gold")
	var sig_end := _state_sig(s1)
	_check(s1.sell_gear(-1) != "" and s1.sell_gear(99) != "" and _same_sig(s1, sig_end),
		"sell_gear out of range fails unchanged")


# ---------------------------------------------------------------------------
# 选路规则 / 数据校验
# ---------------------------------------------------------------------------

func _route_errors(routes: Array, encounters: Array) -> Array[String]:
	return RunRoute.check_data(routes, encounters, RuleData.index("characters"))


func _has_err(errs: Array[String], needle: String) -> bool:
	for e: String in errs:
		if e.contains(needle):
			return true
	return false


func _test_route_rules() -> void:
	_check(RunRoute.TYPE_SHOP == "shop" and RunRoute.TYPES_READY.has("shop")
		and not RunRoute.TYPES_PLANNED.has("shop"), "shop moved into TYPES_READY")
	_check(RunRoute.TIER_ELITE == "elite" and RunRoute.TIERS.has("elite"),
		"elite tier registered")
	_check(RunRoute.reward_gold(RunRoute.TIER_HARD) == 50
		and RunRoute.reward_gold(RunRoute.TIER_ELITE) == 0, "only hard pays 50 reward_gold")

	var routes: Array = RuleData.table("routes")
	var encounters: Array = RuleData.table("encounters")
	_check(_route_errors(routes, encounters).is_empty(), "shipped routes still valid")
	var synthetic := {
		"id": "RTE_TEST_2_02", "stage": 2, "cell": 2, "pool": "s1_a", "power": 1.2,
		"slots": [
			{"type": "battle", "tier": "normal"},
			{"type": "shop", "tier": "normal"},
			{"type": "battle", "tier": "elite", "power": 1.5},
		],
	}
	routes.append(synthetic)
	var opts := RunRoute.options(4242, 2, 2)
	var shop_opt_ok := opts.size() == 3 and str(opts[1].get("type", "")) == "shop" \
		and str(opts[1].get("tier", "")) == "normal" and str(opts[1].get("encounter", "x")) == "" \
		and float(opts[1].get("power", 0.0)) == 1.0 \
		and int(opts[1].get("reward_gold", 0)) == Economy.GEAR_SHOP_GOLD
	_check(shop_opt_ok, "shop option generated with empty encounter / power 1.0 / 50 gold")
	var power_ok := opts.size() == 3 and float(opts[2].get("power", 0.0)) == 1.5 \
		and float(opts[0].get("power", 0.0)) == 1.2 \
		and str(opts[0].get("type", "")) == "battle" and str(opts[2].get("type", "")) == "battle"
	_check(power_ok, "slot.power overrides row power; shop does not draw team")
	var shop_no_team := true
	if opts.size() == 3:
		shop_no_team = str(opts[1].get("encounter", "x")) == ""
		var themes := {}
		for o: Dictionary in opts:
			if str(o.get("type", "")) != "shop":
				themes[RunRoute.encounter(str(o.get("encounter", ""))).get("theme", "")] = true
		if themes.size() != 2 or themes.has(""):
			shop_no_team = false
	_check(shop_no_team, "shop does not occupy a team theme")
	# 去掉商店后同样的种子抽出同样的战斗对手
	var with_shop_battles: Array = []
	for o: Dictionary in opts:
		if str(o.get("type", "")) == "battle":
			with_shop_battles.append(str(o.get("encounter", "")))
	synthetic["slots"] = [
		{"type": "battle", "tier": "normal"},
		{"type": "battle", "tier": "elite", "power": 1.5},
	]
	var opts_no_shop := RunRoute.options(4242, 2, 2)
	var without_shop_battles: Array = []
	for o2: Dictionary in opts_no_shop:
		without_shop_battles.append(str(o2.get("encounter", "")))
	_check(with_shop_battles == without_shop_battles,
		"removing shop keeps the same battle encounters for same seed")

	# build_foes elite: 领队 +1 星，power 生效
	var elite_opt := {"type": "battle", "tier": "elite", "encounter": "ENC_S1_C2", "power": 1.0}
	var elite_foes := RunRoute.build_foes(elite_opt)
	_check(elite_foes.size() == 5 and elite_foes[0].star == 2
		and elite_foes.slice(1).all(func(u: BattleUnit) -> bool: return u.star == 1),
		"elite build_foes upgrades only leader like hard")
	var hard_opt := {"type": "battle", "tier": "hard", "encounter": "ENC_S1_C2", "power": 1.0}
	var normal_opt := {"type": "battle", "tier": "normal", "encounter": "ENC_S1_C2", "power": 1.0}
	var elite_foes_c = RunRoute.build_foes(elite_opt)
	var hard_foes_c = RunRoute.build_foes(hard_opt)
	var normal_foes_c = RunRoute.build_foes(normal_opt)
	_check(elite_foes_c[0].max_hp == hard_foes_c[0].max_hp
		and normal_foes_c[0].max_hp != hard_foes_c[0].max_hp,
		"elite leader stats equal hard leader stats")
	routes.pop_back()

	# check_data 新规则
	var base_routes: Array = RuleData.table("routes").duplicate(true)
	var bad_shop_early: Array = base_routes.duplicate(true)
	bad_shop_early[0]["slots"][0]["type"] = "shop"
	bad_shop_early[0]["slots"][0]["tier"] = "normal"
	_check(_has_err(_route_errors(bad_shop_early, encounters), "第 3 格起"),
		"shop before cell 3 rejected")
	var bad_two_shop: Array = base_routes.duplicate(true)
	bad_two_shop[2]["slots"][0]["type"] = "shop"
	bad_two_shop[2]["slots"][0]["tier"] = "normal"
	bad_two_shop[2]["slots"][1]["type"] = "shop"
	bad_two_shop[2]["slots"][1]["tier"] = "normal"
	_check(_has_err(_route_errors(bad_two_shop, encounters), "每格最多 1 个商店"),
		"two shops in one cell rejected")
	var bad_only_shop: Array = base_routes.duplicate(true)
	bad_only_shop[4]["slots"] = [{"type": "shop", "tier": "normal"}]
	_check(_has_err(_route_errors(bad_only_shop, encounters), "至少要 1 个战斗"),
		"shop-only cell rejected")
	var bad_three_shop_cells: Array = base_routes.duplicate(true)
	for ci: int in [2, 3, 6]:
		bad_three_shop_cells[ci]["slots"][0]["type"] = "shop"
		bad_three_shop_cells[ci]["slots"][0]["tier"] = "normal"
	_check(_has_err(_route_errors(bad_three_shop_cells, encounters), "商店最多 2 格"),
		"more than 2 shop cells per stage rejected")
	var bad_elite_pos: Array = base_routes.duplicate(true)
	bad_elite_pos[4]["slots"][0]["tier"] = "elite"
	_check(_has_err(_route_errors(bad_elite_pos, encounters), "固定精英只能在第 6 格"),
		"elite outside cell 6 rejected")
	var bad_two_elite: Array = base_routes.duplicate(true)
	bad_two_elite[5]["slots"][1]["tier"] = "normal"
	_check(_has_err(_route_errors(bad_two_elite, encounters), "必须正好是 3 个精英"),
		"cell 6 with only two elites rejected")
	_check(_route_errors(base_routes, encounters).is_empty(),
		"three fixed elites in cell 6 accepted")
	var bad_power_zero: Array = base_routes.duplicate(true)
	bad_power_zero[0]["slots"][0]["power"] = 0.0
	_check(_has_err(_route_errors(bad_power_zero, encounters), "slot.power 必须大于 0"),
		"slot.power 0 rejected")
	var bad_power_neg: Array = base_routes.duplicate(true)
	bad_power_neg[0]["slots"][0]["power"] = -1.5
	_check(_has_err(_route_errors(bad_power_neg, encounters), "slot.power 必须大于 0"),
		"slot.power negative rejected")
	var bad_power_str: Array = base_routes.duplicate(true)
	bad_power_str[0]["slots"][0]["power"] = "big"
	_check(_has_err(_route_errors(bad_power_str, encounters), "slot.power"),
		"slot.power non-number rejected")
	var ok_two_shop: Array = base_routes.duplicate(true)
	# 先去掉路线表原有的第 5/11 格商店，再在第 3、4 格放两家
	for ci_old: int in [4, 10]:
		ok_two_shop[ci_old]["slots"][2]["type"] = "battle"
		ok_two_shop[ci_old]["slots"][2]["tier"] = "normal"
	for ci2: int in [2, 3]:
		ok_two_shop[ci2]["slots"][0]["type"] = "shop"
		ok_two_shop[ci2]["slots"][0]["tier"] = "normal"
	_check(_route_errors(ok_two_shop, encounters).is_empty(),
		"two shop cells from cell 3 accepted")
	# 类别数量只和战斗选项数比：2 个战斗 + 1 个商店，只给 1 个类别才算少
	var one_row: Array = [base_routes[2].duplicate(true)]
	one_row[0]["slots"] = [
		{"type": "battle", "tier": "normal"},
		{"type": "battle", "tier": "normal"},
		{"type": "shop", "tier": "normal"},
	]
	var one_pool_enc: Array = []
	for ec: Dictionary in encounters:
		if str(ec.get("pool", "")) == str(one_row[0].get("pool", "")):
			one_pool_enc.append(ec.duplicate(true))
			break
	var errs_short := _route_errors(one_row, one_pool_enc)
	_check(_has_err(errs_short, "队伍类别不够 2 种")
		and not _has_err(errs_short, "不够 3 种"),
		"theme count compares only combat options (2 battles + 1 shop needs 2 themes)")
	# elite_pct 规则
	var pct_early: Array = base_routes.duplicate(true)
	pct_early[0]["slots"][0]["elite_pct"] = 15
	_check(_has_err(_route_errors(pct_early, encounters), "elite_pct 第 3 格起才有"),
		"elite_pct before cell 3 rejected")
	var pct_non_normal: Array = base_routes.duplicate(true)
	pct_non_normal[5]["slots"][2]["elite_pct"] = 15
	_check(_has_err(_route_errors(pct_non_normal, encounters), "只能写在普通战斗位"),
		"elite_pct on fixed elite rejected")
	var pct_shop: Array = base_routes.duplicate(true)
	pct_shop[4]["slots"][2]["elite_pct"] = 15
	_check(_has_err(_route_errors(pct_shop, encounters), "只能写在普通战斗位"),
		"elite_pct on shop rejected")
	var pct_range_low: Array = base_routes.duplicate(true)
	pct_range_low[2]["slots"][0]["elite_pct"] = -1
	_check(_has_err(_route_errors(pct_range_low, encounters), "应在 0~100"),
		"elite_pct negative rejected")
	var pct_range_high: Array = base_routes.duplicate(true)
	pct_range_high[2]["slots"][0]["elite_pct"] = 101
	_check(_has_err(_route_errors(pct_range_high, encounters), "应在 0~100"),
		"elite_pct >100 rejected")
	var pct_str: Array = base_routes.duplicate(true)
	pct_str[2]["slots"][0]["elite_pct"] = "15"
	_check(_has_err(_route_errors(pct_str, encounters), "elite_pct 应为数值"),
		"elite_pct non-number rejected")
	var pct_two: Array = base_routes.duplicate(true)
	pct_two[2]["slots"][0]["elite_pct"] = 15
	_check(_has_err(_route_errors(pct_two, encounters), "每格最多 1 个精英"),
		"two potential elites in one cell rejected")
	var pct_with_fixed: Array = base_routes.duplicate(true)
	pct_with_fixed[5]["slots"][0] = {"type": "battle", "tier": "normal", "elite_pct": 15}
	_check(_has_err(_route_errors(pct_with_fixed, encounters), "必须正好是 3 个精英"),
		"elite_pct in fixed-elite cell rejected")
	var pct_ok: Array = base_routes.duplicate(true)
	pct_ok[2]["slots"][2].erase("elite_pct")
	pct_ok[2]["slots"][0]["elite_pct"] = 15
	_check(_route_errors(pct_ok, encounters).is_empty(),
		"elite_pct on normal battle from cell 3 accepted")


func _test_random_elite() -> void:
	var seeds := 2000
	var counts := {}
	for c in range(1, 13):
		counts[c] = 0
	var multi_bad := 0
	var total_elites := 0
	for s in range(1, seeds + 1):
		for c in range(1, 13):
			var opts := RunRoute.options(s, 1, c)
			var n := 0
			for o: Dictionary in opts:
				if str(o.get("tier", "")) == RunRoute.TIER_ELITE:
					n += 1
			if n > (3 if c == 6 else 1):
				multi_bad += 1
			counts[c] = int(counts[c]) + n
			total_elites += n
	var rates_ok := true
	var rate_text := ""
	for c2: int in [3, 4, 5, 7, 8, 9, 10]:
		var rate := float(counts[c2]) / float(seeds)
		rate_text += "%d:%.3f " % [c2, rate]
		if absf(rate - 0.25) > 0.035:
			rates_ok = false
	_check(rates_ok, "2000 seeds random elite rate 25%% ±3.5pt (%s)" % rate_text)
	_check(int(counts[1]) == 0 and int(counts[2]) == 0 and int(counts[11]) == 0
		and int(counts[12]) == 0, "cells 1/2/11/12 never have elite")
	_check(int(counts[6]) == seeds * 3 and multi_bad == 0,
		"cell 6 always exactly 3 elites; other cells max 1")
	var avg := float(total_elites - int(counts[6]) * 2 / 3) / float(seeds)
	_check(avg >= 2.6 and avg <= 2.9,
		"average elites per stage %.3f in 2.6~2.9" % avg)

	var baseline := {}
	for s2 in range(1, 101):
		for c3 in range(1, 12):
			baseline["%d_%d" % [s2, c3]] = RunRoute.options(s2, 1, c3)
	var routes_tbl: Array = RuleData.table("routes")
	var saved_pct: Array = []
	for row: Dictionary in routes_tbl:
		for slot: Dictionary in row.get("slots", []):
			if slot.has("elite_pct"):
				saved_pct.append([slot, slot["elite_pct"]])
				slot["elite_pct"] = 0
	var same_teams := true
	for s3 in range(1, 101):
		for c4 in range(1, 12):
			var opts_new := RunRoute.options(s3, 1, c4)
			var opts_old: Array = baseline["%d_%d" % [s3, c4]]
			if opts_new.size() != opts_old.size():
				same_teams = false
				continue
			for i in opts_new.size():
				if str(opts_new[i].get("encounter", "")) != str(opts_old[i].get("encounter", "")) \
						or float(opts_new[i].get("power", 0.0)) != float(opts_old[i].get("power", 0.0)):
					same_teams = false
	for pair: Array in saved_pct:
		(pair[0] as Dictionary)["elite_pct"] = pair[1]
	_check(same_teams, "elite_pct=0 keeps every team/power identical for same seed")

	var elite_opt := {}
	for s4 in range(1, 1000):
		for o2: Dictionary in RunRoute.options(s4, 1, 4):
			if str(o2.get("tier", "")) == RunRoute.TIER_ELITE:
				elite_opt = o2.duplicate(true)
				break
		if not elite_opt.is_empty():
			break
	_check(not elite_opt.is_empty() and int(elite_opt.get("reward_gold", -1)) == 0,
		"random non-cell6 elite option has reward_gold 0 (cell 4)")
	var st := _make_settle_state(1, 4, elite_opt, 66001, 100)
	st.drop_dry = 2
	st.begin_battle()
	var r := st.settle_round(true, "battle", int(elite_opt.get("reward_gold", 0)))
	var rw: Dictionary = st.pending_rewards[0] if st.pending_rewards.size() == 1 else {}
	var rw_opts: Array = rw.get("options", [])
	var rw_ok := rw_opts.size() == 3
	for raw: Variant in rw_opts:
		if GearRules.tier_of(str(raw)) != "quality":
			rw_ok = false
	_check(int(r.get("reward_gold", -1)) == 0 and str(rw.get("source", "")) == "elite"
		and str(rw.get("rarity", "")) == "优质" and rw_ok and int(r.get("reward_choices", 0)) == 1
		and st.gold == 210 and st.drop_dry == 2,
		"random elite win: quality 3-choice, no +50 gold, drop_dry untouched")

	# 旧存档里的 hard 选项仍能打并拿 +50 金
	var hard_opt := {
		"type": "battle", "tier": "hard", "encounter": "ENC_S1_A1",
		"power": 1.0, "reward_gold": 50,
	}
	var sth := _make_settle_state(1, 9, hard_opt, 66002, 0)
	sth.begin_battle()
	var rh := sth.settle_round(true, "battle", 50)
	_check(int(rh.get("reward_gold", 0)) == 50 and int(rh.get("gold_after", 0)) == 150
		and sth.gold == 150, "legacy hard option still pays +50 gold")
	_check(RunRoute.reward_gold(RunRoute.TIER_HARD) == 50
		and RunRoute.build_foes(hard_opt)[0].star == 2,
		"TIER_HARD leader star and reward_gold kept")


# ---------------------------------------------------------------------------
# 存档
# ---------------------------------------------------------------------------

func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _raw_json(d: Dictionary) -> String:
	return JSON.stringify(d, "\t", false, true)


func _expect_broken(data: Dictionary, label: String) -> void:
	RunSave.clear(SAVE_PATH)
	_write_raw(SAVE_PATH, _raw_json(data))
	var res := RunSave.read(SAVE_PATH)
	_check(int(res.get("status", -1)) == RunSave.Status.BROKEN
		and (res.get("data", {}) as Dictionary).is_empty(), label)


func _test_save() -> void:
	RunSave.clear(SAVE_PATH)
	_check(not RunSave.REQUIRED_KEYS.has("pending_rewards")
		and not RunSave.REQUIRED_KEYS.has("drop_dry")
		and not RunSave.REQUIRED_KEYS.has("core_owed")
		and not RunSave.REQUIRED_KEYS.has("gear_shop")
		and not RunSave.REQUIRED_KEYS.has("gear_visit"),
		"new fields are not in REQUIRED_KEYS")
	_check(RunSave.VERSION == 2, "RunSave.VERSION unchanged (2)")

	var st := RunState.new()
	st.run_flow = true
	st.run_seed = 777
	st.stage = 1
	st.cell = 5
	st.battle_index = 2
	st.rng.seed = 555
	st.route_options.clear()
	st.route_options.append(_option_shop())
	st.route_pick = 0
	st.phase = RunState.Phase.PREPARE
	st.gold = 333
	st.inventory.clear()
	st.inventory.append("EQP_001")
	st.inventory.append("EQP_006")
	st.forge_cache["EQP_001+EQP_006"] = ["EQP_020", "EQP_021", "EQP_025"]
	st.pending_rewards.append({
		"source": "elite",
		"rarity": "优质",
		"options": ["EQP_020", "EQP_021", "EQP_025"],
		"skip_gold": Economy.GEAR_REWARD_SKIP_GOLD,
	})
	st.pending_rewards.append({
		"source": "boss",
		"rarity": "传说",
		"options": ["EQP_030", "EQP_033", "EQP_038"],
		"skip_gold": Economy.GEAR_REWARD_SKIP_GOLD,
	})
	st.drop_dry = 2
	st.core_owed = true
	st.gear_shop.append({"id": "EQP_001", "cost": 20, "sold": true})
	st.gear_shop.append({"id": "EQP_007", "cost": 80, "sold": false})
	st.gear_visit = {"interest": 10, "gold": 50, "xp": 20}

	_check(RunSave.write(st, SAVE_PATH), "save rich gear state writes")
	var res := RunSave.read(SAVE_PATH)
	_check(int(res.get("status", -1)) == RunSave.Status.OK, "save rich gear state readable")
	var loaded := RunState.new()
	var load_ok := loaded.from_dict(res.get("data", {}) as Dictionary)
	_check(load_ok and _deep_eq(st.to_dict(), loaded.to_dict()),
		"save roundtrip identical (pending/shelf/drop_dry/core/cache)")

	# 之后继续操作的随机结果相同
	st.inventory.append("EQP_002")
	st.inventory.append("EQP_006")
	loaded.inventory.append("EQP_002")
	loaded.inventory.append("EQP_006")
	var r1 := st.pair_options("EQP_002", "EQP_006")
	var r2 := loaded.pair_options("EQP_002", "EQP_006")
	_check(r1 == r2 and _deep_eq(st.rng.state, loaded.rng.state),
		"after load: pair_options same result and rng state")
	var rf1 := st.refresh_gear_shop()
	var rf2 := loaded.refresh_gear_shop()
	_check(rf1 == "" and rf2 == "" and _deep_eq(st.gear_shop, loaded.gear_shop)
		and _deep_eq(st.rng.state, loaded.rng.state) and st.gold == loaded.gold,
		"after load: refresh_gear_shop same shelf/rng/gold")

	# 删掉全部新字段的旧存档能读，用默认值
	var old_dict: Dictionary = st.to_dict().duplicate(true)
	for k: String in ["pending_rewards", "drop_dry", "core_owed", "gear_shop", "gear_visit"]:
		old_dict.erase(k)
	RunSave.clear(SAVE_PATH)
	_write_raw(SAVE_PATH, _raw_json(old_dict))
	var old_res := RunSave.read(SAVE_PATH)
	var old_loaded := RunState.new()
	var old_ok := int(old_res.get("status", -1)) == RunSave.Status.OK \
		and old_loaded.from_dict(old_res.get("data", {}) as Dictionary)
	_check(old_ok and old_loaded.pending_rewards.is_empty() and old_loaded.drop_dry == 0
		and not old_loaded.core_owed and old_loaded.gear_shop.is_empty()
		and old_loaded.gear_visit.is_empty(),
		"old save without new fields loads with defaults")

	# 坏档：新字段类型不对 / 奖励或货架 id 不存在
	var base: Dictionary = st.to_dict().duplicate(true)
	var d1: Dictionary = base.duplicate(true)
	(d1["pending_rewards"] as Array)[0]["options"][0] = "EQP_999"
	_expect_broken(d1, "bad save: reward option id not in equipment")
	var d2: Dictionary = base.duplicate(true)
	(d2["gear_shop"] as Array)[0]["id"] = "EQP_999"
	_expect_broken(d2, "bad save: gear shop id not in equipment")
	var bad_type_cases: Array = [
		["pending_rewards string", func(d: Dictionary) -> void: d["pending_rewards"] = "x"],
		["pending_rewards options bad id", func(d: Dictionary) -> void:
			(d["pending_rewards"] as Array)[0]["options"] = ["EQP_999"]],
		["drop_dry string", func(d: Dictionary) -> void: d["drop_dry"] = "2"],
		["drop_dry negative", func(d: Dictionary) -> void: d["drop_dry"] = -1],
		["core_owed string", func(d: Dictionary) -> void: d["core_owed"] = "true"],
		["gear_shop dict", func(d: Dictionary) -> void: d["gear_shop"] = {}],
		["gear_shop cost string", func(d: Dictionary) -> void:
			(d["gear_shop"] as Array)[0]["cost"] = "20"],
		["gear_shop sold string", func(d: Dictionary) -> void:
			(d["gear_shop"] as Array)[0]["sold"] = "no"],
		["gear_visit array", func(d: Dictionary) -> void: d["gear_visit"] = []],
		["gear_visit interest string", func(d: Dictionary) -> void:
			d["gear_visit"] = {"interest": "x", "gold": 50, "xp": 20}],
	]
	for bt: Array in bad_type_cases:
		var db: Dictionary = base.duplicate(true)
		(bt[1] as Callable).call(db)
		_expect_broken(db, "bad save: %s" % str(bt[0]))

	# 选项是 shop 时允许 encounter 为空；BATTLE/SETTLE 且当前是 shop 算坏档
	var battle_shop: Dictionary = base.duplicate(true)
	battle_shop["phase"] = int(RunState.Phase.BATTLE)
	_expect_broken(battle_shop, "bad save: BATTLE with shop option")
	var settle_shop: Dictionary = base.duplicate(true)
	settle_shop["phase"] = int(RunState.Phase.SETTLE)
	_expect_broken(settle_shop, "bad save: SETTLE with shop option")
	# 同字段 phase PREPARE + shop option 合法（已在上面 save rich state 校验）
	RunSave.clear(SAVE_PATH)


# ---------------------------------------------------------------------------
# run_flow 关：照旧固定 1 件基础，绝不出原型 / 不碰保底
# ---------------------------------------------------------------------------

func _test_legacy_flow_off() -> void:
	var st := RunState.new()
	st.run_flow = false
	st.inventory.clear()
	st.gold = 0
	st.drop_dry = 2
	st.rng.seed = 990001
	var basics := GearRules.basics()
	var ok := true
	for _i in 200:
		st.phase = RunState.Phase.PREPARE
		if not st.begin_battle():
			ok = false
			break
		var inv_before := st.inventory.size()
		var r := st.settle_round(true, "battle", 0)
		var eq := str(r.get("equip_reward", ""))
		if eq == GearRules.PROTO_ID or not basics.has(eq) or st.inventory.size() != inv_before + 1 \
				or st.inventory[inv_before] != eq or not st.pending_rewards.is_empty() \
				or not (r.get("extra_equips", []) as Array).is_empty() \
				or int(r.get("cores", -1)) != 0 or int(r.get("reward_choices", -1)) != 0:
			ok = false
			break
	_check(ok and st.drop_dry == 2, "run_flow off: win always 1 basic, never proto, no pity change")
