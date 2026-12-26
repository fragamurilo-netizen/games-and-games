# AGENTS.md — Work Day

Jogo de gestão de escritório em 3D para PC, adulto (+18). Você é o chefe (ou a chefe) de uma
empresa e manda num andar inteiro de gente que tem história, personalidade e memória. Godot 4.7.2.
O documento de design está em `docs/GDD.md`; leia antes de mudar regra de jogo.

## VIGIADOS (reality show), o jogo que abre por padrão

Pedido do Eduardo em 12/2026: o Work Day virou um simulador de reality show de confinamento, com marca própria.
O escritório antigo continua no projeto e abre com `-- --escritorio`.

- Quem está chegando começa por `docs/reality/HANDOFF.md`.
- **Não abra o jogo nem as ferramentas no PC do Eduardo**, nem sem janela. Tudo roda na nuvem: cada push no branch
  `claude/work-day-reality` dispara `.github/workflows/vigiados.yml`; logs e fotos ficam nos branches `vigiados-resultados-*`.
- Antes de cada push rode `python tools/reality/lint.py` (lê os scripts sem abrir o Godot, menos de 1 segundo).
- Contratos entre os módulos: `docs/reality/CONTRATOS.md`. Simulação sem tela em `scripts/reality/sim/`; conteúdo em `data/reality/`.
- Sem `class_name` em arquivo novo: use `preload`. `:=` não infere de valor sem tipo e o Godot trava com script quebrado.
- Conteúdo adulto: palavrão, briga, beijo e casal vestido. A noite do casal é sempre corte de câmera (`stage.lights_out`), nunca cena.

## Como rodar

- Abrir o jogo: `godot --path work-day` (tela de escolha da empresa).
- Começar direto numa empresa: `godot --path work-day -- --empresa=agencia` (agencia, advocacia, atendimento).
- Simular dias sem tela e ver o balanço: `godot --headless --path work-day -- --tool=sim_test --empresa=agencia --dias=5 --chefe=nada|bom|tirano`.
- Fotos do escritório vazio: `-- --tool=office_shot --empresa=agencia --out=/tmp/wd`.
- Fotos do jogo rodando: `-- --tool=game_shot --empresa=agencia --out=/tmp/wd`.
- Fotos de mesas, NPCs e editor: `--tool=desk_shot`, `--tool=npc_shot`, `--tool=editor_shot` (mesmos argumentos).
- Conferir NPCs gerados sem tela: `--tool=npc_test`.
- Gráficos, expressões, animação e câmeras novas (docs/NOVA_GERACAO.md): `--tool=nova_geracao_test --empresa=agencia`;
  CPU da animação por nível: `--tool=perf_npc_test --empresa=atendimento`; fotos: `--tool=expr_shot`, `--tool=nova_geracao_shot` e `--tool=mh_shot` (corpos MakeHuman; `--procedural=1` mostra o corpo antigo).
  No jogo: F8 troca o nível de gráfico, C liga a câmera de cinema e O a de observação.
- Testar a IA e a conversa dos NPCs (conversas, demissão, entrevista, romance, família, um dia com o chefe rondando): `--tool=ia_test --empresa=agencia`.
  Em servidor sem tela: `xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=...`.

## Onde fica o quê

- `data/`: todo o conteúdo. Empresas (`empresas.json`), plantas (`escritorios/`, geradas por
  `tools/content/gerar_escritorios.py`), móveis (`moveis.json`), elenco escrito à mão
  (`funcionarios/`), matéria-prima do elenco gerado (`geracao.json`, de
  `tools/content/gerar_geracao.py`), personalidade, atividades, ações do chefe, eventos
  (`eventos.json`, de `tools/content/gerar_eventos.py`), falas, configuração.
- `scripts/office/`: planta (OfficeLayout), construção 3D (OfficeBuilder), móveis (Furniture), as coisas
  pessoais de cada mesa conforme o dono (DeskProps) e os detalhes de parede e o saguão do elevador (Decor).
  Placas com Label3D presas em parede entram em `OfficeBuilder.cut_labels`, para sumirem junto com o recorte.
- `scripts/sim/`: a simulação pura, sem tela (OfficeSim, Employee, StaffGen). Testável headless.
- `scripts/actors/`: corpos e animação (herdados do Cidades Vivas) e o Worker, que espelha a simulação.
- `scripts/ui/hud.gd` e `scripts/game.gd`: interface e cola do jogo. `scripts/ui/npc_editor.gd` é o criador e
  editor de funcionários; as edições ficam em `user://work_day_npcs.json` por empresa (`scripts/sim/npc_store.gd`).
- `scripts/ai/` e `data/ia/`: cérebro e fala dos NPCs (conversa livre, rotina, reação ao chefe,
  iniciativas, tarefas, entrevista, demissão, romance). Explicado em `docs/IA_NPCS.md`.
- `scripts/fx/`: censura e corte de cena reutilizáveis (`CensorMosaic`, `FadeCut`; o corte usado no jogo é `scripts/ui/scene_cut.gd`) e as opções do jogador
  (`GameOptions`, com a "Censura com mosaico" do menu). O estilo visual e as opções de personagens prontos
  (com licença de cada uma) estão em `docs/ESTILO_VISUAL.md`; foto dos efeitos com `--tool=fx_shot`.
- Expressões e linguagem corporal por emoção: `scripts/actors/expression.gd` (`NpcExpression`) com `data/expressoes.json`.
  Níveis de gráfico e luz do dia: `scripts/fx/graphics_quality.gd` com `data/graficos.json`.
- Corpo das pessoas: `scripts/actors/body/mh_body.gd` (`MhBody`) monta a malha do MakeHuman (forma pelos genes em
  `data/makehuman.json`, roupa como casca, cabelo rente ao crânio, acessórios e níveis de detalhe) no mesmo esqueleto
  de 60 ossos. O corpo feito por código continua de reserva (`"ativo": false` ou `corpo_procedural` na aparência).
- Captura de movimento: `scripts/actors/mocap.gd` (`MocapClips`) toca os clipes de `assets/animacoes/` em qualquer
  corpo; o HumanAnimator usa no andar e no tronco de quem está de pé ou conversando (`HumanAnimator.mocap_on`).
- Vida pessoal, conhecidos, manias e objetos de mesa vêm de `data/detalhes.json` (gerado por
  `tools/content/gerar_detalhes.py`).

- Estrutura (papéis, sala do chefe com privacidade, RH, casa e família, salvamento): `docs/ESTRUTURA.md`.
  Ferramentas e bases prontas pesquisadas: `docs/FERRAMENTAS.md`. Teste: `--tool=estrutura_test`.

## Regras

- Conteúdo mora em `data/`, nunca no código. Fórmulas de peso usam Expression do Godot.
- Identificadores em inglês; textos do jogo em pt-BR.
- Só adultos (22 anos ou mais). Romance é consentido e nunca explícito. Não há violência sexual.
  Assédio tem consequência no jogo: queixa no RH, processo, multa, gente indo embora.
- Malhas procedurais (MeshBatch) e materiais de `surfaces*.json`. Única exceção combinada com o Eduardo: o corpo base das pessoas vem do MakeHuman (ativos CC0 em `assets/humanos/makehuman/`, gerados por `tools/content/gerar_makehuman.py`, ver o LEIAME de lá). Animações de captura da Universal Animation Library (Quaternius, CC0) em `assets/animacoes/` (ver o LEIAME de lá). Nenhum outro modelo importado.
- Não versione `.godot/`, `*.import` nem `build/`.
