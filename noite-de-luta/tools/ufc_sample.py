"""Medidas e amostras do elenco original. Execute na raiz do jogo com a pasta dos CSVs.
Origem: UFCStats via https://github.com/Greco1899/scrape_ufc_stats
Revisão 9622cb8390d6ea4c33bce1b8a04139c9b72f220d (10/12/2026). Sem rede no jogo.
"""
from collections import Counter, defaultdict
from datetime import datetime
import csv
import json
from pathlib import Path
import re
import sys
import unicodedata


WORLD = Path("data/world")
ALIASES = {
    "Ezra Elliot": "Ezra Elliott", "Adrián Luna Martinetti": "Juan Adrian Luna",
    "Abusupiyan Magomedov": "Abus Magomedov", "Sharabutdin Magomedov": "Shara Magomedov",
    "Patrício Pitbull": "Patricio Freire", "Mizuki Inoue": "Mizuki", "Beatriz Mesquita": "Bia Mesquita",
    "Mingyang Zhang": "Zhang Mingyang", "Weili Zhang": "Zhang Weili",
    "Xiaonan Yan": "Yan Xiaonan", "Cong Wang": "Wang Cong",
    "Muhammad Saidov": "Muhammad Said", "Levi Rodrigues Jr.": "Levi Rodrigues",
    "Nick Galanti": "Nicholas Galanti", "Joe Kropschot": "Joseph Kropschot",
    "Ben Johnston": "Benjamin Donovan Johnston", "José Souza": "Jose Henrique",
    "Nueraji Taiyilake": "Taiyilake Nueraji", "Cam Nelson": "Cameron Nelson",
    "Gabriel Green": "Gabe Green", "Maheshate Hayisaer": "Maheshate",
    "José Miguel Delgado": "Jose Delgado", "Sean King III": "Sean King",
    "Michael Aswell Jr.": "Michael Aswell", "Hector Santiago": "Hector de Sousa Santiago",
    "Ilimbek Akylbek": "Ilimbek Akylbek Uulu", "Mahammadali Osmanli": "Mehemmedeli Osmanli",
    "Tina Black": "Valesca Machado",
}
# O CSV das lutas não tem identificador individual. Separe homônimos por categoria.
HOMONYMS = {"Victor Valenzuela": ("170 lbs.", "Welterweight"), "Bruno Silva": ("125 lbs.", "Flyweight"), "Jean Silva": ("145 lbs.", "Featherweight")}


def norm(value):
    clean = unicodedata.normalize("NFKD", value.lower()).replace("ł", "l").replace("ø", "o")
    return re.sub("[^a-z]", "", clean)


def rows(folder, name):
    with (folder / ("ufc_" + name + ".csv")).open(encoding="utf-8-sig") as src:
        for row in csv.DictReader(src):
            yield {key: val.strip() for key, val in row.items()}


def time_s(text):
    m, s = map(int, text.split(":"))
    return m * 60 + s


