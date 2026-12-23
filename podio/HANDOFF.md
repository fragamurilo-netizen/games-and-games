# Pódio: passagem de trabalho

Atualizado em 22/12/2026. Branch: `claude/project-thread-ddmyl1`. Ainda **sem PR**. Já existe uma prévia para Windows (0.2), gerada
por `bash tools/exportar.sh`.
Quem pegar daqui não precisa da conversa original: está tudo neste arquivo, no [AGENTS.md](AGENTS.md) e no código.

## O pedido do dono

1. Jogo de olimpíadas divertido, com animação realista, nomes realistas, gráfico estilizado mas com proporções reais e
   **todos os esportes atuais** com jogabilidade divertida e realista. Desenvolver até ficar pronto.
2. Gráficos bem melhores e torcida mais realista. Feito.
3. Suporte total a controles. Feito, testado só com controle simulado.
4. Roupas melhores, com física no tecido. Feito.
5. Usar no surfe e na natação a água do jogo de surfe (Swellborn). Feito.

## Decisões tomadas

- Nome "Pódio", pasta `podio/`, Godot 4.7.2 Forward+, PC. Programa de verão de 2028, 36 esportes. Inverno só depois.
- Marca fictícia "Jogos Mundiais 2028", sem marcas olímpicas, porque o repositório é público.

## Como rodar

```bash
cd podio                              # godot 4.7.2 no PATH ou em ~/.local/bin
godot --path .                        # joga
bash tools/chk.sh                     # importa e compila todos os scripts
bash tools/provas.sh "fut_m 100m" "1 2 3"      # o robô joga sem tela; DBG=1 mostra placares
G=3 bash tools/fotos.sh "fut_m 9,16,24"        # fotos nos segundos pedidos e uma grade
bash tools/run.sh flow_test --dias=2  # menu, campanha, provas, resultado, pódio e final, com teclas de verdade
bash tools/exportar.sh                # gera o .zip para Windows
bash tools/run.sh pad_test            # controles (eventos simulados)
bash tools/run.sh --foto menu_shot    # telas do menu
bash tools/run.sh --foto body_shot --kits=futebol,raquete:f   # uniformes
```

Depois de clonar, rode `tools/chk.sh` uma vez: ele cria as classes e importa os arquivos. `Killed` no fim das fotos é normal.
`tools/prova.py` acrescenta provas em `data/esportes.json`.

## Onde fica cada coisa

| Caminho | O que é |
| --- | --- |
| `data/esportes.json` | Todas as provas: script, uniforme, corpo, textos de ajuda e parâmetros `p` |
| `data/paises.json`, `nomes.json` | Países, cores, forças por esporte e nomes |
| `scripts/core/sport.gd` | Base das provas: `_setup`, `_play`, `_tick`, `_hud`, `_bot`, `finish` |
| `scripts/core/duel.gd` | Torneio de confronto: semifinal, final e bronze. Chame `over(venceu, texto)` |
| `scripts/core/mover.gd` | Jogador em campo: anda, encara, salta, faz gesto e clipe |
| `scripts/core/ctl.gd` | Entrada: teclado, controle, vibração, troca de botões e ícones |
| `scripts/core/game.gd`, `hud.gd`, `kits.gd`, `save.gd` | Menus e campanha, placar, uniformes, dados salvos |
| `scripts/athlete/` | Corpo, poses, clipes, roupas (`garment.gd`) e tecido na placa de vídeo (`cloth.gd`) |
| `scripts/venue/` | Estádios, ginásios, piscina, público, bolas e efeitos |
| `scripts/sports/` | Um arquivo por família de esporte |
| `agua/` | Água do Swellborn. Leia `agua/LEIA-ME.md` |

## Estado

**109 provas jogáveis.** Todas passaram pelo robô do começo ao fim e foram conferidas em foto.

