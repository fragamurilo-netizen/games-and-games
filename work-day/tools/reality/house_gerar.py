"""Gera a planta (data/reality/casa.json) e as receitas de móveis (data/reality/moveis.json) da casa.
Rodar: python tools/reality/house_gerar.py
Convenções: frente do móvel = +z local; r = giro em graus (0 sul, 90 leste, 180 norte, 270 oeste).
Vaga de deitar: p = centro do corpo, giro = para onde apontam os pés, assento = altura do colchão."""
import json, math, os

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SAIDA = os.path.join(RAIZ, "data", "reality")

# ------------------------------------------------------------------ materiais curtos
def liso(a, r=0.45, m=0.0): return {"p": "liso", "a": a, "r": r, "m": m, "bump": 0, "v": 0.3}
def tecido(a, b=None, s=0.4): return {"p": "tecido", "a": a, "b": b or a, "s": s, "bump": 0.3, "v": 0.6}
def neon(c, e=2.6): return {"p": "liso", "a": c, "ec": c, "e": e, "bump": 0, "v": 0}

M = {}
def vaga(tag, p, giro=0, pose="em_pe", assento=None, entrada=None):
    v = {"tag": tag, "p": [round(p[0], 3), round(p[1], 3)], "giro": giro, "pose": pose}
    if assento is not None: v["assento"] = assento
    if entrada is not None: v["entrada"] = [round(entrada[0], 3), round(entrada[1], 3)]
    return v
def rec(nome, forma, mat, bloqueia=(), vagas=(), **k):
    M[nome] = {"forma": forma, "mat": mat, "bloqueia": [list(b) for b in bloqueia], "vagas": list(vagas), **k}

# ------------------------------------------------------------------ quartos
def cama(nome, larg, tag, mat, king=False):
    comp = 2.1
    b = [(-larg / 2 - .03, -1.08, larg / 2 + .03, 1.0)]
    if larg > 1.3:
        q = larg / 4
        vs = [vaga(tag, (-q, .02), 0, "dormir", .56, (-q, 1.4)), vaga(tag, (q, .02), 0, "dormir", .56, (q, 1.4))]
    else:
        vs = [vaga(tag, (0, .02), 0, "dormir", .56, (0, 1.4))]
    rec(nome, "r_cama", mat, b, vs, larg=larg, comp=comp, king=king)
AREIA = {"base": "mesa_carvalho", "cabeceira": tecido("#d98a5b", "#b96a3f"), "colchao": "colchao", "travesseiro": tecido("#fbf3e4", s=1.5)}
MATA = {"base": "nogueira_movel", "cabeceira": tecido("#2f6b4a", "#1d4a33"), "colchao": "colchao", "travesseiro": tecido("#eef3e4", s=1.5)}
cama("r_cama_solteiro", 1.0, "dormir", {**AREIA, "colcha": tecido("#e8674a", "#c14b33"), "manta": tecido("#f4c25b", "#d59a33")})
cama("r_cama_casal", 1.62, "dormir", {**AREIA, "colcha": tecido("#f2b84b", "#d08f2c"), "manta": tecido("#e4573d", "#b63c28")})
cama("r_cama_lider", 2.0, "dormir_lider", {"base": "nogueira_movel", "cabeceira": tecido("#5a1f4d", "#3d1335"), "colchao": "colchao",
     "travesseiro": tecido("#f6ece0", s=1.5), "colcha": tecido("#f0e4d4", "#d8c8b4"), "manta": tecido("#c99a3c", "#9b7224")}, king=True)
cama("r_cama_secreta", 1.0, "dormir_secreto", {"base": "metal_preto", "cabeceira": tecido("#7a1f2c", "#55131d"), "colchao": "colchao",
     "travesseiro": tecido("#ededed", s=1.5), "colcha": tecido("#a32637", "#751a27"), "manta": tecido("#28282e", "#17171b")})
rec("r_criado", "r_criado", {"corpo": "mesa_carvalho", "luz": neon("#ffc27a", 1.6)}, [(-.2, -.2, .2, .2)])
rec("r_guarda_roupa", "r_guarda_roupa", {"corpo": "mesa_carvalho", "interno": liso("#3a2d24")}, [(-1.0, -.3, 1.0, .32)],
    [vaga("guarda_roupa", (0, .72), 180, "em_pe")])
rec("r_penteadeira", "r_penteadeira", {"corpo": liso("#f4ece0", .3), "assento": tecido("#e8674a", "#c14b33")}, [(-.65, -.26, .65, .26)],
    [vaga("espelho", (0, .62), 180, "espelho")])

# ------------------------------------------------------------------ estar
def u_sofa():
    vs, z0 = [], 1.75
    for i in range(10):
        x = -3.15 + 6.3 * i / 9
        vs.append(vaga("sentar", (x, z0), 180, "sentado", .43, (x if abs(x) < 2.9 else math.copysign(2.7, x), z0 - .8)))
    for lado in (-1, 1):
        for i in range(5):
            z = -1.75 + .68 * i
            vs.append(vaga("sentar", (lado * 3.55, z), 90 if lado < 0 else 270, "sentado", .43, (lado * 2.75, z)))
    return vs
rec("r_sofa_u", "r_sofa_u", {"estofado": tecido("#1f7a78", "#155a59"), "almofada1": tecido("#f2a33a", "#c97d1f"), "almofada2": tecido("#e2513f", "#b33526"),
    "almofada3": tecido("#f3e3c8", "#d8c4a2"), "pe": "metal_preto"},
    [(-4.1, 1.45, 4.1, 2.3), (-4.1, -2.2, -3.25, 1.5), (3.25, -2.2, 4.1, 1.5)], u_sofa())
rec("r_sofa", "r_sofa", {"estofado": tecido("#d9583f", "#a93d29"), "almofada1": tecido("#f3e3c8", "#d8c4a2"), "pe": "metal_preto"}, [(-1.15, -.45, 1.15, .38)],
    [vaga("sentar", (x, .06), 0, "sentado", .43, (x, .8)) for x in (-.7, 0, .7)], larg=2.3)
rec("r_sofa_ext", "r_sofa_ext", {"corpo": "madeira_ripada", "estofado": tecido("#efe5d2", "#d5c7ab"), "almofada1": tecido("#1f9a8f", "#157068")}, [(-1.15, -.45, 1.15, .38)],
    [vaga("sentar", (x, .06), 0, "sentado", .42, (x, .8)) for x in (-.7, 0, .7)], larg=2.3)
rec("r_poltrona", "r_poltrona", {"estofado": tecido("#f2a33a", "#c97d1f"), "pe": "latao_escovado"}, [(-.42, -.42, .42, .36)],
    [vaga("sentar", (0, .05), 0, "sentado", .43, (0, .78))])
