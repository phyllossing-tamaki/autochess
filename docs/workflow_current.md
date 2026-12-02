# 当前工作流（2026-12-02）

> 结论：**128 / 1920×1080 / 1px 是生产基准。64/960 只保留为实验，不进入正式管线。**

---

## 1. 锁定的规格

| 项 | 值 |
|---|---|
| 逻辑分辨率 | 1920×1080 |
| 棋盘 | 8×4，格 128 |
| 普通单位 | 128 画布，内容高 112–120（目标 118），脚底 y=120 |
| Boss | 256 画布，内容高 180–220 |
| 像素网格 | **1px @1920** |
| 地图 | ground-only：地面/草/苔藓，无 props/树/建筑 |
| 道具 | 独立 sprite，1px，按半角色/树 2–3 角色 |
| UI | 1px 网格，像素字体，1px/2px 边框 |
| 阴影 | 72×24 像素图；接触阴影在引擎里加，不烘进图 |

## 2. 正式管线

### 2.1 地图

1. 灰盒：`battle_map_1920_seamless_dirt_graybox.png`。
2. Rika `/generate-map`，prompt：orthographic、flat ground、only ground/low vegetation、no props/trees/crates/gears/walls。
3. `finalize_map.py --size 1920x1080 --block 1 --colors 64 --outline 0`。
4. 输出：`battle_map_1920_ground_1px64.png`。

### 2.2 单位

1. Rika character / V2 动画，128 画布。
2. 归一化内容高 118（或 112–120），脚底 y=120。
3. 1px 轮廓 + 1px 受光边；不运行时非整数缩放。
4. 目前样板：`docs/rika-test/samples/paladin_118_1px.png`、`golem_118_1px.png`。

### 2.3 道具

1. 结构图：4×2 / 3 格，品红 `#FF00FF`，24px 间距。
2. Rika `/generate-map` 生成道具总表：
   - 同一相机角度（top-down orthographic）
   - 同一暖左上光
   - 同一 48–64 色盘
   - **1px 细节，不是 2px/64 块**
   - 无投影、无地面、无天空、无文字/UI/角色
   - 品红背景
3. 本地脚本：chroma key → 网格切片 → 裁边 → 归一化到目标尺寸（crate 53 / gear 32 / wall 56 / tree 258）。
4. **调色板匹配**：把 props 量化到地图的 48–64 色盘；必要时降饱和/降对比。
5. 接触阴影在引擎里加，不烘焙。

### 2.4 合成

ground-only 地图 + props y-sort + 单位 + 接触阴影 + UI。

---

## 3. 为什么当前道具像“贴纸”

| 原因 | 具体表现 |
|---|---|
| **像素网格不一致** | 地图 1px/1920；当前 64 props 是 2px/64，放大后块更大 |
| **描边不一致** | 道具总表黑边/深边更重，地图边缘更软 |
| **色盘不一致** | 道具更饱和、更暖；地图更粉/更灰 |
| **光照不一致** | 道具对比更强、暗部更黑；地图漫反射更多 |
| **细节密度不一致** | 道具 2px 簇；地图草/裂缝 1px |
| **阴影策略不一致** | 道具带自身阴影；地图没有统一接触阴影 |

## 4. 修正方案（推荐）

1. **重生成 1px 道具总表**，不要用 64/960 的 2px 资产。
2. prompt 明确：`1px pixel art detail, no heavy black outline, 1px local dark outline only, soft top-left light, same palette as map`。
3. 生成后做 **palette remap**：用地图的 48–64 色盘量化 props。
4. 统一描边：只保留 1px 局部深色边，不用黑边；或先无描边，靠色块对比。
5. 统一阴影：props 不带阴影；引擎加 72×24 接触阴影。
6. 先做 1–2 个道具（crate/gear）在 1:1 地图上验证，再批量。

## 5. 验收清单

- [ ] 1px 网格，无 2px 块。
- [ ] 与地图同一 48–64 色盘；无新色相。
- [ ] 光照方向一致（左上暖光，冷色阴影）。
- [ ] 1px 局部深色边，无粗黑描边。
- [ ] 道具尺寸：crate 53 / gear 32 / wall 56 / tree 258。
- [ ] 无烘焙阴影；接触阴影单独一层。
- [ ] 1:1 合成后不“贴纸”。

---

*2026-12-02 建立。64/960 与 2px props 降级为实验。*
