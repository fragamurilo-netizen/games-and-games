#!/usr/bin/env python3
"""Nomes do Brasil e dos Estados Unidos a partir das estatísticas públicas: escreve 0_dados.txt.

Uso: python3 -I tools/nomes/gera_base.py PASTA_DOS_DADOS
A pasta (fora do repositório) traz:
  ibge_rank.json, ibge_det.json, ibge_uf.json   API de nomes do Censo 2022 do IBGE (v3/nomes)
  us_baby.csv                                   nomes de bebês por ano da SSA (1880 a 2008)
  us_surn.zip                                   sobrenomes do Censo 2010 dos Estados Unidos
O jogo não precisa disto: 0_dados.txt já está no repositório e só muda quando os dados mudam."""
import collections, csv, io, json, math, os, sys, unicodedata, zipfile
AQUI = os.path.dirname(os.path.abspath(__file__))
B = {}
exec(open(os.path.join(AQUI, "br_acentos.py"), encoding="utf8").read(), B)
DADOS = sys.argv[1]
DEC = [70, 80, 90, 100, 110]
COD = {70: "70", 80: "80", 90: "90", 100: "00", 110: "10"}


def plano(s):
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if unicodedata.category(c) != "Mn")


def le(n):
    return json.load(open(os.path.join(DADOS, n), encoding="utf8"))


def linha(chave, peso, teto):
    """'Nome*peso' do mais comum ao mais raro, peso de 1 a 999."""
    top = [(n, w) for n, w in sorted(peso.items(), key=lambda x: -x[1])[:teto]]
    m = top[0][1]
    return f"{chave}: " + ", ".join(f"{n}*{max(1, round(999 * w / m))}" for n, w in top if w / m > 0.002)


POP = {"Norte": 9, "Nordeste": 27, "Sudeste": 41, "Sul": 15, "Centro-Oeste": 8}


def brasil():
    r, d, u = le("ibge_rank.json"), le("ibge_det.json"), le("ibge_uf.json")
    ac_n = {plano(x): x for x in B["N"]}
    ac_s = {plano(x): x for x in B["S"]}
    reg = {"Norte": range(11, 18), "Nordeste": range(21, 30), "Sudeste": (31, 32, 33, 35), "Sul": (41, 42, 43),
           "Centro-Oeste": (50, 51, 52, 53)}
    nome = lambda k: ac_n.get(k, k.capitalize())
    sobre = lambda k: ac_s.get(k, k.capitalize())
    saida = []
    for rg, ufs in reg.items():
        saida.append(f"@br {POP[rg]} regiao={rg}")
        for sexo, tab, fora in (("m", "0|nome?sexo=M", B["FORA_N"]), ("f", "0|nome?sexo=F", B["FORA_F"])):
            nac = dict(map(tuple, r[tab])); tot = sum(nac.values())
            loc = collections.Counter()
            for x in ufs:
                for n, f in u[f"{x}|{tab[2:]}"]:
                    loc[n] += f
            comuns = [n for n in loc if n in nac]
            razao = sum(loc[n] for n in comuns) / sum(nac[n] for n in comuns)
            for D in DEC:
                c = {}
                for n, f in nac.items():
                    det = d.get(n)
                    if not det or not det[3] or n in fora:
                        continue
                    if (sexo == "m" and (det[2] or 0) > (det[1] or 0) * 0.5) or (sexo == "f" and (det[1] or 0) > (det[2] or 0) * 0.5):
                        continue
                    pico = 2022 - det[3]
                    larg = 9.0 if pico > 1975 else 14.0
                    dens = math.exp(-0.5 * ((1905 + D - pico) / larg) ** 2) / larg
                    # Nome que atravessa gerações (João, Ana, Pedro) tem idade mediana no meio:
                    # uma parte fica espalhada por todas as décadas.
                    dens = dens * 0.85 + 0.15 / 70.0
                    lr = min(3.0, max(0.25, loc[n] / (f * razao))) if n in loc else 0.55
                    c[nome(n)] = c.get(nome(n), 0) + f * dens * lr
                if sexo == "m" and rg in ("Sudeste", "Sul") and "Raimundo" in c:
                    c["Raimundo"] *= 0.3
                # João e José quase sempre vêm com outro nome, e a lista de compostos já cuida deles.
                c = {n: (v * (0.45 if n in ("João", "José", "Ana", "Maria") else 1.0)) ** 0.78 for n, v in c.items()}
                saida.append(linha(sexo + COD[D], c, 170 if sexo == "m" else 110))
        loc = collections.Counter()
        for x in ufs:
            for n, f in u[f"{x}|sobrenome"]:
                if n not in B["FORA_S"]:
                    loc[n] += f
        nac = {n: f for n, f in r["0|sobrenome"] if n not in B["FORA_S"]}
        fat = sum(loc[n] for n in loc if n in nac) / sum(nac[n] for n in loc if n in nac)
        c = {}
        for n, f in nac.items():
            c[sobre(n)] = loc[n] if n in loc else f * fat * 0.35
        for n, f in loc.items():
            c[sobre(n)] = max(c.get(sobre(n), 0), f)
        # O Silva e o Santos de verdade seriam um quarto dos lutadores; no cartel a repetição cansa.
        c = {n: f ** 0.72 for n, f in c.items()}
        saida.append(linha("l", c, 330))
        for D, t in B["COMPOSTO_M"].items():
            saida.append(f"cm{COD[D]}: {t}")
        saida.append("cf*: " + B["COMPOSTO_F"])
    return saida


