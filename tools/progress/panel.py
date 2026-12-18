#!/usr/bin/env python3
"""子会话进度面板生成器。

读取本机 opencode 会话库（只读）+ docs/progress/nodes.json（人工整理的结论块），
渲染成一个自包含 HTML 面板：状态 / 步骤 / token / 最后活动 自动来自会话库，
结论用结构化卡片（要点、标签、指标、表格）展示，不再把 Markdown 原文糊在页面上。

用法：
    python tools/progress/panel.py                 # 当前会话的子会话（OPENCODE_SESSION_ID）
    python tools/progress/panel.py --session ses_xxx
    python tools/progress/panel.py --out docs/progress/panel.html

nodes.json 结构见 docs/progress/README.md。
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import sqlite3
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_DB = os.path.join(os.path.expanduser("~"), ".local", "share", "opencode", "opencode.db")
DEFAULT_OUT = os.path.join(ROOT, "docs", "progress", "panel.html")
MANIFEST = os.path.join(ROOT, "docs", "progress", "nodes.json")

TEMPLATE = r"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>子会话进度面板</title>
<style>
  :root { --bg:#0f1117; --card:#171a22; --card2:#12151c; --line:#272b36; --text:#e6e8ee; --muted:#8b90a0;
          --run:#3b82f6; --done:#22c55e; --fail:#ef4444; --idle:#a855f7; --accent:#7cc4ff; }
  * { box-sizing: border-box; }
  body { margin:0; background:var(--bg); color:var(--text);
         font:14px/1.65 "Segoe UI", "Microsoft YaHei", system-ui, sans-serif; }
  header { padding:22px 28px 6px; }
  h1 { margin:0 0 4px; font-size:21px; letter-spacing:.3px; }
  .sub { color:var(--muted); font-size:12px; }
  .sub code { color:#c9d1d9; }
  .wrap { padding:14px 28px 36px; max-width:1500px; }
  .bar { display:flex; gap:10px; flex-wrap:wrap; margin-bottom:14px; }
  .stat { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:8px 16px; min-width:104px; }
  .stat b { display:block; font-size:19px; }
  .stat span { color:var(--muted); font-size:12px; }
  .panel { background:var(--card); border:1px solid var(--line); border-radius:12px; padding:14px 18px 16px; margin-bottom:16px; overflow-x:auto; }
  .panel h2 { margin:0 0 10px; font-size:15px; }
  table.ov { border-collapse:collapse; width:100%; font-size:13px; }
  table.ov th, table.ov td { border:1px solid var(--line); padding:7px 10px; text-align:left; vertical-align:top; }
  table.ov th { background:#1c2029; color:#cfd4e0; white-space:nowrap; }
  table.ov td:first-child { color:var(--muted); white-space:nowrap; }
  .filters { display:flex; gap:8px; margin:0 0 14px; align-items:center; flex-wrap:wrap; }
  .filters button { background:var(--card); color:var(--text); border:1px solid var(--line);
                    border-radius:999px; padding:4px 14px; cursor:pointer; font-size:12px; }
  .filters button.on { border-color:var(--run); background:#16223a; }
  main { display:grid; grid-template-columns:repeat(auto-fill,minmax(560px,1fr)); gap:16px; align-items:start; }
  .card { background:var(--card); border:1px solid var(--line); border-radius:12px; padding:18px 20px; }
  .head { display:flex; align-items:flex-start; gap:12px; justify-content:space-between; }
  .title { font-weight:650; font-size:17px; }
  .subtitle { color:var(--muted); font-size:12.5px; margin-top:2px; }
  .badge { white-space:nowrap; font-size:12px; border-radius:999px; padding:2px 11px; border:1px solid; }
  .badge.run { color:var(--run); border-color:var(--run); background:#0f1d36; }
  .badge.done { color:var(--done); border-color:var(--done); background:#0f2418; }
  .badge.fail { color:var(--fail); border-color:var(--fail); background:#2a1214; }
  .badge.idle { color:var(--idle); border-color:var(--idle); background:#1f1430; }
  .meta { color:var(--muted); font-size:12px; margin:8px 0 4px; display:flex; flex-wrap:wrap; gap:3px 12px; }
  .meta code { color:#c9d1d9; }
  .progtext { font-size:12px; color:var(--muted); }
  .tags { display:flex; gap:6px; flex-wrap:wrap; margin:10px 0 0; }
  .tag { font-size:12px; color:#b9c2d6; background:#1e2330; border:1px solid var(--line); border-radius:6px; padding:1px 8px; }
  .metrics { display:grid; grid-template-columns:repeat(auto-fill,minmax(112px,1fr)); gap:8px; margin:12px 0 0; }
  .m { background:var(--card2); border:1px solid var(--line); border-radius:8px; padding:6px 10px; }
  .m b { display:block; font-size:15px; color:#f0f3fa; }
  .m span { color:var(--muted); font-size:11.5px; }
  .blk { margin-top:12px; }
  .bh { font-size:12.5px; font-weight:600; color:#cfd6e6; margin-bottom:6px; letter-spacing:.2px; }
  .p { margin:12px 0 0; color:#dfe3ec; }
  ul { margin:4px 0 0; padding-left:18px; }
  li { margin:3px 0; color:#dfe3ec; }
  .chips { display:flex; gap:6px; flex-wrap:wrap; }
  .chip { font-size:12px; color:#d7e6ff; background:#16223a; border:1px solid #27375a; border-radius:999px; padding:2px 10px; }
  .note { background:#221a0d; border:1px solid #4a3a17; color:#f0d49a; border-radius:8px; padding:8px 12px; margin-top:12px; font-size:12.5px; }
  table.tb { border-collapse:collapse; width:100%; font-size:12.5px; }
  table.tb th, table.tb td { border:1px solid var(--line); padding:5px 8px; text-align:left; vertical-align:top; }
  table.tb th { background:#1c2029; }
  .foot { margin-top:14px; padding-top:10px; border-top:1px dashed var(--line); font-size:12px; color:var(--muted); display:flex; gap:12px; flex-wrap:wrap; }
  .foot a { color:var(--accent); }
  .empty { color:var(--muted); padding:24px; }
</style>
</head>
<body>
<header>
  <h1>子会话进度面板</h1>
  <div class="sub" id="sub"></div>
</header>
<div class="wrap">
  <div class="bar" id="stats"></div>
  <div id="overview"></div>
  <div class="filters" id="filters"></div>
  <main id="cards"></main>
</div>
<script id="data" type="application/json">__DATA__</script>
<script>
(function () {
  const D = JSON.parse(document.getElementById("data").textContent);
  const esc = s => String(s == null ? "" : s).replace(/[&<>"]/g, c => ({ "&":"&amp;", "<":"&lt;", ">":"&gt;", '"':"&quot;" }[c]));
  document.getElementById("sub").innerHTML =
    "生成于 " + esc(D.generated_at) + " · 当前会话 <code>" + esc(D.root.id) + "</code> " +
    (D.root.title ? "「" + esc(D.root.title) + "」" : "") +
    " · 重新生成：<code>python tools/progress/panel.py</code>";

  const nodes = D.nodes || [];

  // 顶部速览表
  if (D.overview && D.overview.rows && D.overview.rows.length) {
    const ov = D.overview;
    let h = '<div class="panel"><h2>' + esc(ov.title || "速览") + '</h2><table class="ov"><thead><tr>' +
      ov.columns.map(c => '<th>' + esc(c) + '</th>').join("") + '</tr></thead><tbody>' +
      ov.rows.map(r => '<tr>' + r.map((c, i) => i === 0 ? '<td>' + esc(c) + '</td>' : '<td>' + esc(c) + '</td>').join("") + '</tr>').join("") +
      '</tbody></table></div>';
    document.getElementById("overview").innerHTML = h;
  }

  const counts = { "run": 0, "done": 0, "fail": 0, "idle": 0 };
  nodes.forEach(n => { counts[n.status_kind] = (counts[n.status_kind] || 0) + 1; });
  document.getElementById("stats").innerHTML =
    '<div class="stat"><b>' + nodes.length + '</b><span>节点总数</span></div>' +
    '<div class="stat"><b>' + counts.run + '</b><span>进行中</span></div>' +
    '<div class="stat"><b>' + counts.done + '</b><span>已完成</span></div>' +
    '<div class="stat"><b>' + (counts.fail + counts.idle) + '</b><span>其它</span></div>';

  const filters = [["all", "全部"], ["run", "进行中"], ["done", "已完成"], ["other", "其它"]];
  let cur = "all";
  const fbox = document.getElementById("filters");
  filters.forEach(([k, label]) => {
    const b = document.createElement("button");
    b.textContent = label; b.dataset.k = k;
    b.onclick = () => { cur = k; [...fbox.children].forEach(x => x.classList.toggle("on", x.dataset.k === k)); render(); };
    fbox.appendChild(b);
  });
  fbox.children[0].classList.add("on");

  function blockHtml(b) {
    if (!b || !b.type) return "";
    if (b.type === "text") return '<p class="p">' + esc(b.text) + '</p>';
    if (b.type === "note") return '<div class="note">' + esc(b.text) + '</div>';
    if (b.type === "chips") {
      return '<div class="blk">' + (b.title ? '<div class="bh">' + esc(b.title) + '</div>' : "") +
        '<div class="chips">' + (b.items || []).map(x => '<span class="chip">' + esc(x) + '</span>').join("") + '</div></div>';
    }
    if (b.type === "bullets") {
      return '<div class="blk">' + (b.title ? '<div class="bh">' + esc(b.title) + '</div>' : "") +
        '<ul>' + (b.items || []).map(x => '<li>' + esc(x) + '</li>').join("") + '</ul></div>';
    }
    if (b.type === "kv") {
      return '<div class="blk">' + (b.title ? '<div class="bh">' + esc(b.title) + '</div>' : "") +
        '<table class="tb"><tbody>' + (b.items || []).map(p => '<tr><th>' + esc(p[0]) + '</th><td>' + esc(p[1]) + '</td></tr>').join("") + '</tbody></table></div>';
    }
    if (b.type === "table") {
      return '<div class="blk">' + (b.title ? '<div class="bh">' + esc(b.title) + '</div>' : "") +
        '<table class="tb"><thead><tr>' + (b.columns || []).map(c => '<th>' + esc(c) + '</th>').join("") + '</tr></thead><tbody>' +
        (b.rows || []).map(r => '<tr>' + r.map(c => '<td>' + esc(c) + '</td>').join("") + '</tr>').join("") + '</tbody></table></div>';
    }
    return "";
  }

  // 没有人工结论块时：把自动抓到的最后一条助手文本转成可读要点（不直接糊 Markdown）
  function autoBlocks(n) {
    const raw = (n.conclusion || "").trim();
    if (!raw) return '<div class="blk"><div class="bh">' + (n.status_kind === "run" ? "最新进展" : "结论") + '</div><div class="progtext">（暂无文本内容）</div></div>';
    const lines = raw.split(/\r?\n/).map(s => s.replace(/^[\s>*\-]+/, "").replace(/`/g, "").replace(/\*\*/g, "").trim()).filter(Boolean).slice(0, 12);
    return '<div class="blk"><div class="bh">' + (n.status_kind === "run" ? "最新进展（自动摘录）" : "结论（自动摘录）") + '</div><ul>' +
      lines.map(x => '<li>' + esc(x) + '</li>').join("") + '</ul></div>';
  }

  function render() {
    const list = nodes.filter(n => cur === "all" || (cur === "other" ? (n.status_kind === "fail" || n.status_kind === "idle") : n.status_kind === cur));
    document.getElementById("cards").innerHTML = list.length ? list.map(n => `
      <div class="card">
        <div class="head">
          <div>
            <div class="title">${esc(n.title)}</div>
            ${n.subtitle ? '<div class="subtitle">' + esc(n.subtitle) + '</div>' : ""}
          </div>
          <span class="badge ${esc(n.status_kind)}">${esc(n.status)}</span>
        </div>
        <div class="meta">
          ${n.session_id ? "<code>" + esc(n.session_id) + "</code>" : ""}
          ${n.agent ? "<span>agent: " + esc(n.agent) + "</span>" : ""}
          ${n.model ? "<span>" + esc(n.model) + "</span>" : ""}
          ${n.duration ? "<span>耗时 " + esc(n.duration) + "</span>" : ""}
          ${n.steps != null ? "<span>步骤 " + n.steps + "</span>" : ""}
          ${n.tokens ? "<span>" + esc(n.tokens) + "</span>" : ""}
          ${n.updated_at ? "<span>最后活动 " + esc(n.updated_at) + "</span>" : ""}
        </div>
        ${n.progress ? '<div class="progtext">' + esc(n.progress) + '</div>' : ""}
        ${(n.tags && n.tags.length) ? '<div class="tags">' + n.tags.map(t => '<span class="tag">' + esc(t) + '</span>').join("") + '</div>' : ""}
        ${(n.metrics && n.metrics.length) ? '<div class="metrics">' + n.metrics.map(m => '<div class="m"><b>' + esc(m.value) + '</b><span>' + esc(m.label) + '</span></div>').join("") + '</div>' : ""}
        ${(n.blocks && n.blocks.length) ? n.blocks.map(blockHtml).join("") : autoBlocks(n)}
        <div class="foot">
          ${(n.reports && n.reports.length) ? n.reports.map(r => '<span>报告原文：<a href="' + esc(r.href) + '">' + esc(r.path) + '</a></span>').join("") : ""}
          ${n.session_id ? '<span>会话：<code>' + esc(n.session_id) + '</code></span>' : ""}
        </div>
      </div>`).join("") : '<div class="empty">没有匹配的节点</div>';
  }
  render();
})();
</script>
</body>
</html>
"""


