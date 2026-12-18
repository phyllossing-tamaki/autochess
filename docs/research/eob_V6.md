# 《魔王终局》V6 模式拆解（独立模式）

> 分析对象：Steam `D:\steam\steamapps\common\魔王终局`（EndOfBoss，Unity 2021.3.18f1c1 + IL2CPP）。
> 范围：仅针对 **V6** 入口/内容套件做只读拆解；V1/V3 只在差异对比中引用。未修改游戏目录、未向仓库复制素材、未 git 提交。样本 PNG 仅写入临时目录 `C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_exports\`。

## 结论摘要（给面板用）
- V6 是独立中国神话卡池：112 随从/85 财宝/14 关键词/3 敌人，与 V1/V3 零交集。
- 核心：地形山/海 + 气与煞/洪/元/炎 + 妖毒/流火/弦锋/墨杀/落星五弹道。
- 模板：57 计时随从（1–2 占 32）+9 耗气；财宝 16 计时/13 点击/35 条件成长。
- 美术 31×31/18×18 硬边低色；代码 V6 基类+200 脚本+GroundBuff。
状态: 完成

---

## 2. 模式定位与入口玩法

### 2.1 定位

- V6 是与 V1、V3 **并列的三个内容/玩法入口套件之一**，不是 V1/V3 的版本升级。三套内容在同一份 `Assembly-CSharp` 与 `resources.assets` 中共存，但各自有独立的本地化目录、资源前缀、关键词表与 200 个独立卡牌脚本。
- V6 的世界观/命名是中国神话与志怪体系：随从如石童子、巡山小妖、海童子、虾兵、蟹将、金乌、精卫、愚公、诗仙、帝江、刑天、大圣、孟婆、判官、无常、朱厌、穷奇；财宝如人参果、番天印、玉如意、定海神针、方天画戟、筋斗云、补天石、千里江山图、屠龙刀、怪谈小说。
- 代码/配置层对 V6 的命名是 `V6`：`V6.Script.*` 命名空间、`Local/V6`、`V6Teammate_`/`V6MagicItem_`/`V6Enemy_`/`V6EndlessItem_` 资源前缀、`V6.Script.Common.Global.Path_LocalV6 = "/Local/V6"`。

### 2.2 入口与开局（只读数据可证）

入口场景链（Build 场景文件 `level0..level10`）：

1. **主菜单 `level1`**：`MainMenuManager` 管理 `btnStart/btnContinue/btnCollection/btnConfig/btnRingMaker/btnQuit`，场景文本为“开始 / 继续 / 收藏 / 设置 / 铸造 / 退出”；另有 `bbts`、`flkst`、`xwm` 三组城堡对象（对应 `MainMenuManager` 字段 `bbtsCastle`、`flkstCastle`、`xwmCastle`）。
2. **模式/关卡选择 `level6`**：`SelectModeManager` 挂在 `Canvas`，`Canvas/group` 下并排 5 个入口面板：
   - `normalMode`、`normal2Mode`、`norma3Mode`：三个 `NormalModeSelectScript` 实例；其原始序列化字段中 `boss` 常量分别为 **1 / 2 / 3**（raw 尾部可见 1、2、3）。每个面板有 `txtName`、`level/levelTitle`（“难度1”、左右切换 `btnLeft/btnRight`）、`Items` 三格 `itemContainer/itemPrefab`、`lock` 与 `Banner`。
   - `unlimitMode`：`UnlimitModeSelectScript`，文本“无尽入侵”“每日轮换”“开始”，含 `btnBoss1/2/3`、`lockMask`（“通过难度{0}以解锁”）。
   - `bloodMode`：`BloodModeSelectScript`，文本“血战”“每日轮换”“开始”、`btnRefresh`、`levelGroup` 五档“黑铁/黄铜/白银/黄金/鲜血”、`btnBoss1/2/3`。
   - 另有 `btnDLC1` / `Dlc1Tip`：“点击以激活,游戏刚开始时获得特殊财宝 [猴毛]”。**猴毛是 V6 财宝（V6ItemText 3048）**，资源路径字面量 `Item/V6MagicItem/MonkeyFur` 也指向 V6。
3. **战斗/加载**：`BattleManager`/`BattleChessManager` 共用战斗场景；UI 文本与引导主要来自共享的 V1 `UIText`（V6 目录下没有自己的 `UIText/ProcessText/RingText`）。

入口与 Boss/版本的对应证据：

- `Local/V1/ProcessText_SimpleChinese.txt` 的 3 条 Boss 名：`1 巴巴托斯`、`2 弗兰肯斯坦`、`3 西王母`。三个名字的主题分别与 V1（恶魔/暗黑）、V3（科学怪人/实验）、V6（西王母/中国神话）吻合。
- `GameMode` 枚举只有 `NormalGame / UnlimitGame / BloodGame` 三值；`GameProcessModel` 用 `BossList`（`BossModel{BossName, Level, Unlock, Finished, SelectLevel}`）、`SelectedMode`、`Boss1Combo/Boss2Combo/Boss3Combo` 等分别记录三个常规 Boss 入口的进度。`GameManager` 也分别缓存 `Boss1/2/3TeammateData`、`Boss1/2/3MagicItemData`、`Boss1/2/3UnlimitMagicItemData`。
- **结论（含推断标注）**：V6 对应 Normal 三入口中的 **第 3 入口 / Boss3（西王母）**，即“按编号 + 题材 + 独立卡池/独立资源前缀”对应的结论；静态字符串中没有找到直接写着“西王母 = V6”的绑定文案，因此这一条是**推断而非实机确认**。无尽/血战是在同一套 Boss 入口之上叠加的变体模式（`UnlimitModeSelectScript`/`BloodModeSelectScript` 也有 boss 1/2/3 选择）。

开局流程（共用逻辑）：

- 主菜单点击开始 → 进入 `level6` 选择入口/难度（解锁条件文本“通过难度{0}以解锁”；`NormalModeSelectScript` 有 `GetRecordModel/loadBoss/loadBossProcess/setButtonStatus`）→ 进入战斗。
- DLC1 开关（`GameProcessModel.DLC1ModeOn`）可在开局激活特殊财宝“猴毛”。
- V6 没有独立关卡/波次文本或独立 LevelData 资源；战斗使用共享的 `Battle/BattleData/DefaultLevelData`、`UnlimitModeData`、`BloodModeData`、`EnemyPool/WaveDataPool` 等（V6 专属波次配置**未确认**）。

### 2.3 战斗/养成结构与胜负条件

- **战斗**：棋盘布阵（玩家随从 vs 冒险者）、自动战斗；随从按类型分为 `[计时N]`（倒计时触发）、`[消耗N]`（消耗气触发）、被动/光环/攻击触发/被消除触发等；敌人有倒计时，需在倒计时结束前击败，否则宝钻会被偷走（共享 `UIText`：“在冒险者的倒计时结束前击败他们，否则宝钻将被偷走！”）。
- **波次与节奏**：共享 `BattleWaveManager` 的 `NextWave / GetEnemies / GetWaveData / CheckEnemyAllDead / CheckWin / LostDiamond / IsWinWaveEariler / IsLostDiamond`；战斗阶段由 `BattleManager` 的 Step 状态机推进（含 `V6GroundBuffReady`、`V6LoadGroundBuff`、`OnKiUsed` 等 V6 钩子）。
- **养成**：
  - 每波结束可招募随从与回收财宝（共享 `UIText`：“每次战斗后，可以进行一次招募”“每波次结束时，可以回收一件财宝，财宝将常驻生效”）。
  - 资源代币为**刷新术**（刷新招募/财宝选项）与**消除术**（消除场上一名随从），不是金币商店；`BattlePlayerManager` 管理 `RefreshTimes/DeleteTimes/RefreshUsed/DeleteUsed/hp`。
  - 随从品质与概率：`TeammateDataModel` 分 `Normal/Rare/Epic/Legendary/LevelChess`；V6 有“锦鲤（稀有/史诗获取概率+1%）”“鼎（史诗/传说获取概率+1%）”做卡池概率修饰。
  - 对局内成长由 5 类资源与地形驱动：气（层数叠加普攻伤害，同时作为 `[消耗N]` 费用）、煞/洪/元/炎（全局计数，见 §3）、山/海（棋盘地形）、永久攻击成长（白象精/拳法家/龟长老/海龙王等）、计数型财宝（`{0}` 动态值）。
- **胜负**：共享 GUI 文本出现“冒险者已团灭 / 冒险者肃清”“宝库安全了！ / 宝库被洗劫！”；`BattleManager` 有 `SaveWin / SaveLose / SaveGame / SaveCombo`，`BattleWaveManager` 有 `CheckWin / IsLostDiamond`。即：清完波次/保住宝钻为胜，宝钻被冒险者偷走/波次失败为负。V6 没有独立胜负文案，**V6 具体总波数/终局 Boss 条件未确认**。
- **V6 专属敌人**：`V6EnemyText` 仅 3 条（见 §3.4），对应脚本 `EnemyFrostGuardScript`、`EnemyGunWizardScript`、`EnemySanctifierScript`；常规冒险者波次是否复用 V1 敌人表/通用敌人池**未确认**。

---

## 3. 本地化表统计与核心内容

### 3.1 文件与字段

`Local/V6/` 共 5 类表、每种语言 1 份，存在 5 种语言：`English / Russian / Spanish / SimpleChinese / TraditionalChinese`。全语言键集合一致（无缺 id/多 id）。

| 表 | 文件 | 有效条目（中文） | 原始行数(SC) | 结构/字段 |
|---|---|---:|---:|---|
| 随从 | `V6ChessText_*.txt` | **112** | 224 行 | 每张两行：`id|||名字`、`id+10000|||效果` |
| 财宝 | `V6ItemText_*.txt` | **85** | 170 行 | 同上，名称/效果成对 |
| 敌人 | `V6EnemyText_*.txt` | **3** | 6 行 | 同上（3 个行为词条） |
| 关键词名 | `V6keywordText_*.txt` | **14** | 15 行（含 1 空行分隔） | `id|||关键词名`，无 10000 行 |
| 关键词解释 | `V6keywordText_Info_*.txt` | **14** | 15 行 | `id|||解释` |

字段与格式要点：

- `id|||文本` 为 UTF-8（带 BOM）；效果/说明统一为 `id+10000`，例如 `1 石童子` ↔ `10001 [计时5]在自身位置生成[山]`。
- `V6keywordText` 与 `V6keywordText_Info` 之间以空行把 14 个词条分成两组：前 10 条（气/妖毒/冲锋/潜藏/弦锋/流火/墨杀/落星/山/海），空行后 4 条（煞/洪/元/炎）。
- 关键词在卡牌文本里用 `[关键词]` 包裹；数值占位用 `{0}`、`{1}`；关键词解释用 `X` 表示层数变量（煞/炎）。
- **缺失的跨表关键词**：V6 文本中实际使用的 `[消耗N]`、`[重击]`、`[群攻]`、`[连击]`、`[刷新术]`、`[消除术]`、`[加速]`、`[自然系/构造系/亡灵系/恶魔系]`、`[计时N]` 并不在 V6 自己的 14 条关键词表里，需要依赖共享的 V1/V3 关键词/数字关键词表（`消耗` 定义在 `Local/V3/V3NumberKeywordText_Info`：id 4 = “消耗持有的{0}个气,并触发特定效果”；V1 阈值“使随从的计时-1，但无法减少至0”）。这是 V6 独立拆解时必须注意的跨表依赖。
- **ID 不连续/分段**：
  - Chess 基础 id 混合了 `1–22, 25, 62, 75, 90, 92–98, 108–109, 1023–1047, 1099–1104, 2048–2069, 2105–2107, 2111, 3070–3091, 3112`（共 112 条）；效果 id 为对应 +10000（如 `1023`→`11023`）。
  - Item 基础 id 为 `1–42, 3043–3048, 49–84, 3085`（共 85 条）。
  - Enemy 基础 id 为 `1, 2002, 3`。
  - 说明表按**文件顺序**（而非纯数字排序）阅读最自然；分段 id 的原始含义未确认，但跨语言一致。

### 3.2 全表脉络

- **随从（112）**：完整覆盖了“计时 / 耗气 / 无模板被动”三种主模板，并包含 `[冲锋]`、`[潜藏]`、`[重击]`、`[群攻]`、`[连击]` 五个战斗标签。按体系可归为：
  - 地形山海（造/吃/拆地形）：石童子、海童子、巡山小妖、白象精、石狮、火山灵、愚公、诗仙、龟长老、海龙王、黑鱼精、精卫、石距等。
  - 气/元：元灵、黄金稻、飞剑、蜘蛛妖、神射、金乌、青铜神树、灵鹿、神木、夺魂妖、青狮精等。
  - 煞：煞元精、染煞熊、万魂幡、判官、影龙、黑咒像、鬼刀、赤发鬼。
  - 洪：青蛇妖、人鱼、石距、楠木王。
  - 炎/流火/弦锋：金乌、火炉妖、祸斗、狐仙、飞星、火信幡、舞狮、古墓乐师、琴妖、帝江、白蛇妖、回音壁、风元精等。
  - 妖毒：螳螂妖、狐仙、蜘蛛妖、毒烟龟、尖啸鬼。
  - 墨杀/落星：墨客、墨灵、白蛇妖、诗仙、飞星、古墓祭司、精卫。
  - 潜藏/古墓：夜行者、古墓军、古墓乐师、百兽幡、古墓祭司、古墓将、孟极。
  - 物理/构造/亡灵/自然/消除循环：兵俑、将俑、机关兽、试剑石、青玉龙、剑尊、修士、攻城弩、碎日弓、飞剑、鬼弩兵、阴魂、枯树、无常、孟婆、烤乳猪、玄蜂、百兽幡、青狮精、仙桃、犰狳、巨蚌、彼岸花、神笔、替身鬼、试剑石、大头妖、镜中鬼等。
- **财宝（85）**：按触发方式分为计时 16、点击主动 13、条件/成长 35、光环/常驻 14、回合开始 3、冒险者盗宝触发 2、波次结束 1、被消除触发 1（合计 85）。
- **敌人（3）**：3 条均为“改变规则/数值”的特殊行为词条，不是完整敌人属性表（无生命/攻击/品质等字段）。
- **关键词（14）**：`气(101)`、`妖毒(402)`、`冲锋(103)`、`潜藏(104)`、`弦锋(205)`、`流火(206)`、`墨杀(207)`、`落星(208)`、`山(109)`、`海(110)`、`煞(301)`、`洪(302)`、`元(303)`、`炎(304)`。

### 3.3 关键词全表（原文）

| ID | 关键词 | `V6keywordText_Info` 原文 |
|---:|---|---|
| 101 | 气 | 每有1层,令该随从普通攻击的伤害+1 |
| 402 | 妖毒 | 造成1点伤害的飞弹 |
| 103 | 冲锋 | 该随从会优先上场 |
| 104 | 潜藏 | 该随从会优先不上场 |
| 205 | 弦锋 | 伤害等同于波次值的飞弹 |
| 206 | 流火 | 对目标和相邻冒险者造成1点伤害的飞弹 |
| 207 | 墨杀 | 对目标及在其同行或同列的冒险者造成7点伤害 |
| 208 | 落星 | 对目标和其上方的冒险者造成9点伤害 |
| 109 | 山 | 回合开始时,此处随从获得1层气 |
| 110 | 海 | 回合开始时,此处随从有35%的概率攻击力永久+1 |
| 301 | 煞 | 对随机3个冒险者造成X点伤害;波次结束时清零 |
| 302 | 洪 | 对所有冒险者造成等同于波次值的伤害 |
| 303 | 元 | 令所有随从获得1层气,所有冒险者恢复最大生命值的5% |
| 304 | 炎 | 流火和弦锋造成的伤害+X;波次结束时清零 |

### 3.4 关键词引用统计（文本 `[关键词]` 精确匹配）

| 关键词 | 随从（数/名单） | 财宝（数/名单） |
|---|---|---|
| 气 | 5：元灵、黄金稻、飞剑、蜘蛛妖、神射 | 6：剑锋、武功秘籍、小洞天、画纸、风铃、天地灵气 |
| 山 | 7：石童子、巡山小妖、白象精、石狮、火山灵、诗仙、愚公 | 2：补天石、钟乳石 |
| 海 | 7：海童子、龟长老、精卫、诗仙、海龙王、黑鱼精、石距 | 4：定海神针、宝船、补天石、水灵珠 |
| 煞 | 8：煞元精、万魂幡、染煞熊、判官、影龙、赤发鬼、黑咒像、鬼刀 | 4：魔剑、锁妖塔、沉船宝箱、白绫 |
| 洪 | 4：青蛇妖、人鱼、石距、楠木王 | 4：阴沉木、雪山、堤坝、千里江山图 |
| 元 | 3：金乌、青铜神树、灵鹿（另有元灵相关：夺魂妖/神木/青狮精/小洞天） | 2：小洞天、神农鼎 |
| 炎 | 4：金乌、赤发鬼、祸斗、火炉妖 | 4：烈火毒、火海、木炭、焚琴 |
| 妖毒 | 5：螳螂妖、狐仙、蜘蛛妖、毒烟龟、尖啸鬼 | 6：燕子镖、烈火毒、狐尾、毒爪、断肠草、鹤顶红 |
| 流火 | 6：狐仙、飞星、火信幡、火山灵、舞狮、火炉妖 | 3：鞭炮、狐尾、火海 |
| 弦锋 | 7：古墓乐师、琴妖、白蛇妖、帝江、舞狮、回音壁、风元精 | 4：木琴、高山流水、焚琴、千里江山图 |
| 墨杀 | 4：墨客、白蛇妖、诗仙、墨灵 | 3：画纸、煮鹤、千里江山图 |
| 落星 | 3：飞星、古墓祭司、精卫 | 3：天文图、扫把星、拂尘 |
| 冲锋 | 5：虾兵、蟹将、朱厌、刑天、大圣 | 0 |
| 潜藏 | 7：夜行者、古墓军、古墓乐师、百兽幡、古墓祭司、古墓将、孟极 | 1：藏宝图 |
| 重击 | 5：兵俑、猴王、鬼刀、大圣、孟极 | 3：金珊瑚、金齿轮、大锤 |
| 群攻 | 4：蟹将、猴王、大圣、熊精 | 4（含非括号表述 虎符）：内丹、虎符、散射箭、骨头汤 |
| 连击 | 6：虾兵、夜行者、蟹将、鬼刀、咸鱼、孟极 | 1：燕子镖 |
| 自然系 | 3：玄蜂、百兽幡、青狮精 | 2：人参果、煮鹤 |
| 构造系 | 3：机关兽、剑尊、青玉龙 | 2：金齿轮、剑诀 |
| 亡灵系 | 1：烤乳猪 | 2：符纸、骨头汤 |
| 恶魔系 | 0（文本未出现；仅财宝金珊瑚/毒爪点名） | 2：金珊瑚、毒爪 |
| 未上场 | 3：墓灵、姑获鸟、刑天 | 3：草丛、锁妖塔、骨头汤 |

### 3.5 敌人表（3 条，原文）

| ID | 名字 | 效果（10000+id） | 对应脚本 |
|---:|---|---|---|
| 1 | 冰霜守卫 | 死亡时,令随机2个随从攻击力永久+3 | `EnemyFrostGuardScript` |
| 2002 | 机枪巫师 | 每回合,令随机1个随从攻击力永久-1,每有1个[冰霜守卫]便额外重复1次 | `EnemyGunWizardScript` |
| 3 | 净化者 | 回合开始时,移除当前位置的地形 | `EnemySanctifierScript` |

补充：`V6Enemy_` 精灵只有 2 个（`V6Enemy_0/1`），与 3 条文本存在 1 个图标缺口（具体哪条复用/缺图未确认）；冰霜守卫“死亡令随从+3攻”的极性照原文记录，是否为特殊/翻译设计未确认。

---

## 4. 机制与 BD 流派

### 4.1 关键词/机制体系（14 + 跨表通用词）

1. **地形（GroundBuff）：山 / 海**
   - 山：回合开始，此处随从+1气；海：回合开始，此处随从35%概率攻击力永久+1（`定海神针` 提升至75%）。
   - 地形占据棋盘格（`GroundBuffBase.BattlePos`），可生成、移除、被覆盖（`BattleManager` 的 `AddGroundBuff/RemoveGroundBuff/HasGroundBuff/GetEmptyGroundList`）。
   - 生成：石童子（计时5 自身位置成山）、海童子（计时5 自身位置成海）、石狮（计时5 自身及相邻成山并消除自己）、黑鱼精（计时4 随机无地形处成海）、补天石（计时3 随机空位成海/山，优先数量多者）、钟乳石（计时2 随机无山处成山）、水灵珠（计时2 随机无海处成海）。
   - 利用/拆解：巡山小妖（自身或相邻有山则造成伤害+3）、白象精（计时4 每有1个山永久+1攻）、火山灵（计时3 对位于山的冒险者放1次流火）、愚公（计时4 对1个位于山的冒险者造成9999伤害并移除该山）、诗仙（计时2 对位于山或海的冒险者放1次墨杀）、龟长老（计时2 所有位于海的随从永久+1攻）、海龙王（位于海的冒险者受到攻击伤害+4；香火按其每10攻击额外+1）、精卫（计时1 对位于海的冒险者放1次落星并移除自身所在位置的海）、石距（消耗3 每有3个位于海的冒险者产生2层洪）。
   - 地形事件：春秋蝉（任意位置产生地形变换时，对其和相邻冒险者造成其当前生命25%伤害）；海/山同时被诗仙、补天石串联。
2. **气（Ki）**：关键词只读定义“每层使该随从普攻伤害+1”；同时是 `[消耗N]` 的费用（与 V3 共享“消耗持有的{0}个气”的定义；代码中 `TeammateV6Base.Ki/UseKi/OnKiSpend` 与 `BattleManager.OnKiUsed` 佐证）。因此气=**线性增伤 + 技能货币**双职责。
   - 供给：山、元灵（计时1 相邻气≤1 的随从+1气并消除自己）、黄金稻（计时4 随机3随从+1气）、天地灵气（回合开始所有气≤1随从+1气）、武功秘籍（计时1 木武童相邻随从+1气）、小洞天（元/元灵额外+1气）、元（全队+1气）、金乌/青铜神树/灵鹿。
   - 出口：飞剑（持有气≥3 攻击额外造成1次伤害）、蜘蛛妖（计时2 每持有1层气释放1次妖毒）、神射（计时2 清除相邻随从的气，对随机1个冒险者造成攻击力×消除气数伤害）、剑锋（飞剑变远程，每次攻击后持有的气转化为等值攻击力）、9 张 `[消耗N]` 牌、拳法家（永久+1攻）、狐仙/风铃（消耗1：流火+妖毒，风铃重复触发到气不足）、人参果（自然系消耗35%返还）、真气灌注（任意消耗35%令其永久+1攻）、画纸（墨杀命中范围内随从50%得1气）。
3. **煞**：对随机3个冒险者造成X点伤害，波次结束清零。
   - 产：煞元精（计时2 产生4层）、染煞熊（计时2 产生5层）、万魂幡（相邻冒险者死亡或随从被消除时产生3层）、判官（场上随从被消除时产生6层）、锁妖塔（计时2 每有1个未上场随从产生1层）、沉船宝箱（累计产生20层后获得黑咒像并消除该财宝）。
   - 放大器：影龙（煞生效时总伤害+100%）、黑咒像（煞额外生效1次）、鬼刀（煞生效时永久+3攻，带连击+重击）、赤发鬼（每当煞或炎产生时永久+1攻）、白绫（煞命中冒险者额外1次伤害）、魔剑（煞产生超出上限部分转为场上攻击力最高随从的等值攻击）、幽冥花（每2波影龙伤害提升效果+25%，`{0}`）。
4. **洪**：对所有冒险者造成等同于波次值的伤害。
   - 产：青蛇妖（计时1 产生1层）、人鱼（计时2 产生1层）、石距（消耗3 每3个海冒险者产生2层）、堤坝（计时2 产生1层）。
   - 放大：楠木王（洪层数每20，伤害+100%）、阴沉木（洪额外1次伤害）、雪山（每产生4层洪，洪伤害+1%，`{0}`）、千里江山图（洪/弦锋/墨杀各额外1次伤害）。
5. **元**：令所有随从获得1层气，所有冒险者恢复最大生命5%（**双刃：给己方补气，同时治疗敌方冒险者**）。
   - 产：金乌（计时2 产生2炎+1元）、青铜神树（计时2 产生2元）、灵鹿（获得该随从时产生2元）、神农鼎（波次结束获得1元，且元额外生效1次）、小洞天（元/元灵额外提供1层气）。
6. **炎**：流火和弦锋造成的伤害+X，波次结束清零。
   - 产：金乌（2炎+1元）、火炉妖（计时1 流火后35%产生1炎）、祸斗（消耗2 产生5层）、木炭（计时1 产生1层）、火海（计时2 按冒险者数量释放流火后产生1层）、赤发鬼（煞/炎产生时永久+1攻）。
   - 放大/扩展：焚琴（炎为弦锋提供的伤害增益翻倍）、烈火毒（炎也为妖毒提供同层数加成）、火信幡（流火额外1次伤害）。
7. **飞弹（5 类关键词 + 代码第 6 类 windSnake）**：
   - **妖毒**：造成1点伤害的飞弹。螳螂妖（计时1 1次）、狐仙（消耗1 流火+妖毒）、蜘蛛妖（计时2 每层气1次）、毒烟龟（有妖毒被释放时对相邻冒险者1点伤害）、尖啸鬼（计时2 对所有冒险者1点，本波每有1个妖毒被释放额外+1）。财宝：燕子镖（连击→2次妖毒）、烈火毒、狐尾（狐仙额外3次妖毒+3次流火）、毒爪（恶魔系攻击→1次妖毒）、断肠草（近战-6，妖毒额外3次伤害）、鹤顶红（妖毒额外3次伤害）。
   - **流火**：对目标和相邻冒险者造成1点伤害的飞弹。狐仙、飞星（计时1 落星+2流火，随后消除自己）、火信幡、火山灵、舞狮（相邻随从攻击时释放1次流火或弦锋）、火炉妖。财宝：鞭炮（计时1 流火，60%再次触发）、狐尾、火海。
   - **弦锋**：伤害等同于波次值的飞弹。古墓乐师（计时5 1次，潜藏）、琴妖（计时3 2次）、白蛇妖（弦锋伤害+7、墨杀伤害+3）、帝江（计时2 3次）、舞狮、回音壁（弦锋伤害+100%）、风元精（弦锋额外1次伤害）。财宝：木琴（计时1，每个古墓乐师/琴妖额外触发1次）、高山流水（额外1次伤害）、焚琴、千里江山图。
   - **墨杀**：对目标及同行/同列冒险者造成7点伤害。墨客（计时2 1次）、白蛇妖（+3）、诗仙（对山/海冒险者）、墨灵（计时2，若同列或同行有其他墨灵则1次）。财宝：画纸（命中时影响范围内随从50%得1气）、伞（场上有白蛇妖时墨客计时效果转为对所有冒险者释放）、围杀（回合开始若任意冒险者相邻墨灵数量≥4则造成其最大生命值伤害）、煮鹤（每消除3个自然系，墨杀伤害+1，`{0}`）、千里江山图。
   - **落星**：对目标和其上方冒险者造成9点伤害。飞星、古墓祭司（计时3，潜藏）、精卫（所有海冒险者，随后拆自身海）。财宝：天文图（还会对目标相邻冒险者1次伤害）、扫把星（1%概率直接击杀主目标）、拂尘（每释放30个落星，落星伤害永久+1，`{0}`）。
   - **windSnake（风蟒）**：关键词表没有单独列，但代码有 `AttackTypeEnum.V6WindSnake`、`TeammateV6Base.windSnakeAttackEffect`、`Global.V6Time_windSnake/v6Path_WindSnake` 与 `WindSnakeEffectScript`；对应 V6 随从风蟒 `[消耗1]对随机1个冒险者造成1点伤害3次`。这是关键词表与代码 6 类攻击枚举之间的一处“多出来的第 6 类弹道”。
8. **站位/物理通用词**：冲锋（优先上场）、潜藏（优先不上场）、连击（额外攻击）、重击（额外伤害）、群攻（范围攻击）、未上场（板凳）价值；对应数值例：朱厌每有1个冲锋随从伤害+100%，刑天额外造成未上场随从攻击之和，墓灵每未上场+1伤害，姑获鸟 8+5×未上场，锁妖塔每未上场1煞，骨头汤按未上场数至多10%群攻，草丛让未上场百兽幡仍生效。
9. **加速**：飞骸兽（计时5 +1加速）、穷奇（计时5 +2加速）、筋斗云（计时3 +1加速）；`加速` 定义在 V1 关键词表（使随从计时-1，无法减到0），是 V6 计时体系的速度拐。

### 4.2 BD 流派拆解

#### A. 地形山 / 海（GroundBuff 引擎）

- 造山：石童子、石狮、钟乳石、补天石；吃山：巡山小妖、白象精、火山灵、愚公、诗仙；造海：海童子、黑鱼精、水灵珠、补天石；吃海：龟长老、海龙王、精卫、石距、诗仙、香火、定海神针。
- 山→气（山格每回合+1气）串联气体系；海→永久攻击成长串联物理/连击；诗仙通吃山海；精卫/愚公主动拆地形再被石狮/补天石重铺；春秋蝉把每次地形变化变成 25% 当前生命伤害；内丹让巡山小妖/黑鱼精 50% 群攻；放射蛛丝按蛛网数量提高所有冒险者受伤（至多+4）。
- 成型：前期石童子/海童子 + 巡山小妖/龟长老即可运作，中期补天石/水灵珠稳定铺地，后期火山灵/愚公/精卫/诗仙/春秋蝉/石距收束。

#### B. 气 / 消耗（Ki 经济）

- 产气：元灵、黄金稻、山、元、天地灵气、武功秘籍、小洞天、金乌/青铜神树/灵鹿。
- 用气：9 张 `[消耗N]`（拳法家2、狐仙1、风蟒1、观星者2、修士2、祸斗2、剑尊4、怪石2、石距3）之外，还有飞剑（气≥3 多1次伤害）、蜘蛛妖（气→妖毒次数）、神射（清相邻气→攻击×气数爆发）、剑锋（气→永久攻击）。
- 放大器：风铃（狐仙消耗重复到气不足）、狐尾（狐仙额外3妖毒+3流火）、人参果（自然系消耗35%返还）、真气灌注（每次消耗35%永久+1攻）、画纸（墨杀→气）、小洞天（元/元灵额外+1气）。
- 典型风险组合：狐仙+风铃+高产的黄金稻/山/元，可把气转成大量妖毒/流火；拳法家/观星者/祸斗则提供攻击或炎层数。

#### C. 煞（延迟爆发 + 消除/死亡计数）

- 产煞核心：煞元精/染煞熊提供稳定计时层数；万魂幡/判官/锁妖塔把“消除/死亡/板凳”转煞；沉船宝箱累计20煞→黑咒像。
- 收益：影龙（总伤+100%）、黑咒像（额外生效1次）、鬼刀（每次煞生效永久+3攻，自带连击+重击）、赤发鬼（煞/炎产生时永久+1攻）、白绫（每次命中额外1伤）、魔剑（溢出煞转最高攻随从攻击）、幽冥花（2波影龙+25%）。
- 层数乘区：煞层数（X）× 生效次数（黑咒像/影龙/白绫/幽冥花）× 鬼刀/赤发鬼攻击成长；配合判官+大量自消除/消除牌可快速堆层。

#### D. 洪（波次值 AOE）

- 产洪：青蛇妖、人鱼、石距（海单位数→洪）、堤坝。
- 收益：楠木王（每20层伤害+100%）、阴沉木（额外1次）、雪山（每4层+1%永久成长）、千里江山图（额外1次）；海系铺场→石距→洪是海/洪跨体系主线。

#### E. 炎 + 流火 / 弦锋（火系爆发与飞弹增幅）

- 产炎：金乌、火炉妖、祸斗、木炭、火海；赤发鬼煞/炎双吃。
- 流火出口：狐仙、飞星、火信幡、火山灵、舞狮、火炉妖；鞭炮/狐尾/火海。
- 弦锋出口：古墓乐师、琴妖、帝江、白蛇妖、舞狮、回音壁、风元精；木琴/高山流水/焚琴/千里江山图。
- 放大：焚琴让炎对弦锋翻倍；烈火毒让炎/妖毒联动；回音壁+炎层数+额外次数形成乘区；舞狮把相邻物理攻击转成流火/弦锋，适合外挂连击/群攻物理队。

#### F. 妖毒（低费飞弹 + 释放事件）

- 核心：螳螂妖（计时1 最低费发射器）、蜘蛛妖（气→妖毒）、狐仙（消耗1 双弹）、毒烟龟（每次妖毒释放触发相邻AOE）、尖啸鬼（按本波释放次数加伤）。
- 财宝：燕子镖（连击→2妖毒）、烈火毒（炎→妖毒加成）、狐尾、毒爪、断肠草（近战-6换妖毒+3次伤害）、鹤顶红（妖毒+3次伤害）。
- 思路：高频释放 → 尖啸鬼成长 + 毒烟龟连锁；或连击队（虾兵/蟹将/夜行者/鬼刀/咸鱼/孟极）+燕子镖转妖毒。

#### G. 墨杀（同行同列阵型 + 7点高伤）

- 墨客、墨灵（同行/同列必须有另一个墨灵）、白蛇妖（+3）、诗仙（山海地形）、伞（白蛇妖使墨客全场墨杀）、画纸（命中→气）、围杀（≥4墨灵贴身同一冒险者触发最大生命伤害）、煮鹤（消除3自然系永久+1）、千里江山图（额外1次）。
- 特点：依赖阵型/复制（墨灵、镜中鬼）与地形（诗仙），上限由“额外次数 × 单发加成”决定。

#### H. 落星（上方范围 + 9点高伤 + 成长）

- 飞星（计时1 落星+2流火后自消除）、古墓祭司（潜藏）、精卫（海单位落星+拆海）、观星者（消耗2 获得1~7个飞星）、三体（每3个飞星计时触发，对随机冒险者造成当前生命60%伤害）。
- 财宝：天文图（相邻目标1伤）、扫把星（1%直杀主目标）、拂尘（30落星+1永久成长）。
- 思路：观星者→飞星→三体/拂尘；飞星同时吃炎（流火）与落星成长，是炎/落星双修接口。

#### I. 潜藏 / 古墓

- 潜藏牌：夜行者（连击）、古墓军（纯标签）、古墓乐师（计时5弦锋）、百兽幡（自然系伤害+1光环）、古墓祭司（计时3落星）、古墓将（计时1 按场上潜藏数量多次远程攻击）、孟极（潜藏+重击+连击）。
- 组合：藏宝图（潜藏随从攻击后消除，累计4次→古墓将并消财宝）；草丛（百兽幡未上场也生效）。文本“潜藏=优先不上场”与古墓将/藏宝图按“场上潜藏”计数存在语义歧义，实际布阵规则**未确认**。

#### J. 物理 / 构造 / 自然 / 亡灵 / 恶魔 / 消除复制

- **物理乘区**：连击（虾兵/夜行者/蟹将/鬼刀/咸鱼/孟极）、重击（兵俑/猴王/鬼刀/大圣/孟极；金珊瑚/金齿轮/大锤）、群攻（蟹将/猴王/大圣/熊精；内丹/虎符/散射箭/骨头汤）、冲锋（虾兵/蟹将/朱厌/刑天/大圣）。
- **构造系**：兵俑+将俑（将俑计时1 全体兵俑+1攻；虎符让兵俑群攻）、机关兽（计时2 消除随机普通/稀有构造并获其攻击）、青玉龙（构造被消除时获其攻击）、试剑石（无法攻击，被消除时把攻击给相邻）、剑尊（消耗4 指定冒险者，场上所有远程构造系各攻击1次）、金齿轮（构造攻击重击）、剑诀（构造造成伤害10%额外1次）。
- **自然系**：玄蜂（计时2 随机1冒险者1伤害，每有1个自然系随从额外重复1次）、百兽幡、青狮精（计时2 消除所有普通自然系并获得等量元灵；人参果/煮鹤联动）。
- **亡灵系**：阴魂（计时1 对随机1冒险者造成波次值伤害并消除）、枯树（计时8 刷新术+阴魂）、无常（计时1 得阴魂）、孟婆（计时1 得3阴魂）、引魂灯（阴魂计时变全体）、烤乳猪（计时1 所有史诗/传说亡灵永久+1攻）、符纸（每3波亡灵伤害+2）、骨头汤（亡灵攻击按未上场概率群攻）。
- **恶魔系**：V6 随从文本没有出现“恶魔系”；但金珊瑚/毒爪以恶魔系为条件，说明阵营标签来自隐藏的 `LifeTypeEnum`（Human/Undead/Demon/Nature/Element），具体哪些随从属于恶魔系**未确认**。
- **消除/复制/招募闭环**：
  - 自消除：仙桃（刷新术）、元灵（补气）、阴魂（波次伤害）、巨蚌（随机史诗）、彼岸花（随机稀有）、飞星（落星+流火）、石狮（范围造山）、犰狳（计时10 仅写“消除该随从”）、青狮精（自然系→元灵）。
  - 被消除收益：大头妖（0~2消除术）、替身鬼（左侧稀有→复制不继承攻击）、神笔（同列复制不继承攻击）、试剑石（攻击转相邻）、机关兽/青玉龙（构造攻击转移）、鬼弩兵（任意消除永久+1攻）、判官（消除→6煞）、万魂幡（相邻死亡/消除→3煞）。
  - 主动财宝：玉如意（5玉魔像）、乾坤袋（3刷新+3消除）、铜镜（复制指定随从）、双鱼玉佩（复制所有普通随从）、赌徒的中指（招募1+2复制）、桃木令牌（招募3）、猴毛（`{0}`复制+`{1}`随机传奇冒险者）、怪谈小说（墨客+狐仙+3消除术）、方天画戟（选中随从吸收全场其他攻击并清空刷新/消除术）、大力丸（+3攻 2次）、杀威棒（消除选中的随从换同品质随机 4次）、定海神针（猴王→大圣）、鲤鱼尊（3锦鲤）。
- **计时事件/节奏轴**：稻农（计时3 触发场上所有黄金稻计时效果）、水车（计时2 触发玉雕师/铸剑师/稻农计时）、刀山（随从触发计时效果时对所有冒险者造成其最大生命1%伤害）、镰刀客（场上有随从计时归零时对相邻冒险者1点伤害）、三体（每3个飞星计时触发打60%当前生命）、镜中鬼（计时3 复制随机稀有随从）、加速（飞骸兽/穷奇/筋斗云）。
- **长线/计数成长**：玉魔像（攻击=本局获得玉魔像数`{0}`，玉雕师/玉如意供给）、拂尘（每30落星+1）、雪山（每4层洪+1%）、煮鹤（每消除3自然系墨杀+1）、幽冥花（每2波影龙+25%）、番天印（每次消除随从伤害+1）、鲲（消除非传说随从总攻击力→全体伤害`{0}`）、符纸（每3波亡灵+2）、蛊虫（波次≥10 非攻击伤害加成1→3）、香火（海龙王每10攻+1）、世家腰佩（每2财宝额外1次伤害）、金蟾（每财宝伤害+1）。

### 4.3 设计公式与数值规律

**随从模板覆盖（112）**：

| 模板 | 数量 | 分布/字段 | 与代码回调的对应（元数据核对） |
|---|---:|---|---|
| `[计时N]` | 57（50.9%） | N=1:13、2:19、3:6、4:6、5:7、8:2、10:2、18:2（中位2，均值≈3.5） | 57 张全部有 `OnTeamAfter`（57/57 精确相等） |
| `[消耗N]` | 9（8.0%） | N=1:2（狐仙/风蟒）、2:5（拳法家/观星者/修士/祸斗/怪石）、3:1（石距）、4:1（剑尊） | 9 张全部有 `OnKiSpend`（9/9 精确相等） |
| 无计时/消耗 | 46（41.1%） | 被动光环、攻击触发（OnTeamRunning 18）、被消除、纯标签 | 如巡山小妖/飞剑/兵俑/百兽幡等 |

- 计时 1–2 回合的牌占 57 张中的 **32 张（56%）**，是前期发动机；N=3–5 共 19 张是中期功能拐；N=8/10 共 4 张（枯树、巨蚌、彼岸花、犰狳）与 N=18 共 2 张（灵蛇、聚宝盆）是长线大件/终局件。
- 消耗牌没有内置冷却说明，只要气够即可反复触发；费用集中在 1–2，少数 3–4。9 张消耗牌全部由 `OnKiSpend` 处理，说明“费用→效果”是一等公民。
- 战斗标签：冲锋5、潜藏7、重击5、群攻4、连击6；其余为无模板被动/光环/触发牌（含 7 张连关键词/模板都不含的纯机制牌：木武童、蛛网、锦鲤、鼎、攻城弩、碎日弓、金蟾）。

**财宝模板覆盖（85）**：

| 触发模板 | 数量 | 机制/代表 |
|---|---:|---|
| 条件/成长（当/每/时/后/累计） | 35（41.2%） | 人参果、世家腰佩、燕子镖、剑锋、放射蛛丝、引魂灯、金珊瑚、内丹、魔剑、天文图、画纸、金齿轮、毒爪、伞、虎符、三体、散射箭、草丛、蛊虫、藏宝图、真气灌注、算盘、沉船宝箱、符纸、拂尘、雪山、刀山、幽冥花、白绫、剑诀、香火、春秋蝉、屠龙刀、骨头汤、煮鹤 |
| `[计时N]` 财宝 | 16（18.8%） | N=1×5（番天印/武功秘籍/鞭炮/木琴/木炭）、2×7（鲲/水车/锁妖塔/火海/堤坝/钟乳石/水灵珠）、3×2（补天石/筋斗云）、5×1（望远镜）、14×1（骨骰） |
| 点击主动 | 13（15.3%） | 玉如意、乾坤袋、铜镜、赌徒的中指、桃木令牌、定海神针、鲤鱼尊、双鱼玉佩、猴毛、大力丸、杀威棒、方天画戟、怪谈小说（13/13 有 `OnClicked`） |
| 光环/常驻 | 14（16.5%） | 小洞天、烈火毒、狐尾、锦缎、风铃、开山斧、断肠草、扫把星、阴沉木、大锤、鹤顶红、高山流水、焚琴、千里江山图 |
| 回合开始 | 3（3.5%） | 围杀、天地灵气、破碗 |
| 冒险者盗宝时 | 2（2.4%） | 滚木陷阱、喷火陷阱（一次性/2次后消除） |
| 波次结束 | 1（1.2%） | 神农鼎（得1元，元额外1次） |
| 被消除 | 1（1.2%） | 宝船（史诗随从被消除→海上随从得40%攻击） |

**专属点名（专属拐）密度**：85 件财宝中 **27 件（31.8%）** 的文本直接点名至少 1 个随从名；点名最多的是“狐仙”3 件，“墨客/百兽幡”各 2 件；其余 1 件（如世家腰佩→拳法家、剑锋→飞剑、武功秘籍→木武童、内丹→巡山小妖/黑鱼精、木琴→古墓乐师/琴妖、水车→玉雕师/铸剑师/稻农、伞→墨客/白蛇妖、虎符→兵俑/将俑、三体→飞星、散射箭→攻城弩、草丛→百兽幡、藏宝图→古墓将、沉船宝箱→黑咒像、幽冥花→影龙、香火→海龙王、屠龙刀→鬼刀、怪谈小说→墨客+狐仙）。

**数值规律**：

- 核心数值多为小整数/层数：伤害 1 / 3 / 4 / 5 / 7 / 8 / 9 / 10 / 9999；层数 +1/+2/+3/+4/+5；额外次数 +1/+2/+3；持续“永久+1攻”多为 +1/+2/+3。
- 概率档位集中：15%（木武童）、35%（海/火炉妖/人参果/真气灌注）、40%（破碗）、50%（内丹/画纸/算盘）、60%（鞭炮）、5%（怪石）、1%（扫把星）、8%（散射箭）、75%（定海神针海触发）；另有 25%（春秋蝉/幽冥花）、6%（大圣目标最大生命）、100%（影龙/回音壁/大锤/开山斧/焚琴等增伤/翻倍）。
- 动态模板：随从 1 处 `{0}`（玉魔像“当前已获得:{0}”）；财宝 7 处 `{0}/{1}`（番天印、鲲、猴毛、拂尘、雪山、幽冥花、煮鹤），代表“本局累计计数器”，文本由界面实时插值。
- 文本长度：随从效果平均 20.5 字、最长 41；财宝效果平均 26.5 字、最长 50；单卡通常只做 1 个主效果 + 1 个条件/代价，复合效果集中在消耗/计时发动机上。
- 外层乘区：同一机制常同时提供“层数/次数/单次增伤/额外触发/概率”五个正交乘区，例如煞有层数（煞元精/染煞熊）+触发次数（黑咒像/白绫）+总伤害倍率（影龙/幽冥花）+攻击转层（鬼刀/赤发鬼）+溢出转攻（魔剑），容易在对数层叠加后快速膨胀。

### 4.4 跨体系桥牌（文本精确出现≥2核心体系）

- 随从 12 张：狐仙（妖毒+流火）、蜘蛛妖（气+妖毒）、飞星（流火+落星）、白蛇妖（弦锋+墨杀）、金乌（元+炎）、火山灵（山+流火）、赤发鬼（煞+炎）、精卫（海+落星）、诗仙（山+海+墨杀）、舞狮（流火+弦锋）、火炉妖（炎+流火）、石距（海+洪）。
- 财宝 8 张：小洞天（气+元）、烈火毒（炎+妖毒）、画纸（气+墨杀）、狐尾（妖毒+流火）、补天石（山+海）、火海（炎+流火）、焚琴（炎+弦锋）、千里江山图（洪+弦锋+墨杀）。
- 其他跨体系连接（不靠关键词字面同时出现，而靠规则/事件）：元灵/黄金稻/山→气→蜘蛛妖/飞剑/神射/剑锋；剑锋气→攻击；定海神针海+猴王→大圣；香火海龙王攻击→海；春秋蝉地形变化→全体；稻农/水车/刀山/镰刀客计时事件链；舞狮外挂物理攻击→流火/弦锋；燕子镖连击→妖毒；毒烟龟/尖啸鬼按妖毒释放事件收益。

### 4.5 成型节奏

- **开局（1–2 回合计时）**：优先拿低计时发动机（石童子、海童子、螳螂妖、元灵、仙桃、阴魂、飞星、火炉妖、青蛇妖、墨客、将俑、古墓将、无常、烤乳猪）与 1 费计时财宝（番天印、鞭炮、木琴、木炭、武功秘籍）；资源包财宝（乾坤袋、玉如意、怪谈小说、桃李/铜镜等点击件）可直接定路线。
- **中期（2–4 回合）**：以 N=2 的 19 张牌为核心搭一个主体系：地形（石狮/补天石/水灵珠/白象精/龟长老）、气（黄金稻/蜘蛛妖/观星者/神射/拳法家）、煞（煞元精/染煞熊/判官/锁妖塔）、炎/流火（金乌/祸斗/火炉妖+狐仙）、弦锋（琴妖/帝江/白蛇妖/回音壁）、墨杀（墨客/墨灵/诗仙）、落星（古墓祭司/精卫/天文图）或物理（兵俑+将俑、剑尊/修士、攻城弩/碎日弓）。
- **中后期（5–10+ 回合）**：把“专属拐”财宝与核心牌对齐（27/85 点名财宝 + 条件成长财宝）；用消除/变现（试剑石、机关兽、青玉龙、判官、万魂幡、宝船、真剑/方天画戟）处理多余随从；用 `加速`/稻农/水车/刀山/镰刀客压缩计时。
- **终局**：N=18（灵蛇变白蛇妖/青蛇妖、聚宝盆 5刷新+5消除）、`{0}` 永久成长（玉魔像/拂尘/雪山/煮鹤/幽冥花/番天印/鲲）和一次性爆发（方天画戟吸收全场攻击、围杀最大生命、三体 60% 当前生命、扫把星 1% 直杀）。由于 `煞/炎` 波次结束清零、`洪/弦锋/阴魂` 吃波次值，V6 的成长曲线是“局内即时层数（煞/炎/气）+ 跨波永久计数（攻击/`{0}`）+ 波次值线性成长”三轨并行。

---

## 5. 美术

### 5.1 V6 精灵前缀与数量（`resources.assets`，共 2045 个 Sprite 中 V6 相关 198 个）

| 前缀 | 数量 | 有效索引（最大索引） | 尺寸 | 图集 Texture2D | 图集规格 |
|---|---:|---|---|---|---|
| `V6Teammate_` | 112 | 0..110 + 119（最大 119；缺 111–118 共 8 槽） | 31×31 | `V6Teammate` 310×372 | RGBA32(fmt4)，10×12 格，非压缩 |
| `V6MagicItem_` | 70 | 0..63 + {80,82,84,91,93,95}（最大 95；缺 64–79、81、83、85–90、92、94） | 18×18 | `V6MagicItem` 180×180 | RGBA32，10×10 格 |
| `V6EndlessItem_` | 14 | 0..13（连续） | 18×18 | `V6EndlessItem` 180×180 | RGBA32，占 y=144/162 两行 |
| `V6Enemy_` | 2 | 0, 1 | 31×31 | `V6Enemy` 310×248 | RGBA32，10×8 格（实际占 y=217 两个） |

- 全部 V6 图集的 Sprite 均为 `m_PixelsToUnits=100`、`pivot=(0.5,0.5)`、`settingsRaw=64`（无 packing rotation）、RGBA32 未压缩、无 mipmap，贴图像素流存放于 `resources.assets.resS`。
- 数量对账：
  - `V6Teammate_` 112 = `V6ChessText` 112 条（一一对应关系强，但未逐一配对 id→索引；8 个空槽 111–118）。
  - V6 财宝图标 = 70 + 14 = **84**，比 `V6ItemText` 85 条少 1 个（哪条复用/缺图**未确认**；另有资源路径字面量 `Item/V6MagicItem/MonkeyFur` 与 GameObject `MonkeyFur`）。
  - `V6Enemy_` 2 个 vs `V6EnemyText` 3 条（差 1，**未确认**）。
- 未发现其他 `V6*` 前缀的独立 Sprite/Texture；V6 相关的非前缀资源：
  - 关键词/地形/弹道同名或拼音缩写精灵（与 V1/V3 共用图集，归属未逐一确认）：`ki`(4×4)、`Mountain1/Mountain2/mountain2/mountain3/mountain4`(31×31)、`Sea`(31×31)、`mountainShow/seaShow`(20×13)、`Sha`/`ShaBig`(18×16/18×18)、`ShaSmall`(10×10)、`HONG`(18×16)/`HONGBig`(18×18)/`Hongsmall`(10×8)、`YANsmall`(10×10)、`YUAN2`(12×8)/`yuan`(18×16)/`yuanBullet`(10×10)、`evilPoison`(19×9)、`flowFire_0`(27×27)、`stringSharp`(23×25)、`HONG-export1..9`(163×163 九帧序列)、`shadowBall`(11×11) 等。
  - 命名显示 V6 的 UI/状态资源多为**拼音缩写 + 大小写混用**（`Sha/ShaSmall/HONG/Hongsmall/YANsmall/YUAN2/ki`），没有独立 V6 UI 前缀；通用 UI 仍用 V1 的 `selectChessTitle`、`commonKeywordBorder`、`Result_WinWave`、`Reslt_WinMore` 等。

### 5.2 像素统计（Pillow 逐 Sprite 解码）

| 批次 | n | 平均透明占比 | 半透明像素 | 不透明色数（均值/中位/范围） | 平均有效 bbox | 触边 |
|---|---:|---:|---|---:|---|---:|
| `V6Teammate_`(31×31) | 112 | 58.8% | 12 张有半透明，平均 0.52%，最高 11.8% | 8.5 / 8 / 3–16 | 24.0×24.9 | 1 |
| `V6MagicItem_`(18×18) | 70 | 50.6% | 0（alpha 二值） | 5.1 / 5 / 3–11 | 14.9×14.9 | 0 |
| `V6EndlessItem_`(18×18) | 14 | 53.5% | 0（alpha 二值） | 4.8 / 5 / 3–8 | 13.9×15.8 | 0 |
| `V6Enemy_`(31×31) | 2 | 59.0% | 0 | 7.5 / 7.5 / 5–10 | 20.0×27.5 | 0 |

结论：与 V1/V3 一致，V6 是 1× 低分辨率像素画；随从画布 31×31（有效约 24×25），财宝 18×18（有效约 15×15），硬边 alpha 为主（极少数随从有少量半透明过渡像素），颜色数中位 5–8，适合 Nearest 过滤。

样本 PNG（仅临时目录 `C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_exports\`，未入仓库）：

- `v6_unit_0.png`（V6Teammate_0，31×31，透明 553、不透明 406、半透明 2、bbox (5,3,29,28)、14 色）
- `v6_unit_1.png`（V6Teammate_1，31×31，透明 676、不透明 285、半透明 0、bbox (7,4,24,27)、15 色）
- `v6_unit_68.png`（V6Teammate_68，31×31，透明 402、不透明 559、bbox (1,5,30,28)、5 色）
- `v6_item_0.png`（V6MagicItem_0，18×18，透明 167、不透明 157、bbox (1,1,16,17)、6 色）
- `v6_item_1.png`（V6MagicItem_1，18×18，透明 180、不透明 144、bbox (3,1,15,17)、4 色）
- `v6_item_28.png`（V6MagicItem_28，18×18，透明 116、不透明 208、bbox (1,1,17,17)、6 色）
- `v6_endless_0.png`（V6EndlessItem_0，18×18，透明 177、不透明 147、bbox (3,1,16,17)、4 色）
- `v6_enemy_0.png`（V6Enemy_0，31×31，透明 442、不透明 519、bbox (5,1,26,29)、10 色）
- `v6_enemy_1.png`（V6Enemy_1，31×31，透明 692、不透明 269、bbox (6,2,25,29)、5 色）

### 5.3 动画与特效线索

- 全局 91 条 AnimationClip 中没有 V6 专属命名；最相关的是 `flowFireHit`（9 帧，12 fps，对应流火命中）；其余 `hit`（8 条，8–16 帧）、`smallHit`（8 帧）、`bigHit`（11 帧）、`explo`（3 条 9–12 帧）、`shoot`（8 帧）等被 V1/V3/V6 共享/复用。随从通用待机/跑动 `IDLE`（8/62 帧）、`Idle`（8 帧）、`run`（31 条，7–62 帧，主流 12 fps）。
- V6 弹道特效预制体结构与脚本：
  - `EvilPoisonEffect`（妖毒）：根节点 `EvilPoisonEffectScript` + `render`(SpriteRenderer+TrailRenderer) + `hit`(SpriteRenderer+Animator)。
  - `FlowFireEffect`（流火）：根脚本 + `render`(SpriteRenderer+ParticleSystem) + `hit`(SpriteRenderer+Animator，对应 `flowFireHit` 9 帧)。
  - `WindSnakeEffect`、`StringSharpEffect`、`MoKillEffect`、`FallenStarEffect`：根节点只挂各自脚本，子节点/渲染由脚本在运行时创建或通过字段（`render/clip/ps/hit/Data`）驱动；`FallenStarEffectScript` 有 `render/explo/needExplo/Data`，`MoKillEffectScript` 有 `clip/bullet/smallHit/bigHit/hitTime/Data`，`StringSharpEffectScript` 有 `render/clip/ps/hitRender`。
  - `V6.Script.Effect.Component.ShadowTrail`（V6 命名空间）：字段 `trailColors/eachDelay/render/shadows/posRecords`，方法 `Awake/run`，是残影拖尾类组件（推断用于弹道或墨杀/残影表现）。
- 地形/状态表现：`MountainBuff` 预制体 = 根 `MountainScript` + 子 `Mountain`(SpriteRenderer)；`SeaBuff` = 根 `SeaBuffScript` + `render`；`GroundBuffShow` = 根 `GroundBuffShowScript` + `render`。`KiInfusion` = 根 `KiInfusionScript` + `render`。V6 随从预制体（样本 StoneBoy/FairyFox/FlyStar/ShiJu/JadeRuyi/SwordEdge）统一为“英文枚举名根节点 + 卡牌脚本 + 子 `render` SpriteRenderer”，未在预制体上挂独立 Animator。
- 时序线索：`V6.Script.Common.Global` 有 6 个 `V6Time_*` 常量（evilPoison/stringSharp/flowFire/windSnake/MoKill/FallenStar）与 `v6Path_*`/`v6Pre_*` 路径前缀，说明 V6 五种弹道的节奏由协程/脚本时间常数驱动而非逐卡 AnimationClip；具体秒数不在元数据中，**未确认**。

---

## 6. 代码

### 6.1 V6 命名空间与关键类型（`global-metadata.dat` + `globalgamemanagers.assets` MonoScript）

`V6.Script.*` 命名空间只有 7 个核心类（其余为编译器生成的协程状态机与匿名类）：

| 类型（命名空间） | 关键字段 | 关键方法 | 说明 |
|---|---|---|---|
| `V6.Script.Model.Life.TeammateV6Base` | `<Ki>k__BackingField` | `get_Ki/set_Ki`、`get_V6Damage`、`loadComponent`、`GetCustomAttr/SetCustomAttr`、`SetKi`、`UseKi`、`OnKiSpend`、`AttackTarget`、`attackV6TargetDelay`、`evilPoisonAttackEffect`、`windSnakeAttackEffect`、`stringSharpAttackEffect`、`flowFireAttackEffect`、`moKillAttackEffect`、`fallenStarAttackEffect` | V6 随从核心基类/组件：气、V6 伤害、6 种弹道协程、攻击目标与延迟结算 |
| `V6.Script.Model.Life.TeammateV6CDBase` | 无字段 | `OnCheckAction/OnRunAction/OnTeamRunning/OnTeamAfter` | 计时型混入/基类回调（与 57 张 `[计时N]` 随从的 `OnTeamAfter` 对应） |
| `V6.Script.Model.Life.TeammateV6AttackBase` | 无字段 | `OnCheckAction/OnRunAction/OnTeamRunning` | 攻击/团队运行时触发的混入/基类回调 |
| `V6.Script.Model.Buff.GroundBuffBase` | `buffKey`、`render`、`isPositive`、`BuffInstanceKey`、`WaitDestory`、`ActiveFinish`、`BATTLE_MANAGER`、`BattlePos`、`Tag`、`showList`、`showSprite`、`isShowAnim`、`hasChangeMaterial` | `Init/Show/OnInit/GetName/GetInfo/Active/OnActive/showActiveAnim/CanOperate/onActiveFinish/notifyActiveFinish/Remove/OnRemove` | V6 地形 Buff 基类：绑定棋盘格 `BattlePos`、可显示/激活/移除/事件等待 |
| `V6.Script.Model.Battle.BattleRecordModel` | `InstanceKey`、`TargetType/TargetKey/TargetSprite`、`RecordType`、`SourceType/SourceKey/SourceSprite`（均 backing field） | 各 getter/setter、`.ctor` | 战斗记录数据模型（来源/目标/类型/实例），关联 `BattleUIManager.AddBattleRecord` 与 `BattleRecordScript/BattleRecordTargetScript`（推断用于伤害来源/日志展示） |
| `V6.Script.Effect.Component.ShadowTrail` | `trailColors/eachDelay/render/shadows/posRecords` | `Awake/run` | 残影/拖尾特效组件 |
| `V6.Script.Common.Global` | `Path_LocalV6`、`Path_GroundBuff`、`V6Time_evilPoison/stringSharp/flowFire/windSnake/MoKill/FallenStar`、6 组 `v6Path_*/v6Pre_*`、`v6path_ki/v6Pre_Ki`、`v6Path_GroundBuffShow/v6Pre_GroundBuffShow` | 8 个 `get_V6Pre_*` + `.cctor` | V6 路径/弹道时间/特效前缀常量 |

- 字符串字面量佐证：`Path_LocalV6` = `/Local/V6`，`Path_GroundBuff` 相关路径 `Buff/GroundBuff/`、`Effect/GroundBuff/GroundBuffShow`，弹道路径 `Effect/EvilPoisonEffect`、`Effect/StringSharpEffect`、`Effect/FlowFireEffect`、`Effect/WindSnakeEffect`、`Effect/MoKillEffect`、`Effect/FallenStarEffect`；资源模板 `Life/{0}Teammate/Normal`、`Item/{0}MagicItem/`、`Item/V6MagicItem/MonkeyFur`。
- `AttackTypeEnum`（V1.Script.Common）包含：`V6EvilPoison`、`V6StringSharp`、`V6FlowFire`、`V6WindSnake`、`V6MoKill`、`V6FallenStar`（6 种 V6 攻击类型）。
- 枚举/本地化类：`V1.Script.Common.Local.V6ChessText`（225 字段：value__ + 112×2）、`V6ItemText`（171）、`V6EnemyText`（7）、`V6keywordText`（15：value__、Ki、EvilPoison、Charge、Hide、StringSharp、FlowFire、MoKill、FallenStar、Mountain、SeaBuff、BuffEvilSprite、BuffFlood、BuffYuan、BuffYan）。`Local` 类字段 `V6ChessData/V6EnemyData/V6ItemData/V6keywordData/V6keywordInfoData` 与 `GetV6LocalContent/GetV6ChessLocal/GetV6EnemyLocal/GetV6ItemLocal/GetV6KeywordLocal/GetV6KeywordInfoLocal`。
- 全局命名空间 MonoScript 中另有 `LocalV6Chess/LocalV6Item/LocalV6Enemy/LocalV6Keyword` 4 个脚本引用，但 `global-metadata.dat` 的 TypeDefinition 中未找到同名类型（疑似遗留/未编译引用，未确认）。

### 6.2 200 个 V6 卡牌脚本与回调映射

- `V6ChessText` 的 112 个英文枚举名、`V6ItemText` 85 个、`V6EnemyText` 3 个，**全部能在 MonoScript 中找到同名 `*Script`（112/112、85/85、3/3，共 200 个）**；均在全局命名空间（`ns=''`），与 V1/V3 脚本混在同一程序集。
- 每个 V6 卡牌脚本都有 `GetName/GetInfo`（200/200）；112 张随从全部有 `OnTeammateAttrInit`（112/112）。
- 回调与文本模板精确对应（证据链）：
  - `[计时N]` 57 张 ↔ `OnTeamAfter` 57 张（集合完全相等）；其中 `OnTeamRunning` 18、`OnCheckAction` 1（试剑石）、`modifyAttack` 7。
  - `[消耗N]` 9 张 ↔ `OnKiSpend` 9 张：拳法家(Boxist)、狐仙(FairyFox)、风蟒(WindSnake)、观星者(StarWatcher)、修士(Friar)、祸斗(HuoDou)、剑尊(SwordLord)、怪石(StrangeStone)、石距(ShiJu)。
  - 点击财宝 13 张 ↔ `OnClicked` 13 张；83/85 财宝有 `OnCheckAction/OnRunAction`（仅 `RollingTrapScript` 滚木陷阱、`FireTrapScript` 喷火陷阱没有这对回调，只实现 `GetName/GetInfo`，说明盗宝陷阱由战斗管理器特判）；财宝 `modifyAttack` 10 张。
  - 敌人脚本：`EnemyFrostGuardScript`（`OnEnemyInit/OnExceteDead`）、`EnemyGunWizardScript`（`OnEnemyInit/OnQulityInit/OnCheckAction/OnReadyAction`）、`EnemySanctifierScript`（`OnEnemyInit/OnCheckAction/OnReadyAction`），方法名分别对应死亡时/回合准备/开始行动，与 3 条敌文一致。
- 预制体抽样：`StoneBoy/FairyFox/FlyStar/ShiJu/SwordEdge/JadeRuyi` 根节点只挂对应 `*Script`，子 `render` 挂 SpriteRenderer；未在场景/预制体样本中看到 `TeammateV6CDBase/AttackBase` 单独对象。更可能是**继承/基类或运行时组件装配**，但元数据未解析 parent 索引，继承方向**未确认**。

### 6.3 地形 GroundBuff 与全局 Buff 模块

- `GroundBuffBase` 核心字段：`BattlePos`（棋盘位置）、`Tag`、`buffKey`、`BuffInstanceKey`、`render/showSprite/showList`、`WaitDestory`、`ActiveFinish`、`WaitDestory`、`isShowAnim`、`hasChangeMaterial`；核心方法 `Init→Show→OnInit/Active→OnActive/showActiveAnim/CanOperate`，结束回调 `ActiveFinish→onActiveFinish/notifyActiveFinish`，移除 `Remove/OnRemove`。
- 具体地形脚本：`MountainScript`（`OnInit/GetName/GetInfo/OnActive/OnRemove`）与 `SeaBuffScript`（同 5 个回调）实现山/海行为；预制体 `MountainBuff`/`SeaBuff` 根节点挂脚本，子节点挂 SpriteRenderer。
- 战斗管理器挂载点（`BattleManager` 字段/方法）：`GroundBuffs`、`groundBuffActiveList`、`GroundBuffManagerName`、`OnGroundBuffChange`、`V6GroundBuffReady`、`V6LoadGroundBuff`、`loadGroundBuff`、`AddGroundBuff`、`RemoveGroundBuff`（两个重载）、`HasGroundBuff`、`GetEmptyGroundList`、`groundBuffFinish`；存档模型 `PlayingRecordModel.GroundBuffs` 持久化地形状态。
- 全局 Buff 脚本：`BuffYanScript`（`modifyAttack/waveFinish` → 炎增伤+波次清零）、`BuffYuanScript`（`heal/cast` → 元的气与治疗）、`BuffFloodScript`（`cast` → 洪全体伤害）、`BuffEvilSpriteScript`（`AddRound/waveFinish/OnRemove/cast/hit` → 煞层数/buff 生命周期）；与 4 条全局计数关键词（煞/洪/元/炎）一一对应（推断）。
- 状态 UI：`TeammateStatusScript`（字段 `roundNum/chargerNum/charging/kiStatus`，方法 `Init/ChangeRound/EnableRound/InitCharger/ChangeCharger/SetKi`）与 `StatusQIScript`（字段 `QIs/Container`，方法 `Init/SetKi`）负责显示气的层数；`KiInfusionScript` 监听 `kiUsed`（真气灌注财宝）。

### 6.4 其它 V6 相关全局脚本

- 弹道/地形/状态脚本（不在 `V6.Script` 命名空间但命名/路径与 V6 直接对应）：`EvilPoisonEffectScript`、`FlowFireEffectScript`、`StringSharpEffectScript`、`WindSnakeEffectScript`、`MoKillEffectScript`、`FallenStarEffectScript`、`MountainScript`、`SeaBuffScript`、`GroundBuffShowScript`、`BuffYanScript`、`BuffYuanScript`、`BuffFloodScript`、`BuffEvilSpriteScript`、`TeammateStatusScript`、`StatusQIScript`、`KiInfusionScript`、`FlyingSwordScript`（V6 飞剑，含 `chargeKi`）。
- `BattleManager` 的 V6 集成点：字段 `OnKiUsed`、`GroundBuffs`、`groundBuffActiveList`；方法 `V6NotifyTeammateRemove`、`V6GroundBuffReady`、`V6LoadGroundBuff`、`loadGroundBuff/AddGroundBuff/RemoveGroundBuff/HasGroundBuff/GetEmptyGroundList/groundBuffFinish`、`add_OnKiUsed/remove_OnKiUsed/NotifyUseKi`、`add_OnGroundBuffChange/remove_OnGroundBuffChange`。
- `BattleManager` 的通用事件总线还暴露 `OnChessCountdownZero/OnTeammateForceCast/OnEnemyDead/OnRemoveTeammate/OnAddTeammate/OnModifyAttack/OnCirtAttack/OnComboAttack/OnAoeAttack/OnBeforeSingleAttack/OnAfterSingleAttack/OnAfterPhysicalAttack/OnBuffAdd/OnGroundBuffChange/OnKiUsed`，V6 卡牌脚本通过各自回调（`OnTeamAfter/OnKiSpend/OnTeamRunning/beforeAttack/afterAttack/modifyAttack/enemyDead/teammateRemove/buffAdd/waveFinish` 等）挂接。
- `BattleUIManager` 有 `AddBattleRecord`、`BattleRecordScript/BattleRecordTargetScript` 与 `BattleRecordModel`，推测 V6 新增了结构化战斗记录（来源/目标/类型）用于伤害归因 UI；其具体显示形态未实机验证。

---

## 7. 与其他两模式的主要差异（简短）

| 维度 | V1 入口 | V3 入口 | V6 入口 |
|---|---|---|---|
| 本地化表 | Chess 124 / Item 148 / Enemy 54 / Keyword 33+Info 27 / Ring 12 / UI 99 / Process 7 | Chess 131 / Item 93 / Keyword 17+Info 17 / NumberKeyword 4+Info 4 / Status 2+Info 2 | Chess 112 / Item 85 / Enemy 3 / Keyword 14+Info 14；无独立 UI/Process/Ring/Status/Number 表 |
| 入口内容 | 暗黑西幻/克苏鲁（白骨、僵尸、克苏鲁）；Boss1 巴巴托斯 | 科幻实验/怪物（抱脸虫、机枪、污染、充能）；Boss2 弗兰肯斯坦 | 中国神话（山海经/西游/封神/民间志怪）；Boss3 西王母（推断） |
| 核心系统 | 33 关键词、魔戒 12、火球/暗影弹/死亡波等 20+ 伤害类型、刷新/消除术、金币式选牌感较弱 | 灵感/蓄力/充能计数、子弹/射线/爆炸/电弧/恶咒、污染/灼烧状态、跨表共享“消耗气” | **GroundBuff 地形（山/海）** + 气双职责 + 煞/洪/元/炎四计数 + 5 类飞弹关键词（代码 6 类含 windSnake） |
| 资源/美术 | `teammate_`(100)+`teammate120_`(22)、`magicItem1_`(78)、`enemy_`(47)、`endlessMagicItem_`(24)、`levelMagicItem_`(20) | `v3Enemy_`(117)+`v3EnemyExpand_`(14)、`v3Item_`(71)+`v3ItemExt_`(4)+`v3Unlimite_`(18) | `V6Teammate_`(112)、`V6MagicItem_`(70)+`V6EndlessItem_`(14)、`V6Enemy_`(2) |
| 代码隔离 | `V1.*` 命名空间 + 既有全局 Manager；`loadKeyword` | `V3.*` 命名空间 + `TeammateV3Base/CD/Attack` + `StatusCounterBase` | `V6.*` 命名空间（7 类）+ `TeammateV6Base/CD/Attack` + `GroundBuffBase` + 200 张卡脚本；无独立 `LocalV6*` 类型定义 |

名称交集：V6 与 V1/V3 的 Chess/Item 名称集合均为 0 交集（V1/V3 也基本 0）；三套卡池、美术、关键词完全平行，但共用战斗状态机、Manager、UI 场景和通用关键词表。

---

## 8. 可借鉴点与风险

### 可借鉴点

1. **“关键词只读、组合正交”**：14 个关键词每个一句话可解释，但地形（位置）× 状态层数（数值）× 飞弹形状（目标空间）三轴相乘，产生远大于关键词数量的 BD 空间。
2. **地形是可交互的公共棋盘资源**：山/海既能造、能吃、能拆、能触发事件（春秋蝉），又自然连接气（山）与永久攻击（海）；比纯数值光环更有摆位和运营空间。
3. **统一资源双职责**：气既是普攻增伤又是 `[消耗N]` 费用；配合 `OnKiUsed/OnKiSpend` 事件与 9 张消耗牌，天然形成“攒 vs 花”的决策。要复用需加次数/上限/动画节拍保护。
4. **模板与回调一一对应**：计时 57 张 ↔ `OnTeamAfter` 57 张，消耗 9 张 ↔ `OnKiSpend` 9 张，点击财宝 13 张 ↔ `OnClicked` 13 张；数据侧用文本模板，代码侧用固定回调，易做校验/自动化测试（可从文本生成校验规则）。
5. **跨体系桥牌密度高**：随从 12 张 + 财宝 8 张直接跨核心体系（狐仙/白蛇妖/飞星/诗仙/石距/金乌/赤发鬼/千里江山图/补天石等），让每次选牌都有 2–3 条转型路线。
6. **“消除/复制/献祭”正收益闭环**：大量自消除产出（仙桃/元灵/阴魂/飞星/石狮/青狮精）与被消除收益（大头妖/替身鬼/神笔/试剑石/机关兽/青玉龙/鬼弩兵/判官/万魂幡）形成“生-送-回收”引擎；复制普遍注明“不继承攻击力”防止指数攻击膨胀，方天画戟作为唯一吸收全场攻击的终局件。
7. **数值模板离散化 + 动态占位符**：计时 N 取 1/2/3/4/5/8/10/18，概率集中在 15/35/40/50/60%，成长用 `{0}` 实时插值（玉魔像/番天印/拂尘/雪山/幽冥花/煮鹤/鲲/猴毛）；便于 UI 统一和平衡预期管理。
8. **美术管线极轻**：31×31 随从 + 18×18 图标，RGBA32 图集、10 列网格、硬边低色数（中位 5–8 色），适合低成本快速扩充卡池。

### 风险 / 待确认

- **V6 入口/Boss 绑定**：静态数据只能从编号+题材+三 Boss 名推断“西王母=第 3 入口=V6”；实机点选验证才能 100% 确认。V6 没有独立关卡/波次/UI/终局文本表，胜利条件与总波数沿用共享逻辑，V6 专属终局条件**未确认**。
- **关键词跨表依赖**：V6 文本使用 `[消耗N]/[重击]/[群攻]/[连击]/[刷新术]/[消除术]/[加速]/[自然系…]`，但这些定义不在 `V6keywordText(_Info)`；工具链若只加载 `Local/V6` 会缺 Tooltip/高亮，需聚合 V1/V3 表。
- **潜藏语义歧义**：关键词写“优先不上场”，但古墓将/藏宝图/百兽幡相关文本以“场上/潜藏随从”计数；实际部署规则需实机确认。
- **文本-实现偏差/极性**：`windSnake` 是代码第 6 种 V6 攻击类型但不在 14 关键词表；冰霜守卫死亡给玩家随从永久+3攻的“正收益敌人”极性需确认是否为特殊规则或文案/配置错误；`元` 治疗敌方冒险者 5% 是明确双刃，需要 UI/新手提示避免误读。
- **循环/滚雪球风险**：狐仙+风铃+高产气（山/黄金稻/元/小洞天）可把气循环成大量妖毒/流火；观星者→飞星→三体+拂尘成长；煞的层数/次数/倍率/攻击转层/魔剑溢出/幽冥花多乘区；复制（神笔/双鱼/铜镜/赌徒/猴毛）+ 方天画戟吸收全场攻击；扫把星 1% 直杀、围杀最大生命、三体 60% 当前生命。需要气上限、每回合触发次数上限、概率独立事件和明确结算顺序文档。
- **结算顺序敏感**：相邻/同行同列/上方位置，山/海生成/移除/覆盖，计时归零事件链（稻农/水车/刀山/镰刀客/三体），攻击事件（舞狮/毒烟龟/尖啸鬼），回合开始（山/海/围杀/天地灵气/破碗/净化者），波次结束（煞/炎清零、神农鼎），消除/死亡（判官/万魂幡/冰霜守卫/青玉龙/宝船）——都必须有确定顺序表，否则同阵容摆位伤害差数倍。
- **专属拐与随机性**：27/85 财宝点名具体随从，抽不到核心牌时接近白板；加上 1%/5%/8% 赌狗件，方差大，建议保底/重铸/多用途兜底。
- **数据/资源坑**：
  - ID 分段混排（Chess/Item/Enemy 均非连续），效果 id 固定 +10000，跨语言一致但对接/排序/反查易错。
  - 图标与文本不完全对齐：V6 财宝图标 70+14=84 vs 文本 85（差 1）；V6 敌人图标 2 vs 文本 3（差 1）；财宝图集索引缺 26 槽、随从缺 8 槽；`V6Enemy_` 图集实际只占 2 个格子。
  - `LocalV6Chess/Item/Enemy/Keyword` MonoScript 引用存在但元数据无同名类型；`V6.Script` 命名空间很薄，200 个卡牌脚本散落全局命名空间；大量代码依赖 `{0}` 文本占位与动态枚举 id，重构/校验成本高。
- **资源体积与重复**：V1/V3/V6 三套卡池、图集、200 张卡脚本全部进同一资源包；虽然硬边小图省内存，但 3 套内容都需五语言本地化与 QA 覆盖，后续扩展（V8/Endless/DLC）会继续叠加。建议新项目按数据驱动 + 可组合 Effect 解释器替代“每张牌一个 Script”，并把资源地址化/按模式裁剪。

---

### 附：本次只读验证的产物（均在临时目录）

- 文本提取：`C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_v6_full.txt`、`v6_stats.txt`、`v6_kw_exact.txt`
- 代码扫描：`v6_deep.txt`、`v6_scripts_meta.py` 输出 `v6_scripts_summary.txt`/`v6_scripts_focus.txt`、`v6_callbacks.txt`、`v6_scripts_focus.txt`
- 入口/UI 证据：`level6_hier.txt`、`level6_scripts.txt`、`scene_strings.txt`、`mode_evidence.txt`
- 美术样本：`C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_exports\v6_unit_0.png`、`v6_unit_1.png`、`v6_unit_68.png`、`v6_item_0.png`、`v6_item_1.png`、`v6_item_28.png`、`v6_endless_0.png`、`v6_enemy_0.png`、`v6_enemy_1.png`、`v6_art2.txt`
