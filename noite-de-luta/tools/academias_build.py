#!/usr/bin/env python3
"""Reúne vínculos por perfil e entradas explícitas do elenco. Nenhum sorteio ou merge por sobrenome."""

import argparse
from collections import Counter
import hashlib
import html
import json
from pathlib import Path
import re
import unicodedata

ROOT = Path(__file__).resolve().parents[1]
WORLD = ROOT / "data/world"
HIST = ROOT / "tools/academias_historicas.json"
OUTPUT = WORLD / "academias_reais.json"


def read(name):
    return json.loads((WORLD / (name + ".json")).read_bytes())


def encode(data):
    return json.dumps(data, ensure_ascii=False, separators=(",", ":"), sort_keys=True) + "\n"


def fold(value):
    return "".join(c.lower() for c in unicodedata.normalize("NFKD", value) if c.isalnum())


def extract(folder):
    # A página vinculada no arquivo conserva as associações, sem distinguir o ano de cada passagem.
    catalog = read("arquivo_mma")
    affiliations = {}
    for key, person in catalog["athletes"].items():
        p = Path(folder) / (person["path"] + ".html")
        text = p.read_text(encoding="utf-8")
        assert str(person["path"]).endswith("-" + key[2:]), key
        tags = re.findall(r'<a class="association"[^>]*>(.*?)</a>', text, flags=re.S)
        teams = [html.unescape(re.sub("<[^>]+>", "", s)).strip() for s in tags]
        affiliations[key] = list(dict.fromkeys(t for t in teams if t not in ("N/A", "", "None")))
    HIST.write_text(
        json.dumps(affiliations, ensure_ascii=False, sort_keys=True, indent=2) + "\n", encoding="utf-8"
    )


