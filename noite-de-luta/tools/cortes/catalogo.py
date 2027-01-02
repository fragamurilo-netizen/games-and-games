"""Cortes e barbas usados em 2026 e 2027, em medida de barbeiro. Lido por gera.py.

Cabelo: alto [frente, meio, coroa] em cm de fio; lado e nuca em cm; degrade {tipo taper, baixo, medio, alto, burst, drop,
temporal ou undercut, pente em mm}; franja {tipo reta, edgar, lateral, cortina, V ou texturizada, cm}; risca {lado meio,
esquerda, direita ou baixa, navalha}; sentido frente, tras, lado, cima, topete, cai ou natural; cacho em mm de diâmetro
(0 liso, 22 ou mais é onda, 8 a 21 cacho, menos de 8 crespo); mecha em mm; desalinho de 0 a 1; volume em cm acima do
couro; tranca {tipo nago, costura, embutida, twist ou box, fileiras, mm de grossura, vao em mm, desenho, cm, presa};
preso coque alto, samurai, coque baixo, rabo, puff, puffs ou dois coques; cor {raiz, ponta, mechas}.
pesos: quanto o corte aparece em cabelo [liso, ondulado, cacheado, crespo].

Barba: mm de pelo em cada parte; linhas da bochecha e do pescoço; forma do queixo; formato do bigode; falhas de 0 a 1.
genetica é a barba mínima para conseguir usar; peso, o quanto aparece.

A ordem é a do save: corte novo entra sempre no fim.
"""

CABELOS = [
    dict(nome="Crop desfiado com franja em V e degradê baixo", sexo="m", familia="crop", alto=[4.5, 4.0, 3.0], lado=1.4, nuca=.6, volume=2.0,
         degrade={"tipo": "baixo", "pente": 1.0}, franja={"tipo": "V", "cm": 3.5}, sentido="frente", mecha=7, desalinho=.55, pesos=[1.3, 1.1, .2, 0]),
    dict(nome="Ondas soltas atrás da orelha com taper", sexo="m", familia="flow", alto=[12, 11, 9], lado=6, nuca=4.5, volume=3.2, volume_lado=1.3,
         degrade={"tipo": "taper", "pente": 4.0}, sentido="tras", cacho=38, mecha=12, desalinho=.45, orelha="atras", pesos=[.5, 1.4, .3, 0]),
    dict(nome="Mullet moderno com burst e franja picotada", sexo="m", familia="mullet", alto=[5.5, 5.0, 6.0], lado=.9, nuca=11, volume=2.6,
         degrade={"tipo": "burst", "pente": .5}, franja={"tipo": "texturizada", "cm": 4.5}, sentido="frente", mecha=8, desalinho=.6, mullet=True, pesos=[.9, 1.1, .3, 0]),
    dict(nome="Cachos caídos na testa com low taper", sexo="m", familia="cacho", alto=[9, 8, 6], lado=2.2, nuca=.6, volume=4.2, volume_lado=.9,
         degrade={"tipo": "taper", "pente": 1.5}, franja={"tipo": "texturizada", "cm": 6.5}, sentido="frente", cacho=14, mecha=14, desalinho=.4, pesos=[.1, .7, 1.8, .2]),
    dict(nome="Afro redondo com degradê temporal", sexo="m", familia="afro", alto=[5.5, 6.0, 5.5], lado=4.0, nuca=2.0, volume=4.8, volume_lado=3.0,
         degrade={"tipo": "temporal", "pente": .5}, contorno=True, cacho=4, mecha=4, desalinho=.15, pesos=[0, 0, .2, 1.3]),
    dict(nome="Nagô de costura em curva até a nuca", sexo="m", familia="tranca", alto=[1.2, 1.2, 1.2], lado=1.0, nuca=1.0,
         degrade={"tipo": "taper", "pente": 1.0}, contorno=True, tranca={"tipo": "costura", "fileiras": 8, "mm": 10.0, "vao": 3.0, "desenho": "curva", "cm": 9.0, "presa": "nuca"},
         cacho=4, mecha=10, desalinho=0, pesos=[0, .02, .25, 1.0]),
    dict(nome="Twists de duas pernas na altura da orelha", sexo="", familia="twist", alto=[11, 11, 11], lado=1.0, nuca=1.0, volume=3.0,
         degrade={"tipo": "medio", "pente": .8}, contorno=True, tranca={"tipo": "twist", "fileiras": 0, "mm": 7.0, "vao": 2.0, "desenho": "quadrado", "cm": 11.0, "presa": "solta"},
         cacho=4, mecha=7, desalinho=.25, sentido="cai", pesos=[0, 0, .25, 1.1]),
    dict(nome="Bob reto na linha do queixo", sexo="f", familia="bob", alto=[25, 24, 22], lado=19, nuca=11, volume=1.4, volume_lado=1.8,
         risca={"lado": "meio", "navalha": False}, sentido="cai", ponta="reta", mecha=6, desalinho=.05, pesos=[1.0, .6, .05, 0]),
    dict(nome="Quatro tranças de luta em dois coques baixos", sexo="f", familia="tranca", alto=[40, 40, 40], lado=40, nuca=40,
         tranca={"tipo": "embutida", "fileiras": 4, "mm": 18.0, "vao": 4.0, "desenho": "reto", "cm": 42.0, "presa": "dois coques baixos"}, preso="coque baixo", no="trancado",
         mecha=18, desalinho=.1, pesos=[.5, .5, .5, .5]),
    dict(nome="Camadas borboleta com franja cortina", sexo="f", familia="longo", alto=[24, 38, 46], lado=34, nuca=48, volume=2.4, volume_lado=2.2, camadas=[24, 34, 48],
         franja={"tipo": "cortina", "cm": 14}, sentido="cai", cacho=55, mecha=16, desalinho=.2, ponta="camadas", pesos=[.8, 1.0, .2, 0]),
]


def _g(tipo, pente):
    """Degradê: tipo e pente da máquina em mm no ponto mais baixo."""
    return {"tipo": tipo, "pente": float(pente)}


def _f(tipo, cm):
    """Franja: tipo e comprimento em cm."""
    return {"tipo": tipo, "cm": float(cm)}


def _r(lado, navalha=False):
    """Risca: lado e se é feita na navalha."""
    return {"lado": lado, "navalha": navalha}


def _t(tipo, fileiras, mm, vao, desenho, cm, presa=""):
    """Trança, twist ou nagô: quantas, grossura e vão em mm, desenho da raiz, cm de ponta e onde prende."""
    return {"tipo": tipo, "fileiras": fileiras, "mm": float(mm), "vao": float(vao), "desenho": desenho, "cm": float(cm), "presa": presa}


def _c(nome, sexo, familia, alto, lado, nuca, pesos, **resto):
    CABELOS.append(dict(nome=nome, sexo=sexo, familia=familia, alto=list(alto), lado=lado, nuca=nuca, pesos=pesos, **resto))


