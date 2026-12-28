# AGENTS.md — Claquete

Simulador do mundo do cinema para PC (Godot 4.7.2). O design está em `docs/GDD.md`; leia antes de mudar regra.
O que foi pedido, o que está pronto e o que falta: `docs/HANDOFF.md`.

## Comandos

`bash tools/dev.sh` lista tudo. Os principais:

- `testar`: dados, scripts, regras e telas, igual ao GitHub. `testar rapido` pula as telas.
- `balanco`: economia com o robô jogando. Rode depois de mexer em número.
- `dados`: refaz `data/gente.json`. `coletar`: busca gente, biografias e fotos na Wikimedia.
- `fotos`: uma imagem de cada tela em `build/fotos`. `windows`: gera o executável.

## Onde fica o quê

- `data/*.json`: todo o conteúdo. `data/gente.json` é **gerado**: edite `data/fonte/`.
  - `fonte/atores.txt` e `fonte/diretores.txt`: curadoria à mão, uma pessoa por linha. Manda na nota.
  - `fonte/wikidata.json`: coleta automática. `fonte/ajustes.json`: correções por id ou nome
    (`fama`, `talento`, `fortes`, `pais`, `nome`, `remover`).
- `scripts/banco.gd`: conteúdo fixo. `scripts/sim/mundo.gd`: estado e relógio semanal.
  `roteiro.gd`, `elenco.gd`, `producao.gd`, `bilheteria.gd`: regras puras, sem tela.
- `scripts/ui/`: peças (`ui.gd`, `poster.gd`, `retrato.gd`, `grafico.gd`) e uma `tela_*.gd` por item do menu.
- `scripts/ferramentas/`: testes, balanço, robô e fotos.

## Receitas

- **Pessoa nova**: linha em `data/fonte/atores.txt`, depois `dados`.
- **Imprevisto novo**: objeto em `data/eventos.json`. `custo` é fração do orçamento; `q` aceita número ou faixa.
- **Tema, título ou cenário**: `data/roteiros.json`. O cenário começa com preposição ("de Seul").
- **Gênero novo**: `data/generos.json` com `pesos` somando 1, títulos e protagonistas em `roteiros.json`,
  regra em `MAPA` no `montar.py`, desenho em `poster.gd` e o total de gêneros em `validar`.
- **Campo novo no estado**: inclua em `Mundo._campos()` para ser salvo e leia com `get()` nas partidas antigas.

## Regras

- Dinheiro em milhões de dólares. Sorteio só por `Mundo.rng`: a mesma semente dá a mesma partida.
- Gente real: nada de crime, doença, vício, romance, morte ou má conduta inventados. Imprevistos são profissionais.
  Só maiores de 18 anos. Foto só de licença livre, com crédito, sem montagem.
- Prêmios, estúdios, plataformas e veículos do jogo são fictícios.
- Não versione `.godot/`, `*.import` nem `build/`.
