# Agent 技能与外部工具选型（2026-12-23）

> 背景：评估外部分享帖里的 15 个游戏开发 AI 仓库，只保留适合本项目（Godot 4.5.1 / GDScript / 2D 像素自走棋 / 960×540 / Rika 动画与地图 / Aseprite / 自建 `tools/sim` 面板）的部分。

## 1. 已安装的 OpenCode 技能（`.opencode/skills/`）

来自 **gamedev-skills/awesome-gamedev-agent-skills**（Apache-2.0，约 17k star，固定 commit `2edd54a2af7234030770e862b155057df79988be`，Release 3.1.0）。

只装了 8 个，未装全部 82 个：

| 技能 | 用途 |
|---|---|
| `godot-gdscript` | GDScript 4 静态类型、`@onready`/`@export`、await |
| `godot-nodes-scenes` | 场景树、`.tscn`、autoload、断链/UID 检查（含 `scripts/check_godot_project.py`） |
| `godot-resources` | 自定义 Resource / `.tres` / 数据驱动 |
| `godot-animation` | AnimatedSprite2D、SpriteFrames、Tween（Rika 动画 / VFX） |
| `godot-ui-control` | Control 布局、Theme、焦点（960 UI） |
| `game-ui-ux` | HUD / 菜单流程、安全区、可读性 |
| `godot-audio` | AudioStreamPlayer、bus、循环导入（SFX / P3B BGM） |
| `godot-gdscript-headless-testing` | headless 测试与 CI 门禁，对照现有 `scripts/dev/test_*.gd` |

清单与许可说明见 `.opencode/skills/README.md`、`LICENSE-awesome-gamedev-agent-skills`、`NOTICE-awesome-gamedev-agent-skills`。

### 可选的后续技能

- 需要时再加 `godot-signals-groups`、`godot-shaders`、`godot-tilemap`、`godot-export`、`workflows/game-docs`、`disciplines/audio-design`、`disciplines/game-feel`；仍然不要全装。
- 装法：外部 clone 上游 → 复制 `skills/<分类>/<skill>/` 到 `.opencode/skills/<skill>/`；或 `npx skills add gamedev-skills/awesome-gamedev-agent-skills` 后删掉不需要的。

## 2. 已有 / 可暂缓 / 不用

| 项目 | 判定 | 说明 |
|---|---|---|
| **hi-godot/godot-ai** | 已有 | 项目 `addons/godot_ai` 为 **4.3.1**；上游最新 **4.6.2**（2026-12-15）。新版有 `game_manage` 性能分析、`scene_manage(inherit)`、OpenCode 配置修复。按 AGENTS 约定固定版本、升级走独立 MCP 分支并备份 `~/.config/opencode/opencode.json` |
| **ACE-Music/ACE-Step-1.5** | 以后（P3B） | MIT，本地音乐生成，基础模型 <4GB VRAM；本机 RTX 4060 Laptop 8GB 可跑。项目 audio 目前只有 23 个 SFX，4 首 BGM 在 P3B（`docs/schedule.md`），到时再评估 |
| **htdt/godogen** | 只借参考 | `engine-guide/godot-gdscript.md` 的 `--write-movie` 截图/录屏与静默失败坑值得看；`asset-gen` 偏 GPT 图片/3D/通用音频，不匹配像素/Rika 管线（其自己也提示 1024→64 会糊） |
| **Donchitos/Claude-Code-Game-Studios** | 只借模板 | 78 skills / 49 agents，绑定 Claude Code hooks 与 `.claude/` 流程，不整套装。可参考 `balance-check`、`playtest-report`、`quick-design`、`vertical-slice`、`regression-suite` 的检查清单 |
| **microsoft/playwright** | 可选 | 等 `tools/sim` 面板要进 CI 自动回归时再考虑；当前内置浏览器工具已能 evaluate/screenshot/点击 |
| unity-mcp / opengame / DSH Game Studio / guizang-game-skill | 不用 | 平台不匹配（Unity、Unreal、JS 浏览器小游戏、three.js 单页） |
| mcp-for-blender / blender-skills | 不用 | 3D/Blender 管线；当前是 2D 像素 Aseprite + Rika |
| scenario-labs/skills | 暂不用 | 付费 Scenario API，且与 Rika/Aseprite 管线重叠 |
| universal-modder | 不用 | 面向 PC 游戏 Mod / 逆向 / fal 付费生成，不是自研游戏 |
| Epic Unreal 插件 | 不用 | Unreal 平台 |

## 3. 参考链接（不安装）

- godogen `engine-guide`：https://github.com/htdt/godogen/blob/master/skills/engine-guide/godot-gdscript.md
- Claude-Code-Game-Studios 技能目录：https://github.com/Donchitos/Claude-Code-Game-Studios/tree/main/.claude/skills
- ACE-Step 1.5：https://github.com/ACE-Music/ACE-Step-1.5
- awesome-gamedev-agent-skills：https://github.com/gamedev-skills/awesome-gamedev-agent-skills
