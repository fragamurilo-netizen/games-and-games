#!/usr/bin/env python3
"""Traduz as descrições curtas de data/mundo/gente.json ("atriz e cantora americana") palavra a palavra e soma o resultado a
data/idiomas/en.json e es.json. O que não reconhece fica de fora: "ator e astronauta amador" vira "actor".
Uso: python3 -I tools/idiomas/descricoes.py   (depois de importa.py)"""
import json, re
# começo da palavra em português: inglês | espanhol masculino | feminino
OFICIO = """dublê e artista performático:stunt performer|doble de acción|doble de acción
diretora? de (?:cinema|filmes?|cine):film director|director de cine|directora de cine
diretora? de fotografia:cinematographer|director de fotografía|directora de fotografía
diretora? de teatro|diretora? teatral:theatre director|director de teatro|directora de teatro
diretora? de televisão:television director|director de televisión|directora de televisión
diretora? de videoclipes?:music video director|director de videoclips|directora de videoclips
diretora? musical:musical director|director musical|directora musical
diretora? de arte:art director|director de arte|directora de arte
produtora? musical:music producer|productor musical|productora musical
produtora? (?:de cinema|cinematográfic[oa]|de filmes?):film producer|productor de cine|productora de cine
produtora? de televisão:television producer|productor de televisión|productora de televisión
compositora? de (?:cinema|trilhas?[a-z ]*):film composer|compositor de cine|compositora de cine
apresentadora? de (?:televisão|tv):TV presenter|presentador de televisión|presentadora de televisión
personalidade d[ea] (?:televisão|tv|mídia):TV personality|personalidad de televisión|personalidad de televisión
jogadora? de futebol americano:American football player|jugador de fútbol americano|jugadora de fútbol americano
jogadora? de basquete[a-z]*|basquetebolista:basketball player|baloncestista|baloncestista
lutadora? profissional:professional wrestler|luchador profesional|luchadora profesional
lutadora? de artes marciais mistas:mixed martial artist|luchador de artes marciales mixtas|luchadora de artes marciales mixtas
artista marcial|artista de artes marciais|marcial:martial artist|artista marcial|artista marcial
artista plástic[oa]|artista visual:visual artist|artista visual|artista visual
estrela de cinema:movie star|estrella de cine|estrella de cine
editora? de cinema|montadora?|editora? cinematográfic[oa]:film editor|montador|montadora
at(?:or|riz) (?:e cantora? )?de voz|dubladora?:voice actor|actor de voz|actriz de voz
atora? mirim|atriz mirim:child actor|actor infantil|actriz infantil
at(?:or|riz) pornográfic[oa]:actor|actor|actriz
ex-(?:atriz|actriz):former actress|exactor|exactriz
ex-(?:ator|actor):former actor|exactor|exactriz
ex-modelo:former model|exmodelo|exmodelo
ex-(?:lutador|boxeador)a?:former fighter|exluchador|exluchadora
atriz|actriz|actress:actress|actor|actriz
ator|actor|atora:actor|actor|actriz
cantora?-compositora?|cantautora?:singer-songwriter|cantautor|cantautora
cantora?|cantante|vocalista:singer|cantante|cantante
compositora?:composer|compositor|compositora
cineastas?|realizadora?|encenadora?|cinematógraf[oa]:filmmaker|cineasta|cineasta
diretora?|director|directora:director|director|directora
documentarista:documentary filmmaker|documentalista|documentalista
produtora?:producer|productor|productora
roteiristas?|roterista|argumentista|guionista:screenwriter|guionista|guionista
escritora?|autora?|contista:writer|escritor|escritora
romancista|novelista:novelist|novelista|novelista
dramaturg[oa]:playwright|dramaturgo|dramaturga
poetisa|poeta:poet|poeta|poeta
jornalista:journalist|periodista|periodista
apresentadora?|locutora?|radialista:presenter|presentador|presentadora
supermodelo:supermodel|supermodelo|supermodelo
modelo:model|modelo|modelo
rapper:rapper|rapero|rapera
multi-instrumentista|instrumentista|musicista|músic[oa]:musician|músico|música
comediante|humorista:comedian|comediante|comediante
dançarin[oa]|bailarin[oa]:dancer|bailarín|bailarina
coreógraf[oa]:choreographer|coreógrafo|coreógrafa
pianista:pianist|pianista|pianista
guitarrista:guitarist|guitarrista|guitarrista
violinista:violinist|violinista|violinista
baterista:drummer|baterista|baterista
maestro|maestrina:conductor|director de orquesta|directora de orquesta
arranjadora?:arranger|arreglista|arreglista
letrista:lyricist|letrista|letrista
dj:DJ|DJ|DJ
fadista:fado singer|fadista|fadista
fotógraf[oa]|cinegrafista:photographer|fotógrafo|fotógrafa
pintora?:painter|pintor|pintora
ilustradora?|desenhista|cartunista|mang[aá]k[aá]|quadrinhista:illustrator|ilustrador|ilustradora
animadora?:animator|animador|animadora
designer|estilista:designer|diseñador|diseñadora
editora?:editor|editor|editora
empresári[oa]:entrepreneur|empresario|empresaria
ativista|activista:activist|activista|activista
polític[oa]:politician|político|política
professora?:teacher|profesor|profesora
filósof[oa]:philosopher|filósofo|filósofa
historiadora?:historian|historiador|historiadora
arquitet[oa]:architect|arquitecto|arquitecta
engenheir[oa]:engineer|ingeniero|ingeniera
futebolista:footballer|futbolista|futbolista
lutadora?|pugilista|boxeadora?:fighter|luchador|luchadora
nadadora?:swimmer|nadador|nadadora
tenista:tennis player|tenista|tenista
atleta:athlete|atleta|atleta
ginasta:gymnast|gimnasta|gimnasta
dublê:stunt performer|doble de acción|doble de acción
drag queen:drag queen|drag queen|drag queen
youtuber:YouTuber|youtuber|youtuber
socialite:socialite|socialité|socialité
mágico|ilusionista:magician|mago|maga
tradutora?:translator|traductor|traductora
artista:artist|artista|artista"""
POVO = """ítalo-american:Italian American|italoestadounidense|italoestadounidense
canadense-american|american[oa]-canadense|britânic[oa]-canadense:Canadian American|canadiense|canadiense
brasileir[oa]-american:Brazilian American|brasileño|brasileña
britânic[oa]-american|anglo-american:British American|británico-estadounidense|británico-estadounidense
sul-corean:South Korean|surcoreano|surcoreana
sul-african:South African|sudafricano|sudafricana
norte-?american|estado-?u?nidense|estadounidense|american:American|estadounidense|estadounidense
norte-irland:Northern Irish|norirlandés|norirlandesa
britânic|britanic|británic:British|británico|británica
ingl[eê]s:English|inglés|inglesa
escoc[eê]s:Scottish|escocés|escocesa
gal[eê]s:Welsh|galés|galesa
irland[eê]s:Irish|irlandés|irlandesa
brasileir:Brazilian|brasileño|brasileña
portugu[eê]s:Portuguese|portugués|portuguesa
franc[eê]s:French|francés|francesa
italian:Italian|italiano|italiana
espanhol:Spanish|español|española
alem[ãa]:German|alemán|alemana
austríac:Austrian|austriaco|austriaca
suíç:Swiss|suizo|suiza
belga:Belgian|belga|belga
neerland[eê]s|holand[eê]s:Dutch|neerlandés|neerlandesa
suec:Swedish|sueco|sueca
norueg[uê]+[eê]?s:Norwegian|noruego|noruega
dinamarqu[eê]s:Danish|danés|danesa
finland[eê]s:Finnish|finlandés|finlandesa
island[eê]s:Icelandic|islandés|islandesa
russ[oa]\\b:Russian|ruso|rusa
soviétic:Soviet|soviético|soviética
ucranian:Ukrainian|ucraniano|ucraniana
bielorruss:Belarusian|bielorruso|bielorrusa
polon[eê]s|polac:Polish|polaco|polaca
tchec|chec[oa]\\b:Czech|checo|checa
eslovac:Slovak|eslovaco|eslovaca
húngar:Hungarian|húngaro|húngara
romen:Romanian|rumano|rumana
búlgar:Bulgarian|búlgaro|búlgara
sérvi:Serbian|serbio|serbia
croata:Croatian|croata|croata
greg[oa]\\b:Greek|griego|griega
turc[oa]\\b:Turkish|turco|turca
israelit|israelense:Israeli|israelí|israelí
egípci:Egyptian|egipcio|egipcia
marroquin:Moroccan|marroquí|marroquí
argelin:Algerian|argelino|argelina
tunisin:Tunisian|tunecino|tunecina
nigerian|nigerin:Nigerian|nigeriano|nigeriana
gan[eê]s:Ghanaian|ghanés|ghanesa
senegal[eê]s:Senegalese|senegalés|senegalesa
quenian:Kenyan|keniano|keniana
etíope:Ethiopian|etíope|etíope
angolan:Angolan|angoleño|angoleña
moçambican:Mozambican|mozambiqueño|mozambiqueña
ugand[eê]s:Ugandan|ugandés|ugandesa
iranian:Iranian|iraní|iraní
iraquian:Iraqi|iraquí|iraquí
liban[eê]s:Lebanese|libanés|libanesa
síri[oa]:Syrian|sirio|siria
saudita:Saudi|saudí|saudí
indian:Indian|indio|india
paquistan[eê]s:Pakistani|paquistaní|paquistaní
bangladechian:Bangladeshi|bangladesí|bangladesí
nepal[eê]s:Nepalese|nepalí|nepalí
chin[eê]s:Chinese|chino|china
de hong kong:Hong Kong|hongkonés|hongkonesa
taiwan[eê]s:Taiwanese|taiwanés|taiwanesa
japon[eê]s|nipo:Japanese|japonés|japonesa
tailand[eê]s:Thai|tailandés|tailandesa
vietnamita:Vietnamese|vietnamita|vietnamita
filipin:Filipino|filipino|filipina
indonési:Indonesian|indonesio|indonesia
malai[oa]:Malaysian|malasio|malasia
singapur:Singaporean|singapurense|singapurense
australian:Australian|australiano|australiana
neozeland[eê]s:New Zealand|neozelandés|neozelandesa
canadense|canadian:Canadian|canadiense|canadiense
mexican:Mexican|mexicano|mexicana
argentin:Argentine|argentino|argentina
chilen:Chilean|chileno|chilena
colombian:Colombian|colombiano|colombiana
peruan:Peruvian|peruano|peruana
uruguai:Uruguayan|uruguayo|uruguaya
paraguai:Paraguayan|paraguayo|paraguaya
venezuelan:Venezuelan|venezolano|venezolana
equatorian:Ecuadorian|ecuatoriano|ecuatoriana
cuban:Cuban|cubano|cubana
porto-riquenh:Puerto Rican|puertorriqueño|puertorriqueña
costa-riquenh:Costa Rican|costarricense|costarricense
dominican:Dominican|dominicano|dominicana
jamaican:Jamaican|jamaicano|jamaicana
georgian:Georgian|georgiano|georgiana
letã|let[aã]o:Latvian|letón|letona
lituan:Lithuanian|lituano|lituana
est[oó]ni:Estonian|estonio|estonia"""

