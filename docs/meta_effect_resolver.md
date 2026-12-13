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

## 4. 未支持

- `params` handler：`draw`（抽牌）、`shop_odds`（改商店概率）当前返回明确 `unsupported`，等商店/牌库接口
- `level` 直接设置、免费刷新、锁定费用等
- 事件/遗物/福利的接入（等数据）

## 5. 测试

```bash
godot --headless --path . -s res://scripts/dev/test_meta_effect_resolver.gd   # 7/7
```

覆盖：金币 +200、金币 +10%、经验 +20、`on_round_start` + charges=2、params 未实现错误。
