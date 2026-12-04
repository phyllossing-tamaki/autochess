# 无描边地图工作流（已选定）

> 状态：**2026-12-03 定稿，后续战斗地图按本文执行。**
> 当前运行时：`assets/sprites/maps/a2_12b/`（A2-12 + 青绿色相偏移，hues 7 PASS）。
> 上一版：`assets/sprites/maps/a2_12/`；07h、10p 为备选。
> 复刻配方：`docs/map_success_recipe.md`。
> 总对比：`docs/rika-test/a2_07f_h_i_preview.png`、`docs/rika-test/a2_07h_bright_dof_compare.png`

![07f / 07h bright / 07i](rika-test/a2_07f_h_i_preview.png)

---

## 1. 选型结论

| 版本 | 结论 |
|---|---|
| A2-06 | 有描边/软阴影，细节最多，但不符合目标风格 |
| 07f | 无描边、色块尺度自然，但中心空 |
| 07g | 中心马赛克色块过大，像迷彩，淘汰 |
| 07h bright | 07f 尺度 + 8–24px 小细节 + 提亮/提饱和；基准样本，现为备选 |
| 07i | 色彩最足，但边缘花丛偏多，只作色彩参考 |
| A2-08 | 墙贴棋盘外缘；画面封闭/矩形，已弃用 |
| A2-09c | 360 居中布局，门槛 PASS；外圈墙不对称，已弃用 |
| A2-10e | 不规则对称墙 + 细草石，门槛 PASS；偏花园感，已弃用 |
| A2-10j | 不对称塌墙/倒石/断柱，门槛 PASS；偏灰、墙砖暗缝，备选 |
| A2-10k | 10j 骨架 + 10e 色彩；hues 6/7，淘汰 |
| A2-10n | 大块石头体 + 两水池/大花簇；门槛 PASS，四面围合，淘汰 |
| A2-10p | 无墙框开放地景 + 10n 色彩；门槛 PASS，备选 |
| A2-12 | 外扩 40px 空地 + 破拱上移；开放构图，hues 6/12 FAIL，上一版 |
| **A2-12b** | **A2-12 + 青绿色相偏移（145–180° +30°）；hues 7 PASS，当前运行时** |
| A2-13 | 重跑（远角池塘/外圈灌木）；hues 7 但 top 47% FAIL，构图仍围合，不采用 |

目标不是“完全不要深色”，而是：

- **背景物体不画 1px 轮廓线**
- 深色只做**平面阴影块/裂缝**，不做边线
- 靠明度差、色相差、平涂色块分离物体
- 细节尺度控制在 **8–24px**，不要大块马赛克

---

## 2. 正式流程

### 2.1 灰盒

- 纯灰阶区域框，规则见 `docs/map_graybox_rule.md`。
- 参考灰盒：`docs/battle_map_1920_a2_02_pure_graybox.png`。
- 不画草/泥/石/水材质色、纹理、小物件、天空/地平线。
- 棋盘是平面区域；墙只做低矮断续块，不做围墙环。

### 2.2 Rika 生成

脚本：`tools/art/run_a2_07h_flat.py`（07h 配方）

- `--style Retro --bg Flat`
- 16 色锚点（A2-06 的 16 个色）
- prompt 关键：
  - `flat color-block style, hard-edged shapes`
  - `no outlines, no contour lines, no rim light`
  - `objects separated only by value and hue contrast`
  - `3-4 flat tones per material, no gradients`
  - `small scattered flat stone patches under 15 percent coverage`
  - `detail clusters 8-24 pixels`
  - `no large color patches, no camouflage pattern`
  - `no horizon, no sky, no distant landscape`
  - `no wall ring, no rectangular enclosure`
  - `no big props/trees/water inside the clearing`
  - `64 color palette`
- 主输出：`docs/rika-test/a2_07h_flat_0.png`（2752×1536）

### 2.3 后处理