# Mantém filiais explicitamente identificadas em registros separados.
ALIASES = {
    "Fighting Nerds": ["The Fighting Nerds"],
    "American Top Team": ["American Top Team ATT Coconut Creek, FL", "American Top Team HQ", "ATT"],
    "American Kickboxing Academy": ["AKA (American Kickboxing Academy) San Jose", "AKA"],
    "Jackson Wink MMA": ["Jackson Wink MMA Academy", "Jackson-Wink MMA", "Jackson Wink MMA Academy - NM"],
    "MMA Lab": ["The MMA Lab", "MMA LAB - Glendale, AZ"],
    "MMA Factory": ["MMA Factory - Paris, France"],
    "Syndicate MMA": ["Syndicate MMA - Las Vegas, NV"],
    "Team Alpha Male": ["Team Alpha Male (Urijah Faber's Ultimate Fitness)"],
    "Xtreme Couture": ["Xtreme Couture - Las Vegas, NV"],
    "Teixeira MMA & Fitness": ["Teixeira MMA & Fitness-Bethel, CT"],
    "Freestyle MMA": ["Freestyle Fighting Gym"],
    "Kill Cliff FC": ["Kill cliff florida", "Sanford MMA", "Hard Knocks 365"],
    "Serra-Longo Fight Team": ["Team Serra/Longo", "Serra-Longo - Long Island, NY", "Serra-Longo"],
    "Longo-Weidman MMA": ["LAW MMA"],
    "Tiger Muay Thai": ["Tiger Muay Thai - Phuket, Thailand"],
    "Bangtao Muay Thai & MMA": ["BangTao MMA", "Bangtao Muay Thai and MMA"],
    "Elevation Fight Team": ["Team Elevation", "Elevation Fight Team - Denver, CO"],
    "MMA Masters": ["MMA Masters - Miami, FL"],
    "Entram Gym": ["Entram"],
    "Next Generation MMA": ["Next Generation MMA Liverpool"],
    "Great Britain Top Team": ["GB Top Team", "Geat Britian Top Team"],
    "Factory X": ["Factory X - Englewood, CO", "FactoryX Muay Thai"],
    "Eagles MMA": ["Eagles MMA Team"],
    "Kings MMA": ["Kings MMA - Huntington Beach, CA"],
    "Tristar Gym": ["Tristar Gym - Montreal"],
    "Nova União": ["Nova Uniao - Rio de Janeiro", "Nova Uniáo"],
    "Lobo Gym": ["Lobo Gym MMA"],
    "Jetsaam Gym": ["Jetsaam Gym Brno"],
    "Roufusport": ["Roufusport MMA Academy"],
    "Miller Brothers MMA": ["Miller Brothers MMA- Sparta, NJ"],
    "Evolução Thai": ["Evolucao Thai - Curitiba"],
    "Main Street Boxing & Muay Thai": ["Main Street Boxing and Muay Thai"],
    "Team Bodyshop MMA": ["Team Bodyshop"],
    "Krazy Bee": ["KRAZY BEE- TOKYO, JAPAN"],
    "Fedor Team": ["FedorTeam"],
    "Abdulmanap Nurmagomedov MMA School": [
        "Abdulmanap Nurmagomedov School",
        "Abdulmanap Nurmagomedov Martial Arts School",
    ],
    "UFC Performance Institute Shanghai": ["UFC PI Shanghai"],
    "Gile Ribeiro Team": ["Gile Ribeiro - Curitiba, Brazil"],
    "District Training Zone": ["District training zone (Paris )"],
    "Korean Top Team": ["Korean Top Team - Seoul, South Korea"],
    "Next Edge Academy": ["Next Edge Academy, Sioux Falls"],
    "Rising Tide Academy": ["Rising Tide Academy in Finksburg, Maryland"],
    "Sik-Jitsu Mixed Martial Arts": ["Sik-Jitsu Spokane, WA"],
    "The Q MMA": ["The Q", "Q MMA"],
}
DUALS = {
    "4oz Fight Club, Aztlan Boxing": ["4oz Fight Club", "Aztlan Boxing"],
    "ABJJ + Gracie Barra Alaska": ["ABJJ", "Gracie Barra Alaska"],
    "American Top Team, Grappling Kraków": ["American Top Team", "Grappling Kraków"],
    "Cobra Team, The Q MMA": ["Cobra Team", "The Q MMA"],
    "MMA Performance Center, Fight Industrie": ["MMA Performance Center", "Fight Industrie"],
    "Porrada Training Center/Uprising MMA": ["Porrada Training Center", "Uprising MMA"],
    "Syndicate MMA and Tiger Muay Thai": ["Syndicate MMA", "Tiger Muay Thai"],
    "The Fight Centre & City Kickboxing": ["The Fight Centre", "City Kickboxing"],
    "Patenaude Martial Arts, Kill Cliff FC": ["Patenaude Martial Arts", "Kill Cliff FC"],
    "Roufusport, (Mikwaukee, WI) & Chicago Fight Team (Chicago, IL)": ["Roufusport", "Chicago Fight Team"],
    "KC Fight Base, Liverpool Combat Academy, The MMA Academy": [
        "KC Fight Base",
        "Liverpool Combat Academy",
        "The MMA Academy",
    ],
    "Porrada, Phuket Fight Club, Spitfire": ["Porrada", "Phuket Fight Club", "Spitfire"],
    "Ricardo Almeida BJJ & Nick Catone MMA": ["Ricardo Almeida BJJ", "Nick Catone MMA"],
    "Xtreme Couture, One Kicks Gym": ["Xtreme Couture", "One Kicks Gym"],
    "Elevate MMA/Gracie Barra": ["Elevate MMA", "Gracie Barra"],
    "Simple Man Martial Arts, Ambush Muay Thai": ["Simple Man Martial Arts", "Ambush Muay Thai"],
    "MMA BCN Team, Levium Armorum Menorca": ["MMA BCN Team", "Levium Armorum Menorca"],
}
SITES = {
    "Bangtao Muay Thai & MMA": ("THA", "Phuket", "https://www.bangtaomuaythai.com/"),
    "Tiger Muay Thai": ("THA", "Phuket", "https://www.tigermuaythai.com/"),
    "SBG Ireland": ("IRL", "Dublin", "https://www.sbgireland.com/"),
    "Evolve MMA": ("SGP", "Singapura", "https://evolve-mma.com/"),
    "Soma Fight Club": ("IDN", "Canggu", "https://www.somafightclub.com/"),
}
LOCATIONS = {
    "Fight Ready - Scottsdale, AZ": ("USA", "Scottsdale"),
    "El Nino Training Center - San Francisco, CA": ("USA", "San Francisco"),
    "FIT NHB Albuquerque, NM": ("USA", "Albuquerque"),
    "Fight Club No1 - Moscow, Russia": ("RUS", "Moscou"),
    "Millennia MMA - Rancho Cucamonga, CA": ("USA", "Rancho Cucamonga"),
    "Mjölnir, Reykjavik Iceland": ("ISL", "Reykjavík"),
    "PMA, Padstow NSW, Australia": ("AUS", "Padstow"),
    "XLR8 Traning Centre, Epping, Victoria, Australia": ("AUS", "Epping"),
    "Ankos MMA - Zabikowska 66, Lubon": ("POL", "Luboń"),
    "Ankos MMA - Zapaśniczy 67, Warszawa": ("POL", "Varsóvia"),
    "Tiger Muay Thai": ("THA", "Phuket"),
    "MMA Masters": ("USA", "Miami"),
    "Korean Top Team": ("KOR", "Seul"),
    "Krazy Bee": ("JPN", "Tóquio"),
    "Nova União": ("BRA", "Rio de Janeiro"),
    "Evolução Thai": ("BRA", "Curitiba"),
    "Gile Ribeiro Team": ("BRA", "Curitiba"),
    "Miller Brothers MMA": ("USA", "Sparta"),
    "District Training Zone": ("FRA", "Paris"),
    "UFC Performance Institute Shanghai": ("CHN", "Xangai"),
    "UFC Performance Institute Mexico City": ("MEX", "Cidade do México"),
    "Next Edge Academy": ("USA", "Sioux Falls"),
    "Rising Tide Academy": ("USA", "Finksburg"),
    "Sik-Jitsu Mixed Martial Arts": ("USA", "Spokane"),
    "Team Nogueira Dubai": ("UAE", "Dubai"),
    "SBG Manchester": ("ENG", "Manchester"),
    "MMA Academy Liverpool": ("ENG", "Liverpool"),
    "Team Kaobon Wigan": ("ENG", "Wigan"),
    "Spitfire Gym Berlin": ("GER", "Berlim"),
    "London Shootfighters": ("ENG", "Londres"),
}


