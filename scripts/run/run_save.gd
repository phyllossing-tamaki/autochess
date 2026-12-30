# -*- coding: utf-8 -*-
## 正式流程存档：写入（临时文件 → 备份轮换）、读取（主/临时/备份依次校验）、清理与摘要。
## 只处理 run_flow 的 RunState 字典；真正的 user://run_save.json 由游戏使用，测试必须换路径。
class_name RunSave
extends RefCounted

const DEFAULT_PATH := "user://run_save.json"
const VERSION := 2

enum Status { NONE, OK, BROKEN, OLD }

const VALID_PHASES: Array[int] = [
	RunState.Phase.CHOOSE, RunState.Phase.PREPARE, RunState.Phase.BATTLE,
	RunState.Phase.SETTLE, RunState.Phase.GAME_OVER,
]
const INT_KEYS: Array[String] = [
	"phase", "gold", "level", "exp", "insurance", "round_num", "win_streak", "loss_streak",
	"shop_roll", "abyss_cores", "hunt_points", "hunt_reward_tier", "stage", "cell",
	"battle_index", "route_pick", "battles_lost",
]
const BOOL_KEYS: Array[String] = ["defeated", "shop_locked", "hunt_ledger_signed", "run_flow"]
const STRING_KEYS: Array[String] = ["run_seed", "last_theme", "rng_state"]
const ARRAY_KEYS: Array[String] = ["bench", "board", "shop", "inventory", "relics", "route_options"]
const DICT_KEYS: Array[String] = ["card_pool", "last_settle", "forge_cache", "damage_by_id"]
const REQUIRED_KEYS: Array[String] = [
	"version", "phase", "gold", "level", "exp", "insurance", "defeated", "round_num",
	"win_streak", "loss_streak", "bench", "board", "shop", "shop_locked", "shop_roll",
	"card_pool", "last_settle", "inventory", "relics", "abyss_cores", "forge_cache",
	"hunt_ledger_signed", "hunt_points", "hunt_reward_tier", "run_flow", "run_seed",
	"stage", "cell", "battle_index", "route_options", "route_pick", "last_theme",
	"battles_lost", "damage_by_id", "rng_state",
]


static func to_json(run: RunState) -> String:
	return JSON.stringify(run.to_dict(), "\t", false, true)


## 安全写入：先写 .tmp，再轮换旧档为 .bak，最后替换主文件；任何一步失败返回 false。
static func write(run: RunState, path: String) -> bool:
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var gp := ProjectSettings.globalize_path(path)
	var gtmp := ProjectSettings.globalize_path(tmp)
	var gbak := ProjectSettings.globalize_path(bak)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var stored := f.store_string(to_json(run))
	var err := f.get_error()
	f.close()
	if not stored or err != OK:
		DirAccess.remove_absolute(gtmp)
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(gbak)
		if DirAccess.rename_absolute(gp, gbak) != OK:
			return false
	if DirAccess.rename_absolute(gtmp, gp) != OK:
		return false
	return true


## 依次尝试主文件、.tmp、.bak；返回 {status, data}。
static func read(path: String) -> Dictionary:
	var files: Array[String] = [path, path + ".tmp", path + ".bak"]
	var any_file := false
	var saw_old := false
	for p: String in files:
		if not FileAccess.file_exists(p):
			continue
		any_file = true
		var text := FileAccess.get_file_as_string(p)
		var j := JSON.new()
		if j.parse(text) != OK:
			continue
		if not (j.data is Dictionary):
			continue
		var raw: Dictionary = j.data
		if not raw.has("version"):
			continue
		var ver: Variant = raw["version"]
		if not _is_num(ver):
			continue
		if int(ver) != VERSION:
			saw_old = true
			continue
		var data: Dictionary = _to_ints(raw) as Dictionary
		if _valid(data):
			return {"status": Status.OK, "data": data}
	if not any_file:
		return {"status": Status.NONE, "data": {}}
	if saw_old:
		return {"status": Status.OLD, "data": {}}
	return {"status": Status.BROKEN, "data": {}}


## 删除备份、临时文件，最后删主文件（避免删到一半从备份复活）。
static func clear(path: String) -> void:
	var gp := ProjectSettings.globalize_path(path)
	DirAccess.remove_absolute(gp + ".bak")
	DirAccess.remove_absolute(gp + ".tmp")
	DirAccess.remove_absolute(gp)


