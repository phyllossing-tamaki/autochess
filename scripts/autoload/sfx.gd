# -*- coding: utf-8 -*-
## 全局音效（autoload，注册名 Sfx）：独立 SFX 声道 + 限幅器 + 12 个播放器轮流用。
## 无窗口时只记账不加载音频；开关存在 settings.cfg（不属于某一局存档）。
extends Node

signal requested(id: String)

const BUS_NAME := "SFX"
const SFX_DIR := "res://assets/audio/sfx/"
const MANIFEST_PATH := "res://assets/audio/sfx/manifest.json"
const DEFAULT_SETTINGS_PATH := "user://settings.cfg"
const PLAYER_COUNT := 12
const MAX_LOG := 256
const HOVER_MIN_MS := 60

const SFX_IDS: Array[String] = [
	"ui_click", "ui_hover", "ui_tab", "ui_buy", "ui_sell", "ui_reroll",
	"ui_lock", "ui_error", "ui_level_up",
	"attack_melee_01", "attack_melee_02", "attack_ranged",
	"hit_01", "hit_02", "hit_03", "crit", "cast", "death", "heal", "shield",
	"battle_start", "victory", "defeat", "boss_charge",
]

## 占位音量（素材峰值约 -1 dBFS，统一压低）。
const VOLUME_DB := {
	"ui_hover": -16.0,
	"ui_tab": -10.0,
	"ui_click": -10.0,
	"ui_buy": -8.0,
	"ui_sell": -8.0,
	"ui_reroll": -8.0,
	"ui_lock": -8.0,
	"ui_error": -8.0,
	"ui_level_up": -8.0,
	"attack_melee_01": -14.0,
	"attack_melee_02": -14.0,
	"attack_ranged": -14.0,
	"hit_01": -13.0,
	"hit_02": -13.0,
	"hit_03": -13.0,
	"crit": -9.0,
	"cast": -11.0,
	"death": -11.0,
	"heal": -13.0,
	"shield": -13.0,
	"battle_start": -6.0,
	"victory": -6.0,
	"defeat": -6.0,
	"boss_charge": -6.0,
}

var enabled: bool = true
var settings_path: String = ""
var log: Array[String] = []

var _headless: bool = false
var _players: Array[AudioStreamPlayer] = []
var _player_order: Array[int] = []
var _order_seq: int = 0
var _streams: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _last_variant: String = ""
var _ui_frame: int = -1
var _ui_frame_non_hover: bool = false
var _ui_frame_hover: bool = false
var _last_hover_ms: int = -1000
var _has_played: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	_rng.randomize()
	_ensure_bus()
	_build_players()
	if not _headless:
		_load_all_streams()
	settings_path = _cmdline_settings_path()
	if settings_path == "":
		if _headless:
			# headless 且没传 --settings-path：只在内存里，不读也不写。
			enabled = true
			_apply_enabled_state()
		else:
			load_settings(DEFAULT_SETTINGS_PATH)
	else:
		load_settings(settings_path)


func _exit_tree() -> void:
	stop_all()
	for p: AudioStreamPlayer in _players:
		if p != null and is_instance_valid(p):
			p.stream = null
	_streams.clear()
	# 窗口模式下给音频线程一点时间释放播放对象，避免退出泄漏提示。
	if not _headless and _has_played:
		OS.delay_msec(300)


func _cmdline_settings_path() -> String:
	for args: PackedStringArray in [OS.get_cmdline_user_args(), OS.get_cmdline_args()]:
		for raw: String in args:
			var s := raw.strip_edges()
			if s.begins_with("--settings-path="):
				var p := s.trim_prefix("--settings-path=").strip_edges()
				if p != "":
					return p
	return ""


