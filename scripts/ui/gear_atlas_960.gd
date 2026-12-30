# -*- coding: utf-8 -*-
## 装备图鉴：左分类页签 + 图标滚动名单，右合成树 + 说明卡；不补图标，每格带名字。
class_name GearAtlas960
extends PixelCanvas960

const PANEL_RECT := Rect2(24, 16, 912, 508)
const LEFT_X := 32.0
const LEFT_W := 368.0
const RIGHT_X := 416.0
const RIGHT_W := 504.0
const DIVIDER_X := 404.0
const TITLE_POS := Vector2(32, 18)
const DOT_HINT_POS := Vector2(140, 28)
## 图鉴盖住整个商店，金币在标题行右侧另画一份。
const GOLD_POS := Vector2(330, 28)
const CLOSE_RECT := Rect2(900, 20, 24, 24)
const TAB_X0 := 32.0
const TAB_Y := 48.0
const TAB_W := 58.0
const TAB_H := 22.0
const TAB_GAP := 4.0
const LEFT_VIEW_RECT := Rect2(32.0, 76.0, 358.0, 440.0)
const LEFT_BAR_RECT := Rect2(394.0, 76.0, 5.0, 440.0)
const RIGHT_VIEW_RECT := Rect2(416.0, 48.0, 504.0, 468.0)
const RIGHT_BAR_RECT := Rect2(924.0, 48.0, 4.0, 468.0)

const GRID_COLS := 6
const CELL_W := 58.0
const CELL_H := 52.0
const CELL_GAP_X := 2.0
const CELL_ROW_H := 56.0
const SECTION_H := 18.0
const GROUP_H := 16.0
const SCROLL_STEP := 72.0
const BIG_ICON := 64.0
const BUILD_COLS := 8
const BUILD_W := 58.0
const BUILD_H := 52.0
const BUILD_GAP := 4.0
const BUILD_ROW_H := 56.0
const MAT_W := 84.0
const MAT_H := 72.0
const MAT_H_SUB := 88.0
const MAT_GAP_X := 4.0
const MAT_ROW_H := 76.0
const CARD_PAD := 12.0
const CARD_HEADER_H := 54.0

var _active_tab := 0
var _tab_layouts: Array[Dictionary] = []
var _selected := "EQP_001"
var _left_scroll := 0.0
var _right_scroll := 0.0
var _drag_scroll := ""
var _drag_offset := 0.0
var _tree: Dictionary = {}
var _tree_clickables: Array[Dictionary] = []
var _layout_ready := false
var _left_clip: Control
var _left_canvas: GearScrollCanvas
var _right_clip: Control
var _right_canvas: GearScrollCanvas


func setup(battle: Node2D) -> void:
	super.setup(battle)
	_ensure_layout()
	_ensure_scroll_nodes()


func _process(_delta: float) -> void:
	if visible:
		var old := _last_mouse
		_update_mouse()
		if _last_mouse != old:
			_queue_redraw_all()


func open() -> void:
	_ensure_layout()
	_ensure_scroll_nodes()
	_active_tab = 0
	_left_scroll = 0.0
	_right_scroll = 0.0
	_drag_scroll = ""
	_selected = _default_id()
	_ensure_selected_visible()
	_rebuild_tree()
	visible = true
	_last_mouse = Vector2.INF
	_update_scroll_visuals()
	_queue_redraw_all()


func close() -> void:
	visible = false
	_drag_scroll = ""
	queue_redraw()


func selected_id() -> String:
	return _selected


func active_tab() -> int:
	return _active_tab


func set_tab(idx: int) -> void:
	if idx < 0 or idx >= _tab_labels().size() or idx == _active_tab:
		return
	_active_tab = idx
	_left_scroll = 0.0
	_update_scroll_visuals()
	_queue_redraw_all()


func tab_rect(i: int) -> Rect2:
	return Rect2(TAB_X0 + float(i) * (TAB_W + TAB_GAP), TAB_Y, TAB_W, TAB_H)


func _tab_labels() -> Array[String]:
	return [
		RunFlowText.ATLAS_TAB_ALL, RunFlowText.ATLAS_TAB_WEAPON, RunFlowText.ATLAS_TAB_ARMOR,
		RunFlowText.ATLAS_TAB_SUPPORT, RunFlowText.ATLAS_TAB_TRANSFORM, RunFlowText.ATLAS_TAB_CROWN,
	]


func _tab_for_item(id: String) -> int:
	var tier := GearRules.tier_of(id)
	if tier == "transform":
		return 4
	if tier == "mythic":
		return 5
	match str(_equip_row(id).get("category", "")):
		"武器":
			return 1
		"防具":
			return 2
	return 3


func _in_tab(id: String, tab_idx: int) -> bool:
	if tab_idx == 0:
		return true
	return _tab_for_item(id) == tab_idx


func select_item(id: String, reveal: bool = true) -> bool:
	_ensure_layout()
	if not _has_equip(id):
		return false
	if _selected == id:
		if reveal:
			_ensure_selected_visible()
		queue_redraw()
		return true
	_selected = id
	if reveal:
		_ensure_selected_visible()
	_right_scroll = 0.0
	_rebuild_tree()
	_update_scroll_visuals()
	_queue_redraw_all()
	return true


func _has_equip(id: String) -> bool:
	for row: Dictionary in RuleData.table("equipment"):
		if str(row.get("id", "")) == id:
			return true
	return false


func _default_id() -> String:
	if _run == null:
		return "EQP_001"
	if b != null and bool(b.get("_forge_open")):
		var fp: Variant = b.get("_forge_panel")
		if fp != null and fp.has_method("material_ids"):
			var mats: Array = fp.call("material_ids")
			if not mats.is_empty() and str(mats[0]) != "":
				return str(mats[0])
	if not _run.inventory.is_empty():
		return str(_run.inventory[0])
	return "EQP_001"


