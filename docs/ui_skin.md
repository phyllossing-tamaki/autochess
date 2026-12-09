# 战斗界面皮肤（可替换 UI 贴图）

## 一句话

所有可换的 UI 贴图集中在 `assets/ui/battle_ui_skin.tres`（资源类型 `BattleUiSkin`），
换皮只改这个资源或场景上的 `ui_skin` 字段，不改 `battle_960.gd` 的绘制逻辑。
任意槽位留空 = 退回代码绘制的默认样式，所以可以逐个替换、逐块试。

## 资源与字段

| 字段 | 类型 | 作用 | 默认 |
| --- | --- | --- | --- |
| `bench_strip` | Texture2D | 512×64 整条备战席（8 槽 × 64） | 已接 `assets/sprites/ui/bench_strip_960.png` |
| `panel_style` | StyleBoxTexture | 面板底+描边（九宫格，可设边距） | 空 → 代码颜色 |
| `slot_style` | StyleBoxTexture | 背包 / 装备格子 | 空 → 代码颜色 |
| `tab_style` | StyleBoxTexture | 未选中页签（含翻页按钮底） | 空 → 代码颜色 |
| `tab_active_style` | StyleBoxTexture | 选中页签 | 空 → 代码颜色 |
| `arrow_left` / `arrow_right` | Texture2D | 翻页箭头 | 空 → 代码三角形 |
| `item_icon_atlas` | Texture2D | 8 个 24×24 图标横排 | 空 → 代码绘制图标 |

## 换贴图步骤

1. 把新图放进 `assets/sprites/ui/`（像素图建议关闭过滤，保持 Nearest）。
2. 打开 `assets/ui/battle_ui_skin.tres`，把对应字段指向新贴图；
   面板/格子/页签用 `StyleBoxTexture`，需要拉伸边距时在检查器里设 `Texture Margin`。
3. 想整套替换：复制一份 `.tres`，在场景根节点的 `ui_skin` 上换成新资源即可（不改脚本）。
4. 只想试某一项：其余字段留空，未设置的继续用代码样式。

## 代码位置

- 皮肤资源：`scripts/ui/battle_ui_skin.gd`（`class_name BattleUiSkin`）
- 默认皮肤：`assets/ui/battle_ui_skin.tres`，`battle_960.tscn` 已挂到根节点 `ui_skin`
- 绘制入口：`scripts/scenes/battle_960.gd`
  - `_draw_bench()` 备战席
  - `_panel()` 面板（`panel_style` 优先）
  - `_draw_tab()` 页签（`tab_style` / `tab_active_style`）
  - `_draw_page_arrow()` 翻页箭头
  - `_draw_inventory_icon()` 图标图集
- 没有 `ui_skin` 的场景（`battle_960_*.tscn` 等）会自动加载默认皮肤，行为一致。

## 截图调试

`scripts/dev/capture_battle_960.gd` 支持指定右栏页签：

```
godot --path . --resolution 960x540 -s res://scripts/dev/capture_battle_960.gd -- ^
  out_native.png out_2x.png res://scenes/battle/battle_960.tscn <right_tab 0|1> <damage_tab 0|1>
```
