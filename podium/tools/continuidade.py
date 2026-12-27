#!/usr/bin/env python3
"""Joga o catálogo com o esqueleto ligado e registra deslocamentos entre quadros.

python3 tools/continuidade.py --out /tmp/podium-mov
python3 tools/continuidade.py --out /tmp/virada --pack Podium.exe --ev 100costas,100costas_m --seconds 45
"""
import argparse
import concurrent.futures
import csv
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def batch(events, options):
    cmd = ["godot", "--headless"]
    if options.pack:
        cmd += ["--main-pack", str(options.pack.resolve())]
    cmd += ["--", "--tool=continuity_test", "--ev=" + ",".join(events),
            f"--max={options.seconds}", f"--sd={options.seed}", "--trace", "--strict"]
    log = options.out / (events[0] + ".log")
    with log.open("w", encoding="utf-8") as stream:
        proc = subprocess.run(cmd, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)
    output = log.read_text(encoding="utf-8")
    rows = [json.loads(line[4:]) for line in output.splitlines() if line.startswith("MOV ")]
    valid = (proc.returncode == 0 and "ERROR:" not in output
             and [row["id"] for row in rows] == events)
    print(f"{log.name} · {len(rows)} de {len(events)} · {'OK' if valid else 'rever'}", flush=True)
    return rows, valid


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--pack", type=Path)
    parser.add_argument("--ev", help="IDs separados por vírgula. Sem seleção, joga todos.")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--seconds", type=float, default=10)
    parser.add_argument("--seed", type=int, default=1)
    args = parser.parse_args()
    catalog = json.loads((ROOT / "data/esportes.json").read_text(encoding="utf-8"))
    ids = [ev["id"] for ev in catalog["esportes"]]
    events = args.ev.split(",") if args.ev else ids
    if len(set(events)) != len(events) or not set(events).issubset(ids):
        parser.error("Prova desconhecida ou repetida.")
    if args.jobs < 1 or not 0.04 <= args.seconds < float("inf"):
        parser.error("Use pelo menos um processo e 0,04 segundo por prova.")
    args.out.mkdir(parents=True, exist_ok=True)
    groups = [events[i:i + 6] for i in range(0, len(events), 6)]
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        results = list(pool.map(lambda group: batch(group, args), groups))
    rows = [row for group, _ in results for row in group]
    fields = ["id", "sd", "frames", "samples", "bad", "meters", "live_peak",
              "half", "jumps", "on_cut", "rot", "snap", "deg", "opening"]
    with (args.out / "movimento.csv").open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fields, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)
    print(f"{len(rows)} provas · {sum(r['samples'] for r in rows)} comparações · "
          f"{sum(r['jumps'] - r['on_cut'] for r in rows)} deslocamentos acima de 1 m fora de corte")
    return int(not all(valid for _, valid in results))


if __name__ == "__main__":
    raise SystemExit(main())
