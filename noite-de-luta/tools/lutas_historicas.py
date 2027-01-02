"""Monta data/world/lutas_historicas.json, a ficha de cada noite do modo Lutas históricas.

Uma linha para cada luta de historia_real.json, na mesma ordem: dia, evento, arena, cidade, tempo, golpe
e o cartel com que cada um subiu na noite. Quase tudo sai das carreiras datadas que já estão no jogo
(arquivo_mma.json e carreiras.json). Só vêm de fora a arena de cada evento e o cartel de quem não tem
carreira nossa, lidos de páginas salvas da Wikipédia em inglês (só os fatos, nenhum texto):

  --eventos=ARQUIVO   texto de "List of UFC events" (action=raw)
  --fichas=PASTA      respostas da API com o texto dos atletas listados em SEM_CARREIRA

python3 tools/lutas_historicas.py --eventos=lista.wiki --fichas=paginas/
"""

import collections
import datetime
import difflib
import json
import re
import sys
import unicodedata
from pathlib import Path

WORLD = Path(__file__).resolve().parents[1] / "data/world"
METODO = {"K": "KO", "T": "TKO", "F": "FIN", "D": "DEC"}
MESES = {m: i + 1 for i, m in enumerate("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split())}
# Nome na história do jogo e nome na página.
SEM_CARREIRA = {"Jung Chan-sung": "Chan Sung Jung", "Katlyn Chookagian": "Katlyn Cerminara", "Mike Brown": "Mike Brown (fighter)",
                "David Terrell": "David Terrell (fighter)", "Kevin Jackson": "Kevin Jackson (wrestler)", "Pete Williams": "Pete Williams (fighter)",
                "Patrick Smith": "Patrick Smith (fighter)", "Patrick Côté": "Patrick Côté (fighter)",
                "Kenichi Yamamoto": "Kenichi Yamamoto (mixed martial artist)"}
SCOUT = {"Jung Chan-sung": "Chan Sung Jung", "Katlyn Chookagian": "Katlyn Cerminara", "Tank Abbott": "David Abbott"}
# Noites fora da lista de eventos do UFC.
FORA = {"2009-11-18": ["WEC 44: Brown vs. Aldo", "Pearl Concert Theater", "Las Vegas", "USA", "ginasio"],
        "2010-12-16": ["WEC 53: Henderson vs. Pettis", "Jobing.com Arena", "Glendale", "USA", "arena"]}
PAISES = {"U.S.": "USA", "Brazil": "BRA", "Canada": "CAN", "England": "ENG", "United Arab Emirates": "UAE", "Australia": "AUS", "China": "CHN",
          "Mexico": "MEX", "Japan": "JPN", "Singapore": "SGP", "Sweden": "SWE", "Germany": "GER", "France": "FRA", "Saudi Arabia": "KSA",
          "New Zealand": "NZL", "Russia": "RUS", "Ireland": "IRL", "Qatar": "QAT", "Azerbaijan": "AZE", "South Korea": "KOR", "Poland": "POL",
          "Netherlands": "NED", "Scotland": "SCO", "Northern Ireland": "NIR", "Philippines": "PHI", "Serbia": "SRB", "Denmark": "DEN",
          "Uruguay": "URU", "Czech Republic": "CZE", "Argentina": "ARG", "Chile": "CHI", "Croatia": "CRO", "Puerto Rico": "PUR"}
CIDADES = {"New York City": "Nova York", "London": "Londres", "Mexico City": "Cidade do México", "Stockholm": "Estocolmo", "Macau SAR": "Macau",
           "Kallang": "Singapura", "Marina Bay": "Singapura", "Moscow": "Moscou", "Beijing": "Pequim", "Shanghai": "Xangai", "Cologne": "Colônia",
           "Copenhagen": "Copenhague", "Prague": "Praga", "Belgrade": "Belgrado", "Berlin": "Berlim", "Hamburg": "Hamburgo",
           "Rotterdam": "Roterdã", "Riyadh": "Riad", "Seoul": "Seul", "Tokyo": "Tóquio", "Philadelphia": "Filadélfia", "Quebec City": "Quebec",
           "New Orleans": "Nova Orleans"}
# A lista traz o nome atual de algumas casas. Até o mês indicado, a placa na porta era outra.
ANTES = {"AO Arena": ("2020-09", "Manchester Arena"), "Ball Arena": ("2020-10", "Pepsi Center"), "Capital One Arena": ("2017-08", "Verizon Center"),
         "Climate Pledge Arena": ("2018-10", "KeyArena"), "Crypto.com Arena": ("2021-12", "Staples Center"), "Marvel Stadium": ("2018-09", "Etihad Stadium"),
         "Uber Arena": ("2015-07", "O2 World"), "Scotiabank Arena": ("2018-07", "Air Canada Centre"), "Honda Center": ("2006-10", "Arrowhead Pond"),
         "SAP Center": ("2013-07", "HP Pavilion"), "du Forum": ("2020-12", "Flash Forum"), "White House": ("2099-01", "Casa Branca")}
# Casas pequenas sem público na lista.
PEQUENAS = ("Cox Pavilion", "Casino Magic Bay St. Louis", "Ginásio da Portuguesa")
# Escola e nota de quem não tem ficha no jogo: estimativa editorial, como nas lendas.
GENTE = {"Colby Covington": ("wrestling", "", 90), "Gilbert Burns": ("bjj", "muay_thai", 88), "Cláudia Gadelha": ("bjj", "", 86),
         "Antônio Silva": ("bjj", "karate", 82), "Ali Bagautinov": ("sambo", "", 80), "Chris Cariaso": ("muay_thai", "", 77), "Joe Soto": ("bjj", "boxe", 76),
         "Mike Brown": ("wrestling", "nogi", 86), "Mark Hominick": ("kickboxing", "boxe", 80), "Jung Chan-sung": ("kickboxing", "bjj", 85),
         "Caol Uno": ("shootfighting", "wrestling", 80), "Dennis Hallman": ("nogi", "wrestling", 78), "Hermes França": ("bjj", "", 80),
         "Gilbert Melendez": ("wrestling", "boxe", 87), "Al Iaquinta": ("wrestling", "boxe", 82), "Mikey Burnett": ("boxe", "wrestling", 74),
         "Jorge Patino": ("bjj", "", 76), "André Pederneiras": ("bjj", "", 74), "John Alessio": ("mma", "", 74),
         "Kenichi Yamamoto": ("shootfighting", "", 72), "Hayato Sakurai": ("shootfighting", "muay_thai", 83), "Gil Castillo": ("wrestling", "bjj", 76),
         "Frank Trigg": ("wrestling", "", 82), "Darren Till": ("muay_thai", "", 86), "Matt Lindland": ("greco", "", 83),
         "David Terrell": ("bjj", "", 78), "David Loiseau": ("kickboxing", "", 79), "Patrick Côté": ("muay_thai", "", 80),
         "Kevin Jackson": ("wrestling", "", 78), "Igor Zinoviev": ("sambo", "judo", 76), "Jeremy Horn": ("nogi", "", 81),
         "John Lober": ("mma", "", 73), "Yuki Kondo": ("shootfighting", "", 82), "Elvis Sinosic": ("bjj", "", 74),
         "Vladimir Matyushenko": ("wrestling", "", 81), "Renato Sobral": ("bjj", "wrestling", 83), "Tank Abbott": ("boxe", "wrestling", 76),
         "Pete Williams": ("shootfighting", "", 76), "Pedro Rizzo": ("muay_thai", "luta_livre", 83), "Gan McGee": ("wrestling", "", 76),
         "Justin Eilers": ("wrestling", "", 75), "Paul Buentello": ("boxe", "", 79), "Jeff Monson": ("nogi", "wrestling", 80),
         "Jessica Penne": ("bjj", "", 80), "Valérie Létourneau": ("boxe", "kickboxing", 79), "Yan Xiaonan": ("sanda", "", 87),
         "Katlyn Chookagian": ("kickboxing", "", 84), "Wang Cong": ("sanda", "", 84), "Gerard Gordeau": ("savate", "kyokushin", 74),
         "Patrick Smith": ("kickboxing", "taekwondo", 74), "Steve Jennum": ("mma", "", 68), "Harold Howard": ("karate", "", 70),
         "Dave Beneteau": ("wrestling", "judo", 72), "Paul Varelans": ("wrestling", "", 73), "Gary Goodridge": ("mma", "", 77),
         "Scott Ferrozzo": ("mma", "", 73), "Stephan Bonnar": ("bjj", "boxe", 80)}

# As noites que abrem a lista, com a frase de cada uma. {a} é quem venceu (ou o primeiro nome, no empate).
GRANDES = {
    ("1993-11-12", ""): "{a}, de quimono, venceu três rivais maiores na mesma noite.",
    ("1994-12-16", ""): "{a} passou quinze minutos por baixo de um campeão de wrestling bem mais pesado e finalizou.",
    ("1995-04-07", "e"): "Sem juízes e sem limite de peso: 36 minutos, e ninguém venceu.",
    ("1996-07-12", ""): "Estreante, {a} venceu três lutas na mesma noite batendo por cima, no chão.",
    ("1997-02-07", ""): "Aos 19 anos, {a} precisou de 43 segundos na final.",
    ("1997-07-27", "M120"): "{a} aguentou 21 minutos contra o campeão de wrestling e levou o cinturão.",
    ("1999-09-24", "M93"): "Menor e mais leve, {a} esperou {b} cansar e virou no fim do quarto round.",
    ("2001-11-02", "M77"): "Preso num triângulo, {a} ergueu {b} e o jogou no chão. Nocaute.",
    ("2002-11-22", "M93"): "A rixa encheu a arena. O córner de {b} parou a luta depois do terceiro round.",
    ("2004-01-31", "M93"): "A luva cortou a pálpebra de {b}, e o cinturão mudou de dono em 49 segundos.",
    ("2005-04-09", "M93"): "Final de um reality: quinze minutos de troca franca e contrato para os dois.",
    ("2005-04-16", "M93"): "{a} devolveu a derrota de 2003 em pouco mais de dois minutos.",
    ("2006-10-14", "M84"): "{a} prendeu a nuca do campeão no clinch e resolveu com joelhadas em três minutos.",
    ("2006-11-18", "M77"): "{a} devolveu a derrota de 2004 com um chute alto.",
    ("2006-12-30", "M93"): "{b} durou mais do que na primeira luta. Caiu no terceiro round.",
    ("2007-03-03", "M120"): "Aos 43 anos, {a} saiu da aposentadoria, subiu de peso e venceu os cinco rounds.",
    ("2007-04-07", "M77"): "Para muitos, a maior zebra de uma disputa de cinturão.",
    ("2007-05-26", "M93"): "{a} já tinha vencido {b} no Japão e repetiu em menos de dois minutos.",
    ("2008-04-19", "M77"): "Em casa, {a} devolveu a zebra do ano anterior.",
    ("2008-11-15", "M120"): "Na quarta luta da vida, {a} tirou o cinturão de um campeão de 45 anos.",
    ("2009-05-23", "M93"): "Dois invictos. Só {a} saiu assim.",
    ("2009-07-11", "M120"): "{b} tinha finalizado {a} na primeira luta. A revanche valia o cinturão.",
    ("2010-08-07", "M84"): "{b} venceu os quatro primeiros rounds. A menos de dois minutos do fim, {a} fechou o triângulo.",
    ("2011-01-01", "M70"): "{a} sobreviveu a um primeiro round terrível e arrancou o empate.",
    ("2011-02-05", "M84"): "Um chute frontal no queixo decidiu.",
    ("2011-03-19", "M93"): "Aos 23 anos, {a} virou o campeão mais jovem da organização.",
    ("2011-10-08", "M70"): "De novo {a} começou no chão. Desta vez, virou por nocaute.",
    ("2011-11-12", "M120"): "Na estreia da organização na TV aberta americana, 64 segundos bastaram.",
    ("2011-11-19", "M93"): "Cinco rounds em que os dois estiveram perto de cair.",
    ("2012-07-07", "M84"): "Dois anos de provocação depois, {a} resolveu no segundo round.",
    ("2013-02-23", "F61"): "{b} chegou às costas. {a} escapou e finalizou a onze segundos do fim do round.",
    ("2013-07-06", "M84"): "{b} baixou a guarda para provocar e pagou na hora.",
    ("2013-09-21", "M93"): "Até ali, ninguém tinha apertado {a} assim.",
    ("2013-11-16", "M77"): "Decisão dividida e discutida até hoje.",
    ("2014-03-15", "M77"): "Cinturão vago e cinco rounds de troca no centro.",
    ("2014-05-24", "M61"): "{b} não perdia desde 2005. {a} dominou até o quinto round.",
    ("2015-01-03", "M93"): "A rixa de meses terminou em cinco rounds, com a primeira derrota de {b}.",
    ("2015-07-11", "M66"): "{b} aceitou com duas semanas de aviso e dominou no chão, até cair a três segundos do fim do round.",
    ("2015-07-11", "M77"): "{b} ia à frente no placar. No quinto round, o nariz quebrado cedeu.",
    ("2015-11-14", "F61"): "{b} nunca tinha perdido. Um chute alto mudou a categoria.",
    ("2015-12-12", "M66"): "Um soco, treze segundos. {b} não perdia havia dez anos.",
    ("2016-03-05", "F61"): "{b} vencia por um ponto nos três cartões. {a} precisava finalizar.",
    ("2016-03-05", "M77"): "{a} aceitou com onze dias de aviso, virou em pé e finalizou.",
    ("2016-06-04", "M84"): "Duas semanas de aviso e dez anos de espera: {a} enfim levou o cinturão.",
    ("2016-08-20", "M77"): "{a} pediu a revanche no mesmo peso e venceu por pouco.",
    ("2016-11-12", "M70"): "{a} virou o primeiro da organização com dois cinturões ao mesmo tempo.",
    ("2017-10-07", "M57"): "Na 11ª defesa, {a} arremessou {b} e já caiu com a chave de braço encaixada.",
    ("2017-11-04", "F52"): "{b} tinha cinco defesas e nenhuma derrota. Durou três minutos.",
    ("2018-07-07", "M120"): "O campeão de baixo subiu, nocauteou e ficou com os dois cinturões.",
    ("2018-10-06", "M70"): "A luta mais vendida da organização terminou no chão, no quarto round.",
    ("2019-08-17", "M120"): "{b} levava a melhor até {a} achar o corpo, no quarto round.",
    ("2019-10-05", "M84"): "Diante de 57 mil pessoas, {a} unificou o cinturão.",
    ("2019-12-14", "M77"): "Tudo igual depois de quatro rounds. {a} resolveu a cinquenta segundos do fim.",
    ("2020-03-07", "F52"): "Para muitos, a maior luta feminina já feita.",
    ("2020-10-24", "M70"): "{a} finalizou e se aposentou ali mesmo, com 29 vitórias e nenhuma derrota.",
    ("2020-12-12", "M57"): "O ponto que {a} perdeu por golpe baixo fez a conta dar empate.",
    ("2021-03-27", "M120"): "Três anos depois de perder para {b}, {a} voltou para nocautear.",
    ("2021-05-15", "M70"): "{a} sobreviveu ao primeiro round e resolveu com 19 segundos do segundo.",
    ("2021-12-11", "F61"): "{b} não perdia havia sete anos. {a} trocou de igual para igual e finalizou.",
    ("2022-06-11", "M93"): "{b}, aos 42 anos, ia à frente no placar. Faltavam 28 segundos.",
    ("2022-08-20", "M77"): "{b} vencia por 39 a 37 nos três cartões. Faltava menos de um minuto.",
    ("2022-11-12", "M84"): "{b} vencia por 39 a 37. {a} resolveu no quinto round.",
    ("2023-02-11", "M70"): "O campeão de baixo subiu e fez {a} suar cinco rounds.",
    ("2023-03-04", "F57"): "{b} vinha de sete defesas. Errou um giro, e {a} chegou às costas.",
    ("2023-04-08", "M84"): "Depois de três derrotas para {b}, contando o kickboxing, {a} devolveu o nocaute.",
    ("2024-02-17", "M66"): "Invicto, {a} se dizia campeão antes da luta. No segundo round, era.",
    ("2024-04-13", "M70"): "{a} apontou para o chão, chamou {b} para a troca e nocauteou com um segundo no relógio.",
    ("2024-06-01", "M70"): "{b} levou a luta ao quinto round. {a} achou o estrangulamento.",
    ("2024-10-26", "M66"): "{b} nunca tinha sido nocauteado.",
    ("2026-06-14", "M70"): "{b} estava invicto. Depois do quarto round, não voltou do banco.",
    ("2026-11-14", "F61"): "{b} saiu da aposentadoria para buscar o cinturão. {a} finalizou no quarto round."}
# Quem venceu estava atrás no placar quando a luta acabou. Cartões publicados pela imprensa na época:
# ESPN (UFC 278), Sportskeeda (UFC 281), Yahoo (UFC 275), BJPenn.com (UFC 189), Sherdog (UFC 196). No
# UFC 241 e no UFC 285 vale a conta da imprensa; no UFC 4 e no UFC 117, o andamento da luta.
PERDIA = {("1994-12-16", ""), ("2010-08-07", "M84"), ("2015-07-11", "M77"), ("2016-03-05", "F61"), ("2019-08-17", "M120"), ("2022-06-11", "M93"),
          ("2022-08-20", "M77"), ("2022-11-12", "M84"), ("2023-03-04", "F57")}
# Rixas que esquentaram a noite.
RIXAS = {("1995-04-07", "e"), ("2002-11-22", "M93"), ("2006-12-30", "M93"), ("2010-08-07", "M84"), ("2012-07-07", "M84"), ("2015-01-03", "M93"),
         ("2013-12-28", "F61"), ("2015-12-12", "M66"), ("2016-03-05", "M77"), ("2016-08-20", "M77"), ("2018-10-06", "M70"), ("2019-12-14", "M77"),
         ("2021-11-06", "M77"), ("2023-04-08", "M84"), ("2017-11-04", "M61")}


def fold(s):
    s = unicodedata.normalize("NFKD", s.casefold().replace("ł", "l").replace("ø", "o").replace("đ", "d").replace("ı", "i"))
    return re.sub(r" +", " ", re.sub(r"[^a-z0-9 ]", "", re.sub(r"[-_|./']", " ", s))).strip()


def read(name):
    return json.loads((WORLD / name).read_text("utf8"))


# --- Páginas salvas ----------------------------------------------------------------------------

def clean(s):
    s = re.sub(r"<ref[^>/]*/>|<ref.*?</ref>", "", s, flags=re.S)
    s = re.sub(r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]", r"\1", re.sub(r"<[^>]+>", " ", s))
    s = re.sub(r"\{\{(?:sort|nowrap)\|(?:[^{}|]*\|)?([^{}|]*)\}\}", r"\1", s)
    return re.sub(r"\s+", " ", re.sub(r"'{2,}", "", s).replace("&nbsp;", " ")).strip(" |")


def when(text):
    m = re.search(r"\{\{dts\|(?:format=\w+\|)?(\d{4})\|(\w+)\|(\d+)", text)
    if m:
        y, mo, d = m.groups()
        return "%s-%02d-%02d" % (y, int(mo) if mo.isdigit() else MESES[mo[:3].title()], int(d))
    m = re.search(r"\b(January|February|March|April|May|June|July|August|September|October|November|December)\s+(\d+),\s*(\d{4})", text)
    return "%s-%02d-%02d" % (m.group(3), MESES[m.group(1)[:3]], int(m.group(2))) if m else ""


def cells(raw):
    """As células de uma linha de tabela, cada uma com o número de linhas que ocupa."""
    out = []
    for line in re.split(r"\n(?=\|)", raw):
        if not line.startswith("|") or line.startswith("|}"):
            continue
        depth, cur, i, body, parts = 0, "", 0, line[1:], []
        while i < len(body):
            two = body[i:i + 2]
            if two in ("[[", "{{", "]]", "}}"):
                depth += 1 if two in ("[[", "{{") else -1
            elif two == "||" and depth == 0:
                parts.append(cur)
                cur, i = "", i + 2
                continue
            elif two[:1] and two not in ("[[", "{{", "]]", "}}"):
                cur += body[i]
                i += 1
                continue
            cur += two
            i += 2
        for part in parts + [cur]:
            attr = ""
            m = re.match(r"^([^\[\]{}|]*(?:rowspan|colspan|style|align|class|bgcolor)[^\[\]{}|]*)\|(?!\|)(.*)$", part, re.S) \
                or re.match(r"^\s*((?:rowspan|colspan)\s*=\s*\"?\d+\"?)\s*(\{\{.*)$", part, re.S)
            if m:
                attr, part = m.groups()
            span = re.search(r"rowspan\s*=\s*\"?(\d+)", attr)
            out.append((part.strip(), int(span.group(1)) if span else 1, attr))
    return out


def events(path):
    text = Path(path).read_text("utf8")
    start = text.index("==Past events")
    held, out = {}, collections.defaultdict(list)
    for raw in re.split(r"\n\|-[^\n]*", text[start:text.index("\n|}", start)])[1:]:
        row, queue, col = [], cells(raw.strip("\n")), 0
        cancelled = any("bgcolor" in attr for _, _, attr in queue)
        while queue or any(c >= col and held[c][1] > 0 for c in held):
            if col in held and held[col][1] > 0:
                row.append(held[col][0])
                held[col] = (held[col][0], held[col][1] - 1)
            elif queue:
                value, span, _ = queue.pop(0)
                row.append(value)
                if span > 1:
                    held[col] = (value, span - 1)
            else:
                break
            col += 1
        day = next((when(c) for c in row if when(c)), "")
        if day == "" or len(row) < 5 or cancelled:
            continue
        place = [p.strip() for p in clean(row[4]).split(",")]
        place[0] = "Uncasville" if place[0] == "Montville" else place[0]
        crowd = re.search(r"\d[\d,]{2,}", clean(row[5])) if len(row) > 5 else None
        size = int(crowd.group().replace(",", "")) if crowd else -1
        venue = clean(row[3]).replace(" at Trump Taj Mahal", "")
        closed = size < 0 and ("apex" in venue.lower() or "2020-04" < day < "2021-06")
        until, old = ANTES.get(venue, ("", ""))
        if day < until:
            venue = old
        out[day].append([clean(row[1]), venue, CIDADES.get(place[0], place[0]), PAISES[place[-1]],
                         "ginasio" if closed or 0 <= size < 5500 or venue in PEQUENAS else "estadio" if size >= 30000 else "arena"])
    return out


def pages(folder):
    out = {}
    for path in sorted(Path(folder).glob("*.json")):
        try:
            query = json.loads(path.read_text("utf8"))["query"]
        except (ValueError, KeyError):
            continue
        other = {n["to"]: n["from"] for n in query.get("normalized", []) + query.get("redirects", [])}
        for page in query["pages"]:
            if not page.get("missing"):
                out[page["title"]] = page["revisions"][0]["slots"]["main"]["content"]
                if page["title"] in other:
                    out[other[page["title"]]] = out[page["title"]]
    return out


def record_table(text):
    """As lutas da tabela de cartel, da primeira para a última: [dia, resultado, adversário, método, cartel depois, round, tempo]."""
    start = text.find("{{MMA record start")
    if start < 0:
        return []
    stops = [x for x in (text.find(s, start) for s in ("{{s-end}}", "{{end}}", "\n|}")) if x > 0]
    out = []
    for raw in re.split(r"\n\|-[^\n]*", text[start:min(stops)] if stops else text[start:]):
        row = [c[0] for c in cells("\n" + raw.strip("\n"))] or []
        words = [clean(c) for c in row]
        result = ""
        for word, c in zip(words, row):
            hit = re.search(r"\b(Win|Loss|Draw|NC|No contest)\b", c)
            if hit:
                result = {"Win": "V", "Loss": "D", "Draw": "E"}.get(hit.group(1), "SR")
                break
        total = next((m for m in (re.match(r"^(\d+)\s*[–-]\s*(\d+)(?:\s*[–-]\s*(\d+))?", w) for w in words) if m), None)
        if result == "" or total is None:
            continue
        method = next((w for w in words if re.match(r"(?i)(technical )?(ko|tko|submission|decision|dq|draw|nc|no contest|forfeit|disqual)", w)), "")
        low = method.lower()
        kind = "TKO" if low.startswith(("ko", "tko")) else "FIN" if "submission" in low else "DEC"
        at = next((i for i, w in enumerate(words) if re.match(r"^\d+\s*[–-]\s*\d+", w)), 0)
        clock = next((i for i, w in enumerate(words) if re.match(r"^\d{1,2}:\d\d$", w)), 0)
        lap = int(words[clock - 1]) if clock and words[clock - 1].isdigit() else 0
        out.append([when(raw), result, words[at + 1] if at + 1 < len(words) else "", kind, [int(x or 0) for x in total.groups()], lap,
                    words[clock] if clock else ""])
    out = out[::-1]
    # As exibições da casa do TUF vêm antes, com um cartel só delas: a carreira começa na última estreia.
    first = max((i for i, r in enumerate(out) if sum(r[4]) == 1), default=0)
    return out[first:]


# --- Carreiras do jogo ---------------------------------------------------------------------------

class Book:
    def __init__(self, site):
        self.history = read("historia_real.json")
        self.archive = read("arquivo_mma.json")
        self.careers = read("carreiras.json")
        self.site = site
        self.names = {k: (v["s"] + " " + v["n"]) if v.get("ff") else (v["n"] + " " + v["s"]).strip() for k, v in self.history["lendas"].items()}
        self.by_history = {a["history"]: a for a in self.archive["athletes"].values()}
        self.by_name = {fold(a["name"]): a for a in self.archive["athletes"].values()}
        self.uid = {}
        self._roster(read("mundo_real.json"))
        self.pair = {fold(k): k for k in self.careers["a"] if "|" in k}
        self.cache = {}

    def _roster(self, v):
        if isinstance(v, dict):
            first, last = v.get("n") or v.get("nome"), v.get("s") or v.get("sobrenome")
            if isinstance(first, str) and isinstance(last, str) and v.get("ufcstats"):
                self.uid.setdefault(fold(first + " " + last), v["ufcstats"])
            for x in v.values():
                self._roster(x)
        elif isinstance(v, list):
            for x in v:
                self._roster(x)

    def name(self, ref):
        return ref[2:].split("|")[0] if ref.startswith("N:") else self.names[ref]

    def _career(self, key):
        out = []
        for line in self.careers["a"].get(key, "").split(";"):
            c = line.split("~")
            if len(c) >= 8:
                out.append([f"{c[0][:4]}-{c[0][4:6]}-{c[0][6:8]}", "SR" if c[1] == "S" else c[1], c[2], METODO.get(c[3], "DEC"),
                            self.careers["de"][int(c[4])], int(c[5]), c[6]])
        return out

    def rows(self, ref):
        """A carreira em ordem: [dia, resultado, adversário, método, golpe, round, tempo]."""
        if ref in self.cache:
            return self.cache[ref]
        plain = fold(self.name(ref))
        item = self.by_history.get(ref) or self.by_name.get(plain)
        out = [r[:7] for r in item["fights"]] if item else []
        for key in (self.uid.get(plain), self.pair.get(plain)):
            out = out or (self._career(key) if key else [])
        if not out:
            title = SEM_CARREIRA.get(self.name(ref), self.name(ref))
            out = [[r[0], r[1], r[2], r[3], "", r[5], r[6], r[4]] for r in record_table(self.site.get(title, ""))]
        self.cache[ref] = out
        return out


def same(name, other):
    a, b = fold(name), fold(other)
    return bool(a and b) and (a.split()[-1] in b.split() or b.split()[-1] in a.split() or difflib.SequenceMatcher(None, a, b).ratio() > 0.7)


def find(book, fight, side, other, day=""):
    """Posição da luta na carreira de `side`, pela data mais próxima e pelo adversário."""
    want = {"e": "E", "nc": "SR"}.get(fight["k"], "V" if side == "a" else "D")
    alias = {SEM_CARREIRA.get(book.name(fight[other]), ""), book.name(fight[other])} - {""}
    best = None
    for i, r in enumerate(book.rows(fight[side])):
        if not any(same(re.sub(r" \(.*", "", n), r[2]) for n in alias):
            continue
        if r[0] == "":
            gap = 1
        elif day != "":
            gap = abs((datetime.date.fromisoformat(r[0]) - datetime.date.fromisoformat(day)).days) / 31
        else:
            gap = abs(int(r[0][:4]) * 12 + int(r[0][5:7]) - fight["d"][0] * 12 - fight["d"][1])
        rank = (gap + (0 if r[1] == want else 3), i)
        if gap <= 14 and (best is None or rank < best[0]):
            best = (rank, i)
    return -1 if best is None else best[1]


def tally(rows):
    """[vitórias por nocaute, finalização e decisão, derrotas na mesma ordem, empates, sem resultado, sequência]"""
    out = [0] * 9
    for r in rows:
        kind = {"KO": 0, "TKO": 0, "FIN": 1}.get(r[3], 2)
        if r[1] == "V":
            out[kind] += 1
        elif r[1] == "D":
            out[3 + kind] += 1
        else:
            out[6 if r[1] == "E" else 7] += 1
        # Vitórias seguidas acima de zero, derrotas abaixo. Luta sem resultado não interrompe.
        step = {"V": 1, "D": -1, "E": 0}.get(r[1])
        if step is not None:
            out[8] = step if step * out[8] <= 0 else out[8] + step
    return out


def main():
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
    book = Book(pages(args["fichas"]))
    nights = events(args["eventos"])
    scout = {}
    for item in read("scout.json")["athletes"].values():
        scout.setdefault(fold(item["name"]), item)
    out, people, holes, told = [], {}, [], set()
    for n, fight in enumerate(book.history["lutas"]):
        at = {s: find(book, fight, s, o) for s, o in (("a", "b"), ("b", "a"))}
        row = next((book.rows(fight[s])[at[s]] for s in "ab" if at[s] >= 0 and book.rows(fight[s])[at[s]][5]), None)
        day = row[0] if row else next((book.rows(fight[s])[at[s]][0] for s in "ab" if at[s] >= 0), "")
        item = {"d": day or "%d-%02d" % tuple(fight["d"])}
        night = None
        if day:
            # Conferir a posição de cada lado pela data exata (revanches próximas).
            at = {s: find(book, fight, s, o, day) for s, o in (("a", "b"), ("b", "a"))}
            base = datetime.date.fromisoformat(day)
            for shift in (0, 1, -1):
                found = nights.get((base + datetime.timedelta(shift)).isoformat())
                if found:
                    night = found[0]
                    break
            if not night and day in FORA:
                night = FORA[day]
                item["outra"] = 1
        if night:
            item.update(zip(("ev", "loc", "cid", "pais", "porte"), night))
        else:
            holes.append((n, "evento", day))
        if row and row[6]:
            item["t"] = row[6]
        if row:
            kind = "e" if row[1] == "E" else {"KO": "ko", "TKO": "ko", "FIN": "sub"}.get(row[3], "dec")
            # Até 1998 não havia rounds fixos; a história conta o tempo extra como round.
            if kind != fight["k"] or (row[5] != fight["r"] and day >= "1999-07"):
                holes.append((n, "diverge", fight["k"], fight["r"], "na carreira", *row[3:7]))
        if row and "(" in row[4]:
            item["det"] = row[4].split("(", 1)[1].rstrip(")")
        elif row and row[4] and not row[4].startswith(("decisão", "finalização", "nocaute")):
            item["det"] = row[4]
        for side in "ab":
            rows = book.rows(fight[side])
            if at[side] < 0:
                holes.append((n, "cartel", book.name(fight[side])))
                continue
            item[side] = tally(rows[:at[side]])
            if len(rows[at[side]]) > 7:
                # A página traz o cartel corrido. As contas têm de bater.
                after, res = rows[at[side]][7], rows[at[side]][1]
                before = [after[0] - (res == "V"), after[1] - (res == "D"), after[2] - (res == "E")]
                mine = item[side]
                if [sum(mine[:3]), sum(mine[3:6]), mine[6]] != before:
                    holes.append((n, "conta", book.name(fight[side]), mine, before))
        # O torneio e a superluta do UFC 5 foram na mesma noite, sem categoria.
        code = (item["d"], fight["div"] or ("e" if fight["k"] == "e" else ""))
        told.add(code)
        if code in GRANDES:
            item["txt"] = GRANDES[code]
        if code in PERDIA:
            item["atras"] = 1
        if code in RIXAS:
            item["rixa"] = 1
        sheets = [scout.get(fold(SCOUT.get(book.name(fight[s]), book.name(fight[s]))), {}) for s in "ab"]
        if not fight["div"] and all(sheet.get("weight_kg") for sheet in sheets):
            item["kg"] = [round(sheet["weight_kg"]) for sheet in sheets]
        out.append(item)
        for side, sheet in zip("ab", sheets):
            # Altura e envergadura medidas: metade das lendas ainda usa a média da categoria.
            person = people.setdefault(fight[side], {}) if not fight[side].startswith("N:") else None
            for key, short in (("height_cm", "alt"), ("reach_cm", "env")):
                if person is not None and sheet.get(key):
                    person[short] = round(sheet[key])
            # No peso-pesado o peso da noite vai de 95 a 120 kg: vale o medido.
            if person is not None and fight["div"] == "M120" and 96 <= (sheet.get("weight_kg") or 0) <= 121:
                person["kg"] = round(sheet["weight_kg"])
        for side in "ab":
            name = book.name(fight[side])
            if name in GENTE and fight[side] not in people:
                facts = scout[fold(SCOUT.get(name, name))]
                base, second, level = GENTE[name]
                person = {"base": base, "nivel": level}
                if second:
                    person["base2"] = second
                born = facts.get("dob") or birth(book.site.get(SEM_CARREIRA.get(name, name), ""))
                if born:
                    person["nasc"] = [int(born[:4]), int(born[5:7] or 6)]
                for key, short in (("height_cm", "alt"), ("reach_cm", "env")):
                    if facts.get(key):
                        person[short] = round(facts[key])
                if fight["div"] == "M120" and 96 <= (facts.get("weight_kg") or 0) <= 121:
                    person["kg"] = round(facts["weight_kg"])
                if facts.get("stance") in ("Southpaw", "Switch"):
                    person["guarda"] = facts["stance"].lower()
                people[fight[side]] = person
    people = {k: v for k, v in people.items() if v}
    missing = set(GENTE) - {k[2:].split("|")[0] for k in people}
    data = {"_doc": "Gerado por tools/lutas_historicas.py. Uma linha por luta de historia_real.json, na mesma ordem. a e b: cartel antes da luta "
                    "(vitórias por nocaute, finalização e decisão, derrotas na mesma ordem, empates, sem resultado) e a sequência.",
            "gente": people, "lutas": out}
    (WORLD / "lutas_historicas.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), "utf8")
    print(len(out), "lutas,", sum("loc" in r for r in out), "com arena,", sum("a" in r and "b" in r for r in out), "com os dois cartéis,",
          len(people), "fichas")
    for hole in holes:
        print("FALTA", *hole, book.name(book.history["lutas"][hole[0]]["a"]), "x", book.name(book.history["lutas"][hole[0]]["b"]))
    print("fora da história:", missing or "ninguém", sorted((set(GRANDES) | PERDIA | RIXAS) - told) or "")


def birth(text):
    m = re.search(r"\|\s*birth_date\s*=\s*([^\n]*)", text)
    if not m:
        return ""
    got = when(m.group(1)) or (re.search(r"(\d{4})\s*\|\s*(\d+)", m.group(1)) and "%s-%02d" % (
        re.search(r"(\d{4})\s*\|\s*(\d+)", m.group(1)).group(1), int(re.search(r"(\d{4})\s*\|\s*(\d+)", m.group(1)).group(2))))
    if got:
        return got
    year = re.search(r"\b(19\d\d)\b", m.group(1))
    return year.group(1) + "-06" if year else ""


if __name__ == "__main__":
    main()
