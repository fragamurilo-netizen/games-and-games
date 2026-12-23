#!/usr/bin/env bash
# Médias por partida dos esportes de time, do vôlei e do skate, para acertar o equilíbrio sem olhar jogo por jogo.
# bash tools/medias.sh "basq_m fut_m" "1 2 3 4"       Cada par é [nosso time, adversário].
cd "$(dirname "$0")/.."; O=$(mktemp -d); export O DBG=1
[ -n "$PULA" ] || bash tools/chk.sh | tail -4
for e in $1; do for s in ${2:-1 2 3}; do echo "$e $s"; done; done | xargs -P4 -L1 bash -c 'TMO=100 LIN=400 bash tools/run.sh play_test --ev=$0 --sd=$1 --max=700 ${DIF:+--dif=$DIF} > "$O/$0.$1.txt" 2>&1'
python3 -I - "$O" <<'P'
import sys, re, json, glob, os, collections
g = collections.defaultdict(list)
for f in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    g[os.path.basename(f).split(".")[0]].append(open(f).read())
for e, l in g.items():
    t = "\n".join(l)
    m = re.findall(r"^PLACAR (\d+) x (\d+)\s+tm\s+(\S+)\s+(\{.*\})", t, re.M)
    pos = collections.Counter(re.findall(r"EU (\d+)º", t))
    print("== %s: %d torneios, lugares %s, %.0f s cada, erros %d, falhas %d" % (e, len(l), dict(sorted(pos.items())), sum(map(float, re.findall(r"([\d.]+) s de prova", t))) / max(1, len(l)), len(re.findall("ERROR", t)), t.count("FALHOU") + sum("de prova" not in x for x in l)))
    if not m: continue
    n = len(m); a = collections.defaultdict(lambda: [0, 0])
    for x in m:
        a["placar"][0] += int(x[0]); a["placar"][1] += int(x[1]); a["tempo"][0] += float(x[2])
        for k, v in json.loads(x[3]).items():
            if isinstance(v, list): a[k][0] += v[0]; a[k][1] += v[1]
            else: a[k][0] += v
    print("   ", "  ".join("%s %.1f%s" % (k, v[0] / n, "/%.1f" % (v[1] / n) if v[1] else "") for k, v in a.items()))
P