func _ensure_scroll_nodes() -> void:
	if _left_clip != null:
		return
	_left_clip = Control.new()
	_left_clip.name = "LeftClip"
	_left_clip.clip_contents = true
	_left_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_clip.position = LEFT_VIEW_RECT.position
	_left_clip.size = LEFT_VIEW_RECT.size
	add_child(_left_clip)
	_left_canvas = GearScrollCanvas.new()
	_left_canvas.b = b
	_left_canvas._run = _run
	_left_canvas._asc = _asc
	_left_canvas.draw_callback = Callable(self, "_draw_left_scroll")
	_left_clip.add_child(_left_canvas)
	_right_clip = Control.new()
	_right_clip.name = "RightClip"
	_right_clip.clip_contents = true
	_right_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_clip.position = RIGHT_VIEW_RECT.position
	_right_clip.size = RIGHT_VIEW_RECT.size
	add_child(_right_clip)
	_right_canvas = GearScrollCanvas.new()
	_right_canvas.b = b
	_right_canvas._run = _run
	_right_canvas._asc = _asc
	_right_canvas.draw_callback = Callable(self, "_draw_right_scroll")
	_right_clip.add_child(_right_canvas)


func _ensure_layout() -> void:
	if _layout_ready:
		return
	_layout_ready = true
	_tab_layouts.clear()
	for tab_idx in _tab_labels().size():
		_tab_layouts.append(_build_tab_layout(tab_idx))


func _new_tab_layout() -> Dictionary:
	return {"items": [], "texts": [], "height": 0.0}


func _add_grid_items(layout: Dictionary, ids: Array, y: float) -> float:
	var items: Array = layout["items"]
	for i in ids.size():
		var col := i % GRID_COLS
		var row := int(float(i) / float(GRID_COLS))
		var rect := Rect2(float(col) * (CELL_W + CELL_GAP_X),
			y + float(row) * CELL_ROW_H, CELL_W, CELL_H)
		items.append({"id": str(ids[i]), "rect": rect})
	var rows := int(ceil(float(ids.size()) / float(GRID_COLS)))
	return y + float(rows) * CELL_ROW_H


func _add_section(layout: Dictionary, title: String, ids: Array, y: float) -> float:
	if ids.is_empty():
		return y
	var texts: Array = layout["texts"]
	texts.append({"pos": Vector2(2.0, y), "text": title, "color": GOLD})
	var y2 := _add_grid_items(layout, ids, y + SECTION_H)
	return y2 + 6.0


func _build_tab_layout(tab_idx: int) -> Dictionary:
	var layout := _new_tab_layout()
	var y := 2.0
	var basics_ids: Array = []
	for bid: String in GearRules.basics():
		if _in_tab(bid, tab_idx):
			basics_ids.append(bid)
	if _in_tab(GearRules.PROTO_ID, tab_idx):
		basics_ids.append(GearRules.PROTO_ID)
	y = _add_section(layout, RunFlowText.ATLAS_SECTION_BASIC, basics_ids, y)
	var qualities: Array = []
	for qid: String in GearRules.all_of("quality"):
		if _in_tab(qid, tab_idx):
			qualities.append(qid)
	if not qualities.is_empty():
		var texts: Array = layout["texts"]
		texts.append({"pos": Vector2(2.0, y), "text": RunFlowText.ATLAS_SECTION_QUALITY, "color": GOLD})
		y += SECTION_H
		for school: String in GearRules.SCHOOLS:
			var q_group: Array = []
			for qid2: String in qualities:
				if GearRules.school_of(qid2) == school:
					q_group.append(qid2)
			if q_group.is_empty():
				continue
			texts.append({"pos": Vector2(4.0, y), "text": GearRules.school_label(school), "color": Color("d8b56e")})
			y += GROUP_H
			y = _add_grid_items(layout, q_group, y) + 2.0
		y += 4.0
	var legends: Array = []
	for lid: String in GearRules.all_of("legend"):
		if _in_tab(lid, tab_idx):
			legends.append(lid)
	y = _add_section(layout, RunFlowText.ATLAS_SECTION_LEGEND, legends, y)
	var transforms: Array = []
	for tid: String in GearRules.all_of("transform"):
		if _in_tab(tid, tab_idx):
			transforms.append(tid)
	y = _add_section(layout, RunFlowText.ATLAS_SECTION_TRANSFORM, transforms, y)
	var crowns: Array = []
	for cid: String in GearRules.crowns():
		if _in_tab(cid, tab_idx):
			crowns.append(cid)
	y = _add_section(layout, RunFlowText.ATLAS_SECTION_CROWN, crowns, y)
	layout["height"] = maxf(y, 1.0)
	return layout


func _tab_layout() -> Dictionary:
	_ensure_layout()
	if _active_tab < 0 or _active_tab >= _tab_layouts.size():
		return _new_tab_layout()
	return _tab_layouts[_active_tab]


func _left_content_h() -> float:
	return float(_tab_layout().get("height", 0.0))


func left_scroll_max() -> float:
	return maxf(0.0, _left_content_h() - LEFT_VIEW_RECT.size.y)


func right_scroll_max() -> float:
	return maxf(0.0, float(_tree.get("content_h", 0.0)) - RIGHT_VIEW_RECT.size.y)


func left_scroll() -> float:
	return _left_scroll


func right_scroll() -> float:
	return _right_scroll


func set_left_scroll(v: float) -> void:
	_left_scroll = clampf(v, 0.0, left_scroll_max())
	_update_scroll_visuals()
	_queue_redraw_all()


