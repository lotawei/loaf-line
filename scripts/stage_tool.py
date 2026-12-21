#!/usr/bin/env python3
"""关卡数据批量工具：validate / clone / set / stats / diff。

纯标准库；默认仓库根为脚本的上级目录，可用 --root 覆盖。
校验器只写一份（GDScript sim/stage_schema.gd）：validate 通过 subprocess 调
scripts/validate_stage_data.gd；Python 侧仅做写盘前的最小结构检查。
"""

from __future__ import annotations

import argparse
import copy
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

DEFAULT_ROOT = Path(__file__).resolve().parent.parent
SCHEMA_VERSION = 1
ECONOMY_OVERRIDE_KEYS = {
    "starting_gold",
    "gold_per_round",
    "gold_per_win",
    "starting_hearts",
    "reroll_cost",
    "interest_per_stack",
    "interest_cap",
    "sell_refund_floor",
}
FORBIDDEN_OVERRIDE_KEYS = {
    "wins_to_clear",
    "shop_slot_count",
    "bench_slot_count",
    "rarity_price",
}
RARITIES = ["common", "uncommon", "rare"]


def _is_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _read_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as fh:
        data = json.load(fh)
    if not isinstance(data, dict):
        raise ValueError(f"{path} 顶层必须是对象")
    return data


def _write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _runs_dir(root: Path) -> Path:
    return root / "data" / "stages" / "runs"


def _stage_path(root: Path, stage_id: str) -> Path:
    return _runs_dir(root) / f"{stage_id}.json"


def _load_units(root: Path) -> dict:
    units: dict = {}
    unit_dir = root / "data" / "units"
    if not unit_dir.is_dir():
        return units
    for path in sorted(unit_dir.glob("*.json")):
        try:
            data = _read_json(path)
        except Exception:
            continue
        unit_id = str(data.get("id", ""))
        if unit_id:
            units[unit_id] = data
    return units


def _load_event_flags(root: Path) -> dict:
    events: dict = {}
    event_dir = root / "data" / "events"
    if not event_dir.is_dir():
        return events
    for path in sorted(event_dir.glob("*.json")):
        try:
            data = _read_json(path)
        except Exception:
            continue
        event_id = str(data.get("id", ""))
        if event_id:
            events[event_id] = bool(data.get("enabled", False))
    return events


