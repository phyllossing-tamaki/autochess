# 《云顶之弈》当前在线版本数据库盘点与“按 BD 简化设计”分析

> 抓取日期：**2026-12-18**（UTC+8）｜数据口径：**TFT Set 19「棱彩音乐盛典 / Prismatic Tour」Patch 19.2**（build 19.2.0.6144448，2026-12-15；含 12-18 热修）
> 性质：只读抓取外部公开数据；未修改 `D:\自走棋` 任何既有文件（仅新增本报告）；未做 git 提交；原始 JSON/HTML 仅存本地临时目录。
> 对比参照：`docs/research/eob_bd_and_roster_design.md`（2026-12-17）；落地参数同时对照仓库既有 `docs/economy_values.md`（2026-12-10 定版）、`docs/synergy_rules.md` 与 `data/probabilities.json`。

## 结论摘要（给面板用）

- 在线：TFT S19 棱彩音乐盛典，19.2（12-18 热修）；CDN 旧数据停在 S18。
- 规模：94 棋（36 解锁、4 个 7 费）/47 羁绊/139 装备/366 强化；11 级×5 列概率。
- 复杂度：192 条羁绊边、36 配方+32 神器+36 光明、366 强化、14–20 周重做。
- 首版：35 棋/8 羁绊（3/6 档）/12 关键词/4 组件→10 合成+6 遗物/40 强化/4 行概率；约 TFT 的 0.37/0.17/0.14/0.11 倍。

---

## 1. 版本识别

| 项目 | 结论 | 判定依据 |
|---|---|---|
| 当前在线赛季 | **第 19 赛季（Set 19）**，英文 **Prismatic Tour**，国服 **「棱彩音乐盛典」**（台服「棱鏡巡演」） | Riot 官方 Set 19 总览与 19.1/19.2 公告；腾讯 19.1 更新公告（2026-12-02）明确“第 19 赛季 棱彩音乐盛典”；TFT Ninja / TFTClimb 的 Set 19 数据页 |
| 主题 | 音乐节/乐队巡演：14 支乐队 + 10 位独奏艺人、20+ 音乐曲风；对局音乐随场上羁绊实时混音 | Riot《TFT Set 19 Prismatic Tour Overview》（2026-11-17）；OP.GG 中文 Set 19 页 |
| 上线时间 | 全球 2026-12-02 随 **19.1** 上线（国服 12-03 凌晨维护后）；**首次全球同步上线** | Riot 19.1 公告（2026-12-01）、Polygon（2026-12-01）、腾讯 19.1 公告（2026-12-02 19:20） |
| 当前 Patch | **19.2**（2026-12-15 发布，最后主平衡补丁；2026-12-18 有热修；下个补丁 2027-01-06） | Riot 官方 19.2 公告（页面含 12-18 mid-patch 更新）；TFT Ninja 数据标注 patch 19.2 build 19.2.0.6144448（2026-12-15） |
| 上一个赛季 | Set 18「Enchanted Wilds」（2026-08-26 上线，14 周后换季） | Riot Set 18 总览/wiki；SenseOS 补丁日程（18.7 为 2026-11-17 最后补丁） |
| 数据滞后（重要） | **CommunityDragon 的 TFT 旧 JSON 仍停在 Set 18**：`latest/cdragon/tft/en_us.json`（Last-Modified 2026-12-16）`sets` 只到 18；`setData` 最新一条是 `TFTSet18`；`plugins/.../v1/tftsets.json` 的 `mDefaultSet` 也是 `TFTSet18`，`tfttraits.json` 无 `TFTSet19` | 本次实际下载核对（2026-12-18）。Set 18 起 TFT 迁往 Unreal 引擎（Inven Global 2026-07-12、Riot 19.1 公告），Set 19 客户端数据在 `explore.communitydragon.org/tft/19.1.0/` 为 Unreal 资源目录，**没有**旧的 `cdragon/tft/*.json`；因此 Set 19 盘点改用“官方公告 + tft.ninja 的 19.2 游戏文件导出 + TFTClimb 交叉核对 + 社区概率/经验表” |
| 国服/外服差异 | 结构、上线同步；国服专名与部分本地化不同（国服“棱彩音乐盛典” vs 全球“Prismatic Tour”）；本报告中文棋名参考腾讯/第三方汉化，**官方国服逐字译名以腾讯公告为准**；未发现国服独有数值分叉的公开证据 | 腾讯 19.1 公告声明“基于国服实际版本数值”；Polygon 全球同步上线报道 |

**判定说明**：不能只看 `raw.communitydragon.org/latest/cdragon/tft/` 的修改时间（2026-12-16 看似最新），因为其生成器仍读取 LCU 侧旧数据；应以 Riot 官方 19.2 公告日期 + TFT 独立客户端（Unreal）的 Set 19 数据为准。若后续脚本仍依赖旧 cdragon 文件，会误把 Set 18 当当前版本。

---

## 2. 牌池与概率

### 2.1 棋子数量、牌池副本与升星

Set 19 共 **94 名英雄**（tft.ninja 19.2 游戏文件），其中 **36 名需解锁**（官方总览口径“32 名可解锁 + 4 名 7 费”）；按费用：1 费 15、2 费 18、3 费 16、4 费 22、5 费 19、7 费 4。

| 费用 | 英雄数 | 其中可解锁 | 每张副本数 | 该费用总副本 | 说明 |
|---:|---:|---:|---:|---:|---|
| 1 费 | 15 | 1 | 30 | 450 | 可解锁：Kobuko |
| 2 费 | 18 | 7 | 25 | 450 | Ashe/Lulu/Nasus/Renata/Samira/Seraphine/Tristana |
| 3 费 | 16 | 4 | 18 | 288 | Evelynn/Galio/Syndra/Tibbers |
| 4 费 | 22 | 9 | 10 | 220 | Alistar/Alune/Jinx/Kayle/Thresh/Vayne/Wukong/Yasuo/Zac |
| 5 费 | 19 | 11 | 9 | 171 | 含双阿卡丽、Aphelios、Gwen 等 11 名可解锁 |
| 7 费 | 4 | 4 | 9 | 36 | Baron Nashor / Rakan / Smeech / Sona；**不在商店自然出现，仅解锁**，占用 5 费概率列 |
| **合计** | **94** | **36** | — | **1,615** | tft.ninja/19.2 与 TFTClimb/OP.GG/noxutft 一致 |

- **3 合 1**：3 个同名 1★ 自动合成 2★；3 个同名 2★（=9 张 1★）合成 3★；3★ 4/5 费极稀有（4 费 10 张/5 费 9 张，9 张恰好一只 3★）。四星并非常规规则，本季仅 K/DA 的 21★ 棱彩档可使 K/DA 成员升为 4★（wiki 4★ 三围另有 4★ 档倍率）。7 费 3★ 需 9 张。
- **出售退款**（topmeta Set 19 / TFT wiki）：1★ 原价退；2★/3★ 除 1 费外返还总投入 −1 金；1 费任何星级全额退。表（单位金）：

| 费用 | 1★ 售价 | 2★ 售价 | 3★ 售价 |
|---:|---:|---:|---:|
| 1 | 1 | 3 | 9 |
| 2 | 2 | 5 | 17 |
| 3 | 3 | 8 | 26 |
| 4 | 4 | 11 | 35 |
| 5 | 5 | 14 | 44 |
| 7 | 7 | 20 | 62 |

- **解锁规则（19.1 官方）**：解锁后可购置；下次刷新时必出现在商店**最右格**；解锁弈子与同费共享牌池、同副本数（>5 费仍按传说 9 张）；多名玩家解锁共享同一可解锁池；解锁后不买/不上场会降低其出现率，最低降至常规的 20%（买下后恢复）；4/5 费可解锁棋在解锁人数少时，持有 3 张后出现权重降低（4 人解锁后恢复正常竞争）。解锁条件分“灵活型 / 压轴型 / 追梦型”，36 条见 §4.4。

### 2.2 商店概率表（每格，1–11 级）

| 等级 | 1 费 | 2 费 | 3 费 | 4 费 | 5 费 / 7 费 | 来源备注 |
|---:|---:|---:|---:|---:|---:|---|
| 1 | 100% | 0 | 0 | 0 | 0 | 游戏文件 |
| 2 | 100% | 0 | 0 | 0 | 0 | 游戏文件 |
| 3 | 75% | 25% | 0 | 0 | 0 | 16.24 同款（历史） |
| 4 | 55% | 30% | 15% | 0 | 0 | 16.24 同款（历史） |
| 5 | 45% | 33% | 20% | 2% | 0 | 16.24 同款（历史） |
| 6 | 30% | 40% | 25% | 5% | 0 | 16.24 同款（历史） |
| 7 | **16%** | 30% | **43%** | 10% | 1% | **Set 19 19.2 游戏文件**（与 Set 18 的 19/30/40 不同） |
| 8 | 15% | 20% | 32% | 30% | 3% | 16.1 调整后沿用 |
| 9 | 10% | 17% | 25% | 33% | 15% | 16.1 调整后沿用 |
| 10 | 5% | 10% | 20% | 40% | 25% | 13.23 后沿用（常规最高等级） |
| 11 | 1% | 2% | 12% | 50% | 35% | 游戏文件有行；仅国风 4 档卷轴路径可达（“危险之路”），经验阶梯不到 11 |

> 来源：TFT Flow Set 19（Patch 19.2）、TFTClimb Set 19 速查表（patch 19.2，游戏数据 2026-12-15）、noxutft（2026-12-18 更新）、Little Buddy Bot（2026-12-03）、TFT Academy；TFTClimb 与 Little Buddy Bot 的 7 级行均为 16/30/43/10/1；仅 TFT Analytics 页仍显示旧 7 级 19/30/40/10/1（判为未更新，**不采用**）。5 费列同时用于 7 费（解锁后才可出现）。
> 商店：每回合 5 格；刷新 **2 金**；每回合开始免费刷新一次；8 人共用 1,615 张牌池的同一份副本；可锁商店；花费 1 金币按费用购买对应 1★。

### 2.3 等级经验表

| 等级 | 升到下一级所需 XP | 从 1 级累计 XP |
|---:|---:|---:|
| 1 | 0（开局） | 0 |
| 2 | 2 | 2 |
| 3 | 2 | 4 |
| 4 | 6 | 10 |
| 5 | 10 | 20 |
| 6 | 20 | 40 |
| 7 | 36 | 76 |
| 8 | **60** | 136 |
| 9 | 68 | 204 |
| 10 | 68（满级） | 272 |

- 每回合自动 +2 XP；**4 金 = 4 XP**（不可拆卖）；人口 = 等级（最多 10 人上阵，战术家装备等可额外 +人口）。
- 19.1 官方改动：7→8 级 XP 由 56 回调到 **60**（Set 18 为 Wisps 腾金币而降价，Set 19 移除 Wisps 后恢复）；11 级不在 XP 阶梯，仅 Gu Feng（国风）4 档卷轴之一可开启（游戏文件 11 级行概率极低 1/2/12/50/35）。
- 来源：TFT Analytics Set 19 XP 表（官方补丁至 19.1）、TFTClimb / TFT Flow Set 19（Patch 19.2）、OP.GG Set 19 Gold & XP。

### 2.4 经济要点（每回合收入 / 利息 / 连胜连败）

| 项目 | 规则 |
|---|---|
| 回合基础收入 | 1-2、1-3 各 2 金；1-4 为 3 金；2-1 为 4 金；2-2 起每回合 5 金 |
| 对局胜利 | +1 金（失败 +0） |
| 利息 | 0–9 金 +0；10–19 +1；20–29 +2；30–39 +3；40–49 +4；50+ +5（上限 +5） |
| 连胜奖励 | 1 连胜 0；2/3/4 连胜各 +1；5 连胜 +2；6+ 连胜 +3 |
| 连败奖励 | 1 连败 0；2/3/4 连败各 +1；5 连败 +2；6+ 连败 +3 |
| 其他 | 刷新 2 金；买经验 4 金 = 4 XP；每回合自动 +2 XP；PVE 回合必掉至少 1 个战利品法球（输了可累积到下一 PVE）；选秀按血量低者优先（每阶段第 4 回合，x-4）；19.1 起移除 2 费/3 费纯费用选秀，4 阶段后“更多 5 费”选秀概率降低 |

> 来源：OP.GG Set 19《Gold & XP》原表（2026-12-18 抓取）；Riot 19.1 官方公告；SenseOS/TopMeta 回合计时与选秀。
> 注：以上是标准模式 8 人共享经济；**双人作战（Double Up）** 有独立经济与赠礼军械库，不计入本表。

---

## 3. 羁绊（Traits）

### 3.1 总量与分类

- **47 个羁绊**（tft.ninja Set 19 19.2 游戏文件；部分第三方站按不同口径计 49/50，差异见 §9 局限）。
  - **27 个常规羁绊**：按功能粗分为 **15 个“起源/团体/曲风”** + **12 个“职业/定位”**（TFT 官方未强制二分，这里按机制归类）。
  - **20 个独特羁绊**：19 个为单棋专属（1 档或仅 1 个档位）；**Collab** 是唯一带 3/5 两档的独特羁绊（绑定娑娜，但每局还会动态给 5–6 名英雄 Collab，Mobalytics 称 40 组预设）。
- 棋—羁绊连接：**192 条边**；平均每棋 **2.04** 个羁绊；正好 1 个羁绊 9 棋、2 个 72 棋、3 个 13 棋（3 羁绊棋几乎都是低费功能/桥牌）。
- 27 个常规羁绊覆盖棋数：**2–10 张，平均 6.6 张**；分布：2 张×2（EDM、R&B）、3 张×1（Manager）、4 张×3、5 张×1、6 张×5、7 张×7、8 张×5、9 张×1、10 张×2。
- 独特羁绊：20 个各绑定 1 名原生棋（其中 4 个独特羁绊落在 3 名 7 费上：洛 1、男爵 1、娑娜 2），**占羁绊总数 42.6%**，但只消耗 20 条原生棋—羁绊边（Collab 每局还会动态附加给 5–6 名英雄）——即“47 个羁绊”里有近一半不是可围绕的 BD 轴，而是棋子被动标签。

### 3.2 27 个常规羁绊：档位、人数、效果与核心 C 位

