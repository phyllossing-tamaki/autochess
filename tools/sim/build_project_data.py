#!/usr/bin/env python3
"""把项目现状数据（data/characters.json、probabilities.json、synergies.json + Economy 常量）
       生成为模拟器可直接加载的 `tools/sim/data_project.js`。

数据口径（2026-12-10 定版，见 docs/economy_values.md §0 / scripts/data/economy.gd / scripts/run/run_state.gd）：
  - 稀有度价格 10/20/30/50/100/200（普通/优秀/卓越/英雄/传说/神话）
  - 起始金币 50、起始 1 级（基础 6 级，彩蛋 7 级）、人口 = 等级 + 3（Lv1 初始 4 人口；Lv6 常规 9 人口、Lv7 彩蛋 10 人口）
  - 每回合基础收入 100、利息每 100 +10 上限 50、每节点自动 20 XP；每节点免费开 1 店（battle_960._continue_after_settle → _roll_shop）
  - 刷新 25、买经验 50 金 / 50 XP、升级经验 200/400/800/1600/2800（1→6 级）
  - 备战席 8 格、商店 5 格
  - 卡池副本上限（Economy.RARITY_COPIES）：普通 20 / 优秀 15 / 卓越 12 / 英雄 9 / 传说 9 / 神话 9（RunState.card_pool，按副本余量加权抽）
  - 出售退款：1★ 100% / 2★ 290% / 3★ 890%（按投入扣 10% 手续费），并按 1/3/9 张退回牌池
  - 羁绊：读取 data/synergies.json（17 条：15 条常规 8 种族 + 7 职业，档位 1~5 档不等；2 条独立神话 1 档）

用法：
    python tools/sim/build_project_data.py
"""
from __future__ import annotations

import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATA = os.path.join(ROOT, "data")
OUT = os.path.join(ROOT, "tools", "sim", "data_project.js")

RARITIES = ["普通", "优秀", "卓越", "英雄", "传说", "神话"]
RARITY_PRICES = [10, 20, 30, 50, 100, 200]
LEVEL_UP_COST = [200, 400, 800, 1600, 2800]  # 1→2 … 5→6；6→7 为彩蛋等级（无常规经验门槛）
ODDS_KEYS = ["p_common", "p_good", "p_excellent", "p_hero", "p_legend", "p_myth"]


def read_json(name):
    p = os.path.join(DATA, name)
    with open(p, "r", encoding="utf-8") as f:
        return json.load(f)


def synergy_defs(syn_rows, name):
    """从 synergies.json 里找 name 对应的档位/效果；空则返回 ([], [])。"""
    for s in syn_rows:
        if str(s.get("name_zh", "")).strip() != name:
            continue
        tiers, effects = [], []
        for k in (1, 2, 3, 4, 5):
            c = str(s.get(f"tier{k}_count", "")).strip()
            if not c:
                continue
            try:
                n = int(float(c))
            except ValueError:
                continue
            if n <= 0:
                continue
            tiers.append(n)
            eff = str(s.get(f"tier{k}_effect", "")).strip() or str(s.get(f"tier{k}_effect_id", "")).strip()
            effects.append(eff or "（效果未填）")
        if tiers:
            return tiers, effects
    return [], []


