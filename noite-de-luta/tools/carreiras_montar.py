#!/usr/bin/env python3
"""Monta data/world/carreiras.json: a carreira inteira, luta a luta, de cada atleta real do jogo.

    python3 tools/carreiras_montar.py CACHE [--conferir]

Lê o cache de `carreiras_baixar.py` e junta três fontes, sem repetir a mesma noite:
- as lutas no UFC de `lutas_ufc.json` (UFCStats: detalhe do golpe, cinturão e categoria);
- a carreira do Sherdog (tudo o que veio antes, entre e depois do UFC, e as outras ligas);
- as de `lutas_ligas.json` (ESPN) quando o Sherdog não tem a pessoa ou perde alguma luta.

Saída compacta (o jogo abre uma lista só quando alguém olha para ela, ver RealBouts):
{"p": [quem só tem o recorte], "ev": [eventos], "de": [detalhes], "a": {chave: "luta;luta;..."}}, a chave é o `ufcstats` do
atleta ou a chave dele nas ligas ("Nome|Sobrenome" ou `chave_ligas`). Cada luta, com campos
separados por "~": data AAAAMMDD, V/D/E/S, adversário, método, detalhe (índice), round, m:ss, evento
(índice), cinturão e categoria (como em lutas_ufc.json) e chave do adversário quando ele também está
no jogo e a mesma noite aparece nas duas fichas ("s:N" para quem só está em arquivo_mma.json).
"""
import json
import re
import sys
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from carreiras_baixar import WORLD, atletas, cartel, ficha, norm, pagina  # noqa: E402
from lutas_ufc import ARMA, SUB_PT  # noqa: E402
from repertorio_real import weapon  # noqa: E402

FIM = "2026-12-20"
METODO = {"KO": "K", "TKO": "T", "FIN": "F", "DEC": "D", "EMP": "E", "SR": "S", "DQ": "Q"}
SUBS = [("rear-naked", "mata_leao"), ("rear naked", "mata_leao"), ("standing guillotine", "guilhotina"), ("guillotine", "guilhotina"),
        ("arm-triangle", "katagatame"), ("arm triangle", "katagatame"), ("von flue", "katagatame"), ("triangle armbar", "triangulo"),
        ("triangle", "triangulo"), ("armbar", "chave_braco"), ("arm bar", "chave_braco"), ("d'arce", "darce"), ("brabo", "darce"),
        ("anaconda", "anaconda"), ("kimura", "kimura"), ("heel hook", "chave_calcanhar"), ("kneebar", "chave_joelho"), ("knee bar", "chave_joelho"),
        ("achilles", "botinha"), ("ankle", "botinha"), ("toe hold", "botinha"), ("neck crank", "neck_crank"), ("ezekiel", "ezekiel"),
        ("twister", "twister"), ("americana", "americana"), ("keylock", "americana"), ("omoplata", "omoplata"), ("north-south", "norte_sul"),
        ("scarf hold", "katagatame"), ("bulldog", "guilhotina")]


