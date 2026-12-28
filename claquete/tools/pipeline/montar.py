#!/usr/bin/env python3
"""Junta a curadoria escrita à mão com a coleta da Wikidata e gera data/gente.json, com atributos de jogo.

Os atributos são nota de jogo, calculados por regra a partir de fama, prêmios, gêneros e idade. A mesma
entrada sempre gera a mesma saída. Para corrigir alguém, edite data/fonte/ajustes.json, nunca gente.json.
  python3 tools/pipeline/montar.py
"""
import hashlib, json, math, re, sys, time, unicodedata
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
FONTE = RAIZ / "data" / "fonte"
GENEROS = list(json.loads((RAIZ / "data" / "generos.json").read_text(encoding="utf-8")))
# Trechos que aparecem no nome dos gêneros da Wikidata (pt ou en) -> gênero do jogo.
MAPA = [("acao", r"ação|action|artes marciais|martial|super-her|superhero"), ("aventura", r"aventura|adventure|faroeste|western"),
        ("comedia", r"comédia|comedia|comedy|sátira|paródia|parody"), ("drama", r"drama"), ("romance", r"romance|romântic|romantic"),
        ("suspense", r"suspense|thriller|mistério|mystery|psicológic"), ("terror", r"terror|horror|slasher|vampir|zumbi"),
        ("ficcao", r"ficção científica|science fiction|sci-fi|distóp|cyberpunk"), ("fantasia", r"fantasia|fantasy|contos? de fada"),
        ("musical", r"musical"), ("policial", r"policial|crime|gângster|gangster|máfia|noir|assalto|heist"),
        ("historico", r"histór|histor|guerra|war|biográf|biograph|época|épico|epic|period")]
PAISES = {"Estados Unidos": "EUA", "Estados Unidos da América": "EUA", "República Popular da China": "China", "Países Baixos": "Holanda",
          "Reino dos Países Baixos": "Holanda", "Reino da Dinamarca": "Dinamarca", "República da Irlanda": "Irlanda"}


def chave(nome):
    s = unicodedata.normalize("NFD", nome.lower())
    return re.sub(r"[^a-z0-9]", "", "".join(c for c in s if not unicodedata.combining(c)))


def sorte(semente, a, b):
    """Variação estável por pessoa: o mesmo nome dá sempre o mesmo número."""
    h = int(hashlib.sha1(semente.encode()).hexdigest()[:8], 16) / 0xFFFFFFFF
    return a + (b - a) * h


def lim(v, a=1, b=99):
    return int(round(max(a, min(b, v))))


def curados(arquivo, papel):
    for l in (FONTE / arquivo).read_text(encoding="utf-8").splitlines():
        if not l.strip() or l.startswith("#"):
            continue
        c = l.split("|")
        if len(c) != 9:
            sys.exit(f"{arquivo}: linha com {len(c)} campos: {l[:60]}")
        ruim = [g for g in c[6].split(",") if g not in GENEROS]
        if ruim:
            sys.exit(f"{arquivo}: gênero desconhecido {ruim} em {c[0]}")
        yield {"id": "c_" + ("d_" if papel == "diretor" else "") + chave(c[0]), "papel": papel, "nome": c[0], "nasc": int(c[1]), "pais": c[2], "sexo": c[3],
               "fama": int(c[4]), "talento": int(c[5]), "fortes": c[6].split(","),
               "filmes": [[f, 0] for f in c[7].split(";") if f], "oscars": int(c[8])}


def da_wikidata(w):
    pontos = {}
    for nome, n in w["generos"].items():
        for g, r in MAPA:
            if re.search(r, nome, re.I):
                pontos[g] = pontos.get(g, 0) + n
    fortes = sorted(pontos, key=lambda g: (-pontos[g], g))[:3] or ["drama"]
    fama = lim(22 * math.log(max(w["wikis"], 5)) - 17, 20, 97)
    talento = lim(60 + 3.2 * math.log1p(w["premios"]) + 2.8 * math.log1p(w["indicacoes"]) + 6 * w["oscars"]
                  + 0.08 * fama + sorte(w["id"] + "t", -4, 4), 45, 97)
    return {"id": w["id"], "papel": w["papel"], "nome": w["nome"], "nasc": w["nasc"], "pais": PAISES.get(w["pais"], w["pais"] or "Outro"),
            "sexo": w["sexo"], "fama": fama, "talento": talento, "fortes": fortes, "filmes": w["filmes"], "oscars": w["oscars"]}


def atributos(p):
    s, t, f = p["id"], p["talento"], p["fama"]
    gen = {}
    for g in GENEROS:
        base = 0.62 * t + sorte(s + g, -8, 8)
        if g in p["fortes"]:
            base = 0.6 * t + 36 - 5 * p["fortes"].index(g)
        gen[g] = lim(base, 15)
    p["generos"] = gen
    idade = time.gmtime().tm_year - p["nasc"]
    v = lambda c: sorte(s + c, -5, 5)
    if p["papel"] == "ator":
        p["atrib"] = {
            "atuacao": lim(t + v("a") * 0.4),
            "carisma": lim(0.62 * f + 0.28 * t + 6 + v("c")),
            "versatilidade": lim(0.8 * t + 2.5 * len(p["fortes"]) + v("v") * 1.6),
            "humor": lim(gen["comedia"] * 0.95 + v("h")),
            "fisico": lim(gen["acao"] * 1.0 + 6 - max(0, idade - 45) * 0.7 + v("f")),
            "voz": lim((gen["musical"] if "musical" in p["fortes"] else 30 + sorte(s + "voz", 0, 38)) + v("m") * 0.5)}
    else:
        p["atrib"] = {
            "visao": lim(t + v("a") * 0.6), "elenco": lim(0.9 * t + 6 + v("e")),
            "ritmo": lim(0.75 * t + (12 if {"acao", "comedia", "suspense", "terror"} & set(p["fortes"]) else 3) + v("r")),
            "tecnica": lim(0.78 * t + (13 if {"ficcao", "acao", "fantasia"} & set(p["fortes"]) else 4) + v("t")),
            "publico": lim(0.75 * f + 0.15 * t + 5 + v("p"))}
    return p


