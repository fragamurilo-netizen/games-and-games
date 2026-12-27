# Formas extras de rosto e corpo para o criador de personagem, feitas por conta sobre a malha base CC0 do MakeHuman.
# Não baixa nada. Grava assets/reality/corpos/formas.bin (mesmo formato de alvos.bin) e data/reality/formas.json.
# Cada forma tem dois polos (menos / mais). Confere se algum triângulo da pele vira do avesso no limite do controle.
import json, os, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../"); D = R + "assets/humanos/makehuman/"
m = json.load(open(D + "malha.json", encoding="utf8"))
P = np.frombuffer(open(D + "base.bin", "rb").read(), "<f4").reshape(-1, 3).astype(float); N = len(P)
J = {k: P[v].mean(0) for k, v in m["juntas"].items()}
rec = np.frombuffer(open(D + "pesos.bin", "rb").read(), dtype=np.dtype([("b", "<i4", 4), ("w", "<f4", 4)]), count=N)
def bones(ids):
    return np.where(np.isin(rec["b"], list(ids)), rec["w"], 0).sum(1)
HEAD = bones([4] + list(range(19, 28)))
EYE = {1: np.array(m["partes"]["olho_e"]["v"]), -1: np.array(m["partes"]["olho_d"]["v"])}
X, Y, Z = P.T; AX = np.abs(X); SX = np.where(X >= 0, 1.0, -1.0)
S = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def bump(parts, side=0):
    """parts: [(cx, cy, cz), (sx, sy, sz), (dx, dy, dz)]; x espelhado. side: 1 só esquerda, -1 só direita, 0 os dois."""
    d = np.zeros((N, 3))
    for c, s, v in parts:
        def w(x, y, z): return np.exp(-((x - c[0]) / s[0]) ** 2 - ((y - c[1]) / s[1]) ** 2 - ((z - c[2]) / s[2]) ** 2)
        k = w(AX, Y, Z)
        for sd, ix in EYE.items():           # o globo ocular anda inteiro, sem deformar
            e = P[ix].mean(0); k[ix] = w(abs(e[0]), e[1], e[2] + .024)
        if side: k = k * S(-.004, .010, X * side)
        k = k * np.clip(HEAD * 1.5, 0, 1)
        d += np.stack([SX * v[0] * k, v[1] * k, v[2] * k], 1)
    return d

def around(cx, cy, cz, s, k, axis=(1, 1, 1)):
    """Escala uma região em volta de um centro espelhado."""
    w = np.exp(-((AX - cx) / s[0]) ** 2 - ((Y - cy) / s[1]) ** 2 - ((Z - cz) / s[2]) ** 2) * np.clip(HEAD * 1.5, 0, 1)
    v = np.stack([(AX - cx) * SX * axis[0], (Y - cy) * axis[1], (Z - cz) * axis[2]], 1) * (w * k)[:, None]
    for sd, ix in EYE.items(): v[ix] = 0
    return v

def limb(a, b, ids, k, prof):
    """Engrossa um membro em volta do eixo do osso; prof(t) diz onde, de 0 (começo) a 1 (fim)."""
    d = np.zeros((N, 3))
    for sd in (1, -1):
        A = J[("l-" if sd == 1 else "r-") + a]; B = J[("l-" if sd == 1 else "r-") + b]; ax = B - A; L = np.linalg.norm(ax); ax = ax / L
        t = (P - A) @ ax / L; q = P - A - np.outer((P - A) @ ax, ax)
        d += q * (k * bones(ids[0 if sd == 1 else 1]) * prof(t))[:, None]
    return d

ARM = ([6, 7, 8] + list(range(30, 45)), [10, 11, 12] + list(range(45, 60)))
def mid(c, s): return lambda t: np.exp(-((t - c) / s) ** 2)
def end_scale(j, ids, k):
    d = np.zeros((N, 3))
    for sd in (1, -1):
        d += (P - J[("l-" if sd == 1 else "r-") + j]) * (k * bones(ids[0 if sd == 1 else 1]))[:, None]
    return d
def arm_len(k):
    d = np.zeros((N, 3))
    for sd in (1, -1):
        A = J[("l-" if sd == 1 else "r-") + "shoulder"]; B = J[("l-" if sd == 1 else "r-") + "hand"]; ax = (B - A) / np.linalg.norm(B - A)
        d += np.outer(np.clip((P - A) @ ax, 0, None) * k * bones(ARM[0 if sd == 1 else 1]), ax)
    return d
