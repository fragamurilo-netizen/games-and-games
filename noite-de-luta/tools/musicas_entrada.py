#!/usr/bin/env python3
"""Monta data/world/musicas_entrada.json a partir de tools/musicas/*.txt.

Cada linha dos textos é "atleta | música | artista" (publicada na cobertura dos eventos) ou
"gênero | música | artista" (repertório de quem não tem música conhecida), com o número da faixa
no fim quando a busca não acha sozinha. O número da faixa no
Deezer serve para o jogo pedir, na hora da entrada, o trecho oficial de 30 segundos. Nenhum áudio
é baixado aqui nem guardado no jogo.

Uso: python3 tools/musicas_entrada.py [--refaz]
"""
import json
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from difflib import SequenceMatcher
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data/world/musicas_entrada.json"
API = "https://api.deezer.com/search"


def fold(s):
    s = unicodedata.normalize("NFKD", s.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"[^\w]+", " ", s).strip()


def slot(s):
    """A mesma chave de EntranceMusic.key_of: só letras sem acento e números."""
    s = s.lower().translate(str.maketrans("łøđı", "lodi"))
    return re.sub(r"[^a-z0-9]", "", fold(s))


def core(s):
    return fold(re.sub(r"[(\[].*?[)\]]|feat\..*|ft\..*| - .*", "", s))


def near(a, b):
    a, b = core(a) or fold(a), core(b) or fold(b)
    if a and b and (a in b or b in a):
        return 1.0
    return SequenceMatcher(None, a, b).ratio()


def ask(q):
    for turn in range(4):
        try:
            url = API + "?" + urllib.parse.urlencode({"q": q, "limit": 15})
            with urllib.request.urlopen(url, timeout=20) as r:
                d = json.load(r)
            if "error" not in d:
                return d.get("data", [])
        except OSError:
            pass
        time.sleep(2 + 2 * turn)
    return []


def track(title, artist):
    """Número da faixa certa (título e artista batendo) ou 0."""
    best = (0.0, 0)
    for q in (f'artist:"{artist}" track:"{title}"', f"{artist} {title}", title):
        for it in ask(q):
            t = near(it["title"], title)
            who = near(it["artist"]["name"], artist)
            if t < 0.72 or who < 0.72 or not it.get("preview"):
                continue
            plain = 0.0 if re.search(r"karaoke|tribute|cover|remix|live|ao vivo|slowed|sped", it["title"], re.I) else 0.4
            score = t + who + plain + min(it.get("rank", 0), 900000) / 3e6
            if score > best[0]:
                best = (score, it["id"])
        if best[1]:
            break
    return best[1]


def beat(tid):
    """Batidas por minuto que o Deezer publica (0 quando não há)."""
    for turn in range(3):
        try:
            with urllib.request.urlopen(f"https://api.deezer.com/track/{tid}", timeout=20) as r:
                d = json.load(r)
            if "error" not in d:
                return round(d.get("bpm") or 0)
        except OSError:
            pass
        time.sleep(2 + 2 * turn)
    return 0


def read(name):
    rows = []
    for line in (ROOT / "tools/musicas" / name).read_text(encoding="utf-8").splitlines():
        if "|" in line and not line.startswith("#"):
            rows.append([c.strip() for c in line.split("|")])
    return rows


def main():
    old = json.loads(OUT.read_text(encoding="utf-8")) if OUT.exists() and "--refaz" not in sys.argv else {}
    known, bpm = {}, {}
    for it in list(old.get("atletas", {}).values()) + [x for g in old.get("generos", {}).values() for x in g]:
        if it[2]:
            known[(it[0], it[1])] = it[2]
            bpm[it[2]] = it[3] if len(it) > 3 else None
    people, genres = read("entradas.txt"), read("generos.txt")
    known.update({(r[1], r[2]): int(r[3]) for r in people + genres if len(r) > 3})
    want = sorted({(r[1], r[2]) for r in people + genres} - set(known))
    with ThreadPoolExecutor(6) as ex:
        for key, tid in zip(want, ex.map(lambda k: track(*k), want)):
            known[key] = tid
        ids = [i for i in set(known.values()) if i and bpm.get(i) is None]
        for i, b in zip(ids, ex.map(beat, ids)):
            bpm[i] = b
    def item(t, a):
        tid = known.get((t, a), 0)
        return [t, a, tid, bpm.get(tid) or 0]

    out = {
        "_doc": "Música de entrada por atleta e repertório por gênero: [música, artista, faixa no Deezer ou 0, batidas por minuto ou 0]."
        " Fontes e método em tools/musicas_entrada.py. O áudio não vem no jogo.",
        "atletas": {slot(r[0]): item(r[1], r[2]) for r in people},
        "generos": {},
    }
    for r in genres:
        out["generos"].setdefault(r[0], []).append(item(r[1], r[2]))
    lines = json.dumps(out, ensure_ascii=False, separators=(",", ":"))
    OUT.write_text(lines.replace('],"', '],\n"') + "\n", encoding="utf-8")
    miss = [f"{k[0]} | {k[1]}" for k, v in known.items() if not v]
    print(f"{len(out['atletas'])} atletas, {len(known)} músicas, {len(miss)} sem trecho")
    print("\n".join(miss))


main()