# --- Homem: máquina e rente -------------------------------------------------------------------------------------------
_c("Buzz de 6 mm com degradê em gota", "m", "raspado", (.6, .6, .6), .4, .1, [1.2, 1.2, .8, 1.2], degrade=_g("drop", .1), contorno=True)
_c("Buzz de 3 mm sem degradê", "m", "raspado", (.3, .3, .3), .3, .3, [1.3, 1.2, .8, .9])
_c("Buzz platinado com raiz escura crescida", "m", "raspado", (1.0, 1.0, .9), .6, .3, [.35, .3, .25, .4], degrade=_g("baixo", .8), cor={"raiz": "#2A201A", "ponta": "#E9DFC4", "quanto": 1.0})
_c("High and tight com 2 cm na frente", "m", "militar", (2.2, 1.6, .9), .1, .1, [1.1, 1.0, .5, .3], degrade=_g("alto", .1), sentido="cima", volume=1.7, desalinho=.1)
_c("Recruta com faixa no alto", "m", "militar", (1.1, 1.0, .5), .1, .1, [.5, .5, .3, .3], degrade=_g("undercut", .1))
_c("Burr com têmporas em arco", "m", "raspado", (.45, .45, .4), .3, .1, [.5, .6, .9, 1.4], degrade=_g("temporal", .1), contorno=True)
_c("Raspado com relâmpago de navalha", "m", "raspado", (.5, .5, .5), .2, .1, [.2, .2, .3, .4], degrade=_g("medio", .1), desenho="raio", contorno=True)
_c("Crew cut arrumado de lado", "m", "curto", (3.2, 2.2, 1.4), .8, .4, [1.5, 1.3, .4, .1], degrade=_g("baixo", 1.5), sentido="lado", volume=1.5, desalinho=.1)
_c("Crew cut com frente levantada", "m", "curto", (3.6, 2.4, 1.5), .5, .2, [1.4, 1.2, .3, 0], degrade=_g("medio", .8), sentido="topete", volume=2.2, desalinho=.2)

# --- Homem: franja ----------------------------------------------------------------------------------------------------
_c("Crop francês de franja reta e cheia", "m", "crop", (4.0, 3.2, 2.4), .6, .2, [1.3, .9, .1, 0], degrade=_g("medio", .5), franja=_f("reta", 3.6), sentido="frente", volume=1.4, mecha=4, desalinho=.1)
_c("Crop ondulado com burst na orelha", "m", "crop", (5.5, 5.0, 4.0), .8, 1.6, [.2, 1.4, .6, 0], degrade=_g("burst", .3), franja=_f("texturizada", 4.5), sentido="frente", cacho=26, volume=2.6, mecha=9, desalinho=.5)
_c("Edgar cheio de franja reta e drop", "m", "crop", (6.0, 5.5, 4.5), .3, .1, [1.0, .7, .1, 0], degrade=_g("drop", .1), franja=_f("edgar", 5.0), sentido="frente", volume=1.9, mecha=4, desalinho=.1, contorno=True)
_c("Edgar ondulado volumoso", "m", "crop", (7.5, 7.0, 5.5), .3, .1, [.2, 1.1, .6, 0], degrade=_g("alto", .1), franja=_f("edgar", 6.0), sentido="frente", cacho=24, volume=3.4, mecha=10, desalinho=.35)
_c("César de franja rala na tesoura", "m", "crop", (3.2, 2.8, 2.4), 1.8, 1.2, [1.0, 1.0, .3, 0], franja=_f("texturizada", 2.4), sentido="frente", volume=1.1, mecha=6, desalinho=.45)
_c("Franja de menino até a sobrancelha", "m", "franja", (8.0, 7.5, 6.5), 4.0, 3.0, [1.1, .8, .1, 0], degrade=_g("taper", 5), franja=_f("reta", 7.5), sentido="frente", volume=1.6, mecha=8, desalinho=.3)
_c("Franja pesada com ondas e low taper", "m", "franja", (9.5, 8.5, 7.0), 2.4, .8, [.5, 1.4, .3, 0], degrade=_g("taper", 1.2), franja=_f("texturizada", 8.0), sentido="frente", cacho=32, volume=3.0, mecha=13, desalinho=.5)
_c("Tigela moderna com undercut", "m", "franja", (9.0, 9.0, 8.5), 7.5, .2, [.9, .3, 0, 0], degrade=_g("undercut", .8), franja=_f("reta", 7.0), sentido="cai", volume=1.4, mecha=4, desalinho=.05)
_c("Franja aberta em vírgula com two block", "m", "franja", (11.0, 10.0, 8.0), 1.2, .9, [1.2, .4, 0, 0], degrade=_g("undercut", 9), franja=_f("lateral", 9.5), risca=_r("esquerda"), sentido="lado", volume=2.6, mecha=10, desalinho=.15)
_c("Two block repartido com testa à mostra", "m", "repartido", (13.0, 11.0, 8.0), 1.2, .9, [1.1, .6, 0, 0], degrade=_g("undercut", 9), franja=_f("cortina", 12), risca=_r("meio"), sentido="cai", volume=3.0, mecha=11, desalinho=.15)
_c("Franja diagonal picotada com drop", "m", "franja", (7.0, 5.0, 3.0), .5, .1, [1.1, .7, .1, 0], degrade=_g("drop", .3), franja=_f("lateral", 7.0), sentido="lado", volume=1.8, mecha=7, desalinho=.55)

# --- Homem: topete, lado e para trás ----------------------------------------------------------------------------------
_c("Quiff na tesoura com laterais cheias", "m", "topete", (8.0, 6.0, 4.5), 3.2, 2.0, [1.0, 1.0, .1, 0], sentido="topete", volume=4.2, volume_lado=.8, mecha=11, desalinho=.4)
_c("Quiff desconectado com lateral zero", "m", "topete", (9.0, 7.0, 5.0), .1, .1, [.8, .7, .1, 0], degrade=_g("undercut", .1), sentido="topete", volume=4.6, mecha=10, desalinho=.3)
_c("Pompadour alongado sem gel", "m", "topete", (12.0, 9.0, 7.0), 4.0, 3.0, [.6, .6, .1, 0], degrade=_g("taper", 5), sentido="topete", volume=5.6, volume_lado=1.0, mecha=14, desalinho=.25)
_c("Blowout alto com taper rente", "m", "topete", (6.0, 6.0, 5.5), 1.2, .2, [.6, .8, .2, 0], degrade=_g("taper", .2), sentido="cima", volume=4.6, mecha=6, desalinho=.35)
_c("Espetado anos 2000 com pontas claras", "m", "topete", (4.5, 4.2, 3.5), 1.4, .8, [.4, .2, 0, 0], degrade=_g("baixo", 2), sentido="cima", volume=3.6, mecha=12, desalinho=.7, gel=.8, cor={"raiz": "#3A2A1E", "ponta": "#D9B678", "quanto": .9})
_c("Brush up com degradê médio", "m", "topete", (5.0, 4.0, 3.0), .5, .1, [1.1, .9, .1, 0], degrade=_g("medio", .2), sentido="cima", volume=3.2, mecha=8, desalinho=.45)
_c("Herdeiro: lado natural na tesoura", "m", "social", (11.0, 9.0, 7.0), 5.0, 3.0, [1.0, .9, 0, 0], risca=_r("esquerda"), sentido="lado", volume=2.4, volume_lado=1.2, mecha=12, desalinho=.12)
_c("Risca baixa com volume e taper", "m", "social", (8.0, 6.5, 5.0), 1.8, .6, [1.1, .9, .1, 0], degrade=_g("taper", 1.5), risca=_r("baixa"), sentido="lado", volume=2.8, mecha=9, desalinho=.1)
_c("Risca de navalha com lateral em drop", "m", "social", (6.0, 5.0, 3.5), .4, .1, [.9, .7, .2, 0], degrade=_g("drop", .1), risca=_r("esquerda", True), sentido="lado", volume=2.0, mecha=7, desalinho=.05, gel=.4)
_c("Para trás molhado com taper baixo", "m", "para tras", (11.0, 10.0, 8.0), 2.5, 1.0, [1.0, .9, .1, 0], degrade=_g("taper", 1.5), sentido="tras", volume=1.2, mecha=8, desalinho=.02, gel=1.0)
_c("Para trás desconectado de peaky", "m", "para tras", (12.0, 10.0, 7.0), .1, .1, [.9, .5, 0, 0], degrade=_g("undercut", .1), sentido="tras", volume=2.0, mecha=9, desalinho=.1, gel=.5)
_c("Para trás solto com mechas na testa", "m", "para tras", (13.0, 11.0, 9.0), 5.0, 4.0, [.7, 1.1, .1, 0], sentido="tras", cacho=45, volume=3.0, mecha=14, desalinho=.55, mechas_soltas=.6)