def tab(t, b):
    r = []
    for ln in t.splitlines():
        a, _, v = ln.rpartition(":")
        r.append((re.compile(r"(?<![\wÀ-ú-])(?:" + a + (r")(?![\wÀ-ú-])" if b else r")[\wÀ-ú]*")), v.split("|")))
    return r
OF, PO = tab(OFICIO, True), tab(POVO, False)

def traduz(t):
    s = re.sub(r"\(.*?(\)|$)", "", t).lower().replace("cinéma", "cinema")
    fem = bool(re.search(r"\b(atriz|actriz|actress)\b", s) or re.search(r"\b(cantora|escritora|diretora|produtora|compositora|apresentadora|realizadora|roteirista \w+a|poetisa|bailarina|dançarina)\b", s) or re.search(r"(american|brasileir|britânic|italian|indian|mexican|russ|suec|argentin|chilen|turc)a\b|(francesa|inglesa|japonesa|chinesa|portuguesa|alemã|espanhola)\b", s))
    achou, povos = [], []
    for re_, v in PO:
        m = re_.search(s)
        if m: povos.append((m.start(), v)); s = s[:m.start()] + " " * (m.end() - m.start()) + s[m.end():]
    for re_, v in OF:
        while (m := re_.search(s)):
            achou.append((m.start(), v)); s = s[:m.start()] + "#" * (m.end() - m.start()) + s[m.end():]
    achou.sort(); povos.sort(); of = []
    for _, v in achou:
        if v not in of: of.append(v)
    povos = [v for _, v in povos][:2]
    if not of: of = [["artist", "artista", "artista"]]
    en = [("actress" if fem and v[0] == "actor" else "actor" if not fem and v[0] == "actress" else v[0]) for v in of][:4]
    es = [v[2 if fem else 1] for v in of][:4]
    es = list(dict.fromkeys(es)); en = list(dict.fromkeys(en))
    a = " ".join(["-".join(v[0] for v in povos)] * bool(povos) + [", ".join(en[:-1]) + " and " + en[-1] if len(en) > 1 else en[0]])
    y = " e " if re.match(r"h?i", es[-1]) else " y "
    b = (", ".join(es[:-1]) + y + es[-1] if len(es) > 1 else es[0]) + (" " + "-".join(v[2 if fem else 1] for v in povos) if povos else "")
    return a, b

