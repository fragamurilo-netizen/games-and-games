# Retomar o desenvolvimento do CagePulse MMA

## Onde começar

O jogo é um simulador de gestão de MMA para Android, em retrato (390 × 844),
com carreiras de empresário de academia e de presidente de organização e um
modo de boxe. A entrada é `scenes/main.tscn`. Use Godot 4.7.2, GDScript e
GL Compatibility. No Windows, abra `project.godot`, aguarde a importação e
pressione F5. Veja [o guia de Windows](docs/WINDOWS.md) para a prévia de luta.

1. Leia [AGENTS.md](AGENTS.md) e o início de [docs/HANDOFF.md](docs/HANDOFF.md).
   As rodadas estão em ordem decrescente. Comece pela 128 e pela 127. Consulte
   as seções **Avisos** e **Comandos** no fim do diário conforme a tarefa.
2. Em um clone, confira `git status -sb` e `git log -1 --oneline`. Na passagem
   em 15/12/2026, o [PR #144](https://github.com/fragamurilo-netizen/games-and-games/pull/144)
   estava aberto em `codex/ndl-197-luz`. O jogo veio de `5535b20` e o fluxo de
   prévias de `e0fbfa5`. A versão é **3.11.0**, código Android **153** e
   `Portraits.VERSION` **65**. Confira os arquivos atuais antes de incrementar.
3. Enquanto o PR estiver aberto, crie sua branch a partir da ponta dele,
   preservando mudanças locais. Se já foi integrado, use a base atualizada.
   Uma cópia em ZIP permite testar sem Git. Para enviar alterações, use um
   clone e transfira apenas os arquivos que você modificou.

Para um clone novo enquanto a base estiver no PR #144, estes comandos trazem o
jogo e os fluxos do GitHub. Escolha um nome novo para sua branch de trabalho.

```bash
git clone --filter=blob:none --sparse --branch codex/ndl-197-luz https://github.com/fragamurilo-netizen/games-and-games.git
cd games-and-games
git sparse-checkout set noite-de-luta .github/workflows
git switch -c claude/cagepulse-continuacao
cd noite-de-luta
```

## Retratos realistas (3.86.0)

- O modo Realista sem foto é montado por `scripts/generation/studio_portrait.gd`
  com dois bancos: `face_bank.gd` (rostos numa malha comum) e `body_bank.gd`
  (corpos inteiros, por porte). Dados em `data/retratos/`, shaders em
  `assets/portrait/studio/`. O desenho 2D (`portrait_view.gd`) é outro caminho.
- A receita é só número e cor, calculada na thread de `Portraits`. As imagens
  também abrem nela. Só o desenho final usa a thread principal.
- Desde a 4.22 o atleta gerado usa a foto inteira de uma pessoa fictícia, só dele:
  `person_bank.gd` (dados), `person_cast.gd` (escolha pela origem, país, tom,
  idade e porte), `portrait_cast.gd` (reserva por carreira) e
  `studio_person.gd` com `pessoa.gdshader` (desenho). O campo do save é
  `look.gente`. Sem ele, vale o retrato montado.
- Medida nova de rosto: some um campo em `tools/retratos_hd/4_molde.py` e o
  valor em `StudioPortrait._measures`. Não volte a deformar a foto no shader.
- Pessoa ou corpo novo: `tools/retratos_hd/LEIAME.md`. O número das pessoas é
  permanente (`studio_cast` está nos saves).
- Lutador real: `portrait_likeness.gd` lê `data/world/scan_rostos.json` (só
  números medidos em fotos, nunca a foto) e fixa malha, doadores, tom, cabelo e
  barba. No modo Realista ele aparece assim no lugar da silhueta. Corte ou barba
  trocados na carreira voltam a seguir a ficha. Rosto mexido no editor também.
- Proporção medida em 560 fotos (3.89.0): `BodyBank._proportion` acerta ombro,
  trapézio e pescoço pelo `perfil` do corpo. Cabeça grande quase sempre é
  pescoço fino ou ombro baixo, não rosto largo.
- Os doadores estão todos de boca fechada: `FaceBank._seal` não deixa abrir.
- Mudou banco, receita ou shader: suba `Portraits.VERSION`.

## O que já funciona na 3.11.0

- **Elenco UFC → Perfis reais → Visual** reúne Rose Namajunas, Valentina
  Shevchenko, Alex Pereira, Charles Oliveira, Ilia Topuria, Islam Makhachev,
  Alexa Grasso e Natália Silva. Compare retrato, corpo e guarda. A foto local
  é opcional. Esses oito receberam revisão visual com referências fornecidas.
- O catálogo tem **817 fichas** (683 UFC, 74 PFL, 60 ONE). O recorte de
  UFCStats vai até 12/12/2026. As fichas do ONE cobrem MMA e não criam
  contratos no mundo. Separe fatos históricos, atributos simulados e o
  estado da carreira. Preserve as edições do jogador ao reabrir o save.
  Desde a 3.24.0 o elenco atual de ONE, KSW, Oktagon, ACA e RIZIN
  (`data/world/elenco_regional.json`, 722 nomes) entra na carreira nova do
  Mundo real: cerca de 380 cabem, os do ONE assinam com a liga asiática.
  Quem é dessas ligas ou da PFL tem a carreira luta a luta da ESPN
  (`data/world/lutas_ligas.json`, `tools/lutas_ligas.py`, lido por `RealBouts`).
- A PFL destaca a chave, a fase e o prêmio. O ONE destaca o cinturão, os
  desafiantes e o recinto. Confira a identidade em sede, cartaz e placar,
  inclusive na câmera 3D. Replays e melhores momentos ficam na CagePulse TV.
- O mercado do UFC e a busca de talentos da 3.10.0 já simulam contratações,
  saídas e retornos. Verifique as duas carreiras ao mudar contratos ou ranking.

## O que entrou na 4.61.0 (código 324)

Rodada 290 do HANDOFF. Luz e pele refeitas sobre a 4.60.0, guarda sem tremor e nocaute mais solto. `limb_flow_3d.gd` freia
mão, cotovelo e pé no fim do quadro: em pé, no clinch e no chão, nunca no membro que bate nem durante a queda. Antes de mexer em luz,
filme a mesma luta nas duas versões com `tools/fight_strip.gd`; a névoa e o contorno claro já saíram uma vez.

## O que entrou na 4.48.0 (código 311)

Rodada 277 do HANDOFF. A dupla circula pelo octógono (`mat_turn` gira a arena embaixo dela), o passo é mais largo e mais
raro, e quem apaga cai com peso morto desde o golpe (`loose_body_3d.gd`). Medida de pé na tela usa `view.on_canvas`.
Provas: `roda_octogono_probe` e `nocaute_queda_probe`.

## O que entrou na 4.47.0 (código 310)

Rodada 276 do HANDOFF. Combate refeito: leia `docs/COMBATE_REALISTA.md` antes de mexer em `scripts/ui/fight2d/`. Ordem do
quadro: chão → clinch → pose → `Steady` → `Apart` → fita. Para ver o esqueleto e os contatos, `-- --raio-x`. Os tetos de
`biomecanica_probe`, `posturas_probe` e `corpos_probe` só descem. Nocaute abaixo de `OUT_COLD` deixa o atleta zonzo e a luta
segue.

## O que entrou na 4.46.0 (código 309)

Rodada 275 do HANDOFF. Narrador e comentarista com voz (`BroadcastBooth`), tela de confronto (`VersusCard`) e placas novas
(`BoothGfx`). Leia `docs/TRANSMISSAO.md` antes de mexer. Fala nova: `tools/audio/locucao/falas.txt`, gravar e rodar
`tools/cabine_probe.gd`. Os bancos `reais_*` têm sobrenomes de atletas reais e não vão para a loja.

## O que entrou na 4.45.0 (código 308)

- Aba Mods em três partes (Explorar, Instalados, Criar) e editor de pacotes no jogo.
  Regras e formato em [docs/MODS.md](docs/MODS.md). Mods só valem no mundo fictício.
  Campo novo que o jogo escreva sozinho em `look` entra na exceção de
  `ModPacks._look_mark`.

## O que entrou na 4.44.0 (código 307)

Rodada 273 do HANDOFF. Biografia, linha do tempo e abas novas no perfil. Leia `docs/BIOGRAFIA.md` antes de mexer:
`CareerLog` lê as lutas, `CareerLife` a vida, `Biography` monta os capítulos e as seções e `BioProse` escreve. Nada
sorteia no mundo nem grava no save, e atleta real não ganha passado inventado. As abas Lutas e Números guardam as chaves
antigas (`carreira` e `tecnicas`). Frase nova: rode `tools/biografia_test.gd` com e sem `-- --real`.

## O que entrou na 4.43.0 (código 306)

Rodada 272 do HANDOFF. Pernas sem tremedeira na guarda da luta 3D: o passo puxado (`Footwork._shuffle`, `STEP_OPEN`, `STEP_TIME`, `STEP_REST`, `STEP_AHEAD`) sai menos vezes e dura mais, e o ritmo da guarda de cada atleta passa por `OwnStyle.pace` (0,86 a 1,14). Sonda: `tools/pernas_tremor_probe.gd` (passos por segundo, pé no ar, pé que escorrega). Antes de mexer em passo ou em ritmo de guarda, rode a sonda nos mesmos pares e compare.

## O que entrou na 4.41.0 (código 304)

Rodada 270 do HANDOFF. A entrada 3D não corta mais no fim do corredor: `RingEntry` e `RingEntry3D` levam o atleta
pela escada, pelas cordas (ou pelo portão), ao centro e ao canto. A fatia de cada atleta na entrada é
`stage._wk.seg_s`, não `Walkout.WALK_S`. A luta de boxe abre com entrada e locutor e fecha com anúncio, cinturão e
entrevista (`boxing_fight_screen.gd`, estado "ceremony"). Leia `docs/NOITE_DE_BOXE.md` antes de mexer na entrada.
O boxe tem quatro cinturões por categoria (`League.BODIES`, `belts`, `belt_runs` em `scripts/systems/boxing_world.gd`):
o 0 é sempre do campeão mundial, os outros mudam de mão em qualquer luta do dono, dois campeões fazem unificação e quem
tem mais de um perde o cinturão da entidade cujo desafiante não enfrentar em 4 lutas. Exibição ganhou "Valendo cinturão"
e o Torneio mata-mata. Ao mexer no circuito do boxe, rode `tools/boxing_belts_probe.gd` e
`--runner=boxe_cinturoes_runner`.

## O que entrou na 4.39.0 (código 302)

Rodada 268 do HANDOFF. Sombras dos lutadores na lona em todos os níveis do GL (`canvas_shadows.gd`, `setup(full, level)`):
sombra do corpo no Desempenho, sombras cruzadas das lâmpadas laterais no Equilibrado. Chave em Opções
(`AppSettings.mat_shadows`); desligada, a imagem é a de antes. Meça custo com `tools/arena_fps_probe.gd` e lembre que
a pasta de usuário muda a luta nas ferramentas: use um `XDG_DATA_HOME` novo a cada medida.

## O que entrou na 4.38.0 (código 301)

Rodada 267 do HANDOFF. Estilo próprio de cada atleta (`OwnStyle`, `scripts/systems/own_style.gd`): jeito em pé, queda, chão, até quatro armas golpe por golpe, duas combinações e a guarda da luta 3D. Sai de um sorteio fixo do atleta, dos números e desfechos do cartel e de 136 fichas à mão (`data/world/estilos_proprios.json`). O motor lê por `Archetype.profile` e `Persona.strike_k`, a luta 3D por `Rig2D.capture_style`. Vale no Mundo real, no mundo fictício e na edição da loja. Como funciona e como mexer: [docs/ESTILO_PROPRIO.md](docs/ESTILO_PROPRIO.md). Provas: `estilo_proprio_probe`, `estilo_proprio_luta_probe`.

## O que entrou na 4.35.0 (código 298)

Rodada 264 do HANDOFF. A exportação do PC abre no Forward+ (`rendering_method.cage_pc`) e a luta 3D ganha refletores
com sombra cruzada, oclusão de contato, pele com espalhamento e SMAA (`ArenaRender`, em
`scripts/ui/fight2d/arena_render.gd`; leia `docs/IMAGEM_PC.md` antes de mexer em luz ou shader da luta). Celular,
editor e ferramentas seguem no GL, com imagem idêntica. **Shader novo da luta inclui `cor_saida.gdshaderinc`, termina o
`fragment()` com `COR_SAIDA` e marca os uniforms de cor com `source_color, color_conversion_disabled`; não use nome de
uniform em variável local.** Para ver no Forward+: `godot --rendering-method forward_plus -- --pc`.

## O que entrou na 4.34.0 (código 297)

Rodada 263 do HANDOFF. O `tools/todas_telas_runner.gd` mede texto corrido e alvos de toque de cada tela
(`texto.txt` e `toque.txt`). Negócios ganhou o resumo no alto e o botão Replay de Resultados subiu para 44 px. Antes
de propor mudança de interface, rode a medição: 76 das 92 telas medidas não têm parágrafo longo e 88 não têm botão pequeno.

## O que entrou na 4.30.0 (código 293)

Rodada 259 do HANDOFF, segunda leva da interface. Metas da Temporada com anel e selos (`SeasonKit._goal_card`),
Proposta de luta com bolsa, bônus e chance em números grandes, recusa de proposta que pede confirmação, Mercado e
Elencos em grade de duas colunas na tela larga (`UIKit.list_box`: use em toda lista nova que apareça no PC). O que
cada tela já recebeu e o que falta está em `docs/INTERFACE_TELAS.md`; refaça as fotos com
`tools/todas_telas_runner.gd` antes e depois de mexer numa tela.

## O que entrou na 4.26.0 (código 289)

Rodada 255 do HANDOFF. A entrada do jogo deixou de ser uma imagem parada: `override.cfg` troca os autoloads por um
script vazio e `scripts/boot/boot.gd` compila o jogo numa thread com a abertura e uma barra na tela. **Autoload novo ou
renomeado precisa entrar em `REAL` (boot.gd) e no `override.cfg`.** O editor não lê `override.cfg`; as ferramentas leem e
trocam os scripts na hora. Medir: `-- --sonda-entrada`. Esperas com aviso no `UIManager` (`HEAVY_SCREENS`, `busy` com
chave), Opções em abas (`settings_screen.gd`, `flat` no PC), Mercado com ordem. Prova: `tools/interface_426_runner.gd`.

## O que entrou na 4.25.0 (código 288)

Rodada 254 do HANDOFF. Trilha nova e som da luta com instrumentos gravados do banco FluidR3_GM (MIT): `tools/audio/`
(`sf.py`, `gera_luta.py`, `trilha.py`, `gera_trilha.py`). Torcida em três laços com vida própria e faixas que se revezam
nos menus (`AudioManager`: `_stand_life`, `_mix_crowd`, `MENU_TRACKS`). Como funciona e como gerar:
[docs/AUDIO.md](docs/AUDIO.md). Origem e licença de cada arquivo: [assets/audio/FONTES.md](assets/audio/FONTES.md).

## O que entrou na 3.99.0 (código 246)

Rodada 214 do HANDOFF. Tela **Fighter Stats** (`fighter_stats`): a categoria em ordem numa medida, a página de números de
cada lutador e o frente a frente; contas em `scripts/systems/fighter_stats.gd`, prova `fighter_stats_runner`. Na luta 3D:
gestos entre os golpes (`guard_play.gd`), clinch que fecha a distância (`FightStage2D._close_in`), pegada de cintura
defendida com as mãos presas (`_lock_stuffed`), direção de câmera nova (`FightView3D.LIVE`, `ROTATION`, `_pick_side`),
cor de transmissão, cabelo sem grisalho no contraluz e torcida que sai de foco na lente longa. Como funciona: "Gestos
entre os golpes" e "Câmeras da luta" em [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.98.0 (código 245)

Rodada 213 do HANDOFF. Corpos da luta 3D: a pele perde o laranja e ganha cor por região, esforço e brilho em manchas
(`human_skin.gdshader`), o músculo aparece em todo lutador (piso de definição em `HumanDress.skin`), o calção amassa
(`creases` em `human_cloth.gdshader`), a barba escura mostra fios e o joelho cede no golpe forte
(`FightView3D.BUCKLE`). `tranco_probe` cobra o joelho. Como funciona: "Pele, músculo e pano" em
[docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.97.0 (código 244)

Rodada 212 do HANDOFF. Na luta 3D o tranco do golpe inclina o corpo inteiro (`FightView3D.ROCK`), quem o motor marca
como balançado cambaleia (`Capture._stagger`, `_reel_seat`) e o sangue aparece: calção sem roxo, gotas e manchas
maiores (`ArenaEffects.DROP_SIZE`, `MARK_SIZE`). Prova no CI: `tools/tranco_probe.gd`. Como funciona: "Tranco,
cambaleio e sangue" em [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.96.0 (código 243)

Rodada 211 do HANDOFF. Luz da luta 3D: plateia na penumbra (`FightView3D.HOUSE`), refletor principal e contraluz mais
fortes, preenchimento mais fraco, cantos da imagem escurecidos (`broadcast_grade.gdshader`). O árbitro olha para a dupla
e fica mais longe (`_ref_watch`, `FightStage2D.ref_free`), de mãos soltas. Rodapé da grade visível do lado da câmera.
Como funciona: "Luz da luta e árbitro" em [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.95.0 (código 242)

Rodada 210 do HANDOFF. Menos passinhos na guarda da luta 3D: `Footwork._tap` segura o pé quando o passo gravado
pousaria quase no mesmo lugar (`TAP`), sem fechar a base (`NARROW`). `quadril_probe.gd` conta os passos por segundo.

## O que entrou na 3.94.0 (código 241)

Rodada 209 do HANDOFF. A bacia fica quieta na guarda da luta 3D: `Capture._settle` e `_quiet` (`capture_layer.gd`)
deixam passar só parte do balanço gravado fora do golpe, `Footwork.WIDE` abre a base e `Gait.SWAY` assenta a entrada. Prova no CI:
`tools/quadril_probe.gd`. Como funciona: "Como a bacia fica quieta" em [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.93.0 (código 240)

Rodada 208 do HANDOFF. Chão da luta 3D em volume: posições (`mat_positions.gd`) e finalizações (`mat_fins.gd`)
escritas nos três eixos, resolvidas por `mat_3d.gd`, e levantada gravada (`rise_3d.gd`). Como funciona e como
mexer: "Como o chão funciona" em [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.92.0 (código 239)

Rodada 207 do HANDOFF. Navegação dos menus: abas que encostam no alto e trocam com arrasto, filtros em
folha, Rankings e Mercado com duas linhas de filtro, edição do atleta num botão só, avisos embaixo.
As regras estão em "Abas, filtros e ajustes" no [AGENTS.md](AGENTS.md).

## O que entrou na 3.91.0 (código 238)

Rodada 206 do HANDOFF. Movimento da luta 3D: as pernas andam por gravação (`footwork_3d.gd`, `passada.bin`), os
chutes saem de um carateca gravado (`kick_layer_3d.gd`) e o corpo não trava nem salta entre um lance e outro.
Como funciona: "Como as pernas andam" em [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.87.0 (código 234, `Portraits.VERSION` 102)

Rodada 201 do HANDOFF. Luta 3D com arena em tamanho real, captura de movimento na guarda, nos socos
e na entrada, guarda própria de 33 atletas (`OWN` em `capture_layer.gd`) e rosto sem a sombra da foto. Como a
vista funciona, medidas e cuidados: [docs/LUTA_3D.md](docs/LUTA_3D.md).

## O que entrou na 3.80.0 (código 227)

Rodada 198 do HANDOFF. Fôlego, volume, alvos e fins por round calibrados pelo UFCStats
(`tools/incident_probe.gd` compara os dois lado a lado). Faltas e lesões dentro da luta
(`FightEngine.Incidents`), córner com duas escolhas por intervalo (`FightEngine.Corner`), toalha do
jogador e gritos que o atleta pode não ouvir. `method` "SR" é luta sem resultado; para saber se a
luta foi até o gongo use `Bout.full_time`, nunca `method in ["DEC", "EMP"]`.

## O que entrou na 3.67.0 (código 214)

Rodada 185 do HANDOFF, detalhes em [ATLETAS_REFINO.md](docs/ATLETAS_REFINO.md). A carreira
inteira de cada atleta real está em `data/world/carreiras.json` (`RealBouts.career`) e a ficha
esportiva (nível, atributos, artes, traços, potencial) em `data/world/atletas_refino.json`
(`RealRefino`, aplicada em `RealWorld._put`). Para mudar um atleta, escreva no elenco ou em
`tools/atletas_curadoria.tsv` e rode `tools/atletas_refino.py`. Não edite o JSON gerado à mão.

## O que entrou na 3.50.0 (código 197, `Portraits.VERSION` 90)

Rodada 168 do HANDOFF. Cabeça desenhada sempre sobre o corpo desenhado (`StudioPose` usa o
`BodyView` nas três poses quando `_values.drawn`); Realista segue com as pranchas de foto. Lutas da
semana em sequência nas primeiras 60 de cada sessão (`Career.WARM_FIGHTS`) contra o sinal 11 das
lutas simultâneas. Ferramentas: `monkey_runner --papel=atleta --2d`, `leak_runner`.

## O que entrou na 3.48.0 (código 194, `Portraits.VERSION` 78)

Rodada 166 do HANDOFF. Editor do Mundo Real refeito (organizações, criador de elenco, ficha com
abas e edição que vale nas carreiras novas: `WorldEditorBase`, `WorldEditorIndex.apply_edits`,
`RosterCreator`), livro de recordes do UFC que muda com a carreira (`RecordBook`,
`data/world/recordes_ufc.json`, `GameWorld.records`), elenco regional inteiro na carreira e
histórico luta a luta pela internet (`FightHistoryWeb`: ESPN, Sherdog, Wikipedia). Testes:
`tools/recordes_test.gd`, `tools/editor_mundo_real_test.gd`, `tools/historico_web_test.gd`.

## O que entrou na 3.47.0 (código 193, `Portraits.VERSION` 78)

Rodada 165 do HANDOFF. Luta 2D: a dupla anda pelo octógono (`FightStage2D._advance_roam`), passos
de medir distância maiores, o pé sai antes do quadril passar (`Rig2D.walk_ahead`), base com largura
na profundidade (`Rig2D.STANCE_Z`), poça de sombra das luzes do teto, contorno mais largo e árbitro
que só troca de lado na grade. Medir com `tools/gait_probe.gd` (no CI, "passos"). Alex Pereira no
peso-pesado no ranking de abertura (`ufc_rankings.json`).

## O que entrou na 3.46.0 (código 192, `Portraits.VERSION` 78)

Rodada 164 do HANDOFF. Fila de fotos em threads (segue com o app em segundo plano), rosto 3x mais
rápido, fontes Wikidata e Web, Google com um toque e fundo removido (`BackgroundCut`,
`AppSettings.photo_cutout`). Teste: `tools/photo_sources_test.gd`.

## O que entrou na 3.45.0 (código 191, `Portraits.VERSION` 78)

Rodada 163 do HANDOFF, branch `claude/project-thread-ntgl42`, sobre a 3.44.0 + QA194 (PR #240).

- Trava nas fotos reais (`RealPhotos._img_lock`): as threads do `Portraits` corrompiam os caches
  e derrubavam o jogo com fotos baixadas. Teste: `tools/photo_lock_probe.gd`.
- Telas paradas durante a virada da semana em outra thread (`UIManager.hold_screens`).
- Caches de desenho dos rostos menores (celular 60 camadas, 48 MB de texturas). Medir com
  `tools/memoria_fichas_runner.gd`; procurar erros de interface com `tools/monkey_runner.gd`.
- Voltar no menu principal pede um segundo toque para sair.

## O que entrou na 3.31.0 (código 174, `Portraits.VERSION` 69)

Rodada 146 do HANDOFF, branch `claude/project-thread-kkcx2x`, sobre a 3.29.0
(a 3.30.0 do PR #175 ficou de fora).

- Ranking do painel (`Rankings.shifted`): o top 15 só mexe por resultado e
  quem fica parado escorrega. Compare com `tools/ranking_probe.gd`.
- Cada luta de cinturão diz a categoria e o tipo (`BeltBook`, campos 8 e 10 de
  `lutas_ufc.json`); a ficha lista os cinturões por categoria e as trocas de
  peso com o motivo (`WeightPlan.moves_lines`).
- Cinturão BMF (`Bmf`), superluta de campeões na categoria de cima
  (`Superfight`) e o radar **Rumo ao UFC** (`UfcPath`). Veja
  `tools/cinturoes_probe.gd`.

## O que entrou na 3.29.0 (código 172, `Portraits.VERSION` 69)

Rodada 144 do HANDOFF, branch `claude/project-thread-whcbj8`, sobre a 3.28.0.

- O escaneamento traz o corpo da foto de corpo inteiro (`BodyScan`, `look.scanb`,
  arquivo em `user://escaneados/`): tronco, braços e pernas que a pose deixa
  ver. O atlas guarda o detalhe em relação à pele média da peça e o
  `BodyView` multiplica pela cor do corpo desenhado (sem emenda de tom).
  Confira com `tools/body_scan_probe.gd` (fotos locais) e
  `tools/scan_online_probe.gd` (internet).
- Na luta 2D o retrato escaneado aparece na ficha técnica de todas as ligas e
  na faixa da caminhada (`tools/scan_tv_shots_runner.gd`). O boneco segue
  vetorial, de perfil.

## O que entrou na 3.28.0 (código 171, `Portraits.VERSION` 69)

Rodada 143 do HANDOFF, branch `claude/project-thread-whcbj8`, sobre a 3.27.0.

- O escaneamento recorta o cabelo da foto da pele (`FaceScan.build_hair`,
  `PhotoLayers.hair_field`) e o retrato desenha o recorte no lugar do
  penteado (`PortraitView._scan_hair`, `look.scanh`, arquivo em
  `user://escaneados/`). Careca, rente ou cabelo que cobre menos de 10% do
  alto do crânio fica com o penteado desenhado.
- Penteado ou cor escolhidos no editor tiram o cabelo da foto
  (`RealPhotos._photo_hair_rule`); um novo escaneamento devolve a vez à foto.
- O boneco da luta 2D continua vetorial: usa estilo e cor, não a textura.

## O que entrou na 3.27.0 (código 170, `Portraits.VERSION` 68)

Rodada 142 do HANDOFF, branch `claude/project-thread-whcbj8`, sobre a 3.26.0.

- Fotos online → **Escanear atleta pelas fotos**: busca as fotos, mede no
  aparelho e mostra Antes / Escaneado. A pele da melhor foto vai para o rosto
  do jogo (`FaceScan`, `look.scan`, arquivo em `user://escaneados/`, nunca no
  save nem no APK) e o formato segue os pontos dela (`look.geo`). Retrato
  oficial vale mais; foto ampliada, pixelada ou virada fica de fora.
- Tatuagens pela foto de corpo inteiro sem fundo da ESPN (`InkScan`): tinta
  cercada de pele, calibrada em 20 atletas conferidos. Entra só onde o
  visual não tem peça (`InkScan.merged`).
- Visual feito à mão (`RealPhotos.hand_made`) recebe só pele, formato e
  tatuagens que faltam; corte e barba seguem a foto da pele.
- A busca de fotos cobre ONE, KSW, Oktagon, ACA, RIZIN e PFL (ESPN, Sherdog,
  ONE, Wiki). **Buscar dados do lutador** traz da ESPN apelido, altura,
  envergadura, nascimento e base (`FighterInfo`).
- Teste com a internet de verdade: `tools/scan_online_probe.gd` (Xvfb).

## O que entrou na 3.26.0 (código 169)

Rodada 141 do HANDOFF, branch `claude/project-thread-caiqsp`, sobre a 3.25.1.

- Jeito do ufc.com.br: letra Barlow na interface (`Fonts.ui`, `BrandLogo.font`;
  a Saira fica na marca com `BrandLogo.saira`), fundo `#F3F3F3`, vermelho
  `#D20A0A`, cinza `#585B63`. Confronto escrito "vs", resultado com Round,
  Tempo e Método (`FightKit.result_trio`) e etiqueta "VITÓRIA", placar da luta
  chapado, notícias do Combate com manchete e resumo.
- Criar e editar lutador no jeito do UFC Undisputed 3: o editor abre no menu
  do lutador (aba `hub`, `SlantButton`, barra vermelha Aceitar/Aleatório/Sair).
- Topo do perfil com a arte da competição do atleta (`CompetitionArt`).

## O que entrou na 3.24.0 (código 166)

Rodada 138 do HANDOFF, branch `claude/project-thread-caiqsp`, sobre a 3.22.0
(PR #150). A 3.23.0 (código 165, rodada 137) é da frente dos retratos.

- Perfil do atleta com cara de jogo de luta: nota geral e três notas (em pé,
  agarrada, físico) no topo, forma recente em quadros, medidas em grade,
  golpes marcantes e lutas em uma linha. Sem texto de editor nem dado de
  fonte (UFCStats, ficha pública, avisos). Veja `tools/perfil_runner.gd`.
- 722 atletas atuais das ligas regionais e do ONE em
  `data/world/elenco_regional.json` (`tools/elenco_regional.py`, listas da
  Wikipedia). `RealWorld._regional` põe cada um no lugar de um gerado do
  mesmo país e categoria, mais até 12 vagas novas por categoria.
- Carreira de verdade de 340 atletas da PFL, do ONE e das regionais em
  `data/world/lutas_ligas.json` (ESPN; `tools/lutas_ligas.py baixar` e
  `montar`). `RealBouts` lê pela chave `vida.ligas`; `RealWorld._put` acerta
  o cartel (`fit_record`), completa nascimento, altura, envergadura, apelido
  e equipe, e aplica repertório, pontos fortes e traço que o cartel mostra.
- Página de cada liga mostra o elenco de verdade da casa (`elenco` na ficha
  de `competicoes_reais.json`), sem linha de fonte e com três linhas de
  estrutura.

## O que entrou na 3.16.0 (código 158, `Portraits.VERSION` 66)

Rodada 133 do HANDOFF, branch `claude/project-thread-jyeodj`, sobre a 3.15.0
(PR #146, competições reais, rodada 132), que já traz a 3.14.0 (PR #145).

- O boneco da luta, o corpo inteiro e o vestiário usam o rosto do retrato
  (`RealPhotos.model_look`). Antes, 732 dos 742 atletas reais tinham outra cara.
- Fotos online → **Modelar boneco pelas fotos** busca em UFC, PFL, ONE, ESPN,
  Sherdog e Wiki (Commons), mede o rosto no aparelho e mostra antes e depois.
  `PhotoModel` usa `FaceFinder` e `FacePoints`, com dados em `data/modelagem/`.
  Fotos de corpo inteiro recortadas medem o porte e **Tatuagem desta foto** abre
  a imagem no editor de tatuagem.
- `data/world/modelos_foto.json` traz os rostos de 704 atletas do elenco real,
  medidos em 1.242 fotos da ESPN e do Sherdog (só completa o estudo à mão). Refaça com `tools/modelagem/medir_fotos.py` e
  `tools/photo_model_bake.gd`. O passo a passo do treino está em
  `data/modelagem/LEIAME.md`.

## O que entrou na 3.20.0 (código 162)

Rodada 134 do HANDOFF, branch `claude/project-thread-26sl19`, sobre a 3.16.0.
O matchmaking do presidente ganhou a nota de casamento (`MatchIdeas`), a tela
Marcar luta abre em **Ideias de luta** e o **Completar** monta cards mais
quentes e variados. Compare com `tools/matchmaking_probe.gd`.

## O que entrou na 3.22.0 (código 164)

Rodada 136 do HANDOFF, branch `claude/project-thread-cbowjz`, sobre a 3.21.0.
Os atletas lutam mais em pé: guarda mais alta em `Rig2D.GUARDS`, quadril que
não afunda para alcançar o pé de trás em `Rig2D.joints` e `_upright` na
movimentação. `_rise_to_elbow` faz a cotovelada alcançar o rival mais ereto.
Os melhores momentos ficaram mais curtos e só com lances fortes (`REEL_*`
em `fight_stage_2d.gd`). Na CagePulse TV, o replay roda no ritmo real e só o
lance grande fica em câmera lenta (`FightReel.climax`).

## O que entrou na 3.25.0 (código 167, `Portraits.VERSION` 67)

Rodada 139 do HANDOFF, branch `claude/project-thread-jyeodj`, sobre a 3.24.0.
A modelagem pelas fotos passou a trazer cabelo, barba e pele e um ajuste fino
do rosto:

- `PhotoLayers` lê a foto numa grade presa às pupilas e diz, ponto a ponto, se
  é fundo, cabelo, pele ou roupa (rede pequena em `data/modelagem/camadas.json`).
  Daí saem o mapa do cabelo, a barba, as cores e o nível do corte (careca,
  raspado, curto, volume, longo), comparados com os cortes e barbas do próprio
  jogo medidos do mesmo jeito (`data/modelagem/cabelos.json`).
- O ajuste fino `fxf` (18 fatores sobre traços do `FaceGen`, aplicado no fim de
  `features_finish`) aproxima as proporções que os eixos `an_*` não alcançam.
- `data/world/modelos_foto.json` foi regravado: corte, barba, cor e pele entram
  quando a foto é clara; nos atletas com estudo à mão, só por cima (campo
  `forca`) quando a foto discorda com folga. Os oito revisados à mão e os dez
  com visual editado de fábrica (`ed`) não mudam.

## Arquivos de entrada

Os caminhos da tabela são relativos a `scripts/`.

| Área | Comece por |
| --- | --- |
| Saves e mundo | `autoload/game_manager.gd`, `generation/world_generator.gd`, `systems/career.gd` |
| Ligas, academia e talentos | `systems/promotions.gd`, `systems/facilities.gd`, `systems/scouting.gd` |
| Fichas e fotos | `systems/athlete_book.gd`, `generation/real_photos.gd`, `generation/real_photo_fetcher.gd`, `ui/screens/athlete_files_screen.gd` |
| Traços, tatuagens e corpo | `generation/face_gen.gd`, `generation/roster_look.gd`, `generation/ink_art.gd`, `ui/components/portrait_view.gd`, `ui/components/body_view.gd` |
| Simulação e som | `systems/fight_engine.gd`, `autoload/audio_manager.gd`, `systems/boxing_match.gd`, `systems/boxing_world.gd` |
| Movimento e câmera | `ui/fight2d/rig2d.gd`, `ui/fight2d/fight_stage_2d.gd`, `ui/fight2d/fight_view_3d.gd` |
| Transmissão e eventos | `ui/fight2d/competition_tv.gd`, `ui/cagepulse_tv.gd`, `ui/screens/competition_screen.gd`, `ui/screens/event_screen.gd` |

## Próximas frentes sugeridas

Siga a tarefa mais recente do Murilo. As frentes abaixo registram objetivos
de produto, sem versão ou publicação agendada.

**Distribuição com atletas fictícios e Mundo real opcional.** Nova carreira
já começa com `_real = false` em `scripts/ui/screens/new_career_screen.gd`.
O APK pessoal ainda inclui os JSON reais pelo filtro de `export_presets.cfg`,
e `AppSettings.real_ufc` inicia ligado em `scripts/core/app_settings.gd`.
Hoje `scripts/generation/real_world.gd` lê `user://mundo_real.json` antes
de `res://data/world/mundo_real.json`. A importação de elenco já existe em
`scripts/ui/screens/settings_screen.gd`. As fichas, o histórico, os rankings
e os catálogos de fotos têm leitores próprios.

- Primeiro mapeie as leituras em `data/world/`, inclusive o que abre sem
  carreira. Separe o conteúdo opcional dos dados essenciais ao mundo fictício.
  Revise nomes, marcas, fontes e permissões antes de qualquer distribuição.
- Valide uma instalação limpa sem rede, as duas carreiras e o boxe.
  Teste importação válida, arquivo incompleto, cancelamento, atualização
  e reabertura de saves antigos sem perder atletas editados. Inspecione o
  pacote exportado. O download separado do mundo completo ainda está pendente.

**Visual e combate.** Priorize a comparação dos mesmos atletas, enquadramento
e pose. Observe olhos, cabelo e barba nos retratos, a silhueta de pés e mãos,
os calcanhares em apoio, os cotovelos e joelhos nas transições e a queda
após um nocaute. Confira o som no quadro do contato, o ritmo em velocidade
Normal e a leitura do dano. Mostre capturas reais de antes e depois ao entregar.
Preserve as diferenças entre ligas e mantenha os menus com pouco texto.

## Verificar uma alteração

Na pasta `noite-de-luta/`, em Linux com Bash e Godot 4.7.2 no PATH, rode
os comandos abaixo. Para instalar o editor no Linux, veja `tools/setup_godot.sh`.
Use diretórios de teste isolados para proteger as carreiras pessoais.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export XDG_CACHE_HOME="$XDG_DATA_HOME/cache" XDG_CONFIG_HOME="$XDG_DATA_HOME/config"
godot --version
godot --headless --path . --import
bash tools/ci_run.sh compilar res://tools/check_scripts.gd
bash tools/ci_run.sh perfis res://tools/design_shots.gd -- --runner=athlete_files_runner
bash tools/ci_run.sh placares res://tools/competition_tv_probe.gd
```

Na primeira abertura, o tema pode tentar ler as fontes antes da criação de
`.godot/imported/`. Nesse caso, aguarde o fim da importação e repita
`godot --headless --path . --import`. Investigue qualquer erro persistente.
Use `ci_run.sh` porque o Godot pode retornar zero após um erro de script.
Na 3.11.0, a referência é 548 scripts, 4.935 verificações de perfis e
288 combinações de placares em seis formatos.

Para alterações no mundo, rode também os testes abaixo. A lista completa
fica em [verificar-noite-de-luta.yml](../.github/workflows/verificar-noite-de-luta.yml).

```bash
bash tools/ci_run.sh mundo res://tools/world_sim.gd -- --weeks=52
bash tools/ci_run.sh presidente res://tools/world_sim.gd -- --weeks=52 --role=presidente
bash tools/ci_run.sh real res://tools/real_world_test.gd -- --semanas=8
bash tools/ci_run.sh save res://tools/release_compat_probe.gd -- --in=res://tests/saves/2.1.0-empresario-26sem.json.gz
```

Para conferir imagens de perfis, use um ambiente gráfico ou Xvfb no Linux.
Guarde as capturas fora do projeto.

```bash
saida="$(mktemp -d)"
echo "$saida"
xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844 \
  --script res://tools/design_shots.gd -- --runner=athlete_files_runner --out="$saida"
```

## Entregar

- Ao mudar o desenho do retrato, suba `Portraits.VERSION` em
  `scripts/autoload/portraits.gd`. Para tela ou `class_name` nova, importe
  o projeto e rode `python3 tools/gen_screen_warmup.py`. Confira os `.gd.uid`.
- Em uma nova versão, sincronize `config/version` em `project.godot` com
  `version/name` em `export_presets.cfg`, use `version/code` acima do maior
  entregue e registre a rodada no topo de `docs/HANDOFF.md`.
- [Testes da base](https://github.com/fragamurilo-netizen/games-and-games/actions/runs/49532129406)
  e [APK de teste 3.11.0](https://github.com/fragamurilo-netizen/games-and-games/releases/tag/noite-de-luta-v3.11.0-teste.153-49532119716-1).
  A validação em aparelho Android físico segue pendente. A assinatura de
  teste pode mudar entre builds. Antes de desinstalar, exporte a carreira
  (`.ndl`), o boxe (`.cpb`) e o elenco (`.json`) para fora do app e confira
  as cópias. Fotos e replays locais podem se perder.