```bash
# 1) 1px / 64 色 / 不加边缘压暗
python tools/art/finalize_map.py \
  docs/rika-test/a2_07h_flat_0.png \
  docs/rika-test/a2_07h_flat_1px64.png \
  --size 1920x1080 --block 1 --colors 64 --outline 0

# 2) 轻微提亮/提饱和（07h bright）
python tools/art/brighten_flat.py \
  docs/rika-test/a2_07h_flat_1px64.png \
  docs/rika-test/a2_07h_flat_1px64_bright.png \
  --sat 1.06 --val 1.07 --add 3

# 3) 去背景描边（Rika 经常无视 no outlines，必须后处理去黑轮廓）
python tools/art/deoutline.py \
  in_1px64_bright.png \
  out_1px64_bright_deoutline.png 30
```

> Rika 的 `no outlines` 不可靠；1px 深色轮廓必须用 `deoutline.py`（threshold 默认 30）去除，再去过门槛。

注意：`--outline 0` 只是不额外压暗边缘，**不会删除 Rika 已经画进去的描边**；无描边主要靠 prompt。

### 2.4 景深

预览：

```bash
python tools/art/make_preview_1920.py \
  --src docs/rika-test/a2_07h_flat_1px64_bright.png \
  --out docs/rika-test/a2_07h_bright_dof_smooth.png \
  --label "07h bright DOF smooth" \
  --dof 6 --dof-sharp-top 0.16 --dof-sharp-bottom 0.80 --dof-feather 0.14
```

参数：

- 平滑档：`r=6`，清晰带 `16%–80%`，过渡 `14%`
- 轻档 `r=3` 太弱；强档 `r=9` 会糊掉顶部破拱
- 只模糊上下背景；棋盘、单位、网格保持清晰

运行时（已接入，2026-12-03）：

1. 预烘焙 `sharp` / `blur` 两张背景：
   - `assets/sprites/maps/a2_12b/bg_sharp.png`
   - `assets/sprites/maps/a2_12b/bg_blur.png`
   - 上一版：`assets/sprites/maps/a2_12/`
2. `assets/shaders/dof_background.gdshader` 按 `UV.y` 混合；
3. `battle.tscn` 的 `Background` 使用 `bg_sharp` + ShaderMaterial，`blur_tex = bg_blur`；
4. UI、棋盘、单位在 DOF 之后叠加，保持 1px 锐利。

引擎实测（`docs/rika-test/engine_dof_shade_compare.png`）：

- 顶部边缘梯度：`3.26 → 2.68`（DOF 生效）
- 中心边缘梯度：`3.61 → 3.61`（中心保持清晰）
- 仅 DOF 不改背景平均亮度，只改局部锐度

### 2.5 运行时棋盘（暂不压暗）

- **2026-12-03 决定：先只启用 DOF，不接入 BoardShade。**
- `BoardShade` 参数保留为备选：`448,242 1024×512`，`Color(10,14,18,34/255)`，`z=-9`；曾实测棋盘区亮度 `166 → 146`（约 -12%）。
- 当前 `battle.tscn` 不包含 `BoardShade`，只有背景 sharp/blur + DOF shader。
- 棋盘视觉直接使用背景；`BoardView` 只画 hover/选中/不可放置描边，不画 tile 图片。
- **背景不要烘焙围墙/石墙边框**；墙、遗迹、树用独立 sprite，按 BoardView 边界摆放，避免被误读成棋盘边界。
- 单位/道具保留自身轮廓；**只要求背景无描边**，单位需要和背景分离。
- 大植物/道具独立 sprite + y-sort，不烘进背景。
- 当前 `Board` 深色占位节点已删除；棋盘视觉完全由背景 + `BoardView` 承担。

### 2.6 去描边的能力边界（2026-12-04）

- 旧 `deoutline.py` 只删“孤立暗点”：连续 1px 直线只有 2 个垂直邻居更亮，去不掉。
- 新版按**对向邻居成对更亮**删 1px 线：`python tools/art/deoutline_lines.py in.png out.png 24 --passes 2`（实验脚本，不替换正式 `deoutline.py`）。
- 实测（`docs/rika-test/shallow_outline_clean_test.png`）：
  - 1px 线状暗边会减少；
  - **2–3px 的烘焙轮廓**（售票亭/矿架/菌柄/拱石）仍保留；继续加强阈值/半径会吃掉窗洞、阴影和菌盖细节。
