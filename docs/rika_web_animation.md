# Rika 网页动画管线（2026-12-06 起）

> 决定：**角色动画固定走 Rika 网页**，不再用 API 的 `/v1/api/generate-v2` 做动画。
> 原因：网页入口 `/v1` 与 API key 入口 `/v1/api` 不是同一套输出；同参数下网页 0 坏帧、API 19/24 坏帧。
> 详见 `docs/asf_rika_route.md` §7 与 `docs/_local/rika_web/compare.html`。

## 1. 网页生成

1. 登录 https://rika-ai.com/zh/ → 创作 → 动画（`/zh/create/animation/`）。
2. 模型选 **V2**，上传 128×128 静帧（我们现有的 `docs/_local/units64/<name>_0.png` 就是）。
3. 参数：
   - 像素尺寸 **128×128**
   - 帧数 **24**（V2 可选 16/20/24/32；24 是网页默认，动作最稳）
   - 动作：V2 没有动作下拉，用提示词；待机建议网页默认句
     `side-view, 2D game character idle animation, body slightly sways.`
   - 待机/走路勾 **循环动画**；攻击/施法不勾（one-shot）
   - 高级选项：**AI 扩写**保持勾选
4. 生成 **6 积分**，约 2–3 分钟。

## 2. 导出

- 仪表盘 → 点任务 → **预览** → **导出序列帧**：
  下载 `rika_<jobid>.png`，**4 列 × 6 行 / 512×768**，RGBA（已带透明），24 帧。
- 任务 URL 里的 `out_0.png` 是 **6×4 / 768×512**，RGB 平底色（需要抠）。
- 两种格式脚本都能吃（按 128 自动推断网格）。

## 3. 入库

```bash
# 导出序列帧（推荐，已带 alpha）
python tools/art/ingest_rika_web.py --sheet docs/_local/rika_web/rika_<jobid>.png --name knight_attack

# 原始 out_0.png（平底色，自动抠）
python tools/art/ingest_rika_web.py --sheet docs/_local/rika_web/knight_web24.png --name knight_idle

# 待机/走路：再剪一个干净循环
python tools/art/ingest_rika_web.py --sheet <png> --name knight_idle --qc-loop
```

输出 `docs/_local/web_anim/<name>/`：

| 文件 | 说明 |
|---|---|
| `frames/frame_XX.png` | 128 画布、二值 alpha；内容 46–50px，可直接按 64 格使用 |
| `sequence_strip.png` | 抽样 8 帧 ×4 |
| `anim.gif` | 全帧 ×3，12fps |
| `preview_960.png` | 第 0 帧放进 960 棋盘（内容中心 x / 脚底 y） |
| `manifest.json` | 帧数、内容包围盒、cx/底边漂移 |
| `loop/`（可选） | `--qc-loop` 剪出的循环 |

## 3.1 动画也要补 1px 内侧描边

网页原帧没有静帧 finish 加的那圈深色边。法师原图边缘亮度 **102**（没有深边），
直接放进浅色地面会粘住；knight/ranger 原图自带深边（40/51），但也比静帧浅。

入库后对 `frames/` 跑一次，颜色取静帧 `assets/sprites/units/units64/<name>.png` 的最深色：

```bash
python tools/art/add_inner_outline.py --dir assets/sprites/units/anim/mage_cast/frames --color "#171514"
python tools/art/add_inner_outline.py --dir assets/sprites/units/anim/knight_idle/frames --color "#030508"
python tools/art/add_inner_outline.py --dir assets/sprites/units/anim/ranger_attack/frames --color "#171218"
```

只改剪影第 1 圈，不缩放、不改剪影；处理后边缘亮度：knight 4.7 / ranger 20.2 / mage 21.5。

**再锁一次调色板**（减少逐帧颜色闪烁）：用静帧 `units64/<name>.png` 的调色板做目标：

```bash
python tools/art/lock_anim_palette.py --dir <frames> --out <out> \
  --palette-from assets/sprites/units/units64/<name>.png
```

实测从 ~125 色降到 24–29 色、逐帧 Jaccard 0.40–0.65 → 0.88–0.97，描边保留；
QA 指标与对比见 `docs/anim_qa.md`。

已对 `knight_idle` / `ranger_attack` / `mage_cast` 三套动画执行并替换入库：
- knight_idle：125 → **29** 色，Jaccard 0.65 → **0.97**
- ranger_attack：124 → **27** 色，Jaccard 0.60 → **0.96**
- mage_cast：125 → **24** 色，Jaccard 0.40 → **0.88**

边缘亮度保持 4.7 / 20.2 / 21.5，深色描边占比 100%；跑动 10 帧循环同样为 29 色 / 0.97。

跑动帧入库后再接引擎的格间插值：见 `docs/anim_move_integration.md`
（`battle_960.gd` 每步 0.3s 插值 + 10 帧 @30fps 跑动循环，命中跟随插值脚底）。

## 4. 放进 Godot / 960

- 帧是 **128×128 画布、内容 46–50px、脚底 y≈91**；和 `assets/sprites/units/units64/` 同一套放置规则：
  按内容包围盒中心 x、内容底边 y 对齐格子，**不要缩放**。
- 攻击/施法用 one-shot（播完停或接 idle）；待机/走路循环。
- 需要 SpriteFrames 时，用 `tools/rika/sprite_frames_builder.gd` 或现有的 `unit_view_64` 流程。

## 5. 注意

