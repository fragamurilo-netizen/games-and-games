"""Atualiza o recorte esportivo do UFC a partir de páginas locais, sem rede.

Em PASTA, use a ficha HTML brasileira de cada atleta e card como <slug>.html.
A opção --listar imprime as URLs para conferência. A opção --gravar exige
cobertura de todas as fichas e rejeita erros de identidade e de classificação.

    python3 tools/ufc_ativos.py --listar
    python3 tools/ufc_ativos.py PASTA --consulta 2026-12-15 --gravar

A página geral do UFC inclui atletas sem atividade mesmo com o filtro
status:23. Só o campo Status da biografia individual é usado para essa decisão.
"""
import argparse
from collections import Counter
from datetime import date, datetime
import html
import json
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
WORLD = ROOT / "data/world"
SITE = "https://www.ufc.com.br/athlete/"
EVENT_SITE = "https://www.ufc.com.br/event/"
SOURCE = (ROOT / "scripts/generation/real_photos.gd").read_text(encoding="utf-8")

# Atletas dos cards recentes e futuros que ainda não têm ficha em mundo_real.
# A divisão e o status vêm da biografia. A bandeira vem da apresentação no evento.
GUESTS = {
    "christopher-alvidrez", "cody-garbrandt", "cristian-perez", "ezra-elliot",
    "jeongyeong-lee", "jorge-masvidal", "louis-lee-scott", "mike-perry",
    "piero-guaylupo", "ramiro-jimenez", "roman-puga", "sean-clancy-jr",
    "smilla-sundell", "taner-trembley", "trent-miller",
}
GUEST_PAGES = {"cristian-perez": "cristian-perez-gonzalez"}
EVENTS = (
    "ufc-fight-night-october-17-2026", "ufc-fight-night-october-31-2026",
    "ufc-fight-night-january-16-2027", "ufc-fight-night-january-23-2027",
    "ufc-336", "ufc-fight-night-february-06-2027", "ufc-fight-night-february-13-2027", "ufc-337",
)
COUNTRIES = {
    "Estados Unidos": "USA", "England": "ENG", "Scotland": "SCO", "Peru": "PER",
    "México": "MEX", "Suécia": "SWE", "Coreia do Sul": "KOR",
}


def table(key):
    return json.loads(re.search(r"const " + key + r" := ({[^}]+})", SOURCE)[1])


# A chave tem de ser a mesma do jogo, inclusive para letras como ł e ø.
ACCENTS = str.maketrans(table("ACCENTS"))
PAGES = table("PAGES") | json.loads((WORLD / "fotos_paginas.json").read_text(encoding="utf-8"))["ufc"]
HEADINGS = table("HEADINGS")
HOMONYMS = table("HOMONYMS")
STATUS = {"Ativo": "ativo", "Não está lutando": "inativo", "Aposentado": "aposentado"}
DIVS = {
    "peso-pesado": "M120", "peso-meio-pesado": "M93", "peso-medio": "M84",
    "peso-meio-medio": "M77", "peso-leve": "M70", "peso-pena": "M66",
    "peso-galo": "M61", "peso-mosca": "M57",
    "peso-galo-feminino": "F61", "peso-mosca-feminino": "F57",
    "peso-palha-feminino": "F52",
}
METHODS = {
    "dq": "Desclassificação", "dec": "Decisão", "overturned": "Resultado anulado",
    "decision - unanimous": "Decisão unânime", "decision - split": "Decisão dividida",
    "decision - majority": "Decisão majoritária", "tko - doctor's stoppage": "Interrupção médica",
    "submission": "Finalização", "submissão": "Finalização", "fin": "Finalização",
    "could not continue": "Sem condições de continuar",
}
RESULTS = {"win": "V", "loss": "D", "draw": "E", "no contest": "SR"}


def slug(text):
    plain = re.sub("[^a-z0-9 -]", "", text.lower().translate(ACCENTS))
    return re.sub("[- ]+", "-", plain).strip("-")


# O arquivo de inativos do UFC continua apontando para a mesma pessoa
# depois que ela assina com a PFL. Não duplicar a ficha na carreira.
FORMER_UFC = {"daniel-marcos", "viviane-araujo"}


def entries():
    data = json.loads((WORLD / "mundo_real.json").read_text(encoding="utf-8"))
    seen = set()
    for group in data["categorias"].values():
        for fighter in group:
            if "pfl" in fighter and fighter["pfl"] not in FORMER_UFC:
                continue
            key = slug(fighter["nome"] + " " + fighter["sobrenome"])
            page = fighter.get("ufc") or PAGES.get(key, key)
            if key in seen or not re.fullmatch("[a-z0-9-]+", page):
                raise ValueError("Identificador inválido ou duplicado " + key)
            seen.add(key)
            yield key, page


