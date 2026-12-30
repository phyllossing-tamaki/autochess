# 数据表 Schema（v1.3）

> 状态：**v1.3 冻结**（2026-12-23；v1.2 冻结候选 2026-12-13）
> 范围：`data/*.json` 的 12 张表 + 飞书对应子表 + 本地 `data/nodes.json`（不入飞书）
> 目标：1 月起批量填表时，**只填值，不再改列名/列含义**；代码、飞书、校验器共用同一套字段约定。
> v1.1 变更：`effects` 加 `params` / `duration_unit`；`synergies` 加 `tier*_effect_id`；`items.target/use_phase`、`relics/blessings.trigger` 枚举化；trigger 扩展元游戏事件。
> v1.2 变更：`characters` / `equipment` / `relics` 加 `charges`（触发次数；角色默认 1 = 每场一次，`-1` 无限）。
> v1.2 增补（2026-12-23，可选列/枚举，不破坏旧数据）：`effects.target` 增加 `ally_shape` / `enemy_shape`（形状参数走 `params`，见 §2.4）；`characters` 可选列 `aura_effect_id`（格位光环，ref → `effects.id`）。规则见 `docs/adjacency_influence_rules.md`。
> v1.3 冻结（2026-12-23，BD 内容层）：`characters.aura_effect_id` 已同步飞书；`equipment` 新增可选列 `keyword` / `forge_from`；`events` 新增可选列 `choices`，`kind` 收口为 `event_kind` 枚举（强化/交易/招募/风险/规则/奇遇/试炼）；关键词枚举 `DataEnums.keyword`（8 核心 + 2 候选）；节点表用本地 `data/nodes.json`（不入飞书 12 表，§3.13）。
> v1.3 护盾流补丁（2026-12-23）：`effects.stat` 支持 `mana_regen`（每 tick 回蓝）；`kind=shield` 支持 `params.times`（重复给盾次数）；`damage/heal` 支持 `params.handler=shield_scaled_damage/shield_scaled_heal`（按来源当前护盾 `pct`%，默认不消耗盾）；`buff` 支持 `params.condition=has_shield`（盾>0 动态生效）。详见 `docs/effect_resolver.md` §8。

## 0. 先澄清“8 表”

排期里写的“8 表”是简称，通常指角色/怪物/技能/羁绊/装备/遗物/道具/事件。仓库实际有 **12 张表**：

```text
characters   角色
monsters     怪物
skills       技能
synergies    羁绊
equipment    装备
relics       遗物
items        道具
events       事件
effects      效果字典（effect_id 指向这里）
probabilities 商店概率
blessings    公司福利
occupations  职业病
```

**v1 冻结覆盖全部 12 张。** 只冻 8 张会留下 `effects` / 概率 / 福利 / 职业病 的返工。

## 1. 通用约定

### 1.1 表头

- 飞书每个子表固定两行表头：
  - 第 1 行：英文 key（必须与 `data/<table>.json` 字段完全一致）
  - 第 2 行：中文说明（只给人看，不参与代码）
- 数据从第 3 行开始。
- 导出：`node tools/feishu/export.mjs`；表头检查：`node tools/feishu/check_headers.mjs`。

### 1.2 id 前缀

| 表 | 前缀 | 示例 |
|---|---|---|
| characters | `CH_` | `CH_001` |
| monsters | `MON_` | `MON_001` |
| skills | `SKL_` | `SKL_001` |
| synergies | `SYN_` | `SYN_001` |
| equipment | `EQP_` | `EQP_001` |
| relics | `REL_` | `REL_001` |
| items | `ITM_` | `ITM_001` |
| events | `EVT_` | `EVT_001` |
| effects | `EFF_` | `EFF_ATK_UP_5` |
| probabilities | `PRB_` | `PRB_1` |
| routes（本地） | `RTE_` | `RTE_1_05` |
| encounters（本地） | `ENC_` | `ENC_S1_C2` |
| clauses（本地） | `CLS_` | `CLS_002` |
| maps（本地） | `MAP_` | `MAP_CELLAR` |
| monster_skills（本地） | `MSK_` / `BSK_` | `MSK_SPORE` / `BSK_VENOM` |
| blessings | `CB_` | `CB_001` |
| occupations | `OCC_` | `OCC_01` |

### 1.3 占位行与“已填”

每张表都保留全部行（例如 35 角色、41 怪物），未开始填的行只有 `id`，可选 `note`/`tags`。

