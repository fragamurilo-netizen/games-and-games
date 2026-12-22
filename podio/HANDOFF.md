# Pódio: passagem de trabalho

Atualizado em 22/12/2026. Branch: `claude/project-thread-u9rf15` (continua a `claude/project-thread-ddmyl1`).
Ainda **sem PR**. A prévia para Windows (0.2) é anterior a esta etapa.
Quem pegar daqui não precisa da conversa original: está tudo neste arquivo, no [AGENTS.md](AGENTS.md) e no código.

## O pedido do dono

1. Jogo de olimpíadas divertido, com animação realista, nomes realistas, gráfico estilizado mas com proporções reais e
   **todos os esportes atuais** com jogabilidade divertida e realista. Desenvolver até ficar pronto.
2. Gráficos bem melhores e torcida mais realista. Feito.
3. Suporte total a controles. Feito, testado só com controle simulado.
4. Roupas melhores, com física no tecido. Feito.
5. Usar no surfe e na natação a água do jogo de surfe (Swellborn). Natação, saltos, nado artístico e polo feitos.
   Surfe feito. Faltam águas abertas e triatlo.
6. Finalizar o resto dos esportes, opções de câmera, acessibilidade, movimentação melhor e mais realista, provas mais
   divertidas, gráficos melhores, física de bola e de rede, sombras e iluminação, animações, IA dos concorrentes,
   regulamento e formatos oficiais. Em andamento: ver "O que falta".
7. Conferir física, realismo e diversão em **todos** os esportes e melhorar os gráficos. Em andamento.
8. Roupas bem mais realistas, com base na vida real, e areia 3D nos esportes de praia. Feito.
9. Enviar o código e atualizar este arquivo a cada etapa.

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
| `scripts/sports/bat_game.gd` | Base dos esportes de taco: voo da bola, defesa que corre, pega, erra e arremessa |
| `scripts/core/mover.gd` | Jogador em campo: anda, encara, salta, faz gesto e clipe |
| `scripts/core/ctl.gd` | Entrada: teclado, controle, vibração, troca de botões e ícones |
| `scripts/core/game.gd`, `hud.gd`, `kits.gd`, `save.gd` | Menus e campanha, placar, uniformes, dados salvos |
| `scripts/athlete/` | Corpo, poses, clipes, roupas (`garment.gd`) e tecido na placa de vídeo (`cloth.gd`) |
| `scripts/venue/` | Estádios, ginásios, piscina, público, bolas e efeitos |
| `scripts/sports/` | Um arquivo por família de esporte |
| `agua/` | Água do Swellborn. Leia `agua/LEIA-ME.md` |

## Estado

<!-- estado -->
**104 provas no jogo.** Todas começam, jogam com o robô e terminam sozinhas (semente 1, sem tela, em 22/12/2026).
No mesmo dia, `flow_test --dias=2` passou com 19 provas e `pad_test` passou inteiro.

- Esportes de time (`team.gd`, `basket.gd`, `rugby.gd`): tempos oficiais encurtados (dicionário `REG`), prorrogação, gol de
  ouro e pênaltis conforme o esporte, marcação individual, colisão entre corpos, bola com arrasto e efeito, trave de verdade
  e rede de pano (`scripts/venue/net_cloth.gd`).
- Surfe (`surf.gd`): onda do Swellborn, tubo, batida, rasgada, cutback e aéreo. Somam as 2 melhores de 4 ondas.
- Skate e BMX freestyle (`skate.gd`), BMX corrida e mountain bike (`dirt.gd`): relevo de verdade em `scripts/venue/terrain.gd`.
- Escalada: velocidade (`climb_speed.gd`), guiada e boulder (`climb.gd`); parede em `climb_wall.gd` e corpo com molas em `climber.gd`.
- Vela (`sail.gd`): bote e windsurf, com vento, rajadas, cambada e barlavento. Mar em `scripts/venue/sea.gd`.
- Canoagem slalom e caiaque cross (`slalom.gd`): corredeira com remansos em `scripts/venue/rapids.gd`, portas que balançam.
- Beisebol e softbol (`baseball.gd`, sobre `bat_game.gd`): arremesso com quatro efeitos, rebatida por mira e tempo, corrida
  de bases, eliminação forçada, corrida anulada na terceira eliminação, erro, mergulho, home run e entrada extra com
  corredor em base. Encurtados: duas entradas e contagem que começa em 1 bola e 1 strike. Campo em `Venues.diamond`.
