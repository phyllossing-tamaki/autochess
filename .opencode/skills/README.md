# 本项目的 OpenCode 技能（第三方）

## 来源

从 [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) 挑选 8 个技能，固定到：

- commit：`2edd54a2af7234030770e862b155057df79988be`（Release 3.1.0，2026-12-21）
- 许可：Apache-2.0（见 `LICENSE-awesome-gamedev-agent-skills`、`NOTICE-awesome-gamedev-agent-skills`）
- 安装日期：2026-12-23

只装了与本项目（Godot 4 2D 像素自走棋）相关的子集，**没有安装全部 82 个技能和 router**。

## 已安装（8 个）

| 技能目录 | 上游路径 | 本项目用途 |
|---|---|---|
| `godot-gdscript/` | `skills/godot/godot-gdscript` | GDScript 4 类型、@onready/@export、await 等 |
| `godot-nodes-scenes/` | `skills/godot/godot-nodes-scenes` | 场景树、`.tscn`、autoload、断链/UID 检查脚本 |
| `godot-resources/` | `skills/godot/godot-resources` | 自定义 Resource / `.tres` / 数据驱动 |
| `godot-animation/` | `skills/godot/godot-animation` | AnimatedSprite2D、SpriteFrames、Tween（Rika 动画/VFX 接入） |
| `godot-ui-control/` | `skills/godot/godot-ui-control` | Control 布局、锚点、Theme、焦点（960 UI） |
| `game-ui-ux/` | `skills/disciplines/game-ui-ux` | HUD/菜单流程、可读性、安全区 |
| `godot-audio/` | `skills/godot/godot-audio` | AudioStreamPlayer、bus、循环导入（SFX / P3B BGM） |
| `godot-gdscript-headless-testing/` | `skills/godot/godot-gdscript-headless-testing` | headless 测试与 CI 门禁（对照现有 `scripts/dev/test_*.gd`） |

## 更新 / 移除

- 更新：在外部重新 clone 上游，按上表覆盖对应目录；先看 `CHANGELOG.md`，只保留需要的技能。
- 移除：直接删除对应技能目录，不会影响项目代码和 `data/`。
- 其他参考（未安装）：`docs/agent_skills.md` §3。
