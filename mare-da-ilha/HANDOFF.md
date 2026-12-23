# Swellborn: passagem de trabalho

Simulador de surf para PC em **Godot 4.7.2 (Forward+)**, em português do Brasil. É a refatoração do
antigo "Maré da Ilha", por isso a pasta ainda se chama `mare-da-ilha/`.

- **Parta daqui:** branch `claude/project-thread-0ego41` (0.12.0), com PR para `main`. Se o PR já entrou, parta da
  `main`. Ela junta as duas linhas que andaram em paralelo: a `0ego41` (0.9.2) e a `hrkxy0`/`eibqyr` (0.11.1, PRs
  286 e 287). Não continue das antigas.
- **Surfistas (corpo, rosto, cabelo, Tripo):** leia também [HANDOFF-SURFISTAS.md](HANDOFF-SURFISTAS.md).
- **Abrir:** `mare-da-ilha/project.godot` no Godot 4.7.2. Na primeira vez o editor importa tudo (os
  `.import` não vão para o git).
- **Atualizado em:** 23/12/2026, versão 0.12.0 (junção da 0.9.2 com a 0.11.1).

## O que o dono pediu

Um simulador de surf hiper-realista, focado em **competição e free surf**, com jeito de mundo aberto na
ilha (andar, loja de pranchas, quiosque). Água, onda, areia e gráfico num "novo patamar". Só está pronto
quando estiver **superior a Virtual Surfing e Barton Lynch Pro Surfing**. Pedidos já feitos por ele:

| Pedido | Estado |
|---|---|
| Lugares reais em escala 1:1 | feito: 14 picos com relevo real (`data/picos/`, `tools/relevo/gera.py`) |
| Ondas de tipos e tamanhos diferentes, com física | feito |
| Surfistas reais com aparência e estilo | feito: 28 atletas (14 homens, 14 mulheres); modelos novos integrados; pendências em `HANDOFF-SURFISTAS.md` |
| Criar surfista e customizar prancha | feito |
| Tubarão, dano, ragdoll ao cair | feito |
| Câmeras 1ª e 3ª pessoa, câmera lenta, melhores momentos, controle, comemoração, pular na água | feito |
| **Mergulhar na água** | feito e fotografado: larga a prancha, nada livre, recife, cardumes, tartaruga, raia, conchas, caderno do mar |
| **Facilitar muito os controles e a diversão** | feito: controle fácil é o padrão (ver abaixo), aula na água, combo, volta rápida ao pico |
| **Física da água na areia e areia 3D** | feito e fotografado (ver abaixo); falta medir numa placa de verdade |
| **Melhorar imensamente as animações** | feito no código: base do surfe, bomba, subida, espera, corrida, mergulho e golfinho. Falta fotografar aéreo, tubo, joelhinho, nado e boia |
| **Pessoas da praia realistas, que andam e fazem coisas** | feito e fotografado (ver abaixo) |
| **Árvores e montes mais bem trabalhados** | primeira versão feita e fotografada; dá para melhorar o chão e as pedras dos morros |
| **Grama 3D** | feito e fotografado: lâminas de verdade, com vento, que amassam sob pé e pneu |
| **Casas mais bem trabalhadas** | feito e fotografado em Noronha e Nazaré: três modelos, loja, quiosque e torre novos |
| **Jipe** | feito e fotografado: o jogador dirige um, outro roda sozinho na estrada (ver abaixo) |
| Chuva realista, dia e noite, céu | feito |
| Personagem se molha e sua | feito |
| Músicas boas de surf e som forte | feito: 6 músicas originais, geradas de novo com a equalização nova (medida, ninguém ouviu ainda) |
| Interface profissional, nome comercial, logo e menu com cenas do jogo | feito |
| **Aulas** | feito: a primeira aula do controle fácil (`aula.gd`) aparece no free surf e na estreia; a **Escola** (`escola.gd`, no menu) ensina o controle completo em oito lições |
| **Vento no cabelo e no calção** | feito e fotografado: calmo, forte, molhado e debaixo d'água |

