# 960×540 原生垂直切片（2026-12-04）

> 目标：验证 960 canvas + 2× NEAREST 显示在**背景 / 棋盘 / 单位 / UI / 中文文本**上是否成立。
> 结论：布局与文本成立；单位仍需 64px 重导出才能和 2px 背景同密度。

---

## 1. 构成

| 项 | 值 |
|---|---|
| 背景 | `assets/sprites/maps/a2_14_checkpoint_960/bg_sharp.png`（960×540，A2-14 pad 版） |
| 棋盘 | 8×4，**CELL 64**，ORIGIN `224,121` |
| 棋盘线 | `BoardView.line_width = 1.0`（960 原生 1px） |
| BENCH | `224,438 512×90` |
| TOP HUD | `12,12 936×48` |
| LEFT / RIGHT | `12,72 180×456` / `768,72 180×456` |
| 单位 | `UnitView` / `Sprite2D` 运行时 `scale 0.5`，FOOT_Y 60，阴影 36×12 |
| 显示 | 960×540 SubViewport → 1920×1080（2× NEAREST） |

`scripts/battle/board_view.gd` 已改为导出参数：

```gdscript
@export var cell_size: float = 128.0
@export var origin := Vector2(448.0, 242.0)
@export var cols: int = 8
@export var rows: int = 4
@export var line_width: float = 2.0
```

1920 场景用默认值（CELL 128 / 448,242 / 2px），960 场景覆盖为 64 / 224,121 / 1px。

## 2. 运行与截图

```bash
# 960 原生 + 2× 预览截图
godot --path . --script res://scripts/dev/capture_battle_960.gd -- \
  res://docs/rika-test/battle_960_native.png \
  res://docs/rika-test/battle_960_2x.png

# SubViewportContainer 2× 预览截图
godot --path . --script res://scripts/dev/capture_battle_960_preview.gd -- \
  res://docs/rika-test/battle_960_preview.png

# 交互预览场景
godot --path . scenes/dev/battle_960_preview.tscn
```

## 3. 结果

- 960 原生截图：`docs/rika-test/battle_960_native.png`
- 2× 显示：`docs/rika-test/battle_960_2x.png`
- SubViewportContainer 2×：`docs/rika-test/battle_960_preview.png`
- 中文 UI 在 12–14px 原生下可读，2× 后清晰。
- 棋盘选中/悬停线 1px 原生（2px 显示），不再过粗。
- 单位位置、HP 条、阴影、BENCH 8 槽都对齐。

## 4. 已知差异

1. **单位密度**：当前是 128 图 `scale 0.5`，在 960 下是 0.5px/源像素，2× 后约 1px 屏显；背景是 2px 块，密度不一致。  
   → 真 2px 世界需要把单位重导出为 **64px 画布（内容 56–60）**，Boss 128（内容 90–110）。
2. **UI 是切片占位**：只有 TOP/LEFT/RIGHT/BENCH 面板和示例文字，没有商店/羁绊真实数据。
3. **无 DOF**：切片背景直接用 sharp，未接 960 blur + shader。
4. **1920 仍是运行时**：`battle.tscn` 继续用 a2_12b；960 只是并行切片。

## 5. 下一步

- 64px 单位 SpriteFrames / 静态切片各一版，确认 2px 密度。
- 180 宽 UI 面板 + 12px 中文像素字体定稿。
- 960 项目 viewport 设置（或保留 SubViewportContainer）。
- 64px BoardView/商店/备战席交互。

---

*2026-12-04 建立。*
