#!/usr/bin/env python3
"""Transforma build/coleta em data/mundo: o cinema real em tabelas compactas que o jogo carrega em menos de um segundo.

Fama ano a ano, talento, atributos e afinidade por gênero saem de regra, a partir de fatos: elenco, prêmios, notas de
crítica e quantidade de Wikipédias. A mesma coleta gera sempre os mesmos arquivos. Correção de alguém: data/fonte/ajustes.json.

  python3 tools/pipeline/montar_mundo.py
"""
import hashlib, json, lzma, math, re, sys, unicodedata
from collections import Counter, defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
COLETA, FONTE, SAIDA = RAIZ / "build" / "coleta", RAIZ / "data" / "fonte", RAIZ / "data" / "mundo"
ANO = 2027
GENEROS = ["acao", "aventura", "comedia", "drama", "romance", "suspense", "terror", "ficcao", "fantasia", "musical", "policial", "historico"]
MAPA = [("acao", r"ação|\baction|artes marciais|martial arts|super-her|superhero|kung fu|wuxia|espionagem|\bspy|samurai|swashbuckler"),
        ("aventura", r"aventura|adventure|faroeste|western|swashbuckler|capa e espada|estrada|road movie|desastre|disaster"),
        ("comedia", r"comédia|comedia|comedy|sátira|satire|paródia|parody|pastelão|slapstick|chanchada|sitcom|burlesc"),
        ("drama", r"drama|melodrama|telenovela|coming-of-age|amadurecimento"), ("romance", r"romance|romântic|romantic|love story"),
        ("suspense", r"suspense|thriller|mistério|mystery|psicológic|psychological|giallo"), ("terror", r"terror|horror|slasher|vampir|zumbi|zombie|monstro|monster"),
        ("ficcao", r"ficção científica|science fiction|sci-fi|distóp|dystop|cyberpunk|pós-apocal|post-apocal|kaiju"),
        ("fantasia", r"fantasia|fantasy|contos? de fada|fairy tale|mitolog|peplum|sword-and-sandal|infantil|children|família|family"),
        ("musical", r"\bmusical|music|dança|dance|ópera|opera"), ("policial", r"policial|police|crime|gângster|gangster|máfia|mafia|noir|assalto|heist|detetive|detective|prisão|prison|legal|judicial"),
        ("historico", r"históric|historical|guerra|\bwar|biográf|biograph|época|épico|epic|period|costume|religios|bíblic")]
PAPEIS = {"ator": 1, "diretor": 2, "roteirista": 4, "compositor": 8, "fotografia": 16, "montagem": 32}
CAMPOS = {"elenco": "ator", "dir": "diretor", "rot": "roteirista", "mus": "compositor", "foto": "fotografia", "mon": "montagem", "criador": "roteirista"}
ATUA = {"Q33999", "Q10800557", "Q10798782", "Q2405480", "Q2259451", "Q970153", "Q245068", "Q622807", "Q948329", "Q465501", "Q3282637", "Q11481802", "Q211236", "Q715301"}
FORA_OFICIO = {"Q488111", "Q1141526"}   # cinema adulto
POLITICO = {"Q82955", "Q116", "Q372436", "Q48352", "Q30461", "Q14212", "Q11696", "Q42603", "Q193391"}
GOVERNO = {"Q22686", "Q3874799"}   # chefes de Estado de hoje ficam de fora
ANTIGOS = {"Q7318": "DE", "Q41304": "DE", "Q43287": "DE", "Q16957": "DE", "Q713750": "DE", "Q1206012": "DE", "Q12560": "TR", "Q129286": "IN", "Q1775277": "IN", "Q174193": "GB",
           "Q161885": "GB", "Q188712": "JP", "Q13426199": "CN", "Q172579": "IT", "Q70972": "FR", "Q29999": "NL", "Q756617": "DK", "Q207272": "PL", "Q211274": "PL", "Q180393": "MX", "Q217230": "BR",
           "Q15102440": "RS", "Q9903": "CZ", "Q8646": "HK", "Q865": "TW"}
EXTINTOS = {"SU": ("RU", "RU UA BY GE AM AZ KZ UZ KG TJ TM MD EE LV LT"), "DD": ("DE", "DE"), "YU": ("RS", "RS HR SI BA MK ME XK"), "CS": ("CZ", "CZ SK")}
CULTURA = {"BR", "PT", "AO", "MZ", "CV", "GW", "ST", "TL"}
IDADE_MIN = 18