| 羁绊 | 归类 | 档位 | 棋数 | 费用分布（1/2/3/4/5/7） | 一句话效果 | 核心 C 位（按费用/定位推断） |
|---|---|---|---:|---|---|---|
| Arcanist | 职业/定位 | 2/4/6 | 7 | 2/2/1/1/1/0 | 全队加法强，法师获得更多 | Mel / Vladimir（主C），Karthus / Swain（副C） |
| Beach Pop | 起源/曲风 | 3/5/7 | 8 | 2/2/1/2/1/0 | 可放置乐器强化相邻友军，被强化者回血；3/5/7 加乐器与攻速/回蓝 | Graves / Taliyah（主C），Zoe / Syndra（副C） |
| Bodyguard | 职业/定位 | 2/4/6 | 7 | 2/2/2/1/0/0 | 至少1名护卫存活时全队+15双抗，护卫更多 | Leona / K'Sante（前排），无专职C |
| Choreographer | 职业/定位 | 2/3/4/5 | 8 | 0/2/2/2/1/1 | 前2排友军获护盾、后排获伤害增幅，编舞师双倍 | Ahri / Nidalee / Garen（主C），Viego（副C） |
| Classical | 起源/曲风 | 2/4/6 | 7 | 1/3/0/2/1/0 | 古典乐以独特方式“沉醉”敌人，获伤害增幅且每6秒再+1% | Jhin / Vladimir（主C），Samira / Katarina（过渡） |
| EDM | 起源/曲风 | 2 | 2 | 0/1/0/0/1/0 | 仅2人：EDM技能获得强化（贾克斯/蔚） | Vi（主C），Jax（过渡） |
| Encore | 起源/曲风 | 2/4 | 7 | 2/2/0/2/1/0 | 技能发射投射物时额外发射一个效果降低的 | Jhin / Yuumi / Taliyah（主C），Ezreal / Lucian（过渡） |
| Frontman | 职业/定位 | 2/4/6 | 10 | 3/2/2/2/1/0 | 全队+100生命，主唱更多且首次施法后提升 | Shyvana / Nunu（前排/副C），Thresh（主T） |
| Gu Feng | 起源/曲风 | 2/3/4 | 4 | 0/0/0/2/2/0 | 国风英雄按玩家等级获属性；4档二选一卷轴，其中一张通向11级 | Xayah / Lee Sin / Janna（主C），Wukong（前排） |
| Heartsteel | 起源/曲风 | 1/3/5/7 | 7 | 2/1/1/2/1/0 | 成员给全队加成；3/5档选“本命”强化技能，7档本命加成+140% | Yone / Aphelios / Alune（主C），Sett / K'Sante（前排） |
| Hitmaker | 职业/定位 | 2/4 | 6 | 0/2/1/2/1/0 | 制作人+12% AD，装备最多者成为“大牌”额外+AD | Jinx / Xayah / Miss Fortune（主C），Senna（副C） |
| Hyperpop | 起源/曲风 | 2/3/4/5 | 5 | 2/2/0/0/1/0 | 加生命/攻速；战后按星级产热度并解锁奖励 | Teemo（主C），Ziggs / Tristana（过渡），Kobuko / Lulu（辅助） |
| Illbeats | 起源/曲风 | 2/3/4 | 4 | 0/1/2/1/0/0 | 打开混音台分配分贝，按混音获属性，全队获50% | Yuumi / Draven（主C），Braum / Illaoi（前排） |
| Ionic Spark | 起源/曲风 | 3/5/7/10 | 10 | 2/2/2/3/1/0 | 每4秒粉丝送礼，成员+生命；7档每2场战斗给金币+消耗品 | Gwen / Jinx / Aurora（主C），Shyvana（前排） |
| Jazz | 起源/曲风 | 2/3/4 | 4 | 0/1/2/0/0/1 | 每有1个激活的非独特羁绊，全队+生命与伤害增幅 | Smeech（主C），Bard（副C），Lucian / Galio（过渡） |
| Juggernaut | 职业/定位 | 2/4/6 | 9 | 2/2/2/2/1/0 | 主宰获耐久，按已损失生命提高 | Vi / Yorick（主C/前排），Ekko / Zac（前排） |
| K/DA | 起源/曲风 | 3/5/7/10/13/15/21 | 8 | 2/1/2/2/1/0 | 按总星级发布新歌，开场及8秒后获加成；3/5/7/10/13/15/21 七档 | Ahri / Akali（主C），Kai'Sa（副C），Leona / Gragas（前排） |
| Manager | 职业/定位 | 2/3/4 | 3 | 0/0/0/2/1/0 | 获得聚光灯格，站格友军开场及每5秒获加成；4档掉1金 | Leona / Dr. Mundo（前排），Alune（副C） |
| Pentakill | 起源/曲风 | 3/5/7（7档两变体） | 7 | 2/1/1/2/1/0 | 成员+AD/AP，率先低于10%血的敌人被处决并召唤食尸鬼 | Yorick / Mordekaiser / Kayle（主C），Viego（副C） |
| Prodigy | 职业/定位 | 2/3/4/5 | 6 | 1/1/2/1/1/0 | 全队+1回蓝，天才更多；5档最低血友军获天才伤害10%治疗 | Malzahar / Alune / Janna（主C），Lux（副C） |
| R&B | 起源/曲风 | 1/2 | 2 | 0/0/0/1/1/0 | 1档全队受技能伤害-6%；2档梅尔与芮尔灵魂链接 | Mel（主C）+ Rell（前排/辅助）双人组 |
| Renegade | 职业/定位 | 2/3/4/5 | 6 | 0/2/1/2/1/0 | 非主流获精准/暴击率/暴击伤害；5档+10%耐久 | Aurora / Graves / Pyke（主C），Qiyana（经济/过渡） |
| Rock | 起源/曲风 | 3/4/5/7 | 7 | 2/1/1/2/1/0 | 3档召唤地狱偶；4档回血；5档施放直线轰击；7档每3秒放电 | Locke / Vayne / Pyke（主C），Swain（前排），地狱偶为共享终端 |
| Slayer | 职业/定位 | 2/4/6 | 8 | 2/1/2/2/0/1 | 获攻速与全能吸血，按已损失生命最多+100% | Yone / Yasuo / Smeech / Briar（主C） |
| Swiftstriker | 职业/定位 | 2/3/4/5 | 8 | 2/2/1/2/1/0 | 全队+10%攻速；成员每2秒叠攻速最多5层 | Zeri / Kayle / Locke（主C），Yunara / Ziggs（过渡） |
| Trickshot | 职业/定位 | 2/3/4 | 6 | 1/1/2/1/1/0 | 普攻/技能弹射，每次弹射按上次伤害百分比 | Twisted Fate / Vayne / Kai'Sa（主C），Draven（副C） |
| True Damage | 起源/曲风 | 3/5（A面）+ 3/5（B面） | 6 | 1/1/2/1/1/0 | A面赢/B面输攒 Bling，每4回合选择兑现或继续；3/5档加成与 Bling 规则不同 | Akali(TD) / Yasuo（主C），Senna（副C），Qiyana（经济） |

### 3.3 羁绊→覆盖棋子（全部 47 个中的 27 个常规）

| 羁绊 | 覆盖棋子（数字为费用，U=可解锁） |
|---|---|
| Arcanist（7） | 吉格斯 1, 佐伊 1, 安妮 2, 卡尔萨斯 2, 斯维因 3, 梅尔 4, 弗拉基米尔(U) 5 |
| Beach Pop（8） | 塔里克 1, 佐伊 1, 雷克顿 2, 艾希(U) 2, 辛德拉(U) 3, 格雷福斯 4, 扎克(U) 4, 塔莉亚(U) 5 |
| Bodyguard（7） | 凯南 1, 莉莉娅 1, 贾克斯 2, 内瑟斯(U) 2, 奎桑提 3, 提伯斯(U) 3, 蕾欧娜 4 |
| Choreographer（8） | 璐璐(U) 2, 烈娜塔(U) 2, 辛德拉(U) 3, 佛耶戈 3, 阿狸 4, 盖伦 4, 奈德丽 5, 洛(U) 7 |
| Classical（7） | 卡特琳娜 1, 内瑟斯(U) 2, 烈娜塔(U) 2, 莎弥拉(U) 2, 烬 4, 锤石(U) 4, 弗拉基米尔(U) 5 |
| EDM（2） | 贾克斯 2, 蔚 5 |
| Encore（7） | 妮蔻 1, 韦鲁斯 1, 伊泽瑞尔 2, 卢锡安 2, 烬 4, 悠米 4, 塔莉亚(U) 5 |
| Frontman（10） | 伊莉丝 1, 瑟提 1, 可酷伯(U) 1, 俄洛伊 2, 雷克顿 2, 斯维因 3, 加里奥(U) 3, 希瓦娜 4, 锤石(U) 4, 努努和威朗普 5 |
| Gu Feng（4） | 孙悟空(U) 4, 霞 4, 迦娜(U) 5, 李青(U) 5 |
| Heartsteel（7） | 凯隐 1, 瑟提 1, 伊泽瑞尔 2, 奎桑提 3, 阿露涅(U) 4, 永恩 4, 厄斐琉斯(U) 5 |
| Hitmaker（6） | 卢锡安 2, 崔丝塔娜(U) 2, 赛娜 3, 金克丝(U) 4, 霞 4, 厄运小姐 5 |
| Hyperpop（5） | 可酷伯(U) 1, 吉格斯 1, 璐璐(U) 2, 崔丝塔娜(U) 2, 提莫(U) 5 |
| Illbeats（4） | 俄洛伊 2, 布隆 3, 德莱文 3, 悠米 4 |
| Ionic Spark（10） | 伊莉丝 1, 芸阿娜 1, 安妮 2, 拉克丝 2, 贝蕾亚 3, 提伯斯(U) 3, 阿萝拉 4, 希瓦娜 4, 金克丝(U) 4, 格温(U) 5 |
| Jazz（4） | 卢锡安 2, 巴德 3, 加里奥(U) 3, 斯米奇(U) 7 |
| Juggernaut（9） | 奥拉夫 1, 塔里克 1, 安妮 2, 古拉加斯 2, 布隆 3, 艾克 3, 扎克(U) 4, 约里克 4, 蔚 5 |
| K/DA（8） | 莉莉娅 1, 妮蔻 1, 古拉加斯 2, 卡莎 3, 伊芙琳(U) 3, 阿狸 4, 蕾欧娜 4, 阿卡丽(K/DA)(U) 5 |
| Manager（3） | 蕾欧娜 4, 阿露涅(U) 4, 蒙多医生 5 |
| Pentakill（7） | 纳尔 1, 奥拉夫 1, 卡尔萨斯 2, 佛耶戈 3, 凯尔(U) 4, 约里克 4, 莫德凯撒(U) 5 |
| Prodigy（6） | 妮蔻 1, 拉克丝 2, 艾克 3, 玛尔扎哈 3, 阿露涅(U) 4, 迦娜(U) 5 |
| R&B（2） | 梅尔 4, 芮尔 5 |
| Renegade（6） | 奇亚娜 2, 莎弥拉(U) 2, 伊芙琳(U) 3, 阿萝拉 4, 格雷福斯 4, 派克(U) 5 |
| Rock（7） | 奥拉夫 1, 韦鲁斯 1, 卡蜜尔 2, 斯维因 3, 洛克 4, 薇恩(U) 4, 派克(U) 5 |
| Slayer（8） | 卡特琳娜 1, 凯隐 1, 卡蜜尔 2, 贝蕾亚 3, 佛耶戈 3, 亚索(U) 4, 永恩 4, 斯米奇(U) 7 |
| Swiftstriker（8） | 芸阿娜 1, 吉格斯 1, 贾克斯 2, 艾希(U) 2, 巴德 3, 洛克 4, 凯尔(U) 4, 泽莉 5 |
| Trickshot（6） | 纳尔 1, 莎弥拉(U) 2, 德莱文 3, 卡莎 3, 薇恩(U) 4, 崔斯特 5 |
| True Damage（6） | 凯南 1, 奇亚娜 2, 艾克 3, 赛娜 3, 亚索(U) 4, 阿卡丽(真实伤害)(U) 5 |

### 3.4 20 个独特羁绊（单棋/动态）

| 独特羁绊 | 档位 | 绑定棋子 | 效果一句话 |
|---|---|---|---|
| 8-Bit | 1 | 厄运小姐 5费 | 记录全队伤害（厄运小姐三倍），破高分得奖励 |
| Beat Master | 1 | 芮尔 5费 | 50%血时芮尔上马1.5秒回满；骑乘时最大法力-45，每3次攻击按双抗造成直线魔伤 |
| Boy Band | 1 | 洛 7费 | 洛带2/2/9个可放置分身（50%生命/30%伤害/复制成装、光明、纹章） |
| Collab | 3/5 | 娑娜 7费 | 每局随机一组5–6名英雄获得 Collab；受伤/造成伤害8次后获灵感加AD/AP，每7次灵感给复制；3/5档12%/25% AD/AP；娑娜始终拥有 |
| Composer | 1 | 玛尔扎哈 3费 | 商店可出神秘乐器（每稀有度1件）；每持1件全队+3% AP（玛尔扎哈双倍）；6万伤害+集齐5件解锁纳什男爵 |
| Country | 1 | 阿利斯塔 4费 | 最强阿利斯塔额外生命>450时获15%耐久 |
| Disco | 1 | 努努和威朗普 5费 | 全队每秒回0.8%最大生命；施放5次进入迪斯科狂热，全队+125%攻速 |
| Emo | 1 | 阿木木 3费 | 阿木木开场无邻格友军时+25/40/55双抗 |
| Freestyle | 1 | 阿卡丽(真实伤害) 5费 | 真实伤害阿卡丽在唱片两面有不同被动：A面产金/B面回玩家生命 |
| Goth | 1 | 泽莉 5费 | 最强泽莉每场首次伤害敌人时，吸血蝠偷取其8%攻击力并带回 |
| Hype Man | 1 | 提莫 5费 | 高能流行英雄造成或受到2500伤害时额外储存1点热度 |
| Indie | 1 | 萨勒芬妮 2费 | 战后萨勒芬妮吸引新粉丝给随机英雄；3星英雄成为新星升级技能并给订阅奖励；4个3星后成为巨星 |
| Mariachi | 1 | 奈德丽 5费 | 奈德丽75%血以上变美洲狮用扑击派对，否则用生命之舞；低于50%血跳开变回人形 |
| Melodic Heart | 1 | 格温 5费 | 前12秒最强格温被迷雾包围不可被攻击选中；雾内友军+10%耐久 |
| One Monster Band | 1 | 纳什男爵 7费 | 纳什男爵占2人口且免控；首次施放后窃取全体敌人5%/5%/30% AD/AP/攻速/暴击 |
| Producer | 1 | 娑娜 7费 | 上场娑娜时选一支乐队获得其羁绊；娑娜将额外AD/攻速转为AP |
| Record Mogul | 1 | 蒙多医生 5费 | 获得唱片合约并每4回合再得一份；签约英雄+5%伤害增幅，击杀给蒙多+25永久生命；出售/归队返还合约 |
| Synthwave | 1 | 盖伦 4费 | 35%血时获4秒护盾，值等于本场战斗已获治疗/护盾的40% |
| Tango | 1 | 崔斯特 5费 | 崔斯特标记最近友军为探戈舞伴，+15%攻速，其伤害造成1%灼烧+33%重伤3秒 |
| Windblessed | 1 | 迦娜 5费 | 开场最强迦娜放向前龙卷风，击飞路径敌人1.25/1.75/99秒 |

