# 交接（2026-12-07）

> **2026-12-23 护盾流基础（手写事件）**：`EffectResolver` 新增 `kind=shield` `params.times`（重复给盾）、`shield_scaled_damage` / `shield_scaled_heal`（按 owner 当前护盾 × pct%，默认不消耗盾）、`buff` `params.condition=has_shield`（盾>0 生效/盾破还原，`refresh_conditions()`）；`BattleUnit` + `BattleSim` 新增 `mana_regen`（每 tick 0.1s 回蓝，小数累计）；`battle_960` 接 `sim.before_action` 刷新条件；新测试 `test_shield_flow.gd` 19/19；`test_effect_resolver` 32、`test_battle_round` 16、`test_save_load` 22、`test_battle_events` 14、`test_influence_runtime` 35、`test_influence_auras` 54 全过；`docs/data_schema.md` / `docs/effect_resolver.md` 已更新。
> **2026-12-23 飞书同步 & Schema v1.3 冻结**：飞书 `characters` 补 `aura_effect_id`（37 行，10 个角色有值）、`effects` 补 10 条 `EFF_AURA_*`（共 63 行）；按 v1.3 加 `equipment.keyword` / `forge_from`（放在 V/W 列，避开 U 列遗留数据）和 `events.choices`（N 列）；`check_headers` 12 表全绿。本地 `data/equipment.json` / `events.json` 加空可选列，`DataEnums.keyword` / `event_kind`、`validate_data` 增加对应校验；`validate_data` 0 错 7 警告。`docs/data_schema.md` v1.3 冻结（含本地 `data/nodes.json` 规格）；BD 阶段 1 先做 **护盾** 关键词。
> **2026-12-23 格位光环 MVP（角色格位影响 / 相邻格光环）**：规则 `docs/adjacency_influence_rules.md`。新增 `scripts/battle/influence_shapes.gd`（`InfluenceShapes`：adj4/cross1/adj8/diag4/前后直线 1~2/2×2 角块/同行同列 1~2 等，镜像+裁剪+去重）、`scripts/battle/influence_auras.gd`（`InfluenceAuras`：预览/开战 `apply_board`/同 effect 同目标去重/来源死亡 `on_unit_died`）。`EffectResolver.resolve_targets` 新增 `ally_shape`/`enemy_shape`（params `{"shape","include_self"}`，静态可复用）+ `effect_row`/`apply_row`；`DataEnums.EffectTarget` 增两枚举；`BattleSim` 击杀增发 `on_death`（test_battle_events 14/14）。`battle_960` 正式接线：每回合建 `_resolver`/`_auras`、`sim.event_sink`、开战先羁绊（最小接线，`target=self` 只给命中成员）再光环、tick 跑 `resolver.tick()`、`on_death`/DOT 死亡移除来源光环、`_finish_battle` 先还原效果再存快照；准备阶段悬停/选中/拖动落点高亮影响格 + 顶部说明条 + 右侧面板光环文案（纯矩形绘制，无新美术）。数据：`effects.json` 新增 10 条占位 `EFF_AURA_*`（target=ally_shape，params 形状，duration -1/battle）；`characters.json` 37 行加 `aura_effect_id` 列，CH_001/002/003/004/005/006/007/008/010/012 挂占位光环（其余空）；`validate_data` 校验 refs/形状白名单/角色光环 target 并保持 0 错 7 警告（既有 EQP_040）；`docs/data_schema.md`/`effect_resolver.md`/`synergy_rules.md` 已更新。新测试 `test_influence_auras.gd` 54/54、`test_influence_runtime.gd` 35/35、`test_effect_resolver.gd` 32/32（补形状目标）、`test_battle_events.gd` 14/14（补 on_death），全部 dev 测试回归通过；960 截图核对高亮/文案。**待同步**：飞书 characters 表加 `aura_effect_id` 列 + 10 条 effects 占位行（当前未改远端，`check_headers` characters 会缺列）；`tools/sim/build_project_data.py` 未输出光环字段；其余 27 角色/数值平衡后续再铺。未提交 git。

