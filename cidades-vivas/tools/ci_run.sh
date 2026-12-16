#!/usr/bin/env bash
# Roda uma ferramenta de tools/ sem tela e falha se ela sair com erro ou se aparecer erro de
# script no meio (o Godot segue rodando depois de um SCRIPT ERROR e sai com código 0).
# Uso (na pasta cidades-vivas/): bash tools/ci_run.sh NOME_DA_FERRAMENTA [args...]
set -uo pipefail
tool="$1"; shift
log="${RUNNER_TEMP:-/tmp}/cv-${tool}.log"
echo "::group::${tool}"
start=$(date +%s)
timeout "${CI_TIMEOUT:-900}" godot --headless --path . -- --tool="$tool" "$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
echo "::endgroup::"
echo "${tool}: $(( $(date +%s) - start )) s, código ${code}"
bad=$(grep -E "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:" "$log" | grep -v "resources still in use at exit" | head -20 || true)
if [[ $code -ne 0 ]]; then
  echo "::error title=${tool}::terminou com código ${code}"
  [[ -n "$bad" ]] && echo "$bad"
  exit 1
fi
if [[ -n "$bad" ]]; then
  echo "::error title=${tool}::erro durante a execução"
  echo "$bad"
  exit 1
fi
