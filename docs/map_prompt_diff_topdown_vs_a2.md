# 早期 topdown 与当前 A2：prompt / 流程差异分析

> 对比对象：`docs/rika-test/topdown_map_0.png`（早期，美术上更好）与 `docs/rika-test/a2_rika_try1_0.png`（当前 A2 首测）。
> 四宫格对比：`docs/rika-test/topdown_vs_a2_compare.png`
> 结论先行：**不是 Rika 变差，而是任务从“概念地图”变成了“可玩战斗背景”，同时结构图和 prompt 都把画面推向了硬矩形、空中心、长阴影。**

![四宫格对比](rika-test/topdown_vs_a2_compare.png)

---

## 1. 两张图分别是什么

| | 早期 `topdown_map_0` | 当前 `a2_rika_try1_0` |
|---|---|---|
| 目标 | 测试 Rika 能不能做俯视地图 | A2 苔藓遗迹战斗背景 |
| 结构图 | `topdown_structure.png`，1024×1024 | `battle_map_1920_a2_01_color_graybox.png`，1920×1080 |
| 输出 | 2048×2048，原生 | 2752×1536，之后缩到 1920×1080 |
| 后期 | 无 | 旧 `finalize_map` / 新 `pixelize_pro map` 对比 |
| 结果 | 完整场景，路网/遗迹/水池/树冠 | 硬矩形泥地 + 高墙 + 大块平面阴影 |

早期图不是“更好的战斗地图”，而是一张**更好的概念地图**。它没有 8×4 棋盘、没有 16:9、没有可玩性约束。

---

## 2. 原始 prompt（逐字）

### 2.1 早期 `topdown_map_0`

```text
top-down orthographic pixel art game map, bird's-eye view, overhead plan view, no horizon, no side view,
shallow layer forest ruins, grass clearing, stone paths, ruined walls, pond, red accent plants,
sunlight dapples, high saturation, readable layout
```

```bash
--style Retro --bg Flat
--color "#3FAE6A" "#D9C7A3" "#E4574C"
```

特点：36 词，2 个 `no`；只描述“地图 + 场景 + 可读布局”，没有战斗区、低细节、色数、1px、负面清单。

### 2.2 当前 A2

```text
high-detail pixel art battle background, top-down 3/4 view about 22.6 degrees, full-bleed 16:9 scene,
flat central clearing, low-detail center, mossy stone ruins entrance at the top, broken stone arch and low mossy walls,
olive green short grass, warm dirt clearing, moss and small stones, warm top-left sunlight, cool teal shadows,
light shafts through the ruins, low-saturation environment, 48-64 color palette, 1px pixel detail, crisp edges,
no thick black outlines, no soft halos, no autumn red or orange foliage, no props inside the central clearing,
no platform, no raised rim, no grid lines, no slab seams, no text, no UI, no characters
```

```bash
--style Retro --bg Flat
--color "#5da75d" "#7492a1" "#ca9d81" "#4ca180" "#cfa055"
```

特点：101 词，11 个 `no`；叠加了视角、光照、色数、1px、低细节中心、负面清单。

---

## 3. 关键差异

| 维度 | 早期 | 当前 A2 | 影响 |
|---|---|---|---|
| 任务 | `game map` | `battle background` | 前者允许全图铺细节；后者要求中心可读、为空 |
| 视角 | `top-down orthographic` / `bird's-eye` / `overhead plan` / `no side view` | `top-down 3/4 view (22.6°)` | 3/4 让墙有高度、有侧面、有长投影 |
| 构图 | 草地 + 十字石路 + 4 遗迹 + 水池 + 树丛 | 中央硬矩形泥地 + 顶部拱门 + 两侧高墙 | Rika 直接照搬大色块，矩形变成硬边泥地 |
| 中心 | 十字路口，有路/草/碎石 | `low-detail center` + `no props inside` | 中心被理解成“空”，只剩平面色块 |
| 光照 | `sunlight dapples` | `warm top-left sunlight` + `cool teal shadows` + `light shafts` | 强方向光 + 光柱 → 大块硬阴影 |
| 色彩 | `high saturation` + 红/蓝/暖石 | `low-saturation` + 禁止红橙 | 色相变窄，画面只剩绿/桃/青灰 |
| 细节约束 | 无 | `48-64 color` + `1px pixel detail` + `crisp edges` | 模型进一步简化，细节密度下降 |
| 负面词 | 2 个 | 11 个 | 模型在“不要平台/不要投影/不要道具”上过度收敛 |
| 结构图 | 深灰底、简单几何、96 网格、42% 中央草地 | 高饱和色块、硬矩形棋盘、25% 中央泥地、高墙 | 结构图本身决定了“台子感”和“空中心” |
| 输出/后期 | 2048 原生，无缩放 | 2752 → 1920，非整数缩小 + 限色/网格化 | 边缘和色阶进一步变软/变少 |

