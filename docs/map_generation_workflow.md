# 战斗地图生成工作流（灰盒 → Rika → 运行时背景）

> 尺寸与文件清单：`docs/battle_map_spec.md`
> 生成脚本：`tools/art/make_battle_map_layouts.py`
> Rika 调用：`tools/rika/rika_client.py map`

---

## 1. 先确认布局

五种组合：

| 组合 | 画布 | 商店 | 建议 |
|---|---|---|---|
| 8×4×96 inline | 1600×900 | bench 下方，5 卡 | ✅ 推荐先做 |
| 8×4×96 separate | 1600×900 | 独立可开关 | ✅ 商店开关方案 |
| 8×4×128 inline | 1920×1080 | bench 下方，5 卡 | ✅ 大棋盘 |
| 8×4×128 separate | 1920×1080 | 独立可开关 | ✅ 大棋盘 + 商店开关 |
| 8×4×128 separate @1600 | 1600×900 | 独立可开关 | ⚠️ 右侧 300 / 左侧 176，偏紧 |

128 inline @1600 放不下；128 separate @1600 可以，但右侧信息栏只能 300（18.75%）、左侧 176，且商店必须是独立界面。

## 2. 灰盒

- 背景**铺满全图**；UI 区用冷灰蓝 + 斜线纹理区分，不是纯黑空块。
- **战斗区是平地**：无凸起、无侧面、无投影；战斗区外可有草地、泥地、沼泽、遗迹、树。
- 棋盘区允许苔藓、藤蔓、小石块、草、泥地、裂缝；**不需要烘焙格子**（格子由鼠标悬停高亮）。
- 棋盘区**禁止**柱子/立柱、大石块、树、建筑等影响战斗和摆放棋子的物体。
- **石制地面**：1 块石板 = 1 格（96/128），8×4 块，接缝与格子对齐。
- **草地/泥地/沼泽**：不烘焙网格，地面自由。
- 棋盘尽量居中；左/右栏不重叠。
- 无文字、无 UI 图标、无角色。
- 亮灰底比纯黑底稳；纯黑大面积容易让 Rika `failed`。

产物（每个组合两张）：

```
docs/battle_map_96_inline_layout.png
docs/battle_map_96_inline_graybox.png
docs/battle_map_96_separate_layout.png
docs/battle_map_96_separate_graybox.png
docs/battle_map_128_inline_layout.png
docs/battle_map_128_inline_graybox.png
docs/battle_map_128_separate_layout.png
docs/battle_map_128_separate_graybox.png
docs/battle_map_128_separate_1600_layout.png
docs/battle_map_128_separate_1600_graybox.png
```

## 3. Rika 调用

以 96 inline 为例：

```bash
python tools/rika/rika_client.py map \
  --structure docs/battle_map_96_inline_graybox.png \
  --prompt "pixel art battle arena background, top-down 2.5D, full-bleed scene, large rectangular stone platform in the center, moss and small stones and grass and mud allowed on the platform, lush emerald grass around, sunlight dapples, red accent plants and ruins outside the platform, no pillars, no columns, no large rocks, no trees inside the platform, no grid lines, keep the top/right/bottom UI zones slightly darker and quieter" \
  --style Retro --bg Flat \
  --color "#3FAE6A" "#D9C7A3" "#E4574C" \
  --out docs/rika-test --prefix battle_map_96
```

关键：

- 要求严格跟随布局时：**不要加 `--style-ref`**。风格参考会压过结构图，生成独立的俯视概念图。
- `bg_style=Flat`，不要 Parallax；战斗背景不需要地平线。
- prompt 明确 `full-bleed`、`UI zones darker/quieter`、`no buildings on the board`。
- 2 积分，约 80s，输出 2730×1536（1600 结构图）。

## 4. 已测结论

| 输入 | 结果 |
|---|---|
| 暗色灰盒 + “no UI” | ❌ `failed / error`（大面积纯黑） |
| 提亮灰盒 + 俯视风格参考 | ✅ 成功，但输出 2048×2048 概念图，忽略 UI 分区 |
| 提亮灰盒，无风格参考 | ✅ 成功，输出 2730×1536，尊重 1600×900 布局；棋盘变石台，UI 区保持暗色 |
| **128 separate @1600 新灰盒** | ✅ 成功，2 积分，56s，2730×1536；中央石台与 8×4 棋盘矩形基本对位，四周 UI 区压暗；石台内草/苔藓/红植偏多 |
| **128 @1600 纯背景版** | ✅ 成功，2 积分，51s，2730×1536；无 UI 压暗、无网格；平台内有苔藓/小石块/草/泥，无柱子/大石/树 |
| **128 @1600 平地石板版** | ✅ 成功，2 积分，57s，2730×1536；8×4 块 128px 石板，1 块 1 格；平地无凸起/无侧面；柱子都在战斗区外 |
| **128 @1600 平地软地形版** | ✅ 成功，2 积分，187s，2730×1536；草地/泥地平地，无石板、无网格；矮墙在战斗区外；首次超时失败，重试成功 |
| **128 @1600 复杂石板版** | ✅ 成功，2 积分，69s，2730×1536；8×4 石板 + 遗迹墙/拱门/藤蔓/蕨类/红植/碎石，复杂度接近参考图；战斗区平地，柱子都在区外 |
| **128 @1600 复杂石板·无 UI 版** | ✅ 成功，2 积分，65s，2730×1536；无 UI 压暗/无暗带；8×4 石板 + 密集遗迹/拱门/藤蔓/蕨类；战斗区平地 |
| **128 @1600 复杂软地形版** | ✅ 成功，2 积分，55s，2730×1536；草地/泥地无网格 + 密集遗迹/拱门/藤蔓/蕨类/红植；复杂度接近参考图 |