校验器只对“已开始填”的行做必填/枚举/引用检查：

- 角色/怪物/技能/装备/遗物/道具/事件/羁绊/福利/职业病：`name_zh` 或 `effect_id` 非空
- effects：`name_zh` / `kind` / `stat` / `params` 任一非空
- probabilities：`level` 非空

这样批量填表时不会因为“还没填到”产生几百条噪音。

### 1.4 效果统一走 `effect_id`

**所有可计算的数值效果都写成 `effects` 表的一行**；装备/遗物/道具/事件/技能/福利/职业病只存 `effect_id` + 展示文本。

- 一个条目需要多个效果时，`effect_id` 用 `|` 分隔：

```text
EFF_ATK_10|EFF_CRIT_5
```

- 校验器会逐个检查每个 token 是否存在。
- 展示文本（`effect_zh/en/ja`）只用于 UI，不参与结算。

### 1.5 内联数值字段

以下字段**废弃**，只允许作为 UI 展示缓存；实际效果必须走 `effect_id`：

- `equipment.stat_atk / stat_ap / stat_def / stat_hp / stat_mana / stat_mana_regen / mod_amp_pct`
- `skills.param1 / param2 / scaling`

校验器会对非空的内联字段给出**警告**（不阻塞），提醒改走效果表。

## 2. effects（效果字典）

`effects` 是 v1 的核心表。所有数值/触发/持续/叠层都放这里。

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `EFF_` 前缀，唯一 |
| name_zh | string | ✅ | 中文名 |
| name_en / name_ja | string | 可选 | 本地化 |
| kind | enum | ✅ | 效果类型 |
| target | enum | ✅ | 作用目标 |
| trigger | enum | ✅ | 触发时机 |
| stat / op / value | enum / enum / number | 条件 | 数值型 kind 必填；复杂效果可用 `params` 代替 |
| params | string(JSON) | 可选 | 复杂参数，如 `{"count":1,"unit":"MON_010"}` |
| duration | int | 可选 | 时长；`-1` = 永久/整场 |
| duration_unit | enum | 可选 | `tick` / `round` / `battle` / `permanent`，默认 `tick` |
| stack_mode | enum | 可选 | `none` / `refresh` / `stack` |
| max_stack | int | 可选 | 最大层数，默认 1 |
| desc_zh / en / ja | string | 可选 | 展示文本 |
| tags / note | string | 可选 | 分类/备注 |

### 2.1 枚举（与 `DataEnums` 一致）

| 字段 | 允许值 |
|---|---|
| kind | `buff` `debuff` `damage` `heal` `shield` `dot` `control` `summon` `utility` |
| target | `self` `ally_single` `ally_all` `enemy_single` `enemy_all` `lowest_hp_ally` `highest_atk_enemy` `all` `ally_shape` `enemy_shape` |
| trigger | `passive` `on_attack` `on_cast` `on_hit`（旧） `on_hurt` `on_damage_dealt` `on_death` `on_kill` `battle_start` `turn_start` `aura` `on_round_start` `on_shop_refresh` `on_buy` `on_sell` `on_level_up` `on_gold_gain` `on_node_enter` `before_round_income` `before_shop_refresh` `before_buy` `before_sell` |
| stat | `atk` `ap` `def` `hp` `crit` `amp` `res` `atk_speed` `move_speed` `mana` `mana_regen` `gold` |
| op | `add` `mul_flat` `mul_pct` `set` |
| stack_mode | `none` `refresh` `stack` |
| duration_unit | `tick` `round` `battle` `permanent` |

### 2.2 运算约定

| op | 含义 | 示例 |
|---|---|---|
| `add` | 加绝对值 | value=5 → +5 |
| `mul_flat` | 乘倍率 | value=1.2 → ×1.2 |
| `mul_pct` | 加百分比 | value=20 → +20% |
| `set` | 设为固定值 | value=100 → =100 |

> `duration_unit`：`tick` = 0.1 秒；`round` = 局内回合；`battle` = 整场战斗；`permanent` = 整局/永久。
> `-1` 只用于 `permanent` / `battle`；`tick` / `round` 必须 ≥ 0。
> 数值型效果继续用 `stat/op/value`；召唤/随机奖励/免费刷新/改商店等复杂效果用 `params`（JSON 对象）。

### 2.3 示例

```text
EFF_ATK_UP_5
  kind=buff target=self trigger=passive
  stat=atk op=add value=5 duration=-1 duration_unit=permanent stack_mode=none
```

