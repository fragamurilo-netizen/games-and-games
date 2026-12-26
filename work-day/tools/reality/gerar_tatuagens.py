# Acha, na malha base, onde cada tatuagem cai no mapa da pele: centro, giro, escala e espelhamento.
# Grava assets/shaders/reality_tatuagem_lugares.gdshaderinc e data/reality/pele.json (nomes para o editor).
import json, os, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../"); D = R + "assets/humanos/makehuman/"
m = json.load(open(D + "malha.json", encoding="utf8"))
P = np.frombuffer(open(D + "base.bin", "rb").read(), "<f4").reshape(-1, 3).astype(float)
pt = m["partes"]["pele"]; V = np.array(pt["v"]); UV = np.array(pt["uv"]).reshape(-1, 2); T = np.array(pt["tri"]).reshape(-1, 3)
J = {k: P[v].mean(0) for k, v in m["juntas"].items()}; X = P[V]
N = np.zeros_like(X); fn = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
for k in range(3): np.add.at(N, T[:, k], fn)
# junta as normais das costuras
acc = np.zeros_like(P)
np.add.at(acc, V, N); N = acc[V]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
if (N * (X - X.mean(0))).sum() < 0: N = -N
def on(p, want, up, half=0):
    """Ponto da pele mais perto de p que olha para want."""
    want = np.array(want, float); want /= np.linalg.norm(want); p = np.array(p, float)
    p0 = p; d = np.linalg.norm(X - p, axis=1) + np.where(N @ want > .55, 0, 9) + (np.where(X[:, 0] * half > .006, 0, 9) if half else 0); i = int(d.argmin()); n = N[i]; up = np.array(up, float); up -= n * (up @ n); up /= np.linalg.norm(up); rt = np.cross(up, n)
    # ajuste linear uv -> metros no plano tangente, só com vizinhos da mesma ilha
    q = np.nonzero((np.linalg.norm(X - X[i], axis=1) < .06) & (np.linalg.norm(UV - UV[i], axis=1) < .06) & (N @ n > .3))[0]
    A = UV[q] - UV[i]; B = np.stack([(X[q] - X[i]) @ rt, (X[q] - X[i]) @ up], 1); M, *_ = np.linalg.lstsq(A, B, rcond=None)
    err = np.abs(A @ M - B).mean() * 1000
    return UV[i], M.T, err, len(q), d[i], np.array([(X[i] - p0) @ rt, (X[i] - p0) @ up]) if half else np.zeros(2)
S, E, H = J["l-shoulder"], J["l-elbow"], J["l-hand"]; UL, K, AN = J["l-upper-leg"], J["l-knee"], J["l-ankle"]
arm = (S - E); fore = (E - H); leg = UL - K; shin = K - AN; mir = np.array([-1, 1, 1])
L = {"braco": ("Braço, por fora", S + (E - S) * .42, (.6, .5, 0), arm), "biceps": ("Bíceps", S + (E - S) * .55, (-.2, .1, 1), arm), "antebraco": ("Antebraço, por dentro", E + (H - E) * .48, (.1, -.2, 1), fore), "antebraco_fora": ("Antebraço, por fora", E + (H - E) * .5, (.6, .6, -.2), fore),
     "mao": ("Mão", J["l-hand-3"] if "l-hand-3" in J else H, (.5, .6, .2), fore), "ombro": ("Ombro", S + np.array([.02, .03, 0]), (.7, .6, 0), arm), "escapula": ("Escápula", (.10, .46, -.09), (0, 0, -1), (0, 1, 0)), "peito_lado": ("Peito, no alto", (.085, .47, .10), (0, .1, 1), (0, 1, 0)),
     "costela": ("Costela", (.15, .30, .02), (1, 0, 0), (0, 1, 0)), "quadril": ("Quadril", (.14, .10, .06), (.8, 0, .5), (0, 1, 0)), "coxa": ("Coxa", UL + (K - UL) * .5, (.6, 0, .8), leg), "panturrilha": ("Panturrilha", K + (AN - K) * .35, (.5, 0, -.8), shin), "tornozelo": ("Tornozelo", K + (AN - K) * .88, (1, 0, 0), shin), "pescoco": ("Pescoço, de lado", (.05, .59, .02), (1, 0, .2), (0, 1, 0))}
