# 《魔王终局》（EndOfBoss）拆解报告

> 分析对象：Steam 安装目录 `D:\steam\steamapps\common\魔王终局`
> 分析方式：只读；未修改游戏目录，未向仓库复制任何游戏素材，未提交 git。解包/导出样本只写入系统临时目录 `C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_exports\`。
> 引擎：Unity **2021.3.18f1c1** + IL2CPP（`global-metadata.dat` version 29，magic `0xFAB11BAF`）。
> 日期：2026-12-17。

---

## 0. 一句话结论

《魔王终局》是一款**版本隔离式迭代**的像素风自走棋/肉鸽游戏：V1（暗黑西幻/克苏鲁）、V3（科幻实验/克苏鲁混合）、V6（中国神话）三套内容完整重写并**共存于同一份程序集和资源包**中，靠 `Local/V1|V3|V6` 与独立资源前缀切换。V6 以 **14 个只读关键词**（气/妖毒/冲锋/潜藏/弦锋/流火/墨杀/落星/山/海/煞/洪/元/炎）搭出“地形 + 状态层数 + 弹道”的三维组合空间，随从技能几乎全部落在 **[计时N] / [消耗N] / [潜藏] / 被动光环**四种模板上；财宝/遗物则用 **85 个效果**去改写、放大或引爆这些模板。代码层是“`Manager` 状态机 + 事件总线 + `Model` 数据对象 + 每张牌独立 `XxxScript` 组件”的重型数据驱动架构，扁平、直接、堆叠式，和玩法上的“关键词只读、组合爆炸”高度同构。

---

## 1. 美术素材

### 1.1 资源总览

`EndOfBoss_Data/resources.assets`（80.6 MB）是主资源文件：

| 对象类型 | 数量 | 说明 |
|---|---:|---|
| Sprite | 2045 | 全部在 `resources.assets` 内（另 `sharedassets*` 共 464 个 Sprite） |
| Texture2D | 1064 | 格式：RGBA32 ×1037、RGB24 ×21、Alpha8 ×3（SDF 字体）、DXT1 ×2（`numFont_0`）、DXT5 ×1（`EmojiOne`） |
| GameObject | 2338 | 预制体/UI/特效对象 |
| MonoBehaviour | 1497 | 卡牌脚本/UI 脚本实例 |
| AnimationClip | 83 | 全部 `.assets` 合计 91 条 |
| Animator | 81 | — |
| AudioClip | 60 | 音效/语音片段 |

- `globalgamemanagers.assets`：1894 对象，1 个 Texture2D，无 Sprite。
- 其余 `sharedassets0..10.assets`：`sharedassets1.assets` 最大（751 对象，369 Sprite / 369 Texture2D / 6 AnimationClip），应是 UI/公共图集；`sharedassets2/3` 各 1 条 AnimationClip。
- **像素图集全部为 2 的幂/整数网格排布**：Sprite 的 `m_Rect` 即图集单元尺寸（无 padding），Texture2D 的像素数据通过 `m_StreamData` 存放在 `resources.assets.resS`（28.8 MB）；`sharedassets1.assets.resS` 另 103 MB。
- 初始 UnityPy 直接 `Texture2D.read()` 会因对象尾部多 24 字节导致 TypeTree 长度校验失败。本次改为**手写解析 Texture2D 头**（name、width/height、format、CompleteImageSize、m_StreamData offset/size/path 偏移已核对，见附录），再按偏移从 `.resS` 切片并用 Pillow 读取，100% 成功。

### 1.2 随从 / 敌人 / 物品图集规格

Sprite 命名前缀、数量、`m_Rect` 尺寸与所属 Texture2D：

| 前缀 | Sprite 数 | Rect 尺寸 | 所属 Texture2D（尺寸） | 推断用途 |
|---|---:|---|---|---|
| `V6Teammate_` | 112 | 31×31 | `V6Teammate` 310×372（RGBA32） | V6 随从（索引 0..119，缺 111..118 共 8 个槽位） |
| `teammate_` | 100 | 31×31 | `teammate` 310×310 | V1 随从 |
| `teammate120_` | 22 | 31×31 | `teammate120` 310×310 | 旧版补充随从（编号 0..22，22 个） |
| `TemmateDLC1_` | 45 | 31×31 | `TemmateDLC1` 310×310 | DLC1 随从（拼写如此） |
| `v3Enemy_` | 117 | 31×31 | `v3Enemy` 310×372 | V3 敌人 |
| `v3EnemyExpand_` | 14 | 31×31 | `v3EnemyExpand` 310×93 | V3 敌人扩展 |
| `enemy_` | 47 | 31×31 | `enemy` 310×248（两个同名 Texture） | V1 敌人 |
| `V6Enemy_` | 2 | 31×31 | `V6Enemy` 310×248 | V6 敌人图标（文本仅 3 条） |
| `V6MagicItem_` | 70 | 18×18 | `V6MagicItem` 180×180 | V6 财宝（索引 0..95，缺 26 槽） |
| `magicItem1_` | 78 | 18×18 | `magicItem1` 180×180 | V1 财宝 |
| `v3Item_` | 71 | 18×18 | `v3Item` 180×180 | V3 财宝 |
| `v3ItemExt_` | 4 | 18×18 | `v3ItemExt` 180×180 | V3 财宝扩展 |
| `v3Unlimite_` | 18 | 18×18 | `v3Unlimite` 180×180 | V3 无尽模式财宝 |
| `levelMagicItem_` | 20 | 18×18 | `levelMagicItem` 180×180 | 关卡/等级财宝 |
| `endlessMagicItem_` | 24 | 18×18 | `endlessMagicItem` 180×180 | 无尽模式财宝（旧） |
| `V6EndlessItem_` | 14 | 18×18 | `V6EndlessItem` 180×180 | V6 无尽财宝 |
| `v8MagicItem_` | 15 | 18×18 | `v8MagicItem` 180×180 | V8（后续/试验）财宝 |
| `whiteStar_` / `yellowStar_` | 100 / 100 | 19×14 | `whiteStar` / `yellowStar` 190×140 | 星级/品质图标 |
| `M*` / `L*` | 60 / 60 | 139×71 | 每张一个 139×71 Texture | 大型立绘/横幅/关卡切换类 |
| `A..G*` | 各 21 | 101×85 左右 | 每张独立 Texture | 过场/结局 CG 或大图（配套 `*Lose` 已有 `MageLose` 等） |
| 数字 `0..15`、`40..51`、`96&112` 等 | 多组 | 多为 41×41 | 每张独立 Texture | 伤害数字/连击/特效帧（`*_1..*_9`） |

**关键规格结论：**

- **普通单位/敌人：31×31 像素**（不是 64×64）。图集按 10 列网格紧密排列（310 = 10×31；372 = 12×31），`Sprite` 的 `m_PixelsToUnits = 100`、`pivot = (0.5, 0.5)`、`settingsRaw = 64`（无 packing rotation）。
- **财宝/物品图标：18×18 像素**，图集 180×180 = 10×18。
- 单位有效内容约 **24×25 px**（31×31 画布内留 3–4 px 透明边），物品有效内容约 **15×15 px**（18×18 内留边）。说明美术按“小画布 + 中心构图”绘制，单位/物品的像素密度一致（每格一个逻辑像素）。
- 图集贴图全为 **RGBA32、未压缩、非 mipmap**，无 DXT 压缩（仅字体/`numFont_0`/`EmojiOne` 例外），对像素风保真友好；但单图集贴图内存代价较高（`common SDF Atlas` 一个就 8192×8192 Alpha8 = 64 MB）。
- 图标资产带明显“历史堆积”：V1/V3/V6/V8/DLC/Endless 的 31×31 或 18×18 图集全部并存，且命名有拼写遗留（`TemmateDLC1`、`v3Unlimite`、`Reslt_WinMore`、`ruun` 等）。

### 1.3 代表性精灵导出与像素统计

已导出到临时目录 `C:\Users\honglin.huang\AppData\Local\Temp\opencode\eob_exports\`（**未放入仓库**）：

| 导出文件 | 来源 Sprite | 画布 | 透明像素 | 不透明/半透明 | 有效 bbox (l,t,r,b) | 不透明 RGB 色数 | 备注 |
|---|---|---|---:|---|---|---:|---|
| `v6_unit_1.png` | `V6Teammate_1` | 31×31 | 676 (70.4%) | 285 / 0 | (7,4,24,27) = 17×23 | 15 | 橙发人形像素小人，二值 alpha |
| `v6_unit_68.png` | `V6Teammate_68` | 31×31 | 402 (41.8%) | 559 / 0 | (1,5,30,28) = 29×23 | 5 | 暖色兽形/龙形，色数极少 |
| `v6_item_1.png` | `V6MagicItem_1` | 18×18 | 180 (55.6%) | 144 / 0 | (3,1,15,17) = 12×16 | 4 | 深蓝底亮点的宝珠/果实图标 |
| `v6_item_28.png` | `V6MagicItem_28` | 18×18 | 116 (35.8%) | 208 / 0 | (1,1,17,17) = 16×16 | 6 | 蓝白色圆形法宝图标 |
| `v3_enemy_1.png` | `v3Enemy_1` | 31×31 | 467 (48.6%) | 455 / 39 | (3,3,31,28) = 28×25 | 11 | 黄袍/金冠敌人，存在 39 个半透明抗锯齿边像素 |
| `ui_selectChessTitle.png` | `selectChessTitle` | 69×25 | 48 (2.8%) | 1677 / 0 | 满画布 | 5 | UI 标题条，硬边二值 alpha |
| `ui_keywordBorder.png` | `commonKeywordBorder` | 61×40 | 12 (0.5%) | 2428 / 0 | 满画布 | 4 | 关键词底框，9-slice 风格 |

全量批次统计：

| 批次 | n | 平均透明占比 | 平均不透明/半透明 | 平均不透明色数（范围） | 平均 bbox | 触边精灵数 |
|---|---:|---:|---|---:|---|---:|
| V6Teammate（31×31） | 112 | 58.8% | 40.7% / 0.1% | 8.5（3–16） | 24.0×24.9 | 1 |
| V6MagicItem（18×18） | 70 | 50.6% | 49.4% / ~0% | 5.1（3–11） | 14.9×14.9 | 0 |
| v3Enemy（含 Expand，31×31） | 131 | 58.3% | 39.5% | 8.6（3–20） | 24.0×24.6 | 6 |
| teammate（含 teammate120） | 122 | 59.1% | 21.2% | 6.8（3–15） | 23.1×23.8 | 1 |
| magicItem1（18×18） | 78 | 46.0% | 53.4% | 5.9（3–12） | 15.5×15.5 | 9 |

**像素密度结论：** 单帧角色用色非常克制（中位数约 5–8 色，上限 16–20 色），alpha 几乎全为 0/255 硬边（仅个别敌人/特效含少量半透明），是典型 **1x 低分辨率像素画 + Nearest 过滤**。当前项目若要对标，V6 单位可按 **31×31（有效约 24×25）**、物品按 **18×18** 对齐；动画帧靠独立图集帧序列或简单补间，不依赖骨骼网格。

### 1.4 UI、DLC 与命名规律

- **UI 精灵命名**：无统一前缀，多为小写驼峰/全小写 + 功能后缀，例如按钮 `confirmButton/cancelButton/selectChessButton/refreshItem/delTeamCancelBtn`，面板 `fullMagicItemInfo/simpleMagicItemInfo/ringSimpleInfo/configborder/chessBagBorder/chessBagScroll/tooltip`，结果条 `Result_WinWave/Result_diamondLost/Reslt_WinMore`，标题/提示 `selectChessTitle/newWaveShow/introBack`，状态小图标 `ShaBig/ShaSmall/YANsmall/HONG/HONGBig/flowFire_0/StatusBurn/StatusPollute/attackUp/attackDown/speedUp/buffFlash`。规律是 **“功能词 + Button/Border/Info/Show/Icon”**，大小写不统一；同一语义常有多尺寸（`Big/Small/小`）。
- **DLC 相关**：`TemmateDLC1_*` 45 个 31×31 随从；`DLC1ItemOther`、`DLC1ItemChinese` 2 个 18×18 物品图标；代码/配置里还有 `DLC1` 开关与 `DLC1SkinOn/DLC1ModeOn`（`GameProcessModel`、`GameManager` 字段）。另有 `v8MagicItem_*` 15 个（疑似后续 V8/新版物品）、`V6EndlessItem_*` 14 个、`v3Unlimite_*` 18 个、`endlessMagicItem_*` 24 个等模式扩展资源。
- **特效/弹道序列**：`FireBall 8 帧`、`Fire1..Fire5` 各 7 帧、`lightning 21 帧`、`thunder 8`、`boom 10`、`energyboom 8`、`HIT-export 6`、`Hit-export 7`、`AOE-export 8`、`ElecGrenadeBoom 10`、`ChiXiao 10` 等。命名带 `-export`、数字序号或中文拼音（`GuSheng`、`ChiXiao`、`FANtian-export`、`XUAN`、`HONG-export`），部分直接沿用旧版/外部导出文件名。

### 1.5 AnimationClip 命名与帧数线索

全部 `.assets` 共 **91 条** AnimationClip（`resources.assets` 83 条，`sharedassets1` 6 条，`sharedassets2/3` 各 1 条）。用 UnityPy 读取 `m_MuscleClip.m_Clip.m_DenseClip.m_FrameCount` 得到真实帧数：

| Clip 名 | 条数 | 帧数分布 | SampleRate | 解读 |
|---|---:|---|---|---|
| `run`（含 `ruun`） | 31+1 | 多为 8、9、12 帧；少数 13/15/17/62/21 | 12（少数 18/24） | 单位/UI 跑动、循环动画，主流 12 fps |
| `IDLE` / `Idle` | 8+1 | `IDLE`：8 帧 ×6、62 帧 ×2；`Idle` 8 帧 | 12 / 20 | 短待机 8 帧为主，长待机 62 帧 |
| `hit` / `shoot` | 8 / 1 | hit 8–16 帧（8、9、11、12、16）；shoot 8 帧 | 8 / 12 | 受击/射击特效 |
| `explo` / `bullet` / `cast` / `eat` / `smallHit` / `bigHit` | 各 1 | 8–14 帧 | 12 | 通用战斗特效序列，和 6–14 张 Sprite 序列对应 |
| `step1..step7` | 各 1 | 28、29、28、27、27、27、27 帧 | 前 3 个 15，后 4 个 12 | 引导/剧情分步动画 |
| `Cirt` / `Normal` | 1 / 1 | 122 帧 / 80 帧 | 60 | 可能是暴击/伤害飘字或开场长动画 |
| `show` / `title` / `titleRUn` / `loading` | 3 / 1 / 1 / 1 | show 62 帧；title 63、62；loading 20 | 12 / 24 | UI 进场/标题循环/加载 |
| `deadWaveRun` / `fireballRun` / `posionRun` / `shieldRun` / `thunderRun` / `refreshStarRun` / `removeRun` / `selectBorderRun` / `moveOut` / `stolen` / `flowFireHit` / `evilCurseBulletAnim` / `Hide` / `Rotate` / `whiteTick` / `DmgShowIdle` | 各 1 | 2–20 帧不等 | 12（`evilCurseBulletAnim` 24） | 逐特效命名的 Sprite 序列播放器 |

结论：**动画以 12 fps 的逐帧 Sprite 序列为主**，短特效 8–14 帧、待机 8 或 62 帧、长演出 20–122 帧；用独立 `AnimationClip` 驱动 `SpriteRenderer` 帧切换，而非复杂状态机/骨骼。

---

## 2. 代码结构

### 2.1 程序集与第三方库（`ScriptingAssemblies.json`）

除 `Assembly-CSharp.dll` 外，非 UnityEngine 模块包括：

| 类别 | 程序集 | 用途推断 |
|---|---|---|
| Steam | `com.rlabrecque.steamworks.net.dll` | Steamworks.NET：成就、云存档、Workshop、DLC 检测（代码中有 `SteamManager`、`SteamWorkshop`、`DLC1`、`BGetDLCDataByIndex` 等） |
| 像素/2D | `Unity.2D.PixelPerfect.dll`、`Unity.2D.Animation.Runtime.dll`、`Unity.2D.IK.Runtime.dll`、`Unity.2D.Common.Runtime.dll`、`Unity.2D.SpriteShape.Runtime.dll` | Pixel Perfect 相机、2D 动画/IK/SpriteShape |
| 性能 | `Unity.Mathematics.dll`、`Unity.Burst.dll`、`Unity.Burst.Unsafe.dll`、`Unity.Burst.Cecil*.dll` | Burst/Mathematics（可能被 2D 动画或插件依赖） |
| UI/文本 | `Unity.TextMeshPro.dll`、`UnityEngine.UI.dll` | TMP 文本（SDF 字体图集）、UGUI |
| JSON | `Newtonsoft.Json.dll` | 本地存档/配置/Mod 数据序列化（`UserData`、`Serialization`、`ModReader`） |
| 服务 | `Unity.Services.Core*.dll`、`Unity.Services.Analytics.dll`、`Unity.Services.Core.Telemetry.dll` | Unity Services 分析/遥测（`ugs_analytics_cache` 字面量） |
| 其它 | `Unity.Timeline.dll`、`Unity.InternalAPIEngineBridge.001.dll` | Timeline、内部桥接 |

### 2.2 MonoScript 命名空间分布

`globalgamemanagers.assets` 中 `Assembly-CSharp` 的 MonoScript 共 **1048 个对象、1022 个不同类名**（含重复/历史遗留对象）：

| 命名空间 | 数量 | 主要类 |
|---|---:|---|
| `''`（全局） | 988（不同名 972） | 910 个 `*Script` 组件（卡牌/UI/特效行为），78 个非 Script：`BattleManager`、`BattleChessManager`、`BattleBuffManager`、`BattlePlayerManager`、`BattleWaveManager`、`BattleMagicItemManager`、`BattleUIManager`、`BasicEnemyManager`、`DefaultEnemyPoolManager`、`SteamManager`、`SteamWorkshop`、`LocalV6Chess`/`LocalV6Item`/`LocalV6Enemy`/`LocalV6Keyword`、`LocalChess`/`LocalItem` 等本地化包装类、`LeanTween` 系列、`ButtonExt` 等 |
| `V1.Script.Model.Life` | 11 | `TeammateBase`×5、`EnemyBase`×4、`ChessBase`、`SimpleChessInfoUI` |
| `V1.Script.Model.Battle` | 7 | `AttackModel`、`AttackModifyModel`、`AttackResultModel`、`ChessBoardUnit`、`EffectBase`、`ItemContainerData`、`SelectionModifyModel` |
| `V1.Script.Model.Data` | 6 | `KeywordDataModel`、`LocalDataModel`、`SelectionDataModel`、`TeammateDataModel`、`TeammateLevelModel`、`WaveDataModel` |
| `V3.Script.Model` | 4 | `TeammateV3Base`、`TeammateV3CDBase`、`TeammateV3AttackBase`、`StatusCounterBase` |
| `V6.Script.Model.Life` | 3 | `TeammateV6Base`、`TeammateV6CDBase`、`TeammateV6AttackBase` |
| `V6.Script.Model.Buff` | 1 | `GroundBuffBase` |
| `V6.Script.Model.Battle` | 1 | `BattleRecordModel` |
| `V6.Script.Effect.Component` | 1 | `ShadowTrail` |
| `V6.Script.Common` / `V5` / `V4` / `V3` / `V1.Script.Common` / `V1.Script.Core` / `V1.Script.Data` | 各 1–4 | 各版本 `Global` 路径常量、`GameManager`、`UserData`、`ModReader`、`Local` 数据表、事件/输入工具 |
| 其他零散 | 7 | `CanvasAspect`、`TranslateText`、`TooltipExt`、`WinInfo`、`LinkOpener`、`SelectUnitBase`、`StarSpawnScript` 等 |

注：MonoScript 的名字/命名空间只代表 Unity 资产里的脚本引用，存在同名多份（5 个 `BattleManager`、4 个 `BattleChessManager`、5 个 `TeammateBase` 等），应是不同时期重命名/重导入留下的孤儿资产；运行时真实类型以 `global-metadata.dat` 为准。

### 2.3 元数据级类结构（`global-metadata.dat` 实际解析）

版本 29 的元数据头部表已用纯 Python 结构体解析：**9691 个 TypeDefinition、74062 个 MethodDefinition、39400 个 FieldDefinition**；字符串堆为 66182 个可读标识符（null 分隔）。命名空间为 `V1/V3/V4/V5/V6/V8` 的自定义类型共约几十个核心类，其余约 906 个 `*Script` 类位于全局命名空间，另有大量 `XxxInfo`（142 个）、`XxxData`（74 个）等配置/数据类。

#### 核心 Model / 基类（字段与方法摘要）

| 类（命名空间） | 关键字段 | 关键方法 | 说明 |
|---|---|---|---|
| `V1.Script.Model.Life.ChessBase` | `lifeKey`、`LifeInstanceKey`、`HPMax/_hp/ShieldMax/Shield/IsDead`、`ActionPoint/CurrentAP`、`Damage`、`Round/OriginRound`、`CurrentOriginPos`、`RelationType`、`LifeType`、`OnChessBoard`、`BattlePos`、`active` | `Init`、`InfoInit`、`loadBaseComponent`、`SetChess`、`SetChessPos`、`SetChessOut`、`MoveOut`、`ClearOnBoard`、`DirectDamage`、`CheckAction/OnCheckAction`、`RunAction/OnRunAction`、`Countdown/OnCountdown/ResetCountdown`、`Remove`、`ShowSelector` | 棋盘生命体基类：位置、血量、护盾、行动点、回合与倒计时、行动检查/执行管线 |
| `V1.Script.Model.Life.TeammateBase` | `AttackType`、`Quality`、`Tick`、`NearByUnits`、`OnBoardWeight`、`DamageStack/dmgStack/dmgMax`、`WaitRemove`、`OriginRender`、`DLC1Render` | `OnInit`、`V4Init`、`V5ComponentShow`、`Countdown/OnCountdown/ResetCountdown/SpeedUp`、`ChangeDamageAttr`、`GetMainTarget`、`ActiveAttack/AttackTarget/attackTargetDelay`、`physicalMeleeAttackEffect`、`physicalRangeAttackEffect`、`shadowRangeAttackEffect`、`bloodRangeAttackEffect`、`fireRangeAttackEffect`、`thunderAttackEffect`、`posionAttackEffect`、`deadWaveAttackEffect`、`bladeWaveAttack`、`ForceRunAction`、`SetBoardWeight`、`GetCustomAttr/SetCustomAttr` | V1/V2 随从基类：攻击类型分流、普攻/技能协程、棋盘权重、自定义属性；V3/V6 另有独立命名的 `TeammateV3Base`/`TeammateV6Base` 及配套 CD/Attack 组件类 |
| `V1.Script.Model.Life.EnemyBase` | `Status`、`Tick`、`RefreshDropRate`、`DeleteDropRate`、`AttackedTimes`、`HpModify`、`Quality`、`StatusCounterList`、`Sealed`、`cg` | `OnInit/OnInfoInit/OnQulityInit`、`LoadData`、`DirectDamage`、`OnDirectDamage`、`ModifyRealDmg`、`OnCountdown`、`Heal`、`Attack/attackAction/attackSealed`、`Seal/SealFail`、`ExcuteDead/OnExceteDead`、`stolen`、`showDiamonStolen`、`AddStatusCounter/CheckStatusCounterAction` | 冒险者/敌人基类：掉率修正、受击计数、状态计数器、死亡/盗宝演出 |
| `V1.Script.Model.Item.MagicItemBase` | `_itemKey`、`ItemInstanceKey`、`ItemType`、`ItemTag`、`ItemQuality`、`OriginRound/Round`、`CountdownStep`、`FinishAction`、`isLevelItem`、`disablePool`、`clicked` | `Init`、`SetData`、`loadBaseComponent`、`ControllerAction`、`OnClicked/ResetClick`、`CheckAction/OnCheckAction`、`RunAction/OnRunAction`、`runFinish`、`ItemRemove/OnItemRemove` | 财宝/遗物基类：统一“检查→执行→完成”生命周期，支持点击触发与倒计时 |
| `V1.Script.Model.Buff.BuffBase` | `buffKey`、`Round`、`Status`、`WaitDestory`、`ActiveFinish`、`Info`、`BuffTag`、`bigRender/smallRender` | `Init`、`loadComponent`、`OnInit`、`AddRound`、`Active/OnActive`、`RoundReset`、`showActiveAnim`、`onActiveFinish`、`notifyRemove`、`GetName/GetInfo` | 通用 Buff：回合数、层数、动画完成回调 |
| `V6.Script.Model.Buff.GroundBuffBase` | `buffKey`、`BattlePos`、`Tag`、`WaitDestory`、`ActiveFinish`、`showList`、`showSprite`、`hasChangeMaterial` | `Init`、`Show`、`OnInit`、`Active/OnActive`、`showActiveAnim`、`CanOperate`、`onActiveFinish`、`Remove/OnRemove` | **V6 地形 Buff**（山/海）：绑定棋盘格 `BattlePos`，可被“生成/移除/覆盖/触发” |
| `V3.Script.Model.StatusCounterBase` | `statusCounterName`、`StatusInstanceKey`、`TargetColor`、`Parent`、`StatusTag`、`rankSprite`、`FinishAction` | `Init`、`LoadData`、`ShowAnim`、`CheckAction/OnCheckAction`、`RunAction/OnRunAction`、`Remove`、`GetColor`、`NewCounterIn` | V3 状态计数器（污染/灼烧/充能等层数的可视化与结算） |
| `V1.Script.Model.Battle.AttackModel` / `AttackModifyModel` / `AttackResultModel` | `Damage`、`AttackSource/TeammateSource/MagicItemSource`、`AttackType`、`IsCirt/CirtRate/CirtDamageRate`、`IsAoe/AoeMax`、`IsCombo/ComboTimes`、`Tag1/Tag2`；`ModifyDelay`；`TotalDamage/IsDead/IsCrit/IsDodge/IsBlock/IsAttackDead` | `IsPhysicalAttack`、`IsMelee`、`Copy` | 攻击描述/修正/结果三件套；`AttackTypeEnum` 覆盖从 V1 的 `PhysicalMelee/BladeWave/PhysicalRange/FireBall/ShadowBall/DeadNova/Posion/Thunder/...` 到 `V6EvilPoison/V6StringSharp/V6FlowFire/V6WindSnake/V6MoKill/V6FallenStar` |
| `V1.Script.Model.Battle.ChessBoardUnit` / `ItemContainerData` / `EffectBase` | `BattlePos/TransformPos/Chess/SafeWeight`；`ItemPlace/Index/Placed/ItemInstanceID`；`Origin/Target/RunTime` | — | 棋盘格数据、财宝槽位数据、特效基类 |
| `V1.Script.Model.Data.WaveDataModel` / `TeammateDataModel` / `TeammateLevelModel` / `SelectionDataModel` / `KeywordDataModel` | `hpMax/round`；`Normal/Rare/Epic/Legendary/LevelChess`；`Level/RareRate/EpicRate/LegendaryRate`；`LifeType/Quality/SelectNum/FinishAction/Finished`；`Data` | — | 波次、卡池分品质、等级掉率、招募选择状态、关键词数据 |
| `V1.Script.Model.Battle.SelectionModifyModel` | `RareRateModify/EpicRateModify/LegendaryRateModify`、`TotalSelectionNum`、`CurrentRefreshTime`、`CanSkipSelect` | — | 招募/刷新的动态概率修正 |
| `V3` / `V6` 随从组件 | V3：`TeammateV3Base`（`ChargeCounterType/Max/CurrentChargeCounter`、`isHold`、`innerAttackFinish`）+ `TeammateV3CDBase` + `TeammateV3AttackBase`；V6：`TeammateV6Base`（`<Ki>k__BackingField`、`GetCustomAttr/SetCustomAttr`）+ `TeammateV6CDBase` + `TeammateV6AttackBase` | V6 `TeammateV6Base`：`get_Ki/set_Ki`、`get_V6Damage`、`UseKi`、`OnKiSpend`、`SetKi`、`AttackTarget`、`attackV6TargetDelay`、`evilPoisonAttackEffect`、`windSnakeAttackEffect`、`stringSharpAttackEffect`、`flowFireAttackEffect`、`moKillAttackEffect`、`fallenStarAttackEffect`；**CDBase**：`OnCheckAction/OnRunAction/OnTeamRunning/OnTeamAfter`；**AttackBase**：`OnCheckAction/OnRunAction/OnTeamRunning` | V6 把“气资源 + 5 种弹道特效”集中进 `TeammateV6Base`，把“计时触发”放进独立 `CDBase` 组件、把“攻击时触发”放进 `AttackBase` 组件，实现**组合式混入**；V3 同理（充能计数、蓄力、弹道特效） |

#### 核心 Manager（全局命名空间）

| 类 | 关键字段 | 关键方法（选取） | 职责 |
|---|---|---|---|
| `BattleManager`（195 方法） | `battleChessManager`、`battleUIManager`、`battleWaveManager`、`battlePlayerManager`、`battleMagicItemManager`、`battleBuffManager`；`StepList`/`StepSubList`、`PrevStep/CurrentStep`；大量事件 `OnBattleStart`、`OnWaveFinish`、`OnRemoveTeammate`、`OnSkillRemoveTeammate`、`OnAddTeammate`、`OnSelectedTeammate`、`OnChessCountdownZero`、`OnTeammateForceCast`、`OnEnemyDead`、`OnBefore/AfterSingleAttack`、`OnModifyAttack`、`OnCirtAttack`、`OnComboAttack`、`OnAoeAttack`、`OnBuffAdd`、`OnChargerCounterActive/Zero`、`OnHoldModify`、`OnGroundBuffChange`、`OnKiUsed`；`GroundBuffs`、`PlayeingRecordData`、`CurrentLevel/CurrentMode/CurrentCG`、`EnemyKilled` | `init/initData/beforeInitExpand`、`InitStep/NextStep/NextStepDelay/nextStepProcess/StepEvent/FinishSubStep`、`StartFight`、`ChooseChess`、`DamagePlayer`、`AddRefreshTimes/GetRefreshTimes/RemoveRefreshTimes`、`AddDeleteTimes/GetDeleteTimes/RemoveDeleteTimes`、`AddTeammate/RemoveTeammate/DestoryTeammate/ChangeTeammate`、`TeammateCountdownZero/TeammateForceCast`、`LoadTeammatePrefab`、`ShowGetSingleTeammate/ShowGetSingleEnemy`、`AddEnemy/RemoveEnemyWithoutEffect/NotifyEnemyDead`、`AddMagicItem/RemoveMagicItem/ReplaceMagicItem/GetItemContainer`、`GetTeammateSelection/GetTeammateSelectionByQuality/CanSkipChessSelect`、`ModifyAttackModel/AttackTarget/AttackTeammate`、`AddBuff/HasBuff`、`AddGroundBuff/RemoveGroundBuff/HasGroundBuff/GetEmptyGroundList/loadGroundBuff`、`GetRewardNum/SaveGame/SaveWin/SaveLose/SaveCombo`、`chargeResultAchievement/checkWave54` | 全局战斗协调者 + 事件总线；持有所有子 Manager 和状态机 `Step` |
| `BattleChessManager`（57 方法） | `chessBoard`、`chessUnits`、`enemyList`、`teammateList`、`actionChessList`、`enemyListCache`、`EnemyAttackList`、`GeneratedLife/GeneratedLifeV3` | `get_GroundBoard`、`Init/LoadData/LoadTeammatePrefab/loadChessBoard`、`GenerateEnemy/AddEnemy`、`InitTeammates/AddTeammate/RemoveTeammate/ChangeTeammate`、`ChessSetup/V3TeammateSetup/clearChessBoard/clearCache`、`TeammateReady/TeammateRunning/TeammateCountdown/TeammateAfter`、`EnemyCheck/EnemyCountdown/EnemyReady/EnemyRunning/EnemyAttack/attackFinish`、`CheckDrop`、`SearchNearbyUnit/SearchNearByTeammate/CheckNearBy/CheckRightNearBy/CheckNearbyWall/CheckNearbyCorner` | 棋盘与单位生命周期；按 `Step` 拆分我方/敌方子阶段；邻接/列/墙/角落查询 |
| `BattleBuffManager`（11 方法） | `BuffList`、`buffContainer`、`activeList` | `Init/LoadData/AddBuff/HasBuff/ActiveBuff/RoundReset/activeFinish` | Buff 列表与回合重置 |
| `BattlePlayerManager`（18 方法） | `deleteTimes/deleteUsed`、`refreshTimes/refreshUsed`、`hp` | `Init/InitData/LoadData/SetStatus/DamagePlayer`、`AddRefreshTimes/GetRefreshTimes/RemoveRefreshTimes`、`AddDeleteTimes/GetDeleteTimes/RemoveDeleteTimes` | 玩家资源：生命、刷新术次数、消除术次数 |
| `BattleWaveManager`（23 方法） | `currentStage`、`CurrentWaveRound`、`LostDiamondInWave`、`CurrentWave` | `Init/LoadData/NextWave/GetEnemies/GetWaveData/GetInitTeammates/GetTeammateSelection/GetTeammateSelectionByQuality/GetWaveQulity`、`CheckEnemyAllDead/CheckWin/LostDiamond/IsWinWaveEariler/IsLostDiamond` | 波次推进、敌人生成、关卡/波次数据、胜负与掉钻 |
| `BattleMagicItemManager`（18 方法） | `mageicItemList`、`magicRingList`、`itemContainerLeft/itemContainerRight`、`magicItemContainer`、`itemContainerDatas`、`actionList` | `Init/LoadData/InitRing/LoadRing/loadContainer`、`GetMagicItemPlace`、`AddMagicItem/GetItemContainer/ReplaceMagicItem/RemoveMagicItem`、`MagicItemReady/subStepFinish/finish` | 财宝/魔戒槽位管理与生命周期 |
| `BattleUIManager`（50 方法） | 按钮/文本/弹窗预制体、`btnRefresh/btnDelete/refreshTimesNumber/deleteTimesNumber/teammateNumber`、`DiamondList`、`ranks`、`debug` | `Init`、`ShowRefreshStar/ShowDeleteStar/ShowRefreshTimes/ShowDeleteTimes/ShowTeammateNumer`、`ShowWaveNum/ShowLevelNum`、`ShowSelectChessDialog/ShowGetSingleTeammate/ShowGetSingleEnemy/ShowWaveWinDialog/ShowNewWave`、`AddBattleRecord/DiamondDamageAnim` | 战斗 UI 刷新、弹窗、日志记录表现 |
| `BasicEnemyManager` / `DefaultEnemyPoolManager` | `DefaultEnemyPoolManager`：`waveModels`、`initTeammates`、`initRandomTeammates`、`initRandomNum`、`LevelData` | `GetEnemyPrefab/GetWaveData/CheckTotalWaveNumber/GetInitTeammatePrefab/GetTeammateSelection/GetTeammateSelectionByQuality/GetWaveQulity` | 敌人预制体与关卡敌人池；`BasicEnemyManager` 仅 `OnEnemyInit/GetName/GetInfo` |
| `V1.Script.Core.GameManager`（71 方法） | 单例 `_instance`；`Boss1/Boss2` 三套数据（`TeammateData`/`MagicItemData`/`UnlimitMagicItemData`）、`LevelMagicItemData`、`KeywordData/NumberKeywordData/CountdownKeyword`、`Config`、`GameProcess`、`LevelDataPrefab/UnlimitDataPrefab/BloodDataPrefab`、`RingData`、`Version`、`DLC1` | `Init/loadKeyword/loadV3Keyword/loadV6Keyword/ReloadKeyword/loadConfig/loadProcess/ResetProcess/SetLevel/loadLevelData/loadRingData/LoadSource/loadChessPrefab/loadMagicItemPrefab/LoadUnlimitMagicItemPrefab/loadLevelMagicItemPrefab`、`FindTeammateByName/FindTeammateByLifeKey/GetMixAudioVol` | 全局单例：启动加载三套本地化与配置、关卡/魔戒/资源，`DLC1` 开关 |
| `V1.Script.Data.UserData` | `dirpath`、`RecordFile`、`ConfigFile`、`ProcessFile` | `GetLocal/GetProcess/SaveProcess/GetConfig/SaveConfig/getDefaultConfig/GetPlayingRecord/SavePlayingRecord` | 本地存档：记录、配置、**进程存档 `ProcessFile`**（对应 `Processes/main*.mm`） |
| `V1.Script.Data.Model.PlayingRecordModel` | `RecordID`、`CurrentBossName`、`Level`、`GameRunning`、`PlayerHP`、`CurrentWaveIndex/CurrentWaveRound`、`RefreshTimes/DeleteTimes/RefreshUsed/DeleteUsed`、`EnemyKilled/Enemies/EnemiesCache`、`Teammates/MagicItems/MagicRings/Buffs`、`Mode`、`GeneratedLifes/GeneratedLifesV3`、`CurrentCG`、`GroundBuffs` | 构造 | 存档模型，完整记录棋盘/财宝/状态/成长历史 |

另有 `V1.Script.Model.Battle.Step` 枚举，直接暴露战斗阶段：

`StageReady → PlayerOperate → ChessSetup → MagicItemReady → TeamReady → TeamRunning → TeamCountdown → TeamAfter → BuffRunning → EnemyCheck → EnemyCountdown → EnemyReady → EnemyRunning → EnemyAfter → RoundFinish → WaveFinish → Result → Pause / None`

`BattleChessManager` 的 `Teammate*` / `Enemy*` 方法正好对应这些 Step，说明战斗循环是**显式状态机 + 每个阶段扫描所有棋子/财宝/Buff 的 CheckAction→RunAction**，而不是逐个脚本各自 Update 轮询。

### 2.4 架构推断

1. **不是严格 MVC，更接近“Manager + Model + Script 组件 + 事件总线”的 ECS-lite / 数据驱动架构**：
   - `V1.Script.Model.*` 下的 `*Model`/`*Base` 是纯数据 + 生命周期方法的 C# 对象（`AttackModel`、`WaveDataModel`、`ChessBase`、`MagicItemBase` 等）。
   - 全局 `BattleManager` 是总调度器与服务定位器；各 `Battle*Manager` 负责棋盘、波次、财宝、Buff、UI、玩家资源。
   - 每个具体卡牌/敌人/财宝/UI 行为是一个 `XxxScript : MonoBehaviour`（906 个），配合 `XxxInfo` 数据类；代码中可见 `GoldenCudgel` / `GoldenCudgelInfo` / `GoldenCudgelScript`、`Abacus` / `AbacusInfo` / `AbacusScript`、`TombGeneral` / `TombGeneralInfo` / `TombGeneralScript` 这种“三件套”命名（`*Script` 挂在 prefab/节点上，由 `OnTeammateAttrInit/OnTeammateInit/OnCheckAction/OnRunAction/OnTeammateRemove` 等回调驱动）。这意味着新增一张牌 = 新配置 + 新 Info 数据 + 新 Script 子类 + prefab，而不是纯表驱动解释器。
2. **事件/委托总线承担卡牌间耦合**：`BattleManager` 暴露大量 `On*` 事件（攻击前后、暴击/连击/群攻、Buff 添加、充能计数激活/归零、蓄力修正、地形变化、气被使用、棋子增减/被消除、敌人死亡、波次结束等），各 Script 订阅/触发；像 `木武童（相邻攻击后概率加攻）`、`镰刀客（计时归零时相邻伤害）`、`舞狮（相邻攻击时放流火/弦锋）`、`赤发鬼/鬼刀（煞/炎产生时成长）` 都是这一事件模型的典型用法。
3. **组件式混入替代深继承**：V6 随从 = `TeammateV6Base`（气/攻击/弹道特效）+ 可选 `TeammateV6CDBase`（计时：`OnCheckAction/OnRunAction/OnTeamRunning/OnTeamAfter`）+ 可选 `TeammateV6AttackBase`（攻击时触发）；V3 也有三件套。每个具体 `XxxScript` 再覆写自己的 `OnCheckAction/OnRunAction/OnTeammateInit/OnTeammateRemove/OnComponentShow`。因此同一预制体可自由组合“计时/攻击/被动/被消除”行为。
4. **版本隔离式迭代**：`V1.Script.*`、`V3.Script.Model.*`、`V4/V5/V6/V8.Script.Common` 并存；`Global` 类按版本保存路径/资源名（V3 的 `V3_Path_*`/`V3Time_*`，V6 的 `V6Time_evilPoison/stringSharp/flowFire/windSnake/MoKill/FallenStar`、`v6Path_*`、`v6Pre_*`、`v6path_ki`、`v6Path_GroundBuffShow`）。`GameManager` 同时加载 `V1/V3/V6` 本地化数据，`BattleManager` 同时保留 `V3TeammateSetup`、`V4BeforeInit`、`V5ComponentShow`、`V6GroundBuffReady` 等钩子——说明团队在一个客户端内保留了多代玩法与内容，靠数据/开关/入口选择版本，而不是删旧代码。
5. **存档/数据**：`UserData` 负责本地 JSON/配置/进程文件（`Newtonsoft.Json` 引入），`PlayingRecordModel` 保存完整对局快照（用于继续游戏/断线恢复），`GameProcessModel` 存关卡/难度/模式进度（`BossList`、`BloodMaxLv`、`SelectedRing`、`DLC1ModeOn` 等）。

### 2.5 `global-metadata.dat` 标识符字符串扫描补充

对版本 29 的 **identifier string heap（null 分隔，66,182 个 token）** 和 stringLiteralData 做扫描（不联网、纯脚本）：

- **消耗 / 气**：未发现游戏自定义的 `Consume*` 或 `Cost*` 方法（`ConsumeItem`、`ConsumedStack` 等来自 Steamworks/.NET 库）；V6 实际使用 **`get_Ki/set_Ki`、`SetKi`、`UseKi`、`OnKiSpend`、`NotifyUseKi`、`add_OnKiUsed/remove_OnKiUsed`**。这证实 V6 的 `[消耗N]` 是消耗 `气(Ki)`，`气` 同时是普攻增伤层数与技能资源（`风铃：狐仙消耗效果重复触发直到气不足` 也印证这一点）。
- **计时 / 冷却**：使用 `CD` 命名（`TeammateV3CDBase`、`TeammateV6CDBase`、`<cdZero>b__1_0`），没有自定义 `Cooldown/Timer` 字段；计时由 `TeammateV6CDBase.OnCheckAction/OnRunAction/OnTeamRunning/OnTeamAfter` 与 `BattleManager.OnChessCountdownZero/OnTeammateForceCast/TeammateCountdownZero/TeammateForceCast` 驱动；`稻农/水车/刀山/镰刀客` 等则通过 `OnChessCountdownZero` 或直接调用 CD 逻辑联动。
- **商店 / 刷新 / 消除**：`BattleManager.get_RefreshTimes/get_DeleteTimes/AddRefreshTimes/AddDeleteTimes/RemoveRefreshTimes/RemoveDeleteTimes`、`BattleUIManager.ShowRefreshStar/ShowDeleteStar/ShowRefreshTimes/ShowDeleteTimes`、`RefreshTipScript`、`RefreshDropRate/DeleteDropRate`；招募侧有 `GetTeammateSelection`、`GetTeammateSelectionByQuality`、`SelectionModifyModel(TotalSelectionNum, CurrentRefreshTime, CanSkipSelect, RareRateModify...)`、`TeammateDataModel(Normal/Rare/Epic/Legendary/LevelChess)`、`TeammateLevelModel`、`SelectionDataModel`。**没有真正意义的金币/购买（Buy）方法**——本作的“商店/招募”是**选牌 + 刷新术 + 消除术**驱动的肉鸽选牌，而非金币商店。
- **波次 / 回合 / 结算**：`BattleWaveManager.NextWave/GetWaveData/GetWaveQulity/CheckEnemyAllDead/CheckWin/IsWinWaveEariler`、`BattleManager.OnWaveFinish/roundFinish/finishWaveWin/finishSelectChess/finishMagicItemSelect/SaveGame/SaveWin/SaveLose/SaveCombo/GetRewardNum/checkResultAchievement`、`BattleUIManager.ShowWaveWinDialog/AddBattleRecord`、`WaveWinDialogScript`、`WinResultScript`、`BattleRecordScript/BattleRecordTargetScript`；`Step` 枚举和 `RoundFinish/WaveFinish/Result` 对应战内结算。
- **伤害/攻击事件**：`AttackModel(IsCirt/CirtRate/CirtDamageRate/IsAoe/AoeMax/IsCombo/ComboTimes/AttackSource/TeammateSource/MagicItemSource)`、`ModifyAttackModel`、`AttackResultModel`、`BattleManager.ModifyAttackModel/AttackTarget/AttackTeammate`、`OnModifyAttack/OnCirtAttack/OnComboAttack/OnAoeAttack/OnBeforeSingleAttack/OnAfterSingleAttack/OnAfterPhysicalAttack`；说明伤害结算是“先构造 AttackModel → 过修正（暴击/连击/群攻/道具/状态）→ 再结算并可被前后事件截获”。
- **地形/地面 Buff**：`GroundBuffBase`、`BattleManager.GroundBuffs/GroundBoard/AddGroundBuff/RemoveGroundBuff/HasGroundBuff/GetEmptyGroundList/loadGroundBuff/OnGroundBuffChange/V6GroundBuffReady/V6LoadGroundBuff/groundBuffFinish`，以及 `V6.Script.Common.Global.v6Path_GroundBuffShow/v6Pre_GroundBuffShow`，证明 V6 的 **山/海是棋盘格上的 GroundBuff 对象**，由独立地面层管理，而非简单贴图。
- **存档/进程**：metadata 的字符串字面量区拼接出 `main1.mm/main2.mm/main3.mm`、`Processes`、`Local/V1`、`Local/V3`、`Local/V6`、`ChessText_*.txt` 等路径片段；`UserData` 字段有 `ProcessFile/RecordFile/ConfigFile` 与 `GetProcess/SaveProcess`。

---

## 3. 数据与本地化

### 3.1 V1 / V3 / V6 文本表统计

所有表均为 `id|||文本` 的 UTF-8 文本（带 BOM），`id + 10000` 为对应名称的效果文本（例如 `1|||石童子` 与 `10001|||[计时5]...`；四位数基址也同理，如 `1023` 与 `11023`、`3070` 与 `13070`）。`KeywordText` / `KeywordText_Info` 为“关键词名 / 关键词解释”，V1/V3/V6 的 ID 段有继承关系。

| 版本 | 表 | 条目数 | 有名称 | 有效果 | 说明 |
|---|---|---:|---:|---:|---|
| V1 | `ChessText` | 124 | 124 | 124 | 随从 |
| V1 | `EnemyText` | 54 | 54 | 54 | 冒险者/敌人 |
| V1 | `ItemText` | 148 | 148 | 148 | 财宝/遗物 |
| V1 | `KeywordText` | 33 | 33 | 0 | 关键词名（含 0=计时、1/2=替换、刷新术/消除术、近战/远程、四系等） |
| V1 | `KeywordText_Info` | 27 | 27 | 0 | 关键词解释 |
| V1 | `RingText` | 12 | 12 | 12 | 魔戒（均衡/预言/羽戒/幻影/透镜/轮回/转化/智慧/亲信/生长/紫金/独眼） |
| V1 | `ProcessText` | 7 | 7 | 0 | 流程/引导文本（Boss 名、难度等） |
| V1 | `UIText` | 99 | 99 | 0 | UI 文本 |
| V3 | `V3ChessText` | 131 | 131 | 131 | 随从 |
| V3 | `V3ItemText` | 93 | 93 | 93 | 财宝 |
| V3 | `V3keywordText` | 17 | 17 | 0 | 关键词名（灵感/蓄力/子弹/能量/闪电/惊骇/腐败/射线/恶咒/爆炸/电弧/强化/核地雷/失控重机枪/危险扳手/打火机/自动轻机枪） |
| V3 | `V3keywordText_Info` | 17 | 17 | 0 | 关键词解释 |
| V3 | `V3NumberKeywordText` | 4 | 4 | 0 | 数字关键词：闪电充能/灵感充能/能量充能/消耗 |
| V3 | `V3NumberKeywordText_Info` | 4 | 4 | 0 | 其中 `消耗`=“消耗持有的{0}个气，并触发特定效果”（气/消耗机制在 V3 已出现） |
| V3 | `V3StatusText` | 2 | 2 | 0 | 污染、灼烧 |
| V3 | `V3StatusText_Info` | 2 | 2 | 0 | 污染（受伤+1，首次4层受当前生命50%）、灼烧（回合开始每层最大生命2%） |
| V6 | `V6ChessText` | 112 | 112 | 112 | 随从 |
| V6 | `V6EnemyText` | 3 | 3 | 3 | 仅 3 条：冰霜守卫、机枪巫师、净化者（对应 `V6EnemyText` 枚举中的 3 个固定敌人词条） |
| V6 | `V6ItemText` | 85 | 85 | 85 | 财宝 |
| V6 | `V6keywordText` | 14 | 14 | 0 | 关键词名 |
| V6 | `V6keywordText_Info` | 14 | 14 | 0 | 关键词解释 |

V6 没有 `ProcessText/UIText/RingText` 的独立本地化文件；UI 文本可能硬编码或迁入代码/其他资源（metadata 可见 `V6keywordText` 等枚举/本地化类，但目录内无对应 Ring/UI 表）。V6 `V6EnemyText` 只有 3 条且只有 2 个 `V6Enemy_*` 精灵，说明 V6 敌人内容大概率与随从/通用冒险者复用，未像 V1 那样单独铺 54 个敌人文本。

### 3.2 V1 → V3 → V6 差异对比

按名称集合做集合运算（`ChessText` / `ItemText` 各自比较）：

| 对比 | Chess 名称集合 | Item 名称集合 |
|---|---|---|
| V1 | 124 | 148 |
| V3 | 131（与 V1 交集 **0**） | 93（与 V1 交集 **0**） |
| V6 | 112（与 V3 交集 **0**） | 85（与 V3 交集 **0**） |
| V1→V3 | 新增 131 / 删除 124 | 新增 93 / 删除 148 |
| V3→V6 | 新增 112 / 删除 131 | 新增 85 / 删除 93 |
| V1→V6 | 新增 112 / 删除 124 | 新增 85 / 删除 148 |

**0 交集 + ID 全部从 1 重新占位**（同一 ID 在不同版本是不同东西）：

| ID | V1 | V3 | V6 |
|---:|---|---|---|
| Chess 1 | 白骨猎犬 | 抱脸虫 | 石童子 |
| Chess 2 | 白骨剑士 | 咬人书 | 巡山小妖 |
| Chess 3 | 白骨射手 | 恶魔斥候 | 海童子 |
| Chess 4 | 僵尸 | 恶魔战士 | 螳螂妖 |
| Chess 5 | 肿胀僵尸 | 吓人小鬼 | 虾兵 |
| Chess 10 | 火小鬼 | 树苗 | 黄金稻 |
| Item 1 | 水晶球 | 破片手雷 | 人参果 |
| Item 2 | 火球术纲要 | 催化剂 | 世家腰佩 |
| Item 3 | 暗影弹纲要 | 古老书籍 | 燕子镖 |
| Item 4 | 幽灵船 | 疾风电锯 | 番天印 |
| Item 5 | 瓶装血液 | 闪电机枪 | 玉如意 |

代表性强弱/新增示例（每段取前 10 个，均为脚本集合差集原样输出）：

- **Chess V1→V3 新增**：夺心魔、正电体、差分机、机枪机器人、瘟疫魔、全知之妖、食人花、白骨乌鸦、机枪狂人、稻草人
- **Chess V1→V3 删除（V1 独有）**：白骨猎犬、幻影飞镖、水鬼、怨灵、血仆、鱼人队长、星之眷族、幽灵船长、妖鸟、暗影魔王
- **Chess V3→V6 新增**：蟹将、烤乳猪、阴魂、百兽幡、稻农、煞元精、刑天、镜中鬼、楠木王、碎日弓
- **Chess V3→V6 删除（V3 独有）**：夺心魔、正电体、差分机、机枪机器人、瘟疫魔、全知之妖、食人花、白骨乌鸦、机枪狂人、稻草人
- **Item V1→V3 新增**：圣诞之星、狙击镜、自动轻机枪、臭袜子、星星法杖、饺子、恐怖炸弹、骨刀、伽马射线、鲜血长钉
- **Item V1→V3 删除（V1 独有）**：古老尖牙、恶魔拌饭、铜钟、禁忌治疗、号令旗帜、雷神之锤、墙中魔王、拉莱耶教典、淘汰之刃、赶山鞭
- **Item V3→V6 新增**：鲤鱼尊、方天画戟、放射蛛丝、木炭、破碗、大锤、双鱼玉佩、赌徒的中指、骨骰、雪山
- **Item V3→V6 删除（V3 独有）**：圣诞之星、狙击镜、自动轻机枪、臭袜子、星星法杖、饺子、恐怖炸弹、骨刀、伽马射线、鲜血长钉

**版本演进方向判断：**

| 维度 | V1 | V3 | V6 |
|---|---|---|---|
| 世界观/命名 | 白骨、僵尸、幽灵船、眼魔、血仆、克苏鲁（拉莱耶/星之眷族/深潜者）、恶魔 | 抱脸虫、瘟疫、机器人/机枪怪人/电锯怪人/炸弹怪人、晶体矿、核地雷、失控重机枪 | 中国神话/志怪：山海经/西游记/封神/古墓/财宝（石童子、巡山小妖、虾兵蟹将、金乌、烛龙式“帝江”、愚公、精卫、大圣、刑天、孟婆、黑白无常等） |
| 系统复杂度载体 | 33 个关键词 + 魔戒 12 + 专属敌人 54 + UI/Process 全表 | 17 关键词 + 4 数字关键词 + 2 状态，引入充能计数、蓄力、消耗气、强化变身 | 收敛为 **14 个关键词**，但新增/强化 **GroundBuff 地形（山/海）**、`气` 双职责（增伤+技能货币）、`煞/洪/元/炎` 四种全局计数、5 种飞弹 |
| 弹道/伤害类型 | 火球、暗影弹、血色箭、死亡波、波刃、雷暴、毒雾等 20+ 攻击类型，偏向“固定招式名” | 子弹、射线、爆炸、电弧、恶咒、核弹、机枪等，偏向“武器/科技” | 统一为 5 种带空间形状的飞弹：妖毒（1 点单体）、流火（目标+相邻 1 点）、弦锋（波次值单体）、墨杀（目标+同行同列 7 点）、落星（目标+上方 9 点） |
| 资源/节奏 | 刷新术/消除术 + 金币式选牌 + 魔戒；`[计时N]` 为主 | `[计时N]` + `[蓄力]` + 充能计数（每生效 X 次触发）+ `[消耗气]` | `[计时N]` + `[消耗N 气]` + `[潜藏]` 三模板，配合财宝点击/条件触发；保留刷新术/消除术 |
| 卡池规模 | 随从 124 / 财宝 148 | 随从 131 / 财宝 93 | 随从 112 / 财宝 85 |
| 结论 | 多关键词、多专属资源、内容最“杂”的初代完整版 | 机制实验（充能、状态、武器联动），财宝大幅精简但随从最多 | 设计收敛与体系化：关键词少、层数联动强、地形+双资源+位置弹道形成清晰 BD 轴，内容量略收缩以换取组合深度 |

### 3.3 `Processes\main*.mm` 是什么

`Processes/` 下只有 3 个数据文件 + `steam_autocloud.vdf`（记录 accountid）。`main1.mm / main2.mm / main3.mm` 内容均为单行 **Base64 文本**（末尾带 `=`/`==` 补位），脚本探测结果：

| 文件 | 首次读取（Base64 字符数 / 解码字节 / 熵） | 后续复查（分析期间被外部更新） | 解码头 16 字节（hex） | 16 字节对齐 | 标准压缩测试 |
|---|---|---|---|---|---|
| `main1.mm` | 2092 字符 → 1568 B，熵 7.8882 | **5888 字符 → 4416 B，熵 7.9464**（mtime 11:59:50；头 16 字节仍为 `0232d40089e7a913e892eaa355d17ec8`） | `0232d40089e7a913e892eaa355d17ec8` | 1568%16=0；4416%16=0 | zlib/gzip/bz2/lzma/raw-deflate 全部失败 |
| `main2.mm` | 172 字符 → 128 B，熵 6.4726 | 同左（mtime 11:32:42） | `abbc82a3d9f59852c897b2bac5c16745` | 128%16=0 | 全部失败 |
| `main3.mm` | 1048 字符 → 784 B，熵 7.7261 | 同左（mtime 11:45:38） | `4b387e12684e99abc10e29cd03c79b79` | 784%16=0 | 全部失败 |

判断：

1. **不是明文 JSON、不是 gzip/zlib/bz2/lzma 压缩、不是 PNG/图片/zip 等标准格式**；Base64 解码后是满字节高频分布的高熵密文（7.7–7.95 bits/byte），长度均为 16 字节整数倍。
2. 元数据中 `UserData` 有字段 `ProcessFile` 和 `GetProcess/SaveProcess`，`PlayingRecordModel`/`GameProcessModel` 是进度模型；stringLiteralData 中可定位到 `Processes` 与 `main1.mm/main2.mm/main3.mm` 文件名字面量。**结论：`main*.mm` 是 `Processes` 目录下的加密游戏进度/进程存档文件（3 个槽位或 3 个逻辑存档）**，加密方式高度疑似 **AES/Rijndael-128 块加密（CBC/ECB 等 16 字节分组模式）**：元数据标识符表里存在 `RijndaelEncrypt/RijndaelDecrypt/EncryptData/DecryptData/FinalEncrypt/FinalDecrypt` 等名称（注：部分可能来自 Mono.Security/Unity 依赖，但结合 16 字节分组特征与 `UserData.SaveProcess` 仍足以判断为块加密存档）。
3. 分析期间 `main1.mm` 从 2092 字符增长到 5888 字符且头部前缀不变，说明**游戏进程或 Steam 云同步仍在写入该存档**（我们只读，未改动）。本次未从 `GameAssembly.dll` 提取密钥/IV，也未尝试破解，因此**不编造明文内容**；按任务要求记录为“无法用纯脚本直接解码，判定为加密存档”。建议后续如需解密，从 `GameAssembly.dll` 的 `UserData.GetProcess/SaveProcess` / `Rijndael*` 调用点定位密钥与 IV（需运行时/反编译，不在本次范围）。

### 3.4 本地化文件的 `.meta` 含义

`Local/V1.meta`、`V3.meta`、`V6.meta`（172 B）：

```
fileFormatVersion: 2
guid: 6afca156eab32374ca921258a023fe03
folderAsset: yes
DefaultImporter:
  externalObjects: {}
  userData:
  assetBundleName:
  assetBundleVariant:
