"""Passo 20: pedidos das pessoas inteiras (`gente`), uma foto por atleta.

Uso: 20_gente.py demanda.json saida.json homens mulheres [primeiro_homem primeira_mulher]
Os dois últimos números continuam uma lista anterior: outro sorteio, sem repetir número nem semente.

`demanda.json` vem de `20_demanda.gd` e diz o que os atletas gerados do jogo
pedem: origem, corte, barba, cor do fio, tom, idade e porte. A lista daqui segue
a mesma mistura, com um piso para os grupos raros. São pessoas fictícias. Nenhum
nome ou foto de atleta entra no pedido.
"""
import collections
import json
import random
import sys

R = random.Random(4220)
# País -> como chamar em inglês. O país da ficha entra no pedido, para o rosto combinar com ele.
PAIS = {p.split(":")[0]: p.split(":")[1].replace("_", " ") for p in (
    "USA:American BRA:Brazilian RUS:Russian MEX:Mexican POL:Polish ENG:English CHN:Chinese CAN:Canadian AUS:Australian JPN:Japanese FRA:French KOR:Korean GEO:Georgian KAZ:Kazakh "
    "CZE:Czech UKR:Ukrainian IRL:Irish ITA:Italian SWE:Swedish RSA:South_African NED:Dutch NZL:New_Zealander NGA:Nigerian ESP:Spanish UZB:Uzbek VEN:Venezuelan ARG:Argentine PER:Peruvian "
    "GER:German CMR:Cameroonian KGZ:Kyrgyz THA:Thai CRO:Croatian ARM:Armenian POR:Portuguese ECU:Ecuadorian AZE:Azerbaijani BLR:Belarusian UAE:Emirati CHI:Chilean SVK:Slovak SCO:Scottish "
    "WAL:Welsh IRN:Iranian SUI:Swiss TUR:Turkish COL:Colombian TJK:Tajik AUT:Austrian COD:Congolese IND:Indian CUB:Cuban PUR:Puerto_Rican JAM:Jamaican MAR:Moroccan PHI:Filipino SRB:Serbian "
    "SEN:Senegalese LTU:Lithuanian ALG:Algerian ALB:Albanian FIN:Finnish URU:Uruguayan ROU:Romanian ANG:Angolan MDA:Moldovan GRE:Greek DEN:Danish BUL:Bulgarian BIH:Bosnian ISL:Icelandic "
    "CRC:Costa_Rican NOR:Norwegian DOM:Dominican TUN:Tunisian PAN:Panamanian KSA:Saudi GHA:Ghanaian HUN:Hungarian BEL:Belgian TPE:Taiwanese SVN:Slovenian VIE:Vietnamese EGY:Egyptian "
    "MNE:Montenegrin PAR:Paraguayan BOL:Bolivian ZIM:Zimbabwean AFG:Afghan").split()}
