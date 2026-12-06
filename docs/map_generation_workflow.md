# 战斗地图生成工作流（C 方案）

> 唯一布局：**1920×1080 / 8×4×128 / 商店 separate**。规格见 `docs/battle_map_spec.md`。
> 尺度/道具大小/单位占比：`docs/art_scale_guide.md`。
> 决策：`docs/art_decisions.md` D1 / D2 / D3。
> Rika 调用：`tools/rika/rika_client.py map`；二次像素化：`tools/pixart/pixelate.py`。
> **2026-12-03 决策：地图采用无描边/平涂方案，主候选 07h bright + 平滑景深；正式规格见 `docs/no_outline_workflow.md`。**

---

## 1. 原则

- **AI 只做连续地表/氛围**；棋盘格、hover、可放置高亮由运行时 `board_view.gd` 提供。
- 背景 **铺满 1920×1080**，UI 区用材质/明度差区分，**不要烘进黑色压暗**。
- 棋盘区必须**平地**，且**不能出现**石板缝、网格线、凸起、侧面、投影。
- 风格参考与结构图二选一：要严格跟随布局时**不要加 `--style-ref`**。

## 2. 灰盒

> **强制规则：灰盒只用纯灰阶区域框，不画任何材质色/纹理/小物件。**
> 详见 `docs/map_graybox_rule.md`。彩色灰盒会把 Rika 带成桃色泥地/绿色草/灰蓝墙，已停止使用。

- 画布 1920×1080，安全边距 24。
- 区域：TOP `24,24 1872×96`；LEFT `24,144 360×912`；BOARD `448,242 1024×512`；
  BENCH `448,876 1024×180`；RIGHT `1536,144 360×912`；商店不占背景。
- UI 区用冷灰蓝 + 斜线纹理，不能是纯黑空块；亮灰底比纯黑稳。
- 棋盘区只保留平地材质：苔藓、藤蔓、草簇、小石块、泥地、裂缝。
- **禁止**柱子/立柱、大石块、树、建筑、拱门落在棋盘内。
- 无文字、无 UI 图标、无角色。
- 大植物（大树、灌木、大蕨类）在灰盒里**不要画**，后续独立 sprite 摆放。

产物（`python tools/art/make_graybox_1920.py`）：

```
docs/battle_map_1920_layout.png                  # 给人看：8×4 网格 + 坐标标注
docs/battle_map_1920_seamless_graybox.png        # 旧：无边界草地（历史）
docs/battle_map_1920_seamless_dirt_graybox.png   # 旧：无边界泥土地（历史）
docs/battle_map_1920_a2_02_pure_graybox.png      # 新：纯灰阶区域框（当前推荐）
```

灰盒里的棋盘区是**平地色块**：无凸起、无侧边、无网格、无石板缝；边界用不规则草/苔藓斑打散，避免被 Rika 读成平台。

> 旧的 96 / 1600×900 / 硬矩形 UI 灰盒已清理；只保留 1920 无边界版。

## 3. Rika 调用

try1 用了带棋盘色块的主灰盒 + `2.5D / arena`，结果被读成凸起石台。try2 改用**无边界灰盒** + 正交俯视 prompt。

> **2026-12-02 新规则：灰盒改为纯灰阶区域框。**
> 下面的无缝泥/草灰盒和 v3 prompt 仅保留为历史；新图请用 `docs/battle_map_1920_a2_02_pure_graybox.png`，或按 `docs/map_graybox_rule.md` 生成。
> A2 pure 的实际 prompt 见 `docs/map_prompt_diff_topdown_vs_a2.md` 第 8 节。

旧灰盒二选一（历史，不再用）：
- 泥土地版：`battle_map_1920_seamless_dirt_graybox.png`，中央平铺泥土地；已被纯灰阶区域框取代。
- 草空地版：`battle_map_1920_seamless_graybox.png`，完全同材质；已被纯灰阶区域框取代。

下面是泥土地版的 prompt；用草空地版时把 `packed-dirt clearing` 改成 `grass clearing`。

```bash
python tools/rika/rika_client.py map \
  --structure docs/battle_map_1920_seamless_dirt_graybox.png \
  --prompt "high-detail pixel art background, top-down orthographic, straight overhead view, full-bleed 16:9 scene, one continuous flat ground plane at the same elevation, large open flat packed-dirt clearing in the center, ground continues seamlessly from center to edges, sparse moss and small stones and grass tufts and subtle cracks in the clearing, dense emerald vegetation and ruins and bronze mechanisms near the outer edges, rich saturated spring palette, lush spring green, mint highlights, turquoise accents, warm cream sand, coral flowers, deep teal shadows, 4-6 tone ramps per material, 48-64 color palette, intricate small details, hand-pixeled, crisp hard edges, no anti-aliasing, no blur, warm top-left sunlight, cool teal ambient shadows, soft ambient occlusion, 1px rim light, human-scale props, gears no larger than a shield, crates knee-high, ruin blocks waist-high, low walls about two humans tall, trees only at the far screen edges, no giant gears, no colossal statues, no oversized walls near the central clearing, keep the central clearing low-detail, no platform, no dais, no rim, no border, no stone edging, no retaining wall, no cliff, no side faces, no perspective, no slab seams, no grid lines, no sand dunes, no pits, no drop shadows, no pillars, no columns, no large rocks, no trees, no buildings in the central clearing, no text, no UI icons, no characters" \
  --style Retro --bg Flat \
  --color "#7BD88F" "#BFEFFF" "#54A6C3" "#D9C7A3" "#E4574C" \
  --out docs/_local --prefix battle_map_1920
```

关键：

- `bg_style=Flat`，不要 Parallax；战斗背景不需要地平线。
- **不要用 `2.5D`**；用 `top-down orthographic / straight overhead view`，避免侧面和平台。
- **不要用 `arena`**；用 `open flat clearing`，避免被理解成竞技场。
- 必写 `continuous flat ground plane at the same elevation` 和 `ground continues seamlessly from center to edges`。
- 必写否定：`no platform / no dais / no rim / no border / no stone edging / no retaining wall / no cliff / no side faces / no perspective / no slab seams / no grid lines / no drop shadows`。
- 尺度：必写 `human-scale props`、`gears no larger than a shield`、`walls about two humans tall`，避免齿轮/遗迹比角色大；详见 `docs/art_scale_guide.md`。
- 中央空地否定：`no pillars / no columns / no large rocks / no trees / no buildings`。
- 不要写 `UI zones darker`；UI 压暗不烘进背景。
- 2 积分，约 50–190s，输出 2730–2752×1536。

## 4. 缩放与二次像素化（当前流程）

当前统一用 `tools/art/finalize_map.py`，不再默认走 `LANCZOS + pixelate.py`：

