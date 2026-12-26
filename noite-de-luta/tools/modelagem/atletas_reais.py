#!/usr/bin/env python3
"""Notas de cada atleta real -> data/world/atletas_reais.json (3.64.0).

As notas (notas_atletas.txt) foram escritas olhando a foto de corpo inteiro de cada atleta:
  slug;M G H;cabelo;barba;tinta
M músculo 1-5, G gordura 1-5, H pelo no peito 0-3. Barba: n nenhuma, s por fazer, c curta ou
cheia, C longa, g cavanhaque, m bigode, q sem bigode. Tinta: "-" sem tatuagem, ou pares
lugar+lado=desenho (d ombro, f antebraço, p peitoral, k costela, v clavícula, n pescoço, C peito
inteiro, s esterno, b barriga). Quem só aparece vestido na foto tem corpo "0 0 0" e tinta "?":
entram o corte, a barba e a cor; o corpo e as tatuagens seguem os do jogo. As fotos ficam fora do
projeto.

silhueta_atletas.json guarda proporções do contorno do corpo na mesma foto, medidas no tamanho do
tronco: ombro (S), cintura (W), pescoço (N) e tronco sobre cabeça (TH). L é a claridade da pele.

Uso: python3 tools/modelagem/atletas_reais.py   (na pasta noite-de-luta)
"""
import json, re, statistics as st, unicodedata, zlib
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
AQUI = Path(__file__).resolve().parent
MUNDO = RAIZ / "data/world"

