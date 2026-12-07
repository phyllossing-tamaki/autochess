# 攻速 → 动画播放速度（2026-12-07）

## 1. 原则

**逻辑主导，动画跟随。**

- 伤害、冷却、攻击间隔仍由 `BattleSim` 的 tick 决定；
- 动画只负责“看起来对”，不驱动伤害；
- 不同角色/装备改变 `atk_speed` 后，下一次攻击自动用新的播放速度。

## 2. 公式

```
clip     = frame_count / animation_fps      # 动画原始时长
interval = atk_speed * TICK_SECONDS         # 攻击间隔（tick=0.1s）
speed_scale = clamp(clip / interval, 0.5, 2.5)
```

| 情况 | speed_scale | 结果 |
|---|---|---|
| interval 更短（攻速快） | > 1 | 动画加速 |
| interval 更长（攻速慢） | < 1 | 动画放慢 |
| 超出 0.5–2.5 | 截断 | 避免抽搐/定格 |

- 攻击动画用 `atk_speed`；施法动画用 `cast_time`。
- 回 idle 时 `speed_scale = 1.0`，避免待机也被缩放。

## 3. 代码

| 文件 | 作用 |
|---|---|
| `scripts/battle/anim_timing.gd` | `AnimTiming.clip_seconds()` / `scale_for_interval()`，共享 clamps |
| `scripts/battle/unit_view.gd` | `UnitView` 播 attack/cast 时设置 `_sprite.speed_scale`；idle 重置 1.0 |
| `scripts/scenes/battle_960.gd` | `anim_mode` 的 `AnimatedSprite2D` 路径同样设置；`anim_debug` 打印 |

`UnitView` 新增 `@export var tick_seconds := 0.1`，与 960 战斗的 `TICK_SECONDS` 对齐。

## 4. 验证

场景：`scenes/battle/battle_960_speed.tscn`

- 两个游侠同款 24 帧攻击动画（1.5s）：
  - `SLOW_1.5s`：`atk_speed=15` → 间隔 1.50s → `speed=1.00`
  - `FAST_1.0s`：`atk_speed=10` → 间隔 1.00s → `speed=1.50`
- 日志：

```text
[anim] FAST_1.0s attack interval=1.00s speed=1.50
[anim] SLOW_1.5s attack interval=1.50s speed=1.00
```

- 截图/动图：`docs/rika-test/anim_speed_contact.png`、`anim_speed_1.5s_vs_1.0s.webp`
- `UnitView` 路径验证：`scenes/dev/battle_960_viewdebug.tscn`
  （paladin `atk_speed=8` → 0.8s 间隔、0.8s clip → `speed=1.00`）。

## 5. 装备/羁绊改攻速（已支持小数）

- `BattleUnit.atk_speed` / `atk_cd` 已改为 **float**；`atk_cd += atk_speed` 保留余量，
  7.7 tick 这种会平均落在 7/8 tick 上，不会取整丢失。
- 动画侧只读**最终** `atk_speed`，不关心来源；装备/羁绊在属性聚合层算完后写回即可。
- 百分比攻速按“每秒攻击次数”算，不是直接乘间隔：

```text
aps = base_aps * (1 + bonus_as)
interval = 1 / aps          # 等价于 base_interval / (1 + bonus_as)
```

### 5.1 +30% 攻速实时演示

场景：`scenes/battle/battle_960_equip.tscn`

- 两个游侠同款 24 帧攻击（1.5s），`atk_speed=15`；
- 第 3 秒给右侧 `AS+30%` 施加强化：

```text
[equip] AS+30% +30% AS: 15.000 -> 11.538 tick (1.500s -> 1.154s)
[anim] AS+30% attack interval=1.15s speed=1.30
```

- 左侧 `BASE` 保持 `1.50s / speed 1.00`；右侧变成 `1.15s / speed 1.30`。
- 截图/动图：`docs/rika-test/anim_equip_contact.png`、`anim_equip_1.3x.webp`。

## 6. 边界

1. `speed_scale` 是每节点属性，不要改共享 `SpriteFrames` 的 animation speed。
2. 切 idle/walk/hit/die 时重置 1.0。
3. interval 远大于 clip 时，动画会提前播完并停在最后一帧；这是预期（不做无限放慢）。
4. interval 远小于 clip 时会被 2.5× 截断；极快攻速建议换更短的攻击 clip，而不是继续加速。
5. 命中帧仍由 sim tick 决定；如果要“刀到才掉血”，需要另外做 hit_frame 延迟，不在本系统内。