- Areia 3D (`scripts/venue/sand.gd`): pegadas, marcas da bola e do corpo e grãos no ar, no vôlei de praia e na caixa de salto.
- Uniformes com medidas reais por esporte em `kits.gd`: maiôs, collants com cristais, sungas de competição, leggings, shorts
  e camisas em tamanho real, telas de ventilação e cós de elástico. Coque e trança em `tools/content/gerar_penteados.py`.
- Árvores com folhas e montanhas com névoa em `Stage.trees` e `Stage.hills`.
- Câmera: quatro vistas (TV, próxima, alta, no atleta), na tecla V ou no clique do analógico direito.
- Acessibilidade: filtro para daltonismo, contraste, tamanho do texto, narração por voz, legenda de sons, ritmo do jogo,
  janela de tempo, alternar em vez de segurar, corrida automática, tremor de câmera.

Para criar outro esporte de time, estenda `TeamSport`: `_rules()` define números e formações, e dá para trocar `_venue`,
`_end_line` (o que acontece na linha de fundo), `_shoot`, `_quality` (quando a IA chuta) e `_cams`. Com `DBG=1` cada partida
imprime placar, chutes e posse; sem isso, nada aparece.

## O que falta, na ordem

<!-- falta -->
1. **Críquete T20** (masculino e feminino). Já existem: `bat_game.gd`, golpe `Strokes.CRICKET`, uniforme `cricket`,
   `Gear.bat("cricket")`, `Gear.mitt(a, s, "guarda")`, `Gear.leg_pads`, `Gear.wicket` e o capacete com grade. As três
   últimas peças e o taco de críquete nunca foram vistos em foto. Falta o script (estender `BatGame`: `_edge` para a corda,
   `_choose`, `_arrived`, `_picked`), o gesto do boleador com braço esticado, o campo oval e as provas. Plano: dois a três
   overs por lado, a segunda equipe persegue o alvo, corridas de 1 a 6, bowled, caught, run out e super over no empate.
2. **Hipismo** (saltos, adestramento e concurso completo). Precisa de um cavalo com corpo e andaduras.
3. **Pentatlo moderno** no formato de 2028: esgrima, natação, pista de obstáculos e corrida com tiro a laser.
4. Beisebol e softbol: rever o equilíbrio. Em 4 sementes por prova o robô ficou com 2 pratas e 2 quartos lugares em cada
   uma, sem ouro, e houve um jogo com 11 corridas numa entrada. Cada torneio leva de 7 a 9 minutos e meio. Todo rebatedor é
   destro. Alguns cabelos ainda atravessam o capacete.
5. Encurtar o tênis de mesa (`mesa_m`). Sugestão: ganhar em 7.
6. Água nova também em águas abertas e triatlo (`race_pace.gd` ainda usa `Stage.water`).
7. Raquetes: falta chamar `NetCloth.ball` para a rede reagir à bola (no vôlei já reage).
8. Passar por todos os esportes conferindo física, realismo e diversão. Já se sabe: o robô ganha quase sempre a escalada e
   algumas outras provas, e a grama do golfe está verde demais.
9. Luz, sombras, materiais, inércia da movimentação e IA dos concorrentes.
10. Texto de regulamento e formato oficial por prova, dizendo o que foi encurtado.
11. Rodar `flow_test` com a campanha inteira.
12. Workflow de verificação no GitHub, como `verificar-cidades-vivas.yml`.
13. Licenças e créditos num arquivo e na tela do jogo, e entrada do Pódio no `AGENTS.md` da raiz.
14. Versão final para Windows (`tools/exportar.sh`, precisa dos modelos de exportação do Godot 4.7.2), fotos, vídeo e PR
    para a `main`.

## Não verificado

- Beisebol e softbol jogados por uma pessoa: só o robô jogou, e as fotos cobrem rebatida, arremesso e defesa, não o home run
  nem a escorregada na base.
- Os cristais dos collants depois do último acerto de posição não foram fotografados de novo.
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