static func summary(data: Dictionary) -> String:
	var total := RunRoute.cell_count(int(data.get("stage", 1)))
	if total <= 0:
		total = int(data.get("cell", 1))
	return "第 %d/%d 回合 · 保险 %d · %d 金" % [
		int(data.get("cell", 1)), total, int(data.get("insurance", 0)), int(data.get("gold", 0))]


## 递归把整数值的浮点转成 int（JSON 读回来的数字全是浮点）。
static func _to_ints(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f := float(v)
			if is_finite(f) and f == floorf(f) and f >= -9.223372036854776e18 and f < 9.223372036854776e18:
				return int(f)
			return f
		TYPE_ARRAY:
			var out: Array = []
			for item: Variant in (v as Array):
				out.append(_to_ints(item))
			return out
		TYPE_DICTIONARY:
			var out_d: Dictionary = {}
			var src: Dictionary = v
			for k: Variant in src:
				out_d[k] = _to_ints(src[k])
			return out_d
	return v


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _is_int_val(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	if typeof(v) == TYPE_FLOAT:
		var f := float(v)
		return is_finite(f) and f == floorf(f)
	return false


static func _valid(data: Dictionary) -> bool:
	for k: String in REQUIRED_KEYS:
		if not data.has(k):
			return false
	if not _is_int_val(data.get("version")) or int(data.get("version")) != VERSION:
		return false
	if typeof(data.get("run_flow")) != TYPE_BOOL or not bool(data.get("run_flow")):
		return false
	for k: String in INT_KEYS:
		if not _is_int_val(data.get(k)):
			return false
	if not VALID_PHASES.has(int(data.get("phase"))):
		return false
	for k: String in BOOL_KEYS:
		if typeof(data.get(k)) != TYPE_BOOL:
			return false
	for k: String in STRING_KEYS:
		if typeof(data.get(k)) != TYPE_STRING:
			return false
	if not str(data.get("run_seed", "")).strip_edges().is_valid_int():
		return false
	if not str(data.get("rng_state", "")).strip_edges().is_valid_int():
		return false
	for k: String in ARRAY_KEYS:
		if typeof(data.get(k)) != TYPE_ARRAY:
			return false
	for k: String in DICT_KEYS:
		if typeof(data.get(k)) != TYPE_DICTIONARY:
			return false

	var card_pool: Dictionary = data["card_pool"]
	for k: Variant in card_pool:
		if not _is_int_val(card_pool[k]):
			return false
	var damage: Dictionary = data["damage_by_id"]
	for k: Variant in damage:
		if not _is_int_val(damage[k]):
			return false
	var forge_cache: Dictionary = data["forge_cache"]
	for k: Variant in forge_cache:
		if not _string_array_ok(forge_cache[k]):
			return false
	for k: String in ["inventory", "relics"]:
		if not _string_array_ok(data.get(k)):
			return false

	# 选项 / 对手 / 玩家角色表校验
	var opts: Array = data["route_options"]
	if opts.is_empty():
		return false
	var chars: Dictionary = RuleData.index("characters")
	var encounters: Dictionary = RuleData.index("encounters")
	for raw_opt: Variant in opts:
		if typeof(raw_opt) != TYPE_DICTIONARY:
			return false
		var opt: Dictionary = raw_opt
		if typeof(opt.get("type")) != TYPE_STRING or typeof(opt.get("tier")) != TYPE_STRING:
			return false
		var opt_type := str(opt["type"])
		var enc_id: Variant = opt.get("encounter")
		if typeof(enc_id) != TYPE_STRING:
			return false
		if RunRoute.TYPES_QUIET.has(opt_type):
			if str(enc_id) != "" and not encounters.has(enc_id):
				return false
			if opt_type == RunRoute.TYPE_EVENT:
				var event_id: Variant = opt.get("event")
				if typeof(event_id) != TYPE_STRING or RunEvents.choices(event_id).is_empty():
					return false
		elif not encounters.has(enc_id):
			return false
		if not _is_num(opt.get("power")) or not _is_int_val(opt.get("reward_gold")):
			return false
	var phase := int(data["phase"])
	if phase != RunState.Phase.CHOOSE:
		var pick := int(data["route_pick"])
		if pick < 0 or pick >= opts.size():
			return false
		if phase == RunState.Phase.BATTLE or phase == RunState.Phase.SETTLE:
			var picked: Dictionary = opts[pick]
			if RunRoute.TYPES_QUIET.has(str(picked.get("type", ""))):
				return false
	if RunRoute.cell_row(int(data["stage"]), int(data["cell"])).is_empty():
		return false
	# 地图和 Boss：旧存档可缺，还没有地图的段是空串；写了就必须是这一段的图、这张图的 Boss。
	for k: String in ["map_id", "boss_id"]:
		if data.has(k) and typeof(data[k]) != TYPE_STRING:
			return false
	var map_id := str(data.get("map_id", RunMaps.default_map(int(data["stage"]))))
	if map_id != "" and int(RunMaps.row(map_id).get("stage", 0)) != int(data["stage"]):
		return false
	var boss_id := str(data.get("boss_id", ""))
	if boss_id != "" and not (RunMaps.row(map_id).get("bosses", []) as Array).has(boss_id):
		return false
	if data.has("map_seen") and typeof(data["map_seen"]) != TYPE_BOOL:
		return false

	# 装备获取新字段：旧存档可缺；存在时才检查类型，奖励/货架 id 必须在装备表里。
	var equipment_index: Dictionary = RuleData.index("equipment")
	if data.has("pending_rewards"):
		var raw_rewards: Variant = data["pending_rewards"]
		if typeof(raw_rewards) != TYPE_ARRAY:
			return false
		for raw_reward: Variant in (raw_rewards as Array):
			if typeof(raw_reward) != TYPE_DICTIONARY:
				return false
			var rw: Dictionary = raw_reward
			if typeof(rw.get("source")) != TYPE_STRING or typeof(rw.get("rarity")) != TYPE_STRING:
				return false
			if not _is_int_val(rw.get("skip_gold")):
				return false
			if rw.has("type") and typeof(rw["type"]) != TYPE_STRING:
				return false
			var id_index := equipment_index
			match RunState.reward_type(rw):
				RunState.REWARD_EQUIP:
					pass
				RunState.REWARD_RELIC:
					id_index = RuleData.index("relics")
				RunState.REWARD_CLAUSE:
					id_index = RuleData.index("clauses")
				_:
					return false
			var raw_options: Variant = rw.get("options")
			if typeof(raw_options) != TYPE_ARRAY:
				return false
			for raw_id: Variant in (raw_options as Array):
				if typeof(raw_id) != TYPE_STRING or not id_index.has(raw_id):
					return false
			# 条款和事件给的装备不能跳过，没有选项就会卡住。
			if RunState.must_pick(rw) and (raw_options as Array).is_empty():
				return false
	if data.has("clauses") and not _string_array_ok(data["clauses"]):
		return false
	if data.has("drop_dry"):
		if not _is_int_val(data["drop_dry"]) or int(data["drop_dry"]) < 0:
			return false
	if data.has("core_owed"):
		if typeof(data["core_owed"]) != TYPE_BOOL:
			return false
	if data.has("gear_shop"):
		var raw_shop: Variant = data["gear_shop"]
		if typeof(raw_shop) != TYPE_ARRAY:
			return false
		for raw_item: Variant in (raw_shop as Array):
			if typeof(raw_item) != TYPE_DICTIONARY:
				return false
			var it: Dictionary = raw_item
			var gid: Variant = it.get("id")
			if typeof(gid) != TYPE_STRING or not equipment_index.has(gid):
				return false
			if not _is_int_val(it.get("cost")):
				return false
			if typeof(it.get("sold")) != TYPE_BOOL:
				return false
	if data.has("gear_visit"):
		var raw_visit: Variant = data["gear_visit"]
		if typeof(raw_visit) != TYPE_DICTIONARY:
			return false
		var gv: Dictionary = raw_visit
		for k: String in ["interest", "gold", "xp"]:
			if gv.has(k) and not _is_int_val(gv[k]):
				return false

	if data.has("visit_done") and typeof(data["visit_done"]) != TYPE_BOOL:
		return false
	if data.has("events_seen") and not _string_array_ok(data["events_seen"]):
		return false
	if data.has("next_fight") and not RunEvents.next_fight_ok(data["next_fight"]):
		return false
	if data.has("event_rolls"):
		if typeof(data["event_rolls"]) != TYPE_DICTIONARY:
			return false
		for ids: Variant in (data["event_rolls"] as Dictionary).values():
			if not _string_array_ok(ids) or not (ids as Array).all(func(id: String) -> bool: return equipment_index.has(id)):
				return false
	if data.has("insurance_repairs"):
		if not _is_int_val(data["insurance_repairs"]) or int(data["insurance_repairs"]) < 0:
			return false
	if data.has("paid_claims"):
		if typeof(data["paid_claims"]) != TYPE_ARRAY:
			return false
		for tier: Variant in (data["paid_claims"] as Array):
			if not _is_int_val(tier):
				return false

	var board: Array = data["board"]
	for raw_snap: Variant in board:
		if typeof(raw_snap) != TYPE_DICTIONARY:
			return false
		if not _valid_snapshot(raw_snap as Dictionary, chars):
			return false
	var bench: Array = data["bench"]
	for raw_entry: Variant in bench:
		if raw_entry == null:
			continue
		if typeof(raw_entry) != TYPE_DICTIONARY:
			return false
		if not _valid_bench_entry(raw_entry as Dictionary, chars):
			return false
	var shop: Array = data["shop"]
	for raw_card: Variant in shop:
		if typeof(raw_card) != TYPE_DICTIONARY:
			return false
		var card: Dictionary = raw_card
		var cid: Variant = card.get("id")
		if typeof(cid) != TYPE_STRING or not chars.has(cid):
			return false
		if card.has("sold") and typeof(card.get("sold")) != TYPE_BOOL:
			return false
		if card.has("cost") and not _is_num(card.get("cost")):
			return false
		if card.has("stats") and typeof(card.get("stats")) != TYPE_DICTIONARY:
			return false
	return true


static func _string_array_ok(raw: Variant) -> bool:
	if typeof(raw) != TYPE_ARRAY:
		return false
	for v: Variant in (raw as Array):
		if typeof(v) != TYPE_STRING:
			return false
	return true


static func _valid_snapshot(snap: Dictionary, chars: Dictionary) -> bool:
	var sid: Variant = snap.get("id")
	if typeof(sid) != TYPE_STRING or not chars.has(sid):
		return false
	for k: String in ["x", "y", "star"]:
		if not snap.has(k) or not _is_int_val(snap.get(k)):
			return false
	if snap.has("tex") and typeof(snap.get("tex")) != TYPE_STRING:
		return false
	if snap.has("perm_hp") and not _is_int_val(snap.get("perm_hp")):
		return false
	if snap.has("perm_hp_relic") and not _is_int_val(snap.get("perm_hp_relic")):
		return false
	if snap.has("next_hp_cut") and (not _is_int_val(snap["next_hp_cut"]) or int(snap["next_hp_cut"]) < 0):
		return false
	if snap.has("next_silence") and typeof(snap["next_silence"]) != TYPE_BOOL:
		return false
	if snap.has("equips") and not _string_array_ok(snap.get("equips")):
		return false
	if snap.has("stats"):
		if typeof(snap.get("stats")) != TYPE_DICTIONARY:
			return false
		var st: Dictionary = snap["stats"]
		for k: String in ["hp", "atk", "def", "atk_speed", "range", "mana", "footprint"]:
			if st.has(k) and not _is_num(st.get(k)):
				return false
		if st.has("skill_id") and typeof(st.get("skill_id")) != TYPE_STRING:
			return false
	return true


static func _valid_bench_entry(entry: Dictionary, chars: Dictionary) -> bool:
	var eid: Variant = entry.get("id")
	if typeof(eid) != TYPE_STRING or not chars.has(eid):
		return false
	for k: String in ["tex_key", "name"]:
		if entry.has(k) and typeof(entry.get(k)) != TYPE_STRING:
			return false
	if entry.has("cost") and not _is_num(entry.get("cost")):
		return false
	if entry.has("unit") and entry.get("unit") != null:
		if typeof(entry.get("unit")) != TYPE_DICTIONARY:
			return false
		var u: Dictionary = entry["unit"]
		if u.has("id") and typeof(u.get("id")) != TYPE_STRING:
			return false
		if u.has("equips") and not _string_array_ok(u.get("equips")):
			return false
		for k: String in ["side", "star", "max_hp", "hp", "shield", "atk", "defense",
				"attack_range", "move_ticks", "max_mana", "mana", "cast_time", "cast_cd",
				"stacked_hp", "perm_hp", "perm_hp_relic", "next_hp_cut", "start_max_hp", "start_atk",
				"revives_left", "damage_dealt", "damage_taken", "x", "y", "state",
				"move_cd", "footprint", "attack_seq", "move_seq", "cast_seq"]:
			if u.has(k) and not _is_num(u.get(k)):
				return false
		for k: String in ["amp_mult", "atk_speed", "mana_regen", "mana_regen_acc",
				"skill_amp", "crit_chance", "lifesteal", "atk_cd"]:
			if u.has(k) and not _is_num(u.get(k)):
				return false
		for k: String in ["summoned", "is_token", "next_silence"]:
			if u.has(k) and typeof(u.get(k)) != TYPE_BOOL:
				return false
		for k: String in ["job", "skill_id"]:
			if u.has(k) and typeof(u.get(k)) != TYPE_STRING:
				return false
	return true
