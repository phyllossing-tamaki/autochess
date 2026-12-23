# -*- coding: utf-8 -*-
## 格位影响形状库（布阵锁定型光环用）。
## 坐标：+x = 玩家前方（向右），+y = 向下；偏移相对来源格 (0,0) = 来源自身（默认不含自身）。
## side=1（敌方朝向）自动镜像 x；所有格子最后按棋盘 bounds 裁剪并去重。
## 供 EffectResolver.resolve_targets / InfluenceAuras 预览与运行时共用。
class_name InfluenceShapes
extends RefCounted

const DEFAULT_BOUNDS := Rect2i(0, 0, 8, 4)

const SHAPES := {
	# 四邻 / 十字 1 格半径（同形状，两个别名都可用）
	"adj4": [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)],
	"cross1": [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)],
	"adj8": [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	],
	"diag4": [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)],
	# 前后直线（+x 前方，side=1 镜像）
	"line_front1": [Vector2i(1, 0)],
	"line_front2": [Vector2i(1, 0), Vector2i(2, 0)],
	"line_back1": [Vector2i(-1, 0)],
	"line_back2": [Vector2i(-1, 0), Vector2i(-2, 0)],
	"line_both1": [Vector2i(1, 0), Vector2i(-1, 0)],
	"line_both2": [Vector2i(2, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(-2, 0)],
	# 2×2 角块（3 格；include_self=true 时含自身共 4 格）
	"corner_2x2": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	# 同行 / 同列相邻 1~2 格
	"row_adj1": [Vector2i(-1, 0), Vector2i(1, 0)],
	"row_adj2": [Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(2, 0)],
	"col_adj1": [Vector2i(0, -1), Vector2i(0, 1)],
	"col_adj2": [Vector2i(0, -2), Vector2i(0, -1), Vector2i(0, 1), Vector2i(0, 2)],
}

const DISPLAY_NAMES := {
	"adj4": "四邻",
	"cross1": "十字",
	"adj8": "八邻",
	"diag4": "斜角四邻",
	"line_front1": "身前 1 格",
	"line_front2": "身前 2 格",
	"line_back1": "身后 1 格",
	"line_back2": "身后 2 格",
	"line_both1": "前后 1 格",
	"line_both2": "前后 2 格",
	"corner_2x2": "2×2 角块",
	"row_adj1": "同行相邻",
	"row_adj2": "同行 2 格",
	"col_adj1": "同列相邻",
	"col_adj2": "同列 2 格",
}


static func shape_names() -> Array:
	return SHAPES.keys()


static func has_shape(shape_name: String) -> bool:
	return SHAPES.has(shape_name)


static func display_name(shape_name: String) -> String:
	return str(DISPLAY_NAMES.get(shape_name, shape_name))


## 解析 effects.params：{"shape":"adj4","include_self":false}
## 兼容 params 为 JSON 字符串或已解析字典；缺省 shape=""、include_self=false。
static func parse_params(row: Dictionary) -> Dictionary:
	var raw: Dictionary = {}
	var p: Variant = row.get("params", "")
	if p is Dictionary:
		raw = p
	elif typeof(p) == TYPE_STRING:
		var text := str(p).strip_edges()
		if text != "":
			var parsed: Variant = JSON.parse_string(text)
			if parsed is Dictionary:
				raw = parsed
	var shape_name := str(raw.get("shape", "")).strip_edges()
	var inc_raw: Variant = raw.get("include_self", false)
	var include_self: bool = typeof(inc_raw) == TYPE_BOOL and inc_raw
	return {"shape": shape_name, "include_self": include_self}


## 形状格集合：相对 origin 偏移 + 越界裁剪 + 去重。
## side=0 朝右（玩家）；side=1 朝左（敌方，镜像 x）。
static func cells(
	shape_name: String,
	origin: Vector2i,
	bounds: Rect2i = DEFAULT_BOUNDS,
	side: int = 0,
	include_self: bool = false
) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not SHAPES.has(shape_name):
		return out
	var seen := {}
	if include_self and bounds.has_point(origin):
		seen[origin] = true
		out.append(origin)
	var mirror := 1 if side == 0 else -1
	var raw: Array = SHAPES[shape_name]
	for off: Vector2i in raw:
		var c := origin + Vector2i(off.x * mirror, off.y)
		if not bounds.has_point(c) or seen.has(c):
			continue
		seen[c] = true
		out.append(c)
	return out