- 旧结果：`docs/rika-test/battle_map_test3_0.png`（旧布局）。
- 新结果：`docs/rika-test/battle_map_128_1600_0.png`
- 对位预览：`docs/rika-test/battle_map_128_1600_preview.png`
- 纯背景：`docs/rika-test/battle_map_128_1600_pure_0.png`
- 平地石板：`docs/rika-test/battle_map_128_1600_flat_stone_0.png`
- 平地软地形：`docs/rika-test/battle_map_128_1600_flat_soft_0.png`
- 复杂石板：`docs/rika-test/battle_map_128_1600_complex_stone_0.png`
- 复杂石板无 UI：`docs/rika-test/battle_map_128_1600_complex_stone_pure_0.png`
- 复杂石板无 UI 像素化：`docs/rika-test/battle_map_128_1600_complex_stone_pure_pixel_b2c0.png`
- 复杂软地形：`docs/rika-test/battle_map_128_1600_complex_soft_0.png`
- 像素化对比：`battle_map_128_1600_pure_pixel_b2c0.png`（推荐）、`..._b3c0.png`（更粗）
- 复杂版像素化：`battle_map_128_1600_complex_stone_pixel_b2c0.png` / `..._complex_soft_pixel_b2c0.png`
- 复杂版 UI 预览：`battle_map_128_1600_complex_stone_preview.png` / `..._complex_soft_preview.png`

新灰盒只跑了 128 separate @1600；其他组合等你确认后再跑。

## 4.1 纯背景参考版

- 灰盒：`docs/battle_map_128_1600_boardonly_graybox.png`（只保留平台矩形，无 UI 块、无网格）。
- prompt 加 `no UI zones, no dark bands, no grid lines`。
- 结果：`docs/rika-test/battle_map_128_1600_pure_0.png`。
- 适合做美术参考、后续 UI 叠加；不适合直接当带 UI 分区的背景。

## 4.2 缩放后二次像素化

```bash
python tools/art/prepare_pixel_compare.py
python tools/pixart/pixelate.py docs/rika-test/battle_map_128_1600_complex_stone_pure_0_scaled.png \
  docs/rika-test/battle_map_128_1600_complex_stone_pure_pixel_b2c0.png --block 2 --colors 0
```

- `--block 2 --colors 0`：**默认/推荐**；不限色，保留更多颜色层次，1600×900 下 2px 色块。
- `--block 3 --colors 0`：更粗、更风格化，仍不限色。
- `--colors 32`：可选；只有需要严格限色/复古调色板时才用。
- Rika 原图 2730×1536 → 1600×900 直接缩会略糊；二次像素化后边缘更硬。

实测文件：

- `battle_map_128_1600_complex_stone_pure_pixel_b2c0.png`（推荐）
- `battle_map_128_1600_complex_stone_pure_pixel_b3c0.png`（更粗）

## 5. 运行时接入

1. Rika 输出是 2730×1536 高分辨率场景，不是 96px 原生。
2. 作为 `battle.tscn` 的 `Background`，UI 面板叠在上面；不要烘焙 UI。
3. 棋盘继续用 `TileMapLayer` + 96px / 128px TileSet；不要用背景代替棋盘。
4. 像素密度处理：
   - 概念图：缩放查看，最终按 1600×900 / 1920×1080 重绘/修像素；
   - 运行时：从 2730×1536 里 1:1 裁目标区域，再按项目色板修正。
5. 背景在 UI 下保持低对比，避免抢棋盘信息。

## 6. 大型植物/道具分层建议

结论：**背景烘焙小地被，大植物独立 sprite** 更适合“更生动”的目标。

| 内容 | 放哪 | 原因 |
|---|---|---|
| 地形、石台、苔藓、藤蔓、草簇、小石块、泥、裂缝 | **烘焙进背景** | 静态、贴地、不会遮单位；增加质感但不需要交互 |
| 大树、灌木、大蕨类、红色异色植物、前景枝叶 | **独立 sprite / 图层** | 可视差、可风吹、可 y-sort 遮挡、可复用、可碰撞 |
| 远景树冠、遗迹墙、雾 | 背景/远景层 | 不参与战斗，压暗即可 |

好处：

- 棋盘内只留低矮地被，大型植物放棋盘外，不挡棋子和点击。
- 大植物独立后可做 2–3 层视差、风摆、被角色遮挡的 y-sort。
- 同一棵树/灌木可调色复用，减少背景重复绘制。
- 接触阴影可以单独画，不会和单位阴影打架。

注意：

- 独立 sprite 必须和背景同光源、同色板；否则会“贴上去”。
- 透明背景、脚底锚点；阴影单独一层，不烘焙进 sprite。
- 用 atlas + 池化/裁剪；不要每株一个 material。
- 大植物不要压棋盘格；最多在棋盘边缘做前景遮挡。
- 生成顺序：先生成“无大植物”的地图背景 → 再单独生成/手绘植物 pack → 在 Godot 里按 y-sort 摆放。

## 7. 下一步

1. 确认棋盘 96 还是 128，以及商店 inline 还是 separate。
2. 用对应灰盒跑 2–3 个方向（更森林 / 更遗迹 / 黄昏）。
3. 选一张接入 `battle.tscn`，叠 8×4 TileMap + UI 灰块。
4. 确认像素密度后再决定是否重绘。

---

*2026-12。旧版 200,240 的 8×4 灰盒已废弃，以 `battle_map_spec.md` 为准。*
