#!/usr/bin/env python3
"""Refina os dados de partida de todos os atletas reais: nível, atributos, estilo e personalidade.

    python3 tools/atletas_refino.py CACHE PASTA_DOS_CSVS REFERENCIA.json [--wiki=ARQUIVO] [--ver=NOME,NOME]

CACHE é o de `carreiras_baixar.py`; os CSVs são os do UFCStats; REFERENCIA é o que `atletas_dump.gd`
gravou antes do refino (dá a régua do jogo: a média e o desvio de cada atributo e a escada de níveis
de cada categoria do UFC). ARQUIVO é o texto das fichas da Wikipedia (estilo, faixas, base de luta).

Grava data/world/atletas_refino.json, uma linha por atleta (chave `ufcstats` ou a das ligas):
- `n`: nível de partida. Sai da força contra a qualidade dos rivais (`carreiras_forca.py`), na mesma
  régua para todas as ligas; no UFC, o ranking oficial também pesa.
- `a`: os 18 atributos, na ordem de Fighter.ATTRS. Cada um tem provas próprias (volume, pontaria,
  quedas, controle e knockdowns do UFCStats descontado o rival; método, round e golpe de cada
  vitória e derrota da carreira), somadas à escola, à idade e ao corpo. Prova curta pesa pouco.
- `e`, `e2`: arte de formação e segunda arte. `t`: os dois traços. `b`: base canhota (1), destra (0)
  ou que alterna (2). `r`: repertório de quem não tem números do UFC. `p`: potencial.
- `nasc`, `alt`, `ap`: nascimento, altura e apelido do Sherdog para quem não tem no elenco; `eq` é a
  equipe do perfil (página `s`), lida por `academias_build.py`.
O que está escrito à mão no elenco sempre prevalece, no jogo (`RealRefino`) e aqui.
"""
import csv
import hashlib
import json
import math
import re
import sys
import statistics as st
from collections import Counter, defaultdict
from datetime import date, datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from carreiras_baixar import WORLD, cartel, norm  # noqa: E402
from carreiras_forca import circuito, forca, partidas  # noqa: E402
from carreiras_montar import carreiras, dia  # noqa: E402
from lutas_ligas import profile_of  # noqa: E402

HOJE = date(2026, 12, 21)
ATTRS = ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa", "queda", "def_queda", "por_cima", "por_baixo", "finalizacao",
         "def_finalizacao", "forca", "velocidade", "cardio", "queixo", "coracao", "qi"]
STYLES = json.loads((WORLD / "styles.json").read_text(encoding="utf8"))["bases"]
FAM = {k: v["family"] for k, v in STYLES.items()}
CHUTE = ("chute_alto", "chute_corpo", "chute_baixo", "chute_giratorio")
GUARDA = ("triangulo", "chave_braco", "omoplata")
PERNA = ("chave_calcanhar", "chave_joelho", "botinha")
MEDICO = ("lesão", "interrupção médica", "desistência no córner")


def sorte(*partes):
    """Número fixo de 0 a 1 para um atleta (o mesmo em toda rodada)."""
    return int(hashlib.md5("|".join(map(str, partes)).encode()).hexdigest()[:8], 16) / 0xFFFFFFFF


def nivel_de(a):
    """A conta de Fighter.level() em GDScript."""
    g = dict(zip(ATTRS, a))
    s = (g["maos"] + g["chutes"] + g["potencia"] + g["clinch"] + g["movimentacao"] + g["defesa"]) / 6
    r = (g["queda"] + g["def_queda"] + g["por_cima"]) / 3
    j = (g["por_baixo"] + g["finalizacao"] + g["def_finalizacao"]) / 3
    f = (g["forca"] + g["velocidade"] + g["cardio"] + g["queixo"] + g["coracao"] + g["qi"]) / 6
    d = (g["defesa"] + g["def_queda"] + g["def_finalizacao"] + g["queixo"]) / 4
    return max(s, r, j) * 0.34 + (s + r + j) / 3 * 0.26 + f * 0.24 + d * 0.16


# --- UFCStats por luta, descontado o rival ------------------------------------------------------

def de(txt):
    m = re.match(r"(\d+) of (\d+)", txt or "")
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)


def segundos(t):
    m = re.match(r"(\d+):(\d+)", t or "")
    return int(m.group(1)) * 60 + int(m.group(2)) if m else 0


CAMPOS = ("sig", "tent", "cab", "corpo", "perna", "dist", "clinch", "chao", "td", "tdt", "sub", "kd", "ctrl")


