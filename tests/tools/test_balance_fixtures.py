import csv
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FIXTURE_DIR = REPO_ROOT / "tests" / "fixtures" / "balance"

## data/balance/README.md 的 R2~R6 验收带（无带队人）。
BANDS = {
    2: (0.45, 0.70),
    3: (0.40, 0.62),
    4: (0.38, 0.62),
    5: (0.35, 0.60),
    6: (0.40, 0.62),
}


def _summary(name: str) -> list[dict]:
    path = FIXTURE_DIR / name
    with path.open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


class BalanceFixtureTest(unittest.TestCase):
    def test_skip_per_run_fixture_has_six_rounds_of_40_games(self) -> None:
        with (FIXTURE_DIR / "stage_1_seed1_40.csv").open(
            encoding="utf-8", newline=""
        ) as handle:
            rows = list(csv.DictReader(handle))
        self.assertEqual(
            list(rows[0].keys()), ["seed", "round", "win", "my_power", "enemy_power"]
        )
        self.assertEqual(len(rows), 40 * 6)
        seeds = {int(row["seed"]) for row in rows}
        self.assertEqual(seeds, set(range(1, 41)))

    def test_summary_fixtures_have_six_rounds_of_40_games(self) -> None:
        for name in (
            "stage_1_seed1_40_summary.csv",
            "stage_1_seed1_40_accept_summary.csv",
            "stage_1_seed1_40_random_summary.csv",
        ):
            rows = _summary(name)
            self.assertEqual(
                list(rows[0].keys()), ["round", "games", "win_rate", "avg_power_ratio"]
            )
            self.assertEqual([int(row["round"]) for row in rows], [1, 2, 3, 4, 5, 6])
            self.assertTrue(
                all(int(row["games"]) == 40 for row in rows), f"{name} 每回合应 40 局"
            )

    def test_accept_and_random_fixtures_stay_in_bands(self) -> None:
        for name in (
            "stage_1_seed1_40_accept_summary.csv",
            "stage_1_seed1_40_random_summary.csv",
        ):
            for row in _summary(name):
                round_index = int(row["round"])
                if round_index not in BANDS:
                    continue
                low, high = BANDS[round_index]
                win_rate = float(row["win_rate"])
                self.assertGreaterEqual(
                    win_rate, low, f"{name} R{round_index} 低于验收带 {low}"
                )
                self.assertLessEqual(
                    win_rate, high, f"{name} R{round_index} 高于验收带 {high}"
                )

    def test_accept_and_random_fixtures_differ_from_skip(self) -> None:
        skip = [row["win_rate"] for row in _summary("stage_1_seed1_40_summary.csv")]
        for name in (
            "stage_1_seed1_40_accept_summary.csv",
            "stage_1_seed1_40_random_summary.csv",
        ):
            other = [row["win_rate"] for row in _summary(name)]
            self.assertNotEqual(skip, other, f"{name} 应与 skip 基线有差异")


if __name__ == "__main__":
    unittest.main()
