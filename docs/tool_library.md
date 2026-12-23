# 外部工具库（美术 / 表现 / 数据）

> 建立：2026-12-23
> 用途：记录调研过、采用或仅作参考的外部工具，避免重复调研；外部工具默认**不进运行时依赖**。
> 原则：固定版本/commit、记录许可与用途、源码放 `docs/_local/external/`（gitignore）。

## 状态说明

| 状态 | 含义 |
|---|---|
| **已采用** | 进入正式生产流程，文档/脚本已接入 |
| **参考** | 产物或思路可借用，不装进运行时 |
| **评估中** | 先用小样本验证，未定 |
| **不采用** | 已评估，记录原因 |

## 工具清单

| 工具 | 类型 | 许可 | 状态 | 入口 / 说明 |
|---|---|---|---|---|
| Rika 网页 V2 | 角色动画生成 | 服务条款 | **已采用** | `tools/art/ingest_rika_web.py`；`docs/rika_web_animation.md` |
| Rika API 结构图 | 地图生成 | 服务条款 | **已采用** | `tools/rika/rika_client.py`；`docs/map_generation_workflow.md` |
| Aseprite | 像素编辑 / VFX 手修 | 商业授权 | **已采用** | 技能特效按 `docs/skill_vfx_pipeline.md` 手绘/修帧 |
| PerfectPixel（Python） | 像素网格/压缩 | 开源 | **试验/初筛** | `tools/art/perfect_pixel_tool.py`；对比见 `docs/perfectpixel_evaluation.md`，正式 1px 地图管线不接 |
| pixelfx-godot | 像素特效烘焙 | MIT（字体除外） | **参考（优先 A 方案）** | `tools/art/bake_pixelfx.py`；只烘 PNG+`SpriteFrames`，不装 addon；见 `docs/skill_vfx_pipeline.md` §9 |
| **OpenFX** | 浏览器像素 UI/HUD/动效 | MIT（代码）；Onyx 美术除外 | **参考（刚收录）** | 见下节；`python tools/art/openfx.py fetch/serve` |
| aseprite-ai-artist | Aseprite MCP 像素 agent | MIT；需 Aseprite 授权 | **评估中** | 只考虑 32/64 精修，不用于批量；`docs/ai_pixel_pipeline.md` §3 |
| bunnyUFO pixel-pipeline | ComfyUI 像素后处理 | README MIT / GitHub NOASSERTION | **只按文档重写** | 不复制代码；思路见 `docs/ai_pixel_pipeline.md` |
| FrameRonin | 视频转帧 | 仓库未写许可 | **不采用（商用前需确认）** | 记录在 `docs/ai_pixel_pipeline.md` §6 |

## OpenFX（2026-12-23 收录）

- 仓库：https://github.com/selimagirel/OpenFX
- 固定 commit：`cff0db2353d76c956b6a6bf79274ae3bb2cbcfc2`（2026-12-20）
- 许可：**代码 MIT**；`CREDITS.md` 明确 **Onyx 角色美术不随 MIT 授权**，图集图标/字体/压缩库有各自来源
- 形态：纯浏览器静态站（HTML/JS，无构建、无 API key）；本地 `python -m http.server 5230`
- 内容：108 preset / 7 集合（Attack 10、Astral 10、UI 22、HUD 21、Armory 27、Panels 7、Screens 11），不是推文早期写的 93
- 原生尺寸：Screens/Panels 多为 **320×180 / 384×216**、面板 9-slice 32×32；导出 PNG / Sprite Sheet / 分层 + JSON
- 成熟度：仓库很新（3 天）、单作者、无版本发布、无 Godot 插件；JSON 为自定义格式，需要转换

### 本地使用

```bash
python tools/art/openfx.py fetch     # 拉到 docs/_local/external/OpenFX（忽略入库）
python tools/art/openfx.py serve     # http://127.0.0.1:5230/
python tools/art/openfx.py path
```

### 我们的使用边界

- **最适合**：主菜单 / 设置 / 结算 / 图鉴 / 对话等**局外界面**的布局与动效参考；9-slice 面板/边框、HUD 条动效参考
- **不适合直接套**：960 局内战斗 HUD、商店、羁绊、备战席、信息面板（专用 960 布局 + 1px 字体 + 9 槽备战席）
- **不要用**：Onyx 参考角色/原画；默认紫色霓虹风直接上屏
- **若实际采用素材**：锁项目色板（`#0A090F` / 暖橙 / 青蓝等，避开纯黑纯白）、整数倍 Nearest、保留 MIT 声明、导出前核对 `CREDITS.md`
- **不 vendor**：不把整站或 JSON 运行时接进 Godot；只取单张导出/9-slice 到 `assets/`，并记录来源

## 新增外部工具的流程

1. 在本文档加一行（名称/许可/状态/入口）；
2. 固定 commit/tag/版本，记录在文档和脚本里；
3. 先放 `docs/_local/external/<name>/`（忽略），用脚本封装 fetch/serve；
4. 只把验证通过的**产物**放进 `assets/`，不把第三方运行时整包入库；
5. 核对 `LICENSE` / `CREDITS` / 第三方素材许可，写清禁用的角色/字体/图标。
