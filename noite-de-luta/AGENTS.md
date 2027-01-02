# AGENTS.md — Noite de Luta

Jogo de gestão de MMA em Godot 4.7.2 (GDScript, renderizador "GL Compatibility"), feito para
celular Android em pé (390x844 lógico). O jogador é dono de academia/empresário ou presidente de
uma organização; as lutas são simuladas e mostradas num palco 2D com bonecos animados.

## Leia primeiro

- `docs/HANDOFF.md`: diário de bordo, uma "rodada" por versão, da mais nova (topo) para a mais
  antiga. Diz o que cada versão fez, onde mora cada sistema e o que ficou por fazer. No fim tem a
  lista de **Comandos** e os **Avisos**.
- `docs/TRANSMISSAO.md`: narrador e comentarista, tela de confronto e placas da luta.
- `docs/PRESIDENTE.md`: pesquisa e ideias para o modo presidente.
- Versão atual em `project.godot` (`config/version`) e `export_presets.cfg`
  (`version/name` e `version/code`). Toda versão nova sobe os três e ganha uma rodada no topo do
  HANDOFF.

## Ambiente

`bash tools/setup_godot.sh` instala o Godot 4.7.2 em `~/.local/bin/godot` (baixa do GitHub) e faz
a primeira importação. `TEMPLATES=1` baixa também os modelos de exportação Android. As
capturas de tela precisam de `xvfb-run` (pacote `xvfb`); o resto roda com `--headless`.

## Estrutura

- `scenes/main.tscn` + `scripts/ui/main.gd`: entrada do jogo.
- `scripts/autoload/`: `GameManager` (estado e save), `UIManager`, `AudioManager`, `Portraits`.
- `scripts/core/`: utilidades, `I18n`, `AppSettings`, fontes, formatação.
- `scripts/models/`: `Fighter`, `Bout`, `FightEvent`, `Team`, `GameWorld` (todos com
  `to_dict`/`from_dict` para o save; chaves curtas, ver HANDOFF).
- `scripts/generation/`: geração do mundo, lutadores, nomes, rostos, identidade.
- `scripts/systems/`: regras do jogo (motor de luta `fight_engine.gd`, carreira `career.gd`,
  ranking, contratos, academia `facilities.gd`, coletiva `press.gd`, passado da liga etc.).
- `scripts/ui/`: telas (`screens/`), componentes (`components/`, `kit/`), palco da luta 2D
  (`fight2d/`, `Rig2D` e `FightStage2D`).
- `data/`: JSON do mundo (`world/mma.json`, nações, equipes), nomes, `credits.json` e os
  catálogos de tradução `i18n/{en,es,de,fr,ru,zh}.json`.
- `tools/`: scripts de teste, sondas de equilíbrio e geradores de imagens (ver HANDOFF).
- `assets/`: tema, fontes, áudio, marca.

## Entrada do jogo (4.26.0)

O `override.cfg` da pasta do jogo faz os autoloads nascerem vazios e a cena de entrada ser `scenes/boot.tscn`;
`scripts/boot/boot.gd` (autoload `Boot`, o último) compila os scripts de verdade numa thread, com a abertura na tela, e
troca o script de cada autoload. O editor ignora o arquivo; o jogo e as ferramentas leem. Regras:

- Autoload novo, renomeado ou removido: mude `project.godot`, a tabela `REAL` do `boot.gd` e o `override.cfg`.
- `boot.gd` e `autoload_stub.gd` não podem citar classe nenhuma do jogo (é isso que os faz abrir rápido).
- O `_ready` de cada autoload roda depois da troca, na ordem de sempre. Código que roda antes do menu não pode contar
  com os autoloads no primeiro quadro: quem espera é a cena `main.tscn`, que só entra depois da troca.
- Tela que monta a luta 3D entra em `UIManager.HEAVY_SCREENS` para ganhar a cortina de carregamento.
- Medir a entrada: `godot --path . -- --sonda-entrada` (com tela). Roteiro dentro do jogo de verdade: `-- --roteiro=NOME`.

