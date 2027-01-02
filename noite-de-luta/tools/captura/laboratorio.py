#!/usr/bin/env python3
"""Lê o que `tools/laboratorio_luta.gd` gravou: mede bacia, pés e juntas de quem luta em pé e desenha folhas de esqueleto.

  laboratorio.py medir PASTA/caso.bin [...]            tabela por atleta
  laboratorio.py folha PASTA/caso.bin SAIDA.png [de ate cada quem]   esqueleto de lado e de cima, quadro a quadro
  laboratorio.py piores PASTA/caso.bin [n]             os instantes em que cada medida ficou pior
  laboratorio.py torto PASTA/caso.bin [...]            braço e perna que rolam de um quadro para o outro, pé virado para trás e
                                                       junta além do que um corpo alcança, com o lance em que aconteceu

Um quadro tem 10 números da cena e 155 por atleta: 17 pontos finais, 17 antes do assentar, 5 eixos, o rolamento de 10 ossos
e 8 números soltos. Os pés são medidos na lona de verdade, que gira embaixo da dupla.
"""
import json
import sys

import numpy as np

HIP, NECK, HEAD, SH, EL, WR, HP, KN, AN, TO = 0, 1, 2, 3, 5, 7, 9, 11, 13, 15
CM = 25.974  # centímetros por unidade do corpo (AthleteAnatomy.CM)
FPS = 60.0
KINDS = ["", "pausa", "move", "estudo", "golpe", "gnp", "queda", "clinch", "levanta", "kd", "fim", "passa", "repoe", "fin", "aperta", "escapa", "troca", "empurra", "solta", "raspa"]


OWNERS = ["desenho", "base", "canto", "clinch", "chao", "levanta", "solto", "fim", "?"]


class Take:
    def __init__(self, path):
        raw = np.fromfile(path, dtype="<f4").reshape(-1, 320)
        self.path = path
        self.n = len(raw)
        self.scene = raw[:, :10]
        self.kind = self.scene[:, 0].astype(int)
        self.side = self.scene[:, 1].astype(int)
        self.p = self.scene[:, 2]
        self.act = self.scene[:, 3].astype(int)
        self.pos = self.scene[:, 4].astype(int)
        self.replay = self.scene[:, 5] > 0.5
        self.holding = self.scene[:, 6] > 0.5
        self.ended = self.scene[:, 7] > 0.5
        self.mat = self.scene[:, 8:10]
        body = raw[:, 10:].reshape(self.n, 2, 155)
        self.pts = body[:, :, :51].reshape(self.n, 2, 17, 3)
        self.pre = body[:, :, 51:102].reshape(self.n, 2, 17, 3)
        self.axes = body[:, :, 102:117].reshape(self.n, 2, 5, 3)
        self.roll = body[:, :, 117:147].reshape(self.n, 2, 10, 3)
        self.extra = body[:, :, 147:155]
        # A lona gira e anda embaixo da dupla: estes são os pontos no octógono de verdade.
        c, s = np.cos(self.mat[:, 0]), np.sin(self.mat[:, 0])
        q = self.pts.copy()
        q[..., 2] += self.mat[:, 1][:, None, None]
        x, z = q[..., 0].copy(), q[..., 2].copy()
        q[..., 0] = x * c[:, None, None] + z * s[:, None, None]
        q[..., 2] = -x * s[:, None, None] + z * c[:, None, None]
        self.floor = q
        self.info = json.load(open(path[:-4] + ".json"))
        self.bones = np.array(self.info["ossos"])


def turn(a, b):
    """Produto vetorial no plano."""
    return a[0] * b[1] - a[1] * b[0]


def norm(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)


# Massa de cada pedaço do corpo e onde fica o centro dele, entre duas juntas (de Leva).
def com(p):
    """Centro de massa de cada quadro, `p` com a forma (..., 17, 3)."""
    parts = [(0.435, p[..., HIP, :] * 0.45 + p[..., NECK, :] * 0.55), (0.069, p[..., HEAD, :])]
    for s in (0, 1):
        parts.append((0.027, p[..., SH + s, :] * 0.56 + p[..., EL + s, :] * 0.44))
        parts.append((0.022, p[..., EL + s, :] * 0.5 + p[..., WR + s, :] * 0.5))
        parts.append((0.142, p[..., HP + s, :] * 0.59 + p[..., KN + s, :] * 0.41))
        parts.append((0.043, p[..., KN + s, :] * 0.56 + p[..., AN + s, :] * 0.44))
        parts.append((0.014, p[..., AN + s, :] * 0.5 + p[..., TO + s, :] * 0.5))
    total = sum(w for w, _ in parts)
    return sum(w * v for w, v in parts) / total