- 结论：**背景描边要从源头解决**——少烘焙道具、把道具拆独立 sprite；后处理只做 1px 修补。
- 单位/道具允许保留自身轮廓；背景物件才要求无描边。

### 2.7 强无描边 prompt（2026-12-04 实测）

A2-14b 用 07h 式写法，把 2–3px 轮廓压到 **1px 左右**（`docs/rika-test/a2_14_outline_compare.png`）：

- **去掉近黑锚点** `#181826`，避免 Rika 拿它画轮廓；阴影用深青/深绿代替。
- 重复否定：`absolutely no outlines / no dark outlines / no brown outlines / no contour lines / no 1px or 2px border`。
- 定义边缘：`each object edge is a hard color boundary only, never a drawn line`。
- 点名道具：`booth, railings, arch and crates are flat color silhouettes with no dark outline`。
- 把 `stone walls use 3-4 tones...` 改成 `mossy stone uses...`，减少“墙线”暗示。
- 结果：1px 级别，接近 07h；仍不是绝对零描边。再叠 `deoutline_lines.py` 会伤结构，不推荐。
- **色彩保留**：强无描边会顺带压色（A2-16b2 掉到 hues 5）。补紫/品红/青菌簇、放大青水池、分两次提亮后，
  A2-16b3 回到 sat .380 / val .564 / hues 7；不要同时写 `muted` 和 `no contour`。
- 样例：`docs/rika-test/a2_14_checkpoint_b2_final.png`（sat .400 / val .555 / hues 7 / top 32%）。

---

## 3. 验收

### 3.1 硬门槛（必须过）

对 **1920×1080 最终 bright 版**（不是 raw）执行：

```bash
python tools/art/check_map_quality.py docs/rika-test/<candidate>_1px64_bright.png
```

| 指标 | 门槛 | 07h bright | 08 bright |
|---|---:|---:|---:|
| val（平均明度） | **>= 0.52** | 0.568 ✅ | 0.482 ❌ |
| 色相族 | **>= 7/12** | 7 ✅ | 6 ❌ |
| 主色相占比 | **<= 40%** | 30% ✅ | 54% ❌ |
| 采样色数 | **>= 17,000** | 18,832 ✅ | 16,647 ❌ |

不过门槛的图不进入候选；不要只看“墙对位”或单张观感。

### 3.2 视觉检查

- [ ] 背景石块/墙/树没有 1px 深色轮廓线。
- [ ] 深色只作为平面阴影块/裂缝，不形成边线。
- [ ] 3–4 阶平涂，无渐变/软阴影/AA。
- [ ] 细节簇 8–24px；没有大块迷彩/马赛克。
- [ ] 棋盘内无大石台/树冠/水池/立柱。
- [ ] 色相约 7 族，主色相 ~30%，sat ~0.41，val ~0.57。
- [ ] 平滑景深后，棋盘/单位仍清晰。
- [ ] 角色/道具放上去不抢戏，中心可读。

---

## 4. 当前文件

- 主候选：`docs/rika-test/a2_07h_flat_1px64_bright.png`
- 景深预览：`docs/rika-test/a2_07h_bright_dof_smooth.png`
- 景深对比：`docs/rika-test/a2_07h_bright_dof_compare.png`
- 07f/07h/07i 对比：`docs/rika-test/a2_07f_h_i_preview.png`
- 生成脚本：`tools/art/run_a2_07h_flat.py`
- 提亮脚本：`tools/art/brighten_flat.py`
- 去描边脚本：`tools/art/deoutline.py`
- 美术门槛：`tools/art/check_map_quality.py`
- 灰盒：`docs/battle_map_1920_a2_02_pure_graybox.png`
- 灰盒规则：`docs/map_graybox_rule.md`

---

## 5. 未完成

- 最终地图定稿后晋升到 `assets/sprites/maps/`。
- 独立 props（断墙/树/齿轮/木箱）按新风格重做并合成。
- 用真实棋盘 TileSet 替换深色占位 Board；棋盘压暗暂缓，后续按实机再评估。
- 运行时 UI CanvasLayer 与背景 DOF 的最终层级检查。
