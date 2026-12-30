#!/usr/bin/env python3
"""Coleta o cinema e a TV do mundo na Wikidata: gente, filmes, séries e prêmios. Só fatos, sem regra de jogo.

Cada consulta fica em build/cache; interromper e rodar de novo continua de onde parou. As etapas gravam em
build/coleta. O montar.py junta tudo em data/mundo.

  python3 tools/pipeline/coletar_mundo.py [etapa ...]     etapas: gente filmes series mais_gente premios notas extras titulos guardar (padrão: todas)
"""
import json, re, sys, time
from collections import defaultdict
from rede import RAIZ, Recusado, api, em_lotes, sparql

SAIDA = RAIZ / "build" / "coleta"
# Quantos atores por país (cidadania). O que não está aqui usa PADRAO. A soma global ainda pega todo nome muito conhecido.
COTAS = {"Q30": 2600, "Q145": 800, "Q668": 700, "Q155": 700, "Q884": 700, "Q17": 650, "Q142": 600, "Q38": 450, "Q183": 420, "Q29": 400,
         "Q148": 420, "Q8646": 160, "Q865": 160, "Q96": 300, "Q414": 280, "Q16": 420, "Q408": 300, "Q159": 320, "Q15180": 300, "Q36": 220,
         "Q43": 260, "Q34": 200, "Q35": 170, "Q20": 130, "Q33": 110, "Q55": 130, "Q31": 130, "Q27": 150, "Q45": 170, "Q79": 160, "Q794": 170,
         "Q801": 150, "Q1033": 150, "Q258": 130, "Q739": 130, "Q298": 120, "Q717": 90, "Q241": 70, "Q419": 70, "Q77": 70, "Q869": 140,
         "Q928": 160, "Q252": 160, "Q833": 70, "Q881": 70, "Q843": 130, "Q902": 90, "Q854": 60, "Q41": 120, "Q213": 120, "Q33946": 90,
         "Q28": 110, "Q218": 110, "Q403": 90, "Q36704": 90, "Q224": 70, "Q212": 120, "Q40": 120, "Q39": 90, "Q664": 100, "Q189": 60}
PADRAO = 45
EXTRA = ["Q34266", "Q7318", "Q41304", "Q43287", "Q16957", "Q713750", "Q12560", "Q129286", "Q174193", "Q161885", "Q28513", "Q188712", "Q13426199", "Q83286", "Q37024"]
ATUACAO = "wd:Q10800557 wd:Q33999 wd:Q10798782"
EQUIPE = {"diretor": ("Q2526255", "P57", 1900, 14, 30), "roteirista": ("Q28389", "P58", 1100, 14, 14), "compositor": ("Q1415090", "P86", 700, 9, 10),
          "fotografia": ("Q222344", "P344", 550, 7, 8), "montagem": ("Q7042855", "P1040", 350, 5, 6)}


def gravar(nome, d):
    SAIDA.mkdir(parents=True, exist_ok=True)
    (SAIDA / f"{nome}.json").write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"== {nome}: {len(d)}", flush=True)


def ler(nome):
    return json.loads((SAIDA / f"{nome}.json").read_text(encoding="utf-8"))


def paises():
    r = sparql("""SELECT ?c ?iso (SAMPLE(?a) AS ?pt) (SAMPLE(?b) AS ?en) WHERE { ?c wdt:P297 ?iso.
      OPTIONAL { ?c rdfs:label ?a FILTER(LANG(?a)="pt-br") } OPTIONAL { ?c rdfs:label ?b FILTER(LANG(?b)="pt") } } GROUP BY ?c ?iso""")
    return {l["c"]: {"iso": l["iso"], "nome": l.get("pt") or l.get("en", "")} for l in r}


def rotulos(ids, nome="rótulos"):
    fora = {}
    for l in em_lotes(sorted(ids), """SELECT ?p ?br ?pt ?en ?mul WHERE { VALUES ?p { $IDS } OPTIONAL { ?p rdfs:label ?br FILTER(LANG(?br)="pt-br") }
      OPTIONAL { ?p rdfs:label ?pt FILTER(LANG(?pt)="pt") } OPTIONAL { ?p rdfs:label ?en FILTER(LANG(?en)="en") } OPTIONAL { ?p rdfs:label ?mul FILTER(LANG(?mul)="mul") } }""", 350, nome):
        fora[l["p"]] = [l.get("br") or l.get("pt") or l.get("en") or l.get("mul") or "", l.get("en") or l.get("mul") or ""]
    return fora


