# 角色格位影响（相邻格光环）规则与 MVP 实现

> 日期：2026-12-23 · 状态：MVP 闭环已通（10 个占位角色；数值均为占位，待试玩/平衡）
> 分析来源：`docs/adjacency_influence_design_analysis.md`
> 代码：`scripts/battle/influence_shapes.gd`、`scripts/battle/influence_auras.gd`、`scripts/battle/effect_resolver.gd`、`scripts/battle/battle_sim.gd`、`scripts/scenes/battle_960.gd`
> 测试：`scripts/dev/test_influence_auras.gd`、`scripts/dev/test_influence_runtime.gd`

## 1. 规则口径（MVP）

1. **对象**：默认仅我方友军 `target=ally_shape`；预留 `target=enemy_shape`（解析/运行时已支持，首批数据不使用）。
2. **时机（布阵锁定型）**：准备阶段按当前站位预览；开战时按棋盘站位结算一次；战斗中单位移动**不改变**已生效目标。
3. **来源死亡**：光环来源单位死亡时（`BattleSim` 发射 `on_death`，`battle_960` 接到 `InfluenceAuras.on_unit_died`），移除该来源的全部光环 modifier；战斗内**不重算/不补位**其他来源（首个命中的来源失效后，同 effect 的其他同角色来源不会接手；后续如需再评估）。
4. **是否含自己**：默认不含自身；`effects.params.include_self=true` 时包含来源自身。
5. **重叠/叠加**：
   - 同一 `effect_id` 对同一目标**只生效一次**（同角色多份、不同角色共用同一 effect_id 都不重复叠；按单位数组顺序先到先得）。
   - 不同 `effect_id` 的光环可叠加（走 `EffectResolver` 的 modifier 列表；同 `stat` 可累加）。
   - **不递归触发**：被光环加成的角色，其光环形状/目标/数值不会因此改变（形状/星级只由数据与站位决定）。
   - 每个角色行只有一个 `aura_effect_id`（可用 `|` 组合多条，但每条都必须 `target=ally_shape/enemy_shape`）。
6. **星级**：1★ / 2★ / 3★ **不改变**影响形状与目标；当前占位数值也不随星级缩放。
7. **占位**：角色仍占 1 格（不改 `footprint`；Boss 等 2×2 仅作为“被覆盖目标”判定：任一占位格落入影响格即命中一次并去重）。
8. **朝向/裁剪**：影响格偏移相对来源左上格 `(x, y)`；`side=0`（玩家）朝 `+x`（右），`side=1` 镜像 x；超出 8×4 棋盘的格子忽略；格子与目标均去重。
9. **来源命名**：`aura:<角色id>@<x>,<y>`（开战站位唯一）；羁绊为 `synergy:<SYN_ID>`。

## 2. 数据与校验

- `effects.target` 新增枚举：`ally_shape`、`enemy_shape`（`DataEnums.EffectTarget` / `EFFECT_TARGET` 已加）。
- 形状参数放现有 `effects.params`（JSON 字符串）：

```json
{"shape":"adj4","include_self":false}
```

- `characters` 新增可选列 `aura_effect_id`（ref → `effects.id`；空 = 无光环）。`validate_data` 规则：
  - `aura_effect_id` 引用必须存在（`|` 组合逐个检查）；
  - 被引用 effect 的 `target` 必须是 `ally_shape` / `enemy_shape`；
  - `target=ally_shape/enemy_shape` 的 effect 必须有 `params` 且 `params.shape` 在形状库白名单内；`include_self` 若填必须是布尔值。
- 飞书：本地 `data/characters.json` 已加 `aura_effect_id` 列（37 行均带该 key，其中 10 行非空）；**飞书远端 characters 表尚未加列/同步**，需人工补列后 `node tools/feishu/check_headers.mjs` 才会全绿（见 §7）。

## 3. 形状库（`InfluenceShapes`）

| shape | 格子（相对来源） | 说明 |
|---|---|---|
| `adj4` / `cross1` | 上下左右 4 格 | 四邻 / 十字 1 格半径（别名同形状） |
| `adj8` | 周围 8 格 | 八邻（含斜角） |
| `diag4` | 4 个斜角 | 斜角四邻 |
| `line_front1` / `line_front2` | `+1` / `+1,+2`（x） | 身前 1 / 2 格 |
| `line_back1` / `line_back2` | `-1` / `-1,-2`（x） | 身后 1 / 2 格 |
| `line_both1` / `line_both2` | 前后各 1 / 2 格 | 前后直线 |
| `corner_2x2` | `(1,0),(0,1),(1,1)` | 2×2 角块 3 格（含自身时 4 格） |
| `row_adj1` / `row_adj2` | 同行左右 1 / 2 格 | 同行相邻 |
| `col_adj1` / `col_adj2` | 同列上下 1 / 2 格 | 同列相邻 |

- `side=1` 自动镜像 x；`include_self=true` 追加 `(0,0)`；`bounds` 默认 `Rect2i(0,0,8,4)`。

## 4. 首批占位角色（10 个，全部为占位效果）

