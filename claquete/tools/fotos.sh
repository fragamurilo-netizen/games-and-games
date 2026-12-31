#!/usr/bin/env bash
# Fotos das telas prontas, em build/telas (ou na pasta dada). Falha se alguma tela der erro de script.
#   bash tools/fotos.sh [pasta]
#   CLARO=1 bash tools/fotos.sh pasta     (modo claro)
# "aviso" acusa texto com contraste baixo ou cortado pela janela.
#   LISTA='nome|lugar|{"aba":"x"}|alvo;outra|elenco||' VAGA=t1999 INICIO="--ano0=1999 --pais=KR" bash tools/fotos.sh
# A partida da vaga é jogada pelo robô na primeira vez e fica salva; as próximas fotos abrem na hora.
cd "$(dirname "$0")/.." || exit 1
out="${1:-$PWD/build/telas}"; log="$(mktemp)"
VAGA="${VAGA:-fotos}"; INICIO="${INICIO:---ano0=2027 --pais=BR}"
# As noites de demonstração inserem decisões fictícias que ficam abertas até o clique. Devem encerrar a sessão.
PADRAO='lote||;camarim|elenco|{"oficio":"camarim"};idades|elenco|{"ficha":"ensaio","ensaio_modo":"idade"}|pessoa:n_companhia_00;provador|elenco|{"ficha":"roupa"}|pessoa:n_companhia_00;conversa|elenco|{"ficha":"conversa"}|pessoa:n_companhia_01;escritorio|escritorio|{"aba":"mesa"};contas|escritorio|{"aba":"contas"};roteiros|roteiros|{"aba":"venda"};encomenda|roteiros|{"aba":"encomenda"}|caderno:titulo;filmes|filmes||;set|filmes||set:sala:2;set-externa|filmes||set:rua:2:grandioso:n;elenco|elenco||;teste-aberto|||aberto:3;buscas|olheiros|{"aba":"buscas"};caderno|olheiros|{"aba":"caderno"};contratados|olheiros|{"aba":"casa"};ficha|elenco||pessoa:Q38111;montagem|montagem||;gerador-de-capas|atelie|{"ver":"gerador"};prancheta|atelie|{"ver":"folha"};estreia|mercado|{"aba":"estreias"};parada|mercado|{"aba":"parada"};premios|premios|{"aba":"estante"};temporada|premios|{"aba":"temporada"};festivais|viagens|{"aba":"festivais"};locacoes|viagens|{"aba":"locacoes","loc":"rio"};passaporte|viagens|{"aba":"passaporte"};series|series||;jornal|jornal|{"aba":"jornal"};publico|jornal|{"aba":"publico"};linha-do-tempo|jornal|{"aba":"tempo"};rankings|dados|{"aba":"ranking"};numeros-da-casa|dados|{"aba":"casa"};lado-a-lado|dados|{"aba":"duelo"};seculo|dados|{"aba":"seculo"};conexoes|dados|{"aba":"teia"};acervo|acervo|{"aba":"prateleiras"};movimentos|acervo|{"aba":"movimentos","mov":"retomada"};sabatina|acervo|{"aba":"sabatina"};clube|bastidores||;gestao|diretoria|{"aba":"mesa"}|carreira;entrevista|diretoria|{"aba":"selecao"};reuniao|diretoria|{"aba":"reuniao"};caderno-do-dono|diretoria|{"aba":"ideias"};fundador|fundador||;convites|fundador|{"aba":"convites"};cinemateca|cinemateca||;produtoras|mercado|{"aba":"rivais"};cartaz-filme|acervo|{"obra":"Q220741"};cartaz-serie|acervo|{"obra":"Q1079"};sortear|roteiros|{"aba":"surpresa"};franquias|roteiros|{"aba":"franquias"}|saga;streaming|mercado|{"aba":"streaming"};selo|selo|{"aba":"cara"};selo-loja|selo|{"aba":"loja"};rivais|rivais|{"aba":"vivo"};casas-rivais|rivais|{"aba":"casas"};calendario|rivais|{"aba":"agenda"};disputas|rivais|{"aba":"placar"}|rival:placar;assistente|escritorio|{"aba":"mesa"}|lia;estrelato|estrelato||;escalacao|||escalacao;opcoes|||opcoes:tempo;logotipo|selo|{}|faz:_marca;visual|fundador|{"aba":"perfil"}|faz:_visual;noite-de-estreia|||noite:estreia:3;noite-de-premio|||noite:venceu:3:fim'
LISTA="${LISTA:-$PADRAO}"
trap 'rm -f "$log"' EXIT
# Em grupos de até 20 telas, cada um com o seu limite: uma tela que trava ainda aparece, e máquina lenta não corta a lista.
IFS=';' read -ra TELAS <<< "$LISTA"
cod=0
for ((i = 0; i < ${#TELAS[@]}; i += 20)); do
  grupo="$(IFS=';'; echo "${TELAS[*]:i:20}")"
  # shellcheck disable=SC2086
  xvfb-run -a -s "-screen 0 1600x900x24" timeout "${LIM:-360}" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x900 -- --tool=cena --o=jogo --vaga="$VAGA" ${CLARO:+--claro} $INICIO --semanas=70 "--lista=$grupo" --saida="$out" >> "$log" 2>&1 || cod=$?
done
# A campanha e o tutorial vivem fora da partida comum: cabine, sessão, lata, missão, manual, nova carreira e guia.
if [[ $LISTA == "$PADRAO" ]]; then
  for v in "sala --feitas=1" "sessao --lata=fila" "lata --lata=rolo" "missao --lata=set" "manual" "nova" "guia --lugar=1"; do
    # shellcheck disable=SC2086
    xvfb-run -a -s "-screen 0 1600x900x24" timeout "${LIM:-360}" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x900 -- --tool=cena --o=campanha ${CLARO:+--claro} --ver=$v "--nome=campanha-${v%% *}" --saida="$out" >> "$log" 2>&1 || cod=$?
  done
fi
grep -E '^foto|^aviso|sem filme|SCRIPT ERROR|Parse Error|^ERROR:|^ +at: .*res:' "$log" | awk '!v[$0]++'
if [[ $cod -ne 0 ]] || grep -qE 'SCRIPT ERROR|Parse Error|^ERROR:' "$log"; then echo "FOTOS COM ERRO (saída $cod)"; exit 1; fi