LINGUA = """hebraico:Hebrew|hebreo
persa:Persian|persa
urdu:Urdu|urdu
bengali:Bengali|bengalí
malaiala:Malayalam|malayalam
marata:Marathi|maratí
punjabi:Punjabi|panyabí
guzerate:Gujarati|guyaratí
nepali:Nepali|nepalí
coreano:Korean|coreano
tagalo:Tagalog|tagalo
malaio:Malay|malayo
azeri:Azerbaijani|azerí
cazaque:Kazakh|kazajo
uzbeque:Uzbek|uzbeko
mongol:Mongolian|mongol
galego:Galician|gallego
basco:Basque|vasco
latim:Latin|latín
esloveno:Slovene|esloveno
esperanto:Esperanto|esperanto
igbo:Igbo|igbo
zulu:Zulu|zulú
xhosa:Xhosa|xhosa
uolofe:Wolof|wólof
curdo:Kurdish|kurdo
khmer:Khmer|jemer
laosiano:Lao|lao
guarani:Guarani|guaraní
maori:Maori|maorí
lingala:Lingala|lingala
quiniaruanda:Kinyarwanda|kiñaruanda
somali:Somali|somalí
bambara:Bambara|bambara
quirguiz:Kyrgyz|kirguís
turcomeno:Turkmen|turcomano
tadjique:Tajik|tayiko
tibetano:Tibetan|tibetano
emiradense:Emirati|emiratí"""