def biografia(p):
    nomes = json.loads((RAIZ / "data" / "generos.json").read_text(encoding="utf-8"))
    f = [x[0] for x in p["filmes"][:4] if x[0]]
    oficio = {"ator": {"M": "Ator", "F": "Atriz", "X": "Artista de cinema"}, "diretor": {"M": "Diretor", "F": "Diretora", "X": "Cineasta"}}[p["papel"]][p["sexo"]]
    txt = f"{oficio}. Nascimento: {p['nasc']}. País: {p['pais']}."
    if f:
        txt += " Trabalhos marcantes: " + (", ".join(f[:-1]) + " e " + f[-1] if len(f) > 1 else f[0]) + "."
    if p["oscars"]:
        txt += f" {p['oscars']} Oscar" + ("s" if p["oscars"] > 1 else "") + (" de direção." if p["papel"] == "diretor" else " de atuação.")
    return txt + " Pontos fortes: " + ", ".join(nomes[g]["nome"].lower() for g in p["fortes"]) + "."


def montar(wd, avisar=False):
    por_chave = {(w["papel"], chave(w["nome"])): w for w in wd}
    gente, usados = [], set()
    for arq, papel in (("atores.txt", "ator"), ("diretores.txt", "diretor")):
        for p in curados(arq, papel):
            w = por_chave.get((papel, chave(p["nome"])))
            # Se a coleta não achou a pessoa entre os vivos, a curadoria continua valendo: o aviso pede revisão humana.
            if avisar and wd and not w:
                print("aviso: só na curadoria, confira:", p["nome"])
            if w and abs(w["nasc"] - p["nasc"]) <= 1:
                usados.add(w["id"])
                p.update(nasc=w["nasc"], sexo=w["sexo"], filmes=w["filmes"] or p["filmes"])
                p["_w"] = w
            gente.append(p)
    for w in wd:
        if w["id"] not in usados and w["nome"]:
            p = da_wikidata(w)
            p["_w"] = w
            gente.append(p)
    ajustes = json.loads((FONTE / "ajustes.json").read_text(encoding="utf-8"))
    fora, vistos = [], set()
    for p in gente:
        aj = ajustes.get(p["id"], ajustes.get(p["nome"], {}))
        if aj.get("remover"):
            continue
        p.update({k: v for k, v in aj.items() if k in ("fama", "talento", "fortes", "pais", "nome")})
        w = p.pop("_w", {})
        # Quem atua e dirige tem duas fichas; a de direção ganha sufixo.
        if p["id"] in vistos:
            p["id"] += "_d"
        vistos.add(p["id"])
        atributos(p)
        p["bio"] = w.get("bio") or biografia(p)
        p["bio_url"] = w.get("bio_url", "")
        foto = w.get("id", "")
        p["foto"] = foto if foto and w.get("credito") and (RAIZ / "assets/fotos" / f"{foto}.webp").exists() else ""
        p["credito"] = w["credito"] if p["foto"] else None
        fora.append(p)
    fora.sort(key=lambda p: (p["papel"], -p["fama"], p["nome"]))
    return fora


def validar(gente):
    erros, ids = [], set()
    ano = time.gmtime().tm_year
    for p in gente:
        n = p["nome"]
        if p["id"] in ids: erros.append(f"{n}: id repetido")
        ids.add(p["id"])
        if not 18 <= ano - p["nasc"] <= 105: erros.append(f"{n}: idade {ano - p['nasc']}")
        if p["sexo"] not in "MFX": erros.append(f"{n}: sexo {p['sexo']}")
        if len(p["generos"]) != 12: erros.append(f"{n}: faltam gêneros")
        if any(not 1 <= v <= 99 for v in [*p["atrib"].values(), *p["generos"].values()]): erros.append(f"{n}: atributo fora da faixa")
        if len(p["bio"]) < 40: erros.append(f"{n}: biografia curta")
        if p["foto"] and not (p["credito"] or {}).get("autor"): erros.append(f"{n}: foto sem crédito")
    return erros


def main():
    arq = FONTE / "wikidata.json"
    wd = json.loads(arq.read_text(encoding="utf-8")) if arq.exists() else []
    gente = montar(wd, avisar=True)
    erros = validar(gente)
    if erros:
        print("\n".join("ERRO " + e for e in erros[:40]))
        return 1
    linhas = ",\n".join(json.dumps(p, ensure_ascii=False, separators=(",", ":")) for p in gente)
    (RAIZ / "data" / "gente.json").write_text("[\n" + linhas + "\n]\n", encoding="utf-8")
    at = [p for p in gente if p["papel"] == "ator"]
    print(f"{len(at)} atores, {len(gente) - len(at)} diretores, {sum(bool(p['foto']) for p in gente)} com foto, "
          f"{len({p['pais'] for p in gente})} países")
    return 0


if __name__ == "__main__":
    sys.exit(main())
