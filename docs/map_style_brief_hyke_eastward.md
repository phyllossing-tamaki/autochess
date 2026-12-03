# 地图风格 brief：HYKE 北境极光 × 风来之国

> 用途：战斗地图重做的风格基准，先定方向，再出灰盒，再跑 Rika。
> 参考板：`docs/reference/map_style_board_hyke_eastward.png`

![风格参考板](reference/map_style_board_hyke_eastward.png)

---

## 1. 两款参考的共同点

- **高信息密度**：场景不是“空地 + 几个道具”，而是植被、遗迹、路径、小物件层层堆叠。
- **电影化光照**：强方向光、冷暖对比、局部光柱/火光/水体反光。
- **低饱和环境 + 鲜艳点缀**：环境整体偏灰/偏暖，红、橙、青蓝只做局部强调。
- **手工像素感**：色阶少而准，轮廓清楚，不靠厚黑边。
- **强空间感**：树冠、墙体、坡道、水岸形成前后层次，不是平铺。

## 2. 两款参考的差异

| 维度 | HYKE 北境极光 | 风来之国 |
|---|---|---|
| 色彩 | 更鲜艳、更干净，秋色/红黄对比强 | 环境更低饱和，靠光照和局部高饱和点缀 |
| 构图 | 战斗/探索场景更“可读”，中心相对空 | 信息密度极高，场景细节几乎铺满 |
| 光照 | 明亮、清透，魔法/技能高光明显 | 3D 光照、SSAO、光柱、雾层、CRT/LUT |
| 视角 | 俯视/轻 3/4 | 22.6° 俯视平行透视，强调高低差 |
| 题材 | 后启示录 + 露营 + 魔法 | 90 年代 16-bit + 日式动画 + 废土城镇 |

**我们要借的是：**
- HYKE 的**秋色/红黄点缀、开阔空地、干净可读**；
- 风来之国的**光柱/冷暖对比、边缘高密度、生活痕迹**。

**不借：**
- HYKE 的 UI/角色立绘；
- 风来之国的城市题材、过暗地城、复杂高低差（会干扰 8×4 棋盘）。

---

## 3. 目标风格（战斗地图）

一句话：

> **低饱和的秋色林间空地：中心是可战斗的泥土/短草平地，边缘是红黄秋树、苔藓、碎石、断墙和公司痕迹；左上暖阳，冷青阴影，局部光柱。**

### 3.1 构图

| 区域 | 内容 |
|---|---|
| 棋盘中心 1024×512 | 泥土/短草，低细节；小石块、裂缝、苔藓；**无树/墙/大道具** |
| 棋盘外 1–2 格 | 低矮草簇、小石块、泥路边缘、少量苔藓 |
| 棋盘外 2–4 格 | 树丛、灌木、断墙、遗迹、木栅栏、公司布幡/封条 |
| 屏幕边缘/UI 后 | 高密度树冠、远景遗迹、光柱、雾 |

- 路径从屏幕边缘进入，但**不要横穿棋盘中心**。
- 中心明度接近，边缘对比更高；形成“舞台”而不是“平台”。
- 树/墙只出现在棋盘外，允许轻微 3/4 高度，但棋盘仍是平地。

### 3.2 色板（48–64 色，4–6 阶）

| 用途 | Hex |
|---|---|
| 深阴影 | `#1E2A28` |
| 冷青阴影 | `#2F4A48` / `#3E5A56` |
| 橄榄草基色 | `#6F7F4A` |
| 草亮部 | `#8A9A5A` / `#A8A35E` |
| 暖泥地 | `#8A6A4A` / `#A8815A` |
| 泥地亮部 | `#C09A6A` |
| 秋叶红 | `#B84A32` / `#D86A3A` |
| 秋叶黄 | `#D9A441` / `#E0B45A` |
| 石头 | `#6E7268` / `#8E9286` / `#B0B0A0` |
| 青蓝水/魔法 | `#4C8A8A` / `#5FC6C9`（少） |
| 珊瑚/危险 | `#E05A8A`（极少） |
| 暖阳 | `#FFD08A` |

规则：
- 环境整体降饱和 10–15%，红色/橙色只占画面 5–10%。
- 阴影偏青绿，不用纯黑。
- 高光只用暖黄/青蓝，不大面积铺。

> 完整母板（64 色）见 `assets/palette.gpl`；A2 主要取 **浅层 + 中层子集**，深层紫红只做公司封条/危险/稀有强调。详见 `docs/palette_layers.md`。

