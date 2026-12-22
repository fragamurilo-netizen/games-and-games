"""Recompõe o arquivo de MMA na raiz do jogo, sem rede.

python3 tools/arquivo_mma.py PASTA PASTA_DOS_CSVS_UFCSTATS
Na pasta, salvar cada perfil profissional em <nome>-<id>.html, usando o
último trecho da URL do Sherdog. O JSON guarda as chaves das fontes.
"""
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path
import json
import re
import sys
import unicodedata

from lxml.html import fromstring
from lutas_ligas import method_of
from lutas_ufc import division_of, title_kind
from ufc_sample import rows

DATA = Path(__file__).resolve().parents[1] / "data/world"


# Grafias publicadas no Sherdog que diferem das do UFCStats.
ALIASES = {"Alexey Oleynik": "Aleksei Oleinik", "Mark O. Madsen": "Mark Madsen", "Steven Ray": "Stevie Ray"}


def norm(s):
    return re.sub("[^a-z0-9]", "", unicodedata.normalize("NFKD", s.lower().replace("ø", "o")))


def read(name):
    return json.loads((DATA / (name + ".json")).read_text(encoding="utf-8"))


def text(node, query):
    return " ".join(" ".join(node.xpath(query)).split())


def parse(path, people, by_dob, scout):
    root = fromstring(path.read_text(encoding="utf-8"))
    name = text(root, '//h1//span[@class="fn"]/text()')
    date = text(root, '//*[@itemprop="birthDate"]/text()')
    if not date or not name or norm(path.stem.rsplit("-", 1)[0]) != norm(name):
        return
    born = datetime.strptime(date, "%b %d, %Y").date().isoformat()
    # Nome de luta e ano de nascimento da lenda. Não fundir homônimos.
    official = ALIASES.get(name, name)
    ids = people[norm(official), born[:4]]
    if len(ids) == 1:
        history = ids[0]
    elif name not in ("Tim Sylvia", "Alan Jouban"):
        return
    else:
        # As fontes divergem sobre o ano. Abaixo exigimos duas lutas
        # coincidentes, mesmo mês e dia de nascimento e o ID da ficha.
        history = ""
    table = root.xpath('//div[contains(@class,"fight_history")]//table')
    if not table or "FIGHT HISTORY - PRO" not in path.read_text(encoding="utf-8"):
        return
    fights = []
    for row in table[0].xpath('.//tr[td]'):
        cells = row.xpath('./td')
        if len(cells) != 6:
            continue
        outcome = text(cells[0], './/span/text()').lower()
        if outcome not in ("win", "loss", "draw", "nc"):
            continue
        who = text(cells[1], './a//text()')
        opponent = text(cells[1], './a/@href').rsplit("-", 1)[-1]
        event = text(cells[2], './a//text()')
        day = datetime.strptime(text(cells[2], './span/text()'), "%b / %d / %Y").date().isoformat()
        if who == "Unknown Fighter":
            who, key = "Adversário não identificado", ""
        elif opponent.isdigit():
            key = "s:" + opponent
        else:
            return
        if not who or not event or day > "2026-12-19":
            return
        method = text(cells[3], './b/text()')
        result, code, label = method_of(dict(win='W', loss='L', draw='D', nc='N')[outcome], method)
        if method.startswith("TKO (Submission to"):
            code, label = "TKO", "nocaute técnico"
        elif method.startswith(("Disqualification", "DQ")):
            code, label = "DQ", "desclassificação"
        elif method == "Decision":
            code, label = "DEC", "decisão"
        rnd, clock = (x.text_content().strip() for x in cells[4:])
        fights.append([day, result, who, code, label, int(rnd) if rnd.isdigit() else 0, clock, event, 0, key])
    if not fights:
        return
    totals = Counter(x[1] for x in fights)
    for key, outcome in (("win", "V"), ("lose", "D"), ("draws", "E")):
        score = root.xpath('//div[contains(@class,"winloses '+key+'")]/span[last()]/text()')
        if score and int(score[0]) != totals[outcome]:
            return
    fights.reverse()
    # Para cruzar as fontes, exigir data completa, nome e ao menos uma luta em comum.
    uids = by_dob[norm(official), born]
    record = dict(name=official, history=history, born=born, path=path.stem, fights=fights)
    conflicts = {"Alexey-Oleynik-2027", "Gleison-Tibau-5993", "Forrest-Griffin-3526", "Gray-Maynard-15835",
                 "Ian-McCall-5001", "Tyron-Woodley-42605"}
    if not history or path.stem in conflicts:
        verified = {"Forrest-Griffin-3526": ("griffin", "fcffee71cff5530e"),
                    "Gray-Maynard-15835": ("arquivo_gray_maynard", "7d96bc577e5178b2"),
                    "Ian-McCall-5001": ("arquivo_ian_mccall", "701e057d63c124d9"),
                    "Tyron-Woodley-42605": ("woodley", "effd9de9937996f8"),
                    "Tim-Sylvia-1061": ("sylvia", "2a542ee8a8b83559"),
                    "Alan-Jouban-65878": ("arquivo_alan_jouban", "cf65d56b0755ed3b"),
                    "Gleison-Tibau-5993": ("arquivo_gleison_tibau", "75e5fec9f72910ef"),
                    "Alexey-Oleynik-2027": ("arquivo_aleksei_oleinik", "98c23cb6da5b3352")}
        history, uid = verified[path.stem]
        sample = scout[uid]
        assert norm(sample["name"]) == norm(official)
        assert sample["dob"][5:] == born[5:] if not record["history"] else sample["dob"][:4] == born[:4]
        assert history in people[norm(official), sample["dob"][:4]]
        dated = {(x[0], norm(x[2])) for x in sample["recent"]}
        assert sum((x[0], norm(x[2])) in dated for x in fights) >= 2
        record.update(history=history, uid=uid, birth_conflict=True)
    if len(uids) == 1:
        matches = {(x[0], norm(x[2])): x for x in scout[uids[0]].get("recent", [])}
        if any((f[0], norm(f[2])) in matches for f in fights):
            record["uid"] = uids[0]
        # Perfis sem súmula no UFCStats. A referência é curada e exige
        # nome e data completos iguais, sem transformar homônimos em aliases.
        lookup = {"Brennan-Ward-41566": "67cd6495280b0a57", "Fedor-Emelianenko-1500": "b8da6f5c80ae2d15",
                  "Oleg-Taktarov-47": "1dc56b59cb28425d", "Satoshi-Ishii-41887": "c8a49ff2acb6f3c5"}
        if not matches and lookup.get(path.stem) == uids[0]:
            record["uid"] = uids[0]
    return record


