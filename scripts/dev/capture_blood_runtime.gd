# -*- coding: utf-8 -*-
## C3 血契试玩入口验收截图（非 headless，SubViewport 960×540 原生输出）。
## 运行：godot --path . --resolution 960x540 -s res://scripts/dev/capture_blood_runtime.gd -- --bd=curse
## 也支持 --bd=blood；输出到 docs/_local/blood_shots。
extends SceneTree

const OUT_DIR := "res://docs/_local/blood_shots"

var _vp: SubViewport
var _scene: Node
var _out := ""
var _bd := "curse"


func _initialize() -> void:
	for arg: Variant in OS.get_cmdline_user_args():
		var s := str(arg).strip_edges()
		if s.begins_with("--bd="):
			_bd = s.trim_prefix("--bd=").strip_edges()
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


func _hover_synergy(trait_name: String) -> void:
	var rows: Array = _scene._hud._synergy_rows()
	var idx := -1
	for i: int in rows.size():
		if str((rows[i] as Dictionary).get("name", "")) == trait_name:
			idx = i
			break
	if idx < 0:
		print("[capture_blood] synergy not found: %s" % trait_name)
		return
	var sr: Rect2 = _scene._hud._synergy_rect(rows.size())
	var p := Vector2(sr.position.x + 42.0, sr.position.y + 22.0 + idx * _scene._hud.SYNERGY_ROW + 9.0)
	_hover(p)
	_scene._board_view.hover_cell = Vector2i(-1, -1)


func _shot(file_name: String) -> void:
	_scene._update_visuals()
	_scene.queue_redraw()
	_scene._hud.queue_redraw()
	for _i: int in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join(file_name))
	print("[capture_blood] %s %s" % [file_name, str(img.get_size())])


func _step() -> void:
	_scene._on_tick()
	_scene._hud._tick_feedback(0.0)


func _enemy_units() -> Array:
	var out: Array = []
	for u: BattleUnit in _scene._units:
		if u != null and u.side == 1:
			out.append(u)
	return out


func _run() -> void:
	for _i: int in 6:
		await process_frame
	_hover(Vector2.INF)
	if _bd != "blood":
		await _run_curse()
	else:
		await _run_blood()
	quit()


func _run_curse() -> void:
	await _shot("curse_prepare.png")
	_hover_synergy("恶魔")
	await _shot("hover_demon.png")
	_hover_synergy("术士")
	await _shot("hover_warlock.png")
	_hover(Vector2.INF)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._hud._tick_feedback(0.0)
	var got_stacks := false
	var got_explode := false
	var got_transfer := false
	var prev_cast3 := 0
	var cast_pending3 := false
	var prev_alive := _enemy_units().size()
	for _step_i: int in 320:
		if not _scene._run.is_battle():
			break
		var before_infos: Array = []
		for u: BattleUnit in _enemy_units():
			if u.is_alive():
				before_infos.append([u, _scene._curse_stacks(u), u.footprint])
		_step()
		if not _scene._run.is_battle():
			break
		var enemies := _enemy_units()
		var max_stacks := 0
		var cursed_living := 0
		var any_living := 0
		for u: BattleUnit in enemies:
			if not u.is_alive():
				continue
			any_living += 1
			var c: int = _scene._curse_stacks(u)
			if c > 0:
				cursed_living += 1
			if c > max_stacks:
				max_stacks = c
		if not got_stacks and max_stacks >= 4 and cursed_living >= 2:
			await _shot("curse_stacks.png")
			got_stacks = true
		var caster3: BattleUnit = null
		for u: BattleUnit in _scene._units:
			if u != null and u.side == 0 and u.id == "CH_033":
				caster3 = u
				break
		if caster3 != null:
			if caster3.cast_seq > prev_cast3:
				cast_pending3 = true
				prev_cast3 = caster3.cast_seq
			elif cast_pending3 and caster3.state != BattleUnit.State.CAST:
				if not got_explode:
					await _shot("curse_explode.png")
					got_explode = true
				cast_pending3 = false
		if not got_transfer:
			var big_died := false
			for info: Array in before_infos:
				var eu: BattleUnit = info[0]
				if int(info[2]) > 1 and int(info[1]) > 0 and not eu.is_alive():
					big_died = true
					break
			if big_died and any_living > 0 and cursed_living > 0:
				await _shot("curse_transfer.png")
				got_transfer = true
		prev_alive = any_living
		if got_stacks and got_explode and got_transfer:
			break
	print("[capture_blood] curse ticks=%d stacks=%s explode=%s transfer=%s" % [
		int(_scene.sim.tick), str(got_stacks), str(got_explode), str(got_transfer)])


func _run_blood() -> void:
	await _shot("blood_prepare.png")
	_hover(Vector2.INF)
	_scene._on_start_battle()
	_scene._tick_timer.stop()
	_scene._hud._tick_feedback(0.0)
	var got_float := false
	var got_immolate := false
	var got_both := false
	var prev_cast_pyra := 0
	var cast_pending_pyra := false
	for _step_i: int in 320:
		if not _scene._run.is_battle():
			break
		_step()
		if not _scene._run.is_battle():
			break
		if not got_float and not _scene._hud._blood_floaters.is_empty():
			await _shot("blood_payment.png")
			got_float = true
		var pyra: BattleUnit = null
		for u: BattleUnit in _scene._units:
			if u != null and u.side == 0 and u.id == "CH_032":
				pyra = u
				break
		if pyra != null:
			if pyra.cast_seq > prev_cast_pyra:
				cast_pending_pyra = true
				prev_cast_pyra = pyra.cast_seq
			elif cast_pending_pyra and pyra.state != BattleUnit.State.CAST:
				if not got_immolate:
					await _shot("blood_immolate.png")
					got_immolate = true
				cast_pending_pyra = false
		if not got_both and int(_scene.sim.tick) >= 20:
			var top_cast: BattleUnit = null
			for u: BattleUnit in _scene._units:
				if u != null and u.side == 0 and u.id == "CH_016" and u.is_alive():
					top_cast = u
					break
			if top_cast != null:
				# 只做一次 +N / -N 同时显示的排版核对（不改战斗数值）
				_scene._hud.reset_feedback()
				_scene._hud.add_hp_float(top_cast, 16)
				_scene._hud.add_blood_float(top_cast, 17)
				await _shot("blood_float_both.png")
				_scene._hud._hp_floaters.erase(top_cast)
				_scene._hud._blood_floaters.erase(top_cast)
				got_both = true
		if got_float and got_immolate and got_both:
			break
	print("[capture_blood] blood ticks=%d float=%s immolate=%s both=%s" % [
		int(_scene.sim.tick), str(got_float), str(got_immolate), str(got_both)])
