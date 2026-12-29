#!/usr/bin/env python3
"""Confere os dados versionados, sem rede: tamanho, idades, ligações entre pessoas e obras, e as tabelas do jogo."""
import json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import montar_mundo, nomes
from coletar_mundo import limpo

RAIZ = Path(__file__).resolve().parents[2]
falhas = []


def ok(c, nome):
    if not c:
        falhas.append(nome)
        print("FALHOU:", nome)


def ler(n):
    return json.loads((RAIZ / "data" / n).read_text(encoding="utf-8"))


G, F, S = ler("mundo/gente.json"), ler("mundo/filmes.json"), ler("mundo/series.json")
ok(len(G) > 40000 and len(F) > 37000 and len(S) > 11000, "a base mundial está inteira")
ok(len({r[0] for r in G}) == len(G), "ninguém aparece duas vezes")
ok(all(r[4] <= montar_mundo.ANO - 19 for r in G), "todo mundo é maior de 18 anos durante 2027 inteiro")
ok(all(len(r[14]) == 36 and r[14].isdigit() for r in G), "atributos e gêneros completos")
ok(all(len(r[16]) % 2 == 0 for r in G), "curva de fama bem formada")
n = len(G)
for nome, tab in (("filmes", F), ("séries", S)):
    ligs = [i for r in tab for c in r[(8 if tab is F else 9):(14 if tab is F else 11)] if isinstance(c, list) for i in c if isinstance(i, int)]
    ok(ligs and all(0 <= i < n for i in ligs), f"elenco e equipe dos {nome} apontam para gente que existe")
cartazes = ler("mundo/cartazes.json")
guias = ler("fonte/cartazes.json")
ok(all(cartazes["guias"][q][:6] == guia for q, guia in guias.items()), "os estudos de cor estão atualizados")
for tab, meio in ((F, "filmes"), (S, "series")):
    mapa = cartazes[meio]
    ok(len(mapa) == len(tab), f"cobertura da arte de {meio}")
    ok(all(0 <= k >> 8 < len(guias) and 0 <= k & 255 <= len(cartazes["temas"]) for k in mapa), f"índices de referência de {meio}")
    ok(all(cartazes["ordem"][k >> 8] == "Q" + str(o[0]) for k,o in zip(mapa,tab) if "Q" + str(o[0]) in guias), f"estudos específicos de {meio}")
origens = ler("mundo/fontes_titulos.json")
catalogo = {"Q" + str(r[0]): r for r in F + S}
ok(all(q in catalogo and v[0] in (0, 1, 2, 3) and isinstance(v[1], str) for q, v in origens.items()), "a procedência de cada título aponta para uma obra")
ok(sum(1 for v in origens.values() if v[0] == 1) > 15000, "nomes com campo brasileiro preservado")
ok(catalogo["Q47703"][1:3] == ["O Poderoso Chefão", "The Godfather"], "título brasileiro preserva a pesquisa em inglês")
ok("Gisaengchung" in origens["Q61448040"][1] and catalogo["Q61448040"][1] == "Parasita", "apelido junto do título exibido")
ng = ler("mundo/nomes_gente.json")
ok(all(l["iso"] in ng["pais"] or l["iso"] in ng["alias"] for l in ler("lugares.json")["locacoes"]), "todo país com locação tem nomes próprios")
rostos = ler("mundo/rostos.json")
ids = {str(r[0]) for r in G}
ok(sum(k in ids for k in rostos) > 0.97 * len(rostos), "as fichas de rosto são de gente da base")
T, capas, generos = ler("titulos.json"), ler("capas.json"), ler("generos.json")
ok(all(g in T["uma"] and g in T["frase"] for g in generos), "todo gênero tem peças de título")
ok(all(c in capas["composicoes"] for g in capas["generos"].values() for c in g["comp"]), "composições das capas existem")
ok(all(c in capas["composicoes"] for e in capas["estilos"] for c in e["comp"]), "composições dos estilos existem")
ok(limpo("''[[Cidade de Deus (filme)|Cidade de Deus]]'' <ref>x</ref>") == "Cidade de Deus", "título da ficha sai limpo")
if (RAIZ / "data/mundo/fotos.json").exists():
    from fotos_mundo import permissao
    fotos = ler("mundo/fotos.json")
    blocos = {}
    for q, (pac, off, tam, autor, lic, url, termos) in fotos.items():
        if pac not in blocos:
            blocos[pac] = (RAIZ / "data/fotos" / (pac + ".bin")).read_bytes()
        img = blocos[pac][off:off+tam]
        ok(len(img) == tam and img[:4] == b"RIFF" and img[8:12] == b"WEBP", "WebP íntegro de Q" + q)
        ok(autor and url.startswith("https://commons.wikimedia.org/wiki/File:") and termos and termos == permissao(lic), "atribuição de Q" + q)
    print(f"Fotos individuais com origem e licença: {len(fotos)}")

print("pipeline:", "0 falhas" if not falhas else f"{len(falhas)} falhas")
sys.exit(bool(falhas))