def candidatos_pais(c, oficios, cota, minimo):
    """Os mais conhecidos de um país. País com muita gente estoura o tempo, então o corte de fama sobe aos poucos."""
    for corte in sorted({minimo, 12, 20, 30, 45}):
        if corte < minimo:
            continue
        try:
            return sparql(f"""SELECT ?p (MAX(?n) AS ?m) WHERE {{ VALUES ?o {{ {oficios} }} ?p wdt:P27 wd:{c}; wdt:P106 ?o; wikibase:sitelinks ?n.
              FILTER(?n >= {corte}) }} GROUP BY ?p ORDER BY DESC(?m) LIMIT {cota}""")
        except Recusado:
            continue
    print("  sem resposta para", c)
    return []


def fichas(papel, fama):
    """Tudo o que a Wikidata sabe de cada pessoa e que o jogo usa."""
    ids = sorted(papel, key=lambda q: (-fama[q], q))
    g = {q: {"id": q, "papeis": sorted(papel[q]), "n": fama[q]} for q in ids}
    for l in em_lotes(ids, """SELECT ?p (MIN(?d) AS ?nasc) (MAX(?m) AS ?morte) (SAMPLE(?s) AS ?sexo) (GROUP_CONCAT(DISTINCT ?c;separator="|") AS ?pais) (SAMPLE(?i) AS ?img)
      (MAX(?h) AS ?alt) (MAX(?k) AS ?peso) (COUNT(DISTINCT ?a) AS ?premios) (COUNT(DISTINCT ?b) AS ?ind) WHERE { VALUES ?p { $IDS }
      OPTIONAL { ?p wdt:P569 ?d } OPTIONAL { ?p wdt:P570 ?m } OPTIONAL { ?p wdt:P21 ?s } OPTIONAL { ?p wdt:P27 ?c } OPTIONAL { ?p wdt:P18 ?i }
      OPTIONAL { ?p p:P2048/psn:P2048/wikibase:quantityAmount ?h } OPTIONAL { ?p p:P2067/psn:P2067/wikibase:quantityAmount ?k }
      OPTIONAL { ?p wdt:P166 ?a } OPTIONAL { ?p wdt:P1411 ?b } } GROUP BY ?p""", 120, "fichas"):
        x = g[l["p"]]
        for k in ("nasc", "morte", "sexo", "pais", "img", "alt", "peso", "premios", "ind"):
            if l.get(k):
                x[k] = l[k]
    for l in em_lotes(ids, """SELECT ?p (SAMPLE(?lb) AS ?local) (SAMPLE(?lc) AS ?pl) (GROUP_CONCAT(DISTINCT ?li;separator="|") AS ?linguas) (SAMPLE(?ha) AS ?cabelo) (SAMPLE(?ey) AS ?olhos)
      (MIN(?ini) AS ?inicio) (SAMPLE(?im) AS ?imdb) WHERE { VALUES ?p { $IDS } OPTIONAL { ?p wdt:P19 ?l. OPTIONAL { ?l rdfs:label ?lb FILTER(LANG(?lb)="pt") } OPTIONAL { ?l wdt:P17/wdt:P297 ?lc } }
      OPTIONAL { ?p wdt:P1412/wdt:P218 ?li } OPTIONAL { ?p wdt:P1884 ?ha } OPTIONAL { ?p wdt:P1340 ?ey } OPTIONAL { ?p wdt:P2031 ?ini } OPTIONAL { ?p wdt:P345 ?im } } GROUP BY ?p""", 150, "origem"):
        x = g[l["p"]]
        for k in ("local", "pl", "linguas", "cabelo", "olhos", "inicio"):
            if l.get(k):
                x[k] = l[k]
    r = rotulos(ids, "nomes")
    for q in ids:
        g[q]["nome"], g[q]["nome_en"] = r.get(q, ["", ""])
    return g


def etapa_mais_gente(quantas=14000):
    """Quem trabalhou em muito filme e série conhecidos e ficou fora das listas por país (dublagem, coadjuvantes, técnicos)."""
    tem = {p["id"] for p in ler("gente")}
    peso, papel = defaultdict(float), defaultdict(set)
    campos = {"elenco": "ator", "dir": "diretor", "rot": "roteirista", "mus": "compositor", "foto": "fotografia", "mon": "montagem", "criador": "roteirista"}
    for nome in ("filmes", "series"):
        for f in ler(nome):
            for c, pp in campos.items():
                for q in f.get(c, []):
                    if q not in tem and q.startswith("Q"):
                        peso[q] += f["n"] ** 1.15 / max(1, len(f[c])) ** 0.35 * (1.0 if c in ("elenco", "dir") else 0.6)
                        papel[q].add(pp)
    ids = sorted(peso, key=lambda q: (-peso[q], q))[:quantas]
    fama = {}
    for l in em_lotes(ids, "SELECT ?p ?n WHERE { VALUES ?p { $IDS } ?p wdt:P31 wd:Q5; wikibase:sitelinks ?n }", 400, "gente extra"):
        fama[l["p"]] = int(l["n"])
    novos = fichas({q: papel[q] for q in fama}, fama)
    gravar("gente", ler("gente") + list(novos.values()))