def hull_gap(point, feet):
    """Distância (com sinal: negativo dentro) de `point` até o polígono dos apoios, no plano da lona."""
    pts = np.array(feet)
    if len(pts) == 0:
        return np.nan
    if len(pts) < 3:
        return np.linalg.norm(pts - point, axis=1).min()
    c = pts.mean(axis=0)
    # fecho convexo simples
    order = sorted(map(tuple, pts))
    def half(seq):
        out = []
        for q in seq:
            while len(out) >= 2 and turn(np.subtract(out[-1], out[-2]), np.subtract(q, out[-2])) <= 0:
                out.pop()
            out.append(q)
        return out
    lo, up = half(order), half(order[::-1])
    hull = np.array(lo[:-1] + up[:-1])
    if len(hull) < 3:
        return np.linalg.norm(pts - point, axis=1).min()
    inside, best = True, 1e9
    for a, b in zip(hull, np.roll(hull, -1, axis=0)):
        e = b - a
        t = np.clip(np.dot(point - a, e) / max(np.dot(e, e), 1e-9), 0, 1)
        best = min(best, np.linalg.norm(point - (a + e * t)))
        if turn(e, point - a) < 0:
            inside = False
    return -best if inside else best


def standing(t, i):
    """Quadros em que o atleta está de pé, solto, sem queda nem nocaute."""
    ok = (t.pos == 0) & ~t.replay & ~t.holding & ~t.ended & (t.extra[:, i, 4] < 0.5)
    falls = np.isin(t.kind, [KINDS.index(k) for k in ("queda", "clinch", "levanta", "kd", "fim")])
    return ok & ~falls


