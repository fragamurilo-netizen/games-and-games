"""Importa os perfis de pesquisa, sem rede, sem gravar no elenco ou nos saves.

python3 tools/ufc_estatisticas.py PASTA_HTML PASTA_CSV SAIDA.json [--amostra AMOSTRA.json]
HTML de tools/ufc_ativos.py. CSV da revisão indicada em scout.json, campo source:
ufc_fighter_details, ufc_event_details, ufc_fight_results e ufc_fight_stats.
Conservar o nome dos arquivos do espelho e usar --amostra para atualizar também
o conjunto que calibra as novas carreiras. O histórico de cada save é preservado.
O cartel V/D/E e a distribuição de vitórias KO/DEC/FIN são da ficha do UFC.
A amostra de rounds usa só resultados de eventos do UFC até a data de corte,
deduplicados por URL de luta. Inclui finais televisionadas do The Ultimate Fighter.
Não confundir com a carreira profissional, seletivas e combates de outras ligas.
"""
import argparse
import csv
from collections import Counter, defaultdict
from datetime import date, datetime
import json
from pathlib import Path
import re

from medidas_reais import measurements
from ufc_ativos import GUEST_PAGES, SITE, WORLD, clean, entries, field, fight_date, parse, slug
from ufc_sample import ALIASES, norm, rows, time_s

STATS = "http://ufcstats.com/fighter-details/"
# Os CSVs de cadastro e de medidas nem sempre usam o mesmo nome.
SPELLINGS = {"ezra-elliot": "Ezra Elliott"}
# O nome do atleta não identifica sozinho a pessoa nos CSVs de rounds.
# Conferir apelido nas duas fontes e limitar por categoria e época.
NAMESAKES = {
    "victor-valenzuela": ("Psicosis", "2026-01-01", {"Welterweight"}),
    "bruno-silva": ("Bulldog", "2019-01-01", {"Flyweight", "Bantamweight"}),
    "jean-silva": ("Lord", "2024-01-01", {"Featherweight", "Lightweight"}),
    "mike-davis": ("Beast Boy", "2019-01-01", {"Lightweight"}),
    "anthony-romero": ("The Bully", "2026-01-01", {"Featherweight"}),
}
ZONES = ("DISTANCE", "CLINCH", "GROUND", "HEAD", "BODY", "LEG")


def read(name):
    return json.loads((WORLD / (name + ".json")).read_text(encoding="utf-8"))


def identities(folder, roster, catalog):
    names = defaultdict(set)
    nicknames = {}
    for item in rows(folder, "fighter_details"):
        uid = item["URL"].split("/")[-1]
        if not re.fullmatch(r"[a-f0-9]{16}", uid):
            raise ValueError(item["URL"])
        # No espelho, os nomes de José Montanha e Henrique Lopes estão
        # trocados em fighter_details. Só aceitamos os IDs de fighter_tott.
        if uid not in {"1f8cd7634e8286ff", "4e30f2761b6bd3b5"}:
            names[norm(item["FIRST"] + item["LAST"])].add(uid)
        nicknames[uid] = item["NICKNAME"]
    for uid, item in catalog.items():
        # A tabela das medidas vincula o ID de Tyrell a outra pessoa.
        if uid != "bc7f4b2d4c2724a2":
            names[norm(item["name"])].add(uid)
    expected = {}
    for group in read("mundo_real")["categorias"].values():
        for f in group:
            if "pfl" in f:
                continue
            name = (f["nome"] + " " + f["sobrenome"]).strip()
            expected[slug(name)] = (ALIASES.get(name, name), f.get("ufcstats"))
    result = {}
    for key, row in roster.items():
        name, linked = expected.get(key, (SPELLINGS.get(key, row["nome"]), None))
        options = names[norm(name)]
        if key in NAMESAKES:
            options = {uid for uid in options if nicknames.get(uid) == NAMESAKES[key][0]}
        if len(options) != 1 or linked and linked not in options:
            raise ValueError(f"Rever identidade {key} {options} {linked}")
        uid, = options
        if uid in result:
            raise ValueError("Identificador repetido " + uid)
        result[uid] = key
    lookup = {}
    for name, ids in names.items():
        for uid in ids.intersection(result):
            key = result[uid]
            if len(ids) > 1 and key not in NAMESAKES:
                raise ValueError("Homônimo sem filtro " + key)
            if name in lookup and key != lookup[name]:
                raise ValueError("Apelido ambíguo " + name)
            lookup[name] = key
    # Grafias confirmadas nas lutas e adversários da ficha individual.
    for source, alias in (("rafaelcerqueira", "rafaelcerquiera"), ("matthieuduclos", "matthieulethoduclos")):
        if source in lookup:
            if alias in lookup and lookup[alias] != lookup[source]:
                raise ValueError("Conflito de grafia " + alias)
            lookup[alias] = lookup[source]
    return {key: uid for uid, key in result.items()}, lookup


