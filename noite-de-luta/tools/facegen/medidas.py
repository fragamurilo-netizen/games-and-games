"""Deslocamento de cada ponto da malha por medida do rosto. As 45 primeiras são as de 2026-12, com a mesma conta:
os saves guardam esses números. `campos(C)` recebe a malha média em unidades e devolve nomes e vetores."""
import numpy as np


def campos(C):
    X, Y = C[:, 0].astype(float), C[:, 1].astype(float)
    CX = 513.0
    OLHO = [(410.0, 394.0), (614.0, 394.0)]
    NOMES, CAMPOS = [], []


    def g(cx, cy, sx, sy, x=X, y=Y):
        return np.exp(-((x - cx) / sx) ** 2 - ((y - cy) / sy) ** 2)


    def deg(a, b, v):
        t = np.clip((v - a) / (b - a), 0, 1)
        return t * t * (3 - 2 * t)


    def modo(nome, dx=0.0, dy=0.0):
        NOMES.append(nome)
        CAMPOS.append(np.stack([np.zeros_like(X) + dx, np.zeros_like(X) + dy], 1))


    def olhos(f):
        """Soma um campo local dos dois olhos. f(lado, x relativo, y relativo) -> (dx, dy); lado aponta para fora."""
        dx, dy = np.zeros_like(X), np.zeros_like(X)
        for lado, (cx, cy) in zip((-1, 1), OLHO):
            a, b = f(lado, (X - cx) * lado, Y - cy)
            dx, dy = dx + a, dy + b
        return dx, dy


    R = X - CX
    FACE = 1 - deg(1.0, 1.75, np.hypot(R / 245, (Y - 520) / 300))          # some fora da cabeça
    CABECA = 1 - deg(1.25, 2.0, np.hypot(R / 245, (Y - 480) / 330))
    LADO_R = np.clip(R / 230, -1.3, 1.3)
    GARGANTA = deg(800, 880, Y)

    # ---- olhos ----
    modo("olho_larg", *olhos(lambda s, u, v: (s * u * .15 * np.exp(-(u / 62) ** 2 - (v / 34) ** 2), 0 * u)))
    modo("olho_alt", *olhos(lambda s, u, v: (0 * u, np.clip(v, -26, 26) * .30 * np.exp(-(u / 48) ** 2 - (v / 26) ** 2))))
    modo("olho_dist", *olhos(lambda s, u, v: (s * 9.0 * np.exp(-((u + 4) / 84) ** 2 - ((v + 16) / 76) ** 2), 0 * u)))
    modo("olho_incl", *olhos(lambda s, u, v: (0 * u, -u * .11 * np.exp(-(u / 66) ** 2 - (v / 36) ** 2))))
    modo("olho_y", 0, 10 * (g(410, 380, 110, 78) + g(614, 380, 110, 78)).clip(0, 1))
    modo("palpebra", *olhos(lambda s, u, v: (0 * u, 5.5 * np.exp(-(u / 46) ** 2 - ((v + 11) / 9) ** 2))))
    modo("canto", *olhos(lambda s, u, v: (0 * u, -5.0 * np.exp(-((u - 44) / 26) ** 2 - (v / 22) ** 2))))
    modo("aperto", *olhos(lambda s, u, v: (0 * u, 5.0 * np.exp(-(u / 50) ** 2 - ((v + 10) / 9) ** 2) - 3.4 * np.exp(-(u / 50) ** 2 - ((v - 17) / 11) ** 2))))
    # ---- sobrancelhas ----
    SB = lambda u, v: np.exp(-((u - 2) / 78) ** 2 - ((v + 48) / 26) ** 2)
    modo("sobr_arco", *olhos(lambda s, u, v: (0 * u, (-7.5 * np.exp(-((u - 18) / 30) ** 2) + 2.5) * SB(u, v))))
    modo("sobr_esp", *olhos(lambda s, u, v: (0 * u, np.clip(v + 48, -16, 16) * .30 * SB(u, v))))
    modo("sobr_dist", *olhos(lambda s, u, v: (s * 7.5 * np.exp(-((u + 55) / 34) ** 2 - ((v + 40) / 26) ** 2), 0 * u)))
    modo("sobr_incl", *olhos(lambda s, u, v: (0 * u, -np.clip(u, -70, 70) * .085 * SB(u, v))))
    modo("sobr_y", *olhos(lambda s, u, v: (0 * u, -8.5 * SB(u, v))))
    # ---- nariz ----
    NZ = deg(385, 430, Y) * (1 - deg(556, 584, Y))
    modo("ponte_larg", R * .26 * np.exp(-(R / 40) ** 2) * g(CX, 440, 999, 58))
    modo("nariz_larg", R * .24 * np.exp(-(R / 86) ** 2) * g(CX, 526, 999, 34))
    modo("ponta", R * .22 * np.exp(-(R / 40) ** 2) * g(CX, 528, 999, 26), (Y - 528) * .16 * np.exp(-(R / 44) ** 2) * g(CX, 528, 999, 28))
    modo("nariz_y", 0, 14 * np.exp(-(R / 92) ** 2) * g(CX, 536, 999, 46))
    modo("asa", 0, -6 * np.exp(-((np.abs(R) - 62) / 22) ** 2) * g(CX, 524, 999, 24))
    modo("desvio", 26 * np.exp(-(R / 52) ** 2) * g(CX, 486, 999, 42) + 8 * np.exp(-(R / 60) ** 2) * g(CX, 530, 999, 30))
    modo("giba", 5 * np.sign(R) * np.exp(-((np.abs(R) - 20) / 16) ** 2) * g(CX, 450, 999, 22))
    # ---- boca ----
    modo("boca_larg", R * .16 * np.exp(-(R / 128) ** 2) * g(CX, 629, 999, 34))
    modo("labio_s", 0, -7.0 * np.exp(-(R / 74) ** 2) * g(CX, 606, 999, 13))
    modo("labio_i", 0, 8.5 * np.exp(-(R / 66) ** 2) * g(CX, 656, 999, 15))
    modo("arco_cup", np.sign(R) * 4 * np.exp(-((np.abs(R) - 20) / 16) ** 2) * g(CX, 602, 999, 14), 2.2 * np.exp(-(R / 14) ** 2) * g(CX, 602, 999, 12))
    modo("boca_y", 0, 12 * np.exp(-(R / 150) ** 2) * g(CX, 632, 999, 56))
    CANTO_B = np.exp(-((np.abs(R) - 88) / 30) ** 2) * g(CX, 628, 999, 24)
    modo("sorriso", np.sign(R) * 8 * CANTO_B, -9 * CANTO_B + 1.8 * np.exp(-(R / 50) ** 2) * g(CX, 632, 999, 20) - 3 * np.exp(-((np.abs(R) - 120) / 50) ** 2) * g(CX, 540, 999, 46))
    modo("meio_sorriso", 5 * np.exp(-((R - 88) / 30) ** 2) * g(CX, 628, 999, 24), -9 * np.exp(-((R - 88) / 32) ** 2) * g(CX, 628, 999, 24))
    # ---- maxilar e queixo ----
    BAIXO = deg(500, 680, Y) * (1 - GARGANTA)
    modo("maxilar", R * .092 * deg(520, 668, Y) * (1 - deg(748, 830, Y) * .8) * CABECA)
    modo("maxilar_y", 0, 14 * np.exp(-((np.abs(R) - 185) / 70) ** 2) * g(CX, 660, 999, 66))
    modo("queixo_larg", R * .20 * np.exp(-(R / 120) ** 2) * g(CX, 752, 999, 46))
    modo("queixo_quad", np.sign(R) * 10 * np.exp(-((np.abs(R) - 74) / 40) ** 2) * g(CX, 762, 999, 32), 9 * np.exp(-((np.abs(R) - 74) / 40) ** 2) * g(CX, 762, 999, 34))
    modo("queixo_y", 0, 22 * deg(655, 775, Y) * (1 - .55 * deg(800, 1000, Y)))
    modo("queixo_lado", 9 * deg(620, 770, Y) * (1 - deg(800, 900, Y)) * np.exp(-(R / 190) ** 2))
    # ---- bochechas, têmporas e crânio ----
    modo("malar_larg", np.sign(R) * 10 * np.exp(-((np.abs(R) - 225) / 78) ** 2) * g(CX, 470, 999, 74))
    modo("malar_y", 0, -8 * np.exp(-((np.abs(R) - 165) / 70) ** 2) * g(CX, 480, 999, 62))
    modo("bochecha", np.sign(R) * 15 * np.exp(-((np.abs(R) - 205) / 80) ** 2) * g(CX, 590, 999, 82), 4 * np.exp(-((np.abs(R) - 150) / 80) ** 2) * g(CX, 640, 999, 60))
    modo("testa_larg", R * .055 * (1 - deg(300, 430, Y)) * CABECA)
    modo("testa_alt", 0, -17 * (1 - deg(130, 350, Y)) * CABECA)
    modo("rosto_larg", R * .058 * CABECA * (1 - GARGANTA * .7))
    modo("rosto_alt", 0, (Y - 400) * .040 * CABECA)
    # ---- orelhas e pescoço ----
    OR = lambda: np.exp(-((np.abs(R) - 285) / 34) ** 2 - ((Y - 470) / 125) ** 2)
    modo("orelha_fora", np.sign(R) * 13 * np.exp(-((np.abs(R) - 298) / 32) ** 2 - ((Y - 455) / 95) ** 2))
    modo("orelha_tam", 0, (Y - 480) * .13 * OR())
    modo("orelha_lobulo", 0, 11 * np.exp(-((np.abs(R) - 258) / 30) ** 2 - ((Y - 582) / 30) ** 2))
    modo("pescoco", np.sign(R) * 30 * np.exp(-((np.abs(R) - 232) / 95) ** 2) * deg(700, 830, Y))
    modo("papada", 0, 15 * np.exp(-(R / 150) ** 2) * g(CX, 806, 999, 34))
    # ---- crânio, têmporas, pescoço e ombros: entraram com a foto inteira ----
    ALTO = 1 - deg(70, 330, Y)
    modo("cranio_alt", 0, -24 * ALTO * np.exp(-(R / 330) ** 4))
    modo("cranio_larg", R * .060 * (1 - deg(240, 430, Y)) * CABECA)
    modo("cranio_ponta", 0, -13 * np.exp(-(R / 105) ** 2) * (1 - deg(70, 200, Y)) + 6 * np.exp(-((np.abs(R) - 190) / 70) ** 2) * (1 - deg(90, 250, Y)))
    modo("temporas", np.sign(R) * -8 * np.exp(-((np.abs(R) - 232) / 42) ** 2 - ((Y - 318) / 62) ** 2))
    modo("trapezio", 0, -31 * np.exp(-((np.abs(R) - 330) / 150) ** 2) * deg(700, 850, Y) * (1 - .8 * deg(960, 1110, Y)))
    modo("ombro", 0, -30 * deg(260, 520, np.abs(R)) * deg(820, 930, Y) * (1 - .6 * deg(1000, 1120, Y)))
    modo("pescoco_comp", 0, 20 * deg(800, 900, Y) * (1 - .7 * deg(980, 1120, Y)))

    return NOMES, np.stack(CAMPOS)