def etapa_gente():
    ps = paises()
    lista = sorted(set(ps) | set(EXTRA) | set(COTAS))
    papel, fama = defaultdict(set), {}
    for i, c in enumerate(lista):
        for l in candidatos_pais(c, ATUACAO, COTAS.get(c, PADRAO), 5):
            papel[l["p"]].add("ator")
            fama[l["p"]] = int(l["m"])
        if i % 25 == 0:
            print(f"  países {i}/{len(lista)}: {len(papel)} pessoas", flush=True)
    for ini in list(range(1860, 1930, 10)) + list(range(1930, 2009, 4)):  # nomes muito conhecidos, de qualquer lugar
        fim = ini + (10 if ini < 1930 else 4)
        for corte in (27, 34, 45):
            try:
                for l in sparql(f"""SELECT DISTINCT ?p ?n WHERE {{ VALUES ?o {{ {ATUACAO} }} ?p wdt:P106 ?o; wikibase:sitelinks ?n; wdt:P569 ?d.
                  FILTER(?n >= {corte}) FILTER(?d >= "{ini}-01-01T00:00:00Z"^^xsd:dateTime && ?d < "{fim}-01-01T00:00:00Z"^^xsd:dateTime) }}"""):
                    papel[l["p"]].add("ator")
                    fama[l["p"]] = int(l["n"])
                break
            except Recusado:
                print("  tempo esgotado", ini, corte, flush=True)
    print("  atores candidatos:", len(papel), flush=True)
    for nome, (oc, _, total, minimo, quota) in EQUIPE.items():
        antes = sum(nome in v for v in papel.values())
        for corte in (minimo, minimo + 8, minimo + 20):
            try:
                for l in sparql(f"SELECT ?p ?n WHERE {{ ?p wdt:P106 wd:{oc}; wikibase:sitelinks ?n. FILTER(?n >= {corte}) }} ORDER BY DESC(?n) LIMIT {total}"):
                    papel[l["p"]].add(nome)
                    fama[l["p"]] = int(l["n"])
                break
            except Recusado:
                print("  tempo esgotado", nome, corte, flush=True)
        for c in lista:
            try:
                for l in sparql(f"SELECT ?p ?n WHERE {{ ?p wdt:P27 wd:{c}; wdt:P106 wd:{oc}; wikibase:sitelinks ?n. FILTER(?n >= 4) }} ORDER BY DESC(?n) LIMIT {quota * (6 if c in COTAS else 1)}"):
                    papel[l["p"]].add(nome)
                    fama[l["p"]] = int(l["n"])
            except Recusado:
                print("  tempo esgotado", nome, c)
        print(f"  {nome}: {sum(nome in v for v in papel.values()) - antes}", flush=True)
    gravar("paises", ps)
    gravar("gente", list(fichas(papel, fama).values()))



def obras(tipo, classe, minimo, anos):
    """Filmes ou séries por fatia de ano, com número de Wikipédias."""
    fora = {}
    prop = "wdt:P577" if tipo == "filmes" else "wdt:P580|wdt:P577|wdt:P571"
    for a, b in anos:
        for l in sparql(f"""SELECT ?f (MIN(YEAR(?d)) AS ?ano) (SAMPLE(?n) AS ?m) WHERE {{ VALUES ?t {{ {classe} }} ?f wdt:P31 ?t; wikibase:sitelinks ?n; {prop} ?d.
          FILTER(?n >= {minimo}) FILTER(YEAR(?d) >= {a} && YEAR(?d) <= {b}) }} GROUP BY ?f"""):
            ano, n = int(l["ano"]), int(l["m"])
            if l["f"] not in fora or ano < fora[l["f"]]["ano"]:
                fora[l["f"]] = {"id": l["f"], "ano": ano, "n": n}
        print(f"  {tipo} {a}-{b}: {len(fora)}", flush=True)
    return fora