Preferências dele: respostas curtas em português, ver fotos e vídeos do resultado, nada "fraquinho".

## Regras que não podem quebrar

- O repositório é **público**: sem logo de patrocinador, sem foto de atleta, sem chave, senha ou APK, sem
  dado pessoal.
- Não mexer nos outros jogos do repositório (`noite-de-luta/`, `cidades-vivas/`, `podio/`, `work-day/`).
- Só material livre (CC0, MIT, OFL) ou gerado aqui. O corpo humano é MakeHuman (CC0).
- Commits e textos em português.

## Rodar e testar

`godot` abaixo é o executável 4.7.2. Num Linux sem placa: `xvfb` + lavapipe funcionam, só que devagar.

```bash
cd mare-da-ilha
godot --path .                                                  # jogar
godot --headless --import --path .                              # importar e ver erro de script
godot --headless --fixed-fps 20 --path . -- --tool=teste_fluxo --parte=PARTE
#   PARTE: telas, controle, escola, ilha, jipe, tubarao, livre, facil, mergulho, bateria, circuito (cerca de meio minuto cada)
godot --headless --path . -- --tool=teste_facil --pico=noronha --jeito=novato --seg=300   # robô no controle fácil
#   jeito: novato, parado, aereo, errado
godot --path . --resolution 1600x900 -- --tool=foto_praia --pico=noronha --t=12.3 --gente=1 --cam=anda,lado --out=/tmp
godot --path . --resolution 960x540 -- --tool=video_jogo --cena=onda --seg=13 --fps=20 --out=/tmp/v   # quadros para vídeo
godot --headless --path . -- --tool=teste_surf --pico=pipeline --seg=120   # a IA surfa e mostra as notas
godot --path . --resolution 900x900 -- --tool=foto_elenco --ids=medina,moore --modo=rosto --ang=0 --out=/tmp/e
godot --path . --resolution 1600x900 -- --tool=foto_mar --pico=pipeline --cam=cartaz --out=/tmp/c
bash tools/exportar.sh /tmp/saida windows                       # ou linux; precisa dos modelos 4.7.2
```

`--tool=NOME` roda `testes/NOME.gd`; o cabeçalho de cada arquivo lista as opções. Os testes sem tela
não passam pelo vento nem pela água da placa de vídeo, então mudança visual precisa de foto.

Última rodada (23/12/2026, 0.12.0): as onze partes passaram; `facil` passou em oito picos.

Para olhar qualquer ponto da praia, `foto_praia` tem três câmeras novas:

```bash
#   x = metros ao longo da praia, r = metros da linha d'água para dentro, h = altura do chão
godot --path . --resolution 960x540 -- --tool=foto_praia --pico=noronha --t=1 --cam=olha --de=0,64,1.7 --para=-120,64,1 --out=/tmp
godot --path . --resolution 960x540 -- --tool=foto_praia --t=6 --cam=quem --quem=frescobol   # segue uma pessoa
godot --path . --resolution 960x540 -- --tool=foto_praia --t=6 --cam=povo --px=-10          # a praia com gente
godot --path . --resolution 900x500 -- --tool=tira_anim --estado=surf --cam=perfil          # tira de animação
```

Várias fotos numa abertura só (cada abertura custa perto de um minuto sem placa), e o jipe:

```bash
godot --path . --resolution 960x540 -- --tool=foto_praia --t=1 --sem_gente=1 --qualidade=2 "--vistas=casa0,2,1.7,8;-20,20,3>-40,60,1"
#   casaN,lado,altura,distância  ou  x,r,h>x,r,h
godot --path . --fixed-fps 25 --resolution 960x540 -- --tool=foto_jipe --cena=areia,agua,estrada,vaga --hora=18.6 --out=/tmp
godot --path . --fixed-fps 25 --resolution 960x540 -- --tool=foto_jipe --cena=jogo --out=/tmp   # pela sessão de verdade
```

