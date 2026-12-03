# AI 像素管线调研：pixel-pipeline 与 aseprite-ai-artist

> 建立：2026-12-02　状态：**阶段 1 + 阶段 2（props）已落地；地图链路未接**
> 已新增 `tools/pixart/pixelize_pro.py`、`tools/art/extract_props_1px.py`，旧 `pixelate.py`/GUI 保持可用。
> 后续执行者：按「第 5 节 落地计划」继续，每阶段做完更新本文件的「进度」表。

---

## 1. 背景与目标

项目现状（与本主题相关的部分）：

| 环节 | 现有实现 | 问题 |
|---|---|---|
| 出图 | `tools/rika/rika_client.py`，源图 2752×1536 | 输出是“像像素画的平滑图”，不是真像素网格 |
| 缩放 | Rika 2752×1536 → 1920×1080 是 **1.43:1** | 非整数缩放，边缘 2–4px，网格被破坏 |
| 像素化 | `tools/pixart/pixelate.py`（Pillow） | 固定 `--block`、先量化后降采样、无 alpha、无网格检测 |
| 拆 props | `tools/art/extract_props.py` | 尺寸/锚点仍需人工把关 |
| 拼装 | Godot `TileMapLayer`（128 格 / 1920×1080） | 无 autotile 合同、无接缝 QA |
| 动画 | `tools/rika/sprite_frames_builder.gd` | 逐像素修正只能手画 |

目标：在不换硬件（GTX 1650 4GB）的前提下，先把 **“生成之后把图压回真网格”** 这件事做好，再考虑角色精修。

---

## 2. 参考一：bunnyUFO-lab 的 pixel-pipeline

- 仓库：`https://github.com/bunnyUFO-lab/pixel-studio-comfyui-workflows`
- 文档：`docs/pixel-pipeline.md`（本文主要来源）
- 代码：`custom_nodes/comfyui_workflows_utils/pixel.py`（纯 NumPy，可脱离 ComfyUI）
- 工作流：`workflows/pixel-art/*.json`（`image-to-pixel`、`prompt-to-pixel`、`prompt-to-tile`、`sprite-edit`、`image-to-directions` 等）
- 许可：README 写 MIT，仓库被 GitHub 识别为 **NOASSERTION** → **用前必须看 LICENSE 原文；本计划按文档重写，不复制其代码**

### 2.1 核心论点

扩散模型不画像素网格，只画“看起来像像素画”的平滑图。所以工作在两端：出图前准备输入，出图后把结果压回真实网格与调色板；中间模型可替换。

### 2.2 A. 图 → 精灵（后处理 8 步）

出图前 3 条：
1. 只要**单个主体 + 纯色平背景**（提示词结尾加 “Isolated on a plain flat pure white background.”）
2. 一图一视角（side view / front three-quarter），全身入画
3. 让模型在 1024 出图，**不要让它画 64px**；缩小由后处理做

后处理：
1. **扣背景**：从边缘 flood fill，颜色接近边框色即背景
2. **Defringe**：边缘像素是主体/背景混合色 → 替换为最近的内实色，避免混色进入调色板
3. **找网格**：测量强色阶的间距得到 pitch；无网格则按主体高度/目标尺寸反推
4. **建调色板**：Lab 空间、只在平坦区算误差、用最少颜色；再单独救“发光眼睛”这类小面积重点
5. **每格取主色，不取平均**（平均会产生原图没有的颜色）
6. **硬 alpha**：格子覆盖 ≥50% 才不透明
7. **清理**：孤点、1px 缺口、手臂与身体之间夹的背景、画出来的地面阴影
8. **描边统一**：轮廓本来大部分是同一深色 → 全部统一成那个色

### 2.3 B. 精灵 → 动画（视频模型，9 步）

- 放大倍数用 **8×**（实测回溯正确率：4×=75%、6×=93%、8×=98.7%、10×=99.7%）
- 生成 39 帧取 13 帧，首尾相同便于循环；首帧当免费校准（它应该等于原精灵，其误差即该片段的噪声水平）
- 后处理：选帧 → 每块折叠成一个像素（背景判定看块内多数）→ 去混合边 → 吸附回原调色板 → 特效像素单独保留（整段最多 4 个新色）→ 小洞保留（<4px 不抠）→ part-following hold 消抖 → 脚底规则去特效块 → 最后清透明像素下的颜色

### 2.4 代码位置（原仓库）

| 功能 | 位置 |
|---|---|
| 图→精灵 | `pixelize_frames`、`class Pixelize` |
| 调色板 | `auto_palette`、`rescue_accents`、`reduce_palette` |
| 网格检测 | `find_grid`、`detect_scale` |
| 视频输入准备 | `class PrepareSpriteForVideo`、`pick_neutral_background`、`recover_native` |

