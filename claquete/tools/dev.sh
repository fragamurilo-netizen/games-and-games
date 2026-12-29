#!/usr/bin/env bash
# Porta única do desenvolvimento. bash tools/dev.sh <comando>
cd "$(dirname "$0")/.." || exit 1
case "${1:-ajuda}" in
  jogar)    godot --path . ;;
  importar) set -o pipefail; timeout 120 godot --headless --path . --import 2>&1 | awk '/ERROR|Parse Error/ {print; err=1} END{exit err}' ;;
  checar)   godot --headless --path . -- --tool=checar ;;
  testar)   bash tools/ci.sh "${@:2}" ;;
  fotos)    bash tools/fotos.sh "${@:2}" ;;
  arte)     godot --headless --path . -- --tool=arte "--o=${2:-rostos}" "${@:3}" ;;
  balanco)  bash tools/balanco.sh "${@:2}" ;;
  dados)    python3 tools/pipeline/montar_mundo.py && python3 tools/pipeline/rostos.py && python3 tools/pipeline/cartazes.py && python3 tools/pipeline/cobertura.py && python3 tools/pipeline/teste_pipeline.py ;;
  coletar)  python3 tools/pipeline/coletar_mundo.py "${@:2}" ;;
  windows)  bash tools/exportar.sh ;;
  *) cat <<'A'
jogar                 abre o jogo
importar              registra classes e fontes novas (rode depois de criar arquivo com class_name)
checar                compila todos os scripts e mostra os erros
testar [rapido]       dados, scripts, regras e telas, igual ao GitHub
fotos [pasta]         imagem de cada tela pronta, em build/telas (veja LISTA e VAGA em tools/fotos.sh)
arte <folha> [...]    folhas do motor 2D em build/arte: rostos, bustos, corpos, bonecos, predios, trofeus, reais, capas, nomes
balanco [anos] [n]    economia com o robô jogando em vários anos e países
dados                 refaz data/mundo a partir de data/fonte
coletar [etapa]       busca de novo na Wikidata (demora horas; continua de onde parou)
windows               gera build/windows/Claquete.exe
A
  ;;
esac