rec("r_pufe", "r_pufe", {"estofado": tecido("#c93a6b", "#9c2650")}, [], [vaga("sentar", (0, 0), 0, "sentado", .4, (0, .6))])
rec("r_mesa_centro", "r_mesa_centro", {"tampo": "marmore_travertino", "pe": "latao_escovado"}, [(-.75, -.6, .75, .6)])
rec("r_mesa_canto", "r_mesa_canto", {"tampo": "mesa_carvalho", "pe": "metal_preto"}, [(-.25, -.25, .25, .25)])
rec("r_rack", "r_rack", {"corpo": "nogueira_movel", "luz": neon("#ff7a3c", 2.0)}, [(-2.2, -.22, 2.2, .22)])
rec("r_tapete", "r_tapete", {"tapete": {"p": "carpete", "a": "#c9b08a", "b": "#a78a60", "s": .4, "bump": .2, "v": .5}, "faixa": {"p": "carpete", "a": "#a8462f", "b": "#7f3220", "s": .4, "bump": .2}})
rec("r_planta", "r_planta", {"vaso": "vaso_ceramica"}, [(-.24, -.24, .24, .24)])
rec("r_estante", "r_estante", {"corpo": "nogueira_movel"}, [(-.8, -.18, .8, .18)])
rec("r_quadro", "r_quadro", {"moldura": "moldura_preta"})
rec("r_espelho_corpo", "r_espelho_corpo", {"moldura": "latao_escovado"}, [], [vaga("espelho", (0, .7), 180, "espelho")], larg=.8, alt=1.9)
rec("r_espelho_parede", "r_espelho_parede", {"moldura": "metal_preto"}, [], [], larg=5.0, alt=2.0)
rec("r_vidro_camera", "r_vidro_camera", {"moldura": "metal_preto"}, larg=2.2)
rec("r_neon", "r_neon", {"luz": neon("#ff4f7b")}, texto="")

# ------------------------------------------------------------------ cozinha e jantar
rec("r_geladeira", "r_geladeira", {"corpo": "inox"}, [(-.48, -.36, .48, .36)], [vaga("geladeira", (0, .8), 180, "em_pe")])
rec("r_torre_forno", "r_torre_forno", {"corpo": liso("#1f5a55", .35), "vidro": "vidro_escuro"}, [(-.34, -.34, .34, .34)])
rec("r_bancada_fogao", "r_bancada_fogao", {"corpo": liso("#1f5a55", .35), "pedra": "marmore_travertino", "metal": "inox", "aereo": "mesa_carvalho"}, [(-1.9, -.32, 1.9, .33)],
    [vaga("cozinhar", (-.55, .68), 180, "cozinhar"), vaga("cozinhar", (.45, .68), 180, "cozinhar")])
rec("r_bancada_pia", "r_bancada_pia", {"corpo": liso("#1f5a55", .35), "pedra": "marmore_travertino", "metal": "inox"}, [(-2.4, -.32, 2.4, .33)],
    [vaga("louca", (-.55, .68), 180, "lavar_louca"), vaga("louca", (.55, .68), 180, "lavar_louca")])
rec("r_ilha", "r_ilha", {"corpo": "ripado_madeira", "pedra": "marmore_travertino", "assento": "couro_caramelo", "pe": "latao_escovado"}, [(-1.5, -.5, 1.5, .5)],
    [vaga("cozinhar", (-.75, -.86), 0, "cozinhar"), vaga("cozinhar", (.75, -.86), 0, "cozinhar")] +
    [vaga("sentar", (x, .82), 180, "sentado", .68, (x, 1.3)) for x in (-1.05, -.35, .35, 1.05)])
def mesa16():
    vs = []
    for i in range(7):
        x = -2.16 + .72 * i
        vs.append(vaga("comer", (x, .82), 180, "sentado", .46, (x, 1.3)))
        vs.append(vaga("comer", (x, -.82), 0, "sentado", .46, (x, -1.3)))
    vs.append(vaga("comer", (2.95, 0), 270, "sentado", .46, (3.45, 0)))
    vs.append(vaga("comer", (-2.95, 0), 90, "sentado", .46, (-3.45, 0)))
    return vs
rec("r_mesa_jantar", "r_mesa_jantar", {"tampo": "mesa_carvalho", "pe": "metal_preto", "cadeira": tecido("#d9583f", "#a93d29"), "cadeira2": tecido("#e9d9bb", "#cdb98f")},
    [(-2.6, -.6, 2.6, .6)], mesa16())
rec("r_aparador", "r_aparador", {"corpo": "nogueira_movel"}, [(-1.1, -.24, 1.1, .24)], [vaga("cafe", (-.4, .66), 180, "em_pe"), vaga("cafe", (.4, .66), 180, "em_pe")])
rec("r_pendente", "r_pendente", {"corpo": "latao_escovado", "luz": neon("#ffcf90", 3.0)}, larg=0, alt=1.75)

# ------------------------------------------------------------------ banheiro, serviço, despensa
rec("r_box", "r_box", {"piso": "porcelanato_banheiro", "metal": "latao_escovado"}, [(-.58, -.58, -.52, .58), (.52, -.58, .58, .58)],
    [vaga("banho", (0, -.05), 0, "banho", None, (0, .95))])
rec("r_cabine_vaso", "r_cabine_vaso", {"divisoria": liso("#1d6f78", .35), "loucas": "porcelana", "metal": "inox"}, [(-.66, -.8, -.6, .75), (.6, -.8, .66, .75)],
    [vaga("vaso", (0, -.32), 0, "sentado", .42, (0, 1.1))])
rec("r_pias", "r_pias", {"corpo": "mesa_carvalho", "pedra": "marmore_travertino", "loucas": "porcelana", "metal": "latao_escovado"}, [(-1.65, -.3, 1.65, .28)],
    [vaga("pia", (x, .64), 180, "escovar") for x in (-1.05, 0, 1.05)])
rec("r_toalheiro", "r_toalheiro", {"corpo": "mesa_carvalho"}, [(-.6, -.2, .6, .2)])
rec("r_banco", "r_banco", {"assento": "madeira_ripada", "pe": "metal_preto"}, [(-.7, -.2, .7, .18)],
    [vaga("sentar", (x, .02), 0, "sentado", .45, (x, .7)) for x in (-.35, .35)])
rec("r_lavadora", "r_lavadora", {"corpo": liso("#eef0f0", .3), "vidro": "vidro_escuro"}, [(-.32, -.32, .32, .32)], [vaga("lavar_roupa", (0, .74), 180, "lavar_roupa")])
rec("r_tanque", "r_tanque", {"loucas": "porcelana", "metal": "inox", "corpo": "madeira_branca"}, [(-.5, -.3, .5, .3)], [vaga("lavar_roupa", (0, .7), 180, "lavar_roupa")])
rec("r_ducha", "r_ducha", {"deck": "madeira_ripada", "metal": "latao_escovado"}, [(-1.4, -.62, 1.4, -.42)],
    [vaga("ducha", (x, z), 0, "banho", None, (x, 1.75)) for x, z in ((-.88, .1), (0, .1), (.88, .1), (.1, .98))], larg=2.8)