```bash
python tools/art/finalize_map.py \
  docs/rika-test/battle_map_1920_try2_dirt_0.png \
  docs/rika-test/battle_map_1920_try2_dirt_final.png \
  --colors 32 --outline 40
```

旧的 `pixelate.py --block 2 --colors 0` 只保留作特殊风格/对比，不用于生产。`pixelate.py` 默认是 NEAREST 点采样且不限色，Rika 的抗锯齿边缘会保留；`LANCZOS` 缩放还会加振铃。`finalize_map.py` 的流程：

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

### 4.2 描边策略（背景 vs 道具）

默认 `--outline 40 --outline-factor 0.72` 会把**所有强色块边缘**都压暗，包括泥地/草地交界、苔藓斑、小石块、草簇，所以整张图会偏“花”。

实测：按连通域大小过滤（min 60px）仍保留约 **87%** 的描边像素；地面大色块和物体轮廓连在一起，**按面积过滤不能只留物体**。

| 方案 | 参数 | 适用 |
|---|---|---|
| 无描边 | `--outline 0` | 背景最稳；32 色 + BOX 已经够清晰 |
| 轻描边 | `--outline 50 --outline-factor 0.85` | 背景想要一点轮廓但不花 |
| 重描边 | `--outline 40 --outline-factor 0.72` | 独立道具/单位 sprite，不要整张背景 |

只描物体边缘的正解：

1. 语义 mask（手涂 / AI 分割）后只在 mask 内描边；
2. **背景拆成“地面层 + 道具/植物 sprite 层”**，只给 sprite 加 1px 轮廓（推荐，符合 D3）；
3. 运行时 shader 只对道具图层做边缘检测（成本高，非必要）。

### 4.3 1px vs 2px（v3 实测）

| 方案 | 逻辑画布 | 后处理 | 结果 |
|---|---|---|---|
| **2px** | 960×540 | `--block 2 --colors 32` | 块面干净、手作感强；但和 1px 单位/地砖密度不一致 |
| **1px** | 1920×1080 | `--block 1 --colors 48 --outline 0` | 细节/色阶更接近参考；有少量 AI 降采样噪点 |
| 1px 高色 | 1920×1080 | `--block 1 --colors 64` | 色感更丰富，但噪点更多 |

关键结论：

- Rika 源图 2752×1536 → 1920×1080 是 **1.43:1**；1px 输出可行，但不是“手绘 1px”，边缘/草丛会有少量噪点。
- **1px 与当前单位/地砖的 1px 密度一致**；2px 背景反而是那个“密度不匹配”的层。
- 1px 背景不要加重描边；1px 的暗边会直接变成噪点。建议 `--outline 0`。
- **1px 只适合 1920 输出**。要到 2560/4K 的 1px，Rika 源分辨率不够，需要更高分辨率生成或手绘。
- 对比图：`docs/rika-test/v3_1px_vs_2px.png`；1px 终稿：`battle_map_1920_v3_final_1px48.png` / `..._1px64.png`；预览：`..._preview_1px48.png`。

参考：`docs/rika-test/v3_edge_compare.png`；备选终稿：`battle_map_1920_v3_final_no_outline.png`、`battle_map_1920_v3_final_soft.png`、`battle_map_1920_v3_preview_soft.png`。

### 4.4 景深（上下背景模糊）

预览：`docs/rika-test/dof_compare.png`（无 / 轻 / 平滑 / 强）。推荐 **平滑档**：

- 高斯半径 `r=6`（1920 下），清晰带 `16%–80%`，过渡 `14%`。
- 只模糊背景；UI、棋盘、单位在后处理之后叠加，保持 1px 锐利。
- 强档 `r=9` 更能压住边缘道具，但中心外细节损失明显。

实现优先级：

1. **预烘焙两层 + 渐变混合**（推荐）：导出 `bg_sharp` 与 `bg_blur` 两张，shader 按 `UV.y` 混合；运行时只有 2 次采样，无模糊开销。
2. **运行时 blur**：9-tap 高斯/box blur，灵活但成本更高。
3. **马赛克 DOF**：缩小到 1/4 再 NEAREST 放大，保持像素块感；比高斯更“像素”，但景深感弱（预览 `..._dof_mosaic4.png`）。

Shader 伪代码：

```glsl
shader_type canvas_item;
uniform sampler2D sharp_tex : source_color, filter_nearest;
uniform sampler2D blur_tex : source_color, filter_linear;
uniform float sharp_top = 0.16;
uniform float sharp_bottom = 0.80;
uniform float feather = 0.14;

void fragment() {
    float y = UV.y;
    float a = smoothstep(sharp_top - feather, sharp_top, y)
            * (1.0 - smoothstep(sharp_bottom, sharp_bottom + feather, y));
    vec3 c = mix(texture(blur_tex, UV).rgb, texture(sharp_tex, UV).rgb, a);
    COLOR = vec4(c, 1.0);
}
```

注意：

- 1px 背景用高斯会破坏像素网格；要么接受“摄影景深”，要么用马赛克/2px 版本。
- UI 放独立 CanvasLayer，模糊只作用于背景层。
- 如果相机移动，mask 用屏幕空间 UV，不要跟世界坐标绑定。

### 4.5 1px 统一的实现状态

已按“1px 世界 + 1px UI/阴影”落地第一版：

- 背景：`battle_map_1920_v3_final_1px64.png`（1px / 64 色）。
- 阴影：`assets/sprites/fx/shadow_ellipse_72x24.png`，硬边像素图；`UnitView/Shadow` 与旧 Sprite2D 都改用它，不再 `draw_circle`。
- 坐标：`FOOT_Y = 120`（原 `CELL*0.88 = 112.64` 小数），单位/阴影落在整数像素。
- UI：`assets/fonts/pixel_ui_font.tres`（SystemFont，关抗锯齿/亚像素/微调）作为占位；正式仍应换 Ark Pixel / Fusion Pixel 等中文像素字体。
- 预览：`battle_map_1920_v3_preview_1px64.png`、`battle_map_1920_v3_preview_dof_smooth.png`。

仍待做：

- 角色内容高归一化到 108–112（当前 paladin 约 93）。
- 正式 UI 面板/图标按 1px 网格重做，不只用 debug `draw_string`。
- 如果背景 1px 仍显得比角色粗，说明 AI 细节簇实际约 2px；需要手工 1px 细节或改 2px 资产。

### 4.6 ground-only 背景 + 独立 props（当前样板）

背景只保留地面/草/苔藓，箱子/齿轮/矮墙/树全部拆 sprite：

- 背景：`battle_map_1920_ground_1px64.png` / `_2px64.png`
- 角色：paladin/golem 118 样本，`docs/rika-test/samples/`
- props：`assets/sprites/props/crate.png`(53)、`gear.png`(32)、`low_wall.png`(56)、`tree.png`(258，待 256 源图)
- 合成：`docs/rika-test/props_preview_1px.png`

