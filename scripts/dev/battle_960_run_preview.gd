# -*- coding: utf-8 -*-
## 跑动预览：只留骑士与石魔像，骑士从最左列跑到最右列（6 格），
## 验证格间插值 + 10 帧跑动循环。只用于截图/预览，不改动正式战斗布阵。
extends "res://scripts/scenes/battle_960.gd"

const KEEP := ["CH_001", "MON_003"]


func _ready() -> void:
	super._ready()
	# 去掉其它单位，避免九头蛇 2×2 的视觉/逻辑提前进入攻击距离
	for i in range(_units.size() - 1, -1, -1):
		var u: BattleUnit = _units[i]
		if KEEP.has(u.id):
			continue
		if is_instance_valid(_views[i]):
			_views[i].queue_free()
		_views.remove_at(i)
		_units.remove_at(i)
		sim.units.erase(u)
	for u: BattleUnit in _units:
		if u.id == "CH_001":
			u.x = 0
			u.y = 1
		elif u.id == "MON_003":
			u.x = 7
			u.y = 1
	_move_anim.clear()
	_update_visuals()
