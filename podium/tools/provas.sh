#!/usr/bin/env bash
# Compila e joga várias provas sem tela, quatro por vez.
# bash tools/provas.sh "fut_m hand_f" "1 2 3"     (provas, sementes). DBG=1 mostra o placar dos esportes de time.
# Inclui o tempo das entradas e da câmera lenta. Finais longas de vara podem exceder 600 s.
cd "$(dirname "$0")/.."; O=$(mktemp -d); export O
# LOTE=8 reaproveita o processo entre provas da mesma semente. Mantém um
# registro por lote e falha se uma prova não terminar ou rodar duas vezes.
if (( ${LOTE:-1} > 1 )); then
  set -euo pipefail
  echo "lotes em $O"
  bash tools/chk.sh | tail -4
  python3 - "$1" "${2:-1}" "$LOTE" <<'PY' > "$O/lotes"
import sys
# O Python do Windows grava CRLF mesmo no Git Bash. Um CR no último
# identificador faz o robô procurar uma prova que não existe.
sys.stdout.reconfigure(newline="\n")
ids=sys.argv[1].split()
n=int(sys.argv[3])
for i in range(0,len(ids),n):
    for seed in sys.argv[2].split():
        print(i,seed,",".join(ids[i:i+n]))
PY
  xargs -P"${JOBS:-4}" -n 3 bash -c '
    logfile="$O/lote_${0}_$1.txt"
    timeout "${TMO:-960}" godot --headless --path . -- --tool=play_test --ev="$2" --sd="$1" --max="${MAX_SEC:-1650}" --tv >"$logfile" 2>&1 || { tail -20 "$logfile";exit 1; }
    if grep -E "FALHOU|ERROR:|TRAVA|SEM PROVA" "$logfile" || ! diff -u <(tr "," "\\n" <<< "$2") <(awk "/^OK / {print \$2}" "$logfile");then echo "FALHOU $logfile";exit 1;fi
  ' < "$O/lotes"
  grep -hE "^OK|PLACAR" "$O"/*.txt | cut -c1-${COL:-170} | sort | uniq -c
  echo "registros em $O"
  exit 0
fi
bash tools/chk.sh | tail -4
for e in $1; do for s in ${2:-1}; do echo "$e $s"; done; done | xargs -P4 -L1 bash -c 'TMO=100 bash tools/run.sh play_test --ev=$0 --sd=$1 --max="${MAX_SEC:-1650}" --tv > "$O/$0_$1.txt" 2>&1'
grep -hE "^OK|FALHOU|ERROR|PLACAR" "$O"/*.txt | cut -c1-${COL:-170} | sort | uniq -c; grep -c TRAVA "$O"/*.txt | grep -v ":0"
echo "registros em $O"