```text
EFF_SUMMON_SKELETON
  kind=summon target=self trigger=on_cast
  params={"count":1,"unit":"MON_010"} duration=0 duration_unit=tick
```

```text
EQP_001 铁剑
  effect_id=EFF_ATK_UP_5
  effect_zh=攻击 +5
```

```text
EQP_007 双刃
  effect_id=EFF_ATK_10|EFF_CRIT_5
```

### 2.4 格位形状目标（`ally_shape` / `enemy_shape`）

- 用于“角色格位影响 / 相邻格光环”：按来源站位影响形状内友军（`ally_shape`，默认）或敌人（`enemy_shape`，预留）。
- 形状参数写在 `params`（JSON 对象字符串）：

```json
{"shape":"adj4","include_self":false}
```

- `shape` 必填，白名单见 `scripts/battle/influence_shapes.gd`（`adj4/cross1/adj8/diag4/line_front1/line_front2/line_back1/line_back2/line_both1/line_both2/corner_2x2/row_adj1/row_adj2/col_adj1/col_adj2`）；`include_self` 默认 `false`（必须为布尔）。
- 越界格按 8×4 棋盘裁剪、格子/目标去重；`side=0` 朝 `+x`，`side=1` 镜像；同 `effect_id` 对同目标只生效一次，角色星级不改形状。
- 校验：`target=ally_shape/enemy_shape` 必须有合法 `params.shape`；`characters.aura_effect_id` 引用的每个 effect 必须为这两种 target 之一。

```text
EFF_AURA_KNIGHT
  kind=buff target=ally_shape trigger=passive
  stat=def op=add value=3 duration=-1 duration_unit=battle
  params={"shape":"adj4","include_self":false}
```

### 2.5 关键词（BD 构筑主轴）

`DataEnums.keyword()` / `KEYWORD`，v1.3 冻结（8 核心 + 2 候选；阶段 1 先用 **灼烧 / 护盾 / 连击**）：

`灼烧`（burn）`护盾`（shield）`连击`（combo）`亡语`（deathrattle）`狂怒`（frenzy）`号令`（command）`过载`（overload）`猎杀`（hunt） + 候选 `易伤`（vulnerable）`续航`（sustain）。

用于 `equipment.keyword`（见 §3.4）与后续角色/事件/遗物标签；`|` 可组合多个关键词（预留）。

## 3. 各表字段

### 3.1 characters（角色）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `CH_` |
| name_zh | string | ✅ | 中文名 |
| name_en / name_ja | string | 可选 | 本地化 |
| race / class | string | 可选 | 羁绊标签（种族/职业） |
| rarity | enum | ✅ | 普通/优秀/卓越/英雄/传说/神话 |
| cost | int | ✅ | 10/20/30/50/100/200 |
| charges | int | 可选 | 每场战斗触发次数；默认 1（每场一次）；`0` 不触发，`-1` 无限；战斗开始重置 |
| hp / mana / atk / def / atk_speed / range | number | 可选* | 战斗前必填 |
| skill_id | ref | 可选 | → `skills.id` |
| aura_effect_id | ref | 可选 | → `effects.id`；格位光环（布阵锁定，默认仅我方 `ally_shape`；可 `\|` 组合，每条目标须为 `ally_shape`/`enemy_shape`）；空 = 无光环 |
| icon | string | 可选 | `units64/<icon>.png` |
| desc_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

\* 作为可上场角色时，`hp/atk/def/atk_speed/range` 必须填。

### 3.2 monsters（怪物）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `MON_` |
| name_zh | string | ✅ | 中文名 |
| name_en / name_ja | string | 可选 | |
| race / class | string | 可选 | |
| stage | int | 可选 | 1~3 阶段 |
| hp / mana / atk / def / atk_speed / range | number | 可选* | 战斗前必填 |
| skill_id | ref | 可选 | → `monster_skills.id`（怪物 `MSK_`、Boss `BSK_`，本地表，见 3.7.3） |
| icon | string | 可选 | `units64/<icon>.png`；`monster_` 开头的是 Boss 大图，在 `units/<icon>.png` |
| footprint | int | 可选 | 占几格宽高，不填是 1；Boss 是 2 |
| tags / note | string | 可选 | 精英怪的 `tags` 写 `精英`，Boss 写 `Boss`，召唤出来的写 `召唤` |

