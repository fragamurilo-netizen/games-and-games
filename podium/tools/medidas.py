"""Gera a referência agregada do elenco a partir do arquivo CC0 de R. Griffin.

python3 tools/medidas.py caminho/athlete_events.csv  (aceita também o zip do Kaggle)
Usar somente o conjunto descrito em docs/medidas-atletas.md.
"""
import csv
import io
from pathlib import Path
import statistics as stats
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
DIRECT = {
    "Archery": "arco", "Badminton": "badminton", "Baseball": "beisebol",
    "Basketball": "basquete", "Beach Volleyball": "volei_praia", "Boxing": "boxe",
    "Diving": "saltos", "Equestrianism": "hipismo", "Fencing": "esgrima",
    "Football": "futebol", "Golf": "golfe", "Gymnastics": "ginastica",
    "Handball": "handebol", "Hockey": "hoquei", "Judo": "judo",
    "Modern Pentathlon": "pentatlo", "Rhythmic Gymnastics": "ritmica",
    "Rowing": "remo", "Rugby Sevens": "rugby", "Sailing": "vela",
    "Shooting": "tiro", "Softball": "softbol", "Synchronized Swimming": "artistico",
    "Table Tennis": "mesa", "Taekwondo": "taekwondo", "Tennis": "tenis",
    "Trampolining": "trampolim", "Triathlon": "triatlo", "Volleyball": "volei",
    "Water Polo": "polo", "Weightlifting": "peso",
}


def category(sport, event):
    if sport == "Athletics":
        if "Hurdles" in event and "400" not in event:
            return "barreiras"
        if event.endswith(("100 metres", "4 x 100 metres Relay")):
            return "atletismo"
        if event.endswith(("Long Jump", "Triple Jump", "Pole Vault")):
            return "saltos_pista"
        if event.endswith(("Shot Put", "Hammer Throw", "Discus Throw")):
            return "arremesso"
        for end, code in [("Javelin Throw", "dardo"), ("High Jump", "altura"),
                          ("800 metres", "meio_fundo"), ("Marathon", "maratona")]:
            if event.endswith(end):
                return code
    if sport == "Cycling":
        for token, code in [("BMX", "bmx"), ("Keirin", "keirin"), ("Mountain", "mtb"),
                            ("Cross-Country", "mtb"), ("Road Race", "ciclismo"),
                            ("Individual Time Trial", "ciclismo")]:
            if token in event:
                return code
    if sport == "Alpine Skiing" and event.endswith("'s Slalom"):
        return "esqui"
    if sport == "Snowboarding" and "Parallel Giant Slalom" in event:
        return "snowboard"
    if sport == "Wrestling" and "Freestyle" in event:
        return "luta"
    if sport == "Canoeing":
        return "slalom" if "Slalom" in event else "canoagem"
    if sport == "Swimming":
        return "aguas" if "Open Water" in event else "natacao"
    return DIRECT.get(sport)


def population(stream):
    # Uma pessoa por disciplina e categoria. Usar a edição adulta mais recente
    # com o par de medidas disponível, mesmo que tenha feito várias provas.
    groups = {}
    for row in csv.DictReader(stream):
        try:
            year, age = int(row["Year"]), int(row["Age"])
            h, w = float(row["Height"]), float(row["Weight"])
        except ValueError:
            continue
        if not (2000 <= year <= 2016 and age >= 18 and 130 <= h <= 230 and 35 <= w <= 230):
            continue
        kind = category(row["Sport"], row["Event"])
        if kind:
            people = groups.setdefault((kind, row["Sex"]), {})
            person = row["ID"]
            people[person] = max(people.get(person, (0,)), (year, h, w))
    return groups


def render(groups):
    lines = ['extends RefCounted', '## Gerado por tools/medidas.py. Somente estatísticas de grupos adultos.',
             '## [n, estatura mediana em cm, massa mediana em kg, IMC P10, P50, P90].',
             'const SAMPLE := {']
    for (sport, sex), people in sorted(groups.items()):
        if len(people) < 24:
            continue
        _, h, w = zip(*people.values())
        bmi = [kg / (cm / 100) ** 2 for kg, cm in zip(w, h)]
        quantiles = stats.quantiles(bmi, n=10, method="inclusive")
        key = f"{sport}_{sex.lower()}"
        values = (len(h), stats.median(h), stats.median(w), quantiles[0], quantiles[4], quantiles[8])
        lines.append(f'\t"{key}": [' + '%d, %.1f, %.1f, %.2f, %.2f, %.2f' % values + '],')
    lines.append('}')
    return '\n'.join(lines) + '\n'


if __name__ == "__main__":
    source = Path(sys.argv[1])
    if zipfile.is_zipfile(source):
        with zipfile.ZipFile(source) as archive:
            with io.TextIOWrapper(archive.open("athlete_events.csv"), encoding="utf-8") as data:
                result = render(population(data))
    else:
        with source.open(encoding="utf-8") as data:
            result = render(population(data))
    (ROOT / "scripts/core/anthropometry.gd").write_text(result, encoding="utf-8")