func scroll_left_by(delta: float) -> void:
	set_left_scroll(_left_scroll + delta)


func set_right_scroll(v: float) -> void:
	_right_scroll = clampf(v, 0.0, right_scroll_max())
	_update_scroll_visuals()
	_queue_redraw_all()


func _update_scroll_visuals() -> void:
	if _left_canvas != null:
		_left_canvas.position = Vector2(0.0, -_left_scroll)
	if _right_canvas != null:
		_right_canvas.position = Vector2(0.0, -_right_scroll)


func _queue_redraw_all() -> void:
	queue_redraw()
	if _left_canvas != null:
		_left_canvas.queue_redraw()
	if _right_canvas != null:
		_right_canvas.queue_redraw()


func _ensure_selected_visible() -> void:
	if not _in_tab(_selected, _active_tab):
		_active_tab = _tab_for_item(_selected)
		_left_scroll = 0.0
	var rect := _item_content_rect(_selected, _active_tab)
	if rect.size.x <= 0.0:
		return
	var top := rect.position.y - 6.0
	var bottom := rect.end.y + 6.0
	if top < _left_scroll:
		_left_scroll = maxf(0.0, top)
	elif bottom > _left_scroll + LEFT_VIEW_RECT.size.y:
		_left_scroll = bottom - LEFT_VIEW_RECT.size.y
	_left_scroll = clampf(_left_scroll, 0.0, left_scroll_max())


func _item_content_rect(id: String, tab_idx: int) -> Rect2:
	if tab_idx < 0 or tab_idx >= _tab_layouts.size():
		return Rect2()
	for entry: Dictionary in _tab_layouts[tab_idx]["items"]:
		if str(entry["id"]) == id:
			return entry["rect"]
	return Rect2()


func _screen_item_rect(entry: Dictionary) -> Rect2:
	var r: Rect2 = entry["rect"]
	return Rect2(LEFT_VIEW_RECT.position.x + r.position.x,
		LEFT_VIEW_RECT.position.y + r.position.y - _left_scroll, r.size.x, r.size.y)


func item_rects() -> Dictionary:
	_ensure_layout()
	var out := {}
	var items: Array = _tab_layout().get("items", [])
	var view := Rect2(0.0, 0.0, LEFT_VIEW_RECT.size.x, LEFT_VIEW_RECT.size.y)
	for entry: Dictionary in items:
		var r: Rect2 = entry["rect"]
		var y := r.position.y - _left_scroll
		var vis := Rect2(r.position.x, y, r.size.x, r.size.y)
		if view.encloses(vis) or (vis.position.y >= 0.0 and vis.end.y <= LEFT_VIEW_RECT.size.y):
			if vis.position.y >= 0.0 and vis.end.y <= LEFT_VIEW_RECT.size.y:
				out[str(entry["id"])] = Rect2(LEFT_VIEW_RECT.position.x + r.position.x,
					LEFT_VIEW_RECT.position.y + y, r.size.x, r.size.y)
	return out


func item_ids() -> Array[String]:
	_ensure_layout()
	var out: Array[String] = []
	for entry: Dictionary in _tab_layout().get("items", []):
		out.append(str(entry["id"]))
	return out


func all_tab_item_ids(tab_idx: int) -> Array[String]:
	_ensure_layout()
	var out: Array[String] = []
	if tab_idx < 0 or tab_idx >= _tab_layouts.size():
		return out
	for entry: Dictionary in _tab_layouts[tab_idx]["items"]:
		out.append(str(entry["id"]))
	return out


func item_content_rect(id: String) -> Rect2:
	_ensure_layout()
	return _item_content_rect(id, _active_tab)


func item_screen_rect(id: String) -> Rect2:
	_ensure_layout()
	var r := _item_content_rect(id, _active_tab)
	if r.size.x <= 0.0:
		return Rect2()
	return Rect2(LEFT_VIEW_RECT.position.x + r.position.x,
		LEFT_VIEW_RECT.position.y + r.position.y - _left_scroll, r.size.x, r.size.y)


func scroll_item_into_view(id: String) -> bool:
	_ensure_layout()
	if not _in_tab(id, _active_tab):
		_active_tab = _tab_for_item(id)
		_left_scroll = 0.0
	var rect := _item_content_rect(id, _active_tab)
	if rect.size.x <= 0.0:
		return false
	var old_scroll := _left_scroll
	if rect.position.y < _left_scroll:
		_left_scroll = maxf(0.0, rect.position.y - 6.0)
	elif rect.end.y > _left_scroll + LEFT_VIEW_RECT.size.y:
		_left_scroll = rect.end.y + 6.0 - LEFT_VIEW_RECT.size.y
	_left_scroll = clampf(_left_scroll, 0.0, left_scroll_max())
	_update_scroll_visuals()
	if not is_equal_approx(old_scroll, _left_scroll):
		_queue_redraw_all()
	return true


func meta_text(id: String) -> String:
	return _card_meta(_equip_row(id))


func _inv_count(id: String) -> int:
	if _run == null:
		return 0
	return _run.inventory.count(id)


func _cores() -> int:
	if _run == null:
		return 0
	return _run.abyss_cores


func _base_name(base_id: String) -> String:
	return str(_equip_row(base_id).get("name_zh", base_id))


func _tooltip_body(row: Dictionary) -> String:
	var tip := ""
	if b != null and b.has_method("_equip_tooltip_text"):
		tip = str(b.call("_equip_tooltip_text", row))
	else:
		tip = str(row.get("effect_zh", ""))
	var lines := tip.split("\n")
	if not lines.is_empty() and lines[0].begins_with("【") and lines[0].ends_with("】"):
		lines.remove_at(0)
	var out := "\n".join(lines).strip_edges()
	return out if out != "" else "无属性"