def bio(body, key, row, athlete, day):
    official = parse(body, key, day)
    if any(official.get(prop) != row.get(prop) for prop in ("ufc", "nome", "cartel", "div")):
        raise ValueError(f"Atualize ufc_ativos.json antes de importar {key}")
    if key in NAMESAKES:
        nickname = field(r'hero-profile__nickname">([^<]+)', body).strip('"')
        if nickname != NAMESAKES[key][0]:
            raise ValueError("Apelido divergente " + key)
    out = {"ufc": row["ufc"]}
    if not row.get("cartel_divergente"):
        out["cartel"] = list(map(int, row["cartel"].split("-")))
        bars = {label.strip(): int(n) for label, n in re.findall(
            r'c-stat-3bar__label">([^<]+)</div>\s*<div class="c-stat-3bar__value">(\d+)', body)}
        wins = [bars.get(label, -1) for label in ("KO/TKO", "DEC", "FIN")]
        if min(wins) >= 0 and sum(wins) == out["cartel"][0]:
            out["vitorias"] = wins
    info = {label: clean(value) for label, value in re.findall(
        r'c-bio__label">([^<]+)</div>\s*<div class="c-bio__text">(.*?)</div>', body, re.S)}
    for label, prop in (("Cidade natal", "cidade"), ("Equipe", "equipe"), ("Estilo de luta", "estilo")):
        if info.get(label) and info[label] not in {"N/A", "-", "--"}:
            out[prop] = info[label]
    if debut := fight_date(info.get("Estreia no UFC", "")):
        if debut <= day:
            out["estreia"] = debut.isoformat()
    for label, prop, lo, hi in (("Altura", "altura", 55, 88), ("Envergadura", "envergadura", 52, 92),
                                ("Alcance das pernas", "perna", 28, 54)):
        value = info.get(label, "")
        if re.fullmatch(r"\d+(?:\.\d+)?", value) and lo <= float(value) <= hi:
            out[prop] = round(float(value) * 2.54)
    if value := re.fullmatch(r"(\d+) kg", info.get("Peso", "")):
        out["peso"] = int(value[1])
    if info.get("Idade", "").isdigit():
        out["idade"] = int(info["Idade"])
    if "dob" in athlete:
        born = date.fromisoformat(athlete["dob"])
        age = day.year - born.year - ((day.month, day.day) < (born.month, born.day))
        if 18 <= age <= 60 and abs(age - out.get("idade", age)) <= 4:
            out.update(nascimento=born.isoformat(), idade=age)
    if "stance" in athlete:
        out["base"] = athlete["stance"]
    for prop, measure in (("altura", "height_cm"), ("envergadura", "reach_cm")):
        if measure in athlete:
            value = round(athlete[measure])
            if 135 <= value <= 230:
                if prop not in out:
                    out[prop] = value
                elif abs(out[prop] - value) > 8:
                    del out[prop]
    return out


def fight_stats(rounds, names, last):
    if len(rounds) != last * 2:
        return None
    pair = {name: Counter() for name in names}
    required = {(name, f"Round {i}") for name in names for i in range(1, last + 1)}
    for row in rounds:
        name = norm(row["FIGHTER"])
        ident = (name, row["ROUND"])
        if ident not in required:
            return None
        required.remove(ident)
        data = pair[name]
        for prop in ("SIG.STR.", "TD", *ZONES):
            made, thrown = map(int, row[prop].split(" of "))
            if not 0 <= made <= thrown:
                raise ValueError(row)
            data[prop] += made
            data[prop + "_att"] += thrown
        data["sub"] += int(float(row["SUB.ATT"]))
        data["kd"] += int(float(row["KD"]))
        if ":" in row["CTRL"]:
            data["ctrl"] += time_s(row["CTRL"])
        else:
            data["no_ctrl"] += 1
    for data in pair.values():
        if any(sum(data[x] for x in group) != data["SIG.STR."] for group in (ZONES[:3], ZONES[3:])):
            raise ValueError(row)
    return pair


