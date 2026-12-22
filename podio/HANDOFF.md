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
5. Usar no surfe e na natação a água do jogo de surfe (Swellborn). Natação, saltos, nado artístico e polo feitos.
   **Falta o surfe.**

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

**58 provas prontas**, 57 aprovadas na última rodada do robô (a do tênis de mesa ficou de fora, ver abaixo): atletismo (100 m,
110 m com barreiras, 4x100, 800 m, maratona, saltos, vara, arremesso e lançamentos), natação (5), águas abertas, remo,
canoagem, ciclismo de estrada, keirin, triatlo, tiro com arco, tiro (3), golfe, levantamento de peso (2), saltos
ornamentais (3), trampolim, ginástica, rítmica, nado artístico, boxe (2), taekwondo, esgrima, judô (2), luta, tênis (2),
tênis de mesa, badminton, squash, vôlei (2) e vôlei de praia (2).

**10 provas de time prontas** (`scripts/sports/team.gd`): futebol, handebol, hóquei, polo aquático e lacrosse, masculino e
feminino. Os cinco esportes passaram pelo robô em 3 sementes, com placares equilibrados. Falta conferir de perto, em foto, o
gesto do chute e o mergulho do goleiro.

**4 provas em andamento** (`scripts/sports/basket.gd`, subclasse de `team.gd`): basquete 5x5 e 3x3, masculino e feminino.
Rodam do começo ao fim em 2 sementes, com arremesso no tempo, bandeja, enterrada, toco, relógio de posse e a regra de sair do
arco no 3x3. Falta conferir em foto e calibrar o aproveitamento, que está baixo (0 a 15 pontos por time).

Para criar outro esporte de time, estenda `TeamSport`: `_rules()` define números e formações, e dá para trocar `_venue`,
`_end_line` (o que acontece na linha de fundo), `_shoot`, `_quality` (quando a IA chuta) e `_cams`. Com `DBG=1` cada partida
imprime placar, chutes e posse; sem isso, nada aparece.

## O que falta, na ordem

1. Terminar o basquete e o 3x3.
2. Rugby 7 (`scripts/sports/rugby.gd`): já joga do começo ao fim em 3 sementes, mas o time do jogador ganha quase sempre;
   equilibrar e conferir em foto. Depois flag, também como subclasse de `team.gd`.
3. Surfe com `AguaSurf`: `AguaSurf.novo(self, "teahupoo", {"sol": sol, "altura": 2.4})`, `avancar(dt)`, `seguir(pos)`,
   `proxima()`, `x_da_quebra(o)`, `lugar(o, x, coluna)`.
4. Vela, skate street e park, escalada, hipismo (precisa de um cavalo), beisebol, softbol e críquete.
5. BMX corrida e freestyle, mountain bike, canoagem slalom e pentatlo moderno.
6. Encurtar o tênis de mesa (`mesa_m`): a partida é longa e já passou do limite de tempo do teste em algumas sementes.
   Sugestão: ganhar em 7.
7. Água nova também em águas abertas e triatlo (`race_pace.gd` ainda usa `Stage.water`).
8. Rodar `flow_test` com a campanha inteira. Com 2 dias jogados (15 provas) passou sem falhas.
9. Workflow de verificação no GitHub, como `verificar-cidades-vivas.yml`.
10. Licenças e créditos num arquivo e na tela do jogo, e entrada do Pódio no `AGENTS.md` da raiz.
11. Versão final para Windows, fotos, vídeo e PR para a `main`.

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