### 3.5 档位结构与特殊机制

- **档位分布（27 常规，合计 91 个档位行）**：`2/4/6` 6 个（Arcanist、Bodyguard、Classical、Frontman、Juggernaut、Slayer）；`2/3/4` 5 个（Gu Feng、Illbeats、Jazz、Manager、Trickshot）；`2/3/4/5` 5 个（Choreographer、Hyperpop、Prodigy、Renegade、Swiftstriker）；`2/4` 2 个（Encore、Hitmaker）；单档 2 的 1 个（EDM）；其余各 1 个：R&B `1/2`、Heartsteel `1/3/5/7`、Rock `3/4/5/7`、Beach Pop `3/5/7`、Ionic Spark `3/5/7/10`、Pentakill `3/5/7`（7 档两变体）、K/DA `3/5/7/10/13/15/21`（7 档）与 True Damage（A/B 两面各自 `3/5`）。20 个独特羁绊共 21 个档位行（19×1 + Collab 3/5）。最复杂档位是 K/DA 的 7 档（最高 21★ 升 4 星），最少是 EDM 单档。
- **5 费/特殊机制羁绊**：Heartsteel（Bias 本命强化，1/3/5/7）；K/DA（7 档按总星级发歌，21★ 升 4 星）；True Damage（A 面赢/B 面输攒 Bling，每 4 回合兑现或继续，附棱彩任务）；Classical（“沉醉”目标，6 档 15% 概率加入备战席）；Rock（召唤地狱偶，3/4/5/7 成长）；Illbeats（混音台分贝分配）；Hyperpop（热度条奖励）；Manager（聚光灯格）；Beach Pop（可放置乐器）；Gu Feng（卷轴与 11 级路径）；Jazz（按激活羁绊数加成）；R&B（梅尔/芮尔灵魂链接）。
- **棱彩羁绊任务**：Heartsteel、K/DA、Pentakill、True Damage、Ionic Spark 五个大团的棱彩档**不能靠纹章堆出来**，只能通过专属棱彩强化符文“Prismatic Tour”完成任务开启（19.1 官方；19.2 调整了触发条件）。

---

## 4. 棋子（Champions）

### 4.1 总览与定位统计

- 94 棋：费用 15/18/16/22/19/4（1/2/3/4/5/7）；可解锁 36（38.3%）；4 个 7 费全需解锁且各有特殊机制（Baron 占 2 人口、Rakan 带分身、Smeech 给纹章、Sona 选羁绊）。
- 游戏定位（tft.ninja role）分布：

| 定位（英文原字段） | 中文 | 数量 |
|---|---|---:|
| Magic Tank | 魔法坦克 | 22 |
| Magic Caster | 魔法术师（法核） | 17 |
| Attack Fighter | 物理战士 | 11 |
| Attack Caster | 物理术师（物理技能核） | 10 |
| Magic Fighter | 魔法战士 | 8 |
| Attack Tank | 物理坦克 | 7 |
| Attack Marksman | 物理射手 | 6 |
| Magic Marksman | 魔法射手 | 4 |
| Attack Assassin | 物理刺客 | 2 |
| Attack Specialist | 物理专家 | 2 |
| Magic Assassin | 魔法刺客 | 2 |
| Magic Specialist | 魔法专家 | 2 |
| Hybrid Specialist | 混伤专家 | 1 |
| **合计** | | **94** |

- 功能归纳：纯坦克 29（魔坦 22+物坦 7）；其余 65 名为输出/功能/辅助混合定位（其中不少坦克也能副 C，如 Shyvana、Yorick、Vi）。纯辅助/经济/特殊定位没有独立字段，按技能与羁绊人工标注在 §4.2 的“功能标签”，重点功能棋见 §4.3。

### 4.2 全棋子清单（按费用；中文名参考第三方汉化，国服译名以官方为准）

#### 1 费（15）

| 棋（中/英） | 费 | 羁绊 | 游戏定位 / 功能标签 | 技能一句话（中文概述） | 解锁 |
|---|---:|---|---|---|---|
| 伊莉丝 / Elise | 1 | Ionic Spark, Frontman | Magic Tank / 坦克/控制 | 变蜘蛛回血，蛛网眩晕首个命中敌人；后续施放回血并再次眩晕 | 常驻 |
| 纳尔 / Gnar | 1 | Pentakill, Trickshot | Hybrid Specialist / 副C | 被动每3次攻击掷石造成物理伤害，并永久叠加攻速 | 常驻 |
| 卡特琳娜 / Katarina | 1 | Classical, Slayer | Magic Fighter / 副C | 旋斩周围再处决目标，命中敌人被“沉醉”为古典乐供能 | 常驻 |
| 凯隐 / Kayn | 1 | Heartsteel, Slayer | Attack Fighter / 副C | 冲刺横斩；心之钢升级后70%血变身影流刺客，短暂不可选中并增伤 | 常驻 |
| 凯南 / Kennen | 1 | True Damage, Bodyguard | Magic Tank / 坦克 | 被动减伤并每秒电击邻格敌人 | 常驻 |
| 莉莉娅 / Lillia | 1 | K/DA, Bodyguard | Magic Tank / 坦克/辅助 | 回血并打击目标周围敌人，附加10%弱化 | 常驻 |
| 妮蔻 / Neeko | 1 | K/DA, Encore, Prodigy | Magic Caster / 副C | 向目标丢3条彩带；击杀永久+1%法强 | 常驻 |
| 奥拉夫 / Olaf | 1 | Pentakill, Rock, Juggernaut | Attack Tank / 坦克/战士 | 攻击回血；阵亡后满血复活并持续流失生命换100%攻速 | 常驻 |
| 瑟提 / Sett | 1 | Heartsteel, Frontman | Attack Tank / 坦克 | 额外30%生命；主动回血并两拳按最大生命打伤害；心之钢强化回血 | 常驻 |
| 塔里克 / Taric | 1 | Beach Pop, Juggernaut | Magic Tank / 坦克/辅助 | 给自身和附近一名受伤友军护盾 | 常驻 |
| 可酷伯 / Kobuko | 1 | Hyperpop, Frontman | Magic Tank / 坦克 | 生命按高能流行热度加成；开大8秒持续回血 | 可解锁 |
| 韦鲁斯 / Varus | 1 | Rock, Encore | Attack Caster / 副C | 箭雨打目标及邻格并20%减速 | 常驻 |
| 芸阿娜 / Yunara | 1 | Ionic Spark, Swiftstriker | Attack Marksman / 副C | 本场战斗攻击额外发射一颗法球 | 常驻 |
| 吉格斯 / Ziggs | 1 | Hyperpop, Arcanist, Swiftstriker | Magic Marksman / 副C | 普攻附带魔伤；炸弹打目标及邻格 | 常驻 |
| 佐伊 / Zoe | 1 | Beach Pop, Arcanist | Magic Caster / 副C | 板球反弹打最远敌人，击杀溢出伤害弹射 | 常驻 |

#### 2 费（18）

| 棋（中/英） | 费 | 羁绊 | 游戏定位 / 功能标签 | 技能一句话（中文概述） | 解锁 |
|---|---:|---|---|---|---|
| 安妮 / Annie | 2 | Ionic Spark, Arcanist, Juggernaut | Magic Tank / 坦克 | 获得护盾并喷火，附加1%灼烧+33%重伤 | 常驻 |
| 卡蜜尔 / Camille | 2 | Rock, Slayer | Attack Fighter / 副C | 目标阵亡钩索转火；主动横扫锥形范围 | 常驻 |
| 伊泽瑞尔 / Ezreal | 2 | Heartsteel, Encore | Attack Caster / 副C | 两段飞弹标记引爆；心之钢强化增伤并扩大范围 | 常驻 |
| 古拉加斯 / Gragas | 2 | K/DA, Juggernaut | Magic Tank / 坦克 | 5秒狂暴每秒回血，攻击附带最大生命魔伤；3星K/DA友军加成 | 常驻 |
| 俄洛伊 / Illaoi | 2 | Illbeats, Frontman | Magic Tank / 坦克/经济 | 回血+直线伤害；按金币获名望，175名望后每次施放掉1金币 | 常驻 |
| 贾克斯 / Jax | 2 | EDM, Bodyguard, Swiftstriker | Magic Fighter / 副C | 猛击回血并叠攻速；EDM升级发射2道光束 | 常驻 |
| 卡尔萨斯 / Karthus | 2 | Pentakill, Arcanist | Magic Caster / 主C/副C | 延迟对目标造成高额魔伤，击杀则以70%效果重放 | 常驻 |
| 卢锡安 / Lucian | 2 | Jazz, Hitmaker, Encore | Attack Caster / 副C | 冲刺并连射两发 | 常驻 |
| 拉克丝 / Lux | 2 | Ionic Spark, Prodigy | Magic Caster / 副C | 棱镜光束打目标并弹射另一敌人；击杀回蓝 | 常驻 |
| 奇亚娜 / Qiyana | 2 | True Damage, Renegade | Attack Fighter / 副C/经济 | 戒指随机变色（增伤/回血/回蓝/掉1金币），冲刺斩击 | 常驻 |
| 雷克顿 / Renekton | 2 | Beach Pop, Frontman | Attack Tank / 坦克 | 变大加最大生命并旋转造成范围物理伤害 | 常驻 |
| 艾希 / Ashe | 2 | Beach Pop, Swiftstriker | Attack Marksman / 副C | 接下来6次攻击获得攻速并改为连射3支箭矢 | 可解锁 |
| 璐璐 / Lulu | 2 | Hyperpop, Choreographer | Magic Caster / 辅助/控制 | 轮换：给友军攻速+攻击附伤或增加生命；期间灼烧邻格敌人 | 可解锁 |
| 内瑟斯 / Nasus | 2 | Classical, Bodyguard | Magic Tank / 坦克/辅助 | 2格领域持续回血，敌方受伤并被“沉醉”（生命低于内瑟斯时） | 可解锁 |
| 烈娜塔 / Renata Glasc | 2 | Classical, Choreographer | Magic Caster / 副C | 音乐棒施加毒素持续伤害并“沉醉”（低星敌人更久） | 可解锁 |
| 莎弥拉 / Samira | 2 | Classical, Renegade, Trickshot | Attack Caster / 副C | 暴击使敌人“沉醉”；主动连射10发 | 可解锁 |
| 萨勒芬妮 / Seraphine | 2 | Indie | Magic Caster / 辅助/经济 | 持续伤害；“独立音乐人”战后给随机英雄，3星晋升后获得额外效果 | 可解锁 |
| 崔丝塔娜 / Tristana | 2 | Hyperpop, Hitmaker | Attack Caster / 副C | 向3名邻近敌人投弹并引爆，末次爆炸更高 | 可解锁 |

#### 3 费（16）

| 棋（中/英） | 费 | 羁绊 | 游戏定位 / 功能标签 | 技能一句话（中文概述） | 解锁 |
|---|---:|---|---|---|---|
| 阿木木 / Amumu | 3 | Emo | Magic Tank / 坦克/控制 | 回血，绷带打4名敌人并眩晕 | 常驻 |
| 巴德 / Bard | 3 | Jazz, Swiftstriker | Magic Marksman / 副C/经济 | 携带旅者号角（施法产经验、攻击回蓝）；主动音波伤害 | 常驻 |
| 布隆 / Braum | 3 | Illbeats, Juggernaut | Magic Tank / 坦克/控制 | 护盾后砸地眩晕邻格敌人 | 常驻 |
| 贝蕾亚 / Briar | 3 | Ionic Spark, Slayer | Attack Assassin / 主C/刺客 | 回血并踢向最远敌人冲刺，随后3次强化斩击 | 常驻 |
| 德莱文 / Draven | 3 | Illbeats, Trickshot | Attack Caster / 副C | 掷出旋转唱片留下持续范围伤害漩涡 | 常驻 |
| 艾克 / Ekko | 3 | True Damage, Juggernaut, Prodigy | Magic Tank / 坦克 | 被动回溯35%受伤；主动回血并敲击目标 | 常驻 |
| 奎桑提 / K'Sante | 3 | Heartsteel, Bodyguard | Attack Tank / 坦克/控制 | 护盾冲刺推开并眩晕，随后砸击+嘲讽；心之钢升级加双抗 | 常驻 |
| 卡莎 / Kai'Sa | 3 | K/DA, Trickshot | Attack Marksman / 主C/副C | 每3次攻击发射3枚导弹；主动永久叠攻速 | 常驻 |
| 玛尔扎哈 / Malzahar | 3 | Composer, Prodigy | Magic Caster / 副C/特殊 | 持续光束4次爆裂并减魔抗；作曲家：商店可出乐器，集齐5件+伤害解锁纳什男爵 | 常驻 |
| 赛娜 / Senna | 3 | True Damage, Hitmaker | Attack Caster / 副C | 标记目标，引爆标记/击杀叠伤害增幅 | 常驻 |
| 斯维因 / Swain | 3 | Rock, Arcanist, Frontman | Magic Tank / 坦克/副C | 恶魔形态加生命并每秒灼烧邻格，后续施放回血增伤 | 常驻 |
| 伊芙琳 / Evelynn | 3 | K/DA, Renegade | Magic Fighter / 主C/刺客 | 开局传后并隐身（不可被攻击+耐久）；主动伤害并无视35%魔抗 | 可解锁 |
| 加里奥 / Galio | 3 | Jazz, Frontman | Magic Tank / 坦克/控制 | 护盾并眩晕本回合伤害最高的敌人 | 可解锁 |
| 辛德拉 / Syndra | 3 | Beach Pop, Choreographer | Magic Caster / 主C/副C | 排球打目标并弹向其后装备最少的敌人 | 可解锁 |
| 提伯斯 / Tibbers | 3 | Ionic Spark, Bodyguard | Attack Tank / 坦克 | 低血或安妮阵亡后狂暴加生命/攻击/攻速；主动护盾 | 可解锁 |
| 佛耶戈 / Viego | 3 | Pentakill, Choreographer, Slayer | Attack Fighter / 主C/副C | 目标周围召唤10把剑穿刺；每8次击杀永久+1剑 | 常驻 |

#### 4 费（22）

