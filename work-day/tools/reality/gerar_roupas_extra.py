# Junta peças novas a data/reality/roupas.json, com nome e grupo para o criador. Pode rodar quantas vezes quiser.
import json, os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/reality/roupas.json"); d = json.load(open(D, encoding="utf8"))
def T(gola, manga, barra, folga, caim, tec="malha", fm=None, **k):
    x = dict(camada="cima", tecido=tec, gola=gola, manga=manga, barra=barra, folga=folga, caimento=caim); x["folga_manga"] = fm if fm is not None else folga; x.update(k); return x
def B(cos, perna, folga, reto, tec="tecido", **k): x = dict(camada="baixo", tecido=tec, cos=cos, perna=perna, folga=folga, reto=reto); x.update(k); return x
S = lambda ate, roda: dict(ate=ate, roda=roda)
new = {
 "gola_alta": T("alta", 7.7, 1.3, .004, .2), "gola_alta_regata": T("alta", -1, 1.5, .003, .1), "tomara_que_caia": T("tomara", -1, 1.9, .0026, .05, "elastano"), "ombro_a_ombro": T("ombro", 2.4, 1.8, .005, .3), "ombro_longa": T("ombro", 7.6, 1.6, .004, .2),
 "um_ombro": T("um_ombro", -1, 1.9, .003, .1, "elastano"), "decote_v": T("decote", 1.8, 1.7, .003, .15), "decote_longa": T("decote", 7.6, 1.6, .003, .15), "frente_unica": T("frente_unica", -1, 1.9, .003, .1), "cropped_alca": T("alca", -1, 3.6, .0026, .05), "cropped_longa": T("redonda", 7.6, 3.5, .003, .1),
 "cropped_tomara": T("tomara", -1, 3.6, .0024, .0, "elastano"), "oversized": T("redonda", 4.2, .85, .017, .85, fm=.017), "regata_cavada": T("regata", -1, 1.0, .010, .7), "segunda_pele": T("redonda", 7.8, 1.6, .0018, .0, "elastano"), "sueter": T("redonda", 7.8, 1.25, .012, .55, "moletom", .010, punho=True),
 "sueter_v": T("v", 7.8, 1.25, .011, .5, "moletom", .009, punho=True), "moletom_curto": T("redonda", 7.8, 3.0, .015, .5, "moletom", .013, punho=True), "colete": T("decote", -1, 1.4, .010, .35, "tecido"), "jaqueta_couro": T("camisa", 7.8, 1.7, .012, .35, "couro", .009), "jaqueta_jeans": T("camisa", 7.7, 1.6, .012, .4, "jeans", .009, bolsos=True),
 "bata": T("v", 5.2, .8, .013, .85, "tecido", .013), "camisao": T("camisa", 7.4, .75, .014, .8, "tecido", .011, colarinho=True, botoes=7),
 "vestido_midi": T("canoa", 1.6, 1.0, .004, .2, "tecido", saia=S(5.2, .30)), "vestido_gola_alta": T("alta", 7.6, 1.0, .003, .1, "malha", saia=S(3.4, .05)), "vestido_tomara": T("tomara", -1, 1.0, .003, .1, "tecido", saia=S(3.0, .30)), "vestido_ombro": T("ombro", 2.2, 1.0, .004, .2, "tecido", saia=S(3.2, .32)),
 "vestido_um_ombro": T("um_ombro", -1, 1.0, .003, .1, "elastano", saia=S(4.4, .06)), "vestido_decote": T("decote", 7.5, 1.0, .004, .2, "tecido", saia=S(3.4, .22)), "vestido_festa": T("decote", -1, 1.0, .003, .1, "elastano", saia=S(7.6, .16)), "vestido_princesa": T("tomara", -1, 1.0, .003, .1, "tecido", saia=S(7.6, .55)), "vestido_camiseta": T("redonda", 3.2, 1.0, .012, .7, "malha", saia=S(2.7, .08)),
 "pantalona": B(2.6, 8.0, .012, 1.0), "calca_cargo": B(2.0, 7.9, .013, .85, bolsos=True), "calca_couro": B(2.3, 7.8, .003, .15, "couro"), "calca_skinny": B(1.95, 7.9, .0022, .0, "jeans", bolsos=True, braguilha=True), "jeans_larga": B(2.2, 8.0, .012, 1.0, "jeans", bolsos=True, braguilha=True), "calca_capri": B(2.2, 5.6, .003, .2),
 "calca_linho": B(2.1, 7.8, .013, .95), "short_alto": B(2.6, 1.3, .005, .1), "short_tactel": B(1.9, 2.2, .012, .3), "bermuda_moletom": B(2.0, 3.4, .011, .4, "moletom"), "bermuda_cargo": B(1.9, 3.8, .013, .4, bolsos=True), "ciclista": B(2.4, 3.2, .0014, .0, "elastano"),
 "minissaia": B(2.2, .6, .004, 0, "tecido", saia=S(1.9, .10)), "saia_couro": B(2.4, .6, .003, 0, "couro", saia=S(2.2, .06)), "saia_midi": B(2.6, .6, .004, 0, "tecido", saia=S(5.0, .30)), "saia_lapis": B(2.6, .6, .003, 0, "tecido", saia=S(4.2, .02)), "saia_plissada": B(2.6, .6, .004, 0, "tecido", saia=S(2.8, .45))}