TORSO = np.clip(1 - bones(ARM[0]) - bones(ARM[1]), 0, 1)
def torso(cy, sy, dx, dz_front, dz_back=0.0, cx=0.0, sx=9.0):
    w = np.exp(-((Y - cy) / sy) ** 2 - ((AX - cx) / sx) ** 2) * TORSO
    f = S(-.02, .08, Z)
    return np.stack([X * dx * w, 0 * w, (dz_front * f - dz_back * (1 - f)) * w], 1)
def legs(k):
    d = np.zeros((N, 3)); d[:, 1] = -np.clip(.03 - Y, 0, None) * k * TORSO; return d
def head(k): return (P - np.array([0, .60, .02])) * (k * np.clip(HEAD, 0, 1))[:, None]
def hunch(k):
    d = np.zeros((N, 3)); d[:, 2] = k * S(.30, .80, Y); d[:, 1] = -k * .35 * S(.45, .85, Y); return d
def droop(k):
    w = S(.05, .17, AX) * S(.40, .55, Y) * (1 - np.clip(HEAD, 0, 1)) + 0
    a = np.maximum(bones(ARM[0]), bones(ARM[1])); w = np.maximum(w * TORSO, a); d = np.zeros((N, 3)); d[:, 1] = -k * w; return d
nip = P[(AX > .05) & (AX < .11) & (Y > .28) & (Y < .48)]; nip = nip[nip[:, 2].argmax()]
def chest(v, s=(.055, .06, .08)):
    w = np.exp(-((AX - abs(nip[0])) / s[0]) ** 2 - ((Y - nip[1]) / s[1]) ** 2 - ((Z - nip[2]) / s[2]) ** 2) * TORSO
    return np.stack([SX * v[0] * w, v[1] * w, v[2] * w], 1)

