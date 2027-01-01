#!/usr/bin/env bash
# Bancada viva da luta 3D: fotos de perto em segundos, sem reabrir o jogo.
# Precisa de Linux, Godot 4.7.2 (no PATH ou em $GODOT) e xvfb. Rode de dentro de noite-de-luta/.
#
#   tools/bancada_viva.sh sobe 560 --sementes=2:3,4,6:5:F57     # semente[:segundo da luta[:divisão]]; leva cerca de 1 minuto
#   tools/bancada_viva.sh manda "cap /tmp/a.jpg 4 cara_b,mao_b"  # foto: arquivo, semente, câmeras
#   tools/bancada_viva.sh manda shader "cap /tmp/a.jpg 4 cara_b" # relê human_skin.gdshader e human_head.gdshaderinc do disco
#   tools/bancada_viva.sh manda "ver 4 1 beard_c,flesh"          # mostra parâmetros da pele do atleta (0 vermelho, 1 azul)
#   tools/bancada_viva.sh manda "set skin_phase 0.5"             # muda um parâmetro em todos
#   tools/bancada_viva.sh manda "tempo 4 tv,cara_b"             # tempo de desenho, para comparar duas versões
#   tools/bancada_viva.sh manda "shader human_hair.gdshader"     # relê os arquivos dados, da pasta fight2d
#   tools/bancada_viva.sh manda "roda /tmp/luz.gd"              # roda um trecho: static func run(views, tree)
#   tools/bancada_viva.sh desce
#
# Renderizador do PC: RENDER=forward_plus tools/bancada_viva.sh sobe ... (precisa de Vulkan; serve o lavapipe).
# No sobe: --qualidade=0..3 (padrão 3, ultra), --boxe=1 monta com luva e calção de boxe.
# Câmeras (com _a ou _b no fim): cara, frente, perfil, nuca, busto, ombro, dorso, peito, perna, mao. Sem sufixo: tv, inteiro.
# Mudança em GDScript pede descer e subir. Mudança em human_portrait.gd pede também VERSION novo ou apagar a pasta dados.
set -u
dir="${BANCADA_DIR:-${TMPDIR:-/tmp}/bancada}"; mkdir -p "$dir/dados"
godot="${GODOT:-godot}"
case "${1:-}" in
	sobe)
		lado="$2"; shift 2; rm -f "$dir"/ordem.* "$dir/saida.txt"
		export XDG_DATA_HOME="$dir/dados" XDG_CACHE_HOME="$dir/dados/cache" XDG_CONFIG_HOME="$dir/dados/config" GALLIVM_DEBUG=nopt
		nohup xvfb-run -a -s "-screen 0 2000x2000x24" "$godot" ${RENDER:+--rendering-method $RENDER} --audio-driver Dummy --path . --resolution "${lado}x${lado}" \
			--script res://tools/bancada_viva.gd -- --pasta="$dir" --lado="$lado" "$@" > "$dir/saida.txt" 2>&1 &
		for _ in $(seq 1 240); do grep -q "^VIVO" "$dir/saida.txt" 2>/dev/null && break; sleep 1; done
		grep "^pronta\|^VIVO\|SCRIPT ERROR\|SHADER ERROR" "$dir/saida.txt" ;;
	manda)
		shift; rm -f "$dir/ordem.ok"; printf '%s\n' "$@" > "$dir/ordem.tmp"; mv "$dir/ordem.tmp" "$dir/ordem.cmd"
		for _ in $(seq 1 3000); do [ -f "$dir/ordem.ok" ] && break; sleep .1; done
		tail -12 "$dir/saida.txt" | grep "^  \|^feito"; grep "SHADER ERROR\|SCRIPT ERROR" "$dir/saida.txt" | sort | uniq -c | head -5 ;;
	desce) echo sair > "$dir/ordem.tmp"; mv "$dir/ordem.tmp" "$dir/ordem.cmd" ;;
	*) sed -n 2,18p "$0" ;;
esac