| 棋（中/英） | 费 | 羁绊 | 游戏定位 / 功能标签 | 技能一句话（中文概述） | 解锁 |
|---|---:|---|---|---|---|
| 阿狸 / Ahri | 4 | K/DA, Choreographer | Magic Caster / 主C | 开局6团狐火（施法+2，上限14），主动全部发射；进入流转后改为心形高伤并分摊狐火 | 常驻 |
| 阿萝拉 / Aurora | 4 | Ionic Spark, Renegade | Magic Caster / 主C/副C | 闪现后光束贯穿最佳直线，打2名最高生命敌人及范围 | 常驻 |
| 盖伦 / Garen | 4 | Synthwave, Choreographer | Attack Tank / 坦克/副C | 回血并射冲击波造成伤害与10%弱化；合成器浪潮低血护盾 | 常驻 |
| 格雷福斯 / Graves | 4 | Beach Pop, Renegade | Attack Fighter / 主C | 下2次攻击极速冲刺并打5发霰弹锥形；击杀追加一次 | 常驻 |
| 烬 / Jhin | 4 | Classical, Encore | Attack Specialist / 主C | 攻速转攻击；攻击召唤小提琴合奏并“沉醉”，每4次强化；循环后无限射程并穿透 | 常驻 |
| 蕾欧娜 / Leona | 4 | K/DA, Bodyguard, Manager | Magic Tank / 坦克/控制/辅助 | 护盾并召唤多道光束减魔抗 | 常驻 |
| 洛克 / Locke | 4 | Rock, Swiftstriker | Magic Assassin / 主C/刺客 | 攻击附魔伤并叠加标记；主动掷3枚灵魂钉标记后传送斩杀 | 常驻 |
| 梅尔 / Mel | 4 | R&B, Arcanist | Magic Caster / 主C | 向3名最近敌人发射导弹并叠“蓝调”，每3层增伤 | 常驻 |
| 希瓦娜 / Shyvana | 4 | Ionic Spark, Frontman | Magic Tank / 坦克/副C | 70%血变龙加生命/攻速/每3次攻击范围魔伤；主动护盾 | 常驻 |
| 阿利斯塔 / Alistar | 4 | Country | Magic Tank / 坦克/控制 | 回血，砸地击飞3格内敌人 | 可解锁 |
| 阿露涅 / Alune | 4 | Heartsteel, Manager, Prodigy | Magic Caster / 主C/副C | 聚光灯打击目标并分摊爆炸；心之钢升级连发5次 | 可解锁 |
| 金克丝 / Jinx | 4 | Ionic Spark, Hitmaker | Attack Marksman / 主C | 向附近敌人连射大量导弹 | 可解锁 |
| 凯尔 / Kayle | 4 | Pentakill, Swiftstriker | Magic Marksman / 主C | 普攻附魔伤；主动4.5秒加攻速/无限射程/每次攻击召剑，随后剑雨 | 可解锁 |
| 锤石 / Thresh | 4 | Classical, Frontman | Magic Tank / 坦克/控制 | 每6秒“沉醉”最远敌人；主动回血并抽取3名敌人最大生命 | 可解锁 |
| 薇恩 / Vayne | 4 | Rock, Trickshot | Attack Marksman / 主C | 施法/受击翻滚获短暂耐久；强化下3次攻击造成额外最大生命真伤 | 可解锁 |
| 孙悟空 / Wukong | 4 | Gu Feng | Attack Tank / 坦克/控制 | 回血并放出6个分身窃取护甲/魔抗后收回 | 可解锁 |
| 亚索 / Yasuo | 4 | True Damage, Slayer | Attack Fighter / 主C/副C | 突刺直线伤害，每3次施放击飞并砸下范围伤害 | 可解锁 |
| 扎克 / Zac | 4 | Beach Pop, Juggernaut | Magic Tank / 坦克/控制 | 蓄力获耐久并回血，随后跃击范围伤害并击飞 | 可解锁 |
| 霞 / Xayah | 4 | Gu Feng, Hitmaker | Attack Caster / 主C | 召唤30根羽毛打击目标并每次削1点护甲 | 常驻 |
| 永恩 / Yone | 4 | Heartsteel, Slayer | Attack Fighter / 主C | 技能取AD/AP较高者；多段连击后重斩；心之钢升级多打2次并无视30%护甲 | 常驻 |
| 约里克 / Yorick | 4 | Pentakill, Juggernaut | Magic Tank / 坦克/副C | 回血并创造2格持续伤害领域，末音高伤+减速 | 常驻 |
| 悠米 / Yuumi | 4 | Illbeats, Encore | Magic Caster / 副C/辅助 | 投掷唱片叠在目标头顶减魔抗，5层倾倒造成单体+分摊伤害 | 常驻 |

#### 5 费（19）

| 棋（中/英） | 费 | 羁绊 | 游戏定位 / 功能标签 | 技能一句话（中文概述） | 解锁 |
|---|---:|---|---|---|---|
| 蒙多医生 / Dr. Mundo | 5 | Record Mogul, Manager | Magic Tank / 坦克/特殊 | 3000+生命后强化；回血并持续灼烧周围；“唱片大亨”给合约使击杀永久加生命 | 常驻 |
| 厄运小姐 / Miss Fortune | 5 | 8-Bit, Hitmaker | Attack Caster / 主C | 弹球在敌人间弹射12次递减；8-Bit计分高分解锁奖励 | 常驻 |
| 奈德丽 / Nidalee | 5 | Mariachi, Choreographer | Magic Fighter / 主C/刺客 | 高血扑击连跳（越跳越痛），低血回血掷矛+散花；马里亚奇形态切换 | 常驻 |
| 努努和威朗普 / Nunu & Willump | 5 | Disco, Frontman | Magic Specialist / 坦克/副C | 迪斯科球滚动造成范围伤害，主动加速并强化球体；迪斯科团队回血/攻速爆发 | 常驻 |
| 芮尔 / Rell | 5 | R&B, Beat Master | Magic Tank / 坦克/辅助 | 护盾+3个音箱声波；半血骑乘回满，骑乘时按双抗造成范围伤害 | 常驻 |
| 崔斯特 / Twisted Fate | 5 | Tango, Trickshot | Magic Marksman / 主C/经济 | 开场按商店牌型抽牌给金币/随机英雄/神秘宝箱/皇家宝箱；主动5次高速卡牌 | 常驻 |
| 阿卡丽(K/DA) / Akali (K/DA) | 5 | K/DA | Attack Assassin / 主C/刺客 | 滑板穿越并喷漆，被涂敌人8%易伤；每3次施放点燃油漆造成巨额伤害 | 可解锁 |
| 阿卡丽(真实伤害) / Akali (True Damage) | 5 | True Damage, Freestyle | Magic Fighter / 主C | 斩杀连击（对坦克+50%）且施放不可选中，随后炸弹分摊；B面每4次击杀回玩家生命 | 可解锁 |
| 厄斐琉斯 / Aphelios | 5 | Heartsteel | Attack Marksman / 主C | 每4次攻击获得飞轮（上限15），15层后巨额AD+无限射程；主动多发弹幕+攻速 | 可解锁 |
| 格温 / Gwen | 5 | Ionic Spark, Melodic Heart | Magic Fighter / 主C/刺客 | 攻击附魔伤并冲刺；主动大剪刀直线巨额伤害，命中≤1人返还50蓝 | 可解锁 |
| 迦娜 / Janna | 5 | Windblessed, Gu Feng, Prodigy | Magic Caster / 主C/辅助/控制 | 向3名敌人发射天龙；每4次施放刮起全屏持续45秒天风；乐风仙子开场龙卷击飞 | 可解锁 |
| 李青 / Lee Sin | 5 | Gu Feng | Attack Fighter / 主C/战士 | 多段连招（龙击/旋风/天拳），后续施放连招变长，标记目标受400%真伤 | 可解锁 |
| 莫德凯撒 / Mordekaiser | 5 | Pentakill | Magic Fighter / 主C/战士 | 获40%耐久，巨爪直线伤害并拉近4名敌人；之后获全能吸血/射程/重击 | 可解锁 |
| 派克 / Pyke | 5 | Rock, Renegade | Attack Fighter / 主C/刺客 | 敌人低于10%血自动施放处决并回撤；主动X形伤害+处决 | 可解锁 |
| 塔莉亚 / Taliyah | 5 | Beach Pop, Encore | Magic Caster / 主C/控制 | 3块岩石打目标；每3次施放改为冲浪直线，按最大生命造成伤害并击飞 | 可解锁 |
| 提莫 / Teemo | 5 | Hyperpop, Hype Man | Magic Caster / 主C/特殊 | 攻击/蘑菇施加病毒，感染敌人死亡变僵尸爆炸传染；气氛大王额外储存热度 | 可解锁 |
| 弗拉基米尔 / Vladimir | 5 | Classical, Arcanist | Magic Fighter / 主C/战士 | 30%全能吸血；被减益敌人被“沉醉”；主动打3名敌人并沉醉，每5次施放落吊灯全屏伤害 | 可解锁 |
| 蔚 / Vi | 5 | EDM, Juggernaut | Attack Fighter / 主C/坦克 | 召唤2只巨拳护盾，自身+2友军护盾，对目标连砸5次及范围伤害；EDM升级多砸1次并回血 | 常驻 |
| 泽莉 / Zeri | 5 | Goth, Swiftstriker | Attack Caster / 主C | 冲刺并快速发射6道激光，无视35%护甲 | 常驻 |

#### 7 费（4）

| 棋（中/英） | 费 | 羁绊 | 游戏定位 / 功能标签 | 技能一句话（中文概述） | 解锁 |
|---|---:|---|---|---|---|
| 纳什男爵 / Baron Nashor | 7 | One Monster Band | Attack Fighter / 主C | 占2人口且免控；召唤8人乐团击飞全体并分摊巨额伤害 | 可解锁 |
| 洛 / Rakan | 7 | Boy Band, Choreographer | Magic Assassin / 主C/刺客 | 冲向敌群掷8根羽毛（可分裂）造成范围伤害并击飞；男孩乐队带2/2/9个可放置分身并复制装备 | 可解锁 |
| 斯米奇 / Smeech | 7 | Jazz, Slayer | Attack Specialist / 主C/特殊 | 普攻攒节拍，每4秒护盾+范围伤害+4连击（按节拍加成）；攒15节拍给一个未激活羁绊的纹章 | 可解锁 |
| 娑娜 / Sona | 7 | Producer, Collab | Magic Specialist / 辅助/特殊 | 不攻击，每3秒获得法力、伤害3名敌人并给2名友军护盾且免控；主动全屏分摊伤害+眩晕+全队护盾；制作人选择乐队获得其羁绊 | 可解锁 |

### 4.3 重点功能棋（经济 / 装备 / 复制 / 特殊机制）

| 类别 | 棋子 | 机制（数据事实） |
|---|---|---|
| 直接产金币/资源 | **Qiyana（2）** | 主动金色戒指：每次施放 +1 金币并随机触发另一效果 |
|  | **Illaoi（2）** | 施放按“3 + 每 10 金 +1”攒名望（上限按 70 金）；175 名望晋升，此后每次施放掉 1 金币 +15% 耐久 |
|  | **Bard（3）** | 自带旅者号角：装备者施放产经验、攻击额外回蓝 |
|  | **Twisted Fate（5）** | 开场按商店 5 张牌牌型抽牌：1/2 张同牌→金币；3 张→随机英雄；4 张→神秘宝箱；5 张→皇家宝箱；主动 5 次高速卡牌 |
|  | **Seraphine（2，U）** | 独特 Indie：战后吸引随机英雄；任意 3 星棋使她晋升 Rising Star 强化技能并给订阅奖励；4 个 3 星成 Superstar；主动持续伤害 |
|  | **Miss Fortune（5）** | 独特 8-Bit：记录全队伤害（她三倍），破高分给奖励 |
|  | **Dr. Mundo（5）** | 独特 Record Mogul：每 4 回合得唱片合约，签约英雄击杀使他 +25 永久生命，+5% 伤害增幅 |
| 装备/纹章/解锁 | **Malzahar（3，Composer）** | 商店可刷出 5 件神秘乐器（每稀有度 1 件）；每持 1 件全队 +3% AP（他双倍）；造成 60,000 伤害且集齐 5 件→解锁 Baron Nashor |
|  | **Smeech（7，U）** | 普攻攒节拍；累计 15 节拍给一个**你未激活羁绊的随机纹章**，之后需求递增 |
|  | **Gu Feng 四人（Wukong/Xayah/Janna/Lee Sin）** | 4 档选择两个卷轴之一：Scroll of Heavenly Prayer / Scroll of the Beast，其中一张开启升 11 级路径；卷轴为装备条目 |
|  | **Bard（3）** | 附带装备 Bard's Horn of the Traveler（辅助装） |
| 复制/召唤/额外单位 | **Rakan（7，U）** | Boy Band：带 2/2/9 个可放置分身，继承 50% 生命/30% 伤害并复制成装、光明、纹章 |
|  | **Baron Nashor（7，U）** | 占 2 人口、免控；召唤 8 人乐团 + Riff Herald |
|  | **Sona（7，U）** | Producer：上场时选一支乐队**获得其羁绊**；Collab：每局随机一组英雄获得 Collab，娑娜始终在组内；不攻击、周期给护盾与全屏伤害/眩晕 |
|  | **Annie（2）/ Tibbers（3，U）** | 提伯斯需“2 星安妮带 1 件装备”解锁；Annie 英雄强化“Tibbers! I Can't See the Stage”可骑乘提伯斯 |
|  | **Kobuko（1，U）/ Teemo（5，U）** | 高能流行热度体系：Kobuko 生命按 75% 热度加成；Hype Man（提莫）额外储存热度 |
| 共享/特殊机制 | **Ahri（4）/ Akali(K/DA)（5）** | K/DA 按总星级发 7 档歌；21★ 使 K/DA 成员升 4★（阿卡丽 5 费主 C） |
|  | **Qiyana/Senna/Ekko/Kennen/Yasuo/Akali(TD)** | True Damage A/B 面：A 面赢/ B 面输攒 Bling；B 面 5 档战后回 2 玩家生命 +2 XP；阿卡丽(TD) B 面每 4 击杀 +1 玩家生命 |

### 4.4 36 名可解锁弈子与条件（game files / tft.ninja）