> **2026-12-18 方案 A（初始人口 4 / 人口 = 等级 + 3）**：`Economy.POP_OFFSET=3` + `Economy.population_for_level()`；`RunState.population_cap() = level + 3`（Lv1=4、Lv2=5、Lv3=6、Lv4=7、Lv5=8、Lv6 常规 9、Lv7 彩蛋 10）。等级仍从 Lv1 起、商店概率/XP 曲线不变；初始 Lv1 4 人口。改动：economy.gd、run_state.gd、test_population（16项）、test_run_state、battle_960 注释；模拟器 rules 增 startPopulation/popOffset、app.js 人口上限用 popCap()、presets 12 套预设标注对应等级并补 7 人口预设（亡灵7 = Lv4）；文档 economy_values / economy_values_table / economy_table.json / schedule_1_0_full / tools/sim/README / analysis_start_pop4.md / current_synergy_allocation_analysis.md 已同步。

> **2026-12-18 更新**：35 棋 / 15 羁绊占位补全（8 种族 + 7 职业，2/3/4 档；详见 `docs/roster_synergy_pool_notes.md`）；卡池副本上限 `Economy.RARITY_COPIES = 20/15/12/9/9/9` + `RunState.card_pool`（按副本余量加权、未售退回、出售 1/3/9 退池、3★ 剩余清零、存档带 `card_pool`）；刷新 20→**25**（统一 `battle_960`：**每节点免费开 1 店**、手动刷新 25）；新增 `scripts/dev/test_card_pool.gd`；模拟器 `tools/sim/data_project.js` 已重生成（35 棋/15 羁绊/494 池/刷新 25/免费开店）。
>
> **2026-12-18 晚更新 2（档位结构，修正：仅起源羁绊）**：特殊档位只作用于 8 个常规**起源**（不含 2 个专属独立神话）：**人类 2/4/6、精灵 2/4/6、亡灵 3/5/7、兽人 1/2/3/4/5**；其余 4 起源自定为矮人 2/3、恶魔 1/2/3、野兽 2/3、元素 2；**7 职业全部回到 2/3/4**。为支撑人数，5 个占位角色改种族：CH_012 腐化史莱姆/CH_021 幽魂盾卫/CH_036 冥火术士 → 亡灵，CH_022 月影刺客/CH_030 翠羽游侠 → 精灵（CH_022 转回刺客）；种族人数 6/6/7/5/3/3/3/2，职业 6/6/6/5/4/4/4。`synergies.json` 保留 tier1~5 字段（22 列），`effects.json` 53 行（43 条常规档位 + 2 独立 + 8 其他）；飞书 3 表已同步且清掉 effects 旧尾行；`test_synergy` 22/22。
>
> **2026-12-18 晚更新 3（编辑器）**：模拟器 `?data=project` 右上角新增「角色羁绊表」抽屉，可直接编辑角色名称/起源/职业与起源/职业 5 档人数+效果文本，实时刷新商店/羁绊/矩阵并告警“顶档人数 > 成员数”；支持「下载补丁 JSON」与本地服务 `python tools/sim/edit_server.py`（http://127.0.0.1:8765/?data=project）点「保存到 data/」写回 `data/*.json` 并重生成 `data_project.js`；CLI 可用 `python tools/sim/apply_roster_patch.py roster_patch.json`。不会自动同步飞书。
>
> **2026-12-18 晚更新 4（阵容预设与分析）**：新增 `tools/sim/presets.js` 12 套阵容预设（模拟器顶栏「阵容预设」下拉直接载入棋盘）；新增 `tools/sim/analysis/analyze_current_synergies.js` 与报告 `docs/current_synergy_allocation_analysis.md`（当前起源档位/成员/成本/效果与 12 预设综合分；结论：8 起源全部 slack=0、亡灵 7 档需 Lv7 当前不可达、辅助4/兽人5/刺客4 等平值系明显强于精灵/法师/术士/恶魔等伤害%系、元素2 200金+50HP 明显偏弱）。
>
> **2026-12-18 晚更新**：稀有度改为 **普通8/优秀7/卓越7/英雄7/传说6/神话2 = 37 棋**（新增 CH_036 熔火术士 元素/术士/传说、CH_037 圣光主教 人类/辅助/英雄；总池 **484**）；**2 个神话改独立羁绊**（CH_034 元素圣灵 / CH_035 大贤者，race 用自身名、class=独立；SYN_016/017 各 1 档 `self` 效果 EFF_SYN_ELEMENTSPIRIT_1 / EFF_SYN_SAGE_1，不计入常规 8 种族/7 职业）；`test_synergy` 增至 15 项；模拟器 `data_project.js` 已重生成（37 棋 / 10 起源 × 8 职业 / 17 羁绊 / 484 池）；9 级方案评估见 `docs/analysis_9_levels.md`（结论：只延伸曲线无效；9B 线性或 9C 紧凑曲线 + 改升级目标才更好）。

