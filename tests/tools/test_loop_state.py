import json
import shutil
import tempfile
import unittest
from pathlib import Path
import importlib.util

ROOT = Path(__file__).resolve().parents[2]
STATE_SRC = ROOT / "docs" / "design" / "autonomous-loop.state.json"

spec = importlib.util.spec_from_file_location("loop_state", ROOT / "scripts" / "loop_state.py")
assert spec is not None and spec.loader is not None
loop_state = importlib.util.module_from_spec(spec)
spec.loader.exec_module(loop_state)


class LoopStateTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.state_path = Path(self.tmp.name) / "state.json"
        shutil.copyfile(STATE_SRC, self.state_path)
        # 用最小夹具避免受真实队列状态影响
        state = {
            "schema_version": 1,
            "max_consecutive_failures": 2,
            "consecutive_failures": 0,
            "items": [
                {"id": "a", "order": 1, "title": "A", "status": "done", "attempts": 1},
                {"id": "b", "order": 2, "title": "B", "status": "queued"},
                {"id": "c", "order": 3, "title": "C", "status": "queued"},
            ],
            "history": [],
        }
        self.state_path.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")

    def tearDown(self):
        self.tmp.cleanup()

    def call(self, *argv):
        return loop_state.main(["--file", str(self.state_path), *argv])

    def load(self):
        return json.loads(self.state_path.read_text(encoding="utf-8"))

    def test_next_skips_done(self):
        self.assertEqual(self.call("next"), 0)
        self.assertEqual(self.load()["items"][1]["id"], "b")

    def test_start_done_resets_failures(self):
        self.assertEqual(self.call("start", "b"), 0)
        st = self.load()
        self.assertEqual(st["items"][1]["status"], "in_progress")
        self.assertEqual(st["items"][1]["attempts"], 1)
        self.assertEqual(st["items"][1]["branch"], "auto/b")
        self.assertEqual(self.call("done", "b", "--commit", "abc123", "--tests", "12"), 0)
        st = self.load()
        self.assertEqual(st["items"][1]["status"], "done")
        self.assertEqual(st["items"][1]["commit"], "abc123")
        self.assertEqual(st["items"][1]["tests"], 12)
        self.assertEqual(st["consecutive_failures"], 0)

    def test_fail_requeues_wip_and_circuit_breaker_at_two(self):
        self.assertEqual(self.call("start", "b"), 0)
        self.assertEqual(self.call("fail", "b", "--error", "boom"), 0)
        st = self.load()
        self.assertEqual(st["items"][1]["status"], "wip")
        self.assertEqual(st["consecutive_failures"], 1)
        self.assertEqual(self.call("next"), 0)  # wip 优先于 queued
        self.assertEqual(self.call("fail", "b", "--error", "boom2"), 3)
        st = self.load()
        self.assertEqual(st["consecutive_failures"], 2)
        self.assertEqual(st["last_cycle"]["status"], "failed")

    def test_block_removes_from_queue_rotation(self):
        self.assertEqual(self.call("block", "b", "--note", "待拍板"), 0)
        self.assertEqual(self.call("next"), 0)
        self.assertEqual(self.load()["items"][2]["status"], "queued")

    def test_validate_rejects_duplicate_ids(self):
        st = self.load()
        st["items"][2]["id"] = "b"
        self.state_path.write_text(json.dumps(st, ensure_ascii=False), encoding="utf-8")
        self.assertNotEqual(self.call("validate"), 0)

    def test_add_appends_queued_item_and_validates(self):
        self.assertEqual(
            self.call("add", "--id", "d", "--title", "D task", "--acceptance", "D ok"),
            0,
        )
        st = self.load()
        added = st["items"][-1]
        self.assertEqual(
            added,
            {
                "id": "d",
                "order": 4,
                "title": "D task",
                "acceptance": "D ok",
                "status": "queued",
                "attempts": 0,
            },
        )
        self.assertEqual(self.call("validate"), 0)
        self.assertEqual(self.load()["items"][-1]["order"], 4)

    def test_add_item_is_pickable_by_next(self):
        st = self.load()
        for it in st["items"]:
            it["status"] = "done"
        self.state_path.write_text(json.dumps(st, ensure_ascii=False), encoding="utf-8")
        self.assertEqual(
            self.call("add", "--id", "d", "--title", "D", "--acceptance", "a", "--order", "0"),
            0,
        )
        self.assertEqual(self.call("next"), 0)
        self.assertEqual(self.load()["items"][-1]["id"], "d")
        self.assertEqual(self.call("start", "d"), 0)
        self.assertEqual(self.load()["items"][-1]["status"], "in_progress")
        self.assertEqual(self.load()["items"][-1]["attempts"], 1)

    def test_add_rejects_duplicate_id_and_leaves_file_unchanged(self):
        before = self.state_path.read_bytes()
        self.assertNotEqual(
            self.call("add", "--id", "b", "--title", "dup", "--acceptance", "a"), 0
        )
        self.assertEqual(self.state_path.read_bytes(), before)

    def test_add_rejects_order_conflict(self):
        before = self.state_path.read_bytes()
        self.assertNotEqual(
            self.call("add", "--id", "d", "--title", "D", "--acceptance", "a", "--order", "2"),
            0,
        )
        self.assertEqual(self.state_path.read_bytes(), before)

    def test_add_default_order_is_max_plus_one(self):
        st = self.load()
        st["items"][1]["order"] = 9
        self.state_path.write_text(json.dumps(st, ensure_ascii=False), encoding="utf-8")
        self.assertEqual(self.call("add", "--id", "d", "--title", "D", "--acceptance", "a"), 0)
        self.assertEqual(self.load()["items"][-1]["order"], 10)

    def test_add_rejects_empty_fields(self):
        before = self.state_path.read_bytes()
        for argv in (
            ("add", "--id", " ", "--title", "D", "--acceptance", "a"),
            ("add", "--id", "d", "--title", " ", "--acceptance", "a"),
            ("add", "--id", "d", "--title", "D", "--acceptance", ""),
        ):
            self.assertNotEqual(self.call(*argv), 0)
            self.assertEqual(self.state_path.read_bytes(), before)

    def test_no_item(self):
        st = self.load()
        for it in st["items"]:
            it["status"] = "done"
        self.state_path.write_text(json.dumps(st, ensure_ascii=False), encoding="utf-8")
        self.assertEqual(self.call("next"), 4)


if __name__ == "__main__":
    unittest.main()