prompt 必须写：

```text
only ground and low vegetation, no trees, no bushes, no crates, no barrels,
no gears, no machines, no walls, no ruins, no buildings, no large rocks,
no pillars, no props
```

好处：地面草叶能保持接近 1px，角色/道具可以独立控制尺寸和边缘；之前的“背景粗”很大一部分来自烘焙进去的大道具。

## 5. 已测结论（1920）

| 输入 | 结果 |
|---|---|
| **软地形灰盒 try1** | ⚠️ 成功，2 积分，65s，2752×1536；**被读成凸起石台**：有厚边、侧面、外围挡墙 |
| **无边界泥土地 try2** | ✅ 成功，2 积分，54s，2752×1536；正交俯视、平地泥土地、无平台/边框/侧面 |
| **无边界草地 try2** | ✅ 成功，2 积分，110s，2752×1536；平地草地、无平台；中心很空、整体偏亮 |
| **无边界泥土地 v3 + 尺度约束** | ✅ 成功，2 积分，63s，2752×1536；平地泥土地、无平台；齿轮/木箱/矮墙按人间尺度（历史） |
| **A2-01 色彩灰盒（苔藓遗迹门）** | ⚠️ 成功，2 积分，58s，2730×1536；**构图失败**：侧墙投出巨大硬阴影、中心是硬矩形泥地；后处理无法修构图 |
| **A2-02 pure 纯灰阶区域框** | ✅ 成功，2 积分，47s，2752×1536；门/矮墙/水池/树成立；Rika 没有照抄灰盒颜色 |
| **A2-06 16 色锚点 + 多色相** | ✅ 成功，2 积分，58s，2752×1536；拱门/断墙/花/水池/齿轮完整，**当前美术最强**；中心沙地偏亮 |

- 结论：**结构图必须无风格参考**；复杂度靠 prompt 堆遗迹/植被，不要靠 style-ref。
- **无边界灰盒 + 正交 prompt 有效，平台问题消失。**（旧结论；现用纯灰阶区域框）
- try1 失败原因：1024×512 硬矩形色块 + `2.5D` + `arena` → 被理解成“带边框的竞技场平台”。
- 当前配方：
  1. `top-down orthographic / straight overhead`，不用 `2.5D`；
  2. `open flat clearing`，不用 `arena`；
  3. 灰盒用**纯灰阶区域框**：棋盘区域是平面，无侧面/厚度/投影；不画彩色材质块；
  4. 否定词：`no platform / no dais / no rim / no border / no stone edging / no retaining wall / no cliff / no perspective`。
- 当前文件：
  - 灰盒：`docs/battle_map_1920_a2_02_pure_graybox.png`（纯灰阶区域框，当前推荐）
  - **当前 A2 成图**：`docs/rika-test/a2_pure_a_0.png`
  - **当前 A2 1px/64**：`docs/rika-test/a2_pure_a_old_1px64.png`
  - **当前 A2 预览**：`docs/rika-test/a2_pure_a_preview.png`
  - 灰盒对比：`docs/rika-test/a2_graybox_compare.png`
  - 旧 v3 终稿：`docs/rika-test/battle_map_1920_v3_final.png`（历史）
  - 旧 v3 预览：`docs/rika-test/battle_map_1920_v3_preview.png`（历史）
  - 旧 v3 轻描边/无描边/1px/DOF：`battle_map_1920_v3_final_soft.png`、`..._no_outline.png`、`..._1px48.png`、`..._1px64.png`、`..._preview_dof_smooth.png`（历史）
  - 尺度/边缘对比：`docs/rika-test/scale_compare_try2_vs_v3.png`、`v3_edge_compare.png`（历史）
- 预览脚本：`tools/art/make_preview_1920.py`；去模糊：`tools/art/finalize_map.py`。
- 预览命令：`python tools/art/make_preview_1920.py --src docs/rika-test/battle_map_1920_v3_final.png --out docs/rika-test/battle_map_1920_v3_preview.png --label "v3 dirt"`。

### A2-01 Rika 首测（2026-12-02）

- 结构图：`docs/battle_map_1920_a2_01_color_graybox.png`
- 原图：`docs/rika-test/a2_rika_try1_0.png`
- 旧后处理：`docs/rika-test/a2_rika_try1_old_1px64.png`
- 新后处理（全局色板）：`docs/rika-test/a2_rika_try1_new_1px.png`
- 新后处理（A2 子色板）：`docs/rika-test/a2_rika_try1_new_a2pal.png`
- 对比：`docs/rika-test/a2_rika_try1_compare.png`

结论：

- Rika 把侧墙理解成高墙，投出巨大的硬阴影；中心泥地是硬矩形；构图不可用。
- 旧后处理更灰、更接近目标但保留噪声；新后处理色板更统一/更干净，但更饱和；**两者都不能修构图**。
- 下一步必须改灰盒/prompt：
  1. 去掉硬矩形棋盘/泥地边界，改成连续地表 + 低细节中心；
  2. 降低墙体高度/体量，改成断续矮墙/破拱；
  3. prompt 明确 `short soft shadows / no long cast shadows`；
  4. 不要让灰盒里的色块变成大面积投影，结构图尽量中性。

### A2 失败复盘：为什么早期 topdown 更好看

详见 `docs/map_prompt_diff_topdown_vs_a2.md`，四宫格：`docs/rika-test/topdown_vs_a2_compare.png`。

- 早期 `topdown_map_0` 是 **2048×2048 概念地图**，结构图是“草地 + 十字石路 + 4 遗迹 + 水池 + 树丛”，prompt 只有 36 词、2 个 `no`；纯俯视、`sunlight dapples`、高饱和、允许全图细节。
- 当前 A2 是 **16:9 战斗背景**，结构图是“硬矩形泥地 + 高墙 + 拱门”，prompt 101 词、11 个 `no`；`3/4 view 22.6°` + `light shafts` + `low-detail center` + 低饱和/禁红橙。
- 核心原因：**Rika 是结构图驱动**。矩形+高墙 → 硬边泥地+长阴影；空中心 → 空画面。后处理只能改色/边缘，不能修构图。
- 量化：早期 5-bit 颜色 4,725 / 边缘密度 0.018 / 中心 sd 0.156；A2 为 2,378 / 0.009–0.011 / 0.097。
- 下一步：重做 A2-02 灰盒（中性色、软边、低墙、棋盘外地标），prompt 回到 `top-down orthographic` 地图语法，去掉 3/4 与光柱。

### A2-02 彩色灰盒首测（已淘汰）

- 灰盒：`docs/battle_map_1920_a2_02_color_graybox.png`（脚本 `tools/art/make_a2_02_graybox.py`）
- 原图：`docs/rika-test/a2_02_a_0.png`
- 1px/64：`docs/rika-test/a2_02_a_old_1px64.png`
- 游戏预览：`docs/rika-test/a2_02_a_preview.png`
- 对比：`docs/rika-test/a2_02_compare.png`