Sem placa, abra no máximo duas janelas do jogo de uma vez: quatro já estouraram a memória.

## Onde está cada coisa

| Pasta | O que tem |
|---|---|
| `scripts/mar/` | `mar.gd` é o mar inteiro: séries, onde quebra, altura em qualquer ponto. `perfis.gd` lê a tabela de ondas |
| `scripts/surf/` | `surfista.gd` física da prancha e estados; `piloto.gd` IA; `juiz.gd` nota; `dano.gd`; `comando.gd` entrada comum a jogador e IA |
| `scripts/gente/` | `corpo.gd` esqueleto por cinemática e ragdoll; `anima.gd` estado físico vira pose; `atleta.gd` junta corpo, prancha, cordinha e pele molhada; `vento.gd` cabelo e calção |
| `scripts/actors/body/mh_body.gd` | monta o corpo MakeHuman: pele, cabelo, roupa, calção |
| `scripts/mundo/` | céu, relevo, flora, cenário, areia, chuva, barco, tubarão |
| `scripts/jogo/` | `jogo.gd` amarra tudo; `sessao.gd` uma sessão no pico; `cinegrafista.gd` câmeras; `gravador.gd` replay; `circuito.gd`, `bateria.gd`, `perfil.gd` (save em `user://swellborn.json`), `som.gd` |
| `scripts/ui/` | `menu.gd` navegação, `telas.gd` conteúdo de cada tela, `hud.gd`, `tema.gd` |
| `data/` | `surfistas.json` (atletas), `picos/*.json` (picos), `clothes.json` (roupas) |
| `assets/telas/` | `pico_<id>.jpg` e `rosto_<id>.jpg` (retratos dos 28 atletas; gere de novo se mudar rosto ou cabelo) |
| `tools/` | geradores: `ondas/` (simulação da onda), `relevo/`, `som/`, `flora/`, `marca/`, `humanos/` |
| `pacote-agua/` | cópia da água para outros projetos (o Pódio usa), parada na 0.9.2. **Não rode `tools/empacota_agua.py` como está:** a água nova depende de `praia.gdshaderinc` e da classe `Varrido`, que o pacote ainda não leva |

Eixos: X ao longo da praia, **+Z para a areia**, Y para cima. `lado` +1 é esquerda, −1 é direita. Fase da
onda: −1 a 0 armando, 0 a 1 lábio caindo, 1 a 2 tubo, 2 a 3 espumeiro. `mar.vento` positivo é terral.

## Controle fácil, aula e mergulho

- `scripts/surf/facil.gd` (classe `Facil`) decide pelo jogador: cima e baixo sobem e descem a parede,
  Espaço pega a onda, fica em pé e faz a manobra que cabe ali (segurar = aéreo), Shift é o tubo. O tempo
  certo vira `s.merito`, que pesa na nota. Fácil, normal e simulação trocam em Ajustes, `Controle`.
- `scripts/jogo/aula.gd` (classe `Aula`) é a primeira aula, em 7 passos; `escola.gd` (classe `Escola`) é a sessão de
  oito lições do controle completo, aberta por `jogo.escola()`: nela o controle é sempre o normal. Não confunda as duas.
- `sessao.gd` `_calmaria()` e `_fora_da_quebra()`: o jogador nunca começa nem volta ao pico com
  onda quebrando ali. `sessao.gd` cuida também de combo e dicas.
- `scripts/mundo/vida.gd` é a vida marinha e as conchas. `surfista.gd` `_nadar()` nada para onde a câmera
  olha, com fôlego; `largar()` e `montar_de_novo()` soltam e pegam a prancha.

## Controle nos menus

- `menu.gd` junta analógico, direcional e teclado em `_rumo()`: uma direção por vez, com folga entre ligar e soltar
  o analógico. Os tempos de repetição são as constantes `ESPERA` e `PASSO_*`.
- **Não use `e.is_action_pressed()` para gatilho ou analógico:** ele responde sim a cada tremor. Use
  `Controle.apertou(e, acao)`.
