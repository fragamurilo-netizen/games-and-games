#!/usr/bin/env bash
# Roda uma ferramenta do jogo sem tela e falha se ela sair com erro ou se aparecer erro de script
# no meio (o Godot segue rodando depois de um SCRIPT ERROR e sai com código 0).
# Uso (na pasta noite-de-luta/): bash tools/ci_run.sh NOME res://tools/ferramenta.gd [-- args...]
set -uo pipefail
name="$1"; shift
script="$1"; shift
log="${RUNNER_TEMP:-/tmp}/ndl-${name}.log"
echo "::group::${name}"
start=$(date +%s)
timeout "${CI_TIMEOUT:-900}" godot --headless --path . --script "$script" "$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
echo "::endgroup::"
echo "${name}: $(( $(date +%s) - start )) s, código ${code}"
# Fora da conta: o aviso de recurso preso na saída do Godot (vazamento no fechamento, não erro
# do jogo), que aparece nas ferramentas que abrem a interface (contagem de toques).
bad=$(grep -E "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:" "$log" | grep -v "^ERROR: Condition \"!.*\" is true" | grep -v "resources still in use at exit" | head -20 || true)
if [[ $code -ne 0 ]]; then
  echo "::error title=${name}::terminou com código ${code}"
  [[ -n "$bad" ]] && echo "$bad"
  exit 1
fi
if [[ -n "$bad" ]]; then
  echo "::error title=${name}::erro durante a execução"
  echo "$bad"
  exit 1
fi