> **2026-12-09 更新**：`RunState`（`scripts/run/run_state.gd`）与 `DragController`（`scripts/ui/drag_controller.gd`）已从 `battle_960.gd` 抽出；金币/等级/经验/血量/回合/连胜/备战席/商店卡集中在 `RunState`，按下/拖动/取消状态机在 `DragController`。1.0 全量排期见 `docs/schedule_1_0_full.md`（2027-12-09 发布，不裁内容）；经济口径冲突见 `docs/economy_values.md`。
>
> **2026-12-10 更新**：数值表已定版，策划案已同步：保险单=血量（3 份，失败 -1；失去全部保险后仍可继续通关，再失败 1 次才出局；无基础生命/无按敌人数量扣血）；基础 6 级/彩蛋 7 级；起始金币 50、每回合收入 100、利息每 100 金 +10 上限 50、刷新 20、每节点自动 20 经验、事件等效 200 金、经验 200/400/800/1600/2800、卡价 10~200、6 级神话 2%/7 级 5%；射程按角色定位（近战 1/短程 2/远程 3/超远程 4~5），不按稀有度。通关场上价值 ≥800 仅用于经济面板/模拟判断，不进入游戏。代码已迁移：`Economy` / `RunState` 使用定版值，`RunState.hp` 改为 `insurance`，`defeated` 单独标记。飞书表：https://my.feishu.cn/sheets/P6ZHsz7krhS7W2tHnkZczvxvn9b
> **2026-12-11 存档更新**：`RunState.to_dict/from_dict/save_to_file/load_from_file` 与 `BattleUnit.to_dict/from_dict` 已实现，含备战席/商店/棋盘快照/RNG；`test_save_load` 22/22。`data/effects|equipment|events` 占位补齐，`validate_data` 0 错 7 警告。
> **2026-12-13 Schema v1.1**：`effects` 加 `params` / `duration_unit`；`synergies` 加 `tier*_effect_id`；`items.target/use_phase`、`relics/blessings.trigger` 枚举化；`trigger` 扩展元游戏事件（`on_round_start` 等）；飞书 5 列已补，`check_headers` 通过。
> **2026-12-13 羁绊规则**：按不同 `character_id` 计数（重复/2★/3★ 只算 1 个），只数棋盘不数备战席；`SynergyCalculator` + `test_synergy` 10/10；详见 `docs/synergy_rules.md`。
> **2026-12-13 EffectResolver**：`scripts/battle/effect_resolver.gd` 已实现数值 modifier / 目标 / tick-round-battle-permanent 时长 / DOT / shield / 叠层 / 来源移除 / 触发 attach-fire-charges；`BattleUnit.shield` 已加，受伤先扣盾。`test_effect_resolver` 28/28，`test_synergy_effect` 4/4；详见 `docs/effect_resolver.md`。
> **2026-12-13 Meta/charges**：BattleSim 已发 `on_attack/on_cast/on_hurt/on_damage_dealt`（test_battle_events 10/10）；新增 `MetaEffectResolver`（金币/经验/round 触发/charges，7/7）；`characters/equipment/relics` 加 `charges`，飞书已补，`check_headers` 通过；详见 `docs/meta_effect_resolver.md`。
> **2026-12-14**：M1 下一步与待确认见 `docs/m1_next_steps.md`（battle_960 接 EffectResolver/事件/羁绊、RunState 接 MetaEffectResolver、15 羁绊数据、装备/遗物/道具/事件）。
> **2026-12-14 确认**：羁绊两种作用范围都保留（需加 `trait_members`）；战斗内不随死亡重算；15 个羁绊明天填；Q4 改前/后钩子（`before_buy/on_buy`、`before_round_income/on_round_start` 等）；`charges` 角色语义待确认。
> **2026-12-14 VFX**：技能动画方案见 `docs/skill_vfx_pipeline.md`（角色 cast 与 VFX 分层；Rika 24 帧 + Aseprite 特效；manifest 的 release/hit/socket；mage 火球试点）；§9 评估 pixelfx-godot（MIT，只烘 `SpriteFrames` 不入库 addon，工具 `tools/art/bake_pixelfx.py`）。
> 注：飞书「战斗设计规范」是工作表（观感/光感/射程/地块/Tick），不含经济口径，无需同步收入/经验。

> 新会话先读本页 + `docs/native_960_slice.md` + `docs/art_todo.md`。

## 1. 当前状态（已提交）