结论：

- **硬矩形泥地、高墙、大块长阴影都消失了**；画面变成完整遗迹空地，A2-01 的构图硬伤解决。
- A 版选中：中性软边灰盒 + 纯俯视 prompt；B 版偏碎，C/D 的“旧路”被 Rika 读成白色碎石/木桩，淘汰。
- 但彩色灰盒仍会把桃色/绿色/灰蓝材质带进成图，属于“结构图提前回答材质问题”，已停止使用。

### A2-02 pure 纯灰阶区域框（当前推荐）

- 灰盒：`docs/battle_map_1920_a2_02_pure_graybox.png`
- 脚本：`tools/art/make_a2_pure_graybox.py`
- 原图：`docs/rika-test/a2_pure_a_0.png`
- 1px/64：`docs/rika-test/a2_pure_a_old_1px64.png`
- 游戏预览：`docs/rika-test/a2_pure_a_preview.png`
- 对比：`docs/rika-test/a2_graybox_compare.png`
- 规则：`docs/map_graybox_rule.md`

结论：

- Rika 没有照抄灰盒颜色；门/矮墙/水池/树都成立，材质和光照由 prompt 控制。
- 纯灰阶版比彩色灰盒更接近“完整遗迹庭院”，方向正确。
- 中心仍偏大/空，顶部破拱可再加强；这是构图问题，不是灰盒材质误导。
- **后续灰盒统一用纯灰阶区域框，不再画材质色/纹理/小物件。**

## 6. 运行时接入

1. Rika 输出 2730–2752×1536，不是 128 原生。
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

## 9. A2-05（2026-12-03，浅俯视 + 高饱和）

- 灰盒：`docs/battle_map_1920_a2_05_pure_graybox.png`
  脚本：`tools/art/make_a2_05_pure_graybox.py`
  规则补充：`docs/map_graybox_rule.md` §2.5（棋盘外方块允许顶/正面两阶灰）
- Rika：`/generate-map --style Retro --bg Flat`
- 色板：`#35B36A`（翠绿）`#8FE8A8`（薄荷）`#E8D5A6`（暖沙）`#3A2A1E`（深棕描边）`#8A6240`（黄铜）
- 结果（本地候选，未入库）：
  - 原图 `docs/_local/a2_05_0.png`（2752×1536，139s，gen_id `4b279601-dbf3-4859-9d47-d302ae40a0d2`）
  - 1px/64 `docs/_local/a2_05_1px64.png`（`finalize_map --block 1 --colors 64 --outline 0`）
  - 预览 `docs/_local/a2_05_1px64_preview.png`
- 结论：饱和度、方块体积、拱门/石柱/木箱/齿轮的浅俯视观感都达到参考图方向；中心沙地偏亮，
  当前先由 DOF + 网格解决，棋盘压暗暂缓。
- prompt 要点：`slight tilt about 15 degrees` / `visible top and front faces` /
  `high saturation` / `short contact shadows to the lower-right` /
  `no pipes, no railings` / `no platform, no dais` / `no desaturated, no olive green`。
- 三条教训：
  1. 灰盒里的**直横带**会被读成管线/栏杆；
  2. 棋盘内**比底色亮的灰区**会被读成亮色石地板，压单位对比；
  3. 墙/遗迹只画平面 → 成图是扁带；画「顶面 + 正面」两阶才长体积。

*2026-12-03 追加。*

### A2-06（成功，2026-12-03）

- 前 4 次：同一灰盒（a2_05）+ 参考色板 + 多色相 prompt，在 275–349s 返回 `failed / error`，积分均已退回。
- `job` 查询 `error` 字段只有 `"error"`，无细节；同灰盒的 A2-05 曾 139s 成功。
- 判断：服务端拥塞/超时，非 prompt、灰盒或网络问题（`credits` 0.37s 正常）。
- **2026-12-03 重试成功**：58s，2752×1536，2 积分；gen_id `23d70024-547b-4419-b38c-b520a6076df5`。
- 输出：
  - 原图 `docs/rika-test/a2_06_raw_2752.png`
  - 1px/64 `docs/rika-test/a2_06_1px64.png`
  - 预览 `docs/rika-test/a2_06_preview.png`
  - 对比 `docs/rika-test/a2_05_vs_06.png`
- 结论：**当前美术最强的一版**；拱门/断墙/花/水池/齿轮/木箱都成立，色相比 A2-05 更丰富、没有荧光绿。
- 剩余问题：中心沙地偏亮、面积大；先只做 DOF，棋盘压暗暂缓；可选 43 色 remap，不改构图。

### A2-06 后处理对比（2026-12-03）

详见 `docs/a2_06_postprocess_compare.md`，总对比 `docs/rika-test/a2_06_post_compare_all.png`。

- 旧 `finalize_map` 1px/64：最稳，保色正常。
- 新 `pixelize_pro map` + 全局 64 色母板：中心奶油沙地被映射成浅粉 `#F2CBC7`，失败。
- 原因：母板缺少接近 `#EFDAA7` 的暖奶油色，浅粉在 RGB 距离下更近。
- 修复：母板补 `#EFD9A5` 后恢复正常；43 色地图色板也能修，但更平（采样色数 29,709 vs 旧版 35,108）。
- 当前结论：**A2-06 继续用旧 `finalize_map` 1px/64**；新管线等母板补色 + 3 张地图回归后再考虑默认。

*2026-12-03 追加。*

## 9.1 A2-07 无描边/平涂测试（2026-12-03）

目标：去掉 1px 描边和软过渡，靠色块/明度差分离物体；测试 24–32 色。

- 9 次成功 Rika，余额 672→652（含一次超时重试计费）。
- `a2_07`：A2-05 灰盒 + 无描边 prompt → 棋盘被读成石地板，水池/黑树冠进入棋盘，失败。
  gen_id `b9f85e32-42e5-40e9-ad3d-1bef04223d6b`
- `a2_07b`：A2-05 灰盒 + 禁止石地板 → 出现天空/地平线 + 围墙环，变成庭院，失败。
  gen_id `0bd58d53-200a-46d2-89c4-f28370435b37`
- `a2_07c`：A2-02 pure 灰盒 + 禁止天空/石地板/围墙环 → **无描边、平涂、无天空**，可用风格样本。
  gen_id `e33a5dfd-e740-4c50-96e1-66dd30202ac7`
- `a2_07d`：A2-05 + 允许石板 → 细节更多，但中央大石台 + 树冠压进棋盘，不可用。
  gen_id `bfc12def-4e03-4c26-8563-8b7be094a467`
