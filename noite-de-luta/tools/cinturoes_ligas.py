#!/usr/bin/env python3
"""Linhagem real dos cinturões das organizações fora do UFC, a partir da Wikipedia em inglês.

Uso:
  python3 tools/cinturoes_ligas.py baixar PASTA
  python3 -I tools/cinturoes_ligas.py montar PASTA data/world/cinturoes_ligas.json
  python3 -I tools/cinturoes_ligas.py conferir PASTA
  python3 -I tools/cinturoes_ligas.py aplicar data/world/cinturoes_ligas.json data/world/elenco_regional.json

As páginas entram como dados de fora: só expressões regulares, nada do texto é executado.
Cada reinado: {n: campeão, p: país, d: data, e: evento, v: de quem ganhou, i: interino,
def: [[vencido, data]], f: fim, m: motivo do fim}. Sem `f`, é o campeão de hoje.
"""
import datetime
import html
import json
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path

# código da casa no jogo -> (página, seção em que a linhagem começa, seções que não entram)
PAGINAS = {
    "ksw": ("Konfrontacja_Sztuk_Walki", "Championship history", ""),
    "oktagon": ("Oktagon_MMA", "Championship history", ""),
    "aca": ("Absolute_Championship_Akhmat", "Championship history", "Grand Prix champions"),
    "rizin": ("Rizin_Fighting_Federation", "Championship history", "Grand-Prix Champions"),
    "cw": ("Cage_Warriors", "Cage Warriors title history", "Most wins in title bouts"),
    "lfa": ("Legacy_Fighting_Alliance", "Championship history", "Most"),
    "cffc": ("Cage_Fury_Fighting_Championships", "Cage Fury Fighting Championships Title History", "Cage Fury Fighting Championships NextGen"),
    "brave": ("Brave_Combat_Federation", "Championship history", "Records"),
    "jungle": ("Jungle_Fight", "Men's Championship history", "Kickboxing Championship history"),
    "uaew": ("UAE_Warriors", "International Championship history", "Arabia Championship history"),
    "fen": ("Fight_Exclusive_Night", "Championship History", "Weight Categories"),
    "efc": ("Extreme_Fighting_Championship", "Men's championship history", "Most"),
    "one": ("List_of_ONE_Championship_champions", "Men's championship history", "Most wins in title bouts"),
}
# Títulos de regras diferentes do MMA ou de torneios de base.
FORA = re.compile(r"kickbox|muay|grappling|\bGI\b|tournament|grand prix|openweight|cruiser|super (heavy|light|welter)|nextgen|submission", re.I)
PESOS = [("super atomweight", 0), ("light heavyweight", 93), ("heavyweight", 120), ("middleweight", 84), ("welterweight", 77),
         ("lightweight", 70), ("featherweight", 66), ("bantamweight", 61), ("flyweight", 57), ("strawweight", 52), ("atomweight", 0)]
JOGO = {"M120", "M93", "M84", "M77", "M70", "M66", "M61", "M57", "F66", "F61", "F57", "F52"}
MES = {m: i + 1 for i, m in enumerate("jan feb mar apr may jun jul aug sep oct nov dec".split())}
PAIS = {"South Africa": "RSA", "ZAF": "RSA", "Japan": "JPN", "JAP": "JPN", "MMR": "MYA", "Myanmar": "MYA", "Brazil": "BRA", "IRE": "IRL",
        "Ireland": "IRL", "Democratic Republic of Congo": "COD", "DRC": "COD", "Jordan": "JOR", "LIT": "LTU", "Lithuania": "LTU",
        "China": "CHN", "South Korea": "KOR", "ROK": "KOR", "Georgia": "GEO", "ROM": "ROU", "MGL": "MNG", "Mongolia": "MNG",
        "Austria": "AUT", "Taiwan": "TPE", "Thailand": "THA", "Kazakhstan": "KAZ", "Slovakia": "SVK", "Germany": "GER", "GBR": "ENG",
        "UK": "ENG", "England": "ENG", "France": "FRA", "Lebanon": "LBN", "LIB": "LBN", "Wales": "WAL", "Philippines": "PHI",
        "Denmark": "DEN", "SER": "SRB", "Serbia": "SRB", "LAT": "LVA", "Cameroon": "CMR", "Italy": "ITA", "Finland": "FIN",
        "Zimbabwe": "ZIM", "BHN": "BHR", "Nigeria": "NGA", "NGR": "NGA", "Russia": "RUS", "Australia": "AUS", "Kyrgyzstan": "KGZ",
        "Turkey": "TUR", "Scotland": "SCO", "Malaysia": "MAS", "Cambodia": "CAM", "Cuba": "CUB", "Tajikistan": "TJK",
        "Czech Republic": "CZE", "Jamaica": "JAM", "PRI": "PUR", "Albania": "ALB", "Syria": "SYR", "Iran": "IRN", "Sweden": "SWE",
        "Azerbaijan": "AZE", "Egypt": "EGY", "Morocco": "MAR", "Guam": "GUM", "Guyana": "GUY", "Spain": "ESP", "Belarus": "BLR",
        "Réunion": "FRA", "Senegal": "SEN", "Zambia": "ZAM", "Mozambique": "MOZ", "Netherlands": "NED", "Norway": "NOR",
        "Poland": "POL", "Switzerland": "SUI", "KOS": "KOS", "unknown": ""}


