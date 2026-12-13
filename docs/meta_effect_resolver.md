# MetaEffectResolver（局外 / 元游戏效果）

> 2026-12-13 · 代码：`scripts/run/meta_effect_resolver.gd` · 测试：`scripts/dev/test_meta_effect_resolver.gd`
> 与战斗 `EffectResolver` 分开：这里只处理 RunState / 商店 / 经验 / 抽牌。

## 1. 职责

```text
effect_id → MetaEffectResolver → RunState.gold / exp / 商店参数
```

不涉及 BattleUnit、tick、护盾、DOT；战斗效果走 `docs/effect_resolver.md`。

## 2. 用法

```gdscript
var meta := MetaEffectResolver.new(DataLoader.table("effects"))
meta.apply("EFF_GOLD_200", "event:EVT_001", {"run": run})
meta.attach("EFF_GOLD_PER_TURN", "relic:REL_001", {"run": run}, 2)
meta.fire("on_round_start", {"run": run})
meta.remove_source("relic:REL_001")
```

## 3. 已支持

- `stat=gold`：`add / mul_flat / mul_pct / set`
- `stat=xp`：`add` / `set` / `mul_pct`
- `trigger` + `charges`（-1 无限，N 次递减）
- `remove_source` / `clear`

## 4. 未支持：params 里的 `draw` / `shop_odds`

### `draw`（抽牌）

```json
{"op":"draw","count":2}
```

意思是“抽 2 张牌”。它需要：

- 牌库/弃牌堆/手牌的数据结构
- 手牌上限、抽牌动画、洗牌与随机
- UI 展示

现在项目还没有牌库/手牌系统，`MetaEffectResolver` 只能识别参数，不能真正抽牌。

### `shop_odds`（改商店概率）

```json
{"op":"shop_odds","rarity":"legend","delta":5}
```

意思是“本回合传说概率 +5%”。它需要：

- 商店概率的临时 modifier 列表
- 与 `RunState.roll_shop_weighted()` / `data/probabilities.json` 的合并规则
- 持续时间（本回合/本局）、叠加上限、刷新后是否保留

现在概率表是静态数据，`RunState` 还没有“概率 modifier”接口，所以先不硬编码。

### 现在的行为

`apply()` 看到 `params` 但没有可执行的 `stat` 时返回：

```json
{"ok": false, "reason": "params handler not implemented", "params": "..."}
```

不会静默失败，方便发现“数据填了但系统没接”。

### 建议的接法

**A（推荐）：handler registry**

```gdscript
meta.register_handler("draw", _on_draw)
meta.register_handler("shop_odds", _on_shop_odds)
```

- resolver 只负责解析 `effect_id` / `params` / 来源 / charges
- 抽牌和商店概率由对应系统实现
- 数据可以先填，系统未接时返回 `unsupported`，接上后自动生效

**B：现在就写简化版**

- `draw` 往 `RunState.hand` 塞牌
- `shop_odds` 在 `RunState` 存一个临时修正，`roll_shop_weighted` 时叠加

缺点是牌库/商店规则还没定，容易返工。

**建议先 A**：等牌库/商店系统做出来，再注册 handler，不改数据、不改 resolver。

## 5. 测试

```bash
godot --headless --path . -s res://scripts/dev/test_meta_effect_resolver.gd   # 7/7
```

覆盖：金币 +200、金币 +10%、经验 +20、`on_round_start` + charges=2、params 未实现错误。
