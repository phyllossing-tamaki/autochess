# Rika 网页地图生成（2026-12-06 实测）

> **决定（2026-12-06）：地图继续走 API 结构图**（`tools/rika/rika_client.py map`），网页地图只作备选。
> 原因：网页输出 2730×1536、结构编辑器是平台跳跃语义、石墙描边不可控；API 的结构图能锁棋盘位置和墙的范围。
>
> 本文保留网页地图的实测记录，供以后需要“快速出一张俯视场地”时参考。
> 预览（gitignored）：`docs/_local/rika_web/map_report.html`

## 1. 流程

1. 登录 https://rika-ai.com/zh/ → 创作 → 地图（`/zh/create/map/`）。
2. 画风规格 **复古游戏像素**，背景风格 **扁平静态**，主导颜色不勾。
3. **结构参考图**：点开「网格编辑器」→ 什么都不画 → **应用结构**（全 0 网格）。
   - 编辑器只有实心地块 / 背景墙 / 梯子 / 陷阱 / 平台 / 橡皮擦，是平台跳跃语义，没有“俯视棋盘”概念。
   - 空网格提交后模型按 prompt 自由构图，适合俯视。
4. prompt 按五段式写（风格不变量 / 材质与色板 / 构图 / 细节尺度 / 硬负面），
   明确 `top-down orthographic`、`open flat clearing`、`no grid lines / no platform / no side faces`、
   `no wall frame / no rectangular enclosure`、`no text / no UI / no characters`。
5. GENERATE（**2 积分**，约 2 分钟）。

## 2. 输出与后处理

- 网页原生输出：**2730×1536**（16:9），不是 1920×1080。
- 后处理：

```bash
python tools/art/finalize_map.py <src> <dst> --size 1920x1080 --block 1 --colors 64 --outline 0
python tools/art/finalize_map.py <src> <dst> --size 960x540  --block 1 --colors 48 --outline 0
```

- 960 版 + 12 单位：`tools/art/preview_web_map_units.py`（剪影边缘对比 96.7–178.0，低对比 0%）。

## 3. 本次结果 vs 规格

| 要求 | 结果 |
|---|---|
| top-down / full-bleed / 连续地面 | ✅ |
| 无地平线 / 天空 | ✅ |
| 中央 open flat clearing | ✅ 大片奶油泥地 |
| 无网格线 / 无 platform / 无 side faces | ✅ |
| 棋盘区无柱子/大石/树/建筑 | ✅ |
| 无文字 / UI / 角色 | ✅ |
| 无描边 | ❌ 石墙仍有深色块边 |
| 不要矩形围合 | ⚠️ 顶 + 左右墙 U 形，底部开放 |
| 1920×1080 原生 | ⚠️ 原生 2730×1536，后处理缩到 1920 |

## 4. 限制与建议

- **结构编辑器不适用俯视**：平台跳跃的实心/梯子/平台语义会误导模型；空网格是当前最佳用法。
- **输出尺寸固定 2730×1536**：缩到 1920 是 0.703×，会损失 1px 细节；如果接受 2× 显示，可把 2730 当母版。
- **描边**：prompt 写 `absolutely no outlines` 仍会在石墙上画块边；需要 `deoutline.py` 再压一档，或换更强的无描边配方。
- **围合**：想要更开放，prompt 里删掉左右墙，只保留顶部破拱；或直接在灰盒/API 路径控制。
- 如果对构图有硬要求（棋盘必须在某个矩形内、墙不能压边），仍然用 API 的结构图路径更稳；
  网页路径适合“快速出一张可用的俯视场地”。

## 5. 成本

- 网页地图 **2 积分/张**（≈¥0.4）。
- 本次：461 → 459 积分。