# O que mudou depois da última edição da página, com a fonte conferida.
FECHADOS = {("brave", "M61", "Borislav Nikolic"): ("2026-08-01", "ufc")}  # estreou no UFC em 01/08/2026 (ESPN)

# Campeões que as listas de elenco não traziam (fichas do Sherdog e da Wikipedia em 21/12/2026).
NOVOS = [
    ("M120", {"nome": "Will", "sobrenome": "Fleury", "apelido": "", "pais": "IRL", "cartel": "17-4-0", "org": "oktagon", "sem_resultado": 1, "nascimento": 1989, "mes": 3, "altura": 191, "nocautes": 5, "finalizacoes": 4}),
    ("M61", {"nome": "Danny", "sobrenome": "Sabatello", "apelido": "", "pais": "USA", "cartel": "19-4-1", "org": "rizin", "nascimento": 1993, "mes": 3, "altura": 178, "estilo": "wrestling", "perfil": "quedas+ cardio+", "nocautes": 5, "finalizacoes": 5}),
    ("M61", {"nome": "Vitalii", "sobrenome": "Yakymenko", "apelido": "", "pais": "UKR", "cartel": "12-2-0", "org": "ksw", "nascimento": 1996, "mes": 8, "altura": 165, "nocautes": 4, "finalizacoes": 5}),
    ("F61", {"nome": "Sara", "sobrenome": "Luzar-Smajić", "apelido": "Guerreira", "pais": "CRO", "cartel": "7-3-0", "org": "ksw", "nascimento": 1995, "mes": 5, "altura": 170, "nocautes": 1, "finalizacoes": 0}),
    ("M84", {"nome": "Mohammad", "sobrenome": "Fakhreddine", "apelido": "The Latest", "pais": "LBN", "cartel": "18-6-0", "org": "brave", "sem_resultado": 2, "nascimento": 1984, "mes": 7, "altura": 183, "perfil": "potencia++", "nocautes": 16, "finalizacoes": 0}),
    ("M66", {"nome": "Igeu", "sobrenome": "Kabesa", "apelido": "Smiley", "pais": "RSA", "cartel": "19-3-0", "org": "efc", "nascimento": 1992, "mes": 12, "altura": 173, "nocautes": 6, "finalizacoes": 7}),
    ("M120", {"nome": "Bevon", "sobrenome": "Lewis", "apelido": "", "pais": "USA", "cartel": "9-6-0", "org": "cffc", "nascimento": 1991, "mes": 5, "altura": 191, "nocautes": 4, "finalizacoes": 0}),
]
# Grafias diferentes entre a linhagem e o elenco.
IGUAIS = {"anatoliy kondratyev": "anatoly kondratiev", "vladislav rudnev": "vladyslav rudniev", "muhudin abubakar": "muhidin abubakar",
          "joao paulo silva": "joao paulo silva santos", "xhelal jerry lleshi": "xhelal lleshi"}