| Família | Arquivo | Provas |
|---|---|---|
| Corridas e ritmo | `race_track.gd`, `race_pace.gd`, `boat_race.gd`, `swim.gd` | atletismo de pista, maratona, ciclismo, triatlo, águas abertas, remo, canoagem, natação |
| Campo e força | `field_jump.gd`, `field_throw.gd`, `lifting.gd`, `golf.gd`, `shooting.gd` | saltos, lançamentos, peso, golfe, arco e tiro |
| Notas | `air.gd`, `routine.gd` | saltos ornamentais, trampolim, ginástica, rítmica, nado artístico |
| Lutas | `fight.gd`, `grapple.gd`, `fencing.gd` | boxe, taekwondo, judô, luta, esgrima |
| Raquete e vôlei | `racket.gd`, `volley.gd` | tênis, mesa, badminton, squash, vôlei, praia |
| Times | `team.gd`, `basket.gd`, `rugby.gd`, `flag.gd` | futebol, handebol, hóquei, polo, lacrosse, basquete, 3x3, rugby 7, flag |
| Taco | `bat.gd` | beisebol, softbol e críquete: a jogada inteira é calculada em `_plan()` e depois encenada |
| Corredeira | `slalom.gd` | canoagem slalom K1: corrente, remansos, 18 portas, penalidades |
| Pentatlo moderno | `pentathlon.gd` (estende `fencing.gd`) | esgrima de um toque, obstáculos, 200 m livre e laser run num estádio só, com pontos e largada pela diferença |
| Bicicleta na terra | `dirt.gd` | BMX corrida (semifinal e final) e mountain bike: pista em perfil de altura, segurar na descida e soltar na subida |
| Prancha e pista | `surf.gd`, `park.gd` | surfe (onda do Swellborn), skate park e street, BMX freestyle |
| Vela | `sail.gd` | dinghy e windsurfe, com vento, rajadas e boias |
| Hipismo | `ride.gd`, `dressage.gd`, `scripts/horse/horse.gd` | saltos com desempate, cross-country, adestramento livre. O cavalo sai de `tools/content/gerar_cavalo.py` (malha, ossos, sela) e anda por cinemática inversa; fotos com `tools/horse_shot.gd` |
| Escalada | `climb_speed.gd`, `climb.gd`, `climber.gd` | velocidade, dificuldade e boulder |

Para criar outro esporte de time, estenda `TeamSport`: `_rules()` define números e formações, e dá para trocar `_venue`,
`_end_line` (o que acontece na linha de fundo), `_shoot`, `_quality` (quando a IA chuta) e `_cams`. Com `DBG=1` cada partida
imprime placar, chutes e posse; sem isso, nada aparece. Confrontos (semifinal, final) estendem `Duel`; o resto estende `Sport`.

## O que falta, na ordem

1. Encurtar o tênis de mesa (`mesa_m`): a partida é longa. Sugestão: ganhar em 7.
2. Água nova também em águas abertas e triatlo (`race_pace.gd` ainda usa `Stage.water`).
3. Rodar todas as provas de novo e o `flow_test` com a campanha inteira. Com 2 dias jogados (15 provas) passou sem falhas.
4. Workflow de verificação no GitHub, como `verificar-cidades-vivas.yml`.
5. Licenças e créditos num arquivo e na tela do jogo, e entrada do Pódio no `AGENTS.md` da raiz.
6. Versão final para Windows, fotos, vídeo e PR para a `main`.

## Não verificado

- Desempenho em placa de vídeo real. Até aqui só houve renderização por software.
- Controle físico e vibração de verdade.
- O `.exe` no Windows. O pacote exportado para Linux passou em 8 provas e desenhou certo; o Wine daqui não abre nem o
  executável oficial do Godot, então o do Windows só pode ser testado num PC.

## Origem dos materiais

- Movimentos: CMU Motion Capture Database (uso livre) e Universal Animation Library do Quaternius (CC0).
  Ver `tools/content/gerar_clipes.py`.
- Corpos, cabelos e roupas de base: MakeHuman (CC0). Ver `assets/humanos/makehuman/LEIAME.md`.
- Bandeiras: flag-icons (MIT). Fonte: Barlow (OFL). Sons, texturas e placas: gerados em `tools/content/`.
- Água: copiada de `mare-da-ilha/pacote-agua`, branch `claude/project-thread-0ego41`.