func _ensure_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_NAME)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS_NAME)
		AudioServer.set_bus_send(idx, "Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectHardLimiter:
			has_limiter = true
			break
	if not has_limiter:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(idx, limiter)


func _build_players() -> void:
	for i in PLAYER_COUNT:
		var p := AudioStreamPlayer.new()
		p.name = "Player%d" % i
		p.bus = BUS_NAME
		add_child(p)
		_players.append(p)
		_player_order.append(0)


func _load_all_streams() -> void:
	for id: String in SFX_IDS:
		var stream := load(SFX_DIR + id + ".wav") as AudioStream
		if stream != null:
			_streams[id] = stream


func _record(id: String) -> void:
	log.append(id)
	if log.size() > MAX_LOG:
		log = log.slice(log.size() - MAX_LOG)
	requested.emit(id)


func play(id: String, pitch: float = 1.0) -> bool:
	if not VOLUME_DB.has(id):
		push_error("[Sfx] 未知音效 id: %s" % id)
		return false
	_record(id)
	if not enabled:
		return false
	if _headless:
		return false
	var stream: AudioStream = _streams.get(id, null)
	if stream == null:
		return false
	var pi := _pick_player()
	var player := _players[pi]
	player.stream = stream
	player.volume_db = float(VOLUME_DB[id])
	player.pitch_scale = maxf(0.01, pitch)
	_order_seq += 1
	_player_order[pi] = _order_seq
	player.play()
	_has_played = true
	return true


func play_variant(ids: Array[String]) -> bool:
	if ids.is_empty():
		return false
	var pick := ids[0]
	if ids.size() == 1:
		_last_variant = pick
		return play(pick)
	var pool: Array[String] = []
	for id: String in ids:
		if id != _last_variant:
			pool.append(id)
	if pool.is_empty():
		pool = ids.duplicate()
	pick = pool[_rng.randi_range(0, pool.size() - 1)]
	_last_variant = pick
	return play(pick)


func ui(id: String) -> bool:
	if not VOLUME_DB.has(id):
		return play(id)
	var frame := Engine.get_process_frames()
	if frame != _ui_frame:
		_ui_frame = frame
		_ui_frame_non_hover = false
		_ui_frame_hover = false
	if id == "ui_hover":
		if _ui_frame_non_hover or _ui_frame_hover:
			return false
		var now := Time.get_ticks_msec()
		if now - _last_hover_ms < HOVER_MIN_MS:
			return false
		_last_hover_ms = now
		_ui_frame_hover = true
		return play(id)
	if _ui_frame_non_hover:
		return false
	_ui_frame_non_hover = true
	return play(id)


func _pick_player() -> int:
	for i in _players.size():
		if not _players[i].playing:
			return i
	var best := 0
	var best_order := _player_order[0]
	for i in range(1, _players.size()):
		if _player_order[i] < best_order:
			best = i
			best_order = _player_order[i]
	return best


## 停止所有正在播放的音效（关闭开关 / 退出时用）。
func stop_all() -> void:
	for p: AudioStreamPlayer in _players:
		if p != null and is_instance_valid(p):
			p.stop()


func set_enabled(on: bool) -> bool:
	enabled = on
	_apply_enabled_state()
	_save_settings()
	return enabled


func toggle() -> bool:
	return set_enabled(not enabled)


func _apply_enabled_state() -> void:
	var idx := AudioServer.get_bus_index(BUS_NAME)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, not enabled)
	if not enabled:
		stop_all()


## 换设置文件位置并读取开关；path 为空 = 只在内存里（默认开）。
func load_settings(path: String) -> bool:
	settings_path = path
	if path == "":
		enabled = true
		_apply_enabled_state()
		return enabled
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		enabled = true
	else:
		var v: Variant = cfg.get_value("audio", "sfx_on", true)
		enabled = v if typeof(v) == TYPE_BOOL else true
	_apply_enabled_state()
	return enabled


func _save_settings() -> void:
	if settings_path == "":
		return
	var cfg := ConfigFile.new()
	# 先读旧文件，保留其它键；坏文件按空处理。
	cfg.load(settings_path)
	cfg.set_value("audio", "sfx_on", enabled)
	cfg.save(settings_path)