def main():
    chars = read_json("characters.json")
    probs = sorted(read_json("probabilities.json"), key=lambda r: int(r.get("level", 0)))
    syn_rows = read_json("synergies.json")

    champions = []
    races, classes = [], []
    for c in chars:
        name = str(c.get("name_zh", "")).strip()
        if not name:
            continue
        rarity = str(c.get("rarity", "")).strip()
        if rarity not in RARITIES:
            rarity = RARITIES[0]
        tier = RARITIES.index(rarity) + 1
        cost = c.get("cost")
        try:
            price = int(cost)
        except (TypeError, ValueError):
            price = 0
        if price <= 0:
            price = RARITY_PRICES[tier - 1]
        race = str(c.get("race", "")).strip()
        cls = str(c.get("class", "")).strip()
        champions.append({
            "id": str(c.get("id", "")),
            "name": name,
            "tier": tier,
            "price": price,
            "origin": "race_" + race,
            "class": "class_" + cls,
        })
        if race and race not in races:
            races.append(race)
        if cls and cls not in classes:
            classes.append(cls)

    # 起源 = 种族；职业 = 职业（按当前数据出现顺序；人类/兽人/…）
    origins = []
    for r in races:
        tiers, effects = synergy_defs(syn_rows, r)
        origins.append({"id": "race_" + r, "name": r, "tiers": tiers, "effects": effects})
    cls_defs = []
    for k in classes:
        tiers, effects = synergy_defs(syn_rows, k)
        cls_defs.append({"id": "class_" + k, "name": k, "tiers": tiers, "effects": effects})

    levels = []
    for r in probs:
        lv = int(r.get("level", len(levels) + 1))
        odds = [int(r.get(k, 0) or 0) for k in ODDS_KEYS]
        xp_to_next = LEVEL_UP_COST[lv - 1] if 1 <= lv <= len(LEVEL_UP_COST) else 0
        levels.append({"level": lv, "xpToNext": xp_to_next, "odds": odds})

    n = len(champions)
    by_tier = {RARITIES[i]: 0 for i in range(len(RARITIES))}
    for ch in champions:
        by_tier[RARITIES[ch["tier"] - 1]] += 1
    total_slots = len(chars)

    obj = {
        "meta": {
            "id": "project",
            "name": "项目现状 · %d 棋 / 6 稀有度 / %d 级" % (n, len(levels)),
            "note": "由 tools/sim/build_project_data.py 从 data/characters.json、probabilities.json、synergies.json 生成；口径见 scripts/data/economy.gd / docs/economy_values.md（2026-12-10 定版，2026-12-18 补：刷新 25、卡池副本 20/15/12/9/9/9、出售退池、每节点免费开 1 店）。"
                    "已填 %d/%d 槽（%s）；羁绊 %d 条。" % (n, total_slots, "、".join("%s%d" % (k, v) for k, v in by_tier.items() if v), len(syn_rows)),
        },
        "rules": {
            "shopSlots": int(probs[0].get("shop_slots", 5)) if probs else 5,
            "refreshCost": 25,
            "xpCost": 50,
            "xpGain": 50,
            "copiesByCost": [20, 15, 12, 9, 9, 9],   # 普通/优秀/卓越/英雄/传说/神话（Economy.RARITY_COPIES）
            "startGold": 50,
            "startLevel": 1,
            "startPopulation": 4,            # 初始人口 4（方案 A：人口 = 等级 + 3）
            "popOffset": 3,                  # Economy.POP_OFFSET
            "benchSlots": 8,                 # RunState.BENCH_SLOTS = 8
            "sellMult": [1.0, 2.9, 8.9],     # Economy.SELL_REFUND_MULT（出售退回牌池由 app.js 按 1/3/9 处理）
            "round": {"gold": 100, "xp": 20, "interest": {"per": 100, "step": 10, "cap": 50}, "freeShop": True},
            "poolLabel": "已填 %d/%d 槽" % (n, total_slots),
        },
        "tiers": [
            {"name": RARITIES[i], "price": RARITY_PRICES[i]} for i in range(len(RARITIES))
        ],
        "levels": levels,
        "origins": origins,
        "classes": cls_defs,
        "champions": champions,
    }

    body = "/* 自动生成：python tools/sim/build_project_data.py（请勿手改） */\nwindow.SIM_DATA_PROJECT = " + json.dumps(obj, ensure_ascii=False, indent=2) + ";\n"
    with open(OUT, "w", encoding="utf-8") as f:
        f.write(body)
    print("写出: %s" % OUT)
    print("  champions=%d (已填/总槽 %d/%d)  origins=%d  classes=%d  levels=%d  tiers=%d" % (n, n, total_slots, len(origins), len(cls_defs), len(levels), len(RARITIES)))
    print("  稀有度分布:", by_tier)
    print("  级概率: " + " | ".join("L%d %s" % (l["level"], "/".join(str(x) for x in l["odds"])) for l in levels))


if __name__ == "__main__":
    if sys.platform == "win32":
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass
    main()
