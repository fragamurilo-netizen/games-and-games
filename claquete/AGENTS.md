# AGENTS.md — Claquete

Simulador do mundo do cinema para PC (Godot 4.7.2), em português do Brasil. O que foi pedido, o que está pronto e o que
falta: `docs/HANDOFF.md`. Design: `docs/GDD.md`.

## Comandos

`bash tools/dev.sh` lista tudo. Os principais:

- `importar`: rode depois de criar arquivo com `class_name`. `checar`: compila todos os scripts.
- `testar`: dados, scripts, regras e telas, igual ao GitHub. `testar rapido` pula as telas.
- `balanco [anos] [partidas]`: economia com o robô jogando em vários anos e países. Rode depois de mexer em número.
- `dados`: refaz `data/mundo`. `coletar`: busca de novo na Wikidata.
- `fotos`: imagem de cada tela em `build/telas`. `arte <folha>`: folhas do motor 2D. `windows`: gera o executável.

## Onde fica o quê

- `data/*.json`: regras e textos (gêneros, imprevistos, países, prêmios, capas, títulos, olheiros), editados à mão.
- `data/mundo/*.json`: **gerado**. Edite `data/fonte/` (`atores.txt`, `diretores.txt`, `rostos.txt`, `medidas_corpo.txt`,
  `ajustes.json`) e rode `dados`.
- `scripts/banco.gd`: conteúdo fixo. `scripts/sim/`: regras puras, sem tela; `mundo.gd` é o estado e o relógio semanal.
- `scripts/arte/`: motor 2D em SVG. `scripts/cenas/`: isométrico. `scripts/ui/`: peças e uma `tela_*.gd` por lugar.
- `scripts/principal.gd`: abre os lugares (`LUGARES`), guarda o estado de cada um (`estado(lugar)`) e o caminho de volta.
- `scripts/ferramentas/`: testes, robô, folhas de arte e fotos das telas.

## Receitas

- **Lugar novo**: `scripts/ui/tela_x.gd` estendendo `Tela` (`monta()`, `topo()`, `muda(chave, valor)`), linha em `LUGARES`,
  prédio em `scripts/cenas/lote.gd` e uma foto em `tools/fotos.sh`.
- **Imprevisto novo**: objeto em `data/eventos.json`. `custo` é fração do orçamento.
- **Campo novo no estado**: inclua em `Mundo._campos()` para ser salvo e leia com `get()` nas partidas antigas.
- **Composição de capa nova**: função em `scripts/arte/capa.gd` e peso em `data/capas.json`.

## Regras

- Dinheiro em milhões de dólares **da época** (`Banco.indice(ano)`). Sorteio só por `Mundo.rng`: a mesma semente dá a
  mesma partida.
- Gente real: nada de crime, doença, vício, romance, morte, fala ou má conduta inventados. Só maiores de 18 anos. Foto só
  de licença livre, com crédito, sem montagem. Boneco sempre ilustrado.
- O jogo é pessoal e não será vendido: prêmios, filmes e séries reais podem aparecer com o nome verdadeiro.
- Telas de jogo, não painel: papel, película, cortiça, letreiro. Amarelo só no comando principal.
- Não versione `.godot/`, `*.import` nem `build/`.