def detalhes(fora, props, nome):
    ids = sorted(fora, key=lambda q: -fora[q]["n"])
    for campo, (molde, tam) in props.items():
        for l in em_lotes(ids, molde, tam, f"{nome} {campo}"):
            v = l.get("v")  # valor desconhecido na Wikidata volta sem o campo
            if v and v not in fora[l["f"]].setdefault(campo, []):
                fora[l["f"]][campo].append(v)
    r = rotulos(ids, nome + " títulos")
    for q in ids:
        fora[q]["t"], fora[q]["en"] = r.get(q, ["", ""])


def simples(p):
    return f"SELECT ?f ?v WHERE {{ VALUES ?f {{ $IDS }} ?f wdt:{p} ?v }}"


def etapa_filmes():
    anos = [(1888, 1915), (1916, 1925)] + [(a, a + 4) for a in range(1926, 1960, 5)] + [(a, a + 1) for a in range(1961, 1990, 2)] + [(a, a) for a in range(1991, 2027)]
    f = obras("filmes", "wd:Q11424 wd:Q202866 wd:Q24869 wd:Q506240", 8, anos)
    detalhes(f, PROPS_FILME, "filmes")
    gravar("filmes", list(f.values()))


PROPS_FILME = {"elenco": (simples("P161"), 130), "dir": (simples("P57"), 350), "rot": (simples("P58"), 300), "mus": (simples("P86"), 350), "foto": (simples("P344"), 350),
               "mon": (simples("P1040"), 350), "gen": (simples("P136"), 300), "pais": ("SELECT ?f ?v WHERE { VALUES ?f { $IDS } ?f wdt:P495/wdt:P297 ?v }", 300),
               "bil": ("SELECT ?f (MAX(?x) AS ?v) WHERE { VALUES ?f { $IDS } ?f p:P2142 ?s. ?s psv:P2142 ?q. ?q wikibase:quantityAmount ?x; wikibase:quantityUnit wd:Q4917 } GROUP BY ?f", 300),
               "custo": ("SELECT ?f (MAX(?x) AS ?v) WHERE { VALUES ?f { $IDS } ?f p:P2130 ?s. ?s psv:P2130 ?q. ?q wikibase:quantityAmount ?x; wikibase:quantityUnit wd:Q4917 } GROUP BY ?f", 300),
               "lin": ("SELECT ?f ?v WHERE { VALUES ?f { $IDS } ?f wdt:P364/wdt:P218 ?v }", 300),
               "dur": ("SELECT ?f (MAX(?x) AS ?v) WHERE { VALUES ?f { $IDS } ?f wdt:P2047 ?x } GROUP BY ?f", 350)}
# Cinemas que a régua mundial de fama deixava de fora: país -> número mínimo de Wikipédias.
MINIMO_PAIS = {"Q155": 2, "Q884": 4, "Q45": 4, "Q414": 5, "Q96": 5, "Q1033": 2, "Q33946": 4, "Q213": 5, "Q79": 4, "Q794": 5, "Q8646": 5, "Q1041": 2, "Q241": 3, "Q298": 4, "Q750": 2,
               "Q36": 6, "Q739": 4, "Q717": 4, "Q912": 2, "Q965": 2, "Q1025": 2, "Q916": 2, "Q1029": 2, "Q77": 3, "Q419": 4, "Q928": 5, "Q865": 5, "Q218": 6, "Q172579": 6, "Q15180": 7, "Q17": 7}
PAIS_ANTIGO = {"Q33946": "CS", "Q172579": "IT", "Q15180": "SU", "Q7318": "DE", "Q41304": "DE", "Q43287": "DE", "Q713750": "DE", "Q16957": "DD", "Q36704": "YU", "Q83286": "YU", "Q174193": "GB", "Q70972": "FR", "Q8646": "HK", "Q188712": "JP"}
CURTOS = {"Q24862", "Q17517379", "Q20667187", "Q581714", "Q220898", "Q18011172", "Q24865"}   # curtas e o que não é filme lançado