> 怪物的 `race` 写怪类（墓穴 / 兽穴 / 菌沼 / 石像 / 深渊），不算羁绊。MON_002、MON_004～023 已在本地填好，**飞书还是空的，导出会覆盖**。Boss 是 MON_002 九头蛇、MON_021 苔石巨像、MON_022 鼠群之母，MON_023 是她召来的窖鼠；MON_001、003 留给第 2、3 段，还没填。

### 3.3 skills（技能）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `SKL_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| type | enum | ✅ | `damage/heal/shield/aoe/dot/buff/debuff/control/summon/utility` |
| effect_id | ref | ✅ | → `effects.id`，可 `|` 组合 |
| target / range / max_mana / cast_time / cooldown | 可选 | | 技能元数据 |
| desc_zh / en / ja | string | 可选 | |
| ~~param1 / param2 / scaling~~ | — | 废弃 | 数值走 `effects` |
| tags / note | string | 可选 | |

### 3.4 equipment（装备）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `EQP_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| rarity | enum | ✅ | `基础/优质/传说/神话` |
| cost | int | ✅ | |
| charges | int | 可选 | 每场战斗触发次数；`-1` 无限；战斗开始重置 |
| keyword | enum | 可选 | 关键词（`DataEnums.keyword`：灼烧/护盾/连击/亡语/狂怒/号令/过载/猎杀/易伤/续航；`\|` 可组合，空=通用） |
| forge_from | string | 可选 | **只用来继承属性，不是配方**（2026-12-30 起；配方看 `GearRules`）。优质填 1 个基础装备 id，同时决定它属于哪种基础；传说填 2 个优质装备 id（`\|` 分隔） |
| category | enum | ✅ | 图鉴分类：`武器` / `防具` / `辅助`，77 件都要填 |
| school | enum | 优质、传说（不含转职）、神话必填 | 8 个流派之一，只在内部用，界面上写羁绊名；其他装备留空 |
| grant_trait | string | 转职必填 | `race:兽人` / `class:战士`，羁绊必须存在 |
| fuse_base | ref | 转职必填 | 和转职原型（`EQP_077`）融合的那种基础装备 id |
| effect_id | ref | ✅ | → `effects.id`，可 `|` 组合 |
| icon | string | 可选 | |
| effect_zh | string | 可选 | 展示文本；开头可以写属性，悬停说明里属性已单列的那段会自动省掉。游戏里全部文字见 `docs/text_review.md` |
| ~~stat_atk / stat_ap / stat_def / stat_hp / stat_mana / stat_mana_regen / mod_amp_pct~~ | — | 废弃 | 仅展示缓存 |
| tags / note | string | 可选 | |

### 3.5 relics（遗物）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `REL_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| rarity | enum | 可选 | 普通/优秀/卓越/英雄/传说/神话 |
| trigger | enum | 可选 | 同 `effects.trigger`（含元游戏触发） |
| effect_id | ref | ✅ | → `effects.id` |
| charges | int | 可选 | 整局触发次数；`-1` 无限；不随战斗重置 |
| icon / unlock | string | 可选 | |
| effect_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

### 3.6 items（道具）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `ITM_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| effect_id | ref | ✅ | → `effects.id` |
| target | enum | 可选 | `self` `ally_single` `ally_all` `enemy_single` `enemy_all` `lowest_hp_ally` `highest_atk_enemy` `board` `shop` `any` |
| use_phase | enum | 可选 | `prepare` `battle` `settle` `any` |
| icon / cost / stack | 可选 | | 使用方式元数据 |
| effect_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

### 3.7 events（事件）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `EVT_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| kind | enum | ✅ | 事件分类：`强化` `交易` `招募` `风险` `规则` `奇遇` `试炼`（`DataEnums.event_kind`） |
| effect_id | ref | ✅ | → `effects.id` |
| stage | string | 可选 | 出现阶段 |
| weight | int | 可选 | 权重 |
| choices | string(JSON) | ✅ | 选项数组，写法见下 |
| fits | string | ✅ | 和哪些羁绊有关，羁绊名用 `\|` 分隔；抽事件时优先抽已激活羁绊的 |
| cells | string | 可选 | 只在第几格到第几格出现，如 `2-5`；不写就哪一格都行 |
| effect_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

**`choices` 的字段**（读取、抽取、校验在 `scripts/run/run_events.gd`，`validate_data.gd` 会检查）：

