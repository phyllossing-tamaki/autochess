# -*- coding: utf-8 -*-
## 正式流程（选路 / 结局 / 结算）界面文字集中表，方便以后翻译。
class_name RunFlowText
extends RefCounted

# 选路面板
const ROUTE_TITLE := "第 %d/%d 回合 · 选择对手"
const ROUTE_VIEW_BOARD := "看棋盘"
const ROUTE_COLLAPSED_BUTTON := "选择对手"
const ROUTE_TIER_NORMAL := "普通"
const ROUTE_TIER_HARD := "困难"
const ROUTE_TIER_BOSS := "Boss"
const ROUTE_SYNERGY_PREFIX := "羁绊："
const ROUTE_SYNERGY_NONE := "无"
const ROUTE_REWARD_BASE := "赢：1 件基础装备"
const ROUTE_REWARD_HARD := "+50 金"
const ROUTE_BOSS_CLEAR := "打赢即通关，只有一次机会"
const ROUTE_BOSS_ONCE := "只有一次机会"
const ROUTE_BOSS_INSURANCE := "剩余保险 %d 份"
const ROUTE_BOSS_OTHERS := "其他单位"
const ROUTE_BOSS_NAME := "九头蛇"
const ROUTE_SKILL_NONE := "无主动技能"
const ROUTE_SKILL_PREFIX := "技能·%s：%s"
const ROUTE_MONSTER := "怪物"
const ROUTE_TOOLTIP_META := "%s · %d★"
const ROUTE_TOOLTIP_STATS := "生命 %d  攻击 %d  防御 %d"
const ROUTE_TOOLTIP_COMBAT := "攻速 %.2f 次/秒  射程 %d  法力 %d"
const ROUTE_TOOLTIP_SKILL := "技能：%s"
const ROUTE_TOOLTIP_SKILL_NONE := "技能：" + ROUTE_SKILL_NONE

# 结算文字
const SETTLE_HEADER := "第 %d/%d 回合 · %s · %s（%s）"
const SETTLE_TIMEOUT := "超时：30 秒内没打完，按失败算"
const SETTLE_HARD_BONUS := "困难奖励 +%d 金"
const SETTLE_WIN := "胜利"
const SETTLE_LOSE := "失败"

# 结局画面
const END_TITLE_CLEARED := "任务完成"
const END_TITLE_STAGE_END := "第 1 段结束"
const END_TITLE_GAME_OVER := "保险用尽"
const END_STAGE_END_SUB := "未击败%s"
const END_GAME_OVER_SUB := "倒在第 %d/%d 回合，输给 %s（%s）"
const END_SUMMARY_INSURANCE := "剩余保险 %d 份"
const END_SUMMARY_LOSSES := "输掉 %d 场"
const END_SUMMARY_SYNERGY := "已激活羁绊：%s"
const END_SUMMARY_TOP_DAMAGE := "伤害最高：%s %d"
const END_SUMMARY_TOP_DAMAGE_NONE := "伤害最高：无"
const END_ROSTER_TITLE := "最终阵容"
const END_ROSTER_EMPTY := "无"
const END_BUTTON_RESTART := "再来一局"
const END_BUTTON_MENU := "回主菜单"

# 主菜单
const MENU_TITLE := "迷宫探索有限公司"
const MENU_CONTINUE := "继续"
const MENU_NEW_GAME := "新开局"
const MENU_QUIT := "退出"
const MENU_SOUND_ON := "声音：开"
const MENU_SOUND_OFF := "声音：关"
const MENU_SAVE_BROKEN := "存档已损坏，无法继续"
const MENU_SAVE_OLD := "存档版本不同，无法继续"
const MENU_LOAD_FAIL := "无法读取存档"
const MENU_CONFIRM_OVERWRITE := "会覆盖当前这局（%s）"
const MENU_CONFIRM_OK := "确定新开局"
const MENU_CONFIRM_CANCEL := "取消"

# 暂停菜单（Esc）
const PAUSE_TITLE := "暂停"
const PAUSE_SAVED := "进度已自动保存"
const PAUSE_SAVED_BATTLE := "进度已自动保存，回来后这场从头播放"
const PAUSE_CONTINUE := "继续游戏"
const PAUSE_TO_MENU := "回主菜单"

# 对局提示
const HINT_LEFT_HALF := "只能放在左边 4 列"
const HINT_SAVE_FAIL := "存档写入失败"