F = {}
def G(id_, nome, grupo, d, neg=None): F[id_] = (nome, grupo, d, -d if neg is None else neg)
# ---- formato do rosto
G("tempora", "Têmporas", "Formato", bump([((.064, .765, .09), (.018, .03, .035), (.0065, 0, 0))]))
G("topo", "Altura do crânio", "Formato", bump([((0, .85, .02), (.09, .05, .10), (0, .016, 0))]))
G("nuca", "Volume da nuca", "Formato", bump([((0, .75, -.08), (.07, .06, .04), (0, 0, -.013))]))
G("testa_proj", "Testa para a frente", "Formato", bump([((0, .795, .14), (.055, .03, .04), (0, 0, .0075))]))
G("maca_alt", "Altura das maçãs", "Formato", bump([((.047, .702, .125), (.018, .016, .03), (0, .0055, .0012))]))
G("bochecha_baixa", "Bochecha caída", "Formato", bump([((.045, .655, .11), (.017, .018, .03), (.003, -.005, .003))]))
G("covinha", "Covinhas", "Formato", bump([((.040, .668, .135), (.0065, .0075, .018), (0, 0, -.0032))]))
G("maxilar_ang", "Ângulo da mandíbula", "Formato", bump([((.060, .648, .055), (.016, .018, .03), (.0065, -.003, 0))]))
G("maxilar_alt", "Altura da mandíbula", "Formato", bump([((.045, .632, .08), (.025, .017, .04), (0, -.0065, 0))]))
G("queixo_comp", "Comprimento do queixo", "Formato", bump([((0, .622, .13), (.028, .016, .035), (0, -.009, 0))]))
G("queixo_ponta", "Queixo pontudo ou quadrado", "Formato", bump([((.021, .625, .125), (.012, .013, .03), (-.0045, .0008, .0006))]))
G("queixo_furo", "Furinho no queixo", "Formato", bump([((0, .629, .14), (.0045, .0085, .02), (0, 0, -.0036)), ((.0085, .629, .14), (.005, .008, .02), (0, 0, .0012))]))
G("papada", "Papada", "Formato", bump([((0, .612, .095), (.036, .017, .035), (0, -.0095, .0035))]))
# ---- olhos
G("olho_alt", "Altura dos olhos", "Olhos", bump([((.032, .729, .15), (.021, .016, .03), (0, .0042, 0))]))
G("olho_larg", "Largura dos olhos", "Olhos", bump([((.0465, .728, .15), (.008, .010, .02), (.0032, 0, -.0006))]))
G("olho_abert", "Abertura dos olhos", "Olhos", bump([((.032, .7425, .16), (.013, .0055, .014), (0, .0021, 0)), ((.032, .7165, .16), (.013, .005, .014), (0, -.0012, 0))]))
G("olho_interno", "Canto de dentro", "Olhos", bump([((.0185, .7265, .152), (.006, .006, .015), (0, .0026, 0))]))
G("palpebra_caida", "Pálpebra caída", "Olhos", bump([((.037, .7475, .155), (.015, .0055, .015), (.0006, -.0024, .0014))]))
G("bolsa", "Bolsa sob os olhos", "Olhos", bump([((.032, .7095, .15), (.014, .0052, .015), (0, -.0004, .0026))]))
G("sobr_alt", "Altura da sobrancelha", "Olhos", bump([((.032, .757, .15), (.024, .0095, .025), (0, .0048, 0))]))
G("sobr_arco", "Arco da sobrancelha", "Olhos", bump([((.042, .758, .145), (.0095, .008, .025), (0, .0042, 0))]))
G("sobr_interna", "Sobrancelha por dentro", "Olhos", bump([((.014, .754, .15), (.009, .0085, .02), (0, .0038, 0))]))
G("sobr_junta", "Distância entre as sobrancelhas", "Olhos", bump([((.014, .753, .15), (.010, .008, .02), (.0032, 0, 0))]))
# ---- nariz
G("nariz_alt", "Altura do nariz", "Nariz", bump([((0, .692, .16), (.020, .013, .03), (0, .0052, 0))]))
G("nariz_emp", "Ponta empinada", "Nariz", bump([((0, .691, .167), (.010, .009, .014), (0, .0052, .0008))]))
G("nariz_proj", "Projeção do nariz", "Nariz", bump([((0, .694, .165), (.013, .016, .03), (0, 0, .0075))]))
G("nariz_bola", "Ponta redonda", "Nariz", around(0, .691, .160, (.013, .010, .016), .34, (1, .7, .4)))
G("narina_larg", "Largura das narinas", "Nariz", bump([((.0148, .6885, .15), (.0062, .008, .013), (.0036, 0, 0))]))
G("narina_alt", "Altura das narinas", "Nariz", bump([((.0148, .6885, .15), (.0065, .0065, .013), (0, .0030, 0))]))
G("nariz_dorso", "Largura do dorso", "Nariz", bump([((.0085, .715, .15), (.0058, .017, .014), (.0032, 0, .0004))]))
G("nariz_raiz", "Raiz do nariz", "Nariz", bump([((0, .7335, .15), (.011, .011, .016), (0, 0, .0046))]))
G("nariz_curva", "Dorso curvo", "Nariz", bump([((0, .711, .158), (.0088, .011, .016), (0, 0, .0036))]))
# ---- boca
G("boca_alt", "Altura da boca", "Boca", bump([((0, .661, .145), (.034, .014, .03), (0, .0046, 0))]))
G("boca_proj", "Boca para a frente", "Boca", bump([((0, .661, .15), (.026, .017, .03), (0, 0, .0062))]))
G("boca_cantos", "Cantos da boca", "Boca", bump([((.0245, .6605, .14), (.0075, .0065, .018), (0, .0036, -.0003))]))
G("cupido", "Arco do cupido", "Boca", bump([((.0065, .6712, .157), (.0042, .0036, .012), (0, .0021, .0004)), ((0, .6712, .157), (.0028, .0036, .012), (0, -.0014, 0))]))
G("labio_meio", "Lábios cheios no meio", "Boca", bump([((0, .6565, .157), (.0095, .0062, .012), (0, -.0012, .0030)), ((0, .6675, .158), (.0095, .005, .012), (0, .0008, .0021))]))
G("filtro", "Sulco acima do lábio", "Boca", bump([((0, .6775, .156), (.0030, .0062, .012), (0, 0, -.0024)), ((.0052, .6775, .156), (.0030, .0062, .012), (0, 0, .0009))]))
G("labio_rec", "Queixo recuado sob o lábio", "Boca", bump([((0, .643, .147), (.019, .0072, .018), (0, 0, -.0036))]))
# ---- orelhas
G("orelha_alt", "Altura das orelhas", "Orelhas", bump([((.077, .708, .05), (.014, .030, .025), (0, .0075, 0))]))
G("orelha_ponta", "Orelha pontuda", "Orelhas", bump([((.082, .735, .045), (.010, .010, .015), (.0010, .0058, -.0018))]))
G("lobulo", "Lóbulo", "Orelhas", bump([((.071, .683, .052), (.0085, .0085, .013), (.0006, -.0046, 0))]))
# ---- assimetria (ninguém tem os dois lados iguais)
G("assim_olho", "Olhos desnivelados", "Assimetria", bump([((.032, .729, .15), (.021, .015, .03), (0, .0024, 0))], 1))
G("assim_sobr", "Sobrancelha desigual", "Assimetria", bump([((.034, .757, .15), (.022, .009, .025), (0, .0034, 0))], 1))
G("assim_nariz", "Desvio do nariz", "Assimetria", (lambda d: d)(np.stack([.0036 * np.exp(-(X / .022) ** 2 - ((Y - .696) / .018) ** 2 - ((Z - .16) / .025) ** 2), 0 * X, 0 * X], 1)))
G("assim_boca", "Boca de lado", "Assimetria", bump([((.022, .661, .142), (.012, .009, .02), (0, .0030, 0))], 1))
G("assim_queixo", "Mandíbula desigual", "Assimetria", bump([((.050, .642, .075), (.022, .022, .04), (.0042, -.0012, 0))], 1))
# ---- corpo
G("cabeca_tam", "Tamanho da cabeça", "Proporção", head(.075))
G("pernas_comp", "Comprimento das pernas", "Proporção", legs(.085))
G("bracos_comp", "Comprimento dos braços", "Proporção", arm_len(.075))
G("maos_tam", "Tamanho das mãos", "Proporção", end_scale("hand", ([8] + list(range(30, 45)), [12] + list(range(45, 60))), .13))
G("pes_tam", "Tamanho dos pés", "Proporção", end_scale("ankle", ([15, 28], [18, 29]), .12))
G("corcunda", "Postura curvada", "Proporção", hunch(.030), hunch(-.012))
G("ombro_caido", "Ombros caídos", "Proporção", droop(.022))
nk = np.clip(bones([3]) * 1.3, 0, 1)
G("pescoco_gros", "Grossura do pescoço", "Tronco", np.stack([X, 0 * X, Z - .01], 1) * (.17 * nk)[:, None])
G("trapezio", "Trapézio", "Tronco", (lambda w: np.stack([0 * X, .020 * w, 0 * X], 1))(np.exp(-((AX - .065) / .038) ** 2 - ((Y - .565) / .035) ** 2 - ((Z - .0) / .06) ** 2) * TORSO))
G("costas", "Largura das costas", "Tronco", torso(.40, .12, .085, 0, .007))
G("peitoral", "Peitoral", "Tronco", chest((0, .001, .016), (.060, .050, .09)))
G("busto_alt", "Altura do peito", "Tronco", chest((0, .016, 0)))
G("busto_sep", "Separação do peito", "Tronco", chest((.010, 0, 0)))
G("flanco", "Gordura na cintura", "Tronco", torso(.145, .055, .16, .006, .006))
G("barriga_baixa", "Barriga baixa", "Tronco", torso(.075, .055, .02, .026, 0, 0, .10))
G("barriga_alta", "Estômago alto", "Tronco", torso(.245, .055, .03, .024, 0, 0, .10))
G("culote", "Culote", "Pernas", limb("upper-leg", "knee", ([13], [16]), .15, mid(.16, .2)))
G("coxa", "Coxas", "Pernas", limb("upper-leg", "knee", ([13], [16]), .17, mid(.42, .36)))
G("joelho", "Joelhos", "Pernas", limb("upper-leg", "knee", ([13, 14], [16, 17]), .12, mid(1.0, .14)))
G("panturrilha", "Panturrilhas", "Pernas", limb("knee", "ankle", ([14], [17]), .20, mid(.30, .25)))
G("tornozelo", "Tornozelos", "Pernas", limb("knee", "ankle", ([14], [17]), .11, mid(.84, .13)))
G("deltoide", "Ombros redondos", "Braços", limb("shoulder", "elbow", ([5, 6], [9, 10]), .19, mid(.12, .24)))
G("braco_gros", "Grossura do braço", "Braços", limb("shoulder", "elbow", ([6], [10]), .19, mid(.55, .34)))
G("antebraco", "Antebraços", "Braços", limb("elbow", "hand", ([7], [11]), .18, mid(.28, .32)))
G("punho", "Punhos", "Braços", limb("elbow", "hand", ([7, 8], [11, 12]), .13, mid(.95, .14)))