def etapa_mais_filmes():
    """Completa a etapa de filmes: animação japonesa, mudo e outras classes, cinemas nacionais menos traduzidos e a obra dos nomes dos movimentos."""
    fs = [f for f in ler("filmes") if not f.get("mais")]
    tem = {f["id"] for f in fs}
    novo = {}

    def junta(linhas, onde):
        for l in linhas:
            if l["f"] in tem or l["f"] in novo or not l.get("ano"):
                continue
            novo[l["f"]] = {"id": l["f"], "ano": int(l["ano"]), "n": int(l["m"]), "mais": 1}
        print(f"  {onde}: {len(novo)}", flush=True)
    corpo = "wdt:P577 ?d; wikibase:sitelinks ?n."
    fim = "} GROUP BY ?f"
    sub = [l["c"] for l in sparql("SELECT DISTINCT ?c WHERE { ?c wdt:P279* wd:Q11424 }") if l["c"] not in CURTOS and l["c"] not in ("Q11424", "Q202866", "Q24869", "Q506240", "Q93204")]
    print("  classes de filme:", len(sub), flush=True)
    for i in range(0, len(sub), 40):
        try:
            junta(sparql(f"SELECT ?f (MIN(YEAR(?d)) AS ?ano) (SAMPLE(?n) AS ?m) WHERE {{ VALUES ?t {{ {' '.join('wd:' + c for c in sub[i:i + 40])} }} ?f wdt:P31 ?t; {corpo} FILTER(?n >= 8) {fim}"), f"classes {i}")
        except Recusado:
            print("  sem resposta", i)
    for c, k in MINIMO_PAIS.items():
        try:
            junta(sparql(f"SELECT ?f (MIN(YEAR(?d)) AS ?ano) (SAMPLE(?n) AS ?m) WHERE {{ VALUES ?t {{ wd:Q11424 wd:Q202866 wd:Q24869 wd:Q20650540 }} ?f wdt:P495 wd:{c}; wdt:P31 ?t; {corpo} FILTER(?n >= {k} && ?n < 8) {fim}"), c)
        except Recusado:
            print("  sem resposta", c)
    nomes = sorted({n for x in json.loads((RAIZ / "data" / "movimentos.json").read_text(encoding="utf-8"))["movimentos"] for n in x["gente"]})
    for i in range(0, len(nomes), 40):
        v = " ".join(f'"{n}"@{l}' for n in nomes[i:i + 40] for l in ("en", "pt", "mul"))
        try:
            junta(sparql(f"SELECT ?f (MIN(YEAR(?d)) AS ?ano) (SAMPLE(?n) AS ?m) WHERE {{ VALUES ?nome {{ {v} }} ?p rdfs:label ?nome; wdt:P31 wd:Q5. ?f wdt:P57 ?p; wdt:P31 ?t; {corpo} FILTER(?n >= 2) FILTER(?t IN (wd:Q11424, wd:Q202866, wd:Q24869, wd:Q20650540, wd:Q93204)) {fim}"), f"movimentos {i}")
        except Recusado:
            print("  sem resposta", i)
    novo = {q: f for q, f in novo.items() if 1888 <= f["ano"] <= 2026}
    detalhes(novo, PROPS_FILME, "mais filmes")
    gravar("filmes", fs + list(novo.values()))


def etapa_pais_antigo():
    """Filme de país que mudou de nome (Tchecoslováquia, Reino da Itália) vinha sem país."""
    fs = ler("filmes")
    sem = [f["id"] for f in fs if not f.get("pais")]
    por = {f["id"]: f for f in fs}
    for l in em_lotes(sem, simples("P495"), 300, "países antigos"):
        i = PAIS_ANTIGO.get(l["v"])
        if i and i not in por[l["f"]].setdefault("pais", []):
            por[l["f"]]["pais"].append(i)
    print("  sem país:", len(sem), "->", sum(1 for f in fs if not f.get("pais")))
    gravar("filmes", fs)


def etapa_gente_dos_filmes(quantas=2600):
    """Direção e elenco dos filmes acrescentados que ainda não estão na base."""
    gente = [p for p in ler("gente") if not p.get("mais")]
    tem = {p["id"] for p in gente}
    peso, papel = defaultdict(float), defaultdict(set)
    campos = {"dir": "diretor", "elenco": "ator", "foto": "fotografia", "mus": "compositor", "rot": "roteirista"}
    for f in ler("filmes"):
        if not f.get("mais"):
            continue
        for c, pp in campos.items():
            for q in f.get(c, []):
                if q not in tem and q.startswith("Q"):
                    peso[q] += f["n"] ** 1.1 / max(1, len(f[c])) ** 0.4 * {"dir": 2.2, "elenco": 1.0}.get(c, 0.5) * (2.0 if "BR" in f.get("pais", []) else 1.0)
                    papel[q].add(pp)
    ids = sorted(peso, key=lambda q: (-peso[q], q))[:quantas]
    fama = {}
    for l in em_lotes(ids, "SELECT ?p ?n WHERE { VALUES ?p { $IDS } ?p wdt:P31 wd:Q5; wikibase:sitelinks ?n }", 400, "gente dos filmes"):
        fama[l["p"]] = int(l["n"])
    novos = fichas({q: papel[q] for q in fama}, fama)
    for x in novos.values():
        x["mais"] = 1
    gravar("gente", gente + list(novos.values()))