# Origem de FaceGen -> países em que o gentílico basta, e o que pedir quando o país é de mistura.
CASA = {
    0: "ENG SWE NED GER ISL NOR DEN FIN", 1: "FRA AUT SUI BEL CZE GER ENG HUN SVN", 2: "ITA ESP POR GRE", 3: "UAE KSA EGY", 4: "", 5: "", 6: "", 7: "NGA CMR COD JAM ANG GHA ZIM", 8: "CHN JPN KOR TPE",
    9: "IND", 10: "", 11: "", 12: "THA PHI VIE", 13: "RUS UKR POL BLR SVK CZE LTU", 14: "CRO SRB ALB BUL ROU BIH MNE MDA SVN", 15: "IRL SCO WAL", 16: "GEO ARM AZE TUR IRN", 17: "MAR ALG TUN", 18: "KAZ KGZ UZB",
    19: "", 20: "", 21: "SEN",
}
MOLDE = {0: "white {}", 1: "white {}", 2: "olive-skinned Mediterranean {}", 3: "Arab {}", 4: "{} mestizo", 5: "indigenous {}", 6: "mixed-race {}", 7: "Black {}"}
POVO = {
    3: ["Lebanese Arab", "Iraqi Arab", "Jordanian Arab"], 5: ["Peruvian Andean", "Bolivian Quechua", "indigenous Brazilian"], 8: ["Chinese", "Korean", "Japanese"], 9: ["Indian Punjabi", "Pakistani", "Indian"],
    10: ["Ethiopian", "Somali", "Eritrean"], 11: ["Samoan", "Maori", "native Hawaiian", "Tongan"], 12: ["Filipino", "Thai", "Indonesian", "Vietnamese"], 13: ["Russian", "Ukrainian", "Polish"],
    14: ["Serbian", "Croatian", "Albanian", "Bulgarian"], 15: ["Irish", "Scottish", "Welsh"], 16: ["Turkish", "Armenian", "Georgian", "Iranian"], 17: ["Moroccan Berber", "Algerian", "Tunisian"],
    18: ["Kazakh", "Kyrgyz", "Mongolian"], 19: ["South Sudanese", "Kenyan", "Ugandan"], 20: ["Fijian Melanesian", "Papua New Guinean"], 21: ["Senegalese", "Malian", "Guinean Fula"],
}
RARO = {("RUS", 16): ["Dagestani", "Chechen", "Dagestani", "Ingush", "Ossetian"], ("RUS", 18): ["Tatar", "Buryat", "Kalmyk"], ("USA", 4): ["Mexican American", "Mexican American", "Salvadoran American"],
        ("USA", 7): ["African American"], ("USA", 6): ["biracial African American", "mixed-race American"], ("BRA", 6): ["Brazilian pardo", "mixed-race Brazilian"], ("UZB", 16): ["Uzbek"], ("TJK", 16): ["Tajik"],
        ("AFG", 16): ["Afghan"], ("BRA", 5): ["indigenous Brazilian"], ("BRA", 8): ["Japanese Brazilian"], ("USA", 8): ["Korean American", "Chinese American", "Japanese American"]}


def povo(nat, e):
    if (nat, e) in RARO:
        return R.choice(RARO[nat, e])
    if nat in CASA[e].split() and nat in PAIS:
        return PAIS[nat]
    if e in MOLDE and e not in (3, 5) and nat in PAIS:
        return MOLDE[e].format(PAIS[nat])
    return R.choice(POVO[e]) if e in POVO else MOLDE[e].format(PAIS.get(nat, "American"))


CORTE = {
    "careca": ["completely bald shaved head", "bald head"],
    "raspado": ["very short buzz cut", "buzz cut with sharp hairline", "short military buzz cut"],
    "curto": ["short crew cut", "short cropped hair with faded sides", "short plain haircut", "short taper fade haircut"],
    "social": ["short side-parted hair", "short slicked back hair", "short combed hair", "ivy league haircut"],
    "topete": ["textured quiff with faded sides", "medium hair swept up with undercut", "short messy hair", "spiky short hair", "pompadour with faded sides"],
    "franja": ["french crop with short fringe", "messy fringe over forehead", "blunt short fringe with faded sides", "textured crop with fade"],
    "medio": ["medium length hair tucked behind the ears", "middle-parted curtain hair", "medium messy hair"],
    "longo": ["long loose straight hair", "shoulder-length wavy hair"],
    "preso": ["long hair tied back in a man bun", "hair tied back in a low bun", "top knot with shaved sides"],
    "mullet": ["mullet haircut with short sides"],
    "moicano": ["short mohawk with shaved sides", "faux hawk with shaved sides"],
    "ralo": ["receding thin short hair", "balding on top with short hair on the sides"],
    "cacho": ["short curly hair with faded sides", "curly top with taper fade", "short tight curls"],
    "cacho_medio": ["medium loose curly hair", "voluminous curly hair"],
    "cacho_longo": ["long curly hair to the shoulders"],
    "crespo": ["very short afro hair", "short coily hair with fade", "short 360 waves hair"],
    "afro": ["medium round afro", "big afro hair"],
    "twists": ["short twists with faded sides", "short dreadlocks on top with faded sides", "sponge curls with high fade"],
    "locs": ["long dreadlocks tied back", "shoulder-length dreadlocks"],
    "tranca": ["cornrows braided back", "tight cornrows with faded sides", "box braids tied back"],
}
CORTE_F = {
    "careca": ["shaved bald head"], "raspado": ["short buzz cut"], "curto": ["short pixie cut"], "social": ["short pixie cut combed to the side"],
    "topete": ["short undercut pixie hair"], "franja": ["hair tied back with blunt bangs", "ponytail with side bangs"],
    "medio": ["bob haircut", "chin-length hair tucked behind the ears"],
    "longo": ["long straight hair behind the shoulders", "long wavy hair behind the shoulders"],
    "preso": ["hair pulled back in a tight ponytail", "hair in a tight bun", "slicked back hair in a low bun", "high ponytail with loose strands"],
    "mullet": ["short shaggy mullet"], "moicano": ["short mohawk with shaved sides"], "ralo": ["short thin hair"],
    "cacho": ["short curly hair"], "cacho_medio": ["natural curly hair to the jaw"], "cacho_longo": ["long curly hair behind the shoulders"],
    "crespo": ["very short natural afro hair"], "afro": ["round natural afro"], "twists": ["short twists"], "locs": ["dreadlocks tied back"],
    "tranca": ["two tight dutch boxer braids", "two french braids", "cornrows braided back", "hair in tight fight braids", "single french braid"],
}
BARBA = {
    "limpo": ["clean-shaven"], "sombra": ["light stubble", "heavy stubble", "five o'clock shadow", "patchy stubble"], "curta": ["short full beard", "short trimmed beard"],
    "cheia": ["thick full beard"], "longa": ["very long bushy beard"], "cavanhaque": ["goatee", "goatee with thin mustache"], "bigode": ["mustache only"],
    "sem_bigode": ["chinstrap beard without mustache", "thick beard with shaved mustache"],
}
MARCA = ["crooked broken nose", "flattened boxer nose", "large hooked nose", "wide nose", "narrow long nose", "small upturned nose", "cauliflower ears", "cauliflower ears", "protruding ears",
         "deep-set eyes", "heavy brow ridge", "hooded eyes", "thick eyebrows", "sparse eyebrows", "acne scars", "small scar on eyebrow", "scar on cheek", "forehead wrinkles", "wide-set eyes",
         "close-set eyes", "thin lips", "full lips", "cleft chin", "dark circles under eyes", "weathered skin", "asymmetrical face", "high cheekbones", "weak chin", "pointed chin", "crooked mouth"]
