# M1 下一步与待确认（2026-12-14）

> **2026-12-23 进展**：`battle_960` 已接 `EffectResolver` 运行时（开战应用羁绊最小接线 + 角色格位光环、`sim.event_sink→fire`、`on_death`、tick DOT、结算前还原）；见 `docs/adjacency_influence_rules.md`。仍待：装备/遗物/角色触发 attach、左栏动态羁绊 UI、元游戏 Meta 接线。

> 基线：M0 核心闭环完成；schema v1.2；`SynergyCalculator`、`EffectResolver`、`MetaEffectResolver`、BattleSim 事件、charges 列已完成。
> 参考：`docs/schedule_1_0_full.md`、`docs/handoff.md`、`docs/effect_resolver.md`、`docs/meta_effect_resolver.md`

## 1. 已完成的基础

| 模块 | 状态 |
|---|---|
| 回合闭环 | 准备→开战→结算→下一回合；存档读写 |
| 12 角色 / 商店 / 三合一 / 人口 | 完成（占位数据） |
| 羁绊计算 | 不同角色 ID 去重；只数棋盘；测试 10/10 |
| 战斗效果 | 数值 / 目标 / 时长 / DOT / shield / 触发 / charges；测试 29/29 |
| 元游戏效果 | 金币/经验/round 触发/charges；测试 7/7 |
| 战斗事件 | on_attack / on_cast / on_hurt / on_damage_dealt；测试 10/10 |
| schema | v1.2，飞书 12 表一致 |
| 数据 | 12 角色占位；羁绊/装备/遗物/道具/事件基本空 |

## 2. 下一步顺序（建议）

### P0：把 EffectResolver 接进 `battle_960`

1. 场景持有 `EffectResolver`（`DataLoader.table("effects")`）
2. `sim.event_sink → EffectResolver.fire`
3. `resolver.tick()` 每 tick；`on_battle_end()` 战斗结束；`on_round()` 结算
4. 上阵单位/装备的 `effect_id` + `charges` 在准备阶段 attach
5. 战斗开始前应用羁绊 tier effects
6. 左栏从静态 `SYNERGY_PAGE_NAMES` 换成 `SynergyCalculator.active()`

验收：至少一条羁绊（如 2 人类）在战斗中实际加属性；换档时旧 modifier 被移除。

### P1：把 MetaEffectResolver 接进 `RunState`

触发点建议：

| 事件 | 时机 |
|---|---|
| `on_round_start` | 结算后进入下一回合准备前 |
| `on_shop_refresh` | 付费/免费刷新成功后 |
| `on_buy` | 购买成功后（扣钱后） |
| `on_sell` | 出售成功后（加钱后） |
| `on_level_up` | `add_exp` 升级后 |
| `on_node_enter` | 节点系统接入后 |

验收：一条“每回合 +1 金”或“购买时 -10% 价格”的遗物能生效。

### P2：15 个羁绊数据 + tier effects

- 15 行 `synergies`：name/category/tier 数量/tier effect_id
- 对应 `effects`：每档一条或 `A|B` 组合
- 填完后再做左栏 UI/战斗接入验收

### P3：装备/道具/遗物/事件框架

- 装备：equip → attach effect_id + charges
- 道具：target/use_phase + apply
- 遗物/福利：meta trigger + charges
- 事件：node_enter + choices

## 3. 已确认 / 待确认

### Q1. 羁绊效果作用范围（已确认）

两种都有：

- “全体友军” → `target=ally_all`
- “只对本羁绊成员” → 需要新增 `trait_members` target

结论：**两种都保留**，实现时加 `trait_members`；`EffectTarget` / `DataEnums` / `EffectResolver` / schema 校验同步。

### Q2. 羁绊是否随死亡重算（已确认）

**不重算。** 准备/开战前算一次，战斗内单位死亡不影响已生效羁绊。

### Q3. `charges` 在角色行上（已确认：每场一次的被动/技能）

- 角色行 `charges` = 该角色绑定的**被动或技能**在每场战斗中的触发预算。
- 默认 **1**：每场战斗触发一次。
- `0` = 不触发；`-1` = 无限（仍受蓝量/触发条件限制）。
- **每场战斗开始重置**，不跨战斗累计。
- 当前按“一个角色一个被动或一个技能”处理；同一角色同时有被动和技能时，后续再拆字段。
- 装备：每场战斗重置；遗物 / 公司福利：整局不重置。

### Q4. Meta 触发时机（已确认：前钩子 / 后钩子）

拆成两套：

| 前钩子（动作前） | 后钩子（动作后） |
|---|---|
| `before_round_income` | `on_round_start` |
| `before_shop_refresh` | `on_shop_refresh` |
| `before_buy` | `on_buy` |
| `before_sell` | `on_sell` |
| — | `on_level_up` |
| — | `on_node_enter` |

用途：

- 价格/收入/退款修正走 `before_*`
- 奖励/计数/日志走 `on_*`
- 例如“购买 -10%”用 `before_buy`，“购买后 +1 金”用 `on_buy`

### Q5. 15 个羁绊数据（已确认）

你明天填写；我这边先做“空数据也能跑”的接入，不造占位数值。

## 4. 可暂缓

- `ap / crit / res / move_speed` 属性映射（BattleUnit 暂无字段）
- 护盾 HUD/血条显示
- `draw` / 牌库（已确认不做卡牌）
- `shop_odds` / `grant_random` handler（等商店/奖池接口）
