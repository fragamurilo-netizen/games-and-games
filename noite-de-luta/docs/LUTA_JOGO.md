# Luta em modo jogo: comandos, finalização e reprises

Referência de mecânica: UFC Undisputed 3. Arte, nomes e telas são próprios. Só vale para quem controla o atleta: a luta da CPU e o mundo da carreira continuam iguais (`world_fingerprint` dá o mesmo valor).

## No PC

Na tela inicial, use as setas ou o direcional. Enter ou A abre o modo selecionado. Em Luta rápida, Y abre o duelo de 77 kg. X mostra a demonstração Lessa × Brook. Para trocar de capa, use Q e E ou LB e RB. F1 abre os controles e F2 abre as opções.

Na seleção, confirme o primeiro atleta com A e o foco passa para o segundo. Em luta com teclado ou controle, as barras coloridas da faixa central indicam o fôlego. O filete mais fino mostra quanto resta para outra explosão. O tom dourado avisa que essa reserva está baixa.

## Experimente a luta de 77 kg

Na **Luta rápida**, abra **Mais → Boxe × Wrestling · 77 kg**. O boxeador tem 1,87 m e 1,95 m de envergadura. O wrestler tem 1,74 m e 1,78 m de envergadura. Escolha um canto, confirme os dois atletas e lute no modo **Jogo**. A seleção conserva as regras da sua competição. Para testar o apoio na grade, escolha uma arena com jaula.

- De vermelho, use o jab para medir. Se o rival sair por fora do direto, avance na diagonal para fechar a saída. O gancho cobre a rota lateral. Socar no vazio atrasa a volta da mão.
- De azul, esquive para fora da linha ou mantenha a guarda alta. Espere o adversário perder a base para entrar nas pernas. No clinch, dispute o braço antes de tentar virar.
- Por baixo, em guarda ou meia-guarda, faça a ponte perto da grade. Quando aparecer **Apoio na grade**, tente levantar ou repor a guarda. A abertura dura pouco. Por cima, colar o peito dificulta a saída. Erguer o tronco dá força ao golpe e abre espaço para a fuga.
- No celular, mova com o polegar esquerdo e deslize o direito do bloqueio até o golpe. Nas opções de controle, ajuste o tamanho e a altura dos botões. A faixa fina debaixo da resistência mostra o fôlego para a próxima explosão.

## Comandos

Em **Pausa > Comandos da luta** dá para voltar ao **Painel de ações**. **Ver comandos** abre o guia, com o desenho dos botões do controle ligado (PlayStation, Xbox, Nintendo) ou as teclas.

| Ação | DualSense | Xbox | Teclado |
|---|---|---|---|
| Soco esquerdo, soco direito | □, △ | X, Y | U, I |
| Chute esquerdo, chute direito | ✕, ○ | A, B | J, K |
| Golpe forte (para trás: de baixo para cima) | analógico + golpe | igual | WASD + golpe |
| Golpe técnico (chute alto, cotovelo, giratório) | L1 + golpe | LB | Q |
| Golpe baixo | L2 + golpe | LT | E |
| Bloqueio alto, bloqueio baixo | R1, R2 | RB, RT | Shift, C |
| Esquiva | R1 + analógico | RB | Shift + WASD |
| Finta | R1 + R2 + golpe | RB + RT | Shift + C + golpe |
| Passo, arrancada | toque seco, L3 | igual | toque, X |
| Trocar a base, finalizar no chão, trocar a chave | R3 | R3 | F |
| Clinch, queda | direito à frente, L2 + direito à frente | igual | setas, E + setas |
| Transição menor, transição maior | direito para cima, para baixo | igual | setas |
| Provocar, câmera, pausa | direcional, Select, Start | igual | T, V, Espaço |

No **Pro**, a transição pede um quarto de volta no analógico direito. O toque tem dois analógicos, os quatro golpes e os modificadores.

Diferença conhecida: o motor não tem soco de baixo para cima no chão. Ali esse comando vira prender ou enquadrar.

Arquivos: `scripts/systems/pad_moves.gd` (botão para ação), `pad_gestures.gd` (empurrar, girar, tocar), `scripts/ui/components/play_pad.gd`, `scripts/ui/control_guide.gd`. `scripts/ui/pad_icons.gd` desenha qualquer botão: `PadIcons.make("accept", 32)`.

## Finalização no anel

`scripts/systems/sub_duel.gd` faz a conta e `scripts/ui/components/sub_ring.gd` desenha.

- Cada atleta tem uma barra que corre pelo octógono. Quem ataca precisa cobrir a barra do rival. Quem defende foge.
- Enquanto cobre, a pegada aperta. Descoberta, ela afrouxa. O medidor do meio decide.
- Habilidade, fôlego, posição e dano mudam o tamanho e a velocidade das barras.
- R3 troca a chave quando a posição permite. O atacante também pode soltar.

`tools/sub_duel_probe.gd` prova que ficar parado perde, que fugir bem escapa e que atacar parado não finaliza.

## Reprises

- O fim da luta passa em três ângulos: plano aberto, rosto e de cima. Qualquer golpe, Start ou toque pula.
- Antes do resultado vêm os melhores momentos da luta inteira, até quatro lances de qualquer round (`RoundBroadcast.play_album`).

Provas: `tools/play_pad_runner.gd` e `tools/replay_fim_runner.gd` (`--final=FIN` termina em finalização).

Sem teste em celular nem com controle físico.
