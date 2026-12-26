#!/usr/bin/env bash
# Roda uma ferramenta do reality na nuvem, guarda o log em $SAIDA e falha se houver erro de script.
# Uso (na pasta work-day): bash tools/reality/nuvem.sh NOME tela|cego SEGUNDOS FERRAMENTA [args do motor --] [args da ferramenta]
set -uo pipefail
nome="$1"; modo="$2"; lim="$3"; ferr="$4"; shift 4
motor=()
while [[ $# -gt 0 && "$1" != "--" ]]; do motor+=("$1"); shift; done
[[ "${1:-}" == "--" ]] && shift
SAIDA="${SAIDA:-$PWD/../saida}"; mkdir -p "$SAIDA/$nome"
log="$SAIDA/$nome.log"; ini=$(date +%s)
if [[ "$modo" == "cego" ]]; then
  timeout -k 5 "$lim" godot --headless --path . "${motor[@]}" -- --tool="reality/$ferr" --out="$SAIDA/$nome" "$@" >"$log" 2>&1
else
  timeout -k 5 "$lim" xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --audio-driver Dummy --resolution 1280x720 "${motor[@]}" -- --tool="reality/$ferr" --out="$SAIDA/$nome" "$@" >"$log" 2>&1
fi
cod=$?
ruins=$(grep -cE "SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|FALHA|NAO TERMINOU" "$log")
echo "RESUMO $nome: $(( $(date +%s) - ini )) s, código $cod, linhas de erro $ruins" | tee -a "$log"
tail -n 25 "$log"
[[ $cod -eq 0 && $ruins -eq 0 ]]