HAIR = {
    "careca": (["Careca"], ["Careca"]),
    "raspado": (["Raspado", "Raspado rente", "Buzz com degradê", "Militar baixo com contorno natural"], ["Raspado", "Raspado rente", "Buzz com degradê"]),
    "maquina": (["Máquina 2", "Máquina 3", "Militar", "Buzz navalhado", "Militar com degradê navalhado"],
                ["Máquina 2", "Waves", "Waves com degradê", "Buzz navalhado", "Crespo baixo com degradê"]),
    "curto": (["Curto", "Degradê", "Degradê social", "Degradê baixo", "Degradê médio", "Social natural", "Ivy League", "Curto texturizado",
               "Topete curto com degradê navalhado", "Social curto", "Para trás curto"],
              ["Crespo curto", "Crespo curto com low taper e contorno", "Crespo baixo com degradê", "Afro com degradê baixo",
               "Crespo curto com degradê navalhado e contorno", "Waves com degradê"]),
    "curto_tras": (["Para trás com degradê", "Para trás curto", "Liso para trás rente", "Penteado para trás"], ["Para trás com degradê", "Para trás curto"]),
    "topete": (["Topete", "Topete com volume", "Topete bagunçado curto", "Topete curto natural", "Topete texturizado de lado", "Degradê com topete baixo",
                "Topete curto escovado com entradas"], ["Topete", "Curto texturizado", "Topete penteado navalhado"]),
    "medio": (["Liso médio", "Ondulado médio", "Médio desarrumado", "Médio ondulado para trás", "Médio com franja cortina"], ["Ondulado médio", "Locs médios"]),
    "longo": (["Longo", "Longo solto repartido", "Longo ondulado", "Longo liso em camadas", "Longo para trás"], ["Longo", "Longo ondulado", "Cacheado longo"]),
    "longo_preso": (["Samurai", "Coque", "Coque com undercut"], ["Samurai", "Dreads presos"]),
    "trancas": (["Tranças nagô", "Nagô com degradê", "Nagô reto com degradê"], ["Tranças nagô", "Nagô com degradê", "Nagô reto com degradê"]),
    "trancinhas": (["Tranças nagô", "Nagô com degradê", "Tranças finas presas"], ["Tranças nagô", "Nagô com degradê", "Tranças finas presas"]),
    "trancas_longas": (["Box braids", "Duas tranças boxeadoras"], ["Box braids", "Tranças longas com degradê"]),
    "dreads_curto": (["Locs curtos", "Dreads com degradê", "Locs curtas com degradê baixo"], ["Locs curtos", "Dreads com degradê", "Locs curtas com degradê baixo"]),
    "twists": (["Twists curtos", "Twists médios"], ["Twists curtos", "Twists médios"]),
    "afro": (["Afro curto", "Afro médio", "Crespo médio natural"], ["Afro curto", "Afro médio", "Crespo médio natural"]),
    "afro_grande": (["Black power", "Black power alto"], ["Black power", "Black power alto"]),
    "flattop": (["High top", "Flat top"], ["High top", "Flat top"]),
    "cacheado": (["Cacheado", "Cacheado com degradê", "Cacheado curto", "Cachos no alto com low taper", "Topete cacheado"],
                 ["Cacheado", "Cacheado com degradê", "Cacheado curto", "Cachos no alto com low taper"]),
    "cacheado_medio": (["Cachos soltos médios", "Cacheado volumoso", "Cachos médios"], ["Cachos soltos médios", "Cacheado volumoso", "Cachos médios"]),
    "cacheado_longo": (["Cacheado longo"], ["Cacheado longo"]),
    "coque": (["Coque", "Coque baixo", "Samurai"], ["Coque", "Coque baixo"]),
    "preso": (["Rabo de cavalo", "Coque baixo", "Rabo alto liso com base enrolada"], ["Rabo de cavalo", "Coque"]),
    "rabo": (["Rabo de cavalo", "Rabo alto liso com base enrolada"], ["Rabo de cavalo", "Rabo alto liso com base enrolada"]),
    "mullet": (["Mullet"], ["Mullet", "Mullet cacheado"]),
    "mullet_curto": (["Mullet com degradê", "Mullet curto com ondas naturais"], ["Mullet com degradê"]),
    "moicano": (["Moicano", "Faux hawk"], ["Moicano", "Moicano cacheado"]),
    "tigela": (["Tigela", "Franja"], ["Tigela"]),
}
# Curto bem baixo na foto: nos outros cortes o alto da cabeça sai alto demais.
LOW = (["Máquina 3", "Militar baixo com contorno natural"], ["Crespo baixo com degradê", "Waves com degradê", "Máquina 3"])
# Cortes que já servem para a mesma palavra, além dos escolhidos acima.
SAME = {
    "careca": "Careca",
    "raspado": "Raspado|Buzz|Máquina (zero|1)|Militar rente|Máquina 2$",
    "maquina": "Máquina|Militar|Buzz|Waves|Raspado|Ondas baixas|Crespo baixo",
    "curto": "Curto|Degradê$|Degradê (baixo|médio|social|naval)|Crop|C[ée]sar|French|francês|Social|Ivy|Militar|Crespo (curto|com|baixo)|Afro (curto|com degradê)|Waves|Topete curto|Máquina 3|Franja curta|Blowout|Taper|taper",
    "curto_tras": "para trás|Para trás|Penteado para trás|gel|Pompadour",
    "topete": "Topete|Pompadour|Undercut|Blowout|Faux|Repartido|Social|Texturizado|Espetado",
    "medio": "[Mm]édio|Flow|Surfista|Cortina|cortina|Wolf|ombro|Locs médios",
    "longo": "Longo|longo|longa|Rabo|Liso na altura|Trança única|Wolf",
    "longo_preso": "Samurai|Coque|Longo|Rabo",
    "trancas": "[Nn]agô|Trança|trança|Box braids", "trancinhas": "[Nn]agô|Trança|trança|Box braids",
    "trancas_longas": "Trança|trança|Box braids|[Nn]agô|boxeadora",
    "dreads_curto": "Dreads|Locs|Twists|Freeform", "twists": "Twists|Twist|Esponja|Locs",
    "afro": "Afro|Black power|Crespo|Esponja", "afro_grande": "Black power|Afro|afro",
    "flattop": "High top|Flat top|Black power alto|Frohawk", "cacheado": "[Cc]ach", "cacheado_medio": "[Cc]ach", "cacheado_longo": "Cach.* long",
    "coque": "Coque|coque|Samurai", "preso": "Coque|coque|Rabo|rabo|preso|Preso|Trança|trança|boxeadora",
    "rabo": "Rabo|rabo|Coque|preso", "mullet": "Mullet", "mullet_curto": "Mullet", "moicano": "Moicano|Faux|Crista",
    "tigela": "Tigela|Franja|franja",
}
# Tintura, risco e adereço só entram quando a foto mostra: nunca por aproximação.
FANCY = re.compile("descolor|platin|tingid|cobre|luzes|mechas|grisalh|prate|faixa|fita|ameixa|vinho|canela|"
                   "ruivo|loir|dourad|acobre|claras|desenho|risco|risca|curva|raio|branc|sal e pim|gelo|clar|noz|nós")