### 2.5 可直接借鉴的硬指标

- 调色板色数、边缘混色像素数、1px 边缘占比（可作为验收门槛）
- “任何一步都不许平均颜色” → 取主色/取中心像素
- 先 `detect_scale` 再 `find_grid`：对**非整数缩放过的图**，查缩放因子比找网格更关键

---

## 3. 参考二：with-pebbly/aseprite-ai-artist

- 仓库：`https://github.com/with-pebbly/aseprite-ai-artist`（772★，MIT）
- npm：`@pebbly/aseprite-ai-artist`
- 前置：**Aseprite 1.3+**（需授权）+ Node 22.6+

### 3.1 它是什么

MCP server + Aseprite 扩展 + skills。Agent 在**已打开的 Aseprite 文档**里逐像素画，每步可 Ctrl+Z；改完会**看**结果再继续。不是“生成一张 PNG 丢给你”。

7 阶段：Connect（连不上就停，绝不偷偷改文件）→ Brief → Concept → Draw → Animate → Review（未参与的 critic 盲评）→ Export。

**文本网格（grid loop）**：agent 把一帧按字符打出来，一个字符 = 一个像素（0.6 起 = 一个调色板条目），一次调用画上去；修改时读回画布、只改错的字符。好处：轮廓整体可见、肢体长度跨帧一致、修改不溢出邻格。

### 3.2 Skills

`studio` / `brief` / `concept` / `new` / `palette` / `draw` / `shade` / `rig` / `animate` / **`tileset`（terrain 与 autotile）** / `review`

### 3.3 安装（OpenCode 2.x）

```bash
# 1. 装 Aseprite 扩展后重启 Aseprite
npx @pebbly/aseprite-ai-artist install-extension

# 2. 接入 OpenCode（会先备份配置，支持 --dry-run）
npx @pebbly/aseprite-ai-artist install opencode
opencode plugin add github:with-pebbly/aseprite-ai-artist#main::path:opencode

# 3. 重启 opencode 后体检
npx @pebbly/aseprite-ai-artist doctor
```

写入位置：`~/.config/opencode/opencode.json`（本机已存在 `godot-ai` MCP 条目，安装器会追加并备份）。

### 3.4 用法与成本

- 用法：`/aseprite:new 32×32, PICO-8`、`/aseprite:draw …`、`/aseprite:tileset grass-to-dirt, 128px`、`/aseprite:animate 8-frame walk cycle`
- 成本：**不吃 GPU，吃 LLM token**。一次读写整张画布：32×32≈1k 字符、64×64≈4k、128×128≈16k；改成“读回→改→再画”，复杂图可能几十轮
- 结论：**只在 32/64 画布做精修和模板**，批量出图仍走 Rika/pipeline
- 限制：作者自述 benchmark 3→4/10，能力早期；大画布不现实；产物仍需人工验收

---

## 4. 现状代码分析：`tools/pixart/pixelate.py`

实际逻辑：**先量化（自定义调色板或 MEDIANCUT）→ NEAREST 按整数 block 降采样 → 再放大回原尺寸**。

| 现状 | 缺失 | 后果 |
|---|---|---|
| `--block` 固定粒度 | `detect_scale` / `find_grid` | Rika 图是 1.43:1，固定 block 必然错位 |
| 无 alpha 处理 | 扣背景 + defringe + 硬 alpha | 2–4px 混色边直接进成品 |
| 先量化再降采样 | 每格取主色 | 产生原图没有的颜色，边缘发软 |
| 无清理 | 孤点/缺口/阴影移除 | 1px 噪点、地面阴影残留 |
| 文档写了 `--outline`，argparse **没有该参数** | 描边统一 | 传 `--outline` 会直接报错 |

其他相关文件：
- `tools/pixart/pixelate_gui.py`：调用 `pixelate.py`，新增能力时保持兼容
- `tools/art/finalize_map.py`：地图链路，最终也应改调新模块
- `docs/map_generation_workflow.md`：现有地图流程与实测结论（1px vs 2px、DOF、ground-only）

---

## 5. 落地计划

> 原则：**不改现有行为**——新功能放独立模块，旧 `pixelate.py` 与 GUI 保持可用。

### 进度（2026-12-02）

- [x] 阶段 1：`pixelize_pro.py probe` 已实现；现有 1px64 背景 pitch≈4.0，2752 道具总表 source/target=1.422。
- [x] 阶段 2（props）：`pixelize_pro.py prop` 已实现；输出 `assets/sprites/props/1px/`，1px props 半透明 alpha = 0。
- [~] 阶段 3：已加 `pixelize_pro map`（BOX + 项目色板 remap）做 A2-01/A2-06 对比试验；尚未接 `finalize_map.py`/GUI。A2-06 结论：旧 finalize 更稳；新管线用全局母板会把奶油沙地映射成粉色，补 `#EFD9A5` 后可修，详见 `docs/a2_06_postprocess_compare.md`。
- [x] 2026-12-03 决策：地图采用**无描边/平涂方案**，主候选 07h bright + 平滑景深；正式规格 `docs/no_outline_workflow.md`。
- [ ] 阶段 4：Aseprite 未接。

