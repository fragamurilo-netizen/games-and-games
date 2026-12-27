# Câmeras, replays e som

Relato da frente de apresentação (seções 8 e 12 do programa). Arquivos: `scripts/cine/`, `scripts/som/`, `scripts/core/tv_cam.gd`,
`scripts/core/sfx.gd`, `assets/sons/`, `tools/content/sons/`.

## O que mudou no jogo

**Transmissão (`cine/diretor.gd`)**
- Abertura de cada prova: vista aérea do local descendo até a cena, nome da prova e o atleta do jogador de perto.
- Replay do lance: na hora nos esportes de lance (gol, ponto forte, arremesso, salto) e sempre no encerramento. Dois planos por lance,
  o segundo mais perto e mais lento. A velocidade cai chegando ao lance e volta depois dele.
- Plano do vencedor, com a comemoração, a tarja e a vinheta, antes do resultado. Quem não ganhou aparece com a própria colocação.
- Na tela de resultado o local continua vivo, com dois planos que se alternam.
- A cerimônia segue o locutor: conjunto, bronze, prata, ouro, bandeiras e plano final.
- Tudo pode ser pulado com o botão de confirmar. Em Opções: "Replays e aberturas" (Todos, Só no fim, Desligados).

**Câmera (`core/tv_cam.gd`)**: o movimento usa mola amortecida, que parte e chega sem tranco. O balanço do operador acompanha a lente,
o foco pode ficar num ponto e a abertura é dosada por plano. "Tremor da câmera" continua valendo.

**Som**
- Seis canais (Musica, Torcida, Ambiente, Lances, Locutor, Tela) com limitador na saída. A música e a torcida abaixam quando o locutor fala.
- Cinco salas: ginásio, piscina, estádio, campo e estúdio. A reverberação muda com o local da prova (`som/cenario.gd`).
- Os lances têm lugar na cena; os principais têm variações, para não soarem repetidos.
- Passos no instante em que o pé trava no chão, com o som do piso (pista, madeira, tatame, grama, areia), guincho da sola e respiração.
- Torcida em quatro blocos à volta e três camadas que se cruzam com a tensão, mais reações: gol, vibração, "uuh", lamento, palmas e coro.
- Música própria com um motivo de três notas que sobem, os três degraus. Ele abre o jogo e volta no tema, nas vinhetas e na tabela.
- Locutor em português: prova, fase, largada, gol, ouro e cerimônia. Tem volume próprio em Opções.

## Identidade sonora (2.0)

As provas continuam pedindo sons pelo nome geral (`Sfx.play("soco")`). `som/identidade.gd` troca o pedido pelo material, pela força
e pelo lugar daquele esporte, em camadas com atraso próprio; `som/continuo.gd` cuida do que não para (pneu por piso, corrente, catraca,
vento no rosto, roda e trilho do skate, pano da vela, tubo da onda, deslizada no saibro) a partir da velocidade de verdade. Câmera debaixo
d'água abafa o mundo de cima e abre bolhas e ronco (`Mesa.submersa`). São 144 sons novos em cerca de 420 gravações.

- Som novo: uma função em `tools/content/sons/materiais.py` e uma linha no esporte, em `identidade.gd`.
- `bash tools/run.sh identidade_test` joga 30 s de 68 provas e lista o que tocou em cada uma; falha se faltar gravação.

## Como funciona o replay

`cine/replay.gd` guarda os últimos 9 segundos do que se mexe na cena (corpos, bola, malhas trocadas, partículas e sons). Para mostrar, a
prova para, a cena é reposta quadro a quadro e depois volta exatamente ao que era. A prova não recebe passos nesse tempo.
Os ângulos de cada esporte estão na tabela `CFG` de `diretor.gd`. Se um juiz, um adversário ou um placar tapa a vista, a câmera gira
o menos possível até ficar livre.

Com o robô jogando ou sem tela a transmissão não aparece, então os testes de prova não mudam.

## Ferramentas

- `tools/run.sh cine_shot --seco --dur=0 --ev=100m,fut_m`: joga com e sem transmissão e compara o resultado.
  `--base` compara a prova com ela mesma: o 3x3 (`b3_m`) já varia sozinho de uma rodada para outra, sem a transmissão.
- `tools/run.sh --foto cine_shot --ev=judo_m --so=abre,replay,vencedor --out=/tmp/c`: fotos.
- `tools/video.sh 100m saida.mp4 --dur=0 --q=2`: vídeo com som de uma prova inteira.
- `tools/content/sons/fontes.sh` baixa as fontes; `efeitos.py`, `torcida.py`, `musica.py` e `locucao.py` refazem os sons.

Licenças em `CREDITOS.md`.

## Linhas em arquivos de outras frentes

- `core/sport.gd`: criação do diretor, `hold`, `record`, `moment`, `closing` e `Sfx.prova`.
- `core/duel.gd`: `cine.troca()` quando entra outro adversário.
- `core/game.gd`: `_pod_cam`, `_ceremony`, o tempo das bandeiras, o placar escondido no replay e as duas opções novas.
- `core/save.gd`: opções `replay` e `locutor`.
- `venue/fx.gd`: uma linha em `Fx.at`, para a partícula voltar no replay.
