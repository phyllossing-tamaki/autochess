# 战斗地图规格（单布局）

> 状态：**已定稿**。唯一生产布局 = **1920×1080 / 8×4 / 格 128 / 商店 separate**。
> 决策依据：`docs/art_decisions.md` D1 / D2 / D3。
> 评审图：`docs/battle_board_128_1920_mock.png`、`docs/battle_board_128_compare.png`。
> 旧 96 / 1600×900 / 五变体方案已作废，仅作历史参考，不再生产。

---

## 1. 分辨率与网格

| 项 | 值 |
|---|---|
| 逻辑分辨率 | **1920×1080**，`canvas_items` + `keep`，1:1（4K 下 2×） |
| 棋盘 | **8×4 格**，格 **128×128**，共 1024×512 |
| 单位 | 普通 128×128 画布，内容高 96–112，脚底 y=120；Boss 256 |
| 安全边距 | 24px |
| 纹理过滤 | Nearest；mipmaps 关；禁止小数缩放 |

## 2. 布局（唯一）

| 区域 | 矩形 (x, y, w, h) | 说明 |
|---|---|---|
| TOP HUD | `24, 24, 1872, 96` | 回合 / 计时 / 血量 |
| LEFT | `24, 144, 360, 912` | 上：羁绊；下：装备 |
| **BOARD** | `448, 242, 1024, 512` | 8×4×128，运行时棋盘层 |
| BENCH | `448, 876, 1024, 180` | 8 槽，贴底 |
| RIGHT | `1536, 144, 360, 912` | 信息 / 商店面板，可开关 |
| SHOP | — | **独立可开关面板**，背景不预留商店条 |

- 背景铺满 1920×1080；UI 区用冷灰蓝 + 纹理与地图区分，**不留纯黑空块**。
- 代码基准：`CELL 128`、`ORIGIN (448, 242)`（`scripts/scenes/battle.gd` / `scripts/battle/board_view.gd`）。
- 棋盘与左右栏间距 64px，与 bench 间距 122px。
- **2026-12-03 切换**：运行时从旧的 `ORIGIN (328,242)` / 左右 240+480 改为居中布局 `448,242`、左右各 360；`battle.tscn` 使用 `a2_12b/bg_sharp.png` + DOF（2026-12-03 晚由 07h → a2_12 → a2_12b）。

## 3. 做法：背景直用 + BoardView 覆盖层（原 C 方案）

### 3.1 分工

| 层 | 由谁提供 | 内容 |
|---|---|---|
| 背景 | AI 生成 + 二次像素化 | 连续地表、遗迹、植被、光照氛围；**不烘焙格子** |
| 棋盘 | **运行时** `BoardView` 覆盖层 | 背景直接作为棋盘视觉；只画 hover/选中/不可放置描边，不画 tile 图片 |
| 道具/大植物 | 允许烘焙；独立 sprite 按需 | 拱门/断墙/水池/碎石/树冠可进背景；需要 y-sort、交互、复用的物件才拆 sprite，接触阴影单独一层 |

### 3.2 背景硬约束（写进 prompt）

- **灰盒只用纯灰阶区域框**，不画草/泥/石/水材质色、纹理、小物件；见 `docs/map_graybox_rule.md`。
- **背景采用无描边/平涂色块方案**：深色只做平面阴影块/裂缝，不画 1px 轮廓线；见 `docs/no_outline_workflow.md`。
- `top-down orthographic`、`full-bleed background`、`continuous flat ground plane`；
- **禁止** `2.5D / perspective / raised platform / dais / rim / border / stone edging / retaining wall / cliff / slab seams / grid lines / side faces / drop shadows`；
- 中央用 `open flat clearing`，不要用 `arena`；
- 棋盘区域内**禁止**柱子、立柱、大石块、树、建筑等影响战斗和摆子的物体；
- **允许烘焙**拱门、断墙、水池、碎石、树冠（2026-12-03 决定）；独立 props 只用于需要 y-sort、交互、复用的物件。墙不要围成封闭矩形把棋盘框死；
- 允许苔藓、藤蔓、草簇、小石块、泥地、裂缝；
- 无文字、无 UI 图标、无角色；
- 提示词里**不要加风格参考图**，否则 Rika 会忽略 1920×1080 的 UI 分区。

### 3.3 生产流程