```

`*.txt.meta`（158 B）：

```
fileFormatVersion: 2
guid: ad458e6dc81cf2842b2acef83bc10006
TextScriptImporter:
  externalObjects: {}
  userData:
  assetBundleName:
  assetBundleVariant:
```

这是 Unity 的 **TextAsset 导入元数据**：`guid` 是 Unity 工程内资源唯一 ID，`TextScriptImporter` 表示这些 `.txt` 最初在 Unity 工程内作为 TextAsset 被导入。游戏运行时未必通过 Unity `Resources.Load` 读取它们（更可能按 `Local/V*/...` 路径直接读文件或由 `LocalV6Chess` 等加载），但 `.meta` 残留在发布目录中，说明本地化表曾位于 Unity 工程 `Assets` 下并被直接拷出/保留。对解析无用，可忽略。

---

## 4. BD 设计（V6 核心）

### 4.1 V6 关键词总表与提及统计

| ID | 关键词 | 类型 | 文本定义（`V6keywordText_Info`） | 随从提及（含引用） | 财宝提及 |
|---:|---|---|---|---:|---:|
| 101 | **气** | 成长状态/资源 | 每有 1 层，令该随从普通攻击的伤害 +1 | 5（元灵、黄金稻、飞剑、蜘蛛妖、神射） | 6（剑锋、武功秘籍、小洞天、画纸、风铃、天地灵气） |
| 109 | **山** | 地形（GroundBuff） | 回合开始时，此处随从获得 1 层气 | 7（石童子、巡山小妖、白象精、石狮、火山灵、诗仙、愚公） | 2（补天石、钟乳石） |
| 110 | **海** | 地形（GroundBuff） | 回合开始时，此处随从有 35% 的概率攻击力永久 +1 | 7（海童子、龟长老、精卫、诗仙、海龙王、黑鱼精、石距） | 4（定海神针、宝船、补天石、水灵珠） |
| 301 | **煞** | 全局计数/延迟伤害 | 对随机 3 个冒险者造成 X 点伤害；波次结束时清零 | 8（煞元精、万魂幡、染煞熊、判官、影龙、赤发鬼、黑咒像、鬼刀） | 4（魔剑、锁妖塔、沉船宝箱、白绫） |
| 302 | **洪** | 全局计数/延迟伤害 | 对所有冒险者造成等同于波次值的伤害 | 4（青蛇妖、楠木王、人鱼、石距） | 4（阴沉木、雪山、堤坝、千里江山图） |
| 303 | **元** | 全局触发/双刃 | 令所有随从获得 1 层气，所有冒险者恢复最大生命值的 5% | 3（金乌、青铜神树、灵鹿） | 2（小洞天、神农鼎） |
| 304 | **炎** | 全局增伤计数 | 流火和弦锋造成的伤害 +X；波次结束时清零 | 4（金乌、赤发鬼、祸斗、火炉妖） | 4（烈火毒、火海、木炭、焚琴） |
| 402 | **妖毒** | 飞弹 | 造成 1 点伤害的飞弹 | 5（螳螂妖、狐仙、蜘蛛妖、毒烟龟、尖啸鬼） | 6（燕子镖、烈火毒、狐尾、毒爪、断肠草、鹤顶红） |
| 205 | **弦锋** | 飞弹 | 伤害等同于波次值的飞弹 | 7（古墓乐师、琴妖、白蛇妖、帝江、舞狮、回音壁、风元精） | 4（木琴、高山流水、焚琴、千里江山图） |
| 206 | **流火** | 飞弹 | 对目标和相邻冒险者造成 1 点伤害的飞弹 | 6（狐仙、飞星、火信幡、火山灵、舞狮、火炉妖） | 3（鞭炮、狐尾、火海） |
| 207 | **墨杀** | 飞弹 | 对目标及在其同行或同列的冒险者造成 7 点伤害 | 4（墨客、白蛇妖、诗仙、墨灵） | 3（画纸、煮鹤、千里江山图） |
| 208 | **落星** | 飞弹 | 对目标和其上方的冒险者造成 9 点伤害 | 3（飞星、古墓祭司、精卫） | 3（天文图、扫把星、拂尘） |
| 103 | **冲锋** | 站位定位 | 该随从会优先上场 | 5（虾兵、蟹将、朱厌、刑天、大圣） | 0 |
| 104 | **潜藏** | 站位定位 | 该随从会优先不上场 | 7（夜行者、古墓军、古墓乐师、百兽幡、古墓祭司、古墓将、孟极） | 1（藏宝图） |

补充：
- 文本中还有未列入 keywordText 的通用战斗词：**重击**（额外伤害：兵俑、猴王、大圣、鬼刀、孟极；财宝大锤 +100%、金珊瑚/金齿轮使恶魔/构造攻击获得重击）、**群攻**（蟹将、猴王、大圣、熊精；内丹/虎符/散射箭/骨头汤可赋予）、**连击**（虾兵、夜行者、蟹将、鬼刀、咸鱼、孟极；燕子镖联动）、**远程/近战**（古墓将/剑尊/剑锋；开山斧/断肠草；远程/近战由 `AttackModel.IsMelee` 判定）、**无法攻击**（试剑石）、**消除/刷新术/消除术**（跨版本资源，V1 KeywordInfo 定义：刷新术=消耗后刷新招募选项；消除术=消耗后消除一个场上随从）。
- V6 文本使用 `当前加成:{0}`、`当前:{0}`、`当前已获得:{0}`、`{1}` 等占位符，属于运行时动态数值插值（`V6ItemText` 中存在 `{0}/{1}` 占位，说明文本渲染层支持模板变量）。
- **潜藏歧义提示**：关键词字面是“优先不上场”，但古墓将/藏宝图又按“场上的潜藏随从 / 潜藏随从攻击”计数；推测实际实现可能是“优先待在后场/边缘但仍可被部署或计入潜藏标签”，需实机确认。报告中按文本字面记录。

### 4.2 全部流派/体系拆解（核心随从、核心财宝、触发链路、配合关系）

#### A. 地形体系：山 / 海（V6 新增 GroundBuff）

- **规则**：山 = 回合开始时，此处随从获得 1 层气；海 = 回合开始时，此处随从 35% 概率攻击力永久 +1（定海神针提升到 75%）。地形占据棋盘格（`GroundBuffBase.BattlePos`），可生成、移除、被覆盖；回合开始触发，属于“位置增益 + 占地规则”。
- **山系核心**：
  - 造山：**石童子**（计时5 在自身位置生成山）、**石狮**（计时5 自身和所有相邻位置变山，消除自己，AOE 造山）、财宝 **补天石**（计时3 随机空位形成海或山，优先数量多者）、**钟乳石**（计时2 随机无山位置生成山）。
  - 吃山：**巡山小妖**（自身或相邻有山，造成的伤害 +3，不耗山，稳定前期输出）、**白象精**（计时4，每有 1 个山永久 +1 攻，长期成长）、**火山灵**（计时3，对所有位于山的冒险者释放流火，把地形变成 AOE 发射源）、**愚公**（计时4，对 1 个位于山的冒险者造成 9999 伤害并移除该格山，点杀核心）、**诗仙**（计时2，对所有位于山或海的冒险者释放墨杀，山地/海地通吃）。
  - 联动：春秋蝉（任意地形变换时对目标及相邻造成其当前生命 25% 伤害）；石狮造山触发火山灵/愚公落点，愚公/精卫又会移除地形再被春秋蝉/黑鱼精/补天石重新铺。
- **海系核心**：
  - 造海：**海童子**（计时5 自身位置生成海）、**黑鱼精**（计时4 随机无地形位置生成海）、补天石、水灵珠（计时2 随机无海位置生成海）。
  - 吃海：**龟长老**（计时2，所有位于海的随从攻击永久 +1，群体成长）、**海龙王**（所有位于海的冒险者受到攻击伤害 +4，对“站在海上的敌人”易伤；香火按其每 10 点攻击力再 +1）、**精卫**（计时1，对所有位于海的冒险者释放落星并移除自身所在位置的海，单格拆海→可再铺）、**石距**（消耗3，每 3 个位于海的冒险者产生 2 层洪，海→洪转换）、**诗仙**（山海通用墨杀）、**定海神针**（海触发概率 35%→75%，可点击消除把猴王变大圣）、**宝船**（史诗随从被消除时，海上的随从获得其 40% 攻击）。
- **配合关系**：山→气（山本身给气）→气体系；海→攻击力永久成长→物理/连击/重击；山+海→诗仙；海→洪（石距）；地形变化→春秋蝉；地形生成/移除本身是“铺场—吃地—再铺”的资源循环；补天石按数量多者优先，可主动控制山/海纯度。

#### B. 气 / 元体系（成长 + 技能货币 + 全局补给）

- **气的作用**：每层使该随从普攻伤害 +1（关键词只读），同时是 `[消耗N]` 的支付资源（`TeammateV6Base.UseKi/OnKiSpend`；风铃文本明确“直到其气不足”）。因此气=**线性增伤 + 技能费用**双职责，天然形成“攒气 vs 花气”的节奏决策。
- **气系供给**：**元灵**（计时1，相邻气 ≤1 的随从 +1 气并消除自身，低层补气且是“消除”耗材）、**黄金稻**（计时4，随机 3 个随从 +1 气）、**石童子/石狮/山**（回合开始在山格 +1 气）、**武功秘籍**（计时1，木武童相邻随从 +1 气）、**天地灵气**（回合开始，气 ≤1 的随从 +1 气）、**小洞天**（元和元灵额外 +1 气）、**金乌/青铜神树/灵鹿**（元→全队气）。
- **气系出口**：**飞剑**（气 ≥3 时攻击额外造成 1 次伤害，多段普攻）、**蜘蛛妖**（计时2，每持有 1 层气释放 1 次妖毒，气→飞弹数量转化）、**神射**（计时2，清除相邻随从的气，对随机冒险者造成“攻击力 × 消除气数”伤害，主动回收队友气并爆发）、**剑锋**（财宝，飞剑攻击变远程，且每次攻击后把持有的气转化为等值攻击力，气→永久攻击）、**拳法家**（消耗2，攻击力永久 +1，最朴素的耗气成长；世家腰佩按每 2 个财宝让拳法家额外 1 次伤害）、**风铃**（狐仙消耗效果重复触发直到气不足，把气转成连续妖毒+流火）、**画纸**（墨杀范围内 50% 获得 1 气，墨杀→气）。
- **元**：全局效果“所有随从 +1 气，所有冒险者回复最大生命 5%”——既是全队补气引擎，也给敌人回血（风险/节奏控制）。
  - 产元：**金乌**（计时2 产生 2 炎 + 1 元，炎/元双修核心）、**青铜神树**（计时2 产生 2 元）、**灵鹿**（获得时产生 2 元，配合招募/复制）、**神农鼎**（波次结束时获得 1 元，且元额外生效 1 次）、小洞天（元/元灵额外 +1 气）。
- **配合链路**：山/元灵/黄金稻 → 气 → 飞剑多段/蜘蛛妖妖毒/拳法家永久攻/剑锋转攻；神射把队友多余的气回收为单点爆发；金乌把炎与元串起来（元补气给全队，炎强化流火/弦锋）。

#### C. 煞体系（延迟爆发 + 消除/死亡计数）

- **规则**：煞层数累计，效果为“对随机 3 个冒险者造成 X 点伤害；波次结束时清零”，X 与层数相关；存在上限（魔剑文本“超出上限的部分”）；“煞生效”是结算事件。
- **产煞**：**煞元精**（计时2 产生 4 层）、**染煞熊**（计时2 产生 5 层）、**万魂幡**（相邻冒险者死亡或随从被消除时产生 3 层，阵型/献祭引擎）、**判官**（场上随从被消除时产生 6 层，与献祭/消除流强绑定）、**锁妖塔**（财宝，计时2，每有 1 个未上场随从产生 1 层，板凳深度→煞）、**沉船宝箱**（累计产生 20 层后获得黑咒像并消除该财宝）。
- **吃煞/放大**：**影龙**（煞生效时总伤害 +100%）、**黑咒像**（煞额外生效 1 次；沉船宝箱产出）、**鬼刀**（煞生效时攻击力永久 +3；连击；重击）、**赤发鬼**（每当煞或炎产生时，该随从攻击永久 +1，煞/炎双修成长）、**白绫**（财宝，煞命中冒险者时额外 1 次伤害）、**魔剑**（财宝，煞产生时超出上限部分转给场上攻击力最高的随从，变废为宝）、**幽冥花**（财宝，每 2 波影龙伤害提升效果 +25%，与影龙长期成长）。
- **配合**：判官/万魂幡配合消除流（元灵、仙桃、飞星、石狮、青玉龙、试剑石、神笔、替身鬼、机关兽、青狮精）快速堆煞；影龙+黑咒像+白绫+鬼刀形成“煞生效次数/倍率/单次伤害”三乘区；魔剑把超上限的煞转成攻击力喂养核心 C；赤发鬼同时吃煞/炎，是煞炎混搭的桥。

#### D. 洪体系（波次值 AOE + 层数成长）

- **规则**：洪 = 对所有冒险者造成等同于波次值的伤害；按层数触发（层数×波次值 AOE）。
- **产洪**：**青蛇妖**（计时1 产生 1 层洪）、**人鱼**（计时2 产生 1 层洪）、**石距**（消耗3，每有 3 个位于海的冒险者产生 2 层洪，海→洪）、**堤坝**（财宝，计时2 产生 1 层洪）。
- **放大**：**楠木王**（洪的层数每有 20，其造成的伤害 +100%，层数→伤害倍率）、**阴沉木**（洪额外造成 1 次伤害）、**雪山**（每产生 4 层洪，洪伤害 +1%，永久成长）、**千里江山图**（洪、弦锋、墨杀各额外 1 次伤害，多体系共享财宝）。
- **配合**：海系铺场（龟长老/海龙王/海童子/黑鱼精/水灵珠）→ 石距把海单位数转化为洪；洪是纯 AOE，适合清场，与波次推进自然成长（波次值随波次升高）；青蛇妖+灵蛇（计时18 变白蛇妖或青蛇妖）提供变身后的洪/墨杀/弦锋支线。

#### E. 炎 + 流火 / 弦锋体系（火系爆发 + 飞弹增幅）

- **规则**：炎 = 流火和弦锋造成的伤害 +X，波次结束清零；焚琴使炎为弦锋的伤害增益翻倍；烈火毒使炎也为妖毒提供等同层数的伤害加成（炎从双弹增幅扩到三弹）。
- **产炎**：**金乌**（计时2 产生 2 炎+1 元）、**火炉妖**（计时1 释放 1 次流火，35% 概率产生 1 层炎）、**祸斗**（消耗2 产生 5 层炎，爆发式叠炎）、**木炭**（财宝，计时1 产生 1 层炎）、**火海**（财宝，计时2 释放等于冒险者数量的流火，随后产生 1 层炎）、**赤发鬼**（煞或炎产生时永久 +1 攻，双修桥）。
- **流火出口**：**狐仙**（消耗1 释放 1 流火+1 妖毒；狐尾额外 3 次妖毒+流火；风铃重复触发直到气不足；怪谈小说直接给墨客+狐仙+3 消除术）、**飞星**（计时1 释放 1 落星+2 流火后消除，落星/流火双发）、**火信幡**（流火额外造成 1 次伤害；锦缎使其效果翻倍）、**火山灵**（山上的敌人吃流火）、**舞狮**（相邻随从攻击时释放 1 次流火或弦锋，攻击事件→飞弹）、**鞭炮**（财宝，计时1 流火，60% 概率再次触发）、**火海**（按冒险者数量释放流火）。
- **弦锋出口**：**古墓乐师**（计时5 弦锋；潜藏）、**琴妖**（计时3 2 次弦锋）、**帝江**（计时2 3 次弦锋）、**风元精**（弦锋额外 1 次伤害）、**回音壁**（弦锋伤害 +100%）、**白蛇妖**（墨杀 +3；弦锋 +7，双弹 bridging）、**木琴**（财宝，计时1 弦锋，每个古墓乐师/琴妖额外触发 1 次）、**高山流水**（弦锋额外 1 次）、**焚琴**（炎→弦锋增益翻倍）、**千里江山图**（弦锋额外 1 次）。
- **配合**：金乌/祸斗/木炭叠炎 → 狐仙/飞星/舞狮/古墓乐师等高频释放流火/弦锋，每发都吃炎层数；回音壁/火信幡/高山流水/鞭炮提供“额外伤害次数”，与炎层数作乘法；舞狮把任何相邻攻击变成流火/弦锋，能外挂到连击/群攻/高攻速阵容。

#### F. 妖毒体系（低费飞弹 + 释放次数收益）

- **规则**：妖毒 = 造成 1 点伤害的飞弹；单发低，但可被数量、增伤、释放事件放大。
- **释放/联动**：**螳螂妖**（计时1 妖毒，最廉价触发器）、**狐仙**（消耗1 流火+妖毒）、**蜘蛛妖**（计时2 每层气 1 次妖毒，气→妖毒）、**毒烟龟**（当有妖毒被释放时，对所有相邻冒险者造成 1 点伤害，按“妖毒释放”而非命中触发，与多释放次数联动）、**尖啸鬼**（计时2 对所有冒险者 1 点伤害，本波次每有 1 个妖毒被释放，此伤害 +1，记录释放次数）。
- **财宝增幅**：**燕子镖**（随从连击时对目标释放 2 次妖毒）、**烈火毒**（炎也为妖毒提供等同层数伤害加成）、**狐尾**（狐仙消耗额外 3 妖毒+3 流火）、**鹤顶红**（妖毒额外造成 3 次伤害）、**断肠草**（近战攻击伤害 -6，但妖毒额外造成 3 次伤害，典型代价换上限）、**毒爪**（恶魔系随从攻击时对目标释放 1 次妖毒）。
- **配合**：蜘蛛妖/黄金稻/山/元灵提供气 → 蜘蛛妖大量释放妖毒 → 毒烟龟（每次释放触发 AOE）+ 尖啸鬼（记录整波释放次数）+ 鹤顶红/烈火毒增伤；燕子镖把连击队（虾兵/蟹将/咸鱼/夜行者/鬼刀/孟极）转成妖毒发射器。

#### G. 墨杀体系（同行同列阵型 + 7 点高伤）

- **规则**：墨杀 = 对目标及在其同行或同列的冒险者造成 7 点伤害（十字/行列形状，取决于棋盘行列定义）。
- **核心**：**墨客**（计时2 释放 1 次墨杀；伞使有白蛇妖时墨客计时效果转为对所有冒险者释放）、**墨灵**（计时2，若同列或同行有其他墨灵则释放 1 次墨杀，需要阵型复制/相邻同列，双墨灵起效）、**诗仙**（计时2 对所有位于山或海的冒险者释放墨杀，地形→墨杀）、**白蛇妖**（墨杀 +3，弦锋 +7；灵蛇计时18 变白蛇妖或青蛇妖）。
- **财宝**：**画纸**（墨杀命中时，影响范围内的随从 50% 获得 1 层气，墨杀→气）、**伞**（白蛇妖解锁墨客全场墨杀）、**煮鹤**（每消除 3 个自然系随从，墨杀伤害 +1 永久成长）、**围杀**（回合开始，若任意冒险者相邻的墨灵数量 ≥4，则对该冒险者造成等于其最大生命值的伤害，墨灵阵型终结技）、**千里江山图**（墨杀额外 1 次伤害）。
- **配合**：墨客+墨灵+白蛇妖堆墨杀次数与单发伤害（+3/+7），伞清场，画纸产气反哺气体系；诗仙把山海地形转墨杀；围杀需要至少 4 个墨灵贴紧同一冒险者（本作棋盘小，堆墨灵可行），是高风险高回报的阵型 OTK。

#### H. 落星体系（上方范围 + 9 点高伤 + 概率/永久成长）

- **规则**：落星 = 对目标和其上方的冒险者造成 9 点伤害（对敌方后排/上方列有压制力）。
- **核心**：**飞星**（计时1 释放 1 落星+2 流火后消除自身，同时是落星/流火/消除三料组件，可被观星者大量生成、被三体按触发次数计数）、**古墓祭司**（计时3 落星；潜藏）、**精卫**（计时1 对所有位于海的冒险者释放落星并移除自身所在海，海/落星 cross）、**观星者**（消耗2 获得 1~7 个飞星，气→飞星→落星/流火）、**三体**（每有 3 个飞星计时效果触发，对随机冒险者造成其当前生命 60% 的伤害，飞星→百分比斩杀）。
- **财宝**：**天文图**（落星还会对目标相邻冒险者造成 1 次伤害，扩大范围）、**扫把星**（落星 1% 概率直接击杀主目标，赌狗上限）、**拂尘**（获得后每释放 30 个落星，落星伤害永久 +1，当前加成 `{0}`）、**千里江山图**（不涉及落星，属洪/弦锋/墨杀）。
- **配合**：观星者消耗气爆飞星 → 飞星释放落星+流火 → 三体按飞星计时触发次数打百分比 → 拂尘永久成长；古墓祭司/精卫提供稳定落星源；飞星同时吃炎（流火）与落星增幅，是炎/落星双修接口。

#### I. 潜藏 / 古墓体系

- **带潜藏标签的随从**：古墓军（仅潜藏，纯标签/身材载体）、古墓乐师（计时5 弦锋；潜藏）、古墓祭司（计时3 落星；潜藏）、夜行者（连击；潜藏）、百兽幡（自然系伤害 +1；潜藏，光环在后台生效）、孟极（潜藏；重击；连击，标签合一）。
- **钥匙牌**：**古墓将**（计时1，场上每有 1 个潜藏随从，便进行 1 次远程攻击，潜藏数量→攻击次数）、**藏宝图**（财宝，潜藏随从攻击后将其消除，累计消除 4 次后获得古墓将并消除该财宝，把潜藏单位转化为古墓将）、**草丛**（百兽幡未上场时也能提供增益，放宽潜藏光环条件）。
- **玩法推断**：潜藏单位通常不占输出位/优先不上场，但具备后台光环（百兽幡）或可被藏宝图消耗来养古墓将；古墓将需要场上潜藏数量，形成“先堆潜藏/藏宝图累计→古墓将多段远程”的成长链。文本存在“不上场 vs 场上潜藏”的表述歧义，实战需以实际部署规则为准。

#### J. 消除 / 献祭 / 复制 / 构造 / 自然 / 亡灵 / 恶魔

- **消除（牺牲/回收）闭环**：
  - 自消除产出：元灵（消除自己给相邻补气）、仙桃（计时1 消除自己得 1 刷新术）、阴魂（计时1 造成波次值伤害并消除，可被无常/枯树/孟婆/引魂灯批量生成）、飞星（计时1 落星+2 流火后消除）、巨蚌（计时8 消除自己得随机史诗随从）、彼岸花（计时10 消除自己得随机稀有随从）、石狮（计时5 造山后消除）、青狮精（计时2 消除场上所有普通自然系随从并获得等量元灵）。
  - 被消除收益：大头妖（被消除得 0~2 消除术）、替身鬼（被消除时若左侧为稀有随从，获得其复制不继承攻击）、神笔（被消除时获得同列随从复制不继承攻击）、试剑石（无法攻击；被消除时把攻击力提供给所有相邻随从，攻击力转移）、机关兽（计时2 消除随机普通/稀有构造随从并获得其攻击力）、青玉龙（构造随从被消除时获得其攻击力）、鬼弩兵（任意随从被消除时永久 +1 攻）、判官（场上随从被消除时产生 6 煞）、万魂幡（相邻敌人死亡或随从被消除时产生 3 煞）。
  - 财宝侧：玉如意（点击消除得 5 玉魔像，玉雕师/玉魔像成长核心：玉魔像计时2 攻击力变为此局获得玉魔像数，当前 `{0}`）、乾坤袋（3 消除术+3 刷新术）、铜镜/双鱼玉佩/赌徒的中指/桃木令牌/猴毛（复制/招募类点击消除）、怪谈小说（得墨客+狐仙+3 消除术，直接点出墨/火双核）、杀威棒（点击消除选中随从换同品质随机，触发 4 次后消除）、方天画戟（点击消除，选中随从吸收全场其他随从攻击力并清空刷新术/消除术，终极单核养成）、大力丸（点击使选中随从永久 +3 攻，触发 2 次后消除）。
- **构造系**：明确/推断成员包括兵俑（重击）、将俑（计时1 全体兵俑永久 +1 攻）、机关兽（吃普通/稀有构造）、青玉龙（吃构造被消除攻击力）、试剑石（无法攻击/被消除转攻）、剑尊（消耗4，令场上所有远程构造系随从攻击指定目标 1 次）、攻城弩/碎日弓等远程构造输出（文本中剑尊“远程构造系”与修士“所有飞剑和碎日弓进行 1 次攻击”）。财宝：**金齿轮**（构造攻击时获得重击）、**剑诀**（构造造成伤害 10% 额外 1 次）、**虎符**（有将俑时兵俑攻击群攻）。玩法：将俑/兵俑铺场 + 重击/群攻 + 消除构造喂养青玉龙/机关兽/试剑石转攻，剑尊把远程构造集火。
- **自然系**：玄蜂（计时2 对随机 1 冒险者 1 伤害，每有 1 个自然系随从额外重复 1 次）、黄金稻（计时4 随机 3 随从 +1 气）、百兽幡（自然系伤害 +1；潜藏；草丛使其未上场也生效）、青狮精（计时2 消除普通自然系换元灵）。财宝：**人参果**（自然系触发消耗效果后 35% 返还，配合自然系消耗牌）、**煮鹤**（每消除 3 个自然系，墨杀永久 +1，自然消除→墨杀成长）。自然系与气/元/墨杀交叉明显。
- **亡灵系**：阴魂、枯树（计时8 得刷新术+阴魂）、无常（计时1 得阴魂）、孟婆（计时1 得 3 阴魂）、引魂灯（阴魂计时转全场）、烤乳猪（计时1 所有史诗或传说亡灵系随从永久 +1 攻）、古墓系列（古墓军/乐师/祭司/将）、彼岸花/尸魔芋等。财宝：**符纸**（每经过 3 波亡灵系伤害 +2）、**骨头汤**（亡灵攻击时每有 1 个未上场随从 1% 概率群攻，至多 10%）、引魂灯。玩法：批量生成阴魂打波次值伤害，引魂灯把单体变 AOE；烤乳猪按品质（史诗/传说）强化亡灵；符纸长线成长。
- **恶魔系**：随从表里没有直接写“恶魔系”词条，但财宝 **金珊瑚**（恶魔系随从攻击时获得重击）、**毒爪**（恶魔系攻击时对目标释放 1 次妖毒）明确以“恶魔系”为 tag（推测部分随从如牛魔王/妖魔类带该隐藏职业/种族标签，文本未显示）。说明游戏存在**隐藏/配置层 tag（LifeType：人类/亡灵/恶魔/自然/元素等）**，文本不总是显式标注。
- **冒险者盗宝/反击**：滚木陷阱（冒险者盗宝时触发，防止此次伤害并将其与财宝一起消除，一次性）、喷火陷阱（同样防止并消除，触发 2 次后消除该财宝）、偷取类 `stolen/showDiamonStolen/LostDiamondInWave` 对应波次中钻石被小偷偷走的风险。

#### K. 通用战斗机制与节奏轴

- **重击 / 群攻 / 连击 / 冲锋**：重击=额外伤害（大锤 +100%，金珊瑚/金齿轮赋予）；群攻=范围攻击（内丹/虎符/散射箭/骨头汤提供概率或条件）；连击=额外攻击（燕子镖联动妖毒）；冲锋=优先上场（朱厌按冲锋随从数 +100% 伤害；刑天/大圣带冲锋并吃未上场/最大生命）。这些词不在 V6 keywordText 里，但贯穿卡池，是“物理队”的主要乘区。
- **加速**：飞骸兽（计时5 产生 1 层加速）、穷奇（计时5 产生 2 层加速）、筋斗云（财宝，计时3 产生 1 层加速）。推测加速用于缩短计时或提高行动频率，是计时体系的通用 tempo 拐。
- **计时触发链**：**稻农**（计时3 触发场上所有黄金稻的计时效果）→ 水车（财宝，计时2 触发玉雕师/铸剑师/稻农的计时）→ 刀山（财宝，随从触发计时效果时对全场冒险者造成其最大生命 1% 伤害）→ 镰刀客（场上有随从计时归零时对相邻冒险者 1 点伤害）→ 三体（每 3 个飞星计时效果触发打 60% 当前生命）→ 舞狮（相邻攻击时放流火/弦锋）。这是“计时器归零/触发”作为可被听诊、复制、再触发的事件总线在 BD 层的体现。
- **板凳/未上场价值**：墓灵（每个未上场随从令该随从伤害 +1）、姑获鸟（计时2 对随机冒险者 8 伤害，每个未上场 +5）、刑天（额外造成等同于未上场随从攻击力之和的伤害）、锁妖塔（计时2 每有未上场随从产生 1 煞）、骨头汤（亡灵群攻概率按未上场数最多 +10%）、草丛（百兽幡未上场也生效）。这鼓励“不上场/少上场”或“高攻板凳”构筑，与常规铺场形成张力。
- **概率与赌狗**：木武童 15% 给相邻攻击后永久 +1 攻；海/破碗 35%/40%；内丹/画纸/算盘/人参果/真气灌注 35–50%；围杀/双鱼等条件触发；扫把星 1% 直接击杀；怪石 5% 变猴王；鞭炮 60% 再触发。概率多为 35%/50% 档位，少量 1%/5%/8%/10%/15% 长尾，既做随机性也做“期望可计算”的稳定收益。
- **动态数值成长（`{0}/{1}`）**：玉魔像（获得数量→攻击力）、番天印（每次消除随从伤害 +1）、鲲（消除非传说随从总攻击力→全场伤害）、拂尘（每 30 落星伤害 +1）、雪山（每 4 层洪伤害 +1%）、幽冥花（每 2 波影龙 +25%）、煮鹤（每消除 3 自然系墨杀 +1）、猴毛（数量参数）。这些是“本局永久计数器”，文本模板在 UI 层实时插值。

### 4.3 设计公式与数值规律

#### 1）随从模板 A：`[计时N]`

- **覆盖率**：112 个 V6 随从中 **57 个**带 `[计时N]` 主效果（约 51%），另有若干被动/攻击/被消除/纯标签牌；18 个牌文本提到“计时”但非自身模板（如稻农/水车触发他人计时）。
- **N 分布**：`1:13, 2:19, 3:6, 4:6, 5:7, 8:2, 10:2, 18:2`（中位数 2，均值约 3.1）。
- **节奏/强度分层**：
  - **N=1（13 张）**：极低延迟小引爆/自消除/资源转换：螳螂妖妖毒、元灵补气+自消除、仙桃刷新术、阴魂波次伤害、飞星落星+2流火、无常得阴魂、青蛇妖 1 洪、火炉妖流火+35%炎、将俑群体 +1 攻、精卫落星+拆海、古墓将多段远程、孟婆 3 阴魂、烤乳猪亡灵光环成长。
  - **N=2（19 张）**：中期功能核心：玄蜂（自然系重复伤害）、煞元精（4 煞）、玉魔像（攻击=累计获得数）、幽冥鸦（相邻空位则攻击 3 次）、蜘蛛妖（按气放妖毒）、墨客（墨杀）、染煞熊（5 煞）、龟长老（海上随从永久+1 攻）、姑获鸟（8+5×未上场）、金乌（2 炎+1 元）、机关兽（消除构造并获其攻击）、尖啸鬼（按本波妖毒释放数加伤）、帝江（3 弦锋）、诗仙（山/海墨杀）、青铜神树（2 元）、墨灵（双墨灵墨杀）、人鱼（1 洪）、青狮精（消除普通自然换元灵）、神射（清气爆发）。大部分 BD 发动机定在 2 费计时。
  - **N=3~5（19 张）**：群体/中型收益：N=3（6 张）琴妖（2 弦锋）、稻农（触发场上所有黄金稻计时）、古墓祭司（落星+潜藏）、神木（得仙桃+2 元灵）、火山灵（对山上冒险者流火）、镜中鬼（复制随机稀有）；N=4（6 张）黄金稻（随机 3 随从+1 气）、白象精（每山永久+1 攻）、玉雕师（得 1 玉魔像）、愚公（对山上冒险者 9999 并拆山）、铸剑师（飞剑/试剑石永久+2 攻）、黑鱼精（随机无地形生成海）；N=5（7 张）石童子/海童子（原地生成山/海）、古墓乐师（弦锋+潜藏）、石狮（范围造山+消除）、飞骸兽（1 加速）、穷奇（2 加速）、尸魔芋（得 1 消除术）。3~5 多为中后期功能拐/成长。
  - **N=8~10（4 张）**：大件：枯树 8（刷新术+阴魂）、巨蚌 8（随机史诗随从）、犰狳 10（消除自己，可能身材/献祭爆发）、彼岸花 10（随机稀有随从）。
  - **N=18（2 张）**：终极计时：聚宝盆 18（5 刷新术+5 消除术，资源爆发）、灵蛇 18（变白蛇妖/青蛇妖，形态升级）；属于“活到触发即赢/大后期”设计。
- **公式化**：单卡期望 ≈ `(效果强度 × 触发次数) / N`，N 越大单次效果越夸张（或带质变：变身/资源包）；低 N 卡多带自消除（只触发 1 次）或小数值，防止无限滚雪球。全局减计时/触发他人计时的拐（稻农/水车/加速/刀山/镰刀客）使高 N 牌有被“作弊”提前引爆的空间，是构筑深度来源。

#### 2）随从模板 B：`[消耗N]`（耗气发动，可重复）

- **覆盖率**：**9 张**：拳法家 2、狐仙 1、风蟒 1、观星者 2、修士 2、祸斗 2、剑尊 4、怪石 2、石距 3。
- **分布与效果**：`1:2`（狐仙 流火+妖毒；风蟒 对随机 1 个 3 次 1 伤害）、`2:5`（拳法家永久 +1 攻；观星者 1~7 飞星；修士让所有飞剑/碎日弓攻击 1 次；祸斗 5 层炎；怪石对相邻 1 伤害 5% 变猴王）、`3:1`（石距每 3 个海单位产生 2 洪）、`4:1`（剑尊指定 1 冒险者，全体远程构造各攻击 1 次）。
- **设计要点**：`消耗N` 没有内置冷却，只要气够可反复触发（UI/`UseKi` 消耗气）；因此“产气效率”决定发动频率。**风铃**（狐仙消耗重复直到气不足）、**真气灌注**（每次消耗 35% 永久 +1 攻）、**人参果**（自然系消耗 35% 返还）是三条“消耗流”放大器；`气` 既是伤害又是费用，使任何产气牌（元灵/黄金稻/山/元）都能同时强化普攻与技能频率，形成强耦合。
- **风险**：费用与增伤同源导致“要么全 UI 滚雪球、要么卡气熄火”；文本/实现需要严格控制气上限与返还概率，否则狐仙+风铃+高产气可能造成无限循环（需回合/次数上限或动画/时间瓶颈）。

#### 3）随从模板 C：`[潜藏]` / 纯标签 / 被动

- 6 张自标签 `[潜藏]`（前面已列）+ 1 张古墓将引用；`[冲锋]` 4 张自标签（虾兵/蟹将/刑天/大圣）+ 朱厌引用；纯被动光环/触发牌约 30+ 张（巡山小妖、蛛网、木武童、试剑石、墓灵、毒烟龟、攻城弩、碎日弓、碎日弓式攻击后成长、朱厌、祝? 等）。这些牌不占计时/消耗槽，构成“站场/光环/被消除收益”的第三条轴。

#### 4）财宝（85 件）触发模板与占比

| 触发模板 | 数量 | 机制 | 代表 |
|---|---:|---|---|
| `[计时N]` 财宝 | 16 | 自身作为带倒计时的场上物件，独立于随从计时；可被水车（触发玉雕师/铸剑师/稻农）间接联动。N 分布：1×5（番天印、武功秘籍、鞭炮、木琴、木炭）、2×7（鲲、水车、锁妖塔、火海、堤坝、钟乳石、水灵珠）、3×2（补天石、筋斗云）、5×1（望远镜）、14×1（骨骰） | 番天印、水车、火海、锁妖塔、水灵珠 |
| 点击主动（消耗/使用） | 13 | 主动点击，部分一次性消除、部分多次（大力丸 2 次、杀威棒 4 次）；一半是复制/招募/资源包，一半是定向强化/转化 | 玉如意、乾坤袋、铜镜、赌徒的中指、桃木令牌、双鱼玉佩、方天画戟、猴毛、怪谈小说、定海神针 |
| 回合开始 | 3 | 回合开始判定/触发 | 天地灵气、围杀、破碗 |
| 波次结束 | 1 | 波次结算触发 | 神农鼎（元额外生效 1 次） |
| 冒险者盗宝时 | 2 | 防守型陷阱，防止掉钻并消耗财宝 | 滚木陷阱、喷火陷阱 |
| 被消除/消除时 | 1 | 随从被消除联动 | 宝船（史诗随从被消除→海上随从获得其 40% 攻击） |
| 条件/成长触发 | 35 | “当/每/时/后/累计”：攻击事件、连击、消耗、煞产生、地形变换、波次成长、累计计数、未上场等 | 剑锋、魔剑、画纸、三体、藏宝图、沉船宝箱、符纸、雪山、幽冥花、煮鹤、千里江山图 |
| 其他/光环 | 14 | 无触发条件的常驻改写/数值放大 | 小洞天、烈火毒、狐尾、锦缎、风铃、开山斧、断肠草、扫把星、阴沉木、大锤、鹤顶红、高山流水、焚琴 |

- 财宝定位：约 **19% 是“可点击/带计时”的主动件**，**41% 是条件/成长件**，**16% 是纯光环**，剩余为回合/波次/盗宝特殊件；大量财宝文本直接点名某张随从（拳法家、飞剑、狐仙、木武童、白蛇妖、鬼刀、攻城弩、兵俑、将俑、巡山小妖、黑鱼精、百兽幡、火信幡、万魂幡、墨客、影龙、海龙王、古墓乐师/琴妖、玉雕师/铸剑师/稻农 等），属于**“专属拐”构筑**，抽到对应财宝+核心即成型。
- 数值公式：多数增伤为 **+1 层 / +1 伤害 / +100% 单次 / 额外 1 次**；概率 35%~50% 居多，少数 1%~15%；计时财宝与随从计时同构（1/2/3/5/14），形成可统一理解的节奏语言。
- 动态 `{0}` 占位符代表“本局累计值”：番天印（每次消除随从 +1 伤害）、鲲（累计消除攻击力 X）、拂尘（每 30 落星 +1）、雪山（每 4 洪 +1%）、幽冥花（每 2 波 +25%）、煮鹤（每消除 3 自然系 +1）、玉魔像（累计获得数）、猴毛（参数 `{0}/{1}`）。数值成长多为线性/阶梯式，避免指数爆炸但给大后期目标。

#### 5）数值关系速查

| 关系 | 例证 |
|---|---|
| 层数→伤害（线性） | 气：每层普攻 +1；炎：流火/弦锋 +X；煞：X 点随机 3 目标；洪：层数 × 波次值 AOE；楠木王：每 20 层洪 +100%；飞剑：气≥3 额外 1 次攻击 |
| 波次值→伤害 | 弦锋、阴魂、洪直接使用波次值；雪山每 4 层洪 +1%；符纸每 3 波亡灵 +2；蛊虫波次≥10 时非攻击伤害加成 1→3；幽冥花每 2 波影龙 +25% |
| 未上场→价值 | 墓灵每未上场 +1 伤害；姑获鸟 8 + 5×未上场；刑天 +未上场攻击总和；锁妖塔每未上场 1 煞；骨头汤群攻概率 1%/个至多 10%；草丛让百兽幡下场也生效 |
| 财宝数→价值 | 金蟾每 1 财宝伤害 +1；世家腰佩拳法家每 2 财宝额外 1 次伤害 |
| 消除/死亡事件→资源 | 判官（消除→6 煞）、万魂幡（相邻死亡/消除→3 煞）、鬼弩兵（任意消除→永久 +1 攻）、青玉龙/机关兽（构造被消除→得攻击）、大头妖（被消除→0~2 消除术）、替身鬼/神笔（被消除→复制）、试剑石（被消除→相邻得攻击） |
| 概率/返还 | 35% 海/火炉妖/人参果/真气灌注；40% 破碗；50% 内丹/画纸/算盘；60% 鞭炮；15% 木武童；5% 怪石；1% 扫把星 |
| 复制/招募 | 铜镜、双鱼玉佩、赌徒的中指、桃木令牌、猴毛、镜中鬼、神笔、替身鬼：普遍注明“不继承攻击力”，防止无限复制高攻；唯一还能吸收全场攻击的是方天画戟（一次性清空刷新/消除术） |

### 4.4 最值得借鉴的设计点（5–8 条）与风险

1. **关键词只读、语义一句话，但组合维度正交**：14 个关键词没有任何嵌套/条件例外，每个都能用 1 行说清；然而“地形（位置）+ 状态层数（数值）+ 飞弹形状（单体/相邻/同行列/上方）”三个正交维度相乘，产生远超关键词数量的 BD。**借鉴：先定义 8–14 个一句话关键词，再让每张牌只做‘一维放大/转化’，不要做复杂例外。**
2. **`[计时N]` 与 `[消耗N]` 两套节奏 + 同一资源双职责**：计时是自动、稳定、长线；消耗是主动、可重复、吃气。`气` 同时加普攻伤害和当技能费，让“产气”既是输出也是费用，自动制造“攒/花”的决策。**借鉴：用一套通用资源同时绑定伤害与技能支付，比金币+法力两套更紧凑；但要给耗气循环加次数/动画/上限保护。**
3. **每张牌可被多个体系复用，跨体系“桥牌”密度高**：飞星（落星+流火+消除+三体+观星者）、白蛇妖（墨杀+弦锋+伞）、金乌（炎+元）、赤发鬼（煞+炎）、石距（海+洪）、诗仙（山+海+墨杀）、精卫（海+落星）、狐仙（妖毒+流火+气+风铃/狐尾）、千里江山图（洪+弦锋+墨杀）。**借鉴：每个核心体系至少 2 张跨体系桥牌，财宝尽量点名 2–3 张牌形成“专属拐”，让每次选牌都有 2–3 条可转路线。**
4. **地形是“可被制造/利用/拆除”的公共棋盘资源**：山/海不是静态地图，而是随从和财宝能生成（石童子/石狮/补天石/钟乳石/水灵珠）、吃（白象精/火山灵/愚公/龟长老/海龙王/石距/诗仙/精卫）、拆（愚公/精卫移除地形）的对象，还引入春秋蝉这种“地形变换事件收益”。**借鉴：把场地机制做成可交互对象（GroundBuff），比单纯数值光环更有“摆位”和“运营”空间。**
5. **把“消除自己/被消除”做成正收益闭环**：大量牌主动牺牲（元灵、仙桃、阴魂、飞星、巨蚌、彼岸花、石狮、青狮精）或被消除触发（大头妖、替身鬼、神笔、试剑石、机关兽、青玉龙、鬼弩兵、判官、万魂幡），形成“生—送—回收”的引擎，而不是纯惩罚。**借鉴：设计一套“献祭/回收”关键词并用不同方式奖励它（层数、复制、攻击转移、额外资源），能显著提高组合深度。**
6. **数值模板分层清晰、概率档位可读**：计时 1/2/3/4/5/8/10/18 大致对应“即时小利→中期引擎→大件→终极”；伤害/成长多为 +1、+100%、额外 1 次；概率集中在 35%/50% 两档，少量极端赌狗 1%/5%。**借鉴：把效果强度和计时成本做成离散档位表，比自由填数更易平衡和做 UI 预期管理；给每张牌写清“额外 1 次 / +100% / 额外造成 X 次”乘区，避免隐性连乘。**
7. **万能文本模板 + 动态占位符支持长线成长**：`[计时N]`、`[消耗N]`、`[潜藏]`、`每有/每当/获得后每...当前:{0}` 等句式高度复用，程序可按模板解析/高亮关键词，策划只需填数字与 `{0}` 引用；本地化表也因此保持纯文本可热更。**借鉴：把卡牌文本做成“结构化模板 + 占位符”，既方便 UI 关键词高亮/Tooltip，也能让成长数值实时显示，降低本地化与配置成本。**
8. **版本隔离式重做而非修补**：V1→V3→V6 零名称重叠、整套关键词/资源/美术重做、旧代码和旧图集全部保留但由命名空间/前缀隔离。**借鉴（风险对冲）：如果玩法需要大改，保留旧版本内容与入口做隔离，可快速验证新方向并保留回溯可能；但必须做资源裁剪/打包，否则包体与维护成本会像本作一样膨胀。**

**风险 / 复杂度清单：**

- **组合爆炸与平衡成本**：112 随从 × 85 财宝、每张牌可跨 2–3 个体系，加上动态层数（气/煞/洪/炎）、地形与位置弹道，状态空间极大；`狐仙+风铃+产气`、`观星者+飞星+三体`、`沉船宝箱+黑咒像+影龙+幽冥花`、`白蛇妖+墨杀+伞` 等都有无限/指数滚雪球风险，需要硬上限（气上限、每回合触发次数、概率独立事件、动画节拍）和自动化模拟/遥测。
- **结算顺序敏感**：相邻/同行同列/上方、回合开始/结束、波次结束清零、计时归零、攻击前后、被消除时、煞生效时等事件很多；必须明确顺序表（`Step` 状态机是基础，但卡牌间 Who-triggers-first 需要规则文档），否则容易出现“同一阵容因摆放顺序伤害差数倍”。
- **文本与实现一致性**：潜藏“优先不上场”与古墓将/藏宝图判定的歧义、`炎` 对妖毒/弦锋/流火的例外（焚琴、烈火毒）、神射“消除气数”是否受气上限/四舍五入影响等，说明关键词只读并不等于实现简单，需要强契约测试。
- **工程堆叠**：906 个 `*Script`、1048 个 MonoScript（含重复/孤儿）、多版本 Global/路径/图集全部进包，`resources.assets` 80MB+、`sharedassets1.assets.resS` 103MB；命名拼写遗留多，新人和重构成本高。建议新项目按“数据表 + 少量可组合 Effect 组件/解释器”替代“每张牌一个 Script 类”，并做版本裁剪/资产地址化。
- **专属拐过窄**：大量财宝只点名 1–2 张随从（如 `[拳法家]`、`[飞剑]`、`[狐仙]`、`[攻城弩]`），抽不到核心牌时财宝接近白板；这种设计提高“围绕核心构筑”的爽感，但也放大了抽卡随机性与“天选/非酋”体验方差，需要保底/重铸/多用途兜底。

---

## 5. 关键数据速查与复现

### 5.1 关键结论速查

| 问题 | 结论 |
|---|---|
| 引擎/版本 | Unity 2021.3.18f1c1 + IL2CPP（metadata v29），Android/iOS 跨平台残留模块引入 PixelPerfect/2D Animation/Burst/TMP/Steamworks/Newtonsoft.Json |
| 像素规格 | 单位/敌人 31×31（有效约 24×25，RGBA32 图集 310×310/372，10 列网格）；物品/财宝 18×18（180×180 图集）；硬边低色数（单位均 8.5 色、物品 5.1 色）；PPU 100 |
| 角色数量 | V6 112 随从（70 V6 财宝图标）、V3 131 随从/敌人（117+14 敌人图、71+4+18 财宝）、V1 122 随从（100+22）、DLC 45 随从；UI/FX/星星另计 |
| 代码架构 | `BattleManager`（195 方法、事件总线）+ 6 个 `Battle*Manager` + `Step` 状态机（StageReady…Result）+ `V1/V3/V6 Model` 数据对象 + 906 个 `XxxScript` 行为组件（`XxxInfo`/`XxxScript` 成对），非纯解释器 MVC，而是数据驱动的“Manager + 组件 + 事件”混合体 |
| V6 资源/耗时 | `TeammateV6Base` 管 `Ki`（气）与 5 种弹道（`evilPoisonAttackEffect`/`windSnakeAttackEffect`/`stringSharpAttackEffect`/`flowFireAttackEffect`/`moKillAttackEffect`/`fallenStarAttackEffect`）；`TeammateV6CDBase` 管计时（TeamRunning/TeamAfter）；`GroundBuffBase` 管山/海地形 |
| 版本演进 | V1(124/148 随从/财宝，33 关键词，暗黑/克苏鲁) → V3(131/93，17+4+2 关键词，科幻实验/充能/污染) → V6(112/85，14 关键词，中国神话/地形+气+煞洪元炎+5 弹道)；名称交集 0，ID 重排，完全重做 |
| `main*.mm` | Base64 文本 → 高熵 16 字节分组密文（熵 7.7–7.95，非 JSON/压缩），长度 1568/128/784 B（main1 分析中增长到 4416 B），结合 `UserData.ProcessFile/GetProcess/SaveProcess` 与 `Rijndael*` 字符串，判定为加密进度存档；未解密 |
| `.meta` | Unity TextAsset 导入元数据（`TextScriptImporter` + guid），本地化表原为 Unity 工程内 TextAsset 的残留，无运行时作用 |

### 5.2 附录：脚本与可复现方式

临时目录：`C:\Users\honglin.huang\AppData\Local\Temp\opencode\`
Python：`C:\Users\honglin.huang\AppData\Local\Temp\opencode\unity_env\Scripts\python.exe`（venv 已装 UnityPy 1.25.4 + Pillow）。
运行前设 `$env:PYTHONIOENCODING="utf-8"`；所有脚本只读游戏目录，产物写入上述临时目录或 `eob_exports/`。

| 脚本 | 作用 | 关键产物（临时目录） |
|---|---|---|
| `list_assets.py` / `list_code.py` / `list_dims.py` | 复用前期勘察：对象统计、MonoScript 命名空间、Sprite 尺寸分布 | 控制台输出 |
| `eob_data_probe.py` | 列出版本目录文件、导出 V6 中文全表 | `eob_v6_texts.txt` |
| `eob_data_scan.py` | 解析 `id|||文本`、统计 V1/V3/V6 各表条目、对比名称集合、`main*.mm` base64/熵/压缩探测 | `eob_parsed.json` |
| `eob_art_scan.py` | 扫描 `resources.assets` 全部 Sprite 前缀/尺寸/纹理映射、UI 精灵清单、AnimationClip 初探 | `eob_sprites.json`、`eob_art_scan.out` |
| `eob_export.py` | 手写解析 Texture2D 头 + 从 `resources.assets.resS` 切片解码 RGBA32、导出代表性 PNG、批次像素统计 | `eob_exports/v6_unit_1.png`、`v6_unit_68.png`、`v6_item_1.png`、`v6_item_28.png`、`v3_enemy_1.png`、`ui_selectChessTitle.png`、`ui_keywordBorder.png` |
| `eob_code_scan.py` / `eob_md_heap.py` | MonoScript 提取（`eob_scripts.json`）、`global-metadata.dat` 基础字符串扫描、identifier heap 分词分析 | `eob_scripts.json`、`eob_md_tokens.txt` |
| `eob_md_full.py` / `eob_md_parse3.py` / `eob_md_extra.py` | 解析 metadata v29 表：TypeDefinition 88B、MethodDefinition 32B、FieldDefinition 12B；输出核心 Model/Manager 字段与方法 | `eob_metadata_types.json`、`eob_md_full.out` |
| `eob_anim2.py` | 读取 91 条 AnimationClip 的 `m_MuscleClip.m_Clip.m_DenseClip.m_FrameCount` 与 `SampleRate` | 控制台输出 |
| `eob_bd_stats.py` / `eob_bd_analysis.py` | V6 关键词引用/模板分布/财宝触发分类/V1-V3 小表/ID 对比 | `eob_bd_stats.txt`、`eob_bd_analysis.out` |
| `eob_mm_check.py` | 复查 `main*.mm` 大小/时间/熵/头 16 字节/压缩测试 | 控制台输出 |

**已遇到的问题与处理：**

1. UnityPy `Texture2D.read()` 抛 `Expected to read N bytes, but only read N-24 bytes`：原因是对象尾部多 24 字节，TypeTree 读取器少读；改为手写 Texture2D 头解析（name→align4→width/height/completeSize/format 在 off+8/+12/+16/+24，`m_StreamData` offset 在 off+88、size 在 off+96、path len 在 off+100、path 在 off+104），对 RGBA32 从 `resources.assets.resS` 对应 offset 切片并按 bottom-up 翻转后用 Pillow 读取，成功导出并验证图像内容/朝向。
2. `global-metadata.dat` 的 stringLiteralData 是无分隔符拼接的 UTF-8 字符串（正则扫描会粘连成超长串）；因此方法/字段统计改用 **identifier heap（offset 487136, size 1169724，null 分隔）**，并用真实元数据表解析验证（9691 types / 74062 methods / 39400 fields，method.declaringType 全部匹配 type 索引）。
3. `main1.mm` 在分析期间由 2092 字符变为 5888 字符（文件头前 16 字节不变），推测游戏/Steam 云同步正在写入；只读未修改，报告中同时记录两次观测。
4. 未联网下载任何工具，也未对 `GameAssembly.dll` 做反编译或解密 `main*.mm`；`main*.mm` 明文不可得，报告只给出格式/熵/相关性结论，不编造内容。