- O direcional navega nos menus, então `festa` e `replay` não servem de atalho de tela.

## Água na areia e areia 3D

- `assets/shaders/varrido.glsl` com `scripts/mar/varrido.gd`: água rasa em volumes finitos numa faixa de
  256 x 40 m, célula de 25 cm, 100 passos por segundo. A onda entra como um rolo pela borda de fora (`borda()`)
  e a força dele é o `0.34 * H`. Sai um mapa de fundura, nível e velocidade e outro de espuma, umidade,
  lâmina e risco. O jogo lê um resumo por metro com `mar.varrido.em(x, s)`.
- `agua.gdshader` troca a superfície pela simulada a partir de 10 m antes da linha d'água (`v_zona`).
- `assets/shaders/areia.glsl` com `scripts/mundo/areia.gd`: relevo que se repete a cada 25,6 m e mapa de
  pegadas de 20 m com 2 cm por célula. `pisar()` carimba; a areia escorrega e a água apaga.
- `mundo.gd` `_malha_fina()`: malha de 5 cm em volta da câmera. A malha antiga some onde a fina aparece.
- A forma da praia está em **três lugares iguais**: `mar.gd` `_areia()`, `praia.gdshaderinc` e `varrido.glsl`.
- `scripts/gente/pes.gd` prende no lugar o pé que pisou, acompanha o relevo, deixa a pegada e empurra a água.
- Sem placa de vídeo (testes sem tela) tudo isso se desliga e o mar usa a conta antiga (`frente_varrido`).
- `pow(x, 2.0)` com x negativo dá buraco na malha: use `qd(x)`.

## Pessoas da praia

- `scripts/mundo/gente_praia.gd` (classe `GentePraia`). Cada `Pessoa` tem um `roteiro`: lista de passos
  `{ir, vel}`, `{entra}` (vai para a água) ou `{pose, dura, rumo, mao}`, repetida sem fim. As poses são as do
  `HumanAnimator`. Para criar um papel novo, acrescente um caso no `match` de `montar()` e o nome na `lista`.
- Papéis: vigia, casal, corre, frescobol, roda, sol, banho, crianca, quiosque, vende, foto, surfista, torce.
- São de 10 a 26 pessoas, conforme a qualidade. Longe ou fora da tela elas animam menos (`lod`). Todas saem
  de 10 corpos prontos, `Cenario.moldes()`. No campeonato, o fundo da torcida ainda é parado.
- `GentePraia.reagir(forca)` faz quem está à toa virar e aplaudir, mas **ninguém chama ainda**: ligue na nota
  da onda, em `sessao.gd`.

## Câmeras

`scripts/jogo/cinegrafista.gd`. Cada modo tem uma lista de lugares em ordem de preferência; `_escolhe` usa o
primeiro de onde se vê o surfista sem água no meio (`Mar.livre_entre`), então no tubo a câmera entra ou vai
para a frente da boca. `Mar.vao` diz a água de baixo e o lábio de cima num ponto; `altura_em` só enxerga o
alto do lábio e não serve dentro do tubo. Para medir quantos quadros cada câmera perde numa onda:

```bash
godot --headless --fixed-fps 20 --path . -- --tool=video_surf --so_mede=1 --eu=simmers --pico=teahupoo --semente=9
```

## Física do lábio e IA

- **Teto** (`Surfista.teto`): só empurra a prancha para baixo quando a parede passou da vertical **e** o lábio já
  virou (`fase` acima de 0,4). Sem a segunda condição os aéreos somem, e foi o que aconteceu na 0.9.1.
- **Salto no lábio** (`_transicoes`): espaço com velocidade, no alto da parede e antes de o lábio cair. O pouso
  (`_pousar`) mede o tranco contra a parede que anda; de rabeta, a prancha termina o giro na água (`_revira`).
- **IA** (`piloto.gd`): prevê a fase da onda no fim da manobra (`depois`) e se o lábio está ganhando dele
  (`corrida`). Com folga sobe e manobra; sem folga corre na linha; sem saída, vira de bico para a praia.