def fmt_time(ms):
    if not ms:
        return ""
    return dt.datetime.fromtimestamp(ms / 1000).strftime("%m-%d %H:%M:%S")


def fmt_dur(ms):
    if not ms or ms < 0:
        return ""
    s = int(ms / 1000)
    h, s = divmod(s, 3600)
    m, s = divmod(s, 60)
    return ("%dh" % h if h else "") + ("%dm" % m if m else "") + ("%ds" % s if s or (not h and not m) else "")


def report_href(path):
    p = str(path).replace("\\", "/")
    rest = p.split("docs/", 1)[1] if "docs/" in p else p
    return "../" + rest


def load_children(con, parent_id):
    con.row_factory = sqlite3.Row
    return con.execute(
        "select * from session_v2 where parent_id=? order by time_created", (parent_id,)
    ).fetchall()


def child_info(con, row, now_ms):
    sid = row["id"]
    info = {
        "session_id": sid,
        "title": row["title"] or sid,
        "subtitle": "",
        "tags": [],
        "metrics": [],
        "blocks": [],
        "agent": row["agent"] or "",
        "model": "",
        "status": "进行中",
        "status_kind": "run",
        "duration": "",
        "steps": None,
        "tokens": "",
        "updated_at": fmt_time(row["time_updated"]),
        "progress": "",
        "conclusion": "",
        "reports": [],
    }
    try:
        m = json.loads(row["model"] or "{}")
        if m:
            info["model"] = "%s/%s" % (m.get("providerID", "?"), m.get("id", "?"))
            if m.get("variant"):
                info["model"] += " (%s)" % m["variant"]
    except Exception:
        pass

    busy, idle = row["time_busy"], row["time_idle"]
    outcome = row["idle_outcome"] or ""
    if busy and (not idle or busy > idle):
        info["status"], info["status_kind"] = "进行中", "run"
    elif outcome in ("", "succeeded"):
        info["status"], info["status_kind"] = "已完成", "done"
    elif outcome in ("failed", "error", "aborted", "cancelled"):
        info["status"], info["status_kind"] = "异常: " + outcome, "fail"
    else:
        info["status"], info["status_kind"] = "空闲: " + outcome, "idle"

    try:
        if row["time_created"]:
            end = now_ms if (idle is None or busy > idle) else (row["time_updated"] or now_ms)
            info["duration"] = fmt_dur(end - row["time_created"])
    except Exception:
        pass

    try:
        info["steps"] = con.execute(
            "select count(*) from session_message where session_id=? and type='assistant'", (sid,)
        ).fetchone()[0]
    except Exception:
        pass

    tin, tout, tcache = row["tokens_input"] or 0, row["tokens_output"] or 0, row["tokens_cache_read"] or 0
    if tin or tout:
        info["tokens"] = "in %s / out %s / cache %s" % (f"{tin:,}", f"{tout:,}", f"{tcache:,}")

    # 结论：最后一条 assistant 消息的文本分片；运行中回退到最近一条 text part
    try:
        last = con.execute(
            "select id from session_message where session_id=? and type='assistant' "
            "order by time_created desc, seq desc limit 1", (sid,)
        ).fetchone()
        text = ""
        if last:
            parts = con.execute(
                "select data from session_part where message_id=? and type='text' order by ordinal", (last[0],)
            ).fetchall()
            chunks = []
            for (d,) in parts:
                try:
                    t = json.loads(d).get("text") or ""
                except Exception:
                    t = ""
                if t:
                    chunks.append(t)
            text = "\n".join(chunks).strip()
        if not text:
            p = con.execute(
                "select data from session_part where session_id=? and type='text' "
                "order by time_created desc limit 1", (sid,)
            ).fetchone()
            if p:
                try:
                    text = (json.loads(p[0]).get("text") or "").strip()
                except Exception:
                    text = ""
        info["conclusion"] = text
    except Exception:
        pass

    # 进度：最后一条消息时间 + 最后工具调用
    try:
        lm = con.execute(
            "select type, time_created from session_message where session_id=? "
            "order by time_created desc, seq desc limit 1", (sid,)
        ).fetchone()
        tp = con.execute(
            "select data from session_part where session_id=? and type='tool' "
            "order by time_created desc limit 1", (sid,)
        ).fetchone()
        bits = []
        if lm:
            bits.append("最后消息: %s @ %s" % (lm[0], fmt_time(lm[1])))
        if tp:
            try:
                td = json.loads(tp[0])
                name = td.get("name") or "?"
                st = (td.get("state") or {}).get("status") or ""
                bits.append("最后工具: %s%s" % (name, (" (%s)" % st) if st else ""))
            except Exception:
                pass
        if row["tokens_input"]:
            bits.append("累计 in %s tokens" % f"{row['tokens_input']:,}")
        info["progress"] = " · ".join(bits)
    except Exception:
        pass

    # 自动报告链接（结论里出现的 *.md）
    for raw in re.findall(r"[A-Za-z]:\\[^\s`\"'<>]+?\.md|[A-Za-z0-9_./\\-]+?\.md", info["conclusion"]):
        p = raw.replace("\\", "/")
        if "docs/" in p:
            rest = p.split("docs/", 1)[1]
            if any(x["path"].endswith(rest) for x in info["reports"]):
                continue
            info["reports"].append({"path": "docs/" + rest, "href": report_href("docs/" + rest)})
    return info


