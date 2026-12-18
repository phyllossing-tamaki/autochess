# 《魔王终局》V3 模式单独拆解（EndOfBoss）

> 对象：Steam 安装目录 `D:\steam\steamapps\common\魔王终局`（可执行 `EndOfBoss.exe`，Unity IL2CPP）。
> 方式：只读拆解；未修改游戏目录、未复制素材入仓、未 git 提交。样本 PNG / 统计 JSON 仅写入系统临时目录：
> `C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_v3_exports\`
> 日期：2026-12-17。
> 视角：**把 V3 当作独立入口玩法模式从头分析**，不按“旧版本”处理；V1/V6 只在末尾做简短差异对比。

---

## 结论摘要（给面板用）

- 独立入口（克苏鲁＋科学实验）：131 随从/93 财宝/17 关键词＋4 数字词＋2 状态。
- 68 随从、25 财宝用[计时N]，13 张[充能X]，7 张[蓄力]；能量/闪电/灵感按释放次数充能。
- 流派：电系充能、腐败×污染、灼烧爆炸、构造怪人、树鱼变身、灵感经济、蓄力成长。
- 美术：5 图集 224 精灵（31/18px）；代码 V3.Script.Model 4 类＋224 逐卡脚本＋8 弹道脚本。

状态: 完成

---

## 1. 模式定位与入口玩法

### 1.1 定位与题材

- **独立内容模式**：V3 使用自己的本地化目录 `Local/V3`、自己的加载函数、自己的随从基类/弹道类型/美术图集，与 V1/V6 内容零交集、ID 从 1 重新占位。不是 V1 或 V6 的版本迭代。
- **题材**：克苏鲁（黄衣信徒/黄之印/黄之化身/全知之妖、达贡/深潜者/怪渔夫、夺心魔、伊斯人、夜光蝶、星之彩、蠕行变异）＋ 疯狂科学/构造（侏儒与侏儒科技、晶体矿、机器人、炸弹/电锯/机枪怪人、科学怪人式的“强化”、电/能量/射线武器）＋ 实验惊悚（实验对象、鲜活躯干、微光、复生者、僵尸新娘/新郎、木乃伊、食人花、圣诞/新年客串卡）。
- **玩家视角**：玩家指挥“随从”（怪物/邪神/构造体），敌方为“冒险者”。效果文本中的“冒险者”= 敌方单位（受击、获得污染/灼烧、被消除/被清场），并非可用随从。
- **规模**：官方本地化表：随从 131、财宝 93；V3 命名美术精灵 224 个（见第 4 节），V3 相关代码类 250+。

### 1.2 如何开局 / 入口结构

可直接从代码/元数据确认的入口差异：

| 入口环节 | V3 证据 | 说明 |
|---|---|---|
| 本地化目录 | `Local/V3/`（8 张基础表×5 语言=40 个 txt） | V1 为 `Local/V1`，V6 为 `Local/V6`；互不共享文本 |
| 本地化加载 | `V1.Script.Common.Local.Local`：`GetV3LocalContent / GetV3ChessLocal / GetV3ItemLocal / GetV3KeywordLocal / GetV3NumberKeywordLocal / GetV3StatusLocal` 及对应 4 语言重载；`Local` 持有 `V3ChessData/V3ItemData/.../V3StatusDataInfo` | V3 独立 8 张表的内存缓存 |
| 关键词加载 | `V1.Script.Core.GameManager.loadV3Keyword` | 与 `loadKeyword/loadV6Keyword` 并列，V3 关键词表单独加载 |
| 战斗初始化钩子 | `BattleChessManager.V3TeammateSetup`；`BattleManager.V3MagicReady` | 与 `V4BeforeInit / V6GroundBuffReady` 等同级的多模式钩子；V3 在队友布阵与财宝就绪各有专属入口 |
| 资源路径 | `V3.Script.Common.Global`：`Path_LocalV3`、`V3_Path_statusCounterManagerPath`、`V3_Path_CorruptBullet/ElecArc/V3Flash/V3BoomBullet/EvilCurseBullet/RayBullet`、`V3EffectPath_BlackBullet/PhyicalBullet/Energy`、8 个 `V3Time_*` | V3 状态计数器、弹道、特效、时长均独立配置 |
| 全局参数 | `V3.Script.Common.Global` 另含 `V3Path_StatusCounterInfo`、`V3Time_Flash/CorruptBullet` 等 | 与 V1 `Global`（143 字段）分开 |
| 菜单入口线索 | `GameMode` 枚举：`NormalGame / UnlimitGame / BloodGame`；`SelectModeManager`、`NormalModeSelectScript`、`UnlimitModeSelectScript`、`BloodModeSelectScript`（含 `btnBoss1/2/3`）；V1 `ProcessText` 3 个 Boss 名：巴巴托斯 / 弗兰肯斯坦 / 西王母 | 游戏有普通/无尽/血战三种 GameMode 与 3 个 Boss 入口；V3 无独立 UI/Process 文本表，复用公共 UI。V3 与“Boss2/弗兰肯斯坦”题材吻合，但代码元数据中**未直接确认** V3 对应菜单第几个 Boss（标为未确认） |

> V3 没有 `V3EnemyText / V3RingText / V3UIText / V3ProcessText`；本地化只有第 2 节列出的 8 张表。

### 1.3 胜负条件与一局流程

- V3 表内没有独立胜负/流程说明文本；从通用代码骨架与 V3 文本可确认的流程：
  1. 选择模式/关卡 → 进入战斗棋盘（`BattleManager` 的 `Step` 状态机：`StageReady → PlayerOperate → ChessSetup → MagicItemReady → TeamReady → TeamRunning → TeamCountdown → TeamAfter → BuffRunning → EnemyCheck/Countdown/Ready/Running/After → RoundFinish → WaveFinish → Result`）。
  2. 战斗前/每波后可招募随从（`刷新术` 刷新选项、`消除术` 消除场上随从，`BattlePlayerManager` 管理 `refreshTimes / deleteTimes / hp`）。
  3. 战斗阶段：随从按普攻/攻击词条/技能自动攻击“冒险者”；同时 `TeammateV3CDBase` 等推进每个单位的 `[计时N]` 冷却与触发。
  4. 敌方冒险者会按倒计时“盗宝”——V3 财宝 `切割陷阱`（49）/`激光陷阱`（3053）明确写“冒险者盗宝时触发，防止此次伤害……”，说明沿用“保护宝钻/防止冒险者偷取宝钻”的波次防守规则。
  5. 清完波次即 `WaveFinish`；`BattleWaveManager.CheckWin / CheckEnemyAllDead / IsWinWaveEariler` 判定；持久化由 `SaveGame / SaveWin / SaveLose` 与 `PlayingRecordModel.GeneratedLifesV3` 负责。V3 专属难度曲线/失败 CG 文本未在 V3 表中，**未确认**。

---

## 2. 本地化表统计与核心内容

### 2.1 文件与条目统计

`Local/V3/` 共 **8 张基础表 × 5 语言（简体/繁体/英/西/俄）= 40 个 `.txt`**；每个语言条目数完全一致，键集合一致（Chess/Item token 表差集为 0）。格式统一为 `id|||文本`，UTF-8 带 BOM。命名条目与说明条目约定：`名称 id` 与 `说明 id + 10000`（四位 ID 同理：如 `1044` ↔ `11044`、`3099` ↔ `13099`）。

| 表 | 命名/说明条目 | 有效 ID | 作用 | 备注 |
|---|---:|---:|---|---|
| `V3ChessText_*` | 131 名称 + 131 说明 = 262 行 | 131 | 随从名 / 效果 | 单语言文件 9.8 KB（简中） |
| `V3ItemText_*` | 93 名称 + 93 说明 = 186 行 | 93 | 财宝名 / 效果 | 9.0 KB |
| `V3keywordText_*` | 17 + 0 | 17 | 关键词名 | 1 灵感、4 蓄力、5 子弹、101 能量、102 闪电、103 电弧、104 危险扳手、105 打火机、201 惊骇、202 腐败、301 射线、302 强化、401 恶咒、402 爆炸、501 核地雷、502 失控重机枪、503 自动轻机枪 |
| `V3keywordText_Info_*` | 17 | 17 | 关键词解释 | 与上表同 ID |
| `V3NumberKeywordText_*` | 4 | 4 | 数字关键词名 | 1 闪电充能 / 2 灵感充能 / 3 能量充能 / 4 消耗 |
| `V3NumberKeywordText_Info_*` | 4 | 4 | 数字关键词解释 | 1-3 为“该随从在场时，X 每生效 {0} 次则触发对应效果”；4 为“消耗持有的 {0} 个气,并触发特定效果” |
| `V3StatusText_*` | 2 | 2 | 状态名 | 1 污染 / 2 灼烧 |
| `V3StatusText_Info_*` | 2 | 2 | 状态解释 | 污染：受到伤害 +1，首次达到 4 层受到当前生命值 50% 伤害；灼烧：回合开始时每层使冒险者受到最大生命值 2% 伤害 |

**未提供 V3 专属**：Enemy（敌人/冒险者）、Ring（魔戒）、Process（流程/引导）、UI 表；V3 的敌人与通用 UI 走公共/其他表，本地化范围内查无 V3 Enemey 表（未确认具体复用路径）。

**字段/编码规律**：

- 四位 ID 的千位分段：V3 随从 `1xxx`=38、`2xxx`=30、`3xxx`=23，另有 2–3 位旧号 40（`<100` 36 + `1xx` 4）；财宝仅 2 位（67）与 `3xxx`（26）两段。结合进化链（树苗 10 → 小树 1009 → 大树 2008 → 古树 3007）与“3xxx 财宝 25/26 实现 `QualityInfoInit`”，判断千位分段=品质/档位（1/2/3 档），2–3 位数是早期/特殊补充号；准确到“普通/稀有/史诗/传说”的映射未在 V3 文本里写出，标为**推断**。
- 名称/说明 ID 用 `+10000` 关联；`1044` 的说明是 `11044`，`3099` 的说明是 `13099`。

### 2.2 随从（V3ChessText）全表脉络

131 条按模板归类（每条取主模板；共 131）：

| 模板 | 数量 | 说明 | 代表 |
|---|---:|---|---|
| `[计时N]` 触发 | 68 | 技能独立冷却；常见带变身/召唤/释放飞弹/消除自身 | 树苗、水晶矿、科学家、机枪怪人、凤凰、时间机器、达贡 |
| 被动 / 其它 | 32 | 攻击/被消除/相邻死亡/光环/属性修正 | 抱脸虫、白骨乌鸦、复生学者、吹笛人、夕、毁灭体 |
| `[充能X]` 触发 | 11 | 按闪电/灵感/能量“生效次数”触发，无计时 | 鲜活躯干、复生者、科学家、机枪机器人、能量炮台、差分机、星之彩、机械暴龙、瓶中小人、扭曲肉团、杀戮机器人 |
| 纯攻击词条（+触发条件） | 10 | 重击/连击/群攻 或攻击时触发 | 恶魔斥候、恶魔战士、狮鹫、电锯怪人、秋女王、圣诞树 |
| `[蓄力]`+攻击词条 | 5 | 蓄力 + 重击/连击/群攻 | 深潜者、拜亚基、木乃伊战士、变异体、收割者 |
| 纯 `[蓄力]` | 2 | 仅蓄力 | 火鸡、白骨杀手 |
| 无效果（白板） | 3 | 文本=“无” | 僵尸熊(41)、破靴子(58)、鱼骨(59) |

攻击词条出现次数：`[连击]` 7、`[重击]` 7、`[群攻]` 6；`[蓄力]` 共 7 张。`连击/重击/群攻` 不在 V3 关键词表，复用 V1 `KeywordText` 定义（连击=攻击后额外攻击一次且不可重复触发；重击=攻击时 50% 概率当次攻击力翻倍；群攻=范围攻击）——V3 文本只写标签、解释继承 V1。
`[计时N]` 数值分布（68 条）：1:10、2:18、3:15、4:7、5:5、6:4、7:2、8:3、10:2、12:2；均值 3.68，中位 3，最大 12。可见设计明显集中在 **2–3 回合**，长计时（10–12）留给超模终结/变身（圣甲虫 12、大树 12、封印石棺 10、怪渔夫 10、凤凰灰烬计时 12）。

**按功能主题抽样（全表 131 条，以下为代表性分组）**：

| 主题簇 | 随从（ID 名称） | 核心文本摘要 |
|---|---|---|
| 灵感/刷新术 | 咬人书(2)、学生(20)、脑怪(1047)、疯诗人(3104)、全知之妖(3101)、复生学者(2098)、魅惑菇(117)、瓶中小人(3102) | 被消除/计时产灵感；灵感充能触发；灵感额外生效 +2/+3；按灵感层数重复 |
| 能量/晶体 | 晶体矿(12)、微光(30)、晶元素(1068)、水晶蟹(1056)、晶体炉(2093)、毁灭体(2121)、星星恶魔(2120)、老木乃伊(39) | 晶体矿=能量电池随从；能量每生效额外 1~2 次；能量造成伤害 +2；按场上能量层数/本局获得晶体矿次数结算 |
| 闪电/电弧 | 云小鬼(1045)、负电体(32)、正电体(31)、球状闪电(36)、雷电教授(2084)、闪电幽魂(1079)、雷霆蜥蜴(2085)、铜魔像(2094)、海元素(1074)、海潮领主(3111) | 产闪电/电弧；闪电额外生效与 +目标；闪电伤害 +2；被闪电击中时反放电弧；正负电体计时互指 |
| 子弹/构造/怪人 | 幻影火枪(34)、侏儒(14)、侏儒安保(1011)、侏儒矿工(1013)、科学家(1055)、炸弹怪人(2050)、电锯怪人(2051)、机枪怪人(3052)、机枪狂人(3054)、机枪机器人(1071)、杀戮机器人(1070)、能量炮台(1072) | 释放子弹；计时变身/产出；科学家按灵感充能强化怪人；攻击力驱动的子弹/电弧重复 |
| 腐败/恶咒/惊骇/污染 | 魔脚(37)、小恶魔(23)、巫婆(1124)、鬼婆(2097)、达贡(3099)、黄之化身(3100)、黄衣信徒(19)、黄之印(18)、全知之妖(3101)、夺心魔(1048)、吹笛人(3103)、魅惑菇(117) | 对相邻/边缘/角落/全体施放腐败/恶咒；让冒险者获得污染层数；按历史黄之印数量释放恶咒；惊骇 +1 次且伤害 +10 |
| 灼烧/爆炸/火 | 焦尸(43)、纵火妖(1044)、炎之精(2092)、炸弹鱼(2063)、爆桶(35)、炸弹狂人(2024)、凤凰(3106)、夕(3131)、星之彩(3108)、星之彩/机械暴龙 | 2 层灼烧；按灼烧总数打 3 个随机目标；立刻触发并重复灼烧；爆炸伤害 +3 且按攻击力成长 |
| 亡灵/木乃伊/鱼/自然 | 僵尸新娘(1077)/新郎(1078)、老木乃伊(39)、木乃伊战士(1075)、木乃伊神官(2095)、四门徒(2126-2129)、水晶鱼(1060)、黄金鱼(3062)、垂钓者(1066)、怪渔夫(22)、深潜者(1021)、树苗(10)/小树(1009)/大树(2008)/古树(3007)、圣诞树(3130) | 种族/系别伤害 +2（亡灵/自然/构造/恶魔四门徒）；成对或成链变身；按品质给传说随从；树/鱼进化 |
| 蓄力/永久成长 | 火鸡(17)、白骨杀手(122)、深潜者(1021)、拜亚基(1046)、木乃伊战士(1075)、变异体(2082)、收割者(3114)、狂暴巨兽(3105)、骨龙(2096)、黑法老(3113) | 蓄力+攻击词条；射线/电弧释放时概率永久 +1 攻；相邻死亡/消除时永久 +1 攻 |

**编号/命名遗留**：内部枚举（`V3ChessText`）英文名可读，如 `FaceHuggerScript`=抱脸虫、`ScientistScript`=科学家、`ColorSpace`=星之彩、`Ogress`=鬼婆、`CorruptQueen`=秋女王；但 `Generator`、`OddDoctor`、`Punisher` 等与中文名非直译。未将其硬对齐全部 131 条中文。

### 2.3 财宝（V3ItemText）全表脉络

93 条按触发方式归类：

| 类别 | 数量 | 说明 | 代表 |
|---|---:|---|---|
| 被动/常驻修正 | 46 | 修改攻击 `modifyAttack`、光环、事件监听、具名支援 | 破片手雷、催化剂、头脑风暴、超导体、狙击镜、金石板、黄之权柄、蝴蝶效应、战斗眼镜 |
| `[计时N]` | 24 | 自身冷却触发 | 古老书籍、仓鼠矿工、晶体树、镭香水、核地雷、凤凰灰烬、复制器、血玫瑰、自动轻机枪 |
| 点击消除/献祭 | 14 | 主动点掉换资源/强化/复制/变身 | 疾风电锯、闪电机枪、恐怖炸弹、纸箱、装饰羽毛、义眼、折射棱镜、赌徒的大拇指、土豆电池、末日扳机、邪教传单、破旧重机枪、危险扳手、圣诞礼物 |
| 死亡联动 | 3 | 相邻冒险者死亡/任意冒险者死亡 | 繁殖体、骨灰盒、废物利用 |
| 回合开始 | 3 | 每回合开始触发 | 仪式刀、TNT、星星法杖 |
| 盗宝陷阱 | 2 | 冒险者盗宝时防止伤害 | 切割陷阱、激光陷阱 |
| 计时+点击 | 1 | 双模式 | 打火机 |

- **`[计时N]` 数值分布（25 条含计时的财宝）**：1:4、2:6、3:5、4:5、5:1、6:3、12:1；均值 3.44，中位 3，最大 12。
- **`3xxx` 财宝 26 条中 25 条实现 `QualityInfoInit`**（唯一例外 `3053 激光陷阱` 仅 `GetName/GetInfo`，与 `49 切割陷阱` 同为极简陷阱脚本）；`3xxx` 明显是带品质初始化的高档/高阶财宝。低档 2 位 ID 财宝多为单点修正或基础素材/循环件。
- **3xxxx 样本**：`3041 铂金电路板 [计时4] 获得1个刷新术，30% 概率再次触发`；`3043 震荡透镜 电弧/射线/腐败/爆炸伤害+1，偶数波次变为3`；`3069 能量增幅器 同一回合内每层能量伤害递增7`；`3070 针尖 [闪电充能1] 对随机冒险者造成10点伤害；同一回合内多次触发每次伤害翻倍`；`3089 电能宝石 每有1个构造系随从电弧伤害+3，波次≥33 翻倍`。
- **“点击/替换”链**：`破旧重机枪 → 失控重机枪`、`危险扳手 ⇄ 打火机`、`圣诞礼物 → 自动轻机枪`、`末日扳机`（清除≥10 个刷新术后→核地雷）、`老井`/`遗迹石板`（累计层数后给传说随从并自我消除）。
- **具名点名支援**（约 30 张财宝/随从互相点名）：黑手套→小偷、美丽鸡毛/烤炉→火鸡、繁殖体→抱脸虫→变异体、侏儒科技→侏儒矿工/侏儒安保、晶体树→微光/晶元素、能量齿轮/仓鼠矿工→晶体矿、仪式刀→封印石棺、流沙→老木乃伊/木乃伊战士、臭袜子→魔脚、危险扳手→焦尸/爆桶、断角→狂暴巨兽、黄之权柄→黄之化身、蝴蝶效应→夜光蝶、枫叶→秋女王、骨刀→白骨杀手、纸箱→幸运小猫、圣诞之星→小树/圣诞树、疾风电锯/闪电机枪/恐怖炸弹→电锯/机枪/炸弹怪人。

### 2.4 关键词 / 数字关键词 / 状态表全文要点

**17 个关键词（V3keywordText + Info 摘要）**：

| ID | 名 | 解释（V3 Info 原文要点） |
|---:|---|---|
| 1 | 灵感 | 场上随机一名随从攻击力+1，并获得 1 个刷新术 |
| 4 | 蓄力 | 若其当前回合未攻击，则有 40% 的概率攻击力永久+1 |
| 5 | 子弹 | 造成 1 点伤害的飞弹 |
| 101 | 能量 | 对所有冒险者造成 1 点伤害 |
| 102 | 闪电 | 对场上至多 2 个随机冒险者造成 3 点伤害 |
| 103 | 电弧 | 造成 1 点伤害的飞弹，可弹射 2 次 |
| 104 | 危险扳手 | 焦尸计时触发时获得 2 个爆桶；点击将该财宝替换为打火机 |
| 105 | 打火机 | [计时1] 触发场上所有爆桶的计时效果；点击替换回危险扳手 |
| 201 | 惊骇 | 令场上所有冒险者获得 1 层污染，并分别受到 3 点伤害 |
| 202 | 腐败 | 造成 3 点伤害的飞弹，且额外造成目标当前状态总层数的伤害 |
| 301 | 射线 | 造成 1 点伤害的飞弹，命中时可令目标获得 1 层灼烧 |
| 302 | 强化 | 令某些特殊随从变为特定的强化版本 |
| 401 | 恶咒 | 造成 1 点伤害的飞弹，目标的污染层数越少，越容易使其获得 1 层污染 |
| 402 | 爆炸 | 对目标和与其相邻的冒险者造成 5 点伤害 |
| 501 | 核地雷 | [计时4] 消除该财宝，对所有场上冒险者造成其当前生命值的伤害，并消除所有场上随从 |
| 502 | 失控重机枪 | [计时2] 清空所有消除术，并释放等量的子弹和射线 |
| 503 | 自动轻机枪 | [计时2] 释放 1 次子弹，每持有 1 个自动轻机枪便额外重复 1 次该效果 |

**4 个数字关键词**：1 闪电充能 / 2 灵感充能 / 3 能量充能；4 `消耗`（`SpendKi`）在 V3 文本中**没有任何卡片使用**，且 V3 代码没有 V6 的 `Ki` 字段；其 Info“消耗持有的{0}个气”与 V6 文本雷同，判断为跨模式遗留文本（不是 V3 实际机制）。

**2 个状态**：1 污染（受伤 +1；首次达到 4 层受当前生命值 50% 伤害）；2 灼烧（回合开始时每层使冒险者受最大生命值 2% 伤害）。

**复用 V1 但不在 V3 表内的关键词**：`连击(101)`、`重击(401)`、`群攻(203)`、`刷新术(301)`、`消除术(302)`、`加速(506)`。V3 文本大量使用它们，但 V3 表未定义；且 V3 关键词 ID 与 V1 有冲突（如 V1 101=连击 vs V3 101=能量），说明 V3 用**独立表加载**、共享词只按文本/逻辑约定沿用 V1 定义。`[加速]` 来自 V1（使随从计时-1，但无法减至 0），V3 有 4 处引用（伊斯人、时间机器、不稳定烧瓶、疾风电锯）。

**关键词引用热度（在随从/财宝中的文本出现数，含标签）**：

| 关键词 | 随从 | 财宝 | 解读 |
|---|---:|---:|---|
| 灵感 | 10 | 6 | 经济核心（加攻+刷新术） |
| 能量 | 14 | 10 | 最高频；全屏 AOE/成长体系 |
| 闪电 | 14 | 5 | 与能量并列高频；多目标爆发 |
| 腐败 | 10 | 5 | 与污染/状态层数强耦合 |
| 惊骇 | 7 | 7 | 叠污染+全屏伤害；可被吹笛人放大 |
| 子弹 | 6 | 6 | 构造/枪械线 |
| 射线 | 7 | 6 | 单点+灼烧 |
| 恶咒 | 6 | 5 | 污染入口 |
| 爆炸 | 7 | 5 | 范围 5 伤害 |
| 电弧 | 7 | 4 | 弹射 2 次；与正/负电体、海元素联动 |
| 蓄力 | 7 | 3 | 物理/永久成长线 |
| 强化 | 1（科学家） | 3（点掉道具） | 变身为怪人系强化版 |
| 核地雷/失控重机枪/危险扳手/打火机/自动轻机枪 | 0 | 1~2 | 纯财宝内循环 token |

---

## 3. 机制与 BD 流派

> 以下机制规则全部可由本地化文本、枚举/元数据字段交叉验证；涉及数值强度与“成型节奏”的判断是文本推断，不是运行时模拟结果。

### 3.1 机制体系与设计公式

1. **三种基础模板**
   - **计时模板** `[计时N] 效果`：随从 68/131（52%）、财宝 25/93（27%）。计时来自 `TeammateV3CDBase`（`OnCheckAction/OnRunAction/OnTeamRunning/OnTeamAfter`）与逐卡 `OnTeamAfter` 钩子（68 个随从脚本实现 `OnTeamAfter`，与 68 个计时卡数量完全一致）；财宝计时通过 `OnCheckAction/OnRunAction` 驱动。计时 N 明显集中在 2–3，长计时只给终结/变身。
   - **充能模板** `[闪电/灵感/能量充能X] 效果`：V3 特有。11 张随从＋2 张财宝（针尖、伽马射线）。含义：**该随从在场时，对应类别每“生效”X 次触发一次效果**。数值 X 分布：闪电充能 1/2/4/4/5，灵感充能 3/5，能量充能 1/1/2/4/5/9。它不占计时槽，而是监听全局“释放/生效计数”——代码 `TeammateV3Base.CurrentChargeCounter/ChargeCounterMax/ChargeCounterType`、`ChargeCounterEnum(FlashChargeCounter/InspirationChargeCounter/EnergyChargeCounter)`、`InitChargeCounter/SetChargeCounter/ChargerCounterActive`、`BattleManager.OnChargerCounterActive/OnChargerCounterZero` 提供了直接证据。
   - **蓄力/攻击词条模板**：7 张蓄力卡（`TeammateV3Base.isHold` + `BattleManager.OnHoldModifyRate/OnHoldModify/HoldRateModify/HoldModify`）；攻击词条 `连击/重击/群攻` 直接挂在 10+ 张卡上；3 张白板卡（僵尸熊/破靴子/鱼骨）为低价值填充或特殊召唤素材（素材用途未在表内写明——未确认）。
2. **能量/闪电/灵感 = 可全局计数的“释放事件”**
   - 效果文本统一用“释放/产生/生效”：例如 `[计时2] 产生 1 层[能量]和[闪电]`（克莱因瓶）、`释放 1 次[射线]`（变异眼魔）、`[灵感] 额外生效 2 次`（复生学者）。充能卡盯住这些事件累计到阈值后再放一次效果（变身/永久加攻/追加释放）。
   - 因此有清晰四层：**产层端**（计时/充能产生 能量/闪电/灵感）→ **放大器**（额外生效次数/额外目标/伤害加成）→ **阈值受益端**（`[X充能N]`）→ **资源/终结端**（用层数打出伤害或换随从/刷新术）。
3. **状态双资源：污染 / 灼烧**
   - `污染`：每层使目标受到的伤害 +1；首次叠到 4 层额外造成当前生命值 50% 伤害。既是易伤标记，也是“4 层引爆”的定时炸弹。来源：恶咒、惊骇（全体各 1 层）、达贡（全体 1 层+恶咒）、全知之妖（随机 5 层）、魅惑菇；受益：腐败（按目标当前状态总层数追加伤害）、血玫瑰（按灼烧或污染总层数重复）、尖啸树皮（污染伤害 50% 溅射相邻）、废物利用（冒险者死亡时每层污染换 2 消除术）。
   - `灼烧`：回合开始每层造成最大生命值 2% 伤害。来源：射线（命中附 1 层）、焦尸（随机 2 层）、纵火妖（全体 1 层）、炸弹狂人（相邻冒险者 1 层）；放大器：地狱徽记（每层额外 +1% 最大生命）、面粉袋（灼烧伤害 65% 在原地爆炸）、烈焰剑（近战命中时每层灼烧追加 1 次伤害）、凤凰（立刻触发所有灼烧，每 5 层灼烧额外重复一次）；受益：炎之精（按全场灼烧总层数打 3 个随机目标）、血玫瑰、震荡透镜。
4. **局内累计与历史计数**：`晶体炉`（此局每获得过 1 个晶体矿→1 层能量）、`黄之化身`（此局每获得过 1 个黄之印→1 次恶咒）。代码对应 `GeneratedLifeV3{LifeName, Times, Qulity}`、`PlayingRecordModel.GeneratedLifesV3`、`BattleChessManager.GeneratedLifeV3`——把“本局生成/获得历史”持久化，支撑跨回合成长与存档恢复。
5. **点杀、百分比与“机制处决”**：V3 有一组直接读“当前生命值”的效果：瓶中小人（灵感充能 5，对 1 个冒险者造成其当前生命值伤害）、核地雷（对全体冒险者造成其当前生命值的伤害并清场）、血玫瑰（按层数重复 2 点伤害）、圣母的眼泪（每 12 层惊骇消除 1 个随机冒险者）、沼泽枯木（对角落/边缘腐败额外 20% 当前生命值）、蝴蝶效应（夜光蝶攻击时对随机目标 40% 当前生命值）、全威力子弹（子弹额外 1% 最大生命值）。这些是后期/精英波次破高血量冒险者的主要手段。
6. **位置机制**：V3 文本大量用“相邻”（爆桶、魔脚、白骨乌鸦、白骨巨鼠、炸弹鱼、炸弹狂人、恶魔小丑、骨龙）与“边缘和角落”（鬼婆、沼泽枯木、猎犬 3 计时 40 伤害、鬼婆计时 3 对边缘角落腐败）。棋盘站位直接参与 BD，不只是摆满即可。
7. **数值增幅的三种表述**：
   - **固定值**：`伤害+N`（子弹 +1/+3、腐败 +6、射线 +3、爆炸 +3、闪电 +2、电弧 +1）、`概率`（35%/50%/65%/80%/100%）。
   - **倍增公式**：`[重击]额外伤害+100%`（反曲刀）、`每有 X 层重复 1 次`（血玫瑰按灼烧/污染总层、凤凰每 5 层灼烧、圣母每 12 层惊骇、星星恶魔每 6 层能量、复生贵族每 10 个消除术、机枪狂人每 4 点攻击力、夕每 3 点攻击力）。
   - **回合/波次成长**：辐射可乐（每经过 5 波次 +1 伤害）、电能宝石（≥33 波加成翻倍）、能量增幅器（同回合每层能量递增 7）、震荡透镜（偶数波 +3）、针尖（同回合多次触发每次翻倍）。

### 3.2 主要 BD 流派（随从 + 财宝 + 敌方/站位组合）

| 流派 | 核心引擎 | 关键随从 | 关键财宝 | 桥牌/联动与敌方针对 |
|---|---|---|---|---|
| 电系充能（最完整） | 能量/闪电/电弧互充 + 充能阈值 | 晶体矿(12)、微光(30)、晶元素(1068)、负电体(32)、正电体(31)、雷电教授(2084)、能量炮台(1072)、机枪机器人(1071)、差分机(2089)、星之彩(3108)、机械暴龙(3109)、时间机器(3110)、海元素(1074)、海潮领主(3111)、闪电幽魂(1079)、雷霆蜥蜴(2085)、铜魔像(2094)、狂暴巨兽(3105) | 能量齿轮(8)、仓鼠矿工(9)、水晶头骨(20)、超晶胞(34)、针尖(3070)、自适应能源(3054)、电能宝石(3089)、震荡透镜(3043)、钢铁心(46)、黑暗心(63)、辐射可乐(92)、能量增幅器(3069)、伽马射线(3079)、不稳定烧瓶(3042)、老井(33) | 正/负电体计时互指产电弧/闪电；海元素/海潮领主把“敌方被闪电击中”转成电弧；狂暴巨兽从“射线或电弧被释放”成长；自适应能源按能量<闪电层数补短板；电能宝石/震荡透镜吃“构造系/波次”条件；天敌：高血量单点需靠瓶中小人/核地雷/百分比补足 |
| 腐败·污染·恶咒（控制+处决） | 叠污染 → 腐败按总层数追加伤害 → 4 层污染 50% 当前生命 | 魔脚(37)、小恶魔(23)、巫婆(1124)、鬼婆(2097)、达贡(3099)、黄之化身(3100)、黄衣信徒(19)、黄之印(18)、全知之妖(3101)、夺心魔(1048)、恶魔小丑(2083)、疯诗人(3104)、复生贵族(1076)、僵尸新娘/新郎(1077/1078)、秋女王(3115)、瘟疫魔(2119)、星星恶魔(2120) | 催化剂(2)、臭袜子(66)、灵异相机(37)、沼泽枯木(3071)、尖啸树皮(3074)、黄之权柄(3080)、血玫瑰(3062)、圣母的眼泪(3075)、废物利用(3078)、黑暗心(63)、不稳定烧瓶(3042) | 魔脚被臭袜子改为对全体冒险者放腐败；黄之权柄把黄之化身的恶咒转成等量腐败；鬼婆/沼泽枯木吃“边缘/角落”站位；污染层数同时喂腐败/血玫瑰/尖啸树皮/废物利用四条出口；恶魔小丑按相邻冒险者数产惊骇，吹笛人让惊骇额外生效且+10伤害 |
| 灼烧·爆炸·自然（DOT+清场） | 灼烧回合开始百分比扣血 + 爆炸 AOE | 焦尸(43)、纵火妖(1044)、炸弹狂人(2024)、炎之精(2092)、爆桶(35)、炸弹鱼(2063)、炸弹怪人(2050)、怪物鱼/凤凰(3106)、夕(3131)、星之彩(3108)、树苗/小树/大树/古树、圣诞树(3130)、荒野门徒(2127)、木乃伊战士(1075) | 地狱徽记(55)、面粉袋(21)、烈焰剑(3077)、血玫瑰(3062)、破片手雷(1)、超导体(17)、TNT(52)、危险扳手(67)、打火机(68)、烤炉(85)、圣诞之星(86)、圣诞礼物(3084)、强心剂(40)、流沙(35)、繁殖体(10) | “焦尸↔危险扳手↔打火机↔爆桶”形成可点击循环；凤凰把整场灼烧立即引爆；炎之精按灼烧总层数爆发；爆炸被夕/核地雷/超导体放大；树链靠小树→大树→古树与圣诞之星转圣诞树；自然系吃强心剂（攻击带连击）；火鸡↔美丽鸡毛/烤炉跨到蓄力流 |
| 构造·枪械·强化怪人（物理/弹幕） | 子弹/射线/电弧混合弹幕 + 强化变身 | 科学家(1055)、侏儒(14)/侏儒安保(1011)/侏儒矿工(1013)、炸弹怪人(2050)/电锯怪人(2051)/机枪怪人(3052)/机枪狂人(3054)、机枪机器人(1071)、杀戮机器人(1070)、幻影火枪(34)、发条卫兵(1125)、狮鹫(1053)、机枪/电锯/炸弹狂人(3054/2025/2024)、机械门徒(2128) | 疾风电锯(4)、闪电机枪(5)、恐怖炸弹(6)、钢盔(7)、侏儒科技(32)、镭香水(18)、黑白/配角：超级瞄准(19)、狙击镜(47)、全威力子弹(3088)、自动轻机枪(3083)、失控重机枪(50)、破旧重机枪(51)、铜/钢铁心(46)、黑暗心(63)、复制器(65)、生物质转移(3093)、金石板(22) | 科学家以 `[灵感充能3]` 强化场上炸弹/电锯/机枪怪人；三张点击财宝分别产 `惊骇/闪电/加速` 并 `强化` 对应怪人，是“财宝→强化材料”的桥；失控重机枪清空消除术→等量子弹+射线；自动轻机枪按持有数自复制（需复制器/赌徒大拇指/折射棱镜配合）；金石板把非普通构造系被消除→同品质随机亡灵系，是构造转亡灵的跨系桥 |
| 灵感·刷新经济（资源循环） | 灵感（随机+1攻+1刷新术）+ 刷新术/消除术运营 | 咬人书(2)、学生(20)、脑怪(1047)、疯诗人(3104)、全知之妖(3101)、魅惑菇(117)、科学家(1055)、瓶中小人(3102)、复生学者(2098)、实验对象(29)/鲜活躯干(28)/复生者(1027)、小偷(16)、幸运小猫(116)、古树(3007) | 古老书籍(3)、头脑风暴(13)、缸中脑(14)、遗迹石板(61)、邪能酒(38)、不稳定烧瓶(3042)、装饰羽毛(27)、义眼(28)、纸箱(12)、邪教传单(48)、荷鲁斯之眼(23)、赌徒的大拇指(31)、复制器(65)、仪式刀(16)、TNT(52) | 灵感=攻击力+刷新术双收，头脑风暴/复生学者放大触发次数；刷新术在招募界面=更多选项（荷鲁斯之眼 50% 多一选项），消除术=去杂/触发“被消除时”收益（咬人书、实验对象、水晶鱼、复生学者、骨龙）；TNT/失控重机枪消耗消除术转伤害，形成“刷新术资源→招募质量、消除术资源→战斗爆发”的双货币回路 |
| 蓄力/物理攻击（养成系） | 蓄力永久加攻 + 攻击词条叠乘 | 火鸡(17)、白骨杀手(122)、深潜者(1021)、拜亚基(1046)、木乃伊战士(1075)、变异体(2082)、收割者(3114)、巨魔(1123)、飞鱼(1065)、黑鱼(1064)、狮鹫(1053)、电锯狂人(2025)、夕(3131)、圣诞树(3130) | 铁拳套(45)、动力拳套(91)、战斗眼镜(3082)、反曲刀(24)、美丽鸡毛(26)、断角(3073)、流沙(35)、骨刀(64)、枫叶(3090)、蝴蝶效应(3081)、生物质转移(3093)、骨灰盒(3076) | 蓄力触发概率 40%→80%（铁拳套）→100%（动力拳套），战斗眼镜按场上冒险者数量每只 +8 永久攻击，是“滚雪球”上限；白骨杀手+骨刀（冒险者≤4 时直接消除）是收尾处决；反曲刀让重击额外伤害 +100%，与收割者/变异体/电锯狂人三词条叠满 |

### 3.3 桥牌与成型节奏（文本推断）

- **桥牌（跨流派连接器）**：
  - `科学家`/`三张点击财宝`/`钢盔`：把灵感/闪电/惊骇与“炸弹/电锯/机枪怪人”三系强化串起来。
  - `黄之权柄`/`黄之化身`/`黄衣信徒`/`黄之印`：把“历史获得黄之印”转成恶咒→腐败。
  - `超导体`（电弧不弹射→爆炸）、`破片手雷`（爆炸→范围内子弹）、`震荡透镜`（四类关键词统一增伤）、`钢铁心/黑暗心`（两类流派互斥增减伤）让弹幕/爆炸/状态共享乘区。
  - `强心剂`（自然系攻击附带连击）、`荒野门徒`/`死亡门徒`/`机械门徒`/`深渊门徒` 四个“系别伤害+2”把系别标签变成泛用增伤。
  - `生物质转移`（任意随从被消除→右侧随从继承攻击力）、`金石板`（构造→亡灵转化）、`复制器`（复制数量≥3 的随从）提供跨流派构筑空间。
- **成型节奏（按文本强度推断）**：
  - **前期（低 ID/2 位 ID）**：靠白板/基础 1 费效果铺场（小偷、树苗、侏儒、晶体矿、实验对象）和 1~3 计时的稳定产出；目标是把“能量/闪电/灵感/灼烧/污染”之一先转起来。
  - **中期（1xxx 计时卡）**：拿到 `[充能]` 卡（机枪机器人/能量炮台/差分机）或 `[计时2~4]` 的中坚（科学家、幽灵新娘/新郎、僵尸新娘/新郎、镭元素、晶体炉），开始把层数变成伤害；财宝选 1 张核心增伤（催化剂/红宝石/超级瞄准）+ 1 张资源件（仓鼠矿工/古老书籍/缸中脑）。
  - **后期（2xxx–3xxx）**：靠 3xxx 终结卡（达贡、全知之妖、凤凰、时间机器、星之彩、机械暴龙、夕、秋女王）与 3xxx 财宝（能量增幅器、针尖、伽马射线、电能宝石、圣母的眼泪、震荡透镜）兑现；30 波后需要百分比/处决（瓶中小人/核地雷/圣母眼泪/沼泽枯木/全威力子弹）应对高血量冒险者。
  - **风险点**：三条主线中能量/闪电体系链路最长但组件最多；污染/灼烧依赖“层数不被清/不被提前击杀”；蓄力流是长线雪球，若前期抽不到对应攻击词条/铁拳套较易断档。以上为文本结构推断，**未做实际数值/胜率验证**。

---

## 4. 美术

### 4.1 V3 图集与精灵数量

从 `EndOfBoss_Data/resources.assets`（`resources.assets.resS` 存像素流）读取 Sprite/Texture2D：

| 精灵前缀 | 数量 | 单帧尺寸 | 所属 Texture（尺寸） | ID 分布 / 空缺 | 10 列网格布局 | 推断用途 |
|---|---:|---|---|---|---|---|
| `v3Enemy_` | 117 | 31×31 | `v3Enemy` 310×372（RGBA32，非压缩，mip=0） | ID 0..118，缺 35、68（119 号位未用） | 10 列×12 行，自 y=341 起逐行 | **实为 V3 随从图集**（117+14=131 与随从数严格相等） |
| `v3EnemyExpand_` | 14 | 31×31 | `v3EnemyExpand` 310×93 | ID 0..13 | 10 列×3 行（占 y=62、31） | V3 随从扩展 14 个（与上合计 131） |
| `v3Item_` | 71 | 18×18 | `v3Item` 180×180 | ID 0..95，缺 25 个（38,63,65,67-79,81,83,85,87-90,92,94）；另 96-99 槽位未用 | 10×10 格；已用 9 行（y=0,18,54..162，空出 y=36 一行） | V3 财宝主轴图集 |
| `v3ItemExt_` | 4 | 18×18 | `v3ItemExt` 180×180 | ID 0..3 | 顶行 y=162，x=0..54 | V3 财宝扩展 4 个 |
| `v3Unlimite_` | 18 | 18×18 | `v3Unlimite` 180×180 | ID 0..17 | y=162(10个)+y=144(8个) | V3 无尽/Unlimit 财宝 18 个 |

**关键修正**：不能把 `v3Enemy_` 当作 V3“敌人/冒险者”图集。
证据：117+14=131，恰等于 `V3ChessText` 131 条随从；资源中另有 131 个与 `V3ChessText` 内部英文枚举同名的 GameObject/预制体（如 `FaceHugger`、`BiteBook`、`Direct` 等，131/131 全部存在）；财宝三组 71+4+18=93 恰等于 93 条 `V3ItemText`，且 92/93 个英文枚举名有同名 GameObject（唯一缺 `TrimFeather`，推测预制体名不同或合并——未确认）。V3 没有以 `v3` 命名的独立“敌人/冒险者”美术图集；冒险者/敌人可能复用 V1 `enemy_` 或其他通用图集（未逐条确认）。

- **贴图规格**：5 张均为 **310×372 / 310×93 / 180×180**，TextureFormat **RGBA32**、未压缩、非 mipmap、`m_PixelsToUnits=100`、pivot=(0.5,0.5)、`settingsRaw=64`；无 padding，紧密 10 列网格。`v3Enemy` 单张约 0.46 MB 原始像素，`v3Item` 系约 0.13 MB/张。
- **色彩/透明度规律**：整体典型 1x 低分辨率像素风、硬边 alpha、低色数；但 `v3Enemy_` 112 个为硬边、31 个含少量半透明像素，其中 `v3Enemy_0` 最特殊（0 个不透明像素、439 个半透明像素，且没有可数不透明色），疑似导出时带整体半透明/特效残影或特殊幽灵类美术（未确认用途）；`v3EnemyExpand_2` 也有 5.4% 半透明。逐像素统计如下。

| 批次 | n | 平均透明占比 | 平均不透明 | 平均半透明 | 不透明色数 avg / 中位 / min–max | 平均有效 bbox | bbox 触边精灵数 |
|---|---:|---:|---:|---:|---|---|---:|---:|
| `v3Enemy_` | 117 | 57.8% | 39.9% | 2.35% | 8.3 / 8 / 0–20 | 23.9×24.8 | 6 |
| `v3EnemyExpand_` | 14 | 62.7% | 36.9% | 0.39% | 8.1 / 6 / 3–19 | 24.7×22.9 | 0 |
| `v3Item_` | 71 | 46.6% | 53.4% | 0% | 5.8 / 6 / 3–11 | 15.2×15.2 | 9 |
| `v3ItemExt_` | 4 | 51.3% | 48.7% | 0% | 5.2 / 6 / 3–7 | 15.0×14.2 | 0 |
| `v3Unlimite_` | 18 | 54.8% | 45.0% | 0.26% | 5.7 / 5 / 3–10 | 14.9×15.1 | 0 |

结论：单位有效内容约 **24×25 px**（31×31 画布），物品有效内容约 **15×15 px**（18×18 画布），用色克制（物品 5–6 色，单位 8 色左右），符合“小画布中心构图 + 整数格图集”。

### 4.2 样本导出（仅临时目录）

目录：`C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_v3_exports\`

| 文件 | 来源 Sprite | 画布 | 透明/不透明/半透明像素 | 有效 bbox | 不透明色数 | 备注 |
|---|---|---|---:|---|---:|---|
| `v3Enemy_1.png` | `v3Enemy_1` | 31×31 | 467 / 455 / 39 | (3,3,31,28)=28×25 | 8 | 含 39 个半透明边（alpha 抗锯齿/羽化） |
| `v3Enemy_0.png` | `v3Enemy_0` | 31×31 | 522 / 0 / 439 | (3,3,28,27)=25×24 | 0（半透明色 6） | 全半透明、无实心像素的异常样本 |
| `v3Enemy_2.png` | `v3Enemy_2` | 31×31 | 653 / 308 / 0 | (5,4,26,27)=21×23 | 4 | 硬边、4 色极简 |
| `v3EnemyExpand_0.png` | `v3EnemyExpand_0` | 31×31 | 513 / 448 / 0 | (2,3,29,28)=27×25 | 17 | 扩展随从，色数较高 |
| `v3Item_1.png` | `v3Item_1` | 18×18 | 183 / 141 / 0 | (3,1,15,17)=12×16 | 9 | 破片手雷 |
| `v3Item_4.png` | `v3Item_4` | 18×18 | 135 / 189 / 0 | (2,1,17,17)=15×16 | 6 | 疾风电锯 |
| `v3Item_41.png` | `v3Item_41` | 18×18 | 203 / 121 / 0 | (1,0,18,17)=17×17 | 7 | 触边（bbox 到画布边） |
| `v3Item_64.png` | `v3Item_64` | 18×18 | 137 / 187 / 0 | (2,0,16,16)=14×16 | 5 | 触边 |
| `v3ItemExt_0.png` | `v3ItemExt_0` | 18×18 | 108 / 216 / 0 | (1,1,17,17)=16×16 | 3 | 极简 3 色 |
| `v3Unlimite_0.png` | `v3Unlimite_0` | 18×18 | 166 / 158 / 0 | (1,1,17,17)=16×16 | 8 | 无尽财宝 |

同目录另有每批次统计 JSON：`v3Enemy__stats.json`、`v3EnemyExpand__stats.json`、`v3Item__stats.json`、`v3ItemExt__stats.json`、`v3Unlimite__stats.json`。

### 4.3 动画线索与 V3 特效/UI 命名

- 全部资源共 91 条 `AnimationClip`，**没有以 V3/v3 命名的动画剪辑**；V3 复用通用 clip（`bullet` 14 帧、`shoot` 8 帧、`cast` 14 帧、`hit` 8–16 帧、`explo` 9–12 帧、`thunderRun` 9 帧等）。其中 **`evilCurseBulletAnim`（5 帧，24 fps）** 与 V3 关键词“恶咒”同名，高度疑似恶咒弹道动画；其余 V3 弹道脚本字段 `clips / clip / anims / boomClip` 指向哪些 clip 未从元数据确认（**未确认具体绑定**）。
- V3 弹道/特效预制体 GameObject 共 8 个，命名与 `V3.Script.Common.Global` 路径字段一一对应：
  `V3Bullet`、`V3BoomBullet`、`V3CorruptBullet`、`V3ElecArcBullet`、`V3EvilCurseBullet`、`V3RayBullet`、`V3EnergyEffect`、`V3FlashEffect`。
- 非 `v3` 前缀但机制同名的特效/状态精灵（疑似 V3 或 V3/V6 共用，归属未逐条确认）：
  - 弹道/爆炸：`rayV3` 21×7、`CorruptBullet` 20×20、`evilCurseBullet1` / `evilCurseBullet2.png` 22×22、`ElecGrenadeBullet` 16×9 + `ElecGrenadeBoom_0..9` 56×57、`boomBullet` 11×11、`boom1..10` 66×64、`energyboom_1..8` 165×165、`nuclear1..13` 269×187、`elecArc` 22×11。
  - 状态/增益图标：`StatusPollute`/`StatusBurn` 18×18；`energy/horror/inspiration/buffFlash` 各有普通（约 18×16）、`Big`（18×18）、`Small`（9–12 px）三档；`Energy_1..6` 18×27。
- **UI 命名规律**：状态图标 `StatusXxx`（如 `StatusBurn`/`StatusPollute`）；增益图标 `xxx + Big/Small` 三尺寸；子弹/爆炸特效多为全小写名字或 `xxx_数字` 序列；`rayV3` 用 V3 后缀，`evilCurseBullet2.png` 精灵名里保留了 `.png` 后缀（导入遗留）。V3 本身无独立 UI 图集/界面命名前缀，界面走公共 UI。
- 131 个随从预制体与 92/93 个财宝预制体均以 `V3ChessText/V3ItemText` 枚举英文名为 GameObject 名（如 `FaceHugger`、`Scientist`、`AutoMachinegun`；`TrimFeather` 未找到同名 GO）。

---

## 5. 代码

### 5.1 V3 命名空间与类清单

`global-metadata.dat`（v29）+ `globalgamemanagers.assets` 的 `Assembly-CSharp` MonoScript 交叉确认：

| 归属 | 类 / 数量 | 关键成员（字段 / 方法） | 说明 |
|---|---|---|---|
| `V3.Script.Model` | 4 个核心类 | 见 5.2 | V3 专用模型层 |
| `V3.Script.Common` | `Global` | 30 字段 / 12 方法：`Path_LocalV3`、`V3Path_StatusCounterInfo`、`V3_Path_statusCounterManagerPath`、`V3_pre_StatusCounterManager`、`V3Time_PhyicalBullet/Energy/Ray/DevilCurse/Boom/Flash/ElecArc/CorruptBullet`、`V3_Path_CorruptBullet/ElecArc/V3Flash/V3BoomBullet/EvilCurseBullet/RayBullet` 及预加载字段、`V3EffectPath_BlackBullet/PhyicalBullet/Energy`、`GetStatusColor` | V3 资源路径、弹道时长、预加载与状态颜色常量；`GetStatusColor` 支撑 2 种状态配色 |
| `V1.Script.Common.Local` | `V3ChessText` 263 字段（131×名称/Info + value__）；`V3ItemText` 187；`V3keywordText` 18；`V3NumberKeywordText` 5；`V3StatusText` 3 | 字段名即内部英文名（见 2.2/2.3） | 本地化枚举；文本加载走 `Local.GetV3*` 系列；`Local` 有 8 个 V3 数据字段 |
| 全局命名空间（`Assembly-CSharp`，V3 命名 MonoScript 16 个） | `LocalV3Chess / LocalV3Item / LocalV3Keyword / LocalV3NumKeyword / LocalV3Status`（5 个本地化包装）；`TeammateV3Base / TeammateV3CDBase / TeammateV3AttackBase`（3）；`V3BulletScript / V3BoomBulletScript / V3CorruptBulletScript / V3ElecArcBulletScript / V3EnergyEffectScript / V3EvilCurseBulletScript / V3FlashEffectScript / V3RayBulletScript`（8） | 见 5.2、5.3 | 这 16 个是挂在资源里的 V3 命名 MonoScript；逐卡 Script 不带 V3 前缀（下一行） |
| 逐卡行为 Script | 131 个随从 `XxxScript`（与 `V3ChessText` 英文名一一对应）+ 93 个财宝 `XxxScript`（与 `V3ItemText` 一一对应）= **224 个** | 全部全局命名空间；每个都有 `GetName/GetInfo/OnTeammateAttrInit`（随从）或 `GetName/GetInfo/OnInit/OnCheckAction/OnRunAction`（财宝） | 同一份程序集里 V1/V6 也采用同构模式（`*Script` + `*Info` + Prefab） |
| 跨模式挂点（V3 使用） | `AttackTypeEnum`、`ChargeCounterEnum`、`BattleManager`、`BattleChessManager`、`GameManager`、`PlayingRecordModel`、`GeneratedLifeV3`、`EnemyBase` | 见 5.4 | 说明 V3 不是独立程序集，而是同一运行时里的并列分支 |

补充枚举：

- `AttackTypeEnum` 含 V1/V3/V6 全部类型；其中 V3 专属 **9 个**：`V3PhysicalBullet`（子弹）、`V3Ray`（射线）、`V3Energy`（能量）、`V3DevilCurse`（恶咒）、`V3BoomBullet`（爆炸）、`V3Flash`（闪电）、`V3ElecArcBullet`（电弧）、`V3CorruptBullet`（腐败）、`V3StatusBurn`（灼烧状态）。对应 `TeammateV3Base` 的 `physicalBulletAttackEffect / rayAttackEffect / corruptBulletAttackEffect / devilCurseAttackEffect / boomBulletAttackEffect / elecArcBulletAttackEffect`（能量/闪电特效由 `V3EnergyEffectScript`/`V3FlashEffectScript` 表现，`V3StatusBurn` 为灼烧结算类型）。
- `ChargeCounterEnum`：`None`、`FlashChargeCounter`（闪电充能）、`InspirationChargeCounter`（灵感充能）、`EnergyChargeCounter`（能量充能）——与 `V3NumberKeywordText` 1/2/3 精确对应。
- `V3NumberKeywordText` 4=`SpendKi`（消耗）：V3 无任何卡使用、无 `Ki` 字段，判定为与 V6 共享枚举的残留项。

### 5.2 V3 核心模型层（字段/方法）

| 类 | 字段 | 方法（关键） | 逻辑推断（有据） |
|---|---|---|---|
| `V3.Script.Model.TeammateV3Base`（25 方法） | `isHold`、`innerAttackFinish`、`ChargeCounterType`、`ChargeCounterMax`、`CurrentChargeCounter` | `OnInit`、`OnRemove`、`ChangeRemove`、`removeChargerCounter`、`InitChargeCounter`、`loadComponent`、`SetChargeCounter`、`ChargerCounterActive`、`AttackTarget`、`handleAttackFinish`、`attackV3TargetDelay`、6 个 `*AttackEffect` | V3 所有随从的基类：负责蓄力标记（`isHold`，对应 `[蓄力]`）、充能计数（类型/上限/当前值，对应 `[闪电/灵感/能量充能X]`）、攻击延迟协程（`attackV3TargetDelay` 带 `modifyModel/targetList/playDefaultWound/needCallback/attackFinish` 等状态字段）及 6 类 V3 攻击特效分发 |
| `V3.Script.Model.TeammateV3CDBase` | 无字段 | `OnCheckAction`、`OnRunAction`、`OnTeamRunning`、`OnTeamAfter` | 独立计时组件（混入用）；对应 `[计时N]`。注意：`TeammateV3CDBase` 有 4 个回调，而 `TeammateV3AttackBase` 只有 `OnCheckAction/OnRunAction`（现有总报告称 AttackBase 也含 `OnTeamRunning` 不准确，以元数据为准） |
| `V3.Script.Model.TeammateV3AttackBase` | 无字段 | `OnCheckAction`、`OnRunAction` | 攻击行为混入组件 |
| `V3.Script.Model.StatusCounterBase`（31 方法） | `statusCounterName`、`StatusInstanceKey`、`rankSprite`、`TargetColor`、`BATTLE_MANAGER`、`Parent`、`singleBorder`、`content`、`StatusTag`、`FinishAction` | `Init`、`LoadData`、`OnInit`、`ShowAnim`、`CheckAction/OnCheckAction`、`RunAction/OnRunAction`、`runFinish/runDelayFinish`、`Remove`、`GetName/GetInfo/GetColor`、`OnRemove`、`NewCounterIn` | 状态计数器基类（污染/灼烧等的层数显示与结算对象）：绑定 `Parent` 单位与 `StatusTag`，单实例键 `StatusInstanceKey`，按 `TargetColor/GetColor` 取色，`NewCounterIn` 叠层，`ShowAnim` 表现，`CheckAction/RunAction` 走事件/阶段结算。`BattleManager` 持有 `enemyStatusCounterActionList`、`statusCounterManagerName` 与 `V3_Path_statusCounterManagerPath`，表明敌方状态计数器由独立管理器批量驱动 |

### 5.3 V3 弹道 / 特效脚本与资源常量

| 脚本 | 字段 | 方法 | 对应 |
|---|---|---|---|
| `V3BulletScript` | `render, clips` | `OnRun` | 通用子弹（V3PhysicalBullet）序列帧表现 |
| `V3BoomBulletScript` | `render, boomAnim, boomClip, attackModel` | `OnInit, SetBoomParam, OnRun` | 爆炸弹道（V3BoomBullet） |
| `V3CorruptBulletScript` | `render, clip, casterTeammate, casterMagicItemBase, casterBuff` | `OnRun` | 腐败弹道；记录施法来源（随从/财宝/Buff） |
| `V3ElecArcBulletScript` | `render, attackModel, posOrigin, hitTimes, hited, casterTeammate, casterMagicItemBase, casterBuff, clip, firstAttack` | `SetAttackParam, OnRun, cast, DestroySelf` | 电弧弹射（`hitTimes/hited/firstAttack`=弹射次数/命中表/首击判断；与 `超导体`“首次击中后不弹射则爆炸”直接吻合） |
| `V3EvilCurseBulletScript` | `render, prefab, clip` | `OnRun` | 恶咒弹道（可能用 `evilCurseBulletAnim`） |
| `V3RayBulletScript` | `render, burnPrefab, clips` | `OnRun` | 射线弹道，带 `burnPrefab` 灼烧附加表现（对应射线“命中时可令目标获得 1 层灼烧”） |
| `V3EnergyEffectScript` | `render` | `OnRun` | 能量（全屏）特效 |
| `V3FlashEffectScript` | `anims` | `OnInit, OnRun` | 闪电特效 |

`Global` 为每个弹道/特效提供了 `V3_Path_*`（资源路径）、`V3_pre_*`（预加载资源引用）和 `V3Time_*`（表现时长）三件套，说明 V3 弹道生命周期由统一常量配置，脚本只负责播放与回调。

### 5.4 Manager / 跨模式挂点

| 位置 | V3 相关成员 | 用途推断 |
|---|---|---|
| `BattleManager` | 字段 `enemyStatusCounterActionList`、`statusCounterManagerName`、`OnChargerCounterActive`、`OnChargerCounterZero`、`OnHoldModifyRate`、`OnHoldModify`；方法 `V3MagicReady`、`ChargeCounterActive`、`ChargeCounterZero`、`HoldRateModify`、`HoldModify`、`finishStatusCounterAction` | V3 在战斗阶段提供 `V3MagicReady` 钩子（对应 `Step.MagicItemReady`）；充能/蓄力/状态计数器均通过事件总线（`OnChargerCounterActive/Zero`、`OnHoldModify*`、`On*` 委托）通知订阅者，逐卡 Script 只挂载关心的回调 |
| `BattleChessManager` | 字段 `GeneratedLifeV3`；方法 `V3TeammateSetup` | 布阵阶段针对 V3 的专属初始化（重置/注册充能计数、生成记录等；内部细节未确认）；`GeneratedLifeV3` 与 `PlayingRecordModel.GeneratedLifesV3` 一一对应 |
| `GameManager` | `loadV3Keyword`；`Version`、`DLC1`、`Boss1/Boss2` 数据字段 | 启动/切换模式时加载 V3 关键词表；多版本共用同一 `Local`/`GameManager` |
| `V1.Script.Data.Model.GeneratedLifeV3` | `LifeName`、`Times`、`Qulity` | 记录“本局获得过的某随从/资源名称、次数、品质”，支撑 `[晶体矿]/[黄之印]` 历史计数与存档 |
| `PlayingRecordModel` | `Mode`、`GeneratedLifesV3`、`GroundBuffs`（后者 V6） | 对局内存档模型，V3 记录 `GeneratedLifesV3` 以便中断恢复/结算 |
| `EnemyBase` | `V3ShowInfo / V3HideInfo` | 冒险者基类中对 V3 状态的显示/隐藏钩子（说明 V3 的敌人沿用同一 `EnemyBase`） |

### 5.5 逐卡 Script 钩子分布（代码结构实证）

对 131 个 V3 随从 Script 与 93 个财宝 Script 的方法名统计：

- **随从 Script（131）**：`OnTeammateAttrInit` 131（全员初始化入口）；`OnTeamAfter` **68**（= 68 张计时卡）；`OnCheckAction` 46 / `OnRunAction` 50（主动/强制触发类）；`OnTeammateRemove` 21；`OnTeammateInit` 17；`InitChargeCounter` 11 / `ChargerCounterActive` 11（= 11 张充能卡）；`beforeAttack` 8；`cast` 7；`afterAttack` 5；`ForceRunAction` 2（爆桶、封印石棺）；`beforeSelection` 2（稻草人、金稻草人）；`enemyDead` 2；其余单例 `upgrade`（科学家）、`over`（幻影火枪）、`bornNew`（OddDoctor）、`teammateRemove`、`castFinish`、`CheckAchievement`（瓶中小人）。
- **随从 Script 资源字段**：`prefab` 27 个、`prefab1`/`prefab2` 各 5 个（如侏儒、复生者、脑怪、科学家使用多预制体）；`buffPrefab` 2、`effectPrefab` 2、`boomPrefab/sawPrefab/machinegunPrefab` 各 1（科学家）；`rewards`（垂钓者）、`ore`（晶体炉）、`seal`（黄之化身）、`prefabs`（时间机器）、`canCast`（海潮领主）——用于变身/召唤/生成子物件。
- **财宝 Script（93）**：`OnInit` 91；`OnCheckAction/OnRunAction` 91（仅切割陷阱、激光陷阱不实现）；`OnItemRemove` 39；`QualityInfoInit` 25（**除激光陷阱为 3xxx 财宝全部实现**，说明 3xxx 财宝有质量/品质参数初始化）；`modifyAttack` 20（攻击修正器，订阅 `OnModifyAttack` 类事件）；`OnClicked` 15（点击献祭类）；`cast` 13；`shot` 4；`afterAttack` 3；`beforeAttack` 3；`removeTeammate` 2；`buffAdd` 2；`holdModify` 2（铁拳套、战斗眼镜）；`SetChargeCounter` 2（ElecGun 针尖、GammaRay 伽马射线）；`enemydead/enemyDead` 3；其余单例 `selection`（荷鲁斯之眼）、`cirtAttack`（反曲刀）、`cdZero`（不稳定烧瓶）/`cdZeo`（Produce 危险扳手，拼写不一致）、`CheckAchievement`（失控重机枪）。
- **模块划分结论**：V3 的代码不是“一个 V3Manager 处理所有规则”，而是 **`TeammateV3Base`（随从本体）+ `TeammateV3CDBase`/`TeammateV3AttackBase`（可选混入组件）+ 逐卡 `XxxScript`（具体行为/资源绑定）+ `StatusCounterBase`（状态对象）+ 8 个弹道/特效脚本 + `BattleManager` 事件总线**。新增一张 V3 卡 = 新枚举/本地化条目 + 新 Script + 新 Prefab + 图集一格；财宝同理（`MagicItemBase` 生命周期 + 可选 `QualityInfoInit`）。

### 5.6 逻辑推断边界（未确认项）

- 未从 IL2CPP 读取方法体（`GameAssembly.dll` 未反编译），因此 `V3TeammateSetup`、`V3MagicReady`、`ChargeCounterZero` 的内部算法、`V3Time_*` 的具体秒数、`GameManager.Version` 与 V3 入口的绑定关系均**未确认**。
- `v3ItemExt_`(4) 与 `v3Unlimite_`(18) 逐条对应哪些 `V3ItemText` 条目、`v3EnemyExpand_`(14) 对应哪些随从，数量上完全吻合但未从预制体/索引字段逐条核对，标为**推断**。
- `TrimFeather`（装饰羽毛）无同名 GameObject、`v3Enemy_0` 全半透明、`evilCurseBullet2.png` 带扩展名等异常原因未确认。

---

## 6. 与其他两模式的主要差异（简短）

> 仅作入口级差异对照，不改变“V3 为独立模式”的定位；V1/V6 数字沿用现有全量统计口径（V1 124 随从/148 财宝/33 关键词/12 魔戒/54 敌人/99 UI；V6 112 随从/85 财宝/14 关键词/3 敌人；V3 表已逐条复核）。

| 维度 | V1（对照） | **V3（本报告）** | V6（对照） |
|---|---|---|---|
| 入口数据 | `Local/V1`：Chess/Enemy/Item/Keyword(+Info)/Process/Ring/UI 共 8 表 | `Local/V3`：Chess/Item/Keyword(+Info)/NumberKeyword(+Info)/Status(+Info) 共 8 表；**无 Enemy/Ring/Process/UI** | `Local/V6`：Chess/Enemy/Item/Keyword(+Info) 共 5 表 |
| 内容量 | 随从 124 / 财宝 148 / 敌人 54 / 魔戒 12 | **随从 131（最多）/ 财宝 93** | 随从 112 / 财宝 85 / 敌人 3 |
| 关键词体系 | 33 个（含连击/重击/群攻/刷新术/消除术/加速/四系等）+ 27 条 Info | **17 个 + 4 数字关键词 + 2 状态**；另复用 V1 的连击/重击/群攻/刷新术/消除术/加速（不在 V3 表内） | 14 个（气/妖毒/冲锋/潜藏/弦锋/流火/墨杀/落星/山/海/煞/洪/元/炎） |
| 特色机制 | 魔戒、专属敌人、33 关键词、旧式多弹道（火球/暗影弹/死亡波/毒雾/雷暴…） | **9 种 V3 攻击类型 + `ChargeCounterEnum` 充能计数 + 蓄力 `isHold` + 状态计数器（污染/灼烧）+ 强化怪人链 + 局内累计 `GeneratedLifeV3` + 点击献祭财宝 & 财宝形态链（核地雷/失控重机枪/危险扳手/打火机/自动轻机枪）** | GroundBuff 地形（山/海）+ 气 Ki 资源/消耗 + 5 种带形状飞弹 + 4 种全局计数（煞/洪/元/炎） |
| 代码入口 | `V1.Script.Model.*`（TeammateBase/ChessBase/EnemyBase/MagicItemBase/MagicRingBase/BuffBase） | **`V3.Script.Model` 4 类**（TeammateV3Base/CD/Attack + StatusCounterBase）；`BattleChessManager.V3TeammateSetup`、`BattleManager.V3MagicReady`、`GameManager.loadV3Keyword`、`V3.Script.Common.Global` | `V6.Script.Model.*`（TeammateV6Base/CD/Attack、GroundBuffBase、BattleRecordModel） |
| 美术 | `teammate_`(100)+`teammate120_`(22)、`magicItem1_`(78)、`levelMagicItem_`/`endlessMagicItem_`、`enemy_`(47) | **`v3Enemy_`(117)+`v3EnemyExpand_`(14)=131（实为随从）；`v3Item_`(71)+`v3ItemExt_`(4)+`v3Unlimite_`(18)=93；无 v3 专属敌人图集前缀** | `V6Teammate_`(112)、`V6MagicItem_`(70)+`V6EndlessItem_`(14)、`V6Enemy_`(2) |
| 入口/流程差异 | 有完整 UI/Process/Ring（巴巴托斯/弗兰肯斯坦/西王母三 Boss 文案在此表） | 使用公共菜单/流程；由 `Local/V3` + V3 专属钩子切入；疑似对应“弗兰肯斯坦/Boss2”但未确认 | 使用公共菜单；`V6GroundBuffReady/V6LoadGroundBuff` 地形钩子 |

**一句话差异**：V3 是“克苏鲁+构造实验”主题、以**可全局计数的能量/闪电/灵感释放 + 充能阈值 + 污染/灼烧状态 + 强化怪人/点击献祭财宝**为核心的独立模式；V1 更偏魔戒/多关键词/专属敌人，V6 更偏地形 Buff+气资源+形状飞弹。

---

## 7. 可借鉴点与风险

### 7.1 可借鉴点

1. **“事件计数→阈值触发”的充能设计**：把能量/闪电/灵感做成全局可计数释放事件，充能卡只需声明 `(类型, 阈值, 效果)`，就能形成“产生端—放大端—充能端—终结端”的四层网络；实现上只需一个 `ChargeCounterEnum + Current/Max` 组件和 3 个事件，扩展成本低、组合深度高。适合我们做“羁绊/装备/棋子技能”的事件化计数系统。
2. **状态层数双用**：污染既加易伤又在 4 层触发当前生命 50% 的处决；灼烧每层按最大生命 2% 持续掉血。单条状态同时有“层数本身即价值 + 阈值爆发”两种读法，让上状态与吃状态两类卡自然互相需要，是低成本搭 BD 桥的好范式。
3. **具名支援 + 形态链**：树（树苗→小树→大树→古树）、鱼（水晶鱼/提灯鱼/黄金鱼/炸弹鱼等 + 垂钓者）、炸弹/电锯/机枪怪人（科学家强化 + 3 张点击财宝）、焦尸↔危险扳手↔打火机↔爆桶，搭配约 30 条“点名某卡”的财宝，给玩家清晰的拿牌目标与成长反馈；财宝“点击献祭换资源/变形态”提供主动操作空间，不只是被动数值。
4. **模块化混入 + 资源表驱动**：`TeammateV3Base` + `CDBase` + `AttackBase` + 逐卡 Script + `StatusCounterBase` 的组合，和枚举名=预制体/图集前缀的命名约定，让 131 张卡可以批量生产、自动校验；我们的工具链可借鉴“一份表（ID/名称/Info/英文名/品质段）驱动图集格子与预制体”的做法。
5. **统一小画布像素规格**：31×31 单位（有效约 24×25）与 18×18 物品（有效约 15×15），10 列紧排、RGBA32 非压缩、5–8 色，易批量产出且与图集格对齐；对独立游戏/原型期非常经济。

### 7.2 风险与注意事项

1. **卡池稀薄与学习成本**：131 随从 + 93 财宝且大量“点名某卡/某系”的支援，单卡只有在自己体系里才有价值；若没有清晰的系别/关键词 UI 标识（V3 的系别只写在效果文本，未见表内独立字段/图鉴页），新玩家在前几局容易拿不到组合。需要筛选/推荐/图鉴或降门槛的通用效果。
2. **跨模式命名与历史遗留污染工程**：`v3Enemy_` 实为随从图集、V3 与 V1 关键词 ID 冲突但文本复用 V1 的连击/重击/群攻/刷新术/消除术/加速、`v3NumberKeyword 消耗/气` 是 V6 文案残留、`MiniWhietHole`/`cdZeo`/`evilCurseBullet2.png` 等拼写/扩展名遗留；如果直接照搬或复制粘贴，很容易发生串表/串图/文档误读（本报告已纠正 `v3Enemy_` 的含义）。建议数据层做显式版本命名空间与自动校验（ID/文件/图集/枚举一致性）。
3. **数值失控与 RNG 叠加**：能量增幅器（同回合每层 +7 递增）、针尖（同回合每次翻倍）、蓄力永久加攻（战斗眼镜每冒险者 +8、铁拳套/动力拳套把概率叠到 80%/100%）、重击翻倍×反曲刀+100% 等存在指数/雪球风险；同时 35%/50%/65%/80% 概率链与“额外重复”在长波次下方差大。需做上限/封顶/保底与后期波次（33 波、偶数波）数值回归。
4. **美术规范不统一**：`v3Enemy_` 有 31/117 个含半透明像素，`v3Enemy_0` 全为半透明（0 不透明像素）；若我们要求硬边二值 alpha，需要统一清理/重导；`v3Item_` 有 9 个 bbox 触边（需确认是否切图溢出），以及 `rayV3` 等非 v3 前缀特效混在通用命名中，资产归档要按“机制归属”而不是仅按前缀。
5. **本地化缺口**：V3 没有 Enemy/UI/Process/Ring 表，V3 入口标题、Boss 名、引导文案、敌人名字依赖公共表（V1 UI/Process）或硬编码；`V3NumberKeywordText` 还残留 V6 的“气”文案。若我们要独立复用 V3 体系，需要补齐 UI/流程/敌人/图鉴文本与 5 语言一致性；此外本地化文件是 `id|||Text` 的轻量文本而非结构化配置（品质/系别/数值需从效果文本解析），工程化时建议改为结构化数据 + 自动生成文本。

---

### 附：证据索引（仅记录来源，不复制素材）

- 本地化：`Local/V3/V3{Chess,Item,keyword,NumberKeyword,Status}Text_{SimpleChinese,TraditionalChinese,English,Spanish,Russian}.txt` 与对应 `_Info_*`（共 40 文件；其中 `V3ChessText` 262 行、`V3ItemText` 186 行等）。
- 代码元数据：`EndOfBoss_Data/il2cpp_data/Metadata/global-metadata.dat`（v29）解析的 Type/字段方法表（缓存：`C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_metadata_types.json`）与 `globalgamemanagers.assets` 的 `Assembly-CSharp` MonoScript 清单。
- 美术：`EndOfBoss_Data/resources.assets` + `resources.assets.resS`；导出样本与批次统计：
  `C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_v3_exports\`（PNG 10 个、`*_stats.json` 5 个）。
- 参考（仅对照，不沿用其“版本演进”框架）：`D:\自走棋\docs\research\end_of_boss_teardown.md`。
