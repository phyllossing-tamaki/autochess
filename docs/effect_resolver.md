# EffectResolver（战斗效果运行时）

> 2026-12-13 · 代码：`scripts/battle/effect_resolver.gd` · 测试：`scripts/dev/test_effect_resolver.gd`
> 数据：`data/effects.json`（v1.1：`duration_unit`、`params`）

## 1. 职责

把一条 `effect_id` 变成实际修改：

```text
effect_id → 目标解析 → kind 分派 → modifier / 伤害 / 治疗 / DOT
```

装备、遗物、道具、事件、技能、羁绊都只传 `effect_id`，不各写一套数值逻辑。

## 2. 用法

```gdscript
var r := EffectResolver.new(DataLoader.table("effects"))
r.apply("EFF_ATK_UP", "equipment:EQP_001", {
    "units": board_units,
    "owner": source_unit,
    "target": target_unit,   # 单目标时可省略
})
r.tick()          # 战斗每 tick
r.on_round()      # 局内回合结算
r.on_battle_end() # 战斗结束
r.remove_source("synergy:SYN_HUMAN")
```

`apply` 支持 `A|B` 多效果；返回每个效果的结果，便于 UI/测试排查。

## 3. 目标

| target | 结果 |
|---|---|
| `self` | owner（没有 owner 时用 ctx.target） |
| `ally_single` | ctx.target（同侧）或第一个存活友军 |
| `ally_all` | 全部存活友军 |
| `enemy_single` | ctx.target（异侧）或第一个存活敌人 |
| `enemy_all` | 全部存活敌人 |
| `lowest_hp_ally` | 血量最低的存活友军 |
| `highest_atk_enemy` | 攻击最高的存活敌人 |
| `all` | 全部单位 |

## 4. 数值

支持的 `stat`：`atk` / `def` / `hp`（max_hp）/ `amp` / `atk_speed`。

支持的 `op`：

```text
add       +value
mul_flat  ×value
mul_pct   ×(1 + value/100)
set       =value
```

内部保存 base 快照 + modifier 列表，每次变更从 base 重算，避免“加两次/减不干净”。

## 5. 时长

| duration_unit | 行为 |
|---|---|
| `tick` | `tick()` 每次 -1，归零移除 |
| `round` | `on_round()` 时移除 |
| `battle` | `on_battle_end()` 时移除 |
| `permanent` | 保留到 `remove_source` / `clear` |

`duration=-1` 用于 `permanent` / `battle`；`tick` / `round` 必须 ≥ 0。

## 6. 叠层

- `none`：同 source + effect + stat 替换
- `refresh`：替换并重置时长
- `stack`：层数 +1，封顶 `max_stack`，数值 = value × stacks

## 7. 触发

```gdscript
r.attach("EFF_ON_ATTACK", "equipment:EQP_001", unit, ctx, 2)  # charges=2
r.fire("on_attack", {"units": units, "target": enemy})
```

| trigger | 触发时机 |
|---|---|
| `on_attack` | 角色攻击一次（每次攻击动作 1 次，不按目标数）；在伤害前 |
| `on_cast` | 角色释放一次技能；在伤害前 |
| `on_hurt` | 受伤一次（每段伤害）；在伤害后 |
| `on_damage_dealt` | 每造成一段伤害（多段技能会多次触发）；在伤害后 |
| `on_death` / `on_kill` | 死亡 / 击杀 |
| `on_hit` | 旧值，建议改用 `on_damage_dealt` |

> **触发效果可以是任意 kind**：加攻、伤害、治疗、护盾、DOT 都行；  
> “攻击前/后”只决定时机，不限制效果类型。例如 `on_attack` 完全可以触发一次伤害。

- `charges = -1` 无限次；`charges = N` 每触发减 1，归零移除。
- `charges` 已加在 `characters / equipment / relics` 行；attach 时传该行的值。
- **角色行默认 `charges=1`：该角色的被动或技能每场战斗触发一次**；`0` 不触发，`-1` 无限（仍受蓝量/触发条件限制）。
- 重置：角色 / 装备每场战斗重置；遗物 / 公司福利整局不重置。
- BattleSim 的事件发射（攻击/施法/受伤/伤害）已接；当前 API + 单测已就绪。

## 8. 已支持 / 未支持

**已支持**

- `buff` / `debuff` 数值 modifier
- `damage` / `heal` / `shield`
- `dot`（tick 伤害）
- 来源移除、时长、叠层、目标选择
- 触发 attach/fire + charges
- 羁绊：`SynergyCalculator.active()` → `effect_id` → `apply`（`test_synergy_effect` 4/4）

**下一步**

- BattleSim 发射 `on_attack/on_cast/on_hurt/on_damage_dealt`
- `params` handler：`summon` / `shop_refresh` / `grant_random` / `shop_odds`
- `control` / `utility`
- meta 效果（金币、商店、经验）与 `RunState` 对接
- `ap` / `crit` / `res` / `move_speed` 等属性映射
- 接入 `battle_960` 左栏与战斗事件

## 9. 测试

```bash
godot --headless --path . -s res://scripts/dev/test_effect_resolver.gd   # 29/29
godot --headless --path . -s res://scripts/dev/test_synergy_effect.gd     # 4/4
```