func _card_meta(row: Dictionary) -> String:
	var rarity := str(row.get("rarity", "")).strip_edges()
	var school := str(row.get("school", "")).strip_edges()
	if school != "":
		return RunFlowText.ATLAS_CARD_SCHOOL % [rarity, GearRules.school_label(school)]
	return rarity


func _name_text_color(id: String, selected := false) -> Color:
	var row := _equip_row(id)
	var col := _equip_color_for(row)
	if selected:
		return GOLD.lightened(0.15)
	if _inv_count(id) > 0:
		return col.lightened(0.4)
	return col.darkened(0.08)


func _make_mat_entry(kind: String, id: String, rect: Rect2, sub: String = "") -> Dictionary:
	var row := _equip_row(id)
	var name := str(row.get("name_zh", id))
	if kind == "any":
		name = id
	elif kind == "core":
		name = RunFlowText.ATLAS_CORE_NAME
	return {"kind": kind, "id": id if kind == "item" else "", "name": name,
		"sub": sub, "rect": rect}


func _inv_tier_count(tier_name: String) -> int:
	if _run == null:
		return 0
	var n := 0
	for raw: Variant in _run.inventory:
		if GearRules.tier_of(str(raw)) == tier_name:
			n += 1
	return n


func _count_text_for(entry: Dictionary) -> String:
	var kind := str(entry.get("kind", ""))
	if kind == "item":
		return RunFlowText.ATLAS_HAVE % _inv_count(str(entry.get("id", "")))
	if kind == "core":
		return RunFlowText.ATLAS_CORE_HAVE % _cores()
	var key := str(entry.get("name", ""))
	if key == RunFlowText.ATLAS_ANY_BASE:
		return RunFlowText.ATLAS_HAVE % _inv_tier_count("basic")
	if key == RunFlowText.ATLAS_ANY_QUALITY:
		return RunFlowText.ATLAS_HAVE % _inv_tier_count("quality")
	if key == RunFlowText.ATLAS_ANY_LEGEND:
		return RunFlowText.ATLAS_HAVE % _inv_tier_count("legend")
	return ""