| 字段 | 例子 | 说明 |
|---|---|---|
| `title` / `text` | 取走镰刀 / 付 40 金，得收魂镰 | 标题最多 5 个字；`text` 必须写出花费和得到的东西，和数据对不上会报错 |
| `cost_gold` / `cost_insurance` | 40 / 1 | 付出什么，可空 |
| `gain_equips` / `gain_relic` / `gain_gold` | `["EQP_013"]` / `REL_003` / 40 | 得到什么 |
| `gain_units` / `gain_star` | `["CH_039","CH_040"]` / 2 | 得 1 名角色，多于 1 名时由玩家挑；星级不填是 1 |
| `gain_race` + `gain_max_cost` | `亡灵` + 30 | 从这个种族、这个价钱以下的角色里抽 3 名，玩家挑 1 名；同一格每次抽的都一样 |
| `cost_unit` | true | 失去 1 名角色：20 金以上或 2 星以上，装备回背包，副本还牌池，最后 1 名不能献 |
| `cost_gear` | true | 用掉背包里 1 件基础装备（转职原型不算） |
| `remake` | `upgrade` / `swap` | 1 件基础变优质 / 1 件优质换另一件，都是 3 选 1；抽出的 3 件存档，反复看不变 |
| `unit_perm_hp` / `unit_star_up` | 60 / 30 | 指定的角色永久生命 +60 / 30 金以下的 1 星角色升 2 星（牌池再扣 2 张） |
| `unit_hp_cut` / `unit_silence` | 30 / true | 指定的角色开战生命 -30%（同一人最多叠到 90%）/ 不能放技能。只能选场上的；代价跟着他，**真的打过一场才清掉** |
| `foe_atk` / `foe_hp` / `team_hp_cut` / `fewer_units` | 10 / 15 / 20 / 1 | 下一场敌人攻击 +10%、敌人生命 +15%、全队开战生命 -20%、少上 1 人；同一项相加，打完一场清掉 |
| `bet` + `bet_sec` | `swift` + 12 | 赌约，做到了才给 `gain_equips`：`swift` 几秒内赢、`win` 打赢、`leader` 开战时装备最多的角色活到最后（不要求打赢） |
| `gain_pick` | `["EQP_001","EQP_003"]` | 只能和 `bet` 一起写：做到后再从里面选 1 件，不能跳过 |
| `sign_ledger` | true | 签下积分簿 |
| `todo` | `AB` | 还缺设计稿 6.3 的哪种新机制。带它的事件**整个不出现** |
| `leave` | true | “离开”，放在跳过按钮上 |

> `text` 里的写法是固定的（`RunEvents.TEXT_FORMS`、`TEXT_WORDS`），写错校验会提示该怎么写。加新字段要同时改：`CHOICE_KEYS`、`RunState.claim_event`、选不了的原因、卡片说明、存档校验。
>
> 存档：整队改动和赌约在 `next_fight`，单人代价在角色和棋盘快照的 `next_hp_cut` / `next_silence`，001 抽出的 3 件在 `event_rolls`；旧存档没有这些字段也能读。
>
> 每个选项都要有实际效果。事件的一句话介绍写在 `effect_zh`，会显示在选路卡上。`choices`、`fits`、`cells` 只在本地改过，飞书还是旧的，导出会覆盖。
>
> **2026-12-31 精简说明文字时，`synergies` 的 `tierN_effect`、`equipment` / `relics` 的 `effect_zh`、`skills` 的 `desc_zh` 也只改了本地**，导出前先按 `docs/text_review.md` 抄回飞书。

### 3.7.1 路线表与对手表（本地配置，不入飞书 12 表）

> 2026-12-29 落地，取代 2026-12-23 冻结、从未使用的 `data/nodes.json`。规则见 `docs/run_flow_design.md`，读取与校验在 `scripts/run/run_route.gd`；`validate_data.gd` 会检查。飞书导出不会覆盖这两张表。

**`data/routes.json`**：每行一格。