# O mesmo atleta com outro sobrenome no elenco do jogo.
NOMES = {"Davi Costa": "Davi Bittencourt"}
# Páginas paradas no tempo: a ficha do elenco, apurada na imprensa, vale quando a linhagem não acha ninguém.
PARADAS = {"jungle", "uaew", "cffc"}


def limpa(s):
    s = re.sub(r"<ref[^>/]*/>|<ref.*?</ref>|<!--.*?-->", "", s, flags=re.S)
    s = re.sub(r"\{\{(?:cite|citation|refn|efn)[^{}]*\}\}", "", s, flags=re.I)
    s = re.sub(r"\{\{(?:flagicon|flag icon|flagdeco|flag|flagu)\|[^{}]*\}\}", "", s, flags=re.I)
    for _ in range(4):
        s = re.sub(r"\{\{(?:small|nowrap|nobr|center|big|resize\|[^|{}]*|sortname\|)\|?([^{}]*)\}\}", r"\1", s, flags=re.I)
    s = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", s)
    s = re.sub(r"\[https?://\S+ ?([^\]]*)\]", r"\1", s)
    s = re.sub(r"<br\s*/?>", "\n", s, flags=re.I)
    s = re.sub(r"<[^>]+>|\{\{[^{}]*\}\}|'''?|\{\{|\}\}", "", s)
    s = html.unescape(s).replace("\xa0", " ")
    return re.sub(r"[ \t]+", " ", s).strip()


def data(s):
    m = re.search(r"\b([A-Z][a-z]{2})[a-z]*\.? (\d{1,2}),? (\d{4})", s)
    if m and m[1].lower() in MES:
        return "%s-%02d-%02d" % (m[3], MES[m[1].lower()], int(m[2]))
    m = re.search(r"\b(\d{1,2}) ([A-Z][a-z]{2})[a-z]*\.?,? (\d{4})", s)
    if m and m[2].lower() in MES:
        return "%s-%02d-%02d" % (m[3], MES[m[2].lower()], int(m[1]))
    m = re.search(r"\{\{(?:dts|start date)\|(\d{4})\|(\d+)\|(\d+)", s)
    return "%s-%02d-%02d" % (m[1], int(m[2]), int(m[3])) if m else ""


def simples(s):
    s = "".join(c for c in unicodedata.normalize("NFD", s.replace("ł", "l").replace("Ł", "L")) if not unicodedata.combining(c))
    return s.lower()


def motivo(t):
    t = t.lower()
    if re.search(r"ufc|ultimate fighting", t):
        return "ufc"
    if re.search(r"miss\w* weight|make weight|failing to make|fail\w* to make|overweight", t):
        return "peso"
    if re.search(r"retire", t):
        return "aposentou"
    if re.search(r"injur|surgery|health|medical|pregnan|matern", t):
        return "lesao"
    if re.search(r"mov\w+ (up|down|to)|weight class|division|double champ|catchweight", t):
        return "categoria"
    if re.search(r"sign|bellator|pfl|\bone\b|professional fighters|left|contract|free agen|released|depart|akhmat|oktagon|rizin|ksw|rival", t):
        return "saiu"
    if re.search(r"inactiv|not defend|unable|refus|declin|activity", t):
        return "inativo"
    return "tirado" if "strip" in t else "vago"


def categoria(titulo, casa=""):
    t = titulo.lower()
    if casa == "one" and "women" in t:
        # O palha feminino do ONE é o dos 57 kg; o átomo, o dos 52.
        return "F52" if "atomweight" in t else ("F57" if "strawweight" in t else "")
    if FORA.search(titulo):
        return ""
    for nome, kg in PESOS:
        if nome in t:
            code = ("F" if re.search(r"wom[ae]n", t) else "M") + str(kg)
            return code if code in JOGO else ""
    return ""


