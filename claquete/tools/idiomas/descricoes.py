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

def main():
    D = {k: json.load(open(f"data/idiomas/{k}.json")) for k in ("en", "es")}
    n = 0
    for x in json.load(open("data/mundo/gente.json")):
        t = x[-1]
        if not t: continue
        a, b = traduz(t)
        for k, v in (("en", a), ("es", b)):
            if t not in D[k]: D[k][t] = v[0].upper() + v[1:] if t[0].isupper() else v; n += 1
    for k in D: json.dump(D[k], open(f"data/idiomas/{k}.json", "w"), ensure_ascii=False, indent=0)
    print(n, "descrições")
if __name__ == "__main__": main()