- `a2_07e`：A2-02 pure + 低矮石板碎片（<20%）+ 禁止大石台/树冠 → 无描边、棋盘干净，但只有 5 个色相族、主色相 62%，色彩偏单一。
  gen_id `4e46bd20-fb14-4ce9-8bb9-466f1a06db71`
- `a2_07f`：07e + 06 的 16 色锚点 + 蓝水/珊瑚/金黄/白花 → 色相回到 7 族、主色相 33%，接近 06；但中心仍是一整块空沙地。
  gen_id `32b7fe9c-6b55-4be2-a162-fdfd126604b2`
- `a2_07g`：07f + 中心草/泥/低矮石板马赛克（石板约 35%）→ 色相 6 族、主色相 30%，但色块过大，像迷彩/拼布，不如 07f 自然。
  gen_id `4162bce5-aebd-412e-a977-868056d27606`
- `a2_07h`：07f + 8–24px 小尺度石板/苔藓/草簇 → 色块尺度自然，但整体偏暗（sat 0.392 / val 0.522）。
  gen_id `0c3991d3-849a-44f4-96d0-2ffb8007ae80`
- `a2_07h bright`：07h 后处理提亮/提饱和（sat 0.410 / val 0.568 / hues 7 / top 30%）→ **当前最平衡版本**。
- `a2_07i`：07h + 更强日照/花量 → 色彩最足（sat 0.441 / hues 8 / top 39%），但边缘花丛偏多，抢戏。
  gen_id `b0430363-221b-4226-9eaf-1a2134717865`
- `a2_07h bright + 景深`：轻 r=3 / 平滑 r=6 / 强 r=9；**平滑档 r=6、清晰带 16%–80%、过渡 14% 最稳**，强档会糊掉顶部破拱。
  对比 `docs/rika-test/a2_07h_bright_dof_compare.png`；预览 `docs/rika-test/a2_07h_bright_dof_smooth.png`。
- 文件：
  - 07c 对比 `docs/rika-test/a2_07_flat_compare.png`
  - 07d vs 07e `docs/rika-test/a2_07de_flat_compare.png`
  - 06 vs 07f/07g `docs/rika-test/a2_06_vs_07fg.png`
  - 07f/07h/07i 预览 `docs/rika-test/a2_07f_h_i_preview.png`
  - 07h bright 64 色 `docs/rika-test/a2_07h_flat_1px64_bright.png`
  - 07h bright 预览 `docs/rika-test/a2_07h_flat_preview_bright.png`
  - 07i 预览 `docs/rika-test/a2_07i_flat_preview.png`
  - 脚本 `tools/art/run_a2_07_flat.py` … `run_a2_07i_flat.py`

结论：

- **Rika 能做到无描边/平涂/少色**，但构图控制会明显下降。
- A2-05 灰盒的方块/围墙会被读成石地板或封闭庭院；A2-02 pure 更适合这个风格。
- 色彩不足的根因不是“颜色数量”，而是**色相族太少、主色相占比过高**；07f 用 06 的 16 锚点后恢复正常。
- Rika 会把“细节”做成大石台/大树；要保棋盘可玩，细节必须来自**小尺度扁平石板/草斑**，而不是立体道具。
- **07g 的色块过大**，像迷彩；**07h bright 是当前最平衡版本**：07f 的尺度 + 小尺度细节 + 亮度/色彩接近 06。
- **07i 色彩最足，但花丛偏多**；如果选 07i，需要减少边缘花量。

*2026-12-03 追加。*

## 9.2 A2-08 墙贴棋盘外缘（2026-12-03）

目标：保留墙/遗迹，但让墙贴着 `328,242 1024×512` 棋盘外缘，右侧留空给 RIGHT UI。

- 灰盒：`docs/battle_map_1920_a2_08_pure_graybox.png`（脚本 `tools/art/make_a2_08_pure_graybox.py`）
- 生成：`tools/art/run_a2_08_wall.py`，179s，2 积分，gen_id `d51c3353-2dac-4032-83d7-e8ea1b3ec04e`
- 输出：
  - 原图 `docs/rika-test/a2_08_wall_0.png`
  - 1px/64 bright `docs/rika-test/a2_08_wall_1px64_bright.png`
  - 预览 `docs/rika-test/a2_08_wall_preview.png`
  - 对位对比 `docs/rika-test/a2_07h_vs_08_wall.png`
  - 棋盘/UI overlay `docs/images/a2_08_ui_overlay.png`
- 结果：墙框约在棋盘外 28–48px，右侧墙落入 RIGHT UI（1392+）；对位比 A2-07h 明显改善。
- 代价：画面更封闭、更矩形；棋盘区域是一块深绿矩形，需要确认是否接受“墙框=棋盘边界”的观感。
- **美术门槛未过**：val 0.482 / hues 6 / top 54% / colors 16,647；只作为对位实验，不进入主候选。
- 状态：**待确认**。若采用，需要先补回 07h 的构图/色彩骨架并过门槛；否则回到 ground-only + 独立墙 props。

*2026-12-03 追加。*

## 9.3 A2-09 居中布局（2026-12-03）

目标：LEFT/RIGHT 360，BOARD/BENCH 居中到 `448,242 / 448,876`，保留 07h 的路径/外围层次。

- 灰盒：`docs/battle_map_1920_a2_09_pure_graybox.png`（A2-02 整体右移 120px，脚本 `tools/art/make_a2_09_pure_graybox.py`）
- 3 次 Rika，共 6 积分，余额 650→644：
  - `a2_09`：大沙地 + 墙下黑条，FAIL（val .641 / hues 6 / top 61% / colors 15,305）
  - `a2_09b`：色彩分布改善但细节太少，FAIL（val .516 / hues 8 / top 38% / colors 9,522）
  - **`a2_09c`：07h 原 prompt + 居中灰盒，PASS**（val .573 / hues 7 / top 24% / colors 26,822）
- 09c 输出：
  - 原图 `docs/rika-test/a2_09c_wall_0.png`
  - 1px/64 bright `docs/rika-test/a2_09c_wall_1px64_bright.png`
  - 预览 `docs/rika-test/a2_09c_wall_preview.png`
  - 对比 `docs/rika-test/a2_07h_vs_09c.png`
- 结果：棋盘居中、美术门槛通过；但棋盘外有一圈深绿带/墙框，右墙靠 RIGHT UI 遮挡。
- **复检（2026-12-03）**：
  - `make_preview_1920.py` 仍用旧坐标 `BOARD 328 / LEFT 240 / RIGHT 1392`，所以 09c 预览里的网格/UI 是旧布局，看起来“没居中”有预览脚本的误导。
  - 09c 背景墙本身也不对称：左墙约 x≈400（距棋盘 48），右墙约 x≈1700（距棋盘 228）；上墙约 y≈130，下墙约 y≈800。原因是灰盒由 A2-02 整体右移 120px，右墙被带到 RIGHT UI 深处。
  - 新棋盘几何本身是 `448,242 1024×512`，居中；但背景墙框没有跟着对称。
