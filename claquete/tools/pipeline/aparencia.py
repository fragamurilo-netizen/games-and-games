#!/usr/bin/env python3
"""Aparência de quem não está na curadoria (data/fonte/rostos.txt): cor de cabelo e olhos, tom de pele e textura do cabelo para o
desenho, tirados do que a Wikidata e as categorias da Wikipédia em inglês registram. Retoma de onde parou (build/cache).

  python3 tools/pipeline/aparencia.py coletar      busca os registros
  python3 tools/pipeline/aparencia.py montar       grava data/mundo/tracos.json {"id": [tom de pele ou -1, textura ou -1, prega da pálpebra ou 9, cabelo, olhos, marcas]}

O arquivo final só guarda traços de desenho. Quem não tem registro nenhum fica de fora, e o jogo usa a aparência comum do país.
"""
import json, re, sys, time
from pathlib import Path
from rede import RAIZ, api, em_lotes

BRUTO = RAIZ / "build/coleta/aparencia.json"
COLHIDO = RAIZ / "build/coleta/grupos.json"
CONSULTA = """SELECT ?h ?k ?v WHERE { VALUES ?h { $IDS }
 { ?h wdt:P1884 ?v BIND("cabelo" AS ?k) } UNION { ?h wdt:P1340 ?v BIND("olhos" AS ?k) } UNION { ?h wdt:P172 ?x . ?x rdfs:label ?v FILTER(LANG(?v)="en") BIND("grupo" AS ?k) }
 UNION { ?h wdt:P1552 ?x . ?x rdfs:label ?v FILTER(LANG(?v)="en") BIND("marca" AS ?k) } UNION { ?a schema:about ?h ; schema:isPartOf <https://en.wikipedia.org/> ; schema:name ?v BIND("en" AS ?k) } }"""


# Categorias da Wikipédia em inglês que dizem de onde vem a família de quem nasceu num país de muitas origens. Só servem para o tom de
# pele, a textura do cabelo e a prega das pálpebras do desenho: o nome do grupo não vai para o jogo.
GRUPOS = {"negra":["African-American male actors","African-American actresses","African-American film directors","African-American screenwriters","African-American film producers","African-American male comedians","African-American female comedians","20th-century African-American male actors","21st-century African-American male actors","20th-century African-American actresses","21st-century African-American actresses","African-American television directors","African-American women rappers","African-American male rappers","Black British male actors","Black British actresses","Black British filmmakers","Black Canadian male actors","Black Canadian actresses","Black Canadian filmmakers","Afro-Brazilian male actors","Afro-Brazilian actresses","Black French male actors","Black French actresses","French people of Senegalese descent","French people of Malian descent","Actors from Martinique","Actors from Guadeloupe","Afro-Cuban actors","Black South African male actors","Black South African actresses","British people of Ghanaian descent","British people of Nigerian descent","British people of Jamaican descent","African-American film score composers","African-American cinematographers","African-American male singers","African-American women singer-songwriters","English people of Jamaican descent","English people of Nigerian descent","English people of Ghanaian descent"],
    "leste":["American male actors of Chinese descent","American actresses of Chinese descent","American male actors of Japanese descent","American actresses of Japanese descent","American male actors of Korean descent","American actresses of Korean descent","American male actors of Taiwanese descent","American actresses of Taiwanese descent","Canadian male actors of Chinese descent","Canadian actresses of Chinese descent","Canadian male actors of Korean descent","Canadian actresses of Korean descent","Canadian actors of Japanese descent","British male actors of Chinese descent","British actresses of Chinese descent","Brazilian people of Japanese descent","Asian-American film directors","Australian people of Chinese descent"],
    "sudeste":["American male actors of Filipino descent","American actresses of Filipino descent","American male actors of Vietnamese descent","American actresses of Vietnamese descent","American male actors of Thai descent","American actresses of Thai descent","Native Hawaiian actors","Canadian people of Filipino descent"],
    "sul":["American male actors of Indian descent","American actresses of Indian descent","American actors of Pakistani descent","British male actors of South Asian descent","British actresses of South Asian descent","British male actors of Indian descent","British actresses of Indian descent","British male actors of Pakistani descent","British actresses of Pakistani descent","Canadian male actors of Indian descent","Canadian actresses of Indian descent","English people of Indian descent","English people of Pakistani descent","British people of Sri Lankan descent"],
    "oriente":["American people of Iranian descent","American male actors of Lebanese descent","American people of Lebanese descent","French people of Algerian descent","French people of Moroccan descent","French people of Tunisian descent","Actors of Arab descent","British people of Iranian descent","British people of Iraqi descent","German people of Turkish descent"],
    "nativa":["Native American male actors","Native American actresses","20th-century Native American male actors","21st-century Native American male actors","20th-century Native American actresses","21st-century Native American actresses","First Nations male actors","First Nations actresses","Māori male actors","New Zealand Māori male actors","New Zealand Māori actresses","Indigenous Australian male actors","Indigenous Australian actresses"]}
