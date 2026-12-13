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

## 4. params：本项目实际需要的操作

> “抽牌”只是 schema 讨论里的通用示例，**不是本项目的卡牌玩法**。  
> 本作是自走棋，没有手牌/牌库；等价操作应按实际系统命名。

| 操作 | 含义 | 依赖 |
|---|---|---|
| `shop_odds` | 本回合/本局某稀有度概率 +X% | 商店概率 modifier |
| `shop_refresh` | 免费刷新 / 额外刷新次数 | `RunState.shop` / 刷新按钮 |
| `shop_slots` | 临时增加商店槽位 | 商店 UI |
| `grant_random` | 从装备/遗物/道具/事件池随机获得 | 对应奖池 |
| `summon` | 战斗内召唤单位 | 战斗 EffectResolver |

例如：

```json
{"op":"shop_odds","rarity":"legend","delta":5}
{"op":"shop_refresh","count":1}
{"op":"grant_random","pool":"equipment","count":1}
```

### 当前行为

`MetaEffectResolver.apply()` 看到 `params` 但没有可执行 `stat` 时返回：

```json
{"ok": false, "reason": "params handler not implemented", "params": "..."}
```

不会静默成功，避免“表填了但系统没接”却以为生效。

### 建议接法：handler registry

```gdscript
meta.register_handler("shop_odds", _on_shop_odds)
meta.register_handler("shop_refresh", _on_shop_refresh)
meta.register_handler("grant_random", _on_grant_random)
```

- Resolver 只负责解析 `effect_id` / `params` / 来源 / charges
- 具体系统实现 handler
- 数据可以先填，系统未接时返回 `unsupported`，接上后自动生效

## 5. 测试

```bash
godot --headless --path . -s res://scripts/dev/test_meta_effect_resolver.gd   # 7/7
```

覆盖：金币 +200、金币 +10%、经验 +20、`on_round_start` + charges=2、params 未实现错误。