def geografia(D):
    """Línguas, gentílicos e países com preposição: "na Suécia", "da Suécia", "para a Suécia"."""
    P = json.load(open("data/paises.json")); N = json.load(open("data/mundo/nomes.json"))["paises"]
    lin = {a: v.split("|") for a, v in (x.split(":") for x in LINGUA.splitlines())}
    for t in list(P["linguas"].values()) + [v.get("adj", "") for v in P["paises"].values()]:
        if not t or t in D["en"]: continue
        v = lin.get(t) or next((x[:2] for r, x in PO if r.search(t)), None)
        if v: D["en"][t], D["es"][t] = v
        else: print("sem língua", t)
    for n in {v["nome"] for v in P["paises"].values()} | set(N.values()):
        a, b = D["en"].setdefault(n, n), D["es"].setdefault(n, n)
        the = "the " if re.match(r"(United|Nether|Philipp|Czech Rep|Dominican Rep|Bahamas|Maldives|Cook|Marshall|Solomon|Virgin|Cayman|Falkland|Faroe|Soviet|DR |Central Afr|Comoros|Gambia|Seychelles)", a) else ""
        for pre, e, h in (("em", "in", "en"), ("de", "from", "de"), ("para", "to", "a")):
            for art in {"em": ("em", "no", "na", "nos", "nas"), "de": ("de", "do", "da", "dos", "das"), "para": ("para", "para o", "para a", "para os", "para as")}[pre]:
                D["en"].setdefault(f"{art} {n}", f"{e} {the}{a}"); D["es"].setdefault(f"{art} {n}", f"{h} {b}")

