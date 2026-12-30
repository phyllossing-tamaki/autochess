# -*- coding: utf-8 -*-
## 阶段 1 第 4 步验收：音效（Sfx / BattleSfx）、主菜单声音开关、正式流程商店隐藏两名角色。
## godot --headless --path . --quit-after 100000 -s res://scripts/dev/test_sfx.gd
extends SceneTree

const BATTLE_PATH := "res://scenes/battle/battle_960.tscn"
const MAIN_PATH := "res://scenes/main.tscn"
const SFX_DIR := "res://assets/audio/sfx/"
const MANIFEST := "res://assets/audio/sfx/manifest.json"
const SETTINGS_TEST := "user://test_sfx_settings.cfg"
const OLD_SAVE := "user://test_sfx_old_save.json"
const MENU_SAVE := "user://test_sfx_menu_save.json"
const HIT_IDS: Array[String] = ["hit_01", "hit_02", "hit_03"]
const MELEE_IDS: Array[String] = ["attack_melee_01", "attack_melee_02"]

var _pass := 0
var _fail := 0
var _sfx: Node
var _requested: Array[String] = []
var _init_settings_path := ""
var _init_enabled := true
var _real_settings_existed := false
var _real_save_existed := false


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("probe=unknown"):
		_probe_unknown()
		return
	_run_all()


## 子在进程里测未知 id：push_error 输出留在子进程，不污染主测试输出。
func _probe_unknown() -> void:
	await process_frame
	var sfx := root.get_node_or_null("Sfx")
	if sfx == null:
		print("UNKNOWN_RESULT=missing")
		quit(1)
		return
	var got := [0]
	sfx.connect("requested", func(_id: String) -> void: got[0] = int(got[0]) + 1)
	var ret: bool = bool(sfx.call("play", "does_not_exist"))
	var log_n: int = (sfx.get("log") as Array).size()
	print("UNKNOWN_RESULT=%s LOG=%d SIGNALS=%d" % [str(ret), log_n, int(got[0])])
	quit(0)


func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label, (" | " + detail) if detail != "" else "")


func _wait(frames: int = 1) -> void:
	for _i: int in frames:
		await process_frame