| 费 | 可解锁弈子 | 解锁条件 |
|---:|---|---|
| 1 | 可酷伯 / Kobuko | 2-star Ziggs with 1 item |
| 2 | 艾希 / Ashe | A Beach Pop champion with 2 items. |
| 2 | 璐璐 / Lulu | Have your Hyperpop champions cast 10 times with the trait active. |
| 2 | 内瑟斯 / Nasus | Equip the required number of items to a Classical champion. |
| 2 | 烈娜塔 / Renata Glasc | Equip the required number of items to a Classical or Choreographer champion. |
| 2 | 莎弥拉 / Samira | 2 items on a Classical, Renegade, or Trickshot champion. |
| 2 | 萨勒芬妮 / Seraphine | Reroll 4 times before Stage 2 Carousel. |
| 2 | 崔丝塔娜 / Tristana | Get 5 kills with Hyperpop active. |
| 3 | 伊芙琳 / Evelynn | 3 unique K/DA or Renegade champions. |
| 3 | 加里奥 / Galio | Have the required number of Bodyguard, Juggernaut, or Frontman traits active；需等级 7 |
| 3 | 辛德拉 / Syndra | Field the required number of unique star levels of Beach Pop or Choreographer. |
| 3 | 提伯斯 / Tibbers | 2-star Annie holding 1 item. |
| 4 | 阿利斯塔 / Alistar | A Chain Vest equipped to a Caster or Marksman；需等级 7 |
| 4 | 阿露涅 / Alune | 4 unique Heartsteel or Prodigy champions；需等级 7 |
| 4 | 金克丝 / Jinx | 3 items on an Ionic Spark or Hitmaker champion；需等级 7 |
| 4 | 凯尔 / Kayle | 4 unique Pentakill or Swiftstriker champions；需等级 7 |
| 4 | 锤石 / Thresh | Enemies spend 275 seconds Captivated by Classical. |
| 4 | 薇恩 / Vayne | 5 unique star levels of Rock or Trickshot；需等级 7 |
| 4 | 孙悟空 / Wukong | Allies deal 25000 damage while fielding Xayah. |
| 4 | 亚索 / Yasuo | 6 unique star levels of True Damage or Slayer champions；需等级 7 |
| 4 | 扎克 / Zac | 5 unique Beach Pop or Juggernaut champions；需等级 7 |
| 5 | 阿卡丽(K/DA) / Akali (K/DA) | 12 unique star levels of K/DA without True Damage Akali unlocked. |
| 5 | 阿卡丽(真实伤害) / Akali (True Damage) | Earn 320 True Damage Bling without K/DA Akali unlocked. |
| 5 | 厄斐琉斯 / Aphelios | 2-star Alune or Yone. |
| 5 | 格温 / Gwen | Ionic Spark fans cheer 250 times. |
| 5 | 迦娜 / Janna | Earn 25 interest while fielding Xayah. |
| 5 | 李青 / Lee Sin | Deal 40 player damage while fielding Xayah. |
| 5 | 莫德凯撒 / Mordekaiser | 9 unique star levels of Pentakill. |
| 5 | 派克 / Pyke | Have 85 or more gold at the end of combat；需等级 7 |
| 5 | 塔莉亚 / Taliyah | A champion of each cost starts in a Beach Pop hex. |
| 5 | 提莫 / Teemo | Collect 900 Hyperpop Hype. |
| 5 | 弗拉基米尔 / Vladimir | Only 1 champion in the 2 front rows of the battlefield；需等级 8 |
| 7 | 纳什男爵 / Baron Nashor | Collect all 5 members of Baron's ensemble. Deal 60000 damage with your strongest Malzahar. |
| 7 | 洛 / Rakan | Win 4 combats in a row at Level 8+ or lose 3 combats in a row at Level 8+ |
| 7 | 斯米奇 / Smeech | Activate 9 or more non-unique traits；需等级 9 |
| 7 | 娑娜 / Sona | Collab champions are inspired 20 times during player combat；需等级 10 |

---

## 5. 装备（Items）

### 5.1 分类与数量（对齐多来源口径）

TFT 装备在数据里没有统一的 AD/AP/防御标签，而是按**获取与合成来源**分类。各站计数差异（135/139/142/143/146）主要来自是否计入战术家装备、辅助装、卷轴以及缺数据的 Hyperpop 纹章；本报告核对后的口径：

| 类别 | 数量 | 内容与备注 |
|---|---:|---|
| 基础组件 | **10** | 8 个基础属性组件 + Spatula 金铲铲 + Frying Pan 金锅锅 |
| 标准成装 | **36** | 8 个基础组件两两组合（可同名）：C(8+2−1,2)=36；对应 36 件标准成装 |
| 战术家装备 | **3** | 铲+铲=冠冕、锅+锅=盾、铲+锅=披风；+1 最大队伍规模，10% 掉 1 金 |
| 转职纹章（Emblems） | **22** | 16 件可合成（铲×8 + 锅×8）+ **6 件不可合成**（Elusive：Choreographer、Hyperpop、Jazz、Juggernaut、Manager、True Damage） |
| 神器（Artifacts） | **32** | 每件唯一效果，主要来自神器铁砧/强化/奇遇/选秀；部分站记 33（含 PBE/旧版条目） |
| 光明装备（Radiant） | **36** | 36 件标准成装逐一对应 1 件光明版（Crownguard 的光明版名为 Prismatic Crownguard）；不含纹章/战术家/神器 |
| 辅助装备（Support） | **5** | Chalice of Power、Randuin's Omen、Zeke's Herald、Zz'Rot Portal、Bard's Horn of the Traveler |
| 羁绊卷轴（Gu Feng） | **2** | Scroll of Heavenly Prayer、Scroll of the Beast（Gu Feng 4 档二选一，可装备给 Gu Feng 英雄） |
| **可装备物合计（不含辅助/卷轴）** | **139** | 10 组件 + 36 成装 + 3 战术家 + 22 纹章 + 32 神器 + 36 光明（与 PivotTFT “139 items”一致） |
| **装备条目合计（含辅助/卷轴）** | **146** | 139 + 5 + 2（与 TopMeta “146 件装备”口径一致） |

> 来源：PivotTFT Set 19 Items（139 条）、tft.ninja 装备统计 JSON（2026-12-18 抓取：36 craftable / 36 radiant / 32 artifact / 21 emblem 有统计 / 10 other）、TFTClimb 纹章速查表（patch 19.2，2026-12-15）、EmblemComp.gg（22 纹章：16 Craftable + 6 Not craftable）、TopMeta 中文（146 件）。消耗品（拆卸器、重铸器、英雄复制器、装备/神器铁砧、战利品箱等）不是可装备物，未计入。

### 5.2 基础组件与标准成装（36）

- **基础组件 10**：B.F. Sword（+AD）、Recurve Bow（+攻速）、Needlessly Large Rod（+AP）、Tear of the Goddess（+回蓝）、Chain Vest（+护甲）、Negatron Cloak（+魔抗）、Giant's Belt（+生命）、Sparring Gloves（+暴击）、Spatula、Frying Pan。
- **标准成装 36**（8 个基础组件两两合成，含同名合成；按主要用途人工粗分，数据本身无此分类）：
  - **物理/攻速向（12）**：Deathblade（剑+剑）、Infinity Edge（剑+手套）、Giant Slayer（弓+剑）、Last Whisper（弓+手套）、Kraken's Fury（弓+斗篷）、Red Buff（弓+弓）、Guinsoo's Rageblade（弓+大棒）、Striker's Flail（腰带+手套）、Sterak's Gage（剑+腰带）、Titan's Resolve（弓+锁子甲）、Edge of Night（剑+锁子甲）、Bloodthirster（剑+斗篷）。
  - **法术/技能向（9）**：Rabadon's Deathcap（大棒+大棒）、Archangel's Staff（大棒+泪）、Jeweled Gauntlet（手套+大棒）、Void Staff（弓+泪）、Morellonomicon（腰带+大棒）、Nashor's Tooth（弓+腰带）、Ionic Spark（大棒+斗篷）、Hextech Gunblade（剑+大棒）、Crownguard（大棒+锁子甲）。
  - **防御/坦克向（10）**：Warmog's Armor（腰带+腰带）、Bramble Vest（锁子甲+锁子甲）、Dragon's Claw（斗篷+斗篷）、Gargoyle Stoneplate（锁子甲+斗篷）、Sunfire Cape（锁子甲+腰带）、Evenshroud（斗篷+腰带）、Protector's Vow（锁子甲+泪）、Steadfast Heart（锁子甲+手套）、Spirit Visage（腰带+泪）、Adaptive Helm（泪+斗篷）。
  - **功能/辅助向（5）**：Blue Buff（泪+泪）、Spear of Shojin（泪+剑）、Hand of Justice（泪+手套）、Quicksilver（斗篷+手套）、Thief's Gloves（手套+手套，每回合随机 2 件消耗 3 格）。

### 5.3 转职纹章与羁绊对应（22 个）

| 组件 | + Spatula（金铲铲） | + Frying Pan（金锅锅） |
|---|---|---|
| B.F. Sword | Pentakill Emblem | Hitmaker Emblem |
| Recurve Bow | Classical Emblem | Swiftstriker Emblem |
| Needlessly Large Rod | K/DA Emblem | Arcanist Emblem |
| Tear of the Goddess | Beach Pop Emblem | Prodigy Emblem |
| Chain Vest | Heartsteel Emblem | Bodyguard Emblem |
| Negatron Cloak | Ionic Spark Emblem | Slayer Emblem |
| Giant's Belt | Illbeats Emblem | Frontman Emblem |
| Sparring Gloves | Rock Emblem | Renegade Emblem |
| Spatula | Tactician's Crown | Tactician's Cape |
| Frying Pan | Tactician's Cape | Tactician's Shield |

- **不可合成（6）**：Choreographer Emblem、Hyperpop Emblem、Jazz Emblem、Juggernaut Emblem、Manager Emblem、True Damage Emblem（只能来自强化、军械库、选秀、战利品等）。因此实物纹章 22 = 16 可合成 + 6 不可合成。
- **没有纹章的常规羁绊（5）**：EDM、Encore、Gu Feng、R&B、Trickshot（27 − 22）；独特羁绊全部没有纹章（除特殊说明外不可转职）。
- 来源：TFTClimb《TFT Emblem recipes Set 19》速查表（Patch 19.2 updated 15/12/2026）；EmblemComp.gg；Mobalytics Elusive 页。

### 5.4 神器 32 与光明 36

- **神器 32**：Gold Collector、Gambler's Blade、Mogul's Mail、Dawncore、Blighting Jewel、Lightshield Crest、Flickerblades、The Indomitable、Manazane、Titanic Hydra、Lich Bane、Infinity Force、Fishbones、Eternal Pact、Wit's End、Mittens、Hellfire Hatchet、Seeker's Armguard、Hullcrusher、Rapid Firecannon、Horizon Focus、Statikk Shiv、Aegis of Dawn、Silvermere Dawn、Death's Defiance、Aegis of Dusk、Zhonya's Paradox、Void Gauntlet、Luden's Tempest、Forbidden Idol、Talisman of Ascension、Cappa Juice。
- **光明 36**：与 5.2 的 36 件标准成装一一对应（Radiant X，Crownguard 对应 Prismatic Crownguard）；只能通过强化/光明装备箱/棱彩奖励/高阶羁绊兑现等获得，不能由组件直接合成。
- **辅助/卷轴**：Chalice of Power、Randuin's Omen、Zeke's Herald、Zz'Rot Portal、Bard's Horn of the Traveler（Bard 专属来源）；Scroll of Heavenly Prayer / Scroll of the Beast（Gu Feng 4 档选择）。辅助装与卷轴是“通用装备之外”的小类，数量少但规则特殊。

### 5.5 与“BD 简化”相关的观察

1. **TFT 装备几乎全部通用**：除纹章（给携带者 +1 羁绊）和 Gu Feng 卷轴（限 Gu Feng 英雄）外，没有“只限某棋”的专属装备；强度来自“通用装备 × 英雄技能/定位 × 羁绊”的组合。对比 EOB 财宝有 31.8% 直接点名随从，TFT 装备的通用性反而更值得学习（装备不挑棋、拿到即用，减少“抽不到核心就白板”）。
2. **组合复杂度来自 36 配方而非 36 件装备本身**：8 组件×两两组合=36 件成装，但真正需要平衡与 UI 呈现的还有 22 纹章（16 配方）+ 3 战术家 + 32 神器 + 36 光明 + 5 辅助 + 2 卷轴 = 146 条目；对独立团队，**保留 36 标准成装的配方结构（或更少组件）即可得到“每次掉组件都有选择”的核心乐趣**，神器/光明/纹章长尾可砍或压成事件/强化。
3. **纹章是“羁绊补位”而非 BD 核心**：22 纹章让每个常规羁绊都能被外挂 +1，直接抬高高等档位的可达性，也导致平衡必须为“任意棋+纹章”组合兜底（因此出现 6 个不可合成纹章、纹章 19.2 补丁说明的反复调整）。小团队若只有 8 羁绊/2 档，完全可以通过 8–9 人池自然凑出 6 人档，**v1 建议砍掉永久纹章**。
4. **光明 36 是纯重复内容**：36 件标准成装 1:1 再写一遍数值与图标，只服务后期爽感；可用“某件成装升 1 档”的通用规则/事件替代，不必建 36 个新条目。
5. **神器/支援装/卷轴是“规则例外税”**：每件都要独立脚本（如 The Indomitable 拉人、Zhonya 无敌、Mogul's Mail 叠层），EOB 的“一卡一脚本后遗症”同理；首版建议 6 件左右、每件只做 1 个可读的 modifier/trigger。

---

## 6. 符文强化（Augments）

### 6.1 总量、品质与类型

- **366 条可检索强化**（tft.ninja 按 patch 19.2 游戏文件整理，2026-12-15；页面按品质分组；与 TFTClimb 称游戏数据 383、TopMeta 列 345、GameMeca 称 363 存在口径差异，见 §9）。
- **品质**：Silver **92**（25.1%）、Gold **150**（41.0%）、Prismatic **124**（33.9%）。
- **显式类型标签**（数据中精确可数）：
  - **Emblem（纹章类）50**：Silver 2、Gold 5、Prismatic 43（含 22 羁绊 × Circlet/Crown 共 44 个左右，以及随机纹章/纹章相关通用强化）。
  - **Trait（羁绊专属类）28**：Gold 17、Prismatic 11（其中 5 大团 Prismatic Tour 任务各 2 个版本 + Rock/Heartsteel/K/DA/Manager/Jazz/Choreographer/Swiftstriker/Hyperpop/Renegade/Beach Pop/Pain into Passion 等）。
  - **Hero（英雄专属类）7**：Silver 5、Gold 2、**无 Prismatic**；全部只在 2-1 出现（Mobalytics）。
  - 无这 3 个标签的通用强化 **281**（76.8%）。
- **点名英雄的强化**：描述中出现至少一个 Set 19 英雄名的强化 **60/366 = 16.4%**（Silver 5、Gold 20、Prismatic 36）；其中无标签但明确点名/服务特定英雄的 3 条：`100% Chance of Slay`（Kai'Sa/Evelynn，19.2 新增）、`Immortalized in Theater`（Katarina/Renata Glasc）、`The Immortal Journey`（Xayah）。
- **显式专属（Hero/Trait/Emblem）+ 3 条点名 = 88/366 = 24.0%**；其余约 3/4 是通用经济/战斗/装备强化。
- **按描述关键词的主类型近似**（单标签，规则：Hero > Trait > Emblem > 经济/特殊 > 装备 > 战斗/属性；Multi-label 会重叠，仅作量级参考）：

| 主类型（近似） | Silver | Gold | Prismatic | 合计 | 占比 |
|---|---:|---:|---:|---:|---:|
| 经济/特殊（金币/XP/刷新/骰子/宝箱/商店等） | 39 | 66 | 33 | **138** | 37.7% |
| 战斗/属性（伤害/攻速/双抗/回复/护盾等） | 26 | 35 | 19 | **80** | 21.9% |
| 装备/组件/神器/消耗品 | 20 | 24 | 18 | **62** | 16.9% |
| Emblem 纹章 | 2 | 5 | 43 | **50** | 13.7% |
| Trait 羁绊专属 | 0 | 17 | 11 | **28** | 7.7% |
| Hero 英雄专属 | 5 | 2 | 0 | **7** | 1.9% |
| 其他点名英雄（无标签） | 0 | 1 | 0 | **1** | 0.3% |
| **合计** | **92** | **150** | **124** | **366** | **100%** |

