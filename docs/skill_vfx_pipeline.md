# 技能动画与 VFX 管线

> 2026-12-14 · 适用：角色施法 / 技能特效 / 投射物
> 现有：Rika 网页 V2 角色动画 + 静帧 64 单位 + Aseprite 1.3.18
> 目标：角色身体动作与技能特效**分层**，可复用、可调时序、可上加色混合

## 1. 结论

**角色施法动作和技能特效分开做。**

```text
角色层：idle / cast / hit / die（Rika 24 帧）
特效层：projectile / impact / aura / AOE / beam（Aseprite）
UI 层：施法条、伤害飘字
```

不建议把火球/爆炸/光束烘进角色 24 帧：

- 换角色/技能不能复用
- 角色锁静帧调色板，特效需要自己的火焰/魔法色
- 特效要盖在单位上方、加色混合，烘进角色帧失去 z-order / 混合控制
- 施法速度和特效时长被绑死，调 `cast_time` 会一起变形
- 帧数暴涨，LFS/内存变重
- 伤害判定帧被锁死，改 timing 要重画

例外：很短的武器拖尾/刀光可以烘进角色帧；投射物、AOE、光束、持续光环独立。

## 2. 角色施法动作（Rika 网页 V2）

- 24 帧 / 16fps = 1.5s，one-shot
- 输入：起始姿态（idle）+ 结束姿态（release）
- 输出后走现有流程：
  - `tools/art/ingest_rika_web.py`
  - `tools/art/add_inner_outline.py`
  - `tools/art/lock_anim_palette.py`（锁到静帧 24–29 色）
  - `tools/art/qa_anim.py`
- 建议分段：
  - 0–8：前摇
  - 9–12：释放
  - 13–23：后摇
- 引擎里可裁到 12–16 帧、24–30fps，控制到 0.6–0.9s；源文件保留 24 帧。

## 3. 技能特效（Aseprite）

按“原型”做，不按技能做：

| 原型 | 帧数 | 用途 |
|---|---:|---|
| `projectile` | 6–8 | 火球、冰锥、暗影箭 |
| `impact` | 4–6 | 爆炸、命中闪光 |
| `slash` | 4–6 | 近战刀光 |
| `aura` | 8–12 循环 | 增益/减益光环 |
| `aoe_ring` | 8–12 | 地面法阵、爆炸范围 |
| `beam` | 6–10 | 激光、链电 |

- 32/64 画布，按 960 原生像素
- 特效用自己的小调色板（火焰/奥术/治疗），不锁角色调色板
- 魔法类用加色混合，物理类普通 alpha
- 同一原型用颜色/缩放复用（火球换蓝 = 冰锥）

## 4. 对齐：manifest

每个技能一份 timing/socket 配置：

```json
{
  "character": "mage",
  "skill": "SKL_fireball",
  "cast_frames": 24,
  "release_frame": 12,
  "hit_frame": 14,
  "socket": {"x": 64, "y": 46},
  "vfx": "fireball",
  "impact_vfx": "fire_impact"
}
```

- `release_frame`：生成投射物/光束的帧
- `hit_frame`：结算伤害的帧
- `socket`：法杖/手的位置（相对 128 画布）
- `vfx` / `impact_vfx`：特效原型 ID

## 5. 引擎实现

- 角色：现有 `AnimatedSprite2D` 播 cast
- 特效：新增 `VfxPlayer`（`AnimatedSprite2D` + `SpriteFrames`，支持 one-shot/loop、additive）
- 时间轴：
  1. 开始 cast
  2. 到 `release_frame` → 在 socket 生成 projectile/beam
  3. 到 `hit_frame` → 调 `BattleSim` 结算技能效果
  4. 投射物命中 → 生成 impact、伤害/治疗
- z-index：角色 1，特效 2–3，UI 更高
- `speed_scale` 继续跟 `cast_time` 走，特效时长独立

## 6. 当前缺口

- `BattleSim._resolve_cast` 还是占位（2× 攻击），没有技能/VFX 事件
- `data/skills.json` 46 行全空
- `assets/sprites/fx/` 只有阴影，没有 VFX
- 没有 `VfxPlayer`、没有 socket/manifest
- 没有施法释放帧/命中帧回调

## 7. 第一个试点：mage 火球

1. 画 8 帧火球 projectile + 6 帧 impact（Aseprite）
2. manifest：`release_frame=12, hit_frame=14, socket=法杖位置`
3. `battle_960` anim_mode：cast 到 12 帧生成火球，14 帧结算，命中播 impact
4. QA：调色板、帧差、命中对齐、960 截图

通过后，同一套 projectile/impact 可复用到游侠箭、术士暗影箭、Boss 吐息；AOE/aura 再单独做。

## 8. QA

- 角色 cast：`qa_anim.py` 的 palette/seam/frame diff
- 特效：自己的调色板，检查帧间闪烁
- 对齐：`release_frame`/`hit_frame` 与伤害数字一致
- 960：截图确认 z-order、加色、遮挡
- 预览用 PNG/GIF；不要 `read` WebP（上游会 400）

## 9. 参考实现：pixelfx-godot（MIT）

> https://github.com/winkidney/pixelfx-godot · 评估于 `88eeaaf`
> 244 个像素特效 / 21 个分类，MIT（Copyright (c) 2026 Patch、Hugo Duprez）