def numeros_ufc(pasta, uids):
    """{uid: {métrica: valor por 15 min, com o rival descontado}} e o tempo de luta de cada um."""
    pasta = Path(pasta)
    le = lambda n: csv.DictReader(open(pasta / (n + ".csv"), encoding="utf8"))
    tempo = {}
    for r in le("ufc_fight_results"):
        fmt = [int(x) for x in re.findall(r"\d+", r["TIME FORMAT"].split("(")[-1])] or [5]
        rd = int(r["ROUND"])
        tempo[r["EVENT"].strip(), r["BOUT"].strip()] = (rd, segundos(r["TIME"]), fmt)
    rounds = defaultdict(dict)
    for r in le("ufc_fight_stats"):
        if not r["ROUND"].startswith("Round"):
            continue
        sig, cab, corpo, perna, dist, cl, ch, td = (de(r[k]) for k in ("SIG.STR.", "HEAD", "BODY", "LEG", "DISTANCE", "CLINCH", "GROUND", "TD"))
        v = dict(zip(CAMPOS, (sig[0], sig[1], cab[0], corpo[0], perna[0], dist[0], cl[0], ch[0], td[0], td[1],
                              int(float(r["SUB.ATT"] or 0)), int(float(r["KD"] or 0)), segundos(r["CTRL"]))))
        rounds[r["EVENT"].strip(), r["BOUT"].strip()][norm(r["FIGHTER"]), int(r["ROUND"].split()[1])] = v
    # Homônimos no UFCStats (dois Bruno Silva, dois Jean Silva): separa pela noite da luta.
    datas = {r["EVENT"].strip(): datetime.strptime(r["DATE"], "%B %d, %Y").date().isoformat() for r in le("ufc_event_details") if r["DATE"]}
    donos = defaultdict(dict)
    for uid, (nome, noites) in uids.items():
        for n in noites:
            donos[n].setdefault(norm(nome), uid)
    total, contra, lutas = defaultdict(Counter), defaultdict(Counter), []
    for (ev, bout), r in rounds.items():
        par = [norm(x) for x in bout.split(" vs. ")]
        if len(par) != 2 or (ev, bout) not in tempo:
            continue
        rd, fim, fmt = tempo[ev, bout]
        dur = lambda n: fim if n == rd else 300
        ids = [donos.get(datas.get(ev, ""), {}).get(n, "n:" + n) for n in par]
        s = [Counter(), Counter()]
        for i, n in enumerate(par):
            for q in range(1, rd + 1):
                v = r.get((n, q))
                if v:
                    s[i].update(v)
                    # Ritmo do começo contra o do fim, só em luta que chegou ao terceiro round.
                    if rd >= 3 and dur(q) > 120:
                        s[i]["ini" if q == 1 else "fim_%d" % q] += v["tent"] * 300 / dur(q)
        t = sum(dur(q) for q in range(1, rd + 1))
        ano = datas.get(ev, "2010")
        peso = math.exp(-(HOJE.toordinal() - dia(ano)) / 365.25 / 5) if len(ano) == 10 else 0.1
        lutas.append((ids, s, t, peso))
    # Média do que cada um cede e faz, para descontar o rival.
    geral, gt = Counter(), 0
    for ids, s, t, _p in lutas:
        for i in (0, 1):
            for k in CAMPOS:
                total[ids[i]][k] += s[i][k]
                contra[ids[i]][k] += s[1 - i][k]
                geral[k] += s[i][k]
            total[ids[i]]["t"] += t
            gt += t
    media = {k: geral[k] / gt for k in CAMPOS}

    def tende(quem, k, lado):
        d = lado[quem]
        return (d[k] + media[k] * 2400) / (total[quem]["t"] + 2400) / media[k]
    out = {}
    por = defaultdict(list)
    for ids, s, t, p in lutas:
        for i in (0, 1):
            if ids[i] in uids:
                por[ids[i]].append((s[i], s[1 - i], ids[1 - i], t, p))
    for uid, fs in por.items():
        tt = sum(t * p for *_x, t, p in fs)
        m = {}
        for k in CAMPOS:
            # O que ele faz contra o que o rival costuma ceder; o que ele cede contra o que o rival costuma fazer.
            esp = sum(t * p * media[k] * tende(o, k, contra) for _a, _b, o, t, p in fs)
            esc = sum(t * p * media[k] * tende(o, k, total) for _a, _b, o, t, p in fs)
            m[k] = (sum(a[k] * p for a, *_r, p in fs) + media[k] * 1200) / (esp + media[k] * 1200)
            m["c_" + k] = (sum(b[k] * p for _a, b, *_r, p in fs) + media[k] * 1200) / (esc + media[k] * 1200)
        soma = lambda k, j=0: sum(f[j][k] * f[4] for f in fs)
        m["acerto"] = (soma("sig") + 45) / (soma("tent") + 100)
        m["defende"] = 1 - (soma("sig", 1) + 45) / (soma("tent", 1) + 100)
        m["td_acerto"] = (soma("td") + 3.8) / (soma("tdt") + 10)
        m["td_defende"] = 1 - (soma("td", 1) + 3.8) / (soma("tdt", 1) + 10)
        m["f_perna"] = (soma("perna") + 7) / (soma("sig") + 60)
        m["f_clinch"] = (soma("clinch") + 7) / (soma("sig") + 60)
        m["f_chao"] = (soma("chao") + 9) / (soma("sig") + 60)
        m["f_dist"] = (soma("dist") + 44) / (soma("sig") + 60)
        # Knockdown sofrido por golpe na cabeça recebido: o queixo.
        m["cai"] = (soma("kd", 1) + 0.6) / (soma("cab", 1) + 90)
        ini = sum(f[0]["ini"] * f[4] for f in fs)
        fim = [(sum(f[0]["fim_%d" % q] * f[4] for f in fs), sum(f[4] for f in fs if f[0]["fim_%d" % q])) for q in (3, 4, 5)]
        nl = sum(f[4] for f in fs if f[0]["ini"])
        pf = sum(x[1] for x in fim)
        m["folego"] = ((sum(x[0] for x in fim) / pf + 25) / (ini / nl + 25)) if nl and pf else 1.0
        m["min"] = sum(f[3] for f in fs) / 60
        m["tt"] = tt / 60
        m["n"] = len(fs)
        out[uid] = m
    return out


# --- Provas da carreira -------------------------------------------------------------------------

def provas(l, uid):
    """O que a lista de lutas mostra, com prior para carreira curta."""
    c = Counter()
    armas, fins = Counter(), Counter()
    ant = ""
    for x in l:
        r, m = x["r"], x["m"]
        if r == "SR":
            continue
        arma, onde, sub = x["x"] if x["x"] != ["", "", ""] or not x["t"] else ["", "", ""]
        if not arma and "(" in x["t"] and m in ("KO", "TKO"):
            arma, onde = arma_de(x["t"])
        if not sub and m == "FIN":
            sub = next((k for k, v in SUB_PT.items() if "(" + v + ")" in x["t"]), "")
        c["n"] += 1
        medico = x["t"] in MEDICO
        if r == "V":
            c["w"] += 1
            if m in ("KO", "TKO"):
                c["ko"] += 1
                if not medico:
                    c["ko1"] += x["rd"] == 1
                    c["chao"] += onde == "chao"
                    c["pe"] += onde != "chao"
                    if arma:
                        armas[arma] += 1
            elif m == "FIN":
                c["fin"] += 1
                c["fin1"] += x["rd"] == 1
                if sub:
                    fins[sub] += 1
            elif m == "DEC":
                c["dec"] += 1
                c["divw"] += "dividida" in x["t"]
            c["tarde"] += m in ("KO", "TKO", "FIN") and x["rd"] >= 3
            c["cinco"] += x["rd"] >= 4
            c["volta"] += ant == "D"
            c["cint"] += x["b"] in (1, 2)
        elif r == "D":
            c["l"] += 1
            c["ko_l"] += m in ("KO", "TKO") and not medico
            c["fin_l"] += m == "FIN"
            c["dec_l"] += m == "DEC"
            c["cedo_l"] += m in ("KO", "TKO", "FIN") and x["rd"] == 1
            c["cint_l"] += x["b"] in (1, 2)
            c["cinco_l"] += x["rd"] >= 4 and m == "DEC"
        ant = r
        c["r3"] += x["rd"] >= 3
        c["grande"] += circuito(x["ev"]) == 2
        c["liga"] += circuito(x["ev"]) == 1
    return c, armas, fins


