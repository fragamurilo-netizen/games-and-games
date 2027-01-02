# Luta rápida, Lutas históricas, Reinado, Competição, Noite e Arcade

Pedido do dono em 30/12/2026: seleção de lutador no estilo do UFC Undisputed 3, com troca de peso, organização, arena, competição e lutador, mais os modos Competição, Noite e Arcade. O arranjo segue a referência. Arte, letras e cores são do CagePulse.

## Luta rápida

`scripts/ui/screens/select_screen.gd`. Os dois corpos ficam nas pontas e os elencos rodam em duas colunas de rostos.

| Ação | Controle | Teclado |
|---|---|---|
| Trocar o peso | LB e RB | PgUp e PgDn |
| Trocar a organização do lado em foco | esquerda e direita | ← e → |
| Trocar o lutador | cima e baixo | ↑ e ↓ |
| Confirmar ou desfazer | A e B | Enter e Esc |
| Comparar | X | C |
| Sortear | Y | R |
| Lutar | Start | botão Lutar |

No toque, arraste a coluna de rostos. A placa com o nome abre busca, edição, modelos e criação por estilo. A competição e a arena acompanham a organização dos dois até o jogador escolher outra. O cartaz antigo virou **Duelo de estilos**, no menu **Mais**.

Os elencos vêm de `ExhibitionRoster`, montado uma vez para o mundo real e outra para o fictício e guardado no aparelho. A carreira nunca é alterada.

## Modo Competição

`cup_screen.gd` e `cup_run.gd`. Grand Prix de 4, 8 ou 16, em mata-mata, ou temporada de 6 atletas, todos contra todos com final entre os dois primeiros. Dá para lutar, assistir ou simular cada luta. Um arquivo por mundo e lista de campeões.

O Grand Prix pode ser **numa noite só** (campo Lutas). O dano, o corte e o inchaço de uma luta vão para a próxima, com 22% do corpo recuperado no intervalo (`BREAK`). Um rival que venceu com desgaste acima de 0,60 (`UNFIT`) não volta, e um dos dois reservas entra no lugar. Sai no máximo um por fase. O jogador nunca é tirado: a escolha de seguir machucado é dele.

## Modo Noite

`card_builder_screen.gd` monta o card de 1 a 13 lutas, com competição, arena, ordem, rounds e cinturão. `fight_night_screen.gd` joga as lutas em ordem até a principal. Noites salvas em versões anteriores continuam abrindo.

## Lutas históricas

`historic_screen.gd` e `historic_fights.gd`. São as 386 lutas da história do jogo, de 1993 a 2026, cada uma com dia, evento, arena, cidade e o cartel com que cada um subiu naquela noite. A lista abre nas maiores noites e filtra por época e categoria.

- **Dois lados.** Com quem venceu, o jogador repete a história. Com quem perdeu, muda. Cada lado tem três objetivos, que aparecem por cima da luta no começo de cada round e quando um deles muda (`goal_strip.gd`).
- **Começa do início ou no round decisivo.** No segundo caso os rounds anteriores já foram disputados pelo motor, com dano, fôlego e cartões de verdade. Quem virou a luta na vida real chega atrás nos cartões.
- **Atletas da época.** Quem tem ficha na história usa os atributos do auge. Quem ainda luta hoje mantém rosto e corpo do elenco. Idade, cartel e peso são os da noite. A diferença de nível entre os dois nunca passa de 8, para nenhum lado virar castigo.
- **Depois da luta**, a tela compara o que aconteceu com o que o jogador fez e diz o que mudaria na linhagem do cinturão. Vencer uma luta de cinturão abre um Reinado a partir dali.

