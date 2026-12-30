#!/bin/bash
# Lê o que chegou, separa camadas e (com "pac") empacota o banco.
cd /home/user/games-and-games/noite-de-luta/tools/facegen; export FIOS=${FIOS:-2}; P=/opt/venv/bin/python
$P 1_ler.py 2>&1 | grep -E "^(hm|hw|nm|nw|x_|v[0-9]|t)" | tr '\n' ' '
$P 3_camadas.py pele | tr '\n' ' '; $P 3_camadas.py fios | tr '\n' ' '
ls /opt/w/prod/ler/x_*.npz >/dev/null 2>&1 && $P 6_movimento.py
[ "$1" = pac ] && $P 4_empacota.py
echo; tail -1 /opt/w/prod/fila.log
