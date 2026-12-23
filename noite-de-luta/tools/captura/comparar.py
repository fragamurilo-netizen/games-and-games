"""Compara a movimentação da luta 3D com a captura de movimento de quem luta boxe de verdade.

    godot --headless --path . --script res://tools/footwork_3d_probe.gd -- --secs=40 --out=/tmp/passos.csv
    python tools/captura/comparar.py /tmp/passos.csv PASTA_DOS_BVH

Distâncias em pernas (coxa mais canela), velocidades em pernas por segundo.
"""
import sys
import numpy as np
from scipy.ndimage import uniform_filter1d
from bvh import load

CLIPES = ["13_17", "13_18", "14_01", "14_02", "14_03", "15_13", "17_10"]
HIP, NECK, HEAD, SH, EL, WR, HP, KN, AN, TO = 0, 1, 2, 3, 5, 7, 9, 11, 13, 15


def medir(P, fps, util=None):
    """P: quadros x 17 x 3, Y para cima."""
    leg = np.median(np.linalg.norm(P[:, HP] - P[:, KN], axis=1) + np.linalg.norm(P[:, KN] - P[:, AN], axis=1))
    P = P / leg
    P = P - [0, np.percentile(P[:, [TO, TO + 1], 1], 5), 0]
    n = len(P)
    ok = np.ones(n, bool) if util is None else util
    d = P[:, AN] - P[:, AN + 1]
    base = np.linalg.norm(d[:, [0, 2]], axis=1)
    hip = P[:, HIP]
    joel = []
    for s in 0, 1:
        a = P[:, HP + s] - P[:, KN + s]; b = P[:, AN + s] - P[:, KN + s]
        c = (a * b).sum(1) / np.linalg.norm(a, axis=1) / np.linalg.norm(b, axis=1)
        joel.append(180 - np.degrees(np.arccos(np.clip(c, -1, 1))))
    joel = np.sort(np.array(joel), axis=0)
    w = max(1, int(round(fps * 0.05)))
    def vel(x):
        v = np.gradient(x, axis=0) * fps
        return uniform_filter1d(v, w, axis=0)
    vh = vel(hip)
    sp = np.linalg.norm(vh[:, [0, 2]], axis=1)
    ac = np.linalg.norm(vel(vh)[:, [0, 2]], axis=1)
    # Peso: onde o quadril cai entre os pés (0 no pé de trás dele, 1 no outro).
    t = ((hip - P[:, AN + 1]) * d)[:, [0, 2]].sum(1) / np.maximum(base, 1e-6) ** 2
    desvio = np.abs(t - 0.5)
    pes, slides, dur, comp, altura = 0, [], [], [], []
    for s in 0, 1:
        pe = (P[:, AN + s] + P[:, TO + s]) / 2
        v = np.linalg.norm(vel(pe)[:, [0, 2]], axis=1)
        anda = v > 0.35
        i = 0
        while i < n:
            if anda[i]:
                j = i
                while j < n and anda[j]:
                    j += 1
                l = np.linalg.norm((pe[min(j, n - 1)] - pe[i])[[0, 2]])
                if l > 0.05 and ok[i]:
                    pes += 1; dur.append((j - i) / fps); comp.append(l)
                    altura.append(pe[i:j, 1].max() - min(pe[i, 1], pe[min(j, n - 1), 1]))
                i = j
            else:
                i += 1
        slides.append(v[(v < 0.35) & ok].mean())
    dy = hip[:, 1] - uniform_filter1d(hip[:, 1], int(fps))
    q = lambda x: "%5.2f %5.2f %5.2f" % tuple(np.percentile(x[ok] if len(x) == n else x, [10, 50, 90]))
    s = ok.sum() / fps
    print("  segundos %.0f" % s)
    print("  base (p10 p50 p90)          ", q(base))
    print("  altura do quadril           ", q(hip[:, 1]))
    print("  joelho mais esticado (graus)", q(joel[0]))
    print("  joelho mais dobrado (graus) ", q(joel[1]))
    print("  peso fora do meio           ", q(desvio))
    print("  velocidade do quadril       ", q(sp), " p99 %.2f máx %.2f" % (np.percentile(sp[ok], 99), sp[ok].max()))
    print("  aceleração do quadril       ", q(ac), " p99 %.1f máx %.1f" % (np.percentile(ac[ok], 99), ac[ok].max()))
    print("  sobe e desce do quadril      %.3f" % dy[ok].std())
    print("  passos por segundo           %.2f" % (pes / s))
    if pes:
        print("  passo: duração %.2f s  comprimento %.2f (p90 %.2f)  altura %.3f" % (np.median(dur), np.median(comp), np.percentile(comp, 90), np.median(altura)))
    print("  deslize do pé parado         %.3f" % np.mean(slides))
    # Quanto o quadril anda com os dois pés no lugar.


def captura(pasta, nome):
    d = load("%s/%s.bvh" % (pasta, nome), 2)
    N = d["names"]; P = d["P"][1:]
    g = lambda k: P[:, N.index(k)]
    L = [(g("LeftUpLeg") + g("RightUpLeg")) / 2, g("Neck1") if "Neck1" in N else g("Neck"), g("Head"),
         g("RightArm"), g("LeftArm"), g("RightForeArm"), g("LeftForeArm"), g("RightHand"), g("LeftHand"),
         g("RightUpLeg"), g("LeftUpLeg"), g("RightLeg"), g("LeftLeg"), g("RightFoot"), g("LeftFoot"), g("RightToeBase"), g("LeftToeBase")]
    return np.stack(L, 1), 1 / d["dt"]


if __name__ == "__main__":
    for c in CLIPES if len(sys.argv) > 2 else []:
        P, fps = captura(sys.argv[2], c)
        print("captura", c); medir(P[60:-60], fps)
    linhas = {}
    for l in open(sys.argv[1]):
        c = l.strip().split(",")
        linhas.setdefault((c[0], c[2]), []).append(c)
    for k, v in linhas.items():
        P = np.array([[float(x) for x in c[9:60]] for c in v]).reshape(-1, 17, 3)
        solto = np.array([c[7] == "solto" and c[3] in ("golpe", "move", "estudo", "pausa", "") for c in v])
        if solto.sum() < 120:
            continue
        print("jogo", k); medir(P, 60.0, solto)