def aggregate(folder, lookup, through, roster):
    dates = {r["EVENT"]: datetime.strptime(r["DATE"], "%B %d, %Y").date().isoformat()
             for r in rows(folder, "event_details") if r["DATE"]}
    if max(dates.values()) < through:
        raise ValueError("CSV de eventos anterior ao recorte do catálogo")
    rounds = defaultdict(list)
    for row in rows(folder, "fight_stats"):
        if any(norm(n) in lookup for n in row["BOUT"].split(" vs. ")):
            rounds[row["EVENT"], row["BOUT"]].append(row)
    histories = defaultdict(list)
    seen = set()
    totals = defaultdict(Counter)
    for fight in rows(folder, "fight_results"):
        event, bout = fight["EVENT"], fight["BOUT"]
        if event not in dates or dates[event] > through or fight["URL"] in seen:
            continue
        names = [norm(n) for n in bout.split(" vs. ")]
        if len(set(names)) != 2 or len(names) != 2 or not any(n in lookup for n in names):
            continue
        last = int(fight["ROUND"])
        seconds = 300 * (last - 1) + time_s(fight["TIME"])
        if "5-" not in fight["TIME FORMAT"] or not seconds:
            continue
        pair = fight_stats(rounds.get((event, bout), []), names, last)
        if not pair:
            raise ValueError(f"Rounds incompletos em {event}, {bout}")
        seen.add(fight["URL"])
        # A decisão pode ser revertida meses depois. Só substituir o resultado
        # antigo se o UFC publicar a anulação nas fichas das duas pessoas.
        if all(any(r["data"] == dates[event] and r.get("metodo") == "Resultado anulado"
                   and r["res"] == "SR" and norm(r["rival"]) and norm(r["rival"]) in names[1 - i]
                   for r in roster.get(lookup.get(name), {}).get("ultimas", []))
               for i, name in enumerate(names)):
            fight = dict(fight, OUTCOME="NC/NC", METHOD="Overturned")
        for i, name in enumerate(names):
            key = lookup.get(name)
            if not key:
                continue
            if key in NAMESAKES:
                _, start, divisions = NAMESAKES[key]
                if dates[event] < start or fight["WEIGHTCLASS"].removesuffix(" Bout") not in divisions:
                    continue
            c = totals[key]
            c.update(pair[name])
            c["s"] += seconds
            outcome = fight["OUTCOME"].split("/")[i]
            c[outcome] += 1
            method = fight["METHOD"]
            if method.startswith("TKO"):
                method = "KO/TKO"
            elif method.startswith("Decision"):
                method = "DEC"
            else:
                method = {"Submission": "FIN", "Overturned": "Revertida",
                          "Could Not Continue": "Interrupção", "DQ": "Desclassificação"}.get(method, method)
            code = {"KO/TKO": "ko", "FIN": "sub", "DEC": "dec"}.get(method)
            if outcome in ("W", "L") and code:
                c[code + "_" + outcome.lower()] += 1
            status = {"W": "V", "L": "D", "D": "E", "NC": "N"}[outcome]
            rival_name = bout.split(" vs. ")[1 - i].strip()
            histories[key].append([dates[event], status, rival_name, method, last, fight["TIME"]])
            rival = pair[names[1 - i]]
            for prop in ("SIG.STR.", "SIG.STR._att", "TD", "TD_att", "kd"):
                c["opp_" + prop] += rival[prop]
    if not histories or max(max(history)[0] for history in histories.values()) != through:
        raise ValueError("Os resultados não cobrem a última data do catálogo")
    return totals, histories


def sample(c, history):
    """Contrato de ufc_sample.json. Histórico em ordem crescente, no máximo cinco lutas."""
    recent = sorted(history)[-5:]
    result = dict(ctrl=c["ctrl"], s=c["s"], n=len(history), leg=c["LEG"], leg_att=c["LEG_att"],
                  sub=c["sub"], last=recent[-1][0], recent=recent, form="".join(row[1] for row in recent))
    for prefix in ("", "opp_"):
        for name, prop in (("SIG.STR.", "sig"), ("SIG.STR._att", "sig_att"),
                           ("TD", "td"), ("TD_att", "td_att"), ("kd", "kd")):
            result[prefix + prop] = c[prefix + name]
    for code in ("ko_w", "ko_l", "dec_w", "dec_l", "sub_w", "sub_l"):
        if c[code]:
            result[code] = c[code]
    return result


