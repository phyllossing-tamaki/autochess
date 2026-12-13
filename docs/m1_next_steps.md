# M1 下一步与待确认（2026-12-14）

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

## 3. 需要你确认的问题

### Q1. 羁绊效果作用范围

“2 骑士：全体 +10 护甲”和“2 骑士：骑士 +10 护甲”是两种设计：

- **A**：效果行 `target=ally_all` → 全体友军
- **B**：只对羁绊成员生效 → 需要 `trait_members` target 或调用方只传成员

当前 `EffectTarget` 没有 `trait_members`。  
建议：如果 15 个羁绊里既有“全体”又有“本羁绊”，加一个 `trait_members` target；否则统一 `ally_all`。

### Q2. 羁绊在战斗中是否随死亡重算

- **A（推荐）**：准备/开战前算一次，战斗内不因单位死亡掉羁绊
- B：每次死亡重算（会出现“骑士死了，其它人护甲突然掉”）

### Q3. `charges` 在角色行上指什么

- 装备/遗物：每次触发消耗 1，清楚
- 角色行：是“技能释放次数”“被动触发次数”还是别的？
- 需要确认后，skill/character 系统才能正确 attach

### Q4. Meta 触发时机

上表 P1 的时机是否按“成功后触发”处理？特别是：

- `on_buy`：扣钱后 vs 加卡后
- `on_sell`：加钱后
- `on_round_start`：收入结算前 vs 后

### Q5. 15 个羁绊数据谁来填

- A：你明天填飞书，我这边先接“空数据也能跑”的 UI/逻辑
- B：我先填 15 条占位（名字/2/4/6 + 占位 effect），你后面替换数值

建议 B 先把链路跑通，避免代码等数据。

## 4. 可暂缓

- `ap / crit / res / move_speed` 属性映射（BattleUnit 暂无字段）
- 护盾 HUD/血条显示
- `draw` / 牌库（已确认不做卡牌）
- `shop_odds` / `grant_random` handler（等商店/奖池接口）
