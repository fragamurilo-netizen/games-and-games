#!/usr/bin/env bash
# Fotos das telas do celular. As partes rodam juntas, uma por núcleo.
#   bash tools/fotos_cel.sh pasta [LISTA no formato de fotos.sh]
#   TELA=412x892  tamanho da janela    ENTALHE=34,16  entalhe e barra do sistema    PARTES=3
cd "$(dirname "$0")/.." || exit 1
out="${1:-$PWD/build/cel}"; mkdir -p "$out"; out="$(cd "$out" && pwd)"
TELA="${TELA:-412x892}"; ENTALHE="${ENTALHE:-34,16}"; PARTES="${PARTES:-3}"; VAGA="${VAGA:-fotos}"
LISTA="${2:-${LISTA:?diga a lista}}"
IFS=';' read -ra T <<< "$LISTA"
log="$(mktemp -d)"
for ((p = 0; p < PARTES; p++)); do
  g=""; for ((i = p; i < ${#T[@]}; i += PARTES)); do g+="${g:+;}${T[i]}"; done
  [[ -z $g ]] && continue
  xvfb-run -a -s "-screen 0 1200x2700x24" timeout "${LIM:-300}" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution "$TELA" -- --celular ${EXTRA_ARGS:-} "--entalhe=$ENTALHE" ${LG:+--idioma=$LG --faltas} --tool=cena --o=jogo --leve --vaga="$VAGA" ${CLARO:+--claro} --ano0=2027 --pais=BR --semanas=70 "--lista=$g" "--saida=$out" > "$log/$p" 2>&1 &
done
wait
cat "$log"/* | grep -E '^foto|^aviso|sem filme|SCRIPT ERROR|Parse Error|^ERROR:|^ +at: .*res:' | awk '!v[$0]++'
rm -rf "$log"
