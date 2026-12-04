# 07h / A2-12 成功复刻配方

> 目的：把两次“可用背景”的成功原因拆成可复制的灰盒、prompt、后处理和筛选步骤。
> 适用：1920×1080 / 8×4 / 128 格 / 1px 战斗背景。
> 关联：`docs/no_outline_workflow.md`、`docs/map_generation_workflow.md` §9–§12。

---

## 0. 一句话结论

- **07h 成功在“开放草地遗迹 + 远角水/边缘花”**：中心是草地/压实土，石头只在顶部破墙，青色族由远角水池自然补足。
- **A2-12 成功在“外扩 40px 空地 + 奶油泥地中心 + 2–16px 密集细节”**：构图和亮度最好；因为禁水只有 6 族，最后用青绿 hue shift 补到 7 族（A2-12b）。
- 两版共同点：**灰盒定构图、prompt 定材质与尺度、后处理只做规格修正**。

---

## 1. 两版对照

| 项 | 07h | A2-12 / A2-12b |
|---|---|---|
| 灰盒 | `battle_map_1920_a2_02_pure_graybox.png`（旧 328 布局） | `battle_map_1920_a2_12_pure_graybox.png`（448 布局，空地外扩 40px） |
| 中心 | 短草 + 压实土，低对比 | 暖奶油泥地 + 短草斑，低对比 |
| 石头位置 | 只在顶部低破墙 + 破拱 | 破拱顶部、左右/底部散落残块 |
| 水 | 远角小水池（青色族来源） | 禁止任何水 |
| 花 | 只在外缘 | 珊瑚/白花/金黄，主要在外缘 |
| 细节 | 8–24px 簇、少量碎石/苔藓 | 2–4px 碎石、1px 裂缝、4–16px 苔藓/草簇 |
| 后处理 | finalize 1px/64 → 提亮 1.06/1.07/+3 | finalize 1px/64 → 提亮 1.04/1.06/+1 → deoutline 30 →（b）hue shift 145–180° +30° |
| 指标 | sat .410 / val .568 / hues 7 / top 30% / colors 18,832 | a2_12：.405 / .649 / 6 / 40% / 30,941；a2_12b：.403 / .649 / 7 / 40% / 33,996 |
| 强项 | 天然 7 族、草地中心自然、开放 | 更亮、细节更密、空地更大、适合 448 布局 |
| 弱项 | 偏暗、旧布局、细节密度低 | 禁水导致 6 族、top 40% 贴线 |

---

## 2. 共同成功因素

### 2.1 灰盒先定构图，不靠 prompt 硬拽

- 灰盒只用**纯灰阶区域框**：空地、墙/拱、树冠；不画材质色、纹理、小物件。
- 棋盘空地要**比真实棋盘大一圈**（A2-12 用 +40px：`408..1512 / 202..794`），墙/柱才不会压棋盘边。
- 破拱和顶部墙整体上移，给棋盘上沿留净空。
- **想要开放感，灰盒里不要放左右/底部长墙带**；只留顶部破拱 + 散落小块。A2-12b 的 b1 生成版就是把灰盒两侧墙带连成了四面围合。
- 树冠只放四角/边缘，别伸进空地。

### 2.2 Prompt 按“五段式”写

顺序固定，便于逐段检查和复用：

1. **风格不变量**：flat color-block、hard edges、no outlines、3–4 tones、no gradients、top-down、no horizon/sky。
2. **材质与色板**：草/泥/石/树/花/水 + 16 色锚点。
3. **构图**：中心是什么、石头/水/花/树只能在哪、不能围成什么。
4. **细节尺度**：8–24px 簇、2–4px 碎石、1px 裂缝、4–16px 苔藓；禁止 32px 大平块、per-pixel noise。
5. **硬负面**：no wall frame / no rectangular enclosure / no central ruin / no tree inside / no platform / no text/UI / no neon / no pure black。

### 2.2.1 强无描边（07h 式，2026-12-04 实测）

普通 `no outlines` 只能把轮廓压到 2–3px；要接近 07h 的 1px 级别，再加：