BEARD = {
    "n": ([0], {0, 205, 52}),
    "s": ([1, 10, 80, 81, 100], {1, 8, 10, 12, 20, 41, 52, 67, 80, 81, 86, 93, 94, 100, 101, 113, 119, 142, 147, 152, 170, 185, 186, 205,
          206, 207, 223, 227, 235, 236, 237, 260, 261}),
    "c": ([2, 36, 83, 85, 108, 109, 156, 162, 166], None),
    "C": ([3, 30, 97, 103, 115, 165], {3, 30, 97, 103, 115, 121, 158, 165, 184}),
    "g": ([4, 7, 23, 56, 87, 105, 161, 244], {4, 7, 14, 18, 19, 23, 33, 44, 46, 49, 55, 56, 57, 77, 87, 88, 90, 99, 102, 104, 105, 110, 112, 117, 124,
          126, 127, 145, 153, 161, 190, 191, 211, 212, 226, 243, 244, 262, 265}),
    "m": ([5, 21, 53, 54, 95], {5, 16, 20, 21, 29, 31, 34, 53, 54, 74, 89, 95, 98, 106, 114, 128, 155, 167, 171, 172, 185, 206, 208, 209, 225, 237, 240, 263, 264}),
    "q": ([15, 58, 163, 163, 168], {15, 58, 164, 163, 168, 176, 202, 207, 220, 250}),
}
BEARD_CURLY = {"c": [122, 125, 229, 2, 162], "C": [121, 178, 3], "g": [124, 4, 23, 87], "s": [1, 80, 100, 205]}
HC = {"": [0, 10, 14], "castanho": [2, 1, 15], "loiro": [4, 12, 5], "ruivo": [6, 18], "platinado": [7, 19], "vermelho": [13, 13], "azul": [0]}
HC_SAME = {"": {0, 1, 10, 14}, "castanho": {1, 2, 3, 15, 16, 8}, "loiro": {3, 4, 5, 9, 12, 16, 17}, "ruivo": {6, 8, 18},
           "platinado": {7, 19}, "vermelho": {13}, "azul": {0}}

SLOT = {"d": "delt", "f": "forearm", "p": "pec", "k": "flank", "v": "clav", "n": "neck", "C": "chest", "s": "sternum", "b": "belly"}
CENTRAL = {"chest", "sternum", "belly"}
ALIAS = {"stars": "star", "shield": "warrior_crest", "feather": "plume", "norse": "compass", "scorpion": "scarab", "cross_wings": "cross"}
WIDE = {"pulse", "orbit", "sierra", "moons", "pine", "sunburst", "wings", "eagle", "script", "blackletter", "roman", "mountain", "meander",
        "leaves", "pine_wings", "mural", "muralc", "tribal"}


def slugify(name):
    t = unicodedata.normalize("NFD", name.lower().replace("ł", "l").replace("ø", "o").replace("đ", "d"))
    return "-".join(re.sub(r"[^a-z0-9 -]", "", "".join(c for c in t if not unicodedata.combining(c))).replace("-", " ").split())


def pick(seq, slug, salt):
    return seq[zlib.crc32(f"{slug}/{salt}".encode()) % len(seq)]


def ink(slug, text):
    """Pescoço sem nota fica limpo: o sorteio não põe tinta em quem não tem."""
    out = {"neck_l": {"m": "none"}, "neck_r": {"m": "none"}}
    if text == "-":
        return out
    for part in text.split():
        place, m = part.split("=")
        zone, side = SLOT[place[0]], place[1:].strip("_")
        m = ALIAS.get(m, m)
        tone = 1  # preta
        if m == "muralc":
            tone = 0
        if zone == "chest" and m not in WIDE:
            zone = "sternum"
        if zone == "clav" and m not in WIDE:
            m = "leaves" if m in ("rose", "mural", "lotus") else "script"
        elif zone == "clav" and m in ("mural", "muralc"):
            m = "leaves"
        if zone not in ("chest", "clav", "belly"):
            m = {"blackletter": "script", "wings": "plume", "eagle": "raven", "pine_wings": "raven"}.get(m, m)
        if m in ("red_bolt", "crowned_t", "storm_dragon"):
            tone = 0
        sides = [""] if zone in CENTRAL else [f"_{s}" for s in (side or ("l" if zone_side(slug) else "r"))]
        for s in sides:
            spec = {"m": m, "tone": tone}
            if m == "mural":
                spec["tone"] = 0  # o próprio desenho já é preto e cinza
            if m in ("tribal", "band", "blackletter"):
                spec["finish"] = 3
            out[zone + s] = spec
    return out