- 状态：**待确认**。若采用，需要先做一张左右墙对称的 A2-10 灰盒/背景，并更新 preview/BoardView/UI；否则回 ground-only + props。

*2026-12-03 追加。*

## 9.4 A2-10 对称墙 + 360 居中（2026-12-03）

目标：新布局 `448,242 1024×512`，左右墙对称贴边，保留 07h 细节。

- 灰盒：`docs/battle_map_1920_a2_10_pure_graybox.png`（对称墙）+ `docs/battle_map_1920_a2_10d_pure_graybox.png`（不规则墙/碎石）
- 5 次 Rika，共 10 积分，余额 644→634：
  - `a2_10`：墙对称但过饱和，FAIL（sat .698 / hues 6 / top 30% / colors 26,597）
  - `a2_10b`：色相族 8，但绿色主色相 48%，FAIL（.423 / .577 / 8 / 48% / 21,499）
  - `a2_10c`：PASS（.458 / .633 / 7 / 38% / 22,106），但墙/草偏规整
  - `a2_10d`：不规则墙 + 4–16px 草石细节，top hue 46% FAIL（.473 / .593 / 9 / 46% / 19,864）
  - **`a2_10e`：PASS**（.451 / .574 / 9 / 29% / 29,516）
- 输出：
  - 10c 参考 `docs/rika-test/a2_10c_wall_preview_360.png`
  - 10e 原图 `docs/rika-test/a2_10e_wall_0.png`
  - 10e 1px/64 bright `docs/rika-test/a2_10e_wall_1px64_bright.png`
  - 10e 360 预览 `docs/rika-test/a2_10e_wall_preview_360.png`
  - 对比 `docs/rika-test/a2_10c_vs_10e.png`
- 预览脚本已加 `--layout 360`：`make_preview_1920.py --layout 360`。
- 结果：10e 墙更碎、草/石细节更细，门槛通过；棋盘仍偏泥地，但比例可接受。
- 状态：**待确认**。若采用，更新 BoardView/UI 到 `448,242 / 448,876`，并接 10e 背景。

*2026-12-03 追加。*

## 9.5 A2-10i/j 随机遗迹（2026-12-03）

目标：10e 像规整花园；把墙/地表改成不对称遗迹、塌墙、倒石、断柱、碎石。

- 灰盒：`docs/battle_map_1920_a2_10i_pure_graybox.png`（不对称塌墙 + 碎石，脚本 `tools/art/make_a2_10i_pure_graybox.py`）
- 2 次 Rika，4 积分，余额 632→628：
  - `a2_10i`：随机遗迹成立，但太灰，FAIL（sat .365 / val .505 / hues 5 / top 38% / colors 16,778）
  - **`a2_10j`：PASS**（sat .284 / val .554 / hues 7 / top 25% / colors 25,422），遗迹随机感强，但颜色偏灰
- 输出：
  - 原图 `docs/rika-test/a2_10j_wall_0.png`
  - 1px/64 bright `docs/rika-test/a2_10j_wall_1px64_bright.png`
  - 360 预览 `docs/rika-test/a2_10j_wall_preview_360.png`
  - 对比 `docs/rika-test/a2_10e_vs_10j.png`
- 结论：10j 明显更像遗迹，但墙砖出现深色缝/暗边，颜色比 10e 灰；下一步可保留 10j 骨架，把颜色/墙缝拉回 10e 的暖石+平涂。

*2026-12-03 追加。*

## 9.6 A2-10k 结构化遗迹（2026-12-03）

目标：10j 遗迹骨架 + 10e 色彩 + 结构化像素簇（石头 3–4 阶、草 4–12px、泥 8–24px）。

- 灰盒：`docs/battle_map_1920_a2_10i_pure_graybox.png`
- `a2_10k`：视觉上遗迹随机感/石块分层明显好于 10e，但 **hue families 6/7，差 1**（sat .417 / val .591 / top 30% / colors 25,445）
- `a2_10l`：补蓝水/珊瑚/白花色量，Rika `failed/error`，未出图
- 输出：
  - 原图 `docs/rika-test/a2_10k_wall_0.png`
  - 1px/64 bright `docs/rika-test/a2_10k_wall_1px64_bright.png`
  - 360 预览 `docs/rika-test/a2_10k_wall_preview_360.png`
  - 对比 `docs/rika-test/a2_10e_vs_10k.png`
- 结论：10k 是目前最接近“遗迹而非花园”的骨架；只差色相族，下一步补蓝水/珊瑚/白花色量，或服务恢复后重试 10l。

*2026-12-03 追加。*

## 9.7 A2-10m/n 角色密度基准（2026-12-03）

- `a2_10m`：10k + 冷灰蓝石/角色密度元指令 → 过暗过灰（sat .300 / val .491），强行提亮后仍脏，不采用。
- `a2_10n`：
  - 灰盒：`docs/battle_map_1920_a2_10n_pure_graybox.png`，墙改成**大块不规则石头体（2–3 块/侧）**，避免砖排；
  - prompt：回到 10k 骨架，删除冷灰蓝石/角色密度元指令，加 `sunlit, medium brightness`、两个小蓝水池、更大珊瑚/白花簇、金黄野花；
  - 后处理：`--sat 1.04 --val 1.06 --add 1`；
  - **PASS**：sat .410 / val .571 / hues 8 / top 20% / colors 30,815。
- 输出：
  - 原图 `docs/rika-test/a2_10n_wall_0.png`
  - 1px/64 bright `docs/rika-test/a2_10n_wall_1px64_bright.png`
  - 360 预览 `docs/rika-test/a2_10n_wall_preview_360.png`
- 结论：10n 是目前“遗迹随机感 + 颜色 + 像素精度 + 门槛”综合最好的一版，**当前候选**。

*2026-12-03 追加。*

## 9.8 A2-10o/p 开放地景（2026-12-03）

目标：去掉 10n 的四面墙框，回到 07h 的开放地景，同时保持 448 居中布局。

- 灰盒：`docs/battle_map_1920_a2_10o_pure_graybox.png`（只留顶部破拱 + 散落残块，无左右下墙）
- `a2_10o`：构图正确，但色相族 6 / 色数 16,836，FAIL
- `a2_10o2`：加花/水后整体偏绿，top hue 66%，FAIL
- **`a2_10p`：10o 灰盒 + 10n 色彩配方 + 明确无墙框，PASS**（sat .384 / val .588 / hues 7 / top 29% / colors 21,905）
- 输出：
  - 原图 `docs/rika-test/a2_10p_wall_0.png`
  - 1px/64 bright `docs/rika-test/a2_10p_wall_1px64_bright.png`
  - 360 预览 `docs/rika-test/a2_10p_wall_preview_360.png`
  - 对比 `docs/rika-test/a2_07h_vs_10p.png`