rec("r_varal", "r_varal", {"metal": "aluminio"}, [(-.8, -.3, .8, .3)])
rec("r_prateleira", "r_prateleira", {"corpo": "mesa_carvalho", "metal": "metal_preto"}, [(-1.0, -.25, 1.0, .25)], [vaga("despensa", (0, .7), 180, "em_pe")])
rec("r_limpeza", "r_limpeza", {"balde": liso("#f2b13a", .4), "cabo": "mesa_carvalho"}, [], [vaga("limpar", (.55, .55), 200, "limpar")])

# ------------------------------------------------------------------ confessionário
rec("r_trono", "r_trono", {"estofado": {"p": "couro", "a": "#a3242f", "r": .4}, "pe": "latao_escovado"}, [(-.55, -.5, .55, .42)],
    [vaga("confessar", (0, .06), 0, "sentado", .46, (0, .9))])
rec("r_cenario_conf", "r_cenario_conf", {"cortina": tecido("#5a0f2a", "#3b081a"), "luz": neon("#ff3b63", 3.0)})
rec("r_camera_estudio", "r_camera_estudio", {"corpo": "metal_preto"}, [(-.3, -.3, .3, .3)])

# ------------------------------------------------------------------ academia
rec("r_esteira", "r_esteira", {"corpo": "metal_preto", "lona": "piso_borracha", "cor": liso("#f25c3a", .35)}, [(-.42, -.95, .42, .95)],
    [vaga("esteira", (0, -.12), 0, "esteira", .17, (0, -1.3))])
rec("r_bicicleta", "r_bicicleta", {"corpo": "metal_preto", "cor": liso("#f25c3a", .35)}, [(-.28, -.6, .28, .6)], [vaga("treinar", (0, -.27), 0, "bicicleta", .97, (0, -.95))])
rec("r_banco_supino", "r_banco_supino", {"corpo": "metal_preto", "estofado": "couro_preto", "peso": "metal_grafite"}, [(-.75, -.75, .75, .65)], [vaga("treinar", (0, 1.1), 180, "treinar")])
rec("r_halteres", "r_halteres", {"corpo": "metal_preto", "peso": "metal_grafite", "cor": liso("#f25c3a", .35)}, [(-.9, -.28, .9, .28)],
    [vaga("treinar", (-.5, .85), 0, "treinar"), vaga("treinar", (.5, .85), 0, "treinar")])
rec("r_colchonete", "r_colchonete", {"tapete": liso("#7a3fa0", .8)}, [], [vaga("treinar", (0, 0), 0, "abdominal", .05, (0, 0))])
rec("r_saco", "r_saco", {"corpo": "couro_preto", "metal": "metal_preto"}, [(-.35, -.35, .35, .35)], [vaga("treinar", (0, .66), 180, "saco")])

# ------------------------------------------------------------------ varanda e jardim
rec("r_sinuca", "sinuca", {"pano": {"p": "tecido", "a": "#7a1f3a", "b": "#5c152a", "s": .3, "bump": .2, "v": .5}, "corpo": "nogueira_movel"}, [(-1.3, -.72, 1.3, .72)],
    [vaga("sinuca", (-1.7, 0), 90, "em_pe"), vaga("sinuca", (1.7, 0), 270, "em_pe")])
rec("r_mesa_jogo", "r_mesa_jogo", {"tampo": "pano_feltro_sinuca", "borda": "nogueira_movel", "pe": "metal_preto", "cadeira": "couro_caramelo"}, [(-.55, -.55, .55, .55)],
    [vaga("jogo", (0, .85), 180, "jogar_cartas", .46, (.0, 1.25)), vaga("jogo", (0, -.85), 0, "jogar_cartas", .46, (0, -1.25)),
     vaga("jogo", (.85, 0), 270, "jogar_cartas", .46, (1.3, 0)), vaga("jogo", (-.85, 0), 90, "jogar_cartas", .46, (-1.3, 0))])
rec("r_rede", "r_rede", {"poste": "tronco", "pano": tecido("#f2a33a", "#1f7a78")}, [(-1.55, -.12, -1.3, .12), (1.3, -.12, 1.55, .12), (-1.2, -.3, 1.2, .3)],
    [vaga("sentar", (0, 0), 0, "relaxar", .5, (0, .75))])
def fogueira():
    vs = []
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        x, z = math.sin(a) * 1.45, math.cos(a) * 1.45
        vs.append(vaga("sentar", (x, z), (i * 45 + 22.5 + 180) % 360, "sentado", .42, (x * .64, z * .64)))
    return vs
rec("r_fogueira", "r_fogueira", {"pedra": "soco_pedra", "madeira": "madeira_ripada", "estofado": tecido("#1f9a8f", "#157068")}, [(-.42, -.42, .42, .42)], fogueira())
# o anel de bancos tem dois vãos (leste e oeste); bloqueia só os arcos norte e sul
M["r_fogueira"]["bloqueia"] += [[-1.05, 1.15, 1.05, 1.75], [-1.05, -1.75, 1.05, -1.15]]
rec("r_espreguicadeira", "r_espreguicadeira", {"corpo": "madeira_ripada", "estofado": tecido("#f6efe0", "#dccfb4"), "toalha": tecido("#e4573d", "#f6e7c8")}, [(-.36, -1.0, .36, .98)],
    [vaga("sol", (0, .0), 0, "sol", .38, (.0, 1.35))])
rec("r_guarda_sol", "r_guarda_sol", {"pano": tecido("#e4573d", "#c23f27"), "pe": "mesa_carvalho"}, [(-.2, -.2, .2, .2)])
LP, CP = 9.5, 5.2
def piscina():
    vs = []
    for i, x in enumerate((-3.6, -1.2, 1.2, 3.6)):
        vs.append(vaga("nadar", (x, -1.1), 90, "nadar" if i % 2 else "boiar", -.12, (x, -CP / 2 - .45)))
        vs.append(vaga("nadar", (x, 1.1), 270, "boiar" if i % 2 else "nadar", -.12, (x, CP / 2 + .45)))
    for x in (-2.4, 0, 2.4):
        vs.append(vaga("piscina_borda", (x, -CP / 2 - .06), 0, "sentado_borda", .03, (x, -CP / 2 - .5)))
        vs.append(vaga("piscina_borda", (x, CP / 2 + .06), 180, "sentado_borda", .03, (x, CP / 2 + .5)))
    return vs
rec("r_piscina", "r_piscina", {"borda": "marmore_travertino", "azulejo": "pastilha_azul", "metal": "inox"}, [(-LP / 2, -CP / 2, LP / 2, CP / 2)], piscina(), tam=[LP, CP])
rec("r_palmeira", "r_palmeira", {"tronco": "tronco_palmeira"}, [(-.2, -.2, .2, .2)])
rec("r_arvore", "r_arvore", {"tronco": "tronco"}, [(-.22, -.22, .22, .22)])
rec("r_arbusto", "r_arbusto", {}, [(-.35, -.3, .35, .3)])
rec("r_canteiro", "r_canteiro", {"borda": "madeira_ripada", "terra": "terra_vaso_escura"}, [(-1.2, -.3, 1.2, .3)], larg=2.4)
rec("r_holofote", "r_holofote", {"corpo": "metal_preto"}, [(-.16, -.16, .16, .16)])
rec("r_poste_jardim", "r_poste_jardim", {"corpo": "metal_preto", "luz": neon("#ffcf90", 3.0)}, [(-.08, -.08, .08, .08)])