## Como verificar uma mudança

Rode na pasta `noite-de-luta/`:

```
godot --headless --path . --import                                   # depois de criar class_name nova
godot --headless --path . --script res://tools/check_scripts.gd      # deve terminar com "com erro: 0"
godot --headless --path . --script res://tools/world_sim.gd -- --weeks=52 [--role=presidente]
godot --headless --path . --script res://tools/fight_soak.gd -- --n=100 --seed=7
python3 tools/i18n_check.py --list                                   # texto sem tradução nos seis idiomas
```

A Action `verificar-noite-de-luta.yml` roda isso tudo em cada PR e em cada push na `main` (mais
`feet_scan`, os saves antigos e a impressão digital do mundo) e falha em erro de script
(`tools/ci_run.sh` procura `SCRIPT ERROR` no meio da saída, já que o Godot sai com código 0).

- **Saves antigos** (`tests/saves/`, pasta fora da exportação): cada arquivo é um save de verdade
  de uma versão anterior, em `.gz`. `tools/release_compat_probe.gd -- --in=res://tests/saves/X`
  abre, confere que nada mudou, avança 4 semanas e regrava. Mudou o formato do save ou as chaves de
  `to_dict`? Junte um save da versão de antes (`tools/save_dump.gd` no commit anterior, com a linha
  de resumo na frente) e não apague os que já estão lá.
- **Impressão digital do mundo** (`tools/world_fingerprint.gd`, referência em
  `tests/mundo_26sem.txt`): 26 semanas com a semente 2027 resumidas num código. Mudou de propósito
  o resultado da simulação? Rode com `--write` e junte o arquivo ao PR. Na Action, diferença é só
  aviso. A Action também roda com `--sequencial` e `--paralelo` e reprova se os dois códigos
  saírem diferentes: as lutas da semana correm juntas (`Career._run_week_fights`), então o motor
  não pode ler nada do mundo depois do `setup` nem escrever fora dele, e tudo o que entra numa
  luta tem de estar em `Career.fight_inputs`.
- **Portão de dez anos** (`tools/decade_gate.gd -- --years=10 [--role=presidente] [--seed=N]`): o
  mundo anda dez anos e reprova se população, livres, fama, nível do top 5 e dos campeões, métodos,
  tempo da semana ou save saírem da régua (`_check`). Roda na Action num trabalho à parte. Mexeu em
  contratação, aposentadoria, safra nova, treino, fama ou motor? Rode antes de subir (perto de 3
  minutos por papel) e não afrouxe uma régua sem dizer no PR por quê.
- **Tempo da semana**: `tools/perf_probe.gd -- --weeks=52 [--role=presidente]` mostra a virada de
  semana por parte (a Action põe as 26 semanas no resumo). Mexeu em algo que roda para os mil
  lutadores toda semana? Compare antes e depois.

Conforme a área:
- Bonecos e palco da luta: `tools/feet_scan.gd` precisa continuar em 0 pés virados para trás;
  `tools/fight_strip.gd` gera tiras de quadros para olhar (precisa de `xvfb-run`). Os shaders da
  luta (foco, luz dos atores, cor de cinema) moram em `scripts/ui/fight2d/stage_fx.gd`; o relevo de
  anatomia (`assets/anatomy/detail.png` e `detail_rig.png`) sai de `python3 tools/bake_detail.py`.
- Começo de carreira: `tools/first_fight_probe.gd` mede em quantas semanas sai a primeira luta de
  quem assina (hoje perto de 4). Ritmo: `tools/rhythm_probe.gd` conta as pendências novas por
  semana e por que o Adiantar para (a regra mora em `Inbox.interrupts` e `DashKit.needs_player`).
- "Por que ganhou ou perdeu": `FightReading` (`tools/fight_reading_probe.gd` mostra as frases).
- Estilos de luta (`data/world/styles.json`, `Styles`): mexeu em repertório, combinações (`combos`), marcas ou no
  comportamento por escola do motor? Rode `tools/style_dna_probe.gd` (as marcas de cada arte têm de continuar
  passando) e o `fight_soak` (KO+TKO perto de 32%). Guardas: `tools/guard_sheet.gd`. Estudo e técnica de cada
  escola no palco: `FightStage2D._study` e `_school_touch`.
