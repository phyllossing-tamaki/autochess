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

1. **Boss 足迹**：已改为 2×2/3×3 占位（见 §10），`BattleSim` 做矩形距离 + 占位碰撞；仍无绕路寻路。
2. **只迁了 5 个单位**：paladin / hero / golem / hydra / dragon；其余单位尚未批量重导出。
3. **UI 是切片占位**：只有 TOP/LEFT/RIGHT/BENCH 面板和示例文字，没有商店/羁绊真实数据。
4. **无 DOF**：切片背景直接用 sharp，未接 960 blur + shader。
5. **960 已是正式运行时（2026-12-07）**：`scenes/main.tscn` → `battle_960.tscn`；1920 `battle.tscn` 保留为历史对照。

## 6. 下一步

- 批量重导出其余单位（64px 普通 / 128 Boss）。
- Rika 角色：API `--size 64` 返回 **128 画布、内容 46–51px**（2026-12-06 实测 12 个单位），可 **1:1 放进 64 格**，不需要再缩放；旧的“压缩会碎”只发生在把 128 内容硬缩到 64 的路径。见 §7。
- Boss 2×2 footprint + 占位/移动逻辑（2026-12-07 已完成，见 §10）。
- 180 宽 UI 面板 + 12px 中文像素字体定稿。
- 960 项目 viewport 设置（或保留 SubViewportContainer）。
- 商店/备战席交互。

## 7. 2026-12-06：Rika 64 原生 + pixel finish + 描边修正

### 7.1 生成参数

```bash
python tools/rika/rika_client.py character \
  --prompt "<...> the character occupies about 52 of 64 pixels in height ... 24-32 colors" \
  --size 64 --style Retro --color <16 anchors> --cutout --tolerance 14 --out docs/_local/units64
```

- `--size 64` → **128×128 画布**，内容 46–51px，垂直居中（bbox y≈41–91）。
- 内容 ≤ 0.8 格，**不用缩放**，直接 1:1 放进 64 格；`--size 128` 会画满 100px，才需要缩。
- 12 个单位实测内容：knight 38×50、ranger 59×49、mage 33×46、goblin 38×47、warrior 35×47、
  rogue 47×47、priest 35×50、warlock 47×47、paladin 48×48、skeleton 37×47、wolf 75×50、slime 58×51。

### 7.2 finish 规格（`tools/art/finish_units64.py`）

| 步骤 | 规则 |
|---|---|
| alpha | 二值：`A >= 128 → 255`，其余 0 |
| 限色 | 中位切分 **32 色**（Rika 原始 60–100 色） |
| 画布 | 64×64，内容**水平居中**、**脚底 y=60**；四足怪若宽于 64，画布自适应加宽（不裁切） |
| 描边 | **只把剪影内侧第 1 圈改成该单位调色板里最深的颜色**，不向外扩、不新增颜色；纯黑统一抬到 `#0A090F` |
| 摆放 | 游戏内按**内容包围盒中心 x** + **内容底边 y** 对齐格子，不按画布中心 |

描边为什么不能外扩：外扩（3×3 膨胀）会把 Rika 自带的 1px 深边变成 2px，并把头顶最上面一行
从 2–7px 撑到 10–13px，看起来“头顶是平的”。内侧压暗保持剪影尺寸不变：

| 单位 | 旧·外扩 头顶前 4 行 | 新·内侧 |
|---|---|---|
| knight | 12 / 15 / 17 / 19 | 6 / 10 / 13 / 15 |
| mage | 10 / 18 / 22 / 26 | 2 / 8 / 14 / 18 |

### 7.3 试点产出

- `docs/_local/units64_final/*.png` + `manifest.json`（12 个，64 画布）
- 对照：`docs/_local/units64_final_contact.png`（6×）、`docs/_local/units64_final_960.png`
- 描边对比：`docs/_local/outline_variants.png`
- **不占格**：wolf 75 宽，占约 1.2 格；Boss 仍按 128/88。

### 7.4 与 ASF 的关系

ASF 的 pixel finish 思路已落到 `finish_units64.py`；ASF 本身作为生成/动画管线接入 Rika 的补丁与成本见
`docs/asf_rika_route.md`。