def _minimal_validate_stage(stage: object, root: Path, label: str) -> list[str]:
    """写盘前的最小结构检查（完整规则以 GDScript 校验器为唯一来源）。"""
    errors: list[str] = []
    if not isinstance(stage, dict):
        return [f"{label}: 顶层必须是对象"]
    d = stage
    units = _load_units(root)
    if d.get("schema_version") != SCHEMA_VERSION or not _is_int(d.get("schema_version")):
        errors.append(f"{label}: schema_version 必须是 {SCHEMA_VERSION}")
    stem = Path(label).stem
    stage_id = d.get("id")
    if not isinstance(stage_id, str) or not stage_id:
        errors.append(f"{label}: id 不能为空")
    elif stage_id != stem:
        errors.append(f"{label}: id={stage_id} 必须与文件名一致")
    if not isinstance(d.get("name"), str) or not d["name"].strip():
        errors.append(f"{label}: name 必须是非空字符串")
    if not _is_int(d.get("order")) or d["order"] <= 0:
        errors.append(f"{label}: order 必须是正整数")
    pool = d.get("unit_pool")
    if not isinstance(pool, str) or not pool:
        errors.append(f"{label}: unit_pool 必须是非空字符串")
    elif not (root / "data" / "roster" / f"{pool}.json").is_file():
        errors.append(f"{label}: unit_pool={pool} 不存在 data/roster/{pool}.json")

    if "hard" in d and not isinstance(d["hard"], bool):
        errors.append(f"{label}: hard 必须是布尔值（困难关标 true）")
    if "unlock_after" in d:
        after = d["unlock_after"]
        if not isinstance(after, str) or not after.strip():
            errors.append(f"{label}: unlock_after 必须是非空关卡 id")
        elif after == d.get("id"):
            errors.append(f"{label}: unlock_after 不能指向自己")
        elif not (root / "data" / "stages" / "runs" / f"{after}.json").is_file():
            errors.append(f"{label}: unlock_after={after} 不存在于 runs/")
    economy = d.get("economy", {})
    if economy is not None:
        if not isinstance(economy, dict):
            errors.append(f"{label}: economy 必须是对象")
        else:
            for key in economy:
                if key != "overrides":
                    errors.append(f"{label}: economy.{key} 不是允许的字段（只有 overrides）")
            overrides = economy.get("overrides", {})
            if not isinstance(overrides, dict):
                errors.append(f"{label}: economy.overrides 必须是对象")
            else:
                for key, value in overrides.items():
                    if key in FORBIDDEN_OVERRIDE_KEYS:
                        errors.append(f"{label}: economy.overrides.{key} 禁止按关覆盖")
                    elif key not in ECONOMY_OVERRIDE_KEYS:
                        errors.append(f"{label}: economy.overrides.{key} 不在白名单")
                    elif not _is_int(value):
                        errors.append(f"{label}: economy.overrides.{key} 必须是整数")
                    elif key == "starting_hearts" and value < 1:
                        errors.append(f"{label}: economy.overrides.{key} 必须 >= 1")
                    elif value < 0:
                        errors.append(f"{label}: economy.overrides.{key} 必须 >= 0")

    if "events" in d:
        events_cfg = d["events"]
        if not isinstance(events_cfg, dict):
            errors.append(f"{label}: events 必须是对象")
        else:
            for key in events_cfg:
                if key not in ("enabled", "per_round"):
                    errors.append(f"{label}: events.{key} 不是允许的字段")
            if "enabled" in events_cfg:
                enabled = events_cfg["enabled"]
                if not isinstance(enabled, list):
                    errors.append(f"{label}: events.enabled 必须是数组")
                else:
                    flags = _load_event_flags(root)
                    seen = set()
                    for i, event_id in enumerate(enabled):
                        if not isinstance(event_id, str) or not event_id:
                            errors.append(f"{label}: events.enabled[{i}] 必须是事件 id")
                            continue
                        if event_id in seen:
                            errors.append(f"{label}: events.enabled[{i}]={event_id} 重复")
                        seen.add(event_id)
                        if event_id not in flags:
                            errors.append(f"{label}: events.enabled[{i}]={event_id} 不存在于 data/events")
                        elif not flags[event_id]:
                            errors.append(f"{label}: events.enabled[{i}]={event_id} 不是 enabled:true")
            if "per_round" in events_cfg:
                per_round = events_cfg["per_round"]
                if not _is_int(per_round) or per_round not in (0, 1):
                    errors.append(f"{label}: events.per_round 只能是 0 或 1")

    if "clear" in d:
        clear = d["clear"]
        if not isinstance(clear, dict):
            errors.append(f"{label}: clear 必须是对象")
        else:
            if clear.get("type") != "win_all_rounds":
                errors.append(f"{label}: clear.type 只能是 win_all_rounds")
            for key in clear:
                if key != "type":
                    errors.append(f"{label}: clear.{key} 不支持")

    if "rewards" in d:
        rewards = d["rewards"]
        if not isinstance(rewards, dict):
            errors.append(f"{label}: rewards 必须是对象")
        else:
            for key, value in rewards.items():
                if key == "gold_on_clear":
                    if not _is_int(value) or value < 0:
                        errors.append(f"{label}: rewards.gold_on_clear 必须是非负整数")
                elif key == "gold_per_win":
                    errors.append(f"{label}: rewards.gold_per_win 不允许（仍在 economy.json）")
                else:
                    errors.append(f"{label}: rewards.{key} 不是允许的字段")

    rounds = d.get("rounds")
    if not isinstance(rounds, list):
        errors.append(f"{label}: 缺少 rounds 或不是数组")
    elif not 1 <= len(rounds) <= 12:
        errors.append(f"{label}: rounds 必须有 1~12 条（当前 {len(rounds)}）")
    else:
        for i, raw_round in enumerate(rounds):
            rp = f"rounds[{i}]"
            if not isinstance(raw_round, dict):
                errors.append(f"{label}: {rp} 必须是对象")
                continue
            if not _is_int(raw_round.get("round")) or raw_round.get("round") != i + 1:
                errors.append(f"{label}: {rp}.round 必须是 {i + 1}（连续 1..N）")
            enemy = raw_round.get("enemy")
            if not isinstance(enemy, list) or not enemy:
                errors.append(f"{label}: {rp}.enemy 至少 1 条")
            else:
                seen_slots = set()
                for j, entry in enumerate(enemy):
                    ep = f"{rp}.enemy[{j}]"
                    if not isinstance(entry, dict):
                        errors.append(f"{label}: {ep} 必须是对象")
                        continue
                    slot = entry.get("slot")
                    if not _is_int(slot):
                        errors.append(f"{label}: {ep}.slot 必须是整数")
                    elif not 0 <= slot <= 4:
                        errors.append(f"{label}: {ep}.slot={slot} 必须在 0..4")
                    elif slot in seen_slots:
                        errors.append(f"{label}: {ep}.slot={slot} 同回合重复")
                    else:
                        seen_slots.add(slot)
                    unit_id = entry.get("unit_id")
                    if not isinstance(unit_id, str) or not unit_id:
                        errors.append(f"{label}: {ep}.unit_id 必须是非空字符串")
                    elif unit_id not in units:
                        errors.append(f"{label}: {ep}.unit_id={unit_id} 不存在")
                    star = entry.get("star")
                    if not _is_int(star):
                        errors.append(f"{label}: {ep}.star 必须是整数")
                    elif not 1 <= star <= 3:
                        errors.append(f"{label}: {ep}.star={star} 必须在 1..3")
            weights = raw_round.get("shop_weights")
            if not isinstance(weights, list):
                errors.append(f"{label}: {rp}.shop_weights 必须是数组")
            elif len(weights) != 3:
                errors.append(f"{label}: {rp}.shop_weights 必须是长度 3 的数组（当前 {len(weights)}）")
            elif not all(_is_int(w) and w >= 0 for w in weights):
                errors.append(f"{label}: {rp}.shop_weights 必须是非负整数数组")
            elif sum(weights) <= 0:
                errors.append(f"{label}: {rp}.shop_weights 合计必须 > 0")
    return errors


