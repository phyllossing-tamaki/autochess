# 960 战斗：右侧伤害面板 + 右键单位信息（2026-12-07）

## 行为

### 右侧面板（默认）
- 默认显示 **我方伤害**；顶部两个页签可点：`我方` / `怪物`
- 每行：名字 + 本场总伤害 + 占比条，按伤害降序
- 顶部汇总：`总伤害 / DPS`（DPS = 总伤害 ÷ 已过战斗秒数）
- 死亡单位保留在列表里，灰显

### 右键单位信息
- 战斗阶段、准备阶段都可点
- **优先命中视觉身体**：从当前视图的脚底取身体矩形（宽 0.62 格、高 0.82 格，Boss 按 `footprint` 放大），
  所以以后做跑动插值、单位停在两格之间也能选中
- 兜底才用逻辑格子（`cell_rect`，Boss 2×2 一并覆盖）
- 两个单位重叠/交错时取身体中心最近的
- **点伤害行也能打开同一个弹窗**（不依赖单位位置）
- 弹窗内容：立绘、名字、阵营 · 星级 · id、HP/攻击/护甲/射程/攻速（次/秒）、本场造成/承受伤害、技能
- 关闭：右上角 ×、右键任意处、左键点面板外

## 数据

`BattleUnit` 新增：
```gdscript
var damage_dealt: int = 0
var damage_taken: int = 0
```

`BattleSim._attack()` / `_resolve_cast()` 扣血前后取差值记账，所有伤害来源统一统计。

## 文件

- `scripts/battle/battle_unit.gd`
- `scripts/battle/battle_sim.gd`
- `scripts/scenes/battle_960.gd`（面板绘制、页签点击、右键命中、弹窗）

## 调试 / 截图

- `@export var debug_info_id: String`：启动后自动打开某个单位的信息（如 `MON_001`）
- `@export var debug_damage_tab: int`：启动时选中的页签（0 我方 / 1 怪物）
- 测试场景：`scenes/dev/battle_960_info_test.tscn`、`scenes/dev/battle_960_dmg_test.tscn`
- 实跑截图：`docs/rika-test/battle_960_info_test_native.png` / `_2x.png`（伤害面板 + 石龙弹窗）
- 命中测试：`godot --headless --path . --script res://scripts/dev/test_hit_test.gd`
  （视觉命中 / 两格之间移动后命中 / 格子兜底 / 空白不命中 / 伤害行点击，7/7 通过）

## 已知 / 待办

- `data/characters|monsters|skills.json` 目前是空模板：名字回退到 `UNIT_NAMES` / `BOSS_NAMES`，技能显示“数据未接入（空模板）”
- 石龙 HUD 出现 `184/180`（超过上限），属于原有战斗结算/HUD 的 clamp 问题，与本次面板无关
- 下一步可加：伤害类型拆分（物理/技能）、DPS 滚动窗口、点击行选中单位
