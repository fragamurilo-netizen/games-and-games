# Passagem da frente das lutas (4.22)

Escrita em 29/12/2026, 23h15 (Brasília), a pedido do dono: "handoff de tudo e termine pro meu colega continuar".
Leia também [LUTAS_4_22_0.md](LUTAS_4_22_0.md) (o que mudou para quem joga, com as medidas) e [LUTA_3D.md](LUTA_3D.md) (como funciona por dentro).

## Onde está

| Item | Valor |
|---|---|
| Branch | `claude/project-thread-vz0whn` |
| PR | [#340](https://github.com/fragamurilo-netizen/games-and-games/pull/340), base `claude/project-thread-luhy0v` (4.21.2, `9a74c49a`) |
| Versão e código do APK | Não mudei. As frentes da 4.22 se juntam no fim |
| Dono da frente | Corpo, movimento, câmera da luta e motor. Rosto, cabelo, barba, pele e expressão são da frente dos rostos |

Pedido do dono, nas palavras dele: "Quero alcançar um novo padrão de simulação, animação, movimento, qualidade nas lutas. https://www.youtube.com/watch?v=ZEx7yhoy3jQ analise esse video por completo, veja as movimentações, movimentos, como funciona uma luta de mma, nocautes, finalizações etc... E entregue isso no meu jogo"

## Feito

- **Fim da luta**: árbitro que corre, agarra, separa e encerra; golpes depois da queda; pernas que cedem no nocaute técnico em pé; vencedor que corre para a grade; câmera que corta para ele; replay só depois. `fight_stage_2d.gd` (`_ref_stops`, `_stop_time`, `_runs_off`, `_pounce_pose`) e `Rig2D.run_feet`.
- **Clinch na grade**: peito colado, um de costas na tela (`_pin_to_wall`).
- **Chão na grade**: sentado na tela com o outro na cintura, sentado apanhando, meia-guarda sentada e de quatro apanhando (`mat_positions.gd`, fichas com `wall`).
- **Câmera**: planos de canto e por cima do ombro, mais perto no celular em pé, e imagem através do arame (`fight_view_3d.gd`, `cage_focus.gdshader`).
- **Guarda**: mãos descem fora do alcance (`Capture._slack`), tronco mais reto.
- **Motor**: clinch caminha até a grade, o árbitro separa o clinch parado e os golpes depois da queda variam com a pancada e o árbitro (`fight_engine.gd`).

Nada de código ficou pela metade: o que está na branch compila e passou nas provas abaixo.

## Falta

Em ordem do que mais aproxima o jogo do vídeo:

1. **Vencedor que sobe na grade.** No vídeo ele está em cima dela 3 segundos depois da separação. Aqui ele corre e para perto. A pose de subir já existe no anúncio (`_victory_support`, gesto 1).
2. **Mãos ainda altas**: punho a −0,23 de tronco do ombro, contra −0,39 no UFC. Ajuste em `Capture.arm` (`loose`) e na faixa `RELAX`. O joelho ficou um pouco mais esticado que no UFC (17,4° contra 19,9°).
3. **Quem sente o golpe e se agarra**: em Topuria x Gaethje (83:40) o derrubado mergulha na perna do outro em vez de cair. O jogo derruba e levanta.
4. **Gravata e controle de cabeça de frente** no chão aberto, com o de baixo de bruços ou de quatro (83:44 a 84:08 e 91:20 a 91:45). Só existe a frontal como finalização.
5. **Finalizações**: o pedido citava finalizações, e esta frente não mexeu nelas. O vídeo não tem nenhuma luta terminada assim, então ele não serve de referência para isso.
6. **Clinch gravado**: as posturas de agarrada são desenhadas. Não achei captura livre de grappling.
7. **Teste em celular de verdade.** Nada foi medido em aparelho.

## Testes

Rodados aqui, em Linux sem placa de vídeo, todos aprovados:

- 68 provas de luta, movimento, contato, câmera, chão, clinch, arena e motor, incluindo `incident_probe --check`, `fight_soak --n=60`, `strike_contact_3d` a 60 e 30 quadros, `quadril`, `tranco`, `feet_scan`, `gait` e `range_response`.
- `decade_gate` nos dois papéis (empresário e presidente).
- `world_fingerprint`: 26 semanas idênticas à 4.21.2. O motor novo só vale nas lutas assistidas e nas carreiras com simulação completa.
- Prova nova: `tools/parada_probe.gd`, já no workflow.

Reprovaram aqui e foram corrigidas: `arcos` e `dedos-3d`. O replay do fim tratava o braço do soco como comemoração. Nenhum limite foi afrouxado.

**No GitHub, no commit `c3486376`**: `verificar`, `atletas`, `carreira` e `dez-anos` aprovados. `transmissao` parou na prova `distancia-soco`, e as que vêm depois dela nesse grupo (`arena-3d`, `corpo-3d`, `rosto-3d`, `entradas`, `parada-e-grade` e o bloco do editor) não chegaram a rodar.

**`distancia-soco` já era instável na 4.21.2.** O soco reto no corpo (`direto_corpo`) chega com o cotovelo perto de 100 a 115 graus ou perto de 170, com seis amostras, e a mediana pula de um grupo para o outro. O mínimo é 118. Seis rodadas de cada aqui: a 4.21.2 reprovou duas, esta branch uma. A frente dos rostos achou por que o resultado varia: a sonda deixa a luta andar um quadro no tempo real da máquina. Com `set_process(false)` na vista e no palco antes do `await process_frame`, ela dá sempre o mesmo valor, 113 graus nesta branch segundo aquela frente. Ou seja, falta corrigir o braço de verdade: do lado 0 (canto esquerdo) ele chega dobrado sempre, nas duas versões, entre 74 e 111 graus. O golpe está em `direto_corpo` de `fight_stage_2d.gd` e o contato em `strike_contact_3d.gd`.

**Para conferir no motor**: a frente dos rostos viu, numa luta encerrada no terceiro round, uma matéria com 128 a 2 em golpes significativos. Não investiguei.

Já reprovavam antes e não estão no workflow: `tools/duel_space_test.gd` e `tools/fight_consistency.gd`.

## Cuidados

- Estado novo que muda a pose do 3D precisa entrar em `Capture.tape`, senão o replay mostra outra coisa. Quem pega isso são `striking_arc_probe` e `hands_feet_3d_probe`.
- `brain._ended` continua verdadeiro durante o replay do fim. Para saber se a luta acabou ao vivo, teste também `brain.replay.is_empty()`.
- A soltura das mãos usava a distância do ombro ao rosto e passou a usar a distância entre os quadris, porque a primeira não se repetia no replay.
- `_act.dur` do fim da luta é esticado até `_stop_time() + LIVE_AFTER`. Quem mexer no tempo da queda mexe em tudo que vem depois.
- `step_feet` não acompanha acima de uns 3 U/s, e o pé desliza. Para correr use `run_feet`.
- O portão de dez anos é caótico: compare com a base antes de concluir que algo piorou.
- `tools/arte_leve_runner.gd.uid` aparece sozinho na importação e não entra no commit.
- O código desta frente já está dentro do PR #341 (branch `claude/project-thread-ujz6ex`) no commit `c3486376`. Depois dele só entraram documentos e duas ferramentas de medir.
- Possíveis conflitos na junção: `fight_view_3d.gd` (a frente dos rostos também mexe nele), `verificar-noite-de-luta.yml` (uma linha nova depois de `entradas`) e `docs/LUTA_3D.md`. Não mexi em `HANDOFF.md` nem em `PASSAGEM.md` para não criar outro.

## O que o vídeo ensinou

"BEST UFC FIGHTS FROM 2026", canal do UFC, 2h45m35s. **Vi do começo ao fim, em quadros parados**: um a cada 5 segundos de 0:00 a 165:35, mais oito sequências de 0,6 a 1,2 segundo por quadro nos momentos decisivos. Não vi em reprodução contínua nem com som, então ritmo de golpe e som não saíram daqui. Os nomes vêm das legendas do vídeo, algumas quase ilegíveis nos quadros.

| Trecho | Luta | Como termina |
|---|---|---|
| 0:00 a 17:55 | Hokit x Blaydes, pesados | Decisão. Muito clinch na grade (2:20 a 3:05, 4:20 a 4:35) |
| 18:00 a 46:40 | Gaethje x Pimblett | Decisão. Chão na grade (20:05 a 20:30, 28:05 a 28:30, 29:20 a 29:45) e clinch na grade (37:50 a 38:55) |
| 46:45 a 71:10 | Van x Taira | Nocaute técnico em pé, na grade (69:36 a 69:44) |
| 71:15 a 92:50 | Topuria x Gaethje | Para no intervalo entre rounds (91:50) |
| 92:55 a 109:50 | McMillen x adversário de nome ilegível nos quadros | Decisão. Chão através da grade (107:00 a 108:20) |
| 110:00 a 138:55 | Van x Pantoja 2 | Decisão. Muito chão: 110:40 a 113:20 e 128:40 a 132:20 |
| 139:00 a 165:35 | Gane x Hokit, pesados | Decisão. Quase toda em pé |

O vídeo tem poucos nocautes limpos e nenhuma finalização. Para esses dois assuntos vale procurar outra referência.

**A parada de Van x Taira, quadro a quadro**
- 69:36,7 a 69:41,7: quem está batendo não para. Quem apanha se cobre, dobra o tronco e volta.
- 69:42,3: o árbitro alcança as costas dele com um braço esticado, enquanto o último soco ainda entra.
- 69:42,9: o árbitro já está no meio. Quem apanhou cai de joelhos sozinho, sem ninguém bater.
- 69:44,2: o vencedor sai correndo. 69:44,8 está no centro, 69:46,0 pula na grade, 69:47,3 está em cima dela.
- A câmera vai com o vencedor e larga o perdedor.

**A queda de Topuria x Gaethje**
- 83:39: soco. 83:40: quem sentiu mergulha na perna do outro, não cai de costas.
- 83:43 a 83:49: o outro contorna e controla a cabeça. O de baixo fica de bruços.
- 83:53 em diante: câmera fechada na altura da lona, no rosto de baixo.

**Clinch na grade**: peito com peito, quem está preso fica em pé com as costas inteiras na tela e os pés um palmo à frente do quadril. Quem prensa põe a cabeça do lado do queixo e uma perna entre as dele. Dura dezenas de segundos, com pouca coisa acontecendo.

**Chão na grade**: quem é derrubado quase nunca fica deitado longe dela. Senta com as costas na tela, põe a mão de fora na lona e tenta subir. O de cima abraça a cintura com a cabeça de lado. Outra posição comum é de quatro, com os cotovelos na lona e as mãos no rosto.

**Câmera**
- Corta a cada 7 a 12 segundos, sempre entre golpes.
- Plano principal do alto, na diagonal, com os dois inteiros. Entre uma volta e outra, plano da beira da jaula cortado no joelho e por cima do ombro.
- No chão alterna de cima, na altura da lona e através da grade. O arame aparece nítido quando a câmera está longe e borrado quando está perto.

**Em pé**: fora do alcance as duas mãos ficam na altura do peito, às vezes na cintura. Sobem quando a distância fecha. O tronco é quase reto.

### Medidas

Detector de pose RTMO-m, 126 corpos do UFC em quatro folhas de quadros em pé (Topuria x Gaethje, McMillen, Van x Pantoja e Gane x Hokit) e a luta de semente 11 do jogo filmada de 2 a 50 segundos, só os quadros com os dois em pé (136 corpos na 4.21.2, 152 nesta branch). Medianas:

| | UFC | 4.21.2 | Esta branch |
|---|---|---|---|
| Punho em relação ao ombro (troncos) | −0,39 | −0,04 | −0,23 |
| Inclinação do tronco | 4,9° | 5,6° | 5,2° |
| Dobra do joelho | 19,9° | 23,1° | 17,4° |

Para repetir: `tools/luta3d_filme.gd` filma e `tools/captura/video/medir_postura.py` mede. Onde a luta acontece: `tools/tempo_posicao_probe.gd` (os números estão em `LUTAS_4_22_0.md`).

## Para ver

`fight_strip.gd -- --3d --case=NOME`, com tela (não `--headless`). Casos novos: `ko_segue`, `ko_segue_cara`, `ko_saida`, `parede` e `chao_grade`. A comemoração troca com `--festa=guerra|show|frio|humilde`. Para comparar com a 4.21.2, faça um worktree de `9a74c49a`, copie para lá a pasta `.godot` e este `fight_strip.gd`, e use `--frames=PASTA --every=3` nos dois.
