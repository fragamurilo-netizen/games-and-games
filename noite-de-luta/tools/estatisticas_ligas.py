"""Gera o recorte de MMA da PFL e do ONE a partir das páginas oficiais.

Requer Python 3.10+ e lxml. Exemplo a partir da raiz do jogo:
python3 tools/estatisticas_ligas.py --cache /tmp/ligas --saida /tmp/ligas.json

Arquive o cache com a data da consulta para reproduzir o recorte offline.
A coleta não altera elencos, fotos nem arquivos de carreira. No ONE, a
categoria é a da luta de MMA mais recente e o cartel se restringe à liga.
"""
import argparse
from collections import Counter
from datetime import date, datetime, timezone
from decimal import Decimal, ROUND_HALF_UP
import gzip
import json
from pathlib import Path
import re
import time
from urllib.request import urlopen

from lxml import html

from ufc_ativos import WORLD, slug

PFL = "https://pflmma.com/all-fighter/"
ONE = "https://www.onefc.com/athletes/"
EVENTS = "https://www.onefc.com/events/"
COUNTRIES = {
    "Australia": "Austrália", "Belarus": "Belarus", "Brazil": "Brasil", "Canada": "Canadá",
    "China": "China", "France": "França", "India": "Índia", "Iran": "Irã", "Italy": "Itália",
    "Japan": "Japão", "Kazakhstan": "Cazaquistão", "Kyrgyzstan": "Quirguistão", "Mongolia": "Mongólia",
    "Myanmar [Burma]": "Mianmar", "Philippines": "Filipinas", "Russia": "Rússia", "Senegal": "Senegal",
    "Singapore": "Singapura", "South Africa": "África do Sul", "South Korea": "Coreia do Sul",
    "Switzerland": "Suíça", "Thailand": "Tailândia", "Turkey": "Turquia",
    "United States": "Estados Unidos", "Vietnam": "Vietnã",
}
DIVISIONS = {
    "Atomweight": "Átomo", "Strawweight": "Palha", "Flyweight": "Mosca",
    "Bantamweight": "Galo", "Featherweight": "Pena", "Lightweight": "Leve",
    "Welterweight": "Meio-médio", "Middleweight": "Médio", "Light Heavyweight": "Meio-pesado",
    "Heavyweight": "Pesado", "Openweight": "Absoluto",
}


class Pages:
    def __init__(self, path, offline):
        self.path = path
        self.offline = offline
        self.path.mkdir(parents=True, exist_ok=True)

    def __call__(self, url):
        leaf = url.rstrip("/").split("/")[-1]
        if re.fullmatch(re.escape(ONE) + r"[a-z0-9-]+/matchups/page/[0-9]+/", url):
            name = f"page-{url.split('/')[-5]}-{leaf}"
        elif re.fullmatch(re.escape(EVENTS) + r"[a-z0-9-]+/", url):
            name = "event-" + leaf
        elif re.fullmatch(re.escape(ONE) + r"[a-z0-9-]+/", url):
            name = "one-" + leaf
        elif re.fullmatch(re.escape(PFL) + r"[a-z0-9-]+", url):
            name = "pfl-" + leaf
        else:
            raise ValueError(f"URL inesperada {url}")
        path = self.path / (name + ".html.gz")
        if not path.exists() and not self.offline:
            time.sleep(1.5)
            with urlopen(url, timeout=25) as response:
                data = response.read()
            path.write_bytes(gzip.compress(data))
        return html.fromstring(gzip.decompress(path.read_bytes()).decode("utf-8"))


def text(el):
    return " ".join(el.text_content().split())