def zone_side(slug):
    return zlib.crc32(slug.encode()) % 2


SKIN = [(25, 9.2), (30, 8.5), (35, 7.8), (40, 6.9), (45, 5.9), (50, 4.8), (55, 3.8), (60, 3.0), (65, 2.3), (70, 1.6), (76, 0.9)]


def curve(light):
    if light <= SKIN[0][0]:
        return SKIN[0][1]
    for (a, x), (b, y) in zip(SKIN, SKIN[1:]):
        if light <= b:
            return x + (y - x) * (light - a) / (b - a)
    return SKIN[-1][1]


# Tom comum de cada origem no elenco. Retrato de luz de ginásio engana a medida, então quem não tem foto
# de estúdio fica perto do tom da origem; quem tem pele escura foi anotado a olho (origens.txt, "~tom").
TOM = {"nor": 1.1, "cel": 0.8, "slv": 1.4, "eur": 1.6, "bal": 1.9, "cau": 2.2, "med": 2.5, "eas": 2.4, "cas": 2.8, "arb": 3.3,
       "naf": 3.6, "lat": 3.8, "sea": 4.0, "pac": 4.6, "sas": 5.2, "and": 4.6, "mix": 5.6, "afr": 8.0, "hae": 7.0, "nil": 9.4, "sah": 8.0}

PISO = {"lat": 2.8, "pac": 3.4, "naf": 2.8, "sas": 4.2, "sea": 2.8, "mix": 3.4, "arb": 2.4}
REVISADOS = {"rose-namajunas", "valentina-shevchenko", "alex-pereira", "charles-oliveira", "ilia-topuria", "islam-makhachev",
             "alexa-grasso", "natalia-silva"}


def origens():
    """etnia por atleta, etnia padrão por país e tom visto a olho."""
    eth, land, tone = {}, {}, {}
    for line in (AQUI / "origens.txt").read_text().splitlines():
        if not line or line[0] == "#":
            continue
        head, *names = line.split()
        if head[0] == "=":
            land[head[1:]] = names[0]
        elif head[0] == "~":
            tone.update({n: float(head[1:]) for n in names})
        else:
            eth.update({n: head for n in names})
    return eth, land, tone


def clip(x, a=-0.95, b=0.95):
    return round(max(a, min(b, x)), 2)


