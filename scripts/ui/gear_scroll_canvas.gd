# -*- coding: utf-8 -*-
## 滚动区内容画布：由父界面在 clip_contents 的 Control 里创建，回调负责画内容。
class_name GearScrollCanvas
extends PixelCanvas960

var draw_callback: Callable


func _draw() -> void:
	if draw_callback.is_valid():
		draw_callback.call(self)