def measure(t, i):
    p = t.pts[:, i]
    n = t.n
    legs = t.bones[i][3] + t.bones[i][4]
    u = t.bones[i][5]
    leg = legs * u
    foe = t.pts[:, 1 - i, HIP]
    fw = (foe - p[:, HIP]) * [1, 0, 1]
    fw = norm(fw)
    rt = np.stack([-fw[:, 2], np.zeros(n), fw[:, 0]], axis=1)
    c = com(p)
    out = {}
    out["bacia"] = p[:, HIP, 1] / leg
    low = np.minimum(p[:, [AN, AN + 1], 1], p[:, [TO, TO + 1], 1])
    out["baixo"] = low * CM
    feet = (p[:, [AN, AN + 1]] + p[:, [TO, TO + 1]]) * 0.5
    d = feet[:, 0] - feet[:, 1]
    out["base_c"] = np.abs((d * fw).sum(1)) * CM
    out["base_l"] = np.abs((d * rt).sum(1)) * CM
    out["base"] = np.linalg.norm(d * [1, 0, 1], axis=1) * CM
    gaps = np.full(n, np.nan)
    for k in range(n):
        pts = []
        for s in (0, 1):
            a, o = p[k, AN + s], p[k, TO + s]
            side = norm(np.array([-(o - a)[2], 0, (o - a)[0]])) * 0.2 * u
            if a[1] < 0.28:
                pts += [(a + side)[[0, 2]], (a - side)[[0, 2]]]
            if o[1] < 0.28:
                pts += [(o + side)[[0, 2]], (o - side)[[0, 2]]]
        if pts:
            gaps[k] = hull_gap(c[k][[0, 2]], pts) * CM
        else:
            gaps[k] = 60.0
    out["fora"] = gaps
    knee, hyper, yaw, kneeyaw = [], [], [], []
    for s in (0, 1):
        th = norm(p[:, KN + s] - p[:, HP + s])
        sn = norm(p[:, AN + s] - p[:, KN + s])
        knee.append(np.degrees(np.arccos(np.clip((th * sn).sum(1), -1, 1))))
        foot = norm((p[:, TO + s] - p[:, AN + s]) * [1, 0, 1])
        pel = norm(t.axes[:, i, 0] * [1, 0, 1])
        ang = np.degrees(np.arctan2(pel[:, 0] * foot[:, 2] - pel[:, 2] * foot[:, 0], (pel * foot).sum(1)))
        # para fora é positivo nos dois pés
        yaw.append(ang if s == 0 else -ang)
        bend = p[:, KN + s] - (p[:, HP + s] + p[:, AN + s]) * 0.5
        flat = bend * [1, 0, 1]
        kneeyaw.append(np.degrees(np.arccos(np.clip((norm(flat) * foot).sum(1), -1, 1))) * (np.linalg.norm(flat, axis=1) > 0.25 * u))
    out["joelho"] = np.stack(knee, 1)
    out["pe_giro"] = np.stack(yaw, 1)
    out["pe_joelho"] = np.stack(kneeyaw, 1)
    v = np.zeros((n, 2))
    fl = t.floor[:, i]
    # Pé pisado é o que tem a bola na lona (menos de um centímetro): o que ela anda ali é escorregão. O pé de um passo passa baixo, e não conta.
    ball = fl[:, [TO, TO + 1]]
    fv = np.diff(ball, axis=0) * [1, 0, 1]
    down = ball[:, :, 1] < 0.035
    on = down[1:] & down[:-1]
    v[1:] = np.linalg.norm(fv, axis=2) * on * CM / 100 * FPS
    out["desliza"] = v
    out["pe_ar"] = (low > 0.2).sum(1)
    trunk = norm(p[:, NECK] - p[:, HIP])
    out["tronco"] = np.degrees(np.arctan2((trunk * fw).sum(1), trunk[:, 1]))
    out["tronco_l"] = np.degrees(np.arctan2((trunk * rt).sum(1), trunk[:, 1]))
    jump = np.zeros(n)
    acc = np.zeros((n, 17))
    vel = np.diff(p, axis=0)
    acc[2:] = np.linalg.norm(np.diff(vel, axis=0), axis=2) * CM
    jump[2:] = acc[2:].max(1)
    out["tranco"] = jump
    out["tranco_bacia"] = acc[:, HIP]
    out["com"] = c
    hv = np.zeros(n)
    hv[1:] = np.linalg.norm(np.diff(p[:, HIP] * [1, 0, 1], axis=0), axis=1) * CM / 100 * FPS
    out["vel_bacia"] = hv
    elbow = []
    for s in (0, 1):
        up = norm(p[:, EL + s] - p[:, SH + s])
        fo = norm(p[:, WR + s] - p[:, EL + s])
        elbow.append(np.degrees(np.arccos(np.clip((up * fo).sum(1), -1, 1))))
    out["cotovelo"] = np.stack(elbow, 1)
    out["tras"] = ((c - feet.mean(1)) * fw).sum(1) * CM
    return out


OSSOS = ["braço", "antebraço", "coxa", "canela", "pé"]


def swing(a, b, v):
    """Leva `v` pela menor rotação que leva `a` até `b` (vetores unitários)."""
    axis = np.cross(a, b)
    c = (a * b).sum(-1, keepdims=True)
    return v + np.cross(axis, v) + np.cross(axis, np.cross(axis, v)) / np.maximum(1.0 + c, 1e-3)


def about(axis, a, b):
    """Ângulo com sinal de `a` até `b` em volta de `axis`, em graus."""
    a = a - axis * (a * axis).sum(-1, keepdims=True)
    b = b - axis * (b * axis).sum(-1, keepdims=True)
    return np.degrees(np.arctan2((np.cross(a, b) * axis).sum(-1), (a * b).sum(-1)))