def ufc_titles(folder):
    # Só marcar cinturões quando data, adversário e lutador coincidirem.
    dates = {r["EVENT"].strip(): datetime.strptime(r["DATE"], "%B %d, %Y").date().isoformat()
             for r in rows(folder, "event_details") if r["DATE"]}
    out = {}
    for row in rows(folder, "fight_results"):
        date = dates.get(row["EVENT"].strip())
        names = [s.strip() for s in row["BOUT"].split(" vs. ")]
        if not date or len(names) != 2:
            continue
        kind = title_kind(row["WEIGHTCLASS"], date, names)
        if kind:
            out[date, frozenset(map(norm, names))] = kind, division_of(row["WEIGHTCLASS"])
    return out


def opponent_links(records, scout):
    # O nome sozinho não constitui identidade. Para cada adversário,
    # procure a mesma luta na perspectiva inversa com a mesma data.
    candidates = defaultdict(set)
    inverse = {"V": "D", "D": "V", "E": "E", "SR": "N"}
    by_match = defaultdict(set)
    for uid, sample in scout.items():
        for b in sample.get("recent", []):
            by_match[norm(sample["name"]), b[0], b[1], norm(b[2])].add(uid)
    owners = {v.get("uid") for v in records.values()}
    for profile in records.values():
        for b in profile["fights"]:
            if not b[9] or b[9] in records:
                continue
            for uid in by_match[norm(b[2]), b[0], inverse[b[1]], norm(profile["name"])]:
                if uid not in owners:
                    candidates[b[9]].add(uid)
    links = {key: next(iter(values)) for key, values in candidates.items() if len(values) == 1}
    count = Counter(links.values())
    return {key: uid for key, uid in sorted(links.items()) if count[uid] == 1}


def build(folder, csv_folder):
    titles = ufc_titles(csv_folder)
    people, by_dob = defaultdict(list), defaultdict(list)
    scout = read("scout")["athletes"]
    for key, person in read("historia_real")["lendas"].items():
        if not person.get("ativo"):
            people[norm(person["n"] + person["s"]), str(person["nasc"][0])].append(key)
    for uid, row in scout.items():
        if row.get("dob"):
            by_dob[norm(row["name"]), row["dob"]].append(uid)
    records, seen = {}, set()
    for path in sorted(folder.glob("*.html")):
        person = parse(path, people, by_dob, scout)
        if person is None:
            continue
        key = "s:" + path.stem.rsplit("-", 1)[-1]
        assert person["history"] not in seen and key not in records
        seen.add(person["history"])
        for bout in person["fights"]:
            match = titles.get((bout[0], frozenset([norm(person["name"]), norm(bout[2])])))
            if match and bout[7].startswith("UFC"):
                bout[8] = match[0]
                bout.append(match[1])
        records[key] = person
    assert len(records["s:1356"]["fights"]) == 46 and len(records["s:4112"]["fights"]) == 49
    links = opponent_links(records, scout)
    data = {"source": "https://www.sherdog.com/fighter/", "checked": "2026-12-19", "athletes": records, "links": links}
    print(len(links), "adversários com confronto cruzado")
    (DATA / "arquivo_mma.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(len(records), "perfis", sum(len(r["fights"]) for r in records.values()), "linhas", sum("uid" in r for r in records.values()), "IDs UFCStats")


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]))