| 字段 | 例子 | 说明 |
|---|---|---|
| `id` | `RTE_1_05` | 前缀 `RTE_` |
| `stage` / `cell` | 1 / 5 | 第几段、第几格；一段内必须连续 |
| `pool` | `c` | 档次。前面拼上地图的 `pool` 才是 encounters 的批次（`cellar` + `c` = `cellar_c`）；每张图都要有这一批，里面不能有玩家角色，会打精英的还要写 `elite` |
| `power` | 0.9 | 本格强度，乘在对手生命和攻击上 |
| `win_gold` | 80 | 可选，不小于 0 的整数。这一格打赢战斗多给的金币；现在只有第 1～3 格填 80 |
| `slots` | `[{"type":"battle","tier":"normal"}]` | 每个选项一项。`type`：`battle` / `boss` / `shop`（装备商店，第 3 格起，每段最多 2 格）/ `rest`（休息处）/ `random`（开局时抽成普通、事件或精英）；事件只能由 `random` 抽出来，不能固定写；`forge` 是占位，填了会校验失败。`tier`：`normal` / `elite`（只能固定写在第 6 格，而且第 6 格必须正好 3 个）/ `boss`；`hard`（困难）已不用，只为读旧存档保留 |
| `slots[].event_pct` / `elite_pct` | 35 / 15 | 只能写在 `random` 上，0～100，加起来不超过 100，剩下的是普通战。精英第 3 格起才能有。同一格最多 1 个事件、1 个精英 |
| `slots[].group` | `early` | 只能写在 `random` 上。同名的几格一起保底：至少 1 个事件，至少 1 格全是战斗 |
| `slots[].shop_group` | `early` | 只能写在 `random` 上。同名的几个位置里随机挑 1 个变成装备商店 |
| `slots[].power` | 1.1 | 可选。只给这个选项用的强度，不填就用本格的 `power`；现在只有第 6 格的精英填了 |

**`data/encounters.json`**：每行一支队伍。

| 字段 | 例子 | 说明 |
|---|---|---|
| `id` / `name_zh` | `ENC_CELLAR_C2` / 裂齿兽穴 | 前缀 `ENC_`；`ENC_S1_*` 是换怪群以前的角色队伍，不再抽到，只为读旧存档保留，不能删；`ENC_CELLAR_BOSS1` 也一样，是没有技能的旧九头蛇 |
| `theme` | 兽穴 | 同一格的选项类别不重复；怪群写怪类，选路卡按它到地图表里挑痕迹 |
| `pool` | `cellar_c` | 所属批次 = 地图的 `pool` + 下划线 + 档次；Boss 队伍是 `cellar_boss`，Boss 写在第 1 名 |
| `adj` | 0.85 | 本队强度修正，和 `power` 相乘 |
| `elite` | `MON_018` | 精英战时由这名精英怪顶替第 1 名，星级照旧 |
| `leader` | 0 | 只有旧的角色队伍用：精英时第几个单位 +1 星（从 0 数）；-1 = 没有 |
| `units` | `[{"id":"CH_031","star":1}]` | `MON_` 的属性取自 monsters，其他取自 characters；写了 `stats` 就用自带属性（现在只有旧九头蛇）；`x`、`y` 不填则自动站位（4～7 列） |

### 3.7.2 条款表（本地配置，不入飞书）

**`data/clauses.json`**：每行一条条款，规则见 `docs/event_relic_clause_design.md` 第 8 节，抽取、开关和校验在 `scripts/run/run_clauses.gd`。

| 字段 | 例子 | 说明 |
|---|---|---|
| `id` / `name_zh` / `effect_zh` | `CLS_002` / 人寿险 | 前缀 `CLS_`；说明里必须写出 `params` 的每个数值，校验会查 |
| `key` | `life` | 对应哪段规则，8 个固定值，不能重复 |
| `kind` | `gold` / `battle` | 收钱还是帮打架 |
| `fits` | `["亡灵"]` | 羁绊名；已激活其中任意一个时，优先放第 1 张 |
| `need` / `need_any` | `{"术士": 3}` | 羁绊名和人数；要全部满足 / 满足任意一项，不满足就不出现，可空 |
| `sign_gold` | 50 | 签约金 |
| `params` | `{"per": 5, "cap": 30}` | 规则数值，都是正整数（百分比写 8 表示 8%，时间写秒） |

### 3.7.3 怪物技能表（本地配置，不入飞书）

**`data/monster_skills.json`**：每行一个技能，`MSK_` 是怪物技能（攒满法力放），`BSK_` 是 Boss 技能（按时间放）。规则在 `scripts/battle/rules/monster_rules.gd`，数值全部从这里读。