from lutas_ufc import ARMA, SUB_PT  # noqa: E402
ARMA_INV = sorted(((v, k) for k, v in ARMA.items()), key=lambda t: -len(t[0]))


def arma_de(txt):
    dentro = txt[txt.find("(") + 1:txt.rfind(")")]
    onde = "chao" if "no chão" in dentro else "dist"
    for v, k in ARMA_INV:
        if dentro.startswith(v):
            return k, onde
    return "", onde


# --- Estilo -------------------------------------------------------------------------------------

PALAVRAS = [("combat sambo", "combat_sambo"), ("sambo", "sambo"), ("greco", "greco"), ("judo", "judo"), ("brazilian jiu", "bjj"), ("jiu-jitsu", "bjj"), ("jiu jitsu", "bjj"), ("bjj", "bjj"),
            ("ncaa", "folkstyle"), ("collegiate wrestling", "folkstyle"), ("freestyle wrestling", "wrestling"), ("wrestling", "wrestling"), ("wrestler", "wrestling"), ("muay thai", "muay_thai"), ("kickbox", "kickboxing"),
            ("kyokushin", "kyokushin"), ("karate", "karate"), ("taekwondo", "taekwondo"), ("tae kwon do", "taekwondo"), ("sanda", "sanda"), ("sanshou", "sanda"), ("wushu", "sanda"),
            ("boxing", "boxe"), ("boxer", "boxe"), ("luta livre", "luta_livre"), ("grappl", "nogi"), ("capoeira", "capoeira"), ("savate", "savate"), ("kudo", "kudo"), ("kung fu", "sanda"),
            ("catch", "catch"), ("shootfighting", "shootfighting"), ("shoot boxing", "kickboxing"), ("hapkido", "taekwondo"), ("sumo", "sumo")]


def artes(txt, *evita):
    """As artes citadas num texto, na ordem em que aparecem."""
    low = re.sub(r"mixed martial arts?|\bmma\b", " ", txt.lower())
    achou = {}
    for p, k in PALAVRAS:
        i = low.find(p)
        if i >= 0 and k not in achou and k not in evita:
            # "combat sambo" não conta também como "sambo"; "kickboxing" não conta como "boxing".
            if k == "sambo" and "combat_sambo" in achou or k == "wrestling" and ({"greco", "folkstyle"} & set(achou)) or p == "boxing" and low[max(0, i - 4):i] in ("kick", "oot ") and low.count("boxing") == low.count("kickboxing") + low.count("shoot boxing"):
                continue
            achou[k] = i
    return sorted(achou, key=achou.get)