## 8. 地图 960 切片（2026-12-07）

已确认的 4 张地图都产出 960×540：

| 地图 | 960 目录 |
|---|---|
| A2-12b 遗迹庭院 | `assets/sprites/maps/a2_12b_960/` |
| A2-14 关卡前庭 | `assets/sprites/maps/a2_14_checkpoint_960/`（默认切片背景） |
| A2-15 采石场 | `assets/sprites/maps/a2_15_quarry_960/` |
| A2-16 菌菇湿地 | `assets/sprites/maps/a2_16_fungal_960/` |

生成：`python tools/art/make_map_960.py --all`

**固定管线（2026-12-07 起）**：

```
raw (2730–2752) → PerfectPixel median auto → pad 480×270
  → [可选色相带偏移] → 量化 64 色 → NEAREST 2× → 960×540
bg_blur = 1920 bg_blur → LANCZOS 960
```

- **从 raw 出发**，不经过 1920 成品，避免二次重采样。
- PerfectPixel 的 `median` 采样保边，比 PIL `BOX` 平均锐。
- `a2_12b`：raw 的 FFT 自动网格检测会失败，强制 480 又会 refine 到 441×249（pad 出黑边）；
  因此单独走 **1920 → 2×2 块中值 → 960**（1920 版已含 `hue 145–180 +30°`）。
- `a2_12_raw` 的 FFT 自动网格会返回 None，工具会自动退回 `--grid 480x270`。
- 其它图若 PP 输出 < 95% 目标网格，也自动回退到 1920 块中值。
- `bg_blur.png`：1920 的 `bg_blur.png` 直接 **LANCZOS** 降到 960（与 A2-14 现有文件逐像素一致）。
- 棋盘/单位/UI 不变：CELL 64、ORIGIN `224,121`。

预览场景与截图：

- `scenes/battle/battle_960_a2_12b.tscn` / `battle_960_a2_15.tscn` / `battle_960_a2_16.tscn`（玩家侧带动画，`anim_mode=true`）
- `docs/rika-test/battle_960_{a2_12b,a2_15,a2_16}_2x.png`
- 四联：`docs/rika-test/maps_960_contact.png`

### 8.1 为什么 960 背景要“缩小再放大”，以及糊的原因

> 历史背景：A2-14 最初是 `raw → PP median → 480 → 2×`（清晰）；A2-15/16 批量时误用了 `1920 成品 → BOX 480 → 2×`（糊）。
> 2026-12-07 已统一回 `raw → PP median`，见 §8。

旧链路（已废弃）：

```
raw 2752 → 1920 finalize → BOX 480×270 → 量化 64 色 → NEAREST 2× → 960
```

- 960 canvas 最终在 1920 屏上再拉伸 2×，所以 **1 个 480 艺术像素 = 4 个屏幕像素**。
- 单位是 1px art @960（2 屏幕像素），背景是 2px art @960（4 屏幕像素）→ **背景比单位粗 2 倍**，这是“糊”的主因。
- 缩到 480 的原因：PerfectPixel 检测 AI 地图固有网格约 4–6px（≈480×270 @1920），判断“1px 背景不自然”，并为了得到 **100% 2×2 干净块**。它优化的是“块干净”，不是“细节多”。
- **1920→480 是 BOX 平均**，细草/碎石/菌簇被抹平；再叠加一次重采样和重复量化，糊得更明显。

对比：

- `docs/rika-test/map960_booth_compare.png`：售票亭/栏杆 3×，480 网格 2px 台阶 vs `raw→960` 的 1px 台阶。
- `docs/rika-test/map960_sharpness.png`：整图 + 石面 2×。

**2× NEAREST 本身不糊；丢细节的是前面的 1920→480 BOX。** 固定管线改为 raw→PP median，一次采样、保边。

### 8.2 为什么 A2-14 清晰，A2-15/16 糊（2026-12-07）

同样是 480 艺术网格、64 色、2×2 块，差别在**采样来源和方法**：