def cm(inches):
    return int((Decimal(inches) * Decimal("2.54")).quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def pfl_record(p, label):
    value = p.xpath(f'//h4/text()[contains(., "{label} Record:")]')[0].strip()
    match = re.fullmatch(label + r" Record: (\d+)-(\d+)(?:-(\d+))?(?:, (\d+) NC)?", value)
    if not match:
        raise ValueError(value)
    return list(map(int, match.groups("0")))


def pfl(pages, athlete, division):
    source = PFL + athlete["pfl"]
    p = pages(source)
    name = text(p.find(".//title")).split("|")[0].strip()
    if name != (athlete["nome"] + " " + athlete["sobrenome"]).strip():
        raise ValueError(f"Atleta não confere em {source}")
    info = {text(b.find("h4")): text(b.find("h3"))
            for b in p.xpath('//div[contains(@class,"fighter-info-box") and h3 and h4]')}
    dob = re.search(r'"birthDate":\s*"(\d{4}-\d\d-\d\d)T', p.xpath('//script[@type="application/ld+json"]/text()')[0])
    ft, inches = re.findall(r"\d+", info["HEIGHT"])
    profile = {
        "nome": name, "fonte": source, "liga": "PFL", "modalidade": "MMA", "categoria": division,
        "cartel": pfl_record(p, "Career"), "idade": int(info["AGE"]),
        "altura": cm(int(ft) * 12 + int(inches)), "peso": round(float(info["WEIGHT"]) * 0.45359237, 1),
    }
    if dob:
        profile["nascimento"] = date.fromisoformat(dob[1]).isoformat()
    league = pfl_record(p, "PFL")
    if all(x <= y for x, y in zip(league, profile["cartel"])):
        profile["cartel_liga"] = league
    else:
        print("Cartel da PFL incompatível com o profissional, omitido", source)
    for label, field in (("ARM REACH", "envergadura"), ("LEG REACH", "perna")):
        if info.get(label):
            profile[field] = cm(info[label].rstrip('"'))
    for label, field in (("FIGHT CAMP", "equipe"), ("FIGHTING OUT OF", "cidade")):
        values = p.xpath(f'//h4[contains(text(),"{label}")]/span/text()')
        if values:
            item = values[0].strip().replace(" ,", ",").replace(",One ", ", One ")
            if field == "cidade":
                item = item.split("today: ")[-1].split(",")[0].strip()
                if item.isupper():
                    item = item.title()
            if item:
                profile[field] = item
    return profile


def one_category(pages, event, source):
    card = pages(event)
    titles = card.xpath('//div[starts-with(@class,"event-matchup") and .//a[@href=$fighter]]/div[@class="title"]',
                        fighter=source)
    if len(titles) != 1:
        raise ValueError(f"Atleta ambíguo em {event} ({source})")
    title = text(titles[0])
    division = title.split(" MMA")[0].removeprefix("Interim ")
    if " MMA" not in title:
        raise ValueError(f"Verifique a modalidade em {event}")
    if division.endswith(" LBS"):
        return f"Casado · {division[:-4].replace('.', ',')} lb"
    return DIVISIONS[division]


def one_bouts(pages, first, source):
    p, rows = first, []
    visited = {source}
    while True:
        rows.extend(p.xpath('//tr[@class="is-data-row"]'))
        nxt = p.xpath('//a[contains(@href,"/matchups/") and @rel="next"]/@href')
        if not nxt:
            break
        if not nxt[0].startswith(source + "matchups/") or nxt[0] in visited or len(visited) > 50:
            raise ValueError(f"Paginação em {source}")
        visited.add(nxt[0])
        p = pages(nxt[0])
    stats = {text(a): text(a.getnext()) for a in first.xpath(
        '//div[@class="simple-stats-list"]/div[@class="attr"]/div[@class="title"]')}
    if len(rows) != int(stats["Total Bouts"]):
        raise ValueError(f"Histórico parcial em {source}")
    mma = []
    seen = set()
    for row in rows:
        cells = {td.get("class", "").split(" ")[0]: td for td in row.xpath("./td")}
        if text(cells["sport"]) != "MMA":
            continue
        timestamp = int(cells["date"].get("data-timestamp"))
        event = cells["event"].find("a").get("href")
        opponent = cells["opponent"].find("a").get("href")
        if (event, opponent) in seen:
            raise ValueError(f"Luta repetida em {source}")
        seen.add((event, opponent))
        result = text(cells["result"].find("div"))
        method = cells["method"].text.strip()
        mma.append((timestamp, event, result, method, text(cells["round"])))
    return sorted(mma)


def one(pages, page, key, as_of):
    p = pages(ONE + page + "/")
    source = p.xpath('//link[@rel="canonical"]/@href')[0]
    name = " ".join(re.sub("“[^”]+”", "", text(p.find(".//h1"))).split())
    if slug(name) != key or not re.fullmatch(re.escape(ONE) + r"[a-z0-9-]+/", source):
        raise ValueError(f"Confira o nome de {name} em {source}")
    attrs = {text(el.find("h5")): text(el.find("div")) for el in p.xpath('//div[@class="attr" and h5 and div]')}
    bouts = one_bouts(pages, p, source)
    if not bouts or datetime.fromtimestamp(bouts[-1][0], timezone.utc).date() > as_of:
        raise ValueError(f"Confira datas e modalidade em {source}")
    event = bouts[-1][1]
    record, wins, times = [0, 0, 0, 0], [0, 0, 0], []
    for _, _, result, method, clock in bouts:
        record[["WIN", "LOSS", "DRAW", "No Contest NC"].index(result)] += 1
        if result == "WIN":
            if method in ("TKO", "Knockout"):
                wins[0] += 1
            elif method.endswith(" Decision"):
                wins[1] += 1
            elif method == "Submission":
                wins[2] += 1
        elapsed = re.fullmatch(r"R([1-5]) \(([0-5]):([0-5]\d)\)", clock)
        if elapsed:
            rd, minutes, seconds = map(int, elapsed.groups())
            times.append((rd - 1) * 300 + minutes * 60 + seconds)
    profile = {
        "nome": name, "fonte": source, "liga": "ONE", "modalidade": "MMA", "escopo": "ONE",
        "cartel": record, "categoria": one_category(pages, event, source), "fonte_categoria": event,
        "pais": " / ".join(COUNTRIES[c] for c in attrs["Country"].split(" / ")),
        "idade": int(attrs["Age"].split()[0]), "altura": int(attrs["Height"].split()[-2]),
        "estreia": datetime.fromtimestamp(bouts[0][0], timezone.utc).date().isoformat(),
    }
    if attrs.get("Team"):
        profile["equipe"] = attrs["Team"]
    # A tripla de métodos não comporta vitórias por desclassificação.
    if sum(wins) == record[0]:
        profile["vitorias"] = wins
    if len(times) == len(bouts):
        seconds = round(sum(times) / len(times))
        profile["media"] = f"{seconds // 60}:{seconds % 60:02d}"
    return profile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument("--saida", type=Path, required=True)
    parser.add_argument("--offline", action="store_true")
    parser.add_argument("--consulta", type=date.fromisoformat, default=date.today())
    args = parser.parse_args()
    pages = Pages(args.cache, args.offline)
    roster = json.loads((WORLD / "mundo_real.json").read_text(encoding="utf-8"))
    divisions = {x["id"]: x["name"] for x in json.loads((WORLD / "mma.json").read_text(encoding="utf-8"))["divisions"]}
    profiles = [pfl(pages, x, divisions[div]) for div, fighters in roster["categorias"].items() for x in fighters if x.get("pfl")]
    # Catálogo histórico de fotos do ONE. Uma ficha não implica contrato vigente.
    aliases = json.loads((WORLD / "fotos_paginas.json").read_text(encoding="utf-8"))["one"]
    names = json.loads((WORLD / "fotos_one.json").read_text(encoding="utf-8"))
    for page, key in sorted((aliases.get(k, k), k) for k in names):
        profiles.append(one(pages, page, key, args.consulta))
    athletes = {slug(x["nome"]): x for x in profiles}
    if len(athletes) != len(profiles) or not names or len(profiles) == len(names):
        raise ValueError("Confira nomes repetidos")
    print(Counter(x["liga"] for x in profiles))
    for league in ("PFL", "ONE"):
        print(league, Counter(k for x in profiles if x["liga"] == league for k in x))
    data = {"consulta": args.consulta.isoformat(), "atletas": athletes}
    args.saida.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
