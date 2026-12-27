#!/usr/bin/env bash
# Refaz scripts/core/silhouette_fit.gd: mede o elenco e ajusta cada prova até os perímetros de silhouette.gd.
cd "$(dirname "$0")/.."
N="${N:-4}"
for i in $(seq 0 $((N - 1))); do LIN=80 TMO=560 bash tools/run.sh perimetros --calibra="$i/$N" & done; wait
{ echo "extends RefCounted"
  echo "## Gerado por tools/perimetros.sh. Não edite à mão: mude o alvo em silhouette.gd e rode de novo."
  echo "## Ordem: peito, cintura, quadril, glúteo (fração da altura), coxa, panturrilha, braço."
  echo "const K := {"; cat $(seq -f "/tmp/fit_%g.txt" 0 $((N - 1))) | sort; echo "}"; } > scripts/core/silhouette_fit.gd
wc -l scripts/core/silhouette_fit.gd