def chave(nome):
    s = unicodedata.normalize("NFD", nome.lower())
    return re.sub(r"[^a-z0-9]", "", "".join(c for c in s if not unicodedata.combining(c)))


def sorte(semente, a, b):
    """Variação estável: o mesmo nome dá sempre o mesmo número."""
    h = int(hashlib.sha1(semente.encode()).hexdigest()[:8], 16) / 0xFFFFFFFF
    return a + (b - a) * h


def faixa(pos, degraus):
    """Interpola a posição numa escada (posição, valor); depois do último degrau vale zero."""
    ant = (1, degraus[0][1])
    for n, v in degraus:
        if pos <= n:
            return ant[1] + (v - ant[1]) * (pos - ant[0]) / max(1, n - ant[0])
        ant = (n, v)
    return max(0.0, ant[1] * (1 - (pos - ant[0]) / (ant[0] * 1.0)))


def lim(v, a=1, b=99):
    return int(round(max(a, min(b, v))))


def rotulo(pt, en, lusofono=False):
    """Nome de gente de fora sai melhor do rótulo inglês; o português às vezes foi vandalizado."""
    ruim = lambda t: not t or "rótulo" in t.lower() or re.fullmatch(r"Q\d+", t) or len(t) > 70
    a, b = (pt, en) if lusofono else (en, pt)
    return (a if not ruim(a) else b if not ruim(b) else "").strip()


def _entre(tab, x):
    for (a, u), (b, v) in zip(tab, tab[1:]):
        if x <= b:
            return u + (v - u) * max(0.0, (x - a) / (b - a))
    return tab[-1][1]


def bilheteria_estimada(f):
    """Filme sem renda registrada: estima pela projeção (quantas Wikipédias), época e país. Sai negativa para o jogo marcar como ≈."""
    a = _entre([(1920, -0.2), (1965, -0.5), (1980, -2.6), (2000, -5.3), (2012, -8.6), (2030, -8.8)], f["ano"])
    b = _entre([(1920, 1.35), (1965, 1.45), (1980, 1.98), (2000, 2.72), (2012, 3.65), (2030, 3.65)], f["ano"])
    fator = {"US": 1.0, "GB": 0.45, "FR": 0.4, "IT": 0.35, "DE": 0.35, "IN": 0.6, "KR": 0.8, "JP": 0.8, "CN": 0.9, "HK": 0.7, "RU": 0.4, "ES": 0.35, "BR": 0.35}.get((f.get("pais") or ["XX"])[0], 0.25)
    v = math.exp(a + b * math.log(max(4, f["n"]))) * 0.5 * fator
    ind = _entre([(1905, .006), (1910, .008), (1920, .014), (1930, .02), (1940, .025), (1950, .045), (1960, .075), (1970, .11), (1980, .26), (1990, .45), (2000, .68), (2010, .86), (2020, .95), (2027, 1.0)], f["ano"])
    return -round(max(0.0005, min(v, 140 * fator ** 0.5) * math.exp(sorte(f["id"] + "b", -0.45, 0.45)) * ind), 4)


def generos_de(ids, nomes):
    p = Counter()
    for q in ids:
        t = " / ".join(nomes.get(q, ["", ""]))
        for g, r in MAPA:
            if re.search(r, t, re.I):
                p[g] += 1
    return [g for g, _ in sorted(p.items(), key=lambda x: (-x[1], GENEROS.index(x[0])))][:4]


def fama_da_posicao(r):
    l = math.log(r)
    return 99 - 1.9 * l - 0.52 * l * l


def num(l):
    """Primeiro valor da lista como número; valor desconhecido na Wikidata vira zero."""
    try:
        return float((l or ["0"])[0])
    except ValueError:
        return 0.0


def ler(nome):
    """Da coleta recém-feita ou, sem ela, da cópia comprimida que fica no repositório."""
    a = COLETA / f"{nome}.json"
    if a.exists():
        return json.loads(a.read_text(encoding="utf-8"))
    return json.loads(lzma.decompress((FONTE / "coleta" / f"{nome}.json.xz").read_bytes()))


