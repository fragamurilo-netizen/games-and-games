#!/usr/bin/env bash
# Provas de movimento da luta 3D, quatro por vez (cerca de 3 min no total). Cada uma grava a saída em PASTA/nome.txt.
# Uso (na pasta noite-de-luta/): bash tools/provas_movimento.sh PASTA ['regex dos nomes']
# Os nomes e argumentos saem do verificar-noite-de-luta.yml. REPO=/outra/copia/noite-de-luta roda em outra árvore, para
# comparar com a versão anterior: git worktree add /tmp/base COMMIT.
set -uo pipefail
out="$1"; mkdir -p "$out"
want="${2:-^(defeitos-..|corpos|contato-3d|disputa-clinch|cadeia-soco|movimento-chute|transferencia-peso|costas-3d|juntas|quedas|passos|apoio|reprise-mistura|encarada-3d|pernas-tremor|rebolado) }"
cd "${REPO:-$(dirname "$0")/..}"
list="$out/lista.txt"
grep -oE "ci_run.sh .*" ../.github/workflows/verificar-noite-de-luta.yml | sed 's/ci_run.sh //' | grep -v design_shots > "$list"
cat >> "$list" <<'L'
defeitos-11 res://tools/defeitos_probe.gd -- --lutas=1 --semente=11 --pares=boxe:muay_thai --secs=45 --solto --lista=10
defeitos-18 res://tools/defeitos_probe.gd -- --lutas=1 --semente=18 --pares=wrestling:karate --secs=45 --solto --lista=10
L
run() {
  local out="$1" name="$2"; shift 2
  mkdir -p "$out/x-$name"
  local start code errors
  start=$(date +%s)
  XDG_DATA_HOME="$out/x-$name" timeout "${LIM:-300}" godot --headless --path . --script "$@" > "$out/$name.txt" 2>&1
  code=$?
  errors=$(grep -E "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:" "$out/$name.txt" | grep -v '^ERROR: Condition "!.*" is true' | grep -vc "resources still in use")
  echo "$name código=$code erros=$errors $(( $(date +%s) - start ))s"
}
export -f run
grep -E "$want" "$list" | xargs -P4 -I{} bash -c "run '$out' {}"