- 结论：10p 回到 07h 的开放地景，同时保持居中布局、颜色和门槛；**当前候选**。

*2026-12-03 追加。*

## 9.9 运行时切换 360 居中（2026-12-03）

- 决策：不调构图，直接把 `a2_07h/bg_sharp.png` 按 360 居中布局接进运行时。
- 代码：
  - `scripts/scenes/battle.gd` → `ORIGIN (448,242)`
  - `scripts/battle/board_view.gd` → `ORIGIN (448,242)`；`_ready` 对 SubViewport 做 `mouse_exited` 保护
  - `scripts/dev/map_layer_test.gd` + `scenes/dev/map_layer_test.tscn` → Board 位置同步到 `448,242`
- 布局：LEFT/RIGHT 各 360（`24,144` / `1536,144`），BOARD `448,242 1024×512`，BENCH `448,876 1024×180`。
- 验证：
  - 预览 `docs/rika-test/a2_07h_centered_preview.png`
  - 运行时 1:1 截图 `docs/rika-test/runtime_360_boardview.png`（`capture_boardview.gd` 改用 SubViewport 1920×1080）
  - 选中/悬停格实测落在 `(2,1) → 704,370`、`(4,2) → 960,498`，与背景对齐。
- 结论：07h 背景 + 居中布局 + DOF 可直接作为当前战斗场景基线。

*2026-12-03 追加。*

## 10. 风格锚点 16 色（2026-12-03）

- 色板：`assets/palette.gpl` 的 spring 子集（20 色 = 16 锚点 + 4 高光，按材质/角色提取：轮廓 / 草 4 阶 / 石 3 阶 / 水 2 阶 / 木 / 珊瑚 / 金黄 / 白花）。
- 来源：`docs/rika-test/topdown_map_0.png` 的 k-means + 最暗/最亮分位 + 点缀色采样。
- 用途：Rika `domain_color`、验收色卡、手绘/外包参考。

remap 测试结论：

| 对象 | 结果 |
|---|---|
| 参考图自己 → 16 色 | 几乎不掉质量，草/石/水/珊瑚/金黄/白花都在（16 色够用） |
| a2_05 → 16 色 | `#FACB68` 金黄会吸走大片亮沙 → 反而更黄 |
| a2_05 → 15 色（去金黄） | 沙地回到暖奶油，但整体更平 |

- 所以：**remap 继续用 43 色（面积色 + accent），16 色只做生成 / 验收**。
- a2_06（已完成，2026-12-03）：`python tools/art/run_a2_06.py`
  （内部：16 色 domain_color + 多色相 prompt + finalize + preview；失败自动退分，gen_id 写 `docs/_local/last_gen_id.txt`）

*2026-12-03 追加。*

## 11. A2-12 / A2-13（2026-12-03）

### A2-12（当前运行时背景）

- 灰盒：`docs/battle_map_1920_a2_12_pure_graybox.png`
  - 空地外扩 40px：`408..1512 / 202..794`（真实棋盘 448..1472 / 242..754）
  - 破拱与顶部断墙整体上移，避免压棋盘上沿
- 脚本：`tools/art/make_a2_12_graybox.py` / `tools/art/run_a2_12.py`
- 结果：
  - `docs/rika-test/a2_12_raw_2752.png`
  - `docs/rika-test/a2_12_1px64_bright_deoutline.png`
  - `docs/rika-test/a2_12_preview_360.png`
- 运行时：`assets/sprites/maps/a2_12/bg_sharp.png` + `bg_blur.png`（DOF radius 6），
  `scenes/battle/battle.tscn` 已切换；`battle.gd` ORIGIN `(448,242)`。（2026-12-04 已换 a2_12b）
- 指标：棋盘内 water 0% / dark 0%；sat .405 / val .649 / colors 30,941；hues 6/12（门槛 7）。

### A2-13（棋盘外加池塘/灌木，未出图）

- 脚本：`tools/art/run_a2_13_deco.py`（同灰盒；prompt 加 far-corner ponds / outer bushes）
- 连续 2 次 `output_moderation`（118s / 94s），积分退回；**暂缓**。
- 建议：装饰改用独立 sprite（灌木/池塘）放在棋盘外，而不是继续烘焙进背景。

### 备选与修复

- 当前运行时：**a2_12b**；上一版 **a2_12**；**a2_07h** 与 10p 为备选。
- 修复 3 个资源文件的 UTF-8 BOM（`paladin_sprite_frames.tres` / `paladin_view.tscn` / `unit_view.tscn`），
  否则 Godot 4.7 解析报 `Expected '['`。

*2026-12-03 追加。*

## 12. A2-12b / A2-13 重跑（2026-12-04）

目标：A2-12 差 1 个色相族（hues 6/7）；A2-13 重跑，看能否用远角池塘/灌木补色。

### A2-12b

- Rika 生成尝试：
  - b1：hues 7 但把灰盒侧墙连成四面围合，不采用；
  - b2：开放构图但 hues 6/12，且外圈出现大量碎点，不采用。
- 最终方案：A2-12 成品 + 青绿色相偏移（145–180° → +30°），脚本 `tools/art/hue_shift_band.py`。
  - 只动青绿阴影，画面与 A2-12 基本一致；不重生成、不加噪点。
  - 指标：sat .403 / val .649 / hues 7 / top 40% / colors 33,996 → **PASS**。
- 输出：
  - `docs/rika-test/a2_12b_hue30.png`
  - `docs/rika-test/a2_12b_preview_360.png`
  - 对比 `docs/rika-test/a2_12_vs_12b.png`
  - 细节对比 `docs/rika-test/a2_12_vs_12b_detail.png`（差异裁切 + 指标 + 色相直方图）
  - 运行时截图 `docs/rika-test/runtime_360_a2_12b.png`
  - 运行时资源 `assets/sprites/maps/a2_12b/bg_sharp.png` + `bg_blur.png`（**已切换**）
- 结论：a2_12b 为**当前运行时背景**；a2_12 为上一版；07h 为备选。
- 复盘：`docs/map_success_recipe.md`（07h / A2-12 成功原因、prompt 模板、失败模式）。

### A2-13 重跑

- 本次成功出图（2816×1536，无 moderation），输出：
  - `docs/rika-test/a2_13_raw.png`
  - `docs/rika-test/a2_13_1px64_bright_deoutline.png`
  - `docs/rika-test/a2_13_preview_360.png`
- 指标：sat .470 / val .624 / hues 7 / **top 47% FAIL**（黄绿草占比过高）。
- 构图仍四面围合，池塘只在远角，整体更像花园庭院；**不采用**。
- 结论：靠烘焙池塘/灌木补色不可行；装饰仍建议独立 sprite。