def sample(folder, wanted, *, archive=False):
    dates = {r["EVENT"]: datetime.strptime(r["DATE"], "%B %d, %Y").date().isoformat()
             for r in rows(folder, "event_details") if r["DATE"]}
    dates["UFC Fight Night: Lopes vs. Silva"] = dates["Noche UFC: Lopes vs. Silva"]
    dates["UFC Fight Night: Grasso vs. Shevchenko 2"] = dates["Noche UFC: Grasso vs. Shevchenko 2"]
    rounds = defaultdict(list)
    for row in rows(folder, "fight_stats"):
        rounds[row["EVENT"], row["BOUT"]].append(row)
    out = defaultdict(Counter)
    form = defaultdict(list)
    for fight in rows(folder, "fight_results"):
        event, bout = fight["EVENT"], fight["BOUT"]
        names = [norm(n) for n in bout.split(" vs. ")]
        if event not in dates or "UFC" not in event or not wanted.intersection(names) or len(names) != 2:
            continue
        last = int(fight["ROUND"])
        duration = 300 * (last - 1) + time_s(fight["TIME"])
        data = rounds[event, bout]
        if not duration or len(data) != last * 2 or "5-" not in fight["TIME FORMAT"]:
            continue
        stats = defaultdict(Counter)
        seen = set()
        for row in data:
            name = norm(row["FIGHTER"])
            seen.add((name, row["ROUND"]))
            c = stats[name]
            for field, key in [("SIG.STR.", "sig"), ("TD", "td"), ("LEG", "leg")]:
                made, thrown = map(int, row[field].split(" of "))
                c[key] += made
                c[key + "_att"] += thrown
            c["kd"] += int(float(row["KD"]))
            c["sub"] += int(float(row["SUB.ATT"]))
            c["ctrl"] += time_s(row["CTRL"]) if ":" in row["CTRL"] else 0
        if len(seen) != last * 2 or set(stats) != set(names):
            continue
        for i, name in enumerate(names):
            if name not in wanted:
                continue
            if name in wanted_homonyms and wanted_homonyms[name] + " Bout" not in fight["WEIGHTCLASS"]:
                continue
            other = stats[names[1 - i]]
            c = out[name]
            c.update(stats[name])
            c.update({"n": 1, "s": duration})
            for k in ("td", "td_att", "sig", "sig_att", "kd"):
                c["opp_" + k] += other[k]
            result = fight["OUTCOME"].split("/")[i]
            method = fight["METHOD"]
            if method.startswith("TKO"):
                method = "KO/TKO"
            if result in ("W", "L"):
                key = "ko" if method == "KO/TKO" else "sub" if method == "Submission" else "dec" if method.startswith("Decision") else ""
                if key:
                    c[key + "_" + result.lower()] += 1
            rival = bout.split(" vs. ")[1 - i].strip()
            outcome = {"W": "V", "L": "D", "D": "E"}.get(result, "N")
            label = "DEC" if method.startswith("Decision") else "FIN" if method == "Submission" else method
            label = {"Overturned": "Revertida", "Could Not Continue": "Interrupção", "DQ": "Desclassificação"}.get(label, label)
            item = (dates[event], outcome, rival, label, last, fight["TIME"])
            if archive:
                item += (event, stats[name]["sig"], other["sig"], stats[name]["td"], other["td"])
            form[name].append(item)
    for key, history in form.items():
        history.sort()
        out[key]["form"] = "".join(row[1] for row in history[-5:])
        out[key]["recent"] = history if archive else history[-5:]
        out[key]["last"] = history[-1][0]
    return out


wanted_homonyms = {norm(n): wc for n, (_, wc) in HOMONYMS.items()}


def main(folder):
    roster = WORLD / "mundo_real.json"
    base = json.loads(roster.read_text(encoding="utf8"))
    db = defaultdict(list)
    for row in rows(folder, "fighter_tott"):
        db[norm(row["FIGHTER"])].append(row)
    selected = {}
    for division in base["categorias"].values():
        for athlete in division:
            if "pfl" in athlete:
                continue
            name = (athlete["nome"] + " " + athlete["sobrenome"]).strip()
            key = norm(ALIASES.get(name, name))
            choices = db[key]
            if name in HOMONYMS:
                choices = [x for x in choices if x["WEIGHT"] == HOMONYMS[name][0]]
            if len(choices) != 1:
                print("Sem vínculo único:", name)
                continue
            row = choices[0]
            assert key not in selected
            uid = row["URL"].split("/")[-1]
            assert re.fullmatch("[a-f0-9]{16}", uid)
            if "ufcstats" in athlete and athlete["ufcstats"] != uid:
                raise ValueError(f"Confira a troca de identificador de {name} antes de atualizar")
            # Manter medidas e datas já conferidas nas fichas oficiais ou ajustadas à mão.
            if row["DOB"] != "--" and "mes" not in athlete:
                born = datetime.strptime(row["DOB"], "%b %d, %Y")
                athlete.update(nascimento=born.year, mes=born.month)
            if row["HEIGHT"] != "--" and "altura" not in athlete:
                feet, inches = map(int, re.findall(r"\d+", row["HEIGHT"]))
                athlete["altura"] = round((12 * feet + inches) * 2.54)
            if row["REACH"] != "--" and "envergadura" not in athlete:
                athlete["envergadura"] = round(float(row["REACH"].strip('"')) * 2.54)
            if row["STANCE"] in ("Southpaw", "Orthodox", "Switch") and "canhoto" not in athlete:
                athlete["canhoto"] = row["STANCE"] == "Southpaw"
                if row["STANCE"] == "Switch":
                    athlete["alterna"] = True
            athlete["ufcstats"] = uid
            selected[key] = uid
    data = sample(folder, set(selected))
    result = {uid: dict(data[key]) for key, uid in selected.items() if key in data}
    print(len(selected), "vínculos,", len(result), "amostras,", sum(v["n"] for v in result.values()), "participações")
    roster.write_text(json.dumps(base, indent="\t", ensure_ascii=False) + "\n", encoding="utf8")
    lines = [f'\t"{uid}": ' + json.dumps(v, sort_keys=True) for uid, v in sorted(result.items())]
    (WORLD / "ufc_sample.json").write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf8")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