def grava(nome, linhas):
    SAIDA.mkdir(parents=True, exist_ok=True)
    t = "[\n" + ",\n".join(json.dumps(l, ensure_ascii=False, separators=(",", ":")) for l in linhas) + "\n]\n"
    (SAIDA / f"{nome}.json").write_text(t, encoding="utf-8")
    print(f"  {nome}: {len(linhas)} linhas, {len(t.encode()) / 1e6:.1f} MB")


def curadoria():
    fora = {}
    for arq, papel in (("atores.txt", "ator"), ("diretores.txt", "diretor")):
        for l in (FONTE / arq).read_text(encoding="utf-8").splitlines():
            if l.strip() and not l.startswith("#"):
                c = l.split("|")
                fora[(papel, chave(c[0]))] = {"nasc": int(c[1]), "talento": int(c[5]), "fortes": c[6].split(",")}
    return fora


def medidas():
    """Altura e peso escritos à mão, para quem a Wikidata não traz."""
    fora = {}
    for l in (FONTE / "medidas_corpo.txt").read_text(encoding="utf-8").splitlines():
        if l.strip() and not l.startswith("#"):
            n, a, p = l.split("|")
            fora[chave(n)] = (int(a), int(p))
    return fora


def registro_titulo(q, atual, en, tit):
    """Nome da obra no Brasil: ficha do artigo, rótulo pt-br, nome do artigo e, sem nada disso, o que a coleta trouxe."""
    t = (list(tit.get(q, [])) + ["", "", ""])[:3]
    artigo = re.sub(r"\s*\([^()]*\)\s*$", "", t[1])
    opcoes = []
    for origem, texto in enumerate((t[2], t[0], artigo), 1):
        if not texto:
            continue
        x = texto.split(" / ")[0]
        x = x.replace("Óscar", "Oscar").strip()
        if 0 < len(x) <= 70 and not re.search(r"[{}\[\]|=<>]|^(?:N/?A|n/d|idem|ver |ndt|-+|—+|\?+)$", x, re.I) and re.search(r"\w", x):
            opcoes.append((origem, x))
    origem, principal = opcoes[0] if opcoes else (0, rotulo(atual, en, True))
    alternativos = [a for _, a in opcoes[1:]] + [atual] + t[2].split(" / ")[1:]
    aliases = [k for k in dict.fromkeys(alternativos) if k and k not in (principal, en) and len(k) <= 100 and not re.search(r"[{}\[\]|=<>]", k)]
    return principal, origem, aliases


def titulo(q, atual, en, tit):
    return registro_titulo(q, atual, en, tit)[0]