- Depois de mexer nisso, rode alguns picos e olhe quedas por `labio`, `decola` e `teto` (perto de zero):

```bash
godot --headless --path . -- --tool=teste_surf --pico=trestles --seg=400 --sem=1 --detalhe=1
```

Fotos de um momento da onda: `--tool=foto_jogo --quando=voando|caindo|tubo --seg=0.1,0.4`. A partir do momento
procurado ele desenha todos os quadros, senão a espuma sai sem respingos e parece gelo.

## Árvores, montes e estrada

- `testes/assa_folhas.gd` modela os ramos em 3D e fotografa; `python3 tools/flora/sangra.py assets/flora`
  grava `folhas.png`, `palma.png` e as normais. `tools/flora/folhas.py` é o antigo e só vale para `capim.png`;
  se rodar, ele sobrescreve a `palma.png` nova.
- `scripts/mundo/flora.gd`: `arvore()` liga cada ponta da copa a um galho; `coqueiro()`, `bananeira()`,
  `arbusto()` e `copa_longe()`. Árvore e arbusto têm malha de perto e de longe.
- `scripts/mundo/relevo.gd`: `altura()` ganhou grotas nos morros (`_sulco`); `estrada_r` é a distância da
  estrada até a linha da praia. A altura da malha que se vê, já com o corte da estrada, é `pisa(x, z)`: `solo(x, z)`
  junta essa malha com a da praia. Para pisar em qualquer lugar use `mar.chao(x, z)`, que já escolhe.

## Grama 3D

- `scripts/mundo/grama.gd` (classe `Grama`): três camadas de ladrilhos que andam com a câmera (até 17, 46 e
  108 m), com `fartura` por qualidade. `assets/shaders/grama.gdshader` faz lâmina, vento e o amassado.
- `assets/shaders/gramado.gdshaderinc` decide onde há grama, terra e estrada. A grama, o chão perto
  (`terra.gdshader`) e o chão longe (`fundo.gdshader`) usam a mesma conta.
- Quem amassa a grama entra em `mundo.pisam` a cada quadro (x, z, raio, força), até seis por vez.
- `assets/flora/capim.png` e `tools/flora/folhas.py` não servem mais para nada: podem sair.

## Casas

- `scripts/mundo/obra.gd` (classe `Obra`) é a caixa de ferramentas: parede com vão de verdade, janela, porta,
  telhado, guarda-corpo, escada. `scripts/mundo/casas.gd` (classe `Casas`) tem os modelos (0 térrea, 1 sobrado,
  2 chalé), a loja, o quiosque e a torre. Tudo é gerado; não há arquivo de modelo.
- `assets/shaders/obra.gdshader` é o material (reboco, madeira, telha, pedra, palha) e `vidraca.gdshader` o vidro.
- `cenario.anoitecer(q)` acende janela e varanda. `cenario.solidos` guarda as caixas em que se bate, e
  `cenario.fora(p, r)` tira de dentro delas quem anda a pé.

## Jipe

- `scripts/mundo/jipe.gd` (classe `Jipe`): mola e amortecedor por roda, aderência por tipo de chão (`_piso()`),
  batida, marca de pneu (`areia.rodar()`), poeira, respingo, farol e motor. Modos `PARADO`, `ESTRADA` e `JOGADOR`.
- `cenario.frota()` cria os dois: um ao lado da loja (`vaga`) e outro na estrada, com motorista.
- `sessao.gd`: `entrar_no_jipe()`, `sair_do_jipe()` e `_dirige()`. A câmera é `_no_volante()` em
  `cinegrafista.gd` e o corpo no banco está em `atleta.gd` `_terra()`. O jipe não está em `cenario.lugares`.
- A malha veio de `cidades-vivas` por `GODOT=... bash tools/veiculos/exporta.sh`, que trabalha numa cópia e não
  altera aquele jogo. O som é `python3 tools/som/efeitos.py assets/som motor`.
