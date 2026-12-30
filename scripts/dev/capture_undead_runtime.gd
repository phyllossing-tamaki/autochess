# -*- coding: utf-8 -*-
## 亡者行军阶段二验收截图（960×540 原尺寸，5 张）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_undead_runtime.gd -- --bd=undead --foe-scale=2.5
extends SceneTree

const OUT_DIR := "res://docs/_local/undead_runtime"

var _vp: SubViewport
var _scene: Node
var _out := ""


func _initialize() -> void:
	_out = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(_out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = (load("res://scenes/battle/battle_960.tscn") as PackedScene).instantiate()
	_scene.pause_sim = true
	_vp.add_child(_scene)
	_scene.get_node("BoardView").process_mode = Node.PROCESS_MODE_DISABLED
	_run()


func _hover(p: Vector2) -> void:
	_scene._hud.set_process(false)
	_scene._hud._last_mouse = p
	_scene._hud.queue_redraw()


func _shot(file_name: String) -> void:
	_scene._update_visuals()
	_scene._hud.queue_redraw()
	for _i: int in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join(file_name))
	print("[capture_undead] %s size=%s" % [file_name, str(img.get_size())])


func _player_unit(id: String) -> BattleUnit:
	for u: BattleUnit in _scene._units:
		if u.side == 0 and u.id == id:
			return u
	return null


func _run() -> void:
	for _i: int in 5:
		await process_frame
	var run: RunState = _scene._run
	var target := _player_unit("CH_028")
	if target == null:
		for u: BattleUnit in _scene._units:
			if u.side == 0:
				target = u
				break
	# 1) 准备阶段
	_hover(Vector2.INF)
	await _shot("1_prepare.png")
	# 2) 穿好装备的单位信息
	if target != null:
		for eqp_id: String in ["EQP_013", "EQP_017", "EQP_001"]:
			_scene._run.equip(target, eqp_id, _scene._units)
		_scene._open_info(target)
		_scene._info_panel.position = Vector2(300, 72)
		_scene._refresh_info()
	_hover(Vector2.INF)
	await _shot("2_unit_info.png")
	_scene._close_info()
	# 3) 锻造面板
	_scene._open_forge("EQP_001")
	_scene._forge_panel.add_material("EQP_001")
	_scene._forge_panel._last_mouse = _scene._forge_panel.candidate_rect(0).get_center()
	_scene._forge_panel.queue_redraw()
	await _shot("3_forge_panel.png")
	_scene._close_forge()
	_hover(Vector2.INF)
	# 4) 战斗中（等待复生残影 + 魂火数）
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	var found := false
	var ticks := 0
	while run.is_battle() and ticks < 240:
		_scene._on_tick()
		ticks += 1
		if int(_scene.sim.ashes[0]) > 0:
			for u: BattleUnit in _scene._units:
				if u.side == 0 and not u.is_alive() and _scene.sim.will_return(u):
					found = true
					break
		if found:
			break
	if not found and run.is_battle():
		# 保底：触发一次真实阵亡（规则会排复生队列并加魂火），便于截到残影
		for u: BattleUnit in _scene._units:
			if u.side == 0 and u.is_alive():
				_scene.sim.deal_damage(null, u, 999999)
				break
		_scene._update_visuals()
	_hover(Vector2.INF)
	await _shot("4_battle.png")
	print("[capture_undead] battle tick=%d ashes=%d" % [int(_scene.sim.tick), int(_scene.sim.ashes[0])])
	# 5) 结算
	var guard := 0
	while run.is_battle() and guard < 1500:
		_scene._on_tick()
		guard += 1
	await _shot("5_settle.png")
	print("[capture_undead] total battle tick=%d phase=%d" % [int(_scene.sim.tick), int(run.phase)])
	quit()
