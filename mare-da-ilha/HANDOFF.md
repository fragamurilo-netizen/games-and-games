# Swellborn: passagem de trabalho

Simulador de surf para PC em **Godot 4.7.2 (Forward+)**, em português do Brasil. É a refatoração do
antigo "Maré da Ilha", por isso a pasta ainda se chama `mare-da-ilha/`.

- **Branch:** `claude/project-thread-0ego41` (ainda sem PR; o PR vai para `main`)
- **Abrir:** `mare-da-ilha/project.godot` no Godot 4.7.2. Na primeira vez o editor importa tudo (os
  `.import` não vão para o git).
- **Atualizado em:** 23/12/2026, na prévia de Windows 0.9.2.

## O que o dono pediu

Um simulador de surf hiper-realista, focado em **competição e free surf**, com jeito de mundo aberto na
ilha (andar, loja de pranchas, quiosque). Água, onda, areia e gráfico num "novo patamar". Só está pronto
quando estiver **superior a Virtual Surfing e Barton Lynch Pro Surfing**. Pedidos já feitos por ele:

| Pedido | Estado |
|---|---|
| Lugares reais em escala 1:1 | feito: 14 picos com relevo real (`data/picos/`, `tools/relevo/gera.py`) |
| Ondas de tipos e tamanhos diferentes, com física | feito |
| Surfistas reais com aparência e estilo | feito: 28 atletas (14 homens, 14 mulheres) |
| Criar surfista e customizar prancha | feito |
| Tubarão, dano, ragdoll ao cair | feito |
| Câmeras 1ª e 3ª pessoa, câmera lenta, melhores momentos, controle, comemoração, pular na água | feito |
| Mergulhar e fazer tudo que um surfista faz | feito |
| Chuva realista, dia e noite, céu | feito |
| Personagem se molha e sua | feito |
| Músicas boas de surf e som forte | 6 músicas originais e efeitos; trilha já com a mixagem nova |
| Interface profissional, nome comercial, logo e menu com cenas do jogo | feito |
| **Escola de surf** (tutorial) | feito: oito lições em `scripts/jogo/aula.gd`, no menu e na primeira vez que o jogo abre |
| **Vento no cabelo e no calção** | feito; falta medir o custo numa placa de verdade |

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
#   PARTE: telas, aula, ilha, tubarao, livre, bateria, circuito (cada uma leva cerca de meio minuto)
godot --headless --path . -- --tool=teste_surf --pico=pipeline --seg=120   # a IA surfa e mostra as notas
godot --path . --resolution 900x900 -- --tool=foto_elenco --ids=medina,moore --modo=rosto --ang=0 --out=/tmp/e
godot --path . --resolution 1280x720 --fixed-fps 24 -- --tool=video_surf --eu=medina --pico=pipeline --semente=8 --cam=1,0,6,4 --out=/tmp/v   # quadros de vídeo
godot --path . --resolution 1600x900 -- --tool=foto_mar --pico=pipeline --cam=cartaz --out=/tmp/c
bash tools/exportar.sh /tmp/saida windows                       # ou linux; precisa dos modelos 4.7.2
```

`--tool=NOME` roda `testes/NOME.gd`; o cabeçalho de cada arquivo lista as opções. Os testes sem tela
não passam pelo vento nem pela água da placa de vídeo, então mudança visual precisa de foto.

Última rodada completa, com o vento e as 28 fichas: `telas` 201, `ilha` 27, `tubarao` 7, `livre` 6, `bateria` 2 e
`circuito` 4 conferidos, 0 erros.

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
| `assets/telas/` | `pico_<id>.jpg` e `rosto_<id>.jpg` prontos (rosto: `foto_elenco --modo=retrato`, 384x384) |
| `tools/` | geradores: `ondas/` (simulação da onda), `relevo/`, `som/`, `flora/`, `marca/`, `humanos/` |
| `pacote-agua/` | cópia da água para outros projetos (o Pódio usa). Sai de `python3 tools/empacota_agua.py`: rode de novo se mexer nos shaders do mar |

Eixos: X ao longo da praia, **+Z para a areia**, Y para cima. `lado` +1 é esquerda, −1 é direita. Fase da
onda: −1 a 0 armando, 0 a 1 lábio caindo, 1 a 2 tubo, 2 a 3 espumeiro. `mar.vento` positivo é terral.

## Vento no cabelo e no calção

Partículas na placa de vídeo, a partir do tecido do Pódio.

1. `tools/humanos/fisica_cabelo.py` gera `assets/humanos/makehuman/cabelo_fisica.{json,bin}`: de onde
   cada ponto do cabelo pende e quais mechas se tocam.
2. `mh_body.gd`: `_sim_cabelo()` e `_calcao()` montam os dados. A constante `FIOS` diz quanto cada
   penteado se segura. Roupa com `"solto": true` em `clothes.json` usa a malha nova.
3. `assets/shaders/vento.glsl` faz a conta; `scripts/gente/vento.gd` manda rodar a cada quadro.
4. `corpo.ar` recebe vento, superfície da água, corrente e quanto está molhado, em `atleta.gd` `_em_volta()`.
5. O material lê a forma pronta (`solto_tex`) em `character_cards*.gdshader` e `character.gdshaderinc`.

**Conferido em foto** (`testes/foto_vento.gd`, `testes/foto_surfista.gd`): parado, vento forte, de frente,
molhado, debaixo d'água e na onda.
**Falta conferir:** no replay e em câmera lenta, e o custo numa placa de verdade. Para desligar e comparar:
`Vento.ligado = false`. Ao fechar, o Godot avisa de alguns recursos não liberados; é inofensivo.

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

## Prévia de Windows

`bash tools/exportar.sh /tmp/saida windows` gera `Swellborn.exe` e `Swellborn.pck` com o LEIA-ME (cerca de um minuto). A 0.9.0
e a 0.9.1 foram entregues ao dono em 22/12/2026 e a 0.9.2 em 23/12/2026, para ele testar no PC (a 0.9.1 saiu quase sem aéreos). O mesmo pacote para Linux abre até o menu; o .exe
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
| Tutorial | sim, paga prêmio | não achei | sim, oito lições, paga prêmio |
| Criar surfista e prancha | sim | sim | sim |
| 1ª pessoa, replay, câmera lenta | não achei | câmera de tubo | sim |
| Andar na praia, nadar, mergulhar, tubarão, lesão | não achei | não achei | sim |
| Placar on-line | sim | não achei | **não tem** |
| Críticas mais comuns | gráfico, água, personagens e animação duros, praias vazias | 65% de avaliações positivas | falta jogador de verdade testar |

O que ainda pode deixar o Swellborn atrás: **sensação do controle** (só foi jogado por IA e por testes) e
**desempenho em placa real** (nunca medido). As duas dependem do retorno do dono.

## O que falta, em ordem

1. Ouvir o retorno do dono sobre a prévia (abriu, rodou liso, qual placa) e corrigir o que ele apontar.
2. Conferir em imagem: 1ª pessoa, resultado do circuito, oficina de prancha, tela de controles. Aéreo, queda,
   mergulho, replay e resultado da bateria já foram vistos em 23/12 (`--tool=foto_partida`, `foto_jogo`).
3. Ouvir a trilha (regerada em 22/12 com a mixagem nova; aqui só dá para medir volume e espectro).
4. Fotos dos menus e vídeo com surfista na onda: entregues em 22/12.
5. Comparar lado a lado com Virtual Surfing e Barton Lynch Pro Surfing e abrir o PR para `main`.
6. Confirmar os números de lycra de Lindblad, Peterson, Nichols e Erostarbe e a altura e o peso da Erostarbe
   (estimados; ver `_doc` em `data/surfistas.json`).

## Problemas conhecidos

- O cabelo "curto_baguncado" (Florence, Robinson) ainda parece um pouco macarrão visto de costas.
- A areia está um pouco alaranjada.
- Visto de cima, o tubarão mostra pequenos rasgos na borda da imagem.
- Os PNG de cabelo passaram por `tools/humanos/achata_cabelo.py`; não rode de novo sobre eles, só sobre os
  originais do MakeHuman.
- Depois de trocar uma imagem em `assets/`, rode `godot --headless --import` antes de fotografar.