func _rebuild_tree() -> void:
	_ensure_layout()
	_tree_clickables.clear()
	_tree = {}
	var id := _selected
	var row := _equip_row(id)
	if row.is_empty():
		row = _equip_row("EQP_001")
		id = "EQP_001"
	var tier := GearRules.tier_of(id)
	var y := 0.0
	var builds := GearRules.builds_into(id)
	var builds_entries: Array = []
	_tree["builds_label"] = RunFlowText.ATLAS_BUILDS
	if builds.is_empty():
		_tree["builds_none"] = RunFlowText.ATLAS_BUILDS_NONE_TOP if tier == "mythic" else RunFlowText.ATLAS_BUILDS_NONE_STOP
		y += 20.0
	else:
		y += 18.0
		for i in builds.size():
			var col := i % BUILD_COLS
			var brow := int(float(i) / float(BUILD_COLS))
			var r := Rect2(float(col) * (BUILD_W + BUILD_GAP),
				y + float(brow) * BUILD_ROW_H, BUILD_W, BUILD_H)
			builds_entries.append({"id": builds[i], "rect": r})
			_tree_clickables.append({"id": builds[i], "rect": r})
		var rows_b := int(ceil(float(builds.size()) / float(BUILD_COLS)))
		y += float(rows_b) * BUILD_ROW_H + 8.0
	_tree["builds"] = builds_entries
	# 选中装备大图标 + 锻造价/商店价。
	var icon_x := (RIGHT_W - BIG_ICON) * 0.5
	_tree["top_icon_rect"] = Rect2(icon_x, y, BIG_ICON, BIG_ICON)
	y += BIG_ICON + 4.0
	var price_text := ""
	if tier == "basic":
		price_text = RunFlowText.ATLAS_SHOP_PRICE % Economy.GEAR_SHOP_BASIC_COST
	elif tier == "proto":
		price_text = RunFlowText.ATLAS_SHOP_PRICE % Economy.GEAR_SHOP_PROTO_COST
	elif tier == "quality":
		price_text = RunFlowText.ATLAS_FORGE_PRICE % Economy.GEAR_QUALITY_COST
	elif tier == "legend":
		price_text = RunFlowText.ATLAS_FORGE_PRICE % Economy.GEAR_LEGEND_COST
	elif tier == "transform":
		price_text = RunFlowText.ATLAS_FORGE_PRICE % Economy.GEAR_TRANSFORM_COST
	elif tier == "mythic":
		price_text = RunFlowText.ATLAS_FORGE_PRICE % Economy.GEAR_CROWN_COST
	_tree["price_text"] = price_text
	_tree["price_pos"] = Vector2(0.0, y)
	y += 22.0
	_tree["has_tree"] = false
	if tier == "basic" or tier == "proto":
		var shop_cost := Economy.GEAR_SHOP_BASIC_COST if tier == "basic" else Economy.GEAR_SHOP_PROTO_COST
		_tree["source_text"] = RunFlowText.ATLAS_SOURCE % shop_cost
		_tree["source_pos"] = Vector2(8.0, y + 4.0)
		y += 28.0
	else:
		_tree["has_tree"] = true
		var split_y := y + 16.0
		var mats_top := y + 34.0
		_tree["split_y"] = split_y
		_tree["mats_top"] = mats_top
		var left_cx := 126.0
		var right_cx := 378.0
		var left_entries: Array = []
		var right_entries: Array = []
		var max_h := MAT_H
		if tier == "quality":
			left_cx = 126.0
			right_cx = 378.0
			var base_id := str(row.get("forge_from", "")).strip_edges()
			if base_id != "":
				var lr := Rect2(left_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H)
				var en := _make_mat_entry("item", base_id, lr)
				left_entries.append(en)
				_tree_clickables.append({"id": base_id, "rect": lr})
			var rr := Rect2(right_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H)
			right_entries.append(_make_mat_entry("any", RunFlowText.ATLAS_ANY_BASE, rr))
		elif tier == "transform":
			left_cx = 126.0
			right_cx = 378.0
			left_cx = 126.0
			right_cx = 378.0
			var lr2 := Rect2(left_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H)
			var e_proto := _make_mat_entry("item", GearRules.PROTO_ID, lr2)
			left_entries.append(e_proto)
			_tree_clickables.append({"id": GearRules.PROTO_ID, "rect": lr2})
			var fuse_base := str(row.get("fuse_base", "")).strip_edges()
			if fuse_base != "":
				var rr2 := Rect2(right_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H)
				var e_base := _make_mat_entry("item", fuse_base, rr2)
				right_entries.append(e_base)
				_tree_clickables.append({"id": fuse_base, "rect": rr2})
		elif tier == "mythic":
			left_cx = 126.0
			right_cx = 378.0
			max_h = MAT_H_SUB
			var lr3 := Rect2(left_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H_SUB)
			left_entries.append(_make_mat_entry("any", RunFlowText.ATLAS_ANY_LEGEND, lr3, RunFlowText.ATLAS_ANY_LEGEND_SUB))
			var rr3 := Rect2(right_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H)
			right_entries.append(_make_mat_entry("core", RunFlowText.ATLAS_CORE_NAME, rr3))
		else:
			# 传说：左支列出本系全部优质（最多 7），右支任意优质。
			left_cx = 182.0
			right_cx = 434.0
			var qids: Array = []
			for qid: String in GearRules.all_of("quality"):
				if GearRules.school_of(qid) == GearRules.school_of(id):
					qids.append(qid)
			var cols := mini(4, maxi(1, qids.size()))
			var grid_w := float(cols) * MAT_W + float(cols - 1) * MAT_GAP_X
			var start_x := left_cx - grid_w * 0.5
			for qi in qids.size():
				var gc := qi % cols
				var gr := int(float(qi) / float(cols))
				var qr := Rect2(start_x + float(gc) * (MAT_W + MAT_GAP_X),
					mats_top + float(gr) * MAT_ROW_H, MAT_W, MAT_H)
				var qe := _make_mat_entry("item", str(qids[qi]), qr)
				left_entries.append(qe)
				_tree_clickables.append({"id": str(qids[qi]), "rect": qr})
			var rows_l := int(ceil(float(qids.size()) / float(cols)))
			max_h = maxf(MAT_H, float(rows_l) * MAT_ROW_H - 4.0)
			var rr4 := Rect2(right_cx - MAT_W * 0.5, mats_top, MAT_W, MAT_H)
			right_entries.append(_make_mat_entry("any", RunFlowText.ATLAS_ANY_QUALITY, rr4))
		_tree["left_cx"] = left_cx
		_tree["right_cx"] = right_cx
		_tree["left_entries"] = left_entries
		_tree["right_entries"] = right_entries
		_tree["mat_h"] = max_h
		y = mats_top + max_h + 10.0
	# 说明卡。
	var body := _tooltip_body(row)
	var body_w := RIGHT_W - CARD_PAD * 2.0
	var body_h := _wrap_h(body, body_w)
	var card_h := CARD_HEADER_H + body_h + 12.0
	var card_rect := Rect2(0.0, y, RIGHT_W, card_h)
	_tree["card_rect"] = card_rect
	_tree["body"] = body
	_tree["meta"] = _card_meta(row)
	_tree["content_h"] = card_rect.end.y + 4.0
	_tree["row"] = row


func _ensure_right_scrolled_valid() -> void:
	var mx := right_scroll_max()
	if _right_scroll > mx:
		_right_scroll = mx
		_update_scroll_visuals()


func _draw_icon_cell(c: PixelCanvas960, rect: Rect2, id: String, selected: bool, show_count: bool, show_green: bool) -> void:
	var row := _equip_row(id)
	var col := _equip_color_for(row)
	var owned := _inv_count(id) > 0
	var hot := false
	if visible:
		var sr := Rect2(LEFT_VIEW_RECT.position.x + rect.position.x,
			LEFT_VIEW_RECT.position.y + rect.position.y - _left_scroll, rect.size.x, rect.size.y)
		hot = sr.has_point(_last_mouse) and rect.position.y >= _left_scroll
	var fill := Color("3a2e3c") if selected else (Color("29222f") if owned else Color("1d1924"))
	var edge := GOLD if selected else (GOLD.darkened(0.3) if hot else (col.darkened(0.2) if owned else Color("3a3440")))
	c._box(rect, fill, edge)
	if selected:
		c.draw_rect(rect.grow(1.0), GOLD, false, 1.0)
	var icon_pos := Vector2(rect.position.x + (rect.size.x - 32.0) * 0.5, rect.position.y + 3.0)
	c._equip_icon(row, icon_pos, 32.0)
	if not owned:
		c.draw_rect(Rect2(icon_pos, Vector2(32, 32)), Color(0.09, 0.08, 0.11, 0.58))
	var nm := str(row.get("name_zh", id))
	c._t(Vector2(rect.position.x, rect.position.y + 36.0), nm, _name_text_color(id, selected),
		rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if show_count:
		var cnt := _inv_count(id)
		if cnt > 0:
			var ct := RunFlowText.ATLAS_OWNED_COUNT % cnt
			var cw := c._tw(ct)
			var cp := Vector2(rect.end.x - 2.0 - cw, rect.position.y + 1.0)
			c.draw_rect(Rect2(cp.x - 2.0, cp.y, cw + 4.0, 15.0), Color("171420"))
			c._t(cp, ct, col.lightened(0.55))
	if show_green and _run != null and GearRules.can_make_now(id, _run.inventory, _run.abyss_cores):
		c.draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, 5.0, 5.0), GREEN)


