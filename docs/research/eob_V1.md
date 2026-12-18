# 《魔王终局》V1 模式拆解（独立模式）

> 分析对象：Steam 安装目录 `D:\steam\steamapps\common\魔王终局`（`EndOfBoss_Data\`，Unity 2021.3.18f1 / IL2CPP）。
> 方式：只读；未修改游戏目录，未向仓库复制任何素材，未提交 git。临时脚本与导出 PNG 位于 `C:\Users\honglin.huang\AppData\Local\Temp\opencode\v1_exports\`（及同目录 `v1_*` 文本）。
> 说明：下文把 **V1** 当作独立入口模式分析，不以“版本演进旧版”为前提；数据均来自 `Local\V1\` 文本、`resources.assets` 精灵、`globalgamemanagers.assets` 的 MonoScript 与 `global-metadata.dat`。查不到的写“未确认”。

---

## 结论摘要（给面板用）

- V1 是宝库防守+选牌肉鸽：冒险者倒计时盗钻，守钻清波；含普通/无尽/血战与3 Boss位。
- 规模最大：随从124、财宝148、敌人54、魔戒12、关键词33。
- 计时N+刷新术/消除术+财宝替换；亡灵、鱼人/触手、龙、树妖、恶魔、构造为主轴。
- 代码81个V1类型+333个卡牌脚本，状态机+事件总线；文本有跨模式残留。
- 美术31×31随从/敌人、18×18财宝，硬边低色数；魔戒仅UI图。

状态: 完成

---

## 1. 模式定位与入口玩法

### 1.1 定位

V1 是一个**以“守住宝库宝石”为目标的波次制自动战斗 + 招募/财宝构筑肉鸽**（不是卡牌流式关卡，也不是纯放置养成）：

- 棋盘上同时有玩家随从与“冒险者”（敌方单位）；玩家把随从放到棋盘，随从自动攻击；冒险者自带倒计时，倒计时结束会**偷走宝石/宝钻**（`BattlePlayerManager.hp` ↔ `BattleWaveManager.LostDiamondInWave`）。
- UI 教程文本直接说明规则：`点击进攻按钮，队伍中的随从将进入棋盘，并自动作战`、`在冒险者的倒计时结束前击败他们，否则宝钻将被偷走！`、`每次战斗后，可以进行一次招募`、`使用并消耗消除术，以消除你不需要的随从`、`在招募时使用并消耗刷新术，以获得更多选择`。
- 胜利/失败文案：`宝库安全了！`(WinGame) / `宝库被洗劫！`(LoseGame)；另有 `宝物失窃`、`冒险者已团灭`、`冒险者肃清`、`冒险者闯入！`、`精英冒险者入侵！`、`冒险者首领抵达！` 等战斗提示。
- 每次击败/清掉冒险者有概率掉落 `刷新术` 或 `消除术`，`提前击败必定有额外掉落`（UI 63）。

### 1.2 开局、结算与菜单入口

| 环节 | 证据（文本 / 代码） |
|---|---|
| 主菜单 | `UIText`：`开始游戏`、`继续`、`设置`、`图鉴`、`魔戒铸造`、`退出`；`MainMenu_Ring/MainMenu_MakeRing/UnlockNewRing`；`MainMenu_Start/Continue` |
| 选模式 | `GameMode` 枚举 = `NormalGame / UnlimitGame / BloodGame`；metadata 字符串有 `NormalModeSelectScript`、`UnlimitModeSelectScript`、`BloodModeSelectScript`、`DLC1SelectScript`、`SelectModeManager`、`btnBoss1/2/3`、`btnRingMaker`、`btnEndlessMagicItem`、`btnDLC1Left/Right` |
| 选 Boss/难度 | `ProcessText`：`1 巴巴托斯`、`2 弗兰肯斯坦`、`3 西王母`、`难度`、`已解锁下一等级难度：难度`、`冒险者生命值增加`、`强制获得财宝`；`GameProcessModel` 有 `BossList/Boss1Combo/Boss2Combo/Boss3Combo/MaxBoss*Combo/SelectedMode/SelectedRing/BloodMaxLv/BloodSelectLv/DLC1ModeOn/DLC1SkinOn`；`GameManager` 有 `Boss1TeammateData/Boss1MagicItemData/Boss2…` 与 `Path_Boss1/2/3`、`StageWaveBase.Boss1Data/Boss2Data/Boss3Data` |
| 战斗流程 | `BattleManager.Step` 枚举：`StageReady → PlayerOperate → ChessSetup → MagicItemReady → TeamReady → TeamRunning → TeamCountdown → TeamAfter → BuffRunning → EnemyCheck → EnemyCountdown → EnemyReady → EnemyRunning → EnemyAfter → RoundFinish → WaveFinish → Result → Pause` |
| 战中操作 | 招募/跳过/刷新（消耗刷新术）、消除随从（消耗消除术）、回收/点击财宝、选择奖励；`SelectionModifyModel` 维护刷新次数与品质概率修正 |
| 结算 | `Result`；失败 CG 枚举 `CGEnum`（DawrfKingLose/MageLose/SaintessLose/KnightLose/EndlessLose/NormalLose）；`SaveWin/SaveLose/SaveCombo/GetRewardNum` |
| 模式变体 | `UnlimitGame`（无尽/全面入侵，`enemyWave99` 字符串暗示可到 99 波）、`BloodGame`（血战，`BloodModeData/BloodModeItemBoss1-3/BloodModeRefresh`）；`DLC1`（魔物娘皮肤 + 45 个 `TemmateDLC1_` 随从 + 2 个 DLC 物品） |
| Boss 数确认度 | `ProcessText` 列 3 个 Boss 名，代码有 3 套槽位；但**V1 正式启用的 Boss 是 2 个还是 3 个、西王母是否属于后续/共享内容：未确认**（只读文本无法区分） |

> 归纳：V1 入口 = 主菜单「开始游戏」→ 选 Boss/难度（及普通/无尽/血战/DLC1 模式）→ 每波「进攻（自动战斗）→ 结算掉落 → 招募 + 回收财宝」循环。一局的总波次数、宝钻精确数值、棋盘格数具体常量：未确认（`Global` 有 `ChessBoardXLen/ChessBoardYLen` 与 `Path_Boss1..3` 等字段，但 IL2CPP 常量值未从 `GameAssembly.dll` 还原）。

---

## 2. 本地化表统计与核心内容

`Local\V1\` 共 80 个文件 = 8 张逻辑表 × 5 种语言（SimpleChinese/TraditionalChinese/English/Spanish/Russian）× (`*.txt` + `*.txt.meta`)。格式为 UTF-8 BOM 的 `id|||文本`。

| 表 | 条目数（行 / 逻辑项） | ID 规则 | 说明 |
|---|---:|---|---|
| `ChessText` | 248 行 = 124 名 + 124 效果 | 效果 ID = `10000 + 编号后缀`（少数 11xxx/12xxx/13xxx/20xxx 段） | 随从名 + 效果/技能 |
| `EnemyText` | 108 行 = 54 名 + 54 效果 | 同上（如 1035→10035、3056→13056） | 冒险者/敌人名 + 被动 |
| `ItemText` | 296 行 = 148 名 + 148 效果 | 1xxx→`k+10000`；3xxx→`10000+(k%1000)` | 财宝/遗物 |
| `KeywordText` | 33 | 枚举式编号 | 关键词名（含 4 系、近战/远程） |
| `KeywordText_Info` | 27 | 与 `KeywordText` 同 ID | 关键词解释；缺 1001–1006（近战/远程/四系）的说明行 |
| `ProcessText` | 7（3 名 + 4 文案） | 1–3、1001–1004 | Boss 名、难度/解锁/生命增加/强制财宝 |
| `RingText` | 24 = 12 名 + 12 效果 | `k+10000` | 魔戒（V1 独有表） |
| `UIText` | 99 | 1–95 与 101–104（缺 96–100） | 菜单/战斗提示/魔戒铸造/难度/皮肤 |

其他语言文件数量一致（如 `ItemText_Russian.txt` 29,372 B ≈ 中文 14,154 B 的 2 倍，本地化膨胀明显）。

### 2.1 随从（ChessText，124）

- ID 分段：`1–99`(26)、`101–125`(11)、`1xxx`(34)、`2xxx`(32)、`3xxx`(21)。分段与品质/批次的具体对应：未确认（`ChessQulity` 只有 Normal/Rare/Epic/Legendary/None 五档，不直接暴露在文本）。
- 命名覆盖：白骨/僵尸/幽灵/眼魔/触手系开篇（1 白骨猎犬、2 白骨剑士、4 僵尸、5 肿胀僵尸、7 触手、8 眼魔…），到 DLC/扩展段（1024 幽灵水手、1029 刺客、1042 风元素、1108 舞王僵尸、2046 幽灵船长、2098 怨灵、3066 白骨王、3069 地狱火、3071 暗影魔王、3120 蛙神等）。
- 效果模板：**70/124（56.5%）含 `[计时N]`**，N 分布 `{1:10, 2:24, 3:11, 4:9, 5:5, 6:2, 7:1, 8:5, 10:1, 13:1, 18:1}`；54 条无计时，靠被动（回合开始/相邻/被消除/每有 X 个同类）。
- 关键词出现条目数：重击 7、群攻 8、连击 4、毒雾 10、雷暴 8、灾祸 4、战吼 3、脆弱 3、加速 3、刷新术 5、消除术 3、波刃 6、暗影弹 6、死亡波 7、火球 9、血色箭 9；触发关系词：回合开始 7、每有 11、相邻 17、消除该随从 14、被消除时 7、变为 5、获得 1 个 11、招募 1。
- 代表例：
  - `1 白骨猎犬`：`获得稀有随从的概率提高1%`（纯经济/藏品型）。
  - `1024 幽灵水手`：`[计时2]释放1次[死亡波]`；`2046 幽灵船长`：`场上每有一个[幽灵水手]，该随从造成的伤害+6`；`4 幽灵船`（财宝）：`[计时2]对所有冒险者造成1点伤害，每个[幽灵船长]/[幽灵水手]使该伤害+8` → 经典的“召唤物 + 计数财宝”闭环。
  - `1035 狼人`：`[重击] [群攻]`；`2060 奇美拉`：`[计时2]随机释放1次[火球]并产生1层[毒雾]`。
  - `1109 鱼人智者`：`相邻的[鱼人]攻击时会[群攻]，且有60%的概率攻击力永久+1`。
  - `3120 蛙神`：`[蛙人]释放[波刃]时，[蛙神]对生命值最高的冒险者造成其最大生命值35%伤害`（族群终结器）。
  - 自残/消耗定位：`1011 劣魔`：`[计时4]攻击力永久-3`；`1044 幻影法杖`：`[计时3]消除该随从，释放[火球][暗影弹]和[血色箭]各1次`。

### 2.2 财宝/遗物（ItemText，148）

- ID 结构：`1–68 + 98–104`（71 个基础项）、`105–123`（19 个扩展/面具/诅咒项）、`1001–1020`（20 个偏“诅咒/特殊”项）、`1023/1024/1096/1097`（4 个仅名称）、`3069–3095`（27 个高阶/强化版）、`124–130`（7 个跨模式残留项，见下）。
- 配对情况：148 名 / 148 效果，按规则配成 **144 对**；**4 个名称无效果行**（1023 自动弩炮、1024 羽毛扫、1096 高血量、1097 金杯），**4 个效果行无名称**（10023 `[计时1]对一个敌方随从造成4点伤害，有50%的概率再次触发`、10024 `点击消除该财宝，获得6个[消除术]`、10096 `冒险者生命值增加`、10097 `冒险者掉落刷新术和消除术的概率大幅度降低，但可能出现特殊的财宝`）。
- 144 条可读效果中：**42 条含 `[计时N]`**（分布 `{1:13,2:10,3:6,4:4,5:4,6:3,8:1,18:1}`）、**13 条以“点击”触发**、2 条“冒险者盗宝时触发”、3 条“累计…”计数器、2 条“回合开始时”、8 条“每有…”、20 条含“随机”。
- 关键词引用（条目数）：重击 9、连击 6、群攻 5、波刃 5、暗影弹 7、死亡波 3、火球 5、血色箭 8、雷暴 7、毒雾 7、灾祸 5、战吼 2、脆弱 1、加速 3、刷新术 9、消除术 8。
- 跨模式残留（如实记录）：
  - `124 赤霄`、`125 战鼓`、`126 流星赶月`、`127 火铳`、`128 黑莲花`、`129 匹夫之怒`、`130 赶山鞭` 的效果文本引用 `流火/冲锋/神射/阴魂/气/山` 等 **V6 关键词**，V1 `KeywordText` 无这些词条；但 148 个同名 `XxxScript` 均存在，说明是共享/预留数据而非简单错行。
  - `119 基因窃取` 提到 `惊骇`，`120 电能榴弹` 提到 `能量/闪电`（均不在 V1 33 关键词内，更接近 V3 词汇）。
- 代表例：
  - 经济/操作类：`7 眼珠`“点击消除该财宝，获得6个刷新术”；`46 淘汰之刃`“点击消除该财宝，将场上所有普通品质的随从消除，并获得等量的刷新术”；`62 迷你黑洞`“`[计时5]`获得1个消除术”；`47 奥丁之眼`“招募随从时，有50%的概率会多出1个选项”。
  - 伤害/关键词强化类：`2 火球术纲要`“[火球]造成的伤害+3”；`20 拉莱耶教典`“[灾祸]和[血色箭]造成的伤害+5”；`66 暗影符文`“[暗影弹]击中时额外造成2次伤害”；`101 雷神之锤`“[雷暴]生效时，场上每有1个冒险者，便额外造成8点伤害”。
  - 种族/构筑桥：`48 黑化肥`“[树妖]、[古树妖]、[毒树妖]攻击时获得[群攻]”；`22 元素熔炉`“构造系随从攻击后，将其消除，累计消除3次后获得[混沌领主]，并消除该财宝”；`45 死灵术`“当1个自然系随从被消除时，获得1个相同品质的随机亡灵系随从”。
  - 偏“诅咒/特殊”的 1001–1020：`1001 治疗石`“`[计时4]`恢复所有冒险者1点生命值”；`1003 铁盾`“当随从[连击]、[重击]或[群攻]时，其有50%的概率造成的伤害-1”；`1013 孢子瓶`“`[计时2]`若场上的[寄生菇]数量不为2，则获得1个寄生菇”；也有正向的 `1018 镜像`“招募随从时，会额外获得1个该随从”、`1020 纠缠不休`“使用[消除术]消除1个随从时，有50%的概率获得1个同名随从”。这些项像挑战/负面池，但具体归属池：未确认。
  - 高阶 3xxx 段（效果 ID 10069–10095）是成组并行设计：`3069 全能魔杖`、`3076 火球术秘籍`“同一回合内，每枚[火球]的伤害递增10”、`3079 天启引擎`“每招募或获得3个随从，产生1层[灾祸]和[毒雾]”、`3082 远古拉莱耶教典`“[灾祸]和[血色箭]造成的伤害+14”、`3083 超级自动弩炮`、`3086 墙中魔王`。

### 2.3 敌人（EnemyText，54）

- 54 个冒险者：42 个普通/精英 + 3 个 `[首领]`（3032 矮人血领主、3038 大法师、3041 圣女）+ 3056 无尽制裁者（无尽 Boss）+ 军需官/战利品箱等特殊单位。
- 效果分布：`受到…` 26、`死亡时` 12、`回合开始时` 9、`首领` 3、`恢复` 8、`伤害-` 16、`伤害+` 2、`至多` 3、`减半` 4、`无` 6。
- 设计脉络：冒险者大多是**规则干扰器/肉盾**，不是纯数值怪。例：
  - 减伤/限制：`14 猎魔人`“每次受到的伤害至多为7”；`42/43/44 重盾兵/精锐重盾兵/重盾队长` 单次伤害≥60/40/30 则减半；`54 秩序碎片`/`55 秩序石`/`3056 无尽制裁者` 组合（场上存在秩序石/碎片时，无尽制裁者每次受到伤害至多为当前生命值1%）。
  - 亡语/续航：`39 奉献骑士`“死亡时，恢复场上所有冒险者10点生命值”；`57 军需官`“每提前1回合击杀该冒险者，便获得1个[战利品箱]”；`58 战利品箱`“该冒险者死亡时，获得1个[刷新术]或[消除术]；不会偷盗宝石和攻击”。
  - 干扰：`50 迷雾之剑`“该冒险者在场时，无法跳过招募随从阶段”；`52 破法之剑`“每回合开始时，删除1个[刷新术]和[消除术]”；`49 暗影之剑`“每回合开始时，场上所有随从攻击力永久-1”；`33 钢铁拒马`“不会偷盗宝石”。
  - 首领：`3032 矮人血领主`“`[首领]`，消除所有生命值低于50%的[血矮人]，并获取其剩余生命值”；`3038 大法师`“`[首领]`，每回合开始时，获得1个[魔法气泡]”；`3041 圣女`“`[首领]`，场上每有1个[奉献骑士]，受到的伤害-1”。

### 2.4 关键词（KeywordText 33 / KeywordText_Info 27）

关键词是 V1 的规则说明书，共 33 个词条：

| 类别 | 词条（ID 名） | 说明（来自 Info） |
|---|---|---|
| 计时/替换 | 0 计时、1 替换、2 替换奖励 | 计时：“经过{0}次战斗后，获得相应效果”；替换：“财宝数量已达上限，获得新财宝时需进行财宝替换”；替换奖励：“被替换的财宝将转化为若干刷新术” |
| 攻击/弹道 | 101 连击、102 波刃、201 暗影弹、202 死亡波、203 群攻、401 重击、402 火球、404 血色箭 | 连击=攻击后额外攻击一次（不可重复）；波刃=2 点近战飞弹，首次击中后弹向相邻；暗影弹=2 点远程飞弹；死亡波=3×3 区域 1 点伤害；群攻=同时打范围内所有冒险者；重击=攻击时 50% 使攻击力暂时翻倍；火球=3 点远程飞弹；血色箭=8 点远程飞弹 |
| 资源/元进程 | 301 刷新术、302 消除术、303 首领、405 灵魂碎片 | 刷新术=消耗后刷新招募选项；消除术=消耗后消除场上一名随从；首领=一次偷取 2 个宝石；灵魂碎片=累计解锁可穿戴魔戒 |
| 增伤印/资源计数 | 501 雷暴、502 毒雾、503 战吼、504 脆弱、505 灾祸、506 加速 | 雷暴=对随机目标及其周围造成 8 点伤害；毒雾=对所有场上敌人造成 2 点伤害；战吼=该回合所有随从普攻额外造成{0}；脆弱=该回合冒险者受到的任何伤害+{0}；灾祸=对随机冒险者造成其最大生命值 1/2 伤害；加速=使随从计时-1（不低于 0） |
| 特殊状态 | 204 封印、406 损伤、304 疯狂、305 偏斜、306 压制、307 审判 | 封印=无法攻击且能力无效化；损伤=达到 5 层该随从被消除；疯狂=冒险者 25% 概率双倍伤害；偏斜=使用封印术时波次越高失效率越高（最高 50%）；压制=重塑术至多恢复 2 点；审判=精英/首领冒险者攻击额外+1 |
| 攻击距离/种族 | 1001 近战攻击、1002 远程攻击、1003 亡灵系、1004 恶魔系、1005 自然系、1006 构造系 | 无 Info 行（只在卡面使用） |

> 注：`LifeTypeEnum` 实际有 `Human/Undead/Demon/Nature/Element/None`，而关键词写的是“构造系”；`Global`、敌人文本还出现“元素随从”说法，`元素/构造` 的准确映射：未确认（文本层面按原文两词并存）。

### 2.5 魔戒（RingText，12）

`灵魂碎片` → `魔戒铸造`（Scene_RingMaker、RingMakerManager、RingDataManager、SingleRingData）→ 最多同时穿 3 枚（UI 75）。12 枚（名称 + 效果）：

| ID | 名称 | 效果 |
|---:|---|---|
| 1 | 均衡 BalanceRing | 开局获得 2 刷新术 + 1 消除术，且稀有随从获取概率提高 |
| 2 | 预言 PredictionRing | 开局获得 5 刷新术 |
| 3 | 羽戒 FeatherRing | 开局获得 5 消除术 |
| 4 | 幻影 PhantomRing | 开局获得 2 个幻影飞镖 |
| 5 | 透镜 LensRing | 史诗、传说随从获取概率提高 |
| 6 | 轮回 ReincarnationRing | 一局一次：点击该财宝获得 6 层加速 |
| 7 | 转化 BladeRing | 点击该财宝：将 2 个消除术转化为 1 个刷新术 |
| 8 | 智慧 WisdomRing | 偶数波次中，财宝刷新所需刷新术减少 |
| 9 | 亲信 TrustedRing | 史诗、首领冒险者波次结束后，获得 1 个随机史诗随从 |
| 10 | 生长 GrowRing | 传奇财宝可以刷新 |
| 11 | 紫金 PurpleGoldRing | 同一次招募中每用刷新术，史诗/传说概率更高 |
| 12 | 独眼 CyclopiaRing | 招募随从时概率多出 1 个选项 |

特点：魔戒全是**规则修正/开局资源**而非局内数值，属于跨局元进程；仅 12 枚、最多穿 3 枚，组合空间可控。

### 2.6 ProcessText、UIText

- `ProcessText`：`1 巴巴托斯`、`2 弗兰肯斯坦`、`3 西王母`、`1001 冒险者生命值增加`、`1002 强制获得财宝`、`1003 难度`、`1004 已解锁下一等级难度：难度`。体现难度做“冒险者血量/强制财宝/解锁下一档”的阶梯。
- `UIText`（99 条）：除主菜单与战斗提示外，还包含：`魔戒铸造`、`已解锁新魔戒!`、`进行游戏获得灵魂碎片，并自动解锁更多的魔戒`、`左键单击已解锁魔戒可进行穿戴，同一时间至多穿戴3个魔戒`、`全面入侵`、`每日轮换`、`无尽财宝`、`血战`、`使用魔物娘皮肤`、`点击以激活,游戏开始时获得特殊财宝：猴毛/金蛋`（末两条引用 V6 内容，属共享 UI 文案）、`刷新术：可在招募随从和获得财宝时刷新`、`消除术：可删除场上一个随从`、难度/速度/音量设置项。

---

## 3. 机制与 BD 流派

### 3.1 机制与设计公式

1. **触发模板 = 文案即规则**：
   - `[计时N]` + 效果：每回合推进 1，归零触发（`ChessBase.Countdown/OnCountdown`、`TeammateBase.Countdown`）。随从 56.5% 采用；财宝 42/144 采用。
   - `回合开始时`：全局开始钩子（如 104 幽灵、1111 妖鸟、116 小妖山洞）；`被消除时/相邻被消除/任意随从被消除`：`OnRemove/OnTeammateRemove` 类事件驱动；`每有 1 个 X`：静态计数（幽灵水手、黑衣剑士、触手、冒险者）。
   - 财宝四种触发：`[计时N]`（42）、`点击`（13，含“点击消除该财宝”换资源）、`累计/每有/每招募 N 个`（计数器）、`冒险者盗宝时`（拦截，28 毒刺陷阱 / 3074 炼狱陷阱）。
2. **双资源经济**：
   - `刷新术`：招募/财宝刷新；`消除术`：删除随从或触发各类“使用消除术时…”财宝（如 3092 术式转化：使用消除术时 80% 获得刷新术）。
   - 来源：击杀冒险者随机掉落、`提前击败必掉`、经济随从/财宝（7 眼珠 6 刷新、24 号令旗帜 3 招募、古树妖被消除按攻击换刷新）；`被替换的财宝会转化为若干刷新术` 做兜底回收。
   - 财宝有上限并允许替换（Keyword 1/2）；`财宝刷新` 也被魔戒智慧/生长/紫金改写。
3. **数值规律**：
   - 伤害/攻击永久成长以小整数为主（+1/+2/+3/+5/+6），稀有爆发用倍数或百分比（重击 50% 翻倍、血亲王“消除吸血鬼获取其攻击力”、龙龟“每造成 2 点伤害释放 1 次波刃至多 10 次”、血法师“当前生命 15%”、蛙神 35%、灾祸 50% 最大生命）。
   - 计时长度分布：随从最常见 1–4，偶见 8/13/18；财宝集中在 1–3，长计时 6/8/18 对应高收益（如 49 泰坦铸造件 `[计时6]` 获得巨像、123 青铜面具 `[计时18]` 获得随机传说）。
   - 弹道型关键词（波刃/暗影弹/死亡波/火球/血色箭/雷暴/毒雾/灾祸）由卡牌“生产”，财宝“放大/转化/引爆”，形成 `生产 → 增伤 → 计数收益` 三段式。
4. **敌方压力模型**：冒险者用“偷宝石倒计时”替代单纯打死玩家；精英/首领携带增减伤、治疗、封锁招募（迷雾之剑）、删资源（破法之剑）、放干扰棋子（大法师→魔法气泡、女武神→战后给玩家神圣魔像? 以文本为准）等被动，逼迫玩家提前击杀/控制输出顺序。`Early kill → extra drop` 把“输出效率”直接兑现成经济。

### 3.2 主要 BD 流派（典型 随从 + 财宝 + 对应敌人）

| 流派 | 核心随从 | 关键财宝/魔戒 | 闭环与克制关系 |
|---|---|---|---|
| **亡灵·幽灵水手/死亡波** | 1024 幽灵水手、2046 幽灵船长、1028 白骨法师、2047 死灵法师、2098 怨灵、2117 骨魔、1026 缝合射手、3066 白骨王 | 4 幽灵船（每个船长/水手伤害+8）、55 死亡波纲要、3078 黑铁王冠（所有亡灵伤害+2）、20 拉莱耶教典（灾祸/血箭+5） | 水手铺场→船长按数量加攻、幽灵船按数量 AOE；消除/死亡触发白骨法师雷暴/毒雾；被 `祝福骑士/重盾兵/女巫/牧师` 等治疗/减伤敌人拖慢时靠死亡波清屏 |
| **吸血鬼献祭** | 1032 吸血鬼、1017 血仆、99 蝙蝠、3100 血亲王、1035 狼人 | 56 血月（狼人额外发射血色箭）、3094 血魔法（血亲王攻击追加血箭/暗影弹/火球）、3069 全能魔杖（多类弹道+2、血箭+6） | 血仆/蝙蝠献祭自己把攻击喂给吸血鬼/血亲王；血亲王清场吸攻击形成单核；强依赖“吸血鬼还在场”条件，被驱魔师（死亡时消除最低攻随从）与高爆发敌人针对 |
| **鱼人/蛙人/触手（海系）** | 15 鱼人、2036 鱼人酋长、1109 鱼人智者、1091 鱼人队长、96 蛙人、1112 蛙人头目、3120 蛙神、1113 水鬼、7 触手、3119 黑山羊 | 14 鱼人毒素（鱼人攻击 80% 毒雾）、19 魔眼（触手≥3 合体）、118 波刃纵横（妖鸟≥3 时波刃额外+3 次）、8 金戒指（黑衣剑士→灾祸）；魔戒羽戒（5 消除术） | 鱼人铺到 ≥3 后全体连击；蛙人头目刷新全队蛙人计时，蛙神把每次波刃转 35% 斩杀；触手需要“数量≥3”才启动魔眼，是典型“先搭台再收割”的组合 |
| **自然/树妖/龙/史莱姆（成长系）** | 14 树妖（18 计时变古树妖/毒树妖）、2056 古树妖、2092 毒树妖、1039 龙蛋→2059 幼龙→3075 火龙/3076 雷龙、2061 多头蛇、2060 奇美拉、2055 三头犬、101 史莱姆 | 48 黑化肥（三种树妖群攻）、45 死灵术（自然被消除→同品质亡灵）、68 龙骨（火龙/雷龙+10）、17 脑科学（多头蛇/三头犬/奇美拉+1）、16 龙鳞（龙蛋/幼龙→3 层加速）、51 史莱姆剑（重击）、3084 史莱姆斧（史莱姆攻击带群攻） | 超长计时变身（18 回合树妖、13 回合幼龙）用“加速”层数（16 龙鳞、15 嗜血术等）抢节奏；古树妖被消除把攻击折成刷新术，接 45 死灵术转亡灵；史莱姆吃相邻普通随从滚攻击，被“相邻/普通品质”条件限制 |
| **火/小鬼/地精/恶魔（生产+引爆）** | 1010 火小鬼、1009 毒小鬼、1013 地精、1097 熊地精、2058 地精祭司、2064 火元素、1033 仆从小鬼、3069 地狱火、3073 温迪戈 | 9 小鬼大炮（消除毒小鬼，伤害=火小鬼攻击和）、116 小妖山洞（火小鬼+2 且补毒小鬼）、63 地精科技（地精变远程+20% 群攻）、67 火焰电池（每 5 火球→全场 5 伤）、2 火球术纲要、66 暗影符文；面具系 111–115 | 火小鬼产火球、地精祭司让地精/熊地精攻击追加火球、火焰电池把火球总数变直伤；面对 `魔法师`（暗影弹/火球伤害-1）、`重盾兵`（大伤害减半）时需要靠累计小伤害/毒雾 绕过 |
| **雷暴/刺客** | 102 引雷针、2114 雷元素（消耗全部雷暴层数，伤害+2）、2053 星之眷族（每 8 层雷暴→1 层灾祸）、1029 刺客（边缘/角落重击+群攻）、1026? | 59 闪电收集针（累计 5 层雷暴→雷元素）、18 闪电匕首（刺客攻击产雷暴，重击再+3）、101 雷神之锤（雷暴生效每有 1 冒险者+8 伤害）、10103 铜钟 | 雷暴是“随机目标+周围 8 点”弹道，配刺客高频率触发和星之眷族转灾祸（50% 最大生命）；位置要求（刺客在边缘/角落）与 `时空猎犬`（角落 50% 最大生命）共享站位博弈 |
| **构造/幻影武器（一次性爆发）** | 2087 蒸汽魔像、3079 混沌领主、3080 修格斯；1021 幻影弓、1022 幻影剑、1044 幻影法杖、1090 幻影长矛、10125 幻影飞镖 | 22 元素熔炉（构造攻击后消除，3 次得混沌领主）、43 金发条（构造普攻连击）、44 幻影武器盒（计时 1 招募幻影三件套，5 次后自毁）、53 增生甲壳（龙龟每 2 伤放 1 波刃）、50 古老尖牙（时间猎犬角落 50% 生命）、3072 魔刃、3075 重塑宝珠；魔戒幻影 | 幻影系“用完即走”契合被消除触发（古树妖/修格斯/白骨王/死灵术）；构造每 3 次消除才出混沌领主（本局限一次的高上限终端） |
| **资源/刷新流（非伤害）** | 1 白骨猎犬（稀有概率+1%）、1041 传送门、2116 超级传送门（史诗/传说+1%）、1037 猫头鹰（计时 5 得刷新术）、3067 巫妖 | 7 眼珠、21 号令旗帜、30 赌徒的小拇指、35 折射宝珠、36 混沌炸弹（点击→8 层雷暴）、46 淘汰之刃、47 奥丁之眼、3092 术式转化（使用消除术 80% 回刷新术）；魔戒预言/均衡/独眼/智慧 | 用财宝/点击把“场上资源”换成招募/刷新/消除，适合高难度下用质量碾压；缺点是占财宝位且对战力无即时贡献，需敌人压力不大时成型 |

> 典型桥牌：`古树妖(自然,被消除→按攻击换刷新术) + 死灵术(自然被消除→同品质随机亡灵) + 白骨王(任意随从被消除→永久+5攻)`；`鱼人毒素 + 鱼人智者/酋长 + 蛙神`；`龙鳞 + 龙蛋/幼龙 + 龙骨(火龙/雷龙+10)`；`元素熔炉(构造消除 3 次→混沌领主) + 金发条`；`幻影武器盒 + 幻影三件套`；`存钱罐(每 2 冒险者死亡存 1 刷新术) + 刷新流`。

### 3.3 成型节奏（按文本与费用/计时推断）

1. **早期（1–3 波）**：优先拿“能立即形成战力或经济”的低计时随从/财宝：计时 1–2 的火小鬼、引雷针、猫头鹰、幽灵水手、白骨猎犬；财宝拿 2 火球术纲要/3 暗影弹纲要/7 眼珠/14 鱼人毒素 等直接增伤或资源。此阶段消除术主要用于删掉低价值随从，刷新术留作关键回合。
2. **中期（场地铺开、财宝位趋满）**：开始围绕一个族群/关键词压注；用 `刷新术` 找核心（幽灵船长、鱼人智者、血亲王、古树妖、混沌领主）；财宝替换把过渡件换成桥牌件（黑化肥、死灵术、元素熔炉、龙鳞）；面具/诅咒财宝 111–115 与 1001–1020 是否进入此阶段池：未确认。
3. **后期**：长计时终端（树妖 18、龙蛋 8→幼龙 13、泰坦铸造件 6、青铜面具 18）+ 加速（幻影沙漏、蓝魔鬼、龙鳞、轮回戒）+ 乘法增伤（拉莱耶教典、远古拉莱耶教典、全能魔杖、雷神之锤、血色箭类）收束；首领波用 `封印术`/高爆发提前击杀以吃 `提前击败额外掉落`。
4. **跨局**：用灵魂碎片解锁魔戒 → 开局多资源/规则修正（均衡/预言/羽戒/幻影/透镜）让新一局更快成型，最多 3 枚并行。

---

## 4. 美术

### 4.1 V1 精灵前缀、数量与图集

`resources.assets` 共 2,045 Sprite、1,064 Texture2D；与 V1 直接相关的 Sprite 前缀如下（其余 `V6*`/`v3*`/`v8*` 属其他模式）：

| 前缀 | Sprite 数 | 单格尺寸 / 有效内容（bbox 均值） | 所属图集 Texture2D | 网格与索引 |
|---|---:|---|---|---|
| `teammate_` | 100 | 31×31 / 23.2×23.7 | `teammate` 310×310 RGBA32 (pid 533) | 10×10 满格，索引 0–99 无缺 |
| `teammate120_` | 22 | 31×31 / 22.9×24.0 | `teammate120` 310×310 RGBA32 (pid 718) | 10×10 仅用底部 3 行（ys 217/248/279），索引 0–22 缺 20 |
| `enemy_` | 47 | 31×31 / 24.2×26.4 | `enemy` 310×248 RGBA32（pid 753 放 45 个；pid 496 又一个同名 310×248 放 `enemy_0/1`） | 10×8 网格，索引 0–48 缺 37/38/39/40 |
| `magicItem1_` | 78 | 18×18 / 15.5×15.5 | `magicItem1` 180×180 RGBA32 (pid 904) | 10×10，索引 0–95 缺 18 个（70–76、78、79、81、83、85、87–90、92、94） |
| `TemmateDLC1_` | 45 | 31×31 / 23.1×24.5 | `TemmateDLC1` 310×310 RGBA32 (pid 468) | 10×10 用 6 行，索引 0–44 连续（拼写原样如此） |
| `DLC1ItemOther` / `DLC1ItemChinese` | 各 1 | 18×18 | 同名 18×18 贴图（pid 226 / 873） | 单格 |
| `levelMagicItem_` | 20 | 18×18 | `levelMagicItem` 180×180 RGBA32 (pid 863) | 10×10 用 2 行；对应 `Global.Path_LevelMagicItem`，归属 V1 体系但具体来源未确认 |
| `endlessMagicItem_` | 24 | 18×18 | `endlessMagicItem` 180×180 RGBA32 (pid 576) | 10×10 用底部 3 行；对应 `Path_UnlimitMagicItem`/无尽模式（旧），与 V6 的 `V6EndlessItem_` 是两套 |

- V1 本体四类合计 **247 个 Sprite**（100+22+47+78）；加 DLC1（45+2）为 294 个；再加 levelMagicItem_ 20 与 endlessMagicItem_ 24 为 338 个。V1 没有“Ring 图标”精灵：魔戒仅有 UI 底框/标题类（见 4.3），无戒指物品图集。
- 尺寸/内容：随从与敌人均 **31×31 画布、约 23–26 px 有效内容**（每边留 2–6 px）；财宝 18×18、约 15.5 px 有效。`m_PixelsToUnits=100`、`pivot=(0.5,0.5)`、`settingsRaw=64`（无打包旋转），图集无 padding，紧密 10 列网格。
- 资源包中还有大量 `Fire*`、`thunder*`、`posion*`、`BloodBall`、`shadowBall`、`bladeWave`、`DeadWave`、`seal` 等 V1 攻击类型对应的序列帧贴图，以及 `*_export`/`-export` 命名的历史导出遗留。

### 4.2 色数/透明度/像素特征（全量统计）

| 批次 | n | 平均透明 | 不透明 / α=253 近不透明 | 色数 均值/中位/范围 | 平均 bbox | 触边精灵 |
|---|---:|---:|---|---:|---|---:|
| `teammate_` | 100 | 59.0% | 17.3% / 23.7% | 6.9 / 7 / 3–15 | 23.2×23.7 | 1 |
| `teammate120_` | 22 | 59.3% | 38.8% / 1.9% | 6.5 / 6 / 3–13 | 22.9×24.0 | 0 |
| `enemy_` | 47 | 43.5% | 56.3% / 0.2% | 10.1 / 10 / 6–14 | 24.2×26.4 | 1 |
| `magicItem1_` | 78 | 46.0% | 53.4% / 0.6% | 5.9 / 6 / 3–12 | 15.5×15.5 | 9 |
| `TemmateDLC1_` | 45 | 59.7% | 40.2% / 0.1% | 8.9 / 9 / 4–16 | 23.1×24.5 | 0 |

- Alpha 不是连续半透明：绝大多数像素 α∈{0, 255}，另有一档 **α=253（≈99.2% 不透明）** 被大量 `teammate_` 精灵使用（82/100 含 253 像素），看似“半透明占比高”实为近似不透明；真正混合 alpha 的精灵仅个位数（`enemy_0` 约 9.4%，`magicItem1_84` 29.9% 的 253 像素等）。
- 颜色极少：随从/财宝中位 6–7 色，敌人中位 10 色；敌人比随从轮廓更满（不透明占比 56.3% vs 17–40%），因为敌人多为披甲人形（见 `sheet_v1_enemy_2x.png`），随从有大量留白供发型/武器轮廓（`sheet_v1_teammate_2x.png`）。
- 财宝图标极简 3–12 色（`sheet_v1_item_2x.png`），识别靠轮廓 + 2–3 个主色块；DLC1 随从色数略高（8.9 色）。

### 4.3 UI 命名与导出样本

- V1 相关 UI/图标（`resources.assets`，另 `sharedassets8.assets` 有 `ringTitle` 67×23、`ringIntroBorder` 106×59、`ringIntroArrow` 10×15）：
  - 魔戒 UI：`ringSimpleInfo` 61×57、`selectedRingBack` 25×25、`transferRing` 13×13、`ringTitle`、`ringIntroBorder`、`ringIntroArrow`。
  - 财宝/提示 UI：`simpleMagicItemInfo` 61×57、`fullMagicItemInfo` 61×85、`refreshItem` 45×24、`deleteBorder` 37×20、`deleteTransfer` 12×15、`replaceDelete` 9×9、`replaceQuest` 18×18、`confirmBorder` 94×57、`tooltip` 61×40、`keywordBorder` 61×40、`commonKeywordBorder` 61×40、`selectChessTitle` 69×25、`selectChessButton/confirmButton/refreshItem/deleteBorder/startTick` 等按钮 45×24/37×20。
  - 状态/数值图标：`thunderBig` 18×18、`posionBig` 18×18、`thunderSmall` 9×10、`posionSmall` 9×10、`thunder` 18×16、`warcry` 18×16、`speedUp` 18×16、`buffFlash` 18×16、`posionFrog` 18×16、`attackUp/attackDown` 10×18、`seal/sealFail` 11×12、`hpIncrease` 17×17、`refreshStar*` 17×17、`whiteStar_*`/`yellowStar_*` 19×14（各 100 个，星级/品质）。
- 导出样本（**全部只在临时目录** `C:\Users\honglin.huang\AppData\Local\Temp\opencode\v1_exports\`）：
  - 单张：`v1_teammate_0.png`、`v1_teammate_1.png`、`v1_teammate_12.png`、`v1_teammate_20.png`、`v1_teammate120_1.png`、`v1_dlc1_1.png`、`v1_enemy_1.png`、`v1_enemy_42.png`、`v1_item_0.png`、`v1_item_1.png`、`v1_item_17.png`。
  - 2× 拼图：`sheet_v1_teammate_2x.png`、`sheet_v1_teammate120_2x.png`、`sheet_v1_enemy_2x.png`、`sheet_v1_item_2x.png`、`sheet_v1_dlc1_2x.png`。
  - UI/图标：`v1_ui_ringSimpleInfo.png`、`v1_ui_selectedRingBack.png`、`v1_ui_commonKeywordBorder.png`、`v1_ui_keywordBorder.png`、`v1_icon_posionBig.png`、`v1_icon_thunderBig.png`、`v1_icon_warcry.png`、`v1_icon_speedUp.png`、`v1_icon_buffFlash.png`、`v1_icon_posionFrog.png`、`v1_icon_seal.png`。
- 动画线索：`resources.assets` 有 83 条 AnimationClip（全库 91 条，既有结论为 12 fps 逐帧 Sprite 序列：`run/IDLE/hit/shoot/...`）；V1 的 `Global` 定义了大量 `Time_*` 动作时长常量与 `EffectPath_*`（BloodBullet/EnemyBullet/PhysicalBullet/ShadowBall/FireBall/DeadWave/Posion/Thunder/BladeWave）及 `SmallMeleeHit/MidMeleeHit/BigMeleeHit` 特效路径，说明 V1 战斗演出是“按攻击类型播序列帧 + 延迟协程”；**V1 专属动画剪辑与卡牌的逐条绑定：未确认**。

---

## 5. 代码

### 5.1 命名空间与类清单（`global-metadata.dat` + `globalgamemanagers.assets` 的 MonoScript）

`Assembly-CSharp` 的 MonoScript 共 1,048 个（1,022 个不同名）；`V1.Script.*` 命名空间下在元数据有 **81 个类型条目**（部分同名多实例，如 `TeammateBase`×5、`EnemyBase`×4）。

| 命名空间 | 关键类（字段/方法数摘录） | 职责 |
|---|---|---|
| `V1.Script.Model.Life` | `ChessBase`(26F/80M)、`TeammateBase`(14F/82M)、`EnemyBase`(18F/68M)、`ILife`、`SimpleChessInfoUI`；子命名空间 `V1.Script.Life.Teammate.Epic.StarSpawnScript` | 棋子基类（位置/HP/护盾/行动点/回合/倒计时/行动流水线）；随从攻击分流（近战/远程/火球/暗影/血箭/死亡波/波刃/雷暴/毒雾）；敌人受击、掉率、状态计数器、死亡/盗宝演出 |
| `V1.Script.Model.Item` | `MagicItemBase`(18F/47M)、`MagicRingBase`(11F/27M)、`IItem` | 财宝 `CheckAction→RunAction→finish` 与点击/倒计时；魔戒 `OnInit/ControllerAction/OnClicked` |
| `V1.Script.Model.Buff` | `BuffBase`(16F/37M) | 回合、层数、动画完成回调 |
| `V1.Script.Model.Battle` | `AttackModel`(14F/32M)、`AttackModifyModel`、`AttackResultModel`、`ChessBoardUnit`、`ItemContainerData`、`EffectBase`、`SelectionModifyModel`、`Step`(20 枚举)、`StepModel` | 一次攻击的“描述→修正→结果”；棋盘格/财宝槽位；战斗阶段枚举 |
| `V1.Script.Model.Data` | `KeywordDataModel`、`KeywordValueDataModel`、`LocalDataModel`、`SelectionDataModel`、`TeammateDataModel`、`TeammateLevelModel`、`WaveDataModel` | 品质分池（Normal/Rare/Epic/Legendary/Level）、波次数据、文本值模型 |
| `V1.Script.Model.Stage` | `StageWaveBase`（`GetEnemyPrefab/GetInitTeammatePrefab/GetWaveData/GetWaveQulity/CheckTotalWaveNumber`）、`LevelBase` | 关卡/波次数据供给 |
| `V1.Script.Core` | `GameManager`(26F/71M；`Boss1/2/3*Data`、`LevelDataPrefab/UnlimitDataPrefab/BloodDataPrefab`、`loadKeyword/loadV3Keyword/loadV6Keyword`、`loadLevelData/loadRingData`、`DLC1`) | 全局单例：加载 V1/V3/V6 本地化、关卡/魔戒/Boss 数据与资源预制体 |
| `V1.Script.Common` | `Global`(143F/34M)、`AchievementEnum`(55 项)、`AttackTypeEnum`(28 项)、`GameMode`、`LifeTypeEnum`、`ChessQulity/ItemQulityEnum/ItemTypeEnum/CGEnum/AnimEnum/ChargeCounterEnum/NumberFontTypeEnum/ChessRelationEnum/GameLanguage` | 路径/动作时长/颜色常量；攻击类型枚举（V1 段 `PhysicalMelee/BladeWave/PhysicalRange/FireBall/ShadowBall/DeadNova/NoTrailRange/Posion/Thunder/Disaster/BloodBullet/...`，后接 V3/V6 段）；模式/种族/品质/成就 |
| `V1.Script.Common.Component` | `TooltipExt`、`TranslateText`、`WinInfo`、`LinkOpener` | 悬浮说明、多语言文本替换、窗口尺寸 Win32 调用 |
| `V1.Script.Common.Local` | `Local`（`V1ChessData/V1ItemData/V1EnemyData/V1KeywordData/V1RingData/...` 与 `GetChessLocal/GetItemLocal/GetEnemyLocal/GetRingLocal/GetUILocal` 等 70 方法）、`ChessText/EnemyText/ItemText/KeywordText/ProcessText/RingText/UIText` 枚举式常量表 | 运行时读取 `Local/V1/*.txt`，同时兼容 V3/V6 表 |
| `V1.Script.Data` | `UserData`（`RecordFile/ConfigFile/ProcessFile`、`GetProcess/SaveProcess`）；`Data.Model`：`PlayingRecordModel`、`GameProcessModel`、`BossModel`、`ConfigModel`、`TeammateStatus/EnemyStatus/MagicItemStatus/MagicRingStatus/BuffStatus/GroundBuffStatus` | 本地存档；`Processes/main*.mm` 经 Base64 后为 16 字节分组高熵密文（疑似 AES，未破解） |
| `V1.Script.Menu.Select` | `SelectUnitBase`（`selected/levelData/Processing/Locked`） | 选关/Boss 解锁 UI 基类 |
| `V1.Script.Battle.BattleData` | `GenerateDataModel`、`EnemyPool.CommonTeammateRateData`（`Boss1Data/Boss2Data/Boss3Data/TeammateLevelData`） | 初始随从与波次生成权重 |

全局命名空间的关键 Manager（无命名空间前缀）：`BattleManager`(53F/195M)、`BattleChessManager`(10F/57M)、`BattleBuffManager`(4F/11M)、`BattlePlayerManager`(6F/18M)、`BattleWaveManager`(5F/23M)、`BattleMagicItemManager`(8F/18M)、`BattleUIManager`(45F/50M)、`BasicEnemyManager`、`DefaultEnemyPoolManager`。另有 `MainMenuManager`、`SelectManager/SelectModeManager`、`RingDataManager/RingMakerManager`、`CollectionSelectManager`、`LanguageManager`、`MessageBox` 等（metadata 字符串可见 `btnRingMaker/btnBoss1-3/DLC1Init/BloodModeDataScript/UnlimitDataPoolScript/SingleLevelData/enemyWave99`）。

### 5.2 卡牌脚本：V1 的“一卡一脚本”

- 全局 `*Script` 资源类 1,022 个名称中，与 V1 四张本地化表精确同名的 **333 个**：随从 121/124（缺 `SkullShooter`→由 `SkullShooterManager` 处理；`Colosuss` 拼写差异；`Bat`→`BatManager`）、敌人 52/54、财宝 148/148、魔戒 12/12。每个脚本通常实现 `OnTeammateInit/OnCheckAction/OnRunAction/OnTeammateRemove` 或 `OnInit/OnCheckAction/OnRunAction`（与 `StarSpawnScript` 同型）。
- `resources.assets` 的 GameObject 名也按卡牌英文名一一存在（如 `SkullDog`、`GoldRing`、`Wraith`→`EvilBlacksmith`、`BalanceRing` 等 1,075 个唯一 GameObject 名），说明每张牌 = 预制体 + `XxxScript` + `XxxInfo`（枚举）+ 文本行。

### 5.3 架构与逻辑推断（有据）

1. **状态机驱动战斗**：`BattleManager.Step` 20 个阶段 + `BattleChessManager.TeammateReady/TeammateRunning/TeammateCountdown/TeammateAfter/EnemyCheck/EnemyCountdown/EnemyReady/EnemyRunning/EnemyAfter`，每阶段扫描 `actionChessList`；不是逐脚本 Update。
2. **事件总线解耦卡牌**：`BattleManager` 暴露 `OnBattleStart/OnWaveFinish/OnRemoveTeammate/OnSkillRemoveTeammate/OnAddTeammate/OnSelectedTeammate/OnChessCountdownZero/OnTeammateForceCast/OnEnemyDead/OnModifyAttack/OnCirtAttack/OnComboAttack/OnAoeAttack/OnBeforeSingleAttack/OnAfterSingleAttack/OnAfterPhysicalAttack/OnBuffAdd/OnChargerCounterActive/OnChargerCounterZero/OnHoldModify/OnGroundBuffChange/OnKiUsed` 等事件；V1 卡牌文本“当有随从被消除时/相邻随从被消除时/每当[火球]被释放时/当有相邻随从计时归零时”正对应这些事件。
3. **资源与选择模型**：`BattlePlayerManager` 持有 `deleteTimes/refreshTimes/refreshUsed/deleteUsed/hp`；`BattleMagicItemManager` 持有 `mageicItemList/magicRingList/itemContainerLeft/Right/itemContainerDatas/actionList` 与 `InitRing/LoadRing/ReplaceMagicItem`；`SelectionModifyModel(RareRateModify/EpicRateModify/LegendaryRateModify/TotalSelectionNum/CurrentRefreshTime/CanSkipSelect)` 配合 `SelectionDataModel` 做招募概率修正（奥丁之眼/魔镜/危险迷宫/魔戒等）。
4. **魔戒**：`MagicRingBase` 与 `RingDataManager/SingleRingData`、`GameProcessModel.SelectedRing/RingLevel/SoulShard` 对应，魔戒脚本 12 个（`BalanceRingScript` 等）。
5. **版本共存**：`Local` 同时装 V1/V3/V6 数据表，`Bat`/`SkullShooter`/`Colossus` 等遗留说明多年迭代；`Global.Path_Boss3`、`ProcessText` 的西王母表明 V1 表被后续内容复用。
6. **V1 逻辑仅能从文本/符号确认到上述程度**；具体公式（如计时每回合减 1、伤害结算顺序、掉落概率表）在 IL2CPP 方法体中，未反编译，**未确认**。

---

## 6. 与其他两模式的主要差异（简短）

| 维度 | V1 | V3 | V6 |
|---|---|---|---|
| 入口/定位 | 宝库防守 + 招募；普通/无尽/血战；魔戒铸造成长 | 独立入口；充能/蓄力/消耗气，偏“武器/科技实验” | 独立入口；中国神话志怪，地形（山/海）+ 气 + 弹道 |
| 文本规模 | 随从 124 / 财宝 148 / 敌人 54 / 关键词 33+27 | 随从 131 / 财宝 93 / 关键词 17+4+2 状态 | 随从 112 / 财宝 85 / 敌人 3 / 关键词 14+14 |
| 专属表 | Chess/Item/Enemy/Keyword/Keyword_Info/**Ring/Process/UI** | V3Chess/V3Item/关键词/数字关键词/状态（无 Ring/Process/UI） | V6Chess/V6Item/V6Enemy/V6keyword（无 Ring/Process/UI） |
| 美术图集 | `teammate_` 100、`teammate120_` 22、`enemy_` 47、`magicItem1_` 78、`TemmateDLC1_` 45、DLC1 物品 2 | `v3Enemy_` 117 + `v3EnemyExpand_` 14、`v3Item_` 71、`v3Unlimite_` 18 | `V6Teammate_` 112、`V6MagicItem_` 70、`V6Enemy_` 2、`V6EndlessItem_` 14 |
| 资源/系统 | 刷新术 + 消除术 + 灵魂碎片/魔戒；财宝替换；3 Boss 槽 | 充能计数/蓄力/消耗气；状态（污染/灼烧） | 气（增伤+消耗）、5 种固定弹道、GroundBuff 山/海、煞/洪/元/炎全局计数 |

---

## 7. 可借鉴点与风险

### 可借鉴

1. **双资源把“战斗外操作”变成“战斗内 build”**：刷新术/消除术既是招募货币，又是“使用消除术时/点击消除该财宝”的触发条件与消耗品；配合“财宝替换 → 刷新术”的回收规则，决策密度高、废牌不会完全空过。适合任何“战前编队 + 战后选牌”的肉鸽。
2. **文案即规则的触发模板**：`[计时N]`、`回合开始时`、`被消除时`、`每有 1 个 X`、`点击` 五种句式覆盖 90% 以上卡牌，玩家读一遍就能懂；数值用小整数阶梯（+1/+2/+5、伤害 1/2/3/8）便于心算与调参。
3. **命名子群做“桥牌”而非只做羁绊**：种族只有 4+1 类，但用具体卡名做子群（幽灵水手/幽灵船长、鱼人、触手、地精、树妖、龙、吸血鬼、幻影武器、太阳碎片），让财宝能精准钩住某个子群，既有主题感又避免“纯种族标签”僵化。
4. **元进程只改规则不改数值**：12 枚魔戒、最多穿 3 枚，效果是开局资源/概率/刷新规则；跨局目标（灵魂碎片解锁）清晰，又不会让新一局变成数值碾压。
5. **敌人是规则干扰器**：冒险者以减伤阈值、亡语治疗、封锁招募、删资源、放干扰棋子为主，而非单纯堆血；`提前击杀额外掉落` 把输出效率变为经济，鼓励排序与爆发，是自走棋“压力设计”的轻量范例。
6. **低分辨率资产的低成本一致性**：31×31 随从/敌人 + 18×18 财宝，硬边 alpha、6–10 色，单图集 180–310 px 见方，易批量产出与换色；UI 用 61×40 九宫格关键词条 + 18×16 状态图标拼出高信息量界面。

### 风险

1. **表数据跨模式污染**：V1 `ItemText` 里 124–130 引用 V6 关键词、119/120 引用 V3 词；4 个名称缺效果、4 个效果无名称；148 个脚本却全部存在。若直接照抄为“V1 数据”会误导策划与程序，需在导入管线做 schema/词表校验与 orphan 检测。
2. **极端依赖硬编码子群**：大量“每有 1 个幽灵水手/黑衣剑士/触手/地精/鱼人”与“若场上有吸血鬼/血亲王…”写死在卡面与脚本中，新卡会反向要求改旧卡/旧文本；124 随从 × 148 财宝 × 54 敌人的组合测试量巨大。
3. **概率触发过密**：“25%/50%/60%/80%/90%”“随机 3 个冒险者”“随机释放”在文本中很常见，实际方差高；缺少保底/期望说明时会让玩家体感不稳，也增加自动化平衡成本。
4. **诅咒/负面财宝的体验风险**：1001–1020 中治疗/强化冒险者、塞寄生菇/钢铁拒马、降低掉率等条目，如果不做池子隔离或强提示，会直接破坏“拿财宝是正收益”的预期；其真实投放池（是否专属血战/每日轮换/高难）未确认，需实机或反编译确认。
5. **美术体量与辨识度**：31×31 内 6–10 色难以区分 124 个随从与 47 个敌人（尤其同族换色/人形），实际依赖名字/悬浮窗；若本项目要做高清/移动端，需要重新设定最小可读尺寸与描边规范。
6. **版本共存与包体**：V1/V3/V6 + DLC1 + V8 资源同包（`resources.assets` 80.6 MB、`sharedassets1.resS` 103 MB），且进程存档加密、无明文；复用其工程需先做资源/代码隔离，否则维护成本会像原作一样累积成历史包袱。