# ---- escultura de base: entra sempre (avatar_body.target_weights), não aparece no criador
def sculpt(jaw, chin_w, chin_y, temple, thin):
    """Tira a cabeça quadrada da malha base: testa que arredonda para a têmpora, mandíbula que afina até o queixo e
    lábio com arco do cupido que afina até o canto."""
    hd = np.clip(HEAD * 1.5, 0, 1); d = np.zeros((N, 3))
    # testa: a quina vira curva (recua e entra), some antes do olho e atrás da orelha
    up = S(.738, .782, Y) * (1 - S(.835, .875, Y)); front = S(.035, .085, Z)
    out = np.clip(AX - .030, 0, None)
    d[:, 0] -= SX * out * temple * up * S(.0, .06, Z) * hd
    d[:, 2] -= np.minimum(out * out * 4.2, .009) * up * front * hd
    # mandíbula: mais estreita quanto mais baixo, sem apertar o pescoço
    low = 1 - S(.622, .700, Y); ahead = S(-.012, .055, Z) * S(.565, .612, Y)
    d[:, 0] -= X * jaw * low * ahead * hd
    c = np.exp(-((Y - .624) / .020) ** 2 - ((Z - .125) / .04) ** 2) * hd
    d[:, 0] -= X * chin_w * c
    k = np.exp(-(X / .024) ** 2 - ((Y - .621) / .015) ** 2 - ((Z - .13) / .035) ** 2) * hd
    d[:, 1] -= chin_y * k; d[:, 2] += .0022 * k
    # lábios: altura cheia no meio, metade perto do canto; dois picos e o vale do cupido
    u = AX / .0245; dy = Y - .6613; near = np.exp(-(np.clip(np.abs(dy) - .011, 0, None) / .006) ** 2) * S(.125, .140, Z) * hd * (1 - S(1.05, 1.7, u))
    keep = np.where(dy > 0, 1 - (1 - .56) * S(.30, .98, u), 1 - (1 - .52) * S(.22, .98, u)) * thin
    d[:, 1] += dy * (keep - 1) * near
    edge = np.exp(-((Y - .6700) / .0034) ** 2) * S(.148, .154, Z) * hd
    d[:, 1] += (.0013 * np.exp(-((AX - .0058) / .0030) ** 2) - .0013 * np.exp(-(X / .0026) ** 2)) * edge
    d[:, 2] += .0006 * np.exp(-((AX - .0050) / .0030) ** 2) * edge
    # canto da boca entra de leve: acaba a boca de sapo
    d += np.stack([-SX * .0012, 0 * X, 0 * X - .0008], 1) * (np.exp(-((AX - .0245) / .006) ** 2 - (dy / .006) ** 2) * S(.120, .135, Z) * hd)[:, None]
    for sd, ix in EYE.items(): d[ix] = 0
    return d
