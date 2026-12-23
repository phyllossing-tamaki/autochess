# 数据表 Schema（v1.2）

> 状态：**v1.2 冻结候选**（2026-12-13）
> 范围：`data/*.json` 的 12 张表 + 飞书对应子表
> 目标：1 月起批量填表时，**只填值，不再改列名/列含义**；代码、飞书、校验器共用同一套字段约定。
> v1.1 变更：`effects` 加 `params` / `duration_unit`；`synergies` 加 `tier*_effect_id`；`items.target/use_phase`、`relics/blessings.trigger` 枚举化；trigger 扩展元游戏事件。
> v1.2 变更：`characters` / `equipment` / `relics` 加 `charges`（触发次数；角色默认 1 = 每场一次，`-1` 无限）。
> v1.2 增补（2026-12-23，可选列/枚举，不破坏旧数据）：`effects.target` 增加 `ally_shape` / `enemy_shape`（形状参数走 `params`，见 §2.4）；`characters` 可选列 `aura_effect_id`（格位光环，ref → `effects.id`）。规则见 `docs/adjacency_influence_rules.md`。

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
| stat | `atk` `ap` `def` `hp` `crit` `amp` `res` `atk_speed` `move_speed` `mana` `gold` |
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
| skill_id | ref | 可选 | → `skills.id` |
| icon | string | 可选 | |
| tags / note | string | 可选 | |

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
| effect_id | ref | ✅ | → `effects.id`，可 `|` 组合 |
| icon | string | 可选 | |
| effect_zh | string | 可选 | 展示文本 |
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
| kind | string | ✅ | 事件分类 |
| effect_id | ref | ✅ | → `effects.id` |
| stage | string | 可选 | 出现阶段 |
| weight | int | 可选 | 权重 |
| effect_zh / en / ja | string | 可选 | 展示 |
| tags / note | string | 可选 | |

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
items.effect_id       → effects.id
relics.effect_id      → effects.id
events.effect_id      → effects.id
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

`node tools/feishu/check_headers.mjs`：**12 张表全部一致**（effects 20 / synergies 22 / equipment 19 / relics 15 / characters 22；v1.1 + v1.2 新列 + tier4/tier5 新列已补）。

> 2026-12-23：本地 `characters.json` 新增 `aura_effect_id`（23 列），**飞书 characters 表尚未加该列**（远端仍 22 列），`check_headers.mjs` 会报本地多 `aura_effect_id`，待飞书补列后恢复全绿。

| 表 | 列数 |
|---|---:|
| effects | 20 |
| equipment | 19 |
| items | 15 |
| relics | 15 |
| synergies | 22 |
| skills | 19 |
| blessings | 14 |
| occupations | 11 |
| events | 13 |
| characters | 22 |
| monsters | 17 |
| probabilities | 10 |

### 5.2 已填进度

| 表 | 已填/总行 |
|---|---:|
| effects | 8/8 |
| equipment | 6/42 |
| items | 0/10 |
| relics | 0/25 |
| synergies | 0/15 |
| skills | 0/46 |
| blessings | 0/10 |
| occupations | 0/10 |
| events | 1/50 |
| characters | 12/35 |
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

## 7. 变更流程

- v1 冻结后，**只允许新增可选字段**；改名/删除/改语义必须：
  1. 升版本（v1.1 / v2）；
  2. 同步飞书表头、`data/*.json`、`validate_data.gd`、本文档；
  3. 写迁移说明。
- 新字段必须在同一次提交里出现在：飞书表头 + 本地 JSON + 校验器 + 本文档。
- 数值改动不需要升版本，直接改 `effects.value` 或对应数值字段。