# ------------------------------------------------------------------ festas
def pista():
    vs = []
    for i in range(6):
        for j in range(5):
            x = -3.1 + 1.24 * i + (.22 if j % 2 else -.22)
            z = -2.6 + 1.3 * j
            vs.append(vaga("dancar", (x, z), (i * 67 + j * 113) % 360, "dancar"))
    return vs
rec("r_pista", "r_pista", {"borda": "metal_preto"}, [], pista(), tam=[8.2, 7.0])
rec("r_trelica", "r_trelica", {"metal": "aluminio"}, [(-4.62, -4.12, -4.28, -3.78), (4.28, -4.12, 4.62, -3.78), (-4.62, 3.78, -4.28, 4.12), (4.28, 3.78, 4.62, 4.12)], tam=[8.9, 7.9])
rec("r_dj", "r_dj", {"corpo": "metal_preto", "luz": neon("#29e0ff", 2.6), "palco": "piso_borracha"}, [(-1.0, -.35, 1.0, .5), (-2.35, -.45, -1.35, .55), (1.35, -.45, 2.35, .55)],
    [vaga("dj", (0, -.72), 0, "dj", None, (0, -1.05))])
rec("r_bar", "r_bar", {"corpo": "ripado_madeira", "pedra": "pedra_bancada", "luz": neon("#ff4fd0", 2.6), "assento": "couro_caramelo", "pe": "latao_escovado"},
    [(-2.4, -.35, 2.4, .35), (-2.4, -1.5, 2.4, -1.2)],
    [vaga("bar", (x, .72), 180, "sentado", .72, (x, 1.2)) for x in (-1.5, -.5, .5, 1.5)] + [vaga("bar_servir", (0, -.75), 0, "em_pe", None, (0, -.75))])

# ------------------------------------------------------------------ provas
rec("r_prova_posto", "r_prova_posto", {"base": "metal_preto", "luz": neon("#ffb02e", 2.4)}, [], [vaga("prova", (0, 0), 0, "em_pe", .06)])
rec("r_prova_portal", "r_prova_portal", {"metal": "aluminio", "painel": liso("#e4573d", .4), "luz": neon("#ffb02e", 2.6)}, [(-4.6, -.45, -4.1, .45), (4.1, -.45, 4.6, .45)])
rec("r_prova_led", "r_prova_led", {"metal": "metal_preto"}, [(-3.0, -.3, 3.0, .3)])
rec("r_prova_blocos", "r_prova_blocos", {"a": liso("#f2a33a", .4), "b": liso("#1f9a8f", .4), "c": liso("#c93a6b", .4)}, [(-.8, -.5, .8, .5)])
rec("r_pulpito", "r_pulpito", {"corpo": "metal_preto", "luz": neon("#ffb02e", 2.4)}, [(-.35, -.25, .35, .25)])

# ------------------------------------------------------------------ rodas de conversa (sem desenho)
for n, raio in ((2, .5), (3, .6), (4, .7), (5, .8)):
    rec("r_roda%d" % n, "r_nada", {}, [], [vaga("conversar", (math.sin(2 * math.pi * k / n) * raio, math.cos(2 * math.pi * k / n) * raio), (360 * k / n + 180) % 360, "conversar") for k in range(n)])

# ================================================================== planta
W, D = 44, 36
def linha(*blocos):
    s = "".join(c * n for c, n in blocos)
    assert len(s) == W, (len(s), s)
    return s
planta = [linha(("A", 10), ("B", 10), ("W", 8), ("L", 7), ("X", 5), ("C", 4))] * 7
planta += [linha(("H", 44))] * 2
planta += [linha(("D", 5), ("K", 8), ("J", 8), ("S", 15), ("M", 8))] * 4
planta += [linha(("V", 5), ("K", 8), ("J", 8), ("S", 15), ("M", 8))] * 5
planta += [linha(("G", 5), ("E", 31), ("G", 8))] * 3
planta += [linha(("F", 14), ("G", 17), ("R", 13))] * 4
planta += [linha(("F", 14), ("G", 2), ("P", 15), ("R", 13))] * 9
planta += [linha(("F", 14), ("G", 17), ("R", 13))] * 2
assert len(planta) == D

