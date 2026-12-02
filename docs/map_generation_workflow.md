# 战斗地图生成工作流（C 方案）

> 唯一布局：**1920×1080 / 8×4×128 / 商店 separate**。规格见 `docs/battle_map_spec.md`。
> 尺度/道具大小/单位占比：`docs/art_scale_guide.md`。
> 决策：`docs/art_decisions.md` D1 / D2 / D3。
> Rika 调用：`tools/rika/rika_client.py map`；二次像素化：`tools/pixart/pixelate.py`。

---

## 1. 原则

- **AI 只做连续地表/氛围**；棋盘格、hover、可放置高亮由运行时 `board_view.gd` 提供。
- 背景 **铺满 1920×1080**，UI 区用材质/明度差区分，**不要烘进黑色压暗**。
- 棋盘区必须**平地**，且**不能出现**石板缝、网格线、凸起、侧面、投影。
- 风格参考与结构图二选一：要严格跟随布局时**不要加 `--style-ref`**。

## 2. 灰盒

- 画布 1920×1080，安全边距 24。
- 区域：TOP `24,24 1872×96`；LEFT `24,144 240×912`；BOARD `328,242 1024×512`；
  BENCH `328,876 1024×180`；RIGHT `1392,144 480×912`；商店不占背景。
- UI 区用冷灰蓝 + 斜线纹理，不能是纯黑空块；亮灰底比纯黑稳。
- 棋盘区只保留平地材质：苔藓、藤蔓、草簇、小石块、泥地、裂缝。
- **禁止**柱子/立柱、大石块、树、建筑、拱门落在棋盘内。
- 无文字、无 UI 图标、无角色。
- 大植物（大树、灌木、大蕨类）在灰盒里**不要画**，后续独立 sprite 摆放。

产物（`python tools/art/make_graybox_1920.py`）：

```
docs/battle_map_1920_layout.png             # 给人看：8×4 网格 + 坐标标注
docs/battle_map_1920_graybox.png            # 主灰盒：软地形平地 + UI 分区
docs/battle_map_1920_stone_graybox.png      # 石地变体：连续石面，无石板缝
docs/battle_map_1920_boardonly_graybox.png  # 纯背景：无 UI，只保留棋盘平地
docs/battle_map_1920_seamless_graybox.png   # 无边界草地：连续林地 + 中央椭圆草地
docs/battle_map_1920_seamless_dirt_graybox.png  # 无边界泥地：连续林地 + 中央椭圆泥土地（推荐）
```

灰盒里的棋盘区是**平地色块**：无凸起、无侧边、无网格、无石板缝；边界用不规则草/苔藓斑打散，避免被 Rika 读成平台。

> 现有 `docs/battle_map_128_1600_*` 是 1600×900 实验稿，只作构图/复杂度参考，不再作为生产结构图。

## 3. Rika 调用

try1 用了带棋盘色块的主灰盒 + `2.5D / arena`，结果被读成凸起石台。try2 改用**无边界灰盒** + 正交俯视 prompt。

灰盒二选一：
- **泥土地版（推荐）**：`battle_map_1920_seamless_dirt_graybox.png`，中央是平铺泥土地，战斗区更易读，Rika 不容易在中心加灌木。
- 草空地版：`battle_map_1920_seamless_graybox.png`，完全同材质，最不容易被读成平台，但中心容易被加草花。

下面是泥土地版的 prompt；用草空地版时把 `packed-dirt clearing` 改成 `grass clearing`。

```bash
python tools/rika/rika_client.py map \
  --structure docs/battle_map_1920_seamless_dirt_graybox.png \
  --prompt "pixel art background, top-down orthographic, straight overhead view, full-bleed 16:9 scene, one continuous flat ground plane at the same elevation, large open flat packed-dirt clearing in the center, ground continues seamlessly from center to edges, sparse moss and small stones and grass tufts and subtle cracks in the clearing, dense emerald vegetation and ruins and bronze mechanisms near the outer edges, sunlight dapples in the shallow layer, no platform, no dais, no rim, no border, no stone edging, no retaining wall, no cliff, no side faces, no perspective, no slab seams, no grid lines, no sand dunes, no pits, no drop shadows, no pillars, no columns, no large rocks, no trees, no buildings in the central clearing, no text, no UI icons, no characters" \
  --style Retro --bg Flat \
  --color "#3FAE6A" "#D9C7A3" "#E4574C" \
  --out docs/_local --prefix battle_map_1920
```

