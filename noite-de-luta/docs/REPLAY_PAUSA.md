# Replay e melhores momentos na pausa

A pausa tem duas linhas novas logo depois de Continuar: **Replay** e **Melhores momentos**. Valem no MMA (assistindo ou
jogando), no boxe (assistido e no controle) e no treino. A linha só aparece quando há o que mostrar.

- **Replay** abre oito segundos antes da pausa, tocando. A fita guarda os últimos 5 minutos no PC e 2 no celular.
- **Melhores momentos** passa sozinho até dez lances da luta inteira, cada um com os cortes e a câmera lenta da
  transmissão. Quem mexe na fita assume o comando. Tab (ou o botão na tela) troca de uma fita para a outra.

## Comandos

| | Teclado e mouse | Controle | Toque |
| --- | --- | --- | --- |
| Tocar e parar | espaço, clique | A | botão |
| Voltar e adiantar | ← → (segurar) | gatilhos, com força | segurar o botão |
| Quadro a quadro | `,` `.` | direcional ← → | botão |
| Lance anterior e próximo | Q E | LB RB | botão |
| Velocidade (0,1× a 2×) | ↑ ↓ | direcional ↑ ↓ | tocar na legenda |
| Câmera | C | Y | tocar na legenda |
| Seguir os dois ou um só | F | X | tocar na legenda |
| Girar | arrastar, WASD | analógico direito | arrastar |
| Aproximar | roda, + − | analógico esquerdo | pinça |
| Esconder os comandos | H | R3 | tocar na imagem |
| Trocar de fita | Tab | View | tocar na legenda |
| Voltar à pausa | Esc | B, Start | Voltar |

Câmeras em 3D: TV, De lado, De perto, Rente à lona, De cima, Outro lado, Atrás do vermelho, Atrás do azul e Livre
(girar ou aproximar entra nela). Na vista 2D só há TV, De perto e Outro lado.

## Como funciona

- `fight2d/fight_tape.gd` é a fita. O palco entrega cada quadro que já grava em `_record`. Os últimos 4 s ficam abertos
  (são os mesmos do `_hist`); o resto vira bytes, um quadro por vez, e a cada 30 quadros o rolo é comprimido. Um quadro
  solto pesa uns 50 KB e comprimido pouco mais de 1 KB: dois minutos de MMA dão uns 6 MB. `pair(instante)` devolve os
  dois quadros em volta. **Quadro de gravação não pode guardar objeto**, só dados: a prova confere.
- Os lances grandes (`plays`) seguram os rolos deles, então atravessam a luta. O peso de cada lance é o do `FightReel`.
- No boxe o palco nasce de novo a cada round. A tela da luta guarda a fita e a entrega ao palco novo.
- `ui/replay_deck.gd` é a tela. Ela pega emprestada a imagem da própria luta, sem montar outra arena, e toca os quadros
  por `_apply_frame`. O motor não roda.
- `fight2d/state_keep.gd` guarda todas as variáveis dos scripts de `fight2d/` na abertura e devolve na saída. Uma
  variável nova entra sozinha. O que for cenário ou pesado e não mudar com o replay vai para `SCENERY` ou `SKIP`.
- Na vista 3D a câmera é ligada por `deck_lens`, chamada no começo de `_direct`.

Junto saiu um defeito antigo: quem pulava a entrada ainda na vista geral da arena passava a luta inteira com a grade da
jaula na frente da câmera (`tv_walk_3d.gd::leave`).

## Prova

```
godot --headless --path . --script res://tools/design_shots.gd -- --runner=replay_pausa_runner [--vista=octagon3d] [--boxe [--cheia]]
```

Com tela (xvfb) e `--out=DIR` grava as fotos. Ela confere a fita, os comandos, as câmeras e que a luta volta ao mesmo
instante, com os corpos no mesmo lugar.
