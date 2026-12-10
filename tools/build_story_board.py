#!/usr/bin/env python3
"""
Parses story/*.yarn (standard Yarn Spinner v3 scripts) and generates a
self-contained, offline interactive narrative & cutscene director board at
docs/story_board.html.
"""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
STORY_DIR = ROOT / "story"
OUT_HTML = ROOT / "docs" / "story_board.html"

FORESHADOW_META = {
    "cow_phone": {
        "id": "cow_phone",
        "label": "小奶牛翻盖手机",
        "icon": "📱",
        "color": "#38bdf8",
        "desc": "0-2 激战震落 → 0-9 女主2 偷捡认出 → 1-7 顺线破障救人 → 1-9 餐吧归还",
    },
    "ohi_med": {
        "id": "ohi_med",
        "label": "OHI-MED 与耗材真相",
        "icon": "💊",
        "color": "#f59e0b",
        "desc": "0-0/0-1 提前苏醒 → 0-8 苦涩配给与轮换名单 → 1-9 停药反噬 → 2-5 手术室揭露神经回收",
    },
    "scientist_branch": {
        "id": "scientist_branch",
        "label": "1-1 科学家生死分支",
        "icon": "🔬",
        "color": "#a855f7",
        "desc": "1-1 饶命/击杀 → 1-2 电台与 1-1 返回员工撤离 → 2-2 暗递医疗翼副卡 → 4-2 顶层电磁闸援护",
    },
    "diner_bond": {
        "id": "diner_bond",
        "label": "星轨餐吧与店长底牌",
        "icon": "🍜",
        "color": "#34d399",
        "desc": "0-7 温盖饭与单脚跺脚 → 1-9 拉闸收留 → 2-1 调查据点 → 2-6 亮明前大岛老兵身份断后掩护",
    },
    "red_sea": {
        "id": "red_sea",
        "label": "红海短闪与 anonymous.7z",
        "icon": "🔴",
        "color": "#f43f5e",
        "desc": "章末卧室发现加密包 → 第一夜/第二夜摩斯解码 → 3-3 海岸中继站完整解密 → 4-3/4-4 汇合吹哨人曝光",
    },
    "blue_tower": {
        "id": "blue_tower",
        "label": "蓝灯大岛老塔",
        "icon": "🏢",
        "color": "#60a5fa",
        "desc": "0-8 观光客台词埋点「全城熬夜最亮」 → 3-3 解密锁定坐标 → 4-1~4-4 重返老塔终局清算",
    },
}

SPEAKER_META = {
    "p2": {"label": "女主2", "color": "#34d399"},
    "rei": {"label": "Rei", "color": "#38bdf8"},
    "manager": {"label": "餐吧店长", "color": "#fbbf24"},
    "rider": {"label": "副驾乘客", "color": "#c084fc"},
    "employee": {"label": "大岛外勤", "color": "#7ed2f2"},
    "crew": {"label": "清扫组", "color": "#94a3b8"},
    "boss_a": {"label": "公司职员A", "color": "#fb7185"},
    "guard": {"label": "大岛守卫", "color": "#f87171"},
    "wounded_guard": {"label": "受伤守卫", "color": "#fca5a5"},
    "scientist": {"label": "观察室科学家", "color": "#a78bfa"},
    "radio": {"label": "机库电台", "color": "#67e8f9"},
    "staff": {"label": "机库员工", "color": "#cbd5e1"},
    "terminal": {"label": "OHI 考勤终端", "color": "#22d3ee"},
    "system": {"label": "系统 / 旁白", "color": "#94a3b8"},
    "surgeon": {"label": "医疗翼主管", "color": "#f43f5e"},
    "exile": {"label": "流亡旧员工", "color": "#fb923c"},
    "whistleblower": {"label": "顶层吹哨人", "color": "#f472b6"},
    "npc_family": {"label": "失联员工家属", "color": "#e2e8f0"},
    "npc_courier": {"label": "药品搬运工", "color": "#fcd34d"},
}

TAG_RE = re.compile(r"#([A-Za-z0-9_]+)(?::([^\s#]+))?")
CMD_RE = re.compile(r"^<<\s*(.+?)\s*>>$")


def _find_tag_start(raw: str) -> int:
    depth = 0
    for i, ch in enumerate(raw):
        if ch == "[":
            depth += 1
        elif ch == "]":
            depth = max(0, depth - 1)
        elif depth == 0 and ch == "#" and i > 0 and raw[i - 1] == " ":
            return i - 1
    return -1


def parse_dialogue_line(raw: str) -> dict[str, Any]:
    tags: dict[str, Any] = {}
    tag_idx = _find_tag_start(raw)
    if tag_idx != -1:
        content = raw[:tag_idx].strip()
        tag_str = raw[tag_idx:].strip()
        # Support tags whose value might contain spaces like #shake:B2 车库 by matching up to next ' #'
        parts = re.split(r"\s+(?=#)", tag_str)
        for p in parts:
            if not p.startswith("#"):
                continue
            body = p[1:]
            if ":" in body:
                k, v = body.split(":", 1)
                tags[k.strip()] = v.strip()
            else:
                tags[body.strip()] = True
    else:
        content = raw.strip()

    speaker = "system"
    text = content
    m = re.match(r"^([A-Za-z0-9_\u4e00-\u9fff]+)\s*:\s*(.+)$", content)
    if m:
        speaker = m.group(1).strip()
        text = m.group(2).strip()
    return {
        "type": "line",
        "speaker": speaker,
        "text": text,
        "tags": tags,
        "commands": [],
        "after_commands": [],
    }


def _indent_of(line: str) -> int:
    expanded = line.replace("\t", "    ")
    return len(expanded) - len(expanded.lstrip(" "))


def parse_block(lines: list[str], start: int, min_indent: int) -> tuple[list[dict[str, Any]], int]:
    items: list[dict[str, Any]] = []
    pending_cmds: list[str] = []
    i = start
    n = len(lines)

    while i < n:
        raw = lines[i]
        stripped = raw.strip()
        if not stripped or stripped.startswith("//"):
            i += 1
            continue
        indent = _indent_of(raw)
        if indent < min_indent:
            break

        # End of if/else block handled by caller
        if stripped in ("<<else>>", "<<endif>>") and indent == min_indent:
            break

        # Shortcut option group
        if stripped.startswith("->"):
            choices: list[dict[str, Any]] = []
            opt_indent = indent
            while i < n:
                r2 = lines[i]
                s2 = r2.strip()
                if not s2 or s2.startswith("//"):
                    i += 1
                    continue
                ind2 = _indent_of(r2)
                if ind2 != opt_indent or not s2.startswith("->"):
                    break
                label = s2[2:].strip()
                # Strip inline tags from choice label if any
                if " #" in label:
                    label = label.split(" #", 1)[0].strip()
                i += 1
                sub_items, i = parse_block(lines, i, opt_indent + 1)
                choices.append({"label": label, "items": sub_items})
            items.append({
                "type": "choice_group",
                "commands": pending_cmds,
                "choices": choices,
            })
            pending_cmds = []
            continue

        # Commands / conditionals
        cm = CMD_RE.match(stripped)
        if cm:
            cmd_text = cm.group(1).strip()
            if cmd_text.startswith("if "):
                cond = cmd_text[3:].strip()
                i += 1
                then_items, i = parse_block(lines, i, indent + 1)
                else_items: list[dict[str, Any]] = []
                if i < n and lines[i].strip() == "<<else>>":
                    i += 1
                    else_items, i = parse_block(lines, i, indent + 1)
                if i < n and lines[i].strip() == "<<endif>>":
                    i += 1
                items.append({
                    "type": "if_group",
                    "condition": cond,
                    "then_items": then_items,
                    "else_items": else_items,
                })
                continue
            elif cmd_text.startswith("on_finish "):
                if items and items[-1]["type"] == "line":
                    items[-1]["after_commands"].append(cmd_text)
                else:
                    items.append({"type": "command", "command": cmd_text})
                i += 1
                continue
            elif cmd_text.startswith(("set ", "jump ", "todo ")):
                items.append({"type": "command", "command": cmd_text})
                i += 1
                continue
            else:
                pending_cmds.append(cmd_text)
                i += 1
                continue

        # Dialogue line
        entry = parse_dialogue_line(stripped)
        if pending_cmds:
            entry["commands"] = pending_cmds
            pending_cmds = []
        items.append(entry)
        i += 1

    for c in pending_cmds:
        items.append({"type": "command", "command": c})
    return items, i