关键：

- `bg_style=Flat`，不要 Parallax；战斗背景不需要地平线。
- **不要用 `2.5D`**；用 `top-down orthographic / straight overhead view`，避免侧面和平台。
- **不要用 `arena`**；用 `open flat clearing`，避免被理解成竞技场。
- 必写 `continuous flat ground plane at the same elevation` 和 `ground continues seamlessly from center to edges`。
- 必写否定：`no platform / no dais / no rim / no border / no stone edging / no retaining wall / no cliff / no side faces / no perspective / no slab seams / no grid lines / no drop shadows`。
- 中央空地否定：`no pillars / no columns / no large rocks / no trees / no buildings`。
- 不要写 `UI zones darker`；UI 压暗不烘进背景。
- 2 积分，约 50–190s，输出 2730–2752×1536。

## 4. 缩放与二次像素化

```bash
# 2730×1536 → 1920×1080
python -c "from PIL import Image; Image.open('docs/_local/battle_map_1920_0.png').resize((1920,1080), Image.LANCZOS).save('docs/_local/battle_map_1920_scaled.png')"

# 默认：2px 色块、不限色
python tools/pixart/pixelate.py docs/_local/battle_map_1920_scaled.png \
  docs/_local/battle_map_1920_pixel_b2c0.png --block 2 --colors 0
```

- `--block 2 --colors 0`：**默认/推荐**；保留颜色层次，2px 色块。
- `--block 3 --colors 0`：更粗、更风格化。
- `--colors 32`：仅在需要严格限色时用。
- 直接缩会略糊；二次像素化后边缘更硬。

## 4.1 去模糊后处理（推荐）

`pixelate.py` 默认是 NEAREST 点采样且不限色，Rika 的抗锯齿边缘会保留；`LANCZOS` 缩放还会加振铃。改用：

```bash
python tools/art/finalize_map.py \
  docs/rika-test/battle_map_1920_try2_dirt_0.png \
  docs/rika-test/battle_map_1920_try2_dirt_final.png \
  --colors 32 --outline 40
```

流程：

1. 居中裁到 16:9；
2. `BOX` 缩到 **960×540**（block=2 的逻辑分辨率），不用 LANCZOS；
3. 量化到 **32 色**、无抖动，压掉抗锯齿中间色；
4. 对强边缘（阈值 40）做 **1px 压暗 28%**，给石头/藤蔓/地形轮廓一条硬边；
5. `NEAREST` 整数放大回 1920×1080，每个色块严格 2×2。

参数：

- `--colors 32`：默认；需要更多层次用 48，复古用 24。
- `--outline 40`：只描强边缘；0 关闭；30 会更重。
- `--block 2`：1920 下 2px 色块；要更粗用 3。

> 注意：以上是背景。单位不要走这条“压暗描边”，单位需要更高的对比和 1px 轮廓，但应由角色绘制阶段保证。

## 5. 已测结论（1600 实验，供参考）