TRACO = {"negra": (74, 3, 9), "leste": (15, 0, -6), "sudeste": (28, 0, -3), "sul": (42, 0, 9), "oriente": (22, 1, 9), "nativa": (36, 0, -1)}
RACA = [("negra", r"^(African (American|Brazilian|people)|Black|Afro|Yoruba|Igbo|Hausa|Akan|Zulu|Xhosa|Wolof|Jamaican|Haitian|Nigerian|Ghanaian|Somali)"), ("leste", r"(Han Chinese|Chinese|Japanese|Korean|Taiwanese)"),
        ("sudeste", r"(Filipino|Vietnamese|Thai|Malay|Javanese|Sundanese|Minangkabau|Hawaiian)"), ("sul", r"^(Indian|Punjabi|Tamil|Bengali|Gujarati|Pakistani|Telugu|Malayali|Sindhi|Marathi)"),
        ("oriente", r"^(Arab|Persian|Iranian|Lebanese|Palestinian|Egyptian|Moroccan|Algerian|Turk)"), ("nativa", r"(M[āa]ori|Cherokee|Navajo|Lakota|Native American|Indigenous|Cree|Aboriginal)")]
CABELO = {"Q1922956": "preto", "Q2367101": "castanho", "Q202466": "loiro", "Q28961883": "castanho_escuro", "Q152357": "ruivo", "Q79483632": "castanho_claro", "Q5094009": "castanho", "Q28868833": "loiro_escuro", "Q2419551": "ruivo_escuro",
          "Q104162051": "loiro_escuro", "Q18661358": "ruivo_claro", "Q19916539": "ruivo", "Q104145275": "loiro_claro", "Q17122705": "castanho", "Q17244894": "castanho_escuro"}
OLHOS = {"Q17122705": "castanho", "Q17122834": "azul", "Q17244894": "castanho_escuro", "Q17122854": "verde", "Q17122740": "mel", "Q17244465": "preto", "Q17245659": "cinza", "Q79399164": "castanho", "Q3375649": "verde", "Q42845936": "cinza",
         "Q61600018": "azul_claro", "Q373160": "azul_claro", "Q79401007": "verde", "Q2932937": "castanho_escuro", "Q121012829": "cinza", "Q17291407": "mel", "Q2040833": "castanho"}


def coletar():
    ids = ["Q" + str(x[0]) for x in json.loads((RAIZ / "data/mundo/gente.json").read_text(encoding="utf-8"))]
    d = {}
    for l in em_lotes(ids, CONSULTA, 400, "wikidata"):
        d.setdefault(l["h"], {}).setdefault(l["k"], []).append(l["v"])
    BRUTO.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    por = {x["en"][0]: q for q, x in d.items() if "en" in x}
    fora, vistas = {}, set()

    def anda(grupo, cat, fundo):
        if cat in vistas:
            return
        vistas.add(cat)
        mais = {}
        while True:
            time.sleep(6)  # o servidor aceita cerca de dez pedidos por minuto de quem não tem conta
            r = api("https://en.wikipedia.org/w/api.php", action="query", list="categorymembers", cmtitle="Category:" + cat, cmlimit="500", cmtype="page|subcat", **mais)
            for m in r["query"]["categorymembers"]:
                if m["title"].startswith("Category:"):
                    if fundo:
                        anda(grupo, m["title"][9:], fundo - 1)
                elif m["title"] in por:
                    fora.setdefault(por[m["title"]], []).append(grupo)
            if "continue" not in r:
                break
            mais = r["continue"]

    for grupo, cats in GRUPOS.items():
        for c in cats:
            anda(grupo, c, 1)
        COLHIDO.write_text(json.dumps(fora), encoding="utf-8")
        print("  ", grupo, len(fora), flush=True)


def montar():
    d = json.loads(BRUTO.read_text(encoding="utf-8"))
    colhido = json.loads(COLHIDO.read_text(encoding="utf-8")) if COLHIDO.exists() else {}
    mao = json.loads((RAIZ / "data/mundo/rostos.json").read_text(encoding="utf-8"))
    base = {"Q" + str(x[0]) for x in json.loads((RAIZ / "data/mundo/gente.json").read_text(encoding="utf-8"))}
    fora = {}
    for q in sorted(base, key=lambda q: int(q[1:])):
        if q[1:] in mao:
            continue
        x = d.get(q, {})
        g = colhido.get(q, [])[:1] or [n for n, r in RACA if any(re.search(r, v) for v in x.get("grupo", []))][:1]
        t = TRACO[g[0]] if g else (-1, -1, 9)
        cab = next((CABELO[v] for v in x.get("cabelo", []) if v in CABELO), "")
        olh = next((OLHOS[v] for v in x.get("olhos", []) if v in OLHOS), "")
        if g or cab or olh:
            fora[q[1:]] = [*t, cab, olh]
    (RAIZ / "data/mundo/tracos.json").write_text(json.dumps(fora, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("==", len(fora), "pessoas com traço em registro público;", len(mao), "na curadoria;", len(base), "ao todo")


if __name__ == "__main__":
    {"coletar": coletar, "montar": montar}[sys.argv[1]]()