# --- Homem: médio e comprido ------------------------------------------------------------------------------------------
_c("Cortina com degradê baixo", "m", "repartido", (13.0, 11.0, 7.0), 1.6, .4, [1.2, 1.0, .1, 0], degrade=_g("baixo", .8), franja=_f("cortina", 12), risca=_r("meio"), sentido="cai", volume=2.6, mecha=12, desalinho=.2)
_c("Asa delta: laterais longas em asa", "m", "medio", (13.0, 12.0, 10.0), 9.0, 7.0, [.8, .8, 0, 0], risca=_r("meio"), sentido="lado", cacho=50, volume=2.4, volume_lado=2.4, mecha=15, desalinho=.2, orelha="cobre", ponta="camadas")
_c("Médio em camadas na altura da orelha", "m", "medio", (12.0, 11.0, 10.0), 8.0, 6.0, [.9, 1.2, .3, 0], franja=_f("lateral", 10), sentido="natural", cacho=40, volume=2.4, volume_lado=1.6, mecha=12, desalinho=.45, camadas=[8, 10, 12], orelha="cobre", ponta="camadas")
_c("Flow de hóquei virado na nuca", "m", "flow", (12.0, 12.0, 11.0), 9.0, 9.0, [.8, 1.0, .1, 0], sentido="tras", cacho=45, volume=2.2, volume_lado=1.5, mecha=15, desalinho=.3, orelha="atras")
_c("Shag curto com franja picotada", "m", "medio", (10.0, 10.0, 11.0), 8.0, 9.0, [.5, 1.1, .2, 0], franja=_f("texturizada", 9), sentido="natural", cacho=36, volume=3.0, volume_lado=1.8, mecha=13, desalinho=.7, camadas=[6, 9, 12], ponta="camadas")
_c("Bob masculino bagunçado no queixo", "m", "medio", (20.0, 20.0, 18.0), 17.0, 12.0, [.6, .9, .1, 0], risca=_r("esquerda"), sentido="cai", cacho=42, volume=2.2, volume_lado=2.0, mecha=15, desalinho=.5)
_c("Ondas até o ombro em camadas", "m", "longo", (24.0, 26.0, 28.0), 24.0, 26.0, [.5, .9, .1, 0], risca=_r("meio"), sentido="cai", cacho=40, volume=2.6, volume_lado=2.2, mecha=16, desalinho=.35, camadas=[18, 23, 28], ponta="camadas")
_c("Coque samurai com drop", "m", "preso", (24.0, 24.0, 24.0), .4, .1, [.6, .5, .2, 0], degrade=_g("drop", .2), preso="samurai", no="solto", mecha=10, desalinho=.2)
_c("Meio preso com ondas soltas atrás", "m", "preso", (28.0, 30.0, 30.0), 26.0, 28.0, [.4, .6, .2, 0], sentido="tras", cacho=42, volume=1.4, mecha=14, desalinho=.35, preso="samurai", no="solto", mechas_soltas=.3)
_c("Trança viking com laterais zero", "m", "tranca", (30.0, 32.0, 32.0), .1, .1, [.25, .2, .05, .05], degrade=_g("undercut", .1), tranca=_t("embutida", 1, 34, 0, "reto", 26, "solta"), crista=True, mecha=20, desalinho=.15)
_c("Duas tranças embutidas com burst", "m", "tranca", (18.0, 18.0, 18.0), .2, .1, [.12, .15, .3, .5], degrade=_g("burst", .1), tranca=_t("embutida", 2, 20, 6, "reto", 9, "solta"), mecha=14, desalinho=.05, contorno=True)

# --- Homem: mullet e moicano ------------------------------------------------------------------------------------------
_c("Mullet de quadra com nuca quadrada", "m", "mullet", (4.0, 3.5, 4.0), 1.0, 6.0, [.7, .7, .1, 0], degrade=_g("taper", 1), sentido="frente", volume=1.8, mecha=7, desalinho=.3, mullet=True, ponta="reta")
_c("Mullet australiano de lateral zero", "m", "mullet", (3.0, 3.0, 5.0), .1, 15.0, [.45, .45, .05, 0], degrade=_g("undercut", .1), sentido="frente", volume=1.6, mecha=9, desalinho=.5, mullet=True)
_c("Mullet de cachos com franja e burst", "m", "mullet", (8.0, 8.0, 9.0), .4, 13.0, [0, .5, 1.1, .1], degrade=_g("burst", .2), franja=_f("texturizada", 6.5), sentido="frente", cacho=15, volume=4.2, mecha=14, desalinho=.45, mullet=True)
_c("Mullet moicano com faixa até os ombros", "m", "mullet", (6.0, 6.5, 8.0), .1, 18.0, [.25, .3, .1, 0], degrade=_g("undercut", .1), sentido="cima", volume=4.0, mecha=12, desalinho=.45, mullet=True, crista=True)
_c("Mullet em camadas médias", "m", "mullet", (9.0, 9.0, 11.0), 6.0, 15.0, [.5, .8, .1, 0], franja=_f("cortina", 9), sentido="natural", cacho=38, volume=2.6, volume_lado=1.3, mecha=13, desalinho=.55, mullet=True, camadas=[7, 10, 15], ponta="camadas")
_c("Curto com rabinho fino na nuca", "m", "mullet", (4.0, 3.2, 2.5), .6, 12.0, [.25, .2, .05, 0], degrade=_g("medio", .5), sentido="frente", volume=1.5, mecha=5, desalinho=.2, mullet=True, desenha={"bk": "rattail"})
_c("Moicano baixo com burst dos dois lados", "m", "moicano", (4.0, 4.0, 4.0), .1, 3.5, [.6, .6, .2, .1], degrade=_g("burst", .1), sentido="cima", volume=2.6, mecha=7, desalinho=.35, crista=True)
_c("Moicano largo de máquina", "m", "moicano", (1.4, 1.4, 1.4), .1, 1.2, [.3, .3, .2, .3], degrade=_g("undercut", .1), sentido="cima", volume=1.4, mecha=3, desalinho=.05, crista=True)
_c("Crista alta em leque", "m", "moicano", (9.0, 10.0, 9.0), .1, 8.0, [.08, .06, .02, .02], degrade=_g("undercut", .1), sentido="cima", volume=8.0, mecha=9, desalinho=.2, crista=True, gel=.9)
_c("Crespo em faixa com burst até a nuca", "m", "moicano", (3.5, 3.8, 3.5), .1, 3.0, [0, 0, .3, 1.2], degrade=_g("burst", .1), sentido="cima", cacho=4, volume=3.2, mecha=5, desalinho=.1, crista=True, contorno=True)

