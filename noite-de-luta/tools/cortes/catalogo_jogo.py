#!/usr/bin/env python3
"""Ficha de cada cabelo e barba do jogo para quem filtra e sorteia: escreve scripts/generation/groom_catalog.gd.

    python3 tools/cortes/catalogo_jogo.py            (depois de gera.py)

Vale para a lista inteira, a antiga e a de 2026/27. Nos cortes novos a ficha vem do catálogo em medida de barbeiro; nos antigos
sai da receita do desenho (PortraitView.STYLE_P, FaceGen.BEARD_PARTS), do nome e dos pesos do sorteio.
"""
import ast
import os
import re
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from catalogo import BARBAS, CABELOS  # noqa: E402

JOGO = os.path.dirname(os.path.dirname(AQUI))
FACE = open(os.path.join(JOGO, "scripts/generation/face_gen.gd"), encoding="utf-8").read()
RETRATO = open(os.path.join(JOGO, "scripts/ui/components/portrait_view.gd"), encoding="utf-8").read()
SAIDA = os.path.join(JOGO, "scripts/generation/groom_catalog.gd")
FIOS = ["liso", "ondulado", "cacheado", "crespo"]
TAMANHOS = ["raspado", "curto", "medio", "longo"]


def tabela(texto, nome):
    i = texto.index("const %s" % nome)
    j = texto.index("= [", i) + 2
    fundo, aspas, sai = 0, False, []
    k = j
    while True:
        c = texto[k]
        if c == '"':
            aspas = not aspas
        if not aspas:
            if c == "#":
                k = texto.index("\n", k)
                continue
            fundo += c == "["
            fundo -= c == "]"
        sai.append(c)
        if fundo == 0:
            break
        k += 1
    t = "".join(sai)
    t = re.sub(r"\btrue\b", "True", t)
    t = re.sub(r"\bfalse\b", "False", t)
    return ast.literal_eval(t)


def tem(nome, *palavras):
    n = " " + re.sub(r"[^\wà-ú ]", " ", nome.lower()) + " "
    return any(" " + p + " " in n or (p.endswith("*") and " " + p[:-1] in n) for p in palavras)


def familia_antiga(nome, p):
    nome = nome.replace("costeletas longas", "")
    tx, bk, fr = p.get("tx", ""), p.get("bk", ""), p.get("fr", "")
    topo = p.get("tp", 0.1)
    if tem(nome, "pixie"):
        return "pixie"
    if tem(nome, "chanel"):
        return "bob"
    if not p or "stubble" in p:
        return "raspado"
    if tx in ("braid", "braid_zig") or bk == "braids" or fr in ("dutch", "braid_locks") or tem(nome, "trança", "tranças", "nagô", "boxeadoras"):
        return "tranca"
    if tx == "locs" or bk in ("dreads", "dread_bun") or tem(nome, "dreads", "locs"):
        return "locs"
    if fr in ("twists", "locs_top") or tem(nome, "twists"):
        return "twist"
    if p.get("sp", 0) == 4 or tem(nome, "moicano", "crista", "frohawk"):
        return "moicano"
    if bk in ("mullet", "rattail") or tem(nome, "mullet", "wolf"):
        return "mullet"
    if bk in ("bun", "bun_low", "knot", "pony", "puff", "puffs2") or tem(nome, "coque", "rabo", "puff", "puffs", "samurai", "preso"):
        return "preso"
    if bk == "curly_long" or tx == "curl" or tem(nome, "cachos", "cacheado", "cachinhos"):
        return "cacho"
    if bk in ("long", "long_short") or tem(nome, "longo", "longas", "surfista"):
        return "longo"
    if tx == "waves" or tx == "dots" or tem(nome, "máquina", "buzz", "raspado", "waves", "militar"):
        return "raspado"
    if tx == "coil" or fr == "sponge" or tem(nome, "afro", "crespo", "esponja"):
        return "afro"
    if tem(nome, "crop", "edgar", "césar", "francês"):
        return "crop"
    if p.get("sb", 0) >= .12 or fr == "curtain" or tem(nome, "médio", "média", "ombro", "cortina", "flow"):
        return "medio"
    if fr in ("fringe", "crop", "edgar", "side_fringe", "side_fringe_long", "curl_fringe"):
        return "franja"
    if fr in ("quiff", "pomp") or p.get("sp", 0) in (2, 5) or topo >= .16:
        return "topete"
    if p.get("gl", 0) > 0 or tem(nome, "trás"):
        return "para tras"
    if fr == "part" or topo >= .12 or tem(nome, "social", "repartido", "ivy"):
        return "social"
    return "curto"