def summarize(c):
    record = [c[k] for k in ("W", "L", "D", "NC")]
    n = sum(record)
    s = c["s"]
    sig, att, td, attempts = c["SIG.STR."], c["SIG.STR._att"], c["TD"], c["TD_att"]
    minutes, seconds = divmod(round(s / n), 60)
    result = dict(lutas=n, segundos=s, cartel_ufc=record, golpes=[sig, att], quedas=[td, attempts],
                  posicao=[c[k] for k in ZONES[:3]], alvo=[c[k] for k in ZONES[3:]],
                  kd=c["kd"], sub=c["sub"], media=f"{minutes}:{seconds:02d}",
                  slpm=round(sig * 60 / s, 2), sapm=round(c["opp_SIG.STR."] * 60 / s, 2),
                  td15=round(td * 900 / s, 2), sub15=round(c["sub"] * 900 / s, 2))
    if not c["no_ctrl"] and 0 <= c["ctrl"] <= s:
        result["controle"] = c["ctrl"]
    if att:
        result["precisao"] = round(sig * 100 / att)
    if attempts:
        result["prec_queda"] = round(td * 100 / attempts)
    for name, prop in (("SIG.STR.", "defesa"), ("TD", "def_queda")):
        thrown = c["opp_" + name + "_att"]
        if thrown:
            result[prop] = round(100 * (thrown - c["opp_" + name]) / thrown)
    return result


def linked_measures():
    limits = {d["id"]: d["limit_kg"] for d in read("mma")["divisions"]}
    result = {}
    with Path(__file__).with_name("medidas_reais.tsv").open(encoding="utf-8", newline="") as src:
        for row in csv.DictReader(src, delimiter="\t"):
            if row["liga"] == "UFC":
                result[slug(row["atleta"])] = row, limits[row["divisao"]]
    return result


def add_measures(profile, row, limit):
    values = measurements(row, profile, limit)
    for prop, value in values.items():
        name = "peso" if prop == "peso_ficha" else prop
        if prop == "peso_ficha" and row["divisao"] != "M120" and name in profile:
            continue
        if name not in profile or prop == "peso_ficha":
            profile[name] = value
            if row["fonte_" + prop] == "Tapology":
                profile["fonte"] = "https://www.tapology.com/fightcenter/fighters/" + row["ficha_tapology"]


def build(html, folder):
    source, scout = read("ufc_ativos"), read("scout")
    roster = source["atletas"] | source["convidados"]
    day = date.fromisoformat(source["consulta"])
    if scout["through"] > source["consulta"]:
        raise ValueError("Data de consulta anterior ao recorte de estatísticas")
    ids, lookup = identities(folder, roster, scout["athletes"])
    totals, histories = aggregate(folder, lookup, scout["through"], roster)
    linked = linked_measures()
    samples = {}
    pages = dict(entries())
    profiles = {}
    for key, row in roster.items():
        page = pages.get(key, GUEST_PAGES.get(key, key))
        body = (html / (page + ".html")).read_text(encoding="utf-8")
        uid = ids[key]
        # A entrada tott de Tyrell Fortune está em nome de outra pessoa.
        athlete = scout["athletes"].get(uid, {}) if key != "tyrell-fortune" else {}
        result = bio(body, key, row, athlete, day)
        result["ufcstats"] = uid
        if key in linked:
            add_measures(result, *linked[key])
        if key in totals:
            # Admitir diferença de um dia entre o fuso local e o evento.
            first = date.fromisoformat(min(histories[key])[0])
            if "estreia" in result and (date.fromisoformat(result["estreia"]) - first).days > 1:
                del result["estreia"]
            counts, history = totals[key], histories[key]
            samples[uid] = sample(counts, history)
            result.update(summarize(counts))
            if result["lutas"] != len(history) or "controle" not in result:
                raise ValueError("Duração ou contagem incompatível " + key)
            if "cartel" in result and any(a > b for a, b in zip(result["cartel_ufc"], result["cartel"])):
                print("Cartel incompatível", key, result["cartel"], result["cartel_ufc"])
                del result["cartel"]
                result.pop("vitorias", None)
            observed = [counts[k] for k in ("ko_w", "dec_w", "sub_w")]
            if "vitorias" in result and any(a > b for a, b in zip(observed, result["vitorias"])):
                del result["vitorias"]
        profiles[key] = result
    return {"consulta": source["consulta"], "ate": scout["through"], "fonte": SITE, "ufcstats": STATS,
            "espelho": scout["source"], "atletas": profiles}, samples


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("html", type=Path)
    cli.add_argument("csv", type=Path)
    cli.add_argument("saida", type=Path)
    cli.add_argument("--amostra", type=Path)
    args = cli.parse_args()
    payload, samples = build(args.html, args.csv)
    report = Counter(k for row in payload["atletas"].values() for k in row)
    print(report)
    args.saida.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    if args.amostra:
        lines = [f'\t"{uid}": ' + json.dumps(row, sort_keys=True) for uid, row in sorted(samples.items())]
        args.amostra.write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf-8")
