# 守誓 / 人族 / 叠生命 试玩说明

## 怎么开

- `--bd=oath`（不倒巨人阵容）：双击 `tools\godot\run_oath.bat`，或运行
  `tools\godot\Godot_v4.7-stable_win64_console.exe --path . -- --bd=oath`。
- `--bd=human`（人族联军阵容）：双击 `tools\godot\run_human.bat`，或运行
  `tools\godot\Godot_v4.7-stable_win64_console.exe --path . -- --bd=human`。
- `--bd=reroll`（2 星兽人盾卫进度）：双击 `tools\godot\run_reroll.bat`，或运行
  `tools\godot\Godot_v4.7-stable_win64_console.exe --path . -- --bd=reroll`。
- `oath`、`human` 默认怪物血攻 ×2.5（与亡者行军试玩相同），`reroll` 只有 2 名角色，默认 ×1；可在后面加 `--foe-scale=1` 调低难度，例如
  `tools\godot\run_oath.bat --foe-scale=1`。普通模式不加 `--bd=...`。

三个入口都会把等级/金币/测试阵容和装备放进背包（每种新装备 1 件、每种基础装备 2 件、深渊核心 1 个）；`oath`/`human` 为 7 级 999 金，`reroll` 为 2 级 300 金。

## 先看什么

1. **`--bd=oath`（不倒巨人）：**
   - 准备阶段：场上是骑士、圣骑士、兽人盾卫、巨熊战士、牧师、圣光主教；巨熊带守卫转+常青盾，圣骑士带巨像之心，兽人盾卫带祈愿圣杯+承誓盾。左上羁绊应为 4 人族、4 守卫。
   - 装备已改为通用：承誓盾、回誓剑、赴誓靴、不渝之誓不需要守卫羁绊，任何角色都能用；只有守誓王冠仍需 4 守卫。试玩入口的搭配仍然合理（承誓盾改为按最大生命给通用护盾，兽人盾卫带仍实用），不改阵容与装备。
   - 悬停左上「人族」：应列出当前生效的 4 项特长和数值。
   - 开战后：4 守卫档生效，双方守卫血条下都有一条细的誓言条（金色，满 40% 门槛反击时闪白）；4 守卫档才会出现，不是 4 守卫时不显示；只有守誓王冠受守卫档限制。
   - 战吼、圣骑士审判、常青盾等叠最大生命时，单位头顶飘绿色 `+N`，同一单位 0.5 秒内连续叠会合并成一个数字；右侧信息面板与右键单位弹窗在暂时叠了最大生命时显示 `+N`。
2. **`--bd=human`（人族联军）：**
   - 准备阶段：6 名人族（骑士、牧师、剑士、法师、猎手、圣骑士），左上「人族」应显示 6 人（最高 5 人档已激活）。
   - 悬停「人族」：会列出每名人族的特长与数值；5 人档下人族自己与非人族数值不同，会同时标出（例如骑士 +30 / 非人族 +22）。
   - 开战后只有 2 守卫（2 档），守卫血条下不应出现誓言条。
3. **`--bd=reroll`（赌 2 星兽人盾卫）：**
   - 准备阶段应为等级 2、金币 300、人口 2/5，场上有 2 张 2 星兽人盾卫（同名只算 1 个兽人羁绊人数）。
   - 可以刷新商店找第 3 张 2 星兽人盾卫；两只同名盾卫各自记录自己的永久生命，战后写回各自快照。
   - 若开战，两只盾卫都可战吼叠永久生命，用于观察低等级重刷进度。

## 验收截图

非 headless 运行 `scripts/dev/capture_oath_runtime.gd`，分别以 `--bd=oath`、`--bd=human`、`--bd=reroll` 采集，输出在 `docs/_local/oath_shots/`：

- 准备阶段：`oath_prepare.png`、`human_prepare.png`
- 羁绊悬停：`oath_synergy_hover.png`、`human_synergy_hover.png`
- 战斗中誓言条：`oath_battle_bar.png`；反击闪白：`oath_counter_flash.png`
- 叠生命 `+N`：`oath_stack_plus.png`、`oath_info_plus.png`、`human_battle_plus.png`
- reroll 准备阶段：`reroll_prepare.png`

## 已知未做 / 限制

- 装备/遗物/事件仍没有完整节点流程；`FORGE_ANYWHERE` 仍允许准备阶段直接锻造传说/神话，遗物没有从事件获得。
- 试玩入口默认给测试装备与深渊核心，不模拟真实商店养成；`reroll` 入口只给到 2 张 2 星盾卫的起点，第 3 张与升 3 级需手动刷/买经验。
- EQP_013 之后的新装备没有专属图标，沿用装备图集最后一格；没有新增图片素材。
- 只做了本次 960 界面内的提示、誓言条、飘字；没有配音/BGM 变化、教程引导或移动端适配。