### 6.2 全部 7 条英雄专属强化

- **Axe Crescendo**（Silver，Olaf）：Gain an Olaf. Your strongest Olaf becomes a ranged Attack Marksman with a single target Ability that gets stronger with each cast.
- **Bite Marks**（Silver，Elise）：Gain an Elise. Your strongest Elise becomes a Magic Assassin with a bite that she recasts on low Health enemies on kill.
- **Dancin' n' Prancin'**（Silver，Lillia）：Gain a Lillia. Your strongest Lillia becomes a Magic Fighter that prances around the board and deals stacking magic damage over time.
- **He's Electric**（Silver，Kennen）：Gain a Kennen. Your strongest Kennen becomes a Magic Assassin who permanently adds True Damage to his Ability on kills.
- **Punch Line**（Silver，Sett）：Gain a Sett. Your strongest Sett becomes an Attack Fighter with a punch that can execute enemies, making them fly away.
- **Lifeguard on Duty**（Gold，Renekton）：Gain a Renekton. Your strongest Renekton becomes an Attack Fighter who starts combat sunbathing, diving into action when an ally is in danger.
- **Tibbers! I Can't See the Stage**（Gold，Annie）：Gain an Annie and unlock Tibbers. Your strongest Annie becomes a Magic Caster that leaps onto your strongest Tibbers at the start of combat.

### 6.3 28 条羁绊专属强化（按羁绊归组）

- **Beach Pop**（1）：Unearthed Treasure（P）
- **Choreographer**（1）：Dance Party（G）
- **Heartsteel**（4）：Big Solo（G）、Small Squad（G）、Heartsteel Prismatic Tour（P）、Heartsteel Prismatic Tour+（P）
- **Hyperpop**（1）：reroll.exe（G）
- **Ionic Spark**（5）：Forever Burning Brighter（G）、Light up the Sky（G）、Our Hearts Aligned（G）、Ionic Spark Prismatic Tour（P）、Ionic Spark Prismatic Tour+（P）
- **Jazz**（1）：Dig on This（G）
- **K/DA**（4）：Running Wild（G）、Star Power（G）、K/DA Prismatic Tour（P）、K/DA Prismatic Tour+（P）
- **Manager**（2）：Stakeholder Management（G）、Stakeholder Management+（G）
- **Pentakill**（3）：Gathering Storm（G）、Pentakill Prismatic Tour（P）、Pentakill Prismatic Tour+（P）
- **Renegade**（1）：High Rolling（G）
- **Rock**（2）：Deathbringer（G）、Rock All Nite（G）
- **Swiftstriker**（1）：Death by a Thousand Cuts（G）
- **True Damage**（2）：Pain into Passion（P）、True Damage Prismatic Tour（P）

### 6.4 50 条纹章类强化

- 22 个羁绊的 Circlet（头环，Silver/Gold 档位通常给纹章+组件+1 棋）与 Crown（王冠，给纹章+成装+1–2 棋），共 44 个左右；其余为随机纹章/纹章经济/羁绊数相关（Branching Out、Branching Out+、Flexible、Hard Commit、Legion Of Threes、Star of the Show、Tactician's Kitchen、The Trait Tree、The Trait Tree+、Trait Ladder、We Stick Together、Backline Blueprint、Frontline Foundation、Spreading Roots、Spreading Roots+、Management Track、Management Track+ 等）。品质以 Prismatic 为主（43/50）。

### 6.5 抽样一览（覆盖品质与类型，中文为概述）

| 品质 | 强化 | 类型 | 一句话效果（中文概述） |
|---|---|---|---|
| Silver | 3/4 Time | 经济/进度 | 立即+3金/3玩家生命/3刷新，4回合后随机3费英雄 |
| Silver | Backup Bows | 装备/延迟 | 给反曲弓；全队攻击1000次后再给2把 |
| Silver | Branching Out | 纹章 | 获得1个随机纹章（+ 强化版再给重铸器） |
| Silver | Celestial Blessing | 战斗/续航 | 全队+12%全能吸血，溢出治疗转最多200护盾 |
| Silver | Component Buffet | 装备 | 每应得组件改为4选1组件铁砧，并先给1个随机组件 |
| Silver | Knowledge Download | 经济 | 立即+20经验 |
| Silver | Late Game Specialist | 经济/等级 | 达到9级时+27金币 |
| Silver | Makeshift Armor | 战斗 | 无装备英雄+30护甲/魔抗 |
| Silver | One Twos Three | 经济/棋子 | 2个1费+2个2费+1个3费英雄 |
| Silver | Verticality | 战斗/羁绊 | 每有1名共享羁绊的友军，+1% AD/AP与+1.5双抗 |
| Silver | Axe Crescendo（英雄） | 英雄专属 | 给奥拉夫；最强奥拉夫转远程物理射手，单体技能每次施放变强 |
| Silver | Bite Marks（英雄） | 英雄专属 | 给伊莉丝；最强伊莉丝转法术刺客，击杀后对低血敌人再施放啃咬 |
| Gold | Advanced Loan | 经济 | +24金币，但下一个强化低一档 |
| Gold | Birthday Reunion | 经济/成长 | 随机2星2费；6级给组件；9级给随机2星5费 |
| Gold | Calculated Loss | 经济 | 战斗失败后+2金币并获1次免费刷新 |
| Gold | Cybernetic Implants | 装备/战斗 | 带装英雄+100生命/15% AD，并给暴风大剑 |
| Gold | Double Trouble | 战斗 | 场上恰好2个同名英雄时两者+30% AD/AP/双抗；3星后送2星复制 |
| Gold | Gilded Steel | 经济/战斗 | 给2个5费；场上有5费时1–4费英雄+8%耐久 |
| Gold | Jeweled Lotus | 战斗/暴击 | 全队+15%暴击且技能可暴击；额外精准转10%暴伤 |
| Gold | Portable Forge | 装备/神器 | 4选1获得1件神器 |
| Gold | Lifeguard on Duty（英雄） | 英雄专属 | 给雷克顿；最强雷克顿转物理战士，开场晒太阳、队友危险时进场 |
| Prismatic | Arcanist Crown | 纹章/装备 | 给法师纹章、装备与2名英雄（Swain+Ziggs） |
| Prismatic | Heartsteel Prismatic Tour | 羁绊任务 | 获得心之钢棱彩任务、3名心之钢、幸运装备箱与金币；完成任务开启棱彩档 |
| Prismatic | The Immortal Journey | 棋子/装备 | 给霞、青龙刀与10金币 |
| Prismatic | Duo Queue | 装备/棋子 | 2名随机5费+2个同组件复制 |
| Prismatic | Trait Ladder | 羁绊/奖励 | 按激活羁绊数档位发放奖励（9档/13档大奖） |
| Prismatic | 100% Chance of Slay（19.2新增） | 点名英雄 | 给卡莎与伊芙琳；卡莎攻击叠暴击，伊芙琳100%暴击时处决12%血以下敌人 |

> 说明：全量 366 条名称+英文原文已下载保存于临时目录（`parsed_augments.json` / `ninja_augments.html`），报告抽样列 27 条（§6.5）；§6.2/§6.3 已全量列出英雄/羁绊专属强化。19.2 新增 1 条 `100% Chance of Slay`；19.2 暂时禁用 `Star Power`（计划 19.3 重做）；许多强化有 I/II/III 或 +/++ 变体（如 Silver Destiny+/++、Pandora's Items II+/++、Champ Delivery+/++），这是 366 条膨胀的来源之一。

---

## 7. 其他机制（简述）

- **回合结构**：1-1 开场奇遇（Opening Encounter）；1-2/1-3/1-4 为 PvE（19.1 起移除 1 件组件的开局掉落）；2 阶段起每阶段 7 回合：x-1/x-2/x-3 玩家对战、**x-4 选秀（Carousel）**、x-5/x-6 玩家对战、x-7 PvE（必掉至少 1 个法球，没打完可结转到下次 PvE）。19.1：移除全 2 费（2-4）和全 3 费（3-4）选秀；4 阶段后“更多 5 费”选秀更少见；选秀仍可出装备/纹章/金铲铲/金锅锅（概率沿用 16.1 的 15% 单个 / 3% 三个等旧规则，Set 19 未重印）。
- **强化回合节奏**：每局 **3 次**，在 **2-1、3-2、4-2**；每次 3 选 1（同品质），每格可免费重掷 1 次（据 TopMeta Set 19 机制表；官方补丁不重印此规则；不同强化/奇遇可改变品质或回合）；Hero 强化只在 2-1；棱彩任务强化（Prismatic Tour）为棱彩，可开启 5 大团棱彩档；Opening Encounter “Prismatic Tour” 使本局全部强化为棱彩并送 3 名 1 费棱彩巡演成员；“Augment Crescendo” 为银→金→棱彩。
- **Opening Encounters（开局奇遇，19.1 官方列出）**：新 Beat Drop（40 玩家生命给强力战利品）、Prismatic Tour（全强化棱彩+3 名 1 费）、Lucky Treasure（3-5 全员光明幸运装备箱）、Star Attraction（给带推荐装的 5 费，4-6 才能上场）、Superstar（每 2 场战斗再给 1 个起始英雄，19.2 改为 3 场且含 PvE）；回归 Augment Crescendo、Gwen's Gift、Scuttle Party；移除“无奇遇”；Item Forge 改为 3-3 给 2 件随机成装 + 2 重铸器。
- **赛季机制：Unlockable 回归**（36 名可解锁，规则见 §2.1；7 费 4 名只能解锁，占 5 费概率列/9 张；可解锁池与普通共享；忽略降至 20%）。
- **棱彩羁绊任务**（5 个：Heartsteel、K/DA、Pentakill、True Damage、Ionic Spark）：只能通过对应棱彩强化任务开启棱彩档，避免“纹章堆棱彩”。
- **动态 Collab**：每局随机抽一组 5–6 名英雄获得 Collab（Mobalytics 称 40 组），娑娜始终在组内，并可用 Producer 选一支乐队获得其羁绊——TFT 本季唯一的“每局动态改羁绊”机制。
- **装备来源/军械库（Armory）**：装备/神器/光明铁砧（Anvil）三选一或四选一、战利品法球、选秀、强化奖励；神器 32 / 辅助 5 / 卷轴 2 大多来自这些非合成渠道。
- **Wisps 移除**：Set 18 的商店临时单格机制（每两店出现一次）在 Set 19 移除；因此 7→8 级 XP 回调为 60。
- **音乐混音（主题卖点非 BD 机制）**：14 支乐队 + 10 位独奏艺人、三层音乐（旋律/和声/低音），随上场羁绊与档位实时变化；官方称可组合 10,000+ 种混音，属于视听内容成本，不影响战斗数值。
- **其他模式**：Double Up 双人作战、PVE 模式等有独立数值/强化池（如 Set 19 双人削弱战利品与 3 星 4 费），本报告只盘点标准模式。

---

## 8. 数据盘点小结：复杂度总表

| 维度 | TFT Set 19（19.2） | 备注 / 对比 |
|---|---:|---|
| 棋子总数 | **94** | 含 36 可解锁（其中 4 个 7 费）；非可解锁 58；若只算“开局商店可见”为 58 |
| 费用分布 | 15 / 18 / 16 / 22 / 19 / 4（7 费） | 5 费及以上合计 23（24.5%） |
| 羁绊总数 | **47** | 27 常规 + 20 独特；常规平均 6.6 棋/羁绊；192 条棋—羁绊边 |
| 羁绊档位数 | 最少 1 档，最多 7 档（K/DA 21★） | 27 常规共 91 个档位行 + 20 独特 21 行 = 112 行 |
| 可装备物（不含辅助/卷轴） | **139** | 10 组件+36 成装+3 战术家+22 纹章+32 神器+36 光明 |
| 装备条目（含辅助/卷轴） | **146** | +5 辅助 +2 国风卷轴 |
| 强化总数 | **366** | 银 92 / 金 150 / 彩 124；显式专属 85（23.2%），点名英雄 60（16.4%） |
| 等级-概率表 | **11 行 × 5 列 = 55 格** | 实际经验阶梯到 10 级；11 级仅国风卷轴可达；7 费并入 5 费列 |
| 商店/经济层 | 5 格商店、2 金刷新、4 金=4 XP、2 免费 XP/回合、5 档利息、8 档连胜/连败 | 8 人共享 1,615 张牌池 |
| 特殊解锁/机制 | 36 解锁条件 + 5 棱彩任务 + 4 个 7 费 + 动态 Collab + 1 个 4 星路径 | 均需独立状态/UI/测试 |
| 更新节奏 | **约 14–20 周一套新赛季**（Set 17 2026-04-14 → Set 18 2026-08-26 ≈19.5 周；Set 18 → Set 19 2026-12-02 = 14 周）；**每 2 周一个补丁**（19.2 后隔 3 周至 2027-01-06） | 每套换季几乎整套棋/羁绊/强化重做；保留系统骨架与基础装备框架 |

---

# 第二部分：如何按 BD 简化设计

## 9.0 先对齐三套参照

| 参照 | 规模/结构 | 核心 BD 组织方式 | 可迁移点 | 不可照搬点 |
|---|---|---|---|---|
| **TFT Set 19**（本报告 §1–8） | 94 棋 / 47 羁绊 / 139–146 装备 / 366 强化 / 11 级 | 羁绊“数量档位”加成（2/4/6…）+ 装备通用合成 + 强化三选一；每 14–20 周换整套 | 费用-概率-卡池闭环；通用装备；3 选 1 强化；少量规则×大量组合 | 47 羁绊/20 独特/36 解锁/366 强化/11 级/8 人共享池/换季全重做 |
| **魔王终局 EOB**（`eob_bd_and_roster_design.md`） | 每模式 112–131 随从 / 85–148 财宝 / 关键词 14–33 / 6–10 流派 | **只读关键词正交**（V6 14 词：地形/层数/弹道）+ **固定触发模板**（[计时N] 占 50–57%）+ 财宝专属拐 31.8% + 一卡一脚本 | 关键词词典 + 触发模板 + 单卡 1 主效果 1 条件 + 小整数/有限概率档 + 工业模板铺量 | 一卡一脚本/硬编码点名旧卡的维护债；专属拐过窄；多乘区膨胀；图集文本不一致 |
| **本项目现状**（`docs/economy_values.md` 2026-12-10、`docs/synergy_rules.md`、`data/probabilities.json`） | 角色表 35 个占位槽；6 稀有度（普通/优秀/卓越/英雄/传说/神话 = 10/20/30/50/100/200）；7 行概率（Lv1–7，基础 6 级、彩蛋 7 级）；5 格商店；起始 50 金、每回合 100 金、刷新 20、经验 50 金/50 XP、利息每 100 +10 上限 50、保险 3 份 | 现有羁绊计算器：race/class 双轴、category 种族/职业、tier1–3 取最高档；效果统一走 `effect_id` | 已有 economy/synergy/effects 数据骨架与 35 槽位，可直接承接“8 羁绊+12 关键词”方案 | 需一次定清：现有 6 稀有度→1–5 费映射、概率表压缩、升星退款与卡池副本；避免 S/D 双口径混用 |