def merge_manifest(nodes, manifest_path):
    overview = None
    if not os.path.exists(manifest_path):
        return overview
    try:
        mf = json.loads(open(manifest_path, "r", encoding="utf-8-sig").read())
    except Exception as e:
        print("manifest 读取失败:", e, file=sys.stderr)
        return None
    overview = mf.get("overview")
    by_sid = {it.get("session_id"): it for it in mf.get("nodes", []) if it.get("session_id")}
    for n in nodes:
        it = by_sid.get(n["session_id"])
        if not it:
            continue
        for k in ("title", "subtitle", "tags", "metrics", "blocks", "status", "status_kind", "progress", "conclusion"):
            if it.get(k) is not None:
                n[k] = it[k]
        if it.get("report"):
            n["reports"] = [{"path": it["report"], "href": report_href(it["report"])}]
    # 没有 session 的手动节点
    for it in mf.get("nodes", []):
        if it.get("session_id"):
            continue
        nodes.append({
            "session_id": it.get("id", ""), "title": it.get("title", "未命名"), "subtitle": it.get("subtitle", ""),
            "tags": it.get("tags", []), "metrics": it.get("metrics", []), "blocks": it.get("blocks", []),
            "agent": "", "model": "", "status": it.get("status", "计划中"), "status_kind": it.get("status_kind", "idle"),
            "duration": it.get("duration", ""), "steps": None, "tokens": "",
            "updated_at": "", "progress": it.get("progress", ""), "conclusion": it.get("conclusion", ""),
            "reports": ([{"path": it["report"], "href": report_href(it["report"])}] if it.get("report") else []),
        })
    return overview