def etapa_series():
    anos = [(1936, 1969), (1970, 1984)] + [(a, a + 2) for a in range(1985, 2006, 3)] + [(a, a) for a in range(2006, 2027)]
    s = obras("series", "wd:Q5398426 wd:Q1259759 wd:Q23745 wd:Q526877 wd:Q63952888 wd:Q117467246", 6, anos)
    detalhes(s, {"elenco": (simples("P161"), 130), "dir": (simples("P57"), 300), "criador": (simples("P170"), 300), "gen": (simples("P136"), 300),
                 "pais": ("SELECT ?f ?v WHERE { VALUES ?f { $IDS } ?f wdt:P495/wdt:P297 ?v }", 300), "eps": (simples("P1113"), 300), "temp": (simples("P2437"), 300),
                 "fim": ("SELECT ?f (MAX(YEAR(?x)) AS ?v) WHERE { VALUES ?f { $IDS } ?f wdt:P582 ?x } GROUP BY ?f", 300),
                 "canal": ("SELECT ?f ?v WHERE { VALUES ?f { $IDS } ?f wdt:P449/rdfs:label ?v FILTER(LANG(?v)=\"en\") }", 200)}, "séries")
    gravar("series", list(s.values()))


# Prêmios reais que alimentam a galeria histórica. Pessoa ou filme, com ano e obra.
PREMIOS = {"oscar_filme": "Q102427", "oscar_direcao": "Q103360", "oscar_ator": "Q103916", "oscar_atriz": "Q103618", "oscar_ator_coad": "Q106291", "oscar_atriz_coad": "Q106301",
           "oscar_roteiro_orig": "Q41417", "oscar_roteiro_adap": "Q107258", "oscar_fotografia": "Q131520", "oscar_trilha": "Q488651", "oscar_internacional": "Q105304", "oscar_animacao": "Q106800",
           "cannes_palma": "Q179808", "veneza_leao": "Q209459", "berlim_urso": "Q154590", "globo_drama": "Q1011509", "bafta_filme": "Q139184", "cesar_filme": "Q24241",
           "david_filme": "Q768476", "globo_comedia": "Q670282",
           "oscar_montagem": "Q281939", "oscar_efeitos": "Q393686", "oscar_figurino": "Q277536", "oscar_arte": "Q277751",
           "emmy_drama": "Q989438", "emmy_ator_drama": "Q989439", "emmy_atriz_drama": "Q989445"}


def etapa_premios():
    fora = []
    for nome, q in PREMIOS.items():
        r = sparql(f"""SELECT ?x ?xl ?ano ?obra ?ol WHERE {{ ?x p:P166 ?s. ?s ps:P166 wd:{q}; pq:P585 ?d. BIND(YEAR(?d) AS ?ano) OPTIONAL {{ ?s pq:P1686 ?obra.
          OPTIONAL {{ ?obra rdfs:label ?o1 FILTER(LANG(?o1)="pt-br") }} OPTIONAL {{ ?obra rdfs:label ?o2 FILTER(LANG(?o2)="pt") }} OPTIONAL {{ ?obra rdfs:label ?o3 FILTER(LANG(?o3)="en") }} BIND(COALESCE(?o1,?o2,?o3) AS ?ol) }}
          OPTIONAL {{ ?x rdfs:label ?l1 FILTER(LANG(?l1)="pt-br") }} OPTIONAL {{ ?x rdfs:label ?l2 FILTER(LANG(?l2)="pt") }} OPTIONAL {{ ?x rdfs:label ?l3 FILTER(LANG(?l3)="en") }} BIND(COALESCE(?l1,?l2,?l3) AS ?xl) }}""")
        print(f"  {nome}: {len(r)}", flush=True)
        fora += [{"premio": nome, **l} for l in r]
    gravar("premios", fora)