Os fatos estão em `data/world/lutas_historicas.json`, gerado por `tools/lutas_historicas.py`. Resultado, tempo, golpe e cartel saem das carreiras que o jogo já tinha (`arquivo_mma.json` e `carreiras.json`). Arena, cidade, altura, envergadura e o cartel de quem não tem carreira nossa vêm de páginas da Wikipédia em inglês, só os fatos ([lista de eventos](https://en.wikipedia.org/wiki/List_of_UFC_events)). A arte marcial e o nível dos adversários sem ficha são escolha nossa.

Os cartões citados nos textos foram conferidos em [UFC 278](https://www.espn.com/mma/story/_/id/34433821/leon-edwards-takes-kamaru-usman-ufc-title-5th-round-head-kick-ko), [UFC 281](https://www.sportskeeda.com/mma/news-alex-pereira-vs-israel-adesanya-scorecard-ufc-281), [UFC 275](https://sports.yahoo.com/ufc-275-scorecard-glover-teixeira-090558562.html), [UFC 189](https://bjpenn.com/mmanews/macdonald-was-up-3-1-on-scorecards-before-lawlers-finish), [UFC 196](https://www.sherdog.com/blog/Picture-Miesha-TateHolly-Holm-Scorecard-from-UFC-196-101383), [UFC 241](https://sherdog.com/news/news/UFC-241-Cormier-vs-Miocic-2-PlaybyPlay-Results-Round-Scoring-160229), [UFC 285](https://dknetwork.draftkings.com/2023/03/04/live-updates-round-by-round-scoring-winner-for-valentina-shevchenko-alexa-grasso-at-ufc-285/) e [UFC 245](https://sportskeeda.com/mma/news-kamaru-usman-vs-colby-covington-scorecard-how-judges-score-fight).

Nos mundos fictícios, os nomes e os eventos são trocados e a arena não aparece. Na edição da loja, `tools/edicao_loja.gd` grava o arquivo já com os nomes trocados e sem a arena.

## Reinado

`reign_screen.gd` e `reign_run.gd`. Um campeão, um cinturão e três desafiantes por vez: o primeiro da fila, um nome mais abaixo que aceita logo e um que pede mais tempo. Não há limite de defesas, o estado é gravado a cada luta e dá para parar quando quiser.

- **O corpo cobra.** Cada defesa deixa dano, e só o tempo até a próxima cura. A barra de cada desafiante mostra como o campeão chega naquela data.
- **Fugir tem preço.** Depois de passar duas vezes na frente do primeiro da fila, surge um campeão interino e a próxima defesa é contra ele.
- **O tempo passa.** O campeão envelhece e perde velocidade, fôlego e queixo depois dos 34 anos (36 nos dois pesos mais altos). Cada desafiante chega em fase um pouco melhor.
- **A partir da história**, os desafiantes são os que vieram depois na vida real, e cada luta entra em um card daquele mês.
- **Maiores reinados** põe os do jogador na mesma lista dos reinados reais da categoria.

As esperas seguem o que se mede em carreiras de verdade: 168 dias na mediana depois de uma vitória.

## Arcade

`arcade_screen.gd` e `arcade_run.gd`. Torre de 6, 8 ou 10 andares, conforme a dificuldade. O rival fica mais forte a cada andar, alguns têm regra especial e o último é o campeão, em cinco rounds. Quem perde tem dez segundos para gastar uma ficha. Placar com as dez melhores corridas.

## Entrada no menu

`ModeCards.cards()` (`scripts/ui/modes/mode_cards.gd`) devolve os dois modos novos com nome, uma linha, imagem, o que está guardado e como abrir. Qualquer menu pode usar.

## Luta que não começa do zero

`fight_night.gd` lê `Night.START` do mundo da luta: corpo com que cada um chega, round em que ela abre, placar até ali, rivalidade, peso e regra da noite. `Night.BODIES` guarda como cada um saiu. Nada disso entra em save de carreira, e a simulação da carreira não mudou (`world_fingerprint` igual).

## Provas

`modos_historicos_probe` joga os motores sem tela: as 386 noites, lutas abertas no round decisivo, reinados e torneios inteiros no automático (`--so=noites|inicio|reinado|torneio`, `--ficticio`). `modos_historicos_runner` percorre as telas (`--so=historicas|historica_luta|reinado|reinado_historia|noite`).

`luta_rapida_runner`, `modos_runner` (aceita `--so=competicao|noite|arcade` e `--ficticio`) e `modos_fotos_runner` para as fotos em celular, tablet e PC. Sem teste em aparelho físico.