def crooked(t, i):
    """O que um corpo não faz: `rola` é quanto cada osso girou em volta dele mesmo num quadro; `pe` o pé em relação ao joelho;
    `quadril` e `ombro` a rotação da coxa e do braço na junta; `atras` o cotovelo atrás das costas."""
    p = t.pts[:, i]
    n = t.n
    out = {"rola": np.zeros((n, 10)), "pe": np.zeros((n, 2)), "quadril": np.zeros((n, 2)), "ombro": np.zeros((n, 2)), "atras": np.zeros((n, 2))}
    ends = [(SH, EL), (EL, WR), (HP, KN), (KN, AN), (AN, TO)]
    pelvis, chest = norm(t.axes[:, i, 0]), norm(t.axes[:, i, 1])
    up_p = norm(p[:, NECK] - p[:, HIP])
    down = {}
    for name, front in (("p", pelvis), ("c", chest)):
        side = norm(np.cross(up_p, front))
        down[name] = -norm(np.cross(front, side))
    for s in (0, 1):
        lines = []
        for k, (a, b) in enumerate(ends):
            d = norm(p[:, b + s] - p[:, a + s])
            lines.append(d)
            r = t.roll[:, i, s * 5 + k]
            moved = swing(d[:-1], d[1:], r[:-1])
            out["rola"][1:, s * 5 + k] = np.abs(about(d[1:], moved, r[1:]))
        thigh, shin, foot = lines[2], lines[3], lines[4]
        flex = np.degrees(np.arccos(np.clip((thigh * shin).sum(1), -1, 1)))
        knee = np.where((flex > 15)[:, None], norm(thigh - shin), t.roll[:, i, s * 5 + 3])
        across = np.linalg.norm(foot - shin * (foot * shin).sum(1, keepdims=True), axis=1)
        out["pe"][:, s] = np.abs(about(-shin, knee, foot)) * (across > 0.45)
        rest = swing(down["p"], thigh, pelvis)
        out["quadril"][:, s] = np.abs(about(thigh, rest, t.roll[:, i, s * 5 + 2]))
        arm = lines[0]
        rest = swing(down["c"], arm, chest)
        out["ombro"][:, s] = np.abs(about(arm, rest, t.roll[:, i, s * 5]))
        out["atras"][:, s] = np.degrees(np.arcsin(np.clip(-(arm * chest).sum(1), -1, 1)))
    return out


def leaps(path, most=24.0):
    """Saltos: uma junta do tronco que anda mais que `most` centímetros num quadro, na lona de verdade, em qualquer posição."""
    t = Take(path)
    acts = [(a, b) for a, b in t.info["lances"] if "act" in b]
    beats = [(a, b) for a, b in t.info["lances"] if "act" not in b]
    print("==", t.info["nome"], "saltos")
    for i in (0, 1):
        v = np.linalg.norm(np.diff(t.floor[:, i, [HIP, NECK]], axis=0), axis=2).max(1) * CM
        v[t.replay[1:] | t.holding[1:] | t.replay[:-1]] = 0
        last = -99
        for k in np.nonzero(v > most)[0]:
            if k - last > 12:
                now = [x for a, x in acts if a <= (k + 1) / FPS + 0.01][-1:]
                bt = [x for a, x in beats if a <= (k + 1) / FPS + 0.01][-2:]
                print("  %d %.2fs %.0f cm, lance %s, posição %d para %d, últimos %s" % (i, (k + 1) / FPS, v[k:k + 3].max(),
                      (now[0]["act"] + " " + now[0]["k"]) if now else "-", t.pos[k], t.pos[k + 1], [(x["type"], x.get("td", x.get("k", "")), x["pos"]) for x in bt]))
            last = k


LIMITS = {"rola": 22.0, "pe": 62.0, "quadril": 85.0, "ombro": 130.0, "atras": 62.0}