- **正式运行时 = 960×540**
  - `project.godot`：viewport `960×540`、窗口 `1920×1080`、`stretch=viewport` + `keep`、Nearest。
  - `scenes/main.tscn` → `scenes/battle/battle_960.tscn`。
  - 1920 的 `battle.tscn` / `battle.gd` 保留为历史对照，不再作为入口。
- **局内回合闭环（2026-12-11）**
  - `RunState` 增加 `Phase`（PREPARE/BATTLE/SETTLE/GAME_OVER）与 `settle_round()`：基础收入 100 + 利息（100/10/50）+ 事件 200 + 保险赔付 + 节点经验 20；`advance_round()` 进入下一回合。
  - `battle_960` 改为准备 → 开战（`开战`按钮）→ 结算遮罩 → 下一回合；移除战斗结束 2 秒自动重开。
  - 上阵单位在战斗结束时快照，下一回合按满血重建（`_player_board`）；商店每回合自动刷新（锁定除外）。
  - 新测试：`test_round_flow.gd` 36/36、`test_battle_round.gd` 16/16。
- **正式战斗阵容**
  - `battle_960.tscn` 已设 `anim_mode=true`：knight idle / ranger attack / mage cast。
  - 旧角色 `hero_sheet2_64`、`paladin_64`（UnitView）正式场景不再引用，标记废弃。
  - `assets/sprites/units/units64/` 的 12 个静帧保留给商店/备战席。
- **12 角色 + 概率商店（2026-12-11）**
  - `data/characters.json` 前 12 行（CH_001~CH_012）已填：名称/种族/职业/稀有度/价格/HP/ATK/DEF/攻速/射程/图标，均为 M0 占位，后续替换实际角色。
  - `data/probabilities.json` 7 行：按等级抽卡，6 级神话 2%、7 级 5%。
  - 商店从 `DataLoader` 构建 12 角色池，按等级概率抽 5 张；12 个 units64 全部可购买/上阵。
  - 当前 12 个占位角色最高稀有度为英雄；传说/神话池为空，6 级的 18%/2% 会暂时回落到英雄，等后续角色补入后自动生效。
  - 三合一已实现：3 个同名同星（备战席/棋盘混排）→ 升 1 星，HP/ATK 按 1.8× / 2.8× 基础倍率；`test_merge.gd` 6/6。
  - 人口上限：上阵数受等级限制，HUD 显示「人口 X/Y」，买/拖上阵超限会被拦截并提示；`test_population.gd` 11/11。
  - 金币不足 / 满级 / 商店锁定 / 备战席满 会显示 2 秒提示；右键备战席单位可打开信息面板。
  - 正式场景初始只放 1 个骑士（符合 1 级 1 人口）；`battle_960_anim` / `boss` 演示场景用 `demo_lineup=true` 保留 3 角色。
- **数据 schema v1 草案（2026-12-11）**
  - `docs/data_schema.md`：12 张表字段/枚举/必填/引用；`effects` 统一承载数值效果，装备/遗物/道具/事件/技能只留 `effect_id` + 展示文本；多效果用 `|` 组合。
  - 内联 `stat_atk` 等与 `skills.param1/param2/scaling` 标记废弃（仅展示缓存），校验器给警告。
  - `validate_data.gd` 改为只校验已填行（占位行跳过），新增 effect_id 引用、概率合计、废弃字段警告；当前 19 错（6 装备缺 rarity/cost/effect_id + EVT_001 缺 effect_id）、7 警告（EQP_040 内联 stat_*）。
  - 飞书表头检查：`node tools/feishu/check_headers.mjs`，12 张表全部一致。
- **怪物不降采样**
  - 使用原始 `monster_stone_dragon.png` / `monster_hydra.png` / `monster_golem.png`（128/256）。
  - **Boss 占位（2026-12-07 拍板 2×2）**：`BattleUnit.footprint`（1/2/3）表示 N×N 格；
    龙 `2×2`、九头蛇 `2×2`、魔像 `1×1`。**碰撞 2×2、贴图 1:1 溢出（不缩放/不降采样）**。
  - 寻路：`BattleSim._choose_step()` 用 **BFS + 8 方向贪心回退**（见 `docs/pathfinding.md`）。
  - 表现：脚底 = 占位底边中点，阴影 `36×12 ×footprint`；`show_footprints=true` 画占位框。
  - 演示场景：`scenes/battle/battle_960_boss.tscn`（`pause_sim=true`，开局静止看占位）。
  - 已用本机 Godot **4.7.2** 实跑：`test_battle.gd` 17/17；截图
    `docs/rika-test/battle_960_boss_native.png` / `_2x.png`。