BASE = {"base_f": sculpt(.115, .09, .0032, .105, .94), "base_m": sculpt(.070, .045, .0030, .095, .97)}
F.update({k: (k, "", d, -d) for k, d in BASE.items()})

tri = np.array(m["partes"]["pele"]["tri"]).reshape(-1, 3); pv = np.array(m["partes"]["pele"]["v"]); T = pv[tri]
def nor(Q): a = Q[T]; n = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]); return n, np.linalg.norm(n, axis=1)
n0, l0 = nor(P); ok = l0 > 1e-9
index, blob, off = {}, bytearray(), 0; conf = {"_doc": "Formas extras do criador de personagem (tools/reality/gerar_formas.py). Na aparência: looks.formas = {id: -1..1}.", "formas": {}}; bad = 0
rt = np.dtype([("i", "<u2"), ("d", "<i2", 3)])
for k, (nome, grupo, dp, dn) in F.items():
    worst = 1.0
    for pole, d in ((("mais", dp),) if k in BASE else (("menos", dn), ("mais", dp))):
        n1, l1 = nor(P + d); c = (n0 * n1).sum(1)[ok] / (l0[ok] * np.maximum(l1[ok], 1e-12)); worst = min(worst, float(c.min())); flips = int((c < 0).sum()); bad += flips
        if flips: print("VIRA", k, pole, flips)
        ix = np.nonzero(np.abs(d).max(1) > 2.6e-5)[0]; r = np.zeros(len(ix), rt); r["i"] = ix; r["d"] = np.round(d[ix] / 5e-5)
        index["vig/%s-%s" % (k, pole)] = [off, len(ix)]; blob += r.tobytes(); off += len(ix)
    if k not in BASE: conf["formas"][k] = {"nome": nome, "grupo": grupo}
    print("%-15s %-12s vértices %5d desloc. máx %.1f mm giro mín %.2f" % (k, grupo, len(ix), np.linalg.norm(dp, axis=1).max() * 1000, worst))
os.makedirs(R + "assets/reality/corpos", exist_ok=True)
open(R + "assets/reality/corpos/formas.bin", "wb").write(bytes(blob))
json.dump(index, open(R + "assets/reality/corpos/formas_indice.json", "w"))
json.dump(conf, open(R + "data/reality/formas.json", "w", encoding="utf8"), ensure_ascii=False, indent=1)
print(len(F), "formas,", len(blob) // 1024, "KB, triângulos do avesso:", bad)