salas = {
    "S": {"nome": "Sala", "piso": {"p": "madeira", "a": "#b98a5a", "b": "#8a5f38", "s": 1.4, "r": .36, "bump": .18, "v": .6}, "parede": {"p": "reboco", "a": "#e9d3b0", "s": .6, "bump": .3}, "luz": "#ffdcb0"},
    "K": {"nome": "Cozinha", "piso": {"p": "ladrilho_hidraulico", "a": "#d6c4a0", "b": "#256560", "s": .4, "r": .4}, "parede": {"p": "reboco", "a": "#e8c98f", "s": .6, "bump": .3}, "luz": "#ffe6c4"},
    "J": {"nome": "Sala de jantar", "piso": {"p": "madeira", "a": "#b98a5a", "b": "#8a5f38", "s": 1.4, "r": .36, "bump": .18, "v": .6}, "parede": {"p": "reboco", "a": "#cf6a48", "s": .6, "bump": .3}, "luz": "#ffd6a4"},
    "A": {"nome": "Quarto Areia", "piso": {"p": "madeira", "a": "#d2ad7e", "b": "#a37d50", "s": 1.2, "r": .42, "bump": .18, "v": .6}, "parede": {"p": "reboco", "a": "#eeb98a", "s": .6, "bump": .3}, "luz": "#ffd2a0", "tema": "areia"},
    "B": {"nome": "Quarto Mata", "piso": {"p": "madeira", "a": "#8b6039", "b": "#5b3b20", "s": 1.2, "r": .42, "bump": .18, "v": .6}, "parede": {"p": "reboco", "a": "#4f8a63", "s": .6, "bump": .3}, "luz": "#ffe0b0", "tema": "mata"},
    "L": {"nome": "Quarto do líder", "piso": {"p": "carpete", "a": "#4c2a50", "b": "#38203c", "s": .4, "bump": .2, "v": .5}, "parede": {"p": "reboco", "a": "#7c3f73", "s": .6, "bump": .3}, "luz": "#ffcf98"},
    "W": {"nome": "Banheiro", "piso": {"p": "ceramica", "a": "#e9e2d4", "b": "#bdb4a4", "s": .6, "r": .24, "bump": .13, "v": .35}, "parede": {"p": "ceramica", "a": "#4fa3a5", "b": "#e4ece8", "s": .15, "r": .2, "bump": .2}, "luz": "#fff0da"},
    "C": {"nome": "Confessionário", "piso": {"p": "carpete", "a": "#33101c", "b": "#240a13", "s": .4, "bump": .2, "v": .5}, "parede": {"p": "tecido", "a": "#6b1730", "b": "#4d0f22", "s": .5, "bump": .3}, "luz": "#ffc7a8"},
    "D": {"nome": "Despensa", "piso": {"p": "ceramica", "a": "#d9c8a8", "b": "#a99772", "s": .4, "r": .4}, "parede": {"p": "ceramica", "a": "#f3ecdc", "b": "#c9bfa9", "s": .15, "r": .25}, "luz": "#fff0d8"},
    "V": {"nome": "Área de serviço", "piso": {"p": "ceramica", "a": "#d9c8a8", "b": "#a99772", "s": .4, "r": .4}, "parede": {"p": "ceramica", "a": "#8fc4c9", "b": "#e8efec", "s": .15, "r": .25}, "luz": "#fff4e4"},
    "G": {"nome": "Jardim", "piso": "grama_aparada", "parede": {"p": "reboco", "a": "#f0e4cf", "s": .6, "bump": .5}, "luz": "#ffdca8", "ext": True},
    "P": {"nome": "Piscina", "piso": {"p": "madeira", "a": "#b98d62", "b": "#7f5b3b", "s": 1.0, "r": .6, "bump": .5}, "parede": {"p": "reboco", "a": "#f0e4cf", "s": .6, "bump": .5}, "luz": "#ffe0b4", "ext": True},
    "M": {"nome": "Academia", "piso": {"p": "cimento", "a": "#34363c", "r": .8, "v": 1.3}, "parede": {"p": "reboco", "a": "#e8e2d6", "s": .6, "bump": .3}, "luz": "#fff3e2"},
    "F": {"nome": "Área de festas", "piso": {"p": "cimento", "a": "#5b5561", "r": .45, "v": 1.2}, "parede": {"p": "reboco", "a": "#3a2a52", "s": .6, "bump": .5}, "luz": "#ffc6e0", "ext": True},
    "R": {"nome": "Área de provas", "piso": {"p": "cimento", "a": "#2f6f8a", "r": .6, "v": 1.2}, "parede": {"p": "reboco", "a": "#25435a", "s": .6, "bump": .5}, "luz": "#fff6e4", "ext": True},
    "X": {"nome": "Quarto secreto", "piso": {"p": "carpete", "a": "#2a2a30", "b": "#1d1d22", "s": .4, "bump": .2, "v": .5}, "parede": {"p": "reboco", "a": "#8f2433", "s": .6, "bump": .3}, "luz": "#ffcfb0"},
    "H": {"nome": "Corredor", "piso": {"p": "madeira", "a": "#b98a5a", "b": "#8a5f38", "s": 1.4, "r": .36, "bump": .18, "v": .6}, "parede": {"p": "reboco", "a": "#1f5f66", "s": .6, "bump": .3}, "luz": "#ffd9a8"},
    "E": {"nome": "Varanda", "piso": {"p": "ceramica", "a": "#cdb592", "b": "#97805f", "s": .8, "r": .5, "v": .5}, "parede": {"p": "reboco", "a": "#e9d3b0", "s": .6, "bump": .4}, "luz": "#ffd8a6", "ext": True},
}
portas = [
    {"c": [43, 7], "lado": "l", "larg": 2, "entrada": True},
    {"c": [8, 6], "lado": "s"}, {"c": [11, 6], "lado": "s"}, {"c": [24, 6], "lado": "s"}, {"c": [31, 6], "lado": "s"},
    {"c": [37, 6], "lado": "s"}, {"c": [41, 6], "lado": "s"},
    {"c": [22, 9], "lado": "n", "larg": 3, "vao": True}, {"c": [33, 9], "lado": "n", "larg": 2, "vao": True}, {"c": [11, 9], "lado": "n", "larg": 1, "vao": True},
    {"c": [4, 10], "lado": "l"}, {"c": [4, 15], "lado": "l"}, {"c": [2, 17], "lado": "s"},
    {"c": [16, 17], "lado": "s", "larg": 2}, {"c": [24, 17], "lado": "s", "larg": 3}, {"c": [32, 17], "lado": "s", "larg": 2},
    {"c": [35, 14], "lado": "l", "larg": 2}, {"c": [39, 17], "lado": "s", "larg": 2},
    {"c": [30, 22], "lado": "l", "larg": 2, "vao": True},
]

mv, cont = [], {}
def por(m, x, z, r=0, id="", mat=None, **k):
    d = {"m": m, "p": [round(x, 3), round(z, 3)], "r": r}
    if id: d["id"] = id
    if mat: d["mat"] = mat
    d.update(k); mv.append(d)
def roda(n, x, z, r=0):
    l = planta[int(z)][int(x)]
    cont[l] = cont.get(l, 0) + 1
    por("r_roda%d" % n, x, z, r, "roda_%s%d" % (l, cont[l]))

# --- quartos
FAIXA = [1.44, 3.38, 4.99, 6.60, 8.54]
CORES_A = [("#e8674a", "#f4c25b"), ("#f2b84b", "#e4573d"), ("#e58c6b", "#f6e4c4"), ("#c9524a", "#f2b84b"), ("#f0a45c", "#8f3a2c")]
CORES_B = [("#3f8f62", "#f2d27a"), ("#8fb651", "#2f5f45"), ("#2f7f78", "#e9e2b8"), ("#d9b94a", "#2f6b4a"), ("#5aa37a", "#f0e6c8")]
def quarto(x0, esp, cores, base):
    """esp: espelha em x (porta do outro lado)."""
    fx = (lambda x: x0 + 10 - x) if esp else (lambda x: x0 + x)
    k = 0
    def cor(i): a, b = cores[i % 5]; return {**base, "colcha": tecido(a), "manta": tecido(b)}
    for i, x in enumerate(FAIXA):
        por("r_cama_casal" if i in (0, 4) else "r_cama_solteiro", fx(x), 1.2, 0, "cama_%s%d" % (base["_l"], k), cor(k)); k += 1
    for i, x in enumerate((1.44, 3.38, 4.99, 6.5)):
        por("r_cama_casal" if i == 0 else "r_cama_solteiro", fx(x), 5.8, 180, "cama_%s%d" % (base["_l"], k), cor(k)); k += 1
    for x in (2.575, 4.185, 5.795, 7.4): por("r_criado", fx(x), .35, 0)
    for x in (2.575, 4.185, 5.76): por("r_criado", fx(x), 6.65, 180)
    por("r_guarda_roupa", fx(9.62), 3.5, 90 if esp else 270)
    por("r_penteadeira", fx(.36), 3.5, 270 if esp else 90)
    por("r_tapete", fx(4.8), 3.5, 0, tam=[5.0, 1.5], mat={"tapete": {"p": "carpete", "a": "#ecd2a4" if not esp else "#c5cf98", "b": "#caa66c" if not esp else "#93a565", "s": .4, "bump": .2, "v": .5},
                                                             "faixa": {"p": "carpete", "a": "#d9583f" if not esp else "#2f6b4a", "b": "#b03f29" if not esp else "#1d4a33", "s": .4, "bump": .2}})
    por("r_pufe", fx(3.2), 3.2, 0); por("r_pufe", fx(6.6), 3.7, 180)
    roda(3, fx(4.9), 3.5)