```bash
# 1) Rika 无描边配方出图
python tools/art/run_a2_12.py

# 2) 1px / 64 色 / 不额外压暗边缘
python tools/art/finalize_map.py \
  docs/_local/a2_12_0.png \
  docs/_local/a2_12_1px64.png \
  --size 1920x1080 --block 1 --colors 64 --outline 0

# 3) 提亮/提饱和
python tools/art/brighten_flat.py \
  docs/_local/a2_12_1px64.png \
  docs/_local/a2_12_1px64_bright.png \
  --sat 1.04 --val 1.06 --add 1

# 4) 去背景描边
python tools/art/deoutline.py \
  docs/_local/a2_12_1px64_bright.png \
  docs/_local/a2_12_1px64_bright_deoutline.png 30

# 5) 色相族不足时补青绿（A2-12b）
python tools/art/hue_shift_band.py \
  docs/_local/a2_12_1px64_bright_deoutline.png \
  docs/_local/a2_12b_hue30.png --hue-lo 145 --hue-hi 180 --shift 30

# 6) 硬门槛 + 景深预览
python tools/art/check_map_quality.py docs/_local/a2_12b_hue30.png
python tools/art/make_preview_1920.py \
  --src docs/_local/a2_12b_hue30.png \
  --out docs/rika-test/a2_12b_preview_360.png \
  --dof 6 --dof-sharp-top 0.16 --dof-sharp-bottom 0.80 --dof-feather 0.14 --layout 360
```

- 正式规格：`docs/no_outline_workflow.md`。
- 当前运行时：`assets/sprites/maps/a2_12b/bg_sharp.png`（a2_12b，hues 7 PASS）。
- 上一版：`assets/sprites/maps/a2_12/`（hues 6/12）；07h 为备选。
- 运行时景深：预烘焙 sharp/blur 两张 + shader 按 UV.y 混合；UI/棋盘/单位在后处理之后叠加。
- 输出放 `docs/_local/` 评审，定稿后再进 `assets/sprites/maps/`。

### 3.4 UI 压暗

- **不要**把 UI 压暗烘进背景图。
- UI 面板是独立控件，用半透明底 + 边框；背景保持完整亮度。
- 若需要“分区感”，用背景自身的材质/明度差，不用整块黑罩。

## 4. 棋盘层（运行时，BoardView）

- **不铺 TileMap、不画地砖、不做 ±4% 棋盘格**；背景图直接作为棋盘视觉。
- `BoardView` 只负责：
  - 8×4 / 128 / `ORIGIN (448,242)` 的格子命中；
  - hover 1–2px 描边；
  - 选中 / 不可放置 / 敌方半场提示；
  - `cell_clicked` 信号。
- 可放置：青蓝 `#54A6C3` 单格描边 + 低透明填充；不可放置：品红 `#E05AA8`，面积尽量小。
- 网格线不在正式战斗常驻，只在放置/悬停时局部显示。
- **tileset legacy**：`board_tiles_128.png` / `board_tileset.tres` 仅为 `map_layer_test` 保留，
  正式战斗不使用；只有改做程序化/随机地图时才恢复 TileSet + autotile（见 `art_tileset_pipeline.md`）。

## 5. 验收清单

- [ ] 背景 1920×1080，铺满，无黑边。
- [ ] 背景无 1px 轮廓线；深色只做平面阴影块/裂缝。
- [ ] 平滑景深后，棋盘/单位仍清晰；上下背景柔化。
- [ ] 通过 `tools/art/check_map_quality.py`：val>=0.52 / 色相族>=7 / 主色相<=40% / 采样色数>=17,000。
- [ ] 棋盘区是**平地**：无凸起、无侧面、无投影、无缝、无网格线。
- [ ] 棋盘区内无柱子 / 大树 / 建筑 / 大石块。
- [ ] UI 区没有烘进背景的黑色压暗块。
- [ ] 无文字、无图标、无角色。
- [ ] 像素化后色块 ≤2px（远景可 2px），无平滑径向渐变。
- [ ] 与 `docs/art_style_guide.md` 的层深色板一致。

## 6. 文件