def field(pattern, source):
    hit = re.search(pattern, source, re.S)
    return clean(hit[1]) if hit else ""


def clean(text):
    return " ".join(html.unescape(re.sub("<[^>]+>", " ", text)).split())


def fight_date(s):
    try:
        return datetime.strptime(s, "%d.%m.%y").date()
    except ValueError:
        return None


def history(body, canonical, as_of):
    rows = []
    for card in re.findall(r'<article class="c-card-event--athlete-results">(.*?)</article>', body, re.S):
        day = fight_date(field(r'athlete-results__date">([^<]+)', card))
        if not day or day > as_of:
            continue
        corners = dict(re.findall(r'athlete-results__(red|blue)-image ([^"]*)"', card))
        headline = re.search(r'athlete-results__headline">(.*?)</h3>', card, re.S)
        if not headline:
            continue
        pair = re.findall(r'/athlete/([^"]+)">([^<]+)</a>', headline[1])
        if len(pair) != 2 or sum(k == canonical for k, _ in pair) != 1:
            continue
        side = int(pair[1][0] == canonical)
        result = corners.get(("red", "blue")[side])
        # Fichas antigas às vezes não informam o resultado. Não adivinhar.
        if result not in RESULTS:
            continue
        labels = dict(re.findall(r'athlete-results__result-label">([^<]+)</div>\s*'
                                 r'<div class="c-card-event--athlete-results__result-text">([^<]+)', card))
        method = clean(labels.get("Método", ""))
        row = {"data": day.isoformat(), "rival": clean(pair[1-side][1]), "res": RESULTS[result]}
        if method:
            row["metodo"] = METHODS.get(method.lower(), method)
        if labels.get("Round", "").isdigit():
            row["round"] = int(labels["Round"])
        if row not in rows:
            rows.append(row)
    return sorted(rows, key=lambda row: row["data"], reverse=True)[:3]


def upcoming(body, as_of):
    node = re.search(r'<article class="c-card-event--athlete-fight c-card-event--upcoming">(.*?)</article>', body, re.S)
    if not node:
        return None
    card = node[1]
    day = fight_date(field(r'athlete-fight__date">([^<]+)', card))
    matchup = field(r'athlete-fight__headline">(.*?)</h3>', card)
    event = field(r'href="(?:https://www.ufc.com.br)?/event/([a-z0-9-]+)[#"]', card)
    if day and day > as_of and " vs " in matchup and event:
        return {"data": day.isoformat(), "luta": matchup, "evento": event}
    return None


def parse(body, key, as_of):
    name = field(r'class="hero-profile__name">([^<]+)', body)
    canonical = field(r'<link rel="canonical" href="https://www.ufc.com.br/athlete/([a-z0-9-]+)"', body)
    if not canonical or slug(name) not in {key, HEADINGS.get(key)}:
        raise ValueError("Nome ou URL divergente " + name + " / " + canonical)
    if key in HOMONYMS and HOMONYMS[key] not in body:
        raise ValueError("Homônimo")
    bio = field(r'c-bio__label">Status</div>\s*<div class="c-bio__text">([^<]+)', body)
    div = field(r'hero-profile__division-title">([^<]+)', body)
    record = field(r'hero-profile__division-body">(\d+-\d+-\d+)\(', body)
    if bio not in STATUS or not record:
        raise ValueError("Status ou cartel ausente " + bio)
    row = {"status": STATUS[bio], "div": DIVS[slug(div).removesuffix("-categoria")],
           "cartel": record, "ufc": canonical, "nome": name, "ultimas": history(body, canonical, as_of)}
    # O UFC publica o cartel e cada resultado separadamente. Não corrigir um
    # deles por inferência se as últimas lutas contradisserem esses totais.
    recent = Counter(fight["res"] for fight in row["ultimas"])
    if any(recent[result] > int(total) for result, total in zip("VDE", record.split("-"))):
        row["cartel_divergente"] = True
    if fight := upcoming(body, as_of):
        row["proxima"] = fight
    return row


def guest_details(body):
    bio = {name: clean(value) for name, value in re.findall(
        r'c-bio__label">([^<]+)</div>\s*<div class="c-bio__text">(.*?)</div>', body, re.S)}
    details = {"apelido": field(r'hero-profile__nickname">([^<]+)', body).strip('"')}
    if bio.get("Idade", "").isdigit():
        details["idade"] = int(bio["Idade"])
    for label, prop in (("Altura", "altura"), ("Envergadura", "envergadura")):
        if re.fullmatch(r"\d+(\.\d+)?", bio.get(label, "")):
            inches = float(bio[label])
            if 45 <= inches <= 100:
                details[prop] = round(inches * 2.54)
    return details