def wiki_de(arquivo):
    """{sid: {"estilo": [...], "faixa": [...], "luta": texto, "bonus": n}} das fichas da Wikipedia."""
    out = {}
    for p in json.loads(Path(arquivo).read_text(encoding="utf8")).values():
        t = re.sub(r"<ref[^>]*/>|<ref.*?</ref>|<!--.*?-->", "", p["t"], flags=re.S)
        campo = lambda k: (re.search(r"^[ \t]*\|[ \t]*%s[ \t]*=[ \t]*([^\n]*)" % k, t, re.M) or [None, ""])[1]
        d = {"estilo": artes(re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", campo("style"))), "faixa": [], "alt": campo("stance").lower()}
        rk = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", campo("rank"))
        for parte in re.split(r"<br\s*/?>|\*|\n|;", rk):
            low = parte.lower()
            if "black" in low or "brown" in low or "master" in low or "dan" in low:
                d["faixa"] += artes(parte)
        lu = campo("wrestling")
        if lu:
            d["luta"] = "folkstyle" if re.search(r"ncaa|naia|njcaa|collegiate|division", lu, re.I) else "wrestling"
        b = 0
        for m in re.finditer(r"(?:Fight|Performance|Knockout|Submission) of the Night\]*'*\s*(?:\(([^)]{1,24})\))?", t):
            w = (m.group(1) or "one").lower()
            b = max(b, next((n for k, n in {"two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10}.items() if w.startswith(k)), 1))
        d["bonus"] = b
        d["fotn"] = len(re.findall(r"Fight of the Night", t))
        out[str(p["s"])] = d
    return out


LUTA_NACAO = {"RUS": "wrestling", "GEO": "wrestling", "ARM": "wrestling", "AZE": "wrestling", "KAZ": "wrestling", "KGZ": "wrestling", "UZB": "wrestling", "TJK": "wrestling", "IRN": "wrestling",
              "MGL": "bokh", "USA": "wrestling", "TUR": "wrestling", "BUL": "wrestling", "UKR": "wrestling", "MDA": "wrestling", "JPN": "judo", "KOR": "judo", "BRA": "bjj", "POL": "bjj", "FRA": "judo"}
TROCA_NACAO = {"BRA": "muay_thai", "THA": "muay_thai", "NED": "dutch_kb", "CHN": "sanda", "JPN": "kickboxing", "MEX": "boxe", "CUB": "boxe", "USA": "boxe", "GBR": "kickboxing", "ENG": "kickboxing",
               "IRL": "kickboxing", "FRA": "muay_thai", "KOR": "taekwondo", "PHI": "sanda", "ARG": "boxe", "PUR": "boxe"}


def estilo(e, c, armas, fins, num, wk, ufc_estilo, curado):
    """(arte de formação, segunda arte): curadoria, ficha publicada, números e o cartel, nesta ordem."""
    votos = Counter()
    escrito = e.get("estilo", "")
    manual = bool(e.get("tracos"))
    # A dupla escrita à mão no elenco vale inteira, com ou sem os traços.
    if escrito and (e.get("estilo2") or (manual and escrito != "mma")):
        return escrito, e.get("estilo2", "")
    if curado and curado[0] != "-":
        return curado[0], "" if curado[1] == "-" else curado[1]
    if escrito and escrito != "mma":
        votos[escrito] += 2.2
    if e.get("estilo2"):
        votos[e["estilo2"]] += 1.2
    for i, k in enumerate((wk or {}).get("estilo", [])[:4]):
        votos[k] += (2.6, 1.7, 1.0, 0.7)[i]
    for k in (wk or {}).get("faixa", []):
        votos[k] += 1.5
    if (wk or {}).get("luta"):
        votos[wk["luta"]] += 2.4
    for k in artes(ufc_estilo or ""):
        votos[k] += 1.8
    nac = e.get("pais", "")
    w = max(1, c["w"])
    # O que as vitórias mostram, dito na arte da terra de cada um.
    chaves = sum(fins.values())
    if c["fin"] >= 2:
        peso = 2.6 * c["fin"] / (w + 3) + 0.10 * min(8, c["fin"])
        votos["bjj" if nac in ("BRA", "POR", "USA", "ENG", "AUS", "IRL", "MEX", "CAN", "POL", "ITA", "ARG", "CHI", "PER", "COL", "ESP") else "nogi"] += peso
        if sum(fins[k] for k in PERNA) >= 2:
            votos["nogi"] += 1.0
        if chaves and sum(fins[k] for k in ("mata_leao", "katagatame", "guilhotina")) / chaves > 0.75 and nac in ("RUS", "GEO", "KAZ", "KGZ", "UZB", "TJK", "AZE", "ARM"):
            votos["wrestling"] += 0.8
    if c["chao"] >= 2:
        votos[LUTA_NACAO.get(nac, "wrestling") if LUTA_NACAO.get(nac) != "bjj" else "wrestling"] += 2.2 * c["chao"] / (w + 3) + 0.12 * min(6, c["chao"])
    pernas = sum(armas[a] for a in CHUTE)
    if pernas >= 1:
        votos[TROCA_NACAO[nac] if TROCA_NACAO.get(nac) in ("muay_thai", "dutch_kb", "sanda", "taekwondo", "kickboxing") else "kickboxing"] += 0.45 + 2.4 * pernas / (c["pe"] + 2)
    perto = armas["joelhada"] + armas["cotovelada"] + armas["joelhada_voadora"]
    if perto >= 1:
        votos["muay_thai"] += 0.4 + 2.0 * perto / (c["pe"] + 2)
    if c["pe"] >= 2:
        mao = armas["soco"] + armas["soco_corpo"]
        votos["boxe" if mao >= 2 * (pernas + perto) or TROCA_NACAO.get(nac) == "boxe" else TROCA_NACAO.get(nac, "kickboxing")] += 2.0 * c["pe"] / (w + 3) + 0.07 * min(8, c["pe"])
    if c["dec"] >= 4 and c["dec"] / w >= 0.6 and nac in ("RUS", "GEO", "KAZ", "KGZ", "UZB", "TJK", "AZE", "ARM", "USA", "MGL", "IRN"):
        votos["wrestling"] += 0.9
    if num and num["min"] >= 25:
        if num["td"] >= 1.35:
            votos["folkstyle" if "folkstyle" in votos else "wrestling"] += min(2.6, 1.3 * num["td"] - 0.7)
        if num["sub"] >= 1.5:
            votos["bjj" if nac in ("BRA", "USA", "ENG", "AUS") else "nogi"] += min(2.0, 0.8 * num["sub"])
        if num["f_perna"] >= 0.17:
            votos[TROCA_NACAO.get(nac, "kickboxing") if TROCA_NACAO.get(nac) != "boxe" else "kickboxing"] += min(2.4, num["f_perna"] * 7)
        if num["f_perna"] <= 0.085 and num["td"] < 1.2 and num["sig"] > 0.9:
            votos["boxe"] += 1.3
        if num["f_clinch"] >= 0.17 and num["td"] < 1.3:
            votos["muay_thai"] += 1.1
    # Artes irmãs contam juntas: quem luta sambo de combate não vira "wrestling" por ter derrubado.
    irmas = [("combat_sambo", ("sambo", "wrestling")), ("sambo", ("wrestling",)), ("folkstyle", ("wrestling",)), ("greco", ("wrestling",)), ("judo", ("wrestling",)), ("bjj", ("nogi",)), ("muay_thai", ("kickboxing",)),
             ("dutch_kb", ("kickboxing",)), ("sanda", ("kickboxing",)), ("karate", ("kickboxing",)), ("taekwondo", ("kickboxing",))]
    soma = Counter(votos)
    for k, outras in irmas:
        if votos[k] >= 1.5:
            for o in outras:
                soma[k] += 0.5 * votos[o]
                soma[o] -= 0.5 * votos[o]
    ordem = [k for k, v in soma.most_common() if v > 0 and k in STYLES]
    if not ordem or soma[ordem[0]] < 0.85:
        # Cartel curto: fica formado no MMA, com a segunda arte que apareceu.
        return "mma", ordem[0] if ordem and soma[ordem[0]] >= 0.45 else ""
    a = ordem[0]
    par = {k: g for g, ks in {"x": ("bjj", "nogi", "luta_livre"), "y": ("wrestling", "folkstyle", "greco"), "z": ("kickboxing", "muay_thai", "dutch_kb"), "s": ("sambo", "combat_sambo")}.items() for k in ks}
    b = next((k for k in ordem[1:] if soma[k] >= 0.75 and k != "mma" and (par.get(k) is None or par.get(k) != par.get(a))), "")
    # Empate técnico entre em pé e chão, sem escola escrita, é de quem se formou no MMA.
    if b and not (wk or {}).get("estilo") and escrito in ("", "mma") and FAM[a] != FAM[b] and soma[b] > 0.88 * soma[a] and soma[a] < 1.9:
        return "mma", a
    return a, b


# --- Personalidade ------------------------------------------------------------------------------

CLASH = [("falastrao", "humilde"), ("disciplinado", "preguicoso"), ("frio", "nervoso"), ("mercenario", "guerreiro"), ("festeiro", "disciplinado"), ("festeiro", "obcecado"),
         ("obcecado", "preguicoso"), ("cauteloso", "guerreiro"), ("cauteloso", "matador"), ("cauteloso", "showman"), ("leal", "mercenario"), ("lider", "preguicoso")]
CALADOS = ("RUS", "KAZ", "KGZ", "UZB", "TJK", "TKM", "JPN", "KOR", "CHN", "MGL", "AZE", "GEO", "ARM")
FALANTES = ("USA", "ENG", "IRL", "BRA", "MEX", "AUS", "WAL", "SCO", "NIR", "FRA")


def tracos(nome, e, c, armas, l, base, idade, f, wk, casas, curado, rel):
    """Dois traços pelo que a carreira mostra. Só traços neutros ou bons saem dos dados."""
    if len(e.get("tracos", [])) >= 2:
        return e["tracos"][:2]
    if curado and curado[2] != "-":
        return curado[2].split()
    n, w = max(1, c["n"]), max(1, c["w"])
    fim = c["ko"] + c["fin"]
    anos = max(1.0, (dia(l[-1]["d"]) - dia(l[0]["d"])) / 365.25) if l else 1.0
    ritmo = n / anos
    p = {}
    p["matador"] = 2.6 * c["ko"] / (w + 2) + 1.4 * (c["ko1"] + c["fin1"]) / (w + 2) - 0.75
    p["guerreiro"] = 0.30 * min(4, c["volta"]) + 1.4 * (c["dec_l"] + c["tarde"]) / (n + 3) + 0.03 * min(35, n) - 0.55
    p["frio"] = 0.55 * min(4, c["cint"]) + 1.1 * c["cinco"] / (w + 3) + 1.3 * max(0.0, w / n - 0.75) + 0.10 * c["divw"] - 0.35
    p["estrategista"] = 1.5 * (c["dec"] + 0.5 * c["cinco"]) / (w + 3) + (0.45 if FAM.get(base) == "agarrada" else 0.0) + 0.02 * min(25, n) - 0.55
    p["disciplinado"] = 1.2 * max(0.0, w / n - 0.6) + 0.30 * min(1.6, ritmo / 2) + (0.25 if e.get("pais") in CALADOS else 0.0) - 0.15
    p["obcecado"] = 0.45 * max(0.0, ritmo - 2.4) + (0.55 if idade and idade <= 24 and n >= 8 else 0.0) + (0.35 if FAM.get(base) == "agarrada" and w / n > 0.8 else 0.0) - 0.05
    p["showman"] = 0.9 * (armas["chute_giratorio"] + armas["backfist"] + armas["joelhada_voadora"]) + 0.16 * min(6, (wk or {}).get("bonus", 0)) + 0.8 * fim / (w + 2) - 0.7 + (0.18 if e.get("pais") in FALANTES else -0.2)
    p["humilde"] = 0.35 + (0.25 if e.get("pais") in CALADOS else 0.0) + 0.25 * (n < 8)
    p["leal"] = 0.30 + (0.55 if casas <= 2 and n >= 8 else 0.0) - 0.04 * max(0, casas - 4)
    p["lider"] = -0.55 + (0.5 if idade and idade >= 34 else 0.0) + 0.22 * min(4, c["cint"]) + 0.012 * min(45, n)
    p["cauteloso"] = 2.6 * max(0.0, c["dec"] / w - 0.55) * (w >= 5) + 0.6 * max(0.0, 0.2 - fim / w) * 4 * (w >= 5) - 0.45
    p["falastrao"] = -0.25 + (0.35 if e.get("pais") in FALANTES else -0.35) + 0.5 * fim / (w + 2) + 0.25 * (w / n > 0.8) + (0.15 if FAM.get(base) == "trocacao" else 0.0)
    p["mercenario"] = -0.55 + 0.085 * max(0, casas - 5) + 0.010 * min(50, n)
    # A mesma carreira não dá a mesma pessoa: um sorteio fixo por nome desempata.
    for k in p:
        p[k] = (p[k] - rel.get(k, (0, 1))[0]) / rel.get(k, (0, 1))[1] + 0.95 * (sorte(nome, "traço", k) - 0.5) * 2
    if rel == {}:
        return p
    out = []
    for k in sorted(p, key=p.get, reverse=True):
        if not any({k, o} == set(x) for o in out for x in CLASH):
            out.append(k)
        if len(out) == 2:
            break
    return out


# --- Montagem -----------------------------------------------------------------------------------

def z_de(vals):
    v = sorted(vals)
    corte = v[len(v) // 50:len(v) - len(v) // 50] or v
    m, d = st.mean(corte), st.pstdev(corte) or 1.0
    return lambda x: max(-2.6, min(2.6, (x - m) / d))


def main():
    cache, pasta, ref = Path(sys.argv[1]), sys.argv[2], json.loads(Path(sys.argv[3]).read_text(encoding="utf8"))
    opt = dict(a[2:].split("=", 1) for a in sys.argv[4:] if a.startswith("--") and "=" in a)
    dados = carreiras(cache)
    lutas = partidas(dados, pasta)
    forcas = forca(lutas, HOJE.toordinal())
    wk = wiki_de(opt["wiki"]) if "wiki" in opt else {}
    curadoria = {}
    for linha in (Path(__file__).parent / "atletas_curadoria.tsv").read_text(encoding="utf8").splitlines():
        if linha and not linha.startswith("#"):
            nome, *resto = linha.split("\t")
            curadoria[nome] = resto
    perfis = {}
    for a in json.loads((WORLD / "perfis_ufc.json").read_text(encoding="utf8"))["atletas"].values():
        perfis[a.get("ufcstats", "")] = a
    rank = {}
    for div, lst in json.loads((WORLD / "ufc_rankings.json").read_text(encoding="utf8"))["categorias"].items():
        for p in lst:
            rank[p["ficha"], div] = int(p["rank"])
    refs = {}
    for a in ref:
        refs[a["chave"]] = a
    ufcnum = numeros_ufc(pasta, {c: (nome_ufc(v), {x["d"] for x in v["l"] if circuito(x["ev"]) == 2}) for c, v in dados.items() if any(circuito(x["ev"]) == 2 for x in v["l"])})
    pess = {}
    for c, v in dados.items():
        e, f = v["e"], v["f"]
        nome = (e["nome"] + " " + e["sobrenome"]).strip()
        r = refs.get(e["nome"] + "|" + e["sobrenome"])
        nasc = int(e.get("nascimento") or (f.get("nasc") or "0")[:4] or 0)
        cc, armas, fins = provas(v["l"], c)
        pess[c] = {"v": v, "e": e, "nome": nome, "r": r, "idade": 2026 - nasc if nasc > 1950 else 0, "c": cc, "armas": armas, "fins": fins, "num": ufcnum.get(c),
                   "wk": wk.get(v["sid"], {}), "div": (r or {}).get("div", v["div"]), "f": forcas.get(c, (0.0, 0.0)), "cur": curadoria.get(nome),
                   "casas": len({casa(x["ev"]) for x in v["l"]})}
        p = pess[c]
        p["base"], p["base2"] = estilo(e, cc, armas, fins, p["num"], p["wk"], perfis.get(c, {}).get("estilo") or "", p["cur"])
        p["ufc"] = bool(r and r["ufc"])
    niveis(pess, rank)
    atributos(pess, ref)
    # Traços: primeiro a régua do elenco inteiro (para nenhum sair em metade dos nomes), depois a escolha.
    arg = lambda p, rel: tracos(p["nome"], p["e"], p["c"], p["armas"], p["v"]["l"], p["base"], p["idade"], p["f"], p["wk"], p["casas"], p["cur"], rel)
    brutos = [q for q in (arg({**p, "cur": None, "e": {k: x for k, x in p["e"].items() if k != "tracos"}}, {}) for p in pess.values()) if isinstance(q, dict)]
    media = {k: st.mean(b[k] for b in brutos) for k in brutos[0]}
    desvio = {k: st.pstdev([b[k] for b in brutos]) or 1 for k in media}
    # Quanto cada traço deve aparecer (parte dos atletas que o têm): o alvo sobe ou desce até chegar lá.
    parte = {"guerreiro": .24, "disciplinado": .22, "matador": .21, "estrategista": .21, "humilde": .20, "frio": .16, "leal": .15, "showman": .11, "obcecado": .11, "lider": .09, "falastrao": .08,
             "cauteloso": .07, "mercenario": .05}
    alvo = dict.fromkeys(media, 0.0)
    for _ in range(14):
        rel = {k: (media[k] - alvo[k] * desvio[k], desvio[k]) for k in media}
        for p in pess.values():
            p["t"] = arg(p, rel)
        conta = Counter(t for p in pess.values() for t in p["t"])
        for k in alvo:
            alvo[k] += 0.45 * math.log(parte[k] * len(pess) / max(1, conta[k]))
    grava(pess)
    resumo(pess, opt.get("ver", ""))


def nome_ufc(v):
    # A grafia do UFCStats é a que os rivais trazem nas lutas; na falta, a do elenco.
    return NOMES_UFC.get(v["e"].get("ufcstats", ""), v["e"]["nome"] + " " + v["e"]["sobrenome"])


NOMES_UFC = {}


def casa(ev):
    return re.sub(r"[\d:.].*$", "", ev.split(": ")[0]).strip().lower()[:14]


def niveis(pess, rank):
    """O nível de cada um. No UFC, a escada de níveis da categoria fica a mesma e muda quem está em
    cada degrau; fora dele, a mesma relação entre força e nível."""
    pares = []
    for div in sorted({p["div"] for p in pess.values()}):
        turma = [p for p in pess.values() if p["div"] == div and p["ufc"]]
        if not turma:
            continue
        zf = z_de([p["f"][0] for p in turma])
        zn = z_de([p["r"]["nivel"] for p in turma])
        for p in turma:
            rk = rank.get((p["nome"], div), -1)
            # Campeão e ranqueado: a posição oficial vale tanto quanto a força medida.
            oficial = 2.5 - 0.105 * rk if rk >= 0 else min(0.7, 0.75 * zn(p["r"]["nivel"]))
            p["ord"] = 0.5 * zf(p["f"][0]) + 0.62 * oficial if rk >= 0 else 0.68 * zf(p["f"][0]) + 0.2 * oficial
            if p["idade"] >= 37:
                p["ord"] -= 0.06 * (p["idade"] - 36)
        degraus = sorted((p["r"]["nivel"] for p in turma), reverse=True)
        turma.sort(key=lambda p: -p["ord"])
        for d, p in zip(degraus, turma):
            p["n"] = float(d)
            pares.append((p["f"][0], float(d)))
    # Reta robusta força -> nível no UFC (mediana por faixa de força).
    pares.sort()
    k = max(1, len(pares) // 14)
    pts = [(st.median(x[0] for x in pares[i:i + k]), st.median(x[1] for x in pares[i:i + k])) for i in range(0, len(pares) - k // 2, k)]
    mx, my = st.mean(x for x, _ in pts), st.mean(y for _, y in pts)
    inc = sum((x - mx) * (y - my) for x, y in pts) / sum((x - mx) ** 2 for x, _ in pts)
    inc = min(inc, 17.0)
    # Fora do UFC, a mesma reta para quem tem força de UFC. Abaixo dela a escada abre: o atleta do
    # meio dos circuitos fica em 59 e o estreante mais fraco perto de 47 (a régua dos gerados).
    fora = sorted(p["f"][0] for p in pess.values() if "n" not in p)
    meio, baixo = min(st.median(fora), mx - 0.3), fora[len(fora) // 50]

    def reta(f):
        if f >= mx:
            return my + inc * (f - mx)
        if f >= meio:
            return 59.0 + (my - 59.0) * (f - meio) / (mx - meio)
        return 59.0 - 12.0 * min(1.1, (meio - f) / (meio - baixo))
    print("nível = %.1f + %.1f * (força - %.2f) no UFC; fora dele, 59 na força %.2f e 47 na %.2f" % (my, inc, mx, meio, baixo))
    for p in pess.values():
        if "n" in p:
            continue
        x = reta(p["f"][0])
        # Quem quase não tem luta conhecida fica perto do que o cartel já dava.
        if p["r"]:
            q = min(1.0, 0.35 + p["f"][1])
            x = q * x + (1 - q) * p["r"]["nivel"]
        if p["e"].get("campeao"):
            x += 2.0
        if p["idade"] >= 37:
            x -= 0.5 * (p["idade"] - 36)
        p["n"] = max(45.0, min(85.0, x))


def atributos(pess, ref):
    comnum = [p["num"] for p in pess.values() if p["num"] and p["num"]["min"] >= 20]
    Z = {k: z_de([m[k] for m in comnum]) for k in comnum[0]}

    def taxa(p, k, base, prior=5.0, de="w"):
        return (p["c"][k] + base * prior) / (p["c"][de] + prior)
    T = {}
    linhas = [("ko", "w", .33), ("pe", "w", .25), ("chao", "w", .10), ("fin", "w", .28), ("dec", "w", .38), ("ko1", "w", .18), ("tarde", "w", .10), ("cinco", "w", .04), ("ko_l", "n", .10), ("fin_l", "n", .08), ("volta", "n", .12)]
    for p in pess.values():
        p["tx"] = {k: taxa(p, k, b, 5.0, d) for k, d, b in linhas}
        p["tx"]["chute"] = (sum(p["armas"][a] for a in CHUTE) + 0.2) / (p["c"]["w"] + 5)
        p["tx"]["perto"] = (p["armas"]["joelhada"] + p["armas"]["joelhada_voadora"] + p["armas"]["cotovelada"] + 0.2) / (p["c"]["w"] + 5)
        p["tx"]["mao"] = (p["armas"]["soco"] + p["armas"]["soco_corpo"] + 1.0) / (p["c"]["w"] + 5)
        p["tx"]["guarda"] = (sum(p["fins"][a] for a in GUARDA) + 0.25) / (p["c"]["w"] + 5)
    for k in next(iter(pess.values()))["tx"]:
        T[k] = z_de([p["tx"][k] for p in pess.values()])
    altura = defaultdict(list)
    for p in pess.values():
        h = p["e"].get("altura") or p["v"]["f"].get("altura")
        if h:
            altura[p["div"]].append(h)
    for p in pess.values():
        t = {k: T[k](x) for k, x in p["tx"].items()}
        m = p["num"]
        q = m["min"] / (m["min"] + 28) if m else 0.0
        z = {k: q * Z[k](m[k]) for k in Z} if m else defaultdict(float)
        # Sem números do UFC, o cartel fala sozinho; com eles, só completa.
        r = 1.0 - 0.45 * q
        # Volume e pressão em escala de razão: 1 é a média contra aqueles rivais.
        dif = z["sig"] - z["c_sig"]
        o = {
            "maos": 3.2 * z["sig"] + 3.0 * z["acerto"] + 1.8 * dif + r * (2.6 * t["mao"] + 1.4 * t["pe"] - 1.6 * t["fin"]),
            "chutes": 7.0 * z["perna"] + 2.6 * z["f_perna"] + r * 4.6 * t["chute"] - r * 1.2 * t["fin"],
            "potencia": 6.0 * z["kd"] + r * (5.2 * t["ko"] + 2.4 * t["ko1"] - 1.8 * t["dec"]),
            "clinch": 4.4 * z["clinch"] + 1.6 * z["ctrl"] - 1.0 * z["c_ctrl"] + r * (3.4 * t["perto"] + 0.8 * t["chao"]),
            "movimentacao": 2.8 * z["f_dist"] + 3.0 * z["defende"] + 1.8 * dif - 1.2 * z["c_ctrl"] + r * (1.0 * t["dec"] - 0.8 * t["ko_l"]),
            "defesa": 6.0 * z["defende"] - 3.4 * z["c_sig"] - r * 2.8 * t["ko_l"] + r * 0.8 * t["dec"],
            "queda": 6.6 * z["td"] + 2.6 * z["td_acerto"] + 1.4 * z["ctrl"] + r * (2.0 * t["chao"] + 0.7 * t["fin"] - 0.9 * t["pe"]),
            "def_queda": 5.6 * z["td_defende"] - 3.0 * z["c_td"] - 1.8 * z["c_ctrl"] - r * 1.3 * t["fin_l"],
            "por_cima": 4.6 * z["ctrl"] + 3.6 * z["chao"] + r * (3.6 * t["chao"] + 0.9 * t["fin"]),
            "por_baixo": 2.6 * z["sub"] - 2.0 * z["c_chao"] + r * (4.0 * t["guarda"] + 1.6 * t["fin"] - 1.6 * t["fin_l"]),
            "finalizacao": 4.4 * z["sub"] + (0.6 + 0.4 * r) * 6.4 * t["fin"] - r * 1.2 * t["ko"],
            "def_finalizacao": -1.6 * z["c_sub"] - 5.2 * t["fin_l"] + r * 0.8 * t["fin"],
            "forca": 2.4 * z["ctrl"] + 1.8 * z["td"] - 1.4 * z["c_ctrl"] + r * (1.4 * t["chao"] + 1.2 * t["ko"]),
            "velocidade": 2.4 * z["tent"] + 1.8 * z["acerto"] + 1.0 * z["defende"] + r * 1.6 * t["ko1"],
            "cardio": 4.6 * z["folego"] + 2.6 * z["tent"] + 1.0 * z["td"] + r * (2.2 * t["cinco"] + 1.4 * t["tarde"] + 1.2 * t["dec"]),
            "queixo": -4.8 * z["cai"] - 4.6 * t["ko_l"] + 0.6 * z["c_sig"],
            "coracao": 2.8 * t["volta"] + 2.4 * t["tarde"] + 2.2 * t["cinco"] - 1.0 * t["fin_l"] + 1.0 * z["folego"],
            "qi": 1.6 * z["defende"] + 1.4 * dif + 1.8 * t["cinco"] + 0.9 * t["dec"],
        }
        # Escola, corpo, idade e experiência.
        ba, b2 = STYLES[p["base"]]["attrs"], STYLES.get(p["base2"], {}).get("attrs", {})
        for k in ATTRS:
            o[k] += 0.75 * ba.get(k, 0) + 0.38 * b2.get(k, 0)
        h = p["e"].get("altura") or p["v"]["f"].get("altura")
        if h and len(altura[p["div"]]) > 5:
            alto = max(-12, min(12, h - st.mean(altura[p["div"]])))
            o["chutes"] += 0.22 * alto
            o["movimentacao"] += 0.12 * alto
            o["queda"] -= 0.22 * alto
            o["def_queda"] -= 0.18 * alto
            if p["e"].get("envergadura"):
                o["maos"] += 0.25 * max(-10, min(14, p["e"]["envergadura"] - h - 3))
        i = p["idade"] or 30
        o["velocidade"] += 1.1 * (29 - i) if i > 29 else 0.6 * (29 - i)
        o["cardio"] -= 0.8 * max(0, i - 32)
        o["queixo"] -= 0.7 * max(0, i - 33)
        o["forca"] -= 0.8 * max(0, 24 - i)
        o["qi"] += 5.0 * math.log((p["c"]["n"] + 4) / 16) + 0.35 * min(8, max(-8, i - 29)) + 1.6 * min(3, p["c"]["cint"])
        o["coracao"] += 1.2 * min(3, p["c"]["cint"])
        # Os pontos fortes e fracos escritos à mão no elenco.
        if p["e"].get("tracos"):
            for tok in p["e"].get("perfil", "").split():
                k = tok.rstrip("+-")
                if k in o:
                    o[k] += {"++": 13, "+": 7, "-": -8}.get(tok[len(k):], 0)
        p["o"] = o
    # A régua do jogo: a média e a variação de cada atributo por sexo e categoria ficam as de antes.
    for sexo in "MF":
        turma = [p for p in pess.values() if p["div"][0] == sexo]
        velhos = [a for a in ref if a["div"][0] == sexo]
        for k in ATTRS:
            zk = z_de([p["o"][k] for p in turma])
            dv = st.pstdev([a["attrs"][k] - a["nivel"] for a in velhos])
            for p in turma:
                same = [a for a in velhos if a["div"] == p["div"]]
                if "_m" not in p:
                    p["_m"] = {x: st.mean(a["attrs"][x] - a["nivel"] for a in same) for x in ATTRS} if len(same) > 12 else {x: st.mean(a["attrs"][x] - a["nivel"] for a in velhos) for x in ATTRS}
                p.setdefault("d", {})[k] = p["_m"][k] + dv * 0.98 * zk(p["o"][k]) + 1.6 * (sorte(p["nome"], k) - 0.5) * 2
    for p in pess.values():
        alvo, desvio = p["n"], 0.0
        macio = lambda x: x if x <= 88 else 88 + 10.5 * (1 - math.exp(-(x - 88) / 10.5))
        for _ in range(30):
            a = [max(18.0, macio(alvo + desvio + p["d"][k])) for k in ATTRS]
            falta = alvo - nivel_de(a)
            if abs(falta) < 0.08:
                break
            desvio += falta * 1.05
        p["a"] = [int(round(x)) for x in a]


def potencial(p):
    """Quanto ainda há para crescer: a idade manda, a subida e o cartel do jovem empurram."""
    i = p["idade"] or 28
    base = 0.0 if i >= 31 else (31 - i) * 1.25
    c = p["c"]
    if i <= 27 and c["n"] >= 5:
        base += 7.0 * max(0.0, c["w"] / c["n"] - 0.75) * (1 + 0.5 * (circuito(p["v"]["l"][-1]["ev"]) == 2))
    if p["e"].get("promessa"):
        base += 2.5
    return int(round(min(97, max(p["n"], p["n"] + base + 3.0 * (sorte(p["nome"], "pot") - 0.5) * (i < 30)))))


def grava(pess):
    out = {}
    for c in sorted(pess):
        p = pess[c]
        e, f = p["e"], p["v"]["f"]
        d = {"n": int(round(p["n"])), "a": p["a"], "e": p["base"], "e2": p["base2"], "t": p["t"], "p": potencial(p)}
        if not p["num"] and len(p["v"]["l"]) >= 3:
            fights = [[x["d"], x["r"], x["o"], x["m"], x["t"], x["rd"], x["tm"], x["ev"], int(x["b"] in (1, 2)), ""] for x in p["v"]["l"]]
            extra = []
            for x in p["v"]["l"]:
                a, onde = arma_de(x["t"]) if x["m"] in ("KO", "TKO") and "(" in x["t"] else ("", "")
                s = next((k for k, v in SUB_PT.items() if "(" + v + ")" in x["t"]), "") if x["m"] == "FIN" else ""
                extra.append((a, onde, s))
            rep, *_ = profile_of(fights, extra, bool(e.get("campeao")))
            d["r"] = rep
        if not e.get("nascimento") and f.get("nasc"):
            d["nasc"] = f["nasc"]
        if not e.get("altura") and 145 <= f.get("altura", 0) <= 215:
            d["alt"] = f["altura"]
        if not e.get("apelido") and f.get("apelido") and len(f["apelido"]) <= 26:
            d["ap"] = f["apelido"]
        if f.get("equipe") and not e.get("academia"):
            d["eq"], d["s"] = f["equipe"], p["v"]["sid"]
        alt = p["wk"].get("alt", "")
        if "canhoto" not in e and alt:
            d["b"] = 2 if "switch" in alt else 1 if "southpaw" in alt else 0
        out[c] = d
    corpo = ",\n".join(json.dumps(c, ensure_ascii=False) + ":" + json.dumps(out[c], ensure_ascii=False, separators=(",", ":")) for c in out)
    (WORLD / "atletas_refino.json").write_text("{\n" + corpo + "\n}\n", encoding="utf8")


def resumo(pess, ver):
    v = list(pess.values())
    print(len(v), "atletas refinados")
    print("artes:", Counter(p["base"] for p in v).most_common(24))
    print("segunda arte em %.0f%%" % (100 * sum(bool(p["base2"]) for p in v) / len(v)))
    print("traços:", Counter(t for p in v for t in p["t"]).most_common())
    print("pares:", Counter("+".join(sorted(p["t"])) for p in v).most_common(8))
    por = defaultdict(list)
    for p in v:
        por["ufc" if p["ufc"] else p["e"].get("org", "-")].append(p["n"])
    print("nível:", {k: "%d/%d/%d" % (min(x), st.median(x), max(x)) for k, x in sorted(por.items(), key=lambda t: -len(t[1]))[:14]})
    for div in ("M120", "M93", "M84", "M77", "M70", "M66", "M61", "M57", "F61", "F57", "F52"):
        t = sorted((p for p in v if p["div"] == div), key=lambda p: -p["n"])[:16]
        print(div, ", ".join("%s%s %d" % (p["nome"], "" if p["ufc"] else "(%s)" % p["e"].get("org", "-"), p["n"]) for p in t))
    for nome in filter(None, ver.split(",")):
        for p in v:
            if p["nome"] == nome:
                print(nome, p["div"], "nível", int(p["n"]), "pot", potencial(p), p["base"], p["base2"], p["t"], dict(zip([a[:7] for a in ATTRS], p["a"])))


if __name__ == "__main__":
    NOMES_UFC.update({r["URL"].split("/")[-1]: r["FIGHTER"] for r in csv.DictReader(open(Path(sys.argv[2]) / "ufc_fighter_tott.csv", encoding="utf8"))} if len(sys.argv) > 2 else {})
    main()