# --- Homem: cacho -----------------------------------------------------------------------------------------------------
_c("Cachos abertos com drop", "m", "cacho", (7.0, 7.0, 6.0), .4, .1, [0, .6, 1.5, .3], degrade=_g("drop", .1), sentido="natural", cacho=18, volume=4.0, mecha=15, desalinho=.4)
_c("Abacaxi: cacho alto e lateral baixa", "m", "cacho", (10.0, 11.0, 9.0), 1.2, .6, [0, .4, 1.2, .6], degrade=_g("baixo", 1), sentido="cima", cacho=12, volume=7.0, volume_lado=.5, mecha=13, desalinho=.45)
_c("Cachos repartidos ao meio com taper", "m", "cacho", (11.0, 10.0, 8.0), 4.0, 1.0, [0, .5, 1.0, .1], degrade=_g("taper", 1), risca=_r("meio"), sentido="cai", cacho=17, volume=3.4, volume_lado=1.6, mecha=15, desalinho=.35)
_c("Permanente com undercut alto", "m", "cacho", (8.0, 8.0, 6.0), .3, .1, [.3, .5, .7, 0], degrade=_g("undercut", .3), franja=_f("texturizada", 7), sentido="frente", cacho=16, volume=4.4, mecha=14, desalinho=.5)
_c("Cachos molhados para trás", "m", "cacho", (12.0, 12.0, 10.0), 5.0, 4.0, [0, .5, .9, .1], sentido="tras", cacho=16, volume=2.2, volume_lado=1.0, mecha=12, desalinho=.15, gel=.9)
_c("Cachos no queixo em camadas", "m", "cacho", (17.0, 17.0, 17.0), 15.0, 13.0, [0, .4, .9, .2], sentido="natural", cacho=18, volume=4.0, volume_lado=3.6, mecha=17, desalinho=.4, camadas=[11, 14, 17], ponta="camadas")
_c("Cachinho molhado com nuca longa", "m", "cacho", (9.0, 9.0, 10.0), 3.0, 14.0, [0, .1, .6, .4], degrade=_g("temporal", .5), sentido="natural", cacho=9, volume=3.0, mecha=9, desalinho=.2, mullet=True, gel=.7)
_c("Cachos curtos penteados com os dedos", "m", "cacho", (4.0, 4.0, 3.5), 2.0, 1.0, [0, .5, 1.3, .6], degrade=_g("taper", 1.5), sentido="natural", cacho=11, volume=2.2, volume_lado=1.0, mecha=9, desalinho=.3)

# --- Homem: crespo ----------------------------------------------------------------------------------------------------
_c("Esponja com drop", "m", "afro", (2.6, 2.8, 2.5), .1, .1, [0, 0, .3, 1.5], degrade=_g("drop", .1), contorno=True, cacho=5, volume=2.3, mecha=8, desalinho=.3)
_c("Coils definidos no dedo com taper", "m", "afro", (4.0, 4.0, 3.5), 1.6, .4, [0, 0, .5, 1.2], degrade=_g("taper", .4), contorno=True, cacho=7, volume=2.8, volume_lado=1.1, mecha=6, desalinho=.1)
_c("César crespo escuro com linha reta", "m", "afro", (1.0, 1.0, 1.0), .9, .5, [0, 0, .3, 1.6], degrade=_g("taper", .5), contorno=True, cacho=3, mecha=3, desalinho=0)
_c("Ondas 360 com taper temporal", "m", "raspado", (1.0, 1.0, 1.0), .7, .3, [0, 0, .15, 1.4], degrade=_g("temporal", .1), contorno=True, cacho=3, mecha=5, desalinho=0, ondas360=True)
_c("High top inclinado", "m", "afro", (5.5, 7.5, 8.0), .1, .1, [0, 0, 0, .3], degrade=_g("alto", .1), contorno=True, cacho=3, volume=7.0, mecha=3, desalinho=0, sentido="cima", desenha={"sp": 1})
_c("Afro em cone com nuca fechada", "m", "afro", (7.0, 9.0, 7.5), 3.0, .8, [0, 0, .1, .7], degrade=_g("taper", .5), cacho=4, volume=7.2, volume_lado=2.2, mecha=4, desalinho=.15)
_c("Afro repartido ao meio", "m", "afro", (10.0, 10.0, 10.0), 9.0, 7.0, [0, 0, .2, .5], risca=_r("meio"), cacho=5, volume=6.0, volume_lado=6.0, mecha=6, desalinho=.2, sentido="cai")
_c("Blowout de crespo em nuvem", "m", "afro", (12.0, 13.0, 12.0), 11.0, 9.0, [0, 0, .3, .4], cacho=6, volume=9.5, volume_lado=8.5, mecha=5, desalinho=.35)
_c("Crespo natural com burst", "m", "afro", (4.0, 4.5, 4.0), .3, 1.5, [0, 0, .3, 1.1], degrade=_g("burst", .1), cacho=5, volume=3.6, mecha=6, desalinho=.45)

# --- Homem: twist, locs e nagô ----------------------------------------------------------------------------------------
_c("Barrel twists do alto à nuca", "m", "twist", (1.6, 1.6, 1.6), 1.4, 1.2, [0, 0, .2, .8], tranca=_t("nago", 6, 20, 2, "reto", 6, "nuca"), cacho=4, mecha=20, desalinho=0, contorno=True)
_c("Mini twists até o queixo", "m", "twist", (17.0, 17.0, 17.0), 16.0, 14.0, [0, 0, .2, .7], tranca=_t("twist", 0, 4, 1.5, "quadrado", 17, "solta"), cacho=4, volume=2.6, mecha=4, desalinho=.2, sentido="cai")
_c("Twists no alto com undercut", "m", "twist", (9.0, 9.0, 9.0), .1, .1, [0, 0, .2, .8], degrade=_g("undercut", .1), tranca=_t("twist", 0, 8, 2, "quadrado", 9, "solta"), cacho=4, volume=3.4, mecha=8, desalinho=.35, sentido="cai", contorno=True)
_c("Twists com miçangas na ponta", "m", "twist", (13.0, 13.0, 13.0), 12.0, 11.0, [0, 0, .1, .4], tranca=_t("twist", 0, 8, 2, "triangulo", 13, "solta"), cacho=4, volume=2.6, mecha=8, desalinho=.1, sentido="cai", cor={"mechas": "#E8E2D2", "quanto": .5}, desenha={"beads": 1})
_c("Box braids médias soltas no rosto", "m", "tranca", (18.0, 18.0, 18.0), 17.0, 16.0, [0, .05, .2, .8], tranca=_t("box", 0, 8, 2, "quadrado", 18, "solta"), mecha=8, desalinho=.1, sentido="cai")
_c("Box braids curtas com degradê alto", "m", "tranca", (11.0, 11.0, 11.0), .1, .1, [0, .05, .2, .7], degrade=_g("alto", .1), tranca=_t("box", 0, 9, 2, "quadrado", 11, "solta"), mecha=9, desalinho=.15, sentido="cai", contorno=True)
_c("Nagô com risca no meio e pontas no ombro", "m", "tranca", (1.2, 1.2, 1.2), 1.0, 1.0, [0, .05, .25, 1.0], tranca=_t("nago", 8, 14, 4, "curva", 24, "solta"), risca=_r("meio"), mecha=14, desalinho=0, contorno=True)
_c("Seis nagôs grossos para trás", "m", "tranca", (1.3, 1.3, 1.3), 1.1, 1.0, [0, .05, .25, 1.1], tranca=_t("nago", 6, 18, 4, "reto", 8, "nuca"), mecha=18, desalinho=0, contorno=True)
_c("Nagô fino em teia", "m", "tranca", (.9, .9, .9), .8, .8, [0, .02, .15, .5], tranca=_t("nago", 10, 7, 3, "losango", 7, "nuca"), mecha=7, desalinho=0, contorno=True)
_c("Nagô em raio com degradê", "m", "tranca", (1.1, 1.1, 1.1), .2, .1, [0, .02, .15, .6], degrade=_g("medio", .1), tranca=_t("costura", 6, 11, 4, "zigue-zague", 9, "nuca"), mecha=11, desalinho=0, contorno=True)
_c("Cinco tranças de luta com lateral zero", "m", "tranca", (1.3, 1.3, 1.3), .1, .1, [.05, .1, .3, 1.0], degrade=_g("alto", .1), tranca=_t("nago", 5, 15, 3, "reto", 10, "nuca"), mecha=15, desalinho=0, contorno=True)
_c("Nagô com coque samurai e drop", "m", "tranca", (1.2, 1.2, 1.2), .2, .1, [0, .05, .2, .8], degrade=_g("drop", .1), tranca=_t("costura", 6, 13, 3, "reto", 16, "coque alto"), preso="samurai", no="trancado", mecha=13, desalinho=0, contorno=True)
_c("Locs iniciais de pente com taper", "m", "locs", (3.5, 3.5, 3.5), 1.5, .4, [0, 0, .1, .9], locs=True, degrade=_g("taper", .4), cacho=5, volume=2.6, mecha=6, desalinho=.15, contorno=True)
_c("Locs na orelha com pontas cacheadas", "m", "locs", (12.0, 12.0, 12.0), 11.0, 10.0, [0, 0, .1, .8], locs=True, cacho=5, volume=2.6, mecha=8, desalinho=.35, sentido="cai", mechas_soltas=.4)
_c("Locs meio presas no alto", "m", "locs", (24.0, 24.0, 24.0), 22.0, 22.0, [0, 0, .05, .6], locs=True, cacho=4, volume=1.6, mecha=8, desalinho=.2, preso="samurai", no="solto", sentido="tras", desenha={"bk": "dread_bun"})
_c("Locs longas até o meio das costas", "", "locs", (48.0, 48.0, 50.0), 46.0, 48.0, [0, 0, .05, .5], locs=True, cacho=4, volume=2.0, mecha=9, desalinho=.15, sentido="cai")
_c("Wicks: locs grossas espetadas", "m", "locs", (8.0, 8.0, 8.0), 6.0, 5.0, [0, 0, 0, .25], locs=True, cacho=4, volume=7.0, volume_lado=5.0, mecha=30, desalinho=.3, sentido="cima")
_c("Locs torcidas em nagô para trás", "", "locs", (2.0, 2.0, 2.0), 1.6, 1.6, [0, 0, .05, .5], locs=True, tranca=_t("nago", 5, 18, 3, "reto", 22, "nuca"), cacho=4, mecha=18, desalinho=.05)
_c("Freeform curto com burst", "m", "locs", (6.0, 6.5, 6.0), .2, 2.5, [0, 0, .1, .7], locs=True, degrade=_g("burst", .1), cacho=4, volume=4.0, mecha=12, desalinho=.7)

