# 交接（2026-12-07）

> 新会话先读本页 + `docs/native_960_slice.md` + `docs/art_todo.md`。

## 1. 当前状态（已提交）

- **正式运行时 = 960×540**
  - `project.godot`：viewport `960×540`、窗口 `1920×1080`、`stretch=viewport` + `keep`、Nearest。
  - `scenes/main.tscn` → `scenes/battle/battle_960.tscn`。
  - 1920 的 `battle.tscn` / `battle.gd` 保留为历史对照，不再作为入口。
- **正式战斗阵容**
  - `battle_960.tscn` 已设 `anim_mode=true`：knight idle / ranger attack / mage cast。
  - 旧角色 `hero_sheet2_64`、`paladin_64`（UnitView）正式场景不再引用，标记废弃。
  - `assets/sprites/units/units64/` 的 12 个静帧保留给商店/备战席。
- **怪物不降采样**
  - 使用原始 `monster_stone_dragon.png` / `monster_hydra.png` / `monster_golem.png`（128/256）。
  - **Boss 占位（2026-12-07）**：`BattleUnit.footprint`（1/2/3）表示 N×N 格；
    龙 `3×3`、九头蛇 `2×2`、魔像 `1×1`（内容 ~1.2 格，允许 5–6px 溢出）。
  - 占位感知：`cell_rect()` / `distance_to()`（矩形边距）、`BattleSim.can_occupy()`
    （不越界、不与存活单位重叠）、`next_step()`（每 tick 只挪 1 格，主轴被挡换另一轴）。
  - 表现：脚底 = 占位底边中点，阴影 `36×12 ×footprint`；`show_footprints=true` 画占位框。
  - 演示场景：`scenes/battle/battle_960_boss.tscn`（`pause_sim=true`，开局静止看占位）。
  - 已用本机 Godot **4.7.2** 实跑：`test_battle.gd` 17/17；截图
    `docs/rika-test/battle_960_boss_native.png` / `_2x.png`。
- **地图 960（4 张确认）**
  - `a2_12b` / `a2_14_checkpoint` / `a2_15_quarry` / `a2_16_fungal` 的 `*_960/`。
  - 固定管线：raw → PerfectPixel median → pad 480×270 → 量化 64 → NEAREST 2×；
    blur = 1920 blur LANCZOS。脚本 `tools/art/make_map_960.py`。
  - A2-12b 例外：PP 自动网格失败，用 1920 → 2×2 块中值。
- **攻速系统**
  - `BattleUnit.atk_speed` / `atk_cd` 为 float；`atk_cd += atk_speed` 保留小数余量。
  - 动画 `speed_scale = clamp(clip/interval, 0.5, 2.5)`，idle 重置 1.0。
  - 演示：`battle_960_speed.tscn`（1.5s→1.00×、1.0s→1.50×）、`battle_960_equip.tscn`（+30%→1.30×）。

## 2. 最近提交

```text
099838b test(battle): Godot 4.7.2 实跑 Boss 占位 + 引擎截图；魔像挪到第 1 行
1e984ae docs(handoff): 补 Boss 占位提交号
c0b664a feat(battle): Boss 2x2/3x3 footprint + 占位碰撞（原始怪物不降采样）
8176e8a feat(battle): 正式场景动画优先 + 怪物原始资产不降采样
79cffff feat(runtime): 正式运行时切到 960×540（窗口 2×，main→battle_960）
```

## 3. 已知问题 / 待做

1. **Boss HUD**：占位已做（龙 3×3 / 九头蛇 2×2 / 魔像 1×1），但 Boss 血条/名字/状态仍走 `_draw` 阴影层，没有 UnitView 的 HUD。
2. **寻路**：BFS + 8 方向已实现（2026-12-07），2×2 可绕行；**3×3 在 4 行棋盘被 row 1 单位挡住仍无解**（几何），需要 Boss 推挤/加高棋盘/改 2×2，见 `docs/pathfinding.md`。
3. **12 单位全量迁入**：目前正式战斗只有 3 个角色；其余 units64 静帧尚未进战斗。
4. **商店/备战席/UI 真实数据**：960 面板仍是占位。
5. **血条/HUD**：动画角色没有 UnitView 的 HUD；需要单独接。
6. **1920 旧资产清理**：hero_sheet2、怪物原图等逐步替换/归档。
7. **DOF**：960 当前没有；是否补待评估。
8. **工具外部路径**：`gen_anim3.py` / `plate_all_maps.py` 仍指向另一台机器的 ASF 仓库路径，不是项目根。
9. **本机 Godot 4.7.2（WinGet）已实跑**：`test_battle.gd` 17/17 通过；
   Boss 占位截图 `docs/rika-test/battle_960_boss_{native,2x}.png`；`battle_960.tscn` 连续 8 帧无报错。

## 4. 关键文件

- 运行时：`project.godot`、`scenes/main.tscn`、`scenes/battle/battle_960.tscn`、`scenes/battle/battle_960_boss.tscn`
- 战斗：`scripts/scenes/battle_960.gd`、`scripts/battle/{battle_sim,battle_unit,unit_view,anim_timing}.gd`
- 测试：`scripts/dev/test_battle.gd`（含 footprint/占位用例）
- 文档：`docs/native_960_slice.md`、`docs/anim_speed.md`、`docs/rika_web_animation.md`、`docs/art_todo.md`
- 地图：`tools/art/make_map_960.py`、`tools/art/perfect_pixel_tool.py`
- 动画：`tools/art/ingest_rika_web.py`、`assets/sprites/units/anim/`

## 5. 注意：WebP 会让上游 400

- 这个会话里贴过 `.webp`，上游模型（opencode-go / deepseek）报
  `[400102] The image or video format is not supported`。
- **不要在对话里 `read` `.webp`**；要发预览先转 PNG：
  `Image.open("x.webp").convert("RGB").save("x.png")`。
- 已把 `~/.config/opencode/opencode.json` 的 `media.image.max_base64_bytes` 设为 `500000`，
  新的读图会尽量重编码成 PNG/JPEG。

## 6. 新会话开场建议

```text
继续 960 正式运行时。先读 docs/handoff.md、docs/native_960_slice.md、docs/art_todo.md。
Boss 占位（2×2/3×3）已完成；下一步做 Boss HUD（血条/名字）或 12 单位全量迁入。
怪物仍用原始 128/256，不降采样。
```
