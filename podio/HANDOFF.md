# Pódio: passagem de trabalho

Atualizado em 22/12/2026. Branch: `claude/project-thread-ddmyl1`. Ainda **sem PR** e sem versão `.exe`.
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

**10 provas em andamento** (`scripts/sports/team.gd`): futebol, handebol, hóquei, polo aquático e lacrosse, masculino e
feminino. Uma prova de cada esporte já roda do começo ao fim em 3 sementes, com goleiro, passe, chute, desarme, IA,
laterais, escanteios e gol de ouro. Falta nelas:

- Futebol com `hora: "tarde"` fica escuro; trocar para `dia` em `data/esportes.json`.
- As laterais dos campos abertos mostram uma parede escura no lugar das placas. Suspeita: elas estão de costas; inverter
  os dois pontos em `_venue()`.
- O hóquei se arrastou na prorrogação em uma semente (placar parado até 197 s, limite normal 120 s). Causa não achada.
- O adversário finaliza menos que o robô do jogador. Calibrar `_quality`, `_ai_owner` e o campo `roubo` de `CFG`.
- Conferir em foto o lacrosse, o gesto de chute, o mergulho do goleiro, os tacos e a comemoração.
- As linhas com `DBG` em `team.gd` são diagnóstico; podem sair quando estiver calibrado.

## O que falta, na ordem

1. Terminar os cinco esportes acima.
2. Basquete 5x5 e 3x3, rugby 7 e flag, como subclasses de `team.gd`. Uniformes de basquete e rugby já existem.
3. Surfe com `AguaSurf`: `AguaSurf.novo(self, "teahupoo", {"sol": sol, "altura": 2.4})`, `avancar(dt)`, `seguir(pos)`,
   `proxima()`, `x_da_quebra(o)`, `lugar(o, x, coluna)`.
4. Vela, skate street e park, escalada, hipismo (precisa de um cavalo), beisebol, softbol e críquete.
5. BMX corrida e freestyle, mountain bike, canoagem slalom e pentatlo moderno.
6. Encurtar o tênis de mesa (`mesa_m`): a partida é longa e já passou do limite de tempo do teste em algumas sementes.
   Sugestão: ganhar em 7.
7. Água nova também em águas abertas e triatlo (`race_pace.gd` ainda usa `Stage.water`).
8. Testar menu, prova, resultado, cerimônia e campanha em sequência. Isso ainda não foi testado de ponta a ponta.
9. Workflow de verificação no GitHub, como `verificar-cidades-vivas.yml`.
10. Licenças e créditos num arquivo e na tela do jogo, e entrada do Pódio no `AGENTS.md` da raiz.
11. Exportar para Windows. O filtro de exportação precisa incluir `agua/dados/*.bin, agua/picos/*.json` e os arquivos
    `.bin` e `.json` de `assets/` e `data/`. Depois, fotos, vídeo e PR para a `main`.

## Não verificado

- Desempenho em placa de vídeo real. Até aqui só houve renderização por software.
- Controle físico e vibração de verdade.
- O jogo exportado.

## Origem dos materiais

- Movimentos: CMU Motion Capture Database (uso livre) e Universal Animation Library do Quaternius (CC0).
  Ver `tools/content/gerar_clipes.py`.
- Corpos, cabelos e roupas de base: MakeHuman (CC0). Ver `assets/humanos/makehuman/LEIAME.md`.
- Bandeiras: flag-icons (MIT). Fonte: Barlow (OFL). Sons, texturas e placas: gerados em `tools/content/`.
- Água: copiada de `mare-da-ilha/pacote-agua`, branch `claude/project-thread-0ego41`.