*2026-12-04 追加。*

## 13. 浅层地形 A2-14/15/16（2026-12-04）

目标：按 `docs/map_success_recipe.md` 做浅层（1–3 层）其他地形，保持 448 布局 + 40px 空地；
结构全部在棋盘外，不围合。三张均通过硬门槛，**均未切换运行时**（运行时仍为 a2_12b）。

### A2-14 关卡前庭

- 灰盒：`docs/battle_map_1920_a2_14_checkpoint_pure_graybox.png`
  - 中心：苔石广场 + 压实土；顶部破拱、左上售票亭、左右检票栏杆、绿幡、货箱。
- Prompt 抓手：`ruined checkpoint forecourt` / `collapsed stone gate` / `broken ticket booth` /
  `iron railings` / `deep green banners` / `brass plaques` / `red wax seals` / `no text`。
- 首版：sat .355 / val .546 / hues 7 / top 36% / colors 29,149 → PASS（偏暗）。
- 提亮版（`--sat 1.06 --val 1.08 --add 2`）：sat .372 / val .595 / hues 7 / top 35% / colors 32,695 → **选定：关卡前庭保留原版**。
- 输出：`docs/rika-test/a2_14_checkpoint_*` + `assets/sprites/maps/a2_14_checkpoint/`。
- **A2-14b（07h 式重跑，实验）**：去掉近黑锚点 `#181826`；重复 `no outlines / no dark outlines / no contour around props`；
  写明 `each object edge is a hard color boundary only`、`booth/railings/arch are flat color silhouettes with no dark outline`。
  - 首版 sat .385 / val .509（差 0.011）→ 提亮 `1.05/1.08/+2` 后：
    sat .400 / val .555 / hues 7 / top 32% / colors 24,159 → PASS（实验，不替换原版）。
  - 轮廓从 2–3px 压到 **1px 左右**，接近 07h；再叠线状去描边会伤结构，不采用。
  - 输出：`docs/rika-test/a2_14_checkpoint_b2_*` + `assets/sprites/maps/a2_14_checkpoint_b2/`；
    对比 `docs/rika-test/a2_14_outline_compare.png`、`a2_14_vs_14b_checkpoint.png`。

### A2-15 采石场

- 灰盒：`docs/battle_map_1920_a2_15_quarry_pure_graybox.png`
  - 中心：浅砾石 + 米色土 + 苔藓；顶部矿架、铁轨、矿车、破吊臂、岩壁。
- 首版用 `ochre dirt`：top hue 60% FAIL（中心成大片橙色土）。
- 修正版：去掉 `ochre`，改 `pale gravel / warm beige dirt / cool gray stone`，加 `patchy moss`、
  远角两个青水池、`no large orange dirt field`。
- 首版 b：sat .311 / val .547 / hues 7 / top 21% / colors 32,987 → PASS（偏灰）。
- 提亮版（`--sat 1.10 --val 1.10 --add 2`）：sat .339 / val .605 / hues 7 / top 21% / colors 36,895 → 候选 b。
- **b2（07h 式强无描边）**：去掉近黑锚点；`headframe/rails/cart/crane/banners are flat color silhouettes with no dark outline`；
  保留浅砾石/苔藓/青水池；sat .364 / val .619 / hues 7 / top 29% / colors 38,377 → 候选 b2（实验，不替换原版）。
- 输出：`docs/rika-test/a2_15_quarry_*`、`a2_15_quarry_b2_*` + `assets/sprites/maps/a2_15_quarry/`、`a2_15_quarry_b2/`。

### A2-16 菌菇湿地

- 灰盒：`docs/battle_map_1920_a2_16_fungal_pure_graybox.png`
  - 中心：深色土 + 苔藓 + 小根须；顶部巨根拱、边缘菌簇/湿石、远角水池。
- Prompt 抓手：`root-bound cavern floor` / `mossy roots` / `pale mushroom clusters` /
  `muted violet mushroom caps` / `teal pools` / `old wooden number tag` / `no glow`。
- 首版：sat .359 / val .387 / hues 6 / top 34% → FAIL（过暗 + 少一族）。
- 提亮版（`--sat 1.10 --val 1.40 --add 8`）：sat .390 / val .563 / hues 7 / top 35% / colors 40,835 → 候选 b1。
  - 提亮后紫色菌簇进入 bin8，补足第 7 族。
- **b2（07h 式强无描边）**：轮廓干净，但色彩被压掉（sat .370 / val .477 / hues 5）→ FAIL。
- **b3**：加紫/品红/青菌簇、放大远角青水池，分两次提亮（`1.10/1.45/+8` → `1.08/1.06/+2`）；
  sat .380 / val .564 / hues 7 / top 30% / colors 43,365 → 候选 b3（实验，不替换原版）。
- 输出：`docs/rika-test/a2_16_fungal_*`、`a2_16_fungal_b3_*` + `assets/sprites/maps/a2_16_fungal/`、`a2_16_fungal_b3/`。

### 三联对比

- `docs/rika-test/shallow_terrains_v4.png`：关卡前庭 / 采石场 / 菌菇湿地（**选定原版**）。
- `docs/rika-test/shallow_terrains_v3.png`：A2-14 原版 / 采石场 b2 / 菌菇 b3（强无描边实验，历史）。
- `docs/rika-test/shallow_terrains_v2.png`：A2-14b（07h 式实验）/ 采石场 / 菌菇湿地（历史）。
- `docs/rika-test/shallow_terrains_v1.png`：旧版三张（历史）。
- 复刻要点：先定中心材质与边缘地标；色相族靠边缘水/花/菌补；暗地形用大幅提亮（V×1.4）而不是重生成；
  采石场避免 `ochre`，菌菇避免 `glow/neon`。
- 去描边复测：`deoutline_lines.py` 只能减少 1px 线；2–3px 道具轮廓仍在（`docs/rika-test/shallow_outline_clean_test.png`），
  需要改独立 sprite 或手修。A2-14b/A2-15b2/A2-16b3 证明“07h 式强 prompt + 去近黑锚点”可把 2–3px 压到 1px。
- 色彩保留：强无描边会顺带压色；A2-16b2 掉到 hues 5，b3 补紫/品红/青菌簇后才回到 7 族。

*2026-12-04 追加。*

## 网页地图（2026-12-06 实测，仅备选）

> **决定：地图继续走 API 结构图**（	ools/rika/rika_client.py map）。网页地图尺寸/结构/描边不可控，只作备选。

- 网页「像素地图生成」可用：空结构网格 + 俯视 prompt，原生 2730×1536，2 积分/张。
- 结构编辑器是平台跳跃语义（实心/梯子/平台），俯视场地建议**空网格**。
- 后处理走 inalize_map.py；完整对比见 docs/rika_web_map.md。