## 9.1 TFT 的复杂度真正花在哪里

| 复杂度来源 | 数据证据 | 对独立团队的实际成本 |
|---|---|---|
| 棋子数量与解锁 | 94 棋、36 个手写解锁条件、4 个 7 费、9 个 1 羁绊独特棋、13 个 3 羁绊棋 | 每棋 1 套技能/动画/数值 + 解锁状态/UI/提示；36 条条件需逐条 QA（“2 星 X 带 2 件装备”“造成 60000 伤害”“等级 7/10”等） |
| 羁绊网 | 47 个羁绊、192 条边、27 常规平均 6.6 棋、20 个独特（占 42.6%）、K/DA 7 档/True Damage 双面/Heartsteel Bias | 羁绊 UI 47 套图标/文案；每新增 1 棋会同时改动 1–3 个羁绊的覆盖与 C 位；档位数不均（K/DA 最高 21★ 共 7 档，其余 1–4 档）导致平衡组合爆炸 |
| 装备组合 | 139–146 件；36 合成配方 + 22 纹章（16 配方）+ 3 战术家 + 32 神器 + 36 光明 + 5 辅助 + 2 卷轴 | 36 标准成装可复用模板；但 32 神器 + 36 光明多为独立代码/图标/QA；纹章让“任意棋补任意羁绊”的平衡面近似 94×22 |
| 强化池 | 366 条（92/150/124），50 纹章类、28 羁绊、7 英雄、60 点名英雄、≥20 组 +/++ 变体 | 每条需文案+数值+触发实现+三档平衡；19.2 一次补丁就改 30+ 条数值并禁用 1 条；每赛季官方称约 100 条新强化 |
| 每赛季重做 | Set 18→19 仅 14 周（2026-08-26→12-02）；近两季 14–19.5 周 | 美术/技能/羁绊/强化/装备/UI 全套重做；玩家学习成本与团队维护成本周期性归零 |
| 其他长尾 | 5 个棱彩任务、动态 Collab（40 组）、3 张选秀/奇遇牌改动、Double Up/PVE 模式、10,000+ 首混音 | 大量“只服务一个赛季或一个模式”的代码，独立团队 ROI 极低 |

## 9.2 独立小团队：哪些必需、哪些可砍

| 必需（保留 TFT 的骨架） | 为什么必需 | 可砍（TFT 的规模/长尾） | 我们的首版取舍 |
|---|---|---|---|
| 费用（稀有度）× 等级 × 商店概率 × 卡池副本 × 3 合 1 | 这是自走棋“刷新 vs 升级/追三”的全部决策来源；没有它就没有节奏 | 11 级概率表、7 费、36 解锁、8 人共享池、选秀 | 5 费 × 4 行概率；5 档费用；无 7 费/无解锁；单人/小队池；无选秀 |
| 8–10 个正交可围绕的羁绊，每羁绊 2 档 | 给玩家“凑人数→质变”的目标与阵容骨架 | 47 个羁绊、20 个独特、7 档 K/DA、4 星、棱彩任务、动态 Collab | 8 个羁绊（4 起源 + 4 职业），统一 3/6 两档，无独特羁绊 |
| 少量组件 → 可合成装备表（10–20 件） | 每次掉落都有选择，装备能给 C 位明确成长方向 | 146 件装备、36 光明、32 神器、22 纹章、5 辅助、2 卷轴 | 4 组件 → 10 合成装 + 6 遗物；无光明/无纹章/无辅助 |
| 3 选 1 强化（3 次/局，小池子、通用为主） | 低成本提供每局差异化与转型路线，是数据驱动内容的最佳载体 | 366 条强化、50 纹章类、Hero 专属、+/++ 变体 | 40 条：经济 14 / 战斗 12 / 装备 6 / 羁绊专属 6 / 特殊 2；英雄专属 0 |
| 6–10 条只读关键词 + 3–4 个触发模板（来自 EOB） | 用乘法定律替代“增加羁绊/装备数量”的加法；单卡文案短、可自动校验 | EOB 一卡一脚本/硬编码点名；TFT 每羁绊专属小游戏 | 12 关键词 + 4 模板；全部走 `effects` 表 + 少量模板回调 |
| 1–2 个赛季标志机制（可选） | 提供记忆点与宣传素材 | 每羁绊一个特殊机制 + 动态 Collab + 5 棱彩任务 | 首版 0 个；迭代 2 再选 1 个（如“音符/热度”一条公共资源） |

## 9.3 六个具体设计回答

### 1）棋子数与羁绊数：建议 35 棋 / 8 羁绊

- **棋子 35**：直接对齐现有 `data/characters.json` 的 35 个槽位，无需扩表。
  - 费用分布：**1 费 10 / 2 费 9 / 3 费 7 / 4 费 6 / 5 费 3 = 35**；可解锁 0 个、7 费 0 个、4 星 0 条。
  - 每羁绊牌数：**8–10 张，平均 9.25 张**（35 棋 × 2 羁绊 = 70 边；4 个桥牌多带 1 条 = 74 边；74 ÷ 8 = 9.25，规划为 4 个起源各 8–9、4 个职业各 8–9）。比 TFT 常规平均 6.6 张略高，但每棋只有 1 起源 + 1 职业，**总数是 8 而不是 27**。
- **每张牌只属于 1–2 条 BD**：
  - 定义 **BD = 1 个起源（4 选 1）+ 1 个职业（4 选 1）+ 1–2 个关键词**；职业是通用功能轴，起源是 build 主轴。
  - 规则约束：**每棋最多 2 个羁绊**；仅 **4 个桥牌（≤12%）允许 3 个羁绊**（双起源或双职业），用来做转型；禁止 4 羁绊棋；不设独特羁绊（单棋被动写成技能或关键词）。
  - 4 起源 × 4 职业 = 16 个组合格；35 棋平均每格 2.2 张，避免“5×5=25 格每格 1 张”的网格过稀/羁绊爆炸。每起源 8–9 张内部按 **发动机 1–2 费 2–3 张 / 中坚 3 费 2 张 / 终端 4–5 费 1–2 张 / 功能挂件 1–2 张** 配比；白板/纯挂件 ≤5%。
  - 核心/挂件比：每起源约 40% 可做主/副 C、35% 前排/功能、25% 过渡/挂件；5 费 3 张分别为 3 条主线的终端（其中 1 张可双起源桥牌覆盖第 4 条）。

### 2）概率/等级/经济：4 行概率表（20 格），不碰现有经济定版

- **等级**：不学 TFT 10/11 级。沿用现有 **基础 6 级（彩蛋 7 级）**；**概率只给 4 行有效档**，把现有 `probabilities.json` 的 7 行（Lv1–7）压成 4 行（Lv1–2、Lv3–4、Lv5、Lv6–7）。7 行→4 行、6 稀有度→5 档（神话并入事件/稀有掉落，不占商店常规概率）。
- **目标概率表（每格，行合计 100）**：

| 有效档 | 对应等级 | 1 费 | 2 费 | 3 费 | 4 费 | 5 费 | 与 TFT 行对应 |
|---|---|---:|---:|---:|---:|---:|---|
| 开局 | Lv1–2 | 100% | 0 | 0 | 0 | 0 | TFT Lv1–2 合并 |
| 前期 | Lv3–4 | 65% | 30% | 5% | 0 | 0 | 类似 TFT Lv4 偏 1 费 |
| 中期 | Lv5 | 35% | 35% | 25% | 5% | 0 | 介于 TFT Lv6–7 |
| 终局 | Lv6（Lv7 彩蛋沿用） | 10% | 20% | 35% | 27% | 8% | 类似 TFT Lv8–9 |

- **牌池副本**：每张 **1 费 20 / 2 费 15 / 3 费 12 / 4 费 9 / 5 费 9**；总池 = 10×20 + 9×15 + 7×12 + 6×9 + 3×9 = **500 张**（TFT 1,615 的 31.0%）。9 张保留“3★=9 张”的清晰规则；1/2/3 费更多副本支持追三。（2026-12-18 定案：由 14/12/10/9/9 上调为 20/15/12/9/9）
- **经济**：沿用仓库 2026-12-10 定版（起始 50、每回合 100、刷新 20、50 金/50 XP、每节点 20 自动 XP、利息每 100 +10 上限 50、保险 3 份、无连胜/连败奖金）。**不引入** TFT 的 5 档利息微操、8 档连胜连败、选秀、2 金刷新、4 金=4 XP；保持单局节奏由节点/保险驱动。概率表与 `probabilities.json` 的 `p_common..p_myth` 做一次性映射（神话→0 或仅事件；1–5 费→普通/优秀/卓越/英雄/传说）。

### 3）羁绊 vs 关键词：8 羁绊 + 12 关键词 + 4 触发模板

- **8 个羁绊（4 起源 + 4 职业），统一两档 3/6**：3 人 = 洒水/过渡，6 人 = 质变/成型；保留 `synergy_rules.md` 的“取最高档”与 `tier1/tier2` 字段（`tier3` 留空）；羁绊效果只用少量模板（全队属性%、护盾、对某状态增伤、施法后触发），不写每羁绊专属小游戏。
- **12 个只读关键词（一笔词典，正交、可叠加）**：

| 组 | 关键词 | 生产端示例 | 收益端示例 |
|---|---|---|---|
| 触发（4） | **计时 N** / **连击 N** / **施法** / **受击** | 每 N 秒/回合触发；每 N 次普攻；释放技能时；受到攻击时 | 触发类效果统一由 4 个回调模板执行（对应 EOB `OnTeamAfter`/`OnKiSpend` 思路） |
| 状态（4） | **灼烧** / **易伤** / **护盾** / **充能** | 技能/装备挂层；破甲；给盾；累积层数 | 按层数增伤、引爆、阈值处决/回血（层数双用，学 EOB 污染/气） |
| 空间（2） | **前排** / **邻格** | 站前两排触发；相邻友军/敌人 | 护盾/增伤/溅射；给格子与站位决策 |
| 资源（2） | **金币** / **刷新** | 产金；刷商店/免费刷新 | 花金币/刷新触发效果（资源即触发器，学 EOB 气/灵感） |

- **词条与数量控制**：每张棋/装备/强化**最多挂 2 个关键词**；每个关键词至少有 2 个起源能生产、2 个起源能收益；`effects` 表只存 `(trigger, keyword, params)`，文案自动生成并校验（对应 EOB“文本↔回调”校验）。
- **避免网格式羁绊爆炸的硬规则**：① 羁绊 ≤8，不再加“每棋独特羁绊”；② 每棋常规 2 羁绊、桥牌 ≤12% 允许 3 个；③ 无纹章/无转职（见下）；④ 每个新棋必须能说出“替代了哪张旧棋/哪条关键词”，每赛季只增不推翻；⑤ 测试期统计每条羁绊与关键词的使用率/胜率，连续两个版本 <5% 的轴合并或删除。

### 4）装备简化：4 组件 → 10 合成 + 6 遗物；转职不保留

- **基础组件 4**：剑（AD）、书（AP）、甲（防御）、泪（法力/功能）。两两组合（含同名）= **10 件成装**（C(5,2)=10 种：剑剑、书书、甲甲、泪泪、剑书、剑甲、剑泪、书甲、书泪、甲泪）；全部通用、无专属、无随机属性。
- **6 件遗物/神器**（放现有 `relics` 或 `equipment` 特殊行）：每件 1 个独特效果（如“每 10 秒叠 1 层/开局护盾/击杀回蓝/首次濒死无敌 2 秒/商店折扣/额外 1 个装备位”），来源只做事件/强化/Boss 节点，不参与合成。
- **消耗品 4–6**（`items` 表）：刷新券、经验书、小型复制器、卸装器；不做 5 种辅助装、2 种国风卷轴（卷轴效果并入“事件/强化”即可）。
- **转职（纹章）**：**v1 不保留永久转职装备**。理由：8 羁绊 8–9 人池自然可凑 3/6；Q：若后续需要，只做 **4 个起源纹章**，不设合成配方，只从金色强化/稀有事件产出，且不进入常规装备池；职业纹章永远不做。这样避免 TFT 22 纹章×94 棋的平衡面。
- **总数**：4 组件 + 10 合成 + 6 遗物 = **20 件可装备物**（+4 消耗品 = 24 条目）；相对 TFT 139/146 件约 **0.14×/0.16×**，合成配方 10 条 vs TFT 36 标准 + 16 纹章 + 3 战术家 = 55 条（约 0.18×）；不做 36 光明/32 神器/5 辅助/2 卷轴。

### 5）符文强化（Augments）：保留，但 40 条封顶

- **保留系统**：每局 3 次（前期/中期/终局，对应 TFT 2-1/3-2/4-2），每次 3 选 1、可免费重掷 1 次（或每局 1 次重掷，按 UI 成本二选一）。
- **池子 40 条**：

| 品质 | 数量 | 占比 |
|---|---:|---:|
| 银 | 12 | 30% |
| 金 | 18 | 45% |
| 彩 | 10 | 25% |

| 类型 | 数量 | 占比 | 限制 |
|---|---:|---:|---|
| 经济/资源（金币、经验、刷新、商店、事件折扣） | 14 | 35% | 单条 ≤25 字；数值小整数阶梯；至少 1 个“风险换收益” |
| 战斗通用（属性/续航/护盾/触发） | 12 | 30% | 只挂 1 个通用模板 + 1 个关键词，不做条件点名 |
| 装备/遗物（给组件/成装/遗物/铁砧） | 6 | 15% | 只给通用装备或随机组件；不直接给纹章 |
| 羁绊专属（强化某一个羁绊机制） | 6 | 15% | 每个羁绊最多 1 条；只增强该羁绊已有规则，不新增小游戏 |
| 特殊/随机（骰子、宝箱、惊喜） | 2 | 5% | 纯娱乐/高风险，不参与强度基线 |
| 英雄专属（Hero） | **0** | 0% | 首版不做；若要做，参考 TFT 仅 1.9% 且只限首个强化回合，**不得要求某张特定棋否则白板** |

- 对比 TFT 366 条：**40/366 = 0.11×**；专属（羁绊 6/40=15%，英雄 0%）远低于 TFT 显式专属 23.2%（Hero+Trait+Emblem）。

### 6）首个可玩版本落地参数表（与 TFT Set 19 倍数关系）

