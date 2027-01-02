#!/usr/bin/env python3
"""Casos do laboratório para cada defeito de movimento da lista: quedas, chão, giros, golpes, nocaute e clinch, lance a lance.

python3 tools/laboratorio/defeitos.py /tmp/defeitos.json
tools/laboratorio/foto.sh /tmp/defeitos.json /tmp/defeitos quedas 1
"""
import json
import sys

S = "solto"


def b(kind, side, pos, **more):
    q = pos.split(":")
    out = {"type": kind, "side": side, "pos": q[0], "g": q[1] if len(q) > 1 else "", "top": int(q[2]) if len(q) > 2 else -1}
    out.update(more)
    return out


def hit(side, k, z="head", ok=True, pos=S, **more):
    out = b("golpe", side, pos, k=k, z=z, hit=ok, dmg=0.8 if ok else 0.0, quality=0.8)
    if not ok:
        out["def"] = "block"
    out.update(more)
    return out


CASES = []


def case(name, length, beats, photos, a="gen:boxe", rival="gen:wrestling", **more):
    CASES.append(dict({"nome": name, "a": a, "b": rival, "modo": "lances", "s": round(length, 2), "semente": 4, "lances": beats,
                       "fotos": dict({"cam": "dupla"}, **photos)}, **more))


# Cada queda e a levantada dela.
def throws(name, which):
    t, beats = 0.8, []
    for td, g, side in which:
        beats.append([round(t, 2), b("queda", side, "chao:%s:%d" % (g, side), td=td, ok=True)])
        beats.append([round(t + 3.4, 2), b("levanta", 1 - side, S)])
        t += 5.6
    case(name, t + 5, beats, {"de": 0.6, "ate": round(t, 2), "cada": 12})


throws("quedas", [("duas_pernas", "guarda", 1), ("single", "meia", 0), ("trip", "lateral", 1)])
throws("quedas2", [("suplex", "lateral", 0), ("quadril", "lateral", 1), ("corpo", "meia", 0)])
case("defende", 11, [[0.8, b("queda", 0, S, td="duas_pernas", ok=False)], [3.2, b("queda", 1, S, td="single", ok=False)]], {"de": 0.6, "ate": 6, "cada": 9})
case("chao", 27, [
    [0.8, b("queda", 0, "chao:guarda:0", td="baiana", ok=True, dist=2)], [4.0, b("gnp", 0, "chao:guarda:0", gk="martelo", hit=True, dmg=0.6, z="head")],
    [6.0, b("passa", 0, "chao:meia:0")], [8.5, b("passa", 0, "chao:lateral:0")], [11.0, b("passa", 0, "chao:montada:0")],
    [13.0, b("gnp", 0, "chao:montada:0", gk="soco", hit=True, dmg=0.8, z="head")], [13.6, b("gnp", 0, "chao:montada:0", gk="martelo", hit=True, dmg=0.8, z="head")],
    [15.5, b("passa", 0, "chao:costas:0")], [18.5, b("levanta", 1, S)]], {"de": 0.6, "ate": 21.5, "cada": 15})


# Golpes, um a cada tanto, trocando de atleta.
def strikes(name, which, gap=1.5, each=6, **more):
    beats = [[round(0.8 + gap * n, 2), hit(n % 2, *row)] for n, row in enumerate(which)]
    end = 0.8 + gap * len(which)
    case(name, end + 5, beats, {"de": 0.7, "ate": round(end, 2), "cada": each}, **more)


strikes("giros", [("chute_rodado",), ("chute_giratorio", "body"), ("chute_meia_lua",), ("cotovelada_giratoria",), ("backfist",), ("chute_rodado", "head", False)],
        1.8, a="gen:muay_thai", rival="gen:karate")
strikes("socos", [("jab",), ("direto",), ("gancho",), ("uppercut",), ("overhand",), ("gancho_costela", "body"), ("cotovelada",)], 1.3)
strikes("chutes", [("chute_baixo", "leg"), ("chute_corpo", "body"), ("chute_alto",), ("chute_frontal", "body"), ("joelhada", "body"), ("joelhada_voadora",), ("chute_lateral", "body")], 1.5)

case("kd", 13, [[0.8, hit(0, "gancho", rock=[0.0, 0.9])], [1.2, b("kd", 0, S, k="gancho", next_guard="")]], {"de": 0.7, "ate": 8, "cada": 9})
case("kd_chute", 13, [[0.8, hit(1, "chute_alto", rock=[0.9, 0.0])], [1.2, b("kd", 1, S, k="chute_alto", next_guard="")]], {"de": 0.7, "ate": 8, "cada": 9})


def knockout(style, k, z="head", m="KO", name="", **more):
    case(name or "ko_" + style, 14, [[0.8, hit(0, "jab")], [1.3, b("golpe", 0, S, k=k, z=z, hit=True, dmg=2.0, dist=2, rock=[0.0, 0.8])],
                                     [1.35, b("fim", 0, S, m=m, ko=style, **more)]], {"de": 1.0, "ate": 8.5, "cada": 12})


knockout("costas", "direto")
knockout("apaga", "chute_alto")
knockout("cara", "gancho")
knockout("em_pe", "gancho", m="TKO")
knockout("costas", "cruzado", name="ko_segue", follow=3, shock=1.2)

CL = "clinch"
case("clinch", 21, [
    [0.8, b("clinch", 0, CL, control=0, grip="nuca", tie=0.7, plum=True)], [3.5, hit(0, "joelhada_curta", "body", pos=CL, control=0, grip="nuca", tie=0.5)],
    [5.0, b("clinch", 1, CL, control=1, grip="cintura", tie=0.7, switch=True)], [8.5, b("clinch", 0, CL, control=0, grip="esgrima", tie=0.5, switch=True)],
    [11.5, hit(0, "cotovelada", pos=CL, control=0, grip="esgrima", tie=0.5)], [13.0, b("solta", 0, S)]], {"de": 0.6, "ate": 15, "cada": 15})

if __name__ == "__main__":
    with open(sys.argv[1], "w") as f:
        json.dump(CASES, f, ensure_ascii=False, indent=1)
    print(" ".join(c["nome"] for c in CASES))