# --- Mulher: curto ----------------------------------------------------------------------------------------------------
_c("Bob francês na boca com franja reta", "f", "bob", (20.0, 19.0, 17.0), 14.0, 8.0, [.9, .8, .05, 0], franja=_f("reta", 7.5), sentido="cai", cacho=48, volume=1.6, volume_lado=2.0, mecha=7, desalinho=.15, ponta="reta")
_c("Bob italiano volumoso de lado", "f", "bob", (26.0, 25.0, 22.0), 20.0, 12.0, [.7, .8, .05, 0], risca=_r("baixa"), sentido="lado", cacho=55, volume=3.4, volume_lado=3.0, mecha=12, desalinho=.15, ponta="reta")
_c("Bob em A com nuca batida", "f", "bob", (24.0, 18.0, 9.0), 18.0, 3.0, [.9, .4, 0, 0], risca=_r("esquerda"), sentido="cai", volume=2.6, volume_lado=2.0, mecha=6, desalinho=.05, ponta="reta", camadas=[3, 9, 18])
_c("Bob rasgado com pontas separadas", "f", "bob", (23.0, 22.0, 20.0), 17.0, 11.0, [.7, .9, .05, 0], risca=_r("esquerda"), sentido="cai", cacho=46, volume=2.0, volume_lado=2.2, mecha=15, desalinho=.65, ponta="camadas")
_c("Halo de cachos no queixo", "f", "bob", (20.0, 20.0, 19.0), 18.0, 13.0, [0, .2, 1.1, .4], sentido="natural", cacho=15, volume=5.0, volume_lado=6.0, mecha=15, desalinho=.25, ponta="camadas")
_c("Bob espelhado com ponta virada para fora", "f", "bob", (26.0, 25.0, 23.0), 20.0, 12.0, [.9, .2, 0, 0], risca=_r("meio"), sentido="cai", volume=1.6, volume_lado=2.4, mecha=5, desalinho=0, ponta="virada", gel=.2)
_c("Micro bob na altura da orelha", "f", "bob", (17.0, 16.0, 14.0), 10.0, 5.0, [.6, .5, .1, 0], franja=_f("reta", 6.5), sentido="cai", volume=1.8, volume_lado=2.4, mecha=5, desalinho=.05, ponta="reta")
_c("Long bob de ponta reta na clavícula", "f", "bob", (34.0, 33.0, 31.0), 29.0, 22.0, [1.2, .7, .05, 0], risca=_r("meio"), sentido="cai", volume=1.4, volume_lado=1.6, mecha=6, desalinho=.05, ponta="reta")
_c("Long bob desfiado com franja cortina", "f", "bob", (16.0, 30.0, 30.0), 26.0, 21.0, [.7, 1.1, .1, 0], franja=_f("cortina", 13), sentido="cai", cacho=46, volume=2.2, volume_lado=2.2, mecha=14, desalinho=.5, ponta="camadas")
_c("Bixie anos 90 com mechas separadas", "f", "curto", (12.0, 11.0, 8.0), 8.0, 5.0, [.8, .8, .1, 0], franja=_f("lateral", 10), sentido="lado", cacho=50, volume=2.4, volume_lado=1.2, mecha=11, desalinho=.5, ponta="camadas", camadas=[5, 8, 12])
_c("Pixie esculpido com franja varrida", "f", "curto", (11.0, 8.0, 5.0), 3.0, 2.0, [.9, .7, .05, 0], franja=_f("lateral", 10.5), sentido="lado", volume=2.8, volume_lado=.7, mecha=9, desalinho=.2)
_c("Pixie rente polido", "f", "curto", (4.0, 3.5, 3.0), 1.8, 1.0, [.7, .6, .3, .1], sentido="lado", volume=.9, volume_lado=.4, mecha=4, desalinho=.05)
_c("Pixie de franja micro", "f", "curto", (4.0, 5.0, 5.0), 3.0, 2.0, [.4, .4, .05, 0], franja=_f("reta", 2.6), sentido="frente", volume=1.6, mecha=6, desalinho=.3)
_c("Pixie com undercut na lateral", "f", "curto", (13.0, 11.0, 7.0), .3, .2, [.6, .5, .1, 0], degrade=_g("undercut", 2), franja=_f("lateral", 12), sentido="lado", volume=2.6, mecha=10, desalinho=.35)
_c("Crespo curtinho com contorno", "f", "curto", (2.2, 2.4, 2.2), 1.6, .8, [0, 0, .2, 1.2], degrade=_g("taper", 1), contorno=True, cacho=5, volume=1.9, volume_lado=1.3, mecha=5, desalinho=.15)
_c("Mixie: pixie com nuca longa", "f", "mullet", (7.0, 7.0, 7.0), 3.0, 10.0, [.45, .6, .1, 0], franja=_f("texturizada", 6), sentido="frente", cacho=44, volume=2.6, mecha=10, desalinho=.55, mullet=True, ponta="camadas")
_c("Raspada na máquina 4", "f", "curto", (1.2, 1.2, 1.2), 1.0, .8, [.12, .12, .15, .35], mecha=3, desalinho=0)