**A2-01 地图对比（2026-12-02）：**
- 原图：`docs/rika-test/a2_rika_try1_0.png`
- 旧：`a2_rika_try1_old_1px64.png`；新：`a2_rika_try1_new_1px.png` / `a2_rika_try1_new_a2pal.png`
- 结论：新后处理色板更统一，但全局色板偏饱和；A2 子色板更稳。两者都不能修“巨大硬阴影/硬矩形泥地”的构图问题。

**已发现：**
- `--sample median` 比 `dominant` 更适合 1px props 缩放，噪声更少；默认已改为 median。
- 全局母板（64 色）直接 remap 会把木/石映射到紫/绿；props 需要**材质子色板**（wood/metal/stone/tree），见 `assets/palette_prop_*.gpl`。
- 1px 外轮廓只应基于 alpha mask；内部结构不描边。
- 当前 1px props 仍是“可用的技术样本”，树冠/齿轮细节还需人工精修。

**v2 调参（2026-12-02）：**
- crate 目标高 56 → 输出 44×58；wood 色板去掉绿色，避免木箱长苔藓。
- gear 目标高 32 → 输出 33×34；metal 色板压到 8 色，减少齿轮碎高光。
- wall 目标高 64 → 输出 110×66；stone 色板保留少量 moss。
- tree 248×260；四件 semi_alpha 全部 = 0。

### 阶段 0：文档（本文件）
- [x] 调研记录

### 阶段 1：网格与缩放检测（最高优先）
- 新增 `tools/pixart/pixelize_pro.py`
- 实现 `detect_scale(img, known_source_size)`：对已知源尺寸（如 2752×1536）求缩放因子
- 实现 `find_grid(img)`：梯度峰值 → 自相关/FFT 求 pitch；失败则按主体高度/目标尺寸反推
- 产出：`python pixelize_pro.py probe in.png` 打印 scale/pitch/建议 block

### 阶段 2：调色板与像素化
- `cutout`（边缘 flood fill）→ `defringe` → `auto_palette`（Lab，限 N 色，`rescue_accents`）
- `per-cell dominant`（取主色，不平均）→ 硬 alpha → `tidy`（孤点/缺口/阴影）→ `outline_unify`
- CLI：`python pixelize_pro.py run in.png out.png --target-h 118 --colors 32 --outline auto --trim`

### 阶段 3：接入现有链路
- `finalize_map.py` 改调 `pixelize_pro`（保留旧路径作 fallback）
- `pixelate_gui.py` 增加“自动检测 / 主色 / 去混边”开关

### 阶段 4：aseprite-ai-artist（可独立进行）
- 先确认 Aseprite 授权与版本
- 按第 3.3 节安装 → `doctor` → 用 32×32 试一张
- 先只用于“精修单件 / 生成 128px tileset 模板”

### 验收标准（阶段 2 完成时）
- 同一张 Rika 图：新旧输出并排，新输出**无 2px 以上混色边**、色数可控、轮廓单色
- 3 张地图 + 3 个道具跑通，无人工手改
- 不新增 Python 依赖（保持 Pillow；需要 NumPy 时先确认）

---

## 6. 许可与风险

| 项 | 风险 | 处理 |
|---|---|---|
| `pixel-studio-comfyui-workflows` | README 称 MIT，GitHub 判 NOASSERTION | **只按文档重写，不复制代码** |
| `content_aware_tiles`（未采用） | 同样 NOASSERTION | 仅作原理参考 |
| aseprite-ai-artist | MIT，但依赖 Aseprite（商业软件） | 需自备授权 |
| 模型权重 | Qwen/Wan 为 Apache-2.0 可商用；MiniMax H3 有地区限制 | 本项目暂不涉及 |
| FrameRonin（现用） | 仓库**未写许可证** | 商用前需确认 |
| 硬件 | GTX 1650 4GB | 排除 ComfyUI 大模型路线；本计划全程 CPU |

---

## 7. 相关文档

- `docs/map_generation_workflow.md`：Rika 地图生成现状（灰盒 → 出图 → 像素化 → props）
- `docs/pixel_grid_analysis.md`：1px/2px 网格对比与“路线 D：1px 世界 + 独立 props”
- `docs/art_scale_guide.md`：单位/道具尺寸标准（角色内容高 112–120，Boss 180–220）
- `docs/art_style_guide.md`：美术风格与验收
