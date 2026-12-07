# -*- coding: utf-8 -*-
class_name AnimTiming
extends RefCounted
## 攻速 → 动画播放速度 的对齐工具。
##
## 原则：**逻辑主导**。伤害/冷却仍由 BattleSim 的 tick 决定，动画只负责跟随；
## 动画 clip 时长与攻击间隔不一致时，用 AnimatedSprite2D.speed_scale 拉伸/压缩。
##
## speed_scale = clip_seconds / interval_seconds
## - interval 更短（攻速快）→ speed_scale > 1，动画加速；
## - interval 更长（攻速慢）→ speed_scale < 1，动画放慢；
## - 超出 [MIN_SCALE, MAX_SCALE] 时截断，避免抽搐/定格。

const MIN_SCALE := 0.5
const MAX_SCALE := 2.5


static func clip_seconds(frames: SpriteFrames, anim: StringName) -> float:
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var count := frames.get_frame_count(anim)
	var fps := frames.get_animation_speed(anim)
	if count <= 0 or fps <= 0.0:
		return 0.0
	return float(count) / fps


static func scale_for_interval(frames: SpriteFrames, anim: StringName, interval: float,
		lo: float = MIN_SCALE, hi: float = MAX_SCALE) -> float:
	if interval <= 0.0:
		return 1.0
	var clip := clip_seconds(frames, anim)
	if clip <= 0.0:
		return 1.0
	return clampf(clip / interval, lo, hi)
