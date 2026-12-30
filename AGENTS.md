# 项目上下文（opencode 会自动读取）

## 项目
- 类型：像素风自走棋（Auto Chess）独立游戏
- 引擎：**Godot 4.x**，脚本语言 **GDScript**
- 渲染：`gl_compatibility`（2D 像素，兼容性优先）
- **正式运行时：960×540**（`scenes/main.tscn` 是主菜单和入口：带有效 `--bd=` 直接进 `battle_960.tscn` 试玩，否则显示主菜单；正式流程由 `battle_960.gd` 的 `run_flow` 打开，默认关，只有主菜单会打开它并设存档路径），窗口 1920×1080（整数 2×），`viewport` 拉伸 + `keep`，纹理过滤 **Nearest**；棋盘 8×4 为**透视棋盘**，坐标一律走 `BoardProjection`（`assets/sprites/maps/hd2d_v6/projection.json`），不要再写 `ORIGIN + cell*64`；界面在 `scripts/ui/battle_hud_960.gd`，字号只用 12 / 24，普通单位 **64 画布 / 内容 52**，Boss **128 / 内容 88**
- 1920 场景、旧 64px 平面地图（a2_*）和旧角色图集已于 2026-12-26 删除，需要时从 git 历史找

## 目录约定
- `scenes/`   场景（.tscn）
- `scripts/`  GDScript（.gd）
- `assets/sprites/` 像素图集、精灵
- `assets/audio/`   BGM / 音效
- `assets/fonts/`   位图字体
- `data/`     棋子 / 羁绊 / 关卡等配置（优先 json 或 .tres）

## 常用命令
本机未把 Godot 装到系统 PATH；项目自带便携版在 `tools/godot/`（仅 `.bat` 脚本入库，编辑器 exe 已在 .gitignore 忽略，每台机器各自放置）。
- 编辑器打开：`godot --path . --editor` 或 `tools\godot\editor.bat`
- 直接运行：`godot --path .` 或 `tools\godot\run.bat`
- 无窗口导入（CI/校验资源）：`godot --headless --path . --import` 或 `tools\godot\import.bat`
- 运行测试：`godot --headless --path . -s addons/gut/gut_cmdln.gd`（若接入 GUT）
- 关键：GitHub 需走本机代理 `http://127.0.0.1:7897`（已写入 git 全局 `http.https://github.com.proxy`）

## 代码风格
- 遵循 Godot 官方 GDScript 风格指南；缩进用 **制表符（Tab）**
- 节点用 `@onready var x: Type = $Path`，类型注解尽量补全
- 信号用 `signal_name.connect(_on_x)` 的新式写法
- 命名：节点/文件 snake_case，类 `class_name` 用 PascalCase

## 开发约定
- 改动 .gd/.tscn 后建议在 Godot 编辑器内确认无报错再提交
- 内置浏览器预览 HTML 时，`<img>` **不能跨出页面所在目录**（`../` 会被 `oc-preview://` 代理拦成 `ERR_FAILED`）；把图复制到页面同目录/子目录，或用本地 HTTP 服务打开
- 美术风格/像素规格/资产验收以 `docs/art_style_guide.md` 为准；**角色动画走 Rika 网页 V2**（入库 `tools/art/ingest_rika_web.py`，流程见 `docs/rika_web_animation.md`）；**地图走 Rika API 结构图**（`tools/rika/rika_client.py map`，流程见 `docs/map_generation_workflow.md`；网页地图仅备选）
- **解包 / 逆向 / 竞品拆解等分析类任务**：直接新开独立会话（子会话）执行，主会话只保留结论与产物路径，避免中间输出污染上下文
- **子节点（子智能体 / 子会话）的模型（用户 2026-12-31 定）**：用户说“开子节点”或主会话自己要派活时，默认一律用 DeepSeek，创建时必须显式写 `model: opencode-go/deepseek-v4.1-flash#max`（不写会继承主会话的模型）；**不要用 Claude Opus 开子节点**，除非用户当次点名要求