| | A2-14（清晰） | A2-15/16（原先，糊） |
|---|---|---|
| 输入 | **raw 2752** | **1920 成品**（已量化 + 压边） |
| 采样 | PerfectPixel **median**（原生网格，保边） | PIL **BOX 平均**（4×4 取均值） |
| 重采样次数 | 1 次 | 2 次（raw→1920→480） |
| 量化 | 1 次 | 2 次（finalize 32 + 960 再 64） |
| 内容 | 大石板/大块面，抗平均 | 细草/碎石/菌簇，高频细节被平均掉 |

量化指标（960 sharp，灰度梯度 p99，越高越锐）：

| 图 | p99 |
|---|---:|
| A2-14 现有 | **80** |
| A2-15 1920→480 BOX | 62 |
| A2-16 1920→480 BOX | 71 |
| A2-15 raw→PP median | **79** |
| A2-16 raw→PP median | **86** |

结论：**A2-14 清晰不是因为它特殊，而是因为它走了“raw + median”**；A2-15/16 走的是“1920 成品 + BOX”，多一次重采样、多一次量化，且 BOX 平均把细节糊掉。

修复（已应用 2026-12-07）：对 A2-12b/15/16 用 A2-14 同款命令，并固化进 `tools/art/make_map_960.py`：

```bash
python tools/art/perfect_pixel_tool.py <raw>.png <out>.png \
  --grid auto --mode median --pad-to 480x270 --upscale 960x540
# 再量化到 64 色
```

- A2-15 p99 62 → **79**；A2-16 p99 71 → **86**。
- A2-12b 从 `a2_12_raw_2752.png` 生成后再做 `hue 145–180 +30°`。
- 对比：`docs/rika-test/map1516_pipeline_compare.png`（左：1920→480 BOX，右：raw→PP median）。
- 新四联：`docs/rika-test/maps_960_contact.png`；棋盘：`battle_960_{a2_12b,a2_15,a2_16}_2x.png`。

## 9. 正式运行时切换（2026-12-07）

决定：**正式运行时 = 960×540**，1920 场景降为历史对照。

`project.godot`：

```ini
[display]
window/size/viewport_width=960
window/size/viewport_height=540
window/size/window_width_override=1920
window/size/window_height_override=1080
window/stretch/mode="viewport"
window/stretch/aspect="keep"
```

- `viewport` 拉伸：先渲染 **960×540**，再整数 2× 到 1920×1080；
  `canvas_items` 会在 1920 分辨率下渲染再缩放，不是 960 原生（实测 render=1886×1061）。
- 主场景：`scenes/main.tscn` 实例化 `scenes/battle/battle_960.tscn`。
- 纹理过滤：`rendering/textures/canvas_textures/default_texture_filter=0`（Nearest）。
- 自检：`godot --path . res://scenes/dev/runtime_probe.tscn`
  → `render=(960, 540)`；截图 `docs/_local/runtime_probe.png`。

后续（待做）：

- **正式场景角色阵容（2026-12-07 已切）**：`anim_mode=true`，用 `anim/knight_idle`、`ranger_attack`、`mage_cast` 三套动画（新 64 批次的动画版）；`units64` 静帧留给商店/备战席。
- **怪物不降采样**：使用原始 `monster_stone_dragon.png` / `monster_hydra.png` / `monster_golem.png`（128/256）；
  已按 §10 做 3×3 / 2×2 / 1×1 占位，不缩放、不降采样。
- 旧角色 `hero_sheet2_64` / `paladin_64`（UnitView）不再在正式场景引用，标记废弃。
- Boss 血条/名字 HUD 待做（占位已完成，见 §10）。
- 12 单位全量迁入 960 战斗。
- 商店/备战席/UI 真实数据。
- 1920 旧资产（hero_sheet2、怪物原图）逐步替换为 64/128 新资产。
- DOF：960 切片目前没有 DOF；是否在 960 上补需要单独评估。

---

## 10. Boss 2×2 占位（2026-12-07 拍板）

怪物继续用**原始 128/256 资产 1:1 摆放**，不降采样；用占格数解决溢出。

