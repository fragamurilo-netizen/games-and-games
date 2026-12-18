# AGENTS.md — Work Day

Jogo de gestão de escritório em 3D para PC, adulto (+18). Você é o chefe (ou a chefe) de uma
empresa e manda num andar inteiro de gente que tem história, personalidade e memória. Godot 4.7.2.
O documento de design está em `docs/GDD.md`; leia antes de mudar regra de jogo.

## Como rodar

- Abrir o jogo: `godot --path work-day` (tela de escolha da empresa).
- Começar direto numa empresa: `godot --path work-day -- --empresa=agencia` (agencia, advocacia, atendimento).
- Simular dias sem tela e ver o balanço: `godot --headless --path work-day -- --tool=sim_test --empresa=agencia --dias=5 --chefe=nada|bom|tirano`.
- Fotos do escritório vazio: `-- --tool=office_shot --empresa=agencia --out=/tmp/wd`.
- Fotos do jogo rodando: `-- --tool=game_shot --empresa=agencia --out=/tmp/wd`.
  Em servidor sem tela: `xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=...`.

## Onde fica o quê

- `data/`: todo o conteúdo. Empresas (`empresas.json`), plantas (`escritorios/`, geradas por
  `tools/content/gerar_escritorios.py`), móveis (`moveis.json`), elenco escrito à mão
  (`funcionarios/`), matéria-prima do elenco gerado (`geracao.json`, de
  `tools/content/gerar_geracao.py`), personalidade, atividades, ações do chefe, eventos
  (`eventos.json`, de `tools/content/gerar_eventos.py`), falas, configuração.
- `scripts/office/`: planta (OfficeLayout), construção 3D (OfficeBuilder) e móveis (Furniture).
- `scripts/sim/`: a simulação pura, sem tela (OfficeSim, Employee, StaffGen). Testável headless.
- `scripts/actors/`: corpos e animação (herdados do Cidades Vivas) e o Worker, que espelha a simulação.
- `scripts/ui/hud.gd` e `scripts/game.gd`: interface e cola do jogo.

## Regras

- Conteúdo mora em `data/`, nunca no código. Fórmulas de peso usam Expression do Godot.
- Identificadores em inglês; textos do jogo em pt-BR.
- Só adultos (22 anos ou mais). Romance é consentido e nunca explícito. Não há violência sexual.
  Assédio tem consequência no jogo: queixa no RH, processo, multa, gente indo embora.
- Malhas procedurais (MeshBatch) e materiais de `surfaces*.json`. Sem modelos importados.
- Não versione `.godot/`, `*.import` nem `build/`.
