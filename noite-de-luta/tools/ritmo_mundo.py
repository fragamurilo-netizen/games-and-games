#!/usr/bin/env python3
"""Compara o ritmo de carreira do mundo do jogo com o UFC de verdade.

python3 tools/ritmo_mundo.py saida1.json [saida2.json ...]   (arquivos de tools/ritmo_mundo_probe.gd)
"""
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path

REAL = json.loads((Path(__file__).parent / "ritmo_real.json").read_text())


def pct(values, *qs):
    v = sorted(values)
    return [v[min(len(v) - 1, int(q / 100 * len(v)))] if v else 0 for q in qs]


def rank_report(runs):
    r = REAL["ranking"]
    parts = []
    for months in (3, 6, 12, 24):
        gap = round(months * 52 / 12 / 4)
        t15, t5, champ, moved = [], [], [], []
        for d in runs:
            b = d["ranks"]
            for i in range(0, len(b) - gap):
                x, y = b[i][1], b[i + gap][1]
                for div in x:
                    p, q = [k for k in x[div] if k >= 0], [k for k in y[div] if k >= 0]
                    if len(p) < 12 or len(q) < 12:
                        continue
                    t15.append(sum(k in q for k in p) / len(p))
                    t5.append(sum(k in q[:6] for k in p[:6]) / 6)
                    moved += [abs(q.index(k) - p.index(k)) for k in p if k in q]
                    if x[div][0] >= 0 and y[div][0] >= 0:
                        champ.append(x[div][0] == y[div][0])
        if t15:
            k = str(months)
            parts.append("%d meses: top 15 %.0f/%d  top 5 %.0f/%d  campeão %.0f/%d" % (months, 100 * sum(t15) / len(t15), r["top15_continua"][k], 100 * sum(t5) / len(t5), r["top5_continua"][k], 100 * sum(champ) / max(1, len(champ)), r["mesmo_campeao"][k]))
            if months == 12:
                parts.append("posições mudadas em um ano %.1f/%.1f" % (sum(moved) / max(1, len(moved)), r["posicoes_mudadas_em_um_ano"]))
    print("QUEM CONTINUA NO RANKING (% jogo / UFC)\n  " + "\n  ".join(parts))


