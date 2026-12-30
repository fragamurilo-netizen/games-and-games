#!/usr/bin/env python3
"""Resume o que tools/luta_viva_probe.gd gravou, em metros e segundos, ao lado do que se vê em luta de verdade.
python3 tools/luta_viva.py /tmp/a.csv [/tmp/b.csv ...] [--golpes]"""
import sys, math, collections
import numpy as np
M = 0.215
HIP, NECK, HEAD, SH, EL, WR, HP, KN, AN, TO = 0, 1, 2, 3, 5, 7, 9, 11, 13, 15
DT = 1 / 60.0
# Referências aproximadas de luta de MMA em pé (transmissão) e de biomecânica do golpe.
REF = {"tentados_min": "14 a 20 (dupla)", "parados": "menos de 25%", "base": "0.65 a 0.95 m", "joelho_f": "30 a 50", "joelho_t": "30 a 55",
       "quadril": "0.35 a 0.7", "cabeca": "0.4 a 0.8", "soco": "0.12 a 0.25 s", "pico_soco": "6 a 10 m/s", "pico_chute": "10 a 16 m/s"}

def load(path):
    beats, rows = [], [[], []]
    meta = [[], []]
    for line in open(path):
        c = line.rstrip("\n").split(",")
        if c[0] == "B":
            beats.append((float(c[1]), c[2], int(c[3]), c[4], c[5], c[6], int(c[7])))
        else:
            i = int(c[2])
            meta[i].append((float(c[1]), c[3], int(c[4]), c[5], float(c[6]), c[7], float(c[8])))
            rows[i].append([float(x) for x in c[9:60]])
    return beats, meta, [np.array(r).reshape(len(r), 17, 3) * M for r in rows]

def bend(a, b, c):
    u, v = a - b, c - b
    k = (u * v).sum(1) / (np.linalg.norm(u, axis=1) * np.linalg.norm(v, axis=1) + 1e-9)
    return 180 - np.degrees(np.arccos(np.clip(k, -1, 1)))

def speed(p, n=2):
    v = np.zeros(len(p))
    v[n:-n] = np.linalg.norm(p[2 * n:] - p[:-2 * n], axis=1) / (2 * n * DT)
    return v

