#!/usr/bin/env python3
"""Agrega resultados públicos para comparar tendências, sem importar atletas para o jogo.

python3 tools/mma_reference.py --csv=/tmp/fights.csv --out=build/referencia.json
Fonte fixada e limitações em docs/REFERENCIA-MMA-1.16.md. Não baixa nem executa arquivos.
"""
import argparse
import collections
import csv
import datetime as dt
import hashlib
import json
from pathlib import Path

DIVISIONS = {
    "Flyweight": "M57", "Bantamweight": "M61", "Featherweight": "M66",
    "Lightweight": "M70", "Welterweight": "M77", "Middleweight": "M84",
    "Light Heavyweight": "M93", "Heavyweight": "M120",
    "Women's Strawweight": "F52", "Women's Flyweight": "F57",
    "Women's Bantamweight": "F61", "Women's Featherweight": "F66",
}
SOURCE = "https://github.com/larissapavan/ufc-historical-fight-dataset/blob/320ecd525c448eec22df97db1923b9bb72d4593d/fights.csv"
SHA256 = "2c8b2fb1757519a4a5aacc31a41d12a9f1cda134e96d9723eefdb14e0a9af701"


def aggregate(path):
    raw = path.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    if digest != SHA256:
        raise ValueError("O CSV não corresponde ao snapshot documentado; revise a fonte antes de comparar.")
    counts = {key: collections.Counter() for key in DIVISIONS.values()}
    excluded = collections.Counter()
    seen = set()
    for row in csv.DictReader(raw.decode("utf-8-sig").splitlines()):
        if row["fight_url"] in seen:
            raise ValueError("Luta duplicada no CSV")
        seen.add(row["fight_url"])
        date = dt.datetime.strptime(row["event_date"], "%B %d, %Y").date()
        if not dt.date(2015, 1, 1) <= date <= dt.date(2025, 12, 31):
            continue
        if row["weight_class"] not in DIVISIONS:
            continue
        method = row["method"]
        if method.startswith("KO/TKO"):
            key = "KO_TKO"
        elif method.startswith("SUB"):
            key = "FIN"
        elif method in ("U-DEC", "S-DEC", "M-DEC"):
            key = "DEC"
        else:
            excluded[method] += 1
            continue
        counts[DIVISIONS[row["weight_class"]]][key] += 1
    return {
        "source": SOURCE, "sha256": digest, "periodo": ["2015-01-01", "2025-12-31"],
        "categorias": {
            div: {"n": sum(count.values()), "counts": dict(count),
                  "percent": {key: round(value / sum(count.values()) * 100, 2)
                              for key, value in count.items()}}
            for div, count in counts.items()
        },
        "excluidos": dict(excluded),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--sim", type=Path, help="JSON final de tools/fight_distribution.gd")
    args = parser.parse_args()
    result = aggregate(args.csv)
    if args.sim:
        simulated = json.loads(args.sim.read_text(encoding="utf-8"))
        comparison = []
        for row in simulated["divisoes"]:
            real = result["categorias"][row["divisao"]]
            methods = row["metodos"]
            count = {"KO_TKO": methods["KO"] + methods["TKO"], "FIN": methods["FIN"],
                     "DEC": methods["DEC"] + methods["EMP"]}
            if sum(count.values()) != row["n"]:
                raise ValueError("Contagem de resultados não fecha com a amostra simulada")
            percent = {key: 100 * value / row["n"] for key, value in count.items()}
            comparison.append({"divisao": row["divisao"], "n_sim": row["n"], "n_ref": real["n"],
                               "sim_percent": {key: round(value, 2) for key, value in percent.items()},
                               "diferenca_pp": {key: round(percent[key] - real["percent"][key], 2)
                                                for key in count},
                               "amostra_real_pequena": real["n"] < 50})
        result["comparacao"] = comparison
        result["simulador"] = {key: simulated.get(key) for key in ("semente", "versao", "metodo")}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("Referência: %d lutas, %d categorias, %d métodos excluídos." % (
        sum(row["n"] for row in result["categorias"].values()), len(result["categorias"]),
        sum(result["excluidos"].values())))