def _find_godot() -> str | None:
    candidate = os.environ.get("GODOT_BIN", "")
    if candidate:
        if os.path.sep in candidate or Path(candidate).exists():
            if Path(candidate).exists():
                return candidate
        found = shutil.which(candidate)
        if found:
            return found
    return shutil.which("godot")


def _schema_lines(stdout: str, stderr: str) -> list[str]:
    lines: list[str] = []
    for block in (stdout, stderr):
        for raw in block.splitlines():
            line = raw.strip()
            if line.startswith("[stage_schema]"):
                payload = line[len("[stage_schema]"):].strip()
                if payload and payload != "ok":
                    lines.append(payload)
    return lines


def _run_godot_validate(root: Path) -> tuple[bool | None, list[str]]:
    """返回 (是否通过, 错误行)。None = 本机没有 Godot / 不是项目根，跳过外部校验。"""
    if not (root / "project.godot").is_file():
        return None, []
    godot = _find_godot()
    if not godot:
        return None, []
    try:
        proc = subprocess.run(
            [
                godot,
                "--headless",
                "--path",
                str(root),
                "-s",
                "scripts/validate_stage_data.gd",
            ],
            cwd=str(root),
            capture_output=True,
            text=True,
            timeout=180,
        )
    except Exception as exc:  # pragma: no cover - 环境问题
        return False, [f"调用 Godot 校验器失败：{exc}"]
    lines = _schema_lines(proc.stdout, proc.stderr)
    if proc.returncode == 0:
        return True, []
    if not lines:
        tail = (proc.stdout + "\n" + proc.stderr).strip().splitlines()[-5:]
        lines = tail or [f"Godot 校验器退出码 {proc.returncode}"]
    return False, lines


def _write_stage_checked(
    root: Path, stage_id: str, stage: dict, original_text: str | None
) -> tuple[bool, list[str]]:
    """写盘 + 校验；不通过则恢复原文件内容（None 表示删除新文件）。"""
    path = _stage_path(root, stage_id)
    label = f"{stage_id}.json"
    errors = _minimal_validate_stage(stage, root, label)
    if errors:
        return False, errors
    _write_json(path, stage)
    ok, errors = _run_godot_validate(root)
    if ok is False:
        if original_text is None:
            if path.exists():
                path.unlink()
        else:
            path.write_text(original_text, encoding="utf-8")
        return False, errors
    return True, []