- **攻击是 one-shot**：不要套 `--qc-loop` 的循环逻辑；`manifest` 里的 cx 漂移 ~20px 是挥剑，正常。
- 网页的 seed 是 6 位整数（任务详情里能看到），要复现就记下来；API 不要用 19 位 seed。
- 背景：网页导出已带 alpha；如果拿到的是平底色版本，脚本用 tolerance 16 从边缘抠，再清 8px 外圈。
- 成本：24 帧一段 **6 积分**（≈¥1.2），无 API 费用。

## 6. 进引擎（2026-12-06 实测）

- 帧已收进 `assets/sprites/units/anim/<name>/frames/`（各 24 张，128 画布，LFS）。

| 动画 | 来源 job | 备注 |
|---|---|---|
| knight_idle | `80659578-7f89-4209-9017-86c539c088b9` | 24 帧，默认待机提示词；首尾 IoU 0.992 |
| ranger_attack | `2ab9c8ef-3c5c-413f-80d9-b15016216296` | 拉弓/放箭 |
| mage_cast | `93f06d9a-7217-424a-b5f1-8afa72213488` | 举杖/施法 |
- 预览场景：
  - `scenes/dev/units960_anim.tscn`（a2_14 960 背景）
  - `scenes/dev/units960_anim_webmap.tscn`（网页地图 960，仅预览用）
- `scripts/dev/units960_anim_preview.gd` 在运行时用 `DirAccess` 读帧、构建 `SpriteFrames`：
  - **16fps**（24 帧 = 1.5s）——**2026-12-06 确认固定**，暂不再调；
  - 待机循环；攻击/施法 `loop=false`，播完 0.8s 重播；
  - 位置用第 0 帧内容包围盒的中心 x + 脚底 y。
- 截图：`scripts/dev/capture_units960_anim.gd` 支持**逐帧模式**（`step=0`）：
  `... <prefix> <scene> 24 0`，停动画、逐帧设 `frame` 再截，**24/24 帧完整**，不抽样。
- 预览格式：主用 **animated WebP lossless**（62/63ms 交替，24 帧 = 1500ms，约 400KB）；
  GIF 只作兼容（GIF 时长精度 10ms，只能 60ms/帧 = 1.44s）。
- DOF：a2_14 预览接 `assets/shaders/dof_background.gdshader`
  （`bg_blur.png` + sharp_top 0.16 / sharp_bottom 0.80 / feather 0.14），和 1920 运行时一致；
  960 切片本身默认没有 DOF。
- 结果：knight / ranger / mage 的脚底漂移都是 **0**；待机无跳变；攻击/施法在 960 下可读，2× 更清楚。
- 成本：3 段 × 6 积分 = **18 积分**（459 → 441）。

### 6.1 接入正式战斗场景（2026-12-07）

- `scripts/scenes/battle_960.gd` 新增 `@export var anim_mode`；默认 false，正式切片行为不变。
- `anim_mode = true` 时玩家侧改为网页动画运行时 `SpriteFrames`：
  - `CH_001` → `knight_idle`（idle 循环，24 帧）
  - `CH_002` → `ranger_attack`（idle=首帧，attack=24 帧，一次性）
  - `CH_003`（新增法师）→ `mage_cast`（idle=首帧，cast=24 帧，`cast_time=15` 让 1.5s 播完）
- 触发：按 `BattleUnit` 的 `attack_seq` / `cast_seq` 变化播放；IDLE/MOVE 回 idle。
- 场景：`scenes/battle/battle_960_anim.tscn`（同一脚本/棋盘/UI，仅 `anim_mode=true`）。
- 连续截图：`scripts/dev/capture_battle_960_run.gd`（每 100ms 一帧）。
- 预览：
  - `docs/rika-test/anim_engine/battle_960_anim_run.webp`（960×540，24 帧 × 100ms）
  - `docs/rika-test/anim_engine/battle_960_anim_run_2x.webp`（2× 局部）
  - `docs/rika-test/anim_engine/battle_960_anim_contact.png`
- 结果：knight 待机摆动、ranger 拉弓/放箭、mage 举杖施法，均在 960 棋盘上按战斗状态触发；无脚本报错。

**预览注意（2026-12-06）**：

- 预览 GIF / 截图必须用 **960 原生**；不要为了文件小降到 480——单位内容会从 46–50px 掉到 23–25px，
  10px 的名字会糊成色块，再被浏览器放大就更糊。
- 网页地图原生 2730×1536，用 LANCZOS 降到 960 是 0.35×，石墙/草边会带中间色；角色本身不软。
  要判断角色清晰度，用 a2_14 这种原生 960 背景。

## 6.2 跑动动画（2026-12-07 实测）

- 网页 V2 的 **“循环动画”需要上传“结尾图”**，否则报“请上传结尾图”；不勾循环时，
  模型会把角色在画布内**向前平移**（骑士跑动 bbox x 47→34，首尾 IoU 0.56），不能直接循环。
- 处理：
  1. `python tools/art/center_anim_feet.py --dir <frames> --out <centered> --mode upper`
     按**上半身质心**拉回画布中心、底边对齐（脚底质心会被左右腿交替带偏，跑动用 upper）。
  2. 在 24 帧里找最相似的一对（骑士：12→22，IoU 0.885），取 12..21 共 **10 帧**循环。
- 节奏：10 帧 @30fps = **0.33s**，对应一格 0.3s；@24fps = 0.42s。
- 立绘/描边仍走 `add_inner_outline.py`（knight `#030508`）。

## 7. 相关文件

- `tools/art/ingest_rika_web.py`：入库 + 960 预览
- `tools/art/pick_anim_loop.py`：`--qc-loop` 用的循环裁剪
- `docs/asf_rika_route.md` §7：网页 vs API 的抓包对比
- `docs/_local/rika_web/compare.html`：对照页（gitignored）