def etapa_notas():
    """Notas de crítica registradas na Wikidata: porcentagem do Rotten Tomatoes (Q105584) e nota do Metacritic (Q150248)."""
    fora = defaultdict(dict)
    ids = [f["id"] for n in ("filmes", "series") for f in ler(n)]
    for l in em_lotes(ids, """SELECT ?f ?v ?by WHERE { VALUES ?f { $IDS } ?f p:P444 ?s. ?s ps:P444 ?v; pq:P447 ?by. FILTER(?by IN (wd:Q105584, wd:Q150248, wd:Q37312)) }""", 250, "notas"):
        v = l["v"].strip()
        try:
            if l["by"] == "Q105584" and v.endswith("%"):
                fora[l["f"]]["rt"] = int(float(v[:-1]))
            elif l["by"] == "Q150248" and "/100" in v:
                fora[l["f"]]["mc"] = int(float(v.split("/")[0]))
            elif l["by"] == "Q37312" and "/10" in v:
                fora[l["f"]]["pub"] = int(float(v.split("/")[0].replace(",", ".")) * 10)
        except ValueError:
            pass
    gravar("notas", fora)


def etapa_extras():
    """Ofícios, descrição curta e honrarias de cada pessoa; produtoras dos filmes; nomes de tudo que as etapas citam por número."""
    ids = [p["id"] for p in ler("gente")]
    fora = {q: {} for q in ids}
    for l in em_lotes(ids, simples("P106").replace("?f", "?p"), 300, "ofícios"):
        fora[l["p"]].setdefault("of", []).append(l["v"])
    for l in em_lotes(ids, """SELECT ?p ?a ?b ?c WHERE { VALUES ?p { $IDS } OPTIONAL { ?p schema:description ?a FILTER(LANG(?a)="pt-br") }
      OPTIONAL { ?p schema:description ?b FILTER(LANG(?b)="pt") } OPTIONAL { ?p schema:description ?c FILTER(LANG(?c)="en") } }""", 350, "descrições"):
        fora[l["p"]]["desc"] = [l.get("a") or l.get("b") or "", l.get("c", "")]
    for l in em_lotes(ids, """SELECT ?p ?a (SAMPLE(YEAR(?d)) AS ?ano) (SAMPLE(?o) AS ?obra) WHERE { VALUES ?p { $IDS } ?p p:P166 ?s. ?s ps:P166 ?a.
      OPTIONAL { ?s pq:P585 ?d } OPTIONAL { ?s pq:P1686 ?o } } GROUP BY ?p ?a ?s""", 150, "honrarias"):
        fora[l["p"]].setdefault("pr", []).append([l["a"], int(l.get("ano") or 0), l.get("obra", "")])
    est = {}
    for l in em_lotes([f["id"] for f in ler("filmes")], simples("P272"), 300, "produtoras"):
        est.setdefault(l["f"], []).append(l["v"])
    from collections import Counter
    c = Counter(a[0] for x in fora.values() for a in x.get("pr", []))
    nomes = {"premio": rotulos([k for k, v in c.items() if v > 1], "nomes de prêmios"), "oficio": rotulos({o for x in fora.values() for o in x.get("of", [])}, "nomes de ofícios")}
    ce = Counter(e for v in est.values() for e in v)
    nomes["estudio"] = rotulos([k for k, v in ce.items() if v > 1], "nomes de produtoras")
    nomes["genero"] = rotulos({g for n in ("filmes", "series") for f in ler(n) for g in f.get("gen", [])}, "nomes de gêneros")
    pesos = {}
    for l in em_lotes([k for k, v in c.items() if v > 1], "SELECT ?p ?n WHERE { VALUES ?p { $IDS } ?p wikibase:sitelinks ?n }", 400, "peso dos prêmios"):
        pesos[l["p"]] = int(l["n"])
    gravar("extras", {"gente": fora, "est": est, "nomes": nomes, "peso": pesos})


def etapa_titulos():
    """Título brasileiro das obras: rótulo pt-br da Wikidata e nome do artigo na Wikipédia em português."""
    fora = {}
    for l in em_lotes([f["id"] for n in ("filmes", "series") for f in ler(n)], """SELECT ?f ?br ?w WHERE { VALUES ?f { $IDS } OPTIONAL { ?f rdfs:label ?br FILTER(LANG(?br)="pt-br") }
      OPTIONAL { ?a schema:about ?f; schema:isPartOf <https://pt.wikipedia.org/>; schema:name ?w } FILTER(BOUND(?br) || BOUND(?w)) }""", 350, "títulos"):
        fora[l["f"]] = [l.get("br", ""), l.get("w", ""), ""]
    completar_fichas(fora)