- **去掉近黑锚点** `#181826`，阴影改深青/深绿。
- 重复 `absolutely no outlines / no dark outlines / no brown outlines / no contour lines / no 1px or 2px border`。
- 定义边缘：`each object edge is a hard color boundary only, never a drawn line`。
- 点名道具：`booth, railings, arch and crates are flat color silhouettes with no dark outline`。
- 把 `stone walls use...` 改成 `mossy stone uses...`，减少“墙线”暗示。
- 实测 A2-14b：2–3px → 1px，sat .400 / val .555 / hues 7 / top 32%；再叠线状后处理会伤结构。
- **色彩保留**：强无描边会顺带压色（A2-16b2 掉到 hues 5）。补紫/品红/青菌簇、放大青水池、分两次提亮后，
  A2-16b3 回到 sat .380 / val .564 / hues 7；不要同时写 `muted` 和 `no contour`。

### 2.3 颜色族是“布置”出来的，不是抽出来的

- 16 个锚点覆盖：深绿、草绿、橄榄、奶油、沙、棕、蓝、珊瑚、金、白。
- 色相族靠**边缘点缀**补：
  - 青色：远角水池（07h 的 bin6 直接到 14%）。
  - 红/金/白：外缘花丛。
  - 深绿：四角树冠。
  - 米色/棕：石头与泥地。
- **禁水就会丢青色族**：A2-12 的 bin6 只有 1.5%，差 0.5% 到 2% 门槛。
  - 方案 A：允许远角两个小水池（但 Rika 可能画进空地或触发 moderation）。
  - 方案 B：青苔/蓝紫野花——Rika 经常画成绿色，不稳。
  - 方案 C（当前）：`hue_shift_band.py` 把 145–180° 的青绿阴影 +30° 推向青，最稳。

### 2.4 细节尺度决定“像不像遗迹”

- 中心：**低对比**，2–4px 碎石、1px 裂缝、4–16px 苔藓/草簇；不要 32px 大平块。
- 边缘：高对比遗迹/花/树，形成层次，但不围死。
- 禁止 per-pixel noise、均匀砖缝、重复锯齿边。
- 07h 用 8–24px 簇；A2-12 把中心细节压到 2–16px，所以大泥地不空。

### 2.5 后处理只做三件事

1. `finalize_map.py --size 1920x1080 --block 1 --colors 64 --outline 0`：定 1px/64 色、关边缘压暗。
2. `brighten_flat.py`：
   - 07h：`--sat 1.06 --val 1.07 --add 3`（原图偏暗）；
   - A2-12：`--sat 1.04 --val 1.06 --add 1`（已经比较亮）。
3. `deoutline.py 30`：去掉 Rika 偶尔残留的 1px 深色轮廓；会少量扩色（64→85/368）。

> 色相族不足时再加第 4 步：`hue_shift_band.py`，不要靠重生成赌颜色。

### 2.6 筛选纪律

- 至少生成 3 张再看；**先看构图，再看颜色**。
- 围合/花园感即使过门槛也不采用（10n 就是这样被淘汰的）。
- 构图问题不要用后处理修；重生成或改灰盒。
- 颜色问题优先用定向补色，不要疯狂堆 prompt。

---

## 3. 可直接复刻的 prompt 模板

把 `{}` 替换成目标中心/点缀；其余保持。