def celulas(linha):
    """As células de uma linha da tabela, com os atributos tirados."""
    # Os links [[a|b]] e as predefinições {{a|b}} têm barra: ficam guardados enquanto se separa.
    guardados = []

    def guarda(m):
        guardados.append(m.group(0))
        return "\x01%d\x02" % (len(guardados) - 1)

    antes = None
    while antes != linha:
        antes = linha
        linha = re.sub(r"\[\[[^\[\]]*\]\]|\{\{[^{}]*\}\}|<ref[^>/]*/>|<ref[^>]*>.*?</ref>", guarda, linha, flags=re.S)

    def abre(s):
        while "\x01" in s:
            s = re.sub("\x01(\\d+)\x02", lambda m: guardados[int(m.group(1))], s)
        return s

    out = []
    for bruto in re.split(r"(?:^|\n)[|!]|\|\||!!", linha)[1:]:
        attr = ""
        if "|" in bruto and "=" in bruto.split("|", 1)[0]:
            attr, bruto = bruto.split("|", 1)
        out.append((attr, abre(bruto)))
    return out


def tabela(txt):
    m = re.search(r"\{\|.*?\n\|\}", txt, re.S)
    if m is None:
        return []
    out = []
    # No ONE a mesma tabela traz kickboxing, muay thai e grappling, cada um com a sua faixa.
    mma = True
    for linha in re.split(r"\n\|-[^\n]*", m.group(0)[:-2])[1 if "\n!1" not in m.group(0).split("\n|-")[0] else 0:]:
        cs = celulas(linha)
        if not cs:
            continue
        if any("colspan" in a for a, _ in cs) or len(cs) == 1:
            frase = limpa(" ".join(c for _, c in cs))
            if re.fullmatch(r"(mixed martial arts|kickboxing|muay thai|submission grappling|grappling).{0,12}", frase, re.I):
                mma = frase.lower().startswith("mixed")
                continue
            if not mma or not out or frase == "":
                continue
            # A frase pode falar do campeão linear logo depois da linha de um interino.
            alvo = out[-1]
            for r in reversed(out[-4:]):
                if any(len(p) > 3 and p in simples(frase).split() for p in simples(r["n"]).split()):
                    alvo = r
                    break
            if not alvo.get("f"):
                alvo["m"] = motivo(frase)
                alvo["f"] = data(frase) or "?"
            continue
        if not mma:
            continue
        if len(cs) < 4 or "name" == limpa(cs[1][1]).lower() or "no" in limpa(cs[0][1]).lower():
            continue
        num = limpa(cs[0][1])
        quem = limpa(cs[1][1])
        pais = re.search(r"\{\{(?:flagicon|flag icon|flagdeco|flag)\|([^}|]+)", cs[1][1])
        venc = re.search(r"def\.?\s+([^\n(]+)", re.sub(r" (?:for|to win|in) (?:the )?(?:interim|vacant|inaugural|title).*", "", quem))
        nome = re.sub(r"\(.*?\)", "", quem.split("\n")[0].split(" def.")[0]).strip()
        dt = data(cs[3][1]) or data(limpa(cs[3][1])) or data(limpa(cs[2][1]))
        if not nome or not dt or nome.lower().startswith(("vacant", "vacated")):
            continue
        cod = pais.group(1).strip() if pais else ""
        defs = []
        for d in re.finditer(r"\d+\.\s*(?:def\.?|defeated|drew with|draw with|NC with|no contest (?:with|vs\.?))\s+(.+?)\s+(?:at|on|in)\s+.*?((?:[A-Z][a-z]{2,8}\.? \d{1,2},? \d{4})|(?:\d{1,2} [A-Z][a-z]{2,8}\.?,? \d{4}))",
                             limpa(cs[-1][1]).replace("\n", " ")):
            if d.group(1).startswith("at "):
                continue
            defs.append([re.sub(r"^(?:interim )?champion ", "", d.group(1).strip()), data(d.group(2))])
        out.append({"n": nome, "p": PAIS.get(cod, cod), "d": dt, "e": limpa(cs[2][1]).split("\n")[0].strip(),
                    "v": venc.group(1).strip().rstrip(".") if venc else "", "i": 1 if not re.match(r"\d", num) else 0, "def": defs})
        dur = limpa(cs[4][1]) if len(cs) > 4 else ""
        anos = re.search(r"\{\{age in (?:days|years and days)\|(\d{4})\|(\d+)\|(\d+)\|(?:show unit=[a-z]*\|)?(\d{4})\|(\d+)\|(\d+)", cs[4][1]) if len(cs) > 4 else None
        if anos:
            out[-1]["_fim"] = "%s-%02d-%02d" % (anos[4], int(anos[5]), int(anos[6]))
        elif re.search(r"(\d[\d,]*) days", dur) and "incumbent" not in dur and "present" not in dur:
            n = int(re.search(r"(\d[\d,]*) days", dur).group(1).replace(",", ""))
            out[-1]["_fim"] = str(datetime.date.fromisoformat(dt) + datetime.timedelta(days=n))
        out[-1]["_atual"] = bool(re.search(r"incumbent|present|current", cs[4][1], re.I)) if len(cs) > 4 else False
    return fecha(out)