def tamanho_antigo(nome, p, fam):
    nome = nome.replace("costeletas longas", "")
    if not p or "stubble" in p or p.get("tx") in ("dots", "waves") or tem(nome, "máquina", "raspado", "careca", "waves"):
        return "raspado"
    if p.get("bk", "") in ("long", "braids", "dreads", "curly_long", "pony", "dread_bun") or tem(nome, "longo", "longos", "longa", "longas", "rabo", "surfista", "boxeadoras"):
        return "longo"
    if fam in ("preso", "tranca") and not tem(nome, "curto", "curtos"):
        return "longo" if tem(nome, "coque", "tranças", "trança") else "medio"
    if p.get("bk", "") in ("long_short", "mullet", "afro", "afro_curl", "bun", "bun_low", "knot") or p.get("sb", 0) >= .12 or p.get("tp", 0) >= .26 or fam in ("bob", "medio"):
        return "medio"
    return "curto"


def tamanho_novo(c):
    if c.get("locs"):
        mais = max(c["alto"] + [c["nuca"]]) if isinstance(c["alto"], list) else c["nuca"]
    else:
        mais = max(list(c["alto"]) + [c["nuca"], (c.get("tranca") or {}).get("cm", 0)])
    return "raspado" if mais <= 1.3 else ("curto" if mais <= 8 else ("medio" if mais <= 24 else "longo"))


def cabelos():
    nomes, peso, receita, fem = tabela(FACE, "HAIR_STYLES"), tabela(FACE, "STYLE_TEX_W"), tabela(RETRATO, "STYLE_P"), None
    t = FACE[FACE.index("const FEM_STYLE_W"):]
    fem = tabela(t, "FEM_STYLE_W")
    novos = len(nomes) - len(CABELOS)
    sai = []
    for i, n in enumerate(nomes):
        if i >= novos:
            c = CABELOS[i - novos]
            w = peso[i]
            sai.append((c["sexo"], tamanho_novo(c), FIOS[max(range(4), key=lambda k: w[k])], c["familia"], 1))
            continue
        ela = [d.get(i, 0.0) for d in fem]
        ele = peso[i]
        sexo = "f" if max(ela) >= .12 and max(ela) > 3 * max(ele) and max(ele) < .2 else ("m" if max(ela) < .05 else "")
        fam = familia_antiga(n, receita[i])
        if fam in ("bob", "pixie"):
            sexo = "f"
        soma = [a + b for a, b in zip(ela, ele)]
        f = FIOS[max(range(4), key=lambda k: soma[k])] if max(soma) > 0 else "liso"
        sai.append((sexo, tamanho_antigo(n, receita[i], fam), f, fam, 0))
    return nomes, sai


def barbas():
    nomes, partes = tabela(FACE, "BEARDS"), tabela(FACE, "BEARD_PARTS")
    novas = len(nomes) - len(BARBAS)
    sai = []
    for i, (n, p) in enumerate(zip(nomes, partes)):
        if i >= novas:
            b = BARBAS[i - novas]
            mm = max(b["bochecha"], b["costeleta"], b["mandibula"], b["queixo"])
            lados = max(b["bochecha"], b["mandibula"])
            bigode = b["bigode"] > 0
        else:
            ln = p.get("ln", 0.0)
            mm = 2 if p.get("tx", 1) == 0 or p.get("op", .9) < .5 else ln * 130
            lados = max(p.get("sd", 0), p.get("jw", 0)) * 10
            lados = 0 if max(p.get("sd", 0), p.get("jw", 0)) < .5 else mm
            bigode = bool(p.get("mu", 0))
        queixo = (BARBAS[i - novas]["queixo"] > 0) if i >= novas else (p.get("cn", 0) >= .45 or p.get("so", 0) >= .6)
        if n == "Sem barba":
            fam, tam = "limpo", "nenhuma"
        else:
            fam = "barba" if lados > 0 else ("cavanhaque" if queixo else ("bigode" if bigode else "costeleta"))
            tam = "sombra" if mm <= 4 else ("curta" if mm <= 16 else ("media" if mm <= 35 else "longa"))
            if fam == "barba" and tam == "sombra":
                fam = "por fazer"
        sai.append((tam, int(bigode), fam, int(i >= novas)))
    return nomes, sai


