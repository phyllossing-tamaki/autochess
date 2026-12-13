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