def fecha(rows):
    """Fim de cada reinado: a frase de vacância, a data da linha seguinte ou a duração escrita."""
    lin = [r for r in rows if not r["i"]]
    for a, b in zip(lin, lin[1:]):
        if a.get("f") == "?":
            a["f"] = a.get("_fim") or b["d"]
        elif not a.get("f"):
            a["f"] = b["d"]
            a["m"] = "perdeu"
    for r in rows:
        # Interino que unificou, perdeu a unificação ou perdeu para o novo linear, com a página ainda
        # chamando os dois de atuais.
        if r["i"] and not r.get("f"):
            nome = simples(r["n"].split()[-1])
            fins = [(x["d"], "unificou") for x in lin if x["d"] > r["d"] and x["n"] == r["n"]]
            fins += [(x["d"], "perdeu") for x in lin if x["d"] > r["d"] and nome in simples(x["v"])]
            fins += [(d, "perdeu") for x in lin for v, d in x.get("def", []) if d > r["d"] and nome in simples(v)]
            if fins:
                r["f"], r["m"] = min(fins)
        if r["i"] and not r.get("f") and not r.get("_atual"):
            prox = [x for x in rows if x["d"] > r["d"]]
            if prox:
                r["f"] = prox[0]["d"]
                r["m"] = "unificou" if prox[0]["n"] == r["n"] else "perdeu"
        if r.get("f") == "?":
            r["f"] = r.get("_fim") or r["d"]
        if r.get("f") and r["f"] < r["d"]:
            r["f"] = r.get("_fim") if r.get("_fim", "") > r["d"] else r["d"]
        r.pop("_fim", None)
        r.pop("_atual", None)
        if not r["i"]:
            r.pop("i")
        for k in ["def", "v", "p"]:
            if not r[k]:
                r.pop(k)
    return rows


def montar(pasta):
    casas = {}
    for casa, (pag, inicio, fim) in PAGINAS.items():
        txt = (Path(pasta) / (pag + ".wiki")).read_text(encoding="utf-8")
        i = re.search(r"^=+ *%s" % re.escape(inicio), txt, re.M)
        txt = txt[i.start():]
        j = re.search(r"^=+ *%s" % re.escape(fim), txt[10:], re.M) if fim else None
        if j:
            txt = txt[:j.start() + 10]
        por = {}
        partes = re.split(r"^(=+[^=\n]+=+) *$", txt, flags=re.M)
        for tit, corpo in zip(partes[1::2], partes[2::2]):
            div = categoria(tit, casa)
            if div == "" or div in por:
                continue
            rows = tabela(corpo)
            for r in rows:
                r["n"] = NOMES.get(r["n"], r["n"])
                fim_real = FECHADOS.get((casa, div, r["n"]))
                if fim_real and not r.get("f"):
                    r["f"], r["m"] = fim_real
            if rows:
                por[div] = rows
        casas[casa] = por
    return casas


def nome_chave(s):
    k = re.sub(r"\s+", " ", re.sub(r"[^a-z ]", "", simples(s).replace("-", " "))).strip()
    return IGUAIS.get(k, k)