- **地图 960（4 张确认）**
  - `a2_12b` / `a2_14_checkpoint` / `a2_15_quarry` / `a2_16_fungal` 的 `*_960/`。
  - 固定管线：raw → PerfectPixel median → pad 480×270 → 量化 64 → NEAREST 2×；
    blur = 1920 blur LANCZOS。脚本 `tools/art/make_map_960.py`。
  - A2-12b 例外：PP 自动网格失败，用 1920 → 2×2 块中值。
- **攻速系统**
  - `BattleUnit.atk_speed` / `atk_cd` 为 float；`atk_cd += atk_speed` 保留小数余量。
  - 动画 `speed_scale = clamp(clip/interval, 0.5, 2.5)`，idle 重置 1.0。
  - 演示：`battle_960_speed.tscn`（1.5s→1.00×、1.0s→1.50×）、`battle_960_equip.tscn`（+30%→1.30×）。

## 2. 最近提交

```text
099838b test(battle): Godot 4.7.2 实跑 Boss 占位 + 引擎截图；魔像挪到第 1 行
1e984ae docs(handoff): 补 Boss 占位提交号
c0b664a feat(battle): Boss 2x2/3x3 footprint + 占位碰撞（原始怪物不降采样）
8176e8a feat(battle): 正式场景动画优先 + 怪物原始资产不降采样
79cffff feat(runtime): 正式运行时切到 960×540（窗口 2×，main→battle_960）
```

## 3. 已知问题 / 待做

1. **Boss HUD**：已完成（棋盘下方/备战席上方面板：名字 / 状态 / 血条 / `hp/max_hp`，仅 footprint ≥2）；剩余 buff/debuff 状态图标（数据未接）。
2. **寻路**：BFS + 8 方向已实现（2026-12-07），2×2 可绕行；3×3 若使用在 4 行棋盘仍无解（当前 Boss 已改 2×2），见 `docs/pathfinding.md`。
3. **12 单位迁入**：12 个 units64 已全部进入商店池/可上阵；正式场景初始仍只放 3 个动画角色，其余靠购买上阵。
4. **商店/UI 数据**：商店已接 `data/characters.json` + `data/probabilities.json`；羁绊/背包/伤害面板仍是占位。
5. **血条/HUD**：动画角色没有 UnitView 的 HUD；需要单独接。
6. **1920 旧资产清理**：hero_sheet2、怪物原图等逐步替换/归档。
7. **DOF**：960 当前没有；是否补待评估。
8. **工具外部路径**：`gen_anim3.py` / `plate_all_maps.py` 仍指向另一台机器的 ASF 仓库路径，不是项目根。
9. **本机 Godot 4.7.2（WinGet）已实跑**：`test_battle.gd` 17/17 通过；
   Boss 占位截图 `docs/rika-test/battle_960_boss_{native,2x}.png`；`battle_960.tscn` 连续 8 帧无报错。

## 4. 关键文件

- 运行时：`project.godot`、`scenes/main.tscn`、`scenes/battle/battle_960.tscn`、`scenes/battle/battle_960_boss.tscn`
- 战斗：`scripts/scenes/battle_960.gd`、`scripts/battle/{battle_sim,battle_unit,unit_view,anim_timing}.gd`
- 测试：`scripts/dev/test_battle.gd`（含 footprint/占位用例）
- 文档：`docs/native_960_slice.md`、`docs/anim_speed.md`、`docs/rika_web_animation.md`、`docs/art_todo.md`
- 地图：`tools/art/make_map_960.py`、`tools/art/perfect_pixel_tool.py`
- 动画：`tools/art/ingest_rika_web.py`、`assets/sprites/units/anim/`

## 5. 注意：WebP 会让上游 400

- 这个会话里贴过 `.webp`，上游模型（opencode-go / deepseek）报
  `[400102] The image or video format is not supported`。
- **不要在对话里 `read` `.webp`**；要发预览先转 PNG：
  `Image.open("x.webp").convert("RGB").save("x.png")`。
- 已把 `~/.config/opencode/opencode.json` 的 `media.image.max_base64_bytes` 设为 `500000`，
  新的读图会尽量重编码成 PNG/JPEG。

## 6. 新会话开场建议

```text
继续 960 正式运行时。先读 docs/handoff.md、docs/native_960_slice.md、docs/art_todo.md。
Boss 占位（2×2）和 Boss HUD（名字/状态/血条）已完成；下一步做 12 单位全量迁入或商店/备战席。
怪物仍用原始 128/256，不降采样。
```
