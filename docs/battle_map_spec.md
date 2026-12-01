# 战斗地图尺寸确认单

> 目标：**一张铺满全图的背景**；UI 区不是留空，而是用色调/纹理与地图区分，后续 UI 面板叠在背景上。
> 棋盘区背景**不放建筑/房屋**，避免影响战斗。
> 当前代码基准：8×4 棋盘 / 96px 格。8×4×128 在 1600×900 下无法同时容纳“1/4 右侧信息栏 + 左侧羁绊/装备 + bench + inline 商店”；但 **128 separate + 窄信息栏（300px）+ 左侧 176px** 可以放下，只是偏紧。

---

## 1. 五种布局

| 变体 | 画布 | 棋盘 | 商店 | 文件 |
|---|---|---|---|---|
| **96 inline** | 1600×900 | 8×4×96 = 768×384 | bench 下方，5 卡 | `battle_map_96_inline_*` |
| **96 separate** | 1600×900 | 8×4×96 = 768×384 | 独立可开关，不占背景 | `battle_map_96_separate_*` |
| **128 inline** | 1920×1080 | 8×4×128 = 1024×512 | bench 下方，5 卡 | `battle_map_128_inline_*` |
| **128 separate** | 1920×1080 | 8×4×128 = 1024×512 | 独立可开关，不占背景 | `battle_map_128_separate_*` |
| **128 separate @1600** | 1600×900 | 8×4×128 = 1024×512 | 独立可开关，不占背景 | `battle_map_128_separate_1600_*` |

每个变体都有：

- `*_layout.png`：带页眉/页脚和尺寸标注，给人确认；
- `*_graybox.png`：1600×900 / 1920×1080 的干净结构图，给 Rika。

## 2. 96 inline（推荐先做）

**画布 1600×900，安全边距 24。**

| 区域 | 矩形 (x, y, w, h) | 说明 |
|---|---|---|
| TOP HUD | `24, 24, 1552, 88` | 回合节点 / 计时条 / 左上保险血量 |
| LEFT | `24, 136, 200, 740` | 上：羁绊栏；下：装备栏（约 58% 分界） |
| **BOARD** | `316, 136, 768, 384` | 8×4×96，居中于左右栏之间 |
| BENCH | `316, 544, 768, 156` | 8 槽，board 下方 24px |
| SHOP | `316, 724, 768, 150` | 5 卡，bench 下方 24px |
| RIGHT UI | `1176, 136, 400, 740` | 1/4 屏宽，右键信息栏，可开关 |

- 底部余量 26px；board 与右侧 UI 间距 92px，与左侧 92px。
- 背景铺满全图；TOP/LEFT/BENCH/SHOP/RIGHT 用冷灰蓝 + 斜线纹理区分，**不留空**。

## 3. 96 separate（独立商店，bench 贴底）

画布 1600×900；TOP/LEFT/RIGHT 同上。

| 区域 | 矩形 (x, y, w, h) | 说明 |
|---|---|---|
| BOARD | `316, 222, 768, 384` | 在 TOP 与 BENCH 之间垂直居中 |
| BENCH | `316, 716, 768, 160` | 贴底，8 槽 |
| SHOP | — | 独立可开关界面，背景不预留商店条 |

底部余量 24px；board 与 bench 间距 110px（背景可放地形/装饰）。

## 4. 128 inline（大棋盘，1920×1080）

**画布 1920×1080，安全边距 24。**

| 区域 | 矩形 (x, y, w, h) | 说明 |
|---|---|---|
| TOP HUD | `24, 24, 1872, 96` | 回合节点 / 计时 / 左上保险 |
| LEFT | `24, 144, 240, 912` | 羁绊 + 装备 |
| **BOARD** | `328, 144, 1024, 512` | 8×4×128 |
| BENCH | `328, 680, 1024, 180` | 8 槽 |
| SHOP | `328, 884, 1024, 160` | 5 卡 |
| RIGHT UI | `1392, 144, 480, 912` | 1/4 屏宽，可开关 |

底部余量 36px；board 与右侧 UI 间距 40px。

## 5. 128 separate（大棋盘，独立商店）

画布 1920×1080；TOP/LEFT/RIGHT 同上。

| 区域 | 矩形 (x, y, w, h) | 说明 |
|---|---|---|
| BOARD | `328, 242, 1024, 512` | 在 TOP 与 BENCH 之间居中 |
| BENCH | `328, 876, 1024, 180` | 贴底 |
| SHOP | — | 独立可开关，不占背景 |

底部余量 24px；board 与 bench 间距 122px。

## 6. 128 separate @1600×900（窄信息栏）

画布 1600×900；右侧信息栏压到 **300（18.75%）**，左侧 **176**，栏间距 **16**；无商店条。

| 区域 | 矩形 (x, y, w, h) | 说明 |
|---|---|---|
| TOP HUD | `24, 24, 1552, 88` | 同上 |
| LEFT | `24, 136, 176, 740` | 羁绊 + 装备；装备建议 3+2 网格（48px 图标），不要 5 个横排 |
| **BOARD** | `226, 158, 1024, 512` | 8×4×128，左右栏之间居中 |
| BENCH | `226, 716, 1024, 160` | 贴底，8 槽 |
| RIGHT UI | `1276, 136, 300, 740` | 窄信息栏，可开关 |
| SHOP | — | 独立可开关，不占背景 |

- 底部余量 24px；board 与 bench 间距 46px；board 与左右栏间距 26px。
- 几何上成立，但两侧都偏紧；**只适合独立商店版本**，inline 商店放不下。
- 左侧 176px 的装备栏建议 3+2 网格；5 个横排会挤。

