# 960×540 原生垂直切片（2026-12-04）

> 目标：验证 960 canvas + 2× NEAREST 显示在**背景 / 棋盘 / 单位 / UI / 中文文本**上是否成立。
> 结论：布局、文本、64px 单位均成立；单位密度已与 2px 背景一致。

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
| 单位 | 普通 64×64（内容 52，脚底 60）；Boss 128×128（内容 88，脚底 120）；`unit_view_64.tscn` / `_64.png` |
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

## 2. 64px 单位管线

`tools/art/make_unit_64.py`：

| 单位 | 源 | 目标 |
|---|---|---|
| paladin | 128×128 / 80 帧 | 64×64，缩放 0.553，24 色 |
| hero_sheet2 | 512×640 / 4×5 帧 | 256×320（64/帧），24 色 |
| golem | 128×128 / 内容 75×77 | 64×64，内容 52，24 色 |
| hydra | 256×256 / 内容 119×126 | 128×128，内容 88（Boss），32 色 |
| stone dragon | 256×256 / 内容 195×169 | 128×128，内容 88（Boss），32 色 |
| shadow | 72×24 | 36×12 |

- 同单位使用全局缩放，避免逐帧抖动；`NEAREST` 保持硬边。
- 共享色板 + 二值 alpha + 清孤立点；golem 从 1549 色/96% 孤立点降到 24 色/<1%。
- paladin 生成 `paladin_64/` + `paladin_view_64.tscn`；`unit_view_64.tscn` 使用 `compact = true` 的 HUD（32×3 血条、3px 星/状态）。
- 对比：`docs/rika-test/battle_960_units_compare.png`（0.5× 旧 / 56px 原色 / 52px 24色）。

## 3. 运行与截图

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

## 4. 结果

- 960 原生截图：`docs/rika-test/battle_960_native.png`（52px 内容 / 24–32 色）
- 2× 显示：`docs/rika-test/battle_960_2x.png`
- SubViewportContainer 2×：`docs/rika-test/battle_960_preview.png`
- 0.5× 旧单位对照：`docs/rika-test/battle_960_units05_*.png`
- 56px 原色（碎）对照：`docs/rika-test/battle_960_units56_*.png`
- 中文 UI 在 12–14px 原生下可读，2× 后清晰。
- 棋盘选中/悬停线 1px 原生（2px 显示），不再过粗。
- 单位位置、HP 条、阴影、BENCH 8 槽都对齐。
- 单位颜色/杂色对比：`battle_960_units_compare.png`。

## 5. 已知差异

1. **Boss 足迹**：Boss 用 128 画布、内容 88，但 `BattleSim` 仍是 1 格；九头蛇在边格会溢出棋盘。需要 2×2 footprint/占位。
2. **只迁了 5 个单位**：paladin / hero / golem / hydra / dragon；其余单位尚未批量重导出。
3. **UI 是切片占位**：只有 TOP/LEFT/RIGHT/BENCH 面板和示例文字，没有商店/羁绊真实数据。
4. **无 DOF**：切片背景直接用 sharp，未接 960 blur + shader。
5. **1920 仍是运行时**：`battle.tscn` 继续用 a2_12b；960 只是并行切片。

## 6. 下一步

- 批量重导出其余单位（64px 普通 / 128 Boss）。
- Rika 角色：API `--size 64` 实际输出 128，压缩会碎；**改网页端 64（真 64）**。网页法师已上棋盘（`battle_960_mage.tscn`），未替换现有资产；详见 `docs/rika_unit64_test.md`。
- Boss 2×2 footprint + 占位/移动逻辑。
- 180 宽 UI 面板 + 12px 中文像素字体定稿。
- 960 项目 viewport 设置（或保留 SubViewportContainer）。
- 商店/备战席交互。

---

*2026-12-04 建立。*
