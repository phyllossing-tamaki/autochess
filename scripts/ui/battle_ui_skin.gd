class_name BattleUiSkin
extends Resource
## 战斗界面皮肤：把所有可替换的 UI 贴图/样式集中在一个资源里。
## 换皮只改 .tres（或场景上的 ui_skin），不用改脚本。
## 任意槽位留空时，battle_hud_960.gd 会退回代码绘制的默认样式，因此可以逐个替换。

@export_group("备战席")
## 576×64 整条备战席（9 槽 × 64），直接铺在 BENCH_RECT 上。
@export var bench_strip: Texture2D

@export_group("面板 / 格子 / 页签")
## 面板底与描边（九宫格）。留空用代码颜色。
@export var panel_style: StyleBoxTexture
## 背包格子。
@export var slot_style: StyleBoxTexture
## 未选中页签。
@export var tab_style: StyleBoxTexture
## 选中页签。
@export var tab_active_style: StyleBoxTexture

@export_group("控件与图标")
## 32×32 装备图标横排，第 N 格 = EQP_00N，最后一格是通用图标。
@export var item_icon_atlas: Texture2D


func is_empty() -> bool:
	return bench_strip == null \
		and panel_style == null \
		and slot_style == null \
		and tab_style == null \
		and tab_active_style == null \
		and item_icon_atlas == null
