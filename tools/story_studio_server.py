#!/usr/bin/env python3
"""
FiveMinuteMore Story Studio Server
- Serves the interactive paginated Story & Cutscene Visual Editor UI on localhost
- Reads story/*.yarn as the single source of truth
- Saves visual edits (nodes, connections, dialogue lines, expressions, FX,
  choice branches, or raw .yarn source) directly back to story/*.yarn
- Also refreshes static docs/story_board.html snapshot on save
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import threading
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
STORY_DIR = ROOT / "story"
UI_HTML_PATH = ROOT / "tools" / "story_studio_ui.html"
STATIC_OUT_HTML = ROOT / "docs" / "story_board.html"

# Reuse parser & constants from build_story_board.py
sys.path.insert(0, str(ROOT / "tools"))
import build_story_board as parser_mod  # noqa: E402

CHAPTER_FILE_MAP = {
    "开场": "00_prologue_rei.yarn",
    "序章": "01_prologue_p2.yarn",
    "第一章": "02_chapter1_h06.yarn",
    "第二章": "03_chapter2_city_investigation.yarn",
    "第三章": "04_chapter3_red_sea_roadtrip.yarn",
    "第四章": "05_chapter4_return_to_ohi.yarn",
}

CHAPTER_ORDER_MAP = {
    "开场": 0,
    "序章": 1,
    "第一章": 2,
    "第二章": 3,
    "第三章": 4,
    "第四章": 5,
}

EXPR_OPTIONS = [
    "", "neutral", "happy", "sparkle", "shocked", "teary", "speechless",
    "fierce", "annoyed", "eyes_closed", "closed", "tired", "panic", "angry", "serious",
]
FX_OPTIONS = ["", "none", "happy", "sparkle", "gloom", "angry", "fierce", "sigh"]

_LOCK = threading.Lock()


def build_studio_payload() -> dict[str, Any]:
    data = parser_mod.build_dataset()
    # Expose ALL nodes including helper nodes (like 0-7 barks) + edit enums
    data["expr_options"] = EXPR_OPTIONS
    data["fx_options"] = FX_OPTIONS
    data["chapter_files"] = CHAPTER_FILE_MAP
    data["editable"] = True
    return data


def _format_tags(tags: dict[str, Any]) -> str:
    if not tags:
        return ""
    ordered_keys = [
        "id", "name", "color", "voice", "expr", "fx",
        "l_expr", "l_fx", "keep_listener", "keep_expr",
        "cps", "auto", "shake", "stomps",
    ]
    parts: list[str] = []
    seen: set[str] = set()
    for k in ordered_keys + [k for k in tags.keys() if k not in ordered_keys]:
        if k in seen or k not in tags:
            continue
        seen.add(k)
        v = tags[k]
        if v is None or v == "" or v is False:
            continue
        if v is True:
            parts.append(f"#{k}")
        else:
            parts.append(f"#{k}:{v}")
    return (" " + " ".join(parts)) if parts else ""


def serialize_ast_items(items: list[dict[str, Any]], indent: int = 0) -> list[str]:
    pad = " " * indent
    out: list[str] = []
    for it in items:
        t = it.get("type", "")
        if t == "command":
            cmd = str(it.get("command", "")).strip()
            if cmd:
                out.append(f"{pad}<<{cmd}>>")
        elif t == "line":
            for c in it.get("commands", []) or []:
                cs = str(c).strip()
                if cs:
                    out.append(f"{pad}<<{cs}>>")
            speaker = str(it.get("speaker", "system")).strip() or "system"
            text = str(it.get("text", "")).strip()
            tag_str = _format_tags(it.get("tags", {}) or {})
            out.append(f"{pad}{speaker}: {text}{tag_str}")
            for ac in it.get("after_commands", []) or []:
                acs = str(ac).strip()
                if acs:
                    if not acs.startswith("on_finish "):
                        acs = "on_finish " + acs
                    out.append(f"{pad}<<{acs}>>")
        elif t == "choice_group":
            for c in it.get("commands", []) or []:
                cs = str(c).strip()
                if cs:
                    out.append(f"{pad}<<{cs}>>")
            for ch in it.get("choices", []) or []:
                label = str(ch.get("label", "选项")).strip() or "选项"
                out.append(f"{pad}-> {label}")
                sub_lines = serialize_ast_items(ch.get("items", []) or [], indent + 4)
                if not sub_lines:
                    out.append(f"{pad}    // (待补充分支内容)")
                else:
                    out.extend(sub_lines)
        elif t == "if_group":
            cond = str(it.get("condition", "$flag")).strip()
            out.append(f"{pad}<<if {cond}>>")
            out.extend(serialize_ast_items(it.get("then_items", []) or [], indent + 4))
            else_items = it.get("else_items", []) or []
            if else_items:
                out.append(f"{pad}<<else>>")
                out.extend(serialize_ast_items(else_items, indent + 4))
            out.append(f"{pad}<<endif>>")
    return out


def serialize_node_block(node: dict[str, Any]) -> str:
    if node.get("raw_mode") and str(node.get("raw_yarn", "")).strip():
        raw = str(node["raw_yarn"]).replace("\r\n", "\n").strip()
        if not raw.endswith("==="):
            raw += "\n==="
        return raw

    header_lines = [f"title: {node['id']}"]
    ch = str(node.get("chapter", "第一章"))
    ch_order = node.get("chapter_order", CHAPTER_ORDER_MAP.get(ch, 2))
    order_val = node.get("order", 99)
    if isinstance(order_val, float) and order_val.is_integer():
        order_str = str(int(order_val))
    else:
        order_str = str(order_val)

    ordered_headers = [
        ("chapter", ch),
        ("chapter_order", str(ch_order)),
        ("order", order_str),
        ("level", str(node.get("level", node["id"]))),
        ("display", str(node.get("display", node["id"]))),
        ("lane", str(node.get("lane", "rei"))),
        ("kind", str(node.get("kind", "cutscene"))),
        ("pacing", str(node.get("pacing", ""))),
        ("status", str(node.get("status", "planned"))),
        ("runtime", str(node.get("runtime", "planned"))),
    ]
    if node.get("hidden_in_lane"):
        ordered_headers.append(("hidden_in_lane", "true"))
    if str(node.get("fix_note", "")).strip():
        ordered_headers.append(("fix_note", str(node["fix_note"]).strip()))
    ordered_headers.append(("summary", str(node.get("summary", "")).strip()))

    fs_list = node.get("foreshadows", []) or []
    if fs_list:
        fs_str = ", ".join(f"{f['id']}:{f.get('role', 'echo')}" for f in fs_list if f.get("id"))
        if fs_str:
            ordered_headers.append(("foreshadow", fs_str))

    src = str(node.get("source", "")).strip()
    if src:
        ordered_headers.append(("source", src))

    next_nodes = [str(x).strip() for x in (node.get("next_nodes", []) or []) if str(x).strip()]
    if next_nodes:
        ordered_headers.append(("next_nodes", ", ".join(next_nodes)))

    for k, v in ordered_headers:
        if v != "":
            header_lines.append(f"{k}: {v}")

    body_lines = serialize_ast_items(node.get("ast", []) or [], 0)
    return "\n".join(header_lines) + "\n---\n" + ("\n".join(body_lines) + "\n" if body_lines else "") + "==="


def _split_raw_blocks(text: str) -> list[tuple[str, str]]:
    """Return [(title, raw_block_with_terminator), ...] preserving exact untouched blocks."""
    out: list[tuple[str, str]] = []
    parts = re.split(r"(?m)^===\s*$", text.replace("\r\n", "\n"))
    for p in parts:
        blk = p.strip()
        if not blk or "---" not in blk:
            continue
        hdr = blk.split("---", 1)[0]
        m = re.search(r"(?m)^title\s*:\s*(.+?)\s*$", hdr)
        title = m.group(1).strip() if m else ""
        out.append((title, blk + "\n==="))
    return out


def _find_node_file(node_id: str) -> Path | None:
    for yp in sorted(STORY_DIR.glob("*.yarn")):
        for title, _ in _split_raw_blocks(yp.read_text(encoding="utf-8")):
            if title == node_id:
                return yp
    return None


def _target_file_for_node(node: dict[str, Any]) -> Path:
    explicit = str(node.get("file", "")).strip()
    if explicit:
        cand = ROOT / explicit
        if cand.parent == STORY_DIR and cand.suffix == ".yarn":
            return cand
    ch = str(node.get("chapter", "第一章"))
    if ch == "序章" and str(node.get("lane", "")) == "rei":
        return STORY_DIR / "00_prologue_rei.yarn"
    fname = CHAPTER_FILE_MAP.get(ch, "03_chapter2_city_investigation.yarn")
    return STORY_DIR / fname


def _write_blocks(path: Path, blocks: list[tuple[str, str]]) -> None:
    content = "\n\n".join(b for _, b in blocks).strip() + "\n"
    path.write_text(content, encoding="utf-8")


def save_node(payload: dict[str, Any]) -> dict[str, Any]:
    with _LOCK:
        node = payload.get("node", payload)
        node_id = str(node.get("id", "")).strip()
        if not node_id or not re.match(r"^[A-Za-z0-9_]+$", node_id):
            raise ValueError("节点 ID 只能包含字母、数字和下划线 (例如 Chapter2_04_Lab)。")
        prev_id = str(payload.get("original_id", node_id)).strip() or node_id
        existing_file = _find_node_file(prev_id)
        target_file = existing_file if existing_file is not None else _target_file_for_node(node)

        # If creating a new node with a duplicate ID, reject cleanly
        if existing_file is None and _find_node_file(node_id) is not None:
            raise ValueError(f"节点 ID '{node_id}' 已存在，请换一个唯一 ID。")

        if not node.get("source"):
            node["source"] = target_file.relative_to(ROOT).as_posix()

        new_block = serialize_node_block(node)

        if target_file.exists():
            blocks = _split_raw_blocks(target_file.read_text(encoding="utf-8"))
        else:
            blocks = []

        replaced = False
        updated: list[tuple[str, str]] = []
        for title, raw_blk in blocks:
            if title == prev_id:
                updated.append((node_id, new_block))
                replaced = True
            else:
                updated.append((title, raw_blk))
        if not replaced:
            updated.append((node_id, new_block))

        _write_blocks(target_file, updated)

        # Optional: auto-connect from parent node when creating a new node
        connect_from = str(payload.get("connect_from", "")).strip()
        if connect_from and connect_from != node_id:
            _add_connection_unlocked(connect_from, node_id)

        _refresh_static_snapshot()
        return {"ok": True, "file": target_file.relative_to(ROOT).as_posix(), "data": build_studio_payload()}


def _add_connection_unlocked(from_id: str, to_id: str, remove: bool = False) -> bool:
    fpath = _find_node_file(from_id)
    if fpath is None:
        return False
    blocks = _split_raw_blocks(fpath.read_text(encoding="utf-8"))
    changed = False
    new_blocks: list[tuple[str, str]] = []
    for title, raw_blk in blocks:
        if title != from_id:
            new_blocks.append((title, raw_blk))
            continue
        hdr, body = raw_blk.split("---", 1)
        hdr_lines = hdr.splitlines()
        found = False
        out_hdr: list[str] = []
        for hl in hdr_lines:
            if hl.strip().startswith("next_nodes:"):
                found = True
                cur = [x.strip() for x in hl.split(":", 1)[1].split(",") if x.strip()]
                if remove:
                    cur = [x for x in cur if x != to_id]
                elif to_id not in cur:
                    cur.append(to_id)
                if cur:
                    out_hdr.append("next_nodes: " + ", ".join(cur))
                changed = True
            else:
                out_hdr.append(hl)
        if not found and not remove:
            out_hdr.append(f"next_nodes: {to_id}")
            changed = True
        new_blocks.append((title, "\n".join(out_hdr) + "\n---" + body))
    if changed:
        _write_blocks(fpath, new_blocks)
    return changed


def delete_node(node_id: str) -> dict[str, Any]:
    with _LOCK:
        fpath = _find_node_file(node_id)
        if fpath is None:
            raise ValueError(f"找不到节点 '{node_id}'")
        blocks = _split_raw_blocks(fpath.read_text(encoding="utf-8"))
        remaining = [(t, b) for t, b in blocks if t != node_id]
        _write_blocks(fpath, remaining)

        # Clean up references in next_nodes across all files
        for yp in sorted(STORY_DIR.glob("*.yarn")):
            blks = _split_raw_blocks(yp.read_text(encoding="utf-8"))
            mod = False
            out_blks: list[tuple[str, str]] = []
            for t, b in blks:
                hdr, body = b.split("---", 1)
                if f"{node_id}" in hdr:
                    hlines = []
                    for hl in hdr.splitlines():
                        if hl.strip().startswith("next_nodes:"):
                            cur = [x.strip() for x in hl.split(":", 1)[1].split(",") if x.strip() and x.strip() != node_id]
                            if cur:
                                hlines.append("next_nodes: " + ", ".join(cur))
                            mod = True
                        else:
                            hlines.append(hl)
                    out_blks.append((t, "\n".join(hlines) + "\n---" + body))
                else:
                    out_blks.append((t, b))
            if mod:
                _write_blocks(yp, out_blks)

        _refresh_static_snapshot()
        return {"ok": True, "data": build_studio_payload()}


def toggle_connection(from_id: str, to_id: str, remove: bool = False) -> dict[str, Any]:
    with _LOCK:
        _add_connection_unlocked(from_id, to_id, remove=remove)
        _refresh_static_snapshot()
        return {"ok": True, "data": build_studio_payload()}


def render_ui_html(embedded_data: dict[str, Any] | None = None) -> str:
    html = UI_HTML_PATH.read_text(encoding="utf-8")
    if embedded_data is not None:
        # The offline export button also names this marker in a JS string.
        # Replace only the data initializer, and keep story text inside <script>.
        payload = json.dumps(embedded_data, ensure_ascii=False).replace("<", r"\u003c")
        html = html.replace("/*__EMBEDDED_DATA__*/null", payload, 1)
    return html


def _refresh_static_snapshot() -> None:
    if not UI_HTML_PATH.exists():
        return
    snap = build_studio_payload()
    snap["editable"] = False
    STATIC_OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    STATIC_OUT_HTML.write_text(render_ui_html(snap), encoding="utf-8")


class StudioHandler(BaseHTTPRequestHandler):
    # A Windows shell launch can succeed even when no browser loads the board.
    story_reads = 0

    def log_message(self, fmt: str, *args: Any) -> None:
        # Keep console tidy
        pass

    def _send_json(self, obj: Any, status: int = 200) -> None:
        raw = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _send_html(self, html: str, status: int = 200) -> None:
        raw = html.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _read_json_body(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length", "0") or "0")
        raw = self.rfile.read(length) if length > 0 else b"{}"
        return json.loads(raw.decode("utf-8"))

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path in ("/", "/index.html", "/story_board.html"):
            self._send_html(render_ui_html(None))
        elif parsed.path == "/api/health":
            self._send_json({"ok": True, "studio": "FiveMinuteMore", "story_reads": self.story_reads})
        elif parsed.path == "/api/story":
            self._send_json(build_studio_payload())
            type(self).story_reads += 1
        else:
            self._send_json({"error": "Not found"}, 404)

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        try:
            body = self._read_json_body()
            if parsed.path == "/api/node/save":
                self._send_json(save_node(body))
            elif parsed.path == "/api/node/delete":
                self._send_json(delete_node(str(body.get("id", ""))))
            elif parsed.path == "/api/node/connect":
                self._send_json(toggle_connection(
                    str(body.get("from", "")),
                    str(body.get("to", "")),
                    bool(body.get("remove", False)),
                ))
            else:
                self._send_json({"error": "Not found"}, 404)
        except Exception as exc:
            self._send_json({"ok": False, "error": str(exc)}, 400)


def main() -> int:
    ap = argparse.ArgumentParser(description="FiveMinuteMore Visual Story Studio Server")
    ap.add_argument("--port", type=int, default=18790)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--open", action="store_true", help="Open browser after binding")
    ap.add_argument("--export-static", action="store_true", help="Only regenerate docs/story_board.html and exit")
    args = ap.parse_args()

    if args.export_static:
        _refresh_static_snapshot()
        print(f"Exported static snapshot to {STATIC_OUT_HTML}")
        return 0

    _refresh_static_snapshot()
    server = ThreadingHTTPServer((args.host, args.port), StudioHandler)
    url = f"http://{args.host}:{args.port}/"
    print(f"FiveMinuteMore Story Studio running at {url} (Press Ctrl+C to stop)")
    sys.stdout.flush()
    if args.open:
        threading.Timer(0.25, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
