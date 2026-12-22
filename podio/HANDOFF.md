# Pódio: passagem de trabalho

Atualizado em 22/12/2026. Branch: `claude/project-thread-u9rf15` (continua a `claude/project-thread-ddmyl1`). Ainda **sem PR**. Já existe uma prévia para Windows (0.2), gerada
por `bash tools/exportar.sh`.
Quem pegar daqui não precisa da conversa original: está tudo neste arquivo, no [AGENTS.md](AGENTS.md) e no código.

## O pedido do dono

1. Jogo de olimpíadas divertido, com animação realista, nomes realistas, gráfico estilizado mas com proporções reais e
   **todos os esportes atuais** com jogabilidade divertida e realista. Desenvolver até ficar pronto.
2. Gráficos bem melhores e torcida mais realista. Feito.
3. Suporte total a controles. Feito, testado só com controle simulado.
4. Roupas melhores, com física no tecido. Feito.
5. Usar no surfe e na natação a água do jogo de surfe (Swellborn). Natação, saltos, nado artístico e polo feitos.
   Surfe feito. Faltam águas abertas e triatlo.
6. Pedido novo: finalizar o resto dos esportes, opções de câmera, acessibilidade, movimentação melhor e mais realista,
   provas mais divertidas, gráficos melhores, física de bola e de rede, sombras e iluminação, animações, IA dos
   concorrentes, regulamento e formatos oficiais.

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

<!-- estado -->
**94 provas no jogo.** Todas começam, jogam com o robô e terminam sozinhas (conferido em 22/12/2026).

- Esportes de time (`team.gd`, `basket.gd`, `rugby.gd`): tempos oficiais encurtados (dicionário `REG`), prorrogação, gol de
  ouro e pênaltis conforme o esporte, marcação individual, colisão entre corpos, bola com arrasto e efeito, trave de verdade
  e rede de pano (`scripts/venue/net_cloth.gd`).
- Surfe (`surf.gd`): onda do Swellborn, tubo, batida, rasgada, cutback e aéreo. Somam as 2 melhores de 4 ondas.
- Skate e BMX freestyle (`skate.gd`), BMX corrida e mountain bike (`dirt.gd`): relevo de verdade em `scripts/venue/terrain.gd`.
- Escalada: velocidade (`climb_speed.gd`), guiada e boulder (`climb.gd`); parede em `climb_wall.gd` e corpo com molas em `climber.gd`.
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
1. Vela, canoagem slalom, hipismo (precisa de um cavalo), beisebol, softbol e críquete.
2. Pentatlo moderno no formato de 2028 (com pista de obstáculos no lugar do hipismo).
3. Encurtar o tênis de mesa (`mesa_m`). Sugestão: ganhar em 7.
4. Água nova também em águas abertas e triatlo (`race_pace.gd` ainda usa `Stage.water`).
5. Raquetes: falta chamar `NetCloth.ball` para a rede reagir à bola (no vôlei já reage).
6. Luz, sombras, inércia da movimentação e IA dos concorrentes; texto de regulamento oficial por prova.
7. Rodar `flow_test` com a campanha inteira e `pad_test`.
8. Workflow de verificação no GitHub, como `verificar-cidades-vivas.yml`.
9. Licenças e créditos num arquivo e na tela do jogo, e entrada do Pódio no `AGENTS.md` da raiz.
10. Versão final para Windows, fotos, vídeo e PR para a `main`.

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
