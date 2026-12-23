# Pódio: passagem de trabalho

Atualizado em 23/12/2026. Branch: `claude/podio-revamp-0.5` (saiu de `claude/project-thread-v75wob`, da 0.3.0). Versão **0.5.0**:
revamp de atletas, roupas, animação, câmeras e equipamentos, cerimônia do pódio e as provas que faltavam (hipismo e
pentatlo moderno). A profundidade de jogo de cada esporte, a IA e os cenários seguem em outra frente ("Aprofundar todos os
esportes do Pódio"), que parte deste branch. Ver "O que falta".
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
bash tools/run.sh --foto gear_shot --peca=cricket --kit=cricket   # capacete ou chapéu de perto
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
**111 provas de 49 esportes.** Todas começam, jogam com o robô e terminam sozinhas (sementes 1, 2 e 3, sem tela, em
23/12/2026). `tools/ci.sh` roda isso e é o que o GitHub executa em `.github/workflows/verificar-podio.yml`.
No mesmo dia, `flow_test --dias=12` passou com a campanha inteira (113 provas, do título à cerimônia final) e `pad_test`
passou inteiro.

### O que entrou na 0.5

- **Atletas:** rosto com 24 traços, altura e corpo variados, pele com poros, sardas, pintas, barba por fazer e zonas de
  cor; olhos com íris, veias e brilho (`eye.gdshader`); tatuagens, mangas, munhequeiras, fitas, óculos e viseiras por
  pessoa (`scripts/core/extras.gd`). Ficha de cada atleta na apresentação da prova.
- **Cabelo e barba:** barba e cabelo raspado em camadas (`pelo.gdshader`): o corte de cada fio é um risco no sentido do
  crescimento, com brilho por fio e borda que some aos poucos. Cabelo em cartões (`hair.gdshader`): os fios vêm da pintura
  de cada penteado, medidos contra a vizinhança; `proc` diz quanto o shader desenha (medido em `AthleteBody._hair_proc`,
  com exceções por penteado em `_hair_mat`).
- **Roupas:** corte novo dos 33 uniformes, trama e dobras foscas, escudo e estampa tom sobre tom (`sub`, `crest` em
  `athlete_kit.gdshader`), calças compridas que acompanham a perna (`garment.gd`).
- **Movimento:** parado com o peso numa perna e braços soltos ao lado do corpo (`Athlete._stand`), 15 reações antes e depois
  das provas (`fidget`, `celebrate`), respiração e expressão do rosto.
- **Câmeras de transmissão** (`scripts/core/tv_cam.gd`): lente longa, fundo desfocado, cortes e chegada de frente.
- **Equipamentos** (`scripts/venue/gear.gd` e scripts das provas): bolas, armas, tacos, raquetes, luvas, capacetes, remo de
  caiaque, tacos de hóquei e lacrosse.
- **Hipismo** (`sports/equestrian.gd`): saltos (13 obstáculos, varas que caem, refugo, tempo concedido), adestramento (onze
  movimentos no ritmo, nota em porcentagem) e cross-country do concurso completo. Só o conjunto do jogador aparece; os
  rivais são simulados.
- **Pentatlo moderno** (`sports/pentathlon.gd`): junta esgrima, natação de 200 m, pista de obstáculos (`obstacle.gd`) e
  corrida com tiro a laser (`laser_run.gd`). Os pontos viram vantagem na largada da corrida. `ETAPA=n` começa na etapa n.
- **Cerimônia do pódio** (`scripts/venue/podium.gd`, `Game._ceremony` e `_pod_cam`): palco, três degraus, painel, mastros,
  flores, voluntários, medalhas com fita e cinco planos de câmera.
- **Menus:** na lista de provas, `{y}` mostra a regra oficial e o que o jogo encurta (`data/regras.json`); Opções > Créditos.
  Licenças em `CREDITOS.md`.
- **Skate:** a queda em velocidade rola com o embalo, o atleta se recompõe e o skate segue sozinho. `QUEDA=3` força uma
  queda aos 3 segundos, para foto.
- **Caiaque cross:** o jogo fechava quando o jogador chegava à final, porque a reação ao resultado chamava atletas que já
  tinham saído da cena com o barco. `Sport.finish` agora confere se o atleta existe; use `index_of(p)`, não `people.find(p)`.
- **Flag football:** no desempate cada posse começa na linha de 10 jardas (antes uma partida empatada podia não acabar).
- **Ferramentas novas:** `tools/ci.sh`, `tools/medidas.gd`, `play_test --perto=3.0`, `body_shot --extras --tat --foco=x,y,dist
  --giro=`, `menu_shot --telas=resultado,cerimonia:SEGUNDOS,regras,creditos`, `face_shot` com `--cabelos` e `--barbas`.

### O que já existia

- Críquete T20 masculino e feminino (`cricket.gd`, sobre `bat_game.gd`): rápidos e efeito com quatro bolas cada, rebatida por
  direção e tempo (rasteira, alta e defesa), bowled, LBW, pegada, run out, wide, no-ball com free hit e super over.
  Encurtado para 1, 2 ou 3 overs por lado, conforme a opção de duração. Em 12 torneios do robô: 5 ouros, 3 pratas, 1 bronze
  e 3 quartos lugares, com 12 a 13 corridas por entrada e 3,5 a 7 minutos por torneio.
- **`core/mover.gd` (compartilhado):** opções novas, desligadas por padrão: `inert` (aceleração, frenagem e limite de
  curva), inclinação do corpo, passo lateral sem escorregar, `grip_v`, `pace`, `slide`.
- **`sports/team.gd`** (futebol, handebol, hóquei, polo, lacrosse; base de basquete, rúgbi e flag): corrida com peso
  (menos no polo), bola tocada à frente e quicada com a mão, faltas, barreira, pênaltis, amarelo e vermelho com
  expulsão, lateral com as mãos, escanteio com área cheia, tabelas.
- **`sports/basket.gd`** (5x5 e 3x3): aro e tabela com colisão real, tempo do arremesso decide curto ou longo, rebote
  com salto, bloqueio de rebote, corta-luz, falta no arremesso e lance livre.
- **`sports/volley.gd`** (quadra e praia): rodízio, saque com efeito ou flutuante, ataque do fundo, cobertura de
  bloqueio, bola de graça, bola que quica depois do ponto.
- **`sports/skate.gd`** (rua, park, BMX): tipo de grind pela direção, barra de equilíbrio, manual ligando combos,
  bônus de switch, truque repetido vale menos, pés presos ao shape.
- **Ferramentas:** `tools/medias.sh "provas" "sementes"` (médias por partida; `DIF=0|2`, `PULA=1` pula o chk) e
  `tools/aro_test.gd`.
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
A frente "Aprofundar todos os esportes do Pódio" cuida dos itens 1 a 4 (regras, controles, modos, IA, equilíbrio e cenários).

1. **Revisão geral** de física, diversão, luz e IA dos rivais, esporte por esporte. Já se sabe:
   - Flag: o robô termina quase sempre em 4º. Futebol: rivais fracos contra o robô, poucos escanteios e laterais.
   - Rúgbi masculino fácil. Hóquei e polo com poucos chutes. Basquete: rivais quase não acertam de três.
   - Skate: notas ajustadas só contra o robô, que raramente cai. BMX sem equilíbrio nem manual.
   - Beisebol e softbol: o robô não ganha ouro, e houve um jogo com 11 corridas numa entrada. Todo rebatedor é destro.
   - O robô ganha quase sempre a escalada, o pentatlo e o hipismo; a grama do golfe está verde demais.
2. Encurtar o tênis de mesa (`mesa_m`). Sugestão: ganhar em 7.
3. Cenários: geometria e textura de arenas, torcida, cestas, grama e mobília.
4. Hipismo e pentatlo: os rivais são simulados em números (não aparecem na pista, a não ser um na pista de obstáculos e
   todos na corrida com tiro a laser); som de cascos; saltos do concurso completo no estádio.
5. Rosto de muito perto, mãos e barra das roupas (sem espessura) ainda são o ponto mais fraco dos atletas.
6. Vídeo do jogo e teste num PC com Windows, placa de vídeo e controle de verdade.
7. O exe sai com `bash tools/exportar.sh` e não vai para o git. Precisa de `version.txt` e `windows_release_x86_64.exe`, do
   `Godot_v4.7.2-stable_export_templates.tpz` (GitHub do Godot), em `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Não verificado

- Da 0.5: tudo foi visto só em foto, com vídeo por software. A queda nova do skate foi vista numa sequência forçada;
  a cerimônia, em cinco instantes; hipismo e pentatlo, em tiras de fotos e com o robô. Ninguém jogou essas provas à mão.
- Pessoa jogando, controle de verdade, desempenho em placa de vídeo real (até aqui só por software).
- Visual depois das mudanças: futebol, handebol, críquete, rúgbi, flag, vôlei de praia, park e BMX foram vistos só em uma foto
  cada, sem erro aparente. Hóquei, polo, lacrosse e 3x3 não foram vistos. Barreira, cartões, escanteio, lateral, enterrada e
  rebote também não.
- Nenhuma partida foi conferida especificamente com expulsão.
- Críquete jogado por uma pessoa: só o robô jogou.
- Beisebol e softbol jogados por uma pessoa: só o robô jogou, e as fotos cobrem rebatida, arremesso e defesa, não o home run
  nem a escorregada na base.
- Os cristais dos collants depois do último acerto de posição não foram fotografados de novo.
- O `.exe` no Windows. O pacote 0.3 exportado para Linux, com o mesmo conteúdo, passou em 11 provas e desenhou os menus; o Wine daqui não abre nem o
  executável oficial do Godot, então o do Windows só pode ser testado num PC.

## Origem dos materiais

- Movimentos: CMU Motion Capture Database (uso livre) e Universal Animation Library do Quaternius (CC0).
  Ver `tools/content/gerar_clipes.py`.
- Corpos, cabelos e roupas de base: MakeHuman (CC0). Ver `assets/humanos/makehuman/LEIAME.md`.
- Bandeiras: flag-icons (MIT). Fonte: Barlow (OFL). Sons, texturas e placas: gerados em `tools/content/`.
- Água: copiada de `mare-da-ilha/pacote-agua`, branch `claude/project-thread-0ego41`.