### 3.3 光照

- 主光：**左上暖阳**，低角度，长阴影。
- 辅光：青蓝环境光/水面反光。
- 边缘：树冠间做 2–3 条**光柱/斑驳光点**，不压棋盘。
- 中心：低对比、柔和；不要强投影。
- 可在引擎加 DOF（上下背景模糊），但地图本身先做对。

### 3.4 像素与细节

- 1px @1920；48–64 色；4–6 阶材质。
- 高对比细节只在**边缘**；中心只留 1–2px 低对比纹理。
- 禁止 3–4px 粗黑边/软色带；用 1px 局部深色边 + 色块对比。
- 大面积平面色块可以 >1px；不要为了“1px”把每块颜色都切碎。
- 草地/泥地交界用不规则斑块，禁止直线/网格。

---

## 4. 三个候选方向

### A1 · 秋色林间空地（推荐）

- 中心：橄榄绿短草 + 暖泥地
- 边缘：红/黄秋树、灌木、苔藓石、木栅栏、小段断墙
- 点缀：公司布幡/封条、少量青蓝魔法
- 光：左上暖阳 + 树冠光柱
- 最接近 HYKE 1/3 + Eastward 光柱，风险最低

### A2 · 苔藓遗迹入口

- 中心：泥土 + 碎石 + 旧石板
- 边缘：断墙/拱门/青铜机械/藤蔓/公司封条
- 光：暖阳 + 局部青蓝魔法
- 世界观更强，但遗迹容易侵入棋盘，需要严格留中心空地

### A3 · 黄昏旷野

- 中心：橄榄色干草 + 泥地
- 边缘：稀疏秋树、岩石、远景断墙
- 光：黄昏暖橙 + 冷青阴影
- 更开阔、更“旅途”，但信息密度低于 A1

---

## 5. Rika prompt 约束（方向 A1）

```text
high-detail pixel art battle background, top-down 3/4 view (about 22.6 degrees),
full-bleed 16:9, flat central clearing, low-detail center,
olive green short grass and warm dirt clearing, small stones, cracks, moss,
dense autumn forest edge with red and golden trees, bushes, mossy rocks,
broken low walls and wooden fences at the far edges, small company banners and paper seals,
warm top-left sunlight, cool teal shadows, light shafts through the canopy,
low-saturation environment with vivid red/orange accents, 48-64 color palette,
4-6 tone ramps per material, 1px pixel detail, crisp edges,
no thick black outlines, no 3px-4px dark bands,
no props inside the central clearing, no platform, no rim, no grid lines,
no text, no UI, no characters
```

负面：
- `no thick black outline / no soft halo / no uniform mud field / no empty flat lawn / no giant props / no catalog props / no magenta / no UI`.

---

## 6. 下一步

1. 已选 **A2 苔藓遗迹入口**；构图候选：`battle_map_1920_a2_candidates.png`；
2. A2-01 已出色彩灰盒：`battle_map_1920_a2_01_color_graybox.png`（新 64 色母板，无秋色红橙）；
3. Rika 首测失败：侧墙投出巨大硬阴影、中心是硬矩形泥地；旧/新后处理都无法修构图（`docs/rika-test/a2_rika_try1_compare.png`）；
4. 已对比早期成功的 `topdown_map_0`：结构图/任务/prompt 差异见 `docs/map_prompt_diff_topdown_vs_a2.md`；
5. A2-02 pure 已完成首测：**纯灰阶区域框** + 纯俯视 prompt，Rika 不再照抄灰盒颜色；门/矮墙/水池/树成立（`docs/rika-test/a2_graybox_compare.png`）；
6. 后续灰盒统一按 `docs/map_graybox_rule.md`：只画灰阶区域，不画材质色/纹理/小物件；
7. A2-06 成功（16 色锚点 + 多色相 prompt）：拱门/断墙/花/水池/齿轮完整，作为**有描边美术参考**（`docs/rika-test/a2_05_vs_06.png`）；
8. **2026-12-03 决策：采用无描边/平涂方案**，主候选 07h bright + 平滑景深；正式规格 `docs/no_outline_workflow.md`；
9. 运行时 DOF 已接入；棋盘压暗暂缓（先只做 DOF）；下一步最终定稿，再按新风格重做独立 props。

---

*2026-12-02 建立。参考图仅内部使用，不进入游戏资产。*
