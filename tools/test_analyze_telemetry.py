"""Unit tests for tools/analyze_telemetry.py. Run: python3 -m unittest tools/test_analyze_telemetry.py"""
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import analyze_telemetry as at  # noqa: E402


def s(t, id_, k, st="", hp=100, los=0):
    return {"ev": "s", "t": t, "id": id_, "k": k, "st": st, "hp": hp, "los": los,
            "x": 0, "y": 1, "z": 0, "vx": 0, "vz": 0, "td": -1}


def lines(*records):
    return [json.dumps(r) for r in records]


class ParseRunTest(unittest.TestCase):
    def test_parses_meta_samples_events_and_outcome(self):
        run = at.parse_run(lines(
            {"ev": "meta", "label": "x", "scene": "res://main.tscn", "profile": "average"},
            s(0.0, "P", "player"), s(0.1, "P", "player"),
            {"ev": "end", "outcome": "won", "t": 3.5}))
        self.assertEqual(run["outcome"], "won")
        self.assertEqual(len(run["samples"]["P"]), 2)
        self.assertEqual(run["duration"], 3.5)
        self.assertEqual(at.group_key(run), "main/average")

    def test_manual_runs_group_by_label(self):
        run = at.parse_run(lines({"ev": "meta", "label": "level_01", "mode": "manual"}))
        self.assertEqual(at.group_key(run), "level_01/manual")


class EngagementTest(unittest.TestCase):
    def test_contiguous_combat_samples_form_engagements(self):
        samples = [s(t / 10, "M", "melee", st) for t, st in enumerate(
            ["idle"] * 3 + ["chase"] * 15 + ["idle"] * 2 + ["chase"] * 5)]
        engs = at.engagements(samples)
        # second burst is 0.5s — below MIN_ENGAGEMENT, dropped as noise
        self.assertEqual(len(engs), 1)
        self.assertAlmostEqual(engs[0][0], 0.3)
        self.assertAlmostEqual(engs[0][1], 1.8)

    def test_open_engagement_closes_at_last_sample(self):
        samples = [s(t / 10, "M", "melee", "strafe") for t in range(20)]
        engs = at.engagements(samples)
        self.assertAlmostEqual(engs[0][1], 2.0)


class EnemyStatsTest(unittest.TestCase):
    def _run(self):
        recs = [{"ev": "meta", "label": "l", "profile": "average"}]
        for i in range(30):
            recs.append(s(i / 10, "M", "melee", "chase" if i >= 10 else "idle"))
            st = "flee" if 10 <= i < 15 else ("reposition" if i >= 5 else "idle")
            recs.append(s(i / 10, "R", "ranged", st, los=1 if st == "reposition" else 0))
            recs.append(s(i / 10, "P", "player", hp=100 - i))
        recs += [
            {"ev": "attack", "id": "M", "kind": "melee", "t": 1.5},
            {"ev": "attack", "id": "R", "kind": "ranged", "t": 2.0},
            {"ev": "damage", "id": "P", "k": "player", "amt": 10, "src": "M", "sk": "melee", "t": 1.5},
            {"ev": "death", "id": "R", "k": "ranged", "t": 2.9},
            {"ev": "end", "outcome": "won", "t": 3.0},
        ]
        return at.parse_run(lines(*recs))

    def test_melee_time_to_first_hit(self):
        stats = {x["id"]: x for x in at.enemy_stats(self._run())}
        eng = stats["M"]["engagements"][0]
        self.assertAlmostEqual(eng["first_attack"], 0.5)
        self.assertEqual(eng["attacks"], 1)

    def test_ranged_shares(self):
        agg = at.aggregate([self._run()])
        # ranged combat samples: 25 (i=5..29), flee 5 of them, LOS 20
        self.assertAlmostEqual(agg["ranged_flee_share"], 5 / 25)
        self.assertAlmostEqual(agg["ranged_los_share"], 20 / 25)
        self.assertEqual(agg["win_rate"], 1.0)
        self.assertAlmostEqual(agg["median_hp_at_win"], 71 / 100)
        self.assertEqual(agg["player_dmg_from_melee_per_run"], 10)
        self.assertEqual(agg["kill_rate"], 0.5)
        self.assertEqual(agg["melee_engagements_with_hit"], 1.0)


class SpellTest(unittest.TestCase):
    def test_wins_split_by_first_cast(self):
        def run(spell, outcome):
            return at.parse_run(lines(
                {"ev": "meta", "label": "l", "profile": "average"},
                {"ev": "cast", "spell": spell, "t": 0.5},
                {"ev": "cast", "spell": "Firebolt", "t": 9.0},
                {"ev": "end", "outcome": outcome, "t": 10.0}))
        agg = at.aggregate([run("Ice Cone", "lost"), run("Ice Cone", "won"), run("Lightning", "won")])
        self.assertEqual(agg["wins_by_spell"], {"Ice Cone": "1/2", "Lightning": "1/1"})


class LevelTimesTest(unittest.TestCase):
    def test_median_time_and_count_for_each_level_reached(self):
        def run(*levels):
            return at.parse_run(lines(
                {"ev": "meta", "label": "l", "profile": "average"},
                *({"ev": "level", "spell": "Firebolt", "level": n, "t": t} for n, t in levels),
                {"ev": "end", "outcome": "won", "t": 90.0}))
        agg = at.aggregate([run((2, 10.0), (3, 30.0)), run((2, 20.0))])
        self.assertEqual(agg["level_up_times"], {
            "Firebolt 2": "15s (2/2 runs)", "Firebolt 3": "30s (1/2 runs)"})


class TargetsTest(unittest.TestCase):
    def test_win_band_checked_per_profile(self):
        agg = {"win_rate": 0.9, "median_hp_at_win": 0.4,
               "melee_engagements_with_hit": 0.8, "melee_median_time_to_first_hit": 3.0,
               "ranged_flee_share": 0.1, "ranged_los_share": 0.7}
        avg = {m: ok for m, _, _, _, ok in at.check_targets("average", agg)}
        self.assertFalse(avg["win_rate"], "0.9 is above the average band (too easy)")
        self.assertTrue(avg["median_hp_at_win"])
        skilled = {m: ok for m, _, _, _, ok in at.check_targets("skilled", agg)}
        self.assertFalse(skilled["win_rate"])
        self.assertTrue(skilled["ranged_flee_share"])

    def test_missing_metric_is_unknown(self):
        agg = {"win_rate": None, "median_hp_at_win": None,
               "melee_engagements_with_hit": None, "melee_median_time_to_first_hit": None,
               "ranged_flee_share": None, "ranged_los_share": None}
        self.assertTrue(all(ok is None for *_, ok in at.check_targets("novice", agg)))


if __name__ == "__main__":
    unittest.main()