def aplicar(linhagem, elenco):
    """Marca no elenco quem é campeão hoje e o interino, e acrescenta os campeões que faltavam."""
    casas = json.loads(Path(linhagem).read_text(encoding="utf-8"))["casas"]
    doc = json.loads(Path(elenco).read_text(encoding="utf-8"))
    cats = doc["categorias"]
    tem = {nome_chave(a["nome"] + " " + a["sobrenome"]) for l in cats.values() for a in l}
    for div, novo in NOVOS:
        if nome_chave(novo["nome"] + " " + novo["sobrenome"]) not in tem:
            cats[div].append(dict(novo))
            print("novo", novo["org"], div, novo["nome"], novo["sobrenome"])
    # O campeão pode estar listado na categoria antiga.
    for casa, por in casas.items():
        for div, rows in por.items():
            for r in rows:
                if r.get("f") or r.get("i") or div not in cats:
                    continue
                k = nome_chave(r["n"])
                if any(nome_chave(a["nome"] + " " + a["sobrenome"]) == k and a["org"] == casa for a in cats.get(div, [])):
                    continue
                for outra, lista in cats.items():
                    for a in list(lista):
                        if nome_chave(a["nome"] + " " + a["sobrenome"]) == k and a["org"] == casa:
                            dono = any(nome_chave(x["n"]) == k and not x.get("f") and not x.get("i") for x in por.get(outra, []))
                            if not dono:
                                lista.remove(a)
                                cats[div].append(a)
                                print("categoria", casa, outra, "->", div, r["n"])
    for casa, por in casas.items():
        for div, lista in cats.items():
            da_casa = [a for a in lista if a["org"] == casa]
            rows = [r for r in por.get(div, []) if not r.get("f")]
            quem = {nome_chave(r["n"]): r for r in rows}
            achou = [a for a in da_casa if nome_chave(a["nome"] + " " + a["sobrenome"]) in quem]
            if not achou and casa in PARADAS:
                continue
            for a in da_casa:
                r = quem.get(nome_chave(a["nome"] + " " + a["sobrenome"]))
                antes = (bool(a.get("campeao")), bool(a.get("interino")))
                camp, inter = r is not None and not r.get("i"), r is not None and bool(r.get("i"))
                if camp:
                    a["campeao"] = True
                elif "campeao" in a:
                    a["campeao"] = False
                if inter:
                    a["interino"] = True
                else:
                    a.pop("interino", None)
                if antes != (camp, inter):
                    print(casa, div, a["nome"], a["sobrenome"], "campeão" if camp else ("interino" if inter else "sem cinturão"))
    ligas = {}
    for lista in cats.values():
        for a in lista:
            ligas[a["org"]] = ligas.get(a["org"], 0) + 1
    doc["ligas"] = {k: ligas[k] for k in list(doc["ligas"]) if k in ligas}
    Path(elenco).write_text(json.dumps(doc, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


def baixar(pasta):
    Path(pasta).mkdir(parents=True, exist_ok=True)
    for pag, _, _ in PAGINAS.values():
        url = "https://en.wikipedia.org/w/index.php?title=%s&action=raw" % urllib.parse.quote(pag)
        req = urllib.request.Request(url, headers={"User-Agent": "CagePulseData/1.0 (generic research script)"})
        with urllib.request.urlopen(req, timeout=60) as r:
            (Path(pasta) / (pag + ".wiki")).write_bytes(r.read())
        time.sleep(1.5)


def main():
    acao, pasta = sys.argv[1], sys.argv[2]
    if acao == "baixar":
        baixar(pasta)
        return
    if acao == "aplicar":
        aplicar(pasta, sys.argv[3])
        return
    casas = montar(pasta)
    if acao == "conferir":
        for c, por in casas.items():
            print("##", c, sum(len(v) for v in por.values()), "reinados")
            for d, rows in por.items():
                atual = [r for r in rows if not r.get("f")]
                print("  ", d, len(rows), "| hoje:", "; ".join("%s%s (%s, %d def)" % (r["n"], " interino" if r.get("i") else "", r["d"], len(r.get("def", []))) for r in atual) or "vago")
        return
    doc = {"_doc": "Linhagem real dos cinturões de MMA fora do UFC, das páginas de cada organização na Wikipedia em inglês (CC BY-SA), lidas em %s. "
                   "Gerado por tools/cinturoes_ligas.py: não edite à mão. n campeão, p país, d conquista, e evento, v vencido, i interino, "
                   "def defesas [adversário, data], f fim, m motivo do fim." % datetime.date.today().strftime("%d/%m/%Y"), "casas": casas}
    linhas = json.dumps(doc, ensure_ascii=False, separators=(",", ":"))
    linhas = re.sub(r'\},\{"n"', '},\n{"n"', linhas)
    Path(sys.argv[3]).write_text(linhas + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