| 参数 | TFT Set 19（19.2） | 首版目标 | 相对 TFT |
|---|---:|---:|---:|
| 棋子总数 | 94（含 36 解锁，4 个 7 费） | **35** | **0.37×** |
| 费用分布（1/2/3/4/5 费） | 15/18/16/22/19（另 4 个 7 费） | **10/9/7/6/3** | 0.67/0.50/0.44/0.27/0.16× |
| 羁绊总数 | 47（27 常规 + 20 独特） | **8**（4 起源 + 4 职业，0 独特） | **0.17×** |
| 每羁绊牌数 | 常规 2–10，平均 6.6 | **8–10（平均 9.25）** | 1.2–1.5×（但每棋只 2 羁绊，边数 74 vs 192 = 0.39×） |
| 每棋羁绊数 | 1–3（1:9 / 2:72 / 3:13） | **2**（31 棋）；桥牌 3（4 棋，≤12%） | — |
| 羁绊档位 | 1–7 档（K/DA 7 档） | **2 档（3/6）**，全羁绊统一 | 档位条目 16 vs 112（含独特）/91（常规） |
| 商店概率表 | 11 行 × 5 列 = 55 格 | **4 行 × 5 列 = 20 格** | **0.36×** |
| 商店等级 | 1–10（11 特殊） | 沿用现有 1–6（彩蛋 7 级复用终局行） | — |
| 每张副本数（1→5 费） | 30/25/18/10/9 | **20/15/12/9/9** | 0.67/0.60/0.67/0.90/1.00× |
| 总牌池 | 1,615 | **500** | **0.31×** |
| 装备（可装备物） | 139（含辅助/卷轴 146） | **20**（4 组件 + 10 合成 + 6 遗物；另 4 消耗品） | **0.14×**（条目 0.16×） |
| 装备合成配方 | 36 标准 + 16 纹章 + 3 战术家 = 55 | **10**（无纹章/无战术家） | **0.18×** |
| 强化总数 | 366 | **40**（银 12 / 金 18 / 彩 10） | **0.11×** |
| 专属强化占比 | 显式 23.2%（Hero 1.9%） | 羁绊 15% + 英雄 0% | 0.65× |
| 关键词/触发模板 | 无独立只读词表 | **12 关键词 + 4 模板** | 对标 EOB V6 14 词 |
| 特殊解锁/7 费/4 星/动态羁绊 | 全部有 | **全部 0**（首版不做） | — |
| 更新节奏 | 14–20 周换整套 + 2 周补丁 | **6–8 周增量**（每轮 +4–6 棋 +4 装备 +8 强化；新增起源/职业先替换旧内容，不推倒） | — |

> 经济沿用现状：起始 50 金、每回合 100 金、刷新 20 金、50 金/50 XP、利息每 100 +10 上限 50、无连胜/连败；与 TFT 的“2 金刷新/4 金=4XP/2 自动 XP/5 档利息/8 档连胜”不是同一数值尺度，故不在上表做倍数比较，只比较系统层数（5 档→1 档，8 档→0 档）。

## 9.4 三个必学 TFT 的点 & 三个别学 TFT 的点

### 3 个必学

1. **“费用 × 等级概率 × 卡池副本 × 三合一”的四件套闭环**：它把“现在花钱刷新还是存钱升级/上人口”变成每回合的真决策。TFT 的 7 级 43% 三费、8 级 30% 四费、9 级 15% 五费都是围绕这个闭环调出来的；我们首版 4 行概率表（20 格）就是它的最小可用版。
2. **“通用装备 + 少量组件合成表”与“3 选 1 强化”的低成本构筑多样性**：TFT 装备不挑棋子、强化多为通用（约 3/4 无专属标签），每局只需 3 次 3 选 1 就能改变路线；这比做 112–131 张带专属拐的卡（EOB 模式）更省 QA，且与 EOB“关键词×财宝”的组合乘法同构。
3. **“少量规则 × 大量组合”的可读性纪律**：TFT 47 羁绊里 42.6% 是单棋独特标签、多数效果可归为“属性%/护盾/增伤/触发”，配合固定文案模板；EOB 也证明 [计时N] 一个模板就能承载 50–57% 随从。我们应把这套纪律用在 12 关键词 + 4 触发模板 + `effects` 统一表上，而不是一卡一脚本。

### 3 个别学

1. **别学“47 羁绊 + 20 独特 + 36 解锁 + 4 个 7 费 + 动态 Collab/棱彩任务”的内容税**：TFT 每季 14–20 周重做一次，靠 200+ 人团队与赛季通行证摊薄；独立团队做 1 个 K/DA 7 档或 36 条解锁条件，就可能吃掉整个版本的平衡/测试预算，并让每张新棋都要改旧羁绊。
2. **别学“146 件装备 + 366 条强化 + 22 纹章 + 36 光明”的长尾与专属拐依赖**：TFT 显式专属强化 23.2%、点名英雄 16.4%，已出现“抽不到核心就白板”的体验风险（EOB 专属拐 31.8% 同样有这个问题）；我们的目标是专属 ≤15%、英雄专属 0，装备不挑棋、纹章首版砍掉，用通用规则×关键词组合替代长尾条目。
3. **别学“8 人共享卡池 + 选秀 + 5 档利息 + 8 档连胜连败 + 双人/多模式 + 每季推倒重做”**：共享池/选秀/连败微操是 TFT 电竞化与多人博弈的产物，会与我们的单机节点/保险/经济定版直接冲突；而每赛季整套清零会让玩家资产与团队积累都归零——应改为 6–8 周增量扩展（加棋、加 1 个起源、加关键词组合），保留旧内容。

## 9.5 下一个迭代验证的问题（可量化）

1. **35 棋 / 8 羁绊 / 3–6 档是否足够撑出 3 条以上稳定 BD？** 验证：对 200 局模拟/试玩统计“成型阵容的起源分布”，任一起源占比 >45% 或 <10% 视为失衡；同时检查是否有“死羁绊”（6 档从未进入前四）。
2. **4 行概率表 + 500 张牌池是否让“刷新 vs 升级/攒钱”有真实分歧？** 验证：记录每局 Lv3/4/5/6 的停留回合、刷新次数、金币曲线；目标是存在“早刷追三”和“晚升级找 4/5 费”两种都能进前四的路线，而不是单一最优解。
3. **12 个关键词哪些真的被使用/被需要？** 验证：按 `effects` 埋点统计每个关键词的生产与收益触发次数、装备携带率、强化选取率；首版结束后砍掉使用率 <5% 的 2–4 个词或合并（目标第 2 版收到 8–10 词）。
4. **40 条强化（专属 15%）是否造成“抽不到白板”或“经济/战斗失衡”？** 验证：记录 3 次强化池的选择分布与各品质胜率贡献；目标每类（经济/战斗/装备/羁绊）选取率 15–45%，单一强化选取率 <25%，专属强化不出现“没有对应羁绊就 0 价值”。
5. **4 组件 → 10 合成装 + 6 遗物是否足够形成 2–3 条装备路线？** 验证：统计 10 件成装的合成/携带分布与“无脑堆攻击”比例；若 ≥60% 对局只做同 3 件装备，说明组件/合成表需要再分化或把遗物/关键词（灼烧/易伤/护盾）接入装备效果。
6. **现有 35 槽位与 6 稀有度/7 级概率表的数据迁移成本**：验证一次“稀有度→1–5 费映射 + 7 行→4 行概率表 + 神话计 0”的导出脚本跑通 `validate_data.gd`；若神话无法在首版移除，则改为“概率 0 + 仅事件产出”，不扩成第 6 个商店档。

---

## 数据来源与抓取方式 / 日期 / 局限

### 抓取方式与日期
- 全部为 **2026-12-18 UTC+8** 通过 Python `urllib` 只读 HTTP GET（带浏览器 UA）；原始 JSON/HTML 落盘于 `C:\Users\honglin.huang\AppData\Local\Temp\opencode\tft\`（不进入仓库，不在本报告贴大段原文）。
- 抓取脚本解析 `tft.ninja` 静态 HTML（units/traits/augments/items/units/<slug> 94 页）为本地 JSON 后统计；未使用任何账号、未调用 Riot 需鉴权 API、未做任何写入外部操作。

### 主要来源（全部 2026-12-18 抓取）
1. **Riot 官方**：
   - `https://teamfighttactics.leagueoflegends.com/en-us/news/game-updates/teamfight-tactics-patch-19-1/`（2026-12-01 发布；含 12-02/12-07/12-08 热修）
   - `https://teamfighttactics.leagueoflegends.com/en-us/news/game-updates/teamfight-tactics-patch-19-2/`（2026-12-15 发布；页面含 12-18 热修）
   - `https://teamfighttactics.leagueoflegends.com/en-us/news/media/tft-set-19-prismatic-tour-overview/`（2026-11-17）
   - `https://teamfighttactics.leagueoflegends.com/en-us/set-overview/tft-set-19-prismatic-tour/`
   - 腾讯国服 19.1 更新公告：`https://lol.qq.com/gicp/news/662/37103937.html`（2026-12-02）
2. **TFT 数据整理站（标注取自 19.2 游戏文件）**：
   - TFT Ninja：`https://tft.ninja/sets/19/units`、`/traits`、`/augments`、`/items`、`/sets/19`（页面标注 “Source: Game files (patch 19.2, build 19.2.0.6144448, December 15, 2026)”；94 棋/47 羁绊/366 强化/装备统计；页面 Updated Dec 15, 2026）
   - TFTClimb：`https://www.tftclimb.com/en/tft-set-19`（标注 CommunityDragon 16.24 · Set 19 · updated 14/12/2026；383 augments 口径）、`https://www.tftclimb.com/en/cheatsheet/tft-shop-odds`、`/cheatsheet/tft-emblems`（live Patch 19.2 updated 15/12/2026）
   - PivotTFT：`https://www.pivottft.com/set-19/items/`（139 items 清单）
   - EmblemComp.gg：`https://emblemcomp.gg/set-19`、`/emblems`（22 纹章：16 craftable + 6 not craftable）
   - TopMeta 中文：`https://topmeta.gg/zh/data-set-new/`（棋/羁绊中文名、345 强化口径）、`https://topmeta.gg/en/tables/economy/`（出售价格）
   - Little Buddy Bot：`https://www.littlebuddybot.com/en/shop-odds/`（2026-12-03，Set 19 牌池/概率/经验）
3. **概率 / 经验 / 经济交叉核对**：
   - `https://noxutft.com/tft-shop-odds`（Set 19，Updated 18 December 2026）、`https://tftflow.com/tables/set19/shop-odds-pool-size-xp-table`（Updated Patch 19.2）、`https://tftanalytics.com/en/tools/xp`（官方补丁至 19.1，2026-12-09 检查）、`https://op.gg/tft/game-guide/gold-xp`（Set 19 回合收入/利息/连胜/XP）、`https://op.gg/tft/game-guide/re-roll`（Set 19 概率/牌池）、`https://tftacademy.com/tools/tables/shop-odds`
4. **CommunityDragon（验证“旧数据滞后”与历史对照）**：
   - `https://raw.communitydragon.org/latest/cdragon/tft/en_us.json`、`zh_cn.json`（Last-Modified 2026-12-16 03:54 GMT；当前只含 Set 1–18；Set 18: 91 条 champ 条目含 26 个非英雄/召唤物、36 羁绊、594 强化引用、776 物品引用）
   - `https://raw.communitydragon.org/latest/content-metadata.json`：`version = 16.24.8469498+branch.releases-16-24.content.release`
   - `https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/tftsets.json`、`tfttraits.json`、`tftchampions.json`、`tftitems.json`（`mDefaultSet = TFTSet18`；traits 无 `TFTSet19`）
   - `https://explore.communitydragon.org/tft/`（版本目录 18.1.0–19.1.0/latest/pbe；19.1.0 为 Unreal 客户端资源，无 `cdragon/tft/*.json`）
5. **赛季节奏/发布**：
   - Riot 19.1/19.2 公告与补丁日程（SenseOS `https://senseos.gg/guides/tft/patch-schedule/`，2026-12-05 检查；18.1 2026-08-26、18.7 2026-11-17、19.1 2026-12-02、19.2 2026-12-15、下次 2027-01-06）；Polygon `https://www.polygon.com/teamfight-tactics-tft-set-19-prismatic-tour-release-time/`（全球同步 2026-12-02）；Inven Global（2026-07-12，Set 18 起迁 Unreal）；LoL Wiki `TFT:Prismatic_Tour`、`TFT:Enchanted_Wilds`；Mobalytics 新人指南（2026-12-15，Collab 40 组、Hero 强化 2-1）。
6. **对照文档**：`D:\自走棋\docs\research\eob_bd_and_roster_design.md`（2026-12-17）、`docs/economy_values.md`（2026-12-10 定版）、`docs/synergy_rules.md`、`data/probabilities.json`、`data/characters.json`（只读）。

### 局限与不确定项
- **无 Set 19 官方原始 JSON**：Riot/CommunityDragon 旧 `cdragon/tft` 停留在 Set 18；Set 19 的 94/47/366 与词条来自 TFT Ninja 对 19.2 游戏文件的第三方导出，并用 TFTClimb / PivotTFT / EmblemComp / TopMeta / 官方公告交叉验证；未能直接读取 Riot 原始 Set 19 数据表。
- **计数口径差异**：羁绊 47（tft.ninja 游戏文件 27+20）vs 49（tftup）/50（tft-boost，可能含计数重复/特殊）；强化 366（tft.ninja 可检索）vs 383（TFTClimb 游戏数据，可能含隐藏/双人/未启用）vs 363（GameMeca 上线稿）vs 345（TopMeta 页面列出）；装备 139/146 vs 142（tftguides）/143（tftup）；神器 32（live 清单）vs 33（tft-boost/PBE）。本报告在正文标注所用口径与原因，未把差异项强行合并。
- **热修时间差**：TFT Ninja 数据为 2026-12-15（19.2 发布日）；12-18 热修只调 Annie/Jax 等数值，不影响本报告的结构计数；若需逐值精确请以 12-18 之后官方最新为准。部分 tft.ninja 数值仍可能是 19.2 发布版。
- **国服本地化**：中文名/羁绊译名参考腾讯公告与 TopMeta 中文站，个别新棋（如 Alune/Yunara/Locke/Kobuko）译名可能与国服客户端不同；所有数据以英文原名+费用/羁绊为索引，中文仅辅助阅读。
- **核心 C 位/功能定位为推断**：未抓取排位胜率/阵容统计；“核心 C 位”“主C/副C/坦克/经济/特殊”由费用、tft.ninja role、技能文本与羁绊机制人工归纳，非强度榜；实际强度需以模拟/实机验证。
- **经济/概率页来源性质**：Riot 不在单一页面公布完整概率/经验表；概率表（尤其 7 级 16/30/43/10/1、1/2 级与 11 级行）来自第三方对游戏文件的读取，社区站间有 1 个旧页（TFT Analytics）仍显示旧 7 级行，已在 §2.2 标注取舍；经济表来自 OP.GG/TopMeta 整理，未用 Riot API 实测。