| 字段 | 例子 | 说明 |
|---|---|---|
| `id` / `name_zh` | `MSK_SPORE` / 孢子云 | 前缀 `MSK_` / `BSK_`；`DataLoader.get_skill()` 能直接取到 |
| `kind` | 群攻 | 群攻 / 单体 / 召唤 / 突袭 / 护盾 / 被动，只用来归类 |
| `params` | `{"delay_tick": 8, "radius": 1, "mult_pct": 100}` | 都是正整数；`_pct` 是百分比，`_tick` 是 0.1 秒。每个技能该有哪几项见 `MonsterRules.SKILL_PARAMS` |
| `desc_zh` | 锁定最近的敌人…… | 必须写出 `params` 的每个数值（`_tick` 写成“0.8 秒”），校验会查 |
| `more` | `BSK_REGROW` | 只有 Boss 的主技能写：第 2 个技能的编号。怪物表的 `skill_id` 只填主技能 |
| `tip_zh` | 分散站位…… | Boss 技能必填：说明面板里的“应对” |
| `preview_zh` | 第 3 口打…… | Boss 技能必填：准备阶段悬停时补一句，哪些目标要开打后才知道 |

Boss 技能的时间：`first_tick` 开战后第一次开始蓄力，`every_tick` 每隔多久一次，`charge_tick` 蓄多久才生效。

### 3.7.4 地图表（本地配置，不入飞书）

**`data/maps.json`**：每行一张地图，选取和校验在 `scripts/run/run_maps.gd`。加新图只要填这张表和对应的队伍，每段有几张就从几张里按种子抽。

| 字段 | 例子 | 说明 |
|---|---|---|
| `id` / `name_zh` / `intro_zh` | `MAP_CELLAR` / 积水地窖 | 前缀 `MAP_`；`intro_zh` 是进图过场的一句话 |
| `stage` | 1 | 属于第几段 |
| `pool` | `cellar` | 队伍批次的前缀，不能和别的图重复 |
| `themes` | `["菌沼","兽穴","墓穴"]` | 正好 3 类怪，这张图的怪群只能用这几类 |
| `elites` | `["MON_018",…]` | 正好 3 种精英怪 |
| `bosses` | `["ENC_CELLAR_HYDRA",…]` | 正好 3 支 Boss 队伍，按种子抽 1 支；**第 1 个也是旧存档的默认 Boss，不要换顺序** |
| `traces` | `{"菌沼":["…"]}` | 每类怪至少 2 句痕迹，不能写出怪名、队名、技能名 |
| `tint` | `c4dce4` | 战场背景的色调，灯火不染 |

### 3.8 synergies（羁绊）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `SYN_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| category | enum | ✅ | `种族` / `职业` |
| tier1_count / tier2_count / tier3_count / tier4_count / tier5_count | int | 可选 | 触发人数（档位数按数据驱动，最多 5 档；空串/缺省=无该档） |
| tier1_effect / tier2_effect / tier3_effect / tier4_effect / tier5_effect | string | 可选 | 展示文本 |
| tier1_effect_id / tier2_effect_id / tier3_effect_id / tier4_effect_id / tier5_effect_id | ref | 可选 | → `effects.id`，可 `|` 组合 |
| tags / note | string | 可选 | |

> 数值效果走 `tier*_effect_id`；`tier*_effect` 只给 UI 展示。

### 3.9 blessings（公司福利）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `CB_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| effect_id | ref | ✅ | → `effects.id` |
| rarity | enum | 可选 | |
| trigger | enum | 可选 | 同 `effects.trigger`（含元游戏触发） |
| stack | int | 可选 | |
| icon | string | 可选 | |
| effect_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

### 3.10 occupations（职业病）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `OCC_` |
| name_zh | string | ✅ | |
| name_en / name_ja | string | 可选 | |
| difficulty | int | ✅ | 1~10 |
| effect_id | ref | ✅ | → `effects.id` |
| effect_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

### 3.11 probabilities（商店概率）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | ✅ | `PRB_` |
| level | int | ✅ | 1~7 |
| shop_slots | int | 可选 | 1~12 |
| p_common / p_good / p_excellent / p_hero / p_legend / p_myth | int | 可选* | 六档合计必须 = 100 |
| note | string | 可选 | |

\* 已填概率时，六档必须齐全且合计 100。

## 4. 跨表引用

```text
equipment.effect_id   → effects.id
equipment.forge_from  → equipment.id（只继承属性；优质=1 个基础；传说=2 个优质，| 分隔）
equipment.fuse_base   → equipment.id（转职=1 个基础）
items.effect_id       → effects.id
relics.effect_id      → effects.id
events.effect_id      → effects.id
events.choices[].effect_id → effects.id（JSON 内，校验器检查）
skills.effect_id      → effects.id
blessings.effect_id   → effects.id
occupations.effect_id → effects.id
synergies.tier1_effect_id → effects.id
synergies.tier2_effect_id → effects.id
synergies.tier3_effect_id → effects.id
synergies.tier4_effect_id → effects.id
synergies.tier5_effect_id → effects.id

characters.skill_id   → skills.id
characters.aura_effect_id → effects.id
monsters.skill_id     → skills.id
```

