#!/usr/bin/env bash
# Verificação automática: instala o Godot se faltar, compila todos os scripts, confere os dados e joga
# todas as provas com o robô, sem tela. Sai com erro se algum script não compilar ou alguma prova não terminar.
# bash tools/ci.sh            todas as provas, semente 1
# bash tools/ci.sh "100m golfe" "1 2"
set -uo pipefail
cd "$(dirname "$0")/.."
VER="4.7.2"; BIN="$HOME/.local/bin"; mkdir -p "$BIN"; export PATH="$BIN:$PATH"
if ! godot --version 2>/dev/null | grep -q "^$VER"; then
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/g.zip" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_linux.x86_64.zip"
  unzip -q -o "$tmp/g.zip" -d "$tmp"
  install -m 755 "$tmp/Godot_v${VER}-stable_linux.x86_64" "$BIN/godot"
  rm -rf "$tmp"
fi
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  python3 tools/auditar.py || exit 1
fi
python3 - <<'P' || exit 1
import json, os, sys
d = json.load(open("data/esportes.json"))["esportes"]
ids = [e["id"] for e in d]
ruim = [i for i in ids if ids.count(i) > 1]
falta = [e["id"] for e in d if not os.path.exists("scripts/sports/%s.gd" % e["script"])]
regras = json.load(open("data/regras.json"))
sem = sorted({e["esporte"] for e in d} - set(regras))
for nome, lista in [("prova repetida", ruim), ("prova sem script", falta), ("esporte sem regra em regras.json", sem)]:
    if lista:
        print("ERRO de dados:", nome, sorted(set(lista)))
        sys.exit(1)
print(len(d), "provas,", len(regras), "esportes com regra")
P
out="$(bash tools/chk.sh 2>&1)"; echo "$out" | tail -3
echo "$out" | grep -q ", 0 com erro" || { echo "ERRO: script que não compila"; exit 1; }
out="$(timeout 120 godot --headless --path . -- --tool=revanche_test 2>&1)" || { echo "$out"; exit 1; }
if [[ "$out" == *"ERROR:"* || "$out" != *"revanche e controles: tudo certo"* ]]; then
  echo "$out"; exit 1
fi
echo "revanche e controles: tudo certo"
out="$(timeout 180 godot --headless --path . -- --tool=proportions_test 2>&1)" || { echo "$out"; exit 1; }
if [[ "$out" == *"ERROR:"* || "$out" != *"malhas, 0 falhas"* ]]; then
  echo "$out"; exit 1
fi
echo "$out" | grep -E "^Uniformes:|^Corpos:"
out="$(timeout 120 godot --headless --path . -- --tool=stance_test 2>&1)" || { echo "$out"; exit 1; }
if [[ "$out" == *"ERROR:"* || "$out" != *"Posturas: 0 falhas"* ]]; then
  echo "$out"; exit 1
fi
echo "$out" | grep "^Posturas:"
out="$(timeout 180 godot --headless --path . -- --tool=profile_test 2>&1)" || { echo "$out"; exit 1; }
if [[ "$out" == *"ERROR:"* || "$out" != *"falas, 0 falhas"* ]]; then
  echo "$out"; exit 1
fi
echo "$out" | grep "fichas,"
out="$(timeout 120 godot --headless --path . -- --tool=ball_test 2>&1)" || { echo "$out"; exit 1; }
if [[ "$out" == *"ERROR:"* || "$out" != *"verificações · 0 falhas"* ]]; then
  echo "$out"; exit 1
fi
echo "$out" | grep "Física da bola"
for test in comite25_test setores25_test superficies25_test opcoes25_test peso25_test atletismo25_test especialidades25_test pose25_test luz25_test identidade25_test horse24_test roster24_test controle24_test atleta24_test arena24_test network_duel_test atlas_test closet_test ballstyle_test visual23_test motion23_test quadras_test cabelos_test interval_test interview_test equipment_test face_motion_test tactics_test court_read_test \
            net_detail_test athlete_shot_test effort_test portrait_test control_contact_test arena_audio_test \
            play_options_test surface_test park_moves_test weather_test anatomy_test replay_control_test sand_rope_test joint_limit_test indoor_test volley_motion_test \
            venue_detail_test wheel_contact_test garment_fit_test molde_test local_match_test surface_contact_test pisos_ginga_test uniformes_test percurso_test historico_test vida_test festa_test relva_test pitch_contact_test weight_transfer_test pose_continuity_test broadcast_test \
            tournament_test regulation_test calls_test lineup_test football_clock_test football_flow_test \
            football_read_test football_block_test football_crowd_test football_strategy_test graphics_budget_test pivot_test surface_stability_test muscle_motion_test frame_step_test limb_path_test rival_plan_test \
            atributos_test reading_test winter_test fisica_test golfe_voo_test scouting_test recordes_test bola_campo_test goleiro_test comandos_test partida_test reposicao_test basquete_etapas_test basquete_lances_test festa_livre_test volei_toque_test pad_test ritmo_pose_test conducao_test drible_test; do
  out="$(timeout 180 godot --headless --path . -- --tool="$test" 2>&1)" || { echo "$out"; exit 1; }
  if [[ "$out" == *"ERROR:"* || "$out" != *" 0 falhas"* ]]; then echo "$out"; exit 1; fi
  echo "$out" | grep " 0 falhas"
done
# Quadras e lugares: em três partes ao mesmo tempo, porque monta umas noventa arenas.
for f in telas,basquete,3x3,volei handebol,futsal,hoquei,tenis mesa,badminton,squash,praia,futebol,lacrosse; do
  timeout 300 godot --headless --path . -- --tool=lugares_test --f="$f" > "/tmp/lugares_${f%%,*}.txt" 2>&1 &
done
wait
for f in telas handebol mesa; do
  out="$(cat "/tmp/lugares_$f.txt")"
  if [[ "$out" == *"ERROR:"* || "$out" != *" 0 falhas"* ]]; then echo "$out"; exit 1; fi
  echo "$out" | grep " 0 falhas"
done
# A simulação geral dispensa os esqueletos. Aqui acompanhamos o quadril no
# mundo com o rig ativo, incluindo largada, entrada da quadra e primeiro saque.
out="$(timeout 180 godot --headless --path . -- --tool=continuity_test --ev=100costas,tenis_m,vara,volei_f --max=6 --strict 2>&1)" || { echo "$out"; exit 1; }
if [[ "$out" == *"ERROR:"* || $(grep -c '^MOV ' <<< "$out") -ne 4 ]]; then echo "$out"; exit 1; fi
echo "Continuidade verificada em quatro provas"
ids="${1:-$(python3 -c "import json;print(' '.join(e['id'] for e in json.load(open('data/esportes.json'))['esportes']))")}"
n=$(echo $ids | wc -w); s="${2:-1}"; ns=$(echo $s | wc -w)
res="$(COL=110 bash tools/provas.sh "$ids" "$s" 2>&1)"; echo "$res" | grep -E "FALHOU|ERROR|registros" | head -40
ok=$(echo "$res" | grep -cE "^ +[0-9]+ OK ")
echo "$ok de $((n * ns)) provas terminaram"
[[ "$ok" -eq $((n * ns)) ]] || exit 1