def cmd_validate(args: argparse.Namespace) -> int:
    root: Path = args.root
    if args.stage:
        if not _stage_path(root, args.stage).is_file():
            print(f"{args.stage}.json: 不存在", file=sys.stderr)
            return 1
    godot = _find_godot()
    if not godot:
        print("找不到 Godot：请设置 GODOT_BIN（例如 GODOT_BIN=/path/to/Godot）", file=sys.stderr)
        return 2
    proc = subprocess.run(
        [
            godot,
            "--headless",
            "--path",
            str(root),
            "-s",
            "scripts/validate_stage_data.gd",
        ],
        cwd=str(root),
        capture_output=True,
        text=True,
        timeout=180,
    )
    lines = _schema_lines(proc.stdout, proc.stderr)
    if proc.returncode != 0:
        if lines:
            for line in lines:
                print(line, file=sys.stderr)
        else:
            tail = (proc.stdout + "\n" + proc.stderr).strip()
            if tail:
                print(tail, file=sys.stderr)
        return 1
    print("stage 数据校验通过")
    return 0


def cmd_clone(args: argparse.Namespace) -> int:
    root: Path = args.root
    src_id = args.src
    dst_id = args.dst
    src_path = _stage_path(root, src_id)
    dst_path = _stage_path(root, dst_id)
    index_path = _runs_dir(root) / "index.json"
    if not src_path.is_file():
        print(f"{src_id}.json: 源关卡不存在", file=sys.stderr)
        return 1
    if dst_path.exists():
        print(f"{dst_id}.json: 目标关卡已存在", file=sys.stderr)
        return 1
    try:
        stage = copy.deepcopy(_read_json(src_path))
        index = _read_json(index_path) if index_path.is_file() else {"stages": []}
    except Exception as exc:
        print(f"读取失败：{exc}", file=sys.stderr)
        return 1
    stages = index.get("stages")
    if not isinstance(stages, list):
        print("runs/index.json: stages 必须是数组", file=sys.stderr)
        return 1
    if dst_id in stages:
        print(f"runs/index.json: {dst_id} 已在索引里", file=sys.stderr)
        return 1
    max_order = 0
    for listed_id in stages:
        listed_path = _stage_path(root, str(listed_id))
        if not listed_path.is_file():
            continue
        try:
            listed = _read_json(listed_path)
        except Exception:
            continue
        order = listed.get("order")
        if _is_int(order):
            max_order = max(max_order, order)
    stage["id"] = dst_id
    if args.name:
        stage["name"] = args.name
    stage["order"] = max_order + 1
    label = f"{dst_id}.json"
    minimal_errors = _minimal_validate_stage(stage, root, label)
    if minimal_errors:
        for line in minimal_errors:
            print(line, file=sys.stderr)
        return 1
    original_index_text = index_path.read_text(encoding="utf-8") if index_path.is_file() else None
    new_index = copy.deepcopy(index)
    new_index["stages"] = list(stages) + [dst_id]
    _write_json(dst_path, stage)
    _write_json(index_path, new_index)
    ok, errors = _run_godot_validate(root)
    if ok is False:
        if dst_path.exists():
            dst_path.unlink()
        if original_index_text is None:
            if index_path.exists():
                index_path.unlink()
        else:
            index_path.write_text(original_index_text, encoding="utf-8")
        for line in errors:
            print(line, file=sys.stderr)
        return 1
    print(f"已克隆 {src_id} → {dst_id}（order={stage['order']}）")
    return 0


def _parse_path_tokens(path: str) -> list[tuple[str, list[int]]]:
    tokens: list[tuple[str, list[int]]] = []
    if not path:
        raise ValueError("--path 不能为空")
    for segment in path.split("."):
        if not segment:
            raise ValueError(f"路径非法：{path}")
        match = re.fullmatch(r"([^\[\]]+)((?:\[\d+\])*)", segment)
        if not match:
            raise ValueError(f"路径非法：{path}")
        key = match.group(1)
        indices = [int(x) for x in re.findall(r"\[(\d+)\]", match.group(2))]
        tokens.append((key, indices))
    return tokens