# --- Mulher: médio e comprido -----------------------------------------------------------------------------------------
_c("Shag moderno com franja cheia", "f", "medio", (12.0, 22.0, 30.0), 24.0, 30.0, [.5, 1.1, .2, 0], franja=_f("cortina", 10), sentido="natural", cacho=42, volume=3.6, volume_lado=2.4, mecha=14, desalinho=.6, camadas=[10, 18, 30], ponta="camadas")
_c("Shag de cachos com franja", "f", "cacho", (12.0, 20.0, 26.0), 22.0, 26.0, [0, .4, 1.1, .2], franja=_f("texturizada", 10), sentido="natural", cacho=18, volume=5.0, volume_lado=4.2, mecha=17, desalinho=.45, camadas=[10, 18, 26], ponta="camadas")
_c("Wolf cut longo com pontas ralas", "f", "longo", (11.0, 20.0, 36.0), 24.0, 40.0, [.6, .9, .1, 0], franja=_f("cortina", 11), sentido="natural", cacho=50, volume=4.0, volume_lado=1.8, mecha=13, desalinho=.6, camadas=[9, 18, 40], ponta="camadas", mullet=True, desenha={"bk": "long", "lk": 1.5, "fr2": "locks"})
_c("Hime: lateral reta no rosto e longo atrás", "f", "longo", (24.0, 44.0, 52.0), 20.0, 54.0, [.6, .05, 0, 0], franja=_f("reta", 7.5), sentido="cai", volume=1.3, volume_lado=1.6, mecha=5, desalinho=0, camadas=[20, 54], ponta="reta")
_c("Água-viva: bob por cima do longo", "f", "longo", (22.0, 22.0, 20.0), 18.0, 50.0, [.25, .05, 0, 0], risca=_r("meio"), sentido="cai", volume=2.0, volume_lado=2.6, mecha=5, desalinho=.05, camadas=[18, 50], ponta="reta", desenha={"bk": "long", "lk": 1.5})
_c("Liso comprido com risca no meio", "f", "longo", (55.0, 55.0, 55.0), 52.0, 52.0, [1.3, .3, 0, 0], risca=_r("meio"), sentido="cai", volume=1.0, volume_lado=1.1, mecha=5, desalinho=0, ponta="reta")
_c("Comprido com franja pesada anos 60", "f", "longo", (20.0, 40.0, 46.0), 42.0, 46.0, [.6, .5, 0, 0], franja=_f("reta", 9.5), sentido="cai", cacho=55, volume=3.6, volume_lado=1.8, mecha=8, desalinho=.1)
_c("Camadas anos 70 viradas para trás", "f", "longo", (18.0, 32.0, 44.0), 30.0, 44.0, [.5, .8, 0, 0], franja=_f("cortina", 16), sentido="tras", cacho=60, volume=3.2, volume_lado=3.4, mecha=18, desalinho=.2, camadas=[16, 28, 44], ponta="virada")
_c("Pontas em C com camadas invisíveis", "f", "longo", (36.0, 42.0, 44.0), 40.0, 42.0, [.9, .7, 0, 0], risca=_r("esquerda"), sentido="cai", cacho=70, volume=2.2, volume_lado=2.4, mecha=14, desalinho=.05, camadas=[34, 40, 44], ponta="enrolada")
_c("Cachos longos em U com risca de lado", "f", "cacho", (30.0, 36.0, 40.0), 34.0, 40.0, [0, .6, 1.1, .2], risca=_r("esquerda"), sentido="cai", cacho=20, volume=4.0, volume_lado=4.4, mecha=18, desalinho=.3, camadas=[26, 34, 40], ponta="camadas")
_c("Longo de lado com sidecut", "f", "longo", (34.0, 38.0, 40.0), .3, 38.0, [.35, .3, .1, 0], degrade=_g("undercut", 3), risca=_r("baixa"), sentido="lado", cacho=50, volume=2.4, mecha=13, desalinho=.25)
_c("Afro redondo grande", "f", "afro", (15.0, 16.0, 15.0), 15.0, 13.0, [0, 0, .2, .8], cacho=5, volume=12.0, volume_lado=12.0, mecha=5, desalinho=.2)
_c("Twist out na altura do ombro", "f", "afro", (20.0, 21.0, 21.0), 20.0, 20.0, [0, 0, .4, .8], risca=_r("esquerda"), sentido="cai", cacho=10, volume=5.5, volume_lado=7.0, mecha=12, desalinho=.3)