- `effect_id` 支持 `A|B` 多效果组合。
- 引用不存在 → 校验失败。
- 不允许循环引用（effects 不再引用其他表）。

## 5. 当前状态（2026-12-13）

### 5.1 飞书表头

`node tools/feishu/check_headers.mjs`：**12 张表全部一致**（effects 20 / synergies 22 / equipment 21 / relics 15 / characters 23 / events 14；v1.1 + v1.2 + v1.3 新列已补）。

> 2026-12-23：飞书 `characters` 已补 `aura_effect_id`（23 列）并写入 10 个角色；飞书 `effects` 已补 10 条 `EFF_AURA_*`（共 63 行）；飞书 `equipment` 已补 `keyword` / `forge_from`（21 列），`events` 已补 `choices`（14 列）；`check_headers` 全绿。

| 表 | 列数 |
|---|---:|
| effects | 20 |
| equipment | 21 |
| items | 15 |
| relics | 15 |
| synergies | 22 |
| skills | 19 |
| blessings | 14 |
| occupations | 11 |
| events | 14 |
| characters | 23 |
| monsters | 17 |
| probabilities | 10 |

### 5.2 已填进度（2026-12-23）

| 表 | 已填/总行 |
|---|---:|
| effects | 63/63（含 10 条光环占位） |
| equipment | 6/42 |
| items | 0/10 |
| relics | 0/25 |
| synergies | 17/17（含 2 独立神话） |
| skills | 0/46 |
| blessings | 0/10 |
| occupations | 0/10 |
| events | 1/50 |
| characters | 37/37 |
| monsters | 0/41 |
| probabilities | 7/7 |

### 5.3 校验结果

`godot --headless --path . -s scripts/dev/validate_data.gd`：

```text
问题 0，警告 7
```

- `EQP_001~006` 已补 `rarity/cost/effect_id`（M1 占位，后续替换正式数值）
- `EVT_001` 已补 `effect_id=EFF_FORGE`（事件效果占位）
- 7 个警告：`EQP_040` 预填了内联 `stat_*`（不阻塞；后续迁移到 `effect_id`）

校验器现在只对已填行做必填/枚举/引用检查；0 错是 M1 的数据闸门。

## 6. v1.1 已定（2026-12-13）

1. `effects.stat/op/value`：数值型（buff/debuff/damage/heal/shield/dot）必填；`summon/utility/control` 可用 `params`（JSON 对象）。
2. `duration_unit`：`tick` / `round` / `battle` / `permanent`，默认 `tick`；`-1` 只用于 `permanent/battle`。
3. 羁绊档位效果走 `tier1_effect_id` ~ `tier5_effect_id`（支持最多 5 档，按 data 驱动），文本保留给 UI。
4. `items.target` / `use_phase` 使用枚举；`ItemTarget` 包含 `lowest_hp_ally` / `highest_atk_enemy` / `board` / `shop` / `any`。
5. `trigger` 统一枚举；`turn_start` = 战斗内回合开始，`on_round_start` = 局内每回合开始。
6. `effect_id` 多效果继续用 `|`；参数化组合以后再加 `effect_group`。
7. v1.2：`characters` / `equipment` / `relics` 加 `charges`（`-1` 无限）；运行时由 `EffectResolver.attach(..., charges)` / `MetaEffectResolver.attach(...)` 使用。
8. v1.3：`equipment.keyword`（`DataEnums.keyword`，8 核心 + 2 候选）与 `forge_from`（优质=1 基础；传说=2 优质）；`events.choices`（JSON 数组）与 `event_kind` 枚举；节点表 `data/nodes.json` 本地冻结（不入飞书）；`characters.aura_effect_id` 已上飞书。BD 阶段 1 先做 **护盾** 关键词。

## 7. 变更流程

- v1 冻结后，**只允许新增可选字段**；改名/删除/改语义必须：
  1. 升版本（v1.1 / v2）；
  2. 同步飞书表头、`data/*.json`、`validate_data.gd`、本文档；
  3. 写迁移说明。
- 新字段必须在同一次提交里出现在：飞书表头 + 本地 JSON + 校验器 + 本文档。
- 数值改动不需要升版本，直接改 `effects.value` 或对应数值字段。