---

## 4. 为什么早期更好看（按影响排序）

### 4.1 结构图是第一原因

Rika 的 `/generate-map` 是**结构图驱动**，不是“理解意图”驱动。

- 早期结构图给的是：草地、十字石路、4 个遗迹 footprint、水池、树丛。
- A2 结构图给的是：一块巨大的桃色矩形、三面高墙、一个拱门。

所以早期成图自然长出“路网 + 地标 + 水池 + 树冠”；A2 成图自然长出“硬矩形泥地 + 高墙 + 墙的投影”。  
**prompt 只能修饰，不能把矩形结构变成路网。**

另一个细节：早期结构图有 96 网格，但成图里没有网格——Rika 对细线不敏感，对**大色块/大轮廓**敏感。  
A2 灰盒的问题不是“没有网格”，而是那块高对比桃色矩形和贴边高墙。

### 4.2 `3/4 view` 与 `light shafts` 制造了硬阴影

- 早期：`top-down orthographic` + `no side view` + `sunlight dapples`，墙面没有高度，几乎没有长投影。
- 当前：`3/4 view (22.6°)` 明确允许看到墙侧面；`warm top-left sunlight` + `light shafts` 又给了强方向光。
- 结果：侧墙把大块阴影投到棋盘上，直接压过中心。

这是“风格 brief 里的 22.6°”与“战斗背景必须平”之间的冲突。**战斗背景应优先纯俯视，而不是 3/4。**

### 4.3 “低细节中心”被理解成“空中心”

`low-detail center` + `no props inside the central clearing` 是非常强的指令。  
Rika 的执行结果是：中心铺一块纯色泥地，只放几颗小石头，没有路、没有草簇、没有明度变化。

早期没有这个约束，中心是十字路口，路的边缘、石块、草、花自然提供了低对比细节。  
**低细节 ≠ 空；应该是低对比、低干扰，而不是没有信息。**

### 4.4 色彩约束过窄

- 早期：高饱和 + 红/蓝/暖石，画面有冷（水/阴影）暖（石/光）对比和少量红色点缀。
- 当前：`low-saturation` + `no autumn red or orange`，只剩橄榄绿、桃色泥、青灰石。
- 实测饱和度其实差不多（0.443 vs 0.442），但 A2 的**色相种类和色阶层次更少**，所以显得闷。
- 真正的问题不是“饱和度过高”，而是**颜色种类少 + 大块平面 + 细节密度低**。

### 4.5 负面词过多

早期 2 个 `no`；当前 11 个 `no`。  
负面词不是“删除键”，模型仍会围绕这些概念组织画面；同时每条约束都在缩小它的发挥空间。  
尤其 `no platform / no rim / no border / no drop shadows` 会让它更保守，最后得到一个“没有错误、也没有魅力”的平面。

### 4.6 画幅与后期

- 早期 2048×2048 原生输出，没有缩放，像素边缘是 Rika 直接生成的。
- 当前 2752×1536 → 1920×1080 是 **0.697× 非整数缩小**，再叠加限色/网格化，细节和色阶都会掉。
- 但注意：**A2 的构图问题在 raw 图里已经存在**，后期不是主因；后期只是让细节更少。

### 4.7 流程目标不同