def main():
    ap = argparse.ArgumentParser(description="生成子会话进度面板（只读 opencode.db）")
    ap.add_argument("--session", default=os.environ.get("OPENCODE_SESSION_ID", ""))
    ap.add_argument("--db", default=DEFAULT_DB)
    ap.add_argument("--out", default=DEFAULT_OUT)
    ap.add_argument("--manifest", default=MANIFEST)
    args = ap.parse_args()

    if not args.session:
        print("缺少 --session（且未设置 OPENCODE_SESSION_ID）", file=sys.stderr)
        sys.exit(2)
    if not os.path.exists(args.db):
        print("找不到会话库: " + args.db, file=sys.stderr)
        sys.exit(2)

    con = sqlite3.connect("file:%s?mode=ro" % args.db.replace("\\", "/"), uri=True)
    con.row_factory = sqlite3.Row
    now_ms = int(dt.datetime.now().timestamp() * 1000)
    root_row = con.execute("select id, title from session_v2 where id=?", (args.session,)).fetchone()
    root = {"id": args.session, "title": (root_row["title"] if root_row else "") or ""}

    nodes = [child_info(con, row, now_ms) for row in load_children(con, args.session)]
    overview = merge_manifest(nodes, args.manifest)

    # 孙节点（二级，带前缀）
    sub_ids = [c["id"] for c in con.execute("select id from session_v2 where parent_id=?", (args.session,)).fetchall()]
    for pid in sub_ids:
        title = next((n["title"] for n in nodes if n["session_id"] == pid), pid)
        for row in con.execute("select * from session_v2 where parent_id=? order by time_created", (pid,)).fetchall():
            n = child_info(con, row, now_ms)
            n["title"] = "└ " + n["title"] + "（%s 的子节点）" % title
            nodes.append(n)

    data = {
        "root": root,
        "generated_at": dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "overview": overview,
        "nodes": nodes,
    }
    body = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
    page = TEMPLATE.replace("__DATA__", body)
    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as f:
        f.write(page)
    print("写出: %s（%d 个节点）" % (args.out, len(nodes)))
    for n in nodes:
        print(" - [%s] %s  %s" % (n["status"], n["title"], n["session_id"]))


if __name__ == "__main__":
    main()