MARCA_F = [m for m in MARCA if m not in ("cauliflower ears", "weak chin", "crooked mouth")] + ["small mole on cheek", "round nose tip"]
PORTE = [(63, ["lean face", "gaunt cheeks", "narrow face"]), (78, ["lean face", "square jaw", "oval face", "long face"]), (95, ["square jaw", "wide jaw", "strong face"]), (999, ["heavy wide face, thick neck", "round fleshy face, thick neck", "big square head, thick neck"])]
PORTE_F = [(54, ["small lean face", "narrow face"]), (62, ["oval face", "round face", "long face"]), (999, ["square jaw", "wide face", "strong jaw"])]
# Peso da ficha dito logo no começo do pedido. No meio da frase o modelo esquece e todo mundo sai magro.
CORPO = [(74, [""]), (88, ["", "", "stocky "]), (97, ["", "stocky ", "burly ", "sturdy "]), (999, ["chubby overweight ", "huge fat ", "burly stocky ", "burly stocky ", "huge muscular ", "big heavyset "])]
CORPO_F = [(60, [""]), (66, ["", "sturdy "]), (999, ["sturdy ", "heavyset ", "stocky muscular "])]
# O modelo também puxa para rosto de propaganda. Metade dos pedidos diz que a pessoa é comum.
COMUM = ["", "", "ordinary ", "ordinary plain-looking ", "ordinary unattractive ", "rugged "]
JEITO = ["neutral expression"] * 5 + ["stern expression", "stern expression", "calm expression", "tired expression", "slight smirk", "confident look", "faint closed-mouth smile"]


def fio(c, gris):
    r, g, b = c
    y = .299 * r + .587 * g + .114 * b
    if gris > .55:
        return "gray"
    if gris > .25:
        return "graying dark"
    if y > .56:
        return "bleached platinum blonde" if r - b < .22 else "blonde"
    if r - g > .17 and y > .2:
        return "ginger red"
    if y > .40:
        return "dirty blonde"
    if y > .27:
        return "light brown"
    return "brown" if y > .16 else ("dark brown" if y > .10 else "black")


def pele(t, eth):
    if t < .30:
        return "very dark skin"
    if t < .40:
        return "dark brown skin"
    if t < .50:
        return "brown skin"
    if t < .56:
        return "tan skin"
    return "pale skin" if t > .66 and eth in (0, 1, 13, 15) else ""