quarto(0, False, CORES_A, {**AREIA, "_l": "a"})
quarto(10, True, CORES_B, {**MATA, "_l": "b"})
por("r_neon", 5, .08, 0, texto="AREIA", y=2.25, mat={"luz": neon("#ff9a4d")})
por("r_neon", 15, .08, 0, texto="MATA", y=2.25, mat={"luz": neon("#7dff8a")})
por("r_vidro_camera", 9.3, 6.93, 180, larg=1.0) if False else None

# --- banheiro
for x in (20.7, 21.95, 23.2): por("r_box", x, .68)
for x in (25.95, 27.27): por("r_cabine_vaso", x, .9)
por("r_pias", 20.38, 4.35, 90)
por("r_espelho_corpo", 27.93, 3.3, 270); por("r_espelho_corpo", 27.93, 4.8, 270)
por("r_toalheiro", 22.6, 6.72, 180); por("r_banco", 26.6, 6.7, 180)
por("r_planta", 27.6, 6.6); por("r_limpeza", 20.4, 6.5)
roda(3, 24.4, 3.7)

# --- líder
por("r_cama_lider", 31.5, 1.2, 0, "cama_lider")
por("r_criado", 30.2, .4); por("r_criado", 32.8, .4)
por("r_tapete", 31.5, 2.9, 0, tam=[4.2, 2.6], mat={"tapete": {"p": "carpete", "a": "#d9b26a", "b": "#b58a40", "s": .4, "bump": .2}, "faixa": {"p": "carpete", "a": "#3d1335", "b": "#2a0c25", "s": .4}})
por("r_penteadeira", 28.36, 3.9, 90, mat={"corpo": "nogueira_movel", "assento": tecido("#c99a3c")})
por("r_poltrona", 34.4, 3.0, 270, mat={"estofado": tecido("#c99a3c", "#9b7224")}); por("r_poltrona", 34.4, 5.0, 270, mat={"estofado": tecido("#c99a3c", "#9b7224")})
por("r_mesa_canto", 34.5, 4.0)
por("frigobar", 28.4, 6.55, 90); por("r_planta", 34.6, 6.5); por("r_planta", 28.5, .5)
por("r_neon", 31.5, .08, 0, texto="LÍDER", y=2.3, mat={"luz": neon("#ffd15a")})
roda(2, 31.2, 4.7)

# --- secreto
por("r_cama_secreta", 36.0, 1.2, 0, "cama_x0"); por("r_cama_secreta", 39.0, 1.2, 0, "cama_x1")
por("r_criado", 37.0, .35); por("r_criado", 38.0, .35)
por("r_poltrona", 35.6, 4.4, 90, mat={"estofado": tecido("#a32637")}); por("r_poltrona", 35.6, 5.6, 90, mat={"estofado": tecido("#a32637")})
por("r_tv", 39.93, 4.8, 270); por("r_mesa_canto", 39.6, 3.2); por("r_planta", 39.6, 6.5)
por("r_neon", 37.5, .08, 0, texto="?", y=2.3, mat={"luz": neon("#ff4050")})
roda(2, 37.6, 4.4)

# --- confessionário
por("r_cenario_conf", 42, .12); por("r_trono", 42, 1.9, 0, "confessionario")
por("r_camera_estudio", 43.3, 5.9, 188); por("r_planta", 43.5, .7); por("r_planta", 40.5, .7)
por("r_tapete", 42, 2.2, 0, tam=[2.8, 2.2], mat={"tapete": {"p": "carpete", "a": "#c99a3c", "b": "#a87d2a", "s": .4, "bump": .2}, "faixa": {"p": "carpete", "a": "#33101c", "b": "#240a13", "s": .4}})
roda(2, 41.7, 4.4, 90)

# --- corredor
for x, r in ((3.5, 0), (15.5, 90), (28, 90), (40, 90)): roda(2, x, 8.0, 90)
roda(3, 20.6, 8.0)
for x in (6.0, 13.6, 19.2, 26.5, 35.6): por("r_quadro", x, 7.08, 0, larg=1.3, alt=.95)
por("r_planta", .45, 7.45); por("r_planta", 30.2, 7.4)

# --- despensa e serviço
por("r_prateleira", 1.5, 9.35, 0); por("r_prateleira", 3.7, 9.35, 0) ; por("r_prateleira", .35, 11.4, 90); por("r_prateleira", 2.6, 12.65, 180)
roda(2, 2.6, 11.0, 90)
por("r_lavadora", .75, 13.42); por("r_lavadora", 1.5, 13.42); por("r_lavadora", 2.25, 13.42); por("r_tanque", 3.6, 13.4)
por("r_varal", .5, 16.0, 90); por("r_limpeza", 4.5, 17.3, 180)
roda(2, 2.6, 16.2, 90)

# --- cozinha
por("r_geladeira", 5.6, 9.44); por("r_torre_forno", 6.42, 9.42); por("r_bancada_fogao", 8.75, 9.41)
por("r_ilha", 9.2, 13.4, 0, "ilha"); por("r_bancada_pia", 8.6, 17.58, 180, "pia_cozinha")
por("r_pendente", 8.4, 13.4); por("r_pendente", 9.2, 13.4); por("r_pendente", 10.0, 13.4)
por("r_estante", 5.28, 13.4, 90); por("r_planta", 12.4, 17.5); por("r_limpeza", 12.4, 9.5, 270)
roda(3, 6.6, 12.0); roda(4, 11.9, 11.3); roda(3, 11.7, 16.2)

# --- jantar
por("r_mesa_jantar", 17, 13.3, 90, "mesa_jantar")
for z in (11.7, 13.3, 14.9): por("r_pendente", 17, z, alt=1.85, larg=1)
por("r_tapete", 17, 13.3, 0, tam=[3.8, 6.8], mat={"tapete": {"p": "carpete", "a": "#e6d3ac", "b": "#c4a878", "s": .4, "bump": .2}, "faixa": {"p": "carpete", "a": "#1f5f66", "b": "#164449", "s": .4}})
por("r_aparador", 19.3, 9.32); por("r_quadro", 19.3, 9.08, 0, larg=1.9, alt=1.0); por("r_planta", 13.5, 9.5); por("r_planta", 20.4, 17.5)
roda(4, 14.0, 16.9); roda(3, 14.2, 11.6)

# --- sala
por("r_telao", 28.5, 9.1, 0, "telao") ; por("r_rack", 28.5, 9.34)
por("r_sofa_u", 28.5, 14.35, 0, "sofa_grande"); por("r_mesa_centro", 28.5, 13.6)
por("r_tapete", 28.5, 13.6, 0, tam=[6.4, 4.4], mat={"tapete": {"p": "carpete", "a": "#efe0c2", "b": "#cdb588", "s": .4, "bump": .25}, "faixa": {"p": "carpete", "a": "#e2513f", "b": "#b33526", "s": .4}})
por("r_pufe", 26.2, 11.5, 180, mat={"estofado": tecido("#c93a6b", "#9c2650")}); por("r_pufe", 30.8, 11.5, 180, mat={"estofado": tecido("#f2a33a", "#c97d1f")})
por("r_poltrona", 22.0, 16.9, 135); por("r_poltrona", 34.9, 12.0, 270); por("r_mesa_canto", 35.4, 11.1)
por("r_estante", 35.72, 16.95, 270) if False else None
por("r_planta", 21.5, 9.5); por("r_planta", 35.5, 9.5); por("r_planta", 35.4, 17.4); por("r_planta", 25.6, 9.45); por("r_planta", 31.4, 9.45)
por("r_limpeza", 22.6, 17.4, 90)
roda(5, 22.7, 12.3); roda(4, 34.2, 16.6); roda(3, 24.0, 10.4); roda(2, 33.6, 10.6)

