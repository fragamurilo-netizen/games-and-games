#!/usr/bin/env python3
"""Junta as listas de tools/nomes/*.txt em data/names/gente.json, que o NameGenerator lê.

Uso: python3 tools/nomes/gera_gente.py [--check]      (--check só confere se o arquivo está em dia)

Formato das listas:
  @chave peso [como=outra[/n]] [eth=a,b] [regiao=Sul] [ff=1] [fem=regra]
      chave: "cultura", "PAÍS:cultura" ou "PAÍS:*". Blocos com a mesma chave são grupos (povo, religião
      ou região): o nome e o sobrenome saem sempre do mesmo grupo. como=rsa/3 repete o 3º grupo de rsa.
      eth: rostos que o grupo tem. ff: sobrenome antes do nome. fem: regra do sobrenome feminino.
  m70: .. m10:   nomes de homem por década de nascimento, do mais comum ao mais raro (m*: qualquer idade)
  f70: .. f*:    nomes de mulher      l: sobrenomes      cm90: cf*: nomes compostos
  Nome*peso      peso medido; sem ele, vale a posição na lista. ##ROTULO puxa um bloco $ROTULO."""
import glob, json, os, re, sys
AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(AQUI, "..", "..", "data", "names", "gente.json")


def itens(txt, k):
    pes = {}
    for i, x in enumerate([x.strip() for x in txt.split(",") if x.strip()]):
        n, _, w = x.partition("*")
        pes[n] = pes.get(n, 0) + (int(w) if w else 1000.0 / (i + k))
    return pes


def texto(pes):
    m = max(pes.values())
    return ",".join(f"{n}:{max(1, round(99 * w / m))}" for n, w in sorted(pes.items(), key=lambda x: (-x[1], x[0])))


def listas():
    blocos, puxa, atual, rot = {}, {}, None, None
    for p in sorted(glob.glob(os.path.join(AQUI, "*.txt"))):
        for num, ln in enumerate(open(p, encoding="utf8"), 1):
            ln = ln.strip()
            if not ln or ln.startswith("# "):
                continue
            if ln.startswith("$"):
                rot, atual = ln[1:], None
                puxa[rot] = []
            elif ln.startswith("@"):
                parte = ln[1:].split()
                atual, rot = {"w": float(parte[1]), "_": {}}, None
                for x in parte[2:]:
                    a, s, b = x.partition("=")
                    if s:
                        atual[a] = b
                blocos.setdefault(parte[0], []).append(atual)
            else:
                m = re.match(r"^(c?[mf](?:\d\d|\*)?|l): (.+)$", ln)
                if not m:
                    sys.exit(f"{p}:{num}: linha estranha: {ln[:80]}")
                if rot is not None:
                    puxa[rot].append((m[1], m[2]))
                else:
                    atual["_"][m[1]] = m[2]
    return blocos, puxa


def monta():
    blocos, puxa = listas()
    fora = {}
    for chave, grupos in blocos.items():
        lst = []
        for g in grupos:
            o = {"w": g["w"]}
            if "eth" in g:
                o["eth"] = g["eth"].split(",")
            if "regiao" in g:
                o["r"] = g["regiao"]
            if "fem" in g:
                o["fem"] = g["fem"]
            if "ff" in g:
                o["ff"] = True
            if "como" in g:
                alvo, _, n = g["como"].partition("/")
                if alvo not in blocos or (n and int(n) > len(blocos[alvo])):
                    sys.exit(f"@{chave}: como={g['como']} não existe")
                o["como"] = alvo
                if n:
                    o["n"] = int(n) - 1
            for k, t in list(g["_"].items()):
                if t.startswith("##"):
                    del g["_"][k]
                    for a, b in puxa[t[2:]]:
                        g["_"][a] = b
            for k, t in g["_"].items():
                o[k.replace("*", "")] = texto(itens(t, 14 if k == "l" else 8))
            if "como" not in o:
                if not any(k[0] == "m" for k in g["_"]) or not any(k[0] == "f" for k in g["_"]) or "l" not in o:
                    sys.exit(f"@{chave}: falta nome de homem, de mulher ou sobrenome")
            lst.append(o)
        fora[chave] = lst
    return {"_doc": "Nomes de gente por cultura e país, com grupo (povo, região), década de nascimento e peso. "
            "Gerado por tools/nomes/gera_gente.py: não editar à mão. Brasil: IBGE, Censo 2022. Estados Unidos: "
            "SSA e Censo 2010. Os outros países são listas escritas para o jogo.", "gente": fora}


if __name__ == "__main__":
    novo = json.dumps(monta(), ensure_ascii=False, separators=(",", ":")).replace('"],"', '"],\n"').replace('}],"', '}],\n"') + "\n"
    if "--check" in sys.argv:
        velho = open(SAIDA, encoding="utf8").read()
        sys.exit(0 if velho == novo else "data/names/gente.json não bate com tools/nomes: rode gera_gente.py")
    open(SAIDA, "w", encoding="utf8").write(novo)
    print(len(novo.encode()), "bytes,", len(json.loads(novo)["gente"]), "chaves")
