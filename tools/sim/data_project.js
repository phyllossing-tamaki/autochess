/* 自动生成：python tools/sim/build_project_data.py（请勿手改） */
window.SIM_DATA_PROJECT = {
  "meta": {
    "id": "project",
    "name": "项目现状 · 52 棋 / 6 稀有度 / 7 级",
    "note": "由 tools/sim/build_project_data.py 从 data/characters.json、probabilities.json、synergies.json 生成；口径见 scripts/data/economy.gd / docs/economy_values.md（2026-12-10 定版，2026-12-18 补：刷新 25、卡池副本 20/15/12/9/9/9、出售退池、每节点免费开 1 店）。已填 52/52 槽（普通10、优秀13、卓越11、英雄8、传说8、神话2）；羁绊 17 条。"
  },
  "rules": {
    "shopSlots": 5,
    "refreshCost": 25,
    "xpCost": 50,
    "xpGain": 50,
    "copiesByCost": [
      20,
      15,
      12,
      9,
      9,
      9
    ],
    "startGold": 50,
    "startLevel": 1,
    "startPopulation": 4,
    "popOffset": 3,
    "benchSlots": 8,
    "sellMult": [
      1.0,
      2.9,
      8.9
    ],
    "round": {
      "gold": 100,
      "xp": 20,
      "interest": {
        "per": 100,
        "step": 10,
        "cap": 50
      },
      "freeShop": true
    },
    "poolLabel": "已填 52/52 槽"
  },
  "tiers": [
    {
      "name": "普通",
      "price": 10
    },
    {
      "name": "优秀",
      "price": 20
    },
    {
      "name": "卓越",
      "price": 30
    },
    {
      "name": "英雄",
      "price": 50
    },
    {
      "name": "传说",
      "price": 100
    },
    {
      "name": "神话",
      "price": 200
    }
  ],
  "levels": [
    {
      "level": 1,
      "xpToNext": 200,
      "odds": [
        70,
        25,
        5,
        0,
        0,
        0
      ]
    },
    {
      "level": 2,
      "xpToNext": 400,
      "odds": [
        40,
        50,
        10,
        0,
        0,
        0
      ]
    },
    {
      "level": 3,
      "xpToNext": 800,
      "odds": [
        14,
        30,
        40,
        15,
        1,
        0
      ]
    },
    {
      "level": 4,
      "xpToNext": 1600,
      "odds": [
        10,
        30,
        35,
        20,
        5,
        0
      ]
    },
    {
      "level": 5,
      "xpToNext": 2800,
      "odds": [
        10,
        20,
        40,
        20,
        10,
        0
      ]
    },
    {
      "level": 6,
      "xpToNext": 0,
      "odds": [
        5,
        10,
        25,
        40,
        18,
        2
      ]
    },
    {
      "level": 7,
      "xpToNext": 0,
      "odds": [
        1,
        5,
        19,
        40,
        30,
        5
      ]
    }
  ],
  "origins": [
    {
      "id": "race_人族",
      "name": "人族",
      "tiers": [
        2,
        3,
        5
      ],
      "effects": [
        "2 人族：激活上场每名人族的特长",
        "3 人族：所有特长效果 +50%",
        "5 人族：人族角色自己得到的特长再 +50%（合计 2 倍）"
      ]
    },
    {
      "id": "race_精灵",
      "name": "精灵",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 精灵：精灵有 10% 几率闪避普攻；每次普攻攻速 +4%，最多 8 层",
        "4 精灵：闪避提高到 30%；攻速叠满 8 层后，每第 3 次普攻立刻再打 1 下"
      ]
    },
    {
      "id": "race_兽人",
      "name": "兽人",
      "tiers": [
        2,
        4,
        6
      ],
      "effects": [
        "2 兽人：兽人和杂兵最大生命 +25%、攻击 +15%；开战时召来 2 名杂兵",
        "4 兽人：之后每 3 秒再召来 1 名杂兵",
        "6 兽人：杂兵换成哥布林暴徒：生命、攻击再 +35%"
      ]
    },
    {
      "id": "race_矮人",
      "name": "矮人",
      "tiers": [
        2,
        4,
        6
      ],
      "effects": [
        "2 矮人：矮人最大生命 +10%（不算永久生命）、防御 +2",
        "4 矮人：核心装备（不能刻符文的除外）的属性翻倍",
        "6 矮人：核心装备（不能刻符文的除外）的效果也翻倍"
      ]
    },
    {
      "id": "race_亡灵",
      "name": "亡灵",
      "tiers": [
        2,
        4,
        6
      ],
      "effects": [
        "2 亡灵：亡灵每场可复生 1 次",
        "4 亡灵：每有友军阵亡，存活的亡灵攻击 +6%（最多 10 次）",
        "6 亡灵：全队都能复生；复生只需 1.5 秒，且生命上限不减半"
      ]
    },
    {
      "id": "race_野兽",
      "name": "野兽",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 野兽：野兽最大生命 +25%、攻击 +15%（不算永久生命）",
        "4 野兽：战利品——每有 1 名敌人倒下，所有野兽本场攻击 +8%，并回复 10% 最大生命，最多 8 份"
      ]
    },
    {
      "id": "race_恶魔",
      "name": "恶魔",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 恶魔：恶魔每次施法，先扣自己 10% 最大生命，这次技能伤害 +60%；附诅咒的技能改为诅咒层数 +60%（向上取整）",
        "4 恶魔：恶魔造成伤害的 25% 转为自己的生命（诅咒伤害也算）；自己每损失 10% 生命，攻速 +4%"
      ]
    },
    {
      "id": "race_元素圣灵",
      "name": "元素圣灵",
      "tiers": [
        1
      ],
      "effects": [
        "元素圣灵：自身伤害 +30%（独立羁绊）"
      ]
    },
    {
      "id": "race_大贤者",
      "name": "大贤者",
      "tiers": [
        1
      ],
      "effects": [
        "大贤者：自身攻击 +40（独立羁绊）"
      ]
    }
  ],
  "classes": [
    {
      "id": "class_守卫",
      "name": "守卫",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 守卫：守卫最大生命 +25%",
        "4 守卫：守卫最大生命 +25%（与 2 档相同）；替相邻队友承担 30% 伤害；获得誓言"
      ]
    },
    {
      "id": "class_游侠",
      "name": "游侠",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 游侠：游侠攻击 +20%；游侠每次普攻攒 1 支箭（全队共用），满 10 支立刻齐射：全体游侠各射 3 支，每支 50% 普攻伤害",
        "4 游侠：齐射时每人射 5 支箭"
      ]
    },
    {
      "id": "class_法师",
      "name": "法师",
      "tiers": [
        2,
        4,
        6
      ],
      "effects": [
        "2 法师：法师每秒 +5 法力；施法后若生命高于一半，立刻连放 1 次（60% 伤害），然后反噬 8% 最大生命",
        "4 法师：法师造成实际扣血时，将 15% 治疗给生命比例最低的存活队友（含自己，满血不算）",
        "6 法师：每次施法最多连放 2 次（伤害仍为 60%）"
      ]
    },
    {
      "id": "class_刺客",
      "name": "刺客",
      "tiers": [
        2,
        4,
        6
      ],
      "effects": [
        "2 刺客：刺客攻击 +25%、暴击率 +25%；开战 1 秒后跳到敌方后排，落地后的第一下普攻必定暴击",
        "4 刺客：普攻斩杀生命不高于 15% 的敌人",
        "6 刺客：斩杀线提高到 25%；每次斩杀回复自己 20% 最大生命"
      ]
    },
    {
      "id": "class_重甲",
      "name": "重甲",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 重甲：重甲防御 +4",
        "4 重甲：重甲防御改为 +8；每 1 点防御让普攻伤害 +2.5%，最多 +60%"
      ]
    },
    {
      "id": "class_辅助",
      "name": "辅助",
      "tiers": [
        2,
        3
      ],
      "effects": [
        "2 辅助：全体友军生命 +35",
        "3 辅助：全体友军生命 +70"
      ]
    },
    {
      "id": "class_术士",
      "name": "术士",
      "tiers": [
        2,
        3
      ],
      "effects": [
        "2 术士：术士的普攻和技能，每次命中附 2 层诅咒",
        "3 术士：诅咒上限提高到 30 层；中诅咒的敌人倒下时，把身上诅咒的一半（向上取整）转给最近的敌人"
      ]
    },
    {
      "id": "class_战士",
      "name": "战士",
      "tiers": [
        2,
        4
      ],
      "effects": [
        "2 战士：战士攻击 +25%；每第 3 次普攻是重击（伤害 +60%），并回复这一击及横扫实际伤害 30% 的生命",
        "4 战士：重击伤害改为 +100%，并横扫主目标周围 1 格的其他敌人（各受这一击 60% 的伤害，同样吸血）"
      ]
    },
    {
      "id": "class_独立",
      "name": "独立",
      "tiers": [],
      "effects": []
    }
  ],
  "champions": [
    {
      "id": "CH_001",
      "name": "骑士",
      "tier": 1,
      "price": 10,
      "origin": "race_人族",
      "class": "class_守卫"
    },
    {
      "id": "CH_002",
      "name": "游侠",
      "tier": 1,
      "price": 10,
      "origin": "race_精灵",
      "class": "class_游侠"
    },
    {
      "id": "CH_003",
      "name": "法师",
      "tier": 3,
      "price": 30,
      "origin": "race_人族",
      "class": "class_法师"
    },
    {
      "id": "CH_004",
      "name": "盗贼",
      "tier": 1,
      "price": 10,
      "origin": "race_兽人",
      "class": "class_刺客"
    },
    {
      "id": "CH_005",
      "name": "矮人勇士",
      "tier": 3,
      "price": 30,
      "origin": "race_矮人",
      "class": "class_重甲"
    },
    {
      "id": "CH_006",
      "name": "圣骑士",
      "tier": 4,
      "price": 50,
      "origin": "race_人族",
      "class": "class_守卫"
    },
    {
      "id": "CH_007",
      "name": "牧师",
      "tier": 2,
      "price": 20,
      "origin": "race_人族",
      "class": "class_辅助"
    },
    {
      "id": "CH_008",
      "name": "暗精灵咒师",
      "tier": 2,
      "price": 20,
      "origin": "race_精灵",
      "class": "class_术士"
    },
    {
      "id": "CH_009",
      "name": "哥布林",
      "tier": 1,
      "price": 10,
      "origin": "race_兽人",
      "class": "class_战士"
    },
    {
      "id": "CH_010",
      "name": "骷髅兵",
      "tier": 1,
      "price": 10,
      "origin": "race_亡灵",
      "class": "class_重甲"
    },
    {
      "id": "CH_011",
      "name": "狼",
      "tier": 2,
      "price": 20,
      "origin": "race_野兽",
      "class": "class_刺客"
    },
    {
      "id": "CH_012",
      "name": "腐化史莱姆",
      "tier": 3,
      "price": 30,
      "origin": "race_亡灵",
      "class": "class_守卫"
    },
    {
      "id": "CH_013",
      "name": "符文剑士",
      "tier": 2,
      "price": 20,
      "origin": "race_矮人",
      "class": "class_战士"
    },
    {
      "id": "CH_014",
      "name": "角鹰射手",
      "tier": 3,
      "price": 30,
      "origin": "race_野兽",
      "class": "class_游侠"
    },
    {
      "id": "CH_015",
      "name": "矮人斧手",
      "tier": 1,
      "price": 10,
      "origin": "race_矮人",
      "class": "class_战士"
    },
    {
      "id": "CH_016",
      "name": "恶魔术士",
      "tier": 1,
      "price": 10,
      "origin": "race_恶魔",
      "class": "class_术士"
    },
    {
      "id": "CH_017",
      "name": "守陵骷髅",
      "tier": 2,
      "price": 20,
      "origin": "race_亡灵",
      "class": "class_守卫"
    },
    {
      "id": "CH_018",
      "name": "兽人步兵",
      "tier": 2,
      "price": 20,
      "origin": "race_兽人",
      "class": "class_重甲"
    },
    {
      "id": "CH_019",
      "name": "兽人盾卫",
      "tier": 2,
      "price": 20,
      "origin": "race_兽人",
      "class": "class_守卫"
    },
    {
      "id": "CH_020",
      "name": "精灵法师",
      "tier": 2,
      "price": 20,
      "origin": "race_精灵",
      "class": "class_法师"
    },
    {
      "id": "CH_021",
      "name": "幽魂盾卫",
      "tier": 3,
      "price": 30,
      "origin": "race_亡灵",
      "class": "class_守卫"
    },
    {
      "id": "CH_022",
      "name": "月影刺客",
      "tier": 3,
      "price": 30,
      "origin": "race_精灵",
      "class": "class_刺客"
    },
    {
      "id": "CH_023",
      "name": "兽人萨满",
      "tier": 3,
      "price": 30,
      "origin": "race_兽人",
      "class": "class_辅助"
    },
    {
      "id": "CH_024",
      "name": "精灵祭司",
      "tier": 3,
      "price": 30,
      "origin": "race_精灵",
      "class": "class_辅助"
    },
    {
      "id": "CH_025",
      "name": "矮人火枪手",
      "tier": 4,
      "price": 50,
      "origin": "race_矮人",
      "class": "class_游侠"
    },
    {
      "id": "CH_026",
      "name": "恶魔巫师",
      "tier": 3,
      "price": 30,
      "origin": "race_恶魔",
      "class": "class_法师"
    },
    {
      "id": "CH_027",
      "name": "唤骨法师",
      "tier": 4,
      "price": 50,
      "origin": "race_亡灵",
      "class": "class_法师"
    },
    {
      "id": "CH_028",
      "name": "怨灵刺客",
      "tier": 4,
      "price": 50,
      "origin": "race_亡灵",
      "class": "class_刺客"
    },
    {
      "id": "CH_029",
      "name": "巨熊战士",
      "tier": 5,
      "price": 100,
      "origin": "race_野兽",
      "class": "class_重甲"
    },
    {
      "id": "CH_030",
      "name": "翠羽游侠",
      "tier": 5,
      "price": 100,
      "origin": "race_精灵",
      "class": "class_游侠"
    },
    {
      "id": "CH_031",
      "name": "影豹刺客",
      "tier": 4,
      "price": 50,
      "origin": "race_野兽",
      "class": "class_刺客"
    },
    {
      "id": "CH_032",
      "name": "焰狱法师",
      "tier": 5,
      "price": 100,
      "origin": "race_恶魔",
      "class": "class_法师"
    },
    {
      "id": "CH_033",
      "name": "深渊术士",
      "tier": 4,
      "price": 50,
      "origin": "race_恶魔",
      "class": "class_术士"
    },
    {
      "id": "CH_034",
      "name": "元素圣灵",
      "tier": 6,
      "price": 200,
      "origin": "race_元素圣灵",
      "class": "class_独立"
    },
    {
      "id": "CH_035",
      "name": "大贤者",
      "tier": 6,
      "price": 200,
      "origin": "race_大贤者",
      "class": "class_独立"
    },
    {
      "id": "CH_036",
      "name": "冥火术士",
      "tier": 5,
      "price": 100,
      "origin": "race_亡灵",
      "class": "class_术士"
    },
    {
      "id": "CH_037",
      "name": "圣光主教",
      "tier": 4,
      "price": 50,
      "origin": "race_人族",
      "class": "class_辅助"
    },
    {
      "id": "CH_038",
      "name": "史莱姆幼体",
      "tier": 1,
      "price": 10,
      "origin": "race_亡灵",
      "class": "class_守卫"
    },
    {
      "id": "CH_039",
      "name": "剑士",
      "tier": 2,
      "price": 20,
      "origin": "race_人族",
      "class": "class_战士"
    },
    {
      "id": "CH_040",
      "name": "猎手",
      "tier": 3,
      "price": 30,
      "origin": "race_人族",
      "class": "class_游侠"
    },
    {
      "id": "CH_041",
      "name": "魔化战士",
      "tier": 2,
      "price": 20,
      "origin": "race_恶魔",
      "class": "class_战士"
    },
    {
      "id": "CH_042",
      "name": "兽人投掷手",
      "tier": 4,
      "price": 50,
      "origin": "race_兽人",
      "class": "class_游侠"
    },
    {
      "id": "CH_043",
      "name": "战争酋长",
      "tier": 5,
      "price": 100,
      "origin": "race_兽人",
      "class": "class_战士"
    },
    {
      "id": "CH_044",
      "name": "野猪",
      "tier": 2,
      "price": 20,
      "origin": "race_野兽",
      "class": "class_重甲"
    },
    {
      "id": "CH_045",
      "name": "梦魇",
      "tier": 5,
      "price": 100,
      "origin": "race_恶魔",
      "class": "class_刺客"
    },
    {
      "id": "CH_046",
      "name": "掘地矮人",
      "tier": 1,
      "price": 10,
      "origin": "race_矮人",
      "class": "class_刺客"
    },
    {
      "id": "CH_047",
      "name": "符文学徒",
      "tier": 1,
      "price": 10,
      "origin": "race_矮人",
      "class": "class_法师"
    },
    {
      "id": "CH_048",
      "name": "剑咏者",
      "tier": 3,
      "price": 30,
      "origin": "race_精灵",
      "class": "class_法师"
    },
    {
      "id": "CH_049",
      "name": "奥术宗师",
      "tier": 5,
      "price": 100,
      "origin": "race_人族",
      "class": "class_法师"
    },
    {
      "id": "CH_050",
      "name": "林地守卫",
      "tier": 2,
      "price": 20,
      "origin": "race_精灵",
      "class": "class_守卫"
    },
    {
      "id": "CH_051",
      "name": "骷髅弓手",
      "tier": 2,
      "price": 20,
      "origin": "race_亡灵",
      "class": "class_游侠"
    },
    {
      "id": "CH_052",
      "name": "符文大匠",
      "tier": 5,
      "price": 100,
      "origin": "race_矮人",
      "class": "class_辅助"
    }
  ]
};