| 输入 | 结果 |
|---|---|
| 暗色灰盒 + “no UI” | ❌ failed / error（大面积纯黑） |
| 提亮灰盒 + 俯视风格参考 | ✅ 成功，但输出 2048×2048 概念图，忽略 UI 分区 |
| 提亮灰盒，无风格参考 | ✅ 成功，尊重布局；但棋盘被理解成石台 |
| 纯背景版（无 UI 压暗） | ✅ 无暗带、无网格；平台内有苔藓/小石块/草/泥 |
| 平地石板版 | ✅ 8×4 石板对位；平地无凸起；柱子都在区外 |
| 平地软地形版 | ✅ 草地/泥地平地，无石板无网格；首次超时，重试成功 |
| 复杂石板/软地形版 | ✅ 复杂度接近参考图；战斗区平地 |
| **1920 软地形灰盒 try1** | ⚠️ 成功，2 积分，65s，2752×1536；**被读成凸起石台**：有厚边、侧面、外围挡墙；UI 区被填成密林/遗迹 |
| **1920 无边界泥土地 try2** | ✅ 成功，2 积分，54s，2752×1536；正交俯视、平地泥土地、无平台/边框/侧面；外围植被/遗迹，中心有少量苔藓/碎石 |
| **1920 无边界草地 try2** | ✅ 成功，2 积分，110s，2752×1536；平地草地、无平台；中心很空，右侧有一块大树影，整体偏亮 |

- 结论：**结构图必须无风格参考**；复杂度靠 prompt 堆遗迹/植被，不要靠 style-ref。
- **try2 结论：无边界灰盒 + 正交 prompt 有效，平台问题消失。泥土地版更适合战斗区（对比度/易读性更好），草地版偏亮且中心空。**
- try1 失败原因：灰盒里的 1024×512 色块仍是硬矩形，叠加 `top-down 2.5D` + `arena`，被模型理解成“带边框的竞技场平台”。
- 下一次改法：
  1. 去掉 `2.5D`，改 **`top-down orthographic / straight overhead`**；
  2. 去掉 `arena`，改 **`open flat clearing`**；
  3. 灰盒**不要棋盘色块**：整张图同一种连续地表，只在中央降低植被密度；
  4. 否定词加 **`no platform / no dais / no rim / no border / no stone edging / no retaining wall / no cliff / no perspective`**。
- 1600 实验文件在 `docs/rika-test/`，只作构图参考。
- 1920 try1：`docs/rika-test/battle_map_1920_try1_platform_*`（失败案例）。
- 1920 try2：`docs/rika-test/battle_map_1920_try2_{dirt,grass}_{0,scaled,pixel_b2c0,preview}.png`。
- 去模糊终稿：`docs/rika-test/battle_map_1920_try2_{dirt,grass}_final.png`（32 色 + 边缘压暗）。
- 预览脚本：`tools/art/make_preview_1920.py`（叠 8×4 棋盘 + UI + 单位）。

## 6. 运行时接入

1. Rika 输出 2730×1536，不是 128 原生。
2. 作为 `battle.tscn` 的 `Background`（1920×1080），UI 面板叠在上面。
3. 棋盘用 `TileMapLayer` + 128 TileSet；**不要用背景代替棋盘**。
4. 背景在 UI 下保持低对比，避免抢棋盘信息。
5. 大植物/道具独立 sprite + `y_sort_enabled`；接触阴影单独一层。

## 7. 分层建议

| 内容 | 放哪 | 原因 |
|---|---|---|
| 地形、苔藓、藤蔓、草簇、小石块、泥、裂缝 | 烘焙进背景 | 静态、贴地、不遮单位 |
| 大树、灌木、大蕨类、红色异植、前景枝叶 | 独立 sprite / 图层 | 可视差、可风摆、可 y-sort、可复用 |
| 远景树冠、遗迹墙、雾 | 背景/远景层 | 不参与战斗，压暗即可 |

注意：

- 独立 sprite 必须与背景同光源、同色板；透明背景、脚底锚点。
- 大植物最多在棋盘边缘做前景遮挡，不压格子。
- 顺序：先生成“无大植物”背景 → 再生成/手绘植物 pack → Godot 里 y-sort 摆放。

## 8. 下一步

1. 用 1920 灰盒跑 2–3 个方向（浅层森林 / 中层遗迹 / 深层火把）。
2. 选一张缩到 1920×1080 + `--block 2 --colors 0`。
3. 接入 `battle.tscn`，叠 8×4 TileMap 与 UI 面板。
4. 按验收清单过一遍，再拆大植物 sprite。

---

*2026-12-02 重写为 C 方案 / 1920×1080 / 128。旧五布局流程作废。*