def main():
    hn, h = cabelos()
    bn, b = barbas()
    fams = sorted({x[3] for x in h})
    bf = sorted({x[2] for x in b})
    cod = lambda x: "%s%d%d%s%d" % (x[0] or "x", TAMANHOS.index(x[1]), FIOS.index(x[2]), chr(97 + fams.index(x[3])), x[4])
    bt = ["nenhuma", "sombra", "curta", "media", "longa"]
    cob = lambda x: "%d%d%s%d" % (bt.index(x[0]), x[1], chr(97 + bf.index(x[2])), x[3])
    linhas = lambda v, n: "\n".join('\t+ "%s"' % "".join(v[i:i + n]) for i in range(0, len(v), n)).replace("\t+ ", "\t", 1)
    t = '''class_name GroomCatalog
extends RefCounted
## Ficha de cada cabelo (`look.hs`) e barba (`look.bd`): para quem serve, comprimento, tipo de fio, família e se é do que se
## usa em 2026/27. O índice é o mesmo de FaceGen.HAIR_STYLES e FaceGen.BEARDS. Arquivo gerado por
## tools/cortes/catalogo_jogo.py: mude lá.

const SIZES := ["raspado", "curto", "medio", "longo"]
const STRANDS := ["liso", "ondulado", "cacheado", "crespo"]
const HAIR_KINDS := %s
const BEARD_SIZES := %s
const BEARD_KINDS := %s
## Cinco letras por cabelo: sexo (x = os dois), comprimento, fio, família e atual.
const HAIR := (
%s)
## Quatro letras por barba: tamanho, bigode, família e atual.
const BEARD := (
%s)


## {id, nome, sexo ("m", "f" ou ""), comprimento, fio, familia, atual}
static func hair(i: int) -> Dictionary:
	var at := clampi(i, 0, HAIR.length() / 5 - 1) * 5
	return {"id": at / 5, "nome": FaceGen.HAIR_STYLES[at / 5], "sexo": "" if HAIR[at] == "x" else HAIR[at], "comprimento": SIZES[int(HAIR[at + 1])],
		"fio": STRANDS[int(HAIR[at + 2])], "familia": HAIR_KINDS[HAIR.unicode_at(at + 3) - 97], "atual": HAIR[at + 4] == "1"}


## {id, nome, tamanho, bigode, familia, atual}
static func beard(i: int) -> Dictionary:
	var at := clampi(i, 0, BEARD.length() / 4 - 1) * 4
	return {"id": at / 4, "nome": FaceGen.BEARDS[at / 4], "tamanho": BEARD_SIZES[int(BEARD[at])], "bigode": BEARD[at + 1] == "1",
		"familia": BEARD_KINDS[BEARD.unicode_at(at + 2) - 97], "atual": BEARD[at + 3] == "1"}


static func hair_count() -> int:
	return HAIR.length() / 5


static func beard_count() -> int:
	return BEARD.length() / 4
''' % (str(fams).replace("'", '"'), str(bt).replace("'", '"'), str(bf).replace("'", '"'), linhas([cod(x) for x in h], 24), linhas([cob(x) for x in b], 30))
    open(SAIDA, "w", encoding="utf-8").write(t)
    from collections import Counter
    print(len(h), "cabelos", dict(Counter(x[0] or "os dois" for x in h)), dict(Counter(x[1] for x in h)))
    print(dict(Counter(x[3] for x in h)))
    print(len(b), "barbas", dict(Counter(x[0] for x in b)), dict(Counter(x[2] for x in b)))
    if "--lista" in sys.argv:
        for n, x in zip(hn, h):
            print(x, n)


if __name__ == "__main__":
    main()
