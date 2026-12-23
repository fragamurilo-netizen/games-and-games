#!/usr/bin/env bash
# Verificação do GitHub, que também roda no PC: bash tools/ci.sh scripts|provas|campanha
# Sai com erro se algo falhar.
set -uo pipefail
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
case "${1:-scripts}" in
  scripts)
    s=$(bash tools/chk.sh); echo "$s" | tail -8
    grep -q " 0 com erro" <<< "$s" ;;
  provas)
    ids=$(python3 -c "import json; print(' '.join(e['id'] for e in json.load(open('data/esportes.json'))['esportes']))")
    n=$(wc -w <<< "$ids")
    s=$(bash tools/provas.sh "$ids" "${2:-7}"); echo "$s" | cut -c1-160
    k=$(grep -cE "^ +[0-9]+ OK " <<< "$s"); echo "$k de $n provas chegaram ao fim"
    [[ "$k" == "$n" ]] && ! grep -qE "FALHOU|ERROR|TRAVA" <<< "$s" ;;
  campanha)
    # quatro campanhas ao mesmo tempo, cada uma joga três dos doze dias
    s=$(printf '%s\n' 0,4,8 1,5,9 2,6,10 3,7,11 | xargs -P4 -I{} env TMO=1200 LIN=400 bash tools/run.sh flow_test --so={}); echo "$s"
    ! grep -qE "FALHOU|FALHAS|ERROR" <<< "$s" && [[ $(grep -c "campanha: tudo certo" <<< "$s") == 4 ]] ;;
  *) echo "scripts, provas ou campanha"; exit 2 ;;
esac