def main():
    files = [a for a in sys.argv[1:] if not a.startswith("--")]
    tot = collections.defaultdict(list)
    for f in files:
        beats, meta, P = load(f)
        blows = [b for b in beats if b[1] == "golpe"]
        t_all = meta[0][-1][0]
        kinds = np.array([m[1] for m in meta[0]])
        pos = np.array([m[5] for m in meta[0]])
        n = min(len(P[0]), len(P[1]))
        free = (pos == "solto")
        idle = free & np.isin(kinds, ["-", "estudo", "pausa", "move"])
        print(f"\n== {f}: {t_all:.0f} s, em pé {free.mean()*100:.0f}%, clinch {(pos=='clinch').mean()*100:.0f}%, chão {(pos=='chao').mean()*100:.0f}%")
        stand = free.sum() * DT
        nb = sum(1 for b in blows if True)
        print(f"   golpes {nb} em {stand:.0f}s em pé = {nb/max(stand,1)*60:.0f}/min da dupla; sequência média {nb/max(1,sum(1 for b in blows if b[6]==0)):.1f}")
        run = 0; worst = 0
        for x in idle:
            run = run + 1 if x else 0; worst = max(worst, run)
        print(f"   maior trecho sem lance {worst*DT:.1f}s; sem lance {idle[free].mean()*100 if free.any() else 0:.0f}% do tempo em pé")
        gap = np.linalg.norm((P[0][:n, HIP] - P[1][:n, HIP])[:, [0, 2]], axis=1)
        print(f"   distância entre quadris em pé: média {gap[free[:n]].mean():.2f} m, p10 {np.percentile(gap[free[:n]],10):.2f}, p90 {np.percentile(gap[free[:n]],90):.2f}")
        for i in range(2):
            p = P[i]; q = idle[:len(p)].copy()
            # meio segundo depois do lance ainda é volta do golpe
            for k in range(1, 30): q[k:] &= idle[:len(p)][:-k]
            if q.sum() < 60: continue
            feet = (p[:, TO] + p[:, TO + 1]) / 2
            fw = P[1 - i][:len(p), HIP] - p[:, HIP]; fw[:, 1] = 0; fw /= np.linalg.norm(fw, axis=1)[:, None] + 1e-9
            d = ((p[:, TO] - p[:, TO + 1]) * fw).sum(1)
            base = np.linalg.norm((p[:, AN] - p[:, AN + 1])[:, [0, 2]], axis=1)
            k0 = bend(p[:, HP], p[:, KN], p[:, AN]); k1 = bend(p[:, HP + 1], p[:, KN + 1], p[:, AN + 1])
            front = np.where(d > 0, k0, k1); back = np.where(d > 0, k1, k0)
            # onde o quadril fica entre os pés: 0 no de trás, 1 no da frente
            along = ((p[:, HIP] - np.where((d > 0)[:, None], p[:, AN + 1], p[:, AN])) * fw).sum(1) / np.maximum(0.1, np.abs(((p[:, AN] - p[:, AN + 1]) * fw).sum(1)))
            heel = np.where(d > 0, p[:, AN + 1, 1], p[:, AN, 1])
            hs, cs = speed(p[:, HIP]), speed(p[:, HEAD])
            root = speed(feet)
            tilt = p[:, NECK] - p[:, HIP]
            lean = np.degrees(np.arctan2((tilt * fw).sum(1), tilt[:, 1]))
            still = (hs < 0.12) & (cs < 0.2)
            wrist = (p[:, WR, 1] + p[:, WR + 1, 1]) / 2 - p[:, HEAD, 1]
            vals = dict(base=base[q].mean(), joelho_f=front[q].mean(), joelho_t=back[q].mean(), peso=along[q].mean(), tornozelo_t=heel[q].mean(),
                        quadril=hs[q].mean(), sobe=np.abs(np.gradient(p[:, HIP, 1], DT))[q].mean(), cabeca=cs[q].mean(), pes=root[q].mean(),
                        parado=still[q].mean() * 100, tronco=lean[q].mean(), altura_quadril=p[:, HIP, 1][q].mean(), maos=wrist[q].mean())
            for k, v in vals.items(): tot[k].append(v)
            print("   atleta", i, " ".join(f"{k}={v:.2f}" for k, v in vals.items()))
            # golpes deste atleta
            j = 0
            while j < len(meta[i]):
                m = meta[i][j]
                if m[1] == "golpe" and m[2] == i and m[5] == "solto":
                    e = j
                    while e + 1 < len(meta[i]) and meta[i][e + 1][1] == "golpe" and meta[i][e + 1][3] == m[3] and meta[i][e + 1][4] >= meta[i][e][4]: e += 1
                    leg = m[3].startswith("chute"); part = AN if leg else WR
                    best = max((speed(p[max(0, j - 4):e + 4, part + s]).max() if e - j > 4 else 0, s) for s in range(2))
                    s = best[1]; seg = p[j:e + 1]
                    reach = np.linalg.norm(seg[:, part + s] - seg[:, (HP if leg else SH) + s], axis=1)
                    pk = int(reach.argmax())
                    hipd = np.linalg.norm(seg[-1, HIP] - seg[0, HIP])
                    row = (m[3], (e - j + 1) * DT, best[0], pk * DT, reach.max(), hipd)
                    tot["chute" if leg else "soco"].append(row)
                    if "--golpes" in sys.argv: print("      %-22s dura %.2fs pico %.1f m/s, estica em %.2fs (%.2f m), quadril anda %.2f m" % row)
                    j = e + 1
                else: j += 1
    print("\nMÉDIAS")
    for k, v in tot.items():
        if k in ("soco", "chute"):
            print(f"  {k}: {len(v)}, dura {np.mean([x[1] for x in v]):.2f}s, pico {np.mean([x[2] for x in v]):.1f} m/s, estica em {np.mean([x[3] for x in v]):.2f}s")
        else: print(f"  {k:15s} {np.mean(v):6.2f}   {REF.get(k,'')}")
main()