```text
pixel art top-down battle map, flat color-block style, hard-edged shapes,
no outlines, no black outlines, no contour lines, no border lines, no rim light,
objects separated only by value and hue contrast,
dark shapes only as flat shadow blocks, not contour lines,
3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion,
hard-edged shadow blocks, flat light patches, sunlit, medium brightness,
one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky,
rich varied natural palette, emerald and olive grass with teal-green shadows,
warm beige stone ruins, {warm cream dirt | sandy cream dirt},
coral-red and white wildflower clusters around rubble, small golden dandelion patches in cracks,
dark green tree canopies, not black,
ancient ruined clearing, mostly open, asymmetric decay, isolated fallen stone blocks,
broken column stumps, rubble piles, moss-covered debris,
central clearing is mostly {short grass and packed dirt | warm cream dirt with short grass patches},
small scattered low-contrast flat stone patches under 15 percent coverage,
irregular 8-24 pixel lobed transition between dirt and grass, same palette on both sides,
no dark edge, no color band, no outline between dirt and grass,
dense low-contrast detail inside the clearing: 2-4 pixel pebbles, 1px cracks,
4-16 pixel moss patches and grass tufts, scattered small stones, subtle path wear,
break up large flat color fields, detail clusters 4-16 pixels, no large 32px flat blocks,
all walls, columns, rubble piles, flower beds and trees are OUTSIDE the central clearing,
cream stone only in one ruined arch at the top edge and a few low broken wall fragments at the far top edge,
no continuous wall, no wall frame around the clearing, no walls on the left right or bottom sides,
no rectangular enclosure, no castle, no fortress, no hedge, no garden wall,
walls sit directly on grass, no dark moat, no shadow band, no dark green band around the clearing,
{muted teal water only in the far corners outside the clearing | no water, no pond, no river, no pool anywhere in the frame},
flower patches only near the outer edges, not inside the clearing,
limited 64 color palette, high contrast between adjacent materials,
native pixel art, crisp hard edges, 1px pixel detail,
no anti-aliasing, no blur, no smooth transitions,
no central ruin, no well, no altar, no pillars, no large ruin block,
no stone structure, no broken wall inside the clearing,
no tree inside the clearing, no tree canopy over the clearing, no props inside the clearing,
no water pools inside the clearing, no platform, no dais, no rim, no border,
no retaining wall, no cliff, no grid lines,
no text, no UI, no characters, no neon green, no pure black
```

### 3.1 想更“草地”（07h 味）

- 中心：`short grass and packed dirt`
- 石头：`cream stone only in low broken walls at the far top edge and a ruined arch at the top edge`
- 水：`muted teal water only in far corners outside the clearing`
- 花：`flower patches only near the outer edges`

### 3.2 想更“泥地/亮”（A2-12 味）

- 中心：`warm cream dirt with short grass patches`
- 细节：`dense low-contrast detail inside the clearing: 2-4 pixel pebbles, 1px cracks, 4-16 pixel moss...`
- 水：`no water, no pond, no river, no pool anywhere in the frame`
- 补色：生成后 `hue_shift_band.py --hue-lo 145 --hue-hi 180 --shift 30`

---

## 4. 失败模式与修法

| 现象 | 常见原因 | 修法 |
|---|---|---|
| 四面围合 / 庭院 | prompt 用了 courtyard；灰盒有左右/底部长墙带；缺 “no continuous wall” | 改 “open clearing”；删侧墙带；加 no castle/fortress/continuous wall |
| 花园感 / 太规整 | 对称墙、花太多在中心、边缘太整齐 | 不对称残块；花只在外缘；墙断口更大 |
| 中心空 / 大平泥 | 缺 2–16px 细节；`no empty center` 不够 | 加 pebbles/cracks/moss/grass tufts；`no large 32px flat blocks` |
| 迷彩 / 碎点 | 色块过大或 per-pixel noise | 8–24px 簇；no per-pixel noise；no camouflage |
| 过暗 / 过灰 | 冷灰蓝石太多、阴影太重 | sunlit、val 目标 .60–.65；提亮；减少冷灰石 |
| 只有 6 族 | 禁水/缺蓝青点缀；top 绿过高 | 远角水池；或青绿 hue shift；或增加边缘蓝紫花 |
| 1px 线状暗边 | Rika 忽略 no outlines | `deoutline.py 30`；更强实验见 `deoutline_lines.py` |
| 2–3px 烘焙轮廓 | 售票亭/矿架/菌柄等道具被烘进背景，Retro 风格自带粗轮廓 | 后处理无法干净去除；改独立 sprite 或手修（见 `no_outline_workflow §2.6`） |
| 墙压棋盘 | 灰盒空地没外扩；拱/墙太低 | 空地 +40px；拱/顶墙上移 |

---

## 5. 复刻 checklist

**生成前**

- [ ] 灰盒纯灰阶，无材质色/纹理/小物件。
- [ ] 空地 = 棋盘 + 40px；拱/顶墙在棋盘上沿之外。
- [ ] 想开放：灰盒不放左右/底部长墙带。
- [ ] 16 色锚点齐全；确定青色族来源（水/青苔/蓝花）。
- [ ] 预算至少 3 张候选。