| 文件 | 用途 |
|---|---|
| `docs/battle_map_1920_layout.png` | 1920 布局标注图（8×4 网格 + 坐标） |
| `docs/battle_map_1920_seamless_graybox.png` | 无边界草地空地（连续林地） |
| `docs/battle_map_1920_seamless_dirt_graybox.png` | 无边界泥土地空地（历史） |
| `docs/battle_map_1920_a2_02_pure_graybox.png` | **当前灰盒**：纯灰阶区域框（无描边流程） |
| `docs/rika-test/a2_12b_preview_360.png` | **当前运行时预览**：a2_12b（色相补丁版）+ 平滑景深 |
| `docs/rika-test/runtime_360_a2_12b.png` | **运行时 1:1 截图**：a2_12b + DOF + BoardView |
| `docs/rika-test/shallow_terrains_v3.png` | 浅层地形候选：关卡前庭（原版）/ 采石场 b2 / 菌菇湿地 b3 |
| `docs/rika-test/a2_12_vs_12b.png` | A2-12 vs A2-12b 对比（hues 6 → 7） |
| `docs/rika-test/a2_12_vs_12b_detail.png` | 细节对比：差异裁切 + 指标 + 色相直方图 |
| `docs/rika-test/a2_13_preview_360.png` | A2-13 重跑预览（hues 7 / top 47% FAIL，不采用） |
| `docs/no_outline_workflow.md` | **正式工作流**：无描边/平涂 + 景深 |
| `docs/rika-test/a2_05_vs_06.png` | A2-05 vs A2-06 对比 |
| `docs/battle_map_1920_a2_02_pure_graybox.png` | 上一版纯灰阶灰盒（A2-02 pure） |
| `docs/rika-test/a2_pure_a_old_1px64.png` | 上一版 A2 pure 1px/64 |
| `docs/rika-test/a2_graybox_compare.png` | 彩色灰盒 vs 纯灰阶区域框对比 |
| `docs/rika-test/battle_map_1920_v3_final.png` | 旧 v3 泥土地终稿（历史） |
| `docs/rika-test/battle_map_1920_v3_preview.png` | 旧 v3 成品 + 棋盘/UI/单位预览（历史） |
| `docs/rika-test/battle_map_1920_v3_final_soft.png` | v3 轻描边版（50 / 0.85） |
| `docs/rika-test/battle_map_1920_v3_final_no_outline.png` | v3 无描边版 |
| `docs/rika-test/battle_map_1920_v3_final_1px48.png` | v3 1px / 48 色版 |
| `docs/rika-test/battle_map_1920_v3_final_1px64.png` | v3 1px / 64 色版（当前推荐） |
| `docs/rika-test/battle_map_1920_v3_preview_1px64.png` | v3 1px/64 + 棋盘/UI/单位预览 |
| `docs/rika-test/battle_map_1920_v3_preview_dof_smooth.png` | 1px/64 + 平滑上下景深 |
| `docs/rika-test/battle_map_1920_ground_1px64.png` | ground-only 背景：只有地面/草/苔藓，无 props |
| `docs/rika-test/props_preview_1px.png` | ground-only + 118 角色 + 独立 props 合成预览（当前推荐） |
| `assets/sprites/props/{crate,gear,low_wall,tree}.png` | 独立道具 sprite |
| `docs/rika-test/v3_1px_vs_2px.png` | 1px vs 2px 局部对比 |
| `docs/rika-test/dof_compare.png` | 景深：无/轻/平滑/强对比 |
| `docs/rika-test/battle_map_1920_v3_preview_dof_smooth.png` | 推荐景深预览（r=6，上下背景模糊） |
| `docs/rika-test/scale_compare_try2_vs_v3.png` | try2 vs v3 尺度对比图 |
| `docs/rika-test/v3_edge_compare.png` | 无/轻/重描边局部对比 |
| `docs/rika-test/battle_map_1920_try2_dirt_final.png` | 上一版 try2 泥土地终稿 |
| `docs/battle_board_128_1920_mock.png` | 1920 布局评审图（旧） |
| `docs/battle_board_128_compare.png` | 128 与旧 96 比例对比 |
| `assets/sprites/maps/placeholder/bg_1920x1080.png` | 运行时占位背景 |
| `assets/sprites/maps/placeholder/board_tiles_128.png` | 128 占位地砖（4 变体） |

生成脚本：`tools/art/make_graybox_1920.py`。

---

*2026-12-02 重写为单布局。旧五变体文案作废。*