PREMIO = """Predefinição:=|=
^lista de (?:atrizes|atores) premiad[ao]s no Festival de Cannes=Cannes Best Performance Award|Premio de interpretación del Festival de Cannes
^lista de filmes premiados com o |^premiad[oa]s com o |^vencedores do =|=
estrela na calçada da fama de Hollywood=star on the Hollywood Walk of Fame|estrella en el Paseo de la Fama de Hollywood
Hall da Fama d[aeo] =Hall of Fame, |Salón de la Fama de 
Emmy do Primetime|Primetime Emmy Award=Primetime Emmy|Emmy
Prêmios Emmy do Primetime=Primetime Emmy Awards|Premios Emmy
Golden Globe Award|Prêmios? Globo de Ouro|Globo de Ouro=Golden Globe|Globo de Oro
Framboesa de Ouro=Golden Raspberry|Frambuesa de Oro
Urso de Prata=Silver Bear|Oso de Plata
Urso de Ouro=Golden Bear|Oso de Oro
Leão de Ouro=Golden Lion|León de Oro
Leão de Prata=Silver Lion|León de Plata
Palma de Ouro=Palme d'Or|Palma de Oro
Águia de Ouro=Golden Eagle|Águila de Oro
Legião de Honra=Legion of Honour|Legión de Honor
Bandeira Vermelha do Trabalho=Red Banner of Labour|Bandera Roja del Trabajo
República Socialista Federativa Soviética da Rússia=Russian SFSR|RSFS de Rusia
União Soviética|URSS=USSR|URSS
Federação Russa|Federação da Rússia=Russian Federation|Federación Rusa
Império Britânico=British Empire|Imperio Británico
República Federal da Alemanha=Federal Republic of Germany|República Federal de Alemania
República Italiana=Italian Republic|República Italiana
Artista do Povo=People's Artist|Artista del Pueblo
Artista Homenageado|Artista Benemérito=Honored Artist|Artista Emérito
Artes e d?a?s? ?Letras=Arts and Letters|Artes y las Letras
Insígnia de Honra=Badge of Honour|Insignia de Honor
Polônia Restituta=Polonia Restituta|Polonia Restituta
Ordem Nacional do Mérito=National Order of Merit|Orden Nacional del Mérito
Ordem do Mérito=Order of Merit|Orden del Mérito
Ordem ao Mérito pela Pátria=Order of Merit for the Fatherland|Orden al Mérito por la Patria
Amizade dos Povos=Friendship of Peoples|Amistad de los Pueblos
Estrela Vermelha=Red Star|Estrella Roja
Revolução de Outubro=October Revolution|Revolución de Octubre
Guerra Patriótica=Patriotic War|Guerra Patria
\\bem (?:uma )?minissérie ou (?:tele)?filme=in a limited series or movie|en miniserie o película
\\bn?u?m?a? ?(?:em )?série de comédia=in a comedy series|en serie de comedia
\\b(?:numa |em )série (?:de drama|dramática)=in a drama series|en serie dramática
\\bem série c[óô]mica ou musical=in a comedy or musical series|en serie de comedia o musical
\\bem comédia ou musical=in a comedy or musical|en comedia o musical
\\bem filme dramático=in a drama film|en película dramática
\\bem (?:uma )?peça de teatro=in a play|en una obra de teatro
\\bem Papel Principal=in a leading role|en papel principal
\\bem televisão=on television|en televisión
\\bem cinema=in film|en cine
\\bem musical=in a musical|en un musical
melhor atriz (?:coadjuvante|secundária)=Best Supporting Actress|mejor actriz de reparto
melhor ator (?:coadjuvante|secundário)=Best Supporting Actor|mejor actor de reparto
melhor atriz convidada=Best Guest Actress|mejor actriz invitada
melhor ator convidado=Best Guest Actor|mejor actor invitado
melhor atriz revelação=Best New Actress|mejor actriz revelación
melhor ator principal=Best Leading Actor|mejor actor principal
melhor atriz=Best Actress|mejor actriz
melhor ator=Best Actor|mejor actor
melhor (?:diretor|realizador) de fotografia|melhor (?:cine|foto)[a-z]*ia=Best Cinematography|mejor fotografía
melhor (?:diretor|realizador)=Best Director|mejor director
melhor direção=Best Directing|mejor dirección
melhor roteiro adaptado=Best Adapted Screenplay|mejor guion adaptado
melhor (?:roteiro original|argumento original)=Best Original Screenplay|mejor guion original
melhor (?:roteiro|argumentista|argumento)=Best Screenplay|mejor guion
melhor edição=Best Editing|mejor montaje
melhor canção original=Best Original Song|mejor canción original
melhor (?:trilha sonora|banda sonora)=Best Score|mejor banda sonora
melhor filme de animação=Best Animated Feature|mejor película de animación
melhor filme estrangeiro=Best Foreign Film|mejor película extranjera
melhor filme=Best Picture|mejor película
melhor documentário=Best Documentary|mejor documental
melhor musical=Best Musical|mejor musical
melhor curta-metragem=Best Short Film|mejor cortometraje
melhor interpretação feminina=Best Actress|mejor interpretación femenina
melhor interpretação masculina=Best Actor|mejor interpretación masculina
melhor série dramática=Best Drama Series|mejor serie dramática
pior atriz=Worst Actress|peor actriz
pior ator=Worst Actor|peor actor
\\bmelhor=Best|mejor
adaptada=Adapted|adaptada
Cinema Europeu=European Film|Cine Europeo
Medalhas? Presidencial da Liberdade=Presidential Medal of Freedom|Medalla Presidencial de la Libertad
Medalha=Medal|Medalla
Cruz de Oficial=Officer's Cross|Cruz de Oficial
Cavaleiro Grã-Cruz|Grã-Cruz=Grand Cross|Gran Cruz
Cavaleiro=Knight|Caballero
Comendador|Comandante=Commander|Comendador
Grande?-? ?Oficial=Grand Officer|Gran Oficial
Oficial=Officer|Oficial
Membro=Member|Miembro
Companheiro=Companion|Compañero
Condecoração=Decoration|Condecoración
Cruz=Cross|Cruz
Ordem=Order|Orden
Mérito=Merit|Mérito
Amizade=Friendship|Amistad
Honra=Honour|Honor
Honorário=Honorary|honorífico
Festival de Veneza=Venice Film Festival|Festival de Venecia
Grande Pr[êé]mio do Júri=Grand Jury Prize|Gran Premio del Jurado
Pr[êé]mio d[oe] Jurad?[oi]=Jury Prize|Premio del Jurado
Pr[êé]mio de Roteiro=Screenplay Award|Premio al Guion
Pr[êé]mio Estatal=State Prize|Premio Estatal
Pr[êé]mio Nacional=National Award|Premio Nacional
Pr[êé]mios=Awards|Premios
Pr[êé]mio=Award|Premio
Troféu=Trophy|Trofeo
Ouro=Gold|Oro
Prata=Silver|Plata
Defesa=Defence|Defensa
Cultura=Culture|Cultura
Alemanha=Germany|Alemania
Áustria=Austria|Austria
Rússia=Russia|Rusia
Ucrânia=Ukraine|Ucrania
Polônia=Poland|Polonia
Canadá=Canada|Canadá
Austrália=Australia|Australia
Baviera=Bavaria|Baviera
Moscou=Moscow|Moscú
Cidade=City|Ciudad
classe=class|clase
Aniversário=Anniversary|Aniversario
Artes?=Arts|Artes
Teatro=Theatre|Teatro
Cinema=Film|Cine
Música=Music|Música
Literatura=Literature|Literatura
Ciências?=Science|Ciencia
\\bd[ao]s=of the|de los
\\bda=of|de la
\\bdo=of the|del
\\bde=of|de
\\bpara o=for|para el
\\b(?:para|pel[oa])=for|por
\\bnuma?|\\bem=in|en
\\be=and|y"""

