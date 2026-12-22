"""Relatório reproduzível de volumes de MMA. Só a biblioteca padrão e CSV locais.
Uso: python3 tools/perfis_mma.py PASTA_DOS_CSV
Fonte, cortes e limitações em docs/REFERENCIA_MMA.md.
"""
import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path
from statistics import quantiles


def rows(path, table):
    with (path / f"ufc_{table}.csv").open(encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            yield {k: v.strip() for k, v in row.items()}


def seconds(s):
    minutes, sec = map(int, s.split(":"))
    return minutes * 60 + sec


def summarize(label, athletes):
    total = sum(athletes, Counter())
    minutes = total["time"] / 60

    def pct(k):
        return 100 * total[k] / total["att"]

    print(f"{label} ({len(athletes)} atletas)   tent/min {total['att']/minutes:.2f}   "
          f"acertos/min {total['land']/minutes:.2f}   cabeça/corpo/perna "
          f"{pct('HEAD'):.1f}/{pct('BODY'):.1f}/{pct('LEG'):.1f}   "
          f"distância/clinch/chão {pct('DISTANCE'):.1f}/{pct('CLINCH'):.1f}/{pct('GROUND'):.1f}"
          f"   queda/15 min {total['TD']*15/minutes:.2f}   "
          f"controle {total['CTRL']*100/total['time']:.1f}%   sub/15 min {total['sub']*15/minutes:.2f}")


def main(path):
    events = {r["EVENT"] for r in rows(path, "event_details") if 2021 <= int(r["DATE"][-4:]) <= 2025}
    results = {}
    for r in rows(path, "fight_results"):
        if r["EVENT"] not in events:
            continue
        key = r["EVENT"], r["BOUT"]
        assert key not in results and r["TIME FORMAT"] in ("3 Rnd (5-5-5)", "5 Rnd (5-5-5-5-5)", "3 Rnd + OT (5-5-5-5)")
        results[key] = r
    athletes = defaultdict(Counter)
    rounds = Counter()
    for r in rows(path, "fight_stats"):
        if r["EVENT"] not in events:
            continue
        key = r["EVENT"], r["BOUT"]
        bout = results[key]
        rnd = int(r["ROUND"].split()[1])
        rounds[key, rnd] += 1
        p = athletes[r["FIGHTER"]]
        p["time"] += 300 if rnd < int(bout["ROUND"]) else seconds(bout["TIME"])
        p["bouts"] += int(rnd == 1)
        sig, att = map(int, r["SIG.STR."].split(" of "))
        p["land"] += sig
        p["att"] += att
        p["sub"] += int(float(r["SUB.ATT"]))
        p["CTRL"] += seconds(r["CTRL"])
        for k in ("TD", "HEAD", "BODY", "LEG", "DISTANCE", "CLINCH", "GROUND"):
            p[k] += int(r[k].split(" of ")[1])
    assert all(rounds[k, n] == 2 for k, r in results.items() for n in range(1, 1+int(r["ROUND"])))
    assert 2 * sum(int(r["ROUND"]) for r in results.values()) == sum(rounds.values())
    print(len(events), "eventos,", len(results), "lutas,", len(rounds), "rounds")
    print(Counter(r["METHOD"].split(" - ")[0] for r in results.values()))
    summarize("Todos", list(athletes.values()))
    regular = [p for p in athletes.values() if p["time"] >= 1800 and p["bouts"] >= 3]
    for k, factor in [("att", 60), ("TD", 900), ("CTRL", 100), ("sub", 900)]:
        deciles = quantiles([p[k]*factor/p["time"] for p in regular], n=10, method="inclusive")
        print(k, "P10/50/90", [round(deciles[i], 2) for i in (0, 4, 8)])
    for lo, hi in [(0, 1), (1, 4), (4, float("inf"))]:
        summarize(f"Quedas tentadas em 15 min [{lo}, {hi})", [
            p for p in regular if lo <= p["TD"]*900/p["time"] < hi])


if __name__ == "__main__":
    main(Path(sys.argv[1]))