func _remove_file(path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _char_row(id: String) -> Dictionary:
	var row: Variant = RuleData.index("characters").get(id, {})
	return row as Dictionary if row is Dictionary else {}


func _clear_log() -> void:
	await process_frame
	_sfx_log().clear()
	_requested.clear()


func _sfx_log() -> Array:
	return _sfx.get("log") as Array


func _log_copy() -> Array:
	return (_sfx.get("log") as Array).duplicate()


func _log_is(expected: Array) -> bool:
	var got: Array = _sfx_log()
	if got.size() != expected.size():
		return false
	for i: int in expected.size():
		if str(got[i]) != str(expected[i]):
			return false
	return true


func _on_requested(id: String) -> void:
	_requested.append(id)


func _run_all() -> void:
	await _wait(3)
	_sfx = root.get_node_or_null("Sfx")
	if _sfx == null:
		print("FAIL Sfx autoload missing")
		_fail += 1
		quit(1)
		return
	_init_settings_path = str(_sfx.get("settings_path"))
	_init_enabled = bool(_sfx.get("enabled"))
	_real_settings_existed = FileAccess.file_exists("user://settings.cfg")
	_real_save_existed = FileAccess.file_exists("user://run_save.json")
	_sfx.connect("requested", Callable(self, "_on_requested"))

	await _test_assets_and_bus()
	await _test_headless_and_unknown()
	await _test_settings()
	_test_battle_sfx_unit()
	await _test_real_battle()
	await _test_battle_equivalence()
	await _test_shop_pool()
	await _test_ui_sounds()
	await _test_resume_and_pause()
	await _test_main_menu()
	await _test_quit_silent_last()

	_cleanup()
	# 真存档 / 真设置没被动过（只读核对存在性）。
	_check(FileAccess.file_exists("user://settings.cfg") == _real_settings_existed,
		"real user://settings.cfg untouched")
	_check(FileAccess.file_exists("user://run_save.json") == _real_save_existed,
		"real user://run_save.json untouched")
	print("sfx: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _cleanup() -> void:
	_remove_file(SETTINGS_TEST)
	_remove_file(SETTINGS_TEST + ".bak")
	_remove_file(SETTINGS_TEST + ".tmp")
	_remove_file(OLD_SAVE)
	_remove_file(MENU_SAVE)
	RunSave.clear(MENU_SAVE)


# ---------------------------------------------------------------------------
# 1. 素材 / 声道 / 限幅器 / 音量表
# ---------------------------------------------------------------------------

func _test_assets_and_bus() -> void:
	var text := FileAccess.get_file_as_string(MANIFEST)
	var parsed: Variant = JSON.parse_string(text)
	_check(parsed is Dictionary, "manifest.json parses")
	if not (parsed is Dictionary):
		return
	var manifest: Dictionary = parsed
	var items: Array = manifest.get("sfx", []) as Array
	_check(items.size() == 24, "manifest has 24 sfx", "count=%d" % items.size())
	var manifest_ids: Array[String] = []
	var files_ok := true
	var load_ok := true
	var wav_ok := true
	var loop_ok := true
	for raw: Variant in items:
		if not (raw is Dictionary):
			load_ok = false
			continue
		var item: Dictionary = raw
		var id := str(item.get("id", ""))
		var file := str(item.get("file", ""))
		manifest_ids.append(id)
		if id == "" or file == "" or not FileAccess.file_exists(SFX_DIR + file):
			files_ok = false
			continue
		var stream := load(SFX_DIR + file) as AudioStream
		if stream == null:
			load_ok = false
			continue
		if not (stream is AudioStreamWAV):
			wav_ok = false
		else:
			if int((stream as AudioStreamWAV).loop_mode) != 0:
				loop_ok = false
	_check(files_ok, "24 wav files exist")
	_check(load_ok, "24 wav streams load")
	_check(wav_ok, "24 streams are AudioStreamWAV")
	_check(loop_ok, "24 streams do not loop")

	var ids: Array = _sfx.get("SFX_IDS") as Array
	var volume: Dictionary = _sfx.get("VOLUME_DB") as Dictionary
	_check(ids.size() == 24 and _same_set(ids, manifest_ids), "Sfx.SFX_IDS matches manifest ids")
	_check(volume.size() == 24 and _same_set(volume.keys(), manifest_ids), "VOLUME_DB has all 24 ids")
	var vol_ok := is_equal_approx(float(volume.get("ui_hover", 0.0)), -16.0) \
		and is_equal_approx(float(volume.get("ui_tab", 0.0)), -10.0) \
		and is_equal_approx(float(volume.get("ui_click", 0.0)), -10.0) \
		and is_equal_approx(float(volume.get("ui_buy", 0.0)), -8.0) \
		and is_equal_approx(float(volume.get("attack_melee_01", 0.0)), -14.0) \
		and is_equal_approx(float(volume.get("attack_ranged", 0.0)), -14.0) \
		and is_equal_approx(float(volume.get("hit_01", 0.0)), -13.0) \
		and is_equal_approx(float(volume.get("crit", 0.0)), -9.0) \
		and is_equal_approx(float(volume.get("cast", 0.0)), -11.0) \
		and is_equal_approx(float(volume.get("death", 0.0)), -11.0) \
		and is_equal_approx(float(volume.get("heal", 0.0)), -13.0) \
		and is_equal_approx(float(volume.get("shield", 0.0)), -13.0) \
		and is_equal_approx(float(volume.get("battle_start", 0.0)), -6.0) \
		and is_equal_approx(float(volume.get("victory", 0.0)), -6.0) \
		and is_equal_approx(float(volume.get("defeat", 0.0)), -6.0)
	_check(vol_ok, "VOLUME_DB spec values")

	var sfx_bus_count := 0
	for i: int in AudioServer.bus_count:
		if AudioServer.get_bus_name(i) == "SFX":
			sfx_bus_count += 1
	var idx := AudioServer.get_bus_index("SFX")
	_check(sfx_bus_count == 1 and idx >= 0, "exactly one SFX audio bus exists")
	var send_ok := idx >= 0 and AudioServer.get_bus_send(idx) == "Master"
	_check(send_ok, "SFX bus sends to Master")
	var limiter: AudioEffectHardLimiter = null
	if idx >= 0:
		for i: int in AudioServer.get_bus_effect_count(idx):
			var eff := AudioServer.get_bus_effect(idx, i)
			if eff is AudioEffectHardLimiter:
				limiter = eff as AudioEffectHardLimiter
	_check(limiter != null, "SFX bus has AudioEffectHardLimiter")
	if limiter != null:
		_check(absf(limiter.ceiling_db - (-1.0)) < 0.2, "hard limiter ceiling ~ -1 dB",
			"ceiling=%.2f" % limiter.ceiling_db)
	var players: Array = _sfx.get("_players") as Array
	_check(players.size() == 12, "Sfx has 12 players", "n=%d" % players.size())
	var buses_ok := true
	for raw_p: Variant in players:
		if not (raw_p is AudioStreamPlayer) or (raw_p as AudioStreamPlayer).bus != "SFX":
			buses_ok = false
	_check(buses_ok, "all 12 players use SFX bus")
	await process_frame


func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for v: Variant in a:
		if not b.has(str(v)):
			return false
	for v: Variant in b:
		if not a.has(str(v)) and not a.has(v):
			return false
	return true


# ---------------------------------------------------------------------------
# 2. headless 不播放；未知 id
# ---------------------------------------------------------------------------

func _test_headless_and_unknown() -> void:
	_check(DisplayServer.get_name() == "headless", "test runs headless")
	await _clear_log()
	var ret: bool = bool(_sfx.call("play", "ui_click"))
	_check(not ret, "headless play returns false")
	_check(_log_is(["ui_click"]), "headless still records requested log", str(_log_copy()))
	_check(_requested == ["ui_click"], "requested signal emitted in headless", str(_requested))
	var any_playing := false
	for raw_p: Variant in (_sfx.get("_players") as Array):
		if raw_p is AudioStreamPlayer and (raw_p as AudioStreamPlayer).playing:
			any_playing = true
	_check(not any_playing, "no player is playing in headless")
	await _clear_log()
	var out: Array = []
	var exe := OS.get_executable_path()
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600", "-s", "res://scripts/dev/test_sfx.gd", "--", "probe=unknown"])
	var code := OS.execute(exe, args, out, true)
	var text := "\n".join(out)
	_check(code == 0 and text.contains("UNKNOWN_RESULT=false LOG=0 SIGNALS=0"),
		"unknown sfx id returns false, not logged, no signal",
		text.strip_edges().substr(maxi(0, text.strip_edges().length() - 200)))
	_check(_log_copy().is_empty() and _requested.is_empty(), "unknown sfx id left parent log clean")
	await process_frame


# ---------------------------------------------------------------------------
# 3. 开关 / settings.cfg
# ---------------------------------------------------------------------------

func _test_settings() -> void:
	_check(_init_settings_path == "" and _init_enabled, "headless default: in-memory, enabled=true")
	_remove_file(SETTINGS_TEST)
	var on: bool = bool(_sfx.call("load_settings", SETTINGS_TEST))
	_check(on and not FileAccess.file_exists(SETTINGS_TEST), "missing settings file -> enabled, no write")
	var cfg := ConfigFile.new()
	cfg.set_value("other", "keep", 42)
	cfg.set_value("audio", "sfx_on", true)
	cfg.save(SETTINGS_TEST)
	_sfx.call("set_enabled", false)
	var bus := AudioServer.get_bus_index("SFX")
	_check(not bool(_sfx.get("enabled")), "set_enabled(false) updates enabled")
	_check(bus >= 0 and AudioServer.is_bus_mute(bus), "disabled mutes SFX bus")
	var cfg2 := ConfigFile.new()
	var err := cfg2.load(SETTINGS_TEST)
	_check(err == OK and cfg2.get_value("audio", "sfx_on", true) == false
		and int(cfg2.get_value("other", "keep", 0)) == 42,
		"save keeps other keys and writes sfx_on=false")
	_sfx.call("load_settings", SETTINGS_TEST)
	_check(not bool(_sfx.get("enabled")) and AudioServer.is_bus_mute(bus),
		"reload saved settings -> still off + muted")
	await _clear_log()
	var off_ret: bool = bool(_sfx.call("play", "ui_click"))
	_check(not off_ret and _log_is(["ui_click"]), "disabled still records requested, returns false")
	_sfx.call("set_enabled", true)
	_check(bool(_sfx.get("enabled")) and not AudioServer.is_bus_mute(bus), "enable unmutes SFX bus")

	var f := FileAccess.open(SETTINGS_TEST, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	_sfx.call("load_settings", SETTINGS_TEST)
	_check(bool(_sfx.get("enabled")), "broken settings file treated as on")
	var bad_type := ConfigFile.new()
	bad_type.set_value("audio", "sfx_on", "off")
	bad_type.save(SETTINGS_TEST)
	_sfx.call("load_settings", SETTINGS_TEST)
	_check(bool(_sfx.get("enabled")), "wrong-typed sfx_on treated as on")
	_remove_file(SETTINGS_TEST)
	_sfx.call("load_settings", SETTINGS_TEST)
	_check(bool(_sfx.get("enabled")), "deleted settings file treated as on")

	# settings_path 为空：只在内存里，不读不写。
	_sfx.call("set_enabled", false)
	var before_text := FileAccess.get_file_as_string(SETTINGS_TEST)
	_sfx.call("load_settings", "")
	_check(str(_sfx.get("settings_path")) == "" and bool(_sfx.get("enabled")),
		"load_settings(\"\") -> memory-only, enabled")
	_sfx.call("set_enabled", false)
	_check(FileAccess.get_file_as_string(SETTINGS_TEST) == before_text,
		"empty settings_path does not write any file")
	_sfx.call("load_settings", SETTINGS_TEST)
	_sfx.call("set_enabled", true)

	var st := RunState.new()
	st.start_flow(12345)
	var d := st.to_dict()
	_check(not d.has("sfx_on") and not d.has("settings") and not d.has("audio"),
		"run save dict has no sfx/settings field")
	_remove_file(SETTINGS_TEST)
	await process_frame


# ---------------------------------------------------------------------------
# 4. BattleSfx 单测
# ---------------------------------------------------------------------------

func _mk_bu(id: String, hp: int, max_hp: int, shield: int, atk_range: int) -> BattleUnit:
	var u := BattleUnit.new(id, 0)
	u.id = id
	u.max_hp = max_hp
	u.hp = hp
	u.shield = shield
	u.attack_range = atk_range
	return u


func _test_battle_sfx_unit() -> void:
	_sfx.call("load_settings", "")
	_sfx.call("set_enabled", true)
	# 5 次受击 -> 2 声，且变体不同
	var bs := BattleSfx.new()
	var a := _mk_bu("A", 100, 100, 0, 1)
	var t := _mk_bu("T", 100, 100, 0, 1)
	_sfx_log().clear()
	bs.begin_tick([a, t])
	for i: int in 5:
		bs.on_event("on_hurt", {"attacker": a, "target": t})
	bs.end_tick([a, t])
	var log1 := _log_copy()
	_check(log1.size() == 2 and HIT_IDS.has(str(log1[0])) and HIT_IDS.has(str(log1[1]))
		and str(log1[0]) != str(log1[1]),
		"5 hurts -> 2 hit sounds with different variants", str(log1))

	# 3 次死亡 -> 2 声死亡
	bs = BattleSfx.new()
	_sfx_log().clear()
	bs.begin_tick([])
	for i: int in 3:
		bs.on_event("on_death", {})
	bs.end_tick([])
	_check(_log_is(["death", "death"]), "3 deaths -> 2 death sounds", str(_log_copy()))

	# 暴击顶掉 1 声受击
	bs = BattleSfx.new()
	_sfx_log().clear()
	bs.begin_tick([a, t])
	for i: int in 5:
		bs.on_event("on_hurt", {"attacker": a, "target": t})
	bs.on_crit(null, a, t, true)
	bs.end_tick([a, t])
	var log2 := _log_copy()
	var hits := 0
	var crits := 0
	for id: Variant in log2:
		if HIT_IDS.has(str(id)):
			hits += 1
		elif str(id) == "crit":
			crits += 1
	_check(log2.size() == 2 and hits == 1 and crits == 1,
		"crit replaces one hurt sound (2 hits -> 1)", str(log2))

	bs = BattleSfx.new()
	_sfx_log().clear()
	bs.begin_tick([a, t])
	bs.on_event("on_hurt", {"attacker": a, "target": t})
	bs.on_crit(null, a, t, true)
	bs.end_tick([a, t])
	_check(_log_is(["crit"]), "single hurt + crit -> only crit", str(_log_copy()))

	# 诅咒持续伤害不算受击
	bs = BattleSfx.new()
	_sfx_log().clear()
	bs.begin_tick([a, t])
	for i: int in 4:
		bs.on_event("on_hurt", {"attacker": a, "target": t, "source": "curse"})
	bs.end_tick([a, t])
	_check(_log_copy().is_empty(), "curse damage does not play hit", str(_log_copy()))

	# 治疗、护盾各 1 声，间隔 4 拍内不再响
	bs = BattleSfx.new()
	var u1 := _mk_bu("U1", 50, 100, 0, 1)
	var u2 := _mk_bu("U2", 40, 100, 0, 1)
	_sfx_log().clear()
	bs.begin_tick([u1, u2])
	u1.hp = 60
	u1.shield = 5
	u2.hp = 50
	u2.shield = 3
	bs.end_tick([u1, u2])
	var log3 := _log_copy()
	_check(log3.size() == 2 and log3.has("heal") and log3.has("shield"),
		"heal + shield each capped to 1 per tick", str(log3))
	for _k: int in 3:
		bs.begin_tick([u1, u2])
		u1.hp += 5
		u1.shield += 1
		u2.hp += 5
		u2.shield += 1
		bs.end_tick([u1, u2])
	_check(_log_copy().size() == 2, "heal/shield silent within 4-tick gap", str(_log_copy()))
	bs.begin_tick([u1, u2])
	u1.hp += 5
	u1.shield += 1
	bs.end_tick([u1, u2])
	_check(_log_copy().size() == 4, "heal/shield play again at 4-tick gap", str(_log_copy()))

	# 只涨生命上限不算治疗
	bs = BattleSfx.new()
	var u3 := _mk_bu("U3", 10, 100, 0, 1)
	_sfx_log().clear()
	bs.begin_tick([u3])
	u3.max_hp = 150
	bs.end_tick([u3])
	_check(_log_copy().is_empty(), "max_hp increase alone is not heal", str(_log_copy()))

	# 复生、新召唤不响治疗
	bs = BattleSfx.new()
	var dead := _mk_bu("D", 0, 100, 0, 1)
	var fresh := _mk_bu("S", 50, 100, 0, 1)
	_sfx_log().clear()
	bs.begin_tick([dead])
	dead.hp = 100
	fresh.hp = 60
	bs.end_tick([dead, fresh])
	_check(_log_copy().is_empty(), "revive/new summon does not play heal", str(_log_copy()))

	# 射程分类：>=3 远程；1 和 2 近战
	bs = BattleSfx.new()
	_sfx_log().clear()
	var r3 := _mk_bu("R3", 100, 100, 0, 3)
	bs.begin_tick([r3])
	bs.on_event("on_attack", {"attacker": r3})
	bs.end_tick([r3])
	_check(_log_is(["attack_ranged"]), "range 3 attack is ranged", str(_log_copy()))
	for range_n: int in [1, 2]:
		bs = BattleSfx.new()
		_sfx_log().clear()
		var rn := _mk_bu("R%d" % range_n, 100, 100, 0, range_n)
		bs.begin_tick([rn])
		bs.on_event("on_attack", {"attacker": rn})
		bs.end_tick([rn])
		var ln := _log_copy()
		_check(ln.size() == 1 and MELEE_IDS.has(str(ln[0])),
			"range %d attack is melee" % range_n, str(ln))

	# 闪避：有挥砍没有受击
	bs = BattleSfx.new()
	_sfx_log().clear()
	var dg := _mk_bu("DG", 100, 100, 0, 1)
	bs.begin_tick([dg, t])
	bs.on_event("on_dodge", {"attacker": dg, "target": t})
	bs.end_tick([dg, t])
	var ld := _log_copy()
	_check(ld.size() == 1 and MELEE_IDS.has(str(ld[0])), "dodge has swing sound only", str(ld))

	# 每拍上限：近战/远程/施法各 1
	bs = BattleSfx.new()
	_sfx_log().clear()
	var rr := _mk_bu("RR", 100, 100, 0, 1)
	bs.begin_tick([rr, t])
	for i: int in 4:
		bs.on_event("on_attack", {"attacker": rr, "target": t})
		bs.on_event("on_cast", {"owner": rr, "caster": rr})
	bs.end_tick([rr, t])
	var lcap := _log_copy()
	var n_melee := 0
	var n_cast := 0
	for id: Variant in lcap:
		if MELEE_IDS.has(str(id)):
			n_melee += 1
		elif str(id) == "cast":
			n_cast += 1
	_check(lcap.size() == 2 and n_melee == 1 and n_cast == 1,
		"melee/cast capped at 1 per tick", str(lcap))
	await process_frame


# ---------------------------------------------------------------------------
# 5. 真实战场打一场
# ---------------------------------------------------------------------------

func _test_real_battle() -> void:
	_sfx.call("load_settings", "")
	_sfx.call("set_enabled", true)
	var packed := load(BATTLE_PATH) as PackedScene
	var b := packed.instantiate() as Node2D
	b.pause_sim = true
	root.add_child(b)
	await _wait(4)
	if b._tick_timer != null:
		b._tick_timer.stop()
	await _clear_log()
	b._on_start_battle()
	if b._tick_timer != null:
		b._tick_timer.stop()
	var log_first := _log_copy()
	_check(log_first.size() >= 1 and str(log_first[0]) == "battle_start" and log_first.count("battle_start") == 1,
		"battle_start exactly once and first", str(log_first))

	var seen_melee := false
	var seen_hit := false
	var seen_death := false
	var over_cap := ""
	var guard := 0
	while b._run.is_battle() and guard < 500:
		guard += 1
		var n0: int = _sfx_log().size()
		b._on_tick()
		var tick_log := _sfx_log().slice(n0)
		var cnt := {"melee": 0, "ranged": 0, "hurt": 0, "crit": 0, "cast": 0, "death": 0,
			"heal": 0, "shield": 0}
		for raw: Variant in tick_log:
			var id := str(raw)
			if id == "attack_melee_01" or id == "attack_melee_02":
				cnt["melee"] = int(cnt["melee"]) + 1
				seen_melee = true
			elif id == "attack_ranged":
				cnt["ranged"] = int(cnt["ranged"]) + 1
			elif HIT_IDS.has(id):
				cnt["hurt"] = int(cnt["hurt"]) + 1
				seen_hit = true
			elif id == "crit":
				cnt["crit"] = int(cnt["crit"]) + 1
			elif id == "cast":
				cnt["cast"] = int(cnt["cast"]) + 1
			elif id == "death":
				cnt["death"] = int(cnt["death"]) + 1
				seen_death = true
			elif id == "heal":
				cnt["heal"] = int(cnt["heal"]) + 1
			elif id == "shield":
				cnt["shield"] = int(cnt["shield"]) + 1
		if int(cnt["melee"]) > 1 or int(cnt["ranged"]) > 1 or int(cnt["hurt"]) > 2 \
				or int(cnt["crit"]) > 1 or int(cnt["cast"]) > 1 or int(cnt["death"]) > 2 \
				or int(cnt["heal"]) > 1 or int(cnt["shield"]) > 1:
			over_cap = "tick %d %s" % [guard, str(cnt)]
			break
	var final_log := _log_copy()
	var wins := final_log.count("victory")
	var losses := final_log.count("defeat")
	var last := str(final_log[final_log.size() - 1]) if not final_log.is_empty() else ""
	_check(not b._run.is_battle(), "real battle reaches settle", "phase=%d" % int(b._run.phase))
	_check((wins == 1 and losses == 0) or (wins == 0 and losses == 1),
		"exactly one victory/defeat sound", "w=%d l=%d log=%s" % [wins, losses, str(final_log.slice(maxi(0, final_log.size() - 6)))])
	_check(last == "victory" or last == "defeat", "victory/defeat is last sound", last)
	_check(over_cap == "", "no tick exceeds sound caps", over_cap)
	_check(seen_melee and seen_hit and seen_death,
		"real battle has melee/hit/death sounds", "melee=%s hit=%s death=%s" % [str(seen_melee), str(seen_hit), str(seen_death)])
	_check(final_log.count("battle_start") == 1, "battle_start total once")
	b.queue_free()
	await _wait(2)


# ---------------------------------------------------------------------------
# 6. 战斗不受影响：同一阵容同种子，有/无 BattleSfx 各打一场
# ---------------------------------------------------------------------------

func _make_compare_unit(id: String, side: int, x: int, y: int) -> BattleUnit:
	var row: Dictionary = _char_row(id)
	var u := BattleUnit.from_row(row, side, x, y)
	u.id = id
	u.max_hp = 600
	u.hp = 600
	u.atk = 12
	u.defense = 4
	u.atk_speed = 10
	u.equips.append("EQP_019")
	u.crit_chance = 1.0
	u.mana = u.max_mana
	return u


func _compare_run(seed_val: int, with_sfx: bool, mech: Dictionary) -> Dictionary:
	var sim := BattleSim.new(seed_val)
	sim.bounds = Rect2i(0, 0, 8, 4)
	var res := EffectResolver.new(RuleData.table("effects"))
	sim.resolver = res
	sim.before_action = res.refresh_conditions
	var bs: BattleSfx = null
	if with_sfx:
		bs = BattleSfx.new()
	sim.event_sink = func(ev: String, p: Dictionary) -> void:
		res.fire(ev, p)
		if bs != null:
			bs.on_event(ev, p)
		if ev == "on_cast":
			mech["cast"] = true
		elif ev == "on_dodge":
			mech["dodge"] = true
	var arrow := ArrowRules.new()
	arrow.elf_dodge_tier2 = 0.5
	sim.rules.append(EquipRules.new())
	sim.rules.append(RuneRules.new())
	sim.rules.append(HumanRules.new())
	sim.rules.append(OathRules.new())
	sim.rules.append(VitalityRules.new())
	sim.rules.append(CurseRules.new())
	sim.rules.append(BloodRules.new())
	sim.rules.append(UndeadRules.new())
	var relic_rules := RelicRules.new()
	relic_rules.set_side_relics(0, [])
	sim.rules.append(relic_rules)
	sim.rules.append(OrcRules.new())
	sim.rules.append(HuntRules.new())
	sim.rules.append(ArcaneRules.new())
	if bs != null:
		sim.rules.append(bs)
	sim.rules.append(arrow)

	var ids: Array[String] = ["CH_002", "CH_008", "CH_020", "CH_024"]
	var pos0: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var pos1: Array[Vector2i] = [Vector2i(7, 1), Vector2i(6, 1), Vector2i(5, 1), Vector2i(4, 1)]
	var all: Array[BattleUnit] = []
	for i: int in 4:
		all.append(_make_compare_unit(ids[i], 0, pos0[i].x, pos0[i].y))
		all.append(_make_compare_unit(ids[i], 1, pos1[i].x, pos1[i].y))
	for u: BattleUnit in all:
		sim.add_unit(u)
	# 双方各 4 精灵触发闪避羁绊；EffectResolver 负责技能/事件。
	var side0: Array = []
	var side1: Array = []
	for u: BattleUnit in all:
		if u.side == 0:
			side0.append(u)
		else:
			side1.append(u)
	for side_units: Array in [side0, side1]:
		for s: Dictionary in SynergyCalculator.active(side_units, RuleData.table("synergies"),
				RuleData.table("characters"), []):
			for tok: String in str(s.get("effect_id", "")).split("|", false):
				var row_e := res.effect_row(tok)
				if row_e.is_empty() or str(row_e.get("target", "")) == "self":
					continue
				res.apply(tok, "syn:%d:%s" % [int(side_units[0].side), str(s.get("id", ""))],
					{"units": sim.units, "owner": side_units[0], "bounds": sim.bounds})
	res.refresh_conditions()
	sim.start_battle()
	if not all.is_empty():
		for u: BattleUnit in all:
			if u.shield > 0:
				mech["shield"] = true
	var guard := 0
	while not sim.is_over() and sim.tick < BattleSim.MAX_TICKS and guard < 1000:
		guard += 1
		if bs != null:
			bs.begin_tick(sim.units)
		sim.step()
		res.tick()
		sim.process_pending_deaths()
		res.refresh_conditions()
		if bs != null:
			bs.end_tick(sim.units)
	var win := sim.side_alive(1) == 0 and sim.side_alive(0) > 0
	var units_snap: Array = []
	for u: BattleUnit in sim.units:
		units_snap.append({
			"id": u.id, "side": u.side, "hp": u.hp, "max_hp": u.max_hp,
			"shield": u.shield, "damage_dealt": u.damage_dealt, "damage_taken": u.damage_taken,
		})
	return {
		"tick": sim.tick, "win": win, "rng": sim.rng.state, "units": units_snap,
		"timeout": sim.tick >= BattleSim.MAX_TICKS and not sim.is_over(),
	}


func _test_battle_equivalence() -> void:
	_sfx.call("load_settings", "")
	_sfx.call("set_enabled", true)
	for seed_val: int in [101, 202, 303]:
		var mech_a := {"cast": false, "dodge": false, "shield": false}
		var mech_b := {"cast": false, "dodge": false, "shield": false}
		_sfx_log().clear()
		var with_s := _compare_run(seed_val, true, mech_a)
		var sfx_used := _log_copy()
		var without_s := _compare_run(seed_val, false, mech_b)
		_check(JSON.stringify(with_s) == JSON.stringify(without_s),
			"battle result identical with/without BattleSfx seed=%d" % seed_val,
			"with=%s\nwithout=%s" % [JSON.stringify(with_s), JSON.stringify(without_s)])
		_check(bool(mech_a["cast"]) and bool(mech_a["dodge"]) and bool(mech_a["shield"]),
			"lineup exercises cast/dodge/shield seed=%d" % seed_val, str(mech_a))
		_check(not sfx_used.is_empty() and int(with_s["tick"]) > 0,
			"BattleSfx produced sounds in comparison seed=%d" % seed_val,
			"tick=%d sounds=%d" % [int(with_s["tick"]), sfx_used.size()])
		await process_frame


# ---------------------------------------------------------------------------
# 10. 商店隐藏 CH_034 / CH_035
# ---------------------------------------------------------------------------

func _card_for(id: String) -> Dictionary:
	var row: Dictionary = _char_row(id)
	return {
		"id": id,
		"tex": str(row.get("icon", "knight")),
		"name": str(row.get("name_zh", id)),
		"rarity": str(row.get("rarity", "")),
		"cost": int(row.get("cost", 10)),
		"syn": "%s / %s" % [str(row.get("race", "")), str(row.get("class", ""))],
		"stats": {
			"hp": int(row.get("hp", 1)),
			"atk": int(row.get("atk", 0)),
			"def": int(row.get("def", 0)),
			"atk_speed": float(row.get("atk_speed", 10)),
			"range": int(row.get("range", 1)),
			"mana": int(row.get("mana", 0)),
			"skill_id": str(row.get("skill_id", "")),
			"footprint": 1,
		},
	}


func _snapshot_for(id: String, star: int, x: int, y: int) -> Dictionary:
	var row: Dictionary = _char_row(id)
	var hp := int(row.get("hp", 1))
	var atk := int(row.get("atk", 0))
	if star > 1:
		hp = maxi(1, int(round(float(hp) * Economy.star_hp_mult(star))))
		atk = maxi(0, int(round(float(atk) * Economy.star_atk_mult(star))))
	return {
		"id": id, "tex": str(row.get("icon", "knight")),
		"x": x, "y": y, "star": star,
		"equips": [], "perm_hp": 0, "perm_hp_relic": 0,
		"stats": {
			"hp": hp, "atk": atk, "def": int(row.get("def", 0)),
			"atk_speed": float(row.get("atk_speed", 10)),
			"range": int(row.get("range", 1)),
			"mana": int(row.get("mana", 0)),
			"skill_id": str(row.get("skill_id", "")),
			"footprint": int(row.get("footprint", 1)),
		},
	}


func _test_shop_pool() -> void:
	# 正式流程：50 名，不含两人，刷 300 次不出现
	var packed := load(BATTLE_PATH) as PackedScene
	var b := packed.instantiate() as Node2D
	b.run_flow = true
	b.debug_run_seed = "12345"
	b.pause_sim = true
	b.save_path = ""
	root.add_child(b)
	await _wait(4)
	if b._tick_timer != null:
		b._tick_timer.stop()
	var pool: Array = b._shop_pool
	var hidden_ok := not pool.any(func(c: Dictionary) -> bool: return str(c.get("id", "")) in Economy.SHOP_HIDDEN_IDS)
	_check(pool.size() == 50 and hidden_ok, "formal flow shop pool has 50 without CH_034/035",
		"size=%d" % pool.size())
	_check(b._card_by_id.size() == 52 and b._shop_textures.has("priest") and b._shop_textures.has("warlock"),
		"_card_by_id/_shop_textures keep all 52")
	_check(not b._run.card_pool.has("CH_034") and not b._run.card_pool.has("CH_035"),
		"formal card pool has no CH_034/035")
	b._run.gold = 99999
	b._run.level = 6
	b._run.shop_locked = false
	var seen_hidden := false
	for i: int in 300:
		b._run.level = 6 if i % 2 == 0 else 7
		b._roll_shop(true)
		for card: Variant in b._run.shop:
			if card is Dictionary and str((card as Dictionary).get("id", "")) in Economy.SHOP_HIDDEN_IDS:
				seen_hidden = true
	_check(not seen_hidden, "300 rolls (lv6/7) never show CH_034/035")
	b.queue_free()
	await _wait(2)

	# run_flow 关闭：仍 52 名
	var legacy := packed.instantiate() as Node2D
	legacy.pause_sim = true
	root.add_child(legacy)
	await _wait(3)
	_check(legacy._shop_pool.size() == 52, "non-flow shop pool stays 52", "size=%d" % legacy._shop_pool.size())
	legacy.queue_free()
	await _wait(2)

	# 带大贤者的旧存档：棋盘 1 个、商店 1 张、牌池剩余；价格 200、卖得掉、后续不再刷出
	_remove_file(OLD_SAVE)
	var st := RunState.new()
	st.start_flow(12345)
	st.choose_option(0)
	st.board = [_snapshot_for("CH_035", 1, 1, 1)]
	st.shop = [_card_for("CH_035")]
	st.shop[0]["sold"] = false
	st.card_pool["CH_035"] = int(st.card_pool.get("CH_035", 0)) + 4
	st.card_pool["CH_034"] = int(st.card_pool.get("CH_034", 0)) + 3
	var saved_ok := RunSave.write(st, OLD_SAVE)
	var read_res := RunSave.read(OLD_SAVE)
	_check(saved_ok and int(read_res.get("status", -1)) == RunSave.Status.OK, "old save with CH_035 written/readable")
	var old := packed.instantiate() as Node2D
	old.run_flow = true
	old.pause_sim = true
	old.save_path = ""
	old.resume_data = read_res.get("data", {}) as Dictionary
	root.add_child(old)
	await _wait(4)
	if old._tick_timer != null:
		old._tick_timer.stop()
	var board_051: BattleUnit = null
	for u: BattleUnit in old._units:
		if u.side == 0 and u.id == "CH_035":
			board_051 = u
	_check(board_051 != null, "old save CH_035 board unit restored")
	_check(old._run.shop.size() == 1 and str(old._run.shop[0].get("id", "")) == "CH_035",
		"old save CH_035 shop card restored")
	_check(int(old._run.card_pool.get("CH_035", 0)) > 0, "old save CH_035 card pool remains")
	_check(old._card_cost("CH_035") == 200 and old._unit_cost(board_051) == 200
		and int(old._run.shop[0].get("cost", 0)) == 200,
		"CH_035 price 200 for shop/board")
	var gold_before := int(old._run.gold)
	old._sell_board(board_051)
	_check(old._run.gold == gold_before + 200 and not old._units.has(board_051),
		"old save CH_035 board unit sells for 200", "gold %d->%d" % [gold_before, int(old._run.gold)])
	old._run.gold = 99999
	old._run.shop_locked = false
	var seen_old_hidden := false
	for i: int in 200:
		old._run.level = 6 if i % 2 == 0 else 7
		old._roll_shop(true)
		for card: Variant in old._run.shop:
			if card is Dictionary and str((card as Dictionary).get("id", "")) in Economy.SHOP_HIDDEN_IDS:
				seen_old_hidden = true
	_check(not seen_old_hidden and old._shop_pool.size() == 50,
		"old save does not roll CH_034/035 in next 200 rolls")
	old.queue_free()
	await _wait(2)
	_remove_file(OLD_SAVE)


# ---------------------------------------------------------------------------
# 界面测试工具：用 SubViewport 推送真实鼠标 / 键盘事件
# ---------------------------------------------------------------------------

func _new_vp() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(960, 540)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	await process_frame
	return vp


func _free_vp(vp: SubViewport) -> void:
	if vp != null and is_instance_valid(vp):
		vp.queue_free()
		await _wait(2)


func _vp_motion(vp: SubViewport, pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	vp.push_input(ev, true)


func _vp_button(vp: SubViewport, pos: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	vp.push_input(ev, true)


func _vp_click(vp: SubViewport, pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	_vp_button(vp, pos, true, button)
	_vp_button(vp, pos, false, button)


func _vp_drag(vp: SubViewport, from: Vector2, to: Vector2) -> void:
	_vp_button(vp, from, true)
	_vp_motion(vp, from + Vector2(12, 0))
	_vp_motion(vp, to)
	_vp_button(vp, to, false)


func _vp_key(vp: SubViewport, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	vp.push_input(ev, true)
	var ev2 := InputEventKey.new()
	ev2.keycode = keycode
	ev2.pressed = false
	vp.push_input(ev2, true)


## 把指针挪到空白处跑两帧，再清空音效记录，避免悬停音污染下一项操作。
func _ui_clear(vp: SubViewport) -> void:
	_vp_motion(vp, Vector2(955, 535))
	await process_frame
	await process_frame
	_sfx_log().clear()
	_requested.clear()


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _bench_center(slot: int) -> Vector2:
	return Vector2(192.0 + float(slot) * 64.0 + 32.0, 384.0 + 32.0)


func _unit_screen(b: Node2D, u: BattleUnit) -> Vector2:
	var i: int = (b._units as Array).find(u)
	if i < 0:
		return Vector2(-1, -1)
	return b._view_foot(i) - Vector2(0, 24)


func _inv_cell(b: Node2D, eqp_id: String) -> Vector2:
	var rows: Array = b._inventory_rows()
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("id", "")) == eqp_id:
			return b._inventory_cell_rect(i - b._inventory_page * 12).get_center()
	return Vector2(-1, -1)


func _put_bench_card(b: Node2D, slot: int, id: String) -> void:
	var card: Dictionary = (b._card_by_id as Dictionary).get(id, {})
	b._run.put_bench(slot, b._run.new_bench_entry(card))


## 清空备战席（测试布置用）。
func _clear_bench(b: Node2D) -> void:
	for i: int in RunState.BENCH_SLOTS:
		b._run.bench[i] = null


# ---------------------------------------------------------------------------
# 7. 界面音效（正式流程，鼠标 / 按键事件）
# ---------------------------------------------------------------------------

func _test_ui_sounds() -> void:
	_sfx.call("load_settings", SETTINGS_TEST)
	_sfx.call("set_enabled", true)
	var vp := await _new_vp()
	var packed := load(BATTLE_PATH) as PackedScene
	var b := packed.instantiate() as Node2D
	b.run_flow = true
	b.debug_run_seed = "12345"
	b.pause_sim = true
	b.save_path = ""
	vp.add_child(b)
	await _wait(4)
	if b._tick_timer != null:
		b._tick_timer.stop()

	# 选路面板悬停：看棋盘按钮与卡片
	await _ui_clear(vp)
	_vp_motion(vp, b._route_panel.TOGGLE_RECT.get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover route view-board button -> ui_hover", str(_log_copy()))
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, (b._route_panel._cards[0]["rect"] as Rect2).get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover route card -> ui_hover", str(_log_copy()))

	# 选对手 / 看棋盘 / 选择对手
	await _ui_clear(vp)
	_vp_click(vp, b._route_panel.TOGGLE_RECT.get_center())
	_check(_log_is(["ui_click"]) and b._route_panel._collapsed, "view board -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b._route_panel.COLLAPSED_RECT.get_center())
	_check(_log_is(["ui_click"]) and not b._route_panel._collapsed, "collapsed choose-opponent -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, (b._route_panel._cards[0]["rect"] as Rect2).get_center())
	_check(_log_is(["ui_click"]) and b._run.phase == RunState.Phase.PREPARE,
		"choose opponent card -> ui_click", str(_log_copy()))

	b._run.gold = 10000
	b._run.level = 1
	b._run.exp = 0
	b._run.shop_locked = false
	b._run.inventory.clear()
	b._run.inventory.append("EQP_001")
	b._roll_shop(true)

	# 悬停：商店卡 / 商店按钮；同一序号不重复
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, b._shop_card_rect(0).get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover unsold shop card -> ui_hover", str(_log_copy()))
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, b.SHOP_XP_BTN.get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover shop button -> ui_hover", str(_log_copy()))

	# 买角色：点击、拖到备战席、拖到棋盘
	await _ui_clear(vp)
	_vp_click(vp, b._shop_card_rect(0).get_center())
	_check(_log_is(["ui_buy"]), "click buy -> ui_buy", str(_log_copy()))
	await _ui_clear(vp)
	_vp_drag(vp, b._shop_card_rect(1).get_center(), _bench_center(1))
	_check(_log_is(["ui_buy"]), "drag buy to bench -> ui_buy", str(_log_copy()))
	await _ui_clear(vp)
	_vp_drag(vp, b._shop_card_rect(2).get_center(), b._proj.cell_center(Vector2i(0, 0)))
	_check(_log_is(["ui_buy"]), "drag buy to board -> ui_buy", str(_log_copy()))

	# 被拒绝：金币不足
	await _ui_clear(vp)
	b._run.gold = 0
	_vp_click(vp, b._shop_card_rect(3).get_center())
	_check(_log_is(["ui_error"]), "buy without gold -> ui_error", str(_log_copy()))
	b._run.gold = 10000
	# 被拒绝：备战席满
	await _ui_clear(vp)
	for i: int in RunState.BENCH_SLOTS:
		_put_bench_card(b, i, "CH_001")
	_vp_click(vp, b._shop_card_rect(3).get_center())
	_check(_log_is(["ui_error"]), "buy with full bench -> ui_error", str(_log_copy()))
	await _ui_clear(vp)
	_clear_bench(b)
	# 被拒绝：人口满
	var extra_a: BattleUnit = b._add_char("CH_004", "rogue", 2, 0, {})
	var extra_b: BattleUnit = b._add_char("CH_005", "warrior", 3, 0, {})
	await _ui_clear(vp)
	_vp_drag(vp, b._shop_card_rect(3).get_center(), b._proj.cell_center(Vector2i(0, 1)))
	_check(_log_is(["ui_error"]), "buy with full population -> ui_error", str(_log_copy()))
	b._remove_board_unit(extra_b)
	b._remove_board_unit(extra_a)
	# 被拒绝：放到右半边
	await _ui_clear(vp)
	_vp_drag(vp, b._shop_card_rect(3).get_center(), b._proj.cell_center(Vector2i(5, 0)))
	_check(_log_is(["ui_error"]), "drag buy to right half -> ui_error", str(_log_copy()))
	# 被拒绝：目标格被占
	await _ui_clear(vp)
	_vp_drag(vp, b._shop_card_rect(3).get_center(), b._proj.cell_center(Vector2i(1, 1)))
	_check(_log_is(["ui_error"]), "drag buy onto occupied cell -> ui_error", str(_log_copy()))

	# 买经验：没升级 ui_buy；升级只响 ui_level_up
	b._run.level = 1
	b._run.exp = 0
	b._run.gold = 1000
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_XP_BTN.get_center())
	_check(_log_is(["ui_buy"]), "buy xp without level-up -> ui_buy", str(_log_copy()))
	b._run.exp = maxi(0, b._run.xp_to_next_level() - 10)
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_XP_BTN.get_center())
	_check(_log_is(["ui_level_up"]), "buy xp with level-up -> only ui_level_up", str(_log_copy()))
	await _ui_clear(vp)
	b._run.level = Economy.LEVEL_MAX
	_vp_click(vp, b.SHOP_XP_BTN.get_center())
	_check(_log_is(["ui_error"]), "buy xp at max level -> ui_error", str(_log_copy()))
	await _ui_clear(vp)
	b._run.level = 1
	b._run.exp = 0
	b._run.gold = 0
	_vp_click(vp, b.SHOP_XP_BTN.get_center())
	_check(_log_is(["ui_error"]), "buy xp without gold -> ui_error", str(_log_copy()))

	# 刷新商店 / 锁定 / 锁着刷新被拒绝
	b._run.gold = 1000
	b._run.shop_locked = false
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_REFRESH_BTN.get_center())
	_check(_log_is(["ui_reroll"]), "refresh shop -> ui_reroll", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_LOCK_BTN.get_center())
	_check(_log_is(["ui_lock"]) and b._run.shop_locked, "lock shop -> ui_lock", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_REFRESH_BTN.get_center())
	_check(_log_is(["ui_error"]), "refresh locked shop -> ui_error", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_LOCK_BTN.get_center())
	_check(_log_is(["ui_lock"]) and not b._run.shop_locked, "unlock shop -> ui_lock", str(_log_copy()))
	await _ui_clear(vp)
	b._run.gold = 0
	_vp_click(vp, b.SHOP_REFRESH_BTN.get_center())
	_check(_log_is(["ui_error"]), "refresh without gold -> ui_error", str(_log_copy()))
	b._run.gold = 1000

	# 出售：拖动 / E 键
	_clear_bench(b)
	_put_bench_card(b, 0, "CH_001")
	await _ui_clear(vp)
	_vp_drag(vp, _bench_center(0), b.SHOP_RECT.get_center())
	_check(_log_is(["ui_sell"]), "drag sell -> ui_sell", str(_log_copy()))
	_put_bench_card(b, 0, "CH_001")
	await _ui_clear(vp)
	_vp_motion(vp, _bench_center(0))
	_vp_key(vp, KEY_E)
	_check(_log_is(["ui_sell"]) and b._run.bench_at(0) == null, "E sell -> ui_sell", str(_log_copy()))
	await _ui_clear(vp)
	_vp_motion(vp, Vector2(955, 535))
	_vp_key(vp, KEY_E)
	_check(_log_is(["ui_error"]), "E sell on empty -> ui_error", str(_log_copy()))

	# 页签 / 翻页：确实变了才响
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_ITEM_TAB_RECT.get_center())
	_check(_log_is([]) and b._inventory_tab == 0, "run flow has no item tab -> silent", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_EQUIP_TAB_RECT.get_center())
	_check(_log_is([]), "click active inventory tab -> silent", str(_log_copy()))
	b._run.run_flow = false
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_ITEM_TAB_RECT.get_center())
	_check(_log_is(["ui_tab"]) and b._inventory_tab == 1, "trial item tab -> ui_tab", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_EQUIP_TAB_RECT.get_center())
	_check(_log_is(["ui_tab"]) and b._inventory_tab == 0, "trial equip tab -> ui_tab", str(_log_copy()))
	b._run.run_flow = true
	# 造 13 种装备 -> 2 页
	b._run.inventory.clear()
	for row: Variant in RuleData.table("equipment"):
		if b._run.inventory.size() >= 13:
			break
		if row is Dictionary and str((row as Dictionary).get("name_zh", "")) != "":
			b._run.inventory.append(str((row as Dictionary).get("id", "")))
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_PAGE_NEXT_RECT.get_center())
	_check(_log_is(["ui_tab"]) and b._inventory_page == 1, "inventory next page -> ui_tab", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_PAGE_NEXT_RECT.get_center())
	_check(_log_is([]), "inventory next on last page -> silent", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_PAGE_PREV_RECT.get_center())
	_check(_log_is(["ui_tab"]) and b._inventory_page == 0, "inventory prev page -> ui_tab", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.INVENTORY_PAGE_PREV_RECT.get_center())
	_check(_log_is([]), "inventory prev on first page -> silent", str(_log_copy()))
	# 右栏页签 / 伤害页签
	b._right_tab = 0
	b._damage_tab = 0
	await _ui_clear(vp)
	_vp_click(vp, b.RP_TAB_DMG.get_center())
	_check(_log_is(["ui_tab"]) and b._right_tab == 1, "right damage tab -> ui_tab", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.RP_TAB_DMG.get_center())
	_check(_log_is([]), "click active right tab -> silent", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.DMG_TAB_ENEMY.get_center())
	_check(_log_is(["ui_tab"]) and b._damage_tab == 1, "damage enemy tab -> ui_tab", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.DMG_TAB_ENEMY.get_center())
	_check(_log_is([]), "click active damage tab -> silent", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.DMG_TAB_TEAM.get_center())
	_check(_log_is(["ui_tab"]) and b._damage_tab == 0, "damage team tab -> ui_tab", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b.RP_TAB_INFO.get_center())
	_check(_log_is(["ui_tab"]) and b._right_tab == 0, "right info tab -> ui_tab", str(_log_copy()))

	# 装备：穿、脱成功 ui_click；穿不上 ui_error
	b._run.inventory.clear()
	b._run.inventory.append("EQP_001")
	b._inventory_tab = 0
	b._inventory_page = 0
	var knight: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			knight = u
			break
	_check(knight != null, "setup: flow knight exists")
	if knight != null:
		knight.equips.clear()
	await _ui_clear(vp)
	_vp_drag(vp, _inv_cell(b, "EQP_001"), _unit_screen(b, knight))
	_check(_log_is(["ui_click"]) and knight.equips.has("EQP_001"), "equip drag success -> ui_click", str(_log_copy()))
	# 右键开信息弹窗
	await _ui_clear(vp)
	_vp_click(vp, _unit_screen(b, knight), MOUSE_BUTTON_RIGHT)
	_check(_log_is(["ui_click"]) and b._info_panel.visible, "open info panel -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	if not b._info_equip_rects.is_empty():
		var er: Dictionary = b._info_equip_rects[0]
		_vp_click(vp, (er["rect"] as Rect2).get_center())
		_check(_log_is(["ui_click"]) and not knight.equips.has("EQP_001"), "unequip from info -> ui_click", str(_log_copy()))
	else:
		_check(false, "info equip rect present")
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	_check(_log_is(["ui_click"]) and not b._info_panel.visible, "close info with Esc -> ui_click", str(_log_copy()))
	# 点外面关闭信息弹窗
	await _ui_clear(vp)
	_vp_click(vp, _unit_screen(b, knight), MOUSE_BUTTON_RIGHT)
	await _ui_clear(vp)
	_vp_click(vp, Vector2(955, 535))
	_check(_log_is(["ui_click"]) and not b._info_panel.visible, "close info by outside click -> ui_click", str(_log_copy()))
	# 装备穿不上：拖到空白处
	b._run.inventory.clear()
	b._run.inventory.append("EQP_001")
	await _ui_clear(vp)
	_vp_drag(vp, _inv_cell(b, "EQP_001"), Vector2(955, 535))
	_check(_log_is(["ui_error"]), "equip drag to invalid target -> ui_error", str(_log_copy()))

	# 锻造：打开/关闭 ui_click、刷新 ui_reroll、成功 ui_buy、失败 ui_error
	b._run.inventory.clear()
	b._run.inventory.append("EQP_001")
	b._run.inventory.append("EQP_006")
	b._run.gold = 1000
	await _ui_clear(vp)
	_vp_click(vp, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	_check(_log_is(["ui_click"]) and b._forge_open, "open forge -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, _inv_cell(b, "EQP_006"))
	_check(_log_is([]) and b._forge_panel.material_ids() == ["EQP_001", "EQP_006"],
		"click second material adds silently", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, ForgePanel960.REFRESH_RECT.get_center())
	_check(_log_is(["ui_reroll"]) and b._forge_open, "refresh forge -> ui_reroll", str(_log_copy()))
	# 锻造面板开着时 HUD 商店卡不响悬停音
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, b._shop_card_rect(4).get_center())
	await _wait(2)
	_check(_log_is([]), "forge open suppresses HUD hover", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b._forge_panel.candidate_rect(0).get_center())
	_check(_log_is(["ui_click"]) and b._forge_panel.selected_id() != "",
		"select forge candidate -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, ForgePanel960.CONFIRM_RECT.get_center())
	_check(_log_is(["ui_buy"]) and b._forge_open, "forge success -> ui_buy", str(_log_copy()))
	if b._forge_open:
		b._close_forge()
	# 失败：金币不足（候选照样能看，确认时拒绝）
	b._run.inventory.clear()
	b._run.inventory.append("EQP_001")
	b._run.inventory.append("EQP_006")
	b._run.gold = 1000
	await _ui_clear(vp)
	_vp_click(vp, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	await _ui_clear(vp)
	_vp_click(vp, _inv_cell(b, "EQP_006"))
	await _ui_clear(vp)
	_vp_click(vp, b._forge_panel.candidate_rect(0).get_center())
	await _ui_clear(vp)
	b._run.gold = 0
	_vp_click(vp, ForgePanel960.CONFIRM_RECT.get_center())
	_check(_log_is(["ui_error"]) and b._forge_open, "forge failure -> ui_error", str(_log_copy()))
	b._run.gold = 1000
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	_check(_log_is(["ui_click"]) and not b._forge_open, "close forge with Esc -> ui_click", str(_log_copy()))
	# 点外面关闭锻造面板
	await _ui_clear(vp)
	_vp_click(vp, _inv_cell(b, "EQP_001"), MOUSE_BUTTON_RIGHT)
	await _ui_clear(vp)
	_vp_click(vp, Vector2(955, 535))
	_check(_log_is(["ui_click"]) and not b._forge_open, "close forge by outside click -> ui_click", str(_log_copy()))

	# 移动 / 交换 / 上阵 / 下阵成功 ui_click
	_clear_bench(b)
	_put_bench_card(b, 0, "CH_002")
	var board_unit: BattleUnit = null
	for u: BattleUnit in b._units:
		if u.side == 0 and u.id == "CH_001":
			board_unit = u
			break
	await _ui_clear(vp)
	_vp_drag(vp, _unit_screen(b, board_unit), b._proj.cell_center(Vector2i(3, 1)))
	_check(_log_is(["ui_click"]), "move board unit -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_drag(vp, b._proj.cell_center(Vector2i(3, 1)), _bench_center(1))
	_check(_log_is(["ui_click"]), "board unit to bench -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_drag(vp, _bench_center(0), b._proj.cell_center(Vector2i(2, 1)))
	_check(_log_is(["ui_click"]), "bench unit deploy -> ui_click", str(_log_copy()))
	# 交换：棋盘两名单位
	var unit_a: BattleUnit = b._player_unit_at_cell(Vector2i(2, 1))
	await _ui_clear(vp)
	if unit_a != null:
		_vp_drag(vp, _unit_screen(b, unit_a), b._proj.cell_center(Vector2i(3, 1)))
		_check(_log_is(["ui_click"]), "swap board units -> ui_click", str(_log_copy()))
	else:
		_check(false, "setup: unit for board swap")
	# 拖动取消不响
	_put_bench_card(b, 0, "CH_002")
	await _ui_clear(vp)
	_vp_button(vp, _bench_center(0), true)
	_vp_motion(vp, Vector2(400, 300))
	_vp_button(vp, Vector2(400, 300), true, MOUSE_BUTTON_RIGHT)
	_vp_button(vp, Vector2(400, 300), false, MOUSE_BUTTON_RIGHT)
	_check(_log_is([]) and not b._drag.is_pressed(), "drag cancel -> silent", str(_log_copy()))

	# Esc 菜单：打开 / 关闭 / 两个按钮 / 悬停
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	_check(_log_is(["ui_click"]) and b._pause_menu.is_open() and paused,
		"open Esc menu -> ui_click (paused)", str(_log_copy()))
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, b._pause_menu.CONTINUE_RECT.get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover Esc menu button (paused) -> ui_hover", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b._pause_menu.CONTINUE_RECT.get_center())
	_check(_log_is(["ui_click"]) and not b._pause_menu.is_open() and not paused,
		"pause continue -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	_check(_log_is(["ui_click"]) and not b._pause_menu.is_open() and not paused,
		"close Esc menu with Esc -> ui_click", str(_log_copy()))
	# 回主菜单按钮
	var exited := [false]
	b.exit_to_menu.connect(func() -> void: exited[0] = true)
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	await _ui_clear(vp)
	_vp_click(vp, b._pause_menu.MENU_RECT.get_center())
	_check(_log_is(["ui_click"]) and exited[0] and not b._pause_menu.is_open() and not paused,
		"pause menu button -> ui_click", str(_log_copy()))

	# 程序自己关面板不响：开信息弹窗后点开战 -> 只有 battle_start
	await _ui_clear(vp)
	_vp_click(vp, _unit_screen(b, knight), MOUSE_BUTTON_RIGHT)
	await _ui_clear(vp)
	_vp_click(vp, b.SHOP_START_BTN.get_center())
	if b._tick_timer != null:
		b._tick_timer.stop()
	_check(_log_is(["battle_start"]) and b._run.is_battle(),
		"start battle closes info silently + battle_start", str(_log_copy()))
	# 结算点一下继续 -> ui_click
	b._finish_battle(false)
	await _ui_clear(vp)
	_vp_click(vp, Vector2(480, 250))
	_check(_log_is(["ui_click"]), "click settle to continue -> ui_click", str(_log_copy()))

	# 结局画面：两个按钮 + R 键
	await _ui_clear(vp)
	b._run.defeated = true
	b._run.phase = RunState.Phase.GAME_OVER
	b._open_run_end()
	await _wait(2)
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, b._run_end.button_rect().get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover end button -> ui_hover", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b._run_end.button_rect().get_center())
	_check(_log_is(["ui_click"]) and not b._run_end.is_open(), "end restart button -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	b._run.defeated = true
	b._run.phase = RunState.Phase.GAME_OVER
	b._open_run_end()
	await _wait(2)
	await _ui_clear(vp)
	_vp_click(vp, b._run_end.menu_button_rect().get_center())
	_check(_log_is(["ui_click"]), "end menu button -> ui_click", str(_log_copy()))
	await _ui_clear(vp)
	b._open_run_end()
	await _wait(2)
	await _ui_clear(vp)
	_vp_key(vp, KEY_R)
	_check(_log_is(["ui_click"]) and not b._run_end.is_open(), "end R key -> ui_click", str(_log_copy()))

	await _free_vp(vp)


# ---------------------------------------------------------------------------
# 8. 读档 / 暂停
# ---------------------------------------------------------------------------

func _test_resume_and_pause() -> void:
	_sfx.call("load_settings", SETTINGS_TEST)
	_sfx.call("set_enabled", true)
	var packed := load(BATTLE_PATH) as PackedScene
	# 战斗中读档 -> 一声 battle_start
	var st := RunState.new()
	st.start_flow(12345)
	st.choose_option(0)
	st.begin_battle()
	await _clear_log()
	var b := packed.instantiate() as Node2D
	b.run_flow = true
	b.pause_sim = true
	b.save_path = ""
	b.resume_data = st.to_dict()
	root.add_child(b)
	if b._tick_timer != null:
		b._tick_timer.stop()
	await _wait(2)
	_check(_log_is(["battle_start"]), "battle resume -> exactly one battle_start", str(_log_copy()))
	b.queue_free()
	await _wait(2)

	# 结算读档 -> 不响胜负
	var st2 := RunState.new()
	st2.start_flow(12345)
	st2.choose_option(0)
	st2.begin_battle()
	st2.settle_round(true, "battle")
	await _clear_log()
	var b2 := packed.instantiate() as Node2D
	b2.run_flow = true
	b2.pause_sim = true
	b2.save_path = ""
	b2.resume_data = st2.to_dict()
	root.add_child(b2)
	if b2._tick_timer != null:
		b2._tick_timer.stop()
	await _wait(2)
	var log2 := _log_copy()
	_check(not log2.has("victory") and not log2.has("defeat") and log2.is_empty(),
		"settle resume plays no victory/defeat", str(log2))
	b2.queue_free()
	await _wait(2)

	# 暂停时 Esc 菜单按钮仍有记录；Sfx 节点是 ALWAYS
	_check(int(_sfx.get("process_mode")) == int(Node.PROCESS_MODE_ALWAYS),
		"Sfx process_mode is ALWAYS")
	var vp := await _new_vp()
	var b3 := packed.instantiate() as Node2D
	b3.run_flow = true
	b3.debug_run_seed = "12345"
	b3.pause_sim = true
	b3.save_path = ""
	vp.add_child(b3)
	await _wait(4)
	if b3._tick_timer != null:
		b3._tick_timer.stop()
	await _ui_clear(vp)
	_vp_key(vp, KEY_ESCAPE)
	_check(b3._pause_menu.is_open() and paused and _log_is(["ui_click"]),
		"pause menu opens and pauses tree", str(_log_copy()))
	await _ui_clear(vp)
	_vp_click(vp, b3._pause_menu.CONTINUE_RECT.get_center())
	_check(_log_is(["ui_click"]) and not b3._pause_menu.is_open() and not paused,
		"button click while paused still recorded", str(_log_copy()))
	await _free_vp(vp)


# ---------------------------------------------------------------------------
# 9. 主菜单声音开关 / 确认框 / 灰继续
# ---------------------------------------------------------------------------

func _new_main_vp(vp: SubViewport, save_path: String) -> Node2D:
	var packed := load(MAIN_PATH) as PackedScene
	var main := packed.instantiate() as Node2D
	main.save_path = save_path
	vp.add_child(main)
	return main


func _test_main_menu() -> void:
	_remove_file(SETTINGS_TEST)
	RunSave.clear(MENU_SAVE)
	_sfx.call("load_settings", SETTINGS_TEST)
	_sfx.call("set_enabled", true)
	var vp := await _new_vp()

	# 无存档：继续灰掉 -> ui_error；声音开关关不响、开 ui_click；新开局 ui_click
	var main := _new_main_vp(vp, MENU_SAVE)
	await _wait(4)
	var menu: MainMenu960 = main._menu
	_check(menu != null and menu.visible and menu.status == RunSave.Status.NONE, "main menu no-save shown")
	# 悬停
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, menu.sound_rect().get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "hover main menu sound switch -> ui_hover", str(_log_copy()))
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, menu.continue_rect().get_center())
	await _wait(2)
	_check(_log_is([]), "hover disabled continue -> silent", str(_log_copy()))
	# 灰继续
	await _ui_clear(vp)
	_vp_click(vp, menu.continue_rect().get_center())
	_check(_log_is(["ui_error"]) and menu.visible, "click disabled continue -> ui_error", str(_log_copy()))
	# 声音关：不响且静音
	await _ui_clear(vp)
	_vp_click(vp, menu.sound_rect().get_center())
	_check(_log_is([]) and not bool(_sfx.get("enabled")), "sound off -> silent + disabled", str(_log_copy()))
	# 声音开：ui_click
	await _ui_clear(vp)
	_vp_click(vp, menu.sound_rect().get_center())
	_check(_log_is(["ui_click"]) and bool(_sfx.get("enabled")), "sound on -> ui_click", str(_log_copy()))
	var cfg := ConfigFile.new()
	_check(cfg.load(SETTINGS_TEST) == OK and bool(cfg.get_value("audio", "sfx_on", false)),
		"sound switch persisted to settings.cfg")
	# 新开局
	await _ui_clear(vp)
	_vp_click(vp, menu.new_game_rect().get_center())
	_check(_log_is(["ui_click"]) and main._battle != null and not menu.visible,
		"new game (no save) -> ui_click + battle", str(_log_copy()))
	main.queue_free()
	await _wait(3)

	# 有存档：继续 / 新开局确认框 / 确认框开着点不到声音开关 / 确认 / 取消
	var st := RunState.new()
	st.start_flow(12345)
	st.choose_option(0)
	RunSave.write(st, MENU_SAVE)
	var main2 := _new_main_vp(vp, MENU_SAVE)
	await _wait(4)
	var menu2: MainMenu960 = main2._menu
	_check(menu2.status == RunSave.Status.OK, "main menu save status OK")
	# 继续
	await _ui_clear(vp)
	_vp_click(vp, menu2.continue_rect().get_center())
	_check(_log_is(["ui_click"]) and main2._battle != null, "continue -> ui_click + battle", str(_log_copy()))
	main2.queue_free()
	await _wait(3)

	var main3 := _new_main_vp(vp, MENU_SAVE)
	await _wait(4)
	var menu3: MainMenu960 = main3._menu
	# 新开局 -> 确认框
	await _ui_clear(vp)
	_vp_click(vp, menu3.new_game_rect().get_center())
	_check(_log_is(["ui_click"]) and menu3.is_confirm_open(), "new game with save -> confirm + ui_click", str(_log_copy()))
	# 确认框开着：点不到声音开关；底下的按钮也不悬停
	var enabled_before := bool(_sfx.get("enabled"))
	await _ui_clear(vp)
	_vp_click(vp, menu3.sound_rect().get_center())
	_check(_log_is([]) and bool(_sfx.get("enabled")) == enabled_before and menu3.is_confirm_open(),
		"confirm open blocks sound switch click", str(_log_copy()))
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, menu3.sound_rect().get_center())
	await _wait(2)
	_check(_log_is([]), "confirm open blocks underlying hover", str(_log_copy()))
	await _ui_clear(vp)
	await _wait_ms(70)
	_vp_motion(vp, menu3.confirm_ok_rect().get_center())
	await _wait(2)
	_check(_log_is(["ui_hover"]), "confirm button hover -> ui_hover", str(_log_copy()))
	# 取消
	await _ui_clear(vp)
	_vp_click(vp, menu3.confirm_cancel_rect().get_center())
	_check(_log_is(["ui_click"]) and not menu3.is_confirm_open(), "confirm cancel -> ui_click", str(_log_copy()))
	# 再开确认 -> 确认
	await _ui_clear(vp)
	_vp_click(vp, menu3.new_game_rect().get_center())
	await _ui_clear(vp)
	_vp_click(vp, menu3.confirm_ok_rect().get_center())
	_check(_log_is(["ui_click"]) and not menu3.is_confirm_open() and main3._battle != null,
		"confirm ok -> ui_click + new battle", str(_log_copy()))
	main3.queue_free()
	await _wait(3)
	RunSave.clear(MENU_SAVE)
	await _free_vp(vp)


func _test_quit_silent_last() -> void:
	_sfx.call("load_settings", SETTINGS_TEST)
	_sfx.call("set_enabled", true)
	_remove_file(MENU_SAVE)
	var vp := await _new_vp()
	var main := _new_main_vp(vp, MENU_SAVE)
	await _wait(4)
	var menu: MainMenu960 = main._menu
	await _ui_clear(vp)
	_vp_click(vp, menu.quit_rect().get_center())
	_check(_log_is([]), "quit button -> silent", str(_log_copy()))