LATINOS = set("""Jose Juan Luis Carlos Jesus Miguel Alejandro Francisco Jorge Pedro Ricardo Eduardo Javier Fernando Hector
Sergio Cesar Angel Manuel Roberto Mario Raul Ruben Armando Andres Enrique Ramon Salvador Gerardo Alberto Alfredo Arturo Julio
Jaime Pablo Edgar Omar Marco Oscar Diego Rafael Gabriel Antonio Marcos Alexis Ernesto Rodolfo Guillermo Gustavo Esteban Felipe
Santiago Emilio Rogelio Alfonso Ismael Rene Adan Rodrigo Leonel Abraham Israel Maria Guadalupe Ana Juana Esmeralda Alejandra
Mariana Gabriela Daniela Andrea Karina Adriana Yolanda Diana Marisol Jazmin Perla Ximena Valeria Camila Mercedes Rosa Carmen
Malik Jamal Tyrone Darnell Jermaine Deandre Demetrius Terrance Terrence Jamar Lamar Tyrell Dashawn Marquis Kareem Rashad
Cedric Reginald Jalen Jaylen Deshawn Devonte Trevon Tyrese Keshawn Jamarcus Latoya Tamika Ebony Lakisha Imani Aaliyah Kiara
Latasha Kenya Latonya Raven Tanisha Precious Shanice Ali Muhammad Mohammed Ahmed Ibrahim Quinton Jerome Maurice Darius Jayden
Moises Ivan Andy Erick Jonathon Nayeli Genesis Leslie Alondra""".split())
MAC = {"MACDONALD": "MacDonald", "MACKENZIE": "MacKenzie", "MACLEOD": "MacLeod", "MACKAY": "MacKay"}
APO = {"OBRIEN": "O'Brien", "OCONNOR": "O'Connor", "ONEILL": "O'Neill", "ONEAL": "O'Neal", "ODONNELL": "O'Donnell",
       "OCONNELL": "O'Connell", "OKEEFE": "O'Keefe", "OLEARY": "O'Leary", "OHARA": "O'Hara", "OREILLY": "O'Reilly",
       "OROURKE": "O'Rourke", "OSHEA": "O'Shea", "OMALLEY": "O'Malley", "OROURKE": "O'Rourke", "OTOOLE": "O'Toole",
       "DELUCA": "DeLuca", "DEROSA": "DeRosa", "DEMARCO": "DeMarco", "VANDYKE": "Van Dyke", "STCLAIR": "St. Clair"}
# Sobrenome de outra família (asiática, latina) ou que se confunde com prenome feminino.
FORA_US = set("SINGH PATEL KHAN ALI DELACRUZ DEJESUS DELAROSA DELEON SILVA COSTA".split())


def eua():
    anos = collections.defaultdict(lambda: collections.Counter())
    for x in csv.DictReader(open(os.path.join(DADOS, "us_baby.csv"), encoding="utf8")):
        a = int(x["year"])
        for D, (i, f) in {70: (1970, 1979), 80: (1980, 1989), 90: (1990, 1999), 100: (2000, 2008), 110: (2006, 2008)}.items():
            if i <= a <= f and x["name"] not in LATINOS:
                anos[(x["sex"][0], D)][x["name"]] += float(x["percent"])
    nomes = []
    for D in DEC:
        nomes.append(linha("m" + COD[D], anos[("b", D)], 190))
    for D in DEC:
        nomes.append(linha("f" + COD[D], anos[("g", D)], 130))
    z = zipfile.ZipFile(os.path.join(DADOS, "us_surn.zip"))
    br, pr = {}, {}
    pct = lambda s: float(s) if s.replace(".", "").isdigit() else 0.0
    for x in csv.DictReader(io.TextIOWrapper(z.open("Names_2010Census.csv"), "utf8")):
        n = x["name"]
        if int(x["rank"] or 0) > 2600 or int(x["rank"] or 0) == 0 or n in FORA_US:
            continue
        q = int(x["count"])
        bonito = APO.get(n) or MAC.get(n) or ("Mc" + n[2:].capitalize() if n.startswith("MC") and len(n) > 4 else n.capitalize())
        w, b = pct(x["pctwhite"]), pct(x["pctblack"])
        if w >= 62 and pct(x["pcthispanic"]) < 12 and pct(x["pctapi"]) < 12:
            br[bonito] = (q * w / 100) ** 0.8
        if b >= 16:
            pr[bonito] = (q * b / 100) ** 0.8
    return nomes, linha("l", br, 620), linha("l", pr, 260)


nomes, brancos, negros = eua()
with open(os.path.join(AQUI, "0_dados.txt"), "w", encoding="utf8") as s:
    s.write("# Gerado por gera_base.py a partir do IBGE (Censo 2022), da SSA e do Censo 2010 dos EUA.\n")
    s.write("\n".join(brasil()) + "\n")
    s.write("$US\n" + "\n".join(nomes) + "\n$US_WHITE\n" + brancos + "\n$US_BLACK\n" + negros + "\n")