# --- academia
por("r_esteira", 37.2, 10.6); por("r_esteira", 38.4, 10.6); por("r_bicicleta", 39.6, 10.3); por("r_bicicleta", 40.6, 10.3)
por("r_banco_supino", 43.0, 13.0, 270); por("r_halteres", 43.6, 16.3, 270)
por("r_saco", 42.6, 10.5); por("r_colchonete", 38.0, 16.3, 90); por("r_colchonete", 38.0, 13.0, 90) if False else None
por("r_colchonete", 41.0, 14.6, 90); por("r_espelho_parede", 43.93, 14.5, 270, larg=6.0)
por("r_banco", 36.45, 12.4, 90)
roda(3, 39.0, 13.2)

# --- varanda
por("r_sinuca", 8.6, 19.5); por("r_mesa_jogo", 13.4, 19.5, 0, "mesa_jogo")
por("r_sofa", 20.6, 18.62, 0, mat={"estofado": tecido("#1f7a78", "#155a59")}); por("r_sofa", 29.6, 18.62, 0)
por("r_mesa_canto", 22.1, 18.55); por("r_mesa_canto", 28.1, 18.55); por("r_planta", 18.7, 18.5); por("r_planta", 31.2, 18.5); por("r_planta", 35.5, 18.5)
roda(4, 18.0, 19.9); roda(5, 25.4, 19.7); roda(3, 32.6, 19.8)

# --- jardim
por("r_ducha", 39.2, 18.75); por("r_varal", 1.0, 19.6, 90); por("r_canteiro", 2.8, 20.6, 180); por("r_limpeza", 4.3, 18.7, 180)
por("r_canteiro", 41.0, 20.6, 180); por("r_banco", 43.6, 19.5, 270); por("r_arvore", 37.0, 20.2); por("r_canteiro", 37.8, 18.35, 0) if False else None
por("r_fogueira", 22.5, 23.0, 0, "fogueira")
por("r_rede", 16.6, 22.2, 0); por("r_rede", 28.3, 23.9, 0, mat={"poste": "tronco", "pano": tecido("#e2513f", "#f3e3c8")})
por("r_palmeira", 14.6, 21.7); por("r_palmeira", 30.4, 24.6); por("r_palmeira", 14.7, 27.0); por("r_palmeira", 14.7, 31.0)
por("r_palmeira", 17.0, 35.2); por("r_palmeira", 27.5, 35.2); por("r_arvore", 22.3, 35.1); por("r_arvore", 30.2, 35.2); por("r_palmeira", 43.3, 20.4) if False else None
for x in (15.0, 19.4, 24.8): por("r_arbusto", x, 35.4)
for x, z in ((15.6, 24.6), (19.6, 24.6), (26.0, 21.4), (15.6, 34.4), (28.9, 34.5)): por("r_poste_jardim", x, z)
roda(4, 19.6, 22.4); roda(3, 25.7, 23.3); roda(2, 41.5, 19.3, 90); roda(3, 20.6, 34.6) if False else None

# --- piscina
por("r_piscina", 22.35, 29.4, 0, "piscina")
for i in range(6): por("r_espreguicadeira", 29.75, 25.9 + 1.42 * i, 270, mat={"corpo": "madeira_ripada", "estofado": tecido("#f6efe0", "#dccfb4"), "toalha": tecido(["#e4573d", "#1f9a8f", "#f2a33a"][i % 3])})
for z in (26.6, 29.45, 32.3): por("r_guarda_sol", 30.55, z)
roda(3, 18.2, 33.1); roda(2, 26.4, 33.2, 90); roda(2, 24.0, 25.9, 90)

# --- festas
por("r_pista", 7.6, 28.2, 0, "pista"); por("r_trelica", 7.6, 28.2); por("r_dj", 1.75, 28.2, 90, "dj")
por("r_bar", 7.6, 34.35, 180, "bar")
por("r_sofa", 3.0, 22.0, 0, mat={"estofado": tecido("#7a3fd0", "#55289c"), "almofada1": tecido("#ff4fa0")}); por("r_sofa", 10.6, 22.0, 0, mat={"estofado": tecido("#d03f8a", "#9c2665"), "almofada1": tecido("#29c0e0")})
for x, z, c in ((5.3, 22.6, "#29c0e0"), (6.4, 21.9, "#ff4fa0"), (8.2, 22.4, "#f2b13a"), (12.9, 26.0, "#7a3fd0"), (13.0, 30.4, "#29c0e0")): por("r_pufe", x, z, 0, mat={"estofado": tecido(c)})
por("r_planta", .6, 21.6); por("r_planta", 13.3, 35.3); por("r_planta", .7, 35.2)
por("r_neon", .1, 24.5, 90, texto="FESTA", y=2.6, mat={"luz": neon("#ff4fd0")})
roda(4, 12.9, 28.3); roda(3, 2.2, 32.6)

# --- provas
n = 0
for j in range(5):
    for i in range(6):
        por("r_prova_posto", 33.0 + 1.8 * i, 25.4 + 1.9 * j, 180, "posto%d" % n); n += 1
por("r_prova_portal", 37.5, 23.8, 0, "portal_prova"); por("r_prova_led", 37.5, 35.4, 180, "led_prova")
por("r_prova_blocos", 42.2, 22.35, 0); por("r_pulpito", 37.5, 22.6, 0)
for x, z in ((31.6, 21.6), (43.4, 21.6), (31.6, 35.4), (43.4, 35.4)): por("r_holofote", x, z)
por("r_holofote", 14.5, 35.5); por("r_holofote", 43.5, 18.4) 
roda(5, 34.4, 22.2); roda(4, 40.6, 22.2)
rec("r_tv", "r_tv", {"moldura": "moldura_preta"})
rec("r_telao", "r_telao", {"moldura": "metal_preto"})

