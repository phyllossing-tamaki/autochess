# -*- coding: utf-8 -*-
## 商店购买 / 拖动 / 出售交互测试（直接派发输入事件，不依赖真实鼠标）。
## godot --headless --path . -s res://scripts/dev/test_shop_interaction.gd
extends SceneTree

var _fail := 0
var _pass := 0
var _frames := 0
var _scene: Node


func _initialize() -> void:
	var packed := load("res://scenes/battle/battle_960.tscn") as PackedScene
	if packed == null:
		push_error("battle_960.tscn 加载失败")
		quit(1)
		return
	_scene = packed.instantiate()
	_scene.pause_sim = true
	root.add_child(_scene)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _mouse(pos: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	_scene._unhandled_input(ev)


func _motion(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	_scene._unhandled_input(ev)


func _click(pos: Vector2) -> void:
	_mouse(pos, true)
	_mouse(pos, false)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	_motion(from + Vector2(12, 0))
	_motion(to)
	_mouse(to, false)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false

	var bench: Array = _scene._run.bench
	var units: Array = _scene._units
	_check(bench.size() == 9, "bench has 9 slots")
	_check(_scene._run.gold == 50, "start gold 50")
	_check(_scene._card_by_id.size() == 41, "shop pool has 41 characters")
	_check(_scene._shop_pool.size() == 41, "shop pool built from data")
	_check(_scene._card_by_id.has("CH_012"), "data-only card CH_012 registered")
	var all_tex := true
	for card: Dictionary in _scene._card_by_id.values():
		if _scene._shop_textures.get(String(card["tex"]), null) == null:
			all_tex = false
	_check(all_tex, "all 41 shop textures load")
	# 后续交互测试不关心经济限制，直接给足金币；等级拉满避免人口拦截
	_scene._run.gold = 10000
	_scene._run.level = 6
	# 固定随机种子，避免随机商店刷出多张同名卡触发三合干扰商店交互测试
	_scene._run.rng.seed = 20261226
	_scene._roll_shop(true)

	# 1) 点击购买：扣钱 + 进最左侧空备战席
	var gold0: int = _scene._run.gold
	var card0: Dictionary = _scene._run.shop[0]
	_click(_scene._shop_card_rect(0).get_center())
	_check(bench[0] != null, "click buy puts unit in bench 0")
	_check(_scene._bench_unit_at_screen(Vector2(192 + 32, 384 + 32)) != null,
		"bench unit can be hit for info")
	_check(_scene._run.gold == gold0 - int(card0["cost"]), "click buy deducts gold")
	_check(bool(_scene._run.shop[0].get("sold", false)), "bought card marked sold")

	# 已售卡再点不应重复购买
	var gold1: int = _scene._run.gold
	_click(_scene._shop_card_rect(0).get_center())
	_check(_scene._run.gold == gold1, "sold card cannot be bought again")

	# 2) 拖动商店卡到棋盘：直接购买并上阵
	var gold2: int = _scene._run.gold
	var card1: Dictionary = _scene._run.shop[1]
	var n0: int = units.size()
	var cell := Vector2i(6, 0)
	var cell_pos: Vector2 = _scene._proj.cell_center(cell)
	_drag(_scene._shop_card_rect(1).get_center(), cell_pos)
	_check(_scene._run.gold == gold2 - int(card1["cost"]), "drag buy deducts gold")
	_check(units.size() == n0 + 1, "drag buy spawns board unit")
	var found := false
	for u in units:
		if u.x == cell.x and u.y == cell.y:
			found = true
			break
	_check(found, "drag buy places unit on target cell")

	# 3) 备战席 -> 棋盘
	var bench_unit = bench[0]["unit"]
	var target := Vector2i(7, 0)
	var target_pos: Vector2 = _scene._proj.cell_center(target)
	_drag(Vector2(192 + 32, 384 + 32), target_pos)
	_check(bench[0] == null, "bench slot cleared after deploy")
	_check(units.has(bench_unit), "bench unit joins board")

	# 3b) 棋盘 -> 备战席 -> 回棋盘（双向互拖）
	_drag(target_pos, Vector2(192 + 64 + 32, 384 + 32))
	_check(bench[1] != null and not units.has(bench_unit), "board unit drops back to bench")
	_drag(Vector2(192 + 64 + 32, 384 + 32), target_pos)
	_check(bench[1] == null and units.has(bench_unit), "bench unit redeploys to board")

	# 4) 棋盘单位拖到商店 = 出售
	var gold3: int = _scene._run.gold
	var n1: int = units.size()
	var shop_center: Vector2 = _scene.SHOP_RECT.get_center()
	var sold_refund: int = Economy.sell_refund(_scene._unit_cost(bench_unit), maxi(1, bench_unit.star))
	_drag(target_pos, shop_center)
	_check(_scene._run.gold == gold3 + sold_refund, "drag to shop refunds cost")
	_check(units.size() == n1 - 1, "sold unit removed from board")

	# 5) 备战席单位拖到商店 = 出售
	_click(_scene._shop_card_rect(2).get_center())
	_check(bench[0] != null, "second click buy lands in bench 0")
	var gold4: int = _scene._run.gold
	var bench_cost: int = int(bench[0]["cost"])
	var bench_refund: int = Economy.sell_refund(bench_cost, maxi(1, bench[0]["unit"].star))
	_drag(Vector2(192 + 32, 384 + 32), shop_center)
	_check(bench[0] == null, "bench unit sold by dragging to shop")
	_check(_scene._run.gold == gold4 + bench_refund, "bench sell refunds cost")

	# 6) 拖动中右键取消：不扣钱、单位留在原位
	_click(_scene._shop_card_rect(3).get_center())
	var keep = bench[0]
	var gold5: int = _scene._run.gold
	_mouse(Vector2(192 + 32, 384 + 32), true)
	_motion(Vector2(300, 500))
	_mouse(Vector2(300, 500), true, MOUSE_BUTTON_RIGHT)
	_check(bench[0] == keep, "right click cancels drag")
	_check(_scene._run.gold == gold5, "cancel does not change gold")
	_check(not _scene._drag.is_pressed(), "cancel clears drag state")

	# 7) E 键出售（直接调用命中处，headless 无真实鼠标）
	var gold6: int = _scene._run.gold
	var keep_refund: int = Economy.sell_refund(int(keep["cost"]), maxi(1, keep["unit"].star))
	_scene._sell_at(Vector2(192 + 32, 384 + 32))
	_check(bench[0] == null, "E sell clears bench unit")
	_check(_scene._run.gold == gold6 + keep_refund, "E sell refunds cost")

	print("shop interaction: %d passed, %d failed" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
	return true
