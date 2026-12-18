/* 35 棋 · 6 起源 × 6 职业 框架测试数据（模拟器用；不是正式 data/*.json）
 * 说明：
 *  - 每棋 = 1 起源 + 1 职业，35 格 = 6×6 网格去掉 2 格 + 1 格叠 2 个
 *  - 起源档位：王国 2/4/6、森林 2/4/6、深渊 3/5/7、游牧 1/2/3/4/5；
 *              机械 2/4、星界 3/5 为「占位」（用户只指定了 4 个起源的档位，待确认）
 *  - 职业档位：守卫/战士/射手/法师 2/4/6；刺客/辅助 2/4（占位）
 *  - 费用分布：1/2/3/4/5 费 = 10/9/7/6/3
 *  - 牌池副本：1~5 费 = 20/15/12/9/9，共 500 张
 */
window.SIM_DATA = {
  meta: {
    name: "框架 6×6 · 35 棋 / 6 起源 × 6 职业",
    version: "0.1",
    note: "6×6 框架测试；机械/星界档位与 刺客/辅助 档位为占位"
  },
  rules: {
    shopSlots: 5,
    refreshCost: 2,
    xpCost: 4,
    xpGain: 4,
    copiesByCost: [20, 15, 12, 9, 9],
    startGold: 50,
    startLevel: 3,
    beginBench: 9
  },
  levels: [
    { level: 1, xpToNext: 2,  odds: [100, 0, 0, 0, 0] },
    { level: 2, xpToNext: 2,  odds: [70, 30, 0, 0, 0] },
    { level: 3, xpToNext: 6,  odds: [50, 35, 15, 0, 0] },
    { level: 4, xpToNext: 10, odds: [35, 35, 25, 5, 0] },
    { level: 5, xpToNext: 20, odds: [25, 30, 35, 10, 0] },
    { level: 6, xpToNext: 36, odds: [20, 25, 32, 18, 5] },
    { level: 7, xpToNext: 60, odds: [15, 20, 30, 25, 10] },
    { level: 8, xpToNext: 68, odds: [10, 15, 25, 30, 20] },
    { level: 9, xpToNext: 0,  odds: [5, 10, 15, 30, 40] }
  ],
  origins: [
    {
      id: "origin_kingdom", name: "王国", tiers: [2, 4, 6],
      effects: [
        "王国单位 +15 护甲与魔抗",
        "王国单位 +35 双抗；每 3 秒为最低血量友军回复 5% 最大生命",
        "王国单位 +70 双抗；开场全队获得 15% 最大生命护盾"
      ]
    },
    {
      id: "origin_forest", name: "森林", tiers: [2, 4, 6],
      effects: [
        "森林单位 +10% 攻击速度",
        "森林单位 +25% 攻速；攻击附带 2% 最大生命的持续伤害",
        "森林单位 +45% 攻速；森林单位首次阵亡时召唤 1 个树苗"
      ]
    },
    {
      id: "origin_abyss", name: "深渊", tiers: [3, 5, 7],
      effects: [
        "全队 +8% 伤害；深渊单位额外 +10% 技能伤害",
        "全队 +18% 伤害；深渊单位每 3 秒叠加 1 层腐蚀",
        "全队 +35% 伤害；深渊单位施放技能后立即再施放一次（50% 效果）"
      ]
    },
    {
      id: "origin_nomad", name: "游牧", tiers: [1, 2, 3, 4, 5],
      effects: [
        "全队 +2% 攻击力与 +2% 攻速",
        "全队 +4% 攻击力与 +4% 攻速",
        "全队 +6% 攻击力与 +6% 攻速",
        "全队 +8% 攻击力与 +8% 攻速",
        "全队 +10% 攻击力与 +10% 攻速；游牧单位额外 +10%"
      ]
    },
    {
      id: "origin_mech", name: "机械", tiers: [2, 4], placeholder: true,
      effects: [
        "机械单位 +10% 攻击力；每 5 秒发射 1 发弹幕",
        "机械单位 +25% 攻击力；弹幕改为 2 连发"
      ]
    },
    {
      id: "origin_astral", name: "星界", tiers: [3, 5], placeholder: true,
      effects: [
        "星界单位技能伤害 +15%；每释放 3 次技能获得 1 层星辉",
        "星界单位技能伤害 +35%；星辉使全队 +10% 攻击力"
      ]
    }
  ],
  classes: [
    {
      id: "class_guard", name: "守卫", tiers: [2, 4, 6],
      effects: [
        "守卫 +25 护甲",
        "守卫 +60 护甲；开场嘲讽 2 格内敌人",
        "守卫 +120 护甲；受到伤害 -20%"
      ]
    },
    {
      id: "class_warrior", name: "战士", tiers: [2, 4, 6],
      effects: [
        "战士 +12% 攻击力",
        "战士 +28% 攻击力；近战攻击 25% 触发顺劈",
        "战士 +50% 攻击力；顺劈伤害翻倍"
      ]
    },
    {
      id: "class_ranger", name: "射手", tiers: [2, 4, 6],
      effects: [
        "射手 +12% 攻速",
        "射手 +30% 攻速；优先攻击低血量目标",
        "射手 +55% 攻速；暴击率 +20%"
      ]
    },
    {
      id: "class_mage", name: "法师", tiers: [2, 4, 6],
      effects: [
        "法师 +15 法强",
        "法师 +35 法强；技能伤害溅射相邻 1 格",
        "法师 +70 法强；施法后回复 10% 法力"
      ]
    },
    {
      id: "class_assassin", name: "刺客", tiers: [2, 4], placeholder: true,
      effects: [
        "刺客 +20% 暴击伤害；开场跃至敌方后排",
        "刺客 +45% 暴击伤害；击杀后重置跃击"
      ]
    },
    {
      id: "class_support", name: "辅助", tiers: [2, 4], placeholder: true,
      effects: [
        "辅助的治疗与护盾效果 +15%",
        "辅助的治疗与护盾效果 +35%；开场为 1 名友军回能"
      ]
    }
  ],
  champions: [
    /* 王国 6 */
    { id: "SIM_001", name: "铁壁卫兵", cost: 1, origin: "origin_kingdom", class: "class_guard" },
    { id: "SIM_002", name: "见习骑士", cost: 1, origin: "origin_kingdom", class: "class_warrior" },
    { id: "SIM_003", name: "王家弩手", cost: 2, origin: "origin_kingdom", class: "class_ranger" },
    { id: "SIM_004", name: "宫廷法师", cost: 3, origin: "origin_kingdom", class: "class_mage" },
    { id: "SIM_005", name: "圣殿祭司", cost: 4, origin: "origin_kingdom", class: "class_support" },
    { id: "SIM_006", name: "影刃凯尔", cost: 5, origin: "origin_kingdom", class: "class_assassin" },
    /* 森林 6 */
    { id: "SIM_007", name: "树皮守卫", cost: 1, origin: "origin_forest", class: "class_guard" },
    { id: "SIM_008", name: "林间猎手", cost: 1, origin: "origin_forest", class: "class_ranger" },
    { id: "SIM_009", name: "藤蔓战士", cost: 2, origin: "origin_forest", class: "class_warrior" },
    { id: "SIM_010", name: "林语德鲁伊", cost: 3, origin: "origin_forest", class: "class_support" },
    { id: "SIM_011", name: "夜枭刺客", cost: 4, origin: "origin_forest", class: "class_assassin" },
    { id: "SIM_012", name: "古树贤者", cost: 5, origin: "origin_forest", class: "class_mage" },
    /* 深渊 7 */
    { id: "SIM_013", name: "深渊甲虫", cost: 1, origin: "origin_abyss", class: "class_guard" },
    { id: "SIM_014", name: "触须斗士", cost: 1, origin: "origin_abyss", class: "class_warrior" },
    { id: "SIM_015", name: "腐蚀射手", cost: 2, origin: "origin_abyss", class: "class_ranger" },
    { id: "SIM_016", name: "暗影潜行者", cost: 2, origin: "origin_abyss", class: "class_assassin" },
    { id: "SIM_017", name: "深渊守卫·格伦", cost: 3, origin: "origin_abyss", class: "class_guard" },
    { id: "SIM_018", name: "深渊祭司", cost: 4, origin: "origin_abyss", class: "class_mage" },
    { id: "SIM_019", name: "虚空低语者", cost: 5, origin: "origin_abyss", class: "class_support" },
    /* 游牧 5 */
    { id: "SIM_020", name: "沙丘守卫", cost: 1, origin: "origin_nomad", class: "class_guard" },
    { id: "SIM_021", name: "游牧骑手", cost: 1, origin: "origin_nomad", class: "class_warrior" },
    { id: "SIM_022", name: "逐风弓手", cost: 2, origin: "origin_nomad", class: "class_ranger" },
    { id: "SIM_023", name: "行商医师", cost: 3, origin: "origin_nomad", class: "class_support" },
    { id: "SIM_024", name: "星图萨满", cost: 4, origin: "origin_nomad", class: "class_mage" },
    /* 机械 5 */
    { id: "SIM_025", name: "发条拳手", cost: 1, origin: "origin_mech", class: "class_warrior" },
    { id: "SIM_026", name: "铆钉射手", cost: 2, origin: "origin_mech", class: "class_ranger" },
    { id: "SIM_027", name: "齿轮刀客", cost: 2, origin: "origin_mech", class: "class_assassin" },
    { id: "SIM_028", name: "蒸汽术士", cost: 3, origin: "origin_mech", class: "class_mage" },
    { id: "SIM_029", name: "维修无人机", cost: 4, origin: "origin_mech", class: "class_support" },
    /* 星界 6 */
    { id: "SIM_030", name: "星尘卫士", cost: 1, origin: "origin_astral", class: "class_guard" },
    { id: "SIM_031", name: "流星武士", cost: 2, origin: "origin_astral", class: "class_warrior" },
    { id: "SIM_032", name: "观星学徒", cost: 2, origin: "origin_astral", class: "class_mage" },
    { id: "SIM_033", name: "银月弓手", cost: 3, origin: "origin_astral", class: "class_ranger" },
    { id: "SIM_034", name: "星语者", cost: 3, origin: "origin_astral", class: "class_support" },
    { id: "SIM_035", name: "彗星刺客", cost: 4, origin: "origin_astral", class: "class_assassin" }
  ]
};
