#!/usr/bin/env python3
"""Aggregate combat telemetry runs into difficulty metrics (ADR-0030).

Reads the JSON-Lines files written by the CombatTelemetry autoload
(boomer-shooter-game/logs/telemetry/*.jsonl), groups runs by scene + bot profile,
and prints win rates, player damage, and enemy behaviour metrics, checked against
the targets in docs/plans/enemy-combat-ai-and-telemetry.md.

Usage:
    python3 tools/analyze_telemetry.py [FILES_OR_DIRS ...] [--json]
With no paths it reads boomer-shooter-game/logs/telemetry/.

Standard library only.
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

NON_COMBAT_STATES = {"idle", "patrol", "socialize", ""}
SAMPLE_DT = 0.1
# Engagements shorter than this (seconds) are noise — e.g. an enemy that glimpsed the
# player and immediately lost them.
MIN_ENGAGEMENT = 1.0

# Difficulty targets (plan: "Difficulty targets"). (metric, low, high); None = open.
WIN_TARGETS = {
    "novice": (0.25, None),
    "average": (0.60, 0.85),
    "skilled": (0.95, None),
}
ENEMY_TARGETS = [
    ("melee_engagements_with_hit", 0.70, None),
    ("melee_median_time_to_first_hit", None, 6.0),
    ("ranged_flee_share", None, 0.25),
    ("ranged_los_share", 0.50, None),
]
AVERAGE_HP_AT_WIN = (0.25, 0.60)


# ── loading ──────────────────────────────────────────────────────────────────

def parse_run(lines):
    """Parse an iterable of JSON lines into a run dict."""
    run = {"meta": {}, "samples": {}, "events": [], "outcome": "unknown", "duration": 0.0}
    for line in lines:
        line = line.strip()
        if not line:
            continue
        rec = json.loads(line)
        ev = rec.get("ev")
        if ev == "meta":
            run["meta"] = rec
        elif ev == "s":
            run["samples"].setdefault(rec["id"], []).append(rec)
            run["duration"] = max(run["duration"], rec["t"])
        else:
            run["events"].append(rec)
            run["duration"] = max(run["duration"], rec.get("t", 0.0))
            if ev == "end":
                run["outcome"] = rec["outcome"]
    return run


def group_key(run):
    meta = run["meta"]
    scene = meta.get("scene") or meta.get("label", "?")
    profile = meta.get("profile", "manual")
    return f"{Path(scene).stem}/{profile}"


# ── per-run metrics ─────────────────────────────────────────────────────────

def actor_kind(samples):
    return samples[0]["k"] if samples else "other"


def player_summary(run):
    for sid, samples in run["samples"].items():
        if actor_kind(samples) == "player":
            hp_max = max(s["hp"] for s in samples)
            dmg = {}
            for e in run["events"]:
                if e["ev"] == "damage" and e["id"] == sid:
                    key = e.get("sk", "env")
                    dmg[key] = dmg.get(key, 0) + e["amt"]
            return {"hp_end": samples[-1]["hp"], "hp_max": hp_max, "damage_by": dmg}
    return {"hp_end": 0, "hp_max": 0, "damage_by": {}}


def engagements(samples):
    """Contiguous runs of combat-state samples -> list of (start, end)."""
    out = []
    start = None
    last_t = None
    for s in samples:
        combat = s["st"] not in NON_COMBAT_STATES
        if combat and start is None:
            start = s["t"]
        elif not combat and start is not None:
            out.append((start, s["t"]))
            start = None
        last_t = s["t"]
    if start is not None:
        out.append((start, last_t + SAMPLE_DT))
    return [(a, b) for a, b in out if b - a >= MIN_ENGAGEMENT]


def enemy_stats(run):
    """Per-enemy behaviour metrics for one run."""
    stats = []
    attacks = {}
    for e in run["events"]:
        if e["ev"] == "attack":
            attacks.setdefault(e["id"], []).append(e)
    deaths = {e["id"] for e in run["events"] if e["ev"] == "death"}
    for eid, samples in run["samples"].items():
        kind = actor_kind(samples)
        if kind not in ("melee", "ranged"):
            continue
        state_time = {}
        combat_samples = 0
        los_samples = 0
        for s in samples:
            state_time[s["st"]] = state_time.get(s["st"], 0.0) + SAMPLE_DT
            if s["st"] not in NON_COMBAT_STATES:
                combat_samples += 1
                los_samples += s["los"]
        engs = []
        my_attacks = attacks.get(eid, [])
        for a, b in engagements(samples):
            hits = [x["t"] for x in my_attacks if a <= x["t"] <= b + SAMPLE_DT]
            engs.append({"start": a, "end": b,
                         "first_attack": (min(hits) - a) if hits else None,
                         "attacks": len(hits)})
        stats.append({
            "id": eid, "kind": kind, "died": eid in deaths,
            "combat_time": combat_samples * SAMPLE_DT,
            "los_time": los_samples * SAMPLE_DT,
            "state_time": state_time,
            "attacks": len(my_attacks),
            "engagements": engs,
        })
    return stats


def first_spell(run):
    """Spell of the first cast in the run (or 'none')."""
    for e in run["events"]:
        if e["ev"] == "cast":
            return e.get("spell") or "none"
    return "none"


def level_up_times(runs):
    """Median time each spell level was reached, and in how many runs (ADR-0034)."""
    times = {}
    for r in runs:
        for e in r["events"]:
            if e["ev"] == "level":
                times.setdefault(f"{e['spell']} {e['level']}", []).append(e["t"])
    return {k: f"{_median(v):.0f}s ({len(v)}/{len(runs)} runs)" for k, v in sorted(times.items())}


# ── aggregation ─────────────────────────────────────────────────────────────

def _median(xs):
    return statistics.median(xs) if xs else None


def _ratio(a, b):
    return a / b if b else None


def aggregate(runs):
    """Aggregate a list of parsed runs (all of one group) into metrics."""
    n = len(runs)
    wins = [r for r in runs if r["outcome"] == "won"]
    players = [player_summary(r) for r in runs]
    hp_at_win = [p["hp_end"] / p["hp_max"] for r, p in zip(runs, players)
                 if r["outcome"] == "won" and p["hp_max"]]
    melee_engs, ranged = [], []
    flee_t = combat_t_ranged = los_t = 0.0
    ranged_shots = 0
    kills = total_enemies = 0
    for r in runs:
        for st in enemy_stats(r):
            total_enemies += 1
            kills += st["died"]
            if st["kind"] == "melee":
                melee_engs.extend(st["engagements"])
            else:
                ranged.append(st)
                flee_t += st["state_time"].get("flee", 0.0)
                combat_t_ranged += st["combat_time"]
                los_t += st["los_time"]
                ranged_shots += st["attacks"]
    dmg_melee = sum(p["damage_by"].get("melee", 0) for p in players)
    dmg_ranged = sum(p["damage_by"].get("ranged", 0) for p in players)
    return {
        "runs": n,
        "win_rate": _ratio(len(wins), n),
        "outcomes": {o: sum(1 for r in runs if r["outcome"] == o)
                     for o in sorted({r["outcome"] for r in runs})},
        "median_hp_at_win": _median(hp_at_win),
        "median_duration": _median([r["duration"] for r in runs]),
        "player_dmg_from_melee_per_run": _ratio(dmg_melee, n),
        "player_dmg_from_ranged_per_run": _ratio(dmg_ranged, n),
        "kill_rate": _ratio(kills, total_enemies),
        "melee_engagements": len(melee_engs),
        "melee_engagements_with_hit": _ratio(
            sum(1 for e in melee_engs if e["attacks"] > 0), len(melee_engs)),
        "melee_median_time_to_first_hit": _median(
            [e["first_attack"] for e in melee_engs if e["first_attack"] is not None]),
        "ranged_flee_share": _ratio(flee_t, combat_t_ranged),
        "ranged_los_share": _ratio(los_t, combat_t_ranged),
        "ranged_shots_per_combat_min": _ratio(ranged_shots, combat_t_ranged / 60.0),
        # Win rate split by the first spell cast, as "wins/runs". Bots keep one spell.
        "wins_by_spell": {
            w: f"{sum(1 for r in runs if first_spell(r) == w and r['outcome'] == 'won')}"
               f"/{sum(1 for r in runs if first_spell(r) == w)}"
            for w in sorted({first_spell(r) for r in runs})},
        "level_up_times": level_up_times(runs),
    }


def _in_band(v, lo, hi):
    if v is None:
        return None
    return (lo is None or v >= lo) and (hi is None or v <= hi)


def check_targets(profile, agg):
    """List of (metric, value, lo, hi, ok) for the plan's targets."""
    checks = []
    if profile in WIN_TARGETS:
        lo, hi = WIN_TARGETS[profile]
        checks.append(("win_rate", agg["win_rate"], lo, hi, _in_band(agg["win_rate"], lo, hi)))
    if profile == "average":
        lo, hi = AVERAGE_HP_AT_WIN
        v = agg["median_hp_at_win"]
        checks.append(("median_hp_at_win", v, lo, hi, _in_band(v, lo, hi)))
    for metric, lo, hi in ENEMY_TARGETS:
        v = agg[metric]
        checks.append((metric, v, lo, hi, _in_band(v, lo, hi)))
    return checks


