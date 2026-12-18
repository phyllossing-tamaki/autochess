#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""局内经济模拟器（第一版）。

数据源：docs/economy_table.json（从飞书「经济数值表」同步）。
模拟：3 层 × 12 节点（7 战斗 + 2 事件 + 2 商店/休息 + 1 Boss），固定阶段胜率，
      有限卡池（不放回）、等级概率、利息、保险赔付、升级/刷新/买卖/三合一。

用法：
    python tools/economy/sim.py --runs 1000 --policies level,econ,balanced,reroll
    python tools/economy/sim.py --runs 200 --policy econ --seed 1
    python tools/economy/sim.py --help

输出：tools/economy/out/
    summary.csv                 策略汇总
    trace_<policy>_run0.csv     单局明细
    gold_curves.png             金币曲线（p10/p50/p90）
    level_curves.png            等级曲线
    survival.png                保险存活率
    board_value_curves.png      场上单位总价值曲线（含 800 通关线）
    policy_compare.png          策略终局对比
"""

from __future__ import annotations

import argparse
import csv
import json
import math
import random
import re
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
TABLE_PATH = ROOT / "docs" / "economy_table.json"
OUT_DIR = ROOT / "tools" / "economy" / "out"

RARITY_ORDER = ["普通", "优秀", "卓越", "英雄", "传说", "神话"]
DEFAULT_RARITY_COPIES = {
    "普通": 40,
    "优秀": 30,
    "卓越": 25,
    "英雄": 15,
    "传说": 12,
    "神话": 9,
}
DEFAULT_PROBS = {
    1: [70, 25, 5, 0, 0, 0],
    2: [40, 50, 10, 0, 0, 0],
    3: [14, 30, 40, 15, 1, 0],
    4: [10, 30, 35, 20, 5, 0],
    5: [10, 20, 40, 20, 10, 0],
    6: [5, 10, 25, 40, 18, 2],
    7: [1, 5, 19, 40, 30, 5],
}


def as_int(v, default=0):
    try:
        if v is None or str(v).strip() == "":
            return default
        return int(float(str(v).strip()))
    except Exception:
        return default


def as_list_int(text):
    return [as_int(x) for x in re.findall(r"\d+", str(text))]


def load_sheets():
    data = json.load(open(TABLE_PATH, encoding="utf-8"))
    return {s["name"]: s["rows"] for s in data["sheets"]}


def econ_map(rows):
    out = {}
    for row in rows:
        if len(row) >= 5 and row[0] in ("基础", "收入", "商店", "战斗", "价格"):
            out[str(row[1])] = row[4]
    return out


def parse_interest(text):
    m = re.search(r"每\s*(\d+)\s*金\s*\+(\d+)", str(text))
    cap = re.search(r"上限\s*(\d+)", str(text))
    return (
        as_int(m.group(1), 100) if m else 100,
        as_int(m.group(2), 10) if m else 10,
        as_int(cap.group(1), 50) if cap else 50,
    )


@dataclass
class Config:
    start_gold: int = 200
    start_insurance: int = 3
    bench_slots: int = 9
    base_income: int = 100
    interest_per: int = 100
    interest_step: int = 10
    interest_cap: int = 50
    refresh_cost: int = 25
    xp_cost: int = 50
    xp_per_buy: int = 50
    xp_per_node: int = 20
    comp: list = field(default_factory=lambda: [500, 1000, 2000])
    clear_board_value: int = 800
    event_gold: int = 200
    level_xp: dict = field(default_factory=dict)
    population: dict = field(default_factory=dict)
    shop_slots: dict = field(default_factory=dict)
    probabilities: dict = field(default_factory=dict)
    rarity_cost: dict = field(default_factory=dict)
    sell_mult: list = field(default_factory=lambda: [1.0, 2.9, 8.9])
    win_rates: list = field(default_factory=lambda: [0.85, 0.80, 0.75])
    unit_rarity: dict = field(default_factory=dict)
    unit_cost: dict = field(default_factory=dict)
    unit_total: dict = field(default_factory=dict)
    unit_name: dict = field(default_factory=dict)


def load_config(win_rates=None):
    sheets = load_sheets()
    econ = econ_map(sheets.get("经济总表", []))
    cfg = Config()

    cfg.start_gold = as_int(econ.get("起始金币"), 200)
    cfg.start_insurance = as_int(econ.get("保险单（血量）"), 3)
    cfg.base_income = as_int(econ.get("每回合基础收入"), 100)
    cfg.interest_per, cfg.interest_step, cfg.interest_cap = parse_interest(econ.get("利息", "每 100 金 +10，上限 50"))
    cfg.refresh_cost = as_int(econ.get("刷新费用"), 25)
    cfg.xp_cost = as_int(econ.get("购买经验费用"), 50)
    cfg.xp_per_buy = as_int(econ.get("每次经验"), 50)
    cfg.xp_per_node = as_int(econ.get("每节点自动经验"), 20)
    cfg.comp = as_list_int(econ.get("保险赔付（失去第1/2/3份）", "500/1000/2000")) or [500, 1000, 2000]
    cfg.clear_board_value = as_int(econ.get("通关场上价值"), 800)
    cfg.event_gold = as_int(econ.get("事件等效金币"), 200)
    cfg.rarity_cost = {
        "普通": as_int(econ.get("普通价格"), 100),
        "优秀": as_int(econ.get("优秀价格"), 200),
        "卓越": as_int(econ.get("卓越价格"), 500),
        "英雄": as_int(econ.get("英雄价格"), 900),
        "传说": as_int(econ.get("传说价格"), 1500),
        "神话": as_int(econ.get("神话价格"), 3000),
    }
    cfg.sell_mult = [
        as_int(econ.get("1★ 出售退款"), 100) / 100.0,
        as_int(econ.get("2★ 出售退款"), 290) / 100.0,
        as_int(econ.get("3★ 出售退款"), 890) / 100.0,
    ]
    if win_rates:
        cfg.win_rates = win_rates

    # 等级 / 人口
    for row in sheets.get("等级与人口", []):
        if not row or not str(row[0]).strip().isdigit():
            continue
        lv = as_int(row[0])
        if 1 <= lv <= 7:
            # 表中「升级所需经验」是升到该等级的门槛；转成当前等级 -> 下一级
            if lv >= 2:
                cfg.level_xp[lv - 1] = as_int(row[1], 0)
            cfg.population[lv] = as_int(row[3], lv)

    # 商店概率 / 槽位
    for row in sheets.get("商店概率", []):
        if not row or not str(row[0]).strip().isdigit():
            continue
        lv = as_int(row[0])
        if 1 <= lv <= 7:
            cfg.shop_slots[lv] = as_int(row[1], 5)
            probs = [as_int(x) for x in row[2:8]]
            if sum(probs) > 0:
                cfg.probabilities[lv] = probs
    for lv, probs in DEFAULT_PROBS.items():
        cfg.probabilities.setdefault(lv, probs)
        cfg.shop_slots.setdefault(lv, 5)

    # 卡池数量：先读「按稀有度默认」，再读每个角色；copies 空时用稀有度默认
    pool_rows = sheets.get("卡池数量", [])
    rarity_defaults = dict(DEFAULT_RARITY_COPIES)
    for row in pool_rows:
        if not row or str(row[0]) not in RARITY_ORDER:
            continue
        n = as_int(row[1], 0)
        if n > 0:
            rarity_defaults[str(row[0])] = n

    for row in pool_rows:
        if not row or not str(row[0]).startswith("CH_"):
            continue
        uid = str(row[0])
        name = str(row[1]) if len(row) > 1 else ""
        rarity = str(row[2]) if len(row) > 2 else ""
        if rarity not in RARITY_ORDER:
            continue
        copies = as_int(row[3], 0) if len(row) > 3 else 0
        if copies <= 0:
            copies = rarity_defaults.get(rarity, 20)
        cfg.unit_rarity[uid] = rarity
        cfg.unit_cost[uid] = cfg.rarity_cost.get(rarity, 100)
        cfg.unit_total[uid] = copies
        cfg.unit_name[uid] = name

    if not cfg.unit_total:
        raise SystemExit("卡池为空：请在飞书「卡池数量」页填 rarity 或 copies。")

    return cfg


@dataclass
class RunResult:
    policy: str
    seed: int
    trace: list = field(default_factory=list)
    final_gold: int = 0
    final_level: int = 1
    final_insurance: int = 0
    defeated: bool = False
    cleared: bool = False
    death_node: int = -1
    interest_total: int = 0
    comp_total: int = 0
    gold_earned: int = 0       ## 基础+利息+赔付+事件，不含卖卡返还
    gold_spent: int = 0
    board_value: int = 0
    board_units: int = 0
    xp_spend: int = 0
    reroll_spend: int = 0
    buy_spend: int = 0
    sell_income: int = 0
    three_star: int = 0
    shop_buys: int = 0


class Run:
    def __init__(self, cfg: Config, policy: str, rng: random.Random, seed: int):
        self.cfg = cfg
        self.policy = policy
        self.rng = rng
        self.result = RunResult(policy=policy, seed=seed)

        self.gold = cfg.start_gold
        self.level = 1
        self.xp = 0
        self.insurance = cfg.start_insurance
        self.defeated = False
        self.node_index = 0
        self.node_budget = 0
        self.spent_node = 0
        self.pool = dict(cfg.unit_total)
        self.retired = set()
        self.shop = []
        self.board = []
        self.bench = []

        # 开局 1 级 1 人口：放 1 个最便宜的可用单位
        starters = [u for u in self.pool if self.pool[u] > 0]
        if starters:
            start = min(starters, key=lambda u: (self.cfg.unit_cost[u], u))
            self.pool[start] -= 1
            self.board.append((start, 1))

        self._draw_shop()

    # ---------- 商店 ----------
    def _available_rarities(self):
        out = []
        for r in RARITY_ORDER:
            if any(self.cfg.unit_rarity[u] == r and self.pool.get(u, 0) > 0 for u in self.pool):
                out.append(r)
        return out

    def _draw_card(self):
        rarities = self._available_rarities()
        if not rarities:
            return None
        probs = self.cfg.probabilities.get(min(self.level, 7), DEFAULT_PROBS[min(self.level, 7)])
        weights = []
        for r in RARITY_ORDER:
            if r in rarities:
                weights.append(max(0, probs[RARITY_ORDER.index(r)]))
            else:
                weights.append(0)
        total = sum(weights)
        if total <= 0:
            weights = [1 if r in rarities else 0 for r in RARITY_ORDER]
            total = sum(weights)
        r = self.rng.choices(RARITY_ORDER, weights=weights, k=1)[0]
        candidates = [u for u in self.pool if self.cfg.unit_rarity[u] == r and self.pool[u] > 0]
        if not candidates:
            return None
        uid = self.rng.choice(candidates)
        self.pool[uid] -= 1
        return {"id": uid, "rarity": r, "cost": self.cfg.unit_cost[uid], "bought": False}

    def _return_shop(self):
        for card in self.shop:
            if not card.get("bought") and card["id"] not in self.retired:
                self.pool[card["id"]] += 1
        self.shop = []

    def _draw_shop(self):
        self._return_shop()
        slots = self.cfg.shop_slots.get(min(self.level, 7), 5)
        for _ in range(slots):
            card = self._draw_card()
            if card is None:
                break
            self.shop.append(card)

    # ---------- 单位 ----------
    def _all_units(self):
        return self.board + self.bench

    def _owned(self, uid):
        return [u for u in self._all_units() if u[0] == uid]

    def _copies(self, star):
        return 3 ** (star - 1)

    def _refund(self, uid, star):
        return max(0, int(round(self.cfg.unit_cost.get(uid, 0) * self.cfg.sell_mult[max(0, min(2, star - 1))])))

    def _sell_unit(self, unit):
        uid, star = unit
        if unit in self.board:
            self.board.remove(unit)
        elif unit in self.bench:
            self.bench.remove(unit)
        self.gold += self._refund(uid, star)
        self.result.sell_income += self._refund(uid, star)
        if star < 3:
            self.pool[uid] = min(self.cfg.unit_total.get(uid, self.pool.get(uid, 0)), self.pool.get(uid, 0) + self._copies(star))
        else:
            self.pool[uid] = 0
            self.retired.add(uid)

    def _retire(self, uid):
        self.pool[uid] = 0
        self.retired.add(uid)

    def _merge(self):
        changed = True
        while changed:
            changed = False
            for star in (1, 2):
                for uid in sorted({u[0] for u in self._all_units()}):
                    same = [u for u in self._all_units() if u[0] == uid and u[1] == star]
                    if len(same) < 3:
                        continue
                    for u in same[:3]:
                        if u in self.board:
                            self.board.remove(u)
                        else:
                            self.bench.remove(u)
                    self.bench.append((uid, star + 1))
                    if star + 1 == 3:
                        self._retire(uid)
                        self.result.three_star += 1
                    changed = True
                    break
                if changed:
                    break

    def _fill_board(self):
        pop = max(0, self.cfg.population.get(min(self.level, 7), self.level))
        units = sorted(self._all_units(), key=lambda u: (u[1], self.cfg.unit_cost.get(u[0], 0)), reverse=True)
        self.board = units[:pop]
        self.bench = units[pop:]
        while len(self.bench) > self.cfg.bench_slots:
            low = min(self.bench, key=lambda u: (u[1], self.cfg.unit_cost.get(u[0], 0)))
            self._sell_unit(low)

    def _buy_card(self, card):
        if card.get("bought"):
            return False
        if not self._can_spend(card["cost"]):
            return False
        uid = card["id"]
        dup = len(self._owned(uid)) > 0
        pop = self.cfg.population.get(min(self.level, 7), self.level)
        space = len(self.bench) < self.cfg.bench_slots or len(self.board) < pop
        if not dup and not space:
            return False
        if not self._spend_gold(card["cost"]):
            return False
        self.result.buy_spend += card["cost"]
        self.result.shop_buys += 1
        card["bought"] = True
        self.bench.append((uid, 1))
        self._merge()
        self._fill_board()
        return True

    # ---------- 策略 ----------
    def _interest_reserve(self):
        """保留当前利息档：每 100 金一档，上限 500；至少留 50。"""
        per = max(1, self.cfg.interest_per)
        bracket = (self.gold // per) * per
        cap_gold = max(0, self.cfg.interest_cap // max(1, self.cfg.interest_step) * per)
        return min(cap_gold, max(50, bracket))

    def _node_budget(self):
        # 刷新流在 d 牌阶段允许花光金币；其它策略只花“不影响利息”的部分
        if self.policy == "reroll" and self.result.three_star < 2:
            return max(0, self.gold)
        return max(0, self.gold - self._interest_reserve())

    def _can_spend(self, cost):
        return self.spent_node + cost <= self.node_budget

    def _spend_gold(self, cost):
        if not self._can_spend(cost):
            return False
        self.gold -= cost
        self.spent_node += cost
        self.result.gold_spent += cost
        return True

    def _has_star(self, rarity, min_star):
        return any(
            self.cfg.unit_rarity.get(uid) == rarity and star >= min_star
            for uid, star in self._all_units()
        )

    def _late_mode(self):
        """经济/平衡：到达对应人口且核心卡 2★ 后，允许继续升级并买高费卡。"""
        if self.policy == "econ":
            return self.level >= 5 and self._has_star("英雄", 2)
        if self.policy == "balanced":
            return self.level >= 4 and self._has_star("卓越", 2)
        return False

    def _focus(self):
        if self.policy == "level":
            return ["神话", "传说", "英雄", "卓越", "优秀", "普通"]
        if self.policy == "econ":
            if self._late_mode():
                return ["神话", "传说", "英雄", "卓越"]
            return ["英雄", "卓越", "优秀", "普通"]
        if self.policy == "balanced":
            if self._late_mode():
                return ["神话", "传说", "英雄", "卓越"]
            return ["卓越", "优秀", "普通"]
        return ["神话", "传说", "英雄", "卓越", "优秀", "普通"]

    def _rarity_rank(self, rarity):
        focus = self._focus()
        return focus.index(rarity) if rarity in focus else 99

    def _target_level(self):
        if self.policy == "level":
            return 6
        if self.policy == "econ":
            return 6 if self._late_mode() else 5
        if self.policy == "balanced":
            return 6 if self._late_mode() else 4
        if self.policy == "reroll":
            return 6 if self.result.three_star >= 2 else 3
        return 4

    def _gain_exp(self, amount):
        if amount <= 0:
            return
        self.xp += amount
        while self.level < 6:
            need = self.cfg.level_xp.get(self.level, 0)
            if need <= 0 or self.xp < need:
                break
            self.xp -= need
            self.level += 1
        self._fill_board()

    def _buy_xp(self):
        target = self._target_level()
        while self.level < min(6, target) and self._can_spend(self.cfg.xp_cost):
            if not self._spend_gold(self.cfg.xp_cost):
                break
            self.result.xp_spend += self.cfg.xp_cost
            self._gain_exp(self.cfg.xp_per_buy)

    def _buy_shop(self):
        focus = self._focus()
        cards = [
            c for c in self.shop
            if not c.get("bought") and c["rarity"] in focus
        ]
        cards.sort(key=lambda c: (
            0 if len(self._owned(c["id"])) > 0 else 1,
            self._rarity_rank(c["rarity"]),
            -c["cost"],
        ))
        for card in cards:
            self._buy_card(card)

    def _reroll(self):
        # 刷新流在 2 个 3★ 前可以花光金币
        if self.policy == "reroll" and self.result.three_star < 2:
            self._drain_rerolls(50, 0)
            return
        # 其它策略/后期：把 500 以上的剩余预算用于刷新找牌
        self._drain_rerolls(50, self._interest_reserve())

    def _drain_rerolls(self, limit, reserve):
        rolls = 0
        while rolls < limit and self._can_spend(self.cfg.refresh_cost):
            if self.gold - self.cfg.refresh_cost < reserve:
                return
            if not self._spend_gold(self.cfg.refresh_cost):
                return
            self.result.reroll_spend += self.cfg.refresh_cost
            self._draw_shop()
            self._buy_shop()
            rolls += 1

    def _spend(self):
        self.node_budget = self._node_budget()
        self.spent_node = 0
        self._buy_xp()
        self._buy_shop()
        self._reroll()
        self._buy_shop()
        self._merge()
        self._fill_board()

    def _board_value(self):
        return sum(self.cfg.unit_cost.get(uid, 0) * self._copies(star) for uid, star in self.board)

    # ---------- 节点 ----------
    def play_node(self, node_type, stage, node_index):
        start_gold = self.gold
        interest = min(self.cfg.interest_cap, (start_gold // self.cfg.interest_per) * self.cfg.interest_step)
        self.gold += interest
        self.result.interest_total += interest
        self.result.gold_earned += interest

        base = self.cfg.base_income if node_type in ("battle", "boss") else 0
        self.gold += base
        self.result.gold_earned += base

        event_gold = 0
        if node_type == "event":
            event_gold = self.cfg.event_gold
            self.gold += event_gold
            self.result.gold_earned += event_gold

        win = None
        comp = 0
        if node_type in ("battle", "boss"):
            win = self.rng.random() < self.cfg.win_rates[min(stage, len(self.cfg.win_rates) - 1)]
            if not win:
                if self.insurance > 0:
                    lost_index = self.cfg.start_insurance - self.insurance
                    self.insurance -= 1
                    if 0 <= lost_index < len(self.cfg.comp):
                        comp = self.cfg.comp[lost_index]
                        self.gold += comp
                        self.result.comp_total += comp
                        self.result.gold_earned += comp
                else:
                    # 0 保险仍可继续；再失败一次才出局
                    self.defeated = True

        self._spend()

        # 每个节点自动获得经验（不花金币）；0 保险但不 defeated 时也算完成节点
        xp_auto = 0
        if not self.defeated:
            xp_auto = self.cfg.xp_per_node
            self._gain_exp(xp_auto)

        board_value = self._board_value()
        self.result.trace.append({
            "node": node_index,
            "stage": stage + 1,
            "type": node_type,
            "win": "" if win is None else int(win),
            "gold_start": start_gold,
            "interest": interest,
            "base": base,
            "event": event_gold,
            "comp": comp,
            "xp_auto": xp_auto,
            "spent": self.spent_node,
            "gold_end": self.gold,
            "level": self.level,
            "xp": self.xp,
            "insurance": self.insurance,
            "defeated": int(self.defeated),
            "board": len(self.board),
            "board_value": board_value,
            "bench": len(self.bench),
            "shop_buys": self.result.shop_buys,
        })

        if self.defeated:
            return False
        self._draw_shop()
        return True

    def finish(self):
        self.result.final_gold = self.gold
        self.result.final_level = self.level
        self.result.final_insurance = self.insurance
        self.result.defeated = self.defeated
        self.result.board_value = self._board_value()
        self.result.board_units = len(self.board)
        self.result.cleared = (not self.defeated and self.result.board_value >= self.cfg.clear_board_value)
        if self.defeated:
            self.result.death_node = self.node_index
        return self.result


def build_nodes(rng):
    nodes = []
    for stage in range(3):
        types = ["battle"] * 7 + ["event"] * 2 + ["shop_rest"] * 2
        rng.shuffle(types)
        types.append("boss")
        for t in types:
            nodes.append((stage, t))
    return nodes


def run_one(cfg, policy, seed):
    rng = random.Random(seed)
    run = Run(cfg, policy, rng, seed)
    nodes = build_nodes(rng)
    for i, (stage, node_type) in enumerate(nodes):
        run.node_index = i
        if not run.play_node(node_type, stage, i):
            break
    return run.finish()


def summary_row(results):
    n = len(results)
    survivors = [r for r in results if not r.defeated]
    cleared = [r for r in results if r.cleared]
    final_gold = [r.final_gold for r in results]
    final_level = [r.final_level for r in results]
    final_ins = [r.final_insurance for r in results]
    deaths = [r.death_node for r in results if r.death_node >= 0]
    losses = [sum(1 for row in r.trace if row.get("win") == 0) for r in results]
    surv_gold = [r.final_gold for r in survivors] or [0]
    surv_level = [r.final_level for r in survivors] or [0]
    surv_board = [r.board_value for r in survivors] or [0]
    clear_board = [r.board_value for r in cleared] or [0]
    clear_units = [r.board_units for r in cleared] or [0]
    return {
        "runs": n,
        "survival": len(survivors) / n,
        "clear_rate": len(cleared) / n,
        "avg_final_gold": float(np.mean(final_gold)),
        "p10_final_gold": float(np.percentile(final_gold, 10)),
        "p50_final_gold": float(np.percentile(final_gold, 50)),
        "p90_final_gold": float(np.percentile(final_gold, 90)),
        "avg_final_gold_surv": float(np.mean(surv_gold)),
        "p50_final_gold_surv": float(np.percentile(surv_gold, 50)),
        "avg_level": float(np.mean(final_level)),
        "avg_level_surv": float(np.mean(surv_level)),
        "avg_insurance": float(np.mean(final_ins)),
        "avg_losses": float(np.mean(losses)),
        "avg_death_node": float(np.mean(deaths)) if deaths else -1.0,
        "avg_gold_earned": float(np.mean([r.gold_earned for r in results])),
        "avg_gold_spent": float(np.mean([r.gold_spent for r in results])),
        "avg_board_value": float(np.mean([r.board_value for r in results])),
        "avg_board_value_surv": float(np.mean(surv_board)),
        "avg_board_value_clear": float(np.mean(clear_board)),
        "p10_board_value_clear": float(np.percentile(clear_board, 10)),
        "p50_board_value_clear": float(np.percentile(clear_board, 50)),
        "p90_board_value_clear": float(np.percentile(clear_board, 90)),
        "max_board_value_clear": float(np.max(clear_board)),
        "avg_board_units_clear": float(np.mean(clear_units)),
        "avg_interest": float(np.mean([r.interest_total for r in results])),
        "avg_comp": float(np.mean([r.comp_total for r in results])),
        "avg_xp_spend": float(np.mean([r.xp_spend for r in results])),
        "avg_reroll_spend": float(np.mean([r.reroll_spend for r in results])),
        "avg_buy_spend": float(np.mean([r.buy_spend for r in results])),
        "avg_sell_income": float(np.mean([r.sell_income for r in results])),
        "avg_shop_buys": float(np.mean([r.shop_buys for r in results])),
        "avg_three_star": float(np.mean([r.three_star for r in results])),
    }


def simulate(cfg, policies, runs, seed):
    """跑多策略多局，返回 {policy: [RunResult]}。"""
    all_results = {}
    for pi, policy in enumerate(policies):
        results = [run_one(cfg, policy, seed + pi * 100000 + i) for i in range(runs)]
        all_results[policy] = results
    return all_results


def summary_rows(all_results):
    rows = []
    for policy, results in all_results.items():
        row = {"policy": policy}
        row.update(summary_row(results))
        rows.append(row)
    return rows


def _clean_series(arr):
    return [None if (x is None or (isinstance(x, float) and math.isnan(x))) else round(float(x), 3) for x in arr]


def _matrix(results, field, max_nodes):
    vals = np.full((len(results), max_nodes), np.nan)
    for i, r in enumerate(results):
        for j, row in enumerate(r.trace):
            vals[i, j] = row.get(field, np.nan)
    return vals


def curves_data(all_results, cfg=None):
    max_nodes = max(len(r.trace) for results in all_results.values() for r in results)
    out = {"nodes": list(range(1, max_nodes + 1)), "policies": {}}
    for policy, results in all_results.items():
        gold = _matrix(results, "gold_end", max_nodes)
        level = _matrix(results, "level", max_nodes)
        board = _matrix(results, "board_value", max_nodes)
        survival = []
        for j in range(max_nodes):
            alive = 0
            for r in results:
                if j < len(r.trace) and not r.trace[j].get("defeated", 0):
                    alive += 1
            survival.append(alive / max(1, len(results)))
        out["policies"][policy] = {
            "gold_mean": _clean_series(np.nanmean(gold, axis=0)),
            "gold_p10": _clean_series(np.nanpercentile(gold, 10, axis=0)),
            "gold_p90": _clean_series(np.nanpercentile(gold, 90, axis=0)),
            "level_mean": _clean_series(np.nanmean(level, axis=0)),
            "board_mean": _clean_series(np.nanmean(board, axis=0)),
            "board_p10": _clean_series(np.nanpercentile(board, 10, axis=0)),
            "board_p90": _clean_series(np.nanpercentile(board, 90, axis=0)),
            "survival": [round(x, 4) for x in survival],
        }
    if cfg is not None:
        out["clear_board_value"] = cfg.clear_board_value
    return out


def write_outputs(cfg, all_results, out_dir):
    import warnings

    warnings.filterwarnings("ignore", category=RuntimeWarning)
    out_dir.mkdir(parents=True, exist_ok=True)
    policies = list(all_results.keys())

    # summary
    rows = []
    for policy, results in all_results.items():
        row = {"policy": policy}
        row.update(summary_row(results))
        rows.append(row)
    with open(out_dir / "summary.csv", "w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)

    # sample trace
    for policy, results in all_results.items():
        with open(out_dir / f"trace_{policy}_run0.csv", "w", newline="", encoding="utf-8-sig") as f:
            w = csv.DictWriter(f, fieldnames=list(results[0].trace[0].keys()))
            w.writeheader()
            w.writerows(results[0].trace)

    # curves
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    max_nodes = max(len(r.trace) for results in all_results.values() for r in results)
    node_x = list(range(1, max_nodes + 1))

    def curve(results, field_name):
        vals = np.full((len(results), max_nodes), np.nan)
        for i, r in enumerate(results):
            for j, row in enumerate(r.trace):
                vals[i, j] = row[field_name]
        return vals

    plt.figure(figsize=(10, 5))
    for policy, results in all_results.items():
        vals = curve(results, "gold_end")
        mean = np.nanmean(vals, axis=0)
        p10 = np.nanpercentile(vals, 10, axis=0)
        p90 = np.nanpercentile(vals, 90, axis=0)
        xs = np.arange(1, len(mean) + 1)
        plt.plot(xs, mean, label=f"{policy} mean")
        plt.fill_between(xs, p10, p90, alpha=0.12)
    plt.xlabel("node")
    plt.ylabel("gold")
    plt.title("Gold curve (mean, p10-p90)")
    plt.grid(alpha=0.25)
    plt.legend()
    plt.tight_layout()
    plt.savefig(out_dir / "gold_curves.png", dpi=150)
    plt.close()

    plt.figure(figsize=(10, 4))
    for policy, results in all_results.items():
        vals = curve(results, "level")
        plt.plot(np.arange(1, max_nodes + 1), np.nanmean(vals, axis=0), label=policy)
    plt.xlabel("node")
    plt.ylabel("level")
    plt.title("Level curve")
    plt.grid(alpha=0.25)
    plt.legend()
    plt.tight_layout()
    plt.savefig(out_dir / "level_curves.png", dpi=150)
    plt.close()

    plt.figure(figsize=(8, 4))
    for policy, results in all_results.items():
        survival = np.array([
            sum(1 for r in results if j < len(r.trace) and not r.trace[j].get("defeated", 0)) / max(1, len(results))
            for j in range(max_nodes)
        ])
        plt.plot(np.arange(1, max_nodes + 1), survival, label=policy)
    plt.xlabel("node")
    plt.ylabel("survival")
    plt.title("Insurance survival")
    plt.grid(alpha=0.25)
    plt.legend()
    plt.tight_layout()
    plt.savefig(out_dir / "survival.png", dpi=150)
    plt.close()

    plt.figure(figsize=(10, 5))
    for policy, results in all_results.items():
        vals = curve(results, "board_value")
        mean = np.nanmean(vals, axis=0)
        p10 = np.nanpercentile(vals, 10, axis=0)
        p90 = np.nanpercentile(vals, 90, axis=0)
        xs = np.arange(1, len(mean) + 1)
        plt.plot(xs, mean, label=f"{policy} mean")
        plt.fill_between(xs, p10, p90, alpha=0.10)
    plt.axhline(cfg.clear_board_value, color="#d9534f", linestyle="--", linewidth=1.2,
                label=f"clear gate {cfg.clear_board_value}")
    plt.xlabel("node")
    plt.ylabel("board value (gold)")
    plt.title("Board value curve (1x/3x/9x cost, mean p10-p90)")
    plt.grid(alpha=0.25)
    plt.legend()
    plt.tight_layout()
    plt.savefig(out_dir / "board_value_curves.png", dpi=150)
    plt.close()

    # policy compare bars
    plt.figure(figsize=(8, 4))
    names = [r["policy"] for r in rows]
    golds = [r["avg_final_gold"] for r in rows]
    levels = [r["avg_level"] for r in rows]
    x = np.arange(len(names))
    plt.bar(x - 0.2, golds, width=0.4, label="final gold")
    plt.bar(x + 0.2, [v * 100 for v in levels], width=0.4, label="level x100")
    plt.xticks(x, names)
    plt.title("Policy comparison")
    plt.legend()
    plt.tight_layout()
    plt.savefig(out_dir / "policy_compare.png", dpi=150)
    plt.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=1000)
    ap.add_argument("--policies", default="level,econ,balanced,reroll")
    ap.add_argument("--policy", default="")
    ap.add_argument("--seed", type=int, default=20261210)
    ap.add_argument("--out", default=str(OUT_DIR))
    ap.add_argument("--win-rates", default="")
    args = ap.parse_args()

    win_rates = [float(x) for x in args.win_rates.split(",")] if args.win_rates else None
    cfg = load_config(win_rates)
    policies = [args.policy] if args.policy else [p.strip() for p in args.policies.split(",") if p.strip()]

    all_results = {}
    for pi, policy in enumerate(policies):
        results = [run_one(cfg, policy, args.seed + pi * 100000 + i) for i in range(args.runs)]
        all_results[policy] = results
        row = summary_row(results)
        print(
            f"{policy:8s} runs={row['runs']:5d} "
            f"survive={row['survival']:.1%} "
            f"clear={row['clear_rate']:.1%} "
            f"clear_board={row['avg_board_value_clear']:.0f} "
            f"(p10={row['p10_board_value_clear']:.0f}, p50={row['p50_board_value_clear']:.0f}, p90={row['p90_board_value_clear']:.0f}, units={row['avg_board_units_clear']:.1f}) "
            f"gold={row['avg_final_gold']:.0f} (p10={row['p10_final_gold']:.0f}, p90={row['p90_final_gold']:.0f}) "
            f"win_gold={row['avg_final_gold_surv']:.0f} "
            f"lv={row['avg_level']:.2f}/{row['avg_level_surv']:.2f} "
            f"loss={row['avg_losses']:.2f} "
            f"death={row['avg_death_node']:.1f} "
            f"interest={row['avg_interest']:.0f} "
            f"comp={row['avg_comp']:.0f} "
            f"xp={row['avg_xp_spend']:.0f} reroll={row['avg_reroll_spend']:.0f} buy={row['avg_buy_spend']:.0f}"
        )

    out_dir = Path(args.out)
    write_outputs(cfg, all_results, out_dir)
    print(f"输出：{out_dir}")


if __name__ == "__main__":
    main()
