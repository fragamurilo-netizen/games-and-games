#!/usr/bin/env bash
# Compila e joga várias provas sem tela, quatro por vez.
# bash tools/provas.sh "fut_m hand_f" "1 2 3"     (provas, sementes). DBG=1 mostra o placar dos esportes de time.
cd "$(dirname "$0")/.."; O=$(mktemp -d); export O
bash tools/chk.sh | tail -4
for e in $1; do for s in ${2:-1}; do echo "$e $s"; done; done | xargs -P4 -L1 bash -c 'TMO=100 bash tools/run.sh play_test --ev=$0 --sd=$1 --max=600 --tv > "$O/$0_$1.txt" 2>&1'
grep -hE "^OK|FALHOU|ERROR|PLACAR" "$O"/*.txt | cut -c1-${COL:-170} | sort | uniq -c; grep -c TRAVA "$O"/*.txt | grep -v ":0"
echo "registros em $O"
