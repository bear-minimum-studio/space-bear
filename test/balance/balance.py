#!/usr/bin/env python3
"""Balance runs: plays the campaign with a bot, several times, and compares to the targets.

Each run is res://test/TestBalance.tscn (see test/balance/BalanceRun.gd), headless and as fast
as the CPU goes. Runs go in parallel, the results are averaged per strategy and sector.

    python3 test/balance/balance.py                       # every strategy, 4 seeds each
    python3 test/balance/balance.py --strategies balanced --seeds 8
    python3 test/balance/balance.py --set price=1.2 --set enemy_hp=0.9   # try other values
    python3 test/balance/balance.py --sweep price=0.8,1,1.2               # one series per value

Quits with 1 if a target is missed. GODOT is the Godot binary (default: godot).
"""
import argparse
import concurrent.futures
import json
import os
import statistics
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SECTORS = 6
STRATEGIES = ["balanced", "turrets", "support", "minimal"]
# All the ore in one kind of ship: with --strategies mono
MONO = ["shields", "healers", "black_bears", "lasers", "kodiaks", "sun_bears", "grizzlies"]

# What a balanced game looks like, for a bot that plays well ("balanced")
# or does not upgrade beyond what the first sector asks ("minimal").
# Each target: (description, function of the aggregated results -> bool)
TARGETS = {
    "balanced": [
        ("finishes the campaign most of the time",
         lambda r: r["win_rate"] >= 0.75),
        ("loses some ships: it is not a walk in the park",
         lambda r: r["ships_lost_total"] >= 2),
        ("does not lose half the fleet",
         lambda r: r["ships_lost_total"] <= 12),
        ("still has ships to upgrade in the mining sector (5)",
         lambda r: r["sectors"].get(3, {}).get("civilians_left", 0) >= 5),
        ("never sits on a pile of ore, while there are ships left to upgrade",
         lambda r: all(s["ore_end"] <= 60 for s in r["sectors"].values() if s["civilians_left"] > 0)),
        ("the last sectors cost more ships than the first ones",
         lambda r: _late(r) >= _early(r)),
    ],
    "minimal": [
        ("without upgrades, the fleet suffers badly",
         lambda r: r["win_rate"] <= 0.5 or r["ships_lost_total"] >= 8),
    ],
}


def _early(r):
    return sum(r["sectors"].get(i, {}).get("ships_lost", 0) for i in (1, 2))


def _late(r):
    return sum(r["sectors"].get(i, {}).get("ships_lost", 0) for i in (3, 4, 5))


def run_once(godot, strategy, seed, settings):
    args = [godot, "--headless", "--fixed-fps", "60", "--path", ROOT, "res://test/TestBalance.tscn", "--",
            f"strategy={strategy}", f"seed={seed}"] + [f"{k}={v}" for k, v in settings.items()]
    out = subprocess.run(args, capture_output=True, text=True, timeout=600).stdout
    sectors = [json.loads(line[len("BALANCE "):]) for line in out.splitlines() if line.startswith("BALANCE ")]
    if not sectors:
        print(out[-2000:], file=sys.stderr)
    return strategy, seed, sectors


def aggregate(runs):
    """runs: list of per-run sector lists, for one strategy"""
    result = {"runs": len(runs), "sectors": {}}
    wins = 0
    for sectors in runs:
        if len(sectors) == SECTORS and sectors[-1]["outcome"] == "through":
            wins += 1
    result["win_rate"] = wins / max(len(runs), 1)
    for index in range(SECTORS):
        played = [s[index] for s in runs if len(s) > index]
        if not played:
            continue
        mean = lambda key: statistics.mean(p[key] for p in played)
        result["sectors"][index] = {
            "played": len(played),
            "survived": sum(p["outcome"] == "through" for p in played) / len(played),
            "ships_lost": mean("ships_lost"),
            "ore_earned": mean("ore_earned"),
            "ore_spent": mean("ore_spent"),
            "ore_end": mean("ore_end"),
            "upgrades": mean("upgrades"),
            "mothership_min_hp": mean("mothership_min_hp"),
            "pilot_min_hp": mean("pilot_min_hp"),
            "fleet_damage": mean("fleet_damage"),
            "mothership_damage": mean("mothership_damage"),
            "duration": mean("duration"),
            "idle_route": mean("idle_route"),
            "idle_evacuation": mean("idle_evacuation"),
            "longest_idle": mean("longest_idle"),
            "civilians_left": mean_civilians(played),
            "deaths": sorted({p["outcome"] for p in played if p["outcome"] != "through"}),
        }
    # Over the whole run, the sectors not reached counting for nothing: read it with the win rate
    result["passengers_lost_total"] = statistics.mean(sum(s["passengers_lost"] for s in r) for r in runs)
    result["damage_total"] = sum(s["fleet_damage"] + s["mothership_damage"] for s in result["sectors"].values())
    result["ships_lost_total"] = sum(s["ships_lost"] for s in result["sectors"].values())
    return result