| 角色 | 形状 | include_self | 占位效果 | effect_id |
|---|---|---:|---|---|
| CH_001 骑士 | `adj4` | 否 | 相邻友军防御 +3 | `EFF_AURA_KNIGHT` |
| CH_002 游侠 | `col_adj1` | 否 | 同列相邻友军伤害 +4% | `EFF_AURA_RANGER` |
| CH_003 法师 | `line_front2` | 否 | 前方直线 2 格内友军伤害 +4% | `EFF_AURA_MAGE` |
| CH_004 盗贼 | `line_back1` | 否 | 身后 1 格友军攻击 +4 | `EFF_AURA_ROGUE` |
| CH_005 战士 | `corner_2x2` | 否 | 2×2 角块内友军攻击 +3 | `EFF_AURA_WARRIOR` |
| CH_006 圣骑士 | `adj8` | 否 | 周围 8 格友军生命 +20 | `EFF_AURA_PALADIN` |
| CH_007 牧师 | `line_front1` | 否 | 身前 1 格友军攻击 +4 | `EFF_AURA_PRIEST` |
| CH_008 术士 | `diag4` | 否 | 斜角四邻友军伤害 +4% | `EFF_AURA_WARLOCK` |
| CH_010 骷髅兵 | `cross1` | 否 | 十字相邻友军攻击 +3 | `EFF_AURA_SKELETON` |
| CH_012 腐化史莱姆 | `adj4` | 是 | 四邻友军与自身生命 +20 | `EFF_AURA_SLIME` |

其余 27 个角色 `aura_effect_id=""`（未配置）。效果均 `kind=buff` / `trigger=passive` / `duration=-1` / `duration_unit=battle` / `stack_mode=none`。

## 5. 运行时接线（`battle_960`）

- `_start()`：每回合重建 `EffectResolver`（`DataLoader.table("effects")`）与 `InfluenceAuras`，`sim.event_sink = _on_sim_event`。
- `_on_start_battle()`：`RunState.begin_battle()` 成功后 `_apply_battle_effects()`：
  1. **羁绊最小接线**：`SynergyCalculator.active(我方存活棋盘单位)` → 对每个命中档 `effect_id` 按 `synergy:<SYN_ID>` 调用 `EffectResolver.apply`（`target=self` 只作用于命中该羁绊的成员自身；其余用 `ally_all` 等原 target）。
  2. **角色光环**：`InfluenceAuras.apply_board(_units, characters, bounds)`，按站位解析 `ally_shape/enemy_shape`，同 `effect_id` 同目标去重后 `EffectResolver.apply_row`。
- `_on_tick()`：`sim.step()` 后 `_resolver.tick()`（DOT / tick 时长）；对比 tick 前后存活，处理 DOT 致死来源的 `on_unit_died`。
- `_on_sim_event(event, payload)`：转 `_resolver.fire(event, payload)`（触发型效果预留）；`on_death` 时对 `payload.owner` 调 `_auras.on_unit_died`。
- `_finish_battle()`：**先** `_end_battle_effects()`（移除全部光环 + `on_battle_end` + `clear`）**再** `_snapshot_player_board()`，避免把光环/羁绊加成写进跨回合快照；下一回合按基础属性满血重建。
- **布阵 UI（准备阶段）**：
  - 悬停/选中/拖动时 `_draw_aura_overlay()` 在棋盘格上画半透明高亮：来源格绿色描边，影响格青/橙填充，被覆盖目标外框；顶部说明条显示 `格位光环 / 落点预览 · 形状 → 覆盖 N 名友军：效果描述`。
  - 拖动商店/备战席单位到空棋盘格时预览落点（`preview_at` 用临时我方单位）；拖动棋盘单位时优先预览目标落点，否则回退原格。
  - 右侧信息面板显示当前查看单位的 `格位光环` 形状/覆盖人数/效果描述。
  - 无新美术、图标或动画，仅绘制矩形/文字。

## 6. 校验与测试

```bash
godot --headless --path . -s res://scripts/dev/validate_data.gd          # 0 错 7 警告（既有 EQP_040 废弃字段警告）
godot --headless --path . -s res://scripts/dev/test_influence_auras.gd   # 形状/解析/去重/星级/死亡/预览
godot --headless --path . -s res://scripts/dev/test_influence_runtime.gd # 场景接线：预览/开战/移动锁定/死亡/结算还原/羁绊（35 项）
godot --headless --path . -s res://scripts/dev/test_effect_resolver.gd   # 32/32（含 ally_shape/enemy_shape）
godot --headless --path . -s res://scripts/dev/test_battle_events.gd     # 含 on_death 击杀事件
godot --headless --path . -s res://scripts/dev/test_battle_round.gd
```

## 7. 待定 / 后续

- **飞书同步**：`characters` 表需新增 `aura_effect_id` 列（及中文说明）；`effects` 的 `target` 枚举说明/数据需补 `ally_shape`/`enemy_shape` 与 10 条占位效果；当前未改远端飞书。
- **37 角色全量**：仅 10 个占位角色配置；数值/形状待试玩与 `docs/current_synergy_allocation_analysis.md` 的平值失衡一起调。
- **死亡补位**：同 effect 多来源时不接手（布阵锁定 + 不重算）；如要“死一个仍有效”需记录覆盖来源集合，后续评估。
- **enemy_shape 数据**：解析/运行时已支持，暂无角色/怪物配置；怪物表未加 `aura_effect_id`（当前只有 characters 行走光环）。
- **触发/装备/遗物**：`battle_960` 已接 `event_sink → resolver.fire`，但角色 `charges`/装备/遗物 attach 仍未接；不在本次 MVP。
- **数值随星级**：当前星级不改形状也不缩放光环数值（规则 6 允许缩放数值，待定）。
- **模拟器**：`tools/sim/build_project_data.py` / `data_project.js` 未输出光环字段与站位模拟（MVP 不阻塞；如需要再扩展模拟器）。
- **UI 可选增强**：商店卡/备战席显示光环小标记、战斗中显示光环来源标记（分析报告 §2 可选）。