d["pecas"].update(new)
N = {"cima": {"Camisetas": {"camiseta": "Camiseta", "camiseta_longa": "Manga longa", "oversized": "Oversized", "baby_look": "Baby look", "decote_v": "Decote V", "segunda_pele": "Segunda pele", "gola_alta": "Gola alta"},
  "Regatas e tops": {"regata": "Regata", "regata_cavada": "Regata cavada", "regata_treino": "Regata de treino", "blusa_alca": "Alcinha", "gola_alta_regata": "Gola alta sem manga", "top_treino": "Top", "cropped": "Cropped", "cropped_alca": "Cropped de alça", "cropped_longa": "Cropped manga longa", "cropped_tomara": "Cropped tomara que caia"},
  "Ombros de fora": {"tomara_que_caia": "Tomara que caia", "ombro_a_ombro": "Ombro a ombro", "ombro_longa": "Ombro a ombro longa", "um_ombro": "Um ombro só", "frente_unica": "Frente única", "decote_longa": "Decote manga longa"},
  "Camisas": {"camisa": "Camisa", "camisa_curta": "Camisa de manga curta", "camisa_polo": "Polo", "blusa_social": "Blusa social", "camisao": "Camisão", "bata": "Bata"},
  "Por cima": {"moletom": "Moletom", "moletom_curto": "Moletom curto", "sueter": "Suéter", "sueter_v": "Suéter gola V", "jaqueta_jeans": "Jaqueta jeans", "jaqueta_couro": "Jaqueta de couro", "blazer": "Blazer", "colete": "Colete"},
  "Vestidos": {"vestido": "Vestido", "vestido_alca": "De alça", "vestido_curto": "Curto", "vestido_tubinho": "Tubinho", "vestido_camiseta": "Camisetão", "vestido_gola_alta": "Gola alta", "vestido_ombro": "Ombro a ombro", "vestido_tomara": "Tomara que caia", "vestido_decote": "Decotado de manga", "vestido_um_ombro": "Um ombro", "vestido_midi": "Midi", "vestido_longo": "Longo", "vestido_festa": "Longo de festa", "vestido_princesa": "Longo rodado"},
  "Praia e dormir": {"nenhuma": "Sem camisa", "biquini_cima": "Biquíni", "maio": "Maiô", "camisola": "Camisola"}},
 "baixo": {"Calças": {"calca_jeans": "Jeans", "calca_skinny": "Jeans skinny", "jeans_larga": "Jeans larga", "calca_social": "Social", "calca_linho": "Linho", "calca_cargo": "Cargo", "calca_couro": "Couro", "pantalona": "Pantalona", "calca_larga": "Larga", "calca_capri": "Capri", "legging": "Legging", "calca_moletom": "Moletom", "calca_malha": "Malha"},
  "Curtas": {"bermuda": "Bermuda", "bermuda_jeans": "Bermuda jeans", "bermuda_cargo": "Bermuda cargo", "bermuda_moletom": "Bermuda de moletom", "short": "Short", "short_jeans": "Short jeans", "short_alto": "Short de cintura alta", "short_tactel": "Short de tactel", "short_treino": "Short de treino", "short_lycra": "Short justo", "ciclista": "Ciclista"},
  "Saias": {"minissaia": "Minissaia", "saia_curta": "Curta jeans", "saia_couro": "Couro", "saia_plissada": "Plissada", "saia_rodada": "Rodada", "saia_lapis": "Lápis", "saia_social": "Social", "saia_midi": "Midi", "saia_longa": "Longa"},
  "Praia": {"sunga": "Sunga", "sunga_boxer": "Sunga boxer", "biquini_baixo": "Biquíni", "nenhuma": "Nada (com vestido ou maiô)"}},
 "pe": {"Calçados": {"tenis": "Tênis", "sapatenis": "Sapatênis", "sapato": "Sapato", "bota": "Bota", "coturno": "Coturno", "chinelo": "Chinelo", "sandalia": "Sandália", "sapatilha": "Sapatilha", "salto": "Salto", "descalco": "Descalço"}}}
