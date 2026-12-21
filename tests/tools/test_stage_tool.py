import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
TOOL = REPO_ROOT / "scripts" / "stage_tool.py"


class StageToolTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        for sub in ("units", "roster", "events"):
            shutil.copytree(REPO_ROOT / "data" / sub, self.root / "data" / sub)
        shutil.copytree(
            REPO_ROOT / "data" / "stages" / "runs",
            self.root / "data" / "stages" / "runs",
        )

    def tearDown(self) -> None:
        self._tmp.cleanup()

    def _run(self, *args: str) -> subprocess.CompletedProcess:
        env = dict(os.environ)
        env.pop("GODOT_BIN", None)
        return subprocess.run(
            [sys.executable, str(TOOL), "--root", str(self.root), *args],
            capture_output=True,
            text=True,
            env=env,
            timeout=120,
        )

    def _stage_path(self, stage_id: str) -> Path:
        return self.root / "data" / "stages" / "runs" / f"{stage_id}.json"

    def _read_stage(self, stage_id: str) -> dict:
        return json.loads(self._stage_path(stage_id).read_text(encoding="utf-8"))

    def _clone_test_stage(self) -> None:
        proc = self._run("clone", "stage_1", "stage_1_test", "--name", "测试关")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)

    def test_clone_sets_id_order_and_updates_index(self) -> None:
        original_index = json.loads(
            (self.root / "data" / "stages" / "runs" / "index.json").read_text(
                encoding="utf-8"
            )
        )
        max_order = max(
            self._read_stage(stage_id)["order"] for stage_id in original_index["stages"]
        )
        self._clone_test_stage()
        cloned = self._read_stage("stage_1_test")
        self.assertEqual(cloned["id"], "stage_1_test")
        self.assertEqual(cloned["name"], "测试关")
        self.assertEqual(cloned["order"], max_order + 1)
        self.assertEqual(len(cloned["rounds"]), 6)
        index = json.loads(
            (self.root / "data" / "stages" / "runs" / "index.json").read_text(
                encoding="utf-8"
            )
        )
        self.assertEqual(index["stages"], [*original_index["stages"], "stage_1_test"])

    def test_set_round_path_round_trip(self) -> None:
        self._clone_test_stage()
        proc = self._run(
            "set",
            "stage_1_test",
            "--round",
            "1",
            "--path",
            "enemy[0].star",
            "--value",
            "2",
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        stage = self._read_stage("stage_1_test")
        self.assertEqual(stage["rounds"][0]["enemy"][0]["star"], 2)
        self.assertEqual(
            stage["rounds"][2], self._read_stage("stage_1")["rounds"][2]
        )
        proc = self._run(
            "set",
            "stage_1_test",
            "--round",
            "1",
            "--path",
            "enemy[0].star",
            "--value",
            "1",
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertEqual(
            self._read_stage("stage_1_test")["rounds"],
            self._read_stage("stage_1")["rounds"],
        )
        proc = self._run(
            "set",
            "stage_1_test",
            "--path",
            "economy.overrides.starting_hearts",
            "--value",
            "4",
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertEqual(
            self._read_stage("stage_1_test")["economy"]["overrides"]["starting_hearts"],
            4,
        )

    def test_set_invalid_star_does_not_write(self) -> None:
        self._clone_test_stage()
        path = self._stage_path("stage_1_test")
        before = path.read_bytes()
        proc = self._run(
            "set",
            "stage_1_test",
            "--round",
            "4",
            "--path",
            "enemy[0].star",
            "--value",
            "9",
        )
        self.assertNotEqual(proc.returncode, 0)
        self.assertEqual(path.read_bytes(), before)

    def test_stats_outputs_one_line_per_round(self) -> None:
        proc = self._run("stats", "stage_1")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        lines = [line for line in proc.stdout.splitlines() if line.strip()]
        self.assertEqual(len(lines), 6)
        self.assertTrue(lines[0].startswith("R1 "))
        self.assertIn("weights=88/10/2", lines[0])
        self.assertTrue(lines[5].startswith("R6 "))
        self.assertIn("weights=54/31/15", lines[5])

    def test_stats_compare_and_diff_list_changes(self) -> None:
        self._clone_test_stage()
        ## stage_1 重基线后 R4 首位（鲸鱼浮浮）是 2★ → 改成 1★ 才有 diff
        proc = self._run(
            "set",
            "stage_1_test",
            "--round",
            "4",
            "--path",
            "enemy[0].star",
            "--value",
            "1",
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        proc = self._run("diff", "stage_1", "stage_1_test")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertIn("rounds[3].enemy[0].star: 2 → 1", proc.stdout)
        proc = self._run("stats", "stage_1", "--compare", "stage_1_test")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        lines = [line for line in proc.stdout.splitlines() if line.strip()]
        self.assertEqual(len(lines), 6)
        self.assertIn("star_sum=", lines[3])


if __name__ == "__main__":
    unittest.main()
