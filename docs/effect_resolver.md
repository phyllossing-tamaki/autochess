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
| `ally_shape` | 按 `owner` 站位 + `params.shape` 选中同侧存活友军（默认不含自身；`include_self=true` 含自身；越界裁剪/去重；footprint 命中一次） |
| `enemy_shape` | 同上，目标为 `1 - owner.side` 的存活敌人（朝向仍按 `owner.side`：0 朝 +x、1 朝 -x） |

### 3.1 格位形状目标

- `params` 例：`{"shape":"adj4","include_self":false}`；形状库在 `scripts/battle/influence_shapes.gd`（`adj4/cross1/adj8/diag4/line_front1/line_front2/line_back1/line_back2/line_both1/line_both2/corner_2x2/row_adj1/row_adj2/col_adj1/col_adj2`）。
- `ctx` 可传 `bounds: Rect2i`（默认 `Rect2i(0,0,8,4)`）用于边界裁剪；`resolve_targets` 为静态方法，同时被场景准备阶段预览（`InfluenceAuras.preview/preview_at`）复用。
- 运行时批量应用：`EffectResolver.effect_row(effect_id)` 取行、`apply_row(row, source, targets)` 把已解析/去重的目标列表写进 modifier。
- 布阵锁定光环规则（开战结算一次、同 effect 同目标去重、来源死亡移除、不递归）见 `docs/adjacency_influence_rules.md`。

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
- 形状目标 `ally_shape` / `enemy_shape`（布局见 `InfluenceShapes`，`InfluenceAuras` 运行时 / `battle_960` 已接）
- 触发 attach/fire + charges（`battle_960` 已接 `sim.event_sink → fire` + `on_death` 移除光环来源；角色/装备 attach 尚未接）
- 羁绊：`SynergyCalculator.active()` → `effect_id` → `apply`（`test_synergy_effect` 4/4；`battle_960` 开战最小接线已接）

**下一步**

- `params` handler：`summon` / `shop_refresh` / `grant_random` / `shop_odds`
- `control` / `utility`
- meta 效果（金币、商店、经验）与 `RunState` 对接
- `ap` / `crit` / `res` / `move_speed` 等属性映射
- 接入 `battle_960` 左栏与战斗事件

### 8.1 护盾流 params（2026-12-23）

| 效果 | 写法 | 行为 |
|---|---|---|
| 重复给盾（单体/全体） | `kind=shield`，`params={"times":N}` | 每次应用给 `value` 护盾共 `N` 次（`times` 默认 1）；`target=self` / `ally_single` / `ally_all` / `ally_shape` 均可，总加盾 `value*N` |
| 盾转伤害 | `kind=damage`，`params={"handler":"shield_scaled_damage","pct":100}` | 伤害 = **owner 当前护盾** × `pct%`（默认 100）；走原 `take_damage`（先扣目标护盾再扣血）；**默认不消耗** owner 护盾；目标由 `target` 决定（如 `enemy_single` / `enemy_all`） |
| 盾转治疗 | `kind=heal`，`params={"handler":"shield_scaled_heal","pct":100}` | 治疗 = **owner 当前护盾** × `pct%`（默认 100），不超过 `max_hp`；默认不消耗护盾；目标由 `target` 决定（如 `ally_single` / `ally_all`） |
| 有盾时加成 | `kind=buff`，`params={"condition":"has_shield"}` | 仅 `unit.shield > 0` 时生效；盾破后属性还原、再获盾重新生效；可配 `stat=atk/def/atk_speed/amp/mana_regen` |
| 每 tick 回蓝 | `stat=mana_regen` | `BattleUnit` 新增 `mana_regen`（float，每 tick 0.1s 回蓝，小数部分累计到 `mana_regen_acc`，满 1 入账）；`BattleSim.step()` 先结算回蓝再执行行动 |

- 条件 modifier 刷新：`EffectResolver.refresh_conditions()`；`battle_960` 每 tick + 每个单位行动前调用（`sim.before_action`），`BattleSim.step()` 在回蓝前也会调用一次 `before_action`。
- 触发方式沿用 `attach`/`charges`：例如 `on_hurt` + `kind=shield` + `params.times=2`。

## 9. 测试

```bash
godot --headless --path . -s res://scripts/dev/test_effect_resolver.gd   # 32/32
godot --headless --path . -s res://scripts/dev/test_shield_flow.gd        # 护盾流 19/19
godot --headless --path . -s res://scripts/dev/test_synergy_effect.gd     # 4/4
godot --headless --path . -s res://scripts/dev/test_influence_auras.gd    # 形状/形状目标/光环去重/死亡/预览
godot --headless --path . -s res://scripts/dev/test_influence_runtime.gd  # battle_960 接线/结算还原
```