def _set_path_value(root_obj: object, path: str, value: object) -> None:
    tokens = _parse_path_tokens(path)
    current = root_obj
    for pos, (key, indices) in enumerate(tokens):
        if not isinstance(current, dict) or key not in current:
            raise ValueError(f"路径不存在：{path}")
        is_last = pos == len(tokens) - 1
        if is_last:
            if not indices:
                current[key] = value
                return
            target = current[key]
            for idx in indices[:-1]:
                if not isinstance(target, list) or idx >= len(target):
                    raise ValueError(f"路径不存在：{path}")
                target = target[idx]
            if not isinstance(target, list) or indices[-1] >= len(target):
                raise ValueError(f"路径不存在：{path}")
            target[indices[-1]] = value
            return
        nxt = current[key]
        for idx in indices:
            if not isinstance(nxt, list) or idx >= len(nxt):
                raise ValueError(f"路径不存在：{path}")
            nxt = nxt[idx]
        current = nxt


def _parse_value(raw: str) -> object:
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return raw


def cmd_set(args: argparse.Namespace) -> int:
    root: Path = args.root
    stage_id = args.stage
    path = _stage_path(root, stage_id)
    if not path.is_file():
        print(f"{stage_id}.json: 关卡不存在", file=sys.stderr)
        return 1
    original_text = path.read_text(encoding="utf-8")
    try:
        stage = _read_json(path)
    except Exception as exc:
        print(f"读取失败：{exc}", file=sys.stderr)
        return 1
    value = _parse_value(args.value)
    target: object = stage
    if args.round is not None:
        rounds = stage.get("rounds")
        if not isinstance(rounds, list):
            print("rounds 不是数组", file=sys.stderr)
            return 1
        found = None
        for raw_round in rounds:
            if isinstance(raw_round, dict) and _is_int(raw_round.get("round")):
                if raw_round["round"] == args.round:
                    found = raw_round
                    break
        if found is None:
            print(f"round={args.round} 不存在", file=sys.stderr)
            return 1
        target = found
    try:
        _set_path_value(target, args.path, value)
    except ValueError as exc:
        print(str(exc), file=sys.stderr)
        return 1
    ok, errors = _write_stage_checked(root, stage_id, stage, original_text)
    if not ok:
        for line in errors:
            print(line, file=sys.stderr)
        return 1
    suffix = f"round={args.round} " if args.round is not None else ""
    print(f"{stage_id}: {suffix}{args.path} = {json.dumps(value, ensure_ascii=False)}")
    return 0


def _round_stats(root: Path, stage: dict) -> list[dict]:
    units = _load_units(root)
    out: list[dict] = []
    rounds = stage.get("rounds")
    if not isinstance(rounds, list):
        return out
    for raw_round in rounds:
        d = raw_round if isinstance(raw_round, dict) else {}
        enemy = d.get("enemy") if isinstance(d.get("enemy"), list) else []
        star_sum = 0
        atk_sum = 0
        hp_sum = 0
        for entry in enemy:
            if not isinstance(entry, dict):
                continue
            star = entry.get("star", 1)
            if _is_int(star):
                star_sum += star
            unit = units.get(str(entry.get("unit_id", "")))
            if unit:
                atk = unit.get("atk", 0)
                hp = unit.get("hp", 0)
                if _is_int(atk):
                    atk_sum += atk
                if _is_int(hp):
                    hp_sum += hp
        weights = d.get("shop_weights") if isinstance(d.get("shop_weights"), list) else []
        out.append(
            {
                "round": d.get("round", len(out) + 1),
                "enemy": len(enemy),
                "star_sum": star_sum,
                "atk1": atk_sum,
                "hp1": hp_sum,
                "weights": weights,
            }
        )
    return out


def _weights_text(weights: list) -> str:
    return "/".join(str(w) for w in weights)