| 怪物 | 原始画布 | 内容 bbox | 占格 | 落点（左上） | 说明 |
|---|---|---:|---|---|---|
| 石龙 `MON_001` | 256 | 195×169 | **2×2** | (5,1) | **拍板：碰撞 2×2、贴图 1:1 溢出**（不缩放/不降采样；视觉约 3×2.6 格） |
| 九头蛇 `MON_002` | 256 | 119×126 | **2×2** | (3,2) | 2 格内 1:1 放下 |
| 魔像 `MON_003` | 128 | 75×77 | **1×1** | (3,1) | 内容 ≈1.2 格，左右各溢 5–6px；放第 1 行避免顶出棋盘上沿；**拍板 1×1**（2×2 会让小怪占 4 格） |

### 10.1 数据与移动

- `BattleUnit.footprint: int = 1`：N×N 格，`(x, y)` 是**左上格**；`from_row` 支持可选 `footprint` 字段。
- `cell_rect() -> Rect2i`：占位矩形。
- `distance_to()`：矩形边距的切比雪夫距离（贴边 = 1，重叠 = 0）；普通单位结果与旧版一致。
- `next_step(target, bounds, y_first)`：单步原始候选（保留给测试/特殊逻辑）；实际移动由 `BattleSim._choose_step()` 决定：**BFS + 8 方向贪心回退**，见 `docs/pathfinding.md`。
- `BattleSim.bounds = Rect2i(0,0,8,4)`；`can_occupy()` 拒绝越界与和其它存活单位重叠的落点。
- 攻击射程仍按占位边缘算：2×2 龙 range 1 能打到贴边单位。

### 10.2 表现

- 脚底锚点 = 占位矩形**底边中点**：`ORIGIN + (x·64 + f·32, y·64 + f·64 − 4)`。
  1 格与旧版完全一致（32,60）；3 格为 (96,188)。
- 阴影 = `36×12 × footprint`，不新增贴图。
- `show_footprints=true`：在棋盘上画每个单位的占位框 + `N×N` 标签（调试/评审）。
- **Boss HUD 面板**：棋盘下方、备战席上方（y≈386）按行显示存活 Boss（footprint ≥2）：
  名字 + 状态（待机/移动/攻击/施法）+ 血条 + `hp/max_hp`；1×1 怪物不显示。
- `pause_sim=true`：开战不推进 tick，便于看初始占位。
- 演示场景：`scenes/battle/battle_960_boss.tscn`（anim_mode + 占位框 + 暂停）。

### 10.3 验证（2026-12-07 已实跑）

- 本机 Godot **4.7.2.stable（WinGet `godot.exe`）**。
- 单测：`godot --headless --path . -s res://scripts/dev/test_battle.gd` → **17/17 通过**
  （新增 `_test_footprint_distance` / `_test_footprint_occupancy`）。
- 寻路单测：`godot --headless --path . -s res://scripts/dev/test_pathfinding.gd` → **6/6 通过**
  （2×2 绕行、确定性、3×3 无路）。
- 引擎截图（`battle_960_boss.tscn`，占位框 + 暂停）：

  ```bash
  godot --path . --script res://scripts/dev/capture_battle_960.gd -- \
    res://docs/rika-test/battle_960_boss_native.png \
    res://docs/rika-test/battle_960_boss_2x.png \
    res://scenes/battle/battle_960_boss.tscn
  ```

  产出 `docs/rika-test/battle_960_boss_native.png`（960×540）与 `_2x.png`（1920×1080）。
- 实跑 `battle_960.tscn` 连续 8 帧（0.5s 间隔）无报错，玩家推进/怪物攻击正常。

### 10.4 已知限制

- **魔像 1×1 是拍板结果**：与「Boss 2×2」区分开；2×2 会让 75×77 的小怪白占 4 格。要完全包住它只能改 2×2 或缩放。
- **寻路**：BFS + 8 方向已实现（2026-12-07）；2×2 可绕行；**3×3 若使用，在 4 行棋盘被 row 1 单位挡住仍无解**（当前 Boss 已改 2×2），见 `docs/pathfinding.md`。
- Boss 没有独立血条/名字 HUD（沿用 `_draw` 的阴影层）。
- 多单位重叠时绘制顺序仍按添加顺序，未做 y-sort。

---

*2026-12-04 建立；2026-12-06 补 §7；2026-12-07 补 §8–§10。*