- Medido no teste: 28 m em 5 s de areia fofa, 10,6 m/s no fim.

## Vento no cabelo e no calção

Partículas na placa de vídeo, a partir do tecido do Pódio.

1. `tools/humanos/fisica_cabelo.py` gera `assets/humanos/makehuman/cabelo_fisica.{json,bin}`: de onde
   cada ponto do cabelo pende e quais mechas se tocam.
2. `mh_body.gd`: `_sim_cabelo()` e `_calcao()` montam os dados. A constante `FIOS` diz quanto cada
   penteado se segura. Roupa com `"solto": true` em `clothes.json` usa a malha nova.
3. `assets/shaders/vento.glsl` faz a conta; `scripts/gente/vento.gd` manda rodar a cada quadro.
4. `corpo.ar` recebe vento, superfície da água, corrente e quanto está molhado, em `atleta.gd` `_em_volta()`.
5. O material lê a forma pronta (`solto_tex`) em `character_cards*.gdshader` e `character.gdshaderinc`.

**Conferido em imagem:** parado, vento forte, molhado e debaixo d'água. Falta o custo numa placa de verdade.
Para desligar e comparar: `Vento.ligado = false`.

## Surfistas: cabelo, rosto e lycra (22/12/2026)

- `tools/humanos/cabelo_blender.py` penteia os cabelos `surf_curto`, `surf_medio`, `surf_rabo`, `surf_tranca`
  e `surf_longo` no Blender (`pip install bpy scipy`) e escreve em `cartoes.json` e `cartao_surf.png`.
  `--blend=PASTA` guarda as cenas. Depois dele, rode `tools/humanos/fisica_cabelo.py`.
- `tools/humanos/rosto_fino.py` gera a subdivisão da cabeça e da roupa colada (`rosto_fino`, `justa_fina`);
  `mh_body.gd` aplica em `_cabeca_fina()` e `_casca_fina()`. Os 60 ossos e a pose de descanso não mudaram.
- `foto_elenco` aceita `--cartao=penteado` para provar um cabelo em qualquer atleta.
- Montar um corpo ficou mais demorado e a malha mais pesada; falta medir numa placa de verdade.
- **Tripo:** ainda não usado. O site já está liberado no ambiente; falta a chave da conta do dono (ver `HANDOFF-SURFISTAS.md`).

## Prévia de Windows

`bash tools/exportar.sh /tmp/saida windows` gera `Swellborn.exe` e `Swellborn.pck` com o LEIA-ME (cerca de um minuto). As prévias
0.9.0, 0.9.1 (quase sem aéreos), 0.9.2 e 0.12.0 foram entregues ao dono em 22 e 23/12/2026. O mesmo pacote para Linux abre até o menu; o .exe
ainda não rodou em Windows por aqui (o Wine deste ambiente fecha sozinho).

O jogo mede os quadros por segundo e desce a qualidade sozinho abaixo de 42 (`jogo.gd` `_process`,
`perfil.gd` `DEGRAUS`). Mexer na qualidade em Ajustes desliga isso.

## Comparação com os dois concorrentes

