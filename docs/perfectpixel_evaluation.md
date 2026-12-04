# PerfectPixel 评估（theamusing/perfectPixel）

> 仓库：https://github.com/theamusing/perfectPixel
> 结论：**能清理 AI 像素画的网格畸变/噪声，但不能把 AI 的 4px 边缘变成 1px。**
> 实测图：`docs/rika-test/perfectpixel_compare.png`

---

## 1. 它做什么

1. FFT 估计整张图的像素网格大小；
2. Sobel 检测边缘，微调网格线；
3. 按网格用 `center / median / majority` 采样，输出对齐后的低分辨率像素图。

它假设**整张图是统一的正方形像素网格**。输出是“网格数”（例如 480×268），不是目标 1920。

## 2. 实测结果（ground-only 背景 2752×1536）

| 模式 | 输出 | 结论 |
|---|---|---|
| 自动检测 | 480×268（5.7px @2752 ≈ **4px @1920**） | AI 的固有网格约 4px，不是 1px |
| 强制 960×540 | 960×535（≈2px） | 输出干净，和我们的 2px 接近；可做 2px 管线 |
| 强制 1920×1080 | 回退到 2752×1536 原图 | 1px 不可用/有边界问题 |
| 小 sprite 自动检测 | 失败（返回 None） | 角色/道具要手动给 `grid_size` |

![PerfectPixel 对比](rika-test/perfectpixel_compare.png)

## 3. 能解决什么

- **网格畸变**：AI 像素画的像素宽窄不一、不是正方形，PerfectPixel 能对齐。
- **噪声/抗锯齿**：`median/majority` 采样比直接 BOX 更干净。
- **2px / 4px 世界**：如果决定走 2px/4px，它是比 `finalize_map` 更“像素对齐”的采样器。
- **单角色/单道具清理**：手动给 `grid_size`（例如 64×64）可以把 128 源图收成干净的 2px 资产。

## 4. 不能解决什么

- **不能把 4px 边缘变 1px**：采样只是按网格取色，不会让边缘变细。
- **不能创造细节**：自动输出 480×268，放大到 1920 只会更粗。
- **不能处理混合尺度**：草 1px、道具 4px、地面 2px 在同一张图里，自动检测只能选一个主网格。
- **没有语义分层**：不会把箱子/齿轮/树拆出来，也不区分地面和道具。
- **没有调色板量化**：还需要额外的 limit-color 步骤。

## 5. 对本项目的建议

### 可以用

1. **2px 管线**：`raw → PerfectPixel(grid_size=(960,540), median) → 裁/pad 到 960×540 → NEAREST 2×`。
   若决定走 2px 世界，可以替换 `finalize_map --block 2`。
2. **单道具/单角色**：对 props 或角色用固定 `grid_size` 清理网格，再按目标尺寸缩放。
3. **诊断工具**：自动检测结果能告诉我们“AI 实际画的是几 px 网格”。本次结果 ≈4px，直接证明 1px 背景不自然。

### 不要用

- 不要用它来把 2752 背景压成 1px；实测自动就是 4px，强制 1920 不可用。
- 不要指望它替代“拆 props / 手工 1px”。

## 5.1 项目 CLI 接入（2026-12-04）

- 工具：`tools/art/perfect_pixel_tool.py`（依赖 `perfect-pixel==0.1.4`）。
- 命令：

```bash
# 强制 2px：输出 960×540，再 NEAREST 回 1920×1080
python tools/art/perfect_pixel_tool.py in.png out.png \
  --grid 960x540 --mode median --upscale 1920x1080

# 自动检测（A2-14 实测 476×268，约 4px）
python tools/art/perfect_pixel_tool.py in.png out.png \
  --grid auto --mode median --upscale 1920x1080
```

- 实测 A2-14（`docs/rika-test/perfectpixel_a2_14_compare.png`）：
  - 2px 版最干净，但整体变粗；4px 版细节丢失。
  - 三版都过美术门槛（sat .372 / val .595 / hues 7 / top 35%）。
- 结论：**正式 1px 管线不接入**；保留为 2px 管线、网格诊断、单道具/单角色清理工具。
- 本地安装：`python -m pip install perfect-pixel==0.1.4`。

## 5.2 直接 raw → 960 原生（2026-12-04）

目标：不经过 1920，直接把 Rika raw 2752 缩到 960×540（2px 原生），再 2× NEAREST 显示。

| 路径 | 结果 |
|---|---|
| raw → 960 BOX/64 色 | sat .371 / val .595 / hues 7 / top 33% / colors 30,598；唯一色 64 |
| raw → PerfectPixel auto 479×268 → 960 | sat .369 / val .593 / hues 7 / top 35% / colors 25,761；唯一色 64 |
| 1920 → 960 PP（对照） | 二次重采样，边缘更糊 |

- 自动检测：raw 上 479×268（约 6px 源网格），正好落到 960 的 2px。
- 直接 raw→960 只重采样一次，比 1920→960 的二次采样干净；但仍会丢 1px 细节。
- 对比：`docs/rika-test/a2_14_raw960_compare.png`。
- 试跑文件：`a2_14_checkpoint_raw960_box*.png`、`a2_14_checkpoint_raw960_pp*.png`。

## 5.3 能否直接输出 960？（2026-12-04）

**不能精确直接输出。** PerfectPixel 内部会 refine 网格：

| 输入参数 | 实际输出 |
|---|---|
| `--grid 960x540` | 958×536 |
| `--grid 480x270` | 479×268 |
| `--grid 480x270 --refine 0` | 458×256 |

所以 960 需要 pad：

```bash
python tools/art/perfect_pixel_tool.py raw.png out960.png \
  --grid auto --mode median --pad-to 480x270 --upscale 960x540
```

- `479×268 → pad 480×270 → 整数 2× 960×540`。
- 2×2 块均匀度 **100%**（对比 auto 直接放大 59.5%）。
- 指标：sat .370 / val .593 / hues 7 / top 34% / colors 17,811 → PASS。
- 对比：`docs/rika-test/a2_14_pp_pad_compare.png`。
- 试跑：`docs/rika-test/a2_14_checkpoint_raw960_pad.png` / `_2x.png`。

> 严格说：960 是 canvas，art grid 是 480×270；不是 1px art @960。

## 6. 结论

PerfectPixel 是一个**网格对齐/去噪工具**，不是“1px 生成器”。

- 想要 **2px/4px**：值得接入。
- 想要 **1px**：仍然只能靠 ground-only + 独立 props + 手绘/更高分辨率源；PerfectPixel 帮不上核心问题。

---

*2026-12-02 建立。本地测试用 `pip install perfect-pixel`（numpy 后端）。*