def etapa_fichas():
    """Retoma as fichas pt-BR a partir do último pacote, sem repetir a busca da Wikidata."""
    import lzma
    for n in ("filmes", "series", "titulos"):
        if not (SAIDA / (n + ".json")).exists():
            pasta = RAIZ / "data/fonte/coleta"
            gravar(n, json.loads(lzma.decompress((pasta / (n + ".json.xz")).read_bytes())))
    completar_fichas(ler("titulos"))


def completar_fichas(fora):
    # A ficha do artigo guarda o nome com que o filme passou no Brasil. Começa pelos mais conhecidos, aproveita o que já foi lido
    # antes (quarto campo = ficha vista) e grava no caminho: a Wikipédia libera poucos pedidos por minuto.
    antes = ler("titulos") if (SAIDA / "titulos.json").exists() else {}
    for q, v in fora.items():
        a = antes.get(q, [])
        v[2:] = [a[2] if len(a) > 2 else "", int(bool((len(a) > 3 and a[3]) or (len(a) > 2 and a[2])))]
    fama = {f["id"]: f.get("n", 0) for n in ("filmes", "series") for f in ler(n)}
    por = {v[1]: q for q, v in fora.items() if v[1] and not v[3]}
    nomes = sorted(por, key=lambda t: (-fama.get(por[t], 0), t))
    print(f"  fichas por ler: {len(nomes)} de {len(fora)}", flush=True)
    for i in range(0, len(nomes), 50):
        try:
            r = api("https://pt.wikipedia.org/w/api.php", action="query", prop="revisions", rvprop="content", rvslots="main", rvsection="0", titles="|".join(nomes[i:i + 50]))
        except Recusado:
            continue
        for pg in r.get("query", {}).get("pages", []):
            if pg.get("title") not in por or "revisions" not in pg:
                continue
            fora[por[pg["title"]]][2:] = [no_brasil(pg["revisions"][0]["slots"]["main"]["content"]), 1]
        if i % 250 == 0:
            print(f"  fichas: {i}/{len(nomes)}", flush=True)
            gravar("titulos", fora)
    gravar("titulos", fora)


def no_brasil(txt):
    """Nome brasileiro na ficha (título-bra ou título-br) ou, sem ela, na abertura do artigo."""
    m = re.search(r"\|\s*t[íi]tulo[ _-]*(?:bra?|brasil)\s*=[ \t]*([^\n]+)", txt, re.I)
    if m and limpo(m.group(1)):
        return limpo(m.group(1))
    sem = re.sub(r"<ref[^>]*/>|<ref.*?</ref>", "", txt, flags=re.S)
    m = re.search(r"\{\{\s*(BRPT|PTBR)2?\s*\|([^|{}]*)\|([^|{}]*)", sem, re.I)
    if m:
        return limpo(m.group(2 if m.group(1).upper() == "BRPT" else 3))
    m = re.search(r"\bbr(?:a|asil)?(?:\]\])?\s*:\s*'{2,5}([^'\n]{1,80})'{2,5}", sem, re.I)
    return limpo(m.group(1)) if m else ""


def limpo(t):
    """Tira a marcação da Wikipédia e fica com o primeiro nome."""
    t = re.sub(r"<ref.*", "", t)
    t = re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", t)
    t = re.split(r"<br|\{\{|\|", re.sub(r"\{\{(?:lang|langx|lang-\w+|nowrap|nobr|small)\|(?:\w\w\|)?([^}|]*)\}\}", r"\1", t))[0]
    t = re.sub(r"</?\w+[^>]*>|'{2,}|&nbsp;", " ", t)
    return re.sub(r"\s+", " ", re.sub(r"\((?:Brasil|BR|TV|DVD|cinemas?|Netflix)[^)]*\)", "", t, flags=re.I)).strip(" .;,\"“”")


def etapa_guardar():
    """Cópia comprimida da coleta para o repositório: quem clonar monta os dados sem precisar da rede."""
    import lzma
    alvo = RAIZ / "data" / "fonte" / "coleta"
    alvo.mkdir(parents=True, exist_ok=True)
    for n in ("gente", "filmes", "series", "premios", "notas", "extras", "paises", "titulos"):
        (alvo / f"{n}.json.xz").write_bytes(lzma.compress((SAIDA / f"{n}.json").read_bytes(), preset=6))


if __name__ == "__main__":
    for e in sys.argv[1:] or ["gente", "filmes", "mais_filmes", "pais_antigo", "series", "mais_gente", "gente_dos_filmes", "premios", "notas", "extras", "titulos", "guardar"]:
        t = time.time()
        globals()["etapa_" + e]()
        print(f"{e} em {time.time() - t:.0f}s", flush=True)