def main():
    wait = defaultdict(list)
    per_year = Counter()
    leave = defaultdict(lambda: [0, 0])
    nxt = defaultdict(lambda: [0, 0])
    moved = defaultdict(lambda: [0, 0])
    out_age, out_fights, in_age, in_fights, in_loss = [], [], [], [], []
    years = fights_n = titles = rematch = short = 0
    athletes, debuts, age_mean, over35, over40, size = [], [], [], [], [], []
    why = Counter()
    ko = Counter()
    for path in sys.argv[1:]:
        d = json.loads(Path(path).read_text())
        years += d["years"]
        last, seen, count = {}, Counter(), Counter()
        end = max(f[0] for f in d["fights"])
        begin = min(f[0] for f in d["fights"])
        gone = {}
        for m in d["moves"]:
            if m[1] == "sai":
                gone.setdefault(m[2], []).append(m)
        by = defaultdict(list)
        for f in d["fights"]:
            fights_n += 1
            titles += f[6]
            short += int(f[10] >= 0)
            ko[f[5]] += 1
            pair = tuple(sorted((f[2], f[3])))
            rematch += int(seen[pair] > 0)
            seen[pair] += 1
            for i in (0, 1):
                by[f[2 + i]].append((f, i))
        for y in range(d["years"]):
            c = Counter()
            for f in d["fights"]:
                if begin + 52 * y <= f[0] < begin + 52 * (y + 1):
                    c[f[2]] += 1
                    c[f[3]] += 1
            for n in c.values():
                per_year[min(n, 5)] += 1
            athletes.append(len(c))
        for who, rows in by.items():
            for k, (f, i) in enumerate(rows):
                won = f[4] == who
                lost = f[4] >= 0 and not won
                kod = lost and f[5] in ("KO", "TKO")
                streak = f[8 + i][1]
                now = (min(streak, 0) - 1) if lost else 0
                follow = rows[k + 1][0] if k + 1 < len(rows) else None
                if follow:
                    days = 7 * (follow[0] - f[0])
                    wait["vitoria" if won else "derrota"].append(days)
                    if kod:
                        wait["derrota_nocaute"].append(days)
                    wait["todas"].append(days)
                    key = "ko" if kod else ("dec" if lost and f[5] == "DEC" else ("win" if won else "outra"))
                    nxt[key][0] += 1
                    nxt[key][1] += int(follow[4] == who)
                    mk = "derrota" if lost else "vitoria"
                    moved[mk][0] += 1
                    moved[mk][1] += int(follow[7] != f[7])
                # Sai do UFC sem lutar de novo (só conta quem teve um ano para voltar).
                left = [m for m in gone.get(who, []) if m[0] >= f[0]] if not follow else []
                if follow or left or f[0] < end - 78:
                    leave[max(now, -5)][0] += 1
                    leave[max(now, -5)][1] += int(not follow and bool(left))
                if left:
                    out_age.append(f[8 + i][0])
                    why["aposentado" if left[0][5] == 1 else "cortado ou saiu"] += 1
        for m in d["moves"]:
            if m[1] == "entra":
                in_age.append(m[3])
                in_fights.append(m[4])
                in_loss.append(m[6])
        debuts.append(sum(1 for m in d["moves"] if m[1] == "entra") / d["years"])
        for p in d["yearly"]:
            a = p["ages"]
            size.append(len(a))
            age_mean.append(sum(a) / max(1, len(a)))
            over35.append(100 * sum(x >= 35 for x in a) / max(1, len(a)))
            over40.append(100 * sum(x >= 40 for x in a) / max(1, len(a)))
    rank_report([json.loads(Path(p).read_text()) for p in sys.argv[1:]])
    r = REAL
    print("RITMO DO MUNDO (jogo / UFC), %d anos somados" % years)
    for k, name in (("vitoria", "espera depois de vencer"), ("derrota", "espera depois de perder"), ("derrota_nocaute", "espera depois de ser nocauteado")):
        print("  %-34s %s / %s dias (25, 50, 75%%)  n %d" % (name, pct(wait[k], 25, 50, 75), r["espera_dias"][k], len(wait[k])))
    allw = wait["todas"]
    print("  %-34s %.1f / %.1f%%   até 60 dias %.1f / %.1f%%" % ("mais de um ano parado", 100 * sum(x > 365 for x in allw) / max(1, len(allw)), r["espera_dias"]["mais_de_um_ano"], 100 * sum(x <= 60 for x in allw) / max(1, len(allw)), r["espera_dias"]["ate_60_dias"]))
    n = sum(per_year.values())
    print("  %-34s %.2f / %.2f   uma %.0f/%d  duas %.0f/%d  três %.0f/%d  quatro+ %.0f/%d %%" % ("lutas por ano de quem luta", sum(k * v for k, v in per_year.items()) / max(1, n), r["lutas_por_ano"]["media"], 100 * per_year[1] / n, r["lutas_por_ano"]["uma"], 100 * per_year[2] / n, r["lutas_por_ano"]["duas"], 100 * per_year[3] / n, r["lutas_por_ano"]["tres"], 100 * (per_year[4] + per_year[5]) / n, r["lutas_por_ano"]["quatro"]))
    print("  sai do UFC depois de                " + "  ".join("%s: %.0f/%.0f%% (n %d)" % ("vitória" if k == 0 else "%d derrota%s" % (-k, "s" if k < -1 else ""), 100 * v[1] / max(1, v[0]), r["sai_depois_de_derrotas_seguidas"][str(-k)], v[0]) for k, v in sorted(leave.items(), reverse=True)))
    print("  %-34s %s / %s   %s" % ("idade na última luta", pct(out_age, 10, 50, 90), r["idade_na_ultima_luta"], dict(why)))
    print("  %-34s %s / %s   lutas antes %s/%s  derrotas %s" % ("idade de quem entra", pct(in_age, 10, 50, 90), r["idade_na_estreia"], pct(in_fights, 25, 50, 75), r["antes_do_ufc"]["lutas"], pct(in_loss, 25, 50, 75)))
    py = r["por_ano"]
    avg = lambda v: sum(v) / max(1, len(v))
    print("  por ano: atletas que lutam %.0f/%s  entram %.0f/%s  lutas %.0f/%s  cinturão %.0f/%s  elenco %s" % (avg(athletes), py["atletas"], avg(debuts), py["estreantes"], fights_n / years, py["lutas"], titles / years, py["cinturao"], [int(x) for x in size]))
    print("  idade média %s/%s  35+ %s/%s%%  40+ %s/%s%%" % ([round(x, 1) for x in age_mean], py["idade_media"], [round(x) for x in over35], py["mais_de_35"], [round(x, 1) for x in over40], py["mais_de_40"]))
    print("  revanches %.1f/%.1f%%   em cima da hora %.1f%%   muda de peso: depois de perder %.1f/%.1f%%, de vencer %.1f/%.1f%%" % (100 * rematch / fights_n, r["revanche"], 100 * short / fights_n, 100 * moved["derrota"][1] / max(1, moved["derrota"][0]), r["muda_de_peso"]["depois_de_derrota"], 100 * moved["vitoria"][1] / max(1, moved["vitoria"][0]), r["muda_de_peso"]["depois_de_vitoria"]))
    v = r["vence_a_proxima"]
    print("  vence a próxima: depois de nocaute sofrido %.0f/%.0f%%, de decisão perdida %.0f/%.0f%%, de vitória %.0f/%.0f%%" % (100 * nxt["ko"][1] / max(1, nxt["ko"][0]), v["depois_de_nocaute_sofrido"], 100 * nxt["dec"][1] / max(1, nxt["dec"][0]), v["depois_de_decisao_perdida"], 100 * nxt["win"][1] / max(1, nxt["win"][0]), v["depois_de_vitoria"]))
    print("  métodos:", {k: round(100 * x / fights_n, 1) for k, x in ko.most_common()})


main()
