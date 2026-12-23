# 羁绊计算规则（v1）

> 2026-12-13 定案 · 代码：`scripts/run/synergy_calculator.gd` · 测试：`scripts/dev/test_synergy.gd`
> 数据：`data/characters.json`（race/class）+ `data/synergies.json`

## 1. 计数规则

- **只数棋盘**，备战席不参与。
- 同一 `character_id` 只计一次：`CH_001 ×3` = 1 个骑士。
- **2★ / 3★ 不改变 ID**，仍然只算 1 个；合成不会掉羁绊。
- 不同 ID、同 race/class 才累加：`CH_001 + CH_006` = 2 人类。
- 计数按羁绊的 `category` 分桶：
  - `种族` → 角色行的 `race`
  - `职业` → 角色行的 `class`

## 2. 档位

对每个羁绊行，从高到低检查：

```text
tier3_count / tier3_effect_id
tier2_count / tier2_effect_id
tier1_count / tier1_effect_id
```

取**满足的最高档**，只执行该档的 `tier*_effect_id`；不会同时叠 1/2/3 档。

## 3. 重算时机

- 上阵 / 下阵
- 三合一
- 开战前（战斗快照）
- 读档后

重算时先移除 `source = synergy:<SYN_ID>` 的旧 modifier，再按当前档位重新挂，避免越叠越多。

## 4. 效果执行

`SynergyCalculator` 只负责“哪些羁绊生效、对应哪条 effect_id”；实际数值由 `EffectResolver` 执行：

```text
棋盘单位 → SynergyCalculator.active() → effect_id
         → EffectResolver.apply(effect_id, source=synergy:SYN_xxx)
```

EffectResolver 已实现数值 modifier / 目标 / 时长 / DOT / 叠层，详见 `docs/effect_resolver.md`。

运行时接线（2026-12-23）：`battle_960` 开战 `_apply_battle_effects()` 先按 `SynergyCalculator.active()` 应用羁绊（`target=self` 只作用于命中该羁绊的成员），source=`synergy:<SYN_ID>`；同场先应用完羁绊再应用角色格位光环（source=`aura:<id>@x,y`）。战斗内不随死亡重算；结算前 `_end_battle_effects()` 还原，避免加成写入跨回合快照。格位光环规则见 `docs/adjacency_influence_rules.md`。

## 5. 数据要求

`synergies` 行的 `name_zh` 必须与 `characters` 的 `race` / `class` 完全一致，例如：

```text
SYN_HUMAN  name_zh=人类  category=种族  tier1_count=2  tier1_effect_id=EFF_HUMAN_2
SYN_KNIGHT name_zh=骑士  category=职业  tier1_count=2  tier1_effect_id=EFF_KNIGHT_2
```

`tier*_effect` 只用于 UI 文本；运行时读 `tier*_effect_id`（可 `A|B` 多效果）。

## 6. 测试

```bash
godot --headless --path . -s res://scripts/dev/test_synergy.gd
```

覆盖：重复 ID 只算 1、2★/3★ 不重复、不同 ID 累加、2/4 档、职业档、备战席不参与。