# ================================================================== câmeras fixas
CAM = []
def cam(id, nome, sala, pos, look, fov=62): CAM.append({"id": id, "nome": nome, "sala": sala, "pos": pos, "look": look, "fov": round(fov * .84) if fov > 50 else fov})
cam("sala_geral", "Sala, geral", "S", [21.5, 2.75, 17.6], [29.6, .7, 12.4], 66)
cam("sala_telao", "Sala, do telão", "S", [28.5, 2.7, 9.5], [28.5, .55, 15.2], 74)
cam("sala_leste", "Sala, lado da academia", "S", [35.6, 2.7, 10.2], [27.6, .6, 14.6], 64)
cam("sala_sofa", "Sofá, de perto", "S", [25.3, 1.7, 10.4], [29.6, .8, 15.6], 46)
cam("sala_porta", "Sala, para o jantar", "S", [35.6, 2.7, 17.6], [24, .8, 12.6], 60)
cam("cozinha_geral", "Cozinha, geral", "K", [12.8, 2.75, 17.4], [7.6, .8, 11.6], 66)
cam("cozinha_fogao", "Fogão", "K", [5.4, 2.6, 11.6], [9.4, .9, 9.8], 62)
cam("cozinha_ilha", "Ilha", "K", [5.4, 2.6, 16.9], [9.8, .8, 13.0], 62)
cam("jantar_geral", "Mesa de jantar", "J", [13.4, 2.75, 17.5], [17.6, .7, 12.4], 66)
cam("jantar_ponta", "Mesa, da cabeceira", "J", [20.6, 2.7, 9.5], [16.4, .7, 14.2], 64)
cam("areia_porta", "Quarto Areia, da porta", "A", [.35, 2.7, 6.65], [6.4, .4, 2.2], 74)
cam("areia_fundo", "Quarto Areia, do fundo", "A", [9.65, 2.7, .35], [3.6, .4, 4.8], 74)
cam("mata_porta", "Quarto Mata, da porta", "B", [19.65, 2.7, 6.65], [13.6, .4, 2.2], 74)
cam("mata_fundo", "Quarto Mata, do fundo", "B", [10.35, 2.7, .35], [16.4, .4, 4.8], 74)
cam("lider_porta", "Quarto do líder", "L", [34.65, 2.7, 6.65], [30.6, .5, 1.8], 70)
cam("lider_fundo", "Líder, poltronas", "L", [28.4, 2.7, .4], [33.4, .6, 4.6], 70)
cam("banheiro_pias", "Banheiro, pias", "W", [27.6, 2.7, 6.4], [21.0, .9, 3.2], 70)
cam("banheiro_box", "Banheiro, entrada", "W", [20.4, 2.7, 6.4], [26.6, .9, 2.0], 70)
cam("conf_frente", "Confessionário", "C", [42.6, 1.5, 5.3], [42.0, 1.0, 1.9], 40)
cam("conf_lado", "Confessionário, alto", "C", [40.4, 2.6, 5.9], [42.2, .8, 1.8], 58)
cam("despensa_a", "Despensa", "D", [4.7, 2.6, 12.7], [1.4, .8, 10.2], 72)
cam("despensa_b", "Despensa, prateleiras", "D", [.3, 2.6, 9.3], [3.4, .8, 12.0], 72)
cam("servico_a", "Área de serviço", "V", [4.7, 2.6, 17.6], [1.4, .8, 13.8], 72)
cam("servico_b", "Serviço, máquinas", "V", [.3, 2.6, 17.6], [2.6, .8, 13.6], 72)
cam("academia_a", "Academia, geral", "M", [36.4, 2.75, 17.5], [41.6, .8, 12.0], 70)
cam("academia_b", "Academia, espelho", "M", [43.5, 2.75, 9.4], [38.6, .8, 14.4], 70)
cam("secreto_a", "Quarto secreto", "X", [35.4, 2.65, 6.6], [38.2, .6, 1.8], 74)
cam("secreto_b", "Secreto, do fundo", "X", [39.6, 2.65, 2.4], [36.0, .7, 5.0], 72)
cam("corredor_a", "Corredor, oeste", "H", [.4, 2.6, 8.0], [9.0, 1.2, 8.0], 62)
cam("corredor_b", "Corredor, porta da casa", "H", [30.0, 2.6, 8.6], [42.0, 1.1, 8.0], 56)
cam("varanda_a", "Varanda, oeste", "E", [5.6, 2.5, 20.3], [14.0, .7, 19.4], 60)
cam("varanda_b", "Varanda, leste", "E", [35.4, 2.5, 20.3], [26.0, .7, 19.3], 60)
cam("jardim_a", "Jardim, fogueira", "G", [30.5, 3.3, 22.1], [21.6, .4, 23.9], 60)
cam("jardim_b", "Jardim, da festa", "G", [14.4, 3.4, 25.6], [22.6, .6, 21.8], 62)
cam("jardim_c", "Jardim, fachada", "G", [22.4, 4.6, 34.6], [22.4, 1.0, 21.0], 62)
cam("piscina_a", "Piscina, geral", "P", [16.4, 3.8, 33.8], [24.4, .0, 28.6], 64)
cam("piscina_b", "Piscina, espreguiçadeiras", "P", [18.0, 3.0, 25.4], [28.6, .1, 30.4], 60)
cam("piscina_c", "Piscina, água", "P", [26.4, 1.1, 33.3], [20.6, -.1, 28.4], 58)
cam("piscina_d", "Piscina, para a casa", "P", [29.0, 4.0, 33.8], [20.4, .4, 25.6], 62)
cam("festa_a", "Festa, pista", "F", [10.4, 3.7, 21.4], [6.2, .5, 29.4], 64)
cam("festa_b", "Festa, palco", "F", [13.5, 2.9, 30.0], [3.0, 1.0, 27.8], 58)
cam("festa_c", "Festa, bar", "F", [4.0, 2.9, 22.8], [8.4, .7, 34.0], 58)
cam("prova_a", "Provas, geral", "R", [34.2, 4.4, 21.5], [38.4, .2, 30.8], 66)
cam("prova_b", "Provas, do painel", "R", [43.4, 4.0, 35.0], [36.0, .6, 26.0], 66)
cam("prova_c", "Provas, frente", "R", [37.5, 2.6, 34.6], [37.5, 1.2, 24.0], 60)

aberto = ["JK", "JS", "EG", "FG", "GP", "EF"]
vidro = ["ES", "EJ", "EK", "GM", "MS"]
casa = {
    "_doc": "Planta da casa do VIGIADOS, gerada por tools/reality/house_gerar.py (não edite à mão). Formato de OfficeLayout. 'ext' = sala sem teto; 'vao' = passagem sem folha; 'cameras' = câmeras fixas.",
    "pe_direito": 3.0, "sem_janela": list(salas.keys()), "planta": planta, "salas": salas,
    "aberto": [list(a) for a in aberto], "vidro": [list(a) for a in vidro], "portas": portas, "moveis": [m for m in mv if m], "cameras": CAM,
}
for m in casa["moveis"]:
    if "mat" in m: m["mat"].pop("_l", None)
os.makedirs(SAIDA, exist_ok=True)
M2 = {"_doc": "Receitas de móveis da casa, geradas por tools/reality/house_gerar.py. Mesmo formato de data/moveis.json. Formas 'r_*' são desenhadas em scripts/reality/view/house_props.gd."}
M2.update(M)
def grava(nome, d):
    with open(os.path.join(SAIDA, nome), "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
grava("casa.json", casa); grava("moveis.json", M2)
print("casa.json: %d móveis, %d câmeras; moveis.json: %d receitas" % (len(casa["moveis"]), len(CAM), len(M)))