def tipo(res, texto):
    """[resultado, método, detalhe, arma, onde, finalização] de um texto do Sherdog ("TKO (Punches)")."""
    low = texto.lower()
    dentro = low[low.find("(") + 1:low.rfind(")")] if "(" in low else ""
    r = {"win": "V", "loss": "D", "draw": "E", "nc": "SR"}.get(res, "SR")
    if r == "SR" or low.startswith("nc") or "no contest" in low:
        return ["SR", "SR", "sem resultado", "", "", ""]
    if r == "E":
        return ["E", "EMP", "empate" + (" dividido" if "split" in low else " majoritário" if "majority" in low else ""), "", "", ""]
    if low.startswith("dq") or low.startswith("disq"):
        return [r, "DQ", "desclassificação", "", "", ""]
    if low.startswith("decision") or low.startswith("technical decision"):
        k = "dividida" if "split" in low else "majoritária" if "majority" in low else "unânime"
        return [r, "DEC", "decisão " + k, "", "", ""]
    # "TKO (Submission to Punches)" é nocaute técnico: desistiu apanhando.
    if "submission" in low and not low.startswith("tko") and "punches" not in dentro and "strikes" not in dentro and "elbows" not in dentro:
        s = next((k for t, k in SUBS if t in dentro), "")
        return [r, "FIN", "finalização (%s)" % SUB_PT[s] if s else "finalização", "", "", s]
    if "doctor" in low or "cut" in dentro:
        return [r, "TKO", "interrupção médica", "", "", ""]
    if "corner" in low or "retire" in low or "exhaustion" in low:
        return [r, "TKO", "desistência no córner", "", "", ""]
    if "injury" in low:
        return [r, "TKO", "lesão", "", "", ""]
    if low.startswith(("ko", "tko")) or "submission" in low:
        chao = "ground" in dentro or low.startswith("submission") or "submission to" in low or "slam" in dentro
        arma, onde = weapon(dentro.replace("strikes", "punches") + (" ground" if chao else ""))
        if not arma and "body kick" in dentro:
            arma = "chute_corpo"
        if not arma and "kick" in dentro:
            arma = "chute_alto"
        if chao and arma not in ("soco", "soco_corpo", "cotovelada"):
            arma = ""
        kind = "TKO" if low.startswith("tko") or chao else "KO"
        if arma:
            return [r, kind, "nocaute (%s)" % (ARMA.get(arma, "socos") + (" no chão" if chao else "")), arma, "chao" if chao else onde, ""]
        return [r, kind, "nocaute técnico" if kind == "TKO" else "nocaute", "", "chao" if chao else "", ""]
    return [r, "DEC", "decisão", "", "", ""]


def dia(s):
    return date(int(s[:4]), int(s[5:7]), int(s[8:10])).toordinal()


GRANDES = ("UFC", "PFL", "Bellator", "ONE", "Rizin", "KSW", "Oktagon", "ACA", "ACB", "Cage Warriors", "LFA", "Brave", "UAE Warriors", "Invicta")


def nome_evento(s):
    """O nome curto da noite: "UFC 281 - Adesanya vs. Pereira" vira "UFC 281: Adesanya vs. Pereira" e
    "Oktagon MMA - Oktagon 68: Todev vs. Fleury", "Oktagon 68: Todev vs. Fleury"."""
    s = s.replace("~", "-").replace(";", ",")
    s = re.sub(r"^One (?=(Championship|Fighting|Friday|Fight Night|on|\d))", "ONE ", s)
    if " - " not in s:
        return s
    a, b = s.split(" - ", 1)
    if a.startswith("Dana White"):
        return "Dana White's " + b.replace("Dana White's ", "")
    if re.match(r"[^:]*\d[^:]*:", b) and not re.search(r"\d", a):
        return b
    na, nb = re.search(r"(\d+)\D*$", a), re.search(r"(\d+)\D*$", b)
    if nb and " vs" not in b and (not na or na.group(1) == nb.group(1)):
        return a if na and a.startswith(GRANDES) else b
    return a + ": " + b


def relogio(s):
    return s if re.match(r"^\d{1,2}:\d\d$", s) and s.strip("0:") else "5:00"