def mean_civilians(played):
    return statistics.mean(p["fleet"].get("CIVILIAN", 0) for p in played)


def print_table(strategy, result):
    print(f"\n== {strategy}: won {result['win_rate']:.0%} of {result['runs']} runs, "
          f"{result['ships_lost_total']:.1f} ships lost on average")
    print("sector  survived  lost  ore+   ore-  ore_end  upgr  civ_left  mother  pilot  time  idle: route  passage  longest  deaths")
    for index, s in sorted(result["sectors"].items()):
        print(f"{index + 1:>6}  {s['survived']:>8.0%}  {s['ships_lost']:>4.1f}  {s['ore_earned']:>4.0f}  "
              f"{s['ore_spent']:>5.0f}  {s['ore_end']:>7.0f}  {s['upgrades']:>4.1f}  {s['civilians_left']:>8.1f}  "
              f"{s['mothership_min_hp']:>6.0%}  {s['pilot_min_hp']:>5.0%}  {s['duration']:>4.0f}  "
              f"{s['idle_route']:>11.0f}  {s['idle_evacuation']:>7.0f}  {s['longest_idle']:>7.0f}  "
              f"{','.join(s['deaths'])}")


def check_targets(results):
    missed = 0
    for strategy, targets in TARGETS.items():
        if strategy not in results:
            continue
        for description, check in targets:
            ok = check(results[strategy])
            missed += not ok
            print(f"  {'ok  ' if ok else 'MISS'}  {strategy}: {description}")
    return missed


def run_series(godot, strategies, seeds, settings, jobs):
    runs = {strategy: [] for strategy in strategies}
    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as pool:
        futures = [pool.submit(run_once, godot, strategy, seed, settings)
                   for strategy in strategies for seed in range(1, seeds + 1)]
        for future in concurrent.futures.as_completed(futures):
            strategy, seed, sectors = future.result()
            runs[strategy].append(sectors)
    return {strategy: aggregate(r) for strategy, r in runs.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--strategies", default=",".join(STRATEGIES))
    parser.add_argument("--seeds", type=int, default=4)
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    parser.add_argument("--set", action="append", default=[], help="key=value, passed to every run")
    parser.add_argument("--sweep", help="key=v1,v2,...: one series per value")
    parser.add_argument("--json", help="also write the aggregated results to this file")
    args = parser.parse_args()

    godot = os.environ.get("GODOT", "godot")
    strategies = [s for name in args.strategies.split(",") for s in (MONO if name == "mono" else [name])]
    settings = dict(item.split("=", 1) for item in args.set)
    series = [settings]
    if args.sweep:
        key, values = args.sweep.split("=", 1)
        series = [{**settings, key: value} for value in values.split(",")]

    missed = 0
    everything = []
    for current in series:
        if current:
            print("\n######## " + " ".join(f"{k}={v}" for k, v in current.items()))
        results = run_series(godot, strategies, args.seeds, current, args.jobs)
        for strategy in strategies:
            print_table(strategy, results[strategy])
        print("\nTargets:")
        missed += check_targets(results)
        everything.append({"settings": current, "results": results})
        print("\nSummary:         won  ships lost  civilians lost  hull damage  runs lost in sector")
        for strategy, r in sorted(results.items(), key=lambda item: item[1]["passengers_lost_total"]):
            print(f"  {strategy:<12} {r['win_rate']:>5.0%}  {r['ships_lost_total']:>10.1f}  {r['passengers_lost_total']:>14.1f}  "
                  f"{r['damage_total']:>11.0f}  "
                  + ", ".join(f"{i + 1}: {(1 - s['survived']) * s['played']:.0f} ({'/'.join(s['deaths'])})"
                              for i, s in sorted(r["sectors"].items()) if s["survived"] < 1))
    if args.json:
        with open(args.json, "w") as f:
            json.dump(everything, f, indent=1)
    sys.exit(1 if missed else 0)


if __name__ == "__main__":
    main()
