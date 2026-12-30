# -*- coding: utf-8 -*-
## 入口：有效 --bd 直接进旧试玩战场（不读不写存档）；否则显示主菜单。
extends Node2D

const BATTLE_SCENE := preload("res://scenes/battle/battle_960.tscn")
const BATTLE_SCRIPT := preload("res://scripts/scenes/battle_960.gd")
const DEFAULT_SKIN_PATH := "res://assets/ui/battle_ui_skin.tres"

## 测试可在 add_child 前设置；命令行 --save-path= 优先。
var save_path: String = ""

## 主菜单的 PixelCanvas960.setup(self) 需要这两个字段。
var _skin: BattleUiSkin
var _run: RunState
var _menu: MainMenu960
var _battle: Node2D


func _ready() -> void:
	var bd := ""
	for arg: Variant in OS.get_cmdline_user_args():
		var s := str(arg).strip_edges()
		if s.begins_with("--bd="):
			bd = s.trim_prefix("--bd=").strip_edges()
		elif s.begins_with("--save-path="):
			var p := s.trim_prefix("--save-path=").strip_edges()
			if p != "":
				save_path = p
	if BATTLE_SCRIPT.TRIAL_IDS.has(bd):
		var trial := BATTLE_SCENE.instantiate() as Node2D
		add_child(trial)
		return
	if save_path == "":
		save_path = RunSave.DEFAULT_PATH
	_skin = load(DEFAULT_SKIN_PATH) as BattleUiSkin
	_run = RunState.new()
	_show_menu()


func _show_menu() -> void:
	if _menu == null:
		_menu = MainMenu960.new()
		_menu.name = "MainMenu"
		add_child(_menu)
		_menu.setup(self)
	_menu.visible = true
	_menu.set_process(true)
	_menu.refresh()


func start_new() -> void:
	_open_battle({})


func continue_run() -> void:
	var res := RunSave.read(save_path)
	if int(res.get("status", RunSave.Status.NONE)) != RunSave.Status.OK:
		if _menu != null:
			_menu.refresh()
			_menu.set_hint(RunFlowText.MENU_LOAD_FAIL)
		return
	_open_battle(res.get("data", {}) as Dictionary)


func _open_battle(resume_data: Dictionary) -> void:
	if _battle != null and is_instance_valid(_battle):
		return
	if _menu != null:
		_menu.visible = false
		_menu.set_process(false)
	var b := BATTLE_SCENE.instantiate() as Node2D
	b.run_flow = true
	b.save_path = save_path
	b.map_intro = true
	if not resume_data.is_empty():
		b.resume_data = resume_data
	b.exit_to_menu.connect(back_to_menu)
	_battle = b
	add_child(b)


## 释放战场（queue_free），重新读存档状态并显示主菜单。
func back_to_menu() -> void:
	get_tree().paused = false
	if _battle != null:
		if is_instance_valid(_battle):
			_battle.visible = false
			_battle.queue_free()
		_battle = null
	if _menu == null:
		_show_menu()
		return
	_menu.visible = true
	_menu.set_process(true)
	_menu.refresh()