- Estilo próprio de cada atleta (`OwnStyle`, `data/world/estilos_proprios.json`, 4.38): armas, combinações, queda, chão e guarda que são só
  dele. Mexeu nos jeitos, nos pesos ou numa ficha? Rode `tools/estilo_proprio_probe.gd` (fichas, cartões repetidos, mundo fictício, guarda) e
  `tools/estilo_proprio_luta_probe.gd` (dois atletas da mesma escola têm de lutar diferente), mais o `style_dna_probe` e o `fight_soak`.
  `NDL_SEM_ESTILO_PROPRIO=1` desliga para comparar. A frase da ficha não leva nome de gente: o arquivo vai para a edição da loja.
- Plano e leitura do adversário: `FightTells`; mexeu no peso das respostas ou no motor? Rode
  `tools/plan_read_probe.gd` (alvo: quem responde a tudo perto de 65%, técnico médio perto de 53%).
- Propostas em caminhos (degrau acima, luta segura, luta grande): `OfferRead` e `Matchmaker._offer_set`.
  `tools/offer_paths_probe.gd` mostra, por caminho, a chance prevista contra a vencida e o ranking
  previsto contra o real; `tools/odds_calib_probe.gd` confere a chance das apostas contra o motor.
- Evolução: `tools/grind_probe.gd` mostra quanto o teto dos jovens disciplinados sobe com o treino
  duro (`Development._grind`) contra os preguiçosos. Golpe novo precisa entrar no engine
  (`STRIKES`, `POOL`, `STRIKE_NAMES`, narração) e no palco (`STRIKE`, `CONTACT`, `KICKS`/`LEG_FREE`).
- Lutadores novos: `tools/name_sample.gd -- --n=40 --bio [--nation=BRA]` mostra nome, apelido,
  caminho e história; `tools/persona_probe.gd` conta traços, caminhos (`Trajetoria`) e apelidos
  dados pela torcida (`Apelido`). Desde a 1.34.0 o dono pediu texto novo só em português.
- Gente que não luta no palco 2D (árbitro, técnicos, médico, locutor, ring girl) é `Rig2D` com
  `outfit` próprio e sorteio à parte (nunca o `_rng` do palco nem o da carreira). Ring girl:
  `Rig2D.ring_girl`, `tools/ring_girl_sheet.gd` (folha) e `fight_strip.gd --case=intervalo`.
  Locutor fictício (Dario Valença, `ANN_*` no `FightStage2D`, nunca um locutor real) e técnicos
  (`_dress_coach`, nome de `Vida.head_coach`) vestem `outfit` "suit" e "polo". O repórter da
  entrevista no octógono (`CageInterview`, nome inventado e rosto fixos por organização) e a
  comitiva do walkout (`Walkout`) seguem a mesma regra; a noite de cada lutador (música, entrada,
  gesto no canto, microfone, frase) sai de `Signature.night`, num sorteio próprio por lutador.
  Capturas da noite da luta: `tools/walkout_shots_runner.gd` (caminhada, `--rito`, `--fim`, `--ficha`).
