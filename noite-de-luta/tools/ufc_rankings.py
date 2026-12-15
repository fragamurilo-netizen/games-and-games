"""Atualiza somente o quadro de referência do UFC. Requer Python 3.10+ e lxml.

Na raiz do jogo, salve o HTML de https://www.ufc.com.br/rankings em /tmp/br.html.
Execute python3 tools/ufc_rankings.py /tmp/br.html --consulta AAAA-MM-DD
Se passar --ingles /tmp/en.html, confere também os rankings de www.ufc.com.
O ano omitido no rodapé vem da data da consulta e do dia da semana publicado.
"""

import argparse
import json
import re
import unicodedata
from collections import defaultdict
from datetime import date, timedelta
from pathlib import Path

from lxml import html

WORLD = Path(__file__).resolve().parents[1] / "data/world"
SOURCE = "https://www.ufc.com.br/rankings"
EN = "https://www.ufc.com/rankings"
DIVISIONS = {
    "M57": ("Peso-mosca", "Flyweight"),
    "M61": ("Peso-galo", "Bantamweight"),
    "M66": ("Peso-pena", "Featherweight"),
    "M70": ("Peso-leve", "Lightweight"),
    "M77": ("Peso Meio-Médio", "Welterweight"),
    "M84": ("Peso-médio", "Middleweight"),
    "M93": ("Peso meio-pesado", "Light Heavyweight"),
    "M120": ("Peso-pesado", "Heavyweight"),
    "F52": ("Peso-palha feminino", "Women's Strawweight"),
    "F57": ("Peso-mosca feminino", "Women's Flyweight"),
    "F61": ("Peso-galo feminino", "Women's Bantamweight"),
    "M": ("Men's Pound-for-Pound", "Peso Por Peso Masculino"),
    "F": ("Women's Pound-for-Pound", "Peso Por Peso Feminino"),
}
ALIASES = {
    "abus-magomedov": "Abusupiyan Magomedov",
    "shara-magomedov": "Sharabutdin Magomedov",
    "mizuki": "Mizuki Inoue",
    "bia-mesquita": "Beatriz Mesquita",
}


def key(name):
    folded = unicodedata.normalize("NFKD", name.casefold().replace("ł", "l"))
    return re.sub("[^a-z0-9]", "", folded)


def roster():
    index = defaultdict(set)
    doc = json.loads((WORLD / "mundo_real.json").read_text(encoding="utf-8"))
    for people in doc["categorias"].values():
        for person in people:
            if person.get("pfl"):
                continue
            first, last = person["nome"], person["sobrenome"]
            for variant in (first + last, last + first, person.get("ufc")):
                if variant:
                    index[key(variant)].add(f"{first} {last}")
    return index


def text(node):
    return " ".join(node.text_content().split())


def published(root, group, retrieved):
    stamp, = root.xpath(f'//p[@data-rankings-footer="{group}"]')
    # A página brasileira também publica a data em inglês.
    day, month, num = re.search(r"updated: (\w+), (\w+)\.? (\d+)", text(stamp)).groups()
    months = "jan feb mar apr may jun jul aug sep oct nov dec".split()
    weekdays = "Monday Tuesday Wednesday Thursday Friday Saturday Sunday".split()
    when = date(retrieved.year, months.index(month[:3].lower()) + 1, int(num))
    if when > retrieved:
        when = when.replace(year=when.year - 1)
    if weekdays[when.weekday()] != day or retrieved - when > timedelta(days=60):
        raise ValueError(f"Revise a data da fonte {group} em {text(stamp)}")
    return when.isoformat()


def athlete(index, link, rank, change=""):
    _, separator, slug = link.get("href", "").partition("/athlete/")
    if not separator or not re.fullmatch("[a-z0-9-]+", slug):
        raise ValueError(link.get("href"))
    name = text(link)
    matches = index[key(name)] | index[key(slug)] | index[key(ALIASES.get(slug, ""))]
    if len(matches) > 1:
        raise ValueError(f"Mais de uma ficha para {name} ({slug})")
    entry = {"rank": rank, "nome": name, "ufc": slug, "ficha": next(iter(matches), ""), "delta": 0}
    if change == "NR":
        entry["novo"] = True
    elif change:
        move = re.fullmatch(r"(Subiu|Desceu|Rank increased by|Rank decreased by) (\d+)", change)
        if not move:
            raise ValueError(f"Variação desconhecida em {name}, {change}")
        entry["delta"] = int(move[2]) * (1 if move[1] in ("Subiu", "Rank increased by") else -1)
    return entry