# --- Mulher: preso para lutar e trançado ------------------------------------------------------------------------------
_c("Trança central embutida com rabo trançado", "f", "tranca", (40.0, 40.0, 40.0), 38.0, 38.0, [.9, .8, .4, .2], tranca=_t("embutida", 1, 34, 0, "reto", 34, "solta"), mecha=22, desalinho=.12)
_c("Três nagôs e rabo alto liso", "f", "tranca", (42.0, 42.0, 42.0), 40.0, 40.0, [.5, .5, .5, .4], tranca=_t("embutida", 3, 16, 4, "reto", 40, "rabo alto"), preso="rabo", altura="alto", mecha=16, desalinho=.05)
_c("Seis nagôs de luta com trança única na nuca", "f", "tranca", (40.0, 40.0, 40.0), 38.0, 38.0, [.5, .6, .6, .7], tranca=_t("nago", 6, 13, 3, "reto", 30, "solta"), mecha=13, desalinho=.05)
_c("Duas boxeadoras com coque em cada ponta", "f", "tranca", (40.0, 40.0, 40.0), 38.0, 38.0, [.6, .6, .4, .4], tranca=_t("embutida", 2, 26, 6, "reto", 36, "dois coques baixos"), preso="dois coques", no="trancado", mecha=20, desalinho=.1)
_c("Espinha de peixe de lado", "f", "tranca", (40.0, 42.0, 42.0), 40.0, 40.0, [.45, .4, .05, 0], tranca=_t("embutida", 1, 38, 0, "lateral", 36, "solta"), risca=_r("baixa"), mecha=6, desalinho=.35, mechas_soltas=.5)
_c("Coroa de trança em volta da cabeça", "f", "tranca", (40.0, 40.0, 40.0), 40.0, 40.0, [.35, .35, .2, .2], tranca=_t("embutida", 2, 24, 0, "coroa", 44, "coroa"), mecha=18, desalinho=.15, risca=_r("meio"), desenha={"loop": .18, "bk": "bun_low", "knot": "woven"})
_c("Rabo de bolhas", "f", "preso", (44.0, 44.0, 44.0), 42.0, 42.0, [.4, .4, .1, .1], preso="rabo", altura="alto", sentido="tras", volume=.8, mecha=16, desalinho=0, gel=.3, desenha={"tail": "bubble"})
_c("Rabo alto com trança enrolada na base", "f", "preso", (46.0, 46.0, 46.0), 44.0, 44.0, [.8, .7, .2, .2], preso="rabo", altura="alto", no="trancado", sentido="tras", volume=.7, mecha=8, desalinho=0, gel=.5)
_c("Rabo baixo com mechas no rosto", "f", "preso", (38.0, 40.0, 40.0), 38.0, 38.0, [.7, .8, .1, 0], preso="rabo", altura="baixo", sentido="tras", cacho=60, volume=1.2, mecha=12, desalinho=.25, mechas_soltas=.9, risca=_r("meio"))
_c("Coque alto bagunçado com fios soltos", "f", "preso", (36.0, 38.0, 38.0), 36.0, 36.0, [.6, .8, .3, 0], preso="coque alto", no="solto", sentido="tras", cacho=50, volume=1.3, mecha=14, desalinho=.7, mechas_soltas=.8)
_c("Coque baixo esticado com risca de lado", "f", "preso", (38.0, 38.0, 38.0), 36.0, 36.0, [.6, .5, .2, .4], preso="coque baixo", no="liso", sentido="lado", risca=_r("esquerda"), volume=.5, mecha=5, desalinho=0, gel=.9)
_c("Undercut na nuca com coque alto", "f", "preso", (30.0, 32.0, 32.0), 28.0, .3, [.4, .35, .15, .1], preso="coque alto", no="solto", degrade=_g("undercut", 2), sentido="tras", volume=.9, mecha=12, desalinho=.3, desenha={"fd": 1})
_c("Meio preso com nó no alto e ondas", "f", "preso", (38.0, 42.0, 44.0), 40.0, 42.0, [.5, .9, .2, 0], preso="coque alto", no="solto", sentido="cai", cacho=40, volume=1.6, volume_lado=2.2, mecha=16, desalinho=.35, desenha={"bk": "long", "lk": 1.5, "fr": "locks", "fr2": "top_knot"})
_c("Dois coques altos com risca em zigue-zague", "f", "preso", (30.0, 30.0, 30.0), 28.0, 28.0, [.3, .3, .2, .3], preso="puffs", no="solto", risca=_r("meio"), sentido="tras", volume=.7, mecha=10, desalinho=.15, mechas_soltas=.3)
_c("Nagô lateral até o ombro", "f", "tranca", (1.2, 1.2, 1.2), 1.1, 1.0, [0, .05, .3, .9], tranca=_t("nago", 9, 11, 3, "lateral", 34, "solta"), mecha=11, desalinho=0)
_c("Fulani com trança no meio e contas", "f", "tranca", (1.1, 1.1, 1.1), 1.0, 1.0, [0, .05, .25, .9], tranca=_t("nago", 7, 10, 3, "fulani", 38, "solta"), mecha=10, desalinho=0, cor={"mechas": "#D8A24A", "quanto": .5}, desenha={"twine": 1})
_c("Knotless finas até a cintura", "f", "tranca", (52.0, 52.0, 52.0), 52.0, 52.0, [0, .05, .25, 1.0], tranca=_t("box", 0, 5, 1.5, "quadrado", 52, "solta"), mecha=5, desalinho=.05, sentido="cai", risca=_r("meio"))
_c("Box braids em bob no queixo", "f", "tranca", (22.0, 22.0, 21.0), 20.0, 17.0, [0, .05, .2, .7], tranca=_t("box", 0, 8, 2, "quadrado", 20, "solta"), mecha=8, desalinho=.05, sentido="cai", ponta="reta", risca=_r("esquerda"))
_c("Boho braids com cachos soltos", "f", "tranca", (44.0, 44.0, 44.0), 44.0, 44.0, [0, .05, .3, .9], tranca=_t("box", 0, 6, 2, "quadrado", 44, "solta"), cacho=16, mecha=6, desalinho=.55, sentido="cai", mechas_soltas=1.0)
_c("Passion twists na altura do peito", "f", "twist", (38.0, 38.0, 38.0), 38.0, 38.0, [0, .05, .25, .7], tranca=_t("twist", 0, 8, 2, "quadrado", 38, "solta"), cacho=12, volume=2.0, mecha=9, desalinho=.35, sentido="cai")
_c("Faux locs com cachos na ponta", "f", "locs", (40.0, 40.0, 40.0), 40.0, 40.0, [0, .02, .15, .6], locs=True, cacho=12, volume=2.0, mecha=9, desalinho=.4, sentido="cai", mechas_soltas=.8)
_c("Nós bantu", "f", "tranca", (3.0, 3.0, 3.0), 2.6, 2.6, [0, 0, .1, .4], tranca=_t("nago", 5, 30, 6, "losango", 0, "nos"), cacho=4, volume=3.0, mecha=30, desalinho=0, desenha={"bk": "puffs2", "knot": "woven"})
_c("Nagô em coração com puff alto", "f", "tranca", (1.2, 1.2, 1.2), 1.0, 1.0, [0, 0, .15, .5], tranca=_t("costura", 6, 11, 3, "coracao", 14, "puff"), preso="puff", cacho=5, mecha=11, desalinho=0)
_c("Oito nagôs de costura em rabo alto", "f", "tranca", (1.2, 1.2, 1.2), 1.1, 1.1, [.05, .1, .35, 1.0], tranca=_t("costura", 8, 11, 2, "reto", 46, "rabo alto"), preso="rabo", altura="alto", mecha=11, desalinho=0)
_c("Flat twists com coque baixo", "f", "twist", (1.6, 1.6, 1.6), 1.4, 1.4, [0, 0, .25, .7], tranca=_t("nago", 6, 17, 3, "s", 20, "coque baixo"), preso="coque baixo", no="trancado", cacho=5, mecha=17, desalinho=.05)
_c("Rabo baixo com laterais em twist", "f", "twist", (30.0, 32.0, 32.0), 28.0, 28.0, [.2, .4, .5, .3], tranca=_t("embutida", 2, 18, 3, "curva", 28, "rabo baixo"), preso="rabo", altura="baixo", cacho=22, mecha=16, desalinho=.15)
_c("Topo solto com nuca em nagô", "f", "tranca", (22.0, 22.0, 4.0), 1.0, 1.0, [0, .1, .4, .6], tranca=_t("nago", 6, 11, 3, "reto", 4, "nuca"), cacho=14, volume=4.0, mecha=14, desalinho=.35, desenha={"fr2": "curl_fringe"})
_c("Duas tranças com nó torcido na nuca", "f", "tranca", (38.0, 38.0, 38.0), 36.0, 36.0, [.5, .5, .3, .2], tranca=_t("embutida", 2, 22, 4, "curva", 30, "coque baixo"), preso="coque baixo", no="trancado", mecha=18, desalinho=.2, mechas_soltas=.4)


BARBAS = [
    dict(nome="Rente desenhada com costeleta em degradê", bochecha=2.5, costeleta=1.0, mandibula=4, queixo=5, bigode=4, mosca=4, linha_bochecha="media", linha_pescoco="alta",
         forma="quadrada", bigode_forma="natural", nitidez=.75, degrade=.95, genetica=.6, peso=1.5),
    dict(nome="Bigode cheio com barba por fazer de 2 mm", bochecha=2, costeleta=2, mandibula=2, queixo=2.2, bigode=11, mosca=2, linha_bochecha="natural", linha_pescoco="media",
         forma="natural", bigode_forma="chevron", nitidez=.15, genetica=.6, peso=.8),
    dict(nome="Cheia em bico com laterais curtas", bochecha=9, costeleta=6, mandibula=24, queixo=55, bigode=12, mosca=18, linha_bochecha="media", linha_pescoco="media",
         forma="ponta", bigode_forma="natural", nitidez=.4, degrade=.5, genetica=.78, peso=.5),
    dict(nome="Cavanhaque solto com bochecha limpa", bochecha=0, costeleta=0, mandibula=0, queixo=13, bigode=7, mosca=8, linha_pescoco="alta",
         forma="redonda", bigode_forma="natural", nitidez=.35, genetica=.45, peso=.5),
]


def _b(nome, bochecha, costeleta, mandibula, queixo, bigode, mosca, genetica, peso, **resto):
    BARBAS.append(dict(nome=nome, bochecha=bochecha, costeleta=costeleta, mandibula=mandibula, queixo=queixo, bigode=bigode, mosca=mosca, genetica=genetica, peso=peso, **resto))


# --- Sombra e barba por fazer -----------------------------------------------------------------------------------------
_b("Sombra de fim de tarde com pescoço limpo", .8, .8, .8, .9, .8, .7, .2, 1.6, linha_bochecha="natural", linha_pescoco="alta", nitidez=.05)
_b("Três milímetros com linha alta em arco", 3, 3, 3, 3, 3, 3, .45, 1.1, linha_bochecha="arco", linha_pescoco="alta", nitidez=.8)
_b("Cinco milímetros natural até o pescoço", 5, 5, 5, 5, 5, 5, .5, 1.3, linha_bochecha="natural", linha_pescoco="natural", nitidez=.05)
_b("Por fazer com degradê na costeleta e linha limpa", 2.2, .5, 3, 3.2, 3, 2.8, .45, 1.2, linha_bochecha="media", linha_pescoco="alta", nitidez=.6, degrade=1.0)
_b("Rala de jovem com bigode e queixo crescidos", 1, .8, 1.2, 7, 6, 4, .25, .9, linha_bochecha="natural", linha_pescoco="media", falhas=.7, nitidez=.05, desenha={"ch": .18})
_b("Falhada na bochecha e cheia na mandíbula", 2, 6, 9, 10, 7, 5, .4, .8, linha_bochecha="baixa", linha_pescoco="media", falhas=.5, nitidez=.1)
_b("Pescoço e mandíbula por aparar", 2, 3, 9, 10, 5, 5, .5, .35, linha_bochecha="baixa", linha_pescoco="natural", nitidez=.02, falhas=.15, desenha={"nk": .8})