- Corpo da luta 2D de perto: `tools/fight_body_sheet.gd -- --out=... [--fem] [--head] [--seed=N]`.
  Cabelo (tufos do crespo, mechas do liso, pontas, brilho, linha esfumada, fios do cabelo solto)
  sai de `Rig2D._prep_hair_detail`/`_hair_detail`, com sorteio próprio pela semente do rosto; as
  sombras de contato (queixo, barra do calção, sola e dedos) ficam em `_neck` e `_leg`. Tudo no
  `Rig2D`, então o `FighterStage` (cartaz, menu, ficha, vestiário) também pega. Corte (degradê,
  máquina, risca, flat top) em `HairShape._cut_of`; cabelo comprido preso na luta (tranças, coque,
  rabo) em `Rig2D.tie_of` e `_prep_braids`. Tatuagens da luta (1.74): `RigInk` (as peças do `InkArt`
  mais antebraço e costas, assadas em fita de triângulos por escala, uma por quadro depois da
  primeira) e `Rig2D._ink_put`, `_arm_ink`, `_torso_ink`, `_neck_ink`. Rosto de perfil (1.76): olho em
  cunha preparado em `Rig2D._prep_eye` (abertura, pálpebra, dobra e inclinação do `FaceGen`), asa do
  nariz em `_ala`, lábios presos no contorno `_hp`; expressões `wince` (careta de quem apanha),
  `effort` (quem bate), `smirk` e `talk` vêm do palco e entram no replay (`_frame`, índices 11 a 14).
  O jeito da ficha (`Signature.habit`) vira comportamento em `Rig2D._manner_of` (`stare`,
  `smile_hit`, `talk`, hábito `aponta`). Veias em `_arm_veins`. Rostos de perto na luta:
  `tools/face_close_sheet.gd`.
- Retratos de perto: `tools/portrait_hd_sheet.gd -- --out=... [--nations=BRA,RUS] [--looks=hs:bd,...]
  [--fem] [--age=N]` (precisa de `xvfb-run`) monta os retratos como o cache maior do jogo. As
  texturas de fio, barba e poros (`assets/portrait/*.png`) saem de `python3 tools/portrait_textures/gen.py`
  (`--only=hair_str,beard_long_a` refaz só algumas; `--preview=/tmp/x.png` mostra todas).
- Logos e marcas (1.54): símbolos das academias em `GymLogoArt` (curvas em SVG, `tools/logo_sheet.gd`),
  molduras em `GymLogo`, emblemas das organizações e marcas de liga em `OrgEmblems` (estilo de marca
  de liga real: sigla em SVG pelo contorno da fonte, cores chapadas; `tools/org_sheet.gd`), marcas das
  promoções do mundo em `PromoMarks` (ficha em `mma.json › promo_marks`, `tools/promo_sheet.gd`), emblema do
  jogo em `GameEmblem` (`tools/gera_emblema.gd` grava os PNG do ícone e da abertura). Nada de logo real além
  do UFC licenciado. Peso por peso: `Rankings.p4p`.
- Economia e equilíbrio: `economy_probe.gd`, `season_probe.gd`, `realism_probe.gd`, `press_probe.gd`,
  `assistant_probe.gd` (também mostra os negócios da academia por ano), `combate_probe.gd` (o texto do
  site Combate como o jogador lê).
- Telas: `tools/design_shots.gd` com `--runner=<algum>_shots_runner` grava capturas 390x844.
  Celular deitado: `--resolution 1688x780`; tablet: `1600x1000` ou `1000x1600` com `--tablet`
  (`page_shots_runner` também aceita `--pages=N`). Toda tela nova precisa funcionar nos três.
  `inicio_shots_runner` diz quantas dobras o Início ocupa (meta: uma).
- Página de atleta (`AthleteKit`) e ranking com movimento (`Rankings.move`,
  `tools/rank_move_probe.gd`): o estilo vem das páginas de atleta e de ranking dos sites de liga.
- Toques: `godot --headless --path . --script res://tools/design_shots.gd -- --runner=tap_count_runner`
  conta toques e telas dos caminhos comuns (roda na Action). Mudou um botão desses caminhos? Ajuste o
  texto procurado ou o teto em `LIMITS`; subir o teto pede um motivo no PR.
- Plano de carreira (`CareerPlan`): `tools/plan_test.gd` é o teste rápido (roda na Action);
  `tools/plan_probe.gd -- --years=4 [--seguro]` diz quanto cada meta sai com o jogador da sonda
  (alvo: a meta que o lutador quer saindo em perto de metade das vezes). Meta nova precisa de
  `options`, `met`, `progress`, `status_text` e `offer_text`. Capturas: `plan_shots_runner`.