# ── CLI ─────────────────────────────────────────────────────────────────────

def _fmt(v):
    if v is None:
        return "—"
    if isinstance(v, float):
        return f"{v:.2f}"
    return str(v)


def collect_files(paths):
    files = []
    for p in paths:
        p = Path(p)
        files.extend(sorted(p.glob("*.jsonl")) if p.is_dir() else [p])
    return files


def main(argv):
    as_json = "--json" in argv
    paths = [a for a in argv if not a.startswith("--")]
    if not paths:
        paths = [Path(__file__).resolve().parent.parent / "boomer-shooter-game/logs/telemetry"]
    groups = {}
    for f in collect_files(paths):
        with open(f) as fh:
            run = parse_run(fh)
        groups.setdefault(group_key(run), []).append(run)
    report = {}
    for key in sorted(groups):
        agg = aggregate(groups[key])
        profile = key.split("/")[-1]
        report[key] = {"metrics": agg, "targets": check_targets(profile, agg)}
    if as_json:
        print(json.dumps(report, indent=2))
        return 0
    for key, body in report.items():
        print(f"\n== {key} ==")
        for k, v in body["metrics"].items():
            print(f"  {k:34s} {_fmt(v)}")
        print("  -- targets --")
        for metric, v, lo, hi, ok in body["targets"]:
            mark = "?" if ok is None else ("PASS" if ok else "FAIL")
            print(f"  [{mark:4s}] {metric:32s} {_fmt(v):>6s}  (band {_fmt(lo)}..{_fmt(hi)})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