def junta(e, sherdog, ufc, liga):
    """A carreira de uma pessoa, da estreia à última, sem a mesma noite duas vezes."""
    out = []
    for d, r, rival, sid, met, rnd, tm, ev in sherdog:
        if not d or d > FIM or r not in ("win", "loss", "draw", "nc"):
            continue
        t = tipo(r, met)
        out.append({"d": d, "r": t[0], "o": "Adversário não identificado" if rival.lower().startswith("unknown") else rival, "sid": sid, "m": t[1], "t": t[2], "rd": max(1, min(9, int(rnd))) if rnd.isdigit() else 1,
                    "tm": relogio(tm), "ev": re.sub(r"^One (?=\d)", "ONE ", nome_evento(ev)), "b": 0, "div": "", "uid": "", "x": t[3:]})
    for fonte, linhas in (("u", ufc), ("l", liga)):
        for f in linhas:
            if f[0] > FIM:
                continue
            # A mesma noite: até três dias de fuso ou de registro e o mesmo resultado ou rival.
            alvo = None
            for x in out:
                if abs(dia(x["d"]) - dia(f[0])) <= 3:
                    a, b = set(norm(x["o"]).split()), set(norm(f[2]).split())
                    if a & b or (x["r"] == f[1] and (len(out) < 3 or not ({"adversario"} & a) and f[7][:3] == x["ev"][:3])):
                        alvo = x
                        break
                    if "adversario" in a:
                        alvo = x
                        break
            uid = f[9] if len(f) > 9 else ""
            div = f[10] if len(f) > 10 else ""
            if alvo is None:
                if fonte == "l" and sherdog:
                    # A ESPN repete lutas com data errada: a mesma dupla no mesmo ano já está na lista.
                    if any(set(norm(x["o"]).split()) & set(norm(f[2]).split()) and abs(dia(x["d"]) - dia(f[0])) < 400 for x in out):
                        continue
                    # Luta que o Sherdog não tem (amadora, exibição ou de homônimo) não entra.
                    continue
                out.append({"d": f[0], "r": f[1], "o": f[2], "sid": "", "m": f[3], "t": f[4], "rd": f[5], "tm": f[6], "ev": f[7], "b": f[8],
                            "div": div, "uid": uid, "x": ["", "", ""]})
                continue
            alvo["b"] = max(alvo["b"], f[8]) if fonte == "l" else f[8]
            alvo["div"] = div or alvo["div"]
            alvo["uid"] = uid
            if fonte == "u":
                alvo.update(d=f[0], r=f[1], o=f[2], m=f[3], t=f[4], rd=f[5], tm=f[6], ev=f[7])
    out.sort(key=lambda x: x["d"])
    return out


def placar(lutas):
    c = Counter(x["r"] for x in lutas)
    return [c["V"], c["D"], c["E"], c["SR"]]


def carreiras(cache):
    """{chave: {"e": linha, "div": categoria, "sid": número, "f": ficha do Sherdog, "l": lutas}}"""
    fichas = json.loads((cache / "fichas.json").read_text(encoding="utf8"))
    ufc = json.loads((WORLD / "lutas_ufc.json").read_text(encoding="utf8"))
    ligas = json.loads((WORLD / "lutas_ligas.json").read_text(encoding="utf8"))
    out, dono = {}, {}
    for k, e, div, arq in atletas():
        uid = e.get("ufcstats", "")
        chave = uid or k
        if chave in out:
            continue
        sid = fichas.get(k, "")
        f = ficha(pagina(cache, sid)) if sid else {}
        if sid and sid in dono:
            # Duas linhas do elenco na mesma página: a mesma pessoa com outra grafia, ou um parente
            # que a busca confundiu (os irmãos Solaja). Este fica sem a página.
            nome, dela = set(norm(e["nome"] + " " + e["sobrenome"]).split()), set(norm(f["nome"]).split())
            if not (nome <= dela or dela <= nome):
                sid, f = "", {}
        lutas = junta(e, f.get("lutas", []), ufc.get(uid, []) if uid else [], ligas.get(k, {}).get("lutas", []))
        if sid:
            dono.setdefault(sid, chave)
        if lutas:
            out[chave] = {"k": k, "e": e, "div": div, "arq": arq, "sid": sid, "f": f, "l": lutas}
    # Luta que o UFC anulou depois: a ficha do site já diz, o arquivo de estatísticas ainda não.
    fichas_ufc = json.loads((WORLD / "ufc_ativos.json").read_text(encoding="utf8"))["atletas"]
    for v in out.values():
        for u in fichas_ufc.get(norm(v["e"]["nome"] + " " + v["e"]["sobrenome"]).replace(" ", "-"), {}).get("ultimas", []):
            for x in v["l"]:
                if u["res"] == "SR" and x["r"] != "SR" and abs(dia(x["d"]) - dia(u["data"])) <= 2:
                    x.update(r="SR", m="SR", t="")
    # Quem é quem do outro lado, só quando a mesma noite está nas duas fichas.
    arquivo = json.loads((WORLD / "arquivo_mma.json").read_text(encoding="utf8"))["athletes"]
    datas = {c: {dia(x["d"]) for x in v["l"]} for c, v in out.items()}
    for c, v in out.items():
        for x in v["l"]:
            alvo = dono.get(x["sid"], "")
            if alvo and alvo != c and any(dia(x["d"]) + n in datas[alvo] for n in (-3, -2, -1, 0, 1, 2, 3)):
                x["uid"] = alvo
            elif x["uid"] and x["uid"] not in out:
                x["uid"] = ""
            if not x["uid"] and x["sid"] and "s:" + x["sid"] in arquivo:
                x["uid"] = "s:" + x["sid"]
    # A mesma luta tem a mesma noite nas duas fichas (as fontes divergem em um dia ou no fuso).
    for c in sorted(out):
        for x in out[c]["l"]:
            if x["uid"] not in out or x["uid"] <= c:
                continue
            for y in out[x["uid"]]["l"]:
                if y["uid"] == c and y["d"] != x["d"] and abs(dia(y["d"]) - dia(x["d"])) <= 3:
                    y["d"] = x["d"]
                    break
    for v in out.values():
        v["l"].sort(key=lambda x: x["d"])
    # Só fica ligado a uma ficha quem aparece nela na mesma noite.
    for c, v in out.items():
        for x in v["l"]:
            if x["uid"] in out and not any(y["uid"] == c and y["d"] == x["d"] for y in out[x["uid"]]["l"]):
                x["uid"] = ""
    return out


