"""Valida as medidas publicadas. Com --write, atualiza apenas a base inicial do jogo.

As unidades e os identificadores das fontes conferidas estão em medidas_reais.tsv.
As fichas sem fonte permanecem vazias para a simulação preencher como estimativas.
"""
import argparse
import csv
from decimal import Decimal, ROUND_HALF_UP
import json
from pathlib import Path
import re


HERE = Path(__file__).resolve().parent
WORLD = HERE.parent / "data/world"
FIELDS = ("altura", "envergadura", "peso_ficha")
CM_PER_INCH = Decimal("2.54")
KG_PER_LB = Decimal("0.45359237")


def metric(raw, field):
    """Conserva frações até o último passo. Centímetros inteiros e kg com uma casa."""
    if not raw:
        return None
    match = re.fullmatch(r"(\d+(?:\.\d+)?) (in|cm|lb|kg)", raw)
    if not match:
        raise ValueError(f"Medida sem unidade válida em {field} — {raw}")
    number, unit = match.groups()
    weight = field == "peso_ficha"
    if (unit in ("lb", "kg")) != weight:
        raise ValueError(f"Unidade incompatível com {field} — {raw}")
    value = Decimal(number) * {"in": CM_PER_INCH, "lb": KG_PER_LB}.get(unit, Decimal(1))
    if weight:
        return float(value.quantize(Decimal("0.1"), rounding=ROUND_HALF_UP))
    return int(value.quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def measurements(row, athlete, limit):
    result = {}
    for field in FIELDS:
        origin = row["fonte_" + field]
        raw = row[field]
        if not raw and not origin:
            continue
        if not raw or origin not in (row["liga"], "Tapology", "UFCStats"):
            raise ValueError(f"Fonte inconsistente em {row['atleta']} — {field}")
        expected = {
            "UFC": ("in", "kg"), "PFL": ("in", "lb"),
            "UFCStats": ("in", "lb"), "Tapology": ("cm", "lb"),
        }[origin][field == "peso_ficha"]
        if not raw.endswith(" " + expected):
            raise ValueError(f"Confira a unidade de {field} em {row['atleta']}")
        if origin == "UFCStats" and (not row["id_ufcstats"] or row["id_ufcstats"] != athlete.get("ufcstats")):
            raise ValueError(f"Vínculo UFCStats incorreto em {row['atleta']}")
        if origin == "Tapology" and not re.fullmatch(r"\d+-[a-z0-9-]+", row["ficha_tapology"]):
            raise ValueError(f"Falta o identificador Tapology de {row['atleta']}")
        result[field] = metric(raw, field)
    if not result:
        return result  # estreante sem medida oficial: a simulação estima
    h = result.get("altura", 0)
    if not 145 <= h <= 215 or not h - 15 <= result.get("envergadura", h) <= h + 25:
        raise ValueError(f"Confira os centímetros de {row['atleta']}")
    weight = result.get("peso_ficha")
    if weight is not None:
        lower = 93.3 if row["divisao"] == "M120" else limit - 1.1
        if not lower <= weight <= limit + 1.1:
            raise ValueError(f"Confira o peso de referência de {row['atleta']}")
    return result


def main(write=False):
    path = WORLD / "mundo_real.json"
    roster = json.loads(path.read_text(encoding="utf-8"))
    limits = {d["id"]: d["limit_kg"] for d in json.loads((WORLD / "mma.json").read_text(encoding="utf-8"))["divisions"]}
    with (HERE / "medidas_reais.tsv").open(encoding="utf-8", newline="") as file:
        rows = list(csv.DictReader(file, delimiter="\t"))
    sources = {(r["divisao"], r["atleta"]): r for r in rows}
    if len(sources) != len(rows):
        raise ValueError("Vínculos repetidos nas medidas")
    totals = dict.fromkeys(FIELDS, 0)
    changed = []
    for div, group in roster["categorias"].items():
        for athlete in group:
            name = (athlete["nome"] + " " + athlete["sobrenome"]).strip()
            row = sources.pop((div, name))
            expected_league = "PFL" if "pfl" in athlete else "UFC"
            linked = athlete.get(expected_league.lower(), row["ficha"])
            if row["liga"] != expected_league or not linked or row["ficha"] != linked:
                raise ValueError(f"Confira a liga e a ficha de {name}")
            values = measurements(row, athlete, limits[div])
            for field in FIELDS:
                if field in values:
                    totals[field] += 1
                if athlete.get(field) != values.get(field):
                    changed.append((name, field))
                    if field in values:
                        athlete[field] = values[field]
                    else:
                        athlete.pop(field, None)
    if sources:
        raise ValueError(f"Fichas sem atleta no elenco — {list(sources)[:3]}")
    print(len(rows), "atletas", totals, len(changed), "campos divergentes")
    if changed and not write:
        raise SystemExit(f"Confira {changed[:5]}")
    if write and changed:
        path.write_text(json.dumps(roster, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="aplicar as medidas à base distribuída")
    main(parser.parse_args().write)