def bent(path, count=7):
    t = Take(path)
    acts = [(a, b) for a, b in t.info["lances"] if "act" in b]
    print("==", t.info["nome"], "%.0f s" % (t.n / FPS))
    for i in (0, 1):
        m = crooked(t, i)
        ok = ~t.replay & ~t.holding
        for key, most in LIMITS.items():
            v = np.where(ok[:, None], m[key], 0.0)
            over = v > most
            picks = []
            for k, b in zip(*np.unravel_index(np.argsort(-v, axis=None)[:4000], v.shape)):
                if v[k, b] <= most:
                    break
                if all(abs(k - o) > 20 or b != c for o, c in picks):
                    picks.append((int(k), int(b)))
                if len(picks) >= count:
                    break
            words = []
            for k, b in picks:
                now = [x for a, x in acts if a <= k / FPS + 0.01][-1:]
                what = "%s%s %s" % (now[0]["act"], "" if now[0]["side"] == i else "*", now[0]["k"]) if now else ""
                part = OSSOS[b % 5] + " " + "de"[b // 5] if key == "rola" else "de"[b]
                words.append("%.2fs %s %.0f (%s, %s)" % (k / FPS, part, v[k, b], what.strip(), OWNERS[int(t.extra[k, i, 5])]))
            print(" %d %-8s %5.2f%% acima de %.0f  %s" % (i, key, 100.0 * over.any(1).sum() / max(ok.sum(), 1), most, " | ".join(words)))


def q(v, *ps):
    v = np.asarray(v, float)
    v = v[np.isfinite(v)]
    return " ".join("%6.1f" % np.percentile(v, x) for x in ps) if len(v) else "   -"


def table(path):
    t = Take(path)
    print("==", t.info["nome"], "%.0f s" % (t.n / FPS), t.info["a"], "x", t.info["b"])
    for i in (0, 1):
        m = measure(t, i)
        ok = standing(t, i)
        busy = np.isin(t.kind, [4, 5]) & (t.side == i)
        free = ok & ~busy
        if free.sum() < 30:
            continue
        print(" atleta %d: em pé %d quadros, golpeando %d" % (i, ok.sum(), (ok & busy).sum()))
        print("   bacia/perna  5 50 95:", "  ".join("%.3f" % np.percentile(m["bacia"][free], x) for x in (1, 5, 50, 95, 99)))
        print("   joelho flexão 5 50 95: esq", q(m["joelho"][free, 0], 5, 50, 95), " dir", q(m["joelho"][free, 1], 5, 50, 95))
        print("   base comprim. 5 50 95:", q(m["base_c"][free], 1, 5, 50, 95, 99), "  largura", q(m["base_l"][free], 1, 5, 50, 95, 99))
        print("   CM fora do apoio (cm) 50 90 95 99:", q(m["fora"][free], 50, 90, 95, 99), "  %% fora: %.1f" % (100 * (m["fora"][free] > 0).mean()))
        print("   CM atrás(-)/frente(+) do meio dos pés 1 5 50 95 99:", q(m["tras"][free], 1, 5, 50, 95, 99))
        print("   tronco à frente 1 5 50 95 99:", q(m["tronco"][free], 1, 5, 50, 95, 99), "  de lado", q(m["tronco_l"][free], 1, 50, 99))
        print("   pé giro 1 50 99: esq", q(m["pe_giro"][free, 0], 1, 50, 99), " dir", q(m["pe_giro"][free, 1], 1, 50, 99), "  pé×joelho 95 99", q(m["pe_joelho"][free], 95, 99))
        print("   desliza m/s 90 99: ", q(m["desliza"][free] * 100, 90, 99), "cm/s;  pés no ar %% um %.1f dois %.1f" % (100 * (m["pe_ar"][free] == 1).mean(), 100 * (m["pe_ar"][free] == 2).mean()))
        print("   tranco por quadro cm 50 95 99 99.9:", q(m["tranco"][free], 50, 95, 99, 99.9), "  bacia", q(m["tranco_bacia"][free], 50, 95, 99, 99.9))
        print("   vel. bacia m/s 50 95 99:", q(m["vel_bacia"][free] * 100, 50, 95, 99), "cm/s")
        v = m["vel_bacia"]
        print("   boca 50 95 99:", q(t.extra[ok, i, 0] * 100, 50, 95, 99))


def worst(path, count=6):
    t = Take(path)
    for i in (0, 1):
        m = measure(t, i)
        ok = standing(t, i)
        for key, sign in (("fora", 1), ("bacia", -1), ("base", 1), ("tronco", 1), ("tronco", -1), ("tranco", 1), ("pe_joelho", 1), ("pe_ar", 1)):
            v = m[key] if m[key].ndim == 1 else m[key].max(1)
            v = np.where(ok & np.isfinite(v), v * sign, -1e9)
            picks = []
            for k in np.argsort(-v):
                if v[k] < -1e8:
                    break
                if all(abs(k - o) > 30 for o in picks):
                    picks.append(int(k))
                if len(picks) >= count:
                    break
            print(i, key, "+" if sign > 0 else "-", " ".join("%.2fs:%.1f" % (k / FPS, v[k] * sign) for k in picks))


BONES = [(HIP, NECK), (NECK, HEAD), (NECK, SH), (NECK, SH + 1), (HIP, HP), (HIP, HP + 1)]
LIMBS = [(SH, EL), (EL, WR), (HP, KN), (KN, AN), (AN, TO)]


def draw(path, out, start=0.0, end=None, step=6, who=-1, pre=False, cell=(230, 260), cols=8):
    """Cada quadro de lado (visto da câmera) e, embaixo, de cima com os pés."""
    from PIL import Image, ImageDraw
    t = Take(path)
    a = int(start * FPS)
    b = t.n if end is None else min(t.n, int(end * FPS))
    frames = list(range(a, b, step))
    w, h = cell
    top = 90
    rows = (len(frames) + cols - 1) // cols
    im = Image.new("RGB", (cols * w, rows * (h + top)), (24, 26, 30))
    dr = ImageDraw.Draw(im)
    src = t.pre if pre else t.pts
    both = who < 0
    k = (w / 11.0) if both else (w / 7.5)
    for n, f in enumerate(frames):
        ox = (n % cols) * w
        oy = (n // cols) * (h + top)
        dr.rectangle([ox, oy, ox + w - 1, oy + h + top - 1], outline=(50, 54, 60))
        mid = src[f, :, HIP].mean(0) if both else src[f, who, HIP]
        ground = oy + h - 18
        dr.line([ox, ground, ox + w, ground], fill=(90, 90, 96))
        for i in (0, 1):
            if not both and i != who:
                continue
            p = src[f, i]
            col = ((255, 110, 100), (110, 165, 255))[i]
            dim = tuple(int(c * 0.55) for c in col)
            xy = lambda q: (ox + w / 2 + (q[0] - mid[0]) * k, ground - q[1] * k)
            near = 0 if p[HP, 2] > p[HP + 1, 2] else 1
            for s in (1 - near, near):
                c = col if s == near else dim
                for u, v in LIMBS:
                    dr.line([xy(p[u + s]), xy(p[v + s])], fill=c, width=3)
            for u, v in BONES:
                dr.line([xy(p[u]), xy(p[v])], fill=(230, 230, 230), width=3)
            hx, hy = xy(p[HEAD])
            r = 0.42 * k
            dr.ellipse([hx - r, hy - r, hx + r, hy + r], outline=(230, 230, 230), width=2)
            hd = t.axes[f, i, 2]
            dr.line([(hx, hy), (hx + hd[0] * k * 0.7, hy - hd[1] * k * 0.7)], fill=(255, 230, 90), width=2)
            cm = com(p)
            cx, cy = xy(cm)
            dr.line([(cx, cy), (cx, ground)], fill=(80, 220, 120))
            # de cima
            ty = oy + h + top / 2
            kt = k * 0.8
            tp = lambda q: (ox + w / 2 + (q[0] - mid[0]) * kt, ty + (q[2] - mid[2]) * kt)
            for s in (0, 1):
                c = col if s == near else dim
                lift = min(p[AN + s, 1], p[TO + s, 1])
                dr.line([tp(p[AN + s]), tp(p[TO + s])], fill=c if lift < 0.2 else (250, 210, 60), width=6)
                dr.line([tp(p[HP + s]), tp(p[AN + s])], fill=(70, 74, 82))
            dr.line([tp(p[HP]), tp(p[HP + 1])], fill=(230, 230, 230), width=3)
            pf = t.axes[f, i, 0]
            x0, y0 = tp(p[HIP])
            dr.line([(x0, y0), (x0 + pf[0] * kt * 0.9, y0 + pf[2] * kt * 0.9)], fill=(255, 255, 255))
            gx, gy = tp(cm)
            dr.ellipse([gx - 3, gy - 3, gx + 3, gy + 3], fill=(80, 220, 120))
        kind = KINDS[t.kind[f]] if 0 <= t.kind[f] < len(KINDS) else "?"
        dr.text((ox + 4, oy + 14), " ".join(OWNERS[int(t.extra[f, i, 5])] for i in ((0, 1) if who < 0 else (who,))), fill=(150, 160, 175))
        dr.text((ox + 4, oy + 2), "%.2fs %s%s %.2f %s" % (f / FPS, kind, t.side[f] if t.side[f] >= 0 else "", t.p[f], ("", "clinch", "chao", "?")[t.pos[f]]), fill=(220, 220, 220))
    im.save(out)
    print(out, im.size)


if __name__ == "__main__":
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "medir":
        for f in args:
            table(f)
    elif cmd == "piores":
        worst(args[0], int(args[1]) if len(args) > 1 else 6)
    elif cmd == "torto":
        for f in args:
            bent(f)
            leaps(f)
    elif cmd == "folha":
        draw(args[0], args[1], float(args[2]) if len(args) > 2 else 0.0, float(args[3]) if len(args) > 3 else None,
             int(args[4]) if len(args) > 4 else 6, int(args[5]) if len(args) > 5 else -1)
