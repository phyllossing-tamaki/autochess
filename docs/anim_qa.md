# 动画 QA（借鉴 Atelier）+ 调色板锁定

> 日期：2026-12-07 · 来源：`marmikshah/atelier` 的 `seam_report` / `frame_diff` / `palette report` 思路
> 工具：`tools/art/qa_anim.py`、`tools/art/lock_anim_palette.py`

## 1. 指标

| 指标 | 含义 | 好的范围 |
|---|---|---|
| `seam_iou` | 首帧 vs 末帧的剪影 IoU | 循环 ≥ 0.9；one-shot 不要求 |
| `step_iou_min/mean` | 相邻帧剪影 IoU | 与 seam 接近即可；seam 不应明显低于 step |
| `palette_union` | 所有帧的调色板并集 | 24–48 |
| `palette_jaccard_min` | 每帧调色板与并集的重合度 | ≥ 0.85 |
| `step_color_diff_max` | 相邻帧同位置颜色差（含运动） | 越低越稳；仅作参考 |
| `bbox_cx_delta` | 首末帧内容中心 x 差 | 循环 ≈ 0；跑动原始漂移会很大 |

## 2. 现有动画（2026-12-08 锁色入库）

| 动画 | seam | 锁色前 并集 / Jaccard | 入库后 并集 / Jaccard | 中心漂移 |
|---|---:|---:|---:|---:|
| knight_idle | **0.99** | 125 / 0.65 | **29 / 0.97** | +0.5 |
| ranger_attack | 0.79 | 124 / 0.60 | **27 / 0.96** | +1.0 |
| mage_cast | 0.92 | 125 / **0.40** | **24 / 0.88** | -0.5 |
| knight_run（10 帧循环） | 0.74 | 123 / 0.70 | **29 / 0.97** | +1.5 |

> 跑动原始 24 帧：seam 0.56、并集 128、Jaccard 0.58、中心漂移 **-9.0**；截 12..21 成 10 帧循环后才入库。

结论：

- **接缝**：待机 0.99 很好；跑动原始 0.56 是漂移导致的，截 10 帧循环后 0.74，和普通相邻帧（0.75）一致，没有额外跳变。
- **颜色漂移是入库前的普遍问题**：三套网页动画都是 ~125 色，逐帧调色板只有 40–70% 重合——这就是“颜色闪烁”的来源。
- **锁到静帧调色板后**：24–29 色、Jaccard 0.88–0.97，描边和法球高光都保留。
  边缘平均亮度与 finish 一致：knight **4.7** / ranger **20.2** / mage **21.5**，深色像素占比 100%。
- `step_color_diff_max` 锁色后仍有 36–56：该指标比较相邻帧同坐标颜色，**包含运动**，不能单独当闪烁指标；以 `palette_jaccard_min` 为准。

## 3. 调色板锁定用法

```bash
# 推荐：用静帧 finish 后的调色板（含 1px 深描边）
python tools/art/lock_anim_palette.py \
  --dir assets/sprites/units/anim/mage_cast/frames \
  --out <out_dir> \
  --palette-from assets/sprites/units/units64/mage.png

# 备选：全局 median cut 48 色（没有静帧时；注意检查描边是否还在）
python tools/art/lock_anim_palette.py --dir <frames> --out <out> --colors 48
```

- 映射是**最近色、不抖动**；透明像素不动。
- 实现里平方和必须用 **int32**（int16 会溢出，导致描边被映射成亮色，出现灰边）。
- 建议顺序：网页原帧 → 抠底 → 补描边 → **锁调色板** → 入库。

## 4. Atelier 的评估结论（2026-12-07）

- 本机装不上：无 Rust/MSVC/WSL/Docker；winget 和直连下载都超时，没找到 Windows 预编译包。
- 源码里的工具列表**没有 PNG 导入**（只有 `doc_ref` 参考图），所以它**不能自动修我们已有的动画帧**；
  只能从零画新的图标/VFX/字体，或者人工照着参考图重画。
- 值得借的 QA：`seam_report`、`frame_diff`、`palette report` —— 已落到 `qa_anim.py`。
- 图标/VFX 试点计划（等能装时执行）：
  1. `atelier init`，`doc_palette op=set` 锁 `assets/palette.gpl`
  2. 3 个 16×16 装备图标 + 1 个 8 帧斩击 VFX
  3. `doc_contact_sheet` / `doc_anim_audit` / `doc_export` 出 spritesheet/GIF
  4. 和 Rika 道具生成 + finish 对比