早期是“看看 Rika 能不能做俯视地图”的探索，允许它自由构图。  
当前是“必须能放 8×4 棋盘、中心不能有道具、1px、16:9、无秋色”的生产任务。  
**约束越多，越容易得到正确但不好看的图。** 这不是模型退化，是任务变难了。

---

## 5. 量化对比

统一缩到 1024 长边后统计：

| 指标 | 早期 `topdown_map_0` | 当前 A2 |
|---|---:|---:|
| 原始尺寸 | 2048×2048 | 2752×1536 |
| 5-bit 颜色数 | **4,725** | **2,378** |
| 边缘密度 dx / dy | **0.0178 / 0.0184** | 0.0093 / 0.0113 |
| 中心 50% 标准差 | **0.156** | 0.097 |
| 平均饱和度 | 0.443 | 0.442 |
| 平均明度 | 0.526 | 0.615 |
| 暗部（V<0.25）占比 | 4.4% | 0.0% |

解读：

- A2 不是“更暗”，而是**更亮、更平、颜色更少、边缘更少**。
- 大块青灰阴影是中间调，不是暗部；它的问题是大面积同色，压掉了层次。
- 早期图的边缘密度约为 A2 的 **1.6–1.9 倍**，颜色种类约 **2 倍**。

---

## 6. 早期图不能直接拿来用

需要诚实说明：

- 2048×2048，不是 16:9；
- 没有 8×4 可放置棋盘；
- 路/遗迹/树会穿过战斗区；
- 水池、树冠会挡单位/点击；
- 它是概念地图，不是战斗背景。

所以要借的是它的**构图方法**，不是它的布局：

1. 用路网/地标组织画面，而不是一块空矩形；
2. 中心用“低对比细节”而不是“空”；
3. 纯俯视，不要 3/4 长阴影；
4. 保留少量冷暖/色相点缀，不要只剩绿+桃；
5. 让结构图自己就有节奏，而不是靠 prompt 硬救。

---

## 7. 下一版建议

### 7.1 先改灰盒（A2-02）

- 不用高饱和桃色矩形；用**纯灰阶区域框**，明度差控制在 1–2 阶，不画草/泥/石/水材质色。
- 棋盘边界用灰阶区域/轮廓表达，不画草/苔藓纹理，也不做 1px 硬直边。
- 去掉贴棋盘的高墙；改成**断续矮墙/破拱**，只放在屏幕边缘。
- 在棋盘外增加 3–4 个灰阶区域地标：断墙群、破拱、水池、树丛，形成早期图那种“路网 + 地标”的节奏。
- 构图仍为 16:9，但中央是**有机空地**，不是矩形台面。
- 结构图保持纯平面，不画墙侧面/高度；详见 `docs/map_graybox_rule.md`。

### 7.2 prompt 回到“俯视地图”语法

```text
top-down orthographic pixel art battle map, bird's-eye view, overhead plan view, no horizon, no side view,
full-bleed 16:9 scene, one continuous flat ground plane,
mossy ruins clearing with a soft-edged, low-contrast grass and dirt center,
irregular grass and moss transition, small stones, cracks, subtle path wear,
broken low walls and a ruined arch at the top edge, low ruin fragments around the outer edges,
small pond and tree clusters in the far corners, bronze mechanisms, small teal magic accents,
warm cream stone, olive green grass, muted teal water, brass highlights,
medium-high saturation at the edges, low contrast in the center, readable layout,
dappled sunlight, short soft shadows, no long cast shadows,
native pixel art, crisp hard edges, 48-64 color palette, 1px pixel detail,
no hard-edged rectangular clearing, no rectangular dirt patch, no raised platform, no dais, no rim, no border,
no tall walls near the clearing, no cliff, no side faces, no perspective, no grid lines, no slab seams,
no text, no UI, no characters
```

关键改动：

- `3/4 view` → `top-down orthographic`；
- 删掉 `light shafts`，只留 `dappled sunlight`；
- `low-detail center` → `low-contrast center`；
- 加 `soft-edged / irregular transition`；
- 加 `no long cast shadows / no hard-edged rectangular clearing`；
- 不再写 `no autumn red or orange` 这种把暖色全部禁掉的词；改用“暖石/黄铜/少量青色魔法”提供点缀。