## 双设备同步（重要）
- 仓库：GitHub 私有仓库 + **Git LFS**
- **绝不提交** `.godot/`、`export_presets.cfg`（已在 .gitignore）
- 开始工作前：`git pull --rebase`
- 收工前：`git add -A && git commit -m "..." && git push`
- 新机器首次：`git clone <url>` 后执行 `git lfs pull`
- 二进制美术资源走 LFS；不要手动修改 LFS 指针文件
- `.tscn` / `.tres` 为文本格式，冲突时手动合并，勿用并集合并
- 每次切换设备前务必提交并推送，避免两端各自修改同一场景

## 工作日志（飞书）
- 文档：**工作日志** → https://my.feishu.cn/wiki/D8UNwjAzIiTRBpkOsHMcINMznEP
- 约定：每次收工 `git commit + push` 后，在飞书「工作日志」文档**按日期追加**一条记录，说明当日完成的工作与改动，并附本次提交信息（commit 短 hash + 一句话）。
- 追加位置：文档末尾（按日期递增，最新在最后）。
- 相关工具与凭据：见 `tools/feishu/`；凭据放仓库根 `.env`（已 gitignore）。

## 数据管线（飞书 → 代码）
- 子表（两行表头：第 1 行英文 key、第 2 行中文；数据从第 3 行起）→ `tools/feishu/export.mjs` 导出为 `data/*.json` → `DataLoader`（autoload）读取。
- 字段名必须与表头英文 key 一致；跨表关联统一走 `id` / `effect_id`。
- id 前缀：`EQP_`装备 `ITM_`道具 `REL_`遗物 `SYN_`羁绊 `SKL_`技能 `CB_`公司福利 `EFF_`效果 `OCC_`职业病 `CLS_`条款（本地表 `data/clauses.json`，不进飞书）。
- 运行：`node tools/feishu/export.mjs`；校验：`godot --headless --path . -s res://scripts/dev/validate_data.gd`。

## MCP（Godot AI 插件）使用安全约定
- 插件位置：`addons/godot_ai/`（Godot AI，MCP 服务器）。连上 opencode 后，AI 可直接操作**实时编辑器**（场景/节点/资源/脚本/地砖/UI/日志/截图等），**改动范围大、能改项目**。
- **启用/使用前必须提交**：先让 `git status` 干净；大改动前 `git commit` 做检查点。
- **分支隔离**：MCP 相关改动放独立分支（如 `ai/godot-mcp`），验证后再合并主线。
- **只读先行**：先查场景树/日志/文件，再动手；改动小步进行，每步 `git diff` 审查。
- **不把二进制资源交给 MCP**：图集/音频走 LFS，用 Aseprite/文件替换。
- **双设备**：不要在两端同时开 MCP 改同一场景；切换设备前 `commit + push`。
- **服务收紧**：MCP 服务仅绑定 `127.0.0.1`，不对外；用完在面板停服务。
- **依赖来源**：`uv` 用官方渠道安装；服务版本固定（`godot-ai==4.3.1`），不要改成 latest。
- **换机必做（uvx 可见性）**：插件用 `CliFinder` 找 `uvx.exe`，只查固定目录（`~/.local/bin`、`%LOCALAPPDATA%\Programs\uv`、`%ProgramFiles%\uv` 等），**不搜 PATH、也不搜 `WinGet\Links`**。新设备装完 uv 后，把 `uv.exe` + `uvx.exe` 复制到 `%USERPROFILE%\.local\bin`，否则面板报「No godot-ai server command was found」、MCP 起不来（编辑器日志里插件已加载但 8000 端口无监听）。
- **配置备份**：Configure 会写 `~/.config/opencode/opencode.json`，改前先备份；用完可 Remove。
- **回滚**：`git restore .` / `git clean -fd` / `git reset --hard <checkpoint>`（确认后再用）。