func _draw_mat_cell(c: PixelCanvas960, entry: Dictionary, is_left: bool) -> void:
	var rect: Rect2 = entry["rect"]
	var kind := str(entry.get("kind", ""))
	var id := str(entry.get("id", ""))
	var row := _equip_row(id) if id != "" else {}
	var col := _equip_color_for(row) if not row.is_empty() else BRONZE
	var owned := id != "" and _inv_count(id) > 0
	var hot := false
	if id != "" and visible:
		var sr := Rect2(RIGHT_VIEW_RECT.position.x + rect.position.x,
			RIGHT_VIEW_RECT.position.y + rect.position.y - _right_scroll, rect.size.x, rect.size.y)
		hot = sr.has_point(_last_mouse)
	if kind == "any":
		c._box(rect, Color("1a1622"), BRONZE)
		var dash_col := GOLD.darkened(0.25) if hot else BRONZE_HI
		_draw_dashed_rect(c, rect.grow(-0.5), dash_col)
		var qpos := Vector2(rect.position.x + (rect.size.x - 32.0) * 0.5, rect.position.y + 4.0)
		c._box(Rect2(qpos, Vector2(32, 32)), Color("201b27"), Color("4b3f45"))
		c._t(Vector2(qpos.x, qpos.y + 2.0), "?", GOLD, 32.0, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
	else:
		c._box(rect, Color("29222f") if owned else Color("1d1924"),
			GOLD if hot else (col.darkened(0.2) if owned else Color("3a3440")))
		var ip := Vector2(rect.position.x + (rect.size.x - 32.0) * 0.5, rect.position.y + 4.0)
		if kind == "core":
			_draw_core_icon(c, ip, 32.0)
		else:
			c._equip_icon(row, ip, 32.0)
			if not owned:
				c.draw_rect(Rect2(ip, Vector2(32, 32)), Color(0.09, 0.08, 0.11, 0.58))
	var name_col := _name_text_color(id, false) if id != "" else TEXT.darkened(0.1)
	if kind == "core":
		name_col = Color("c48cff")
	c._t(Vector2(rect.position.x, rect.position.y + 37.0), str(entry.get("name", "")),
		name_col, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var cnt_txt := _count_text_for(entry)
	var sub := str(entry.get("sub", ""))
	if sub != "":
		c._t(Vector2(rect.position.x, rect.position.y + 53.0), sub, MUTED, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		c._t(Vector2(rect.position.x, rect.position.y + 69.0), cnt_txt, MUTED, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		c._t(Vector2(rect.position.x, rect.position.y + 53.0), cnt_txt, MUTED, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_dashed_rect(c: PixelCanvas960, r: Rect2, col: Color) -> void:
	var p0 := r.position
	var p1 := Vector2(r.end.x, r.position.y)
	var p2 := r.end
	var p3 := Vector2(r.position.x, r.end.y)
	for seg: Array in [[p0, p1], [p1, p2], [p2, p3], [p3, p0]]:
		c.draw_dashed_line(seg[0], seg[1], col, 1.0, 4.0, true, true)


func _draw_core_icon(c: PixelCanvas960, pos: Vector2, size: float) -> void:
	var s := size / 32.0
	c.draw_rect(Rect2(pos + Vector2(10, 4) * s, Vector2(12, 24) * s), Color("5d3f86"))
	c.draw_rect(Rect2(pos + Vector2(6, 9) * s, Vector2(20, 14) * s), Color("c48cff"))
	c.draw_rect(Rect2(pos + Vector2(11, 7) * s, Vector2(7, 10) * s), Color("f0dcff"))
	c.draw_rect(Rect2(pos + Vector2(14, 14) * s, Vector2(4, 6) * s), Color("8f63c9"))


func _draw_left_scroll(c: GearScrollCanvas) -> void:
	var layout := _tab_layout()
	for tx: Dictionary in layout.get("texts", []):
		c._t(tx["pos"], str(tx["text"]), tx["color"], LEFT_W)
	for entry: Dictionary in layout.get("items", []):
		var id := str(entry["id"])
		var rect: Rect2 = entry["rect"]
		_draw_icon_cell(c, rect, id, id == _selected, true, true)


func _draw_right_scroll(c: GearScrollCanvas) -> void:
	var tree := _tree
	if tree.is_empty():
		return
	var selected := _selected
	var row: Dictionary = tree.get("row", {})
	c._t(Vector2(0.0, 0.0), str(tree.get("builds_label", "")), GOLD)
	if tree.has("builds_none"):
		c._t(Vector2(60.0, 0.0), str(tree["builds_none"]), MUTED)
	for entry: Dictionary in tree.get("builds", []):
		var bid := str(entry["id"])
		var brect: Rect2 = entry["rect"]
		var brow := _equip_row(bid)
		var bcol := _equip_color_for(brow)
		var bowned := _inv_count(bid) > 0
		var bfill := Color("29222f") if bowned else Color("1d1924")
		c._box(brect, bfill, bcol.darkened(0.2) if bowned else Color("3a3440"))
		var bip := Vector2(brect.position.x + (brect.size.x - 32.0) * 0.5, brect.position.y + 3.0)
		c._equip_icon(brow, bip, 32.0)
		if not bowned:
			c.draw_rect(Rect2(bip, Vector2(32, 32)), Color(0.09, 0.08, 0.11, 0.58))
		c._t(Vector2(brect.position.x, brect.position.y + 36.0), str(brow.get("name_zh", bid)),
			_name_text_color(bid, false), brect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var top_rect: Rect2 = tree["top_icon_rect"]
	var col := _equip_color_for(row)
	c._box(top_rect.grow(3.0), Color("1d1824"), col.darkened(0.1))
	c._equip_icon(row, top_rect.position, BIG_ICON)
	var price_txt := str(tree.get("price_text", ""))
	if price_txt != "":
		c._t(tree["price_pos"], price_txt, GOLD, RIGHT_W, HORIZONTAL_ALIGNMENT_CENTER)
	if bool(tree.get("has_tree", false)):
		var left_cx := float(tree["left_cx"])
		var right_cx := float(tree["right_cx"])
		var split_y := float(tree["split_y"])
		var mats_top := float(tree["mats_top"])
		var price_y := float(tree["price_pos"].y) + 16.0
		var line_col := BRONZE_HI
		c.draw_line(Vector2(RIGHT_W * 0.5, price_y), Vector2(RIGHT_W * 0.5, split_y), line_col, 2.0)
		c.draw_line(Vector2(left_cx, split_y), Vector2(right_cx, split_y), line_col, 2.0)
		c.draw_line(Vector2(left_cx, split_y), Vector2(left_cx, mats_top), line_col, 2.0)
		c.draw_line(Vector2(right_cx, split_y), Vector2(right_cx, mats_top), line_col, 2.0)
		for entry: Dictionary in tree.get("left_entries", []):
			_draw_mat_cell(c, entry, true)
		for entry2: Dictionary in tree.get("right_entries", []):
			_draw_mat_cell(c, entry2, false)
	elif tree.has("source_text"):
		c._t(tree["source_pos"], str(tree["source_text"]), MUTED)
	var card_rect: Rect2 = tree["card_rect"]
	c._panel(card_rect, INK_SOFT, col.darkened(0.15))
	c._equip_icon(row, card_rect.position + Vector2(12, 8), 32.0)
	c._t(card_rect.position + Vector2(52, 2), str(row.get("name_zh", selected)),
		col.lightened(0.22), -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	c._t(card_rect.position + Vector2(52, 36), str(tree.get("meta", "")), MUTED)
	c._tm(card_rect.position + Vector2(CARD_PAD, CARD_HEADER_H), str(tree.get("body", "")),
		RIGHT_W - CARD_PAD * 2.0)


func _thumb_rect(track: Rect2, scroll: float, max_scroll: float) -> Rect2:
	if max_scroll <= 0.0:
		return Rect2()
	var content_h := track.size.y + max_scroll
	var th := maxf(24.0, track.size.y * track.size.y / content_h)
	var ty := track.position.y + (scroll / max_scroll) * (track.size.y - th)
	return Rect2(track.position.x, ty, track.size.x, th)


func _left_thumb() -> Rect2:
	return _thumb_rect(LEFT_BAR_RECT, _left_scroll, left_scroll_max())


func _right_thumb() -> Rect2:
	return _thumb_rect(RIGHT_BAR_RECT, _right_scroll, right_scroll_max())


func _draw() -> void:
	if not visible:
		return
	_ensure_layout()
	_ensure_scroll_nodes()
	if _tree.is_empty():
		_rebuild_tree()
	_ensure_right_scrolled_valid()
	_panel(PANEL_RECT, INK, GOLD)
	_t(TITLE_POS, RunFlowText.ATLAS_TITLE, GOLD, -1, HORIZONTAL_ALIGNMENT_LEFT, false, 24)
	_t(DOT_HINT_POS, RunFlowText.ATLAS_DOT_HINT, MUTED)
	_coin(GOLD_POS + Vector2(0, 2))
	_t(GOLD_POS + Vector2(13, 0), str(_run.gold), GOLD)
	var hot_close := CLOSE_RECT.has_point(_last_mouse)
	_t(Vector2(CLOSE_RECT.position.x, CLOSE_RECT.position.y - 4.0), RunFlowText.ATLAS_CLOSE,
		GOLD if hot_close else MUTED, CLOSE_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER, false, 24)
	draw_rect(Rect2(DIVIDER_X, 24.0, 1.0, PANEL_RECT.size.y - 16.0), Color(1, 1, 1, 0.08))
	var labels := _tab_labels()
	for i in labels.size():
		var tr := tab_rect(i)
		var active := i == _active_tab
		var hot := tr.has_point(_last_mouse)
		_box(tr, Color("4a3626") if active else (Color("332a36") if hot else Color("241e2c")),
			GOLD if active else (BRONZE_HI if hot else BRONZE))
		_t(Vector2(tr.position.x, tr.position.y + 6.0), labels[i],
			GOLD if active else (TEXT if hot else MUTED), tr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# 滚动条
	var lthumb := _left_thumb()
	draw_rect(LEFT_BAR_RECT, Color(1, 1, 1, 0.06))
	if lthumb.size.x > 0.0:
		draw_rect(lthumb, GOLD.darkened(0.15))
	var rthumb := _right_thumb()
	draw_rect(RIGHT_BAR_RECT, Color(1, 1, 1, 0.06))
	if rthumb.size.x > 0.0:
		draw_rect(rthumb, GOLD.darkened(0.15))


func _mouse_to_left_content(pos: Vector2) -> Vector2:
	return Vector2(pos.x - LEFT_VIEW_RECT.position.x, pos.y - LEFT_VIEW_RECT.position.y + _left_scroll)


func _mouse_to_right_content(pos: Vector2) -> Vector2:
	return Vector2(pos.x - RIGHT_VIEW_RECT.position.x, pos.y - RIGHT_VIEW_RECT.position.y + _right_scroll)


func _clickables_screen() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _tab_layout().get("items", []):
		var sr := _screen_item_rect(entry)
		if LEFT_VIEW_RECT.encloses(sr):
			out.append({"id": str(entry["id"]), "rect": sr})
	for entry2: Dictionary in _tree_clickables:
		var r: Rect2 = entry2["rect"]
		out.append({"id": str(entry2["id"]), "rect": Rect2(
			RIGHT_VIEW_RECT.position.x + r.position.x,
			RIGHT_VIEW_RECT.position.y + r.position.y - _right_scroll, r.size.x, r.size.y)})
	return out


func tree_clickables() -> Array[Dictionary]:
	_ensure_layout()
	if _tree.is_empty():
		_rebuild_tree()
	var out: Array[Dictionary] = []
	for entry: Dictionary in _tree_clickables:
		var r: Rect2 = entry["rect"]
		out.append({"id": str(entry["id"]), "rect": Rect2(
			RIGHT_VIEW_RECT.position.x + r.position.x,
			RIGHT_VIEW_RECT.position.y + r.position.y - _right_scroll, r.size.x, r.size.y)})
	return out


func _find_clickable(pos: Vector2) -> Dictionary:
	if LEFT_VIEW_RECT.has_point(pos):
		var cp := _mouse_to_left_content(pos)
		for entry: Dictionary in _tab_layout().get("items", []):
			if (entry["rect"] as Rect2).has_point(cp):
				return {"id": str(entry["id"]), "rect": _screen_item_rect(entry)}
	elif RIGHT_VIEW_RECT.has_point(pos):
		var cp2 := _mouse_to_right_content(pos)
		for entry2: Dictionary in _tree_clickables:
			if (entry2["rect"] as Rect2).has_point(cp2):
				var r2: Rect2 = entry2["rect"]
				return {"id": str(entry2["id"]), "rect": Rect2(
					RIGHT_VIEW_RECT.position.x + r2.position.x,
					RIGHT_VIEW_RECT.position.y + r2.position.y - _right_scroll, r2.size.x, r2.size.y)}
	return {}


func _hovered_entry() -> Dictionary:
	if not visible:
		return {}
	_ensure_layout()
	if _tree.is_empty():
		_rebuild_tree()
	return _find_clickable(_last_mouse)


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_last_mouse = motion.position
		if _drag_scroll == "left":
			var lthumb := _left_thumb()
			var frac := 0.0
			if LEFT_BAR_RECT.size.y - lthumb.size.y > 0.0:
				frac = (motion.position.y - _drag_offset - LEFT_BAR_RECT.position.y) / (LEFT_BAR_RECT.size.y - lthumb.size.y)
			set_left_scroll(frac * left_scroll_max())
		elif _drag_scroll == "right":
			var rthumb := _right_thumb()
			var frac2 := 0.0
			if RIGHT_BAR_RECT.size.y - rthumb.size.y > 0.0:
				frac2 = (motion.position.y - _drag_offset - RIGHT_BAR_RECT.position.y) / (RIGHT_BAR_RECT.size.y - rthumb.size.y)
			set_right_scroll(frac2 * right_scroll_max())
		_queue_redraw_all()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_last_mouse = mb.position
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_drag_scroll = ""
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not mb.pressed:
				return true
			var dir := -1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			if LEFT_VIEW_RECT.has_point(mb.position) or LEFT_BAR_RECT.grow(4.0).has_point(mb.position):
				scroll_left_by(dir * SCROLL_STEP)
			elif RIGHT_VIEW_RECT.has_point(mb.position) or RIGHT_BAR_RECT.grow(4.0).has_point(mb.position):
				set_right_scroll(_right_scroll + dir * SCROLL_STEP)
			return true
		if mb.pressed and not PANEL_RECT.has_point(mb.position):
			close()
			_sfx_ui("ui_click")
			return true
		if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
			return true
		if CLOSE_RECT.has_point(mb.position):
			close()
			_sfx_ui("ui_click")
			return true
		for i in _tab_labels().size():
			if tab_rect(i).has_point(mb.position):
				set_tab(i)
				_sfx_ui("ui_click")
				_queue_redraw_all()
				return true
		if LEFT_BAR_RECT.grow(4.0).has_point(mb.position) and left_scroll_max() > 0.0:
			var lthumb := _left_thumb()
			if lthumb.has_point(mb.position):
				_drag_offset = mb.position.y - lthumb.position.y
			else:
				_drag_offset = lthumb.size.y * 0.5
			_drag_scroll = "left"
			var frac := (mb.position.y - _drag_offset - LEFT_BAR_RECT.position.y) / maxf(1.0, LEFT_BAR_RECT.size.y - lthumb.size.y)
			set_left_scroll(frac * left_scroll_max())
			return true
		if RIGHT_BAR_RECT.grow(4.0).has_point(mb.position) and right_scroll_max() > 0.0:
			var rthumb := _right_thumb()
			if rthumb.has_point(mb.position):
				_drag_offset = mb.position.y - rthumb.position.y
			else:
				_drag_offset = rthumb.size.y * 0.5
			_drag_scroll = "right"
			var frac2 := (mb.position.y - _drag_offset - RIGHT_BAR_RECT.position.y) / maxf(1.0, RIGHT_BAR_RECT.size.y - rthumb.size.y)
			set_right_scroll(frac2 * right_scroll_max())
			return true
		var hit := _find_clickable(mb.position)
		if not hit.is_empty():
			var from_left := LEFT_VIEW_RECT.has_point(mb.position)
			var changed := select_item(str(hit["id"]), not from_left)
			if changed:
				_sfx_ui("ui_click")
			_queue_redraw_all()
		return true
	return true