def entries(index, table, p4p):
    rows = []
    if not p4p:
        # Nos dois quadros peso por peso o cabeçalho apenas repete o nº 1.
        for link in table.xpath(".//caption//h5/a"):
            label = text(link.getparent().getparent()).casefold()
            row = athlete(index, link, 0)
            if "interin" in label or "interim" in label:
                row["interino"] = True
            rows.append(row)
        if not rows and not re.search(r"\b(vag[ao]|vacant)\b", text(table.find("caption")), re.I):
            raise ValueError("Cabeçalho do título sem atleta nem indicação de vacância")
    last = 0
    for number, tr in enumerate(table.xpath(".//tbody/tr"), 1):
        rank_td, name_td, change_td = tr.xpath("./td")
        rank = int(text(rank_td))
        if not 1 <= rank <= 15 or rank not in (number, last):
            raise ValueError(f"Posição inesperada em {text(tr)}")
        last = rank
        link, = name_td.xpath(".//a")
        rows.append(athlete(index, link, rank, text(change_td)))
    if sum(r["rank"] > 0 for r in rows) < 15 or len({r["ufc"] for r in rows}) != len(rows):
        raise ValueError(f"Ranking incompleto ou repetido em {text(table.find('caption'))}")
    return rows


def read(path, retrieved, index):
    doc = html.fromstring(path.read_text(encoding="utf-8"))
    data = {"fonte": SOURCE, "consulta": retrieved.isoformat(), "p4p": {}, "meta": {}}
    labels = {key(t): k for k, names in DIVISIONS.items() for t in names}
    for group, view in (("media", "block_1"), ("meta", "meta_rankings")):
        section = data if group == "media" else data["meta"]
        section["publicacao"] = published(doc, group, retrieved)
        section["categorias"] = {}
        for table in doc.xpath(f'//div[contains(@class, "view-display-id-{view}")]//table'):
            title, = table.xpath(".//caption//h4")
            division = labels[key(title.text)]
            p4p = division in ("M", "F")
            dest = section["p4p" if p4p else "categorias"]
            if division in dest:
                raise ValueError(f"Categoria repetida {division} no ranking {group}")
            dest[division] = entries(index, table, p4p)
        if set(section["categorias"]) != set(DIVISIONS) - {"M", "F"}:
            raise ValueError(f"Faltam divisões em {group}")
    if set(data["p4p"]) != {"M", "F"}:
        raise ValueError("Falta ranking peso por peso")
    return data


def groups(data):
    return (data["categorias"], data["p4p"], data["meta"]["categorias"])


def position(row):
    return (row["rank"], row["ficha"] or key(row["nome"]), row["delta"],
            row.get("interino", False), row.get("novo", False))


def compare(data, other):
    if data["publicacao"] != other["publicacao"] or data["meta"]["publicacao"] != other["meta"]["publicacao"]:
        raise ValueError("As datas das duas versões divergem")
    # Em posições empatadas a ordem alfabética e até o slug variam por idioma.
    for a, b in zip(groups(data), groups(other)):
        for division, rows in a.items():
            if sorted(map(position, rows)) != sorted(map(position, b[division])):
                raise ValueError(f"Posições divergentes em {division}")
    data["conferencia"] = EN


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("br", type=Path)
    args.add_argument("--consulta", type=date.fromisoformat, required=True)
    args.add_argument("--ingles", type=Path)
    args.add_argument("--saida", type=Path, default=WORLD / "ufc_rankings.json")
    opts = args.parse_args()
    index = roster()
    data = read(opts.br, opts.consulta, index)
    if opts.ingles:
        compare(data, read(opts.ingles, opts.consulta, index))
    rows = [r for g in groups(data) for ls in g.values() for r in ls]
    missing = sorted({r["ufc"] for r in rows if not r["ficha"]})
    print("Fontes de mídia e Meta em", data["publicacao"], data["meta"]["publicacao"])
    print(len(rows), "posições,", len({r["ufc"] for r in rows}), "atletas. Sem ficha", missing)
    opts.saida.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
