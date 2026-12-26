class_name RuleData
extends RefCounted
## 规则表读取辅助：优先读 data/*.json，带静态缓存；不依赖 autoload（便于纯逻辑单测）。

static var _cache: Dictionary = {}
static var _index_cache: Dictionary = {}


static func table(table_name: String) -> Array:
	if _cache.has(table_name):
		return _cache[table_name]
	var path := "res://data/%s.json" % table_name
	var rows: Array = []
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Array:
			rows = parsed
	_cache[table_name] = rows
	return rows


static func index(table_name: String) -> Dictionary:
	if _index_cache.has(table_name):
		return _index_cache[table_name]
	var idx: Dictionary = {}
	for row: Variant in table(table_name):
		if row is Dictionary:
			var rid := str((row as Dictionary).get("id", ""))
			if rid != "":
				idx[rid] = row
	_index_cache[table_name] = idx
	return idx


static func clear_cache() -> void:
	_cache.clear()
	_index_cache.clear()