def main():
    print("lendo a coleta")
    gente, filmes, series, premios, notas, ex, paises = (ler(n) for n in ("gente", "filmes", "series", "premios", "notas", "extras", "paises"))
    nomes = ex["nomes"]
    mao, corpo = curadoria(), medidas()
    try:
        tit = ler("titulos")
    except FileNotFoundError:
        tit = {}
    ajustes = json.loads((FONTE / "ajustes.json").read_text(encoding="utf-8"))
    G = {p["id"]: p for p in gente}
    porno = {q for q, n in nomes["genero"].items() if re.search(r"pornogr|hentai", " ".join(n), re.I)}
    filmes = [f for f in filmes if not porno & set(f.get("gen", [])) and rotulo(f["t"], f["en"], True)]
    series = [s for s in series if not porno & set(s.get("gen", [])) and rotulo(s["t"], s["en"], True)]

    # ------------------------------------------------ obras: peso, nota e gêneros
    for f in filmes + series:
        f["g"] = generos_de(f.get("gen", []), nomes["genero"])
        n = notas.get(f["id"], {})
        v = [n[k] for k in ("rt", "mc") if k in n]
        f["nota"] = round(sum(v) / len(v)) if v else 0
        f["w"] = f["n"] ** 1.15
    # ------------------------------------------------ quem conta como gente de cinema
    trab = defaultdict(lambda: defaultdict(list))   # pessoa -> papel -> [(ano, peso, obra, nota, generos)]
    for tipo, obras in ((1.0, filmes), (1.15, series)):
        for f in obras:
            for c, pp in CAMPOS.items():
                l = [q for q in f.get(c, []) if q in G]
                if c == "elenco":
                    k = 1.0 / max(1, len(f.get(c, []))) ** 0.33
                else:
                    k = 1.0 / max(1, len(l)) ** 0.7
                for q in l:
                    trab[q][pp].append((f["ano"], f["w"] * k * tipo, f["id"], f["nota"], f["g"]))
    fora = Counter()
    bons = []
    for p in gente:
        q = p["id"]
        of = set(ex["gente"].get(q, {}).get("of", []))
        p["nasc_ano"] = int(p["nasc"][:4]) if re.match(r"\d{4}-", p.get("nasc", "")) else 0
        p["morte_ano"] = int(p["morte"][:4]) if re.match(r"\d{4}-", p.get("morte", "")) else 0
        t = trab.get(q, {})
        peso = sum(x[1] for v in t.values() for x in v)
        p["peso_film"] = peso
        papeis = set(p["papeis"]) | {k for k, v in t.items() if len(v) >= (1 if k in ("ator", "diretor") else 2)}
        if "ator" in papeis and not of & ATUA:
            papeis.discard("ator")
        # Participação rara não vira ofício: diretor que só aparece de relance não entra na lista de atores.
        pw = {k: sum(x[1] for x in t.get(k, [])) * (1.0 if k in ("ator", "diretor") else 1.6) for k in papeis}
        topo = max(pw.values(), default=0)
        if topo > 60:
            papeis = {k for k in papeis if pw[k] >= topo * (0.3 if k == "ator" else 0.09)}
        motivo = ""
        if not papeis: motivo = "sem ofício de cinema"
        elif of & FORA_OFICIO: motivo = "cinema adulto"
        elif not p["nasc_ano"]: motivo = "sem ano de nascimento"
        elif p["nasc_ano"] >= ANO - IDADE_MIN: motivo = "menor de idade"
        elif p["nasc_ano"] < 1840: motivo = "antigo demais"
        elif q in GOVERNO or (of & POLITICO and peso < 2.0 * p["n"]): motivo = "conhecido pela política"
        elif ajustes.get(q, {}).get("remover"): motivo = "ajuste manual"
        elif p["morte_ano"] and p["morte_ano"] < 1905: motivo = "antes do cinema"
        if motivo:
            if motivo == "conhecido pela política" and "-v" in sys.argv: print("   ", p["nome_en"], p["n"], round(peso), round(peso / p["n"], 2))
            fora[motivo] += 1
            continue
        p["pp"] = papeis
        p["of"] = [o for o in ex["gente"].get(q, {}).get("of", [])]
        # País: entre as cidadanias, a que mais aparece nos trabalhos; senão a do nascimento.
        cid = [c.rsplit("/", 1)[-1] for c in p.get("pais", "").split("|") if c]
        cid = [paises[c]["iso"] if c in paises else ANTIGOS.get(c, "") for c in cid]
        cid = [c for c in dict.fromkeys(cid) if c]
        if not cid:
            cid = [p["pl"]] if p.get("pl") else []
        p["cid"] = cid
        bons.append(p)
    print(f"  {len(bons)} pessoas ficam; fora: {dict(fora)}")
    pais_obra = {f["id"]: f.get("pais", []) for f in filmes + series}
    for p in bons:
        c = p["cid"]
        if len(c) > 1:
            conta = Counter()
            for v in trab.get(p["id"], {}).values():
                for x in v:
                    for i in pais_obra[x[2]]:
                        conta[i] += x[1]
            c.sort(key=lambda i: (-(conta[i] + (0.25 * p["peso_film"] if i == p.get("pl") else 0)), i))
        p["iso"] = c[0] if c else (p.get("pl") or "XX")
        if p["iso"] in EXTINTOS:   # país que não existe mais: vale o de hoje onde a pessoa nasceu
            p["iso"] = p["pl"] if p.get("pl") and p["pl"] not in EXTINTOS and p["pl"] in EXTINTOS[p["iso"]][1] else EXTINTOS[p["iso"]][0]

    # ------------------------------------------------ fama a cada cinco anos, pela posição entre os contemporâneos
    passos = list(range(1910, 2031, 5))
    cai = {"diretor": 5, "roteirista": 17, "compositor": 14, "fotografia": 22, "montagem": 27}
    for p in bons:
        p["f5"] = [0] * len(passos)
        p["pos"] = {}   # melhor posição que já teve entre os contemporâneos: [no mundo, no próprio país, colegas do país]
    for papel in PAPEIS:
        eles = [p for p in bons if papel in p["pp"]]
        for i, y in enumerate(passos):
            v = []
            for p in eles:
                if p["nasc_ano"] + 14 > y or (p["morte_ano"] and p["morte_ano"] < y - 3):
                    continue
                # Só os trabalhos mais fortes contam, com peso caindo: papel principal pesa mais que uma lista enorme de participações.
                c = sorted((w * (0.12 + 0.88 * 0.5 ** ((y + 2 - ano) / 6.5)) for ano, w, *_ in trab.get(p["id"], {}).get(papel, []) if ano <= y + 1), reverse=True)
                s = sum(w * 0.86 ** k for k, w in enumerate(c[:30]))
                ini = int(p["inicio"][:4]) if re.match(r"\d{4}", p.get("inicio", "")) else p["nasc_ano"] + 25
                if y >= ini and (papel in p["papeis"]):   # conhecido também fora dos filmes da base (TV local, teatro, música)
                    s += 2.2 * (min(p["n"], 28) / 10.0) ** 1.1 * min(1.0, (y - ini + 3) / 12.0)
                if s > 0:
                    # Fama de fora do cinema (música, pintura, política) só conta até onde os filmes sustentam.
                    nome = min(max(p["n"], 3), 6 + p["peso_film"] / 5.5)
                    v.append((s ** 0.72 * (nome / 25.0) ** 0.62, p["id"], p))
            v.sort(key=lambda x: (-x[0], x[1]))
            casa = Counter()
            for r, (_, _, p) in enumerate(v):
                casa[p["iso"]] += 1
                a = p["pos"].get(papel, [9999, 9999, 0])
                p["pos"][papel] = [min(a[0], r + 1), min(a[1], casa[p["iso"]]), 0]
                p["f5"][i] = max(p["f5"][i], lim(fama_da_posicao(r + 1) - cai.get(papel, 0), 5, 99))
    colegas = Counter((k, p["iso"]) for p in bons for k in p["pos"])

    def oficio(p):
        """Quem chegou ao topo do ofício, no mundo ou no próprio país, sabe o que faz mesmo quando a base registra poucos prêmios."""
        b = 0.0
        for k, (mundo, casa, _) in p["pos"].items():
            forca = 0.62 if k == "ator" else 1.0
            pool = min(1.0, colegas[(k, p["iso"])] / (60 if k == "ator" else 14))
            b = max(b, forca * faixa(mundo, [(3, 23), (10, 19), (30, 13), (80, 8), (200, 3)]), pool * faixa(casa, [(1, 17), (3, 14), (8, 10), (20, 6), (40, 2)]) * (0.8 if k == "ator" else 1.0))
        return b

    # ------------------------------------------------ talento e atributos
    vence = Counter()
    idx_filme = {f["id"]: i for i, f in enumerate(filmes)}
    for w in premios:
        if re.search(r"ator|atriz|direcao", w["premio"]) and w["premio"].startswith("oscar"):
            vence[w["x"]] += 1
    curados = 0
    for p in bons:
        q = p["id"]
        t = trab.get(q, {})
        tudo = [x for v in t.values() for x in v]
        com = [(x[3], x[1]) for x in tudo if x[3]]
        media = sum(a * b for a, b in com) / sum(b for _, b in com) if com else 58.0
        pr, ind = int(p.get("premios") or 0), int(p.get("ind") or 0)
        topo = max(p["f5"]) if p["f5"] else 20
        tal = 37 + 5.6 * math.log1p(pr) + 3.2 * math.log1p(ind) + 4.5 * min(3, vence[q]) ** 0.8 + 0.22 * (media - 55) + 0.2 * topo + sorte(q + "t", -4.5, 4.5)
        b = oficio(p)
        tal += b * max(0.25, min(1.25, 1.25 - (tal - 50) / 60))   # quem já tem nota alta pelos prêmios ganha pouco
        gp = Counter()
        for _, w, _, _, gs in tudo:
            for k, g in enumerate(gs):
                gp[g] += w / (k + 1.5)
        papel1 = "ator" if "ator" in p["pp"] else ("diretor" if "diretor" in p["pp"] else "")
        m = mao.get((papel1, chave(rotulo(p["nome"], p["nome_en"])))) or mao.get((papel1, chave(p["nome"])))
        if m and abs(m["nasc"] - p["nasc_ano"]) <= 1:
            tal = m["talento"]
            curados += 1
            for k, g in enumerate(m["fortes"]):
                gp[g] = max(gp.values(), default=1.0) * (1.05 - 0.12 * k)
        tal = ajustes.get(q, {}).get("talento", tal)
        tal = p["tal"] = lim(tal, 32, 99)
        mx = max(gp.values(), default=0.0)
        ap = {}
        for g in GENEROS:
            share = (gp[g] / mx) if mx else (0.8 if g == "drama" else 0.0)
            ap[g] = lim(0.5 * tal + 12 + 32 * share ** 0.55 + sorte(q + g, -5, 5), 12)
        var = -sum((v / sum(gp.values())) * math.log(v / sum(gp.values())) for v in gp.values() if v > 0) if mx else 1.0
        of = set(p["of"])
        canta = bool(of & {"Q177220", "Q488205", "Q753110", "Q855091", "Q2643890", "Q639669", "Q386854"})
        d = lambda k, a=5: sorte(q + k, -a, a)
        at = [lim(tal + d("a", 3)),                                                        # atuação ou visão
              lim(0.5 * topo + 0.32 * tal + 12 + d("c")),                                  # carisma ou direção de atores
              lim(0.62 * tal + 13.0 * var + d("v", 6)),                                    # versatilidade ou ritmo
              lim(ap["comedia"] * 0.96 + d("h")),                                          # humor ou técnica
              lim(ap["acao"] * 1.0 + 5 + d("f")),                                          # físico ou apelo de público
              lim((62 + 0.3 * tal if canta else 26 + sorte(q + "voz", 0, 34) + (18 if ap["musical"] > 60 else 0)) + d("m", 6))]  # voz
        if papel1 != "ator":
            at = [lim(tal + d("a", 4)), lim(0.86 * tal + 8 + d("e", 6)), lim(0.72 * tal + 0.18 * max(ap["acao"], ap["suspense"], ap["comedia"]) + 4 + d("r", 6)),
                  lim(0.72 * tal + 0.2 * max(ap["ficcao"], ap["fantasia"], ap["acao"]) + 3 + d("t", 6)), lim(0.6 * topo + 0.2 * tal + 14 + d("p")), 0]
        p["at"] = "".join(f"{x:02d}" for x in at + [ap[g] for g in GENEROS])

    # ------------------------------------------------ corte: quem nunca passa de um mínimo de relevância fica fora
    bons = [p for p in bons if max(p["f5"]) >= 14 and rotulo(p["nome"], p["nome_en"], p["iso"] in CULTURA)]
    bons.sort(key=lambda p: (-p["f5"][passos.index(2025)] if not p["morte_ano"] else 0, -max(p["f5"]), p["id"]))
    P = {p["id"]: i for i, p in enumerate(bons)}
    # ------------------------------------------------ tabelas de nomes
    c_pr = Counter(a[0] for p in bons for a in ex["gente"].get(p["id"], {}).get("pr", []))
    tab_pr = [k for k, v in c_pr.most_common() if v > 1 and nomes["premio"].get(k, [""])[0] and "rótulo" not in nomes["premio"][k][0]]
    I_pr = {k: i for i, k in enumerate(tab_pr)}
    cinema = ATUA | {"Q2526255", "Q28389", "Q3282637", "Q36834", "Q1415090", "Q222344", "Q7042855", "Q3455803", "Q2059704", "Q578109", "Q1053574", "Q6625963", "Q214917", "Q4853732"} - {"Q245068"}
    c_of = Counter(o for p in bons for o in p["of"] if o not in cinema)
    tab_of = [k for k, v in c_of.most_common() if v > 1 and nomes["oficio"].get(k, [""])[0]]
    I_of = {k: i for i, k in enumerate(tab_of)}
    est = ex["est"]
    c_es = Counter(e for f in filmes for e in est.get(f["id"], []))
    tab_es = [k for k, v in c_es.most_common() if v > 2 and rotulo(*nomes["estudio"].get(k, ["", ""]))]
    I_es = {k: i for i, k in enumerate(tab_es)}

    # ------------------------------------------------ linhas finais
    sexo = {"Q6581097": "M", "Q6581072": "F", "Q1052281": "F", "Q2449503": "M"}
    peso_pr = ex["peso"]
    lg = []
    for p in bons:
        x = ex["gente"].get(p["id"], {})
        f5 = p["f5"]
        ini = next((i for i, v in enumerate(f5) if v), 0)
        fim = max((i for i, v in enumerate(f5) if v), default=0)
        pr = {}
        for a, ano, obra in x.get("pr", []):
            if a in I_pr:
                pr.setdefault((a, ano), obra)
        pr = sorted(pr.items(), key=lambda z: (-peso_pr.get(z[0][0], 0), z[0][1], z[0][0]))[:16]
        md = re.match(r"\d{4}-(\d\d)-(\d\d)", p.get("nasc", ""))
        dia = int(md[1]) * 100 + int(md[2]) if md and (md[1], md[2]) != ("01", "01") else 0
        alt = float(p.get("alt") or 0)
        alt = alt * 100 if 0 < alt < 3 else alt
        kg = float(p.get("peso") or 0)
        alt, kg = round(alt) if 120 < alt < 230 else 0, round(kg) if 35 < kg < 220 else 0
        # O escrito à mão vai negativo: o jogo mostra como aproximado. A Wikidata só perde quando está claramente errada.
        ma, mk = corpo.pop(chave(p["nome_en"] or p["nome"]), None) or corpo.pop(chave(p["nome"]), None) or (0, 0)
        if ma and abs(alt - ma) > 9:
            alt = -ma
        if mk and abs(kg - mk) > 22:
            kg = -mk
        lg.append([int(p["id"][1:]), rotulo(p["nome"], p["nome_en"], p["iso"] in CULTURA), sum(PAPEIS[k] for k in p["pp"]), sexo.get(p.get("sexo"), "X"),
                   p["nasc_ano"], dia, p["morte_ano"], p["iso"], "" if re.fullmatch(r"Q\d+", p.get("local", "")) else p.get("local", ""), p.get("pl", ""),
                   alt, kg, ",".join(sorted(set(p.get("linguas", "").split("|")) - {""})[:6]), p["tal"], p["at"],
                   passos[ini], "".join(f"{v:02d}" for v in f5[ini:fim + 1]), [[I_pr[a], ano, idx_filme.get(o, -1)] for (a, ano), o in pr],
                   [I_of[o] for o in p["of"] if o in I_of][:4], (x.get("desc") or ["", ""])[0][:90]])
    print(f"  {curados} pessoas com nota da curadoria")
    if corpo:
        print("  medidas sem dono:", ", ".join(corpo))
    grava("gente", lg)
    # Coprodução: o primeiro país é o de quem dirige e atua, não o primeiro da lista da Wikidata.
    for f in filmes + series:
        ps = f.get("pais", [])
        if len(ps) > 1:
            conta = Counter()
            for c, v in (("dir", 3.0), ("criador", 3.0), ("rot", 1.0), ("elenco", 0.5)):
                for q in f.get(c, [])[:8]:
                    if q in P:
                        conta[bons[P[q]]["iso"]] += v
            f["pais"] = sorted(ps, key=lambda i: (-conta[i], ps.index(i)))
    lista = lambda f, c, n=99: [P[q] for q in f.get(c, []) if q in P][:n]
    por_fama = lambda f, n: sorted([q for q in f.get("elenco", []) if q in P], key=lambda q: (-_fama_em(bons[P[q]], passos, f["ano"]), P[q]))[:n]
    mi = lambda v: round(num(v) / 1e6, 3)
    lf = []
    fontes = {}
    def registrar(f):
        q = f["id"]
        nome, origem, apelidos = registro_titulo(q, f["t"], f["en"], tit)
        if origem or apelidos:
            fontes[q] = [origem, " · ".join(apelidos)]
        return nome
    for f in filmes:
        t = registrar(f)
        lf.append([int(f["id"][1:]), t, f["en"] if f["en"] and f["en"] != t else "", f["ano"], f["n"], f["nota"], [GENEROS.index(g) for g in f["g"]], ",".join(f.get("pais", [])[:4]),
                   [P[q] for q in por_fama(f, 14)], lista(f, "dir", 4), lista(f, "rot", 4), lista(f, "mus", 2), lista(f, "foto", 2), lista(f, "mon", 2), mi(f.get("bil")) or bilheteria_estimada(f), mi(f.get("custo")),
                   int(num(f.get("dur"))), (f.get("lin") or [""])[0], [I_es[e] for e in est.get(f["id"], []) if e in I_es][:3]])
    ls = []
    for s in series:
        t = registrar(s)
        ls.append([int(s["id"][1:]), t, s["en"] if s["en"] and s["en"] != t else "", s["ano"], int(num(s.get("fim"))), s["n"], s["nota"], [GENEROS.index(g) for g in s["g"]], ",".join(s.get("pais", [])[:3]),
                   [P[q] for q in por_fama(s, 14)], lista(s, "criador", 4) or lista(s, "dir", 3), int(num(s.get("eps"))), int(num(s.get("temp"))), (s.get("canal") or [""])[0][:40]])
    grava("filmes", lf)
    grava("series", ls)
    # Porcentagem do Rotten Tomatoes, Metascore e nota do público (IMDb x 10), do jeito que estão na Wikidata. 0 = sem dado.
    reais = {str(l[0]): [int(round(notas.get(f"Q{l[0]}", {}).get(c, 0))) for c in ("rt", "mc", "pub")] for l in lf + ls}
    (SAIDA / "notas.json").write_text(json.dumps({k: v for k, v in reais.items() if any(v)}, separators=(",", ":")) + "\n", encoding="utf-8")
    (SAIDA / "fontes_titulos.json").write_text(json.dumps(fontes, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n", encoding="utf-8")
    # Galeria: cada vitória com ano, pessoa e obra.
    gal = defaultdict(set)
    idx_serie = {s["id"]: i for i, s in enumerate(series)}
    for w in premios:
        x, o = w["x"], w.get("obra", "")
        pes, fil = P.get(x, -1), idx_filme.get(o, idx_filme.get(x, -1))
        ser = idx_serie.get(o, idx_serie.get(x, -1))
        nome = rotulo(w.get("xl", ""), "") if pes < 0 and x not in idx_filme and x not in idx_serie else ""
        obra = rotulo(w.get("ol", ""), "") if fil < 0 and ser < 0 and o else ""
        if fil < 0 and pes < 0 and ser < 0 and not nome:
            continue
        gal[w["premio"]].add((int(w["ano"]), pes, fil, ser, nome, obra))
    (SAIDA / "galeria.json").write_text(json.dumps({k: sorted(v) for k, v in sorted(gal.items())}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    tabela = lambda ks, d: [rotulo(*d[k], True) for k in ks]
    iso = {v["iso"]: v["nome"] for v in paises.values()}
    (SAIDA / "nomes.json").write_text(json.dumps({"generos": GENEROS, "premios": tabela(tab_pr, nomes["premio"]), "oficios": tabela(tab_of, nomes["oficio"]), "produtoras": [rotulo(*nomes["estudio"][k]) for k in tab_es],
        "paises": iso}, ensure_ascii=False, separators=(",", ":")).replace("Óscar", "Oscar"), encoding="utf-8")
    # Ordem de download das fotos: os mais conhecidos hoje e os grandes nomes de todas as épocas.
    ordem = sorted(bons, key=lambda p: -(max(p["f5"]) * 0.55 + p["f5"][passos.index(2025)] * (0.6 if not p["morte_ano"] else 0.0) + (12 if "ator" in p["pp"] else 0) + (6 if p["iso"] in ("BR", "KR") else 0)))
    COLETA.mkdir(parents=True, exist_ok=True)
    (COLETA / "ordem.json").write_text(json.dumps([p["id"] for p in ordem if p.get("img")]), encoding="utf-8")
    vivos = [p for p in bons if not p["morte_ano"]]
    print(f"  vivos {len(vivos)}; por ofício {Counter(k for p in bons for k in p['pp'])}")
    print("  no topo hoje:", ", ".join(f"{p['nome_en']} {p['f5'][-2]}/{p['tal']}" for p in bons[:12]))


def _fama_em(p, passos, ano):
    i = max(0, min(len(passos) - 1, (ano - passos[0]) // 5))
    return max(p["f5"][i], p["f5"][min(i + 1, len(passos) - 1)])


if __name__ == "__main__":
    sys.exit(main())
