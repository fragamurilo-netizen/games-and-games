# Luta rápida, Competição, Noite e Arcade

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

## Modo Noite

`card_builder_screen.gd` monta o card de 1 a 13 lutas, com competição, arena, ordem, rounds e cinturão. `fight_night_screen.gd` joga as lutas em ordem até a principal. Noites salvas em versões anteriores continuam abrindo.

## Arcade

`arcade_screen.gd` e `arcade_run.gd`. Torre de 6, 8 ou 10 andares, conforme a dificuldade. O rival fica mais forte a cada andar, alguns têm regra especial e o último é o campeão, em cinco rounds. Quem perde tem dez segundos para gastar uma ficha. Placar com as dez melhores corridas.

## Provas

`luta_rapida_runner`, `modos_runner` (aceita `--so=competicao|noite|arcade` e `--ficticio`) e `modos_fotos_runner` para as fotos em celular, tablet e PC. Sem teste em aparelho físico.