Dados das páginas da Steam e de duas análises, lidos em 22/12/2026
([Barton Lynch](https://store.steampowered.com/app/1776170), [Virtual Surfing](https://store.steampowered.com/app/993340),
[análise 1](https://waytoomany.games/2023/11/19/review-barton-lynch-pro-surfing/),
[análise 2](https://www.thexboxhub.com/barton-lynch-pro-surfing-review/)).

| | Barton Lynch | Virtual Surfing | Swellborn |
|---|---|---|---|
| Picos | 12 praias | não informado | 14 reais, com relevo real |
| Surfistas reais | 8 | não informado | 28 |
| Carreira ou circuito | sim | não achei | sim, masculino e feminino |
| Tutorial | sim, paga prêmio | não achei | primeira aula em sete passos e escola em oito lições, pagam prêmio |
| Criar surfista e prancha | sim | sim | sim |
| 1ª pessoa, replay, câmera lenta | não achei | câmera de tubo | sim |
| Andar na praia, nadar, mergulhar com vida marinha, dirigir o jipe, tubarão, lesão | não achei | não achei | sim |
| Controle fácil e simulação | não informado | não informado | três níveis |
| Placar on-line | sim | não achei | **não tem** |
| Críticas mais comuns | gráfico, água, personagens e animação duros, praias vazias | 65% de avaliações positivas | falta jogador de verdade testar |

O que ainda pode deixar o Swellborn atrás: **sensação do controle** (só foi jogado por IA e por testes) e
**desempenho em placa real** (nunca medido). As duas dependem do retorno do dono.

## O que falta, em ordem

1. **Retorno do dono sobre a prévia:** o exe abriu num Windows, rodou liso, qual placa de vídeo. Aqui só dá para abrir
   o mesmo pacote em Linux, por software.
2. **Medir a velocidade numa placa de vídeo de verdade.** Pesos a vigiar: grama, corpos da praia com cabelos de 7,6 mil a
   16,5 mil vértices e sem versão leve, árvores de perto, água na areia. Se pesar, comece por `fartura` em `grama.gd`.
3. **Jipe, acabamento:** acrescentar as teclas dele na tela de controles (`telas.gd` `controles()`; hoje só há as dicas
   durante o jogo), ouvir o som do motor, ajustar a direção com alguém jogando, espelhos e painel mais detalhados.
4. **Montes, segunda passada:** chão de mato e pedra mais detalhado em `terra.gdshader` e pedras soltas.
5. **Surfistas:** rostos femininos ainda parecidos entre si e Tripo, em `HANDOFF-SURFISTAS.md`.
6. Fotografar casas e jipe nos picos que faltam e na qualidade baixa (vistos: Noronha, Nazaré, Pipeline; grama também em
   Bells).
7. Ouvir a trilha e os sons com ouvido de gente: aqui só dá para medir volume e espectro.
8. Confirmar os números de lycra de Lindblad, Peterson, Nichols e Erostarbe e a altura e o peso da Erostarbe
   (estimados; ver `_doc` em `data/surfistas.json`).
9. Placar on-line: é a única coisa que o Barton Lynch tem e o Swellborn não.

## Problemas conhecidos

- **Não tire `worker_pool/max_threads=32` do `project.godot`.** Com o padrão do Godot (uma linha de trabalho por núcleo), num
  processador de 4 núcleos o jogo congelava ao carregar: todas as linhas esperavam o mesmo shader e não sobrava
  nenhuma para compilá-lo. Reproduzido sempre com `foto_jogo --quando=surfando`; com 32 não aconteceu mais.
- De noite, a areia perto da lâmpada da loja brilha com pontinhos brancos demais (o cintilar dos grãos).
- O respingo do jipe na água é uma névoa clara; faltam gotas soltas.
- No sobrado de Nazaré, a escada da varanda aparece de frente como um bloco escuro.

- Em Nazaré aparece uma emenda turquesa a uns 10 m da praia, onde começa a água simulada. A força da onda foi
  reduzida depois disso, sem nova foto.
- Em pico inclinado algumas casas podem não achar lugar e sumir.
- Nas atletas de rabo ou trança loira, o topo do cabelo preso ainda mostra as fitas de frente.
- A IA cai pelo lábio em cerca de 20% das ondas (173 ondas medidas em oito picos, 23/12); nas ondas gordas de
  Saquarema, Noronha e Gold Coast é onde mais acontece.
- Os rostos femininos ainda são parecidos entre si; falta variar mais os números de `rosto` nas fichas.
- A areia está um pouco alaranjada.
- Visto de cima, o tubarão mostra pequenos rasgos na borda da imagem.
- Os PNG de cabelo passaram por `tools/humanos/achata_cabelo.py`; não rode de novo sobre eles, só sobre os
  originais do MakeHuman.
- Depois de trocar uma imagem em `assets/`, rode `godot --headless --import` antes de fotografar.