def amostra(dem, n, fem):
    """Quantas pessoas de cada origem um mundo novo pede, com folga: cada atleta tem a sua."""
    dem = [d for d in dem if bool(d["fem"]) == fem]
    mundos = len({d["mundo"] for d in dem if d["mundo"] != "save"})
    por = collections.defaultdict(list)
    for d in dem:
        por[int(d["eth"])].append(d)
    soma = {e: sum(d["mundo"] != "save" for d in v) / mundos for e, v in por.items()}
    folga = {e: soma.get(e, 0) + (1.0 if fem else 2.0) + .9 * soma.get(e, 0) ** .5 for e in range(22)}
    tot = sum(folga.values())
    out = []
    for e, p in folga.items():
        k = max(2 if fem else 4, round(n * p / tot))
        fonte = por.get(e) or [d for v in por.values() for d in v]
        cortes = collections.Counter(d["cut"] for d in fonte)
        # Corte raro também precisa de foto: sorteio com o peso suavizado, sem repetir a ficha.
        fila = sorted(fonte, key=lambda d: R.random() ** (1 / cortes[d["cut"]] ** -.2), reverse=True)
        while len(fila) < k:
            fila += R.sample(fonte, len(fonte))
        out += [dict(d, eth=e) for d in fila[:k]]
    R.shuffle(out)
    return out


def pedido(k, d, fem):
    e = int(d["eth"])
    gente = povo(d["nat"], e)
    idade = max(19, min(44, int(d["age"])))
    corte = d["cut"]
    cor = fio(d["hc"], d["gray"])
    txt = R.choice((CORTE_F if fem else CORTE)[corte])
    cabelo = txt if corte == "careca" else f"{cor} {txt}"
    barba = "" if fem else R.choice(BARBA[d["beard"]])
    kg = float(d["kg"] or (58 if fem else 78))
    porte = R.choice(next(v for lim, v in (PORTE_F if fem else PORTE) if kg <= lim))
    marcas = R.sample(MARCA_F if fem else MARCA, R.choice([1, 1, 2]))
    if d.get("freck") and d["tone"] > .5:
        marcas = marcas[:1] + ["freckles"]
    jeito = R.choice(JEITO)
    corpo = R.choice(next(v for lim, v in (CORPO_F if fem else CORPO) if kg <= lim))
    comum = R.choice(COMUM)
    if corpo and comum:
        # O texto passa de 77 fichas com duas marcas, e o fim dele (fundo e luz) seria cortado.
        marcas, porte = marcas[:1], porte.split(",")[0]
    partes = [f"{corpo}{idade} year old {gente} {'woman' if fem else 'man'}", "heavyweight fighter" if kg > 97 else "MMA fighter", "no makeup" if fem and comum else "", porte, pele(d["tone"], e), cabelo, barba, *marcas]
    p = f"RAW photo, headshot of {'an' if comum[:1] == 'o' else 'a'} {comum}" + ", ".join(x for x in partes if x)
    p += f", {'black sports bra, bare shoulders and arms visible' if fem else 'shirtless, bare shoulders, arms and chest visible'}, {jeito}, facing camera, plain dark gray backdrop, soft light, skin pores"
    return {"id": f"{'f' if fem else 'g'}{k:04d}", "p": p, "w": 1024, "h": 1024, "s": 9, "seed": 42200 + k + (50000 if fem else 0), "fem": fem, "eth": e, "idade": idade,
            "corte": corte, "barba": d["beard"], "cor": cor, "kg": kg, "tom": round(d["tone"], 3), "povo": gente, "nat": d["nat"]}


if __name__ == "__main__":
    dem = json.load(open(sys.argv[1]))
    dh, dm = map(int, sys.argv[5:7]) if len(sys.argv) > 6 else (0, 0)
    R.seed(R.random() + dh * 7919 + dm)
    h = [pedido(dh + k, d, False) for k, d in enumerate(amostra(dem, int(sys.argv[3]), False))]
    m = [pedido(dm + k, d, True) for k, d in enumerate(amostra(dem, int(sys.argv[4]), True))]
    lista = []
    while h or m:
        lista += [h.pop(0)] if h else []
        lista += [h.pop(0)] if h else []
        lista += [m.pop(0)] if m else []
    json.dump(lista, open(sys.argv[2], "w"), indent=0, ensure_ascii=False)
    print(len(lista), max(len(j["p"].split()) for j in lista))
