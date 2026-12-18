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