**生成后**

- [ ] `check_map_quality.py` 过门槛（val≥.52 / hues≥7 / top≤40% / colors≥17k）。
- [ ] 构图复查：中心开放、可读、不被墙围死。
- [ ] 1:1 裁切看：无 1px 线状暗边、无 per-pixel noise、细节 2–16px；2–3px 道具轮廓需源头解决。
- [ ] 360 预览 + DOF 看层次。
- [ ] 通过后再 `make_dof_layers.py` 出 sharp/blur。

---

## 6. 命令速查

```bash
# 生成（以 A2-12 为例）
python tools/art/make_a2_12_graybox.py
python tools/art/run_a2_12.py

# 规格化
python tools/art/finalize_map.py docs/_local/a2_12_0.png docs/_local/a2_12_1px64.png \
  --size 1920x1080 --block 1 --colors 64 --outline 0
python tools/art/brighten_flat.py docs/_local/a2_12_1px64.png docs/_local/a2_12_1px64_bright.png \
  --sat 1.04 --val 1.06 --add 1
python tools/art/deoutline.py docs/_local/a2_12_1px64_bright.png \
  docs/_local/a2_12_1px64_bright_deoutline.png 30

# 补色相族
python tools/art/hue_shift_band.py docs/_local/a2_12_1px64_bright_deoutline.png \
  docs/_local/a2_12b_hue30.png --hue-lo 145 --hue-hi 180 --shift 30

# 验收 + 预览 + DOF 资源
python tools/art/check_map_quality.py docs/_local/a2_12b_hue30.png
python tools/art/make_preview_1920.py --src docs/_local/a2_12b_hue30.png \
  --out docs/rika-test/a2_12b_preview_360.png \
  --dof 6 --dof-sharp-top 0.16 --dof-sharp-bottom 0.80 --dof-feather 0.14 --layout 360
python tools/art/make_dof_layers.py docs/_local/a2_12b_hue30.png assets/sprites/maps/a2_12b --radius 6
```

---

## 7. 浅层地形变体（2026-12-04）

同一套 448 布局 + 40px 空地，只换中心材质和边缘地标。三张均用原版；b2/b3 强无描边仅作实验。

| 地形 | 中心 | 边缘地标 | 关键修正 | 指标 |
|---|---|---|---|---|
| A2-14 关卡前庭 | 苔石广场 + 压实土 | 破拱、售票亭、检票栏杆、绿幡、货箱 | 选定原版；b2 实验 | .372 / .595 / 7 / 35% / 32,695 |
| A2-15 采石场 | 浅砾石 + 米色土 + 苔藓 | 矿架、铁轨、矿车、吊臂、岩壁 | 选定原版；b2 实验 | .339 / .605 / 7 / 21% / 36,895 |
| A2-16 菌菇湿地 | 深色土 + 苔藓 + 根须 | 巨根、菌簇、湿石、远角水池 | 选定原版；b3 实验 | .390 / .563 / 7 / 35% / 40,835 |

实验版（未选定）：

- A2-15b2 采石场：07h 式强无描边，.364 / .619 / 7 / 29% / 38,377。
- A2-16b3 菌菇：07h 式 + 紫/青菌簇，.380 / .564 / 7 / 30% / 43,365。

经验：

- 采石场写 `ochre dirt` 会得到 60% 橙色土；改 `pale gravel / beige dirt` 才稳。
- 菌菇湿地/洞穴容易过暗；`V×1.4` 提亮比重新生成便宜，且提亮后紫色菌簇会补足第 7 族。
- 强无描边会顺带压色：菌菇 b2 掉到 hues 5；b3 补紫/品红/青菌簇、放大水池、分两次提亮才回到 7 族。
- 三张的青色族都来自远角水池；没有水就把青苔/菌簇放到边缘。
- 三联图：`docs/rika-test/shallow_terrains_v3.png`（当前）；v1/v2 为历史。

---

## 8. 一句话复刻口诀

> **灰盒定开放，prompt 定材质/尺度，边缘补色相，后处理只修规格；构图不对就重生成，颜色不够就定向补。**

---

*2026-12-04 建立。*