它不是贴图包，而是**每个特效一段 GDScript**，运行时逐像素画（`PixelFx2D` / `PixelFxAct2D`）；  
自带 baker，可把任意特效烘成 **PNG 精灵表 + JSON + `SpriteFrames` `.res`**。

### 9.1 能不能用

| 项 | 结论 |
|---|---|
| 授权 | MIT，可商用；`NOTICE.md` 里 Sprite Fusion / Hollow Crown 的改编同为 MIT；`gallery/fonts` 的字体不是 MIT（我们不用） |
| 引擎版本 | 工程标记 4.7，但实测 **4.5.1 可打开、可烘焙**；`.res` 能被本项目的 4.5.1 正常 `load()` |
| 体积 | addon 本体 581 文件 / 2.5 MB；烘焙资产按需取，单特效 13 KB–1.7 MB |
| 与现有管线冲突 | 无。烘焙产物就是 PNG + `SpriteFrames`，现有 `AnimatedSprite2D` 可直接播 |

### 9.2 两种接法

**A（推荐）只取烘焙资产，不装 addon**

```text
pixelfx CLI（一次性，外部 clone）
  → assets/sprites/fx/pixelfx/<category>/<name>.png + .json + .res
  → VfxPlayer(AnimatedSprite2D) 播 .res
```

- 零运行时依赖、不动 Godot 版本、不引 2.5 MB 插件
- 资产可进 LFS，和现有 `assets/sprites/fx/` 一致
- 缺点：不能运行时改参数（颜色/尺寸/seed），只能缩放 + 调色（shader）

**B 装 addon 运行时画**

- 能按需生成变体、瞄准方向、actor 联动
- 代价：581 个脚本、逐帧 CPU 绘制、跟着上游 4.7 演进
- 只有在我们需要“同一特效参数化出很多变体”时才值得

### 9.3 哪些分类能用

| 可用（纯特效） | 说明 |
|---|---|
| `projectiles/*` | 箭、魔法飞弹、激光、等离子、火箭（多带 `height` 参数） |
| `impacts/*` | 命中火花、暴击、格挡、处决闪光 |
| `explosions/*` | 小爆炸、等离子爆炸、手雷、烟幕 |
| `melee/*` | 剑斩、突刺、上挑、旋斩、鞭击 |
| `fire ice lightning arcane holy shadow status nature weather` | 元素/状态/天气原型 |
| `ui pickups transitions` | 按钮、拾取、转场 |

**不建议直接用**：`moves/*`。  
它们是“整套角色动作”（身体 + 命中冻结 + 受击抖动），例如 `moves/fireball-throw` 是 205 帧 @30fps、356×244、内含角色姿态与 `act` 时序。我们的角色是 Rika 24 帧 64px，套不上。

但 `moves/*` 的 `act` 数据值得抄：`windup 0.42s / hit 1.41s / freeze 0.18s / shake 0.38 / push 3.4 / recovery 0`。  
这正好是 manifest 里 `release_frame` / `hit_frame` / 顿帧 / 击退 的参考值。

### 9.4 实测尺寸（30fps，画布为单帧原始尺寸）

| 特效 | 帧数 | 画布 | PNG + `.res` |
|---|---:|---|---:|
| `projectiles/arrow` | 18（loop） | 112×32 | 13 KB |
| `impacts/hit-spark` | 16 | 136×80 | 51 KB |
| `melee/sword-slash` | 24 | 136×104 | 141 KB |
| `impacts/shield-block` | 34 | 148×104 | 242 KB |
| `explosions/plasma-explosion` | 52 | 224×200 | 816 KB |
| `explosions/small-explosion` | 163 | 300×240 | 1.7 MB |

10 个样本合计约 6.2 MB（PNG 与 `.res` 各一份）。  
**建议按需烘焙**，一次只入库当前技能用到的 2–3 个；960 下画布超过 192 的要缩放或裁帧。

### 9.5 烘焙工具

`tools/art/bake_pixelfx.py`（本项目）：

```powershell
git clone --depth 1 https://github.com/winkidney/pixelfx-godot $env:TEMP\pixelfx-godot

# 看有哪些
python tools\art\bake_pixelfx.py --src $env:TEMP\pixelfx-godot --list projectiles

# 烘焙（默认输出 docs\_local\pixelfx，不入库；确认后再拷到 assets\sprites\fx）
python tools\art\bake_pixelfx.py --src $env:TEMP\pixelfx-godot ^
  projectiles/arrow impacts/hit-spark melee/sword-slash
```

- 默认用 `tools\godot\Godot_v4.5.1-stable_win64_console.exe`（`--godot` 可换 4.7）
- 输出 `.png`（精灵表）/ `.json`（帧时长、fps、pivot、act）/ `.res`（`SpriteFrames`）
- `.res` 直接 `AnimatedSprite2D.sprite_frames = load(...)`，`anim` 名为 `default`
- `--spriteframes` 才会出 `.res`；脚本已加

### 9.6 结论

- **先走 A**：烘焙 3–5 个原型（arrow / hit-spark / shield-block / sword-slash / plasma-explosion）入库，先在 `battle_960` 跑通 `VfxPlayer` + manifest 时序
- 不 clone 进仓库、不装 addon、不动 Godot 版本
- 等确实需要参数化变体（同特效换色/换形状/跟随骨骼）时再评估 B
- 本轮烘焙样本暂存 `docs/_local/pixelfx/`（gitignore），未入库