### 7.3 出图策略

- 用修正后的 A2-02 灰盒跑 2 张：
  - A：偏“早期地图”语法（上面这版）；
  - B：生产约束版（保留更多 `no props in center`，但加软边/低墙/短阴影）。
- 先看 raw 图，不要急着后处理；raw 构图不行，后期救不回来。
- 选定后再做 1px/色板/边缘清理。

---

## 8. A2-02 验证结果

- 灰盒：`docs/battle_map_1920_a2_02_color_graybox.png`
- 脚本：`tools/art/make_a2_02_graybox.py`
- 原图：`docs/rika-test/a2_02_a_0.png`
- 1px/64：`docs/rika-test/a2_02_a_old_1px64.png`
- 游戏预览：`docs/rika-test/a2_02_a_preview.png`
- 对比：`docs/rika-test/a2_02_compare.png`

A 版实际 prompt：

```text
top-down orthographic pixel art battle map, bird's-eye view, overhead plan view, no horizon, no side view,
full-bleed 16:9 scene, one continuous flat ground plane,
mossy ruins clearing with a soft-edged low-contrast grass and dirt center,
irregular grass and moss transition, small stones, cracks, subtle path wear,
broken low walls and a ruined arch at the top edge, low ruin fragments around the outer edges,
small pond and tree clusters in the far corners, bronze mechanisms, small teal magic accents,
warm cream stone, olive green grass, muted teal water, brass highlights,
medium-high saturation at the edges, low contrast in the center, readable layout,
dappled sunlight, short soft shadows, no long cast shadows,
native pixel art, crisp hard edges, 48-64 color palette, 1px pixel detail,
no hard-edged rectangular clearing, no rectangular dirt patch, no raised platform, no dais, no rim, no border,
no tall walls near the clearing, no cliff, no side faces, no perspective, no grid lines, no slab seams,
no text, no UI, no characters
```

```bash
--style Retro --bg Flat
--color "#6a8f5f" "#9a8068" "#74858a" "#4f938c" "#bd9558"
```

结果：

- 硬矩形泥地、高墙、大块长阴影消失；A2-01 的构图硬伤解决。
- 中心仍偏大、偏空；顶部破拱偏弱，且被 TOP HUD 压住一部分。
- B 版（更多边缘植被/中心细节）偏碎；C/D 的“旧路”被 Rika 读成白色碎石/木桩，淘汰。
- 旧 `finalize_map` 1px/64 比 `pixelize_pro map` 更稳：后者用全局/A2 色板会把泥地映射出紫/栗色。
- 下一步只精修中心地表和破拱，不必再推倒重做构图。

### 8.1 后续修正：灰盒改纯灰阶区域框

彩色灰盒即使“中性化”，仍然会把桃色/绿色/灰蓝材质带进成图。后续统一改成**纯灰阶区域框**：

- 规则：`docs/map_graybox_rule.md`
- 灰盒：`docs/battle_map_1920_a2_02_pure_graybox.png`
- 原图：`docs/rika-test/a2_pure_a_0.png`
- 1px/64：`docs/rika-test/a2_pure_a_old_1px64.png`
- 预览：`docs/rika-test/a2_pure_a_preview.png`
- 对比：`docs/rika-test/a2_graybox_compare.png`

结果：Rika 不再照抄灰盒颜色，门/矮墙/水池/树成立；材质和光照由 prompt 控制。

**后续灰盒只画区域，不画草/泥/石/水/苔藓/小物件。**

## 9. 一句话总结

**早期图好看，是因为它被当成“地图”来画：路网、地标、水池、树冠、纯俯视、没有长阴影。  
当前 A2 难看，是因为它被当成“硬矩形战斗台 + 高墙”来画：结构图给的是空矩形，prompt 又要求低细节、低饱和、3/4、光柱，Rika 只能照做。**

下一步不是继续调后处理，而是**重做 A2 灰盒 + 把 prompt 从“战斗背景”改回“俯视地图”语法**。
