"""Procura nomes, marcas e arquivos de origem numa edição da loja já montada.

Leitura independente do gerador: não usa as funções do jogo. Uso:
python3 -I tools/edicao_loja_conferir.py PASTA_DO_JOGO PASTA_DA_LOJA
"""

import collections
import json
import re
import sys
import unicodedata
from pathlib import Path

src, out = Path(sys.argv[1]), Path(sys.argv[2])
MARCAS = ("UFC Bellator PFL ONEFC KSW RIZIN Rizin Oktagon OKTAGON Strikeforce Invicta Zuffa WSOF ESPN Sherdog UFCStats Tapology Venum Reebok "
          "Deezer Paramount DAZN PRIDE Octagon Contenders BMF Affliction EliteXC Shooto Pancrase").split()
FRASES = ["ONE Championship", "ONE Fight Night", "Fight Night", "Cage Warriors", "Jungle Fight", "Brave CF", "Eagle FC", "Road FC", "UAE Warriors",
          "Shooto Brasil", "Contender Series", "Ultimate Fighting", "Professional Fighters", "T-Mobile Arena", "Madison Square Garden",
          "Meta APEX", "Pride Fighting", "Lumpinee", "Monster Energy", "American Top Team", "Fighting Nerds", "City Kickboxing",
          "Xtreme Couture", "Dana White", "White's", "Hunter Campbell", "Mick Maynard", "Sean Shelby", "Scott Coker", "Chatri", "Fertitta", "Joe Rogan", "Jon Anik",
          "Bruce Buffer", "Joe Martinez", "Lilian Garcia", "Dom Lau", "Olivier Coste", "Herb Dean", "Goddard", "Herzog", "Miragliotta", "Wikipedia", "Chute Boxe", "Nova União", "Kill Cliff", "Jackson Wink"]
SITES = re.compile(r"(?i)\b(?:ufc|ufcstats|espn|espncdn|sherdog|onefc|pflmma|wikipedia|wikimedia|deezer|bing)\.(?:com|org|net)")


def fold(s):
    s = unicodedata.normalize("NFKD", s.casefold().replace("ł", "l").replace("ø", "o").replace("đ", "d").replace("ı", "i"))
    return re.sub(r"[^a-z0-9 ]", "", re.sub(r"[-_|./]", " ", s)).strip()


book = json.loads((src / "data/world/espelho.json").read_text("utf8"))
aliases = {fold(v) for v in book["pessoas"].values()}
people = {}
for name in book["pessoas"]:
    key = fold(name)
    if key.count(" ") and len(key) > 7 and key not in aliases:
        people[key] = name
widths = sorted({k.count(" ") + 1 for k in people})
heads = collections.defaultdict(set)
for k in people:
    heads[k.split()[0]].add(k)

# Nomes comuns que coincidem com alguém e não vêm de lá: listas de nomes, personagens e apelidos da casa.
COMUNS = {"jose maria", "maria julia", "marcos vinicius", "diego garcia", "davi brandao", "mark jones", "allan zuniga"}
# Sobrenome sozinho de quem está nos rankings ou é lenda. Fica de fora o que também é nome da casa ou palavra comum.
stars = set()


def star(v):
    if isinstance(v, dict):
        if isinstance(v.get("ficha"), str):
            stars.add(v["ficha"])
        for x in v.values():
            star(x)
    elif isinstance(v, list):
        for x in v:
            star(x)


star(json.loads((src / "data/world/ufc_rankings.json").read_text("utf8")))
for hero in json.loads((src / "data/world/historia_real.json").read_text("utf8"))["lendas"].values():
    stars.add(hero["n"] + " " + hero["s"])
house = {w for v in book["pessoas"].values() for w in re.split(r"[ -]", v)}
PALAVRAS = {"Barcelos", "Stirling", "Mesquita", "Pico", "Schnell", "Shamrock", "Shore", "Costa", "Ward", "Moicano", "Pitbull", "Maverick", "Pedro", "Kongo",
            "Barão", "Ridder", "Machida"}
last = {n.split()[-1] for n in stars} - house - PALAVRAS
SOLO = re.compile(r"(?<!\w)(" + "|".join(sorted(re.escape(w) for w in last if len(w) > 3)) + r")(?!\w)")
found = collections.defaultdict(set)


def names(text):
    words = fold(text).split()
    for i, w in enumerate(words):
        if w not in heads:
            continue
        for n in widths:
            key = " ".join(words[i:i + n])
            if key in heads[w] and key not in COMUNS:
                yield people[key]