- Momentos para mostrar (`Moment`): `fight_poster`, `win_poster` e `combate_cover` montam o miolo;
  `Moment.save(build, slug)` monta fora da tela e oferece para guardar. Momento novo: uma função que
  devolve o miolo (até 600 x 750) e um botão "Salvar ..." na tela. Capturas: `moment_shots_runner`.
- Troca de papel (`RoleSwap`): `tools/swap_test.gd` é o teste rápido (roda na Action;
  `-- --semanas=104` para dois anos de presidente depois da posse). Mexeu na carreira nova de
  presidente (`Org.new_career`)? Veja se `RoleSwap.accept` precisa do mesmo passo. Capturas:
  `swap_shots_runner`.
- Liga rival do presidente (`Rival`): `tools/rival_test.gd` é o teste rápido (roda na Action). Mexeu
  na economia do presidente ou nas ofertas? Rode o `decade_gate --role=presidente` (a linha de cada
  ano mostra a rival). Capturas: `rival_shots_runner`.
- Reality do presidente (`Reality`, "A Casa da Luta"): `tools/reality_test.gd` é o teste rápido (roda
  na Action). Quem está na casa ou é técnico fica fora das outras noites (`Reality.busy`, checado em
  `Matchmaker.can_fight_on`, `bookable`, `book_cpu`, `Org.book_reason` e `auto_fill`, e na rival):
  regra nova de marcação precisa respeitar isso. Capturas: `reality_shots_runner`.
- Cenários (`Scenarios`): `tools/scenario_test.gd` é o teste rápido (roda na Action);
  `tools/scenario_probe.gd -- --id=<id> --from=N --seeds=K` joga até o prazo e diz se a meta saiu.
  Uma semente por processo para rodar em paralelo. Mexeu na economia, no ranking ou no matchmaker?
  Confira se as metas ainda saem em parte das sementes. Capturas: `scenario_shots_runner`.
- Save: `save_dump.gd` e `save_migrate.gd`. Save antigo precisa continuar abrindo (campo novo
  sempre com valor padrão no `from_dict`).

A lista completa de comandos, com resoluções do `xvfb-run`, está no fim de `docs/HANDOFF.md`.

## Convenções

- GDScript com tipos estáticos onde der, `class_name` para sistemas e componentes, tabs.
- **`trait` é palavra reservada no Godot 4.7.** Não use como nome.
- **Interface desde a 4.63.0: cartaz e fita.** Todo menu fora da luta usa as peças de `scripts/ui/poster/` e
  `scripts/ui/options/`. Leia [docs/INTERFACE_CARTAZ.md](docs/INTERFACE_CARTAZ.md) antes de fazer ou mexer numa tela:
  ele diz qual peça usar para cada coisa, o que não entra e como fotografar. Onde as regras abaixo (abas, filtros,
  identidade) falarem de `UIKit.segment`, `UIKit.setting`, `UIKit.ink_card`, Barlow nos menus ou cartão, vale o guia.
- **Abas, filtros e ajustes** (3.92.0). Cada um tem um jeito só:
  - Seção de uma tela é `BaseScreen.sections(itens, atual, cb)`: aba com filete vermelho. Ela encosta
    embaixo da barra de cima quando a lista rola, troca com arrasto lateral e cuida da rolagem; o `cb`
    só guarda a escolha e chama `refresh()`.
  - Filtro ou modo de ver com até quatro opções é `UIKit.segment`: uma trilha cinza com a chapa cheia
    (preta no claro, branca no escuro). Vermelho cheio continua só na ação principal da tela.
  - Filtro com muitas opções é `PickSheet.button`, que abre a folha com a grade. Não empilhe fileiras de
    abas em cima de uma lista: no máximo duas linhas de filtro antes dela.
  - Ajuste com nome e opções na mesma linha é `UIKit.setting(nome, controle)`.
  - Aviso (`UIManager.toast`) sai acima do rodapé nos menus e no alto nas telas de noite, com janela
    aberta e no PC (`main.place_toasts`).
  - O ensaio é `tools/menus_navegacao_runner.gd` (`menus-navegacao` no CI).
