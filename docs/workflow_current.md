# 当前工作流（2026-12-03）

> **2026-12-07 更新：正式运行时已改为 960×540（窗口 1920×1080，`viewport` 2×）。**
> 本页下面的 128 / 1920 规格保留为历史与对照；960 规格见 `docs/native_960_slice.md`。

> 历史结论：**128 / 1920×1080 / 1px 是生产基准。64/960 只保留为实验，不进入正式管线。**

---

## 1. 锁定的规格

| 项 | 值 |
|---|---|
| 逻辑分辨率 | 1920×1080 |
| 布局 | LEFT/RIGHT 各 360；BOARD `448,242 1024×512`；BENCH `448,876 1024×180` |
| 棋盘 | 8×4，格 128 |
| 普通单位 | 128 画布，内容高 112–120（目标 118），脚底 y=120 |
| Boss | 256 画布，内容高 180–220 |
| 像素网格 | **1px @1920** |
| 地图 | ground-only：地面/草/苔藓，无 props/树/建筑 |
| 道具 | **独立 sprite，1px（已确认）**，按半角色/树 2–3 角色；2px/64 props 仅实验 |
| UI | 1px 网格，像素字体，1px/2px 边框 |
| 阴影 | 72×24 像素图；接触阴影在引擎里加，不烘进图 |

> 2026-12-02 更新：**道具锁定 1px**。`64/960`、`2px/64 props` 只保留为对照实验，不进入正式管线。
> 2026-12-04：960×540 原生切片见 `docs/native_960_slice.md`（实验，不替换 1920 运行时）。

## 2. 正式管线

### 2.1 地图（无描边方案，2026-12-03 选定）

> 正式规格：`docs/no_outline_workflow.md`。运行时：a2_12b（07h 备选）。
> 复刻配方：`docs/map_success_recipe.md`（07h / A2-12 成功原因与 prompt 模板）。

1. 灰盒：**纯灰阶区域框**，见 `docs/map_graybox_rule.md`；参考 `battle_map_1920_a2_12_pure_graybox.png`。
2. Rika `/generate-map`：`tools/art/run_a2_12.py`；开放地景/无描边/平涂/64 色/16 锚点/小尺度细节。
3. `finalize_map.py --size 1920x1080 --block 1 --colors 64 --outline 0`。
4. 提亮/提饱和：`python tools/art/brighten_flat.py in.png out.png --sat 1.04 --val 1.06 --add 1`。
5. 去背景描边：`python tools/art/deoutline.py in_bright.png out_deoutline.png 30`（只对孤立暗点有效；1px 线实验见 `deoutline_lines.py`，能力边界见 `no_outline_workflow §2.6`）。
6. **色相族不足时**：`python tools/art/hue_shift_band.py in.png out.png --hue-lo 145 --hue-hi 180 --shift 30`，只偏移青绿阴影补族，不重生成（A2-12b）。
7. **美术硬门槛**：`python tools/art/check_map_quality.py <deoutline.png>`；要求 `val>=0.52`、色相族 `>=7`、主色相 `<=40%`、采样色数 `>=17,000`，不过不进候选。
8. 景深：`make_preview_1920.py --dof 6 --dof-sharp-top 0.16 --dof-sharp-bottom 0.80 --dof-feather 0.14`；运行时已接入 `assets/shaders/dof_background.gdshader` + `bg_sharp/bg_blur`。
9. 运行时：先只启用 DOF，不接入 BoardShade；单位/道具保留自身轮廓；UI/棋盘/单位在 DOF 之后叠加。

> 可选：PerfectPixel 只用于 2px/诊断（`tools/art/perfect_pixel_tool.py`），不接入 1px 正式管线。

> 旧 A2-06（有描边/软阴影）保留为美术参考，不再作为后续工作流。新 `pixelize_pro map` 用全局母板会把沙地变粉；母板补 `#EFD9A5` 后再考虑，详见 `docs/a2_06_postprocess_compare.md`。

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

ground-only 地图 + BoardView hover/选中 + props y-sort + 单位 + 接触阴影 + UI。

背景无描边；单位/道具保留自身轮廓，保证和背景分离。

BoardView 不画 tile 图片，只画 hover/选中/不可放置描边。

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

## 6. 后续优先级

### P0：阻塞一致性，必须先做

| 顺序 | 任务 | 为什么现在做 | 验收 |
|---:|---|---|---|
| 1 | **风格基准包**：地图草地/泥地/边缘裁剪、48–64 色盘、左上暖光、相机角度、3–5 个道具参考 | 地图/道具/UI 都依赖同一套风格基准；没有它，后面全是盲调 | `style bible`：色板、光照、视角、道具参考板 |
| 2 | **地图审美返工**：按 C1 待办生成至少 3 张候选，选 1 精修 | 当前 ground-only/v3 只算 experimental，地图是底层风格 | 3 张候选对比 + 1 张定稿；中心低细节、边缘有层次 |
| 3 | **1px 道具重出 + palette remap**：先 crate/gear/wall，1:1 放地图验证 | 现有 2px/64 props 与 1px 生产冲突，且像贴纸 | 1px 总表；props 用地图色盘；1:1 合成不突兀 |
| 4 | **单位归一化**：paladin/golem 118 样板 → 正式动画；普通 112–120、Boss 180–220 | 角色比例是核心；先定角色再看道具比例 | 普通/Boss 尺寸表 + 至少 1 个完整动作 |
| 5 | **摆放系统**：footprint、bottom-center anchor、接触阴影、y-sort、棋盘/UI 避让 | 解决浮空、遮挡、贴纸感；没有它手工摆也会不自然 | 3 个道具 × 2 个位置测试通过 |

### P1：P0 之后再做

| 顺序 | 任务 | 说明 |
|---:|---|---|
| 6 | UI 像素字体 + 面板 | Ark Pixel/Fusion Pixel；1px 边框、整数尺寸 |
| 7 | 地砖/棋盘层 1px 化 | 与 128 格对齐；网格线只在放置阶段显示 |
| 8 | 背景 DOF / 边缘清理 | 上下背景模糊；1px 背景不加重描边 |
| 9 | manifest / palette / validator | 尺寸、色盘、bbox、anchor、footprint 可校验 |
| 10 | 简单树源图/手绘 | Rika 按树冠结构会画成树屋；树单独处理 |

### P2：量产/扩展

| 顺序 | 任务 | 说明 |
|---:|---|---|
| 11 | 更多 props 总表/变体 | 木桶、路牌、碎石、不同遗迹件 |
| 12 | 64/960、2px props 归档 | 只留实验记录，不混入生产 |
| 13 | 战斗 VFX / hit flash shader | 单位受击、技能反馈 |
| 14 | 性能/4K 评估 | 整数缩放；1px 在高 DPI 下的表现 |

---

*2026-12-02 建立。2026-12-02 更新：道具锁定 1px，补充 P0–P2 优先级。64/960 与 2px props 降级为实验。*
