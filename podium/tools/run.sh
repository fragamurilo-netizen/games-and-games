#!/usr/bin/env bash
# Roda uma ferramenta: bash tools/run.sh [--foto] NOME [args]. Sem --foto, sem tela.
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
# Vulkan por software, quando a máquina não tem placa de vídeo: sem isso o Godot cai no OpenGL e a luz sai errada
[[ -z "$VK_ICD_FILENAMES" && -f /opt/lavapipe/lvp_icd.json && ! -d /usr/share/vulkan/icd.d ]] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
F='^$|libspeechd|^Godot|Vulkan|ALSA|audio|at: (init_output|_check|_free_rids|cleanup|clear)|[Ll]eaked|PagedAllocator|~Dependency|still in use|Backtrace|backtrace|^ +\[[0-9]\] _(ready|run) \(res://(tools|scripts/main)'
if [[ "$1" == "--foto" ]]; then shift
  display=()
  if [[ "${OS:-}" != Windows_NT ]]; then
    display=(xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24")
  fi
  timeout "${TMO:-110}" "${display[@]}" godot --audio-driver Dummy --path . --rendering-driver vulkan --resolution "${RES:-1280x720}" --fixed-fps 60 -- --tool="$@" 2>&1 | grep -vE "$F" | head -"${LIN:-40}"
else
  timeout "${TMO:-110}" godot --headless --path . -- --tool="$@" 2>&1 | grep -vE "$F" | head -"${LIN:-60}"
fi
