# 子会话进度面板

`docs/progress/panel.html` 是一个自包含面板：列出当前会话的所有子会话（子代理），显示
状态（进行中/已完成/异常）、耗时、步骤数、token、最后活动，以及**结构化结论**（要点、标签、指标、表格）。

结论内容来自 `docs/progress/nodes.json`（人工整理的面板文案），不是把 Markdown 报告原文贴到页面上；
会话库只负责自动提供状态 / 步骤 / token / 最后活动。没在 `nodes.json` 里配置的节点，会回退成
“自动摘录”（把最后一条助手回复去掉 Markdown 符号后列成要点）。

## 重新生成

```powershell
python tools\progress\panel.py
```

- 默认读取环境变量 `OPENCODE_SESSION_ID` 指向的会话；也可以 `--session ses_xxx` 指定。
- 只读 `~/.local/share/opencode/opencode.db`，不写任何会话数据。
- 生成后用任意浏览器打开 `docs/progress/panel.html`（在 OpenCode 里可以直接用内置浏览器打开这个文件）。
- 子会话跑完后重新执行一次命令（或刷新页面前重新生成）即可看到新结论。

## nodes.json 结构

```json
{
  "overview": {
    "title": "《魔王终局》三模式速览",
    "columns": ["", "V1", "V3", "V6"],
    "rows": [["定位", "…", "…", "…"], ["规模", "…", "…", "…"]]
  },
  "nodes": [
    {
      "session_id": "ses_xxx",
      "title": "V1 模式",
      "subtitle": "一句话定位",
      "tags": ["独立入口", "宝库防守"],
      "metrics": [{ "label": "随从", "value": "124" }, { "label": "财宝", "value": "148" }],
      "blocks": [
        { "type": "text", "text": "一段说明" },
        { "type": "chips", "title": "8 条主线", "items": ["…", "…"] },
        { "type": "bullets", "title": "核心结论", "items": ["…", "…"] },
        { "type": "kv", "title": "口径", "items": [["随从", "124"], ["财宝", "148"]] },
        { "type": "table", "title": "对比", "columns": ["项目", "V1", "V6"], "rows": [["…", "…", "…"]] },
        { "type": "note", "text": "提醒/风险" }
      ],
      "report": "docs/research/eob_V1.md"
    }
  ]
}
```

- `blocks[].type` 取 `text` / `chips` / `bullets` / `kv` / `table` / `note`。
- `session_id` 对应 opencode 子会话；可只写 `report`（会自动转成“报告原文”链接）或只写 `title` 等做覆盖。
- 不带 `session_id` 的条目作为“手动节点”显示（用 `id` 当 key）。
- `status` / `status_kind` 不写就由会话库自动判断（`status_kind`：`run` / `done` / `fail` / `idle`）。

## 数据来源

- `session_v2`：标题、agent、模型、时间、token、`time_busy`/`time_idle`/`idle_outcome`（判断状态）、`parent_id`（子会话关系）。
- `session_message`：`type='assistant'` 统计步骤数。
- `session_part`：`type='text'` 取结论正文（仅用于回退摘录）；`type='tool'` 显示最后工具调用。

## 子会话管理面板（2026-12-23）

`docs/progress/panel.html`（`tools/progress/panel.py`）仍是**只读进度/结论面板**。
如果需要**管理/操作子会话**（命名、作用、目前任务、优先级、计划队列、发送指令、中断、新建、纳管），使用本地交互面板：

```powershell
python tools\progress\manager_server.py
# 打开 http://127.0.0.1:8787/
```

- 清单持久化在 `docs/progress/sessions.json`（当前纳管：`角色格位影响（相邻光环）系统`、`BD 与内容层补全（角色/装备/事件）`）。
- 数据来自本机 OpenCode HTTP API（从 `~/.config/opencode/service.json` 读取凭据，仅在服务端使用，不下发浏览器；自动探测 `opencode-cli` 监听端口，默认 28894）。
- 面板能力：
  - 查看每个纳管子会话：命名、作用、目前任务、状态（运行中/空闲/完成/失败）、优先级、最后活动、token/花费、最后一条助手回复；
  - **保存信息**：修改命名/作用/目前任务/优先级/标签/计划队列/状态备注（可选同步改 OpenCode 会话标题）；
  - **安排任务**：给子会话发送消息（`POST /api/session/{id}/prompt`）、逐条发送队列项、中断运行（`POST /api/session/{id}/interrupt`）；
  - **新建子会话**：填写命名/作用/目前任务/初始指令后创建独立会话并启动；
  - **未纳管会话**：列出项目目录 `D:/自走棋` 下其他会话，可一键纳管；从清单移除不会删除 OpenCode 会话。
- 面板操作实时作用到 OpenCode 会话（会启动模型/消耗 token）；本机只监听 `127.0.0.1`。
- 旧的进度/结论文档仍写 `docs/progress/nodes.json` + `python tools\progress\panel.py`；管理面板的改名/任务/队列写 `docs/progress/sessions.json`，两者互不覆盖。

### 界面改版（2026-12-23）

- **首页「总览」签页**：简洁单列会话列表（状态点、命名、优先级/状态、作用、目前任务、更新时间）；顶部新建子会话；底部折叠「未纳管会话」；点击任意行进入详情。
- **每个纳管子会话一个独立签页**（签页带运行状态点）：左侧「会话信息与任务编排 + 计划队列」，右侧「当前状态/最后回复 + 安排任务/发消息 + 中断」；新建后自动跳到新签页。
- 详情页有未保存改动时切换会确认；编辑期间暂停自动刷新并提示；首页/签页/详情共享同一 `docs/progress/sessions.json`。