def mirror_of(name, assigned):
    # Vocabulário de clubes fictícios. A sequência só depende da chave da academia.
    starts = "Amber Silver Copper Lunar Beacon Flint Onyx Ivory Granite Pacific Coastal Aurora Ocean Northern Autumn Winter Highland Royal Scarlet Summit Titan Crimson Indigo Iron Golden Blue Storm Thunder White".split()
    ends = "Vale Wolf Fox Mountain Raven Cliff Harbor Bay River Grove Hill Gate Hawk Moon Eagle Shore Star Peak Point Crown Mill Dawn Forge Tiger Shield Rock Ridge Lake City".split()
    types = [
        "MMA",
        "Combat Club",
        "Fight Academy",
        "Athletics",
        "Fight Lab",
        "Gym",
        "Academy",
        "Fight Team",
    ]
    for n in range(256):
        h = hashlib.sha256((name + str(n)).encode()).digest()
        alias = f"{starts[h[0] % len(starts)]} {ends[h[1] % len(ends)]} {types[h[2] % len(types)]}"
        if alias not in assigned:
            return alias
    raise ValueError(name)


def build():
    rosters = read("mundo_real")
    league = read("lutas_ligas")
    profiles = read("perfis_ufc")
    ufc = {v["ufcstats"]: v for v in profiles["atletas"].values() if v["ufcstats"]}
    orgs = read("perfis_ligas")
    other = {fold(p["nome"]): p for p in orgs["atletas"].values()}
    archive = read("arquivo_mma")
    catalog = read("catalogo_verificado")
    hist = read("historia_real")["lendas"]
    old = json.loads(HIST.read_bytes())
    assert old.keys() == archive["athletes"].keys()
    mirror = read("espelho")["academias"]
    assigned = set(mirror.values())
    canon = {}
    teams = {}
    locations = dict(LOCATIONS)
    locations.update({key: pair[:2] for key, pair in SITES.items()})
    for k, r in rosters["academias"].items():
        locations[k] = (r["pais"], r["cidade"])
    for k, r in catalog["teams"].items():
        if r.get("verified") and "revisar" not in r.get("city", "") and r["name"] != "Freestyle MMA":
            locations[r["name"]] = (r["nation"], r["city"])
    for k, variants in ALIASES.items():
        for label in [k] + variants:
            canon[fold(label)] = k
    for k in locations:
        canon.setdefault(fold(k), k)

    def team(label):
        label = " ".join(label.split())
        name = canon.setdefault(fold(label), label)
        if name not in teams:
            nation, city = locations.get(name, ("", ""))
            alt = mirror.get(name) or mirror_of(name, assigned)
            assigned.add(alt)
            teams[name] = dict(
                name=name,
                nation=nation,
                city=city,
                mirror=alt,
                members=[],
                site=SITES.get(name, ("", "", ""))[2],
            )
        return teams[name]

    def add(person, label, kind, source, url, date):
        labels = DUALS.get(label, label.split(" / "))
        for i, name in enumerate(labels):
            if name in ("", "N/A", "Unknown", "None"):
                continue
            row = team(name)
            key = row["name"]
            rel = "associada" if i and kind == "base" else kind
            if key.startswith("UFC Performance Institute") and rel == "base":
                rel = "camp"
            if any(item["refs"] == person["refs"] for item in row["members"]):
                continue
            row["members"].append(dict(person, gym=key, kind=rel, source=source, url=url, date=date))

    # A equipe do perfil do Sherdog (`atletas_refino.json`), para quem nenhuma outra fonte cobre: só
    # academias já conhecidas aqui ou que reúnem ao menos dois atletas do elenco.
    fine = read("atletas_refino")
    solo = Counter(canon.get(fold(r["eq"]), r["eq"]) for r in fine.values() if r.get("eq"))
    base = {}
    pending = []
    curated = {
        u: p for p in catalog["athletes"].values() if p.get("verified") for u in p["match_ids"]["ufcstats"]
    }
    for roster in [rosters, read("elenco_regional")]:
        for group in roster["categorias"].values():
            for e in group:
                first, last = e["nome"], e["sobrenome"]
                name = (first + " " + last).strip()
                uid = e.get("ufcstats", "")
                key = e.get("chave_ligas", first + "|" + last)
                assert key not in base, key
                ll = league.get(key, {})
                year = e.get("nascimento") or int(ll.get("nasc", "0")[:4] or 0)
                refs = (["u:" + uid] if uid else []) + (["l:" + key] if ll else []) + ["r:" + key]
                p = dict(name=name, first=first, last=last, year=year, ufcstats=uid, refs=refs, history="")
                base[key] = p
                c = curated.get(uid, {})
                if c.get("affiliations"):
                    continue
                profile = ufc.get(uid, {})
                alt = other.get(fold(name), {}) if not uid else {}
                # Um homônimo da ONE precisa de sua própria identidade externa.
                if key.startswith("one:") or (
                    alt.get("nascimento") and year and str(year) != str(alt["nascimento"])[:4]
                ):
                    alt = {}
                legacy = e.get("academia")
                if profile.get("equipe") and profile["equipe"] not in ("Blackzilians - Boca Raton, FL",):
                    label = profile["equipe"]
                    if legacy == "Chute Boxe Diego Lima" and label == "Chute Boxe":
                        label = legacy
                    add(p, label, "base", "UFC", profiles["fonte"] + profile["ufc"], profiles["consulta"])
                elif alt.get("equipe"):
                    add(p, alt["equipe"], "base", alt["liga"], alt["fonte"], orgs["consulta"])
                elif ll.get("equipe"):
                    if ll.get("sherdog"):
                        source, url = "Sherdog", "https://www.sherdog.com/fighter/" + ll["sherdog"]
                    else:
                        source, url = "ESPN", "https://www.espn.com/mma/fighter/history/_/id/" + ll["espn"]
                    add(p, ll["equipe"], "base", source, url, "2026-12-19")
                elif legacy:
                    add(p, legacy, "base", "Elenco original", "", "2026-12-19")
                elif fine.get(uid or key, {}).get("eq"):
                    pending.append((p, fine[uid or key]))
    for p, r in pending:
        label = canon.get(fold(r["eq"]), r["eq"])
        if (label in teams or solo[label] >= 2) and len(label) <= 34 and fold(label) not in ("independent", "none", "unattached"):
            add(p, label, "base", "Sherdog", "https://www.sherdog.com/fighter/x-" + r["s"], "2026-12-21")

    # No catálogo editorial uma passagem de camp não substitui o vínculo atual.
    for k, facts in catalog["athletes"].items():
        if not facts.get("verified") or not facts.get("affiliations"):
            continue
        ids = facts["match_ids"]
        person = next((p for p in base.values() if p["ufcstats"] in ids["ufcstats"]), None)
        if not person:
            history = next(iter(ids["history"]), "")
            first, _, last = facts["name"].partition(" ")
            if history:
                first, last = hist[history]["n"], hist[history]["s"]
            person = dict(
                name=facts["name"],
                first=first,
                last=last,
                year=facts["born"],
                ufcstats="",
                history=history,
                refs=["h:" + history] if history else ["c:" + k],
            )
        for a in facts["affiliations"]:
            if a["kind"] == "camp":
                kind = "camp"
            elif a["kind"] == "equipe" and a["status"] in ("atual_no_recorte", "atual_no_perfil"):
                kind = "base"
            else:
                kind = "historia"
            evidence = catalog["sources"][a["sources"][0]]
            add(
                person,
                catalog["teams"][a["team"]]["name"],
                kind,
                evidence["publisher"],
                evidence["url"],
                a["observed_at"],
            )

    for key, labels in old.items():
        ref = archive["athletes"][key]
        token = ref["history"]
        record = hist[token]
        name = (record["n"] + " " + record["s"]).strip()
        person = dict(
            name=name,
            first=record["n"],
            last=record["s"],
            year=record["nasc"][0],
            ufcstats="",
            history=token,
            refs=["h:" + token],
        )
        for label in labels:
            add(person, label, "historia", "Sherdog", archive["source"] + ref["path"], archive["checked"])

    links = [m for t in teams.values() for m in t["members"]]
    assert all(m["url"].startswith("https://") or m["source"] == "Elenco original" for m in links)
    assert len(set(t["mirror"] for t in teams.values())) == len(teams), "Colisão no espelho"
    assert not set(teams).intersection(t["mirror"] for t in teams.values())
    starts = [m for m in links if m["kind"] == "base"]
    assert len({m["refs"][0] for m in starts}) == len(starts)
    nerds = {m["name"]: m["kind"] for m in teams["Fighting Nerds"]["members"]}
    assert nerds["Caio Borralho"] == nerds["Carlos Prates"] == nerds["Jean Silva"] == "base"
    assert nerds["Maurício Ruffy"] == "historia"
    for row in teams.values():
        row["members"].sort(key=lambda m: (m["kind"] != "base", m["name"]))
    print(len(teams), "academias", len(links), "vínculos", Counter(m["kind"] for m in links))
    print("Bases por fonte", Counter(m["source"] for m in starts))
    print("Fighting Nerds", nerds)
    legacy = set(rosters["academias"])
    legacy.update(item["equipe"].split(" / ")[0].strip() for item in league.values() if item.get("equipe"))
    return dict(checked="2026-12-19", teams=teams, legacy=sorted(legacy))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--sherdog", help="Pasta de perfis históricos já baixados")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.sherdog:
        if args.check:
            parser.error("Não reextrair ao conferir")
        extract(args.sherdog)
    data = encode(build())
    if args.check:
        assert data == OUTPUT.read_text(encoding="utf-8"), OUTPUT
    else:
        OUTPUT.write_text(data, encoding="utf-8")