def collect_choice_summaries(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for item in items:
        if item["type"] == "choice_group":
            group_opts = []
            for ch in item["choices"]:
                first_reply = ""
                set_vars = []
                for sub in ch["items"]:
                    if sub["type"] == "line" and not first_reply:
                        first_reply = sub["text"]
                    elif sub["type"] == "command" and sub["command"].startswith("set "):
                        set_vars.append(sub["command"][4:].strip())
                group_opts.append({
                    "label": ch["label"],
                    "preview": first_reply,
                    "vars": set_vars,
                })
                # Recurse for nested choices (e.g. 0-1 wounded guard)
                nested = collect_choice_summaries(ch["items"])
                if nested:
                    out.extend(nested)
            out.append({"options": group_opts})
        elif item["type"] == "if_group":
            out.extend(collect_choice_summaries(item["then_items"]))
            out.extend(collect_choice_summaries(item["else_items"]))
    return out


def collect_metrics(items: list[dict[str, Any]]) -> dict[str, Any]:
    lines_count = 0
    choice_groups = 0
    choice_branches = 0
    has_expr = False
    has_fx = False
    commands_count = 0
    if_groups = 0
    search_parts: list[str] = []

    def walk(arr: list[dict[str, Any]]) -> None:
        nonlocal lines_count, choice_groups, choice_branches, has_expr, has_fx, commands_count, if_groups
        for it in arr:
            t = it["type"]
            if t == "line":
                lines_count += 1
                search_parts.append(it["text"])
                if it["tags"].get("expr") or it["tags"].get("l_expr"):
                    has_expr = True
                if it["tags"].get("fx") or it["tags"].get("l_fx"):
                    has_fx = True
                commands_count += len(it.get("commands", [])) + len(it.get("after_commands", []))
            elif t == "command":
                commands_count += 1
                search_parts.append(it["command"])
            elif t == "choice_group":
                choice_groups += 1
                for ch in it["choices"]:
                    choice_branches += 1
                    search_parts.append(ch["label"])
                    walk(ch["items"])
            elif t == "if_group":
                if_groups += 1
                search_parts.append(it["condition"])
                walk(it["then_items"])
                walk(it["else_items"])

    walk(items)
    return {
        "lines": lines_count,
        "choice_groups": choice_groups,
        "choice_branches": choice_branches,
        "if_groups": if_groups,
        "has_expr": has_expr,
        "has_fx": has_fx,
        "commands": commands_count,
        "search_text": " ".join(search_parts),
    }


def parse_yarn_file(path: Path) -> list[dict[str, Any]]:
    raw_text = path.read_text(encoding="utf-8")
    nodes: list[dict[str, Any]] = []
    # Split blocks terminated by === on its own line
    blocks = re.split(r"(?m)^===\s*$", raw_text)
    rel_file = path.relative_to(ROOT).as_posix()

    for blk in blocks:
        blk = blk.strip()
        if not blk or "---" not in blk:
            continue
        header_str, body_str = blk.split("---", 1)
        headers: dict[str, str] = {}
        for hline in header_str.splitlines():
            hline = hline.strip()
            if not hline or hline.startswith("//"):
                continue
            if ":" in hline:
                k, v = hline.split(":", 1)
                headers[k.strip()] = v.strip()
        title = headers.get("title", "")
        if not title:
            continue

        body_lines = body_str.splitlines()
        ast, _ = parse_block(body_lines, 0, 0)
        metrics = collect_metrics(ast)
        choices = collect_choice_summaries(ast)

        foreshadows: list[dict[str, str]] = []
        raw_fs = headers.get("foreshadow", "")
        if raw_fs:
            for token in raw_fs.split(","):
                token = token.strip()
                if not token:
                    continue
                if ":" in token:
                    fid, role = token.split(":", 1)
                else:
                    fid, role = token, "echo"
                foreshadows.append({"id": fid.strip(), "role": role.strip()})

        next_nodes = [x.strip() for x in headers.get("next_nodes", "").split(",") if x.strip()]

        nodes.append({
            "id": title,
            "file": rel_file,
            "chapter": headers.get("chapter", "未分类"),
            "chapter_order": int(headers.get("chapter_order", "99")),
            "order": float(headers.get("order", "999")),
            "level": headers.get("level", title),
            "display": headers.get("display", title),
            "lane": headers.get("lane", "rei"),
            "kind": headers.get("kind", "cutscene"),
            "pacing": headers.get("pacing", ""),
            "status": headers.get("status", "implemented"),
            "runtime": headers.get("runtime", "reference"),
            "hidden_in_lane": headers.get("hidden_in_lane", "").lower() == "true",
            "summary": headers.get("summary", ""),
            "fix_note": headers.get("fix_note", ""),
            "source": headers.get("source", rel_file),
            "foreshadows": foreshadows,
            "next_nodes": next_nodes,
            "choices": choices,
            "metrics": metrics,
            "ast": ast,
            "raw_yarn": blk + "\n===",
        })
    return nodes


def build_dataset() -> dict[str, Any]:
    all_nodes: list[dict[str, Any]] = []
    for yp in sorted(STORY_DIR.glob("*.yarn")):
        all_nodes.extend(parse_yarn_file(yp))
    all_nodes.sort(key=lambda n: (n["chapter_order"], n["order"]))

    # Attach hidden helper nodes (like 0-7 post-E barks) onto their parent node
    by_id = {n["id"]: n for n in all_nodes}
    visible_nodes: list[dict[str, Any]] = []
    for n in all_nodes:
        if n["hidden_in_lane"]:
            if n["id"] == "Prologue_07_Diner_Barks" and "Prologue_07_Diner" in by_id:
                by_id["Prologue_07_Diner"].setdefault("extra_nodes", []).append(n)
            continue
        visible_nodes.append(n)

    # Assign clean horizontal column indices; parallel nodes (e.g. 4-2 & 4-3) share a column!
    col_idx = 0
    prev_chapter = None
    col_map: dict[str, int] = {}
    parallel_groups = [
        {"Chapter4_02_P2Broadcast", "Chapter4_03_ReiTowerAscent"},
    ]
    group_col: dict[int, int] = {}

    for n in visible_nodes:
        # Check if node belongs to a parallel group
        gid = -1
        for gi, gset in enumerate(parallel_groups):
            if n["id"] in gset:
                gid = gi
                break
        if gid >= 0 and gid in group_col:
            n["col"] = group_col[gid]
        else:
            if prev_chapter is not None and n["chapter"] != prev_chapter:
                # small visual gap between chapters handled by chapter_index offset in layout
                pass
            n["col"] = col_idx
            if gid >= 0:
                group_col[gid] = col_idx
            col_idx += 1
        col_map[n["id"]] = n["col"]
        prev_chapter = n["chapter"]

    # Build foreshadow chains in chronological order
    fs_chains: dict[str, list[dict[str, str]]] = {k: [] for k in FORESHADOW_META}
    for n in visible_nodes:
        for fs in n["foreshadows"]:
            fid = fs["id"]
            if fid in fs_chains:
                fs_chains[fid].append({"node_id": n["id"], "role": fs["role"], "display": n["display"]})

    return {
        "nodes": visible_nodes,
        "foreshadow_meta": FORESHADOW_META,
        "foreshadow_chains": fs_chains,
        "speaker_meta": SPEAKER_META,
        "lore_cards": [
            {
                "title": "核心底层真相 · 神经回收／社畜耗材化",
                "accent": "#f59e0b",
                "body": "大岛重工配发的 OHI-MED 用于压制神经抗性与筛选适配体；「优化指标／晋升顶层」实为送入地下手术室扫描改造为自动化产线与清理单位耗材。Rei 停药提前苏醒并残留时间加速反应；anonymous.7z 与红海短闪来自顶层潜伏的医疗翼吹哨人。",
            },
            {
                "title": "女主1 · Rei（OHI-4092）",
                "accent": "#38bdf8",
                "body": "大岛重工全勤 2792 天（距退休 11,428 天）基层员工，战斗与潜入主视角。沉静果决，与女主2为青梅竹马；0-2 遗落的银蓝翻盖手机（旧 CRT 壁纸＋小奶牛挂坠）成为女主2寻人的关键信物。",
            },
            {
                "title": "女主2 · 夜航出租司机（正式名待定）",
                "accent": "#34d399",
                "body": "下港夜班飞车司机，群像与调查主视角。话痨乐天、熟门熟路；在 0-9 认出 Rei 的手机后瞬间切入果断模式，甩下外勤狂飙救人，并在第二章城内打探与第三章公路片中扛起叙事呼吸感。",
            },
            {
                "title": "星轨餐吧店长 & 1-1 科学家分支",
                "accent": "#a855f7",
                "body": "店长表面单脚跺脚擦杯嫌烦、嘴硬加双倍辣，实为十年前脱离大岛的知情老兵，在 2-6 餐吧遇袭时亮底掩护两人出城。1-1 观察室科学家若获饶命，将先救下机库员工，再于 2-2 与 4-2 充当次级内线。",
            },
        ],
    }


HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-Hans">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>FiveMinuteMore · 剧情演进与演出导演看板</title>
<style>
  :root {
    --bg: #0a0d14;
    --panel: #111622;
    --panel-2: #171e2e;
    --border: #263147;
    --text: #e6ecf5;
    --muted: #8b9bb8;
    --rei: #38bdf8;
    --p2: #34d399;
    --both: #2dd4bf;
    --secret: #f472b6;
    --warn: #f59e0b;
    --danger: #f43f5e;
    --choice: #a855f7;
    --live: #22c55e;
  }
  * { box-sizing: border-box; }
  html, body {
    margin: 0; padding: 0; width: 100%; height: 100%;
    overflow: hidden;
    background: var(--bg);
    color: var(--text);
    font-family: "PingFang SC", "Microsoft YaHei", "Segoe UI", system-ui, sans-serif;
    font-size: 13px;
  }

  /* Layout Shell */
  .app {
    display: flex;
    flex-direction: column;
    width: 100vw;
    height: 100vh;
  }

  /* Top Header */
  .topbar {
    flex: 0 0 auto;
    display: flex;
    flex-wrap: nowrap;
    align-items: center;
    gap: 8px;
    padding: 8px 12px;
    background: rgba(13, 18, 29, 0.96);
    border-bottom: 1px solid var(--border);
    z-index: 30;
    overflow-x: auto;
  }
  .brand {
    display: flex;
    align-items: center;
    gap: 7px;
    margin-right: 4px;
    white-space: nowrap;
  }
  .brand-dot {
    width: 10px; height: 10px; border-radius: 50%;
    background: linear-gradient(135deg, var(--rei), var(--p2));
    box-shadow: 0 0 12px rgba(56, 189, 248, 0.6);
  }
  .brand h1 {
    margin: 0; font-size: 13.5px; font-weight: 700; letter-spacing: 0.3px;
  }
  .stats-pill {
    font-size: 11px; color: var(--muted);
    background: #161d2d; border: 1px solid var(--border);
    padding: 3px 8px; border-radius: 999px;
    white-space: nowrap;
  }

  .btn-group {
    display: flex; align-items: center; gap: 4px; flex-wrap: nowrap;
  }
  .chip {
    background: #151c2b;
    color: #c7d4ea;
    border: 1px solid #28354d;
    border-radius: 6px;
    padding: 4px 8px;
    font-size: 11.5px;
    cursor: pointer;
    transition: all 0.14s ease;
    display: inline-flex; align-items: center; gap: 4px;
    user-select: none;
    white-space: nowrap;
  }
  .chip:hover { border-color: #4b618a; background: #1c263a; color: #fff; }
  .chip.active {
    background: #1f3352; border-color: var(--rei); color: #fff;
    box-shadow: 0 0 0 1px rgba(56,189,248,0.28);
  }
  .chip.warn.active { background: #3b2810; border-color: var(--warn); color: #fde68a; }
  .chip.choice.active { background: #2d1b4e; border-color: var(--choice); color: #e9d5ff; }
  .chip.p2.active { background: #10382c; border-color: var(--p2); color: #a7f3d0; }

  .search-box {
    margin-left: auto;
    display: flex; align-items: center; gap: 6px;
  }
  .search-input {
    background: #0d121d; color: var(--text);
    border: 1px solid #2a3750; border-radius: 6px;
    padding: 4px 9px; width: 160px; font-size: 11.5px;
    outline: none;
  }
  .search-input:focus { border-color: var(--rei); }

  /* Secondary Bar: Foreshadowing Chains + Pacing Strip */
  .subbar {
    flex: 0 0 auto;
    display: flex;
    flex-direction: column;
    gap: 6px;
    padding: 7px 14px 8px;
    background: #0d121d;
    border-bottom: 1px solid var(--border);
    z-index: 25;
  }
  .fs-row {
    display: flex; align-items: center; gap: 6px; flex-wrap: wrap;
  }
  .row-label {
    font-size: 11px; color: var(--muted); font-weight: 600;
    letter-spacing: 0.4px; margin-right: 2px;
  }
  .fs-chip {
    font-size: 11px; padding: 3px 8px; border-radius: 999px;
    background: #141a28; border: 1px solid #273349; color: #cbd5e1;
    cursor: pointer; transition: all 0.14s ease;
    display: inline-flex; align-items: center; gap: 4px;
  }
  .fs-chip:hover { background: #1c263b; color: #fff; }
  .fs-chip.active {
    color: #fff; font-weight: 600;
    box-shadow: 0 0 12px rgba(255,255,255,0.12);
  }
  .fs-dot { width: 7px; height: 7px; border-radius: 50%; display: inline-block; }

  /* Pacing Rhythm Strip */
  .pacing-wrap {
    display: flex; align-items: center; gap: 8px;
  }
  .pacing-strip {
    flex: 1;
    display: flex;
    height: 18px;
    border-radius: 5px;
    overflow: hidden;
    background: #131926;
    border: 1px solid #243046;
  }
  .pacing-seg {
    flex: 1 1 0;
    min-width: 0;
    position: relative;
    cursor: pointer;
    border-right: 1px solid rgba(10,13,20,0.8);
    transition: filter 0.14s ease;
    display: block;
    text-align: center;
    line-height: 17px;
    font-size: 9.5px; font-weight: 600; color: rgba(255,255,255,0.92);
    overflow: hidden; white-space: nowrap; text-overflow: ellipsis;
    padding: 0 1px;
  }
  .pacing-seg:hover { filter: brightness(1.25); z-index: 2; }
  .pacing-seg.selected { outline: 2px solid #fff; outline-offset: -2px; z-index: 3; }
  .pacing-legend {
    display: flex; align-items: center; gap: 8px; font-size: 11px; color: var(--muted);
    white-space: nowrap;
  }
  .pl-item { display: inline-flex; align-items: center; gap: 4px; }
  .pl-swatch { width: 9px; height: 9px; border-radius: 2px; display: inline-block; }

  /* Main Workspace */
  .workspace {
    flex: 1 1 auto;
    position: relative;
    overflow: hidden;
    display: flex;
  }

  /* Viewport / Pannable Canvas */
  .viewport {
    flex: 1 1 auto;
    position: relative;
    overflow: hidden;
    cursor: grab;
    background-color: var(--bg);
    background-image: radial-gradient(rgba(148, 163, 184, 0.14) 1px, transparent 1px);
    background-size: 24px 24px;
  }
  .viewport.dragging { cursor: grabbing; }

  .stage {
    position: absolute;
    left: 0; top: 0;
    transform-origin: 0 0;
  }

  .chapter-band {
    position: absolute;
    top: 16px;
    border-radius: 12px;
    border: 1px solid rgba(148, 163, 184, 0.12);
    pointer-events: none;
  }
  .chapter-title {
    position: absolute;
    top: 10px; left: 14px;
    font-size: 12px; font-weight: 700;
    letter-spacing: 0.6px;
    color: #cbd5e1;
    display: flex; align-items: center; gap: 8px;
  }
  .chapter-sub {
    font-weight: 400; font-size: 11px; color: var(--muted);
  }

  .swimlane-bg {
    position: absolute;
    left: 16px;
    border-radius: 10px;
    border: 1px dashed rgba(148,163,184,0.14);
    pointer-events: none;
  }
  .swimlane-rail {
    position: absolute;
    left: 10px; top: 0; bottom: 0;
    pointer-events: none;
    z-index: 18;
  }
  .rail-badge {
    position: absolute;
    left: 0;
    font-size: 11px; font-weight: 700;
    letter-spacing: 0.4px;
    padding: 3px 9px; border-radius: 6px;
    background: rgba(11, 15, 24, 0.90);
    border: 1px solid rgba(255,255,255,0.14);
    box-shadow: 0 4px 14px rgba(0,0,0,0.45);
    white-space: nowrap;
  }

  svg.wires {
    position: absolute;
    left: 0; top: 0;
    overflow: visible;
    pointer-events: none;
  }
  .edge-main {
    fill: none;
    stroke: #4c6288;
    stroke-width: 2.2;
    transition: opacity 0.2s, stroke 0.2s;
  }
  .edge-main.dim { opacity: 0.14; }
  .edge-cross {
    stroke: #2dd4bf;
    stroke-width: 2.5;
  }
  .edge-fs {
    fill: none;
    stroke-width: 2;
    stroke-dasharray: 6 5;
    opacity: 0.22;
    transition: opacity 0.2s, stroke-width 0.2s;
  }
  .edge-fs.active {
    opacity: 0.95;
    stroke-width: 3.2;
    animation: dashflow 1.2s linear infinite;
  }
  @keyframes dashflow {
    from { stroke-dashoffset: 22; }
    to { stroke-dashoffset: 0; }
  }

  /* Node Cards */
  .node-card {
    position: absolute;
    width: 238px;
    background: #121826;
    border: 1.5px solid #2a3752;
    border-radius: 10px;
    box-shadow: 0 8px 24px rgba(0, 0, 0, 0.42);
    cursor: pointer;
    transition: transform 0.15s ease, box-shadow 0.15s ease, opacity 0.2s ease, border-color 0.15s ease;
    user-select: none;
  }
  .node-card:hover {
    transform: translateY(-2px);
    box-shadow: 0 12px 30px rgba(0,0,0,0.58);
    z-index: 12;
  }
  .node-card.selected {
    border-color: #ffffff !important;
    box-shadow: 0 0 0 2px rgba(255,255,255,0.35), 0 12px 34px rgba(0,0,0,0.65);
    z-index: 15;
  }
  .node-card.dim { opacity: 0.18; filter: grayscale(0.5); }
  .node-card.lane-rei { border-color: rgba(56,189,248,0.45); }
  .node-card.lane-p2 { border-color: rgba(52,211,153,0.48); }
  .node-card.lane-both {
    border-color: #2dd4bf;
    background: linear-gradient(155deg, rgba(56,189,248,0.10), #121826 42%, rgba(52,211,153,0.10));
  }
  .node-card.lane-secret { border-color: rgba(244,114,182,0.5); }
  .node-card.status-fix_needed {
    box-shadow: 0 0 0 1px rgba(245,158,11,0.5), 0 8px 24px rgba(0,0,0,0.45);
  }
  .node-card.status-planned {
    border-style: dashed;
  }

  .nc-head {
    display: flex; align-items: center; justify-content: space-between; gap: 6px;
    padding: 7px 10px 6px;
    border-bottom: 1px solid rgba(255,255,255,0.06);
    border-radius: 8px 8px 0 0;
  }
  .nc-title {
    font-size: 12.5px; font-weight: 700; color: #f1f5f9;
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }
  .badge {
    font-size: 10px; font-weight: 700; padding: 1.5px 6px; border-radius: 999px;
    white-space: nowrap;
  }
  .b-live { background: rgba(34,197,94,0.18); color: #4ade80; border: 1px solid rgba(34,197,94,0.45); }
  .b-impl { background: rgba(56,189,248,0.14); color: #7dd3fc; border: 1px solid rgba(56,189,248,0.35); }
  .b-fix  { background: rgba(245,158,11,0.20); color: #fcd34d; border: 1px solid rgba(245,158,11,0.55); }
  .b-plan { background: rgba(148,163,184,0.15); color: #cbd5e1; border: 1px solid rgba(148,163,184,0.35); }

  .nc-body {
    padding: 7px 10px 8px;
  }
  .nc-tags {
    display: flex; flex-wrap: wrap; gap: 4px; margin-bottom: 5px;
  }
  .mini-tag {
    font-size: 10px; padding: 1px 5px; border-radius: 4px;
    background: #1b2438; color: #b7c6e0; border: 1px solid #2b3854;
  }
  .mini-tag.expr { background: rgba(52,211,153,0.12); color: #6ee7b7; border-color: rgba(52,211,153,0.3); }
  .mini-tag.cond { background: rgba(168,85,247,0.16); color: #d8b4fe; border-color: rgba(168,85,247,0.35); }
  .nc-summary {
    font-size: 11.5px; line-height: 1.45; color: #b9c7de;
    display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden;
  }

  /* Inline True Choice Fan-Out Pills */
  .nc-choices {
    margin-top: 7px;
    padding-top: 6px;
    border-top: 1px dashed rgba(168, 85, 247, 0.35);
    display: flex; flex-direction: column; gap: 4px;
  }
  .nc-choice-title {
    font-size: 10px; color: #d8b4fe; font-weight: 700; letter-spacing: 0.3px;
  }
  .choice-fan {
    display: flex; flex-wrap: wrap; gap: 4px;
  }
  .choice-pill {
    font-size: 10.5px;
    padding: 2px 7px;
    border-radius: 5px;
    background: rgba(168, 85, 247, 0.16);
    border: 1px solid rgba(168, 85, 247, 0.45);
    color: #f3e8ff;
    max-width: 100%;
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }

  .nc-fs-row {
    margin-top: 6px; display: flex; flex-wrap: wrap; gap: 4px;
  }
  .nc-fs-pill {
    font-size: 10px; padding: 1px 6px; border-radius: 999px;
    background: rgba(255,255,255,0.05); border: 1px solid rgba(255,255,255,0.12);
    color: #e2e8f0;
  }

  /* Floating Zoom Bar & Lore Drawer */
  .zoom-controls {
    position: absolute; left: 16px; bottom: 16px;
    display: flex; gap: 4px; z-index: 20;
    background: rgba(15, 21, 34, 0.92);
    border: 1px solid var(--border);
    padding: 5px; border-radius: 8px;
  }

  .lore-drawer {
    position: absolute; left: 16px; top: 16px; bottom: 64px;
    width: 320px; z-index: 22;
    background: rgba(14, 19, 31, 0.96);
    border: 1px solid var(--border);
    border-radius: 10px;
    display: none; flex-direction: column;
    box-shadow: 0 18px 40px rgba(0,0,0,0.65);
    overflow: hidden;
  }
  .lore-drawer.open { display: flex; }
  .lore-list { padding: 12px; overflow-y: auto; display: flex; flex-direction: column; gap: 10px; }
  .lore-card {
    background: #141c2c; border: 1px solid #26334c; border-left: 3px solid var(--rei);
    border-radius: 7px; padding: 9px 11px;
  }
  .lore-card h4 { margin: 0 0 5px; font-size: 12.5px; color: #f8fafc; }
  .lore-card p { margin: 0; font-size: 11.5px; line-height: 1.55; color: #bccae0; }

  /* Right Director Inspector Drawer */
  .inspector {
    width: 0;
    flex: 0 0 auto;
    background: #0f1420;
    border-left: 1px solid var(--border);
    display: flex;
    flex-direction: column;
    overflow: hidden;
    transition: width 0.2s ease;
    z-index: 28;
  }
  .inspector.open { width: 470px; }
  .ins-head {
    padding: 12px 14px;
    background: #131a29;
    border-bottom: 1px solid var(--border);
    display: flex; align-items: flex-start; justify-content: space-between; gap: 8px;
  }
  .ins-head h2 { margin: 0; font-size: 15px; color: #fff; }
  .ins-meta { font-size: 11px; color: var(--muted); margin-top: 4px; display: flex; flex-wrap: wrap; gap: 6px; }
  .ins-close {
    background: #1b2438; border: 1px solid #2c3a56; color: #cbd5e1;
    border-radius: 6px; padding: 4px 9px; cursor: pointer; font-size: 12px;
    white-space: nowrap; flex-shrink: 0;
  }
  .ins-close:hover { background: #26334f; color: #fff; }

  .ins-tabs {
    display: flex; gap: 4px; padding: 8px 14px 0; background: #131a29; border-bottom: 1px solid var(--border);
  }
  .ins-tab {
    padding: 6px 12px; font-size: 12px; cursor: pointer;
    color: var(--muted); border-bottom: 2px solid transparent;
  }
  .ins-tab.active { color: #fff; border-bottom-color: var(--rei); font-weight: 600; }

  .ins-scroll {
    flex: 1; overflow-y: auto; padding: 14px;
    display: flex; flex-direction: column; gap: 10px;
  }
  .fix-banner {
    background: rgba(245, 158, 11, 0.12);
    border: 1px solid rgba(245, 158, 11, 0.5);
    border-radius: 8px; padding: 9px 11px;
    color: #fde68a; font-size: 12px; line-height: 1.5;
  }
  .ins-summary {
    background: #141c2c; border: 1px solid #24314a; border-radius: 8px;
    padding: 9px 11px; font-size: 12px; line-height: 1.55; color: #cdd9ec;
  }

  /* Dialogue Tree Blocks inside Inspector */
  .beat-line {
    background: #141b2a;
    border: 1px solid #232f47;
    border-left: 3px solid #64748b;
    border-radius: 7px;
    padding: 7px 10px;
  }
  .beat-top {
    display: flex; align-items: center; justify-content: space-between; gap: 6px; margin-bottom: 4px;
  }
  .speaker-name { font-size: 11px; font-weight: 700; }
  .beat-id { font-family: ui-monospace, Consolas, monospace; font-size: 10px; color: #64748b; }
  .beat-text { font-size: 13px; line-height: 1.5; color: #f1f5f9; }
  .shake-word {
    color: #fda4af; font-weight: 700;
    border-bottom: 1.5px wavy #fb7185;
    padding: 0 2px;
  }
  .rt-bold { font-weight: 800; }
  .rt-pause-chip {
    display: inline-block; margin: 0 3px; padding: 0 5px;
    font-size: 10px; font-family: ui-monospace, Consolas, monospace;
    color: #93c5fd; background: rgba(30, 58, 138, 0.35);
    border: 1px solid rgba(96, 165, 250, 0.4); border-radius: 99px;
    vertical-align: middle;
  }
  .rt-blink { animation: rt-blink-anim 0.44s steps(2, start) infinite; }
  @keyframes rt-blink-anim { 0%, 58% { opacity: 1; } 59%, 100% { opacity: 0.16; } }
  .rt-shake { display: inline-block; animation: rt-shake-anim 0.14s linear infinite; }
  @keyframes rt-shake-anim {
    0% { transform: translate(0, 0); }
    25% { transform: translate(-1px, 1px); }
    50% { transform: translate(1px, -1px); }
    75% { transform: translate(1px, 1px); }
    100% { transform: translate(0, 0); }
  }
  .beat-badges {
    display: flex; flex-wrap: wrap; gap: 4px; margin-top: 5px;
  }
  .fx-badge {
    font-size: 10px; padding: 1px 6px; border-radius: 4px;
    background: #1b2538; color: #a5b4fc; border: 1px solid #2e3c59;
  }
  .fx-badge.cmd { background: rgba(56,189,248,0.12); color: #7dd3fc; border-color: rgba(56,189,248,0.3); }
  .fx-badge.exp { background: rgba(52,211,153,0.12); color: #6ee7b7; border-color: rgba(52,211,153,0.3); }
  .fx-badge.lfx { background: rgba(251,191,36,0.12); color: #fde68a; border-color: rgba(251,191,36,0.3); }

  .cmd-pill {
    font-family: ui-monospace, Consolas, monospace;
    font-size: 10.5px; color: #7dd3fc;
    background: rgba(14, 116, 144, 0.18);
    border: 1px dashed rgba(56, 189, 248, 0.4);
    border-radius: 6px; padding: 4px 8px;
    overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
  }

  /* Side-by-side Visual Choice Split */
  .split-box {
    border: 1px solid rgba(168, 85, 247, 0.45);
    background: rgba(88, 28, 135, 0.12);
    border-radius: 9px; padding: 8px;
  }
  .split-box.if-box {
    border-color: rgba(56, 189, 248, 0.45);
    background: rgba(12, 74, 110, 0.14);
  }
  .split-header {
    font-size: 11px; font-weight: 700; color: #d8b4fe; margin-bottom: 7px;
    display: flex; align-items: center; gap: 5px;
  }
  .split-box.if-box .split-header { color: #7dd3fc; }
  .split-cols {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(175px, 1fr));
    gap: 8px;
  }
  .split-col {
    background: rgba(11, 15, 24, 0.8);
    border: 1px solid #2b3550;
    border-radius: 7px;
    padding: 7px;
    display: flex; flex-direction: column; gap: 6px;
  }
  .split-col-head {
    font-size: 11.5px; font-weight: 700; color: #f3e8ff;
    background: rgba(168, 85, 247, 0.22);
    padding: 3px 7px; border-radius: 5px;
  }
  .split-box.if-box .split-col-head {
    background: rgba(56, 189, 248, 0.2); color: #e0f2fe;
  }
  .rejoin-hint {
    text-align: center; font-size: 10.5px; color: var(--muted);
    margin-top: 6px;
  }

  pre.raw-yarn {
    margin: 0; padding: 12px;
    background: #0a0e17; border: 1px solid #243048; border-radius: 8px;
    font-family: ui-monospace, Consolas, "Cascadia Mono", monospace;
    font-size: 11.5px; line-height: 1.55; color: #d1dced;
    white-space: pre-wrap; word-break: break-word;
  }
</style>
</head>
<body>
<div class="app">
  <!-- Top Command Bar -->
  <div class="topbar">
    <div class="brand">
      <div class="brand-dot"></div>
      <h1>FiveMinuteMore · 剧情演进与演出导演看板</h1>
    </div>
    <span class="stats-pill" id="statsPill">加载中...</span>

    <div class="btn-group" id="filterBtns">
      <button class="chip active" data-filter="all">全部节点</button>
      <button class="chip" data-filter="rei">Rei 线</button>
      <button class="chip p2" data-filter="p2">女主2 线</button>
      <button class="chip choice" data-filter="choices">含选项分支</button>
      <button class="chip" data-filter="cutscene">站桩／驾驶演出</button>
      <button class="chip warn" data-filter="fix">⚠️ 断层待修</button>
      <button class="chip" data-filter="planned">📝 远期规划</button>
    </div>

    <div class="search-box">
      <button class="chip" id="toggleLoreBtn">📖 世界观与角色</button>
      <input class="search-input" id="searchInput" type="text" placeholder="搜索台词 / 选项 / 关卡..." />
    </div>
  </div>

  <!-- Secondary Bar: Foreshadowing Chains + Pacing Strip -->
  <div class="subbar">
    <div class="fs-row" id="fsBar">
      <span class="row-label">伏笔因果链：</span>
    </div>
    <div class="pacing-wrap">
      <span class="row-label">全篇节奏条：</span>
      <div class="pacing-strip" id="pacingStrip"></div>
      <div class="pacing-legend">
        <span class="pl-item"><span class="pl-swatch" style="background:#ef4444"></span>战斗/Boss</span>
        <span class="pl-item"><span class="pl-swatch" style="background:#10b981"></span>站桩演出</span>
        <span class="pl-item"><span class="pl-swatch" style="background:#f59e0b"></span>驾驶/公路</span>
        <span class="pl-item"><span class="pl-swatch" style="background:#a855f7"></span>抉择分支</span>
        <span class="pl-item"><span class="pl-swatch" style="background:#ec4899"></span>红海解码</span>
      </div>
    </div>
  </div>

  <!-- Main Workspace -->
  <div class="workspace">
    <div class="viewport" id="viewport">
      <div class="stage" id="stage">
        <svg class="wires" id="wires"></svg>
      </div>
      <div class="swimlane-rail" id="swimlaneRail"></div>

      <!-- Lore Drawer -->
      <div class="lore-drawer" id="loreDrawer">
        <div class="ins-head">
          <div>
            <h2>世界观与核心角色</h2>
            <div class="ins-meta">直接同步自本轮敲定的主线总纲</div>
          </div>
          <button class="ins-close" id="closeLoreBtn">收起</button>
        </div>
        <div class="lore-list" id="loreList"></div>
      </div>

      <!-- Zoom Controls -->
      <div class="zoom-controls">
        <button class="chip" id="zoomOutBtn">－</button>
        <button class="chip" id="zoomResetBtn">100%</button>
        <button class="chip" id="zoomInBtn">＋</button>
        <button class="chip" id="fitAllBtn">适应全貌</button>
        <button class="chip" data-jump-ch="序章">序章</button>
        <button class="chip" data-jump-ch="第一章">一章</button>
        <button class="chip" data-jump-ch="第二章">二章</button>
        <button class="chip" data-jump-ch="第三章">三章</button>
        <button class="chip" data-jump-ch="第四章">四章</button>
      </div>
    </div>

    <!-- Right Inspector Drawer -->
    <aside class="inspector" id="inspector">
      <div class="ins-head">
        <div>
          <h2 id="insTitle">选择左侧节点查看分镜</h2>
          <div class="ins-meta" id="insMeta"></div>
        </div>
        <button class="ins-close" id="insCloseBtn">关闭 (Esc)</button>
      </div>
      <div class="ins-tabs">
        <div class="ins-tab active" data-tab="tree">分镜与分支树</div>
        <div class="ins-tab" data-tab="yarn">原始 .yarn 源码</div>
      </div>
      <div class="ins-scroll" id="insBody"></div>
    </aside>
  </div>
</div>

<script>
const DATA = __STORY_DATA_JSON__;

const CHAPTER_SUBTITLES = {
  "开场": "日常压迫引入",
  "序章": "双线觉醒与交汇 (0-1～0-9)",
  "第一章": "H06 机库突围、重逢与红海初见",
  "第二章": "城市内部调查与手术室真相",
  "第三章": "公路片 · 寻找红海信号源",
  "第四章": "重返蓝灯大岛老塔终局反攻"
};

const CHAPTER_BG = {
  "开场": "rgba(59, 130, 246, 0.05)",
  "序章": "rgba(16, 185, 129, 0.05)",
  "第一章": "rgba(168, 85, 247, 0.05)",
  "第二章": "rgba(245, 158, 11, 0.05)",
  "第三章": "rgba(14, 165, 233, 0.05)",
  "第四章": "rgba(244, 63, 94, 0.05)"
};

const LANE_Y = {
  rei: 88,
  both: 300,
  p2: 512,
  secret: 736
};

const LANE_BANDS = [
  { key: "rei", label: "Rei 线（OHI-4092 · 战斗与潜入主轨）", y: 60, h: 205, color: "#38bdf8", bg: "rgba(56,189,248,0.035)" },
  { key: "both", label: "双女主合流轨（同框重逢 · 餐吧据点 · 公路片）", y: 274, h: 205, color: "#2dd4bf", bg: "rgba(45,212,191,0.035)" },
  { key: "p2", label: "女主2 线（夜航出租 · 群像与城内调查轨）", y: 488, h: 215, color: "#34d399", bg: "rgba(52,211,153,0.035)" },
  { key: "secret", label: "暗线与收束轨（章末卧室 · 红海解码 · 终局曝光）", y: 712, h: 195, color: "#f472b6", bg: "rgba(244,114,182,0.035)" }
];

const PACING_COLOR = {
  combat: "#dc2626",
  boss: "#b91c1c",
  tutorial: "#0284c7",
  cutscene: "#10b981",
  driving: "#d97706",
  choice: "#9333ea",
  mystery: "#db2777"
};

const ROLE_TEXT = { plant: "埋点", echo: "呼应", payoff: "回收" };

const CARD_W = 238;
const COL_PITCH = 266;
const CHAPTER_GAP = 42;
const LEFT_PAD = 64;

const PACING_SHORT = {
  "开场": "开",
  "0-8①": "8①",
  "0-8②": "8②",
  "0-8③": "8③",
  "1-1①": "1-1",
  "1-1②": "1-1b",
  "章末卧室": "卧",
  "红海①": "红①",
  "2-3~2-4": "2-3"
};

let state = {
  filter: "all",
  activeFs: null,
  selectedId: null,
  insTab: "tree",
  search: "",
  panX: 28,
  panY: 16,
  scale: 0.78
};

const nodeLayout = {};
const chapterBounds = {};

function computeLayout() {
  let extraX = 0;
  let lastCh = null;
  let maxX = 0;
  for (const n of DATA.nodes) {
    if (lastCh !== null && n.chapter !== lastCh) extraX += CHAPTER_GAP;
    const x = LEFT_PAD + n.col * COL_PITCH + extraX;
    const y = LANE_Y[n.lane] ?? LANE_Y.rei;
    nodeLayout[n.id] = { x, y, w: CARD_W, h: 158 };
    if (!chapterBounds[n.chapter]) {
      chapterBounds[n.chapter] = { minX: x, maxX: x + CARD_W, chapter: n.chapter };
    } else {
      chapterBounds[n.chapter].minX = Math.min(chapterBounds[n.chapter].minX, x);
      chapterBounds[n.chapter].maxX = Math.max(chapterBounds[n.chapter].maxX, x + CARD_W);
    }
    maxX = Math.max(maxX, x + CARD_W + 120);
    lastCh = n.chapter;
  }
  return { width: maxX, height: 940 };
}

function escapeHtml(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function parseRichMarkup(raw, defaultSize = 14) {
  const tokens = [];
  const colorStack = [];
  const sizeStack = [];
  let boldDepth = 0, blinkDepth = 0, shakeDepth = 0;
  const s = String(raw ?? "");
  let i = 0, n = s.length;
  while (i < n) {
    if (s[i] === "[") {
      const close = s.indexOf("]", i + 1);
      if (close > i + 1) {
        const tag = s.slice(i + 1, close).trim();
        let ok = false;
        if (tag.startsWith("color=")) { colorStack.push(tag.slice(6).trim()); ok = true; }
        else if (tag === "/color") { colorStack.pop(); ok = true; }
        else if (tag.startsWith("size=")) {
          const sv = parseInt(tag.slice(5).trim(), 10);
          if (!isNaN(sv)) { sizeStack.push(Math.max(8, Math.min(36, sv))); ok = true; }
        }
        else if (tag === "/size") { sizeStack.pop(); ok = true; }
        else if (tag === "b") { boldDepth++; ok = true; }
        else if (tag === "/b") { boldDepth = Math.max(0, boldDepth - 1); ok = true; }
        else if (tag === "blink" || tag.startsWith("blink ")) { blinkDepth++; ok = true; }
        else if (tag === "/blink") { blinkDepth = Math.max(0, blinkDepth - 1); ok = true; }
        else if (tag === "shake" || tag.startsWith("shake ")) { shakeDepth++; ok = true; }
        else if (tag === "/shake") { shakeDepth = Math.max(0, shakeDepth - 1); ok = true; }
        else if (tag.startsWith("pause=")) {
          const pv = parseFloat(tag.slice(6).replace(/\/$/, "").trim());
          if (!isNaN(pv)) { tokens.push({ type: "pause", sec: Math.max(0.05, Math.min(5, pv)) }); ok = true; }
        }
        if (ok) { i = close + 1; continue; }
      }
    }
    tokens.push({
      type: "char",
      ch: s[i],
      color: colorStack.length ? colorStack[colorStack.length - 1] : "",
      size: sizeStack.length ? sizeStack[sizeStack.length - 1] : defaultSize,
      bold: boldDepth > 0,
      blink: blinkDepth > 0,
      shake: shakeDepth > 0
    });
    i++;
  }
  return tokens;
}

function formatLineText(text, shakeWord) {
  const tokens = parseRichMarkup(text || "", 14);
  const plain = tokens.filter(t => t.type === "char").map(t => t.ch).join("");
  let lsStart = -1, lsEnd = -1;
  if (shakeWord) {
    lsStart = plain.indexOf(shakeWord);
    if (lsStart >= 0) lsEnd = lsStart + shakeWord.length;
  }
  let html = "";
  let charIdx = 0;
  for (const tok of tokens) {
    if (tok.type === "pause") {
      html += `<span class="rt-pause-chip">⏱${tok.sec}s</span>`;
      continue;
    }
    const isShake = tok.shake || (lsStart >= 0 && charIdx >= lsStart && charIdx < lsEnd);
    const styles = [];
    if (tok.color) styles.push(`color:${escapeHtml(tok.color)}`);
    if (tok.size && tok.size !== 14) styles.push(`font-size:${tok.size}px`);
    const cls = [];
    if (tok.bold) cls.push("rt-bold");
    if (tok.blink) cls.push("rt-blink");
    if (isShake) cls.push("rt-shake");
    const chHtml = tok.ch === "\n" ? "<br/>" : escapeHtml(tok.ch);
    if (styles.length || cls.length) {
      html += `<span${cls.length ? ` class="${cls.join(" ")}"` : ""}${styles.length ? ` style="${styles.join(";")}"` : ""}>${chHtml}</span>`;
    } else {
      html += chHtml;
    }
    charIdx++;
  }
  return html;
}

function renderLore() {
  const box = document.getElementById("loreList");
  box.innerHTML = DATA.lore_cards.map(c => `
    <div class="lore-card" style="border-left-color:${c.accent}">
      <h4>${escapeHtml(c.title)}</h4>
      <p>${escapeHtml(c.body)}</p>
    </div>
  `).join("");
}

function renderTopMeta() {
  const totalNodes = DATA.nodes.length;
  const totalChoices = DATA.nodes.reduce((a, n) => a + n.metrics.choice_groups, 0);
  const liveCount = DATA.nodes.filter(n => n.runtime === "live").length;
  const fixCount = DATA.nodes.filter(n => n.status === "fix_needed").length;
  document.getElementById("statsPill").textContent =
    `${totalNodes} 节点 · ${totalChoices} 处玩家分支 · ${liveCount} 关 .yarn 实机驱动 · ${fixCount} 处待修断层`;

  const fsBar = document.getElementById("fsBar");
  for (const [id, meta] of Object.entries(DATA.foreshadow_meta)) {
    const count = (DATA.foreshadow_chains[id] || []).length;
    const btn = document.createElement("button");
    btn.className = "fs-chip";
    btn.dataset.fs = id;
    btn.title = meta.desc;
    btn.innerHTML = `<span class="fs-dot" style="background:${meta.color}"></span>${meta.icon} ${meta.label} (${count})`;
    btn.addEventListener("click", () => {
      state.activeFs = state.activeFs === id ? null : id;
      updateHighlights();
    });
    fsBar.appendChild(btn);
  }

  const strip = document.getElementById("pacingStrip");
  strip.innerHTML = "";
  for (const n of DATA.nodes) {
    const seg = document.createElement("div");
    seg.className = "pacing-seg";
    seg.dataset.id = n.id;
    seg.style.background = PACING_COLOR[n.kind] || "#475569";
    seg.title = `${n.display}｜${n.pacing || n.kind}｜${n.summary}`;
    seg.textContent = PACING_SHORT[n.level] || n.level;
    seg.addEventListener("click", () => {
      focusNode(n.id, true);
    });
    strip.appendChild(seg);
  }
}

function renderStage() {
  const dims = computeLayout();
  const stage = document.getElementById("stage");
  stage.style.width = dims.width + "px";
  stage.style.height = dims.height + "px";

  // Chapter bands
  for (const cb of Object.values(chapterBounds)) {
    const div = document.createElement("div");
    div.className = "chapter-band";
    div.style.left = (cb.minX - 18) + "px";
    div.style.width = (cb.maxX - cb.minX + 36) + "px";
    div.style.height = (dims.height - 32) + "px";
    div.style.background = CHAPTER_BG[cb.chapter] || "rgba(255,255,255,0.02)";
    div.innerHTML = `<div class="chapter-title">${escapeHtml(cb.chapter)} <span class="chapter-sub">${escapeHtml(CHAPTER_SUBTITLES[cb.chapter] || "")}</span></div>`;
    stage.appendChild(div);
  }

  // Swimlanes + fixed left viewport rail labels
  const rail = document.getElementById("swimlaneRail");
  rail.innerHTML = "";
  for (const lb of LANE_BANDS) {
    const div = document.createElement("div");
    div.className = "swimlane-bg";
    div.style.top = lb.y + "px";
    div.style.width = (dims.width - 36) + "px";
    div.style.height = lb.h + "px";
    div.style.background = lb.bg;
    stage.appendChild(div);

    const rb = document.createElement("div");
    rb.className = "rail-badge";
    rb.dataset.laneY = String(lb.y + 8);
    rb.style.color = lb.color;
    rb.style.borderColor = `${lb.color}55`;
    rb.textContent = lb.label;
    rail.appendChild(rb);
  }

  // Node cards
  for (const n of DATA.nodes) {
    const pos = nodeLayout[n.id];
    const card = document.createElement("div");
    card.className = `node-card lane-${n.lane} status-${n.status}`;
    card.dataset.id = n.id;
    card.style.left = pos.x + "px";
    card.style.top = pos.y + "px";

    let badgeHtml = `<span class="badge b-impl">已实装</span>`;
    if (n.runtime === "live") badgeHtml = `<span class="badge b-live">LIVE .yarn</span>`;
    else if (n.status === "fix_needed") badgeHtml = `<span class="badge b-fix">⚠️ 断层待修</span>`;
    else if (n.status === "planned") badgeHtml = `<span class="badge b-plan">规划中</span>`;

    const tagPills = [];
    if (n.pacing) tagPills.push(`<span class="mini-tag">${escapeHtml(n.pacing)}</span>`);
    if (n.metrics.lines > 0) tagPills.push(`<span class="mini-tag">${n.metrics.lines} 句</span>`);
    if (n.metrics.has_expr || n.metrics.has_fx) tagPills.push(`<span class="mini-tag expr">🎭 表情/特效</span>`);
    if (n.metrics.if_groups > 0) tagPills.push(`<span class="mini-tag cond">⚡ 条件分支</span>`);

    let choicesHtml = "";
    if (n.choices && n.choices.length > 0) {
      const flatOpts = n.choices.flatMap(g => g.options);
      choicesHtml = `
        <div class="nc-choices">
          <div class="nc-choice-title">🔀 玩家选项分支 (${flatOpts.length})</div>
          <div class="choice-fan">
            ${flatOpts.map(o => `<span class="choice-pill" title="${escapeHtml(o.preview || o.label)}">${escapeHtml(o.label)}</span>`).join("")}
          </div>
        </div>`;
    }

    let fsHtml = "";
    if (n.foreshadows && n.foreshadows.length > 0) {
      fsHtml = `<div class="nc-fs-row">${n.foreshadows.map(fs => {
        const m = DATA.foreshadow_meta[fs.id];
        if (!m) return "";
        return `<span class="nc-fs-pill" style="border-color:${m.color}66;color:${m.color}">${m.icon} ${ROLE_TEXT[fs.role] || fs.role}</span>`;
      }).join("")}</div>`;
    }

    card.innerHTML = `
      <div class="nc-head">
        <div class="nc-title" title="${escapeHtml(n.display)}">${escapeHtml(n.display)}</div>
        ${badgeHtml}
      </div>
      <div class="nc-body">
        <div class="nc-tags">${tagPills.join("")}</div>
        <div class="nc-summary">${escapeHtml(n.summary)}</div>
        ${choicesHtml}
        ${fsHtml}
      </div>
    `;

    card.addEventListener("click", (e) => {
      e.stopPropagation();
      selectNode(n.id);
    });
    card.addEventListener("mouseenter", () => {
      if (!state.activeFs && n.foreshadows.length > 0) {
        highlightFsWires(n.foreshadows.map(f => f.id));
      }
    });
    card.addEventListener("mouseleave", () => {
      if (!state.activeFs) highlightFsWires([]);
    });

    stage.appendChild(card);
  }

  // Measure actual card heights after DOM insert so wires anchor cleanly to midpoints!
  for (const n of DATA.nodes) {
    const el = stage.querySelector(`.node-card[data-id="${CSS.escape(n.id)}"]`);
    if (el) nodeLayout[n.id].h = el.offsetHeight;
  }

  drawWires(dims);
}

function drawWires(dims) {
  const svg = document.getElementById("wires");
  svg.setAttribute("width", dims.width);
  svg.setAttribute("height", dims.height);

  let defs = `<defs>
    <marker id="arrowMain" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1.5 L 10 5 L 0 8.5 z" fill="#5e79a8" />
    </marker>
    <marker id="arrowCross" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1.5 L 10 5 L 0 8.5 z" fill="#2dd4bf" />
    </marker>`;
  for (const [id, m] of Object.entries(DATA.foreshadow_meta)) {
    defs += `<marker id="arrowFs_${id}" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1.5 L 10 5 L 0 8.5 z" fill="${m.color}" />
    </marker>`;
  }
  defs += `</defs>`;

  let paths = "";
  // Main progression arrows
  for (const n of DATA.nodes) {
    const from = nodeLayout[n.id];
    for (const tid of n.next_nodes || []) {
      const to = nodeLayout[tid];
      if (!to) continue;
      const x1 = from.x + from.w;
      const y1 = from.y + Math.min(72, from.h * 0.45);
      const x2 = to.x;
      const y2 = to.y + Math.min(72, to.h * 0.45);
      const dx = Math.max(46, Math.abs(x2 - x1) * 0.46);
      const d = `M ${x1} ${y1} C ${x1 + dx} ${y1}, ${x2 - dx} ${y2}, ${x2 - 4} ${y2}`;
      const isCross = Math.abs(y1 - y2) > 40;
      paths += `<path class="edge-main ${isCross ? "edge-cross" : ""}" data-from="${n.id}" data-to="${tid}" d="${d}" marker-end="url(#${isCross ? "arrowCross" : "arrowMain"})" />`;
    }
  }

  // Cross-chapter foreshadowing arcs
  let arcIdx = 0;
  for (const [fid, chain] of Object.entries(DATA.foreshadow_chains)) {
    const meta = DATA.foreshadow_meta[fid];
    if (!meta || chain.length < 2) continue;
    arcIdx++;
    for (let i = 0; i < chain.length - 1; i++) {
      const a = nodeLayout[chain[i].node_id];
      const b = nodeLayout[chain[i + 1].node_id];
      if (!a || !b) continue;
      const x1 = a.x + a.w * 0.5;
      const y1 = a.y + a.h;
      const x2 = b.x + b.w * 0.5;
      const y2 = b.y + b.h;
      const midX = (x1 + x2) * 0.5;
      const lift = 36 + (arcIdx % 3) * 22;
      const cy = Math.max(y1, y2) + lift;
      const d = `M ${x1} ${y1 + 2} Q ${midX} ${cy}, ${x2} ${y2 + 4}`;
      paths += `<path class="edge-fs" data-fs="${fid}" stroke="${meta.color}" d="${d}" marker-end="url(#arrowFs_${fid})" />`;
    }
  }

  svg.innerHTML = defs + paths;
}

function highlightFsWires(fsIds) {
  const set = new Set(fsIds);
  document.querySelectorAll(".edge-fs").forEach(el => {
    el.classList.toggle("active", set.has(el.dataset.fs));
  });
}

function nodeMatchesFilter(n) {
  if (state.search) {
    const q = state.search.toLowerCase();
    const blob = `${n.display} ${n.level} ${n.summary} ${n.fix_note} ${n.metrics.search_text}`.toLowerCase();
    if (!blob.includes(q)) return false;
  }
  if (state.activeFs) {
    if (!n.foreshadows.some(f => f.id === state.activeFs)) return false;
  }
  switch (state.filter) {
    case "rei": return n.lane === "rei" || n.lane === "both";
    case "p2": return n.lane === "p2" || n.lane === "both";
    case "choices": return n.metrics.choice_groups > 0 || n.metrics.if_groups > 0;
    case "cutscene": return ["cutscene", "choice", "driving", "mystery"].includes(n.kind);
    case "fix": return n.status === "fix_needed";
    case "planned": return n.status === "planned";
    default: return true;
  }
}

function updateHighlights() {
  document.querySelectorAll("#filterBtns .chip").forEach(b => {
    b.classList.toggle("active", b.dataset.filter === state.filter);
  });
  document.querySelectorAll("#fsBar .fs-chip").forEach(b => {
    const active = b.dataset.fs === state.activeFs;
    b.classList.toggle("active", active);
    const meta = DATA.foreshadow_meta[b.dataset.fs];
    b.style.borderColor = active && meta ? meta.color : "";
    b.style.background = active && meta ? `${meta.color}28` : "";
  });

  const visibleSet = new Set();
  for (const n of DATA.nodes) {
    const ok = nodeMatchesFilter(n);
    if (ok) visibleSet.add(n.id);
    const card = document.querySelector(`.node-card[data-id="${CSS.escape(n.id)}"]`);
    if (card) {
      card.classList.toggle("dim", !ok);
      card.classList.toggle("selected", n.id === state.selectedId);
    }
    const seg = document.querySelector(`.pacing-seg[data-id="${CSS.escape(n.id)}"]`);
    if (seg) seg.classList.toggle("selected", n.id === state.selectedId);
  }

  document.querySelectorAll(".edge-main").forEach(el => {
    const both = visibleSet.has(el.dataset.from) && visibleSet.has(el.dataset.to);
    el.classList.toggle("dim", !both);
  });
  highlightFsWires(state.activeFs ? [state.activeFs] : []);
}

function renderAstItems(items) {
  if (!items || items.length === 0) {
    return `<div class="ins-summary" style="color:var(--muted)">本节点为纯动作／机制过渡，无对话台词。</div>`;
  }
  return items.map(it => {
    if (it.type === "line") {
      const sp = DATA.speaker_meta[it.speaker] || { label: it.speaker, color: "#94a3b8" };
      const label = it.tags.name || sp.label;
      const color = it.tags.color || sp.color;
      const badges = [];
      for (const c of it.commands || []) {
        badges.push(`<span class="fx-badge cmd">🎬 ${escapeHtml(c)}</span>`);
      }
      if (it.tags.expr) badges.push(`<span class="fx-badge exp">😀 表情:${escapeHtml(it.tags.expr)}</span>`);
      if (it.tags.fx && it.tags.fx !== "none") badges.push(`<span class="fx-badge exp">✨ 特效:${escapeHtml(it.tags.fx)}</span>`);
      if (it.tags.l_expr || (it.tags.l_fx && it.tags.l_fx !== "none")) {
        badges.push(`<span class="fx-badge lfx">👀 听者:${escapeHtml(it.tags.l_expr || "")} ${escapeHtml(it.tags.l_fx && it.tags.l_fx !== "none" ? it.tags.l_fx : "")}</span>`);
      }
      if (it.tags.auto) badges.push(`<span class="fx-badge">⏱ 自动推进 ${escapeHtml(it.tags.auto)}s</span>`);
      for (const ac of it.after_commands || []) {
        badges.push(`<span class="fx-badge cmd">⏭ 句末:${escapeHtml(ac)}</span>`);
      }
      return `
        <div class="beat-line" style="border-left-color:${color}">
          <div class="beat-top">
            <span class="speaker-name" style="color:${color}">${escapeHtml(label)}</span>
            ${it.tags.id ? `<span class="beat-id">#${escapeHtml(it.tags.id)}</span>` : ""}
          </div>
          <div class="beat-text">${formatLineText(it.text, it.tags.shake || "")}</div>
          ${badges.length ? `<div class="beat-badges">${badges.join("")}</div>` : ""}
        </div>`;
    }
    if (it.type === "command") {
      return `<div class="cmd-pill">&lt;&lt; ${escapeHtml(it.command)} &gt;&gt;</div>`;
    }
    if (it.type === "choice_group") {
      return `
        <div class="split-box">
          <div class="split-header">🔀 玩家选项分支（并排对照）</div>
          <div class="split-cols">
            ${it.choices.map((ch, idx) => `
              <div class="split-col">
                <div class="split-col-head">${idx + 1}. ${escapeHtml(ch.label)}</div>
                ${renderAstItems(ch.items)}
              </div>
            `).join("")}
          </div>
          <div class="rejoin-hint">↓ 分支结束后汇流回主对话线</div>
        </div>`;
    }
    if (it.type === "if_group") {
      return `
        <div class="split-box if-box">
          <div class="split-header">⚡ 条件分支：if ${escapeHtml(it.condition)}</div>
          <div class="split-cols">
            <div class="split-col">
              <div class="split-col-head">条件成立</div>
              ${renderAstItems(it.then_items)}
            </div>
            ${it.else_items && it.else_items.length ? `
              <div class="split-col">
                <div class="split-col-head">否则 (else)</div>
                ${renderAstItems(it.else_items)}
              </div>` : ""}
          </div>
        </div>`;
    }
    return "";
  }).join("");
}

function renderInspector() {
  const ins = document.getElementById("inspector");
  const n = DATA.nodes.find(x => x.id === state.selectedId);
  if (!n) {
    ins.classList.remove("open");
    return;
  }
  ins.classList.add("open");
  document.getElementById("insTitle").textContent = n.display;
  document.getElementById("insMeta").innerHTML = `
    <span>${escapeHtml(n.chapter)}</span>
    <span>·</span>
    <span>${escapeHtml(n.pacing || n.kind)}</span>
    <span>·</span>
    <span>${escapeHtml(n.file)}</span>
    ${n.source && n.source !== n.file ? `<span>→ ${escapeHtml(n.source)}</span>` : ""}
  `;

  const body = document.getElementById("insBody");
  if (state.insTab === "yarn") {
    let raw = n.raw_yarn;
    if (n.extra_nodes) {
      for (const ex of n.extra_nodes) raw += "\n\n" + ex.raw_yarn;
    }
    body.innerHTML = `<pre class="raw-yarn">${escapeHtml(raw)}</pre>`;
    return;
  }

  let html = "";
  if (n.fix_note) {
    html += `<div class="fix-banner"><strong>⚠️ 待修补断层：</strong>${escapeHtml(n.fix_note)}</div>`;
  }
  html += `<div class="ins-summary">${escapeHtml(n.summary)}</div>`;

  if (n.foreshadows && n.foreshadows.length > 0) {
    html += `<div style="display:flex;flex-wrap:wrap;gap:6px">${n.foreshadows.map(fs => {
      const m = DATA.foreshadow_meta[fs.id];
      if (!m) return "";
      return `<button class="fs-chip" onclick="window.__pickFs('${fs.id}')" style="border-color:${m.color}88;color:${m.color}">${m.icon} ${m.label} · ${ROLE_TEXT[fs.role] || fs.role}</button>`;
    }).join("")}</div>`;
  }

  html += renderAstItems(n.ast);

  if (n.extra_nodes && n.extra_nodes.length > 0) {
    for (const ex of n.extra_nodes) {
      html += `<div class="ins-summary" style="border-color:#2dd4bf55"><strong>附加自由互动：${escapeHtml(ex.display)}</strong><br/>${escapeHtml(ex.summary)}</div>`;
      html += renderAstItems(ex.ast);
    }
  }

  body.innerHTML = html;
}

window.__pickFs = function(fid) {
  state.activeFs = state.activeFs === fid ? null : fid;
  updateHighlights();
};

function selectNode(id) {
  state.selectedId = id;
  updateHighlights();
  renderInspector();
}

function applyTransform() {
  const stage = document.getElementById("stage");
  stage.style.transform = `translate(${state.panX}px, ${state.panY}px) scale(${state.scale})`;
  document.getElementById("zoomResetBtn").textContent = Math.round(state.scale * 100) + "%";
  document.querySelectorAll("#swimlaneRail .rail-badge").forEach(rb => {
    const ly = parseFloat(rb.dataset.laneY || "0");
    const screenY = state.panY + ly * state.scale;
    rb.style.top = Math.round(screenY) + "px";
    rb.style.opacity = (screenY < -10 || screenY > document.getElementById("viewport").clientHeight - 30) ? "0" : "1";
  });
}

function focusNode(id, openDrawer) {
  const pos = nodeLayout[id];
  if (!pos) return;
  const vp = document.getElementById("viewport");
  const w = vp.clientWidth;
  const h = vp.clientHeight;
  state.scale = Math.max(state.scale, 0.88);
  state.panX = w * 0.42 - (pos.x + pos.w * 0.5) * state.scale;
  state.panY = h * 0.46 - (pos.y + pos.h * 0.5) * state.scale;
  applyTransform();
  if (openDrawer) selectNode(id);
}

function focusChapter(ch) {
  const cb = chapterBounds[ch];
  if (!cb) return;
  const vp = document.getElementById("viewport");
  const w = vp.clientWidth;
  const h = vp.clientHeight;
  const cw = cb.maxX - cb.minX + 120;
  state.scale = Math.min(0.95, Math.max(0.45, (w - 60) / cw));
  state.panX = w * 0.5 - ((cb.minX + cb.maxX) * 0.5) * state.scale;
  state.panY = Math.max(12, (h - 940 * state.scale) * 0.5);
  applyTransform();
}

function fitAll() {
  const vp = document.getElementById("viewport");
  const stage = document.getElementById("stage");
  const sw = parseFloat(stage.style.width) || 3000;
  const sh = parseFloat(stage.style.height) || 940;
  const s = Math.min((vp.clientWidth - 48) / sw, (vp.clientHeight - 48) / sh, 0.9);
  state.scale = Math.max(0.10, s);
  state.panX = (vp.clientWidth - sw * state.scale) * 0.5;
  state.panY = (vp.clientHeight - sh * state.scale) * 0.5;
  applyTransform();
}

function bindEvents() {
  const vp = document.getElementById("viewport");
  let dragging = false, sx = 0, sy = 0, ox = 0, oy = 0;

  vp.addEventListener("mousedown", (e) => {
    if (e.target.closest(".node-card") || e.target.closest(".zoom-controls") || e.target.closest(".lore-drawer")) return;
    dragging = true;
    sx = e.clientX; sy = e.clientY;
    ox = state.panX; oy = state.panY;
    vp.classList.add("dragging");
  });
  window.addEventListener("mousemove", (e) => {
    if (!dragging) return;
    state.panX = ox + (e.clientX - sx);
    state.panY = oy + (e.clientY - sy);
    applyTransform();
  });
  window.addEventListener("mouseup", () => {
    dragging = false;
    vp.classList.remove("dragging");
  });

  vp.addEventListener("wheel", (e) => {
    e.preventDefault();
    const rect = vp.getBoundingClientRect();
    const mx = e.clientX - rect.left;
    const my = e.clientY - rect.top;
    const prev = state.scale;
    const factor = e.deltaY < 0 ? 1.12 : 0.89;
    state.scale = Math.min(1.6, Math.max(0.10, prev * factor));
    state.panX = mx - ((mx - state.panX) / prev) * state.scale;
    state.panY = my - ((my - state.panY) / prev) * state.scale;
    applyTransform();
  }, { passive: false });

  document.querySelectorAll("#filterBtns .chip").forEach(btn => {
    btn.addEventListener("click", () => {
      state.filter = btn.dataset.filter;
      updateHighlights();
    });
  });

  document.getElementById("searchInput").addEventListener("input", (e) => {
    state.search = e.target.value.trim();
    updateHighlights();
  });

  document.getElementById("zoomInBtn").addEventListener("click", () => { state.scale = Math.min(1.6, state.scale * 1.18); applyTransform(); });
  document.getElementById("zoomOutBtn").addEventListener("click", () => { state.scale = Math.max(0.10, state.scale * 0.85); applyTransform(); });
  document.getElementById("zoomResetBtn").addEventListener("click", () => { state.scale = 1.0; applyTransform(); });
  document.getElementById("fitAllBtn").addEventListener("click", fitAll);
  document.querySelectorAll("[data-jump-ch]").forEach(b => {
    b.addEventListener("click", () => focusChapter(b.dataset.jumpCh));
  });

  document.getElementById("insCloseBtn").addEventListener("click", () => {
    state.selectedId = null;
    updateHighlights();
    renderInspector();
  });

  document.querySelectorAll(".ins-tab").forEach(t => {
    t.addEventListener("click", () => {
      state.insTab = t.dataset.tab;
      document.querySelectorAll(".ins-tab").forEach(x => x.classList.toggle("active", x.dataset.tab === state.insTab));
      renderInspector();
    });
  });

  const loreDrawer = document.getElementById("loreDrawer");
  document.getElementById("toggleLoreBtn").addEventListener("click", () => loreDrawer.classList.toggle("open"));
  document.getElementById("closeLoreBtn").addEventListener("click", () => loreDrawer.classList.remove("open"));

  window.addEventListener("keydown", (e) => {
    if (e.key === "Escape") {
      state.selectedId = null;
      loreDrawer.classList.remove("open");
      updateHighlights();
      renderInspector();
    }
  });
}

renderLore();
renderTopMeta();
renderStage();
bindEvents();
focusChapter("序章");
updateHighlights();
</script>
</body>
</html>
"""


def main() -> int:
    dataset = build_dataset()
    OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    payload = json.dumps(dataset, ensure_ascii=False)
    html = HTML_TEMPLATE.replace("__STORY_DATA_JSON__", payload)
    OUT_HTML.write_text(html, encoding="utf-8")
    live_nodes = sum(1 for n in dataset["nodes"] if n["runtime"] == "live")
    choice_groups = sum(n["metrics"]["choice_groups"] for n in dataset["nodes"])
    print(f"Generated {OUT_HTML} ({len(dataset['nodes'])} nodes, {live_nodes} live .yarn nodes, {choice_groups} player choice groups)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