## 7. 128 在 1600 的取舍

- **128 inline @1600**：放不下。横向 1024 + 400（1/4 右栏）+ 200（左栏）+ 边距/间距 > 1600；纵向还要塞 bench + 商店。
- **128 separate @1600**：可以，但右侧只能 300（18.75%）、左侧 176，栏间距 16；见第 6 节。
- **128 separate @1920**：最舒服，右侧 480（1/4）、左侧 240、间距 24，且能放 inline 商店。

**建议**：

- 想舒服：96 @1600×900，或 128 @1920×1080。
- 必须锁 1600×900 且要 128：选 **128 separate @1600 + 300 右栏**，商店做成独立界面。

## 8. 灰盒规则（给 Rika）

- 背景铺满全图；UI 区用**冷灰蓝 + 斜线纹理**区分，不能是纯黑空块。
- **战斗区必须是平地**：无凸起、无侧面、无投影；战斗区外可以有草地、泥地、沼泽、遗迹、树等。
- 棋盘区允许：苔藓、藤蔓、小石块、草、泥地、裂缝；**不需要烘焙格子**（格子由后续鼠标悬停时边缘高亮）。
- 棋盘区**禁止**：柱子/立柱、大石块、树、建筑/房屋等会影响战斗和摆放棋子的物体。
- **石制地面**：1 块石板 = 1 个战斗格（96 或 128），8×4 块；石板接缝与格子对齐，平地无凸起。
- **草地/泥地/沼泽**：不烘焙网格，地面可自由分布草/泥/苔藓。
- 棋盘尽量居中；左右栏与棋盘不重叠。
- 无文字、无 UI 图标、无角色。
- 当前灰盒底色是亮灰；Rika 对纯黑大面积容易 `failed`，亮灰更稳。
- 生成 prompt 要写：`full-bleed background, UI zones slightly darker and quieter, flat ground, no raised platform, no side faces, no shadows, no pillars/columns/large rocks/trees inside the board`；石制再加 `8x4 stone slabs, each slab one battle cell`。

### 纯背景参考版

如果只要“UI 区域不压黑的纯背景图”作为美术参考：

- 使用 `docs/battle_map_128_1600_boardonly_graybox.png`（只保留棋盘平台矩形，无 UI 块、无网格）；
- prompt 写 `no UI zones, no dark bands, no grid lines`；
- 产出：`docs/rika-test/battle_map_128_1600_pure_0.png`。

### 缩放后二次像素化

Rika 输出 2730×1536，缩到 1600×900 会略糊。流程：

```bash
# 1) 先缩到目标尺寸
python -c "from PIL import Image; Image.open('in.png').resize((1600,900), Image.LANCZOS).save('scaled.png')"

# 2) 再用 pixart 二次像素化
python tools/pixart/pixelate.py scaled.png out.png --block 2 --colors 0
```

- `--block 2 --colors 0`：**默认/推荐**；不限色，保留更多颜色层次，2px 色块。
- `--block 3 --colors 0`：更粗、更风格化，仍不限色。
- `--colors 32`：可选；只有需要严格限色/复古调色板时才用。
- 实测文件：`battle_map_128_1600_complex_stone_pure_pixel_b2c0.png`（推荐）、`..._b3c0.png`（更粗）。

## 9. 文件清单

| 文件 | 用途 |
|---|---|
| `docs/battle_map_96_inline_layout.png` | 96 + inline 商店，尺寸标注 |
| `docs/battle_map_96_inline_graybox.png` | 96 + inline 商店，Rika 灰盒 |
| `docs/battle_map_96_separate_layout.png` | 96 + 独立商店，尺寸标注 |
| `docs/battle_map_96_separate_graybox.png` | 96 + 独立商店，Rika 灰盒 |
| `docs/battle_map_128_inline_layout.png` | 128 + inline 商店，尺寸标注 |
| `docs/battle_map_128_inline_graybox.png` | 128 + inline 商店，Rika 灰盒 |
| `docs/battle_map_128_separate_layout.png` | 128 + 独立商店，尺寸标注 |
| `docs/battle_map_128_separate_graybox.png` | 128 + 独立商店，Rika 灰盒 |
| `docs/battle_map_128_separate_1600_layout.png` | 128 + 独立商店 + 窄信息栏 @1600，尺寸标注 |
| `docs/battle_map_128_separate_1600_graybox.png` | 128 + 独立商店 + 窄信息栏 @1600，Rika 灰盒 |
| `docs/battle_map_128_1600_boardonly_graybox.png` | 纯背景版：只保留棋盘平台，无 UI/无网格 |
| `docs/battle_map_128_1600_flat_stone_graybox.png` | 平地石板版：8×4 块 128px 石板，1 块 1 格 |
| `docs/battle_map_128_1600_flat_soft_graybox.png` | 平地软地形版：草地/泥地，无网格 |
| `docs/battle_map_128_1600_complex_stone_graybox.png` | 复杂石板版：平地 8×4 石板 + 遗迹/树冠/藤蔓/蕨类 |
| `docs/battle_map_128_1600_complex_stone_pure_graybox.png` | 复杂石板·无 UI 版：无 UI 压暗，纯背景参考 |
| `docs/battle_map_128_1600_complex_soft_graybox.png` | 复杂软地形版：草地/泥地 + 遗迹/树冠/藤蔓/蕨类 |

生成脚本：`tools/art/make_battle_map_layouts.py`

---

*2026-12。请先确认棋盘 96/128 与商店 inline/separate；确认后再跑 Rika 生成正式背景。*
