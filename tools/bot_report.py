#!/usr/bin/env python3
"""0.25: run many autopilot games and sum them up (balance report).

    python3 tools/bot_report.py --godot PATH [--seeds 1-10] [--layouts A,B,C,D,E] [--chars chuddy]
                                [--jobs 4] [--extra "--smart"] [--out DIR]

Runs `godot --headless --fixed-fps 60 -- --autopilot=<L> --seed=<N> [--map=switchback for C/D] --char=<c> <extra>`
for every combination, `--jobs` at a time (jan's PC: at most 6), keeps each log in --out, then prints per layout:
wins, average wave reached, where runs were lost, gold held at the end, the damage share of each row, and the
longest waves. Layouts C and D play Switchback.
"""
import argparse
import collections
import concurrent.futures as cf
import os
import re
import subprocess
import sys

SWITCHBACK = {"C", "D"}


def parse_seeds(s):
    out = []
    for part in s.split(","):
        if "-" in part:
            a, b = part.split("-")
            out += list(range(int(a), int(b) + 1))
        else:
            out.append(int(part))
    return out


def run(godot, project, layout, seed, char, extra, out_dir, timeout):
    name = f"{layout}_{char}_s{seed}"
    args = [godot, "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", project, "--",
            f"--autopilot={layout}", f"--seed={seed}", f"--char={char}"] + extra.split()
    if layout in SWITCHBACK:
        args.append("--map=switchback")
    log = os.path.join(out_dir, name + ".log")
    with open(log, "w") as f:
        try:
            subprocess.run(args, stdout=f, stderr=subprocess.STDOUT, timeout=timeout)
        except subprocess.TimeoutExpired:
            f.write("\n[report] TIMEOUT\n")
    return layout, char, seed, log


def summarise(log):
    txt = open(log, encoding="utf-8", errors="replace").read()
    m = re.search(r"=== layout \w+: (VICTORY|DEFEAT) at \d+s run time, wave (\d+), core (\d+)", txt)
    waves = [(int(w), float(d), float(c), int(g)) for w, d, c, g in
             re.findall(r"  wave (\d+): (\d+)s, core -(\d+) \(now \d+\), .*?, gold (\d+), towers", txt)]
    dmg = {n.strip(): float(s) for n, s in re.findall(r"    dmg (.{18}) +\d+ +([\d.]+)%", txt)}
    if not m:
        return None
    return {"won": m.group(1) == "VICTORY", "wave": int(m.group(2)), "waves": waves, "dmg": dmg,
            "gold_end": waves[-1][3] if waves else 0}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--project", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    ap.add_argument("--seeds", default="1-10")
    ap.add_argument("--layouts", default="A,B,C,D,E")
    ap.add_argument("--chars", default="chuddy")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--extra", default="--smart")
    ap.add_argument("--out", default="bot_report_logs")
    ap.add_argument("--timeout", type=int, default=1800)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    jobs = [(l, s, c) for l in a.layouts.split(",") for c in a.chars.split(",") for s in parse_seeds(a.seeds)]
    results = collections.defaultdict(list)
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        futs = [ex.submit(run, a.godot, a.project, l, s, c, a.extra, a.out, a.timeout) for l, s, c in jobs]
        for f in cf.as_completed(futs):
            layout, char, seed, log = f.result()
            r = summarise(log)
            results[(layout, char)].append((seed, r))
            print(f"  done {layout} {char} seed {seed}: " + ("no result" if r is None else
                  ("WON" if r["won"] else f"lost on wave {r['wave']}")), file=sys.stderr)
    print(f"Bot report ({a.extra or 'plan bot'}), seeds {a.seeds}")
    for (layout, char), rows in sorted(results.items()):
        ok = [r for _, r in rows if r]
        if not ok:
            print(f"\n{layout} / {char}: no results")
            continue
        wins = sum(r["won"] for r in ok)
        lost = collections.Counter(r["wave"] for r in ok if not r["won"])
        avg_wave = sum(r["wave"] for r in ok) / len(ok)
        gold = sum(r["gold_end"] for r in ok) / len(ok)
        share = collections.defaultdict(float)
        for r in ok:
            for k, v in r["dmg"].items():
                share[k] += v / len(ok)
        longest = sorted(((d, w) for r in ok for w, d, _, _ in r["waves"]), reverse=True)[:3]
        core = collections.defaultdict(list)
        for r in ok:
            for w, _, c, _ in r["waves"]:
                core[w].append(c)
        print(f"\n{layout} / {char}: {wins}/{len(ok)} won, average wave reached {avg_wave:.1f}, "
              f"gold right after the last wave (before shopping) {gold:.0f}")
        if lost:
            print("  lost on waves: " + ", ".join(f"{w} x{n}" for w, n in sorted(lost.items())))
        print("  damage share: " + ", ".join(f"{k} {v:.0f}%" for k, v in sorted(share.items(), key=lambda x: -x[1]) if v >= 0.5))
        print("  core damage per wave (average of runs that played it): " +
              " ".join(f"{w}:{sum(v) / len(v):.0f}" for w, v in sorted(core.items())))
        print("  longest waves: " + ", ".join(f"wave {w} {d / 60:.1f} min" for d, w in longest))


if __name__ == "__main__":
    main()