def main():
    face = (RAIZ / "scripts/generation/face_gen.gd").read_text()

    def names(const):
        i = face.index("const " + const)
        j = face.index("= [", i) + 2
        return re.findall(r'"([^"]*)"', re.sub(r"#.*", "", face[j:face.index("\n]", j)]))
    hair_names, beard_names = names("HAIR_STYLES"), names("BEARDS")
    hand = json.loads((MUNDO / "retratos_reais.json").read_text())
    baked = json.loads((MUNDO / "modelos_foto.json").read_text())["atletas"]
    sil = json.loads((AQUI / "silhueta_atletas.json").read_text())
    tall = json.loads((AQUI / "altura_cabelo.json").read_text())
    likeness = json.loads((AQUI / "cortes_fotos.json").read_text())
    traits = json.loads((AQUI / "rosto_fotos.json").read_text())
    widths = json.loads((AQUI / "corpo_fotos.json").read_text())
    rows = {}
    women = set((AQUI / "mulheres.txt").read_text().split())
    for line in (AQUI / "notas_atletas.txt").read_text().splitlines():
        slug, body, hair, beard, art = line.split(";")
        rows[slug] = ([int(x) for x in body.split()], hair, beard, art)
    # Referência das proporções: a mediana de quem tem o mesmo sexo e a mesma nota de físico.
    base = {}
    for key in ("S", "W", "N", "TH"):
        for fem in (False, True):
            for g in range(1, 6):
                v = [sil[s][key] for s, r in rows.items() if s in sil and (s in women) == fem and min(abs(r[0][1] - g), 9) <= (0 if g == 1 else 1)]
                base[key, fem, g] = st.median(v) if len(v) >= 6 else None
        for fem in (False, True):
            last = None
            for g in range(1, 6):
                last = base[key, fem, g] = base[key, fem, g] or last
    # A ficha do elenco (nomes por extenso) é a camada de baixo: o que ela já acerta fica.
    color_names = names("HAIR_COLOR_NAMES")
    sheet = {}

    def walk(x):
        if isinstance(x, dict):
            if isinstance(x.get("visual"), dict) and "nome" in x:
                sheet[slugify(x["nome"] + " " + x.get("sobrenome", ""))] = x
            for v in x.values():
                walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
    walk(json.loads((MUNDO / "mundo_real.json").read_text()))
    # Origem: o elenco diz, ou origens.txt, ou o país (nations.json: a origem mais comum).
    own_eth, land_eth, seen_tone = origens()
    nations = {}
    for code, n in json.loads((MUNDO / "nations.json").read_text())["nations"].items():
        weight = {}
        for o in n.get("origins", []):
            total = sum(o["eth"].values())
            for k, v in o["eth"].items():
                weight[k] = weight.get(k, 0) + o["w"] * v / total
        if weight:
            nations[code] = max(weight, key=weight.get)
    folk, wrote = {}, {}
    for name in ("mundo_real.json", "elenco_regional.json"):
        for rowset in json.loads((MUNDO / name).read_text())["categorias"].values():
            for x in rowset:
                s = slugify(x["nome"] + " " + x.get("sobrenome", ""))
                if x.get("etnia"):
                    folk[s] = x["etnia"]
                elif s in own_eth or x.get("pais") in land_eth:
                    folk[s] = wrote[s] = own_eth.get(s) or land_eth[x["pais"]]
                else:
                    folk[s] = nations.get(x.get("pais"), "eur")
    out = {}
    stats = {"hs": 0, "bd": 0, "hc": 0}
    for slug, ((m, g, h), hair, beard, art) in rows.items():
        fem = slug in women
        row = sheet.get(slug, {})
        vis = row.get("visual", {})
        if slug in REVISADOS:
            continue  # os oito revisados à mão com o Murilo ficam como estão
        have = {}
        for name, key, table in (("cabelo", "hs", hair_names), ("barba", "bd", beard_names), ("cor_cabelo", "hc", color_names)):
            if vis.get(name) in table:
                have[key] = table.index(vis[name])
        if "pele" in vis:
            have["sk"] = vis["pele"]
        have.update(baked.get(slug, {}))
        forced = have.get("forca", [])
        for k, v in hand.get(slug, {}).items():
            if k not in forced:
                have[k] = v
        e = {}
        word, _, color = hair.partition(" ")
        # Pele: a claridade do peito na foto de estúdio (mesma luz para todos). Foto preto e branco
        # não tem a medida; com estudo à mão, a média dos dois.
        light = sil.get(slug, {}).get("L")
        if light is not None:
            tone = curve(light)
            if "sk" in hand.get(slug, {}):
                tone = (tone + float(hand[slug]["sk"])) / 2
            kin = folk.get(slug)
            if kin == "afr" and slug not in hand and slug not in seen_tone:
                tone = max(tone, 6.0 + 0.4 * tone)  # o brilho da luz de estúdio clareia a pele escura
            e["sk"] = have["sk"] = round(tone, 2)
        elif slug not in hand and slug in folk:
            base_tone = TOM.get(folk[slug], 2.5)
            e["sk"] = have["sk"] = round(base_tone + max(-1.0, min(1.0, (float(have.get("sk", base_tone)) - base_tone) * 0.3)), 2)
        if slug in seen_tone:
            e["sk"] = have["sk"] = seen_tone[slug]
        elif float(have.get("sk", 9)) < PISO.get(folk.get(slug), -9):
            # A luz de estúdio clareia: ninguém dessas origens fica com pele de porcelana.
            e["sk"] = have["sk"] = round(PISO[folk[slug]] + 0.25 * (max(0.5, float(have["sk"])) - PISO[folk[slug]]), 2)
        dark = float(have.get("sk", 4.0)) >= 6.6
        now = have.get("hs")
        ok = now is not None and re.search(SAME[word], hair_names[now]) and (not FANCY.search(hair_names[now]))
        if not ok:
            e["hs"] = hair_names.index(pick(HAIR[word][1 if dark else 0], slug, "cabelo"))
            stats["hs"] += 1
        # Entre os cortes do mesmo tipo, fica o de silhueta mais parecida com a da foto (cortes.py).
        crespo = re.compile("Crespo|Waves|Afro|Esponja|Locs|Twists|Dreads|[Nn]agô|Black power|High top|Freeform")
        straight = re.compile("Liso|Ivy|Social|[Ff]ranja|French|César|Repartido|Topete|Pompadour|desarrumado|Para trás")
        braided = word in ("trancas", "trancinhas", "trancas_longas", "dreads_curto", "twists", "afro", "afro_grande", "flattop")
        fits = [(i, k) for i, k in zip(*likeness.get(slug, ([], []))) if re.search(SAME[word], hair_names[i]) and not FANCY.search(hair_names[i])
                and (braided or not (straight if dark else crespo).search(hair_names[i]))
                and not (word == "curto_tras" and re.search("[Ll]ong", hair_names[i]))]
        if fits and word != "careca" and "semente" not in vis:
            # Empate técnico na silhueta: um dos quatro primeiros, para o elenco não repetir o mesmo desenho.
            near = [i for i, k in fits if k >= fits[0][1] - 3][:4]
            e["hs"] = pick(near, slug, "silhueta")
            stats["hs"] += 1
        # Altura do cabelo na foto: "curto" vai do quase raspado ao de dois dedos.
        high = tall.get(slug)
        if high is not None and word in ("curto", "topete", "maquina", "curto_tras") and not fem:
            if word == "curto" and high < 1.65 and not fits:
                e["hs"] = hair_names.index(pick(LOW[1 if dark else 0], slug, "rente"))
            e["an_volume"] = clip((high - 1.95) / 0.9, -0.95, 0.6)
        if have.get("hc") not in HC_SAME[color] and not (word == "careca" and not color):
            e["hc"] = pick(HC[color], slug, "cor")
            stats["hc"] += 1
        now = have.get("bd", -1 if not fem else 0)
        if fem:
            e["bd"] = 0
        else:
            picks, same = BEARD[beard]
            if same is None:
                bad = BEARD["n"][1] | BEARD["m"][1] | BEARD["g"][1] | BEARD["q"][1]
                ok = now >= 0 and now not in bad and re.search("Curta|aparada|baixa|emana|degradê|Barba alta|Desenhada|Cerrada", beard_names[now])
            else:
                ok = now in same
            if not ok or FANCY.search(beard_names[now]):
                e["bd"] = pick(BEARD_CURLY.get(beard, picks) if dark else picks, slug, "barba")
                stats["bd"] += 1
        if art not in ("-", "?") or m:
            e["tt"] = 0
            e["ink"] = ink(slug, "-" if art == "?" else art)
        if not m:
            out[slug] = e
            continue
        # Físico.
        e["ms"] = {1: 0.2, 2: 0.32, 3: 0.46, 4: 0.62, 5: 0.82}[m]
        fat = {1: 0.17, 2: 0.24, 3: 0.33, 4: 0.42, 5: 0.5} if fem else {1: 0.11, 2: 0.175, 3: 0.27, 4: 0.37, 5: 0.48}
        e["bf"] = fat[g] - (0.015 if m == 5 and g == 1 else 0.0)
        q = sil.get(slug)
        if q:
            dev = {k: q[k] / base[k, fem, g] - 1.0 for k in ("S", "W", "N", "TH")}
            taper = dev["W"]
            e["ms"] += max(-0.06, min(0.06, dev["S"] * 0.5))
            e["bf"] += max(-0.02, min(0.03, taper * 0.2))
            e["an_shoulders"] = clip(dev["S"] / 0.16 * 0.85)
            e["an_ribs"] = clip(dev["S"] / 0.105 * 0.3)
            e["an_lats"] = clip((dev["S"] - taper) / 0.18 * 0.35)
            e["an_waist"] = clip(taper / 0.14 * 0.75)
            e["an_hips"] = clip(taper / 0.15 * 0.3)
            e["an_torso"] = clip(dev["TH"] / 0.12 * 0.35, -0.7, 0.7)
            if not fem and word not in ("longo", "medio", "cacheado_medio", "cacheado_longo", "trancas_longas", "tigela", "mullet"):
                e["an_neck_width"] = clip(dev["N"] / 0.17 * 0.5, -0.8, 0.8)
        up = (m - 3.75) * 0.36
        e["an_upper"] = clip(up)
        e["an_delts"] = clip(up * 0.8)
        e["an_pecs"] = clip(up * 0.7 + 0.12 * (g - 1.4))
        e["an_abdomen"] = clip(-0.35 + 0.33 * (g - 1))
        e["an_cuts"] = clip(0.15 + 0.3 * (m - 3.75) - 0.42 * (g - 1.2))
        e["an_veins"] = clip(-0.05 + 0.3 * (m - 3.75) - 0.35 * (g - 1.2))
        e["ms"], e["bf"] = round(e["ms"], 3), round(e["bf"], 3)
        if not fem:
            e["chest_hair"] = [0.0, 0.3, 0.6, 0.92][h]
        out[slug] = e
    # Larguras do corpo na foto de corpo inteiro (corpo_medidas.py), inclusive dos revisados: nelas
    # não há escolha de desenho, só medida.
    for slug, row in widths.items():
        out.setdefault(slug, {})["mc"] = row
    # Acertos feitos olhando a foto, por cima de tudo.
    fixed = set()
    for line in (AQUI / "acertos_atletas.txt").read_text().splitlines():
        if line and line[0] != "#":
            slug, _, fix = line.partition(" ")
            fix = json.loads(fix)
            out.setdefault(slug, {}).update(fix)
            fixed |= {(slug, k) for k in fix}
    # Cor dos olhos, expressão e tons do rosto na foto (rosto_medidas.py).
    # A luz forte da foto clareia e avermelha a pele, e a pele entre os fios clareia a barba: só parte entra.
    for slug, row in traits.items():
        row = dict(row)
        if "ps" in row:
            row["ps"] = [round(v * 0.5) for v in row["ps"]]
        if "pm" in row:
            row["pm"] = row["pm"][:4] + [round(v * k) for v, k in zip(row["pm"][4:], (0.55, 0.8, 0.8))]
        if slug in REVISADOS:
            row = {k: v for k, v in row.items() if k in ("tm", "pm", "ps")}
        out.setdefault(slug, {}).update({k: v for k, v in row.items() if (slug, k) not in fixed})
    # Visual completo de fábrica: a semente diz ao jogo que o jogador não trocou o rosto (RealPhotos._factory_look).
    for slug, row in sheet.items():
        if "semente" in row.get("visual", {}):
            for k in ("hs", "bd"):
                if (slug, k) not in fixed:
                    out.get(slug, {}).pop(k, None)
            out.setdefault(slug, {})["fab"] = row["visual"]["semente"]
    for slug, kin in wrote.items():
        out.setdefault(slug, {})["eth"] = kin
    # Ninguém do elenco aparece grisalho nas fotos: sem isto o jogo sorteava fio branco pela idade.
    for slug in folk:
        if slug not in REVISADOS and "gr" not in hand.get(slug, {}) and "grisalho" not in sheet.get(slug, {}).get("visual", {}):
            out.setdefault(slug, {})["gris"] = 0
    doc = "Aparência conferida na foto de corpo inteiro de cada atleta (tools/modelagem/atletas_reais.py): corte, barba, cor, físico, proporções e tatuagens."
    lines = [f'"{s}": ' + json.dumps(out[s], ensure_ascii=False, separators=(",", ":")) for s in sorted(out)]
    (MUNDO / "atletas_reais.json").write_text('{"_doc": ' + json.dumps(doc, ensure_ascii=False) + ', "versao": 1, "atletas": {\n' + ",\n".join(lines) + "\n}}\n")
    print(len(out), "atletas", stats, "com contorno", sum(s in sil for s in out))


main()
