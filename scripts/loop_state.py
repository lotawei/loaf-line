#!/usr/bin/env python3
"""自主迭代队列状态（机器可读的单写者状态文件）。

用法:
  python3 scripts/loop_state.py status
  python3 scripts/loop_state.py next
  python3 scripts/loop_state.py add --id <id> --title <t> --acceptance <a> [--order N]
  python3 scripts/loop_state.py start <id> [--branch auto/<id>]
  python3 scripts/loop_state.py done <id> --commit <sha> [--note "..."] [--tests N]
  python3 scripts/loop_state.py fail <id> --error "..." [--note "..."]
  python3 scripts/loop_state.py block <id> --note "..."
  python3 scripts/loop_state.py validate

约定：
- 这是队列的唯一事实来源；`docs/design/autonomous-loop.md` 的队列表/日志只给人看。
- 每轮只改自己那项，写完即原子落盘（tmp + os.replace）。
- `fail` 后连续失败达到 max_consecutive_failures 会打印 circuit_open 并以退出码 3 结束，
  调用方（cron 代理）应暂停主循环 cron 并通知龙伟。
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
from datetime import datetime
from pathlib import Path

DEFAULT_STATE = Path(__file__).resolve().parent.parent / "docs" / "design" / "autonomous-loop.state.json"
VALID_STATUSES = {"queued", "in_progress", "wip", "done", "blocked"}
HISTORY_LIMIT = 60


def now_iso() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def load_state(path: Path) -> dict:
    with open(path, "r", encoding="utf-8") as fh:
        data = json.load(fh)
    if not isinstance(data, dict) or not isinstance(data.get("items"), list):
        raise ValueError("state file must be an object with an items list")
    for item in data["items"]:
        if not isinstance(item, dict) or not item.get("id"):
            raise ValueError(f"bad item: {item!r}")
        if item.get("status") not in VALID_STATUSES:
            raise ValueError(f"bad status for {item.get('id')}: {item.get('status')!r}")
    return data


def save_state(path: Path, state: dict) -> None:
    state["schema_version"] = 1
    state["updated_at"] = now_iso()
    history = state.get("history")
    if isinstance(history, list) and len(history) > HISTORY_LIMIT:
        state["history"] = history[-HISTORY_LIMIT:]
    fd, tmp = tempfile.mkstemp(prefix=".loop-state-", suffix=".json", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(state, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def find_item(state: dict, item_id: str) -> dict:
    for item in state["items"]:
        if item.get("id") == item_id:
            return item
    raise KeyError(f"unknown item id: {item_id}")


def sorted_items(state: dict) -> list[dict]:
    return sorted(state["items"], key=lambda it: (int(it.get("order", 999)), str(it.get("id"))))


def pick_next(state: dict) -> dict | None:
    items = sorted_items(state)
    # 先续做未完成/失败待续的项，再取下一个 queued。
    for status in ("in_progress", "wip"):
        for item in items:
            if item.get("status") == status:
                return item
    for item in items:
        if item.get("status") == "queued":
            return item
    return None


def append_history(state: dict, entry: dict) -> None:
    history = state.setdefault("history", [])
    if not isinstance(history, list):
        history = []
        state["history"] = history
    history.append(entry)


def cmd_status(state: dict) -> int:
    for item in sorted_items(state):
        extra = ""
        if item.get("attempts"):
            extra += f" attempts={item['attempts']}"
        if item.get("commit"):
            extra += f" commit={item['commit']}"
        if item.get("last_error"):
            extra += f" last_error={str(item['last_error'])[:80]!r}"
        print(f"{item['order']:>2} {item['id']:<16} {item['status']:<11}{extra}")
    print(
        "consecutive_failures={} max={}".format(
            state.get("consecutive_failures", 0), state.get("max_consecutive_failures", 2)
        )
    )
    last = state.get("last_cycle", {})
    print(
        "last_cycle id={id} status={status} commit={commit}".format(
            id=last.get("id"), status=last.get("status"), commit=last.get("commit")
        )
    )
    return 0


def cmd_next(state: dict) -> int:
    item = pick_next(state)
    if item is None:
        print("NO_ITEM")
        return 4
    print(item["id"])
    return 0


def cmd_add(state: dict, args: argparse.Namespace) -> int:
    new_id = str(args.id).strip()
    title = str(args.title).strip()
    acceptance = str(args.acceptance).strip()
    if not new_id:
        raise ValueError("id must not be empty")
    if not title:
        raise ValueError("title must not be empty")
    if not acceptance:
        raise ValueError("acceptance must not be empty")
    if any(item.get("id") == new_id for item in state["items"]):
        raise ValueError(f"duplicate item id: {new_id}")
    orders = [int(item.get("order", 0)) for item in state["items"]]
    if args.order is None:
        order = max(orders) + 1 if orders else 1
    else:
        order = int(args.order)
        if order in orders:
            raise ValueError(f"duplicate item order: {order}")
    state["items"].append(
        {
            "id": new_id,
            "order": order,
            "title": title,
            "acceptance": acceptance,
            "status": "queued",
            "attempts": 0,
        }
    )
    validate_state(state)
    print(f"added {new_id} order={order}")
    return 0


def cmd_start(state: dict, args: argparse.Namespace) -> int:
    item = find_item(state, args.id)
    if item.get("status") == "done":
        print(f"already done: {args.id}", file=sys.stderr)
        return 2
    item["status"] = "in_progress"
    item["attempts"] = int(item.get("attempts", 0)) + 1
    item["branch"] = args.branch or item.get("branch") or f"auto/{args.id}"
    item["started_at"] = now_iso()
    item.pop("last_error", None)
    state["last_cycle"] = {"id": args.id, "status": "running", "at": item["started_at"]}
    print(f"start {args.id} attempt={item['attempts']} branch={item['branch']}")
    return 0


def cmd_done(state: dict, args: argparse.Namespace) -> int:
    item = find_item(state, args.id)
    at = now_iso()
    item["status"] = "done"
    item["commit"] = args.commit
    item["done_at"] = at
    if args.note:
        item["note"] = args.note
    if args.tests is not None:
        item["tests"] = args.tests
    item.pop("last_error", None)
    state["consecutive_failures"] = 0
    state["last_cycle"] = {"id": args.id, "status": "completed", "commit": args.commit, "at": at}
    append_history(
        state,
        {"at": at, "id": args.id, "status": "done", "commit": args.commit, "tests": args.tests},
    )
    print(f"done {args.id} commit={args.commit}")
    return 0


def cmd_fail(state: dict, args: argparse.Namespace) -> int:
    item = find_item(state, args.id)
    at = now_iso()
    item["status"] = "wip"
    item["last_error"] = args.error
    if args.note:
        item["note"] = args.note
    failures = int(state.get("consecutive_failures", 0)) + 1
    max_failures = int(state.get("max_consecutive_failures", 2))
    state["consecutive_failures"] = failures
    state["last_cycle"] = {"id": args.id, "status": "failed", "error": args.error, "at": at}
    append_history(state, {"at": at, "id": args.id, "status": "failed", "error": args.error})
    circuit_open = failures >= max_failures
    payload = {"id": args.id, "consecutive_failures": failures, "max_consecutive_failures": max_failures, "circuit_open": circuit_open}
    print(json.dumps(payload, ensure_ascii=False))
    return 3 if circuit_open else 0


def cmd_block(state: dict, args: argparse.Namespace) -> int:
    item = find_item(state, args.id)
    item["status"] = "blocked"
    item["note"] = args.note
    item["blocked_at"] = now_iso()
    print(f"blocked {args.id}")
    return 0


def validate_state(state: dict) -> None:
    ids = [it["id"] for it in state["items"]]
    if len(ids) != len(set(ids)):
        raise ValueError("duplicate item ids")
    orders = [int(it.get("order", 0)) for it in state["items"]]
    if len(orders) != len(set(orders)):
        raise ValueError("duplicate item orders")


def cmd_validate(state: dict) -> int:
    validate_state(state)
    print(f"state ok: {len(state['items'])} items")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="loaf-line autonomous loop state")
    parser.add_argument("--file", type=Path, default=DEFAULT_STATE)
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("status")
    sub.add_parser("next")
    sub.add_parser("validate")

    p_add = sub.add_parser("add")
    p_add.add_argument("--id", required=True)
    p_add.add_argument("--title", required=True)
    p_add.add_argument("--acceptance", required=True)
    p_add.add_argument("--order", type=int, default=None)

    p_start = sub.add_parser("start")
    p_start.add_argument("id")
    p_start.add_argument("--branch", default="")

    p_done = sub.add_parser("done")
    p_done.add_argument("id")
    p_done.add_argument("--commit", required=True)
    p_done.add_argument("--note", default="")
    p_done.add_argument("--tests", type=int, default=None)

    p_fail = sub.add_parser("fail")
    p_fail.add_argument("id")
    p_fail.add_argument("--error", required=True)
    p_fail.add_argument("--note", default="")

    p_block = sub.add_parser("block")
    p_block.add_argument("id")
    p_block.add_argument("--note", required=True)

    args = parser.parse_args(argv)
    try:
        state = load_state(args.file)
        if args.cmd == "status":
            return cmd_status(state)
        if args.cmd == "next":
            return cmd_next(state)
        if args.cmd == "validate":
            return cmd_validate(state)
        if args.cmd == "add":
            code = cmd_add(state, args)
            if code == 0:
                save_state(args.file, state)
            return code
        if args.cmd == "start":
            code = cmd_start(state, args)
            if code == 0:
                save_state(args.file, state)
            return code
        if args.cmd == "done":
            code = cmd_done(state, args)
            save_state(args.file, state)
            return code
        if args.cmd == "fail":
            code = cmd_fail(state, args)
            save_state(args.file, state)
            return code
        if args.cmd == "block":
            code = cmd_block(state, args)
            save_state(args.file, state)
            return code
    except (FileNotFoundError, json.JSONDecodeError, ValueError, KeyError) as exc:
        print(f"loop_state error: {exc}", file=sys.stderr)
        return 1
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
