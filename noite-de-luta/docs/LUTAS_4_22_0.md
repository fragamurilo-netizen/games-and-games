# Lutas no padrão da transmissão (frente da 4.22)

Base: 4.21.2 (`9a74c49a`), branch `claude/project-thread-luhy0v`. Esta frente não muda o número da versão nem o código do APK.

## O pedido

"Quero alcançar um novo padrão de simulação, animação, movimento, qualidade nas lutas. (vídeo) analise esse video por completo, veja as movimentações, movimentos, como funciona uma luta de mma, nocautes, finalizações etc... E entregue isso no meu jogo"

O vídeo é "BEST UFC FIGHTS FROM 2026" (2h45m35s, sete lutas). Ele foi visto do começo ao fim em quadros parados, um a cada 5 segundos, mais sequências densas dos momentos importantes. Não houve reprodução contínua nem som. Nenhum quadro do vídeo entrou no jogo ou no repositório.

## O que o vídeo mostrou e o que mudou

| No vídeo | Antes no jogo | Agora |
|---|---|---|
| O árbitro parte no instante da queda, agarra quem bate e põe o corpo no meio | Entrava andando com os dois braços no alto | Corre, agarra pelo ombro, separa, encerra com um braço e se ajoelha ao lado do caído. Em pé, abraça quem perdeu |
| Golpes seguidos em cima de quem caiu até a separação | Um a cada 0,42 s, no ar, na altura do peito | Um a cada 0,33 s, debruçado sobre a cabeça. O motor manda até quatro, conforme a pancada e o árbitro |
| Quem vence dispara para a grade, e a câmera corta para ele | Ficava parado ao lado do caído | Corre de braços abertos até perto da tela. O frio sai andando e o humilde se ajoelha |
| O replay só vem depois da comemoração | Replay logo depois da queda | Pelo menos 3 segundos ao vivo depois da separação |
| Clinch de peito colado, um de costas na tela | Quadris afastados | Preso em pé na tela, com o outro colado e uma perna entre as dele |
| Quem é derrubado na grade senta nela para subir | Deitado longe da tela | Sentado com o outro abraçado na cintura, golpes dali, meia-guarda sentada e de quatro |
| Câmera filma através da grade | O painel sumia | O arame fica, fora de foco perto da lente |
| Cortes a cada 7 a 12 segundos entre a câmera principal, o ombro e a beira da jaula | Quase sempre de lado | Planos de canto, por cima do ombro e mais fechados no celular em pé |
| Mãos baixas fora do alcance, tronco reto | Luvas no queixo o tempo todo | Luvas descem quando ninguém alcança e sobem quando a distância fecha |

## Medidas

Posturas medidas com o mesmo detector de pose (RTMO) no vídeo e no jogo filmado pela câmera da luta, mediana:

| | UFC | Antes | Agora |
|---|---|---|---|
| Punho em relação ao ombro (em troncos) | −0,39 | −0,04 | −0,23 |
| Inclinação do tronco | 4,9° | 5,6° | 5,2° |
| Dobra do joelho | 19,9° | 23,1° | 17,4° |

Onde a luta acontece, em 60 lutas simuladas:

| | Antes | Agora |
|---|---|---|
| Em pé | 44,3% | 47,0% |
| Clinch | 29,8% (61% dele na grade) | 25,2% (69% na grade) |
| Chão | 25,9% (31% dele na grade) | 27,8% (52% na grade) |
| Clinches que chegam à grade | 48% | 67% |
| Clinch mais longo (nove em cada dez terminam antes) | 88,7 s | 66,3 s |

O árbitro separa o clinch parado depois de cerca de 24 segundos, conforme o jeito dele. Aparece "Pouca ação no clinch, o árbitro separa os dois."

As mudanças do motor valem nas lutas assistidas e nas carreiras com simulação completa. O resto do mundo anda como antes: a impressão de 26 semanas (`tests/mundo_26sem.txt`) saiu idêntica.

## Testes

- Prova nova: `tools/parada_probe.gd` (chegada do árbitro, velocidade da corrida, distância de quem venceu, clinch e chão na tela).
- `decade_gate` passou nos dois papéis (empresário e presidente).
- `distancia_soco_probe` é instável e já era na 4.21.2. Detalhes em [PASSAGEM_LUTAS_4_22.md](PASSAGEM_LUTAS_4_22.md).

## Limites

- Nada foi medido em celular de verdade.
- As mãos seguem mais altas que no UFC: a diferença caiu mais ou menos pela metade, não sumiu.
- As posturas novas na grade foram desenhadas, não gravadas: não existe captura livre de grappling.