def apply_events(folder, athletes, guests, as_of):
    # O card às vezes anuncia os confrontos antes das duas biografias.
    lookup = {alias: row for key, row in (athletes | guests).items() for alias in (key, row["ufc"])}
    # O link internacional deste card usa a transliteração da página japonesa.
    if "gilbert-urbina" in lookup:
        lookup["kiruhato-uruhina"] = lookup["gilbert-urbina"]
    guest_urls = {row["ufc"] for row in guests.values()}
    for event in EVENTS:
        body = (folder / (event + ".html")).read_text(encoding="utf-8")
        day = fight_date(field(r'data-format="d.m.y / H:i T">\s*(\d\d\.\d\d\.\d\d)', body))
        cards = body.split('<div class="c-listing-fight"')[1:]
        if not day or not cards or f'rel="canonical" href="{EVENT_SITE}{event}"' not in body:
            raise ValueError("Card inválido " + event)
        for position, card in enumerate(cards):
            pair = list(dict.fromkeys(re.findall(r'href="https://www.ufc.com.br/athlete/([^"]+)">', card)))
            flags = re.findall(r'c-listing-fight__country-text">([^<]+)', card)
            if len(pair) != 2:
                continue
            if len(flags) == 2:
                for key, flag in zip(pair, flags):
                    if key in lookup and lookup[key]["ufc"] in guest_urls and flag in COUNTRIES:
                        lookup[key]["pais"] = COUNTRIES[flag]
            if day <= as_of or any(k not in lookup for k in pair):
                continue
            # O HTML repete alguns nomes para duas larguras de tela. Os perfis
            # identificam os cantos mesmo se dois atletas tiverem o mesmo sobrenome.
            sides = [lookup[key] for key in pair]
            division = field(r'c-listing-fight__class-text">([^<]+)', card)
            title = "interino" if "Interino" in division else ("linear" if "Cinturão" in division else "")
            title_text = next((row["proxima"]["luta"] for row in sides
                               if row.get("proxima", {}).get("evento") == event), "")
            if not title_text:
                title_text = " vs ".join(re.sub(r" (Jr\.?|II|III|IV)$", "", row["nome"]).split()[-1]
                                         for row in sides)
            for side, athlete in enumerate(sides):
                if athlete.get("proxima", {}).get("data", day.isoformat()) < day.isoformat():
                    continue
                athlete["proxima"] = {"data": day.isoformat(), "luta": title_text, "evento": event,
                                       "ordem": position, "canto": side, "titulo": title,
                                       "rival": sides[1 - side]["ufc"]}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("pasta", type=Path, nargs="?")
    cli.add_argument("--consulta", type=date.fromisoformat)
    cli.add_argument("--listar", action="store_true")
    cli.add_argument("--gravar", action="store_true")
    args = cli.parse_args()
    pages = dict(entries())
    extra_pages = {key: GUEST_PAGES.get(key, key) for key in sorted(GUESTS - pages.keys())}
    if args.listar:
        for page in (pages | extra_pages).values():
            print(SITE + page)
        for event in EVENTS:
            print(EVENT_SITE + event)
        return
    if not args.pasta or not args.consulta:
        cli.error("Informe a pasta de fichas e --consulta AAAA-MM-DD.")
    athletes, canonical = {}, set()
    for key, page in (pages | extra_pages).items():
        try:
            body = (args.pasta / (page + ".html")).read_text(encoding="utf-8")
            row = parse(body, key, args.consulta)
            if key in extra_pages:
                row.update(guest_details(body))
            if row["ufc"] in canonical:
                raise ValueError("URL duplicada")
            canonical.add(row["ufc"])
            athletes[key] = row
        except (OSError, ValueError, KeyError) as error:
            print(key, error)
            athletes[key] = {"status": "incerto"}
    summary = Counter(row["status"] for row in athletes.values())
    print(len(athletes), "atletas", summary)
    if summary["incerto"]:
        raise SystemExit("Revise os casos incertos antes de gravar.")
    guests = {key: athletes.pop(key) for key in extra_pages}
    apply_events(args.pasta, athletes, guests, args.consulta)
    profiles = {row["ufc"]: row for row in (athletes | guests).values()}
    for key, row in profiles.items():
        if "proxima" not in row:
            continue
        fight = row["proxima"]
        rival = profiles.get(fight.get("rival"), {}).get("proxima", {})
        if rival.get("rival") != key or rival.get("evento") != fight["evento"] or rival["data"] != fight["data"]:
            raise ValueError("Confronto sem correspondência no card " + key)
    print(len(guests), "convidados")
    print(sum("proxima" in row for row in (athletes | guests).values()), "agendados")
    if args.gravar:
        data = {"consulta": args.consulta.isoformat(), "fonte": SITE, "fonte_eventos": EVENT_SITE,
                "atletas": athletes, "convidados": guests}
        text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        (WORLD / "ufc_ativos.json").write_text(text + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