- **Todo texto novo na tela** passa por `I18n.t("Texto em português")`. Desde a 1.34.0 o dono
  pediu texto novo só em português ("Pode deixar só no portugues"): as chaves nos seis JSON de
  `data/i18n/` ficam para quando ele pedir tradução de novo. O português é a chave; não há `pt.json`. O chinês usa uma fonte recortada:
  caractere novo em `zh.json` pede atualizar o recorte (ver HANDOFF, seção de tradução).
- **Identidade visual** (desde a 1.35.0, pedido do dono: "mais próxima do ufc.com.br, menos cara de
  IA"): menus claros (papel branco sobre cinza `#F3F3F3`, tinta `#111111`, cinza de apoio
  `#585B63`), vermelho de ação `#D20A0A` (botão principal, aba ativa, marca da seção), faixas pretas
  para o que pesa na tela (`UIKit.ink_card`: a luta da noite, a próxima luta, a capa do Combate, o
  topo da ficha do atleta, o campeão do ranking), cantos retos, títulos condensados em maiúsculas.
  Desde a 3.26.0 a letra da interface é a Barlow (OFL; `Fonts.ui(peso, largura)` na escala da
  Saira, `BrandLogo.font` chama ela): larga no texto, semicondensada e condensada nos títulos, como
  a sans do ufc.com.br. A Saira fica para a marca (`BrandLogo.saira`: o "CAGEPULSE", as siglas e
  letreiros das ligas, brasões). Confronto escreve "vs" ("Oliveira vs Lopes"); resultado traz
  Round, Tempo e Método lado a lado (`FightKit.result_trio`) e a etiqueta vermelha "VITÓRIA"
  (`FightKit.win_tag`); notícia do Combate vem com manchete em caixa alta e resumo
  (`DashKit.headline_split`). O topo da ficha mostra a arte da competição do atleta
  (`CompetitionArt`: painel, palco, logo oficial; chapado). O editor de atleta abre no menu do
  lutador (`career_editor_screen` aba `hub`, `SlantButton`, barra vermelha Aceitar/Aleatório/Sair).
  Desde a 1.67.0 o topo (`TopBar`) e a barra de abas (`BottomNav`) são pretos nos menus claros, como
  o cabeçalho do site, e o vermelho cheio fica só para a ação principal da tela (o botão do rodapé):
  botão de ação dentro de cartão é preto (`InkButton`; `InboxKit.card_style` troca o
  `PrimaryButton` das pendências). Texto sobre o preto usa `UIColors.ON_INK*`/`INK_*`. Nome que
  pode ser comprido (atleta, evento) passa por `UIKit.fit_font`, que encolhe a letra antes de cortar
  com reticências. Desde a 1.68.0 o modo escuro dos menus (opção Aparência) segue o mesmo jeito:
  fundo preto chapado, barras pretas, cinzas neutros, `InkButton` em chapa branca com letra preta;
  o fundo de arena (clarão e cantos coloridos) e a barra de cima transparente são só das telas de
  noite (`UIManager.is_night`). Nos menus, nada de degradê, brilho, halo, cone de luz, esmaecido no
  pé da lista ou ladrilho atrás de ícone. Desde a 3.15.0 (pedido do dono: "menos vibe-coded") também
  nada de cortes "///" em botão, barra, aba ou título de seção, nem listras e trama nos cartazes:
  `Ringside.poster` e `Ringside.backdrop` são chapados. Perfil do atleta desde a 3.24.0 (pedido do
  dono: "mais jogo de luta, tipo EA Sports UFC e UFC Undisputed 3, menos textos e mais visual, menos
  info de editor ou das infos oficiais"): nota geral e três notas no topo, forma recente, medidas em
  grade e golpes marcantes; nada de fonte (UFCStats, ficha pública), aviso de estimativa ou parágrafo
  explicando a tela. Opção com explicação longa usa `UIKit.option_grid(..., help_on_pick = true)`.
  Página de atleta: corpo inteiro à direita
  (`FightKit.body`), campeão com o cinturão na cintura (`BodyView.belt`). Navegação (1.72): o
  Menu do cabeçalho (`TopBar.menu_btn`, tela `secoes`) leva busca de atletas e todas as seções;
  seção nova do jogo entra num grupo dele. Página de leitura mostra a barra de baixo (`show_nav`);
  só tela de fluxo (proposta, plano, luta) esconde. As telas de noite (luta,
  gala, menu inicial, noite do presidente) ficam no escuro com o mesmo vermelho:
  `UIManager.DARK_SCREENS` troca a paleta (`UIColors.set_dark`) e põe
  `assets/theme/dark_theme.tres` na tela. Cor sempre de `UIColors`
  (nunca `D_*` solto em menu claro). Tema: `tools/build_theme.gd` gera os dois `.tres`. Nada de
  cartões arredondados ou parágrafos explicando a tela: o jogo ensina jogando.
- O dono quer menos números, menos telas e menos toques, e a luta 2D cada vez mais realista
  (movimentos reais de boxe, muay thai, wrestling, jiu-jitsu, judô, caratê).
- O mundo fictício usa atletas e equipes gerados. O projeto é independente, sem vínculo oficial
  com as organizações. O objetivo para a Play Store é oferecer lutadores fictícios e um mundo
  real opcional separado. A versão pessoal ainda inclui os dados reais.
  **Nome da liga na versão pessoal (1.22.0):** a organização de topo se chama UFC (eventos "UFC 341" e
  "UFC Fight Night 263", Contender Series). A opção "Nome real do UFC" (Opções) volta para a Liga
  Global de Combate (`AppSettings.real_ufc`, `Promotions.apply_name`). Lutadores, equipes e os
  outros eventos continuam fictícios.
  **Exceção (pedido da dona na 1.77.0, versão pessoal):** a carreira nova pode ser "Mundo real"
  (`RealWorld`, elenco em `data/world/mundo_real.json`): lutadores, academias e organizações de
  verdade no topo, com rostos gerados pelo jogo. Desde a 1.78.0 o Mundo real tem também a história de verdade do UFC (`data/world/historia_real.json`, de `tools/historia_build.py --real`), a PFL e o ONE no lugar das ligas inventadas e o perfil de cada lutador (rosto, corpo, personalidade, história; `tools/mundo_real_perfis.py`). Desde a 1.80.0 o lutador real pode ter foto de verdade (`RealPhotos`, `RealPhotoFetcher`): baixada no aparelho do site do UFC ou da Wikipédia, ou escolhida na galeria, guardada só em `user://fotos_reais/` (nunca no git). O mundo fictício continua o padrão e não muda. Desde a 3.15.0 cada competição real tem ficha em `data/world/competicoes_reais.json` (site, cores, letra, menu, placar de TV, patrocinador, regulamento, cidades, numeração) lida só por `RealOrgs`; logos oficiais em `assets/brand/real/` (origem em `FONTES.md`). Desde a 3.24.0 o elenco atual de ONE, KSW, Oktagon, ACA e RIZIN fica em `data/world/elenco_regional.json` (refazer com `tools/elenco_regional.py` a partir das listas "List of current … fighters" da Wikipedia); `RealWorld._regional` os põe no mundo (marca `vida.liga_real`), fora do arquivo editável do elenco. A carreira luta a luta deles e da PFL vem da ESPN em `data/world/lutas_ligas.json` (`tools/lutas_ligas.py baixar CACHE` com rede, depois `montar CACHE`; o cache fica fora do repositório), lida por `RealBouts` pela chave `vida.ligas`; a linha escrita no elenco sempre prevalece sobre o que a ESPN completa.
- **Rosto modelado pelas fotos (3.16.0, pedido do dono: "o boneco tem que ficar o mais próximo
  possível"; ele permite usar fotos não livres só para modelar).** Tudo roda no aparelho, sem rede:
  `FaceFinder` (cascata Haar do OpenCV, `data/modelagem/rosto_haar.json`) → `FacePoints` (60 pontos,
  `data/modelagem/pontos.bin`, treinado em `tools/modelagem/treinar_pontos.py`) → `PhotoModel`
  (22 proporções e o solver que acha os eixos `an_*`, com `data/modelagem/calibracao.json` de
  `tools/modelagem/calibrar.py`). O boneco da luta e o corpo usam o mesmo rosto do retrato
  (`RealPhotos.model_look`). Ordem das camadas: ficha < `data/world/modelos_foto.json` (gravado
  por `tools/photo_model_bake.gd`, só completa) < `retratos_reais.json` (estudo à mão) <
  `user://modelos_foto.json` (botão "Modelar boneco pelas fotos") < edição do jogador. A foto em si
  nunca vai para o save nem para o git. Mudou o desenho do retrato? Refaça a calibração (renders com
  `tools/modelagem/render_retratos.gd`) e o modelos_foto.json. Desde a 3.23.0 o cabelo, a barba e a
  pele também vêm da foto (`PhotoLayers`, `data/modelagem/camadas.json` e `cabelos.json`) e o
  `PhotoModel` grava um ajuste fino `fxf`. Mudou um corte, uma barba ou uma cor? Refaça a tabela
  (`tools/modelagem/tabela_cabelos.py`). A grade de `tools/modelagem/grade.py` e a de
  `photo_layers.gd` têm de ser a mesma conta.
- Lutadoras: atletas adultas com roupa de luta, sem nudez.
- Mudou o desenho dos retratos (`portrait_view.gd`, `face_shade.gd`)? Suba `Portraits.VERSION`
  (`scripts/autoload/portraits.gd`), senão o aparelho mostra os retratos antigos guardados.
- Várias frentes trabalham em paralelo, cada uma no seu branch e PR. Ao juntar, o `version/code`
  fica acima do maior já entregue ao dono e o `Portraits.VERSION` acima do maior das duas linhas.

## Entrega

- Commits e PRs em pt-BR, dizendo o que mudou para quem joga.
- APK do dono: sai da `main` pela Action `apk-noite-de-luta.yml`, que roda sozinha quando a versão
  muda no `project.godot` e publica a Release `noite-de-luta-v<versão>` com o APK. Ela assina com a
  chave fixa dos segredos `NDL_KEYSTORE_BASE64`, `NDL_KEYSTORE_PASSWORD` e `NDL_KEY_ALIAS` (a chave
  mora fora do git, nos arquivos do projeto); sem eles, sai com chave de debug e a Release fica como
  prévia. Fora da `main`, a execução manual entrega um artefato por padrão. A opção
  `previa=true` também publica um link de teste em uma Release pública quando solicitado.
- Exportar à mão: `export_presets.cfg` tem o preset "Android" (sem gradle, arm64 e armeabi-v7a).
  Modelos 4.7.2 (`TEMPLATES=1 bash tools/setup_godot.sh`), Android SDK com `build-tools;34.0.0` e
  uma chave (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD` para `--export-release`;
  sem chave, `--export-debug`). O APK vai para `build/` (ignorado pelo git).
- Save (`GameManager`): três espaços de carreira (`GameManager.slot`; o 1 é `user://carreira.sav`,
  os outros `carreira_2.sav` e `carreira_3.sav`). Cada arquivo tem uma linha de resumo em JSON (o menu lê só ela),
  uma linha `NDL1 <tamanho>` e o JSON do mundo compactado em zstd. A semana grava em segundo plano
  (`_write_async`: só o `to_dict` e a cópia ficam na thread principal). O `carreira.json` das
  versões até a 1.32 ainda abre e some na primeira gravação. Exportar e importar carreira ficam nas
  Configurações; o Android também faz backup do `user://` (os retratos ficam na pasta de cache do
  sistema, fora do backup).
- Nada foi testado num celular de verdade até hoje; diga isso ao entregar.