def cmd_stats(args: argparse.Namespace) -> int:
    root: Path = args.root
    try:
        stage = _read_json(_stage_path(root, args.stage))
    except Exception as exc:
        print(f"{args.stage}.json: 读取失败：{exc}", file=sys.stderr)
        return 1
    stats = _round_stats(root, stage)
    compare_stats = None
    if args.compare:
        try:
            other = _read_json(_stage_path(root, args.compare))
        except Exception as exc:
            print(f"{args.compare}.json: 读取失败：{exc}", file=sys.stderr)
            return 1
        compare_stats = _round_stats(root, other)
    for i, row in enumerate(stats):
        line = (
            f"R{row['round']} enemy={row['enemy']} star_sum={row['star_sum']} "
            f"atk1={row['atk1']} hp1={row['hp1']} weights={_weights_text(row['weights'])}"
        )
        if compare_stats is not None:
            other_row = compare_stats[i] if i < len(compare_stats) else None
            if other_row is not None:
                line += (
                    f" | vs R{other_row['round']} enemy={other_row['enemy']}"
                    f"({row['enemy'] - other_row['enemy']:+d})"
                    f" star_sum={other_row['star_sum']}({row['star_sum'] - other_row['star_sum']:+d})"
                    f" atk1={other_row['atk1']}({row['atk1'] - other_row['atk1']:+d})"
                    f" hp1={other_row['hp1']}({row['hp1'] - other_row['hp1']:+d})"
                    f" weights={_weights_text(other_row['weights'])}"
                )
        print(line)
    return 0


def _fmt(value: object) -> str:
    return json.dumps(value, ensure_ascii=False)


def _diff_values(old: object, new: object, path: str, lines: list[str]) -> None:
    if isinstance(old, dict) and isinstance(new, dict):
        keys = list(old.keys())
        for key in new.keys():
            if key not in old:
                keys.append(key)
        for key in keys:
            child = f"{path}.{key}" if path else str(key)
            if key not in old:
                lines.append(f"{child}: (无) → {_fmt(new[key])}")
            elif key not in new:
                lines.append(f"{child}: {_fmt(old[key])} → (无)")
            else:
                _diff_values(old[key], new[key], child, lines)
        return
    if isinstance(old, list) and isinstance(new, list):
        for i in range(max(len(old), len(new))):
            child = f"{path}[{i}]"
            if i >= len(old):
                lines.append(f"{child}: (无) → {_fmt(new[i])}")
            elif i >= len(new):
                lines.append(f"{child}: {_fmt(old[i])} → (无)")
            else:
                _diff_values(old[i], new[i], child, lines)
        return
    if type(old) is type(new) and old == new:
        return
    lines.append(f"{path}: {_fmt(old)} → {_fmt(new)}")


def cmd_diff(args: argparse.Namespace) -> int:
    root: Path = args.root
    try:
        left = _read_json(_stage_path(root, args.left))
        right = _read_json(_stage_path(root, args.right))
    except Exception as exc:
        print(f"读取失败：{exc}", file=sys.stderr)
        return 1
    lines: list[str] = []
    _diff_values(left, right, "", lines)
    if not lines:
        print("无差异")
        return 0
    for line in lines:
        print(line)
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="关卡数据工具（stage_tool）")
    parser.add_argument(
        "--root",
        type=Path,
        default=DEFAULT_ROOT,
        help="仓库根目录（默认脚本上级目录）",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_validate = sub.add_parser("validate", help="调用 GDScript 校验器验证全部关卡数据")
    p_validate.add_argument("stage", nargs="?", help="可选：指定关卡 id（仍做全量校验）")
    p_validate.set_defaults(func=cmd_validate)

    p_clone = sub.add_parser("clone", help="复制关卡并写进 runs/index.json")
    p_clone.add_argument("src")
    p_clone.add_argument("dst")
    p_clone.add_argument("--name", default="", help="新关卡显示名")
    p_clone.set_defaults(func=cmd_clone)

    p_set = sub.add_parser("set", help="按路径改一个字段（写盘前校验，失败回滚）")
    p_set.add_argument("stage")
    p_set.add_argument("--round", type=int, default=None, help="1 起始回合号（对应 round 字段）")
    p_set.add_argument("--path", required=True, help="相对 stage 根或该回合对象的路径")
    p_set.add_argument("--value", required=True, help="按 JSON 解析的值")
    p_set.set_defaults(func=cmd_set)

    p_stats = sub.add_parser("stats", help="每回合敌人数 / 星级和 / 1★攻血合计 / 权重档")
    p_stats.add_argument("stage")
    p_stats.add_argument("--compare", default="", help="对比另一关")
    p_stats.set_defaults(func=cmd_stats)

    p_diff = sub.add_parser("diff", help="两关结构化 diff")
    p_diff.add_argument("left")
    p_diff.add_argument("right")
    p_diff.set_defaults(func=cmd_diff)
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    args.root = Path(args.root).resolve()
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
