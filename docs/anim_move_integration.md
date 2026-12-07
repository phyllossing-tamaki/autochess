# 格间移动插值 + 跑动动画接入（battle_960）

> 日期：2026-12-08 · 相关：`docs/rika_web_animation.md`、`docs/anim_qa.md`
> 代码：`scripts/scenes/battle_960.gd`、`assets/sprites/units/anim/knight_run/`

## 1. 目标

逻辑层（`BattleSim`）仍是 1 格 / 3 tick 的离散移动；视觉层把每一步插值成 0.3s，
并在移动期间播放 10 帧跑动循环（30fps = 0.33s），避免“整格瞬移”。

## 2. 实现

### 2.1 移动插值

`_on_tick()` 在 `sim.step()` 前后对比每个单位的 `(x, y)`：

- 变了就记录 `_move_anim[u] = {from, to, t, dur, dir}`
- `from` 用**旧格**脚底（逻辑坐标此时已更新，不能直接读 `_foot_point(u)`）
- `dur = move_ticks × 0.1s`（默认 3 tick = 0.3s）
- `dir = sign(to.x - from.x)`，用于跑动 `flip_h`

显示脚底由 `_unit_draw_foot(u)` 计算：有移动记录时线性插值，否则等于 `_foot_point(u)`。
`_process()` 只在有移动时逐帧推进 `t` 并调用 `_update_visuals()`（10Hz 的 tick 不足以平滑）。

以下全部改用插值后的脚底，保证画面与交互一致：

- 单位贴图 `_place_by_content` / `_sync_anim`
- 影子 `_draw()`、攻速演示文字
- 右键命中 `_view_foot()` / `_unit_at_screen()`

### 2.2 跑动 sprite

- 帧目录：`res://assets/sprites/units/anim/knight_run/frames`（10 帧，30fps，循环）
- `_run_views: Dictionary[BattleUnit -> AnimatedSprite2D]`，与静态 sprite 分开
- 移动中：静态 sprite / idle AnimatedSprite 隐藏，跑动 sprite 显示并 `play(&"run")`
- 停下：跑动隐藏、`frame = 0`，静态 sprite 恢复
- 锚点用首帧 `get_used_rect()`，脚底对齐；`flip_h` 时按纹理宽度镜像 x 锚点
- `anim_mode`（网页 idle/attack/cast）和 `units64` 正式模式都支持骑士跑动

### 2.3 命中

- 身体矩形 `Rect2(foot.x - w * 0.5, foot.y - h, w, h).grow(1.0)`：把脚底线包进去
  （`Rect2.has_point` 不含右/下边界，之前点在脚底会漏到格子兜底）
- 跑动中 `_view_foot()` 优先返回 `_unit_draw_foot()`，避免读静态 sprite 的旧位置
- `_sync_anim()` 不再强制 `visible = is_alive()`，可见性统一由 `_update_visuals()` 决定

## 3. 预览/验证

```bash
# 6 格跑动预览场景（只留骑士 + 石魔像）
godot --path . --script res://scripts/dev/capture_battle_960_run.gd -- \
  res://docs/_local/run_preview/f res://scenes/dev/battle_960_run_preview.tscn 70 0.033 1

# 生成对话预览（放大裁剪 + 动图 WebP + contact sheet）
python tools/art/make_chat_preview.py --dir docs/_local/run_preview \
  --out docs/_local/run_preview/preview.webp --crop 200,190,580,110 --scale 2 --duration 33

# 逐 tick 校验移动/跑动切换（无需实时 Timer）
godot --headless --path . -s res://scripts/dev/check_run_move.gd

# 回归
godot --headless --path . -s res://scripts/dev/test_hit_test.gd    # 7/7
godot --headless --path . -s res://scripts/dev/test_battle.gd      # 17/17
```

实测：骑士 6 格约 1.9s（3 tick/格），跑动帧每格约一轮（0.3s ≈ 10 帧 @30fps）。
正式战斗里骑士通常只走 1–2 格就进入攻击距离，跑动只覆盖接敌前的一小段。

## 4. 后续

- 其它单位（游侠 / 法师 / 怪物）目前没有跑动帧：逻辑仍插值，贴图保持静态
- 若后续补跑动帧，把目录加进 `_run_views` 的构建即可，不需要改移动逻辑
- 网页动画流程仍按 `docs/rika_web_animation.md`：抠底 → 补描边 → 静帧调色板锁色 → 入库