def premios(D):
    """Nomes de prêmios da Wikidata que vieram em português."""
    T = [(a.replace("\\b", ""), v.split("|")) for a, _, v in (x.partition("=") for x in PREMIO.splitlines())]
    R = re.compile("|".join(f"(?P<g{i}>" + (f"{a})" if a.endswith((":", " ")) else f"(?<![\\w])(?:{a})(?![\\w]))") for i, (a, v) in enumerate(T)), re.I)
    SOBRA = re.compile(r"[ãõç]|\b(dos?|das?|pessoa|ano|mestre|doutor|universidade|liter[áa]rio|oriental|grande|romance|valente|vitória|humor|campanha|conto|esporte|serviços|trabalho|roteiro|santo|melhor|álbum|para|cantor)\b", re.I)
    for t in json.load(open("data/mundo/nomes.json"))["premios"]:
        if not t or not re.search(r"\b(do|da|das|dos|em|para|ao|melhor|Pr[êé]mios?|Medalha|Ordem)\b|[ãõçê]", t, re.I): continue
        for k, i in (("en", 0), ("es", 1)):
            s = t
            s = R.sub(lambda m: T[int(m.lastgroup[1:])][1][i], s)
            if SOBRA.search(s if i == 0 else s.replace("Grande", "")): continue      # meio traduzido é pior que o nome registrado
            s = re.sub(r"(Oscar|Emmy|Globe|César|BAFTA|Goya|Tony|Tony Award|Awards?|Bear|Raspberry|Donatello|Lion) (?:of|for) (Best|Worst)", r"\1 for \2", s)
            s = s.replace("los Artes", "las Artes").replace("Award Award", "Award").replace("de la Australia", "de Australia").replace("de la Alemania", "de Alemania")
            if i == 0: s = re.sub(r"\bof (?=Best|Worst)", "for ", re.sub(r"\bof (?=Order|Legion|USSR|Russian|Red|Badge|National|Italian|British|Federal|Friendship|October|Patriotic)", "of the ", s))
            if i == 0: s = re.sub(r"^Award ([A-Z][\wÀ-ú.' -]*?)(?= for | \(|$)", r"\1 Award", s)
            s = re.sub(r"  +", " ", s).strip()
            D[k].setdefault(t, s[:1].upper() + s[1:])

def main():
    D = {k: json.load(open(f"data/idiomas/{k}.json")) for k in ("en", "es")}
    n = 0; geografia(D); premios(D)
    for x in json.load(open("data/mundo/gente.json")):
        t = x[-1]
        if not t: continue
        a, b = traduz(t)
        for k, v in (("en", a), ("es", b)):
            if t not in D[k]: D[k][t] = v[0].upper() + v[1:] if t[0].isupper() else v; n += 1
    for k in D: D[k].pop("", None)
    for k in D: json.dump(D[k], open(f"data/idiomas/{k}.json", "w"), ensure_ascii=False, indent=0)
    print(n, "descrições")
if __name__ == "__main__": main()
