#!/usr/bin/env bash
# Regressão de apresentação. Isola os perfis para não mudar a carreira do jogador.
set -euo pipefail
for prova in panel_lines venue_design audience exchange_motion stance_broadcast impact_sequence drape_motion range_response fight_light circuit_generation studio_identity strike_chain ufc_fightwear portrait_cast; do
  # As guardas comparam cinco atletas sorteados: com os de referência a amostra é sempre a mesma.
  atletas="${CAGEPULSE_ATLETAS:-}"
  if [[ "$prova" == stance_broadcast ]]; then atletas=referencia; fi
  CAGEPULSE_ATLETAS="$atletas" bash tools/ci_run.sh "$prova" "res://tools/${prova}_probe.gd"
done
for tela in celular pc; do
  perfil="$(mktemp -d)"
  args=()
  if [[ "$tela" == pc ]]; then args+=(--pc); fi
  XDG_DATA_HOME="$perfil" XDG_CONFIG_HOME="$perfil" bash tools/ci_run.sh "opcoes-$tela" res://tools/design_shots.gd -- --runner=interface_regression_runner --out="$perfil" "${args[@]}"
done
bash tools/ci_run.sh perfis-graficos res://tools/fight_quality_test.gd
for cena in ceremony studio_pose generated_cast; do
  perfil="$(mktemp -d)"
  XDG_DATA_HOME="$perfil" XDG_CONFIG_HOME="$perfil" bash tools/ci_run.sh "$cena" res://tools/design_shots.gd -- --runner="${cena}_runner" --out="$perfil"
done