def check(where, text):
    if len(text) < 3:
        return
    for n in names(text):
        found["nome", n].add(where)
    if not where.startswith("data/names/"):
        for hit in SOLO.findall(text):
            found["sobrenome", hit].add(where)
    for m in MARCAS:
        if m in text and re.search(rf"(?<![A-Za-z]){m}(?![a-z])", text):
            found["marca", m].add(where)
    for f in FRASES:
        if f in text:
            found["marca", f].add(where)
    if SITES.search(text):
        found["site", SITES.search(text).group()].add(where)


def walk(where, v):
    if isinstance(v, str):
        for part in re.split(r"[;~]", v) if len(v) > 300 else [v]:
            check(where, part)
    elif isinstance(v, list):
        for x in v:
            walk(where, x)
    elif isinstance(v, dict):
        if isinstance(v.get("nome"), str) and isinstance(v.get("sobrenome"), str):
            check(where, v["nome"] + " " + v["sobrenome"])
        if isinstance(v.get("n"), str) and isinstance(v.get("s"), str):
            check(where, v["n"] + " " + v["s"])
        for k, x in v.items():
            check(where, k)
            walk(where, x)


for f in sorted((out / "data").rglob("*.json")):
    walk(str(f.relative_to(out)), json.loads(f.read_text("utf8")))
for f in sorted((out / "scripts").rglob("*.gd")):
    for line in f.read_text("utf8").splitlines():
        if line.strip().startswith("#"):
            continue
        for lit in re.findall(r'"((?:[^"\\]|\\.)*)"', line):
            if not lit.startswith(("res://", "user://")):
                check(str(f.relative_to(out)), lit)

def nicks(where, v):
    if isinstance(v, dict):
        for k in ("apelido", "ap"):
            if isinstance(v.get(k), str) and v[k].strip():
                found["apelido", v[k]].add(where)
        for x in v.values():
            nicks(where, x)
    elif isinstance(v, list):
        for x in v:
            nicks(where, x)


for name in ("ufc_ativos", "atletas_refino", "perfis_ufc", "perfis_ligas"):
    nicks(name, json.loads((out / f"data/world/{name}.json").read_text("utf8")))

for f in sorted((out / "assets").rglob("*.txt")):
    check(str(f.relative_to(out)), f.read_text("utf8", "ignore"))

for f in ("assets/brand/real", "assets/brand/ufc", "assets/fonts/ufc", "assets/ui/menu/campeoes.png", "assets/ui/menu/estrelas.png",
          "assets/ui/menu/alex-pereira.jpg"):
    if (out / f).exists():
        found["arquivo", f].add(f)
# Trocar nome não pode mexer no molde da frase: %s, {o|a} e as barras continuam iguais.
MOLDE = re.compile(r"%[-+0-9.]*[sdf]|[{}|]|\[\[|\]\]")
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')


def mold(where, a, b):
    if a != b and sorted(MOLDE.findall(a)) != sorted(MOLDE.findall(b)):
        found["molde", b[:70]].add(where)


for f in sorted((src / "scripts").rglob("*.gd")):
    a, b = f.read_text("utf8").splitlines(), (out / f.relative_to(src)).read_text("utf8").splitlines()
    if len(a) == len(b):
        for x, y in zip(a, b):
            if x != y and y.strip():
                for p, q in zip(LITERAL.findall(x), LITERAL.findall(y)):
                    mold(str(f.relative_to(src)), p, q)
for f in sorted((src / "data/i18n").glob("*.json")):
    a, b = json.loads(f.read_text("utf8")), json.loads((out / f.relative_to(src)).read_text("utf8"))
    if len(b) < len(a) * 0.995:
        found["molde", f"{len(a) - len(b)} frases a menos"].add(f.name)
    if len(a) == len(b):
        for (k, v), (k2, v2) in zip(a.items(), b.items()):
            mold(f.name, k, k2)
            if isinstance(v, str):
                mold(f.name, v, v2)

faces = json.loads((out / "data/edicao_loja.json").read_text("utf8")).get("rostos", False)
for f in ("rostos3d", "peles3d", "moldes_rosto", "semelhanca3d"):
    f = out / f"data/world/{f}.bin"
    if f.exists() and not faces:
        found["arquivo", f.name].add(str(f.relative_to(out)))
    elif f.exists():
        for lit in re.findall(rb'"([a-z0-9-]{5,60})"', f.read_bytes()[:200_000]):
            check(str(f.relative_to(out)), lit.decode())
for f in (out / "assets").rglob("*"):
    if fold(f.stem) in people:
        found["arquivo", f.name].add(str(f.relative_to(out)))

for (kind, what), where in sorted(found.items(), key=lambda x: (x[0][0], -len(x[1]))):
    print(f"{kind}: {what} · {', '.join(sorted(where)[:4])}{' …' if len(where) > 4 else ''}")
total = len(found)
print(f"Edição da loja · {len(people)} nomes de origem procurados · {total} sobras")
sys.exit(1 if total else 0)