C = {"nuca": ("Nuca", (0, .575, -.06), (0, .1, -1), (0, 1, 0)), "costas_alto": ("Costas, no alto", (0, .47, -.09), (0, 0, -1), (0, 1, 0)), "costas_meio": ("Meio das costas", (0, .33, -.08), (0, 0, -1), (0, 1, 0)), "lombar": ("Lombar", (0, .15, -.09), (0, 0, -1), (0, 1, 0)), "peito_centro": ("Centro do peito", (0, .44, .10), (0, 0, 1), (0, 1, 0)), "barriga": ("Barriga", (0, .22, .13), (0, 0, 1), (0, 1, 0))}
places = []
for k, (nm, p, w, u) in L.items():
    for sd, sn in ((1, "e"), (-1, "d")):
        f = np.array([sd, 1, 1]); places.append((k + "_" + sn, nm + (" (esquerda)" if sd == 1 else " (direita)"), on(np.array(p) * f, np.array(w) * f, np.array(u) * f)))
for k, (nm, p, w, u) in C.items():
    seam = k in ("nuca", "costas_alto", "costas_meio", "lombar")
    places.append((k, nm, on(p, w, u, 1 if seam else 0), on(p, w, u, -1) if seam else None))
places = [q if len(q) == 4 else q + (None,) for q in places]
A = [q[2] for q in places] + [(q[3] or q[2]) for q in places]
n2 = len(A)
out = "// Gerado por tools/reality/gerar_tatuagens.py. Cada lugar tem dois pedaços (as costas têm uma costura no meio).\n// C = centro no mapa da pele, M = matriz uv -> metros (direita, cima), O = deslocamento do pedaço em metros.\nconst int TAT_N = %d;\n" % len(places)
out += "const vec2 TAT_C[%d] = {%s};\n" % (n2, ", ".join("vec2(%.5f, %.5f)" % tuple(q[0]) for q in A))
out += "const vec4 TAT_M[%d] = {%s};\n" % (n2, ", ".join("vec4(%.4f, %.4f, %.4f, %.4f)" % (q[1][0, 0], q[1][0, 1], q[1][1, 0], q[1][1, 1]) for q in A))
out += "const vec2 TAT_O[%d] = {%s};\n" % (n2, ", ".join("vec2(%.4f, %.4f)" % tuple(q[5]) for q in A))
open(R + "assets/shaders/reality_tatuagem_lugares.gdshaderinc", "w", encoding="utf8", newline="\n").write(out)
for id_, nm, q, q2 in places:
    for z in (q, q2):
        if z is not None: print("%-16s uv %.3f %.3f erro %.1f mm viz %d desl %s det %+.2f" % (id_, z[0][0], z[0][1], z[2], z[3], np.round(z[5], 3), np.linalg.det(z[1])))
DES = ["estrela", "coracao", "ancora", "rosa", "tribal", "onda", "sol", "lua", "borboleta", "seta", "triangulos", "mandala", "escrita", "folha", "raio", "olho", "faixa", "cobra"]
NM = ["Estrela", "Coração", "Âncora", "Rosa", "Tribal", "Onda", "Sol", "Lua", "Borboleta", "Seta", "Triângulos", "Mandala", "Escrita", "Folha", "Raio", "Olho", "Faixa", "Cobra"]
json.dump({"_doc": "Detalhes de pele do criador. A ordem de 'desenhos' e 'lugares' é a do shader reality_body (não reordenar).", "desenhos": [[a, b] for a, b in zip(DES, NM)], "lugares": [[q[0], q[1]] for q in places],
  "cicatrizes": [["", "Nenhuma"], ["sobrancelha", "Sobrancelha"], ["bochecha", "Bochecha"], ["queixo", "Queixo"], ["labio", "Lábio"], ["testa", "Testa"], ["nariz", "Nariz"]],
  "delineado": [["", "Sem"], ["fino", "Fino"], ["gatinho", "Gatinho"], ["grosso", "Grosso"], ["esfumado", "Esfumado"]], "tinta": [["preto", "Preto"], ["vermelho", "Vermelho"], ["azul", "Azul"], ["verde", "Verde"], ["colorida", "Colorida"]]}, open(R + "data/reality/pele.json", "w", encoding="utf8"), ensure_ascii=False, indent=1)
