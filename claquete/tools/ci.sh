#!/usr/bin/env bash
# Verificação completa: dados, scripts, regras e telas. É o mesmo comando aqui e no GitHub.
#   bash tools/ci.sh          tudo
#   bash tools/ci.sh rapido   sem as telas (dispensa xvfb)
set -uo pipefail
cd "$(dirname "$0")/.."
VER="4.7.2"; BIN="$HOME/.local/bin"; mkdir -p "$BIN"; export PATH="$BIN:$PATH"
if ! godot --version 2>/dev/null | grep -q "^$VER"; then
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$tmp/g.zip" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_linux.x86_64.zip" || exit 1
  unzip -q -o "$tmp/g.zip" -d "$tmp"
  install -m 755 "$tmp/Godot_v${VER}-stable_linux.x86_64" "$BIN/godot"
  rm -rf "$tmp"
fi
mkdir -p build
touch build/.gdignore
echo "== Dados"
python3 tools/pipeline/teste_pipeline.py || exit 1
echo "== Scripts"
imp="$(godot --headless --path . --import 2>&1)"
if grep -qE "SCRIPT ERROR|Parse Error" <<< "$imp"; then grep -E -A3 "SCRIPT ERROR|Parse Error" <<< "$imp"; exit 1; fi
godot --headless --path . -- --tool=checar || exit 1
echo "== Regras"
# cada grupo num processo, um por núcleo; os longos vêm divididos em partes
log="$(mktemp -d)"
grupo() {
  python3 tools/regra.py "$1" > "$2/$1.txt" 2>&1
  echo $? > "$2/$1.cod"
}
trap 'rm -rf "$log"' EXIT
echo "== Vagas"
mkdir -p "$log/vagas"
if ! XDG_DATA_HOME="$log/vagas" FILMDOM_TESTE_VAGAS="$log/vagas" timeout 120s godot --headless --path . -- --tool=vagas > "$log/vagas.log" 2>&1 || grep -qE 'SCRIPT ERROR|^ERROR:|FALHOU' "$log/vagas.log" || ! grep -q ' 0 falhas' "$log/vagas.log"; then
  cat "$log/vagas.log"
  exit 1
fi
tail -n +3 "$log/vagas.log"
n="$(nproc)"
(( n > 4 )) && n=4
echo "== Cliques"
# Cada parte abre uma partida nova num diretório próprio: rodam ao mesmo tempo.
cliques() {
  mkdir -p "$2/cliques_$1"
  XDG_DATA_HOME="$2/cliques_$1" timeout 240s godot --headless --path . -- --tool=cliques --so="$1" > "$2/cliques_$1.log" 2>&1 || echo "FALHOU: a parte $1 parou no meio" >> "$2/cliques_$1.log"
}
export -f cliques
printf '%s\n' visual visual2 visual3 decisoes conforto agenda sorteio tarefas marca carreira lugares mesa cabine criacao campanha | xargs -P "${JOBS:-$n}" -I{} bash -c 'cliques "$1" "$2"' _ {} "$log"
for f in "$log"/cliques_*.log; do
  if grep -qE 'SCRIPT ERROR|^ERROR:|FALHOU' "$f" || ! grep -q ' 0 falhas' "$f"; then cat "$f"; exit 1; fi
  echo "$(basename "$f" .log): $(grep 'verificações' "$f")"
done

export -f grupo
printf '%s\n' bastidores:{0..3} partidas:{0..4} dados regras talentos series viagens jornal estatisticas acervo noites sets mercado fundador direcao diretoria trajetoria oficina mirins exibicao conjunto selo rivais novidades estrelato atalhos vivencia marca decisoes sons idiomas loja campanha | xargs -P "${JOBS:-$n}" -I{} bash -c 'grupo "$1" "$2"' _ {} "$log"
ruim=0
for f in "$log"/*.txt; do
  echo "-- $(basename "$f" .txt)"; tail -n +3 "$f" | grep -v '^$'
  if [[ "$(cat "${f%.txt}.cod")" -ne 0 ]] || grep -qE "SCRIPT ERROR|^ERROR:|FALHOU" "$f" || ! grep -q " 0 falhas" "$f"; then echo "   ^ ERRO"; ruim=1; fi
done
[[ $ruim -eq 1 ]] && { echo "ERRO nas regras"; exit 1; }
[[ "${1:-}" == rapido ]] && exit 0
echo "== Telas"
bash tools/fotos.sh || exit 1
echo "Tudo certo"
