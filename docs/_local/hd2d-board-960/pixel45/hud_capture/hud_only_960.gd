extends "res://scripts/scenes/battle_960.gd"
## 本地 HUD-only 子类（不改主工程）：固定 RNG、停止 tick、隐藏 BoardView/Units，
## 只绘制 HUD 面板（不含旧正交棋盘白框 / 单位影子 / aura / 拖拽），用于干净 matte 采集。

func _ready() -> void:
	_run.rng.seed = 20261225
	super._ready()
	if _tick_timer != null:
		_tick_timer.stop()
	if _hint_timer != null:
		_hint_timer.stop()
	_hint_text = ""
	var bv := get_node_or_null("BoardView")
	if bv != null:
		bv.visible = false
		bv.process_mode = Node.PROCESS_MODE_DISABLED
	var units := get_node_or_null("Units")
	if units != null:
		units.visible = false
		units.process_mode = Node.PROCESS_MODE_DISABLED


func _draw() -> void:
	_draw_hud_only()
	_draw_boss_panel()


func _draw_hud_only() -> void:
	_panel(TOP_RECT, "TOP HUD")
	var xp_text := "满级" if _run.level >= Economy.LEVEL_MAX else "%d/%d" % [_run.exp, _run.xp_to_next_level()]
	draw_string(UI_FONT, Vector2(20, 44),
		"回合 %d    等级 %d (%s)    人口 %d/%d    保险 %d    金币 %d" % [
			_run.round_num, _run.level, xp_text,
			_board_population(), _run.population_cap(), _run.insurance, _run.gold],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.95, 0.98))
	_draw_synergy_panel()
	_draw_inventory_panel()
	_draw_right_panel()
	_draw_bench()
	_draw_shop()
	if _run.is_settle() or _run.is_game_over():
		_draw_settle_overlay()