d["catalogo"] = N; d["estampas"] = [["liso", "Lisa"], ["listras", "Listras"], ["listras_finas", "Listras finas"], ["risca", "Risca"], ["xadrez", "Xadrez"], ["poa", "Bolinhas"], ["floral", "Floral"], ["faixa_peito", "Faixa no peito"]]
d["paleta"] = ["#ffffff", "#f1ead9", "#d8c7a4", "#b98f5f", "#7a4f2c", "#3f2a1c", "#8b8f94", "#4c5158", "#17181c", "#f7d23e", "#f28c28", "#e4572e", "#c1121f", "#7d1f2b", "#f4a6c0", "#ff2e7e", "#b0327a", "#6a3fb0", "#3c2a6b", "#bcd7f0", "#4aa8df", "#1f5fae", "#1b2a4a", "#2ab7a9", "#a7d49b", "#3f8f4f", "#1f4a38", "#6b705c"]
# estilos novos aparecem também no sorteio do elenco
def add(st, oc, sx, combos):
    l = d["estilos"][st][oc][sx]
    for c in combos:
        if c not in l: l.append(c)
add("fashion", "casual", "f", [["gola_alta_regata", "pantalona", "sandalia"], ["um_ombro", "jeans_larga", "tenis"], ["cropped_longa", "saia_midi", "bota"]]); add("fashion", "festa", "f", [["vestido_um_ombro", "nenhuma", "salto"], ["vestido_gola_alta", "nenhuma", "bota"], ["tomara_que_caia", "calca_couro", "salto"]])
add("fashion", "casual", "m", [["oversized", "jeans_larga", "tenis"], ["segunda_pele", "calca_cargo", "coturno"]]); add("fashion", "festa", "m", [["gola_alta", "calca_social", "sapato"], ["jaqueta_couro", "calca_skinny", "bota"]])
add("romantico", "casual", "f", [["ombro_a_ombro", "saia_midi", "sandalia", "floral"], ["vestido_ombro", "nenhuma", "sandalia", "floral"], ["bata", "short_jeans", "sandalia"]]); add("romantico", "festa", "f", [["vestido_princesa", "nenhuma", "salto"], ["vestido_decote", "nenhuma", "salto", "floral"]])
add("urbano", "casual", "f", [["oversized", "ciclista", "tenis"], ["moletom_curto", "calca_cargo", "tenis"]]); add("urbano", "casual", "m", [["oversized", "bermuda_cargo", "tenis"], ["regata_cavada", "bermuda_moletom", "chinelo"]]); add("urbano", "festa", "f", [["cropped_tomara", "calca_cargo", "tenis"], ["cropped_alca", "saia_couro", "coturno"]])
add("alternativo", "casual", "f", [["segunda_pele", "saia_plissada", "coturno", "listras_finas"], ["cropped_longa", "jeans_larga", "coturno"]]); add("alternativo", "casual", "m", [["segunda_pele", "calca_skinny", "coturno"], ["jaqueta_jeans", "calca_jeans", "bota"]]); add("alternativo", "festa", "f", [["vestido_tomara", "nenhuma", "coturno"]]); add("alternativo", "festa", "m", [["jaqueta_couro", "calca_couro", "coturno"]])
add("social", "casual", "f", [["sueter_v", "calca_linho", "sapatilha"], ["camisao", "calca_skinny", "sapatilha"]]); add("social", "casual", "m", [["sueter", "calca_linho", "sapatenis"]]); add("social", "festa", "f", [["vestido_festa", "nenhuma", "salto"], ["decote_longa", "saia_lapis", "salto"]])
add("praiano", "casual", "f", [["frente_unica", "short_alto", "chinelo"], ["cropped_alca", "saia_midi", "chinelo", "floral"]]); add("praiano", "casual", "m", [["bata", "short_tactel", "chinelo"], ["regata_cavada", "short_tactel", "chinelo"]])
add("sertanejo", "festa", "f", [["ombro_a_ombro", "calca_skinny", "bota"], ["vestido_camiseta", "nenhuma", "bota", "xadrez"]]); add("esportivo", "casual", "f", [["top_treino", "ciclista", "tenis"]]); add("basico", "casual", "f", [["decote_v", "short_alto", "chinelo"], ["vestido_camiseta", "nenhuma", "chinelo"]]); add("basico", "casual", "m", [["camiseta", "short_tactel", "chinelo"]])
known = set(d["pecas"]) | set(json.load(open(os.path.join(os.path.dirname(D), "../clothes.json"), encoding="utf8"))["pecas"]) | {"nenhuma"}
for lado in ("cima", "baixo"):
    for g in N[lado].values():
        for k in g: assert k in known, k
for st in d["estilos"].values():
    for oc in ("casual", "festa"):
        for sx in "fm":
            for c in st[oc][sx]: assert c[0] in known and c[1] in known, c
json.dump(d, open(D, "w", encoding="utf8"), ensure_ascii=False, indent=1)
print(sum(len(g) for g in N["cima"].values()), "de cima,", sum(len(g) for g in N["baixo"].values()), "de baixo,", len(new), "peças novas")