# --- Curta e média ----------------------------------------------------------------------------------------------------
_b("Curta em caixa de 1 cm", 8, 6, 10, 13, 9, 9, .62, 1.3, linha_bochecha="media", linha_pescoco="alta", forma="quadrada", nitidez=.9)
_b("Curta redonda sem linha marcada", 8, 7, 9, 11, 8, 8, .62, 1.1, linha_bochecha="natural", linha_pescoco="media", forma="redonda", nitidez=.1)
_b("Degradê de pele da têmpora ao queixo", 5, .1, 11, 14, 9, 9, .62, 1.3, linha_bochecha="media", linha_pescoco="alta", forma="quadrada", nitidez=.85, degrade=1.0)
_b("Executiva de 2 cm bem penteada", 14, 9, 20, 24, 12, 13, .7, .8, linha_bochecha="media", linha_pescoco="alta", forma="redonda", nitidez=.7, degrade=.4)
_b("Espartana: lateral curta e queixo em bloco", 8, 6, 16, 32, 10, 14, .72, .6, linha_bochecha="media", linha_pescoco="media", forma="quadrada", nitidez=.6, degrade=.6)
_b("Italiana densa com bochecha alta", 12, 10, 14, 16, 12, 12, .75, .8, linha_bochecha="alta", linha_pescoco="media", forma="natural", nitidez=.3)
_b("Arranhada com riscos finos de navalha", 7, 5, 8, 9, 7, 7, .6, .18, linha_bochecha="media", linha_pescoco="alta", nitidez=1.0, desenha={"cut": 2.0})
_b("Contorno em arco com cavanhaque cheio", 0, 3, 3.5, 10, 7, 7, .5, .5, linha_pescoco="alta", nitidez=.9, forma="redonda", desenha={"jw": .55})
_b("Rente só na mandíbula com bigode solto", 0, 4, 4.5, 6, 8, 0, .5, .35, linha_pescoco="alta", nitidez=.8, bigode_forma="dividido")
_b("Barba crespa de 6 mm com linha de navalha", 6, 4, 6.5, 7, 5, 5, .5, 1.1, linha_bochecha="arco", linha_pescoco="alta", nitidez=1.0, cacho=3, degrade=.7)
_b("Crespa redonda de 2,5 cm", 18, 12, 24, 27, 11, 14, .68, .7, linha_bochecha="media", linha_pescoco="media", forma="redonda", nitidez=.7, cacho=4)
_b("Crespa esculpida em bloco", 16, 8, 26, 38, 10, 16, .74, .4, linha_bochecha="arco", linha_pescoco="alta", forma="quadrada", nitidez=.95, cacho=4, degrade=.6)

# --- Longa ------------------------------------------------------------------------------------------------------------
_b("Em pá de 5 cm com bigode a 1 mm", 20, 12, 38, 50, 1, 20, .78, .5, linha_bochecha="media", linha_pescoco="media", forma="quadrada", nitidez=.35, bigode_forma="aparado")
_b("Longa de 7 cm sem bigode", 24, 14, 50, 70, 0, 20, .82, .35, linha_bochecha="natural", linha_pescoco="natural", forma="redonda", nitidez=.1)
_b("Um ano sem aparar", 34, 24, 60, 90, 26, 36, .88, .14, linha_bochecha="natural", linha_pescoco="natural", forma="natural", nitidez=0, bigode_forma="morsa", desenha={"wild": .8})
_b("Bifurcada de 6 cm", 18, 12, 40, 62, 16, 24, .84, .12, linha_bochecha="media", linha_pescoco="media", forma="bifurcada", nitidez=.3)
_b("Quadrada longa em ondas", 24, 14, 55, 75, 16, 28, .85, .12, linha_bochecha="media", linha_pescoco="media", forma="quadrada", nitidez=.6, cacho=24)
_b("Viking com trança no queixo e laterais curtas", 9, 6, 20, 110, 16, 30, .84, .1, linha_bochecha="media", linha_pescoco="media", forma="ponta", nitidez=.4, desenha={"brd": 1.0})
_b("Redonda com bigode guidão encerado", 20, 10, 32, 42, 22, 20, .8, .14, linha_bochecha="media", linha_pescoco="media", forma="redonda", bigode_forma="guidao", nitidez=.6)
_b("Leque largo de 4 cm", 28, 18, 40, 42, 14, 20, .8, .25, linha_bochecha="alta", linha_pescoco="natural", forma="redonda", nitidez=.15, desenha={"rd": 1.4})

# --- Cavanhaque -------------------------------------------------------------------------------------------------------
_b("Van Dyke: bigode separado e queixo em ponta", 0, 0, 0, 22, 9, 6, .5, .3, linha_pescoco="alta", forma="ponta", bigode_forma="dividido", nitidez=.5)
_b("Círculo de 4 mm com bochecha por fazer", 1, 1, 1.2, 4.5, 4.5, 4, .42, .8, linha_bochecha="natural", linha_pescoco="alta", nitidez=.3)
_b("Balbo largo sem costeleta", 0, 0, 6, 10, 7, 7, .55, .25, linha_pescoco="alta", nitidez=.7, bigode_forma="dividido", desenha={"jw": .5})
_b("Âncora fina seguindo o queixo", 0, 0, 3, 6, 3, 4, .45, .22, linha_pescoco="alta", nitidez=.95, bigode_forma="lapis", desenha={"jw": .3, "thin": .6})
_b("Cavanhaque de bode fino e longo", 0, 0, 0, 45, 6, 10, .55, .1, linha_pescoco="alta", forma="ponta", nitidez=.3, desenha={"cnw": .7})
_b("Tufo no queixo com bigode rente", 0, 0, 0, 16, 2, 0, .35, .3, linha_pescoco="alta", forma="natural", nitidez=.2, desenha={"cnw": .6})
_b("Cavanhaque crespo fechado de 8 mm", 0, 0, 0, 9, 7, 7, .4, .6, linha_pescoco="alta", nitidez=.85, cacho=3)

# --- Bigode e costeleta -----------------------------------------------------------------------------------------------
_b("Chevron cheio de rosto limpo", 0, 0, 0, 0, 12, 0, .5, .3, bigode_forma="chevron", nitidez=.4)
_b("Lápis fino de rosto limpo", 0, 0, 0, 0, 3, 0, .4, .22, bigode_forma="lapis", nitidez=.95)
_b("Bigode de piloto penteado para os lados", 0, 0, 0, 0, 14, 0, .55, .14, bigode_forma="ingles", nitidez=.5)
_b("Ferradura até o queixo com 1 mm no rosto", 1, 1, 1, 1, 12, 1, .6, .12, linha_bochecha="natural", linha_pescoco="media", bigode_forma="ferradura", nitidez=.3)
_b("Mexicano cheio com mosca quadrada", 0, 0, 0, 0, 13, 8, .5, .22, bigode_forma="caido", nitidez=.5)
_b("Morsa com barba de uma semana", 4, 3, 5, 6, 22, 6, .68, .12, linha_bochecha="natural", linha_pescoco="media", bigode_forma="morsa", nitidez=.1)
_b("Costeleta larga até o lóbulo", 0, 8, 0, 0, 0, 0, .4, .25, nitidez=.6, desenha={"sdl": 1.0})
_b("Costeletas ligadas ao bigode", 7, 9, 8, 0, 9, 0, .66, .07, linha_bochecha="baixa", linha_pescoco="alta", nitidez=.5, desenha={"cn": 0.0})
_b("Hollywoodiana: queixo e mandíbula sem costeleta", 4, 0, 7, 9, 7, 7, .55, .22, linha_bochecha="baixa", linha_pescoco="alta", nitidez=.75)