def main():
    cache = Path(sys.argv[1])
    dados = carreiras(cache)
    ev, de, linhas, diverge = {}, {}, {}, []
    for c in sorted(dados):
        v = dados[c]
        txt = []
        for x in v["l"]:
            campos = [x["d"].replace("-", ""), x["r"][0], x["o"].replace("~", "-").replace(";", ","), METODO.get(x["m"], "D"), str(de.setdefault(x["t"], len(de))),
                      str(x["rd"]), x["tm"], str(ev.setdefault(x["ev"], len(ev))), str(x["b"]), x["div"], x["uid"]]
            txt.append("~".join(campos).rstrip("~"))
        linhas[c] = ";".join(txt)
        quer = cartel(v["e"].get("cartel", ""))
        tem = placar(v["l"])
        if tem[:2] != quer[:2]:
            diverge.append((abs(tem[0] - quer[0]) + abs(tem[1] - quer[1]), v["k"], v["arq"], "carreira %s elenco %s" % (tem, v["e"].get("cartel"))))
    total = sum(len(v["l"]) for v in dados.values())
    print(len(dados), "atletas,", total, "lutas,", len(ev), "eventos;", len(diverge), "cartéis diferentes do elenco")
    for x in sorted(diverge, reverse=True)[:25]:
        print("  ", *x)
    por = defaultdict(lambda: [0, 0])
    for k, e, _d, arq in atletas():
        o = "ufc" if arq == "mundo_real" else e.get("org", "promessa")
        por[o][0] += 1
        por[o][1] += (e.get("ufcstats") or k) in dados
    print({o: "%d/%d" % (n[1], n[0]) for o, n in sorted(por.items(), key=lambda t: -t[1][0])})
    if "--conferir" in sys.argv:
        return
    corpo = ",\n".join(json.dumps(c, ensure_ascii=False) + ":" + json.dumps(linhas[c], ensure_ascii=False) for c in linhas)
    parcial = [c for c in linhas if not dados[c]["f"].get("lutas")]
    print(len(parcial), "só com o recorte do UFC ou da ESPN")
    (WORLD / "carreiras.json").write_text("{\"ate\":\"%s\",\n\"p\":%s,\n\"ev\":%s,\n\"de\":%s,\n\"a\":{\n%s\n}}\n" % (
        FIM, json.dumps(parcial, ensure_ascii=False, separators=(",", ":")), json.dumps(list(ev), ensure_ascii=False, separators=(",", ":")), json.dumps(list(de), ensure_ascii=False, separators=(",", ":")), corpo), encoding="utf8")


if __name__ == "__main__":
    main()
