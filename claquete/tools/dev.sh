#!/usr/bin/env bash
# Porta única do desenvolvimento. bash tools/dev.sh <comando>
cd "$(dirname "$0")/.." || exit 1
case "${1:-ajuda}" in
  jogar)    godot --path . ;;
  testar)   bash tools/ci.sh "${@:2}" ;;
  fotos)    bash tools/fotos.sh "${@:2}" ;;
  balanco)  bash tools/balanco.sh "${@:2}" ;;
  dados)    python3 tools/pipeline/montar.py ;;
  coletar)  python3 tools/pipeline/coletar.py "${@:2}" && python3 tools/pipeline/montar.py ;;
  windows)  bash tools/exportar.sh ;;
  *) cat <<'A'
jogar              abre o jogo
testar [rapido]    dados, scripts, regras e telas
fotos [pasta]      imagem de cada tela
balanco [anos] [n] economia com o robô jogando
dados              refaz data/gente.json depois de mexer em data/fonte
coletar [opções]   busca gente, biografias e fotos na Wikimedia e refaz os dados
windows            gera build/windows/Claquete.exe
A
  ;;
esac
